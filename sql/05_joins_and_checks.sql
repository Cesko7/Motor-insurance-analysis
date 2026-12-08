USE MotorInsurance;
GO

-- A. Peek at the claims table
SELECT TOP 10 * FROM stg.freMTPL2sev;

-- B. Test the hidden-character theory on Region
SELECT COUNT(*) AS rows_with_hidden_char FROM stg.freMTPL2freq
WHERE RIGHT(Region, 1) = CHAR(13);

-- C. How many claim rows, and for how many different policies?
SELECT COUNT(*) AS claim_rows,
       COUNT(DISTINCT IDpol) AS policies_with_claim_rows
FROM stg.freMTPL2sev;

-- D. INNER JOIN: connect policies to their claims
SELECT TOP 10 f.IDpol, f.ClaimNb, f.Area, s.ClaimAmount
FROM stg.freMTPL2freq AS f
INNER JOIN stg.freMTPL2sev AS s
    ON f.IDpol = s.IDpol;

-- E. LEFT JOIN: policies that say they had a claim, but have no claim row
SELECT COUNT(*) AS claimed_but_no_claim_row
FROM stg.freMTPL2freq AS f
LEFT JOIN stg.freMTPL2sev AS s
    ON f.IDpol = s.IDpol
WHERE TRY_CAST(f.ClaimNb AS INT) > 0
  AND s.IDpol IS NULL;

-- F. Claim rows with no matching policy
SELECT COUNT(*) AS orphan_claims
FROM stg.freMTPL2sev AS s
LEFT JOIN stg.freMTPL2freq AS f
    ON s.IDpol = f.IDpol
WHERE f.IDpol IS NULL;

-- G. Policies where the recorded claim count differs from the claim rows
SELECT f.IDpol,
       TRY_CAST(f.ClaimNb AS INT) AS recorded_claims,
       COUNT(s.IDpol) AS claim_rows
FROM stg.freMTPL2freq AS f
LEFT JOIN stg.freMTPL2sev AS s
    ON f.IDpol = s.IDpol
GROUP BY f.IDpol, f.ClaimNb
HAVING TRY_CAST(f.ClaimNb AS INT) <> COUNT(s.IDpol);

-- A. This just shows who ever is reading the dataset what results look like.
-- B. We found 678,012 rows with an extra variable in. Which is almost all of them. 
-- This could potentially mess with results later and may need to be addressed with a transform code.
-- C. We found there are 26,639 claim rows for 24,950 different policies. Some policeis have more than one claim, this is normal.
-- D. We just connected each policy to their claim number and showed its area and amount. 
-- E. This shows that there appear to be 9,116 policies that say they have a claim but no claim row appears. 
-- F. There are 195 orphan claims. An orphan claim is simply a claim that has no matching plociy number 
-- G. We have roughly 9000 values here because there were roughly 9000 mismatched polices. 

-- * Findings *
-- 678012 of 678013 Region values end with a hidden CHAR(13) -> strip in Transform
-- 9116 policies have ClaimNb > 0 but no claim row (plus 1 with a count mismatch), keep them for frequency (ClaimNb), exclude from severity (no amount exists)
-- Since 195 claim rows have no matching policy we will exclude them from analysis. This is to be logged in the data quality table.
-- Note: freq uses claimNb, severity uses claim rows.