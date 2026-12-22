# Zara Global Retail Analytics — End-to-End Capstone Project

An end-to-end retail analytics capstone covering **SQL data modeling & exploration**, **Power BI dashboarding**, **Python EDA & statistical hypothesis testing**, and **GenAI-assisted merchandising, catalog QA, Text-to-SQL verification, and a local Streamlit AI assistant**.

---

## Executive Summary & Canonical Benchmarks

- **Scope:** Jan 1, 2023 – Mar 18, 2025 | **35 stores** | **7 countries** | ~6.4M clean transaction lines
- **Fixed FX Basis (to USD):** `USD = 1.00` | `EUR = 1.08` | `GBP = 1.27` | `CNY = 0.14`
- **Reconciliation Anchors:**
  - **Gross Sales:** `$299.20M`
  - **Refunds:** `$16.70M`
  - **Net Sales:** `$282.50M` (`$282,504,404.00`) across `4,337,270` sale invoices
  - **Gross Margin (Spec):** `61.27%`
  - **Active Buyers (Q8 RFM):** `1,283,707` (out of `1,643,306` registered accounts)
- **Key Verified Findings:**
  - **RFM Core:** *Champions* (`$116.87M`, `41.37%` share) and *Loyal* (`$51.24M`, `18.14%` share) generate **`59.51%`** of net sales from `33.15%` of active buyers.
  - **Weekend Lift (Hypothesis #3 — Holds):** Weekend average net sales (`$62.17M` across Sat/Sun) are **`1.98×`** the Mon–Fri weekday average (`$31.37M`).
  - **Full-Price Return Exposure (Hypothesis #2 — Doesn't Hold):** Full-price (`0.00` discount) items drive **`85.77%`** (`$14.32M`) of refund dollars (`6.14%` weighted unit return rate vs. `3.81%–5.13%` on discounted tiers).
  - **Peak Operating Window:** Active-hour net sales surge from `~$14.9M–$15.0M/hr` (`08:00–15:00`) to `~$35.8M–$35.9M/hr` (`16:00–20:00`).
  - **Staffing Offset (Q10E):** Verified uniform **`-3`** offset across all 35 stores (`stores.csv` `num_employees` minus `employees.csv` `total_staff`).

---

## Repository Structure

```text
ZARA-wscube-CAPSTONE-PROJECT/
├── README.md
├── zara_global_retail_analytics.sql
├── DOCS/
│   ├── PARTS_2_TO_4_DELIVERABLES.md
│   ├── RECONCILIATION.md
│   └── SQL_QUERY_APPENDIX.md
├── SQL_OUTPUTS/
│   ├── q1_store_n_country_performace.csv
│   ├── q2_sales_trend_n_seasonality.csv
│   ├── q3_discount_depth_n_margin.csv
│   ├── q4_campaign_performance_23_24.csv
│   ├── q5A_category_n_sub_category_performance.csv
│   ├── q5B_top_5_products_per_category_by_net_sales.csv
│   ├── q6_returns.csv
│   ├── q7_demographics.csv
│   ├── q8_rfm_segments.csv
│   ├── q9_cohort_retention.csv
│   ├── q10a_day_of_week.csv
│   ├── q10b_hourly.csv
│   ├── q10c_payment_mix.csv
│   ├── q10d_associates.csv
│   └── q10e_staff_comparison.csv
├── Power_Bi/
│   ├── PBIX_DOWNLOAD.md
│   └── Zara_PowerBI_Dashboard_Report.pdf
├── Python/
│   ├── 01_eda_overview_and_reconciliation.ipynb
│   ├── 02_returns_and_pricing_eda.ipynb
│   ├── 03_customers_rfm_and_cohorts.ipynb
│   ├── 04_stores_associates_and_timing.ipynb
│   ├── build_customer_summary.ipynb
│   ├── profit_summary.md
│   └── Figures/
│       ├── 01_mean_vs_median_skew.png
│       ├── 01_q6_correlation_heatmap.png
│       ├── q6_country_return_lag_and_refunds.png
│       ├── q6_discount_depth_analysis.png
│       ├── q6_top10_subcategories_refunds.png
│       ├── q7_q8_customer_correlation_heatmap.png
│       ├── q7_q8_customers_rfm_overview.png
│       ├── q9_cohort_retention_heatmap.png
│       ├── q10a_q10b_timing_patterns.png
│       └── q10d_q10e_associates_and_staffing.png
└── GEN_AI/
    ├── README.md
    ├── A1_top5_subcategories.csv
    ├── A2_products_20_sample.csv
    ├── Zara_Part4_A1_Merchandising_Brief.docx
    ├── Zara_Part4_A2_Product_Description_Audit.docx
    ├── Zara_Part4_A3_Text_to_SQL_Verification.docx
    └── general_ai_assistant.py
