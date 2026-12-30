import 'dart:convert';

class AircraftState {
  final String icao24;
  final String? callsign;
  final String originCountry;
  final int? timePosition;
  final int lastContact;
  final double? longitude;
  final double? latitude;
  final double? baroAltitude;
  final bool onGround;
  final double? velocity;
  final double? trueTrack;
  final double? verticalRate;
  final double? geoAltitude;
  final String? squawk;
  final bool spi;
  final int positionSource;
  final String? registration;
  final String? typeCode;

  const AircraftState({
    required this.icao24,
    this.callsign,
    required this.originCountry,
    this.timePosition,
    required this.lastContact,
    this.longitude,
    this.latitude,
    this.baroAltitude,
    required this.onGround,
    this.velocity,
    this.trueTrack,
    this.verticalRate,
    this.geoAltitude,
    this.squawk,
    this.spi = false,
    this.positionSource = 0,
    this.registration,
    this.typeCode,
  });

  String get displayName => (callsign != null && callsign!.isNotEmpty)
      ? callsign!
      : icao24.toUpperCase();

  factory AircraftState.fromVector(List<dynamic> row) {
    double? toD(dynamic v) => v is num ? v.toDouble() : null;
    int? toI(dynamic v) => v is num ? v.toInt() : null;
    final cs = row.length > 1 && row[1] is String ? (row[1] as String).trim() : '';
    return AircraftState(
      icao24: row.isNotEmpty && row[0] is String ? (row[0] as String).toLowerCase() : '',
      callsign: cs.isEmpty ? null : cs,
      originCountry: row.length > 2 && row[2] is String ? row[2] as String : 'Unknown',
      timePosition: row.length > 3 ? toI(row[3]) : null,
      lastContact: row.length > 4 ? (toI(row[4]) ?? 0) : 0,
      longitude: row.length > 5 ? toD(row[5]) : null,
      latitude: row.length > 6 ? toD(row[6]) : null,
      baroAltitude: row.length > 7 ? toD(row[7]) : null,
      onGround: row.length > 8 && row[8] == true,
      velocity: row.length > 9 ? toD(row[9]) : null,
      trueTrack: row.length > 10 ? toD(row[10]) : null,
      verticalRate: row.length > 11 ? toD(row[11]) : null,
      geoAltitude: row.length > 13 ? toD(row[13]) : null,
      squawk: row.length > 14 && row[14] is String ? row[14] as String : null,
      spi: row.length > 15 && row[15] == true,
      positionSource: row.length > 16 ? (toI(row[16]) ?? 0) : 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'icao24': icao24,
        'callsign': callsign,
        'originCountry': originCountry,
        'timePosition': timePosition,
        'lastContact': lastContact,
        'longitude': longitude,
        'latitude': latitude,
        'baroAltitude': baroAltitude,
        'onGround': onGround,
        'velocity': velocity,
        'trueTrack': trueTrack,
        'verticalRate': verticalRate,
        'geoAltitude': geoAltitude,
        'squawk': squawk,
        'spi': spi,
        'positionSource': positionSource,
        'registration': registration,
        'typeCode': typeCode,
      };

  factory AircraftState.fromJson(Map<String, dynamic> j) => AircraftState(
        icao24: j['icao24'] as String? ?? '',
        callsign: j['callsign'] as String?,
        originCountry: j['originCountry'] as String? ?? 'Unknown',
        timePosition: j['timePosition'] as int?,
        lastContact: j['lastContact'] as int? ?? 0,
        longitude: (j['longitude'] as num?)?.toDouble(),
        latitude: (j['latitude'] as num?)?.toDouble(),
        baroAltitude: (j['baroAltitude'] as num?)?.toDouble(),
        onGround: j['onGround'] as bool? ?? false,
        velocity: (j['velocity'] as num?)?.toDouble(),
        trueTrack: (j['trueTrack'] as num?)?.toDouble(),
        verticalRate: (j['verticalRate'] as num?)?.toDouble(),
        geoAltitude: (j['geoAltitude'] as num?)?.toDouble(),
        squawk: j['squawk'] as String?,
        spi: j['spi'] as bool? ?? false,
        positionSource: j['positionSource'] as int? ?? 0,
        registration: j['registration'] as String?,
        typeCode: j['typeCode'] as String?,
      );
}

class TrackWaypoint {
  final int time;
  final double latitude;
  final double longitude;
  final double? baroAltitude;
  final double? trueTrack;
  final bool onGround;

  const TrackWaypoint({
    required this.time,
    required this.latitude,
    required this.longitude,
    this.baroAltitude,
    this.trueTrack,
    this.onGround = false,
  });

  factory TrackWaypoint.fromVector(List<dynamic> p) => TrackWaypoint(
        time: p[0] is num ? (p[0] as num).toInt() : 0,
        latitude: (p[1] as num).toDouble(),
        longitude: (p[2] as num).toDouble(),
        baroAltitude: p.length > 3 && p[3] is num ? (p[3] as num).toDouble() : null,
        trueTrack: p.length > 4 && p[4] is num ? (p[4] as num).toDouble() : null,
        onGround: p.length > 5 && p[5] == true,
      );

  Map<String, dynamic> toJson() => {
        'time': time,
        'latitude': latitude,
        'longitude': longitude,
        'baroAltitude': baroAltitude,
        'trueTrack': trueTrack,
        'onGround': onGround,
      };

  factory TrackWaypoint.fromJson(Map<String, dynamic> j) => TrackWaypoint(
        time: j['time'] as int? ?? 0,
        latitude: (j['latitude'] as num).toDouble(),
        longitude: (j['longitude'] as num).toDouble(),
        baroAltitude: (j['baroAltitude'] as num?)?.toDouble(),
        trueTrack: (j['trueTrack'] as num?)?.toDouble(),
        onGround: j['onGround'] as bool? ?? false,
      );
}

class OpenSkyFlight {
  final String icao24;
  final int firstSeen;
  final String? estDepartureAirport;
  final int lastSeen;
  final String? estArrivalAirport;
  final String? callsign;
  final String? typeCode;
  final String? registration;
  final int? altitudeFt;
  final int? speedKts;
  final int? verticalRateFpm;
  final String? statusLabel;
  final String? source;
  final bool isLive;

  const OpenSkyFlight({
    required this.icao24,
    required this.firstSeen,
    this.estDepartureAirport,
    required this.lastSeen,
    this.estArrivalAirport,
    this.callsign,
    this.typeCode,
    this.registration,
    this.altitudeFt,
    this.speedKts,
    this.verticalRateFpm,
    this.statusLabel,
    this.source,
    this.isLive = false,
  });

  factory OpenSkyFlight.fromJson(Map<String, dynamic> j) => OpenSkyFlight(
        icao24: (j['icao24'] as String? ?? '').toLowerCase(),
        firstSeen: (j['firstSeen'] as num?)?.toInt() ?? 0,
        estDepartureAirport: j['estDepartureAirport'] as String?,
        lastSeen: (j['lastSeen'] as num?)?.toInt() ?? 0,
        estArrivalAirport: j['estArrivalAirport'] as String?,
        callsign: (j['callsign'] as String?)?.trim(),
        typeCode: j['typeCode'] as String?,
        registration: j['registration'] as String?,
        altitudeFt: (j['altitudeFt'] as num?)?.toInt(),
        speedKts: (j['speedKts'] as num?)?.toInt(),
        verticalRateFpm: (j['verticalRateFpm'] as num?)?.toInt(),
        statusLabel: j['statusLabel'] as String?,
        source: j['source'] as String?,
        isLive: j['isLive'] as bool? ?? false,
      );
}

class WeatherCurrent {
  final double temperatureC;
  final int humidity;
  final int weatherCode;
  final double windSpeedKn;
  final double windDirection;

  const WeatherCurrent({
    required this.temperatureC,
    required this.humidity,
    required this.weatherCode,
    required this.windSpeedKn,
    required this.windDirection,
  });

  factory WeatherCurrent.fromOpenMeteo(Map<String, dynamic> j) {
    final c = j['current'] as Map<String, dynamic>;
    return WeatherCurrent(
      temperatureC: (c['temperature_2m'] as num).toDouble(),
      humidity: (c['relative_humidity_2m'] as num?)?.toInt() ?? 0,
      weatherCode: (c['weather_code'] as num?)?.toInt() ?? 0,
      windSpeedKn: (c['wind_speed_10m'] as num?)?.toDouble() ?? 0,
      windDirection: (c['wind_direction_10m'] as num?)?.toDouble() ?? 0,
    );
  }
}

class BoardingPass {
  final String id;
  final String pnr;
  final String callsign;
  final String flightNumber;
  final String airline;
  final String passengerLastName;
  final String originIata;
  final String originIcao;
  final String originCity;
  final String destIata;
  final String destIcao;
  final String destCity;
  final String terminal;
  final String gate;
  final String seat;
  final String group;
  final DateTime arrivalTime;
  final String aircraftType;
  final String cabin;
  final String carousel;

  const BoardingPass({
    required this.id,
    required this.pnr,
    required this.callsign,
    required this.flightNumber,
    required this.airline,
    required this.passengerLastName,
    required this.originIata,
    required this.originIcao,
    required this.originCity,
    required this.destIata,
    required this.destIcao,
    required this.destCity,
    required this.terminal,
    required this.gate,
    required this.seat,
    required this.group,
    required this.arrivalTime,
    required this.aircraftType,
    required this.cabin,
    required this.carousel,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'pnr': pnr,
        'callsign': callsign,
        'flightNumber': flightNumber,
        'airline': airline,
        'passengerLastName': passengerLastName,
        'originIata': originIata,
        'originIcao': originIcao,
        'originCity': originCity,
        'destIata': destIata,
        'destIcao': destIcao,
        'destCity': destCity,
        'terminal': terminal,
        'gate': gate,
        'seat': seat,
        'group': group,
        'arrivalIso': arrivalTime.toIso8601String(),
        'aircraftType': aircraftType,
        'cabin': cabin,
        'carousel': carousel,
      };

  factory BoardingPass.fromJson(Map<String, dynamic> j) => BoardingPass(
        id: j['id'] as String,
        pnr: j['pnr'] as String,
        callsign: j['callsign'] as String,
        flightNumber: j['flightNumber'] as String,
        airline: j['airline'] as String,
        passengerLastName: j['passengerLastName'] as String,
        originIata: j['originIata'] as String,
        originIcao: j['originIcao'] as String,
        originCity: j['originCity'] as String,
        destIata: j['destIata'] as String,
        destIcao: j['destIcao'] as String,
        destCity: j['destCity'] as String,
        terminal: j['terminal'] as String,
        gate: j['gate'] as String,
        seat: j['seat'] as String,
        group: j['group'] as String,
        arrivalTime: DateTime.parse(j['arrivalIso'] as String),
        aircraftType: j['aircraftType'] as String,
        cabin: j['cabin'] as String,
        carousel: j['carousel'] as String,
      );
}

class CachedOfflineFlight {
  final String id;
  final int cachedAtMs;
  final AircraftState state;
  final List<TrackWaypoint> track;

  const CachedOfflineFlight({
    required this.id,
    required this.cachedAtMs,
    required this.state,
    required this.track,
  });

  String encode() => jsonEncode({
        'id': id,
        'cachedAtMs': cachedAtMs,
        'state': state.toJson(),
        'track': track.map((t) => t.toJson()).toList(),
      });

  factory CachedOfflineFlight.fromJson(Map<String, dynamic> j) => CachedOfflineFlight(
        id: j['id'] as String,
        cachedAtMs: j['cachedAtMs'] as int,
        state: AircraftState.fromJson(j['state'] as Map<String, dynamic>),
        track: (j['track'] as List<dynamic>)
            .map((e) => TrackWaypoint.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class AirportInfo {
  final String icao;
  final String iata;
  final String name;
  final String city;
  final String country;
  final double lat;
  final double lon;
  final String expressRail;
  final int railMinutes;
  final String hubTier; // 'mega' | 'major' | 'intl'
  final int hubColorValue;
  final int elevationFt;
  final int runways;
  final int terminals;
  final int longestRunwayM;

  const AirportInfo({
    required this.icao,
    required this.iata,
    required this.name,
    required this.city,
    required this.country,
    required this.lat,
    required this.lon,
    required this.expressRail,
    required this.railMinutes,
    required this.hubTier,
    required this.hubColorValue,
    required this.elevationFt,
    required this.runways,
    required this.terminals,
    required this.longestRunwayM,
  });

  String get hubTierLabel {
    switch (hubTier) {
      case 'mega':
        return 'Mega Hub';
      case 'major':
        return 'Major Hub';
      default:
        return 'International';
    }
  }
}

class AirlineInfo {
  final String? name;
  final String? icao;
  final String? iata;
  final String? country;
  final String? radioCallsign;

  const AirlineInfo({
    this.name,
    this.icao,
    this.iata,
    this.country,
    this.radioCallsign,
  });
}

class RouteAirport {
  final String? icao;
  final String? iata;
  final String? name;
  final String? city;
  final String? country;
  final double? lat;
  final double? lon;

  const RouteAirport({
    this.icao,
    this.iata,
    this.name,
    this.city,
    this.country,
    this.lat,
    this.lon,
  });
}

class FlightRouteInfo {
  final String callsign;
  final String? callsignIata;
  final AirlineInfo? airline;
  final RouteAirport? origin;
  final RouteAirport? destination;
  final List<RouteAirport> intermediateStops;

  const FlightRouteInfo({
    required this.callsign,
    this.callsignIata,
    this.airline,
    this.origin,
    this.destination,
    this.intermediateStops = const [],
  });
}

class GeoBounds {
  final double lamin;
  final double lomin;
  final double lamax;
  final double lomax;

  const GeoBounds({
    required this.lamin,
    required this.lomin,
    required this.lamax,
    required this.lomax,
  });
}

class RadarRegion {
  final String id;
  final String label;
  final double lat;
  final double lon;
  final double zoom;
  final GeoBounds bounds;

  const RadarRegion({
    required this.id,
    required this.label,
    required this.lat,
    required this.lon,
    required this.zoom,
    required this.bounds,
  });
}

class RailStop {
  final String name;
  final String subtitle;
  final int offsetMinutes;
  final String platform;
  final double lat;
  final double lon;

  const RailStop({
    required this.name,
    required this.subtitle,
    required this.offsetMinutes,
    required this.platform,
    required this.lat,
    required this.lon,
  });
}

class RailCorridor {
  final String id;
  final String code;
  final String name;
  final String operatorName;
  final int topSpeedKmh;
  final int frequencyMin;
  final String metroConnection;
  final double weatherLat;
  final double weatherLon;
  final String weatherCity;
  final List<RailStop> stops;

  const RailCorridor({
    required this.id,
    required this.code,
    required this.name,
    required this.operatorName,
    required this.topSpeedKmh,
    required this.frequencyMin,
    required this.metroConnection,
    required this.weatherLat,
    required this.weatherLon,
    required this.weatherCity,
    required this.stops,
  });
}

class LiveryAlertItem {
  final String icao24;
  final String callsign;
  final String? registration;
  final String? model;
  final String livery;
  final DateTime detectedAt;

  const LiveryAlertItem({
    required this.icao24,
    required this.callsign,
    this.registration,
    this.model,
    required this.livery,
    required this.detectedAt,
  });
}
