import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme.dart';
import '../utils/geo_utils.dart';

class AltitudeChart extends StatelessWidget {
  final List<TrackWaypoint> track;

  const AltitudeChart({super.key, required this.track});

  @override
  Widget build(BuildContext context) {
    final valid = track.where((p) => p.baroAltitude != null && p.baroAltitude! >= 0).toList();
    if (valid.length < 2) {
      return Container(
        height: 92,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: TimeToGoColors.porcelain,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: TimeToGoColors.outline),
        ),
        child: const Text(
          'No altitude profile available for this track yet',
          style: TextStyle(fontSize: 12, color: TimeToGoColors.slateMuted),
        ),
      );
    }

    final maxAlt = valid.map((p) => p.baroAltitude!).reduce(math.max);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TimeToGoColors.porcelain,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TimeToGoColors.outline),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Altitude Profile',
                style: TextStyle(fontSize: 11, color: TimeToGoColors.slateMuted),
              ),
              Text(
                'Peak ${formatFeet(maxAlt)}',
                style: monoStyle(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 68,
            width: double.infinity,
            child: CustomPaint(painter: _AltitudePainter(valid)),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(formatHm(valid.first.time), style: monoStyle(fontSize: 10, color: TimeToGoColors.slateMuted)),
              Text('${valid.length} waypoints', style: monoStyle(fontSize: 10, color: TimeToGoColors.slateMuted)),
              Text(formatHm(valid.last.time), style: monoStyle(fontSize: 10, color: TimeToGoColors.slateMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _AltitudePainter extends CustomPainter {
  final List<TrackWaypoint> points;
  _AltitudePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final alts = points.map((p) => p.baroAltitude!).toList();
    final minAlt = alts.reduce(math.min);
    final maxAlt = math.max(alts.reduce(math.max), minAlt + 300);
    final spanAlt = math.max(100.0, maxAlt - minAlt);
    final minT = points.first.time.toDouble();
    final maxT = points.last.time.toDouble();
    final spanT = math.max(1.0, maxT - minT);

    final line = Path();
    final fill = Path();

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final x = ((p.time - minT) / spanT) * size.width;
      final y = size.height - (((p.baroAltitude! - minAlt) / spanAlt) * (size.height - 8) + 4);
      if (i == 0) {
        line.moveTo(x, y);
        fill.moveTo(x, size.height);
        fill.lineTo(x, y);
      } else {
        line.lineTo(x, y);
        fill.lineTo(x, y);
      }
    }
    fill.lineTo(size.width, size.height);
    fill.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          TimeToGoColors.royalBlue.withOpacity(0.22),
          TimeToGoColors.royalBlue.withOpacity(0.01),
        ],
      ).createShader(Offset.zero & size);

    final strokePaint = Paint()
      ..color = TimeToGoColors.royalBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(fill, fillPaint);
    canvas.drawPath(line, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _AltitudePainter oldDelegate) => oldDelegate.points != points;
}
