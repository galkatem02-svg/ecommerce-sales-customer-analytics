--- overall performance of the e-commerce business-----

with payment_by_order as( 
select order_id, sum(payment_value) as total_payment
from staging.order_payments_clean
group by order_id
),
business_data as( 
select
	o.order_id, o.order_status, c.customer_unique_id, 
	coalesce(p.total_payment, 0) as total_payment
from staging.orders_clean o
left join staging.customers_clean c on o.customer_id = c.customer_id
left join payment_by_order p on p.order_id = o.order_id
)
select 
	count(distinct order_id) as total_orders,
	count(distinct customer_unique_id) as unique_customers, 
	count(distinct order_id) filter(where order_status = 'delivered') as delivered_orders,
	count(distinct order_id) filter(where order_status = 'canceled') as canceled_orders,
	round(sum(total_payment)::numeric, 2 ) as total_payment_value,
	round(sum(total_payment) filter(where order_status = 'delivered')::numeric, 2 ) as delviered_payment_value,
	round( (sum(total_payment)filter(where order_status ='delivered')
	/nullif(count(distinct order_id)filter(where order_status = 'delivered'),0) )::numeric, 2 ) as delivered_aov
from business_data;
	

----order status distribution-----
select order_status, 
count(*) as total_orders, 
round(100.0*count(*) / sum(count(*)) over(),2 ) as percentage
from staging.orders_clean
group by order_status 
order by total_orders desc;

/*
BUSINESS OVERVIEW — INITIAL FINDINGS

Total orders: 99,441
Unique customers: 96,096
Delivered orders: 96,478
Canceled orders: 625
Total payment value: R$16,009,100
Delivered payment value: R$15,422,600
Delivered AOV: R$159.86

Order status:
Delivered: 97.02%
Shipped: 1.11%
Canceled: 0.63%
Unavailable: 0.61%
Invoiced: 0.32%
Processing: 0.30%
Created: 0.01%
Approved: 0.00%

Note: Payment value includes freight.
*/