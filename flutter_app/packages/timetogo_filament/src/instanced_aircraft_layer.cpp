#include "instanced_aircraft_layer.hpp"

#include <algorithm>

namespace timetogo::filament_core {

void InstancedAircraftLayer::uploadFromBuffer(const AircraftInstanceRecord* records, uint32_t count) {
  if (!records) {
    std::lock_guard<std::mutex> lock(stagingMutex_);
    staged_.clear();
    dirty_.store(true, std::memory_order_release);
    return;
  }
  const uint32_t clamped = std::min(count, kMaxInstances);
  std::lock_guard<std::mutex> lock(stagingMutex_);
  staged_.assign(records, records + clamped);
  dirty_.store(true, std::memory_order_release);
}

bool InstancedAircraftLayer::syncForRenderFrame(double cameraDistanceUnits) {
  if (!dirty_.exchange(false, std::memory_order_acquire)) {
    return false;
  }

  {
    std::lock_guard<std::mutex> lock(stagingMutex_);
    renderCopy_.swap(staged_);
  }

  activeGpu_.clear();
  activeGpu_.reserve(renderCopy_.size());

  // Scale aircraft gently with camera zoom so markers stay crisp from orbit and close airfield views.
  const double zoomAltitude = std::max(0.008, cameraDistanceUnits - 1.0);
  const float baseSize = static_cast<float>(std::clamp(zoomAltitude * 0.0095, 0.00028, 0.014));

  for (const auto& rec : renderCopy_) {
    const bool visible = (rec.flags & 0x1u) != 0;
    if (!visible) continue;
    const bool selected = (rec.flags & 0x2u) != 0;
    const float finalScale = baseSize * std::clamp(rec.scale, 0.25f, 4.0f) * (selected ? 1.45f : 1.0f);

    GpuAircraftInstance gpu;
    gpu.modelMatrix = buildWgs84EnuTransform(
        rec.latDeg,
        rec.lonDeg,
        rec.altMeters,
        rec.headingDeg,
        finalScale,
        12.0);
    gpu.colorRgba[0] = selected ? 1.0f : rec.r;
    gpu.colorRgba[1] = selected ? 0.84f : rec.g;
    gpu.colorRgba[2] = selected ? 0.22f : rec.b;
    gpu.colorRgba[3] = 1.0f;
    gpu.icaoHash = rec.icaoHash;
    activeGpu_.push_back(gpu);
  }

  return true;
}

void buildAircraftMarkerGeometry(
    std::vector<Vec3f>& outPositions,
    std::vector<Vec3f>& outNormals,
    std::vector<uint16_t>& outIndices) {
  // Normalized swept-wing jet marker in local Y-up space (nose = -Z, tail = +Z, span = +/-X).
  outPositions = {
      {0.0f, 0.14f, -1.0f},   // 0: nose tip
      {0.18f, 0.08f, -0.25f}, // 1: forward fuselage R
      {-0.18f, 0.08f, -0.25f},// 2: forward fuselage L
      {1.0f, 0.02f, 0.35f},   // 3: right wingtip
      {-1.0f, 0.02f, 0.35f},  // 4: left wingtip
      {0.16f, 0.08f, 0.45f},  // 5: aft fuselage R
      {-0.16f, 0.08f, 0.45f}, // 6: aft fuselage L
      {0.44f, 0.04f, 0.92f},  // 7: right tailplane
      {-0.44f, 0.04f, 0.92f}, // 8: left tailplane
      {0.0f, 0.42f, 0.88f},   // 9: vertical stabilizer peak
      {0.0f, 0.0f, 0.82f},    // 10: tail cone base
  };

  outNormals.assign(outPositions.size(), {0.0f, 1.0f, 0.0f});
  outNormals[9] = {0.9f, 0.4f, 0.0f};

  outIndices = {
      0, 2, 1,
      1, 2, 5,
      2, 6, 5,
      1, 5, 3,
      2, 4, 6,
      5, 10, 7,
      6, 8, 10,
      5, 6, 10,
      5, 9, 10,
      6, 10, 9,
  };
}

}  // namespace timetogo::filament_core
