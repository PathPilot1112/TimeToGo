import 'dart:convert';
import 'package:http/http.dart' as http;
import '../data/special_liveries.dart';
import '../models/models.dart';
import '../utils/aircraft_shapes.dart';

/// Free, keyless aircraft registry, photography & route lookup using:
/// - hexdb.io (registration, ICAO type code, model, owner, fallback route)
/// - api.adsbdb.com (aircraft photo fallback + rich callsign route/airline)
/// - api.planespotters.net (real aircraft photos by ICAO24 hex or registration)
class AircraftLookupService {
  static const Map<String, String> _headers = {
    'User-Agent': 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)',
    'Accept': 'application/json',
  };

  final Map<String, AircraftMeta> _cache = {};
  final Map<String, FlightRouteInfo?> _routeCache = {};

  String? _safeHttpUrl(dynamic value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return null;
    }
    return uri.toString();
  }

  // Special-livery registration & ICAO24 database lives in ../data/special_liveries.dart

  Future<AircraftMeta?> lookup(String icao24) async {
    final key = icao24.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{6}$').hasMatch(key)) return null;
    if (_cache.containsKey(key)) return _cache[key];

    String? registration;
    String? typeCode;
    String? model;
    String? owner;
    String? operatorIcao;
    String? photoUrl;
    String? photoUrlAlt;
    String? photographer;
    String? photoLink;

    final results = await Future.wait<http.Response?>([
      http
          .get(Uri.parse('https://hexdb.io/api/v1/aircraft/$key'), headers: _headers)
          .timeout(const Duration(seconds: 6))
          .catchError((_) => http.Response('', 500)),
      http
          .get(Uri.parse('https://api.planespotters.net/pub/photos/hex/$key'), headers: _headers)
          .timeout(const Duration(seconds: 6))
          .catchError((_) => http.Response('', 500)),
      http
          .get(Uri.parse('https://api.adsbdb.com/v0/aircraft/$key'), headers: _headers)
          .timeout(const Duration(seconds: 6))
          .catchError((_) => http.Response('', 500)),
    ]);

    final hexRes = results[0];
    if (hexRes != null && hexRes.statusCode == 200) {
      try {
        final h = jsonDecode(hexRes.body) as Map<String, dynamic>;
        registration = (h['Registration'] as String?)?.trim();
        if (registration != null && registration.isEmpty) registration = null;
        typeCode = (h['ICAOTypeCode'] as String?)?.trim().toUpperCase();
        if (typeCode != null && typeCode.isEmpty) typeCode = null;
        final mfg = (h['Manufacturer'] as String?)?.trim() ?? '';
        final type = (h['Type'] as String?)?.trim() ?? '';
        final joined = '$mfg $type'.trim();
        model = joined.isNotEmpty ? joined : typeCode;
        owner = (h['RegisteredOwners'] as String?)?.trim();
        if (owner != null && owner.isEmpty) owner = null;
        operatorIcao = (h['OperatorFlagCode'] as String?)?.trim().toUpperCase();
        if (operatorIcao != null && operatorIcao.isEmpty) operatorIcao = null;
      } catch (_) {}
    }

    final photoRes = results[1];
    if (photoRes != null && photoRes.statusCode == 200) {
      final parsed = _extractPhoto(photoRes.body);
      photoUrl = parsed.url;
      photographer = parsed.photographer;
      photoLink = parsed.link;
    }

    final adsbRes = results[2];
    if (adsbRes != null && adsbRes.statusCode == 200) {
      try {
        final json = jsonDecode(adsbRes.body) as Map<String, dynamic>;
        final ac = (json['response'] as Map<String, dynamic>?)?['aircraft']
            as Map<String, dynamic>?;
        if (ac != null) {
          registration ??= (ac['registration'] as String?)?.trim();
          typeCode ??= (ac['icao_type'] as String?)?.trim().toUpperCase();
          final mfg = (ac['manufacturer'] as String?)?.trim() ?? '';
          final typ = (ac['type'] as String?)?.trim() ?? '';
          final joined = '$mfg $typ'.trim();
          if ((model == null || model.isEmpty) && joined.isNotEmpty) {
            model = joined;
          }
          owner ??= (ac['registered_owner'] as String?)?.trim();
          operatorIcao ??= (ac['registered_owner_operator_flag_code'] as String?)
              ?.trim()
              .toUpperCase();
          final alt = _safeHttpUrl(ac['url_photo']);
          if (alt != null) {
            if (photoUrl == null) {
              photoUrl = alt;
              photographer ??= 'airport-data.com';
            } else if (alt != photoUrl) {
              photoUrlAlt = alt;
            }
          }
        }
      } catch (_) {}
    }

    registration ??= lookupSpecialLiveryByIcao(key)?.registration;

    // Fallback: query Planespotters by tail registration when hex photo misses
    if (photoUrl == null && registration != null) {
      try {
        final regRes = await http
            .get(
              Uri.parse(
                'https://api.planespotters.net/pub/photos/reg/${Uri.encodeComponent(registration)}',
              ),
              headers: _headers,
            )
            .timeout(const Duration(seconds: 6));
        if (regRes.statusCode == 200) {
          final parsed = _extractPhoto(regRes.body);
          photoUrl = parsed.url;
          photographer = parsed.photographer;
          photoLink = parsed.link;
        }
      } catch (_) {}
    }

    final meta = AircraftMeta(
      icao24: key,
      registration: registration,
      typeCode: typeCode,
      model: model,
      owner: owner,
      operatorIcao: operatorIcao,
      photoUrl: photoUrl,
      photoUrlAlt: photoUrlAlt,
      photographer: photographer,
      photoLink: photoLink,
      specialLivery: detectSpecialLivery(
        icao24: key,
        registration: registration,
        owner: owner,
        model: model,
        photoLink: photoLink,
      ),
    );
    _cache[key] = meta;
    return meta;
  }

  Future<FlightRouteInfo?> fetchRoute(String callsign) async {
    final cs = callsign.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{3,8}$').hasMatch(cs)) return null;
    if (_routeCache.containsKey(cs)) return _routeCache[cs];

    try {
      final res = await http
          .get(Uri.parse('https://api.adsbdb.com/v0/callsign/$cs'), headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final fr = (json['response'] as Map<String, dynamic>?)?['flightroute']
            as Map<String, dynamic>?;
        if (fr != null) {
          final al = fr['airline'] as Map<String, dynamic>?;
          final orig = fr['origin'] as Map<String, dynamic>?;
          final dest = fr['destination'] as Map<String, dynamic>?;
          final info = FlightRouteInfo(
            callsign: (fr['callsign'] as String?)?.trim() ?? cs,
            callsignIata: (fr['callsign_iata'] as String?)?.trim(),
            airline: al != null
                ? AirlineInfo(
                    name: al['name'] as String?,
                    icao: al['icao'] as String?,
                    iata: al['iata'] as String?,
                    country: al['country'] as String?,
                    radioCallsign: al['callsign'] as String?,
                  )
                : null,
            origin: orig != null
                ? RouteAirport(
                    icao: orig['icao_code'] as String?,
                    iata: orig['iata_code'] as String?,
                    name: orig['name'] as String?,
                    city: orig['municipality'] as String?,
                    country: orig['country_name'] as String?,
                    lat: (orig['latitude'] as num?)?.toDouble(),
                    lon: (orig['longitude'] as num?)?.toDouble(),
                  )
                : null,
            destination: dest != null
                ? RouteAirport(
                    icao: dest['icao_code'] as String?,
                    iata: dest['iata_code'] as String?,
                    name: dest['name'] as String?,
                    city: dest['municipality'] as String?,
                    country: dest['country_name'] as String?,
                    lat: (dest['latitude'] as num?)?.toDouble(),
                    lon: (dest['longitude'] as num?)?.toDouble(),
                  )
                : null,
          );
          _routeCache[cs] = info;
          return info;
        }
      }
    } catch (_) {}

    // Fallback: hexdb route
    try {
      final res = await http
          .get(Uri.parse('https://hexdb.io/api/v1/route/icao/$cs'), headers: _headers)
          .timeout(const Duration(seconds: 6));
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
            final info = FlightRouteInfo(
              callsign: cs,
              origin: RouteAirport(icao: parts.first),
              destination: RouteAirport(icao: parts.last),
              intermediateStops: parts.length > 2
                  ? parts.sublist(1, parts.length - 1).map((code) => RouteAirport(icao: code)).toList()
                  : const [],
            );
            _routeCache[cs] = info;
            return info;
          }
        }
      }
    } catch (_) {}

    _routeCache[cs] = null;
    return null;
  }

  /// Strict route resolution pipeline:
  ///   ICAO24 -> Registration -> Active flight -> Callsign -> Origin/Destination
  ///
  /// Never infers destination from previous/historical flights. When no active
  /// verified flight record exists, returns `route: null` so the UI displays only
  /// callsign + live position without inventing a route.
  Future<({AircraftMeta? meta, FlightRouteInfo? route, String verificationStatus})>
      resolveVerifiedActiveFlight({
    required String icao24,
    String? activeCallsign,
  }) async {
    final meta = await lookup(icao24);
    final cs = activeCallsign?.trim().toUpperCase() ?? '';
    if (cs.isEmpty) {
      return (
        meta: meta,
        route: null,
        verificationStatus: 'No active callsign broadcasting — showing live position only.',
      );
    }
    final route = await fetchRoute(cs);
    final hasVerifiedEndpoints = route != null &&
        ((route.origin?.icao?.isNotEmpty == true || route.origin?.iata?.isNotEmpty == true) ||
            (route.destination?.icao?.isNotEmpty == true ||
                route.destination?.iata?.isNotEmpty == true));
    if (!hasVerifiedEndpoints) {
      return (
        meta: meta,
        route: null,
        verificationStatus: 'Unverified route for $cs — never inferred from previous flights.',
      );
    }
    return (
      meta: meta,
      route: route,
      verificationStatus: 'Matched: ${icao24.toUpperCase()} → ${meta?.registration ?? "reg n/a"} → $cs',
    );
  }

  ({String? url, String? photographer, String? link}) _extractPhoto(String body) {
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      final photos = json['photos'];
      if (photos is List && photos.isNotEmpty) {
        final p = photos.first as Map<String, dynamic>;
        final large = p['thumbnail_large'] as Map<String, dynamic>?;
        final small = p['thumbnail'] as Map<String, dynamic>?;
        return (
          url: _safeHttpUrl(large?['src'] ?? small?['src']),
          photographer: p['photographer'] as String?,
          link: _safeHttpUrl(p['link']),
        );
      }
    } catch (_) {}
    return (url: null, photographer: null, link: null);
  }
}
