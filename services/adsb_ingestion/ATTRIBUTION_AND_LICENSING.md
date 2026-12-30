# Attribution, ODbL & Database Licensing Guide

## 1. OpenStreetMap Geometry (Airport Pipeline — Prompt 2)
- **License**: Open Database License (ODbL 1.0) — `© OpenStreetMap contributors`.
- **Obligations**:
  - Maintain explicit attribution (`"OpenStreetMap contributors"`, `license: "ODbL-1.0"`) inside every airport `metadata.json` and in app legal notices.
  - Keep OSM-derived airport infrastructure packages cleanly decoupled from proprietary datasets; any publicly redistributed Derivative Database built directly on OSM geometry falls under ODbL Share-Alike.

## 2. OurAirports Reference Data
- **License**: Public Domain (`CC0` / uncopyrighted community data curated by David Megginson).
- Safe to combine as reference coordinates/ICAO index without Share-Alike contamination when kept logically separated from non-ODbL private tables.

## 3. ADS-B.lol Live Telemetry (Prompt 3)
- **Feed usage & attribution**: Respect regional/circle queries (`/v2/lat/{lat}/lon/{lon}/dist/{nm}` capped at `<=250 nm`), never hammer individual aircraft endpoints, honor `Retry-After` / HTTP 429 cooldowns, and attribute `"ADS-B.lol (community ADS-B / MLAT / TIS-B network)"` in provider health & info views.
- **Database separation**: Do NOT merge ODbL-licensed feeder payloads into proprietary route/airline tables as a single combined public dump; store live/historical ADS-B observations in dedicated partitioned `aircraft_observations` tables cleanly separated from airport geometry and verified airline metadata.
- **Backend credential isolation**: Provider keys (`ADSB_LOL_API_KEY`, `POSTGRES_DSN`, `REDIS_URL`) live exclusively on backend workers and are never bundled into Flutter builds.
