-- ============================================================================
-- SECTION 1: DATABASE SETUP & FIXED EXCHANGE RATES (01_Exchange_rates.sql)
-- ============================================================================
CREATE DATABASE IF NOT EXISTS zara_retail
    DEFAULT CHARACTER SET utf8mb4
    DEFAULT COLLATE utf8mb4_unicode_ci;

USE zara_retail;

DROP TABLE IF EXISTS exchange_rates;

CREATE TABLE exchange_rates (
    currency VARCHAR(10) PRIMARY KEY,
    countries VARCHAR(100) NOT NULL,
    rate_to_usd DECIMAL(10 , 4 ) NOT NULL
)  ENGINE=INNODB DEFAULT CHARSET=UTF8MB4 COLLATE = UTF8MB4_UNICODE_CI;

INSERT INTO exchange_rates (currency, countries, rate_to_usd) VALUES
    ('USD', 'United States', 1.0000),
    ('EUR', 'Germany, France, Spain, Portugal', 1.0800),
    ('GBP', 'United Kingdom', 1.2700),
    ('CNY', 'China', 0.1400);

SELECT 
    *
FROM
    exchange_rates
ORDER BY currency;

-- ============================================================================
-- SECTION 2: RAW TRANSACTIONS STAGING & DATE NORMALIZATION (02_transactions_raw_load.sql)
-- Source: D:/WsCube/Capstone/EXCEL/transactions.csv
-- ============================================================================
DROP TABLE IF EXISTS transactions_raw;

CREATE TABLE transactions_raw (
    invoice_id VARCHAR(64),
    line_num INT,
    customer_id INT,
    product_id INT,
    size VARCHAR(32),
    color VARCHAR(64),
    unit_price DECIMAL(12 , 4 ),
    quantity INT,
    date_raw VARCHAR(32),
    discount DECIMAL(6 , 4 ),
    line_total DECIMAL(14 , 4 ),
    store_id INT,
    employee_id INT,
    currency VARCHAR(10),
    currency_symbol VARCHAR(10),
    sku VARCHAR(100),
    transaction_type VARCHAR(20),
    payment_method VARCHAR(50),
    invoice_total DECIMAL(14 , 4 ),
    txn_datetime DATETIME
)  ENGINE=INNODB DEFAULT CHARSET=UTF8MB4 COLLATE = UTF8MB4_UNICODE_CI;

SET GLOBAL local_infile = 1;

LOAD DATA LOCAL INFILE 'D:/WsCube/Capstone/EXCEL/transactions.csv'
INTO TABLE transactions_raw
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
    invoice_id,
    line_num,
    customer_id,
    product_id,
    @size,
    @color,
    unit_price,
    quantity,
    @date_raw,
    discount,
    line_total,
    store_id,
    employee_id,
    @currency,
    @currency_symbol,
    @sku,
    @transaction_type,
    @payment_method,
    invoice_total
)
SET
    size = NULLIF(TRIM(REPLACE(@size, '\r', '')), ''),
    color = NULLIF(TRIM(REPLACE(@color, '\r', '')), ''),
    date_raw = TRIM(REPLACE(@date_raw, '\r', '')),
    currency = UPPER(TRIM(REPLACE(@currency, '\r', ''))),
    currency_symbol = TRIM(REPLACE(@currency_symbol, '\r', '')),
    sku = TRIM(REPLACE(@sku, '\r', '')),
    transaction_type = TRIM(REPLACE(@transaction_type, '\r', '')),
    payment_method = TRIM(REPLACE(@payment_method, '\r', '')),
    txn_datetime = COALESCE(
        STR_TO_DATE(TRIM(REPLACE(@date_raw, '\r', '')), '%Y-%m-%d %H:%i:%s'),
        STR_TO_DATE(TRIM(REPLACE(@date_raw, '\r', '')), '%m/%d/%Y %H:%i'),
        STR_TO_DATE(TRIM(REPLACE(@date_raw, '\r', '')), '%m/%d/%Y %H:%i:%s')
    );

SET SQL_SAFE_UPDATES = 0;

SET SQL_SAFE_UPDATES = 0;

UPDATE transactions_raw
SET txn_datetime = COALESCE(
    STR_TO_DATE(TRIM(REPLACE(date_raw, '\r', '')), '%Y-%m-%d %H:%i:%s'),
    STR_TO_DATE(TRIM(REPLACE(date_raw, '\r', '')), '%m/%d/%Y %H:%i'),
    STR_TO_DATE(TRIM(REPLACE(date_raw, '\r', '')), '%m/%d/%Y %H:%i:%s')
)
WHERE txn_datetime IS NULL
  AND date_raw IS NOT NULL
  AND TRIM(REPLACE(date_raw, '\r', '')) <> '';

SET SQL_SAFE_UPDATES = 1;

SELECT 
    COUNT(*) AS total_rows,
    SUM(txn_datetime IS NULL) AS null_txn_dt,
    SUM(date_raw IS NOT NULL
        AND TRIM(date_raw) <> ''
        AND txn_datetime IS NULL) AS unparsed_nonempty_dates,
    MIN(txn_datetime) AS min_dt,
    MAX(txn_datetime) AS max_dt
FROM
    transactions_raw;

SELECT 
    transaction_type,
    HEX(transaction_type) AS hex_val,
    CHAR_LENGTH(transaction_type) AS char_len,
    COUNT(*) AS raw_cnt
FROM
    transactions_raw
GROUP BY transaction_type , HEX(transaction_type) , CHAR_LENGTH(transaction_type);

-- ============================================================================
-- SECTION 3: INDEXES ON TRANSACTIONS_RAW (03_transactions_indexes.sql)
-- ============================================================================
CREATE INDEX idx_txn_customer_id ON transactions_raw (customer_id);
CREATE INDEX idx_txn_product_id  ON transactions_raw (product_id);
CREATE INDEX idx_txn_store_id    ON transactions_raw (store_id);
CREATE INDEX idx_txn_datetime    ON transactions_raw (txn_datetime);

-- SHOW INDEX FROM transactions_raw;

-- ============================================================================
-- SECTION 4: SALES_CLEAN VIEW & DUPLICATE RETURN DEDUPLICATION (04_sales_clean_view.sql)
-- ============================================================================

WITH ranked_returns AS (
    SELECT
        invoice_id,
        line_num,
        product_id,
        quantity,
        line_total,
        txn_datetime,
        transaction_type,
        ROW_NUMBER() OVER (
            PARTITION BY invoice_id, line_num, product_id, quantity, line_total, txn_datetime, transaction_type
            ORDER BY invoice_id, line_num
        ) AS rn
    FROM transactions_raw
    WHERE transaction_type = 'Return'
)
SELECT
    COUNT(*) AS total_return_rows,
    SUM(rn > 1) AS duplicate_return_rows
FROM ranked_returns;

CREATE OR REPLACE VIEW sales_clean AS
WITH ranked_txns AS (
    SELECT
        t.*,
        ROW_NUMBER() OVER (
            PARTITION BY
                CASE WHEN t.transaction_type = 'Return' THEN t.invoice_id ELSE NULL END,
                CASE WHEN t.transaction_type = 'Return' THEN t.line_num ELSE NULL END,
                CASE WHEN t.transaction_type = 'Return' THEN t.product_id ELSE NULL END,
                CASE WHEN t.transaction_type = 'Return' THEN t.quantity ELSE NULL END,
                CASE WHEN t.transaction_type = 'Return' THEN t.line_total ELSE NULL END,
                CASE WHEN t.transaction_type = 'Return' THEN t.txn_datetime ELSE NULL END,
                CASE WHEN t.transaction_type = 'Return' THEN t.transaction_type ELSE NULL END
            ORDER BY t.invoice_id, t.line_num
        ) AS return_row_num
    FROM transactions_raw t
    WHERE t.txn_datetime >= '2023-01-01 00:00:00'
      AND t.txn_datetime <  '2025-03-19 00:00:00'
)
SELECT
    r.invoice_id,
    r.line_num,
    r.customer_id,
    r.product_id,
    r.size,
    r.color,
    r.unit_price,
    r.quantity,
    r.txn_datetime,
    DATE(r.txn_datetime) AS txn_date,
    r.discount,
    r.line_total,
    r.store_id,
    r.employee_id,
    r.currency,
    r.currency_symbol,
    r.sku,
    r.transaction_type,
    r.payment_method,
    r.invoice_total,
    er.rate_to_usd,
    ROUND(r.line_total * er.rate_to_usd, 4) AS line_total_usd
FROM ranked_txns r
INNER JOIN exchange_rates er
    ON r.currency = er.currency
WHERE r.transaction_type <> 'Return'
   OR r.return_row_num = 1;

-- SELECT
--     COUNT(*) AS clean_rows,
--     SUM(line_total_usd IS NULL) AS null_usd_conversions
-- FROM sales_clean;

-- SELECT
--     transaction_type,
--     COUNT(*) AS row_cnt,
--     ROUND(SUM(line_total_usd), 2) AS total_usd
-- FROM sales_clean
-- GROUP BY transaction_type;

-- ============================================================================
-- SECTION 5: MATERIALIZED SALES_CLEAN_TBL & VIEW SWAP (04b_sales_clean_materialize.sql)
-- ============================================================================
DROP TABLE IF EXISTS sales_clean_tbl;

CREATE TABLE sales_clean_tbl (
    invoice_id VARCHAR(32) NOT NULL,
    line_num INT NOT NULL,
    customer_id INT NULL,
    product_id INT NULL,
    size VARCHAR(20) NULL,
    color VARCHAR(50) NULL,
    unit_price DECIMAL(12 , 2 ) NULL,
    quantity INT NULL,
    txn_datetime DATETIME NOT NULL,
    txn_date DATE NOT NULL,
    discount DECIMAL(5 , 2 ) NULL,
    line_total DECIMAL(12 , 2 ) NULL,
    store_id INT NULL,
    employee_id INT NULL,
    currency VARCHAR(10) NULL,
    currency_symbol VARCHAR(10) NULL,
    sku VARCHAR(64) NULL,
    transaction_type VARCHAR(20) NOT NULL,
    payment_method VARCHAR(30) NULL,
    invoice_total DECIMAL(12 , 2 ) NULL,
    rate_to_usd DECIMAL(10 , 4 ) NULL,
    line_total_usd DECIMAL(14 , 4 ) NULL,
    INDEX idx_txn_type_store (transaction_type , store_id),
    INDEX idx_txn_type_date (transaction_type , txn_date),
    INDEX idx_product_id (product_id),
    INDEX idx_customer_id (customer_id),
    INDEX idx_employee_id (employee_id),
    INDEX idx_invoice_product (invoice_id , product_id),
    INDEX idx_type_cust_prod_dt (transaction_type , customer_id , product_id , txn_datetime)
)  ENGINE=INNODB DEFAULT CHARSET=UTF8MB4 COLLATE = UTF8MB4_UNICODE_CI;

INSERT INTO sales_clean_tbl
SELECT
    t.invoice_id,
    t.line_num,
    t.customer_id,
    t.product_id,
    t.size,
    t.color,
    t.unit_price,
    t.quantity,
    t.txn_datetime,
    DATE(t.txn_datetime) AS txn_date,
    t.discount,
    t.line_total,
    t.store_id,
    t.employee_id,
    t.currency,
    t.currency_symbol,
    t.sku,
    t.transaction_type,
    t.payment_method,
    t.invoice_total,
    er.rate_to_usd,
    ROUND(t.line_total * er.rate_to_usd, 4) AS line_total_usd
FROM transactions_raw t
INNER JOIN exchange_rates er
    ON t.currency = er.currency
WHERE t.txn_datetime >= '2023-01-01 00:00:00'
  AND t.txn_datetime <  '2025-03-19 00:00:00'
  AND t.transaction_type <> 'Return';

INSERT INTO sales_clean_tbl
WITH ranked_returns AS (
    SELECT
        t.*,
        ROW_NUMBER() OVER (
            PARTITION BY t.invoice_id, t.line_num, t.product_id, t.quantity, t.line_total, t.txn_datetime, t.transaction_type
            ORDER BY t.invoice_id, t.line_num
        ) AS return_row_num
    FROM transactions_raw t
    WHERE t.txn_datetime >= '2023-01-01 00:00:00'
      AND t.txn_datetime <  '2025-03-19 00:00:00'
      AND t.transaction_type = 'Return'
)
SELECT
    r.invoice_id,
    r.line_num,
    r.customer_id,
    r.product_id,
    r.size,
    r.color,
    r.unit_price,
    r.quantity,
    r.txn_datetime,
    DATE(r.txn_datetime) AS txn_date,
    r.discount,
    r.line_total,
    r.store_id,
    r.employee_id,
    r.currency,
    r.currency_symbol,
    r.sku,
    r.transaction_type,
    r.payment_method,
    r.invoice_total,
    er.rate_to_usd,
    ROUND(r.line_total * er.rate_to_usd, 4) AS line_total_usd
FROM ranked_returns r
INNER JOIN exchange_rates er
    ON r.currency = er.currency
WHERE r.return_row_num = 1;

CREATE OR REPLACE VIEW sales_clean AS
    SELECT 
        *
    FROM
        sales_clean_tbl;

-- ============================================================================
-- SECTION 6: DIMENSION TABLES & LOCATION/COUNTRY NORMALIZATION (05_dimensions_load.sql)
-- ============================================================================
DROP TABLE IF EXISTS stores;
CREATE TABLE stores (
    store_id INT PRIMARY KEY,
    country VARCHAR(100),
    city VARCHAR(100),
    store_name VARCHAR(120),
    num_employees INT,
    zip_code VARCHAR(32),
    latitude DECIMAL(10 , 6 ),
    longitude DECIMAL(10 , 6 )
)  ENGINE=INNODB DEFAULT CHARSET=UTF8MB4 COLLATE = UTF8MB4_UNICODE_CI;

LOAD DATA LOCAL INFILE 'D:/WsCube/Capstone/EXCEL/stores.csv'
INTO TABLE stores
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
    store_id,
    @country,
    @city,
    @store_name,
    @num_employees,
    @zip_code,
    @latitude,
    @longitude
)
SET
    country       = NULLIF(TRIM(REPLACE(@country, '\r', '')), ''),
    city          = NULLIF(TRIM(REPLACE(@city, '\r', '')), ''),
    store_name    = NULLIF(TRIM(REPLACE(@store_name, '\r', '')), ''),
    num_employees = CAST(NULLIF(TRIM(REPLACE(@num_employees, '\r', '')), '') AS UNSIGNED),
    zip_code      = NULLIF(TRIM(REPLACE(@zip_code, '\r', '')), ''),
    latitude      = CAST(NULLIF(TRIM(REPLACE(@latitude, '\r', '')), '') AS DECIMAL(10, 6)),
    longitude     = CAST(NULLIF(TRIM(REPLACE(@longitude, '\r', '')), '') AS DECIMAL(10, 6));

DROP TABLE IF EXISTS employees;
CREATE TABLE employees (
    employee_id INT PRIMARY KEY,
    store_id INT,
    employee_name VARCHAR(120),
    position VARCHAR(100),
    INDEX idx_emp_store_id (store_id)
)  ENGINE=INNODB DEFAULT CHARSET=UTF8MB4 COLLATE = UTF8MB4_UNICODE_CI;

LOAD DATA LOCAL INFILE 'D:/WsCube/Capstone/EXCEL/employees.csv'
INTO TABLE employees
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
    employee_id,
    store_id,
    @employee_name,
    @position
)
SET
    employee_name = NULLIF(TRIM(REPLACE(@employee_name, '\r', '')), ''),
    position      = NULLIF(TRIM(REPLACE(@position, '\r', '')), '');

DROP TABLE IF EXISTS products;
CREATE TABLE products (
    product_id INT PRIMARY KEY,
    category VARCHAR(100),
    sub_category VARCHAR(100),
    description_pt TEXT,
    description_de TEXT,
    description_fr TEXT,
    description_es TEXT,
    description_en TEXT,
    description_zh TEXT,
    color VARCHAR(64),
    sizes VARCHAR(120),
    production_cost DECIMAL(12 , 4 )
)  ENGINE=INNODB DEFAULT CHARSET=UTF8MB4 COLLATE = UTF8MB4_UNICODE_CI;

LOAD DATA LOCAL INFILE 'D:/WsCube/Capstone/EXCEL/products.csv'
INTO TABLE products
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
    product_id,
    @category,
    @sub_category,
    @description_pt,
    @description_de,
    @description_fr,
    @description_es,
    @description_en,
    @description_zh,
    @color,
    @sizes,
    @production_cost
)
SET
    category        = NULLIF(TRIM(REPLACE(@category, '\r', '')), ''),
    sub_category    = NULLIF(TRIM(REPLACE(@sub_category, '\r', '')), ''),
    description_pt  = NULLIF(TRIM(REPLACE(@description_pt, '\r', '')), ''),
    description_de  = NULLIF(TRIM(REPLACE(@description_de, '\r', '')), ''),
    description_fr  = NULLIF(TRIM(REPLACE(@description_fr, '\r', '')), ''),
    description_es  = NULLIF(TRIM(REPLACE(@description_es, '\r', '')), ''),
    description_en  = NULLIF(TRIM(REPLACE(@description_en, '\r', '')), ''),
    description_zh  = NULLIF(TRIM(REPLACE(@description_zh, '\r', '')), ''),
    color           = NULLIF(TRIM(REPLACE(@color, '\r', '')), ''),
    sizes           = NULLIF(TRIM(REPLACE(@sizes, '\r', '')), ''),
    production_cost = CAST(NULLIF(TRIM(REPLACE(@production_cost, '\r', '')), '') AS DECIMAL(12, 4));

DROP TABLE IF EXISTS customers;
CREATE TABLE customers (
    customer_id INT PRIMARY KEY,
    customer_name VARCHAR(120),
    email VARCHAR(160),
    telephone VARCHAR(50),
    city VARCHAR(100),
    country VARCHAR(100),
    gender VARCHAR(32),
    date_of_birth DATE,
    job_title VARCHAR(120)
)  ENGINE=INNODB DEFAULT CHARSET=UTF8MB4 COLLATE = UTF8MB4_UNICODE_CI;

LOAD DATA LOCAL INFILE 'D:/WsCube/Capstone/EXCEL/customers.csv'
INTO TABLE customers
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
    customer_id,
    @customer_name,
    @email,
    @telephone,
    @city,
    @country,
    @gender,
    @date_of_birth,
    @job_title
)
SET
    customer_name = NULLIF(TRIM(REPLACE(@customer_name, '\r', '')), ''),
    email         = NULLIF(TRIM(REPLACE(@email, '\r', '')), ''),
    telephone     = NULLIF(TRIM(REPLACE(@telephone, '\r', '')), ''),
    city          = NULLIF(TRIM(REPLACE(@city, '\r', '')), ''),
    country       = NULLIF(TRIM(REPLACE(@country, '\r', '')), ''),
    gender        = NULLIF(TRIM(REPLACE(@gender, '\r', '')), ''),
    date_of_birth = COALESCE(
                        STR_TO_DATE(NULLIF(TRIM(REPLACE(@date_of_birth, '\r', '')), ''), '%Y-%m-%d'),
                        STR_TO_DATE(NULLIF(TRIM(REPLACE(@date_of_birth, '\r', '')), ''), '%m/%d/%Y')
                    ),
    job_title     = NULLIF(TRIM(REPLACE(@job_title, '\r', '')), '');

DROP TABLE IF EXISTS discounts;
CREATE TABLE discounts (
    discount_id INT AUTO_INCREMENT PRIMARY KEY,
    start_date DATE,
    end_date DATE,
    discount_rate DECIMAL(6 , 4 ),
    description VARCHAR(255),
    category VARCHAR(100),
    sub_category VARCHAR(100)
)  ENGINE=INNODB DEFAULT CHARSET=UTF8MB4 COLLATE = UTF8MB4_UNICODE_CI;

LOAD DATA LOCAL INFILE 'D:/WsCube/Capstone/EXCEL/discounts.csv'
INTO TABLE discounts
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
    @start_date,
    @end_date,
    @discont,
    @description,
    @category,
    @sub_category
)
SET
    start_date    = COALESCE(
                        STR_TO_DATE(NULLIF(TRIM(REPLACE(@start_date, '\r', '')), ''), '%Y-%m-%d'),
                        STR_TO_DATE(NULLIF(TRIM(REPLACE(@start_date, '\r', '')), ''), '%m/%d/%Y')
                    ),
    end_date      = COALESCE(
                        STR_TO_DATE(NULLIF(TRIM(REPLACE(@end_date, '\r', '')), ''), '%Y-%m-%d'),
                        STR_TO_DATE(NULLIF(TRIM(REPLACE(@end_date, '\r', '')), ''), '%m/%d/%Y')
                    ),
    discount_rate = CAST(NULLIF(TRIM(REPLACE(@discont, '\r', '')), '') AS DECIMAL(6, 4)),
    description   = NULLIF(TRIM(REPLACE(@description, '\r', '')), ''),
    category      = NULLIF(TRIM(REPLACE(@category, '\r', '')), ''),
    sub_category  = NULLIF(TRIM(REPLACE(@sub_category, '\r', '')), '');

-- SELECT 'stores' AS table_name, COUNT(*) AS row_count FROM stores
-- UNION ALL SELECT 'employees', COUNT(*) FROM employees
-- UNION ALL SELECT 'products', COUNT(*) FROM products
-- UNION ALL SELECT 'customers', COUNT(*) FROM customers
-- UNION ALL SELECT 'discounts', COUNT(*) FROM discounts;

SET SQL_SAFE_UPDATES = 0;

UPDATE stores 
SET 
    country = CASE store_id
        WHEN 6 THEN 'China'
        WHEN 7 THEN 'China'
        WHEN 8 THEN 'China'
        WHEN 9 THEN 'China'
        WHEN 10 THEN 'China'
        WHEN 11 THEN 'Germany'
        WHEN 12 THEN 'Germany'
        WHEN 13 THEN 'Germany'
        WHEN 14 THEN 'Germany'
        WHEN 15 THEN 'Germany'
        WHEN 26 THEN 'Spain'
        WHEN 27 THEN 'Spain'
        WHEN 28 THEN 'Spain'
        WHEN 29 THEN 'Spain'
        WHEN 30 THEN 'Spain'
        ELSE country
    END,
    city = CASE store_id
        WHEN 6 THEN 'Shanghai'
        WHEN 7 THEN 'Beijing'
        WHEN 8 THEN 'Guangzhou'
        WHEN 9 THEN 'Shenzhen'
        WHEN 10 THEN 'Chengdu'
        WHEN 13 THEN 'Munich'
        WHEN 14 THEN 'Cologne'
        WHEN 34 THEN 'Guimaraes'
        ELSE city
    END,
    store_name = CASE store_id
        WHEN 6 THEN 'Store Shanghai'
        WHEN 7 THEN 'Store Beijing'
        WHEN 8 THEN 'Store Guangzhou'
        WHEN 9 THEN 'Store Shenzhen'
        WHEN 10 THEN 'Store Chengdu'
        WHEN 13 THEN 'Store Munich'
        WHEN 14 THEN 'Store Cologne'
        WHEN 34 THEN 'Store Guimaraes'
        ELSE store_name
    END
WHERE
    store_id IN (6 , 7,
        8,
        9,
        10,
        11,
        12,
        13,
        14,
        15,
        26,
        27,
        28,
        29,
        30,
        34);

START TRANSACTION;

UPDATE customers
SET country = CASE
    WHEN HEX(country) = 'E4B8ADE59BBD' OR TRIM(country) IN ('China', '中国') THEN 'China'
    WHEN HEX(country) = '45737061C3B161' OR TRIM(country) IN ('Spain', 'España') THEN 'Spain'
    WHEN HEX(country) = '446575747363686C616E64' OR TRIM(country) IN ('Germany', 'Deutschland') THEN 'Germany'
    WHEN TRIM(country) = 'France' THEN 'France'
    WHEN TRIM(country) = 'Portugal' THEN 'Portugal'
    WHEN TRIM(country) = 'United Kingdom' THEN 'United Kingdom'
    WHEN TRIM(country) = 'United States' THEN 'United States'
    ELSE TRIM(country)
END;

SELECT country, COUNT(*) AS cust_rows
FROM customers
GROUP BY country
ORDER BY cust_rows DESC;

COMMIT;

SET SQL_SAFE_UPDATES = 1;

-- SELECT
--     employee_id,
--     employee_name,
--     store_id,
--     CHAR_LENGTH(employee_name) AS char_len,
--     LENGTH(employee_name) AS byte_len,
--     HEX(employee_name) AS hex_val
-- FROM employees
-- WHERE store_id = 6 OR employee_id IN (18, 19, 23, 62, 66)
-- ORDER BY employee_id
-- LIMIT 15;


-- ============================================================================
-- SECTION 7: DATA QUALITY & RECONCILIATION CHECKS (06_data_quality_checks.sql)
-- ============================================================================

-- -- [DIAG-1] Verify txn_datetime population status in transactions_raw
-- SELECT
--     COUNT(*) AS total_raw_rows,
--     SUM(txn_datetime IS NOT NULL) AS populated_txn_datetime,
--     SUM(txn_datetime IS NULL) AS still_null_txn_datetime
-- FROM transactions_raw;

-- -- [DIAG-2] Check raw row count, NULL txn_datetime count, date bounds, and in-range count
-- SELECT
--     COUNT(*) AS total_raw_rows,
--     SUM(txn_datetime IS NULL) AS null_txn_datetime,
--     MIN(txn_datetime) AS min_dt,
--     MAX(txn_datetime) AS max_dt,
--     SUM(txn_datetime >= '2023-01-01 00:00:00' AND txn_datetime < '2025-03-19 00:00:00') AS in_range_rows
-- FROM transactions_raw;

-- -- [DIAG-3] Sample top 15 distinct raw date strings (date_raw)
-- SELECT
--     date_raw,
--     COUNT(*) AS cnt
-- FROM transactions_raw
-- WHERE date_raw IS NOT NULL
-- GROUP BY date_raw
-- LIMIT 15;

-- -- [DIAG-4] Confirm transactions_raw row count and populated datetime span
-- SELECT
--     COUNT(*) AS raw_rows,
--     MIN(txn_datetime) AS min_dt,
--     MAX(txn_datetime) AS max_dt
-- FROM transactions_raw;

-- -- [DIAG-5] Confirm sales_clean view row count
-- SELECT COUNT(*) AS sales_clean_rows FROM sales_clean;

-- -- [DIAG-6] Inspect transaction_type and currency distribution in transactions_raw
-- SELECT
--     transaction_type,
--     currency,
--     COUNT(*) AS cnt
-- FROM transactions_raw
-- GROUP BY transaction_type, currency
-- ORDER BY cnt DESC
-- LIMIT 20;

-- -- [DIAG-7] Inspect stores rows with non-ASCII characters
-- SELECT
--     store_id,
--     store_name,
--     city,
--     country
-- FROM stores
-- WHERE store_name REGEXP '[^ -~]'
--    OR city REGEXP '[^ -~]'
--    OR country REGEXP '[^ -~]'
-- ORDER BY store_id;

-- -- [DIAG-8] Inspect exact hex bytes and character/byte lengths on non-ASCII stores & employees
-- SELECT
--     store_id,
--     country,
--     HEX(country) AS hex_country,
--     city,
--     HEX(city) AS hex_city,
--     store_name,
--     HEX(store_name) AS hex_store_name
-- FROM stores
-- WHERE store_id IN (6, 7, 8, 9, 10, 13, 14, 26, 27, 28, 29, 30, 34)
-- ORDER BY store_id;

-- [DQ-1] Check unmatched (orphan) foreign keys in sales_clean against dimensions
SELECT
    SUM(s.customer_id IS NOT NULL AND c.customer_id IS NULL) AS orphan_customer_rows,
    SUM(s.product_id  IS NOT NULL AND p.product_id  IS NULL) AS orphan_product_rows,
    SUM(s.store_id    IS NOT NULL AND st.store_id   IS NULL) AS orphan_store_rows,
    SUM(s.employee_id IS NOT NULL AND e.employee_id IS NULL) AS orphan_employee_rows
FROM sales_clean s
LEFT JOIN customers c ON s.customer_id = c.customer_id
LEFT JOIN products  p ON s.product_id  = p.product_id
LEFT JOIN stores   st ON s.store_id    = st.store_id
LEFT JOIN employees e ON s.employee_id = e.employee_id;

-- [DQ-2] Check NULL/blank key fields, missing metrics, and unmapped USD rates in sales_clean
SELECT
    COUNT(*) AS total_clean_rows,
    SUM(invoice_id IS NULL OR TRIM(invoice_id) = '') AS missing_invoice_id,
    SUM(txn_datetime IS NULL) AS missing_txn_datetime,
    SUM(line_total IS NULL) AS missing_line_total,
    SUM(rate_to_usd IS NULL) AS unmapped_currency_rows
FROM sales_clean;

-- [DQ-3] Reconcile line counts, local currency totals, and USD totals by type & currency
SELECT
    transaction_type,
    currency,
    COUNT(*) AS line_count,
    ROUND(SUM(line_total), 2) AS local_total,
    ROUND(SUM(line_total_usd), 2) AS usd_total
FROM sales_clean
GROUP BY transaction_type, currency
ORDER BY transaction_type, currency;



-- ============================================================================
-- SECTION 8: ANALYTICAL QUERIES Q1–Q10 (07_analytical_queries.sql)
-- Scope: Jan 1, 2023 to Mar 18, 2025 across 35 stores and 7 countries (USD)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Q1. Store and country performance
-- For each country and store, return net sales, units sold, sale invoices,
-- basket value, and gross margin %. Rank stores within their country with RANK,
-- and name the strongest and weakest store in each country.
-- ----------------------------------------------------------------------------
WITH sale_by_store AS (
    SELECT
        sc.store_id,
        SUM(sc.line_total_usd) AS gross_sales_usd,
        SUM(sc.quantity) AS units_sold,
        COUNT(DISTINCT sc.invoice_id) AS sale_invoices,
        SUM(sc.quantity * COALESCE(p.production_cost, 0)) AS cost_of_goods_usd
    FROM sales_clean sc
    LEFT JOIN products p
        ON sc.product_id = p.product_id
    WHERE sc.transaction_type = 'Sale'
    GROUP BY sc.store_id
),
return_by_store AS (
    SELECT
        sc.store_id,
        SUM(ABS(sc.line_total_usd)) AS refunds_usd
    FROM sales_clean sc
    WHERE sc.transaction_type = 'Return'
    GROUP BY sc.store_id
),
store_kpis AS (
    SELECT
        st.country,
        st.city,
        st.store_id,
        st.store_name,
        ROUND(COALESCE(s.gross_sales_usd, 0) - COALESCE(r.refunds_usd, 0), 2) AS net_sales_usd,
        COALESCE(s.units_sold, 0) AS units_sold,
        COALESCE(s.sale_invoices, 0) AS sale_invoices,
        ROUND(COALESCE(s.gross_sales_usd, 0) / NULLIF(COALESCE(s.sale_invoices, 0), 0), 2) AS basket_value_usd,
        ROUND(
            ((COALESCE(s.gross_sales_usd, 0) - COALESCE(s.cost_of_goods_usd, 0))
                / NULLIF(COALESCE(s.gross_sales_usd, 0), 0)) * 100,
            2
        ) AS gross_margin_pct,
        RANK() OVER (
            PARTITION BY st.country
            ORDER BY (COALESCE(s.gross_sales_usd, 0) - COALESCE(r.refunds_usd, 0)) DESC
        ) AS rank_in_country_desc,
        RANK() OVER (
            PARTITION BY st.country
            ORDER BY (COALESCE(s.gross_sales_usd, 0) - COALESCE(r.refunds_usd, 0)) ASC
        ) AS rank_in_country_asc,
        FIRST_VALUE(st.store_name) OVER (
            PARTITION BY st.country
            ORDER BY (COALESCE(s.gross_sales_usd, 0) - COALESCE(r.refunds_usd, 0)) DESC
        ) AS strongest_store_in_country,
        FIRST_VALUE(st.store_name) OVER (
            PARTITION BY st.country
            ORDER BY (COALESCE(s.gross_sales_usd, 0) - COALESCE(r.refunds_usd, 0)) ASC
        ) AS weakest_store_in_country
    FROM stores st
    LEFT JOIN sale_by_store s
        ON st.store_id = s.store_id
    LEFT JOIN return_by_store r
        ON st.store_id = r.store_id
)
SELECT
    country,
    rank_in_country_desc AS store_rank_in_country,
    store_id,
    store_name,
    city,
    net_sales_usd,
    units_sold,
    sale_invoices,
    basket_value_usd,
    gross_margin_pct,
    strongest_store_in_country,
    weakest_store_in_country,
    CASE
        WHEN rank_in_country_desc = 1 AND rank_in_country_asc = 1 THEN 'Only Store in Country'
        WHEN rank_in_country_desc = 1 THEN 'Strongest Store'
        WHEN rank_in_country_asc = 1 THEN 'Weakest Store'
        ELSE 'Mid-Tier Store'
    END AS store_position_label
FROM store_kpis
ORDER BY country, rank_in_country_desc, store_id;


-- ----------------------------------------------------------------------------
-- Q2. Sales trend and seasonality
-- Return monthly net sales for 2023 and 2024 with YoY growth for the same month
-- (LAG). Identify the three peak months and weakest month, and report how much
-- of December's sales came at a discount.
-- ----------------------------------------------------------------------------

WITH monthly_net AS (
    SELECT
        YEAR(txn_date) AS sales_year,
        MONTH(txn_date) AS sales_month,
        DATE_FORMAT(txn_date, '%Y-%m') AS year_month_str,
        SUM(CASE WHEN transaction_type = 'Sale' THEN line_total_usd ELSE 0 END)
- SUM(CASE WHEN transaction_type = 'Return' THEN ABS(line_total_usd) ELSE 0 END) AS net_sales_usd,
        SUM(CASE WHEN transaction_type = 'Sale' THEN line_total_usd ELSE 0 END) AS gross_sales_usd,
        SUM(CASE WHEN transaction_type = 'Sale' AND COALESCE(discount, 0) > 0 THEN line_total_usd ELSE 0 END) AS discounted_gross_sales_usd
    FROM sales_clean
    WHERE txn_date >= '2023-01-01'
      AND txn_date <  '2025-01-01'
    GROUP BY
        YEAR(txn_date),
        MONTH(txn_date),
        DATE_FORMAT(txn_date, '%Y-%m')
),
monthly_enriched AS (
    SELECT
        sales_year,
        sales_month,
        year_month_str,
        ROUND(net_sales_usd, 2) AS net_sales_usd,
        ROUND(LAG(net_sales_usd, 12) OVER (ORDER BY year_month_str), 2) AS prior_year_same_month_net_sales_usd,
        ROUND(
            ((net_sales_usd - LAG(net_sales_usd, 12) OVER (ORDER BY year_month_str))
                / NULLIF(LAG(net_sales_usd, 12) OVER (ORDER BY year_month_str), 0)) * 100,
            2
        ) AS yoy_growth_pct,
        ROUND(discounted_gross_sales_usd, 2) AS discounted_gross_sales_usd,
        ROUND(
            (discounted_gross_sales_usd / NULLIF(gross_sales_usd, 0)) * 100,
            2
        ) AS discounted_share_of_month_gross_pct,
        RANK() OVER (ORDER BY net_sales_usd DESC) AS rank_highest,
        RANK() OVER (ORDER BY net_sales_usd ASC)  AS rank_lowest
    FROM monthly_net
)
SELECT
    sales_year,
    sales_month,
    year_month_str,
    net_sales_usd,
    prior_year_same_month_net_sales_usd,
    yoy_growth_pct,
    discounted_gross_sales_usd,
    discounted_share_of_month_gross_pct,
    CASE
        WHEN rank_highest <= 3 THEN CONCAT('Peak #', rank_highest)
        WHEN rank_lowest = 1  THEN 'Weakest Month'
        ELSE 'Regular Month'
    END AS seasonality_tier
FROM monthly_enriched
ORDER BY year_month_str;


-- ----------------------------------------------------------------------------
-- Q3. Discount depth and margin
-- For each discount depth (0, 0.20 ... 0.60), return sale lines, units,
-- gross sales, and gross margin %. Show how much margin each extra step of
-- discount gives up.
-- ----------------------------------------------------------------------------

WITH depth_agg AS (
    SELECT
        ROUND(COALESCE(sc.discount, 0), 2) AS discount_depth,
        COUNT(*) AS sale_lines,
        SUM(sc.quantity) AS units_sold,
        SUM(sc.line_total_usd) AS gross_sales_usd,
        SUM(sc.quantity * COALESCE(p.production_cost, 0)) AS cost_of_goods_usd
    FROM sales_clean sc
    LEFT JOIN products p
        ON sc.product_id = p.product_id
    WHERE sc.transaction_type = 'Sale'
    GROUP BY ROUND(COALESCE(sc.discount, 0), 2)
),
depth_margins AS (
    SELECT
        discount_depth,
        sale_lines,
        units_sold,
        ROUND(gross_sales_usd, 2) AS gross_sales_usd,
        ROUND(gross_sales_usd - cost_of_goods_usd, 2) AS gross_margin_usd,
        ROUND(
            ((gross_sales_usd - cost_of_goods_usd) / NULLIF(gross_sales_usd, 0)) * 100,
            2
        ) AS gross_margin_pct
    FROM depth_agg
)
SELECT
    discount_depth,
    sale_lines,
    units_sold,
    gross_sales_usd,
    gross_margin_usd,
    gross_margin_pct,
    ROUND(
        LAG(gross_margin_pct) OVER (ORDER BY discount_depth) - gross_margin_pct,
        2
    ) AS margin_pct_pts_given_up_vs_prev_depth,
    ROUND(
        FIRST_VALUE(gross_margin_pct) OVER (ORDER BY discount_depth) - gross_margin_pct,
        2
    ) AS cumulative_margin_pct_pts_given_up_vs_full_price
FROM depth_margins
ORDER BY discount_depth;


-- ----------------------------------------------------------------------------
-- Q4. Campaign performance (2023 and 2024)
-- Join sales to discounts.csv by date window and category (including store-wide
-- campaigns). For each campaign in 2023 and 2024, return units, gross sales,
-- and gross margin %, and compare each with the same number of days just before
-- the campaign started.
-- ----------------------------------------------------------------------------
WITH campaigns_23_24 AS (
    SELECT
        discount_id AS campaign_id,
        COALESCE(description, CONCAT('Campaign ', discount_id)) AS campaign_name,
        NULLIF(TRIM(category), '') AS target_category,
        NULLIF(TRIM(sub_category), '') AS target_sub_category,
        discount_rate,
        start_date,
        end_date,
        (DATEDIFF(end_date, start_date) + 1) AS campaign_days
    FROM discounts
    WHERE YEAR(start_date) IN (2023, 2024)
       OR YEAR(end_date) IN (2023, 2024)
),
sales_with_prod AS (
    SELECT
        sc.txn_date,
        sc.quantity,
        sc.line_total_usd,
        sc.quantity * COALESCE(p.production_cost, 0) AS cogs_usd,
        p.category,
        p.sub_category
    FROM sales_clean sc
    LEFT JOIN products p
        ON sc.product_id = p.product_id
    WHERE sc.transaction_type = 'Sale'
),
campaign_vs_pre AS (
    SELECT
        c.campaign_id,
        c.campaign_name,
        COALESCE(c.target_category, 'Store-Wide') AS category_scope,
        COALESCE(c.target_sub_category, 'All Sub-Categories') AS sub_category_scope,
        c.discount_rate,
        c.start_date,
        c.end_date,
        c.campaign_days,
        SUM(CASE
            WHEN s.txn_date BETWEEN c.start_date AND c.end_date
            THEN s.quantity ELSE 0
        END) AS campaign_units,
        SUM(CASE
            WHEN s.txn_date BETWEEN c.start_date AND c.end_date
            THEN s.line_total_usd ELSE 0
        END) AS campaign_gross_sales_usd,
        SUM(CASE
            WHEN s.txn_date BETWEEN c.start_date AND c.end_date
            THEN s.cogs_usd ELSE 0
        END) AS campaign_cogs_usd,
        SUM(CASE
            WHEN s.txn_date BETWEEN DATE_SUB(c.start_date, INTERVAL c.campaign_days DAY)
                             AND DATE_SUB(c.start_date, INTERVAL 1 DAY)
            THEN s.quantity ELSE 0
        END) AS pre_period_units,
        SUM(CASE
            WHEN s.txn_date BETWEEN DATE_SUB(c.start_date, INTERVAL c.campaign_days DAY)
                             AND DATE_SUB(c.start_date, INTERVAL 1 DAY)
            THEN s.line_total_usd ELSE 0
        END) AS pre_period_gross_sales_usd,
        SUM(CASE
            WHEN s.txn_date BETWEEN DATE_SUB(c.start_date, INTERVAL c.campaign_days DAY)
                             AND DATE_SUB(c.start_date, INTERVAL 1 DAY)
            THEN s.cogs_usd ELSE 0
        END) AS pre_period_cogs_usd
    FROM campaigns_23_24 c
    INNER JOIN sales_with_prod s
        ON s.txn_date BETWEEN DATE_SUB(c.start_date, INTERVAL c.campaign_days DAY) AND c.end_date
       AND (c.target_category IS NULL OR LOWER(c.target_category) = 'all' OR s.category = c.target_category)
       AND (c.target_sub_category IS NULL OR LOWER(c.target_sub_category) = 'all' OR s.sub_category = c.target_sub_category)
    GROUP BY
        c.campaign_id,
        c.campaign_name,
        c.target_category,
        c.target_sub_category,
        c.discount_rate,
        c.start_date,
        c.end_date,
        c.campaign_days
)
SELECT
    campaign_id,
    campaign_name,
    category_scope,
    sub_category_scope,
    discount_rate,
    start_date,
    end_date,
    campaign_days,
    campaign_units,
    ROUND(campaign_gross_sales_usd, 2) AS campaign_gross_sales_usd,
    ROUND(
        ((campaign_gross_sales_usd - campaign_cogs_usd) / NULLIF(campaign_gross_sales_usd, 0)) * 100,
        2
    ) AS campaign_gross_margin_pct,
    pre_period_units,
    ROUND(pre_period_gross_sales_usd, 2) AS pre_period_gross_sales_usd,
    ROUND(
        ((pre_period_gross_sales_usd - pre_period_cogs_usd) / NULLIF(pre_period_gross_sales_usd, 0)) * 100,
        2
    ) AS pre_period_gross_margin_pct,
    ROUND(
        ((campaign_gross_sales_usd - pre_period_gross_sales_usd) / NULLIF(pre_period_gross_sales_usd, 0)) * 100,
        2
    ) AS sales_lift_vs_pre_pct,
    ROUND(
        (((campaign_gross_sales_usd - campaign_cogs_usd) / NULLIF(campaign_gross_sales_usd, 0))
- ((pre_period_gross_sales_usd - pre_period_cogs_usd) / NULLIF(pre_period_gross_sales_usd, 0))) * 100,
        2
    ) AS margin_pct_pts_change_vs_pre
FROM campaign_vs_pre
ORDER BY start_date, campaign_id;


-- ----------------------------------------------------------------------------
-- Q5. Category and product performance
-- Part 5A: Net sales, units, gross margin %, and share of net sales by Category
-- and Sub Category.
-- Part 5B: Use ROW_NUMBER to list the top 5 products by net sales in each
-- Category, with their English description.
-- ----------------------------------------------------------------------------
-- [Q5A] Category & Sub-Category Performance

WITH subcat_agg AS (
    SELECT
        COALESCE(p.category, 'Unknown') AS category,
        COALESCE(p.sub_category, 'Unknown') AS sub_category,
        SUM(CASE WHEN sc.transaction_type = 'Sale' THEN sc.line_total_usd ELSE 0 END) AS gross_sales_usd,
        SUM(CASE WHEN sc.transaction_type = 'Return' THEN ABS(sc.line_total_usd) ELSE 0 END) AS refunds_usd,
        SUM(CASE WHEN sc.transaction_type = 'Sale' THEN sc.quantity ELSE 0 END) AS units_sold,
        SUM(CASE WHEN sc.transaction_type = 'Sale' THEN sc.quantity * COALESCE(p.production_cost, 0) ELSE 0 END) AS cogs_usd
    FROM sales_clean sc
    LEFT JOIN products p
        ON sc.product_id = p.product_id
    GROUP BY
        COALESCE(p.category, 'Unknown'),
        COALESCE(p.sub_category, 'Unknown')
),
subcat_net AS (
    SELECT
        category,
        sub_category,
        (gross_sales_usd - refunds_usd) AS net_sales_usd,
        units_sold,
        gross_sales_usd,
        cogs_usd
    FROM subcat_agg
)
SELECT
    category,
    sub_category,
    ROUND(net_sales_usd, 2) AS net_sales_usd,
    units_sold,
    ROUND(
        ((gross_sales_usd - cogs_usd) / NULLIF(gross_sales_usd, 0)) * 100,
        2
    ) AS gross_margin_pct,
    ROUND(
        (net_sales_usd / NULLIF(SUM(net_sales_usd) OVER (), 0)) * 100,
        2
    ) AS share_of_total_net_sales_pct
FROM subcat_net
ORDER BY net_sales_usd DESC, category, sub_category;

-- [Q5B] Top 5 Products per Category by Net Sales (ROW_NUMBER + English Description)

WITH product_net AS (
    SELECT
        COALESCE(p.category, 'Unknown') AS category,
        p.product_id,
        p.description_en,
        SUM(CASE WHEN sc.transaction_type = 'Sale' THEN sc.line_total_usd ELSE 0 END)
- SUM(CASE WHEN sc.transaction_type = 'Return' THEN ABS(sc.line_total_usd) ELSE 0 END) AS net_sales_usd,
        SUM(CASE WHEN sc.transaction_type = 'Sale' THEN sc.quantity ELSE 0 END) AS units_sold
    FROM sales_clean sc
    LEFT JOIN products p
        ON sc.product_id = p.product_id
    GROUP BY
        COALESCE(p.category, 'Unknown'),
        p.product_id,
        p.description_en
),
ranked_products AS (
    SELECT
        category,
        product_id,
        description_en,
        ROUND(net_sales_usd, 2) AS net_sales_usd,
        units_sold,
        ROW_NUMBER() OVER (
            PARTITION BY category
            ORDER BY net_sales_usd DESC, product_id ASC
        ) AS product_row_num
    FROM product_net
)
SELECT
    category,
    product_row_num AS rank_in_category,
    product_id,
    description_en,
    net_sales_usd,
    units_sold
FROM ranked_products
WHERE product_row_num <= 5
ORDER BY category, product_row_num;


-- ----------------------------------------------------------------------------
-- Q6. Returns
-- Return rate (units and value) by Category, Sub Category, country, and the
-- original sale's discount depth. Link each return to its sale through the
-- invoice number and Product ID, and return the average days to return.
-- ----------------------------------------------------------------------------

WITH sale_agg AS (
    SELECT
        p.category,
        p.sub_category,
        st.country,
        ROUND(s.discount, 2) AS discount_depth,
        SUM(s.quantity) AS units_sold,
        ROUND(SUM(s.line_total_usd), 2) AS gross_sales_usd
    FROM sales_clean_tbl s
    INNER JOIN products p ON s.product_id = p.product_id
    INNER JOIN stores st ON s.store_id = st.store_id
    WHERE s.transaction_type = 'Sale'
    GROUP BY p.category, p.sub_category, st.country, ROUND(s.discount, 2)
),
matched_returns AS (
    SELECT
        r.product_id,
        ABS(r.quantity) AS returned_qty,
        ABS(r.line_total_usd) AS refund_usd,
        COALESCE(prev_sale.store_id, r.store_id) AS eff_store_id,
        ROUND(COALESCE(prev_sale.discount, r.discount), 2) AS eff_discount_depth,
        TIMESTAMPDIFF(HOUR, prev_sale.sale_dt, r.txn_datetime) / 24.0 AS days_to_return
    FROM sales_clean_tbl r
    LEFT JOIN LATERAL (
        SELECT
            s.store_id,
            s.discount,
            s.txn_datetime AS sale_dt
        FROM sales_clean_tbl s
        WHERE s.transaction_type = 'Sale'
          AND s.customer_id = r.customer_id
          AND s.product_id = r.product_id
          AND s.txn_datetime <= r.txn_datetime
        ORDER BY s.txn_datetime DESC
        LIMIT 1
    ) prev_sale ON TRUE
    WHERE r.transaction_type = 'Return'
),
return_agg AS (
    SELECT
        p.category,
        p.sub_category,
        st.country,
        mr.eff_discount_depth AS discount_depth,
        SUM(mr.returned_qty) AS units_returned,
        ROUND(SUM(mr.refund_usd), 2) AS refunds_usd,
        ROUND(AVG(mr.days_to_return), 2) AS avg_days_to_return
    FROM matched_returns mr
    INNER JOIN products p ON mr.product_id = p.product_id
    INNER JOIN stores st ON mr.eff_store_id = st.store_id
    GROUP BY p.category, p.sub_category, st.country, mr.eff_discount_depth
)
SELECT
    sa.category,
    sa.sub_category,
    sa.country,
    sa.discount_depth,
    sa.units_sold,
    COALESCE(ra.units_returned, 0) AS units_returned,
    ROUND(COALESCE(ra.units_returned, 0) * 100.0 / NULLIF(sa.units_sold, 0), 2) AS return_rate_units_pct,
    sa.gross_sales_usd,
    COALESCE(ra.refunds_usd, 0.00) AS refunds_usd,
    ROUND(COALESCE(ra.refunds_usd, 0.00) * 100.0 / NULLIF(sa.gross_sales_usd, 0), 2) AS return_rate_value_pct,
    ra.avg_days_to_return
FROM sale_agg sa
LEFT JOIN return_agg ra
    ON sa.category = ra.category
   AND sa.sub_category = ra.sub_category
   AND sa.country = ra.country
   AND sa.discount_depth = ra.discount_depth
ORDER BY return_rate_value_pct DESC, refunds_usd DESC;

-- ----------------------------------------------------------------------------
-- Q7. Customer purchase behaviour
-- Return active customers, repeat customers and repeat rate, average sale
-- invoices and average spend per active customer, and the number and % of
-- registered customers who never bought, broken down by country and gender.
-- ----------------------------------------------------------------------------

WITH active_cust_stats AS (
    SELECT
        sc.customer_id,
        COUNT(DISTINCT CASE WHEN sc.transaction_type = 'Sale' THEN sc.invoice_id END) AS sale_invoices,
        SUM(CASE WHEN sc.transaction_type = 'Sale' THEN sc.line_total_usd ELSE 0 END) AS gross_sales_usd
    FROM sales_clean sc
    WHERE sc.customer_id IS NOT NULL
    GROUP BY sc.customer_id
    HAVING COUNT(DISTINCT CASE WHEN sc.transaction_type = 'Sale' THEN sc.invoice_id END) >= 1
),
cust_joined AS (
    SELECT
        c.customer_id,
        COALESCE(NULLIF(TRIM(c.country), ''), 'Unknown') AS country,
        COALESCE(NULLIF(TRIM(c.gender), ''), 'Unknown') AS gender,
        CASE WHEN ac.customer_id IS NOT NULL THEN 1 ELSE 0 END AS is_active,
        CASE WHEN COALESCE(ac.sale_invoices, 0) >= 2 THEN 1 ELSE 0 END AS is_repeat,
        COALESCE(ac.sale_invoices, 0) AS sale_invoices,
        COALESCE(ac.gross_sales_usd, 0) AS gross_sales_usd
    FROM customers c
    LEFT JOIN active_cust_stats ac
        ON c.customer_id = ac.customer_id
)
SELECT
    country,
    gender,
    COUNT(*) AS registered_customers,
    SUM(is_active) AS active_customers,
    SUM(is_repeat) AS repeat_customers,
    ROUND(
        (SUM(is_repeat) / NULLIF(SUM(is_active), 0)) * 100,
        2
    ) AS repeat_rate_pct,
    ROUND(
        SUM(CASE WHEN is_active = 1 THEN sale_invoices ELSE 0 END) / NULLIF(SUM(is_active), 0),
        2
    ) AS avg_sale_invoices_per_active_customer,
    ROUND(
        SUM(CASE WHEN is_active = 1 THEN gross_sales_usd ELSE 0 END) / NULLIF(SUM(is_active), 0),
        2
    ) AS avg_gross_spend_per_active_customer_usd,
    SUM(CASE WHEN is_active = 0 THEN 1 ELSE 0 END) AS never_bought_customers,
    ROUND(
        (SUM(CASE WHEN is_active = 0 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0)) * 100,
        2
    ) AS never_bought_pct
FROM cust_joined
GROUP BY country, gender
ORDER BY country, gender;


-- ----------------------------------------------------------------------------
-- Q8. RFM segmentation
-- As of 18 Mar 2025, calculate Recency (days since last sale), Frequency
-- (number of sale invoices), and Monetary (gross sales) for each active customer.
-- Score each 1 to 5 with NTILE(5), group into segments (e.g. Champions, Loyal,
-- At Risk, Lost), and return customer count and share of net sales.
-- ----------------------------------------------------------------------------
WITH cust_rfm_raw AS (
    SELECT
        sc.customer_id,
        DATEDIFF('2025-03-18', MAX(sc.txn_date)) AS recency_days,
        COUNT(DISTINCT sc.invoice_id) AS frequency_invoices,
        SUM(sc.line_total_usd) AS monetary_gross_sales_usd
    FROM sales_clean sc
    WHERE sc.transaction_type = 'Sale'
      AND sc.customer_id IS NOT NULL
    GROUP BY sc.customer_id
),
cust_net_sales AS (
    SELECT
        sc.customer_id,
        SUM(CASE WHEN sc.transaction_type = 'Sale' THEN sc.line_total_usd ELSE 0 END)
- SUM(CASE WHEN sc.transaction_type = 'Return' THEN ABS(sc.line_total_usd) ELSE 0 END) AS customer_net_sales_usd
    FROM sales_clean sc
    WHERE sc.customer_id IS NOT NULL
    GROUP BY sc.customer_id
),
cust_scored AS (
    SELECT
        r.customer_id,
        r.recency_days,
        r.frequency_invoices,
        r.monetary_gross_sales_usd,
        COALESCE(n.customer_net_sales_usd, 0) AS customer_net_sales_usd,
        NTILE(5) OVER (ORDER BY r.recency_days DESC) AS r_score,
        NTILE(5) OVER (ORDER BY r.frequency_invoices ASC, r.customer_id ASC) AS f_score,
        NTILE(5) OVER (ORDER BY r.monetary_gross_sales_usd ASC, r.customer_id ASC) AS m_score
    FROM cust_rfm_raw r
    LEFT JOIN cust_net_sales n
        ON r.customer_id = n.customer_id
),
cust_segmented AS (
    SELECT
        customer_id,
        customer_net_sales_usd,
        r_score,
        f_score,
        m_score,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
            WHEN f_score >= 4 AND r_score >= 3 THEN 'Loyal'
            WHEN r_score >= 4 AND f_score <= 2 THEN 'Recent / Promising'
            WHEN r_score <= 2 AND f_score >= 3 THEN 'At Risk'
            WHEN r_score = 1 AND f_score <= 2 THEN 'Lost'
            ELSE 'Needs Attention'
        END AS rfm_segment
    FROM cust_scored
)
SELECT
    rfm_segment,
    COUNT(*) AS customer_count,
    ROUND(
        (COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0)) * 100,
        2
    ) AS customer_share_pct,
    ROUND(SUM(customer_net_sales_usd), 2) AS segment_net_sales_usd,
    ROUND(
        (SUM(customer_net_sales_usd) / NULLIF(SUM(SUM(customer_net_sales_usd)) OVER (), 0)) * 100,
        2
    ) AS net_sales_share_pct,
    ROUND(AVG(r_score), 2) AS avg_r_score,
    ROUND(AVG(f_score), 2) AS avg_f_score,
    ROUND(AVG(m_score), 2) AS avg_m_score
FROM cust_segmented
GROUP BY rfm_segment
ORDER BY segment_net_sales_usd DESC;


-- ----------------------------------------------------------------------------
-- Q9. Cohort retention
-- Group active customers by first-purchase quarter and return the % of each
-- cohort that bought again in each later quarter.
-- Note: 2023 Q1 is much larger than later cohorts because the dataset starts
-- on Jan 1, 2023—capturing pre-existing/established buyers making their first
-- recorded purchase in 2023 Q1 alongside new buyers, whereas Q2 2023+ cohorts
-- reflect customers whose first-ever recorded purchase occurred later.
-- ----------------------------------------------------------------------------
WITH cust_quarters AS (
    SELECT DISTINCT
        sc.customer_id,
        CONCAT(YEAR(sc.txn_date), '-Q', QUARTER(sc.txn_date)) AS activity_quarter,
        (YEAR(sc.txn_date) * 4 + QUARTER(sc.txn_date)) AS activity_q_index
    FROM sales_clean sc
    WHERE sc.transaction_type = 'Sale'
      AND sc.customer_id IS NOT NULL
),
cust_first_q AS (
    SELECT
        customer_id,
        MIN(activity_q_index) AS cohort_q_index
    FROM cust_quarters
    GROUP BY customer_id
),
cohort_sizes AS (
    SELECT
        cohort_q_index,
        CONCAT(FLOOR((cohort_q_index - 1) / 4), '-Q', ((cohort_q_index - 1) % 4) + 1) AS cohort_quarter,
        COUNT(DISTINCT customer_id) AS cohort_size
    FROM cust_first_q
    GROUP BY cohort_q_index
),
cohort_activity AS (
    SELECT
        cf.cohort_q_index,
        (cq.activity_q_index - cf.cohort_q_index) AS quarters_since_first_purchase,
        COUNT(DISTINCT cq.customer_id) AS active_returning_customers
    FROM cust_first_q cf
    INNER JOIN cust_quarters cq
        ON cf.customer_id = cq.customer_id
    GROUP BY
        cf.cohort_q_index,
        (cq.activity_q_index - cf.cohort_q_index)
)
SELECT
    cs.cohort_quarter,
    cs.cohort_size,
    ca.quarters_since_first_purchase,
    ca.active_returning_customers,
    ROUND(
        (ca.active_returning_customers / NULLIF(cs.cohort_size, 0)) * 100,
        2
    ) AS retention_rate_pct
FROM cohort_activity ca
INNER JOIN cohort_sizes cs
    ON ca.cohort_q_index = cs.cohort_q_index
ORDER BY ca.cohort_q_index, ca.quarters_since_first_purchase;


-- ----------------------------------------------------------------------------
-- Q10. Shopping patterns and staff productivity
-- Return net sales by day of week and by hour, and payment-method mix by country.
-- Return each Sales Associate's net sales, invoices, and basket value ranked
-- within their store (DENSE_RANK). Compare each store's staff count in
-- stores.csv and employees.csv.
-- ----------------------------------------------------------------------------
-- [Q10A] Net Sales by Day of Week
SELECT
    DAYOFWEEK(txn_date) AS dow_num,
    DAYNAME(txn_date) AS day_of_week,
    ROUND(
        SUM(CASE WHEN transaction_type = 'Sale' THEN line_total_usd ELSE 0 END)
- SUM(CASE WHEN transaction_type = 'Return' THEN ABS(line_total_usd) ELSE 0 END),
        2
    ) AS net_sales_usd,
    COUNT(DISTINCT CASE WHEN transaction_type = 'Sale' THEN invoice_id END) AS sale_invoices
FROM sales_clean
GROUP BY DAYOFWEEK(txn_date), DAYNAME(txn_date)
ORDER BY dow_num;

-- [Q10B] Net Sales by Hour of Day
SELECT
    HOUR(txn_datetime) AS hour_of_day,
    ROUND(
        SUM(CASE WHEN transaction_type = 'Sale' THEN line_total_usd ELSE 0 END)
- SUM(CASE WHEN transaction_type = 'Return' THEN ABS(line_total_usd) ELSE 0 END),
        2
    ) AS net_sales_usd,
    COUNT(DISTINCT CASE WHEN transaction_type = 'Sale' THEN invoice_id END) AS sale_invoices
FROM sales_clean
GROUP BY HOUR(txn_datetime)
ORDER BY hour_of_day;

-- [Q10C] Payment-Method Mix by Country
WITH country_pmt_sales AS (
    SELECT
        COALESCE(st.country, 'Unknown') AS country,
        COALESCE(NULLIF(TRIM(sc.payment_method), ''), 'Unknown') AS payment_method,
        SUM(CASE WHEN sc.transaction_type = 'Sale' THEN sc.line_total_usd ELSE 0 END)
- SUM(CASE WHEN sc.transaction_type = 'Return' THEN ABS(sc.line_total_usd) ELSE 0 END) AS net_sales_usd,
        COUNT(DISTINCT CASE WHEN sc.transaction_type = 'Sale' THEN sc.invoice_id END) AS sale_invoices
    FROM sales_clean sc
    LEFT JOIN stores st
        ON sc.store_id = st.store_id
    GROUP BY
        COALESCE(st.country, 'Unknown'),
        COALESCE(NULLIF(TRIM(sc.payment_method), ''), 'Unknown')
)
SELECT
    country,
    payment_method,
    ROUND(net_sales_usd, 2) AS net_sales_usd,
    sale_invoices,
    ROUND(
        (net_sales_usd / NULLIF(SUM(net_sales_usd) OVER (PARTITION BY country), 0)) * 100,
        2
    ) AS pct_of_country_net_sales
FROM country_pmt_sales
ORDER BY country, net_sales_usd DESC;

-- [Q10D] Sales Associate Productivity Ranked Within Store (DENSE_RANK)
WITH assoc_sales AS (
    SELECT
        sc.employee_id,
        sc.store_id,
        SUM(CASE WHEN sc.transaction_type = 'Sale' THEN sc.line_total_usd ELSE 0 END) AS gross_sales_usd,
        SUM(CASE WHEN sc.transaction_type = 'Return' THEN ABS(sc.line_total_usd) ELSE 0 END) AS refunds_usd,
        COUNT(DISTINCT CASE WHEN sc.transaction_type = 'Sale' THEN sc.invoice_id END) AS sale_invoices
    FROM sales_clean sc
    WHERE sc.employee_id IS NOT NULL
    GROUP BY sc.employee_id, sc.store_id
),
assoc_ranked AS (
    SELECT
        COALESCE(st.store_name, 'Unknown Store') AS store_name,
        COALESCE(st.country, 'Unknown') AS country,
        e.employee_id,
        e.employee_name,
        e.position,
        ROUND(a.gross_sales_usd - a.refunds_usd, 2) AS net_sales_usd,
        a.sale_invoices,
        ROUND(a.gross_sales_usd / NULLIF(a.sale_invoices, 0), 2) AS basket_value_usd,
        DENSE_RANK() OVER (
            PARTITION BY a.store_id
            ORDER BY (a.gross_sales_usd - a.refunds_usd) DESC
        ) AS store_dense_rank
    FROM assoc_sales a
    INNER JOIN employees e
        ON a.employee_id = e.employee_id
    LEFT JOIN stores st
        ON a.store_id = st.store_id
    WHERE LOWER(COALESCE(e.position, '')) LIKE '%associate%'
       OR e.position IS NULL
)
SELECT
    store_name,
    country,
    store_dense_rank,
    employee_id,
    employee_name,
    position,
    net_sales_usd,
    sale_invoices,
    basket_value_usd
FROM assoc_ranked
ORDER BY country, store_name, store_dense_rank, employee_id;

-- [Q10E] Store Staff Count Comparison: stores.csv (num_employees) vs. employees.csv
WITH emp_counts AS (
    SELECT
        store_id,
        COUNT(*) AS employees_csv_count,
        COUNT(DISTINCT CASE WHEN LOWER(COALESCE(position, '')) LIKE '%associate%' THEN employee_id END) AS sales_associates_in_csv
    FROM employees
    GROUP BY store_id
)
SELECT
    st.store_id,
    st.store_name,
    st.country,
    st.city,
    st.num_employees AS stores_csv_num_employees,
    COALESCE(ec.employees_csv_count, 0) AS employees_csv_total_staff,
    COALESCE(ec.sales_associates_in_csv, 0) AS employees_csv_sales_associates,
    (COALESCE(st.num_employees, 0) - COALESCE(ec.employees_csv_count, 0)) AS diff_stores_minus_employees_csv
FROM stores st
LEFT JOIN emp_counts ec
    ON st.store_id = ec.store_id
ORDER BY st.store_id;