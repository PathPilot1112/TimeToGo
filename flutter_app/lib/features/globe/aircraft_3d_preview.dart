import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/rendering/mesh_3d_engine.dart';
import '../../data/top_airports_3d.dart';

/// Interactive drag-to-orbit 3D aircraft preview built in pure Flutter Canvas
/// (zero WebView). Driven by real aircraft dimensions from [resolveAircraftSpec3D]
/// and the unified 3D triangle mesh engine matching the Web PWA Three.js models.
class Aircraft3DPreview extends StatefulWidget {
  final String? typeCode;
  final double? altitudeFt;
  final String? label;

  const Aircraft3DPreview({
    super.key,
    required this.typeCode,
    this.altitudeFt,
    this.label,
  });

  @override
  State<Aircraft3DPreview> createState() => _Aircraft3DPreviewState();
}

class _Aircraft3DPreviewState extends State<Aircraft3DPreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin;
  double _yaw = -0.68;
  double _pitch = 0.30;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..addListener(() {
        if (!_dragging) {
          setState(() => _yaw = (_yaw + 0.008) % (math.pi * 2));
        }
      });
    _spin.repeat();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = resolveAircraftSpec3D(
      widget.typeCode,
      altM: widget.altitudeFt != null ? widget.altitudeFt! / 3.28084 : null,
    );

    return Container(
      height: 158,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0A1628), Color(0xFF132542)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (_) => _dragging = true,
            onPanUpdate: (d) {
              setState(() {
                _yaw += d.delta.dx * 0.015;
                _pitch = (_pitch - d.delta.dy * 0.012).clamp(-0.65, 1.15);
              });
            },
            onPanEnd: (_) => _dragging = false,
            child: CustomPaint(
              size: Size.infinite,
              painter: _Aircraft3DModelPainter(
                spec: spec,
                yaw: _yaw,
                pitch: _pitch,
              ),
            ),
          ),
          Positioned(
            top: 8,
            left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.45)),
              ),
              child: Text(
                '3D • ${spec.label.isNotEmpty ? spec.label : (widget.label ?? spec.typeCode)}',
                style: const TextStyle(
                  color: Color(0xFF7DD3FC),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 7,
            right: 10,
            child: Text(
              'Drag to orbit • ${spec.lengthM.toStringAsFixed(0)}m × ${spec.wingspanM.toStringAsFixed(0)}m • ${spec.engineCount} ${spec.engineType == "rotor" ? "rotor" : "eng"}',
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 9.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _Aircraft3DModelPainter extends CustomPainter {
  final AircraftSpec3D spec;
  final double yaw;
  final double pitch;

  const _Aircraft3DModelPainter({
    required this.spec,
    required this.yaw,
    required this.pitch,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2 + 12;
    final maxDim = math.max(spec.lengthM, spec.wingspanM).clamp(10.0, 90.0);
    final scale = (math.min(size.width * 0.74, size.height * 0.88)) / maxDim;
    final camDist = maxDim * 2.2;
    final focal = maxDim * 2.2;

    final cosY = math.cos(yaw), sinY = math.sin(yaw);
    final cosP = math.cos(pitch), sinP = math.sin(pitch);

    Offset proj(double x, double y, double z) {
      final rx = x * cosY - z * sinY;
      final rz = x * sinY + z * cosY;
      final ry = y * cosP - rz * sinP;
      final tz = y * sinP + rz * cosP;
      final persp = focal / math.max(1.0, tz + camDist);
      return Offset(cx + rx * scale * persp, cy - ry * scale * persp);
    }

    // Subtle ground reference grid beneath aircraft
    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.14);
    final gridY = -spec.fuselageHeightM * 0.62;
    for (int i = -2; i <= 2; i++) {
      final coord = i * maxDim * 0.24;
      canvas.drawLine(
        proj(-maxDim * 0.55, gridY, coord),
        proj(maxDim * 0.55, gridY, coord),
        gridPaint,
      );
      canvas.drawLine(
        proj(coord, gridY, -maxDim * 0.55),
        proj(coord, gridY, maxDim * 0.55),
        gridPaint,
      );
    }

    final isFighter = spec.engineType == 'fighter';
    final mesh = AircraftMeshBuilder.getCached(
      spec: spec,
      fuselageColor: isFighter ? const Color(0xFF64748B) : const Color(0xFFF8FAFC),
      tailColor: isFighter ? const Color(0xFF334155) : const Color(0xFF0284C7),
      stripeColor: isFighter ? const Color(0xFF475569) : const Color(0xFF0EA5E9),
      engineColor: isFighter ? const Color(0xFF475569) : const Color(0xFFE2E8F0),
      unitScale: 1.0,
      showGear: false,
      detail: MeshDetail.high,
    );

    Scene3DRenderer.render(
      canvas,
      mesh: mesh,
      center: Offset(cx, cy),
      scale: scale,
      yaw: yaw,
      pitch: pitch,
      camDist: camDist,
      focal: focal,
      ambient: 0.45,
      seamFixStroke: 0.55,
    );
  }

  @override
  bool shouldRepaint(covariant _Aircraft3DModelPainter oldDelegate) {
    return oldDelegate.spec.typeCode != spec.typeCode ||
        oldDelegate.yaw != yaw ||
        oldDelegate.pitch != pitch;
  }
}
