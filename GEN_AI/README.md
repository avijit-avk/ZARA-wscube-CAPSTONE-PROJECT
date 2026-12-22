# Zara Global Retail Analytics - Part 4 AI Assistant Log & Guardrails

## Scope & Governance
- **Canonical Anchors:** Net Sales `$282.50M` | Gross Margin `61.27%` (Spec) | Active Buyers `1,283,707`
- **FX Basis:** USD `1.00`, EUR `1.08`, GBP `1.27`, CNY `0.14`
- **PII Check:** No customer names, emails, phone numbers, or DOBs included.

## Assistant Workflow Summary
| Task | Primary Use | Key Failure / Hallucination Caught | Verification Action |
|---|---|---|---|
| A1 (Merchandising Brief) | Draft buying/risk framing | `LIMIT 5` slice only covered `0.00` discount | Cross-checked against SQL Result Grid & `A1_top5_subcategories.csv` |
| A2 (Catalog Audit) | Multilingual mismatch scan | PT-to-EN/ES leaks & terminology over-flags | Spot-checked against source strings & `A2_products_20_sample.csv` |
| A3 (Text-to-SQL) | CTE & `LEFT JOIN LATERAL` scaffolding | Invented `transaction_dt`/`transaction_id`; inverted `NTILE(5)`; missed `ABS()` | Verified DDL columns, fixed `NTILE(5)` order, attached Q1/Q6/Q8 grids |
| Cross-Part Check | Reconciliation | Earlier RFM/Spain drafts diverged from SQL | Confirmed `1,283,707` buyers, `1.98×` weekend ratio, `-3` Q10E offset |

## Final Reflection
- **Where AI helped:** Rapid drafting, schema-critique checklists, and summarizing multi-table findings.
- **Guardrails kept:** Never execute unverified SQL, always reconcile totals before publishing, and keep caveats explicit.
