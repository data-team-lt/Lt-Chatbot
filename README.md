# LT Pulse (MVP)

Status 19 Nov 2026: 9 `lt_chatbot` views live; app runs locally on the `lt-chatbot-sa` service account; answers from the Looker Studio catalogue first, SQL only if no dashboard fits; thumbs feedback logged. Not yet hosted or behind SSO. Full details: Confluence page "LT Data Chatbot - lt_chatbot Views and MVP Build".

Streamlit chat UI -> Claude (tool use) -> read-only BigQuery.

## Run (first time on a new machine)
Needs Python 3.10+.
```bash
cd bq_chat
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
cp .env.example .env     # then fill in ANTHROPIC_API_KEY and BQ_KEY_FILE (see comments in the file)
.venv/bin/streamlit run app.py
```
Open http://localhost:8501. Restart the server after editing `ui.py` or `agent.py` (Streamlit does not reload imported modules).

## Files
- `app.py` chat flow; `ui.py` theme (light/dark), logo, SQL and table rendering; `demo_preview.py` UI preview with sample data
- `dashboards.md` Looker Studio catalogue the bot checks first; `feedback_log.jsonl` thumbs up/down log
- `agent.py` Claude loop with tools `run_sql`, `get_schema`, `list_tables`
- `bq_tools.py` guardrails: single SELECT only, blocked-table list, `maximum_bytes_billed`, row cap
- `context.md` the knowledge base injected into the system prompt. Edit this to improve accuracy.

## Before sharing with the org
1. Run it under a **read-only service account** (`bigquery.dataViewer` + `jobUser`), not your own login.
2. Deploy (Cloud Run / internal VM) behind Google SSO / IAP so only your domain can reach it.
3. Review `BQ_BLOCKED_TABLES`; ideally point it at curated views instead of raw tables.
4. Keep adding verified queries to `context.md`; read `query_log.jsonl` to see where answers go wrong.
