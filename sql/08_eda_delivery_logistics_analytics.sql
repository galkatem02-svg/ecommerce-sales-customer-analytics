--=========Delivery and logistics ======== =------

--average delivery time
select 
	count(*) as delivered_orders,
	round( ( 
	AVG(extract(epoch from(order_delivered_customer_date - order_purchase_timestamp)
	)/86400 )
	)::numeric
	,2) as avg_delivery_days,
	round(percentile_cont(0.5) within group(
	order by extract(epoch from(order_delivered_customer_date - order_purchase_timestamp) )/86400 )::numeric 
	,2) as median_delivery_days,
	round(
	min(extract(epoch from(order_delivered_customer_date - order_purchase_timestamp)
	)/86400 )::numeric,2) as min_delivery_days,
	round(
	max(extract(epoch from(order_delivered_customer_date - order_purchase_timestamp)
	)/86400 )
	::numeric
	,2) as max_delivery_days
from staging.orders_clean
where order_status ='delivered' and order_purchase_timestamp is not null 
	and order_delivered_customer_date is not null;

---delvery days distribution
WITH delivery_times AS (
    SELECT
        EXTRACT(
            EPOCH FROM (
                order_delivered_customer_date
                - order_purchase_timestamp
            )
        ) / 86400 AS delivery_days
    FROM staging.orders_clean
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp IS NOT NULL
      AND order_delivered_customer_date IS NOT NULL
)
SELECT
    CASE
        WHEN delivery_days <= 5 THEN '0-5 days'
        WHEN delivery_days <= 10 THEN '5-10 days'
        WHEN delivery_days <= 15 THEN '10-15 days'
        WHEN delivery_days <= 20 THEN '15-20 days'
        WHEN delivery_days <= 30 THEN '20-30 days'
        ELSE 'Above 30 days'
    END AS delivery_range,
    COUNT(*) AS number_of_orders,
    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        2
    ) AS order_percentage
FROM delivery_times
GROUP BY 1
ORDER by MIN(delivery_days);

--- on time vs late delivery ----
select count(*) as delivered_orders,
	count(*) filter(where order_delivered_customer_date <= order_estimated_delivery_date) as on_time_orders,
	count(*) filter(where order_delivered_customer_date > order_estimated_delivery_date) as late_orders,
	round( (100.0 * count(*) filter(where order_delivered_customer_date <= order_estimated_delivery_date)/count(*) )::numeric
	, 2 ) as on_time_percentage,
	round( (100.0 * count(*) filter(where order_delivered_customer_date > order_estimated_delivery_date)/count(*) )::numeric
	, 2 ) as late_percentage
FROM staging.orders_clean
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
  AND order_estimated_delivery_date IS NOT NULL;

----severity of late deliveries ----
select 
	count(*) as late_orders,
	round(AVG(extract(epoch from(order_delivered_customer_date - order_estimated_delivery_date) )
	/86400 )::numeric,2 ) as avg_delay_days,
	round(percentile_cont(0.5) within group(
	order by extract(epoch from(order_delivered_customer_date - order_estimated_delivery_date) )
	/86400 )::numeric,2) as median_delay_days,
	round(MIN(extract(epoch from(order_delivered_customer_date - order_estimated_delivery_date) )
	/86400 )::numeric,2 ) as min_delay_days,
	round(MAX(extract(epoch from(order_delivered_customer_date - order_estimated_delivery_date) )
	/86400 )::numeric,2 ) as max_delay_days
from staging.orders_clean
where order_status = 'delivered'
	and order_delivered_customer_date > order_estimated_delivery_date;

--distriburtion of late deliveries
with late_delivery as(
	select extract(epoch from(order_delivered_customer_date - order_estimated_delivery_date) )/86400 as delay_days
	from staging.orders_clean
	where order_status = 'delivered'
		and order_delivered_customer_date > order_estimated_delivery_date
)
select
	 case
	 	when delay_days <= 3 then '0-3 days'
	 	when delay_days <= 7 then '3-7 days'
	 	when delay_days <= 14 then '7-14 days'
	 	when delay_days <= 30 then '14-30 days'
	 	else 'above 30 days'
	 end as delay_range,
	 count(*) as number_of_orders,
	 round((100.0*count(*)/sum(count(*)) over() ),2 ) as order_pct
from late_delivery
group by 1
order by min(delay_days);
	 
----monthly delivery performance----
select 
	date_trunc('month', order_purchase_timestamp)::date as order_month,
	count(*) as delivered_orders,
	count(*) filter(where order_delivered_customer_date
              > order_estimated_delivery_date) as late_orders,
    round((100.0*count(*)filter(where order_delivered_customer_date> order_estimated_delivery_date
    )/count(*) 
    )::numeric  ,2) as late_delivery_percentage
from staging.orders_clean 
where order_status = 'delivered'
 and order_delivered_customer_date is not null
 and order_estimated_delivery_date is not null
group by 1
order by 1;
-----geographic delivery performance ----
SELECT
    c.customer_state,
    COUNT(*) AS delivered_orders,
    ROUND(
        AVG(
            EXTRACT(EPOCH FROM (
                o.order_delivered_customer_date
                - o.order_purchase_timestamp
            )) / 86400
        )::numeric,
        2
    ) AS avg_delivery_days,
    COUNT(*) FILTER (
        WHERE o.order_delivered_customer_date
              > o.order_estimated_delivery_date
    ) AS late_orders,
    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE o.order_delivered_customer_date
                  > o.order_estimated_delivery_date
        ) / COUNT(*),
        2
    ) AS late_delivery_pct
FROM staging.orders_clean o
JOIN staging.customers_clean c
    ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
  AND o.order_estimated_delivery_date IS NOT NULL
  AND o.order_purchase_timestamp IS NOT NULL
GROUP BY c.customer_state
ORDER BY avg_delivery_days DESC;

--- which states have the most late orders -----
SELECT
    c.customer_state,
    COUNT(*) AS delivered_orders,
    COUNT(*) FILTER (
        WHERE o.order_delivered_customer_date
              > o.order_estimated_delivery_date
    ) AS late_orders,
    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE o.order_delivered_customer_date
                  > o.order_estimated_delivery_date
        ) / COUNT(*),
        2
    ) AS late_delivery_pct
FROM staging.orders_clean o
JOIN staging.customers_clean c
    ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
  AND o.order_estimated_delivery_date IS NOT NULL
GROUP BY c.customer_state
ORDER BY late_orders DESC;



