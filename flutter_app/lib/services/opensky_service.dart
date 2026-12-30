import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import '../models/models.dart';

class ProviderHealthStatus {
  final String id;
  final String name;
  final String role;
  final bool configured;
  final String state; // healthy | rate_limited | cooldown | unavailable | not_configured | standby
  final int? lastStatus;
  final int? lastLatencyMs;
  final DateTime? lastCheckedAt;
  final DateTime? cooldownUntil;
  final String? lastError;
  final int? remaining;

  const ProviderHealthStatus({
    required this.id,
    required this.name,
    required this.role,
    required this.configured,
    required this.state,
    this.lastStatus,
    this.lastLatencyMs,
    this.lastCheckedAt,
    this.cooldownUntil,
    this.lastError,
    this.remaining,
  });

  bool get isCoolingDown => cooldownUntil != null && DateTime.now().isBefore(cooldownUntil!);
}

class ProvidersHealthSnapshot {
  final String? activeProvider;
  final bool failoverActive;
  final String? lastSwitchReason;
  final DateTime checkedAt;
  final List<ProviderHealthStatus> providers;

  const ProvidersHealthSnapshot({
    required this.activeProvider,
    required this.failoverActive,
    this.lastSwitchReason,
    required this.checkedAt,
    required this.providers,
  });
}

class StatesResult {
  final int time;
  final List<AircraftState> states;
  final int? remainingCredits;
  final String authMode;
  final String activeProvider;
  final bool failoverUsed;

  const StatesResult({
    required this.time,
    required this.states,
    this.remainingCredits,
    required this.authMode,
    this.activeProvider = 'opensky',
    this.failoverUsed = false,
  });
}

class _MutableProviderHealth {
  final String id;
  final String name;
  final String role;
  String state;
  int? lastStatus;
  int? lastLatencyMs;
  DateTime? lastCheckedAt;
  DateTime? cooldownUntil;
  String? lastError;
  int? remaining;
  int consecutiveFailures = 0;

  _MutableProviderHealth({
    required this.id,
    required this.name,
    required this.role,
    this.state = 'standby',
  });
}

class OpenSkyService {
  static const String _apiBase = 'https://opensky-network.org/api';
  static const String _tokenUrl =
      'https://auth.opensky-network.org/auth/realms/opensky-network/protocol/openid-connect/token';
  static const String _userAgent = 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)';

  // Credentials supplied safely at build/run time via --dart-define or --dart-define-from-file=credentials.json
  static const String _envClientId = String.fromEnvironment('OPENSKY_CLIENT_ID');
  static const String _envClientSecret = String.fromEnvironment('OPENSKY_CLIENT_SECRET');
  static const String _jsonClientId = String.fromEnvironment('clientId');
  static const String _jsonClientSecret = String.fromEnvironment('clientSecret');
  static const String _fr24ApiKey = String.fromEnvironment('FLIGHTRADAR24_API_KEY');

  static String get _clientId => _envClientId.isNotEmpty ? _envClientId : _jsonClientId;
  static String get _clientSecret => _envClientSecret.isNotEmpty ? _envClientSecret : _jsonClientSecret;

  static const List<String> _priorityOrder = [
    'opensky',
    'flightradar24',
    'adsb.lol',
    'adsb.fi',
    'adsb.one',
  ];

  final Map<String, _MutableProviderHealth> _health = {
    'opensky': _MutableProviderHealth(id: 'opensky', name: 'OpenSky Network', role: 'primary'),
    'flightradar24': _MutableProviderHealth(
      id: 'flightradar24',
      name: 'Flightradar24',
      role: 'backup_1',
      state: 'standby',
    ),
    'adsb.lol': _MutableProviderHealth(id: 'adsb.lol', name: 'ADSB.lol (v2)', role: 'backup_2'),
    'adsb.fi': _MutableProviderHealth(id: 'adsb.fi', name: 'adsb.fi OpenData (v3)', role: 'backup_3'),
    'adsb.one': _MutableProviderHealth(id: 'adsb.one', name: 'adsb.one (v2)', role: 'backup_4'),
  };

  String? _accessToken;
  DateTime? _tokenExpiry;
  DateTime? _tokenBackoffUntil;
  DateTime? _lastProbeAt;
  int? lastRemainingCredits;
  String activeProvider = 'opensky';
  String? lastSwitchReason;

  bool get hasCredentials => _clientId.isNotEmpty && _clientSecret.isNotEmpty;
  bool get hasFlightradarKey => _fr24ApiKey.isNotEmpty;
  String get authMode => _accessToken != null ? 'OAuth2' : 'Open';

  bool _isConfigured(String id) {
    return true;
  }

  bool _isInCooldown(String id) {
    final p = _health[id];
    if (p == null || p.cooldownUntil == null) return false;
    return DateTime.now().isBefore(p.cooldownUntil!);
  }

  void _recordSuccess(String id, {int status = 200, int? latencyMs, int? remaining, bool setActive = false}) {
    final p = _health[id];
    if (p == null) return;
    p.state = 'healthy';
    p.lastStatus = status;
    p.lastLatencyMs = latencyMs ?? p.lastLatencyMs;
    p.lastCheckedAt = DateTime.now();
    p.cooldownUntil = null;
    p.lastError = null;
    p.consecutiveFailures = 0;
    if (remaining != null) p.remaining = remaining;
    if (setActive && activeProvider != id) {
      activeProvider = id;
      lastSwitchReason = id == 'opensky' ? 'Primary OpenSky recovered' : 'Switched to ${p.name}';
    }
  }

  void _recordFailure(
    String id, {
    int? status,
    int? latencyMs,
    int? remaining,
    int? retryAfterSec,
    required String error,
  }) {
    final p = _health[id];
    if (p == null) return;
    final now = DateTime.now();
    p.consecutiveFailures += 1;
    p.lastCheckedAt = now;
    p.lastStatus = status;
    p.lastLatencyMs = latencyMs ?? p.lastLatencyMs;
    p.lastError = error;
    if (remaining != null) p.remaining = remaining;

    if (status == 429) {
      final waitSec = (retryAfterSec ?? 60).clamp(15, 300);
      p.cooldownUntil = now.add(Duration(seconds: waitSec));
      p.state = 'rate_limited';
    } else if (status == 401 || status == 403) {
      p.cooldownUntil = now.add(const Duration(seconds: 120));
      p.state = 'unavailable';
    } else {
      final shift = (p.consecutiveFailures - 1).clamp(0, 3);
      final waitSec = (30 * (1 << shift)).clamp(30, 300);
      p.cooldownUntil = now.add(Duration(seconds: waitSec));
      p.state = p.consecutiveFailures >= 2 ? 'unavailable' : 'cooldown';
    }
  }

  int? _parseRetryAfter(Map<String, String> headers) {
    final osRaw = headers['x-rate-limit-retry-after-seconds'];
    if (osRaw != null) {
      final n = int.tryParse(osRaw);
      if (n != null && n > 0) return n.clamp(15, 300);
    }
    final stdRaw = headers['retry-after'];
    if (stdRaw != null) {
      final n = int.tryParse(stdRaw);
      if (n != null && n > 0) return n.clamp(15, 300);
    }
    return null;
  }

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
    final headers = <String, String>{'Accept': 'application/json'};
    if (token != null) headers['Authorization'] = 'Bearer $token';

    final started = DateTime.now();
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

    final latency = DateTime.now().difference(started).inMilliseconds;
    if (resp.statusCode == 429) {
      _recordFailure(
        'opensky',
        status: 429,
        latencyMs: latency,
        remaining: lastRemainingCredits,
        retryAfterSec: _parseRetryAfter(resp.headers),
        error: 'Rate limit reached (HTTP 429)',
      );
    } else if (resp.statusCode >= 500 || resp.statusCode == 401 || resp.statusCode == 403) {
      _recordFailure(
        'opensky',
        status: resp.statusCode,
        latencyMs: latency,
        remaining: lastRemainingCredits,
        error: 'HTTP ${resp.statusCode}',
      );
    }
    return resp;
  }

  List<AircraftState> _mapAdsbV2List(List<dynamic> acList) {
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
  }

  Future<List<AircraftState>> _fetchFlightradar24({GeoBounds? bounds, String? icao24}) async {
    final started = DateTime.now();

    // Official Flightradar24 API when FLIGHTRADAR24_API_KEY is configured
    if (hasFlightradarKey) {
      final params = <String, String>{'limit': '200'};
      if (icao24 != null && icao24.isNotEmpty) {
        params['hex'] = icao24.toUpperCase();
      }
      final queryZones = <String>[];
      if (bounds != null) {
        queryZones.add(
            '${bounds.lamax.toStringAsFixed(3)},${bounds.lamin.toStringAsFixed(3)},${bounds.lomin.toStringAsFixed(3)},${bounds.lomax.toStringAsFixed(3)}');
      } else {
        // Cover all inhabited continents evenly when bounds == null
        queryZones.addAll(const [
          '60.0,15.0,-135.0,-85.0', // North America West & Central
          '60.0,15.0,-85.0,-45.0',  // North America East & Atlantic
          '15.0,-55.0,-85.0,-30.0', // South America
          '68.0,34.0,-15.0,42.0',   // Europe
          '36.0,-36.0,-20.0,52.0',  // Africa
          '42.0,4.0,35.0,96.0',     // West & South Asia
          '54.0,-8.0,95.0,150.0',   // East & SE Asia
          '0.0,-48.0,110.0,180.0',  // Oceania & Pacific
        ]);
      }

      try {
        final zoneBatches = await Future.wait(queryZones.map((zb) async {
          final p = Map<String, String>.from(params)..['bounds'] = zb;
          final uri = Uri.parse('https://fr24api.flightradar24.com/api/live/flight-positions/full')
              .replace(queryParameters: p);
          final resp = await http.get(uri, headers: {
            'Accept': 'application/json',
            'Accept-Version': 'v1',
            'Authorization': 'Bearer $_fr24ApiKey',
            'User-Agent': _userAgent,
          }).timeout(const Duration(seconds: 7));
          if (resp.statusCode != 200) return const <AircraftState>[];
          final body = jsonDecode(resp.body) as Map<String, dynamic>;
          final rows = (body['data'] as List<dynamic>?) ?? const [];
          final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
          final out = <AircraftState>[];
          for (final r in rows.whereType<Map<String, dynamic>>()) {
            final lat = (r['lat'] as num?)?.toDouble();
            final lon = (r['lon'] as num?)?.toDouble();
            final hexRaw = (r['hex'] as String? ?? '').trim().toLowerCase();
            final fr24Id = (r['fr24_id'] as String? ?? '').trim().toLowerCase();
            final hex = hexRaw.length == 6 ? hexRaw : fr24Id;
            if (lat == null || lon == null || hex.isEmpty) continue;
            final altFt = (r['alt'] as num?)?.toDouble();
            final gsKn = (r['gspeed'] as num?)?.toDouble();
            final vsFpm = (r['vspeed'] as num?)?.toDouble();
            final cs = (r['callsign'] as String?)?.trim();
            final reg = (r['reg'] as String?)?.trim();
            final typeCode = (r['type'] as String?)?.trim().toUpperCase();
            final op = ((r['operating_as'] ?? r['painted_as']) as String?)?.trim();
            out.add(AircraftState(
              icao24: hex,
              callsign: (cs != null && cs.isNotEmpty) ? cs : null,
              originCountry: (op != null && op.isNotEmpty) ? op : 'FR24',
              timePosition: nowSec,
              lastContact: nowSec,
              longitude: lon,
              latitude: lat,
              baroAltitude: altFt != null ? altFt * 0.3048 : null,
              onGround: altFt != null && altFt <= 0 && (gsKn == null || gsKn < 45),
              velocity: gsKn != null ? gsKn * 0.514444 : null,
              trueTrack: (r['track'] as num?)?.toDouble(),
              verticalRate: vsFpm != null ? vsFpm / 196.85 : null,
              geoAltitude: altFt != null ? altFt * 0.3048 : null,
              squawk: r['squawk'] as String?,
              spi: false,
              positionSource: 0,
              registration: (reg != null && reg.isNotEmpty) ? reg : null,
              typeCode: (typeCode != null && typeCode.isNotEmpty) ? typeCode : null,
            ));
          }
          return out;
        }));
        final mergedApi = <String, AircraftState>{};
        for (final batch in zoneBatches) {
          for (final ac in batch) {
            mergedApi[ac.icao24] = ac;
          }
        }
        if (mergedApi.isNotEmpty) {
          _recordSuccess('flightradar24',
              status: 200, latencyMs: DateTime.now().difference(started).inMilliseconds);
          return mergedApi.values.toList();
        }
      } catch (_) {
        // Fall through to FR24 live zone feed below
      }
    }

    // Keyless Flightradar24 live zone feed fallback — query all continents when bounds == null
    final feedZones = <String>[];
    if (bounds != null) {
      feedZones.add(
          '${bounds.lamax.toStringAsFixed(3)},${bounds.lamin.toStringAsFixed(3)},${bounds.lomin.toStringAsFixed(3)},${bounds.lomax.toStringAsFixed(3)}');
    } else {
      feedZones.addAll(const [
        '60.0,15.0,-135.0,-85.0', // North America West & Central
        '60.0,15.0,-85.0,-45.0',  // North America East & Atlantic
        '15.0,-55.0,-85.0,-30.0', // South America
        '68.0,34.0,-15.0,42.0',   // Europe
        '36.0,-36.0,-20.0,52.0',  // Africa
        '42.0,4.0,35.0,96.0',     // West & South Asia
        '54.0,-8.0,95.0,150.0',   // East & SE Asia
        '0.0,-48.0,110.0,180.0',  // Oceania & Pacific
      ]);
    }
    try {
      var anyOk = false;
      var lastStatus = 0;
      String? retryAfter;
      final dedup = <String, AircraftState>{};
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      final responses = await Future.wait(feedZones.map((fb) async {
        final feedUri = Uri.parse(
          'https://data-cloud.flightradar24.com/zones/fcgi/feed.js?bounds=${Uri.encodeComponent(fb)}&faa=1&satellite=1&mlat=1&flarm=1&adsb=1&gnd=1&air=1&vehicles=0&estimated=1&maxage=14400&gliders=0&stats=0',
        );
        try {
          return await http.get(feedUri, headers: {
            'Accept': 'application/json',
            'User-Agent': 'Mozilla/5.0 (compatible; TimeToGo/1.0)',
          }).timeout(const Duration(seconds: 7));
        } catch (_) {
          return null;
        }
      }));

      for (final resp in responses) {
        if (resp == null) continue;
        lastStatus = resp.statusCode;
        if (resp.statusCode != 200) {
          retryAfter ??= _parseRetryAfter(resp.headers);
          continue;
        }
        anyOk = true;
        final body = jsonDecode(resp.body) as Map<String, dynamic>;
        for (final entry in body.entries) {
          final v = entry.value;
          if (entry.key.length < 6 || v is! List || v.length < 16) continue;
          final hex = (v[0] as String? ?? '').trim().toLowerCase();
          final lat = (v[1] as num?)?.toDouble();
          final lon = (v[2] as num?)?.toDouble();
          if (hex.isEmpty || lat == null || lon == null) continue;
          if (icao24 != null && icao24.isNotEmpty && hex != icao24.toLowerCase()) continue;
          final altFt = (v[4] as num?)?.toDouble();
          final gsKn = (v[5] as num?)?.toDouble();
          final sqk = (v[6] as String?)?.trim();
          final typeCode = (v[8] as String?)?.trim().toUpperCase();
          final reg = (v[9] as String?)?.trim();
          final tsSec = (v[10] as num?)?.toInt() ?? nowSec;
          final onGround = v[14] == 1 || v[14] == true;
          final vsFpm = (v[15] as num?)?.toDouble();
          final cs = (v[16] as String?)?.trim();
          final airline = v.length > 18 ? (v[18] as String?)?.trim().toUpperCase() : null;
          dedup[hex] = AircraftState(
            icao24: hex,
            callsign: (cs != null && cs.isNotEmpty) ? cs : null,
            originCountry: (airline != null && airline.isNotEmpty) ? airline : 'FR24',
            timePosition: tsSec,
            lastContact: tsSec,
            longitude: lon,
            latitude: lat,
            baroAltitude: onGround ? 0 : (altFt != null ? altFt * 0.3048 : null),
            onGround: onGround,
            velocity: gsKn != null ? gsKn * 0.514444 : null,
            trueTrack: (v[3] as num?)?.toDouble(),
            verticalRate: vsFpm != null ? vsFpm / 196.85 : null,
            geoAltitude: altFt != null ? altFt * 0.3048 : null,
            squawk: (sqk != null && sqk.isNotEmpty) ? sqk : null,
            spi: false,
            positionSource: 0,
            registration: (reg != null && reg.isNotEmpty) ? reg : null,
            typeCode: (typeCode != null && typeCode.isNotEmpty) ? typeCode : null,
          );
        }
      }

      final latency = DateTime.now().difference(started).inMilliseconds;
      if (!anyOk) {
        _recordFailure(
          'flightradar24',
          status: lastStatus == 0 ? null : lastStatus,
          latencyMs: latency,
          retryAfterSec: retryAfter,
          error: lastStatus == 429
              ? 'Rate limit reached (HTTP 429)'
              : (lastStatus > 0 ? 'HTTP $lastStatus' : 'Request failed or timed out'),
        );
        return const [];
      }
      _recordSuccess('flightradar24', status: 200, latencyMs: latency);
      return dedup.values.toList();
    } catch (_) {
      _recordFailure(
        'flightradar24',
        latencyMs: DateTime.now().difference(started).inMilliseconds,
        error: 'Request failed or timed out',
      );
      return const [];
    }
  }

  Future<List<AircraftState>> _fetchAdsbPoint(Uri uri) async {
    final resp = await http.get(uri, headers: {
      'Accept': 'application/json',
      'User-Agent': _userAgent,
    }).timeout(const Duration(seconds: 7));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final acList = (data['ac'] as List<dynamic>?) ?? const [];
    return _mapAdsbV2List(acList);
  }

  Future<List<AircraftState>> _fetchAdsbFamily(
    String id, {
    GeoBounds? bounds,
    String? icao24,
    int? maxHubs,
  }) async {
    Uri buildSpatialUri(double lat, double lon, int distNm) {
      final fLat = lat.toStringAsFixed(2);
      final fLon = lon.toStringAsFixed(2);
      if (id == 'adsb.lol') {
        return Uri.parse('https://api.adsb.lol/v2/lat/$fLat/lon/$fLon/dist/$distNm');
      }
      if (id == 'adsb.fi') {
        return Uri.parse('https://opendata.adsb.fi/api/v3/lat/$fLat/lon/$fLon/dist/$distNm');
      }
      return Uri.parse('https://api.adsb.one/v2/point/$fLat/$fLon/$distNm');
    }

    Uri buildHexUri(String hex) {
      final h = hex.toLowerCase();
      if (id == 'adsb.lol') return Uri.parse('https://api.adsb.lol/v2/hex/$h');
      if (id == 'adsb.fi') return Uri.parse('https://opendata.adsb.fi/api/v2/hex/$h');
      return Uri.parse('https://api.adsb.one/v2/hex/$h');
    }

    final started = DateTime.now();
    try {
      if (icao24 != null && icao24.isNotEmpty) {
        final list = await _fetchAdsbPoint(buildHexUri(icao24));
        _recordSuccess(id, latencyMs: DateTime.now().difference(started).inMilliseconds);
        return list;
      }

      final uris = <Uri>[];
      if (bounds == null) {
        // Interleaved across ALL continents so small maxHubs still spans the whole globe
        const globalHubs = [
          (40.6, -73.8),   // NA East (New York)
          (51.4, -0.4),    // Europe West (London)
          (25.2, 55.3),    // Middle East (Dubai)
          (35.6, 139.7),   // East Asia (Tokyo)
          (-23.4, -46.5),  // South America (Sao Paulo)
          (-26.1, 28.2),   // Africa South (Johannesburg)
          (28.5, 77.2),    // South Asia (Delhi)
          (-33.9, 151.1),  // Oceania (Sydney)
          (33.9, -118.4),  // NA West (Los Angeles)
          (1.35, 103.9),   // SE Asia (Singapore)
          (41.9, -87.9),   // NA Central (Chicago)
          (49.0, 10.5),    // Europe Central (Frankfurt/Munich)
          (30.1, 31.4),    // Africa North (Cairo)
          (22.3, 113.9),   // East Asia South (Hong Kong)
          (4.7, -74.1),    // South America North (Bogota)
          (13.0, 77.6),    // South Asia South (Bengaluru)
          (40.4, -3.6),    // Europe South (Madrid)
          (9.0, 38.8),     // Africa East (Addis Ababa)
          (37.5, 126.4),   // East Asia North (Seoul)
          (32.9, -97.0),   // NA South-Central (Dallas)
        ];
        final limit = id == 'adsb.fi' ? math.min(maxHubs ?? 3, 4) : (maxHubs ?? globalHubs.length);
        for (final hub in globalHubs.take(limit)) {
          uris.add(buildSpatialUri(hub.$1, hub.$2, 250));
        }
      } else {
        final latSpan = (bounds.lamax - bounds.lamin).abs();
        final lonSpan = (bounds.lomax - bounds.lomin).abs();
        // Cap tiling to 2x2 (max 4 requests) so wide tablet viewports never stall with 9 concurrent calls
        final cols = id == 'adsb.fi' ? 1 : (lonSpan > 9 ? 2 : 1);
        final rows = id == 'adsb.fi' ? 1 : (latSpan > 9 ? 2 : 1);
        if (cols == 1 && rows == 1) {
          final midLat = (bounds.lamin + bounds.lamax) / 2.0;
          final midLon = (bounds.lomin + bounds.lomax) / 2.0;
          final spanDeg = latSpan > lonSpan ? latSpan : lonSpan;
          final radiusNm = (spanDeg * 42).round().clamp(80, 250);
          uris.add(buildSpatialUri(midLat, midLon, radiusNm));
        } else {
          for (var r = 0; r < rows; r++) {
            for (var c = 0; c < cols; c++) {
              final ptLat = (bounds.lamin + ((r + 0.5) / rows) * latSpan).clamp(-85.0, 85.0);
              final ptLon = (bounds.lomin + ((c + 0.5) / cols) * lonSpan).clamp(-180.0, 180.0);
              uris.add(buildSpatialUri(ptLat, ptLon, 230));
            }
          }
        }
      }

      var anyOk = false;
      String? lastErr;
      final dedup = <String, AircraftState>{};
      if (id == 'adsb.fi') {
        for (var i = 0; i < uris.length; i++) {
          if (i > 0) await Future<void>.delayed(const Duration(milliseconds: 1050));
          try {
            final batch = await _fetchAdsbPoint(uris[i]);
            anyOk = true;
            for (final ac in batch) {
              dedup[ac.icao24] = ac;
            }
          } catch (e) {
            lastErr = e.toString();
          }
        }
      } else {
        final batches = await Future.wait(uris.map((u) async {
          try {
            final res = await _fetchAdsbPoint(u);
            anyOk = true;
            return res;
          } catch (e) {
            lastErr = e.toString();
            return const <AircraftState>[];
          }
        }));
        for (final batch in batches) {
          for (final ac in batch) {
            dedup[ac.icao24] = ac;
          }
        }
      }

      final latency = DateTime.now().difference(started).inMilliseconds;
      if (!anyOk) {
        _recordFailure(id, latencyMs: latency, error: lastErr ?? 'Upstream unavailable');
        return const [];
      }

      final filtered = dedup.values.where((ac) {
        if (bounds == null || ac.latitude == null || ac.longitude == null) return true;
        return ac.latitude! >= bounds.lamin - 1.5 &&
            ac.latitude! <= bounds.lamax + 1.5 &&
            ac.longitude! >= bounds.lomin - 1.5 &&
            ac.longitude! <= bounds.lomax + 1.5;
      }).toList();
      _recordSuccess(id, latencyMs: latency);
      return filtered;
    } catch (e) {
      _recordFailure(
        id,
        latencyMs: DateTime.now().difference(started).inMilliseconds,
        error: e.toString(),
      );
      return const [];
    }
  }

  /// Checks health of OpenSky, Flightradar24 API, adsb.lol, adsb.fi, and adsb.one.
  /// When [probe] is true, runs lightweight read-only probes (throttled to 10s).
  Future<ProvidersHealthSnapshot> checkProvidersStatus({bool probe = false}) async {
    final now = DateTime.now();
    if (probe && (_lastProbeAt == null || now.difference(_lastProbeAt!).inSeconds >= 10)) {
      _lastProbeAt = now;
      const testBox = GeoBounds(lamin: 51.2, lomin: -0.7, lamax: 51.7, lomax: 0.2);
      await Future.wait([
        () async {
          final started = DateTime.now();
          try {
            final uri = Uri.parse('$_apiBase/states/all').replace(queryParameters: {
              'lamin': '51.2',
              'lomin': '-0.7',
              'lamax': '51.7',
              'lomax': '0.2',
            });
            final resp = await _authedGet(uri);
            if (resp.statusCode == 200) {
              _recordSuccess(
                'opensky',
                status: 200,
                latencyMs: DateTime.now().difference(started).inMilliseconds,
                remaining: lastRemainingCredits,
                setActive: true,
              );
            }
          } catch (_) {
            _recordFailure(
              'opensky',
              latencyMs: DateTime.now().difference(started).inMilliseconds,
              error: 'OpenSky unreachable',
            );
          }
        }(),
        _fetchFlightradar24(bounds: testBox),
        _fetchAdsbFamily('adsb.lol', bounds: testBox, maxHubs: 1),
        _fetchAdsbFamily('adsb.fi', bounds: testBox, maxHubs: 1),
        _fetchAdsbFamily('adsb.one', bounds: testBox, maxHubs: 1),
      ]);
      for (final id in _priorityOrder) {
        if (_isConfigured(id) && _health[id]?.state == 'healthy') {
          activeProvider = id;
          lastSwitchReason =
              id == 'opensky' ? 'OpenSky online and serving as primary' : 'Failover active: ${_health[id]!.name}';
          break;
        }
      }
    }

    final list = _priorityOrder.map((id) {
      final p = _health[id]!;
      final configured = _isConfigured(id);
      var effectiveState = p.state;
      if (!configured) {
        effectiveState = 'not_configured';
      } else if (p.cooldownUntil != null &&
          DateTime.now().isAfter(p.cooldownUntil!) &&
          (p.state == 'cooldown' || p.state == 'rate_limited')) {
        effectiveState = 'standby';
      }
      return ProviderHealthStatus(
        id: p.id,
        name: p.name,
        role: p.role,
        configured: configured,
        state: effectiveState,
        lastStatus: p.lastStatus,
        lastLatencyMs: p.lastLatencyMs,
        lastCheckedAt: p.lastCheckedAt,
        cooldownUntil: p.cooldownUntil != null && DateTime.now().isBefore(p.cooldownUntil!) ? p.cooldownUntil : null,
        lastError: p.lastError,
        remaining: p.remaining,
      );
    }).toList();

    return ProvidersHealthSnapshot(
      activeProvider: activeProvider,
      failoverActive: activeProvider != 'opensky',
      lastSwitchReason: lastSwitchReason,
      checkedAt: DateTime.now(),
      providers: list,
    );
  }

  Future<StatesResult> fetchStates({
    GeoBounds? bounds,
    String? icao24,
    int? maxHubs,
  }) async {
    final params = <String, String>{};
    if (icao24 != null && icao24.isNotEmpty) {
      params['icao24'] = icao24.toLowerCase();
    } else if (bounds != null) {
      params['lamin'] = bounds.lamin.toStringAsFixed(4);
      params['lomin'] = bounds.lomin.toStringAsFixed(4);
      params['lamax'] = bounds.lamax.toStringAsFixed(4);
      params['lomax'] = bounds.lomax.toStringAsFixed(4);
    }

    final merged = <String, AircraftState>{};
    var serverTime = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    var openSkyOk = false;

    // 1. Primary: OpenSky Network (automatically retried as soon as cooldown expires)
    if (!_isInCooldown('opensky')) {
      final started = DateTime.now();
      try {
        final uri = Uri.parse('$_apiBase/states/all').replace(queryParameters: params.isEmpty ? null : params);
        final openSkyResp = await _authedGet(uri);
        if (openSkyResp.statusCode == 200) {
          final data = jsonDecode(openSkyResp.body) as Map<String, dynamic>;
          serverTime = (data['time'] as num?)?.toInt() ?? serverTime;
          final rawStates = (data['states'] as List<dynamic>?) ?? const [];
          for (final row in rawStates.whereType<List<dynamic>>()) {
            final s = AircraftState.fromVector(row);
            if (s.latitude != null && s.longitude != null && s.icao24.isNotEmpty) {
              merged[s.icao24] = s;
            }
          }
          openSkyOk = true;
          _recordSuccess(
            'opensky',
            status: 200,
            latencyMs: DateTime.now().difference(started).inMilliseconds,
            remaining: lastRemainingCredits,
            setActive: true,
          );
        }
      } catch (_) {
        _recordFailure(
          'opensky',
          latencyMs: DateTime.now().difference(started).inMilliseconds,
          error: 'OpenSky unreachable',
        );
      }
    }

    var usedProvider = 'opensky';
    var failoverUsed = false;

    if (openSkyOk) {
      // Opportunistically enrich reg/type metadata from healthy adsb.lol
      if (!_isInCooldown('adsb.lol')) {
        final adsbList = await _fetchAdsbFamily('adsb.lol', bounds: bounds, icao24: icao24, maxHubs: maxHubs);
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
      }
    } else {
      // 2. Failover chain: Flightradar24 API -> adsb.lol -> adsb.fi -> adsb.one
      failoverUsed = true;
      const backups = ['flightradar24', 'adsb.lol', 'adsb.fi', 'adsb.one'];
      for (final id in backups) {
        if (!_isConfigured(id) || _isInCooldown(id)) continue;
        final list = id == 'flightradar24'
            ? await _fetchFlightradar24(bounds: bounds, icao24: icao24)
            : await _fetchAdsbFamily(id, bounds: bounds, icao24: icao24, maxHubs: maxHubs);
        if (list.isNotEmpty) {
          for (final a in list) {
            merged[a.icao24] = a;
          }
          usedProvider = id;
          activeProvider = id;
          lastSwitchReason = 'OpenSky unavailable — switched to ${_health[id]?.name ?? id}';
          break;
        }
      }

      // Last-resort pass ignoring cooldowns if every non-cooling provider returned empty
      if (merged.isEmpty) {
        for (final id in backups) {
          if (!_isConfigured(id) || !_isInCooldown(id)) continue;
          final list = id == 'flightradar24'
              ? await _fetchFlightradar24(bounds: bounds, icao24: icao24)
              : await _fetchAdsbFamily(id, bounds: bounds, icao24: icao24, maxHubs: maxHubs);
          if (list.isNotEmpty) {
            for (final a in list) {
              merged[a.icao24] = a;
            }
            usedProvider = id;
            activeProvider = id;
            lastSwitchReason = 'Recovered via ${_health[id]?.name ?? id}';
            break;
          }
        }
      }
    }

    if (merged.isEmpty) {
      throw Exception('OpenSky and all backup flight feeds are temporarily unavailable.');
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

    final List<AircraftState> capped;
    if (bounds == null && parsed.length > 4800) {
      // Round-robin across 15°x15° geographic grid cells so dense Europe/US
      // never crowds out South America, Africa, East Asia, or Oceania.
      final buckets = <int, List<AircraftState>>{};
      for (final ac in parsed) {
        final lat = ac.latitude ?? 0.0;
        final lon = ac.longitude ?? 0.0;
        final latBin = ((lat + 90.0) / 15.0).floor().clamp(0, 11);
        final lonBin = ((lon + 180.0) / 15.0).floor().clamp(0, 23);
        final key = latBin * 24 + lonBin;
        (buckets[key] ??= <AircraftState>[]).add(ac);
      }
      final balanced = <AircraftState>[];
      var layer = 0;
      while (balanced.length < 4800) {
        var addedInPass = false;
        for (final list in buckets.values) {
          if (layer < list.length) {
            balanced.add(list[layer]);
            addedInPass = true;
            if (balanced.length >= 4800) break;
          }
        }
        if (!addedInPass) break;
        layer++;
      }
      capped = balanced;
    } else {
      capped = parsed.length > 4800 ? parsed.sublist(0, 4800) : parsed;
    }

    return StatesResult(
      time: serverTime,
      states: capped,
      remainingCredits: lastRemainingCredits,
      authMode: authMode,
      activeProvider: usedProvider,
      failoverUsed: failoverUsed,
    );
  }

  Future<List<TrackWaypoint>> fetchTrack(String icao24, {int time = 0}) async {
    if (_isInCooldown('opensky')) return const [];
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
    if (_isInCooldown('opensky')) return const [];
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

  Future<({String? orig, String? dest})?> _fetchVerifiedRouteCodes(String callsign) async {
    final cs = callsign.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{3,8}$').hasMatch(cs)) return null;
    try {
      final res = await http
          .get(
            Uri.parse('https://api.adsbdb.com/v0/callsign/$cs'),
            headers: const {'User-Agent': 'TimeToGo-FlightTracker/1.0', 'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final fr = (json['response'] as Map<String, dynamic>?)?['flightroute'] as Map<String, dynamic>?;
        if (fr != null) {
          final orig = (fr['origin'] as Map<String, dynamic>?)?['icao_code'] as String?;
          final dest = (fr['destination'] as Map<String, dynamic>?)?['icao_code'] as String?;
          if ((orig != null && orig.isNotEmpty) || (dest != null && dest.isNotEmpty)) {
            return (orig: orig?.toUpperCase(), dest: dest?.toUpperCase());
          }
        }
      }
    } catch (_) {}

    try {
      final res = await http
          .get(
            Uri.parse('https://hexdb.io/api/v1/route/icao/$cs'),
            headers: const {'User-Agent': 'TimeToGo-FlightTracker/1.0', 'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final routeStr = json['route'] as String?;
        if (routeStr != null && routeStr.contains('-')) {
          final parts = routeStr
              .split('-')
              .map((p) => p.trim().toUpperCase())
              .where((p) => p.isNotEmpty)
              .toList();
          if (parts.length >= 2) {
            return (orig: parts.first, dest: parts.last);
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<List<OpenSkyFlight>> fetchAirportFlights({
    required String airportIcao,
    required bool arrivals,
    double? lat,
    double? lon,
    List<AircraftState>? nearbyStates,
  }) async {
    final code = airportIcao.trim().toUpperCase();
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final ep = arrivals ? 'arrival' : 'departure';
    final history = <OpenSkyFlight>[];

    Future<List<OpenSkyFlight>> queryWindow(int begin, int end) async {
      final uri = Uri.parse('$_apiBase/flights/$ep').replace(queryParameters: {
        'airport': code,
        'begin': '$begin',
        'end': '$end',
      });
      final resp = await _authedGet(uri);
      if (resp.statusCode != 200) return const [];
      final list = jsonDecode(resp.body) as List<dynamic>;
      final flights = list
          .whereType<Map<String, dynamic>>()
          .map(OpenSkyFlight.fromJson)
          .map((f) => OpenSkyFlight(
                icao24: f.icao24,
                firstSeen: f.firstSeen,
                estDepartureAirport: f.estDepartureAirport,
                lastSeen: f.lastSeen,
                estArrivalAirport: f.estArrivalAirport,
                callsign: f.callsign,
                statusLabel: arrivals ? 'LOGGED ARR' : 'LOGGED DEP',
                source: 'opensky',
                isLive: false,
              ))
          .toList();
      flights.sort((a, b) => arrivals
          ? b.lastSeen.compareTo(a.lastSeen)
          : b.firstSeen.compareTo(a.firstSeen));
      return flights.take(24).toList();
    }

    if (!_isInCooldown('opensky')) {
      try {
        final recent = await queryWindow(now - 3600 * 12, now);
        if (recent.isNotEmpty) {
          history.addAll(recent);
        } else {
          final overnight = await queryWindow(now - 3600 * 30, now - 3600 * 6);
          history.addAll(overnight);
        }
      } catch (_) {}
    }

    // Supplement / failover with real live terminal-area ADS-B traffic when coords are provided
    final liveEntries = <OpenSkyFlight>[];
    if (lat != null && lon != null) {
      List<AircraftState> terminalPool = nearbyStates ?? const [];
      var activeSrc = activeProvider;
      if (terminalPool.isEmpty) {
        try {
          final dLat = 95.0 / 111.0;
          final cosLat = math.cos(lat * math.pi / 180.0).abs().clamp(0.2, 1.0);
          final dLon = 95.0 / (111.0 * cosLat);
          final liveRes = await fetchStates(
            bounds: GeoBounds(
              lamin: (lat - dLat).clamp(-89.9, 89.9),
              lomin: (lon - dLon).clamp(-179.9, 179.9),
              lamax: (lat + dLat).clamp(-89.9, 89.9),
              lomax: (lon + dLon).clamp(-179.9, 179.9),
            ),
            maxHubs: 1,
          );
          terminalPool = liveRes.states;
          activeSrc = liveRes.activeProvider;
        } catch (_) {}
      }

      double distKm(double la1, double lo1, double la2, double lo2) {
        const r = 6371.0;
        final dLa = (la2 - la1) * math.pi / 180.0;
        final dLo = (lo2 - lo1) * math.pi / 180.0;
        final a = math.sin(dLa / 2) * math.sin(dLa / 2) +
            math.cos(la1 * math.pi / 180.0) *
                math.cos(la2 * math.pi / 180.0) *
                math.sin(dLo / 2) *
                math.sin(dLo / 2);
        return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
      }

      final scored = <({AircraftState s, double d, String status})>[];
      for (final s in terminalPool) {
        if (s.latitude == null || s.longitude == null) continue;
        final d = distKm(lat, lon, s.latitude!, s.longitude!);
        if (d > 90) continue;
        final altM = s.baroAltitude ?? s.geoAltitude ?? 0;
        final vr = s.verticalRate ?? 0;
        final spd = s.velocity ?? 0;

        if (arrivals) {
          if (!s.onGround && altM < 9500 && (vr < -1.2 || (d < 24 && altM < 1800 && vr <= 0.6))) {
            scored.add((s: s, d: d, status: d < 18 && altM < 1200 ? 'FINAL' : 'APPROACH'));
          } else if (s.onGround && d < 8 && spd >= 1 && spd <= 14) {
            scored.add((s: s, d: d, status: 'LANDED'));
          }
        } else {
          if (!s.onGround && altM < 9500 && (vr > 1.2 || (d < 20 && altM < 1800 && vr >= -0.4))) {
            scored.add((s: s, d: d, status: altM < 1400 ? 'TAKEOFF' : 'CLIMBING'));
          } else if (s.onGround && d < 8 && spd > 2) {
            scored.add((s: s, d: d, status: 'TAXI/DEP'));
          }
        }
      }

      scored.sort((a, b) => a.d.compareTo(b.d));
      final top = scored.take(12).toList();
      final routeFutures = top.map((item) async {
        final cs = item.s.callsign?.trim() ?? '';
        if (cs.isEmpty) return null;
        return _fetchVerifiedRouteCodes(cs);
      }).toList();
      final routes = await Future.wait(routeFutures);

      for (var i = 0; i < top.length; i++) {
        final item = top[i];
        final s = item.s;
        final r = routes[i];
        final altFt = s.baroAltitude != null ? (s.baroAltitude! * 3.28084).round() : null;
        final spdKts = s.velocity != null ? (s.velocity! * 1.94384).round() : null;
        final vRateFpm = s.verticalRate != null ? (s.verticalRate! * 196.8504).round() : null;
        final ts = s.lastContact > 0 ? s.lastContact : now;
        liveEntries.add(
          OpenSkyFlight(
            icao24: s.icao24,
            firstSeen: ts,
            // Only display verified origin/destination codes; never invent from heading/location
            estDepartureAirport: r?.orig,
            lastSeen: ts,
            estArrivalAirport: r?.dest,
            callsign: s.callsign?.trim(),
            typeCode: s.typeCode,
            registration: s.registration,
            altitudeFt: altFt,
            speedKts: spdKts,
            verticalRateFpm: vRateFpm,
            statusLabel: item.status,
            source: activeSrc,
            isLive: true,
          ),
        );
      }
    }

    final seen = <String>{};
    final merged = <OpenSkyFlight>[];
    for (final f in [...liveEntries, ...history]) {
      final k = '${f.icao24}-${f.isLive ? 'live' : f.firstSeen}';
      if (seen.add(k)) merged.add(f);
    }
    return merged.take(28).toList();
  }
}
