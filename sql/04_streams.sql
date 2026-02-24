-- =============================================================
-- FILE: 04_streams.sql
-- PURPOSE: Stream definitions for CDC on RAW_ORDERS
-- RUN AFTER: 03_snowpipe.sql (and after data is loaded)
-- =============================================================

USE ROLE      SYSADMIN;
USE DATABASE  RETAIL_PIPELINE;
USE SCHEMA    ORDERS;
USE WAREHOUSE PROCESS_WH;

-- =============================================================
-- SECTION 1: STREAM ON RAW_ORDERS
-- Captures every new row inserted by Snowpipe (append-only)
-- The stream acts like a queue — tasks consume it
-- =============================================================
CREATE OR REPLACE STREAM RAW_ORDERS_STREAM
    ON TABLE RAW_ORDERS
    APPEND_ONLY = TRUE           -- only capture INSERTs (Snowpipe only inserts)
    COMMENT = 'CDC stream on RAW_ORDERS — captures new rows for processing';


-- =============================================================
-- SECTION 2: STREAM ON CLEAN_ORDERS
-- Captures all changes (insert/update/delete) for aggregation
-- =============================================================
CREATE OR REPLACE STREAM CLEAN_ORDERS_STREAM
    ON TABLE CLEAN_ORDERS
    APPEND_ONLY = FALSE          -- capture all DML changes
    COMMENT = 'CDC stream on CLEAN_ORDERS — feeds aggregation task';


-- =============================================================
-- SECTION 3: UNDERSTAND STREAM METADATA COLUMNS
-- Every stream adds these hidden columns to help you understand
-- what changed:
--   METADATA$ACTION     → INSERT or DELETE
--   METADATA$ISUPDATE   → TRUE if this row is part of an UPDATE
--   METADATA$ROW_ID     → unique row identifier
-- =============================================================

-- See what's currently in the stream (unprocessed rows)
SELECT
    ORDER_ID,
    CUSTOMER_NAME,
    STATUS,
    LOAD_TIMESTAMP,
    METADATA$ACTION,
    METADATA$ISUPDATE,
    METADATA$ROW_ID
FROM RAW_ORDERS_STREAM
LIMIT 20;

-- Check if stream has data to process
SELECT SYSTEM$STREAM_HAS_DATA('RAW_ORDERS_STREAM')   AS raw_has_data;
SELECT SYSTEM$STREAM_HAS_DATA('CLEAN_ORDERS_STREAM') AS clean_has_data;


-- =============================================================
-- SECTION 4: STREAM MONITORING
-- =============================================================
SHOW STREAMS IN SCHEMA RETAIL_PIPELINE.ORDERS;

-- Check stream staleness (streams expire after 14 days if not consumed)
SELECT
    CREATED_ON,
    NAME,
    TABLE_NAME,
    MODE,
    STALE,
    COMMENT
FROM TABLE(INFORMATION_SCHEMA.STREAMS_IN_SCHEMA(
    SCHEMA_NAME => 'ORDERS'
));
