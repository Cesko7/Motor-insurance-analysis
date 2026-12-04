USE MotorInsurance;
GO

CREATE TABLE stg.freMTPL2freq (
    IDpol NVARCHAR(50), ClaimNb NVARCHAR(50), Exposure NVARCHAR(50),
    VehPower NVARCHAR(50), VehAge NVARCHAR(50), DrivAge NVARCHAR(50),
    BonusMalus NVARCHAR(50), VehBrand NVARCHAR(50), VehGas NVARCHAR(50),
    Area NVARCHAR(50), Density NVARCHAR(50), Region NVARCHAR(50)
);

CREATE TABLE stg.freMTPL2sev (
    IDpol NVARCHAR(50), ClaimAmount NVARCHAR(50)
);