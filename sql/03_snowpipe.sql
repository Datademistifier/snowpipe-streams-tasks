-- =============================================================
-- FILE: 03_snowpipe.sql
-- PURPOSE: Snowpipe setup for auto-ingesting order files
-- RUN AFTER: 02_tables_and_stage.sql
-- =============================================================

USE ROLE      SYSADMIN;
USE DATABASE  RETAIL_PIPELINE;
USE SCHEMA    ORDERS;
USE WAREHOUSE INGEST_WH;

-- =============================================================
-- SECTION 1: CREATE SNOWPIPE
-- Watches the stage and auto-loads new files into RAW_ORDERS
-- =============================================================
CREATE OR REPLACE PIPE ORDERS_PIPE
    AUTO_INGEST = FALSE          -- set TRUE if using cloud storage (S3/Azure/GCS)
                                 -- FALSE = manual refresh for internal stage demo
    COMMENT = 'Snowpipe for auto-ingesting retail order CSV files'
AS
COPY INTO RAW_ORDERS (
    ORDER_ID, CUSTOMER_ID, CUSTOMER_NAME, CUSTOMER_EMAIL,
    PRODUCT_ID, PRODUCT_NAME, CATEGORY,
    QUANTITY, UNIT_PRICE, ORDER_DATE, SHIPPING_STATE, STATUS
)
FROM @ORDERS_STAGE
FILE_FORMAT = (FORMAT_NAME = ORDERS_CSV_FORMAT)
ON_ERROR    = 'CONTINUE';       -- skip bad rows, don't fail entire file


-- =============================================================
-- SECTION 2: CHECK PIPE STATUS
-- =============================================================
SELECT SYSTEM$PIPE_STATUS('ORDERS_PIPE');

-- Show pipe definition
SHOW PIPES IN SCHEMA RETAIL_PIPELINE.ORDERS;


-- =============================================================
-- SECTION 3: LOAD DATA INTO STAGE AND TRIGGER PIPE
--
-- STEP A: Upload files via SnowSQL CLI (run in your terminal):
--   PUT file:///path/to/data/orders_batch_1.csv @ORDERS_STAGE;
--   PUT file:///path/to/data/orders_batch_2.csv @ORDERS_STAGE;
--
-- STEP B: For internal stage, trigger pipe manually:
--   ALTER PIPE ORDERS_PIPE REFRESH;
--
-- STEP C: For cloud storage (S3/Azure/GCS) set AUTO_INGEST=TRUE
--   and configure event notifications — pipe triggers automatically
-- =============================================================

-- List files currently in the stage
LS @ORDERS_STAGE;

-- Manually trigger ingestion (internal stage)
ALTER PIPE ORDERS_PIPE REFRESH;

-- Check copy history to see what was loaded
SELECT *
FROM TABLE(INFORMATION_SCHEMA.COPY_HISTORY(
    TABLE_NAME   => 'RAW_ORDERS',
    START_TIME   => DATEADD('hour', -1, CURRENT_TIMESTAMP())
))
ORDER BY LAST_LOAD_TIME DESC;


-- =============================================================
-- SECTION 4: VERIFY RAW DATA LOADED
-- =============================================================
SELECT COUNT(*)  AS total_raw_rows FROM RAW_ORDERS;

SELECT *
FROM RAW_ORDERS
ORDER BY LOAD_TIMESTAMP DESC
LIMIT 10;

-- Check for any obvious data quality issues in raw
SELECT
    COUNT(*)                                               AS total,
    SUM(CASE WHEN ORDER_ID   IS NULL THEN 1 ELSE 0 END)   AS null_order_ids,
    SUM(CASE WHEN QUANTITY   IS NULL THEN 1 ELSE 0 END)   AS null_quantities,
    SUM(CASE WHEN UNIT_PRICE IS NULL THEN 1 ELSE 0 END)   AS null_prices,
    SUM(CASE WHEN TRY_TO_DECIMAL(QUANTITY, 10,0) IS NULL
             AND QUANTITY IS NOT NULL THEN 1 ELSE 0 END)  AS invalid_quantities,
    SUM(CASE WHEN TRY_TO_DECIMAL(UNIT_PRICE,10,2) IS NULL
             AND UNIT_PRICE IS NOT NULL THEN 1 ELSE 0 END) AS invalid_prices
FROM RAW_ORDERS;
