import 'dart:math' as math;
import 'package:intl/intl.dart';
import '../models/models.dart';

double _toRad(double deg) => deg * math.pi / 180.0;

double haversineKm(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371.0;
  final dLat = _toRad(lat2 - lat1);
  final dLon = _toRad(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_toRad(lat1)) * math.cos(_toRad(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return r * c;
}

double bearingDeg(double lat1, double lon1, double lat2, double lon2) {
  final y = math.sin(_toRad(lon2 - lon1)) * math.cos(_toRad(lat2));
  final x = math.cos(_toRad(lat1)) * math.sin(_toRad(lat2)) -
      math.sin(_toRad(lat1)) * math.cos(_toRad(lat2)) * math.cos(_toRad(lon2 - lon1));
  return (math.atan2(y, x) * 180.0 / math.pi + 360.0) % 360.0;
}

String compassDirection(double? deg) {
  if (deg == null || deg.isNaN) return '—';
  const dirs = [
    'N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE',
    'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW',
  ];
  return dirs[(deg / 22.5).round() % 16];
}

int elevationAngleDeg(double groundKm, double? altitudeMeters) {
  final altKm = math.max(0.0, (altitudeMeters ?? 0.0) / 1000.0);
  if (groundKm <= 0.05) return altKm > 0 ? 90 : 0;
  return (math.atan2(altKm, groundKm) * 180.0 / math.pi).round();
}

GeoBounds bboxAroundPoint(double lat, double lon, double radiusKm) {
  final latDelta = radiusKm / 111.32;
  final lonDelta = radiusKm / (111.32 * math.max(0.2, math.cos(_toRad(lat))));
  return GeoBounds(
    lamin: (lat - latDelta).clamp(-85.0, 85.0),
    lamax: (lat + latDelta).clamp(-85.0, 85.0),
    lomin: (lon - lonDelta).clamp(-180.0, 180.0),
    lomax: (lon + lonDelta).clamp(-180.0, 180.0),
  );
}

int? metersToFeet(double? m) => m == null ? null : (m * 3.28084).round();
int? msToKnots(double? ms) => ms == null ? null : (ms * 1.94384).round();
int? msToKmh(double? ms) => ms == null ? null : (ms * 3.6).round();
int? msToFpm(double? ms) => ms == null ? null : (ms * 196.85).round();

String formatFeet(double? m) {
  final ft = metersToFeet(m);
  if (ft == null) return '—';
  return '${NumberFormat('#,###').format(ft)} ft';
}

String formatHm(int unixSec) {
  if (unixSec <= 0) return '—';
  return DateFormat('HH:mm').format(DateTime.fromMillisecondsSinceEpoch(unixSec * 1000));
}

String formatDateHm(int unixSec) {
  if (unixSec <= 0) return '—';
  return DateFormat('MMM d HH:mm').format(DateTime.fromMillisecondsSinceEpoch(unixSec * 1000));
}

String formatRelativeSec(int unixSec) {
  if (unixSec <= 0) return 'Unknown';
  final diff = math.max(0, (DateTime.now().millisecondsSinceEpoch ~/ 1000) - unixSec);
  if (diff < 10) return 'Just now';
  if (diff < 60) return '${diff}s ago';
  if (diff < 3600) return '${diff ~/ 60}m ago';
  return '${diff ~/ 3600}h ago';
}

String formatDurationSec(int seconds) {
  if (seconds <= 0) return '0m';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (h == 0) return '${m}m';
  return '${h}h ${m.toString().padLeft(2, '0')}m';
}

String positionSourceLabel(int src) {
  switch (src) {
    case 0:
      return 'ADS-B';
    case 1:
      return 'ASTERIX';
    case 2:
      return 'MLAT';
    case 3:
      return 'FLARM';
    default:
      return 'Unknown';
  }
}

String weatherCodeLabel(int? code) {
  if (code == null) return 'Unavailable';
  if (code == 0) return 'Clear Sky';
  if (code <= 3) return 'Partly Cloudy';
  if (code <= 48) return 'Fog / Haze';
  if (code <= 57) return 'Drizzle';
  if (code <= 67) return 'Rain';
  if (code <= 77) return 'Snow';
  if (code <= 82) return 'Showers';
  if (code <= 99) return 'Thunderstorm';
  return 'Variable';
}

/// Forward dead-reckoning projection along true heading (degrees) and ground speed (m/s).
/// Keeps aircraft moving smoothly between live ADS-B refreshes.
({double lat, double lon}) deadReckonPoint(
  double lat,
  double lon,
  double? headingDeg,
  double? velocityMs,
  double elapsedSec,
) {
  if (headingDeg == null ||
      velocityMs == null ||
      headingDeg.isNaN ||
      velocityMs.isNaN ||
      velocityMs < 1.5 ||
      elapsedSec <= 0) {
    return (lat: lat, lon: lon);
  }
  final dt = elapsedSec.clamp(0.0, 45.0);
  final distM = velocityMs * dt;
  final ang = distM / 6371000.0;
  final brng = _toRad(headingDeg);
  final phi1 = _toRad(lat);
  final lam1 = _toRad(lon);
  final sinPhi1 = math.sin(phi1);
  final cosPhi1 = math.cos(phi1);
  final sinAng = math.sin(ang);
  final cosAng = math.cos(ang);

  final sinPhi2 = (sinPhi1 * cosAng + cosPhi1 * sinAng * math.cos(brng)).clamp(-1.0, 1.0);
  final phi2 = math.asin(sinPhi2);
  final lam2 = lam1 + math.atan2(math.sin(brng) * sinAng * cosPhi1, cosAng - sinPhi1 * math.sin(phi2));

  return (
    lat: phi2 * 180.0 / math.pi,
    lon: ((lam2 * 180.0 / math.pi + 540.0) % 360.0) - 180.0,
  );
}

enum FlightPhaseKey {
  parked,
  taxiing,
  rollout,
  takingOff,
  climbing,
  cruising,
  descending,
  approaching,
  landing,
}

class FlightPhaseInfo {
  final FlightPhaseKey key;
  final String label;
  final String shortLabel;
  final int colorHex;
  final bool needsGroundSpot;

  const FlightPhaseInfo({
    required this.key,
    required this.label,
    required this.shortLabel,
    required this.colorHex,
    required this.needsGroundSpot,
  });
}

FlightPhaseInfo computeFlightPhase({
  required bool onGround,
  double? velocityMs,
  double? baroAltitudeM,
  double? verticalRateMs,
}) {
  final spd = velocityMs ?? 0.0;
  final alt = baroAltitudeM;
  final vRate = verticalRateMs ?? 0.0;

  if (onGround) {
    if (spd < 2.2) {
      return const FlightPhaseInfo(
        key: FlightPhaseKey.parked,
        label: 'Parked / Grounded',
        shortLabel: 'Parked',
        colorHex: 0xFF64748B,
        needsGroundSpot: true,
      );
    }
    if (spd < 18.0) {
      return const FlightPhaseInfo(
        key: FlightPhaseKey.taxiing,
        label: 'Taxiing at Airport',
        shortLabel: 'Taxiing',
        colorHex: 0xFFD97706,
        needsGroundSpot: true,
      );
    }
    return const FlightPhaseInfo(
      key: FlightPhaseKey.rollout,
      label: 'Takeoff / Landing Roll',
      shortLabel: 'Runway',
      colorHex: 0xFFB45309,
      needsGroundSpot: true,
    );
  }

  if (alt != null && alt < 900 && vRate < -1.2) {
    return const FlightPhaseInfo(
      key: FlightPhaseKey.landing,
      label: 'Landing (Final Approach)',
      shortLabel: 'Landing',
      colorHex: 0xFF0284C7,
      needsGroundSpot: true,
    );
  }
  if (alt != null && alt < 1800 && vRate < -0.9) {
    return const FlightPhaseInfo(
      key: FlightPhaseKey.approaching,
      label: 'Approaching Airport',
      shortLabel: 'Approach',
      colorHex: 0xFF0284C7,
      needsGroundSpot: true,
    );
  }
  if (alt != null && alt < 1500 && vRate > 2.0) {
    return const FlightPhaseInfo(
      key: FlightPhaseKey.takingOff,
      label: 'Taking Off',
      shortLabel: 'Takeoff',
      colorHex: 0xFF059669,
      needsGroundSpot: true,
    );
  }
  if (vRate > 2.0) {
    return const FlightPhaseInfo(
      key: FlightPhaseKey.climbing,
      label: 'Climbing',
      shortLabel: 'Climb',
      colorHex: 0xFF059669,
      needsGroundSpot: false,
    );
  }
  if (vRate < -2.0) {
    return const FlightPhaseInfo(
      key: FlightPhaseKey.descending,
      label: 'Descending',
      shortLabel: 'Descent',
      colorHex: 0xFF0284C7,
      needsGroundSpot: false,
    );
  }
  return const FlightPhaseInfo(
    key: FlightPhaseKey.cruising,
    label: 'Cruising',
    shortLabel: 'Cruise',
    colorHex: 0xFF0B1F4D,
    needsGroundSpot: false,
  );
}

class FlyoverMetrics {
  final double groundKm;
  final double slantKm;
  final double altAboveUserM;
  final int elevationDeg;
  final double bearingDeg;
  final bool isOverhead;
  final bool isApproaching;

  const FlyoverMetrics({
    required this.groundKm,
    required this.slantKm,
    required this.altAboveUserM,
    required this.elevationDeg,
    required this.bearingDeg,
    required this.isOverhead,
    required this.isApproaching,
  });
}

FlyoverMetrics computeFlyoverMetrics({
  required double userLat,
  required double userLon,
  required double? userAltM,
  required double acLat,
  required double acLon,
  required double? acBaroAltM,
  double? acGeoAltM,
  double? acTrackDeg,
}) {
  final groundKm = haversineKm(userLat, userLon, acLat, acLon);
  final acAlt = acGeoAltM ?? acBaroAltM ?? 0.0;
  final uAlt = userAltM ?? 0.0;
  final altAboveUserM = math.max(0.0, acAlt - uAlt);
  final altAboveKm = altAboveUserM / 1000.0;
  final slantKm = math.sqrt(groundKm * groundKm + altAboveKm * altAboveKm);
  final elevDeg = groundKm <= 0.05
      ? (altAboveUserM > 15 ? 90 : 0)
      : (math.atan2(altAboveKm, groundKm) * 180.0 / math.pi).round();
  final brg = bearingDeg(userLat, userLon, acLat, acLon);

  var approaching = false;
  if (acTrackDeg != null && !acTrackDeg.isNaN) {
    final acToUser = bearingDeg(acLat, acLon, userLat, userLon);
    final diff = (((acToUser - acTrackDeg + 540.0) % 360.0) - 180.0).abs();
    approaching = diff <= 55.0 && groundKm <= 65.0;
  }

  return FlyoverMetrics(
    groundKm: groundKm,
    slantKm: slantKm,
    altAboveUserM: altAboveUserM,
    elevationDeg: elevDeg,
    bearingDeg: brg,
    isOverhead: elevDeg >= 22 || groundKm <= 10.0,
    isApproaching: approaching,
  );
}

const Map<String, String> _icaoAirlines = {
  'AIC': 'Air India',
  'IGO': 'IndiGo',
  'VTI': 'Vistara',
  'SEJ': 'SpiceJet',
  'AKJ': 'Akasa Air',
  'AIX': 'Air India Express',
  'BAW': 'British Airways',
  'SHT': 'British Airways Shuttle',
  'EZY': 'easyJet',
  'EJU': 'easyJet Europe',
  'EZS': 'easyJet Switzerland',
  'RYR': 'Ryanair',
  'RUK': 'Ryanair UK',
  'VIR': 'Virgin Atlantic',
  'DLH': 'Lufthansa',
  'CLH': 'Lufthansa CityLine',
  'EWG': 'Eurowings',
  'AFR': 'Air France',
  'KLM': 'KLM Royal Dutch',
  'TRA': 'Transavia',
  'SWR': 'SWISS',
  'AUA': 'Austrian Airlines',
  'BEL': 'Brussels Airlines',
  'IBE': 'Iberia',
  'VLG': 'Vueling',
  'TAP': 'TAP Air Portugal',
  'ITY': 'ITA Airways',
  'SAS': 'Scandinavian Airlines',
  'FIN': 'Finnair',
  'NAX': 'Norwegian',
  'ICE': 'Icelandair',
  'EIN': 'Aer Lingus',
  'LOT': 'LOT Polish Airlines',
  'THY': 'Turkish Airlines',
  'PGT': 'Pegasus Airlines',
  'UAE': 'Emirates',
  'QTR': 'Qatar Airways',
  'ETD': 'Etihad Airways',
  'GFA': 'Gulf Air',
  'OMA': 'Oman Air',
  'FDB': 'flydubai',
  'ABY': 'Air Arabia',
  'SVA': 'Saudia',
  'RJA': 'Royal Jordanian',
  'KAC': 'Kuwait Airways',
  'ELY': 'El Al',
  'MSR': 'EgyptAir',
  'ETH': 'Ethiopian Airlines',
  'KQA': 'Kenya Airways',
  'SAA': 'South African Airways',
  'RAM': 'Royal Air Maroc',
  'SIA': 'Singapore Airlines',
  'TGW': 'Scoot',
  'MAS': 'Malaysia Airlines',
  'AXM': 'AirAsia',
  'THA': 'Thai Airways',
  'VJC': 'VietJet Air',
  'HVN': 'Vietnam Airlines',
  'GIA': 'Garuda Indonesia',
  'PAL': 'Philippine Airlines',
  'CPA': 'Cathay Pacific',
  'ANA': 'All Nippon Airways',
  'JAL': 'Japan Airlines',
  'KAL': 'Korean Air',
  'AAR': 'Asiana Airlines',
  'CCA': 'Air China',
  'CES': 'China Eastern',
  'CSN': 'China Southern',
  'CHH': 'Hainan Airlines',
  'EVA': 'EVA Air',
  'CAL': 'China Airlines',
  'QFA': 'Qantas',
  'JST': 'Jetstar',
  'VOZ': 'Virgin Australia',
  'ANZ': 'Air New Zealand',
  'AAL': 'American Airlines',
  'DAL': 'Delta Air Lines',
  'UAL': 'United Airlines',
  'SWA': 'Southwest Airlines',
  'JBU': 'JetBlue',
  'ASA': 'Alaska Airlines',
  'NKS': 'Spirit Airlines',
  'FFT': 'Frontier Airlines',
  'HAL': 'Hawaiian Airlines',
  'ACA': 'Air Canada',
  'WJA': 'WestJet',
  'TSC': 'Air Transat',
  'AMX': 'Aeromexico',
  'AVA': 'Avianca',
  'CMP': 'Copa Airlines',
  'LAN': 'LATAM Airlines',
  'TAM': 'LATAM Brasil',
  'AZU': 'Azul Brazilian',
  'FDX': 'FedEx Express',
  'UPS': 'UPS Airlines',
  'GTI': 'Atlas Air',
  'CLX': 'Cargolux',
  'BOX': 'AeroLogic',
  'DHK': 'DHL Air',
};

const Map<String, String> _iataAirlines = {
  '6E': 'IndiGo',
  'AI': 'Air India',
  'IX': 'Air India Express',
  'UK': 'Vistara',
  'SG': 'SpiceJet',
  'QP': 'Akasa Air',
  'BA': 'British Airways',
  'VS': 'Virgin Atlantic',
  'U2': 'easyJet',
  'FR': 'Ryanair',
  'LH': 'Lufthansa',
  'AF': 'Air France',
  'KL': 'KLM Royal Dutch',
  'LX': 'SWISS',
  'EK': 'Emirates',
  'QR': 'Qatar Airways',
  'EY': 'Etihad Airways',
  'FZ': 'flydubai',
  'TK': 'Turkish Airlines',
  'SQ': 'Singapore Airlines',
  'CX': 'Cathay Pacific',
  'NH': 'All Nippon Airways',
  'JL': 'Japan Airlines',
  'KE': 'Korean Air',
  'QF': 'Qantas',
  'AA': 'American Airlines',
  'DL': 'Delta Air Lines',
  'UA': 'United Airlines',
  'WN': 'Southwest Airlines',
  'B6': 'JetBlue',
  'AS': 'Alaska Airlines',
  'AC': 'Air Canada',
  'ET': 'Ethiopian Airlines',
};

({String name, String code}) guessAirlineFromCallsign(
  String? callsign, {
  String? ownerFallback,
  String? countryFallback,
}) {
  final cleanOwner = ownerFallback?.trim();
  if (cleanOwner != null && cleanOwner.length > 1) {
    final code = (callsign?.trim().isNotEmpty == true ? callsign!.trim() : cleanOwner);
    return (
      name: cleanOwner,
      code: code.substring(0, math.min(3, code.length)).toUpperCase(),
    );
  }
  final cs = (callsign ?? '').trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (cs.length >= 3) {
    final p3 = cs.substring(0, 3);
    if (_icaoAirlines.containsKey(p3)) {
      return (name: _icaoAirlines[p3]!, code: p3);
    }
  }
  if (cs.length >= 2) {
    final p2 = cs.substring(0, 2);
    if (_iataAirlines.containsKey(p2)) {
      return (name: _iataAirlines[p2]!, code: p2);
    }
  }
  final country = countryFallback?.trim();
  if (country != null && country.isNotEmpty) {
    return (
      name: '$country Traffic',
      code: cs.isNotEmpty ? cs.substring(0, math.min(3, cs.length)) : 'FLT',
    );
  }
  return (
    name: 'Air Traffic',
    code: cs.isNotEmpty ? cs.substring(0, math.min(3, cs.length)) : 'FLT',
  );
}

class ApproachPrediction {
  final FlyoverMetrics metrics;
  final String predictedAirline;
  final String airlineCode;
  final String phaseGuess;
  final bool isLikelyIncoming;
  final bool isDescendingApproach;
  final double closestApproachKm;
  final int? etaMinutes;
  final double? headingDiffDeg;
  final double score;

  const ApproachPrediction({
    required this.metrics,
    required this.predictedAirline,
    required this.airlineCode,
    required this.phaseGuess,
    required this.isLikelyIncoming,
    required this.isDescendingApproach,
    required this.closestApproachKm,
    required this.etaMinutes,
    required this.headingDiffDeg,
    required this.score,
  });
}

ApproachPrediction predictApproachToUser({
  required double userLat,
  required double userLon,
  required double? userAltM,
  required double acLat,
  required double acLon,
  required double? acBaroAltM,
  double? acGeoAltM,
  double? acTrackDeg,
  double? velocityMs,
  double? verticalRateMs,
  bool onGround = false,
  String? callsign,
  String? owner,
  String? originCountry,
}) {
  final metrics = computeFlyoverMetrics(
    userLat: userLat,
    userLon: userLon,
    userAltM: userAltM,
    acLat: acLat,
    acLon: acLon,
    acBaroAltM: acBaroAltM,
    acGeoAltM: acGeoAltM,
    acTrackDeg: acTrackDeg,
  );
  final airline = guessAirlineFromCallsign(
    callsign,
    ownerFallback: owner,
    countryFallback: originCountry,
  );
  final altM = acGeoAltM ?? acBaroAltM ?? 0.0;
  final vRate = verticalRateMs ?? 0.0;
  final spd = velocityMs ?? 0.0;

  double? headingDiffDeg;
  var closestApproachKm = metrics.groundKm;
  int? etaMinutes;

  if (acTrackDeg != null && !acTrackDeg.isNaN) {
    final acToUser = bearingDeg(acLat, acLon, userLat, userLon);
    final diff = (((acToUser - acTrackDeg + 540.0) % 360.0) - 180.0).abs();
    headingDiffDeg = diff;
    closestApproachKm = metrics.groundKm * math.sin(_toRad(diff.clamp(0.0, 90.0)));
    if (diff < 82.0 && spd > 20.0) {
      final closingKm = metrics.groundKm * math.cos(_toRad(diff));
      etaMinutes = math.max(0, ((closingKm * 1000.0) / spd / 60.0).round());
    }
  }

  final isInbound = headingDiffDeg != null && headingDiffDeg <= 55.0;
  final isDescending = !onGround && altM < 4200.0 && vRate < -1.1;
  final isLikelyIncoming = !onGround &&
      ((isInbound && metrics.groundKm <= 75.0) ||
          metrics.isOverhead ||
          (isDescending && metrics.groundKm <= 45.0));

  var phaseGuess = 'Passing Nearby';
  if (isDescending && (isInbound || metrics.groundKm <= 28.0)) {
    phaseGuess = altM < 1400.0 ? 'Final Approach Guess' : 'Descending Approach';
  } else if (!onGround && altM < 3200.0 && vRate > 2.2) {
    phaseGuess = 'Climbing Departure';
  } else if (metrics.isOverhead) {
    phaseGuess = 'Flying Overhead';
  } else if (isInbound && closestApproachKm <= 22.0) {
    phaseGuess = 'Heading Toward You';
  } else if (isInbound) {
    phaseGuess = 'Inbound Track';
  }

  var score = math.max(0.0, 95.0 - metrics.slantKm);
  if (isInbound) score += 45.0 - (headingDiffDeg ?? 45.0) * 0.5;
  if (isDescending) score += 26.0;
  if (metrics.isOverhead) score += 22.0;
  if (etaMinutes != null && etaMinutes <= 12) score += 18.0;

  return ApproachPrediction(
    metrics: metrics,
    predictedAirline: airline.name,
    airlineCode: airline.code,
    phaseGuess: phaseGuess,
    isLikelyIncoming: isLikelyIncoming,
    isDescendingApproach: isDescending,
    closestApproachKm: closestApproachKm,
    etaMinutes: etaMinutes,
    headingDiffDeg: headingDiffDeg,
    score: score,
  );
}


