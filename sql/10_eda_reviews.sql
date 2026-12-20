----overall overview----
select 
	count(*) as total_records,
	count(distinct review_id) as unique_reviews,
	count(distinct order_id) as orders_with_reviews,
	count(*) filter(where review_score is null) as missing_review_score,
	count(*) filter(where review_score not between 1 and 5) as invalid_review_scores
from staging.order_reviews_clean;

--average customer review score ---
select count(*) as total_reviews,
	round(AVG(review_score)::numeric ,2) as average_score,
	round(PERCENTILE_CONT(0.5) within group(order by review_score)::numeric,1) as median_score,
	round(MIN(review_score)::numeric ,2) as min_score,
	round(MAX(review_score)::numeric ,2) as max_score
from staging.order_reviews_clean;

--rating distribution-----
select review_score,
	count(*) as number_of_reviews,
	round((100.0*count(*)/SUM(count(*)) over() )::numeric ,2) as review_pct 
from staging.order_reviews_clean 
group by 1 order by 1;


---- breakdown of the scores ---
select
	case 
		when review_score in (4,5) then 'Positive'
		when review_score = 3 then 'Neutral'
		when review_score in (2,1) then 'Negative'
	end as review_category,
	count(*) as number_of_reviews,
	round((100.0*count(*)/sum(count(*)) over() )::numeric ,2) as review_pct 
from staging.order_reviews_clean
group by 1
order by MIN(review_score) DESC; 

---review scores by product category -----

with order_categories as(
	select distinct oi.order_id,
		coalesce(p.product_category_name, 'unknown') as product_category
	from staging.order_items_clean oi 
	join staging.products_clean p 
		on p.product_id = oi.product_id 
		)
select 
	oc.product_category,
	count(distinct r.review_id) as review_records,
	round(AVG(r.review_score)::numeric, 2) as avg_review_score,
	count(distinct r.review_id) filter (where r.review_score<=2) as negative_reviews,
	round((100.0*count(distinct r.review_id)filter(where r.review_score<=2)/nullif(count(distinct r.review_id),0) 
		)::numeric,2 ) as negative_review_pct
from staging.order_reviews_clean r 
join order_categories oc on oc.order_id  = r.order_id 
where r.review_score  between 1 and 5
group by oc.product_category 
having count(distinct r.review_id)>100
order by avg_review_score  desc;




---does delivery performance affect customer satisfaction -----
select
	case 
		when o.order_delivered_customer_date> o.order_estimated_delivery_date then 'late_delivery'
		else 'on_time_delivery'
	end as delivery_status,
	count(*) as number_of_reviews,
	round(AVG(r.review_score)::NUMERIC ,2) as avg_review_score,
	count(*) filter(where r.review_score<=2) as negatve_reviews,
	round((100.0*count(*) filter(where r.review_score<=2)/count(*) )::numeric ,2) as negative_reviews_pct 
from staging.order_reviews_clean r 
join staging.orders_clean o on o.order_id = r.order_id 
where o.order_status = 'delivered'
	and o.order_delivered_customer_date is not null 
	and o.order_estimated_delivery_date is not null
group by 1 
order by 1;

--does the length of the delay matter ----
WITH late_reviews AS (
    SELECT
        r.review_score,
        EXTRACT(
            EPOCH FROM (
                o.order_delivered_customer_date
                - o.order_estimated_delivery_date
            )
        ) / 86400 AS delay_days
    FROM staging.order_reviews_clean r
    JOIN staging.orders_clean o
        ON r.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date
          > o.order_estimated_delivery_date
),
delay_groups AS (
    SELECT
        CASE
            WHEN delay_days <= 3 THEN '0-3 days'
            WHEN delay_days <= 7 THEN '3-7 days'
            WHEN delay_days <= 14 THEN '7-14 days'
            WHEN delay_days <= 30 THEN '14-30 days'
            ELSE 'Above 30 days'
        END AS delay_range,
        review_score
    FROM late_reviews
)
SELECT
    delay_range,
    COUNT(*) AS number_of_reviews,
    ROUND(AVG(review_score)::numeric, 2)
        AS avg_review_score,
    COUNT(*) FILTER (
        WHERE review_score <= 2
    ) AS negative_reviews,
    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE review_score <= 2
        ) / COUNT(*),
        2
    ) AS negative_review_pct
FROM delay_groups
GROUP BY delay_range
ORDER BY
    CASE delay_range
        WHEN '0-3 days' THEN 1
        WHEN '3-7 days' THEN 2
        WHEN '7-14 days' THEN 3
        WHEN '14-30 days' THEN 4
        ELSE 5
    END;

--seller response to customer review-----
select
	count(*) as total_reviews,
	count(*) filter(where review_answer_timestamp is not null) as answered_reviews,
	count(*) filter(where review_answer_timestamp is null) as unanswered_reviews,
	round(avg(extract(epoch from(review_answer_timestamp-review_creation_date ) )/86400
	)::numeric ,2) as avg_response_days,
	round(percentile_cont(0.5) within group(order by 
	extract(epoch from(review_answer_timestamp-review_creation_date ) )/86400 )::numeric ,2) as median_response_days 
from staging.order_reviews_clean;



	