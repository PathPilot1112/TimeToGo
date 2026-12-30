# Geospatial Airport Geometry Pipeline

Generates versioned Multi-LOD glTF 2.0 (`.glb`) airport packages and separate provenance metadata from **OurAirports** (`CC0`), **OpenStreetMap** (`ODbL-1.0`), and optional runtime-streamed **3D Tiles** references.

## Strict Geometry & Provenance Guarantees
- Transforms WGS84 (`EPSG:4326`) into a per-airport local ENU tangent frame (`+X` East, `+Y` Up, `-Z` North, meters) to prevent Web Mercator distortion and `float32` planetary jitter.
- Validates polygon area, winding orientation, finiteness, and self-intersection prior to ear-clipping triangulation.
- Never fabricates missing gates, parking positions, terminals, or lighting tags (`null`/omitted when absent upstream).
- Separates verified source infrastructure (`verified_infra_lod{0..2}.glb`) from procedural decorative centerline markings (`procedural_decor_lod{0..2}.glb`).

## Extensible Global Ingestion Design
1. **Tiered Queue Scheduler**: Partition ~45,000 OurAirports airfields by `type` (`large_airport` daily/weekly, `medium_airport` monthly, `small_airport` on-demand).
2. **Delta Detection**: Compare Overpass element `timestamp` / `version` hashes against the previous `metadata.json` before triggering new version builds (`<ICAO>/v<YYYYMMDD-HHMMSS>/`).
3. **Immutable Object Storage + CDN**: Upload GLB/JSON artifacts to S3-compatible buckets (`s3://<bucket>/<ICAO>/<version>/...`) and update `<ICAO>/latest.json` atomically after validation passes.
4. **3D Tiles Compliance**: Photorealistic 3D Tiles remain runtime-streamed URLs inside `metadata.tiles_3d_context` when licensed—never downloaded or rebaked into object storage.

## Running Pilot Tests
```bash
cd services/airport_pipeline
python3 -m unittest discover -s tests -v
```
