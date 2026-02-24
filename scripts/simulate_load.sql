-- =============================================================
-- FILE: scripts/simulate_load.sql
-- PURPOSE: Simulate new orders arriving in the pipeline
-- Use this to demonstrate the pipeline working end-to-end
-- without needing to upload CSV files every time
-- =============================================================

USE ROLE      SYSADMIN;
USE DATABASE  RETAIL_PIPELINE;
USE SCHEMA    ORDERS;
USE WAREHOUSE PROCESS_WH;

-- =============================================================
-- WAVE 1: Insert clean valid orders directly into RAW_ORDERS
-- (simulates Snowpipe loading batch 1)
-- =============================================================
INSERT INTO RAW_ORDERS
    (ORDER_ID, CUSTOMER_ID, CUSTOMER_NAME, CUSTOMER_EMAIL,
     PRODUCT_ID, PRODUCT_NAME, CATEGORY,
     QUANTITY, UNIT_PRICE, ORDER_DATE, SHIPPING_STATE, STATUS)
VALUES
('ORD-001','CUST-001','Emma Johnson','emma.j@email.com','PROD-101','Wireless Headphones','ELECTRONICS','2','89.99','2024-03-01','Texas','COMPLETED'),
('ORD-002','CUST-002','Liam Smith','liam.s@email.com','PROD-202','Running Shoes','APPAREL','1','129.99','2024-03-01','California','COMPLETED'),
('ORD-003','CUST-003','Olivia Davis','olivia.d@email.com','PROD-303','Coffee Maker','HOME_KITCHEN','1','79.99','2024-03-01','New York','SHIPPED'),
('ORD-004','CUST-004','Noah Wilson','noah.w@email.com','PROD-101','Wireless Headphones','ELECTRONICS','3','89.99','2024-03-02','Texas','COMPLETED'),
('ORD-005','CUST-005','Ava Martinez','ava.m@email.com','PROD-404','Yoga Mat','FITNESS','2','34.99','2024-03-02','Florida','COMPLETED'),
('ORD-006','CUST-001','Emma Johnson','emma.j@email.com','PROD-505','Mystery Novel','BOOKS','4','14.99','2024-03-02','Texas','COMPLETED'),
('ORD-007','CUST-006','William Brown','will.b@email.com','PROD-202','Running Shoes','APPAREL','2','129.99','2024-03-03','Ohio','SHIPPED'),
('ORD-008','CUST-007','Sophia Taylor','sophia.t@email.com','PROD-606','Vitamin C Supplements','HEALTH','3','24.99','2024-03-03','Arizona','COMPLETED'),
('ORD-009','CUST-008','James Anderson','james.a@email.com','PROD-303','Coffee Maker','HOME_KITCHEN','1','79.99','2024-03-03','Georgia','COMPLETED'),
('ORD-010','CUST-009','Isabella Thomas','bella.t@email.com','PROD-707','Bluetooth Speaker','ELECTRONICS','1','59.99','2024-03-04','Michigan','PENDING');

-- Check raw table
SELECT COUNT(*) AS wave1_raw_count FROM RAW_ORDERS;


-- =============================================================
-- WAVE 2: Insert more orders (simulates second batch)
-- Run this after Wave 1 has been processed by tasks
-- =============================================================
INSERT INTO RAW_ORDERS
    (ORDER_ID, CUSTOMER_ID, CUSTOMER_NAME, CUSTOMER_EMAIL,
     PRODUCT_ID, PRODUCT_NAME, CATEGORY,
     QUANTITY, UNIT_PRICE, ORDER_DATE, SHIPPING_STATE, STATUS)
VALUES
('ORD-011','CUST-010','Mason Jackson','mason.j@email.com','PROD-101','Wireless Headphones','ELECTRONICS','1','89.99','2024-03-05','Washington','COMPLETED'),
('ORD-012','CUST-011','Charlotte White','char.w@email.com','PROD-808','Resistance Bands','FITNESS','2','19.99','2024-03-05','Nevada','COMPLETED'),
('ORD-013','CUST-002','Liam Smith','liam.s@email.com','PROD-909','Protein Powder','HEALTH','2','54.99','2024-03-05','California','SHIPPED'),
('ORD-014','CUST-012','Amelia Harris','amelia.h@email.com','PROD-202','Running Shoes','APPAREL','1','129.99','2024-03-06','Colorado','COMPLETED'),
('ORD-015','CUST-013','Elijah Clark','eli.c@email.com','PROD-303','Coffee Maker','HOME_KITCHEN','2','79.99','2024-03-06','Oregon','PENDING');

SELECT COUNT(*) AS wave2_raw_count FROM RAW_ORDERS;


-- =============================================================
-- WAVE 3: Insert intentionally BAD records (to test rejection)
-- =============================================================
INSERT INTO RAW_ORDERS
    (ORDER_ID, CUSTOMER_ID, CUSTOMER_NAME, CUSTOMER_EMAIL,
     PRODUCT_ID, PRODUCT_NAME, CATEGORY,
     QUANTITY, UNIT_PRICE, ORDER_DATE, SHIPPING_STATE, STATUS)
VALUES
-- Missing ORDER_ID
(NULL,'CUST-014','Bad Record One','bad1@email.com','PROD-101','Headphones','ELECTRONICS','1','89.99','2024-03-07','Texas','COMPLETED'),
-- Invalid quantity (text)
('ORD-BAD-1','CUST-015','Bad Record Two','bad2@email.com','PROD-202','Shoes','APPAREL','two','129.99','2024-03-07','California','COMPLETED'),
-- Negative price
('ORD-BAD-2','CUST-016','Bad Record Three','bad3@email.com','PROD-303','Coffee Maker','HOME_KITCHEN','1','-79.99','2024-03-07','New York','COMPLETED'),
-- Invalid date
('ORD-BAD-3','CUST-017','Bad Record Four','bad4@email.com','PROD-404','Yoga Mat','FITNESS','1','34.99','not-a-date','Florida','COMPLETED');

SELECT COUNT(*) AS wave3_raw_count FROM RAW_ORDERS;


-- =============================================================
-- MANUALLY TRIGGER TASKS (so you don't wait 1 minute)
-- =============================================================
EXECUTE TASK TASK_CLEAN_ORDERS;

-- Wait 5 seconds then check results
SELECT 'RAW_ORDERS'      AS tbl, COUNT(*) AS cnt FROM RAW_ORDERS      UNION ALL
SELECT 'CLEAN_ORDERS',            COUNT(*)        FROM CLEAN_ORDERS    UNION ALL
SELECT 'REJECTED_ORDERS',         COUNT(*)        FROM REJECTED_ORDERS UNION ALL
SELECT 'ORDER_AGGREGATES',        COUNT(*)        FROM ORDER_AGGREGATES;

-- See rejected records with reasons
SELECT ORDER_ID, REJECTION_REASON, REJECTED_AT
FROM REJECTED_ORDERS
ORDER BY REJECTED_AT DESC;
