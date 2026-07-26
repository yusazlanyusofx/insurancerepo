# SampleInsure Malaysia — Insurance Policy & Claims Analytics (Fictional Portfolio Project)

A self-built SQL portfolio project simulating a life/health insurer's
data warehouse: policies, premiums, claims, agents, and branches for a
fully fictional Malaysian insurer, "SampleInsure Malaysia."

> **Disclaimer:** This is a fictional company created for SQL portfolio
> demonstration purposes only. All entities — company name, product
> names, customers, agents, IC numbers, premium amounts, and claim
> figures — are synthetically generated and do not represent any real
> insurer, product, or individual. The data model design draws on
> general insurance industry concepts (premiums, claims ratio,
> persistency, lapse) informed by prior professional experience in the
> Malaysian insurance sector.

## Files

- `sampleinsure_malaysia.db` — SQLite database, ready to query
- `sampleinsure_malaysia_dump.sql` — plain-text SQL dump (SQLite dialect)
- `sampleinsure_malaysia_sqlserver.sql` — **SQL Server (T-SQL) version**: creates
  the `SampleInsureMalaysia` database, tables with proper types/constraints
  (IDENTITY, FK), and loads all the data
- `analysis_queries.sql` — 12 annotated queries (SQLite dialect)
- `analysis_queries_sqlserver.sql` — same 12 queries rewritten in T-SQL
  (`TOP` instead of `LIMIT`, `DATEDIFF`/`YEAR()` instead of `julianday`/`strftime`)
- `generate_db.py` — Python script that generated the synthetic data (SQLite)
- `generate_sqlserver_script.py` — converts the SQLite data into the T-SQL script above

## Schema

```
branches (branch_id, branch_name, state)
products (product_id, product_code, product_name, product_category, base_annual_premium)
agents (agent_id, agent_name, branch_id, join_date)
customers (customer_id, customer_name, ic_number, date_of_birth, state, occupation, signup_date)
policies (policy_id, policy_number, customer_id, product_id, agent_id, branch_id,
          start_date, payment_frequency, annual_premium, sum_assured, status)
premiums_paid (payment_id, policy_id, due_date, payment_date, amount_due,
               amount_paid, payment_method)
claims (claim_id, policy_id, claim_date, claim_type, claim_amount,
        approved_amount, claim_status, processing_days)
```

6 branches · 6 products · 20 agents · 200 customers · 300 policies ·
~5,800 premium installments · 35 claims.

## What the queries demonstrate

| # | Query | SQL skill |
|---|-------|-----------|
| 1 | Premium in force by product | JOIN + GROUP BY |
| 2 | Premium collected by agent | Multi-table JOIN + aggregation |
| 3 | Agent ranking within branch | Window function (`RANK() OVER PARTITION BY`) |
| 4 | Running total of premium per customer | Window function (running SUM) |
| 5 | Claims ratio per product | CTE, LEFT JOIN, NULL handling |
| 6 | Lapse detection (30+ days overdue) | Date arithmetic (`julianday`) |
| 7 | Persistency rate by signup cohort | Date bucketing, conditional aggregation |
| 8 | Customer segmentation | CASE logic, CTE |
| 9 | Duplicate policy check | Data quality / GROUP BY HAVING |
| 10 | Orphaned claims check | LEFT JOIN anti-pattern detection |
| 11 | Claims processing performance | AVG, GROUP BY |
| 12 | Payment method adoption (DuitNow QR etc.) | Aggregation with subquery denominator |

## How to run

**SQLite (no install needed on most systems):**
```bash
sqlite3 sampleinsure_malaysia.db < analysis_queries.sql
```

**SQL Server / Azure SQL / SSMS / Azure Data Studio:**
1. Open `sampleinsure_malaysia_sqlserver.sql` in SSMS or Azure Data Studio and run it.
   It creates the `SampleInsureMalaysia` database, all 7 tables with proper
   types, IDENTITY columns, and foreign keys, then loads the full dataset.
2. Open `analysis_queries_sqlserver.sql` and run it against that database.

**PostgreSQL:**
```bash
# minor tweaks needed: julianday() -> date subtraction, AUTOINCREMENT -> SERIAL
psql -f sampleinsure_malaysia_dump.sql your_database
```

## Suggested next steps for the portfolio

- Connect the `.db` file to a free BI tool (Metabase, or Excel via ODBC)
  to build a one-page dashboard (premium in force, claims ratio, persistency)
- Push to GitHub with this README as the project write-up
- Add a short LinkedIn/portfolio blurb: "Built a SQL data model simulating
  insurance policy administration — premiums, claims, persistency, and
  agent performance — to practice advanced SQL (window functions, CTEs,
  data quality auditing)."
