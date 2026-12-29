import type { BoardingPass, CachedOfflineFlight } from '../types/opensky';
import { SAMPLE_BOARDING_PASSES } from './airports';

const PASSES_KEY = 'timetogo.boardingPasses.v1';
const OFFLINE_KEY = 'timetogo.offlineFlights.v1';

export function loadBoardingPasses(): BoardingPass[] {
  try {
    const raw = localStorage.getItem(PASSES_KEY);
    if (!raw) return SAMPLE_BOARDING_PASSES;
    const parsed = JSON.parse(raw) as unknown;
    if (!Array.isArray(parsed) || parsed.length === 0) return SAMPLE_BOARDING_PASSES;
    return parsed as BoardingPass[];
  } catch {
    return SAMPLE_BOARDING_PASSES;
  }
}

export function saveBoardingPasses(passes: BoardingPass[]): void {
  try {
    localStorage.setItem(PASSES_KEY, JSON.stringify(passes));
  } catch {
    // Ignore quota errors
  }
}

export function loadOfflineFlights(): CachedOfflineFlight[] {
  try {
    const raw = localStorage.getItem(OFFLINE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw) as unknown;
    return Array.isArray(parsed) ? (parsed as CachedOfflineFlight[]) : [];
  } catch {
    return [];
  }
}

export function saveOfflineFlights(items: CachedOfflineFlight[]): void {
  try {
    localStorage.setItem(OFFLINE_KEY, JSON.stringify(items.slice(0, 12)));
  } catch {
    // Ignore quota errors
  }
}

export function upsertOfflineFlight(item: CachedOfflineFlight): CachedOfflineFlight[] {
  const current = loadOfflineFlights();
  const next = [item, ...current.filter((c) => c.state.icao24 !== item.state.icao24)].slice(0, 12);
  saveOfflineFlights(next);
  return next;
}
