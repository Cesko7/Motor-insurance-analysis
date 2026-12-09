USE MotorInsurance;
GO

DROP TABLE IF EXISTS dwh.fact_policy;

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
    vehicle_age_capped_flag BIT
);
GO

INSERT INTO dwh.fact_policy
SELECT
    p.policy_id,
    da.driver_age_key,
    va.vehicle_age_key,
    bm.bonus_malus_key,
    r.region_key,
    v.vehicle_key,
    p.area,
    p.vehicle_power,
    p.density,
    p.exposure,
    p.claim_count,
    ISNULL(c.claims_with_amount, 0),
    ISNULL(c.total_claim_amount, 0),
    p.exposure_capped_flag,
    p.vehicle_age_capped_flag
FROM cln.policy AS p
INNER JOIN dwh.dim_driver_age  AS da ON p.driver_age  BETWEEN da.min_age   AND da.max_age
INNER JOIN dwh.dim_vehicle_age AS va ON p.vehicle_age BETWEEN va.min_age   AND va.max_age
INNER JOIN dwh.dim_bonus_malus AS bm ON p.bonus_malus BETWEEN bm.min_score AND bm.max_score
INNER JOIN dwh.dim_region      AS r  ON p.region = r.region_name
INNER JOIN dwh.dim_vehicle     AS v  ON p.vehicle_brand = v.vehicle_brand
                                    AND p.fuel_type = v.fuel_type
LEFT JOIN (
    SELECT policy_id,
           COUNT(*)          AS claims_with_amount,
           SUM(claim_amount) AS total_claim_amount
    FROM cln.claim
    GROUP BY policy_id
) AS c ON p.policy_id = c.policy_id;
GO

-- References tells SQL that each key MUST exist in its dimension.
-- The left join total claims per policy. So if a policy has two claims it also has two rows, but we only want one row per policy in the table. This address that.
-- The ISNULL like swaps a blank spot for a 0 so policies with no claims read back a 0 instead of nothing.

-- Now we check everything is good.

SELECT COUNT(*) AS policies FROM dwh.fact_policy;

SELECT SUM(claims_with_amount) AS claim_rows,
       SUM(total_claim_amount) AS total_cost
FROM dwh.fact_policy;

-- Everything is good and counted for!

SELECT d.age_band,
       SUM(f.claim_count) / SUM(f.exposure) AS claim_frequency
FROM dwh.fact_policy AS f
INNER JOIN dwh.dim_driver_age AS d ON f.driver_age_key = d.driver_age_key
GROUP BY d.age_band, d.min_age
ORDER BY d.min_age;

-- Findings
-- This shows uses how frequent each driver age makes a claim. For instance drivers between the ages of
-- 18-25 have almost double the amount of claims as the drivers aged 26-40. 
