-- Zara Global Retail Analytics — Remediation SQL
-- This file is additive. It does not modify the original SQL files.
-- Tested design assumptions:
--   1. Return invoice IDs use RET- and the matching sale uses INV- with the same suffix.
--   2. Return matching must use normalized invoice ID + Product ID.
--   3. Exact duplicate rows are removed before return-rate calculations.

USE zara_retail;

-- -----------------------------------------------------------------------------
-- R1. Canonical cleaned transaction view
-- Removes exact duplicate rows first, then keeps one row per duplicate return.
-- Use this relation as the source for downstream queries.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW sales_clean_canonical AS
WITH exact_dedup AS (
    SELECT
        t.*,
        ROW_NUMBER() OVER (
            PARTITION BY invoice_id, line_num, customer_id, product_id,
                         size, color, unit_price, quantity, date_raw,
                         discount, line_total, store_id, employee_id,
                         currency, currency_symbol, sku, transaction_type,
                         payment_method, invoice_total, txn_datetime
            ORDER BY invoice_id, line_num
        ) AS exact_row_num
    FROM transactions_raw t
),
return_dedup AS (
    SELECT
        d.*,
        ROW_NUMBER() OVER (
            PARTITION BY invoice_id, line_num, customer_id, product_id,
                         quantity, line_total, txn_datetime, transaction_type
            ORDER BY invoice_id, line_num
        ) AS return_row_num
    FROM exact_dedup d
    WHERE d.exact_row_num = 1
)
SELECT
    r.invoice_id,
    r.line_num,
    r.customer_id,
    r.product_id,
    COALESCE(NULLIF(TRIM(r.size), ''), 'No size') AS size,
    COALESCE(NULLIF(TRIM(r.color), ''), 'No colour') AS color,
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
FROM return_dedup r
JOIN exchange_rates er ON er.currency = r.currency
WHERE r.transaction_type <> 'Return'
   OR r.return_row_num = 1;

-- Audit counts for the canonical cleaning rule.
SELECT
    COUNT(*) AS canonical_rows,
    SUM(transaction_type = 'Sale') AS sale_rows,
    SUM(transaction_type = 'Return') AS return_rows
FROM sales_clean_canonical;

-- -----------------------------------------------------------------------------
-- R2. Corrected Q6 return matching
-- RET-... is normalized to INV-... and matched on invoice + Product ID.
-- This avoids assigning a return to a different prior purchase of the same item.
-- -----------------------------------------------------------------------------
WITH matched_returns AS (
    SELECT
        r.invoice_id AS return_invoice_id,
        REPLACE(r.invoice_id, 'RET-', 'INV-') AS normalized_sale_invoice_id,
        r.product_id,
        r.customer_id,
        ABS(r.quantity) AS units_returned,
        ABS(r.line_total_usd) AS refund_usd,
        s.txn_datetime AS original_sale_datetime,
        r.txn_datetime AS return_datetime,
        s.discount AS original_discount_depth,
        TIMESTAMPDIFF(HOUR, s.txn_datetime, r.txn_datetime) / 24.0 AS days_to_return,
        p.category,
        p.sub_category,
        st.country
    FROM sales_clean_canonical r
    LEFT JOIN sales_clean_canonical s
      ON s.transaction_type = 'Sale'
     AND s.invoice_id = REPLACE(r.invoice_id, 'RET-', 'INV-')
     AND s.product_id = r.product_id
    LEFT JOIN products p ON p.product_id = r.product_id
    LEFT JOIN stores st ON st.store_id = COALESCE(s.store_id, r.store_id)
    WHERE r.transaction_type = 'Return'
),
sales_agg AS (
    SELECT
        p.category,
        p.sub_category,
        st.country,
        ROUND(COALESCE(s.discount, 0), 2) AS discount_depth,
        SUM(s.quantity) AS units_sold,
        SUM(s.line_total_usd) AS gross_sales_usd
    FROM sales_clean_canonical s
    JOIN products p ON p.product_id = s.product_id
    JOIN stores st ON st.store_id = s.store_id
    WHERE s.transaction_type = 'Sale'
    GROUP BY p.category, p.sub_category, st.country, ROUND(COALESCE(s.discount, 0), 2)
),
return_agg AS (
    SELECT
        category,
        sub_category,
        country,
        ROUND(COALESCE(original_discount_depth, 0), 2) AS discount_depth,
        SUM(units_returned) AS units_returned,
        SUM(refund_usd) AS refunds_usd,
        AVG(days_to_return) AS avg_days_to_return,
        SUM(original_sale_datetime IS NULL) AS unmatched_return_rows
    FROM matched_returns
    GROUP BY category, sub_category, country, ROUND(COALESCE(original_discount_depth, 0), 2)
)
SELECT
    a.category,
    a.sub_category,
    a.country,
    a.discount_depth,
    a.units_sold,
    COALESCE(b.units_returned, 0) AS units_returned,
    ROUND(COALESCE(b.units_returned, 0) * 100.0 / NULLIF(a.units_sold, 0), 2) AS return_rate_units_pct,
    a.gross_sales_usd,
    COALESCE(b.refunds_usd, 0) AS refunds_usd,
    ROUND(COALESCE(b.refunds_usd, 0) * 100.0 / NULLIF(a.gross_sales_usd, 0), 2) AS return_rate_value_pct,
    ROUND(b.avg_days_to_return, 2) AS avg_days_to_return,
    COALESCE(b.unmatched_return_rows, 0) AS unmatched_return_rows
FROM sales_agg a
LEFT JOIN return_agg b
  ON b.category = a.category
 AND b.sub_category = a.sub_category
 AND b.country = a.country
 AND b.discount_depth = a.discount_depth
ORDER BY return_rate_value_pct DESC, refunds_usd DESC;

-- -----------------------------------------------------------------------------
-- R3. True Q10 day-by-hour aggregation for the required heatmap.
-- Keep hour 00 for financial reconciliation; filter it only in the operational
-- staffing visual after reporting the anomaly separately.
-- -----------------------------------------------------------------------------
SELECT
    DAYOFWEEK(txn_date) AS dow_num,
    DAYNAME(txn_date) AS day_of_week,
    HOUR(txn_datetime) AS hour_of_day,
    ROUND(
        SUM(CASE WHEN transaction_type = 'Sale' THEN line_total_usd ELSE 0 END)
      - SUM(CASE WHEN transaction_type = 'Return' THEN ABS(line_total_usd) ELSE 0 END),
        2
    ) AS net_sales_usd,
    COUNT(DISTINCT CASE WHEN transaction_type = 'Sale' THEN invoice_id END) AS sale_invoices
FROM sales_clean_canonical
GROUP BY DAYOFWEEK(txn_date), DAYNAME(txn_date), HOUR(txn_datetime)
ORDER BY dow_num, hour_of_day;

-- Operational view excluding the known hour-zero refund/batch bucket.
SELECT *
FROM (
    SELECT
        DAYOFWEEK(txn_date) AS dow_num,
        DAYNAME(txn_date) AS day_of_week,
        HOUR(txn_datetime) AS hour_of_day,
        ROUND(
            SUM(CASE WHEN transaction_type = 'Sale' THEN line_total_usd ELSE 0 END)
          - SUM(CASE WHEN transaction_type = 'Return' THEN ABS(line_total_usd) ELSE 0 END),
            2
        ) AS net_sales_usd,
        COUNT(DISTINCT CASE WHEN transaction_type = 'Sale' THEN invoice_id END) AS sale_invoices
    FROM sales_clean_canonical
    WHERE HOUR(txn_datetime) BETWEEN 8 AND 20
    GROUP BY DAYOFWEEK(txn_date), DAYNAME(txn_date), HOUR(txn_datetime)
) operational_hourly
ORDER BY dow_num, hour_of_day;
