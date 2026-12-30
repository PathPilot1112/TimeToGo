#include "earth_mesh.hpp"
#include "wgs84_math.hpp"

#include <algorithm>
#include <cmath>

namespace timetogo::filament_core {

EarthMeshData buildWgs84EarthMesh(uint32_t latBands, uint32_t lonBands) {
  EarthMeshData mesh;
  const uint32_t cols = lonBands + 1;
  mesh.vertices.reserve(static_cast<size_t>(latBands + 1) * cols);
  mesh.indices.reserve(static_cast<size_t>(latBands) * lonBands * 6);

  for (uint32_t latIdx = 0; latIdx <= latBands; ++latIdx) {
    const double v = static_cast<double>(latIdx) / static_cast<double>(latBands);
    const double latDeg = 90.0 - v * 180.0;
    const double latRad = latDeg * kDegToRad;

    for (uint32_t lonIdx = 0; lonIdx <= lonBands; ++lonIdx) {
      const double u = static_cast<double>(lonIdx) / static_cast<double>(lonBands);
      const double lonDeg = -180.0 + u * 360.0;
      const double lonRad = lonDeg * kDegToRad;

      const Vec3f pos = wgs84ToUnitWorld(latDeg, lonDeg, 0.0, 1.0);
      const Vec3d normal = normalize({
          std::cos(latRad) * std::cos(lonRad),
          std::sin(latRad),
          -std::cos(latRad) * std::sin(lonRad),
      });

      mesh.vertices.push_back(EarthVertex{
          pos.x,
          pos.y,
          pos.z,
          static_cast<float>(normal.x),
          static_cast<float>(normal.y),
          static_cast<float>(normal.z),
          static_cast<float>(u),
          static_cast<float>(v),
      });
    }
  }

  for (uint32_t latIdx = 0; latIdx < latBands; ++latIdx) {
    for (uint32_t lonIdx = 0; lonIdx < lonBands; ++lonIdx) {
      const uint32_t first = latIdx * cols + lonIdx;
      const uint32_t second = first + cols;
      mesh.indices.push_back(first);
      mesh.indices.push_back(second);
      mesh.indices.push_back(first + 1);

      mesh.indices.push_back(second);
      mesh.indices.push_back(second + 1);
      mesh.indices.push_back(first + 1);
    }
  }

  return mesh;
}

RgbaTextureData buildProceduralEarthTexture(uint32_t width, uint32_t height) {
  RgbaTextureData tex;
  tex.width = width;
  tex.height = height;
  tex.pixels.resize(static_cast<size_t>(width) * height * 4);

  auto smoothStep = [](double edge0, double edge1, double x) {
    const double t = std::clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  };

  for (uint32_t y = 0; y < height; ++y) {
    const double latDeg = 90.0 - (static_cast<double>(y) + 0.5) / height * 180.0;
    const double absLat = std::abs(latDeg);
    for (uint32_t x = 0; x < width; ++x) {
      const double lonDeg = -180.0 + (static_cast<double>(x) + 0.5) / width * 360.0;

      // Multi-frequency pseudo-continental relief + night ocean shading
      const double n1 = std::sin(lonDeg * 0.055) * std::cos(latDeg * 0.065);
      const double n2 = 0.5 * std::sin((lonDeg + 35.0) * 0.13) * std::sin((latDeg - 15.0) * 0.11);
      const double n3 = 0.25 * std::cos((lonDeg - 70.0) * 0.27) * std::cos((latDeg + 20.0) * 0.24);
      const double elev = n1 + n2 + n3;

      const double landMask = smoothStep(0.14, 0.28, elev);
      const double polarIce = smoothStep(66.0, 82.0, absLat);
      const double gridLat = std::abs(std::fmod(std::abs(latDeg), 30.0)) < 0.7 ? 1.0 : 0.0;
      const double gridLon = std::abs(std::fmod(std::abs(lonDeg), 30.0)) < 0.7 ? 1.0 : 0.0;
      const double grid = std::max(gridLat, gridLon) * 0.12;

      double r = 7.0 + 18.0 * landMask + 185.0 * polarIce;
      double g = 19.0 + 38.0 * landMask + 195.0 * polarIce;
      double b = 48.0 + 20.0 * landMask + 185.0 * polarIce;

      r = std::min(255.0, r + grid * 65.0);
      g = std::min(255.0, g + grid * 120.0);
      b = std::min(255.0, b + grid * 180.0);

      const size_t idx = (static_cast<size_t>(y) * width + x) * 4;
      tex.pixels[idx + 0] = static_cast<uint8_t>(std::clamp(r, 0.0, 255.0));
      tex.pixels[idx + 1] = static_cast<uint8_t>(std::clamp(g, 0.0, 255.0));
      tex.pixels[idx + 2] = static_cast<uint8_t>(std::clamp(b, 0.0, 255.0));
      tex.pixels[idx + 3] = 255;
    }
  }
  return tex;
}

}  // namespace timetogo::filament_core
