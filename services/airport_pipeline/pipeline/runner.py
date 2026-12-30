import json
from datetime import datetime, timezone
from pathlib import Path
from typing import Optional

from .mesh.glb_builder import build_procedural_decor_glb, build_verified_airport_glb
from .sources.osm_overpass import extract_from_overpass_json, fetch_osm_overpass
from .sources.ourairports import load_airport_reference
from .sources.tiles3d import build_tiles3d_context
from .storage.object_store import AirportObjectStore


def build_airport_package(
    icao: str,
    store: AirportObjectStore,
    version: Optional[str] = None,
    ourairports_csv_path: Optional[Path] = None,
    osm_json_path: Optional[Path] = None,
    tiles3d_provider: Optional[str] = None,
    tiles3d_url: Optional[str] = None,
) -> dict:
    code = icao.strip().upper()
    ver = version or datetime.now(timezone.utc).strftime("v%Y%m%d-%H%M%S")

    airport_ref = load_airport_reference(code, local_csv_path=ourairports_csv_path)
    if osm_json_path and osm_json_path.exists():
        osm_payload = json.loads(osm_json_path.read_text(encoding="utf-8"))
    else:
        osm_payload = fetch_osm_overpass(airport_ref)

    geom = extract_from_overpass_json(osm_payload, airport_ref)
    geom.tiles_3d_context = build_tiles3d_context(tiles3d_provider, tiles3d_url)

    artifacts: dict[str, dict] = {}
    for lod in (0, 1, 2):
        verified_bytes = build_verified_airport_glb(geom, lod=lod)
        v_key = f"{code}/{ver}/verified_infra_lod{lod}.glb"
        v_uri = store.put_bytes(v_key, verified_bytes)
        artifacts[f"verified_lod{lod}"] = {"key": v_key, "uri": v_uri, "bytes": len(verified_bytes)}

        decor_bytes = build_procedural_decor_glb(geom, lod=lod)
        d_key = f"{code}/{ver}/procedural_decor_lod{lod}.glb"
        d_uri = store.put_bytes(d_key, decor_bytes)
        artifacts[f"decor_lod{lod}"] = {"key": d_key, "uri": d_uri, "bytes": len(decor_bytes)}

    meta_key = f"{code}/{ver}/metadata.json"
    meta_dict = geom.to_metadata_dict()
    store.put_json(meta_key, meta_dict)

    manifest = {
        "icao": code,
        "version": ver,
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "coordinate_frame": {
            "source_crs": "EPSG:4326 (WGS84)",
            "mesh_frame": "Local ENU Y-up (+X East, +Y Up, -Z North, meters)",
            "origin": {
                "lat": airport_ref.latitude_deg,
                "lon": airport_ref.longitude_deg,
                "elevation_m": airport_ref.elevation_m,
            },
        },
        "artifacts": artifacts,
        "metadata_key": meta_key,
        "feature_counts": meta_dict["feature_counts"],
    }
    store.put_json(f"{code}/{ver}/manifest.json", manifest)
    store.put_json(f"{code}/latest.json", manifest)
    return manifest
