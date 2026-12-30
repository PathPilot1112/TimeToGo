import asyncio
import json
import time
import unittest
from pathlib import Path

from app.models import SurveillanceSourceType, normalize_adsb_lol_aircraft
from app.state.redis_store import InMemoryStateStore
from app.workers.adsb_lol_worker import AdsbLolIngestionWorker, PollRegion, parse_retry_after
from app.ws.gateway import RadarWebSocketGateway

FIXTURES = Path(__file__).resolve().parent / "fixtures"


class _FakeWs:
    def __init__(self) -> None:
        self.frames: list[dict] = []

    async def send_json(self, data: dict) -> None:
        self.frames.append(data)


class _FakeRateLimitResponse:
    def __init__(self, status_code: int, retry_after: str) -> None:
        self.status_code = status_code
        self.headers = {"Retry-After": retry_after}

    def raise_for_status(self) -> None:
        raise RuntimeError(f"HTTP {self.status_code}")

    def json(self) -> dict:
        return {}


class _FakeRateLimitClient:
    async def get(self, url: str, headers=None, timeout=None):
        return _FakeRateLimitResponse(429, "25")


class AdsbIngestionTests(unittest.IsolatedAsyncioTestCase):
    async def test_normalize_dedup_stale_and_ws_batch(self) -> None:
        payload = json.loads((FIXTURES / "adsb_lol_sample.json").read_text(encoding="utf-8"))
        # Rewrite snapshot timestamp relative to current wall clock so fresh vs 120s stale behaves deterministically
        payload["now"] = time.time()

        store = InMemoryStateStore(stale_ttl_sec=60.0)
        gateway = RadarWebSocketGateway(flush_interval_sec=0.1)
        ws_london = _FakeWs()
        await gateway.register(ws_london, lamin=50.0, lomin=-2.0, lamax=53.0, lomax=1.0)

        worker = AdsbLolIngestionWorker(
            state_store=store,
            on_batch_accepted=gateway.enqueue_updates,
            on_stale_evicted=gateway.enqueue_evictions,
        )
        accepted, skipped = await worker.process_payload(payload)
        # 2 fresh valid aircraft (406a11, 8004d2); 1 stale TIS-B (seen_pos=120s > 60s TTL); invalid hex dropped before store
        self.assertEqual(accepted, 2)
        self.assertEqual(skipped, 1)

        # Verify source_type preservation and zero destination inference
        london_ac = await store.query_bbox(50.0, -2.0, 53.0, 1.0)
        self.assertEqual(len(london_ac), 1)
        baw = london_ac[0]
        self.assertEqual(baw.icao24, "406a11")
        self.assertEqual(baw.callsign, "BAW117")
        self.assertEqual(baw.source_type, SurveillanceSourceType.ADSB)
        self.assertFalse(hasattr(baw, "destination_icao"))

        delhi_ac = await store.query_bbox(27.0, 76.0, 30.0, 78.0)
        self.assertEqual(len(delhi_ac), 1)
        self.assertEqual(delhi_ac[0].source_type, SurveillanceSourceType.MLAT)
        self.assertTrue(delhi_ac[0].on_ground)

        # Deduplicate older timestamp for 406a11
        older_dup = normalize_adsb_lol_aircraft(
            {"hex": "406a11", "lat": 51.47, "lon": -0.46, "seen_pos": 30.0, "type": "adsb_icao"},
            snapshot_now_sec=payload["now"],
        )
        self.assertIsNotNone(older_dup)
        acc2, skip2 = await store.upsert_batch([older_dup])
        self.assertEqual(acc2, [])
        self.assertEqual(skip2, 1)

        # WebSocket gateway sends compact viewport-filtered batch (only BAW117 inside London bbox)
        sent = await gateway.flush_once()
        self.assertEqual(sent, 1)
        self.assertEqual(len(ws_london.frames), 1)
        frame = ws_london.frames[0]
        self.assertEqual(frame["type"], "batch")
        self.assertEqual(len(frame["ac"]), 1)
        self.assertEqual(frame["ac"][0][0], "406a11")
        self.assertEqual(frame["ac"][0][10], "adsb")

    async def test_retry_after_header_triggers_cooldown(self) -> None:
        self.assertEqual(parse_retry_after("25"), 25.0)
        store = InMemoryStateStore()
        worker = AdsbLolIngestionWorker(state_store=store)
        ok = await worker.poll_region_once(_FakeRateLimitClient(), PollRegion("London", 51.47, -0.45, 250))
        self.assertFalse(ok)
        self.assertGreater(worker.cooldown_until_sec, time.time() + 20.0)


if __name__ == "__main__":
    unittest.main()
