#include "ffi_bridge.h"
#include "filament_engine_core.hpp"

#include <algorithm>
#include <cstring>
#include <string>

using namespace timetogo::filament_core;

#if defined(_WIN32)
#define TTG_EXPORT __declspec(dllexport)
#else
#define TTG_EXPORT __attribute__((visibility("default"))) __attribute__((used))
#endif

extern "C" {

TTG_EXPORT void* ttg_create_engine(
    void* native_window,
    uint32_t width,
    uint32_t height,
    int32_t preferred_backend) {
  auto* core = new FilamentEngineCore();
  std::string err;
  core->initialize(
      native_window,
      width,
      height,
      static_cast<EngineBackend>(preferred_backend),
      err);
  return static_cast<void*>(core);
}

TTG_EXPORT void ttg_resize_viewport(void* handle, uint32_t width, uint32_t height) {
  if (!handle) return;
  static_cast<FilamentEngineCore*>(handle)->resize(width, height);
}

TTG_EXPORT void ttg_pause_engine(void* handle) {
  if (!handle) return;
  static_cast<FilamentEngineCore*>(handle)->pause();
}

TTG_EXPORT void ttg_resume_engine(void* handle) {
  if (!handle) return;
  static_cast<FilamentEngineCore*>(handle)->resume();
}

TTG_EXPORT void ttg_destroy_engine(void* handle) {
  if (!handle) return;
  auto* core = static_cast<FilamentEngineCore*>(handle);
  core->shutdown();
  delete core;
}

TTG_EXPORT void ttg_orbit_delta(void* handle, double delta_yaw_deg, double delta_pitch_deg) {
  if (!handle) return;
  static_cast<FilamentEngineCore*>(handle)->applyOrbitDelta(delta_yaw_deg, delta_pitch_deg);
}

TTG_EXPORT void ttg_zoom_scale(void* handle, double scale_factor) {
  if (!handle) return;
  static_cast<FilamentEngineCore*>(handle)->applyZoomScale(scale_factor);
}

TTG_EXPORT void ttg_pan_delta(void* handle, double delta_lat_deg, double delta_lon_deg) {
  if (!handle) return;
  static_cast<FilamentEngineCore*>(handle)->applyPanDelta(delta_lat_deg, delta_lon_deg);
}

TTG_EXPORT void ttg_fly_to(
    void* handle,
    double lat_deg,
    double lon_deg,
    double distance_units,
    double yaw_deg,
    double pitch_deg,
    double duration_seconds) {
  if (!handle) return;
  static_cast<FilamentEngineCore*>(handle)->flyTo(
      lat_deg, lon_deg, distance_units, yaw_deg, pitch_deg, duration_seconds);
}

TTG_EXPORT void ttg_get_camera_state(void* handle, TtgCameraState* out_state) {
  if (!handle || !out_state) return;
  const CameraSnapshot snap = static_cast<FilamentEngineCore*>(handle)->cameraSnapshot();
  out_state->targetLatDeg = snap.targetLatDeg;
  out_state->targetLonDeg = snap.targetLonDeg;
  out_state->orbitYawDeg = snap.orbitYawDeg;
  out_state->orbitPitchDeg = snap.orbitPitchDeg;
  out_state->distanceUnits = snap.distanceUnits;
  out_state->eyeX = snap.eyeWorld.x;
  out_state->eyeY = snap.eyeWorld.y;
  out_state->eyeZ = snap.eyeWorld.z;
}

TTG_EXPORT void ttg_upload_aircraft_instances(
    void* handle,
    const void* records_ptr,
    uint32_t count) {
  if (!handle) return;
  static_cast<FilamentEngineCore*>(handle)->uploadAircraftInstances(
      static_cast<const AircraftInstanceRecord*>(records_ptr), count);
}

TTG_EXPORT void ttg_upload_earth_rgba(
    void* handle,
    uint32_t width,
    uint32_t height,
    const uint8_t* rgba_pixels,
    uint32_t byte_len) {
  if (!handle) return;
  static_cast<FilamentEngineCore*>(handle)->uploadEarthRgbaTexture(
      width, height, rgba_pixels, byte_len);
}

TTG_EXPORT int32_t ttg_load_airport_glb(
    void* handle,
    const char* icao,
    const char* glb_path,
    const char* version,
    double lat_deg,
    double lon_deg,
    double elevation_m,
    uint8_t verified_only) {
  if (!handle || !icao || !glb_path) return 0;
  std::string err;
  const bool ok = static_cast<FilamentEngineCore*>(handle)->loadAirportPackage(
      icao,
      glb_path,
      version ? version : "v1",
      lat_deg,
      lon_deg,
      elevation_m,
      verified_only != 0,
      err);
  return ok ? 1 : 0;
}

TTG_EXPORT int32_t ttg_unload_airport_glb(void* handle, const char* icao) {
  if (!handle || !icao) return 0;
  return static_cast<FilamentEngineCore*>(handle)->unloadAirportPackage(icao) ? 1 : 0;
}

TTG_EXPORT void ttg_get_perf_stats(void* handle, TtgPerfStats* out_stats) {
  if (!handle || !out_stats) return;
  const PerfStatsSnapshot snap = static_cast<FilamentEngineCore*>(handle)->perfStats();
  out_stats->fps = snap.fps;
  out_stats->avgFrameMs = snap.avgFrameMs;
  out_stats->p95FrameMs = snap.p95FrameMs;
  out_stats->renderedInstances = snap.renderedInstances;
  out_stats->mountedAirports = snap.mountedAirports;
  out_stats->backendCode = snap.backendCode;
  out_stats->filamentLinked = snap.filamentLinked;
  out_stats->running = snap.running;
  out_stats->totalFrames = snap.totalFrames;
}

TTG_EXPORT int32_t ttg_copy_last_error(void* handle, char* out_buf, int32_t max_len) {
  if (!handle || !out_buf || max_len <= 0) return 0;
  const std::string err = static_cast<FilamentEngineCore*>(handle)->lastError();
  const int32_t n = static_cast<int32_t>(std::min<size_t>(err.size(), static_cast<size_t>(max_len - 1)));
  std::memcpy(out_buf, err.data(), static_cast<size_t>(n));
  out_buf[n] = '\0';
  return n;
}

}  // extern "C"
