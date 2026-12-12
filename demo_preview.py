"""UI preview with sample data (no API key or BigQuery needed): streamlit run demo_preview.py"""
import pandas as pd
import streamlit as st
import ui

st.set_page_config(page_title="LetsTransport data chat (preview)", page_icon=":material/local_shipping:", layout="centered")
if "dark_mode" not in st.session_state:
    st.session_state.dark_mode = st.query_params.get("theme") == "dark"
ui.inject_css(st.session_state.dark_mode)
l, r = st.columns([5, 2], vertical_alignment="center")
with l:
    ui.brand_header()
with r:
    st.toggle("Dark mode", key="dark_mode")
st.query_params["theme"] = "dark" if st.session_state.dark_mode else "light"
with st.sidebar:
    st.button("New chat", icon=":material/add:", use_container_width=True)
    st.markdown('<div class="lt-side-title">Try asking</div>', unsafe_allow_html=True)
    st.button("Show backdated bookings by month this year", use_container_width=True)
    st.markdown('<div class="lt-side-title">Good to know</div><div class="lt-note">Answers use <b>active, fulfilled</b> bookings and <b>IST</b> dates.</div>', unsafe_allow_html=True)
if st.query_params.get("empty") == "1":
    ui.hero()
else:
    df = pd.DataFrame({"trip_month": ["2026-08", "2026-09", "2026-10"], "vehicles": [8431, 8649, 9554], "intra": [4358, 4302, 4986], "mm": [4143, 4411, 4640], "share_mm": [49.15, 51.0, 48.57]})
    sql = """-- distinct vehicles per month
SELECT trip_month, COUNT(DISTINCT vehicle_number) AS vehicles
FROM `lt-supply-app-dev.lt_chatbot.bookings`
WHERE trip_date BETWEEN '2026-08-01' AND '2026-10-31' AND segment = 'Intra'
GROUP BY trip_month ORDER BY trip_month"""
    q = [{"sql": sql, "df": df, "error": None, "gb_billed": 0.31}]
    ui.render_message("user", "How many distinct vehicles ran each month from August to October?", [], "u")
    ui.render_message("assistant", "Vehicles on the road grew every month, reaching **9,554** in October.\n\n| Month | Vehicles | Intra | MM |\n|---|---:|---:|---:|\n| Aug | 8,431 | 4,358 | 4,143 |\n| Sep | 8,649 | 4,302 | 4,411 |\n| Oct | 9,554 | 4,986 | 4,640 |\n\nActive, fulfilled bookings, IST dates. Backdated October entries may still change the count.", q, "a")
st.chat_input("Ask a question about your data")
