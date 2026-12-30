#pragma once

#include "wgs84_math.hpp"

#include <atomic>
#include <cstdint>
#include <mutex>
#include <vector>

namespace timetogo::filament_core {

/// Flat C-compatible POD passed zero-copy from Dart FFI into native memory.
/// Size = 32 bytes (aligned).
struct AircraftInstanceRecord {
  float latDeg;
  float lonDeg;
  float altMeters;
  float headingDeg;
  float scale;
  float r;
  float g;
  float b;
  uint32_t flags;  // bit 0: visible, bit 1: selected, bits 8..11: category
  uint32_t icaoHash;
};

static_assert(sizeof(AircraftInstanceRecord) == 40, "AircraftInstanceRecord ABI layout must stay 40 bytes");

/// Pre-computed GPU instance payload ready for Filament TransformManager / VertexBuffer instancing.
struct GpuAircraftInstance {
  Mat4f modelMatrix;
  float colorRgba[4];
  uint32_t icaoHash = 0;
};

class InstancedAircraftLayer {
 public:
  static constexpr uint32_t kMaxInstances = 32768;

  /// Called from Dart FFI or Platform Thread; double-buffered swap avoids blocking render thread.
  void uploadFromBuffer(const AircraftInstanceRecord* records, uint32_t count);

  /// Called exclusively on the native render thread; swaps staged buffer if dirty and builds GPU transforms.
  bool syncForRenderFrame(double cameraDistanceUnits);

  const std::vector<GpuAircraftInstance>& gpuInstances() const { return activeGpu_; }
  uint32_t visibleCount() const { return static_cast<uint32_t>(activeGpu_.size()); }

 private:
  std::mutex stagingMutex_;
  std::vector<AircraftInstanceRecord> staged_;
  std::atomic<bool> dirty_{false};

  std::vector<AircraftInstanceRecord> renderCopy_;
  std::vector<GpuAircraftInstance> activeGpu_;
};

/// Generates a crisp low-poly swept-wing aircraft silhouette mesh (triangle list, local Y-up, nose -Z)
/// used for GPU instancing in Filament.
void buildAircraftMarkerGeometry(
    std::vector<Vec3f>& outPositions,
    std::vector<Vec3f>& outNormals,
    std::vector<uint16_t>& outIndices);

}  // namespace timetogo::filament_core
