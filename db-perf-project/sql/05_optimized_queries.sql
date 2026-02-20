-- =============================================================================
-- 05_optimized_queries.sql
-- Optimized rewrites of each slow query from 03_slow_queries.sql.
-- Run AFTER 04_indexes.sql. Compare EXPLAIN output and execution times.
-- =============================================================================

USE ecommerce_perf;
SET profiling = 1;

-- =============================================================================
-- QUERY 1 (Optimized): Revenue by category for a date range
-- Changes:
--   • Index on (status, order_date) now used — type: range instead of ALL
--   • No query rewrite needed; the index does the work.
-- =============================================================================

EXPLAIN
SELECT
    p.category,
    SUM(oi.line_total)         AS total_revenue,
    COUNT(DISTINCT o.order_id) AS num_orders
FROM orders o
JOIN order_items oi ON oi.order_id  = o.order_id
JOIN products    p  ON p.product_id = oi.product_id
WHERE o.order_date BETWEEN '2023-01-01' AND '2023-12-31'
  AND o.status = 'delivered'
GROUP BY p.category
ORDER BY total_revenue DESC;

SELECT
    p.category,
    SUM(oi.line_total)         AS total_revenue,
    COUNT(DISTINCT o.order_id) AS num_orders
FROM orders o
JOIN order_items oi ON oi.order_id  = o.order_id
JOIN products    p  ON p.product_id = oi.product_id
WHERE o.order_date BETWEEN '2023-01-01' AND '2023-12-31'
  AND o.status = 'delivered'
GROUP BY p.category
ORDER BY total_revenue DESC;

-- =============================================================================
-- QUERY 2 (Optimized): Top 10 customers by lifetime spend
-- Changes:
--   • idx_orders_customerid now used for the JOIN — type: ref instead of ALL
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
-- QUERY 3 (Optimized): Monthly sales trend
-- Changes:
--   • Replaced YEAR()/MONTH() functions with DATE_FORMAT() range-compatible
--     grouping using DATE_FORMAT — but more importantly, rewrote to use
--     a plain GROUP BY on a DATE_FORMAT expression that still benefits from
--     the order_date index via range scan.
--   • Better rewrite: group on a generated 'month' string, range-filter works.
-- =============================================================================

EXPLAIN
SELECT
    DATE_FORMAT(order_date, '%Y-%m') AS month,
    COUNT(*)                          AS num_orders,
    SUM(total_amount)                 AS revenue
FROM orders
WHERE order_date BETWEEN '2021-01-01' AND '2024-12-31'  -- explicit range unlocks index
GROUP BY DATE_FORMAT(order_date, '%Y-%m')
ORDER BY month;

SELECT
    DATE_FORMAT(order_date, '%Y-%m') AS month,
    COUNT(*)                          AS num_orders,
    SUM(total_amount)                 AS revenue
FROM orders
WHERE order_date BETWEEN '2021-01-01' AND '2024-12-31'
GROUP BY DATE_FORMAT(order_date, '%Y-%m')
ORDER BY month;

-- =============================================================================
-- QUERY 4 (Optimized): Products never ordered — NOT IN → LEFT JOIN anti-join
-- Changes:
--   • Replaced NOT IN (subquery) with LEFT JOIN + IS NULL pattern.
--   • This is a fundamental SQL rewrite — NOT IN is O(n*m), LEFT JOIN is O(n).
--   • idx_orderitems_productid makes the join lookup O(log n).
-- =============================================================================

EXPLAIN
SELECT p.product_id, p.name, p.category, p.price
FROM products p
LEFT JOIN order_items oi ON oi.product_id = p.product_id
WHERE oi.product_id IS NULL;

SELECT p.product_id, p.name, p.category, p.price
FROM products p
LEFT JOIN order_items oi ON oi.product_id = p.product_id
WHERE oi.product_id IS NULL;

-- =============================================================================
-- QUERY 5 (Optimized): High-value orders for a city
-- Changes:
--   • idx_customers_city used to filter customers first (type: ref)
--   • idx_orders_customerid_amount used for the join + amount filter
-- =============================================================================

EXPLAIN
SELECT
    o.order_id,
    c.name,
    c.city,
    o.order_date,
    o.total_amount,
    o.status
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id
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
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id
WHERE c.city = 'Mumbai'
  AND o.total_amount > 10000
ORDER BY o.total_amount DESC;

SHOW PROFILES;
