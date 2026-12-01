# Event Booking & Ticketing Database (PostgreSQL)

A relational database for an event-management and ticketing platform. It covers users, venues, events, bookings, tickets, payments, refunds, and revenue reporting. Built as the final project for the Database Systems course at the American University of Armenia (Spring 2026) by Arshaluys Baghdasaryan and Tigran Karapetyan.

![ERD](Finalized%20ERD.png)

## What's inside

| File | Contents |
|---|---|
| `01_schema.sql` | 12-table normalized schema (3NF), keys and constraints, range partitioning of `events` by date, base indexes |
| `02_data_population.sql` | 11,000+ synthetic records generated with `generate_series()`, keeping referential integrity across composite foreign keys |
| `03_business_reports.sql` | 8 analytical reports: revenue and commission by category, venue utilization, loyal-customer detection, payment/refund audit, cancellation impact, price benchmarking, peak booking times |
| `04_advanced_operations.sql` | Partial and composite indexes, stored functions and procedures, triggers, transactions with rollback, row locking (`SELECT ... FOR UPDATE`), and `EXPLAIN ANALYZE` checks |
| `Queries Specification_phase3.pdf` | Business rules and query design document |

## Highlights

- **Schema design:** 12 tables normalized to 3NF. The `events` table is partitioned by quarter with `PARTITION BY RANGE (event_date)`.
- **Business logic in the database:**
  - Trigger that blocks overbooking when an event reaches capacity
  - Trigger that cancels a booking automatically once a refund is issued
  - Procedure that cancels a booking and records the refund in one atomic step
- **Analytics:** Reports use INNER, LEFT and FULL OUTER joins; scalar, `IN`/`NOT IN` and correlated subqueries; `FILTER` aggregates; and `CASE` bucketing.
- **Performance:** Partial index on confirmed bookings, composite indexes on payments and tickets, and the index plans checked with `EXPLAIN ANALYZE`.
- **Concurrency:** ACID transaction for creating a booking together with its payment; `FOR UPDATE NOWAIT` stops two sessions from processing the same booking twice.

## How to run

Requires PostgreSQL 12 or later.

```bash
createdb event_booking
psql -d event_booking -f 01_schema.sql
psql -d event_booking -f 02_data_population.sql
psql -d event_booking -f 03_business_reports.sql
psql -d event_booking -f 04_advanced_operations.sql
```
