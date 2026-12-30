import type {
  FlightProviderId,
  GlobalAirport,
  GlobalAirportDetail,
  OpenSkyFlight,
  OpenSkyStatus,
  ProvidersStatusResponse,
  StatesResponse,
  TrackResponse,
  UserLocationInfo,
  WeatherCurrent,
} from '../types/opensky';
import type { AircraftMeta, FlightRouteInfo } from './aircraftTypes';
import { lookupRailStation } from '../data/railStations';
import { detectSpecialLivery, SPECIAL_LIVERY_ICAOS } from './specialLiveries';

async function fetchJson<T>(url: string): Promise<T> {
  const resp = await fetch(url);
  const body = (await resp.json().catch(() => ({}))) as { error?: string } & T;
  if (!resp.ok) {
    throw new Error(body.error || `Request failed (${resp.status})`);
  }
  return body;
}

export function getOpenSkyStatus(probe = false): Promise<OpenSkyStatus> {
  return fetchJson<OpenSkyStatus>(`/api/opensky/status${probe ? '?probe=1' : ''}`);
}

export function getProvidersStatus(probe = false): Promise<ProvidersStatusResponse> {
  return fetchJson<ProvidersStatusResponse>(`/api/providers/status${probe ? '?probe=1' : ''}`);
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
    // Direct browser fallback combining OpenSky + keyless adsb.lol if server proxy is unavailable
    try {
      const hasBbox =
        query.lamin !== undefined &&
        query.lomin !== undefined &&
        query.lamax !== undefined &&
        query.lomax !== undefined;

      const openSkyPromise = fetch(
        `https://opensky-network.org/api/states/all${qs ? `?${qs}` : ''}`,
        { signal: AbortSignal.timeout(8000) }
      );

      const adsbPromises: Promise<Response>[] = [];
      if (query.icao24) {
        adsbPromises.push(
          fetch(`https://api.adsb.lol/v2/hex/${query.icao24.toLowerCase()}`, {
            signal: AbortSignal.timeout(6000),
          })
        );
      } else if (hasBbox) {
        const latSpan = Math.abs(query.lamax! - query.lamin!);
        const lonSpan = Math.abs(query.lomax! - query.lomin!);
        const cols = lonSpan > 8 ? 2 : 1;
        const rows = latSpan > 8 ? 2 : 1;
        for (let r = 0; r < rows; r++) {
          for (let c = 0; c < cols; c++) {
            const ptLat = Math.min(query.lamin!, query.lamax!) + ((r + 0.5) / rows) * latSpan;
            const ptLon = Math.min(query.lomin!, query.lomax!) + ((c + 0.5) / cols) * lonSpan;
            const radiusNm = rows === 1 && cols === 1
              ? Math.max(80, Math.min(250, Math.round(Math.max(latSpan, lonSpan) * 42)))
              : 250;
            adsbPromises.push(
              fetch(`https://api.adsb.lol/v2/lat/${ptLat.toFixed(2)}/lon/${ptLon.toFixed(2)}/dist/${radiusNm}`, {
                signal: AbortSignal.timeout(6000),
              })
            );
          }
        }
      }

      const [osRes, ...adsbResList] = await Promise.allSettled([
        openSkyPromise,
        ...adsbPromises,
      ]);

      const merged = new Map<string, StatesResponse['states'][number]>();
      let serverTime = Math.floor(Date.now() / 1000);

      if (osRes.status === 'fulfilled' && osRes.value.ok) {
        const raw = (await osRes.value.json()) as { time?: number; states?: unknown[][] | null };
        if (typeof raw.time === 'number') serverTime = raw.time;
        for (const row of Array.isArray(raw.states) ? raw.states : []) {
          const icao24 = typeof row[0] === 'string' ? row[0].toLowerCase() : '';
          const lat = typeof row[6] === 'number' ? row[6] : null;
          const lon = typeof row[5] === 'number' ? row[5] : null;
          if (!icao24 || lat === null || lon === null) continue;
          merged.set(icao24, {
            icao24,
            callsign: typeof row[1] === 'string' ? row[1].trim() || null : null,
            origin_country: typeof row[2] === 'string' ? row[2] : 'Unknown',
            time_position: typeof row[3] === 'number' ? row[3] : null,
            last_contact: typeof row[4] === 'number' ? row[4] : 0,
            longitude: lon,
            latitude: lat,
            baro_altitude: typeof row[7] === 'number' ? row[7] : null,
            on_ground: Boolean(row[8]),
            velocity: typeof row[9] === 'number' ? row[9] : null,
            true_track: typeof row[10] === 'number' ? row[10] : null,
            vertical_rate: typeof row[11] === 'number' ? row[11] : null,
            geo_altitude: typeof row[13] === 'number' ? row[13] : null,
            squawk: typeof row[14] === 'string' ? row[14] : null,
            spi: Boolean(row[15]),
            position_source: typeof row[16] === 'number' ? row[16] : 0,
            source: 'opensky',
          });
        }
      }

      let activeProvider: FlightProviderId | null = merged.size > 0 ? 'opensky' : null;
      const mapV2Ac = (
        acList: Array<Record<string, unknown>>,
        src: 'adsb.lol' | 'adsb.fi' | 'adsb.one'
      ) => {
        for (const a of acList) {
          const lat = typeof a.lat === 'number' ? a.lat : null;
          const lon = typeof a.lon === 'number' ? a.lon : null;
          const hex = typeof a.hex === 'string' ? a.hex.trim().toLowerCase() : '';
          if (lat === null || lon === null || !hex) continue;
          const altRaw = a.alt_baro;
          const existing = merged.get(hex);
          merged.set(hex, {
            icao24: hex,
            callsign: (typeof a.flight === 'string' && a.flight.trim()) || existing?.callsign || null,
            origin_country: existing?.origin_country || (typeof a.ownOp === 'string' && a.ownOp.trim()) || 'ADS-B',
            time_position: serverTime,
            last_contact: serverTime,
            longitude: lon,
            latitude: lat,
            baro_altitude: typeof altRaw === 'number' ? altRaw * 0.3048 : existing?.baro_altitude ?? null,
            on_ground: altRaw === 'ground',
            velocity: typeof a.gs === 'number' ? a.gs * 0.514444 : existing?.velocity ?? null,
            true_track: typeof a.track === 'number' ? a.track : existing?.true_track ?? null,
            vertical_rate: typeof a.baro_rate === 'number' ? a.baro_rate / 196.85 : existing?.vertical_rate ?? null,
            geo_altitude: typeof a.alt_geom === 'number' ? a.alt_geom * 0.3048 : existing?.geo_altitude ?? null,
            squawk: typeof a.squawk === 'string' ? a.squawk : existing?.squawk ?? null,
            spi: Boolean(a.spi),
            position_source: 0,
            registration: (typeof a.r === 'string' && a.r.trim()) || existing?.registration || null,
            typeCode: (typeof a.t === 'string' && a.t.trim().toUpperCase()) || existing?.typeCode || null,
            source: src,
          });
        }
      };

      for (const adsbRes of adsbResList) {
        if (adsbRes.status === 'fulfilled' && adsbRes.value.ok) {
          const j = (await adsbRes.value.json()) as { ac?: Array<Record<string, unknown>> };
          mapV2Ac(j.ac ?? [], 'adsb.lol');
          if (!activeProvider && merged.size > 0) activeProvider = 'adsb.lol';
        }
      }

      // Additional keyless browser backups (adsb.fi -> adsb.one) if OpenSky and adsb.lol return nothing
      if (merged.size === 0 && (query.icao24 || hasBbox)) {
        const extraBackups: Array<{ id: 'adsb.fi' | 'adsb.one'; url: string }> = [];
        if (query.icao24) {
          const h = query.icao24.toLowerCase();
          extraBackups.push(
            { id: 'adsb.fi', url: `https://opendata.adsb.fi/api/v2/hex/${h}` },
            { id: 'adsb.one', url: `https://api.adsb.one/v2/hex/${h}` }
          );
        } else if (hasBbox) {
          const midLat = (query.lamin! + query.lamax!) / 2;
          const midLon = (query.lomin! + query.lomax!) / 2;
          const spanDeg = Math.max(Math.abs(query.lamax! - query.lamin!), Math.abs(query.lomax! - query.lomin!));
          const radiusNm = Math.max(80, Math.min(250, Math.round(spanDeg * 42)));
          extraBackups.push(
            { id: 'adsb.fi', url: `https://opendata.adsb.fi/api/v3/lat/${midLat.toFixed(2)}/lon/${midLon.toFixed(2)}/dist/${radiusNm}` },
            { id: 'adsb.one', url: `https://api.adsb.one/v2/point/${midLat.toFixed(2)}/${midLon.toFixed(2)}/${radiusNm}` }
          );
        }
        for (const bk of extraBackups) {
          try {
            const resp = await fetch(bk.url, { signal: AbortSignal.timeout(6000) });
            if (!resp.ok) continue;
            const j = (await resp.json()) as { ac?: Array<Record<string, unknown>> };
            mapV2Ac(j.ac ?? [], bk.id);
            if (merged.size > 0) {
              activeProvider = bk.id;
              break;
            }
          } catch {
            // Try next backup provider
          }
        }
      }

      if (merged.size === 0) throw serverErr;
      const allStates = Array.from(merged.values());
      const maxStates = 3500;
      return {
        time: serverTime,
        total: allStates.length,
        truncated: allStates.length > maxStates,
        states: allStates.slice(0, maxStates),
        meta: {
          remaining: null,
          retryAfter: null,
          cached: false,
          authMode: 'anonymous',
          activeProvider,
          failoverUsed: activeProvider !== 'opensky',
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

export async function fetchElevation(lat: number, lon: number): Promise<number | null> {
  try {
    const params = new URLSearchParams({ lat: lat.toFixed(3), lon: lon.toFixed(3) });
    const data = await fetchJson<{ elevationM?: number }>(`/api/elevation?${params.toString()}`);
    return typeof data.elevationM === 'number' ? data.elevationM : null;
  } catch {
    try {
      const r = await fetch(
        `https://api.open-meteo.com/v1/elevation?latitude=${lat.toFixed(3)}&longitude=${lon.toFixed(3)}`,
        { signal: AbortSignal.timeout(5000) }
      );
      if (!r.ok) return null;
      const raw = (await r.json()) as { elevation?: number[] };
      return Array.isArray(raw.elevation) && typeof raw.elevation[0] === 'number'
        ? Math.round(raw.elevation[0])
        : null;
    } catch {
      return null;
    }
  }
}

const metaCache = new Map<string, AircraftMeta>();

function safeHttpUrl(url: unknown): string | null {
  if (typeof url !== 'string' || !url.trim()) return null;
  try {
    const parsed = new URL(url.trim());
    return parsed.protocol === 'https:' || parsed.protocol === 'http:' ? parsed.toString() : null;
  } catch {
    return null;
  }
}

// Special-livery registration & ICAO24 detection is shared via ./specialLiveries

export async function lookupAircraftMeta(icao24: string): Promise<AircraftMeta | null> {
  const key = icao24.trim().toLowerCase();
  if (!/^[0-9a-f]{6}$/.test(key)) return null;
  if (metaCache.has(key)) return metaCache.get(key)!;

  try {
    const data = await fetchJson<AircraftMeta>(`/api/aircraft/lookup?icao24=${key}`);
    const sanitized: AircraftMeta = {
      ...data,
      photoUrl: safeHttpUrl(data.photoUrl),
      photoLink: safeHttpUrl(data.photoLink),
    };
    metaCache.set(key, sanitized);
    return sanitized;
  } catch {
    try {
      const [hexRes, photoRes] = await Promise.allSettled([
        fetch(`https://hexdb.io/api/v1/aircraft/${key}`, { signal: AbortSignal.timeout(5000) }),
        fetch(`https://api.planespotters.net/pub/photos/hex/${key}`, { signal: AbortSignal.timeout(5000) }),
      ]);

      let registration: string | null = null;
      let typeCode: string | null = null;
      let model: string | null = null;
      let owner: string | null = null;
      let operatorIcao: string | null = null;
      let photoUrl: string | null = null;
      let photographer: string | null = null;
      let photoLink: string | null = null;

      if (hexRes.status === 'fulfilled' && hexRes.value.ok) {
        const h = (await hexRes.value.json()) as Record<string, string | undefined>;
        registration = h.Registration?.trim() || null;
        typeCode = h.ICAOTypeCode?.trim().toUpperCase() || null;
        model = [h.Manufacturer, h.Type].filter(Boolean).join(' ').trim() || typeCode;
        owner = h.RegisteredOwners?.trim() || null;
        operatorIcao = h.OperatorFlagCode?.trim().toUpperCase() || null;
      }

      if (photoRes.status === 'fulfilled' && photoRes.value.ok) {
        const pJson = (await photoRes.value.json()) as { photos?: Array<Record<string, unknown>> };
        const p = pJson.photos?.[0];
        if (p) {
          const large = p.thumbnail_large as { src?: string } | undefined;
          const small = p.thumbnail as { src?: string } | undefined;
          photoUrl = safeHttpUrl(large?.src ?? small?.src ?? null);
          photographer = typeof p.photographer === 'string' ? p.photographer : null;
          photoLink = safeHttpUrl(p.link);
        }
      }

      if (!photoUrl && registration) {
        const regRes = await fetch(
          `https://api.planespotters.net/pub/photos/reg/${encodeURIComponent(registration)}`,
          { signal: AbortSignal.timeout(5000) }
        ).catch(() => null);
        if (regRes && regRes.ok) {
          const pJson = (await regRes.json()) as { photos?: Array<Record<string, unknown>> };
          const p = pJson.photos?.[0];
          if (p) {
            const large = p.thumbnail_large as { src?: string } | undefined;
            const small = p.thumbnail as { src?: string } | undefined;
            photoUrl = safeHttpUrl(large?.src ?? small?.src ?? null);
            photographer = typeof p.photographer === 'string' ? p.photographer : null;
            photoLink = safeHttpUrl(p.link);
          }
        }
      }

      if (!registration && SPECIAL_LIVERY_ICAOS[key]) {
        registration = SPECIAL_LIVERY_ICAOS[key].registration;
      }

      const result: AircraftMeta = {
        icao24: key,
        registration,
        typeCode,
        model,
        owner,
        operatorIcao,
        photoUrl,
        photoUrlAlt: null,
        photographer,
        photoLink,
        specialLivery: detectSpecialLivery({ icao24: key, photoLink, owner, model, registration }),
      };
      metaCache.set(key, result);
      return result;
    } catch {
      return null;
    }
  }
}

const routeCache = new Map<string, FlightRouteInfo>();

export async function fetchFlightRoute(callsign: string): Promise<FlightRouteInfo | null> {
  const key = callsign.trim().toUpperCase().replace(/[^A-Z0-9]/g, '');
  if (key.length < 3) return null;
  if (routeCache.has(key)) return routeCache.get(key)!;

  try {
    const data = await fetchJson<FlightRouteInfo>(`/api/aircraft/route?callsign=${encodeURIComponent(key)}`);
    routeCache.set(key, data);
    return data;
  } catch {
    try {
      const resp = await fetch(`https://api.adsbdb.com/v0/callsign/${encodeURIComponent(key)}`, {
        signal: AbortSignal.timeout(5000),
      });
      if (!resp.ok) return null;
      const json = (await resp.json()) as {
        response?: {
          flightroute?: {
            callsign_iata?: string;
            airline?: { name?: string; icao?: string; iata?: string; country?: string; callsign?: string };
            origin?: { iata_code?: string; icao_code?: string; name?: string; municipality?: string; country_name?: string; latitude?: number; longitude?: number };
            destination?: { iata_code?: string; icao_code?: string; name?: string; municipality?: string; country_name?: string; latitude?: number; longitude?: number };
          };
        };
      };
      const fr = json.response?.flightroute;
      if (!fr?.origin || !fr?.destination) return null;
      const info: FlightRouteInfo = {
        callsign: key,
        callsignIata: fr.callsign_iata ?? null,
        airline: fr.airline
          ? {
              name: fr.airline.name ?? null,
              icao: fr.airline.icao ?? null,
              iata: fr.airline.iata ?? null,
              country: fr.airline.country ?? null,
              radioCallsign: fr.airline.callsign ?? null,
            }
          : null,
        origin: {
          iata: fr.origin.iata_code ?? null,
          icao: fr.origin.icao_code ?? null,
          name: fr.origin.name ?? null,
          city: fr.origin.municipality ?? null,
          country: fr.origin.country_name ?? null,
          lat: typeof fr.origin.latitude === 'number' ? fr.origin.latitude : null,
          lon: typeof fr.origin.longitude === 'number' ? fr.origin.longitude : null,
        },
        destination: {
          iata: fr.destination.iata_code ?? null,
          icao: fr.destination.icao_code ?? null,
          name: fr.destination.name ?? null,
          city: fr.destination.municipality ?? null,
          country: fr.destination.country_name ?? null,
          lat: typeof fr.destination.latitude === 'number' ? fr.destination.latitude : null,
          lon: typeof fr.destination.longitude === 'number' ? fr.destination.longitude : null,
        },
      };
      routeCache.set(key, info);
      return info;
    } catch {
      return null;
    }
  }
}

export async function fetchAirportsInBounds(params: {
  lamin: number;
  lomin: number;
  lamax: number;
  lomax: number;
  zoom: number;
  limit?: number;
}): Promise<{ total: number; airports: GlobalAirport[] }> {
  const qs = new URLSearchParams({
    lamin: String(params.lamin),
    lomin: String(params.lomin),
    lamax: String(params.lamax),
    lomax: String(params.lomax),
    zoom: String(params.zoom),
    limit: String(params.limit ?? 220),
  });
  return fetchJson<{ total: number; airports: GlobalAirport[] }>(`/api/airports?${qs.toString()}`);
}

export async function searchGlobalAirports(query: string, limit = 20): Promise<{ total: number; airports: GlobalAirport[] }> {
  const qs = new URLSearchParams({ q: query, limit: String(limit) });
  return fetchJson<{ total: number; airports: GlobalAirport[] }>(`/api/airports/search?${qs.toString()}`);
}

const airportDetailCache = new Map<string, GlobalAirportDetail>();

export async function fetchAirportDetail(code: string): Promise<GlobalAirportDetail | null> {
  const key = code.trim().toUpperCase();
  if (!key) return null;
  if (airportDetailCache.has(key)) return airportDetailCache.get(key)!;
  try {
    const data = await fetchJson<GlobalAirportDetail>(`/api/airports/${encodeURIComponent(key)}`);
    airportDetailCache.set(key, data);
    return data;
  } catch {
    return null;
  }
}

export async function reverseGeocodeLocation(lat: number, lon: number): Promise<UserLocationInfo | null> {
  try {
    return await fetchJson<UserLocationInfo>(
      `/api/reverse-geocode?lat=${lat.toFixed(4)}&lon=${lon.toFixed(4)}`
    );
  } catch {
    try {
      const resp = await fetch(
        `https://photon.komoot.io/reverse?lat=${lat.toFixed(4)}&lon=${lon.toFixed(4)}`,
        { signal: AbortSignal.timeout(5000) }
      );
      if (resp.ok) {
        const json = (await resp.json()) as {
          features?: Array<{ properties?: { city?: string; town?: string; state?: string; country?: string } }>;
        };
        const p = json.features?.[0]?.properties;
        const city = p?.city || p?.town || p?.state || null;
        const country = p?.country || null;
        const label = [city, country].filter(Boolean).join(', ') || `${lat.toFixed(2)}°, ${lon.toFixed(2)}°`;
        return { lat, lon, city, country, label };
      }
    } catch {
      // Ignore fallback error
    }
    return null;
  }
}

export async function fetchIpLocation(): Promise<UserLocationInfo | null> {
  try {
    return await fetchJson<UserLocationInfo>('/api/geolocate-ip');
  } catch {
    try {
      const resp = await fetch('https://ipwho.is/', { signal: AbortSignal.timeout(5500) });
      if (!resp.ok) return null;
      const j = (await resp.json()) as {
        success?: boolean;
        latitude?: number;
        longitude?: number;
        city?: string;
        country?: string;
      };
      if (j.success === false || typeof j.latitude !== 'number' || typeof j.longitude !== 'number') {
        return null;
      }
      const city = j.city?.trim() || null;
      const country = j.country?.trim() || null;
      const cc = [city, country].filter(Boolean).join(', ');
      return {
        lat: j.latitude,
        lon: j.longitude,
        city,
        country,
        label: cc ? `Approx. ${cc}` : `Approx. ${j.latitude.toFixed(2)}°, ${j.longitude.toFixed(2)}°`,
      };
    } catch {
      return null;
    }
  }
}

// ---------------------------------------------------------------------------
// Wikimedia Commons Photo Lookup (cached client + server side)
// ---------------------------------------------------------------------------
export interface WikimediaPhoto {
  url: string | null;
  title: string | null;
  credit: string | null;
  license: string | null;
  pageUrl: string | null;
}

const wikiPhotoCache = new Map<string, WikimediaPhoto>();

export async function fetchWikimediaPhoto(query: string): Promise<WikimediaPhoto> {
  const key = query.trim().toLowerCase();
  if (!key) return { url: null, title: null, credit: null, license: null, pageUrl: null };
  if (wikiPhotoCache.has(key)) return wikiPhotoCache.get(key)!;
  try {
    const data = await fetchJson<WikimediaPhoto>(`/api/media/wikimedia?q=${encodeURIComponent(query)}`);
    const sanitized: WikimediaPhoto = {
      url: safeHttpUrl(data.url),
      title: data.title,
      credit: data.credit,
      license: data.license,
      pageUrl: safeHttpUrl(data.pageUrl),
    };
    wikiPhotoCache.set(key, sanitized);
    return sanitized;
  } catch {
    return { url: null, title: null, credit: null, license: null, pageUrl: null };
  }
}

// ---------------------------------------------------------------------------
// OpenStreetMap Overpass Stations (cached 24h on server)
// ---------------------------------------------------------------------------
export interface OsmStation {
  id: string;
  name: string;
  lat: number;
  lon: number;
  kind: 'metro' | 'rail';
  operator: string | null;
}

const osmStationCache = new Map<string, OsmStation[]>();

export async function fetchOsmStations(city: string): Promise<OsmStation[]> {
  const key = city.trim().toLowerCase();
  if (osmStationCache.has(key)) return osmStationCache.get(key)!;
  const data = await fetchJson<{ city: string; stations: OsmStation[] }>(
    `/api/osm/stations?city=${encodeURIComponent(key)}`
  );
  const stations = Array.isArray(data.stations) ? data.stations : [];
  osmStationCache.set(key, stations);
  return stations;
}

// ---------------------------------------------------------------------------
// Loko API (Indian Railways) — called DIRECTLY from browser (NO API key needed)
// Required attribution: "Train data by Loko" linking to https://loko.devh.in
// ---------------------------------------------------------------------------
const LOKO_BASE = 'https://lokox.devh.in/api/v1';

export interface LokoTrainHit {
  number: string;
  name: string;
  from?: string;
  to?: string;
  depTime?: string;
  arrTime?: string;
  duration?: string;
  raw: Record<string, unknown>;
}

export interface LokoStationHit {
  code: string;
  name: string;
  state?: string;
  raw: Record<string, unknown>;
}

export interface LokoBoardEntry {
  number: string;
  name: string;
  scheduled?: string;
  expected?: string;
  platform?: string;
  delay?: string;
  delayMin?: number | null;
  status?: string;
  notice?: string;
  destination?: string;
  raw: Record<string, unknown>;
}

export interface LokoBoardResult {
  stationCode: string;
  stationName?: string;
  stationLat?: number | null;
  stationLon?: number | null;
  trains: LokoBoardEntry[];
}

export interface LokoMapTrain {
  trainNumber: string;
  trainName?: string;
  typeId: number | null;
  dayOffset: number;
  lat: number;
  lng: number;
  bearing: number | null;
  delayMin: number | null;
  departed: boolean;
  isLive: boolean;
  curStn: string | null;
  curStnName?: string | null;
  curKm: number | null;
  nextStn: string | null;
  nextStnName?: string | null;
  nextKm: number | null;
  speed: number | null;
}

export interface LokoScheduleStop {
  code: string;
  name: string;
  arrTime?: string;
  depTime?: string;
  haltMin?: number | null;
  distanceKm?: number | null;
  day?: number | null;
  platform?: string;
  lat?: number | null;
  lon?: number | null;
  isStop: boolean;
}

export interface LokoTrainSchedule {
  trainNumber: string;
  trainName: string;
  fromStn?: string;
  toStn?: string;
  runningDays?: string;
  stations: LokoScheduleStop[];
}

/** Format date offset in IST (Asia/Kolkata) for accurate Indian Railways dates. */
export function getIstDateIso(daysAgo = 0): string {
  const istMs = Date.now() + 5.5 * 3600 * 1000 - daysAgo * 86400 * 1000;
  return new Date(istMs).toISOString().slice(0, 10);
}

function formatIsoClock(val?: string): string | undefined {
  if (!val) return undefined;
  const trimmed = val.trim();
  if (!trimmed) return undefined;
  const isoMatch = trimmed.match(/T(\d{2}:\d{2})/);
  if (isoMatch) return isoMatch[1];
  const hmMatch = trimmed.match(/^(\d{1,2}:\d{2})/);
  if (hmMatch) return hmMatch[1];
  return trimmed;
}

function asArray(payload: unknown): Record<string, unknown>[] {
  if (Array.isArray(payload)) return payload.filter((x): x is Record<string, unknown> => !!x && typeof x === 'object');
  if (payload && typeof payload === 'object') {
    const obj = payload as Record<string, unknown>;
    for (const key of ['data', 'results', 'trains', 'stations', 'board', 'departures', 'arrivals', 'items', 'days_schedule']) {
      const val = obj[key];
      if (Array.isArray(val)) return val.filter((x): x is Record<string, unknown> => !!x && typeof x === 'object');
      if (val && typeof val === 'object') {
        const inner = asArray(val);
        if (inner.length > 0) return inner;
      }
    }
  }
  return [];
}

function pickStr(obj: Record<string, unknown>, keys: string[]): string | undefined {
  for (const k of keys) {
    const v = obj[k];
    if (typeof v === 'string' && v.trim()) return v.trim();
    if (typeof v === 'number' && Number.isFinite(v)) return String(v);
  }
  return undefined;
}

export class LokoBlockedError extends Error {
  unblockUrl: string | null;
  constructor(message: string, unblockUrl: string | null = null) {
    super(message);
    this.name = 'LokoBlockedError';
    this.unblockUrl = unblockUrl;
  }
}

async function parseLokoJson(resp: Response, fallbackMsg: string): Promise<unknown> {
  const text = await resp.text();
  if (/have a nice day!|blocked\?|loko\.devh\.in\/unblock/i.test(text)) {
    const match = text.match(/https?:\/\/[^\s"'<>]+unblock[^\s"'<>]*/i);
    throw new LokoBlockedError(
      'Loko temporarily rate-limited or blocked this network IP. Complete verification on Loko or wait a moment.',
      match ? match[0] : 'https://loko.devh.in/docs#access'
    );
  }
  if (resp.status === 429) {
    throw new Error('Loko rate limit reached. Wait a few seconds and retry.');
  }
  if (!resp.ok) {
    throw new Error(`${fallbackMsg} (${resp.status})`);
  }
  try {
    return JSON.parse(text) as unknown;
  } catch {
    throw new Error(fallbackMsg);
  }
}

const resolvedStationCache = new Map<string, string>();
const resolvedTrainCache = new Map<string, string>();
const scheduleCache = new Map<string, LokoTrainSchedule>();

export async function lokoResolveNames(
  stationCodes: string[],
  trainNumbers: string[] = []
): Promise<{ stations: Record<string, string>; trains: Record<string, string> }> {
  const reqStations = Array.from(
    new Set(stationCodes.map((s) => s.trim().toUpperCase()).filter((s) => s && !resolvedStationCache.has(s)))
  ).slice(0, 60);
  const reqTrains = Array.from(
    new Set(trainNumbers.map((t) => t.trim()).filter((t) => t && !resolvedTrainCache.has(t)))
  ).slice(0, 60);

  if (reqStations.length > 0 || reqTrains.length > 0) {
    try {
      const resp = await fetch(`${LOKO_BASE}/resolve/names`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify({
          request_stations: reqStations,
          request_trains: reqTrains,
        }),
        signal: AbortSignal.timeout(8000),
      });
      const json = (await parseLokoJson(resp, 'Resolve names failed')) as Record<string, unknown>;
      const stnObj = (json.stations || json.station_names || json) as Record<string, unknown>;
      const trnObj = (json.trains || json.train_names || {}) as Record<string, unknown>;
      if (stnObj && typeof stnObj === 'object') {
        for (const [k, v] of Object.entries(stnObj)) {
          if (typeof v === 'string' && v.trim() && reqStations.includes(k.toUpperCase())) {
            resolvedStationCache.set(k.toUpperCase(), v.trim());
          }
        }
      }
      if (trnObj && typeof trnObj === 'object') {
        for (const [k, v] of Object.entries(trnObj)) {
          if (typeof v === 'string' && v.trim()) {
            resolvedTrainCache.set(k.trim(), v.trim());
          }
        }
      }
    } catch {
      // Non-fatal enrichment
    }
  }

  const stations: Record<string, string> = {};
  for (const s of stationCodes) {
    const u = s.trim().toUpperCase();
    const hit = resolvedStationCache.get(u);
    if (hit) stations[u] = hit;
  }
  const trains: Record<string, string> = {};
  for (const t of trainNumbers) {
    const clean = t.trim();
    const hit = resolvedTrainCache.get(clean);
    if (hit) trains[clean] = hit;
  }
  return { stations, trains };
}

export async function lokoSearchTrain(query: string): Promise<LokoTrainHit[]> {
  const q = query.trim();
  if (!q) return [];
  const resp = await fetch(`${LOKO_BASE}/search/train?q=${encodeURIComponent(q)}`, {
    headers: { Accept: 'application/json' },
    signal: AbortSignal.timeout(9000),
  });
  const json = await parseLokoJson(resp, 'Loko train search failed');
  const hits: LokoTrainHit[] = [];
  for (const item of asArray(json)) {
    let number = pickStr(item, ['trainNumber', 'train_number', 'train_no', 'number', 'trainNo', 'code', 'id']) || '';
    let name = pickStr(item, ['trainName', 'train_name', 'name', 'title']) || '';
    // Loko /search/train returns objects like [{ "12957": "Swarna Jayanti Rajdhani Express" }]
    if (!number) {
      for (const [k, v] of Object.entries(item)) {
        if (/^\d{4,5}$/.test(k.trim()) && typeof v === 'string' && v.trim()) {
          number = k.trim();
          name = v.trim();
          break;
        }
      }
    }
    if (!number && !name) continue;
    hits.push({
      number,
      name: name || 'Indian Railways Train',
      from: pickStr(item, ['source', 'from_name', 'from', 'origin', 'srcName', 'fromStation', 'from_code']),
      to: pickStr(item, ['destination', 'to_name', 'to', 'destName', 'toStation', 'to_code']),
      raw: item,
    });
  }
  return hits;
}

export async function lokoSearchStation(query: string): Promise<LokoStationHit[]> {
  const q = query.trim();
  if (!q) return [];
  const resp = await fetch(`${LOKO_BASE}/search/station?q=${encodeURIComponent(q)}`, {
    headers: { Accept: 'application/json' },
    signal: AbortSignal.timeout(9000),
  });
  const json = await parseLokoJson(resp, 'Loko station search failed');
  return asArray(json)
    .map((item) => ({
      code: (pickStr(item, ['code', 'stationCode', 'station_code', 'stnCode', 'id']) || '').toUpperCase(),
      name: pickStr(item, ['name', 'stationName', 'station_name', 'title']) || 'Station',
      state: pickStr(item, ['state', 'zone', 'city']),
      raw: item,
    }))
    .filter((s) => s.code);
}

export async function lokoStationBoardFull(stationCode: string, limit = 16): Promise<LokoBoardResult> {
  const code = stationCode.trim().toUpperCase();
  if (!code) return { stationCode: '', trains: [] };
  const resp = await fetch(
    `${LOKO_BASE}/station/${encodeURIComponent(code)}/board?show=all&hours=6&limit=${limit}`,
    {
      headers: { Accept: 'application/json' },
      signal: AbortSignal.timeout(10000),
    }
  );
  const json = await parseLokoJson(resp, `Loko board unavailable for ${code}`);
  const root = json && typeof json === 'object' && !Array.isArray(json) ? (json as Record<string, unknown>) : {};
  const stn =
    root.station && typeof root.station === 'object' ? (root.station as Record<string, unknown>) : null;
  const rows = asArray(json);

  const trains: LokoBoardEntry[] = rows.map((item) => {
    const depIso = pickStr(item, ['departs_at', 'scheduledDeparture', 'std', 'scheduled', 'departure', 'time']);
    const arrIso = pickStr(item, ['arrives_at', 'scheduledArrival', 'sta', 'arrival']);
    const dMin = pickNum(item, ['delay_min', 'delayMin', 'delayMinutes', 'typical_delay_min']);
    const st = pickStr(item, ['status', 'notice']);
    const delayLabel =
      dMin !== null
        ? Math.round(dMin) <= 1
          ? 'On time'
          : `+${Math.round(dMin)} min`
        : pickStr(item, ['delay', 'status']);

    return {
      number: pickStr(item, ['train_no', 'trainNumber', 'train_number', 'number', 'trainNo']) || '—',
      name: pickStr(item, ['train_name', 'trainName', 'name']) || 'Express',
      scheduled: formatIsoClock(depIso || arrIso),
      expected: formatIsoClock(pickStr(item, ['expectedDeparture', 'etd', 'expected', 'eta']) || depIso || arrIso),
      platform: pickStr(item, ['platform', 'pf', 'platformNo']),
      delay: delayLabel,
      delayMin: dMin !== null ? Math.round(dMin) : null,
      status: st,
      notice: pickStr(item, ['notice']),
      destination: pickStr(item, ['to_name', 'destination', 'to', 'destName', 'toStation']),
      raw: item,
    };
  });

  return {
    stationCode: stn ? pickStr(stn, ['code']) || code : code,
    stationName: stn ? pickStr(stn, ['name']) : undefined,
    stationLat: stn ? pickNum(stn, ['lat', 'latitude']) : null,
    stationLon: stn ? pickNum(stn, ['lng', 'lon', 'longitude']) : null,
    trains,
  };
}

export async function lokoStationBoard(stationCode: string, limit = 16): Promise<LokoBoardEntry[]> {
  const res = await lokoStationBoardFull(stationCode, limit);
  return res.trains;
}

export async function lokoTrainSchedule(trainNumber: string): Promise<LokoTrainSchedule | null> {
  const num = trainNumber.trim();
  if (!num) return null;
  if (scheduleCache.has(num)) return scheduleCache.get(num)!;
  try {
    const resp = await fetch(`${LOKO_BASE}/train/schedule`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({ train: num }),
      signal: AbortSignal.timeout(9000),
    });
    const json = await parseLokoJson(resp, `Schedule unavailable for ${num}`);
    if (!json || typeof json !== 'object' || Array.isArray(json)) return null;
    const root = unwrapLokoRoot(json as Record<string, unknown>);
    const stationsRaw = asArray(root.stations).length > 0 ? asArray(root.stations) : asArray(root.route);
    const stations: LokoScheduleStop[] = stationsRaw.map((st) => {
      const lat = pickNum(st, ['lat', 'latitude']);
      const lon = pickNum(st, ['lng', 'lon', 'longitude']);
      const arrT = pickStr(st, ['arr_time', 'arr', 'arrival']);
      const depT = pickStr(st, ['dep_time', 'dep', 'departure']);
      return {
        code: (pickStr(st, ['code', 'station_code', 'stationCode']) || '').toUpperCase(),
        name: pickStr(st, ['name', 'station_name', 'stationName']) || '',
        arrTime: arrT && arrT !== '00:00' ? arrT : undefined,
        depTime: depT && depT !== '00:00' ? depT : undefined,
        haltMin: pickNum(st, ['halt_min', 'halt']),
        distanceKm: pickNum(st, ['distance_km', 'distance', 'km']),
        day: pickNum(st, ['day', 'day_num']),
        platform: pickStr(st, ['platform', 'pf']),
        lat: lat !== null && lat >= 5 && lat <= 38 ? lat : null,
        lon: lon !== null && lon >= 66 && lon <= 99 ? lon : null,
        isStop: typeof st.is_stop === 'boolean' ? st.is_stop : typeof st.stops === 'boolean' ? st.stops : true,
      };
    });

    const parsed: LokoTrainSchedule = {
      trainNumber: pickStr(root, ['train_number', 'trainNumber']) || num,
      trainName: pickStr(root, ['train_name', 'trainName', 'name']) || `Train ${num}`,
      fromStn: pickStr(root, ['from_stn', 'source_station', 'from']),
      toStn: pickStr(root, ['to_stn', 'destination_station', 'to']),
      runningDays: pickStr(root, ['running_days', 'runningDays']),
      stations,
    };
    if (parsed.trainName) resolvedTrainCache.set(parsed.trainNumber, parsed.trainName);
    for (const st of parsed.stations) {
      if (st.code && st.name) resolvedStationCache.set(st.code, st.name);
    }
    scheduleCache.set(num, parsed);
    return parsed;
  } catch (err) {
    if (err instanceof LokoBlockedError) throw err;
    return null;
  }
}

export async function lokoLiveMap(): Promise<{ trains: LokoMapTrain[]; totalRunning: number }> {
  const resp = await fetch(`${LOKO_BASE}/live/map`, {
    headers: { Accept: 'application/json' },
    signal: AbortSignal.timeout(12000),
  });
  const json = await parseLokoJson(resp, 'Live pan-India train map unavailable');
  const root = json && typeof json === 'object' && !Array.isArray(json) ? (json as Record<string, unknown>) : {};
  const meta = root.meta && typeof root.meta === 'object' ? (root.meta as Record<string, unknown>) : {};
  const totalRunning = pickNum(meta, ['running', 'total', 'live']) ?? 0;

  const rawRows = Array.isArray(root.data) ? root.data : Array.isArray(json) ? json : [];
  const trains: LokoMapTrain[] = [];

  for (const row of rawRows) {
    if (Array.isArray(row) && row.length >= 6) {
      // [trainNo, typeId, dayOffset, lat, lng, bearing, delayMins, departed, isLive, curStn, curKm, nextStn, nextKm, speed]
      const trainNumber = String(row[0] ?? '').trim();
      const lat = typeof row[3] === 'number' ? row[3] : Number(row[3]);
      const lng = typeof row[4] === 'number' ? row[4] : Number(row[4]);
      if (!trainNumber || !Number.isFinite(lat) || !Number.isFinite(lng) || lat < 5 || lat > 38 || lng < 66 || lng > 99) {
        continue;
      }
      const curStn = typeof row[9] === 'string' && row[9].trim() ? row[9].trim().toUpperCase() : null;
      const nextStn = typeof row[11] === 'string' && row[11].trim() ? row[11].trim().toUpperCase() : null;
      trains.push({
        trainNumber,
        trainName: resolvedTrainCache.get(trainNumber),
        typeId: typeof row[1] === 'number' ? row[1] : null,
        dayOffset: typeof row[2] === 'number' && row[2] >= 0 ? Math.min(3, Math.round(row[2])) : 0,
        lat,
        lng,
        bearing: typeof row[5] === 'number' && Number.isFinite(row[5]) ? row[5] : null,
        delayMin: typeof row[6] === 'number' && Number.isFinite(row[6]) ? Math.round(row[6]) : null,
        departed: row[7] === 1 || row[7] === true,
        isLive: row[8] === 1 || row[8] === true,
        curStn,
        curStnName: curStn ? resolvedStationCache.get(curStn) || lookupRailStation(curStn)?.name || null : null,
        curKm: typeof row[10] === 'number' && Number.isFinite(row[10]) ? row[10] : null,
        nextStn,
        nextStnName: nextStn ? resolvedStationCache.get(nextStn) || lookupRailStation(nextStn)?.name || null : null,
        nextKm: typeof row[12] === 'number' && Number.isFinite(row[12]) ? row[12] : null,
        speed: typeof row[13] === 'number' && Number.isFinite(row[13]) ? row[13] : null,
      });
    }
  }

  return { trains, totalRunning: totalRunning > 0 ? Math.round(totalRunning) : trains.length };
}

export interface LokoStopEntry {
  code: string;
  name: string;
  scheduledArr?: string;
  expectedArr?: string;
  scheduledDep?: string;
  expectedDep?: string;
  platform?: string;
  delayMin: number | null;
  distanceKm?: number | null;
  lat?: number | null;
  lon?: number | null;
  passed: boolean;
  isCurrent: boolean;
}

export interface LokoLiveStatusParsed {
  trainNumber: string;
  trainName: string;
  journeyDate: string;
  runningStatus: string | null;
  positionText: string | null;
  currentStationCode: string | null;
  currentStationName: string | null;
  currentLat: number | null;
  currentLon: number | null;
  nextStationCode: string | null;
  nextStationName: string | null;
  nextExpectedTime: string | null;
  delayMin: number | null;
  platform: string | null;
  originCode: string | null;
  originName: string | null;
  destCode: string | null;
  destName: string | null;
  stops: LokoStopEntry[];
  updatedAt: string | null;
  raw: Record<string, unknown>;
}

function pickNum(obj: Record<string, unknown>, keys: string[]): number | null {
  for (const k of keys) {
    const v = obj[k];
    if (typeof v === 'number' && Number.isFinite(v)) return v;
    if (typeof v === 'string') {
      const m = v.match(/-?\d+(\.\d+)?/);
      if (m) {
        const n = Number(m[0]);
        if (Number.isFinite(n)) return n;
      }
    }
  }
  return null;
}

function pickBool(obj: Record<string, unknown>, keys: string[]): boolean {
  for (const k of keys) {
    if (typeof obj[k] === 'boolean') return Boolean(obj[k]);
    if (obj[k] === 1) return true;
  }
  return false;
}

function unwrapLokoRoot(payload: Record<string, unknown>): Record<string, unknown> {
  const data = payload.data;
  if (data && typeof data === 'object' && !Array.isArray(data)) {
    return data as Record<string, unknown>;
  }
  return payload;
}

function extractPlatformFromScheduleRow(st: Record<string, unknown>): string | undefined {
  const direct = pickStr(st, ['platform', 'platform_number', 'platformNo', 'pf']);
  if (direct && direct !== '0') return direct;
  if (Array.isArray(st.platform_info) && st.platform_info.length > 0) {
    const first = st.platform_info[0];
    if (first && typeof first === 'object') {
      const pf = pickStr(first as Record<string, unknown>, ['platform_number', 'platform']);
      if (pf && pf !== '0') return pf;
    }
  }
  return undefined;
}

export function parseLokoLiveStatus(
  trainNumber: string,
  journeyDate: string,
  payload: Record<string, unknown>,
  schedule?: LokoTrainSchedule | null
): LokoLiveStatusParsed {
  const root = unwrapLokoRoot(payload);
  const currentObj =
    (root.current_station && typeof root.current_station === 'object'
      ? (root.current_station as Record<string, unknown>)
      : null) ||
    (root.currentStation && typeof root.currentStation === 'object'
      ? (root.currentStation as Record<string, unknown>)
      : null);

  const schedByCode = new Map<string, LokoScheduleStop>();
  if (schedule) {
    for (const s of schedule.stations) {
      if (s.code) schedByCode.set(s.code, s);
    }
  }

  // Loko's /train/live/status puts per-stop timings in "days_schedule"
  const rawScheduleRows =
    asArray(root.days_schedule).length > 0
      ? asArray(root.days_schedule)
      : asArray(root.stops).length > 0
        ? asArray(root.stops)
        : asArray(root.route).length > 0
          ? asArray(root.route)
          : asArray(root.stations).length > 0
            ? asArray(root.stations)
            : asArray(root.stoppages);

  let currentStationCode =
    pickStr(root, ['curStn', 'current_station_code', 'currentStationCode', 'stnCode']) ||
    (currentObj ? pickStr(currentObj, ['code', 'station_code', 'stationCode', 'stnCode']) : undefined) ||
    (typeof root.current_station === 'string' ? root.current_station.trim().toUpperCase() : undefined) ||
    null;
  if (currentStationCode) currentStationCode = currentStationCode.toUpperCase();

  let currentStationName =
    pickStr(root, ['current_station_name', 'currentStationName']) ||
    (currentObj ? pickStr(currentObj, ['name', 'station_name', 'stationName']) : undefined) ||
    (currentStationCode ? schedByCode.get(currentStationCode)?.name || resolvedStationCache.get(currentStationCode) || lookupRailStation(currentStationCode)?.name : undefined) ||
    null;

  // Check if Loko included non-stopping pass-through stations (`stops: false`) alongside real halts (`stops: true`)
  const hasRealStopFlags = rawScheduleRows.some((r) => r.stops === true || r.is_stop === true);
  const departedCurStn = typeof root.departedCurStn === 'boolean' ? root.departedCurStn : undefined;

  let curRowLat: number | null = null;
  let curRowLon: number | null = null;
  let curRowPlatform: string | undefined;
  let curRowDelay: number | null = null;
  let passedUntilCode: string | null = null;

  for (const r of rawScheduleRows) {
    const code = (pickStr(r, ['station_code', 'stationCode', 'code', 'stnCode']) || '').toUpperCase();
    const rowDep = pickBool(r, ['departed', 'passed', 'has_passed', 'hasPassed', 'visited']);
    if (rowDep && code) passedUntilCode = code;
    if (currentStationCode && code === currentStationCode) {
      const rLat = pickNum(r, ['lat', 'latitude']);
      const rLon = pickNum(r, ['lng', 'lon', 'longitude']);
      if (rLat !== null && rLat >= 5 && rLat <= 38) curRowLat = rLat;
      if (rLon !== null && rLon >= 66 && rLon <= 99) curRowLon = rLon;
      curRowPlatform = extractPlatformFromScheduleRow(r);
      curRowDelay = pickNum(r, ['delay_in_arrival', 'delay_in_departure', 'delay_min', 'delayMin', 'delay']);
    }
  }

  const filteredRows = hasRealStopFlags
    ? rawScheduleRows.filter((r) => r.stops !== false && r.is_stop !== false)
    : rawScheduleRows;

  let stops: LokoStopEntry[] = filteredRows.map((st) => {
    const code = (pickStr(st, ['station_code', 'stationCode', 'code', 'stnCode']) || '').toUpperCase();
    const sched = schedByCode.get(code);
    const name =
      pickStr(st, ['station_name', 'stationName', 'name']) ||
      sched?.name ||
      resolvedStationCache.get(code) ||
      lookupRailStation(code)?.name ||
      code ||
      'Station';
    const statusStr = (pickStr(st, ['status', 'state']) || '').toLowerCase();
    const isCurrent =
      pickBool(st, ['is_current', 'isCurrent', 'current']) ||
      statusStr.includes('current') ||
      (Boolean(currentStationCode) && code === currentStationCode);
    const passed =
      pickBool(st, ['departed', 'passed', 'has_passed', 'hasPassed', 'visited']) ||
      statusStr.includes('passed') ||
      statusStr.includes('departed') ||
      statusStr.includes('completed');
    const delayMin = pickNum(st, [
      'delay_in_arrival',
      'delay_in_departure',
      'delay_min',
      'delayMin',
      'delay',
      'arrival_delay',
      'dep_delay',
      'delayMinutes',
    ]);
    const lat = pickNum(st, ['lat', 'latitude']) ?? sched?.lat ?? lookupRailStation(code)?.lat ?? null;
    const lon = pickNum(st, ['lng', 'lon', 'longitude']) ?? sched?.lon ?? lookupRailStation(code)?.lon ?? null;
    const schArr = pickStr(st, ['sch_arrival_time', 'scheduled_arrival', 'scheduledArrival', 'sta', 'sch_arr', 'arrival_planned']) || sched?.arrTime;
    const actArr = pickStr(st, ['actual_arrival_time', 'expected_arrival', 'expectedArrival', 'actual_arrival', 'eta', 'act_arr', 'arrival_actual']);
    const schDep = pickStr(st, ['sch_departure_time', 'scheduled_departure', 'scheduledDeparture', 'std', 'sch_dep', 'departure_planned']) || sched?.depTime;
    const actDep = pickStr(st, ['actual_departure_time', 'expected_departure', 'expectedDeparture', 'actual_departure', 'etd', 'act_dep', 'departure_actual']);

    return {
      code,
      name,
      scheduledArr: schArr,
      expectedArr: actArr,
      scheduledDep: schDep,
      expectedDep: actDep,
      platform: extractPlatformFromScheduleRow(st) || sched?.platform,
      delayMin: delayMin !== null ? Math.round(delayMin) : null,
      distanceKm: pickNum(st, ['distance', 'distance_km', 'distanceKm', 'dist']) ?? sched?.distanceKm ?? null,
      lat: lat !== null && lat >= 5 && lat <= 38 ? lat : null,
      lon: lon !== null && lon >= 66 && lon <= 99 ? lon : null,
      passed,
      isCurrent,
    };
  });

  // If days_schedule is empty (e.g. not_started / cancelled / unstarted), populate scheduled halts from /train/schedule
  if (stops.length === 0 && schedule && schedule.stations.length > 0) {
    stops = schedule.stations
      .filter((s) => s.isStop)
      .map((s) => ({
        code: s.code,
        name: s.name || s.code,
        scheduledArr: s.arrTime,
        scheduledDep: s.depTime,
        platform: s.platform,
        delayMin: null,
        distanceKm: s.distanceKm ?? null,
        lat: s.lat ?? lookupRailStation(s.code)?.lat ?? null,
        lon: s.lon ?? lookupRailStation(s.code)?.lon ?? null,
        passed: false,
        isCurrent: Boolean(currentStationCode && s.code === currentStationCode),
      }));
  }

  // Derive or synchronize current stop index (even if curStn was a non-stopping cabin between halts!)
  let currentIdx = stops.findIndex((s) => s.isCurrent);
  if (currentIdx === -1 && stops.length > 0) {
    let lastPassed = -1;
    for (let i = 0; i < stops.length; i++) {
      if (stops[i].passed || (passedUntilCode && stops[i].code === passedUntilCode)) {
        lastPassed = i;
      }
    }
    if (lastPassed >= 0) {
      currentIdx = lastPassed;
      stops[currentIdx].isCurrent = true;
    }
  }
  if (currentIdx >= 0) {
    for (let i = 0; i < currentIdx; i++) {
      stops[i].passed = true;
    }
    if (!currentStationCode && stops[currentIdx].code) currentStationCode = stops[currentIdx].code;
    if (!currentStationName && stops[currentIdx].name) currentStationName = stops[currentIdx].name;
  }

  const nextStop =
    currentIdx >= 0 && currentIdx + 1 < stops.length
      ? stops[currentIdx + 1]
      : stops.find((s) => !s.passed && !s.isCurrent) ?? null;
  const originStop = stops[0] ?? null;
  const destStop = stops.length > 1 ? stops[stops.length - 1] : null;

  const rootLat =
    pickNum(root, ['lat', 'latitude']) ??
    (currentObj ? pickNum(currentObj, ['lat', 'latitude']) : null) ??
    curRowLat ??
    (currentIdx >= 0 ? stops[currentIdx].lat ?? null : null);
  const rootLon =
    pickNum(root, ['lng', 'lon', 'longitude']) ??
    (currentObj ? pickNum(currentObj, ['lng', 'lon', 'longitude']) : null) ??
    curRowLon ??
    (currentIdx >= 0 ? stops[currentIdx].lon ?? null : null);

  const delayRaw =
    pickNum(root, ['delay', 'delay_min', 'delayMin', 'delayMinutes', 'late_min']) ??
    curRowDelay ??
    (currentIdx >= 0 ? stops[currentIdx].delayMin : null);

  const runningStatus =
    pickStr(root, ['running_status', 'running status', 'runningStatus', 'status', 'train_status']) || null;

  const originCode =
    (
      pickStr(root, ['source_station', 'from_stn', 'source_code', 'origin_code', 'from_code', 'src']) ||
      schedule?.fromStn ||
      originStop?.code ||
      ''
    ).toUpperCase() || null;
  const originName =
    pickStr(root, ['source_name', 'source', 'origin', 'from']) ||
    (originCode ? schedByCode.get(originCode)?.name || resolvedStationCache.get(originCode) || lookupRailStation(originCode)?.name : undefined) ||
    originStop?.name ||
    null;

  const destCode =
    (
      pickStr(root, ['destination_station', 'to_stn', 'destination_code', 'dest_code', 'to_code', 'dst']) ||
      schedule?.toStn ||
      destStop?.code ||
      ''
    ).toUpperCase() || null;
  const destName =
    pickStr(root, ['destination_name', 'destination', 'to']) ||
    (destCode ? schedByCode.get(destCode)?.name || resolvedStationCache.get(destCode) || lookupRailStation(destCode)?.name : undefined) ||
    destStop?.name ||
    null;

  // Build readable position summary from Loko fields
  let positionText: string | null =
    typeof root.position === 'string'
      ? root.position.trim() || null
      : pickStr(root, ['position_text', 'current_location', 'currentLocation', 'message', 'status_text']) || null;

  const cancelInfo =
    root.cancelled_info && typeof root.cancelled_info === 'object'
      ? JSON.stringify(root.cancelled_info)
      : pickStr(root, ['cancelled_info', 'rescheduled_info']);
  if (!positionText && cancelInfo) {
    positionText = cancelInfo;
  } else if (!positionText && currentStationCode) {
    const stnDisplay = currentStationName || currentStationCode;
    if (runningStatus === 'end') {
      positionText = `Arrived at destination terminal ${stnDisplay}.`;
    } else if (departedCurStn === true) {
      positionText = nextStop
        ? `Departed ${stnDisplay}, heading toward ${nextStop.name}.`
        : `Departed ${stnDisplay}.`;
    } else if (departedCurStn === false) {
      positionText = `At ${stnDisplay}.`;
    }
  }

  return {
    trainNumber: pickStr(root, ['train_number', 'trainNumber', 'number', 'trainNo']) || schedule?.trainNumber || trainNumber,
    trainName:
      pickStr(root, ['train_name', 'trainName', 'name', 'title']) ||
      schedule?.trainName ||
      resolvedTrainCache.get(trainNumber) ||
      `Train ${trainNumber}`,
    journeyDate: pickStr(root, ['start_date', 'journey_date', 'journeyDate', 'date']) || journeyDate,
    runningStatus,
    positionText,
    currentStationCode,
    currentStationName,
    currentLat: rootLat !== null && rootLat >= 5 && rootLat <= 38 ? rootLat : null,
    currentLon: rootLon !== null && rootLon >= 66 && rootLon <= 99 ? rootLon : null,
    nextStationCode: nextStop?.code || null,
    nextStationName: nextStop?.name || null,
    nextExpectedTime: nextStop?.expectedArr || nextStop?.scheduledArr || nextStop?.expectedDep || nextStop?.scheduledDep || null,
    delayMin: delayRaw !== null ? Math.round(delayRaw) : null,
    platform:
      pickStr(root, ['platform', 'current_platform', 'platformNo']) ||
      curRowPlatform ||
      (currentIdx >= 0 ? stops[currentIdx].platform ?? null : null) ||
      null,
    originCode,
    originName,
    destCode,
    destName,
    stops,
    updatedAt: pickStr(root, ['lastUpdated', 'updated_at', 'updatedAt', 'last_updated']) || null,
    raw: payload,
  };
}

export async function lokoLiveStatus(trainNumber: string, startDate?: string): Promise<Record<string, unknown>> {
  const num = trainNumber.trim();
  if (!num) throw new Error('Enter a valid train number.');
  const date = startDate || getIstDateIso(0);
  const resp = await fetch(`${LOKO_BASE}/train/live/status`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({
      train_number: num,
      date,
    }),
    signal: AbortSignal.timeout(10000),
  });
  const json = await parseLokoJson(resp, `Live running status unavailable for ${num}`);
  if (!json || typeof json !== 'object' || Array.isArray(json)) {
    throw new Error(`Unexpected response for train ${num}`);
  }
  return json as Record<string, unknown>;
}

export async function lokoLiveStatusWithStops(
  trainNumber: string,
  daysAgo?: number
): Promise<LokoLiveStatusParsed> {
  const num = trainNumber.trim();
  const targetOffset = daysAgo ?? 0;
  const date = getIstDateIso(targetOffset);

  const [liveRes, schedRes] = await Promise.allSettled([
    lokoLiveStatus(num, date),
    lokoTrainSchedule(num),
  ]);

  let schedule = schedRes.status === 'fulfilled' ? schedRes.value : null;
  if (liveRes.status === 'rejected') {
    throw liveRes.reason;
  }

  let usedDate = date;
  let parsed = parseLokoLiveStatus(num, usedDate, liveRes.value, schedule);

  // For overnight trains when daysAgo wasn't explicitly locked, check yesterday if today's run hasn't started yet
  const rs = (parsed.runningStatus || '').toLowerCase();
  if (
    daysAgo === undefined &&
    (rs === 'not_started' || rs.includes('not started'))
  ) {
    const yDate = getIstDateIso(1);
    try {
      const yPayload = await lokoLiveStatus(num, yDate);
      const yParsed = parseLokoLiveStatus(num, yDate, yPayload, schedule);
      const yrs = (yParsed.runningStatus || '').toLowerCase();
      if (yrs && yrs !== 'not_started' && !yrs.includes('not started')) {
        parsed = yParsed;
      }
    } catch {
      // Keep original parsed status
    }
  }

  // If schedule didn't resolve yet and stop names are still bare codes, fetch resolve/names once
  const unnamedCodes = Array.from(
    new Set(
      [
        parsed.currentStationCode,
        parsed.originCode,
        parsed.destCode,
        ...parsed.stops.filter((s) => s.code && s.name === s.code).map((s) => s.code),
      ].filter((c): c is string => Boolean(c))
    )
  );
  if (unnamedCodes.length > 0 && !schedule) {
    await lokoResolveNames(unnamedCodes, [parsed.trainNumber]);
    parsed = parseLokoLiveStatus(num, parsed.journeyDate, parsed.raw, null);
  }

  return parsed;
}

export async function lokoSearchRoute(fromCode: string, toCode: string, date?: string): Promise<LokoTrainHit[]> {
  const from = fromCode.trim().toUpperCase();
  const to = toCode.trim().toUpperCase();
  const travelDate = date || getIstDateIso(0);
  const resp = await fetch(`${LOKO_BASE}/search/route`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ from, to, date: travelDate }),
    signal: AbortSignal.timeout(10000),
  });
  const json = await parseLokoJson(resp, 'Route lookup failed');
  return asArray(json)
    .map((item) => {
      const fName = pickStr(item, ['from_name', 'from_code', 'from', 'source']);
      const tName = pickStr(item, ['to_name', 'to_code', 'to', 'destination']);
      const depTime = pickStr(item, ['dep_time', 'departureTime', 'std']);
      const arrTime = pickStr(item, ['arr_time', 'arrivalTime', 'sta']);
      const duration = pickStr(item, ['duration']);
      return {
        number: pickStr(item, ['number', 'trainNumber', 'train_number', 'train_no', 'trainNo']) || '—',
        name: pickStr(item, ['name', 'trainName', 'train_name']) || 'Train',
        from: [fName, depTime].filter(Boolean).join(' · ') || undefined,
        to: [tName, arrTime, duration].filter(Boolean).join(' · ') || undefined,
        depTime,
        arrTime,
        duration,
        raw: item,
      };
    })
    .filter((t) => t.number !== '—' || t.name !== 'Train');
}

export interface LiveExtractedTrain {
  status: LokoLiveStatusParsed;
  lat: number;
  lon: number;
  dayOffset?: number;
  bearing?: number | null;
  speed?: number | null;
}

/**
 * Resolves a train's real map coordinate from Loko's live GPS/station data or fallback station atlas.
 */
export function resolveTrainPosition(parsed: LokoLiveStatusParsed): { lat: number; lon: number } | null {
  if (parsed.currentLat !== null && parsed.currentLon !== null) {
    return { lat: parsed.currentLat, lon: parsed.currentLon };
  }
  const curFallback = lookupRailStation(parsed.currentStationCode);
  if (curFallback) return { lat: curFallback.lat, lon: curFallback.lon };

  for (let i = parsed.stops.length - 1; i >= 0; i--) {
    const st = parsed.stops[i];
    if (st.isCurrent || st.passed) {
      if (st.lat !== null && st.lat !== undefined && st.lon !== null && st.lon !== undefined) {
        return { lat: st.lat, lon: st.lon };
      }
      const stFallback = lookupRailStation(st.code);
      if (stFallback) return { lat: stFallback.lat, lon: stFallback.lon };
    }
  }
  const orig = lookupRailStation(parsed.originCode);
  if (orig) return { lat: orig.lat, lon: orig.lon };
  const dest = lookupRailStation(parsed.destCode);
  if (dest) return { lat: dest.lat, lon: dest.lon };
  return null;
}

/**
 * Fetches all currently running trains across India in a single call to Loko's /live/map
 * and enriches priority express & live trains cleanly.
 */
export async function extractRunningTrains(options: {
  trainNumbers: string[];
  signal?: AbortSignal;
  onTrainFound?: (train: LiveExtractedTrain) => void;
  onProgress?: (checked: number, total: number) => void;
}): Promise<{ trains: LiveExtractedTrain[]; blockedError: LokoBlockedError | null; totalNetworkRunning?: number }> {
  const { trainNumbers, onProgress } = options;
  try {
    const { trains: mapTrains, totalRunning } = await lokoLiveMap();
    const prioritySet = new Set(trainNumbers.map((n) => n.trim()));

    // Prioritize trunk express services + confirmed live GPS runs so map pins stay fast & responsive
    const sorted = [...mapTrains].sort((a, b) => {
      const ap = prioritySet.has(a.trainNumber) ? 2 : a.isLive ? 1 : 0;
      const bp = prioritySet.has(b.trainNumber) ? 2 : b.isLive ? 1 : 0;
      return bp - ap;
    });

    const visibleSlice = sorted.slice(0, 260);
    const stationCodes = visibleSlice
      .flatMap((t) => [t.curStn, t.nextStn])
      .filter((c): c is string => Boolean(c));
    const topNumbers = visibleSlice.slice(0, 60).map((t) => t.trainNumber);

    const names = await lokoResolveNames(stationCodes.slice(0, 60), topNumbers);
    const out: LiveExtractedTrain[] = visibleSlice.map((m) => {
      const jDate = getIstDateIso(m.dayOffset);
      const tName = names.trains[m.trainNumber] || resolvedTrainCache.get(m.trainNumber) || `Train ${m.trainNumber}`;
      const curName = m.curStn
        ? names.stations[m.curStn] || m.curStnName || lookupRailStation(m.curStn)?.name || m.curStn
        : null;
      const nextName = m.nextStn
        ? names.stations[m.nextStn] || m.nextStnName || lookupRailStation(m.nextStn)?.name || m.nextStn
        : null;

      return {
        lat: m.lat,
        lon: m.lng,
        dayOffset: m.dayOffset,
        bearing: m.bearing,
        speed: m.speed,
        status: {
          trainNumber: m.trainNumber,
          trainName: tName,
          journeyDate: jDate,
          runningStatus: 'running',
          positionText: curName
            ? m.departed && nextName
              ? `Departed ${curName} toward ${nextName}`
              : `Near ${curName}`
            : null,
          currentStationCode: m.curStn,
          currentStationName: curName,
          currentLat: m.lat,
          currentLon: m.lng,
          nextStationCode: m.nextStn,
          nextStationName: nextName,
          nextExpectedTime: null,
          delayMin: m.delayMin,
          platform: null,
          originCode: null,
          originName: null,
          destCode: null,
          destName: null,
          stops: [],
          updatedAt: 'Live map',
          raw: {},
        },
      };
    });

    onProgress?.(visibleSlice.length, visibleSlice.length);
    return { trains: out, blockedError: null, totalNetworkRunning: totalRunning };
  } catch (err) {
    if (err instanceof LokoBlockedError) {
      return { trains: [], blockedError: err };
    }
    return { trains: [], blockedError: null };
  }
}

// ---------------------------------------------------------------------------
// Airport Ground Gate / Stand / Terminal Lookup (OSM Overpass via server)
// ---------------------------------------------------------------------------
export interface GroundSpotResult {
  airport: {
    icao: string;
    iata: string | null;
    name: string;
    city: string | null;
    countryName: string;
  } | null;
  distanceKm: number | null;
  gate: { ref: string; distanceM: number } | null;
  stand: { ref: string; distanceM: number } | null;
  terminal: { ref: string; distanceM: number } | null;
  source: 'openstreetmap' | 'airport-only' | 'none';
}

const groundSpotCache = new Map<string, { data: GroundSpotResult; expiresAt: number }>();

export async function fetchGroundSpot(lat: number, lon: number): Promise<GroundSpotResult | null> {
  // Bucket coordinates to ~55m grid to keep lookups super snappy and avoid spamming Overpass
  const key = `${lat.toFixed(3)},${lon.toFixed(3)}`;
  const cached = groundSpotCache.get(key);
  if (cached && Date.now() < cached.expiresAt) return cached.data;
  try {
    const data = await fetchJson<GroundSpotResult>(
      `/api/airports/ground-spot?lat=${lat.toFixed(5)}&lon=${lon.toFixed(5)}`
    );
    groundSpotCache.set(key, { data, expiresAt: Date.now() + 90_000 });
    return data;
  } catch {
    return null;
  }
}
