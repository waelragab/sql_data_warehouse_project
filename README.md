# SQL Data Warehouse Project

A course project that builds a data warehouse in SQL Server. It combines sales
data from two source systems (CRM and ERP) into one model for analysis.

## Architecture

| Layer | Purpose | Status |
|---|---|---|
| **Bronze** | Raw copy of the CSV files, with no cleaning | Done |
| **Silver** | Cleaned and standardized data | In progress (3 of 6 tables) |
| **Gold** | Business-ready views for reporting | Not started |

### Silver progress

- [x] `crm_cust_info`
- [x] `crm_prd_info`
- [x] `crm_sales_details`
- [ ] `erp_cust_az12`
- [ ] `erp_loc_a101`
- [ ] `erp_px_cat_g1v2`

## Project structure

```
scripts/
  init_database.sql   Creates the database and schemas
  bronze/             Tables and load procedure for the raw data
  silver/             Tables and load procedure for the cleaned data
  gold/               Business-ready views (not started)
tests/                Data quality checks
```

## How to run

You need SQL Server and the course's CSV files, which are not included in this
repository. The bronze load reads them from `/sql/dwh_project/01_datasets/`;
change the paths in `scripts/bronze/proc_load_bronze.sql` if yours are elsewhere.

> **Warning:** step 1 deletes the `DataWarehouse` database if it already exists.

1. Run `scripts/init_database.sql`
2. Run `scripts/bronze/ddl_bronze.sql`
3. Run `scripts/bronze/proc_load_bronze.sql`, then `EXEC bronze.load_bronze;`
4. Run `scripts/silver/ddl_silver.sql`
5. Run `scripts/silver/proc_load_silver.sql`, then `EXEC silver.load_silver;`
6. Run `tests/quality_checks_silver.sql`

## Data issues found

| Table | Issue | Solution |
|---|---|---|
| All | Windows line endings leave a hidden character in the last column on Linux | Set `ROWTERMINATOR = '0x0d0a'` when loading |
| `crm_cust_info` | Duplicate and missing customer IDs | Keep the newest row per customer; drop rows with no ID |
| `crm_cust_info` | Extra spaces in names; coded values | Trim names; replace codes with full words |
| `crm_prd_info` | 200 end dates fall before the start date | Rebuild each end date from the next version's start date |
| `crm_prd_info` | 2 missing costs | Set to 0 |
| `crm_prd_info` | Category `CO_PE` (7 products) is not in the ERP category file | Left as is |
| `crm_sales_details` | Dates stored as numbers; 19 order dates are invalid | Convert to `DATE`; set invalid ones to `NULL` |
| `crm_sales_details` | 35 rows where sales, quantity and price are missing, invalid or don't match | Recalculate sales or price from the other two values |
| `erp_cust_az12` | The file's last row (`AW00029483`) is not loaded: it ends on an empty value with no line break | Open |

## Credits

Based on the SQL Data Warehouse course project by Baraa Khatib Salkini. See
[LICENSE](LICENSE).
