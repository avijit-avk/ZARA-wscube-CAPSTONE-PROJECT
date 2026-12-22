# Zara Global Retail Analytics - Capstone Project

End-to-end retail analytics project covering **6.4M transaction lines** across **35 stores in 7 countries** (January 2023 – March 2025) using **MySQL**, **Power BI**, **Python**, and **Generative AI**.

## Canonical Reconciliation Anchors
| Metric | Value | Notes |
|---|---|---|
| Gross Sales (USD) | `$299,201,711.57` | `Sale` lines converted at fixed FX |
| Refunds (USD) | `$16,697,307.57` | Deduplicated `Return` lines (positive) |
| Net Sales (USD) | `$282,504,404.00` | `Gross Sales - Refunds` |
| Gross Margin % | `61.27%` | `(Gross Sales - COGS) / Gross Sales` |
| Active Customers | `1,283,707` | Out of `1,643,306` registered (`78.12%`) |
| Fixed FX Rates | USD `1.00`, EUR `1.08`, GBP `1.27`, CNY `0.14` | Uniform across all four parts |

## Repository Structure
- [`zara_global_retail_analytics.sql`](zara_global_retail_analytics.sql) — Part 1 SQL queries (Q1–Q10)
- [`Zara-Global-Retail-Analytics-SQL.pptx`](Zara-Global-Retail-Analytics-SQL.pptx) — Part 1 annotated SQL presentation
- [`SQL_OUTPUTS/`](SQL_OUTPUTS/) — Exported CSV results for Q1–Q10 (`q1_store_n_country_performace.csv` … `q10e_staff_comparison.csv`)
- [`Power_Bi/`](Power_Bi/) — Part 2 dashboard report PDF and `.pbix` download link (`PBIX_DOWNLOAD.md`)
- [`Python/`](Python/) — Part 3 EDA notebooks, `profit_summary.md`, `CSVS_DOWNLOAD.md`, and [`Python/Figures/`](Python/Figures/)
- [`GEN_AI/`](GEN_AI/) — Part 4 A1–A3 docs, `prompt_log_and_reflection_addendum.md`, `general_ai_assistant.py` (Streamlit), and `store_report.py` automation + outputs (`store_alerts.csv`, `store_report.txt`, `weekly_sales_by_country.png`)
- [`DOCS/`](DOCS/) — Reconciliation, SQL query appendix, and deliverable mapping
- [`REMEDIATION_ADDENDUM/`](REMEDIATION_ADDENDUM/) — Corrected SQL (`08_corrected_queries.sql`), `data_quality_audit.py`, gap matrix, and leadership summary addendum

## Quick Start (Local)
- **Streamlit Assistant:** `streamlit run GEN_AI/general_ai_assistant.py`
- **Weekly Store Report:** `python GEN_AI/store_report.py --week 2025-03-10`
- **Data-Quality Audit:** `python REMEDIATION_ADDENDUM/data_quality_audit.py`
