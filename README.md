# ❄️ Project 2: Real-Time Retail Pipeline — Snowpipe + Streams & Tasks

> **An end-to-end automated data pipeline that ingests retail orders in real time using Snowpipe, tracks changes with Streams, and processes them automatically with Tasks — no manual intervention needed.**

Built by **Sonal Mishra** — Data Engineer | Snowflake Squad Member | SnowPro Associate Certified | Snowflake Austin User Group Leader

📎 [LinkedIn](https://www.linkedin.com/in/mishrasonal) | 🔗 [Portfolio](https://github.com/Datademistifier)

---

## 📌 What This Project Demonstrates

This project simulates a production retail data pipeline where new orders land continuously and need to be processed, validated, and aggregated automatically — without any human triggering the pipeline.

| Snowflake Feature | Role in This Project |
|---|---|
| **Snowpipe** | Auto-ingests new order CSV files dropped into a stage |
| **Streams** | Captures every INSERT/UPDATE/DELETE (CDC) on the orders table |
| **Tasks** | Scheduled automation that processes stream data every minute |
| **Task Trees** | Chained tasks — raw → cleaned → aggregated, in dependency order |
| **Dynamic Tables** | Auto-refreshing sales summary layer (no manual refresh needed) |
| **Time Travel** | Recover accidentally deleted or modified records |
| **RBAC** | Role-based access separating ingestion, processing, and reporting |

---

## 🏗️ Architecture

```
New Order Files (CSV)
        │
        ▼
Internal Stage (orders_stage)
        │
        ▼  [Snowpipe — auto-ingest]
RAW_ORDERS table
        │
        ▼  [Stream — captures changes]
ORDERS_STREAM
        │
        ▼  [Task — runs every 1 min]
CLEAN_ORDERS table  ──→  REJECTED_ORDERS table
        │
        ▼  [Task — child, runs after clean]
ORDER_AGGREGATES table
        │
        ▼  [Dynamic Table — auto-refresh]
SALES_DASHBOARD_SUMMARY view
```

---

## ❄️ Snowflake Features Used

- **Snowpipe** with auto-ingest notification
- **Streams** on raw table (append-only and standard)
- **Tasks & Task Trees** (parent-child dependency chains)
- **Dynamic Tables** for auto-refreshing aggregates
- **Time Travel** (query historical data, restore dropped rows)
- **Stages** (internal stage with file format)
- **RBAC** (ingestion role, processing role, reporting role)

---

## 📁 Repo Structure

```
project2-snowpipe-streams-tasks/
│
├── README.md
├── data/
│   ├── orders_batch_1.csv         # Simulated first batch of orders
│   ├── orders_batch_2.csv         # Simulated second batch (new orders)
│   └── orders_batch_3_updates.csv # Simulated updates to existing orders
├── sql/
│   ├── 01_setup.sql               # DB, schema, warehouse, roles
│   ├── 02_tables_and_stage.sql    # All table + stage definitions
│   ├── 03_snowpipe.sql            # Snowpipe setup
│   ├── 04_streams.sql             # Stream definitions
│   ├── 05_tasks.sql               # Task + task tree definitions
│   ├── 06_dynamic_tables.sql      # Dynamic table definitions
│   ├── 07_time_travel.sql         # Time travel queries
│   └── 08_monitoring.sql          # Monitor pipes, streams, tasks
├── scripts/
│   └── simulate_load.sql          # Script to simulate new orders arriving
└── docs/
    └── SCREENSHOTS.md
```

---

## 🚀 How to Run It

### Step 1 — Run SQL scripts in order
```
01_setup.sql              → database, warehouse, roles
02_tables_and_stage.sql   → tables, file format, stage
03_snowpipe.sql           → create and start the pipe
04_streams.sql            → create streams on raw table
05_tasks.sql              → create task tree, resume tasks
06_dynamic_tables.sql     → create auto-refresh summary layer
07_time_travel.sql        → explore historical queries
08_monitoring.sql         → check pipe/stream/task health
```

### Step 2 — Simulate data arriving
```sql
-- Load batch 1 (run simulate_load.sql)
-- Wait 1-2 minutes
-- Check CLEAN_ORDERS and ORDER_AGGREGATES are populated
-- Load batch 2, watch pipeline process automatically
```

### Step 3 — Monitor the pipeline
```sql
SELECT SYSTEM$PIPE_STATUS('ORDERS_PIPE');
SELECT * FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY()) LIMIT 20;
```

---

## 🧠 Skills Demonstrated

`Snowpipe` `Streams (CDC)` `Tasks & Task Trees` `Dynamic Tables`
`Time Travel` `RBAC` `File Formats` `Internal Stages`
`Pipeline Automation` `Data Engineering` `Retail Analytics`

---

## 📬 Contact
**Sonal Mishra** — sonalmishrapachori@gmail.com | [LinkedIn](https://www.linkedin.com/in/mishrasonal)
