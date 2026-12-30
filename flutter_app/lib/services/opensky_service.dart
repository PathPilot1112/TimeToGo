import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class StatesResult {
  final int time;
  final List<AircraftState> states;
  final int? remainingCredits;
  final String authMode;

  const StatesResult({
    required this.time,
    required this.states,
    this.remainingCredits,
    required this.authMode,
  });
}

class OpenSkyService {
  static const String _apiBase = 'https://opensky-network.org/api';
  static const String _tokenUrl =
      'https://auth.opensky-network.org/auth/realms/opensky-network/protocol/openid-connect/token';

  // Credentials supplied safely at build/run time via --dart-define or --dart-define-from-file=credentials.json
  static const String _envClientId = String.fromEnvironment('OPENSKY_CLIENT_ID');
  static const String _envClientSecret = String.fromEnvironment('OPENSKY_CLIENT_SECRET');
  static const String _jsonClientId = String.fromEnvironment('clientId');
  static const String _jsonClientSecret = String.fromEnvironment('clientSecret');

  static String get _clientId => _envClientId.isNotEmpty ? _envClientId : _jsonClientId;
  static String get _clientSecret => _envClientSecret.isNotEmpty ? _envClientSecret : _jsonClientSecret;

  String? _accessToken;
  DateTime? _tokenExpiry;
  DateTime? _tokenBackoffUntil;
  int? lastRemainingCredits;

  bool get hasCredentials => _clientId.isNotEmpty && _clientSecret.isNotEmpty;
  String get authMode => _accessToken != null ? 'OAuth2' : 'Open';

  Future<String?> _getToken({bool forceRefresh = false}) async {
    if (!hasCredentials) return null;
    final now = DateTime.now();
    if (!forceRefresh && _accessToken != null && _tokenExpiry != null && now.isBefore(_tokenExpiry!)) {
      return _accessToken;
    }
    if (!forceRefresh && _tokenBackoffUntil != null && now.isBefore(_tokenBackoffUntil!)) {
      return null;
    }

    try {
      final resp = await http
          .post(
            Uri.parse(_tokenUrl),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: {
              'grant_type': 'client_credentials',
              'client_id': _clientId,
              'client_secret': _clientSecret,
            },
          )
          .timeout(const Duration(seconds: 6));

      if (resp.statusCode != 200) {
        _tokenBackoffUntil = now.add(const Duration(seconds: 60));
        return null;
      }

      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final token = json['access_token'] as String?;
      final expiresIn = (json['expires_in'] as num?)?.toInt() ?? 1800;
      if (token == null || token.isEmpty) return null;

      _accessToken = token;
      _tokenExpiry = now.add(Duration(seconds: expiresIn > 180 ? expiresIn - 120 : 60));
      _tokenBackoffUntil = null;
      return token;
    } catch (_) {
      _tokenBackoffUntil = now.add(const Duration(seconds: 60));
      return null;
    }
  }

  Future<http.Response> _authedGet(Uri uri) async {
    String? token = await _getToken();
    Map<String, String> headers = {'Accept': 'application/json'};
    if (token != null) headers['Authorization'] = 'Bearer $token';

    var resp = await http.get(uri, headers: headers).timeout(const Duration(seconds: 10));
    if (resp.statusCode == 401 && token != null) {
      token = await _getToken(forceRefresh: true);
      if (token != null) {
        resp = await http
            .get(uri, headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'})
            .timeout(const Duration(seconds: 10));
      }
    }

    final remHeader = resp.headers['x-rate-limit-remaining'];
    if (remHeader != null) {
      lastRemainingCredits = int.tryParse(remHeader);
    }
    return resp;
  }

  Future<List<AircraftState>> _fetchAdsbPoint(Uri uri) async {
    try {
      final resp = await http.get(uri, headers: {
        'Accept': 'application/json',
        'User-Agent': 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)',
      }).timeout(const Duration(seconds: 7));
      if (resp.statusCode != 200) return const [];
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final acList = (data['ac'] as List<dynamic>?) ?? const [];
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final out = <AircraftState>[];
      for (final raw in acList.whereType<Map<String, dynamic>>()) {
        final lat = (raw['lat'] as num?)?.toDouble();
        final lon = (raw['lon'] as num?)?.toDouble();
        final hex = (raw['hex'] as String? ?? '').trim().toLowerCase();
        if (lat == null || lon == null || hex.isEmpty) continue;
        final altRaw = raw['alt_baro'];
        final onGround = altRaw == 'ground';
        final baroAlt = altRaw is num ? altRaw.toDouble() * 0.3048 : null;
        final geomAlt = (raw['alt_geom'] as num?)?.toDouble();
        final gs = (raw['gs'] as num?)?.toDouble();
        final vRate = (raw['baro_rate'] as num?)?.toDouble();
        final flight = (raw['flight'] as String?)?.trim();
        final reg = (raw['r'] as String?)?.trim();
        final typeCode = (raw['t'] as String?)?.trim().toUpperCase();
        final ownOp = (raw['ownOp'] as String?)?.trim();
        out.add(AircraftState(
          icao24: hex,
          callsign: (flight != null && flight.isNotEmpty) ? flight : null,
          originCountry: (ownOp != null && ownOp.isNotEmpty) ? ownOp : 'ADS-B',
          timePosition: nowSec,
          lastContact: nowSec,
          longitude: lon,
          latitude: lat,
          baroAltitude: baroAlt,
          onGround: onGround,
          velocity: gs != null ? gs * 0.514444 : null,
          trueTrack: (raw['track'] as num?)?.toDouble(),
          verticalRate: vRate != null ? vRate / 196.85 : null,
          geoAltitude: geomAlt != null ? geomAlt * 0.3048 : null,
          squawk: raw['squawk'] as String?,
          spi: raw['spi'] == 1 || raw['spi'] == true,
          positionSource: 0,
          registration: (reg != null && reg.isNotEmpty) ? reg : null,
          typeCode: (typeCode != null && typeCode.isNotEmpty) ? typeCode : null,
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<List<AircraftState>> _fetchAdsbLol({GeoBounds? bounds, String? icao24}) async {
    try {
      if (icao24 != null && icao24.isNotEmpty) {
        return _fetchAdsbPoint(Uri.parse('https://api.adsb.lol/v2/hex/${icao24.toLowerCase()}'));
      }

      final uris = <Uri>[];
      if (bounds == null) {
        const globalHubs = [
          (40.6, -73.8),
          (33.9, -118.4),
          (51.4, -0.4),
          (49.0, 10.5),
          (25.2, 55.3),
          (28.5, 77.2),
          (13.0, 77.6),
          (1.35, 103.9),
          (35.6, 139.7),
          (-33.9, 151.1),
        ];
        for (final hub in globalHubs) {
          uris.add(Uri.parse('https://api.adsb.lol/v2/lat/${hub.$1}/lon/${hub.$2}/dist/250'));
        }
      } else {
        final latSpan = (bounds.lamax - bounds.lamin).abs();
        final lonSpan = (bounds.lomax - bounds.lomin).abs();
        final cols = lonSpan > 16 ? 3 : (lonSpan > 7 ? 2 : 1);
        final rows = latSpan > 14 ? 3 : (latSpan > 7 ? 2 : 1);
        if (cols == 1 && rows == 1) {
          final midLat = (bounds.lamin + bounds.lamax) / 2.0;
          final midLon = (bounds.lomin + bounds.lomax) / 2.0;
          final spanDeg = latSpan > lonSpan ? latSpan : lonSpan;
          final radiusNm = (spanDeg * 42).round().clamp(80, 250);
          uris.add(Uri.parse(
            'https://api.adsb.lol/v2/lat/${midLat.toStringAsFixed(2)}/lon/${midLon.toStringAsFixed(2)}/dist/$radiusNm',
          ));
        } else {
          for (var r = 0; r < rows; r++) {
            for (var c = 0; c < cols; c++) {
              final ptLat = (bounds.lamin + ((r + 0.5) / rows) * latSpan).clamp(-85.0, 85.0);
              final ptLon = (bounds.lomin + ((c + 0.5) / cols) * lonSpan).clamp(-180.0, 180.0);
              uris.add(Uri.parse(
                'https://api.adsb.lol/v2/lat/${ptLat.toStringAsFixed(2)}/lon/${ptLon.toStringAsFixed(2)}/dist/250',
              ));
            }
          }
        }
      }

      final batches = await Future.wait(uris.map(_fetchAdsbPoint));
      final dedup = <String, AircraftState>{};
      for (final batch in batches) {
        for (final ac in batch) {
          if (bounds != null &&
              ac.latitude != null &&
              ac.longitude != null &&
              (ac.latitude! < bounds.lamin - 1.5 ||
                  ac.latitude! > bounds.lamax + 1.5 ||
                  ac.longitude! < bounds.lomin - 1.5 ||
                  ac.longitude! > bounds.lomax + 1.5)) {
            continue;
          }
          dedup[ac.icao24] = ac;
        }
      }
      return dedup.values.toList();
    } catch (_) {
      return const [];
    }
  }

  Future<StatesResult> fetchStates({GeoBounds? bounds, String? icao24}) async {
    final params = <String, String>{};
    if (icao24 != null && icao24.isNotEmpty) {
      params['icao24'] = icao24.toLowerCase();
    } else if (bounds != null) {
      params['lamin'] = bounds.lamin.toStringAsFixed(4);
      params['lomin'] = bounds.lomin.toStringAsFixed(4);
      params['lamax'] = bounds.lamax.toStringAsFixed(4);
      params['lomax'] = bounds.lomax.toStringAsFixed(4);
    }

    final uri = Uri.parse('$_apiBase/states/all').replace(queryParameters: params.isEmpty ? null : params);
    final results = await Future.wait([
      _authedGet(uri).then<http.Response?>((r) => r).catchError((_) => null),
      _fetchAdsbLol(bounds: bounds, icao24: icao24),
    ]);

    final openSkyResp = results[0] as http.Response?;
    final adsbList = results[1] as List<AircraftState>;
    final merged = <String, AircraftState>{};
    int serverTime = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    if (openSkyResp != null && openSkyResp.statusCode == 200) {
      final data = jsonDecode(openSkyResp.body) as Map<String, dynamic>;
      serverTime = (data['time'] as num?)?.toInt() ?? serverTime;
      final rawStates = (data['states'] as List<dynamic>?) ?? const [];
      for (final row in rawStates.whereType<List<dynamic>>()) {
        final s = AircraftState.fromVector(row);
        if (s.latitude != null && s.longitude != null && s.icao24.isNotEmpty) {
          merged[s.icao24] = s;
        }
      }
    }

    for (final a in adsbList) {
      final existing = merged[a.icao24];
      if (existing != null) {
        merged[a.icao24] = AircraftState(
          icao24: existing.icao24,
          callsign: a.callsign ?? existing.callsign,
          originCountry: existing.originCountry != 'Unknown' ? existing.originCountry : a.originCountry,
          timePosition: a.timePosition ?? existing.timePosition,
          lastContact: a.lastContact > existing.lastContact ? a.lastContact : existing.lastContact,
          longitude: a.longitude ?? existing.longitude,
          latitude: a.latitude ?? existing.latitude,
          baroAltitude: a.baroAltitude ?? existing.baroAltitude,
          onGround: a.onGround,
          velocity: a.velocity ?? existing.velocity,
          trueTrack: a.trueTrack ?? existing.trueTrack,
          verticalRate: a.verticalRate ?? existing.verticalRate,
          geoAltitude: a.geoAltitude ?? existing.geoAltitude,
          squawk: a.squawk ?? existing.squawk,
          spi: a.spi,
          positionSource: existing.positionSource,
          registration: a.registration ?? existing.registration,
          typeCode: a.typeCode ?? existing.typeCode,
        );
      } else {
        merged[a.icao24] = a;
      }
    }

    if (merged.isEmpty) {
      if (openSkyResp?.statusCode == 429) {
        throw Exception('OpenSky API credit limit reached. Please wait a moment.');
      }
      throw Exception('Unable to fetch live ADS-B traffic right now.');
    }

    final parsed = merged.values.toList()
      ..sort((a, b) {
        if (bounds != null) {
          final aIn = a.latitude != null &&
              a.longitude != null &&
              a.latitude! >= bounds.lamin &&
              a.latitude! <= bounds.lamax &&
              a.longitude! >= bounds.lomin &&
              a.longitude! <= bounds.lomax;
          final bIn = b.latitude != null &&
              b.longitude != null &&
              b.latitude! >= bounds.lamin &&
              b.latitude! <= bounds.lamax &&
              b.longitude! >= bounds.lomin &&
              b.longitude! <= bounds.lomax;
          if (aIn != bIn) return aIn ? -1 : 1;
        }
        final g = (a.onGround ? 1 : 0) - (b.onGround ? 1 : 0);
        if (g != 0) return g;
        return (b.baroAltitude ?? 0).compareTo(a.baroAltitude ?? 0);
      });

    final capped = parsed.length > 3500 ? parsed.sublist(0, 3500) : parsed;
    return StatesResult(
      time: serverTime,
      states: capped,
      remainingCredits: lastRemainingCredits,
      authMode: authMode,
    );
  }

  Future<List<TrackWaypoint>> fetchTrack(String icao24, {int time = 0}) async {
    final uri = Uri.parse('$_apiBase/tracks/all').replace(queryParameters: {
      'icao24': icao24.toLowerCase(),
      'time': '$time',
    });
    final resp = await _authedGet(uri);
    if (resp.statusCode != 200) return const [];
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final path = (data['path'] as List<dynamic>?) ?? const [];
    return path
        .whereType<List<dynamic>>()
        .where((p) => p.length >= 3 && p[1] is num && p[2] is num)
        .map(TrackWaypoint.fromVector)
        .toList();
  }

  Future<List<OpenSkyFlight>> fetchAircraftFlights(String icao24) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final begin = now - 172800; // Past 2 days
    final uri = Uri.parse('$_apiBase/flights/aircraft').replace(queryParameters: {
      'icao24': icao24.toLowerCase(),
      'begin': '$begin',
      'end': '$now',
    });
    final resp = await _authedGet(uri);
    if (resp.statusCode != 200) return const [];
    final list = jsonDecode(resp.body) as List<dynamic>;
    final flights = list
        .whereType<Map<String, dynamic>>()
        .map(OpenSkyFlight.fromJson)
        .toList();
    flights.sort((a, b) => b.firstSeen.compareTo(a.firstSeen));
    return flights.take(8).toList();
  }

  Future<List<OpenSkyFlight>> fetchAirportFlights({
    required String airportIcao,
    required bool arrivals,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final ep = arrivals ? 'arrival' : 'departure';

    Future<List<OpenSkyFlight>> queryWindow(int begin, int end) async {
      final uri = Uri.parse('$_apiBase/flights/$ep').replace(queryParameters: {
        'airport': airportIcao.toUpperCase(),
        'begin': '$begin',
        'end': '$end',
      });
      final resp = await _authedGet(uri);
      if (resp.statusCode != 200) return const [];
      final list = jsonDecode(resp.body) as List<dynamic>;
      final flights = list
          .whereType<Map<String, dynamic>>()
          .map(OpenSkyFlight.fromJson)
          .toList();
      flights.sort((a, b) => arrivals
          ? b.lastSeen.compareTo(a.lastSeen)
          : b.firstSeen.compareTo(a.firstSeen));
      return flights.take(30).toList();
    }

    // Try recent 12h window first for live schedules, then fall back to the overnight batch window
    final recent = await queryWindow(now - 3600 * 12, now);
    if (recent.isNotEmpty) return recent;
    return queryWindow(now - 3600 * 30, now - 3600 * 6);
  }
}
