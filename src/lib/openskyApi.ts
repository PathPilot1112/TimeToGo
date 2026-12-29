import type {
  OpenSkyFlight,
  OpenSkyStatus,
  StatesResponse,
  TrackResponse,
  WeatherCurrent,
} from '../types/opensky';

async function fetchJson<T>(url: string): Promise<T> {
  const resp = await fetch(url);
  const body = (await resp.json().catch(() => ({}))) as { error?: string } & T;
  if (!resp.ok) {
    throw new Error(body.error || `Request failed (${resp.status})`);
  }
  return body;
}

export function getOpenSkyStatus(): Promise<OpenSkyStatus> {
  return fetchJson<OpenSkyStatus>('/api/opensky/status');
}

export interface StatesQuery {
  lamin?: number;
  lomin?: number;
  lamax?: number;
  lomax?: number;
  icao24?: string;
  time?: number;
}

export async function fetchLiveStates(query: StatesQuery = {}): Promise<StatesResponse> {
  const params = new URLSearchParams();
  if (query.icao24) {
    params.set('icao24', query.icao24.toLowerCase());
  } else if (
    query.lamin !== undefined &&
    query.lomin !== undefined &&
    query.lamax !== undefined &&
    query.lomax !== undefined
  ) {
    params.set('lamin', String(query.lamin));
    params.set('lomin', String(query.lomin));
    params.set('lamax', String(query.lamax));
    params.set('lomax', String(query.lomax));
  }
  if (query.time) {
    params.set('time', String(query.time));
  }
  const qs = params.toString();

  try {
    return await fetchJson<StatesResponse>(`/api/opensky/states${qs ? `?${qs}` : ''}`);
  } catch (serverErr) {
    // If hosting server IP is filtered by OpenSky, attempt a direct anonymous browser fetch
    try {
      const directResp = await fetch(
        `https://opensky-network.org/api/states/all${qs ? `?${qs}` : ''}`,
        { signal: AbortSignal.timeout(8000) }
      );
      if (!directResp.ok) throw serverErr;
      const raw = (await directResp.json()) as { time?: number; states?: unknown[][] | null };
      const all = Array.isArray(raw.states) ? raw.states : [];
      const states = all
        .map((row) => ({
          icao24: typeof row[0] === 'string' ? row[0].toLowerCase() : '',
          callsign: typeof row[1] === 'string' ? row[1].trim() || null : null,
          origin_country: typeof row[2] === 'string' ? row[2] : 'Unknown',
          time_position: typeof row[3] === 'number' ? row[3] : null,
          last_contact: typeof row[4] === 'number' ? row[4] : 0,
          longitude: typeof row[5] === 'number' ? row[5] : null,
          latitude: typeof row[6] === 'number' ? row[6] : null,
          baro_altitude: typeof row[7] === 'number' ? row[7] : null,
          on_ground: Boolean(row[8]),
          velocity: typeof row[9] === 'number' ? row[9] : null,
          true_track: typeof row[10] === 'number' ? row[10] : null,
          vertical_rate: typeof row[11] === 'number' ? row[11] : null,
          geo_altitude: typeof row[13] === 'number' ? row[13] : null,
          squawk: typeof row[14] === 'string' ? row[14] : null,
          spi: Boolean(row[15]),
          position_source: typeof row[16] === 'number' ? row[16] : 0,
        }))
        .filter((s) => s.latitude !== null && s.longitude !== null)
        .slice(0, 350);

      return {
        time: typeof raw.time === 'number' ? raw.time : Math.floor(Date.now() / 1000),
        total: states.length,
        truncated: all.length > 350,
        states,
        meta: {
          remaining: null,
          retryAfter: null,
          cached: false,
          authMode: 'anonymous',
        },
      };
    } catch {
      throw serverErr;
    }
  }
}

export function fetchAircraftTrack(icao24: string, time = 0): Promise<TrackResponse> {
  const params = new URLSearchParams({ icao24: icao24.toLowerCase(), time: String(time) });
  return fetchJson<TrackResponse>(`/api/opensky/tracks?${params.toString()}`);
}

export function fetchAircraftFlights(
  icao24: string,
  begin?: number,
  end?: number
): Promise<{ flights: OpenSkyFlight[] }> {
  const params = new URLSearchParams({ icao24: icao24.toLowerCase() });
  if (begin) params.set('begin', String(begin));
  if (end) params.set('end', String(end));
  return fetchJson<{ flights: OpenSkyFlight[] }>(`/api/opensky/flights/aircraft?${params.toString()}`);
}

export function fetchAirportFlights(
  kind: 'arrival' | 'departure',
  airportIcao: string,
  begin?: number,
  end?: number
): Promise<{ airport: string; kind: string; begin: number; end: number; flights: OpenSkyFlight[] }> {
  const params = new URLSearchParams({ airport: airportIcao.toUpperCase() });
  if (begin) params.set('begin', String(begin));
  if (end) params.set('end', String(end));
  return fetchJson(`/api/opensky/flights/${kind}?${params.toString()}`);
}

export async function fetchWeather(lat: number, lon: number): Promise<WeatherCurrent | null> {
  try {
    const params = new URLSearchParams({ lat: String(lat), lon: String(lon) });
    const data = await fetchJson<{ current?: WeatherCurrent }>(`/api/weather?${params.toString()}`);
    return data.current ?? null;
  } catch {
    return null;
  }
}
