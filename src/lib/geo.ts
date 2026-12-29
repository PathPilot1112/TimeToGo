export function toRad(deg: number): number {
  return (deg * Math.PI) / 180;
}

export function haversineKm(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const R = 6371;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) * Math.sin(dLon / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return R * c;
}

export function bearingDeg(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const y = Math.sin(toRad(lon2 - lon1)) * Math.cos(toRad(lat2));
  const x =
    Math.cos(toRad(lat1)) * Math.sin(toRad(lat2)) -
    Math.sin(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.cos(toRad(lon2 - lon1));
  return ((Math.atan2(y, x) * 180) / Math.PI + 360) % 360;
}

export function compassDirection(deg: number | null): string {
  if (deg === null || !Number.isFinite(deg)) return '—';
  const dirs = ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW'];
  return dirs[Math.round(deg / 22.5) % 16];
}

export function elevationAngleDeg(groundKm: number, altitudeMeters: number | null): number {
  const altKm = Math.max(0, (altitudeMeters ?? 0) / 1000);
  if (groundKm <= 0.05) return altKm > 0 ? 90 : 0;
  return Math.round((Math.atan2(altKm, groundKm) * 180) / Math.PI);
}

export function metersToFeet(m: number | null): number | null {
  if (m === null || !Number.isFinite(m)) return null;
  return Math.round(m * 3.28084);
}

export function msToKnots(ms: number | null): number | null {
  if (ms === null || !Number.isFinite(ms)) return null;
  return Math.round(ms * 1.94384);
}

export function msToKmh(ms: number | null): number | null {
  if (ms === null || !Number.isFinite(ms)) return null;
  return Math.round(ms * 3.6);
}

export function msToFpm(ms: number | null): number | null {
  if (ms === null || !Number.isFinite(ms)) return null;
  return Math.round(ms * 196.85);
}

export function formatUtcTime(unixSec: number | null | undefined): string {
  if (!unixSec) return '—';
  return new Date(unixSec * 1000).toLocaleTimeString([], {
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  });
}

export function formatShortDateTime(unixSec: number | null | undefined): string {
  if (!unixSec) return '—';
  return new Date(unixSec * 1000).toLocaleString([], {
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  });
}

export function formatRelativeSeconds(unixSec: number | null | undefined): string {
  if (!unixSec) return 'Unknown';
  const diff = Math.max(0, Math.floor(Date.now() / 1000 - unixSec));
  if (diff < 10) return 'Just now';
  if (diff < 60) return `${diff}s ago`;
  if (diff < 3600) return `${Math.floor(diff / 60)}m ago`;
  return `${Math.floor(diff / 3600)}h ago`;
}

export function positionSourceLabel(src: number): string {
  switch (src) {
    case 0:
      return 'ADS-B';
    case 1:
      return 'ASTERIX';
    case 2:
      return 'MLAT';
    case 3:
      return 'FLARM';
    default:
      return 'Unknown';
  }
}

export function weatherCodeLabel(code: number | undefined): string {
  if (code === undefined) return 'Unavailable';
  if (code === 0) return 'Clear Sky';
  if (code <= 3) return 'Partly Cloudy';
  if (code <= 48) return 'Fog / Haze';
  if (code <= 57) return 'Drizzle';
  if (code <= 67) return 'Rain';
  if (code <= 77) return 'Snow';
  if (code <= 82) return 'Showers';
  if (code <= 99) return 'Thunderstorm';
  return 'Variable';
}

export function bboxAroundPoint(lat: number, lon: number, radiusKm: number): {
  lamin: number;
  lamax: number;
  lomin: number;
  lomax: number;
} {
  const latDelta = radiusKm / 111.32;
  const lonDelta = radiusKm / (111.32 * Math.max(0.2, Math.cos(toRad(lat))));
  return {
    lamin: Math.max(-85, lat - latDelta),
    lamax: Math.min(85, lat + latDelta),
    lomin: Math.max(-180, lon - lonDelta),
    lomax: Math.min(180, lon + lonDelta),
  };
}

export function formatDuration(seconds: number): string {
  if (!Number.isFinite(seconds) || seconds <= 0) return '0m';
  const h = Math.floor(seconds / 3600);
  const m = Math.floor((seconds % 3600) / 60);
  if (h === 0) return `${m}m`;
  return `${h}h ${String(m).padStart(2, '0')}m`;
}
