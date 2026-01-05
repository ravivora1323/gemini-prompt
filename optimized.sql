CREATE OR REPLACE VIEW %s AS
WITH 
    -- 1. Centralize Company Parameters
    -- Fetch all configuration values once to avoid repeated subqueries.
    company_params AS (
        SELECT
            id,
            COALESCE(running_days, 90) AS running_days,
            COALESCE(default_pack_size, 0) AS default_pack_size,
            COALESCE(default_pallet_size, 1) AS default_pallet_size,
            COALESCE(default_lead_time_days, 0) AS default_lead_time_days,
            COALESCE(velocity_class_a, 10) AS velocity_class_a,
            COALESCE(velocity_class_b, 5) AS velocity_class_b,
            COALESCE(breadth, 0) AS breadth,
            COALESCE(max_pallet_b, 0) AS max_pallet_b
        FROM res_company 
        WHERE id = %s
    ),

    -- 2. Pre-calculate Sales Metrics
    -- Perform the expensive aggregation of sales lines in one pass.
    product_sales AS (
        SELECT
            sol.product_id,
            SUM(sol.product_uom_qty) AS total_qty_sold,
            COUNT(DISTINCT so.partner_id) AS total_unique_cust_buys
        FROM sale_order_line sol
        JOIN sale_order so ON sol.order_id = so.id
        CROSS JOIN company_params cp
        WHERE so.state IN ('sale', 'done')
          AND so.partner_id IS NOT NULL
          AND so.date_order >= (CURRENT_DATE - (cp.running_days || ' days')::INTERVAL)
        GROUP BY sol.product_id
    ),

    -- 3. Base Product Data & Basic Math
    -- Join products with params and sales data to establish base columns.
    base_calculations AS (
        SELECT
            pp.id AS product_id,
            pt.id AS template_id,
            pt.name,
            pp.default_code,
            pt.company_id,
            pt.uom_id,
            
            -- Bring in Company Params
            cp.running_days,
            cp.velocity_class_a,
            cp.velocity_class_b,
            cp.breadth,
            cp.max_pallet_b,

            -- Sales Data (Handle NULLs for products with no sales)
            COALESCE(ps.total_qty_sold, 0) AS total_qty_sold,
            COALESCE(ps.total_unique_cust_buys, 0) AS total_unique_cust_buys,

            -- Quantities
            COALESCE(pt.pack_size, cp.default_pack_size) AS bundle_qty,
            COALESCE(pt.pallet, cp.default_pallet_size) AS pallet_qty,

            -- Lead Time (Complex subquery logic simplified)
            COALESCE(
                (SELECT MAX(psi.delay)
                 FROM product_supplierinfo psi
                 WHERE psi.product_tmpl_id = pt.id
                 AND (psi.product_id IS NULL OR psi.product_id = pp.id)),
                cp.default_lead_time_days
            ) AS lead_time_days
        FROM product_product pp
        JOIN product_template pt ON pp.product_tmpl_id = pt.id
        CROSS JOIN company_params cp
        LEFT JOIN product_sales ps ON pp.id = ps.product_id
        WHERE pt.type IN ('product', 'consu') 
          AND pp.active = TRUE
    ),

    -- 4. Derived Metrics
    -- Calculate complex metrics that depend on the base columns.
    advanced_metrics AS (
        SELECT 
            *,
            -- Pallets Per Month
            CASE 
                WHEN pallet_qty > 0 AND running_days > 0 THEN 
                    ROUND(
                        (total_qty_sold / pallet_qty::numeric) / (running_days / 30.0), 
                        2
                    )
                ELSE 0 
            END AS pallets_per_month,

            -- LT Months
            ROUND(lead_time_days / 30.0, 2) AS lt_months
        FROM base_calculations
    ),

    -- 5. Classification Logic
    -- Determine Velocity, Breadth, and ABC Class based on derived metrics.
    classification AS (
        SELECT
            *,
            -- Velocity Class
            CASE 
                WHEN pallets_per_month >= velocity_class_a THEN 'A'
                WHEN pallets_per_month >= velocity_class_b THEN 'B'
                ELSE 'C'
            END AS velocity_class,

            -- Breadth Class
            CASE 
                WHEN total_unique_cust_buys >= breadth THEN 'B'
                ELSE ''
            END AS breadth_class
        FROM advanced_metrics
    ),

    -- 6. Final ABC determination
    -- Combine Velocity and Breadth into the final ABC Code.
    final_abc AS (
        SELECT
            *,
            CASE 
                WHEN velocity_class = 'A' THEN 'A'
                WHEN velocity_class = 'C' AND breadth_class = '' THEN 'C'
                ELSE 'B' -- Velocity B, or Velocity C with Breadth B
            END AS abc_class
        FROM classification
    ),

    -- 7. Buffer and Demand Logic
    -- Calculate buffers based on the now-known ABC class.
    final_calculations AS (
        SELECT
            *,
            -- Cover Months
            CASE WHEN abc_class = 'A' THEN 0.5 ELSE 0 END AS cover_months,
            
            -- Safety Buffer Pallets
            CASE 
                WHEN abc_class = 'A' THEN 2 
                WHEN abc_class = 'B' THEN 0.5 
                ELSE 0 
            END AS safety_buffer_pallets,

            -- LT Demand Pallets
            ROUND(pallets_per_month * lt_months, 2) AS lt_demand_pallets
        FROM final_abc
    )

-- Main Select: Final Output
SELECT
    product_id AS id, -- View usually requires a unique ID
    name,
    product_id,
    default_code,
    running_days,
    company_id,
    uom_id,
    total_qty_sold,
    total_unique_cust_buys,
    bundle_qty,
    pallet_qty,
    lead_time_days,
    pallets_per_month,
    velocity_class,
    breadth_class,
    abc_class,
    cover_months,
    safety_buffer_pallets,
    lt_months,
    lt_demand_pallets,
    
    -- Min Pallets
    CASE 
        WHEN abc_class IN ('A', 'B') THEN 
            CEIL(((lt_demand_pallets + safety_buffer_pallets) / 0.25)) * 0.25
        ELSE 0
    END AS min_pallets,

    -- Max Pallets
    CASE 
        WHEN abc_class = 'A' THEN 
            CEIL((pallets_per_month * cover_months) * 0.5) -- "Cover * 0.5" logic from original
        WHEN abc_class = 'B' THEN 
            max_pallet_b
        ELSE 0
    END AS max_pallets
FROM final_calculations;
