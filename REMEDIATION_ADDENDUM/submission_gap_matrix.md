# Submission Gap Matrix

| Objective area | Local status before addendum | Remediation status |
|---|---|---|
| SQL file and 10 analytical questions | Present under `SQL\` | Existing files preserved; corrected Q6 and Q10 are in `SQL\08_corrected_queries.sql`. |
| SQL annotated PPT | Present as `DOCS\Zara-Global-Retail-Analytics-SQL.pptx` | No replacement created. Validate that it contains final outputs and no placeholders. |
| Power BI PBIX | Present as `PowerBi\Zara_Global_Retail_Analytics.pbix` | No replacement created. Keep the PBIX and external-link note together. |
| Power BI screenshots | Present as PDF | Existing PDF should be checked for template instruction text before submission. |
| Clean transaction export | Present as `PYTHON\sales_clean.csv` | No original file changed. Canonical SQL cleaning is supplied separately. |
| Customer summary export | Present as `PYTHON\customer_summary.csv` | RFM definitions still need cross-part reconciliation. |
| Complete column-level data-quality audit | Not clearly present as a final table | `DATA_QUALITY\data_quality_audit.py` and `run_audit.ps1` added. |
| Foreign-key validation | Partial checks exist in SQL | Audit script adds a CSV output for the four transaction dimension keys. |
| True day-by-hour dataset | Missing; current figure documents an outer-product workaround | Correct SQL query added in `SQL\08_corrected_queries.sql`. |
| Exact return-to-sale matching | Current query uses nearest prior sale | Corrected normalized invoice + Product ID match added in `SQL\08_corrected_queries.sql`. |
| Weekly Python automation | Missing from the local deliverable set | `PYTHON\store_report.py` and `run_store_report.ps1` added. |
| Automation outputs | Must be generated after running the script | Script writes `store_alerts.csv`, `store_report.txt`, and `weekly_sales_by_country.png` under `PYTHON\outputs`. |
| Prompt log and AI reflection | Existing documents cover the tasks but the final log is not obvious as a standalone artifact | Addendum created under `AI\prompt_log_and_reflection_addendum.md`. |
| Final leadership summary | Existing one-page summary has conflicting claims | Addendum created under `REPORTS\leadership_summary_addendum.md`; it deliberately flags figures that require reconciliation. |

## Final run order

1. Run the corrected SQL and export the corrected Q6 and Q10 results.
2. Run `DATA_QUALITY\run_audit.ps1`.
3. Run `PYTHON\run_store_report.ps1`.
4. Compare all totals with the canonical reconciliation anchors.
5. Refresh the PPT/PBIX screenshots and remove any template instruction text.
6. Submit the original deliverables together with this addendum folder.
