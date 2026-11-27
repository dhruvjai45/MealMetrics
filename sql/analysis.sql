-- Named independent PostgreSQL/SQLite statements.
-- name: overview
SELECT COUNT(*) AS sessions,COUNT(DISTINCT s.user_id) AS active_users,COUNT(o.order_id) AS submitted_orders,
 SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END) AS completed_orders,
 ROUND(100.0*SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END)/COUNT(*),2) AS conversion_pct,
 ROUND(SUM(CASE WHEN o.status='completed' THEN o.amount_paise ELSE 0 END)/100.0,2) AS gmv_inr,
 ROUND(AVG(CASE WHEN o.status='completed' THEN o.amount_paise END)/100.0,2) AS aov_inr,
 ROUND(100.0*SUM(CASE WHEN o.status='payment_failed' THEN 1 ELSE 0 END)/NULLIF(COUNT(o.order_id),0),2) AS payment_failure_pct,
 ROUND(100.0*SUM(CASE WHEN o.status='cancelled' THEN 1 ELSE 0 END)/NULLIF(SUM(CASE WHEN o.status IN ('completed','cancelled') THEN 1 ELSE 0 END),0),2) AS cancellation_pct
FROM sessions s LEFT JOIN orders o ON s.session_id=o.session_id;
-- name: funnel
WITH stages AS (SELECT 1 AS stage_order,'app_open' AS event_name UNION ALL SELECT 2,'menu_view' UNION ALL SELECT 3,'add_to_cart' UNION ALL SELECT 4,'checkout_started' UNION ALL SELECT 5,'order_submitted' UNION ALL SELECT 6,'payment_success' UNION ALL SELECT 7,'order_completed'),
counts AS (SELECT st.stage_order,st.event_name,COUNT(DISTINCT e.session_id) AS sessions FROM stages st LEFT JOIN app_events e ON st.event_name=e.event_name GROUP BY st.stage_order,st.event_name),
metrics AS (SELECT *,LAG(sessions) OVER(ORDER BY stage_order) AS previous_sessions,FIRST_VALUE(sessions) OVER(ORDER BY stage_order) AS entry_sessions FROM counts)
SELECT stage_order,event_name,sessions,ROUND(100.0*sessions/NULLIF(entry_sessions,0),2) AS overall_pct,ROUND(100.0*sessions/NULLIF(previous_sessions,0),2) AS step_conversion_pct,previous_sessions-sessions AS dropoff_sessions FROM metrics ORDER BY stage_order;
-- name: funnel_by_site
WITH counts AS (SELECT st.site_name,e.event_name,COUNT(DISTINCT e.session_id) AS sessions FROM app_events e JOIN sessions s ON e.session_id=s.session_id JOIN sites st ON s.site_id=st.site_id WHERE e.event_name IN ('app_open','menu_view','add_to_cart','checkout_started','order_submitted','payment_success','order_completed') GROUP BY st.site_name,e.event_name)
SELECT c.site_name,c.event_name,c.sessions,ROUND(100.0*c.sessions/NULLIF(b.sessions,0),2) AS overall_pct FROM counts c JOIN counts b ON c.site_name=b.site_name AND b.event_name='app_open' ORDER BY c.site_name,c.event_name;
-- name: cohort_retention
WITH ordered AS (SELECT DISTINCT s.user_id,s.month_start,s.month_index FROM sessions s JOIN orders o ON s.session_id=o.session_id WHERE o.status='completed'),
firsts AS (SELECT user_id,MIN(month_start) AS cohort_month,MIN(month_index) AS cohort_index FROM ordered GROUP BY user_id),
cohorts AS (SELECT cohort_month,cohort_index,COUNT(*) AS cohort_size FROM firsts GROUP BY cohort_month,cohort_index),months AS (SELECT DISTINCT month_index FROM sessions),
activity AS (SELECT f.cohort_month,o.month_index-f.cohort_index AS month_number,COUNT(*) AS retained_users FROM ordered o JOIN firsts f ON o.user_id=f.user_id GROUP BY f.cohort_month,o.month_index-f.cohort_index)
SELECT c.cohort_month,m.month_index-c.cohort_index AS month_number,c.cohort_size,COALESCE(a.retained_users,0) AS retained_users,ROUND(100.0*COALESCE(a.retained_users,0)/c.cohort_size,2) AS retention_pct FROM cohorts c JOIN months m ON m.month_index>=c.cohort_index LEFT JOIN activity a ON a.cohort_month=c.cohort_month AND a.month_number=m.month_index-c.cohort_index ORDER BY c.cohort_month,month_number;
-- name: repeat_purchase
WITH per_user AS (SELECT s.user_id,COUNT(*) AS orders FROM sessions s JOIN orders o ON s.session_id=o.session_id WHERE o.status='completed' GROUP BY s.user_id)
SELECT COUNT(*) AS ordering_users,SUM(CASE WHEN orders>=2 THEN 1 ELSE 0 END) AS repeat_users,ROUND(100.0*SUM(CASE WHEN orders>=2 THEN 1 ELSE 0 END)/COUNT(*),2) AS repeat_user_pct FROM per_user;
-- name: rfm_scores
WITH metrics AS (SELECT s.user_id,(SELECT MAX(day_index)+1 FROM sessions)-MAX(s.day_index) AS recency_days,COUNT(*) AS frequency,SUM(o.amount_paise)/100.0 AS monetary_inr FROM sessions s JOIN orders o ON s.session_id=o.session_id WHERE o.status='completed' GROUP BY s.user_id),scores AS (SELECT *,NTILE(5) OVER(ORDER BY recency_days DESC,user_id) AS r_score,NTILE(5) OVER(ORDER BY frequency,user_id) AS f_score,NTILE(5) OVER(ORDER BY monetary_inr,user_id) AS m_score FROM metrics)
SELECT *,CASE WHEN r_score>=4 AND f_score>=4 AND m_score>=4 THEN 'Champions' WHEN r_score<=2 AND f_score>=3 THEN 'At risk' WHEN r_score>=4 AND f_score<=2 THEN 'New or occasional' WHEN f_score>=4 THEN 'Loyal' WHEN r_score<=2 THEN 'Inactive' ELSE 'Regular' END AS segment FROM scores ORDER BY user_id;
-- name: vendor_performance
SELECT v.vendor_name,st.site_name,COUNT(*) AS submitted_orders,SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END) AS completed_orders,ROUND(SUM(CASE WHEN o.status='completed' THEN o.amount_paise ELSE 0 END)/100.0,2) AS gmv_inr,ROUND(AVG(CAST(o.prep_minutes AS NUMERIC)),2) AS avg_prep_minutes,ROUND(AVG(CAST(o.rating AS NUMERIC)),2) AS avg_rating,COUNT(o.rating) AS ratings_count,ROUND(100.0*SUM(CASE WHEN o.status='cancelled' THEN 1 ELSE 0 END)/NULLIF(SUM(CASE WHEN o.status IN ('completed','cancelled') THEN 1 ELSE 0 END),0),2) AS cancellation_pct FROM orders o JOIN vendors v ON o.vendor_id=v.vendor_id JOIN sites st ON v.site_id=st.site_id GROUP BY v.vendor_name,st.site_name ORDER BY avg_prep_minutes DESC;
-- name: hourly_demand
SELECT s.hour,COUNT(*) AS completed_orders,ROUND(SUM(o.amount_paise)/100.0,2) AS gmv_inr,ROUND(AVG(CAST(o.prep_minutes AS NUMERIC)),2) AS avg_prep_minutes FROM sessions s JOIN orders o ON s.session_id=o.session_id WHERE o.status='completed' GROUP BY s.hour ORDER BY s.hour;
-- name: menu_performance
SELECT m.item_name,m.category,SUM(i.quantity) AS units_sold,ROUND(SUM(i.quantity*i.unit_price_paise)/100.0,2) AS gmv_inr FROM order_items i JOIN orders o ON i.order_id=o.order_id JOIN menu_items m ON i.item_id=m.item_id WHERE o.status='completed' GROUP BY m.item_name,m.category ORDER BY gmv_inr DESC;
-- name: category_performance
SELECT m.category,SUM(i.quantity) AS units_sold,ROUND(SUM(i.quantity*i.unit_price_paise)/100.0,2) AS gmv_inr FROM order_items i JOIN orders o ON i.order_id=o.order_id JOIN menu_items m ON i.item_id=m.item_id WHERE o.status='completed' GROUP BY m.category ORDER BY gmv_inr DESC;
-- name: payment_performance
SELECT payment_method,COUNT(*) AS submitted_orders,SUM(CASE WHEN status='payment_failed' THEN 1 ELSE 0 END) AS failures,ROUND(100.0*SUM(CASE WHEN status='payment_failed' THEN 1 ELSE 0 END)/COUNT(*),2) AS failure_pct FROM orders GROUP BY payment_method ORDER BY submitted_orders DESC;
-- name: failure_reasons
SELECT status,failure_reason,COUNT(*) AS orders FROM orders WHERE status!='completed' GROUP BY status,failure_reason ORDER BY status,orders DESC;
-- name: preorder_adoption
SELECT s.month_start,COUNT(*) AS completed_orders,SUM(o.is_preorder) AS preorder_orders,ROUND(100.0*SUM(o.is_preorder)/COUNT(*),2) AS adoption_pct FROM orders o JOIN sessions s ON o.session_id=s.session_id WHERE o.status='completed' GROUP BY s.month_start ORDER BY s.month_start;
-- name: checkout_adoption
SELECT s.month_start,COUNT(*) AS sessions,SUM(CASE WHEN s.checkout_variant='express' THEN 1 ELSE 0 END) AS express_sessions,ROUND(100.0*SUM(CASE WHEN s.checkout_variant='express' THEN 1 ELSE 0 END)/COUNT(*),2) AS express_pct FROM sessions s GROUP BY s.month_start ORDER BY s.month_start;
-- name: checkout_variant_observational
SELECT s.checkout_variant,COUNT(*) AS sessions,SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END) AS completed_orders,ROUND(100.0*SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END)/COUNT(*),2) AS conversion_pct FROM sessions s LEFT JOIN orders o ON s.session_id=o.session_id WHERE s.session_date>='2026-03-01' GROUP BY s.checkout_variant ORDER BY s.checkout_variant;
-- name: weekly_payment_anomaly
WITH weekly AS (SELECT s.week_start,st.site_name,s.device,COUNT(*) AS submitted_orders,SUM(CASE WHEN o.status='payment_failed' THEN 1 ELSE 0 END) AS failures,100.0*SUM(CASE WHEN o.status='payment_failed' THEN 1 ELSE 0 END)/COUNT(*) AS failure_pct FROM sessions s JOIN orders o ON s.session_id=o.session_id JOIN sites st ON s.site_id=st.site_id GROUP BY s.week_start,st.site_name,s.device),lagged AS (SELECT *,LAG(failure_pct) OVER(PARTITION BY site_name,device ORDER BY week_start) AS prior_pct,LAG(submitted_orders) OVER(PARTITION BY site_name,device ORDER BY week_start) AS prior_orders FROM weekly)
SELECT week_start,site_name,device,submitted_orders,failures,ROUND(failure_pct,2) AS failure_pct,ROUND(prior_pct,2) AS prior_pct,ROUND(failure_pct-prior_pct,2) AS change_pp FROM lagged WHERE submitted_orders>=50 AND prior_orders>=50 ORDER BY change_pp DESC;
-- name: incident_comparison
SELECT CASE WHEN s.session_date<'2026-05-11' THEN 'prior week' ELSE 'incident week' END AS period,st.site_name,s.device,COUNT(*) AS submitted_orders,SUM(CASE WHEN o.status='payment_failed' THEN 1 ELSE 0 END) AS failures,ROUND(100.0*SUM(CASE WHEN o.status='payment_failed' THEN 1 ELSE 0 END)/COUNT(*),2) AS failure_pct FROM sessions s JOIN orders o ON s.session_id=o.session_id JOIN sites st ON s.site_id=st.site_id WHERE s.session_date BETWEEN '2026-05-04' AND '2026-05-17' GROUP BY CASE WHEN s.session_date<'2026-05-11' THEN 'prior week' ELSE 'incident week' END,st.site_name,s.device ORDER BY st.site_name,s.device,period;
-- name: acquisition
SELECT signup_date,COUNT(*) AS new_users FROM users GROUP BY signup_date ORDER BY signup_date;
-- name: first_order_activation
WITH firsts AS (SELECT s.user_id,MIN(s.session_date) AS first_order_date FROM sessions s JOIN orders o ON s.session_id=o.session_id WHERE o.status='completed' GROUP BY s.user_id)
SELECT SUBSTR(u.signup_date,1,7) AS signup_month,COUNT(*) AS signups,COUNT(f.user_id) AS activated_users,ROUND(100.0*COUNT(f.user_id)/COUNT(*),2) AS activation_pct FROM users u LEFT JOIN firsts f ON u.user_id=f.user_id GROUP BY SUBSTR(u.signup_date,1,7) ORDER BY signup_month;
-- name: vendor_rank_by_site
WITH sales AS (SELECT st.site_name,v.vendor_name,SUM(o.amount_paise)/100.0 AS gmv_inr FROM orders o JOIN vendors v ON o.vendor_id=v.vendor_id JOIN sites st ON v.site_id=st.site_id WHERE o.status='completed' GROUP BY st.site_name,v.vendor_name)
SELECT *,DENSE_RANK() OVER(PARTITION BY site_name ORDER BY gmv_inr DESC) AS sales_rank FROM sales ORDER BY site_name,sales_rank;
-- name: digital_payment_adoption
SELECT s.month_start,COUNT(*) AS completed_orders,SUM(CASE WHEN o.payment_method!='Cash' THEN 1 ELSE 0 END) AS digital_orders,ROUND(100.0*SUM(CASE WHEN o.payment_method!='Cash' THEN 1 ELSE 0 END)/COUNT(*),2) AS digital_pct FROM sessions s JOIN orders o ON s.session_id=o.session_id WHERE o.status='completed' GROUP BY s.month_start ORDER BY s.month_start;
-- name: preorder_operations
SELECT is_preorder,COUNT(*) AS completed_orders,ROUND(AVG(CAST(prep_minutes AS NUMERIC)),2) AS avg_prep_minutes,ROUND(AVG(CAST(rating AS NUMERIC)),2) AS avg_rating FROM orders WHERE status='completed' GROUP BY is_preorder ORDER BY is_preorder;
-- name: cancellation_by_hour
SELECT s.hour,COUNT(*) AS accepted_orders,SUM(CASE WHEN o.status='cancelled' THEN 1 ELSE 0 END) AS cancelled_orders,ROUND(100.0*SUM(CASE WHEN o.status='cancelled' THEN 1 ELSE 0 END)/COUNT(*),2) AS cancellation_pct FROM sessions s JOIN orders o ON s.session_id=o.session_id WHERE o.status IN ('completed','cancelled') GROUP BY s.hour ORDER BY s.hour;
-- name: data_quality
SELECT 'order_total_mismatch' AS check_name,COUNT(*) AS violations FROM orders o LEFT JOIN (SELECT order_id,SUM(quantity*unit_price_paise) AS expected FROM order_items GROUP BY order_id) i ON o.order_id=i.order_id WHERE i.expected IS NULL OR o.amount_paise!=i.expected
UNION ALL SELECT 'vendor_site_mismatch',COUNT(*) FROM orders o JOIN sessions s ON o.session_id=s.session_id JOIN vendors v ON o.vendor_id=v.vendor_id WHERE s.site_id!=v.site_id
UNION ALL SELECT 'item_vendor_mismatch',COUNT(*) FROM order_items i JOIN menu_items m ON i.item_id=m.item_id JOIN orders o ON i.order_id=o.order_id WHERE m.vendor_id!=o.vendor_id
UNION ALL SELECT 'sessions_before_signup',COUNT(*) FROM sessions s JOIN users u ON s.user_id=u.user_id WHERE s.session_date<u.signup_date
UNION ALL SELECT 'missing_app_open',COUNT(*) FROM sessions s WHERE NOT EXISTS(SELECT 1 FROM app_events e WHERE e.session_id=s.session_id AND e.event_name='app_open')
UNION ALL SELECT 'order_event_mismatch',COUNT(*) FROM orders o WHERE NOT EXISTS(SELECT 1 FROM app_events e WHERE e.session_id=o.session_id AND e.event_name=CASE WHEN o.status='completed' THEN 'order_completed' WHEN o.status='cancelled' THEN 'order_cancelled' ELSE 'payment_failed' END)
UNION ALL SELECT 'submitted_event_without_order',COUNT(*) FROM app_events e LEFT JOIN orders o ON e.session_id=o.session_id WHERE e.event_name='order_submitted' AND o.order_id IS NULL
UNION ALL SELECT 'invalid_prep_status',COUNT(*) FROM orders WHERE (status='completed' AND prep_minutes IS NULL) OR (status!='completed' AND (prep_minutes IS NOT NULL OR rating IS NOT NULL))
UNION ALL SELECT 'event_step_gap',COUNT(*) FROM (SELECT session_id,COUNT(*) AS n,MAX(step) AS last_step,MIN(step) AS first_step FROM app_events GROUP BY session_id) x WHERE n!=last_step OR first_step!=1;

-- name: daily_kpis
SELECT s.session_date, COUNT(*) AS sessions,COUNT(DISTINCT s.user_id) AS active_users,COUNT(o.order_id) AS submitted_orders,
 SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END) AS completed_orders,
 ROUND(100.0*SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END)/COUNT(*),2) AS conversion_pct,
 ROUND(SUM(CASE WHEN o.status='completed' THEN o.amount_paise ELSE 0 END)/100.0,2) AS gmv_inr,
 ROUND(AVG(CASE WHEN o.status='completed' THEN o.amount_paise END)/100.0,2) AS aov_inr,
 ROUND(100.0*SUM(CASE WHEN o.status='payment_failed' THEN 1 ELSE 0 END)/NULLIF(COUNT(o.order_id),0),2) AS payment_failure_pct,
 ROUND(100.0*SUM(CASE WHEN o.status='cancelled' THEN 1 ELSE 0 END)/NULLIF(SUM(CASE WHEN o.status IN ('completed','cancelled') THEN 1 ELSE 0 END),0),2) AS cancellation_pct
FROM sessions s LEFT JOIN orders o ON s.session_id=o.session_id
GROUP BY s.session_date ORDER BY s.session_date;

-- name: monthly_kpis
SELECT s.month_start, COUNT(*) AS sessions,COUNT(DISTINCT s.user_id) AS active_users,COUNT(o.order_id) AS submitted_orders,
 SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END) AS completed_orders,
 ROUND(100.0*SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END)/COUNT(*),2) AS conversion_pct,
 ROUND(SUM(CASE WHEN o.status='completed' THEN o.amount_paise ELSE 0 END)/100.0,2) AS gmv_inr,
 ROUND(AVG(CASE WHEN o.status='completed' THEN o.amount_paise END)/100.0,2) AS aov_inr,
 ROUND(100.0*SUM(CASE WHEN o.status='payment_failed' THEN 1 ELSE 0 END)/NULLIF(COUNT(o.order_id),0),2) AS payment_failure_pct,
 ROUND(100.0*SUM(CASE WHEN o.status='cancelled' THEN 1 ELSE 0 END)/NULLIF(SUM(CASE WHEN o.status IN ('completed','cancelled') THEN 1 ELSE 0 END),0),2) AS cancellation_pct
FROM sessions s LEFT JOIN orders o ON s.session_id=o.session_id
GROUP BY s.month_start ORDER BY s.month_start;

-- name: weekly_site_kpis
SELECT s.week_start,st.site_name, COUNT(*) AS sessions,COUNT(DISTINCT s.user_id) AS active_users,COUNT(o.order_id) AS submitted_orders,
 SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END) AS completed_orders,
 ROUND(100.0*SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END)/COUNT(*),2) AS conversion_pct,
 ROUND(SUM(CASE WHEN o.status='completed' THEN o.amount_paise ELSE 0 END)/100.0,2) AS gmv_inr,
 ROUND(AVG(CASE WHEN o.status='completed' THEN o.amount_paise END)/100.0,2) AS aov_inr,
 ROUND(100.0*SUM(CASE WHEN o.status='payment_failed' THEN 1 ELSE 0 END)/NULLIF(COUNT(o.order_id),0),2) AS payment_failure_pct,
 ROUND(100.0*SUM(CASE WHEN o.status='cancelled' THEN 1 ELSE 0 END)/NULLIF(SUM(CASE WHEN o.status IN ('completed','cancelled') THEN 1 ELSE 0 END),0),2) AS cancellation_pct
FROM sessions s JOIN sites st ON s.site_id=st.site_id LEFT JOIN orders o ON s.session_id=o.session_id
GROUP BY s.week_start,st.site_name ORDER BY s.week_start,st.site_name;

-- name: site_performance
SELECT st.site_name,st.site_type, COUNT(*) AS sessions,COUNT(DISTINCT s.user_id) AS active_users,COUNT(o.order_id) AS submitted_orders,
 SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END) AS completed_orders,
 ROUND(100.0*SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END)/COUNT(*),2) AS conversion_pct,
 ROUND(SUM(CASE WHEN o.status='completed' THEN o.amount_paise ELSE 0 END)/100.0,2) AS gmv_inr,
 ROUND(AVG(CASE WHEN o.status='completed' THEN o.amount_paise END)/100.0,2) AS aov_inr,
 ROUND(100.0*SUM(CASE WHEN o.status='payment_failed' THEN 1 ELSE 0 END)/NULLIF(COUNT(o.order_id),0),2) AS payment_failure_pct,
 ROUND(100.0*SUM(CASE WHEN o.status='cancelled' THEN 1 ELSE 0 END)/NULLIF(SUM(CASE WHEN o.status IN ('completed','cancelled') THEN 1 ELSE 0 END),0),2) AS cancellation_pct
FROM sessions s JOIN sites st ON s.site_id=st.site_id LEFT JOIN orders o ON s.session_id=o.session_id
GROUP BY st.site_name,st.site_type ORDER BY st.site_name,st.site_type;

-- name: device_performance
SELECT s.device, COUNT(*) AS sessions,COUNT(DISTINCT s.user_id) AS active_users,COUNT(o.order_id) AS submitted_orders,
 SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END) AS completed_orders,
 ROUND(100.0*SUM(CASE WHEN o.status='completed' THEN 1 ELSE 0 END)/COUNT(*),2) AS conversion_pct,
 ROUND(SUM(CASE WHEN o.status='completed' THEN o.amount_paise ELSE 0 END)/100.0,2) AS gmv_inr,
 ROUND(AVG(CASE WHEN o.status='completed' THEN o.amount_paise END)/100.0,2) AS aov_inr,
 ROUND(100.0*SUM(CASE WHEN o.status='payment_failed' THEN 1 ELSE 0 END)/NULLIF(COUNT(o.order_id),0),2) AS payment_failure_pct,
 ROUND(100.0*SUM(CASE WHEN o.status='cancelled' THEN 1 ELSE 0 END)/NULLIF(SUM(CASE WHEN o.status IN ('completed','cancelled') THEN 1 ELSE 0 END),0),2) AS cancellation_pct
FROM sessions s LEFT JOIN orders o ON s.session_id=o.session_id
GROUP BY s.device ORDER BY s.device;
