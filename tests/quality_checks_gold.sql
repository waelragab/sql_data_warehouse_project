/*
===============================================================================
Quality Checks: Gold Layer
===============================================================================
Purpose:
    Checks the gold views for duplicate, lost or unexpected values.

Usage:
    Run after scripts/gold/ddl_gold.sql.
    Every check should return no rows.
===============================================================================
*/

USE DataWarehouse;
GO

-- =============================================================================
-- gold.dim_customers
-- =============================================================================

-- Duplicate customers (a join that matches more than one row would cause these)
SELECT customer_id, COUNT(*) AS row_count
FROM gold.dim_customers
GROUP BY customer_id
HAVING COUNT(*) > 1;

-- Customers in silver that are missing from the view
SELECT cst_id
FROM silver.crm_cust_info
WHERE cst_id NOT IN (SELECT customer_id FROM gold.dim_customers);

-- Unexpected gender values
SELECT DISTINCT gender
FROM gold.dim_customers
WHERE gender IS NULL OR gender NOT IN ('Male', 'Female', 'n/a');

-- Customers with no country (unknown countries should be 'n/a', not NULL)
SELECT customer_id, customer_number
FROM gold.dim_customers
WHERE country IS NULL;

-- =============================================================================
-- gold.dim_products
-- =============================================================================

-- Duplicate products (each product should have only one current version)
SELECT product_number, COUNT(*) AS row_count
FROM gold.dim_products
GROUP BY product_number
HAVING COUNT(*) > 1;

-- Products in silver that are missing from the view
SELECT DISTINCT prd_key
FROM silver.crm_prd_info
WHERE prd_key NOT IN (SELECT product_number FROM gold.dim_products);

-- Products with no category
SELECT product_id, product_number, category_id
FROM gold.dim_products
WHERE category IS NULL OR subcategory IS NULL OR maintenance IS NULL;

-- =============================================================================
-- gold.fact_sales
-- =============================================================================

-- Sales with no matching product or customer
SELECT order_number, product_key, customer_key
FROM gold.fact_sales
WHERE product_key IS NULL OR customer_key IS NULL;

-- Duplicate order lines
SELECT order_number, product_key, COUNT(*) AS row_count
FROM gold.fact_sales
GROUP BY order_number, product_key
HAVING COUNT(*) > 1;

-- Row count or total sales different from silver
SELECT g.row_count AS gold_rows, s.row_count AS silver_rows,
       g.total_sales AS gold_sales, s.total_sales AS silver_sales
FROM (SELECT COUNT(*) AS row_count, SUM(sales_amount) AS total_sales
      FROM gold.fact_sales) AS g
CROSS JOIN (SELECT COUNT(*) AS row_count, SUM(sls_sales) AS total_sales
            FROM silver.crm_sales_details) AS s
WHERE g.row_count != s.row_count OR g.total_sales != s.total_sales;
