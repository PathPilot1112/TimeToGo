import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart' hide Path;
import '../../core/rendering/frame_timings_monitor.dart';
import '../../core/rendering/globe_renderer.dart';
import '../../core/rendering/native_earth_globe_painter.dart';
import '../../models/globe_aircraft.dart';
import '../../models/models.dart';
import '../../services/aircraft_lookup_service.dart';
import '../../services/opensky_service.dart';
import '../../utils/aircraft_shapes.dart';
import '../../utils/geo_utils.dart';
import '../flights/test_flights_repository.dart' show kGlobeAirports;
import 'aircraft_3d_preview.dart';
import 'globe_controller.dart';
import 'native_filament_demo_screen.dart';

/// High-performance native Flutter 3D Earth Globe linked to real live flights.
///
/// Features:
///   - Real live flights from OpenSky -> Flightradar24 -> ADSB.lol -> adsb.fi -> adsb.one
///   - 3D altitude lift, ground shadows, altitude drop-lines & heading vectors
///   - Category-accurate silhouettes (A380/747 quad, wide-twin, narrow, prop, heli, fighter)
///   - Real fetched great-circle origin -> destination route arcs on selection
///   - Interactive drag-to-orbit 3D aircraft model preview inside the flight sheet
///   - Clickable 3D-modeled mega-hub pins linking directly into Airports3DScreen
class GlobeScreen extends StatefulWidget {
  final OpenSkyService openSky;
  final AircraftLookupService lookupService;
  final List<AircraftState> liveStates;
  final Map<String, AircraftMeta> metaByIcao;
  final void Function(String icao24, LatLng pos) onOpenOnRadar;
  final void Function(String airportIcao) onOpen3DAirport;

  const GlobeScreen({
    super.key,
    required this.openSky,
    required this.lookupService,
    required this.liveStates,
    required this.metaByIcao,
    required this.onOpenOnRadar,
    required this.onOpen3DAirport,
  });

  @override
  State<GlobeScreen> createState() => _GlobeScreenState();
}

class _GlobeScreenState extends State<GlobeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final GlobeController _controller;
  late final Ticker _ticker;
  late final NativeEarthGlobePainter _painter;
  Timer? _livePollTimer;
  Duration? _lastElapsed;
  Size _viewportSize = Size.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = GlobeController(
      openSky: widget.openSky,
      lookupService: widget.lookupService,
    );
    _painter = NativeEarthGlobePainter(
      camera: _controller.camera,
      aircraft: _controller.aircraft,
      airports: _controller.airports,
      selectedAircraftId: _controller.selectedAircraftId,
      showRoutes: _controller.showRoutes,
      showClouds: _controller.showClouds,
      animPhase: _controller.animPhase,
      cameraGetter: () => _controller.camera,
      aircraftGetter: () => _controller.aircraft,
      selectedIdGetter: () => _controller.selectedAircraftId,
      showRoutesGetter: () => _controller.showRoutes,
      showCloudsGetter: () => _controller.showClouds,
      animPhaseGetter: () => _controller.animPhase,
      repaint: _controller.frameNotifier,
    );

    // Immediately show any real live flights already loaded in Radar, then expand globally.
    _controller.mergeExternalLiveStates(
      widget.liveStates,
      metaByIcao: widget.metaByIcao,
    );
    _controller.refreshGlobal(metaByIcao: widget.metaByIcao);

    // Keep global live flights fresh every 25s while the Globe screen is active.
    _livePollTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (_controller.isAnimating) {
        _controller.refreshGlobal(metaByIcao: widget.metaByIcao);
      }
    });

    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didUpdateWidget(covariant GlobeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.liveStates, widget.liveStates)) {
      _controller.mergeExternalLiveStates(
        widget.liveStates,
        metaByIcao: widget.metaByIcao,
      );
    }
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    if (prev == null) return;
    final dt = (elapsed - prev).inMicroseconds / 1000000.0;
    _controller.tick(dt);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    _controller.setAppActive(active);
    if (active) {
      _lastElapsed = null;
      if (!_ticker.isActive) _ticker.start();
    } else {
      if (_ticker.isActive) _ticker.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _livePollTimer?.cancel();
    _ticker.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleTapUp(TapUpDetails details) {
    if (_viewportSize.isEmpty) return;
    final proj = GlobeProjection(size: _viewportSize, camera: _controller.camera);

    final hitAc = proj.pickAircraftAt(
      details.localPosition,
      _controller.aircraft,
      hitRadius: 28.0,
    );
    if (hitAc != null) {
      _controller.selectAircraft(hitAc, recenter: false);
      _showAircraftBottomSheet(hitAc.id);
      return;
    }

    final hitAirport = proj.pickAirportAt(
      details.localPosition,
      _controller.airports,
      hitRadius: 24.0,
    );
    if (hitAirport != null && hitAirport.icao3d != null) {
      _showAirport3DSheet(hitAirport);
      return;
    }

    _controller.selectAircraft(null);
  }

  GlobeAirportPin? _findNearest3DAirport(double lat, double lon) {
    GlobeAirportPin? best;
    double bestKm = double.infinity;
    for (final ap in kGlobeAirports) {
      if (!ap.has3DModel) continue;
      final d = haversineKm(lat, lon, ap.latitude, ap.longitude);
      if (d < bestKm) {
        bestKm = d;
        best = ap;
      }
    }
    return best;
  }

  void _showAirport3DSheet(GlobeAirportPin ap) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF06B6D4).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF22D3EE)),
                    ),
                    child: Text(
                      '${ap.iata} 3D',
                      style: const TextStyle(
                        color: Color(0xFF67E8F9),
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ap.name,
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          '${ap.icao3d} • Detailed 3D terminals, runways & live traffic',
                          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        widget.onOpen3DAirport(ap.icao3d!);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0EA5E9),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.view_in_ar, size: 18),
                      label: const Text('Open 3D Airport'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _controller.animateTo(ap.latitude, ap.longitude, zoom: 1.9);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE2E8F0),
                      side: const BorderSide(color: Color(0xFF475569)),
                    ),
                    icon: const Icon(Icons.center_focus_strong, size: 18),
                    label: const Text('Focus'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAircraftBottomSheet(String aircraftId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return ListenableBuilder(
          listenable: Listenable.merge([_controller, _controller.frameNotifier]),
          builder: (_, __) {
            final ac = _controller.aircraft.where((a) => a.id == aircraftId).firstOrNull;
            if (ac == null) {
              return const SafeArea(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Flight no longer active in live feed.', style: TextStyle(color: Colors.white)),
                ),
              );
            }
            final nearest3D = _findNearest3DAirport(ac.latitude, ac.longitude);

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFF475569),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0EA5E9).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: const Color(0xFF38BDF8).withValues(alpha: 0.45),
                            ),
                          ),
                          child: Center(
                            child: AircraftSilhouette(
                              category: classifyAircraft(
                                typeCode: ac.typeCode,
                                callsign: ac.callsign,
                                baroAltitude: ac.altitudeFt * 0.3048,
                                onGround: ac.onGround,
                              ),
                              color: const Color(0xFF38BDF8),
                              size: 26,
                            ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    ac.callsign,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  if (ac.typeCode.isNotEmpty) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF334155),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        ac.typeCode,
                                        style: const TextStyle(
                                          color: Color(0xFFE2E8F0),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                ac.registration.isNotEmpty
                                    ? '${ac.airline} • ${ac.registration}'
                                    : ac.airline,
                                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFF34D399).withValues(alpha: 0.55),
                            ),
                          ),
                          child: Text(
                            'LIVE • ${ac.provider.toUpperCase()}',
                            style: const TextStyle(
                              color: Color(0xFF6EE7B7),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Interactive 3D aircraft model preview matching real aircraft type
                    Aircraft3DPreview(
                      typeCode: ac.typeCode,
                      altitudeFt: ac.altitudeFt,
                      label: ac.aircraftModel,
                    ),
                    const SizedBox(height: 11),

                    // Real fetched route card (only shows origin/destination when returned by API)
                    if (ac.hasRoute)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ac.originIata,
                                    style: const TextStyle(
                                      color: Color(0xFF34D399),
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    ac.originCity,
                                    style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.flight_takeoff, color: Color(0xFF38BDF8), size: 20),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    ac.destIata,
                                    style: const TextStyle(
                                      color: Color(0xFFFBBF24),
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    ac.destCity,
                                    style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                    Row(
                      children: [
                        _TelemetryTile(
                          label: ac.onGround ? 'STATUS' : 'ALTITUDE',
                          value: ac.onGround ? 'On Ground' : '${ac.altitudeFt.round()} ft',
                        ),
                        const SizedBox(width: 8),
                        _TelemetryTile(label: 'SPEED', value: '${ac.groundSpeedKts.round()} kts'),
                        const SizedBox(width: 8),
                        _TelemetryTile(
                          label: 'HEADING',
                          value: '${ac.headingDeg.round().toString().padLeft(3, '0')}°',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _TelemetryTile(
                          label: 'VERT SPEED',
                          value: '${ac.verticalSpeedFpm >= 0 ? '+' : ''}${ac.verticalSpeedFpm.round()} fpm',
                        ),
                        const SizedBox(width: 8),
                        _TelemetryTile(label: 'SQUAWK', value: ac.squawk.isNotEmpty ? ac.squawk : '----'),
                        const SizedBox(width: 8),
                        _TelemetryTile(
                          label: 'ICAO24',
                          value: ac.id.toUpperCase(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _controller.toggleFollowSelected,
                            style: FilledButton.styleFrom(
                              backgroundColor: _controller.followSelected
                                  ? const Color(0xFF0EA5E9)
                                  : const Color(0xFF1E293B),
                              foregroundColor: Colors.white,
                            ),
                            icon: Icon(
                              _controller.followSelected ? Icons.gps_fixed : Icons.my_location,
                              size: 16,
                            ),
                            label: Text(_controller.followSelected ? 'Following' : 'Follow', style: const TextStyle(fontSize: 12.5)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              widget.onOpenOnRadar(ac.id, LatLng(ac.latitude, ac.longitude));
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFE2E8F0),
                              side: const BorderSide(color: Color(0xFF475569)),
                            ),
                            icon: const Icon(Icons.radar, size: 16),
                            label: const Text('Radar', style: TextStyle(fontSize: 12.5)),
                          ),
                        ),
                        if (nearest3D?.icao3d != null) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(sheetCtx).pop();
                                widget.onOpen3DAirport(nearest3D!.icao3d!);
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF67E8F9),
                                side: const BorderSide(color: Color(0xFF0891B2)),
                              ),
                              icon: const Icon(Icons.view_in_ar, size: 16),
                              label: Text('${nearest3D!.iata} 3D', style: const TextStyle(fontSize: 12.5)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showEngineEvaluationSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Globe Engine Evaluation (Zero WebView)',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ...GlobeEngineMetadata.evaluated.map(
                (meta) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: meta.activeInPhase1
                        ? const Color(0xFF0EA5E9).withValues(alpha: 0.16)
                        : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: meta.activeInPhase1
                          ? const Color(0xFF38BDF8)
                          : const Color(0xFF334155),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              meta.displayName,
                              style: TextStyle(
                                color: meta.activeInPhase1 ? const Color(0xFF7DD3FC) : Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (meta.activeInPhase1)
                            const Icon(Icons.check_circle, color: Color(0xFF38BDF8), size: 16),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        meta.summary,
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF020408),
      child: LayoutBuilder(
        builder: (context, constraints) {
          _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: _handleTapUp,
                  onDoubleTap: _controller.focusOnIndia,
                  onScaleStart: _controller.onScaleStart,
                  onScaleUpdate: (d) => _controller.onScaleUpdate(d, _viewportSize),
                  onScaleEnd: _controller.onScaleEnd,
                  child: CustomPaint(
                    painter: _painter,
                    isComplex: true,
                    willChange: true,
                  ),
                ),
              ),

              // Live status header rebuilt only when discrete live metadata changes
              Positioned(
                top: 12,
                left: 14,
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (_, __) {
                    final stamp = _controller.lastSyncedAt != null
                        ? DateFormat('HH:mm:ss').format(_controller.lastSyncedAt!)
                        : 'syncing…';
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.84),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF334155)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _controller.isLoadingLive
                                      ? const Color(0xFFFBBF24)
                                      : (_controller.aircraft.isNotEmpty
                                          ? const Color(0xFF34D399)
                                          : const Color(0xFFF87171)),
                                ),
                              ),
                              const SizedBox(width: 7),
                              const Text(
                                '3D Live Globe',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_controller.aircraft.length} live flights • ${_controller.activeProvider}${_controller.failoverUsed ? " (backup)" : ""} • $stamp',
                            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10.5),
                          ),
                          if (_controller.liveError != null && _controller.aircraft.isEmpty)
                            Text(
                              _controller.liveError!,
                              style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 10),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Compact right-side controls
              Positioned(
                top: 12,
                right: 14,
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (_, __) => Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _ControlButton(
                        icon: Icons.public,
                        tooltip: 'Focus India',
                        onTap: _controller.focusOnIndia,
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: _controller.isLoadingLive ? Icons.hourglass_top : Icons.refresh,
                        tooltip: 'Refresh global live flights',
                        active: _controller.isLoadingLive,
                        onTap: () => _controller.refreshGlobal(metaByIcao: widget.metaByIcao),
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: Icons.radar,
                        tooltip: 'Fetch live flights here',
                        onTap: () => _controller.refreshAroundCamera(metaByIcao: widget.metaByIcao),
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: _controller.isPaused ? Icons.play_arrow : Icons.pause,
                        tooltip: _controller.isPaused ? 'Resume motion' : 'Pause motion',
                        active: !_controller.isPaused,
                        onTap: _controller.togglePaused,
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: Icons.alt_route,
                        tooltip: 'Great-circle routes',
                        active: _controller.showRoutes,
                        onTap: _controller.toggleRoutes,
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: Icons.cloud_outlined,
                        tooltip: 'Clouds',
                        active: _controller.showClouds,
                        onTap: _controller.toggleClouds,
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: Icons.speed,
                        tooltip: 'Profile timings overlay',
                        active: _controller.showBenchmark,
                        onTap: _controller.toggleBenchmark,
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: Icons.layers_outlined,
                        tooltip: 'Engine evaluation',
                        onTap: _showEngineEvaluationSheet,
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: Icons.view_in_ar_outlined,
                        tooltip: 'Native Filament C++ 3D',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => NativeFilamentDemoScreen(
                                liveAircraft: _controller.aircraft,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom-left real FrameTimings overlay
              Positioned(
                left: 14,
                bottom: 14,
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (_, __) {
                    if (!_controller.showBenchmark) return const SizedBox.shrink();
                    return ValueListenableBuilder<FrameBenchmarkSnapshot>(
                      valueListenable: _controller.timingsMonitor.snapshot,
                      builder: (_, snap, __) => _BenchmarkCard(snapshot: snap),
                    );
                  },
                ),
              ),

              // Zoom +/- controls at bottom-right
              Positioned(
                right: 14,
                bottom: 14,
                child: Column(
                  children: [
                    _ControlButton(
                      icon: Icons.add,
                      tooltip: 'Zoom in',
                      onTap: () => _controller.zoomByFactor(1.22),
                    ),
                    const SizedBox(height: 8),
                    _ControlButton(
                      icon: Icons.remove,
                      tooltip: 'Zoom out',
                      onTap: () => _controller.zoomByFactor(0.82),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  const _ControlButton({
    required this.icon,
    required this.tooltip,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? const Color(0xFF0EA5E9).withValues(alpha: 0.28)
            : const Color(0xFF0F172A).withValues(alpha: 0.80),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(
            color: active ? const Color(0xFF38BDF8) : const Color(0xFF334155),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              icon,
              size: 20,
              color: active ? const Color(0xFF7DD3FC) : const Color(0xFFE2E8F0),
            ),
          ),
        ),
      ),
    );
  }
}

class _TelemetryTile extends StatelessWidget {
  final String label;
  final String value;

  const _TelemetryTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _BenchmarkCard extends StatelessWidget {
  final FrameBenchmarkSnapshot snapshot;

  const _BenchmarkCard({required this.snapshot});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'LIVE FRAME TIMINGS',
            style: TextStyle(
              color: Color(0xFF38BDF8),
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 4),
          if (!snapshot.hasMeasurements)
            const Text(
              'Waiting for device frames…\nRun in --profile mode to measure.',
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
            )
          else ...[
            Text(
              'FPS ${snapshot.fps.toStringAsFixed(1)}  •  Frames ${snapshot.totalFrames}  •  >16.6ms ${snapshot.jankFrames16ms}',
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
            ),
            Text(
              'Build ${snapshot.avgBuildMs.toStringAsFixed(1)}ms (p95 ${snapshot.p95BuildMs.toStringAsFixed(1)})  •  Raster ${snapshot.avgRasterMs.toStringAsFixed(1)}ms (p95 ${snapshot.p95RasterMs.toStringAsFixed(1)})',
              style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 10.5),
            ),
            if (snapshot.rssMemoryMb != null)
              Text(
                'RSS Memory ${snapshot.rssMemoryMb!.toStringAsFixed(1)} MB',
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10.5),
              ),
          ],
        ],
      ),
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
