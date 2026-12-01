-- =============================================================================
-- Phase 4: Advanced PL/pgSQL Operations
-- Event Booking & Ticketing System
-- =============================================================================


-- =============================================================================
-- SECTION 1: ADVANCED INDEXING STRATEGIES
-- =============================================================================

-- 1a. Partial index: only index active (non-cancelled) bookings
--     Most queries filter by confirmed bookings, so this reduces index size significantly
CREATE INDEX IF NOT EXISTS idx_bookings_confirmed
    ON bookings (user_id, event_id)
    WHERE status = 'Confirmed';

-- 1b. Composite index for payment lookups by status and date
CREATE INDEX IF NOT EXISTS idx_payments_status_date
    ON payments (payment_status, payment_date DESC);

-- 1c. Composite index on tickets for fast barcode + event lookups
CREATE INDEX IF NOT EXISTS idx_tickets_event_barcode
    ON tickets (event_id, barcode);

-- 1d. Index on refunds by booking for fast audit joins
CREATE INDEX IF NOT EXISTS idx_refunds_booking
    ON refunds (booking_id);


-- =============================================================================
-- SECTION 2: STORED FUNCTIONS
-- =============================================================================

-- 2a. Function: Get total confirmed revenue for a specific event
CREATE OR REPLACE FUNCTION get_event_revenue(p_event_id INT)
RETURNS DECIMAL(15, 2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_revenue DECIMAL(15, 2);
BEGIN
    SELECT COALESCE(SUM(p.amount), 0)
    INTO v_revenue
    FROM payments p
    JOIN bookings b ON p.booking_id = b.booking_id
    WHERE b.event_id = p_event_id
      AND b.status = 'Confirmed'
      AND p.payment_status = 'Completed';

    RETURN v_revenue;
END;
$$;

-- Usage example:
-- SELECT get_event_revenue(1);


-- 2b. Function: Check remaining capacity for an event
CREATE OR REPLACE FUNCTION get_remaining_capacity(p_event_id INT, p_event_date TIMESTAMP)
RETURNS INT
LANGUAGE plpgsql
AS $$
DECLARE
    v_capacity     INT;
    v_sold_tickets INT;
BEGIN
    SELECT capacity INTO v_capacity
    FROM events
    WHERE event_id = p_event_id AND event_date = p_event_date;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Event with id % and date % not found', p_event_id, p_event_date;
    END IF;

    SELECT COUNT(*) INTO v_sold_tickets
    FROM tickets
    WHERE event_id = p_event_id AND event_date = p_event_date;

    RETURN v_capacity - v_sold_tickets;
END;
$$;

-- Usage example:
-- SELECT get_remaining_capacity(1, '2026-02-01 01:00:00');


-- =============================================================================
-- SECTION 3: STORED PROCEDURES
-- =============================================================================

-- 3a. Procedure: Cancel a booking and issue a refund atomically
CREATE OR REPLACE PROCEDURE cancel_booking_and_refund(
    p_booking_id INT,
    p_refund_reason TEXT DEFAULT 'Customer requested cancellation'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_amount        DECIMAL(10, 2);
    v_current_status VARCHAR(50);
BEGIN
    -- Check booking exists and get current status and amount
    SELECT status, total_amount
    INTO v_current_status, v_amount
    FROM bookings
    WHERE booking_id = p_booking_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Booking % does not exist', p_booking_id;
    END IF;

    IF v_current_status = 'Cancelled' THEN
        RAISE EXCEPTION 'Booking % is already cancelled', p_booking_id;
    END IF;

    -- Update booking status
    UPDATE bookings
    SET status = 'Cancelled'
    WHERE booking_id = p_booking_id;

    -- Insert refund record
    INSERT INTO refunds (booking_id, amount, reason)
    VALUES (p_booking_id, v_amount, p_refund_reason);

    RAISE NOTICE 'Booking % cancelled. Refund of % issued.', p_booking_id, v_amount;
END;
$$;

-- Usage example:
-- CALL cancel_booking_and_refund(5, 'Event postponed by organiser');


-- 3b. Procedure: Generate and store a revenue report for an event
CREATE OR REPLACE PROCEDURE generate_revenue_report(p_event_id INT, p_event_date TIMESTAMP)
LANGUAGE plpgsql
AS $$
DECLARE
    v_revenue DECIMAL(15, 2);
BEGIN
    SELECT COALESCE(SUM(p.amount), 0)
    INTO v_revenue
    FROM payments p
    JOIN bookings b ON p.booking_id = b.booking_id
    WHERE b.event_id = p_event_id
      AND b.event_date = p_event_date
      AND p.payment_status = 'Completed';

    INSERT INTO revenue_reports (event_id, event_date, total_revenue, generated_at)
    VALUES (p_event_id, p_event_date, v_revenue, CURRENT_TIMESTAMP);

    RAISE NOTICE 'Revenue report generated for event %. Total: %', p_event_id, v_revenue;
END;
$$;

-- Usage example:
-- CALL generate_revenue_report(1, '2026-02-01 01:00:00');


-- =============================================================================
-- SECTION 4: TRIGGERS
-- =============================================================================

-- 4a. Trigger: Prevent overbooking — block ticket insert if event is at capacity
CREATE OR REPLACE FUNCTION check_event_capacity()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_capacity     INT;
    v_sold_tickets INT;
BEGIN
    SELECT capacity INTO v_capacity
    FROM events
    WHERE event_id = NEW.event_id AND event_date = NEW.event_date;

    SELECT COUNT(*) INTO v_sold_tickets
    FROM tickets
    WHERE event_id = NEW.event_id AND event_date = NEW.event_date;

    IF v_sold_tickets >= v_capacity THEN
        RAISE EXCEPTION 'Event % is fully booked. Capacity: %, Sold: %',
            NEW.event_id, v_capacity, v_sold_tickets;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_prevent_overbooking
BEFORE INSERT ON tickets
FOR EACH ROW
EXECUTE FUNCTION check_event_capacity();


-- 4b. Trigger: Auto-update booking status to 'Cancelled' when a refund is issued
CREATE OR REPLACE FUNCTION sync_booking_on_refund()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE bookings
    SET status = 'Cancelled'
    WHERE booking_id = NEW.booking_id
      AND status != 'Cancelled';

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_sync_booking_on_refund
AFTER INSERT ON refunds
FOR EACH ROW
EXECUTE FUNCTION sync_booking_on_refund();


-- 4c. Trigger: Log a notice whenever a high-value payment (> 500) is recorded
CREATE OR REPLACE FUNCTION flag_high_value_payment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.amount > 500 THEN
        RAISE NOTICE 'High-value payment detected: Payment ID %, Amount: %, Booking: %',
            NEW.payment_id, NEW.amount, NEW.booking_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_flag_high_value_payment
AFTER INSERT ON payments
FOR EACH ROW
EXECUTE FUNCTION flag_high_value_payment();


-- =============================================================================
-- SECTION 5: TRANSACTION MANAGEMENT & CONCURRENCY CONTROL
-- =============================================================================

-- 5a. Transaction: Safe booking creation with rollback on failure
--     Demonstrates ACID compliance: atomically create booking + payment together.

DO $$
DECLARE
    v_booking_id INT;
    v_event_date TIMESTAMP;
BEGIN
    -- Retrieve the event date for event 1
    SELECT event_date INTO v_event_date FROM events WHERE event_id = 1 LIMIT 1;

    BEGIN
        -- Step 1: Insert the booking
        INSERT INTO bookings (user_id, event_id, event_date, status, total_amount)
        VALUES (1, 1, v_event_date, 'Confirmed', 150.00)
        RETURNING booking_id INTO v_booking_id;

        -- Step 2: Insert the payment record
        INSERT INTO payments (booking_id, amount, payment_method, payment_status)
        VALUES (v_booking_id, 150.00, 'Card', 'Completed');

        RAISE NOTICE 'Booking % created and payment recorded successfully.', v_booking_id;

    EXCEPTION
        WHEN OTHERS THEN
            -- Rolls back all changes in this block if anything fails
            RAISE WARNING 'Transaction failed: %. Rolling back.', SQLERRM;
            RAISE;
    END;
END;
$$;


-- 5b. Concurrency control: Using SELECT FOR UPDATE to lock a booking row
--     Prevents two concurrent sessions from double-processing the same booking.

DO $$
DECLARE
    v_booking RECORD;
BEGIN
    BEGIN
        -- Lock the row for the duration of this transaction
        SELECT * INTO v_booking
        FROM bookings
        WHERE booking_id = 1
        FOR UPDATE NOWAIT; -- NOWAIT raises error immediately if row is locked

        -- Simulate processing (e.g., confirming payment)
        UPDATE bookings SET status = 'Confirmed' WHERE booking_id = 1;

        RAISE NOTICE 'Booking 1 locked and updated successfully.';

    EXCEPTION
        WHEN lock_not_available THEN
            RAISE WARNING 'Booking 1 is currently being processed by another session.';
    END;
END;
$$;


-- =============================================================================
-- SECTION 6: INDEX ACCESS PATH DEMONSTRATION
-- =============================================================================

-- Use EXPLAIN ANALYZE to observe index access paths.
-- These demonstrate that the planner uses the indexes defined in Section 1.

-- 6a. Seq scan expected on small data; index scan on large tables:
EXPLAIN ANALYZE
SELECT * FROM bookings WHERE user_id = 5 AND status = 'Confirmed';

-- 6b. Index scan on payments using idx_payments_status_date:
EXPLAIN ANALYZE
SELECT * FROM payments WHERE payment_status = 'Completed' ORDER BY payment_date DESC LIMIT 10;

-- 6c. Bitmap Index Scan on tickets for a specific event:
EXPLAIN ANALYZE
SELECT * FROM tickets WHERE event_id = 10;
