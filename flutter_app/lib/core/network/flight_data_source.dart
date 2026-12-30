import '../../models/globe_aircraft.dart';

/// Phase 1 architectural contract separating networking from rendering & UI.
///
/// Phase 1 runs purely against deterministic local test data (no external API
/// calls yet). In Phase 2, concrete implementations will wrap:
///   - OpenSky Network (primary, OAuth2 + rate-limit header awareness)
///   - Flightradar24 (backup 1)
///   - ADS-B.lol / adsb.fi / adsb.one (backups 2–4)
/// backed by Dio, request throttling, backend caching, and spatial bounds.
abstract class FlightDataSource {
  String get sourceName;
  bool get isLive;

  Future<List<GlobeAircraft>> fetchAircraft({
    double? minLat,
    double? maxLat,
    double? minLon,
    double? maxLon,
  });
}
