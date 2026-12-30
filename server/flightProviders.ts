export type FlightProviderId = 'opensky' | 'flightradar24' | 'adsb.lol' | 'adsb.fi' | 'adsb.one';

export type ProviderHealthState =
  | 'healthy'
  | 'degraded'
  | 'rate_limited'
  | 'cooldown'
  | 'unavailable'
  | 'not_configured'
  | 'standby';

export interface UnifiedAircraftState {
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
  source: FlightProviderId;
}

export interface ProviderHealthEntry {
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

export interface ProvidersStatusSnapshot {
  activeProvider: FlightProviderId | null;
  primaryProvider: FlightProviderId;
  failoverActive: boolean;
  lastSwitchAt: string | null;
  lastSwitchReason: string | null;
  checkedAt: string;
  probed: boolean;
  probeCooldownSec: number;
  providers: ProviderHealthEntry[];
}

export interface BoundingBox {
  lamin: number;
  lomin: number;
  lamax: number;
  lomax: number;
}

interface InternalProviderState {
  id: FlightProviderId;
  name: string;
  role: ProviderHealthEntry['role'];
  requiresKey: boolean;
  state: ProviderHealthState;
  lastStatus: number | null;
  lastLatencyMs: number | null;
  lastCheckedAt: number | null;
  lastSuccessAt: number | null;
  lastError: string | null;
  remaining: number | null;
  retryAfterSec: number | null;
  cooldownUntil: number;
  consecutiveFailures: number;
  totalRequests: number;
  totalFailures: number;
  lastAircraftCount: number | null;
}

const USER_AGENT = 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)';

const GLOBAL_HUBS: ReadonlyArray<readonly [number, number]> = [
  [40.6, -73.8], // US Northeast
  [33.9, -118.4], // US West
  [41.9, -87.9], // US Midwest
  [51.4, -0.4], // UK / Channel
  [49.0, 10.5], // Central Europe
  [25.2, 55.3], // Middle East
  [28.5, 77.2], // North India
  [13.0, 77.6], // South India
  [1.35, 103.9], // Southeast Asia
  [35.6, 139.7], // East Asia / Japan
  [-23.4, -46.5], // South America
  [-33.9, 151.1], // Australia
];

function clampLat(n: number): number {
  return Math.max(-90, Math.min(90, n));
}

function clampLon(n: number): number {
  return Math.max(-180, Math.min(180, n));
}

function getFlightradarApiKey(): string | null {
  const key = process.env.FLIGHTRADAR24_API_KEY?.trim();
  return key && key.length > 0 ? key : null;
}

function parseRetryAfterSeconds(headers: Headers): number | null {
  const osRetry = headers.get('x-rate-limit-retry-after-seconds');
  if (osRetry !== null) {
    const n = Number(osRetry);
    if (Number.isFinite(n) && n > 0) return Math.min(300, Math.max(15, Math.ceil(n)));
  }
  const std = headers.get('retry-after');
  if (std !== null) {
    const asNum = Number(std);
    if (Number.isFinite(asNum) && asNum > 0) return Math.min(300, Math.max(15, Math.ceil(asNum)));
    const asDate = Date.parse(std);
    if (Number.isFinite(asDate)) {
      const diffSec = Math.ceil((asDate - Date.now()) / 1000);
      if (diffSec > 0) return Math.min(300, Math.max(15, diffSec));
    }
  }
  return null;
}

function parseRemaining(headers: Headers): number | null {
  const remRaw = headers.get('x-rate-limit-remaining') ?? headers.get('x-ratelimit-remaining');
  if (remRaw === null || remRaw.trim() === '') return null;
  const n = Number(remRaw);
  return Number.isFinite(n) ? n : null;
}

function sanitizeError(err: unknown): string {
  if (err instanceof Error) {
    if (err.name === 'TimeoutError' || err.name === 'AbortError') return 'Request timed out';
    const msg = err.message;
    if (/429|rate.?limit/i.test(msg)) return 'Rate limit reached (HTTP 429)';
    if (/fetch failed|ENOTFOUND|ECONNREFUSED|ECONNRESET/i.test(msg)) return 'Network unreachable';
    return 'Upstream request failed';
  }
  return 'Upstream request failed';
}

function mapAdsbV2Rows(
  rows: Array<Record<string, unknown>>,
  source: 'adsb.lol' | 'adsb.fi' | 'adsb.one'
): UnifiedAircraftState[] {
  const nowSec = Math.floor(Date.now() / 1000);
  const out: UnifiedAircraftState[] = [];
  for (const a of rows) {
    const lat = typeof a.lat === 'number' ? a.lat : null;
    const lon = typeof a.lon === 'number' ? a.lon : null;
    const hex = typeof a.hex === 'string' ? a.hex.trim().toLowerCase() : '';
    if (lat === null || lon === null || !hex) continue;
    const altRaw = a.alt_baro;
    const onGround = altRaw === 'ground';
    const baroAltM = typeof altRaw === 'number' ? altRaw * 0.3048 : null;
    const geomAltM = typeof a.alt_geom === 'number' ? a.alt_geom * 0.3048 : null;
    const gsMs = typeof a.gs === 'number' ? a.gs * 0.514444 : null;
    const vRateMs = typeof a.baro_rate === 'number' ? a.baro_rate / 196.85 : null;
    const callsign = typeof a.flight === 'string' ? a.flight.trim() || null : null;
    const reg = typeof a.r === 'string' ? a.r.trim() || null : null;
    const typeCode = typeof a.t === 'string' ? a.t.trim().toUpperCase() || null : null;
    const seenPos = typeof a.seen_pos === 'number' ? a.seen_pos : 0;
    const seen = typeof a.seen === 'number' ? a.seen : seenPos;
    out.push({
      icao24: hex,
      callsign,
      origin_country: typeof a.ownOp === 'string' && a.ownOp.trim() ? a.ownOp.trim() : 'ADS-B',
      time_position: Math.max(0, Math.round(nowSec - seenPos)),
      last_contact: Math.max(0, Math.round(nowSec - seen)),
      longitude: lon,
      latitude: lat,
      baro_altitude: baroAltM,
      on_ground: onGround,
      velocity: gsMs,
      true_track: typeof a.track === 'number' ? a.track : null,
      vertical_rate: vRateMs,
      geo_altitude: geomAltM,
      squawk: typeof a.squawk === 'string' ? a.squawk : null,
      spi: Boolean(a.spi),
      position_source: 0,
      registration: reg,
      typeCode,
      source,
    });
  }
  return out;
}

function mapFr24Rows(rows: Array<Record<string, unknown>>): UnifiedAircraftState[] {
  const nowSec = Math.floor(Date.now() / 1000);
  const out: UnifiedAircraftState[] = [];
  for (const r of rows) {
    const lat = typeof r.lat === 'number' ? r.lat : null;
    const lon = typeof r.lon === 'number' ? r.lon : null;
    const hexRaw = typeof r.hex === 'string' ? r.hex.trim().toLowerCase() : '';
    const fr24Id = typeof r.fr24_id === 'string' ? r.fr24_id.trim().toLowerCase() : '';
    const icao24 = /^[0-9a-f]{6}$/.test(hexRaw) ? hexRaw : fr24Id;
    if (lat === null || lon === null || !icao24) continue;
    const altFt = typeof r.alt === 'number' ? r.alt : null;
    const gsKn = typeof r.gspeed === 'number' ? r.gspeed : null;
    const vsFpm = typeof r.vspeed === 'number' ? r.vspeed : null;
    const tsMs = typeof r.timestamp === 'string' ? Date.parse(r.timestamp) : NaN;
    const tsSec = Number.isFinite(tsMs) ? Math.floor(tsMs / 1000) : nowSec;
    const onGround = altFt !== null && altFt <= 0 && (gsKn === null || gsKn < 45);
    const callsign = typeof r.callsign === 'string' ? r.callsign.trim() || null : null;
    const reg = typeof r.reg === 'string' ? r.reg.trim() || null : null;
    const typeCode = typeof r.type === 'string' ? r.type.trim().toUpperCase() || null : null;
    const operator =
      typeof r.operating_as === 'string' && r.operating_as.trim()
        ? r.operating_as.trim()
        : typeof r.painted_as === 'string' && r.painted_as.trim()
          ? r.painted_as.trim()
          : 'FR24';

    out.push({
      icao24,
      callsign,
      origin_country: operator,
      time_position: tsSec,
      last_contact: tsSec,
      longitude: lon,
      latitude: lat,
      baro_altitude: altFt !== null ? altFt * 0.3048 : null,
      on_ground: onGround,
      velocity: gsKn !== null ? gsKn * 0.514444 : null,
      true_track: typeof r.track === 'number' ? r.track : null,
      vertical_rate: vsFpm !== null ? vsFpm / 196.85 : null,
      geo_altitude: altFt !== null ? altFt * 0.3048 : null,
      squawk: typeof r.squawk === 'string' ? r.squawk : null,
      spi: false,
      position_source: 0,
      registration: reg,
      typeCode,
      source: 'flightradar24',
    });
  }
  return out;
}

function buildSpatialPoints(bbox: BoundingBox | null, maxPoints = 6): Array<{ lat: number; lon: number; radiusNm: number }> {
  if (!bbox) {
    return GLOBAL_HUBS.slice(0, maxPoints).map(([lat, lon]) => ({ lat, lon, radiusNm: 250 }));
  }
  const latSpan = Math.abs(bbox.lamax - bbox.lamin);
  const lonSpan = Math.abs(bbox.lomax - bbox.lomin);
  const cols = lonSpan > 16 ? 3 : lonSpan > 7 ? 2 : 1;
  const rows = latSpan > 14 ? 3 : latSpan > 7 ? 2 : 1;
  if (cols === 1 && rows === 1) {
    const midLat = clampLat((bbox.lamin + bbox.lamax) / 2);
    const midLon = clampLon((bbox.lomin + bbox.lomax) / 2);
    const spanDeg = Math.max(latSpan, lonSpan);
    const radiusNm = Math.max(80, Math.min(250, Math.round(spanDeg * 42)));
    return [{ lat: midLat, lon: midLon, radiusNm }];
  }
  const pts: Array<{ lat: number; lon: number; radiusNm: number }> = [];
  for (let r = 0; r < rows; r++) {
    for (let c = 0; c < cols; c++) {
      if (pts.length >= maxPoints) break;
      const ptLat = clampLat(bbox.lamin + ((r + 0.5) / rows) * latSpan);
      const ptLon = clampLon(bbox.lomin + ((c + 0.5) / cols) * lonSpan);
      pts.push({ lat: ptLat, lon: ptLon, radiusNm: 250 });
    }
  }
  return pts;
}

function filterToBbox(list: UnifiedAircraftState[], bbox: BoundingBox | null): UnifiedAircraftState[] {
  if (!bbox) return list;
  return list.filter(
    (ac) =>
      ac.latitude !== null &&
      ac.longitude !== null &&
      ac.latitude >= bbox.lamin - 1.5 &&
      ac.latitude <= bbox.lamax + 1.5 &&
      ac.longitude >= bbox.lomin - 1.5 &&
      ac.longitude <= bbox.lomax + 1.5
  );
}

class FlightProviderManager {
  private readonly providers: Map<FlightProviderId, InternalProviderState>;
  private readonly priorityOrder: FlightProviderId[] = [
    'opensky',
    'flightradar24',
    'adsb.lol',
    'adsb.fi',
    'adsb.one',
  ];
  private readonly pointCache = new Map<string, { data: UnifiedAircraftState[]; expiresAt: number }>();
  private activeProvider: FlightProviderId | null = 'opensky';
  private lastSwitchAt: number | null = null;
  private lastSwitchReason: string | null = null;
  private lastProbeAt = 0;
  private readonly probeMinIntervalMs = 10_000;

  constructor() {
    this.providers = new Map<FlightProviderId, InternalProviderState>([
      [
        'opensky',
        {
          id: 'opensky',
          name: 'OpenSky Network',
          role: 'primary',
          requiresKey: false,
          state: 'standby',
          lastStatus: null,
          lastLatencyMs: null,
          lastCheckedAt: null,
          lastSuccessAt: null,
          lastError: null,
          remaining: null,
          retryAfterSec: null,
          cooldownUntil: 0,
          consecutiveFailures: 0,
          totalRequests: 0,
          totalFailures: 0,
          lastAircraftCount: null,
        },
      ],
      [
        'flightradar24',
        {
          id: 'flightradar24',
          name: 'Flightradar24',
          role: 'backup_1',
          requiresKey: false,
          state: 'standby',
          lastStatus: null,
          lastLatencyMs: null,
          lastCheckedAt: null,
          lastSuccessAt: null,
          lastError: null,
          remaining: null,
          retryAfterSec: null,
          cooldownUntil: 0,
          consecutiveFailures: 0,
          totalRequests: 0,
          totalFailures: 0,
          lastAircraftCount: null,
        },
      ],
      [
        'adsb.lol',
        {
          id: 'adsb.lol',
          name: 'ADSB.lol (v2)',
          role: 'backup_2',
          requiresKey: false,
          state: 'standby',
          lastStatus: null,
          lastLatencyMs: null,
          lastCheckedAt: null,
          lastSuccessAt: null,
          lastError: null,
          remaining: null,
          retryAfterSec: null,
          cooldownUntil: 0,
          consecutiveFailures: 0,
          totalRequests: 0,
          totalFailures: 0,
          lastAircraftCount: null,
        },
      ],
      [
        'adsb.fi',
        {
          id: 'adsb.fi',
          name: 'adsb.fi OpenData (v3)',
          role: 'backup_3',
          requiresKey: false,
          state: 'standby',
          lastStatus: null,
          lastLatencyMs: null,
          lastCheckedAt: null,
          lastSuccessAt: null,
          lastError: null,
          remaining: null,
          retryAfterSec: null,
          cooldownUntil: 0,
          consecutiveFailures: 0,
          totalRequests: 0,
          totalFailures: 0,
          lastAircraftCount: null,
        },
      ],
      [
        'adsb.one',
        {
          id: 'adsb.one',
          name: 'adsb.one (v2)',
          role: 'backup_4',
          requiresKey: false,
          state: 'standby',
          lastStatus: null,
          lastLatencyMs: null,
          lastCheckedAt: null,
          lastSuccessAt: null,
          lastError: null,
          remaining: null,
          retryAfterSec: null,
          cooldownUntil: 0,
          consecutiveFailures: 0,
          totalRequests: 0,
          totalFailures: 0,
          lastAircraftCount: null,
        },
      ],
    ]);
  }

  public isConfigured(_id: FlightProviderId): boolean {
    return true;
  }

  public isInCooldown(id: FlightProviderId): boolean {
    const p = this.providers.get(id);
    if (!p) return false;
    return Date.now() < p.cooldownUntil;
  }

  private getCachedPoints(key: string): UnifiedAircraftState[] | null {
    const hit = this.pointCache.get(key);
    if (!hit) return null;
    if (Date.now() > hit.expiresAt) {
      this.pointCache.delete(key);
      return null;
    }
    return hit.data;
  }

  private setCachedPoints(key: string, data: UnifiedAircraftState[], ttlMs = 8000): void {
    if (this.pointCache.size > 200) {
      const oldest = this.pointCache.keys().next().value;
      if (oldest) this.pointCache.delete(oldest);
    }
    this.pointCache.set(key, { data, expiresAt: Date.now() + ttlMs });
  }

  private setActive(id: FlightProviderId, reason?: string): void {
    if (this.activeProvider !== id) {
      this.activeProvider = id;
      this.lastSwitchAt = Date.now();
      this.lastSwitchReason =
        reason ?? (id === 'opensky' ? 'Primary OpenSky recovered' : `Switched to ${this.providers.get(id)?.name ?? id}`);
    }
  }

  public recordSuccess(
    id: FlightProviderId,
    opts: {
      status?: number;
      latencyMs?: number;
      remaining?: number | null;
      aircraftCount?: number | null;
      setAsActive?: boolean;
    } = {}
  ): void {
    const p = this.providers.get(id);
    if (!p) return;
    const now = Date.now();
    p.totalRequests += 1;
    p.lastStatus = opts.status ?? 200;
    p.lastLatencyMs = typeof opts.latencyMs === 'number' ? Math.round(opts.latencyMs) : p.lastLatencyMs;
    p.lastCheckedAt = now;
    p.lastSuccessAt = now;
    p.lastError = null;
    p.consecutiveFailures = 0;
    p.cooldownUntil = 0;
    p.retryAfterSec = null;
    p.state = 'healthy';
    if (opts.remaining !== undefined && opts.remaining !== null) {
      p.remaining = opts.remaining;
    }
    if (opts.aircraftCount !== undefined) {
      p.lastAircraftCount = opts.aircraftCount;
    }
    if (opts.setAsActive) {
      this.setActive(id, id === 'opensky' ? 'OpenSky online and serving live traffic' : undefined);
    }
  }

  public recordFailure(
    id: FlightProviderId,
    opts: {
      status?: number | null;
      latencyMs?: number;
      remaining?: number | null;
      retryAfterSec?: number | null;
      error: string;
    }
  ): void {
    const p = this.providers.get(id);
    if (!p) return;
    const now = Date.now();
    p.totalRequests += 1;
    p.totalFailures += 1;
    p.consecutiveFailures += 1;
    p.lastCheckedAt = now;
    p.lastStatus = opts.status ?? null;
    p.lastLatencyMs = typeof opts.latencyMs === 'number' ? Math.round(opts.latencyMs) : p.lastLatencyMs;
    p.lastError = opts.error;
    if (opts.remaining !== undefined && opts.remaining !== null) {
      p.remaining = opts.remaining;
    }

    if (opts.status === 429) {
      const waitSec = opts.retryAfterSec && opts.retryAfterSec > 0 ? Math.min(300, Math.max(15, opts.retryAfterSec)) : 60;
      p.retryAfterSec = waitSec;
      p.cooldownUntil = now + waitSec * 1000;
      p.state = 'rate_limited';
    } else if (opts.status === 401 || opts.status === 403) {
      const waitSec = 120;
      p.retryAfterSec = waitSec;
      p.cooldownUntil = now + waitSec * 1000;
      p.state = 'unavailable';
    } else {
      const expSec = Math.min(300, 30 * Math.pow(2, Math.min(3, p.consecutiveFailures - 1)));
      p.retryAfterSec = opts.retryAfterSec && opts.retryAfterSec > 0 ? Math.min(300, opts.retryAfterSec) : expSec;
      p.cooldownUntil = now + p.retryAfterSec * 1000;
      p.state = p.consecutiveFailures >= 2 ? 'unavailable' : 'cooldown';
    }
  }

  private mapFr24PublicFeed(payload: Record<string, unknown>, icao24: string | null): UnifiedAircraftState[] {
    const nowSec = Math.floor(Date.now() / 1000);
    const out: UnifiedAircraftState[] = [];
    for (const [key, val] of Object.entries(payload)) {
      if (!/^[0-9a-f]{6,}$/i.test(key) || !Array.isArray(val) || val.length < 16) continue;
      const hex = typeof val[0] === 'string' ? val[0].trim().toLowerCase() : '';
      const lat = typeof val[1] === 'number' ? val[1] : null;
      const lon = typeof val[2] === 'number' ? val[2] : null;
      if (!hex || lat === null || lon === null) continue;
      if (icao24 && hex !== icao24.toLowerCase()) continue;
      const track = typeof val[3] === 'number' ? val[3] : null;
      const altFt = typeof val[4] === 'number' ? val[4] : null;
      const gsKn = typeof val[5] === 'number' ? val[5] : null;
      const squawk = typeof val[6] === 'string' && val[6].trim() ? val[6].trim() : null;
      const typeCode = typeof val[8] === 'string' && val[8].trim() ? val[8].trim().toUpperCase() : null;
      const reg = typeof val[9] === 'string' && val[9].trim() ? val[9].trim() : null;
      const tsSec = typeof val[10] === 'number' ? val[10] : nowSec;
      const onGround = val[14] === 1 || val[14] === true;
      const vsFpm = typeof val[15] === 'number' ? val[15] : null;
      const callsign = typeof val[16] === 'string' && val[16].trim() ? val[16].trim() : null;
      const airlineIcao = typeof val[18] === 'string' && val[18].trim() ? val[18].trim().toUpperCase() : 'FR24';

      out.push({
        icao24: hex,
        callsign,
        origin_country: airlineIcao,
        time_position: tsSec,
        last_contact: tsSec,
        longitude: lon,
        latitude: lat,
        baro_altitude: onGround ? 0 : altFt !== null ? altFt * 0.3048 : null,
        on_ground: onGround,
        velocity: gsKn !== null ? gsKn * 0.514444 : null,
        true_track: track,
        vertical_rate: vsFpm !== null ? vsFpm / 196.85 : null,
        geo_altitude: altFt !== null ? altFt * 0.3048 : null,
        squawk,
        spi: false,
        position_source: 0,
        registration: reg,
        typeCode,
        source: 'flightradar24',
      });
    }
    return out;
  }

  private async fetchFlightradar24(bbox: BoundingBox | null, icao24: string | null): Promise<UnifiedAircraftState[]> {
    const apiKey = getFlightradarApiKey();
    const started = Date.now();

    // Official Flightradar24 API when FLIGHTRADAR24_API_KEY is configured
    if (apiKey) {
      const url = new URL('https://fr24api.flightradar24.com/api/live/flight-positions/full');
      if (icao24) {
        url.searchParams.set('hex', icao24.toUpperCase());
      } else if (bbox) {
        const bounds = `${clampLat(bbox.lamax).toFixed(3)},${clampLat(bbox.lamin).toFixed(3)},${clampLon(bbox.lomin).toFixed(3)},${clampLon(bbox.lomax).toFixed(3)}`;
        url.searchParams.set('bounds', bounds);
      } else {
        url.searchParams.set('bounds', '60.0,20.0,-15.0,60.0');
      }
      url.searchParams.set('limit', '200');

      try {
        const resp = await fetch(url.toString(), {
          headers: {
            Accept: 'application/json',
            'Accept-Version': 'v1',
            Authorization: `Bearer ${apiKey}`,
            'User-Agent': USER_AGENT,
          },
          signal: AbortSignal.timeout(7000),
        });
        const latencyMs = Date.now() - started;
        if (resp.ok) {
          const json = (await resp.json()) as { data?: Array<Record<string, unknown>> };
          const mapped = mapFr24Rows(Array.isArray(json.data) ? json.data : []);
          this.recordSuccess('flightradar24', {
            status: resp.status,
            latencyMs,
            remaining: parseRemaining(resp.headers),
            aircraftCount: mapped.length,
          });
          return mapped;
        }
        // If official API returns 429/5xx/401, fall through to FR24 live feed below
      } catch {
        // Fall through to FR24 live feed below
      }
    }

    // Keyless Flightradar24 live zone feed fallback
    const feedBounds = bbox
      ? `${clampLat(bbox.lamax).toFixed(3)},${clampLat(bbox.lamin).toFixed(3)},${clampLon(bbox.lomin).toFixed(3)},${clampLon(bbox.lomax).toFixed(3)}`
      : '60.0,15.0,-15.0,60.0';
    const feedUrl = `https://data-cloud.flightradar24.com/zones/fcgi/feed.js?bounds=${encodeURIComponent(feedBounds)}&faa=1&satellite=1&mlat=1&flarm=1&adsb=1&gnd=1&air=1&vehicles=0&estimated=1&maxage=14400&gliders=0&stats=0`;
    try {
      const resp = await fetch(feedUrl, {
        headers: {
          Accept: 'application/json',
          'User-Agent': 'Mozilla/5.0 (compatible; TimeToGo/1.0)',
        },
        signal: AbortSignal.timeout(6500),
      });
      const latencyMs = Date.now() - started;
      const remaining = parseRemaining(resp.headers);
      const retryAfterSec = parseRetryAfterSeconds(resp.headers);

      if (!resp.ok) {
        this.recordFailure('flightradar24', {
          status: resp.status,
          latencyMs,
          remaining,
          retryAfterSec,
          error: resp.status === 429 ? 'Rate limit reached (HTTP 429)' : `HTTP ${resp.status}`,
        });
        return [];
      }

      const json = (await resp.json()) as Record<string, unknown>;
      const mapped = this.mapFr24PublicFeed(json, icao24);
      this.recordSuccess('flightradar24', {
        status: resp.status,
        latencyMs,
        remaining,
        aircraftCount: mapped.length,
      });
      return mapped;
    } catch (err) {
      this.recordFailure('flightradar24', {
        status: null,
        latencyMs: Date.now() - started,
        error: sanitizeError(err),
      });
      return [];
    }
  }

  private async fetchAdsbFamily(
    id: 'adsb.lol' | 'adsb.fi' | 'adsb.one',
    bbox: BoundingBox | null,
    icao24: string | null,
    options: { maxPoints?: number; recordHealth?: boolean } = {}
  ): Promise<UnifiedAircraftState[]> {
    const recordHealth = options.recordHealth !== false;
    const maxPoints = options.maxPoints ?? (id === 'adsb.fi' ? 2 : bbox ? 6 : 12);

    const buildUrl = (lat: number, lon: number, radiusNm: number): string => {
      const fLat = lat.toFixed(2);
      const fLon = lon.toFixed(2);
      const rNm = Math.max(10, Math.min(250, Math.round(radiusNm)));
      if (id === 'adsb.lol') return `https://api.adsb.lol/v2/lat/${fLat}/lon/${fLon}/dist/${rNm}`;
      if (id === 'adsb.fi') return `https://opendata.adsb.fi/api/v3/lat/${fLat}/lon/${fLon}/dist/${rNm}`;
      return `https://api.adsb.one/v2/point/${fLat}/${fLon}/${rNm}`;
    };

    const buildHexUrl = (hex: string): string => {
      const h = hex.toLowerCase();
      if (id === 'adsb.lol') return `https://api.adsb.lol/v2/hex/${h}`;
      if (id === 'adsb.fi') return `https://opendata.adsb.fi/api/v2/hex/${h}`;
      return `https://api.adsb.one/v2/hex/${h}`;
    };

    const started = Date.now();
    if (icao24) {
      try {
        const resp = await fetch(buildHexUrl(icao24), {
          headers: { Accept: 'application/json', 'User-Agent': USER_AGENT },
          signal: AbortSignal.timeout(5500),
        });
        const latencyMs = Date.now() - started;
        if (!resp.ok) {
          if (recordHealth) {
            this.recordFailure(id, {
              status: resp.status,
              latencyMs,
              remaining: parseRemaining(resp.headers),
              retryAfterSec: parseRetryAfterSeconds(resp.headers),
              error: resp.status === 429 ? 'Rate limit reached (HTTP 429)' : `HTTP ${resp.status}`,
            });
          }
          return [];
        }
        const json = (await resp.json()) as { ac?: Array<Record<string, unknown>> };
        const mapped = mapAdsbV2Rows(Array.isArray(json.ac) ? json.ac : [], id);
        if (recordHealth) {
          this.recordSuccess(id, { status: resp.status, latencyMs, aircraftCount: mapped.length });
        }
        return mapped;
      } catch (err) {
        if (recordHealth) {
          this.recordFailure(id, { status: null, latencyMs: Date.now() - started, error: sanitizeError(err) });
        }
        return [];
      }
    }

    const points = buildSpatialPoints(bbox, maxPoints);
    let anyOk = false;
    let lastHttpStatus: number | null = null;
    let lastRetryAfter: number | null = null;
    let lastRemaining: number | null = null;
    let lastErr: string | null = null;

    const queryPoint = async (pt: { lat: number; lon: number; radiusNm: number }) => {
      const cacheKey = `${id}:${pt.lat.toFixed(1)},${pt.lon.toFixed(1)},${pt.radiusNm}`;
      const hit = this.getCachedPoints(cacheKey);
      if (hit) {
        anyOk = true;
        lastHttpStatus = 200;
        return hit;
      }
      const resp = await fetch(buildUrl(pt.lat, pt.lon, pt.radiusNm), {
        headers: { Accept: 'application/json', 'User-Agent': USER_AGENT },
        signal: AbortSignal.timeout(6500),
      });
      lastHttpStatus = resp.status;
      const rem = parseRemaining(resp.headers);
      if (rem !== null) lastRemaining = rem;
      const ret = parseRetryAfterSeconds(resp.headers);
      if (ret !== null) lastRetryAfter = ret;
      if (!resp.ok) {
        lastErr = resp.status === 429 ? 'Rate limit reached (HTTP 429)' : `HTTP ${resp.status}`;
        return [];
      }
      const json = (await resp.json()) as { ac?: Array<Record<string, unknown>> };
      const mapped = mapAdsbV2Rows(Array.isArray(json.ac) ? json.ac : [], id);
      this.setCachedPoints(cacheKey, mapped, 8000);
      anyOk = true;
      return mapped;
    };

    const settled: PromiseSettledResult<UnifiedAircraftState[]>[] = [];
    if (id === 'adsb.fi') {
      // adsb.fi enforces 1 req/s; query sequentially with gentle spacing
      for (let i = 0; i < points.length; i++) {
        try {
          if (i > 0) await new Promise((resolve) => setTimeout(resolve, 1050));
          const val = await queryPoint(points[i]);
          settled.push({ status: 'fulfilled', value: val });
        } catch (reason) {
          lastErr = sanitizeError(reason);
          settled.push({ status: 'rejected', reason });
        }
      }
    } else {
      const batch = await Promise.allSettled(points.map(queryPoint));
      settled.push(...batch);
      for (const item of batch) {
        if (item.status === 'rejected' && !lastErr) lastErr = sanitizeError(item.reason);
      }
    }

    const dedup = new Map<string, UnifiedAircraftState>();
    for (const item of settled) {
      if (item.status !== 'fulfilled') continue;
      for (const ac of filterToBbox(item.value, bbox)) {
        dedup.set(ac.icao24, ac);
      }
    }

    const latencyMs = Date.now() - started;
    if (recordHealth) {
      if (anyOk) {
        this.recordSuccess(id, {
          status: lastHttpStatus ?? 200,
          latencyMs,
          remaining: lastRemaining,
          aircraftCount: dedup.size,
        });
      } else {
        this.recordFailure(id, {
          status: lastHttpStatus,
          latencyMs,
          remaining: lastRemaining,
          retryAfterSec: lastRetryAfter,
          error: lastErr ?? 'No response from upstream',
        });
      }
    }

    return Array.from(dedup.values());
  }

  public async fetchStatesWithFailover(args: {
    bbox: BoundingBox | null;
    icao24: string | null;
    fetchOpenSkyStates: () => Promise<{
      status: number;
      data: unknown;
      remaining: number | null;
      retryAfter: number | null;
      cached: boolean;
      authMode: 'oauth2' | 'anonymous';
      error?: string;
    }>;
    normalizeOpenSkyRow: (raw: unknown[]) => Omit<UnifiedAircraftState, 'source'>;
  }): Promise<{
    states: UnifiedAircraftState[];
    serverTime: number;
    activeProvider: FlightProviderId | null;
    failoverUsed: boolean;
    remaining: number | null;
    retryAfter: number | null;
    cached: boolean;
    authMode: 'oauth2' | 'anonymous';
    error?: string;
    httpStatus: number;
  }> {
    const { bbox, icao24, fetchOpenSkyStates, normalizeOpenSkyRow } = args;
    const merged = new Map<string, UnifiedAircraftState>();
    let serverTime = Math.floor(Date.now() / 1000);
    let openSkyRemaining: number | null = this.providers.get('opensky')?.remaining ?? null;
    let openSkyRetryAfter: number | null = this.providers.get('opensky')?.retryAfterSec ?? null;
    let openSkyCached = false;
    let openSkyAuthMode: 'oauth2' | 'anonymous' = 'anonymous';
    let openSkyOk = false;
    let openSkyStatus = 503;
    let openSkyError: string | undefined;

    // 1. Try Primary: OpenSky Network (unless currently in cooldown)
    if (!this.isInCooldown('opensky')) {
      const started = Date.now();
      const osRes = await fetchOpenSkyStates();
      openSkyStatus = osRes.status;
      openSkyRemaining = osRes.remaining;
      openSkyRetryAfter = osRes.retryAfter;
      openSkyCached = osRes.cached;
      openSkyAuthMode = osRes.authMode;
      openSkyError = osRes.error;

      if (osRes.status === 200 && osRes.data) {
        const rawPayload = osRes.data as { time?: number; states?: unknown[][] | null };
        if (typeof rawPayload.time === 'number') serverTime = rawPayload.time;
        const rows = Array.isArray(rawPayload.states) ? rawPayload.states : [];
        let count = 0;
        for (const row of rows) {
          const s = normalizeOpenSkyRow(row);
          if (s.latitude !== null && s.longitude !== null && s.icao24) {
            merged.set(s.icao24, { ...s, source: 'opensky' });
            count += 1;
          }
        }
        openSkyOk = true;
        this.recordSuccess('opensky', {
          status: 200,
          latencyMs: Date.now() - started,
          remaining: osRes.remaining,
          aircraftCount: count,
          setAsActive: true,
        });
      } else {
        this.recordFailure('opensky', {
          status: osRes.status,
          latencyMs: Date.now() - started,
          remaining: osRes.remaining,
          retryAfterSec: osRes.retryAfter,
          error:
            osRes.status === 429
              ? 'Rate limit reached (HTTP 429)'
              : osRes.error || `HTTP ${osRes.status}`,
        });
      }
    } else {
      const p = this.providers.get('opensky')!;
      openSkyStatus = p.lastStatus ?? 429;
      openSkyError = p.lastError ?? 'OpenSky temporarily in cooldown';
    }

    // 2. If OpenSky succeeded, opportunistically enrich aircraft metadata (reg/typeCode) from healthy adsb.lol
    if (openSkyOk) {
      if (!this.isInCooldown('adsb.lol')) {
        const enrich = await this.fetchAdsbFamily('adsb.lol', bbox, icao24, { recordHealth: true });
        for (const a of enrich) {
          const existing = merged.get(a.icao24);
          if (existing) {
            merged.set(a.icao24, {
              ...existing,
              callsign: a.callsign || existing.callsign,
              registration: a.registration || existing.registration,
              typeCode: a.typeCode || existing.typeCode,
              latitude: a.latitude,
              longitude: a.longitude,
              baro_altitude: a.baro_altitude ?? existing.baro_altitude,
              on_ground: a.on_ground,
              velocity: a.velocity ?? existing.velocity,
              true_track: a.true_track ?? existing.true_track,
              last_contact: Math.max(a.last_contact, existing.last_contact),
            });
          } else {
            merged.set(a.icao24, a);
          }
        }
      }

      return {
        states: Array.from(merged.values()),
        serverTime,
        activeProvider: 'opensky',
        failoverUsed: false,
        remaining: openSkyRemaining,
        retryAfter: openSkyRetryAfter,
        cached: openSkyCached,
        authMode: openSkyAuthMode,
        httpStatus: 200,
      };
    }

    // 3. Failover Chain: Flightradar24 API → adsb.lol → adsb.fi → adsb.one
    const backupOrder: Array<'flightradar24' | 'adsb.lol' | 'adsb.fi' | 'adsb.one'> = [
      'flightradar24',
      'adsb.lol',
      'adsb.fi',
      'adsb.one',
    ];
    let chosenBackup: FlightProviderId | null = null;
    const osReason =
      openSkyStatus === 429
        ? 'OpenSky rate limit reached'
        : openSkyError || 'OpenSky unavailable';

    for (const id of backupOrder) {
      if (!this.isConfigured(id)) continue;
      if (this.isInCooldown(id)) continue;

      let rows: UnifiedAircraftState[] = [];
      if (id === 'flightradar24') {
        rows = await this.fetchFlightradar24(bbox, icao24);
      } else {
        rows = await this.fetchAdsbFamily(id, bbox, icao24, { recordHealth: true });
      }

      if (rows.length > 0) {
        for (const ac of rows) {
          merged.set(ac.icao24, ac);
        }
        chosenBackup = id;
        this.setActive(id, `${osReason} — switched to ${this.providers.get(id)?.name ?? id}`);
        break;
      }
    }

    // Last-resort pass: if every un-cooled backup failed/empty, try any configured backup ignoring cooldown
    if (merged.size === 0) {
      for (const id of backupOrder) {
        if (!this.isConfigured(id) || !this.isInCooldown(id)) continue;
        let rows: UnifiedAircraftState[] = [];
        if (id === 'flightradar24') {
          rows = await this.fetchFlightradar24(bbox, icao24);
        } else {
          rows = await this.fetchAdsbFamily(id, bbox, icao24, { recordHealth: true });
        }
        if (rows.length > 0) {
          for (const ac of rows) merged.set(ac.icao24, ac);
          chosenBackup = id;
          this.setActive(id, `${osReason} — recovered via ${this.providers.get(id)?.name ?? id}`);
          break;
        }
      }
    }

    if (merged.size === 0) {
      return {
        states: [],
        serverTime,
        activeProvider: null,
        failoverUsed: true,
        remaining: openSkyRemaining,
        retryAfter: openSkyRetryAfter,
        cached: false,
        authMode: openSkyAuthMode,
        error: 'OpenSky and all backup flight feeds are temporarily unavailable.',
        httpStatus: openSkyStatus >= 400 && openSkyStatus < 600 ? openSkyStatus : 503,
      };
    }

    return {
      states: Array.from(merged.values()),
      serverTime,
      activeProvider: chosenBackup,
      failoverUsed: true,
      remaining: openSkyRemaining,
      retryAfter: openSkyRetryAfter,
      cached: false,
      authMode: openSkyAuthMode,
      httpStatus: 200,
    };
  }

  private async probeSingle(
    id: FlightProviderId,
    probeOpenSky: () => Promise<{ status: number; remaining: number | null; retryAfter: number | null; error?: string }>
  ): Promise<void> {
    if (!this.isConfigured(id)) {
      const p = this.providers.get(id)!;
      p.state = 'not_configured';
      return;
    }

    const started = Date.now();
    if (id === 'opensky') {
      const r = await probeOpenSky();
      const latencyMs = Date.now() - started;
      if (r.status === 200) {
        this.recordSuccess('opensky', {
          status: 200,
          latencyMs,
          remaining: r.remaining,
          setAsActive: true,
        });
      } else {
        this.recordFailure('opensky', {
          status: r.status,
          latencyMs,
          remaining: r.remaining,
          retryAfterSec: r.retryAfter,
          error: r.status === 429 ? 'Rate limit reached (HTTP 429)' : r.error || `HTTP ${r.status}`,
        });
      }
      return;
    }

    const testBox: BoundingBox = { lamin: 51.2, lomin: -0.7, lamax: 51.7, lomax: 0.2 };
    if (id === 'flightradar24') {
      await this.fetchFlightradar24(testBox, null);
      return;
    }

    await this.fetchAdsbFamily(id, testBox, null, { maxPoints: 1, recordHealth: true });
  }

  public async getStatusSnapshot(
    probe: boolean,
    probeOpenSky?: () => Promise<{ status: number; remaining: number | null; retryAfter: number | null; error?: string }>
  ): Promise<ProvidersStatusSnapshot> {
    const now = Date.now();
    let actuallyProbed = false;

    if (probe && probeOpenSky && now - this.lastProbeAt >= this.probeMinIntervalMs) {
      this.lastProbeAt = now;
      actuallyProbed = true;
      await Promise.allSettled(this.priorityOrder.map((id) => this.probeSingle(id, probeOpenSky)));

      // Recalculate active provider following priority order
      const firstHealthy = this.priorityOrder.find((id) => {
        const st = this.providers.get(id);
        return st && this.isConfigured(id) && st.state === 'healthy';
      });
      if (firstHealthy) {
        this.setActive(
          firstHealthy,
          firstHealthy === 'opensky'
            ? 'OpenSky online and serving as primary'
            : `Failover active: ${this.providers.get(firstHealthy)?.name ?? firstHealthy}`
        );
      }
    }

    const entries: ProviderHealthEntry[] = this.priorityOrder.map((id) => {
      const p = this.providers.get(id)!;
      const configured = this.isConfigured(id);
      let effectiveState: ProviderHealthState = p.state;
      if (!configured) {
        effectiveState = 'not_configured';
      } else if (p.cooldownUntil > 0 && Date.now() >= p.cooldownUntil && (p.state === 'cooldown' || p.state === 'rate_limited')) {
        effectiveState = 'standby';
      }
      const cooldownIso = p.cooldownUntil > Date.now() ? new Date(p.cooldownUntil).toISOString() : null;
      return {
        id: p.id,
        name: p.name,
        role: p.role,
        requiresKey: p.requiresKey,
        configured,
        state: effectiveState,
        lastStatus: p.lastStatus,
        lastLatencyMs: p.lastLatencyMs,
        lastCheckedAt: p.lastCheckedAt ? new Date(p.lastCheckedAt).toISOString() : null,
        lastSuccessAt: p.lastSuccessAt ? new Date(p.lastSuccessAt).toISOString() : null,
        lastError: p.lastError,
        remaining: p.remaining,
        retryAfterSec: p.cooldownUntil > Date.now() ? Math.ceil((p.cooldownUntil - Date.now()) / 1000) : null,
        cooldownUntil: cooldownIso,
        consecutiveFailures: p.consecutiveFailures,
        totalRequests: p.totalRequests,
        totalFailures: p.totalFailures,
        lastAircraftCount: p.lastAircraftCount,
      };
    });

    const probeCooldownSec =
      this.lastProbeAt > 0
        ? Math.max(0, Math.ceil((this.lastProbeAt + this.probeMinIntervalMs - Date.now()) / 1000))
        : 0;

    return {
      activeProvider: this.activeProvider,
      primaryProvider: 'opensky',
      failoverActive: this.activeProvider !== null && this.activeProvider !== 'opensky',
      lastSwitchAt: this.lastSwitchAt ? new Date(this.lastSwitchAt).toISOString() : null,
      lastSwitchReason: this.lastSwitchReason,
      checkedAt: new Date().toISOString(),
      probed: actuallyProbed,
      probeCooldownSec,
      providers: entries,
    };
  }
}

export const flightProviderManager = new FlightProviderManager();
