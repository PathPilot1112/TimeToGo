export type FlightProviderId = 'opensky' | 'flightradar24' | 'adsb.lol' | 'adsb.fi' | 'adsb.one';

export type ProviderHealthState =
  | 'healthy'
  | 'degraded'
  | 'rate_limited'
  | 'cooldown'
  | 'unavailable'
  | 'not_configured'
  | 'standby';

export interface ProviderHealth {
  id: FlightProviderId;
  name: string;
  role: 'primary' | 'backup_1' | 'backup_2' | 'backup_3' | 'backup_4';
  requiresKey: boolean;
  configured: boolean;
  state: ProviderHealthState;
  lastStatus: number | null;
  lastLatencyMs: number | null;
  lastCheckedAt: string | null;
  lastSuccessAt: string | null;
  lastError: string | null;
  remaining: number | null;
  retryAfterSec: number | null;
  cooldownUntil: string | null;
  consecutiveFailures: number;
  totalRequests: number;
  totalFailures: number;
  lastAircraftCount: number | null;
}

export interface ProvidersStatusResponse {
  activeProvider: FlightProviderId | null;
  primaryProvider: FlightProviderId;
  failoverActive: boolean;
  lastSwitchAt: string | null;
  lastSwitchReason: string | null;
  checkedAt: string;
  probed: boolean;
  probeCooldownSec: number;
  providers: ProviderHealth[];
}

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
  registration?: string | null;
  typeCode?: string | null;
  source?: FlightProviderId;
}

export interface OpenSkyMeta {
  remaining: number | null;
  retryAfter: number | null;
  cached?: boolean;
  authMode?: 'oauth2' | 'anonymous';
  activeProvider?: FlightProviderId | null;
  failoverUsed?: boolean;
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
  statusLabel?: string;
  typeCode?: string | null;
  registration?: string | null;
  altitudeFt?: number | null;
  speedKts?: number | null;
  isLive?: boolean;
  source?: string | null;
}

export interface OpenSkyStatus {
  configured: boolean;
  authMode: 'oauth2' | 'anonymous';
  remaining: number | null;
  retryAfter: number | null;
  serverTime: number;
  state?: ProviderHealthState;
  activeProvider?: FlightProviderId | null;
  failoverActive?: boolean;
  lastSwitchReason?: string | null;
  providers?: ProviderHealth[];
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

export type AppRoute = 'radar' | '3d' | 'passes' | 'trains' | 'dex';

export type AirportSize = 'large_airport' | 'medium_airport' | 'small_airport';

export interface RunwaySpec {
  leIdent: string;
  heIdent: string;
  lengthFt: number | null;
  widthFt: number | null;
  surface: string;
  lighted: boolean;
  closed: boolean;
}

export interface GlobalAirport {
  icao: string;
  iata: string | null;
  name: string;
  city: string | null;
  region: string | null;
  countryCode: string;
  countryName: string;
  continent: string;
  lat: number;
  lon: number;
  elevationFt: number | null;
  type: AirportSize;
  scheduledService: boolean;
  homeLink: string | null;
  wikipediaLink: string | null;
  runwayCount: number;
  longestRunwayM: number | null;
  longestRunwayFt: number | null;
}

export interface GlobalAirportDetail extends GlobalAirport {
  runways: RunwaySpec[];
  description: string | null;
  thumbnailUrl: string | null;
}

export type LocationPermissionState = 'granted' | 'prompt' | 'denied' | 'unsupported';
export type AltitudeSource = 'gps' | 'terrain';

export interface UserLocationInfo {
  lat: number;
  lon: number;
  label: string;
  city?: string | null;
  country?: string | null;
  elevationM?: number | null;
}
