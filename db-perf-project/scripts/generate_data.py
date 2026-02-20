"""
generate_data.py
Generates realistic e-commerce CSVs for the performance tuning project.
Output: data/customers.csv, data/products.csv, data/orders.csv, data/order_items.csv
"""

import csv
import random
import os
from datetime import datetime, timedelta

random.seed(42)

DATA_DIR = os.path.join(os.path.dirname(__file__), '..', 'data')
os.makedirs(DATA_DIR, exist_ok=True)

# ── Config ────────────────────────────────────────────────────────────────────
NUM_CUSTOMERS  = 5_000
NUM_PRODUCTS   = 500
NUM_ORDERS     = 80_000
MAX_ITEMS      = 6          # max line-items per order

CATEGORIES = ['Electronics', 'Clothing', 'Books', 'Home & Kitchen',
              'Sports', 'Beauty', 'Toys', 'Automotive']

CITIES = [
    ('Mumbai','Maharashtra'), ('Delhi','Delhi'), ('Bengaluru','Karnataka'),
    ('Hyderabad','Telangana'), ('Chennai','Tamil Nadu'), ('Kolkata','West Bengal'),
    ('Pune','Maharashtra'), ('Ahmedabad','Gujarat'), ('Jaipur','Rajasthan'),
    ('Lucknow','Uttar Pradesh'), ('Chandigarh','Punjab'), ('Patiala','Punjab'),
    ('Ludhiana','Punjab'), ('Amritsar','Punjab'), ('Surat','Gujarat'),
]

STATUSES = ['pending', 'processing', 'shipped', 'delivered', 'cancelled', 'returned']
STATUS_W = [5, 10, 20, 55, 7, 3]

FIRST_NAMES = ['Rahul','Priya','Amit','Sneha','Vikram','Anjali','Rohan','Pooja',
               'Arjun','Divya','Karan','Neha','Siddharth','Meera','Aditya',
               'Ritika','Manish','Swati','Gaurav','Kavya']
LAST_NAMES  = ['Sharma','Verma','Patel','Singh','Kumar','Gupta','Joshi','Mehta',
               'Nair','Reddy','Rao','Malhotra','Chopra','Bansal','Aggarwal']

START_DATE = datetime(2021, 1, 1)
END_DATE   = datetime(2024, 12, 31)
DATE_RANGE = (END_DATE - START_DATE).days

def rand_date():
    return START_DATE + timedelta(days=random.randint(0, DATE_RANGE))

def rand_name():
    return f"{random.choice(FIRST_NAMES)} {random.choice(LAST_NAMES)}"

# ── Customers ─────────────────────────────────────────────────────────────────
print("Generating customers...")
customers = []
for i in range(1, NUM_CUSTOMERS + 1):
    name = rand_name()
    city, state = random.choice(CITIES)
    email = f"{name.lower().replace(' ', '.') + str(i)}@example.com"
    joined = rand_date().date()
    customers.append((i, name, email, city, state, joined))

with open(f'{DATA_DIR}/customers.csv', 'w', newline='') as f:
    w = csv.writer(f)
    w.writerow(['customer_id','name','email','city','state','joined_date'])
    w.writerows(customers)
print(f"  → {len(customers)} customers written")

# ── Products ──────────────────────────────────────────────────────────────────
print("Generating products...")
PRODUCT_TEMPLATES = {
    'Electronics':    ('Samsung {}', 'Sony {}', 'OnePlus {}', 'Apple {}'),
    'Clothing':       ('{} T-Shirt', '{} Jeans', '{} Kurta', '{} Jacket'),
    'Books':          ('{} Guide', 'Learn {} Fast', '{} Handbook', '{} Bible'),
    'Home & Kitchen': ('{} Mixer', '{} Pressure Cooker', '{} Pan Set', '{} Blender'),
    'Sports':         ('{} Cricket Bat', '{} Shoes', '{} Yoga Mat', '{} Dumbbell'),
    'Beauty':         ('{} Face Wash', '{} Serum', '{} Sunscreen', '{} Moisturizer'),
    'Toys':           ('{} Lego Set', '{} Board Game', '{} Doll', '{} RC Car'),
    'Automotive':     ('{} Car Cover', '{} Dash Cam', '{} Floor Mat', '{} Polish'),
}
ADJECTIVES = ['Pro','Ultra','Lite','Max','Elite','Premium','Classic','Advanced']

products = []
for i in range(1, NUM_PRODUCTS + 1):
    cat = random.choice(CATEGORIES)
    template = random.choice(PRODUCT_TEMPLATES[cat])
    adj = random.choice(ADJECTIVES)
    name = template.format(adj)
    price = round(random.uniform(50, 50000), 2)
    stock = random.randint(0, 1000)
    products.append((i, name, cat, price, stock))

with open(f'{DATA_DIR}/products.csv', 'w', newline='') as f:
    w = csv.writer(f)
    w.writerow(['product_id','name','category','price','stock'])
    w.writerows(products)
print(f"  → {len(products)} products written")

# ── Orders + Order Items ──────────────────────────────────────────────────────
print("Generating orders and order items...")
orders = []
order_items = []
item_id = 1

for oid in range(1, NUM_ORDERS + 1):
    cid     = random.randint(1, NUM_CUSTOMERS)
    status  = random.choices(STATUSES, weights=STATUS_W, k=1)[0]
    odate   = rand_date().date()
    total   = 0.0

    n_items = random.randint(1, MAX_ITEMS)
    chosen_products = random.sample(products, n_items)

    for prod in chosen_products:
        pid      = prod[0]
        price    = prod[3]
        qty      = random.randint(1, 5)
        discount = round(random.uniform(0, 0.30), 2)
        line     = round(price * qty * (1 - discount), 2)
        total   += line
        order_items.append((item_id, oid, pid, qty, price, discount, line))
        item_id += 1

    orders.append((oid, cid, odate, round(total, 2), status))

with open(f'{DATA_DIR}/orders.csv', 'w', newline='') as f:
    w = csv.writer(f)
    w.writerow(['order_id','customer_id','order_date','total_amount','status'])
    w.writerows(orders)

with open(f'{DATA_DIR}/order_items.csv', 'w', newline='') as f:
    w = csv.writer(f)
    w.writerow(['item_id','order_id','product_id','quantity','unit_price','discount','line_total'])
    w.writerows(order_items)

print(f"  → {len(orders)} orders written")
print(f"  → {len(order_items)} order items written")
print("\nDone! All CSVs saved to data/")
