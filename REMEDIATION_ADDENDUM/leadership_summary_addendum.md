# Zara Global Retail Analytics — Leadership Summary Addendum

## Executive position

The current local project reconciles to gross sales of **$299.20M**, refunds of **$16.70M**, and net sales of **$282.50M** across the reporting window from 1 January 2023 to 18 March 2025. The fixed exchange-rate basis is USD 1.00, EUR 1.08, GBP 1.27, and CNY 0.14. The canonical gross-margin figure documented by the project is **61.27%**.

These figures should be treated as the cross-part anchors. The existing summaries contain conflicting Champion/Loyal segment amounts and conflicting weekend verdicts, so those two claims should not be presented as final until the SQL output, Python output, and PBIX are reconciled after applying one canonical cleaning and RFM definition.

## Five decision areas

### 1. Protect full-price margin while measuring return exposure

Full-price lines are responsible for the majority of refund dollars in the existing analysis, while deeper discount tiers reduce gross-margin percentage. The commercial action is not to eliminate discounts; it is to require campaign decisions to show incremental units, net sales, gross margin percentage, refund rate, and pre-period comparison together. The corrected campaign and return queries in this addendum should become the source for the final recommendation.

### 2. Prioritize active and repeat customer value

The project reports **1,283,707 active buyers** out of **1,643,306 registered customers**, leaving **359,599 accounts**, or **21.88%**, without a recorded purchase. Reactivation should be segmented by country, gender, age band, and RFM segment. Broad discounting should be avoided until the RFM and return-rate outputs are reconciled, because a low-margin incentive may be unnecessary for high-value customers.

### 3. Treat returns as a product and process issue

Refunds total **$16.70M**. The corrected Q6 logic matches the `RET-` return invoice to the corresponding `INV-` sale invoice using the same normalized suffix and Product ID. This is more defensible than selecting the nearest previous purchase of the same product. Product, subcategory, country, original discount depth, and days-to-return should be monitored together.

### 4. Staff to the actual day-hour demand pattern

The repository currently has only separate day-of-week and hourly outputs, and the existing figure documents an outer-product heatmap. The corrected SQL creates a true day-by-hour dataset. Operational staffing should use hours 08:00–20:00 and treat the hour-zero refund/batch bucket as a financial reconciliation item rather than a customer-demand signal.

### 5. Resolve the staffing master-data mismatch

The project documents a uniform **-3 difference** between `stores.csv` employee counts and `employees.csv` row counts. This should be classified as a master-data reconciliation issue, not interpreted as a store-performance result. The final report should show the mismatch and recommend confirming whether the store-level count includes non-sales staff or a different staffing snapshot.

## Recommended management actions

1. Require every discount campaign review to include gross margin percentage, refund rate, and a same-length pre-period comparison.
2. Use the no-purchase population for controlled reactivation tests by country and customer segment rather than a single global offer.
3. Direct sizing, quality, and product-detail reviews to the subcategories with the highest return-rate and refund-dollar exposure after corrected Q6 matching.
4. Use the new day-by-hour output for staffing and keep the hour-zero anomaly separately labelled.
5. Reconcile employee-count definitions before using sales-per-associate as a performance target.
6. Keep AI-generated merchandising or manager alerts grounded in aggregated tables only; a human must verify FX, duplicate handling, return linkage, campaign scope, and every published number.

## Final governance note

Before submission, refresh the corrected SQL outputs and run the two remediation scripts. Then compare the resulting totals with the canonical anchors above. Any difference must be explained in the reconciliation document rather than silently overwritten.
