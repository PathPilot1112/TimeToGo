import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../models/models.dart';
import '../theme.dart';
import '../utils/aircraft_shapes.dart';
import '../utils/geo_utils.dart';

class SpotterScreen extends StatefulWidget {
  final List<AircraftState> states;
  final LatLng referencePoint;
  final String? highlightedIcao;
  final Map<String, AircraftMeta> metaByIcao;
  final VoidCallback onRefresh;
  final ValueChanged<AircraftState> onTrackOnRadar;

  const SpotterScreen({
    super.key,
    required this.states,
    required this.referencePoint,
    this.highlightedIcao,
    required this.metaByIcao,
    required this.onRefresh,
    required this.onTrackOnRadar,
  });

  @override
  State<SpotterScreen> createState() => _SpotterScreenState();
}

class _SpotterScreenState extends State<SpotterScreen> {
  int _radiusKm = 120;
  String? _featuredIcao;

  @override
  Widget build(BuildContext context) {
    final nearby = widget.states
        .where((ac) => !ac.onGround && ac.latitude != null && ac.longitude != null)
        .map((ac) {
          final groundKm = haversineKm(
            widget.referencePoint.latitude,
            widget.referencePoint.longitude,
            ac.latitude!,
            ac.longitude!,
          );
          final altKm = math.max(0.0, (ac.baroAltitude ?? 0.0) / 1000.0);
          final slantKm = math.sqrt(groundKm * groundKm + altKm * altKm);
          final elevation = elevationAngleDeg(groundKm, ac.baroAltitude);
          final bearing = bearingDeg(
            widget.referencePoint.latitude,
            widget.referencePoint.longitude,
            ac.latitude!,
            ac.longitude!,
          );
          return (ac: ac, groundKm: groundKm, slantKm: slantKm, elevation: elevation, bearing: bearing);
        })
        .where((item) => item.groundKm <= _radiusKm)
        .toList()
      ..sort((a, b) => a.groundKm.compareTo(b.groundKm));

    final targetIcao = _featuredIcao ?? widget.highlightedIcao;
    final active = nearby.cast<({AircraftState ac, double groundKm, double slantKm, int elevation, double bearing})?>().firstWhere(
          (item) => item!.ac.icao24 == targetIcao,
          orElse: () => nearby.isEmpty ? null : nearby.first,
        );

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Overhead Sky Spotter', style: Theme.of(context).textTheme.headlineMedium),
                const Text(
                  'Live aircraft passing above your horizon, ranked by proximity.',
                  style: TextStyle(fontSize: 13, color: TimeToGoColors.slateMuted),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r in const [65, 120, 250])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('$r km', style: TextStyle(fontSize: 12, color: _radiusKm == r ? Colors.white : TimeToGoColors.ink)),
                      selected: _radiusKm == r,
                      selectedColor: TimeToGoColors.royalBlue,
                      onSelected: (_) => setState(() => _radiusKm = r),
                    ),
                  ),
                IconButton(onPressed: widget.onRefresh, icon: const Icon(Icons.refresh, color: TimeToGoColors.royalBlue)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (active != null)
          Builder(builder: (context) {
            final meta = widget.metaByIcao[active.ac.icao24];
            final cat = classifyAircraft(
              typeCode: meta?.typeCode,
              callsign: active.ac.callsign,
              baroAltitude: active.ac.baroAltitude,
              velocity: active.ac.velocity,
              onGround: active.ac.onGround,
            );
            final style = kAircraftStyles[cat]!;
            return Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: TimeToGoColors.deepNavy,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (meta?.photoUrl != null)
                    SizedBox(
                      height: 190,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            meta!.photoUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                          if (meta.photographer != null)
                            Positioned(
                              left: 12,
                              bottom: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Photo: ${meta.photographer} · Planespotters.net',
                                  style: const TextStyle(fontSize: 10, color: Colors.white),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              active.elevation >= 30 ? 'High Overhead' : 'Approaching Horizon',
                              style: const TextStyle(color: TimeToGoColors.skyBlue, fontWeight: FontWeight.w600, fontSize: 12),
                            ),
                            Text(
                              'Elevation ${active.elevation}° · ${active.slantKm.toStringAsFixed(1)} km slant',
                              style: monoStyle(fontSize: 12, color: Colors.white),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          children: [
                            Text(
                              active.ac.displayName,
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white),
                            ),
                            if (meta?.registration != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white12,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  meta!.registration!,
                                  style: monoStyle(fontSize: 12, color: TimeToGoColors.skyBlue),
                                ),
                              ),
                          ],
                        ),
                        Text(
                          '${meta?.model ?? style.label}${meta?.owner != null ? ' · ${meta!.owner}' : ''} · ICAO24 ${active.ac.icao24.toUpperCase()}',
                          style: const TextStyle(fontSize: 13, color: Colors.white70),
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 28,
                          runSpacing: 12,
                          children: [
                            _darkMetric('Altitude', formatFeet(active.ac.baroAltitude)),
                            _darkMetric('Speed', '${msToKnots(active.ac.velocity) ?? '—'} kts'),
                            _darkMetric('Bearing', '${active.bearing.round()}° ${compassDirection(active.bearing)}'),
                            _darkMetric('Vert. Rate', '${msToFpm(active.ac.verticalRate) ?? 0} fpm'),
                          ],
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: TimeToGoColors.royalBlue,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => widget.onTrackOnRadar(active.ac),
                          icon: const Icon(Icons.radar, size: 16),
                          label: const Text('Track on Radar'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          })
        else
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: TimeToGoColors.deepNavy,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                const Icon(Icons.explore, color: TimeToGoColors.skyBlue, size: 36),
                const SizedBox(height: 10),
                Text(
                  'No airborne aircraft within $_radiusKm km right now.',
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ],
            ),
          ),
        const SizedBox(height: 20),
        Text('Nearby Aircraft (${nearby.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        ...nearby.take(15).map(
          (item) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: active?.ac.icao24 == item.ac.icao24 ? TimeToGoColors.containerBlue : TimeToGoColors.pureWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: active?.ac.icao24 == item.ac.icao24 ? TimeToGoColors.royalBlue : TimeToGoColors.outline,
              ),
            ),
            child: ListTile(
              onTap: () => setState(() => _featuredIcao = item.ac.icao24),
              title: Text(item.ac.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                '${formatFeet(item.ac.baroAltitude)} · ${item.elevation}° elev · ${compassDirection(item.bearing)}',
                style: monoStyle(fontSize: 11, color: TimeToGoColors.slateMuted),
              ),
              trailing: Text(
                '${item.groundKm.toStringAsFixed(1)} km',
                style: monoStyle(fontSize: 13, color: TimeToGoColors.royalBlue),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _darkMetric(String label, String val) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.white60)),
          const SizedBox(height: 2),
          Text(val, style: monoStyle(fontSize: 15, color: Colors.white)),
        ],
      );
}
