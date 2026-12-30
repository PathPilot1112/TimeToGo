#pragma once

#include "wgs84_math.hpp"

#include <cstdint>
#include <mutex>
#include <string>
#include <unordered_map>
#include <vector>

namespace timetogo::filament_core {

struct AirportPackageDescriptor {
  std::string icao;
  std::string glbFilePath;
  std::string version;
  double latDeg = 0.0;
  double lonDeg = 0.0;
  double elevationMeters = 0.0;
  bool verifiedOnly = true;
  bool mounted = false;
  uint64_t glbByteSize = 0;
  Mat4f worldTransform{};
};

/// Manages mounted versioned GLB airport geometry packages on the native render thread.
class AirportPackageLoader {
 public:
  bool stageLoad(
      const std::string& icao,
      const std::string& glbFilePath,
      const std::string& version,
      double latDeg,
      double lonDeg,
      double elevationMeters,
      bool verifiedOnly,
      std::string& outError);

  bool stageUnload(const std::string& icao);
  void clearAll();

  std::vector<AirportPackageDescriptor> mountedPackages() const;

 private:
  mutable std::mutex mutex_;
  std::unordered_map<std::string, AirportPackageDescriptor> packages_;
};

}  // namespace timetogo::filament_core
