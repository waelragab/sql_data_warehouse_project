/*
===============================================================================
Quality Checks: Silver Layer
===============================================================================
Purpose:
    Checks every table in the silver layer for missing, duplicate, invalid or
    unmatched values.

Usage:
    Run after EXEC silver.load_silver;
    Every check should return no rows, unless its comment says otherwise.
===============================================================================
*/

USE DataWarehouse;
GO

-- =============================================================================
-- silver.crm_cust_info
-- =============================================================================

-- Missing or duplicate customer IDs
SELECT cst_id, COUNT(*) AS row_count
FROM silver.crm_cust_info
GROUP BY cst_id
HAVING COUNT(*) > 1 OR cst_id IS NULL;

-- Names with extra spaces (LEN ignores trailing spaces, so compare DATALENGTH)
SELECT cst_id, cst_firstname, cst_lastname
FROM silver.crm_cust_info
WHERE DATALENGTH(cst_firstname) != DATALENGTH(TRIM(cst_firstname))
   OR DATALENGTH(cst_lastname) != DATALENGTH(TRIM(cst_lastname));

-- Unexpected marital status or gender values
SELECT DISTINCT cst_marital_status, cst_gndr
FROM silver.crm_cust_info
WHERE cst_marital_status NOT IN ('Married', 'Single', 'n/a')
   OR cst_gndr NOT IN ('Male', 'Female', 'n/a');

-- =============================================================================
-- silver.crm_prd_info
-- =============================================================================

-- Missing or duplicate product IDs
SELECT prd_id, COUNT(*) AS row_count
FROM silver.crm_prd_info
GROUP BY prd_id
HAVING COUNT(*) > 1 OR prd_id IS NULL;

-- Missing or negative costs
SELECT prd_id, prd_cost
FROM silver.crm_prd_info
WHERE prd_cost < 0 OR prd_cost IS NULL;

-- Unexpected product lines
SELECT DISTINCT prd_line
FROM silver.crm_prd_info
WHERE prd_line NOT IN ('Mountain', 'Road', 'Touring', 'Other Sales', 'n/a');

-- End date before start date
SELECT prd_id, prd_key, prd_start_dt, prd_end_dt
FROM silver.crm_prd_info
WHERE prd_end_dt < prd_start_dt;

-- Categories with no match in the ERP category table
-- Known exception: CO_PE (7 pedal products); the ERP lists Pedals as CO_PD
SELECT cat_id, COUNT(*) AS product_count
FROM silver.crm_prd_info
WHERE cat_id NOT IN (SELECT id FROM silver.erp_px_cat_g1v2)
GROUP BY cat_id;

-- =============================================================================
-- silver.crm_sales_details
-- =============================================================================

-- Duplicate order lines
SELECT sls_ord_num, sls_prd_key, COUNT(*) AS row_count
FROM silver.crm_sales_details
GROUP BY sls_ord_num, sls_prd_key
HAVING COUNT(*) > 1;

-- Order date after the shipping or due date
SELECT sls_ord_num, sls_order_dt, sls_ship_dt, sls_due_dt
FROM silver.crm_sales_details
WHERE sls_order_dt > sls_ship_dt OR sls_order_dt > sls_due_dt;

-- Missing order dates
-- Known exception: 19 rows, where the source date is invalid
SELECT sls_ord_num, sls_prd_key
FROM silver.crm_sales_details
WHERE sls_order_dt IS NULL;

-- Sales, quantity or price missing, not positive, or not matching
SELECT sls_ord_num, sls_sales, sls_quantity, sls_price
FROM silver.crm_sales_details
WHERE sls_sales IS NULL OR sls_quantity IS NULL OR sls_price IS NULL
   OR sls_sales <= 0 OR sls_quantity <= 0 OR sls_price <= 0
   OR sls_sales != sls_quantity * sls_price;

-- Sales with no matching product or customer
SELECT sls_ord_num, sls_prd_key, sls_cust_id
FROM silver.crm_sales_details
WHERE sls_prd_key NOT IN (SELECT prd_key FROM silver.crm_prd_info)
   OR sls_cust_id NOT IN (SELECT cst_id FROM silver.crm_cust_info);

-- =============================================================================
-- silver.erp_cust_az12
-- =============================================================================

-- Missing or duplicate customer IDs
SELECT cid, COUNT(*) AS row_count
FROM silver.erp_cust_az12
GROUP BY cid
HAVING COUNT(*) > 1 OR cid IS NULL;

-- Customer IDs with no match in the CRM
SELECT cid
FROM silver.erp_cust_az12
WHERE cid NOT IN (SELECT cst_key FROM silver.crm_cust_info);

-- Birthdates in the future
SELECT cid, bdate
FROM silver.erp_cust_az12
WHERE bdate > GETDATE();

-- Unexpected gender values
SELECT DISTINCT gen
FROM silver.erp_cust_az12
WHERE gen NOT IN ('Male', 'Female', 'n/a');

-- =============================================================================
-- silver.erp_loc_a101
-- =============================================================================

-- Missing or duplicate customer IDs
SELECT cid, COUNT(*) AS row_count
FROM silver.erp_loc_a101
GROUP BY cid
HAVING COUNT(*) > 1 OR cid IS NULL;

-- Customer IDs with no match in the CRM
SELECT cid
FROM silver.erp_loc_a101
WHERE cid NOT IN (SELECT cst_key FROM silver.crm_cust_info);

-- Unexpected countries (update this list if the business adds new ones)
SELECT DISTINCT cntry
FROM silver.erp_loc_a101
WHERE cntry IS NULL
   OR cntry NOT IN ('Australia', 'Canada', 'France', 'Germany',
                    'United Kingdom', 'United States', 'n/a');

-- =============================================================================
-- silver.erp_px_cat_g1v2
-- =============================================================================

-- Missing or duplicate category IDs
SELECT id, COUNT(*) AS row_count
FROM silver.erp_px_cat_g1v2
GROUP BY id
HAVING COUNT(*) > 1 OR id IS NULL;

-- Missing values or extra spaces
SELECT id, cat, subcat, maintenance
FROM silver.erp_px_cat_g1v2
WHERE cat IS NULL OR subcat IS NULL OR maintenance IS NULL
   OR DATALENGTH(cat) != DATALENGTH(TRIM(cat))
   OR DATALENGTH(subcat) != DATALENGTH(TRIM(subcat));

-- Unexpected maintenance values
SELECT DISTINCT maintenance
FROM silver.erp_px_cat_g1v2
WHERE maintenance NOT IN ('Yes', 'No');
