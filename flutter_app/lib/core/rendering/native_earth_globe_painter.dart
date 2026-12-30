import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/globe_aircraft.dart';
import 'world_geo_data.dart';

class ProjectedPoint {
  final double x;
  final double y;
  final double z; // > 0 means facing the camera
  final bool visible;

  const ProjectedPoint({
    required this.x,
    required this.y,
    required this.z,
    required this.visible,
  });
}

/// Shared 3D orthographic spherical projection math so painting & tap
/// hit-testing always stay 100% aligned.
class GlobeProjection {
  final Offset center;
  final double radius;
  final double centerLatRad;
  final double centerLonRad;
  final double _sinLat0;
  final double _cosLat0;

  GlobeProjection({
    required Size size,
    required GlobeCameraState camera,
  })  : center = Offset(size.width / 2, size.height / 2),
        radius = math.min(size.width, size.height) * 0.36 * camera.zoom,
        centerLatRad = camera.centerLat * math.pi / 180.0,
        centerLonRad = camera.centerLon * math.pi / 180.0,
        _sinLat0 = math.sin(camera.centerLat * math.pi / 180.0),
        _cosLat0 = math.cos(camera.centerLat * math.pi / 180.0);

  ProjectedPoint project(double latDeg, double lonDeg, {double altitudeScale = 1.0}) {
    final lat = latDeg * math.pi / 180.0;
    final dLon = lonDeg * math.pi / 180.0 - centerLonRad;
    final cosLat = math.cos(lat);
    final sinLat = math.sin(lat);
    final cosDLon = math.cos(dLon);

    final z = _sinLat0 * sinLat + _cosLat0 * cosLat * cosDLon;
    final r = radius * altitudeScale;
    final x = center.dx + r * cosLat * math.sin(dLon);
    final y = center.dy - r * (_cosLat0 * sinLat - _sinLat0 * cosLat * cosDLon);
    return ProjectedPoint(x: x, y: y, z: z, visible: z >= -0.02);
  }

  /// Computes on-screen heading angle (radians, 0 = right, -pi/2 = up) by
  /// stepping slightly along true geodesic bearing and projecting both points.
  double projectHeadingAngle(double latDeg, double lonDeg, double headingDeg) {
    const stepDeg = 1.1;
    final brng = headingDeg * math.pi / 180.0;
    final cosLat = math.cos(latDeg * math.pi / 180.0).clamp(0.15, 1.0);
    final dLat = math.cos(brng) * stepDeg;
    final dLon = math.sin(brng) * stepDeg / cosLat;
    final p0 = project(latDeg, lonDeg);
    final p1 = project((latDeg + dLat).clamp(-89.5, 89.5), lonDeg + dLon);
    return math.atan2(p1.y - p0.y, p1.x - p0.x);
  }

  /// Spatial tap hit-test against visible front-hemisphere aircraft.
  GlobeAircraft? pickAircraftAt(
    Offset tap,
    List<GlobeAircraft> aircraft, {
    double hitRadius = 26.0,
  }) {
    GlobeAircraft? best;
    double bestDistSq = hitRadius * hitRadius;
    double bestZ = -2;
    for (final ac in aircraft) {
      final p = project(ac.latitude, ac.longitude, altitudeScale: 1.012);
      if (!p.visible || p.z < 0.0) continue;
      final dx = p.x - tap.dx;
      final dy = p.y - tap.dy;
      final dSq = dx * dx + dy * dy;
      if (dSq < bestDistSq || (dSq == bestDistSq && p.z > bestZ)) {
        bestDistSq = dSq;
        bestZ = p.z;
        best = ac;
      }
    }
    return best;
  }

  /// Hit-test against visible 3D-modeled airport hub pins.
  GlobeAirportPin? pickAirportAt(
    Offset tap,
    List<GlobeAirportPin> airports, {
    double hitRadius = 22.0,
  }) {
    GlobeAirportPin? best;
    double bestDistSq = hitRadius * hitRadius;
    for (final ap in airports) {
      if (!ap.has3DModel) continue;
      final p = project(ap.latitude, ap.longitude);
      if (p.z <= 0.08) continue;
      final dx = p.x - tap.dx;
      final dy = p.y - tap.dy;
      final dSq = dx * dx + dy * dy;
      if (dSq < bestDistSq) {
        bestDistSq = dSq;
        best = ap;
      }
    }
    return best;
  }

  /// Great-circle spherical interpolation between two lat/lon points.
  static ({double lat, double lon}) slerp(
    double lat1Deg,
    double lon1Deg,
    double lat2Deg,
    double lon2Deg,
    double t,
  ) {
    final p1 = _toVec(lat1Deg, lon1Deg);
    final p2 = _toVec(lat2Deg, lon2Deg);
    final dot = (p1.$1 * p2.$1 + p1.$2 * p2.$2 + p1.$3 * p2.$3).clamp(-1.0, 1.0);
    final omega = math.acos(dot);
    if (omega < 1e-5) return (lat: lat1Deg, lon: lon1Deg);
    final sinO = math.sin(omega);
    final a = math.sin((1.0 - t) * omega) / sinO;
    final b = math.sin(t * omega) / sinO;
    final x = a * p1.$1 + b * p2.$1;
    final y = a * p1.$2 + b * p2.$2;
    final z = a * p1.$3 + b * p2.$3;
    final lat = math.atan2(z, math.sqrt(x * x + y * y)) * 180.0 / math.pi;
    final lon = math.atan2(y, x) * 180.0 / math.pi;
    return (lat: lat, lon: lon);
  }

  static double bearingDeg(double lat1Deg, double lon1Deg, double lat2Deg, double lon2Deg) {
    final phi1 = lat1Deg * math.pi / 180.0;
    final phi2 = lat2Deg * math.pi / 180.0;
    final dLam = (lon2Deg - lon1Deg) * math.pi / 180.0;
    final y = math.sin(dLam) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) - math.sin(phi1) * math.cos(phi2) * math.cos(dLam);
    return (math.atan2(y, x) * 180.0 / math.pi + 360.0) % 360.0;
  }

  static (double, double, double) _toVec(double latDeg, double lonDeg) {
    final lat = latDeg * math.pi / 180.0;
    final lon = lonDeg * math.pi / 180.0;
    final c = math.cos(lat);
    return (c * math.cos(lon), c * math.sin(lon), math.sin(lat));
  }
}

/// Deterministic starfield precomputed once to avoid per-frame allocations.
class _Star {
  final double nx; // 0..1
  final double ny; // 0..1
  final double r;
  final double alpha;
  final bool warm;
  const _Star(this.nx, this.ny, this.r, this.alpha, this.warm);
}

final List<_Star> _kStars = List<_Star>.generate(140, (i) {
  final s1 = math.sin(i * 12.9898) * 43758.5453;
  final s2 = math.sin(i * 78.233) * 43758.5453;
  final s3 = math.sin(i * 39.425) * 43758.5453;
  final nx = s1 - s1.floorToDouble();
  final ny = s2 - s2.floorToDouble();
  final br = s3 - s3.floorToDouble();
  return _Star(nx, ny, 0.55 + br * 1.35, 0.22 + br * 0.68, i % 9 == 0);
});

/// Single-pass high-performance native Flutter 3D Earth Globe painter.
/// Renders zero per-aircraft widgets for 60/120 FPS responsiveness on tablets & phones.
class NativeEarthGlobePainter extends CustomPainter {
  final GlobeCameraState camera;
  final List<GlobeAircraft> aircraft;
  final List<GlobeAirportPin> airports;
  final String? selectedAircraftId;
  final bool showRoutes;
  final bool showClouds;
  final double animPhase; // 0..1 continuous gentle animation phase

  // Optional live scene getters so frame ticks repaint Canvas directly
  // without rebuilding CustomPaint or any parent Flutter widgets.
  final GlobeCameraState Function()? cameraGetter;
  final List<GlobeAircraft> Function()? aircraftGetter;
  final String? Function()? selectedIdGetter;
  final bool Function()? showRoutesGetter;
  final bool Function()? showCloudsGetter;
  final double Function()? animPhaseGetter;

  GlobeCameraState get _camera => cameraGetter?.call() ?? camera;
  List<GlobeAircraft> get _aircraft => aircraftGetter?.call() ?? aircraft;
  String? get _selectedAircraftId => selectedIdGetter != null ? selectedIdGetter!() : selectedAircraftId;
  bool get _showRoutes => showRoutesGetter?.call() ?? showRoutes;
  bool get _showClouds => showCloudsGetter?.call() ?? showClouds;
  double get _animPhase => animPhaseGetter?.call() ?? animPhase;

  // Reusable Path objects to minimize GC churn across frames.
  final Path _scratchPath = Path();
  // Narrowbody jet (A320 / B737)
  final Path _planePath = Path()
    ..moveTo(9.0, 0.0)
    ..lineTo(2.0, -1.5)
    ..lineTo(-1.9, -7.6)
    ..lineTo(-3.6, -7.6)
    ..lineTo(-1.6, -1.5)
    ..lineTo(-6.2, -1.0)
    ..lineTo(-8.0, -3.4)
    ..lineTo(-9.2, -3.4)
    ..lineTo(-8.0, 0.0)
    ..lineTo(-9.2, 3.4)
    ..lineTo(-8.0, 3.4)
    ..lineTo(-6.2, 1.0)
    ..lineTo(-1.6, 1.5)
    ..lineTo(-3.6, 7.6)
    ..lineTo(-1.9, 7.6)
    ..lineTo(2.0, 1.5)
    ..close();
  // Super/Quad heavy (A380 / 747 / A340) with wide swept wings
  final Path _quadPath = Path()
    ..moveTo(10.5, 0.0)
    ..lineTo(3.2, -2.0)
    ..lineTo(-2.4, -10.8)
    ..lineTo(-4.8, -10.8)
    ..lineTo(-1.8, -2.1)
    ..lineTo(-7.2, -1.3)
    ..lineTo(-9.4, -4.6)
    ..lineTo(-10.8, -4.6)
    ..lineTo(-9.2, 0.0)
    ..lineTo(-10.8, 4.6)
    ..lineTo(-9.4, 4.6)
    ..lineTo(-7.2, 1.3)
    ..lineTo(-1.8, 2.1)
    ..lineTo(-4.8, 10.8)
    ..lineTo(-2.4, 10.8)
    ..lineTo(3.2, 2.0)
    ..close();
  // Wide twin (A350 / B777 / B787 / A330)
  final Path _wideTwinPath = Path()
    ..moveTo(9.8, 0.0)
    ..lineTo(2.6, -1.8)
    ..lineTo(-2.2, -9.4)
    ..lineTo(-4.1, -9.4)
    ..lineTo(-1.7, -1.8)
    ..lineTo(-6.8, -1.1)
    ..lineTo(-8.7, -4.0)
    ..lineTo(-10.0, -4.0)
    ..lineTo(-8.6, 0.0)
    ..lineTo(-10.0, 4.0)
    ..lineTo(-8.7, 4.0)
    ..lineTo(-6.8, 1.1)
    ..lineTo(-1.7, 1.8)
    ..lineTo(-4.1, 9.4)
    ..lineTo(-2.2, 9.4)
    ..lineTo(2.6, 1.8)
    ..close();
  // Straight-wing prop / regional (ATR / Dash 8 / Cessna)
  final Path _propPath = Path()
    ..moveTo(7.4, 0.0)
    ..lineTo(2.0, -1.2)
    ..lineTo(1.8, -6.8)
    ..lineTo(0.2, -6.8)
    ..lineTo(-0.4, -1.2)
    ..lineTo(-5.2, -0.8)
    ..lineTo(-6.6, -2.9)
    ..lineTo(-7.4, -2.9)
    ..lineTo(-6.8, 0.0)
    ..lineTo(-7.4, 2.9)
    ..lineTo(-6.6, 2.9)
    ..lineTo(-5.2, 0.8)
    ..lineTo(-0.4, 1.2)
    ..lineTo(0.2, 6.8)
    ..lineTo(1.8, 6.8)
    ..lineTo(2.0, 1.2)
    ..close();
  // Delta fighter
  final Path _fighterPath = Path()
    ..moveTo(8.5, 0.0)
    ..lineTo(1.8, -1.4)
    ..lineTo(-4.4, -6.2)
    ..lineTo(-5.6, -5.2)
    ..lineTo(-5.2, -2.0)
    ..lineTo(-7.4, -2.6)
    ..lineTo(-7.8, 0.0)
    ..lineTo(-7.4, 2.6)
    ..lineTo(-5.2, 2.0)
    ..lineTo(-5.6, 5.2)
    ..lineTo(-4.4, 6.2)
    ..lineTo(1.8, 1.4)
    ..close();
  // Helicopter silhouette
  final Path _heliPath = Path()
    ..moveTo(5.0, 0.0)
    ..lineTo(2.2, -1.8)
    ..lineTo(-1.0, -1.6)
    ..lineTo(-6.6, -0.5)
    ..lineTo(-7.6, -1.8)
    ..lineTo(-8.2, -1.8)
    ..lineTo(-7.8, 0.0)
    ..lineTo(-8.2, 1.8)
    ..lineTo(-7.6, 1.8)
    ..lineTo(-6.6, 0.5)
    ..lineTo(-1.0, 1.6)
    ..lineTo(2.2, 1.8)
    ..close();

  Path _shapeForCategory(String category) {
    switch (category) {
      case 'super':
      case 'quad':
        return _quadPath;
      case 'heavy':
        return _wideTwinPath;
      case 'regional':
        return _propPath;
      case 'military':
        return _fighterPath;
      case 'heli':
        return _heliPath;
      default:
        return _planePath;
    }
  }

  NativeEarthGlobePainter({
    required this.camera,
    required this.aircraft,
    required this.airports,
    this.selectedAircraftId,
    this.showRoutes = true,
    this.showClouds = true,
    this.animPhase = 0.0,
    this.cameraGetter,
    this.aircraftGetter,
    this.selectedIdGetter,
    this.showRoutesGetter,
    this.showCloudsGetter,
    this.animPhaseGetter,
    Listenable? repaint,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final cam = _camera;
    final proj = GlobeProjection(size: size, camera: cam);
    final cx = proj.center.dx;
    final cy = proj.center.dy;
    final r = proj.radius;

    // 1. Deep space background + subtle starfield
    _drawSpaceBackdrop(canvas, size, cx, cy, r);

    // 2. Outer atmospheric Rayleigh scattering halo
    final atmoRect = Rect.fromCircle(center: proj.center, radius: r * 1.24);
    canvas.drawCircle(
      proj.center,
      r * 1.24,
      Paint()
        ..shader = RadialGradient(
          stops: const [0.76, 0.84, 0.92, 1.0],
          colors: [
            const Color(0xFF38BDF8).withValues(alpha: 0.42),
            const Color(0xFF0EA5E9).withValues(alpha: 0.24),
            const Color(0xFF1E3A8A).withValues(alpha: 0.10),
            Colors.transparent,
          ],
        ).createShader(atmoRect),
    );

    // 3. Clip to Earth sphere disc for ocean, continents, graticule, clouds, lighting
    canvas.save();
    final sphereClip = Path()..addOval(Rect.fromCircle(center: proj.center, radius: r));
    canvas.clipPath(sphereClip);

    // Ocean bathymetry + directional sunlight from upper-left
    final oceanRect = Rect.fromCircle(center: proj.center, radius: r);
    canvas.drawCircle(
      proj.center,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.38, -0.34),
          radius: 1.18,
          colors: const [
            Color(0xFF174A7A),
            Color(0xFF0D2B4E),
            Color(0xFF07192F),
            Color(0xFF040D1A),
          ],
          stops: const [0.0, 0.45, 0.78, 1.0],
        ).createShader(oceanRect),
    );

    // Subtle lat/lon graticule
    _drawGraticule(canvas, proj);

    // Continent polygons + India subtle highlight
    _drawPolygons(canvas, proj);

    // Drifting translucent cloud wisps
    if (_showClouds) {
      _drawCloudBands(canvas, proj);
    }

    // Specular sunlight sheen + dark terminator shading on lower-right limb
    canvas.drawCircle(
      proj.center,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.45, -0.45),
          radius: 1.08,
          stops: const [0.0, 0.55, 0.85, 1.0],
          colors: [
            const Color(0xFF7DD3FC).withValues(alpha: 0.08),
            Colors.transparent,
            const Color(0xFF020617).withValues(alpha: 0.34),
            const Color(0xFF020617).withValues(alpha: 0.68),
          ],
        ).createShader(oceanRect),
    );

    // Inner atmospheric Fresnel limb glow
    canvas.drawCircle(
      proj.center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (r * 0.045).clamp(4.0, 14.0)
        ..color = const Color(0xFF38BDF8).withValues(alpha: 0.24),
    );

    canvas.restore();

    // Crisp outer horizon rim highlight
    canvas.drawCircle(
      proj.center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.38),
    );

    // 4. Curved 3D great-circle flight routes
    if (_showRoutes) {
      _drawFlightRoutes(canvas, proj);
    }

    // 5. Airport hub markers
    _drawAirports(canvas, proj);

    // 6. Batched 100 aircraft markers (zero Flutter widgets per aircraft!)
    _drawAircraftBatch(canvas, proj);
  }

  void _drawSpaceBackdrop(Canvas canvas, Size size, double cx, double cy, double r) {
    final bgRect = Offset.zero & size;
    canvas.drawRect(
      bgRect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 1.15,
          colors: const [
            Color(0xFF0B1426),
            Color(0xFF050A14),
            Color(0xFF020408),
          ],
        ).createShader(bgRect),
    );

    final starPaint = Paint()..style = PaintingStyle.fill;
    final rSq = r * r;
    for (final s in _kStars) {
      final sx = s.nx * size.width;
      final sy = s.ny * size.height;
      final dx = sx - cx;
      final dy = sy - cy;
      if (dx * dx + dy * dy < rSq * 0.96) continue;
      final twinkle = 0.85 + 0.15 * math.sin(_animPhase * math.pi * 2 + s.nx * 19.0);
      starPaint.color = (s.warm ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0))
          .withValues(alpha: (s.alpha * twinkle).clamp(0.0, 1.0));
      canvas.drawCircle(Offset(sx, sy), s.r, starPaint);
    }
  }

  void _drawGraticule(Canvas canvas, GlobeProjection proj) {
    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = const Color(0xFF60A5FA).withValues(alpha: 0.12);

    // Parallels every 30°
    for (int lat = -60; lat <= 60; lat += 30) {
      _scratchPath.reset();
      bool started = false;
      for (int lon = -180; lon <= 180; lon += 6) {
        final p = proj.project(lat.toDouble(), lon.toDouble());
        if (p.z > 0.0) {
          if (!started) {
            _scratchPath.moveTo(p.x, p.y);
            started = true;
          } else {
            _scratchPath.lineTo(p.x, p.y);
          }
        } else {
          started = false;
        }
      }
      canvas.drawPath(_scratchPath, gridPaint);
    }

    // Meridians every 30°
    for (int lon = -180; lon < 180; lon += 30) {
      _scratchPath.reset();
      bool started = false;
      for (int lat = -84; lat <= 84; lat += 6) {
        final p = proj.project(lat.toDouble(), lon.toDouble());
        if (p.z > 0.0) {
          if (!started) {
            _scratchPath.moveTo(p.x, p.y);
            started = true;
          } else {
            _scratchPath.lineTo(p.x, p.y);
          }
        } else {
          started = false;
        }
      }
      canvas.drawPath(_scratchPath, gridPaint);
    }
  }

  void _drawPolygons(Canvas canvas, GlobeProjection proj) {
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75
      ..color = const Color(0xFF6EE7B7).withValues(alpha: 0.24);

    void renderPoly(WorldGeoPolygon poly, {bool isIndia = false}) {
      final pts = poly.latLonPairs;
      bool anyVisible = false;
      _scratchPath.reset();
      for (int i = 0; i < pts.length; i += 2) {
        final p = proj.project(pts[i], pts[i + 1]);
        if (p.z > -0.05) anyVisible = true;
        // Clamp horizon vertices gently onto the sphere rim for crisp back-face clipping
        final clamped = p.z < 0.0 ? _projectToLimb(p, proj) : p;
        if (i == 0) {
          _scratchPath.moveTo(clamped.x, clamped.y);
        } else {
          _scratchPath.lineTo(clamped.x, clamped.y);
        }
      }
      if (!anyVisible) return;
      _scratchPath.close();
      fillPaint.color = Color(poly.colorHex);
      canvas.drawPath(_scratchPath, fillPaint);
      if (isIndia) {
        canvas.drawPath(
          _scratchPath,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = const Color(0xFF38BDF8).withValues(alpha: 0.72),
        );
      } else {
        canvas.drawPath(_scratchPath, strokePaint);
      }
    }

    for (final poly in kWorldGeoPolygons) {
      renderPoly(poly);
    }
    renderPoly(kIndiaHighlightPolygon, isIndia: true);
  }

  ProjectedPoint _projectToLimb(ProjectedPoint p, GlobeProjection proj) {
    final dx = p.x - proj.center.dx;
    final dy = p.y - proj.center.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 1e-4) return p;
    return ProjectedPoint(
      x: proj.center.dx + (dx / len) * proj.radius * 1.01,
      y: proj.center.dy + (dy / len) * proj.radius * 1.01,
      z: 0,
      visible: true,
    );
  }

  void _drawCloudBands(Canvas canvas, GlobeProjection proj) {
    final cloudPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.09);
    final drift = _animPhase * 12.0;

    // Lightweight translucent tropical/temperate cloud arcs
    const bands = [
      (16.0, 42.0, 26.0, 6.0),
      (8.0, 74.0, 22.0, 8.0),
      (28.0, 108.0, 30.0, 7.0),
      (46.0, 18.0, 34.0, 9.0),
      (-14.0, 88.0, 28.0, 7.0),
      (-32.0, 52.0, 38.0, 8.0),
      (22.0, -42.0, 32.0, 8.0),
      (36.0, -86.0, 26.0, 6.0),
    ];

    for (final b in bands) {
      final baseLat = b.$1;
      final startLon = b.$2 + drift;
      final span = b.$3;
      cloudPaint.strokeWidth = b.$4 * _camera.zoom;
      _scratchPath.reset();
      bool started = false;
      for (int i = 0; i <= 10; i++) {
        final t = i / 10.0;
        final lat = baseLat + math.sin(t * math.pi * 2) * 2.2;
        final lon = startLon + t * span;
        final p = proj.project(lat, lon);
        if (p.z > 0.08) {
          if (!started) {
            _scratchPath.moveTo(p.x, p.y);
            started = true;
          } else {
            _scratchPath.lineTo(p.x, p.y);
          }
        } else {
          started = false;
        }
      }
      if (started) canvas.drawPath(_scratchPath, cloudPaint);
    }
  }

  void _drawFlightRoutes(Canvas canvas, GlobeProjection proj) {
    final routePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final list = _aircraft;
    final selectedId = _selectedAircraftId;
    for (final ac in list) {
      // Only draw great-circle route arcs for REAL fetched origin -> destination routes.
      if (!ac.hasRoute) continue;
      final isSelected = ac.id == selectedId;

      const steps = 22;
      _scratchPath.reset();
      bool started = false;
      final peakLift = isSelected ? 0.088 : 0.048;

      for (int i = 0; i <= steps; i++) {
        final t = i / steps;
        final pt = GlobeProjection.slerp(
          ac.originLat,
          ac.originLon,
          ac.destLat,
          ac.destLon,
          t,
        );
        final altScale = 1.0 + math.sin(t * math.pi) * peakLift;
        final p = proj.project(pt.lat, pt.lon, altitudeScale: altScale);
        if (p.z > 0.0) {
          if (!started) {
            _scratchPath.moveTo(p.x, p.y);
            started = true;
          } else {
            _scratchPath.lineTo(p.x, p.y);
          }
        } else {
          started = false;
        }
      }

      if (isSelected) {
        routePaint
          ..strokeWidth = 3.8
          ..color = const Color(0xFF38BDF8).withValues(alpha: 0.32);
        canvas.drawPath(_scratchPath, routePaint);
        routePaint
          ..strokeWidth = 2.0
          ..color = const Color(0xFFFBBF24);
        canvas.drawPath(_scratchPath, routePaint);

        final orig = proj.project(ac.originLat, ac.originLon);
        final dest = proj.project(ac.destLat, ac.destLon);
        if (orig.z > 0) {
          canvas.drawCircle(Offset(orig.x, orig.y), 4.5, Paint()..color = const Color(0xFF34D399));
        }
        if (dest.z > 0) {
          canvas.drawCircle(Offset(dest.x, dest.y), 5.0, Paint()..color = const Color(0xFFFBBF24));
        }
      } else {
        routePaint
          ..strokeWidth = 1.0
          ..color = const Color(0xFF38BDF8).withValues(alpha: 0.28);
        canvas.drawPath(_scratchPath, routePaint);
      }
    }
  }

  void _drawAirports(Canvas canvas, GlobeProjection proj) {
    final pinPaint = Paint()..style = PaintingStyle.fill;
    final haloPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final showLabels = _camera.zoom >= 1.05;

    for (final ap in airports) {
      final p = proj.project(ap.latitude, ap.longitude);
      if (p.z <= 0.08) continue;

      if (ap.has3DModel) {
        haloPaint.color = const Color(0xFF22D3EE).withValues(alpha: 0.72);
        canvas.drawCircle(Offset(p.x, p.y), 5.4, haloPaint);
        pinPaint.color = const Color(0xFF38BDF8);
        canvas.drawCircle(Offset(p.x, p.y), 2.8, pinPaint);
      } else {
        final r = ap.isMajorHub ? 2.4 : 1.6;
        pinPaint.color = ap.isMajorHub
            ? const Color(0xFF93C5FD).withValues(alpha: 0.80)
            : const Color(0xFF94A3B8).withValues(alpha: 0.60);
        canvas.drawCircle(Offset(p.x, p.y), r, pinPaint);
      }

      if (showLabels && (ap.has3DModel || (_camera.zoom >= 1.35 && ap.isMajorHub))) {
        final labelText = ap.has3DModel ? '${ap.iata} 3D' : ap.iata;
        final tp = TextPainter(
          text: TextSpan(
            text: labelText,
            style: TextStyle(
              color: ap.has3DModel
                  ? const Color(0xFF67E8F9)
                  : const Color(0xFFE2E8F0).withValues(alpha: 0.78),
              fontSize: ap.has3DModel ? 9.5 : 8.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.35,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(p.x + (ap.has3DModel ? 6.8 : 4.2), p.y - 5.5));
      }
    }
  }

  void _drawAircraftBatch(Canvas canvas, GlobeProjection proj) {
    final camZoom = _camera.zoom;
    final detailedMarkers = camZoom >= 0.96;
    final show3DStalks = camZoom >= 1.38;
    final showTrails = camZoom >= 1.30;
    final markerPaint = Paint()..style = PaintingStyle.fill;
    final shadowPaint = Paint()..style = PaintingStyle.fill..color = const Color(0xFF020617).withValues(alpha: 0.55);
    final stalkPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75
      ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.34);
    final trailPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFDE047).withValues(alpha: 0.35);
    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = const Color(0xFF0F172A);

    final list = _aircraft;
    final selectedId = _selectedAircraftId;
    GlobeAircraft? selectedAc;
    ProjectedPoint? selectedPt;
    ProjectedPoint? selectedGround;

    for (final ac in list) {
      final altScale = ac.onGround ? 1.003 : 1.008 + (ac.altitudeFt / 45000.0).clamp(0.0, 1.0) * 0.042;
      final p = proj.project(ac.latitude, ac.longitude, altitudeScale: altScale);
      if (!p.visible || p.z <= 0.02) continue;

      final gPt = (!ac.onGround && (show3DStalks || ac.id == selectedId))
          ? proj.project(ac.latitude, ac.longitude, altitudeScale: 1.0)
          : null;

      final isSelected = ac.id == selectedId;
      if (isSelected) {
        selectedAc = ac;
        selectedPt = p;
        selectedGround = gPt;
        continue; // Paint selected aircraft cleanly on top last
      }

      if (show3DStalks && gPt != null && gPt.z > 0.02) {
        canvas.drawLine(Offset(gPt.x, gPt.y), Offset(p.x, p.y), stalkPaint);
        canvas.drawCircle(Offset(gPt.x, gPt.y), 1.3, shadowPaint);
      }

      if (!detailedMarkers) {
        markerPaint.color = ac.onGround
            ? const Color(0xFF94A3B8).withValues(alpha: 0.72)
            : const Color(0xFFFACC15).withValues(alpha: 0.88);
        canvas.drawCircle(Offset(p.x, p.y), 2.1, markerPaint);
        continue;
      }

      final angle = proj.projectHeadingAngle(ac.latitude, ac.longitude, ac.headingDeg);
      if (showTrails && !ac.onGround && ac.groundSpeedKts > 60) {
        final len = (ac.groundSpeedKts / 500.0 * 14.0).clamp(5.0, 16.0);
        canvas.drawLine(
          Offset(p.x, p.y),
          Offset(p.x - math.cos(angle) * len, p.y - math.sin(angle) * len),
          trailPaint,
        );
      }

      final catScale = ac.category == 'super'
          ? 1.04
          : (ac.category == 'quad'
              ? 0.96
              : (ac.category == 'heavy'
                  ? 0.92
                  : (ac.category == 'regional' || ac.category == 'heli' ? 0.74 : 0.84)));
      final scale = catScale * (0.80 + camZoom * 0.14).clamp(0.72, 1.34);

      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(angle);
      canvas.scale(scale);
      markerPaint.color = ac.onGround
          ? const Color(0xFFCBD5E1)
          : (ac.category == 'military'
              ? const Color(0xFFF97316)
              : (ac.category == 'heli'
                  ? const Color(0xFF34D399)
                  : (ac.category == 'super' || ac.category == 'quad'
                      ? const Color(0xFFFBBF24)
                      : const Color(0xFFFDE047))));
      final shape = _shapeForCategory(ac.category);
      canvas.drawPath(shape, markerPaint);
      canvas.drawPath(shape, outlinePaint);
      canvas.restore();
    }

    // Selected aircraft rendered last on top with 3D altitude stalk, glowing pulse ring & callsign badge
    if (selectedAc != null && selectedPt != null) {
      if (selectedGround != null && selectedGround.z > 0.0) {
        canvas.drawLine(
          Offset(selectedGround.x, selectedGround.y),
          Offset(selectedPt.x, selectedPt.y),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0xFF38BDF8).withValues(alpha: 0.75),
        );
        canvas.drawCircle(
          Offset(selectedGround.x, selectedGround.y),
          3.2,
          Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.55),
        );
      }

      final angle = proj.projectHeadingAngle(
        selectedAc.latitude,
        selectedAc.longitude,
        selectedAc.headingDeg,
      );
      final pulse = 1.0 + 0.18 * math.sin(_animPhase * math.pi * 4);
      canvas.drawCircle(
        Offset(selectedPt.x, selectedPt.y),
        14.0 * pulse,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFF38BDF8).withValues(alpha: 0.85),
      );
      canvas.drawCircle(
        Offset(selectedPt.x, selectedPt.y),
        10.0,
        Paint()..color = const Color(0xFF0EA5E9).withValues(alpha: 0.24),
      );
      canvas.save();
      canvas.translate(selectedPt.x, selectedPt.y);
      canvas.rotate(angle);
      canvas.scale(1.26);
      final shape = _shapeForCategory(selectedAc.category);
      canvas.drawPath(shape, Paint()..color = const Color(0xFF38BDF8));
      canvas.drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.white,
      );
      canvas.restore();

      final tp = TextPainter(
        text: TextSpan(
          text: ' ${selectedAc.callsign} ',
          style: const TextStyle(
            color: Color(0xFF020617),
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(selectedPt.x + 12, selectedPt.y - 20, tp.width + 6, tp.height + 4),
        const Radius.circular(5),
      );
      canvas.drawRRect(badgeRect, Paint()..color = const Color(0xFF38BDF8));
      tp.paint(canvas, Offset(selectedPt.x + 15, selectedPt.y - 18));
    }
  }

  @override
  bool shouldRepaint(covariant NativeEarthGlobePainter oldDelegate) {
    return oldDelegate.camera != camera ||
        oldDelegate.selectedAircraftId != selectedAircraftId ||
        oldDelegate.showRoutes != showRoutes ||
        oldDelegate.showClouds != showClouds ||
        oldDelegate.animPhase != animPhase ||
        oldDelegate.aircraft != aircraft;
  }
}
