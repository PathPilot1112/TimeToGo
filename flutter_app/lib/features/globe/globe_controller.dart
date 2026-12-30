import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/rendering/frame_timings_monitor.dart';
import '../../models/globe_aircraft.dart';
import '../../models/models.dart';
import '../../services/aircraft_lookup_service.dart';
import '../../services/opensky_service.dart';
import '../../utils/aircraft_shapes.dart';
import '../flights/live_flights_repository.dart';
import '../flights/test_flights_repository.dart' show kGlobeAirports;

/// Application state controller for the live 3D Earth Globe.
///
/// Links directly to real live ADS-B telemetry (OpenSky -> Flightradar24 ->
/// ADSB.lol -> adsb.fi -> adsb.one) and separates high-frequency Canvas repaints
/// ([frameNotifier]) from discrete UI state rebuilds (`notifyListeners()`).
class GlobeController extends ChangeNotifier {
  final LiveFlightsRepository _repository;
  final FrameTimingsMonitor timingsMonitor = FrameTimingsMonitor();

  /// Repaint signal listened to solely by [NativeEarthGlobePainter].
  final ValueNotifier<int> frameNotifier = ValueNotifier<int>(0);

  GlobeCameraState _camera = GlobeCameraState.overIndia;
  final Map<String, GlobeAircraft> _byId = {};
  List<GlobeAircraft> _aircraft = const [];
  final Set<String> _enrichedIds = {};
  String? _selectedAircraftId;
  bool _showRoutes = true;
  bool _showClouds = true;
  bool _isPaused = false;
  bool _followSelected = false;
  bool _showBenchmark = false;
  bool _appActive = true;
  bool _isLoadingLive = false;
  bool _failoverUsed = false;
  String _activeProvider = 'connecting';
  String? _liveError;
  DateTime? _lastSyncedAt;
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

  GlobeController({
    required OpenSkyService openSky,
    required AircraftLookupService lookupService,
  }) : _repository = LiveFlightsRepository(
          openSky: openSky,
          lookupService: lookupService,
        );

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
  bool get isLoadingLive => _isLoadingLive;
  bool get failoverUsed => _failoverUsed;
  String get activeProvider => _activeProvider;
  String? get liveError => _liveError;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  double get animPhase => _animPhase;

  GlobeAircraft? get selectedAircraft =>
      _selectedAircraftId != null ? _byId[_selectedAircraftId!] : null;

  /// Merges live Radar states passed from the app shell so the Globe displays
  /// real local traffic immediately while global hubs load in the background.
  void mergeExternalLiveStates(
    List<AircraftState> states, {
    Map<String, AircraftMeta> metaByIcao = const {},
    String provider = 'opensky',
  }) {
    if (states.isEmpty) return;
    bool changed = false;
    for (final s in states) {
      if (s.latitude == null || s.longitude == null) continue;
      final id = s.icao24.toLowerCase();
      final existing = _byId[id];
      final meta = metaByIcao[id];
      final fresh = GlobeAircraft.fromLiveState(s, meta: meta, provider: provider);
      if (existing != null && existing.hasRoute) {
        _byId[id] = fresh.copyWith(
          airline: fresh.airline != s.originCountry ? fresh.airline : existing.airline,
          aircraftModel: fresh.aircraftModel != 'Live Aircraft' ? fresh.aircraftModel : existing.aircraftModel,
          typeCode: fresh.typeCode.isNotEmpty ? fresh.typeCode : existing.typeCode,
          registration: fresh.registration.isNotEmpty ? fresh.registration : existing.registration,
          originIata: existing.originIata,
          originCity: existing.originCity,
          originLat: existing.originLat,
          originLon: existing.originLon,
          destIata: existing.destIata,
          destCity: existing.destCity,
          destLat: existing.destLat,
          destLon: existing.destLon,
          hasRoute: true,
        );
      } else {
        _byId[id] = fresh;
      }
      changed = true;
    }
    if (changed) {
      _aircraft = List<GlobeAircraft>.unmodifiable(_byId.values);
      if (_activeProvider == 'connecting') _activeProvider = provider;
      _lastSyncedAt ??= DateTime.now();
      _bumpFrame();
      notifyListeners();
    }
  }

  /// Fetches real live flights distributed across global mega-hubs worldwide.
  Future<void> refreshGlobal({Map<String, AircraftMeta> metaByIcao = const {}}) async {
    if (_isLoadingLive) return;
    _isLoadingLive = true;
    _liveError = null;
    notifyListeners();
    try {
      final batch = await _repository.fetchGlobalLive(
        bounds: null,
        metaByIcao: metaByIcao,
        maxHubs: 20,
      );
      _applyLiveBatch(batch);
    } catch (e) {
      _liveError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoadingLive = false;
      _bumpFrame();
      notifyListeners();
    }
  }

  /// Fetches real live flights around the current camera center.
  Future<void> refreshAroundCamera({Map<String, AircraftMeta> metaByIcao = const {}}) async {
    if (_isLoadingLive) return;
    _isLoadingLive = true;
    _liveError = null;
    notifyListeners();
    try {
      final batch = await _repository.fetchAroundPoint(
        lat: _camera.centerLat,
        lon: _camera.centerLon,
        radiusKm: 750,
        metaByIcao: metaByIcao,
      );
      _applyLiveBatch(batch);
    } catch (e) {
      _liveError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoadingLive = false;
      _bumpFrame();
      notifyListeners();
    }
  }

  void _applyLiveBatch(LiveGlobeBatch batch) {
    for (final fresh in batch.aircraft) {
      final existing = _byId[fresh.id];
      if (existing != null && existing.hasRoute) {
        _byId[fresh.id] = fresh.copyWith(
          airline: existing.airline,
          aircraftModel: existing.aircraftModel,
          typeCode: fresh.typeCode.isNotEmpty ? fresh.typeCode : existing.typeCode,
          registration: fresh.registration.isNotEmpty ? fresh.registration : existing.registration,
          originIata: existing.originIata,
          originCity: existing.originCity,
          originLat: existing.originLat,
          originLon: existing.originLon,
          destIata: existing.destIata,
          destCity: existing.destCity,
          destLat: existing.destLat,
          destLon: existing.destLon,
          hasRoute: true,
        );
      } else {
        _byId[fresh.id] = fresh;
      }
    }
    // Trim stale contacts conservatively with global spatial balance so every continent remains populated
    if (_byId.length > 5000) {
      final buckets = <int, List<GlobeAircraft>>{};
      for (final ac in _byId.values) {
        final latBin = ((ac.latitude + 90.0) / 15.0).floor().clamp(0, 11);
        final lonBin = ((ac.longitude + 180.0) / 15.0).floor().clamp(0, 23);
        (buckets[latBin * 24 + lonBin] ??= <GlobeAircraft>[]).add(ac);
      }
      for (final list in buckets.values) {
        list.sort((a, b) => b.lastContactSec.compareTo(a.lastContactSec));
      }
      final kept = <GlobeAircraft>[];
      var layer = 0;
      while (kept.length < 4200) {
        var added = false;
        for (final list in buckets.values) {
          if (layer < list.length) {
            kept.add(list[layer]);
            added = true;
            if (kept.length >= 4200) break;
          }
        }
        if (!added) break;
        layer++;
      }
      _byId
        ..clear()
        ..addEntries(kept.map((e) => MapEntry(e.id, e)));
    }
    _aircraft = List<GlobeAircraft>.unmodifiable(_byId.values);
    _activeProvider = batch.provider;
    _failoverUsed = batch.failoverUsed;
    _lastSyncedAt = batch.fetchedAt;
    if (batch.aircraft.isEmpty && _aircraft.isEmpty) {
      _liveError = 'No live flights returned right now — tap refresh to retry.';
    }
  }

  /// Fetches real aircraft metadata + real origin -> destination route on tap.
  Future<void> enrichSelected(GlobeAircraft ac) async {
    if (_enrichedIds.contains(ac.id)) return;
    _enrichedIds.add(ac.id);
    try {
      final res = await _repository.enrichFlight(ac.id, ac.callsign);
      final current = _byId[ac.id];
      if (current == null) return;
      final meta = res.meta;
      final route = res.route;
      final orig = route?.origin;
      final dest = route?.destination;
      final hasRoute = orig?.lat != null &&
          orig?.lon != null &&
          dest?.lat != null &&
          dest?.lon != null;
      final nextType = (meta?.typeCode?.trim().isNotEmpty == true)
          ? meta!.typeCode!.trim().toUpperCase()
          : current.typeCode;

      _byId[ac.id] = current.copyWith(
        registration: meta?.registration?.trim().isNotEmpty == true
            ? meta!.registration!.trim().toUpperCase()
            : current.registration,
        aircraftModel: meta?.model?.trim().isNotEmpty == true
            ? meta!.model!.trim()
            : current.aircraftModel,
        typeCode: nextType,
        airline: route?.airline?.name?.trim().isNotEmpty == true
            ? route!.airline!.name!.trim()
            : (meta?.owner?.trim().isNotEmpty == true ? meta!.owner!.trim() : current.airline),
        originIata: hasRoute ? (orig!.iata ?? orig.icao ?? '') : current.originIata,
        originCity: hasRoute ? (orig!.city ?? orig.name ?? '') : current.originCity,
        originLat: hasRoute ? orig!.lat! : current.originLat,
        originLon: hasRoute ? orig!.lon! : current.originLon,
        destIata: hasRoute ? (dest!.iata ?? dest.icao ?? '') : current.destIata,
        destCity: hasRoute ? (dest!.city ?? dest.name ?? '') : current.destCity,
        destLat: hasRoute ? dest!.lat! : current.destLat,
        destLon: hasRoute ? dest!.lon! : current.destLon,
        hasRoute: hasRoute || current.hasRoute,
        category: GlobeAircraft.classifyCategory(nextType, altitudeFt: current.altitudeFt),
      );
      _aircraft = List<GlobeAircraft>.unmodifiable(_byId.values);
      _bumpFrame();
      notifyListeners();
    } catch (_) {
      _enrichedIds.remove(ac.id);
    }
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
    } else {
      enrichSelected(ac);
      if (recenter) {
        animateTo(ac.latitude, ac.longitude, zoom: _camera.zoom < 1.35 ? 1.55 : _camera.zoom);
      }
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

  /// Advances globe inertia, camera transitions, and smooth dead-reckoning of
  /// real airborne aircraft between live API refreshes without rebuilding widgets.
  void tick(double dtSeconds) {
    if (!_appActive) return;
    final dt = dtSeconds.clamp(0.0, 0.05);
    bool dirty = false;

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

    if (!_isPaused) {
      _animPhase = (_animPhase + dt * 0.14) % 1.0;

      // Dead-reckon real airborne aircraft smoothly forward along true heading & ground speed.
      if (_aircraft.isNotEmpty) {
        final nextList = List<GlobeAircraft>.of(_aircraft, growable: false);
        for (int i = 0; i < nextList.length; i++) {
          final ac = nextList[i];
          if (ac.onGround || ac.groundSpeedKts < 40) continue;
          final speedDegPerSec = (ac.groundSpeedKts * 0.514444) / 111320.0;
          final brngRad = ac.headingDeg * math.pi / 180.0;
          final cosLat = math.cos(ac.latitude * math.pi / 180.0).clamp(0.18, 1.0);
          final dLat = math.cos(brngRad) * speedDegPerSec * dt;
          final dLon = math.sin(brngRad) * speedDegPerSec * dt / cosLat;
          final moved = ac.copyWith(
            latitude: (ac.latitude + dLat).clamp(-85.0, 85.0),
            longitude: _wrapLon(ac.longitude + dLon),
          );
          nextList[i] = moved;
          _byId[moved.id] = moved;
        }
        _aircraft = nextList;
      }

      if (_followSelected && _selectedAircraftId != null) {
        final sel = _byId[_selectedAircraftId!];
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
