/*
===============================================================================
Stored Procedure: Load Bronze Layer (CSV files -> bronze)
===============================================================================
Purpose:
    Empties each bronze table, then reloads it from its CSV file. The data is
    loaded as it is; all cleaning happens in silver.

Usage:
    EXEC bronze.load_bronze;

Notes:
    - Paths are read by the SQL Server machine (here, the Docker container),
      not by your Mac. Change them if your datasets are somewhere else.
    - The CSV files use Windows line endings (CR LF). ROWTERMINATOR = '0x0d0a'
      is needed on Linux/Docker; without it, a hidden CR stays in the last
      column and later comparisons such as gen = 'Male' fail.
    - Known gap: the last line of cust_info.csv (junk, no ID) and of
      CUST_AZ12.csv (customer AW00029483) is not loaded, because each file
      ends on an empty value with no line break.
    - Running this file only creates the procedure. Use the EXEC above to load.

Run order: 3 of 6
===============================================================================
*/

USE DataWarehouse;
GO

CREATE OR ALTER PROCEDURE bronze.load_bronze AS
BEGIN
    BEGIN TRY
        PRINT '===============================';
        PRINT 'Loading bronze layer...';
        PRINT '===============================';

        PRINT '-------------------------------';
        PRINT 'Loading CRM Tables...';
        PRINT '-------------------------------';

        PRINT '>> bronze.crm_cust_info';
        TRUNCATE TABLE bronze.crm_cust_info;
        BULK INSERT bronze.crm_cust_info
        FROM '/sql/dwh_project/01_datasets/source_crm/cust_info.csv'
        WITH (
            FIRSTROW = 2, -- Skip the header row
            FIELDTERMINATOR = ',',
            ROWTERMINATOR = '0x0d0a',
            TABLOCK
        );

        PRINT '>> bronze.crm_prd_info';
        TRUNCATE TABLE bronze.crm_prd_info;
        BULK INSERT bronze.crm_prd_info
        FROM '/sql/dwh_project/01_datasets/source_crm/prd_info.csv'
        WITH (
            FIRSTROW = 2, -- Skip the header row
            FIELDTERMINATOR = ',',
            ROWTERMINATOR = '0x0d0a',
            TABLOCK
        );

        PRINT '>> bronze.crm_sales_details';
        TRUNCATE TABLE bronze.crm_sales_details;
        BULK INSERT bronze.crm_sales_details
        FROM '/sql/dwh_project/01_datasets/source_crm/sales_details.csv'
        WITH (
            FIRSTROW = 2, -- Skip the header row
            FIELDTERMINATOR = ',',
            ROWTERMINATOR = '0x0d0a',
            TABLOCK
        );

        PRINT '-------------------------------';
        PRINT 'Loading ERP Tables...';
        PRINT '-------------------------------';

        PRINT '>> bronze.erp_cust_az12';
        TRUNCATE TABLE bronze.erp_cust_az12;
        BULK INSERT bronze.erp_cust_az12
        FROM '/sql/dwh_project/01_datasets/source_erp/CUST_AZ12.csv'
        WITH (
            FIRSTROW = 2, -- Skip the header row
            FIELDTERMINATOR = ',',
            ROWTERMINATOR = '0x0d0a',
            TABLOCK
        );

        PRINT '>> bronze.erp_loc_a101';
        TRUNCATE TABLE bronze.erp_loc_a101;
        BULK INSERT bronze.erp_loc_a101
        FROM '/sql/dwh_project/01_datasets/source_erp/LOC_A101.csv'
        WITH (
            FIRSTROW = 2, -- Skip the header row
            FIELDTERMINATOR = ',',
            ROWTERMINATOR = '0x0d0a',
            TABLOCK
        );

        PRINT '>> bronze.erp_px_cat_g1v2';
        TRUNCATE TABLE bronze.erp_px_cat_g1v2;
        BULK INSERT bronze.erp_px_cat_g1v2
        FROM '/sql/dwh_project/01_datasets/source_erp/PX_CAT_G1V2.csv'
        WITH (
            FIRSTROW = 2, -- Skip the header row
            FIELDTERMINATOR = ',',
            ROWTERMINATOR = '0x0d0a',
            TABLOCK
        );
    END TRY
    BEGIN CATCH
        PRINT '======================================';
        PRINT 'Error occurred while loading bronze';
        PRINT 'Error Message: ' + ERROR_MESSAGE();
        PRINT 'Error Number: ' + CAST(ERROR_NUMBER() AS NVARCHAR(10));
        PRINT '======================================';
    END CATCH
END;
GO
