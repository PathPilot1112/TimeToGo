import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme.dart';
import '../utils/geo_utils.dart';

class OfflineScreen extends StatefulWidget {
  final List<CachedOfflineFlight> items;
  final ValueChanged<String> onDelete;
  final VoidCallback onOpenRadar;

  const OfflineScreen({
    super.key,
    required this.items,
    required this.onDelete,
    required this.onOpenRadar,
  });

  @override
  State<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends State<OfflineScreen> {
  String? _selectedIcao;

  @override
  Widget build(BuildContext context) {
    final active = widget.items.isEmpty
        ? null
        : widget.items.firstWhere(
            (i) => i.state.icao24 == _selectedIcao,
            orElse: () => widget.items.first,
          );

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Offline Flight & Trajectory Cache', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        const Text(
          'View aircraft telemetry and observed trajectories saved to this device for airplane mode.',
          style: TextStyle(fontSize: 13, color: TimeToGoColors.slateMuted),
        ),
        const SizedBox(height: 20),
        if (widget.items.isEmpty)
          Container(
            padding: const EdgeInsets.all(40),
            decoration: BoxDecoration(
              color: TimeToGoColors.pureWhite,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: TimeToGoColors.outline),
            ),
            child: Column(
              children: [
                const Icon(Icons.cloud_off, size: 42, color: TimeToGoColors.royalBlue),
                const SizedBox(height: 12),
                const Text('No flights cached yet', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text(
                  'Tap Save Offline on any aircraft in the Radar tab to keep its route trail available offline.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: TimeToGoColors.slateMuted),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: TimeToGoColors.royalBlue,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: widget.onOpenRadar,
                  icon: const Icon(Icons.radar, size: 16),
                  label: const Text('Open Live Radar'),
                ),
              ],
            ),
          )
        else ...[
          if (active != null)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: TimeToGoColors.pureWhite,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: TimeToGoColors.outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${active.state.displayName} · ${active.state.icao24.toUpperCase()}',
                    style: monoStyle(fontSize: 12, color: TimeToGoColors.royalBlue),
                  ),
                  Text(
                    'Cached Snapshot · ${active.state.originCountry}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      height: 200,
                      width: double.infinity,
                      color: TimeToGoColors.mapWater,
                      child: CustomPaint(painter: _TrackPainter(active.track)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 28,
                    runSpacing: 12,
                    children: [
                      _stat('Cached Altitude', formatFeet(active.state.baroAltitude)),
                      _stat('Ground Speed', '${msToKmh(active.state.velocity) ?? '—'} km/h'),
                      _stat('Heading', active.state.trueTrack != null ? '${active.state.trueTrack!.round()}° ${compassDirection(active.state.trueTrack)}' : '—'),
                      _stat('Waypoints', '${active.track.length}'),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          Text('Saved Snapshots (${widget.items.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          ...widget.items.map(
            (item) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: active?.state.icao24 == item.state.icao24 ? TimeToGoColors.containerBlue : TimeToGoColors.pureWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: TimeToGoColors.outline),
              ),
              child: ListTile(
                onTap: () => setState(() => _selectedIcao = item.state.icao24),
                leading: const Icon(Icons.flight, color: TimeToGoColors.royalBlue),
                title: Text(item.state.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  '${msToKnots(item.state.velocity) ?? '—'} kts · ${item.track.length} pts · ${formatRelativeSec(item.cachedAtMs ~/ 1000)}',
                  style: monoStyle(fontSize: 11, color: TimeToGoColors.slateMuted),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: TimeToGoColors.slateMuted),
                  onPressed: () => widget.onDelete(item.state.icao24),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _stat(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: TimeToGoColors.slateMuted)),
          const SizedBox(height: 2),
          Text(value, style: monoStyle(fontSize: 15)),
        ],
      );
}

class _TrackPainter extends CustomPainter {
  final List<TrackWaypoint> track;
  _TrackPainter(this.track);

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFFCFDDF2)
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final y = (size.height / 4) * i;
      final x = (size.width / 4) * i;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    if (track.length < 2) return;
    final lats = track.map((p) => p.latitude).toList();
    final lons = track.map((p) => p.longitude).toList();
    final minLat = lats.reduce(math.min);
    final maxLat = lats.reduce(math.max);
    final minLon = lons.reduce(math.min);
    final maxLon = lons.reduce(math.max);
    final spanLat = math.max(0.2, maxLat - minLat);
    final spanLon = math.max(0.2, maxLon - minLon);
    const pad = 26.0;

    final path = Path();
    Offset? first;
    Offset? last;
    for (var i = 0; i < track.length; i++) {
      final p = track[i];
      final x = pad + ((p.longitude - minLon) / spanLon) * (size.width - pad * 2);
      final y = size.height - pad - ((p.latitude - minLat) / spanLat) * (size.height - pad * 2);
      final pt = Offset(x, y);
      if (i == 0) {
        first = pt;
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      last = pt;
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = TimeToGoColors.royalBlue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (first != null) {
      canvas.drawCircle(first, 5, Paint()..color = TimeToGoColors.deepNavy);
    }
    if (last != null) {
      canvas.drawCircle(last, 7, Paint()..color = TimeToGoColors.royalBlue);
      canvas.drawCircle(
        last,
        7,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrackPainter oldDelegate) => oldDelegate.track != track;
}
