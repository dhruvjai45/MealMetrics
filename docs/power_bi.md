# Optional Power BI Desktop reproduction

The included dashboard is a fully rendered offline HTML report, not a `.pbix` file. Power BI Desktop was unavailable in the build environment. To reproduce the report in Power BI on Windows:

1. Open Power BI Desktop → Get data → Text/CSV. Import all eight `data/raw/*.csv` files; ensure IDs and paise values are Whole Number, `session_date`, `signup_date`, `week_start`, `month_start` are Date, timestamps Date/Time, names Text. Set blank numeric fields to null, not zero.
2. Create one-to-many relationships: sites→users, sites→vendors, users→sessions, sessions→app_events, sessions→orders (one-to-one possible), orders→order_items, menu_items→order_items, vendors→menu_items. Use single-direction filtering and avoid ambiguous loops; for order KPIs use site through users→sessions→orders and keep vendor→orders inactive if needed. A simpler alternative is import processed CSVs separately and use independent visuals; they already contain exact SQL metrics.
3. Use these DAX measures for the raw model (assuming active session→order filtering):

```dax
Completed Orders = CALCULATE(COUNTROWS(orders), orders[status] = "completed")
Submitted Orders = COUNTROWS(orders)
GMV INR = DIVIDE(CALCULATE(SUM(orders[amount_paise]), orders[status] = "completed"), 100)
AOV INR = DIVIDE([GMV INR], [Completed Orders])
Sessions Count = COUNTROWS(sessions)
Active Users = DISTINCTCOUNT(sessions[user_id])
Conversion Rate = DIVIDE([Completed Orders], [Sessions Count])
Payment Failure Rate = DIVIDE(CALCULATE(COUNTROWS(orders), orders[status] = "payment_failed"), [Submitted Orders])
Cancellation Rate = DIVIDE(CALCULATE(COUNTROWS(orders), orders[status] = "cancelled"), CALCULATE(COUNTROWS(orders), orders[status] IN {"completed", "cancelled"}))
```

Format rates as percentages. Use session-date, site and device slicers. Do not add all relationships automatically if Power BI flags ambiguous filter paths.

4. Build pages: **Overview** (cards, orders trend, MAU); **Growth** (funnel from `funnel`, retention matrix from `cohort_retention`, RFM count by segment); **Operations** (vendor scatter, hourly demand, menu GMV); **Incident** (weekly payment failure and incident comparison). Use conditional formatting for the retention matrix; keep missing future cells blank. SQL-derived summary visuals are snapshot tables and do not automatically respond to raw-table slicers. For a site-specific funnel use `funnel_by_site` and a site slicer on that table.
5. Compare card outputs against `data/processed/overview.csv`. Save as `MealMetrics.pbix` only after actually building and checking it. Do not claim Power BI implementation until this is done.
