# LT data chatbot: BigQuery views (lt_chatbot dataset)

**Space:** Data Warehousing & Analytics – Data Space
**Owner:** Varun (Supply / Finance Analytics)
**Status:** MVP. Views validated by dry-run on 2026-11-19 (9 views); not yet created in BigQuery. Scope: active fulfilled bookings only, data from 1 Jan 2025.

## 1. Purpose

An internal chat interface where LetsTransport staff ask questions in plain English and get answers from BigQuery. The bot writes SQL, runs it read-only, and shows the SQL, a results table and a CSV download with each answer.

To keep it safe and accurate, the bot only reads a curated dataset, `lt-supply-app-dev.lt_chatbot`, made of views over `lt-supply-app-dev.warehouse`. It never touches `warehouse` directly.

## 2. Architecture

| Layer | Choice |
|---|---|
| UI | Streamlit chat app (`bq_chat/app.py`) |
| Model | Claude via the Anthropic API (`claude-sonnet-5-5`), with tools `run_sql`, `get_schema`, `list_tables` |
| Data access | BigQuery, SELECT-only, 50 GB scan cap per query, 500-row cap, blocklist of sensitive table names |
| Knowledge base | `context.md` injected into the system prompt (standing rules, table guide, example queries) |
| Audit | `query_log.jsonl`: user, question, SQL, errors, GB scanned |

## 3. Standing rules built into the views

- `bookings` counts only **active and fulfilled** bookings (`is_active = TRUE AND extr_final_unfulfilled = 0`).
- All dates are bucketed in **IST** (`trip_date`, `trip_month` = YYYY-MM).
- **Loose bookings are not included** in this first version.
- **Data starts 1 Jan 2025.** Anything earlier is excluded from every view.
- Vehicle numbers are normalised: upper-case, letters and digits only.
- **Segments:** Intra = local trips (SCHD local + OD local); MM = upcountry trips (SCHD upc + OD upc).
- **Diptab vehicle:** Diptab is the owner on at least 50% of the vehicle's trips that month.
- No PII: phone numbers, bank details and Aadhaar-type fields are excluded; partner phone numbers are replaced by a hashed `partner_key`.

## 4. View catalogue (9 views)

### Booking view
| View | Grain | Notes |
|---|---|---|
| `bookings` | One row per booking | **Main view.** Scheduled + OD local + OD upcountry, **active and fulfilled only**, trips from 1 Jan 2025. Includes business_line (SCHD / OD_LOCAL / OD_UPC), segment, trip_date, trip_month, created_date, is_backdated, city_code, hub, client_name, conglomerate, industry, business unit, vehicle_number, owner, is_diptab_owner_trip, estimated_price, provisional_cost, tripsheet_id. |

### Lookup views
| View | Notes |
|---|---|
| `dim_client` | Client vertical -> subsidiary -> conglomerate -> industry. Match on lower-case client key. |
| `dim_hub` | Hubs. Hub names are not unique: always count distinct `hub_id`. |
| `dim_business_unit` | Intra 1, Intra 2, UPC, Low Credit, PTL per city + client + business type + trip mode. |
| `dim_vehicle` | Tonnage, body type, category, fuel type per vehicle. |

### Onboarding and payments
| View | Notes |
|---|---|
| `onboarding_verifications` | Vehicle / owner / driver verification: status, document-group statuses, penny-test (bank) status, rejection reasons, hours to verify, vehicle attributes. |
| `booking_payments` | Advances and payments against bookings. Use `payment_status = 'PAID'` for money paid. |
| `partner_payouts` | Payout approvals per trip (halting, loading, toll, penalty, platform fee). |
| `payments_ledger` | Partner ledger entries by `record_type` (advance, penalty, processing_fee, outstanding, etc.). |

Onboarding, booking payments, partner payouts and the ledger keep rows from 1 Jan 2025 (by created date; ledger by record date).

### Parked for later (not in the SQL file)
`bookings_all_status` (merged into `bookings`, which is now active-fulfilled only), `vehicle_monthly`, `loose_bookings`, `tripsheets`, `trip_invoicing`, and three stale-source views (`driver_payments`, `receivables_invoices`, `client_invoice_payments`).

## 5. Validation (2026-11-18, before the scope change)

- All 9 current views pass a BigQuery dry run (2026-11-19); `bookings` scans about 600 MB.
- October 2026 `bookings`: 87,416 bookings, 9,565 distinct vehicles, 7,019 backdated. Booking IDs are unique across the three booking tables. (These are higher than the 87,143 / 9,554 / 6,750 reported on 17 Nov because of late entries since.)
- October conglomerate coverage: 100%. Business-unit coverage: 94%.

## 6. Setup steps

1. Create the views: run `lt_chatbot_views.sql` in the BigQuery console (location asia-south1). It creates the dimension views first, then the rest.
2. In dataset `warehouse` go to Sharing -> Authorize datasets and add `lt_chatbot`.
3. Give the chatbot's service account BigQuery Data Viewer on `lt_chatbot` only, plus BigQuery Job User on the project.
4. Set `BQ_DATASET=lt_chatbot` in the app's `.env` (done) and connect with the service account key file (`BQ_KEY_FILE`).
5. Put the app behind Google sign-in before sharing with the org.

## 7. Known limitations

- `wh_fieldops_all_bookings` is a periodic snapshot that is sometimes deleted and rebuilt, so the views do not use it.
- Recent months move as late bookings are entered or deactivated (backdated counts for the last 1-2 months change daily).
- 6% of October bookings have no business-unit mapping.
- Payment, payout and onboarding views are filtered by created date, so a record created in 2024 but paid in 2025 is excluded.
- `estimated_price` and `provisional_cost` come from the booking tables' `extr_final_estimated_price` and `extr_final_provisional_cost` columns and are estimates, not invoiced revenue.

## 8. Next steps

- Create the views and switch the app to `lt_chatbot`.
- Add the parked views (loose bookings, vehicle monthly, tripsheets, invoicing) when needed.
- Compare chatbot answers with known figures (for example October 2026 vehicle counts).
- Move to a read-only service account and deploy behind Google SSO.

## Appendix: SQL to create the views

See `lt_chatbot_views.sql` (9 views) in the project folder.
