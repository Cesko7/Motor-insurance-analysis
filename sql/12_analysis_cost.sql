USE MotorInsurance;
GO

-- Q5: Frequency, severity and pure premium by driver age band
WITH by_age AS (
    SELECT da.age_band, da.driver_age_key,
           SUM(f.claim_count) / SUM(f.exposure)                             AS frequency,
           SUM(f.total_claim_amount) / NULLIF(SUM(f.claims_with_amount), 0) AS severity
    FROM dwh.fact_policy AS f
    INNER JOIN dwh.dim_driver_age AS da ON f.driver_age_key = da.driver_age_key
    GROUP BY da.age_band, da.driver_age_key
)
SELECT age_band,
       ROUND(frequency, 4)            AS frequency,
       ROUND(severity, 0)             AS avg_claim_cost,
       ROUND(frequency * severity, 2) AS pure_premium
FROM by_age
ORDER BY driver_age_key;

-- We use NULLIF in case there's a 0, since we can't divide by 0 it returns null. It's a saftey net procedure.

-- Q5. From this we see that the 18-25 age band have a pure premium of 896.68. 
-- This is about 4-5 times larger than the other age bands and each claim costs significantly more than the others.
-- One thing to note is a few outliers can drag the average up a lot since we are multiplying frewuency by severity.

-- Q6: Is the high 18-25 claim cost driven by a few huge claims?
SELECT DISTINCT
       da.age_band,
       COUNT(*) OVER (PARTITION BY da.age_band)                       AS claims,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY c.claim_amount)
            OVER (PARTITION BY da.age_band)                           AS median_claim,
       AVG(c.claim_amount) OVER (PARTITION BY da.age_band)            AS average_claim,
       MAX(c.claim_amount) OVER (PARTITION BY da.age_band)            AS largest_claim
FROM cln.claim AS c
INNER JOIN cln.policy AS p        ON c.policy_id = p.policy_id
INNER JOIN dwh.dim_driver_age AS da ON p.driver_age BETWEEN da.min_age AND da.max_age
ORDER BY da.age_band;

-- Q6. This data is very insightful to us. We see here that the medium claim for 18-25 age band drivers is about the
-- same as the rest, so what does this mean? This means that a young driver's claim costs about the same as everyone else.
-- The largest claim was 4014500.56 which spread over the 2403 claims would raise the average claim cost up tremendiously
-- hence explaining why the average claim was so high. If you removed that one claim the average claim for drivers aged 18-25
-- would be about 3400. Which is still high but not so dramatic. The main takaway here is young drivers do claim more often 
-- but, it's also done relaibly/responsibly so. 
-- Note: This is why insurers usually cap large claims when pricing. They don't want a few outliers to ruin it for everyone else.


-- Q7: Pure premium after capping each claim at 100,000 (I picked this number as a judgemnt call. Different insurers have different caps.)
WITH claim_level AS (
    SELECT da.age_band, da.driver_age_key, c.claim_amount,
           CASE WHEN c.claim_amount > 100000 THEN 100000
                ELSE c.claim_amount END AS capped_amount
    FROM cln.claim AS c
    INNER JOIN cln.policy AS p          ON c.policy_id = p.policy_id
    INNER JOIN dwh.dim_driver_age AS da ON p.driver_age BETWEEN da.min_age AND da.max_age
),
severity AS (
    SELECT age_band, driver_age_key,
           AVG(claim_amount)  AS raw_severity,
           AVG(capped_amount) AS capped_severity,
           SUM(CASE WHEN claim_amount > 100000 THEN 1 ELSE 0 END) AS claims_over_cap
    FROM claim_level
    GROUP BY age_band, driver_age_key
),
frequency AS (
    SELECT da.driver_age_key,
           SUM(f.claim_count) / SUM(f.exposure) AS freq
    FROM dwh.fact_policy AS f
    INNER JOIN dwh.dim_driver_age AS da ON f.driver_age_key = da.driver_age_key
    GROUP BY da.driver_age_key
)
SELECT s.age_band,
       s.claims_over_cap,
       ROUND(s.raw_severity, 0)            AS raw_severity,
       ROUND(s.capped_severity, 0)         AS capped_severity,
       ROUND(fr.freq * s.raw_severity, 2)    AS raw_pure_premium,
       ROUND(fr.freq * s.capped_severity, 2) AS capped_pure_premium
FROM severity AS s
INNER JOIN frequency AS fr ON s.driver_age_key = fr.driver_age_key
ORDER BY s.driver_age_key;

-- Q7. There were about 41 claims that went over cap and they actually heavily affected and skewed the data. 
-- Our first real change is drivers 18-25 actually cost 2.2 times more than those aged 26-40 and not 4-5 times higher as listed before.
-- Another is the premium dropped for everyone a good amount but changes the most for young drivers by more than half. 

-- Q8: Which regions generate the most claim cost? (capped at 100,000)
WITH region_cost AS (
    SELECT r.region_name,
           SUM(CASE WHEN c.claim_amount > 100000 THEN 100000
                    ELSE c.claim_amount END) AS total_cost
    FROM cln.claim AS c
    INNER JOIN dwh.fact_policy AS f ON c.policy_id = f.policy_id
    INNER JOIN dwh.dim_region  AS r ON f.region_key = r.region_key
    GROUP BY r.region_name
)
SELECT region_name,
       ROUND(total_cost, 0) AS total_cost,
       ROUND(100.0 * total_cost / SUM(total_cost) OVER (), 1) AS pct_of_total,
       ROUND(100.0 * SUM(total_cost) OVER (ORDER BY total_cost DESC ROWS UNBOUNDED PRECEDING)
                   / SUM(total_cost) OVER (), 1)    AS cumulative_pct
FROM region_cost
ORDER BY total_cost DESC;

-- Q8. We are answering the 80/20 question of how many regions make up 80% of costs. The answer to that is about 7. 
-- With Centre being about 25% alone. However, Centre could just be really big so we have to include region size as well. 

-- Q9: Does each region cost more or less than its size suggests?
WITH exposure AS (
    SELECT region_key, SUM(exposure) AS exposure_years
    FROM dwh.fact_policy
    GROUP BY region_key
),
cost AS (
    SELECT f.region_key,
           SUM(CASE WHEN c.claim_amount > 100000 THEN 100000
                    ELSE c.claim_amount END) AS total_cost
    FROM cln.claim AS c
    INNER JOIN dwh.fact_policy AS f ON c.policy_id = f.policy_id
    GROUP BY f.region_key
),
combined AS (
    SELECT r.region_name, e.exposure_years, c.total_cost
    FROM exposure AS e
    INNER JOIN cost AS c ON e.region_key = c.region_key
    INNER JOIN dwh.dim_region AS r ON e.region_key = r.region_key
)
SELECT region_name,
       ROUND(exposure_years, 0)                                       AS exposure_years,
       ROUND(100.0 * exposure_years / SUM(exposure_years) OVER (), 1) AS pct_of_exposure,
       ROUND(100.0 * total_cost / SUM(total_cost) OVER (), 1)         AS pct_of_cost,
       ROUND((1.0 * total_cost / SUM(total_cost) OVER ())
           / (exposure_years / SUM(exposure_years) OVER ()), 2)       AS cost_index
FROM combined
ORDER BY cost_index DESC;

-- Q9. Cost index measures how much an area costs based on its size. So 1 is average anything less than 1 means the area
-- cost less than expected and anything greater than 1 means it costs more.
-- For this we should ignore the tiny regions since they do not have enough data and could be extreme or swayed heavily by one claim.
-- Meaning we should look at the larger areas like Rhone-Alpes, Provences, Ile-de-France and so on. These reigons all
-- have a higher cost index than average. Notably the largest region (Centre) has a 0.88 cost index, which is less than average.
