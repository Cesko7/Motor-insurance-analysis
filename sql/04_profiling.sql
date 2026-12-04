USE MotorInsurance;
GO

-- 1. Peek at the first 10 rows
SELECT TOP 10 * FROM stg.freMTPL2freq;

-- 2. How many policies per area? Which areas have the most and least policies? 
SELECT Area, COUNT(*) AS policies FROM stg.freMTPL2freq
GROUP BY Area
ORDER BY Area;

-- 3. What are the smallest and largest values (TRY_CAST turns text into numbers)
SELECT
    MIN(TRY_CAST(Exposure AS FLOAT))   AS min_exposure,
    MAX(TRY_CAST(Exposure AS FLOAT))   AS max_exposure,
    MIN(TRY_CAST(DrivAge AS INT))      AS min_age,
    MAX(TRY_CAST(DrivAge AS INT))      AS max_age,
    MIN(TRY_CAST(VehAge AS INT))       AS min_vehicle_age,
    MAX(TRY_CAST(VehAge AS INT))       AS max_vehicle_age,
    MIN(TRY_CAST(BonusMalus AS INT))   AS min_bonus_malus,
    MAX(TRY_CAST(BonusMalus AS INT))   AS max_bonus_malus
FROM stg.freMTPL2freq;

-- 4. How many policies had at least one claim?
SELECT COUNT(*) AS policies_with_claims FROM stg.freMTPL2freq
WHERE TRY_CAST(ClaimNb AS INT) > 0;

-- Does anything look impossible?

-- 1. Shows a peek of what the majority of the dataset looks like so anyone viewing can understand what to expect.
-- 2. A has 103937, B 75489, C 191880, D 137167, F 17954. Are C has the most policeis with 191,880, while area F has the least with 17,954.
-- 3. Exposure (0.002, 2.01), Age (18, 100), Vehicle Age (0, 100), Bonus Malus (50, 230)
-- 4. There are 34,060 policies with at least one claim. 
-- 5. Does anything look impossible? Yes, the max vehicle age is 100 which simply cannot be. 
-- As well as the max driver age being 100, however this is plasuible but very unlikely and should be taken into consideration.

-- Findings
-- 1. Exposure max is 2.01 (should be <= 1) -> cap at 1 in Transform.
-- 2. VehAge max is 100 -> flag or cap in Transform
-- 3. Region has a trailing hidden character -> trim in Transform
-- 4. 34060 policies have ClaimNb > 0, but only 26639 claim rows exist -> investigate with JOIN
