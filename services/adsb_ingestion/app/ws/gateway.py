import asyncio
from dataclasses import dataclass
from typing import Any, Protocol

from ..models import NormalizedAircraftState


class WebSocketLike(Protocol):
    async def send_json(self, data: Any) -> None: ...


@dataclass
class RadarSubscription:
    ws: WebSocketLike
    lamin: float = -90.0
    lomin: float = -180.0
    lamax: float = 90.0
    lomax: float = 180.0
    seq: int = 0

    def contains(self, lat: float, lon: float) -> bool:
        return self.lamin <= lat <= self.lamax and self.lomin <= lon <= self.lomax


class RadarWebSocketGateway:
    """Coalesces high-frequency ingestion updates into 1 Hz compact viewport-filtered WebSocket batches."""

    def __init__(self, flush_interval_sec: float = 1.0) -> None:
        self.flush_interval_sec = flush_interval_sec
        self._clients: dict[int, RadarSubscription] = {}
        self._pending_updates: dict[str, NormalizedAircraftState] = {}
        self._pending_evictions: set[str] = set()
        self._lock = asyncio.Lock()
        self._running = False

    async def register(self, ws: WebSocketLike, lamin: float = -90.0, lomin: float = -180.0, lamax: float = 90.0, lomax: float = 180.0) -> int:
        cid = id(ws)
        async with self._lock:
            self._clients[cid] = RadarSubscription(ws=ws, lamin=lamin, lomin=lomin, lamax=lamax, lomax=lomax)
        return cid

    async def update_bbox(self, cid: int, lamin: float, lomin: float, lamax: float, lomax: float) -> None:
        async with self._lock:
            if cid in self._clients:
                sub = self._clients[cid]
                sub.lamin, sub.lomin, sub.lamax, sub.lomax = lamin, lomin, lamax, lomax

    async def unregister(self, cid: int) -> None:
        async with self._lock:
            self._clients.pop(cid, None)

    async def enqueue_updates(self, states: list[NormalizedAircraftState]) -> None:
        async with self._lock:
            for st in states:
                self._pending_updates[st.icao24] = st
                self._pending_evictions.discard(st.icao24)

    async def enqueue_evictions(self, icaos: list[str]) -> None:
        async with self._lock:
            for icao in icaos:
                self._pending_evictions.add(icao)
                self._pending_updates.pop(icao, None)

    async def flush_once(self) -> int:
        async with self._lock:
            if not self._clients or (not self._pending_updates and not self._pending_evictions):
                return 0
            updates = list(self._pending_updates.values())
            evictions = sorted(self._pending_evictions)
            self._pending_updates.clear()
            self._pending_evictions.clear()
            subs = list(self._clients.items())

        sent_count = 0
        dead: list[int] = []
        for cid, sub in subs:
            matched = [u.to_compact_wire() for u in updates if sub.contains(u.latitude, u.longitude)]
            if not matched and not evictions:
                continue
            sub.seq += 1
            frame = {
                "type": "batch",
                "seq": sub.seq,
                "fields": ["icao24", "callsign", "lat", "lon", "alt_ft", "gs_kt", "hdg_deg", "vr_fpm", "gnd", "ts", "src", "type"],
                "ac": matched,
                "evict": evictions,
            }
            try:
                await sub.ws.send_json(frame)
                sent_count += 1
            except Exception:
                dead.append(cid)

        if dead:
            async with self._lock:
                for cid in dead:
                    self._clients.pop(cid, None)
        return sent_count

    async def run_forever(self) -> None:
        self._running = True
        while self._running:
            await asyncio.sleep(self.flush_interval_sec)
            await self.flush_once()

    def stop(self) -> None:
        self._running = False
