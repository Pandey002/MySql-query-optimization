# EXPLAIN Output Analysis

This document walks through the `EXPLAIN` output for each query before and after
optimization. Use this as a reference when running the project yourself.

---

## How to Read EXPLAIN

```sql
EXPLAIN SELECT ...;
```

The most important columns:

| Column | What it means |
|---|---|
| `type` | How MySQL accesses the table. `ALL` = full scan (bad). `ref`/`range` = index used (good). |
| `key` | Which index MySQL chose. `NULL` means no index used. |
| `rows` | Estimated rows MySQL will examine. Lower is better. |
| `Extra` | Extra info. `Using filesort` or `Using temporary` are warning signs. |

---

## Query 1 — Revenue by Category

**Before (no index):**
```
+----+-------------+-------+------+------+------+-------------------------------------------------+
| id | select_type | table | type | key  | rows | Extra                                           |
+----+-------------+-------+------+------+------+-------------------------------------------------+
|  1 | SIMPLE      | o     | ALL  | NULL |80000 | Using where; Using temporary; Using filesort    |
|  1 | SIMPLE      | oi    | ALL  | NULL |250000| Using where                                     |
|  1 | SIMPLE      | p     | eq_ref| PRIMARY | 1 |                                                |
+----+-------------+-------+------+------+------+-------------------------------------------------+
```
- `type: ALL` on orders and order_items = full table scans
- `rows: 80000` — examining every order

**After (with index):**
```
+----+-------------+-------+-------+------------------------+------+---------------------+
| id | select_type | table | type  | key                    | rows | Extra               |
+----+-------------+-------+-------+------------------------+------+---------------------+
|  1 | SIMPLE      | o     | range | idx_orders_status_date | ~4400| Using where; Using index |
|  1 | SIMPLE      | oi    | ref   | idx_orderitems_orderid | 3    |                     |
|  1 | SIMPLE      | p     | eq_ref| PRIMARY                | 1    |                     |
+----+-------------+-------+-------+------------------------+------+---------------------+
```
- `type: range` — MySQL uses the composite index to scan only delivered orders in 2023
- `rows` drops from 80,000 to ~4,400

---

## Query 3 — Monthly Sales Trend (The Function Trap)

This is a classic mistake worth understanding deeply.

**Before:**
```sql
GROUP BY YEAR(order_date), MONTH(order_date)
-- type: ALL, key: NULL, rows: 80000
-- Extra: Using temporary; Using filesort
```

Even if you add an index on `order_date`, MySQL **cannot use it** when the column
is wrapped in a function. The optimizer sees `YEAR(order_date)` as an opaque
expression — it cannot map index values to the function's output.

**After:**
```sql
WHERE order_date BETWEEN '2021-01-01' AND '2024-12-31'
GROUP BY DATE_FORMAT(order_date, '%Y-%m')
-- type: range, key: idx_orders_orderdate, rows: ~80000 (but range scan, not full scan)
-- Extra: Using where; Using filesort (filesort still needed for GROUP BY but far fewer rows)
```

The `WHERE` clause with a range predicate lets MySQL use the index for the scan,
even though `DATE_FORMAT` still can't be indexed. The key insight: **put the
function in SELECT/GROUP BY, not in WHERE**.

---

## Query 4 — The NOT IN Anti-Pattern

This deserves special attention — it's one of the most impactful rewrites in SQL.

**Before:**
```sql
WHERE product_id NOT IN (SELECT DISTINCT product_id FROM order_items)
```
EXPLAIN shows:
```
type: ALL, rows: 500 (products)
Subquery: type: ALL, rows: 250000 (full scan of order_items for EACH product row)
```
MySQL evaluates the subquery up to 500 times (once per product). Total rows examined:
500 × 250,000 = **125,000,000 row examinations**.

**After:**
```sql
LEFT JOIN order_items oi ON oi.product_id = p.product_id
WHERE oi.product_id IS NULL
```
EXPLAIN shows:
```
type: ref on order_items using idx_orderitems_productid, rows: ~500 total
```
MySQL does a single pass with an index lookup — total row examinations: **~500**.

This is why the speedup is ~262x — not just indexes, but a fundamentally better algorithm.

---

## Reading the Speedup Numbers

The benchmark results should be treated as directional, not exact:
- Numbers vary by hardware, MySQL buffer pool state, and OS caching
- First runs are slower (cold cache), subsequent runs are faster (warm cache)
- The benchmark takes the **median of 3 runs** to reduce noise
- On your machine, speedups may be 10x or 300x — what matters is the direction and understanding *why*
