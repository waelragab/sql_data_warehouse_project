# Data Catalog: Gold Layer

The gold layer holds the business-ready data for reporting. It is a star schema
with one fact view and two dimension views, drawn in
[data_model.drawio](data_model.drawio).

| View | Type | One row per | Rows |
|---|---|---|---|
| [`gold.dim_customers`](#golddim_customers) | Dimension | Customer | 18,484 |
| [`gold.dim_products`](#golddim_products) | Dimension | Current product | 295 |
| [`gold.fact_sales`](#goldfact_sales) | Fact | Product in an order | 60,398 |

`n/a` means the source systems have no value.

## gold.dim_customers

Customer details from the CRM, combined with birthdate and country from the ERP.

| Column | Type | Description | Example |
|---|---|---|---|
| `customer_key` | BIGINT | Primary key. Generated in the view and used to join to `fact_sales` | `1` |
| `customer_id` | INT | Customer number used in CRM sales | `11000` |
| `customer_number` | NVARCHAR(50) | Customer code shared by the CRM and ERP | `AW00011000` |
| `firstname` | NVARCHAR(50) | First name | `Jon` |
| `lastname` | NVARCHAR(50) | Last name | `Yang` |
| `country` | NVARCHAR(50) | Country of residence: `Australia`, `Canada`, `France`, `Germany`, `United Kingdom`, `United States` or `n/a` | `Australia` |
| `marital_status` | NVARCHAR(50) | `Married` or `Single` | `Married` |
| `gender` | NVARCHAR(50) | `Male`, `Female` or `n/a`. Comes from the CRM, or from the ERP if the CRM has none | `Male` |
| `birthdate` | DATE | Date of birth. `NULL` for 17 customers | `1971-10-06` |
| `create_date` | DATE | Date the customer record was created in the CRM | `2025-10-06` |

## gold.dim_products

Product details from the CRM, combined with categories from the ERP. Only the
current version of each product is included.

| Column | Type | Description | Example |
|---|---|---|---|
| `product_key` | BIGINT | Primary key. Generated in the view and used to join to `fact_sales` | `20` |
| `product_id` | INT | CRM ID of this version of the product | `310` |
| `product_number` | NVARCHAR(50) | Product code used in CRM sales | `BK-R93R-62` |
| `product_name` | NVARCHAR(50) | Product name, often with its color and size | `Road-150 Red- 62` |
| `category_id` | NVARCHAR(50) | Code for the category and subcategory | `BI_RB` |
| `category` | NVARCHAR(50) | `Accessories`, `Bikes`, `Clothing` or `Components` | `Bikes` |
| `subcategory` | NVARCHAR(50) | Product group within the category (37 in total) | `Road Bikes` |
| `maintenance` | NVARCHAR(50) | Whether the product needs maintenance: `Yes` or `No` | `Yes` |
| `cost` | INT | Current cost of one unit. `0` for 2 products whose cost is missing | `2171` |
| `product_line` | NVARCHAR(50) | `Mountain`, `Road`, `Touring`, `Other Sales` or `n/a` | `Road` |
| `start_date` | DATE | Date this version of the product became active | `2011-07-01` |

## gold.fact_sales

Sales from the CRM. An order with several products has one row for each.

| Column | Type | Description | Example |
|---|---|---|---|
| `order_number` | NVARCHAR(50) | Sales order number. Repeats when an order has several products | `SO43697` |
| `product_key` | BIGINT | Foreign key to `dim_products` | `20` |
| `customer_key` | BIGINT | Foreign key to `dim_customers` | `10769` |
| `order_date` | DATE | Date the order was placed. `NULL` for 19 rows | `2010-12-29` |
| `shipping_date` | DATE | Date the order was shipped | `2011-01-05` |
| `due_date` | DATE | Date the order was due | `2011-01-10` |
| `sales_amount` | INT | Total for the row: `quantity` × `price` | `3578` |
| `quantity` | INT | Number of units sold | `1` |
| `price` | INT | Price of one unit | `3578` |

## Good to know

- **Keys can change.** `customer_key` and `product_key` are recalculated each time
  a view runs. Use them for joins, but save `customer_id` or `product_number` if
  you store results elsewhere.
- **Costs are current.** Older sales link to the current version of the product, so
  a profit calculation uses today's cost, not the cost at the time of the sale.
- **Orders repeat.** Count orders with `COUNT(DISTINCT order_number)`.
- **No currency is given.** The source files don't say which currency the amounts
  are in.
- **Row counts** are for the course's CSV files.
