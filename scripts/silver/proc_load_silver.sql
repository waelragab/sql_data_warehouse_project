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
    [x] crm_sales_details
    [x] erp_cust_az12
    [x] erp_loc_a101
    [x] erp_px_cat_g1v2

Run order: 5 of 6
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
            CASE
                WHEN SUBSTRING(prd_key, 1, 5) = 'CO-PE' THEN 'CO_PD' -- Pedals: the ERP uses a different code
                ELSE REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_')
            END AS cat_id,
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

        -- ---------------------------------------------------------------------
        -- crm_sales_details
        -- ---------------------------------------------------------------------
        PRINT '>> silver.crm_sales_details';
        TRUNCATE TABLE silver.crm_sales_details;
        INSERT INTO silver.crm_sales_details (
            sls_ord_num,
            sls_prd_key,
            sls_cust_id,
            sls_order_dt,
            sls_ship_dt,
            sls_due_dt,
            sls_sales,
            sls_quantity,
            sls_price
        )
        SELECT
            sls_ord_num,
            sls_prd_key,
            sls_cust_id,
            -- Dates arrive as numbers, e.g. 20101229. Anything that is not
            -- 8 digits (such as 0) is not a real date, so it becomes NULL
            CASE
                WHEN sls_order_dt <= 0 OR LEN(sls_order_dt) != 8 THEN NULL
                ELSE CAST(CAST(sls_order_dt AS VARCHAR(8)) AS DATE)
            END AS sls_order_dt,
            CASE
                WHEN sls_ship_dt <= 0 OR LEN(sls_ship_dt) != 8 THEN NULL
                ELSE CAST(CAST(sls_ship_dt AS VARCHAR(8)) AS DATE)
            END AS sls_ship_dt,
            CASE
                WHEN sls_due_dt <= 0 OR LEN(sls_due_dt) != 8 THEN NULL
                ELSE CAST(CAST(sls_due_dt AS VARCHAR(8)) AS DATE)
            END AS sls_due_dt,
            -- Sales must equal quantity * price: recalculate if missing or wrong
            CASE
                WHEN sls_sales IS NULL
                  OR sls_sales <= 0
                  OR sls_sales != ABS(sls_price) * sls_quantity
                    THEN ABS(sls_price) * sls_quantity
                ELSE sls_sales
            END AS sls_sales,
            sls_quantity,
            -- Missing or negative prices: work them out from sales and quantity
            -- (NULLIF avoids dividing by zero)
            CASE
                WHEN sls_price IS NULL OR sls_price <= 0
                    THEN sls_sales / NULLIF(sls_quantity, 0)
                ELSE sls_price
            END AS sls_price
        FROM bronze.crm_sales_details;

        PRINT '-------------------------------';
        PRINT 'Loading ERP Tables...';
        PRINT '-------------------------------';

        -- ---------------------------------------------------------------------
        -- erp_cust_az12
        -- ---------------------------------------------------------------------
        PRINT '>> silver.erp_cust_az12';
        TRUNCATE TABLE silver.erp_cust_az12;
        INSERT INTO silver.erp_cust_az12 (
            cid,
            bdate,
            gen
        )
        SELECT
            -- Some IDs have a 'NAS' prefix; without it they match
            -- crm_cust_info.cst_key
            CASE
                WHEN cid LIKE 'NAS%' THEN SUBSTRING(cid, 4, LEN(cid))
                ELSE cid
            END AS cid,
            CASE
                WHEN bdate > GETDATE() THEN NULL -- Birthdates can't be in the future
                ELSE bdate
            END AS bdate,
            CASE -- The source mixes codes and full words
                WHEN UPPER(TRIM(gen)) IN ('M', 'MALE') THEN 'Male'
                WHEN UPPER(TRIM(gen)) IN ('F', 'FEMALE') THEN 'Female'
                ELSE 'n/a'
            END AS gen
        FROM bronze.erp_cust_az12;

        -- ---------------------------------------------------------------------
        -- erp_loc_a101
        -- ---------------------------------------------------------------------
        PRINT '>> silver.erp_loc_a101';
        TRUNCATE TABLE silver.erp_loc_a101;
        INSERT INTO silver.erp_loc_a101 (
            cid,
            cntry
        )
        SELECT
            REPLACE(cid, '-', '') AS cid, -- 'AW-00011000' -> 'AW00011000', to match the CRM
            CASE -- The source mixes country codes and full names
                WHEN UPPER(TRIM(cntry)) IN ('US', 'USA', 'UNITED STATES') THEN 'United States'
                WHEN UPPER(TRIM(cntry)) IN ('DE', 'GERMANY') THEN 'Germany'
                WHEN cntry IS NULL OR TRIM(cntry) = '' THEN 'n/a'
                ELSE TRIM(cntry)
            END AS cntry
        FROM bronze.erp_loc_a101;

        -- ---------------------------------------------------------------------
        -- erp_px_cat_g1v2
        -- ---------------------------------------------------------------------
        -- The source is already clean, so it is copied as it is
        PRINT '>> silver.erp_px_cat_g1v2';
        TRUNCATE TABLE silver.erp_px_cat_g1v2;
        INSERT INTO silver.erp_px_cat_g1v2 (
            id,
            cat,
            subcat,
            maintenance
        )
        SELECT
            id,
            cat,
            subcat,
            maintenance
        FROM bronze.erp_px_cat_g1v2;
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
