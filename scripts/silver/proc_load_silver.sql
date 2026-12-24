/*
===============================================================================
Stored Procedure: Load Silver Layer (bronze -> silver)
===============================================================================
Purpose:
    Empties each silver table, then reloads it with cleaned data from bronze.

Usage:
    EXEC silver.load_silver;

Progress:
    [x] crm_cust_info
    [x] crm_prd_info
    [ ] crm_sales_details
    [ ] erp_cust_az12
    [ ] erp_loc_a101
    [ ] erp_px_cat_g1v2

Run order: 5 of 5
===============================================================================
*/

USE DataWarehouse;
GO

CREATE OR ALTER PROCEDURE silver.load_silver AS
BEGIN
    BEGIN TRY
        PRINT '===============================';
        PRINT 'Loading silver layer...';
        PRINT '===============================';

        PRINT '-------------------------------';
        PRINT 'Loading CRM Tables...';
        PRINT '-------------------------------';

        -- ---------------------------------------------------------------------
        -- crm_cust_info
        -- ---------------------------------------------------------------------
        PRINT '>> silver.crm_cust_info';
        TRUNCATE TABLE silver.crm_cust_info;
        INSERT INTO silver.crm_cust_info (
            cst_id,
            cst_key,
            cst_firstname,
            cst_lastname,
            cst_marital_status,
            cst_gndr,
            cst_create_date
        )
        SELECT
            cst_id,
            cst_key,
            TRIM(cst_firstname) AS cst_firstname, -- Some names have extra spaces
            TRIM(cst_lastname)  AS cst_lastname,
            CASE UPPER(TRIM(cst_marital_status))  -- Replace codes with readable values
                WHEN 'M' THEN 'Married'
                WHEN 'S' THEN 'Single'
                ELSE 'n/a'
            END AS cst_marital_status,
            CASE UPPER(TRIM(cst_gndr))
                WHEN 'M' THEN 'Male'
                WHEN 'F' THEN 'Female'
                ELSE 'n/a'
            END AS cst_gndr,
            cst_create_date
        FROM (
            -- Some customers appear more than once: number their rows, newest first
            SELECT
                *,
                ROW_NUMBER() OVER (PARTITION BY cst_id ORDER BY cst_create_date DESC) AS row_num
            FROM bronze.crm_cust_info
            WHERE cst_id IS NOT NULL
        ) AS t
        WHERE row_num = 1; -- Keep only the newest row per customer

        -- ---------------------------------------------------------------------
        -- crm_prd_info
        -- ---------------------------------------------------------------------
        PRINT '>> silver.crm_prd_info';
        TRUNCATE TABLE silver.crm_prd_info;
        INSERT INTO silver.crm_prd_info (
            prd_id,
            cat_id,
            prd_key,
            prd_nm,
            prd_cost,
            prd_line,
            prd_start_dt,
            prd_end_dt
        )
        SELECT
            prd_id,
            -- The source key holds two values, e.g. 'CO-RF-FR-R92B-58':
            -- 'CO-RF' is the category (ERP writes it 'CO_RF'), the rest is the
            -- product key used in crm_sales_details
            REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_') AS cat_id,
            SUBSTRING(prd_key, 7, LEN(prd_key))         AS prd_key,
            prd_nm,
            ISNULL(prd_cost, 0) AS prd_cost, -- Missing costs become 0
            CASE UPPER(TRIM(prd_line))       -- Replace codes with readable values
                WHEN 'M' THEN 'Mountain'
                WHEN 'R' THEN 'Road'
                WHEN 'T' THEN 'Touring'
                WHEN 'S' THEN 'Other Sales'
                ELSE 'n/a'
            END AS prd_line,
            prd_start_dt,
            -- Many source end dates fall before the start date, so rebuild them:
            -- a version ends the day before the next one starts (NULL = current)
            DATEADD(
                DAY,
                -1,
                LEAD(prd_start_dt) OVER (PARTITION BY prd_key ORDER BY prd_start_dt)
            ) AS prd_end_dt
        FROM bronze.crm_prd_info;

        -- TODO: crm_sales_details
        --       Convert INT dates to DATE (invalid ones to NULL); fix sales and
        --       price where sales <> quantity * price

        -- TODO: erp_cust_az12
        --       Remove the 'NAS' prefix from cid; set future birthdates to NULL;
        --       standardize gen

        -- TODO: erp_loc_a101
        --       Remove '-' from cid; standardize country names; handle blanks

        -- TODO: erp_px_cat_g1v2
        --       Check quality, then copy across
    END TRY
    BEGIN CATCH
        PRINT '======================================';
        PRINT 'Error occurred while loading silver';
        PRINT 'Error Message: ' + ERROR_MESSAGE();
        PRINT 'Error Number: ' + CAST(ERROR_NUMBER() AS NVARCHAR(10));
        PRINT '======================================';
    END CATCH
END;
GO
