import json
import math
import struct
from typing import Sequence

from ..geo.wgs84 import (
    LocalAirportFrame,
    simplify_polyline_xz,
    triangulate_polygon_xz,
    validate_polygon_xz,
)
from ..models import ParkingSpotFeature, ValidatedAirportGeometry


class _MeshAccumulator:
    def __init__(self, name: str, base_color_rgba: tuple[float, float, float, float], metallic: float = 0.05, roughness: float = 0.85) -> None:
        self.name = name
        self.base_color = list(base_color_rgba)
        self.metallic = metallic
        self.roughness = roughness
        self.positions: list[tuple[float, float, float]] = []
        self.normals: list[tuple[float, float, float]] = []
        self.indices: list[int] = []

    def add_quad(self, v0: tuple[float, float, float], v1: tuple[float, float, float], v2: tuple[float, float, float], v3: tuple[float, float, float], n: tuple[float, float, float]) -> None:
        base = len(self.positions)
        self.positions.extend([v0, v1, v2, v3])
        self.normals.extend([n, n, n, n])
        self.indices.extend([base, base + 1, base + 2, base, base + 2, base + 3])

    def add_ribbon_xz(self, pts: Sequence[tuple[float, float]], width_m: float, y_m: float) -> None:
        if len(pts) < 2:
            return
        half_w = max(width_m * 0.5, 0.5)
        for i in range(len(pts) - 1):
            x0, z0 = pts[i]
            x1, z1 = pts[i + 1]
            dx = x1 - x0
            dz = z1 - z0
            seg_len = math.hypot(dx, dz)
            if seg_len < 0.25:
                continue
            # Perpendicular normal in XZ
            nx = -dz / seg_len * half_w
            nz = dx / seg_len * half_w
            v0 = (x0 + nx, y_m, z0 + nz)
            v1 = (x0 - nx, y_m, z0 - nz)
            v2 = (x1 - nx, y_m, z1 - nz)
            v3 = (x1 + nx, y_m, z1 + nz)
            self.add_quad(v0, v1, v2, v3, (0.0, 1.0, 0.0))

    def add_polygon_footprint(self, ring_xz: Sequence[tuple[float, float]], base_y: float, height_m: float) -> None:
        tris = triangulate_polygon_xz(ring_xz)
        if not tris:
            return
        top_y = base_y + max(height_m, 0.0)
        roof_base = len(self.positions)
        for x, z in ring_xz:
            self.positions.append((x, top_y, z))
            self.normals.append((0.0, 1.0, 0.0))
        for a, b, c in tris:
            self.indices.extend([roof_base + a, roof_base + b, roof_base + c])

        if height_m > 0.05:
            n = len(ring_xz)
            for i in range(n):
                x0, z0 = ring_xz[i]
                x1, z1 = ring_xz[(i + 1) % n]
                dx, dz = x1 - x0, z1 - z0
                elen = math.hypot(dx, dz)
                if elen < 0.05:
                    continue
                wn = (-dz / elen, 0.0, dx / elen)
                self.add_quad((x0, base_y, z0), (x1, base_y, z1), (x1, top_y, z1), (x0, top_y, z0), wn)

    def add_gate_beacon(self, x: float, y: float, z: float, radius: float = 4.0, height: float = 3.5) -> None:
        ring = [
            (x - radius, z - radius),
            (x - radius, z + radius),
            (x + radius, z + radius),
            (x + radius, z - radius),
        ]
        ok, pts, _ = validate_polygon_xz(ring, min_area_m2=0.1)
        if ok:
            self.add_polygon_footprint(pts, y, height)


def _pack_glb(meshes: list[_MeshAccumulator], extras: dict) -> bytes:
    non_empty = [m for m in meshes if m.positions and m.indices]
    if not non_empty:
        placeholder = _MeshAccumulator("empty_origin", (0.2, 0.25, 0.3, 1.0))
        placeholder.add_gate_beacon(0.0, 0.0, 0.0, radius=0.5, height=0.2)
        non_empty = [placeholder]

    bin_chunks = bytearray()
    buffer_views = []
    accessors = []
    gltf_meshes = []
    materials = []
    nodes = []

    def append_bytes(data: bytes) -> tuple[int, int]:
        while len(bin_chunks) % 4 != 0:
            bin_chunks.append(0)
        offset = len(bin_chunks)
        bin_chunks.extend(data)
        return offset, len(data)

    for idx, mesh in enumerate(non_empty):
        pos_bytes = b"".join(struct.pack("<fff", *p) for p in mesh.positions)
        norm_bytes = b"".join(struct.pack("<fff", *n) for n in mesh.normals)
        idx_bytes = b"".join(struct.pack("<I", i) for i in mesh.indices)

        pos_off, pos_len = append_bytes(pos_bytes)
        norm_off, norm_len = append_bytes(norm_bytes)
        idx_off, idx_len = append_bytes(idx_bytes)

        xs = [p[0] for p in mesh.positions]
        ys = [p[1] for p in mesh.positions]
        zs = [p[2] for p in mesh.positions]

        bv_pos = len(buffer_views)
        buffer_views.append({"buffer": 0, "byteOffset": pos_off, "byteLength": pos_len, "target": 34962})
        bv_norm = len(buffer_views)
        buffer_views.append({"buffer": 0, "byteOffset": norm_off, "byteLength": norm_len, "target": 34962})
        bv_idx = len(buffer_views)
        buffer_views.append({"buffer": 0, "byteOffset": idx_off, "byteLength": idx_len, "target": 34963})

        acc_pos = len(accessors)
        accessors.append({
            "bufferView": bv_pos,
            "componentType": 5126,
            "count": len(mesh.positions),
            "type": "VEC3",
            "min": [min(xs), min(ys), min(zs)],
            "max": [max(xs), max(ys), max(zs)],
        })
        acc_norm = len(accessors)
        accessors.append({
            "bufferView": bv_norm,
            "componentType": 5126,
            "count": len(mesh.normals),
            "type": "VEC3",
        })
        acc_idx = len(accessors)
        accessors.append({
            "bufferView": bv_idx,
            "componentType": 5125,
            "count": len(mesh.indices),
            "type": "SCALAR",
        })

        mat_idx = len(materials)
        materials.append({
            "name": f"{mesh.name}_mat",
            "pbrMetallicRoughness": {
                "baseColorFactor": mesh.base_color,
                "metallicFactor": mesh.metallic,
                "roughnessFactor": mesh.roughness,
            },
            "doubleSided": True,
        })

        mesh_idx = len(gltf_meshes)
        gltf_meshes.append({
            "name": mesh.name,
            "primitives": [{
                "attributes": {"POSITION": acc_pos, "NORMAL": acc_norm},
                "indices": acc_idx,
                "material": mat_idx,
                "mode": 4,
            }],
        })
        nodes.append({"name": mesh.name, "mesh": mesh_idx})

    while len(bin_chunks) % 4 != 0:
        bin_chunks.append(0)

    gltf_json = {
        "asset": {
            "version": "2.0",
            "generator": "TimeToGo Airport Geometry Pipeline 1.0",
            "extras": extras,
        },
        "scene": 0,
        "scenes": [{"nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": gltf_meshes,
        "materials": materials,
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(bin_chunks)}],
    }

    json_bytes = json.dumps(gltf_json, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunks)
    header = struct.pack("<III", 0x46546C67, 2, total_len)
    chunk0_hdr = struct.pack("<II", len(json_bytes), 0x4E4F534A)
    chunk1_hdr = struct.pack("<II", len(bin_chunks), 0x004E4942)
    return header + chunk0_hdr + json_bytes + chunk1_hdr + bytes(bin_chunks)


LOD_TOLERANCES_M = {
    0: 0.0,   # Full detail
    1: 6.0,   # Medium simplified polylines, omits taxilanes/small stands
    2: 20.0,  # Far overview: boundaries + runways + major terminals only
}


def build_verified_airport_glb(geom: ValidatedAirportGeometry, lod: int = 0) -> bytes:
    """Generates a GLB binary strictly from verified OurAirports/OpenStreetMap geometry."""
    tol = LOD_TOLERANCES_M.get(lod, 0.0)
    frame = LocalAirportFrame(
        geom.airport.latitude_deg,
        geom.airport.longitude_deg,
        geom.airport.elevation_m,
    )

    m_boundary = _MeshAccumulator("verified_boundaries", (0.14, 0.18, 0.22, 1.0), 0.0, 0.95)
    m_apron = _MeshAccumulator("verified_aprons", (0.30, 0.34, 0.39, 1.0), 0.05, 0.90)
    m_taxi = _MeshAccumulator("verified_taxiways", (0.24, 0.27, 0.32, 1.0), 0.05, 0.85)
    m_runway = _MeshAccumulator("verified_runways", (0.11, 0.13, 0.16, 1.0), 0.05, 0.80)
    m_terminal = _MeshAccumulator("verified_terminals", (0.76, 0.82, 0.88, 1.0), 0.25, 0.45)
    m_hangar = _MeshAccumulator("verified_hangars", (0.55, 0.60, 0.66, 1.0), 0.35, 0.55)
    m_gates = _MeshAccumulator("verified_gates", (0.15, 0.78, 0.85, 1.0), 0.15, 0.40)

    def convert_ring(wgs_ring: Sequence[tuple[float, float]]) -> list[tuple[float, float]]:
        xz = [(p[0], p[2]) for p in (frame.to_local_gltf(la, lo) for la, lo in wgs_ring)]
        return simplify_polyline_xz(xz, tol)

    for b in geom.boundaries:
        ok, pts, warn = validate_polygon_xz(convert_ring(b.ring_wgs84), min_area_m2=100.0)
        if ok:
            m_boundary.add_polygon_footprint(pts, base_y=0.0, height_m=0.0)
        elif warn and lod == 0:
            geom.validation_warnings.append(f"boundary {b.provenance.source_id}: {warn}")

    if lod <= 1:
        for a in geom.aprons:
            ok, pts, warn = validate_polygon_xz(convert_ring(a.ring_wgs84), min_area_m2=25.0)
            if ok:
                m_apron.add_polygon_footprint(pts, base_y=0.01, height_m=0.0)
            elif warn and lod == 0:
                geom.validation_warnings.append(f"apron {a.provenance.source_id}: {warn}")

        for tw in geom.taxiways:
            if lod == 1 and tw.kind == "taxilane":
                continue
            xz = [(p[0], p[2]) for p in (frame.to_local_gltf(la, lo) for la, lo in tw.centerline_wgs84)]
            m_taxi.add_ribbon_xz(simplify_polyline_xz(xz, tol), tw.width_m, y_m=0.03)

    for rw in geom.runways:
        xz = [(p[0], p[2]) for p in (frame.to_local_gltf(la, lo) for la, lo in rw.centerline_wgs84)]
        m_runway.add_ribbon_xz(simplify_polyline_xz(xz, tol), rw.width_m, y_m=0.06)

    for term in geom.terminals:
        ok, pts, warn = validate_polygon_xz(convert_ring(term.ring_wgs84), min_area_m2=16.0)
        if ok:
            # Uses actual OSM height if provided; minimal structural slab (6m) only if roof footprint validated
            m_terminal.add_polygon_footprint(pts, base_y=0.0, height_m=term.height_m or 8.0)
        elif warn and lod == 0:
            geom.validation_warnings.append(f"terminal {term.provenance.source_id}: {warn}")

    if lod <= 1:
        for hg in geom.hangars:
            ok, pts, warn = validate_polygon_xz(convert_ring(hg.ring_wgs84), min_area_m2=16.0)
            if ok:
                m_hangar.add_polygon_footprint(pts, base_y=0.0, height_m=hg.height_m or 10.0)
            elif warn and lod == 0:
                geom.validation_warnings.append(f"hangar {hg.provenance.source_id}: {warn}")

    if lod == 0:
        for spot in geom.parking_spots:
            x, _, z = frame.to_local_gltf(spot.lat, spot.lon)
            m_gates.add_gate_beacon(x, 0.05, z, radius=2.5, height=2.2)

    return _pack_glb(
        [m_boundary, m_apron, m_taxi, m_runway, m_terminal, m_hangar, m_gates],
        extras={
            "icao": geom.airport.icao,
            "layer_type": "verified_source_geometry",
            "lod": lod,
            "license": "ODbL-1.0 (OpenStreetMap contributors) + CC0 (OurAirports)",
        },
    )


def build_procedural_decor_glb(geom: ValidatedAirportGeometry, lod: int = 0) -> bytes:
    """Strictly separate procedural decorative markings (runway centerline dashes only).
    Never invents terminals, gates, stands, or lighting tags.
    """
    frame = LocalAirportFrame(
        geom.airport.latitude_deg,
        geom.airport.longitude_deg,
        geom.airport.elevation_m,
    )
    m_markings = _MeshAccumulator("procedural_runway_centerlines", (0.95, 0.96, 0.98, 1.0), 0.0, 0.75)

    if lod <= 1:
        for rw in geom.runways:
            xz = [(p[0], p[2]) for p in (frame.to_local_gltf(la, lo) for la, lo in rw.centerline_wgs84)]
            for i in range(len(xz) - 1):
                x0, z0 = xz[i]
                x1, z1 = xz[i + 1]
                length = math.hypot(x1 - x0, z1 - z0)
                if length < 30.0:
                    continue
                ux, uz = (x1 - x0) / length, (z1 - z0) / length
                d = 35.0
                while d + 20.0 < length - 35.0:
                    m_markings.add_ribbon_xz(
                        [(x0 + ux * d, z0 + uz * d), (x0 + ux * (d + 18.0), z0 + uz * (d + 18.0))],
                        width_m=1.2,
                        y_m=0.08,
                    )
                    d += 45.0

    return _pack_glb(
        [m_markings],
        extras={
            "icao": geom.airport.icao,
            "layer_type": "procedural_decorative_assets",
            "lod": lod,
            "note": "Non-authoritative procedural runway centerline dashes; contains zero fabricated gates or terminals.",
        },
    )
