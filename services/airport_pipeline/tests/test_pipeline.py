import json
import struct
import tempfile
import unittest
from pathlib import Path

from pipeline.geo.wgs84 import LocalAirportFrame, validate_polygon_xz
from pipeline.models import AirportReference, SourceProvenance
from pipeline.runner import build_airport_package
from pipeline.sources.osm_overpass import extract_from_overpass_json
from pipeline.sources.ourairports import load_airport_reference
from pipeline.storage.object_store import AirportObjectStore

FIXTURES = Path(__file__).resolve().parent / "fixtures"


class AirportGeometryPipelineTests(unittest.TestCase):
    def test_wgs84_local_enu_and_validation(self) -> None:
        frame = LocalAirportFrame(51.4706, -0.461941, 25.3)
        x, y, z = frame.to_local_gltf(51.4706, -0.461941, 25.3)
        self.assertAlmostEqual(x, 0.0, places=3)
        self.assertAlmostEqual(y, 0.0, places=3)
        self.assertAlmostEqual(z, 0.0, places=3)

        # Point due East (~1 km) must produce positive +X and ~0 Z
        east_x, _, east_z = frame.to_local_gltf(51.4706, -0.4475, 25.3)
        self.assertGreater(east_x, 900.0)
        self.assertLess(abs(east_z), 5.0)

        # Reject self-intersecting polygon with non-zero net area
        ok, _, reason = validate_polygon_xz([(0, 0), (20, 0), (0, 20), (20, 18), (0, 8)])
        self.assertFalse(ok)
        self.assertIn("Self-intersecting", reason or "")

    def test_pilot_egll_pipeline_multilod_and_glb_separation(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            store = AirportObjectStore(Path(tmp))
            manifest = build_airport_package(
                icao="EGLL",
                store=store,
                version="v1-pilot",
                ourairports_csv_path=FIXTURES / "egll_ourairports.csv",
                osm_json_path=FIXTURES / "egll_pilot_osm.json",
            )

            self.assertEqual(manifest["icao"], "EGLL")
            self.assertEqual(manifest["version"], "v1-pilot")
            self.assertEqual(manifest["feature_counts"]["runways"], 1)
            self.assertEqual(manifest["feature_counts"]["taxiways"], 1)
            self.assertEqual(manifest["feature_counts"]["terminals"], 1)
            self.assertEqual(manifest["feature_counts"]["hangars"], 1)
            self.assertEqual(manifest["feature_counts"]["gates"], 1)
            self.assertEqual(manifest["feature_counts"]["parking_positions"], 1)

            # Verify valid binary glTF 2.0 headers and LOD size scaling
            for lod in (0, 1, 2):
                glb_bytes = store.get_bytes(f"EGLL/v1-pilot/verified_infra_lod{lod}.glb")
                self.assertIsNotNone(glb_bytes)
                magic, ver, total_len = struct.unpack("<III", glb_bytes[:12])
                self.assertEqual(magic, 0x46546C67)
                self.assertEqual(ver, 2)
                self.assertEqual(total_len, len(glb_bytes))

            lod0_sz = manifest["artifacts"]["verified_lod0"]["bytes"]
            lod2_sz = manifest["artifacts"]["verified_lod2"]["bytes"]
            self.assertGreater(lod0_sz, lod2_sz)

            # Check provenance & separated metadata JSON
            meta = json.loads(store.get_bytes("EGLL/v1-pilot/metadata.json").decode("utf-8"))
            self.assertEqual(meta["runways"][0]["provenance"]["source"], "openstreetmap")
            self.assertEqual(meta["runways"][0]["provenance"]["source_id"], "way/3001")
            self.assertEqual(meta["lighting"]["runway_edge_lighted"], True)
            self.assertEqual(meta["lighting"]["light_fixtures_count"], 1)

    def test_strict_non_fabrication_on_sparse_airport(self) -> None:
        ref = load_airport_reference("KXYZ", local_csv_path=FIXTURES / "egll_ourairports.csv")
        sparse_osm = {
            "elements": [
                {"type": "node", "id": 1, "lat": 40.0, "lon": -105.01},
                {"type": "node", "id": 2, "lat": 40.0, "lon": -104.99},
                {"type": "way", "id": 99, "nodes": [1, 2], "tags": {"aeroway": "runway", "ref": "09/27"}},
            ]
        }
        geom = extract_from_overpass_json(sparse_osm, ref)
        self.assertEqual(len(geom.parking_spots), 0)
        self.assertEqual(len(geom.terminals), 0)
        self.assertIsNone(geom.lighting)
        self.assertIsNone(geom.runways[0].lighted)


if __name__ == "__main__":
    unittest.main()
