-- =============================================================================
-- 04_indexes.sql
-- Add carefully chosen indexes to fix each slow query.
-- Run this AFTER recording baseline timings from 03_slow_queries.sql.
-- =============================================================================

USE ecommerce_perf;

-- -----------------------------------------------------------------------------
-- Fixes Query 1: Revenue by category for a date range
-- Composite index on (status, order_date) — MySQL can use the leftmost prefix
-- for the equality filter on status, then range-scan on order_date.
-- Also index order_items.order_id for the JOIN, and order_items.product_id.
-- -----------------------------------------------------------------------------
CREATE INDEX idx_orders_status_date
    ON orders (status, order_date);

CREATE INDEX idx_orderitems_orderid
    ON order_items (order_id);

CREATE INDEX idx_orderitems_productid
    ON order_items (product_id);

-- -----------------------------------------------------------------------------
-- Fixes Query 2: Top customers by lifetime spend
-- Index on orders.customer_id speeds up the JOIN lookup dramatically.
-- -----------------------------------------------------------------------------
CREATE INDEX idx_orders_customerid
    ON orders (customer_id);

-- -----------------------------------------------------------------------------
-- Fixes Query 3: Monthly sales trend
-- Instead of functions (YEAR/MONTH) on the column, we add a plain index on
-- order_date so the optimized rewrite (DATE_FORMAT range) can use it.
-- -----------------------------------------------------------------------------
CREATE INDEX idx_orders_orderdate
    ON orders (order_date);

-- -----------------------------------------------------------------------------
-- Fixes Query 4: Products never ordered
-- Index on order_items.product_id makes the NOT IN / LEFT JOIN anti-join fast.
-- (idx_orderitems_productid already created above — no duplicate needed)
-- -----------------------------------------------------------------------------
-- Already created: idx_orderitems_productid

-- -----------------------------------------------------------------------------
-- Fixes Query 5: High-value orders for a city
-- Composite index on customers(city) and orders(customer_id, total_amount)
-- lets MySQL filter city first, then apply the amount filter via index range.
-- -----------------------------------------------------------------------------
CREATE INDEX idx_customers_city
    ON customers (city);

CREATE INDEX idx_orders_customerid_amount
    ON orders (customer_id, total_amount);

-- Confirm all indexes
SHOW INDEX FROM orders;
SHOW INDEX FROM order_items;
SHOW INDEX FROM customers;
