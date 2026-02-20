"""
benchmark.py
Connects to MySQL, runs all slow queries then all optimized queries,
measures execution time, and prints a before/after comparison table.

Usage:
    pip install mysql-connector-python tabulate
    python scripts/benchmark.py --user root --password yourpassword
"""

import argparse
import time
import mysql.connector
from tabulate import tabulate

# ── Queries ───────────────────────────────────────────────────────────────────

SLOW_QUERIES = {
    "Q1 – Revenue by category (date range)": """
        SELECT p.category, SUM(oi.line_total) AS total_revenue,
               COUNT(DISTINCT o.order_id) AS num_orders
        FROM orders o
        JOIN order_items oi ON oi.order_id  = o.order_id
        JOIN products    p  ON p.product_id = oi.product_id
        WHERE o.order_date BETWEEN '2023-01-01' AND '2023-12-31'
          AND o.status = 'delivered'
        GROUP BY p.category
        ORDER BY total_revenue DESC
    """,

    "Q2 – Top 10 customers by lifetime spend": """
        SELECT c.customer_id, c.name, c.city,
               COUNT(o.order_id) AS total_orders,
               SUM(o.total_amount) AS lifetime_spend
        FROM customers c
        JOIN orders o ON o.customer_id = c.customer_id
        WHERE o.status != 'cancelled'
        GROUP BY c.customer_id, c.name, c.city
        ORDER BY lifetime_spend DESC
        LIMIT 10
    """,

    "Q3 – Monthly sales trend (YEAR/MONTH functions)": """
        SELECT YEAR(order_date) AS yr, MONTH(order_date) AS mo,
               COUNT(*) AS num_orders, SUM(total_amount) AS revenue
        FROM orders
        GROUP BY YEAR(order_date), MONTH(order_date)
        ORDER BY yr, mo
    """,

    "Q4 – Products never ordered (NOT IN subquery)": """
        SELECT product_id, name, category, price
        FROM products
        WHERE product_id NOT IN (
            SELECT DISTINCT product_id FROM order_items
        )
    """,

    "Q5 – High-value orders for Mumbai": """
        SELECT o.order_id, c.name, c.city, o.order_date,
               o.total_amount, o.status
        FROM orders o
        JOIN customers c ON c.customer_id = o.customer_id
        WHERE c.city = 'Mumbai'
          AND o.total_amount > 10000
        ORDER BY o.total_amount DESC
    """,
}

OPTIMIZED_QUERIES = {
    "Q1 – Revenue by category (date range)": """
        SELECT p.category, SUM(oi.line_total) AS total_revenue,
               COUNT(DISTINCT o.order_id) AS num_orders
        FROM orders o
        JOIN order_items oi ON oi.order_id  = o.order_id
        JOIN products    p  ON p.product_id = oi.product_id
        WHERE o.order_date BETWEEN '2023-01-01' AND '2023-12-31'
          AND o.status = 'delivered'
        GROUP BY p.category
        ORDER BY total_revenue DESC
    """,

    "Q2 – Top 10 customers by lifetime spend": """
        SELECT c.customer_id, c.name, c.city,
               COUNT(o.order_id) AS total_orders,
               SUM(o.total_amount) AS lifetime_spend
        FROM customers c
        JOIN orders o ON o.customer_id = c.customer_id
        WHERE o.status != 'cancelled'
        GROUP BY c.customer_id, c.name, c.city
        ORDER BY lifetime_spend DESC
        LIMIT 10
    """,

    "Q3 – Monthly sales trend (DATE_FORMAT + range)": """
        SELECT DATE_FORMAT(order_date, '%Y-%m') AS month,
               COUNT(*) AS num_orders, SUM(total_amount) AS revenue
        FROM orders
        WHERE order_date BETWEEN '2021-01-01' AND '2024-12-31'
        GROUP BY DATE_FORMAT(order_date, '%Y-%m')
        ORDER BY month
    """,

    "Q4 – Products never ordered (LEFT JOIN anti-join)": """
        SELECT p.product_id, p.name, p.category, p.price
        FROM products p
        LEFT JOIN order_items oi ON oi.product_id = p.product_id
        WHERE oi.product_id IS NULL
    """,

    "Q5 – High-value orders for Mumbai": """
        SELECT o.order_id, c.name, c.city, o.order_date,
               o.total_amount, o.status
        FROM customers c
        JOIN orders o ON o.customer_id = c.customer_id
        WHERE c.city = 'Mumbai'
          AND o.total_amount > 10000
        ORDER BY o.total_amount DESC
    """,
}

# ── Helpers ───────────────────────────────────────────────────────────────────

def run_query(cursor, sql, runs=3):
    """Run a query `runs` times and return the median execution time in ms."""
    times = []
    for _ in range(runs):
        start = time.perf_counter()
        cursor.execute(sql)
        cursor.fetchall()
        times.append((time.perf_counter() - start) * 1000)
    times.sort()
    return times[len(times) // 2]   # median


def drop_indexes(cursor):
    stmts = [
        "DROP INDEX IF EXISTS idx_orders_status_date       ON orders",
        "DROP INDEX IF EXISTS idx_orderitems_orderid       ON order_items",
        "DROP INDEX IF EXISTS idx_orderitems_productid     ON order_items",
        "DROP INDEX IF EXISTS idx_orders_customerid        ON orders",
        "DROP INDEX IF EXISTS idx_orders_orderdate         ON orders",
        "DROP INDEX IF EXISTS idx_customers_city           ON customers",
        "DROP INDEX IF EXISTS idx_orders_customerid_amount ON orders",
    ]
    for s in stmts:
        try:
            cursor.execute(s)
        except Exception:
            pass


def add_indexes(cursor):
    stmts = [
        "CREATE INDEX idx_orders_status_date        ON orders (status, order_date)",
        "CREATE INDEX idx_orderitems_orderid        ON order_items (order_id)",
        "CREATE INDEX idx_orderitems_productid      ON order_items (product_id)",
        "CREATE INDEX idx_orders_customerid         ON orders (customer_id)",
        "CREATE INDEX idx_orders_orderdate          ON orders (order_date)",
        "CREATE INDEX idx_customers_city            ON customers (city)",
        "CREATE INDEX idx_orders_customerid_amount  ON orders (customer_id, total_amount)",
    ]
    for s in stmts:
        try:
            cursor.execute(s)
        except Exception as e:
            print(f"  (skipped: {e})")

# ── Main ──────────────────────────────────────────────────────────────────────

def main():
    parser = argparse.ArgumentParser(description="MySQL query benchmark")
    parser.add_argument("--host",     default="127.0.0.1")
    parser.add_argument("--port",     default=3306, type=int)
    parser.add_argument("--user",     default="root")
    parser.add_argument("--password", default="")
    parser.add_argument("--database", default="ecommerce_perf")
    args = parser.parse_args()

    conn = mysql.connector.connect(
        host=args.host, port=args.port,
        user=args.user, password=args.password,
        database=args.database
    )
    cur = conn.cursor()

    print("\n" + "="*60)
    print("  MySQL Query Performance Benchmark")
    print("="*60)

    # ── Phase 1: Slow (no indexes) ────────────────────────────────
    print("\n[1/4] Dropping existing indexes...")
    drop_indexes(cur)
    conn.commit()

    print("[2/4] Running SLOW queries (no indexes)...")
    slow_times = {}
    for name, sql in SLOW_QUERIES.items():
        t = run_query(cur, sql)
        slow_times[name] = t
        print(f"  {name}: {t:.1f} ms")

    # ── Phase 2: Optimized (with indexes) ────────────────────────
    print("\n[3/4] Adding indexes...")
    add_indexes(cur)
    conn.commit()

    print("[4/4] Running OPTIMIZED queries (with indexes)...")
    fast_times = {}
    for name, sql in OPTIMIZED_QUERIES.items():
        t = run_query(cur, sql)
        fast_times[name] = t
        print(f"  {name}: {t:.1f} ms")

    # ── Results table ─────────────────────────────────────────────
    print("\n" + "="*60)
    print("  RESULTS")
    print("="*60)

    rows = []
    slow_keys = list(SLOW_QUERIES.keys())
    fast_keys = list(OPTIMIZED_QUERIES.keys())

    for sk, fk in zip(slow_keys, fast_keys):
        s = slow_times[sk]
        f = fast_times[fk]
        speedup = s / f if f > 0 else float('inf')
        label = sk.split("–")[0].strip()
        rows.append([label, f"{s:.1f} ms", f"{f:.1f} ms", f"{speedup:.1f}x"])

    print(tabulate(
        rows,
        headers=["Query", "Before (no index)", "After (indexed)", "Speedup"],
        tablefmt="rounded_outline"
    ))
    print()

    cur.close()
    conn.close()


if __name__ == "__main__":
    main()
