import asyncio
import os
import time
from dataclasses import dataclass
from typing import Any, Awaitable, Callable, Optional

from ..models import NormalizedAircraftState, normalize_adsb_lol_aircraft
from ..state.redis_store import BaseRedisStateStore


@dataclass(frozen=True)
class PollRegion:
    name: str
    lat: float
    lon: float
    radius_nm: int = 250  # Hard max supported by adsb.lol /v2/lat/.../dist/


DEFAULT_HUB_REGIONS: list[PollRegion] = [
    PollRegion("NorthIndia", 28.56, 77.10, 250),
    PollRegion("WestIndia", 19.09, 72.87, 250),
    PollRegion("LondonChannel", 51.47, -0.45, 250),
    PollRegion("CentralEurope", 50.03, 8.57, 250),
    PollRegion("GulfDubai", 25.25, 55.36, 250),
    PollRegion("TokyoKanto", 35.55, 139.78, 250),
    PollRegion("USNorthEast", 40.64, -73.78, 250),
    PollRegion("USSouthEast", 33.64, -84.43, 250),
]


def parse_retry_after(header_value: Optional[str], default_sec: float = 15.0) -> float:
    if not header_value:
        return default_sec
    try:
        return max(1.0, min(300.0, float(header_value.strip())))
    except ValueError:
        return default_sec


class AdsbLolIngestionWorker:
    """Async regional ADS-B.lol ingestion worker respecting quotas & Retry-After.
    Never queries aircraft individually.
    """

    def __init__(
        self,
        state_store: BaseRedisStateStore,
        regions: Optional[list[PollRegion]] = None,
        on_batch_accepted: Optional[Callable[[list[NormalizedAircraftState]], Awaitable[None]]] = None,
        on_stale_evicted: Optional[Callable[[list[str]], Awaitable[None]]] = None,
        min_request_interval_sec: float = 1.2,
    ) -> None:
        self.state_store = state_store
        self.regions = regions or DEFAULT_HUB_REGIONS
        self.on_batch_accepted = on_batch_accepted
        self.on_stale_evicted = on_stale_evicted
        self.min_request_interval_sec = min_request_interval_sec
        self.cooldown_until_sec: float = 0.0
        self.consecutive_errors: int = 0
        self.total_ingested: int = 0
        self.total_skipped_or_stale: int = 0
        self._running = False

    def _headers(self) -> dict[str, str]:
        headers = {
            "Accept": "application/json",
            "User-Agent": "TimeToGo-Ingestion/1.0",
        }
        # Credentials live strictly on the backend environment; never shipped to clients
        api_key = os.environ.get("ADSB_LOL_API_KEY", "").strip()
        if api_key:
            headers["Authorization"] = f"Bearer {api_key}"
        return headers

    def parse_regional_payload(self, payload: dict[str, Any]) -> list[NormalizedAircraftState]:
        now_raw = payload.get("now")
        now_sec = float(now_raw) / 1000.0 if isinstance(now_raw, (int, float)) and now_raw > 1e12 else float(now_raw or time.time())
        ac_list = payload.get("ac") or payload.get("aircraft") or []
        out: list[NormalizedAircraftState] = []
        for raw in ac_list:
            if not isinstance(raw, dict):
                continue
            norm = normalize_adsb_lol_aircraft(raw, snapshot_now_sec=now_sec, provider_name="adsb.lol")
            if norm is not None:
                out.append(norm)
        return out

    async def process_payload(self, payload: dict[str, Any]) -> tuple[int, int]:
        parsed = self.parse_regional_payload(payload)
        accepted, skipped = await self.state_store.upsert_batch(parsed)
        self.total_ingested += len(accepted)
        self.total_skipped_or_stale += skipped
        if accepted and self.on_batch_accepted:
            await self.on_batch_accepted(accepted)
        evicted = await self.state_store.purge_stale()
        if evicted and self.on_stale_evicted:
            await self.on_stale_evicted(evicted)
        return len(accepted), skipped

    async def poll_region_once(self, client: Any, region: PollRegion) -> bool:
        now = time.time()
        if now < self.cooldown_until_sec:
            return False
        radius = min(max(region.radius_nm, 10), 250)
        url = f"https://api.adsb.lol/v2/lat/{region.lat:.4f}/lon/{region.lon:.4f}/dist/{radius}"
        try:
            resp = await client.get(url, headers=self._headers(), timeout=12.0)
            if resp.status_code == 429 or resp.status_code == 503:
                wait_s = parse_retry_after(resp.headers.get("Retry-After"), default_sec=20.0)
                self.cooldown_until_sec = time.time() + wait_s
                self.consecutive_errors += 1
                return False
            resp.raise_for_status()
            payload = resp.json()
            await self.process_payload(payload)
            self.consecutive_errors = 0
            return True
        except Exception:
            self.consecutive_errors += 1
            backoff = min(120.0, 2.0 ** min(self.consecutive_errors, 6))
            self.cooldown_until_sec = time.time() + backoff
            return False

    async def run_forever(self) -> None:
        import httpx

        self._running = True
        async with httpx.AsyncClient() as client:
            idx = 0
            while self._running:
                region = self.regions[idx % len(self.regions)]
                idx += 1
                await self.poll_region_once(client, region)
                await asyncio.sleep(self.min_request_interval_sec)

    def stop(self) -> None:
        self._running = False
