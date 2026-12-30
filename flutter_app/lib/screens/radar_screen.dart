import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../data/airline_branding.dart';
import '../data/reference_data.dart';
import '../models/models.dart';
import '../services/aircraft_lookup_service.dart';
import '../services/global_airport_service.dart';
import '../services/opensky_service.dart';
import '../services/spotting_store.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../utils/aircraft_shapes.dart';
import '../utils/geo_utils.dart';
import '../widgets/altitude_chart.dart';
import '../widgets/swipe_card_deck.dart';
import 'sky_ar_screen.dart';

enum _MapLayerMode { street, satellite }

class RadarScreen extends StatefulWidget {
  final OpenSkyService openSky;
  final AircraftLookupService lookupService;
  final GlobalAirportService globalAirports;
  final WeatherService weatherService;
  final List<AircraftState> states;
  final bool loading;
  final String? error;
  final int? lastUpdated;
  final AircraftState? selectedAircraft;
  final LatLng center;
  final double zoom;
  final String activeRegionId;
  final LatLng? userLocation;
  final String? userLocationLabel;
  final double? userAltitudeM;
  final String? userAltitudeSource;
  final bool locationGranted;
  final Map<String, AircraftMeta> metaByIcao;
  final int liveryChecked;
  final int liveryTotal;
  final bool liveryScanning;
  final List<LiveryAlertItem> liveryAlerts;
  final ({String icao24, String callsign, String livery, String? registration})? activeLiveryToast;
  final VoidCallback onDismissLiveryToast;
  final VoidCallback onRescanLiveries;
  final ValueChanged<AircraftState?> onSelectAircraft;
  final ValueChanged<String> onRegionChange;
  final ValueChanged<GeoBounds?>? onBoundsChanged;
  final VoidCallback onLocateMe;
  final VoidCallback onRefresh;
  final VoidCallback onOpenDex;
  final ValueChanged<AircraftState> onMergeAircraft;

  const RadarScreen({
    super.key,
    required this.openSky,
    required this.lookupService,
    required this.globalAirports,
    required this.weatherService,
    required this.states,
    required this.loading,
    this.error,
    this.lastUpdated,
    this.selectedAircraft,
    required this.center,
    required this.zoom,
    required this.activeRegionId,
    this.userLocation,
    this.userLocationLabel,
    this.userAltitudeM,
    this.userAltitudeSource,
    this.locationGranted = false,
    required this.metaByIcao,
    required this.liveryChecked,
    required this.liveryTotal,
    required this.liveryScanning,
    required this.liveryAlerts,
    this.activeLiveryToast,
    required this.onDismissLiveryToast,
    required this.onRescanLiveries,
    required this.onSelectAircraft,
    required this.onRegionChange,
    this.onBoundsChanged,
    required this.onLocateMe,
    required this.onRefresh,
    required this.onOpenDex,
    required this.onMergeAircraft,
  });

  @override
  State<RadarScreen> createState() => _RadarScreenState();
}

class _RadarScreenState extends State<RadarScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchCtrl = TextEditingController();
  String _filter = 'all';
  String? _airlineFilter;
  String? _modelFilter;
  bool _specialOnly = false;
  bool _favoritesOnly = false;
  double _mapZoom = 7.0;
  final SpottingStore _spottingStore = SpottingStore();
  String? _routeVerificationNote;
  _MapLayerMode _mapLayer = _MapLayerMode.street;
  String? _searchNotice;
  bool _searchBusy = false;
  int _flyoverIndex = 0;

  // Dynamic global airports visible in current viewport
  List<GlobalAirportEntry> _visibleAirports = const [];
  Timer? _viewportTimer;

  // Track, history & route for selected aircraft
  List<TrackWaypoint> _track = const [];
  List<OpenSkyFlight> _aircraftFlights = const [];
  FlightRouteInfo? _routeInfo;
  bool _trackLoading = false;
  bool _routeLoading = false;
  String? _loadedTrackIcao;
  String? _loadedRouteCallsign;
  bool _primaryPhotoFailed = false;
  bool _altPhotoFailed = false;

  // Smooth dead-reckoning motion state (separates real ADS-B anchors from displayed positions)
  final Map<
      String,
      ({
        double anchorLat,
        double anchorLon,
        int anchorMs,
        double visLat,
        double visLon,
        double? heading,
        double? velocity
      })> _motionState = {};
  Timer? _motionTimer;
  int _lastStatesHash = 0;

  // Ground position, gate, stand & terminal lookup for selected aircraft
  GroundSpotResult? _groundSpot;
  bool _groundSpotLoading = false;
  String? _loadedSpotKey;

  // Selected Global Airport profile & board (only opens deck when non-null)
  GlobalAirportEntry? _selectedGlobalAirport;
  AirportWikiSummary? _airportWiki;
  bool _showArrivals = true;
  List<OpenSkyFlight> _airportFlights = const [];
  bool _airportLoading = false;
  WeatherCurrent? _airportWeather;

  @override
  void initState() {
    super.initState();
    _mapZoom = widget.zoom;
    _spottingStore.load().then((_) {
      if (mounted) setState(() {});
    });
    _syncMotionAnchors(widget.states);
    _startMotionTimer();
    widget.globalAirports.ensureLoaded().then((_) {
      if (!mounted) return;
      _refreshViewportAirports();
      _refreshGroundSpotIfNeeded(widget.selectedAircraft);
    });
    if (widget.selectedAircraft != null) {
      _loadAircraftDetails(widget.selectedAircraft);
      _refreshGroundSpotIfNeeded(widget.selectedAircraft);
    }
  }

  @override
  void didUpdateWidget(covariant RadarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.center != widget.center || oldWidget.zoom != widget.zoom) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _mapController.move(widget.center, widget.zoom);
        _refreshViewportAirports();
      });
    }
    if (!identical(oldWidget.states, widget.states) ||
        oldWidget.lastUpdated != widget.lastUpdated ||
        oldWidget.states.length != widget.states.length) {
      _syncMotionAnchors(widget.states);
    }
    if (widget.selectedAircraft?.icao24 != _loadedTrackIcao) {
      _primaryPhotoFailed = false;
      _altPhotoFailed = false;
      _loadAircraftDetails(widget.selectedAircraft);
    }
    _refreshGroundSpotIfNeeded(widget.selectedAircraft);
  }

  @override
  void dispose() {
    _viewportTimer?.cancel();
    _motionTimer?.cancel();
    _spottingStore.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _syncMotionAnchors(List<AircraftState> list) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final hash = Object.hash(list.length, widget.lastUpdated ?? 0, list.isEmpty ? '' : list.first.icao24);
    if (hash == _lastStatesHash && _motionState.isNotEmpty) return;
    _lastStatesHash = hash;

    final alive = <String>{};
    for (final ac in list) {
      if (ac.latitude == null || ac.longitude == null) continue;
      alive.add(ac.icao24);
      final prev = _motionState[ac.icao24];
      if (prev == null) {
        _motionState[ac.icao24] = (
          anchorLat: ac.latitude!,
          anchorLon: ac.longitude!,
          anchorMs: nowMs,
          visLat: ac.latitude!,
          visLon: ac.longitude!,
          heading: ac.trueTrack,
          velocity: ac.velocity,
        );
      } else {
        _motionState[ac.icao24] = (
          anchorLat: ac.latitude!,
          anchorLon: ac.longitude!,
          anchorMs: nowMs,
          visLat: prev.visLat,
          visLon: prev.visLon,
          heading: ac.trueTrack,
          velocity: ac.velocity,
        );
      }
    }
    _motionState.removeWhere((k, _) => !alive.contains(k));
  }

  void _startMotionTimer() {
    _motionTimer?.cancel();
    // 1 Hz tick avoids rebuilding hundreds of Marker widgets 4x/sec on wide tablet viewports
    _motionTimer = Timer.periodic(const Duration(milliseconds: 1000), (_) {
      if (!mounted || _motionState.isEmpty) return;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      bool anyMoved = false;

      double? south, north, west, east;
      try {
        final b = _mapController.camera.visibleBounds;
        final latPad = (b.north - b.south).abs() * 0.05;
        final lonPad = (b.east - b.west).abs() * 0.05;
        south = b.south - latPad;
        north = b.north + latPad;
        west = b.west - lonPad;
        east = b.east + lonPad;
      } catch (_) {}

      final updates = <
          String,
          ({
            double anchorLat,
            double anchorLon,
            int anchorMs,
            double visLat,
            double visLon,
            double? heading,
            double? velocity
          })>{};
      for (final entry in _motionState.entries) {
        final m = entry.value;
        final spd = m.velocity ?? 0.0;
        if (spd < 1.5 && (m.visLat - m.anchorLat).abs() < 1e-5 && (m.visLon - m.anchorLon).abs() < 1e-5) {
          continue;
        }
        if (south != null && (m.visLat < south || m.visLat > north! || m.visLon < west! || m.visLon > east!)) {
          continue;
        }
        final elapsedSec = (nowMs - m.anchorMs) / 1000.0;
        final target = deadReckonPoint(m.anchorLat, m.anchorLon, m.heading, m.velocity, elapsedSec);
        final nextLat = m.visLat + (target.lat - m.visLat) * 0.28;
        final nextLon = m.visLon + (target.lon - m.visLon) * 0.28;
        if ((nextLat - m.visLat).abs() > 1e-6 || (nextLon - m.visLon).abs() > 1e-6) {
          anyMoved = true;
          updates[entry.key] = (
            anchorLat: m.anchorLat,
            anchorLon: m.anchorLon,
            anchorMs: m.anchorMs,
            visLat: nextLat,
            visLon: nextLon,
            heading: m.heading,
            velocity: m.velocity,
          );
        }
      }
      if (anyMoved) {
        setState(() {
          _motionState.addAll(updates);
        });
      }
    });
  }

  void _refreshGroundSpotIfNeeded(AircraftState? ac) {
    if (ac == null || ac.latitude == null || ac.longitude == null) {
      if (_loadedSpotKey != null || _groundSpot != null) {
        setState(() {
          _loadedSpotKey = null;
          _groundSpot = null;
          _groundSpotLoading = false;
        });
      }
      return;
    }
    final phase = computeFlightPhase(
      onGround: ac.onGround,
      velocityMs: ac.velocity,
      baroAltitudeM: ac.baroAltitude,
      verticalRateMs: ac.verticalRate,
    );
    if (!phase.needsGroundSpot) {
      if (_loadedSpotKey != null || _groundSpot != null) {
        setState(() {
          _loadedSpotKey = null;
          _groundSpot = null;
          _groundSpotLoading = false;
        });
      }
      return;
    }
    final key = '${ac.icao24}:${ac.latitude!.toStringAsFixed(3)},${ac.longitude!.toStringAsFixed(3)}';
    if (key == _loadedSpotKey) return;
    _loadedSpotKey = key;
    setState(() => _groundSpotLoading = true);
    widget.globalAirports.fetchGroundSpot(ac.latitude!, ac.longitude!).then((spot) {
      if (!mounted || _loadedSpotKey != key) return;
      setState(() {
        _groundSpot = spot;
        _groundSpotLoading = false;
      });
    }).catchError((_) {
      if (!mounted || _loadedSpotKey != key) return;
      setState(() {
        _groundSpot = null;
        _groundSpotLoading = false;
      });
    });
  }

  void _refreshViewportAirports() {
    if (!mounted || !widget.globalAirports.isLoaded) return;
    try {
      final bounds = _mapController.camera.visibleBounds;
      final z = _mapController.camera.zoom;
      final list = widget.globalAirports.queryBounds(
        lamin: bounds.south,
        lomin: bounds.west,
        lamax: bounds.north,
        lomax: bounds.east,
        zoom: z,
        limit: z >= 8 ? 180 : 120,
      );
      setState(() => _visibleAirports = list);
    } catch (_) {}
  }

  Future<void> _loadAircraftDetails(AircraftState? ac) async {
    _loadedTrackIcao = ac?.icao24;
    if (ac == null) {
      setState(() {
        _track = const [];
        _aircraftFlights = const [];
        _routeInfo = null;
        _loadedRouteCallsign = null;
      });
      return;
    }

    final cs = ac.callsign?.trim().toUpperCase();
    final existingMeta = widget.metaByIcao[ac.icao24];
    final brand = resolveAirlineBrand(
      callsign: ac.callsign,
      operatorIcao: existingMeta?.operatorIcao,
      airlineName: existingMeta?.owner,
    );
    _spottingStore.recordSpot(
      SpottedEntry(
        icao24: ac.icao24,
        callsign: ac.displayName,
        registration: existingMeta?.registration ?? ac.registration,
        typeCode: existingMeta?.typeCode ?? ac.typeCode,
        airline: existingMeta?.owner ?? brand.name,
        specialLivery: existingMeta?.specialLivery,
        spottedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );

    if (cs != null && cs.isNotEmpty && cs != _loadedRouteCallsign) {
      _loadedRouteCallsign = cs;
      setState(() {
        _routeLoading = true;
        _routeInfo = null;
        _routeVerificationNote = null;
      });
      // Strict matching: ICAO24 -> Registration -> Active flight -> Callsign -> Origin/Destination.
      // Never infer destination from previous/historical flights.
      widget.lookupService
          .resolveVerifiedActiveFlight(icao24: ac.icao24, activeCallsign: cs)
          .then((res) {
        if (!mounted || widget.selectedAircraft?.icao24 != ac.icao24) return;
        setState(() {
          _routeInfo = res.route;
          _routeVerificationNote = res.verificationStatus;
          _routeLoading = false;
        });
        if (res.meta != null) {
          _spottingStore.recordSpot(
            SpottedEntry(
              icao24: ac.icao24,
              callsign: ac.displayName,
              registration: res.meta!.registration ?? ac.registration,
              typeCode: res.meta!.typeCode ?? ac.typeCode,
              airline: res.route?.airline?.name ?? res.meta!.owner ?? brand.name,
              specialLivery: res.meta!.specialLivery,
              spottedAtMs: DateTime.now().millisecondsSinceEpoch,
            ),
          );
        }
      }).catchError((_) {
        if (!mounted) return;
        setState(() {
          _routeVerificationNote = 'Unable to verify active route — showing live position only.';
          _routeLoading = false;
        });
      });
    } else if (cs == null || cs.isEmpty) {
      _loadedRouteCallsign = null;
      setState(() {
        _routeInfo = null;
        _routeVerificationNote = 'No active callsign broadcasting — showing live position only.';
        _routeLoading = false;
      });
    }

    setState(() => _trackLoading = true);
    try {
      final results = await Future.wait([
        widget.openSky.fetchTrack(ac.icao24),
        widget.openSky.fetchAircraftFlights(ac.icao24),
      ]);
      if (!mounted || widget.selectedAircraft?.icao24 != ac.icao24) return;
      setState(() {
        _track = results[0] as List<TrackWaypoint>;
        _aircraftFlights = results[1] as List<OpenSkyFlight>;
        _trackLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _track = const [];
        _aircraftFlights = const [];
        _trackLoading = false;
      });
    }
  }

  Future<void> _selectAirportByCode(String code, {bool fly = true}) async {
    await widget.globalAirports.ensureLoaded();
    final found = widget.globalAirports.lookup(code);
    if (found != null) {
      _selectGlobalAirport(found, fly: fly);
      return;
    }
    final fallback = airportByIcao(code) ?? airportByIata(code);
    if (fallback != null) {
      final entry = GlobalAirportEntry(
        icao: fallback.icao,
        iata: fallback.iata,
        name: fallback.name,
        city: fallback.city,
        countryCode: fallback.country,
        lat: fallback.lat,
        lon: fallback.lon,
        elevationFt: fallback.elevationFt,
        type: 'large_airport',
        scheduledService: true,
      );
      _selectGlobalAirport(entry, fly: fly);
    }
  }

  void _selectGlobalAirport(GlobalAirportEntry apt, {bool fly = true}) {
    widget.onSelectAircraft(null);
    setState(() {
      _selectedGlobalAirport = apt;
      _airportWiki = null;
      _airportWeather = null;
      _airportFlights = const [];
    });
    if (fly) {
      _mapController.move(LatLng(apt.lat, apt.lon), apt.type == 'large_airport' ? 9 : 10);
      _refreshViewportAirports();
    }
    widget.globalAirports.fetchWikiSummary(apt).then((wiki) {
      if (!mounted || _selectedGlobalAirport?.icao != apt.icao) return;
      setState(() => _airportWiki = wiki);
    });
    widget.weatherService.fetchCurrent(apt.lat, apt.lon).then((w) {
      if (!mounted || _selectedGlobalAirport?.icao != apt.icao) return;
      setState(() => _airportWeather = w);
    });
    _loadAirportBoard(apt.icao);
  }

  Future<void> _loadAirportBoard(String icao) async {
    final code = icao.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{4}$').hasMatch(code)) return;
    final apt = _selectedGlobalAirport;
    setState(() => _airportLoading = true);
    try {
      final list = await widget.openSky.fetchAirportFlights(
        airportIcao: code,
        arrivals: _showArrivals,
        lat: apt?.icao == code ? apt?.lat : null,
        lon: apt?.icao == code ? apt?.lon : null,
        nearbyStates: widget.states,
      );
      if (!mounted || _selectedGlobalAirport?.icao != code) return;
      setState(() {
        _airportFlights = list;
        _airportLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _airportFlights = const [];
        _airportLoading = false;
      });
    }
  }

  Future<void> _onSearch(String raw) async {
    final q = raw.trim();
    if (q.isEmpty) return;
    final upper = q.toUpperCase();
    setState(() => _searchNotice = null);

    for (final s in widget.states) {
      final meta = widget.metaByIcao[s.icao24];
      final regMatch = (s.registration?.toUpperCase() == upper) ||
          (meta?.registration?.toUpperCase() == upper) ||
          (upper.length >= 4 && (meta?.registration?.toUpperCase().contains(upper) ?? false));
      if (s.icao24.toUpperCase() == upper ||
          regMatch ||
          (s.callsign?.toUpperCase().contains(upper) ?? false)) {
        setState(() => _selectedGlobalAirport = null);
        widget.onSelectAircraft(s);
        if (s.latitude != null && s.longitude != null) {
          _mapController.move(LatLng(s.latitude!, s.longitude!), 9.6);
        }
        return;
      }
    }

    await widget.globalAirports.ensureLoaded();
    final aptMatches = widget.globalAirports.search(q, limit: 1);
    if (aptMatches.isNotEmpty && !RegExp(r'^[0-9A-F]{6}$').hasMatch(upper)) {
      _selectGlobalAirport(aptMatches.first, fly: true);
      return;
    }

    if (RegExp(r'^[0-9A-F]{6}$').hasMatch(upper)) {
      setState(() => _searchBusy = true);
      try {
        final res = await widget.openSky.fetchStates(icao24: upper.toLowerCase());
        if (res.states.isNotEmpty) {
          final ac = res.states.first;
          setState(() => _selectedGlobalAirport = null);
          widget.onMergeAircraft(ac);
          widget.onSelectAircraft(ac);
          if (ac.latitude != null && ac.longitude != null) {
            _mapController.move(LatLng(ac.latitude!, ac.longitude!), 9);
          }
        } else {
          setState(() => _searchNotice = 'Aircraft $upper is not broadcasting live.');
        }
      } catch (e) {
        setState(() => _searchNotice = e.toString().replaceFirst('Exception: ', ''));
      } finally {
        if (mounted) setState(() => _searchBusy = false);
      }
      return;
    }

    if (RegExp(r'^[A-Z0-9]{3,4}$').hasMatch(upper)) {
      _selectAirportByCode(upper, fly: true);
      return;
    }

    setState(() => _searchNotice = 'No matching flight or airport found for "$q".');
  }

  void _openLiveryScannerSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: Color(0xFFD97706), size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        'Special Livery Scanner',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      widget.onRescanLiveries();
                      Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.radar, size: 16),
                    label: const Text('Rescan Nearby'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                widget.liveryScanning
                    ? 'Scanning nearby flights for special liveries…'
                    : (widget.liveryAlerts.isNotEmpty
                        ? '${widget.liveryAlerts.length} special liveries spotted in view.'
                        : 'Monitoring nearby flights for special liveries.'),
                style: const TextStyle(fontSize: 12.5, color: TimeToGoColors.slateMuted),
              ),
              const SizedBox(height: 12),
              if (widget.liveryAlerts.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: TimeToGoColors.porcelain,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text(
                    'No special liveries spotted in the current region yet. Gold rings highlight special liveries automatically as flights enter view.',
                    style: TextStyle(fontSize: 12.5, color: TimeToGoColors.slateMuted),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: widget.liveryAlerts.length,
                    itemBuilder: (_, idx) {
                      final alert = widget.liveryAlerts[idx];
                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFFEF3C7),
                          child: Icon(Icons.auto_awesome, size: 17, color: Color(0xFFD97706)),
                        ),
                        title: Text(
                          '${alert.callsign}${alert.registration != null ? ' · ${alert.registration}' : ''}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                        subtitle: Text(
                          '${alert.livery}${alert.model != null ? ' · ${alert.model}' : ''}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          final matches = widget.states.where((s) => s.icao24 == alert.icao24);
                          if (matches.isNotEmpty) {
                            setState(() => _selectedGlobalAirport = null);
                            widget.onSelectAircraft(matches.first);
                            if (matches.first.latitude != null && matches.first.longitude != null) {
                              _mapController.move(LatLng(matches.first.latitude!, matches.first.longitude!), 9);
                            }
                          }
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openViewMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Your Location', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      widget.onLocateMe();
                    },
                    icon: const Icon(Icons.my_location, size: 16),
                    label: Text(widget.userLocationLabel ?? 'Detect Location'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text('Map Layer', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SegmentedButton<_MapLayerMode>(
                segments: const [
                  ButtonSegment(value: _MapLayerMode.street, label: Text('Street')),
                  ButtonSegment(value: _MapLayerMode.satellite, label: Text('Satellite')),
                ],
                selected: {_mapLayer},
                onSelectionChanged: (s) {
                  setState(() => _mapLayer = s.first);
                  Navigator.pop(ctx);
                },
              ),
              const SizedBox(height: 16),
              const Text('Traffic Filter', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const [
                    ('all', 'All Traffic'),
                    ('airborne', 'Airborne'),
                    ('landing', 'Landing / Apt'),
                    ('high', 'FL300+'),
                    ('ground', 'Parked / Taxi'),
                  ])
                    ChoiceChip(
                      label: Text(
                        entry.$2,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: _filter == entry.$1 ? FontWeight.w700 : FontWeight.w600,
                          color: _filter == entry.$1 ? Colors.white : const Color(0xFF1F2937),
                        ),
                      ),
                      selected: _filter == entry.$1,
                      selectedColor: const Color(0xFF374151),
                      backgroundColor: const Color(0xFFE5E7EB),
                      checkmarkColor: Colors.white,
                      side: BorderSide(
                        color: _filter == entry.$1 ? const Color(0xFF1F2937) : const Color(0xFF9CA3AF),
                      ),
                      onSelected: (_) {
                        setState(() => _filter = entry.$1);
                        Navigator.pop(ctx);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Jump to Region', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: kRadarRegions
                      .map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: OutlinedButton(
                            onPressed: () {
                              widget.onRegionChange(r.id);
                              Navigator.pop(ctx);
                            },
                            child: Text(r.label),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSpottingModeSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => DefaultTabController(
        length: 3,
        child: StatefulBuilder(
          builder: (ctx, setSheetState) {
            final airlineCodes = <String>{};
            for (final ac in widget.states) {
              final m = widget.metaByIcao[ac.icao24];
              final b = resolveAirlineBrand(
                callsign: ac.callsign,
                operatorIcao: m?.operatorIcao,
                airlineName: m?.owner,
              );
              if (b.icao.length == 3) airlineCodes.add(b.icao);
            }
            airlineCodes.addAll(_spottingStore.favoriteAirlines);
            final sortedAirlines = airlineCodes.toList()..sort();
            const modelChoices = ['A350', 'A380', 'B787', 'B777', 'B747', 'A320', 'B737', 'AT76', 'DH8D', 'H145'];
            final filteredCount = _filteredStates.length;

            void updateFilter(VoidCallback fn) {
              setState(fn);
              setSheetState(() {});
            }

            return SafeArea(
              child: SizedBox(
                height: 460,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                      child: Row(
                        children: [
                          const Icon(Icons.radar, color: TimeToGoColors.royalBlue, size: 20),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text('Spotting Mode', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                          ),
                          Text('$filteredCount in area', style: monoStyle(fontSize: 11, color: TimeToGoColors.slateMuted)),
                        ],
                      ),
                    ),
                    const TabBar(
                      labelColor: TimeToGoColors.royalBlue,
                      unselectedLabelColor: TimeToGoColors.slateMuted,
                      tabs: [
                        Tab(text: 'Filters'),
                        Tab(text: 'Favorites'),
                        Tab(text: 'Recent'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          // Filters tab
                          ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  FilterChip(
                                    label: const Text('Special Liveries Only', style: TextStyle(fontSize: 12)),
                                    selected: _specialOnly,
                                    selectedColor: const Color(0xFFFEF3C7),
                                    onSelected: (v) => updateFilter(() => _specialOnly = v),
                                  ),
                                  FilterChip(
                                    label: const Text('Favorites Only', style: TextStyle(fontSize: 12)),
                                    selected: _favoritesOnly,
                                    selectedColor: const Color(0xFFDBEAFE),
                                    onSelected: (v) => updateFilter(() => _favoritesOnly = v),
                                  ),
                                  if (_airlineFilter != null || _modelFilter != null || _specialOnly || _favoritesOnly)
                                    ActionChip(
                                      label: const Text('Reset All', style: TextStyle(fontSize: 12)),
                                      onPressed: () => updateFilter(() {
                                        _airlineFilter = null;
                                        _modelFilter = null;
                                        _specialOnly = false;
                                        _favoritesOnly = false;
                                      }),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              const Text('Filter by Aircraft Model', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: modelChoices.map((code) {
                                  final active = _modelFilter == code;
                                  return ChoiceChip(
                                    label: Text(code, style: const TextStyle(fontSize: 11.5)),
                                    selected: active,
                                    onSelected: (_) => updateFilter(() => _modelFilter = active ? null : code),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 14),
                              const Text('Filter by Airline', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: sortedAirlines.take(20).map((icao) {
                                  final brand = kAirlineBrandsByIcao[icao];
                                  final active = _airlineFilter == icao;
                                  return ChoiceChip(
                                    label: Text(brand != null ? '${brand.shortCode} ${brand.name}' : icao, style: const TextStyle(fontSize: 11.5)),
                                    selected: active,
                                    onSelected: (_) => updateFilter(() => _airlineFilter = active ? null : icao),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                          // Favorites tab
                          ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              const Text('Favorite Aircraft (Reg / ICAO)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              if (_spottingStore.favoriteAircraft.isEmpty)
                                const Text('Tap ★ inside any flight sheet to save registrations.', style: TextStyle(fontSize: 12, color: TimeToGoColors.slateMuted))
                              else
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: _spottingStore.favoriteAircraft.map((key) {
                                    return InputChip(
                                      label: Text(key, style: monoStyle(fontSize: 11)),
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        _onSearch(key);
                                      },
                                      onDeleted: () async {
                                        await _spottingStore.toggleFavoriteAircraft(key);
                                        setState(() {});
                                        setSheetState(() {});
                                      },
                                    );
                                  }).toList(),
                                ),
                              const SizedBox(height: 16),
                              const Text('Favorite Airlines', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              if (_spottingStore.favoriteAirlines.isEmpty)
                                const Text('Star any airline from a selected aircraft panel to quickly filter it.', style: TextStyle(fontSize: 12, color: TimeToGoColors.slateMuted))
                              else
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: _spottingStore.favoriteAirlines.map((code) {
                                    final b = kAirlineBrandsByIcao[code];
                                    return InputChip(
                                      label: Text(b?.name ?? code, style: const TextStyle(fontSize: 12)),
                                      onPressed: () {
                                        updateFilter(() => _airlineFilter = code);
                                        Navigator.pop(ctx);
                                      },
                                      onDeleted: () async {
                                        await _spottingStore.toggleFavoriteAirline(code);
                                        setState(() {});
                                        setSheetState(() {});
                                      },
                                    );
                                  }).toList(),
                                ),
                            ],
                          ),
                          // Recently Spotted tab
                          _spottingStore.recentSpots.isEmpty
                              ? const Center(
                                  child: Text('Tap aircraft on Radar to log recently spotted flights.', style: TextStyle(fontSize: 12.5, color: TimeToGoColors.slateMuted)),
                                )
                              : Column(
                                  children: [
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        onPressed: () async {
                                          await _spottingStore.clearRecent();
                                          setSheetState(() {});
                                        },
                                        child: const Text('Clear history', style: TextStyle(fontSize: 11.5)),
                                      ),
                                    ),
                                    Expanded(
                                      child: ListView.builder(
                                        padding: const EdgeInsets.symmetric(horizontal: 14),
                                        itemCount: _spottingStore.recentSpots.length,
                                        itemBuilder: (_, idx) {
                                          final s = _spottingStore.recentSpots[idx];
                                          final dt = DateTime.fromMillisecondsSinceEpoch(s.spottedAtMs);
                                          return ListTile(
                                            dense: true,
                                            title: Text(
                                              '${s.callsign}${s.typeCode?.isNotEmpty == true ? " · ${s.typeCode}" : ""}',
                                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                            ),
                                            subtitle: Text(
                                              '${s.registration ?? s.icao24.toUpperCase()} · ${s.airline ?? ""}${s.specialLivery != null ? " · ★ ${s.specialLivery}" : ""}',
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 11.5),
                                            ),
                                            trailing: Text(DateFormat('HH:mm').format(dt), style: monoStyle(fontSize: 10.5, color: TimeToGoColors.slateMuted)),
                                            onTap: () {
                                              Navigator.pop(ctx);
                                              _onSearch(s.icao24);
                                            },
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  bool _matchesModelFilter(String? rawType, String filter) {
    final t = (rawType ?? '').toUpperCase();
    if (t.isEmpty) return false;
    switch (filter) {
      case 'A350':
        return t.startsWith('A35');
      case 'A380':
        return t.startsWith('A38');
      case 'B787':
        return t.startsWith('B78');
      case 'B777':
        return t.startsWith('B77');
      case 'B747':
        return t.startsWith('B74');
      case 'A320':
        return t.startsWith('A32') || t.startsWith('A20') || t.startsWith('A21') || t.startsWith('A19');
      case 'B737':
        return t.startsWith('B73') || t.startsWith('B38') || t.startsWith('B39');
      default:
        return t.startsWith(filter);
    }
  }

  List<AircraftState> get _filteredStates {
    return widget.states.where((ac) {
      if (_filter == 'airborne' && ac.onGround) return false;
      if (_filter == 'ground' && !ac.onGround) return false;
      if (_filter == 'landing') {
        final phase = computeFlightPhase(
          onGround: ac.onGround,
          velocityMs: ac.velocity,
          baroAltitudeM: ac.baroAltitude,
          verticalRateMs: ac.verticalRate,
        );
        if (!phase.needsGroundSpot) return false;
      }
      if (_filter == 'high' && ((ac.baroAltitude ?? 0) < 9000 || ac.onGround)) return false;

      final meta = widget.metaByIcao[ac.icao24];
      final hasLivery = meta?.specialLivery != null && meta!.specialLivery != 'Cargo Freighter';
      if (_specialOnly && !hasLivery) return false;

      if (_modelFilter != null && !_matchesModelFilter(meta?.typeCode ?? ac.typeCode, _modelFilter!)) {
        return false;
      }

      if (_airlineFilter != null || _favoritesOnly) {
        final brand = resolveAirlineBrand(
          callsign: ac.callsign,
          operatorIcao: meta?.operatorIcao,
          airlineName: meta?.owner,
        );
        if (_airlineFilter != null && brand.icao != _airlineFilter) return false;
        if (_favoritesOnly) {
          final favAc = _spottingStore.isFavoriteAircraft(meta?.registration ?? ac.registration) ||
              _spottingStore.isFavoriteAircraft(ac.icao24);
          final favAl = _spottingStore.isFavoriteAirline(brand.icao);
          if (!favAc && !favAl) return false;
        }
      }
      return true;
    }).toList();
  }

  List<({AircraftState ac, FlyoverMetrics metrics})> get _flyoverCandidates {
    final ref = widget.userLocation ?? widget.center;
    final list = <({AircraftState ac, FlyoverMetrics metrics})>[];
    for (final ac in widget.states) {
      if (ac.onGround || ac.latitude == null || ac.longitude == null) continue;
      final metrics = computeFlyoverMetrics(
        userLat: ref.latitude,
        userLon: ref.longitude,
        userAltM: widget.userAltitudeM,
        acLat: ac.latitude!,
        acLon: ac.longitude!,
        acBaroAltM: ac.baroAltitude,
        acGeoAltM: ac.geoAltitude,
        acTrackDeg: ac.trueTrack,
      );
      list.add((ac: ac, metrics: metrics));
    }
    list.sort((a, b) {
      if (a.metrics.isOverhead != b.metrics.isOverhead) {
        return a.metrics.isOverhead ? -1 : 1;
      }
      if (a.metrics.isOverhead && b.metrics.isOverhead) {
        final elevCmp = b.metrics.elevationDeg.compareTo(a.metrics.elevationDeg);
        return elevCmp != 0 ? elevCmp : a.metrics.slantKm.compareTo(b.metrics.slantKm);
      }
      return a.metrics.slantKm.compareTo(b.metrics.slantKm);
    });
    return list.take(4).toList();
  }

  ({double progress, double totalKm, double remainingKm, DateTime estDep, DateTime estArr, bool observed})?
      _computeRouteProgress(AircraftState ac) {
    final orig = _routeInfo?.origin;
    final dest = _routeInfo?.destination;
    if (orig?.lat == null || orig?.lon == null || dest?.lat == null || dest?.lon == null) {
      return null;
    }
    final totalKm = haversineKm(orig!.lat!, orig.lon!, dest!.lat!, dest.lon!);
    if (totalKm < 10) return null;

    final acLat = ac.latitude ?? orig.lat!;
    final acLon = ac.longitude ?? orig.lon!;
    final flownKm = haversineKm(orig.lat!, orig.lon!, acLat, acLon);
    final remKm = haversineKm(acLat, acLon, dest.lat!, dest.lon!);
    final progress = (flownKm / (flownKm + remKm)).clamp(0.03, 0.97);

    final speedKmh = (ac.velocity != null && ac.velocity! > 80) ? ac.velocity! * 3.6 : 820.0;
    final now = DateTime.now();
    final elapsedMin = ((flownKm / speedKmh) * 60).round();
    final remMin = ((remKm / speedKmh) * 60).round();

    var estDep = now.subtract(Duration(minutes: elapsedMin));
    var observed = false;
    if (_track.isNotEmpty) {
      estDep = DateTime.fromMillisecondsSinceEpoch(_track.first.time * 1000);
      observed = true;
    }
    final estArr = now.add(Duration(minutes: remMin));

    return (
      progress: progress,
      totalKm: totalKm,
      remainingKm: remKm,
      estDep: estDep,
      estArr: estArr,
      observed: observed,
    );
  }

  String _fmtUtc(DateTime dt) => '${DateFormat('HH:mm').format(dt.toUtc())} UTC';

  String _fmtDist(double km) =>
      km < 1 ? '${(km * 1000).round()} m' : (km < 100 ? '${km.toStringAsFixed(1)} km' : '${km.round()} km');

  List<Widget> _buildBaseTileLayers() {
    switch (_mapLayer) {
      case _MapLayerMode.street:
        return [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'app.timetogo.radar',
          ),
        ];
      case _MapLayerMode.satellite:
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
    final filtered = _filteredStates;
    final flyovers = _flyoverCandidates;
    final activeFlyover = flyovers.isNotEmpty ? flyovers[_flyoverIndex % flyovers.length] : null;
    final trackPoints = _track.map((p) => LatLng(p.latitude, p.longitude)).toList();

    final orig = _routeInfo?.origin;
    final dest = _routeInfo?.destination;
    final hasRouteLine =
        orig?.lat != null && orig?.lon != null && dest?.lat != null && dest?.lon != null;
    final isSat = _mapLayer == _MapLayerMode.satellite;
    final isWide = MediaQuery.of(context).size.width >= 900;
    final hasOverlayDeck = widget.selectedAircraft != null || _selectedGlobalAirport != null;

    return Stack(
      children: [
        // 100% Full-Screen Map Canvas
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: widget.center,
            initialZoom: widget.zoom,
            backgroundColor: TimeToGoColors.mapWater,
            onPositionChanged: (camera, hasGesture) {
              final prevTier = _mapZoom < 6.8 ? 0 : (_mapZoom < 9.2 ? 1 : 2);
              final nextZoom = camera.zoom;
              final nextTier = nextZoom < 6.8 ? 0 : (nextZoom < 9.2 ? 1 : 2);
              _mapZoom = nextZoom;
              if (prevTier != nextTier) {
                setState(() {});
              }
              _viewportTimer?.cancel();
              _viewportTimer = Timer(const Duration(milliseconds: 280), _refreshViewportAirports);
              if (hasGesture && widget.onBoundsChanged != null) {
                try {
                  final b = _mapController.camera.visibleBounds;
                  final isGlobal = (b.north - b.south).abs() > 38 || (b.east - b.west).abs() > 58;
                  widget.onBoundsChanged!(
                    isGlobal
                        ? null
                        : GeoBounds(lamin: b.south, lomin: b.west, lamax: b.north, lomax: b.east),
                  );
                } catch (_) {}
              }
            },
          ),
          children: [
            ..._buildBaseTileLayers(),
            if (hasRouteLine)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: [LatLng(orig!.lat!, orig.lon!), LatLng(dest!.lat!, dest.lon!)],
                    strokeWidth: 6.0,
                    color: TimeToGoColors.skyCyan.withOpacity(0.24),
                  ),
                  Polyline(
                    points: [LatLng(orig.lat!, orig.lon!), LatLng(dest.lat!, dest.lon!)],
                    strokeWidth: 2.4,
                    color: isSat ? TimeToGoColors.skyBlue : TimeToGoColors.skyCyan,
                  ),
                ],
              ),
            if (trackPoints.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: trackPoints,
                    strokeWidth: 7.0,
                    color: TimeToGoColors.royalBlue.withOpacity(0.22),
                  ),
                  Polyline(
                    points: trackPoints,
                    strokeWidth: 3.2,
                    color: TimeToGoColors.royalBlue,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                ..._visibleAirports.map((apt) {
                  final isLarge = apt.type == 'large_airport';
                  final isMedium = apt.type == 'medium_airport';
                  final dotColor = isLarge
                      ? TimeToGoColors.royalBlue
                      : (isMedium ? const Color(0xFF0284C7) : const Color(0xFF059669));
                  final selected = _selectedGlobalAirport?.icao == apt.icao;
                  final dotSize = selected ? 12.0 : (isLarge ? 9.0 : (isMedium ? 7.0 : 5.5));
                  return Marker(
                    point: LatLng(apt.lat, apt.lon),
                    width: 60,
                    height: 20,
                    child: GestureDetector(
                      onTap: () => _selectGlobalAirport(apt, fly: false),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: dotSize,
                            height: dotSize,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 1.6),
                              boxShadow: selected
                                  ? [BoxShadow(color: dotColor.withOpacity(0.55), blurRadius: 8, spreadRadius: 2)]
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            apt.displayCode,
                            style: TextStyle(
                              fontSize: isLarge || selected ? 10.5 : 9.5,
                              fontWeight: isLarge || selected ? FontWeight.w800 : FontWeight.w600,
                              color: isSat ? Colors.white : TimeToGoColors.deepNavy,
                              shadows: [
                                Shadow(
                                  color: isSat ? Colors.black87 : Colors.white,
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                if (widget.userLocation != null)
                  Marker(
                    point: widget.userLocation!,
                    width: 34,
                    height: 34,
                    child: Container(
                      decoration: BoxDecoration(
                        color: TimeToGoColors.royalBlue.withOpacity(0.18),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: TimeToGoColors.royalBlue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                        ),
                      ),
                    ),
                  ),
                ...filtered.map((ac) {
                  final selected = widget.selectedAircraft?.icao24 == ac.icao24;
                  final meta = widget.metaByIcao[ac.icao24];
                  final hasLivery = meta?.specialLivery != null && meta!.specialLivery != 'Cargo Freighter';
                  final cat = classifyAircraft(
                    typeCode: meta?.typeCode ?? ac.typeCode,
                    callsign: ac.callsign,
                    baroAltitude: ac.baroAltitude,
                    velocity: ac.velocity,
                    onGround: ac.onGround,
                  );
                  final phase = computeFlightPhase(
                    onGround: ac.onGround,
                    velocityMs: ac.velocity,
                    baroAltitudeM: ac.baroAltitude,
                    verticalRateMs: ac.verticalRate,
                  );
                  final style = kAircraftStyles[cat]!;
                  final markerSize = selected ? math.max(style.size + 10, 44.0) : style.size;
                  final Color color;
                  if (selected) {
                    color = TimeToGoColors.royalBlue;
                  } else if (hasLivery) {
                    color = const Color(0xFFD97706);
                  } else if (phase.key == FlightPhaseKey.parked ||
                      phase.key == FlightPhaseKey.taxiing ||
                      phase.key == FlightPhaseKey.rollout ||
                      phase.key == FlightPhaseKey.landing ||
                      phase.key == FlightPhaseKey.approaching) {
                    color = Color(phase.colorHex);
                  } else if (isSat && style.color == TimeToGoColors.deepNavy) {
                    color = Colors.white;
                  } else {
                    color = style.color;
                  }
                  final motion = _motionState[ac.icao24];
                  final lat = motion?.visLat ?? ac.latitude!;
                  final lon = motion?.visLon ?? ac.longitude!;
                  final angle = ((ac.trueTrack ?? 0) * math.pi) / 180.0;
                  final typeCode = (meta?.typeCode ?? ac.typeCode ?? '').trim().toUpperCase();
                  final brand = resolveAirlineBrand(
                    callsign: ac.callsign,
                    operatorIcao: meta?.operatorIcao,
                    airlineName: meta?.owner,
                  );
                  final isMediumZoom = _mapZoom >= 6.8 && _mapZoom < 9.2;
                  final isCloseZoom = _mapZoom >= 9.2;
                  final showTag = !selected && (isMediumZoom || isCloseZoom);
                  final mWidth = showTag ? 116.0 : (markerSize + 10);
                  final mHeight = showTag ? (markerSize + 24) : (markerSize + 10);

                  return Marker(
                    point: LatLng(lat, lon),
                    width: mWidth,
                    height: mHeight,
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _selectedGlobalAirport = null);
                        widget.onSelectAircraft(ac);
                      },
                      child: Tooltip(
                        message: hasLivery
                            ? '${ac.displayName} · ★ ${meta.specialLivery}'
                            : ac.displayName,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  width: markerSize + 8,
                                  height: markerSize + 8,
                                  decoration: selected
                                      ? BoxDecoration(
                                          color: TimeToGoColors.royalBlue.withOpacity(0.20),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: TimeToGoColors.royalBlue.withOpacity(0.55),
                                            width: 1.5,
                                          ),
                                        )
                                      : (hasLivery
                                          ? BoxDecoration(
                                              color: const Color(0xFFF59E0B).withOpacity(0.22),
                                              shape: BoxShape.circle,
                                              border: Border.all(color: const Color(0xFFF59E0B), width: 1.5),
                                            )
                                          : (phase.key == FlightPhaseKey.parked
                                              ? BoxDecoration(
                                                  color: const Color(0xFF64748B).withOpacity(0.14),
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: const Color(0xFF64748B).withOpacity(0.4),
                                                    width: 1,
                                                  ),
                                                )
                                              : null)),
                                  alignment: Alignment.center,
                                  child: Transform.rotate(
                                    angle: angle,
                                    child: AircraftSilhouette(
                                      category: cat,
                                      color: color,
                                      size: markerSize,
                                    ),
                                  ),
                                ),
                                if (hasLivery)
                                  const Positioned(
                                    top: -2,
                                    right: -2,
                                    child: Icon(Icons.star, size: 11, color: Color(0xFFF59E0B)),
                                  ),
                              ],
                            ),
                            if (showTag)
                              Container(
                                margin: const EdgeInsets.only(top: 1),
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F172A).withOpacity(0.78),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (isMediumZoom) ...[
                                      AirlineBadge(brand: brand, size: 12),
                                      const SizedBox(width: 3),
                                    ],
                                    Text(
                                      isCloseZoom && typeCode.isNotEmpty
                                          ? '${ac.displayName} · $typeCode'
                                          : ac.displayName,
                                      style: const TextStyle(
                                        fontSize: 8.8,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
        ),

        // Floating Search + Livery Scanner + Controls Bar
        Positioned(
          top: 14,
          left: 14,
          right: 14,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 470;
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
                          controller: _searchCtrl,
                          onSubmitted: _onSearch,
                          style: const TextStyle(fontSize: 13),
                          decoration: const InputDecoration(
                            hintText: 'Search flights, cities, or any airport',
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (_searchBusy)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                ),
              );

              final liveryChip = GestureDetector(
                onTap: _openLiveryScannerSheet,
                child: GlassSurface(
                  radius: 999,
                  blur: 16,
                  tint: widget.liveryAlerts.isNotEmpty
                      ? const Color(0xFFFEF3C7).withOpacity(0.92)
                      : null,
                  borderColor: widget.liveryAlerts.isNotEmpty
                      ? const Color(0xFFF59E0B).withOpacity(0.55)
                      : null,
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        size: 16,
                        color: widget.liveryAlerts.isNotEmpty
                            ? const Color(0xFFD97706)
                            : TimeToGoColors.royalBlue,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        widget.liveryAlerts.isNotEmpty
                            ? '${widget.liveryAlerts.length} Special'
                            : (widget.liveryScanning ? 'Liveries…' : 'Liveries'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: widget.liveryAlerts.isNotEmpty
                              ? const Color(0xFF92400E)
                              : TimeToGoColors.deepNavy,
                        ),
                      ),
                    ],
                  ),
                ),
              );

              final hasSpottingFilter = _airlineFilter != null || _modelFilter != null || _specialOnly || _favoritesOnly;
              final actions = <Widget>[
                liveryChip,
                const SizedBox(width: 6),
                _roundIconBtn(
                  Icons.filter_list_alt,
                  _openSpottingModeSheet,
                  color: hasSpottingFilter ? const Color(0xFFD97706) : TimeToGoColors.deepNavy,
                ),
                const SizedBox(width: 6),
                _roundIconBtn(Icons.camera_alt_outlined, _openSkyAr, color: TimeToGoColors.royalBlue),
                const SizedBox(width: 6),
                _roundIconBtn(Icons.tune, _openViewMenu),
                const SizedBox(width: 6),
                _roundIconBtn(Icons.refresh, widget.onRefresh, spinning: widget.loading),
                const SizedBox(width: 6),
                _roundIconBtn(
                  Icons.my_location,
                  widget.onLocateMe,
                  color: widget.locationGranted
                      ? const Color(0xFF059669)
                      : (widget.userLocation != null ? TimeToGoColors.royalBlue : TimeToGoColors.ink),
                ),
              ];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (narrow) ...[
                    searchBar,
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: actions),
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(child: searchBar),
                        const SizedBox(width: 6),
                        ...actions,
                      ],
                    ),
              if (widget.error != null || _searchNotice != null) ...[
                const SizedBox(height: 8),
                GlassSurface(
                  radius: 14,
                  tint: const Color(0xFFFFFBEB).withOpacity(0.92),
                  borderColor: TimeToGoColors.amberDelay.withOpacity(0.45),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text(
                    widget.error ?? _searchNotice!,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF78350F)),
                  ),
                ),
              ],
              if (widget.activeLiveryToast != null) ...[
                const SizedBox(height: 8),
                GlassSurface(
                  radius: 16,
                  tint: const Color(0xFF0B1F4D).withOpacity(0.92),
                  borderColor: const Color(0xFFF59E0B).withOpacity(0.65),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: Color(0xFFFBBF24), size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Special Livery Spotted · ${widget.activeLiveryToast!.callsign}',
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${widget.activeLiveryToast!.livery}${widget.activeLiveryToast!.registration != null ? ' (${widget.activeLiveryToast!.registration})' : ''}',
                              style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          final matches = widget.states.where(
                            (s) => s.icao24 == widget.activeLiveryToast!.icao24,
                          );
                          if (matches.isNotEmpty) {
                            setState(() => _selectedGlobalAirport = null);
                            widget.onSelectAircraft(matches.first);
                          }
                          widget.onDismissLiveryToast();
                        },
                        child: const Text('Inspect', style: TextStyle(color: Color(0xFFFBBF24), fontWeight: FontWeight.w700)),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: widget.onDismissLiveryToast,
                        icon: const Icon(Icons.close, color: Colors.white70, size: 16),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ),

        // Bottom Spot Flyover Overhead Bar (shown when nothing is selected)
        if (!hasOverlayDeck && activeFlyover != null)
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: GestureDetector(
              onTap: () {
                setState(() => _selectedGlobalAirport = null);
                widget.onSelectAircraft(activeFlyover.ac);
                if (activeFlyover.ac.latitude != null && activeFlyover.ac.longitude != null) {
                  _mapController.move(
                    LatLng(activeFlyover.ac.latitude!, activeFlyover.ac.longitude!),
                    9,
                  );
                }
              },
              child: GlassSurface(
                dark: true,
                radius: 24,
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: activeFlyover.metrics.isOverhead
                                ? TimeToGoColors.skyBlue
                                : (activeFlyover.metrics.isApproaching
                                    ? const Color(0xFF34D399)
                                    : Colors.white54),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${activeFlyover.metrics.isOverhead ? 'FLYING OVERHEAD' : (activeFlyover.metrics.isApproaching ? 'APPROACHING YOU' : (widget.userLocation != null ? 'SPOT FLYOVER' : 'CLOSEST IN VIEW'))}${widget.userAltitudeM != null ? ' · Alt ${widget.userAltitudeM!.round()}m' : ''}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: Color(0xFF7DD3FC),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!widget.locationGranted)
                          GestureDetector(
                            onTap: widget.onLocateMe,
                            child: const Text(
                              'Allow GPS',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF7DD3FC),
                                decoration: TextDecoration.underline,
                              ),
                            ),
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
                            gradient: const LinearGradient(
                              colors: [TimeToGoColors.royalBlue, TimeToGoColors.skyCyan],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.explore_outlined, color: Colors.white, size: 15),
                              Text(
                                '${activeFlyover.metrics.elevationDeg}°',
                                style: monoStyle(fontSize: 10.5, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${activeFlyover.ac.displayName} · ${widget.metaByIcao[activeFlyover.ac.icao24]?.typeCode ?? activeFlyover.ac.typeCode ?? activeFlyover.ac.originCountry}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Look ${activeFlyover.metrics.elevationDeg}° up ${compassDirection(activeFlyover.metrics.bearingDeg)} · ${_fmtDist(activeFlyover.metrics.slantKm)} slant',
                                style: const TextStyle(fontSize: 11, color: Colors.white),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '+${metersToFeet(activeFlyover.metrics.altAboveUserM) ?? 0} ft above you · ${msToKnots(activeFlyover.ac.velocity) ?? '—'} kts',
                                style: monoStyle(fontSize: 10.5, color: TimeToGoColors.skyBlue),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        if (flyovers.length > 1) ...[
                          const SizedBox(width: 6),
                          IconButton(
                            onPressed: () => setState(() => _flyoverIndex = (_flyoverIndex + 1) % flyovers.length),
                            icon: const Icon(Icons.chevron_right, color: Colors.white),
                            tooltip: 'Next overhead aircraft',
                            style: IconButton.styleFrom(backgroundColor: Colors.white.withOpacity(0.14)),
                          ),
                        ],
                        const SizedBox(width: 4),
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white.withOpacity(0.16),
                            foregroundColor: Colors.white,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                          onPressed: _openSkyAr,
                          icon: const Icon(Icons.camera_alt_outlined, size: 15),
                          label: const Text('AR', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: TimeToGoColors.royalBlue,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          ),
                          onPressed: () {
                            setState(() => _selectedGlobalAirport = null);
                            widget.onSelectAircraft(activeFlyover.ac);
                            if (activeFlyover.ac.latitude != null && activeFlyover.ac.longitude != null) {
                              _mapController.move(
                                LatLng(activeFlyover.ac.latitude!, activeFlyover.ac.longitude!),
                                9,
                              );
                            }
                          },
                          child: const Text('Spot', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Floating Swipeable 3-Card Deck Overlay when an Aircraft or Airport is selected
        if (hasOverlayDeck)
          Positioned(
            left: isWide ? null : 12,
            right: 12,
            bottom: 12,
            top: isWide ? 74 : null,
            child: widget.selectedAircraft != null
                ? _buildAircraftDeck(widget.selectedAircraft!)
                : _buildAirportDeck(_selectedGlobalAirport!),
          ),
      ],
    );
  }

  Widget _buildAircraftDeck(AircraftState ac) {
    final meta = widget.metaByIcao[ac.icao24];
    final cat = classifyAircraft(
      typeCode: meta?.typeCode ?? ac.typeCode,
      callsign: ac.callsign,
      baroAltitude: ac.baroAltitude,
      velocity: ac.velocity,
      onGround: ac.onGround,
    );
    final phase = computeFlightPhase(
      onGround: ac.onGround,
      velocityMs: ac.velocity,
      baroAltitudeM: ac.baroAltitude,
      verticalRateMs: ac.verticalRate,
    );
    final style = kAircraftStyles[cat]!;
    final airlineName = _routeInfo?.airline?.name ?? meta?.owner ?? ac.originCountry;
    final brand = resolveAirlineBrand(
      callsign: ac.callsign,
      operatorIcao: _routeInfo?.airline?.icao ?? meta?.operatorIcao,
      airlineName: airlineName,
    );
    final favKey = (meta?.registration ?? ac.registration ?? ac.icao24).toUpperCase();
    final isFavAc = _spottingStore.isFavoriteAircraft(favKey);
    final isFavAirline = _spottingStore.isFavoriteAirline(brand.icao);
    final routeProgress = _computeRouteProgress(ac);
    final activePhoto = (!_primaryPhotoFailed && meta?.photoUrl != null)
        ? meta!.photoUrl
        : (!_altPhotoFailed && meta?.photoUrlAlt != null ? meta!.photoUrlAlt : null);
    final flyoverToUser = (widget.userLocation != null && ac.latitude != null && ac.longitude != null)
        ? computeFlyoverMetrics(
            userLat: widget.userLocation!.latitude,
            userLon: widget.userLocation!.longitude,
            userAltM: widget.userAltitudeM,
            acLat: ac.latitude!,
            acLon: ac.longitude!,
            acBaroAltM: ac.baroAltitude,
            acGeoAltM: ac.geoAltitude,
            acTrackDeg: ac.trueTrack,
          )
        : null;

    return SwipeCardDeck(
      headerTitle: _routeInfo?.callsignIata ?? ac.displayName,
      headerSubtitle: '$airlineName · ${phase.label}',
      onClose: () => widget.onSelectAircraft(null),
      cards: [
        // Card 1: Overview & Route
        SwipeDeckCard(
          title: 'Overview',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  height: 184,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (activePhoto != null)
                        Image.network(
                          activePhoto,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (!mounted) return;
                              if (!_primaryPhotoFailed && activePhoto == meta?.photoUrl) {
                                setState(() => _primaryPhotoFailed = true);
                              } else if (!_altPhotoFailed) {
                                setState(() => _altPhotoFailed = true);
                              }
                            });
                            return _photoPlaceholder(cat);
                          },
                        )
                      else
                        _photoPlaceholder(cat),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [Color(0xF00B1F4D), Color(0x660B1F4D), Colors.transparent],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 10,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            AirlineBadge(brand: brand, size: 36, allowNetworkLogo: true),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    meta?.model ?? style.label,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${meta?.registration ?? ac.icao24.toUpperCase()}${(meta?.typeCode ?? ac.typeCode)?.isNotEmpty == true ? " · ${(meta?.typeCode ?? ac.typeCode)!.toUpperCase()}" : ""}',
                                    style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: isFavAc ? 'Remove favorite aircraft' : 'Save favorite aircraft',
                              onPressed: () async {
                                await _spottingStore.toggleFavoriteAircraft(favKey);
                                if (mounted) setState(() {});
                              },
                              icon: Icon(
                                isFavAc ? Icons.star : Icons.star_border,
                                color: isFavAc ? const Color(0xFFFBBF24) : Colors.white70,
                                size: 22,
                              ),
                            ),
                            IconButton(
                              tooltip: isFavAirline ? 'Remove favorite airline' : 'Save favorite airline',
                              onPressed: () async {
                                await _spottingStore.toggleFavoriteAirline(brand.icao);
                                if (mounted) setState(() {});
                              },
                              icon: Icon(
                                isFavAirline ? Icons.favorite : Icons.favorite_border,
                                color: isFavAirline ? const Color(0xFFFB7185) : Colors.white70,
                                size: 20,
                              ),
                            ),
                            if (activePhoto != null && meta?.photographer != null)
                              Text(
                                '© ${meta!.photographer}',
                                style: const TextStyle(fontSize: 10, color: Colors.white70),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (meta?.specialLivery != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_awesome, size: 15, color: Color(0xFFD97706)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          meta!.specialLivery!,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (phase.needsGroundSpot) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: TimeToGoColors.porcelain,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Color(phase.colorHex).withOpacity(0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(phase.label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(phase.colorHex))),
                          if (_groundSpotLoading)
                            const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
                        ],
                      ),
                      if (_groundSpot?.airport != null) ...[
                        const SizedBox(height: 4),
                        GestureDetector(
                          onTap: () => _selectGlobalAirport(_groundSpot!.airport!, fly: true),
                          child: Text(
                            '${_groundSpot!.airport!.displayCode} · ${_groundSpot!.airport!.name}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: TimeToGoColors.royalBlue),
                          ),
                        ),
                      ],
                      if (_groundSpot != null &&
                          (_groundSpot!.gate != null || _groundSpot!.stand != null || _groundSpot!.terminal != null)) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 14,
                          runSpacing: 6,
                          children: [
                            if (_groundSpot!.gate != null) _metric('Gate', '${_groundSpot!.gate!.ref} (${_groundSpot!.gate!.distanceM}m)', accent: true),
                            if (_groundSpot!.stand != null) _metric('Stand', '${_groundSpot!.stand!.ref} (${_groundSpot!.stand!.distanceM}m)'),
                            if (_groundSpot!.terminal != null) _metric('Terminal', _groundSpot!.terminal!.ref),
                          ],
                        ),
                      ] else if (!_groundSpotLoading)
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text('No mapped gate within 260m.', style: TextStyle(fontSize: 11, color: TimeToGoColors.slateMuted)),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: TimeToGoColors.porcelain,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: _routeLoading
                    ? const Row(
                        children: [
                          SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                          SizedBox(width: 10),
                          Text('Resolving departure & arrival…', style: TextStyle(fontSize: 12)),
                        ],
                      )
                    : (_routeInfo?.origin != null || _routeInfo?.destination != null)
                        ? Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () {
                                        final code = _routeInfo?.origin?.icao ?? _routeInfo?.origin?.iata;
                                        if (code != null) _selectAirportByCode(code, fly: true);
                                      },
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(_routeInfo?.origin?.iata ?? _routeInfo?.origin?.icao ?? '—',
                                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: TimeToGoColors.deepNavy)),
                                          Text(_routeInfo?.origin?.city ?? _routeInfo?.origin?.name ?? '',
                                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                              overflow: TextOverflow.ellipsis),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Column(
                                    children: [
                                      const Icon(Icons.flight_takeoff, size: 18, color: TimeToGoColors.royalBlue),
                                      if (routeProgress != null)
                                        Text('${routeProgress.remainingKm.round()} km',
                                            style: monoStyle(fontSize: 10, color: TimeToGoColors.slateMuted)),
                                    ],
                                  ),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () {
                                        final code = _routeInfo?.destination?.icao ?? _routeInfo?.destination?.iata;
                                        if (code != null) _selectAirportByCode(code, fly: true);
                                      },
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text(_routeInfo?.destination?.iata ?? _routeInfo?.destination?.icao ?? '—',
                                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: TimeToGoColors.deepNavy)),
                                          Text(_routeInfo?.destination?.city ?? _routeInfo?.destination?.name ?? '',
                                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.right),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_routeInfo != null && _routeInfo!.intermediateStops.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const Text('Via:', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: TimeToGoColors.slateMuted)),
                                    for (final stop in _routeInfo!.intermediateStops)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE5E7EB),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: const Color(0xFF9CA3AF)),
                                        ),
                                        child: Text(
                                          stop.iata ?? stop.icao ?? '—',
                                          style: monoStyle(fontSize: 10, color: const Color(0xFF1F2937)),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                              if (routeProgress != null) ...[
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: routeProgress.progress,
                                    minHeight: 6,
                                    backgroundColor: TimeToGoColors.containerBlue,
                                    valueColor: const AlwaysStoppedAnimation<Color>(TimeToGoColors.royalBlue),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('${routeProgress.observed ? 'Obs' : 'Est'} ${DateFormat('HH:mm').format(routeProgress.estDep)} (${_fmtUtc(routeProgress.estDep)})',
                                        style: monoStyle(fontSize: 10.5, color: TimeToGoColors.deepNavy)),
                                    Text('Arr ${DateFormat('HH:mm').format(routeProgress.estArr)}',
                                        style: monoStyle(fontSize: 10.5, color: TimeToGoColors.royalBlue)),
                                  ],
                                ),
                              ],
                            ],
                          )
                        : Text(
                            _routeVerificationNote ?? 'No verified active route for ${ac.displayName} — showing live position only.',
                            style: const TextStyle(fontSize: 12, color: TimeToGoColors.slateMuted),
                          ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 10,
                children: [
                  _metric('Airline', airlineName),
                  _metric('Radio Callsign', _routeInfo?.airline?.radioCallsign ?? '—'),
                  _metric(
                    'Sky / From You',
                    flyoverToUser != null
                        ? '${_fmtDist(flyoverToUser.slantKm)} · ${flyoverToUser.elevationDeg}° up'
                        : 'Location off',
                    accent: true,
                  ),
                ],
              ),
            ],
          ),
        ),

        // Card 2: Telemetry & Trajectory
        SwipeDeckCard(
          title: 'Telemetry',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 18,
                runSpacing: 14,
                children: [
                  _metric('Baro Altitude', formatFeet(ac.baroAltitude)),
                  _metric('Ground Speed', '${msToKnots(ac.velocity) ?? '—'} kts'),
                  _metric(
                    'Heading',
                    ac.trueTrack != null ? '${ac.trueTrack!.round()}° ${compassDirection(ac.trueTrack)}' : '—',
                    accent: true,
                  ),
                  _metric('Vertical Rate', '${msToFpm(ac.verticalRate) ?? 0} fpm'),
                  _metric('Geo Altitude', formatFeet(ac.geoAltitude)),
                  _metric('Squawk', ac.squawk ?? '—'),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: TimeToGoColors.royalBlue,
                        shape: const StadiumBorder(),
                      ),
                      onPressed: widget.onOpenDex,
                      icon: const Icon(Icons.menu_book_outlined, size: 16),
                      label: const Text('Open in Dex'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Observed Trajectory', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              _trackLoading ? const LinearProgressIndicator() : AltitudeChart(track: _track),
            ],
          ),
        ),

        // Card 3: 48h Flight History
        SwipeDeckCard(
          title: '48h History',
          child: _aircraftFlights.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'No completed flight records logged in the last 48 hours.',
                    style: TextStyle(fontSize: 12.5, color: TimeToGoColors.slateMuted),
                  ),
                )
              : Column(
                  children: _aircraftFlights
                      .map(
                        (f) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: TimeToGoColors.porcelain,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${f.callsign?.isNotEmpty == true ? f.callsign : f.icao24.toUpperCase()}  ${f.estDepartureAirport ?? '????'} → ${f.estArrivalAirport ?? '????'}',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    'Dep ${formatDateHm(f.firstSeen)}',
                                    style: monoStyle(fontSize: 11, color: TimeToGoColors.slateMuted),
                                  ),
                                ],
                              ),
                              Text('Arr ${formatHm(f.lastSeen)}',
                                  style: monoStyle(fontSize: 12, color: TimeToGoColors.royalBlue)),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
        ),
      ],
    );
  }

  Widget _buildAirportDeck(GlobalAirportEntry apt) {
    return SwipeCardDeck(
      headerTitle: '${apt.displayCode} · ${apt.icao}',
      headerSubtitle: apt.name,
      onClose: () => setState(() => _selectedGlobalAirport = null),
      cards: [
        // Card 1: Airport Overview + Weather
        SwipeDeckCard(
          title: 'Overview',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  height: 150,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              apt.type == 'large_airport' ? TimeToGoColors.royalBlue : const Color(0xFF0284C7),
                              TimeToGoColors.deepNavy,
                            ],
                          ),
                        ),
                      ),
                      if (_airportWiki?.thumbnailUrl != null)
                        Image.network(
                          _airportWiki!.thumbnailUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [Color(0xE806112A), Color(0x4406112A)],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 10,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(apt.name,
                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
                                      overflow: TextOverflow.ellipsis),
                                  Text(
                                    '${apt.city ?? ''}, ${apt.countryCode} · ${apt.typeLabel}',
                                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            if (_airportWeather != null)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('${_airportWeather!.temperatureC.round()}°C',
                                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                                  Text(weatherCodeLabel(_airportWeather!.weatherCode),
                                      style: const TextStyle(fontSize: 10.5, color: Colors.white70)),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_airportWiki?.description != null)
                Text(
                  _airportWiki!.description!,
                  style: const TextStyle(fontSize: 12.5, height: 1.45, color: Color(0xFF334155)),
                )
              else
                Text(
                  '${apt.name} (${apt.icao}) serves ${apt.city ?? apt.countryCode}. Swipe right for airport metrics and live board.',
                  style: const TextStyle(fontSize: 12.5, color: TimeToGoColors.slateMuted),
                ),
            ],
          ),
        ),

        // Card 2: Metrics & Weather
        SwipeDeckCard(
          title: 'Details',
          child: Wrap(
            spacing: 18,
            runSpacing: 14,
            children: [
              _metric('ICAO / IATA', '${apt.icao} / ${apt.iata ?? '—'}'),
              _metric('Elevation', apt.elevationFt != null ? '${apt.elevationFt} ft' : '—'),
              _metric('Coordinates', '${apt.lat.toStringAsFixed(2)}, ${apt.lon.toStringAsFixed(2)}'),
              if (widget.userLocation != null)
                _metric(
                  'From You',
                  _fmtDist(
                    haversineKm(widget.userLocation!.latitude, widget.userLocation!.longitude, apt.lat, apt.lon),
                  ),
                  accent: true,
                ),
              if (_airportWeather != null)
                _metric('Wind', '${_airportWeather!.windSpeedKn.round()} kt ${compassDirection(_airportWeather!.windDirection)}'),
              if (_airportWeather != null) _metric('Humidity', '${_airportWeather!.humidity}%'),
            ],
          ),
        ),

        // Card 3: Airport Board
        SwipeDeckCard(
          title: 'Live Board',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Arrivals', style: TextStyle(fontSize: 11.5))),
                  ButtonSegment(value: false, label: Text('Departures', style: TextStyle(fontSize: 11.5))),
                ],
                selected: {_showArrivals},
                onSelectionChanged: (s) {
                  setState(() => _showArrivals = s.first);
                  _loadAirportBoard(apt.icao);
                },
              ),
              const SizedBox(height: 12),
              if (_airportLoading)
                const LinearProgressIndicator()
              else if (_airportFlights.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text('No active arrivals or departures found right now for this airport.',
                      style: TextStyle(fontSize: 12.5, color: TimeToGoColors.slateMuted)),
                )
              else
                ..._airportFlights.map(
                  (f) {
                    final routeText = (f.estDepartureAirport != null || f.estArrivalAirport != null)
                        ? '${f.estDepartureAirport ?? '—'} → ${f.estArrivalAirport ?? '—'}'
                        : (f.isLive ? 'LIVE TERMINAL' : '— → —');
                    final telemetry = <String>[
                      if (f.typeCode != null && f.typeCode!.isNotEmpty) f.typeCode!,
                      if (f.altitudeFt != null) '${f.altitudeFt} ft',
                      if (f.speedKts != null) '${f.speedKts} kt',
                      if (!f.isLive) formatDateHm(_showArrivals ? f.lastSeen : f.firstSeen),
                    ].join(' · ');
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: TimeToGoColors.porcelain,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      f.callsign?.isNotEmpty == true ? f.callsign! : f.icao24.toUpperCase(),
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(width: 6),
                                    if (f.statusLabel != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                        decoration: BoxDecoration(
                                          color: f.isLive
                                              ? const Color(0xFFDCFCE7)
                                              : const Color(0xFFE2E8F0),
                                          borderRadius: BorderRadius.circular(99),
                                        ),
                                        child: Text(
                                          f.statusLabel!,
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: f.isLive
                                                ? const Color(0xFF166534)
                                                : TimeToGoColors.slateMuted,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$routeText${telemetry.isNotEmpty ? ' · $telemetry' : ''}',
                                  style: monoStyle(fontSize: 10.5, color: TimeToGoColors.slateMuted),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(f.icao24.toUpperCase(), style: monoStyle(fontSize: 11, color: TimeToGoColors.royalBlue)),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _openSkyAr() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => SkyArScreen(
          states: widget.states,
          metaByIcao: widget.metaByIcao,
          userLocation: widget.userLocation,
          userLocationLabel: widget.userLocationLabel,
          userAltitudeM: widget.userAltitudeM,
          fallbackCenter: widget.center,
          onLocateMe: widget.onLocateMe,
          onSelectAircraft: (ac) {
            setState(() => _selectedGlobalAirport = null);
            widget.onSelectAircraft(ac);
            if (ac.latitude != null && ac.longitude != null) {
              _mapController.move(LatLng(ac.latitude!, ac.longitude!), 9);
            }
          },
        ),
      ),
    );
  }

  Widget _roundIconBtn(IconData icon, VoidCallback onTap, {Color? color, bool spinning = false}) {
    return GestureDetector(
      onTap: spinning ? null : onTap,
      child: GlassSurface(
        radius: 999,
        blur: 16,
        child: SizedBox(
          width: 42,
          height: 42,
          child: spinning
              ? const Padding(
                  padding: EdgeInsets.all(11),
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(icon, size: 18, color: color ?? TimeToGoColors.ink),
        ),
      ),
    );
  }

  Widget _photoPlaceholder(AircraftCategory cat) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B1F4D), Color(0xFF1E3A8A), Color(0xFF0284C7)],
        ),
      ),
      child: Center(
        child: Opacity(
          opacity: 0.4,
          child: AircraftSilhouette(category: cat, color: Colors.white, size: 68),
        ),
      ),
    );
  }

  Widget _metric(String label, String value, {bool accent = false}) {
    return SizedBox(
      width: 118,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: TimeToGoColors.slateMuted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: monoStyle(
              fontSize: 13,
              color: accent ? TimeToGoColors.royalBlue : TimeToGoColors.ink,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
