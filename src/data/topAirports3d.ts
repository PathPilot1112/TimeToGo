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
 * Runway layouts are simplified for the 3D model (heading + length + apron offset).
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
    runwaysLabel: '5 parallel E-W + 2 diagonal',
    runways: [
      { ident: '08R/26L', headingDeg: 88, lengthM: 3048, xM: 0, zM: -1500 },
      { ident: '09L/27R', headingDeg: 90, lengthM: 3776, xM: 0, zM: -750 },
      { ident: '09R/27L', headingDeg: 90, lengthM: 2743, xM: 0, zM: 0 },
      { ident: '10/28', headingDeg: 92, lengthM: 2743, xM: 0, zM: 750 },
      { ident: '08L/26R', headingDeg: 86, lengthM: 2743, xM: 0, zM: 1500 },
      { ident: '10/28 D', headingDeg: 120, lengthM: 2350, xM: 1600, zM: 900 },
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
    runwaysLabel: '2 parallel NW-SE',
    runways: [
      { ident: '12L/30R', headingDeg: 119, lengthM: 4000, xM: -760, zM: 760 },
      { ident: '12R/30L', headingDeg: 119, lengthM: 4447, xM: 760, zM: -760 },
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
    runwaysLabel: '5 N-S + 2 NE-SW',
    runways: [
      { ident: '17R/35L', headingDeg: 178, lengthM: 4084, xM: 0, zM: -1700 },
      { ident: '17C/35C', headingDeg: 178, lengthM: 4085, xM: 0, zM: -850 },
      { ident: '18L/36R', headingDeg: 179, lengthM: 4099, xM: 0, zM: 0 },
      { ident: '18R/36L', headingDeg: 180, lengthM: 4085, xM: 0, zM: 850 },
      { ident: '17L/35R', headingDeg: 177, lengthM: 2591, xM: 0, zM: 1700 },
      { ident: '13L/31R', headingDeg: 128, lengthM: 2835, xM: -1500, zM: 500 },
      { ident: '13R/31L', headingDeg: 128, lengthM: 2835, xM: 1500, zM: -500 },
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
    runwaysLabel: '4 N-S + 2 diagonal',
    runways: [
      { ident: '16L/34R', headingDeg: 178, lengthM: 3658, xM: -1700, zM: 0 },
      { ident: '16R/34L', headingDeg: 178, lengthM: 3658, xM: -600, zM: 0 },
      { ident: '17L/35R', headingDeg: 179, lengthM: 3658, xM: 600, zM: 0 },
      { ident: '17R/35L', headingDeg: 179, lengthM: 3658, xM: 1700, zM: 0 },
      { ident: '07/25', headingDeg: 88, lengthM: 3658, xM: 0, zM: 1500 },
      { ident: '08/26', headingDeg: 98, lengthM: 3658, xM: 0, zM: -1500 },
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
    runwaysLabel: '5 parallel N-S',
    runways: [
      { ident: '34L/16R', headingDeg: 338, lengthM: 4100, xM: 0, zM: -1800 },
      { ident: '34R/16L', headingDeg: 338, lengthM: 4100, xM: 0, zM: -900 },
      { ident: '35L/17R', headingDeg: 340, lengthM: 3060, xM: 0, zM: 0 },
      { ident: '35R/17L', headingDeg: 340, lengthM: 3060, xM: 0, zM: 900 },
      { ident: '36/18', headingDeg: 342, lengthM: 3060, xM: 0, zM: 1800 },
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
    runwaysLabel: '2 parallel E-W',
    runways: [
      { ident: '09L/27R', headingDeg: 90, lengthM: 3902, xM: 0, zM: 750 },
      { ident: '09R/27L', headingDeg: 90, lengthM: 3660, xM: 0, zM: -750 },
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
    runwaysLabel: '2 E-W + 2 NW-SE',
    runways: [
      { ident: '09/27', headingDeg: 88, lengthM: 4430, xM: -500, zM: 600 },
      { ident: '10/28', headingDeg: 98, lengthM: 3810, xM: 1100, zM: 300 },
      { ident: '11L/29R', headingDeg: 110, lengthM: 4430, xM: 0, zM: -600 },
      { ident: '11R/29L', headingDeg: 110, lengthM: 3810, xM: 1000, zM: -900 },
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
    runwaysLabel: '3 parallel N-S',
    runways: [
      { ident: '01L/19R', headingDeg: 10, lengthM: 3800, xM: -1500, zM: 0 },
      { ident: '01R/19L', headingDeg: 10, lengthM: 3600, xM: 0, zM: 0 },
      { ident: '02L/20R', headingDeg: 10, lengthM: 3800, xM: 1500, zM: 0 },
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
    runwaysLabel: '2 N-S + 2 NE-SW',
    runways: [
      { ident: '16R/34L', headingDeg: 160, lengthM: 3000, xM: -900, zM: 200 },
      { ident: '16L/34R', headingDeg: 160, lengthM: 3360, xM: 900, zM: -200 },
      { ident: '04/22', headingDeg: 40, lengthM: 2500, xM: 0, zM: 1300 },
      { ident: '05/23', headingDeg: 50, lengthM: 2500, xM: 0, zM: -1300 },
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
    runwaysLabel: '4 parallel E-W',
    runways: [
      { ident: '06L/24R', headingDeg: 70, lengthM: 2721, xM: 0, zM: -1500 },
      { ident: '06R/24L', headingDeg: 70, lengthM: 3135, xM: 0, zM: -1250 },
      { ident: '07L/25R', headingDeg: 70, lengthM: 3685, xM: 0, zM: 1250 },
      { ident: '07R/25L', headingDeg: 70, lengthM: 3382, xM: 0, zM: 1500 },
    ],
  },
];
