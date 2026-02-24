-- =============================================================
-- FILE: 05_tasks.sql
-- PURPOSE: Task tree — parent cleans data, child aggregates
-- RUN AFTER: 04_streams.sql
-- ARCHITECTURE:
--   TASK_CLEAN_ORDERS (runs every 1 min, parent)
--       └── TASK_AGGREGATE_ORDERS (runs after parent succeeds)
-- =============================================================

USE ROLE      SYSADMIN;
USE DATABASE  RETAIL_PIPELINE;
USE SCHEMA    ORDERS;
USE WAREHOUSE PROCESS_WH;

-- =============================================================
-- SECTION 1: PARENT TASK — Clean and validate raw orders
-- Reads from RAW_ORDERS_STREAM, writes to CLEAN_ORDERS
-- and REJECTED_ORDERS
-- Runs every 1 minute, only if stream has data
-- =============================================================
CREATE OR REPLACE TASK TASK_CLEAN_ORDERS
    WAREHOUSE = PROCESS_WH
    SCHEDULE  = '1 MINUTE'
    WHEN SYSTEM$STREAM_HAS_DATA('RAW_ORDERS_STREAM')
    COMMENT = 'Parent task: validates raw orders, routes to clean or rejected table'
AS
BEGIN

    -- INSERT valid rows into CLEAN_ORDERS
    INSERT INTO CLEAN_ORDERS (
        ORDER_ID, CUSTOMER_ID, CUSTOMER_NAME, CUSTOMER_EMAIL,
        PRODUCT_ID, PRODUCT_NAME, CATEGORY,
        QUANTITY, UNIT_PRICE, ORDER_TOTAL,
        ORDER_DATE, SHIPPING_STATE, STATUS
    )
    SELECT
        ORDER_ID,
        CUSTOMER_ID,
        TRIM(CUSTOMER_NAME),
        LOWER(TRIM(CUSTOMER_EMAIL)),
        PRODUCT_ID,
        TRIM(PRODUCT_NAME),
        UPPER(TRIM(CATEGORY)),
        TRY_TO_NUMBER(QUANTITY)::INT,
        TRY_TO_DECIMAL(UNIT_PRICE, 10, 2),
        -- Computed column
        TRY_TO_NUMBER(QUANTITY) * TRY_TO_DECIMAL(UNIT_PRICE, 10, 2),
        TRY_TO_DATE(ORDER_DATE, 'YYYY-MM-DD'),
        UPPER(TRIM(SHIPPING_STATE)),
        UPPER(TRIM(STATUS))
    FROM RAW_ORDERS_STREAM
    WHERE METADATA$ACTION = 'INSERT'
      -- Validation rules
      AND ORDER_ID    IS NOT NULL
      AND CUSTOMER_ID IS NOT NULL
      AND TRY_TO_NUMBER(QUANTITY)           IS NOT NULL
      AND TRY_TO_NUMBER(QUANTITY)           > 0
      AND TRY_TO_DECIMAL(UNIT_PRICE, 10, 2) IS NOT NULL
      AND TRY_TO_DECIMAL(UNIT_PRICE, 10, 2) > 0
      AND TRY_TO_DATE(ORDER_DATE, 'YYYY-MM-DD') IS NOT NULL
      -- Prevent duplicates
      AND ORDER_ID NOT IN (SELECT ORDER_ID FROM CLEAN_ORDERS);


    -- INSERT invalid rows into REJECTED_ORDERS
    INSERT INTO REJECTED_ORDERS (ORDER_ID, RAW_RECORD, REJECTION_REASON)
    SELECT
        ORDER_ID,
        OBJECT_CONSTRUCT(
            'order_id',       ORDER_ID,
            'customer_id',    CUSTOMER_ID,
            'quantity',       QUANTITY,
            'unit_price',     UNIT_PRICE,
            'order_date',     ORDER_DATE,
            'load_timestamp', LOAD_TIMESTAMP::VARCHAR
        )::VARIANT,
        CASE
            WHEN ORDER_ID    IS NULL THEN 'Missing ORDER_ID'
            WHEN CUSTOMER_ID IS NULL THEN 'Missing CUSTOMER_ID'
            WHEN TRY_TO_NUMBER(QUANTITY) IS NULL            THEN 'Invalid QUANTITY — not numeric'
            WHEN TRY_TO_NUMBER(QUANTITY) <= 0               THEN 'Invalid QUANTITY — must be > 0'
            WHEN TRY_TO_DECIMAL(UNIT_PRICE,10,2) IS NULL    THEN 'Invalid UNIT_PRICE — not numeric'
            WHEN TRY_TO_DECIMAL(UNIT_PRICE,10,2) <= 0       THEN 'Invalid UNIT_PRICE — must be > 0'
            WHEN TRY_TO_DATE(ORDER_DATE,'YYYY-MM-DD') IS NULL THEN 'Invalid ORDER_DATE format'
            ELSE 'Unknown validation failure'
        END
    FROM RAW_ORDERS_STREAM
    WHERE METADATA$ACTION = 'INSERT'
      AND (
            ORDER_ID    IS NULL
        OR  CUSTOMER_ID IS NULL
        OR  TRY_TO_NUMBER(QUANTITY)            IS NULL
        OR  TRY_TO_NUMBER(QUANTITY)            <= 0
        OR  TRY_TO_DECIMAL(UNIT_PRICE, 10, 2)  IS NULL
        OR  TRY_TO_DECIMAL(UNIT_PRICE, 10, 2)  <= 0
        OR  TRY_TO_DATE(ORDER_DATE, 'YYYY-MM-DD') IS NULL
      );

END;


-- =============================================================
-- SECTION 2: CHILD TASK — Aggregate clean orders
-- Runs automatically AFTER TASK_CLEAN_ORDERS succeeds
-- Reads from CLEAN_ORDERS_STREAM, upserts into ORDER_AGGREGATES
-- =============================================================
CREATE OR REPLACE TASK TASK_AGGREGATE_ORDERS
    WAREHOUSE = PROCESS_WH
    AFTER     TASK_CLEAN_ORDERS      -- dependency: only runs if parent succeeded
    WHEN SYSTEM$STREAM_HAS_DATA('CLEAN_ORDERS_STREAM')
    COMMENT = 'Child task: aggregates clean orders into daily category summaries'
AS
MERGE INTO ORDER_AGGREGATES AS target
USING (
    -- Compute new aggregates from stream data
    SELECT
        ORDER_DATE                  AS AGG_DATE,
        CATEGORY,
        COUNT(*)                    AS TOTAL_ORDERS,
        SUM(ORDER_TOTAL)            AS TOTAL_REVENUE,
        AVG(ORDER_TOTAL)            AS AVG_ORDER_VALUE,
        SUM(QUANTITY)               AS TOTAL_ITEMS_SOLD
    FROM CLEAN_ORDERS_STREAM
    WHERE METADATA$ACTION = 'INSERT'
    GROUP BY ORDER_DATE, CATEGORY
) AS source
ON  target.AGG_DATE  = source.AGG_DATE
AND target.CATEGORY  = source.CATEGORY

-- Update existing aggregates
WHEN MATCHED THEN UPDATE SET
    target.TOTAL_ORDERS     = target.TOTAL_ORDERS     + source.TOTAL_ORDERS,
    target.TOTAL_REVENUE    = target.TOTAL_REVENUE    + source.TOTAL_REVENUE,
    target.TOTAL_ITEMS_SOLD = target.TOTAL_ITEMS_SOLD + source.TOTAL_ITEMS_SOLD,
    target.AVG_ORDER_VALUE  = (target.TOTAL_REVENUE + source.TOTAL_REVENUE)
                             / (target.TOTAL_ORDERS  + source.TOTAL_ORDERS),
    target.LAST_UPDATED     = CURRENT_TIMESTAMP()

-- Insert new date/category combos
WHEN NOT MATCHED THEN INSERT (
    AGG_DATE, CATEGORY, TOTAL_ORDERS, TOTAL_REVENUE, AVG_ORDER_VALUE, TOTAL_ITEMS_SOLD
) VALUES (
    source.AGG_DATE, source.CATEGORY, source.TOTAL_ORDERS,
    source.TOTAL_REVENUE, source.AVG_ORDER_VALUE, source.TOTAL_ITEMS_SOLD
);


-- =============================================================
-- SECTION 3: RESUME TASKS
-- Tasks are created in SUSPENDED state by default
-- Must resume child BEFORE parent
-- =============================================================
ALTER TASK TASK_AGGREGATE_ORDERS RESUME;   -- resume child first
ALTER TASK TASK_CLEAN_ORDERS     RESUME;   -- then resume parent

-- Confirm tasks are running
SHOW TASKS IN SCHEMA RETAIL_PIPELINE.ORDERS;


-- =============================================================
-- SECTION 4: MANUALLY TRIGGER FOR TESTING
-- (Don't wait 1 minute — execute immediately for demo)
-- =============================================================
EXECUTE TASK TASK_CLEAN_ORDERS;

-- Wait a few seconds then check results
SELECT COUNT(*) AS clean_count    FROM CLEAN_ORDERS;
SELECT COUNT(*) AS rejected_count FROM REJECTED_ORDERS;
SELECT COUNT(*) AS agg_count      FROM ORDER_AGGREGATES;


-- =============================================================
-- SECTION 5: TASK MONITORING
-- =============================================================
-- View task run history
SELECT *
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
    SCHEDULED_TIME_RANGE_START => DATEADD('hour', -1, CURRENT_TIMESTAMP()),
    TASK_NAME => 'TASK_CLEAN_ORDERS'
))
ORDER BY SCHEDULED_TIME DESC
LIMIT 20;

-- View task run history for child
SELECT *
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
    SCHEDULED_TIME_RANGE_START => DATEADD('hour', -1, CURRENT_TIMESTAMP()),
    TASK_NAME => 'TASK_AGGREGATE_ORDERS'
))
ORDER BY SCHEDULED_TIME DESC
LIMIT 20;


-- =============================================================
-- SECTION 6: PAUSE TASKS (run when done with demo)
-- Always suspend tasks when not in use to avoid credit usage
-- =============================================================
-- ALTER TASK TASK_CLEAN_ORDERS     SUSPEND;
-- ALTER TASK TASK_AGGREGATE_ORDERS SUSPEND;
