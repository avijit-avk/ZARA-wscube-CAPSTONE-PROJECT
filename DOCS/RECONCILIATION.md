# Reconciliation & Governance Addendum — Zara Global Retail Analytics

This document reconciles the locked Part 1 submission (`zara_global_retail_analytics.sql` and the 10-slide PPT deck) with verified outputs in Parts 2–4 (Power BI, Python EDA, and GenAI automation).

---

## 1. Canonical Reconciliation Anchors (All Parts)

| Metric | Canonical Value | Formula / Governance Rule |
| :--- | :--- | :--- |
| **Gross Sales (USD)** | `$299,201,711.57` (`$299.20M`) | Sum of `line_total_usd` where `transaction_type = 'Sale'` |
| **Refunds (USD)** | `$16,697,307.57` (`$16.70M`) | Sum of `ABS(line_total_usd)` on deduplicated `Return` lines |
| **Net Sales (USD)** | `$282,504,404.00` (`$282.50M`) | `Gross Sales - Refunds` |
| **Cost of Goods Sold (COGS)** | `$115,887,436.43` | Sum of `quantity * production_cost` on `Sale` lines |
| **Gross Margin %** | `61.27%` | `(Gross Sales - COGS) / Gross Sales` |
| **Sale Invoices** | `4,337,270` | Distinct `invoice_id` on `Sale` lines |
| **Clean Transaction Lines** | `6,415,456` | `6,077,200` Sale rows + `338,256` Return rows (0 duplicates) |
| **Active Customers** | `1,283,707` | Out of `1,643,306` registered (`78.12%` activation; `21.88%` never bought) |
| **Fixed FX Rates** | USD `1.00`, EUR `1.08`, GBP `1.27`, CNY `0.14` | Applied uniformly across SQL, Power BI, Python, and GenAI |

---

## 2. Documented Discrepancies & Clarifications (No Data Corruption)

### A. Q10E Headcount Offset Wording
* **SQL Calculation (`zara_global_retail_analytics.sql`):** Computes `stores.num_employees - employees_csv_total_staff`, which yields a **uniform `-3` offset** across all 35 stores.
* **PPT Wording Note:** The governance slide notes *"4 non-sales staff per store"*. This reflects a wording difference in the slide text rather than a data error in the underlying tables. Use the exact SQL formula (`-3` uniform offset) in all downstream documentation.

### B. Q6 Return-Lag Ranges
* **SQL Method:** Uses `LEFT JOIN LATERAL` on `sales_clean_tbl` matching `(customer_id, product_id, txn_datetime <= return_dt)` and computing `TIMESTAMPDIFF(HOUR, sale_dt, r.txn_datetime) / 24.0`.
* **Grouping Difference:** Different summary views report slightly different country ranges (e.g., Europe `5.16–6.65` days vs. `~6.5–7.8` days; US/China `2.77–2.90` days vs. `3.38–3.64` days) depending on whether averages are unweighted across sub-category rows or weighted by return events.
* **Zero-Return Rows:** 5 rows at `0.60` discount depth have `0` returns, leaving `avg_days_to_return = NULL/NaN` (intentionally un-imputed).

### C. Q3 Discount-Tier Slide Labels
* **PPT Slide 3:** Displays schema-like placeholder labels (`sales_line`, `gross_sales_usd`, `gross_margin_pct`) in the tier ladder table. Exact numeric values live in `SQL_OUTPUTS/q3_discount_depth_n_margin.csv`.

### D. `hour_of_day == 0` Anomaly (Q10B)
* Transactions timestamped at `00:00:00` hold the **`-$16.70M` refund/batch bucket**. It is retained for financial reconciliation to `$282.50M` Net Sales, and **excluded** from active-hour (`08:00–20:00`) operational charts.

### E. Q9 `2023-Q1` Cohort Baseline
* `2023-Q1` appears artificially large relative to later cohorts because dataset history begins on `2023-01-01`, capturing existing/repeat buyers making their first *recorded* purchase alongside genuinely new buyers.
