import '../../core/network/flight_data_source.dart';
import '../../models/globe_aircraft.dart';
import '../../models/models.dart';
import '../../services/aircraft_lookup_service.dart';
import '../../services/opensky_service.dart';
import '../../utils/aircraft_shapes.dart';
import '../../utils/geo_utils.dart';

class LiveGlobeBatch {
  final List<GlobeAircraft> aircraft;
  final String provider;
  final bool failoverUsed;
  final DateTime fetchedAt;

  const LiveGlobeBatch({
    required this.aircraft,
    required this.provider,
    required this.failoverUsed,
    required this.fetchedAt,
  });
}

/// Real live flights repository linking the 3D Earth Globe to the app's
/// multi-provider failover pipeline (OpenSky -> Flightradar24 -> ADSB.lol -> adsb.fi -> adsb.one).
class LiveFlightsRepository implements FlightDataSource {
  final OpenSkyService openSky;
  final AircraftLookupService lookupService;

  String _lastProvider = 'opensky';

  LiveFlightsRepository({
    required this.openSky,
    required this.lookupService,
  });

  @override
  String get sourceName => 'Live Multi-Provider ADS-B ($_lastProvider)';

  @override
  bool get isLive => true;

  @override
  Future<List<GlobeAircraft>> fetchAircraft({
    double? minLat,
    double? maxLat,
    double? minLon,
    double? maxLon,
  }) async {
    GeoBounds? bounds;
    if (minLat != null && maxLat != null && minLon != null && maxLon != null) {
      bounds = GeoBounds(lamin: minLat, lomin: minLon, lamax: maxLat, lomax: maxLon);
    }
    final batch = await fetchGlobalLive(bounds: bounds);
    return batch.aircraft;
  }

  /// Fetches live aircraft worldwide (bounds == null) or for a focused region.
  Future<LiveGlobeBatch> fetchGlobalLive({
    GeoBounds? bounds,
    Map<String, AircraftMeta> metaByIcao = const {},
    int? maxHubs = 20,
  }) async {
    final res = await openSky.fetchStates(bounds: bounds, maxHubs: maxHubs);
    _lastProvider = res.activeProvider;
    final list = <GlobeAircraft>[];
    for (final s in res.states) {
      if (s.latitude == null || s.longitude == null) continue;
      final meta = metaByIcao[s.icao24.toLowerCase()];
      list.add(
        GlobeAircraft.fromLiveState(
          s,
          meta: meta,
          provider: res.activeProvider,
        ),
      );
    }
    return LiveGlobeBatch(
      aircraft: list,
      provider: res.activeProvider,
      failoverUsed: res.failoverUsed,
      fetchedAt: DateTime.now(),
    );
  }

  /// Fetches a real regional ADS-B snapshot centered on the camera coordinates.
  Future<LiveGlobeBatch> fetchAroundPoint({
    required double lat,
    required double lon,
    double radiusKm = 650,
    Map<String, AircraftMeta> metaByIcao = const {},
  }) async {
    final bounds = bboxAroundPoint(lat, lon, radiusKm);
    return fetchGlobalLive(bounds: bounds, metaByIcao: metaByIcao);
  }

  /// Enriches a tapped live flight with real aircraft metadata and origin -> destination route.
  Future<({AircraftMeta? meta, FlightRouteInfo? route})> enrichFlight(
    String icao24,
    String? callsign,
  ) async {
    final cleanCs = callsign?.trim() ?? '';
    final results = await Future.wait([
      lookupService.lookup(icao24).catchError((_) => null),
      cleanCs.isNotEmpty
          ? lookupService.fetchRoute(cleanCs).catchError((_) => null)
          : Future<FlightRouteInfo?>.value(null),
    ]);
    return (
      meta: results[0] as AircraftMeta?,
      route: results[1] as FlightRouteInfo?,
    );
  }
}
