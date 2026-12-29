import 'dotenv/config';
import express, { type Request, type Response, type NextFunction } from 'express';
import fs from 'node:fs';
import path from 'node:path';
import { createServer as createViteServer } from 'vite';

const PORT = Number(process.env.PORT) || 3000;
const OPENSKY_API_BASE = 'https://opensky-network.org/api';
const OPENSKY_TOKEN_URL =
  'https://auth.opensky-network.org/auth/realms/opensky-network/protocol/openid-connect/token';
const OPEN_METEO_URL = 'https://api.open-meteo.com/v1/forecast';

const ICAO24_RE = /^[0-9a-f]{6}$/i;
const AIRPORT_ICAO_RE = /^[A-Z0-9]{4}$/;

interface TokenCache {
  accessToken: string;
  expiresAt: number;
}

interface CacheEntry<T> {
  data: T;
  expiresAt: number;
  remaining: number | null;
  retryAfter: number | null;
}

let tokenCache: TokenCache | null = null;
let tokenRetryAfter = 0;
let lastRateLimit: { remaining: number | null; retryAfter: number | null; updatedAt: number } = {
  remaining: null,
  retryAfter: null,
  updatedAt: 0,
};

const responseCache = new Map<string, CacheEntry<unknown>>();

function loadOpenSkyCredentials(): { clientId: string; clientSecret: string } | null {
  const envId = process.env.OPENSKY_CLIENT_ID?.trim();
  const envSecret = process.env.OPENSKY_CLIENT_SECRET?.trim();
  if (envId && envSecret) {
    return { clientId: envId, clientSecret: envSecret };
  }

  // Server-side-only fallback to uploaded attachment if env vars are not yet configured.
  // Direct HTTP requests to credentials*.json are blocked by middleware below.
  try {
    const aistudioDir = path.resolve(process.cwd(), 'public', 'assets', 'aistudio');
    if (fs.existsSync(aistudioDir)) {
      const files = fs.readdirSync(aistudioDir);
      const credFile = files.find((f) => f.startsWith('credentials') && f.endsWith('.json'));
      if (credFile) {
        const resolved = path.resolve(aistudioDir, credFile);
        if (resolved.startsWith(aistudioDir + path.sep)) {
          const parsed = JSON.parse(fs.readFileSync(resolved, 'utf8')) as {
            clientId?: unknown;
            clientSecret?: unknown;
          };
          if (typeof parsed.clientId === 'string' && typeof parsed.clientSecret === 'string') {
            return { clientId: parsed.clientId, clientSecret: parsed.clientSecret };
          }
        }
      }
    }
  } catch {
    // Ignore read error and fall back to anonymous mode.
  }

  return null;
}

async function getAccessToken(forceRefresh = false): Promise<string | null> {
  const creds = loadOpenSkyCredentials();
  if (!creds) return null;

  if (!forceRefresh && tokenCache && Date.now() < tokenCache.expiresAt) {
    return tokenCache.accessToken;
  }

  if (!forceRefresh && Date.now() < tokenRetryAfter) {
    return null;
  }

  try {
    const body = new URLSearchParams({
      grant_type: 'client_credentials',
      client_id: creds.clientId,
      client_secret: creds.clientSecret,
    });

    const resp = await fetch(OPENSKY_TOKEN_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: body.toString(),
      signal: AbortSignal.timeout(5000),
    });

    if (!resp.ok) {
      tokenRetryAfter = Date.now() + 60000;
      return null;
    }

    const payload = (await resp.json()) as {
      access_token?: string;
      expires_in?: number;
    };

    if (!payload.access_token) {
      tokenRetryAfter = Date.now() + 60000;
      return null;
    }

    const ttlSec = typeof payload.expires_in === 'number' ? Math.max(payload.expires_in - 120, 60) : 1500;
    tokenRetryAfter = 0;
    tokenCache = {
      accessToken: payload.access_token,
      expiresAt: Date.now() + ttlSec * 1000,
    };
    return tokenCache.accessToken;
  } catch {
    tokenRetryAfter = Date.now() + 60000;
    return null;
  }
}

function parseRateLimitHeaders(headers: Headers): {
  remaining: number | null;
  retryAfter: number | null;
} {
  const remRaw = headers.get('x-rate-limit-remaining');
  const retRaw = headers.get('x-rate-limit-retry-after-seconds');
  const remaining = remRaw !== null && Number.isFinite(Number(remRaw)) ? Number(remRaw) : null;
  const retryAfter = retRaw !== null && Number.isFinite(Number(retRaw)) ? Number(retRaw) : null;
  if (remaining !== null || retryAfter !== null) {
    lastRateLimit = { remaining, retryAfter, updatedAt: Date.now() };
  }
  return { remaining, retryAfter };
}

function getCached<T>(key: string): CacheEntry<T> | null {
  const entry = responseCache.get(key) as CacheEntry<T> | undefined;
  if (!entry) return null;
  if (Date.now() > entry.expiresAt) {
    responseCache.delete(key);
    return null;
  }
  return entry;
}

function setCached<T>(
  key: string,
  data: T,
  ttlMs: number,
  remaining: number | null,
  retryAfter: number | null
): void {
  if (responseCache.size > 150) {
    const oldestKey = responseCache.keys().next().value;
    if (oldestKey) responseCache.delete(oldestKey);
  }
  responseCache.set(key, {
    data,
    expiresAt: Date.now() + ttlMs,
    remaining,
    retryAfter,
  });
}

async function fetchOpenSky(
  endpointPath: string,
  params: URLSearchParams,
  cacheTtlMs: number,
  requireAuth = false
): Promise<{
  status: number;
  data: unknown;
  remaining: number | null;
  retryAfter: number | null;
  cached: boolean;
  authMode: 'oauth2' | 'anonymous';
  error?: string;
}> {
  const qs = params.toString();
  const cacheKey = `${endpointPath}?${qs}`;
  const hit = getCached(cacheKey);
  if (hit) {
    return {
      status: 200,
      data: hit.data,
      remaining: hit.remaining,
      retryAfter: hit.retryAfter,
      cached: true,
      authMode: tokenCache ? 'oauth2' : 'anonymous',
    };
  }

  let token = await getAccessToken(false);
  if (requireAuth && !token) {
    return {
      status: 401,
      data: null,
      remaining: lastRateLimit.remaining,
      retryAfter: lastRateLimit.retryAfter,
      cached: false,
      authMode: 'anonymous',
      error: 'OpenSky OAuth2 credentials are required for this endpoint.',
    };
  }

  const targetUrl = `${OPENSKY_API_BASE}${endpointPath}${qs ? `?${qs}` : ''}`;

  const performRequest = async (bearer: string | null) => {
    const headers: Record<string, string> = { Accept: 'application/json' };
    if (bearer) headers.Authorization = `Bearer ${bearer}`;
    return fetch(targetUrl, {
      method: 'GET',
      headers,
      signal: AbortSignal.timeout(8000),
    });
  };

  let resp = await performRequest(token);

  if (resp.status === 401 && token) {
    token = await getAccessToken(true);
    if (token) {
      resp = await performRequest(token);
    }
  }

  const { remaining, retryAfter } = parseRateLimitHeaders(resp.headers);

  if (resp.status === 404) {
    return {
      status: 404,
      data: null,
      remaining,
      retryAfter,
      cached: false,
      authMode: token ? 'oauth2' : 'anonymous',
      error: 'No records found for this query on OpenSky.',
    };
  }

  if (resp.status === 429) {
    return {
      status: 429,
      data: null,
      remaining,
      retryAfter,
      cached: false,
      authMode: token ? 'oauth2' : 'anonymous',
      error: 'OpenSky API rate limit reached. Showing cached results if available.',
    };
  }

  if (!resp.ok) {
    return {
      status: resp.status,
      data: null,
      remaining,
      retryAfter,
      cached: false,
      authMode: token ? 'oauth2' : 'anonymous',
      error: `OpenSky responded with HTTP ${resp.status}.`,
    };
  }

  const data = (await resp.json()) as unknown;
  setCached(cacheKey, data, cacheTtlMs, remaining, retryAfter);

  return {
    status: 200,
    data,
    remaining,
    retryAfter,
    cached: false,
    authMode: token ? 'oauth2' : 'anonymous',
  };
}

function normalizeStateVector(raw: unknown[]) {
  const callsignRaw = typeof raw[1] === 'string' ? raw[1].trim() : '';
  return {
    icao24: typeof raw[0] === 'string' ? raw[0].toLowerCase() : '',
    callsign: callsignRaw || null,
    origin_country: typeof raw[2] === 'string' ? raw[2] : 'Unknown',
    time_position: typeof raw[3] === 'number' ? raw[3] : null,
    last_contact: typeof raw[4] === 'number' ? raw[4] : 0,
    longitude: typeof raw[5] === 'number' ? raw[5] : null,
    latitude: typeof raw[6] === 'number' ? raw[6] : null,
    baro_altitude: typeof raw[7] === 'number' ? raw[7] : null,
    on_ground: Boolean(raw[8]),
    velocity: typeof raw[9] === 'number' ? raw[9] : null,
    true_track: typeof raw[10] === 'number' ? raw[10] : null,
    vertical_rate: typeof raw[11] === 'number' ? raw[11] : null,
    geo_altitude: typeof raw[13] === 'number' ? raw[13] : null,
    squawk: typeof raw[14] === 'string' ? raw[14] : null,
    spi: Boolean(raw[15]),
    position_source: typeof raw[16] === 'number' ? raw[16] : 0,
  };
}

function parseFiniteNum(val: unknown): number | null {
  if (typeof val !== 'string' || val.trim() === '') return null;
  const n = Number(val);
  return Number.isFinite(n) ? n : null;
}

function clampLat(n: number): number {
  return Math.max(-90, Math.min(90, n));
}

function clampLon(n: number): number {
  return Math.max(-180, Math.min(180, n));
}

async function startServer() {
  const app = express();
  app.disable('x-powered-by');
  app.use(express.json({ limit: '100kb' }));

  // Block direct HTTP access to any uploaded credential JSON file
  app.use((req: Request, res: Response, next: NextFunction) => {
    const lower = req.path.toLowerCase();
    if (lower.includes('credentials') && lower.endsWith('.json')) {
      res.status(403).json({ error: 'Forbidden' });
      return;
    }
    next();
  });

  // 1. OpenSky status (never exposes secrets)
  app.get('/api/opensky/status', async (_req: Request, res: Response) => {
    const creds = loadOpenSkyCredentials();
    let authMode: 'oauth2' | 'anonymous' = 'anonymous';
    if (creds) {
      const token = await getAccessToken(false);
      if (token) authMode = 'oauth2';
    }
    res.json({
      configured: Boolean(creds),
      authMode,
      remaining: lastRateLimit.remaining,
      retryAfter: lastRateLimit.retryAfter,
      serverTime: Math.floor(Date.now() / 1000),
    });
  });

  // 2. Live aircraft states: GET /states/all
  app.get('/api/opensky/states', async (req: Request, res: Response) => {
    try {
      const params = new URLSearchParams();
      const icao24 = typeof req.query.icao24 === 'string' ? req.query.icao24.trim().toLowerCase() : '';
      if (icao24) {
        if (!ICAO24_RE.test(icao24)) {
          res.status(400).json({ error: 'Invalid icao24 parameter (expected 6 hex chars).' });
          return;
        }
        params.set('icao24', icao24);
      }

      const lamin = parseFiniteNum(req.query.lamin);
      const lomin = parseFiniteNum(req.query.lomin);
      const lamax = parseFiniteNum(req.query.lamax);
      const lomax = parseFiniteNum(req.query.lomax);

      if (lamin !== null && lomin !== null && lamax !== null && lomax !== null) {
        params.set('lamin', clampLat(Math.min(lamin, lamax)).toFixed(4));
        params.set('lamax', clampLat(Math.max(lamin, lamax)).toFixed(4));
        params.set('lomin', clampLon(Math.min(lomin, lomax)).toFixed(4));
        params.set('lomax', clampLon(Math.max(lomin, lomax)).toFixed(4));
      }

      const timeParam = parseFiniteNum(req.query.time);
      if (timeParam !== null && timeParam > 0) {
        params.set('time', String(Math.floor(timeParam)));
      }

      const isGlobal = !icao24 && !params.has('lamin');
      const result = await fetchOpenSky('/states/all', params, isGlobal ? 25000 : 12000, false);

      if (result.status !== 200 || !result.data) {
        res.status(result.status >= 400 && result.status < 600 ? result.status : 502).json({
          error: result.error ?? 'Failed to fetch live aircraft states.',
          remaining: result.remaining,
          retryAfter: result.retryAfter,
          authMode: result.authMode,
        });
        return;
      }

      const rawPayload = result.data as { time?: number; states?: unknown[][] | null };
      const allStates = Array.isArray(rawPayload.states) ? rawPayload.states : [];

      const validStates = allStates
        .map(normalizeStateVector)
        .filter((s) => s.latitude !== null && s.longitude !== null);

      // Cap global payload for responsive browser map rendering
      const maxStates = isGlobal ? 450 : 350;
      const truncated = validStates.length > maxStates;
      const states = truncated
        ? validStates
            .sort((a, b) => Number(a.on_ground) - Number(b.on_ground) || (b.baro_altitude ?? 0) - (a.baro_altitude ?? 0))
            .slice(0, maxStates)
        : validStates;

      res.json({
        time: typeof rawPayload.time === 'number' ? rawPayload.time : Math.floor(Date.now() / 1000),
        total: validStates.length,
        truncated,
        states,
        meta: {
          remaining: result.remaining,
          retryAfter: result.retryAfter,
          cached: result.cached,
          authMode: result.authMode,
        },
      });
    } catch {
      res.status(502).json({ error: 'Unable to reach OpenSky Network right now.' });
    }
  });

  // 3. Own receivers: GET /states/own
  app.get('/api/opensky/states/own', async (_req: Request, res: Response) => {
    try {
      const result = await fetchOpenSky('/states/own', new URLSearchParams(), 15000, true);
      if (result.status !== 200 || !result.data) {
        res.status(result.status >= 400 && result.status < 600 ? result.status : 502).json({
          error: result.error ?? 'Failed to fetch own receiver states.',
          authMode: result.authMode,
        });
        return;
      }
      const rawPayload = result.data as { time?: number; states?: unknown[][] | null };
      const states = Array.isArray(rawPayload.states)
        ? rawPayload.states.map(normalizeStateVector)
        : [];
      res.json({
        time: typeof rawPayload.time === 'number' ? rawPayload.time : Math.floor(Date.now() / 1000),
        states,
      });
    } catch {
      res.status(502).json({ error: 'Unable to fetch own receiver states.' });
    }
  });

  // 4. Aircraft live/historical track: GET /tracks/all
  app.get('/api/opensky/tracks', async (req: Request, res: Response) => {
    try {
      const icao24 = typeof req.query.icao24 === 'string' ? req.query.icao24.trim().toLowerCase() : '';
      if (!ICAO24_RE.test(icao24)) {
        res.status(400).json({ error: 'Invalid icao24 parameter (expected 6 hex chars).' });
        return;
      }
      const timeVal = parseFiniteNum(req.query.time) ?? 0;
      const params = new URLSearchParams({
        icao24,
        time: String(Math.max(0, Math.floor(timeVal))),
      });

      const result = await fetchOpenSky('/tracks/all', params, 30000, false);
      if (result.status !== 200 || !result.data) {
        res.status(result.status >= 400 && result.status < 600 ? result.status : 502).json({
          error: result.error ?? 'No active trajectory found for this aircraft.',
          remaining: result.remaining,
          retryAfter: result.retryAfter,
        });
        return;
      }

      const raw = result.data as {
        icao24?: string;
        callsign?: string | null;
        startTime?: number;
        endTime?: number;
        path?: unknown[][];
      };

      const pathPoints = Array.isArray(raw.path)
        ? raw.path
            .filter((p) => typeof p[1] === 'number' && typeof p[2] === 'number')
            .map((p) => ({
              time: typeof p[0] === 'number' ? p[0] : 0,
              latitude: p[1] as number,
              longitude: p[2] as number,
              baro_altitude: typeof p[3] === 'number' ? p[3] : null,
              true_track: typeof p[4] === 'number' ? p[4] : null,
              on_ground: Boolean(p[5]),
            }))
        : [];

      res.json({
        icao24: raw.icao24 ?? icao24,
        callsign: typeof raw.callsign === 'string' ? raw.callsign.trim() || null : null,
        startTime: raw.startTime ?? 0,
        endTime: raw.endTime ?? 0,
        path: pathPoints,
        meta: {
          remaining: result.remaining,
          cached: result.cached,
          authMode: result.authMode,
        },
      });
    } catch {
      res.status(502).json({ error: 'Unable to fetch trajectory from OpenSky.' });
    }
  });

  // 5. Flights by aircraft: GET /flights/aircraft (max 2 days)
  app.get('/api/opensky/flights/aircraft', async (req: Request, res: Response) => {
    try {
      const icao24 = typeof req.query.icao24 === 'string' ? req.query.icao24.trim().toLowerCase() : '';
      if (!ICAO24_RE.test(icao24)) {
        res.status(400).json({ error: 'Invalid icao24 parameter (expected 6 hex chars).' });
        return;
      }

      const now = Math.floor(Date.now() / 1000);
      const end = Math.floor(parseFiniteNum(req.query.end) ?? now);
      const beginRaw = Math.floor(parseFiniteNum(req.query.begin) ?? end - 172800);
      const begin = Math.max(end - 172800, Math.min(beginRaw, end - 60));

      const params = new URLSearchParams({
        icao24,
        begin: String(begin),
        end: String(end),
      });

      const result = await fetchOpenSky('/flights/aircraft', params, 300000, false);
      if (result.status === 404) {
        res.json({ flights: [], meta: { remaining: result.remaining, authMode: result.authMode } });
        return;
      }
      if (result.status !== 200 || !result.data) {
        res.status(result.status >= 400 && result.status < 600 ? result.status : 502).json({
          error: result.error ?? 'Failed to fetch aircraft flight history.',
          remaining: result.remaining,
          retryAfter: result.retryAfter,
        });
        return;
      }

      const flights = Array.isArray(result.data) ? result.data : [];
      res.json({
        flights,
        meta: {
          remaining: result.remaining,
          cached: result.cached,
          authMode: result.authMode,
        },
      });
    } catch {
      res.status(502).json({ error: 'Unable to fetch aircraft history.' });
    }
  });

  // 6. Airport arrivals / departures: GET /flights/arrival | /flights/departure (max 2 days)
  const handleAirportFlights = (kind: 'arrival' | 'departure') => async (req: Request, res: Response) => {
    try {
      const airport = typeof req.query.airport === 'string' ? req.query.airport.trim().toUpperCase() : '';
      if (!AIRPORT_ICAO_RE.test(airport)) {
        res.status(400).json({ error: 'Invalid airport parameter (expected 4-char ICAO code, e.g. VIDP, EGLL).' });
        return;
      }

      const now = Math.floor(Date.now() / 1000);
      // OpenSky batch-processes flight history overnight; default to previous 24h window
      const defaultEnd = now - 3600 * 6;
      const end = Math.floor(parseFiniteNum(req.query.end) ?? defaultEnd);
      const beginRaw = Math.floor(parseFiniteNum(req.query.begin) ?? end - 86400);
      const begin = Math.max(end - 172800, Math.min(beginRaw, end - 300));

      const params = new URLSearchParams({
        airport,
        begin: String(begin),
        end: String(end),
      });

      const result = await fetchOpenSky(`/flights/${kind}`, params, 300000, false);
      if (result.status === 404) {
        res.json({ airport, kind, flights: [], meta: { remaining: result.remaining, authMode: result.authMode } });
        return;
      }
      if (result.status !== 200 || !result.data) {
        res.status(result.status >= 400 && result.status < 600 ? result.status : 502).json({
          error: result.error ?? `Failed to fetch airport ${kind}s.`,
          remaining: result.remaining,
          retryAfter: result.retryAfter,
        });
        return;
      }

      const flights = Array.isArray(result.data) ? result.data.slice(0, 40) : [];
      res.json({
        airport,
        kind,
        begin,
        end,
        flights,
        meta: {
          remaining: result.remaining,
          cached: result.cached,
          authMode: result.authMode,
        },
      });
    } catch {
      res.status(502).json({ error: `Unable to fetch airport ${kind} records.` });
    }
  };

  app.get('/api/opensky/flights/arrival', handleAirportFlights('arrival'));
  app.get('/api/opensky/flights/departure', handleAirportFlights('departure'));

  // 7. All flights in interval: GET /flights/all (max 2 hours)
  app.get('/api/opensky/flights/all', async (req: Request, res: Response) => {
    try {
      const now = Math.floor(Date.now() / 1000);
      const end = Math.floor(parseFiniteNum(req.query.end) ?? now - 3600 * 6);
      const beginRaw = Math.floor(parseFiniteNum(req.query.begin) ?? end - 3600);
      const begin = Math.max(end - 7200, Math.min(beginRaw, end - 60));

      const params = new URLSearchParams({
        begin: String(begin),
        end: String(end),
      });

      const result = await fetchOpenSky('/flights/all', params, 120000, false);
      if (result.status !== 200 || !result.data) {
        res.status(result.status >= 400 && result.status < 600 ? result.status : 502).json({
          error: result.error ?? 'Failed to fetch flight records.',
          remaining: result.remaining,
          retryAfter: result.retryAfter,
        });
        return;
      }
      const flights = Array.isArray(result.data) ? result.data.slice(0, 100) : [];
      res.json({ flights, begin, end, meta: { remaining: result.remaining, cached: result.cached } });
    } catch {
      res.status(502).json({ error: 'Unable to fetch flights interval.' });
    }
  });

  // 8. Keyless weather via Open-Meteo (for Arrival Hub & Rail Tracker destination weather)
  app.get('/api/weather', async (req: Request, res: Response) => {
    try {
      const lat = parseFiniteNum(req.query.lat);
      const lon = parseFiniteNum(req.query.lon);
      if (lat === null || lon === null) {
        res.status(400).json({ error: 'Valid numeric lat and lon are required.' });
        return;
      }
      const cLat = clampLat(lat).toFixed(3);
      const cLon = clampLon(lon).toFixed(3);
      const cacheKey = `weather:${cLat},${cLon}`;
      const hit = getCached(cacheKey);
      if (hit) {
        res.json(hit.data);
        return;
      }

      const params = new URLSearchParams({
        latitude: cLat,
        longitude: cLon,
        current: 'temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m,wind_direction_10m',
        wind_speed_unit: 'kn',
      });

      const resp = await fetch(`${OPEN_METEO_URL}?${params.toString()}`, {
        signal: AbortSignal.timeout(8000),
      });
      if (!resp.ok) {
        res.status(502).json({ error: 'Weather service unavailable.' });
        return;
      }
      const data = await resp.json();
      setCached(cacheKey, data, 600000, null, null);
      res.json(data);
    } catch {
      res.status(502).json({ error: 'Unable to fetch weather data.' });
    }
  });

  if (process.env.NODE_ENV !== 'production') {
    const vite = await createViteServer({
      server: { middlewareMode: true },
      appType: 'spa',
    });
    app.use(vite.middlewares);
  } else {
    const distDir = path.resolve(process.cwd(), 'dist');
    app.use(express.static(distDir));
    app.get('*', (_req: Request, res: Response) => {
      res.sendFile(path.join(distDir, 'index.html'));
    });
  }

  app.listen(PORT, '0.0.0.0', () => {
    console.log(`TimeToGo server listening on http://localhost:${PORT}`);
  });
}

startServer().catch((err) => {
  console.error('Failed to start TimeToGo server:', err);
  process.exit(1);
});
