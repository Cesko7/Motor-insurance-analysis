-- Up until this point we've essential just bulit the warehouse. Now we answer questions that were asked to us.

USE MotorInsurance;
GO

-- Q1: Which driver age bands claim most often?
SELECT da.age_band,
       COUNT(*)                                          AS policies,
       ROUND(SUM(f.exposure), 0)                         AS exposure_years,
       SUM(f.claim_count)                                AS claims,
       ROUND(SUM(f.claim_count) / SUM(f.exposure), 4)    AS frequency
FROM dwh.fact_policy AS f
INNER JOIN dwh.dim_driver_age AS da ON f.driver_age_key = da.driver_age_key
GROUP BY da.age_band, da.driver_age_key
ORDER BY da.driver_age_key;

-- Q2: How does each age band compare to the overall average?
WITH overall AS (
    SELECT SUM(claim_count) / SUM(exposure) AS overall_freq
    FROM dwh.fact_policy
),
by_age AS (
    SELECT da.age_band, da.driver_age_key,
           SUM(f.claim_count) / SUM(f.exposure) AS frequency
    FROM dwh.fact_policy AS f
    INNER JOIN dwh.dim_driver_age AS da ON f.driver_age_key = da.driver_age_key
    GROUP BY da.age_band, da.driver_age_key
)
SELECT b.age_band,
       ROUND(b.frequency, 4)                  AS frequency,
       ROUND(b.frequency / o.overall_freq, 2) AS times_the_average
FROM by_age AS b
CROSS JOIN overall AS o
ORDER BY b.driver_age_key;

-- Q3: Does the bonus-malus score predict claims?
SELECT bm.bonus_malus_band,
       COUNT(*)                                       AS policies,
       SUM(f.claim_count)                             AS claims,
       ROUND(SUM(f.claim_count) / SUM(f.exposure), 4) AS frequency
FROM dwh.fact_policy AS f
INNER JOIN dwh.dim_bonus_malus AS bm ON f.bonus_malus_key = bm.bonus_malus_key
GROUP BY bm.bonus_malus_band, bm.bonus_malus_key
ORDER BY bm.bonus_malus_key;

-- Q4: Which regions claim most often?
WITH by_region AS (
    SELECT r.region_name,
           ROUND(SUM(f.exposure), 0)                      AS exposure_years,
           SUM(f.claim_count) / SUM(f.exposure)           AS frequency
    FROM dwh.fact_policy AS f
    INNER JOIN dwh.dim_region AS r ON f.region_key = r.region_key
    GROUP BY r.region_name
)
SELECT region_name,
       exposure_years,
       ROUND(frequency, 4) AS frequency,
       RANK() OVER (ORDER BY frequency DESC) AS freq_rank
FROM by_region
ORDER BY freq_rank;

-- Q1. The 18-25 age band claims 1.75 times more than the average. While the rest are around average.
-- Q2. The rest are actually average or slighty below meaning the 18-25 age band is most likely to be a liabilaty. 
-- Q3. The score predicts claims very well. As the score rises we see that the frequency also rises. An example is malus
-- drivers claim about 4.7 times more than max bonus ones. 

-- Q4. This data is interesting, if we look at Corse and Ile-de-France they rank 1 and 3 however they say different things.
-- Despite having a similar frequency, Ile-de-France is a much higher risk than Corse due to having 30,198 policy years
-- compared to Corse's 1,766. 
