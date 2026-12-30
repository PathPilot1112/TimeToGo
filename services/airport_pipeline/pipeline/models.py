from dataclasses import dataclass, field
from typing import Any, Literal, Optional


@dataclass(frozen=True)
class SourceProvenance:
    source: Literal["ourairports", "openstreetmap", "licensed_3d_tiles", "procedural_decor"]
    source_id: str
    osm_type: Optional[str] = None
    osm_version: Optional[int] = None
    license_name: str = "ODbL-1.0"
    attribution: str = "OpenStreetMap contributors"
    source_timestamp: Optional[str] = None


@dataclass(frozen=True)
class AirportReference:
    icao: str
    iata: Optional[str]
    name: str
    latitude_deg: float
    longitude_deg: float
    elevation_m: float
    country_code: str
    source: SourceProvenance


@dataclass(frozen=True)
class LightingInfo:
    runway_edge_lighted: Optional[bool]
    taxiway_lighting_tags: dict[str, str]
    light_fixtures_count: int


@dataclass
class RunwayFeature:
    ident: str
    centerline_wgs84: list[tuple[float, float]]
    width_m: float
    surface: Optional[str]
    lighted: Optional[bool]
    displaced_threshold_m: Optional[float]
    thresholds_wgs84: list[tuple[str, float, float]]
    provenance: SourceProvenance


@dataclass
class TaxiwayFeature:
    kind: Literal["taxiway", "taxilane"]
    ref: Optional[str]
    centerline_wgs84: list[tuple[float, float]]
    width_m: float
    lighted: Optional[bool]
    provenance: SourceProvenance


@dataclass
class PolygonFeature:
    kind: Literal["boundary", "apron", "terminal", "hangar"]
    name: Optional[str]
    ring_wgs84: list[tuple[float, float]]
    height_m: Optional[float]
    provenance: SourceProvenance


@dataclass
class ParkingSpotFeature:
    kind: Literal["gate", "parking_position"]
    ref: Optional[str]
    lat: float
    lon: float
    heading_deg: Optional[float]
    provenance: SourceProvenance


@dataclass
class Tiles3DReference:
    provider: str
    tileset_url: Optional[str]
    license_note: str
    streaming_only: bool = True


@dataclass
class ValidatedAirportGeometry:
    airport: AirportReference
    boundaries: list[PolygonFeature] = field(default_factory=list)
    runways: list[RunwayFeature] = field(default_factory=list)
    taxiways: list[TaxiwayFeature] = field(default_factory=list)
    aprons: list[PolygonFeature] = field(default_factory=list)
    terminals: list[PolygonFeature] = field(default_factory=list)
    hangars: list[PolygonFeature] = field(default_factory=list)
    parking_spots: list[ParkingSpotFeature] = field(default_factory=list)
    lighting: Optional[LightingInfo] = None
    tiles_3d_context: Optional[Tiles3DReference] = None
    validation_warnings: list[str] = field(default_factory=list)
    source_timestamps: dict[str, str] = field(default_factory=dict)

    def to_metadata_dict(self) -> dict[str, Any]:
        return {
            "schema_version": "1.0.0",
            "airport": {
                "icao": self.airport.icao,
                "iata": self.airport.iata,
                "name": self.airport.name,
                "lat": self.airport.latitude_deg,
                "lon": self.airport.longitude_deg,
                "elevation_m": self.airport.elevation_m,
                "country_code": self.airport.country_code,
            },
            "feature_counts": {
                "boundaries": len(self.boundaries),
                "runways": len(self.runways),
                "taxiways": len([t for t in self.taxiways if t.kind == "taxiway"]),
                "taxilanes": len([t for t in self.taxiways if t.kind == "taxilane"]),
                "aprons": len(self.aprons),
                "terminals": len(self.terminals),
                "hangars": len(self.hangars),
                "gates": len([p for p in self.parking_spots if p.kind == "gate"]),
                "parking_positions": len([p for p in self.parking_spots if p.kind == "parking_position"]),
            },
            "gates": [
                {
                    "kind": p.kind,
                    "ref": p.ref,
                    "lat": p.lat,
                    "lon": p.lon,
                    "heading_deg": p.heading_deg,
                    "provenance": p.provenance.__dict__,
                }
                for p in self.parking_spots
            ],
            "runways": [
                {
                    "ident": r.ident,
                    "width_m": r.width_m,
                    "surface": r.surface,
                    "lighted": r.lighted,
                    "thresholds": [
                        {"label": lbl, "lat": la, "lon": lo} for lbl, la, lo in r.thresholds_wgs84
                    ],
                    "provenance": r.provenance.__dict__,
                }
                for r in self.runways
            ],
            "lighting": self.lighting.__dict__ if self.lighting else None,
            "tiles_3d_context": self.tiles_3d_context.__dict__ if self.tiles_3d_context else None,
            "provenance_licenses": [
                {"source": "ourairports", "license": "Public Domain (CC0)"},
                {"source": "openstreetmap", "license": "ODbL-1.0", "attribution": "OpenStreetMap contributors"},
            ],
            "source_timestamps": self.source_timestamps,
            "validation_warnings": self.validation_warnings,
        }
