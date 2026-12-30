import 'dotenv/config';
import express, { type Request, type Response, type NextFunction } from 'express';
import fs from 'node:fs';
import path from 'node:path';
import { createServer as createViteServer } from 'vite';
import { airportDb } from './server/airportDb.ts';
import { enrichRouteEndpoint } from './server/routeEnricher.ts';
import { flightProviderManager } from './server/flightProviders.ts';
import { detectSpecialLivery, SPECIAL_LIVERY_ICAOS } from './src/lib/specialLiveries.ts';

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
    flightProviderManager.recordFailure('opensky', {
      status: 429,
      remaining,
      retryAfterSec: retryAfter,
      error: 'Rate limit reached (HTTP 429)',
    });
    return {
      status: 429,
      data: null,
      remaining,
      retryAfter,
      cached: false,
      authMode: token ? 'oauth2' : 'anonymous',
      error: 'OpenSky API rate limit reached. Automatically switching to backup flight feeds.',
    };
  }

  if (!resp.ok) {
    if (resp.status >= 500 || resp.status === 401 || resp.status === 403) {
      flightProviderManager.recordFailure('opensky', {
        status: resp.status,
        remaining,
        retryAfterSec: retryAfter,
        error: `HTTP ${resp.status}`,
      });
    }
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

  // Helper to run a lightweight OpenSky health probe (strictly allowlisted URL)
  const probeOpenSkyHealth = async () => {
    const token = await getAccessToken(false);
    const headers: Record<string, string> = { Accept: 'application/json' };
    if (token) headers.Authorization = `Bearer ${token}`;
    try {
      const resp = await fetch(
        `${OPENSKY_API_BASE}/states/all?lamin=51.2&lomin=-0.7&lamax=51.7&lomax=0.2`,
        {
          method: 'GET',
          headers,
          signal: AbortSignal.timeout(6000),
        }
      );
      const { remaining, retryAfter } = parseRateLimitHeaders(resp.headers);
      return {
        status: resp.status,
        remaining,
        retryAfter,
        error: resp.ok ? undefined : `HTTP ${resp.status}`,
      };
    } catch (err) {
      return {
        status: 503,
        remaining: lastRateLimit.remaining,
        retryAfter: null,
        error: err instanceof Error && (err.name === 'TimeoutError' || err.name === 'AbortError')
          ? 'Request timed out'
          : 'OpenSky unreachable',
      };
    }
  };

  // 1. OpenSky status (never exposes secrets) + failover summary
  app.get('/api/opensky/status', async (req: Request, res: Response) => {
    const creds = loadOpenSkyCredentials();
    let authMode: 'oauth2' | 'anonymous' = 'anonymous';
    if (creds) {
      const token = await getAccessToken(false);
      if (token) authMode = 'oauth2';
    }
    const probe = req.query.probe === '1' || req.query.probe === 'true';
    const snapshot = await flightProviderManager.getStatusSnapshot(probe, probeOpenSkyHealth);
    const osEntry = snapshot.providers.find((p) => p.id === 'opensky');
    res.json({
      configured: Boolean(creds),
      authMode,
      remaining: osEntry?.remaining ?? lastRateLimit.remaining,
      retryAfter: osEntry?.retryAfterSec ?? lastRateLimit.retryAfter,
      serverTime: Math.floor(Date.now() / 1000),
      state: osEntry?.state ?? 'standby',
      activeProvider: snapshot.activeProvider,
      failoverActive: snapshot.failoverActive,
      lastSwitchReason: snapshot.lastSwitchReason,
      providers: snapshot.providers,
    });
  });

  // 1b. Dedicated multi-provider health & failover status route (supports ?probe=1, never exposes secrets)
  app.get('/api/providers/status', async (req: Request, res: Response) => {
    const probe = req.query.probe === '1' || req.query.probe === 'true';
    const snapshot = await flightProviderManager.getStatusSnapshot(probe, probeOpenSkyHealth);
    res.json(snapshot);
  });

  // 2. Live aircraft states: OpenSky primary -> Flightradar24 API -> adsb.lol -> adsb.fi -> adsb.one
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
      const hasBbox = lamin !== null && lomin !== null && lamax !== null && lomax !== null;
      const boxMinLat = hasBbox ? clampLat(Math.min(lamin!, lamax!)) : -90;
      const boxMaxLat = hasBbox ? clampLat(Math.max(lamin!, lamax!)) : 90;
      const boxMinLon = hasBbox ? clampLon(Math.min(lomin!, lomax!)) : -180;
      const boxMaxLon = hasBbox ? clampLon(Math.max(lomin!, lomax!)) : 180;
      const bbox = hasBbox
        ? { lamin: boxMinLat, lomin: boxMinLon, lamax: boxMaxLat, lomax: boxMaxLon }
        : null;

      const result = await flightProviderManager.fetchStatesWithFailover({
        bbox,
        icao24: icao24 || null,
        fetchOpenSkyStates: () =>
          fetchOpenSky('/states/all', params, isGlobal ? 25000 : 12000, false).catch(() => ({
            status: 502,
            data: null,
            remaining: null,
            retryAfter: null,
            cached: false,
            authMode: 'anonymous' as const,
            error: 'OpenSky unreachable.',
          })),
        normalizeOpenSkyRow: normalizeStateVector,
      });

      if (result.states.length === 0 && result.httpStatus !== 200) {
        res.status(result.httpStatus).json({
          error: result.error ?? 'Failed to fetch live aircraft states.',
          remaining: result.remaining,
          retryAfter: result.retryAfter,
          authMode: result.authMode,
          activeProvider: result.activeProvider,
          failoverUsed: result.failoverUsed,
        });
        return;
      }

      const validStates = result.states;
      const maxStates = isGlobal ? 3500 : 4000;
      const truncated = validStates.length > maxStates;
      const states = truncated
        ? validStates
            .sort((a, b) => {
              if (hasBbox) {
                const aIn =
                  a.latitude !== null &&
                  a.longitude !== null &&
                  a.latitude >= boxMinLat &&
                  a.latitude <= boxMaxLat &&
                  a.longitude >= boxMinLon &&
                  a.longitude <= boxMaxLon;
                const bIn =
                  b.latitude !== null &&
                  b.longitude !== null &&
                  b.latitude >= boxMinLat &&
                  b.latitude <= boxMaxLat &&
                  b.longitude >= boxMinLon &&
                  b.longitude <= boxMaxLon;
                if (aIn !== bIn) return aIn ? -1 : 1;
              }
              return Number(a.on_ground) - Number(b.on_ground) || (b.baro_altitude ?? 0) - (a.baro_altitude ?? 0);
            })
            .slice(0, maxStates)
        : validStates;

      res.json({
        time: result.serverTime,
        total: validStates.length,
        truncated,
        states,
        meta: {
          remaining: result.remaining,
          retryAfter: result.retryAfter,
          cached: result.cached,
          authMode: result.authMode,
          activeProvider: result.activeProvider,
          failoverUsed: result.failoverUsed,
        },
      });
    } catch {
      res.status(502).json({ error: 'Unable to reach live ADS-B networks right now.' });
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
      // OpenSky rejects intervals longer than ~25 hours and windows that end right now
      const end = Math.floor(parseFiniteNum(req.query.end) ?? now - 3600);
      const minBegin = end - 90000;
      const beginRaw = Math.floor(parseFiniteNum(req.query.begin) ?? end - 86400);
      const begin = Math.max(minBegin, Math.min(beginRaw, end - 60));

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

  const resolveVerifiedRouteServer = async (
    callsign: string
  ): Promise<{ orig: string | null; dest: string | null } | null> => {
    const cs = callsign.trim().toUpperCase();
    if (!/^[A-Z0-9]{3,8}$/.test(cs)) return null;
    try {
      const resp = await fetch(`https://api.adsbdb.com/v0/callsign/${encodeURIComponent(cs)}`, {
        headers: { Accept: 'application/json', 'User-Agent': 'TimeToGo/1.0' },
        signal: AbortSignal.timeout(4000),
      });
      if (resp.ok) {
        const json = (await resp.json()) as {
          response?: {
            flightroute?: {
              origin?: { icao_code?: string };
              destination?: { icao_code?: string };
            };
          };
        };
        const fr = json?.response?.flightroute;
        if (fr) {
          const orig = fr.origin?.icao_code?.trim().toUpperCase() || null;
          const dest = fr.destination?.icao_code?.trim().toUpperCase() || null;
          if (orig || dest) return { orig, dest };
        }
      }
    } catch {
      // Fall through to hexdb
    }
    try {
      const resp = await fetch(`https://hexdb.io/api/v1/route/icao/${encodeURIComponent(cs)}`, {
        headers: { Accept: 'application/json', 'User-Agent': 'TimeToGo/1.0' },
        signal: AbortSignal.timeout(4000),
      });
      if (resp.ok) {
        const json = (await resp.json()) as { route?: string };
        if (typeof json.route === 'string' && json.route.includes('-')) {
          const parts = json.route.split('-').map((p) => p.trim().toUpperCase()).filter(Boolean);
          if (parts.length >= 2) {
            return { orig: parts[0], dest: parts[parts.length - 1] };
          }
        }
      }
    } catch {
      // Ignore route miss
    }
    return null;
  };

  // 6. Airport arrivals / departures: GET /flights/arrival | /flights/departure (OpenSky + Live ADS-B terminal failover)
  const handleAirportFlights = (kind: 'arrival' | 'departure') => async (req: Request, res: Response) => {
    try {
      const airport = typeof req.query.airport === 'string' ? req.query.airport.trim().toUpperCase() : '';
      if (!AIRPORT_ICAO_RE.test(airport)) {
        res.status(400).json({ error: 'Invalid airport parameter (expected 4-char ICAO code, e.g. VIDP, EGLL).' });
        return;
      }

      const now = Math.floor(Date.now() / 1000);
      const defaultEnd = now - 3600 * 6;
      const end = Math.floor(parseFiniteNum(req.query.end) ?? defaultEnd);
      const beginRaw = Math.floor(parseFiniteNum(req.query.begin) ?? end - 86400);
      const begin = Math.max(end - 172800, Math.min(beginRaw, end - 300));

      let history: Array<Record<string, unknown>> = [];
      let osMeta: { remaining: number | null; cached: boolean; authMode: string } = {
        remaining: null,
        cached: false,
        authMode: 'anonymous',
      };

      try {
        const recentParams = new URLSearchParams({
          airport,
          begin: String(Math.max(end - 3600 * 12, now - 3600 * 12)),
          end: String(now),
        });
        const recent = await fetchOpenSky(`/flights/${kind}`, recentParams, 180000, false);
        osMeta = { remaining: recent.remaining, cached: recent.cached, authMode: recent.authMode };
        if (recent.status === 200 && Array.isArray(recent.data) && recent.data.length > 0) {
          history = recent.data.slice(0, 24) as Array<Record<string, unknown>>;
        } else {
          const histParams = new URLSearchParams({
            airport,
            begin: String(begin),
            end: String(end),
          });
          const hist = await fetchOpenSky(`/flights/${kind}`, histParams, 300000, false);
          osMeta = { remaining: hist.remaining, cached: hist.cached, authMode: hist.authMode };
          if (hist.status === 200 && Array.isArray(hist.data)) {
            history = hist.data.slice(0, 24) as Array<Record<string, unknown>>;
          }
        }
      } catch {
        // Proceed with live terminal ADS-B board
      }

      const historyLabeled = history.map((f) => ({
        ...f,
        statusLabel: kind === 'arrival' ? 'LOGGED ARR' : 'LOGGED DEP',
        isLive: false,
        source: 'opensky',
      }));

      // Supplement / failover with real live ADS-B terminal traffic
      const liveBoard: Array<Record<string, unknown>> = [];
      try {
        await airportDb.ensureLoaded();
        const apt = airportDb.getBasic(airport);
        if (apt) {
          const dLat = 90 / 111;
          const cosLat = Math.max(0.2, Math.abs(Math.cos((apt.lat * Math.PI) / 180)));
          const dLon = 90 / (111 * cosLat);
          const bbox = {
            lamin: clampLat(apt.lat - dLat),
            lomin: clampLon(apt.lon - dLon),
            lamax: clampLat(apt.lat + dLat),
            lomax: clampLon(apt.lon + dLon),
          };
          const osParams = new URLSearchParams({
            lamin: bbox.lamin.toFixed(4),
            lomin: bbox.lomin.toFixed(4),
            lamax: bbox.lamax.toFixed(4),
            lomax: bbox.lomax.toFixed(4),
          });
          const liveRes = await flightProviderManager.fetchStatesWithFailover({
            bbox,
            icao24: null,
            fetchOpenSkyStates: () =>
              fetchOpenSky('/states/all', osParams, 12000, false).catch(() => ({
                status: 502,
                data: null,
                remaining: null,
                retryAfter: null,
                cached: false,
                authMode: 'anonymous' as const,
                error: 'OpenSky unreachable.',
              })),
            normalizeOpenSkyRow: normalizeStateVector,
          });

          const haversine = (la1: number, lo1: number, la2: number, lo2: number) => {
            const R = 6371;
            const dLa = ((la2 - la1) * Math.PI) / 180;
            const dLo = ((lo2 - lo1) * Math.PI) / 180;
            const a =
              Math.sin(dLa / 2) ** 2 +
              Math.cos((la1 * Math.PI) / 180) * Math.cos((la2 * Math.PI) / 180) * Math.sin(dLo / 2) ** 2;
            return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
          };

          const candidates: Array<{ s: (typeof liveRes.states)[number]; d: number; status: string }> = [];
          for (const s of liveRes.states) {
            if (s.latitude == null || s.longitude == null) continue;
            const d = haversine(apt.lat, apt.lon, s.latitude, s.longitude);
            if (d > 90) continue;
            const altM = s.baro_altitude ?? s.geo_altitude ?? 0;
            const vr = s.vertical_rate ?? 0;
            const spd = s.velocity ?? 0;
            if (kind === 'arrival') {
              if (!s.on_ground && altM < 9500 && (vr < -1.2 || (d < 24 && altM < 1800 && vr <= 0.6))) {
                candidates.push({ s, d, status: d < 18 && altM < 1200 ? 'FINAL' : 'APPROACH' });
              } else if (s.on_ground && d < 8 && spd >= 1 && spd <= 14) {
                candidates.push({ s, d, status: 'LANDED' });
              }
            } else {
              if (!s.on_ground && altM < 9500 && (vr > 1.2 || (d < 20 && altM < 1800 && vr >= -0.4))) {
                candidates.push({ s, d, status: altM < 1400 ? 'TAKEOFF' : 'CLIMBING' });
              } else if (s.on_ground && d < 8 && spd > 2) {
                candidates.push({ s, d, status: 'TAXI/DEP' });
              }
            }
          }

          candidates.sort((a, b) => a.d - b.d);
          const top = candidates.slice(0, 12);
          const routes = await Promise.all(
            top.map((item) =>
              item.s.callsign && item.s.callsign.trim()
                ? resolveVerifiedRouteServer(item.s.callsign.trim())
                : Promise.resolve(null)
            )
          );

          for (let i = 0; i < top.length; i++) {
            const { s, status } = top[i];
            const rt = routes[i];
            const ts = s.last_contact > 0 ? s.last_contact : now;
            liveBoard.push({
              icao24: s.icao24,
              firstSeen: ts,
              estDepartureAirport: rt?.orig ?? null,
              lastSeen: ts,
              estArrivalAirport: rt?.dest ?? null,
              callsign: s.callsign?.trim() || null,
              estDepartureAirportHorizDistance: null,
              estDepartureAirportVertDistance: null,
              estArrivalAirportHorizDistance: null,
              estArrivalAirportVertDistance: null,
              departureAirportCandidatesCount: rt?.orig ? 1 : 0,
              arrivalAirportCandidatesCount: rt?.dest ? 1 : 0,
              statusLabel: status,
              typeCode: s.typeCode ?? null,
              registration: s.registration ?? null,
              altitudeFt: s.baro_altitude != null ? Math.round(s.baro_altitude * 3.28084) : null,
              speedKts: s.velocity != null ? Math.round(s.velocity * 1.94384) : null,
              isLive: true,
              source: s.source,
            });
          }
        }
      } catch {
        // Ignore live terminal enrichment failure
      }

      const flights = [...liveBoard, ...historyLabeled].slice(0, 32);
      res.json({
        airport,
        kind,
        begin,
        end,
        flights,
        meta: osMeta,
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

      let data: unknown = null;
      try {
        const resp = await fetch(`${OPEN_METEO_URL}?${params.toString()}`, {
          signal: AbortSignal.timeout(8000),
        });
        if (resp.ok) data = await resp.json();
      } catch {
        // Fall through to the met.no fallback below
      }

      // Fallback: met.no location forecast when Open-Meteo is slow or unavailable
      if (!data) {
        try {
          const metResp = await fetch(
            `https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=${cLat}&lon=${cLon}`,
            {
              headers: { Accept: 'application/json', 'User-Agent': 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)' },
              signal: AbortSignal.timeout(8000),
            }
          );
          if (metResp.ok) {
            const met = (await metResp.json()) as {
              properties?: {
                timeseries?: Array<{
                  data?: {
                    instant?: {
                      details?: {
                        air_temperature?: number;
                        relative_humidity?: number;
                        wind_speed?: number;
                        wind_from_direction?: number;
                      };
                    };
                    next_1_hours?: { summary?: { symbol_code?: string } };
                  };
                }>;
              };
            };
            const first = met.properties?.timeseries?.[0]?.data;
            const details = first?.instant?.details;
            if (details && typeof details.air_temperature === 'number') {
              const symbol = first?.next_1_hours?.summary?.symbol_code || '';
              const codeMap = (s: string): number => {
                if (s.includes('thunder')) return 95;
                if (s.includes('sleet')) return 71;
                if (s.includes('snow')) return 71;
                if (s.includes('drizzle')) return 51;
                if (s.includes('rain')) return 61;
                if (s.includes('fog')) return 45;
                if (s.includes('cloudy')) return 3;
                if (s.includes('partlycloudy')) return 2;
                if (s.includes('fair')) return 1;
                if (s.includes('clearsky')) return 0;
                return 2;
              };
              data = {
                current: {
                  temperature_2m: details.air_temperature,
                  relative_humidity_2m: details.relative_humidity ?? null,
                  weather_code: codeMap(symbol),
                  wind_speed_10m: (details.wind_speed ?? 0) * 1.94384,
                  wind_direction_10m: details.wind_from_direction ?? 0,
                },
              };
            }
          }
        } catch {
          // Ignore fallback failure and report unavailable below
        }
      }

      if (!data) {
        res.status(502).json({ error: 'Weather service unavailable.' });
        return;
      }
      setCached(cacheKey, data, 600000, null, null);
      res.json(data);
    } catch {
      res.status(502).json({ error: 'Unable to fetch weather data.' });
    }
  });

  // 8b. Keyless terrain elevation via Open-Meteo (for live user altitude fallback when browser omits GPS altitude)
  app.get('/api/elevation', async (req: Request, res: Response) => {
    try {
      const lat = parseFiniteNum(req.query.lat);
      const lon = parseFiniteNum(req.query.lon);
      if (lat === null || lon === null) {
        res.status(400).json({ error: 'Valid numeric lat and lon are required.' });
        return;
      }
      const cLat = clampLat(lat).toFixed(3);
      const cLon = clampLon(lon).toFixed(3);
      const cacheKey = `elev:${cLat},${cLon}`;
      const hit = getCached(cacheKey);
      if (hit) {
        res.json(hit.data);
        return;
      }

      const resp = await fetch(
        `https://api.open-meteo.com/v1/elevation?latitude=${cLat}&longitude=${cLon}`,
        { signal: AbortSignal.timeout(6000) }
      );
      if (!resp.ok) {
        res.status(502).json({ error: 'Elevation service unavailable.' });
        return;
      }
      const raw = (await resp.json()) as { elevation?: number[] };
      const meters = Array.isArray(raw.elevation) && typeof raw.elevation[0] === 'number'
        ? raw.elevation[0]
        : 0;
      const payload = { elevationM: Math.round(meters) };
      setCached(cacheKey, payload, 3600000, null, null);
      res.json(payload);
    } catch {
      res.status(502).json({ error: 'Unable to fetch terrain elevation.' });
    }
  });

  // 9. Aircraft registration, type, real photo & special livery lookup
  // Uses free keyless hexdb.io + Planespotters.net + adsbdb.com + curated registration database
  app.get('/api/aircraft/lookup', async (req: Request, res: Response) => {
    try {
      const icao24 = typeof req.query.icao24 === 'string' ? req.query.icao24.trim().toLowerCase() : '';
      if (!ICAO24_RE.test(icao24)) {
        res.status(400).json({ error: 'Invalid icao24 parameter (expected 6 hex chars).' });
        return;
      }

      const cacheKey = `acmeta:v3:${icao24}`;
      const hit = getCached(cacheKey);
      if (hit) {
        res.json(hit.data);
        return;
      }

      let registration: string | null = null;
      let typeCode: string | null = null;
      let model: string | null = null;
      let owner: string | null = null;
      let operatorIcao: string | null = null;
      let photoUrl: string | null = null;
      let photographer: string | null = null;
      let photoLink: string | null = null;

      const userAgent = 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)';

      const [hexRes, photoRes, adsbRes] = await Promise.allSettled([
        fetch(`https://hexdb.io/api/v1/aircraft/${icao24}`, {
          headers: { Accept: 'application/json', 'User-Agent': userAgent },
          signal: AbortSignal.timeout(6000),
        }),
        fetch(`https://api.planespotters.net/pub/photos/hex/${icao24}`, {
          headers: { Accept: 'application/json', 'User-Agent': userAgent },
          signal: AbortSignal.timeout(6000),
        }),
        fetch(`https://api.adsbdb.com/v0/aircraft/${icao24}`, {
          headers: { Accept: 'application/json', 'User-Agent': userAgent },
          signal: AbortSignal.timeout(6000),
        }),
      ]);

      if (hexRes.status === 'fulfilled' && hexRes.value.ok) {
        const h = (await hexRes.value.json()) as {
          Registration?: string;
          ICAOTypeCode?: string;
          Type?: string;
          Manufacturer?: string;
          RegisteredOwners?: string;
          OperatorFlagCode?: string;
        };
        registration = h.Registration?.trim() || null;
        typeCode = h.ICAOTypeCode?.trim().toUpperCase() || null;
        const mfr = h.Manufacturer?.trim() || '';
        const tName = h.Type?.trim() || '';
        model = mfr && tName ? `${mfr} ${tName}` : tName || mfr || typeCode;
        owner = h.RegisteredOwners?.trim() || null;
        operatorIcao = h.OperatorFlagCode?.trim().toUpperCase() || null;
      }

      let adsbPhoto: string | null = null;
      if (adsbRes.status === 'fulfilled' && adsbRes.value.ok) {
        const aJson = (await adsbRes.value.json()) as {
          response?: {
            aircraft?: {
              registration?: string;
              icao_type?: string;
              type?: string;
              manufacturer?: string;
              registered_owner?: string;
              registered_owner_operator_flag_code?: string;
              url_photo?: string;
              url_photo_thumbnail?: string;
            };
          };
        };
        const a = aJson.response?.aircraft;
        if (a) {
          registration = registration || a.registration?.trim() || null;
          typeCode = typeCode || a.icao_type?.trim().toUpperCase() || null;
          const mfr = a.manufacturer?.trim() || '';
          const tName = a.type?.trim() || '';
          model = model || (mfr && tName ? `${mfr} ${tName}` : tName || mfr || typeCode);
          owner = owner || a.registered_owner?.trim() || null;
          operatorIcao = operatorIcao || a.registered_owner_operator_flag_code?.trim().toUpperCase() || null;
          adsbPhoto = a.url_photo?.trim() || a.url_photo_thumbnail?.trim() || null;
        }
      }

      const extractPhoto = (payload: unknown) => {
        const photos = (payload as { photos?: Array<Record<string, unknown>> })?.photos;
        if (Array.isArray(photos) && photos.length > 0) {
          const p = photos[0];
          const large = p.thumbnail_large as { src?: string } | undefined;
          const small = p.thumbnail as { src?: string } | undefined;
          photoUrl = large?.src ?? small?.src ?? null;
          photographer = typeof p.photographer === 'string' ? p.photographer.trim() : null;
          photoLink = typeof p.link === 'string' ? p.link : null;
        }
      };

      if (photoRes.status === 'fulfilled' && photoRes.value.ok) {
        extractPhoto(await photoRes.value.json());
      }

      if (!photoUrl && registration && /^[A-Z0-9-]{2,12}$/i.test(registration)) {
        try {
          const regResp = await fetch(
            `https://api.planespotters.net/pub/photos/reg/${encodeURIComponent(registration)}`,
            {
              headers: { Accept: 'application/json', 'User-Agent': userAgent },
              signal: AbortSignal.timeout(5000),
            }
          );
          if (regResp.ok) extractPhoto(await regResp.json());
        } catch {
          // Ignore optional fallback error
        }
      }

      // If Planespotters returned no photo, use higher-res adsbdb airport-data photo
      if (!photoUrl && adsbPhoto) {
        photoUrl = adsbPhoto;
        photographer = 'airport-data.com';
      }

      if (!registration && SPECIAL_LIVERY_ICAOS[icao24]) {
        registration = SPECIAL_LIVERY_ICAOS[icao24].registration;
      }

      const specialLivery = detectSpecialLivery({ icao24, photoLink, owner, model, registration });

      const result = {
        icao24,
        registration,
        typeCode,
        model,
        owner,
        operatorIcao,
        photoUrl,
        photoUrlAlt: adsbPhoto && adsbPhoto !== photoUrl ? adsbPhoto : null,
        photographer,
        photoLink,
        specialLivery,
      };
      setCached(cacheKey, result, 3600000, null, null);
      res.json(result);
    } catch {
      res.status(502).json({ error: 'Aircraft metadata lookup unavailable.' });
    }
  });

  // 10. Live Flight Route & Airline lookup (free keyless adsbdb.com + hexdb.io fallback)
  app.get('/api/aircraft/route', async (req: Request, res: Response) => {
    try {
      const callsign = typeof req.query.callsign === 'string'
        ? req.query.callsign.trim().toUpperCase().replace(/[^A-Z0-9]/g, '')
        : '';
      if (!callsign || callsign.length < 3 || callsign.length > 10) {
        res.status(400).json({ error: 'Invalid callsign parameter.' });
        return;
      }

      const cacheKey = `route:${callsign}`;
      const hit = getCached(cacheKey);
      if (hit) {
        res.json(hit.data);
        return;
      }

      const userAgent = 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)';

      try {
        const resp = await fetch(`https://api.adsbdb.com/v0/callsign/${encodeURIComponent(callsign)}`, {
          headers: { Accept: 'application/json', 'User-Agent': userAgent },
          signal: AbortSignal.timeout(6000),
        });
        if (resp.ok) {
          const json = (await resp.json()) as {
            response?: {
              flightroute?: {
                callsign?: string;
                callsign_iata?: string;
                airline?: {
                  name?: string;
                  icao?: string;
                  iata?: string;
                  country?: string;
                  callsign?: string;
                };
                origin?: {
                  iata_code?: string;
                  icao_code?: string;
                  name?: string;
                  municipality?: string;
                  country_name?: string;
                  latitude?: number;
                  longitude?: number;
                };
                destination?: {
                  iata_code?: string;
                  icao_code?: string;
                  name?: string;
                  municipality?: string;
                  country_name?: string;
                  latitude?: number;
                  longitude?: number;
                };
              };
            };
          };
          const fr = json.response?.flightroute;
          if (fr && (fr.origin || fr.destination)) {
            const [origEnriched, destEnriched] = await Promise.all([
              enrichRouteEndpoint({
                iata: fr.origin?.iata_code,
                icao: fr.origin?.icao_code,
                name: fr.origin?.name,
                city: fr.origin?.municipality,
                country: fr.origin?.country_name,
                lat: fr.origin?.latitude,
                lon: fr.origin?.longitude,
              }),
              enrichRouteEndpoint({
                iata: fr.destination?.iata_code,
                icao: fr.destination?.icao_code,
                name: fr.destination?.name,
                city: fr.destination?.municipality,
                country: fr.destination?.country_name,
                lat: fr.destination?.latitude,
                lon: fr.destination?.longitude,
              }),
            ]);

            const payload = {
              callsign,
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
                iata: origEnriched.iata,
                icao: origEnriched.icao,
                name: origEnriched.name,
                city: origEnriched.municipality,
                country: origEnriched.country_name,
                lat: origEnriched.latitude,
                lon: origEnriched.longitude,
              },
              destination: {
                iata: destEnriched.iata,
                icao: destEnriched.icao,
                name: destEnriched.name,
                city: destEnriched.municipality,
                country: destEnriched.country_name,
                lat: destEnriched.latitude,
                lon: destEnriched.longitude,
              },
            };
            setCached(cacheKey, payload, 1800000, null, null);
            res.json(payload);
            return;
          }
        }
      } catch {
        // Fall through to hexdb route fallback
      }

      const hexRoute = await fetch(`https://hexdb.io/api/v1/route/icao/${encodeURIComponent(callsign)}`, {
        headers: { Accept: 'application/json', 'User-Agent': userAgent },
        signal: AbortSignal.timeout(5000),
      }).catch(() => null);

      if (hexRoute && hexRoute.ok) {
        const h = (await hexRoute.json()) as { route?: string };
        const parts = (h.route?.split('-') ?? []).map((p) => p.trim().toUpperCase()).filter(Boolean);
        if (parts.length >= 2) {
          const enrichedStops = await Promise.all(
            parts.map((icao) =>
              enrichRouteEndpoint({
                icao,
                name: icao,
              }),
            ),
          );
          const toEndpoint = (e: (typeof enrichedStops)[number]) => ({
            iata: e.iata,
            icao: e.icao,
            name: e.name,
            city: e.municipality,
            country: e.country_name,
            lat: e.latitude,
            lon: e.longitude,
          });
          const payload = {
            callsign,
            callsignIata: null,
            airline: null,
            origin: toEndpoint(enrichedStops[0]),
            destination: toEndpoint(enrichedStops[enrichedStops.length - 1]),
            intermediateStops: enrichedStops.slice(1, -1).map(toEndpoint),
          };
          setCached(cacheKey, payload, 1800000, null, null);
          res.json(payload);
          return;
        }
      }

      const empty = { callsign, callsignIata: null, airline: null, origin: null, destination: null, intermediateStops: [] };
      setCached(cacheKey, empty, 600000, null, null);
      res.json(empty);
    } catch {
      res.status(502).json({ error: 'Flight route lookup unavailable.' });
    }
  });

  // 11. Global Airports (OurAirports 9,000+ commercial airports + runways + Wikipedia descriptions)
  app.get('/api/airports/search', async (req: Request, res: Response) => {
    try {
      await airportDb.ensureLoaded();
      const q = typeof req.query.q === 'string' ? req.query.q : '';
      const limit = Math.min(40, Math.max(5, Number(req.query.limit) || 25));
      res.json({
        total: airportDb.count,
        airports: airportDb.search(q, limit),
      });
    } catch {
      res.status(502).json({ error: 'Global airport directory is loading. Please retry.' });
    }
  });

  app.get('/api/airports', async (req: Request, res: Response) => {
    try {
      await airportDb.ensureLoaded();
      const lamin = parseFiniteNum(req.query.lamin) ?? -60;
      const lomin = parseFiniteNum(req.query.lomin) ?? -180;
      const lamax = parseFiniteNum(req.query.lamax) ?? 75;
      const lomax = parseFiniteNum(req.query.lomax) ?? 180;
      const zoom = parseFiniteNum(req.query.zoom) ?? 5;
      const limit = Math.min(400, Math.max(20, Number(req.query.limit) || 220));
      res.json({
        total: airportDb.count,
        airports: airportDb.queryBounds({ lamin, lomin, lamax, lomax, zoom, limit }),
      });
    } catch {
      res.status(502).json({ error: 'Global airport directory is unavailable right now.' });
    }
  });

  // 11b. Ground Gate / Stand / Terminal Lookup via OpenStreetMap Overpass (cached 24h per airport)
  // Registered before /api/airports/:code so Express matches the static route first.
  interface OsmAerowayPoint {
    kind: 'gate' | 'stand' | 'terminal';
    ref: string;
    lat: number;
    lon: number;
  }

  app.get('/api/airports/ground-spot', async (req: Request, res: Response) => {
    try {
      const lat = parseFiniteNum(req.query.lat);
      const lon = parseFiniteNum(req.query.lon);
      if (lat === null || lon === null) {
        res.status(400).json({ error: 'Valid lat and lon parameters required.' });
        return;
      }
      await airportDb.ensureLoaded();
      const nearest = airportDb.findNearest(lat, lon, 16);
      if (!nearest) {
        res.json({ airport: null, distanceKm: null, gate: null, stand: null, terminal: null, source: 'none' });
        return;
      }

      const apt = nearest.airport;
      const cacheKey = `osm_gates:${apt.icao}`;
      let points: OsmAerowayPoint[] | null = null;
      const hit = getCached(cacheKey);
      if (hit) {
        points = hit.data as OsmAerowayPoint[];
      } else {
        const d = 0.032; // ~3.5 km radius around airport center
        const s = (apt.lat - d).toFixed(4);
        const w = (apt.lon - d * 1.35).toFixed(4);
        const n = (apt.lat + d).toFixed(4);
        const e = (apt.lon + d * 1.35).toFixed(4);
        const q = `[out:json][timeout:14];(node["aeroway"="gate"](${s},${w},${n},${e});node["aeroway"="parking_position"](${s},${w},${n},${e});way["aeroway"="terminal"](${s},${w},${n},${e});node["aeroway"="terminal"](${s},${w},${n},${e}););out center 350;`;
        try {
          const resp = await fetch('https://overpass-api.de/api/interpreter', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/x-www-form-urlencoded',
              'User-Agent': 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)',
            },
            body: `data=${encodeURIComponent(q)}`,
            signal: AbortSignal.timeout(14000),
          });
          if (resp.ok) {
            const json = (await resp.json()) as {
              elements?: Array<{
                lat?: number;
                lon?: number;
                center?: { lat: number; lon: number };
                tags?: Record<string, string>;
              }>;
            };
            const out: OsmAerowayPoint[] = [];
            for (const el of json.elements ?? []) {
              const pLat = typeof el.lat === 'number' ? el.lat : el.center?.lat;
              const pLon = typeof el.lon === 'number' ? el.lon : el.center?.lon;
              const tags = el.tags ?? {};
              if (typeof pLat !== 'number' || typeof pLon !== 'number') continue;
              const aeroway = tags.aeroway;
              const label = (tags.ref || tags.name || '').trim();
              if (!label) continue;
              if (aeroway === 'gate') out.push({ kind: 'gate', ref: label, lat: pLat, lon: pLon });
              else if (aeroway === 'parking_position') out.push({ kind: 'stand', ref: label, lat: pLat, lon: pLon });
              else if (aeroway === 'terminal') out.push({ kind: 'terminal', ref: label, lat: pLat, lon: pLon });
            }
            points = out;
            setCached(cacheKey, out, 24 * 3600 * 1000, null, null);
          }
        } catch {
          points = null;
        }
      }

      const distMeters = (aLat: number, aLon: number, bLat: number, bLon: number) => {
        const toR = (x: number) => (x * Math.PI) / 180;
        const dLat = toR(bLat - aLat);
        const dLon = toR(bLon - aLon);
        const h =
          Math.sin(dLat / 2) ** 2 +
          Math.cos(toR(aLat)) * Math.cos(toR(bLat)) * Math.sin(dLon / 2) ** 2;
        return 6371000 * 2 * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));
      };

      let bestGate: { ref: string; distanceM: number } | null = null;
      let bestStand: { ref: string; distanceM: number } | null = null;
      let bestTerminal: { ref: string; distanceM: number } | null = null;

      if (points && nearest.distanceKm < 6.5) {
        for (const p of points) {
          const dm = Math.round(distMeters(lat, lon, p.lat, p.lon));
          if (p.kind === 'gate' && dm <= 260 && (!bestGate || dm < bestGate.distanceM)) {
            bestGate = { ref: p.ref, distanceM: dm };
          } else if (p.kind === 'stand' && dm <= 220 && (!bestStand || dm < bestStand.distanceM)) {
            bestStand = { ref: p.ref, distanceM: dm };
          } else if (p.kind === 'terminal' && dm <= 650 && (!bestTerminal || dm < bestTerminal.distanceM)) {
            bestTerminal = { ref: p.ref, distanceM: dm };
          }
        }
      }

      res.json({
        airport: {
          icao: apt.icao,
          iata: apt.iata,
          name: apt.name,
          city: apt.city,
          countryName: apt.countryName,
        },
        distanceKm: Number(nearest.distanceKm.toFixed(2)),
        gate: bestGate,
        stand: bestStand,
        terminal: bestTerminal,
        source: points ? 'openstreetmap' : 'airport-only',
      });
    } catch {
      res.status(502).json({ error: 'Ground position lookup failed.' });
    }
  });

  app.get('/api/airports/:code', async (req: Request, res: Response) => {
    try {
      const code = String(req.params.code || '').trim().toUpperCase();
      if (!/^[A-Z0-9]{3,5}$/.test(code)) {
        res.status(400).json({ error: 'Invalid airport code.' });
        return;
      }
      const detail = await airportDb.getDetail(code);
      if (!detail) {
        res.status(404).json({ error: `Airport ${code} not found.` });
        return;
      }
      res.json(detail);
    } catch {
      res.status(502).json({ error: 'Unable to load airport profile.' });
    }
  });

  // 12. Reverse geocoding for detected GPS user location (keyless OSM Nominatim + Photon fallback)
  app.get('/api/reverse-geocode', async (req: Request, res: Response) => {
    try {
      const lat = parseFiniteNum(req.query.lat);
      const lon = parseFiniteNum(req.query.lon);
      if (lat === null || lon === null) {
        res.status(400).json({ error: 'Numeric lat and lon required.' });
        return;
      }
      const cLat = clampLat(lat).toFixed(2);
      const cLon = clampLon(lon).toFixed(2);
      const cacheKey = `revgeo:${cLat},${cLon}`;
      const hit = getCached(cacheKey);
      if (hit) {
        res.json(hit.data);
        return;
      }

      let city: string | null = null;
      let country: string | null = null;

      try {
        const resp = await fetch(
          `https://nominatim.openstreetmap.org/reverse?lat=${cLat}&lon=${cLon}&format=json&zoom=10`,
          {
            headers: {
              Accept: 'application/json',
              'User-Agent': 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)',
            },
            signal: AbortSignal.timeout(5000),
          }
        );
        if (resp.ok) {
          const json = (await resp.json()) as {
            address?: {
              city?: string;
              town?: string;
              village?: string;
              county?: string;
              state?: string;
              country?: string;
            };
          };
          const addr = json.address ?? {};
          city = addr.city || addr.town || addr.village || addr.county || addr.state || null;
          country = addr.country || null;
        }
      } catch {
        // Fall through to Photon
      }

      if (!city && !country) {
        try {
          const pResp = await fetch(
            `https://photon.komoot.io/reverse?lat=${cLat}&lon=${cLon}`,
            {
              headers: {
                Accept: 'application/json',
                'User-Agent': 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)',
              },
              signal: AbortSignal.timeout(5000),
            }
          );
          if (pResp.ok) {
            const pJson = (await pResp.json()) as {
              features?: Array<{
                properties?: {
                  city?: string;
                  town?: string;
                  county?: string;
                  state?: string;
                  country?: string;
                  name?: string;
                };
              }>;
            };
            const props = pJson.features?.[0]?.properties;
            if (props) {
              city = props.city || props.town || props.county || props.state || props.name || null;
              country = props.country || null;
            }
          }
        } catch {
          // Ignore and use formatted coordinates
        }
      }

      const label = [city, country].filter(Boolean).join(', ') || `${cLat}°, ${cLon}°`;
      const payload = { lat: Number(cLat), lon: Number(cLon), city, country, label };
      setCached(cacheKey, payload, 24 * 3600 * 1000, null, null);
      res.json(payload);
    } catch {
      res.status(502).json({ error: 'Reverse geocoding failed.' });
    }
  });

  // 12b. Keyless IP-based approximate geolocation fallback (used when browser iframe blocks GPS)
  app.get('/api/geolocate-ip', async (req: Request, res: Response) => {
    try {
      const fwdRaw = typeof req.headers['x-forwarded-for'] === 'string'
        ? req.headers['x-forwarded-for'].split(',')[0].trim()
        : '';
      const isPrivateOrLocal =
        !fwdRaw ||
        fwdRaw === '::1' ||
        fwdRaw.startsWith('127.') ||
        fwdRaw.startsWith('10.') ||
        fwdRaw.startsWith('192.168.') ||
        /^172\.(1[6-9]|2\d|3[01])\./.test(fwdRaw);
      const targetIp = isPrivateOrLocal ? '' : encodeURIComponent(fwdRaw);

      const cacheKey = `ipgeo:${targetIp || 'self'}`;
      const hit = getCached(cacheKey);
      if (hit) {
        res.json(hit.data);
        return;
      }

      let lat: number | null = null;
      let lon: number | null = null;
      let city: string | null = null;
      let country: string | null = null;

      try {
        const resp = await fetch(`https://ipwho.is/${targetIp}`, {
          headers: { Accept: 'application/json' },
          signal: AbortSignal.timeout(5500),
        });
        if (resp.ok) {
          const j = (await resp.json()) as {
            success?: boolean;
            latitude?: number;
            longitude?: number;
            city?: string;
            country?: string;
          };
          if (j.success !== false && typeof j.latitude === 'number' && typeof j.longitude === 'number') {
            lat = j.latitude;
            lon = j.longitude;
            city = j.city?.trim() || null;
            country = j.country?.trim() || null;
          }
        }
      } catch {
        // Fall through to freeipapi backup
      }

      if (lat === null || lon === null) {
        try {
          const backupUrl = targetIp
            ? `https://freeipapi.com/api/json/${targetIp}`
            : 'https://freeipapi.com/api/json';
          const bResp = await fetch(backupUrl, {
            headers: { Accept: 'application/json' },
            signal: AbortSignal.timeout(5500),
          });
          if (bResp.ok) {
            const b = (await bResp.json()) as {
              latitude?: number;
              longitude?: number;
              cityName?: string;
              countryName?: string;
            };
            if (typeof b.latitude === 'number' && typeof b.longitude === 'number') {
              lat = b.latitude;
              lon = b.longitude;
              city = b.cityName?.trim() || null;
              country = b.countryName?.trim() || null;
            }
          }
        } catch {
          // Handled below
        }
      }

      if (lat === null || lon === null) {
        res.status(502).json({ error: 'Unable to determine approximate location right now.' });
        return;
      }

      const cityCountry = [city, country].filter(Boolean).join(', ');
      const payload = {
        lat,
        lon,
        city,
        country,
        label: cityCountry ? `Approx. ${cityCountry}` : `Approx. ${lat.toFixed(2)}°, ${lon.toFixed(2)}°`,
        approximate: true,
      };
      setCached(cacheKey, payload, 15 * 60 * 1000, null, null);
      res.json(payload);
    } catch {
      res.status(502).json({ error: 'IP geolocation failed.' });
    }
  });

  // 13. Wikipedia / Wikimedia Commons photographs (for trains, locomotives, stations, metros, aircraft models)
  app.get('/api/media/wikimedia', async (req: Request, res: Response) => {
    try {
      const q = typeof req.query.q === 'string' ? req.query.q.trim() : '';
      if (q.length < 2) {
        res.status(400).json({ error: 'Search query required.' });
        return;
      }
      const cacheKey = `wikiimg:${q.toLowerCase()}`;
      const hit = getCached(cacheKey);
      if (hit) {
        res.json(hit.data);
        return;
      }
      const uaHeaders = {
        Accept: 'application/json',
        'User-Agent': 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)',
      };
      let chosen: { url: string; title: string; credit: string | null; license: string | null; pageUrl: string | null } | null = null;

      // Primary: Wikipedia pageimages (fast, avoids Commons cirrussearch busy errors)
      try {
        const wpUrl = `https://en.wikipedia.org/w/api.php?action=query&generator=search&gsrsearch=${encodeURIComponent(q)}&gsrlimit=4&prop=pageimages&pithumbsize=720&format=json`;
        const wpResp = await fetch(wpUrl, { headers: uaHeaders, signal: AbortSignal.timeout(6000) });
        if (wpResp.ok) {
          const wpJson = (await wpResp.json()) as {
            query?: {
              pages?: Record<string, {
                title?: string;
                index?: number;
                thumbnail?: { source?: string };
              }>;
            };
          };
          const wpPages = Object.values(wpJson.query?.pages ?? {}).sort((a, b) => (a.index ?? 99) - (b.index ?? 99));
          for (const p of wpPages) {
            const src = p.thumbnail?.source;
            if (!src || /\.(svg|pdf|tif|tiff|png)(\?|$)/i.test(src)) continue;
            chosen = {
              url: src,
              title: p.title ?? q,
              credit: 'Wikimedia Commons',
              license: 'CC / Wiki',
              pageUrl: p.title ? `https://en.wikipedia.org/wiki/${encodeURIComponent(p.title.replace(/ /g, '_'))}` : null,
            };
            break;
          }
        }
      } catch {
        // Fall through to Commons
      }

      // Secondary: Wikimedia Commons direct search
      if (!chosen) {
        const url = `https://commons.wikimedia.org/w/api.php?action=query&generator=search&gsrnamespace=6&gsrsearch=${encodeURIComponent(q)}&gsrlimit=6&prop=imageinfo&iiprop=url|extmetadata&iiurlwidth=720&format=json`;
        const resp = await fetch(url, { headers: uaHeaders, signal: AbortSignal.timeout(6000) });
        if (resp.ok) {
          const json = (await resp.json()) as {
            query?: {
              pages?: Record<string, {
                title?: string;
                imageinfo?: Array<{
                  thumburl?: string;
                  url?: string;
                  descriptionurl?: string;
                  extmetadata?: {
                    Artist?: { value?: string };
                    LicenseShortName?: { value?: string };
                  };
                }>;
              }>;
            };
          };
          const pages = Object.values(json.query?.pages ?? {});
          for (const p of pages) {
            const info = p.imageinfo?.[0];
            const src = info?.thumburl || info?.url;
            if (!src || /\.(svg|pdf|tif|tiff|ogg|webm|png)$/i.test(src.split('?')[0])) continue;
            const artistRaw = info?.extmetadata?.Artist?.value ?? '';
            const artist = artistRaw.replace(/<[^>]+>/g, '').trim().slice(0, 60) || null;
            chosen = {
              url: src,
              title: (p.title ?? '').replace(/^File:/, ''),
              credit: artist,
              license: info?.extmetadata?.LicenseShortName?.value ?? null,
              pageUrl: info?.descriptionurl ?? null,
            };
            break;
          }
        }
      }

      const payload = chosen ?? { url: null, title: null, credit: null, license: null, pageUrl: null };
      setCached(cacheKey, payload, chosen ? 24 * 3600 * 1000 : 2 * 60 * 1000, null, null);
      res.json(payload);
    } catch {
      res.status(502).json({ error: 'Media lookup failed.' });
    }
  });

  // 14. OpenStreetMap Overpass railway & metro stations for Indian cities (cached 24h)
  const OSM_CITY_BBOX: Record<string, [number, number, number, number]> = {
    delhi: [28.40, 76.84, 28.88, 77.35],
    mumbai: [18.88, 72.76, 19.30, 73.06],
    bengaluru: [12.82, 77.45, 13.12, 77.78],
    hyderabad: [17.28, 78.32, 17.56, 78.64],
    chennai: [12.88, 80.10, 13.20, 80.33],
    kochi: [9.88, 76.22, 10.14, 76.42],
    pune: [18.42, 73.74, 18.66, 73.98],
    jaipur: [26.78, 75.68, 27.02, 75.94],
    ahmedabad: [22.92, 72.46, 23.14, 72.68],
  };

  app.get('/api/osm/stations', async (req: Request, res: Response) => {
    try {
      const city = String(req.query.city || 'delhi').trim().toLowerCase();
      const bbox = OSM_CITY_BBOX[city];
      if (!bbox) {
        res.status(400).json({ error: 'Unsupported city.' });
        return;
      }
      const cacheKey = `osmst:${city}`;
      const hit = getCached(cacheKey);
      if (hit) {
        res.json(hit.data);
        return;
      }
      const [s, w, n, e] = bbox;
      const query = `[out:json][timeout:18];(node["railway"="station"](${s},${w},${n},${e});node["station"="subway"](${s},${w},${n},${e}););out body 180;`;
      const resp = await fetch('https://overpass-api.de/api/interpreter', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'User-Agent': 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)',
        },
        body: `data=${encodeURIComponent(query)}`,
        signal: AbortSignal.timeout(18000),
      });
      if (!resp.ok) {
        res.status(502).json({ error: 'OpenStreetMap Overpass unavailable.' });
        return;
      }
      const json = (await resp.json()) as {
        elements?: Array<{
          id: number;
          lat: number;
          lon: number;
          tags?: Record<string, string>;
        }>;
      };
      const stations = (json.elements ?? [])
        .filter((el) => el.tags?.name && Number.isFinite(el.lat) && Number.isFinite(el.lon))
        .map((el) => ({
          id: String(el.id),
          name: el.tags!.name,
          lat: el.lat,
          lon: el.lon,
          kind: el.tags?.station === 'subway' || el.tags?.subway === 'yes' ? 'metro' : 'rail',
          operator: el.tags?.operator || el.tags?.network || null,
        }))
        .slice(0, 140);

      const payload = { city, stations };
      setCached(cacheKey, payload, 24 * 3600 * 1000, null, null);
      res.json(payload);
    } catch {
      res.status(502).json({ error: 'Unable to fetch OpenStreetMap stations.' });
    }
  });


  // Preload global airport database in the background so first request is instant
  airportDb.ensureLoaded().catch((err) => {
    console.warn('Airport DB background preload failed:', err instanceof Error ? err.message : err);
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
