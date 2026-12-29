import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../models/models.dart';
import '../theme.dart';
import '../utils/aircraft_shapes.dart';
import '../utils/geo_utils.dart';

class SkyArScreen extends StatefulWidget {
  final List<AircraftState> states;
  final Map<String, AircraftMeta> metaByIcao;
  final LatLng? userLocation;
  final String? userLocationLabel;
  final double? userAltitudeM;
  final LatLng fallbackCenter;
  final VoidCallback onLocateMe;
  final ValueChanged<AircraftState> onSelectAircraft;

  const SkyArScreen({
    super.key,
    required this.states,
    required this.metaByIcao,
    required this.userLocation,
    required this.userLocationLabel,
    required this.userAltitudeM,
    required this.fallbackCenter,
    required this.onLocateMe,
    required this.onSelectAircraft,
  });

  @override
  State<SkyArScreen> createState() => _SkyArScreenState();
}

class _ArTarget {
  final AircraftState ac;
  final ApproachPrediction prediction;
  final AircraftMeta? meta;

  const _ArTarget({
    required this.ac,
    required this.prediction,
    this.meta,
  });
}

double _wrapAngleDiff(double targetDeg, double refDeg) =>
    ((targetDeg - refDeg + 540.0) % 360.0) - 180.0;

class _SkyArScreenState extends State<SkyArScreen> {
  static const double _hfovDeg = 68.0;
  static const double _vfovDeg = 54.0;

  late final MobileScannerController _camCtrl;
  bool _cameraEnabled = true;
  double _aimAzimuth = 0.0;
  double _aimPitch = 26.0;
  int _incomingIndex = 0;

  LatLng get _observerLatLng => widget.userLocation ?? widget.fallbackCenter;

  List<_ArTarget> get _targets {
    final obs = _observerLatLng;
    final list = <_ArTarget>[];
    for (final ac in widget.states) {
      if (ac.onGround || ac.latitude == null || ac.longitude == null) continue;
      final meta = widget.metaByIcao[ac.icao24];
      final pred = predictApproachToUser(
        userLat: obs.latitude,
        userLon: obs.longitude,
        userAltM: widget.userAltitudeM,
        acLat: ac.latitude!,
        acLon: ac.longitude!,
        acBaroAltM: ac.baroAltitude,
        acGeoAltM: ac.geoAltitude,
        acTrackDeg: ac.trueTrack,
        velocityMs: ac.velocity,
        verticalRateMs: ac.verticalRate,
        onGround: ac.onGround,
        callsign: ac.callsign,
        owner: meta?.owner,
        originCountry: ac.originCountry,
      );
      if (pred.metrics.slantKm <= 115.0) {
        list.add(_ArTarget(ac: ac, prediction: pred, meta: meta));
      }
    }
    list.sort((a, b) => b.prediction.score.compareTo(a.prediction.score));
    return list.take(28).toList();
  }

  List<_ArTarget> get _incomingRankings {
    final all = _targets;
    final inbound = all.where((t) => t.prediction.isLikelyIncoming).toList();
    return inbound.isNotEmpty ? inbound : all;
  }

  @override
  void initState() {
    super.initState();
    _camCtrl = MobileScannerController();
    final rankings = _incomingRankings;
    if (rankings.isNotEmpty) {
      _aimAzimuth = rankings.first.prediction.metrics.bearingDeg;
      _aimPitch = rankings.first.prediction.metrics.elevationDeg.toDouble().clamp(6.0, 78.0);
    }
  }

  @override
  void dispose() {
    _camCtrl.dispose();
    super.dispose();
  }

  void _aimAt(_ArTarget target) {
    setState(() {
      _aimAzimuth = target.prediction.metrics.bearingDeg;
      _aimPitch = target.prediction.metrics.elevationDeg.toDouble().clamp(4.0, 82.0);
    });
  }

  String _fmtDist(double km) =>
      km < 1 ? '${(km * 1000).round()} m' : (km < 100 ? '${km.toStringAsFixed(1)} km' : '${km.round()} km');

  @override
  Widget build(BuildContext context) {
    final targets = _targets;
    final incoming = _incomingRankings;
    final activeIncoming = incoming.isNotEmpty ? incoming[_incomingIndex % incoming.length] : null;
    final activeDeltaAz = activeIncoming != null
        ? _wrapAngleDiff(activeIncoming.prediction.metrics.bearingDeg, _aimAzimuth).round()
        : 0;
    final activeInView = activeIncoming != null &&
        activeDeltaAz.abs() <= _hfovDeg / 2 &&
        (activeIncoming.prediction.metrics.elevationDeg - _aimPitch).abs() <= _vfovDeg / 2;

    return Scaffold(
      backgroundColor: const Color(0xFF050E24),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final horizonY = (h * (0.5 + (_aimPitch / _vfovDeg))).clamp(60.0, h - 60.0);

          return Stack(
            fit: StackFit.expand,
            children: [
              // Atmospheric Sky Dome Fallback Backdrop
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF06122E), Color(0xFF0E295E), Color(0xFF163A70), Color(0xFF091326)],
                  ),
                ),
              ),

              // Live Rear Camera Viewfinder
              if (_cameraEnabled)
                MobileScanner(
                  controller: _camCtrl,
                  fit: BoxFit.cover,
                  onDetect: (_) {},
                ),

              // Contrast Scrim for Outdoor HUD Readability
              IgnorePointer(
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x99040B1C), Colors.transparent, Color(0xCC040B1C)],
                    ),
                  ),
                ),
              ),

              // Drag-to-Sweep Interactive Gesture Surface
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanUpdate: (details) {
                  setState(() {
                    _aimAzimuth = (_aimAzimuth - details.delta.dx * 0.28 + 360.0) % 360.0;
                    _aimPitch = (_aimPitch + details.delta.dy * 0.22).clamp(-8.0, 88.0);
                  });
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Horizon & Aim Reticle
                    CustomPaint(
                      painter: _SkyHudPainter(horizonY: horizonY, aimAzimuth: _aimAzimuth),
                    ),

                    // Projected Live Aircraft Markers
                    for (final item in targets)
                      if (_isMarkerVisible(item, w, h))
                        _buildProjectedMarker(item, activeIncoming, w, h),
                  ],
                ),
              ),

              // Top Header & Compass Strip
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.of(context).pop(),
                            child: GlassSurface(
                              dark: true,
                              radius: 999,
                              child: const SizedBox(
                                width: 44,
                                height: 44,
                                child: Icon(Icons.close, color: Colors.white, size: 20),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Sky AR Approach Spotter',
                                  style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  widget.userLocationLabel != null
                                      ? 'From ${widget.userLocationLabel}${widget.userAltitudeM != null ? ' · ${widget.userAltitudeM!.round()}m elev' : ''}'
                                      : 'Drag sky to scan · Tap Locate for GPS',
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          if (widget.userLocation == null)
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: TimeToGoColors.royalBlue,
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              onPressed: widget.onLocateMe,
                              child: const Text('Locate', style: TextStyle(fontSize: 11.5)),
                            )
                          else
                            IconButton(
                              tooltip: _cameraEnabled ? 'Sky simulation mode' : 'Enable camera feed',
                              onPressed: () => setState(() => _cameraEnabled = !_cameraEnabled),
                              style: IconButton.styleFrom(backgroundColor: Colors.black38),
                              icon: Icon(
                                _cameraEnabled ? Icons.videocam : Icons.nights_stay_outlined,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: GlassSurface(
                          dark: true,
                          radius: 999,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          child: Text(
                            '${compassDirection(_aimAzimuth)} ${_aimAzimuth.round().toString().padLeft(3, '0')}°  ·  Pitch +${_aimPitch.round()}°',
                            style: monoStyle(fontSize: 11.5, color: const Color(0xFF7DD3FC)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Off-screen Directional Pointer for Top Incoming Flight
              if (activeIncoming != null && !activeInView)
                Center(
                  child: GestureDetector(
                    onTap: () => _aimAt(activeIncoming),
                    child: GlassSurface(
                      dark: true,
                      radius: 999,
                      borderColor: const Color(0xFF7DD3FC).withOpacity(0.55),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            activeDeltaAz < 0 ? Icons.arrow_back : Icons.explore,
                            color: const Color(0xFF7DD3FC),
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Turn ${activeDeltaAz.abs()}° ${activeDeltaAz < 0 ? 'Left' : 'Right'} · ${activeIncoming.prediction.predictedAirline}',
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          if (activeDeltaAz >= 0) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.arrow_forward, color: Color(0xFF7DD3FC), size: 16),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

              // Bottom Airline & Approach Predictor Card
              Positioned(
                left: 14,
                right: 14,
                bottom: 16,
                child: SafeArea(
                  top: false,
                  child: activeIncoming != null
                      ? GlassSurface(
                          dark: true,
                          radius: 24,
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${activeIncoming.prediction.phaseGuess.toUpperCase()}${activeIncoming.prediction.etaMinutes != null ? ' · ~${activeIncoming.prediction.etaMinutes == 0 ? 'Overhead now' : '${activeIncoming.prediction.etaMinutes}m away'}' : ''}',
                                      style: const TextStyle(
                                        color: Color(0xFF34D399),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    '${targets.length} in sky',
                                    style: monoStyle(fontSize: 10.5, color: const Color(0xFF7DD3FC)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: TimeToGoColors.royalBlue.withOpacity(0.35),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: const Color(0xFF7DD3FC).withOpacity(0.4)),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      activeIncoming.prediction.airlineCode,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${activeIncoming.prediction.predictedAirline} · ${activeIncoming.ac.displayName}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          '${_fmtDist(activeIncoming.prediction.metrics.slantKm)} · ${activeIncoming.prediction.metrics.elevationDeg}° up ${compassDirection(activeIncoming.prediction.metrics.bearingDeg)} · ${metersToFeet(activeIncoming.ac.baroAltitude) ?? '—'} ft',
                                          style: monoStyle(fontSize: 10.5, color: Colors.white70),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (incoming.length > 1)
                                    IconButton(
                                      tooltip: 'Next incoming flight',
                                      onPressed: () {
                                        final next = (_incomingIndex + 1) % incoming.length;
                                        setState(() => _incomingIndex = next);
                                        _aimAt(incoming[next]);
                                      },
                                      icon: const Icon(Icons.chevron_right, color: Colors.white),
                                    ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: TimeToGoColors.royalBlue,
                                      shape: const StadiumBorder(),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    ),
                                    onPressed: () {
                                      widget.onSelectAircraft(activeIncoming.ac);
                                      Navigator.of(context).pop();
                                    },
                                    child: const Text('Inspect', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        )
                      : const GlassSurface(
                          dark: true,
                          radius: 20,
                          padding: EdgeInsets.all(14),
                          child: Text(
                            'No airborne flights within 115 km right now. Move map sector or try again shortly.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  bool _isMarkerVisible(_ArTarget item, double w, double h) {
    final dxDeg = _wrapAngleDiff(item.prediction.metrics.bearingDeg, _aimAzimuth);
    final dyDeg = item.prediction.metrics.elevationDeg - _aimPitch;
    final x = w * (0.5 + dxDeg / _hfovDeg);
    final y = h * (0.5 - dyDeg / _vfovDeg);
    return x >= 24 && x <= w - 24 && y >= 88 && y <= h - 140;
  }

  Widget _buildProjectedMarker(
    _ArTarget item,
    _ArTarget? activeIncoming,
    double w,
    double h,
  ) {
    final dxDeg = _wrapAngleDiff(item.prediction.metrics.bearingDeg, _aimAzimuth);
    final dyDeg = item.prediction.metrics.elevationDeg - _aimPitch;
    final x = w * (0.5 + dxDeg / _hfovDeg);
    final y = h * (0.5 - dyDeg / _vfovDeg);
    final isFocus = activeIncoming?.ac.icao24 == item.ac.icao24;
    final cat = classifyAircraft(
      typeCode: item.meta?.typeCode ?? item.ac.typeCode,
      callsign: item.ac.callsign,
      baroAltitude: item.ac.baroAltitude,
      velocity: item.ac.velocity,
      onGround: item.ac.onGround,
    );

    return Positioned(
      left: (x - 84).clamp(8.0, math.max(8.0, w - 176)),
      top: (y - 38).clamp(86.0, math.max(86.0, h - 190)),
      child: GestureDetector(
        onTap: () {
          widget.onSelectAircraft(item.ac);
          Navigator.of(context).pop();
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 168,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: isFocus
                    ? TimeToGoColors.royalBlue.withOpacity(0.88)
                    : const Color(0xCC06112A),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isFocus
                      ? const Color(0xFF7DD3FC)
                      : (item.prediction.isLikelyIncoming
                          ? const Color(0xFF34D399)
                          : Colors.white30),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          item.ac.displayName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        _fmtDist(item.prediction.metrics.slantKm),
                        style: monoStyle(fontSize: 10, color: const Color(0xFF7DD3FC)),
                      ),
                    ],
                  ),
                  Text(
                    item.prediction.predictedAirline,
                    style: const TextStyle(color: Colors.white, fontSize: 10.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${metersToFeet(item.ac.baroAltitude) ?? '—'} ft · ${item.prediction.metrics.elevationDeg}° up',
                    style: monoStyle(fontSize: 9.5, color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: isFocus ? const Color(0xFF38BDF8) : const Color(0xDD06112A),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white70),
              ),
              alignment: Alignment.center,
              child: Transform.rotate(
                angle: ((item.ac.trueTrack ?? 0) * math.pi) / 180.0,
                child: AircraftSilhouette(
                  category: cat,
                  color: isFocus ? TimeToGoColors.deepNavy : const Color(0xFF7DD3FC),
                  size: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkyHudPainter extends CustomPainter {
  final double horizonY;
  final double aimAzimuth;

  const _SkyHudPainter({required this.horizonY, required this.aimAzimuth});

  @override
  void paint(Canvas canvas, Size size) {
    final horizonPaint = Paint()
      ..color = const Color(0x8838BDF8)
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(0, horizonY), Offset(size.width, horizonY), horizonPaint);

    final center = Offset(size.width / 2, size.height / 2);
    final ringPaint = Paint()
      ..color = Colors.white.withOpacity(0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, 28, ringPaint);

    final dotPaint = Paint()
      ..color = const Color(0xFF38BDF8)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 4, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _SkyHudPainter oldDelegate) =>
      oldDelegate.horizonY != horizonY || oldDelegate.aimAzimuth != aimAzimuth;
}
