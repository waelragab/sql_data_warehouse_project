/*
===============================================================================
Create Database and Schemas
===============================================================================
Purpose:
    Creates the 'DataWarehouse' database and its three schemas:
    bronze (raw data), silver (cleaned data) and gold (business-ready data).

WARNING:
    If 'DataWarehouse' already exists, it is DROPPED and all of its data is
    permanently deleted.

Run order: 1 of 6
===============================================================================
*/

USE master;
GO

-- Drop the database if it already exists
IF EXISTS (SELECT 1 FROM sys.databases WHERE name = 'DataWarehouse')
BEGIN
    ALTER DATABASE DataWarehouse SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE DataWarehouse;
END;
GO

CREATE DATABASE DataWarehouse;
GO

USE DataWarehouse;
GO

-- One schema per layer
CREATE SCHEMA bronze;
GO

CREATE SCHEMA silver;
GO

CREATE SCHEMA gold;
GO
