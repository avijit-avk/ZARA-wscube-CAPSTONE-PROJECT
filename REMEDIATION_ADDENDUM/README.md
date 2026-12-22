# Zara Global Retail Analytics — Remediation Addendum

This folder contains separate remediation files. Existing project files were not modified.

## What is already present in the original folder

The local Capstone folder already contains the previously missing core artifacts:

- `DOCS\Zara-Global-Retail-Analytics-SQL.pptx`
- `PowerBi\Zara_Global_Retail_Analytics.pbix`
- `PYTHON\sales_clean.csv`
- `PYTHON\customer_summary.csv`

## Files added here

- `SQL\08_corrected_queries.sql` — canonical duplicate handling, exact return matching, and true day-by-hour aggregation.
- `PYTHON\store_report.py` — required weekly store alert automation using Pandas, NumPy, Matplotlib, and Python standard-library modules.
- `PYTHON\run_store_report.ps1` — Windows launcher for the automation script.
- `DATA_QUALITY\data_quality_audit.py` — complete column-level audit across all six source CSVs, including data type, null count, null percentage, and unique count.
- `DATA_QUALITY\run_audit.ps1` — Windows launcher for the audit script.
- `REPORTS\leadership_summary_addendum.md` — final leadership recommendations and governance caveats.
- `AI\prompt_log_and_reflection_addendum.md` — prompt-log and human-verification checklist for Part 4.
- `submission_gap_matrix.md` — final status of the objective against the local folder.

## Important execution note

The scripts are intentionally separate from the original files. Run them from this folder after confirming that the source CSVs are available under `..\EXCEL` and `..\PYTHON`.

The weekly report script writes its outputs under `REMEDIATION_ADDENDUM\PYTHON\outputs`. The data-quality audit writes its outputs under `REMEDIATION_ADDENDUM\DATA_QUALITY\outputs`.

No customer names, email addresses, telephone numbers, or dates of birth are sent to an AI service by these scripts.
