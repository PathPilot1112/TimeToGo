import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../data/top_airports_3d.dart';
import '../models/models.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../utils/geo_utils.dart';

class Airports3DScreen extends StatefulWidget {
  final List<AircraftState> states;
  final WeatherService weatherService;
  final VoidCallback onRefresh;
  final void Function(LatLng center, double zoom) onOpenRadar;

  const Airports3DScreen({
    super.key,
    required this.states,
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
  double _yaw = -0.58;
  double _pitch = 0.62;
  double _zoom = 1.05;
  double _baseZoom = 1.05;
  String _preset = 'overview';
  late final AnimationController _radarAnim;

  @override
  void initState() {
    super.initState();
    _radarAnim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _loadWeather();
  }

  @override
  void dispose() {
    _radarAnim.dispose();
    super.dispose();
  }

  Future<void> _loadWeather() async {
    final w = await widget.weatherService.fetchCurrent(_airport.lat, _airport.lon);
    if (mounted) setState(() => _weather = w);
  }

  void _applyPreset(String id) {
    setState(() {
      _preset = id;
      switch (id) {
        case 'gates':
          _yaw = -0.22;
          _pitch = 0.44;
          _zoom = 1.75;
          break;
        case 'tower':
          _yaw = 0.72;
          _pitch = 0.42;
          _zoom = 1.55;
          break;
        case 'approach':
          _yaw = -1.35;
          _pitch = 0.34;
          _zoom = 1.2;
          break;
        case 'top':
          _yaw = 0.0;
          _pitch = 1.38;
          _zoom = 0.92;
          break;
        default:
          _yaw = -0.58;
          _pitch = 0.62;
          _zoom = 1.05;
      }
    });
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

  @override
  Widget build(BuildContext context) {
    final nearby = _nearbyFlights();
    final selected = nearby.cast<AircraftState?>().firstWhere(
          (s) => s!.icao24 == _selectedIcao,
          orElse: () => null,
        );

    return Scaffold(
      backgroundColor: const Color(0xFF07132A),
      body: Column(
        children: [
          // Top Airport Selector Strip
          Container(
            color: const Color(0xFF0A1936),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.view_in_ar, color: TimeToGoColors.skyBlue, size: 20),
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
                            style: const TextStyle(color: Colors.white60, fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (_weather != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: Colors.white10,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${_weather!.temperatureC.round()}°C · ${_weather!.windSpeedKn.round()}kt',
                          style: monoStyle(fontSize: 10.5, color: TimeToGoColors.skyBlue),
                        ),
                      ),
                    IconButton(
                      onPressed: () {
                        widget.onOpenRadar(LatLng(_airport.lat, _airport.lon), 11.5);
                      },
                      tooltip: 'Open on Live Radar',
                      icon: const Icon(Icons.radar, color: TimeToGoColors.skyBlue, size: 20),
                    ),
                    IconButton(
                      onPressed: widget.onRefresh,
                      tooltip: 'Refresh traffic',
                      icon: const Icon(Icons.refresh, color: Colors.white70, size: 20),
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
                            fontWeight: FontWeight.w600,
                            color: active ? Colors.white : Colors.white70,
                          ),
                        ),
                        selected: active,
                        selectedColor: TimeToGoColors.royalBlue,
                        backgroundColor: Colors.white10,
                        side: BorderSide(color: active ? TimeToGoColors.skyBlue : Colors.white12),
                        onSelected: (_) {
                          setState(() {
                            _airport = a;
                            _selectedIcao = null;
                            _weather = null;
                          });
                          _loadWeather();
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
            child: Stack(
              children: [
                GestureDetector(
                  onScaleStart: (_) {
                    _baseZoom = _zoom;
                  },
                  onScaleUpdate: (details) {
                    setState(() {
                      if (details.pointerCount >= 2) {
                        _zoom = (_baseZoom * details.scale).clamp(0.55, 2.8);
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

                // Top-left parked fleet badge
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF07132A).withOpacity(0.88),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_airport.parkedFleet.length} Hub Jets Parked · ${nearby.length} Live Nearby',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _airport.parkedFleet.map((f) => f.label).take(3).join(' · '),
                          style: const TextStyle(color: TimeToGoColors.skyBlue, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),

                // Camera Presets Bottom Dock
                Positioned(
                  bottom: 14,
                  left: 12,
                  right: 12,
                  child: Center(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF07132A).withOpacity(0.92),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final p in const [
                              ('overview', 'Overview', Icons.public),
                              ('gates', 'Gates & Fleet', Icons.flight),
                              ('tower', 'Tower', Icons.cell_tower),
                              ('approach', 'Approach', Icons.visibility),
                              ('top', 'Top-Down', Icons.layers),
                            ])
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => _applyPreset(p.$1),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: _preset == p.$1 ? TimeToGoColors.royalBlue : Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(p.$3, size: 14, color: Colors.white),
                                        const SizedBox(width: 5),
                                        Text(
                                          p.$2,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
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
                    top: 66,
                    left: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B1F4D).withOpacity(0.95),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.amberAccent.withOpacity(0.7)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.flight, color: Colors.amberAccent, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${selected.displayName} · ${selected.icao24.toUpperCase()}',
                                  style: monoStyle(fontSize: 12.5, color: Colors.white),
                                ),
                                Text(
                                  '${formatFeet(selected.baroAltitude)} · ${msToKnots(selected.velocity) ?? '—'} kts · ${selected.onGround ? 'On Ground' : 'Airborne'}',
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => setState(() => _selectedIcao = null),
                            icon: const Icon(Icons.close, color: Colors.white70, size: 18),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Compact Horizontal Nearby Flights Strip
          Container(
            height: 76,
            color: const Color(0xFF0A1936),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: nearby.isEmpty
                ? const Center(
                    child: Text(
                      'Drag to orbit · Pinch to zoom · Live aircraft appear automatically when in range.',
                      style: TextStyle(color: Colors.white60, fontSize: 11.5),
                    ),
                  )
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: nearby.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final fl = nearby[i];
                      final isSel = fl.icao24 == _selectedIcao;
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() => _selectedIcao = fl.icao24),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSel ? TimeToGoColors.royalBlue : Colors.white10,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSel ? Colors.amberAccent : Colors.white12,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(fl.displayName, style: monoStyle(fontSize: 12, color: Colors.white)),
                              Text(
                                '${formatFeet(fl.baroAltitude)} · ${fl.onGround ? 'GND' : '${msToKnots(fl.velocity) ?? '—'}kt'}',
                                style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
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
  }) {
    final ch = math.cos(headingRad);
    final sh = math.sin(headingRad);
    Offset local(double lx, double ly, double lz) {
      final wx = x + lx * ch - lz * sh;
      final wz = z + lx * sh + lz * ch;
      return _project(wx, y + ly, wz, size, scale);
    }

    // Proportional metric scaling (0.044 world units per real meter)
    const uPerM = 0.044;
    final len = math.max(0.85, spec.lengthM * uPerM);
    final span = math.max(0.95, spec.wingspanM * uPerM);
    final fuseStroke = math.max(2.2, spec.fuselageWidthM * 0.85) * zoom;
    final tailH = math.max(0.55, spec.tailHeightM * uPerM);

    // Ground shadow
    if (y < 1.2) {
      final s0 = _project(x - span * 0.55, 0.04, z - len * 0.55, size, scale);
      final s1 = _project(x + span * 0.55, 0.04, z + len * 0.55, size, scale);
      canvas.drawOval(
        Rect.fromPoints(s0, s1),
        Paint()..color = Colors.black.withOpacity(0.32),
      );
    }

    // Swept wings scaled by real wingspan
    final wingPaint = Paint()..color = fuselage;
    final sweep = spec.engineType == 'turboprop' || spec.engineType == 'piston' ? 0.04 : len * 0.22;
    _drawPoly(
      canvas,
      [
        local(0, 0.25, -len * 0.14),
        local(-span * 0.5, 0.29, -len * 0.14 + sweep),
        local(-span * 0.5, 0.29, -len * 0.04 + sweep),
        local(0, 0.25, len * 0.14),
      ],
      wingPaint,
    );
    _drawPoly(
      canvas,
      [
        local(0, 0.25, -len * 0.14),
        local(span * 0.5, 0.29, -len * 0.14 + sweep),
        local(span * 0.5, 0.29, -len * 0.04 + sweep),
        local(0, 0.25, len * 0.14),
      ],
      wingPaint,
    );

    // Engine nacelles / turboprops / rear jets based on exact count & mount
    final engPaint = Paint()..color = const Color(0xFF1E293B);
    if (spec.engineMount == 'underwing') {
      final stations = spec.engineCount == 4
          ? const [-0.62, -0.32, 0.32, 0.62]
          : const [-0.34, 0.34];
      for (final rel in stations) {
        final ep = local(rel * span * 0.5, 0.16, -len * 0.08 + rel.abs() * sweep * 0.75);
        canvas.drawCircle(ep, (spec.engineType == 'turboprop' ? 1.8 : 2.3) * zoom, engPaint);
        if (spec.engineType == 'turboprop') {
          canvas.drawLine(
            local(rel * span * 0.5 - 0.18, 0.16, -len * 0.16),
            local(rel * span * 0.5 + 0.18, 0.16, -len * 0.16),
            Paint()
              ..color = Colors.white70
              ..strokeWidth = 1.2 * zoom,
          );
        }
      }
    } else if (spec.engineMount == 'trijet') {
      for (final rel in const [-0.34, 0.34]) {
        canvas.drawCircle(local(rel * span * 0.5, 0.16, 0.02), 2.2 * zoom, engPaint);
      }
      canvas.drawCircle(local(0, 0.62, len * 0.34), 2.2 * zoom, engPaint);
    } else if (spec.engineMount == 'rear') {
      for (final side in const [-1.0, 1.0]) {
        canvas.drawCircle(local(side * 0.24, 0.34, len * 0.26), 1.8 * zoom, engPaint);
      }
    } else if (spec.engineMount == 'nose') {
      canvas.drawLine(
        local(-0.22, 0.3, -len * 0.56),
        local(0.22, 0.3, -len * 0.56),
        Paint()
          ..color = Colors.white70
          ..strokeWidth = 1.4 * zoom,
      );
    }

    // Horizontal stabilizers (elevated for T-tail)
    final hY = spec.tailType == 't-tail' ? 0.28 + tailH * 0.85 : 0.28;
    _drawPoly(
      canvas,
      [local(0, hY, len * 0.38), local(-span * 0.2, hY, len * 0.5), local(0, hY, len * 0.5)],
      wingPaint,
    );
    _drawPoly(
      canvas,
      [local(0, hY, len * 0.38), local(span * 0.2, hY, len * 0.5), local(0, hY, len * 0.5)],
      wingPaint,
    );

    // Fuselage tube scaled by real length & width (thicker hump if double-deck)
    canvas.drawLine(
      local(0, 0.3, -len * 0.52),
      local(0, 0.3, len * 0.52),
      Paint()
        ..color = fuselage
        ..strokeWidth = fuseStroke
        ..strokeCap = StrokeCap.round,
    );
    if (spec.doubleDeck) {
      canvas.drawLine(
        local(0, 0.48, -len * 0.32),
        local(0, 0.48, spec.typeCode == 'A388' ? len * 0.22 : -len * 0.04),
        Paint()
          ..color = fuselage
          ..strokeWidth = fuseStroke * 0.72
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawLine(
      local(0, 0.32, -len * 0.35),
      local(0, 0.32, len * 0.3),
      Paint()
        ..color = stripe
        ..strokeWidth = math.max(1.0, fuseStroke * 0.3),
    );

    // Vertical tail fin(s) scaled by real tail height
    if (spec.tailType == 'twin-fin') {
      for (final side in const [-1.0, 1.0]) {
        _drawPoly(
          canvas,
          [
            local(side * 0.14, 0.3, len * 0.28),
            local(side * 0.14, 0.3, len * 0.5),
            local(side * 0.24, 0.3 + tailH, len * 0.52),
          ],
          Paint()..color = tail,
        );
      }
    } else {
      _drawPoly(
        canvas,
        [
          local(0, 0.32, len * 0.28),
          local(0, 0.32, len * 0.52),
          local(0, 0.32 + tailH, len * 0.56),
          local(0, 0.24 + tailH * 0.9, len * 0.38),
        ],
        Paint()..color = tail,
      );
    }

    // Wingtip nav lights
    canvas.drawCircle(local(-span * 0.5, 0.3, -len * 0.1 + sweep), 1.4, Paint()..color = Colors.redAccent);
    canvas.drawCircle(local(span * 0.5, 0.3, -len * 0.1 + sweep), 1.4, Paint()..color = Colors.greenAccent);

    if (selected) {
      canvas.drawCircle(
        local(0, 0.1, 0),
        16 * zoom,
        Paint()
          ..color = Colors.amberAccent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) * 0.0125 * zoom;
    final isDesert = airport.icao == 'OMDB';
    final hasBay = airport.icao == 'RJTT';

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF040A1A), Color(0xFF0A1D3D), Color(0xFF07132A)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size),
    );

    final gridPaint = Paint()
      ..color = const Color(0xFF1E3A8A).withOpacity(0.26)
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
    _drawPoly(canvas, terrainPts, Paint()..color = isDesert ? const Color(0xFF3A3122) : const Color(0xFF112F20));

    if (hasBay) {
      _drawPoly(
        canvas,
        [
          _project(-36, -0.02, -36, size, scale),
          _project(36, -0.02, -36, size, scale),
          _project(36, -0.02, -19, size, scale),
          _project(-36, -0.02, -19, size, scale),
        ],
        Paint()..color = const Color(0xFF0C4A6E).withOpacity(0.85),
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
        Paint()..color = const Color(0xFF1F2937),
        Paint()
          ..color = const Color(0xFF38BDF8).withOpacity(0.65)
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
        canvas.drawLine(rpt(-w / 2, end * (len / 2 + 0.1)), rpt(w / 2, end * (len / 2 + 0.1)), Paint()..color = const Color(0xFF22C55E)..strokeWidth = 2.0);
        for (int a = 1; a <= 3; a++) {
          final z = end * (len / 2 + a * 0.9);
          canvas.drawLine(rpt(-w * 0.45, z), rpt(w * 0.45, z), Paint()..color = const Color(0xFFFDE047)..strokeWidth = 1.5);
        }
      }
    }

    // Concrete Apron & yellow taxi lines
    _drawPoly(
      canvas,
      [_project(-16, 0.03, -7, size, scale), _project(16, 0.03, -7, size, scale), _project(16, 0.03, 9, size, scale), _project(-16, 0.03, 9, size, scale)],
      Paint()..color = const Color(0xFF334155),
    );
    canvas.drawLine(_project(-15, 0.05, -2.5, size, scale), _project(15, 0.05, -2.5, size, scale), Paint()..color = const Color(0xFFFACC15)..strokeWidth = 1.4);

    // Structured per-airport terminal architecture
    if (airport.icao == 'KATL') {
      _drawBox(canvas, size, scale, 0, 0, 3.0, 2.8, 2.0, 16, const Color(0xFFCBD5E1), const Color(0xFF1E3A8A), const Color(0xFF0F2557));
      for (final z in const [-3.5, 1.5, 6.5]) {
        _drawBox(canvas, size, scale, 0, 0, z, 15, 1.9, 1.9, const Color(0xFFCBD5E1), const Color(0xFF1E40AF), const Color(0xFF1E293B));
      }
    } else if (airport.icao == 'KDFW' || airport.icao == 'KLAX') {
      _drawBox(canvas, size, scale, -9.0, 0, 2.0, 3.8, 2.6, 12.0, const Color(0xFFCBD5E1), const Color(0xFF1E3A8A), const Color(0xFF0F2557));
      _drawBox(canvas, size, scale, 3.0, 0, 7.2, 12.0, 2.1, 2.6, const Color(0xFFCBD5E1), const Color(0xFF1E40AF), const Color(0xFF1E293B));
      _drawBox(canvas, size, scale, 3.0, 0, -2.8, 12.0, 2.1, 2.6, const Color(0xFFCBD5E1), const Color(0xFF1E40AF), const Color(0xFF1E293B));
    } else if (airport.icao == 'KDEN') {
      _drawBox(canvas, size, scale, 0, 0, 7.0, 20, 2.8, 4.0, const Color(0xFFF8FAFC), const Color(0xFF1E3A8A), const Color(0xFF0F2557));
      for (int i = -2; i <= 2; i++) {
        final px = i * 3.5;
        final peak = _project(px, 5.2, 7.0, size, scale);
        _drawPoly(canvas, [_project(px - 1.6, 2.8, 5.2, size, scale), _project(px + 1.6, 2.8, 5.2, size, scale), peak], Paint()..color = const Color(0xFFF8FAFC));
        _drawPoly(canvas, [_project(px - 1.6, 2.8, 8.8, size, scale), _project(px + 1.6, 2.8, 8.8, size, scale), peak], Paint()..color = const Color(0xFFE2E8F0));
      }
      for (final cz in const [2.2, -3.2]) {
        _drawBox(canvas, size, scale, 0, 0, cz, 16, 1.8, 1.8, const Color(0xFFCBD5E1), const Color(0xFF1E40AF), const Color(0xFF1E293B));
      }
    } else {
      _drawBox(canvas, size, scale, 0, 0, 5.8, 21, 3.0, 4.2, const Color(0xFFCBD5E1), const Color(0xFF1E3A8A), const Color(0xFF0F2557));
      for (final side in const [-1.0, 1.0]) {
        _drawBox(canvas, size, scale, side * 6.0, 0, 2.2, 9.5, 2.0, 1.9, const Color(0xFFCBD5E1), const Color(0xFF1E40AF), const Color(0xFF1E293B));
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
          ..color = const Color(0xFFCBD5E1)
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
    _drawBox(canvas, size, scale, 13.0, 0, 7.2, 1.3, 8.2, 1.3, const Color(0xFFE2E8F0), const Color(0xFF94A3B8), const Color(0xFFCBD5E1));
    _drawBox(canvas, size, scale, 13.0, 8.2, 7.2, 2.4, 1.5, 2.4, const Color(0xFFF8FAFC), const Color(0xFF1F5BFF), const Color(0xFF0284C7));
    final rc = math.cos(radarAngle) * 1.1;
    final rs = math.sin(radarAngle) * 1.1;
    canvas.drawLine(_project(13.0 - rc, 10.1, 7.2 - rs, size, scale), _project(13.0 + rc, 10.1, 7.2 + rs, size, scale), Paint()..color = Colors.white..strokeWidth = 2.4);
    canvas.drawCircle(_project(13.0, 10.5, 7.2, size, scale), 2.5, Paint()..color = Colors.redAccent);

    // Live OpenSky aircraft sized by real ICAO typeCode
    final cosLat = math.cos(airport.lat * math.pi / 180.0);
    for (final fl in flights) {
      if (fl.latitude == null || fl.longitude == null) continue;
      final lx = ((fl.longitude! - airport.lon) * cosLat * 111.32) * 0.45;
      final lz = -((fl.latitude! - airport.lat) * 111.32) * 0.45;
      if (lx.abs() > 38 || lz.abs() > 38) continue;
      final altU = fl.onGround ? 0.08 : ((fl.baroAltitude ?? 0) / 12000.0).clamp(0.05, 1.0) * 12.0 + 0.6;
      final isSel = fl.icao24 == selectedIcao;

      if (!fl.onGround) {
        canvas.drawLine(
          _project(lx, 0.05, lz, size, scale),
          _project(lx, altU, lz, size, scale),
          Paint()
            ..color = (isSel ? Colors.amberAccent : const Color(0xFF38BDF8)).withOpacity(0.45)
            ..strokeWidth = isSel ? 1.6 : 1.0,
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
        fuselage: isSel ? Colors.amberAccent : const Color(0xFF38BDF8),
        tail: isSel ? Colors.orange : const Color(0xFF1F5BFF),
        stripe: isSel ? Colors.white : const Color(0xFF0B1F4D),
        spec: resolveAircraftSpec3D(fl.typeCode, altM: fl.baroAltitude),
        selected: isSel,
      );

      final pos = _project(lx, altU + 1.4, lz, size, scale);
      final tp = TextPainter(
        text: TextSpan(
          text: fl.displayName,
          style: TextStyle(
            color: isSel ? Colors.amberAccent : const Color(0xFFE2F2FF),
            fontSize: isSel ? 11 : 9,
            fontWeight: FontWeight.w700,
            shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }

    // Airport Title Floating Label
    final titlePos = _project(0, 12.2, 5.8, size, scale);
    final labelTp = TextPainter(
      text: TextSpan(
        text: '${airport.iata} · ${airport.city}',
        style: const TextStyle(
          color: Color(0xFF7DD3FC),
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
