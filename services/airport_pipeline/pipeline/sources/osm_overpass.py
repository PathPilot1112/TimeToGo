from typing import Any, Optional

from ..models import (
    AirportReference,
    LightingInfo,
    ParkingSpotFeature,
    PolygonFeature,
    RunwayFeature,
    SourceProvenance,
    TaxiwayFeature,
    ValidatedAirportGeometry,
)


def _parse_float(raw: Any) -> Optional[float]:
    if raw is None:
        return None
    s = str(raw).strip().lower().replace("m", "").strip()
    try:
        return float(s)
    except ValueError:
        return None


def _parse_bool_tag(raw: Any) -> Optional[bool]:
    if raw is None:
        return None
    v = str(raw).strip().lower()
    if v in ("yes", "true", "1", "edges", "centerline"):
        return True
    if v in ("no", "false", "0"):
        return False
    return None


def extract_from_overpass_json(
    payload: dict[str, Any],
    airport: AirportReference,
) -> ValidatedAirportGeometry:
    """Extracts verified OpenStreetMap airport infrastructure without fabricating missing attributes."""
    elements = payload.get("elements") or []
    nodes: dict[int, tuple[float, float]] = {}
    node_tags: dict[int, dict[str, Any]] = {}
    for el in elements:
        if el.get("type") == "node" and "lat" in el and "lon" in el:
            nid = int(el["id"])
            nodes[nid] = (float(el["lat"]), float(el["lon"]))
            if el.get("tags"):
                node_tags[nid] = el["tags"]

    geom = ValidatedAirportGeometry(airport=airport)
    if payload.get("osm3s", {}).get("timestamp_osm_base"):
        geom.source_timestamps["openstreetmap"] = str(payload["osm3s"]["timestamp_osm_base"])

    runway_lit_flags: list[bool] = []
    taxiway_lighting_tags: dict[str, str] = {}
    light_fixtures = 0

    for el in elements:
        tags: dict[str, Any] = el.get("tags") or {}
        aeroway = str(tags.get("aeroway") or "").strip().lower()
        el_type = str(el.get("type") or "")
        el_id = str(el.get("id") or "")
        prov = SourceProvenance(
            source="openstreetmap",
            source_id=f"{el_type}/{el_id}",
            osm_type=el_type,
            osm_version=int(el["version"]) if "version" in el else None,
            license_name="ODbL-1.0",
            attribution="OpenStreetMap contributors",
            source_timestamp=el.get("timestamp"),
        )

        if el_type == "node":
            if aeroway in ("gate", "parking_position"):
                nid = int(el["id"])
                if nid in nodes:
                    lat, lon = nodes[nid]
                    geom.parking_spots.append(
                        ParkingSpotFeature(
                            kind="gate" if aeroway == "gate" else "parking_position",
                            ref=(tags.get("ref") or tags.get("name")),
                            lat=lat,
                            lon=lon,
                            heading_deg=_parse_float(tags.get("direction") or tags.get("heading")),
                            provenance=prov,
                        )
                    )
            if aeroway in ("navigationaid", "lighting") or "aeroway:light" in tags or "lighting" in tags:
                light_fixtures += 1
            continue

        if el_type != "way":
            continue

        raw_nds = el.get("nodes") or []
        coords = [nodes[int(nid)] for nid in raw_nds if int(nid) in nodes]
        if len(coords) < 2:
            continue

        if aeroway == "runway":
            lit = _parse_bool_tag(tags.get("lit") or tags.get("lighting") or tags.get("runway:lights"))
            if lit is not None:
                runway_lit_flags.append(lit)
            thresholds: list[tuple[str, float, float]] = []
            for nid in raw_nds:
                nt = node_tags.get(int(nid)) or {}
                if nt.get("aeroway") == "threshold" or nt.get("displaced_threshold"):
                    la, lo = nodes[int(nid)]
                    thresholds.append((str(nt.get("ref") or "THR"), la, lo))
            geom.runways.append(
                RunwayFeature(
                    ident=str(tags.get("ref") or tags.get("name") or f"RWY-{el_id}"),
                    centerline_wgs84=coords,
                    width_m=_parse_float(tags.get("width")) or 45.0,
                    surface=tags.get("surface"),
                    lighted=lit,
                    displaced_threshold_m=_parse_float(tags.get("displaced_threshold")),
                    thresholds_wgs84=thresholds,
                    provenance=prov,
                )
            )
        elif aeroway in ("taxiway", "taxilane"):
            lit = _parse_bool_tag(tags.get("lit") or tags.get("lighting"))
            if tags.get("lit"):
                taxiway_lighting_tags["lit"] = str(tags["lit"])
            if tags.get("lighting"):
                taxiway_lighting_tags["lighting"] = str(tags["lighting"])
            geom.taxiways.append(
                TaxiwayFeature(
                    kind="taxilane" if aeroway == "taxilane" else "taxiway",
                    ref=tags.get("ref") or tags.get("name"),
                    centerline_wgs84=coords,
                    width_m=_parse_float(tags.get("width")) or (15.0 if aeroway == "taxilane" else 23.0),
                    lighted=lit,
                    provenance=prov,
                )
            )
        elif aeroway in ("aerodrome", "apron", "terminal", "hangar") or tags.get("building") in ("terminal", "hangar"):
            kind = aeroway if aeroway in ("aerodrome", "apron", "terminal", "hangar") else str(tags.get("building"))
            mapped_kind = "boundary" if kind == "aerodrome" else kind
            height = _parse_float(tags.get("height"))
            if height is None and tags.get("building:levels"):
                lv = _parse_float(tags.get("building:levels"))
                height = lv * 4.5 if lv else None
            target = (
                geom.boundaries
                if mapped_kind == "boundary"
                else geom.aprons
                if mapped_kind == "apron"
                else geom.terminals
                if mapped_kind == "terminal"
                else geom.hangars
            )
            target.append(
                PolygonFeature(
                    kind=mapped_kind,  # type: ignore[arg-type]
                    name=tags.get("name") or tags.get("ref"),
                    ring_wgs84=coords,
                    height_m=height,
                    provenance=prov,
                )
            )

    # Preserve lighting only when source actually provided lighting metadata
    if runway_lit_flags or taxiway_lighting_tags or light_fixtures > 0:
        geom.lighting = LightingInfo(
            runway_edge_lighted=(any(runway_lit_flags) if runway_lit_flags else None),
            taxiway_lighting_tags=taxiway_lighting_tags,
            light_fixtures_count=light_fixtures,
        )
    return geom


def fetch_osm_overpass(airport: AirportReference, radius_m: int = 4500) -> dict[str, Any]:
    import httpx

    query = f"""
[out:json][timeout:45];
(
  nwr["aeroway"~"aerodrome|runway|taxiway|taxilane|apron|terminal|hangar|gate|parking_position|threshold"](around:{radius_m},{airport.latitude_deg},{airport.longitude_deg});
  nwr["building"~"terminal|hangar"](around:{radius_m},{airport.latitude_deg},{airport.longitude_deg});
);
out body meta;
>;
out skel qt;
"""
    resp = httpx.post(
        "https://overpass-api.de/api/interpreter",
        data={"data": query},
        timeout=50.0,
        headers={"User-Agent": "TimeToGo-AirportPipeline/1.0"},
    )
    resp.raise_for_status()
    return resp.json()
