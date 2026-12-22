# Parts 2-4 Deliverables Checklist & Verification Map

---

## Part 2 - Interactive Dashboard (Power BI / Tableau)
**Required File:** `.pbix` or `.twbx` + screenshots of each page with 3-4 line insights.

1. **Data Model (Star Schema):** `sales_clean_tbl` (or `sales_clean.csv`) as fact table; `products`, `stores`, `customers`, `employees`, `exchange_rates`, and `Date` as dimensions.
2. **Page Structure (6 Pages + Info/Tooltip/Drill-Through):**
   * **Page 1 - Sales Overview:** Net Sales (`$282.50M`), GM% (`61.27%`), Units Sold, Sale Invoices (`4.34M`), Basket Value, YoY Growth (2024 vs 2023), Gross-to-Net bridge, Country/Store map.
   * **Page 2 - Product & Category:** Category/Sub-Category margin & sales, Top 10 products, Size mix, Color mix, Decomposition tree (`Category -> Sub Category -> Product`).
   * **Page 3 - Discounts & Campaigns:** Discounted share, Avg discount depth, Margin given up, Campaign table vs. pre-campaign window.
   * **Page 4 - Customers:** Active (`1.28M`), Repeat rate, Avg spend, Never-bought (`21.88%`), RFM segment shares, Cohort retention heatmap, Age/Gender breakdown.
   * **Page 5 - Returns:** Refunds (`$16.70M`), Return rate (units & value), Avg days to return, Sub-category/Country/Discount-depth breakdown.
   * **Page 6 - Stores & Staff:** Store ranking table, Day × Hour heatmap (excluding hour `0`), Payment-method mix by country, Associate leaderboard, `stores.csv` vs `employees.csv` staffing offset (`-3`).
   * **Info Page:** Metric definitions, fixed FX rates, and data-cleaning governance notes.

---

## Part 3 - Python EDA & Feature Pipeline
**Status:** All notebooks regenerated with dynamic root resolution (`ZARA_CAPSTONE_ROOT` / `CAPSTONE_ROOT`) and explicit reconciliation assertions.

* `build_customer_summary.ipynb` - Loads `EXCEL/transactions.csv`, deduplicates exact lines, converts USD at fixed FX, logs memory usage, exports `sales_clean.csv` & `customer_summary.csv`, runs reconciliation assertions.
* `01_eda_overview_and_reconciliation.ipynb` - Shape/null inventory, numeric percentiles, horizontal log-scale skew chart (`01_mean_vs_median_skew.png`), Q6 correlation heatmap (`01_q6_correlation_heatmap.png`), Gross-to-Net & GM% assertions.
* `02_returns_and_pricing_eda.ipynb` - `weighted_unit_ret_pct`, discount-tier refund/return chart (`q6_discount_depth_analysis.png`), top-10 sub-categories (`q6_top10_subcategories_refunds.png`), country return-lag/share (`q6_country_return_lag_and_refunds.png`).
* `03_customers_rfm_and_cohorts.ipynb` - RFM & never-bought overview (`q7_q8_customers_rfm_overview.png`), cohort retention heatmap (`q9_cohort_retention_heatmap.png`), H4 age vs. spend correlation (`q7_q8_customer_correlation_heatmap.png`).
* `04_stores_associates_and_timing.ipynb` - Active-hour (`08:00–20:00`, excluding hour `0` `-$16.70M`) & day × hour heatmap (`q10a_q10b_timing_patterns.png`), top-10 associates & `q10e` `-3` offset check (`q10d_q10e_associates_and_staffing.png`).
* **One-Page Profit Driver Summary:** Ensure 5 strongest profit drivers are backed by exact numbers before final packaging.

---

## Part 4 - Generative AI & Automation
* `store_report.py` - Automated weekly store-performance alert script generating structured outputs under `GENAI_OUTPUTS/`.
* `zara_ai_assistant.py` - Interactive merchandising brief / Q&A assistant.
* **Prompt Log (A1–A3):** Document prompt iterations (before/after A1 merchandising brief, A2 multilingual product description check, A3 corrected SQL review).
* **Reflection Note:** Half-page summary covering where GenAI accelerated drafting, where human verification was mandatory (FX rates, `hour == 0` exclusion, `-3` staffing offset), and failure modes caught.
