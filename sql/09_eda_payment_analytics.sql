----===========Payment analytics============---------


--payment method distribution
select payment_type,
	count(*) as payment_records,
	count(distinct order_id) as unique_orders,
	round((100.0 *count(*)/SUM(count(*)) over() )::NUMERIC,2) as payment_record_percentage,
	round( (sum(payment_value) )::numeric,2 ) as total_payment_value,
	round( (AVG(payment_value) )::numeric ,2) as avg_payment_value
from staging.order_payments_clean
group by payment_type 
order by payment_records desc;



----How do customers distribute their credit-card payments across installment plans?
select payment_installments,
	count(*) as payment_records,
	round((100.0*count(*)/sum(count(*) ) over() )::numeric ,2) as payment_percentage,
	round( (sum(payment_value) )::numeric,2 ) as total_payment_value
from staging.order_payments_clean
where payment_type = 'credit_card'
group by payment_installments 
order by payment_installments desc;

-- installment distribution summary
select count(*) as valid_payment_records,
	round((avg(payment_installments) )::numeric,2) as avg_payment_installments,
	percentile_cont(0.5) within group(order by payment_installments) as median_installments,
	round((100.0*count(*)filter(where payment_installments =1)/count(*) )::numeric ,2) as single_installment_percentage,
	round((100.0* count(*)filter(where payment_installments>1)/count(*) )::numeric ,2) as multiple_installment_percentage
from staging.order_payments_clean
where payment_type = 'credit_card'
	and payment_installments >0;

--payment method trends---
select
	date_trunc('month', o.order_purchase_timestamp)::date as order_month,
	p.payment_type,
	count(*) as payment_records, 
	round((sum(p.payment_value) )::numeric ,2) as monthly_payment_value
from staging.orders_clean o
join staging.order_payments_clean p on p.order_id =o.order_id 
group by 1, p.payment_type 
order by order_month, p.payment_type;

-- monthly payment-method share
with monthly_method_sales as ( 
select
	date_trunc('month', o.order_purchase_timestamp)::date as order_month,
	p.payment_type,
	round((sum(p.payment_value) )::numeric ,2) as monthly_payment_value
from staging.orders_clean o
join staging.order_payments_clean p on p.order_id =o.order_id 
group by 1, 2
)
select order_month, payment_type,
	round(monthly_payment_value::numeric,2) as monthly_payment_value,
	round((100.0* monthly_payment_value/sum(monthly_payment_value) over(partition by order_month)  )::numeric,
	2 ) as monthly_payment_share_pct
from monthly_method_sales
order by order_month , payment_type ;

----average payment per order
--if order uses both voucher and credit card, it appears once in each methods results: order counts not additive
with order_method_payments as (
	select order_id, payment_type, sum(payment_value) as method_payment_value
	from staging.order_payments_clean
	group by order_id, payment_type 
)
select 
	payment_type,
	count(*) as orders_using_method,
	round(AVG(method_payment_value)::numeric,2 ) as avg_payment_per_order,
	round(SUM(method_payment_value)::numeric, 2 )as total_payment_value
from order_method_payments 
group by payment_type 
ORDER BY avg_payment_per_order DESC;












