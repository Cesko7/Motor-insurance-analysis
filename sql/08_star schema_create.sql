USE MotorInsurance;
GO

DROP TABLE IF EXISTS dwh.fact_policy;
DROP TABLE IF EXISTS dwh.dim_driver_age;
DROP TABLE IF EXISTS dwh.dim_vehicle_age;
DROP TABLE IF EXISTS dwh.dim_bonus_malus;
DROP TABLE IF EXISTS dwh.dim_region;
DROP TABLE IF EXISTS dwh.dim_vehicle;

-- Driver age bands (matches your user story US-1)
CREATE TABLE dwh.dim_driver_age (
    driver_age_key INT IDENTITY(1,1) PRIMARY KEY,
    age_band NVARCHAR(20),
    min_age INT,
    max_age INT
);
INSERT INTO dwh.dim_driver_age (age_band, min_age, max_age) VALUES
('18-25', 18, 25), ('26-40', 26, 40), ('41-60', 41, 60), ('61+', 61, 120);

-- Vehicle age bands (matches US-2)
CREATE TABLE dwh.dim_vehicle_age (
    vehicle_age_key INT IDENTITY(1,1) PRIMARY KEY,
    vehicle_age_band NVARCHAR(20),
    min_age INT,
    max_age INT
);
INSERT INTO dwh.dim_vehicle_age (vehicle_age_band, min_age, max_age) VALUES
('0-2', 0, 2), ('3-9', 3, 9), ('10+', 10, 100);

-- Bonus-malus bands (50 = best discount, 100 = neutral, above 100 = penalty)
CREATE TABLE dwh.dim_bonus_malus (
    bonus_malus_key INT IDENTITY(1,1) PRIMARY KEY,
    bonus_malus_band NVARCHAR(30),
    min_score INT,
    max_score INT
);
INSERT INTO dwh.dim_bonus_malus (bonus_malus_band, min_score, max_score) VALUES
('Max bonus (50)', 50, 50), ('Bonus (51-99)', 51, 99),
('Neutral (100)', 100, 100), ('Malus (101+)', 101, 350);

-- Regions come straight from the clean data
CREATE TABLE dwh.dim_region (
    region_key INT IDENTITY(1,1) PRIMARY KEY,
    region_name NVARCHAR(100)
);
INSERT INTO dwh.dim_region (region_name)
SELECT DISTINCT region FROM cln.policy ORDER BY region;

-- Vehicle = every brand and fuel type combination
CREATE TABLE dwh.dim_vehicle (
    vehicle_key INT IDENTITY(1,1) PRIMARY KEY, 
    vehicle_brand NVARCHAR(50),
    fuel_type NVARCHAR(50)
);
INSERT INTO dwh.dim_vehicle (vehicle_brand, fuel_type)
SELECT DISTINCT vehicle_brand, fuel_type FROM cln.policy
ORDER BY vehicle_brand, fuel_type;
GO

-- Check to see if everything worked.

SELECT * FROM dwh.dim_driver_age;
SELECT * FROM dwh.dim_vehicle_age;
SELECT * FROM dwh.dim_bonus_malus;
SELECT COUNT(*) AS regions  FROM dwh.dim_region;
SELECT COUNT(*) AS vehicles FROM dwh.dim_vehicle;
SELECT * FROM dwh.dim_vehicle;

-- 