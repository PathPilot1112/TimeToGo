import 'package:flutter/foundation.dart';

/// Immutable aircraft record used by the 3D globe rendering pipeline.
/// Ready to be swapped with Freezed/json_serializable models in Phase 2.
@immutable
class GlobeAircraft {
  final String id;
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
  final String originIata;
  final String originCity;
  final double originLat;
  final double originLon;
  final String destIata;
  final String destCity;
  final double destLat;
  final double destLon;
  final double routeProgress; // 0.0 -> 1.0 along great-circle path
  final String squawk;
  final String category; // 'heavy' | 'airliner' | 'regional' | 'cargo'
  final bool isTestData;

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
    required this.originIata,
    required this.originCity,
    required this.originLat,
    required this.originLon,
    required this.destIata,
    required this.destCity,
    required this.destLat,
    required this.destLon,
    required this.routeProgress,
    required this.squawk,
    this.category = 'airliner',
    this.isTestData = true,
  });

  GlobeAircraft copyWith({
    double? latitude,
    double? longitude,
    double? headingDeg,
    double? routeProgress,
  }) {
    return GlobeAircraft(
      id: id,
      callsign: callsign,
      registration: registration,
      airline: airline,
      aircraftModel: aircraftModel,
      typeCode: typeCode,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      altitudeFt: altitudeFt,
      groundSpeedKts: groundSpeedKts,
      headingDeg: headingDeg ?? this.headingDeg,
      verticalSpeedFpm: verticalSpeedFpm,
      originIata: originIata,
      originCity: originCity,
      originLat: originLat,
      originLon: originLon,
      destIata: destIata,
      destCity: destCity,
      destLat: destLat,
      destLon: destLon,
      routeProgress: routeProgress ?? this.routeProgress,
      squawk: squawk,
      category: category,
      isTestData: isTestData,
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

  const GlobeAirportPin({
    required this.iata,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.isMajorHub = false,
  });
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

  /// Default Phase 1 camera centered squarely over India.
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
