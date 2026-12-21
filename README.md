# Motor Insurance Analytics

An end-to-end SQL Server project on French motor insurance data (678,013 policies, 26,639 claims). It answers underwriting questions about claim frequency, claim cost and risk.

## Pipeline

```mermaid
flowchart LR
    A[CSV files] -->|BULK INSERT| B[stg<br/>raw text]
    B -->|clean and type| C[cln<br/>validated]
    C -->|build| D[dwh<br/>star schema]
    C -.->|bad rows| E[cln.claim_rejected]
```

Rebuild everything with one command: `EXEC dwh.usp_run_etl;`

## Key findings

- Drivers aged 18-25 claim 1.74x as often as average.
- Claim frequency rises from 0.080 (max bonus) to 0.376 (malus), about 4.7x.
- 41 extreme claims inflated young-driver cost. After capping claims at 100,000, their pure premium is 2.2x the 26-40 group (386.61 vs 175.71), not 4.5x.
- Provence-Alpes-Cotes-D'Azur and Rhone-Alpes cost more than their size predicts; Centre costs less.

## Data quality

- 195 orphan claims set aside in a reject table, not deleted.
- 1,224 exposure values capped at 1 year; 1,116 vehicle ages capped at 30.
- 1 policy ID in scientific notation fixed; hidden line-break characters removed.
- Row counts reconcile: 26,444 + 195 = 26,639.

## Repo guide

## Repo guide
- `sql/`: numbered scripts, run in order (01 to 16)
- `powerbi/`: Power BI dashboard and screenshots
- `excel/`: what-if repricing model and screenshots
- `tableau/`: dashboard screenshot
- `docs/requirements.md`: business requirements and user stories

**Tools:** SQL Server, T-SQL, GitHub, Power BI (DAX), Excel, Tableau

## Power BI dashboard

Three pages built on the star schema (`powerbi/MotorInsurance.pbix`):

- **Overview:** claim frequency by driver age and claims history, with a region filter
- **Risk and Cost:** pure premium raw vs capped, and a regional cost index
- **Data Quality:** the ETL's data quality log and a check that Power BI results match SQL

![Overview](powerbi/screenshots/overview.png)
![Risk and Cost](powerbi/screenshots/risk-and-cost.png)
![Data Quality](powerbi/screenshots/data-quality.png)

Eight DAX measures (frequency, severity, pure premium, cost index and more), reconciled
against the SQL results. Row-level security roles by region were tested with
"View as" in Power BI Desktop (not deployed to the Power BI Service).

## Excel: what-if repricing model
Built from a 16-segment export (age band × bonus-malus). Inputs are in yellow cells:
target loss ratio 70%, assumed current premium 250 (an assumption, since the dataset has no premium column),
credibility threshold 100 claims, and a ±25% cap on rate change.

Each segment gets credibility-weighted pure premium, a technical premium, and a capped proposed premium.

**Finding:** the 25% cap keeps high-risk segments from fully repricing (18-25 Neutral needs +460%),
while large low-risk segments are cut. Total premium falls 3% and the loss ratio moves from 75% to 77%,
missing the 70% target. A looser cap or a smaller cut on the big segments would be worth testing.

## Tableau dashboard
![Dashboard](tableau/tableau-dashboard.png)
