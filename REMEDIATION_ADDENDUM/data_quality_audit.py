"""Column-level audit for the six Zara source CSV files.

This is an additive remediation artifact. It writes:
  outputs/data_quality_audit.csv
  outputs/foreign_key_audit.csv

The transaction file is read in chunks to avoid loading the 800 MB raw CSV at once.
"""
from __future__ import annotations
from pathlib import Path
import argparse
import pandas as pd

CHUNK_SIZE = 250_000


def root_default() -> Path:
    return Path(__file__).resolve().parents[2]


def profile_file(path: Path, chunksize: int | None = None) -> pd.DataFrame:
    rows = []
    reader = pd.read_csv(path, chunksize=chunksize) if chunksize else [pd.read_csv(path)]
    for chunk in reader:
        for col in chunk.columns:
            s = chunk[col]
            rows.append({
                "file": path.name,
                "column": col,
                "dtype": str(s.dtype),
                "rows_observed": len(s),
                "null_count": int(s.isna().sum()),
                "null_pct": float(s.isna().mean() * 100),
                "unique_count": int(s.nunique(dropna=True)),
            })
    # For chunked data, aggregate counts and unique values again from a second pass.
    if chunksize:
        all_chunks = pd.read_csv(path, chunksize=chunksize)
        stats = {c: {"rows": 0, "null": 0, "values": set(), "dtype": ""} for c in pd.read_csv(path, nrows=0).columns}
        for chunk in all_chunks:
            for c in chunk.columns:
                stats[c]["rows"] += len(chunk)
                stats[c]["null"] += int(chunk[c].isna().sum())
                stats[c]["values"].update(chunk[c].dropna().astype(str).unique().tolist())
                stats[c]["dtype"] = str(chunk[c].dtype)
        rows = [{
            "file": path.name, "column": c, "dtype": v["dtype"],
            "rows_observed": v["rows"], "null_count": v["null"],
            "null_pct": v["null"] / v["rows"] * 100 if v["rows"] else 0,
            "unique_count": len(v["values"]),
        } for c, v in stats.items()]
    return pd.DataFrame(rows)


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--root", type=Path, default=root_default())
    args = p.parse_args()
    raw = args.root / "EXCEL"
    out = Path(__file__).parent / "outputs"
    out.mkdir(parents=True, exist_ok=True)
    files = ["transactions.csv", "customers.csv", "products.csv", "stores.csv", "employees.csv", "discounts.csv"]
    audits = []
    for name in files:
        path = raw / name
        audits.append(profile_file(path, CHUNK_SIZE if name == "transactions.csv" else None))
    audit = pd.concat(audits, ignore_index=True)
    audit["handling"] = "keep; review in reconciliation"
    audit.loc[audit["column"].isin(["Size", "size"]), "handling"] = "fill blank with No size"
    audit.loc[audit["column"].isin(["Color", "color"]), "handling"] = "fill blank with No colour"
    audit.to_csv(out / "data_quality_audit.csv", index=False)

    tx = pd.read_csv(raw / "transactions.csv", usecols=["Customer ID", "Product ID", "Store ID", "Employee ID"], chunksize=CHUNK_SIZE)
    ids = {"Customer ID": set(), "Product ID": set(), "Store ID": set(), "Employee ID": set()}
    for chunk in tx:
        for c in ids:
            ids[c].update(chunk[c].dropna().astype(str).tolist())
    dims = {
        "Customer ID": pd.read_csv(raw / "customers.csv", usecols=["Customer ID"])["Customer ID"].astype(str),
        "Product ID": pd.read_csv(raw / "products.csv", usecols=["Product ID"])["Product ID"].astype(str),
        "Store ID": pd.read_csv(raw / "stores.csv", usecols=["Store ID"])["Store ID"].astype(str),
        "Employee ID": pd.read_csv(raw / "employees.csv", usecols=["Employee ID"])["Employee ID"].astype(str),
    }
    fk = pd.DataFrame([{
        "key": c,
        "distinct_transaction_keys": len(ids[c]),
        "dimension_keys": int(dims[c].nunique()),
        "orphan_keys": len(ids[c] - set(dims[c])),
    } for c in ids])
    fk.to_csv(out / "foreign_key_audit.csv", index=False)
    print(f"Wrote {audit.shape[0]} audit rows and {fk.shape[0]} foreign-key checks to {out}")


if __name__ == "__main__":
    main()
