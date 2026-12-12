import datetime
import json
import os
import pathlib
import random

import streamlit as st
from dotenv import load_dotenv

load_dotenv()
import agent  # noqa: E402  (after load_dotenv so env vars are set)
import ui  # noqa: E402

LOG = pathlib.Path(__file__).parent / "query_log.jsonl"
FB_LOG = pathlib.Path(__file__).parent / "feedback_log.jsonl"
EXAMPLES = [
    "How many distinct vehicles ran each month this year, split Intra vs MM?",
    "Show backdated bookings by month this year",
    "Top 10 client verticals by bookings in October 2026",
    "How many hubs were active for local trips in September 2026?",
    "Where can I see monthly revenue and margin by business unit?",
    "How many partner verifications were completed each month this year?",
    "How much was paid in advances and payments each month this year?",
    "How many partner payouts were approved vs rejected each month this year?",
    "Where can I track POD ageing?",
    "Which dashboard tracks MSA expiry?",
]
SHOW = 5

st.set_page_config(page_title="LT Pulse", page_icon=str(pathlib.Path(__file__).parent / "favicon.png"),
                   layout="centered", initial_sidebar_state="expanded")

# --- theme: remembered in the URL (?theme=dark) so a refresh keeps it
if "dark_mode" not in st.session_state:
    st.session_state.dark_mode = st.query_params.get("theme") == "dark"
ui.inject_css(st.session_state.dark_mode)

if "examples" not in st.session_state:
    st.session_state.examples = random.sample(EXAMPLES, SHOW)
if "msgs" not in st.session_state:
    st.session_state.msgs = []  # {role, content, queries}

user = (st.user.get("email") if hasattr(st, "user") and st.user else None) or os.getenv("USER", "local")

# --- theme toggle (fixed at the top right of the screen)
with st.container(key="theme_toggle"):
    st.toggle("Dark mode", key="dark_mode", help="Switch between light and dark theme")
st.query_params["theme"] = "dark" if st.session_state.dark_mode else "light"

# --- sidebar
with st.sidebar:
    ui.brand_header()
    if st.button("New chat", icon=":material/add:", use_container_width=True):
        st.session_state.msgs = []
        st.session_state.examples = random.sample(EXAMPLES, SHOW)
        for k in [k for k in st.session_state if str(k).startswith("fb")]:
            del st.session_state[k]
        st.rerun()
    st.markdown('<div class="lt-side-title">Try asking</div>', unsafe_allow_html=True)
    for i, e in enumerate(st.session_state.examples):
        if st.button(e, key=f"side_ex_{i}", use_container_width=True):
            st.session_state.pending = e
    st.markdown(f'<div class="lt-model">Model: {agent.MODEL}</div>', unsafe_allow_html=True)

if not os.getenv("ANTHROPIC_API_KEY"):
    st.error("ANTHROPIC_API_KEY is not set. Copy .env.example to .env, add your key and restart the app.", icon=":material/key:")
    st.stop()

# --- conversation
if not st.session_state.msgs:
    ui.hero()



def save_feedback(idx, comment=""):
    m = st.session_state.msgs[idx]
    q = next((st.session_state.msgs[j]["content"] for j in range(idx - 1, -1, -1)
              if st.session_state.msgs[j]["role"] == "user"), "")
    m["fb_comment_saved"] = bool(comment)
    with FB_LOG.open("a") as f:
        f.write(json.dumps({"ts": datetime.datetime.utcnow().isoformat(), "user": user, "question": q,
                            "answer": m["content"][:2000], "via": "sql" if m.get("queries") else "dashboard",
                            "sql": [x["sql"] for x in m.get("queries", [])],
                            "rating": "up" if st.session_state.get(f"fb_{idx}") == 1 else "down",
                            "comment": comment}) + "\n")


def feedback_ui(idx):
    st.caption("Was this the right answer?")
    st.feedback("thumbs", key=f"fb_{idx}", on_change=lambda: save_feedback(idx))
    if st.session_state.get(f"fb_{idx}") == 0 and not st.session_state.msgs[idx].get("fb_comment_saved"):
        c = st.text_input("What was wrong or missing? (optional)", key=f"fbc_{idx}")
        if st.button("Send feedback", key=f"fbs_{idx}"):
            save_feedback(idx, c)
            st.toast("Thanks, feedback saved.")
            st.rerun()
    elif st.session_state.get(f"fb_{idx}") is not None:
        st.caption("Thanks, your " + ("thumbs up" if st.session_state.get(f"fb_{idx}") == 1 else "thumbs down") + " is recorded.")


for idx, m in enumerate(st.session_state.msgs):
    ui.render_message(m["role"], m["content"], m.get("queries", []), key_prefix=f"m{idx}")
    if m["role"] == "assistant":
        feedback_ui(idx)

def asked_today():
    if not LOG.exists():
        return 0
    today = datetime.datetime.utcnow().date().isoformat()
    n = 0
    for line in LOG.read_text().splitlines():
        try:
            r = json.loads(line)
        except ValueError:
            continue
        n += r.get("user") == user and r.get("ts", "").startswith(today)
    return n


DAILY_LIMIT = int(os.getenv("DAILY_QUESTION_LIMIT", "40"))
prompt = st.chat_input("Ask a question about your data") or st.session_state.pop("pending", None)
if prompt and asked_today() >= DAILY_LIMIT:
    st.warning(f"Daily limit of {DAILY_LIMIT} questions reached. Please try again tomorrow.", icon=":material/hourglass_top:")
    prompt = None
if prompt:
    st.session_state.msgs.append({"role": "user", "content": prompt})
    ui.render_message("user", prompt, [], key_prefix="new_u")
    with st.chat_message("assistant"):
        slot = st.empty()
        with slot.container():
            status = st.status("Working on it…", expanded=False)
        history = [{"role": m["role"], "content": m["content"]} for m in st.session_state.msgs]
        try:
            answer, queries, usage = agent.ask(history, on_event=lambda msg: status.update(label=msg))
        except Exception as e:  # noqa: BLE001
            answer, queries, usage = f"Something went wrong: {e}", [], {}
        slot.empty()
    st.session_state.msgs.append({"role": "assistant", "content": answer, "queries": queries})
    with LOG.open("a") as f:
        f.write(json.dumps({"ts": datetime.datetime.utcnow().isoformat(), "user": user, "question": prompt,
                            "sql": [q["sql"] for q in queries],
                            "errors": [q["error"] for q in queries if q["error"]],
                            "gb": sum(q["gb_billed"] or 0 for q in queries),
                            "tokens_in": usage.get("in", 0), "tokens_out": usage.get("out", 0),
                            "cache_read": usage.get("cache_read", 0), "cost_usd": usage.get("cost", 0),
                            "reused": usage.get("cached", False)}) + "\n")
    st.rerun()
