-- data_population,
--Data generated using PostgreSQL native generate_series() function
-- to ensure referential integrity across 11,000+ records, with the help of GOOGLE GEMNI
INSERT INTO user_roles (role_name) VALUES ('Admin'), ('Stakeholder'), ('Customer');
INSERT INTO event_categories (name) VALUES ('Concert'), ('Tech'), ('Art'), ('Sports');
INSERT INTO venues (name, address, max_capacity) 
SELECT 'Venue ' || i, 'Address ' || i, 500 FROM generate_series(1, 20) i;

-- 2. generating 1,000 Users
INSERT INTO users (role_id, first_name, last_name, email, password_hash)
SELECT 
    3, 
    'FirstName' || i, 
    'LastName' || i, 
    'user' || i || '@example.com',
    'hashed_password'
FROM generate_series(1, 1000) i;

-- 3. generating 1,000 Events 
INSERT INTO events (venue_id, category_id, organizer_id, event_name, event_date, capacity)
SELECT 
    (i % 20) + 1, -- Cycles through 20 venues
    (i % 4) + 1,  -- Cycles through 4 categories
    (i % 100) + 1, -- Cycles through first 100 users
    'Grand Event ' || i,
    '2026-02-01'::timestamp + (i * interval '1 hour'), -- Spreads them out
    200
FROM generate_series(1, 1000) i;

-- 4. generatin 2,000 Bookings 
INSERT INTO bookings (user_id, event_id, event_date, status, total_amount)
SELECT 
    (i % 1000) + 1, -- Links to all 1000 users
    (i % 1000) + 1, -- Links to all 1000 events
    e.event_date,
    CASE WHEN i % 10 = 0 THEN 'Cancelled' ELSE 'Confirmed' END,
    100.00
FROM generate_series(1, 2000) i
JOIN events e ON e.event_id = ((i % 1000) + 1);

-- 5. generatin 3,000 Tickets
INSERT INTO tickets (booking_id, event_id, event_date, ticket_type_id, barcode)
SELECT 
    (i % 2000) + 1,
    b.event_id,
    b.event_date,
    NULL,
    'BC-' || i
FROM generate_series(1, 3000) i
JOIN bookings b ON b.booking_id = ((i % 2000) + 1);

-- 6. generatin 1,500 Payments
INSERT INTO payments (booking_id, amount, payment_method)
SELECT 
    i, 
    100.00, 
    'Card'
FROM generate_series(1, 1500) i;

-- 7. generatin 500 Refunds
INSERT INTO refunds (booking_id, amount, reason)
SELECT 
    i * 4, -- Picks random bookings
    50.00, 
    'User requested'
FROM generate_series(1, 500) i;

-- 8. generating 2,000 Revenue Report entries
INSERT INTO revenue_reports (event_id, event_date, total_revenue)
SELECT 
    event_id, 
    event_date, 
    2000.00
FROM events;