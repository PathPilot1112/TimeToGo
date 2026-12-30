import 'dart:ffi' as ffi;
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'filament_bindings.dart';

enum FilamentPreferredBackend {
  auto(0, 'Auto'),
  vulkan(1, 'Vulkan'),
  openGlEs(2, 'OpenGL ES 3'),
  metal(3, 'Metal');

  final int code;
  final String label;
  const FilamentPreferredBackend(this.code, this.label);
}

class FilamentAircraftInput {
  final String icao24;
  final double latDeg;
  final double lonDeg;
  final double altMeters;
  final double headingDeg;
  final double scale;
  final int colorArgb;
  final bool visible;
  final bool selected;
  final int categoryCode;

  const FilamentAircraftInput({
    required this.icao24,
    required this.latDeg,
    required this.lonDeg,
    required this.altMeters,
    required this.headingDeg,
    this.scale = 1.0,
    this.colorArgb = 0xFF38BDF8,
    this.visible = true,
    this.selected = false,
    this.categoryCode = 0,
  });
}

class FilamentBenchmarkStats {
  final double fps;
  final double avgFrameMs;
  final double p95FrameMs;
  final int renderedInstances;
  final int mountedAirports;
  final bool filamentLinked;
  final bool running;
  final int totalFrames;
  final String? diagnostic;

  const FilamentBenchmarkStats({
    required this.fps,
    required this.avgFrameMs,
    required this.p95FrameMs,
    required this.renderedInstances,
    required this.mountedAirports,
    required this.filamentLinked,
    required this.running,
    required this.totalFrames,
    this.diagnostic,
  });
}

class FilamentGlobeController extends ChangeNotifier {
  static const MethodChannel _channel = MethodChannel('com.timetogo/filament');

  FilamentNativeBindings? _ffi;
  ffi.Pointer<ffi.Void> _nativeHandle = ffi.nullptr;
  int? _textureId;
  bool _initialized = false;
  bool _disposed = false;
  String? _error;

  // Reusable FFI buffer so aircraft updates never allocate heap chunks per frame.
  ffi.Pointer<NativeAircraftInstance> _instanceArena = ffi.nullptr;
  int _arenaCapacity = 0;

  int? get textureId => _textureId;
  bool get isInitialized => _initialized;
  bool get isNativeLinked => _ffi != null && _nativeHandle != ffi.nullptr;
  String? get error => _error;

  Future<bool> initialize({
    required int widthPx,
    required int heightPx,
    FilamentPreferredBackend backend = FilamentPreferredBackend.auto,
  }) async {
    if (_disposed) return false;
    try {
      final resp = await _channel.invokeMapMethod<String, dynamic>('createRenderer', {
        'width': widthPx.clamp(1, 4096),
        'height': heightPx.clamp(1, 4096),
        'backend': backend.code,
      });
      if (resp == null) {
        _error = 'Native Filament host returned null initialization payload.';
        notifyListeners();
        return false;
      }
      _textureId = (resp['textureId'] as num?)?.toInt();
      final handleAddr = (resp['nativeHandle'] as num?)?.toInt() ?? 0;
      _nativeHandle = handleAddr != 0 ? ffi.Pointer<ffi.Void>.fromAddress(handleAddr) : ffi.nullptr;
      _ffi = FilamentNativeBindings.tryOpen();
      final diag = (resp['diagnostic'] as String?)?.trim();
      _error = (diag != null && diag.isNotEmpty) ? diag : null;
      _initialized = _textureId != null && _nativeHandle != ffi.nullptr;
      notifyListeners();
      return _initialized;
    } on PlatformException catch (e) {
      _error = 'Platform Filament init failed (${e.code}): ${e.message ?? e.details}';
      _initialized = false;
      notifyListeners();
      return false;
    } on MissingPluginException {
      _error = 'Native timetogo_filament plugin is not built into the current runner binary.';
      _initialized = false;
      notifyListeners();
      return false;
    } catch (e) {
      _error = 'Unexpected native renderer init error: $e';
      _initialized = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> resize(int widthPx, int heightPx) async {
    if (!_initialized || _textureId == null || _disposed) return;
    try {
      await _channel.invokeMethod('resizeRenderer', {
        'textureId': _textureId,
        'width': widthPx.clamp(1, 4096),
        'height': heightPx.clamp(1, 4096),
      });
    } catch (_) {}
  }

  Future<void> pause() async {
    if (_textureId == null || _disposed) return;
    try {
      await _channel.invokeMethod('pauseRenderer', {'textureId': _textureId});
    } catch (_) {}
  }

  Future<void> resume() async {
    if (_textureId == null || _disposed) return;
    try {
      await _channel.invokeMethod('resumeRenderer', {'textureId': _textureId});
    } catch (_) {}
  }

  void orbitDelta(double deltaYawDeg, double deltaPitchDeg) {
    if (!isNativeLinked) return;
    _ffi!.orbitDelta(_nativeHandle, deltaYawDeg, deltaPitchDeg);
  }

  void zoomScale(double scaleFactor) {
    if (!isNativeLinked) return;
    _ffi!.zoomScale(_nativeHandle, scaleFactor);
  }

  void panDelta(double deltaLatDeg, double deltaLonDeg) {
    if (!isNativeLinked) return;
    _ffi!.panDelta(_nativeHandle, deltaLatDeg, deltaLonDeg);
  }

  void flyTo({
    required double latDeg,
    required double lonDeg,
    double distanceUnits = 1.45,
    double yawDeg = 0.0,
    double pitchDeg = 22.0,
    double durationSeconds = 0.85,
  }) {
    if (!isNativeLinked) return;
    _ffi!.flyTo(
      _nativeHandle,
      latDeg,
      lonDeg,
      distanceUnits,
      yawDeg,
      pitchDeg,
      durationSeconds,
    );
  }

  void uploadEarthRgbaTexture({
    required int width,
    required int height,
    required Uint8List rgbaBytes,
  }) {
    if (!isNativeLinked) return;
    final ptr = calloc<ffi.Uint8>(rgbaBytes.length);
    try {
      ptr.asTypedList(rgbaBytes.length).setAll(0, rgbaBytes);
      _ffi!.uploadEarthRgba(_nativeHandle, width, height, ptr, rgbaBytes.length);
    } finally {
      calloc.free(ptr);
    }
  }

  void uploadAircraftInstances(List<FilamentAircraftInput> list) {
    if (!isNativeLinked) return;
    final count = list.length;
    if (count > _arenaCapacity) {
      if (_instanceArena != ffi.nullptr) {
        calloc.free(_instanceArena);
      }
      _arenaCapacity = count + 256;
      _instanceArena = calloc<NativeAircraftInstance>(_arenaCapacity);
    }
    for (var i = 0; i < count; i++) {
      final a = list[i];
      final slot = _instanceArena[i];
      slot.latDeg = a.latDeg;
      slot.lonDeg = a.lonDeg;
      slot.altMeters = a.altMeters;
      slot.headingDeg = a.headingDeg;
      slot.scale = a.scale;
      slot.r = ((a.colorArgb >> 16) & 0xFF) / 255.0;
      slot.g = ((a.colorArgb >> 8) & 0xFF) / 255.0;
      slot.b = (a.colorArgb & 0xFF) / 255.0;
      slot.flags = (a.visible ? 1 : 0) | (a.selected ? 2 : 0) | ((a.categoryCode & 0xF) << 8);
      slot.icaoHash = a.icao24.hashCode & 0xFFFFFFFF;
    }
    _ffi!.uploadAircraftInstances(_nativeHandle, _instanceArena.cast<ffi.Void>(), count);
  }

  bool loadAirportPackage({
    required String icao,
    required String glbPath,
    String version = 'v1',
    required double latDeg,
    required double lonDeg,
    double elevationM = 0.0,
    bool verifiedOnly = true,
  }) {
    if (!isNativeLinked) return false;
    final pIcao = icao.toNativeUtf8();
    final pGlb = glbPath.toNativeUtf8();
    final pVer = version.toNativeUtf8();
    try {
      final ok = _ffi!.loadAirportGlb(
        _nativeHandle,
        pIcao,
        pGlb,
        pVer,
        latDeg,
        lonDeg,
        elevationM,
        verifiedOnly ? 1 : 0,
      );
      if (ok == 0) {
        _error = readLastNativeError();
        notifyListeners();
      }
      return ok != 0;
    } finally {
      calloc.free(pIcao);
      calloc.free(pGlb);
      calloc.free(pVer);
    }
  }

  bool unloadAirportPackage(String icao) {
    if (!isNativeLinked) return false;
    final pIcao = icao.toNativeUtf8();
    try {
      return _ffi!.unloadAirportGlb(_nativeHandle, pIcao) != 0;
    } finally {
      calloc.free(pIcao);
    }
  }

  String? readLastNativeError() {
    if (!isNativeLinked) return _error;
    final buf = calloc<ffi.Uint8>(512);
    try {
      final n = _ffi!.copyLastError(_nativeHandle, buf.cast<Utf8>(), 512);
      if (n <= 0) return null;
      return buf.cast<Utf8>().toDartString(length: n);
    } finally {
      calloc.free(buf);
    }
  }

  FilamentBenchmarkStats? readBenchmarkStats() {
    if (!isNativeLinked) return null;
    final out = calloc<NativePerfStats>();
    try {
      _ffi!.getPerfStats(_nativeHandle, out);
      final s = out.ref;
      return FilamentBenchmarkStats(
        fps: s.fps,
        avgFrameMs: s.avgFrameMs,
        p95FrameMs: s.p95FrameMs,
        renderedInstances: s.renderedInstances,
        mountedAirports: s.mountedAirports,
        filamentLinked: s.filamentLinked != 0,
        running: s.running != 0,
        totalFrames: s.totalFrames,
        diagnostic: readLastNativeError(),
      );
    } finally {
      calloc.free(out);
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final tid = _textureId;
    _textureId = null;
    _nativeHandle = ffi.nullptr;
    if (_instanceArena != ffi.nullptr) {
      calloc.free(_instanceArena);
      _instanceArena = ffi.nullptr;
      _arenaCapacity = 0;
    }
    if (tid != null) {
      try {
        await _channel.invokeMethod('disposeRenderer', {'textureId': tid});
      } catch (_) {}
    }
    super.dispose();
  }
}
