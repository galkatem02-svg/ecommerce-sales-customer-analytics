---- product overview ----

select count(*) as total_products,
	count(distinct product_id) as unique_products,
	count(distinct product_category_name) as unique_categories,
	count(*) filter( where product_category_name is null) as missing_categories 
from staging.products_clean;


-----which product categories generate the most sales-----
select
	coalesce(p.product_category_name, 'unknown') as product_category,
	count(*) as items_sold,
	count(distinct oi.order_id) as total_orders,
	round(sum(oi.price)::numeric ,2) as product_value,
	round((SUM(oi.price)/count(*))::numeric 
	,2) as average_item_price
from staging.order_items_clean oi
join staging.products_clean p on p.product_id = oi.product_id 
group by p.product_category_name 
order by product_value   desc;

-----Average number of items per order by product category
select 
	coalesce(p.product_category_name, 'unknown'),
	count(*) as total_items,
	count(distinct oi.order_id) as total_orders,
	round(count(*)::numeric / nullif(count(distinct oi.order_id),0 ), 2) as avg_items_per_order
from staging.order_items_clean oi 
join staging.products_clean p on oi.product_id  = p.product_id 
group by p.product_category_name 
order by avg_items_per_order  desc;

---which product generate the highest product value---
SELECT
    oi.product_id,
    p.product_category_name,
    COUNT(*) AS items_sold,
    COUNT(DISTINCT oi.order_id) AS total_orders,
    ROUND(SUM(oi.price)::numeric, 2) AS product_value
FROM staging.order_items_clean oi
JOIN staging.products_clean p
    ON oi.product_id = p.product_id
GROUP BY
    oi.product_id,
    p.product_category_name
ORDER BY product_value DESC
LIMIT 20;

--top product by quantity sold -----
SELECT
    oi.product_id,
    p.product_category_name,
    COUNT(*) AS items_sold,
    COUNT(DISTINCT oi.order_id) AS total_orders,
    ROUND(SUM(oi.price)::numeric, 2) AS product_value
FROM staging.order_items_clean oi
JOIN staging.products_clean p
    ON oi.product_id = p.product_id
GROUP BY
    oi.product_id,
    p.product_category_name
ORDER BY items_sold DESC
LIMIT 10;

--which product categories contribute the most to the overall product sales value?----

with category_sales as( 
	select 
		coalesce(p.product_category_name, 'unknown') as product_category,
		sum(oi.price) as product_value
	from staging.order_items_clean oi 
	join staging.products_clean p on p.product_id  =oi.product_id 
	group by p.product_category_name 
)
select product_category,
	round( product_value::NUMERIC , 2) as product_value,
	round((100.0*product_value/sum(product_value) over())::NUMERIC ,2) as contribution_percentage
from category_sales 
order by product_value desc;

