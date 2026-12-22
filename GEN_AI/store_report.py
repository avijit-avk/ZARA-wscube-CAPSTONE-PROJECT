r"""Zara weekly store-performance report.

Additive remediation artifact; it does not edit the original project files.

Inputs:
  ..\PYTHON\sales_clean.csv
  ..\EXCEL\stores.csv

Outputs under .\outputs:
  store_alerts.csv
  store_report.txt
  weekly_sales_by_country.png

The report week is controlled by REPORT_WEEK below. Set it to a Monday date.
"""
from __future__ import annotations

from pathlib import Path
from datetime import date, timedelta
import argparse
import textwrap

import numpy as np
import pandas as pd
import matplotlib.pyplot as plt

REPORT_WEEK = "2025-03-10"  # Monday; change this for another report week.
SALES_DROP_THRESHOLD = -0.10
RETURN_RATE_THRESHOLD = 0.07
CHUNK_SIZE = 250_000


def project_root() -> Path:
    return Path(__file__).resolve().parents[2]


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser()
    p.add_argument("--root", type=Path, default=project_root())
    p.add_argument("--week", default=REPORT_WEEK, help="Monday in YYYY-MM-DD format")
    return p.parse_args()


def read_clean_sales(path: Path) -> pd.DataFrame:
    usecols = [
        "Invoice ID", "Customer ID", "Product ID", "Quantity", "Date",
        "Line Total", "Store ID", "Currency", "Transaction Type", "line_total_usd"
    ]
    dtypes = {
        "Invoice ID": "string", "Customer ID": "Int64", "Product ID": "Int64",
        "Quantity": "float64", "Line Total": "float64", "Store ID": "Int64",
        "Currency": "category", "Transaction Type": "category",
        "line_total_usd": "float64",
    }
    frames = []
    for chunk in pd.read_csv(path, usecols=usecols, dtype=dtypes, parse_dates=["Date"], chunksize=CHUNK_SIZE):
        chunk["txn_date"] = chunk["Date"].dt.normalize()
        frames.append(chunk)
    if not frames:
        raise ValueError(f"No rows loaded from {path}")
    df = pd.concat(frames, ignore_index=True)
    df = df.drop_duplicates().copy()
    return df


def build_weekly_summary(df: pd.DataFrame, stores: pd.DataFrame, report_monday: pd.Timestamp) -> pd.DataFrame:
    report_sunday = report_monday + pd.Timedelta(days=6)
    prior_monday = report_monday - pd.Timedelta(days=364)
    prior_sunday = prior_monday + pd.Timedelta(days=6)

    sales = df[df["Transaction Type"].eq("Sale")].copy()
    returns = df[df["Transaction Type"].eq("Return")].copy()
    sales["gross_sales_usd"] = sales["line_total_usd"]
    returns["refunds_usd"] = returns["line_total_usd"].abs()

    current = sales[sales["txn_date"].between(report_monday, report_sunday)].groupby("Store ID").agg(
        current_gross_sales_usd=("gross_sales_usd", "sum"),
        current_sale_invoices=("Invoice ID", "nunique"),
    )
    current_refunds = returns[returns["txn_date"].between(report_monday, report_sunday)].groupby("Store ID").agg(
        current_refunds_usd=("refunds_usd", "sum"),
        current_return_units=("Quantity", "sum"),
    )
    prior = sales[sales["txn_date"].between(prior_monday, prior_sunday)].groupby("Store ID").agg(
        prior_gross_sales_usd=("gross_sales_usd", "sum"),
    )
    prior_refunds = returns[returns["txn_date"].between(prior_monday, prior_sunday)].groupby("Store ID").agg(
        prior_refunds_usd=("refunds_usd", "sum"),
    )

    out = stores[["Store ID", "Country", "City", "Store Name"]].drop_duplicates().set_index("Store ID")
    out = out.join([current, current_refunds, prior, prior_refunds]).fillna(0)
    out["net_sales_usd"] = out["current_gross_sales_usd"] - out["current_refunds_usd"]
    out["prior_net_sales_usd"] = out["prior_gross_sales_usd"] - out["prior_refunds_usd"]
    out["sales_change_vs_prior_year_pct"] = np.where(
        out["prior_net_sales_usd"].ne(0),
        out["net_sales_usd"] / out["prior_net_sales_usd"] - 1,
        np.nan,
    )
    out["return_rate_value"] = np.where(
        out["current_gross_sales_usd"].ne(0),
        out["current_refunds_usd"] / out["current_gross_sales_usd"],
        np.nan,
    )
    out["report_week"] = report_monday.date().isoformat()
    out["flag_sales_drop"] = out["sales_change_vs_prior_year_pct"] < SALES_DROP_THRESHOLD
    out["flag_high_return_rate"] = out["return_rate_value"] > RETURN_RATE_THRESHOLD
    out["flagged"] = out["flag_sales_drop"] | out["flag_high_return_rate"]
    return out.reset_index()


def write_outputs(summary: pd.DataFrame, output_dir: Path, report_monday: pd.Timestamp) -> None:
    output_dir.mkdir(parents=True, exist_ok=True)
    alerts = summary[summary["flagged"]].copy()
    alerts.to_csv(output_dir / "store_alerts.csv", index=False)

    country = summary.groupby("Country", as_index=False)["net_sales_usd"].sum().sort_values("net_sales_usd", ascending=False)
    lines = [
        "Zara Weekly Store Performance Report",
        f"Report week: {report_monday.date().isoformat()}",
        f"Sales-drop threshold: {SALES_DROP_THRESHOLD:.0%}",
        f"Return-rate threshold: {RETURN_RATE_THRESHOLD:.0%}",
        "",
        "Country totals:",
    ]
    for row in country.itertuples(index=False):
        lines.append(f"- {row.Country}: ${row.net_sales_usd:,.2f}")
    lines += ["", f"Flagged stores: {len(alerts):,}", "", "Ready-to-paste LLM prompt:"]
    if alerts.empty:
        lines.append("No stores crossed either threshold. State that no alert is required and do not invent an intervention.")
    else:
        for row in alerts.to_dict("records"):
            reasons = []
            if row["flag_sales_drop"]:
                reasons.append(f"sales change {row['sales_change_vs_prior_year_pct']:.1%}")
            if row["flag_high_return_rate"]:
                reasons.append(f"return rate {row['return_rate_value']:.1%}")
            lines.append(f"- {row['Store Name']} ({row['Country']}): {', '.join(reasons)}; net sales ${row['net_sales_usd']:,.2f}")
    (output_dir / "store_report.txt").write_text("\n".join(lines), encoding="utf-8")

    plt.figure(figsize=(10, 5))
    plt.bar(country["Country"], country["net_sales_usd"] / 1_000_000)
    plt.title(f"Weekly Net Sales by Country — week of {report_monday.date().isoformat()}")
    plt.xlabel("Country")
    plt.ylabel("Net sales (USD millions)")
    plt.xticks(rotation=30, ha="right")
    plt.tight_layout()
    plt.savefig(output_dir / "weekly_sales_by_country.png", dpi=160)
    plt.close()


def main() -> None:
    args = parse_args()
    root = args.root.resolve()
    report_monday = pd.Timestamp(args.week)
    if report_monday.weekday() != 0:
        raise ValueError("--week must be a Monday")
    sales_path = root / "PYTHON" / "sales_clean.csv"
    stores_path = root / "EXCEL" / "stores.csv"
    sales = read_clean_sales(sales_path)
    stores = pd.read_csv(stores_path)
    stores = stores.rename(columns={"Store ID": "Store ID", "Country": "Country", "City": "City", "Store Name": "Store Name"})
    summary = build_weekly_summary(sales, stores, report_monday)
    write_outputs(summary, Path(__file__).parent / "outputs", report_monday)
    print(f"Wrote outputs for {report_monday.date()} to {Path(__file__).parent / 'outputs'}")


if __name__ == "__main__":
    main()
