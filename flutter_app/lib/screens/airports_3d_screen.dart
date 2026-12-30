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

  const Airports3DScreen({
    super.key,
    required this.states,
    required this.openSky,
    required this.weatherService,
    required this.onRefresh,
    required this.onOpenRadar,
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
    _radarAnim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _loadAirportData();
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
        widget.openSky.fetchAirportFlights(airportIcao: _airport.icao, arrivals: false).catchError((_) => <OpenSkyFlight>[]),
        widget.openSky.fetchAirportFlights(airportIcao: _airport.icao, arrivals: true).catchError((_) => <OpenSkyFlight>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _depBoard = results[0].take(16).toList();
        _arrBoard = results[1].take(16).toList();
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
              ? 'No recent arrivals logged for ${_airport.iata}.'
              : 'No recent departures logged for ${_airport.iata}.',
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
        final ts = isArrival ? fl.lastSeen : fl.firstSeen;
        final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000, isUtc: true);
        final hhmm = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}Z';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF2D333C),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF4B5563)),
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
                    Text(
                      (fl.callsign?.trim().isNotEmpty ?? false) ? fl.callsign!.trim() : fl.icao24.toUpperCase(),
                      style: monoStyle(fontSize: 12, color: Colors.white),
                    ),
                    Text(
                      '${fl.estDepartureAirport ?? '????'} → ${fl.estArrivalAirport ?? '????'}',
                      style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              Text(hhmm, style: monoStyle(fontSize: 11, color: const Color(0xFFE5E7EB))),
            ],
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
          _project(-36, -0.02, -36, size, scale),
          _project(36, -0.02, -36, size, scale),
          _project(36, -0.02, -19, size, scale),
          _project(-36, -0.02, -19, size, scale),
        ],
        Paint()..color = const Color(0xFF3F4651).withOpacity(0.9),
      );
    }

    for (final rwy in airport.runways) {
      final len = rwy.lengthM / 100.0;
      const w = 1.05;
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

    // Concrete Apron & yellow taxi lines
    _drawPoly(
      canvas,
      [_project(-16, 0.03, -7, size, scale), _project(16, 0.03, -7, size, scale), _project(16, 0.03, 9, size, scale), _project(-16, 0.03, 9, size, scale)],
      Paint()..color = const Color(0xFF6B7280),
    );
    canvas.drawLine(_project(-15, 0.05, -2.5, size, scale), _project(15, 0.05, -2.5, size, scale), Paint()..color = const Color(0xFFFACC15)..strokeWidth = 1.4);

    // Structured per-airport terminal architecture (grey concrete & charcoal glass)
    if (airport.icao == 'KATL') {
      _drawBox(canvas, size, scale, 0, 0, 3.0, 2.8, 2.0, 16, const Color(0xFFD1D5DB), const Color(0xFF6B7280), const Color(0xFF4B5563));
      for (final z in const [-3.5, 1.5, 6.5]) {
        _drawBox(canvas, size, scale, 0, 0, z, 15, 1.9, 1.9, const Color(0xFFD1D5DB), const Color(0xFF6B7280), const Color(0xFF374151));
      }
    } else if (airport.icao == 'KDFW' || airport.icao == 'KLAX') {
      _drawBox(canvas, size, scale, -9.0, 0, 2.0, 3.8, 2.6, 12.0, const Color(0xFFD1D5DB), const Color(0xFF6B7280), const Color(0xFF4B5563));
      _drawBox(canvas, size, scale, 3.0, 0, 7.2, 12.0, 2.1, 2.6, const Color(0xFFD1D5DB), const Color(0xFF6B7280), const Color(0xFF374151));
      _drawBox(canvas, size, scale, 3.0, 0, -2.8, 12.0, 2.1, 2.6, const Color(0xFFD1D5DB), const Color(0xFF6B7280), const Color(0xFF374151));
    } else if (airport.icao == 'KDEN') {
      _drawBox(canvas, size, scale, 0, 0, 7.0, 20, 2.8, 4.0, const Color(0xFFE5E7EB), const Color(0xFF6B7280), const Color(0xFF4B5563));
      for (int i = -2; i <= 2; i++) {
        final px = i * 3.5;
        final peak = _project(px, 5.2, 7.0, size, scale);
        _drawPoly(canvas, [_project(px - 1.6, 2.8, 5.2, size, scale), _project(px + 1.6, 2.8, 5.2, size, scale), peak], Paint()..color = const Color(0xFFF3F4F6));
        _drawPoly(canvas, [_project(px - 1.6, 2.8, 8.8, size, scale), _project(px + 1.6, 2.8, 8.8, size, scale), peak], Paint()..color = const Color(0xFFD1D5DB));
      }
      for (final cz in const [2.2, -3.2]) {
        _drawBox(canvas, size, scale, 0, 0, cz, 16, 1.8, 1.8, const Color(0xFFD1D5DB), const Color(0xFF6B7280), const Color(0xFF374151));
      }
    } else {
      _drawBox(canvas, size, scale, 0, 0, 5.8, 21, 3.0, 4.2, const Color(0xFFD1D5DB), const Color(0xFF6B7280), const Color(0xFF4B5563));
      for (final side in const [-1.0, 1.0]) {
        _drawBox(canvas, size, scale, side * 6.0, 0, 2.2, 9.5, 2.0, 1.9, const Color(0xFFD1D5DB), const Color(0xFF6B7280), const Color(0xFF374151));
      }
    }

    // Parked Hub Airline Planes sized accurately by real ICAO specs
    const gateXs = [-9.0, -3.2, 3.2, 9.0];
    for (var i = 0; i < airport.parkedFleet.length && i < gateXs.length; i++) {
      final livery = airport.parkedFleet[i];
      final gx = gateXs[i];
      canvas.drawLine(
        _project(gx + 0.5, 1.0, 1.6, size, scale),
        _project(gx, 0.85, -1.0, size, scale),
        Paint()
          ..color = const Color(0xFFE5E7EB)
          ..strokeWidth = 2.8,
      );
      _draw3DPlane(
        canvas,
        size,
        scale,
        x: gx,
        y: 0.06,
        z: -1.8,
        headingRad: math.pi,
        fuselage: livery.fuselage,
        tail: livery.tail,
        stripe: livery.stripe,
        spec: livery.spec,
      );
    }

    // ATC Control Tower with rotating surface movement radar dish
    _drawBox(canvas, size, scale, 13.0, 0, 7.2, 1.3, 8.2, 1.3, const Color(0xFFE5E7EB), const Color(0xFF9CA3AF), const Color(0xFFD1D5DB));
    _drawBox(canvas, size, scale, 13.0, 8.2, 7.2, 2.4, 1.5, 2.4, const Color(0xFFF3F4F6), const Color(0xFF4B5563), const Color(0xFF374151));
    final rc = math.cos(radarAngle) * 1.1;
    final rs = math.sin(radarAngle) * 1.1;
    canvas.drawLine(_project(13.0 - rc, 10.1, 7.2 - rs, size, scale), _project(13.0 + rc, 10.1, 7.2 + rs, size, scale), Paint()..color = Colors.white..strokeWidth = 2.4);
    canvas.drawCircle(_project(13.0, 10.5, 7.2, size, scale), 2.5, Paint()..color = Colors.redAccent);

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

/// Sculpted multi-part 3D-projected aircraft painter with unmistakable silhouettes
/// (A350/A320neo bandit cockpit mask, curved canted sharklets, raked Boeing wingtips,
/// split-scimitar winglets, A380 full upper deck, B747 hump, fan nacelles, chevrons, gear).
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
}) {
  final len = math.max(1.0, spec.lengthM * uPerM);
  final span = math.max(1.1, spec.wingspanM * uPerM);
  final halfSpan = span * 0.5;
  final fuseR = math.max(0.14, (spec.fuselageWidthM * 0.5) * uPerM * 1.18);
  final tailH = math.max(0.6, spec.tailHeightM * uPerM);
  final isProp = spec.engineType == 'turboprop' || spec.engineType == 'piston';
  final isHeli = spec.engineType == 'rotor';
  final isFighter = spec.engineType == 'fighter';
  final bodyTop = fuselage;
  final bodyShade = _darken(fuselage, 0.14);
  final wingColor = _darken(fuselage, 0.06);
  final wingStroke = Paint()
    ..color = _darken(fuselage, 0.28).withOpacity(0.6)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.7;
  final sweepZ = math.tan(spec.wingSweepDeg * math.pi / 180.0) * halfSpan;
  final dihedral = isProp ? 0.03 : 0.08 * halfSpan;
  final fuseBaseY = showGear ? fuseR * 1.45 : fuseR * 0.75;

  if (drawGroundShadow && shadowCenter != null) {
    final sc = shadowCenter();
    canvas.drawOval(
      Rect.fromCenter(center: sc, width: span * 6.5 * zoomFactor, height: len * 3.8 * zoomFactor),
      Paint()..color = Colors.black.withOpacity(0.26),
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

  // Landing gear bogies (visible in close-up or on ground)
  if (showGear) {
    final tireP = Paint()..color = const Color(0xFF0F172A);
    final strutP = Paint()
      ..color = const Color(0xFF6B7280)
      ..strokeWidth = (1.6 * zoomFactor).clamp(1.0, 3.0);
    // Nose gear
    canvas.drawLine(local(0, fuseBaseY * 0.6, -len * 0.34), local(0, 0.0, -len * 0.34), strutP);
    canvas.drawCircle(local(0, 0.0, -len * 0.34), (1.8 * zoomFactor).clamp(1.2, 4.0), tireP);
    // Main gear bogies (6-wheel feel for A388/B77W/A35K)
    final mainWheelR = (2.1 * zoomFactor).clamp(1.5, 4.8);
    for (final side in const [-1.0, 1.0]) {
      final gx = side * math.max(fuseR * 1.35, halfSpan * 0.22);
      canvas.drawLine(local(gx, fuseBaseY * 0.55, len * 0.03), local(gx, 0.0, len * 0.03), strutP);
      canvas.drawCircle(local(gx, 0.0, len * 0.01), mainWheelR, tireP);
      canvas.drawCircle(local(gx, 0.0, len * 0.07), mainWheelR, tireP);
    }
  }

  final rootZ = isFighter ? -len * 0.05 : -len * 0.12;
  final rootChord = len * (isFighter ? 0.42 : isProp ? 0.15 : 0.22);
  final tipChord = rootChord * (spec.wingletStyle == 'raked' ? 0.16 : isProp ? 0.55 : 0.24);
  final wingY = fuseBaseY + (spec.wingMount == 'high' ? fuseR * 0.72 : -fuseR * 0.34);

  // Horizontal stabilizers (under tail or top of fin for T-tail)
  final hY = spec.tailType == 't-tail' ? fuseBaseY + tailH * 0.88 : fuseBaseY + fuseR * 0.16;
  final hSpan = halfSpan * (spec.tailType == 't-tail' ? 0.34 : 0.4);
  for (final side in const [-1.0, 1.0]) {
    _drawPathPoly(
      canvas,
      [
        local(0, hY, len * 0.33),
        local(side * hSpan, hY + 0.04, len * 0.46),
        local(side * hSpan, hY + 0.04, len * 0.51),
        local(0, hY, len * 0.47),
      ],
      Paint()..color = wingColor,
      wingStroke,
    );
  }

  // Sculpted wings + flap track canoes + family-accurate winglets
  for (final side in const [-1.0, 1.0]) {
    final tipX = side * halfSpan;
    final tipY = wingY + dihedral;
    _drawPathPoly(
      canvas,
      [
        local(0, wingY, rootZ),
        local(tipX, tipY, rootZ + sweepZ),
        local(tipX, tipY, rootZ + sweepZ + tipChord),
        local(0, wingY, rootZ + rootChord),
      ],
      Paint()..color = wingColor,
      wingStroke,
    );

    // Wing-body flap track fairings (subtle dark canoes under trailing edge)
    if (!isProp && !isFighter) {
      final canoes = spec.lengthM > 55 ? 3 : 2;
      for (int c = 1; c <= canoes; c++) {
        final t = c / (canoes + 1.0);
        final cx = side * halfSpan * t;
        final cy = wingY + dihedral * t - fuseR * 0.12;
        final cz = rootZ + sweepZ * t + (rootChord + (tipChord - rootChord) * t) * 0.92;
        canvas.drawLine(
          local(cx, cy, cz - rootChord * 0.1),
          local(cx, cy, cz + rootChord * 0.2),
          Paint()
            ..color = _darken(fuselage, 0.26)
            ..strokeWidth = (1.6 * zoomFactor).clamp(0.9, 3.0)
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // Family-specific wingtips
    if (spec.wingletStyle == 'cant' || spec.wingletStyle == 'sharklet') {
      // Curved Airbus blended scimitar sharklet (A350, A330neo, A380, A320neo)
      final wlH = halfSpan * (spec.wingletStyle == 'cant' ? 0.18 : 0.14);
      final cantX = side * (halfSpan + wlH * 0.38);
      final p0 = local(tipX, tipY, rootZ + sweepZ);
      final pMid = local(side * (halfSpan + wlH * 0.14), tipY + wlH * 0.45, rootZ + sweepZ + tipChord * 0.5);
      final pTip = local(cantX, tipY + wlH, rootZ + sweepZ + tipChord * 1.15);
      final pTrail = local(tipX, tipY, rootZ + sweepZ + tipChord);
      final path = Path()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(pMid.dx, pMid.dy, pTip.dx, pTip.dy)
        ..lineTo(pTrail.dx, pTrail.dy)
        ..close();
      canvas.drawPath(path, Paint()..color = tail);
      canvas.drawPath(path, wingStroke);
    } else if (spec.wingletStyle == 'raked') {
      // Slept Boeing 787 / 777W / 747-8 raked wingtip
      _drawPathPoly(
        canvas,
        [
          local(tipX, tipY, rootZ + sweepZ),
          local(side * (halfSpan * 1.17), tipY + dihedral * 0.36, rootZ + sweepZ * 1.24),
          local(side * (halfSpan * 1.17), tipY + dihedral * 0.36, rootZ + sweepZ * 1.24 + tipChord * 0.25),
          local(tipX, tipY, rootZ + sweepZ + tipChord),
        ],
        Paint()..color = bodyTop,
        wingStroke,
      );
    } else if (spec.wingletStyle == 'split') {
      // Boeing 737 MAX split-scimitar dual winglet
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

    // Wingtip nav lights
    canvas.drawCircle(
      local(tipX, tipY, rootZ + sweepZ + 0.02),
      (1.4 * zoomFactor).clamp(1.0, 3.0),
      Paint()..color = side < 0 ? Colors.redAccent : Colors.greenAccent,
    );
  }

  // Sculpted Engine Nacelles (metallic lip + dark intake fan + chevron exhaust cone)
  final engR = math.max(0.08, (spec.engineDiameterM * 0.5) * uPerM * 1.15);
  void drawEngine(double ex, double ey, double ez) {
    final front = local(ex, ey, ez - engR * 1.2);
    final back = local(ex, ey, ez + engR * 1.3);
    final rPx = (engR * 8.5 * zoomFactor).clamp(2.0, 18.0);
    // Cowling body
    canvas.drawLine(
      front,
      back,
      Paint()
        ..color = _darken(fuselage, 0.1)
        ..strokeWidth = rPx * 1.85
        ..strokeCap = StrokeCap.round,
    );
    // Exhaust cone / chevrons
    canvas.drawCircle(
      back,
      rPx * (spec.chevrons ? 0.74 : 0.62),
      Paint()..color = spec.chevrons ? const Color(0xFF475569) : const Color(0xFF1F2937),
    );
    // Intake metallic lip + dark fan spinner
    canvas.drawCircle(front, rPx * 0.95, Paint()..color = const Color(0xFFE5E7EB));
    canvas.drawCircle(front, rPx * 0.74, Paint()..color = const Color(0xFF0F172A));
    canvas.drawCircle(front, rPx * 0.2, Paint()..color = const Color(0xFF94A3B8));
    if (spec.engineType == 'turboprop') {
      canvas.drawLine(
        local(ex - engR * 2.2, ey, ez - engR * 1.4),
        local(ex + engR * 2.2, ey, ez - engR * 1.4),
        Paint()
          ..color = const Color(0xFFF3F4F6)
          ..strokeWidth = (1.6 * zoomFactor).clamp(1.0, 3.0),
      );
    }
  }

  if (spec.engineMount == 'underwing') {
    final stations = spec.engineCount == 4 ? const [-0.62, -0.32, 0.32, 0.62] : const [-0.34, 0.34];
    for (final rel in stations) {
      drawEngine(
        rel * halfSpan,
        wingY + dihedral * rel.abs() - engR * 1.28,
        rootZ + sweepZ * rel.abs() - engR * 0.15,
      );
    }
  } else if (spec.engineMount == 'trijet') {
    drawEngine(-0.35 * halfSpan, wingY - engR * 1.25, rootZ + sweepZ * 0.35);
    drawEngine(0.35 * halfSpan, wingY - engR * 1.25, rootZ + sweepZ * 0.35);
    drawEngine(0, fuseBaseY + fuseR * 1.15, len * 0.35);
  } else if (spec.engineMount == 'rear') {
    for (final side in const [-1.0, 1.0]) {
      drawEngine(side * (fuseR + engR * 0.9), fuseBaseY + fuseR * 0.28, len * 0.26);
    }
  }

  // Multi-segment tapered 3D fuselage hull with nosecone & shaded belly
  final noseTip = local(0, fuseBaseY - fuseR * 0.12, -len * 0.54);
  final tailTip = local(0, fuseBaseY + fuseR * 0.22, len * 0.54);
  final hullLeft = [
    noseTip,
    local(-fuseR * 0.62, fuseBaseY, -len * 0.42),
    local(-fuseR, fuseBaseY, -len * 0.22),
    local(-fuseR, fuseBaseY, len * 0.24),
    local(-fuseR * 0.55, fuseBaseY + fuseR * 0.1, len * 0.42),
    tailTip,
  ];
  final hullRight = [
    noseTip,
    local(fuseR * 0.62, fuseBaseY, -len * 0.42),
    local(fuseR, fuseBaseY, -len * 0.22),
    local(fuseR, fuseBaseY, len * 0.24),
    local(fuseR * 0.55, fuseBaseY + fuseR * 0.1, len * 0.42),
    tailTip,
  ];
  // Top crown + side shading
  _drawPathPoly(
    canvas,
    [...hullLeft, ...hullRight.reversed],
    Paint()..color = bodyTop,
    wingStroke,
  );
  // Shaded lower belly curve
  canvas.drawLine(
    local(0, fuseBaseY - fuseR * 0.45, -len * 0.42),
    local(0, fuseBaseY - fuseR * 0.32, len * 0.38),
    Paint()
      ..color = bodyShade.withOpacity(0.55)
      ..strokeWidth = (fuseR * 9.5 * zoomFactor).clamp(1.6, 12.0)
      ..strokeCap = StrokeCap.round,
  );

  // Double-deck silhouette: A380 full upper deck vs B747 forward hump
  if (spec.upperDeck == 'a380-full') {
    final up0 = local(0, fuseBaseY + fuseR * 0.85, -len * 0.36);
    final up1 = local(0, fuseBaseY + fuseR * 0.85, len * 0.26);
    canvas.drawLine(
      up0,
      up1,
      Paint()
        ..color = bodyTop
        ..strokeWidth = (fuseR * 12.5 * zoomFactor).clamp(3.0, 22.0)
        ..strokeCap = StrokeCap.round,
    );
  } else if (spec.upperDeck == 'b747-hump') {
    final up0 = local(0, fuseBaseY + fuseR * 0.92, -len * 0.34);
    final up1 = local(0, fuseBaseY + fuseR * 0.86, -len * 0.05);
    canvas.drawLine(
      up0,
      up1,
      Paint()
        ..color = bodyTop
        ..strokeWidth = (fuseR * 10.5 * zoomFactor).clamp(2.5, 18.0)
        ..strokeCap = StrokeCap.round,
    );
  }

  // Cheatline stripe & tiny cabin window dots
  canvas.drawLine(
    local(0, fuseBaseY + fuseR * 0.12, -len * 0.34),
    local(0, fuseBaseY + fuseR * 0.12, len * 0.32),
    Paint()
      ..color = stripe
      ..strokeWidth = (1.6 * zoomFactor).clamp(0.9, 3.6),
  );
  if (!isFighter && !isProp) {
    final winPaint = Paint()
      ..color = const Color(0xFF0F172A).withOpacity(0.75)
      ..strokeWidth = (1.2 * zoomFactor).clamp(0.8, 2.5);
    for (double t = -0.28; t <= 0.26; t += 0.065) {
      canvas.drawCircle(local(-fuseR * 0.94, fuseBaseY + fuseR * 0.34, len * t), (0.8 * zoomFactor).clamp(0.5, 1.8), winPaint);
      canvas.drawCircle(local(fuseR * 0.94, fuseBaseY + fuseR * 0.34, len * t), (0.8 * zoomFactor).clamp(0.5, 1.8), winPaint);
      if (spec.upperDeck == 'a380-full') {
        canvas.drawCircle(local(-fuseR * 0.78, fuseBaseY + fuseR * 0.92, len * t), (0.75 * zoomFactor).clamp(0.45, 1.7), winPaint);
      }
    }
  }

  // Cockpit windshield + iconic wrap-around A350/A339/A320neo black bandit mask
  final cockZ = spec.upperDeck == 'b747-hump' ? -len * 0.36 : -len * 0.42;
  final cockY = spec.upperDeck == 'b747-hump' ? fuseBaseY + fuseR * 1.15 : fuseBaseY + fuseR * (spec.upperDeck == 'a380-full' ? 0.8 : 0.48);
  if (spec.cockpitMask) {
    canvas.drawLine(
      local(-fuseR * 0.72, cockY - fuseR * 0.02, cockZ + len * 0.03),
      local(0, cockY + fuseR * 0.05, cockZ - len * 0.01),
      Paint()
        ..color = const Color(0xFF090D16)
        ..strokeWidth = (3.6 * zoomFactor).clamp(2.2, 8.5)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      local(fuseR * 0.72, cockY - fuseR * 0.02, cockZ + len * 0.03),
      local(0, cockY + fuseR * 0.05, cockZ - len * 0.01),
      Paint()
        ..color = const Color(0xFF090D16)
        ..strokeWidth = (3.6 * zoomFactor).clamp(2.2, 8.5)
        ..strokeCap = StrokeCap.round,
    );
  } else {
    canvas.drawLine(
      local(-fuseR * 0.5, cockY, cockZ + len * 0.02),
      local(fuseR * 0.5, cockY, cockZ + len * 0.02),
      Paint()
        ..color = const Color(0xFF0F172A)
        ..strokeWidth = (2.4 * zoomFactor).clamp(1.4, 5.2)
        ..strokeCap = StrokeCap.round,
    );
  }

  // Vertical tail fin(s) with smooth swept leading edge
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
        local(0, fuseBaseY + fuseR * 0.45, len * 0.26),
        local(0, fuseBaseY + fuseR * 0.3, len * 0.52),
        local(0, fuseBaseY + tailH, len * 0.56),
        local(0, fuseBaseY + tailH * 0.95, len * 0.39),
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
  double _yaw = -0.78;
  double _pitch = 0.26;
  double _zoom = 1.18;
  double _baseZoom = 1.18;
  bool _showGear = true;

  static const _showcaseTypes = [
    'A359', 'A35K', 'A388', 'B748', 'B77W', 'B789', 'A339',
    'A21N', 'A20N', 'B38M', 'B738', 'MD11', 'CRJ9', 'E190',
    'AT76', 'F18', 'C172', 'H145',
  ];

  @override
  Widget build(BuildContext context) {
    final spec = resolveAircraftSpec3D(_typeCode);
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.78,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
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
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      Text(
                        '${spec.lengthM.toStringAsFixed(1)}m L · ${spec.wingspanM.toStringAsFixed(1)}m span · ${spec.engineCount}× ${spec.engineType}',
                        style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _showGear = !_showGear),
                  child: Text(_showGear ? 'Gear Down' : 'In-Flight', style: const TextStyle(color: Color(0xFFE5E7EB), fontSize: 12)),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white70),
                ),
              ],
            ),
          ),
          Expanded(
            child: GestureDetector(
              onScaleStart: (_) => _baseZoom = _zoom,
              onScaleUpdate: (d) {
                setState(() {
                  if (d.pointerCount >= 2) {
                    _zoom = (_baseZoom * d.scale).clamp(0.7, 2.2);
                  } else {
                    _yaw += d.focalPointDelta.dx * 0.012;
                    _pitch = (_pitch - d.focalPointDelta.dy * 0.008).clamp(-0.15, 1.35);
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
                  showGear: _showGear,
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
                if (spec.upperDeck == 'a380-full') _specBadge('Full Double Deck'),
                if (spec.upperDeck == 'b747-hump') _specBadge('Upper Deck Hump'),
                if (spec.chevrons) _specBadge('Serrated Chevrons'),
                _specBadge('Wingtip: ${spec.wingletStyle}'),
                _specBadge('Tail: ${spec.tailType}'),
              ],
            ),
          ),
          SizedBox(
            height: 52,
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
  final bool showGear;

  _StandaloneAircraftPainter({
    required this.spec,
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.showGear,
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

    // Subtle turntable ellipse
    final gridP = Paint()
      ..color = const Color(0xFF6B7280).withOpacity(0.28)
      ..strokeWidth = 0.8;
    for (int g = -4; g <= 4; g++) {
      canvas.drawLine(project(g.toDouble(), -0.05, -4), project(g.toDouble(), -0.05, 4), gridP);
      canvas.drawLine(project(-4, -0.05, g.toDouble()), project(4, -0.05, g.toDouble()), gridP);
    }

    _paintDetailedAircraft(
      canvas,
      project,
      spec: spec,
      fuselage: const Color(0xFFF3F4F6),
      tail: const Color(0xFF1E293B),
      stripe: const Color(0xFF334155),
      selected: false,
      uPerM: uPerM,
      zoomFactor: 1.85 * zoom,
      drawGroundShadow: true,
      shadowCenter: () => project(0, 0.0, 0),
      showGear: showGear,
    );
  }

  @override
  bool shouldRepaint(covariant _StandaloneAircraftPainter oldDelegate) =>
      oldDelegate.spec.typeCode != spec.typeCode ||
      oldDelegate.yaw != yaw ||
      oldDelegate.pitch != pitch ||
      oldDelegate.zoom != zoom ||
      oldDelegate.showGear != showGear;
}
