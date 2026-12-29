export interface AircraftState {
  icao24: string;
  callsign: string | null;
  origin_country: string;
  time_position: number | null;
  last_contact: number;
  longitude: number | null;
  latitude: number | null;
  baro_altitude: number | null;
  on_ground: boolean;
  velocity: number | null;
  true_track: number | null;
  vertical_rate: number | null;
  geo_altitude: number | null;
  squawk: string | null;
  spi: boolean;
  position_source: number;
}

export interface OpenSkyMeta {
  remaining: number | null;
  retryAfter: number | null;
  cached?: boolean;
  authMode?: 'oauth2' | 'anonymous';
}

export interface StatesResponse {
  time: number;
  total: number;
  truncated: boolean;
  states: AircraftState[];
  meta: OpenSkyMeta;
}

export interface TrackWaypoint {
  time: number;
  latitude: number;
  longitude: number;
  baro_altitude: number | null;
  true_track: number | null;
  on_ground: boolean;
}

export interface TrackResponse {
  icao24: string;
  callsign: string | null;
  startTime: number;
  endTime: number;
  path: TrackWaypoint[];
  meta?: OpenSkyMeta;
}

export interface OpenSkyFlight {
  icao24: string;
  firstSeen: number;
  estDepartureAirport: string | null;
  lastSeen: number;
  estArrivalAirport: string | null;
  callsign: string | null;
  estDepartureAirportHorizDistance: number | null;
  estDepartureAirportVertDistance: number | null;
  estArrivalAirportHorizDistance: number | null;
  estArrivalAirportVertDistance: number | null;
  departureAirportCandidatesCount: number;
  arrivalAirportCandidatesCount: number;
}

export interface OpenSkyStatus {
  configured: boolean;
  authMode: 'oauth2' | 'anonymous';
  remaining: number | null;
  retryAfter: number | null;
  serverTime: number;
}

export interface WeatherCurrent {
  temperature_2m: number;
  relative_humidity_2m: number;
  weather_code: number;
  wind_speed_10m: number;
  wind_direction_10m: number;
}

export interface BoardingPass {
  id: string;
  pnr: string;
  callsign: string;
  airline: string;
  passengerLastName: string;
  originIata: string;
  originIcao: string;
  originCity: string;
  destIata: string;
  destIcao: string;
  destCity: string;
  terminal: string;
  gate: string;
  seat: string;
  group: string;
  departureIso: string;
  arrivalIso: string;
  flightNumber: string;
  aircraftType: string;
  cabin: string;
  carousel: string;
}

export interface CachedOfflineFlight {
  id: string;
  cachedAt: number;
  state: AircraftState;
  track: TrackWaypoint[];
  originIcao?: string;
  destIcao?: string;
  note?: string;
}

export type AppRoute = 'radar' | 'passes' | 'trains' | 'spotter' | 'offline';
