import { airportDb, type GlobalAirport } from './airportDb.ts';

interface AirportMatch {
  icao: string;
  iata: string | null;
  name: string;
  municipality: string | null;
  country_name: string | null;
  latitude: number | null;
  longitude: number | null;
}

/**
 * Resolves or enriches route origin/destination from airport database using ICAO, IATA, or name hints.
 */
export async function enrichRouteEndpoint(raw: {
  iata?: string | null;
  icao?: string | null;
  name?: string | null;
  city?: string | null;
  country?: string | null;
  lat?: number | null;
  lon?: number | null;
}): Promise<AirportMatch> {
  await airportDb.ensureLoaded();
  const iata = raw.iata?.trim().toUpperCase() || null;
  const icao = raw.icao?.trim().toUpperCase() || null;
  const query = raw.name || raw.city || iata || icao || '';

  let matched: GlobalAirport | undefined;
  if (icao) {
    const list = airportDb.search(icao, 5);
    matched = list.find((a: GlobalAirport) => a.icao.toUpperCase() === icao) || list[0];
  }
  if (!matched && iata) {
    const list = airportDb.search(iata, 5);
    matched = list.find((a: GlobalAirport) => a.iata?.toUpperCase() === iata) || list[0];
  }
  if (!matched && query) {
    const list = airportDb.search(query, 5);
    if (list.length > 0) matched = list[0];
  }

  return {
    icao: matched?.icao || icao || 'ZZZZ',
    iata: matched?.iata || iata,
    name: matched?.name || raw.name || icao || iata || 'Airport',
    municipality: matched?.city || raw.city || null,
    country_name: matched?.countryName || matched?.countryCode || raw.country || null,
    latitude: matched?.lat ?? raw.lat ?? null,
    longitude: matched?.lon ?? raw.lon ?? null,
  };
}
