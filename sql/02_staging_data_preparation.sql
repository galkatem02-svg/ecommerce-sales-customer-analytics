create schema if not exists staging;

--=============orders==============
create table staging.orders_clean as
select 
	trim(order_id) as order_id,
	trim(customer_id) as customer_id,
	lower(trim(order_status) ) as order_status,
	nullif(trim(order_purchase_timestamp),'')::timestamp as order_purchase_timestamp,
	nullif(TRIM(order_approved_at),'')::timestamp as order_approved_at,
	nullif(TRIM(order_delivered_carrier_date),'')::timestamp  as order_delivered_carrier_date,
	nullif(TRIM(order_delivered_customer_date),'')::timestamp  as order_delivered_customer_date,
	nullif(TRIM(order_estimated_delivery_date),'')::timestamp  as order_estimated_delivery_date
from raw.orders;
	
--summary of timestamp anomalitites

select 
	case
		when order_delivered_customer_date is null then 'missing customer delivery date'
		when order_delivered_carrier_date is null then 'missing carrier date'
		when order_delivered_customer_date < order_delivered_carrier_date
		then 'customer date before carrier date'
		else 'valid timestamp sequence'
	end as data_quality_issue,
	count(*) as total_orders
from staging.orders_clean oc 
where order_status = 'delivered'
group by 1
order by total_orders desc;
	
--=============customers==============
create table staging.customers_clean as
select
	trim(customer_id) as customer_id,
	trim(customer_unique_id) as customer_unique_id,
	nullif(trim(customer_zip_code_prefix),'' ) as customer_zip_code_prefix,
	lower(nullif(trim(customer_city),'' ) ) as customer_city,
	lower(nullif(trim(customer_state),'' ) ) as customer_state
from raw.customers;

--===========order_items=============
create table staging.order_items_clean as
select
	trim(order_id) as order_id,
	order_item_id,
	trim(product_id) as product_id,
	trim(seller_id) as seller_id,
	nullif(TRIM(shipping_limit_date),'')::timestamp  as shipping_limit_date,
	price, freight_value
from raw.order_items;

--============order_payments========
create table staging.order_payments_clean as
select
	trim(order_id) as order_id,
	payment_sequential,
	LOWER(NULLIF(TRIM(payment_type), '')) AS payment_type,
    payment_installments,
    payment_value
from raw.order_payments;

select count(*) from raw.order_reviews;

--====== order_reviews =====----
create table staging.order_reviews_clean as
select
	trim(review_id) as review_id, 
	trim(order_id) as order_id,
	review_score,
	nullif(BTRIM(review_comment_title), '' ) as review_commment_title,
	nullif(BTRIM(review_comment_message), '' ) as review_commment_message,
	nullif(trim(review_creation_date),'' )::timestamp as review_creation_date,
	nullif(trim(review_answer_timestamp),'' )::timestamp as review_answer_timestamp
from raw.order_reviews;


select count(*) as total_records,
	count(distinct review_id) as unique_review_id,
	count(distinct order_id) as unique_order_id,
	
	count(*) filter(where review_id is null or trim(review_id) ='') as missing_review_id,
	count(*) filter(where order_id is null or trim(order_id) ='') as missing_order_id,
	
	count(*) filter(where review_score is null) as missing_review_score,
	count(*) filter(where review_creation_date is null) as missing_creation_date,
	count(*) filter(where review_answer_timestamp is null) as  missing_answer_timestamp
from staging.order_reviews_clean;

--investigating possible duplicates--

SELECT
    COUNT(*) AS duplicated_review_ids,
    SUM(total_records) AS records_with_duplicated_ids,
    SUM(total_records - 1) AS excess_records,
    MAX(total_records) AS max_occurrences
FROM (
    SELECT
        review_id,
        COUNT(*) AS total_records
    FROM staging.order_reviews_clean
    GROUP BY review_id
    HAVING COUNT(*) > 1
) duplicates;

SELECT
    review_id,
    order_id,
    review_score,
    review_commment_title,
    review_commment_message,
    review_creation_date,
    review_answer_timestamp
FROM staging.order_reviews_clean
WHERE review_id IN (
    SELECT review_id
    FROM staging.order_reviews_clean
    GROUP BY review_id
    HAVING COUNT(*) > 1
)
ORDER BY review_id, order_id
LIMIT 30;

--deduplicating
delete from staging.order_reviews_clean a
using staging.order_reviews_clean b 
where a.review_id = b.review_id 
	 and a.ctid > b.ctid;\
	 
alter table staging.order_reviews_clean 
rename column review_commment_title to review_comment_title;

alter table staging.order_reviews_clean 
rename column review_commment_message to review_comment_message;
--========products=======-----
create table staging.products_clean as
select 
	trim(product_id) as product_id,
	nullif(BTRIM(product_category_name),'') as product_category_name,
	product_name_lenght as product_name_lenght,
	product_description_lenght as product_description_lenght,
	product_photos_qty, product_weight_g, product_length_cm, product_height_cm, 
	product_width_cm
from raw.products;
--======= sellers =======--
create table staging.sellers_clear as
select
	nullif(trim(seller_id),'' ) as seller_id,
	nullif(trim(seller_zip_code_prefix),'' ) as seller_zip_code_prefix,
	nullif(trim(seller_city),'' ) as seller_city,
	nullif(trim(seller_state),'' ) as seller_state
from raw.sellers;

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT seller_id) AS unique_seller_ids,
    COUNT(*) FILTER (WHERE seller_id IS NULL) AS missing_seller_id,
    COUNT(*) FILTER (WHERE seller_zip_code_prefix IS NULL) AS missing_zip_prefix,
    COUNT(*) FILTER (WHERE seller_city IS NULL) AS missing_city,
    COUNT(*) FILTER (WHERE seller_state IS NULL) AS missing_state
FROM staging.sellers_clear;
