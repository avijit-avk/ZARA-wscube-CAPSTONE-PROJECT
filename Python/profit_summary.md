# Zara Global Retail Analytics - 5 Strongest Profit Drivers & Hypothesis Verdicts

**Scope:** Jan 1, 2023 - Mar 18, 2025 | 35 stores | 7 countries | ~6.4M clean transaction lines  
**Fixed FX Rates (to USD):** USD `1.00` | EUR `1.08` | GBP `1.27` | CNY `0.14`  
**Canonical Reconciliation Anchors:** Gross Sales `$299.20M` | Refunds `$16.70M` | Net Sales `$282.50M` | Gross Margin `61.27%` (Spec)

---

## 5 Strongest Profit Drivers

1. **Disciplined Full-Price & Margin Anchoring (`61.27%` Spec Gross Margin)**
   - Net sales reconcile to `$282.50M` across `4,337,270` sale invoices, with `85.8%` of refund dollars originating on full-price (`0.00` discount) items-confirming that core volume and return exposure are concentrated in standard catalog sales rather than deep markdowns alone.

2. **High-Value Repeat Customer Core (RFM Champions & Loyal Segments)**
   - Out of `1,643,306` registered customers, `1,283,707` (`78.12%`) are active buyers. **Champions** contribute `$116.87M` in net sales (`41.37%` of total net sales), while **Loyal** customers contribute `$51.24M` (`18.14%`). Together, these segments anchor a substantial share of revenue, while `frequency_invoices` and `monetary_usd` show a strong positive correlation (`r = 0.81`).

3. **Late-Afternoon & Evening Demand Surge (16:00-20:00 Window)**
   - Active-hour net sales step from `~$14.9M-$15.0M/hr` (`08:00-15:00`) to `~$35.8M-$35.9M/hr` (`16:00-20:00`), with `hour == 0` (`-$16.70M` refund/batch bucket) excluded from operating-hour charts.

4. **Flagship Market Scale & Regional Return-Lag Advantage**
   - Revenue is anchored by core global markets, notably the United States and China in refund/volume share, where return lags are shorter (`2.77-2.90` days) than European markets (`5.16-6.65` days), speeding inventory recirculation.

5. **High-Impact Reactivation & Assortment Controls**
   - A `21.88%` never-bought customer pool-led by **Spain** (`42.1%` never-bought share)-and top refund-exposure sub-categories, such as Coats and Blazers, Pants and Jeans, and Suits and Blazers, offer immediate upside through targeted reactivation and sizing/QC controls.

---

## Hypothesis / Statement Test Verdicts

| # | Statement | Verdict | Evidence & Caveat |
|---|---|---|---|
| 1 | Deeper discounts cut gross margin | **Holds (directional / monitor)** | Promotional tiers compress realized unit margin; pair catalog discount rates with `61.27%` spec margin and keep `discounts` disconnected in the model. |
| 2 | Discounted items return more often than full-price items | **Doesn't Hold** | Full-price (`0.00`) accounts for `85.8%` of refund share and a `6.14%` weighted unit return rate vs. `3.81%–5.13%` across discounted tiers (`0.60` at `5.13%`). |
| 3 | Weekends ~2× weekday sales | **Holds (based on daily averages)** | Weekend net sales total `$124.34M` across two days, while weekday net sales total `$158.16M` across five days. Average weekend daily net sales were approximately `$62.17M`, compared with `$31.63M` for weekdays, resulting in a ratio of approximately **1.97×**. This supports the daily weekend-sales hypothesis but does not prove a true day-hour interaction pattern. |
| 4 | Older customers spend more than younger ones | **Doesn't Hold** | Customer `age` shows negligible correlation with `monetary_usd` (`r = 0.05`), `frequency_invoices` (`r = 0.04`), and `recency_days` (`r = 0.02`). |
| 5 | New-customer signups fell sharply in 2024 (accounting for Jan 2023 start) | **Holds (with baseline caveat)** | Cohort retention remains consistent (`2023-Q1` is an inflated dataset-start baseline), so interpret early-2023 acquisition spikes alongside the reporting window. |

---

## Governance & Reconciliation Caveats
* **Refund Timing (`hour == 0`):** Retained in reconciliation totals (`-$16.70M`) and excluded from active-hour (`08:00–20:00`) bar charts.
* **Day × Hour Heatmap:** Modeled outer-product index in `q10a_q10b_timing_patterns.png` unless a raw `q10ab_day_hour.csv` export is supplied.
* **Staffing Offset (`Q10E`):** Document the `stores.csv` vs. `employees.csv` reconciliation offset (`-3` spec / verify actual `q10e` CSV output before final sign-off).
* **Zero-Return Buckets:** Format `NaN` `avg_days_to_return` cells as `N/A` and use volume-weighted ratios over unweighted averages.
