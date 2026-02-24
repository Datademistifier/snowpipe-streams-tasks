-- =============================================================
-- FILE: 06_dynamic_tables.sql
-- PURPOSE: Dynamic Tables for auto-refreshing sales summaries
-- RUN AFTER: 05_tasks.sql (after CLEAN_ORDERS has data)
-- KEY CONCEPT: Dynamic Tables auto-refresh on a lag schedule
-- No manual MERGE/INSERT needed — Snowflake handles it
-- =============================================================

USE ROLE      SYSADMIN;
USE DATABASE  RETAIL_PIPELINE;
USE SCHEMA    ORDERS;
USE WAREHOUSE PROCESS_WH;

-- =============================================================
-- SECTION 1: DYNAMIC TABLE — Daily Sales Summary
-- Automatically refreshes every 1 minute based on CLEAN_ORDERS
-- Think of it as a "live materialized view"
-- =============================================================
CREATE OR REPLACE DYNAMIC TABLE DT_DAILY_SALES_SUMMARY
    TARGET_LAG  = '1 minute'        -- refresh within 1 minute of source changes
    WAREHOUSE   = PROCESS_WH
    COMMENT     = 'Auto-refreshing daily sales summary — powered by Dynamic Tables'
AS
SELECT
    ORDER_DATE,
    CATEGORY,
    SHIPPING_STATE,
    COUNT(DISTINCT ORDER_ID)        AS TOTAL_ORDERS,
    COUNT(DISTINCT CUSTOMER_ID)     AS UNIQUE_CUSTOMERS,
    SUM(QUANTITY)                   AS TOTAL_ITEMS_SOLD,
    SUM(ORDER_TOTAL)                AS TOTAL_REVENUE,
    AVG(ORDER_TOTAL)                AS AVG_ORDER_VALUE,
    MIN(ORDER_TOTAL)                AS MIN_ORDER_VALUE,
    MAX(ORDER_TOTAL)                AS MAX_ORDER_VALUE
FROM CLEAN_ORDERS
WHERE STATUS != 'CANCELLED'
GROUP BY ORDER_DATE, CATEGORY, SHIPPING_STATE;


-- =============================================================
-- SECTION 2: DYNAMIC TABLE — Customer Lifetime Value
-- Auto-refreshes customer spend summary
-- =============================================================
CREATE OR REPLACE DYNAMIC TABLE DT_CUSTOMER_SUMMARY
    TARGET_LAG  = '1 minute'
    WAREHOUSE   = PROCESS_WH
    COMMENT     = 'Auto-refreshing customer lifetime value summary'
AS
SELECT
    CUSTOMER_ID,
    CUSTOMER_NAME,
    CUSTOMER_EMAIL,
    COUNT(DISTINCT ORDER_ID)        AS TOTAL_ORDERS,
    SUM(ORDER_TOTAL)                AS LIFETIME_VALUE,
    AVG(ORDER_TOTAL)                AS AVG_ORDER_VALUE,
    MIN(ORDER_DATE)                 AS FIRST_ORDER_DATE,
    MAX(ORDER_DATE)                 AS LAST_ORDER_DATE,
    DATEDIFF('day',
        MIN(ORDER_DATE),
        MAX(ORDER_DATE))            AS CUSTOMER_TENURE_DAYS,
    CASE
        WHEN SUM(ORDER_TOTAL) >= 500 THEN 'VIP'
        WHEN SUM(ORDER_TOTAL) >= 200 THEN 'Regular'
        ELSE 'New'
    END                             AS CUSTOMER_SEGMENT
FROM CLEAN_ORDERS
WHERE STATUS != 'CANCELLED'
GROUP BY CUSTOMER_ID, CUSTOMER_NAME, CUSTOMER_EMAIL;


-- =============================================================
-- SECTION 3: DYNAMIC TABLE — Product Performance
-- =============================================================
CREATE OR REPLACE DYNAMIC TABLE DT_PRODUCT_PERFORMANCE
    TARGET_LAG  = '1 minute'
    WAREHOUSE   = PROCESS_WH
    COMMENT     = 'Auto-refreshing product performance metrics'
AS
SELECT
    PRODUCT_ID,
    PRODUCT_NAME,
    CATEGORY,
    COUNT(DISTINCT ORDER_ID)        AS TIMES_ORDERED,
    SUM(QUANTITY)                   AS TOTAL_UNITS_SOLD,
    SUM(ORDER_TOTAL)                AS TOTAL_REVENUE,
    AVG(UNIT_PRICE)                 AS AVG_SELLING_PRICE,
    COUNT(DISTINCT CUSTOMER_ID)     AS UNIQUE_BUYERS,
    RANK() OVER (
        PARTITION BY CATEGORY
        ORDER BY SUM(ORDER_TOTAL) DESC
    )                               AS RANK_IN_CATEGORY
FROM CLEAN_ORDERS
WHERE STATUS != 'CANCELLED'
GROUP BY PRODUCT_ID, PRODUCT_NAME, CATEGORY;


-- =============================================================
-- SECTION 4: MONITOR DYNAMIC TABLES
-- =============================================================
SHOW DYNAMIC TABLES IN SCHEMA RETAIL_PIPELINE.ORDERS;

-- Check refresh history
SELECT *
FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY(
    NAME => 'DT_DAILY_SALES_SUMMARY'
))
ORDER BY REFRESH_START_TIME DESC
LIMIT 10;

-- Query the dynamic tables (they always reflect latest data)
SELECT * FROM DT_DAILY_SALES_SUMMARY    ORDER BY ORDER_DATE DESC, TOTAL_REVENUE DESC;
SELECT * FROM DT_CUSTOMER_SUMMARY       ORDER BY LIFETIME_VALUE DESC LIMIT 10;
SELECT * FROM DT_PRODUCT_PERFORMANCE    ORDER BY TOTAL_REVENUE DESC  LIMIT 10;

-- Manually refresh if needed (usually not required)
ALTER DYNAMIC TABLE DT_DAILY_SALES_SUMMARY REFRESH;
