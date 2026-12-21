# SQL Query Appendix — Zara Global Retail Analytics (Part 1)

**Master SQL File (Locked Submission):** `zara_global_retail_analytics.sql`  
**Scope:** Jan 1, 2023 – Mar 18, 2025 | 35 stores | 7 countries | 6,415,456 clean transaction lines  
**Fixed FX Rates:** USD = 1.00 | EUR = 1.08 | GBP = 1.27 | CNY = 0.14  

---

## Core Data Engineering & Staging
* **Section 1 (`exchange_rates`):** Creates and populates the fixed FX lookup table joined on `currency`.
* **Section 2 (`transactions_raw`):** Loads raw `transactions.csv` via `LOAD DATA LOCAL INFILE` with UTF-8 normalization and multi-format `STR_TO_DATE` parsing into `txn_datetime`.
* **Section 3 (Indexes):** Adds indexes on `customer_id`, `product_id`, `store_id`, and `txn_datetime`.
* **Section 4–5 (`sales_clean_tbl` & `sales_clean` view):** Deduplicates duplicate `Return` rows using `ROW_NUMBER()`, applies fixed FX conversion to create `line_total_usd`, and materializes `sales_clean_tbl` for downstream BI/Python speed.
* **Section 6 (Dimensions):** Loads and normalizes `stores`, `employees`, `products`, `customers`, and `discounts` (resolving non-ASCII country/city/store names to English).
* **Section 7 (DQ Checks):** Orphan foreign-key checks (`[DQ-1]`), null/missing key checks (`[DQ-2]`), and currency-level USD reconciliation (`[DQ-3]`).

---

## Analytical Queries (Q1–Q10A–E)

| Question | SQL Section / Output CSV | SQL Method | Key Business Insight / Verification Focus |
| :--- | :--- | :--- | :--- |
| **Q1** | `q1_store_n_country_performance.csv` | `CTE`, `RANK()`, `FIRST_VALUE()` | Ranks all 35 stores within each of the 7 countries; reconciles baseline Net Sales (`$282.50M`) and Gross Margin (`61.27%`). |
| **Q2** | `q2_sales_trend_n_seasonality.csv` | `LAG(12)`, `RANK()` | Monthly Net Sales (2023 vs. 2024), YoY growth %, peak/trough seasonality, and December discounted share of gross sales. |
| **Q3** | `q3_discount_depth_n_margin.csv` | `LAG()`, `FIRST_VALUE()` | Margin erosion ladder by `discount_depth` (step pts lost vs. prior tier and cumulative pts lost vs. `0.00` full price). |
| **Q4** | `q4_campaign_performance.csv` | Range `INNER JOIN` (`DATE_SUB`) | Compares 2023–2024 campaign periods (including store-wide promos) against equal-length pre-campaign windows. |
| **Q5A** | `q5A_category_n_sub_category_performance.csv` | `SUM() OVER ()` | Category and sub-category Net Sales, units sold, Gross Margin %, and share of total Net Sales. |
| **Q5B** | `q5B_top5_products_per_category.csv` | `ROW_NUMBER()` | Top 5 products per Category by Net Sales with English-normalized product descriptions. |
| **Q6** | `q6_returns.csv` | `LEFT JOIN LATERAL`, `TIMESTAMPDIFF` | Unit & value return rates by category, sub-category, country, and discount depth. Full-price (`0.00`) accounts for `85.77%` (`$14.32M`) of `$16.70M` total refunds. |
| **Q7** | `q7_demographics.csv` | `HAVING`, `LEFT JOIN` | Registered (`1,643,306`) vs. Active (`1,283,707`, `78.12%`) vs. Repeat vs. Never-Bought (`359,599`, `21.88%`) by country & gender. Spain lags with `38.13%` never-bought and `62.82%` repeat rate. |
| **Q8** | `q8_rfm_segments.csv` | `NTILE(5)`, `CASE` | 6 RFM segments as of Mar 18, 2025. Champions (`19.47%` of active buyers) drive `41.37%` (`$116.87M`) of Net Sales; Champions + Loyal = `59.51%`. |
| **Q9** | `q9_cohort_retention.csv` | Self-join / Cohort index | Quarterly retention matrix. Note: `2023-Q1` is an inflated baseline because dataset tracking starts Jan 1, 2023 (mixing existing and new buyers). |
| **Q10A** | `q10a_day_of_week.csv` | `DAYOFWEEK()`, `DAYNAME()` | Net sales and sale invoices by day of week. |
| **Q10B** | `q10b_hourly.csv` | `HOUR(txn_datetime)` | Net sales by hour of day. **Exclude `hour_of_day == 0`** (`-$16.70M` refund/batch bucket) from active-hour charts; active hours (`08:00–20:00`) peak at `16:00` (`$35.85M`). |
| **Q10C** | `q10c_payment_mix.csv` | `SUM() OVER (PARTITION BY country)` | Payment-method share of country Net Sales. |
| **Q10D** | `q10d_associates.csv` | `DENSE_RANK()` | Sales Associate Net Sales, invoices, and basket value ranked within each store. |
| **Q10E** | `q10e_staff_comparison.csv` | `LEFT JOIN`, `COUNT(DISTINCT)` | Compares `stores.csv` (`num_employees`) vs. `employees.csv` (`total_staff`). Shows a uniform `-3` offset across all 35 stores. |
