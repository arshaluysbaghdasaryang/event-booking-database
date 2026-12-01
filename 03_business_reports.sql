
-- 1. EXECUTIVE REVENUE & COMMISSION REPORT, calculates gross 
-- revenue and the platform's 10% service fee per category.

SELECT 
    ec.name AS category,
    COUNT(b.booking_id) AS total_sales,
    SUM(p.amount) AS gross_revenue,
    ROUND(SUM(p.amount * 0.10), 2) AS platform_commission
FROM event_categories ec
JOIN events e ON ec.category_id = e.category_id
JOIN bookings b ON e.event_id = b.event_id
JOIN payments p ON b.booking_id = p.booking_id
WHERE p.payment_status = 'Completed'
GROUP BY ec.name
ORDER BY gross_revenue DESC;


-- 2. VENUE UTILIZATION & CAPACITY AUDIT
-- wnich venues are reaching capacity vs which are underperforming

SELECT 
    v.name AS venue_name,
    v.max_capacity,
    COUNT(t.ticket_id) AS tickets_sold,
    ROUND((COUNT(t.ticket_id)::numeric / v.max_capacity::numeric) * 100, 2) AS occupancy_percentage
FROM venues v
JOIN events e ON v.venue_id = e.venue_id
LEFT JOIN tickets t ON e.event_id = t.event_id
GROUP BY v.venue_id, v.name, v.max_capacity;


-- 3. LOYALTY ANALYTICS: "ELITE" CUSTOMERS
--  identifies users who have attended > 3 events and never cancelled

SELECT 
    u.first_name, u.last_name, u.email,
    COUNT(DISTINCT b.event_id) AS unique_events_attended
FROM users u
JOIN bookings b ON u.user_id = b.user_id
WHERE b.status = 'Confirmed'
AND u.user_id NOT IN (SELECT user_id FROM bookings WHERE status = 'Cancelled')
GROUP BY u.user_id, u.first_name, u.last_name, u.email
HAVING COUNT(DISTINCT b.event_id) >= 3;


-- 4. FINANCIAL DISCREPANCY AUDIT
--  detects "orphaned" records (Refunds without Payments or vice versa)

SELECT 
    p.payment_id, 
    r.refund_id, 
    COALESCE(p.booking_id, r.booking_id) AS booking_ref,
    CASE 
        WHEN p.payment_id IS NULL THEN 'Refund issued without payment record'
        WHEN r.refund_id IS NULL THEN 'Payment exists without refund'
    END AS audit_issue
FROM payments p
FULL OUTER JOIN refunds r ON p.booking_id = r.booking_id
WHERE p.payment_id IS NULL OR r.refund_id IS NULL;


-- 5. UPCOMING LOGISTICS CHECKLIST
-- lists equipment/inventory needed for events in the next 30 days

SELECT 
    e.event_name,
    e.event_date,
    vi.item_name,
    vi.quantity_needed
FROM events e
JOIN venue_inventory vi ON e.event_id = vi.event_id
WHERE e.event_date BETWEEN CURRENT_TIMESTAMP AND (CURRENT_TIMESTAMP + INTERVAL '30 days')
ORDER BY e.event_date ASC;


-- 6. TICKET PRICE BENCHMARKING
-- compares individual ticket prices to the average for that category

SELECT 
    e.event_name,
    tt.type_name,
    tt.price AS actual_price,
    ROUND((SELECT AVG(price) FROM ticket_types tt2 
     JOIN events e2 ON tt2.event_id = e2.event_id 
     WHERE e2.category_id = e.category_id), 2) AS category_average
FROM ticket_types tt
JOIN events e ON tt.event_id = e.event_id;


-- 7. CANCELLATION IMPACT REPORT
-- shows which event categories have the highest cancellation rates

SELECT 
    ec.name AS category,
    COUNT(b.booking_id) FILTER (WHERE b.status = 'Cancelled') AS cancellations,
    SUM(r.amount) AS total_refunded_capital
FROM event_categories ec
JOIN events e ON ec.category_id = e.category_id
JOIN bookings b ON e.event_id = b.event_id
LEFT JOIN refunds r ON b.booking_id = r.booking_id
GROUP BY ec.name
ORDER BY total_refunded_capital DESC;


-- 8. PEAK BOOKING TIMES
-- identifies when users are most active (Morning, Afternoon, Evening).

SELECT 
    CASE 
        WHEN EXTRACT(HOUR FROM booking_date) BETWEEN 0 AND 11 THEN 'Morning'
        WHEN EXTRACT(HOUR FROM booking_date) BETWEEN 12 AND 17 THEN 'Afternoon'
        ELSE 'Evening'
    END AS time_of_day,
    COUNT(*) AS total_bookings
FROM bookings
GROUP BY time_of_day
ORDER BY total_bookings DESC;