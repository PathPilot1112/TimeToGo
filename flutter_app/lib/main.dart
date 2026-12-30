import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/reference_data.dart';
import 'data/special_liveries.dart';
import 'models/models.dart';
import 'screens/airports_3d_screen.dart';
import 'screens/dex_screen.dart';
import 'screens/offline_screen.dart';
import 'screens/passes_screen.dart';
import 'screens/radar_screen.dart';
import 'screens/spotter_screen.dart';
import 'screens/trains_screen.dart';
import 'services/aircraft_lookup_service.dart';
import 'services/global_airport_service.dart';
import 'services/opensky_service.dart';
import 'services/storage_service.dart';
import 'services/weather_service.dart';
import 'theme.dart';
import 'utils/aircraft_shapes.dart';
import 'utils/geo_utils.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TimeToGoApp());
}

class TimeToGoApp extends StatelessWidget {
  const TimeToGoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TimeToGo',
      debugShowCheckedModeBanner: false,
      theme: buildTimeToGoTheme(),
      home: const TimeToGoShell(),
    );
  }
}

class TimeToGoShell extends StatefulWidget {
  const TimeToGoShell({super.key});

  @override
  State<TimeToGoShell> createState() => _TimeToGoShellState();
}

class _TimeToGoShellState extends State<TimeToGoShell> {
  final OpenSkyService _openSky = OpenSkyService();
  final AircraftLookupService _lookup = AircraftLookupService();
  final GlobalAirportService _globalAirports = GlobalAirportService();
  final WeatherService _weather = WeatherService();
  final StorageService _storage = StorageService();

  int _tabIndex = 0;
  List<AircraftState> _states = const [];
  final Map<String, AircraftMeta> _metaByIcao = {};
  final Set<String> _requestedMeta = {};
  final Set<String> _spottedTypes = {};
  final Set<String> _spottedRegs = {};
  bool _loading = false;
  String? _error;
  int? _lastUpdated;
  AircraftState? _selectedAircraft;

  RadarRegion _region = kRadarRegions[1]; // London & Channel
  LatLng _center = LatLng(kRadarRegions[1].lat, kRadarRegions[1].lon);
  double _zoom = kRadarRegions[1].zoom;
  GeoBounds? _activeBounds = kRadarRegions[1].bounds;
  LatLng? _userLocation;
  String? _userLocationLabel;
  double? _userAltitudeM;
  String? _userAltitudeSource;
  bool _locationGranted = false;

  List<BoardingPass> _passes = const [];
  List<CachedOfflineFlight> _offlineItems = const [];
  Timer? _pollTimer;
  Timer? _boundsTimer;
  StreamSubscription<Position>? _posSub;
  LatLng? _lastElevPt;
  LatLng? _lastGpsRefreshPt;

  // Special livery background scanner & alerts
  int _liveryChecked = 0;
  int _liveryTotal = 0;
  bool _liveryScanning = false;
  final List<LiveryAlertItem> _liveryAlerts = [];
  final Set<String> _notifiedLiveryIcaos = {};
  ({String icao24, String callsign, String livery, String? registration})? _activeLiveryToast;
  bool _liveryBatchActive = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
    // Request location permission reliably AFTER the first frame so Android 15 shows the OS dialog
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrapLocation();
    });
  }

  Future<void> _bootstrap() async {
    final loadedPasses = await _storage.loadPasses();
    final loadedOffline = await _storage.loadOfflineFlights();
    final prefs = await SharedPreferences.getInstance();
    final types = prefs.getStringList('dex_types') ?? const [];
    final regs = prefs.getStringList('dex_regs') ?? const [];
    if (!mounted) return;
    setState(() {
      _passes = loadedPasses;
      _offlineItems = loadedOffline;
      _spottedTypes.addAll(types);
      _spottedRegs.addAll(regs);
    });
    _globalAirports.ensureLoaded();
    _fetchStates();
    _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (_tabIndex == 0 || _tabIndex == 2 || _tabIndex == 5) _fetchStates();
    });
  }

  Future<void> _recordSpotted(String? typeCode, String? registration) async {
    bool changed = false;
    final cleanType = typeCode?.trim().toUpperCase();
    final cleanReg = registration?.trim().toUpperCase();
    if (cleanType != null && cleanType.isNotEmpty && _spottedTypes.add(cleanType)) changed = true;
    if (cleanReg != null && cleanReg.isNotEmpty && _spottedRegs.length < 500 && _spottedRegs.add(cleanReg)) changed = true;
    if (changed) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('dex_types', _spottedTypes.toList());
      await prefs.setStringList('dex_regs', _spottedRegs.toList());
    }
  }

  Future<void> _syncElevation(double lat, double lon, double? gpsAltM, double? gpsAltAcc) async {
    if (gpsAltM != null && (gpsAltAcc ?? 0.0) > 0.0) {
      if (mounted) {
        setState(() {
          _userAltitudeM = gpsAltM;
          _userAltitudeSource = 'gps';
        });
      }
      return;
    }
    if (_lastElevPt != null && haversineKm(_lastElevPt!.latitude, _lastElevPt!.longitude, lat, lon) < 0.5) {
      return;
    }
    _lastElevPt = LatLng(lat, lon);
    final elev = await _globalAirports.fetchElevation(lat, lon);
    if (elev != null && mounted) {
      setState(() {
        _userAltitudeM = elev;
        _userAltitudeSource = 'terrain';
      });
    }
  }

  void _applyPositionFix(Position pos, {required bool flyTo}) {
    if (!mounted) return;
    final loc = LatLng(pos.latitude, pos.longitude);
    _syncElevation(loc.latitude, loc.longitude, pos.altitude, pos.altitudeAccuracy);
    setState(() {
      _locationGranted = true;
      _userLocation = loc;
      _error = null;
      if (flyTo) {
        _center = loc;
        _zoom = 8;
        _activeBounds = bboxAroundPoint(loc.latitude, loc.longitude, 420);
        _lastGpsRefreshPt = loc;
      }
    });
    if (flyTo || _userLocationLabel == null) {
      _globalAirports.reverseGeocode(loc.latitude, loc.longitude).then((label) {
        if (label != null && mounted) setState(() => _userLocationLabel = label);
      });
    }
    if (flyTo) {
      _fetchStates();
    } else if (_lastGpsRefreshPt == null ||
        haversineKm(_lastGpsRefreshPt!.latitude, _lastGpsRefreshPt!.longitude, loc.latitude, loc.longitude) > 25) {
      _lastGpsRefreshPt = loc;
      _activeBounds = bboxAroundPoint(loc.latitude, loc.longitude, 420);
      _fetchStates();
    }
  }

  void _startPositionStream() {
    if (_posSub != null) return;
    _posSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
      ),
    ).listen(
      (pos) => _applyPositionFix(pos, flyTo: false),
      onError: (_) {},
    );
  }

  Future<void> _applyIpFallbackLocation({bool showNoticeOnFail = false}) async {
    final ipLoc = await _globalAirports.geolocateByIp();
    if (!mounted) return;
    if (ipLoc != null) {
      final loc = LatLng(ipLoc.lat, ipLoc.lon);
      _syncElevation(loc.latitude, loc.longitude, null, null);
      setState(() {
        _userLocation = loc;
        _userLocationLabel = ipLoc.label;
        _center = loc;
        _zoom = 8;
        _activeBounds = bboxAroundPoint(loc.latitude, loc.longitude, 420);
        _error = null;
      });
      _fetchStates();
    } else if (showNoticeOnFail) {
      setState(() => _error = 'Could not determine your GPS or IP location.');
    }
  }

  Future<void> _bootstrapLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        await _applyIpFallbackLocation();
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        if (mounted) setState(() => _locationGranted = false);
        await _applyIpFallbackLocation();
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      _applyPositionFix(pos, flyTo: true);
      _startPositionStream();
    } catch (_) {
      await _applyIpFallbackLocation();
    }
  }

  Future<void> _ensureMeta(String icao24, {String? callsignHint}) async {
    final key = icao24.trim().toLowerCase();
    if (_requestedMeta.contains(key)) return;
    _requestedMeta.add(key);
    try {
      final meta = await _lookup.lookup(key);
      if (meta == null || !mounted) return;
      _recordSpotted(meta.typeCode, meta.registration);
      setState(() => _metaByIcao[key] = meta);

      final livery = meta.specialLivery;
      if (livery != null && livery != 'Cargo Freighter' && !_notifiedLiveryIcaos.contains(key)) {
        _notifiedLiveryIcaos.add(key);
        final cs = (callsignHint?.trim().isNotEmpty == true)
            ? callsignHint!.trim()
            : (meta.registration ?? key.toUpperCase());
        final item = LiveryAlertItem(
          icao24: key,
          callsign: cs,
          registration: meta.registration,
          model: meta.model,
          livery: livery,
          detectedAt: DateTime.now(),
        );
        setState(() {
          _liveryAlerts.removeWhere((a) => a.icao24 == key);
          _liveryAlerts.insert(0, item);
          if (_liveryAlerts.length > 12) _liveryAlerts.removeLast();
          _activeLiveryToast = (
            icao24: key,
            callsign: cs,
            livery: livery,
            registration: meta.registration,
          );
        });
      }
    } catch (_) {
      _requestedMeta.remove(key);
    }
  }

  Future<void> _enrichVisibleAircraft(List<AircraftState> list, {bool forceReset = false}) async {
    if (_liveryBatchActive) return;
    if (forceReset) {
      for (final ac in list) {
        if (!_metaByIcao.containsKey(ac.icao24.toLowerCase())) {
          _requestedMeta.remove(ac.icao24.toLowerCase());
        }
      }
    }
    final ref = _userLocation ?? _center;
    final candidates = list
        .where((s) =>
            s.latitude != null &&
            s.longitude != null &&
            !_requestedMeta.contains(s.icao24.toLowerCase()))
        .toList()
      ..sort((a, b) {
        final aKnown = lookupSpecialLiveryByIcao(a.icao24) != null ? -1 : 0;
        final bKnown = lookupSpecialLiveryByIcao(b.icao24) != null ? -1 : 0;
        if (aKnown != bKnown) return aKnown.compareTo(bKnown);
        final da = haversineKm(ref.latitude, ref.longitude, a.latitude!, a.longitude!);
        final db = haversineKm(ref.latitude, ref.longitude, b.latitude!, b.longitude!);
        return da.compareTo(db);
      });
    final batchList = candidates.take(36).toList();
    if (batchList.isEmpty) return;

    _liveryBatchActive = true;
    if (mounted) {
      setState(() {
        _liveryTotal += batchList.length;
        _liveryScanning = true;
      });
    }
    try {
      for (var i = 0; i < batchList.length; i += 4) {
        if (!mounted) break;
        final slice = batchList.skip(i).take(4).toList();
        await Future.wait(
          slice.map((ac) => _ensureMeta(ac.icao24, callsignHint: ac.callsign)),
        );
        if (mounted) {
          setState(() {
            _liveryChecked = (_liveryChecked + slice.length).clamp(0, _liveryTotal);
          });
        }
        if (i + 4 < batchList.length) {
          await Future<void>.delayed(const Duration(milliseconds: 280));
        }
      }
    } finally {
      _liveryBatchActive = false;
      if (mounted) setState(() => _liveryScanning = false);
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _boundsTimer?.cancel();
    _posSub?.cancel();
    super.dispose();
  }

  void _handleBoundsChanged(GeoBounds? bounds) {
    _activeBounds = bounds;
    _boundsTimer?.cancel();
    _boundsTimer = Timer(const Duration(milliseconds: 700), _fetchStates);
  }

  Future<void> _fetchStates() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _openSky.fetchStates(bounds: _activeBounds);
      if (!mounted) return;
      for (final ac in res.states.take(120)) {
        if (ac.typeCode != null || ac.registration != null) {
          _recordSpotted(ac.typeCode, ac.registration);
        }
      }
      setState(() {
        _states = res.states;
        _lastUpdated = res.time;
        _loading = false;
        if (_selectedAircraft != null) {
          final updated = res.states.where((s) => s.icao24 == _selectedAircraft!.icao24);
          if (updated.isNotEmpty) _selectedAircraft = updated.first;
        }
      });
      if (_selectedAircraft != null) {
        _ensureMeta(_selectedAircraft!.icao24, callsignHint: _selectedAircraft!.callsign);
      }
      _enrichVisibleAircraft(res.states);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _changeRegion(String regionId) {
    final r = kRadarRegions.firstWhere((x) => x.id == regionId, orElse: () => kRadarRegions[1]);
    setState(() {
      _region = r;
      _center = LatLng(r.lat, r.lon);
      _zoom = r.zoom;
      _activeBounds = r.bounds;
    });
    _fetchStates();
  }

  Future<void> _locateMe() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        await _applyIpFallbackLocation(showNoticeOnFail: true);
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) {
        if (mounted) setState(() => _locationGranted = false);
        await _applyIpFallbackLocation(showNoticeOnFail: true);
        return;
      }
      if (perm == LocationPermission.denied) {
        if (mounted) setState(() => _locationGranted = false);
        await _applyIpFallbackLocation(showNoticeOnFail: true);
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      _applyPositionFix(pos, flyTo: true);
      _startPositionStream();
    } catch (_) {
      await _applyIpFallbackLocation(showNoticeOnFail: true);
    }
  }

  void _addPass(BoardingPass p) {
    final next = [p, ..._passes];
    setState(() => _passes = next);
    _storage.savePasses(next);
  }

  void _deletePass(String id) {
    final next = _passes.where((p) => p.id != id).toList();
    setState(() => _passes = next);
    _storage.savePasses(next);
  }

  void _saveOfflineFlight(AircraftState state, List<TrackWaypoint> track) {
    final item = CachedOfflineFlight(
      id: state.icao24,
      cachedAtMs: DateTime.now().millisecondsSinceEpoch,
      state: state,
      track: track,
    );
    final next = [
      item,
      ..._offlineItems.where((i) => i.state.icao24 != state.icao24),
    ].take(12).toList();
    setState(() => _offlineItems = next);
    _storage.saveOfflineFlights(next);
  }

  void _deleteOfflineFlight(String id) {
    final next = _offlineItems.where((i) => i.id != id).toList();
    setState(() => _offlineItems = next);
    _storage.saveOfflineFlights(next);
  }

  void _openMobileMoreSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: TimeToGoColors.pureWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: TimeToGoColors.outline,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'More TimeToGo Tools',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TimeToGoColors.deepNavy),
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const Icon(Icons.train, color: TimeToGoColors.royalBlue),
                title: const Text('Airport Trains', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Live express rail links & timetables'),
                selected: _tabIndex == 3,
                selectedTileColor: TimeToGoColors.containerBlue.withOpacity(0.5),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _tabIndex = 3);
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const Icon(Icons.visibility_outlined, color: TimeToGoColors.royalBlue),
                title: const Text('Overhead Spotter', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Nearest aircraft overhead & elevation angle'),
                selected: _tabIndex == 5,
                selectedTileColor: TimeToGoColors.containerBlue.withOpacity(0.5),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _tabIndex = 5);
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const Icon(Icons.cloud_off, color: TimeToGoColors.royalBlue),
                title: Text(
                  _offlineItems.isEmpty ? 'Offline Cache' : 'Offline Cache (${_offlineItems.length})',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Saved flights & trajectories for airplane mode'),
                selected: _tabIndex == 6,
                selectedTileColor: TimeToGoColors.containerBlue.withOpacity(0.5),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _tabIndex = 6);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 720;

    final screens = [
      RadarScreen(
        openSky: _openSky,
        lookupService: _lookup,
        globalAirports: _globalAirports,
        weatherService: _weather,
        states: _states,
        loading: _loading,
        error: _error,
        lastUpdated: _lastUpdated,
        selectedAircraft: _selectedAircraft,
        center: _center,
        zoom: _zoom,
        activeRegionId: _region.id,
        userLocation: _userLocation,
        userLocationLabel: _userLocationLabel,
        userAltitudeM: _userAltitudeM,
        userAltitudeSource: _userAltitudeSource,
        locationGranted: _locationGranted,
        metaByIcao: _metaByIcao,
        liveryChecked: _liveryChecked,
        liveryTotal: _liveryTotal,
        liveryScanning: _liveryScanning,
        liveryAlerts: _liveryAlerts,
        activeLiveryToast: _activeLiveryToast,
        onDismissLiveryToast: () => setState(() => _activeLiveryToast = null),
        onRescanLiveries: () => _enrichVisibleAircraft(_states, forceReset: true),
        onSelectAircraft: (ac) {
          setState(() => _selectedAircraft = ac);
          if (ac != null) _ensureMeta(ac.icao24, callsignHint: ac.callsign);
        },
        onRegionChange: _changeRegion,
        onBoundsChanged: _handleBoundsChanged,
        onLocateMe: _locateMe,
        onRefresh: _fetchStates,
        onOpenDex: () => setState(() => _tabIndex = 4),
        onSaveOffline: _saveOfflineFlight,
        onMergeAircraft: (ac) => setState(() {
          _states = [ac, ..._states.where((s) => s.icao24 != ac.icao24)];
        }),
      ),
      PassesScreen(
        passes: _passes,
        weatherService: _weather,
        onAddPass: _addPass,
        onDeletePass: _deletePass,
        onTrackCallsign: (cs) {
          final match = _states.where((s) => s.callsign?.toUpperCase().contains(cs.toUpperCase()) ?? false);
          if (match.isNotEmpty) {
            setState(() => _selectedAircraft = match.first);
            _ensureMeta(match.first.icao24);
          }
          setState(() => _tabIndex = 0);
        },
      ),
      Airports3DScreen(
        states: _states,
        weatherService: _weather,
        onRefresh: _fetchStates,
        onOpenRadar: (center, zoom) {
          setState(() {
            _center = center;
            _zoom = zoom;
            _activeBounds = bboxAroundPoint(center.latitude, center.longitude, 360);
            _tabIndex = 0;
          });
          _fetchStates();
        },
      ),
      TrainsScreen(weatherService: _weather),
      DexScreen(
        spottedTypes: _spottedTypes,
        spottedRegCount: _spottedRegs.length,
        onTrackType: (typeCode) {
          final upper = typeCode.toUpperCase();
          final match = _states.where((s) {
            final metaType = _metaByIcao[s.icao24.toLowerCase()]?.typeCode?.toUpperCase();
            return (s.typeCode?.toUpperCase() == upper) || (metaType == upper);
          });
          setState(() {
            if (match.isNotEmpty) {
              _selectedAircraft = match.first;
              if (match.first.latitude != null && match.first.longitude != null) {
                _center = LatLng(match.first.latitude!, match.first.longitude!);
                _zoom = 8;
              }
            }
            _tabIndex = 0;
          });
          if (match.isNotEmpty) {
            _ensureMeta(match.first.icao24, callsignHint: match.first.callsign);
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('No $upper live in the current radar sector yet — pan or refresh Radar.'),
                duration: const Duration(seconds: 3),
              ),
            );
          }
        },
      ),
      SpotterScreen(
        states: _states,
        referencePoint: _userLocation ?? _center,
        highlightedIcao: _selectedAircraft?.icao24,
        metaByIcao: _metaByIcao,
        onRefresh: _fetchStates,
        onTrackOnRadar: (ac) {
          setState(() {
            _selectedAircraft = ac;
            if (ac.latitude != null && ac.longitude != null) {
              _center = LatLng(ac.latitude!, ac.longitude!);
              _zoom = 9;
            }
            _tabIndex = 0;
          });
          _ensureMeta(ac.icao24, callsignHint: ac.callsign);
        },
      ),
      OfflineScreen(
        items: _offlineItems,
        onDelete: _deleteOfflineFlight,
        onOpenRadar: () => setState(() => _tabIndex = 0),
      ),
    ];

    const railDestinations = [
      (Icons.radar_outlined, Icons.radar, 'Radar'),
      (Icons.confirmation_number_outlined, Icons.confirmation_number, 'Passes'),
      (Icons.view_in_ar_outlined, Icons.view_in_ar, '3D'),
      (Icons.train_outlined, Icons.train, 'Trains'),
      (Icons.menu_book_outlined, Icons.menu_book, 'Dex'),
      (Icons.visibility_outlined, Icons.visibility, 'Spotter'),
      (Icons.cloud_off_outlined, Icons.cloud_off, 'Offline'),
    ];

    // Map 7 screens onto 5 compact mobile bottom bar slots (last slot opens More sheet)
    int mobileBarIndex = 4;
    if (_tabIndex == 0) {
      mobileBarIndex = 0;
    } else if (_tabIndex == 1) {
      mobileBarIndex = 1;
    } else if (_tabIndex == 2) {
      mobileBarIndex = 2;
    } else if (_tabIndex == 4) {
      mobileBarIndex = 3;
    }

    return Scaffold(
      body: SafeArea(
        child: isWide
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: _tabIndex,
                    onDestinationSelected: (i) => setState(() => _tabIndex = i),
                    labelType: NavigationRailLabelType.all,
                    backgroundColor: Colors.white.withOpacity(0.95),
                    indicatorColor: TimeToGoColors.containerBlue,
                    leading: Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 16),
                      child: Column(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: TimeToGoColors.outline),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.asset(
                              'assets/logo.png',
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const ColoredBox(
                                color: TimeToGoColors.royalBlue,
                                child: Icon(Icons.flight_takeoff, color: Colors.white),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          const Text('TimeToGo', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: TimeToGoColors.deepNavy)),
                        ],
                      ),
                    ),
                    destinations: railDestinations
                        .map(
                          (d) => NavigationRailDestination(
                            icon: Icon(d.$1),
                            selectedIcon: Icon(d.$2, color: TimeToGoColors.royalBlue),
                            label: Text(d.$3),
                          ),
                        )
                        .toList(),
                  ),
                  const VerticalDivider(width: 1, thickness: 1, color: TimeToGoColors.outline),
                  Expanded(child: screens[_tabIndex]),
                ],
              )
            : screens[_tabIndex],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: mobileBarIndex,
              onDestinationSelected: (i) {
                switch (i) {
                  case 0:
                    setState(() => _tabIndex = 0);
                    break;
                  case 1:
                    setState(() => _tabIndex = 1);
                    break;
                  case 2:
                    setState(() => _tabIndex = 2);
                    break;
                  case 3:
                    setState(() => _tabIndex = 4);
                    break;
                  case 4:
                    _openMobileMoreSheet();
                    break;
                }
              },
              backgroundColor: TimeToGoColors.pureWhite,
              indicatorColor: TimeToGoColors.containerBlue,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.radar_outlined),
                  selectedIcon: Icon(Icons.radar, color: TimeToGoColors.royalBlue),
                  label: 'Radar',
                ),
                NavigationDestination(
                  icon: Icon(Icons.confirmation_number_outlined),
                  selectedIcon: Icon(Icons.confirmation_number, color: TimeToGoColors.royalBlue),
                  label: 'Passes',
                ),
                NavigationDestination(
                  icon: Icon(Icons.view_in_ar_outlined),
                  selectedIcon: Icon(Icons.view_in_ar, color: TimeToGoColors.royalBlue),
                  label: '3D',
                ),
                NavigationDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  selectedIcon: Icon(Icons.menu_book, color: TimeToGoColors.royalBlue),
                  label: 'Dex',
                ),
                NavigationDestination(
                  icon: Icon(Icons.apps_outlined),
                  selectedIcon: Icon(Icons.apps, color: TimeToGoColors.royalBlue),
                  label: 'More',
                ),
              ],
            ),
    );
  }
}
