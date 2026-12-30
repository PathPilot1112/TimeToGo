import math
from typing import Sequence

WGS84_A = 6378137.0
WGS84_F = 1.0 / 298.257223563
WGS84_E2 = WGS84_F * (2.0 - WGS84_F)


def wgs84_to_ecef(lat_deg: float, lon_deg: float, alt_m: float = 0.0) -> tuple[float, float, float]:
    lat = math.radians(lat_deg)
    lon = math.radians(lon_deg)
    sin_lat = math.sin(lat)
    cos_lat = math.cos(lat)
    n = WGS84_A / math.sqrt(1.0 - WGS84_E2 * sin_lat * sin_lat)
    x = (n + alt_m) * cos_lat * math.cos(lon)
    y = (n + alt_m) * cos_lat * math.sin(lon)
    z = (n * (1.0 - WGS84_E2) + alt_m) * sin_lat
    return (x, y, z)


class LocalAirportFrame:
    """Robust WGS84 -> Local ENU (East-North-Up) frame mapped to glTF/Filament Y-up coordinates:
    X = East (meters), Y = Up (meters above airport elevation), Z = -North (South meters).
    """

    def __init__(self, origin_lat_deg: float, origin_lon_deg: float, origin_elev_m: float = 0.0) -> None:
        self.origin_lat = origin_lat_deg
        self.origin_lon = origin_lon_deg
        self.origin_elev = origin_elev_m
        self._ox, self._oy, self._oz = wgs84_to_ecef(origin_lat_deg, origin_lon_deg, origin_elev_m)
        lat = math.radians(origin_lat_deg)
        lon = math.radians(origin_lon_deg)
        self._sin_lat = math.sin(lat)
        self._cos_lat = math.cos(lat)
        self._sin_lon = math.sin(lon)
        self._cos_lon = math.cos(lon)

    def to_local_gltf(self, lat_deg: float, lon_deg: float, alt_m: float | None = None) -> tuple[float, float, float]:
        target_alt = self.origin_elev if alt_m is None else alt_m
        px, py, pz = wgs84_to_ecef(lat_deg, lon_deg, target_alt)
        dx = px - self._ox
        dy = py - self._oy
        dz = pz - self._oz

        east = -self._sin_lon * dx + self._cos_lon * dy
        north = (
            -self._sin_lat * self._cos_lon * dx
            - self._sin_lat * self._sin_lon * dy
            + self._cos_lat * dz
        )
        up = (
            self._cos_lat * self._cos_lon * dx
            + self._cos_lat * self._sin_lon * dy
            + self._sin_lat * dz
        )
        # Right-handed Y-up: +X = East, +Y = Up, -Z = North (so Z = -North)
        return (east, up, -north)


def _segments_intersect(a1: tuple[float, float], a2: tuple[float, float], b1: tuple[float, float], b2: tuple[float, float]) -> bool:
    def ccw(p1: tuple[float, float], p2: tuple[float, float], p3: tuple[float, float]) -> float:
        return (p3[1] - p1[1]) * (p2[0] - p1[0]) - (p2[1] - p1[1]) * (p3[0] - p1[0])

    d1 = ccw(a1, a2, b1)
    d2 = ccw(a1, a2, b2)
    d3 = ccw(b1, b2, a1)
    d4 = ccw(b1, b2, a2)
    return (d1 * d2 < 0.0) and (d3 * d4 < 0.0)


def validate_polygon_xz(ring_xz: Sequence[tuple[float, float]], min_area_m2: float = 4.0) -> tuple[bool, list[tuple[float, float]], str | None]:
    """Validates and normalizes a closed or unclosed 2D (x, z) footprint polygon before meshing."""
    pts: list[tuple[float, float]] = []
    for x, z in ring_xz:
        if not (math.isfinite(x) and math.isfinite(z)):
            return False, [], "Non-finite coordinate in polygon"
        if not pts or math.hypot(x - pts[-1][0], z - pts[-1][1]) > 0.05:
            pts.append((x, z))
    if len(pts) > 1 and math.hypot(pts[0][0] - pts[-1][0], pts[0][1] - pts[-1][1]) <= 0.05:
        pts.pop()
    if len(pts) < 3:
        return False, [], "Polygon has fewer than 3 distinct vertices"

    area2 = 0.0
    n = len(pts)
    for i in range(n):
        x1, z1 = pts[i]
        x2, z2 = pts[(i + 1) % n]
        area2 += x1 * z2 - x2 * z1
    area = abs(area2) * 0.5
    if area < min_area_m2:
        return False, [], f"Polygon area {area:.2f}m^2 below threshold {min_area_m2}m^2"

    # Reject self-intersecting rings
    for i in range(n):
        a1, a2 = pts[i], pts[(i + 1) % n]
        for j in range(i + 2, n):
            if i == 0 and j == n - 1:
                continue
            b1, b2 = pts[j], pts[(j + 1) % n]
            if _segments_intersect(a1, a2, b1, b2):
                return False, [], "Self-intersecting polygon detected"

    # Ensure counter-clockwise orientation in XZ for upward normals (+Y)
    # Note: in XZ (right-handed Y-up), cross((x1,0,z1), (x2,0,z2)).y = z1*x2 - x1*z2.
    # So signed area2 = sum(x1*z2 - x2*z1) < 0 produces +Y upward normal.
    if area2 > 0:
        pts.reverse()
    return True, pts, None


def simplify_polyline_xz(pts: Sequence[tuple[float, float]], tolerance_m: float) -> list[tuple[float, float]]:
    if tolerance_m <= 0 or len(pts) <= 2:
        return list(pts)
    keep = [pts[0]]
    for p in pts[1:-1]:
        if math.hypot(p[0] - keep[-1][0], p[1] - keep[-1][1]) >= tolerance_m:
            keep.append(p)
    keep.append(pts[-1])
    return keep if len(keep) >= 2 else list(pts[:2])


def triangulate_polygon_xz(pts: Sequence[tuple[float, float]]) -> list[tuple[int, int, int]]:
    """Ear-clipping triangulator for simple polygons in XZ plane."""
    n = len(pts)
    if n < 3:
        return []
    if n == 3:
        return [(0, 1, 2)]

    indices = list(range(n))
    tris: list[tuple[int, int, int]] = []

    def cross_y(a: tuple[float, float], b: tuple[float, float], c: tuple[float, float]) -> float:
        # (b - a) x (c - a) Y component in (x, z) -> (z1*x2 - x1*z2)
        ux, uz = b[0] - a[0], b[1] - a[1]
        vx, vz = c[0] - a[0], c[1] - a[1]
        return uz * vx - ux * vz

    def point_in_tri(p: tuple[float, float], a: tuple[float, float], b: tuple[float, float], c: tuple[float, float]) -> bool:
        c1 = cross_y(a, b, p) >= -1e-6
        c2 = cross_y(b, c, p) >= -1e-6
        c3 = cross_y(c, a, p) >= -1e-6
        return c1 and c2 and c3

    guard = 0
    while len(indices) > 3 and guard < n * n * 2:
        guard += 1
        ear_found = False
        m = len(indices)
        for k in range(m):
            i0 = indices[(k - 1) % m]
            i1 = indices[k]
            i2 = indices[(k + 1) % m]
            a, b, c = pts[i0], pts[i1], pts[i2]
            if cross_y(a, b, c) <= 1e-6:
                continue
            if any(point_in_tri(pts[idx], a, b, c) for idx in indices if idx not in (i0, i1, i2)):
                continue
            tris.append((i0, i1, i2))
            del indices[k]
            ear_found = True
            break
        if not ear_found:
            break

    if len(indices) == 3:
        tris.append((indices[0], indices[1], indices[2]))
    return tris
