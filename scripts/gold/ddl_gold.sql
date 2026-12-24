/*
===============================================================================
Create Gold Views
===============================================================================
Purpose:
    Creates the business-ready views used for reporting. They read from the
    silver tables, so there is no gold load step.

Usage:
    SELECT * FROM gold.dim_customers;
    SELECT * FROM gold.dim_products;
    SELECT * FROM gold.fact_sales;

Progress:
    [x] dim_customers
    [x] dim_products
    [x] fact_sales

Run order: 6 of 6
===============================================================================
*/

USE DataWarehouse;
GO

-- =============================================================================
-- gold.dim_customers: one row per customer, combining CRM and ERP details
-- =============================================================================
CREATE OR ALTER VIEW gold.dim_customers AS
SELECT
    ROW_NUMBER() OVER (ORDER BY ci.cst_id) AS customer_key, -- Surrogate key
    ci.cst_id                              AS customer_id,
    ci.cst_key                             AS customer_number,
    ci.cst_firstname                       AS firstname,
    ci.cst_lastname                        AS lastname,
    la.cntry                               AS country,
    ci.cst_marital_status                  AS marital_status,
    CASE
        WHEN ci.cst_gndr != 'n/a' THEN ci.cst_gndr -- The CRM is the master for gender
        ELSE COALESCE(ca.gen, 'n/a')               -- Otherwise use the ERP
    END                                    AS gender,
    ca.bdate                               AS birthdate,
    ci.cst_create_date                     AS create_date
FROM silver.crm_cust_info AS ci
LEFT JOIN silver.erp_cust_az12 AS ca
    ON ci.cst_key = ca.cid
LEFT JOIN silver.erp_loc_a101 AS la
    ON ci.cst_key = la.cid;
GO

-- =============================================================================
-- gold.dim_products: one row per current product, with its category
-- =============================================================================
CREATE OR ALTER VIEW gold.dim_products AS
SELECT
    ROW_NUMBER() OVER (ORDER BY pi.prd_start_dt, pi.prd_key) AS product_key, -- Surrogate key
    pi.prd_id                                                AS product_id,
    pi.prd_key                                               AS product_number,
    pi.prd_nm                                                AS product_name,
    pi.cat_id                                                AS category_id,
    pc.cat                                                   AS category,
    pc.subcat                                                AS subcategory,
    pc.maintenance,
    pi.prd_cost                                              AS cost,
    pi.prd_line                                              AS product_line,
    pi.prd_start_dt                                          AS start_date
FROM silver.crm_prd_info AS pi
LEFT JOIN silver.erp_px_cat_g1v2 AS pc
    ON pi.cat_id = pc.id
WHERE pi.prd_end_dt IS NULL; -- Current products only
GO

-- =============================================================================
-- gold.fact_sales: one row per product in each order, linked to both dimensions
-- =============================================================================
CREATE OR ALTER VIEW gold.fact_sales AS
SELECT
    sd.sls_ord_num  AS order_number,
    pr.product_key,
    cu.customer_key,
    sd.sls_order_dt AS order_date,
    sd.sls_ship_dt  AS shipping_date,
    sd.sls_due_dt   AS due_date,
    sd.sls_sales    AS sales_amount,
    sd.sls_quantity AS quantity,
    sd.sls_price    AS price
FROM silver.crm_sales_details AS sd
LEFT JOIN gold.dim_products AS pr
    ON sd.sls_prd_key = pr.product_number
LEFT JOIN gold.dim_customers AS cu
    ON sd.sls_cust_id = cu.customer_id;
GO
