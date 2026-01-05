CREATE OR REPLACE VIEW %s AS (
                SELECT
                    pp.id AS id,
                    pt.name AS name,
                    pp.id AS product_id,
                    pp.default_code AS default_code,
                    
                    -- Running days from current env company
                    COALESCE(
                        (SELECT running_days FROM res_company WHERE id = %s),
                        90
                    ) AS running_days,
                    
                    pt.company_id AS company_id,
                    pt.uom_id AS uom_id,
                    
                    -- Total Qty Sold
                    COALESCE((
                        SELECT SUM(sol.product_uom_qty)
                        FROM sale_order_line sol
                        INNER JOIN sale_order so ON sol.order_id = so.id
                        WHERE sol.product_id = pp.id
                        AND so.state IN ('sale', 'done')
                        AND so.date_order >= (
                            CURRENT_DATE - (
                                COALESCE(
                                    (SELECT running_days FROM res_company WHERE id = %s),
                                    90
                                ) || ' days'
                            )::INTERVAL
                        )
                    ), 0) AS total_qty_sold,
                    
                    -- Total Unique Customers
                    COALESCE((
                        SELECT COUNT(DISTINCT so.partner_id)
                        FROM sale_order_line sol
                        INNER JOIN sale_order so ON sol.order_id = so.id
                        WHERE sol.product_id = pp.id
                        AND so.partner_id IS NOT NULL
                        AND so.state IN ('sale', 'done')
                        AND so.date_order >= (
                            CURRENT_DATE - (
                                COALESCE(
                                    (SELECT running_days FROM res_company WHERE id = %s),
                                    90
                                ) || ' days'
                            )::INTERVAL
                        )
                    ), 0) AS total_unique_cust_buys,
                    
                    -- Bundle Qty
                    COALESCE(
                        pt.pack_size,
                        (SELECT default_pack_size FROM res_company WHERE id = %s),
                        0
                    ) AS bundle_qty,
                    
                    -- Pallet Qty
                    COALESCE(
                        pt.pallet,
                        (SELECT default_pallet_size FROM res_company WHERE id = %s),
                        0
                    ) AS pallet_qty,
                    
                    -- Lead Time Days
                    COALESCE(
                        (
                            SELECT MAX(psi.delay)
                            FROM product_supplierinfo psi
                            WHERE psi.product_tmpl_id = pt.id
                            AND (psi.product_id IS NULL OR psi.product_id = pp.id)
                        ),
                        (SELECT default_lead_time_days FROM res_company WHERE id = %s),
                        0
                    ) AS lead_time_days,
                    
                    -- Pallets Per Month
                    CASE 
                        WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                        AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                        THEN ROUND(
                            CAST(
                                COALESCE((
                                    SELECT SUM(sol.product_uom_qty)
                                    FROM sale_order_line sol
                                    INNER JOIN sale_order so ON sol.order_id = so.id
                                    WHERE sol.product_id = pp.id
                                    AND so.state IN ('sale', 'done')
                                    AND so.date_order >= (
                                        CURRENT_DATE - (
                                            COALESCE(
                                                (SELECT running_days FROM res_company WHERE id = %s),
                                                90
                                            ) || ' days'
                                        )::INTERVAL
                                    )
                                ), 0) / 
                                COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                            AS numeric), 2
                        )
                        ELSE 0
                    END AS pallets_per_month,
                    
                    -- Velocity Class
                    CASE 
                        WHEN (
                            CASE 
                                WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                THEN ROUND(
                                    CAST(
                                        COALESCE((
                                            SELECT SUM(sol.product_uom_qty)
                                            FROM sale_order_line sol
                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                            WHERE sol.product_id = pp.id
                                            AND so.state IN ('sale', 'done')
                                            AND so.date_order >= (
                                                CURRENT_DATE - (
                                                    COALESCE(
                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                        90
                                                    ) || ' days'
                                                )::INTERVAL
                                            )
                                        ), 0) / 
                                        COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                        (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                    AS numeric), 2
                                )
                                ELSE 0
                            END
                        ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                        THEN 'A'
                        
                        WHEN (
                            CASE 
                                WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                THEN ROUND(
                                    CAST(
                                        COALESCE((
                                            SELECT SUM(sol.product_uom_qty)
                                            FROM sale_order_line sol
                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                            WHERE sol.product_id = pp.id
                                            AND so.state IN ('sale', 'done')
                                            AND so.date_order >= (
                                                CURRENT_DATE - (
                                                    COALESCE(
                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                        90
                                                    ) || ' days'
                                                )::INTERVAL
                                            )
                                        ), 0) / 
                                        COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                        (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                    AS numeric), 2
                                )
                                ELSE 0
                            END
                        ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                        THEN 'B'
                        
                        ELSE 'C'
                    END AS velocity_class,
                    
                    -- Breadth Class
                    CASE 
                        WHEN COALESCE((
                            SELECT COUNT(DISTINCT so.partner_id)
                            FROM sale_order_line sol
                            INNER JOIN sale_order so ON sol.order_id = so.id
                            WHERE sol.product_id = pp.id
                            AND so.partner_id IS NOT NULL
                            AND so.state IN ('sale', 'done')
                            AND so.date_order >= (
                                CURRENT_DATE - (
                                    COALESCE(
                                        (SELECT running_days FROM res_company WHERE id = %s),
                                        90
                                    ) || ' days'
                                )::INTERVAL
                            )
                        ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                        THEN 'B'
                        ELSE ''
                    END AS breadth_class,
                    
                    -- ABC Class
                    CASE 
                        WHEN (
                            CASE 
                                WHEN (
                                    CASE 
                                        WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                        AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                        THEN ROUND(
                                            CAST(
                                                COALESCE((
                                                    SELECT SUM(sol.product_uom_qty)
                                                    FROM sale_order_line sol
                                                    INNER JOIN sale_order so ON sol.order_id = so.id
                                                    WHERE sol.product_id = pp.id
                                                    AND so.state IN ('sale', 'done')
                                                    AND so.date_order >= (
                                                        CURRENT_DATE - (
                                                            COALESCE(
                                                                (SELECT running_days FROM res_company WHERE id = %s),
                                                                90
                                                            ) || ' days'
                                                        )::INTERVAL
                                                    )
                                                ), 0) / 
                                                COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                            AS numeric), 2
                                        )
                                        ELSE 0
                                    END
                                ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                THEN 'A'
                                
                                WHEN (
                                    CASE 
                                        WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                        AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                        THEN ROUND(
                                            CAST(
                                                COALESCE((
                                                    SELECT SUM(sol.product_uom_qty)
                                                    FROM sale_order_line sol
                                                    INNER JOIN sale_order so ON sol.order_id = so.id
                                                    WHERE sol.product_id = pp.id
                                                    AND so.state IN ('sale', 'done')
                                                    AND so.date_order >= (
                                                        CURRENT_DATE - (
                                                            COALESCE(
                                                                (SELECT running_days FROM res_company WHERE id = %s),
                                                                90
                                                            ) || ' days'
                                                        )::INTERVAL
                                                    )
                                                ), 0) / 
                                                COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                            AS numeric), 2
                                        )
                                        ELSE 0
                                    END
                                ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                THEN 'B'
                                
                                ELSE 'C'
                            END
                        ) = 'A' THEN 'A'
                        
                        WHEN (
                            CASE 
                                WHEN (
                                    CASE 
                                        WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                        AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                        THEN ROUND(
                                            CAST(
                                                COALESCE((
                                                    SELECT SUM(sol.product_uom_qty)
                                                    FROM sale_order_line sol
                                                    INNER JOIN sale_order so ON sol.order_id = so.id
                                                    WHERE sol.product_id = pp.id
                                                    AND so.state IN ('sale', 'done')
                                                    AND so.date_order >= (
                                                        CURRENT_DATE - (
                                                            COALESCE(
                                                                (SELECT running_days FROM res_company WHERE id = %s),
                                                                90
                                                            ) || ' days'
                                                        )::INTERVAL
                                                    )
                                                ), 0) / 
                                                COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                            AS numeric), 2
                                        )
                                        ELSE 0
                                    END
                                ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                THEN 'A'
                                
                                WHEN (
                                    CASE 
                                        WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                        AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                        THEN ROUND(
                                            CAST(
                                                COALESCE((
                                                    SELECT SUM(sol.product_uom_qty)
                                                    FROM sale_order_line sol
                                                    INNER JOIN sale_order so ON sol.order_id = so.id
                                                    WHERE sol.product_id = pp.id
                                                    AND so.state IN ('sale', 'done')
                                                    AND so.date_order >= (
                                                        CURRENT_DATE - (
                                                            COALESCE(
                                                                (SELECT running_days FROM res_company WHERE id = %s),
                                                                90
                                                            ) || ' days'
                                                        )::INTERVAL
                                                    )
                                                ), 0) / 
                                                COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                            AS numeric), 2
                                        )
                                        ELSE 0
                                    END
                                ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                THEN 'B'
                                
                                ELSE 'C'
                            END
                        ) = 'C' 
                        AND (
                            CASE 
                                WHEN COALESCE((
                                    SELECT COUNT(DISTINCT so.partner_id)
                                    FROM sale_order_line sol
                                    INNER JOIN sale_order so ON sol.order_id = so.id
                                    WHERE sol.product_id = pp.id
                                    AND so.partner_id IS NOT NULL
                                    AND so.state IN ('sale', 'done')
                                    AND so.date_order >= (
                                        CURRENT_DATE - (
                                            COALESCE(
                                                (SELECT running_days FROM res_company WHERE id = %s),
                                                90
                                            ) || ' days'
                                        )::INTERVAL
                                    )
                                ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                THEN 'B'
                                ELSE ''
                            END
                        ) = '' THEN 'C'
                        
                        ELSE 'B'
                    END AS abc_class,
                    
                    -- Cover Months: 0.5 if abc_class == "A" else 0
                    CASE 
                        WHEN (
                            CASE 
                                WHEN (
                                    CASE 
                                        WHEN (
                                            CASE 
                                                WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                THEN ROUND(
                                                    CAST(
                                                        COALESCE((
                                                            SELECT SUM(sol.product_uom_qty)
                                                            FROM sale_order_line sol
                                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                                            WHERE sol.product_id = pp.id
                                                            AND so.state IN ('sale', 'done')
                                                            AND so.date_order >= (
                                                                CURRENT_DATE - (
                                                                    COALESCE(
                                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                                        90
                                                                    ) || ' days'
                                                                )::INTERVAL
                                                            )
                                                        ), 0) / 
                                                        COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                        (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                    AS numeric), 2
                                                )
                                                ELSE 0
                                            END
                                        ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                        THEN 'A'
                                        
                                        WHEN (
                                            CASE 
                                                WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                THEN ROUND(
                                                    CAST(
                                                        COALESCE((
                                                            SELECT SUM(sol.product_uom_qty)
                                                            FROM sale_order_line sol
                                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                                            WHERE sol.product_id = pp.id
                                                            AND so.state IN ('sale', 'done')
                                                            AND so.date_order >= (
                                                                CURRENT_DATE - (
                                                                    COALESCE(
                                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                                        90
                                                                    ) || ' days'
                                                                )::INTERVAL
                                                            )
                                                        ), 0) / 
                                                        COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                        (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                    AS numeric), 2
                                                )
                                                ELSE 0
                                            END
                                        ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                        THEN 'B'
                                        
                                        ELSE 'C'
                                    END
                                ) = 'A' THEN 'A'
                                
                                WHEN (
                                    CASE 
                                        WHEN (
                                            CASE 
                                                WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                THEN ROUND(
                                                    CAST(
                                                        COALESCE((
                                                            SELECT SUM(sol.product_uom_qty)
                                                            FROM sale_order_line sol
                                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                                            WHERE sol.product_id = pp.id
                                                            AND so.state IN ('sale', 'done')
                                                            AND so.date_order >= (
                                                                CURRENT_DATE - (
                                                                    COALESCE(
                                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                                        90
                                                                    ) || ' days'
                                                                )::INTERVAL
                                                            )
                                                        ), 0) / 
                                                        COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                        (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                    AS numeric), 2
                                                )
                                                ELSE 0
                                            END
                                        ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                        THEN 'A'
                                        
                                        WHEN (
                                            CASE 
                                                WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                THEN ROUND(
                                                    CAST(
                                                        COALESCE((
                                                            SELECT SUM(sol.product_uom_qty)
                                                            FROM sale_order_line sol
                                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                                            WHERE sol.product_id = pp.id
                                                            AND so.state IN ('sale', 'done')
                                                            AND so.date_order >= (
                                                                CURRENT_DATE - (
                                                                    COALESCE(
                                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                                        90
                                                                    ) || ' days'
                                                                )::INTERVAL
                                                            )
                                                        ), 0) / 
                                                        COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                        (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                    AS numeric), 2
                                                )
                                                ELSE 0
                                            END
                                        ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                        THEN 'B'
                                        
                                        ELSE 'C'
                                    END
                                ) = 'C' 
                                AND (
                                    CASE 
                                        WHEN COALESCE((
                                            SELECT COUNT(DISTINCT so.partner_id)
                                            FROM sale_order_line sol
                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                            WHERE sol.product_id = pp.id
                                            AND so.partner_id IS NOT NULL
                                            AND so.state IN ('sale', 'done')
                                            AND so.date_order >= (
                                                CURRENT_DATE - (
                                                    COALESCE(
                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                        90
                                                    ) || ' days'
                                                )::INTERVAL
                                            )
                                        ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                        THEN 'B'
                                        ELSE ''
                                    END
                                ) = '' THEN 'C'
                                
                                ELSE 'B'
                            END
                        ) = 'A' THEN 0.5
                        ELSE 0
                    END AS cover_months,
                    
                    -- Safety Buffer Pallets: 2 if abc_class == "A", 0.5 if abc_class == "B", else 0
                    CASE 
                        WHEN (
                            CASE 
                                WHEN (
                                    CASE 
                                        WHEN (
                                            CASE 
                                                WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                THEN ROUND(
                                                    CAST(
                                                        COALESCE((
                                                            SELECT SUM(sol.product_uom_qty)
                                                            FROM sale_order_line sol
                                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                                            WHERE sol.product_id = pp.id
                                                            AND so.state IN ('sale', 'done')
                                                            AND so.date_order >= (
                                                                CURRENT_DATE - (
                                                                    COALESCE(
                                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                                        90
                                                                    ) || ' days'
                                                                )::INTERVAL
                                                            )
                                                        ), 0) / 
                                                        COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                        (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                    AS numeric), 2
                                                )
                                                ELSE 0
                                            END
                                        ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                        THEN 'A'
                                        
                                        WHEN (
                                            CASE 
                                                WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                THEN ROUND(
                                                    CAST(
                                                        COALESCE((
                                                            SELECT SUM(sol.product_uom_qty)
                                                            FROM sale_order_line sol
                                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                                            WHERE sol.product_id = pp.id
                                                            AND so.state IN ('sale', 'done')
                                                            AND so.date_order >= (
                                                                CURRENT_DATE - (
                                                                    COALESCE(
                                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                                        90
                                                                    ) || ' days'
                                                                )::INTERVAL
                                                            )
                                                        ), 0) / 
                                                        COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                        (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                    AS numeric), 2
                                                )
                                                ELSE 0
                                            END
                                        ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                        THEN 'B'
                                        
                                        ELSE 'C'
                                    END
                                ) = 'A' THEN 'A'
                                
                                WHEN (
                                    CASE 
                                        WHEN (
                                            CASE 
                                                WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                THEN ROUND(
                                                    CAST(
                                                        COALESCE((
                                                            SELECT SUM(sol.product_uom_qty)
                                                            FROM sale_order_line sol
                                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                                            WHERE sol.product_id = pp.id
                                                            AND so.state IN ('sale', 'done')
                                                            AND so.date_order >= (
                                                                CURRENT_DATE - (
                                                                    COALESCE(
                                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                                        90
                                                                    ) || ' days'
                                                                )::INTERVAL
                                                            )
                                                        ), 0) / 
                                                        COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                        (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                    AS numeric), 2
                                                )
                                                ELSE 0
                                            END
                                        ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                        THEN 'A'
                                        
                                        WHEN (
                                            CASE 
                                                WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                THEN ROUND(
                                                    CAST(
                                                        COALESCE((
                                                            SELECT SUM(sol.product_uom_qty)
                                                            FROM sale_order_line sol
                                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                                            WHERE sol.product_id = pp.id
                                                            AND so.state IN ('sale', 'done')
                                                            AND so.date_order >= (
                                                                CURRENT_DATE - (
                                                                    COALESCE(
                                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                                        90
                                                                    ) || ' days'
                                                                )::INTERVAL
                                                            )
                                                        ), 0) / 
                                                        COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                        (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                    AS numeric), 2
                                                )
                                                ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                    THEN 'B'
                                    
                                    ELSE 'C'
                                END
                            ) = 'C' 
                            AND (
                                CASE 
                                    WHEN COALESCE((
                                        SELECT COUNT(DISTINCT so.partner_id)
                                        FROM sale_order_line sol
                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                        WHERE sol.product_id = pp.id
                                        AND so.partner_id IS NOT NULL
                                        AND so.state IN ('sale', 'done')
                                        AND so.date_order >= (
                                            CURRENT_DATE - (
                                                COALESCE(
                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                    90
                                                ) || ' days'
                                            )::INTERVAL
                                        )
                                    ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                    THEN 'B'
                                    ELSE ''
                                END
                            ) = '' THEN 'C'
                            
                            ELSE 'B'
                        END
                    ) = 'A' THEN 2
                    WHEN (
                        CASE 
                            WHEN (
                                CASE 
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                    THEN 'A'
                                    
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                    THEN 'B'
                                    
                                    ELSE 'C'
                                END
                            ) = 'A' THEN 'A'
                            
                            WHEN (
                                CASE 
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                    THEN 'A'
                                    
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                    THEN 'B'
                                    
                                    ELSE 'C'
                                END
                            ) = 'C' 
                            AND (
                                CASE 
                                    WHEN COALESCE((
                                        SELECT COUNT(DISTINCT so.partner_id)
                                        FROM sale_order_line sol
                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                        WHERE sol.product_id = pp.id
                                        AND so.partner_id IS NOT NULL
                                        AND so.state IN ('sale', 'done')
                                        AND so.date_order >= (
                                            CURRENT_DATE - (
                                                COALESCE(
                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                    90
                                                ) || ' days'
                                            )::INTERVAL
                                        )
                                    ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                    THEN 'B'
                                    ELSE ''
                                END
                            ) = '' THEN 'C'
                            
                            ELSE 'B'
                        END
                    ) = 'B' THEN 0.5
                    ELSE 0
                END AS safety_buffer_pallets,
                
                -- LT Months: lead_time_days / 30
                ROUND(
                    CAST(
                        COALESCE(
                            (
                                SELECT MAX(psi.delay)
                                FROM product_supplierinfo psi
                                WHERE psi.product_tmpl_id = pt.id
                                AND (psi.product_id IS NULL OR psi.product_id = pp.id)
                            ),
                            (SELECT default_lead_time_days FROM res_company WHERE id = %s),
                            0
                        ) / 30.0
                    AS numeric), 2
                ) AS lt_months,
                
                -- LT Demand Pallets: pallets_per_month * lt_months
                ROUND(
                    CAST(
                        (
                            CASE 
                                WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                THEN ROUND(
                                    CAST(
                                        COALESCE((
                                            SELECT SUM(sol.product_uom_qty)
                                            FROM sale_order_line sol
                                            INNER JOIN sale_order so ON sol.order_id = so.id
                                            WHERE sol.product_id = pp.id
                                            AND so.state IN ('sale', 'done')
                                            AND so.date_order >= (
                                                CURRENT_DATE - (
                                                    COALESCE(
                                                        (SELECT running_days FROM res_company WHERE id = %s),
                                                        90
                                                    ) || ' days'
                                                )::INTERVAL
                                            )
                                        ), 0) / 
                                        COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                        (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                    AS numeric), 2
                                )
                                ELSE 0
                            END
                        ) * 
                        (
                            COALESCE(
                                (
                                    SELECT MAX(psi.delay)
                                    FROM product_supplierinfo psi
                                    WHERE psi.product_tmpl_id = pt.id
                                    AND (psi.product_id IS NULL OR psi.product_id = pp.id)
                                ),
                                (SELECT default_lead_time_days FROM res_company WHERE id = %s),
                                0
                            ) / 30.0
                        )
                    AS numeric), 2
                ) AS lt_demand_pallets,
                -- Min Pallets: CEIL((lt_demand_pallets + safety_buffer_pallets) / 0.25) * 0.25 if abc_class in ("A", "B") else 0
                CASE 
                    WHEN (
                        CASE 
                            WHEN (
                                CASE 
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                    THEN 'A'
                                    
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                    THEN 'B'
                                    
                                    ELSE 'C'
                                END
                            ) = 'A' THEN 'A'
                            
                            WHEN (
                                CASE 
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                    THEN 'A'
                                    
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                    THEN 'B'
                                    
                                    ELSE 'C'
                                END
                            ) = 'C' 
                            AND (
                                CASE 
                                    WHEN COALESCE((
                                        SELECT COUNT(DISTINCT so.partner_id)
                                        FROM sale_order_line sol
                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                        WHERE sol.product_id = pp.id
                                        AND so.partner_id IS NOT NULL
                                        AND so.state IN ('sale', 'done')
                                        AND so.date_order >= (
                                            CURRENT_DATE - (
                                                COALESCE(
                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                    90
                                                ) || ' days'
                                            )::INTERVAL
                                        )
                                    ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                    THEN 'B'
                                    ELSE ''
                                END
                            ) = '' THEN 'C'
                            
                            ELSE 'B'
                        END
                    ) IN ('A', 'B')
                    THEN CEIL(
                        (
                            ROUND(
                                CAST(
                                    (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) * 
                                    (
                                        COALESCE(
                                            (
                                                SELECT MAX(psi.delay)
                                                FROM product_supplierinfo psi
                                                WHERE psi.product_tmpl_id = pt.id
                                                AND (psi.product_id IS NULL OR psi.product_id = pp.id)
                                            ),
                                            (SELECT default_lead_time_days FROM res_company WHERE id = %s),
                                            0
                                        ) / 30.0
                                    )
                                AS numeric), 2
                            )
                            +
                            (
                                CASE 
                                    WHEN (
                                        CASE 
                                            WHEN (
                                                CASE 
                                                    WHEN (
                                                        CASE 
                                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                            THEN ROUND(
                                                                CAST(
                                                                    COALESCE((
                                                                        SELECT SUM(sol.product_uom_qty)
                                                                        FROM sale_order_line sol
                                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                                        WHERE sol.product_id = pp.id
                                                                        AND so.state IN ('sale', 'done')
                                                                        AND so.date_order >= (
                                                                            CURRENT_DATE - (
                                                                                COALESCE(
                                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                                    90
                                                                                ) || ' days'
                                                                            )::INTERVAL
                                                                        )
                                                                    ), 0) / 
                                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                AS numeric), 2
                                                            )
                                                            ELSE 0
                                                        END
                                                    ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                                    THEN 'A'
                                                    
                                                    WHEN (
                                                        CASE 
                                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                            THEN ROUND(
                                                                CAST(
                                                                    COALESCE((
                                                                        SELECT SUM(sol.product_uom_qty)
                                                                        FROM sale_order_line sol
                                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                                        WHERE sol.product_id = pp.id
                                                                        AND so.state IN ('sale', 'done')
                                                                        AND so.date_order >= (
                                                                            CURRENT_DATE - (
                                                                                COALESCE(
                                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                                    90
                                                                                ) || ' days'
                                                                            )::INTERVAL
                                                                        )
                                                                    ), 0) / 
                                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                AS numeric), 2
                                                            )
                                                            ELSE 0
                                                        END
                                                    ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                                    THEN 'B'
                                                    
                                                    ELSE 'C'
                                                END
                                            ) = 'A' THEN 'A'
                                            
                                            WHEN (
                                                CASE 
                                                    WHEN (
                                                        CASE 
                                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                            THEN ROUND(
                                                                CAST(
                                                                    COALESCE((
                                                                        SELECT SUM(sol.product_uom_qty)
                                                                        FROM sale_order_line sol
                                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                                        WHERE sol.product_id = pp.id
                                                                        AND so.state IN ('sale', 'done')
                                                                        AND so.date_order >= (
                                                                            CURRENT_DATE - (
                                                                                COALESCE(
                                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                                    90
                                                                                ) || ' days'
                                                                            )::INTERVAL
                                                                        )
                                                                    ), 0) / 
                                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                AS numeric), 2
                                                            )
                                                            ELSE 0
                                                        END
                                                    ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                                    THEN 'A'
                                                    
                                                    WHEN (
                                                        CASE 
                                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                            THEN ROUND(
                                                                CAST(
                                                                    COALESCE((
                                                                        SELECT SUM(sol.product_uom_qty)
                                                                        FROM sale_order_line sol
                                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                                        WHERE sol.product_id = pp.id
                                                                        AND so.state IN ('sale', 'done')
                                                                        AND so.date_order >= (
                                                                            CURRENT_DATE - (
                                                                                COALESCE(
                                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                                    90
                                                                                ) || ' days'
                                                                            )::INTERVAL
                                                                        )
                                                                    ), 0) / 
                                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                AS numeric), 2
                                                            )
                                                            ELSE 0
                                                        END
                                                    ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                                    THEN 'B'
                                                    
                                                    ELSE 'C'
                                                END
                                            ) = 'C' 
                                            AND (
                                                CASE 
                                                    WHEN COALESCE((
                                                        SELECT COUNT(DISTINCT so.partner_id)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.partner_id IS NOT NULL
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                                    THEN 'B'
                                                    ELSE ''
                                                END
                                            ) = '' THEN 'C'
                                            
                                            ELSE 'B'
                                        END
                                    ) = 'A' THEN 2
                                    WHEN (
                                        CASE 
                                            WHEN (
                                                CASE 
                                                    WHEN (
                                                        CASE 
                                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                            THEN ROUND(
                                                                CAST(
                                                                    COALESCE((
                                                                        SELECT SUM(sol.product_uom_qty)
                                                                        FROM sale_order_line sol
                                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                                        WHERE sol.product_id = pp.id
                                                                        AND so.state IN ('sale', 'done')
                                                                        AND so.date_order >= (
                                                                            CURRENT_DATE - (
                                                                                COALESCE(
                                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                                    90
                                                                                ) || ' days'
                                                                            )::INTERVAL
                                                                        )
                                                                    ), 0) / 
                                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                AS numeric), 2
                                                            )
                                                            ELSE 0
                                                        END
                                                    ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                                    THEN 'A'
                                                    
                                                    WHEN (
                                                        CASE 
                                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                            THEN ROUND(
                                                                CAST(
                                                                    COALESCE((
                                                                        SELECT SUM(sol.product_uom_qty)
                                                                        FROM sale_order_line sol
                                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                                        WHERE sol.product_id = pp.id
                                                                        AND so.state IN ('sale', 'done')
                                                                        AND so.date_order >= (
                                                                            CURRENT_DATE - (
                                                                                COALESCE(
                                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                                    90
                                                                                ) || ' days'
                                                                            )::INTERVAL
                                                                        )
                                                                    ), 0) / 
                                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                AS numeric), 2
                                                            )
                                                            ELSE 0
                                                        END
                                                    ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                                    THEN 'B'
                                                    
                                                    ELSE 'C'
                                                END
                                            ) = 'A' THEN 'A'
                                            
                                            WHEN (
                                                CASE 
                                                    WHEN (
                                                        CASE 
                                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                            THEN ROUND(
                                                                CAST(
                                                                    COALESCE((
                                                                        SELECT SUM(sol.product_uom_qty)
                                                                        FROM sale_order_line sol
                                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                                        WHERE sol.product_id = pp.id
                                                                        AND so.state IN ('sale', 'done')
                                                                        AND so.date_order >= (
                                                                            CURRENT_DATE - (
                                                                                COALESCE(
                                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                                    90
                                                                                ) || ' days'
                                                                            )::INTERVAL
                                                                        )
                                                                    ), 0) / 
                                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                AS numeric), 2
                                                            )
                                                            ELSE 0
                                                        END
                                                    ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                                    THEN 'A'
                                                    
                                                    WHEN (
                                                        CASE 
                                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                            THEN ROUND(
                                                                CAST(
                                                                    COALESCE((
                                                                        SELECT SUM(sol.product_uom_qty) FROM sale_order_line sol
                                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                                        WHERE sol.product_id = pp.id
                                                                        AND so.state IN ('sale', 'done')
                                                                        AND so.date_order >= (
                                                                            CURRENT_DATE - (
                                                                                COALESCE(
                                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                                    90
                                                                                ) || ' days'
                                                                            )::INTERVAL
                                                                        )
                                                                    ), 0) / 
                                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                AS numeric), 2
                                                            )
                                                            ELSE 0
                                                        END
                                                    ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                                    THEN 'B'
                                                    
                                                    ELSE 'C'
                                                END
                                            ) = 'C' 
                                            AND (
                                                CASE 
                                                    WHEN COALESCE((
                                                        SELECT COUNT(DISTINCT so.partner_id)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.partner_id IS NOT NULL
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                                    THEN 'B'
                                                    ELSE ''
                                                END
                                            ) = '' THEN 'C'
                                            
                                            ELSE 'B'
                                        END
                                    ) = 'B' THEN 0.5
                                    ELSE 0
                                END
                            )
                        ) / 0.25
                    ) * 0.25
                    ELSE 0
                END AS min_pallets,
                -- Max Pallets
                CASE 
                    WHEN (
                        -- Check if abc_class is 'A' or 'B'
                        CASE 
                            WHEN (
                                CASE 
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                    THEN 'A'
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                    THEN 'B'
                                    ELSE 'C'
                                END
                            ) = 'A' THEN 'A'
                            WHEN (
                                CASE 
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                    THEN 'A'
                                    WHEN (
                                        CASE 
                                            WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                            AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                            THEN ROUND(
                                                CAST(
                                                    COALESCE((
                                                        SELECT SUM(sol.product_uom_qty)
                                                        FROM sale_order_line sol
                                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                                        WHERE sol.product_id = pp.id
                                                        AND so.state IN ('sale', 'done')
                                                        AND so.date_order >= (
                                                            CURRENT_DATE - (
                                                                COALESCE(
                                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                                    90
                                                                ) || ' days'
                                                            )::INTERVAL
                                                        )
                                                    ), 0) / 
                                                    COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                    (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                AS numeric), 2
                                            )
                                            ELSE 0
                                        END
                                    ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                    THEN 'B'
                                    ELSE 'C'
                                END
                            ) = 'C' 
                            AND (
                                CASE 
                                    WHEN COALESCE((
                                        SELECT COUNT(DISTINCT so.partner_id)
                                        FROM sale_order_line sol
                                        INNER JOIN sale_order so ON sol.order_id = so.id
                                        WHERE sol.product_id = pp.id
                                        AND so.partner_id IS NOT NULL
                                        AND so.state IN ('sale', 'done')
                                        AND so.date_order >= (
                                            CURRENT_DATE - (
                                                COALESCE(
                                                    (SELECT running_days FROM res_company WHERE id = %s),
                                                    90
                                                ) || ' days'
                                            )::INTERVAL
                                        )
                                    ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                    THEN 'B'
                                    ELSE ''
                                END
                            ) = '' THEN 'C'
                            ELSE 'B'
                        END
                    ) IN ('A', 'B')
                    THEN GREATEST(
                        -- CEILING part: if abc_class == "A": ceil(pallets_per_month * cover_months), elif abc_class == "B": max_pallet_b, else 0
                        CASE 
                            WHEN (
                                CASE 
                                    WHEN (
                                        CASE 
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                            THEN 'A'
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                            THEN 'B'
                                            ELSE 'C'
                                        END
                                    ) = 'A' THEN 'A'
                                    WHEN (
                                        CASE 
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                            THEN 'A'
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                            THEN 'B'
                                            ELSE 'C'
                                        END
                                    ) = 'C' 
                                    AND (
                                        CASE 
                                            WHEN COALESCE((
                                                SELECT COUNT(DISTINCT so.partner_id)
                                                FROM sale_order_line sol
                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                WHERE sol.product_id = pp.id
                                                AND so.partner_id IS NOT NULL
                                                AND so.state IN ('sale', 'done')
                                                AND so.date_order >= (
                                                    CURRENT_DATE - (
                                                        COALESCE(
                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                            90
                                                        ) || ' days'
                                                    )::INTERVAL
                                                )
                                            ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                            THEN 'B'
                                            ELSE ''
                                        END
                                    ) = '' THEN 'C'
                                    ELSE 'B'
                                END
                            ) = 'A'
                            THEN CEIL(
                                (
                                    CASE 
                                        WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                        AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                        THEN ROUND(
                                            CAST(
                                                COALESCE((
                                                    SELECT SUM(sol.product_uom_qty)
                                                    FROM sale_order_line sol
                                                    INNER JOIN sale_order so ON sol.order_id = so.id
                                                    WHERE sol.product_id = pp.id
                                                    AND so.state IN ('sale', 'done')
                                                    AND so.date_order >= (
                                                        CURRENT_DATE - (
                                                            COALESCE(
                                                                (SELECT running_days FROM res_company WHERE id = %s),
                                                                90
                                                            ) || ' days'
                                                        )::INTERVAL
                                                    )
                                                ), 0) / 
                                                COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                            AS numeric), 2
                                        )
                                        ELSE 0
                                    END
                                ) * 0.5
                            )
                            WHEN (
                                CASE 
                                    WHEN (
                                        CASE 
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                            THEN 'A'
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                            THEN 'B'
                                            ELSE 'C'
                                        END
                                    ) = 'A' THEN 'A'
                                    WHEN (
                                        CASE 
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                            THEN 'A'
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                            THEN 'B'
                                            ELSE 'C'
                                        END
                                    ) = 'C' 
                                    AND (
                                        CASE 
                                            WHEN COALESCE((
                                                SELECT COUNT(DISTINCT so.partner_id)
                                                FROM sale_order_line sol
                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                WHERE sol.product_id = pp.id
                                                AND so.partner_id IS NOT NULL
                                                AND so.state IN ('sale', 'done')
                                                AND so.date_order >= (
                                                    CURRENT_DATE - (
                                                        COALESCE(
                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                            90
                                                        ) || ' days'
                                                    )::INTERVAL
                                                )
                                            ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                            THEN 'B'
                                            ELSE ''
                                        END
                                    ) = '' THEN 'C'
                                    ELSE 'B'
                                END
                            ) = 'B'
                            THEN COALESCE((SELECT max_pallet_b FROM res_company WHERE id = %s), 0)
                            ELSE 0
                        END,
                        -- min_pallets (copy your existing min_pallets CASE logic here - abbreviated for brevity)
                        CASE 
                            WHEN (
                                CASE 
                                    WHEN (
                                        CASE 
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                            THEN 'A'
                                            
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                            THEN 'B'
                                            
                                            ELSE 'C'
                                        END
                                    ) = 'A' THEN 'A'
                                    
                                    WHEN (
                                        CASE 
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                            THEN 'A'
                                            
                                            WHEN (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                            THEN 'B'
                                            
                                            ELSE 'C'
                                        END
                                    ) = 'C' 
                                    AND (
                                        CASE 
                                            WHEN COALESCE((
                                                SELECT COUNT(DISTINCT so.partner_id)
                                                FROM sale_order_line sol
                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                WHERE sol.product_id = pp.id
                                                AND so.partner_id IS NOT NULL
                                                AND so.state IN ('sale', 'done')
                                                AND so.date_order >= (
                                                    CURRENT_DATE - (
                                                        COALESCE(
                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                            90
                                                        ) || ' days'
                                                    )::INTERVAL
                                                )
                                            ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                            THEN 'B'
                                            ELSE ''
                                        END
                                    ) = '' THEN 'C'
                                    
                                    ELSE 'B'
                                END
                            ) IN ('A', 'B')
                            THEN CEIL(
                                (
                                    ROUND(
                                        CAST(
                                            (
                                                CASE 
                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                    THEN ROUND(
                                                        CAST(
                                                            COALESCE((
                                                                SELECT SUM(sol.product_uom_qty)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) / 
                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                        AS numeric), 2
                                                    )
                                                    ELSE 0
                                                END
                                            ) * 
                                            (
                                                COALESCE(
                                                    (
                                                        SELECT MAX(psi.delay)
                                                        FROM product_supplierinfo psi
                                                        WHERE psi.product_tmpl_id = pt.id
                                                        AND (psi.product_id IS NULL OR psi.product_id = pp.id)
                                                    ),
                                                    (SELECT default_lead_time_days FROM res_company WHERE id = %s),
                                                    0
                                                ) / 30.0
                                            )
                                        AS numeric), 2
                                    )
                                    +
                                    (
                                        CASE 
                                            WHEN (
                                                CASE 
                                                    WHEN (
                                                        CASE 
                                                            WHEN (
                                                                CASE 
                                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                                    THEN ROUND(
                                                                        CAST(
                                                                            COALESCE((
                                                                                SELECT SUM(sol.product_uom_qty)
                                                                                FROM sale_order_line sol
                                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                                WHERE sol.product_id = pp.id
                                                                                AND so.state IN ('sale', 'done')
                                                                                AND so.date_order >= (
                                                                                    CURRENT_DATE - (
                                                                                        COALESCE(
                                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                                            90
                                                                                        ) || ' days'
                                                                                    )::INTERVAL
                                                                                )
                                                                            ), 0) / 
                                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                        AS numeric), 2
                                                                    )
                                                                    ELSE 0
                                                                END
                                                            ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                                            THEN 'A'
                                                            
                                                            WHEN (
                                                                CASE 
                                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                                    THEN ROUND(
                                                                        CAST(
                                                                            COALESCE((
                                                                                SELECT SUM(sol.product_uom_qty)
                                                                                FROM sale_order_line sol
                                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                                WHERE sol.product_id = pp.id
                                                                                AND so.state IN ('sale', 'done')
                                                                                AND so.date_order >= (
                                                                                    CURRENT_DATE - (
                                                                                        COALESCE(
                                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                                            90
                                                                                        ) || ' days'
                                                                                    )::INTERVAL
                                                                                )
                                                                            ), 0) / 
                                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                        AS numeric), 2
                                                                    )
                                                                    ELSE 0
                                                                END
                                                            ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                                            THEN 'B'
                                                            
                                                            ELSE 'C'
                                                        END
                                                    ) = 'A' THEN 'A'
                                                    
                                                    WHEN (
                                                        CASE 
                                                            WHEN (
                                                                CASE 
                                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                                    THEN ROUND(
                                                                        CAST(
                                                                            COALESCE((
                                                                                SELECT SUM(sol.product_uom_qty)
                                                                                FROM sale_order_line sol
                                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                                WHERE sol.product_id = pp.id
                                                                                AND so.state IN ('sale', 'done')
                                                                                AND so.date_order >= (
                                                                                    CURRENT_DATE - (
                                                                                        COALESCE(
                                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                                            90
                                                                                        ) || ' days'
                                                                                    )::INTERVAL
                                                                                )
                                                                            ), 0) / 
                                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                        AS numeric), 2
                                                                    )
                                                                    ELSE 0
                                                                END
                                                            ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                                            THEN 'A'
                                                            
                                                            WHEN (
                                                                CASE 
                                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                                    THEN ROUND(
                                                                        CAST(
                                                                            COALESCE((
                                                                                SELECT SUM(sol.product_uom_qty)
                                                                                FROM sale_order_line sol
                                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                                WHERE sol.product_id = pp.id
                                                                                AND so.state IN ('sale', 'done')
                                                                                AND so.date_order >= (
                                                                                    CURRENT_DATE - (
                                                                                        COALESCE(
                                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                                            90
                                                                                        ) || ' days'
                                                                                    )::INTERVAL
                                                                                )
                                                                            ), 0) / 
                                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                        AS numeric), 2
                                                                    )
                                                                    ELSE 0
                                                                END
                                                            ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                                            THEN 'B'
                                                            
                                                            ELSE 'C'
                                                        END
                                                    ) = 'C' 
                                                    AND (
                                                        CASE 
                                                            WHEN COALESCE((
                                                                SELECT COUNT(DISTINCT so.partner_id)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.partner_id IS NOT NULL
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                                            THEN 'B'
                                                            ELSE ''
                                                        END
                                                    ) = '' THEN 'C'
                                                    
                                                    ELSE 'B'
                                                END
                                            ) = 'A' THEN 2
                                            WHEN (
                                                CASE 
                                                    WHEN (
                                                        CASE 
                                                            WHEN (
                                                                CASE 
                                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                                    THEN ROUND(
                                                                        CAST(
                                                                            COALESCE((
                                                                                SELECT SUM(sol.product_uom_qty)
                                                                                FROM sale_order_line sol
                                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                                WHERE sol.product_id = pp.id
                                                                                AND so.state IN ('sale', 'done')
                                                                                AND so.date_order >= (
                                                                                    CURRENT_DATE - (
                                                                                        COALESCE(
                                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                                            90
                                                                                        ) || ' days'
                                                                                    )::INTERVAL
                                                                                )
                                                                            ), 0) / 
                                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                        AS numeric), 2
                                                                    )
                                                                    ELSE 0
                                                                END
                                                            ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                                            THEN 'A'
                                                            
                                                            WHEN (
                                                                CASE 
                                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                                    THEN ROUND(
                                                                        CAST(
                                                                            COALESCE((
                                                                                SELECT SUM(sol.product_uom_qty)
                                                                                FROM sale_order_line sol
                                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                                WHERE sol.product_id = pp.id
                                                                                AND so.state IN ('sale', 'done')
                                                                                AND so.date_order >= (
                                                                                    CURRENT_DATE - (
                                                                                        COALESCE(
                                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                                            90
                                                                                        ) || ' days'
                                                                                    )::INTERVAL
                                                                                )
                                                                            ), 0) / 
                                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                        AS numeric), 2
                                                                    )
                                                                    ELSE 0
                                                                END
                                                            ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                                            THEN 'B'
                                                            
                                                            ELSE 'C'
                                                        END
                                                    ) = 'A' THEN 'A'
                                                    
                                                    WHEN (
                                                        CASE 
                                                            WHEN (
                                                                CASE 
                                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                                    THEN ROUND(
                                                                        CAST(
                                                                            COALESCE((
                                                                                SELECT SUM(sol.product_uom_qty)
                                                                                FROM sale_order_line sol
                                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                                WHERE sol.product_id = pp.id
                                                                                AND so.state IN ('sale', 'done')
                                                                                AND so.date_order >= (
                                                                                    CURRENT_DATE - (
                                                                                        COALESCE(
                                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                                            90
                                                                                        ) || ' days'
                                                                                    )::INTERVAL
                                                                                )
                                                                            ), 0) / 
                                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                        AS numeric), 2
                                                                    )
                                                                    ELSE 0
                                                                END
                                                            ) >= COALESCE((SELECT velocity_class_a FROM res_company WHERE id = %s), 10)
                                                            THEN 'A'
                                                            
                                                            WHEN (
                                                                CASE 
                                                                    WHEN COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 0) > 0
                                                                    AND COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) > 0
                                                                    THEN ROUND(
                                                                        CAST(
                                                                            COALESCE((
                                                                                SELECT SUM(sol.product_uom_qty) FROM sale_order_line sol
                                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                                WHERE sol.product_id = pp.id
                                                                                AND so.state IN ('sale', 'done')
                                                                                AND so.date_order >= (
                                                                                    CURRENT_DATE - (
                                                                                        COALESCE(
                                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                                            90
                                                                                        ) || ' days'
                                                                                    )::INTERVAL
                                                                                )
                                                                            ), 0) / 
                                                                            COALESCE(pt.pallet, (SELECT default_pallet_size FROM res_company WHERE id = %s), 1) /
                                                                            (COALESCE((SELECT running_days FROM res_company WHERE id = %s), 90) / 30.0)
                                                                        AS numeric), 2
                                                                    )
                                                                    ELSE 0
                                                                END
                                                            ) >= COALESCE((SELECT velocity_class_b FROM res_company WHERE id = %s), 5)
                                                            THEN 'B'
                                                            
                                                            ELSE 'C'
                                                        END
                                                    ) = 'C' 
                                                    AND (
                                                        CASE 
                                                            WHEN COALESCE((
                                                                SELECT COUNT(DISTINCT so.partner_id)
                                                                FROM sale_order_line sol
                                                                INNER JOIN sale_order so ON sol.order_id = so.id
                                                                WHERE sol.product_id = pp.id
                                                                AND so.partner_id IS NOT NULL
                                                                AND so.state IN ('sale', 'done')
                                                                AND so.date_order >= (
                                                                    CURRENT_DATE - (
                                                                        COALESCE(
                                                                            (SELECT running_days FROM res_company WHERE id = %s),
                                                                            90
                                                                        ) || ' days'
                                                                    )::INTERVAL
                                                                )
                                                            ), 0) >= COALESCE((SELECT breadth FROM res_company WHERE id = %s), 0)
                                                            THEN 'B'
                                                            ELSE ''
                                                        END
                                                    ) = '' THEN 'C'
                                                    
                                                    ELSE 'B'
                                                END
                                            ) = 'B' THEN 0.5
                                            ELSE 0
                                        END
                                    )
                                ) / 0.25
                            ) * 0.25
                            ELSE 0
                        END 
                    )
                    ELSE 0
                END AS max_pallets
            FROM
                product_product pp
                INNER JOIN product_template pt ON pp.product_tmpl_id = pt.id
            WHERE
                pt.type IN ('product', 'consu')
                AND pp.active = TRUE
        )
