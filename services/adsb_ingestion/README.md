# Global Live ADS-B Ingestion Service

FastAPI + async regional `adsb.lol` worker + Redis live spatial state + partitioned PostgreSQL/PostGIS history + batched WebSocket gateway.

## API Endpoints & WebSocket Protocol

### `GET /healthz`
Returns ingestion counters and rate-limit cooldown status.

### `GET /v1/states/bbox?lamin=...&lomin=...&lamax=...&lomax=...`
Queries live Redis spatial state for aircraft inside the requested bounding box. Returns normalized telemetry (`icao24`, `callsign`, `latitude`, `longitude`, `altitude_ft`, `ground_speed_kt`, `heading_deg`, `vertical_rate_fpm`, `on_ground`, `timestamp_utc`, `source`, `source_type`) without ever inferring unverified destinations.

### `WS /v1/ws/radar?lamin=...&lomin=...&lamax=...&lomax=...`
1. Sends an immediate `snapshot` JSON message containing compact positional arrays (`fields` header + `ac` tuples).
2. Flushes 1 Hz batched `batch` messages containing updated aircraft inside the client's subscribed bounding box plus `evict` ICAO24 IDs when aircraft go stale.
3. Clients can update their viewport dynamically by sending:
   ```json
   {"type": "subscribe_bbox", "lamin": 50.5, "lomin": -1.5, "lamax": 52.5, "lomax": 0.5}
   ```

## Running Tests (Recorded ADS-B.lol Payloads)
```bash
cd services/adsb_ingestion
python3 -m unittest discover -s tests -v
```
