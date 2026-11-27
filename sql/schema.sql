-- Portable analytical schema: PostgreSQL and SQLite.
CREATE TABLE sites (site_id INTEGER PRIMARY KEY, site_name TEXT NOT NULL, site_type TEXT NOT NULL);
CREATE TABLE users (user_id INTEGER PRIMARY KEY, site_id INTEGER NOT NULL REFERENCES sites(site_id), signup_date TEXT NOT NULL, user_type TEXT NOT NULL);
CREATE TABLE vendors (vendor_id INTEGER PRIMARY KEY, site_id INTEGER NOT NULL REFERENCES sites(site_id), vendor_name TEXT NOT NULL, cuisine TEXT NOT NULL);
CREATE TABLE menu_items (item_id INTEGER PRIMARY KEY, vendor_id INTEGER NOT NULL REFERENCES vendors(vendor_id), item_name TEXT NOT NULL, category TEXT NOT NULL, price_paise INTEGER NOT NULL CHECK(price_paise > 0));
CREATE TABLE sessions (session_id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL REFERENCES users(user_id), site_id INTEGER NOT NULL REFERENCES sites(site_id), session_ts TEXT NOT NULL, session_date TEXT NOT NULL, week_start TEXT NOT NULL, month_start TEXT NOT NULL, month_index INTEGER NOT NULL, day_index INTEGER NOT NULL, hour INTEGER NOT NULL, device TEXT NOT NULL, checkout_variant TEXT NOT NULL);
CREATE TABLE app_events (event_id INTEGER PRIMARY KEY, session_id INTEGER NOT NULL REFERENCES sessions(session_id), event_name TEXT NOT NULL, event_ts TEXT NOT NULL, step INTEGER NOT NULL, UNIQUE(session_id, step));
CREATE TABLE orders (order_id INTEGER PRIMARY KEY, session_id INTEGER NOT NULL UNIQUE REFERENCES sessions(session_id), vendor_id INTEGER NOT NULL REFERENCES vendors(vendor_id), status TEXT NOT NULL CHECK(status IN ('completed','cancelled','payment_failed')), payment_method TEXT NOT NULL, failure_reason TEXT, is_preorder INTEGER NOT NULL CHECK(is_preorder IN (0,1)), amount_paise INTEGER NOT NULL CHECK(amount_paise > 0), prep_minutes INTEGER, rating INTEGER CHECK(rating BETWEEN 1 AND 5));
CREATE TABLE order_items (order_id INTEGER NOT NULL REFERENCES orders(order_id), item_id INTEGER NOT NULL REFERENCES menu_items(item_id), quantity INTEGER NOT NULL CHECK(quantity > 0), unit_price_paise INTEGER NOT NULL CHECK(unit_price_paise > 0), PRIMARY KEY(order_id,item_id));
CREATE INDEX idx_sessions_date ON sessions(session_date);
CREATE INDEX idx_sessions_user ON sessions(user_id);
CREATE INDEX idx_sessions_site ON sessions(site_id);
CREATE INDEX idx_events_name ON app_events(event_name,session_id);
CREATE INDEX idx_orders_status ON orders(status);
CREATE INDEX idx_orders_vendor ON orders(vendor_id);
