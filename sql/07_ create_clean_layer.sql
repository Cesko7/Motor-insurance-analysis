USE MotorInsurance;
GO

CREATE SCHEMA cln;
GO

CREATE TABLE dwh.dq_log (
    log_id        INT IDENTITY(1,1) PRIMARY KEY,
    rule_name     NVARCHAR(100),
    description   NVARCHAR(300),
    rows_affected INT,
    logged_at     DATETIME DEFAULT GETDATE()
);
GO

-- cln is a folder for cleaned data, made an empty table each row is a cleaning rule, log rows are number automatically, stamped with date and time of addition.

USE MotorInsurance;
GO

DROP TABLE IF EXISTS cln.policy;

SELECT
    CAST(CAST(IDpol AS FLOAT) AS INT) AS policy_id,         -- This is longer because of the failed conversion --
    CAST(ClaimNb AS INT)              AS claim_count,
    CASE WHEN CAST(Exposure AS FLOAT) > 1 THEN 1.0
         ELSE CAST(Exposure AS FLOAT) END                   AS exposure,
    CASE WHEN CAST(Exposure AS FLOAT) > 1 THEN 1 ELSE 0 END AS exposure_capped_flag,
    CAST(VehPower AS INT)             AS vehicle_power,
    CASE WHEN CAST(VehAge AS INT) > 30 THEN 30
         ELSE CAST(VehAge AS INT) END                       AS vehicle_age,
    CASE WHEN CAST(VehAge AS INT) > 30 THEN 1 ELSE 0 END    AS vehicle_age_capped_flag,
    CAST(DrivAge AS INT)              AS driver_age,
    CAST(BonusMalus AS INT)           AS bonus_malus,
    TRIM(REPLACE(VehBrand, CHAR(13), '')) AS vehicle_brand,
    TRIM(REPLACE(VehGas,   CHAR(13), '')) AS fuel_type,
    TRIM(REPLACE(Area,     CHAR(13), '')) AS area,
    CAST(Density AS INT)              AS density,
    TRIM(REPLACE(Region,   CHAR(13), '')) AS region
INTO cln.policy
FROM stg.freMTPL2freq;
GO

-- We drop the table and rerun it so the data can be kept safely. 
-- Line 24 converts to a decimal first then to a whole number working around the notaion issue.
-- Case allows us to add our two rules and note which rows changed.
-- Trim Replace lets us remove and hidden variables such as an extra space.
-- Line 40 reruns the table smoothly. 

SELECT COUNT(*) AS policies FROM cln.policy;
SELECT DISTINCT region FROM cln.policy ORDER BY region;
SELECT * FROM cln.policy WHERE policy_id = 100000;

-- Quick check shows all policies are included in the table. All regions are named cleanly, and the bad row from before now shows IDpol = 100000

-- Now we clean the claims

USE MotorInsurance;
GO

DROP TABLE IF EXISTS cln.claim;
DROP TABLE IF EXISTS cln.claim_rejected;

-- Claims that match a policy
SELECT CAST(CAST(s.IDpol AS FLOAT) AS INT)      AS policy_id,
       CAST(s.ClaimAmount AS DECIMAL(12,2))     AS claim_amount
INTO cln.claim
FROM stg.freMTPL2sev AS s
INNER JOIN cln.policy AS p
    ON CAST(CAST(s.IDpol AS FLOAT) AS INT) = p.policy_id;

-- Claims with no matching policy (set aside, not deleted)
SELECT CAST(CAST(s.IDpol AS FLOAT) AS INT)      AS policy_id,
       CAST(s.ClaimAmount AS DECIMAL(12,2))     AS claim_amount
INTO cln.claim_rejected
FROM stg.freMTPL2sev AS s
LEFT JOIN cln.policy AS p
    ON CAST(CAST(s.IDpol AS FLOAT) AS INT) = p.policy_id
WHERE p.policy_id IS NULL;
GO

-- Check, should be 26444 and 195
SELECT COUNT(*) AS claims   FROM cln.claim;
SELECT COUNT(*) AS rejected FROM cln.claim_rejected;

-- The first query only keep claims with an exisiting policy by using inner join.
-- The second finds policies that do not exist by using left join is null and adds them to a seperate table instead of discarding.
-- The two findings should add up to 26,639 claim rows which they do. (26444 + 195 = 26639)

-- Now we log everything

USE MotorInsurance;
GO

INSERT INTO dwh.dq_log (rule_name, description, rows_affected)
SELECT 'exposure_capped', 'Exposure above 1 year capped at 1', SUM(exposure_capped_flag)
FROM cln.policy
UNION ALL
SELECT 'vehicle_age_capped', 'Vehicle age above 30 capped at 30', SUM(vehicle_age_capped_flag)
FROM cln.policy
UNION ALL
SELECT 'hidden_char_removed', 'Hidden line-break removed from text columns', COUNT(*)
FROM stg.freMTPL2freq
WHERE RIGHT(Region, 1) = CHAR(13)
UNION ALL
SELECT 'id_scientific_notation', 'Policy ID stored as 1E+05 converted to 100000', COUNT(*)
FROM stg.freMTPL2freq
WHERE TRY_CAST(IDpol AS INT) IS NULL
UNION ALL
SELECT 'orphan_claims_rejected', 'Claims with no matching policy moved to cln.claim_rejected', COUNT(*)
FROM cln.claim_rejected
UNION ALL
SELECT 'claimed_no_claim_row', 'ClaimNb > 0 but no claim row: kept for frequency, excluded from severity', COUNT(*)
FROM cln.policy AS p
LEFT JOIN cln.claim AS c ON p.policy_id = c.policy_id
WHERE p.claim_count > 0 AND c.policy_id IS NULL;
GO

SELECT * FROM dwh.dq_log;

-- This log documents and counts proof of all cleaning decisions made. 
