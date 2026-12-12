"""Claude tool-use loop: question -> SQL -> BigQuery -> answer."""
import datetime
import json
import os
import pathlib
import time
import anthropic
import bq_tools

MODEL = os.getenv("CLAUDE_MODEL", "claude-sonnet-5-5")
MAX_STEPS = 6
HISTORY_MSGS = 6          # only the last few messages are re-sent on each call
EFFORT = os.getenv("CLAUDE_EFFORT", "medium")   # thinking depth: low | medium | high
CACHE_TTL = 30 * 60       # seconds a repeated first question reuses its answer
_PRICES = {  # USD per 1M tokens
    "haiku": {"in": 0.10, "out": 0.50, "cache_read": 0.01, "cache_write": 0.20},    # 1h cache writes bill at 2x input
    "sonnet": {"in": 2.0, "out": 10.0, "cache_read": 0.10, "cache_write": 4.0},
}
PRICE = _PRICES["haiku"] if "haiku" in MODEL else _PRICES["sonnet"]
_answers = {}
_HERE = pathlib.Path(__file__).parent
CONTEXT = (_HERE / "context.md").read_text()
_dash = _HERE / "dashboards.md"
DASHBOARDS = _dash.read_text() if _dash.exists() else "(no dashboard catalogue loaded yet)"

SYSTEM = f"""You are a data analyst assistant for LetsTransport staff. You answer questions by querying BigQuery.
Today's date is {{today}} (IST).

Rules:
- STEP 1, ALWAYS: check the Dashboard catalogue below first. If an existing dashboard can answer the question (same metric, grain and filters), do NOT run any query: reply with the dashboard name, its link, what it shows and which filters/tabs to use, in a few lines. Only run SQL when no dashboard covers the question (for example a custom cut, a different period or grain, or a metric the dashboards do not show). If a dashboard covers part of the question, point to it and say what is missing, then query only for the rest. Never invent a dashboard or a link that is not in the catalogue.
- Use run_sql to get real numbers. Never invent figures. If a query fails, read the error and fix it.
- Write BigQuery Standard SQL with fully qualified table names `lt-supply-app-dev.lt_chatbot.<view>`; use only views in lt_chatbot.
- Use get_schema / list_tables when unsure of a column or table. Do not guess column names.
- Follow the standing rules in the context below by default and state the filters and period you used.
- Read-only: never attempt to modify data. Results are capped at {bq_tools.MAX_ROWS} rows; aggregate in SQL.
- Keep answers short: the headline answer first, then a compact markdown table.

# Dashboard catalogue
{DASHBOARDS}

# Context
{CONTEXT}
"""

TOOLS = [
    {"name": "run_sql", "description": "Run one read-only BigQuery SELECT query and return rows.",
     "input_schema": {"type": "object", "properties": {"sql": {"type": "string"}}, "required": ["sql"]}},
    {"name": "get_schema", "description": "Get column names/types of a view in the lt_chatbot dataset.",
     "input_schema": {"type": "object", "properties": {"table": {"type": "string"}}, "required": ["table"]}},
    {"name": "list_tables", "description": "List the views available in lt_chatbot.",
     "input_schema": {"type": "object", "properties": {"prefix": {"type": "string"}}}},
]


def _compact(result: dict, limit_rows: int = 60) -> str:
    """What the model sees: trimmed result without the DataFrame."""
    r = {k: v for k, v in result.items() if k != "df"}
    if isinstance(r.get("rows"), list) and len(r["rows"]) > limit_rows:
        r["rows"] = r["rows"][:limit_rows]
        r["note"] = f"Showing first {limit_rows} rows to you; user sees all {result['row_count']}."
    return json.dumps(r, default=str)


def ask(history: list, on_event=None):
    """history: list of {role, content} (text only). Returns (answer_text, queries) where
    queries = [{sql, df, error, gb_billed}]."""
    api = anthropic.Anthropic()
    system = SYSTEM.replace("{today}", datetime.datetime.now(
        datetime.timezone(datetime.timedelta(hours=5, minutes=30))).strftime("%d %b %Y"))
    key = None
    if len(history) == 1:  # a fresh first question: reuse a recent identical answer
        key = " ".join(history[0]["content"].lower().split())
        hit = _answers.get(key)
        if hit and time.time() - hit[0] < CACHE_TTL:
            return hit[1], hit[2], {"cached": True, "cost": 0.0, "in": 0, "out": 0, "cache_read": 0, "cache_write": 0}
    messages = list(history[-HISTORY_MSGS:])
    while messages and messages[0]["role"] != "user":
        messages.pop(0)
    queries = []
    usage = {"cached": False, "in": 0, "out": 0, "cache_read": 0, "cache_write": 0}
    for _ in range(MAX_STEPS):
        resp = api.messages.create(model=MODEL, max_tokens=4000,
                                   system=[{"type": "text", "text": system, "cache_control": {"type": "ephemeral", "ttl": "1h"}}],
                                   cache_control={"type": "ephemeral"},  # cache the big static prompt + loop history
                                   output_config={"effort": EFFORT}, tools=TOOLS, messages=messages)
        u = resp.usage
        usage["in"] += u.input_tokens or 0
        usage["out"] += u.output_tokens or 0
        usage["cache_read"] += getattr(u, "cache_read_input_tokens", 0) or 0
        usage["cache_write"] += getattr(u, "cache_creation_input_tokens", 0) or 0
        usage["cost"] = round((usage["in"] * PRICE["in"] + usage["out"] * PRICE["out"] + usage["cache_read"] * PRICE["cache_read"]
                               + usage["cache_write"] * PRICE["cache_write"]) / 1e6, 5)
        messages.append({"role": "assistant", "content": resp.content})
        if resp.stop_reason != "tool_use":
            text = "".join(b.text for b in resp.content if b.type == "text")
            if key and queries is not None and not any(q["error"] for q in queries):
                _answers[key] = (time.time(), text, queries)
            return text, queries, usage
        results = []
        for b in resp.content:
            if b.type != "tool_use":
                continue
            if b.name == "run_sql":
                if on_event:
                    on_event(f"Running query…")
                out = bq_tools.run_sql(b.input.get("sql", ""))
                queries.append({"sql": b.input.get("sql", ""), "df": out.get("df"),
                                "error": out.get("error"), "gb_billed": out.get("gb_billed")})
            elif b.name == "get_schema":
                out = bq_tools.get_schema(b.input.get("table", ""))
            else:
                out = bq_tools.list_tables(b.input.get("prefix", ""))
            results.append({"type": "tool_result", "tool_use_id": b.id, "content": _compact(out),
                            **({"is_error": True} if out.get("error") else {})})
        messages.append({"role": "user", "content": results})
    return "I couldn't finish within the step limit. Try narrowing the question.", queries, usage
