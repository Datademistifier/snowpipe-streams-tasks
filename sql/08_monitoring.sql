-- =============================================================
-- FILE: 08_monitoring.sql
-- PURPOSE: Full pipeline health monitoring dashboard
-- RUN ANYTIME to check pipeline status
-- =============================================================

USE ROLE      SYSADMIN;
USE DATABASE  RETAIL_PIPELINE;
USE SCHEMA    ORDERS;
USE WAREHOUSE PROCESS_WH;

-- =============================================================
-- PIPELINE HEALTH DASHBOARD
-- =============================================================

-- 1. Pipe status
SELECT PARSE_JSON(SYSTEM$PIPE_STATUS('ORDERS_PIPE')) AS pipe_status;

-- 2. Stream status
SELECT
    'RAW_ORDERS_STREAM'   AS stream_name,
    SYSTEM$STREAM_HAS_DATA('RAW_ORDERS_STREAM')   AS has_unprocessed_data
UNION ALL
SELECT
    'CLEAN_ORDERS_STREAM',
    SYSTEM$STREAM_HAS_DATA('CLEAN_ORDERS_STREAM');

-- 3. Task run history (last 10 runs)
SELECT
    NAME,
    STATE,
    SCHEDULED_TIME,
    COMPLETED_TIME,
    DATEDIFF('second', SCHEDULED_TIME, COMPLETED_TIME) AS duration_sec,
    ERROR_MESSAGE
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
    SCHEDULED_TIME_RANGE_START => DATEADD('hour', -6, CURRENT_TIMESTAMP())
))
ORDER BY SCHEDULED_TIME DESC
LIMIT 20;

-- 4. Row counts across pipeline stages
SELECT 'RAW_ORDERS'       AS table_name, COUNT(*) AS row_count FROM RAW_ORDERS
UNION ALL
SELECT 'CLEAN_ORDERS',     COUNT(*) FROM CLEAN_ORDERS
UNION ALL
SELECT 'REJECTED_ORDERS',  COUNT(*) FROM REJECTED_ORDERS
UNION ALL
SELECT 'ORDER_AGGREGATES', COUNT(*) FROM ORDER_AGGREGATES;

-- 5. Rejection analysis
SELECT
    REJECTION_REASON,
    COUNT(*) AS rejection_count
FROM REJECTED_ORDERS
GROUP BY REJECTION_REASON
ORDER BY rejection_count DESC;

-- 6. Pipeline throughput — orders processed per hour
SELECT
    DATE_TRUNC('hour', PROCESSED_AT) AS hour_bucket,
    COUNT(*)                          AS orders_processed,
    SUM(ORDER_TOTAL)                  AS revenue_processed
FROM CLEAN_ORDERS
GROUP BY hour_bucket
ORDER BY hour_bucket DESC;

-- 7. Dynamic table refresh lag
SELECT
    NAME,
    TARGET_LAG,
    LAST_SUSPENDED_ON,
    SCHEDULING_STATE
FROM INFORMATION_SCHEMA.DYNAMIC_TABLES
WHERE TABLE_SCHEMA = 'ORDERS'
ORDER BY NAME;
