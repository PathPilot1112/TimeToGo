import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' hide Path;
import '../core/rendering/mesh_3d_engine.dart';
import '../data/top_airports_3d.dart';
import '../models/models.dart';
import '../services/opensky_service.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../utils/geo_utils.dart';

class Airports3DScreen extends StatefulWidget {
  final List<AircraftState> states;
  final OpenSkyService openSky;
  final WeatherService weatherService;
  final VoidCallback onRefresh;
  final void Function(LatLng center, double zoom) onOpenRadar;
  final String? initialAirportIcao;

  const Airports3DScreen({
    super.key,
    required this.states,
    required this.openSky,
    required this.weatherService,
    required this.onRefresh,
    required this.onOpenRadar,
    this.initialAirportIcao,
  });

  @override
  State<Airports3DScreen> createState() => _Airports3DScreenState();
}

class _Airports3DScreenState extends State<Airports3DScreen>
    with SingleTickerProviderStateMixin {
  TopAirport3D _airport = kTopAirports3D[5]; // London Heathrow
  WeatherCurrent? _weather;
  String? _selectedIcao;
  double _yaw = -0.52;
  double _pitch = 0.50;
  double _zoom = 1.65;
  double _baseZoom = 1.65;
  String _preset = 'overview';
  int _boardTab = 0; // 0 = Live, 1 = Departures, 2 = Arrivals
  bool _boardLoading = false;
  List<OpenSkyFlight> _depBoard = const [];
  List<OpenSkyFlight> _arrBoard = const [];
  late final AnimationController _radarAnim;

  @override
  void initState() {
    super.initState();
    final target = widget.initialAirportIcao?.toUpperCase();
    if (target != null && target.isNotEmpty) {
      for (final a in kTopAirports3D) {
        if (a.icao.toUpperCase() == target || a.iata.toUpperCase() == target) {
          _airport = a;
          break;
        }
      }
    }
    _radarAnim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _loadAirportData();
  }

  @override
  void didUpdateWidget(covariant Airports3DScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.initialAirportIcao?.toUpperCase();
    if (next != null && next.isNotEmpty && next != oldWidget.initialAirportIcao?.toUpperCase()) {
      for (final a in kTopAirports3D) {
        if (a.icao.toUpperCase() == next || a.iata.toUpperCase() == next) {
          setState(() => _airport = a);
          _loadAirportData();
          break;
        }
      }
    }
  }

  @override
  void dispose() {
    _radarAnim.dispose();
    super.dispose();
  }

  Future<void> _loadAirportData() async {
    _loadWeather();
    _loadBoards();
  }

  Future<void> _loadWeather() async {
    final w = await widget.weatherService.fetchCurrent(_airport.lat, _airport.lon);
    if (mounted) setState(() => _weather = w);
  }

  Future<void> _loadBoards() async {
    setState(() => _boardLoading = true);
    try {
      final results = await Future.wait([
        widget.openSky
            .fetchAirportFlights(
              airportIcao: _airport.icao,
              arrivals: false,
              lat: _airport.lat,
              lon: _airport.lon,
              nearbyStates: widget.states,
            )
            .catchError((_) => <OpenSkyFlight>[]),
        widget.openSky
            .fetchAirportFlights(
              airportIcao: _airport.icao,
              arrivals: true,
              lat: _airport.lat,
              lon: _airport.lon,
              nearbyStates: widget.states,
            )
            .catchError((_) => <OpenSkyFlight>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _depBoard = results[0].take(20).toList();
        _arrBoard = results[1].take(20).toList();
      });
    } finally {
      if (mounted) setState(() => _boardLoading = false);
    }
  }

  void _applyPreset(String id) {
    setState(() {
      _preset = id;
      switch (id) {
        case 'gates':
          _yaw = -0.22;
          _pitch = 0.36;
          _zoom = 2.45;
          break;
        case 'tower':
          _yaw = 0.72;
          _pitch = 0.40;
          _zoom = 1.95;
          break;
        case 'approach':
          _yaw = -1.35;
          _pitch = 0.32;
          _zoom = 1.6;
          break;
        case 'top':
          _yaw = 0.0;
          _pitch = 1.38;
          _zoom = 1.15;
          break;
        default:
          _yaw = -0.52;
          _pitch = 0.50;
          _zoom = 1.65;
      }
    });
  }

  void _openModelInspector({String initialType = 'A359'}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF23272E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _AircraftModelInspectorSheet(initialType: initialType),
    );
  }

  List<AircraftState> _nearbyFlights() {
    final list = widget.states
        .where((s) => s.latitude != null && s.longitude != null)
        .map((s) {
          final d = haversineKm(_airport.lat, _airport.lon, s.latitude!, s.longitude!);
          return (s: s, d: d);
        })
        .where((e) => e.d <= 85)
        .toList()
      ..sort((a, b) => a.d.compareTo(b.d));
    return list.take(22).map((e) => e.s).toList();
  }

  String _flightPhase(AircraftState s) {
    if (s.onGround) return 'GND';
    final vr = s.verticalRate ?? 0;
    final alt = s.baroAltitude ?? 0;
    if (vr > 1.8 && alt < 6500) return 'DEP';
    if (vr < -1.8 && alt < 6500) return 'ARR';
    return 'AIR';
  }

  @override
  Widget build(BuildContext context) {
    final nearby = _nearbyFlights();
    final selected = nearby.cast<AircraftState?>().firstWhere(
          (s) => s!.icao24 == _selectedIcao,
          orElse: () => null,
        );

    return Scaffold(
      backgroundColor: const Color(0xFF2B3038),
      body: Column(
        children: [
          // Top Airport Selector Strip (Neutral Grey)
          Container(
            color: const Color(0xFF23272E),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.view_in_ar, color: Color(0xFFE5E7EB), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_airport.iata} · ${_airport.city} 3D Airfield',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${_airport.landmarkTag} · ${_airport.runwaysLabel}',
                            style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (_weather != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF374151),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: const Color(0xFF6B7280)),
                        ),
                        child: Text(
                          '${_weather!.temperatureC.round()}°C · ${_weather!.windSpeedKn.round()}kt',
                          style: monoStyle(fontSize: 10.5, color: Colors.white),
                        ),
                      ),
                    IconButton(
                      onPressed: () => _openModelInspector(
                        initialType: selected?.typeCode ??
                            (_airport.parkedFleet.isNotEmpty ? _airport.parkedFleet.first.typeCode : 'A359'),
                      ),
                      tooltip: 'Inspect 3D Aircraft Models',
                      icon: const Icon(Icons.airplanemode_active, color: Color(0xFFE5E7EB), size: 20),
                    ),
                    IconButton(
                      onPressed: () {
                        widget.onOpenRadar(LatLng(_airport.lat, _airport.lon), 11.5);
                      },
                      tooltip: 'Open on Live Radar',
                      icon: const Icon(Icons.radar, color: Color(0xFFE5E7EB), size: 20),
                    ),
                    IconButton(
                      onPressed: () {
                        widget.onRefresh();
                        _loadAirportData();
                      },
                      tooltip: 'Refresh traffic & schedules',
                      icon: const Icon(Icons.refresh, color: Color(0xFFE5E7EB), size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: kTopAirports3D.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) {
                      final a = kTopAirports3D[i];
                      final active = a.icao == _airport.icao;
                      return ChoiceChip(
                        label: Text(
                          '${a.iata} · ${a.city}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: active ? const Color(0xFF111827) : const Color(0xFFE5E7EB),
                          ),
                        ),
                        selected: active,
                        selectedColor: const Color(0xFFE5E7EB),
                        backgroundColor: const Color(0xFF374151),
                        checkmarkColor: const Color(0xFF111827),
                        side: BorderSide(color: active ? Colors.white : const Color(0xFF6B7280)),
                        onSelected: (_) {
                          setState(() {
                            _airport = a;
                            _selectedIcao = null;
                            _weather = null;
                          });
                          _loadAirportData();
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // Interactive 3D Viewport
          Expanded(
            flex: 6,
            child: Stack(
              children: [
                GestureDetector(
                  onScaleStart: (_) {
                    _baseZoom = _zoom;
                  },
                  onScaleUpdate: (details) {
                    setState(() {
                      if (details.pointerCount >= 2) {
                        _zoom = (_baseZoom * details.scale).clamp(0.65, 3.2);
                      } else {
                        _yaw += details.focalPointDelta.dx * 0.009;
                        _pitch = (_pitch - details.focalPointDelta.dy * 0.007).clamp(0.24, 1.42);
                      }
                    });
                  },
                  child: AnimatedBuilder(
                    animation: _radarAnim,
                    builder: (_, __) => CustomPaint(
                      size: Size.infinite,
                      painter: _Airport3DPainter(
                        airport: _airport,
                        flights: nearby,
                        selectedIcao: _selectedIcao,
                        yaw: _yaw,
                        pitch: _pitch,
                        zoom: _zoom,
                        radarAngle: _radarAnim.value * math.pi * 2,
                      ),
                    ),
                  ),
                ),

                // Top-left live status badge
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF23272E).withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${nearby.length} Live · ${_depBoard.length} DEP · ${_arrBoard.length} ARR',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '↗ Takeoff  ·  ↘ Landing  ·  ${_airport.parkedFleet.length} Hub Gates',
                          style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),

                // Camera Presets Bottom Dock
                Positioned(
                  bottom: 10,
                  left: 10,
                  right: 10,
                  child: Center(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF23272E).withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final p in const [
                              ('overview', 'Overview', Icons.public),
                              ('gates', 'Gates', Icons.flight),
                              ('tower', 'Tower', Icons.cell_tower),
                              ('approach', 'Approach', Icons.visibility),
                              ('top', 'Top', Icons.layers),
                            ])
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => _applyPreset(p.$1),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: _preset == p.$1 ? const Color(0xFFE5E7EB) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          p.$3,
                                          size: 13.5,
                                          color: _preset == p.$1 ? const Color(0xFF111827) : Colors.white,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          p.$2,
                                          style: TextStyle(
                                            color: _preset == p.$1 ? const Color(0xFF111827) : Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Selected Aircraft Card
                if (selected != null)
                  Positioned(
                    top: 62,
                    left: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF23272E).withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.8)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _flightPhase(selected) == 'DEP'
                                ? Icons.flight_takeoff
                                : _flightPhase(selected) == 'ARR'
                                    ? Icons.flight_land
                                    : Icons.flight,
                            color: Colors.amberAccent,
                            size: 19,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_flightPhase(selected)} · ${selected.displayName} · ${selected.typeCode ?? selected.icao24.toUpperCase()}',
                                  style: monoStyle(fontSize: 12, color: Colors.white),
                                ),
                                Text(
                                  '${formatFeet(selected.baroAltitude)} · ${msToKnots(selected.velocity) ?? '—'} kts · ${selected.onGround ? 'On Ground' : 'Airborne'}',
                                  style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 10.5),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => _selectedIcao = null),
                            icon: const Icon(Icons.close, color: Colors.white70, size: 17),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Live / Departures / Arrivals Schedule Boards
          Expanded(
            flex: 3,
            child: Container(
              color: const Color(0xFF23272E),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Row(
                      children: [
                        for (final tab in [
                          (0, 'Live (${nearby.length})', Icons.radar),
                          (1, 'Departures (${_depBoard.length})', Icons.flight_takeoff),
                          (2, 'Arrivals (${_arrBoard.length})', Icons.flight_land),
                        ])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => setState(() => _boardTab = tab.$1),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 7),
                                  decoration: BoxDecoration(
                                    color: _boardTab == tab.$1 ? const Color(0xFFE5E7EB) : const Color(0xFF374151),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFF6B7280)),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        tab.$3,
                                        size: 13,
                                        color: _boardTab == tab.$1 ? const Color(0xFF111827) : Colors.white,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          tab.$2,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: _boardTab == tab.$1 ? const Color(0xFF111827) : Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _boardTab == 0
                        ? _buildLiveList(nearby)
                        : _boardLoading
                            ? const Center(
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70),
                                ),
                              )
                            : _buildScheduleList(_boardTab == 1 ? _depBoard : _arrBoard, isArrival: _boardTab == 2),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveList(List<AircraftState> nearby) {
    if (nearby.isEmpty) {
      return const Center(
        child: Text(
          'Drag to orbit · Pinch to zoom · Live aircraft appear when in range.',
          style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 11.5),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
      itemCount: nearby.length,
      separatorBuilder: (_, __) => const SizedBox(height: 5),
      itemBuilder: (_, i) {
        final fl = nearby[i];
        final isSel = fl.icao24 == _selectedIcao;
        final phase = _flightPhase(fl);
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _selectedIcao = fl.icao24),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSel ? const Color(0xFF4B5563) : const Color(0xFF2D333C),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isSel ? Colors.amberAccent : const Color(0xFF4B5563)),
            ),
            child: Row(
              children: [
                Icon(
                  phase == 'DEP'
                      ? Icons.flight_takeoff
                      : phase == 'ARR'
                          ? Icons.flight_land
                          : Icons.flight,
                  size: 16,
                  color: phase == 'DEP'
                      ? const Color(0xFF6EE7B7)
                      : phase == 'ARR'
                          ? const Color(0xFFFDBA74)
                          : const Color(0xFFE5E7EB),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${fl.displayName} ${fl.typeCode != null ? '· ${fl.typeCode}' : ''}',
                    style: monoStyle(fontSize: 12, color: Colors.white),
                  ),
                ),
                Text(
                  '$phase · ${formatFeet(fl.baroAltitude)} · ${fl.onGround ? 'GND' : '${msToKnots(fl.velocity) ?? '—'}kt'}',
                  style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 10.5),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildScheduleList(List<OpenSkyFlight> list, {required bool isArrival}) {
    if (list.isEmpty) {
      return Center(
        child: Text(
          isArrival
              ? 'No active arrivals detected around ${_airport.iata}.'
              : 'No active departures detected around ${_airport.iata}.',
          style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 11.5),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 5),
      itemBuilder: (_, i) {
        final fl = list[i];
        final isSel = fl.icao24 == _selectedIcao;
        final ts = isArrival ? fl.lastSeen : fl.firstSeen;
        final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000, isUtc: true);
        final hhmm = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}Z';
        final routeStr = (fl.estDepartureAirport != null || fl.estArrivalAirport != null)
            ? '${fl.estDepartureAirport ?? '—'} → ${fl.estArrivalAirport ?? '—'}'
            : (fl.isLive ? 'LIVE RADAR' : '— → —');
        final details = <String>[
          routeStr,
          if (fl.typeCode != null && fl.typeCode!.isNotEmpty) fl.typeCode!,
          if (fl.altitudeFt != null) '${fl.altitudeFt}ft',
          if (fl.speedKts != null) '${fl.speedKts}kt',
        ].join(' · ');

        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _selectedIcao = fl.icao24),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSel ? const Color(0xFF4B5563) : const Color(0xFF2D333C),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isSel ? Colors.amberAccent : const Color(0xFF4B5563)),
            ),
            child: Row(
              children: [
                Icon(
                  isArrival ? Icons.flight_land : Icons.flight_takeoff,
                  size: 16,
                  color: isArrival ? const Color(0xFFFDBA74) : const Color(0xFF6EE7B7),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            (fl.callsign?.trim().isNotEmpty ?? false)
                                ? fl.callsign!.trim()
                                : fl.icao24.toUpperCase(),
                            style: monoStyle(fontSize: 12, color: Colors.white),
                          ),
                          if (fl.statusLabel != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: fl.isLive
                                    ? const Color(0xFF065F46)
                                    : const Color(0xFF374151),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                fl.statusLabel!,
                                style: const TextStyle(
                                  color: Color(0xFFECFDF5),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        details,
                        style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 10.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  fl.isLive ? 'LIVE' : hhmm,
                  style: monoStyle(
                    fontSize: 10.5,
                    color: fl.isLive ? const Color(0xFF6EE7B7) : const Color(0xFFE5E7EB),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Airport3DPainter extends CustomPainter {
  final TopAirport3D airport;
  final List<AircraftState> flights;
  final String? selectedIcao;
  final double yaw;
  final double pitch;
  final double zoom;
  final double radarAngle;

  static final Map<String, _StaticAirportCacheEntry> _staticCache = {};

  _Airport3DPainter({
    required this.airport,
    required this.flights,
    required this.selectedIcao,
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.radarAngle,
  });

  Offset _project(double x, double y, double z, Size size, double scale) {
    final cy = math.cos(yaw);
    final sy = math.sin(yaw);
    final cp = math.cos(pitch);
    final sp = math.sin(pitch);

    final rx = x * cy - z * sy;
    final rz = x * sy + z * cy;
    final ry = y * cp - rz * sp;
    final depth = y * sp + rz * cp + 110.0;
    final persp = 95.0 / depth.clamp(25.0, 260.0);

    return Offset(
      size.width / 2 + rx * scale * persp,
      size.height / 2 - ry * scale * persp + 18,
    );
  }

  void _drawPoly(Canvas canvas, List<Offset> pts, Paint fill, [Paint? stroke]) {
    if (pts.length < 3) return;
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      p.lineTo(pts[i].dx, pts[i].dy);
    }
    p.close();
    canvas.drawPath(p, fill);
    if (stroke != null) canvas.drawPath(p, stroke);
  }

  Offset _rotPt(double cx, double cy, double cz, double lx, double lz, double rotY, Size size, double scale) {
    final c = math.cos(rotY);
    final s = math.sin(rotY);
    final wx = cx + lx * c + lz * s;
    final wz = cz - lx * s + lz * c;
    return _project(wx, cy, wz, size, scale);
  }

  void _drawRotApron(
    Canvas canvas,
    Size size,
    double scale,
    double cx,
    double cz,
    double w,
    double d, {
    double rotY = 0,
    Color color = const Color(0xFF6B7280),
  }) {
    final hw = w / 2;
    final hd = d / 2;
    _drawPoly(
      canvas,
      [
        _rotPt(cx, 0.03, cz, -hw, -hd, rotY, size, scale),
        _rotPt(cx, 0.03, cz, hw, -hd, rotY, size, scale),
        _rotPt(cx, 0.03, cz, hw, hd, rotY, size, scale),
        _rotPt(cx, 0.03, cz, -hw, hd, rotY, size, scale),
      ],
      Paint()..color = color,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
  }

  void _drawTerminalLabel(
    Canvas canvas,
    Size size,
    double scale,
    double x,
    double y,
    double z,
    String text, {
    double rotY = 0,
  }) {
    final pos = rotY == 0 ? _project(x, y, z, size, scale) : _rotPt(0, y, 0, x, z, rotY, size, scale);
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 8.0,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: pos, width: tp.width + 7, height: tp.height + 3),
      const Radius.circular(5),
    );
    canvas.drawRRect(rect, Paint()..color = const Color(0xFF1F242B).withValues(alpha: 0.86));
    canvas.drawRRect(
      rect,
      Paint()
        ..color = const Color(0xFFE5E7EB).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  static _StaticAirportCacheEntry _getOrBuildStatic(TopAirport3D airport) {
    final existing = _staticCache[airport.icao];
    if (existing != null) return existing;
    if (_staticCache.length > 16) {
      _staticCache.remove(_staticCache.keys.first);
    }

    final mesh = Mesh3D();
    final labels = <_TerminalLabelSpec>[];
    final aprons = <_ApronSpec>[];
    final fleet = airport.parkedFleet;

    const cTop = Color(0xFFE2E8F0);
    const cSide = Color(0xFF94A3B8);
    const cGlass = Color(0xFF334155);
    const cDark = Color(0xFF1F242B);
    const cRoofTrim = Color(0xFFCBD5E1);
    const cBridge = Color(0xFFE2E8F0);

    void addTerminalBox(
      double cx,
      double cz,
      double w,
      double h,
      double d, {
      Color top = cTop,
      Color side = cSide,
      Color front = cGlass,
      double rotY = 0,
      bool arched = false,
    }) {
      mesh.addBox(cx, h * 0.5, cz, w, h, d, top, topColor: top, sideColor: side, frontColor: front, rotY: rotY);
      // Recessed roof penthouse/curb trim for real depth
      if (w > 2.2 && d > 1.6 && h > 1.3) {
        mesh.addBox(
          cx,
          h + 0.08,
          cz,
          w * 0.90,
          0.16,
          d * 0.86,
          cRoofTrim,
          topColor: top,
          sideColor: side,
          frontColor: side,
          rotY: rotY,
        );
      }
      if (arched) {
        mesh.addBox(
          cx,
          h + 0.24,
          cz,
          w * 0.65,
          0.24,
          d * 0.55,
          const Color(0xFFF8FAFC),
          topColor: const Color(0xFFF8FAFC),
          sideColor: cRoofTrim,
          frontColor: cRoofTrim,
          rotY: rotY,
        );
      }
    }

    void addHorseshoeMesh({
      required double cx,
      required double cz,
      required double radius,
      required double thickness,
      required double height,
      required double startAngle,
      required double sweepAngle,
      int segments = 14,
      Color topColor = cTop,
      Color sideColor = const Color(0xFF6B7280),
      Color frontColor = cGlass,
    }) {
      final chordLen = (radius * sweepAngle.abs() / segments) * 1.10;
      for (int i = 0; i < segments; i++) {
        final a = startAngle + ((i + 0.5) / segments) * sweepAngle;
        final sx = cx + math.cos(a) * radius;
        final sz = cz + math.sin(a) * radius;
        // Tangent direction in XZ: (-sin a, cos a) -> rotateY by +a aligns +X radial, +Z tangent
        mesh.addBox(
          sx,
          height * 0.5,
          sz,
          thickness,
          height,
          chordLen,
          topColor,
          topColor: topColor,
          sideColor: sideColor,
          frontColor: frontColor,
          rotY: a,
        );
      }
    }

    void addGateFleet(int idx, double x, double z, double hdg, double bx, double bz, {double groupRotY = 0}) {
      if (idx >= fleet.length) return;
      final c = math.cos(groupRotY);
      final s = math.sin(groupRotY);
      final wx = x * c + z * s;
      final wz = -x * s + z * c;
      final wbx = bx * c + bz * s;
      final wbz = -bx * s + bz * c;

      // 3D jetway boarding bridge + rotunda pier
      final dx = wx - wbx;
      final dz = wz - wbz;
      final bLen = math.max(0.4, math.sqrt(dx * dx + dz * dz) * 0.72);
      final bYaw = -math.atan2(dx, dz);
      mesh.addCylinderY(wbx, 0.55, wbz, 0.16, 0.18, 1.10, cSide, segs: 8);
      mesh.addBox(
        (wbx + wx) * 0.5,
        0.78,
        (wbz + wz) * 0.5,
        0.22,
        0.22,
        bLen,
        cBridge,
        topColor: cBridge,
        sideColor: cSide,
        frontColor: cGlass,
        rotY: bYaw,
      );

      final livery = fleet[idx];
      final acMesh = AircraftMeshBuilder.getCached(
        spec: livery.spec,
        fuselageColor: livery.fuselage,
        tailColor: livery.tail,
        stripeColor: livery.stripe,
        bellyColor: livery.belly,
        engineColor: livery.engine,
        engineCollar: livery.engineCollar,
        upperFuselage: livery.upperFuselage,
        unitScale: 0.048,
        showGear: true,
        detail: MeshDetail.medium,
      );
      mesh.addMesh(
        acMesh,
        offset: V3(wx, 0.04, wz),
        rotY: hdg - groupRotY,
      );
    }

    if (airport.icao == 'RJTT') {
      // Tokyo Bay seawall retaining embankment
      mesh.addBox(0, 0.275, -26, 62, 0.55, 1.0, cGlass,
          topColor: const Color(0xFF64748B),
          sideColor: const Color(0xFF475569),
          frontColor: const Color(0xFF334155));
    }

    double towerX = 0.0;
    double towerZ = 0.0;
    double towerH = 9.0;

    if (airport.icao == 'KATL') {
      aprons.add(const _ApronSpec(0, 0, 26.0, 17.5));
      mesh.addBox(0, 0.45, 0, 23.0, 0.9, 1.8, cDark, topColor: cDark, sideColor: cGlass, frontColor: cDark);
      addTerminalBox(-10.6, 0, 2.6, 2.3, 8.6);
      labels.add(const _TerminalLabelSpec(-10.6, 3.6, 0, 'DOM·T'));
      const xs = [-6.8, -3.2, 0.4, 4.0, 7.6];
      const names = ['A', 'B', 'C', 'D', 'E'];
      for (int i = 0; i < xs.length; i++) {
        addTerminalBox(xs[i], 0, 1.6, 1.9, 11.4);
        labels.add(_TerminalLabelSpec(xs[i], 3.0, 0, names[i]));
      }
      addTerminalBox(11.2, 0, 2.8, 2.35, 8.2);
      labels.add(const _TerminalLabelSpec(11.2, 3.6, 0, 'INTL·F'));
      addGateFleet(0, -5.0, -4.6, -math.pi / 2, -6.0, -4.6);
      addGateFleet(1, 2.2, 4.6, math.pi / 2, 1.2, 4.6);
      addGateFleet(2, 5.8, -4.6, -math.pi / 2, 4.8, -4.6);
      addGateFleet(3, 9.4, 4.4, math.pi / 2, 8.4, 4.4);
      towerX = -12.6;
      towerZ = 7.6;
      towerH = 9.8;
    } else if (airport.icao == 'OMDB') {
      final rot = -29.0 * math.pi / 180.0;
      aprons.add(_ApronSpec(0, 0, 20.5, 10.6, rotY: rot));
      final cr = math.cos(rot), sr = math.sin(rot);
      void addDxb(double lx, double lz, double w, double d, double h, String lbl, {bool arched = true}) {
        final wx = lx * cr + lz * sr;
        final wz = -lx * sr + lz * cr;
        addTerminalBox(wx, wz, w, h, d, rotY: -rot, arched: arched);
        labels.add(_TerminalLabelSpec(lx, h + 1.4, lz, lbl, rotY: rot));
      }

      addDxb(0.4, -0.2, 15.0, 1.4, 1.2, 'SPINE', arched: false);
      addDxb(-6.0, -1.6, 8.2, 2.5, 2.3, 'CONC A');
      addDxb(0.4, 0.8, 9.0, 2.5, 2.3, 'T3·B');
      addDxb(6.4, -0.8, 7.2, 2.5, 2.3, 'T1·C');
      addDxb(-2.5, -4.6, 5.8, 1.9, 1.55, 'T2', arched: false);
      addGateFleet(0, -6.2, 2.1, math.pi, -6.2, -0.3, groupRotY: rot);
      addGateFleet(1, -1.2, -3.2, 0, -1.2, -0.6, groupRotY: rot);
      addGateFleet(2, 2.8, 3.8, math.pi, 2.8, 2.0, groupRotY: rot);
      addGateFleet(3, 6.8, -3.8, 0, 6.8, -2.0, groupRotY: rot);
      towerX = 10.8;
      towerZ = 4.2;
      towerH = 9.4;
    } else if (airport.icao == 'KDFW') {
      aprons.add(const _ApronSpec(0, 0, 20.5, 23.0));
      mesh.addBox(0, 0.06, 0, 2.0, 0.10, 22.5, cDark, topColor: cDark, sideColor: cDark, frontColor: cDark);
      const arcs = [
        (-4.2, -7.2, -1, 'TERM B'),
        (-4.2, 0.0, -1, 'TERM D'),
        (4.2, -7.2, 1, 'TERM A'),
        (4.2, 0.0, 1, 'TERM C'),
        (4.2, 7.2, 1, 'TERM E'),
      ];
      for (final a in arcs) {
        final start = a.$3 == -1 ? math.pi * 0.5 : -math.pi * 0.5;
        addHorseshoeMesh(
          cx: a.$1,
          cz: a.$2,
          radius: 2.75,
          thickness: 1.35,
          height: 1.9,
          startAngle: start,
          sweepAngle: math.pi,
        );
        labels.add(_TerminalLabelSpec(a.$1 + a.$3 * 0.9, 3.0, a.$2, a.$4));
      }
      addGateFleet(0, -8.5, -7.2, math.pi * 0.5, -7.0, -7.2);
      addGateFleet(1, -8.5, 0.0, math.pi * 0.5, -7.0, 0.0);
      addGateFleet(2, 8.5, -7.2, -math.pi * 0.5, 7.0, -7.2);
      addGateFleet(3, 8.5, 7.2, -math.pi * 0.5, 7.0, 7.2);
      towerX = -2.0;
      towerZ = 8.2;
      towerH = 9.8;
    } else if (airport.icao == 'KDEN') {
      aprons.add(const _ApronSpec(0, 0.6, 20.8, 21.8));
      addTerminalBox(0, 8.6, 15.5, 2.5, 3.6, top: const Color(0xFFF3F4F6));
      for (int i = -3; i <= 3; i++) {
        final px = i * 2.15;
        // Jeppesen iconic white Teflon-fiberglass tent spires
        mesh.addCylinderY(
          px,
          3.75,
          8.6,
          0.05,
          1.45,
          2.5,
          const Color(0xFFF8FAFC),
          segs: 4,
          rotY: math.pi / 4,
          shininess: 0.28,
        );
      }
      labels.add(const _TerminalLabelSpec(0, 5.4, 8.6, 'JEPPESEN'));
      mesh.addBox(0, 0.45, 0.2, 1.8, 0.9, 17.0, cDark, topColor: cDark, sideColor: cDark, frontColor: cDark);
      for (final c in [(3.0, 15.6, 'CONC A'), (-2.4, 18.2, 'CONC B'), (-7.8, 13.8, 'CONC C')]) {
        addTerminalBox(0, c.$1, c.$2, 1.85, 1.8);
        labels.add(_TerminalLabelSpec(0, 3.1, c.$1, c.$3));
      }
      addGateFleet(0, -5.8, -5.2, math.pi, -5.8, -3.3);
      addGateFleet(1, 5.8, -5.2, math.pi, 5.8, -3.3);
      addGateFleet(2, -5.2, 0.3, math.pi, -5.2, 2.1);
      addGateFleet(3, 5.2, 0.3, math.pi, 5.2, 2.1);
      towerX = 9.4;
      towerZ = 5.8;
      towerH = 9.8;
    } else if (airport.icao == 'LTFM') {
      aprons.add(const _ApronSpec(0, 0.8, 23.0, 16.0));
      addTerminalBox(0, 5.6, 19.0, 2.7, 4.4, arched: true);
      labels.add(const _TerminalLabelSpec(0, 4.4, 5.6, 'IST MAIN'));
      const piers = [
        (-8.4, 0.6, 0.34, 7.2, 'A'),
        (-4.2, 0.8, 0.14, 7.0, 'B'),
        (0.0, 0.2, 0.0, 7.6, 'D'),
        (4.2, 0.8, -0.14, 7.0, 'F'),
        (8.4, 0.6, -0.34, 7.2, 'G'),
      ];
      for (final p in piers) {
        addTerminalBox(p.$1, p.$2, 1.55, 1.9, p.$4, rotY: -p.$3);
        labels.add(_TerminalLabelSpec(p.$1, 2.9, p.$2, 'PIER ${p.$5}'));
      }
      addGateFleet(0, -6.8, -4.6, math.pi, -5.2, -2.5);
      addGateFleet(1, -2.0, -4.8, math.pi, -0.4, -3.4);
      addGateFleet(2, 2.4, -4.8, math.pi, 0.8, -3.4);
      addGateFleet(3, 7.0, -4.6, math.pi, 5.2, -2.5);
      towerX = 10.6;
      towerZ = 7.4;
      towerH = 10.6;
    } else if (airport.icao == 'EGLL') {
      aprons.add(const _ApronSpec(-2.0, 0, 22.8, 15.2));
      addTerminalBox(-11.0, 0, 3.0, 2.7, 7.4, arched: true);
      labels.add(const _TerminalLabelSpec(-11.0, 4.1, 0, 'T5A'));
      addTerminalBox(-7.2, 0, 1.4, 1.85, 6.2);
      labels.add(const _TerminalLabelSpec(-7.2, 3.0, 0, 'T5B'));
      addTerminalBox(-4.0, 0, 1.4, 1.85, 6.2);
      labels.add(const _TerminalLabelSpec(-4.0, 3.0, 0, 'T5C'));
      addTerminalBox(3.2, -2.6, 6.2, 2.15, 2.8);
      labels.add(const _TerminalLabelSpec(3.2, 3.4, -2.6, 'T2'));
      addTerminalBox(3.6, 2.6, 5.8, 2.0, 2.6);
      labels.add(const _TerminalLabelSpec(3.6, 3.3, 2.6, 'T3'));
      mesh.addBox(3.2, 0.5, 0, 2.0, 1.0, 2.6, cDark, topColor: cDark, sideColor: cGlass, frontColor: cDark);
      // Terminal 4 — strictly south of Runway 09R/27L
      aprons.add(const _ApronSpec(4.5, 17.5, 11.5, 6.0, color: Color(0xFF4B525C)));
      addTerminalBox(4.5, 17.8, 7.2, 2.0, 2.4);
      labels.add(const _TerminalLabelSpec(4.5, 3.3, 17.8, 'T4'));
      addGateFleet(0, -9.2, -4.2, math.pi, -9.2, -2.0);
      addGateFleet(1, -5.6, -4.6, math.pi, -5.6, -2.8);
      addGateFleet(2, 1.6, -5.4, math.pi, 1.6, -3.9);
      addGateFleet(3, 5.2, 5.6, 0, 5.2, 3.9);
      towerX = 0.4;
      towerZ = 0.2;
      towerH = 9.8;
    } else if (airport.icao == 'VIDP') {
      aprons.add(const _ApronSpec(-0.5, -0.5, 22.0, 14.2));
      addTerminalBox(-3.0, 3.2, 13.5, 2.5, 3.6, arched: true);
      labels.add(const _TerminalLabelSpec(-3.0, 4.0, 3.2, 'T3 INTL'));
      for (final p in [(-7.2, -1.6, 0.22, 'PIER A'), (-3.0, -2.0, 0.0, 'PIER B'), (1.2, -1.6, -0.22, 'PIER C')]) {
        addTerminalBox(p.$1, p.$2, 1.6, 1.85, 6.4, rotY: -p.$3);
        labels.add(_TerminalLabelSpec(p.$1, 2.9, p.$2, p.$4));
      }
      addTerminalBox(5.8, -0.4, 5.0, 1.9, 2.6);
      labels.add(const _TerminalLabelSpec(5.8, 3.2, -0.4, 'T2'));
      addTerminalBox(7.6, -5.2, 5.2, 1.8, 2.4);
      labels.add(const _TerminalLabelSpec(7.6, 3.0, -5.2, 'T1 DOM'));
      addGateFleet(0, -8.8, -5.4, math.pi, -7.8, -3.6);
      addGateFleet(1, -3.0, -5.6, math.pi, -3.0, -4.4);
      addGateFleet(2, 1.8, -5.4, math.pi, 1.4, -3.6);
      addGateFleet(3, 6.2, 3.6, 0, 5.8, 0.9);
      towerX = -10.0;
      towerZ = 0.5;
      towerH = 9.8;
    } else if (airport.icao == 'ZGGG') {
      aprons.add(const _ApronSpec(0, 0, 20.5, 18.8));
      addTerminalBox(0, 5.0, 13.0, 2.4, 3.0, arched: true);
      labels.add(const _TerminalLabelSpec(0, 3.8, 5.0, 'T1'));
      for (final side in const [-1.0, 1.0]) {
        addTerminalBox(side * 5.0, 2.2, 6.2, 1.75, 1.5, rotY: -(side * -0.25));
      }
      addTerminalBox(0, -5.2, 13.0, 2.5, 3.2, arched: true);
      labels.add(const _TerminalLabelSpec(0, 3.9, -5.2, 'T2'));
      for (final side in const [-1.0, 1.0]) {
        addTerminalBox(side * 5.0, -2.4, 6.2, 1.75, 1.5, rotY: -(side * 0.25));
      }
      mesh.addBox(0, 0.5, 0, 2.0, 1.0, 7.6, cGlass, topColor: cGlass, sideColor: cSide, frontColor: cGlass);
      addGateFleet(0, -6.5, -0.4, math.pi, -6.5, -2.1);
      addGateFleet(1, -2.8, 0.2, 0, -2.8, 1.8);
      addGateFleet(2, 2.8, 0.2, 0, 2.8, 1.8);
      addGateFleet(3, 6.5, -0.4, math.pi, 6.5, -2.1);
      towerX = -10.0;
      towerZ = 0.0;
      towerH = 8.2;
    } else if (airport.icao == 'RJTT') {
      aprons.add(const _ApronSpec(-0.4, 0.6, 18.8, 15.8));
      addTerminalBox(-2.8, -0.2, 2.6, 2.15, 10.6, rotY: -0.14);
      labels.add(const _TerminalLabelSpec(-2.8, 3.5, -0.2, 'T1'));
      addTerminalBox(3.8, -0.6, 2.6, 2.15, 10.6, rotY: -0.14);
      labels.add(const _TerminalLabelSpec(3.8, 3.5, -0.6, 'T2'));
      addTerminalBox(-5.8, 6.0, 6.4, 2.25, 2.4, rotY: 0.1, arched: true);
      labels.add(const _TerminalLabelSpec(-5.8, 3.6, 6.0, 'T3 INTL'));
      addGateFleet(0, -6.4, -1.6, -math.pi / 2, -4.2, -1.6);
      addGateFleet(1, 0.4, -3.2, -math.pi / 2, 2.4, -3.2);
      addGateFleet(2, 7.2, 1.0, math.pi / 2, 5.1, 1.0);
      addGateFleet(3, -6.0, 3.2, 0, -5.8, 4.8);
      towerX = 0.6;
      towerZ = 4.8;
      towerH = 9.8;
    } else {
      // KLAX — U-shaped horseshoe loop + TBIT + T1–T8 + Theme Building
      aprons.add(const _ApronSpec(-0.2, 0, 23.6, 16.4));
      addHorseshoeMesh(
        cx: 2.5,
        cz: 0,
        radius: 6.8,
        thickness: 1.2,
        height: 0.24,
        startAngle: math.pi * 0.5,
        sweepAngle: math.pi,
        segments: 16,
        topColor: cDark,
        sideColor: cDark,
        frontColor: cDark,
      );
      addTerminalBox(-7.8, 0, 2.6, 2.45, 9.6, arched: true);
      labels.add(const _TerminalLabelSpec(-7.8, 3.9, 0, 'TBIT'));
      for (final t in [(-2.5, 'T3'), (1.8, 'T2'), (6.1, 'T1')]) {
        addTerminalBox(t.$1, -4.6, 3.4, 1.9, 2.1);
        labels.add(_TerminalLabelSpec(t.$1, 3.0, -4.6, t.$2));
      }
      for (final t in [(-3.2, 'T4'), (0.8, 'T5'), (4.6, 'T6'), (8.2, 'T7/8')]) {
        addTerminalBox(t.$1, 4.6, 2.9, 1.9, 2.1);
        labels.add(_TerminalLabelSpec(t.$1, 3.0, 4.6, t.$2));
      }
      // Space-age Theme Building saucer + arches
      mesh.addCylinderY(0.8, 1.0, 0, 0.26, 0.34, 2.0, cSide, segs: 10);
      mesh.addCylinderY(0.8, 1.85, 0, 1.35, 1.15, 0.45, const Color(0xFFF3F4F6), segs: 14, shininess: 0.4);
      addGateFleet(0, -10.8, -2.4, -math.pi / 2, -9.1, -2.4);
      addGateFleet(1, -10.8, 2.4, -math.pi / 2, -9.1, 2.4);
      addGateFleet(2, -0.4, -7.2, math.pi, -0.4, -5.6);
      addGateFleet(3, 4.6, 7.2, 0, 4.6, 5.6);
      towerX = 4.2;
      towerZ = 0.2;
      towerH = 9.8;
    }

    // Perimeter cargo/MRO hangars & fuel farm silos
    mesh.addBox(-13.8, 0.72, -10.6, 4.2, 1.44, 3.0, cSide,
        topColor: const Color(0xFF94A3B8), sideColor: const Color(0xFF475569), frontColor: cGlass);
    mesh.addBox(-13.8, 0.72, -6.4, 3.6, 1.44, 2.8, cSide,
        topColor: const Color(0xFF94A3B8), sideColor: const Color(0xFF475569), frontColor: cGlass);
    for (int f = 0; f < 3; f++) {
      mesh.addCylinderY(14.5 + f * 1.4, 0.68, -9.5, 0.52, 0.52, 1.36, const Color(0xFFE2E8F0), segs: 10, shininess: 0.4);
    }

    // Sculpted ATC Control Tower (LTFM iconic tulip tower or tapered shaft + glass cab)
    if (airport.icao == 'LTFM') {
      mesh.addLatheY(
        towerX,
        0,
        towerZ,
        [
          (0.85, 0.0),
          (0.55, towerH * 0.25),
          (0.36, towerH * 0.55),
          (0.42, towerH * 0.78),
          (1.22, towerH * 0.94),
          (0.95, towerH * 1.06),
          (1.38, towerH * 1.12),
          (0.20, towerH * 1.16),
        ],
        const Color(0xFFF1F5F9),
        segs: 16,
        capEnds: true,
        shininess: 0.42,
      );
      mesh.addCylinderY(towerX, towerH * 0.98, towerZ, 1.12, 1.24, 0.85, const Color(0xFF1E293B), segs: 16, shininess: 0.55);
    } else {
      mesh.addCylinderY(towerX, towerH * 0.5, towerZ, 0.56, 0.84, towerH, const Color(0xFFE5E7EB), segs: 12);
      mesh.addCylinderY(towerX, towerH + 0.55, towerZ, 1.32, 0.86, 1.15, const Color(0xFF1E293B), segs: 12, shininess: 0.55);
      mesh.addCylinderY(towerX, towerH + 1.25, towerZ, 1.46, 1.46, 0.26, const Color(0xFFF3F4F6), segs: 12);
      mesh.addCylinderY(towerX, towerH + 1.65, towerZ, 0.08, 0.14, 0.60, const Color(0xFF94A3B8), segs: 8);
    }

    final entry = _StaticAirportCacheEntry(
      mesh: mesh,
      labels: labels,
      aprons: aprons,
      towerX: towerX,
      towerZ: towerZ,
      towerH: towerH,
    );
    _staticCache[airport.icao] = entry;
    return entry;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) * 0.0155 * zoom;
    final hasBay = airport.icao == 'RJTT';
    final cached = _getOrBuildStatic(airport);

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF23272E), Color(0xFF343A43), Color(0xFF2B3038)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size),
    );

    final gridPaint = Paint()
      ..color = const Color(0xFF6B7280).withValues(alpha: 0.28)
      ..strokeWidth = 0.8;
    for (int g = -40; g <= 40; g += 8) {
      canvas.drawLine(_project(g.toDouble(), -0.1, -40, size, scale), _project(g.toDouble(), -0.1, 40, size, scale), gridPaint);
      canvas.drawLine(_project(-40, -0.1, g.toDouble(), size, scale), _project(40, -0.1, g.toDouble(), size, scale), gridPaint);
    }

    final terrainPts = <Offset>[];
    for (int i = 0; i < 36; i++) {
      final a = (i / 36) * math.pi * 2;
      terrainPts.add(_project(math.cos(a) * 34, -0.05, math.sin(a) * 34, size, scale));
    }
    _drawPoly(canvas, terrainPts, Paint()..color = const Color(0xFF4B525C));

    if (hasBay) {
      _drawPoly(
        canvas,
        [
          _project(-36, -0.02, -40, size, scale),
          _project(36, -0.02, -40, size, scale),
          _project(36, -0.02, -26, size, scale),
          _project(-36, -0.02, -26, size, scale),
        ],
        Paint()..color = const Color(0xFF334155).withValues(alpha: 0.92),
      );
    }

    for (final rwy in airport.runways) {
      final len = rwy.lengthM / 100.0;
      const w = 0.88;
      final cx = rwy.xM / 100.0;
      final cz = -(rwy.zM / 100.0);
      final rad = rwy.headingDeg * math.pi / 180.0;
      final ch = math.cos(rad);
      final sh = math.sin(rad);

      Offset rpt(double lx, double lz) =>
          _project(cx + lx * ch - lz * sh, 0.02, cz + lx * sh + lz * ch, size, scale);

      _drawPoly(
        canvas,
        [rpt(-w / 2, -len / 2), rpt(w / 2, -len / 2), rpt(w / 2, len / 2), rpt(-w / 2, len / 2)],
        Paint()..color = const Color(0xFF1F242B),
        Paint()
          ..color = const Color(0xFFCBD5E1).withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );

      final dashPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 1.1;
      for (double z = -len / 2 + 1.8; z < len / 2 - 1.8; z += 2.2) {
        canvas.drawLine(rpt(0, z), rpt(0, z + 1.0), dashPaint);
      }

      for (final end in const [-1.0, 1.0]) {
        canvas.drawLine(rpt(-w / 2, end * (len / 2 + 0.1)), rpt(w / 2, end * (len / 2 + 0.1)),
            Paint()..color = const Color(0xFF10B981)..strokeWidth = 2.0);
        for (int a = 1; a <= 3; a++) {
          final z = end * (len / 2 + a * 0.9);
          canvas.drawLine(rpt(-w * 0.45, z), rpt(w * 0.45, z),
              Paint()..color = const Color(0xFFE5E7EB)..strokeWidth = 1.4);
        }
      }
    }

    for (final apron in cached.aprons) {
      _drawRotApron(
        canvas,
        size,
        scale,
        apron.cx,
        apron.cz,
        apron.w,
        apron.d,
        rotY: apron.rotY,
        color: apron.color,
      );
    }

    // Build dynamic live flight visuals & drop-lines, then render unified Z-sorted 3D scene
    final scene = Mesh3D();
    scene.addAll(cached.mesh.tris);

    // Rotating surface movement radar dish atop ATC tower
    final radarTopY = airport.icao == 'LTFM' ? cached.towerH * 1.16 + 0.35 : cached.towerH + 1.95;
    scene.addBox(
      cached.towerX,
      radarTopY,
      cached.towerZ,
      2.1,
      0.22,
      0.28,
      Colors.white,
      rotY: radarAngle,
      shininess: 0.45,
    );
    scene.addEllipsoid(
      cached.towerX,
      radarTopY + 0.38,
      cached.towerZ,
      0.16,
      0.16,
      0.16,
      Colors.redAccent,
      latSegs: 4,
      lonSegs: 6,
      unlit: true,
    );

    final cosLat = math.cos(airport.lat * math.pi / 180.0);
    final projectedFlights = <_FlightBadgeInfo>[];

    for (final fl in flights) {
      if (fl.latitude == null || fl.longitude == null) continue;
      final dxKm = (fl.longitude! - airport.lon) * cosLat * 111.32;
      final dzKm = -(fl.latitude! - airport.lat) * 111.32;
      final distKm = math.sqrt(dxKm * dxKm + dzKm * dzKm);
      final worldR = distKm < 0.001
          ? 0.0
          : (distKm <= 6 ? distKm * 2.2 : 13.2 + math.log(1 + (distKm - 6) * 0.25) * 8.2);
      final lx = distKm < 0.001 ? 0.0 : (dxKm / distKm) * worldR;
      final lz = distKm < 0.001 ? 0.0 : (dzKm / distKm) * worldR;
      final altU = fl.onGround ? 0.08 : ((fl.baroAltitude ?? 0) / 11500.0).clamp(0.06, 1.0) * 10.0 + 0.8;
      final isSel = fl.icao24 == selectedIcao;
      final vr = fl.verticalRate ?? 0;
      final phase = fl.onGround
          ? 'GND'
          : (vr > 1.8 && (fl.baroAltitude ?? 0) < 6500)
              ? 'DEP'
              : (vr < -1.8 && (fl.baroAltitude ?? 0) < 6500)
                  ? 'ARR'
                  : 'AIR';
      final accent = isSel
          ? Colors.amberAccent
          : phase == 'DEP'
              ? const Color(0xFF10B981)
              : phase == 'ARR'
                  ? const Color(0xFFF97316)
                  : const Color(0xFFE5E7EB);

      if (!fl.onGround) {
        canvas.drawLine(
          _project(lx, 0.05, lz, size, scale),
          _project(lx, altU, lz, size, scale),
          Paint()
            ..color = accent.withValues(alpha: isSel ? 0.8 : 0.45)
            ..strokeWidth = isSel ? 1.8 : 1.1,
        );
      }

      final acMesh = AircraftMeshBuilder.getCached(
        spec: resolveAircraftSpec3D(fl.typeCode, altM: fl.baroAltitude),
        fuselageColor: accent,
        tailColor: isSel ? Colors.orange : const Color(0xFF374151),
        stripeColor: isSel ? Colors.white : const Color(0xFF1F242B),
        unitScale: 0.056,
        showGear: fl.onGround,
        selected: isSel,
        detail: MeshDetail.medium,
      );
      scene.addMesh(
        acMesh,
        offset: V3(lx, altU, lz),
        rotY: (fl.trueTrack ?? 0) * math.pi / 180.0,
      );

      final phaseIcon = phase == 'DEP' ? '↗ DEP' : phase == 'ARR' ? '↘ ARR' : phase == 'GND' ? '● GND' : '✈';
      projectedFlights.add(_FlightBadgeInfo(
        pos: _project(lx, altU + 1.5, lz, size, scale),
        text: '$phaseIcon ${fl.displayName}${fl.typeCode != null ? ' · ${fl.typeCode}' : ''}',
        accent: accent,
        selected: isSel,
      ));
    }

    Scene3DRenderer.render(
      canvas,
      mesh: scene,
      center: Offset(size.width / 2, size.height / 2 + 18),
      scale: scale,
      yaw: yaw,
      pitch: pitch,
      camDist: 110.0,
      focal: 95.0,
      ambient: 0.46,
      seamFixStroke: 0.35,
    );

    for (final lbl in cached.labels) {
      _drawTerminalLabel(canvas, size, scale, lbl.x, lbl.y, lbl.z, lbl.text, rotY: lbl.rotY);
    }

    for (final fb in projectedFlights) {
      final tp = TextPainter(
        text: TextSpan(
          text: fb.text,
          style: TextStyle(
            color: fb.accent,
            fontSize: fb.selected ? 10.5 : 8.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final padRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: fb.pos, width: tp.width + 8, height: tp.height + 4),
        const Radius.circular(6),
      );
      canvas.drawRRect(padRect, Paint()..color = const Color(0xFF1F242B).withValues(alpha: 0.88));
      canvas.drawRRect(
        padRect,
        Paint()
          ..color = fb.accent.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
      tp.paint(canvas, fb.pos - Offset(tp.width / 2, tp.height / 2));
    }

    // Airport Title Floating Label
    final titlePos = _project(0, 12.0, 5.8, size, scale);
    final labelTp = TextPainter(
      text: TextSpan(
        text: '${airport.iata} · ${airport.city}',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          shadows: [Shadow(color: Colors.black, blurRadius: 6)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    labelTp.paint(canvas, titlePos - Offset(labelTp.width / 2, labelTp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _Airport3DPainter oldDelegate) =>
      oldDelegate.airport != airport ||
      oldDelegate.yaw != yaw ||
      oldDelegate.pitch != pitch ||
      oldDelegate.zoom != zoom ||
      oldDelegate.selectedIcao != selectedIcao ||
      oldDelegate.radarAngle != radarAngle ||
      oldDelegate.flights != flights;
}

class _ApronSpec {
  final double cx;
  final double cz;
  final double w;
  final double d;
  final double rotY;
  final Color color;

  const _ApronSpec(
    this.cx,
    this.cz,
    this.w,
    this.d, {
    this.rotY = 0,
    this.color = const Color(0xFF6B7280),
  });
}

class _TerminalLabelSpec {
  final double x;
  final double y;
  final double z;
  final String text;
  final double rotY;

  const _TerminalLabelSpec(this.x, this.y, this.z, this.text, {this.rotY = 0});
}

class _StaticAirportCacheEntry {
  final Mesh3D mesh;
  final List<_TerminalLabelSpec> labels;
  final List<_ApronSpec> aprons;
  final double towerX;
  final double towerZ;
  final double towerH;

  const _StaticAirportCacheEntry({
    required this.mesh,
    required this.labels,
    required this.aprons,
    required this.towerX,
    required this.towerZ,
    required this.towerH,
  });
}

class _FlightBadgeInfo {
  final Offset pos;
  final String text;
  final Color accent;
  final bool selected;

  const _FlightBadgeInfo({
    required this.pos,
    required this.text,
    required this.accent,
    required this.selected,
  });
}

class _AircraftModelInspectorSheet extends StatefulWidget {
  final String initialType;
  const _AircraftModelInspectorSheet({required this.initialType});

  @override
  State<_AircraftModelInspectorSheet> createState() => _AircraftModelInspectorSheetState();
}

class _AircraftModelInspectorSheetState extends State<_AircraftModelInspectorSheet> {
  late String _typeCode = widget.initialType;
  double _yaw = -0.82;
  double _pitch = 0.20;
  double _zoom = 1.24;
  double _baseZoom = 1.24;
  String _mode = 'stand'; // 'stand' | 'gear' | 'flight'

  static const _showcaseTypes = [
    'A359', 'B77W', 'B748', 'A21N', 'A388', 'A35K', 'B744', 'B789',
    'A339', 'A20N', 'B38M', 'B738', 'MD11', 'C17', 'CRJ9', 'E190',
    'AT76', 'F35', 'F18', 'C172', 'H145',
  ];

  @override
  Widget build(BuildContext context) {
    final spec = resolveAircraftSpec3D(_typeCode);
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.80,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 10, 6),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE5E7EB),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(spec.typeCode, style: monoStyle(fontSize: 11.5, color: const Color(0xFF111827))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        spec.label.isNotEmpty ? spec.label : spec.typeCode,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.5),
                      ),
                      Text(
                        '${spec.lengthM.toStringAsFixed(1)}m L · ${spec.wingspanM.toStringAsFixed(1)}m span · ${spec.engineCount}× ${spec.engineType}',
                        style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white70),
                ),
              ],
            ),
          ),
          // Mode & Blueprint Camera Presets row
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final m in [('stand', 'On Stand'), ('gear', 'Gear Down'), ('flight', 'In-Flight')]) ...[
                    ChoiceChip(
                      label: Text(
                        m.$2,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _mode == m.$1 ? const Color(0xFF111827) : const Color(0xFFE5E7EB),
                        ),
                      ),
                      selected: _mode == m.$1,
                      selectedColor: const Color(0xFFE5E7EB),
                      backgroundColor: const Color(0xFF374151),
                      side: BorderSide(color: _mode == m.$1 ? Colors.white : const Color(0xFF6B7280)),
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _mode = m.$1),
                    ),
                    const SizedBox(width: 4),
                  ],
                  const SizedBox(width: 6),
                  for (final a in [
                    ('3/4', -0.82, 0.20),
                    ('Side', -1.57, 0.05),
                    ('Top', 0.0, 1.32),
                    ('Front', 0.0, 0.04),
                    ('Belly', -0.55, -0.58),
                  ]) ...[
                    ActionChip(
                      label: Text(a.$1, style: const TextStyle(fontSize: 10, color: Color(0xFFE5E7EB), fontWeight: FontWeight.w700)),
                      backgroundColor: const Color(0xFF2D333C),
                      side: const BorderSide(color: Color(0xFF6B7280)),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() {
                        _yaw = a.$2;
                        _pitch = a.$3;
                      }),
                    ),
                    const SizedBox(width: 4),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onScaleStart: (_) => _baseZoom = _zoom,
              onScaleUpdate: (d) {
                setState(() {
                  if (d.pointerCount >= 2) {
                    _zoom = (_baseZoom * d.scale).clamp(0.75, 2.4);
                  } else {
                    _yaw += d.focalPointDelta.dx * 0.012;
                    _pitch = (_pitch - d.focalPointDelta.dy * 0.008).clamp(-0.95, 1.35);
                  }
                });
              },
              child: CustomPaint(
                size: Size.infinite,
                painter: _StandaloneAircraftPainter(
                  spec: spec,
                  yaw: _yaw,
                  pitch: _pitch,
                  zoom: _zoom,
                  mode: _mode,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (spec.cockpitMask) _specBadge('Bandit Cockpit Mask'),
                if (spec.upperDeck == 'a380-full') _specBadge('Double Deck · Wingtip Fences'),
                if (spec.upperDeck == 'b747-hump') _specBadge('Sculpted Upper Deck Hump'),
                if (spec.typeCode.startsWith('B77')) _specBadge('Chisel Tail · Triple Bogie'),
                if (spec.chevrons) _specBadge('Serrated Chevrons'),
                _specBadge('Wingtip: ${spec.wingletStyle} · ${spec.wingSweepDeg}°'),
              ],
            ),
          ),
          SizedBox(
            height: 50,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              scrollDirection: Axis.horizontal,
              itemCount: _showcaseTypes.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final code = _showcaseTypes[i];
                final active = code == spec.typeCode;
                return ChoiceChip(
                  label: Text(
                    code,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: active ? const Color(0xFF111827) : const Color(0xFFE5E7EB),
                    ),
                  ),
                  selected: active,
                  selectedColor: const Color(0xFFE5E7EB),
                  backgroundColor: const Color(0xFF374151),
                  side: BorderSide(color: active ? Colors.white : const Color(0xFF6B7280)),
                  onSelected: (_) => setState(() => _typeCode = code),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _specBadge(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFF374151),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: const Color(0xFF6B7280)),
        ),
        child: Text(text, style: const TextStyle(color: Color(0xFFE5E7EB), fontSize: 10, fontWeight: FontWeight.w600)),
      );
}

class _StandaloneAircraftPainter extends CustomPainter {
  final AircraftSpec3D spec;
  final double yaw;
  final double pitch;
  final double zoom;
  final String mode;

  _StandaloneAircraftPainter({
    required this.spec,
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.mode,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF1F242B), Color(0xFF323842), Color(0xFF23272E)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size),
    );

    final maxDim = math.max(spec.lengthM, spec.wingspanM);
    final unitScale = 4.6 / maxDim;
    final scale = math.min(size.width, size.height) * 0.165 * zoom;
    final center = Offset(size.width / 2, size.height * 0.56);
    final cy = math.cos(yaw);
    final sy = math.sin(yaw);
    final cp = math.cos(pitch);
    final sp = math.sin(pitch);

    Offset project(double x, double y, double z) {
      final rx = x * cy - z * sy;
      final rz = x * sy + z * cy;
      final ry = y * cp - rz * sp;
      final depth = y * sp + rz * cp + 12.0;
      final persp = 11.0 / depth.clamp(3.0, 40.0);
      return Offset(center.dx + rx * scale * persp, center.dy - ry * scale * persp);
    }

    // Subtle studio reference grid
    final gridP = Paint()
      ..color = const Color(0xFF6B7280).withValues(alpha: 0.28)
      ..strokeWidth = 0.8;
    for (int g = -4; g <= 4; g++) {
      canvas.drawLine(project(g.toDouble(), -0.02, -4), project(g.toDouble(), -0.02, 4), gridP);
      canvas.drawLine(project(-4, -0.02, g.toDouble()), project(4, -0.02, g.toDouble()), gridP);
    }

    // Soft ground contact shadow under model
    final sc = project(0, 0, 0);
    canvas.drawOval(
      Rect.fromCenter(center: sc, width: scale * 2.8, height: scale * 1.1),
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );

    // Showcase liveries matching Web inspector
    Color tailColor = const Color(0xFF1E293B);
    Color stripeColor = const Color(0xFF334155);
    Color? collar;
    Color? upper;
    Color fuselageColor = const Color(0xFFF8FAFC);

    if (spec.typeCode == 'A359' || spec.typeCode == 'A35K') {
      tailColor = const Color(0xFF1D3382);
      stripeColor = const Color(0xFF1E3A8A);
      collar = const Color(0xFF1D4ED8);
    } else if (spec.typeCode == 'B748' || spec.typeCode == 'B744') {
      upper = const Color(0xFF0EA5E9);
      stripeColor = const Color(0xFF0B2D6E);
      tailColor = const Color(0xFFF8FAFC);
      collar = const Color(0xFF0EA5E9);
    } else if (spec.typeCode == 'A388') {
      tailColor = const Color(0xFF0B1F65);
      stripeColor = const Color(0xFF1E3A8A);
    } else if (spec.typeCode == 'B77W') {
      tailColor = const Color(0xFFCBD5E1);
      stripeColor = const Color(0xFF475569);
    } else if (spec.typeCode == 'A21N') {
      fuselageColor = const Color(0xFFE5E7EB);
      tailColor = const Color(0xFFD1D5DB);
      stripeColor = const Color(0xFF4B5563);
    } else if (spec.typeCode == 'C17') {
      fuselageColor = const Color(0xFF64748B);
      tailColor = const Color(0xFF475569);
      stripeColor = const Color(0xFF334155);
    } else if (spec.engineType == 'fighter') {
      fuselageColor = const Color(0xFF64748B);
      tailColor = const Color(0xFF334155);
      stripeColor = const Color(0xFF1E293B);
    }

    final scene = Mesh3D();
    final onStand = mode == 'stand';
    if (onStand) {
      final isSilver = spec.typeCode == 'A388' || spec.typeCode == 'B77W' || spec.typeCode == 'A21N';
      final baseTop = isSilver ? const Color(0xFFE2E8F0) : const Color(0xFF6B1D28);
      final baseSide = isSilver ? const Color(0xFF94A3B8) : const Color(0xFF3F0F16);
      // 3D stepped museum plinth + curved brushed-aluminum stand arm
      scene.addBox(0, 0.08, 0.20, 1.55, 0.16, 1.45, baseSide,
          topColor: baseTop, sideColor: baseSide, frontColor: baseSide, shininess: 0.30);
      scene.addBox(0, 0.20, 0.20, 1.18, 0.08, 1.08, baseTop,
          topColor: baseTop, sideColor: baseSide, frontColor: baseSide, shininess: 0.35);
      scene.addCylinderY(0, 0.44, 0.32, 0.08, 0.11, 0.44, const Color(0xFFD4DBE3),
          segs: 10, rotX: 0.35, shininess: 0.55);
      scene.addCylinderY(0, 0.80, 0.12, 0.06, 0.08, 0.46, const Color(0xFFE2E8F0),
          segs: 10, rotX: 0.50, shininess: 0.60);
    }

    final acMesh = AircraftMeshBuilder.getCached(
      spec: spec,
      fuselageColor: fuselageColor,
      tailColor: tailColor,
      stripeColor: stripeColor,
      bellyColor: const Color(0xFFCBD5E1),
      engineColor: fuselageColor,
      engineCollar: collar,
      upperFuselage: upper,
      unitScale: unitScale,
      showGear: mode != 'flight',
      detail: MeshDetail.high,
    );

    scene.addMesh(
      acMesh,
      offset: onStand ? const V3(0, 0.96, 0) : const V3(0, 0.02, 0),
      rotX: onStand ? 0.12 : 0.0,
    );

    Scene3DRenderer.render(
      canvas,
      mesh: scene,
      center: center,
      scale: scale,
      yaw: yaw,
      pitch: pitch,
      camDist: 12.0,
      focal: 11.0,
      ambient: 0.44,
      seamFixStroke: 0.50,
    );
  }

  @override
  bool shouldRepaint(covariant _StandaloneAircraftPainter oldDelegate) =>
      oldDelegate.spec.typeCode != spec.typeCode ||
      oldDelegate.yaw != yaw ||
      oldDelegate.pitch != pitch ||
      oldDelegate.zoom != zoom ||
      oldDelegate.mode != mode;
}
