-- Deterministic seed data: 1,000 users, 50 venues, 12,000 slots, 20,000 bookings.
-- User N's bearer token is "token-N"; the table stores its SHA-256 hex.
INSERT INTO users (id, name, email, password, api_token, created_at, updated_at)
SELECT n, 'User ' || n, 'user' || n || '@example.test',
       '$2y$12$ma79K3Gx.LX11J7oG8eR7ebGGjnnhN1PH3.AmyN0WRQvXUnvIegXG', -- bcrypt of "password"
       encode(sha256(convert_to('token-' || n, 'UTF8')), 'hex'),
       '2026-12-01 00:00:00', '2026-12-01 00:00:00'
FROM generate_series(1, 1000) AS n;

INSERT INTO venues (id, name, city, description, created_at, updated_at)
SELECT n, 'Venue ' || n,
       (ARRAY['Dubai','Abu Dhabi','Muscat','Cairo','Riyadh'])[1 + (n % 5)],
       'An indoor activity venue with timed entry slots. Venue number ' || n || '. '
         || repeat('Family friendly, wheelchair accessible, lockers on site. ', 4),
       '2026-12-01 00:00:00', '2026-12-01 00:00:00'
FROM generate_series(1, 50) AS n;

-- 50 venues x 30 days (Jan 1 to 30, 2027) x 8 hourly slots from 09:00.
INSERT INTO slots (id, venue_id, starts_at, capacity, booked, created_at, updated_at)
SELECT row_number() OVER (ORDER BY v, d, h), v,
       timestamptz '2027-01-01 09:00:00+00' + (d || ' days')::interval + (h || ' hours')::interval,
       40, 0, '2026-12-01 00:00:00', '2026-12-01 00:00:00'
FROM generate_series(1, 50) AS v, generate_series(0, 29) AS d, generate_series(0, 7) AS h;

-- 20 bookings per user, 1 or 2 guests each, spread over all slots.
INSERT INTO bookings (id, user_id, slot_id, guests, status, created_at, updated_at)
SELECT n, 1 + ((n - 1) % 1000), 1 + ((n * 7919) % 12000), 1 + (n % 2), 'confirmed',
       '2026-12-10 00:00:00', '2026-12-10 00:00:00'
FROM generate_series(1, 20000) AS n;

UPDATE slots SET booked = b.total
FROM (SELECT slot_id, sum(guests) AS total FROM bookings GROUP BY slot_id) AS b
WHERE slots.id = b.slot_id;

SELECT setval('users_id_seq', 1000), setval('venues_id_seq', 50),
       setval('slots_id_seq', 12000), setval('bookings_id_seq', 20000);
ANALYZE;
