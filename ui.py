"""Look and feel for the LT data chat: theme CSS (light / dark), logo, SQL and table renderers."""
import datetime
import html
import re

import pandas as pd
import streamlit as st

# LetsTransport mark (public brand icon, inlined so the app has no external image dependency).
LOGO_SVG = (
    '<svg class="lt-mark" viewBox="0 0 42 48.5" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="LetsTransport">'
    '<path class="lt-mark-inner" d="M6.8 32.5V16L27.7 3.9l7.5 4.3-6.7 3.9 6.7 3.9v16.5l-7.4 4.3V20.3L21 16.4l-6.8 3.9v7.8l7 4.1v8.6z"/>'
    '<path fill="#ff671f" d="M28 4l-7-4-7.4 4.3-5.7 3.2L0 12.1v2l7 4.1v-2z"/>'
    '<path fill="#e04e39" d="M21 40.4L7 32.3V16.2l-7-4.1v24.3l21 12.1 1.4-.8v-8.1z"/>'
    '<path fill="#ff671f" d="M21 16.2l-7 4v1.7l7 4 7-4v-1.7zm14-8.1l-7 4 7 4.1v1.6l7-4v-1.7z"/>'
    '<path fill="#e04e39" d="M21 24.3l-7-4.1v8.1l7 4.1 1.4-.9v-8.1z"/>'
    '<path fill="#a72b2a" d="M21 24.3v24.2l21-12.1V12.1l-7 4.1v16.1l-7 4.1V20.2z"/>'
    "</svg>"
)

LIGHT = """
--bg:#ffffff; --bg-soft:#f7f6f3; --card:#ffffff; --border:#e4e1da; --border-strong:#cfcbc2;
--text:#1f1d1a; --muted:#6a655d; --accent:#d9452f; --accent-soft:#fdeee9; --user-bubble:#f7f1ec;
--code-bg:#f7f6f3; --th-bg:#f1efea; --zebra:#faf9f6; --logo-inner:#ffffff; --shadow:0 1px 2px rgba(0,0,0,.04),0 4px 14px rgba(0,0,0,.05);
--kw:#b4351f; --str:#1d6b3f; --num:#8a5a00; --com:#8a857c; --ident:#1c5f9a;
"""
DARK = """
--bg:#131316; --bg-soft:#1a1a1f; --card:#1d1d22; --border:#2f2f36; --border-strong:#44444d;
--text:#efede9; --muted:#a8a39b; --accent:#ff7a4d; --accent-soft:#3a2219; --user-bubble:#26211e;
--code-bg:#18181c; --th-bg:#25252b; --zebra:#1a1a1f; --logo-inner:#131316; --shadow:0 1px 2px rgba(0,0,0,.4),0 6px 18px rgba(0,0,0,.35);
--kw:#ff8f6b; --str:#7fd1a0; --num:#f0c674; --com:#8d887f; --ident:#7cb8f0;
"""

CSS = """
<style>
:root{ %(vars)s }
html, body, .stApp{ background:var(--bg) !important; color:var(--text); font-size:16px; }
.stApp, .stApp *{ font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif; }
.stApp .material-symbols-rounded, .stApp [data-testid="stIconMaterial"]{ font-family:"Material Symbols Rounded" !important; }
[data-testid="stHeader"]{ background:transparent !important; }
[data-testid="stToolbar"], #MainMenu, footer{ visibility:hidden; height:0; }
[data-testid="stSidebar"]{ background:var(--bg-soft) !important; border-right:1px solid var(--border); }
/* fixed-width sidebar (no drag-resize) with an always-visible collapse button */
[data-testid="stSidebar"][aria-expanded="true"]{ width:294px !important; min-width:294px !important; max-width:294px !important; }
[data-testid="stSidebar"] > div:not([data-testid="stSidebarContent"]), [data-testid="stSidebar"] [class*="e6f82ta3"]{ pointer-events:none !important; cursor:default !important; }
[data-testid="stSidebarCollapseButton"] button{ background:var(--card) !important; border:1px solid var(--border) !important; border-radius:8px !important; width:2rem; height:2rem; opacity:1 !important; visibility:visible !important; }
[data-testid="stSidebarCollapseButton"] button *{ color:var(--text) !important; }
[data-testid="stSidebarCollapseButton"] button:hover{ border-color:#ff671f !important; }
[data-testid="stSidebarCollapseButton"] button:hover *{ color:#ff671f !important; }
[data-testid="stExpandSidebarButton"]{ visibility:visible !important; opacity:1 !important; background:var(--card) !important; border:1px solid var(--border) !important; border-radius:8px !important; width:2rem !important; height:2rem !important; z-index:1002; }
[data-testid="stExpandSidebarButton"]:hover{ border-color:#ff671f !important; }
[data-testid="stExpandSidebarButton"] *{ color:var(--text) !important; }
[data-testid="stSidebar"] [data-testid="stSidebarContent"]{ padding-top:0; }
[data-testid="stSidebarHeader"]{ position:absolute !important; top:.5rem; right:.4rem; padding:0 !important; height:auto !important; z-index:5; }
[data-testid="stSidebarUserContent"]{ padding-top:.55rem !important; }
/* thumbs feedback: readable in both themes, clear selected state */
[data-testid="stButtonGroup"] button{ background:var(--card) !important; border:1px solid var(--border) !important; border-radius:10px !important; min-width:2.6rem; height:2.3rem; margin-right:.4rem; }
[data-testid="stButtonGroup"] button *{ color:var(--text) !important; }
[data-testid="stButtonGroup"] button [data-testid="stIconMaterial"]{ font-size:1.25rem !important; }
[data-testid="stButtonGroup"] button:hover{ border-color:#ff671f !important; }
[data-testid="stButtonGroup"] button:hover *{ color:#ff671f !important; }
[data-testid="stButtonGroup"] button[kind="borderlessIconActive"]{ background:#ff671f !important; border-color:#ff671f !important; box-shadow:0 0 0 3px rgba(255,103,31,.28); }
[data-testid="stButtonGroup"] button[kind="borderlessIconActive"] *{ color:#fff !important; font-variation-settings:'FILL' 1 !important; }
.stApp [data-testid="stSidebar"] .lt-model{ position:fixed; bottom:.7rem; left:1rem; font-size:.72rem; color:var(--muted); opacity:.85; }
[data-testid="stSidebar"] .stButton button p{ font-size:.82rem !important; line-height:1.4 !important; }
[data-testid="stSidebar"] .stButton button{ padding:.45rem .7rem; text-align:left; justify-content:flex-start; min-height:0; }
.block-container{ max-width:880px; padding-top:1.2rem; padding-bottom:6rem; }

/* text */
.stApp p, .stApp li, .stApp label, .stApp td, .stApp th, .stApp summary, .stApp h1, .stApp h2, .stApp h3, .stApp h4,
.stApp [data-testid="stMarkdownContainer"] *{ color:var(--text); }
.stApp [data-testid="stMarkdownContainer"] p, .stApp [data-testid="stMarkdownContainer"] li{ font-size:1.0625rem; line-height:1.7; }
.stApp [data-testid="stMarkdownContainer"] h1, .stApp [data-testid="stMarkdownContainer"] h2, .stApp [data-testid="stMarkdownContainer"] h3{ line-height:1.3; margin:1.1rem 0 .5rem; font-weight:650; }
.stApp [data-testid="stMarkdownContainer"] code{ background:var(--code-bg); border:1px solid var(--border); border-radius:6px; padding:.08rem .38rem; font-size:.92em; }
.stApp [data-testid="stCaptionContainer"], .stApp [data-testid="stCaptionContainer"] *{ color:var(--muted) !important; font-size:.9rem; }

/* markdown tables in answers */
.stApp [data-testid="stMarkdownContainer"] table{ border-collapse:separate; border-spacing:0; width:100%%; margin:.6rem 0 1rem; font-size:.97rem;
  border:1px solid var(--border); border-radius:10px; overflow:hidden; font-variant-numeric:tabular-nums; }
.stApp [data-testid="stMarkdownContainer"] th{ background:var(--th-bg); text-align:left; font-weight:600; padding:.55rem .8rem; border-bottom:1px solid var(--border); }
.stApp [data-testid="stMarkdownContainer"] td{ padding:.5rem .8rem; border-bottom:1px solid var(--border); }
.stApp [data-testid="stMarkdownContainer"] tr:last-child td{ border-bottom:none; }
.stApp [data-testid="stMarkdownContainer"] tbody tr:nth-child(even) td{ background:var(--zebra); }

/* buttons */
.stApp .stButton > button, .stApp [data-testid="stDownloadButton"] > button{
  background:var(--card); color:var(--text); border:1px solid var(--border-strong); border-radius:12px; font-size:.98rem; line-height:1.4;
  padding:.65rem .9rem; text-align:left; box-shadow:none; transition:border-color .15s, background .15s; }
.stApp .stButton > button:hover, .stApp [data-testid="stDownloadButton"] > button:hover{ border-color:var(--accent); background:var(--accent-soft); color:var(--text); }
.stApp .stButton > button p, .stApp [data-testid="stDownloadButton"] > button p{ color:var(--text); font-size:.98rem; }
.stApp .stButton > button:focus-visible{ outline:2px solid var(--accent); outline-offset:2px; }

/* toggle */
.stApp [data-testid="stToggle"] label p{ font-size:.95rem; color:var(--muted); }

/* chat */
[data-testid="stChatMessage"]{ background:transparent; padding:.85rem .25rem; gap:.9rem; }
[data-testid="stChatMessage"]:has([data-testid="stChatMessageAvatarUser"]){ background:var(--user-bubble); border:1px solid var(--border); border-radius:14px; padding:.85rem 1rem; margin:.5rem 0; }
[data-testid="stChatMessageAvatarUser"]{ background:var(--accent-soft) !important; color:var(--accent) !important; }
[data-testid="stChatMessageAvatarAssistant"]{ background:var(--accent) !important; color:#fff !important; }
[data-testid="stChatMessageAvatarUser"] *, [data-testid="stChatMessageAvatarAssistant"] *{ color:inherit !important; }

/* chat input */
[data-testid="stBottom"], [data-testid="stBottom"] > div{ background:var(--bg) !important; }
[data-testid="stChatInput"]{ background:var(--card) !important; border:1px solid var(--border-strong) !important; border-radius:16px !important; box-shadow:var(--shadow); }
[data-testid="stChatInput"] *{ background:transparent !important; }
[data-testid="stChatInput"] textarea{ color:var(--text) !important; font-size:1.05rem !important; -webkit-text-fill-color:var(--text); caret-color:var(--accent); }
[data-testid="stChatInput"] textarea::placeholder{ color:var(--muted) !important; -webkit-text-fill-color:var(--muted); opacity:1; }
[data-testid="stChatInput"] button{ color:var(--accent) !important; }
[data-testid="stChatInput"]:focus-within{ border-color:var(--accent) !important; }

/* expander */
[data-testid="stExpander"] details{ background:var(--card); border:1px solid var(--border); border-radius:12px; }
[data-testid="stExpander"], [data-testid="stExpander"] details, [data-testid="stExpander"] details > div{ background:var(--card) !important; }
[data-testid="stExpander"] summary, [data-testid="stExpander"] summary:hover, [data-testid="stExpander"] details[open] > summary{ background:transparent !important; color:var(--text); }
[data-testid="stExpander"] summary svg{ color:var(--muted) !important; fill:var(--muted) !important; }
[data-testid="stExpander"] summary{ padding:.6rem .9rem; }
[data-testid="stExpander"] summary p{ font-size:.97rem; color:var(--muted); font-weight:500; }
[data-testid="stExpander"] summary:hover p{ color:var(--text); }

/* alerts, spinner, status */
[data-testid="stAlert"]{ border-radius:12px; }
[data-testid="stAlert"] *{ color:inherit; }
[data-testid="stStatusWidget"], [data-testid="stSpinner"] *{ color:var(--muted) !important; }
[data-testid="stStatus"] details{ background:var(--card) !important; border:1px solid var(--border) !important; border-radius:12px !important; }
[data-testid="stStatus"] *{ color:var(--text); }
hr{ border-color:var(--border) !important; }

/* app header and hero */
.st-key-theme_toggle{ position:fixed; top:.7rem; right:1.2rem; z-index:1001; width:auto !important; }
[data-testid="stSidebar"] .lt-brand{ margin:0 0 1rem .2rem; }
.lt-brand{ display:flex; align-items:center; gap:.7rem; }
.lt-brand .lt-mark{ width:34px; height:auto; flex:none; }
.lt-mark-inner{ fill:var(--logo-inner); }
.lt-wordmark{ font-size:1.35rem; font-weight:700; letter-spacing:-.01em; color:var(--text); line-height:1.1; }
.stApp .lt-wordmark span, .stApp [data-testid="stMarkdownContainer"] .lt-wordmark span{ color:var(--accent); }
.stApp .lt-hero p, .stApp [data-testid="stMarkdownContainer"] .lt-hero p{ color:var(--muted); }
.stApp .lt-sub, .stApp [data-testid="stMarkdownContainer"] .lt-sub, .stApp .lt-note, .stApp [data-testid="stMarkdownContainer"] .lt-note, .stApp [data-testid="stMarkdownContainer"] .lt-meta, .stApp [data-testid="stMarkdownContainer"] .lt-chip, .stApp [data-testid="stMarkdownContainer"] .lt-side-title{ color:var(--muted); }
.stApp [data-testid="stMarkdownContainer"] .lt-note b{ color:var(--text); }
.stApp [data-testid="stMarkdownContainer"] .lt-sql .k{ color:var(--kw); } .stApp [data-testid="stMarkdownContainer"] .lt-sql .s{ color:var(--str); } .stApp [data-testid="stMarkdownContainer"] .lt-sql .n{ color:var(--num); } .stApp [data-testid="stMarkdownContainer"] .lt-sql .c{ color:var(--com); } .stApp [data-testid="stMarkdownContainer"] .lt-sql .i{ color:var(--ident); }
.stApp [data-testid="stMarkdownContainer"] .lt-table th, .stApp [data-testid="stMarkdownContainer"] .lt-table td{ color:var(--text); }
.lt-sub{ font-size:.92rem; color:var(--muted); margin-top:.15rem; }
.lt-hero{ text-align:center; padding:1.6rem 0 .6rem; }
.lt-hero .lt-mark{ width:64px; height:auto; margin-bottom:1rem; }
.lt-hero h1{ font-size:2rem; font-weight:700; letter-spacing:-.02em; margin:0 0 .5rem; color:var(--text); }
.lt-hero p{ font-size:1.1rem; color:var(--muted) !important; max-width:34rem; margin:0 auto; line-height:1.6; }
.lt-chips{ display:flex; flex-wrap:wrap; gap:.5rem; justify-content:center; margin:1rem 0 .4rem; }
.lt-chip{ font-size:.88rem; color:var(--muted); background:var(--bg-soft); border:1px solid var(--border); border-radius:999px; padding:.25rem .75rem; }
.lt-side-title{ font-size:.8rem; font-weight:600; letter-spacing:.06em; text-transform:uppercase; color:var(--muted); margin:1.1rem 0 .4rem; }
.lt-how{ display:grid; grid-template-columns:repeat(3,1fr); gap:.7rem; margin:.9rem 0 1rem; text-align:left; }
.lt-how .lt-h{ display:flex; align-items:center; gap:.5rem; margin-bottom:.15rem; }
.lt-how > div{ background:var(--card); border:1px solid var(--border); border-radius:12px; padding:.55rem .85rem; }
.stApp [data-testid="stMarkdownContainer"] .lt-how b{ color:var(--text); font-size:.95rem; display:inline; margin:0; }
.stApp [data-testid="stMarkdownContainer"] .lt-how > div > span{ display:block; color:var(--muted); font-size:.85rem; line-height:1.4; }
.lt-how .lt-n{ flex:none; display:inline-block; width:1.5rem; height:1.5rem; line-height:1.5rem; text-align:center; border-radius:50%%; background:#ff671f; color:#fff !important; font-weight:700; font-size:.85rem; margin:0; }
.stApp [data-testid="stMarkdownContainer"] .lt-via{ font-size:.82rem; color:var(--muted); margin:.1rem 0 .3rem; }
.lt-note{ font-size:.92rem; color:var(--muted); line-height:1.55; }
.lt-note b{ color:var(--text); font-weight:600; }
.lt-meta{ font-size:.86rem; color:var(--muted); margin:.2rem 0 .6rem; }

/* SQL block */
.lt-sql{ background:var(--code-bg); border:1px solid var(--border); border-radius:10px; padding:.9rem 1rem; overflow-x:auto; margin:.4rem 0 .8rem;
  font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace !important; font-size:.88rem; line-height:1.6; color:var(--text); white-space:pre; }
.lt-sql, .lt-sql *{ font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace !important; }
.lt-sql .k{ color:var(--kw); font-weight:600; } .lt-sql .s{ color:var(--str); } .lt-sql .n{ color:var(--num); }
.lt-sql .c{ color:var(--com); font-style:italic; } .lt-sql .i{ color:var(--ident); }

/* result table */
.lt-table-wrap{ max-height:420px; overflow:auto; border:1px solid var(--border); border-radius:10px; margin:.4rem 0 .6rem; background:var(--card); }
table.lt-table{ border-collapse:separate; border-spacing:0; width:100%%; font-size:.92rem; font-variant-numeric:tabular-nums; }
.lt-table th{ position:sticky; top:0; background:var(--th-bg); color:var(--text); text-align:left; font-weight:600; padding:.5rem .8rem; border-bottom:1px solid var(--border); white-space:nowrap; z-index:1; }
.lt-table td{ padding:.42rem .8rem; border-bottom:1px solid var(--border); color:var(--text); white-space:nowrap; }
.lt-table tbody tr:nth-child(even) td{ background:var(--zebra); }
.lt-table tr:last-child td{ border-bottom:none; }
.lt-table .num{ text-align:right; }
.lt-table th.num{ text-align:right; }
.lt-err{ background:var(--accent-soft); border:1px solid var(--border-strong); border-radius:10px; padding:.7rem .9rem; font-size:.92rem; color:var(--text); margin:.4rem 0 .8rem; }

@media (max-width: 640px){
  .block-container{ padding-left:1rem; padding-right:1rem; }
  .lt-hero h1{ font-size:1.6rem; }
  .lt-how{ grid-template-columns:1fr; }
}
</style>
"""


def inject_css(dark: bool):
    st.markdown(CSS % {"vars": DARK if dark else LIGHT}, unsafe_allow_html=True)


def brand_header():
    st.markdown(
        f'<div class="lt-brand">{LOGO_SVG}<div><div class="lt-wordmark">LT <span>Pulse</span></div>'
        '<div class="lt-sub">by LetsTransport</div></div></div>',
        unsafe_allow_html=True,
    )


def hero():
    st.markdown(
        '<div class="lt-hero"><h1>What would you like to know?</h1>'
        "<p>Results are based on <b>Active Fulfilled</b> bookings - <b>IST</b> timezone</p></div>"
        '<div class="lt-how">'
        '<div><div class="lt-h"><span class="lt-n">1</span><b>Dashboard first</b></div><span>If an existing dashboard answers it, I send you the link.</span></div>'
        '<div><div class="lt-h"><span class="lt-n">2</span><b>SQL if needed</b></div><span>Otherwise I run a read-only query.</span></div>'
        '<div><div class="lt-h"><span class="lt-n">3</span><b>Check and rate</b></div><span>See the SQL behind a number, then give a thumbs up or down.</span></div>'
        '</div>',
        unsafe_allow_html=True,
    )


_SQL_RE = re.compile(
    r"(?P<c>--[^\n]*)|(?P<s>'[^'\n]*')|(?P<i>`[^`\n]*`)|(?P<n>\b\d+(?:\.\d+)?\b)|"
    r"(?P<k>\b(?:SELECT|FROM|WHERE|GROUP\s+BY|ORDER\s+BY|LIMIT|LEFT|RIGHT|INNER|OUTER|FULL|CROSS|JOIN|ON|AS|AND|OR|NOT|IN|IS|NULL|"
    r"CASE|WHEN|THEN|ELSE|END|WITH|UNION\s+ALL|UNION|DISTINCT|BETWEEN|LIKE|HAVING|OVER|PARTITION\s+BY|ASC|DESC|TRUE|FALSE|"
    r"INTERVAL|EXCEPT|REPLACE|ROLLUP|UNNEST|USING|QUALIFY)\b)",
    re.IGNORECASE,
)


def sql_html(sql: str) -> str:
    esc = html.escape(sql.strip(), quote=False)

    def sub(m):
        g = m.lastgroup
        return f'<span class="{g}">{m.group(0)}</span>'

    return f'<div class="lt-sql">{_SQL_RE.sub(sub, esc)}</div>'


def _fmt(v):
    if v is None or (isinstance(v, float) and pd.isna(v)) or v is pd.NaT:
        return "–"
    if isinstance(v, bool):
        return "Yes" if v else "No"
    if isinstance(v, int):
        return f"{v:,}"
    if isinstance(v, float):
        return f"{v:,.0f}" if float(v).is_integer() else f"{v:,.2f}"
    return str(v)


def table_html(df: pd.DataFrame) -> str:
    num_cols = [pd.api.types.is_numeric_dtype(df[c]) and not pd.api.types.is_bool_dtype(df[c]) for c in df.columns]
    head = "".join(f'<th class="{"num" if n else ""}">{html.escape(str(c))}</th>' for c, n in zip(df.columns, num_cols))
    rows = []
    for rec in df.astype(object).where(df.notna(), None).itertuples(index=False, name=None):
        tds = "".join(f'<td class="{"num" if n else ""}">{html.escape(_fmt(v))}</td>' for v, n in zip(rec, num_cols))
        rows.append(f"<tr>{tds}</tr>")
    return f'<div class="lt-table-wrap"><table class="lt-table"><thead><tr>{head}</tr></thead><tbody>{"".join(rows)}</tbody></table></div>'


def render_queries(queries, key_prefix):
    if not queries:
        return
    ok = [q for q in queries if not q["error"]]
    gb = sum(q["gb_billed"] or 0 for q in queries)
    label = f"Show SQL and data ({len(queries)} {'query' if len(queries) == 1 else 'queries'})"
    with st.expander(label, expanded=False):
        for i, q in enumerate(queries, 1):
            if len(queries) > 1:
                st.markdown(f"**Query {i}**")
            st.markdown(sql_html(q["sql"]), unsafe_allow_html=True)
            if q["error"]:
                st.markdown(f'<div class="lt-err"><b>This query failed.</b> {html.escape(q["error"][:400])}</div>', unsafe_allow_html=True)
            elif q["df"] is not None:
                st.markdown(table_html(q["df"]), unsafe_allow_html=True)
                c1, c2 = st.columns([1, 3])
                c1.download_button("Download CSV", q["df"].to_csv(index=False), file_name=download_name(i),
                                   key=f"{key_prefix}_dl_{i}", icon=":material/download:")
                c2.markdown(f'<div class="lt-meta">{len(q["df"]):,} rows · {q["gb_billed"]} GB scanned</div>', unsafe_allow_html=True)
    if ok:
        st.markdown(f'<div class="lt-meta">{len(ok)} successful {"query" if len(ok) == 1 else "queries"} · {gb:.2f} GB scanned</div>',
                    unsafe_allow_html=True)


def download_name(i=0):
    """LT_pulse_YYYYMMDD.csv (IST date); later queries in one answer get _2, _3..."""
    ist = datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=5, minutes=30)))
    return f"LT_pulse_{ist:%Y%m%d}" + (f"_{i + 1}" if i else "") + ".csv"


def render_message(role, content, queries, key_prefix):
    with st.chat_message(role):
        st.markdown(content)
        if role == "assistant":
            via = ("Answered with a SQL query (no dashboard covered this)" if queries
                   else "Answered from the dashboard catalogue, no query run")
            st.markdown(f'<div class="lt-via">{via}</div>', unsafe_allow_html=True)
            render_queries(queries, key_prefix)
