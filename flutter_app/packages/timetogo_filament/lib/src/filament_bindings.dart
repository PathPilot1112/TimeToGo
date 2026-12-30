import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:ffi/ffi.dart';

/// Packed 40-byte C ABI struct matching `timetogo::filament_core::AircraftInstanceRecord`.
final class NativeAircraftInstance extends ffi.Struct {
  @ffi.Float()
  external double latDeg;

  @ffi.Float()
  external double lonDeg;

  @ffi.Float()
  external double altMeters;

  @ffi.Float()
  external double headingDeg;

  @ffi.Float()
  external double scale;

  @ffi.Float()
  external double r;

  @ffi.Float()
  external double g;

  @ffi.Float()
  external double b;

  @ffi.Uint32()
  external int flags;

  @ffi.Uint32()
  external int icaoHash;
}

final class NativeCameraState extends ffi.Struct {
  @ffi.Double()
  external double targetLatDeg;

  @ffi.Double()
  external double targetLonDeg;

  @ffi.Double()
  external double orbitYawDeg;

  @ffi.Double()
  external double orbitPitchDeg;

  @ffi.Double()
  external double distanceUnits;

  @ffi.Float()
  external double eyeX;

  @ffi.Float()
  external double eyeY;

  @ffi.Float()
  external double eyeZ;
}

final class NativePerfStats extends ffi.Struct {
  @ffi.Double()
  external double fps;

  @ffi.Double()
  external double avgFrameMs;

  @ffi.Double()
  external double p95FrameMs;

  @ffi.Uint32()
  external int renderedInstances;

  @ffi.Uint32()
  external int mountedAirports;

  @ffi.Uint32()
  external int backendCode;

  @ffi.Uint8()
  external int filamentLinked;

  @ffi.Uint8()
  external int running;

  @ffi.Uint64()
  external int totalFrames;
}

typedef _OrbitDeltaNative = ffi.Void Function(ffi.Pointer<ffi.Void>, ffi.Double, ffi.Double);
typedef _OrbitDeltaDart = void Function(ffi.Pointer<ffi.Void>, double, double);

typedef _ZoomScaleNative = ffi.Void Function(ffi.Pointer<ffi.Void>, ffi.Double);
typedef _ZoomScaleDart = void Function(ffi.Pointer<ffi.Void>, double);

typedef _PanDeltaNative = ffi.Void Function(ffi.Pointer<ffi.Void>, ffi.Double, ffi.Double);
typedef _PanDeltaDart = void Function(ffi.Pointer<ffi.Void>, double, double);

typedef _FlyToNative = ffi.Void Function(
    ffi.Pointer<ffi.Void>, ffi.Double, ffi.Double, ffi.Double, ffi.Double, ffi.Double, ffi.Double);
typedef _FlyToDart = void Function(
    ffi.Pointer<ffi.Void>, double, double, double, double, double, double);

typedef _GetCameraStateNative = ffi.Void Function(ffi.Pointer<ffi.Void>, ffi.Pointer<NativeCameraState>);
typedef _GetCameraStateDart = void Function(ffi.Pointer<ffi.Void>, ffi.Pointer<NativeCameraState>);

typedef _UploadInstancesNative = ffi.Void Function(ffi.Pointer<ffi.Void>, ffi.Pointer<ffi.Void>, ffi.Uint32);
typedef _UploadInstancesDart = void Function(ffi.Pointer<ffi.Void>, ffi.Pointer<ffi.Void>, int);

typedef _UploadEarthRgbaNative = ffi.Void Function(
    ffi.Pointer<ffi.Void>, ffi.Uint32, ffi.Uint32, ffi.Pointer<ffi.Uint8>, ffi.Uint32);
typedef _UploadEarthRgbaDart = void Function(
    ffi.Pointer<ffi.Void>, int, int, ffi.Pointer<ffi.Uint8>, int);

typedef _LoadAirportNative = ffi.Int32 Function(
    ffi.Pointer<ffi.Void>,
    ffi.Pointer<Utf8>,
    ffi.Pointer<Utf8>,
    ffi.Pointer<Utf8>,
    ffi.Double,
    ffi.Double,
    ffi.Double,
    ffi.Uint8);
typedef _LoadAirportDart = int Function(
    ffi.Pointer<ffi.Void>,
    ffi.Pointer<Utf8>,
    ffi.Pointer<Utf8>,
    ffi.Pointer<Utf8>,
    double,
    double,
    double,
    int);

typedef _UnloadAirportNative = ffi.Int32 Function(ffi.Pointer<ffi.Void>, ffi.Pointer<Utf8>);
typedef _UnloadAirportDart = int Function(ffi.Pointer<ffi.Void>, ffi.Pointer<Utf8>);

typedef _GetPerfStatsNative = ffi.Void Function(ffi.Pointer<ffi.Void>, ffi.Pointer<NativePerfStats>);
typedef _GetPerfStatsDart = void Function(ffi.Pointer<ffi.Void>, ffi.Pointer<NativePerfStats>);

typedef _CopyLastErrorNative = ffi.Int32 Function(ffi.Pointer<ffi.Void>, ffi.Pointer<Utf8>, ffi.Int32);
typedef _CopyLastErrorDart = int Function(ffi.Pointer<ffi.Void>, ffi.Pointer<Utf8>, int);

class FilamentNativeBindings {
  final ffi.DynamicLibrary lib;
  late final _OrbitDeltaDart orbitDelta;
  late final _ZoomScaleDart zoomScale;
  late final _PanDeltaDart panDelta;
  late final _FlyToDart flyTo;
  late final _GetCameraStateDart getCameraState;
  late final _UploadInstancesDart uploadAircraftInstances;
  late final _UploadEarthRgbaDart uploadEarthRgba;
  late final _LoadAirportDart loadAirportGlb;
  late final _UnloadAirportDart unloadAirportGlb;
  late final _GetPerfStatsDart getPerfStats;
  late final _CopyLastErrorDart copyLastError;

  FilamentNativeBindings._(this.lib) {
    orbitDelta = lib.lookupFunction<_OrbitDeltaNative, _OrbitDeltaDart>('ttg_orbit_delta');
    zoomScale = lib.lookupFunction<_ZoomScaleNative, _ZoomScaleDart>('ttg_zoom_scale');
    panDelta = lib.lookupFunction<_PanDeltaNative, _PanDeltaDart>('ttg_pan_delta');
    flyTo = lib.lookupFunction<_FlyToNative, _FlyToDart>('ttg_fly_to');
    getCameraState = lib.lookupFunction<_GetCameraStateNative, _GetCameraStateDart>('ttg_get_camera_state');
    uploadAircraftInstances =
        lib.lookupFunction<_UploadInstancesNative, _UploadInstancesDart>('ttg_upload_aircraft_instances');
    uploadEarthRgba = lib.lookupFunction<_UploadEarthRgbaNative, _UploadEarthRgbaDart>('ttg_upload_earth_rgba');
    loadAirportGlb = lib.lookupFunction<_LoadAirportNative, _LoadAirportDart>('ttg_load_airport_glb');
    unloadAirportGlb = lib.lookupFunction<_UnloadAirportNative, _UnloadAirportDart>('ttg_unload_airport_glb');
    getPerfStats = lib.lookupFunction<_GetPerfStatsNative, _GetPerfStatsDart>('ttg_get_perf_stats');
    copyLastError = lib.lookupFunction<_CopyLastErrorNative, _CopyLastErrorDart>('ttg_copy_last_error');
  }

  static FilamentNativeBindings? tryOpen() {
    try {
      if (Platform.isAndroid) {
        return FilamentNativeBindings._(ffi.DynamicLibrary.open('libtimetogo_filament.so'));
      }
      if (Platform.isIOS) {
        return FilamentNativeBindings._(ffi.DynamicLibrary.process());
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
