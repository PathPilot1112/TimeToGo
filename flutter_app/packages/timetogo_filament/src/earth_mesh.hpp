#pragma once

#include <cstdint>
#include <vector>

namespace timetogo::filament_core {

struct EarthVertex {
  float px, py, pz;
  float nx, ny, nz;
  float u, v;
};

struct EarthMeshData {
  std::vector<EarthVertex> vertices;
  std::vector<uint32_t> indices;
};

struct RgbaTextureData {
  uint32_t width = 0;
  uint32_t height = 0;
  std::vector<uint8_t> pixels;
};

/// Generates a WGS84 oblate ellipsoid mesh mapped to Filament unit world coordinates (R_eq = 1.0)
/// with smooth analytic normals and equirectangular UVs matching NASA/NaturalEarth textures.
EarthMeshData buildWgs84EarthMesh(uint32_t latBands = 72, uint32_t lonBands = 144);

/// Generates a compact procedural fallback equirectangular RGBA8 Earth texture
/// when an external texture image is not yet supplied from Flutter assets.
RgbaTextureData buildProceduralEarthTexture(uint32_t width = 512, uint32_t height = 256);

}  // namespace timetogo::filament_core
