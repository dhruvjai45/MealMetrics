# Interview preparation

1. **Why this project?** A cafeteria product needs to balance conversion, retention, food availability and operational reliability. I modelled those metrics from linked synthetic session, order and vendor tables.
2. **Why synthetic data?** Real cafeteria activity is proprietary; reproducible generation avoids personal data. Results illustrate methodology, not market benchmarks. Explain the intentionally planted payment incident.
3. **Why SQL?** Joins combine normalized facts and dimensions; CTEs make cohorts readable; LAG detects changes; NTILE assigns RFM scores; DENSE_RANK compares vendors within sites.
4. **Conversion vs retention?** Conversion is per session; cohort retention is per customer and calendar month. A user can return in M2 even if absent M1.
5. **How to investigate a decline?** Separate traffic and conversion; segment by site, device, time, payment and vendor. Compare rates and denominators; verify logs, release history, seasonality and sampling.
6. **What would you do about menu-to-cart losses?** Inspect item availability/search/pricing; interview users; test a design change against primary conversion and AOV/cancellation guardrails.
7. **Why not call GMV revenue?** GMV represents total basket value, not platform fees or profit. Refunds and fees are not modelled.
8. **What is RFM?** Days since last order, order count, and total spend; ranked into quintiles. Ties are deterministic. Validate against future outcomes before targeting.
9. **What is a limitation?** The simulated user base is dense and high-retention; no real experiment, refund, margins, queue or customer acquisition costs. Express checkout comparisons do not establish causal lift.
10. **What would you measure next?** Real event instrumentation, payment retry/duplicate charges, p90 wait, support tickets, feature experimentation and contribution margin.

Before presenting: run the project, inspect `sql/analysis.sql`, independently explain the denominators, reproduce the dashboard and be clear about AI assistance and synthetic data.
