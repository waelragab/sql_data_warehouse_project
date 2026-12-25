# SQL Data Warehouse Project

A course project that builds a data warehouse in SQL Server. It combines sales
data from two source systems (CRM and ERP) into one model for analysis.

## Architecture

| Layer | Purpose | Status |
|---|---|---|
| **Bronze** | Raw copy of the CSV files, with no cleaning | Done |
| **Silver** | Cleaned and standardized data | Done |
| **Gold** | Business-ready views for reporting | Done |

### Data flow

How each source file moves through the layers:

![Data flow from the CRM and ERP files through bronze and silver to the gold views](docs/images/data_flow.png)

### Data integration

How the CRM and ERP tables connect:

![Links between the CRM and ERP tables](docs/images/data_integration.png)

### Data model

The gold views form a star schema. Every column is described in the
[data catalog](docs/data_catalog.md).

![Star schema with fact_sales linked to dim_customers and dim_products](docs/images/data_model.png)

The editable Draw.io files are in [docs](docs). After changing one, export it again
to `docs/images/`.

### Silver progress

- [x] `crm_cust_info`
- [x] `crm_prd_info`
- [x] `crm_sales_details`
- [x] `erp_cust_az12`
- [x] `erp_loc_a101`
- [x] `erp_px_cat_g1v2`

### Gold progress

- [x] `dim_customers`
- [x] `dim_products`
- [x] `fact_sales`

## Project structure

```
scripts/
  init_database.sql   Creates the database and schemas
  bronze/             Tables and load procedure for the raw data
  silver/             Tables and load procedure for the cleaned data
  gold/               Business-ready views
tests/                Data quality checks
docs/                 Diagrams and data catalog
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
7. Run `scripts/gold/ddl_gold.sql`
8. Run `tests/quality_checks_gold.sql`

## Data issues found

| Table | Issue | Solution |
|---|---|---|
| All | Windows line endings leave a hidden character in the last column on Linux | Set `ROWTERMINATOR = '0x0d0a'` when loading |
| `crm_cust_info` | Duplicate and missing customer IDs | Keep the newest row per customer; drop rows with no ID |
| `crm_cust_info` | Extra spaces in names; coded values | Trim names; replace codes with full words |
| `crm_prd_info` | 200 end dates fall before the start date | Rebuild each end date from the next version's start date |
| `crm_prd_info` | 2 missing costs | Set to 0 |
| `crm_prd_info` | Category `CO_PE` (7 products, all pedals) is not in the ERP category file, which lists Pedals as `CO_PD` | Change the code to `CO_PD` |
| `crm_sales_details` | Dates stored as numbers; 19 order dates are invalid | Convert to `DATE`; set invalid ones to `NULL` |
| `crm_sales_details` | 35 rows where sales, quantity and price are missing, invalid or don't match | Recalculate sales or price from the other two values |
| `erp_cust_az12` | `NAS` prefix on some customer IDs | Remove it so the IDs match the CRM |
| `erp_cust_az12` | 16 birthdates in the future | Set to `NULL` |
| `erp_cust_az12` | Gender mixes codes, full words and blanks | Standardize to `Male`, `Female` or `n/a` |
| `erp_cust_az12` | The file's last row (`AW00029483`) is not loaded: it ends on an empty value with no line break | Open |
| `crm_cust_info`, `erp_cust_az12` | The two systems disagree on gender for 57 customers | Use the CRM value in gold; use the ERP only when the CRM has none |
| `erp_loc_a101` | Customer IDs contain a `-` that the CRM doesn't use | Remove it so the IDs match |
| `erp_loc_a101` | Countries mix codes, full names and blanks | Standardize the names; set blanks to `n/a` |

## Credits

Based on the SQL Data Warehouse course project by Baraa Khatib Salkini. See
[LICENSE](LICENSE).
