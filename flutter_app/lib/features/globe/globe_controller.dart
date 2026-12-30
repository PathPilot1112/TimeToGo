import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/rendering/frame_timings_monitor.dart';
import '../../core/rendering/native_earth_globe_painter.dart';
import '../../models/globe_aircraft.dart';
import '../flights/test_flights_repository.dart';

/// Application state controller for the native 3D Earth Globe.
///
/// Rendering vs UI separation:
///   - [frameNotifier] ticks on every animation frame and feeds `CustomPaint(repaint: ...)`
///     so zero Flutter widgets rebuild during continuous motion, drag, or pinch zoom.
///   - `notifyListeners()` fires only on discrete UI state changes (selection, toggles).
class GlobeController extends ChangeNotifier {
  final TestFlightsRepository _repository = TestFlightsRepository();
  final FrameTimingsMonitor timingsMonitor = FrameTimingsMonitor();

  /// Repaint signal listened to solely by [NativeEarthGlobePainter].
  final ValueNotifier<int> frameNotifier = ValueNotifier<int>(0);

  GlobeCameraState _camera = GlobeCameraState.overIndia;
  late List<GlobeAircraft> _aircraft = List<GlobeAircraft>.of(_repository.loadInitialFleet());
  String? _selectedAircraftId;
  bool _showRoutes = true;
  bool _showClouds = true;
  bool _isPaused = false;
  bool _followSelected = false;
  bool _showBenchmark = false;
  bool _appActive = true;
  double _animPhase = 0.0;

  // Smooth inertial rotation velocity (degrees / second)
  double _velLat = 0.0;
  double _velLon = 0.0;

  // Smooth focus camera transition
  bool _hasTarget = false;
  double _targetLat = GlobeCameraState.overIndia.centerLat;
  double _targetLon = GlobeCameraState.overIndia.centerLon;
  double _targetZoom = GlobeCameraState.overIndia.zoom;

  // Scale/pinch gesture baseline
  double _gestureStartZoom = GlobeCameraState.overIndia.zoom;
  Offset? _lastFocalPoint;

  GlobeCameraState get camera => _camera;
  List<GlobeAircraft> get aircraft => _aircraft;
  List<GlobeAirportPin> get airports => kGlobeAirports;
  String? get selectedAircraftId => _selectedAircraftId;
  bool get showRoutes => _showRoutes;
  bool get showClouds => _showClouds;
  bool get isPaused => _isPaused;
  bool get followSelected => _followSelected;
  bool get showBenchmark => _showBenchmark;
  bool get isAnimating => _appActive && !_isPaused;
  double get animPhase => _animPhase;

  GlobeAircraft? get selectedAircraft {
    if (_selectedAircraftId == null) return null;
    for (final ac in _aircraft) {
      if (ac.id == _selectedAircraftId) return ac;
    }
    return null;
  }

  void setAppActive(bool active) {
    if (_appActive == active) return;
    _appActive = active;
    if (!active) {
      timingsMonitor.stop();
    } else if (_showBenchmark) {
      timingsMonitor.start();
    }
    notifyListeners();
  }

  void toggleRoutes() {
    _showRoutes = !_showRoutes;
    _bumpFrame();
    notifyListeners();
  }

  void toggleClouds() {
    _showClouds = !_showClouds;
    _bumpFrame();
    notifyListeners();
  }

  void togglePaused() {
    _isPaused = !_isPaused;
    notifyListeners();
  }

  void toggleFollowSelected() {
    _followSelected = !_followSelected;
    if (_followSelected) {
      final sel = selectedAircraft;
      if (sel != null) {
        animateTo(sel.latitude, sel.longitude, zoom: _camera.zoom.clamp(1.6, 3.0));
      }
    }
    notifyListeners();
  }

  void toggleBenchmark() {
    _showBenchmark = !_showBenchmark;
    if (_showBenchmark) {
      timingsMonitor.reset();
      if (_appActive) timingsMonitor.start();
    } else {
      timingsMonitor.stop();
    }
    notifyListeners();
  }

  void focusOnIndia() {
    _followSelected = false;
    animateTo(
      GlobeCameraState.overIndia.centerLat,
      GlobeCameraState.overIndia.centerLon,
      zoom: GlobeCameraState.overIndia.zoom,
    );
    notifyListeners();
  }

  void animateTo(double lat, double lon, {double? zoom}) {
    _velLat = 0;
    _velLon = 0;
    _targetLat = lat.clamp(-80.0, 80.0);
    _targetLon = _wrapLon(lon);
    _targetZoom = (zoom ?? _camera.zoom).clamp(0.72, 3.6);
    _hasTarget = true;
    _bumpFrame();
  }

  void selectAircraft(GlobeAircraft? ac, {bool recenter = false}) {
    _selectedAircraftId = ac?.id;
    if (ac == null) {
      _followSelected = false;
    } else if (recenter) {
      animateTo(ac.latitude, ac.longitude, zoom: _camera.zoom < 1.35 ? 1.55 : _camera.zoom);
    }
    _bumpFrame();
    notifyListeners();
  }

  void zoomByFactor(double factor) {
    _hasTarget = false;
    _camera = _camera.copyWith(zoom: (_camera.zoom * factor).clamp(0.72, 3.6));
    _bumpFrame();
  }

  void onScaleStart(ScaleStartDetails details) {
    _hasTarget = false;
    _followSelected = false;
    _velLat = 0;
    _velLon = 0;
    _gestureStartZoom = _camera.zoom;
    _lastFocalPoint = details.focalPoint;
  }

  void onScaleUpdate(ScaleUpdateDetails details, Size viewport) {
    final nextZoom = (_gestureStartZoom * details.scale).clamp(0.72, 3.6);
    double nextLat = _camera.centerLat;
    double nextLon = _camera.centerLon;

    if (_lastFocalPoint != null) {
      final delta = details.focalPoint - _lastFocalPoint!;
      // Sensitivity adapts smoothly to zoom so rotation feels natural across scales.
      final degPerPx = 115.0 / (viewport.shortestSide.clamp(240.0, 1400.0) * nextZoom);
      nextLon = _wrapLon(nextLon - delta.dx * degPerPx);
      nextLat = (nextLat + delta.dy * degPerPx).clamp(-80.0, 80.0);
      _velLon = (-delta.dx * degPerPx * 28.0).clamp(-90.0, 90.0);
      _velLat = (delta.dy * degPerPx * 28.0).clamp(-60.0, 60.0);
    }
    _lastFocalPoint = details.focalPoint;

    _camera = _camera.copyWith(
      centerLat: nextLat,
      centerLon: nextLon,
      zoom: nextZoom,
    );
    _bumpFrame();
  }

  void onScaleEnd(ScaleEndDetails details) {
    _lastFocalPoint = null;
    if (details.pointerCount == 0 && details.velocity.pixelsPerSecond.distance < 35) {
      _velLat = 0;
      _velLon = 0;
    }
  }

  /// Advances globe inertia, camera transitions, and 100 aircraft positions along
  /// their great-circle paths without triggering widget tree rebuilds.
  void tick(double dtSeconds) {
    if (!_appActive) return;
    final dt = dtSeconds.clamp(0.0, 0.05);
    bool dirty = false;

    // Smooth focus transition
    if (_hasTarget) {
      final alpha = 1.0 - _expDecay(dt, 6.5);
      final dLon = _shortestLonDelta(_camera.centerLon, _targetLon);
      final nextLat = _camera.centerLat + (_targetLat - _camera.centerLat) * alpha;
      final nextLon = _wrapLon(_camera.centerLon + dLon * alpha);
      final nextZoom = _camera.zoom + (_targetZoom - _camera.zoom) * alpha;
      _camera = _camera.copyWith(centerLat: nextLat, centerLon: nextLon, zoom: nextZoom);
      if ((nextLat - _targetLat).abs() < 0.04 &&
          dLon.abs() < 0.04 &&
          (nextZoom - _targetZoom).abs() < 0.004) {
        _camera = _camera.copyWith(
          centerLat: _targetLat,
          centerLon: _targetLon,
          zoom: _targetZoom,
        );
        _hasTarget = false;
      }
      dirty = true;
    } else if (_velLat.abs() > 0.08 || _velLon.abs() > 0.08) {
      // Inertial spin damping
      final nextLat = (_camera.centerLat + _velLat * dt).clamp(-80.0, 80.0);
      final nextLon = _wrapLon(_camera.centerLon + _velLon * dt);
      final damp = _expDecay(dt, 4.8);
      _velLat *= damp;
      _velLon *= damp;
      if (_velLat.abs() <= 0.08) _velLat = 0;
      if (_velLon.abs() <= 0.08) _velLon = 0;
      _camera = _camera.copyWith(centerLat: nextLat, centerLon: nextLon);
      dirty = true;
    }

    // Advance aircraft along great-circle routes when running
    if (!_isPaused) {
      _animPhase = (_animPhase + dt * 0.14) % 1.0;
      final nextList = List<GlobeAircraft>.filled(_aircraft.length, _aircraft.first);
      for (int i = 0; i < _aircraft.length; i++) {
        final ac = _aircraft[i];
        // Scale angular velocity realistically by groundspeed
        final speedFactor = (ac.groundSpeedKts / 480.0) * 0.0085;
        double nextProgress = ac.routeProgress + dt * speedFactor;
        if (nextProgress >= 0.995) {
          nextProgress = 0.02;
        }
        final pos = GlobeProjection.slerp(
          ac.originLat,
          ac.originLon,
          ac.destLat,
          ac.destLon,
          nextProgress,
        );
        final ahead = GlobeProjection.slerp(
          ac.originLat,
          ac.originLon,
          ac.destLat,
          ac.destLon,
          (nextProgress + 0.014).clamp(0.0, 1.0),
        );
        final heading = GlobeProjection.bearingDeg(
          pos.lat,
          pos.lon,
          ahead.lat,
          ahead.lon,
        );
        nextList[i] = ac.copyWith(
          latitude: pos.lat,
          longitude: pos.lon,
          headingDeg: heading,
          routeProgress: nextProgress,
        );
      }
      _aircraft = nextList;

      if (_followSelected && _selectedAircraftId != null) {
        final sel = selectedAircraft;
        if (sel != null) {
          final alpha = 1.0 - _expDecay(dt, 4.0);
          final dLon = _shortestLonDelta(_camera.centerLon, sel.longitude);
          _camera = _camera.copyWith(
            centerLat: _camera.centerLat + (sel.latitude - _camera.centerLat) * alpha,
            centerLon: _wrapLon(_camera.centerLon + dLon * alpha),
          );
        }
      }
      dirty = true;
    }

    if (dirty) {
      _bumpFrame();
    }
  }

  void _bumpFrame() {
    frameNotifier.value = (frameNotifier.value + 1) & 0x3FFFFFFF;
  }

  static double _expDecay(double dt, double rate) {
    // Fast polynomial approximation for exp(-rate * dt) without importing dart:math
    final x = (rate * dt).clamp(0.0, 1.5);
    return 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x);
  }

  static double _wrapLon(double lon) {
    double v = lon;
    while (v > 180.0) {
      v -= 360.0;
    }
    while (v < -180.0) {
      v += 360.0;
    }
    return v;
  }

  static double _shortestLonDelta(double from, double to) {
    double d = to - from;
    while (d > 180.0) {
      d -= 360.0;
    }
    while (d < -180.0) {
      d += 360.0;
    }
    return d;
  }

  @override
  void dispose() {
    timingsMonitor.dispose();
    frameNotifier.dispose();
    super.dispose();
  }
}
