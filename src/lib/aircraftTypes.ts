export type AircraftCategory =
  | 'a380'
  | 'quadHeavy'
  | 'wideTwin'
  | 'narrowJet'
  | 'military'
  | 'small'
  | 'heli';

export interface AircraftMeta {
  icao24: string;
  registration: string | null;
  typeCode: string | null;
  model: string | null;
  owner: string | null;
  operatorIcao: string | null;
  photoUrl: string | null;
  photoUrlAlt?: string | null;
  photographer: string | null;
  photoLink: string | null;
  specialLivery?: string | null;
}

export interface AirlineInfo {
  name: string | null;
  icao: string | null;
  iata: string | null;
  country: string | null;
  radioCallsign: string | null;
}

export interface RouteAirport {
  iata: string | null;
  icao: string | null;
  name: string | null;
  city: string | null;
  country: string | null;
  lat: number | null;
  lon: number | null;
}

export interface FlightRouteInfo {
  callsign: string;
  callsignIata: string | null;
  airline: AirlineInfo | null;
  origin: RouteAirport | null;
  destination: RouteAirport | null;
  intermediateStops?: RouteAirport[];
}

const A380_TYPES = new Set(['A388', 'A380']);

const QUAD_HEAVY_TYPES = new Set([
  'B741', 'B742', 'B743', 'B744', 'B748', 'B74S', 'B74R', 'BLCF',
  'A342', 'A343', 'A345', 'A346', 'IL96', 'IL76', 'A124', 'A225', 'C5M', 'C5',
]);

const WIDE_TWIN_TYPES = new Set([
  'A359', 'A35K', 'A350',
  'B788', 'B789', 'B78X', 'B787',
  'B772', 'B773', 'B77L', 'B77W', 'B778', 'B779',
  'A332', 'A333', 'A338', 'A339', 'A330',
  'B762', 'B763', 'B764', 'A306', 'A310', 'A30B', 'MD11', 'DC10',
]);

const MILITARY_TYPES = new Set([
  'C130', 'C30J', 'C17', 'C2', 'A400', 'KC10', 'K35R', 'KC46', 'KC30',
  'F15', 'F16', 'F18', 'F18H', 'F18S', 'F22', 'F35', 'FA18', 'EUFI', 'TYPH',
  'RFAL', 'SU27', 'SU30', 'SU35', 'MG29', 'B52', 'B1', 'B2', 'E3TF', 'E3CF',
  'P8', 'P3', 'V22', 'T38', 'T6', 'HAWK', 'GR4', 'MRTT', 'C295', 'IL78', 'AN12',
]);

const HELI_TYPES = new Set([
  'R22', 'R44', 'R66', 'EC35', 'EC45', 'EC55', 'EC75', 'H125', 'H135', 'H145',
  'H160', 'H175', 'H225', 'AS50', 'AS55', 'AS65', 'B06', 'B407', 'B412', 'B429',
  'B505', 'S76', 'S92', 'AW09', 'AW39', 'AW69', 'AW89', 'EH10', 'H60', 'UH60',
  'CH47', 'H47', 'MI8', 'MI17', 'MD52',
]);

const SMALL_TYPES = new Set([
  'C150', 'C152', 'C172', 'C177', 'C182', 'C206', 'C208', 'C210',
  'PA18', 'PA28', 'PA32', 'PA34', 'PA44', 'PA46',
  'SR20', 'SR22', 'DA20', 'DA40', 'DA42', 'DA62',
  'BE20', 'BE33', 'BE35', 'BE36', 'BE58', 'BE9L',
  'PC12', 'PC24', 'TBM7', 'TBM8', 'TBM9', 'M20P', 'P28A', 'P28R',
  'AT43', 'AT45', 'AT72', 'AT76', 'DH8A', 'DH8B', 'DH8C', 'DH8D', 'DHC6',
  'BN2P', 'SF34', 'SW4', 'C510', 'C525', 'LJ35', 'E50P',
]);

const MILITARY_CALLSIGN_PREFIXES = [
  'RCH', 'REACH', 'CNV', 'RRR', 'RAF', 'ASCOT', 'GAF', 'IAM', 'BAF', 'CFC',
  'NATO', 'ASY', 'IFC', 'IAF', 'USAF', 'DUKE', 'EVAC', 'NAVY', 'SPAR', 'SAM',
  'KESTREL', 'HAWK', 'COBRA', 'VIPER', 'FURY', 'MAGIC',
];

export function classifyAircraft(params: {
  typeCode?: string | null;
  callsign?: string | null;
  baroAltitude?: number | null;
  velocity?: number | null;
  onGround?: boolean;
}): AircraftCategory {
  const type = params.typeCode?.trim().toUpperCase() ?? '';
  const cs = params.callsign?.trim().toUpperCase() ?? '';

  if (type) {
    if (A380_TYPES.has(type)) return 'a380';
    if (HELI_TYPES.has(type)) return 'heli';
    if (MILITARY_TYPES.has(type)) return 'military';
    if (QUAD_HEAVY_TYPES.has(type)) return 'quadHeavy';
    if (WIDE_TWIN_TYPES.has(type)) return 'wideTwin';
    if (SMALL_TYPES.has(type)) return 'small';
    if (
      type.startsWith('A31') ||
      type.startsWith('A32') ||
      type.startsWith('A20') ||
      type.startsWith('A21') ||
      type.startsWith('B73') ||
      type.startsWith('B38') ||
      type.startsWith('B39') ||
      type.startsWith('B75') ||
      type.startsWith('E17') ||
      type.startsWith('E19') ||
      type.startsWith('BCS') ||
      type.startsWith('CRJ')
    ) {
      return 'narrowJet';
    }
  }

  if (cs && MILITARY_CALLSIGN_PREFIXES.some((p) => cs.startsWith(p))) {
    return 'military';
  }
  if (!params.onGround && params.velocity !== null && params.velocity !== undefined) {
    if (params.velocity < 52 && (params.baroAltitude ?? 9999) < 2000) {
      return 'heli';
    }
    if (params.velocity < 95 && (params.baroAltitude ?? 9999) < 4200) {
      return 'small';
    }
  }
  if (cs && /^(UAE|SIA|QTR|ETD|BAW1|BAW2|AFR0|DLH4|ANA2|JAL4|CPA|KAL|SWR|KLM6|AIC1)/.test(cs)) {
    if ((params.baroAltitude ?? 0) > 9500) return 'wideTwin';
  }

  return 'narrowJet';
}

/**
 * Crisp, symmetric Flightradar24-style top-down aircraft silhouettes centered at (0, 0)
 * facing straight North (-Y). Each path uses smooth Bezier noses and proportional wings/tails.
 */
export const AIRCRAFT_CATEGORY_STYLE: Record<
  AircraftCategory,
  { label: string; size: number; color: string; path: string }
> = {
  a380: {
    label: 'A380 Super',
    size: 36,
    color: '#0B1F4D',
    path:
      'M0 -13.6 C1.5 -13.2 2.4 -10.8 2.4 -7.5 L2.4 -3.2 L14.8 3.2 L14.8 4.9 L10.2 3.8 L10.2 5.2 L8.7 5.2 L8.7 3.4 L5.7 2.6 L5.7 4.0 L4.1 4.0 L4.1 2.2 L2.4 1.8 L2.2 8.4 L6.7 11.4 L6.7 12.6 L1.6 10.9 L0.6 13.0 L0 13.5 L-0.6 13.0 L-1.6 10.9 L-6.7 12.6 L-6.7 11.4 L-2.2 8.4 L-2.4 1.8 L-4.1 2.2 L-4.1 4.0 L-5.7 4.0 L-5.7 2.6 L-8.7 3.4 L-8.7 5.2 L-10.2 5.2 L-10.2 3.8 L-14.8 4.9 L-14.8 3.2 L-2.4 -3.2 L-2.4 -7.5 C-2.4 -10.8 -1.5 -13.2 0 -13.6 Z',
  },
  quadHeavy: {
    label: '4-Eng Heavy (747/A340)',
    size: 32,
    color: '#0B1F4D',
    path:
      'M0 -13.8 C1.2 -13.0 1.9 -10.2 1.9 -7.2 L1.9 -3.0 L13.8 4.1 L13.8 5.4 L9.2 4.0 L9.2 5.3 L8.0 5.3 L8.0 3.6 L5.2 2.7 L5.2 4.0 L3.9 4.0 L3.9 2.3 L1.9 1.7 L1.7 9.0 L6.0 11.7 L6.0 12.8 L1.3 11.0 L0.5 13.2 L0 13.7 L-0.5 13.2 L-1.3 11.0 L-6.0 12.8 L-6.0 11.7 L-1.7 9.0 L-1.9 1.7 L-3.9 2.3 L-3.9 4.0 L-5.2 4.0 L-5.2 2.7 L-8.0 3.6 L-8.0 5.3 L-9.2 5.3 L-9.2 4.0 L-13.8 5.4 L-13.8 4.1 L-1.9 -3.0 L-1.9 -7.2 C-1.9 -10.2 -1.2 -13.0 0 -13.8 Z',
  },
  wideTwin: {
    label: 'Wide-Body (A350/787/777)',
    size: 29,
    color: '#0B1F4D',
    path:
      'M0 -13.2 C1.1 -12.4 1.8 -9.8 1.8 -6.8 L1.8 -2.4 L12.8 3.2 L12.8 4.5 L5.6 2.3 L5.6 3.5 L4.1 3.5 L4.1 1.9 L1.8 1.2 L1.6 8.6 L5.4 11.0 L5.4 12.1 L1.1 10.6 L0.4 12.7 L0 13.2 L-0.4 12.7 L-1.1 10.6 L-5.4 12.1 L-5.4 11.0 L-1.6 8.6 L-1.8 1.2 L-4.1 1.9 L-4.1 3.5 L-5.6 3.5 L-5.6 2.3 L-12.8 4.5 L-12.8 3.2 L-1.8 -2.4 L-1.8 -6.8 C-1.8 -9.8 -1.1 -12.4 0 -13.2 Z',
  },
  narrowJet: {
    label: 'Airliner',
    size: 24,
    color: '#0B1F4D',
    path:
      'M0 -12.2 C0.9 -11.4 1.5 -9.0 1.5 -6.2 L1.5 -1.9 L10.6 2.7 L10.6 3.9 L4.5 2.0 L4.5 3.0 L3.4 3.0 L3.4 1.6 L1.5 1.1 L1.3 7.8 L4.4 9.8 L4.4 10.8 L0.9 9.5 L0.35 11.4 L0 11.9 L-0.35 11.4 L-0.9 9.5 L-4.4 10.8 L-4.4 9.8 L-1.3 7.8 L-1.5 1.1 L-3.4 1.6 L-3.4 3.0 L-4.5 3.0 L-4.5 2.0 L-10.6 3.9 L-10.6 2.7 L-1.5 -1.9 L-1.5 -6.2 C-1.5 -9.0 -0.9 -11.4 0 -12.2 Z',
  },
  military: {
    label: 'Military',
    size: 26,
    color: '#B45309',
    path:
      'M0 -13.2 L1.2 -8.2 L2.1 -2.8 L3.2 -1.2 L10.4 5.0 L10.4 6.6 L3.1 6.2 L2.5 10.4 L5.2 11.9 L5.2 12.8 L1.3 11.6 L0.7 13.0 L0 11.9 L-0.7 13.0 L-1.3 11.6 L-5.2 12.8 L-5.2 11.9 L-2.5 10.4 L-3.1 6.2 L-10.4 6.6 L-10.4 5.0 L-3.2 -1.2 L-2.1 -2.8 L-1.2 -8.2 Z',
  },
  small: {
    label: 'Small / GA',
    size: 20,
    color: '#334155',
    path:
      'M-2.2 -11.8 L2.2 -11.8 L2.2 -11.0 L0.6 -11.0 L1.2 -8.5 L1.3 -3.2 L10.4 -2.2 L10.4 0.3 L1.3 0.2 L1.0 7.6 L4.1 9.0 L4.1 10.0 L0.7 9.4 L0 10.8 L-0.7 9.4 L-4.1 10.0 L-4.1 9.0 L-1.0 7.6 L-1.3 0.2 L-10.4 0.3 L-10.4 -2.2 L-1.3 -3.2 L-1.2 -8.5 L-0.6 -11.0 L-2.2 -11.0 Z',
  },
  heli: {
    label: 'Helicopter',
    size: 22,
    color: '#0F766E',
    path:
      'M0 -7.2 C1.8 -7.2 2.8 -4.8 2.6 -1.5 C2.5 0.6 1.8 1.9 1.0 2.5 L0.7 9.6 L2.9 10.6 L2.9 11.6 L-2.9 11.6 L-2.9 10.6 L-0.7 9.6 L-1.0 2.5 C-1.8 1.9 -2.5 0.6 -2.6 -1.5 C-2.8 -4.8 -1.8 -7.2 0 -7.2 Z M-9.5 -2.1 L9.5 -2.1 L9.5 -0.8 L-9.5 -0.8 Z M-0.65 -10.8 L0.65 -10.8 L0.65 7.2 L-0.65 7.2 Z',
  },
};
