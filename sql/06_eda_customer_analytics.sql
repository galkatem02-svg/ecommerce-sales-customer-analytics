---customer analytics-----


----customers overview----

select 
	count(*) as total_customer_records,
	count(distinct customer_unique_id) as unique_customer,
	count(distinct customer_id) as unique_customer_ids
from staging.customers_clean;

--how many orders each customer place---

select c.customer_unique_id,
	count(distinct o.order_id) as total_orders
from staging.customers_clean c 
join staging.orders_clean o
on c.customer_id = o.customer_id 
group by c.customer_unique_id 
order by total_orders desc;

---order frequency----
with customer_orders as( 
 select c.customer_unique_id,
 count(distinct o.order_id) as total_orders
 from staging.customers_clean c
 join staging.orders_clean o on c.customer_id = o.customer_id 
 group by c.customer_unique_id 
)
select 
	total_orders,
	count(*) as number_of_customers,
	round( (count(*) *100.0 / sum(count(*)) over())::numeric,4) as customer_percentage
from customer_orders 
group by total_orders 
order by total_orders;

--- repeat customer rate ----
with customer_orders as( 
 select c.customer_unique_id,
 count(distinct o.order_id) as total_orders
 from staging.customers_clean c
 join staging.orders_clean o on c.customer_id = o.customer_id 
 group by c.customer_unique_id 
)
select count(*) as total_customers,
	count(*) filter(where total_orders =1) as one_time_customers,
	count(*) filter(where total_orders >1) as repeat_customers,
	round(((100.0* (count(*) filter(where total_orders >1)))/count(*) )::numeric
	,2) as repeat_customer_rate
from customer_orders;


---- average orders per customer ---
with customer_orders as( 
 select c.customer_unique_id,
 count(distinct o.order_id) as total_orders
 from staging.customers_clean c
 join staging.orders_clean o on c.customer_id = o.customer_id 
 group by c.customer_unique_id 
)
select 
	round(AVG(total_orders),2 ) as avg_orders_per_customer,
	round(MIN(total_orders),2 ) as min_orders_per_customer,
	round(MAX(total_orders),2 ) as max_orders_per_customer
from customer_orders;

----how much payment each customer generate ----
with payment_by_order as( 
	select order_id, sum(payment_value) as total_payment
	from staging.order_payments_clean 
	group by order_id 
),
customer_spending as ( 
select 
	 c.customer_unique_id, sum(coalesce(total_payment,0)) as total_spending
from staging.orders_clean o 
join staging.customers_clean c on o.customer_id = c.customer_id 
left join payment_by_order p on p.order_id = o.order_id 
group by c.customer_unique_id 
)
select
	round(AVG(total_spending)::numeric,2) as avg_customer_spending,
	round(MIN(total_spending)::numeric,4) as min_customer_spending,
	round(MAX(total_spending)::numeric,2) as max_customer_spending,
	round( (PERCENTILE_CONT(0.5) within group( order  by total_spending) )::numeric, 2 ) as median_spending
from customer_spending;

---customer spendig distribution -----
with payment_by_order as( 
	select order_id, sum(payment_value) as total_payment
	from staging.order_payments_clean 
	group by order_id 
),
customer_spending as ( 
select 
	 c.customer_unique_id, sum(coalesce(total_payment,0)) as total_spending
from staging.orders_clean o 
join staging.customers_clean c on o.customer_id = c.customer_id 
left join payment_by_order p on p.order_id = o.order_id 
group by c.customer_unique_id 
), 
spending_segments as ( 
	select 
		case 
			when total_spending<= 100 then 'R$0-100'
			when total_spending <= 250 then 'R$100-250'
			when total_spending <=500 then 'R$250-500'
			when total_spending <=1000 then 'R$500-1,000'
			else 'above R$1,000'
		end as spending_segment
	from customer_spending 
)
select spending_segment, count(*) as number_of_customers,
	round( 100.0 * count(*) / sum(count(*) ) over()
	,2) as customer_percentage
from spending_segments 
group by spending_segment 
order by 
	case spending_segment 
		when 'R$0-100' then  1
		when 'R$100-250' then 2
		when 'R$250-500' then 3
		when 'R$500-1,000' then 4
		else 5
	end;

-----customer geographic distribution -----
select customer_state,
	count(distinct customer_unique_id) as unique_customers,
	round( 
	(100.0*count(distinct customer_unique_id)/SUM(count(distinct customer_unique_id)) over() )::numeric
	,2) as customer_percentage
from staging.customers_clean
group by customer_state 
order by unique_customers desc;
