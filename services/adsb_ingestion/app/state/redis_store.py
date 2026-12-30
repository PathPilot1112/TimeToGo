import asyncio
import json
import time
from typing import Optional

from ..models import NormalizedAircraftState, source_priority


class BaseRedisStateStore:
    async def upsert_batch(self, states: list[NormalizedAircraftState]) -> tuple[list[NormalizedAircraftState], int]:
        raise NotImplementedError

    async def purge_stale(self, now_sec: Optional[float] = None) -> list[str]:
        raise NotImplementedError

    async def query_bbox(self, lamin: float, lomin: float, lamax: float, lomax: float) -> list[NormalizedAircraftState]:
        raise NotImplementedError


class InMemoryStateStore(BaseRedisStateStore):
    """Redis-semantics equivalent state store for unit tests & local dry-runs."""

    def __init__(self, stale_ttl_sec: float = 90.0) -> None:
        self.stale_ttl_sec = stale_ttl_sec
        self._items: dict[str, NormalizedAircraftState] = {}
        self._lock = asyncio.Lock()

    async def upsert_batch(self, states: list[NormalizedAircraftState]) -> tuple[list[NormalizedAircraftState], int]:
        accepted: list[NormalizedAircraftState] = []
        deduped_or_stale = 0
        now = time.time()
        async with self._lock:
            for st in states:
                if now - st.timestamp_utc > self.stale_ttl_sec:
                    deduped_or_stale += 1
                    continue
                prev = self._items.get(st.icao24)
                if prev is not None:
                    # Reject older observation unless higher-fidelity source at nearly identical timestamp
                    if st.timestamp_utc + 0.5 < prev.timestamp_utc:
                        deduped_or_stale += 1
                        continue
                    if abs(st.timestamp_utc - prev.timestamp_utc) <= 0.5 and source_priority(st.source_type) < source_priority(prev.source_type):
                        deduped_or_stale += 1
                        continue
                self._items[st.icao24] = st
                accepted.append(st)
        return accepted, deduped_or_stale

    async def purge_stale(self, now_sec: Optional[float] = None) -> list[str]:
        now = now_sec if now_sec is not None else time.time()
        evicted: list[str] = []
        async with self._lock:
            for icao, st in list(self._items.items()):
                if now - st.timestamp_utc > self.stale_ttl_sec:
                    evicted.append(icao)
                    del self._items[icao]
        return evicted

    async def query_bbox(self, lamin: float, lomin: float, lamax: float, lomax: float) -> list[NormalizedAircraftState]:
        async with self._lock:
            return [
                st
                for st in self._items.values()
                if lamin <= st.latitude <= lamax and lomin <= st.longitude <= lomax
            ]


class RedisLiveStateManager(BaseRedisStateStore):
    """Production async Redis live state manager using Redis Hash + GEO spatial index."""

    KEY_GEO = "adsb:geo:live"
    KEY_PREFIX = "adsb:ac:"

    def __init__(self, redis_client, stale_ttl_sec: float = 90.0) -> None:
        self.redis = redis_client
        self.stale_ttl_sec = stale_ttl_sec

    async def upsert_batch(self, states: list[NormalizedAircraftState]) -> tuple[list[NormalizedAircraftState], int]:
        accepted: list[NormalizedAircraftState] = []
        skipped = 0
        now = time.time()
        pipe = self.redis.pipeline()

        existing_raw = await self.redis.mget([f"{self.KEY_PREFIX}{s.icao24}" for s in states]) if states else []
        for idx, st in enumerate(states):
            if now - st.timestamp_utc > self.stale_ttl_sec:
                skipped += 1
                continue
            prev_bytes = existing_raw[idx] if idx < len(existing_raw) else None
            if prev_bytes:
                prev = json.loads(prev_bytes)
                prev_ts = float(prev.get("timestamp_utc", 0.0))
                if st.timestamp_utc + 0.5 < prev_ts:
                    skipped += 1
                    continue
            key = f"{self.KEY_PREFIX}{st.icao24}"
            pipe.set(key, json.dumps(st.to_dict()), ex=int(self.stale_ttl_sec))
            pipe.geoadd(self.KEY_GEO, (st.longitude, st.latitude, st.icao24))
            accepted.append(st)

        if accepted:
            await pipe.execute()
        return accepted, skipped

    async def purge_stale(self, now_sec: Optional[float] = None) -> list[str]:
        # Stale hashes expire via Redis TTL; prune orphan members from GEO set
        members = await self.redis.zrange(self.KEY_GEO, 0, -1)
        evicted: list[str] = []
        if not members:
            return evicted
        keys = [f"{self.KEY_PREFIX}{m.decode() if isinstance(m, bytes) else m}" for m in members]
        vals = await self.redis.mget(keys)
        for member, val in zip(members, vals):
            if val is None:
                icao = member.decode() if isinstance(member, bytes) else str(member)
                evicted.append(icao)
        if evicted:
            await self.redis.zrem(self.KEY_GEO, *evicted)
        return evicted

    async def query_bbox(self, lamin: float, lomin: float, lamax: float, lomax: float) -> list[NormalizedAircraftState]:
        center_lat = (lamin + lamax) * 0.5
        center_lon = (lomin + lomax) * 0.5
        radius_km = max(50.0, max(abs(lamax - lamin), abs(lomax - lomin)) * 111.0 * 0.75)
        icaos = await self.redis.geosearch(
            self.KEY_GEO,
            longitude=center_lon,
            latitude=center_lat,
            radius=min(radius_km, 8000.0),
            unit="km",
        )
        if not icaos:
            return []
        keys = [f"{self.KEY_PREFIX}{c.decode() if isinstance(c, bytes) else c}" for c in icaos]
        raw_vals = await self.redis.mget(keys)
        from ..models import SurveillanceSourceType

        out: list[NormalizedAircraftState] = []
        for raw in raw_vals:
            if not raw:
                continue
            d = json.loads(raw)
            lat = float(d["latitude"])
            lon = float(d["longitude"])
            if not (lamin <= lat <= lamax and lomin <= lon <= lomax):
                continue
            out.append(
                NormalizedAircraftState(
                    icao24=d["icao24"],
                    callsign=d.get("callsign"),
                    latitude=lat,
                    longitude=lon,
                    altitude_ft=d.get("altitude_ft"),
                    geo_altitude_ft=d.get("geo_altitude_ft"),
                    ground_speed_kt=d.get("ground_speed_kt"),
                    heading_deg=d.get("heading_deg"),
                    vertical_rate_fpm=d.get("vertical_rate_fpm"),
                    on_ground=bool(d.get("on_ground")),
                    timestamp_utc=float(d["timestamp_utc"]),
                    source=d["source"],
                    source_type=SurveillanceSourceType(d["source_type"]),
                    squawk=d.get("squawk"),
                    registration=d.get("registration"),
                    type_code=d.get("type_code"),
                )
            )
        return out
