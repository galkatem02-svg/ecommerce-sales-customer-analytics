WITH payment_by_order AS (
    SELECT
        order_id,
        SUM(payment_value) AS total_payment
    FROM staging.order_payments_clean
    GROUP BY order_id
),
monthly_sales AS (
    SELECT
        DATE_TRUNC(
            'month',
            o.order_purchase_timestamp
        )::date AS order_month,
        COUNT(DISTINCT o.order_id) AS total_orders,
        SUM(COALESCE(p.total_payment, 0)) AS monthly_payment_value
    FROM staging.orders_clean o
    LEFT JOIN payment_by_order p
        ON o.order_id = p.order_id
    GROUP BY 1
),
monthly_calendar AS (
    SELECT
        GENERATE_SERIES(
            (SELECT MIN(order_month) FROM monthly_sales),
            (SELECT MAX(order_month) FROM monthly_sales),
            INTERVAL '1 month'
        )::date AS order_month
),
monthly_data AS (
    SELECT
        c.order_month,
        COALESCE(m.total_orders, 0) AS total_orders,
        COALESCE(m.monthly_payment_value, 0) AS monthly_payment_value
    FROM monthly_calendar c
    LEFT JOIN monthly_sales m
        ON c.order_month = m.order_month
),
monthly_growth AS (
    SELECT
        *,
        LAG(total_orders) OVER (
            ORDER BY order_month
        ) AS previous_month_orders,
        LAG(monthly_payment_value) OVER (
            ORDER BY order_month
        ) AS previous_month_payment
    FROM monthly_data
)
SELECT
    order_month,
    total_orders,
    previous_month_orders,
    ROUND(
        (100.0 * (total_orders - previous_month_orders)
        / NULLIF(previous_month_orders, 0))::numeric,
        2
    ) AS order_growth_pct,
    ROUND(monthly_payment_value::numeric, 2)
        AS monthly_payment_value,
    ROUND(previous_month_payment::numeric, 2)
        AS previous_month_payment,
    ROUND(
        (100.0 * (monthly_payment_value - previous_month_payment)
        / NULLIF(previous_month_payment, 0))::numeric,
        2
    ) AS payment_growth_pct
FROM monthly_growth
ORDER BY order_month;

----------------------------





WITH payment_by_order AS (
    SELECT
        order_id,
        SUM(payment_value) AS total_payment
    FROM staging.order_payments_clean
    GROUP BY order_id
),
monthly_sales AS (
    SELECT
        DATE_TRUNC(
            'month',
            o.order_purchase_timestamp
        )::date AS order_month,
        COUNT(DISTINCT o.order_id) AS total_orders,
        SUM(COALESCE(p.total_payment, 0)) AS monthly_payment_value
    FROM staging.orders_clean o
    LEFT JOIN payment_by_order p
        ON o.order_id = p.order_id
    GROUP BY 1
),
monthly_calendar AS (
    SELECT
        GENERATE_SERIES(
            (SELECT MIN(order_month) FROM monthly_sales),
            (SELECT MAX(order_month) FROM monthly_sales),
            INTERVAL '1 month'
        )::date AS order_month
),
monthly_data AS (
    SELECT
        c.order_month,
        COALESCE(m.total_orders, 0) AS total_orders,
        COALESCE(m.monthly_payment_value, 0) AS monthly_payment_value,
        COALESCE(m.monthly_payment_value,0)/NULLIF(m.total_orders,0) as monthly_aov
    FROM monthly_calendar c
    LEFT JOIN monthly_sales m
        ON c.order_month = m.order_month
),
monthly_growth AS (
    SELECT
        *,
        LAG(monthly_aov) OVER (
            ORDER BY order_month
        ) AS previous_month_aov
    FROM monthly_data
)
SELECT
    order_month,
    ROUND(monthly_aov::numeric, 2) AS monthly_aov,
    ROUND(previous_month_aov::numeric, 2) AS previous_month_aov,
    ROUND(
        (
            100.0 * (monthly_aov - previous_month_aov)
            / NULLIF(previous_month_aov, 0)
        )::numeric,
        2
    ) AS aov_growth_pct
FROM monthly_growth
ORDER BY order_month;