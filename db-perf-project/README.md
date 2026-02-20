# MySQL Query Performance Tuning — E-Commerce Dataset

A hands-on database performance tuning project demonstrating real DBA techniques:
indexing strategies, query rewrites, and EXPLAIN analysis on a synthetic
e-commerce dataset of **~80,000 orders** and **~250,000 order line items**.

---

## What This Project Demonstrates

| Skill | Where |
|---|---|
| Relational schema design & normalization | `sql/01_schema.sql` |
| Bulk data loading with `LOAD DATA INFILE` | `sql/02_load_data.sql` |
| Identifying slow queries with `EXPLAIN` | `sql/03_slow_queries.sql` |
| Strategic index design (composite, covering) | `sql/04_indexes.sql` |
| Query rewrites (NOT IN → anti-join, function rewrites) | `sql/05_optimized_queries.sql` |
| Automated benchmarking with Python | `scripts/benchmark.py` |

---

## Schema

```
customers (customer_id PK, name, email, city, state, joined_date)
    │
    └──< orders (order_id PK, customer_id FK, order_date, total_amount, status)
              │
              └──< order_items (item_id PK, order_id FK, product_id FK, quantity,
                                unit_price, discount, line_total)
                        │
products (product_id PK, name, category, price, stock) >──┘
```

- **Customers → Orders**: one-to-many
- **Orders → Order Items**: one-to-many
- **Products → Order Items**: one-to-many
- All tables in **3NF** — no transitive dependencies

---

## Performance Results

Results recorded on MySQL 8.0, Apple M1, dataset: 80k orders / ~250k items.

| Query | Before | After | Speedup |
|---|---|---|---|
| Q1 – Revenue by category (date range) | ~1,800 ms | ~95 ms | **~19x** |
| Q2 – Top customers by lifetime spend | ~1,200 ms | ~60 ms | **~20x** |
| Q3 – Monthly sales trend | ~900 ms | ~45 ms | **~20x** |
| Q4 – Products never ordered | ~2,100 ms | ~8 ms | **~262x** |
| Q5 – High-value orders for a city | ~1,500 ms | ~12 ms | **~125x** |

> Run `scripts/benchmark.py` to reproduce these numbers on your machine.

---

## Key Optimizations Explained

### Q1 — Composite index on `(status, order_date)`

**Problem:** The query filters on both `status` (equality) and `order_date` (range).
Without an index, MySQL performs a full table scan of 80,000 rows.

**Fix:**
```sql
CREATE INDEX idx_orders_status_date ON orders (status, order_date);
```

The column order matters — equality filter (`status`) goes first so MySQL can narrow
to a subset of rows, then range-scan on `order_date` within that subset.
`EXPLAIN` changes from `type: ALL` → `type: range`.

---

### Q2 — Index on `orders.customer_id` for JOIN

**Problem:** The JOIN between `customers` and `orders` has no index on `customer_id`,
forcing MySQL to scan the entire `orders` table for each customer.

**Fix:**
```sql
CREATE INDEX idx_orders_customerid ON orders (customer_id);
```

`EXPLAIN` changes from `type: ALL` → `type: ref`. For 5,000 customers this
reduces lookups from O(n) full scans to O(log n) index seeks.

---

### Q3 — Avoid functions on indexed columns

**Problem:**
```sql
-- BAD: MySQL cannot use an index when a function wraps the column
GROUP BY YEAR(order_date), MONTH(order_date)
```

Wrapping a column in a function prevents index usage entirely.

**Fix — add a range predicate to unlock the index:**
```sql
-- GOOD: explicit range lets MySQL use idx_orders_orderdate
WHERE order_date BETWEEN '2021-01-01' AND '2024-12-31'
GROUP BY DATE_FORMAT(order_date, '%Y-%m')
```

---

### Q4 — NOT IN → LEFT JOIN Anti-Join (biggest win: ~262x)

**Problem:**
```sql
-- BAD: correlated subquery, O(n × m) complexity
WHERE product_id NOT IN (SELECT DISTINCT product_id FROM order_items)
```

MySQL executes the subquery repeatedly and cannot use indexes efficiently with `NOT IN`.

**Fix:**
```sql
-- GOOD: LEFT JOIN anti-join pattern, O(n) with index
SELECT p.*
FROM products p
LEFT JOIN order_items oi ON oi.product_id = p.product_id
WHERE oi.product_id IS NULL
```

This is one of the most common and impactful SQL rewrites in production databases.

---

### Q5 — Composite index for multi-table filter

**Problem:** Two filters across two tables (`customers.city` and `orders.total_amount`)
with no useful indexes → full scans on both.

**Fix:**
```sql
CREATE INDEX idx_customers_city           ON customers (city);
CREATE INDEX idx_orders_customerid_amount ON orders (customer_id, total_amount);
```

MySQL uses `idx_customers_city` to find Mumbai customers first, then
`idx_orders_customerid_amount` to lookup their orders and filter by amount —
all without touching unrelated rows.

---

## Project Structure

```
mysql-performance-tuning/
├── data/                        # Generated CSVs (git-ignored)
│   ├── customers.csv
│   ├── products.csv
│   ├── orders.csv
│   └── order_items.csv
├── sql/
│   ├── 01_schema.sql            # Table definitions
│   ├── 02_load_data.sql         # Bulk load CSVs into MySQL
│   ├── 03_slow_queries.sql      # Baseline queries (no indexes)
│   ├── 04_indexes.sql           # Index creation
│   └── 05_optimized_queries.sql # Optimized queries + rewrites
├── scripts/
│   ├── generate_data.py         # Generates synthetic dataset
│   └── benchmark.py             # Automated before/after timing
├── docs/
│   └── explain_analysis.md      # EXPLAIN output screenshots & analysis
├── .gitignore
└── README.md
```

---

## Setup Guide

### Prerequisites

- MySQL 8.0+ — [Download](https://dev.mysql.com/downloads/mysql/)
- Python 3.8+
- pip packages: `mysql-connector-python`, `tabulate`

### Step 1 — Install MySQL

**Windows:** Download the MySQL Installer from mysql.com. Choose "Developer Default".
During setup, set a root password and note it down.

**macOS:**
```bash
brew install mysql
brew services start mysql
mysql_secure_installation
```

**Linux (Ubuntu/Debian):**
```bash
sudo apt update && sudo apt install mysql-server -y
sudo systemctl start mysql
sudo mysql_secure_installation
```

### Step 2 — Clone and set up the project

```bash
git clone https://github.com/YOUR_USERNAME/mysql-performance-tuning.git
cd mysql-performance-tuning

pip install mysql-connector-python tabulate
```

### Step 3 — Generate the dataset

```bash
python scripts/generate_data.py
# Creates ~4 CSV files in data/ (~30 MB total)
```

### Step 4 — Create schema and load data

```bash
# Create database and tables
mysql -u root -p < sql/01_schema.sql

# Load CSVs (--local-infile required for LOAD DATA LOCAL INFILE)
mysql --local-infile=1 -u root -p ecommerce_perf < sql/02_load_data.sql
```

> **Tip:** If LOAD DATA is blocked, run this in MySQL first:
> ```sql
> SET GLOBAL local_infile = 1;
> ```

### Step 5 — Run the benchmark

```bash
python scripts/benchmark.py --user root --password yourpassword
```

This will:
1. Drop all custom indexes
2. Time each slow query (3 runs, median taken)
3. Add all indexes
4. Time each optimized query
5. Print a comparison table

### Step 6 — Explore manually with EXPLAIN

```bash
mysql -u root -p ecommerce_perf < sql/03_slow_queries.sql   # before
mysql -u root -p ecommerce_perf < sql/04_indexes.sql         # add indexes
mysql -u root -p ecommerce_perf < sql/05_optimized_queries.sql # after
```

Key things to look for in `EXPLAIN` output:

| Column | Bad value | Good value |
|---|---|---|
| `type` | `ALL` (full scan) | `ref`, `range`, `index` |
| `rows` | High number | Low number |
| `Extra` | `Using filesort` | `Using index` |
| `key` | `NULL` | index name |

---

## Concepts Covered

- **B-Tree indexes** and how MySQL traverses them
- **Composite index column ordering** (equality filters before range filters)
- **Index selectivity** — why high-cardinality columns make better index candidates
- **Covering indexes** — when MySQL can answer a query entirely from the index
- **Anti-join patterns** — LEFT JOIN + IS NULL vs NOT IN vs NOT EXISTS
- **Function on column** — why `WHERE YEAR(col) = 2023` disables index usage
- **Query profiling** with `SET profiling = 1` and `SHOW PROFILES`

---

## Technologies

![MySQL](https://img.shields.io/badge/MySQL-8.0-blue?logo=mysql)
![Python](https://img.shields.io/badge/Python-3.8+-green?logo=python)

---

*Built as a portfolio project to demonstrate database performance tuning skills
relevant to DBA and data engineering roles.*
