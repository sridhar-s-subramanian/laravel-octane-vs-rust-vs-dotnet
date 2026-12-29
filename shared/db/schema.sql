-- One schema for all three apps, so tables, types and indexes are identical.
CREATE TABLE users (
    id          bigserial PRIMARY KEY,
    name        varchar(255) NOT NULL,
    email       varchar(255) NOT NULL UNIQUE,
    password    varchar(255) NOT NULL,
    remember_token varchar(100) NULL,
    api_token   char(64)     NOT NULL UNIQUE, -- SHA-256 hex of the bearer token
    created_at  timestamptz(0) NULL,
    updated_at  timestamptz(0) NULL
);

CREATE TABLE venues (
    id          bigserial PRIMARY KEY,
    name        varchar(255) NOT NULL,
    city        varchar(255) NOT NULL,
    description text         NOT NULL,
    created_at  timestamptz(0) NULL,
    updated_at  timestamptz(0) NULL
);

CREATE TABLE slots (
    id          bigserial PRIMARY KEY,
    venue_id    bigint       NOT NULL REFERENCES venues(id),
    starts_at   timestamptz(0) NOT NULL,
    capacity    integer      NOT NULL,
    booked      integer      NOT NULL DEFAULT 0,
    created_at  timestamptz(0) NULL,
    updated_at  timestamptz(0) NULL
);
CREATE INDEX slots_venue_id_starts_at_index ON slots (venue_id, starts_at);

CREATE TABLE bookings (
    id          bigserial PRIMARY KEY,
    user_id     bigint       NOT NULL REFERENCES users(id),
    slot_id     bigint       NOT NULL REFERENCES slots(id),
    guests      integer      NOT NULL,
    status      varchar(255) NOT NULL,
    created_at  timestamptz(0) NULL,
    updated_at  timestamptz(0) NULL
);
CREATE INDEX bookings_user_id_index ON bookings (user_id);
CREATE INDEX bookings_slot_id_index ON bookings (slot_id);
