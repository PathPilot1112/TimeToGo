#include "airport_package_loader.hpp"

#include <fstream>

namespace timetogo::filament_core {

bool AirportPackageLoader::stageLoad(
    const std::string& icao,
    const std::string& glbFilePath,
    const std::string& version,
    double latDeg,
    double lonDeg,
    double elevationMeters,
    bool verifiedOnly,
    std::string& outError) {
  if (icao.size() < 3 || icao.size() > 6) {
    outError = "Invalid airport ICAO identifier.";
    return false;
  }
  if (glbFilePath.empty()) {
    outError = "Airport GLB file path is empty.";
    return false;
  }

  std::ifstream ifs(glbFilePath, std::ios::binary | std::ios::ate);
  if (!ifs.is_open()) {
    outError = "Airport GLB package not found at path: " + glbFilePath;
    return false;
  }

  const auto size = static_cast<uint64_t>(ifs.tellg());
  if (size < 12) {
    outError = "Airport GLB package is truncated (< 12 bytes).";
    return false;
  }

  ifs.seekg(0);
  uint32_t magic = 0;
  ifs.read(reinterpret_cast<char*>(&magic), 4);
  if (magic != 0x46546C67u) {  // "glTF" little-endian magic
    outError = "Invalid GLB header magic (expected glTF 2.0 binary).";
    return false;
  }

  AirportPackageDescriptor desc;
  desc.icao = icao;
  desc.glbFilePath = glbFilePath;
  desc.version = version.empty() ? "v1" : version;
  desc.latDeg = latDeg;
  desc.lonDeg = lonDeg;
  desc.elevationMeters = elevationMeters;
  desc.verifiedOnly = verifiedOnly;
  desc.mounted = true;
  desc.glbByteSize = size;
  // Local ENU mesh vertices are in meters; scale by 1 / kWgs84SemiMajorM into normalized world space.
  desc.worldTransform = buildWgs84EnuTransform(
      latDeg,
      lonDeg,
      elevationMeters,
      0.0,
      static_cast<float>(1.0 / kWgs84SemiMajorM),
      12.0);

  std::lock_guard<std::mutex> lock(mutex_);
  packages_[icao] = desc;
  return true;
}

bool AirportPackageLoader::stageUnload(const std::string& icao) {
  std::lock_guard<std::mutex> lock(mutex_);
  return packages_.erase(icao) > 0;
}

void AirportPackageLoader::clearAll() {
  std::lock_guard<std::mutex> lock(mutex_);
  packages_.clear();
}

std::vector<AirportPackageDescriptor> AirportPackageLoader::mountedPackages() const {
  std::lock_guard<std::mutex> lock(mutex_);
  std::vector<AirportPackageDescriptor> out;
  out.reserve(packages_.size());
  for (const auto& kv : packages_) {
    out.push_back(kv.second);
  }
  return out;
}

}  // namespace timetogo::filament_core
