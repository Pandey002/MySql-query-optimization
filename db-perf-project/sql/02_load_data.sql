-- =============================================================================
-- 02_load_data.sql
-- Loads CSV files into MySQL using LOAD DATA LOCAL INFILE.
-- Run from the project ROOT directory:
--   mysql --local-infile=1 -u root -p ecommerce_perf < sql/02_load_data.sql
-- =============================================================================

USE ecommerce_perf;

-- Speeds up bulk insert significantly (re-enabled after load)
SET FOREIGN_KEY_CHECKS = 0;
SET UNIQUE_CHECKS      = 0;
SET SQL_LOG_BIN        = 0;

LOAD DATA LOCAL INFILE 'data/customers.csv'
INTO TABLE customers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(customer_id, name, email, city, state, joined_date);

LOAD DATA LOCAL INFILE 'data/products.csv'
INTO TABLE products
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(product_id, name, category, price, stock);

LOAD DATA LOCAL INFILE 'data/orders.csv'
INTO TABLE orders
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(order_id, customer_id, order_date, total_amount, status);

LOAD DATA LOCAL INFILE 'data/order_items.csv'
INTO TABLE order_items
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(item_id, order_id, product_id, quantity, unit_price, discount, line_total);

SET FOREIGN_KEY_CHECKS = 1;
SET UNIQUE_CHECKS      = 1;

-- Quick row count sanity check
SELECT 'customers'  AS tbl, COUNT(*) AS rows FROM customers  UNION ALL
SELECT 'products',           COUNT(*)         FROM products   UNION ALL
SELECT 'orders',             COUNT(*)         FROM orders     UNION ALL
SELECT 'order_items',        COUNT(*)         FROM order_items;
