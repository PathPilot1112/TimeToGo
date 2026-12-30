import asyncio
import os
from contextlib import asynccontextmanager
from typing import Optional

from fastapi import FastAPI, Query, WebSocket, WebSocketDisconnect

from .db.postgis_writer import PostGISObservationWriter
from .state.redis_store import BaseRedisStateStore, InMemoryStateStore, RedisLiveStateManager
from .workers.adsb_lol_worker import AdsbLolIngestionWorker
from .ws.gateway import RadarWebSocketGateway


def create_app() -> FastAPI:
    redis_url = os.environ.get("REDIS_URL", "").strip()
    pg_dsn = os.environ.get("POSTGRES_DSN", "").strip() or None
    enable_poller = os.environ.get("ENABLE_INGESTION_POLLER", "true").lower() == "true"

    if redis_url:
        import redis.asyncio as aioredis

        state_store: BaseRedisStateStore = RedisLiveStateManager(aioredis.from_url(redis_url))
    else:
        state_store = InMemoryStateStore()

    postgis_writer = PostGISObservationWriter(pg_dsn)
    gateway = RadarWebSocketGateway(flush_interval_sec=1.0)

    async def on_accepted(batch):
        await gateway.enqueue_updates(batch)
        await postgis_writer.write_batch(batch)

    worker = AdsbLolIngestionWorker(
        state_store=state_store,
        on_batch_accepted=on_accepted,
        on_stale_evicted=gateway.enqueue_evictions,
    )

    @asynccontextmanager
    async def lifespan(_app: FastAPI):
        await postgis_writer.connect()
        tasks = [asyncio.create_task(gateway.run_forever())]
        if enable_poller:
            tasks.append(asyncio.create_task(worker.run_forever()))
        try:
            yield
        finally:
            worker.stop()
            gateway.stop()
            for t in tasks:
                t.cancel()
            await postgis_writer.close()

    app = FastAPI(
        title="TimeToGo Live ADS-B Ingestion Gateway",
        version="1.0.0",
        description="Regional ADS-B.lol ingestion, Redis live state, PostGIS history, and batched WebSocket streams.",
        lifespan=lifespan,
    )

    @app.get("/healthz")
    async def healthz() -> dict:
        return {
            "status": "ok",
            "ingested_total": worker.total_ingested,
            "skipped_or_stale": worker.total_skipped_or_stale,
            "cooldown_active": worker.cooldown_until_sec > 0,
        }

    @app.get("/v1/states/bbox")
    async def get_states_bbox(
        lamin: float = Query(-90.0, ge=-90.0, le=90.0),
        lomin: float = Query(-180.0, ge=-180.0, le=180.0),
        lamax: float = Query(90.0, ge=-90.0, le=90.0),
        lomax: float = Query(180.0, ge=-180.0, le=180.0),
    ) -> dict:
        items = await state_store.query_bbox(lamin, lomin, lamax, lomax)
        return {"count": len(items), "aircraft": [s.to_dict() for s in items]}

    @app.websocket("/v1/ws/radar")
    async def ws_radar(
        ws: WebSocket,
        lamin: float = -90.0,
        lomin: float = -180.0,
        lamax: float = 90.0,
        lomax: float = 180.0,
    ) -> None:
        await ws.accept()
        cid = await gateway.register(ws, lamin=lamin, lomin=lomin, lamax=lamax, lomax=lomax)
        try:
            # Send immediate initial snapshot
            initial = await state_store.query_bbox(lamin, lomin, lamax, lomax)
            await ws.send_json({
                "type": "snapshot",
                "fields": ["icao24", "callsign", "lat", "lon", "alt_ft", "gs_kt", "hdg_deg", "vr_fpm", "gnd", "ts", "src", "type"],
                "ac": [s.to_compact_wire() for s in initial[:1500]],
            })
            while True:
                msg = await ws.receive_json()
                if msg.get("type") == "subscribe_bbox":
                    await gateway.update_bbox(
                        cid,
                        float(msg.get("lamin", -90.0)),
                        float(msg.get("lomin", -180.0)),
                        float(msg.get("lamax", 90.0)),
                        float(msg.get("lomax", 180.0)),
                    )
        except WebSocketDisconnect:
            pass
        finally:
            await gateway.unregister(cid)

    return app


app = create_app()
