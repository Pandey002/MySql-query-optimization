-- =============================================================================
-- schema.sql
-- Creates the ecommerce database and all tables (no indexes yet — intentional).
-- Run this BEFORE loading data.
-- =============================================================================

DROP DATABASE IF EXISTS ecommerce_perf;
CREATE DATABASE ecommerce_perf;
USE ecommerce_perf;

-- -----------------------------------------------------------------------------
-- customers
-- -----------------------------------------------------------------------------
CREATE TABLE customers (
    customer_id  INT           NOT NULL,
    name         VARCHAR(100)  NOT NULL,
    email        VARCHAR(150)  NOT NULL,
    city         VARCHAR(80)   NOT NULL,
    state        VARCHAR(80)   NOT NULL,
    joined_date  DATE          NOT NULL,
    PRIMARY KEY (customer_id)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- products
-- -----------------------------------------------------------------------------
CREATE TABLE products (
    product_id  INT             NOT NULL,
    name        VARCHAR(150)    NOT NULL,
    category    VARCHAR(60)     NOT NULL,
    price       DECIMAL(10, 2)  NOT NULL,
    stock       INT             NOT NULL DEFAULT 0,
    PRIMARY KEY (product_id)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- orders
-- NOTE: No foreign key indexes yet — we add them in indexes.sql
-- -----------------------------------------------------------------------------
CREATE TABLE orders (
    order_id      INT             NOT NULL,
    customer_id   INT             NOT NULL,
    order_date    DATE            NOT NULL,
    total_amount  DECIMAL(12, 2)  NOT NULL,
    status        VARCHAR(20)     NOT NULL,
    PRIMARY KEY (order_id)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- order_items
-- -----------------------------------------------------------------------------
CREATE TABLE order_items (
    item_id      INT             NOT NULL,
    order_id     INT             NOT NULL,
    product_id   INT             NOT NULL,
    quantity     INT             NOT NULL,
    unit_price   DECIMAL(10, 2)  NOT NULL,
    discount     DECIMAL(4, 2)   NOT NULL DEFAULT 0.00,
    line_total   DECIMAL(12, 2)  NOT NULL,
    PRIMARY KEY (item_id)
) ENGINE=InnoDB;
