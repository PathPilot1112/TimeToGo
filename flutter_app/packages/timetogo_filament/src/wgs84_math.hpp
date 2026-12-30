#pragma once

#include <cmath>
#include <cstdint>
#include <array>

namespace timetogo::filament_core {

constexpr double kPi = 3.14159265358979323846;
constexpr double kDegToRad = kPi / 180.0;
constexpr double kRadToDeg = 180.0 / kPi;

// Official WGS84 Ellipsoid parameters
constexpr double kWgs84SemiMajorM = 6378137.0;
constexpr double kWgs84Flattening = 1.0 / 298.257223563;
constexpr double kWgs84EccentricitySq = kWgs84Flattening * (2.0 - kWgs84Flattening);

struct Vec3d {
  double x = 0.0;
  double y = 0.0;
  double z = 0.0;
};

struct Vec3f {
  float x = 0.0f;
  float y = 0.0f;
  float z = 0.0f;
};

// Column-major 4x4 float matrix compatible with Filament mat4f / glTF.
struct Mat4f {
  std::array<float, 16> m{
      1, 0, 0, 0,
      0, 1, 0, 0,
      0, 0, 1, 0,
      0, 0, 0, 1,
  };
};

inline Vec3d normalize(const Vec3d& v) {
  const double len = std::sqrt(v.x * v.x + v.y * v.y + v.z * v.z);
  if (len <= 1e-12) return {0.0, 1.0, 0.0};
  return {v.x / len, v.y / len, v.z / len};
}

inline Vec3d cross(const Vec3d& a, const Vec3d& b) {
  return {
      a.y * b.z - a.z * b.y,
      a.z * b.x - a.x * b.z,
      a.x * b.y - a.y * b.x,
  };
}

inline double dot(const Vec3d& a, const Vec3d& b) {
  return a.x * b.x + a.y * b.y + a.z * b.z;
}

/// Converts WGS84 geodetic coordinates (latDeg, lonDeg, altMeters) to ECEF meters,
/// mapped into Filament's right-handed Y-up convention:
///   +Y = North Pole, +X = 0 deg Prime Meridian, +Z = 90 deg W (Wait: right-handed: X east at 0E, Z out at 90E => cross(X, Y)=+Z if Z=-sin(lon))
/// Specifically:
///   X = (N + h) * cos(lat) * cos(lon)
///   Y = (N*(1 - e^2) + h) * sin(lat)
///   Z = -(N + h) * cos(lat) * sin(lon)   (ensures East at lon=0 is -Z, wait: +lon East turns right-handed around +Y!)
inline Vec3d wgs84ToEcefMeters(double latDeg, double lonDeg, double altMeters) {
  const double lat = latDeg * kDegToRad;
  const double lon = lonDeg * kDegToRad;
  const double sinLat = std::sin(lat);
  const double cosLat = std::cos(lat);
  const double sinLon = std::sin(lon);
  const double cosLon = std::cos(lon);

  const double n = kWgs84SemiMajorM / std::sqrt(1.0 - kWgs84EccentricitySq * sinLat * sinLat);
  return {
      (n + altMeters) * cosLat * cosLon,
      (n * (1.0 - kWgs84EccentricitySq) + altMeters) * sinLat,
      -(n + altMeters) * cosLat * sinLon,
  };
}

/// Normalizes WGS84 coordinates into unit-sphere Filament world coordinates (R_eq = 1.0)
/// to avoid float32 precision jitter at planetary distances while preserving WGS84 oblateness.
inline Vec3f wgs84ToUnitWorld(double latDeg, double lonDeg, double altMeters, double altExaggeration = 12.0) {
  const double scaledAlt = altMeters * altExaggeration;
  const Vec3d ecef = wgs84ToEcefMeters(latDeg, lonDeg, scaledAlt);
  constexpr double invA = 1.0 / kWgs84SemiMajorM;
  return {
      static_cast<float>(ecef.x * invA),
      static_cast<float>(ecef.y * invA),
      static_cast<float>(ecef.z * invA),
  };
}

/// Builds a column-major 4x4 transform placing a Y-up local aircraft or airport ENU asset
/// on the WGS84 surface at (latDeg, lonDeg, altMeters), rotated by true heading (0=North, 90=East),
/// and scaled uniformly.
inline Mat4f buildWgs84EnuTransform(
    double latDeg,
    double lonDeg,
    double altMeters,
    double headingDeg,
    float uniformScale,
    double altExaggeration = 12.0) {
  const Vec3f pos = wgs84ToUnitWorld(latDeg, lonDeg, altMeters, altExaggeration);
  const double lat = latDeg * kDegToRad;
  const double lon = lonDeg * kDegToRad;

  // Geodetic surface normal (+Up)
  const Vec3d up = normalize({
      std::cos(lat) * std::cos(lon),
      std::sin(lat),
      -std::cos(lat) * std::sin(lon),
  });
  // Geographic East vector: d/d(lon) of surface point normalized
  const Vec3d east = normalize({
      -std::sin(lon),
      0.0,
      -std::cos(lon),
  });
  // Geographic North vector = cross(up, east) in right-handed frame
  const Vec3d north = normalize(cross(up, east));

  // Aircraft forward axis = -Z (standard glTF/Filament forward), right = +X, up = +Y.
  const double h = headingDeg * kDegToRad;
  const double cosH = std::cos(h);
  const double sinH = std::sin(h);

  const Vec3d forward = normalize({
      north.x * cosH + east.x * sinH,
      north.y * cosH + east.y * sinH,
      north.z * cosH + east.z * sinH,
  });
  const Vec3d right = normalize(cross(forward, up));
  const Vec3d negForward = {-forward.x, -forward.y, -forward.z};

  Mat4f out{};
  out.m[0] = static_cast<float>(right.x * uniformScale);
  out.m[1] = static_cast<float>(right.y * uniformScale);
  out.m[2] = static_cast<float>(right.z * uniformScale);
  out.m[3] = 0.0f;

  out.m[4] = static_cast<float>(up.x * uniformScale);
  out.m[5] = static_cast<float>(up.y * uniformScale);
  out.m[6] = static_cast<float>(up.z * uniformScale);
  out.m[7] = 0.0f;

  out.m[8] = static_cast<float>(negForward.x * uniformScale);
  out.m[9] = static_cast<float>(negForward.y * uniformScale);
  out.m[10] = static_cast<float>(negForward.z * uniformScale);
  out.m[11] = 0.0f;

  out.m[12] = pos.x;
  out.m[13] = pos.y;
  out.m[14] = pos.z;
  out.m[15] = 1.0f;
  return out;
}

}  // namespace timetogo::filament_core
