USE MotorInsurance;
GO

CREATE TABLE dwh.etl_log (
    run_id      INT IDENTITY(1,1) PRIMARY KEY,
    step_name   NVARCHAR(100),
    status      NVARCHAR(20),
    rows_loaded INT,
    message     NVARCHAR(500),
    logged_at   DATETIME DEFAULT GETDATE()
);
GO

-- We created a log table (run this only once)
-- Now we create the procedure

USE MotorInsurance;
GO

CREATE OR ALTER PROCEDURE dwh.usp_run_etl
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @rows INT;

    BEGIN TRY
        INSERT INTO dwh.etl_log (step_name, status) VALUES ('ETL run', 'Started');

        ---------- TRANSFORM: clean policies ----------
        DROP TABLE IF EXISTS cln.policy;
        SELECT
            CAST(CAST(IDpol AS FLOAT) AS INT) AS policy_id,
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
        SET @rows = @@ROWCOUNT;
        INSERT INTO dwh.etl_log (step_name, status, rows_loaded) VALUES ('cln.policy', 'OK', @rows);

        ---------- TRANSFORM: clean claims ----------
        DROP TABLE IF EXISTS cln.claim;
        SELECT CAST(CAST(s.IDpol AS FLOAT) AS INT)  AS policy_id,
               CAST(s.ClaimAmount AS DECIMAL(12,2)) AS claim_amount
        INTO cln.claim
        FROM stg.freMTPL2sev AS s
        INNER JOIN cln.policy AS p
            ON CAST(CAST(s.IDpol AS FLOAT) AS INT) = p.policy_id;
        SET @rows = @@ROWCOUNT;
        INSERT INTO dwh.etl_log (step_name, status, rows_loaded) VALUES ('cln.claim', 'OK', @rows);

        DROP TABLE IF EXISTS cln.claim_rejected;
        SELECT CAST(CAST(s.IDpol AS FLOAT) AS INT)  AS policy_id,
               CAST(s.ClaimAmount AS DECIMAL(12,2)) AS claim_amount
        INTO cln.claim_rejected
        FROM stg.freMTPL2sev AS s
        LEFT JOIN cln.policy AS p
            ON CAST(CAST(s.IDpol AS FLOAT) AS INT) = p.policy_id
        WHERE p.policy_id IS NULL;
        SET @rows = @@ROWCOUNT;
        INSERT INTO dwh.etl_log (step_name, status, rows_loaded) VALUES ('cln.claim_rejected', 'OK', @rows);

        ---------- LOAD: dimensions ----------
        DROP TABLE IF EXISTS dwh.fact_policy;
        DROP TABLE IF EXISTS dwh.dim_driver_age;
        DROP TABLE IF EXISTS dwh.dim_vehicle_age;
        DROP TABLE IF EXISTS dwh.dim_bonus_malus;
        DROP TABLE IF EXISTS dwh.dim_region;
        DROP TABLE IF EXISTS dwh.dim_vehicle;

        CREATE TABLE dwh.dim_driver_age (
            driver_age_key INT IDENTITY(1,1) PRIMARY KEY,
            age_band NVARCHAR(20), min_age INT, max_age INT);
        INSERT INTO dwh.dim_driver_age (age_band, min_age, max_age) VALUES
            ('18-25', 18, 25), ('26-40', 26, 40), ('41-60', 41, 60), ('61+', 61, 120);

        CREATE TABLE dwh.dim_vehicle_age (
            vehicle_age_key INT IDENTITY(1,1) PRIMARY KEY,
            vehicle_age_band NVARCHAR(20), min_age INT, max_age INT);
        INSERT INTO dwh.dim_vehicle_age (vehicle_age_band, min_age, max_age) VALUES
            ('0-2', 0, 2), ('3-9', 3, 9), ('10+', 10, 100);

        CREATE TABLE dwh.dim_bonus_malus (
            bonus_malus_key INT IDENTITY(1,1) PRIMARY KEY,
            bonus_malus_band NVARCHAR(30), min_score INT, max_score INT);
        INSERT INTO dwh.dim_bonus_malus (bonus_malus_band, min_score, max_score) VALUES
            ('Max bonus (50)', 50, 50), ('Bonus (51-99)', 51, 99),
            ('Neutral (100)', 100, 100), ('Malus (101+)', 101, 350);

        CREATE TABLE dwh.dim_region (
            region_key INT IDENTITY(1,1) PRIMARY KEY, region_name NVARCHAR(100));
        INSERT INTO dwh.dim_region (region_name)
            SELECT DISTINCT region FROM cln.policy ORDER BY region;

        CREATE TABLE dwh.dim_vehicle (
            vehicle_key INT IDENTITY(1,1) PRIMARY KEY,
            vehicle_brand NVARCHAR(50), fuel_type NVARCHAR(50));
        INSERT INTO dwh.dim_vehicle (vehicle_brand, fuel_type)
            SELECT DISTINCT vehicle_brand, fuel_type FROM cln.policy
            ORDER BY vehicle_brand, fuel_type;

        INSERT INTO dwh.etl_log (step_name, status, rows_loaded)
            VALUES ('dimensions', 'OK', (SELECT COUNT(*) FROM dwh.dim_region));

        ---------- LOAD: fact table ----------
        CREATE TABLE dwh.fact_policy (
            policy_id               INT PRIMARY KEY,
            driver_age_key          INT NOT NULL REFERENCES dwh.dim_driver_age(driver_age_key),
            vehicle_age_key         INT NOT NULL REFERENCES dwh.dim_vehicle_age(vehicle_age_key),
            bonus_malus_key         INT NOT NULL REFERENCES dwh.dim_bonus_malus(bonus_malus_key),
            region_key              INT NOT NULL REFERENCES dwh.dim_region(region_key),
            vehicle_key             INT NOT NULL REFERENCES dwh.dim_vehicle(vehicle_key),
            area                    NVARCHAR(10),
            vehicle_power           INT,
            density                 INT,
            exposure                FLOAT,
            claim_count             INT,
            claims_with_amount      INT,
            total_claim_amount      DECIMAL(14,2),
            exposure_capped_flag    BIT,
            vehicle_age_capped_flag BIT);

        INSERT INTO dwh.fact_policy
        SELECT p.policy_id, da.driver_age_key, va.vehicle_age_key, bm.bonus_malus_key,
               r.region_key, v.vehicle_key, p.area, p.vehicle_power, p.density,
               p.exposure, p.claim_count,
               ISNULL(c.claims_with_amount, 0), ISNULL(c.total_claim_amount, 0),
               p.exposure_capped_flag, p.vehicle_age_capped_flag
        FROM cln.policy AS p
        INNER JOIN dwh.dim_driver_age  AS da ON p.driver_age  BETWEEN da.min_age   AND da.max_age
        INNER JOIN dwh.dim_vehicle_age AS va ON p.vehicle_age BETWEEN va.min_age   AND va.max_age
        INNER JOIN dwh.dim_bonus_malus AS bm ON p.bonus_malus BETWEEN bm.min_score AND bm.max_score
        INNER JOIN dwh.dim_region      AS r  ON p.region = r.region_name
        INNER JOIN dwh.dim_vehicle     AS v  ON p.vehicle_brand = v.vehicle_brand
                                            AND p.fuel_type = v.fuel_type
        LEFT JOIN (SELECT policy_id, COUNT(*) AS claims_with_amount,
                          SUM(claim_amount) AS total_claim_amount
                   FROM cln.claim GROUP BY policy_id) AS c
            ON p.policy_id = c.policy_id;
        SET @rows = @@ROWCOUNT;
        INSERT INTO dwh.etl_log (step_name, status, rows_loaded) VALUES ('fact_policy', 'OK', @rows);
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

        ---------- DATA QUALITY LOG ----------
        TRUNCATE TABLE dwh.dq_log;
        INSERT INTO dwh.dq_log (rule_name, description, rows_affected)
        SELECT 'exposure_capped', 'Exposure above 1 year capped at 1', SUM(exposure_capped_flag) FROM cln.policy
        UNION ALL
        SELECT 'vehicle_age_capped', 'Vehicle age above 30 capped at 30', SUM(vehicle_age_capped_flag) FROM cln.policy
        UNION ALL
        SELECT 'hidden_char_removed', 'Hidden line-break removed from text columns', COUNT(*)
        FROM stg.freMTPL2freq WHERE RIGHT(Region, 1) = CHAR(13)
        UNION ALL
        SELECT 'id_scientific_notation', 'Policy ID stored as 1E+05 converted to 100000', COUNT(*)
        FROM stg.freMTPL2freq WHERE TRY_CAST(IDpol AS INT) IS NULL
        UNION ALL
        SELECT 'orphan_claims_rejected', 'Claims with no matching policy moved to cln.claim_rejected', COUNT(*)
        FROM cln.claim_rejected
        UNION ALL
        SELECT 'claimed_no_claim_row', 'ClaimNb > 0 but no claim row: kept for frequency, excluded from severity', COUNT(*)
        FROM cln.policy AS p
        LEFT JOIN cln.claim AS c ON p.policy_id = c.policy_id
        WHERE p.claim_count > 0 AND c.policy_id IS NULL;
        INSERT INTO dwh.etl_log (step_name, status, rows_loaded)
            VALUES ('dwh.dq_log', 'OK', (SELECT COUNT(*) FROM dwh.dq_log));

        INSERT INTO dwh.etl_log (step_name, status) VALUES ('ETL run', 'Finished');
    END TRY
    BEGIN CATCH
        INSERT INTO dwh.etl_log (step_name, status, message)
            VALUES ('ETL run', 'FAILED', ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

EXEC dwh.usp_run_etl;
SELECT * FROM dwh.etl_log ORDER BY run_id;

-- Some findings
-- 195 claims had no matching policies. 
-- ## Data quality findings
-- 9,116 policies show a claim count but have no claim record. Kept for frequency, excluded from severity
-- 1,224 policies had exposure above 1 year
-- 1,116 vehicles aged over 30 years
-- Fixed the policy ID that wa stored in notation. It now reads 100000
-- Hidden line-break characters removed from text columns (678,012 rows)
