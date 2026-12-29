import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import '../utils/geo_utils.dart';

class GlobalAirportEntry {
  final String icao;
  final String? iata;
  final String name;
  final String? city;
  final String countryCode;
  final double lat;
  final double lon;
  final int? elevationFt;
  final String type; // large_airport | medium_airport | small_airport
  final bool scheduledService;
  final String? wikipediaLink;
  final String? homeLink;

  const GlobalAirportEntry({
    required this.icao,
    this.iata,
    required this.name,
    this.city,
    required this.countryCode,
    required this.lat,
    required this.lon,
    this.elevationFt,
    required this.type,
    required this.scheduledService,
    this.wikipediaLink,
    this.homeLink,
  });

  String get displayCode => (iata != null && iata!.isNotEmpty) ? iata! : icao;

  String get typeLabel {
    switch (type) {
      case 'large_airport':
        return 'Major International Airport';
      case 'medium_airport':
        return 'Regional / Medium Airport';
      case 'small_airport':
        return 'Commercial Airfield';
      default:
        return 'Airport';
    }
  }
}

class AirportWikiSummary {
  final String? description;
  final String? thumbnailUrl;
  const AirportWikiSummary({this.description, this.thumbnailUrl});
}

class GroundSpotFeature {
  final String ref;
  final int distanceM;
  const GroundSpotFeature({required this.ref, required this.distanceM});
}

class GroundSpotResult {
  final GlobalAirportEntry? airport;
  final double? distanceKm;
  final GroundSpotFeature? gate;
  final GroundSpotFeature? stand;
  final GroundSpotFeature? terminal;
  final String source; // 'openstreetmap' | 'airport-only' | 'none'

  const GroundSpotResult({
    this.airport,
    this.distanceKm,
    this.gate,
    this.stand,
    this.terminal,
    required this.source,
  });
}

class _AirportAerowayFeature {
  final String kind; // 'gate' | 'stand' | 'terminal'
  final String ref;
  final double lat;
  final double lon;
  const _AirportAerowayFeature({
    required this.kind,
    required this.ref,
    required this.lat,
    required this.lon,
  });
}

/// Keyless global airport directory powered by OurAirports CSV + Wikipedia REST summaries
/// + OpenStreetMap Nominatim reverse geocoding for the user's detected GPS location.
class GlobalAirportService {
  static const Map<String, String> _headers = {
    'User-Agent': 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)',
    'Accept': 'application/json',
  };

  final List<GlobalAirportEntry> _airports = [];
  final Map<String, GlobalAirportEntry> _byIcao = {};
  final Map<String, GlobalAirportEntry> _byIata = {};
  final Map<String, AirportWikiSummary> _wikiCache = {};
  final Map<String, ({List<_AirportAerowayFeature> features, DateTime expiresAt})> _aerowayCache = {};
  final Map<String, ({GroundSpotResult result, DateTime expiresAt})> _spotCache = {};
  bool _loading = false;
  bool get isLoaded => _airports.isNotEmpty;

  Future<void> ensureLoaded() async {
    if (_airports.isNotEmpty || _loading) return;
    _loading = true;
    try {
      final res = await http
          .get(
            Uri.parse('https://davidmegginson.github.io/ourairports-data/airports.csv'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return;

      final lines = const LineSplitter().convert(res.body);
      if (lines.isEmpty) return;
      final header = _parseCsvLine(lines.first);
      int col(String name) => header.indexOf(name);
      final iIdent = col('ident');
      final iType = col('type');
      final iName = col('name');
      final iLat = col('latitude_deg');
      final iLon = col('longitude_deg');
      final iElev = col('elevation_ft');
      final iCountry = col('iso_country');
      final iCity = col('municipality');
      final iSched = col('scheduled_service');
      final iIcao = col('icao_code');
      final iIata = col('iata_code');
      final iHome = col('home_link');
      final iWiki = col('wikipedia_link');

      final parsed = <GlobalAirportEntry>[];
      for (var i = 1; i < lines.length; i++) {
        final cols = _parseCsvLine(lines[i]);
        if (cols.length <= iIata) continue;
        final rawType = cols[iType].trim();
        final iataRaw = cols[iIata].trim().toUpperCase();
        final scheduled = cols[iSched].trim() == 'yes';
        final isLarge = rawType == 'large_airport';
        final isMedium = rawType == 'medium_airport';
        final isCommSmall = rawType == 'small_airport' && (iataRaw.isNotEmpty || scheduled);
        if (!isLarge && !isMedium && !isCommSmall) continue;

        final icaoRaw = iIcao >= 0 && cols.length > iIcao ? cols[iIcao].trim().toUpperCase() : '';
        final ident = cols[iIdent].trim().toUpperCase();
        final icao = icaoRaw.isNotEmpty ? icaoRaw : ident;
        final lat = double.tryParse(cols[iLat]);
        final lon = double.tryParse(cols[iLon]);
        if (icao.isEmpty || lat == null || lon == null) continue;

        final entry = GlobalAirportEntry(
          icao: icao,
          iata: iataRaw.isNotEmpty ? iataRaw : null,
          name: cols[iName].trim().isNotEmpty ? cols[iName].trim() : icao,
          city: cols[iCity].trim().isNotEmpty ? cols[iCity].trim() : null,
          countryCode: cols[iCountry].trim().toUpperCase(),
          lat: lat,
          lon: lon,
          elevationFt: double.tryParse(cols[iElev])?.round(),
          type: rawType,
          scheduledService: scheduled,
          homeLink: cols[iHome].trim().isNotEmpty ? cols[iHome].trim() : null,
          wikipediaLink: cols[iWiki].trim().isNotEmpty ? cols[iWiki].trim() : null,
        );
        parsed.add(entry);
        _byIcao[icao] = entry;
        if (entry.iata != null && !_byIata.containsKey(entry.iata!)) {
          _byIata[entry.iata!] = entry;
        }
      }

      parsed.sort((a, b) {
        int rank(GlobalAirportEntry e) => e.type == 'large_airport'
            ? 0
            : e.type == 'medium_airport'
                ? (e.scheduledService ? 1 : 2)
                : 3;
        return rank(a).compareTo(rank(b));
      });
      _airports
        ..clear()
        ..addAll(parsed);
    } catch (_) {
      // Quiet fallback if offline
    } finally {
      _loading = false;
    }
  }

  List<GlobalAirportEntry> queryBounds({
    required double lamin,
    required double lomin,
    required double lamax,
    required double lomax,
    required double zoom,
    int limit = 140,
  }) {
    final allowMedium = zoom >= 5.0;
    final allowSmall = zoom >= 8.0;
    final out = <GlobalAirportEntry>[];
    for (final a in _airports) {
      if (a.type == 'medium_airport' && !allowMedium) continue;
      if (a.type == 'small_airport' && !allowSmall) continue;
      if (a.lat < lamin || a.lat > lamax || a.lon < lomin || a.lon > lomax) continue;
      out.add(a);
      if (out.length >= limit) break;
    }
    return out;
  }

  List<GlobalAirportEntry> search(String rawQuery, {int limit = 20}) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return _airports.take(limit).toList();
    final exact = <GlobalAirportEntry>[];
    final prefix = <GlobalAirportEntry>[];
    final partial = <GlobalAirportEntry>[];
    for (final a in _airports) {
      final icao = a.icao.toLowerCase();
      final iata = (a.iata ?? '').toLowerCase();
      final name = a.name.toLowerCase();
      final city = (a.city ?? '').toLowerCase();
      if (icao == q || iata == q) {
        exact.add(a);
      } else if (icao.startsWith(q) || iata.startsWith(q) || city.startsWith(q) || name.startsWith(q)) {
        if (prefix.length < limit) prefix.add(a);
      } else if (name.contains(q) || city.contains(q)) {
        if (partial.length < limit) partial.add(a);
      }
    }
    return [...exact, ...prefix, ...partial].take(limit).toList();
  }

  GlobalAirportEntry? lookup(String code) {
    final upper = code.trim().toUpperCase();
    return _byIcao[upper] ?? _byIata[upper];
  }

  ({GlobalAirportEntry airport, double distanceKm})? findNearest(
    double lat,
    double lon, {
    double maxKm = 18.0,
  }) {
    final latMargin = maxKm / 110.0;
    final lonMargin = maxKm / (110.0 * math.max(0.2, math.cos(lat * math.pi / 180.0)));
    GlobalAirportEntry? bestApt;
    var bestDist = double.infinity;

    for (final a in _airports) {
      if ((a.lat - lat).abs() > latMargin || (a.lon - lon).abs() > lonMargin) continue;
      final d = haversineKm(lat, lon, a.lat, a.lon);
      if (d <= maxKm && d < bestDist) {
        bestDist = d;
        bestApt = a;
      }
    }
    if (bestApt == null) return null;
    return (airport: bestApt, distanceKm: bestDist);
  }

  Future<List<_AirportAerowayFeature>> _fetchAirportAeroways(GlobalAirportEntry apt) async {
    final cached = _aerowayCache[apt.icao];
    if (cached != null && DateTime.now().isBefore(cached.expiresAt)) {
      return cached.features;
    }

    const dLat = 0.032;
    const dLon = 0.032 * 1.35;
    final s = (apt.lat - dLat).toStringAsFixed(4);
    final w = (apt.lon - dLon).toStringAsFixed(4);
    final n = (apt.lat + dLat).toStringAsFixed(4);
    final e = (apt.lon + dLon).toStringAsFixed(4);
    final query = '[out:json][timeout:10];('
        'node["aeroway"="gate"]($s,$w,$n,$e);'
        'node["aeroway"="parking_position"]($s,$w,$n,$e);'
        'way["aeroway"="terminal"]($s,$w,$n,$e);'
        'node["aeroway"="terminal"]($s,$w,$n,$e);'
        ');out center 400;';

    try {
      final res = await http
          .post(
            Uri.parse('https://overpass-api.de/api/interpreter'),
            headers: {
              ..._headers,
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: 'data=${Uri.encodeQueryComponent(query)}',
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final elements = (j['elements'] as List<dynamic>?) ?? const [];
        final out = <_AirportAerowayFeature>[];
        for (final el in elements) {
          if (el is! Map<String, dynamic>) continue;
          final tags = el['tags'] as Map<String, dynamic>?;
          if (tags == null) continue;
          final aeroway = tags['aeroway'] as String?;
          final center = el['center'] as Map<String, dynamic>?;
          final fLat = (el['lat'] ?? center?['lat']) as num?;
          final fLon = (el['lon'] ?? center?['lon']) as num?;
          if (fLat == null || fLon == null) continue;

          if (aeroway == 'gate') {
            final ref = (tags['ref'] ?? tags['name'])?.toString().trim();
            if (ref != null && ref.isNotEmpty) {
              out.add(_AirportAerowayFeature(kind: 'gate', ref: ref, lat: fLat.toDouble(), lon: fLon.toDouble()));
            }
          } else if (aeroway == 'parking_position') {
            final ref = (tags['ref'] ?? tags['name'])?.toString().trim();
            if (ref != null && ref.isNotEmpty) {
              out.add(_AirportAerowayFeature(kind: 'stand', ref: ref, lat: fLat.toDouble(), lon: fLon.toDouble()));
            }
          } else if (aeroway == 'terminal') {
            final ref = (tags['name'] ?? tags['ref'])?.toString().trim();
            if (ref != null && ref.isNotEmpty) {
              out.add(_AirportAerowayFeature(kind: 'terminal', ref: ref, lat: fLat.toDouble(), lon: fLon.toDouble()));
            }
          }
        }
        _aerowayCache[apt.icao] = (
          features: out,
          expiresAt: DateTime.now().add(const Duration(hours: 24)),
        );
        return out;
      }
    } catch (_) {}

    _aerowayCache[apt.icao] = (
      features: const [],
      expiresAt: DateTime.now().add(const Duration(minutes: 10)),
    );
    return const [];
  }

  /// Finds nearest airport and, when within 6.5km, looks up mapped OSM gate, parking stand, and terminal.
  /// Never invents gate numbers — returns null features when unmapped in OpenStreetMap.
  Future<GroundSpotResult> fetchGroundSpot(double lat, double lon) async {
    await ensureLoaded();
    final bucket = '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)}';
    final cached = _spotCache[bucket];
    if (cached != null && DateTime.now().isBefore(cached.expiresAt)) {
      return cached.result;
    }

    final nearest = findNearest(lat, lon, maxKm: 18.0);
    if (nearest == null) {
      const none = GroundSpotResult(source: 'none');
      _spotCache[bucket] = (result: none, expiresAt: DateTime.now().add(const Duration(seconds: 90)));
      return none;
    }

    final distKm = nearest.distanceKm;
    if (distKm > 6.5) {
      final aptOnly = GroundSpotResult(
        airport: nearest.airport,
        distanceKm: distKm,
        source: 'airport-only',
      );
      _spotCache[bucket] = (result: aptOnly, expiresAt: DateTime.now().add(const Duration(seconds: 90)));
      return aptOnly;
    }

    final features = await _fetchAirportAeroways(nearest.airport);
    GroundSpotFeature? bestGate;
    GroundSpotFeature? bestStand;
    GroundSpotFeature? bestTerminal;

    for (final f in features) {
      final distM = (haversineKm(lat, lon, f.lat, f.lon) * 1000).round();
      if (f.kind == 'gate' && distM <= 260 && (bestGate == null || distM < bestGate.distanceM)) {
        bestGate = GroundSpotFeature(ref: f.ref, distanceM: distM);
      } else if (f.kind == 'stand' && distM <= 220 && (bestStand == null || distM < bestStand.distanceM)) {
        bestStand = GroundSpotFeature(ref: f.ref, distanceM: distM);
      } else if (f.kind == 'terminal' && distM <= 650 && (bestTerminal == null || distM < bestTerminal.distanceM)) {
        bestTerminal = GroundSpotFeature(ref: f.ref, distanceM: distM);
      }
    }

    final result = GroundSpotResult(
      airport: nearest.airport,
      distanceKm: distKm,
      gate: bestGate,
      stand: bestStand,
      terminal: bestTerminal,
      source: (bestGate != null || bestStand != null || bestTerminal != null)
          ? 'openstreetmap'
          : 'airport-only',
    );
    _spotCache[bucket] = (result: result, expiresAt: DateTime.now().add(const Duration(seconds: 90)));
    return result;
  }

  Future<AirportWikiSummary> fetchWikiSummary(GlobalAirportEntry apt) async {
    final cached = _wikiCache[apt.icao];
    if (cached != null) return cached;

    String title = apt.name.replaceAll(' ', '_');
    if (apt.wikipediaLink != null) {
      final m = RegExp(r'/wiki/([^#?]+)').firstMatch(apt.wikipediaLink!);
      if (m != null) title = Uri.decodeComponent(m.group(1)!);
    }

    try {
      final res = await http
          .get(
            Uri.parse('https://en.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(title)}'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final thumb = (j['thumbnail'] as Map<String, dynamic>?)?['source'] as String?;
        final summary = AirportWikiSummary(
          description: (j['extract'] as String?)?.trim(),
          thumbnailUrl: thumb,
        );
        _wikiCache[apt.icao] = summary;
        return summary;
      }
    } catch (_) {}

    const empty = AirportWikiSummary();
    _wikiCache[apt.icao] = empty;
    return empty;
  }

  Future<String?> reverseGeocode(double lat, double lon) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?lat=${lat.toStringAsFixed(3)}&lon=${lon.toStringAsFixed(3)}&format=json&zoom=10',
      );
      final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final addr = j['address'] as Map<String, dynamic>?;
        if (addr != null) {
          final city = (addr['city'] ?? addr['town'] ?? addr['village'] ?? addr['county'] ?? addr['state']) as String?;
          final country = addr['country'] as String?;
          final label = [city, country].where((e) => e != null && e.isNotEmpty).join(', ');
          if (label.isNotEmpty) return label;
        }
      }
    } catch (_) {}

    try {
      final photonUri = Uri.parse(
        'https://photon.komoot.io/reverse?lat=${lat.toStringAsFixed(4)}&lon=${lon.toStringAsFixed(4)}',
      );
      final res = await http.get(photonUri, headers: _headers).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final features = (j['features'] as List<dynamic>?) ?? const [];
        if (features.isNotEmpty && features.first is Map<String, dynamic>) {
          final props = (features.first as Map<String, dynamic>)['properties'] as Map<String, dynamic>?;
          if (props != null) {
            final city = (props['city'] ?? props['town'] ?? props['state']) as String?;
            final country = props['country'] as String?;
            final label = [city, country].where((e) => e != null && e.isNotEmpty).join(', ');
            if (label.isNotEmpty) return label;
          }
        }
      }
    } catch (_) {}

    return '${lat.toStringAsFixed(2)}°, ${lon.toStringAsFixed(2)}°';
  }

  Future<({double lat, double lon, String label})?> geolocateByIp() async {
    try {
      final res = await http
          .get(Uri.parse('https://ipwho.is/'), headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final lat = (j['latitude'] as num?)?.toDouble();
        final lon = (j['longitude'] as num?)?.toDouble();
        if (j['success'] != false && lat != null && lon != null) {
          final city = (j['city'] as String?)?.trim();
          final country = (j['country'] as String?)?.trim();
          final cc = [city, country].where((e) => e != null && e.isNotEmpty).join(', ');
          final label = cc.isNotEmpty
              ? 'Approx. $cc'
              : 'Approx. ${lat.toStringAsFixed(2)}°, ${lon.toStringAsFixed(2)}°';
          return (lat: lat, lon: lon, label: label);
        }
      }
    } catch (_) {}

    try {
      final res = await http
          .get(Uri.parse('https://freeipapi.com/api/json'), headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final lat = (j['latitude'] as num?)?.toDouble();
        final lon = (j['longitude'] as num?)?.toDouble();
        if (lat != null && lon != null) {
          final city = (j['cityName'] as String?)?.trim();
          final country = (j['countryName'] as String?)?.trim();
          final cc = [city, country].where((e) => e != null && e.isNotEmpty).join(', ');
          final label = cc.isNotEmpty
              ? 'Approx. $cc'
              : 'Approx. ${lat.toStringAsFixed(2)}°, ${lon.toStringAsFixed(2)}°';
          return (lat: lat, lon: lon, label: label);
        }
      }
    } catch (_) {}

    return null;
  }

  Future<double?> fetchElevation(double lat, double lon) async {
    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/elevation?latitude=${lat.toStringAsFixed(3)}&longitude=${lon.toStringAsFixed(3)}',
      );
      final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final list = j['elevation'] as List<dynamic>?;
      if (list != null && list.isNotEmpty && list.first is num) {
        return (list.first as num).toDouble();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  List<String> _parseCsvLine(String line) {
    final out = <String>[];
    final buf = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < line.length && line[i + 1] == '"') {
            buf.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          buf.write(ch);
        }
      } else if (ch == '"') {
        inQuotes = true;
      } else if (ch == ',') {
        out.add(buf.toString());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    out.add(buf.toString());
    return out;
  }
}
