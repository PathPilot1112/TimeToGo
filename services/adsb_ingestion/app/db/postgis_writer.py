from datetime import datetime, timezone
from typing import Optional

from ..models import NormalizedAircraftState


class PostGISObservationWriter:
    """Writes batched historical ADS-B observations into PostgreSQL + PostGIS asynchronously."""

    def __init__(self, dsn: Optional[str] = None) -> None:
        self.dsn = dsn
        self._pool = None

    async def connect(self) -> None:
        if not self.dsn:
            return
        import asyncpg

        self._pool = await asyncpg.create_pool(self.dsn, min_size=1, max_size=5)

    async def close(self) -> None:
        if self._pool is not None:
            await self._pool.close()
            self._pool = None

    async def write_batch(self, states: list[NormalizedAircraftState]) -> int:
        if not states or self._pool is None:
            return 0
        rows = [
            (
                s.icao24,
                s.callsign,
                s.longitude,
                s.latitude,
                float(s.altitude_ft or 0) * 0.3048,
                s.altitude_ft,
                s.ground_speed_kt,
                s.heading_deg,
                s.vertical_rate_fpm,
                s.on_ground,
                s.source,
                s.source_type.value,
                s.squawk,
                s.registration,
                s.type_code,
                datetime.fromtimestamp(s.timestamp_utc, tz=timezone.utc),
            )
            for s in states
        ]
        sql = """
        INSERT INTO aircraft_observations (
            icao24, callsign, position, altitude_ft, ground_speed_kt, heading_deg,
            vertical_rate_fpm, on_ground, source, source_type, squawk,
            registration, type_code, observed_at
        ) VALUES (
            $1, $2, ST_SetSRID(ST_MakePoint($3, $4, $5), 4326)::geography,
            $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16
        )
        """
        async with self._pool.acquire() as conn:
            await conn.executemany(sql, rows)
        return len(rows)
