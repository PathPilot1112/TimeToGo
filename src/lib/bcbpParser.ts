export interface ParsedBcbp {
  passengerLastName: string;
  passengerFirstName: string;
  pnr: string;
  originIata: string;
  destIata: string;
  airlineCode: string;
  flightNumber: string;
  callsign: string;
  cabinCode: string;
  seat: string;
}

/**
 * Parses an IATA Resolution 792 Bar Coded Boarding Pass (BCBP) string.
 * Example: M1MORGAN/ALEX         EXK94LP SFOLHRBA 0286 363J006A0001 100
 */
export function parseBcbp(raw: string): ParsedBcbp | null {
  const s = raw.trim();
  if (s.length < 48 || !s.startsWith('M')) return null;

  const legCount = Number(s[1]);
  if (!Number.isFinite(legCount) || legCount < 1) return null;

  const nameRaw = s.slice(2, 22).trim();
  const [lastRaw, firstRaw] = nameRaw.split('/');
  const passengerLastName = (lastRaw || 'TRAVELER').trim().toUpperCase();
  const passengerFirstName = (firstRaw || '').trim().toUpperCase();

  const pnr = s.slice(23, 30).trim().toUpperCase() || 'BCBP01';
  const originIata = s.slice(30, 33).trim().toUpperCase();
  const destIata = s.slice(33, 36).trim().toUpperCase();
  const airlineCode = s.slice(36, 39).trim().toUpperCase();
  const flightNumRaw = s.slice(39, 44).trim().replace(/^0+/, '') || '1';
  const cabinCode = s.slice(47, 48).trim().toUpperCase();
  const seatRaw = s.slice(48, 52).trim().toUpperCase().replace(/^0+/, '') || '12A';

  if (!/^[A-Z]{3}$/.test(originIata) || !/^[A-Z]{3}$/.test(destIata)) {
    return null;
  }

  return {
    passengerLastName,
    passengerFirstName,
    pnr,
    originIata,
    destIata,
    airlineCode,
    flightNumber: `${airlineCode} ${flightNumRaw}`.trim(),
    callsign: `${airlineCode}${flightNumRaw}`.replace(/\s+/g, ''),
    cabinCode,
    seat: seatRaw,
  };
}
