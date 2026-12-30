export function toRad(deg: number): number {
  return (deg * Math.PI) / 180;
}

export function haversineKm(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const R = 6371;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) * Math.sin(dLon / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return R * c;
}

export function bearingDeg(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const y = Math.sin(toRad(lon2 - lon1)) * Math.cos(toRad(lat2));
  const x =
    Math.cos(toRad(lat1)) * Math.sin(toRad(lat2)) -
    Math.sin(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.cos(toRad(lon2 - lon1));
  return ((Math.atan2(y, x) * 180) / Math.PI + 360) % 360;
}

export function compassDirection(deg: number | null): string {
  if (deg === null || !Number.isFinite(deg)) return '—';
  const dirs = ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW'];
  return dirs[Math.round(deg / 22.5) % 16];
}

export function elevationAngleDeg(groundKm: number, altitudeMeters: number | null): number {
  const altKm = Math.max(0, (altitudeMeters ?? 0) / 1000);
  if (groundKm <= 0.05) return altKm > 0 ? 90 : 0;
  return Math.round((Math.atan2(altKm, groundKm) * 180) / Math.PI);
}

export function metersToFeet(m: number | null): number | null {
  if (m === null || !Number.isFinite(m)) return null;
  return Math.round(m * 3.28084);
}

export function msToKnots(ms: number | null): number | null {
  if (ms === null || !Number.isFinite(ms)) return null;
  return Math.round(ms * 1.94384);
}

export function msToKmh(ms: number | null): number | null {
  if (ms === null || !Number.isFinite(ms)) return null;
  return Math.round(ms * 3.6);
}

export function msToFpm(ms: number | null): number | null {
  if (ms === null || !Number.isFinite(ms)) return null;
  return Math.round(ms * 196.85);
}

export function formatUtcTime(unixSec: number | null | undefined): string {
  if (!unixSec) return '—';
  return new Date(unixSec * 1000).toLocaleTimeString([], {
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  });
}

export function formatClockUtc(unixSec: number | null | undefined): string {
  if (!unixSec) return '—';
  const d = new Date(unixSec * 1000);
  const hh = String(d.getUTCHours()).padStart(2, '0');
  const mm = String(d.getUTCMinutes()).padStart(2, '0');
  return `${hh}:${mm} UTC`;
}

export function formatShortDateTime(unixSec: number | null | undefined): string {
  if (!unixSec) return '—';
  return new Date(unixSec * 1000).toLocaleString([], {
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  });
}

export function airportTypeLabel(type: string): string {
  switch (type) {
    case 'large_airport':
      return 'Major International Airport';
    case 'medium_airport':
      return 'Regional / Medium Airport';
    case 'small_airport':
      return 'Local / Commercial Airfield';
    default:
      return 'Airport';
  }
}

export function formatDistanceKm(km: number): string {
  if (!Number.isFinite(km)) return '—';
  if (km < 1) return `${Math.round(km * 1000)} m`;
  if (km < 100) return `${km.toFixed(1)} km`;
  return `${Math.round(km).toLocaleString()} km`;
}

export function formatRelativeSeconds(unixSec: number | null | undefined): string {
  if (!unixSec) return 'Unknown';
  const diff = Math.max(0, Math.floor(Date.now() / 1000 - unixSec));
  if (diff < 10) return 'Just now';
  if (diff < 60) return `${diff}s ago`;
  if (diff < 3600) return `${Math.floor(diff / 60)}m ago`;
  return `${Math.floor(diff / 3600)}h ago`;
}

export function positionSourceLabel(src: number): string {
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

export function weatherCodeLabel(code: number | undefined): string {
  if (code === undefined) return 'Unavailable';
  if (code === 0) return 'Clear Sky';
  if (code <= 3) return 'Partly Cloudy';
  if (code <= 48) return 'Fog / Haze';
  if (code <= 57) return 'Drizzle';
  if (code <= 67) return 'Rain';
  if (code <= 77) return 'Snow';
  if (code <= 82) return 'Showers';
  if (code <= 99) return 'Thunderstorm';
  return 'Variable';
}

export function bboxAroundPoint(lat: number, lon: number, radiusKm: number): {
  lamin: number;
  lamax: number;
  lomin: number;
  lomax: number;
} {
  const latDelta = radiusKm / 111.32;
  const lonDelta = radiusKm / (111.32 * Math.max(0.2, Math.cos(toRad(lat))));
  return {
    lamin: Math.max(-85, lat - latDelta),
    lamax: Math.min(85, lat + latDelta),
    lomin: Math.max(-180, lon - lonDelta),
    lomax: Math.min(180, lon + lonDelta),
  };
}

export function formatDuration(seconds: number): string {
  if (!Number.isFinite(seconds) || seconds <= 0) return '0m';
  const h = Math.floor(seconds / 3600);
  const m = Math.floor((seconds % 3600) / 60);
  if (h === 0) return `${m}m`;
  return `${h}h ${String(m).padStart(2, '0')}m`;
}

/**
 * Forward dead-reckoning projection along true heading (degrees) and ground speed (m/s).
 * Used to smoothly animate live aircraft continuously between ADS-B refreshes.
 */
export function deadReckonPoint(
  lat: number,
  lon: number,
  headingDeg: number | null,
  velocityMs: number | null,
  elapsedSec: number
): [number, number] {
  if (
    headingDeg === null ||
    velocityMs === null ||
    !Number.isFinite(headingDeg) ||
    !Number.isFinite(velocityMs) ||
    velocityMs < 1.5 ||
    elapsedSec <= 0
  ) {
    return [lat, lon];
  }
  const dt = Math.min(elapsedSec, 45);
  const distM = velocityMs * dt;
  const ang = distM / 6371000;
  const brng = toRad(headingDeg);
  const phi1 = toRad(lat);
  const lam1 = toRad(lon);
  const sinPhi1 = Math.sin(phi1);
  const cosPhi1 = Math.cos(phi1);
  const sinAng = Math.sin(ang);
  const cosAng = Math.cos(ang);

  const sinPhi2 = sinPhi1 * cosAng + cosPhi1 * sinAng * Math.cos(brng);
  const phi2 = Math.asin(Math.max(-1, Math.min(1, sinPhi2)));
  const lam2 = lam1 + Math.atan2(Math.sin(brng) * sinAng * cosPhi1, cosAng - sinPhi1 * Math.sin(phi2));

  return [(phi2 * 180) / Math.PI, (((lam2 * 180) / Math.PI + 540) % 360) - 180];
}

export type FlightPhaseKey =
  | 'parked'
  | 'taxiing'
  | 'rollout'
  | 'takingOff'
  | 'climbing'
  | 'cruising'
  | 'descending'
  | 'approaching'
  | 'landing';

export interface FlightPhaseInfo {
  key: FlightPhaseKey;
  label: string;
  shortLabel: string;
  color: string;
  needsGroundSpot: boolean;
}

export function computeFlightPhase(params: {
  onGround: boolean;
  velocityMs: number | null;
  baroAltitudeM: number | null;
  verticalRateMs: number | null;
}): FlightPhaseInfo {
  const spd = params.velocityMs ?? 0;
  const alt = params.baroAltitudeM;
  const vRate = params.verticalRateMs ?? 0;

  if (params.onGround) {
    if (spd < 2.2) {
      return {
        key: 'parked',
        label: 'Parked / Grounded',
        shortLabel: 'Parked',
        color: '#64748B',
        needsGroundSpot: true,
      };
    }
    if (spd < 18) {
      return {
        key: 'taxiing',
        label: 'Taxiing at Airport',
        shortLabel: 'Taxiing',
        color: '#D97706',
        needsGroundSpot: true,
      };
    }
    return {
      key: 'rollout',
      label: 'Takeoff / Landing Roll',
      shortLabel: 'Runway',
      color: '#B45309',
      needsGroundSpot: true,
    };
  }

  if (alt !== null && alt < 900 && vRate < -1.2) {
    return {
      key: 'landing',
      label: 'Landing (Final Approach)',
      shortLabel: 'Landing',
      color: '#0284C7',
      needsGroundSpot: true,
    };
  }
  if (alt !== null && alt < 1800 && vRate < -0.9) {
    return {
      key: 'approaching',
      label: 'Approaching Airport',
      shortLabel: 'Approach',
      color: '#0284C7',
      needsGroundSpot: true,
    };
  }
  if (alt !== null && alt < 1500 && vRate > 2.0) {
    return {
      key: 'takingOff',
      label: 'Taking Off',
      shortLabel: 'Takeoff',
      color: '#059669',
      needsGroundSpot: true,
    };
  }
  if (vRate > 2.0) {
    return {
      key: 'climbing',
      label: 'Climbing',
      shortLabel: 'Climb',
      color: '#059669',
      needsGroundSpot: false,
    };
  }
  if (vRate < -2.0) {
    return {
      key: 'descending',
      label: 'Descending',
      shortLabel: 'Descent',
      color: '#0284C7',
      needsGroundSpot: false,
    };
  }
  return {
    key: 'cruising',
    label: 'Cruising',
    shortLabel: 'Cruise',
    color: '#0B1F4D',
    needsGroundSpot: false,
  };
}

export interface FlyoverMetrics {
  groundKm: number;
  slantKm: number;
  altAboveUserM: number;
  elevationDeg: number;
  bearingDeg: number;
  isOverhead: boolean;
  isApproaching: boolean;
}

export function computeFlyoverMetrics(params: {
  userLat: number;
  userLon: number;
  userAltM: number | null;
  acLat: number;
  acLon: number;
  acBaroAltM: number | null;
  acGeoAltM?: number | null;
  acTrackDeg?: number | null;
}): FlyoverMetrics {
  const groundKm = haversineKm(params.userLat, params.userLon, params.acLat, params.acLon);
  const acAlt = params.acGeoAltM ?? params.acBaroAltM ?? 0;
  const uAlt = params.userAltM ?? 0;
  const altAboveUserM = Math.max(0, acAlt - uAlt);
  const altAboveKm = altAboveUserM / 1000;
  const slantKm = Math.sqrt(groundKm * groundKm + altAboveKm * altAboveKm);
  const elevDeg =
    groundKm <= 0.05
      ? altAboveUserM > 15
        ? 90
        : 0
      : Math.round((Math.atan2(altAboveKm, groundKm) * 180) / Math.PI);
  const brg = bearingDeg(params.userLat, params.userLon, params.acLat, params.acLon);

  let isApproaching = false;
  if (params.acTrackDeg !== null && params.acTrackDeg !== undefined && Number.isFinite(params.acTrackDeg)) {
    const bearingAcToUser = bearingDeg(params.acLat, params.acLon, params.userLat, params.userLon);
    const diff = Math.abs(((bearingAcToUser - params.acTrackDeg + 540) % 360) - 180);
    isApproaching = diff <= 55 && groundKm <= 65;
  }

  return {
    groundKm,
    slantKm,
    altAboveUserM,
    elevationDeg: elevDeg,
    bearingDeg: brg,
    isOverhead: elevDeg >= 22 || groundKm <= 10,
    isApproaching,
  };
}

const ICAO_AIRLINE_PREFIXES: Record<string, string> = {
  AIC: 'Air India',
  IGO: 'IndiGo',
  VTI: 'Vistara',
  SEJ: 'SpiceJet',
  AKJ: 'Akasa Air',
  AIX: 'Air India Express',
  BAW: 'British Airways',
  SHT: 'British Airways Shuttle',
  EZY: 'easyJet',
  EJU: 'easyJet Europe',
  EZS: 'easyJet Switzerland',
  RYR: 'Ryanair',
  RUK: 'Ryanair UK',
  VIR: 'Virgin Atlantic',
  DLH: 'Lufthansa',
  CLH: 'Lufthansa CityLine',
  EWG: 'Eurowings',
  AFR: 'Air France',
  KLM: 'KLM Royal Dutch',
  TRA: 'Transavia',
  SWR: 'SWISS',
  AUA: 'Austrian Airlines',
  BEL: 'Brussels Airlines',
  IBE: 'Iberia',
  VLG: 'Vueling',
  TAP: 'TAP Air Portugal',
  ITY: 'ITA Airways',
  SAS: 'Scandinavian Airlines',
  FIN: 'Finnair',
  NAX: 'Norwegian',
  ICE: 'Icelandair',
  EIN: 'Aer Lingus',
  LOT: 'LOT Polish Airlines',
  THY: 'Turkish Airlines',
  PGT: 'Pegasus Airlines',
  UAE: 'Emirates',
  QTR: 'Qatar Airways',
  ETD: 'Etihad Airways',
  GFA: 'Gulf Air',
  OMA: 'Oman Air',
  FDB: 'flydubai',
  ABY: 'Air Arabia',
  SVA: 'Saudia',
  RJA: 'Royal Jordanian',
  KAC: 'Kuwait Airways',
  ELAL: 'El Al',
  ELY: 'El Al',
  MSR: 'EgyptAir',
  ETH: 'Ethiopian Airlines',
  KQA: 'Kenya Airways',
  SAA: 'South African Airways',
  RAM: 'Royal Air Maroc',
  SIA: 'Singapore Airlines',
  TGW: 'Scoot',
  MAS: 'Malaysia Airlines',
  AXM: 'AirAsia',
  THA: 'Thai Airways',
  VJC: 'VietJet Air',
  HVN: 'Vietnam Airlines',
  GIA: 'Garuda Indonesia',
  PAL: 'Philippine Airlines',
  CPA: 'Cathay Pacific',
  ANA: 'All Nippon Airways',
  JAL: 'Japan Airlines',
  KAL: 'Korean Air',
  AAR: 'Asiana Airlines',
  CCA: 'Air China',
  CES: 'China Eastern',
  CSN: 'China Southern',
  CHH: 'Hainan Airlines',
  EVA: 'EVA Air',
  CAL: 'China Airlines',
  QFA: 'Qantas',
  JST: 'Jetstar',
  VOZ: 'Virgin Australia',
  ANZ: 'Air New Zealand',
  AAL: 'American Airlines',
  DAL: 'Delta Air Lines',
  UAL: 'United Airlines',
  SWA: 'Southwest Airlines',
  JBU: 'JetBlue',
  ASA: 'Alaska Airlines',
  NKS: 'Spirit Airlines',
  FFT: 'Frontier Airlines',
  HAL: 'Hawaiian Airlines',
  ACA: 'Air Canada',
  WJA: 'WestJet',
  TSC: 'Air Transat',
  AMX: 'Aeromexico',
  AVA: 'Avianca',
  CMP: 'Copa Airlines',
  LAN: 'LATAM Airlines',
  TAM: 'LATAM Brasil',
  AZU: 'Azul Brazilian',
  FDX: 'FedEx Express',
  UPS: 'UPS Airlines',
  GTI: 'Atlas Air',
  CLX: 'Cargolux',
  BOX: 'AeroLogic',
  DHK: 'DHL Air',
  BCS: 'European Air Transport (DHL)',
};

const IATA_AIRLINE_PREFIXES: Record<string, string> = {
  '6E': 'IndiGo',
  AI: 'Air India',
  IX: 'Air India Express',
  UK: 'Vistara',
  SG: 'SpiceJet',
  QP: 'Akasa Air',
  BA: 'British Airways',
  VS: 'Virgin Atlantic',
  U2: 'easyJet',
  FR: 'Ryanair',
  LH: 'Lufthansa',
  AF: 'Air France',
  KL: 'KLM Royal Dutch',
  LX: 'SWISS',
  EK: 'Emirates',
  QR: 'Qatar Airways',
  EY: 'Etihad Airways',
  FZ: 'flydubai',
  TK: 'Turkish Airlines',
  SQ: 'Singapore Airlines',
  CX: 'Cathay Pacific',
  NH: 'All Nippon Airways',
  JL: 'Japan Airlines',
  KE: 'Korean Air',
  QF: 'Qantas',
  AA: 'American Airlines',
  DL: 'Delta Air Lines',
  UA: 'United Airlines',
  WN: 'Southwest Airlines',
  B6: 'JetBlue',
  AS: 'Alaska Airlines',
  AC: 'Air Canada',
  ET: 'Ethiopian Airlines',
};

export function guessAirlineFromCallsign(
  callsign?: string | null,
  ownerFallback?: string | null,
  countryFallback?: string | null
): { name: string; code: string; isGuessed: boolean } {
  const cleanOwner = ownerFallback?.trim();
  if (cleanOwner && cleanOwner.length > 1) {
    return {
      name: cleanOwner,
      code: (callsign?.trim().slice(0, 3) || cleanOwner.slice(0, 3)).toUpperCase(),
      isGuessed: false,
    };
  }
  const cs = (callsign ?? '').trim().toUpperCase().replace(/[^A-Z0-9]/g, '');
  if (cs.length >= 3) {
    const p3 = cs.slice(0, 3);
    if (ICAO_AIRLINE_PREFIXES[p3]) {
      return { name: ICAO_AIRLINE_PREFIXES[p3], code: p3, isGuessed: true };
    }
    const p4 = cs.slice(0, 4);
    if (ICAO_AIRLINE_PREFIXES[p4]) {
      return { name: ICAO_AIRLINE_PREFIXES[p4], code: p4, isGuessed: true };
    }
  }
  if (cs.length >= 2) {
    const p2 = cs.slice(0, 2);
    if (IATA_AIRLINE_PREFIXES[p2]) {
      return { name: IATA_AIRLINE_PREFIXES[p2], code: p2, isGuessed: true };
    }
  }
  const fallback = countryFallback?.trim();
  if (fallback) {
    return {
      name: `${fallback} Traffic`,
      code: cs.slice(0, 3) || 'FLT',
      isGuessed: true,
    };
  }
  return { name: 'Air Traffic', code: cs.slice(0, 3) || 'FLT', isGuessed: true };
}

export interface ApproachPrediction {
  metrics: FlyoverMetrics;
  predictedAirline: string;
  airlineCode: string;
  phaseGuess: string;
  isLikelyIncoming: boolean;
  isDescendingApproach: boolean;
  closestApproachKm: number;
  etaMinutes: number | null;
  headingDiffDeg: number | null;
  score: number;
}

export function predictApproachToUser(params: {
  userLat: number;
  userLon: number;
  userAltM: number | null;
  acLat: number;
  acLon: number;
  acBaroAltM: number | null;
  acGeoAltM?: number | null;
  acTrackDeg?: number | null;
  velocityMs?: number | null;
  verticalRateMs?: number | null;
  onGround?: boolean;
  callsign?: string | null;
  owner?: string | null;
  originCountry?: string | null;
}): ApproachPrediction {
  const metrics = computeFlyoverMetrics({
    userLat: params.userLat,
    userLon: params.userLon,
    userAltM: params.userAltM,
    acLat: params.acLat,
    acLon: params.acLon,
    acBaroAltM: params.acBaroAltM,
    acGeoAltM: params.acGeoAltM,
    acTrackDeg: params.acTrackDeg,
  });
  const airline = guessAirlineFromCallsign(params.callsign, params.owner, params.originCountry);
  const altM = params.acGeoAltM ?? params.acBaroAltM ?? 0;
  const vRate = params.verticalRateMs ?? 0;
  const spd = params.velocityMs ?? 0;

  let headingDiffDeg: number | null = null;
  let closestApproachKm = metrics.groundKm;
  let etaMinutes: number | null = null;

  if (
    params.acTrackDeg !== null &&
    params.acTrackDeg !== undefined &&
    Number.isFinite(params.acTrackDeg)
  ) {
    const bearingAcToUser = bearingDeg(params.acLat, params.acLon, params.userLat, params.userLon);
    headingDiffDeg = Math.abs(((bearingAcToUser - params.acTrackDeg + 540) % 360) - 180);
    closestApproachKm = metrics.groundKm * Math.sin(toRad(Math.min(90, headingDiffDeg)));
    if (headingDiffDeg < 82 && spd > 20) {
      const closingDistKm = metrics.groundKm * Math.cos(toRad(headingDiffDeg));
      etaMinutes = Math.max(0, Math.round((closingDistKm * 1000) / spd / 60));
    }
  }

  const isInboundHeading = headingDiffDeg !== null && headingDiffDeg <= 55;
  const isDescendingApproach = !params.onGround && altM < 4200 && vRate < -1.1;
  const isLikelyIncoming =
    !params.onGround &&
    ((isInboundHeading && metrics.groundKm <= 75) ||
      metrics.isOverhead ||
      (isDescendingApproach && metrics.groundKm <= 45));

  let phaseGuess = 'Passing Nearby';
  if (isDescendingApproach && (isInboundHeading || metrics.groundKm <= 28)) {
    phaseGuess = altM < 1400 ? 'Final Approach Guess' : 'Descending Approach';
  } else if (!params.onGround && altM < 3200 && vRate > 2.2) {
    phaseGuess = 'Climbing Departure';
  } else if (metrics.isOverhead) {
    phaseGuess = 'Flying Overhead';
  } else if (isInboundHeading && closestApproachKm <= 22) {
    phaseGuess = 'Heading Toward You';
  } else if (isInboundHeading) {
    phaseGuess = 'Inbound Track';
  }

  let score = Math.max(0, 95 - metrics.slantKm);
  if (isInboundHeading) score += 45 - (headingDiffDeg ?? 45) * 0.5;
  if (isDescendingApproach) score += 26;
  if (metrics.isOverhead) score += 22;
  if (etaMinutes !== null && etaMinutes <= 12) score += 18;

  return {
    metrics,
    predictedAirline: airline.name,
    airlineCode: airline.code,
    phaseGuess,
    isLikelyIncoming,
    isDescendingApproach,
    closestApproachKm,
    etaMinutes,
    headingDiffDeg,
    score,
  };
}


