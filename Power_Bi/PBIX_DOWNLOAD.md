# Power BI Deliverable — Zara Global Retail Analytics (Part 2)

Because `Zara_Global_Retail_Analytics.pbix` exceeds GitHub's 25 MB browser upload limit, the interactive workbook is hosted on OneDrive and paired with the annotated report in this folder.

## OneDrive Link
* **File:** `Zara_Global_Retail_Analytics.pbix`
* **Download / View:** [Paste your OneDrive share link here](https://1drv.ms/u/c/45302552de16fd12/IQA4wpqQbVI6RpIm0ezM3d-bAfpP0_SjV2E7A31JQ4O8rdo?e=UTWwwn)
* **Access Note:** Confirm sharing is set to **Anyone with the link can view** before submitting or sharing.

## Included in This Folder (`power_bi/`)
* `PBIX_DOWNLOAD.md` (this pointer file)
* `Zara_PowerBI_Dashboard_Report.pdf` (exported from `Zara_PowerBI_Dashboard_Report_Template.docx` with all 6 page screenshots and 3–4 bullet insights per page)

## Reconciliation & Model Notes
* **Data Scope:** Jan 1, 2023 – Mar 18, 2025 | 35 stores | 7 countries | 6,415,456 clean transaction lines
* **Canonical Anchors:** Gross Sales `$299.20M` | Refunds `$16.70M` | Net Sales `$282.50M` | Gross Margin `61.27%`
* **Fixed FX Rates:** USD `1.00` | EUR `1.08` | GBP `1.27` | CNY `0.14`
* **Model Caveats:** `discounts` remains disconnected to avoid many-to-many ambiguity; `stores.csv` vs. `employees.csv` carries the documented `-3` offset; `2023-Q1` cohort retention reflects the dataset start baseline.
