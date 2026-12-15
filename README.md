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

- `sql/`: numbered scripts, run in order (01 to 13)
- `docs/requirements.md`: business requirements and user stories

**Tools:** SQL Server, T-SQL, GitHub
