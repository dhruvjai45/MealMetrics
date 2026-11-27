# MealMetrics — Food Ordering & Product Analytics

An end-to-end **synthetic product analytics case study** for a corporate/campus cafeteria platform. Designed to practice the responsibilities of a food-tech Product Analyst: product KPIs, customer journeys, cohort retention, customer segmentation, operational metrics and root-cause analysis. Not affiliated with HungerBox; no real customer or company data is used.

## Snapshot | Jan–Jun 2026

| Dataset / result | Value |
|---|---:|
| Fictional users | 5,000 |
| Sessions | 100,000 |
| App events | 541,348 |
| Submitted orders | 65,037 |
| Completed orders | 61,065 |
| Sites / vendors | 5 / 20 |
| SQL analyses | 29 |
| Session conversion | 61.06% |
| Completed GMV | INR 8,468,710 |
| AOV | INR 138.68 |

## Explore immediately

Open **`dashboard/index.html`** in a browser (Chrome/Edge/Firefox). No server, account, network or Python needed. It contains 12 interactive charts, site-selectable funnel, time-series zoom/range slider, cohort heatmap and vendor drill-down. The overview covers the entire six-month dataset. See [decision memo](reports/business_recommendations.md) for recommendations and limitations.

## Run locally (Windows PowerShell)

Python 3.10+ recommended; no database server required for the default SQLite mode.

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
python -m mealmetrics --reuse-data
python -m pytest -q
```

If activation is blocked by policy, use `.\.venv\Scripts\python.exe` instead of `python` for each command. On Linux/macOS use `source .venv/bin/activate`. Omit `--reuse-data` to regenerate the eight CSVs with seed 42 before loading. The script writes a local SQLite database, 29 result CSVs, the dashboard and the decision memo. It replaces only the eight MealMetrics tables. Raw files and generated reports are included. The large SQLite database is intentionally excluded; it is rebuilt by the command. To rerun the notebook, install Jupyter (`python -m pip install jupyter`) and open `notebooks/eda.ipynb` from the repository. The supplied notebook includes executed outputs.

## PostgreSQL option

The same schema/SQL also targets PostgreSQL; the full dataset was executed using SQLite in the build environment, not PostgreSQL. PostgreSQL compatibility is provided but should be validated locally before claiming it has been run.

```powershell
docker compose up -d --wait
python -m pip install -r requirements-postgres.txt
python -m mealmetrics --reuse-data --database-url "postgresql://mealmetrics:mealmetrics_dev@localhost:5433/mealmetrics"
```

Use a dedicated database because the loader drops/recreates the named tables. The compose credentials are local demo values, not production secrets. `docker compose down` stops the service. You may instead load using your own dedicated PostgreSQL installation. `sql/analysis.sql` contains standalone named queries that can be pasted into pgAdmin or psql individually. See `docs/power_bi.md` for optional Power BI reproduction; no PBIX is provided.

## Product decisions

- Largest funnel loss: 13,163 sessions between menu view and add-to-cart. Investigate menu discovery and availability.
- Detected a planted payment failure spike at Maple Business Centre, Android: 3.65% → 26.17% in the week beginning May 11. Prioritize payment gateway investigation.
- Slow-prep vendors have elevated cancellations. Investigate staffing, stock and capacity; correlation does not prove causality.
- Track retention by first-order cohort, segment users using RFM, and evaluate preordering usage.

## Structure

```text
MealMetrics/
  data/raw/             Eight reproducible source CSVs
  data/processed/       29 SQL result CSVs
  sql/                  Relational schema and analysis queries
  mealmetrics/          Data generator, loader, exports, dashboard, memo
  notebooks/            Pandas EDA and independent reconciliation
  dashboard/index.html  Self-contained interactive report
  reports/              Data-driven decision memo
  docs/                 Metric dictionary, Power BI and interview guide
  tests/                Automated integrity and analytical checks
  compose.yaml          Optional local PostgreSQL
  .github/workflows/    Automated SQLite tests on push
```

## Methodology and limitations

Read [metric dictionary](docs/metrics.md) for exact denominators and data grain. The generator deliberately creates a payment incident and differences in vendor prep time. It uses fictional sites and anonymous IDs; no personal data, external assets or third-party repository code. All numbers are computed, but they describe a simulation only. Repeat purchase is artificially high because each simulated user receives at least one session and activity is dense. This is not an experiment or a prediction model. The Power BI guide is a reproduction plan, not a completed Power BI file. This portfolio scaffold was generated with AI assistance; review, run, modify and understand the project before describing it as your own implementation.
