DROP TABLE IF EXISTS revenue_reports CASCADE;
DROP TABLE IF EXISTS venue_inventory CASCADE;
DROP TABLE IF EXISTS refunds CASCADE;
DROP TABLE IF EXISTS payments CASCADE;
DROP TABLE IF EXISTS tickets CASCADE;
DROP TABLE IF EXISTS ticket_types CASCADE;
DROP TABLE IF EXISTS bookings CASCADE;
DROP TABLE IF EXISTS events CASCADE;
DROP TABLE IF EXISTS event_categories CASCADE;
DROP TABLE IF EXISTS venues CASCADE;
DROP TABLE IF EXISTS users CASCADE;
DROP TABLE IF EXISTS user_roles CASCADE;

CREATE TABLE user_roles (
    role_id SERIAL PRIMARY KEY,
    role_name VARCHAR(50) UNIQUE NOT NULL 
);

CREATE TABLE users (
    user_id SERIAL PRIMARY KEY,
    role_id INT DEFAULT 3 REFERENCES user_roles(role_id), 
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(150) UNIQUE NOT NULL, 
    phone_number VARCHAR(20),
    password_hash TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE event_categories (
    category_id SERIAL PRIMARY KEY,
    name VARCHAR(100) UNIQUE NOT NULL, 
    description TEXT
);

CREATE TABLE venues (
    venue_id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    address TEXT NOT NULL,
    max_capacity INT NOT NULL, 
    contact_info TEXT
);

CREATE TABLE events (
    event_id SERIAL,
    venue_id INT REFERENCES venues(venue_id),
    category_id INT REFERENCES event_categories(category_id),
    organizer_id INT REFERENCES users(user_id),
    event_name VARCHAR(200) NOT NULL,
    event_date TIMESTAMP NOT NULL, 
    capacity INT NOT NULL, 
    is_public BOOLEAN DEFAULT TRUE,
    PRIMARY KEY (event_id, event_date) 
) PARTITION BY RANGE (event_date);

CREATE TABLE events_2026_q1 PARTITION OF events
    FOR VALUES FROM ('2026-01-01') TO ('2026-04-01');

CREATE TABLE events_2026_q2 PARTITION OF events
    FOR VALUES FROM ('2026-04-01') TO ('2026-07-01');

CREATE TABLE bookings (
    booking_id SERIAL PRIMARY KEY,
    user_id INT REFERENCES users(user_id),
    event_id INT,
    event_date TIMESTAMP,
    booking_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    status VARCHAR(50) NOT NULL DEFAULT 'Pending', 
    total_amount DECIMAL(10, 2) NOT NULL,
    FOREIGN KEY (event_id, event_date) REFERENCES events(event_id, event_date)
);

CREATE TABLE ticket_types (
    ticket_type_id SERIAL PRIMARY KEY,
    event_id INT,
    event_date TIMESTAMP,
    type_name VARCHAR(50) NOT NULL, 
    price DECIMAL(10, 2) NOT NULL,
    FOREIGN KEY (event_id, event_date) REFERENCES events(event_id, event_date)
);

CREATE TABLE tickets (
    ticket_id SERIAL PRIMARY KEY,
    booking_id INT REFERENCES bookings(booking_id),
    event_id INT,
    event_date TIMESTAMP,
    ticket_type_id INT REFERENCES ticket_types(ticket_type_id),
    barcode VARCHAR(100) UNIQUE NOT NULL,
    seat_number VARCHAR(20),
    FOREIGN KEY (event_id, event_date) REFERENCES events(event_id, event_date)
);

CREATE TABLE payments (
    payment_id SERIAL PRIMARY KEY,
    booking_id INT REFERENCES bookings(booking_id),
    amount DECIMAL(10, 2) NOT NULL,
    payment_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    payment_method VARCHAR(50), 
    payment_status VARCHAR(50) DEFAULT 'Completed'
);

CREATE TABLE refunds (
    refund_id SERIAL PRIMARY KEY,
    booking_id INT REFERENCES bookings(booking_id),
    amount DECIMAL(10, 2) NOT NULL,
    refund_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    reason TEXT 
);

CREATE TABLE venue_inventory (
    inventory_id SERIAL PRIMARY KEY,
    event_id INT,
    event_date TIMESTAMP,
    item_name VARCHAR(100) NOT NULL, 
    quantity_needed INT NOT NULL,
    FOREIGN KEY (event_id, event_date) REFERENCES events(event_id, event_date)
);

CREATE TABLE revenue_reports (
    report_id SERIAL PRIMARY KEY,
    event_id INT,
    event_date TIMESTAMP,
    total_revenue DECIMAL(15, 2),
    generated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (event_id, event_date) REFERENCES events(event_id, event_date)
);

CREATE INDEX idx_event_date ON events (event_date);
CREATE INDEX idx_user_email ON users (email);
CREATE INDEX idx_booking_user_status ON bookings (user_id, status);
