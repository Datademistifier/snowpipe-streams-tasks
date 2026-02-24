-- =============================================================
-- FILE: 07_time_travel.sql
-- PURPOSE: Demonstrate Snowflake Time Travel for data recovery
-- RUN AFTER: data is loaded and pipeline has run
-- =============================================================

USE ROLE      SYSADMIN;
USE DATABASE  RETAIL_PIPELINE;
USE SCHEMA    ORDERS;
USE WAREHOUSE PROCESS_WH;

-- =============================================================
-- SECTION 1: QUERY HISTORICAL DATA
-- See what the table looked like at a point in the past
-- =============================================================

-- What did CLEAN_ORDERS look like 5 minutes ago?
SELECT COUNT(*) AS row_count_5min_ago
FROM CLEAN_ORDERS
AT (OFFSET => -60*5);   -- 5 minutes ago in seconds

-- Query at a specific timestamp
SELECT *
FROM CLEAN_ORDERS
AT (TIMESTAMP => DATEADD('minute', -10, CURRENT_TIMESTAMP())::TIMESTAMP_NTZ)
LIMIT 10;


-- =============================================================
-- SECTION 2: SIMULATE AN ACCIDENTAL DELETE — then recover
-- =============================================================

-- Step 1: Note current count
SELECT COUNT(*) AS before_delete FROM CLEAN_ORDERS;

-- Step 2: Simulate accidental delete of a category
DELETE FROM CLEAN_ORDERS WHERE CATEGORY = 'ELECTRONICS';

-- Step 3: Oh no! Confirm rows are gone
SELECT COUNT(*) AS after_delete FROM CLEAN_ORDERS;

-- Step 4: Find the timestamp just before the delete
-- (In real life you'd note the time — here we go back 1 minute)
SET recover_time = DATEADD('minute', -1, CURRENT_TIMESTAMP())::VARCHAR;

-- Step 5: Preview what we're about to restore
SELECT COUNT(*) AS rows_to_restore
FROM CLEAN_ORDERS
AT (TIMESTAMP => $recover_time::TIMESTAMP_NTZ)
WHERE CATEGORY = 'ELECTRONICS';

-- Step 6: Restore the deleted rows
INSERT INTO CLEAN_ORDERS
SELECT *
FROM CLEAN_ORDERS
AT (TIMESTAMP => $recover_time::TIMESTAMP_NTZ)
WHERE CATEGORY = 'ELECTRONICS'
  -- Only restore rows not already present
  AND ORDER_ID NOT IN (SELECT ORDER_ID FROM CLEAN_ORDERS);

-- Step 7: Verify recovery
SELECT COUNT(*) AS after_restore FROM CLEAN_ORDERS;


-- =============================================================
-- SECTION 3: UNDROP A TABLE
-- Snowflake can restore an entire dropped table
-- =============================================================

-- Simulate dropping the aggregates table by mistake
DROP TABLE ORDER_AGGREGATES;

-- Confirm it's gone
-- SELECT * FROM ORDER_AGGREGATES;  -- would error

-- Restore it instantly
UNDROP TABLE ORDER_AGGREGATES;

-- Confirm it's back with all data
SELECT COUNT(*) AS restored_rows FROM ORDER_AGGREGATES;


-- =============================================================
-- SECTION 4: COMPARE CURRENT vs HISTORICAL DATA
-- Useful for auditing — what changed in the last hour?
-- =============================================================
SELECT
    current_data.ORDER_ID,
    current_data.STATUS       AS current_status,
    historical_data.STATUS    AS status_1hr_ago,
    current_data.ORDER_TOTAL  AS current_total,
    historical_data.ORDER_TOTAL AS total_1hr_ago
FROM CLEAN_ORDERS AS current_data
JOIN CLEAN_ORDERS AT (OFFSET => -3600) AS historical_data
    ON current_data.ORDER_ID = historical_data.ORDER_ID
WHERE current_data.STATUS != historical_data.STATUS   -- only show changed rows
   OR current_data.ORDER_TOTAL != historical_data.ORDER_TOTAL;
