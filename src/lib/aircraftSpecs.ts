import type { AircraftCategory } from './aircraftTypes';

export type EngineType = 'turbofan' | 'turboprop' | 'piston' | 'fighter' | 'rotor';
export type EngineMount = 'underwing' | 'rear' | 'trijet' | 'nose' | 'rotor';
export type WingMount = 'low' | 'mid' | 'high';
export type TailType = 'conventional' | 't-tail' | 'twin-fin' | 'heli';
export type WingletStyle = 'none' | 'sharklet' | 'raked' | 'split' | 'cant';
export type UpperDeckStyle = 'none' | 'b747-hump' | 'a380-full';

export interface AircraftSpec {
  typeCode: string;
  label: string;
  lengthM: number;
  wingspanM: number;
  fuselageWidthM: number;
  fuselageHeightM: number;
  tailHeightM: number;
  engineCount: 1 | 2 | 3 | 4;
  engineType: EngineType;
  engineMount: EngineMount;
  engineDiameterM: number;
  wingMount: WingMount;
  wingSweepDeg: number;
  tailType: TailType;
  wingletStyle: WingletStyle;
  upperDeck: UpperDeckStyle;
  cockpitMask: boolean;
  chevrons: boolean;
  flapTrackFairings: number; // per wing
  noseShape: 'airliner' | 'sleek' | 'blunt' | 'pointed';
}

const SPECS: Record<string, AircraftSpec> = {
  // === SUPERHEAVY ===
  A388: {
    typeCode: 'A388', label: 'Airbus A380-800',
    lengthM: 72.7, wingspanM: 79.8, fuselageWidthM: 7.14, fuselageHeightM: 8.4, tailHeightM: 24.1,
    engineCount: 4, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 3.16,
    wingMount: 'low', wingSweepDeg: 33.5, tailType: 'conventional', wingletStyle: 'cant',
    upperDeck: 'a380-full', cockpitMask: false, chevrons: false, flapTrackFairings: 4, noseShape: 'blunt',
  },

  // === QUAD HEAVY & CARGO ===
  B748: {
    typeCode: 'B748', label: 'Boeing 747-8',
    lengthM: 76.3, wingspanM: 68.4, fuselageWidthM: 6.5, fuselageHeightM: 7.8, tailHeightM: 19.4,
    engineCount: 4, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.86,
    wingMount: 'low', wingSweepDeg: 37.5, tailType: 'conventional', wingletStyle: 'raked',
    upperDeck: 'b747-hump', cockpitMask: false, chevrons: true, flapTrackFairings: 4, noseShape: 'airliner',
  },
  B744: {
    typeCode: 'B744', label: 'Boeing 747-400',
    lengthM: 70.7, wingspanM: 64.4, fuselageWidthM: 6.5, fuselageHeightM: 7.8, tailHeightM: 19.4,
    engineCount: 4, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.65,
    wingMount: 'low', wingSweepDeg: 37.5, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'b747-hump', cockpitMask: false, chevrons: false, flapTrackFairings: 4, noseShape: 'airliner',
  },
  A346: {
    typeCode: 'A346', label: 'Airbus A340-600',
    lengthM: 75.4, wingspanM: 63.5, fuselageWidthM: 5.64, fuselageHeightM: 5.64, tailHeightM: 17.9,
    engineCount: 4, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.47,
    wingMount: 'low', wingSweepDeg: 30, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 4, noseShape: 'airliner',
  },
  A343: {
    typeCode: 'A343', label: 'Airbus A340-300',
    lengthM: 63.7, wingspanM: 60.3, fuselageWidthM: 5.64, fuselageHeightM: 5.64, tailHeightM: 16.9,
    engineCount: 4, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.98,
    wingMount: 'low', wingSweepDeg: 30, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 4, noseShape: 'airliner',
  },
  C17: {
    typeCode: 'C17', label: 'C-17 Globemaster III',
    lengthM: 53.0, wingspanM: 51.8, fuselageWidthM: 6.8, fuselageHeightM: 6.8, tailHeightM: 16.8,
    engineCount: 4, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.18,
    wingMount: 'high', wingSweepDeg: 25, tailType: 't-tail', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'blunt',
  },
  A124: {
    typeCode: 'A124', label: 'Antonov An-124',
    lengthM: 69.1, wingspanM: 73.3, fuselageWidthM: 7.4, fuselageHeightM: 7.6, tailHeightM: 21.1,
    engineCount: 4, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.55,
    wingMount: 'high', wingSweepDeg: 32, tailType: 'conventional', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 4, noseShape: 'blunt',
  },
  A400: {
    typeCode: 'A400', label: 'Airbus A400M Atlas',
    lengthM: 45.1, wingspanM: 42.4, fuselageWidthM: 5.64, fuselageHeightM: 5.64, tailHeightM: 14.7,
    engineCount: 4, engineType: 'turboprop', engineMount: 'underwing', engineDiameterM: 1.5,
    wingMount: 'high', wingSweepDeg: 18, tailType: 't-tail', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'blunt',
  },

  // === WIDE-BODY TWINS ===
  B77W: {
    typeCode: 'B77W', label: 'Boeing 777-300ER',
    lengthM: 73.9, wingspanM: 64.8, fuselageWidthM: 6.2, fuselageHeightM: 6.2, tailHeightM: 18.5,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 3.43,
    wingMount: 'low', wingSweepDeg: 31.6, tailType: 'conventional', wingletStyle: 'raked',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 4, noseShape: 'airliner',
  },
  B772: {
    typeCode: 'B772', label: 'Boeing 777-200ER',
    lengthM: 63.7, wingspanM: 60.9, fuselageWidthM: 6.2, fuselageHeightM: 6.2, tailHeightM: 18.5,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 3.12,
    wingMount: 'low', wingSweepDeg: 31.6, tailType: 'conventional', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 4, noseShape: 'airliner',
  },
  B779: {
    typeCode: 'B779', label: 'Boeing 777-9X',
    lengthM: 76.7, wingspanM: 71.8, fuselageWidthM: 6.2, fuselageHeightM: 6.2, tailHeightM: 19.7,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 3.7,
    wingMount: 'low', wingSweepDeg: 32, tailType: 'conventional', wingletStyle: 'raked',
    upperDeck: 'none', cockpitMask: false, chevrons: true, flapTrackFairings: 4, noseShape: 'sleek',
  },
  A35K: {
    typeCode: 'A35K', label: 'Airbus A350-1000',
    lengthM: 73.8, wingspanM: 64.8, fuselageWidthM: 5.96, fuselageHeightM: 6.09, tailHeightM: 17.1,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 3.0,
    wingMount: 'low', wingSweepDeg: 31.9, tailType: 'conventional', wingletStyle: 'cant',
    upperDeck: 'none', cockpitMask: true, chevrons: false, flapTrackFairings: 4, noseShape: 'sleek',
  },
  A359: {
    typeCode: 'A359', label: 'Airbus A350-900',
    lengthM: 66.8, wingspanM: 64.8, fuselageWidthM: 5.96, fuselageHeightM: 6.09, tailHeightM: 17.1,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 3.0,
    wingMount: 'low', wingSweepDeg: 31.9, tailType: 'conventional', wingletStyle: 'cant',
    upperDeck: 'none', cockpitMask: true, chevrons: false, flapTrackFairings: 4, noseShape: 'sleek',
  },
  B78X: {
    typeCode: 'B78X', label: 'Boeing 787-10',
    lengthM: 68.3, wingspanM: 60.1, fuselageWidthM: 5.77, fuselageHeightM: 5.97, tailHeightM: 17.0,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.85,
    wingMount: 'low', wingSweepDeg: 32.2, tailType: 'conventional', wingletStyle: 'raked',
    upperDeck: 'none', cockpitMask: false, chevrons: true, flapTrackFairings: 3, noseShape: 'sleek',
  },
  B789: {
    typeCode: 'B789', label: 'Boeing 787-9',
    lengthM: 62.8, wingspanM: 60.1, fuselageWidthM: 5.77, fuselageHeightM: 5.97, tailHeightM: 17.0,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.85,
    wingMount: 'low', wingSweepDeg: 32.2, tailType: 'conventional', wingletStyle: 'raked',
    upperDeck: 'none', cockpitMask: false, chevrons: true, flapTrackFairings: 3, noseShape: 'sleek',
  },
  B788: {
    typeCode: 'B788', label: 'Boeing 787-8',
    lengthM: 56.7, wingspanM: 60.1, fuselageWidthM: 5.77, fuselageHeightM: 5.97, tailHeightM: 16.9,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.85,
    wingMount: 'low', wingSweepDeg: 32.2, tailType: 'conventional', wingletStyle: 'raked',
    upperDeck: 'none', cockpitMask: false, chevrons: true, flapTrackFairings: 3, noseShape: 'sleek',
  },
  A339: {
    typeCode: 'A339', label: 'Airbus A330-900neo',
    lengthM: 63.7, wingspanM: 64.0, fuselageWidthM: 5.64, fuselageHeightM: 5.64, tailHeightM: 16.8,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.84,
    wingMount: 'low', wingSweepDeg: 30, tailType: 'conventional', wingletStyle: 'cant',
    upperDeck: 'none', cockpitMask: true, chevrons: false, flapTrackFairings: 4, noseShape: 'airliner',
  },
  A333: {
    typeCode: 'A333', label: 'Airbus A330-300',
    lengthM: 63.7, wingspanM: 60.3, fuselageWidthM: 5.64, fuselageHeightM: 5.64, tailHeightM: 16.8,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.47,
    wingMount: 'low', wingSweepDeg: 30, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 4, noseShape: 'airliner',
  },
  A332: {
    typeCode: 'A332', label: 'Airbus A330-200',
    lengthM: 58.8, wingspanM: 60.3, fuselageWidthM: 5.64, fuselageHeightM: 5.64, tailHeightM: 17.4,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.47,
    wingMount: 'low', wingSweepDeg: 30, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 4, noseShape: 'airliner',
  },
  B763: {
    typeCode: 'B763', label: 'Boeing 767-300ER',
    lengthM: 54.9, wingspanM: 47.6, fuselageWidthM: 5.03, fuselageHeightM: 5.41, tailHeightM: 15.8,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.4,
    wingMount: 'low', wingSweepDeg: 31.5, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'airliner',
  },
  MD11: {
    typeCode: 'MD11', label: 'McDonnell Douglas MD-11',
    lengthM: 61.2, wingspanM: 51.7, fuselageWidthM: 6.02, fuselageHeightM: 6.02, tailHeightM: 17.6,
    engineCount: 3, engineType: 'turbofan', engineMount: 'trijet', engineDiameterM: 2.45,
    wingMount: 'low', wingSweepDeg: 35, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'airliner',
  },

  // === NARROW-BODY AIRLINERS ===
  B753: {
    typeCode: 'B753', label: 'Boeing 757-300',
    lengthM: 54.5, wingspanM: 38.1, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 13.6,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.98,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'sleek',
  },
  B752: {
    typeCode: 'B752', label: 'Boeing 757-200',
    lengthM: 47.3, wingspanM: 38.1, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 13.6,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.98,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'sleek',
  },
  A21N: {
    typeCode: 'A21N', label: 'Airbus A321neo',
    lengthM: 44.5, wingspanM: 35.8, fuselageWidthM: 3.95, fuselageHeightM: 4.14, tailHeightM: 11.8,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.06,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: true, chevrons: false, flapTrackFairings: 3, noseShape: 'airliner',
  },
  A321: {
    typeCode: 'A321', label: 'Airbus A321',
    lengthM: 44.5, wingspanM: 34.1, fuselageWidthM: 3.95, fuselageHeightM: 4.14, tailHeightM: 11.8,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.74,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'airliner',
  },
  A20N: {
    typeCode: 'A20N', label: 'Airbus A320neo',
    lengthM: 37.6, wingspanM: 35.8, fuselageWidthM: 3.95, fuselageHeightM: 4.14, tailHeightM: 11.8,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 2.06,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: true, chevrons: false, flapTrackFairings: 3, noseShape: 'airliner',
  },
  A320: {
    typeCode: 'A320', label: 'Airbus A320',
    lengthM: 37.6, wingspanM: 34.1, fuselageWidthM: 3.95, fuselageHeightM: 4.14, tailHeightM: 11.8,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.74,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'airliner',
  },
  A319: {
    typeCode: 'A319', label: 'Airbus A319',
    lengthM: 33.8, wingspanM: 34.1, fuselageWidthM: 3.95, fuselageHeightM: 4.14, tailHeightM: 11.8,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.74,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'airliner',
  },
  B39M: {
    typeCode: 'B39M', label: 'Boeing 737 MAX 9',
    lengthM: 42.2, wingspanM: 35.9, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 12.3,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.76,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'split',
    upperDeck: 'none', cockpitMask: false, chevrons: true, flapTrackFairings: 3, noseShape: 'sleek',
  },
  B38M: {
    typeCode: 'B38M', label: 'Boeing 737 MAX 8',
    lengthM: 39.5, wingspanM: 35.9, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 12.3,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.76,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'split',
    upperDeck: 'none', cockpitMask: false, chevrons: true, flapTrackFairings: 3, noseShape: 'sleek',
  },
  B739: {
    typeCode: 'B739', label: 'Boeing 737-900ER',
    lengthM: 42.1, wingspanM: 35.8, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 12.5,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.55,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'split',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'sleek',
  },
  B738: {
    typeCode: 'B738', label: 'Boeing 737-800',
    lengthM: 39.5, wingspanM: 35.8, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 12.5,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.55,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'sleek',
  },
  B737: {
    typeCode: 'B737', label: 'Boeing 737-700',
    lengthM: 33.6, wingspanM: 35.8, fuselageWidthM: 3.76, fuselageHeightM: 4.01, tailHeightM: 12.5,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.55,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'sleek',
  },

  // === REGIONAL JETS ===
  BCS3: {
    typeCode: 'BCS3', label: 'Airbus A220-300',
    lengthM: 38.7, wingspanM: 35.1, fuselageWidthM: 3.5, fuselageHeightM: 3.7, tailHeightM: 11.5,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.85,
    wingMount: 'low', wingSweepDeg: 25, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 3, noseShape: 'sleek',
  },
  E195: {
    typeCode: 'E195', label: 'Embraer E195-E2',
    lengthM: 41.5, wingspanM: 35.1, fuselageWidthM: 3.01, fuselageHeightM: 3.35, tailHeightM: 10.9,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.85,
    wingMount: 'low', wingSweepDeg: 23, tailType: 'conventional', wingletStyle: 'raked',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 2, noseShape: 'sleek',
  },
  E190: {
    typeCode: 'E190', label: 'Embraer E190',
    lengthM: 36.2, wingspanM: 28.7, fuselageWidthM: 3.01, fuselageHeightM: 3.35, tailHeightM: 10.6,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.5,
    wingMount: 'low', wingSweepDeg: 23, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 2, noseShape: 'sleek',
  },
  E175: {
    typeCode: 'E175', label: 'Embraer E175',
    lengthM: 31.7, wingspanM: 28.6, fuselageWidthM: 3.01, fuselageHeightM: 3.35, tailHeightM: 9.7,
    engineCount: 2, engineType: 'turbofan', engineMount: 'underwing', engineDiameterM: 1.4,
    wingMount: 'low', wingSweepDeg: 22, tailType: 'conventional', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 2, noseShape: 'sleek',
  },
  CRJ9: {
    typeCode: 'CRJ9', label: 'Bombardier CRJ-900',
    lengthM: 36.2, wingspanM: 24.8, fuselageWidthM: 2.69, fuselageHeightM: 2.69, tailHeightM: 7.5,
    engineCount: 2, engineType: 'turbofan', engineMount: 'rear', engineDiameterM: 1.25,
    wingMount: 'low', wingSweepDeg: 24, tailType: 't-tail', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 2, noseShape: 'sleek',
  },
  CRJ7: {
    typeCode: 'CRJ7', label: 'Bombardier CRJ-700',
    lengthM: 32.5, wingspanM: 23.2, fuselageWidthM: 2.69, fuselageHeightM: 2.69, tailHeightM: 7.6,
    engineCount: 2, engineType: 'turbofan', engineMount: 'rear', engineDiameterM: 1.25,
    wingMount: 'low', wingSweepDeg: 24, tailType: 't-tail', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 2, noseShape: 'sleek',
  },
  GLF6: {
    typeCode: 'GLF6', label: 'Gulfstream G650',
    lengthM: 30.4, wingspanM: 30.4, fuselageWidthM: 2.59, fuselageHeightM: 2.59, tailHeightM: 7.7,
    engineCount: 2, engineType: 'turbofan', engineMount: 'rear', engineDiameterM: 1.48,
    wingMount: 'low', wingSweepDeg: 36, tailType: 't-tail', wingletStyle: 'sharklet',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 2, noseShape: 'sleek',
  },
  C525: {
    typeCode: 'C525', label: 'Cessna CitationJet',
    lengthM: 15.8, wingspanM: 15.5, fuselageWidthM: 1.55, fuselageHeightM: 1.55, tailHeightM: 4.5,
    engineCount: 2, engineType: 'turbofan', engineMount: 'rear', engineDiameterM: 0.9,
    wingMount: 'low', wingSweepDeg: 14, tailType: 't-tail', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 0, noseShape: 'sleek',
  },

  // === TURBOPROPS & GA ===
  AT76: {
    typeCode: 'AT76', label: 'ATR 72-600',
    lengthM: 27.2, wingspanM: 27.1, fuselageWidthM: 2.77, fuselageHeightM: 2.77, tailHeightM: 7.65,
    engineCount: 2, engineType: 'turboprop', engineMount: 'underwing', engineDiameterM: 1.05,
    wingMount: 'high', wingSweepDeg: 4, tailType: 't-tail', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 2, noseShape: 'airliner',
  },
  AT72: {
    typeCode: 'AT72', label: 'ATR 72',
    lengthM: 27.2, wingspanM: 27.1, fuselageWidthM: 2.77, fuselageHeightM: 2.77, tailHeightM: 7.65,
    engineCount: 2, engineType: 'turboprop', engineMount: 'underwing', engineDiameterM: 1.05,
    wingMount: 'high', wingSweepDeg: 4, tailType: 't-tail', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 2, noseShape: 'airliner',
  },
  DH8D: {
    typeCode: 'DH8D', label: 'Dash 8 Q400',
    lengthM: 32.8, wingspanM: 28.4, fuselageWidthM: 2.69, fuselageHeightM: 2.69, tailHeightM: 8.3,
    engineCount: 2, engineType: 'turboprop', engineMount: 'underwing', engineDiameterM: 1.15,
    wingMount: 'high', wingSweepDeg: 4, tailType: 't-tail', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 2, noseShape: 'sleek',
  },
  C130: {
    typeCode: 'C130', label: 'C-130 Hercules',
    lengthM: 29.8, wingspanM: 40.4, fuselageWidthM: 4.1, fuselageHeightM: 4.1, tailHeightM: 11.7,
    engineCount: 4, engineType: 'turboprop', engineMount: 'underwing', engineDiameterM: 1.1,
    wingMount: 'high', wingSweepDeg: 4, tailType: 'conventional', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 2, noseShape: 'blunt',
  },
  C172: {
    typeCode: 'C172', label: 'Cessna 172 Skyhawk',
    lengthM: 8.3, wingspanM: 11.0, fuselageWidthM: 1.25, fuselageHeightM: 1.35, tailHeightM: 2.7,
    engineCount: 1, engineType: 'piston', engineMount: 'nose', engineDiameterM: 0.7,
    wingMount: 'high', wingSweepDeg: 2, tailType: 'conventional', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 0, noseShape: 'blunt',
  },
  PA28: {
    typeCode: 'PA28', label: 'Piper PA-28 Cherokee',
    lengthM: 7.3, wingspanM: 10.7, fuselageWidthM: 1.15, fuselageHeightM: 1.2, tailHeightM: 2.2,
    engineCount: 1, engineType: 'piston', engineMount: 'nose', engineDiameterM: 0.65,
    wingMount: 'low', wingSweepDeg: 2, tailType: 'conventional', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 0, noseShape: 'blunt',
  },

  // === MILITARY FIGHTERS ===
  F35: {
    typeCode: 'F35', label: 'F-35 Lightning II',
    lengthM: 15.7, wingspanM: 10.7, fuselageWidthM: 2.2, fuselageHeightM: 1.6, tailHeightM: 4.4,
    engineCount: 1, engineType: 'fighter', engineMount: 'rear', engineDiameterM: 1.35,
    wingMount: 'mid', wingSweepDeg: 34, tailType: 'twin-fin', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 0, noseShape: 'pointed',
  },
  F16: {
    typeCode: 'F16', label: 'F-16 Fighting Falcon',
    lengthM: 15.1, wingspanM: 10.0, fuselageWidthM: 1.8, fuselageHeightM: 1.4, tailHeightM: 4.9,
    engineCount: 1, engineType: 'fighter', engineMount: 'rear', engineDiameterM: 1.2,
    wingMount: 'mid', wingSweepDeg: 40, tailType: 'conventional', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 0, noseShape: 'pointed',
  },
  F18: {
    typeCode: 'F18', label: 'F/A-18 Hornet',
    lengthM: 18.3, wingspanM: 13.6, fuselageWidthM: 2.3, fuselageHeightM: 1.5, tailHeightM: 4.9,
    engineCount: 2, engineType: 'fighter', engineMount: 'rear', engineDiameterM: 1.05,
    wingMount: 'mid', wingSweepDeg: 35, tailType: 'twin-fin', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 0, noseShape: 'pointed',
  },
  EUFI: {
    typeCode: 'EUFI', label: 'Eurofighter Typhoon',
    lengthM: 16.0, wingspanM: 11.0, fuselageWidthM: 2.0, fuselageHeightM: 1.4, tailHeightM: 5.3,
    engineCount: 2, engineType: 'fighter', engineMount: 'rear', engineDiameterM: 0.95,
    wingMount: 'low', wingSweepDeg: 52, tailType: 'conventional', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 0, noseShape: 'pointed',
  },

  // === HELICOPTER ===
  H145: {
    typeCode: 'H145', label: 'Airbus H145',
    lengthM: 13.6, wingspanM: 11.0, fuselageWidthM: 1.85, fuselageHeightM: 1.75, tailHeightM: 3.9,
    engineCount: 2, engineType: 'rotor', engineMount: 'rotor', engineDiameterM: 11.0,
    wingMount: 'high', wingSweepDeg: 0, tailType: 'heli', wingletStyle: 'none',
    upperDeck: 'none', cockpitMask: false, chevrons: false, flapTrackFairings: 0, noseShape: 'blunt',
  },
};

const ALIASES: Record<string, string> = {
  A380: 'A388',
  B741: 'B744', B742: 'B744', B743: 'B744', B74R: 'B744', B74S: 'B744', BLCF: 'B744',
  A342: 'A343', A345: 'A346', IL96: 'A343',
  A350: 'A359',
  B787: 'B789',
  B773: 'B77W', B77L: 'B772', B778: 'B779',
  A330: 'A333', A338: 'A332',
  B762: 'B763', B764: 'B763', A306: 'A332', A310: 'A332', A30B: 'A332', DC10: 'MD11',
  A318: 'A319', A32N: 'A20N',
  B736: 'B737', B735: 'B737', B734: 'B738', B733: 'B737', B37M: 'B737',
  BCS1: 'BCS3', E290: 'E190', E295: 'E195', E170: 'E175',
  CRJ2: 'CRJ7', CRJX: 'CRJ9',
  AT43: 'AT72', AT45: 'AT72', DH8A: 'DH8D', DH8B: 'DH8D', DH8C: 'DH8D',
  C30J: 'C130',
  F15: 'F18', F22: 'F35', F18H: 'F18', F18S: 'F18', FA18: 'F18', TYPH: 'EUFI', RFAL: 'EUFI',
  C150: 'C172', C152: 'C172', C182: 'C172', C206: 'C172', C208: 'C172', SR20: 'PA28', SR22: 'PA28',
  DA40: 'PA28', PA18: 'C172', PA32: 'PA28',
  R22: 'H145', R44: 'H145', R66: 'H145', EC35: 'H145', EC45: 'H145', H125: 'H145', H135: 'H145',
  H160: 'H145', H175: 'H145', H225: 'H145', S76: 'H145', S92: 'H145', UH60: 'H145', H60: 'H145',
};

const CATEGORY_DEFAULT: Record<AircraftCategory, string> = {
  a380: 'A388',
  quadHeavy: 'B744',
  wideTwin: 'B789',
  narrowJet: 'A320',
  military: 'F18',
  small: 'C172',
  heli: 'H145',
};

export function resolveAircraftSpec(typeCode: string | null | undefined, category: AircraftCategory): AircraftSpec {
  const clean = typeCode?.trim().toUpperCase() ?? '';
  if (clean) {
    if (SPECS[clean]) return SPECS[clean];
    const alias = ALIASES[clean];
    if (alias && SPECS[alias]) return SPECS[alias];
    if (clean.startsWith('B74')) return SPECS.B744;
    if (clean.startsWith('B77')) return SPECS.B77W;
    if (clean.startsWith('B78')) return SPECS.B789;
    if (clean.startsWith('B76')) return SPECS.B763;
    if (clean.startsWith('B75')) return SPECS.B752;
    if (clean.startsWith('B73') || clean.startsWith('B38') || clean.startsWith('B39')) return SPECS.B738;
    if (clean.startsWith('A38')) return SPECS.A388;
    if (clean.startsWith('A35')) return SPECS.A359;
    if (clean.startsWith('A34')) return SPECS.A343;
    if (clean.startsWith('A33')) return SPECS.A333;
    if (clean.startsWith('A21')) return SPECS.A21N;
    if (clean.startsWith('A20')) return SPECS.A20N;
    if (clean.startsWith('A32')) return SPECS.A320;
    if (clean.startsWith('A31')) return SPECS.A319;
    if (clean.startsWith('E19')) return SPECS.E190;
    if (clean.startsWith('E17')) return SPECS.E175;
    if (clean.startsWith('CRJ')) return SPECS.CRJ9;
    if (clean.startsWith('AT7') || clean.startsWith('AT4')) return SPECS.AT76;
    if (clean.startsWith('DH8')) return SPECS.DH8D;
    if (clean.startsWith('BCS')) return SPECS.BCS3;
    if (clean.startsWith('GLF')) return SPECS.GLF6;
  }
  return SPECS[CATEGORY_DEFAULT[category]] ?? SPECS.A320;
}

export function formatSpecSummary(spec: AircraftSpec): string {
  const engLabel =
    spec.engineType === 'rotor'
      ? `${spec.engineCount}× turbine rotor`
      : spec.engineType === 'turboprop'
        ? `${spec.engineCount}× turboprop`
        : spec.engineType === 'piston'
          ? `${spec.engineCount}× piston prop`
          : spec.engineType === 'fighter'
            ? `${spec.engineCount}× afterburner`
            : `${spec.engineCount}× turbofan`;
  return `${spec.lengthM.toFixed(1)}m L · ${spec.wingspanM.toFixed(1)}m span · ${engLabel}`;
}
