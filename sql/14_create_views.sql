USE MotorInsurance;
GO

CREATE OR ALTER VIEW dwh.vw_claim AS
SELECT policy_id,
       claim_amount,
       CASE WHEN claim_amount > 100000 THEN 100000
            ELSE claim_amount END AS capped_amount
FROM cln.claim;
GO

SELECT COUNT(*) FROM dwh.vw_claim;

-- This is just a view for power BI.
