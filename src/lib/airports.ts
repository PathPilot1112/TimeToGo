export interface AirportInfo {
  icao: string;
  iata: string;
  name: string;
  city: string;
  country: string;
  lat: number;
  lon: number;
  expressRail: string;
  railMinutes: number;
}

export interface RadarRegion {
  id: string;
  label: string;
  center: [number, number];
  zoom: number;
  bounds: { lamin: number; lomin: number; lamax: number; lomax: number };
}

export const AIRPORTS: AirportInfo[] = [
  {
    icao: 'VIDP',
    iata: 'DEL',
    name: 'Indira Gandhi International',
    city: 'New Delhi',
    country: 'India',
    lat: 28.5562,
    lon: 77.1,
    expressRail: 'Airport Express Line (Orange)',
    railMinutes: 19,
  },
  {
    icao: 'VABB',
    iata: 'BOM',
    name: 'Chhatrapati Shivaji Maharaj Intl',
    city: 'Mumbai',
    country: 'India',
    lat: 19.0896,
    lon: 72.8656,
    expressRail: 'Mumbai Metro Line 3',
    railMinutes: 28,
  },
  {
    icao: 'EGLL',
    iata: 'LHR',
    name: 'London Heathrow',
    city: 'London',
    country: 'United Kingdom',
    lat: 51.47,
    lon: -0.4543,
    expressRail: 'Heathrow Express · Platform 1',
    railMinutes: 15,
  },
  {
    icao: 'LFPG',
    iata: 'CDG',
    name: 'Paris Charles de Gaulle',
    city: 'Paris',
    country: 'France',
    lat: 49.0097,
    lon: 2.5479,
    expressRail: 'RER B Express',
    railMinutes: 35,
  },
  {
    icao: 'EDDF',
    iata: 'FRA',
    name: 'Frankfurt Airport',
    city: 'Frankfurt',
    country: 'Germany',
    lat: 50.0379,
    lon: 8.5622,
    expressRail: 'S-Bahn S8 / ICE Fernbahnhof',
    railMinutes: 14,
  },
  {
    icao: 'EHAM',
    iata: 'AMS',
    name: 'Amsterdam Schiphol',
    city: 'Amsterdam',
    country: 'Netherlands',
    lat: 52.3105,
    lon: 4.7683,
    expressRail: 'NS Intercity Direct',
    railMinutes: 17,
  },
  {
    icao: 'KJFK',
    iata: 'JFK',
    name: 'John F. Kennedy International',
    city: 'New York',
    country: 'United States',
    lat: 40.6413,
    lon: -73.7781,
    expressRail: 'AirTrain JFK → LIRR Jamaica',
    railMinutes: 36,
  },
  {
    icao: 'KSFO',
    iata: 'SFO',
    name: 'San Francisco International',
    city: 'San Francisco',
    country: 'United States',
    lat: 37.6213,
    lon: -122.379,
    expressRail: 'BART Yellow / Red Line',
    railMinutes: 31,
  },
  {
    icao: 'OMDB',
    iata: 'DXB',
    name: 'Dubai International',
    city: 'Dubai',
    country: 'UAE',
    lat: 25.2532,
    lon: 55.3657,
    expressRail: 'Dubai Metro Red Line',
    railMinutes: 22,
  },
  {
    icao: 'WSSS',
    iata: 'SIN',
    name: 'Singapore Changi',
    city: 'Singapore',
    country: 'Singapore',
    lat: 1.3644,
    lon: 103.9915,
    expressRail: 'MRT East-West Branch',
    railMinutes: 27,
  },
];

export const AIRPORT_BY_ICAO = new Map<string, AirportInfo>(AIRPORTS.map((a) => [a.icao, a]));
export const AIRPORT_BY_IATA = new Map<string, AirportInfo>(AIRPORTS.map((a) => [a.iata, a]));

export const RADAR_REGIONS: RadarRegion[] = [
  {
    id: 'delhi',
    label: 'Delhi NCR',
    center: [28.5562, 77.1],
    zoom: 8,
    bounds: { lamin: 27.0, lomin: 75.5, lamax: 30.2, lomax: 79.0 },
  },
  {
    id: 'london',
    label: 'London & Channel',
    center: [51.35, 0.25],
    zoom: 7,
    bounds: { lamin: 49.0, lomin: -3.5, lamax: 53.5, lomax: 4.5 },
  },
  {
    id: 'europe',
    label: 'Central Europe',
    center: [49.8, 8.2],
    zoom: 6,
    bounds: { lamin: 45.5, lomin: 1.0, lamax: 54.0, lomax: 15.5 },
  },
  {
    id: 'newyork',
    label: 'US East Coast',
    center: [40.64, -73.78],
    zoom: 7,
    bounds: { lamin: 38.0, lomin: -77.5, lamax: 43.0, lomax: -70.0 },
  },
  {
    id: 'gulf',
    label: 'Dubai & Gulf',
    center: [25.25, 55.36],
    zoom: 7,
    bounds: { lamin: 23.0, lomin: 52.0, lamax: 27.8, lomax: 58.5 },
  },
];

export interface RailCorridor {
  id: string;
  code: string;
  name: string;
  operator: string;
  topSpeedKmh: number;
  frequencyMin: number;
  metroConnection: string;
  destWeatherCoords: { lat: number; lon: number; city: string };
  stops: {
    name: string;
    subtitle: string;
    offsetMinutes: number;
    platform: string;
    lat: number;
    lon: number;
  }[];
}

export const RAIL_CORRIDORS: RailCorridor[] = [
  {
    id: 'eurostar-9024',
    code: 'ES 9024',
    name: 'London → Paris',
    operator: 'Eurostar e320 · LGV Nord',
    topSpeedKmh: 300,
    frequencyMin: 60,
    metroConnection: 'Paris Metro Line 4 & RER B',
    destWeatherCoords: { lat: 48.8809, lon: 2.3553, city: 'Paris' },
    stops: [
      { name: 'London St Pancras Intl', subtitle: 'Eurostar Terminal', offsetMinutes: 0, platform: 'Platform 6', lat: 51.5319, lon: -0.1263 },
      { name: 'Ashford International', subtitle: 'Kent Corridor Pass', offsetMinutes: 38, platform: 'Through', lat: 51.1436, lon: 0.8756 },
      { name: 'Calais-Fréthun', subtitle: 'Channel Tunnel Exit', offsetMinutes: 64, platform: 'Platform 2', lat: 50.9016, lon: 1.8117 },
      { name: 'Lille Europe', subtitle: 'High-Speed Junction', offsetMinutes: 90, platform: 'Through', lat: 50.6392, lon: 3.075 },
      { name: 'Paris Gare du Nord', subtitle: 'Final Destination', offsetMinutes: 136, platform: 'Platform 9', lat: 48.8809, lon: 2.3553 },
    ],
  },
  {
    id: 'hex-paddington',
    code: 'HEX 142',
    name: 'Heathrow → Paddington',
    operator: 'Heathrow Express · Class 387',
    topSpeedKmh: 160,
    frequencyMin: 15,
    metroConnection: 'Elizabeth, Bakerloo, Circle & District Lines',
    destWeatherCoords: { lat: 51.5154, lon: -0.1755, city: 'London' },
    stops: [
      { name: 'Heathrow Terminal 5', subtitle: 'Airport Origin', offsetMinutes: 0, platform: 'Platform 3', lat: 51.4723, lon: -0.4906 },
      { name: 'Heathrow Terminals 2 & 3', subtitle: 'Central Station', offsetMinutes: 6, platform: 'Platform 1', lat: 51.4713, lon: -0.4529 },
      { name: 'London Paddington', subtitle: 'Central London Terminus', offsetMinutes: 21, platform: 'Platform 6', lat: 51.5154, lon: -0.1755 },
    ],
  },
  {
    id: 'delhi-aex',
    code: 'AEX 08',
    name: 'New Delhi → IGI Airport',
    operator: 'Delhi Airport Express Metro',
    topSpeedKmh: 120,
    frequencyMin: 10,
    metroConnection: 'Yellow Line & Blue Line Interchange',
    destWeatherCoords: { lat: 28.5562, lon: 77.1, city: 'New Delhi' },
    stops: [
      { name: 'New Delhi Station', subtitle: 'City Center Hub', offsetMinutes: 0, platform: 'Platform 1', lat: 28.6426, lon: 77.2207 },
      { name: 'Shivaji Stadium', subtitle: 'Connaught Place', offsetMinutes: 4, platform: 'Platform 2', lat: 28.6295, lon: 77.2116 },
      { name: 'Dhaula Kuan', subtitle: 'Ring Road Interchange', offsetMinutes: 10, platform: 'Platform 2', lat: 28.5919, lon: 77.1618 },
      { name: 'Delhi Aerocity', subtitle: 'Hotel District', offsetMinutes: 15, platform: 'Platform 2', lat: 28.5488, lon: 77.1205 },
      { name: 'IGI Airport T3', subtitle: 'International Departures', offsetMinutes: 19, platform: 'Platform 1', lat: 28.5562, lon: 77.0869 },
    ],
  },
  {
    id: 'fra-ice',
    code: 'ICE 512',
    name: 'Frankfurt Airport → Cologne',
    operator: 'DB ICE 3neo · Schnellfahrstrecke',
    topSpeedKmh: 300,
    frequencyMin: 30,
    metroConnection: 'Cologne S-Bahn & U-Bahn Hub',
    destWeatherCoords: { lat: 50.9428, lon: 6.9592, city: 'Cologne' },
    stops: [
      { name: 'Frankfurt Airport Long-Dist', subtitle: 'Terminal 1 Bridge', offsetMinutes: 0, platform: 'Track 6', lat: 50.0531, lon: 8.5701 },
      { name: 'Limburg Süd', subtitle: 'High-Speed Bypass', offsetMinutes: 20, platform: 'Track 1', lat: 50.3826, lon: 8.0964 },
      { name: 'Siegburg / Bonn', subtitle: 'Regional Link', offsetMinutes: 42, platform: 'Track 2', lat: 50.7938, lon: 7.2029 },
      { name: 'Köln Hauptbahnhof', subtitle: 'Final Destination', offsetMinutes: 58, platform: 'Track 4', lat: 50.9428, lon: 6.9592 },
    ],
  },
];

export const SAMPLE_BOARDING_PASSES = [
  {
    id: 'pass-ba286',
    pnr: 'XK94LP',
    callsign: 'BAW286',
    flightNumber: 'BA 286',
    airline: 'British Airways',
    passengerLastName: 'MORGAN',
    originIata: 'SFO',
    originIcao: 'KSFO',
    originCity: 'San Francisco',
    destIata: 'LHR',
    destIcao: 'EGLL',
    destCity: 'London T5',
    terminal: 'T5',
    gate: 'B42',
    seat: '06A',
    group: 'Group 1',
    departureIso: new Date(Date.now() - 3 * 3600 * 1000).toISOString(),
    arrivalIso: new Date(Date.now() + 2 * 3600 * 1000 + 14 * 60 * 1000).toISOString(),
    aircraftType: 'Boeing 787-9 Dreamliner',
    cabin: 'Club World',
    carousel: 'Carousel 07',
  },
  {
    id: 'pass-ai101',
    pnr: 'AI9X4K',
    callsign: 'AIC101',
    flightNumber: 'AI 101',
    airline: 'Air India',
    passengerLastName: 'SHARMA',
    originIata: 'DEL',
    originIcao: 'VIDP',
    originCity: 'New Delhi T3',
    destIata: 'JFK',
    destIcao: 'KJFK',
    destCity: 'New York T4',
    terminal: 'T3',
    gate: 'G14',
    seat: '04K',
    group: 'Group 1',
    departureIso: new Date(Date.now() + 2 * 3600 * 1000).toISOString(),
    arrivalIso: new Date(Date.now() + 17 * 3600 * 1000).toISOString(),
    aircraftType: 'Airbus A350-900',
    cabin: 'Business',
    carousel: 'Carousel 04',
  },
];
