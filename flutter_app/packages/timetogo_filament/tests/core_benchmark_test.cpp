#include "../src/ffi_bridge.h"
#include "../src/filament_engine_core.hpp"

#include <cassert>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <vector>

using namespace timetogo::filament_core;

int main() {
  // 1. Verify WGS84 ellipsoid oblateness & ENU transform orthogonality
  const Vec3f eq = wgs84ToUnitWorld(0.0, 0.0, 0.0, 1.0);
  const Vec3f pole = wgs84ToUnitWorld(90.0, 0.0, 0.0, 1.0);
  assert(std::abs(eq.x - 1.0f) < 1e-5f);
  assert(std::abs(pole.y - 0.996647f) < 1e-4f);  // 1 - f = ~0.996647

  const Mat4f enu = buildWgs84EnuTransform(51.47, -0.4543, 10000.0, 90.0, 1.0f, 12.0);
  const float col0Len = std::sqrt(enu.m[0] * enu.m[0] + enu.m[1] * enu.m[1] + enu.m[2] * enu.m[2]);
  const float col1Len = std::sqrt(enu.m[4] * enu.m[4] + enu.m[5] * enu.m[5] + enu.m[6] * enu.m[6]);
  assert(std::abs(col0Len - 1.0f) < 1e-4f);
  assert(std::abs(col1Len - 1.0f) < 1e-4f);

  // 2. Verify textured Earth sphere mesh + procedural RGBA Earth map
  const EarthMeshData earth = buildWgs84EarthMesh(36, 72);
  assert(earth.vertices.size() == 37 * 73);
  assert(earth.indices.size() == 36 * 72 * 6);
  const RgbaTextureData tex = buildProceduralEarthTexture(256, 128);
  assert(tex.pixels.size() == 256u * 128u * 4u);

  // 3. Engine creation on background render thread + smooth camera flyTo + instancing benchmark
  void* engine = ttg_create_engine(nullptr, 1280, 720, 0);
  assert(engine != nullptr);

  ttg_fly_to(engine, 51.47, -0.4543, 1.25, 45.0, 28.0, 0.25);
  std::vector<AircraftInstanceRecord> batch(5000);
  for (size_t i = 0; i < batch.size(); ++i) {
    batch[i].latDeg = -60.0f + static_cast<float>((i * 17) % 120);
    batch[i].lonDeg = -180.0f + static_cast<float>((i * 37) % 360);
    batch[i].altMeters = 10500.0f;
    batch[i].headingDeg = static_cast<float>((i * 23) % 360);
    batch[i].scale = 1.0f;
    batch[i].r = 0.22f;
    batch[i].g = 0.74f;
    batch[i].b = 0.97f;
    batch[i].flags = 0x1u | (i == 0 ? 0x2u : 0x0u);
    batch[i].icaoHash = static_cast<uint32_t>(0x400000 + i);
  }

  const auto t0 = std::chrono::steady_clock::now();
  ttg_upload_aircraft_instances(engine, batch.data(), static_cast<uint32_t>(batch.size()));
  const auto t1 = std::chrono::steady_clock::now();
  const double uploadMs = std::chrono::duration<double, std::milli>(t1 - t0).count();

  // Wait up to 350ms for render loop to complete flyTo + instanced frame sync
  for (int k = 0; k < 20; ++k) {
    ttg_orbit_delta(engine, 0.1, 0.0);
    TtgPerfStats stats{};
    ttg_get_perf_stats(engine, &stats);
    if (stats.renderedInstances == 5000 && stats.totalFrames >= 2) break;
    std::this_thread::sleep_for(std::chrono::milliseconds(20));
  }

  TtgPerfStats stats{};
  ttg_get_perf_stats(engine, &stats);
  assert(stats.running == 1);
  assert(stats.renderedInstances == 5000);

  // 4. Verify airport GLB validation (reject bad magic, accept valid minimal GLB)
  const char* badPath = "/tmp/ttg_bad_test.glb";
  {
    std::ofstream ofs(badPath, std::ios::binary);
    ofs << "NOT_A_GLB_FILE";
  }
  assert(ttg_load_airport_glb(engine, "EGLL", badPath, "v1", 51.47, -0.4543, 25.0, 1) == 0);

  const char* goodPath = "/tmp/ttg_good_test.glb";
  {
    std::ofstream ofs(goodPath, std::ios::binary);
    const uint32_t header[3] = {0x46546C67u, 2u, 12u};
    ofs.write(reinterpret_cast<const char*>(header), sizeof(header));
  }
  assert(ttg_load_airport_glb(engine, "EGLL", goodPath, "v1", 51.47, -0.4543, 25.0, 1) == 1);
  assert(ttg_unload_airport_glb(engine, "EGLL") == 1);

  std::printf(
      "CORE_TEST_PASS upload_5000_ms=%.3f rendered=%u frames=%llu avg_frame_ms=%.3f filament_linked=%u\n",
      uploadMs,
      stats.renderedInstances,
      static_cast<unsigned long long>(stats.totalFrames),
      stats.avgFrameMs,
      stats.filamentLinked);

  ttg_destroy_engine(engine);
  std::remove(badPath);
  std::remove(goodPath);
  return 0;
}
