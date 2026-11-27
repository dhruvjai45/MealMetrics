# Metric dictionary and data model

## Grain and relationships

- `sites`: one cafeteria location, `site_id` PK.
- `users`: one fictional account, `user_id` PK; `site_id` home site; `signup_date`, `user_type`.
- `vendors`: one vendor, `vendor_id` PK; one site and cuisine.
- `menu_items`: one menu item per vendor, `item_id` PK; `price_paise` list price.
- `sessions`: one app visit, `session_id` PK; user and site FKs; IST `session_ts`, calendar date, Monday `week_start`, month start/index, `day_index` from Jan 1, start `hour`, device, checkout variant.
- `app_events`: one ordered step per session, `event_id` PK, `session_id` FK, step and timestamp. Failed and cancelled paths stop. One event per stage per session by construction.
- `orders`: one submitted checkout attempt, `order_id` PK, unique `session_id` FK, vendor, status, payment method, reason, preorder flag, basket amount in paise, prep minutes and optional rating for completed orders only.
- `order_items`: one distinct item per order (composite PK), quantity and paid unit price in paise. Failed/cancelled orders retain intended basket lines, excluded from GMV.

```mermaid
erDiagram
 SITES ||--o{ USERS : has
 SITES ||--o{ VENDORS : hosts
 USERS ||--o{ SESSIONS : starts
 SITES ||--o{ SESSIONS : receives
 VENDORS ||--o{ MENU_ITEMS : sells
 SESSIONS ||--o{ APP_EVENTS : emits
 SESSIONS ||--o| ORDERS : submits
 VENDORS ||--o{ ORDERS : fulfills
 ORDERS ||--|{ ORDER_ITEMS : contains
 MENU_ITEMS ||--o{ ORDER_ITEMS : references
```

## Definitions

| Metric | Definition / denominator |
|---|---|
| DAU / MAU | Distinct users with a session on a day / calendar month; `active_users` in the daily/monthly exports. |
| Session conversion | Completed orders / app-open sessions × 100; one order max per session. |
| Submitted orders | All orders, including payment failed and cancelled. |
| GMV | Sum of completed basket value in INR (paise / 100); excludes failures/cancellations, not net revenue or profit. |
| AOV | Completed GMV / completed orders. |
| Payment failure | Failed payment attempts / submitted orders. Cash is treated as acceptance or failure at submission. |
| Cancellation | Cancelled orders / accepted orders (completed + cancelled). |
| Funnel | Distinct sessions per sequential milestone; stage conversion = count / prior stage; overall conversion = count / app-open; drop-off = prior stage minus current. |
| Retention M0/M1… | First completed-order month defines cohort. Numerator = distinct members with a completed order in month M; denominator = cohort size. Missing future months not measured. Not rolling 30-day retention. |
| Repeat rate | Users with ≥2 completed orders / users with ≥1 completed order over entire period. |
| RFM | Recency days since last completed-order session as of July 1; frequency = completed orders; monetary = completed GMV; NTILE(5) ranks, ties broken by user ID. Higher score is better. Rules in SQL; segments are mutually exclusive, not validated churn predictions. |
| Preorder adoption | Completed orders flagged preorder / completed orders. |
| Checkout adoption | Express variant sessions / all sessions. Descriptive only, not a causal estimate. |
| First-order activation | Signup cohort users with first completed order by June 30 / signups; exposure time differs. |
| Vendor prep/rating | Mean prep among completed orders, mean rating among responders; report counts to indicate response size. |
| Incident detection | Weekly payment failure percentage minus prior observed week for same site/device; both weeks require ≥50 submitted orders; exploratory alert, not a significance test. |

Data quality: PK/FK constraints; reconciliation of item totals, vendor/site consistency, signup chronology, required app-open, terminal status events, submitted event/order relationship, prep status and contiguous event steps.
