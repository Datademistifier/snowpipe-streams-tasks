-- =============================================================
-- FILE: 02_tables_and_stage.sql
-- PURPOSE: All table definitions, file format, and stage
-- RUN AFTER: 01_setup.sql
-- =============================================================

USE ROLE      SYSADMIN;
USE DATABASE  RETAIL_PIPELINE;
USE SCHEMA    ORDERS;
USE WAREHOUSE PROCESS_WH;

-- =============================================================
-- SECTION 1: RAW LANDING TABLE
-- Snowpipe drops data here exactly as it arrives
-- =============================================================
CREATE OR REPLACE TABLE RAW_ORDERS (
    ORDER_ID        VARCHAR(20),
    CUSTOMER_ID     VARCHAR(20),
    CUSTOMER_NAME   VARCHAR(100),
    CUSTOMER_EMAIL  VARCHAR(150),
    PRODUCT_ID      VARCHAR(20),
    PRODUCT_NAME    VARCHAR(150),
    CATEGORY        VARCHAR(50),
    QUANTITY        VARCHAR(10),     -- raw string, validated downstream
    UNIT_PRICE      VARCHAR(20),     -- raw string, validated downstream
    ORDER_DATE      VARCHAR(30),     -- raw string, validated downstream
    SHIPPING_STATE  VARCHAR(50),
    STATUS          VARCHAR(30),
    LOAD_TIMESTAMP  TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
)
COMMENT = 'Raw landing table — data loaded by Snowpipe, no transformations';


-- =============================================================
-- SECTION 2: CLEAN ORDERS TABLE
-- Validated, type-cast, business-rule-checked orders
-- =============================================================
CREATE OR REPLACE TABLE CLEAN_ORDERS (
    ORDER_ID        VARCHAR(20)     NOT NULL,
    CUSTOMER_ID     VARCHAR(20)     NOT NULL,
    CUSTOMER_NAME   VARCHAR(100),
    CUSTOMER_EMAIL  VARCHAR(150),
    PRODUCT_ID      VARCHAR(20),
    PRODUCT_NAME    VARCHAR(150),
    CATEGORY        VARCHAR(50),
    QUANTITY        INT,
    UNIT_PRICE      DECIMAL(10,2),
    ORDER_TOTAL     DECIMAL(10,2),   -- computed: quantity * unit_price
    ORDER_DATE      DATE,
    SHIPPING_STATE  VARCHAR(50),
    STATUS          VARCHAR(30),
    PROCESSED_AT    TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_CLEAN_ORDERS PRIMARY KEY (ORDER_ID)
)
COMMENT = 'Validated and cleaned orders — populated by Stream + Task';


-- =============================================================
-- SECTION 3: REJECTED ORDERS TABLE
-- Records that failed validation — for data quality monitoring
-- =============================================================
CREATE OR REPLACE TABLE REJECTED_ORDERS (
    ORDER_ID        VARCHAR(20),
    RAW_RECORD      VARIANT,         -- full raw row stored as JSON
    REJECTION_REASON VARCHAR(500),
    REJECTED_AT     TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
)
COMMENT = 'Orders that failed validation rules — review and reprocess';


-- =============================================================
-- SECTION 4: ORDER AGGREGATES TABLE
-- Daily summary per category — populated by child task
-- =============================================================
CREATE OR REPLACE TABLE ORDER_AGGREGATES (
    AGG_DATE            DATE,
    CATEGORY            VARCHAR(50),
    TOTAL_ORDERS        INT,
    TOTAL_REVENUE       DECIMAL(12,2),
    AVG_ORDER_VALUE     DECIMAL(10,2),
    TOTAL_ITEMS_SOLD    INT,
    LAST_UPDATED        TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_AGGREGATES PRIMARY KEY (AGG_DATE, CATEGORY)
)
COMMENT = 'Daily sales aggregates by category — refreshed by task tree';


-- =============================================================
-- SECTION 5: FILE FORMAT
-- Defines how CSV files are parsed by Snowpipe
-- =============================================================
CREATE OR REPLACE FILE FORMAT ORDERS_CSV_FORMAT
    TYPE                        = 'CSV'
    FIELD_DELIMITER             = ','
    RECORD_DELIMITER            = '\n'
    SKIP_HEADER                 = 1
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    NULL_IF                     = ('NULL', 'null', 'N/A', '')
    EMPTY_FIELD_AS_NULL         = TRUE
    DATE_FORMAT                 = 'YYYY-MM-DD'
    TRIM_SPACE                  = TRUE
    COMMENT = 'CSV format for retail order files';


-- =============================================================
-- SECTION 6: INTERNAL STAGE
-- Files are PUT here, Snowpipe watches and auto-ingests
-- =============================================================
CREATE OR REPLACE STAGE ORDERS_STAGE
    FILE_FORMAT = ORDERS_CSV_FORMAT
    COMMENT     = 'Internal stage — drop order CSV files here for auto-ingestion';

-- Confirm everything created
SHOW TABLES   IN SCHEMA RETAIL_PIPELINE.ORDERS;
SHOW STAGES   IN SCHEMA RETAIL_PIPELINE.ORDERS;
SHOW FILE FORMATS IN SCHEMA RETAIL_PIPELINE.ORDERS;
