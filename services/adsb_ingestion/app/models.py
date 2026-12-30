from dataclasses import asdict, dataclass
from datetime import datetime, timezone
from enum import Enum
from typing import Any, Optional


class SurveillanceSourceType(str, Enum):
    ADSB = "adsb"
    MLAT = "mlat"
    TISB = "tisb"
    UNKNOWN = "unknown"


_SOURCE_PRIORITY = {
    SurveillanceSourceType.ADSB: 3,
    SurveillanceSourceType.MLAT: 2,
    SurveillanceSourceType.TISB: 1,
    SurveillanceSourceType.UNKNOWN: 0,
}


def source_priority(st: SurveillanceSourceType) -> int:
    return _SOURCE_PRIORITY.get(st, 0)


def map_adsb_lol_source_type(raw_type: Optional[str]) -> SurveillanceSourceType:
    t = (raw_type or "").strip().lower()
    if t in ("adsb_icao", "adsb_icao_nt", "adsr_icao", "adsb", "mode_s"):
        return SurveillanceSourceType.ADSB
    if t in ("mlat",):
        return SurveillanceSourceType.MLAT
    if t in ("tisb_icao", "tisb_trackfile", "tisb_other", "tisb"):
        return SurveillanceSourceType.TISB
    return SurveillanceSourceType.UNKNOWN


@dataclass(frozen=True)
class NormalizedAircraftState:
    icao24: str
    callsign: Optional[str]
    latitude: float
    longitude: float
    altitude_ft: Optional[int]
    geo_altitude_ft: Optional[int]
    ground_speed_kt: Optional[float]
    heading_deg: Optional[float]
    vertical_rate_fpm: Optional[int]
    on_ground: bool
    timestamp_utc: float
    source: str
    source_type: SurveillanceSourceType
    squawk: Optional[str] = None
    registration: Optional[str] = None
    type_code: Optional[str] = None

    def to_compact_wire(self) -> list[Any]:
        """Compact positional array for batched WebSocket frames:
        [icao24, callsign, lat, lon, alt_ft, gs_kt, hdg_deg, vr_fpm, on_ground, ts, source_type, type_code]
        """
        return [
            self.icao24,
            self.callsign,
            round(self.latitude, 5),
            round(self.longitude, 5),
            self.altitude_ft,
            round(self.ground_speed_kt, 1) if self.ground_speed_kt is not None else None,
            round(self.heading_deg, 1) if self.heading_deg is not None else None,
            self.vertical_rate_fpm,
            1 if self.on_ground else 0,
            round(self.timestamp_utc, 2),
            self.source_type.value,
            self.type_code,
        ]

    def to_dict(self) -> dict[str, Any]:
        d = asdict(self)
        d["source_type"] = self.source_type.value
        d["observed_iso"] = datetime.fromtimestamp(self.timestamp_utc, tz=timezone.utc).isoformat()
        return d


def _parse_alt_ft(raw_alt: Any) -> tuple[Optional[int], bool]:
    if raw_alt == "ground":
        return 0, True
    if isinstance(raw_alt, (int, float)):
        return int(round(float(raw_alt))), False
    return None, False


def normalize_adsb_lol_aircraft(
    raw: dict[str, Any],
    snapshot_now_sec: float,
    provider_name: str = "adsb.lol",
) -> Optional[NormalizedAircraftState]:
    """Normalizes one aircraft entry from ADS-B.lol /v2/lat/... payload.
    Never infers flight destination or origin from heading or geographic position.
    """
    hex_id = str(raw.get("hex") or "").strip().lower()
    if len(hex_id) != 6:
        return None
    lat = raw.get("lat")
    lon = raw.get("lon")
    if not isinstance(lat, (int, float)) or not isinstance(lon, (int, float)):
        return None
    if not (-90.0 <= float(lat) <= 90.0 and -180.0 <= float(lon) <= 180.0):
        return None

    alt_ft, is_ground_alt = _parse_alt_ft(raw.get("alt_baro"))
    geo_alt = raw.get("alt_geom")
    geo_alt_ft = int(round(float(geo_alt))) if isinstance(geo_alt, (int, float)) else None
    seen_pos = raw.get("seen_pos")
    seen_fallback = raw.get("seen")
    age_s = float(seen_pos) if isinstance(seen_pos, (int, float)) else (
        float(seen_fallback) if isinstance(seen_fallback, (int, float)) else 0.0
    )
    ts = max(0.0, snapshot_now_sec - max(0.0, age_s))

    cs_raw = raw.get("flight")
    callsign = str(cs_raw).strip() if cs_raw is not None and str(cs_raw).strip() else None

    gs = raw.get("gs")
    track = raw.get("track")
    baro_rate = raw.get("baro_rate") if raw.get("baro_rate") is not None else raw.get("geom_rate")

    return NormalizedAircraftState(
        icao24=hex_id,
        callsign=callsign,
        latitude=float(lat),
        longitude=float(lon),
        altitude_ft=alt_ft,
        geo_altitude_ft=geo_alt_ft,
        ground_speed_kt=float(gs) if isinstance(gs, (int, float)) else None,
        heading_deg=float(track) % 360.0 if isinstance(track, (int, float)) else None,
        vertical_rate_fpm=int(round(float(baro_rate))) if isinstance(baro_rate, (int, float)) else None,
        on_ground=is_ground_alt or bool(raw.get("ground") is True),
        timestamp_utc=ts,
        source=provider_name,
        source_type=map_adsb_lol_source_type(raw.get("type")),
        squawk=str(raw.get("squawk")).strip() if raw.get("squawk") is not None else None,
        registration=str(raw.get("r")).strip().upper() if raw.get("r") else None,
        type_code=str(raw.get("t")).strip().upper() if raw.get("t") else None,
    )
