// Global airport & runway database backed by OurAirports (public domain)
// + live Wikipedia REST summaries for rich airport descriptions & photos.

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

const AIRPORTS_CSV_URL = 'https://davidmegginson.github.io/ourairports-data/airports.csv';
const RUNWAYS_CSV_URL = 'https://davidmegginson.github.io/ourairports-data/runways.csv';
const USER_AGENT = 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)';

const regionDisplay = new Intl.DisplayNames(['en'], { type: 'region' });
function countryCodeToName(code: string): string {
  if (!code || code.length !== 2) return code || 'Unknown';
  try {
    return regionDisplay.of(code.toUpperCase()) ?? code.toUpperCase();
  } catch {
    return code.toUpperCase();
  }
}

function parseCsvLine(line: string): string[] {
  const out: string[] = [];
  let cur = '';
  let inQuotes = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (inQuotes) {
      if (ch === '"') {
        if (i + 1 < line.length && line[i + 1] === '"') {
          cur += '"';
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cur += ch;
      }
    } else if (ch === '"') {
      inQuotes = true;
    } else if (ch === ',') {
      out.push(cur);
      cur = '';
    } else {
      cur += ch;
    }
  }
  out.push(cur);
  return out;
}

function safeUrl(val: string | undefined): string | null {
  if (!val) return null;
  const trimmed = val.trim();
  if (!trimmed) return null;
  try {
    const parsed = new URL(trimmed);
    return parsed.protocol === 'https:' || parsed.protocol === 'http:' ? parsed.toString() : null;
  } catch {
    return null;
  }
}

interface WikiSummary {
  description: string | null;
  thumbnailUrl: string | null;
  expiresAt: number;
}

class AirportDatabase {
  private airports: GlobalAirport[] = [];
  private byIcao = new Map<string, GlobalAirport>();
  private byIata = new Map<string, GlobalAirport>();
  private runwaysByIcao = new Map<string, RunwaySpec[]>();
  private wikiCache = new Map<string, WikiSummary>();
  private loadedAt = 0;
  private loadingPromise: Promise<void> | null = null;

  public get count(): number {
    return this.airports.length;
  }

  public isLoaded(): boolean {
    return this.airports.length > 0;
  }

  public async ensureLoaded(): Promise<void> {
    if (this.airports.length > 0 && Date.now() - this.loadedAt < 24 * 3600 * 1000) {
      return;
    }
    if (!this.loadingPromise) {
      this.loadingPromise = this.loadFromRemote().finally(() => {
        this.loadingPromise = null;
      });
    }
    return this.loadingPromise;
  }

  private async loadFromRemote(): Promise<void> {
    const [airportsResp, runwaysResp] = await Promise.allSettled([
      fetch(AIRPORTS_CSV_URL, {
        headers: { 'User-Agent': USER_AGENT },
        signal: AbortSignal.timeout(25000),
      }),
      fetch(RUNWAYS_CSV_URL, {
        headers: { 'User-Agent': USER_AGENT },
        signal: AbortSignal.timeout(25000),
      }),
    ]);

    if (airportsResp.status !== 'fulfilled' || !airportsResp.value.ok) {
      throw new Error('Could not download global airports dataset.');
    }

    const runwaysMap = new Map<string, RunwaySpec[]>();
    if (runwaysResp.status === 'fulfilled' && runwaysResp.value.ok) {
      const rCsv = await runwaysResp.value.text();
      const lines = rCsv.split(/\r?\n/);
      const header = parseCsvLine(lines[0] ?? '');
      const idxIdent = header.indexOf('airport_ident');
      const idxLen = header.indexOf('length_ft');
      const idxWid = header.indexOf('width_ft');
      const idxSurf = header.indexOf('surface');
      const idxLight = header.indexOf('lighted');
      const idxClosed = header.indexOf('closed');
      const idxLe = header.indexOf('le_ident');
      const idxHe = header.indexOf('he_ident');

      for (let i = 1; i < lines.length; i++) {
        const line = lines[i];
        if (!line) continue;
        const cols = parseCsvLine(line);
        const ident = (cols[idxIdent] ?? '').trim().toUpperCase();
        if (!ident) continue;
        const closed = cols[idxClosed] === '1';
        const lenFt = Number(cols[idxLen]);
        const widFt = Number(cols[idxWid]);
        const spec: RunwaySpec = {
          leIdent: (cols[idxLe] ?? '').trim(),
          heIdent: (cols[idxHe] ?? '').trim(),
          lengthFt: Number.isFinite(lenFt) && lenFt > 0 ? Math.round(lenFt) : null,
          widthFt: Number.isFinite(widFt) && widFt > 0 ? Math.round(widFt) : null,
          surface: (cols[idxSurf] ?? '').trim() || 'Unknown',
          lighted: cols[idxLight] === '1',
          closed,
        };
        const arr = runwaysMap.get(ident);
        if (arr) arr.push(spec);
        else runwaysMap.set(ident, [spec]);
      }
    }

    const aCsv = await airportsResp.value.text();
    const lines = aCsv.split(/\r?\n/);
    const header = parseCsvLine(lines[0] ?? '');
    const col = (name: string) => header.indexOf(name);
    const iIdent = col('ident');
    const iType = col('type');
    const iName = col('name');
    const iLat = col('latitude_deg');
    const iLon = col('longitude_deg');
    const iElev = col('elevation_ft');
    const iCont = col('continent');
    const iCountry = col('iso_country');
    const iRegion = col('iso_region');
    const iMuni = col('municipality');
    const iSched = col('scheduled_service');
    const iIcao = col('icao_code');
    const iIata = col('iata_code');
    const iHome = col('home_link');
    const iWiki = col('wikipedia_link');

    const parsed: GlobalAirport[] = [];
    const byIcao = new Map<string, GlobalAirport>();
    const byIata = new Map<string, GlobalAirport>();

    for (let i = 1; i < lines.length; i++) {
      const line = lines[i];
      if (!line) continue;
      const cols = parseCsvLine(line);
      const rawType = (cols[iType] ?? '').trim();
      const iata = (cols[iIata] ?? '').trim().toUpperCase() || null;
      const scheduled = (cols[iSched] ?? '').trim() === 'yes';

      // Include every large & medium airport worldwide, plus small airports that have IATA or scheduled flights
      const isLarge = rawType === 'large_airport';
      const isMedium = rawType === 'medium_airport';
      const isCommercialSmall = rawType === 'small_airport' && (Boolean(iata) || scheduled);
      if (!isLarge && !isMedium && !isCommercialSmall) continue;

      const icaoRaw = (iIcao >= 0 ? cols[iIcao] : '')?.trim().toUpperCase();
      const identRaw = (cols[iIdent] ?? '').trim().toUpperCase();
      const icao = icaoRaw || identRaw;
      if (!icao) continue;

      const lat = Number(cols[iLat]);
      const lon = Number(cols[iLon]);
      if (!Number.isFinite(lat) || !Number.isFinite(lon)) continue;

      const elevNum = Number(cols[iElev]);
      const elevationFt = Number.isFinite(elevNum) ? Math.round(elevNum) : null;
      const countryCode = (cols[iCountry] ?? '').trim().toUpperCase();
      const rwyList = (runwaysMap.get(icao) ?? runwaysMap.get(identRaw) ?? []).filter((r) => !r.closed);
      const longestFt = rwyList.reduce<number | null>(
        (max, r) => (r.lengthFt && (max === null || r.lengthFt > max) ? r.lengthFt : max),
        null
      );

      const airport: GlobalAirport = {
        icao,
        iata,
        name: (cols[iName] ?? '').trim() || icao,
        city: (cols[iMuni] ?? '').trim() || null,
        region: (cols[iRegion] ?? '').trim() || null,
        countryCode,
        countryName: countryCodeToName(countryCode),
        continent: (cols[iCont] ?? '').trim().toUpperCase(),
        lat,
        lon,
        elevationFt,
        type: rawType as AirportSize,
        scheduledService: scheduled,
        homeLink: safeUrl(cols[iHome]),
        wikipediaLink: safeUrl(cols[iWiki]),
        runwayCount: rwyList.length,
        longestRunwayFt: longestFt,
        longestRunwayM: longestFt ? Math.round(longestFt * 0.3048) : null,
      };

      parsed.push(airport);
      byIcao.set(icao, airport);
      if (identRaw && identRaw !== icao) byIcao.set(identRaw, airport);
      if (iata && !byIata.has(iata)) byIata.set(iata, airport);
    }

    // Sort globally: large airports first, then scheduled medium, then runway length
    parsed.sort((a, b) => {
      const rank = (x: GlobalAirport) =>
        x.type === 'large_airport'
          ? 0
          : x.type === 'medium_airport'
            ? x.scheduledService
              ? 1
              : 2
            : 3;
      return (
        rank(a) - rank(b) ||
        (b.scheduledService ? 1 : 0) - (a.scheduledService ? 1 : 0) ||
        (b.longestRunwayM ?? 0) - (a.longestRunwayM ?? 0)
      );
    });

    this.airports = parsed;
    this.byIcao = byIcao;
    this.byIata = byIata;
    this.runwaysByIcao = runwaysMap;
    this.loadedAt = Date.now();
    console.log(`Global airport DB ready: ${parsed.length.toLocaleString()} airports indexed.`);
  }

  public queryBounds(params: {
    lamin: number;
    lomin: number;
    lamax: number;
    lomax: number;
    zoom: number;
    limit?: number;
  }): GlobalAirport[] {
    const { lamin, lomin, lamax, lomax, zoom } = params;
    const limit = Math.min(params.limit ?? 220, 400);
    const minLat = Math.min(lamin, lamax);
    const maxLat = Math.max(lamin, lamax);
    const minLon = Math.min(lomin, lomax);
    const maxLon = Math.max(lomin, lomax);

    const allowMedium = zoom >= 5;
    const allowSmall = zoom >= 8;

    const results: GlobalAirport[] = [];
    for (let i = 0; i < this.airports.length; i++) {
      const a = this.airports[i];
      if (a.type === 'medium_airport' && !allowMedium) continue;
      if (a.type === 'small_airport' && !allowSmall) continue;
      if (a.lat < minLat || a.lat > maxLat) continue;
      if (a.lon < minLon || a.lon > maxLon) continue;
      results.push(a);
      if (results.length >= limit) break;
    }
    return results;
  }

  public search(rawQuery: string, limit = 25): GlobalAirport[] {
    const q = rawQuery.trim().toLowerCase();
    if (!q) return this.airports.slice(0, limit);

    const exact: GlobalAirport[] = [];
    const prefix: GlobalAirport[] = [];
    const partial: GlobalAirport[] = [];

    for (let i = 0; i < this.airports.length; i++) {
      const a = this.airports[i];
      const icao = a.icao.toLowerCase();
      const iata = (a.iata ?? '').toLowerCase();
      const name = a.name.toLowerCase();
      const city = (a.city ?? '').toLowerCase();
      const country = a.countryName.toLowerCase();

      if (icao === q || iata === q) {
        exact.push(a);
      } else if (
        icao.startsWith(q) ||
        iata.startsWith(q) ||
        city.startsWith(q) ||
        name.startsWith(q)
      ) {
        if (prefix.length < limit * 2) prefix.push(a);
      } else if (
        name.includes(q) ||
        city.includes(q) ||
        country.includes(q)
      ) {
        if (partial.length < limit * 2) partial.push(a);
      }
      if (exact.length + prefix.length >= limit * 2 && i > 2000) break;
    }

    return [...exact, ...prefix, ...partial].slice(0, limit);
  }

  public getBasic(code: string): GlobalAirport | null {
    const upper = code.trim().toUpperCase();
    if (!upper) return null;
    return this.byIcao.get(upper) ?? this.byIata.get(upper) ?? null;
  }

  public findNearest(lat: number, lon: number, maxKm = 18): { airport: GlobalAirport; distanceKm: number } | null {
    const toRad = (d: number) => (d * Math.PI) / 180;
    let best: GlobalAirport | null = null;
    let bestKm = maxKm;
    const latDegBound = maxKm / 110.5;
    for (let i = 0; i < this.airports.length; i++) {
      const a = this.airports[i];
      if (Math.abs(a.lat - lat) > latDegBound) continue;
      const dLat = toRad(a.lat - lat);
      const dLon = toRad(a.lon - lon);
      const sinLat = Math.sin(dLat / 2);
      const sinLon = Math.sin(dLon / 2);
      const h =
        sinLat * sinLat +
        Math.cos(toRad(lat)) * Math.cos(toRad(a.lat)) * sinLon * sinLon;
      const km = 6371 * 2 * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));
      if (km <= bestKm) {
        bestKm = km;
        best = a;
      }
    }
    return best ? { airport: best, distanceKm: bestKm } : null;
  }

  public async getDetail(code: string): Promise<GlobalAirportDetail | null> {
    await this.ensureLoaded();
    const airport = this.getBasic(code);
    if (!airport) return null;

    const runways = (this.runwaysByIcao.get(airport.icao) ?? [])
      .filter((r) => !r.closed)
      .sort((a, b) => (b.lengthFt ?? 0) - (a.lengthFt ?? 0));

    let description: string | null = null;
    let thumbnailUrl: string | null = null;

    const wiki = await this.fetchWikiSummary(airport);
    if (wiki) {
      description = wiki.description;
      thumbnailUrl = wiki.thumbnailUrl;
    }

    return {
      ...airport,
      runways,
      description,
      thumbnailUrl,
    };
  }

  private async fetchWikiSummary(airport: GlobalAirport): Promise<{ description: string | null; thumbnailUrl: string | null } | null> {
    const cached = this.wikiCache.get(airport.icao);
    if (cached && Date.now() < cached.expiresAt) {
      return { description: cached.description, thumbnailUrl: cached.thumbnailUrl };
    }

    let title: string | null = null;
    if (airport.wikipediaLink) {
      const m = airport.wikipediaLink.match(/\/wiki\/([^#?]+)/);
      if (m) title = decodeURIComponent(m[1]);
    }
    if (!title) {
      title = airport.name.replace(/\s+/g, '_');
    }

    try {
      const resp = await fetch(
        `https://en.wikipedia.org/api/rest_v1/page/summary/${encodeURIComponent(title)}`,
        {
          headers: { Accept: 'application/json', 'User-Agent': USER_AGENT },
          signal: AbortSignal.timeout(5000),
        }
      );
      if (resp.ok) {
        const json = (await resp.json()) as {
          extract?: string;
          thumbnail?: { source?: string };
          originalimage?: { source?: string };
        };
        const result: WikiSummary = {
          description: typeof json.extract === 'string' && json.extract.trim().length > 20 ? json.extract.trim() : null,
          thumbnailUrl: safeUrl(json.thumbnail?.source ?? json.originalimage?.source),
          expiresAt: Date.now() + 24 * 3600 * 1000,
        };
        this.wikiCache.set(airport.icao, result);
        return { description: result.description, thumbnailUrl: result.thumbnailUrl };
      }
    } catch {
      // Ignore Wikipedia network hiccup
    }

    const empty: WikiSummary = { description: null, thumbnailUrl: null, expiresAt: Date.now() + 3600 * 1000 };
    this.wikiCache.set(airport.icao, empty);
    return null;
  }
}

export const airportDb = new AirportDatabase();
