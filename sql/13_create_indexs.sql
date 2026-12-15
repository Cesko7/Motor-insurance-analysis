SET STATISTICS IO ON;
SELECT COUNT(*), SUM(claim_count)
FROM dwh.fact_policy
WHERE region_key = 5;

-- Run the above first

CREATE INDEX ix_fact_region
    ON dwh.fact_policy (region_key)
    INCLUDE (exposure, claim_count, claims_with_amount, total_claim_amount);

CREATE INDEX ix_fact_driver_age
    ON dwh.fact_policy (driver_age_key)
    INCLUDE (exposure, claim_count, claims_with_amount, total_claim_amount);

CREATE INDEX ix_fact_bonus_malus
    ON dwh.fact_policy (bonus_malus_key)
    INCLUDE (exposure, claim_count, claims_with_amount, total_claim_amount);

CREATE INDEX ix_claim_policy
    ON cln.claim (policy_id) INCLUDE (claim_amount);

-- After running this, rerunning lines 1-4 will drop the logical reads by a lot.
-- Lines 8-21 are pasted into the etl code to properly run indexs. 

EXEC dwh.usp_run_etl;

SELECT TOP 10 * FROM dwh.etl_log ORDER BY run_id DESC;

SELECT name FROM sys.indexes
WHERE object_id = OBJECT_ID('dwh.fact_policy') AND name LIKE 'ix_%';

-- This code just verifies everything is good.
