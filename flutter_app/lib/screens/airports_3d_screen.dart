import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' hide Path;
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
                      color: const Color(0xFF23272E).withOpacity(0.92),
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
                          color: const Color(0xFF23272E).withOpacity(0.94),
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
                        color: const Color(0xFF23272E).withOpacity(0.96),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.amberAccent.withOpacity(0.8)),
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
    final depth = y * sp + rz * cp + 110;
    final persp = 95 / depth.clamp(25.0, 260.0);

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

  void _drawBox(
    Canvas canvas,
    Size size,
    double scale,
    double cx,
    double cy,
    double cz,
    double w,
    double h,
    double d,
    Color topColor,
    Color sideColor,
    Color frontColor,
  ) {
    final hw = w / 2;
    final hd = d / 2;
    final b0 = _project(cx - hw, cy, cz - hd, size, scale);
    final b1 = _project(cx + hw, cy, cz - hd, size, scale);
    final b2 = _project(cx + hw, cy, cz + hd, size, scale);
    final b3 = _project(cx - hw, cy, cz + hd, size, scale);
    final t0 = _project(cx - hw, cy + h, cz - hd, size, scale);
    final t1 = _project(cx + hw, cy + h, cz - hd, size, scale);
    final t2 = _project(cx + hw, cy + h, cz + hd, size, scale);
    final t3 = _project(cx - hw, cy + h, cz + hd, size, scale);

    _drawPoly(canvas, [b0, b1, t1, t0], Paint()..color = sideColor);
    _drawPoly(canvas, [b1, b2, t2, t1], Paint()..color = frontColor);
    _drawPoly(canvas, [b2, b3, t3, t2], Paint()..color = sideColor);
    _drawPoly(canvas, [b3, b0, t0, t3], Paint()..color = frontColor);
    _drawPoly(
      canvas,
      [t0, t1, t2, t3],
      Paint()..color = topColor,
      Paint()
        ..color = Colors.white.withOpacity(0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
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
        ..color = Colors.white.withOpacity(0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
  }

  void _drawRotBox(
    Canvas canvas,
    Size size,
    double scale,
    double cx,
    double cy,
    double cz,
    double w,
    double h,
    double d,
    Color topColor,
    Color sideColor,
    Color frontColor, {
    double rotY = 0,
  }) {
    final hw = w / 2;
    final hd = d / 2;
    final b0 = _rotPt(cx, cy, cz, -hw, -hd, rotY, size, scale);
    final b1 = _rotPt(cx, cy, cz, hw, -hd, rotY, size, scale);
    final b2 = _rotPt(cx, cy, cz, hw, hd, rotY, size, scale);
    final b3 = _rotPt(cx, cy, cz, -hw, hd, rotY, size, scale);
    final t0 = _rotPt(cx, cy + h, cz, -hw, -hd, rotY, size, scale);
    final t1 = _rotPt(cx, cy + h, cz, hw, -hd, rotY, size, scale);
    final t2 = _rotPt(cx, cy + h, cz, hw, hd, rotY, size, scale);
    final t3 = _rotPt(cx, cy + h, cz, -hw, hd, rotY, size, scale);

    _drawPoly(canvas, [b0, b1, t1, t0], Paint()..color = sideColor);
    _drawPoly(canvas, [b1, b2, t2, t1], Paint()..color = frontColor);
    _drawPoly(canvas, [b2, b3, t3, t2], Paint()..color = sideColor);
    _drawPoly(canvas, [b3, b0, t0, t3], Paint()..color = frontColor);
    _drawPoly(
      canvas,
      [t0, t1, t2, t3],
      Paint()..color = topColor,
      Paint()
        ..color = Colors.white.withOpacity(0.18)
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
    canvas.drawRRect(rect, Paint()..color = const Color(0xFF1F242B).withOpacity(0.86));
    canvas.drawRRect(
      rect,
      Paint()
        ..color = const Color(0xFFE5E7EB).withOpacity(0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  void _drawGateAircraft(
    Canvas canvas,
    Size size,
    double scale, {
    required double x,
    required double z,
    required double headingRad,
    required HubLiverySpec livery,
    required double bx,
    required double bz,
    double groupRotY = 0,
  }) {
    final c = math.cos(groupRotY);
    final s = math.sin(groupRotY);
    final wx = x * c + z * s;
    final wz = -x * s + z * c;
    final wbx = bx * c + bz * s;
    final wbz = -bx * s + bz * c;

    canvas.drawLine(
      _project(wbx, 0.85, wbz, size, scale),
      _project(wx, 0.72, wz, size, scale),
      Paint()
        ..color = const Color(0xFFCBD5E1)
        ..strokeWidth = 2.2,
    );
    _draw3DPlane(
      canvas,
      size,
      scale,
      x: wx,
      y: 0.06,
      z: wz,
      headingRad: headingRad - groupRotY,
      fuselage: livery.fuselage,
      tail: livery.tail,
      stripe: livery.stripe,
      spec: livery.spec,
      scaleMul: 0.86,
      showGear: true,
    );
  }

  void _drawHorseshoeArc(
    Canvas canvas,
    Size size,
    double scale, {
    required double cx,
    required double cz,
    required double radius,
    required double thickness,
    required double height,
    required double startAngle,
    required double sweepAngle,
    int segments = 12,
    Color topColor = const Color(0xFFE2E8F0),
    Color sideColor = const Color(0xFF6B7280),
  }) {
    final rIn = radius - thickness / 2;
    final rOut = radius + thickness / 2;
    for (int i = 0; i < segments; i++) {
      final a0 = startAngle + (i / segments) * sweepAngle;
      final a1 = startAngle + ((i + 1) / segments) * sweepAngle;
      final c0 = math.cos(a0), s0 = math.sin(a0);
      final c1 = math.cos(a1), s1 = math.sin(a1);
      final bIn0 = _project(cx + c0 * rIn, 0, cz + s0 * rIn, size, scale);
      final bIn1 = _project(cx + c1 * rIn, 0, cz + s1 * rIn, size, scale);
      final bOut0 = _project(cx + c0 * rOut, 0, cz + s0 * rOut, size, scale);
      final bOut1 = _project(cx + c1 * rOut, 0, cz + s1 * rOut, size, scale);
      final tIn0 = _project(cx + c0 * rIn, height, cz + s0 * rIn, size, scale);
      final tIn1 = _project(cx + c1 * rIn, height, cz + s1 * rIn, size, scale);
      final tOut0 = _project(cx + c0 * rOut, height, cz + s0 * rOut, size, scale);
      final tOut1 = _project(cx + c1 * rOut, height, cz + s1 * rOut, size, scale);
      _drawPoly(canvas, [bOut0, bOut1, tOut1, tOut0], Paint()..color = sideColor);
      _drawPoly(canvas, [bIn0, bIn1, tIn1, tIn0], Paint()..color = const Color(0xFF374151));
      _drawPoly(canvas, [tIn0, tOut0, tOut1, tIn1], Paint()..color = topColor);
    }
  }

  void _draw3DPlane(
    Canvas canvas,
    Size size,
    double scale, {
    required double x,
    required double y,
    required double z,
    required double headingRad,
    required Color fuselage,
    required Color tail,
    required Color stripe,
    required AircraftSpec3D spec,
    bool selected = false,
    double scaleMul = 1.0,
    bool showGear = false,
  }) {
    _paintDetailedAircraft(
      canvas,
      (lx, ly, lz) {
        final ch = math.cos(headingRad);
        final sh = math.sin(headingRad);
        return _project(x + lx * ch - lz * sh, y + ly, z + lx * sh + lz * ch, size, scale);
      },
      spec: spec,
      fuselage: fuselage,
      tail: tail,
      stripe: stripe,
      selected: selected,
      uPerM: 0.056 * scaleMul,
      zoomFactor: zoom * scaleMul,
      drawGroundShadow: y < 1.2,
      shadowCenter: () => _project(x, 0.04, z, size, scale),
      showGear: showGear,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) * 0.0155 * zoom;
    final hasBay = airport.icao == 'RJTT';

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
      ..color = const Color(0xFF6B7280).withOpacity(0.28)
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
        Paint()..color = const Color(0xFF334155).withOpacity(0.92),
      );
      _drawBox(canvas, size, scale, 0, 0, -26, 62, 0.55, 1.0, const Color(0xFF64748B), const Color(0xFF475569), const Color(0xFF334155));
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
          ..color = const Color(0xFFCBD5E1).withOpacity(0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );

      final dashPaint = Paint()
        ..color = Colors.white.withOpacity(0.85)
        ..strokeWidth = 1.1;
      for (double z = -len / 2 + 1.8; z < len / 2 - 1.8; z += 2.2) {
        canvas.drawLine(rpt(0, z), rpt(0, z + 1.0), dashPaint);
      }

      for (final end in const [-1.0, 1.0]) {
        canvas.drawLine(rpt(-w / 2, end * (len / 2 + 0.1)), rpt(w / 2, end * (len / 2 + 0.1)), Paint()..color = const Color(0xFF10B981)..strokeWidth = 2.0);
        for (int a = 1; a <= 3; a++) {
          final z = end * (len / 2 + a * 0.9);
          canvas.drawLine(rpt(-w * 0.45, z), rpt(w * 0.45, z), Paint()..color = const Color(0xFFE5E7EB)..strokeWidth = 1.4);
        }
      }
    }

    // Per-airport collision-free aprons, ALL real terminals/concourses, gates, and ATC tower
    const cTop = Color(0xFFE2E8F0);
    const cSide = Color(0xFF94A3B8);
    const cGlass = Color(0xFF334155);
    const cDark = Color(0xFF1F242B);
    final fleet = airport.parkedFleet;

    double towerX = 0.0;
    double towerZ = 0.0;
    double towerH = 9.0;

    void placeFleetIf(int idx, double x, double z, double hdg, double bx, double bz, {double groupRotY = 0}) {
      if (idx < fleet.length) {
        _drawGateAircraft(canvas, size, scale, x: x, z: z, headingRad: hdg, livery: fleet[idx], bx: bx, bz: bz, groupRotY: groupRotY);
      }
    }

    if (airport.icao == 'KATL') {
      _drawRotApron(canvas, size, scale, 0, 0, 26.0, 17.5);
      _drawBox(canvas, size, scale, 0, 0, 0, 23.0, 0.9, 1.8, cDark, cGlass, cDark);
      _drawBox(canvas, size, scale, -10.6, 0, 0, 2.6, 2.3, 8.6, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, -10.6, 3.6, 0, 'DOM·T');
      const xs = [-6.8, -3.2, 0.4, 4.0, 7.6];
      const names = ['A', 'B', 'C', 'D', 'E'];
      for (int i = 0; i < xs.length; i++) {
        _drawBox(canvas, size, scale, xs[i], 0, 0, 1.6, 1.9, 11.4, cTop, cSide, cGlass);
        _drawTerminalLabel(canvas, size, scale, xs[i], 3.0, 0, names[i]);
      }
      _drawBox(canvas, size, scale, 11.2, 0, 0, 2.8, 2.35, 8.2, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, 11.2, 3.6, 0, 'INTL·F');
      placeFleetIf(0, -5.0, -4.6, -math.pi / 2, -6.0, -4.6);
      placeFleetIf(1, 2.2, 4.6, math.pi / 2, 1.2, 4.6);
      placeFleetIf(2, 5.8, -4.6, -math.pi / 2, 4.8, -4.6);
      placeFleetIf(3, 9.4, 4.4, math.pi / 2, 8.4, 4.4);
      towerX = -12.6; towerZ = 7.6; towerH = 9.8;
    } else if (airport.icao == 'OMDB') {
      final rot = -29.0 * math.pi / 180.0;
      _drawRotApron(canvas, size, scale, 0, 0, 20.5, 10.6, rotY: rot);
      final cr = math.cos(rot), sr = math.sin(rot);
      void drawDxb(double lx, double lz, double w, double d, double h, String lbl) {
        final wx = lx * cr + lz * sr;
        final wz = -lx * sr + lz * cr;
        _drawRotBox(canvas, size, scale, wx, 0, wz, w, h, d, cTop, cSide, cGlass, rotY: rot);
        _drawTerminalLabel(canvas, size, scale, lx, h + 1.4, lz, lbl, rotY: rot);
      }
      drawDxb(0.4, -0.2, 15.0, 1.4, 1.2, 'SPINE');
      drawDxb(-6.0, -1.6, 8.2, 2.5, 2.3, 'CONC A');
      drawDxb(0.4, 0.8, 9.0, 2.5, 2.3, 'T3·B');
      drawDxb(6.4, -0.8, 7.2, 2.5, 2.3, 'T1·C');
      drawDxb(-2.5, -4.6, 5.8, 1.9, 1.55, 'T2');
      placeFleetIf(0, -6.2, 2.1, math.pi, -6.2, -0.3, groupRotY: rot);
      placeFleetIf(1, -1.2, -3.2, 0, -1.2, -0.6, groupRotY: rot);
      placeFleetIf(2, 2.8, 3.8, math.pi, 2.8, 2.0, groupRotY: rot);
      placeFleetIf(3, 6.8, -3.8, 0, 6.8, -2.0, groupRotY: rot);
      towerX = 10.8; towerZ = 4.2; towerH = 9.4;
    } else if (airport.icao == 'KDFW') {
      _drawRotApron(canvas, size, scale, 0, 0, 20.5, 23.0);
      _drawBox(canvas, size, scale, 0, 0, 0, 2.0, 0.08, 22.5, cDark, cDark, cDark);
      const arcs = [
        (-4.2, -7.2, -1, 'TERM B'),
        (-4.2, 0.0, -1, 'TERM D'),
        (4.2, -7.2, 1, 'TERM A'),
        (4.2, 0.0, 1, 'TERM C'),
        (4.2, 7.2, 1, 'TERM E'),
      ];
      for (final a in arcs) {
        final start = a.$3 == -1 ? math.pi * 0.5 : -math.pi * 0.5;
        _drawHorseshoeArc(canvas, size, scale, cx: a.$1, cz: a.$2, radius: 2.75, thickness: 1.35, height: 1.9, startAngle: start, sweepAngle: math.pi);
        _drawTerminalLabel(canvas, size, scale, a.$1 + a.$3 * 0.9, 3.0, a.$2, a.$4);
      }
      placeFleetIf(0, -8.5, -7.2, math.pi * 0.5, -7.0, -7.2);
      placeFleetIf(1, -8.5, 0.0, math.pi * 0.5, -7.0, 0.0);
      placeFleetIf(2, 8.5, -7.2, -math.pi * 0.5, 7.0, -7.2);
      placeFleetIf(3, 8.5, 7.2, -math.pi * 0.5, 7.0, 7.2);
      towerX = -2.0; towerZ = 8.2; towerH = 9.8;
    } else if (airport.icao == 'KDEN') {
      _drawRotApron(canvas, size, scale, 0, 0.6, 20.8, 21.8);
      _drawBox(canvas, size, scale, 0, 0, 8.6, 15.5, 2.5, 3.6, const Color(0xFFF3F4F6), cSide, cGlass);
      for (int i = -3; i <= 3; i++) {
        final px = i * 2.15;
        final peak = _project(px, 4.9, 8.6, size, scale);
        _drawPoly(canvas, [_project(px - 1.0, 2.5, 6.8, size, scale), _project(px + 1.0, 2.5, 6.8, size, scale), peak], Paint()..color = const Color(0xFFF8FAFC));
        _drawPoly(canvas, [_project(px - 1.0, 2.5, 10.4, size, scale), _project(px + 1.0, 2.5, 10.4, size, scale), peak], Paint()..color = const Color(0xFFD1D5DB));
      }
      _drawTerminalLabel(canvas, size, scale, 0, 5.4, 8.6, 'JEPPESEN');
      _drawBox(canvas, size, scale, 0, 0, 0.2, 1.8, 0.9, 17.0, cDark, cDark, cDark);
      for (final c in [(3.0, 15.6, 'CONC A'), (-2.4, 18.2, 'CONC B'), (-7.8, 13.8, 'CONC C')]) {
        _drawBox(canvas, size, scale, 0, 0, c.$1, c.$2, 1.85, 1.8, cTop, cSide, cGlass);
        _drawTerminalLabel(canvas, size, scale, 0, 3.1, c.$1, c.$3);
      }
      placeFleetIf(0, -5.8, -5.2, math.pi, -5.8, -3.3);
      placeFleetIf(1, 5.8, -5.2, math.pi, 5.8, -3.3);
      placeFleetIf(2, -5.2, 0.3, math.pi, -5.2, 2.1);
      placeFleetIf(3, 5.2, 0.3, math.pi, 5.2, 2.1);
      towerX = 9.4; towerZ = 5.8; towerH = 9.8;
    } else if (airport.icao == 'LTFM') {
      _drawRotApron(canvas, size, scale, 0, 0.8, 23.0, 16.0);
      _drawBox(canvas, size, scale, 0, 0, 5.6, 19.0, 2.7, 4.4, const Color(0xFFE2E8F0), cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, 0, 4.4, 5.6, 'IST MAIN');
      const piers = [
        (-8.4, 0.6, 0.34, 7.2, 'A'),
        (-4.2, 0.8, 0.14, 7.0, 'B'),
        (0.0, 0.2, 0.0, 7.6, 'D'),
        (4.2, 0.8, -0.14, 7.0, 'F'),
        (8.4, 0.6, -0.34, 7.2, 'G'),
      ];
      for (final p in piers) {
        _drawRotBox(canvas, size, scale, p.$1, 0, p.$2, 1.55, 1.9, p.$4, cTop, cSide, cGlass, rotY: p.$3);
        _drawTerminalLabel(canvas, size, scale, p.$1, 2.9, p.$2, 'PIER ${p.$5}');
      }
      placeFleetIf(0, -6.8, -4.6, math.pi, -5.2, -2.5);
      placeFleetIf(1, -2.0, -4.8, math.pi, -0.4, -3.4);
      placeFleetIf(2, 2.4, -4.8, math.pi, 0.8, -3.4);
      placeFleetIf(3, 7.0, -4.6, math.pi, 5.2, -2.5);
      towerX = 10.6; towerZ = 7.4; towerH = 10.6;
    } else if (airport.icao == 'EGLL') {
      _drawRotApron(canvas, size, scale, -2.0, 0, 22.8, 15.2);
      _drawBox(canvas, size, scale, -11.0, 0, 0, 3.0, 2.7, 7.4, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, -11.0, 4.1, 0, 'T5A');
      _drawBox(canvas, size, scale, -7.2, 0, 0, 1.4, 1.85, 6.2, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, -7.2, 3.0, 0, 'T5B');
      _drawBox(canvas, size, scale, -4.0, 0, 0, 1.4, 1.85, 6.2, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, -4.0, 3.0, 0, 'T5C');
      _drawBox(canvas, size, scale, 3.2, 0, -2.6, 6.2, 2.15, 2.8, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, 3.2, 3.4, -2.6, 'T2');
      _drawBox(canvas, size, scale, 3.6, 0, 2.6, 5.8, 2.0, 2.6, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, 3.6, 3.3, 2.6, 'T3');
      _drawBox(canvas, size, scale, 3.2, 0, 0, 2.0, 1.0, 2.6, cDark, cGlass, cDark);
      // Terminal 4 — strictly south of Runway 09R/27L (z = +12.5)
      _drawRotApron(canvas, size, scale, 4.5, 17.5, 11.5, 6.0, color: const Color(0xFF4B525C));
      _drawBox(canvas, size, scale, 4.5, 0, 17.8, 7.2, 2.0, 2.4, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, 4.5, 3.3, 17.8, 'T4');
      placeFleetIf(0, -9.2, -4.2, math.pi, -9.2, -2.0);
      placeFleetIf(1, -5.6, -4.6, math.pi, -5.6, -2.8);
      placeFleetIf(2, 1.6, -5.4, math.pi, 1.6, -3.9);
      placeFleetIf(3, 5.2, 5.6, 0, 5.2, 3.9);
      towerX = 0.4; towerZ = 0.2; towerH = 9.8;
    } else if (airport.icao == 'VIDP') {
      _drawRotApron(canvas, size, scale, -0.5, -0.5, 22.0, 14.2);
      _drawBox(canvas, size, scale, -3.0, 0, 3.2, 13.5, 2.5, 3.6, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, -3.0, 4.0, 3.2, 'T3 INTL');
      for (final p in [(-7.2, -1.6, 0.22, 'PIER A'), (-3.0, -2.0, 0.0, 'PIER B'), (1.2, -1.6, -0.22, 'PIER C')]) {
        _drawRotBox(canvas, size, scale, p.$1, 0, p.$2, 1.6, 1.85, 6.4, cTop, cSide, cGlass, rotY: p.$3);
        _drawTerminalLabel(canvas, size, scale, p.$1, 2.9, p.$2, p.$4);
      }
      _drawBox(canvas, size, scale, 5.8, 0, -0.4, 5.0, 1.9, 2.6, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, 5.8, 3.2, -0.4, 'T2');
      _drawBox(canvas, size, scale, 7.6, 0, -5.2, 5.2, 1.8, 2.4, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, 7.6, 3.0, -5.2, 'T1 DOM');
      placeFleetIf(0, -8.8, -5.4, math.pi, -7.8, -3.6);
      placeFleetIf(1, -3.0, -5.6, math.pi, -3.0, -4.4);
      placeFleetIf(2, 1.8, -5.4, math.pi, 1.4, -3.6);
      placeFleetIf(3, 6.2, 3.6, 0, 5.8, 0.9);
      towerX = -10.0; towerZ = 0.5; towerH = 9.8;
    } else if (airport.icao == 'ZGGG') {
      _drawRotApron(canvas, size, scale, 0, 0, 20.5, 18.8);
      _drawBox(canvas, size, scale, 0, 0, 5.0, 13.0, 2.4, 3.0, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, 0, 3.8, 5.0, 'T1');
      for (final side in const [-1.0, 1.0]) {
        _drawRotBox(canvas, size, scale, side * 5.0, 0, 2.2, 6.2, 1.75, 1.5, cTop, cSide, cGlass, rotY: side * -0.25);
      }
      _drawBox(canvas, size, scale, 0, 0, -5.2, 13.0, 2.5, 3.2, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, 0, 3.9, -5.2, 'T2');
      for (final side in const [-1.0, 1.0]) {
        _drawRotBox(canvas, size, scale, side * 5.0, 0, -2.4, 6.2, 1.75, 1.5, cTop, cSide, cGlass, rotY: side * 0.25);
      }
      _drawBox(canvas, size, scale, 0, 0, 0, 2.0, 1.0, 7.6, cGlass, cSide, cGlass);
      placeFleetIf(0, -6.5, -0.4, math.pi, -6.5, -2.1);
      placeFleetIf(1, -2.8, 0.2, 0, -2.8, 1.8);
      placeFleetIf(2, 2.8, 0.2, 0, 2.8, 1.8);
      placeFleetIf(3, 6.5, -0.4, math.pi, 6.5, -2.1);
      towerX = -10.0; towerZ = 0.0; towerH = 8.2;
    } else if (airport.icao == 'RJTT') {
      _drawRotApron(canvas, size, scale, -0.4, 0.6, 18.8, 15.8);
      _drawRotBox(canvas, size, scale, -2.8, 0, -0.2, 2.6, 2.15, 10.6, cTop, cSide, cGlass, rotY: 0.14);
      _drawTerminalLabel(canvas, size, scale, -2.8, 3.5, -0.2, 'T1');
      _drawRotBox(canvas, size, scale, 3.8, 0, -0.6, 2.6, 2.15, 10.6, cTop, cSide, cGlass, rotY: 0.14);
      _drawTerminalLabel(canvas, size, scale, 3.8, 3.5, -0.6, 'T2');
      _drawRotBox(canvas, size, scale, -5.8, 0, 6.0, 6.4, 2.25, 2.4, cTop, cSide, cGlass, rotY: -0.1);
      _drawTerminalLabel(canvas, size, scale, -5.8, 3.6, 6.0, 'T3 INTL');
      placeFleetIf(0, -6.4, -1.6, -math.pi / 2, -4.2, -1.6);
      placeFleetIf(1, 0.4, -3.2, -math.pi / 2, 2.4, -3.2);
      placeFleetIf(2, 7.2, 1.0, math.pi / 2, 5.1, 1.0);
      placeFleetIf(3, -6.0, 3.2, 0, -5.8, 4.8);
      towerX = 0.6; towerZ = 4.8; towerH = 9.8;
    } else {
      // KLAX — U-shaped horseshoe loop + TBIT + T1–T8 + Theme Building
      _drawRotApron(canvas, size, scale, -0.2, 0, 23.6, 16.4);
      _drawHorseshoeArc(canvas, size, scale, cx: 2.5, cz: 0, radius: 6.8, thickness: 1.2, height: 0.12, startAngle: math.pi * 0.5, sweepAngle: math.pi, segments: 18, topColor: cDark, sideColor: cDark);
      _drawBox(canvas, size, scale, -7.8, 0, 0, 2.6, 2.45, 9.6, cTop, cSide, cGlass);
      _drawTerminalLabel(canvas, size, scale, -7.8, 3.9, 0, 'TBIT');
      for (final t in [(-2.5, 'T3'), (1.8, 'T2'), (6.1, 'T1')]) {
        _drawBox(canvas, size, scale, t.$1, 0, -4.6, 3.4, 1.9, 2.1, cTop, cSide, cGlass);
        _drawTerminalLabel(canvas, size, scale, t.$1, 3.0, -4.6, t.$2);
      }
      for (final t in [(-3.2, 'T4'), (0.8, 'T5'), (4.6, 'T6'), (8.2, 'T7/8')]) {
        _drawBox(canvas, size, scale, t.$1, 0, 4.6, 2.9, 1.9, 2.1, cTop, cSide, cGlass);
        _drawTerminalLabel(canvas, size, scale, t.$1, 3.0, 4.6, t.$2);
      }
      // Theme Building silhouette
      _drawBox(canvas, size, scale, 0.8, 1.6, 0, 2.4, 0.6, 2.4, const Color(0xFFF3F4F6), const Color(0xFFCBD5E1), const Color(0xFFE5E7EB));
      placeFleetIf(0, -10.8, -2.4, -math.pi / 2, -9.1, -2.4);
      placeFleetIf(1, -10.8, 2.4, -math.pi / 2, -9.1, 2.4);
      placeFleetIf(2, -0.4, -7.2, math.pi, -0.4, -5.6);
      placeFleetIf(3, 4.6, 7.2, 0, 4.6, 5.6);
      towerX = 4.2; towerZ = 0.2; towerH = 9.8;
    }

    // ATC Control Tower with rotating surface movement radar dish
    _drawBox(canvas, size, scale, towerX, 0, towerZ, 1.3, towerH, 1.3, const Color(0xFFE5E7EB), const Color(0xFF9CA3AF), const Color(0xFFD1D5DB));
    _drawBox(canvas, size, scale, towerX, towerH, towerZ, 2.4, 1.5, 2.4, const Color(0xFFF3F4F6), const Color(0xFF4B5563), const Color(0xFF374151));
    final rc = math.cos(radarAngle) * 1.1;
    final rs = math.sin(radarAngle) * 1.1;
    canvas.drawLine(_project(towerX - rc, towerH + 1.9, towerZ - rs, size, scale), _project(towerX + rc, towerH + 1.9, towerZ + rs, size, scale), Paint()..color = Colors.white..strokeWidth = 2.4);
    canvas.drawCircle(_project(towerX, towerH + 2.3, towerZ, size, scale), 2.5, Paint()..color = Colors.redAccent);

    // Live OpenSky aircraft with radial compression so all nearby flights stay visible
    final cosLat = math.cos(airport.lat * math.pi / 180.0);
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
            ..color = accent.withOpacity(isSel ? 0.8 : 0.45)
            ..strokeWidth = isSel ? 1.8 : 1.1,
        );
      }

      _draw3DPlane(
        canvas,
        size,
        scale,
        x: lx,
        y: altU,
        z: lz,
        headingRad: (fl.trueTrack ?? 0) * math.pi / 180.0,
        fuselage: accent,
        tail: isSel ? Colors.orange : const Color(0xFF374151),
        stripe: isSel ? Colors.white : const Color(0xFF1F242B),
        spec: resolveAircraftSpec3D(fl.typeCode, altM: fl.baroAltitude),
        selected: isSel,
      );

      final phaseIcon = phase == 'DEP' ? '↗ DEP' : phase == 'ARR' ? '↘ ARR' : phase == 'GND' ? '● GND' : '✈';
      final pos = _project(lx, altU + 1.5, lz, size, scale);
      final tp = TextPainter(
        text: TextSpan(
          text: '$phaseIcon ${fl.displayName}${fl.typeCode != null ? ' · ${fl.typeCode}' : ''}',
          style: TextStyle(
            color: accent,
            fontSize: isSel ? 10.5 : 8.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final padRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: pos, width: tp.width + 8, height: tp.height + 4),
        const Radius.circular(6),
      );
      canvas.drawRRect(padRect, Paint()..color = const Color(0xFF1F242B).withOpacity(0.88));
      canvas.drawRRect(
        padRect,
        Paint()
          ..color = accent.withOpacity(0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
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

void _drawPathPoly(Canvas canvas, List<Offset> pts, Paint fill, [Paint? stroke]) {
  if (pts.length < 3) return;
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 1; i < pts.length; i++) {
    p.lineTo(pts[i].dx, pts[i].dy);
  }
  p.close();
  canvas.drawPath(p, fill);
  if (stroke != null) canvas.drawPath(p, stroke);
}

Color _darken(Color c, double amt) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness - amt).clamp(0.0, 1.0)).toColor();
}

/// Sculpted multi-part 3D-projected aircraft painter matching the user's exact reference
/// models & blueprints (A350 bandit mask + curved sharklets + engine collar, B777-300ER
/// chisel APU tailcone + oversized GE90s + triple bogies, B747 smooth sculpted upper-deck
/// hump + staggered quads, A320/A321neo prominent flap-track canoes + bay doors, and
/// A380 full oval double-deck + double-sided wingtip fences + 20-wheel main gear).
void _paintDetailedAircraft(
  Canvas canvas,
  Offset Function(double lx, double ly, double lz) local, {
  required AircraftSpec3D spec,
  required Color fuselage,
  required Color tail,
  required Color stripe,
  required bool selected,
  required double uPerM,
  required double zoomFactor,
  bool drawGroundShadow = false,
  Offset Function()? shadowCenter,
  bool showGear = false,
  Color? engineCollar,
  Color? upperFuselage,
}) {
  final len = math.max(1.0, spec.lengthM * uPerM);
  final span = math.max(1.1, spec.wingspanM * uPerM);
  final halfSpan = span * 0.5;
  final fuseR = math.max(0.14, (spec.fuselageWidthM * 0.5) * uPerM * 1.18);
  final tailH = math.max(0.6, spec.tailHeightM * uPerM);
  final isProp = spec.engineType == 'turboprop' || spec.engineType == 'piston';
  final isHeli = spec.engineType == 'rotor';
  final isFighter = spec.engineType == 'fighter';
  final isHeavy = spec.lengthM >= 55;
  final isA380 = spec.upperDeck == 'a380-full';
  final isB747 = spec.upperDeck == 'b747-hump';
  final isB777 = spec.typeCode.startsWith('B77');
  final isA350 = spec.typeCode.startsWith('A35');
  final bodyTop = fuselage;
  final bodyShade = _darken(fuselage, 0.16);
  final wingColor = _darken(fuselage, 0.05);
  final wingStroke = Paint()
    ..color = _darken(fuselage, 0.30).withOpacity(0.55)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.7;
  final sweepZ = math.tan(spec.wingSweepDeg * math.pi / 180.0) * halfSpan;
  final dihedral = isProp ? 0.02 : (isA350 || spec.typeCode.startsWith('B78') ? 0.11 : 0.08) * halfSpan;
  final fuseBaseY = showGear ? fuseR * 1.52 : fuseR * 0.78;

  if (drawGroundShadow && shadowCenter != null) {
    final sc = shadowCenter();
    canvas.drawOval(
      Rect.fromCenter(center: sc, width: span * 6.4 * zoomFactor, height: len * 3.5 * zoomFactor),
      Paint()..color = Colors.black.withOpacity(0.24),
    );
  }

  // Helicopter silhouette
  if (isHeli) {
    final cabinPts = [
      local(-fuseR, fuseBaseY, -len * 0.35),
      local(0, fuseBaseY + fuseR * 0.55, -len * 0.45),
      local(fuseR, fuseBaseY, -len * 0.35),
      local(fuseR * 0.9, fuseBaseY, len * 0.12),
      local(0, fuseBaseY + fuseR * 0.15, len * 0.58),
      local(-fuseR * 0.9, fuseBaseY, len * 0.12),
    ];
    _drawPathPoly(canvas, cabinPts, Paint()..color = bodyTop, wingStroke);
    _drawPathPoly(
      canvas,
      [local(-fuseR * 0.75, fuseBaseY + fuseR * 0.4, -len * 0.32), local(fuseR * 0.75, fuseBaseY + fuseR * 0.4, -len * 0.32), local(fuseR * 0.65, fuseBaseY + fuseR * 0.72, -len * 0.08), local(-fuseR * 0.65, fuseBaseY + fuseR * 0.72, -len * 0.08)],
      Paint()..color = const Color(0xFF1F2937),
    );
    _drawPathPoly(
      canvas,
      [local(0, fuseBaseY, len * 0.42), local(0, fuseBaseY + tailH * 0.55, len * 0.6), local(0, fuseBaseY + tailH * 0.45, len * 0.48)],
      Paint()..color = tail,
    );
    final rotorP = Paint()
      ..color = const Color(0xFF111827)
      ..strokeWidth = 2.2 * zoomFactor.clamp(0.7, 2.2);
    canvas.drawLine(local(-halfSpan * 1.1, fuseBaseY + fuseR * 1.1, -len * 0.08), local(halfSpan * 1.1, fuseBaseY + fuseR * 1.1, -len * 0.08), rotorP);
    canvas.drawLine(local(0, fuseBaseY + fuseR * 1.1, -len * 0.08 - halfSpan * 1.1), local(0, fuseBaseY + fuseR * 1.1, -len * 0.08 + halfSpan * 1.1), rotorP);
    return;
  }

  // Detailed multi-bogie landing gear with chrome oleo piston, bay doors & silver hubs
  void drawBogie(double gx, double gz, int wheelPairs, double wheelR, double sideSign) {
    final tireP = Paint()..color = const Color(0xFF0B0F17);
    final hubP = Paint()..color = const Color(0xFFD1D5DB);
    final strutP = Paint()
      ..color = const Color(0xFF94A3B8)
      ..strokeWidth = (1.7 * zoomFactor).clamp(1.0, 3.2);
    final braceP = Paint()
      ..color = const Color(0xFF64748B)
      ..strokeWidth = (1.1 * zoomFactor).clamp(0.8, 2.0);
    // Strut + diagonal side-stay brace
    canvas.drawLine(local(gx, fuseBaseY * 0.72, gz), local(gx, wheelR * 0.25, gz), strutP);
    if (sideSign != 0) {
      canvas.drawLine(
        local(gx - sideSign * fuseR * 0.18, fuseBaseY * 0.65, gz),
        local(gx, fuseBaseY * 0.28, gz),
        braceP,
      );
      // Hinged open gear bay door
      _drawPathPoly(
        canvas,
        [
          local(gx + sideSign * fuseR * 0.12, fuseBaseY * 0.72, gz - len * 0.03),
          local(gx + sideSign * fuseR * 0.12, fuseBaseY * 0.72, gz + len * 0.03),
          local(gx + sideSign * fuseR * 0.16, fuseBaseY * 0.28, gz + len * 0.03),
          local(gx + sideSign * fuseR * 0.16, fuseBaseY * 0.28, gz - len * 0.03),
        ],
        Paint()..color = bodyShade.withOpacity(0.92),
        wingStroke,
      );
    }
    final rPx = (wheelR * 9.5 * zoomFactor).clamp(1.3, 4.4);
    for (int i = 0; i < wheelPairs; i++) {
      final oz = (i - (wheelPairs - 1) / 2.0) * wheelR * 2.2;
      for (final side in const [-1.0, 1.0]) {
        final wp = local(gx + side * wheelR * 0.9, 0.0, gz + oz);
        canvas.drawCircle(wp, rPx, tireP);
        canvas.drawCircle(wp, rPx * 0.45, hubP);
      }
    }
  }

  if (showGear) {
    final wR = isHeavy ? 0.056 : 0.036;
    drawBogie(0, -len * 0.35, 1, wR * 0.76, 0);
    final wingPairs = (isB777 || spec.typeCode == 'A35K') ? 3 : (isHeavy ? 2 : 1);
    final gx = math.max(fuseR * 1.25, halfSpan * 0.21);
    drawBogie(-gx, len * 0.03, wingPairs, wR, -1);
    drawBogie(gx, len * 0.03, wingPairs, wR, 1);
    // Authentic extra inboard BODY landing gear trucks on A380 & B747
    if (isA380 || isB747) {
      drawBogie(-fuseR * 0.56, len * 0.075, isA380 ? 3 : 2, wR, -1);
      drawBogie(fuseR * 0.56, len * 0.075, isA380 ? 3 : 2, wR, 1);
    }
  }

  final rootZ = isFighter ? -len * 0.05 : -len * 0.12;
  final rootChord = len * (isFighter ? 0.42 : isProp ? 0.15 : (isA380 ? 0.26 : 0.24));
  final kinkChord = rootChord * 0.72;
  final tipChord = rootChord * (spec.wingletStyle == 'raked' ? 0.15 : isProp ? 0.55 : 0.22);
  final wingY = fuseBaseY + (spec.wingMount == 'high' ? fuseR * 0.72 : -fuseR * 0.32);

  // Horizontal stabilizers
  final hY = spec.tailType == 't-tail' ? fuseBaseY + tailH * 0.88 : fuseBaseY + fuseR * 0.2;
  final hSpan = halfSpan * (spec.tailType == 't-tail' ? 0.34 : 0.4);
  for (final side in const [-1.0, 1.0]) {
    _drawPathPoly(
      canvas,
      [
        local(0, hY, len * 0.33),
        local(side * hSpan, hY + (spec.tailType == 't-tail' ? 0.0 : 0.09 * hSpan), len * 0.46),
        local(side * hSpan, hY + (spec.tailType == 't-tail' ? 0.0 : 0.09 * hSpan), len * 0.51),
        local(0, hY, len * 0.47),
      ],
      Paint()..color = wingColor,
      wingStroke,
    );
  }

  // Sculpted wings with Yehudi trailing-edge crank + prominent tapered flap-track canoes
  for (final side in const [-1.0, 1.0]) {
    final tipX = side * halfSpan;
    final tipY = wingY + dihedral;
    final kinkX = side * halfSpan * 0.33;
    final kinkY = wingY + dihedral * 0.28;
    final kinkZ = rootZ + sweepZ * 0.33;
    _drawPathPoly(
      canvas,
      [
        local(0, wingY, rootZ),
        local(kinkX, kinkY, kinkZ),
        local(tipX, tipY, rootZ + sweepZ),
        local(tipX, tipY, rootZ + sweepZ + tipChord),
        local(kinkX, kinkY, kinkZ + kinkChord),
        local(0, wingY, rootZ + rootChord),
      ],
      Paint()..color = wingColor,
      wingStroke,
    );

    // Prominent tapered flap-track canoe fairings (matching A321neo underside & B777 blueprint)
    if (!isProp && !isFighter) {
      final canoes = isHeavy ? 4 : 3;
      for (int c = 1; c <= canoes; c++) {
        final t = 0.16 + (c - 0.65) * (0.64 / canoes);
        final cx = side * halfSpan * t;
        final cy = wingY + dihedral * t - fuseR * 0.18;
        final localChord = t < 0.33
            ? rootChord + (kinkChord - rootChord) * (t / 0.33)
            : kinkChord + (tipChord - kinkChord) * ((t - 0.33) / 0.67);
        final cz = rootZ + sweepZ * t + localChord * 0.90;
        canvas.drawLine(
          local(cx, cy, cz - localChord * 0.12),
          local(cx, cy, cz + localChord * 0.30),
          Paint()
            ..color = _darken(fuselage, 0.34)
            ..strokeWidth = (2.1 * zoomFactor).clamp(1.0, 4.2)
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // Authentic wingtips matching exact user references
    if (isA380) {
      // Iconic A380 vertical DOUBLE-SIDED wingtip fence!
      final fH = halfSpan * 0.12;
      _drawPathPoly(
        canvas,
        [
          local(tipX, tipY - fH * 0.42, rootZ + sweepZ + tipChord * 0.15),
          local(tipX, tipY + fH * 0.72, rootZ + sweepZ + tipChord * 0.35),
          local(tipX, tipY + fH * 0.72, rootZ + sweepZ + tipChord * 1.15),
          local(tipX, tipY - fH * 0.42, rootZ + sweepZ + tipChord * 0.95),
        ],
        Paint()..color = tail,
        wingStroke,
      );
    } else if (spec.wingletStyle == 'cant' || spec.wingletStyle == 'sharklet') {
      final wlH = halfSpan * (spec.wingletStyle == 'cant' ? 0.20 : 0.15);
      final cantX = side * (halfSpan + wlH * 0.42);
      final p0 = local(tipX, tipY, rootZ + sweepZ);
      final pMid = local(side * (halfSpan + wlH * 0.16), tipY + wlH * 0.45, rootZ + sweepZ + tipChord * 0.55);
      final pTip = local(cantX, tipY + wlH, rootZ + sweepZ + tipChord * 1.28);
      final pTrail = local(tipX, tipY, rootZ + sweepZ + tipChord);
      final path = Path()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(pMid.dx, pMid.dy, pTip.dx, pTip.dy)
        ..lineTo(pTrail.dx, pTrail.dy)
        ..close();
      canvas.drawPath(path, Paint()..color = tail);
      canvas.drawPath(path, wingStroke);
    } else if (spec.wingletStyle == 'raked') {
      _drawPathPoly(
        canvas,
        [
          local(tipX, tipY, rootZ + sweepZ),
          local(side * (halfSpan * 1.18), tipY + dihedral * 0.38, rootZ + sweepZ * 1.26),
          local(side * (halfSpan * 1.18), tipY + dihedral * 0.38, rootZ + sweepZ * 1.26 + tipChord * 0.22),
          local(tipX, tipY, rootZ + sweepZ + tipChord),
        ],
        Paint()..color = bodyTop,
        wingStroke,
      );
    } else if (spec.wingletStyle == 'split') {
      final wlH = halfSpan * 0.15;
      _drawPathPoly(
        canvas,
        [
          local(tipX, tipY, rootZ + sweepZ),
          local(side * (halfSpan + wlH * 0.22), tipY + wlH, rootZ + sweepZ + tipChord * 0.9),
          local(tipX, tipY, rootZ + sweepZ + tipChord),
        ],
        Paint()..color = tail,
      );
      _drawPathPoly(
        canvas,
        [
          local(tipX, tipY, rootZ + sweepZ + tipChord * 0.4),
          local(side * (halfSpan + wlH * 0.16), tipY - wlH * 0.55, rootZ + sweepZ + tipChord * 0.95),
          local(tipX, tipY, rootZ + sweepZ + tipChord),
        ],
        Paint()..color = tail,
      );
    }

    canvas.drawCircle(
      local(tipX, tipY, rootZ + sweepZ + 0.02),
      (1.3 * zoomFactor).clamp(0.9, 2.8),
      Paint()..color = side < 0 ? Colors.redAccent : Colors.greenAccent,
    );
  }

  // Detailed Turbofan Nacelles (metallic lip + optional blue collar + fan blade spokes + exhaust core plug)
  final engR = math.max(0.08, (spec.engineDiameterM * 0.5) * uPerM * 1.16);
  void drawEngine(double ex, double ey, double ez) {
    final front = local(ex, ey, ez - engR * 1.32);
    final collarPt = local(ex, ey, ez - engR * 0.72);
    final back = local(ex, ey, ez + engR * 1.35);
    final plugPt = local(ex, ey, ez + engR * 1.85);
    final rPx = (engR * 8.6 * zoomFactor).clamp(2.2, 20.0);

    // Pylon strut joining wing
    canvas.drawLine(
      local(ex, ey + engR * 0.65, ez),
      local(ex, ey + engR * 1.75, ez + engR * 0.7),
      Paint()
        ..color = _darken(fuselage, 0.22)
        ..strokeWidth = (rPx * 0.34).clamp(1.2, 5.0),
    );
    // Exhaust core cone plug
    canvas.drawLine(
      back,
      plugPt,
      Paint()
        ..color = const Color(0xFF334155)
        ..strokeWidth = rPx * 0.9
        ..strokeCap = StrokeCap.round,
    );
    // Outer cowling body
    canvas.drawLine(
      front,
      back,
      Paint()
        ..color = _darken(fuselage, 0.08)
        ..strokeWidth = rPx * 1.86
        ..strokeCap = StrokeCap.round,
    );
    if (engineCollar != null) {
      canvas.drawCircle(collarPt, rPx * 0.96, Paint()..color = engineCollar);
    }
    // Exhaust ring
    canvas.drawCircle(
      back,
      rPx * (spec.chevrons ? 0.76 : 0.64),
      Paint()..color = spec.chevrons ? const Color(0xFF475569) : const Color(0xFF1F2937),
    );
    // Metallic rounded intake lip + dark throat + radial fan blades + spiral white spinner
    canvas.drawCircle(front, rPx * 0.96, Paint()..color = const Color(0xFFE5E7EB));
    canvas.drawCircle(front, rPx * 0.74, Paint()..color = const Color(0xFF0B1220));
    final bladeP = Paint()
      ..color = const Color(0xFF64748B)
      ..strokeWidth = (rPx * 0.1).clamp(0.5, 1.5);
    for (int i = 0; i < 8; i++) {
      final a = (i / 8) * math.pi * 2;
      canvas.drawLine(
        front,
        front + Offset(math.cos(a) * rPx * 0.72, math.sin(a) * rPx * 0.72),
        bladeP,
      );
    }
    canvas.drawCircle(front, rPx * 0.22, Paint()..color = const Color(0xFF0F172A));
    canvas.drawCircle(front, rPx * 0.1, Paint()..color = Colors.white);
    if (spec.engineType == 'turboprop') {
      canvas.drawLine(
        local(ex - engR * 2.2, ey, ez - engR * 1.45),
        local(ex + engR * 2.2, ey, ez - engR * 1.45),
        Paint()
          ..color = const Color(0xFFF3F4F6)
          ..strokeWidth = (1.6 * zoomFactor).clamp(1.0, 3.0),
      );
    }
  }

  if (spec.engineMount == 'underwing') {
    final stations = spec.engineCount == 4 ? const [-0.62, -0.32, 0.32, 0.62] : const [-0.33, 0.33];
    for (final rel in stations) {
      final fwd = spec.engineCount == 4 ? (rel.abs() < 0.4 ? -engR * 0.55 : -engR * 0.15) : -engR * 0.35;
      drawEngine(
        rel * halfSpan,
        wingY + dihedral * rel.abs() - engR * 1.24,
        rootZ + sweepZ * rel.abs() + fwd,
      );
    }
  } else if (spec.engineMount == 'trijet') {
    drawEngine(-0.35 * halfSpan, wingY - engR * 1.22, rootZ + sweepZ * 0.35 - engR * 0.2);
    drawEngine(0.35 * halfSpan, wingY - engR * 1.22, rootZ + sweepZ * 0.35 - engR * 0.2);
    drawEngine(0, fuseBaseY + fuseR * 1.15, len * 0.35);
  } else if (spec.engineMount == 'rear') {
    for (final side in const [-1.0, 1.0]) {
      drawEngine(side * (fuseR + engR * 0.9), fuseBaseY + fuseR * 0.28, len * 0.26);
    }
  }

  // Sculpted per-type fuselage hull (B777 chisel tailcone, A350 drooping nose, A380 oval double-deck, B747 smooth hump)
  final noseY = isA350 ? fuseBaseY - fuseR * 0.22 : (isB747 ? fuseBaseY - fuseR * 0.20 : fuseBaseY - fuseR * 0.12);
  final tailY = isB777 ? fuseBaseY + fuseR * 0.28 : fuseBaseY + fuseR * 0.24;
  final noseTip = local(0, noseY, -len * (isA350 ? 0.55 : 0.54));
  final tailTip = local(0, tailY, len * 0.54);
  final deckBoost = isA380 ? 1.22 : 1.0;

  final hullLeft = [
    noseTip,
    local(-fuseR * 0.60, fuseBaseY, -len * 0.42),
    local(-fuseR, fuseBaseY, -len * 0.22),
    local(-fuseR, fuseBaseY, len * 0.24),
    local(-fuseR * (isB777 ? 0.32 : 0.55), fuseBaseY + fuseR * 0.12, len * 0.44),
    tailTip,
  ];
  final hullRight = [
    noseTip,
    local(fuseR * 0.60, fuseBaseY, -len * 0.42),
    local(fuseR, fuseBaseY, -len * 0.22),
    local(fuseR, fuseBaseY, len * 0.24),
    local(fuseR * (isB777 ? 0.32 : 0.55), fuseBaseY + fuseR * 0.12, len * 0.44),
    tailTip,
  ];
  _drawPathPoly(canvas, [...hullLeft, ...hullRight.reversed], Paint()..color = bodyTop, wingStroke);

  // Shaded belly + optional upper-deck painted crown (e.g., KLM sky-blue B747 upper deck!)
  canvas.drawLine(
    local(0, fuseBaseY - fuseR * 0.42, -len * 0.42),
    local(0, fuseBaseY - fuseR * 0.30, len * 0.38),
    Paint()
      ..color = bodyShade.withOpacity(0.55)
      ..strokeWidth = (fuseR * 9.5 * zoomFactor).clamp(1.6, 12.0)
      ..strokeCap = StrokeCap.round,
  );
  if (upperFuselage != null && !isFighter && !isProp) {
    final capPts = isB747
        ? [
            noseTip,
            local(0, fuseBaseY + fuseR * 0.55, -len * 0.42),
            local(0, fuseBaseY + fuseR * 1.48, -len * 0.30),
            local(0, fuseBaseY + fuseR * 1.48, -len * 0.16),
            local(0, fuseBaseY + fuseR * 1.05, 0.0),
            local(0, fuseBaseY + fuseR * 0.92, len * 0.34),
            local(0, fuseBaseY + fuseR * 0.26, len * 0.48),
            local(0, fuseBaseY + fuseR * 0.08, -len * 0.42),
          ]
        : [
            local(0, fuseBaseY + fuseR * 0.2, -len * 0.42),
            local(0, fuseBaseY + fuseR * 0.98 * deckBoost, -len * 0.24),
            local(0, fuseBaseY + fuseR * 0.98 * deckBoost, len * 0.24),
            local(0, fuseBaseY + fuseR * 0.2, len * 0.42),
          ];
    _drawPathPoly(canvas, capPts, Paint()..color = upperFuselage);
  } else if (isA380) {
    // Full-length oval double-deck upper crown
    _drawPathPoly(
      canvas,
      [
        local(0, fuseBaseY + fuseR * 0.4, -len * 0.42),
        local(0, fuseBaseY + fuseR * 1.42, -len * 0.30),
        local(0, fuseBaseY + fuseR * 1.48, len * 0.22),
        local(0, fuseBaseY + fuseR * 0.85, len * 0.42),
        local(0, fuseBaseY + fuseR * 0.3, len * 0.35),
      ],
      Paint()..color = bodyTop,
      wingStroke,
    );
  } else if (isB747) {
    // Smooth aerodynamic B747 hump fairing (NO blunt cylinder edge!)
    _drawPathPoly(
      canvas,
      [
        local(0, fuseBaseY + fuseR * 0.35, -len * 0.42),
        local(0, fuseBaseY + fuseR * 1.42, -len * 0.32),
        local(0, fuseBaseY + fuseR * 1.44, -len * 0.14),
        local(0, fuseBaseY + fuseR * 0.82, len * 0.04),
        local(0, fuseBaseY + fuseR * 0.35, len * 0.04),
      ],
      Paint()..color = bodyTop,
      wingStroke,
    );
  }

  // Cheatline stripe & twin rows of crisp cabin windows (upper + lower deck!)
  canvas.drawLine(
    local(0, fuseBaseY + fuseR * 0.08, -len * 0.36),
    local(0, fuseBaseY + fuseR * 0.08, len * 0.34),
    Paint()
      ..color = stripe
      ..strokeWidth = (1.6 * zoomFactor).clamp(0.9, 3.6),
  );
  if (!isFighter && !isProp) {
    final winPaint = Paint()..color = const Color(0xFF0F172A).withOpacity(0.8);
    for (double t = -0.30; t <= 0.28; t += 0.055) {
      canvas.drawCircle(local(-fuseR * 0.94, fuseBaseY + fuseR * 0.30, len * t), (0.85 * zoomFactor).clamp(0.5, 1.9), winPaint);
      canvas.drawCircle(local(fuseR * 0.94, fuseBaseY + fuseR * 0.30, len * t), (0.85 * zoomFactor).clamp(0.5, 1.9), winPaint);
      if (isA380 || (isB747 && t >= -0.30 && t <= -0.10)) {
        canvas.drawCircle(local(-fuseR * 0.78, fuseBaseY + fuseR * 0.92, len * t), (0.8 * zoomFactor).clamp(0.45, 1.75), winPaint);
        canvas.drawCircle(local(fuseR * 0.78, fuseBaseY + fuseR * 0.92, len * t), (0.8 * zoomFactor).clamp(0.45, 1.75), winPaint);
      }
    }
  }

  // Cockpit windshield + iconic wrap-around A350/A339/A320neo black bandit mask
  final cockZ = isB747 ? -len * 0.36 : -len * 0.42;
  final cockY = isB747 ? fuseBaseY + fuseR * 1.15 : fuseBaseY + fuseR * (isA380 ? 0.80 : 0.44);
  if (spec.cockpitMask) {
    for (final side in const [-1.0, 1.0]) {
      canvas.drawLine(
        local(side * fuseR * 0.76, cockY - fuseR * 0.02, cockZ + len * 0.032),
        local(0, cockY + fuseR * 0.06, cockZ - len * 0.012),
        Paint()
          ..color = const Color(0xFF080B12)
          ..strokeWidth = (4.0 * zoomFactor).clamp(2.4, 9.2)
          ..strokeCap = StrokeCap.round,
      );
    }
  } else {
    canvas.drawLine(
      local(-fuseR * 0.52, cockY, cockZ + len * 0.02),
      local(fuseR * 0.52, cockY, cockZ + len * 0.02),
      Paint()
        ..color = const Color(0xFF0F172A)
        ..strokeWidth = (2.6 * zoomFactor).clamp(1.5, 5.6)
        ..strokeCap = StrokeCap.round,
    );
  }

  // Vertical tail fin(s) with smooth dorsal root fillet
  if (spec.tailType == 'twin-fin') {
    for (final side in const [-1.0, 1.0]) {
      _drawPathPoly(
        canvas,
        [
          local(side * fuseR * 0.65, fuseBaseY + fuseR * 0.3, len * 0.28),
          local(side * fuseR * 0.65, fuseBaseY + fuseR * 0.3, len * 0.5),
          local(side * fuseR * 1.1, fuseBaseY + tailH, len * 0.54),
          local(side * fuseR * 0.9, fuseBaseY + tailH * 0.9, len * 0.38),
        ],
        Paint()..color = tail,
        wingStroke,
      );
    }
  } else {
    _drawPathPoly(
      canvas,
      [
        local(0, fuseBaseY + fuseR * 0.42, len * 0.20),
        local(0, fuseBaseY + fuseR * 0.55, len * 0.30),
        local(0, fuseBaseY + tailH * 0.96, len * 0.40),
        local(0, fuseBaseY + tailH, len * 0.56),
        local(0, fuseBaseY + fuseR * 0.28, len * 0.52),
      ],
      Paint()..color = tail,
      wingStroke,
    );
  }

  if (selected) {
    canvas.drawCircle(
      local(0, 0.1, 0),
      18 * zoomFactor,
      Paint()
        ..color = Colors.amberAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }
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
    'A339', 'A20N', 'B38M', 'B738', 'MD11', 'CRJ9', 'E190', 'AT76',
    'F18', 'C172', 'H145',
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
    final uPerM = (4.2 / maxDim) * zoom;
    final scale = math.min(size.width, size.height) * 0.145;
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
      return Offset(size.width / 2 + rx * scale * persp, size.height * 0.56 - ry * scale * persp);
    }

    // Subtle studio grid
    final gridP = Paint()
      ..color = const Color(0xFF6B7280).withOpacity(0.28)
      ..strokeWidth = 0.8;
    for (int g = -4; g <= 4; g++) {
      canvas.drawLine(project(g.toDouble(), -0.05, -4), project(g.toDouble(), -0.05, 4), gridP);
      canvas.drawLine(project(-4, -0.05, g.toDouble()), project(4, -0.05, g.toDouble()), gridP);
    }

    // Showcase liveries matching user's 5 reference photos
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
    }

    final onStand = mode == 'stand';
    if (onStand) {
      final isSilver = spec.typeCode == 'A388' || spec.typeCode == 'B77W' || spec.typeCode == 'A21N';
      final baseTop = isSilver ? const Color(0xFFCBD5E1) : const Color(0xFF5C1720);
      final baseSide = isSilver ? const Color(0xFF94A3B8) : const Color(0xFF3D0E14);
      // Beveled pedestal base
      _drawPathPoly(
        canvas,
        [project(-0.85, 0, -0.55), project(0.85, 0, -0.55), project(1.05, 0, 1.05), project(-1.05, 0, 1.05)],
        Paint()..color = baseSide,
      );
      _drawPathPoly(
        canvas,
        [project(-0.72, 0.22, -0.42), project(0.72, 0.22, -0.42), project(0.88, 0.22, 0.88), project(-0.88, 0.22, 0.88)],
        Paint()..color = baseTop,
      );
      // Swept curved brushed-aluminum stand arm
      final p0 = project(0, 0.20, 0.55);
      final p1 = project(0, 0.72, 0.28);
      final p2 = project(0, 1.12, -0.05);
      final arm = Path()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(p1.dx, p1.dy, p2.dx, p2.dy);
      canvas.drawPath(
        arm,
        Paint()
          ..color = const Color(0xFFD4DBE3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.0 * zoom.clamp(0.7, 1.5)
          ..strokeCap = StrokeCap.round,
      );
    }

    _paintDetailedAircraft(
      canvas,
      (lx, ly, lz) {
        if (!onStand) return project(lx, ly, lz);
        // Gentle +7° museum display takeoff pitch!
        const pRad = 0.12;
        final cp2 = math.cos(pRad), sp2 = math.sin(pRad);
        return project(lx, ly * cp2 - lz * sp2 + 1.02, ly * sp2 + lz * cp2);
      },
      spec: spec,
      fuselage: fuselageColor,
      tail: tailColor,
      stripe: stripeColor,
      selected: false,
      uPerM: uPerM,
      zoomFactor: 1.9 * zoom,
      drawGroundShadow: true,
      shadowCenter: () => project(0, 0.0, 0),
      showGear: mode != 'flight',
      engineCollar: collar,
      upperFuselage: upper,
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
