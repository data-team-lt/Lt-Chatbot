-- LT chatbot views: run this whole file in the BigQuery console (location asia-south1).
-- Creates read-only views in lt-supply-app-dev.lt_chatbot from lt-supply-app-dev.warehouse.

-- ---- dim_client ----
CREATE OR REPLACE VIEW `lt-supply-app-dev.lt_chatbot.dim_client`
OPTIONS (description = "Client verticals (the client_name on bookings) with subsidiary, conglomerate and industry. One row per vertical; match case-insensitively on client_key (= LOWER(client_name)). Some verticals have no conglomerate (NULL).") AS
SELECT LOWER(TRIM(client_name)) AS client_key, client_name, vertical_status, subsidiary_name, conglomerate_name, industry
FROM (
  SELECT v.name AS client_name, v.status AS vertical_status, s.name AS subsidiary_name, c.name AS conglomerate_name,
    CASE CAST(c.industry AS STRING)
      WHEN '5669753501777920' THEN 'FMCG'
      WHEN '6197819227504640' THEN '3PL Logistics'
      WHEN '5136211592085504' THEN 'Retail'
      WHEN '5527085790789632' THEN 'Low Credit'
      WHEN '4739815001030656' THEN 'E-Commerce'
      WHEN '5633149106126848' THEN 'Commodities'
      WHEN '6318730509287424' THEN 'Electronics'
      WHEN '6309218700230656' THEN 'Others'
    END AS industry,
    ROW_NUMBER() OVER (PARTITION BY LOWER(TRIM(v.name)) ORDER BY (c.name IS NULL), v.updated_at DESC) AS rn
  FROM `lt-supply-app-dev.warehouse.wh_user_management_vertical` v
  LEFT JOIN `lt-supply-app-dev.warehouse.wh_user_management_subsidiary` s ON v.subsidiary = s.id
  LEFT JOIN `lt-supply-app-dev.warehouse.wh_user_management_conglomerate` c ON s.conglomerate = c.id
)
WHERE rn = 1;

-- ---- dim_hub ----
CREATE OR REPLACE VIEW `lt-supply-app-dev.lt_chatbot.dim_hub`
OPTIONS (description = "Hubs / warehouses. One row per hub_id (hub names are NOT unique, always count distinct hub_id).") AS
SELECT _id AS hub_id, name AS hub_name, city_code, client_id, vertical_code, active AS is_active_hub, latitude, longitude
FROM `lt-supply-app-dev.warehouse.wh_fo_hubs`;

-- ---- dim_business_unit ----
CREATE OR REPLACE VIEW `lt-supply-app-dev.lt_chatbot.dim_business_unit`
OPTIONS (description = "Business-unit mapping (Intra 1 / Intra 2 etc.) per city_code + client_key (client_name, upper-case) + business_type (OD/SCHD) + trip_mode (local/upcountry). Keys are UPPER-case. One row per combination.") AS
SELECT UPPER(city) AS city_code, UPPER(client_name) AS client_key, UPPER(business_type) AS business_type, trip_mode, bu_name, Group_Name AS group_name
FROM (
  SELECT city, client_name, business_type, LOWER(trip_mode) AS trip_mode, bu_name, Group_Name,
    ROW_NUMBER() OVER (PARTITION BY UPPER(city), UPPER(client_name), UPPER(business_type), LOWER(trip_mode) ORDER BY (bu_name IS NULL), key) AS rn
  FROM `lt-supply-app-dev.warehouse.wh_business_unit_mapping_native`
  WHERE city != 'city'
)
WHERE rn = 1;

-- ---- dim_vehicle ----
CREATE OR REPLACE VIEW `lt-supply-app-dev.lt_chatbot.dim_vehicle`
OPTIONS (description = "Vehicle master from the vehicle registry (tonnage, body type, category, fuel). One row per normalised vehicle_number.") AS
SELECT vehicle_number, model, tonnage, body_type, category, fuel_type, vehicle_length, trailer_bed_height
FROM (
  SELECT NULLIF(UPPER(REGEXP_REPLACE(vehicle_number, r'[^A-Za-z0-9]', '')), '') AS vehicle_number, model, tonnage, body_type, category, fuel_type, vehicle_length, trailer_bed_height,
    ROW_NUMBER() OVER (PARTITION BY NULLIF(UPPER(REGEXP_REPLACE(vehicle_number, r'[^A-Za-z0-9]', '')), '') ORDER BY created_at DESC) AS rn
  FROM `lt-supply-app-dev.warehouse.wh_driver_management_vehicle_registry`
)
WHERE vehicle_number IS NOT NULL AND rn = 1;

-- ---- dim_booking ----

CREATE OR REPLACE VIEW `lt-supply-app-dev.lt_chatbot.dim_booking`
OPTIONS (
  description = "Consolidated booking-level fact view combining Local OD, Upcountry OD and Scheduled bookings with standardised vehicle details. One row per source booking."
)
AS

WITH field_ops_booking AS (

  -- ==========================================
  -- LOCAL OD BOOKINGS
  -- ==========================================
  SELECT
    area_id,
    city_code,
    client_name,
    estimated_price,
    extr_final_estimated_price,
    extr_final_provisional_cost,
    extr_final_unfulfilled,
    final_driver_rate,
    hub_id,
    id,
    is_active,

    DATE(TIMESTAMP(DATETIME(pick_up_at, 'Asia/Kolkata'))) AS booking_date,

    vehicle_type,
    vertical_code,
    final_driver_vehicle_number,
    client_listing_id,
    lane_destination,
    lane_source,

    'local' AS trip_mode,
    'OD' AS business_type,

    CAST(NULL AS STRING) AS scheduled_id,
    CAST(NULL AS INT64) AS extr_schd_adhoc_used,
    CAST(NULL AS FLOAT64) AS penalty,
    CAST(NULL AS FLOAT64) AS extr_scheduled_adhoc_loss,
    CAST(NULL AS FLOAT64) AS extr_schd_adhoc_extra_payment,

    generic_tripsheet_id,
    CAST(NULL AS STRING) AS replacement_driver_vehicle_no,
    unique_user_readable_id

  FROM `lt-supply-app-dev.warehouse.wh_fieldops_od_local_bookings`

  UNION ALL

  -- ==========================================
  -- UPCOUNTRY OD BOOKINGS
  -- ==========================================
  SELECT
    area_id,
    city_code,
    client_name,
    estimated_price,
    extr_final_estimated_price,
    extr_final_provisional_cost,
    extr_final_unfulfilled,
    final_driver_rate,
    hub_id,
    id,
    is_active,

    DATE(TIMESTAMP(DATETIME(pick_up_at, 'Asia/Kolkata'))) AS booking_date,

    COALESCE(
      CONCAT(
        CASE
          WHEN LEFT(vehicle_registry_id, 2) = 'SC' THEN 'Standard Container'
          WHEN LEFT(vehicle_registry_id, 2) = 'TP' THEN 'Tata Pickup'
          WHEN LEFT(vehicle_registry_id, 2) = 'OP' THEN 'Open'
          WHEN LEFT(vehicle_registry_id, 2) = 'TL' THEN 'Trailer'
          WHEN LEFT(vehicle_registry_id, 2) = 'HC' THEN 'High Cube'
          ELSE 'Unknown'
        END,
        ' - ',
        CASE
          WHEN SUBSTRING(vehicle_registry_id, 3, 5) LIKE '%XX'
            THEN 'Unknown Ton'
          ELSE CONCAT(
            CAST(SUBSTRING(vehicle_registry_id, 3, 2) AS INT64),
            ' Ton'
          )
        END,
        ' - ',
        CASE
          WHEN RIGHT(vehicle_registry_id, 2) = 'XX'
            THEN 'Unknown Feet'
          ELSE CONCAT(
            CAST(RIGHT(vehicle_registry_id, 2) AS INT64),
            ' Feet'
          )
        END
      ),
      CASE
        WHEN LEFT(vehicle_registry_id, 2) = 'SC' THEN 'Standard Container'
        WHEN LEFT(vehicle_registry_id, 2) = 'TP' THEN 'Tata Pickup'
        WHEN LEFT(vehicle_registry_id, 2) = 'OP' THEN 'Open'
        WHEN LEFT(vehicle_registry_id, 2) = 'TL' THEN 'Trailer'
        WHEN LEFT(vehicle_registry_id, 2) = 'HC' THEN 'High Cube'
        ELSE 'Unknown'
      END
    ) AS vehicle_type,

    vertical_code,
    final_driver_vehicle_number,
    client_listing_id,
    lane_destination,
    lane_source,

    'upcountry' AS trip_mode,
    'OD' AS business_type,

    CAST(NULL AS STRING) AS scheduled_id,
    CAST(NULL AS INT64) AS extr_schd_adhoc_used,
    CAST(NULL AS FLOAT64) AS penalty,
    CAST(NULL AS FLOAT64) AS extr_scheduled_adhoc_loss,
    CAST(NULL AS FLOAT64) AS extr_schd_adhoc_extra_payment,

    CAST(NULL AS STRING) AS generic_tripsheet_id,
    CAST(NULL AS STRING) AS replacement_driver_vehicle_no,
    unique_user_readable_id

  FROM `lt-supply-app-dev.warehouse.wh_fieldops_od_upc_bookings`

  UNION ALL

  -- ==========================================
  -- SCHEDULED BOOKINGS
  -- ==========================================
  SELECT
    area_id,
    city_code,
    client_name,
    estimated_price,
    extr_final_estimated_price,
    extr_final_provisional_cost,
    extr_final_unfulfilled,
    final_driver_rate,
    hub_id,
    id,
    is_active,

    DATE(TIMESTAMP(DATETIME(pick_up_at, 'Asia/Kolkata'))) AS booking_date,

    vehicle_type,
    vertical_code,
    extr_used_vehicle_number AS final_driver_vehicle_number,
    CAST(NULL AS STRING) AS client_listing_id,
    CAST(NULL AS STRING) AS lane_destination,
    CAST(NULL AS STRING) AS lane_source,

    trip_mode,
    'SCHD' AS business_type,

    scheduled_id,
    extr_schd_adhoc_used,
    penalty,
    extr_scheduled_adhoc_loss,
    extr_schd_adhoc_extra_payment,

    generic_tripsheet_id,
    replacement_driver_vehicle_no,
    unique_user_readable_id

  FROM `lt-supply-app-dev.warehouse.wh_fieldops_scheduled_bookings`
),

-- ==========================================
-- HUB AND AREA MAPPING
-- ==========================================
booking_enriched AS (
  SELECT
    a.*,
    b.name AS hub_name,
    c.name AS area_name

  FROM field_ops_booking a

  LEFT JOIN `lt-supply-app-dev.warehouse.wh_fo_hubs` b
    ON a.hub_id = b._id

  LEFT JOIN `lt-supply-app-dev.warehouse.wh_static_fieldops_areas` c
    ON a.area_id = c._id
),

-- ==========================================
-- VEHICLE NUMBER NORMALISATION
-- ==========================================
booking_vehicle AS (
  SELECT
    *,
    NULLIF(
      UPPER(
        REGEXP_REPLACE(
          final_driver_vehicle_number,
          r'[^A-Za-z0-9]',
          ''
        )
      ),
      ''
    ) AS normalized_vehicle_number

  FROM booking_enriched
)

-- ==========================================
-- FINAL BOOKING VIEW
-- ==========================================
SELECT
  DATE(a.booking_date) AS booking_date,

  a.id AS booking_id,
  a.unique_user_readable_id AS unique_id,

  a.scheduled_id,

  a.lane_destination,
  a.lane_source,

  CONCAT(
    a.lane_source,
    ' - ',
    a.lane_destination
  ) AS lane,

  FORMAT_DATE('%Y-%m', a.booking_date) AS booking_year_month,

  LOWER(a.client_name) AS client_name,
  LOWER(a.city_code) AS city_code,

  LOWER(a.hub_name) AS hub_name,
  LOWER(a.area_name) AS area_name,

  LOWER(a.vehicle_type) AS vehicle_type,

  a.business_type,
  a.trip_mode,

  a.final_driver_vehicle_number AS vehicle_number,
  a.normalized_vehicle_number,

  -- Vehicle master attributes
  v.model AS vehicle_model,
  v.tonnage,
  v.body_type,
  v.category AS vehicle_category,
  v.fuel_type,
  v.vehicle_length,
  v.trailer_bed_height,

  -- Financial metrics
  a.estimated_price,
  a.extr_final_estimated_price AS revenue,
  a.extr_final_provisional_cost AS cost,
  a.final_driver_rate,

  a.extr_schd_adhoc_used,
  a.penalty,
  a.extr_scheduled_adhoc_loss,
  a.extr_schd_adhoc_extra_payment,

  -- Booking attributes
  a.is_active,
  a.extr_final_unfulfilled,

  a.vertical_code,
  a.generic_tripsheet_id,
  a.replacement_driver_vehicle_no

FROM booking_vehicle a

LEFT JOIN `lt-supply-app-dev.lt_chatbot.dim_vehicle` v
  ON a.normalized_vehicle_number = v.vehicle_number

WHERE a.booking_date BETWEEN DATE '2025-01-01'
                         AND CURRENT_DATE('Asia/Kolkata');



            


-- ---- onboarding_verifications ----
CREATE OR REPLACE VIEW `lt-supply-app-dev.lt_chatbot.dim_onboarding`
OPTIONS (
    description = "Onboarding verification details joined with OD local, OD upcountry and scheduled booking owner details."
)
AS

WITH onboard AS (
    SELECT 
        a.mobile_number,
        a.status,a.vehicle_number,
        a.verification_type,
        DATE(a.created_on, 'Asia/Kolkata') AS created,
        DATE(a.updated_on, 'Asia/Kolkata') AS updated,
        DATE(a.verified_at, 'Asia/Kolkata') AS verified_at,
        a.verified_by,

        STRING_AGG(DISTINCT b.aadhaar_address, ', ') AS aadhaar_address,
        STRING_AGG(DISTINCT b.aadhaar_name, ', ') AS aadhaar_name,
        STRING_AGG(DISTINCT b.pan_number, ', ') AS pan_numbers,
        STRING_AGG(DISTINCT b.pan_photo, ', ') AS pan_photo,
        STRING_AGG(DISTINCT b.pan_name, ', ') AS pan_name,
        STRING_AGG(DISTINCT b.bank_account_number, ', ') AS bank_account_numbers,
        STRING_AGG(DISTINCT b.bank_name, ', ') AS bank_names,
        STRING_AGG(DISTINCT b.ifsc, ', ') AS ifsc,
        STRING_AGG(DISTINCT b.rc_name, ', ') AS rc_name,
        STRING_AGG(DISTINCT b.rc_photo, ', ') AS rc_photo

    FROM `lt-supply-app-dev.warehouse.wh_onboarding_verification` AS a

    CROSS JOIN UNNEST(a.verification_checklist_id) AS verification_id

    LEFT JOIN `lt-supply-app-dev.warehouse.wh_onboarding_verification_checks` AS b
        ON verification_id = b.id

    LEFT JOIN `warehouse.wh_onboarding_bank_verification` AS c
        ON a.bank_account_verification_id = c.id

    LEFT JOIN `warehouse.wh_onboarding_verification_payloads` AS d
        ON a.verification_payload_id = d.id

    GROUP BY
        a.mobile_number,vehicle_number,
        a.status,
        a.verification_type,
        created,
        updated,
        a.verified_at,
        a.verified_by
),

booking AS (

    -- OD Upcountry
    SELECT
        final_driver_owner_name,
        final_driver_owner_contact AS owner_contact,
        'OD' AS business_type,
        'upcountry' AS trip_mode
    FROM `warehouse.wh_fieldops_od_upc_bookings`

    UNION ALL

    -- OD Local
    SELECT
        final_driver_owner_name,
        final_driver_owner_contact AS owner_contact,
        'OD' AS business_type,
        'local' AS trip_mode
    FROM `warehouse.wh_fieldops_od_local_bookings`

    UNION ALL

    -- Scheduled
    SELECT
        vehicle_owner_name AS final_driver_owner_name,
        vehicle_owner_contact AS owner_contact,
        'SCHD' AS business_type,
        trip_mode
    FROM `warehouse.wh_fieldops_scheduled_bookings`
)

SELECT DISTINCT
    onboard.mobile_number,vehicle_number,
    booking.final_driver_owner_name,
    onboard.status,
    onboard.verification_type,
    onboard.created,
    onboard.updated,
    onboard.verified_at,
    onboard.verified_by,
    onboard.aadhaar_address,
    onboard.aadhaar_name,
    onboard.pan_numbers,onboard.pan_name,onboard.pan_photo,
    onboard.bank_account_numbers,
    onboard.bank_names,
    onboard.ifsc,
    onboard.rc_name,
    onboard.rc_photo,
    booking.business_type,
    booking.trip_mode

FROM onboard

LEFT JOIN booking
    ON CAST(onboard.mobile_number AS STRING) =
       REGEXP_REPLACE(
           CAST(booking.owner_contact AS STRING),
           r'\.0$',
           ''
       );




-- od upc booking payments

CREATE OR REPLACE VIEW `lt-supply-app-dev.lt_chatbot.od_upc_booking_payments`
OPTIONS (
  description = "Booking-level OD Upcountry payments, advances, trip sheet charges, total paid, total cost and outstanding payout."
)
AS

WITH book AS (
  SELECT 
    id AS booking_id,
    unique_user_readable_id AS unique_id,

    DATE(
      CASE 
        WHEN CAST(pick_up_at AS STRING) LIKE '%00:00:00+00%' THEN 
          TIMESTAMP_ADD(
            TIMESTAMP_ADD(
              TIMESTAMP_ADD(TIMESTAMP(pick_up_at), INTERVAL 1 DAY),
              INTERVAL 5 HOUR
            ),
            INTERVAL 30 MINUTE
          )
        ELSE 
          TIMESTAMP_ADD(
            TIMESTAMP_ADD(TIMESTAMP(pick_up_at), INTERVAL 5 HOUR),
            INTERVAL 30 MINUTE
          )
      END
    ) AS booking_date,

    FORMAT_TIMESTAMP(
      '%b-%Y',
      TIMESTAMP_ADD(
        TIMESTAMP_ADD(
          TIMESTAMP_ADD(
            TIMESTAMP(pick_up_at),
            INTERVAL IF(CAST(pick_up_at AS STRING) LIKE '%00:00:00+00%', 1, 0) DAY
          ),
          INTERVAL 5 HOUR
        ),
        INTERVAL 30 MINUTE
      )
    ) AS booking_month_year,

    UPPER(city_code) AS city_code,
    UPPER(client_name) AS client_name,
    CASE WHEN area_id = 'default' THEN 1 ELSE 0 END AS defcome_flag,
    client_id,
    CONCAT('*', client_id, '*') AS client_id_concat,
    final_driver_vehicle_number AS vehicle_number1,
    vehicle_type,
    hub_id,
    final_driver_owner_contact AS partner,
    final_driver_owner_name AS partner_name,
    trip_data_id,
    final_driver_rate AS cost,
    extr_final_estimated_price,
    payment,
    advance_payments,
    CAST(NULL AS STRING) AS generic_tripsheet_id,
    is_active,
    extr_final_unfulfilled

  FROM `lt-supply-app-dev.warehouse.wh_fieldops_od_upc_bookings`
),

hubs AS (
  SELECT name, _id 
  FROM `lt-supply-app-dev.warehouse.wh_fo_hubs`
),

final_table AS (
  SELECT 
    book.booking_id,
    book.booking_month_year,
    book.booking_date,
    book.unique_id,
    book.city_code,
    book.client_name,
    book.defcome_flag,
    book.client_id,
    book.client_id_concat,
    book.vehicle_number1 AS booking_vehicle_number,
    book.vehicle_type,
    hubs.name AS hub_name,
    book.partner,
    book.partner_name,
    book.cost,
    book.generic_tripsheet_id,
    book.extr_final_estimated_price

  FROM book 

  LEFT JOIN hubs 
    ON book.hub_id = hubs._id 

  WHERE is_active = TRUE 
    AND extr_final_unfulfilled = 0
    AND booking_date BETWEEN DATE '2025-01-01' AND CURRENT_DATE()
),

transactions AS (
  SELECT * FROM (
    SELECT *,
      status AS paid_status,
      ROW_NUMBER() OVER(
        PARTITION BY transaction_refrence_id 
        ORDER BY paid_date DESC
      ) AS rn

    FROM `lt-supply-app-dev.warehouse.wh_fieldops_transaction_details`
  )
  WHERE rn = 1
),

payments AS (
  SELECT booking_id, payment_type, id
  FROM `lt-supply-app-dev.warehouse.wh_fieldops_payments`
),

final_transaction_table AS (
  SELECT DISTINCT
    ft.booking_id,
    ft.booking_date,
    ft.booking_month_year,
    ft.city_code,
    ft.hub_name,
    ft.unique_id,
    client_name,
    client_id_concat,
    defcome_flag,
    booking_vehicle_number,
    transactions.vehicle_number AS payment_vehicle_number,
    amount,
    payment_type,
    account_number,
    beneficiary_name,
    ifsc_code,
    transaction_type,
    partner,
    partner_name,
    paid_date,
    transactions.paid_status,
    ft.generic_tripsheet_id,
    ft.vehicle_type,
    ft.cost,
    ft.extr_final_estimated_price

  FROM final_table ft

  LEFT JOIN payments 
    ON ft.booking_id = payments.booking_id

  LEFT JOIN transactions 
    ON payments.id = transactions.transaction_refrence_id
),

booking_tab AS (
  SELECT 
    base.*,
    IFNULL(fuel.fuel_advance, 0) AS fuel_advance,
    fuel.fuel_adv_date,
    IFNULL(cash.cash_advance, 0) AS cash_advance,
    cash.cash_adv_date,
    IFNULL(final.final_payout, 0) AS final_payout,
    final.final_payout_date

  FROM (
    SELECT DISTINCT 
      booking_id,
      booking_date,
      booking_month_year,
      client_name,
      unique_id,
      city_code,
      hub_name,
      booking_vehicle_number,
      vehicle_type,
      client_id_concat,
      partner,
      partner_name,
      generic_tripsheet_id,
      defcome_flag,
      cost,
      extr_final_estimated_price

    FROM final_transaction_table
  ) base

  LEFT JOIN (
    SELECT 
      booking_id,
      MAX(paid_date) AS fuel_adv_date,
      SUM(amount) AS fuel_advance

    FROM final_transaction_table

    WHERE payment_type = 'advance' 
      AND transaction_type = 'fuel_card' 
      AND paid_status = 'paid'

    GROUP BY booking_id
  ) fuel 
    ON base.booking_id = fuel.booking_id

  LEFT JOIN (
    SELECT 
      booking_id,
      MAX(paid_date) AS cash_adv_date,
      SUM(amount) AS cash_advance

    FROM final_transaction_table

    WHERE payment_type = 'advance' 
      AND transaction_type = 'adhoc' 
      AND paid_status = 'paid'

    GROUP BY booking_id
  ) cash 
    ON base.booking_id = cash.booking_id

  LEFT JOIN (
    SELECT 
      booking_id,
      MAX(paid_date) AS final_payout_date,
      SUM(amount) AS final_payout

    FROM final_transaction_table

    WHERE payment_type = 'actual' 
      AND transaction_type = 'adhoc' 
      AND paid_status = 'paid'

    GROUP BY booking_id
  ) final 
    ON base.booking_id = final.booking_id
),

total_paid_total_cost AS (
  SELECT 
    booking_tab.*, 
    generic.status, 
    generic.is_verified, 
    halting_charges,
    other_charges,
    loading_unloading_charges,
    toll_charges,
    tolls,
    toll_and_parking_charges,
    penalty_charges

  FROM booking_tab

  LEFT JOIN `lt-supply-app-dev.warehouse.wh_fieldops_generic_tripsheet` generic 
    ON booking_tab.generic_tripsheet_id = generic.id
)

SELECT
  total_paid_total_cost.* EXCEPT (
    halting_charges,
    other_charges,
    loading_unloading_charges,
    toll_charges,
    tolls,
    toll_and_parking_charges,
    penalty_charges
  ),

  IFNULL(CAST(halting_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) AS halting_charges,
  IFNULL(CAST(other_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) AS other_charges,
  IFNULL(CAST(loading_unloading_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) AS loading_unloading_charges,
  IFNULL(CAST(toll_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) AS toll_charges,
  IFNULL(CAST(tolls[SAFE_OFFSET(0)] AS FLOAT64), 0) AS tolls,
  IFNULL(CAST(toll_and_parking_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) AS toll_and_parking_charges,
  IFNULL(CAST(penalty_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) AS penalty_charges,

  fuel_advance + cash_advance + final_payout AS total_paid,

  cost
    + IFNULL(CAST(halting_charges[SAFE_OFFSET(0)] AS FLOAT64), 0)
    + IFNULL(CAST(other_charges[SAFE_OFFSET(0)] AS FLOAT64), 0)
    + IFNULL(CAST(loading_unloading_charges[SAFE_OFFSET(0)] AS FLOAT64), 0)
    + IFNULL(CAST(toll_charges[SAFE_OFFSET(0)] AS FLOAT64), 0)
    + IFNULL(CAST(tolls[SAFE_OFFSET(0)] AS FLOAT64), 0)
    + IFNULL(CAST(toll_and_parking_charges[SAFE_OFFSET(0)] AS FLOAT64), 0)
    - IFNULL(CAST(penalty_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) AS total_cost,

  CASE
    WHEN final_payout_date IS NOT NULL
      THEN fuel_advance + cash_advance + final_payout
    ELSE 0
  END AS final_paid,

  CASE
    WHEN final_payout_date IS NULL
      THEN
        cost
        + IFNULL(CAST(halting_charges[SAFE_OFFSET(0)] AS FLOAT64), 0)
        + IFNULL(CAST(other_charges[SAFE_OFFSET(0)] AS FLOAT64), 0)
        + IFNULL(CAST(loading_unloading_charges[SAFE_OFFSET(0)] AS FLOAT64), 0)
        + IFNULL(CAST(toll_charges[SAFE_OFFSET(0)] AS FLOAT64), 0)
        + IFNULL(CAST(tolls[SAFE_OFFSET(0)] AS FLOAT64), 0)
        + IFNULL(CAST(toll_and_parking_charges[SAFE_OFFSET(0)] AS FLOAT64), 0)
        - IFNULL(CAST(penalty_charges[SAFE_OFFSET(0)] AS FLOAT64), 0)
        - IFNULL(fuel_advance, 0)
        - IFNULL(cash_advance, 0)
        - IFNULL(final_payout, 0)
    ELSE 0
  END AS yet_to_be_paid

FROM total_paid_total_cost;



-- od local booking payments

CREATE OR REPLACE VIEW `lt-supply-app-dev.lt_chatbot.od_local_booking_payments`
OPTIONS (
  description = "Booking-level OD Local payments, advances, trip sheet charges, total paid, total cost and outstanding payout."
)
AS

WITH book AS (

  SELECT 
    id AS booking_id,
    unique_user_readable_id AS unique_id,
    DATE(
      CASE 
        WHEN CAST(pick_up_at AS STRING) LIKE '%00:00:00+00%' THEN 
          TIMESTAMP_ADD(
            TIMESTAMP_ADD(
              TIMESTAMP_ADD(TIMESTAMP(pick_up_at), INTERVAL 1 DAY),
              INTERVAL 5 HOUR
            ),
            INTERVAL 30 MINUTE
          ) 
        ELSE 
          TIMESTAMP_ADD(
            TIMESTAMP_ADD(TIMESTAMP(pick_up_at), INTERVAL 5 HOUR),
            INTERVAL 30 MINUTE
          ) 
      END
    ) AS booking_date,

    FORMAT_TIMESTAMP(
      '%b-%Y',
      TIMESTAMP_ADD(
        TIMESTAMP_ADD(
          TIMESTAMP_ADD(
            TIMESTAMP(pick_up_at),
            INTERVAL IF(CAST(pick_up_at AS STRING) LIKE '%00:00:00+00%', 1, 0) DAY
          ),
          INTERVAL 5 HOUR
        ),
        INTERVAL 30 MINUTE
      )
    ) AS booking_month_year,

    UPPER(city_code) AS city_code,
    UPPER(client_name) AS client_name,
    CASE WHEN area_id = 'default' THEN 1 ELSE 0 END AS defcome_flag,
    client_id,
    CONCAT('*', client_id, '*') AS client_id_concat,
    final_driver_vehicle_number AS vehicle_number1,
    vehicle_type,
    hub_id,
    final_driver_owner_contact AS partner,
    final_driver_owner_name AS partner_name,
    trip_data_id,
    final_driver_rate AS cost,
    extr_final_estimated_price,
    payment,
    advance_payments,
    generic_tripsheet_id,
    is_active,
    extr_final_unfulfilled

  FROM `warehouse.wh_fieldops_od_local_bookings`
),

hubs AS (
  SELECT name, _id 
  FROM `warehouse.wh_fo_hubs`
),

final_table AS (
  SELECT 
    book.booking_id,
    book.booking_month_year,
    book.booking_date,
    book.unique_id,
    book.city_code,
    book.client_name,
    book.defcome_flag,
    book.client_id,
    book.client_id_concat,
    book.vehicle_number1 AS booking_vehicle_number,
    book.vehicle_type,
    hubs.name AS hub_name,
    book.partner,
    book.partner_name,
    book.cost,
    book.generic_tripsheet_id,
    book.extr_final_estimated_price

  FROM book 
  LEFT JOIN hubs 
    ON book.hub_id = hubs._id 

  WHERE is_active = TRUE 
    AND extr_final_unfulfilled = 0
    AND booking_date BETWEEN '2026-10-01' AND CURRENT_DATE()
),

transactions AS (
  SELECT * 
  FROM (
    SELECT *,
           status AS paid_status,
           ROW_NUMBER() OVER (
             PARTITION BY transaction_refrence_id 
             ORDER BY paid_date DESC
           ) AS rn
    FROM `warehouse.wh_fieldops_transaction_details`
  )
  WHERE rn = 1
),

payments AS (
  SELECT booking_id, payment_type, id
  FROM `warehouse.wh_fieldops_payments`
),

final_transaction_table AS (
  SELECT DISTINCT
    ft.booking_id,
    ft.booking_date,
    ft.booking_month_year,
    ft.city_code,
    ft.hub_name,
    ft.unique_id,
    client_name,
    client_id_concat,
    defcome_flag,
    booking_vehicle_number,
    transactions.vehicle_number AS payment_vehicle_number,
    amount,
    payment_type,
    transaction_type,
    partner,
    partner_name,
    paid_date,
    transactions.paid_status,
    ft.generic_tripsheet_id,
    ft.vehicle_type,
    ft.cost,
    ft.extr_final_estimated_price

  FROM final_table ft
  LEFT JOIN payments 
    ON ft.booking_id = payments.booking_id
  LEFT JOIN transactions 
    ON payments.id = transactions.transaction_refrence_id
),

booking_tab AS (
  SELECT 
    base.*,
    IFNULL(fuel.fuel_advance, 0) AS fuel_advance,
    fuel.fuel_adv_date,
    IFNULL(cash.cash_advance, 0) AS cash_advance,
    cash.cash_adv_date,
    IFNULL(final.final_payout, 0) AS final_payout,
    final.final_payout_date

  FROM (
    SELECT DISTINCT 
      booking_id,
      booking_date,
      booking_month_year,
      client_name,
      unique_id,
      city_code,
      hub_name,
      booking_vehicle_number,
      vehicle_type,
      client_id_concat,
      partner,
      partner_name,
      generic_tripsheet_id,
      defcome_flag,
      cost,
      extr_final_estimated_price
    FROM final_transaction_table
  ) base

  LEFT JOIN (
    SELECT 
      booking_id,
      MAX(paid_date) AS fuel_adv_date,
      SUM(amount) AS fuel_advance
    FROM final_transaction_table
    WHERE payment_type = 'advance' 
      AND transaction_type = 'fuel_card' 
      AND paid_status = 'paid'
    GROUP BY booking_id
  ) fuel 
    ON base.booking_id = fuel.booking_id

  LEFT JOIN (
    SELECT 
      booking_id,
      MAX(paid_date) AS cash_adv_date,
      SUM(amount) AS cash_advance
    FROM final_transaction_table
    WHERE payment_type = 'advance' 
      AND transaction_type = 'adhoc' 
      AND paid_status = 'paid'
    GROUP BY booking_id
  ) cash 
    ON base.booking_id = cash.booking_id

  LEFT JOIN (
    SELECT 
      booking_id,
      MAX(paid_date) AS final_payout_date,
      SUM(amount) AS final_payout
    FROM final_transaction_table
    WHERE payment_type = 'actual' 
      AND transaction_type = 'adhoc' 
      AND paid_status = 'paid'
    GROUP BY booking_id
  ) final 
    ON base.booking_id = final.booking_id
),

total_paid_total_cost AS (
  SELECT 
    booking_tab.*, 
    generic.status, 
    generic.is_verified, 
    halting_charges,
    other_charges,
    loading_unloading_charges,
    toll_charges,
    tolls,
    toll_and_parking_charges,
    penalty_charges

  FROM booking_tab
  LEFT JOIN `warehouse.wh_fieldops_generic_tripsheet` generic 
    ON booking_tab.generic_tripsheet_id = generic.id
)

SELECT  
  total_paid_total_cost.*, 

  fuel_advance + cash_advance + final_payout AS total_paid,

  cost +
    IFNULL(CAST(halting_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) +
    IFNULL(CAST(other_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) +
    IFNULL(CAST(loading_unloading_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) +
    IFNULL(CAST(toll_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) +
    IFNULL(CAST(tolls[SAFE_OFFSET(0)] AS FLOAT64), 0) +
    IFNULL(CAST(toll_and_parking_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) -
    IFNULL(CAST(penalty_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) AS total_cost,

  CASE 
    WHEN final_payout_date IS NOT NULL 
      THEN fuel_advance + cash_advance + final_payout
    ELSE 0 
  END AS final_paid,

  CASE 
    WHEN final_payout_date IS NULL THEN 
      cost +
      IFNULL(CAST(halting_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) +
      IFNULL(CAST(other_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) +
      IFNULL(CAST(loading_unloading_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) +
      IFNULL(CAST(toll_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) +
      IFNULL(CAST(tolls[SAFE_OFFSET(0)] AS FLOAT64), 0) +
      IFNULL(CAST(toll_and_parking_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) +
      IFNULL(CAST(toll_and_parking_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) -
      IFNULL(CAST(penalty_charges[SAFE_OFFSET(0)] AS FLOAT64), 0) -
      IFNULL(fuel_advance, 0) -
      IFNULL(cash_advance, 0) -
      IFNULL(final_payout, 0)
    ELSE 0 
  END AS yet_to_be_paid

FROM total_paid_total_cost
WHERE cash_adv_date IS NOT NULL;


-- dim_schedule_extra_expenses --


CREATE OR REPLACE VIEW `lt-supply-app-dev.lt_chatbot.dim_schedule_extra_expenses`
OPTIONS (
  description = "Extra expenses with expense creation date, booking/service date, and service month."
)
AS

SELECT 
    DATE(DATETIME(a.created_at, 'Asia/Kolkata')) AS expense_created_date,
    a.partner_number,
    a.requested_source,
    b.name AS expense_type,
    a.amount,
    a.city,
    b.name as extra_expense_type,
    ROUND(a.deduction_fee, 2) AS deduction_fee,
    a.status,
    DATE(DATETIME(a.date, 'Asia/Kolkata')) AS booking_date,
    FORMAT_DATE(
        '%Y-%m',
        DATE(DATETIME(a.date, 'Asia/Kolkata'))
    ) AS service_month,
    a.vehicle_number

FROM `warehouse.wh_fieldops_driverextraexpence` AS a

LEFT JOIN `lt-supply-app-dev.warehouse.wh_static_fieldops_driver_extra_expense_types` AS b 
    ON a.expence_type = b._id

WHERE DATE(DATETIME(a.date, 'Asia/Kolkata'))
      BETWEEN DATE '2025-01-01' AND CURRENT_DATE('Asia/Kolkata');

---scheduled local payments---
CREATE OR REPLACE VIEW `lt-supply-app-dev.lt_chatbot.scheduled_local_payments`
OPTIONS (
    description = "Monthly scheduled local booking, vehicle ,client and partner-level payment ledger breakdown, categorised into debit, credit and neutral amounts, with payment status(Paid or Not Paid)."
)
AS
WITH booking_history AS (
    -- First and latest booking date for each partner
    SELECT
        REGEXP_REPLACE(
            CAST(vehicle_owner_contact AS STRING),
            r'\.0$',
            ''
        ) AS partner_number,

        MIN(DATE(TIMESTAMP(pick_up_at), 'Asia/Kolkata')) AS first_booking_date,
        MAX(DATE(TIMESTAMP(pick_up_at), 'Asia/Kolkata')) AS last_booking_date

    FROM `warehouse.wh_fieldops_scheduled_bookings`

    WHERE is_active = TRUE
      AND extr_final_unfulfilled = 0
      AND DATE(TIMESTAMP(pick_up_at), 'Asia/Kolkata')
          <= CURRENT_DATE('Asia/Kolkata')

    GROUP BY 1
),

booking AS (
    -- Monthly scheduled booking data at partner + vehicle + client level
    SELECT
        FORMAT_DATE(
            '%Y-%m',
            DATE(TIMESTAMP(a.pick_up_at), 'Asia/Kolkata')
        ) AS year_month,

        LOWER(TRIM(a.client_name)) AS client_name,

        REGEXP_REPLACE(
            CAST(a.vehicle_owner_contact AS STRING),
            r'\.0$',
            ''
        ) AS partner_number,

        a.client_id,

        UPPER(REGEXP_REPLACE(
            CAST(a.extr_used_vehicle_number AS STRING),
            r'[^A-Za-z0-9]',
            ''
        )) AS vehicle_number,

        SUM(a.extr_final_provisional_cost) AS total_provisional_cost,
        SUM(a.extr_final_estimated_price) AS extr_final_estimated_price,
        COUNT(a.id) AS trips

    FROM `warehouse.wh_fieldops_scheduled_bookings` a

    WHERE a.is_active = TRUE
      AND a.extr_final_unfulfilled = 0
      AND DATE(TIMESTAMP(a.pick_up_at), 'Asia/Kolkata')
          BETWEEN DATE '2026-01-01'
          AND CURRENT_DATE('Asia/Kolkata')
      AND LOWER(a.trip_mode) = 'local'

    GROUP BY 1, 2, 3, 4, 5
),

payments AS (
    -- Monthly ledger amounts by partner + vehicle + client
    SELECT
        FORMAT_DATE(
            '%Y-%m',
            DATE(record_date)
        ) AS year_month,

        REGEXP_REPLACE(
            CAST(partner_number AS STRING),
            r'\.0$',
            ''
        ) AS partner_number,

        UPPER(REGEXP_REPLACE(
            CAST(vehicle_number AS STRING),
            r'[^A-Za-z0-9]',
            ''
        )) AS vehicle_number,

        client_id,

        -- DEBIT BREAKDOWN

        SUM(IF(record_type = 'unloading_charges' AND type = 'debit', amount, 0))
            AS debit_unloading_charge,

        SUM(IF(record_type = 'toll_and_parking' AND type = 'debit', amount, 0))
            AS debit_toll_and_parking,

        SUM(IF(record_type = 'toll' AND type = 'debit', amount, 0))
            AS debit_toll,

        SUM(IF(record_type = 'retention' AND type = 'debit', amount, 0))
            AS debit_retention,

        SUM(IF(record_type = 'parking' AND type = 'debit', amount, 0))
            AS debit_parking,

        SUM(IF(record_type = 'outstanding' AND type = 'debit', amount, 0))
            AS debit_outstanding,

        SUM(IF(record_type = 'labour_handling' AND type = 'debit', amount, 0))
            AS debit_labour_handling,

        SUM(IF(record_type = 'bill_amount' AND type = 'debit', amount, 0))
            AS debit_bill_amount,

        -- CREDIT BREAKDOWN

        SUM(IF(record_type = 'processing_fee' AND type = 'credit', amount, 0))
            AS credit_processing_fee,

        SUM(IF(record_type = 'penalty' AND type = 'credit', amount, 0))
            AS credit_penalty,

        SUM(IF(record_type = 'outstanding' AND type = 'credit', amount, 0))
            AS credit_outstanding,

        SUM(IF(record_type = 'nullify' AND type = 'credit', amount, 0))
            AS credit_nullify,

        SUM(IF(record_type = 'loan_payment' AND type = 'credit', amount, 0))
            AS credit_loan_payment,

        SUM(IF(record_type = 'invoice_amount' AND type = 'credit', amount, 0))
            AS credit_invoice_amount,

        SUM(IF(record_type = 'invoice_adjustment' AND type = 'credit', amount, 0))
            AS credit_invoice_adjustment,

        SUM(IF(record_type = 'gps_deposit' AND type = 'credit', amount, 0))
            AS credit_gps_deposit,

        SUM(IF(record_type = 'fuel_card' AND type = 'credit', amount, 0))
            AS credit_fuel_card,

        SUM(IF(record_type = 'dm_penalty' AND type = 'credit', amount, 0))
            AS credit_dm_penalty,

        SUM(IF(record_type = 'client_penalty' AND type = 'credit', amount, 0))
            AS credit_client_penalty,

        SUM(IF(record_type = 'asset_deduction' AND type = 'credit', amount, 0))
            AS credit_asset_deduction,

        SUM(IF(record_type = 'advance' AND type = 'credit', amount, 0))
            AS credit_advance,

        -- NEUTRAL BREAKDOWN

        SUM(IF(record_type = 'surplus_bonus' AND type = 'neutral', amount, 0))
            AS neutral_surplus_bonus,

        SUM(IF(record_type = 'deduction_fee' AND type = 'neutral', amount, 0))
            AS neutral_deduction_fee,

        SUM(IF(record_type = 'balance' AND type = 'neutral', amount, 0))
            AS neutral_balance,

        SUM(IF(record_type = 'asset_reimbursement' AND type = 'neutral', amount, 0))
            AS neutral_asset_reimbursement

    FROM `warehouse.wh_payments_ledger`

    GROUP BY 1, 2, 3, 4
)

SELECT
    b.year_month,
    b.partner_number,
    b.vehicle_number,
    b.client_name,
    b.trips,
    b.total_provisional_cost,
    b.extr_final_estimated_price,

    -- DEBIT AMOUNTS

    COALESCE(p.debit_unloading_charge, 0) AS debit_unloading_charge,
    COALESCE(p.debit_toll_and_parking, 0) AS debit_toll_and_parking,
    COALESCE(p.debit_toll, 0) AS debit_toll,
    COALESCE(p.debit_retention, 0) AS debit_retention,
    COALESCE(p.debit_parking, 0) AS debit_parking,
    COALESCE(p.debit_outstanding, 0) AS debit_outstanding,
    COALESCE(p.debit_labour_handling, 0) AS debit_labour_handling,
    COALESCE(p.debit_bill_amount, 0) AS debit_bill_amount,

    -- CREDIT AMOUNTS

    COALESCE(p.credit_processing_fee, 0) AS credit_processing_fee,
    COALESCE(p.credit_penalty, 0) AS credit_penalty,
    COALESCE(p.credit_outstanding, 0) AS credit_outstanding,
    COALESCE(p.credit_nullify, 0) AS credit_nullify,
    COALESCE(p.credit_loan_payment, 0) AS credit_loan_payment,
    COALESCE(p.credit_invoice_amount, 0) AS credit_invoice_amount,
    COALESCE(p.credit_invoice_adjustment, 0) AS credit_invoice_adjustment,
    COALESCE(p.credit_gps_deposit, 0) AS credit_gps_deposit,
    COALESCE(p.credit_fuel_card, 0) AS credit_fuel_card,
    COALESCE(p.credit_dm_penalty, 0) AS credit_dm_penalty,
    COALESCE(p.credit_client_penalty, 0) AS credit_client_penalty,
    COALESCE(p.credit_asset_deduction, 0) AS credit_asset_deduction,
    COALESCE(p.credit_advance, 0) AS credit_advance,

    -- NEUTRAL AMOUNTS

    COALESCE(p.neutral_surplus_bonus, 0) AS neutral_surplus_bonus,
    COALESCE(p.neutral_deduction_fee, 0) AS neutral_deduction_fee,
    COALESCE(p.neutral_balance, 0) AS neutral_balance,
    COALESCE(p.neutral_asset_reimbursement, 0) AS neutral_asset_reimbursement,
    CASE
    WHEN debit_bill_amount != 0 THEN 'Paid'
    ELSE 'Not Paid'
END AS payment_status

FROM booking b

LEFT JOIN payments p
    ON b.partner_number = p.partner_number
   AND b.vehicle_number = p.vehicle_number
   AND CAST(b.client_id AS STRING) = CAST(p.client_id AS STRING)
   AND b.year_month = p.year_month

LEFT JOIN booking_history bh
    ON b.partner_number = bh.partner_number
    where b.year_month >= '2025-01' --and b.vehicle_number='DD01V9123'

ORDER BY
    b.year_month,
    b.partner_number,
    b.vehicle_number;

      

-- ---- payments_ledger ----
CREATE OR REPLACE VIEW `lt-supply-app-dev.lt_chatbot.payments_ledger`
OPTIONS (description = "Partner ledger entries (advance, penalty, processing_fee, invoice_amount, bill_amount, outstanding, fuel_card, toll_and_parking, retention, loan_payment, etc.). record_type tells the entry kind. partner_key is hashed.") AS
SELECT id AS ledger_id, TO_HEX(SHA256(CAST(partner_number AS STRING))) AS partner_key, NULLIF(UPPER(REGEXP_REPLACE(vehicle_number, r'[^A-Za-z0-9]', '')), '') AS vehicle_number,
  DATE(record_date, 'Asia/Kolkata') AS record_date, FORMAT_DATE('%Y-%m', DATE(record_date, 'Asia/Kolkata')) AS record_month,
  record_type, type, amount, is_settlement, reference_id, client_id
FROM `lt-supply-app-dev.warehouse.wh_payments_ledger`
WHERE DATE(record_date, 'Asia/Kolkata') >= DATE '2025-01-01';
