-- =============================================================================
-- 03_slow_queries.sql
-- Run BEFORE adding indexes (sql/04_indexes.sql).
-- Each query is preceded by EXPLAIN so you can see the full-table scans.
-- Record the execution times — they will be compared in 05_optimized_queries.sql
-- =============================================================================

USE ecommerce_perf;

-- Enable query profiling
SET profiling = 1;

-- =============================================================================
-- QUERY 1: Revenue by category for a date range
-- Problem : Full scan on orders + order_items, no index on order_date or
--           product_id in order_items.
-- =============================================================================

EXPLAIN
SELECT
    p.category,
    SUM(oi.line_total)  AS total_revenue,
    COUNT(DISTINCT o.order_id) AS num_orders
FROM orders o
JOIN order_items oi ON oi.order_id  = o.order_id
JOIN products    p  ON p.product_id = oi.product_id
WHERE o.order_date BETWEEN '2023-01-01' AND '2023-12-31'
  AND o.status = 'delivered'
GROUP BY p.category
ORDER BY total_revenue DESC;

-- Run without EXPLAIN to measure time:
SELECT
    p.category,
    SUM(oi.line_total)  AS total_revenue,
    COUNT(DISTINCT o.order_id) AS num_orders
FROM orders o
JOIN order_items oi ON oi.order_id  = o.order_id
JOIN products    p  ON p.product_id = oi.product_id
WHERE o.order_date BETWEEN '2023-01-01' AND '2023-12-31'
  AND o.status = 'delivered'
GROUP BY p.category
ORDER BY total_revenue DESC;

-- =============================================================================
-- QUERY 2: Top 10 customers by lifetime spend
-- Problem : No index on orders.customer_id — every customer lookup requires
--           a full scan of the orders table.
-- =============================================================================

EXPLAIN
SELECT
    c.customer_id,
    c.name,
    c.city,
    COUNT(o.order_id)       AS total_orders,
    SUM(o.total_amount)     AS lifetime_spend,
    AVG(o.total_amount)     AS avg_order_value
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id
WHERE o.status != 'cancelled'
GROUP BY c.customer_id, c.name, c.city
ORDER BY lifetime_spend DESC
LIMIT 10;

SELECT
    c.customer_id,
    c.name,
    c.city,
    COUNT(o.order_id)       AS total_orders,
    SUM(o.total_amount)     AS lifetime_spend,
    AVG(o.total_amount)     AS avg_order_value
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id
WHERE o.status != 'cancelled'
GROUP BY c.customer_id, c.name, c.city
ORDER BY lifetime_spend DESC
LIMIT 10;

-- =============================================================================
-- QUERY 3: Monthly sales trend
-- Problem : YEAR() and MONTH() functions on order_date prevent index use
--           (function on indexed column disables index). Also full scan.
-- =============================================================================

EXPLAIN
SELECT
    YEAR(order_date)  AS yr,
    MONTH(order_date) AS mo,
    COUNT(*)          AS num_orders,
    SUM(total_amount) AS revenue
FROM orders
GROUP BY YEAR(order_date), MONTH(order_date)
ORDER BY yr, mo;

SELECT
    YEAR(order_date)  AS yr,
    MONTH(order_date) AS mo,
    COUNT(*)          AS num_orders,
    SUM(total_amount) AS revenue
FROM orders
GROUP BY YEAR(order_date), MONTH(order_date)
ORDER BY yr, mo;

-- =============================================================================
-- QUERY 4: Products never ordered (using NOT IN subquery)
-- Problem : NOT IN with a subquery causes a full scan + correlated subquery
--           anti-join — one of the most notorious MySQL performance traps.
-- =============================================================================

EXPLAIN
SELECT product_id, name, category, price
FROM products
WHERE product_id NOT IN (
    SELECT DISTINCT product_id FROM order_items
);

SELECT product_id, name, category, price
FROM products
WHERE product_id NOT IN (
    SELECT DISTINCT product_id FROM order_items
);

-- =============================================================================
-- QUERY 5: High-value orders for a specific city (multi-table, no composite index)
-- Problem : Filters on both customers.city and orders.total_amount with no
--           useful indexes — results in nested loop over full tables.
-- =============================================================================

EXPLAIN
SELECT
    o.order_id,
    c.name,
    c.city,
    o.order_date,
    o.total_amount,
    o.status
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
WHERE c.city = 'Mumbai'
  AND o.total_amount > 10000
ORDER BY o.total_amount DESC;

SELECT
    o.order_id,
    c.name,
    c.city,
    o.order_date,
    o.total_amount,
    o.status
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
WHERE c.city = 'Mumbai'
  AND o.total_amount > 10000
ORDER BY o.total_amount DESC;

-- Show profiling results
SHOW PROFILES;
