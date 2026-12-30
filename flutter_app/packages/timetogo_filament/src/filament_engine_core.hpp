#pragma once

#include "airport_package_loader.hpp"
#include "camera_controller.hpp"
#include "earth_mesh.hpp"
#include "instanced_aircraft_layer.hpp"

#include <atomic>
#include <cstdint>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace timetogo::filament_core {

enum class EngineBackend : int32_t {
  kAuto = 0,
  kVulkan = 1,
  kOpenGLES = 2,
  kMetal = 3,
};

struct PerfStatsSnapshot {
  double fps = 0.0;
  double avgFrameMs = 0.0;
  double p95FrameMs = 0.0;
  uint32_t renderedInstances = 0;
  uint32_t mountedAirports = 0;
  uint32_t backendCode = 0;
  uint8_t filamentLinked = 0;
  uint8_t running = 0;
  uint64_t totalFrames = 0;
};

class FilamentEngineCore {
 public:
  FilamentEngineCore() = default;
  ~FilamentEngineCore();

  FilamentEngineCore(const FilamentEngineCore&) = delete;
  FilamentEngineCore& operator=(const FilamentEngineCore&) = delete;

  /// Initializes native rendering thread and attaches an OS native surface handle
  /// (ANativeWindow* on Android, CAMetalLayer* / CVPixelBuffer on iOS).
  bool initialize(
      void* nativeWindow,
      uint32_t width,
      uint32_t height,
      EngineBackend preferredBackend,
      std::string& outError);

  void resize(uint32_t width, uint32_t height);
  void pause();
  void resume();
  void attachWindow(void* nativeWindow, uint32_t width, uint32_t height);
  void detachWindow();
  void shutdown();

  // Camera controls (thread-safe, never blocks Flutter UI thread)
  void applyOrbitDelta(double deltaYawDeg, double deltaPitchDeg);
  void applyZoomScale(double scaleFactor);
  void applyPanDelta(double deltaLatDeg, double deltaLonDeg);
  void flyTo(
      double latDeg,
      double lonDeg,
      double distanceUnits,
      double yawDeg,
      double pitchDeg,
      double durationSeconds);
  CameraSnapshot cameraSnapshot() const;

  // Texture upload for WGS84 Earth (raw RGBA8 bytes from Flutter asset decode)
  void uploadEarthRgbaTexture(uint32_t width, uint32_t height, const uint8_t* rgbaPixels, size_t byteLen);

  // Zero-copy staged upload for GPU-instanced aircraft
  void uploadAircraftInstances(const AircraftInstanceRecord* records, uint32_t count);

  // Airport GLB package mount / unmount
  bool loadAirportPackage(
      const std::string& icao,
      const std::string& glbPath,
      const std::string& version,
      double latDeg,
      double lonDeg,
      double elevationMeters,
      bool verifiedOnly,
      std::string& outError);
  bool unloadAirportPackage(const std::string& icao);

  PerfStatsSnapshot perfStats() const;
  std::string lastError() const;

 private:
  void renderLoop();
  void recordFrameDurationMs(double ms);
  void setError(const std::string& msg);

  mutable std::mutex stateMutex_;
  CameraController camera_;
  InstancedAircraftLayer aircraftLayer_;
  AirportPackageLoader airportLoader_;

  void* nativeWindow_ = nullptr;
  uint32_t width_ = 0;
  uint32_t height_ = 0;
  EngineBackend backend_ = EngineBackend::kAuto;

  std::vector<uint8_t> pendingEarthPixels_;
  uint32_t pendingEarthW_ = 0;
  uint32_t pendingEarthH_ = 0;
  std::atomic<bool> earthTextureDirty_{false};
  std::atomic<bool> windowDirty_{false};

  std::atomic<bool> running_{false};
  std::atomic<bool> paused_{false};
  std::thread renderThread_;

  mutable std::mutex errMutex_;
  std::string lastError_;

  mutable std::mutex perfMutex_;
  std::vector<double> frameHistoryMs_;
  uint64_t totalFrames_ = 0;
};

}  // namespace timetogo::filament_core
