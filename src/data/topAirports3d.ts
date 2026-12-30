export interface Runway3D {
  ident: string;
  headingDeg: number;
  lengthM: number;
  /** Center offset from the airport reference point, metres east (+) / west (-) */
  xM: number;
  /** Center offset from the airport reference point, metres north (+) / south (-) */
  zM: number;
}

export interface TopAirport3D {
  rank: number;
  icao: string;
  iata: string;
  name: string;
  city: string;
  country: string;
  lat: number;
  lon: number;
  /** Annual passengers (millions, ACI 2024 ranking) */
  passengersM: number;
  runways: Runway3D[];
  runwaysLabel: string;
}

/**
 * Top 10 busiest airports in the world by passenger traffic (ACI 2024).
 * Real-world cardinal runway placement with verified clearance around every terminal complex
 * (1 scene unit = 100 m; +x = East, +zM = North / -z scene, -zM = South / +z scene).
 */
export const TOP_AIRPORTS_3D: TopAirport3D[] = [
  {
    rank: 1,
    icao: 'KATL',
    iata: 'ATL',
    name: 'Hartsfield-Jackson Atlanta International',
    city: 'Atlanta',
    country: 'United States',
    lat: 33.6407,
    lon: -84.4277,
    passengersM: 108.1,
    runwaysLabel: '5 parallel E-W (2 North, 3 South)',
    runways: [
      { ident: '08L/26R', headingDeg: 90, lengthM: 2743, xM: 0, zM: 1950 },
      { ident: '08R/26L', headingDeg: 90, lengthM: 3048, xM: 0, zM: 1400 },
      { ident: '09L/27R', headingDeg: 90, lengthM: 3776, xM: 0, zM: -1400 },
      { ident: '09R/27L', headingDeg: 90, lengthM: 2743, xM: 0, zM: -1950 },
      { ident: '10/28', headingDeg: 90, lengthM: 2743, xM: 0, zM: -2500 },
    ],
  },
  {
    rank: 2,
    icao: 'OMDB',
    iata: 'DXB',
    name: 'Dubai International',
    city: 'Dubai',
    country: 'United Arab Emirates',
    lat: 25.2532,
    lon: 55.3657,
    passengersM: 92.3,
    runwaysLabel: '2 parallel NW-SE flanking T1/T3',
    runways: [
      { ident: '12R/30L', headingDeg: 119, lengthM: 4447, xM: 450, zM: 1300 },
      { ident: '12L/30R', headingDeg: 119, lengthM: 4000, xM: -450, zM: -1300 },
    ],
  },
  {
    rank: 3,
    icao: 'KDFW',
    iata: 'DFW',
    name: 'Dallas Fort Worth International',
    city: 'Dallas-Fort Worth',
    country: 'United States',
    lat: 32.8998,
    lon: -97.0403,
    passengersM: 87.8,
    runwaysLabel: '5 N-S flanking A–E + 2 diagonals',
    runways: [
      { ident: '18R/36L', headingDeg: 179, lengthM: 4085, xM: -2100, zM: 0 },
      { ident: '18L/36R', headingDeg: 179, lengthM: 4099, xM: -1550, zM: 0 },
      { ident: '17R/35L', headingDeg: 179, lengthM: 4084, xM: 1550, zM: 0 },
      { ident: '17C/35C', headingDeg: 179, lengthM: 4085, xM: 2100, zM: 0 },
      { ident: '17L/35R', headingDeg: 179, lengthM: 2591, xM: 2650, zM: -200 },
      { ident: '13R/31L', headingDeg: 132, lengthM: 2835, xM: -2250, zM: 2450 },
      { ident: '13L/31R', headingDeg: 132, lengthM: 2835, xM: 2250, zM: -2450 },
    ],
  },
  {
    rank: 4,
    icao: 'KDEN',
    iata: 'DEN',
    name: 'Denver International',
    city: 'Denver',
    country: 'United States',
    lat: 39.8561,
    lon: -104.6737,
    passengersM: 82.4,
    runwaysLabel: '4 N-S flanking A/B/C + 2 E-W',
    runways: [
      { ident: '16R/34L', headingDeg: 178, lengthM: 3658, xM: -2050, zM: 200 },
      { ident: '16L/34R', headingDeg: 178, lengthM: 3658, xM: -1500, zM: 200 },
      { ident: '17L/35R', headingDeg: 179, lengthM: 3658, xM: 1500, zM: 200 },
      { ident: '17R/35L', headingDeg: 179, lengthM: 3658, xM: 2050, zM: 200 },
      { ident: '08/26', headingDeg: 90, lengthM: 3658, xM: -400, zM: 2350 },
      { ident: '07/25', headingDeg: 90, lengthM: 3658, xM: 1600, zM: -2000 },
    ],
  },
  {
    rank: 5,
    icao: 'LTFM',
    iata: 'IST',
    name: 'Istanbul Airport',
    city: 'Istanbul',
    country: 'Türkiye',
    lat: 41.2753,
    lon: 28.7519,
    passengersM: 80.1,
    runwaysLabel: '5 parallel N-S (2 West, 3 East)',
    runways: [
      { ident: '17R/35L', headingDeg: 178, lengthM: 4100, xM: -2150, zM: 0 },
      { ident: '17L/35R', headingDeg: 178, lengthM: 4100, xM: -1650, zM: 0 },
      { ident: '16R/34L', headingDeg: 178, lengthM: 3750, xM: 1650, zM: 0 },
      { ident: '16L/34R', headingDeg: 178, lengthM: 3750, xM: 2150, zM: 0 },
      { ident: '18/36', headingDeg: 178, lengthM: 3060, xM: 2650, zM: 300 },
    ],
  },
  {
    rank: 6,
    icao: 'EGLL',
    iata: 'LHR',
    name: 'London Heathrow',
    city: 'London',
    country: 'United Kingdom',
    lat: 51.47,
    lon: -0.4543,
    passengersM: 83.9,
    runwaysLabel: '2 parallel E-W flanking T2/T3/T5',
    runways: [
      { ident: '09L/27R', headingDeg: 90, lengthM: 3902, xM: 0, zM: 1250 },
      { ident: '09R/27L', headingDeg: 90, lengthM: 3660, xM: 0, zM: -1250 },
    ],
  },
  {
    rank: 7,
    icao: 'VIDP',
    iata: 'DEL',
    name: 'Indira Gandhi International',
    city: 'New Delhi',
    country: 'India',
    lat: 28.5562,
    lon: 77.1,
    passengersM: 78.3,
    runwaysLabel: '4 parallel E-W / WNW-ESE',
    runways: [
      { ident: '09/27', headingDeg: 90, lengthM: 4430, xM: -400, zM: 1250 },
      { ident: '10/28', headingDeg: 98, lengthM: 3810, xM: 800, zM: 1900 },
      { ident: '11L/29R', headingDeg: 102, lengthM: 4430, xM: 200, zM: -1300 },
      { ident: '11R/29L', headingDeg: 102, lengthM: 3810, xM: 200, zM: -1800 },
    ],
  },
  {
    rank: 8,
    icao: 'ZGGG',
    iata: 'CAN',
    name: 'Guangzhou Baiyun International',
    city: 'Guangzhou',
    country: 'China',
    lat: 23.3924,
    lon: 113.2988,
    passengersM: 76.4,
    runwaysLabel: '3 parallel N-S flanking T1 & T2',
    runways: [
      { ident: '01/19', headingDeg: 10, lengthM: 3800, xM: -1650, zM: 0 },
      { ident: '02L/20R', headingDeg: 10, lengthM: 3600, xM: 1650, zM: 0 },
      { ident: '02R/20L', headingDeg: 10, lengthM: 3800, xM: 2200, zM: 0 },
    ],
  },
  {
    rank: 9,
    icao: 'RJTT',
    iata: 'HND',
    name: 'Tokyo Haneda',
    city: 'Tokyo',
    country: 'Japan',
    lat: 35.5494,
    lon: 139.7798,
    passengersM: 85.5,
    runwaysLabel: '2 N-S + 2 crosswind bay runways',
    runways: [
      { ident: '16R/34L', headingDeg: 158, lengthM: 3000, xM: -1600, zM: -50 },
      { ident: '16L/34R', headingDeg: 158, lengthM: 3360, xM: 1600, zM: 150 },
      { ident: '04/22', headingDeg: 42, lengthM: 2500, xM: -750, zM: -2000 },
      { ident: '05/23', headingDeg: 50, lengthM: 2500, xM: 1800, zM: 2150 },
    ],
  },
  {
    rank: 10,
    icao: 'KLAX',
    iata: 'LAX',
    name: 'Los Angeles International',
    city: 'Los Angeles',
    country: 'United States',
    lat: 33.9416,
    lon: -118.4085,
    passengersM: 76.6,
    runwaysLabel: '4 parallel E-W (2 North, 2 South)',
    runways: [
      { ident: '06L/24R', headingDeg: 83, lengthM: 2721, xM: -150, zM: 1850 },
      { ident: '06R/24L', headingDeg: 83, lengthM: 3135, xM: -150, zM: 1350 },
      { ident: '07L/25R', headingDeg: 83, lengthM: 3685, xM: 150, zM: -1350 },
      { ident: '07R/25L', headingDeg: 83, lengthM: 3382, xM: 150, zM: -1850 },
    ],
  },
];
