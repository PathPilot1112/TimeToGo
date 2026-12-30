import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../data/rail_stations.dart';
import '../services/loko_service.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/swipe_card_deck.dart';
import '../widgets/seating_plan_sheet.dart';

enum _TrainMapLayer { street, satellite }

class _IndiaMetro {
  final String key;
  final String name;
  final String city;
  final String lines;
  final String stations;
  final bool hasRealtime;
  final LatLng center;
  final String wikiQuery;

  const _IndiaMetro({
    required this.key,
    required this.name,
    required this.city,
    required this.lines,
    required this.stations,
    required this.hasRealtime,
    required this.center,
    required this.wikiQuery,
  });
}

const List<_IndiaMetro> _kIndiaMetros = [
  _IndiaMetro(key: 'delhi', name: 'Delhi Metro (DMRC)', city: 'Delhi', lines: '12 lines', stations: '288 stns', hasRealtime: true, center: LatLng(28.6139, 77.2090), wikiQuery: 'Delhi Metro train'),
  _IndiaMetro(key: 'kochi', name: 'Kochi Metro (KMRL)', city: 'Kochi', lines: '1 line + Water', stations: '25 stns', hasRealtime: true, center: LatLng(9.9816, 76.2999), wikiQuery: 'Kochi Metro train'),
  _IndiaMetro(key: 'mumbai', name: 'Mumbai Metro', city: 'Mumbai', lines: '4 lines', stations: '53+ stns', hasRealtime: false, center: LatLng(19.0760, 72.8777), wikiQuery: 'Mumbai Metro Line 3 train'),
  _IndiaMetro(key: 'bengaluru', name: 'Namma Metro', city: 'Bengaluru', lines: 'Purple & Green', stations: '69 stns', hasRealtime: false, center: LatLng(12.9716, 77.5946), wikiQuery: 'Namma Metro Bengaluru train'),
  _IndiaMetro(key: 'hyderabad', name: 'Hyderabad Metro', city: 'Hyderabad', lines: '3 lines', stations: '57 stns', hasRealtime: false, center: LatLng(17.3850, 78.4867), wikiQuery: 'Hyderabad Metro train'),
  _IndiaMetro(key: 'chennai', name: 'Chennai Metro', city: 'Chennai', lines: 'Blue & Green', stations: '41 stns', hasRealtime: true, center: LatLng(13.0827, 80.2707), wikiQuery: 'Chennai Metro train'),
  _IndiaMetro(key: 'pune', name: 'Pune Metro', city: 'Pune', lines: 'Purple & Aqua', stations: '29 stns', hasRealtime: false, center: LatLng(18.5204, 73.8567), wikiQuery: 'Pune Metro train'),
  _IndiaMetro(key: 'jaipur', name: 'Jaipur Metro', city: 'Jaipur', lines: 'Pink Line', stations: '11 stns', hasRealtime: false, center: LatLng(26.9124, 75.7873), wikiQuery: 'Jaipur Metro train'),
  _IndiaMetro(key: 'ahmedabad', name: 'Ahmedabad Metro', city: 'Ahmedabad', lines: 'Blue & Red', stations: '39 stns', hasRealtime: false, center: LatLng(23.0225, 72.5714), wikiQuery: 'Ahmedabad Metro train'),
];

class TrainsScreen extends StatefulWidget {
  final WeatherService weatherService;
  const TrainsScreen({super.key, required this.weatherService});

  @override
  State<TrainsScreen> createState() => _TrainsScreenState();
}

class _TrainsScreenState extends State<TrainsScreen> {
  final MapController _mapController = MapController();
  final LokoService _loko = LokoService();
  final TextEditingController _queryCtrl = TextEditingController();

  _IndiaMetro? _activeMetro;
  List<OsmStation> _stations = const [];
  bool _stationsBusy = false;
  WikimediaPhoto? _trainPhoto;

  // Extracted live pan-India trains running right now
  final Map<String, LiveExtractedTrain> _liveTrains = {};
  int _networkRunningCount = 0;
  _TrainMapLayer _mapLayer = _TrainMapLayer.street;
  bool _extracting = false;
  int _extractChecked = 0;
  int _extractTotal = kActiveTrunkTrains.length;
  bool _disposed = false;

  int _daysAgo = 0;
  String _stationCode = 'NDLS';
  List<LokoBoardRow> _board = const [];
  bool _boardLoading = false;
  List<LokoTrainHit> _hits = const [];
  LokoLiveStatusParsed? _selectedTrain;
  String? _notice;
  String? _blockedUrl;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _extractAllLiveTrains();
  }

  @override
  void dispose() {
    _disposed = true;
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _extractAllLiveTrains() async {
    if (_extracting) return;
    setState(() {
      _extracting = true;
      _extractChecked = 0;
      _extractTotal = kActiveTrunkTrains.length;
      _notice = null;
      _blockedUrl = null;
    });

    final result = await _loko.extractRunningTrains(
      trainNumbers: kActiveTrunkTrains,
      isCancelled: () => _disposed,
      onTrainFound: (item) {
        if (!mounted || _disposed) return;
        final existing = _liveTrains[item.status.trainNumber];
        if (existing != null && existing.status.stops.isNotEmpty && item.status.stops.isEmpty) {
          _liveTrains[item.status.trainNumber] = LiveExtractedTrain(
            status: existing.status,
            lat: item.lat,
            lon: item.lon,
            dayOffset: item.dayOffset,
          );
        } else {
          _liveTrains[item.status.trainNumber] = item;
        }
      },
      onProgress: (checked, total) {
        if (!mounted || _disposed) return;
        setState(() {
          _extractChecked = checked;
          _extractTotal = total;
        });
      },
    );

    if (!mounted || _disposed) return;
    setState(() {
      _extracting = false;
      if (result.totalNetworkRunning > 0) {
        _networkRunningCount = result.totalNetworkRunning;
      }
      if (result.blocked != null) {
        _notice = result.blocked!.message;
        _blockedUrl = result.blocked!.unblockUrl;
      }
    });
  }

  Future<void> _loadCityData(_IndiaMetro m) async {
    setState(() {
      _activeMetro = m;
      _stationsBusy = true;
    });
    _mapController.move(m.center, 11.5);
    final stations = await _loko.fetchOsmStations(m.key);
    if (!mounted) return;
    setState(() {
      _stations = stations;
      _stationsBusy = false;
    });
  }

  Future<void> _loadBoard(String code, {void Function(VoidCallback)? sheetSetState}) async {
    setState(() {
      _stationCode = code;
      _boardLoading = true;
      _notice = null;
      _blockedUrl = null;
    });
    sheetSetState?.call(() {});
    try {
      final rows = await _loko.stationBoard(code);
      if (!mounted) return;
      setState(() {
        _board = rows;
        _boardLoading = false;
      });
    } on LokoBlockedException catch (b) {
      if (!mounted) return;
      setState(() {
        _board = const [];
        _boardLoading = false;
        _notice = b.message;
        _blockedUrl = b.unblockUrl;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _board = const [];
        _boardLoading = false;
        _notice = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      sheetSetState?.call(() {});
    }
  }

  Future<void> _checkTrain(String trainNo, {int? daysAgoOverride}) async {
    final clean = trainNo.trim();
    if (clean.isEmpty) return;
    final existing = _liveTrains[clean];
    final effectiveDaysAgo = daysAgoOverride ?? existing?.dayOffset;

    setState(() {
      _busy = true;
      _notice = null;
      _blockedUrl = null;
      _hits = const [];
      _queryCtrl.text = clean;
      if (existing != null && daysAgoOverride == null) {
        _selectedTrain = existing.status;
        if (existing.dayOffset <= 2) _daysAgo = existing.dayOffset;
      }
    });
    try {
      final parsed = await _loko.liveStatusParsed(clean, daysAgo: effectiveDaysAgo);
      if (!mounted) return;
      final pos = _loko.resolveTrainPosition(parsed) ?? (existing != null ? (lat: existing.lat, lon: existing.lon) : null);
      setState(() {
        _selectedTrain = parsed;
        _trainPhoto = null;
        if (daysAgoOverride == null) {
          final todayIso = LokoService.istDateIso(0);
          final yIso = LokoService.istDateIso(1);
          final twoIso = LokoService.istDateIso(2);
          final jDate = parsed.journeyDate;
          if (jDate == todayIso || jDate == todayIso.split('-').reversed.join('-')) {
            _daysAgo = 0;
          } else if (jDate == yIso || jDate == yIso.split('-').reversed.join('-')) {
            _daysAgo = 1;
          } else if (jDate == twoIso || jDate == twoIso.split('-').reversed.join('-')) {
            _daysAgo = 2;
          }
        }
        if (pos != null) {
          _liveTrains[parsed.trainNumber] = LiveExtractedTrain(
            status: parsed,
            lat: pos.lat,
            lon: pos.lon,
            dayOffset: existing?.dayOffset ?? _daysAgo,
          );
        }
      });
      final cleanName = parsed.trainName
          .replaceAll(RegExp(r'\b(express|exp|sf|superfast|special|spl|mail)\b', caseSensitive: false), '')
          .trim();
      final photoQ = cleanName.length >= 4 ? '$cleanName Indian Railways train' : 'Vande Bharat Express train';
      _loko.fetchPhoto(photoQ).then((p) {
        if (mounted && _selectedTrain?.trainNumber == parsed.trainNumber) {
          setState(() => _trainPhoto = p);
        }
      });
      _fitTrainOnMap(parsed);
    } on LokoBlockedException catch (b) {
      if (mounted) {
        setState(() {
          _notice = b.message;
          _blockedUrl = b.unblockUrl;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _notice = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fitTrainOnMap(LokoLiveStatusParsed t) {
    final pts = <LatLng>[];
    for (final st in t.stops) {
      final fb = lookupRailStation(st.code);
      final lat = st.lat ?? fb?.lat;
      final lon = st.lon ?? fb?.lon;
      if (lat != null && lon != null) pts.add(LatLng(lat, lon));
    }
    if (pts.length >= 2) {
      final bounds = LatLngBounds.fromPoints(pts);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _mapController.fitCamera(
          CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(56), maxZoom: 10),
        );
      });
      return;
    }
    final pos = _loko.resolveTrainPosition(t);
    if (pos != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _mapController.move(LatLng(pos.lat, pos.lon), 8.5);
      });
    }
  }

  Future<void> _search() async {
    final q = _queryCtrl.text.trim();
    if (q.isEmpty) return;
    if (RegExp(r'^\d{4,5}$').hasMatch(q)) {
      await _checkTrain(q);
      return;
    }
    setState(() {
      _busy = true;
      _notice = null;
      _blockedUrl = null;
    });
    try {
      final list = await _loko.searchTrain(q);
      if (mounted) {
        setState(() => _hits = list.take(8).toList());
      }
    } on LokoBlockedException catch (b) {
      if (mounted) {
        setState(() {
          _notice = b.message;
          _blockedUrl = b.unblockUrl;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _notice = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openStationBoardSheet() {
    if (_board.isEmpty && !_boardLoading) {
      _loadBoard(_stationCode);
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.65,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Live Station Board', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    children: ['NDLS', 'CSMT', 'SBC', 'HWH', 'MAS', 'SC', 'PUNE'].map((c) {
                      return ChoiceChip(
                        label: Text(
                          c,
                          style: monoStyle(
                            fontSize: 11,
                            color: _stationCode == c ? Colors.white : TimeToGoColors.deepNavy,
                          ),
                        ),
                        selected: _stationCode == c,
                        selectedColor: TimeToGoColors.royalBlue,
                        onSelected: (_) {
                          final anchor = lookupRailStation(c);
                          if (anchor != null) {
                            _mapController.move(LatLng(anchor.lat, anchor.lon), 10.5);
                          }
                          _loadBoard(c, sheetSetState: setModalState);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  if (_boardLoading)
                    const LinearProgressIndicator()
                  else if (_board.isEmpty)
                    const Expanded(
                      child: Center(
                        child: Text(
                          'No departures returned for this station.',
                          style: TextStyle(fontSize: 12.5, color: TimeToGoColors.slateMuted),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.builder(
                        itemCount: _board.length,
                        itemBuilder: (_, i) {
                          final b = _board[i];
                          final c = trainDelayColor(parseBoardDelayMin(b.status), status: b.status);
                          return ListTile(
                            dense: true,
                            leading: Icon(Icons.train, color: c, size: 20),
                            title: Text(
                              '${b.number} · ${b.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              [b.platform != null ? 'PF ${b.platform}' : null, b.status]
                                  .whereType<String>()
                                  .join(' · '),
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: Text(b.time ?? '—', style: monoStyle(fontSize: 12)),
                            onTap: b.number != '—'
                                ? () {
                                    Navigator.pop(ctx);
                                    _checkTrain(b.number);
                                  }
                                : null,
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openMetrosSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.62,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Indian Metro Networks (OSM)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                  ],
                ),
                const Text(
                  'Tap a metro city to plot live OpenStreetMap stations on the map.',
                  style: TextStyle(fontSize: 12, color: TimeToGoColors.slateMuted),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView.builder(
                    itemCount: _kIndiaMetros.length,
                    itemBuilder: (_, i) {
                      final m = _kIndiaMetros[i];
                      final active = _activeMetro?.key == m.key;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: active ? TimeToGoColors.containerBlue : TimeToGoColors.porcelain,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: ListTile(
                          title: Text(m.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                          subtitle: Text('${m.lines} · ${m.stations}', style: const TextStyle(fontSize: 11.5)),
                          trailing: m.hasRealtime
                              ? const Text('GTFS-RT', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF059669)))
                              : null,
                          onTap: () {
                            Navigator.pop(ctx);
                            _loadCityData(m);
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _trainPin(Color color, {bool selected = false, double size = 30}) {
    final halo = selected ? size + 12 : size;
    return Container(
      width: halo,
      height: halo,
      decoration: BoxDecoration(
        color: selected ? color.withOpacity(0.22) : Colors.transparent,
        shape: BoxShape.circle,
        border: selected ? Border.all(color: color, width: 2) : null,
      ),
      alignment: Alignment.center,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 2),
          boxShadow: [
            BoxShadow(color: TimeToGoColors.deepNavy.withOpacity(0.24), blurRadius: 6, offset: const Offset(0, 2)),
          ],
        ),
        child: Icon(Icons.train, color: color, size: size * 0.56),
      ),
    );
  }

  List<Widget> _buildBaseTileLayers() {
    switch (_mapLayer) {
      case _TrainMapLayer.street:
        return [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'app.timetogo.radar',
          ),
        ];
      case _TrainMapLayer.satellite:
        return [
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
            userAgentPackageName: 'app.timetogo.radar',
          ),
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
            userAgentPackageName: 'app.timetogo.radar',
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _selectedTrain;
    final statusColor = t != null ? trainDelayColor(t.delayMin, status: t.runningStatus) : TimeToGoColors.royalBlue;
    final isWide = MediaQuery.of(context).size.width >= 900;

    // Live extracted pan-India train markers
    final extractedMarkers = _liveTrains.values.map((item) {
      final isSel = t?.trainNumber == item.status.trainNumber;
      final c = trainDelayColor(item.status.delayMin, status: item.status.runningStatus);
      return Marker(
        point: LatLng(item.lat, item.lon),
        width: isSel ? 50 : 38,
        height: isSel ? 50 : 38,
        child: GestureDetector(
          onTap: () => _checkTrain(item.status.trainNumber),
          child: Tooltip(
            message:
                '${item.status.trainNumber} · ${item.status.trainName}${item.status.currentStationName != null ? ' @ ${item.status.currentStationName}' : ''}',
            child: _trainPin(c, selected: isSel, size: isSel ? 36 : 30),
          ),
        ),
      );
    }).toList();

    // Build selected train route polyline & stops
    final routePolylines = <Polyline>[];
    final routeStopMarkers = <Marker>[];
    int? progressPct;
    int? remainingStops;

    if (t != null) {
      final resolved = <({LatLng pt, bool passed, bool isCurrent, String label})>[];
      for (final st in t.stops) {
        final fb = lookupRailStation(st.code);
        final lat = st.lat ?? fb?.lat;
        final lon = st.lon ?? fb?.lon;
        if (lat != null && lon != null) {
          resolved.add((pt: LatLng(lat, lon), passed: st.passed, isCurrent: st.isCurrent, label: st.name));
        }
      }
      if (resolved.length < 2) {
        final orig = lookupRailStation(t.originCode);
        final dest = lookupRailStation(t.destCode);
        if (orig != null && dest != null) {
          resolved.add((pt: LatLng(orig.lat, orig.lon), passed: true, isCurrent: false, label: orig.name));
          resolved.add((pt: LatLng(dest.lat, dest.lon), passed: false, isCurrent: false, label: dest.name));
        }
      }

      if (resolved.length >= 2) {
        final curIdx = resolved.indexWhere((p) => p.isCurrent);
        final splitAt = curIdx >= 0 ? curIdx : 0;
        if (splitAt > 0) {
          routePolylines.add(Polyline(
            points: resolved.sublist(0, splitAt + 1).map((e) => e.pt).toList(),
            strokeWidth: 4.0,
            color: TimeToGoColors.royalBlue,
          ));
        }
        routePolylines.add(Polyline(
          points: resolved.sublist(splitAt).map((e) => e.pt).toList(),
          strokeWidth: 3.0,
          color: const Color(0xFF0284C7),
        ));
        for (final p in resolved) {
          routeStopMarkers.add(Marker(
            point: p.pt,
            width: 12,
            height: 12,
            child: Container(
              decoration: BoxDecoration(
                color: p.isCurrent ? statusColor : (p.passed ? const Color(0xFF64748B) : Colors.white),
                shape: BoxShape.circle,
                border: Border.all(color: p.isCurrent ? Colors.white : TimeToGoColors.deepNavy, width: 1.6),
              ),
            ),
          ));
        }
      }

      if (t.stops.length >= 2) {
        final idx = t.stops.indexWhere((s) => s.isCurrent);
        if (idx >= 0) {
          progressPct = ((idx / (t.stops.length - 1)) * 100).round().clamp(4, 100);
          remainingStops = math.max(0, t.stops.length - 1 - idx);
        }
      }
    }

    return Stack(
      children: [
        // 100% Full-Screen Pan-India Live Rail Map
        FlutterMap(
          mapController: _mapController,
          options: const MapOptions(
            initialCenter: LatLng(22.4, 79.0),
            initialZoom: 5.0,
            backgroundColor: TimeToGoColors.mapWater,
          ),
          children: [
            ..._buildBaseTileLayers(),
            if (routePolylines.isNotEmpty) PolylineLayer(polylines: routePolylines),
            MarkerLayer(
              markers: [
                ..._stations.map((s) {
                  return Marker(
                    point: LatLng(s.lat, s.lon),
                    width: 10,
                    height: 10,
                    child: Tooltip(
                      message: s.name,
                      child: Container(
                        decoration: BoxDecoration(
                          color: s.isMetro ? TimeToGoColors.royalBlue : TimeToGoColors.deepNavy,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.2),
                        ),
                      ),
                    ),
                  );
                }),
                ...routeStopMarkers,
                ...extractedMarkers,
              ],
            ),
          ],
        ),

        // Floating Top Search Bar + Board/Metros/Rescan Buttons
        Positioned(
          top: 14,
          left: 14,
          right: 14,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 460;
              final searchBar = GlassSurface(
                radius: 999,
                blur: 18,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      const Icon(Icons.search, size: 18, color: TimeToGoColors.slateMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _queryCtrl,
                          onSubmitted: (_) => _search(),
                          style: const TextStyle(fontSize: 13),
                          decoration: const InputDecoration(
                            hintText: 'Spot train # (e.g. 22436) or name',
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (_busy)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.arrow_forward, size: 17, color: TimeToGoColors.royalBlue),
                          onPressed: _search,
                        ),
                    ],
                  ),
                ),
              );

              final actionBtns = <Widget>[
                GestureDetector(
                  onTap: _extracting ? null : _extractAllLiveTrains,
                  child: GlassSurface(
                    radius: 999,
                    blur: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.refresh,
                          size: 16,
                          color: _extracting ? TimeToGoColors.royalBlue : TimeToGoColors.ink,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _extracting ? 'Updating' : '${_liveTrains.length} Trains',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: _openStationBoardSheet,
                  child: GlassSurface(
                    radius: 999,
                    blur: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.departure_board, size: 16, color: TimeToGoColors.royalBlue),
                        SizedBox(width: 4),
                        Text('Board', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: _openMetrosSheet,
                  child: GlassSurface(
                    radius: 999,
                    blur: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.subway_outlined, size: 16, color: TimeToGoColors.deepNavy),
                        SizedBox(width: 4),
                        Text('Metros', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (narrow) ...[
                    searchBar,
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(right: 84),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: actionBtns),
                      ),
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(child: searchBar),
                        const SizedBox(width: 6),
                        ...actionBtns,
                      ],
                    ),

              if (_hits.isNotEmpty) ...[
                const SizedBox(height: 8),
                GlassSurface(
                  radius: 18,
                  blur: 16,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _hits.length,
                      itemBuilder: (_, i) {
                        final h = _hits[i];
                        return ListTile(
                          dense: true,
                          title: Text(h.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          subtitle: Text([h.from, h.to].whereType<String>().join(' → '), style: const TextStyle(fontSize: 11)),
                          trailing: Text(h.number, style: monoStyle(fontSize: 12, color: TimeToGoColors.royalBlue)),
                          onTap: () => _checkTrain(h.number),
                        );
                      },
                    ),
                  ),
                ),
              ],

              if (_notice != null) ...[
                const SizedBox(height: 8),
                GlassSurface(
                  radius: 16,
                  tint: const Color(0xFFFFFBEB).withOpacity(0.94),
                  borderColor: TimeToGoColors.amberDelay.withOpacity(0.45),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_notice!, style: const TextStyle(fontSize: 12, color: Color(0xFF78350F))),
                      if (_blockedUrl != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                _blockedUrl!,
                                style: monoStyle(fontSize: 11, color: TimeToGoColors.royalBlue),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                await Clipboard.setData(ClipboardData(text: _blockedUrl!));
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Unblock URL copied to clipboard — open in browser then tap Rescan.')),
                                );
                              },
                              icon: const Icon(Icons.copy, size: 15),
                              label: const Text('Copy URL'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ),

        // Floating Street | Satellite Switcher
        Positioned(
          top: 68,
          right: 14,
          child: GlassSurface(
            radius: 18,
            blur: 16,
            padding: const EdgeInsets.all(4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final opt in const [
                  (_TrainMapLayer.street, 'Street'),
                  (_TrainMapLayer.satellite, 'Satellite'),
                ])
                  GestureDetector(
                    onTap: () => setState(() => _mapLayer = opt.$1),
                    child: Container(
                      width: 68,
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _mapLayer == opt.$1 ? TimeToGoColors.royalBlue : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        opt.$2,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _mapLayer == opt.$1 ? Colors.white : TimeToGoColors.slateMuted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        // Bottom Attribution & Status Bar when no train card deck is open
        if (t == null)
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: GlassSurface(
              dark: true,
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(color: TimeToGoColors.royalBlue, shape: BoxShape.circle),
                    child: const Icon(Icons.train, color: Colors.white, size: 19),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _extracting
                              ? 'Updating live running trains…'
                              : (_liveTrains.isNotEmpty
                                  ? (_networkRunningCount > _liveTrains.length
                                      ? '${_liveTrains.length} plotted · $_networkRunningCount trains active across India'
                                      : '${_liveTrains.length} live Indian Railways trains active · Tap any icon')
                                  : (_stationsBusy
                                      ? 'Loading nearby rail stations…'
                                      : 'Search a train # or tap refresh to load live running trains')),
                          style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: () async {
                            await Clipboard.setData(const ClipboardData(text: 'https://loko.devh.in'));
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('https://loko.devh.in copied')),
                            );
                          },
                          child: const Text(
                            'Train data by Loko · https://loko.devh.in',
                            style: TextStyle(color: TimeToGoColors.skyBlue, fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Floating Swipeable 3-Card Deck when a train is selected
        if (t != null)
          Positioned(
            left: isWide ? null : 12,
            right: 12,
            bottom: 12,
            top: isWide ? 74 : null,
            child: SwipeCardDeck(
              headerTitle: '${t.trainNumber} · ${t.trainName}',
              headerSubtitle: trainStatusLabel(t.runningStatus, t.delayMin),
              onClose: () => setState(() => _selectedTrain = null),
              cards: [
                // Card 1: Status & Current Station
                SwipeDeckCard(
                  title: 'Status',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: SizedBox(
                          height: 150,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (_trainPhoto?.url != null)
                                Image.network(_trainPhoto!.url!,
                                    fit: BoxFit.cover, errorBuilder: (_, __, ___) => _heroPlaceholder())
                              else
                                _heroPlaceholder(),
                              Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [Color(0xF006112A), Color(0x4406112A), Colors.transparent],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 12,
                                right: 12,
                                bottom: 10,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        t.currentStationName ?? t.currentStationCode ?? 'Awaiting report',
                                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      formatDelayShort(t.delayMin),
                                      style: monoStyle(fontSize: 12, color: TimeToGoColors.skyBlue),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Start Date', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: TimeToGoColors.slateMuted)),
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final opt in const [(0, 'Today'), (1, 'Yesterday'), (2, '2d ago')])
                                ChoiceChip(
                                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                                  selected: _daysAgo == opt.$1,
                                  selectedColor: TimeToGoColors.royalBlue,
                                  labelStyle: TextStyle(color: _daysAgo == opt.$1 ? Colors.white : TimeToGoColors.deepNavy),
                                  onSelected: (_) {
                                    setState(() => _daysAgo = opt.$1);
                                    _checkTrain(t.trainNumber, daysAgoOverride: opt.$1);
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: TimeToGoColors.porcelain,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: statusColor.withOpacity(0.35)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Current Station', style: TextStyle(fontSize: 10.5, color: TimeToGoColors.slateMuted)),
                            Text(
                              '${t.currentStationName ?? t.currentStationCode ?? 'Awaiting report'}'
                              '${t.currentStationCode != null && t.currentStationName != null ? ' (${t.currentStationCode})' : ''}',
                              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: TimeToGoColors.deepNavy),
                            ),
                            if (t.positionText != null && t.positionText!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(t.positionText!, style: const TextStyle(fontSize: 12, color: Color(0xFF334155))),
                            ],
                            if (t.nextStationName != null) ...[
                              const Divider(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Next: ${t.nextStationName}',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(t.nextExpectedTime ?? '—', style: monoStyle(fontSize: 12, color: TimeToGoColors.royalBlue)),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 16,
                        runSpacing: 10,
                        children: [
                          _metric('Delay', formatDelayShort(t.delayMin), color: statusColor),
                          _metric('Platform', t.platform != null ? 'PF ${t.platform}' : '—'),
                          _metric('Journey Date', t.journeyDate),
                          _metric('Updated', t.updatedAt ?? 'Live'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: TimeToGoColors.deepNavy,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () {
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: const Color(0xFF121212),
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                              ),
                              builder: (_) => SeatingPlanSheet(
                                title: t.trainName,
                                code: t.trainNumber,
                                isTrain: true,
                              ),
                            );
                          },
                          icon: const Icon(Icons.train, size: 16, color: Color(0xFF84CC16)),
                          label: const Text(
                            'Open Coach Seating Plan',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Card 2: Route & Progress
                SwipeDeckCard(
                  title: 'Route',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: TimeToGoColors.porcelain, borderRadius: BorderRadius.circular(18)),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(t.originCode ?? 'SRC',
                                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: TimeToGoColors.deepNavy)),
                                      Text(t.originName ?? 'Origin',
                                          style: const TextStyle(fontSize: 11, color: TimeToGoColors.slateMuted),
                                          overflow: TextOverflow.ellipsis),
                                    ],
                                  ),
                                ),
                                Column(
                                  children: [
                                    const Icon(Icons.train, size: 18, color: TimeToGoColors.royalBlue),
                                    if (remainingStops != null)
                                      Text('$remainingStops stops left',
                                          style: monoStyle(fontSize: 10, color: TimeToGoColors.slateMuted)),
                                  ],
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(t.destCode ?? 'DST',
                                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: TimeToGoColors.deepNavy)),
                                      Text(t.destName ?? 'Destination',
                                          style: const TextStyle(fontSize: 11, color: TimeToGoColors.slateMuted),
                                          overflow: TextOverflow.ellipsis),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (progressPct != null) ...[
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: progressPct / 100.0,
                                  minHeight: 7,
                                  backgroundColor: TimeToGoColors.containerBlue,
                                  valueColor: const AlwaysStoppedAnimation<Color>(TimeToGoColors.royalBlue),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 16,
                        runSpacing: 12,
                        children: [
                          _metric('Total Stops', t.stops.isNotEmpty ? '${t.stops.length}' : '—'),
                          _metric('Next Stop', t.nextStationCode ?? '—', color: TimeToGoColors.royalBlue),
                        ],
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: TimeToGoColors.royalBlue,
                          shape: const StadiumBorder(),
                        ),
                        onPressed: _busy ? null : () => _checkTrain(t.trainNumber),
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Refresh Train Status'),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Train data by Loko (https://loko.devh.in)',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: TimeToGoColors.slateMuted),
                      ),
                    ],
                  ),
                ),

                // Card 3: Stops Timeline
                SwipeDeckCard(
                  title: 'Stops (${t.stops.length})',
                  child: t.stops.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            'No stop schedule reported for this service.',
                            style: TextStyle(fontSize: 12.5, color: TimeToGoColors.slateMuted),
                          ),
                        )
                      : Column(
                          children: t.stops
                              .map(
                                (st) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    children: [
                                      Icon(
                                        st.isCurrent
                                            ? Icons.train
                                            : (st.passed ? Icons.check_circle : Icons.radio_button_unchecked),
                                        size: st.isCurrent ? 18 : 14,
                                        color: st.isCurrent
                                            ? statusColor
                                            : (st.passed ? Colors.grey : TimeToGoColors.royalBlue),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${st.name}${st.code.isNotEmpty ? ' (${st.code})' : ''}',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: st.isCurrent ? FontWeight.w800 : FontWeight.w600,
                                                color: st.passed && !st.isCurrent
                                                    ? TimeToGoColors.slateMuted
                                                    : TimeToGoColors.deepNavy,
                                              ),
                                            ),
                                            Text(
                                              [
                                                if (st.platform != null) 'PF ${st.platform}',
                                                if (st.distanceKm != null) '${st.distanceKm!.round()} km',
                                                if (st.delayMin != null) formatDelayShort(st.delayMin),
                                              ].join(' · '),
                                              style: const TextStyle(fontSize: 10.5, color: TimeToGoColors.slateMuted),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        st.expectedArr ?? st.scheduledArr ?? st.expectedDep ?? st.scheduledDep ?? '—',
                                        style: monoStyle(fontSize: 11.5, color: TimeToGoColors.deepNavy),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _heroPlaceholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B1F4D), Color(0xFF1E3A8A), Color(0xFF0284C7)],
        ),
      ),
      child: const Center(child: Icon(Icons.train, color: Colors.white54, size: 52)),
    );
  }

  Widget _metric(String label, String value, {Color? color}) {
    return SizedBox(
      width: 112,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10.5, color: TimeToGoColors.slateMuted)),
          const SizedBox(height: 2),
          Text(value,
              style: monoStyle(fontSize: 13, color: color ?? TimeToGoColors.deepNavy),
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
