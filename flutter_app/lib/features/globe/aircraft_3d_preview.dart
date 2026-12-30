import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../data/top_airports_3d.dart';

/// Interactive drag-to-orbit 3D aircraft preview built in pure Flutter Canvas
/// (zero WebView). Driven by real aircraft dimensions from [resolveAircraftSpec3D].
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
  double _yaw = -0.62;
  double _pitch = 0.34;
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

class _V3 {
  final double x, y, z;
  const _V3(this.x, this.y, this.z);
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
    final cy = size.height / 2 + 8;
    final maxDim = math.max(spec.lengthM, spec.wingspanM);
    final scale = (math.min(size.width * 0.72, size.height * 0.85)) / maxDim;

    final cosY = math.cos(yaw), sinY = math.sin(yaw);
    final cosP = math.cos(pitch), sinP = math.sin(pitch);

    Offset proj(_V3 p) {
      final rx = p.x * cosY - p.z * sinY;
      final rz = p.x * sinY + p.z * cosY;
      final ry = p.y * cosP - rz * sinP;
      final dz = p.y * sinP + rz * cosP;
      final persp = 1.0 / (1.0 + dz / (maxDim * 3.4));
      return Offset(cx + rx * scale * persp, cy - ry * scale * persp);
    }

    double depth(_V3 p) {
      final rz = p.x * sinY + p.z * cosY;
      return p.y * sinP + rz * cosP;
    }

    // Subtle ground reference grid ellipse
    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.14);
    for (int i = -2; i <= 2; i++) {
      final z = i * maxDim * 0.25;
      canvas.drawLine(proj(_V3(-maxDim * 0.55, -spec.tailHeightM * 0.55, z)), proj(_V3(maxDim * 0.55, -spec.tailHeightM * 0.55, z)), gridPaint);
    }

    final faces = <(double, Path, Color, Color)>[];

    void addPoly(List<_V3> pts, Color baseColor, {Color? stroke}) {
      final path = Path();
      double zSum = 0;
      for (int i = 0; i < pts.length; i++) {
        final o = proj(pts[i]);
        if (i == 0) {
          path.moveTo(o.dx, o.dy);
        } else {
          path.lineTo(o.dx, o.dy);
        }
        zSum += depth(pts[i]);
      }
      path.close();
      faces.add((zSum / pts.length, path, baseColor, stroke ?? const Color(0xFF1E293B).withValues(alpha: 0.45)));
    }

    final halfL = spec.lengthM / 2.0;
    final halfW = spec.wingspanM / 2.0;
    final fR = spec.fuselageWidthM / 2.0;
    final wingY = spec.wingMount == 'high' ? fR * 0.72 : (spec.wingMount == 'mid' ? 0.0 : -fR * 0.52);

    // 1. Fuselage octagon prism segments (nose cone -> main body -> tail cone)
    final ringSpecs = [
      (halfL, 0.22),
      (halfL * 0.76, 0.86),
      (halfL * 0.52, 1.0),
      (-halfL * 0.55, 1.0),
      (-halfL * 0.86, 0.52),
      (-halfL, 0.14),
    ];
    for (int s = 0; s < ringSpecs.length - 1; s++) {
      final (z0, r0) = ringSpecs[s];
      final (z1, r1) = ringSpecs[s + 1];
      const segs = 10;
      for (int k = 0; k < segs; k++) {
        final a0 = (k / segs) * math.pi * 2;
        final a1 = ((k + 1) / segs) * math.pi * 2;
        double topBoost0 = 1.0;
        double topBoost1 = 1.0;
        if (spec.upperDeck == 'a380-full' && z0 < halfL * 0.65 && z0 > -halfL * 0.65) {
          topBoost0 = 1.38;
        } else if (spec.upperDeck == 'b747-hump' && z0 > halfL * 0.15 && z0 < halfL * 0.78) {
          topBoost0 = 1.42;
        }
        if (spec.upperDeck == 'a380-full' && z1 < halfL * 0.65 && z1 > -halfL * 0.65) {
          topBoost1 = 1.38;
        } else if (spec.upperDeck == 'b747-hump' && z1 > halfL * 0.15 && z1 < halfL * 0.78) {
          topBoost1 = 1.42;
        }
        final y0a = math.sin(a0) > 0 ? math.sin(a0) * fR * r0 * topBoost0 : math.sin(a0) * fR * r0;
        final y0b = math.sin(a1) > 0 ? math.sin(a1) * fR * r0 * topBoost0 : math.sin(a1) * fR * r0;
        final y1a = math.sin(a0) > 0 ? math.sin(a0) * fR * r1 * topBoost1 : math.sin(a0) * fR * r1;
        final y1b = math.sin(a1) > 0 ? math.sin(a1) * fR * r1 * topBoost1 : math.sin(a1) * fR * r1;
        final shade = (0.68 + 0.30 * math.sin((a0 + a1) / 2)).clamp(0.42, 0.98);
        final isMask = spec.cockpitMask && s == 0 && math.sin((a0 + a1) / 2) > 0.25;
        final col = isMask
            ? const Color(0xFF0F172A)
            : Color.lerp(const Color(0xFF64748B), const Color(0xFFF8FAFC), shade)!;
        addPoly(
          [
            _V3(math.cos(a0) * fR * r0, y0a, z0),
            _V3(math.cos(a1) * fR * r0, y0b, z0),
            _V3(math.cos(a1) * fR * r1, y1b, z1),
            _V3(math.cos(a0) * fR * r1, y1a, z1),
          ],
          col,
          stroke: Colors.transparent,
        );
      }
    }

    // 2. Cockpit visor accent for non-mask aircraft
    if (!spec.cockpitMask) {
      addPoly(
        [
          _V3(-fR * 0.56, fR * 0.54, halfL * 0.78),
          _V3(fR * 0.56, fR * 0.54, halfL * 0.78),
          _V3(fR * 0.38, fR * 0.30, halfL * 0.90),
          _V3(-fR * 0.38, fR * 0.30, halfL * 0.90),
        ],
        const Color(0xFF0F172A),
        stroke: const Color(0xFF38BDF8).withValues(alpha: 0.4),
      );
    }

    // 3. Main wings or helicopter rotor
    if (spec.engineType == 'rotor') {
      final rLen = spec.wingspanM * 0.56;
      for (int b = 0; b < 4; b++) {
        final a = yaw * 2.2 + b * math.pi / 2;
        addPoly(
          [
            _V3(math.cos(a) * 0.4, fR * 1.45, math.sin(a) * 0.4),
            _V3(math.cos(a + 0.08) * rLen, fR * 1.45, math.sin(a + 0.08) * rLen),
            _V3(math.cos(a - 0.08) * rLen, fR * 1.45, math.sin(a - 0.08) * rLen),
          ],
          const Color(0xFF94A3B8),
        );
      }
    } else {
      final sweep = math.tan(spec.wingSweepDeg * math.pi / 180.0) * halfW;
      final rootChord = spec.lengthM * 0.22;
      final tipChord = spec.lengthM * (spec.engineType == 'fighter' ? 0.09 : 0.055);
      final rootZ = spec.lengthM * 0.09;
      final dihedral = spec.wingMount == 'high' ? 0.0 : maxDim * 0.032;

      for (final side in const [-1.0, 1.0]) {
        final tipZ = rootZ - sweep;
        addPoly(
          [
            _V3(side * fR * 0.8, wingY, rootZ),
            _V3(side * halfW, wingY + dihedral, tipZ),
            _V3(side * halfW, wingY + dihedral, tipZ - tipChord),
            _V3(side * fR * 0.8, wingY, rootZ - rootChord),
          ],
          const Color(0xFFE2E8F0),
        );

        // Winglets
        if (spec.wingletStyle != 'none') {
          final wH = spec.wingletStyle == 'cant' ? maxDim * 0.058 : maxDim * 0.044;
          final wOut = spec.wingletStyle == 'raked' ? maxDim * 0.045 : maxDim * 0.012;
          addPoly(
            [
              _V3(side * halfW, wingY + dihedral, tipZ),
              _V3(side * (halfW + wOut), wingY + dihedral + wH, tipZ - tipChord * 0.7),
              _V3(side * (halfW + wOut), wingY + dihedral + wH, tipZ - tipChord * 1.4),
              _V3(side * halfW, wingY + dihedral, tipZ - tipChord),
            ],
            const Color(0xFF0EA5E9),
          );
        }

        // Underwing engines
        if (spec.engineMount == 'underwing') {
          final engFracs = spec.engineCount == 4 ? const [0.34, 0.61] : const [0.33];
          for (final frac in engFracs) {
            final ex = side * (fR + (halfW - fR) * frac);
            final ez = rootZ - sweep * frac + spec.engineDiameterM * 0.9;
            final ey = wingY + dihedral * frac - spec.engineDiameterM * 0.62;
            final er = spec.engineDiameterM * 0.56;
            final eL = spec.engineDiameterM * 1.9;
            addPoly(
              [
                _V3(ex - er, ey + er * 0.5, ez),
                _V3(ex + er, ey + er * 0.5, ez),
                _V3(ex + er, ey + er * 0.5, ez - eL),
                _V3(ex - er, ey + er * 0.5, ez - eL),
              ],
              const Color(0xFFCBD5E1),
            );
            addPoly(
              [
                _V3(ex - er, ey - er * 0.5, ez),
                _V3(ex + er, ey - er * 0.5, ez),
                _V3(ex + er, ey + er * 0.5, ez),
                _V3(ex - er, ey + er * 0.5, ez),
              ],
              const Color(0xFF0F172A),
            );
          }
        }
      }
    }

    // 4. Horizontal stabilizer & Vertical tail fin(s)
    final tailZ = -halfL * 0.80;
    final hSpan = spec.wingspanM * 0.21;
    final hY = spec.tailType == 't-tail' ? spec.tailHeightM * 0.82 : fR * 0.35;
    for (final side in const [-1.0, 1.0]) {
      addPoly(
        [
          _V3(0, hY, tailZ + 2.0),
          _V3(side * hSpan, hY + 0.5, tailZ - 3.0),
          _V3(side * hSpan, hY + 0.5, tailZ - 5.2),
          _V3(0, hY, tailZ - 3.4),
        ],
        const Color(0xFFCBD5E1),
      );
    }

    if (spec.tailType == 'twin-fin') {
      for (final side in const [-1.0, 1.0]) {
        addPoly(
          [
            _V3(side * fR * 1.1, fR * 0.5, -halfL * 0.62),
            _V3(side * fR * 1.85, spec.tailHeightM * 0.86, -halfL * 0.88),
            _V3(side * fR * 1.85, spec.tailHeightM * 0.86, -halfL * 1.02),
            _V3(side * fR * 1.1, fR * 0.4, -halfL * 0.94),
          ],
          const Color(0xFF0284C7),
        );
      }
    } else {
      addPoly(
        [
          _V3(0, fR * 0.55, -halfL * 0.60),
          _V3(0, spec.tailHeightM * 0.86, -halfL * 0.88),
          _V3(0, spec.tailHeightM * 0.86, -halfL * 1.02),
          _V3(0, fR * 0.3, -halfL * 0.96),
        ],
        const Color(0xFF0284C7),
      );
    }

    // Painter's sort back-to-front
    faces.sort((a, b) => a.$1.compareTo(b.$1));
    for (final f in faces) {
      canvas.drawPath(f.$2, Paint()..color = f.$3);
      if (f.$4.a > 0) {
        canvas.drawPath(
          f.$2,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6
            ..color = f.$4,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Aircraft3DModelPainter oldDelegate) {
    return oldDelegate.spec.typeCode != spec.typeCode ||
        oldDelegate.yaw != yaw ||
        oldDelegate.pitch != pitch;
  }
}
