from pathlib import Path
import pandas as pd
import streamlit as st

st.set_page_config(page_title="Zara Retail AI Assistant", layout="wide")

FILES = {
    "returns": "q6_returns.csv",
    "demographics": "q7_demographics.csv",
    "rfm": "q8_rfm_segments.csv",
    "cohorts": "q9_cohort_retention.csv",
    "dow": "q10a_day_of_week.csv",
    "hourly": "q10b_hourly.csv",
    "payments": "q10c_payment_mix.csv",
    "associates": "q10d_associates.csv",
    "staff": "q10e_staff_comparison.csv",
}

GOVERNANCE_NOTES = {
    "currency": "All monetary metrics are USD-normalized (FX: USD 1.00, EUR 1.08, GBP 1.27, CNY 0.14).",
    "hourly": "If hourly data is empty or absent in your export, fall back to Day-of-Week timing.",
    "staff": "Documented -3 headcount offset between stores.csv and employees.csv; CJK associate names may show missing-glyph warnings if no CJK font is installed.",
}


def resolve_dirs(override_dir: str = "") -> tuple[Path, Path, Path]:
    if override_dir.strip():
        base = Path(override_dir.strip()).expanduser().resolve()
        sql_candidates = [base / "SQL_OUTPUTS", base / "sql_outputs"]
        graph_candidates = [
            base / "Python" / "Figures",
            base / "Python Graphs",
            base / "python" / "figures",
            base / "PYTHON" / "figures",
            base / "figures",
        ]
        sql_out = next((p for p in sql_candidates if p.exists()), sql_candidates[0])
        graphs_dir = next((p for p in graph_candidates if p.exists()), graph_candidates[0])
        return base, sql_out, graphs_dir

    here = Path(__file__).resolve()
    candidates = [here.parent, here.parent.parent, Path.cwd()]
    for cand in candidates:
        sql_candidates = [cand / "SQL_OUTPUTS", cand / "sql_outputs"]
        graph_candidates = [
            cand / "Python" / "Figures",
            cand / "Python Graphs",
            cand / "python" / "figures",
            cand / "PYTHON" / "figures",
            cand / "figures",
        ]
        found_sql = next((p for p in sql_candidates if p.exists()), None)
        found_graphs = next((p for p in graph_candidates if p.exists()), None)
        if found_sql or found_graphs:
            return (
                cand,
                found_sql or sql_candidates[0],
                found_graphs or graph_candidates[0],
            )

    fallback = here.parent.parent
    return fallback, fallback / "SQL_OUTPUTS", fallback / "python" / "figures"


@st.cache_data
def load_outputs(sql_out_str: str) -> tuple[dict[str, pd.DataFrame], list[str], list[str]]:
    sql_out = Path(sql_out_str)
    data: dict[str, pd.DataFrame] = {}
    missing: list[str] = []
    errors: list[str] = []

    if not sql_out.exists():
        return data, list(FILES.values()), [f"Directory not found: {sql_out}"]

    for key, fname in FILES.items():
        path = sql_out / fname
        if not path.exists():
            missing.append(fname)
            continue
        try:
            data[key] = pd.read_csv(path)
        except Exception as exc:
            errors.append(f"{fname}: {exc}")

    return data, missing, errors


def apply_query_filters(q: str, df: pd.DataFrame) -> pd.DataFrame:
    ql = q.lower()
    filtered = df

    known_filters = [
        "champions",
        "loyal",
        "at risk",
        "lost",
        "needs attention",
        "recent/promising",
        "2023-q1",
        "2023-q2",
        "2023-q3",
        "2023-q4",
        "2024-q1",
        "2024-q2",
        "2024-q3",
        "2024-q4",
        "2025-q1",
        "china",
        "united states",
        "germany",
        "france",
        "portugal",
        "spain",
        "united kingdom",
        "credit card",
        "cash",
    ]
    matched_terms = [t for t in known_filters if t in ql]
    if not matched_terms:
        return filtered

    mask = pd.Series(False, index=filtered.index)
    for col in filtered.select_dtypes(include=["object", "string"]).columns:
        s = filtered[col].astype(str).str.lower()
        for t in matched_terms:
            mask = mask | s.str.contains(t, regex=False, na=False)
    return filtered[mask] if mask.any() else filtered


def build_summary_lines(key: str, df: pd.DataFrame) -> list[str]:
    lines = [f"Rows: {len(df):,}"]
    if key == "rfm" and {"rfm_segment", "net_sales_share_pct"}.issubset(df.columns):
        top = df.sort_values("net_sales_share_pct", ascending=False).iloc[0]
        lines.append(f"Top segment by net sales share: {top['rfm_segment']} ({top['net_sales_share_pct']}%)")
    elif key == "cohorts" and "retention_rate_pct" in df.columns:
        non_zero = df[df.get("quarters_since_first_purchase", 1) != 0]
        if not non_zero.empty:
            lines.append(f"Mean repeat retention: {non_zero['retention_rate_pct'].mean():.2f}%")
    elif key == "returns" and "return_rate_value_pct" in df.columns:
        lines.append(f"Mean return rate (value): {df['return_rate_value_pct'].mean():.2f}%")
    return lines


def answer_aggregation(ql: str, key: str, df: pd.DataFrame) -> str | None:
    ql_norm = ql.replace("coustomer", "customer")
    is_max = any(w in ql_norm for w in ["highest", "most", "largest", "max", "top"])
    is_min = any(w in ql_norm for w in ["lowest", "least", "smallest", "min"])
    if not (is_max or is_min):
        return None

    if key == "rfm" and {"rfm_segment", "customer_count"}.issubset(df.columns):
        if "sales" in ql_norm or "revenue" in ql_norm:
            col = "segment_net_sales_usd" if "segment_net_sales_usd" in df.columns else "customer_count"
            row = df.sort_values(col, ascending=is_min).iloc[0]
            label = "highest" if is_max else "lowest"
            return f"**{row['rfm_segment']}** has the {label} net sales (${row['segment_net_sales_usd']:,.2f}, {row['net_sales_share_pct']}% share)."

        row = df.sort_values("customer_count", ascending=is_min).iloc[0]
        label = "highest" if is_max else "lowest"
        share = f", {row['customer_share_pct']}% share" if "customer_share_pct" in df.columns else ""
        return f"**{row['rfm_segment']}** has the {label} customer count ({int(row['customer_count']):,}{share})."

    numeric_cols = [c for c in df.select_dtypes(include="number").columns if c != "rank"]
    if numeric_cols:
        target = next((c for c in numeric_cols if any(tok in c.lower() for tok in ql_norm.split() if len(tok) > 3)), numeric_cols[0])
        row = df.sort_values(target, ascending=is_min).iloc[0]
        label = "highest" if is_max else "lowest"
        first_col = df.columns[0]
        return f"**{row[first_col]}** has the {label} `{target}` ({row[target]:,.2f})."
    return None


def _format_response(key: str, fname: str, ql: str, df: pd.DataFrame, img: str | None, notes: list[str]):
    sliced = apply_query_filters(ql, df)
    agg = answer_aggregation(ql, key, sliced)
    summary = " | ".join(build_summary_lines(key, sliced))
    prefix = f"{agg}\n\n" if agg else ""
    return (
        f"{prefix}Results from `{fname}` ({summary}):",
        sliced.head(25),
        img,
        notes,
    )


def answer_question(q: str, data: dict[str, pd.DataFrame]):
    ql = q.lower().strip()
    notes: list[str] = [GOVERNANCE_NOTES["currency"]]

    routes = [
        (["rfm", "champion", "at risk", "segment", "churn"], "rfm", "q8_rfm_segments.csv", "q7_q8_customers_rfm_overview.png", []),
        (["cohort", "retention", "repeat"], "cohorts", "q9_cohort_retention.csv", "q9_cohort_retention_heatmap.png", []),
        (["hour", "time of day", "peak hour"], "hourly", "q10b_hourly.csv", "q10a_q10b_timing_patterns.png", [GOVERNANCE_NOTES["hourly"]]),
        (["day of week", "weekday", "weekend", "timing"], "dow", "q10a_day_of_week.csv", "q10a_q10b_timing_patterns.png", [GOVERNANCE_NOTES["hourly"]]),
        (["payment", "card", "cash"], "payments", "q10c_payment_mix.csv", None, []),
        (["gender", "age", "demograph"], "demographics", "q7_demographics.csv", None, []),
        (["return", "refund", "lag", "discount"], "returns", "q6_returns.csv", "q6_discount_depth_analysis.png", []),
    ]

    for keywords, key, fname, img, extra_notes in routes:
        if any(k in ql for k in keywords):
            df = data.get(key)
            if df is not None and not df.empty:
                return _format_response(key, fname, ql, df, img, notes + extra_notes)

    staff_mismatch_terms = ["discrepancy", "mismatch", "headcount", "offset", "staff comparison"]
    if any(k in ql for k in staff_mismatch_terms):
        df = data.get("staff")
        if df is not None and not df.empty:
            return _format_response("staff", "q10e_staff_comparison.csv", ql, df, None, notes + [GOVERNANCE_NOTES["staff"]])

    if any(k in ql for k in ["associate", "employee", "leaderboard", "productivity", "store"]):
        df = data.get("associates")
        if df is not None and not df.empty:
            return _format_response(
                "associates",
                "q10d_associates.csv",
                ql,
                df,
                "q10d_q10e_associates_and_staffing.png",
                notes + [GOVERNANCE_NOTES["staff"]],
            )

    terms = [t for t in ql.replace(",", " ").split() if len(t) > 2]
    best_key, best_hits, best_score = None, pd.DataFrame(), 0

    for key, df in data.items():
        if df.empty or not terms:
            continue
        mask = pd.Series(False, index=df.index)
        score = 0
        for col in df.columns:
            col_l = col.lower()
            if any(t in col_l for t in terms):
                score += 2
            s = df[col].astype(str).str.lower()
            for t in terms:
                col_mask = s.str.contains(t, regex=False, na=False)
                hits_cnt = int(col_mask.sum())
                if hits_cnt > 0:
                    score += min(hits_cnt, 25)
                    mask = mask | col_mask
        if score > best_score and mask.any():
            best_key, best_hits, best_score = key, df[mask], score

    if best_key is not None:
        return _format_response(best_key, FILES[best_key], ql, best_hits, None, notes)

    return (
        f"No matches found for **{q}**. Try `RFM segments`, `cohort retention`, `returns & discounts`, `day of week`, `payment mix`, or `staff comparison`.",
        None,
        None,
        notes,
    )


def render_dataframe(df: pd.DataFrame) -> None:
    try:
        st.dataframe(df, width="stretch")
    except TypeError:
        st.dataframe(df, use_container_width=True)


def render_image(img_path: Path) -> None:
    try:
        st.image(str(img_path), width="stretch")
    except TypeError:
        st.image(str(img_path), use_container_width=True)


st.title("Zara Global Retail — Local AI Assistant")
st.caption("Zero-API-key local assistant backed by MySQL SQL_OUTPUTS and Python Graphs")

with st.sidebar:
    override_dir = st.text_input("Project root override (optional)", value="")
    base_dir, sql_out, graphs_dir = resolve_dirs(override_dir)
    data, missing_files, load_errors = load_outputs(str(sql_out))

    st.header("Loaded Tables")
    for k, df in data.items():
        st.write(f"- `{FILES[k]}`: {len(df):,} rows")

    st.caption(f"SQL folder: `{sql_out}`")
    st.caption(f"Figures folder: `{graphs_dir}`")

    if missing_files:
        st.warning("Missing CSVs: " + ", ".join(f"`{f}`" for f in missing_files))
    for err in load_errors:
        st.error(err)

    if st.button("Clear chat"):
        st.session_state.history = []
        st.rerun()

st.session_state.setdefault("history", [])
st.session_state.setdefault("pending_prompt", None)

starter_questions = [
    "RFM Segments",
    "Cohort Retention",
    "Returns & Discounts",
    "Day of Week Timing",
    "Staff Comparison",
]

cols = st.columns(len(starter_questions))
for col, sq in zip(cols, starter_questions):
    if col.button(sq, use_container_width=True):
        st.session_state.pending_prompt = sq

typed_prompt = st.chat_input("Ask a question about Zara retail analytics...")
active_prompt = typed_prompt or st.session_state.pending_prompt

if active_prompt:
    st.session_state.pending_prompt = None
    msg, table, img, notes = answer_question(active_prompt, data)
    st.session_state.history.append(
        {
            "prompt": active_prompt,
            "msg": msg,
            "table": table,
            "img": img,
            "notes": notes,
        }
    )

if st.session_state.history:
    idx = len(st.session_state.history) - 1
    turn = st.session_state.history[idx]
    with st.chat_message("user"):
        st.write(turn["prompt"])
    with st.chat_message("assistant"):
        st.write(turn["msg"])
        if turn.get("notes"):
            st.caption(" • ".join(turn["notes"]))
        if turn.get("table") is not None:
            render_dataframe(turn["table"])
            st.download_button(
                "Download result CSV",
                turn["table"].to_csv(index=False).encode("utf-8"),
                file_name=f"zara_query_{idx + 1}.csv",
                mime="text/csv",
                key=f"dl_{idx}",
            )
        if turn.get("img") and (graphs_dir / turn["img"]).exists():
            render_image(graphs_dir / turn["img"])