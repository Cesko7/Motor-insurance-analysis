USE MotorInsurance;
GO

-- A. Duplicate policy IDs? (expect no rows)
SELECT IDpol, COUNT(*) AS dup_ID
FROM stg.freMTPL2freq
GROUP BY IDpol
HAVING COUNT(*) > 1;

-- B. How many rows break our two rules? (exposure age, vehicle age)
SELECT
    SUM(CASE WHEN TRY_CAST(Exposure AS FLOAT) > 1 THEN 1 ELSE 0 END) AS exposure_over_1,
    SUM(CASE WHEN TRY_CAST(VehAge AS INT) > 30 THEN 1 ELSE 0 END)     AS vehage_over_30
FROM stg.freMTPL2freq;

-- C. Any value that can't become a number? (expect 0)
SELECT COUNT(*) AS failed_conversions
FROM stg.freMTPL2freq
WHERE TRY_CAST(IDpol AS INT) IS NULL
   OR TRY_CAST(ClaimNb AS INT) IS NULL
   OR TRY_CAST(Exposure AS FLOAT) IS NULL
   OR TRY_CAST(DrivAge AS INT) IS NULL
   OR TRY_CAST(BonusMalus AS INT) IS NULL;

-- A. We found no duplicate ID number which is why it's blank, this is good.
-- B. 0.16% of exposure age and 0.18% of vehicle age breaks are rules. Rule is broken if exposure is > 1 or vehicle age is > 30. 
-- C. We found a failed conversation meaning one row has a value tha cannot become a number and we need to retry our search.

SELECT *
FROM stg.freMTPL2freq
WHERE TRY_CAST(IDpol AS INT) IS NULL
   OR TRY_CAST(ClaimNb AS INT) IS NULL
   OR TRY_CAST(Exposure AS FLOAT) IS NULL
   OR TRY_CAST(DrivAge AS INT) IS NULL
   OR TRY_CAST(BonusMalus AS INT) IS NULL;

-- We look for exactly what the probelm is. The issue is the IDpol number became too big and wrote itself in scientific notation.
-- To fix this we will transform it in the future.

SELECT COUNT(*) AS bad_claim_rows
FROM stg.freMTPL2sev
WHERE TRY_CAST(IDpol AS INT) IS NULL
   OR TRY_CAST(ClaimAmount AS DECIMAL(12,2)) IS NULL;

-- This is a safety check to make sure the only prior issue was in the IDpol and nowhere else. Everything else checks out fine. 
