CREATE EXTENSION IF NOT EXISTS postgis;

-- Historical ADS-B observations stored separately from hot Redis live state.
-- Partitioned monthly or by ingestion day in production.
CREATE TABLE IF NOT EXISTS aircraft_observations (
    id              BIGSERIAL,
    icao24          CHAR(6) NOT NULL,
    callsign        VARCHAR(12),
    position        GEOGRAPHY(PointZ, 4326) NOT NULL,
    altitude_ft     INTEGER,
    ground_speed_kt DOUBLE PRECISION,
    heading_deg     DOUBLE PRECISION,
    vertical_rate_fpm INTEGER,
    on_ground       BOOLEAN NOT NULL DEFAULT FALSE,
    source          VARCHAR(32) NOT NULL,
    source_type     VARCHAR(16) NOT NULL, -- adsb | mlat | tisb | unknown
    squawk          VARCHAR(8),
    registration    VARCHAR(16),
    type_code       VARCHAR(12),
    observed_at     TIMESTAMPTZ NOT NULL,
    ingested_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (id, observed_at)
) PARTITION BY RANGE (observed_at);

CREATE INDEX IF NOT EXISTS idx_obs_icao_time ON aircraft_observations (icao24, observed_at DESC);
CREATE INDEX IF NOT EXISTS idx_obs_geo ON aircraft_observations USING GIST (position);

-- Default safety partition for initial local deployment
CREATE TABLE IF NOT EXISTS aircraft_observations_default
    PARTITION OF aircraft_observations DEFAULT;
