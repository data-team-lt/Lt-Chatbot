"""Safe BigQuery access for the chatbot: SELECT-only, capped cost, capped rows."""
import os
import sqlglot
from sqlglot import exp
from google.cloud import bigquery

PROJECT = os.getenv("BQ_PROJECT", "lt-supply-app-dev")
DATASET = os.getenv("BQ_DATASET", "warehouse")
LOCATION = os.getenv("BQ_LOCATION", "asia-south1")
MAX_BYTES = int(float(os.getenv("BQ_MAX_GB", "50")) * 1024**3)  # per-query scan cap
MAX_ROWS = int(os.getenv("BQ_MAX_ROWS", "500"))
# Tables the bot may never read (PII etc.). Lower-case substrings.
BLOCKED = [s.strip().lower() for s in os.getenv(
    "BQ_BLOCKED_TABLES", "aadhaar,pan_card,bank_account,kyc").split(",") if s.strip()]

_client = None


def client():
    global _client
    if _client is None:
        sa = os.getenv("BQ_SERVICE_ACCOUNT", "").strip()
        key = os.getenv("BQ_KEY_FILE", "").strip()
        if key:  # service-account key file
            _client = bigquery.Client.from_service_account_json(key, project=PROJECT, location=LOCATION)
        elif sa:  # run every query as this service account (impersonation, no key file needed)
            import google.auth
            from google.auth import impersonated_credentials
            src, _ = google.auth.default()
            creds = impersonated_credentials.Credentials(
                source_credentials=src, target_principal=sa,
                target_scopes=["https://www.googleapis.com/auth/bigquery"])
            _client = bigquery.Client(project=PROJECT, location=LOCATION, credentials=creds)
        else:
            _client = bigquery.Client(project=PROJECT, location=LOCATION)
    return _client


def validate(sql: str) -> str:
    """Return an error string if the SQL is not a single read-only SELECT, else ''."""
    try:
        stmts = [s for s in sqlglot.parse(sql, read="bigquery") if s is not None]
    except Exception as e:  # noqa: BLE001
        return f"SQL parse error: {e}"
    if len(stmts) != 1:
        return "Only a single statement is allowed."
    tree = stmts[0]
    if not isinstance(tree, (exp.Select, exp.Union, exp.With, exp.Subquery)):
        return "Only SELECT queries are allowed."
    banned = (exp.Insert, exp.Update, exp.Delete, exp.Drop, exp.Create, exp.Alter,
              exp.Merge, exp.Command, exp.TruncateTable)
    if any(tree.find(b) for b in banned):
        return "Write / DDL statements are not allowed."
    for t in tree.find_all(exp.Table):
        name = t.sql(dialect="bigquery").lower()
        if any(b in name for b in BLOCKED):
            return f"Table `{t.name}` is restricted."
    return ""


def run_sql(sql: str) -> dict:
    err = validate(sql)
    if err:
        return {"error": err}
    cfg = bigquery.QueryJobConfig(maximum_bytes_billed=MAX_BYTES, use_query_cache=True)
    try:
        job = client().query(sql, job_config=cfg)
        rows = job.result(max_results=MAX_ROWS + 1)
        df = rows.to_dataframe()
    except Exception as e:  # noqa: BLE001
        return {"error": str(e)[:1500]}
    truncated = len(df) > MAX_ROWS
    df = df.head(MAX_ROWS)
    return {
        "columns": list(df.columns),
        "rows": df.astype(object).where(df.notna(), None).values.tolist(),
        "row_count": len(df),
        "truncated": truncated,
        "gb_billed": round((job.total_bytes_billed or 0) / 1024**3, 3),
        "df": df,
    }


def get_schema(table: str) -> dict:
    t = table.split(".")[-1]
    if any(b in t.lower() for b in BLOCKED):
        return {"error": "Table is restricted."}
    try:
        tbl = client().get_table(f"{PROJECT}.{DATASET}.{t}")
    except Exception as e:  # noqa: BLE001
        return {"error": str(e)[:500]}
    return {"table": t, "rows": tbl.num_rows,
            "columns": [f"{f.name} {f.field_type}{' REPEATED' if f.mode == 'REPEATED' else ''}" for f in tbl.schema]}


def list_tables(prefix: str = "") -> dict:
    names = [t.table_id for t in client().list_tables(f"{PROJECT}.{DATASET}", max_results=1000)
             if t.table_id.startswith(prefix) and not any(b in t.table_id.lower() for b in BLOCKED)]
    return {"tables": names[:300]}
