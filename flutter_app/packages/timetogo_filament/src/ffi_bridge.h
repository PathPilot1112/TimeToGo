#pragma once

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct TtgCameraState {
  double targetLatDeg;
  double targetLonDeg;
  double orbitYawDeg;
  double orbitPitchDeg;
  double distanceUnits;
  float eyeX;
  float eyeY;
  float eyeZ;
} TtgCameraState;

typedef struct TtgPerfStats {
  double fps;
  double avgFrameMs;
  double p95FrameMs;
  uint32_t renderedInstances;
  uint32_t mountedAirports;
  uint32_t backendCode;
  uint8_t filamentLinked;
  uint8_t running;
  uint64_t totalFrames;
} TtgPerfStats;

void* ttg_create_engine(
    void* native_window,
    uint32_t width,
    uint32_t height,
    int32_t preferred_backend);

void ttg_resize_viewport(void* handle, uint32_t width, uint32_t height);
void ttg_pause_engine(void* handle);
void ttg_resume_engine(void* handle);
void ttg_destroy_engine(void* handle);

void ttg_orbit_delta(void* handle, double delta_yaw_deg, double delta_pitch_deg);
void ttg_zoom_scale(void* handle, double scale_factor);
void ttg_pan_delta(void* handle, double delta_lat_deg, double delta_lon_deg);
void ttg_fly_to(
    void* handle,
    double lat_deg,
    double lon_deg,
    double distance_units,
    double yaw_deg,
    double pitch_deg,
    double duration_seconds);
void ttg_get_camera_state(void* handle, TtgCameraState* out_state);

/// `records_ptr` must point to packed 40-byte AircraftInstanceRecord structs.
void ttg_upload_aircraft_instances(void* handle, const void* records_ptr, uint32_t count);

void ttg_upload_earth_rgba(
    void* handle,
    uint32_t width,
    uint32_t height,
    const uint8_t* rgba_pixels,
    uint32_t byte_len);

int32_t ttg_load_airport_glb(
    void* handle,
    const char* icao,
    const char* glb_path,
    const char* version,
    double lat_deg,
    double lon_deg,
    double elevation_m,
    uint8_t verified_only);

int32_t ttg_unload_airport_glb(void* handle, const char* icao);

void ttg_get_perf_stats(void* handle, TtgPerfStats* out_stats);
int32_t ttg_copy_last_error(void* handle, char* out_buf, int32_t max_len);

#ifdef __cplusplus
}
#endif
