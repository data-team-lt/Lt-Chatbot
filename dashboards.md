# Looker Studio dashboard catalogue (36 dashboards marked Keep Active, as of 19 Nov 2026)

How to use this: if a question can be answered by one of these dashboards (same metric, grain and filters), give the user the link, name the page/tab and the filters to set, and DO NOT run SQL. Quote only links listed here. Dashboards show live data refreshed from BigQuery; they cannot answer custom cuts, distinct counts across periods, or metrics they do not list.
Notes: pages that show "Invalid" fields have lost their data source (LT Ops Report: Bidding / Going Wide-Bidding / City-Client-Lane-Margin; POD Tracker: SCH - Attrition data), so never send users to those pages.

## 1. Advances and partner payments
- **Partner Advance Dashboard** https://lookerstudio.google.com/reporting/6b6f7f10-f7ea-4d16-b367-b8c368242ae2
  Pages: Schedule (scheduled-trip advance list: partner, client, vehicle, fuel/advance amount, deduction fee, status); OD-UPC Ondemand (cash advance, payment status, loading-proof status, e-way bill, LR no., rejection reason); City Wise Advance Request (bookings with advance requests by city/day, FO vs Partner app); OD-UPC Advance Processing (# and amount requested/paid/verified/rejected, daily trend by source); Schedule Advances without DVPL & DP (requested vs processed, cash vs fuel advances, fuel adjustments and margin, monthly cost mix: advance, fuel, penalty, GPS deposit, toll, retention as % of cost); Accounted Amount month wise (monthly # and amount of advances and fuel processed); Automated Advance Flow (e-way verified vs manual vs pending %, auto-verification, rejections); TAT Summary - Automated Advanced (daily requests, verification and rejection TAT); Raw Data - Automated Advanced. Filters: date, city, client, partner, requested source, payment status.
- **OD UPC Advance Summary** https://lookerstudio.google.com/reporting/1e170ac5-0b5e-46f2-a6ba-520d28ff1df1
  Fulfilled bookings, revenue, cost, total/cash/loading advance and each as % of cost by city and client (daily % trend); booking-level advance and balance amount/status and paid-on dates (last 120 days); median cost/revenue change % by city and daily trend of bookings with cost vs revenue changes. Filters: date, city, client, trip mode, vehicle, booking ID.
- **Partner Balance Amount Dashboard (OD UPC)** https://lookerstudio.google.com/reporting/f7f2a238-0ef2-4cc0-8a9e-9f8d80fa61b2
  Raw data: booking-level revenue, cost, processing fee, cash advance, final payout, yet to pay, POD hard/soft copy, payment status, UTR, payout date (from Jan 2026). Balance Amount Analysis: # bookings, advance taken vs not, advance and balance paid combinations, POD verified, payment requested, trip cost per bucket. Filters: date, city, client, partner, vehicle.

## 2. Bookings, trips and operations
- **Bookings data** https://lookerstudio.google.com/reporting/959d571f-5794-4842-9497-c3c9cc9cdff3
  Booking-level list of active, fulfilled OD-local and loose bookings: lane, client, business type, trip mode, vehicle, promised cost, revenue (from June 2025). Filters: business type, trip mode, booking ID.
- **Schedule Bookings and Expense Dashboard** https://lookerstudio.google.com/reporting/1ed6e2cf-f778-4f85-8d36-3487a9eeaf6a
  Scheduled booking list (hub, area, client, default vs final vehicle, adhoc used, fulfilled status, estimated price, promised cost); replacement cost by schedule and vehicle; tripsheet entries (verification, tolls, km, halting, loading/unloading charges); driver extra-expense claims by type and status (from 1 Jan); partner payment ledger by record type and month.
- **Trip Management v1** https://lookerstudio.google.com/reporting/39a56295-ba2a-4f05-ab77-01bed8b632cf
  Daily trip execution: bookings, reported vehicles, end trip, geofence entry, on-time and on-time %; drill-downs by day, city, client vertical, area, vehicle; reporting-delay buckets (<=20, 20-45, 45-60, 60-120, >120 min late, not reported via tech); raw trip log (last 60 days); daily driver/vehicle changes. Filters: date, booking type, city, client, trip mode, 24-hr trips.
- **LT Ops Report - Dashboard_version-2** https://lookerstudio.google.com/reporting/b905b32c-f537-4c83-83ce-468c07ad3197
  App vehicle tracking events; FO and hub level bookings, geofence, on-time, start-trip % (last 15 days); Locus pings issues; start/end km per vehicle; MARGIN REPORTS (revenue, cost, margin %, run rate by city, client vertical, hub, vehicle type, business type/unit, lane; last 62-65 days; Schd vs Enterprise-OD margin; city x client); FULFILMENT (total/active bookings, spot vs contractual, adhoc used, fulfilled vs unfulfilled ratios, revenue loss by lane; client-level fulfilment); bidding margin (listings, requirements, bids per requirement); spot bookings (listings with MSA, old vs new flow, contracted vs spot, margin %).
- **LR-Numbers/OD-UPC** https://lookerstudio.google.com/reporting/10a7ec39-4a7f-4cc2-aa09-2f7f1e1fcebc
  LR number for each OD-UPC booking with unique ID, date, city, client, vehicle.
- **POD Tracker & Penalty** https://lookerstudio.google.com/reporting/92563ded-c820-424d-9c2f-5d913dc27eb8
  Scheduled adhoc penalty and report (adhoc used, provisional cost, final paid, penalty, adhoc loss/gain, % schedule replaced by city, client, area; last 62 days); Intra schedule dump by attendance status (last 35 days); stabilization metrics (created/active/completed, unfulfilled %, late reporting %, unstable bookings % by city, month, hub); PAID Booking Tracker (OD-UPC bookings vs final payments done); average POD days; week-on-week scheduled bookings by client/city/hub.
- **TAT Summary New Dashboard** https://lookerstudio.google.com/reporting/cdc57f8f-48d9-416d-aec0-9df01aecb959
  OD UPC summary with payments (trips, FO revenue/cost/margin %, advance, loading, halting, toll, penalty, final payout, yet to pay, actual margin, invoices; from Jan 2026); TAT for every step (booking, advance request, loading, unloading, soft/hard copy, approval, MIS, invoicing) overall, month on month, and trips with any TAT > 5 days; team performance (loading verification, unloading updates, MIS team, POD team); POD ageing (# trips, PODs received/pending, avg POD closure days, ageing buckets); POD/invoice summary by invoice frequency; partner POD TAT. Filters: city, client, lane, booking ID, hub, month.

## 3. MIS, POD and invoicing
- **MIS Tracking Flow - All clients** https://lookerstudio.google.com/reporting/f6b3187b-18d9-4946-ae5c-8c5fbd802298
- **MIS Tracking Flow - 39 clients** https://lookerstudio.google.com/reporting/b5e4e34d-ba40-4fe0-a3cf-42afb45bf17b
- **MIS Tracking Flow - 13 clients** https://lookerstudio.google.com/reporting/c9b38265-043e-471a-9a3e-5171ce758e97
  The three share the same pages and differ only in client scope (all clients / 39 clients / 13 verticals). Pages: POD rejections by source and reason; trip-level TAT dump; supplier bidding by lane (vehicles, revenue, cost, margin %, L1/L2 suppliers, from Oct 2026); Trip to Soft Copy (LR date, unloading date, soft/hard copy pending/received, partner payout status); Trip to MIS status (field-ops, MIS and partner status, ready for MIS/invoicing, invoiced, rejections, TAT); POD++ invoicing setup (All clients only); back-dated bookings funnel; dumps for raw MIS record, invoiced trips, ready-for-invoicing trips, POD documents, trip digitization (freight, loading/unloading, detention, toll, parking, total revenue; last 75 days); UPC revenue summary (tariff type, rates, net weight, revenue per MT); partner document upload summary; Dabur LR summary; order/FO dump; POD details (who updated incidentals, who rejected a POD and why). Filters: unique ID, booking ID, city, vertical, vehicle, status.
- **MIS Rating Dashboard (UPC)** https://lookerstudio.google.com/reporting/f6566387-6c05-4c1c-88bd-8bb742562b4a
  Per MIS person: ready for MIS, created, verified, rejected, TAT (ready to created, created to verified, hrs), rejection %, scores, total score, rating. Monthly sheets Mar'26 and Apr'26 plus a live UPC KPI page for any period.
- **MIS Rating Dashboard (Intra)** https://lookerstudio.google.com/reporting/9c8a6d91-1552-46d7-a728-a352ca7586d3
  One page per month Apr'26 to Sep'26: MIS sent on time %, client acknowledgements %, data completion with accuracy %, trip sheet verification %, score %, rating per MIS person.
- **MIS CENTRAL SUMMARY** https://lookerstudio.google.com/reporting/44ba8fb8-159d-4aaf-8c57-cf446dcb7254
  Intra: total trips by MIS executive, city, vertical; 2023 snapshot sheets (May'23, June'23) of trips verified/updated and POD received per FO.

## 4. Sales, revenue and pricing
- **Sales Dashboard** https://lookerstudio.google.com/reporting/e24d7bd6-a11d-48ad-9708-f5c3a7561d2f
  OD-Local by region (South Chennai, South Bangalore, East & West, AP/TS, North): bookings, revenue, cost and cost spread (min, P25, median, P75, max) by city, tonnage, vehicle (from Jan 2020); Indents and fulfilment (indents, active bookings, fulfilled, fulfilment %, GM % by city, lane, vehicle, month); Month-on-month OD-UPC cost by lane and vehicle (min/avg/median/max cost). Filters: vehicle type, conglomerate, vertical, month, tonnage, city, origin, destination.
- **Sales Dashboard (2nd)** https://lookerstudio.google.com/reporting/121312b0-5569-4017-9bc2-2b476d463897
  Monthly revenue and margin (last 6 months) and current-month run rate by business unit, city, client, business type, trip mode (T-1).
- **Sales Summary** https://lookerstudio.google.com/reporting/961703c2-cfda-4418-b5be-3bad3fd75939
  Monthly revenue, margin, run rate (INR lakhs, T-1) by business unit, city, client, hub, account director, client group; Business and Intra summary (bookings, vehicles, scheduled vehicles, revenue by city, client, hub, vehicle, month; from Jan 2026); OTIF reconciliation (monthly FO revenue vs OTIF revenue by client, city, vertical, BU, INR lakhs); Intra Sch pricing summary (driver pricing model, base salary, working days/hours, fixed distance, extra-km and overtime rates, min calculated cost, cost per booking); Intra Sch MIS status and MIS TAT; Intra Sch payment summary (scheduled vehicles, paid, yet to pay; from Jan 2026); Partner tier analysis (Intra: week-on-week tier movement); SCH vehicle documents (RC status, from Sep 2026).
- **SE-Summary** https://lookerstudio.google.com/reporting/0ff795e7-29ba-42f4-ba45-1e1a520b839f
  Supply executive view: active bookings, fulfilled bookings, fulfilment % and fulfilment score by supply POC, city, client, hub; raw booking-level promised cost and revenue with fulfil flag.
- **Lane Revenue** https://lookerstudio.google.com/reporting/7756f5e8-92a1-402d-a782-d682f1befb70
  OD-Local lane economics: trips, estimated price, provisional cost, margin, margin %, rate by city, lane, client, vehicle; daily and monthly average revenue, cost, margin per lane.
- **Revenue Book Dashboard** https://lookerstudio.google.com/reporting/783608f5-62fa-4bab-8ddd-19097bda625d
  Bookings and revenue excluding vs including DefComm (loose), by BU, city, conglomerate, vertical, business type (last 180 days).
- **Pricing Analysis** https://lookerstudio.google.com/reporting/d65dd6f3-b4ee-4070-a1e8-4cfd8c295da2
  OD UPC bookings, total cost and cost per trip by city, client, lane, month (calculated driver cost); verified scheduled trips cost, trips, average trip cost by city, client, hub, month.
- **MSA & RATE CARD** https://lookerstudio.google.com/reporting/136f28af-7029-4e8f-9dc6-8d410127f303
  Rate cards (dates, status, lanes, freight basis, tariff, rate) and MSAs (status, dates, credit period, frequency, margin) by vertical; expired MSAs; MSAs expiring soon; contracted-lane rate cards (from Jan 2026); active MSAs with no rate card uploaded.

## 5. Supply, partners, clients and cohorts
- **Active Clients Dashboard** https://lookerstudio.google.com/reporting/f72f494c-e518-4dfa-b511-6cb9099462c3
  Active clients by month, city, client; churn (month-end active, churned, added clients and status list); fulfilment metrics (total/active bookings, spot vs contractual, fulfilled/unfulfilled, price, cost, margin); owner vs broker persona (bookings, revenue, cost, owner trip %, margin); city-client-supply POC owner/broker mapping; owner-trip % target vs achievement.
- **Indent Hub** https://lookerstudio.google.com/reporting/ca241578-ca2f-4a0f-8e81-d92e8f6a61ca
  Indents by lane and client (monthly and daily); client-wise report (indents, fulfilled/missed revenue, days since last booking, churn status); ASM view (indents, revenue); sales meetings by salesperson and status; hot leads (score, stage); revenue and margin by client and vertical; fulfilled trips by lane; driver notifications and responses.
- **Indent Hub Dashboard** https://lookerstudio.google.com/reporting/bb94657e-9679-496c-a2a9-cbe6c8c994ae
  Priority lanes and all lanes (indents, fulfilled, revenue, cost, fulfilment %, margin %, driver responses; all lanes from Apr 2026); weekly/monthly indent trends; supplier-wise revenue and cost; supply-demand ratio by lane and month; lane-wise suppliers (verified suppliers, owners vs brokers); owner vs broker margin.
- **Supply Visibility Dashboard** https://lookerstudio.google.com/reporting/f5a39cec-67de-4d8f-b88f-0ed3240409fa
  Client meetings vs indents and fulfilled indents; hot leads; ASM performance (indents, fulfilled, potential vs fulfilled revenue, margin); collections pending and remarks by trip; driver responses to trip notifications; supply engine campaigns (requirements sent, interests, verified partners, app downloads, verifications, bookings).
- **Discovery Metrics (New)** https://lookerstudio.google.com/reporting/93b3838a-ec8a-4b04-be5c-3b572abf416d
  Partner app availability (indents, partners, vehicles placed, partners/vehicles with no booking in 14 days; from 14 Aug 2026); bids funnel (indents, requirements, bids, assigned to lowest bid or not, loss from not picking lowest bid; from 1 Aug 2026); per-partner bids and AI call status; OD-Local and OD-UPC city/date/client metrics (requested, fulfilled, fulfilled via new supply app, revenue, cost, fulfilment %, TAT hours, active transacting partners); booking-level driver status (last 45-90 days); weekly quote response TAT.
- **Intra Vehicle and Partner Cohort Retention** https://lookerstudio.google.com/reporting/7b47ea60-742b-406f-96ab-9ddf96c15330
  Intra partners and vehicles still active by cohort month vs activity month.
- **Cohort OD UPC** https://lookerstudio.google.com/reporting/9af3f8d3-6cf4-464b-9a1e-7441ab53bf98
  OD-UPC partners still active by cohort month vs activity month.
- **Loadster Dashboard** https://lookerstudio.google.com/reporting/4b838154-03fe-4cf9-831c-cb869d6af659
  Loadster (separate marketplace product) weekly orders, fulfilled, cancelled, fulfilment and cancellation rate, GMV, AOV, active customers and drivers, acceptance time/rate, pings per order, driver onboarding and churn, by vehicle type and cancel reason; customer-level and driver-level analysis; daily/weekly/monthly order value.
- **Intra KPIs** https://lookerstudio.google.com/reporting/ed579bad-1df4-4229-98c7-8be9f0fd3e61
  Loadster customer and driver records with KYC status; order-level details and cancel reasons; referrals; fuel card transactions.
- **DM Attendance** https://lookerstudio.google.com/reporting/458b7baa-6985-4945-aab1-c173e8bf03e0
  Intra field-ops scorecard, one page per month from Feb'26: per FO/city/client/hub bookings, active fulfilled %, on-time reporting %, replacement %, null attendance %, total score and rating; day-of-month DM and on-time attendance grids per driver and vehicle.

## 6. Peak and admin
- **2026 Peak - Performance Tracker** https://lookerstudio.google.com/reporting/0949eba7-e824-4f05-bab2-3d1c6b5329f4
  Intra 2 peak tracking: vehicles required vs deployed by date and client; revenue, cost, margin % by client, vertical, city, vehicle. Filters: city, vertical, trip type, contract hours, BU, client.
- **Looker Studio - Usage Report** https://lookerstudio.google.com/reporting/5849ad3d-451c-40db-a5c9-e4dec533b541
  Per dashboard and page: unique users, views, time spent, sessions, monthly views; data sources with status, connector, charts using it, last used.

## Routing hints (dashboard vs query)
- Monthly revenue / margin / run rate by BU, city, client -> Sales Summary or Sales Dashboard (2nd). Margin by lane/hub/vehicle -> LT Ops Report margin pages or Lane Revenue.
- Fulfilment / unfulfilled bookings -> LT Ops Report fulfilment pages, Active Clients Dashboard (fulfilment), SE-Summary.
- On-time, geofence, reporting delay -> Trip Management v1. Advances -> Partner Advance Dashboard / OD UPC Advance Summary. Partner balance / yet to pay -> Partner Balance Amount Dashboard.
- POD, MIS, invoicing status and TAT -> TAT Summary New Dashboard or MIS Tracking Flow. MSAs and rate cards -> MSA & RATE CARD. Client churn -> Active Clients Dashboard.
- Distinct vehicle counts, client-vertical or conglomerate counts, backdated booking counts, onboarding verification status, partner payouts and ledger totals: NO dashboard covers these, so run the query.
