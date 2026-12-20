---checking where our customers table was created
select table_schema, table_name from information_schema.tables
where table_name = 'customers';

---couting total customers record
select count(*) as total_records
from raw.customers;

--- preview the first 10 records
select * from raw.customers 
limit 10;

--checking whether table exists
select table_schema, table_name from information_schema.tables 
where table_schema ='raw' and table_name = 'geolocation';


--counting total records in geolocation table
select count(*) as total_records from raw.geolocation;

--- the first 10 records
select * from raw.geolocation 
limit 10;

-- checking missing values
select count(*) as total_rows, 
	count(*) filter(where geolocation_zip_code_prefix is null) as missing_zip,
	count(*) filter(where geolocation_lat is null) as missing_lat,
	count(*) filter(where geolocation_lng is null) as missing_lng,
	count(*) filter(where geolocation_city is null) as missing_city,
	count(*) filter(where geolocation_state is null) as missing_state
from raw.geolocation;

--checking coordinate validity: lat(-90,90) long(-180,180)

select count(*) as invalid_coordinates
from raw.geolocation 
where geolocation_lat  not between -90 and 90
	or geolocation_lng not between -180 and 180;

--checking duplicates
select geolocation_zip_code_prefix, count(*) as occurrences
from raw.geolocation 
group by geolocation_zip_code_prefix 
having count(*)>1
order by occurrences desc limit 10;

--counting unique zip prfixes
select count(distinct geolocation_zip_code_prefix) as unique_zip_prefix,
count(*) as total_records, count(*)-count(distinct geolocation_zip_code_prefix) as additional_records
from raw.geolocation;

--checking exact duplicate records
select geolocation_zip_code_prefix,
geolocation_lat, geolocation_lng, geolocation_city, geolocation_state,
count(*) as occurrences
from raw.geolocation
group by geolocation_zip_code_prefix, geolocation_lat, geolocation_lng, geolocation_city,geolocation_state
having count(*)>1
order by occurrences desc limit 10;



-- Quantify exact duplicate records

WITH duplicate_groups AS (
    SELECT
        geolocation_zip_code_prefix,
        geolocation_lat,
        geolocation_lng,
        geolocation_city,
        geolocation_state,
        COUNT(*) AS occurrences
    FROM raw.geolocation
    GROUP BY
        geolocation_zip_code_prefix,
        geolocation_lat,
        geolocation_lng,
        geolocation_city,
        geolocation_state
    HAVING COUNT(*) > 1
)
SELECT
    COUNT(*) AS duplicate_groups,
    SUM(occurrences) AS records_in_duplicate_groups,
    SUM(occurrences - 1) AS excess_duplicate_records
FROM duplicate_groups;


create schema if not exists staging;

create table staging.geolocation_clean as
select distinct * from raw.geolocation;

select count(*) as total_records from staging.geolocation_clean;

SELECT
    COUNT(*) AS remaining_duplicate_groups
FROM (
    SELECT
        geolocation_zip_code_prefix,
        geolocation_lat,
        geolocation_lng,
        geolocation_city,
        geolocation_state
    FROM staging.geolocation_clean
    GROUP BY
        geolocation_zip_code_prefix,
        geolocation_lat,
        geolocation_lng,
        geolocation_city,
        geolocation_state
    HAVING COUNT(*) > 1
) AS duplicates;


--row count check

select 'customers' as table_name, count(*) as total_rows
from raw.customers 
union all
select 'geolocation', count(*) from staging.geolocation_clean 
union all 
select 'products', count(*) from raw.products
union all 
select 'order_items', count(*) from raw.order_items
union all 
select 'order_payments', count(*) from raw.order_payments
union all
select 'orders', count(*) from raw.orders
union all 
select 'product_category', count(*) from raw.product_category 
union all 
select 'order_reviews', count(*) from raw.order_reviews 
union all
select 'sellers', count(*) from raw.sellers;

----customers----
--data quality check
select count(*) as total_records, 
	count(*) filter(where customer_id is null) as missing_customer_id,
	count(*) filter(where customer_unique_id is null) as missing_unique_id,
	count(*) filter(where customer_zip_code_prefix is null) as missing_zip,
	count(*) filter(where customer_city is null) as missing_city,
	count(*) filter(where customer_state is null) as missing_state
from raw.customers;
--duplicate check
select customer_id, count(*) as total_records
from raw.customers
group by customer_id 
having count(*) >1;

---products----
select count(*) as total_records, 
	count(*) filter(where product_id is null) as missing_product_id,
	count(*) filter(where product_category_name is null) as missing_category,
	count(*) filter(where product_category_name = '') as no_category,
	count(*) filter(where product_photos_qty is null) as missing_photo,
	count(*) filter(where product_photos_qty = 0) as zero_photo,
	count(*) filter(where product_weight_g is null) as missing_weight,
	count(*) filter(where product_length_cm is null) as missing_length,
	count(*) filter(where product_height_cm is null) as missing_height,
	count(*) filter(where product_width_cm is null) as missing_width,
	count(*) filter(where product_description_lenght is null) as missing_description,
	count(*) filter(where product_description_lenght = 0) as zero_description
from raw.products;
--duplicate check
select product_id, count(*) as total_records
from raw.products
group by product_id 
having count(*) >1;

select product_id, product_category_name, product_photos_qty, product_description_lenght
from raw.products
where product_category_name is null or product_photos_qty is null 
limit 20;

select * from raw.products 
where product_height_cm is null or 
product_length_cm is null or 
product_weight_g is null or 
product_width_cm is null ;

---verifying if all of the missing values are same products

SELECT
    COUNT(*) AS total_missing,
    COUNT(*) FILTER (
        WHERE product_category_name = ''
          AND product_photos_qty IS NULL
          AND product_description_lenght IS NULL
    ) AS missing_all_three,
    COUNT(*) FILTER (
        WHERE product_category_name IS NULL
          AND product_photos_qty IS NULL
    ) AS missing_category_and_photo
FROM raw.products;

SELECT
    product_id,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
FROM raw.products
WHERE product_weight_g IS NULL
   OR product_length_cm IS NULL
   OR product_height_cm IS NULL
   OR product_width_cm IS NULL;


-----sellers----
select count(*) filter(where seller_id is null) as missing_seller_id,
count(*) filter(where seller_zip_code_prefix is null) as missing_zip,
count(*) filter(where seller_city is null) as missing_city,
count(*) filter(where seller_state is null) as missing_state
from raw.sellers;

select seller_id, count(*) as total_records
from raw.sellers
group by seller_id 
having count(*) >1;

select seller_zip_code_prefix,
count(distinct seller_city) as city_count, 
count(distinct seller_state) as state_count
from raw.sellers
group by seller_zip_code_prefix 
having count(distinct seller_city) >1 or count(distinct seller_state)>1;

SELECT DISTINCT
    s.seller_zip_code_prefix,
    s.seller_city,
    s.seller_state,
    g.geolocation_state
FROM raw.sellers s
JOIN raw.geolocation g
    ON s.seller_zip_code_prefix =
       g.geolocation_zip_code_prefix
WHERE UPPER(TRIM(s.seller_state))
      <> UPPER(TRIM(g.geolocation_state))
ORDER BY s.seller_zip_code_prefix;

SELECT
    geolocation_zip_code_prefix,
    COUNT(*) AS total_records,
    COUNT(DISTINCT geolocation_state) AS state_count,
    STRING_AGG(
        DISTINCT geolocation_state,
        ', '
    ) AS states
FROM raw.geolocation
GROUP BY geolocation_zip_code_prefix
HAVING COUNT(DISTINCT geolocation_state) > 1
ORDER BY state_count DESC, total_records DESC;

WITH geo_state AS (
    SELECT
        geolocation_zip_code_prefix,
        MIN(UPPER(TRIM(geolocation_state))) AS geo_state
    FROM raw.geolocation
    GROUP BY geolocation_zip_code_prefix
    HAVING COUNT(
        DISTINCT UPPER(TRIM(geolocation_state))
    ) = 1
)
SELECT
    s.seller_zip_code_prefix,
    s.seller_city,
    s.seller_state,
    g.geo_state
FROM raw.sellers s
JOIN geo_state g
    ON s.seller_zip_code_prefix =
       g.geolocation_zip_code_prefix
WHERE UPPER(TRIM(s.seller_state)) <> g.geo_state
ORDER BY s.seller_zip_code_prefix;

SELECT
    geolocation_zip_code_prefix,
    geolocation_lat,
    geolocation_lng,
    geolocation_city,
    geolocation_state
FROM raw.geolocation
WHERE geolocation_zip_code_prefix IN (
    '21210',
    '21320',
    '29101',
    '31160'
)
ORDER BY geolocation_zip_code_prefix;

SELECT
    geolocation_zip_code_prefix,
    COUNT(*) AS total_records,
    COUNT(DISTINCT geolocation_city) AS city_count,
    COUNT(DISTINCT geolocation_state) AS state_count,
    MIN(geolocation_state) AS state
FROM raw.geolocation
WHERE geolocation_zip_code_prefix IN (
    '21210',
    '21320',
    '29101',
    '31160'
)
GROUP BY geolocation_zip_code_prefix
ORDER BY geolocation_zip_code_prefix;

---order items
select count(*) filter(where order_id is null) as missing_order_id,
count(*) filter(where order_item_id is null) as missing_order_item_id,
count(*) filter(where product_id is null) as missing_product_id,
count(*) filter(where seller_id is null) as missing_seller_id,
count(*) filter(where shipping_limit_date is null) as missing_limit_date,
count(*) filter(where price is null) as missing_price,
count(*) filter(where freight_value is null) as missing_freight
from raw.order_items;

select order_item_id, count(*) as total_records 
from raw.order_items
group by order_item_id 
having count(*)>1;

select order_id, order_item_id, count(*) as total_records 
from raw.order_items
group by order_id, order_item_id
having count(*)>1;



-- order payments---
select count(*) filter(where order_id is null) as missing_order_id,
count(*) filter(where payment_sequential is null) as missing_sequential,
count(*) filter(where payment_type is null) as missing_type,
count(*) filter(where payment_installments is null) as missing_installments,
count(*) filter(where payment_value is null) as missing_value
from raw.order_payments;

select order_id, count(*) as total_records
from raw.order_payments
group by order_id 
having count(*) >1
limit 10;

--if order_id and payment_sequential unique

select order_id, payment_sequential, count(*) as total_records
from raw.order_payments
group by order_id, payment_sequential 
having count(*) >1;

---referential integrity
select count(*) filter( where o.order_id is null) as unmatched_orders 
from raw.order_payments op 
left join raw.orders o on o.order_id = op.order_id;
--suspicious payments
select count(*) filter(where payment_value <= 0) as non_positive_payment,
count(*) filter(where payment_installments <=0) as non_positive_installments,
min(payment_value) as min_payment,
max(payment_value)as max_payment,
min(payment_installments) as min_installments,
max(payment_installments)as max_installments
from raw.order_payments;

select * from raw.order_payments 
where payment_value <= 0 order by payment_value ;

select * from raw.order_payments 
where payment_installments <= 0 order by payment_installments ;
--the suspcicious credit card payment with 0 installments
select op.order_id, op.payment_sequential,
op.payment_type, op.payment_installments,
o.order_status, o.order_purchase_timestamp
from raw.order_payments op 
left join raw.orders o on o.order_id=op.order_id 
where op.payment_installments =0;

--to check whether that suspicious installments have other paymnet records
select * from raw.order_payments 
where order_id in (select order_id from raw.order_payments where payment_installments =0)
order by order_id;

select payment_type, count(*) as total_records,
round(count(*) *100.0/sum(count(*)) over() ) as percentage,
min(payment_value) as min_payment,
max(payment_value)as max_payment
from raw.order_payments
group by payment_type 
order by total_records desc;

SELECT *
FROM raw.order_payments
WHERE payment_type = 'not_defined';
----orders-----

select count(*) filter(where order_id is null) as missing_order_id,
count(*) filter(where customer_id is null) as missing_customer_id,
count(*) filter(where order_status is null) as missing_order_status,
count(*) filter(where order_purchase_timestamp is null) as missing_purchase_time,
count(*) filter(where order_approved_at is null) as missing_approved_at,
count(*) filter(where order_delivered_carrier_date is null) as missing_carrier_date,
count(*) filter(where order_delivered_customer_date is null) as missing_customer_date,
count(*) filter(where order_estimated_delivery_date is null) as missing_estimated_date
from raw.orders;

select order_id, count(*) as total_records
from raw.orders
group by order_id 
having count(*) >1;

select order_status, count(*) as total_orders,
round(count(*)*100/SUM(count(*)) over(), 2) as percentage
from raw.orders 
group by order_status 
order by total_orders desc;


select 
COUNT(*) FILTER (WHERE nullif(trim(order_approved_at),'')::timestamp < nullif(trim(order_purchase_timestamp),'')::timestamp) 
AS approval_before_purchase,
COUNT(*) FILTER (WHERE  nullif(trim(order_delivered_carrier_date),'')::timestamp < nullif(trim(order_approved_at),'')::timestamp) 
AS carrier_before_approval,
COUNT(*) FILTER (WHERE nullif(trim(order_delivered_customer_date),'')::timestamp < nullif(trim(order_delivered_carrier_date),'')::timestamp) 
AS delivery_before_carrier,
COUNT(*) FILTER (WHERE nullif(trim(order_delivered_customer_date),'')::timestamp <  nullif(trim(order_purchase_timestamp),'')::timestamp) 
AS delivery_before_purchase
FROM raw.orders;

SELECT
    COUNT(*) FILTER (
        WHERE TRIM(order_approved_at) = ''
    ) AS empty_approved_at,
    COUNT(*) FILTER (
        WHERE TRIM(order_delivered_carrier_date) = ''
    ) AS empty_carrier_date,
    COUNT(*) FILTER (
        WHERE TRIM(order_delivered_customer_date) = ''
    ) AS empty_customer_date,
    COUNT(*) FILTER (
        WHERE TRIM(order_estimated_delivery_date) = ''
    ) AS empty_estimated_date
FROM raw.orders;

-- investigating 1359 records where the carrier date preceds approval 
select order_id, order_status, order_purchase_timestamp,
order_approved_at, order_delivered_carrier_date 
from raw.orders 
where nullif(trim(order_delivered_carrier_date),'')::timestamp  < nullif(trim(order_approved_at ),'')::TIMESTAMP
limit 20;

--investigating delivey inconsitencies
select order_id, order_status, order_delivered_carrier_date , order_delivered_customer_date 
from raw.orders
where nullif(trim(order_delivered_customer_date),'')::timestamp  < nullif(trim(order_delivered_carrier_date ),'')::TIMESTAMP
limit 20;

-- checking the size of disrepancies

select 'carrier before approval' as issue, count(*) as affected_orders,
round(
AVG( extract(epoch from(nullif(trim(order_approved_at),'')::timestamp 
- nullif(trim(order_delivered_carrier_date),'' )::timestamp)
)/3600 --converting sec to hours
)::numeric, 2) as avg_difference_hours,
round( max(
extract(epoch from(nullif(trim(order_approved_at),'' )::timestamp - 
nullif(trim(order_delivered_carrier_date),'')::timestamp
)  )/3600
)::numeric,2 
) as max_difference_hours from raw.orders 
where nullif(trim(order_delivered_carrier_date),'')::timestamp  < nullif(trim(order_approved_at ),'')::TIMESTAMP
union all 
select 'customer delivery before carrier', count(*), 
ROUND(
        AVG(
            EXTRACT(EPOCH FROM (
                NULLIF(TRIM(order_delivered_carrier_date), '')::timestamp
                -
                NULLIF(TRIM(order_delivered_customer_date), '')::timestamp
            )) / 3600
        )::numeric, 2
    ),
    ROUND(
        MAX(
            EXTRACT(EPOCH FROM (
                NULLIF(TRIM(order_delivered_carrier_date), '')::timestamp
                -
                NULLIF(TRIM(order_delivered_customer_date), '')::timestamp
            )) / 3600
        )::numeric, 2
    )
 FROM raw.orders
WHERE
    NULLIF(TRIM(order_delivered_customer_date), '')::timestamp
    <
    NULLIF(TRIM(order_delivered_carrier_date), '')::timestamp;


--checking whether these disrepancies concentrated in particulat order statuses

select order_status, 
COUNT(*) FILTER (WHERE  nullif(trim(order_delivered_carrier_date),'')::timestamp < nullif(trim(order_approved_at),'')::timestamp) 
AS carrier_before_approval,
COUNT(*) FILTER (WHERE nullif(trim(order_delivered_customer_date),'')::timestamp < nullif(trim(order_delivered_carrier_date),'')::timestamp) 
AS delivery_before_carrier,
count(*) as total_orders
from raw.orders group by order_status 
order by carrier_before_approval desc;


----referential integriy check ------
select count(*) filter(where o.order_id is null) as unmatched_orders,
count(*) filter(where p.product_id is null)as unmatched_products,
count(*) filter(where s.seller_id is null)as unmatched_sellers
from raw.order_items oi
left join raw.orders o on o.order_id = oi.order_id
left join raw.products p on p.product_id = oi.product_id
left join raw.sellers s on s.seller_id = oi.seller_id;

