# Part 4 — Prompt Log and Reflection Addendum

This addendum complements the existing A1, A2, and A3 documents. It records the controls that should be visible in the final submission.

| Task | Version | Technique | Required input | Verification before publication |
|---|---|---|---|---|
| A1 merchandising brief | v1 | Zero-shot | Five largest subcategories only | Check for generic advice and invented numbers. |
| A1 merchandising brief | v2 | Role plus context | Metric definitions and aggregated sales, margin, return-rate tables | Check every number against SQL output. |
| A1 merchandising brief | v3 | Few-shot plus structured output | Two worked examples and fixed fields for recommendation, evidence, and risk | Reject any evidence not present in the supplied table. |
| A2 product translation audit | v1 | Structured classification | 20 products, English description, and translated descriptions | Spot-check flags against source strings or a second reviewer. |
| A3 text-to-SQL | v1 | Schema-constrained generation | Table schema, FX table, and metric definitions | Execute only after checking invoice/return keys, FX conversion, and RFM direction. |
| A3 text-to-SQL | v2 | Corrective refinement | Errors found in v1 | Re-run all three questions and compare row counts and totals. |
| Weekly store alert | v1 | Template from best A1 prompt | Aggregated weekly store summary only | Confirm threshold logic and that no personal customer fields are present. |

## Reflection

Generative AI is appropriate for drafting merchandising language, translating quantitative findings into manager-ready notes, and producing candidate SQL. It is not the system of record. The analyst must verify fixed FX rates, duplicate removal, sign handling for refunds, normalized return invoice matching, campaign scope, RFM score direction, and the hour-zero operational anomaly.

The weekly automation created in `PYTHON\store_report.py` intentionally sends no customer names, email addresses, telephone numbers, or dates of birth to an AI tool. Its prompt is built from store-level aggregates and flagged thresholds only. Any AI response should be stored beside the generated summary and checked against the source CSV before distribution.
