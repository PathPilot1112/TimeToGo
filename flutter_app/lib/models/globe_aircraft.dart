import 'package:flutter/foundation.dart';
import '../utils/aircraft_shapes.dart';
import 'models.dart';

/// Immutable aircraft record used by the 3D globe rendering pipeline.
/// Backed by real live ADS-B telemetry (OpenSky -> FR24 -> ADSB.lol -> adsb.fi -> adsb.one).
@immutable
class GlobeAircraft {
  final String id; // lowercase icao24 hex
  final String callsign;
  final String registration;
  final String airline;
  final String aircraftModel;
  final String typeCode;
  final double latitude;
  final double longitude;
  final double altitudeFt;
  final double groundSpeedKts;
  final double headingDeg;
  final double verticalSpeedFpm;
  final bool onGround;
  final String originIata;
  final String originCity;
  final double originLat;
  final double originLon;
  final String destIata;
  final String destCity;
  final double destLat;
  final double destLon;
  final bool hasRoute;
  final double routeProgress; // 0.0 -> 1.0 along real great-circle path when known
  final String squawk;
  final String category; // 'super' | 'quad' | 'heavy' | 'airliner' | 'regional' | 'heli' | 'military'
  final String provider; // live source id
  final int lastContactSec;

  const GlobeAircraft({
    required this.id,
    required this.callsign,
    required this.registration,
    required this.airline,
    required this.aircraftModel,
    required this.typeCode,
    required this.latitude,
    required this.longitude,
    required this.altitudeFt,
    required this.groundSpeedKts,
    required this.headingDeg,
    required this.verticalSpeedFpm,
    this.onGround = false,
    this.originIata = '',
    this.originCity = '',
    this.originLat = 0,
    this.originLon = 0,
    this.destIata = '',
    this.destCity = '',
    this.destLat = 0,
    this.destLon = 0,
    this.hasRoute = false,
    this.routeProgress = 0,
    this.squawk = '',
    this.category = 'airliner',
    this.provider = 'opensky',
    this.lastContactSec = 0,
  });

  static String classifyCategory(String? typeCode, {double altitudeFt = 0}) {
    final code = (typeCode ?? '').trim().toUpperCase();
    if (code.startsWith('A38')) return 'super';
    if (code.startsWith('B74') || code.startsWith('A34') || code.startsWith('C5') || code.startsWith('AN12') || code.startsWith('A124')) {
      return 'quad';
    }
    if (code.startsWith('A35') ||
        code.startsWith('B77') ||
        code.startsWith('B78') ||
        code.startsWith('A33') ||
        code.startsWith('B76') ||
        code.startsWith('MD11')) {
      return 'heavy';
    }
    if (code.startsWith('H14') ||
        code.startsWith('H13') ||
        code.startsWith('EC3') ||
        code.startsWith('EC4') ||
        code.startsWith('B06') ||
        code.startsWith('B40') ||
        code.startsWith('R44') ||
        code.startsWith('R22') ||
        code.startsWith('S76') ||
        code.startsWith('AW1') ||
        code.startsWith('UH6')) {
      return 'heli';
    }
    if (code.startsWith('F18') ||
        code.startsWith('F16') ||
        code.startsWith('F15') ||
        code.startsWith('F35') ||
        code.startsWith('F22') ||
        code.startsWith('EUFI') ||
        code.startsWith('RFAL') ||
        code.startsWith('SU30') ||
        code.startsWith('SU27') ||
        code.startsWith('MIG') ||
        code.startsWith('TORN')) {
      return 'military';
    }
    if (code.startsWith('AT7') ||
        code.startsWith('AT4') ||
        code.startsWith('DH8') ||
        code.startsWith('C172') ||
        code.startsWith('C152') ||
        code.startsWith('C208') ||
        code.startsWith('PC12') ||
        code.startsWith('CRJ') ||
        code.startsWith('E17') ||
        code.startsWith('E19')) {
      return 'regional';
    }
    if (code.isEmpty && altitudeFt >= 35000) return 'heavy';
    return 'airliner';
  }

  factory GlobeAircraft.fromLiveState(
    AircraftState s, {
    AircraftMeta? meta,
    FlightRouteInfo? route,
    String provider = 'opensky',
  }) {
    final altM = s.baroAltitude ?? s.geoAltitude ?? 0.0;
    final altFt = s.onGround ? 0.0 : (altM * 3.28084).clamp(0.0, 60000.0);
    final spdKts = ((s.velocity ?? 0.0) * 1.94384).clamp(0.0, 1200.0);
    final vsFpm = (s.verticalRate ?? 0.0) * 196.85;
    final typeCode = (s.typeCode?.trim().isNotEmpty == true)
        ? s.typeCode!.trim().toUpperCase()
        : (meta?.typeCode?.trim().toUpperCase() ?? '');
    final reg = (s.registration?.trim().isNotEmpty == true)
        ? s.registration!.trim().toUpperCase()
        : (meta?.registration?.trim().toUpperCase() ?? '');
    final orig = route?.origin;
    final dest = route?.destination;
    final routeValid = orig?.lat != null &&
        orig?.lon != null &&
        dest?.lat != null &&
        dest?.lon != null;

    return GlobeAircraft(
      id: s.icao24.toLowerCase(),
      callsign: s.displayName,
      registration: reg,
      airline: route?.airline?.name?.trim().isNotEmpty == true
          ? route!.airline!.name!.trim()
          : (meta?.owner?.trim().isNotEmpty == true ? meta!.owner!.trim() : s.originCountry),
      aircraftModel: meta?.model?.trim().isNotEmpty == true ? meta!.model!.trim() : (typeCode.isNotEmpty ? typeCode : 'Live Aircraft'),
      typeCode: typeCode,
      latitude: s.latitude ?? 0.0,
      longitude: s.longitude ?? 0.0,
      altitudeFt: altFt,
      groundSpeedKts: spdKts,
      headingDeg: ((s.trueTrack ?? 0.0) % 360.0 + 360.0) % 360.0,
      verticalSpeedFpm: vsFpm,
      onGround: s.onGround,
      originIata: orig?.iata ?? orig?.icao ?? '',
      originCity: orig?.city ?? orig?.name ?? '',
      originLat: orig?.lat ?? 0.0,
      originLon: orig?.lon ?? 0.0,
      destIata: dest?.iata ?? dest?.icao ?? '',
      destCity: dest?.city ?? dest?.name ?? '',
      destLat: dest?.lat ?? 0.0,
      destLon: dest?.lon ?? 0.0,
      hasRoute: routeValid,
      routeProgress: 0.0,
      squawk: s.squawk ?? '',
      category: classifyCategory(typeCode, altitudeFt: altFt),
      provider: provider,
      lastContactSec: s.lastContact,
    );
  }

  GlobeAircraft copyWith({
    double? latitude,
    double? longitude,
    double? headingDeg,
    double? altitudeFt,
    double? groundSpeedKts,
    double? verticalSpeedFpm,
    String? registration,
    String? airline,
    String? aircraftModel,
    String? typeCode,
    String? originIata,
    String? originCity,
    double? originLat,
    double? originLon,
    String? destIata,
    String? destCity,
    double? destLat,
    double? destLon,
    bool? hasRoute,
    double? routeProgress,
    String? category,
    String? provider,
  }) {
    return GlobeAircraft(
      id: id,
      callsign: callsign,
      registration: registration ?? this.registration,
      airline: airline ?? this.airline,
      aircraftModel: aircraftModel ?? this.aircraftModel,
      typeCode: typeCode ?? this.typeCode,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      altitudeFt: altitudeFt ?? this.altitudeFt,
      groundSpeedKts: groundSpeedKts ?? this.groundSpeedKts,
      headingDeg: headingDeg ?? this.headingDeg,
      verticalSpeedFpm: verticalSpeedFpm ?? this.verticalSpeedFpm,
      onGround: onGround,
      originIata: originIata ?? this.originIata,
      originCity: originCity ?? this.originCity,
      originLat: originLat ?? this.originLat,
      originLon: originLon ?? this.originLon,
      destIata: destIata ?? this.destIata,
      destCity: destCity ?? this.destCity,
      destLat: destLat ?? this.destLat,
      destLon: destLon ?? this.destLon,
      hasRoute: hasRoute ?? this.hasRoute,
      routeProgress: routeProgress ?? this.routeProgress,
      squawk: squawk,
      category: category ?? this.category,
      provider: provider ?? this.provider,
      lastContactSec: lastContactSec,
    );
  }
}

/// Airport marker rendered on the globe surface.
@immutable
class GlobeAirportPin {
  final String iata;
  final String name;
  final double latitude;
  final double longitude;
  final bool isMajorHub;
  final String? icao3d; // non-null when linked to a detailed 3D Airport model

  const GlobeAirportPin({
    required this.iata,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.isMajorHub = false,
    this.icao3d,
  });

  bool get has3DModel => icao3d != null && icao3d!.isNotEmpty;
}

/// Lightweight camera state shared cleanly between controller and renderer.
@immutable
class GlobeCameraState {
  final double centerLat;
  final double centerLon;
  final double zoom; // 0.72 (far orbit) -> 3.6 (regional focus)
  final bool isAutoRotating;

  const GlobeCameraState({
    required this.centerLat,
    required this.centerLon,
    required this.zoom,
    this.isAutoRotating = false,
  });

  /// Default camera centered squarely over India.
  static const GlobeCameraState overIndia = GlobeCameraState(
    centerLat: 22.5,
    centerLon: 79.0,
    zoom: 1.48,
    isAutoRotating: false,
  );

  GlobeCameraState copyWith({
    double? centerLat,
    double? centerLon,
    double? zoom,
    bool? isAutoRotating,
  }) {
    return GlobeCameraState(
      centerLat: centerLat ?? this.centerLat,
      centerLon: centerLon ?? this.centerLon,
      zoom: zoom ?? this.zoom,
      isAutoRotating: isAutoRotating ?? this.isAutoRotating,
    );
  }
}
