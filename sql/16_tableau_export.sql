SELECT r.region_name, da.age_band,
       SUM(f.exposure)           AS exposure_years,
       SUM(f.claim_count)        AS claims,
       SUM(f.claims_with_amount) AS claim_rows,
       SUM(cc.capped_cost)       AS capped_cost
FROM dwh.fact_policy AS f
INNER JOIN dwh.dim_region     AS r  ON f.region_key     = r.region_key
INNER JOIN dwh.dim_driver_age AS da ON f.driver_age_key = da.driver_age_key
LEFT JOIN (SELECT policy_id, SUM(capped_amount) AS capped_cost
           FROM dwh.vw_claim GROUP BY policy_id) AS cc
       ON f.policy_id = cc.policy_id
GROUP BY r.region_name, da.age_band, da.driver_age_key
ORDER BY r.region_name, da.driver_age_key;