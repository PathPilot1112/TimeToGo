import { useCallback, useEffect, useMemo, useState } from 'react';
import {
  BookmarkCheck,
  BookmarkPlus,
  Crosshair,
  Eye,
  Plane,
  RefreshCw,
  Search,
  AlertCircle,
  ArrowUpRight,
  Clock,
} from 'lucide-react';
import type {
  AircraftState,
  OpenSkyFlight,
  TrackWaypoint,
} from '../types/opensky';
import {
  AIRPORT_BY_ICAO,
  AIRPORTS,
  RADAR_REGIONS,
} from '../lib/airports';
import {
  fetchAircraftFlights,
  fetchAircraftTrack,
  fetchAirportFlights,
  fetchLiveStates,
} from '../lib/openskyApi';
import {
  bearingDeg,
  compassDirection,
  formatDuration,
  formatRelativeSeconds,
  formatShortDateTime,
  formatUtcTime,
  haversineKm,
  metersToFeet,
  msToFpm,
  msToKmh,
  msToKnots,
  positionSourceLabel,
} from '../lib/geo';
import { RadarMap } from './RadarMap';
import { AltitudeSparkline } from './AltitudeSparkline';

const DREAMLINER_IMG = '/src/assets/images/aircraft_dreamliner_1798545026605.jpg';

type AircraftFilter = 'all' | 'airborne' | 'high' | 'ground';
type RightTab = 'aircraft' | 'airport';

interface RadarViewProps {
  states: AircraftState[];
  loading: boolean;
  error: string | null;
  lastUpdated: number | null;
  selectedAircraft: AircraftState | null;
  userLocation: [number, number] | null;
  activeCenter: [number, number];
  activeZoom: number;
  activeRegionId: string;
  flyToTrigger: number;
  initialSearchCallsign?: string | null;
  onClearInitialSearch?: () => void;
  onSelectAircraft: (ac: AircraftState | null) => void;
  onRegionChange: (regionId: string) => void;
  onLocateMe: () => void;
  onBoundsChange: (bounds: {
    lamin: number;
    lomin: number;
    lamax: number;
    lomax: number;
    center: [number, number];
    zoom: number;
  }) => void;
  onRefresh: () => void;
  onSaveOffline: (ac: AircraftState, track: TrackWaypoint[]) => void;
  onOpenSpotter: (ac: AircraftState) => void;
  onMergeStates: (newStates: AircraftState[]) => void;
  onUpdateRemaining: (remaining: number | null) => void;
  savedIcaos: Set<string>;
}

export function RadarView({
  states,
  loading,
  error,
  lastUpdated,
  selectedAircraft,
  userLocation,
  activeCenter,
  activeZoom,
  activeRegionId,
  flyToTrigger,
  initialSearchCallsign,
  onClearInitialSearch,
  onSelectAircraft,
  onRegionChange,
  onLocateMe,
  onBoundsChange,
  onRefresh,
  onSaveOffline,
  onOpenSpotter,
  onMergeStates,
  onUpdateRemaining,
  savedIcaos,
}: RadarViewProps) {
  const [searchText, setSearchText] = useState('');
  const [searchBusy, setSearchBusy] = useState(false);
  const [searchNotice, setSearchNotice] = useState<string | null>(null);
  const [filter, setFilter] = useState<AircraftFilter>('all');
  const [rightTab, setRightTab] = useState<RightTab>('aircraft');

  // Track & flight history for selected aircraft
  const [track, setTrack] = useState<TrackWaypoint[]>([]);
  const [trackLoading, setTrackLoading] = useState(false);
  const [trackError, setTrackError] = useState<string | null>(null);
  const [aircraftFlights, setAircraftFlights] = useState<OpenSkyFlight[]>([]);
  const [flightsLoading, setFlightsLoading] = useState(false);
  const [imgFailed, setImgFailed] = useState(false);

  // Airport board state
  const [airportIcao, setAirportIcao] = useState('VIDP');
  const [airportKind, setAirportKind] = useState<'arrival' | 'departure'>('arrival');
  const [airportFlights, setAirportFlights] = useState<OpenSkyFlight[]>([]);
  const [airportLoading, setAirportLoading] = useState(false);
  const [airportError, setAirportError] = useState<string | null>(null);

  // Load track & recent flight history whenever selection changes
  useEffect(() => {
    if (!selectedAircraft) {
      setTrack([]);
      setAircraftFlights([]);
      setTrackError(null);
      return;
    }

    let cancelled = false;
    setTrackLoading(true);
    setTrackError(null);
    setFlightsLoading(true);

    fetchAircraftTrack(selectedAircraft.icao24, 0)
      .then((res) => {
        if (cancelled) return;
        setTrack(res.path);
        if (res.meta?.remaining !== undefined) onUpdateRemaining(res.meta.remaining);
      })
      .catch(() => {
        if (cancelled) return;
        setTrack([]);
        setTrackError('Live track unavailable for this transponder right now.');
      })
      .finally(() => {
        if (!cancelled) setTrackLoading(false);
      });

    fetchAircraftFlights(selectedAircraft.icao24)
      .then((res) => {
        if (cancelled) return;
        const sorted = [...res.flights].sort((a, b) => b.firstSeen - a.firstSeen);
        setAircraftFlights(sorted.slice(0, 6));
      })
      .catch(() => {
        if (!cancelled) setAircraftFlights([]);
      })
      .finally(() => {
        if (!cancelled) setFlightsLoading(false);
      });

    return () => {
      cancelled = true;
    };
  }, [selectedAircraft?.icao24, onUpdateRemaining]);

  // Handle cross-view search trigger (e.g., "Track on Radar" from Boarding Pass)
  useEffect(() => {
    if (!initialSearchCallsign) return;
    setSearchText(initialSearchCallsign);
    setRightTab('aircraft');
    const clean = initialSearchCallsign.trim().toUpperCase();
    const match = states.find(
      (s) =>
        s.callsign?.toUpperCase().includes(clean) ||
        s.icao24.toUpperCase() === clean
    );
    if (match) {
      onSelectAircraft(match);
      setSearchNotice(null);
    } else {
      setSearchNotice(`Callsign ${clean} is not in the current radar sector.`);
    }
    onClearInitialSearch?.();
  }, [initialSearchCallsign, onClearInitialSearch, onSelectAircraft, states]);

  // Load airport board when switched to Airport tab or airport/kind changes
  const loadAirportBoard = useCallback(
    async (icao: string, kind: 'arrival' | 'departure') => {
      const code = icao.trim().toUpperCase();
      if (!/^[A-Z0-9]{4}$/.test(code)) {
        setAirportError('Enter a valid 4-letter ICAO airport code (e.g. VIDP, EGLL, KJFK).');
        return;
      }
      setAirportLoading(true);
      setAirportError(null);
      try {
        const res = await fetchAirportFlights(kind, code);
        const sorted = [...res.flights].sort((a, b) =>
          kind === 'arrival' ? b.lastSeen - a.lastSeen : b.firstSeen - a.firstSeen
        );
        setAirportFlights(sorted);
      } catch (err) {
        setAirportFlights([]);
        setAirportError(err instanceof Error ? err.message : 'Unable to fetch airport records.');
      } finally {
        setAirportLoading(false);
      }
    },
    []
  );

  useEffect(() => {
    if (rightTab === 'airport') {
      loadAirportBoard(airportIcao, airportKind);
    }
  }, [rightTab, airportIcao, airportKind, loadAirportBoard]);

  const filteredStates = useMemo(() => {
    return states.filter((ac) => {
      if (filter === 'airborne' && ac.on_ground) return false;
      if (filter === 'ground' && !ac.on_ground) return false;
      if (filter === 'high' && ((ac.baro_altitude ?? 0) < 9000 || ac.on_ground)) return false;
      return true;
    });
  }, [states, filter]);

  // Nearest airborne aircraft relative to user GPS or radar center for the Fly-Over card
  const nearestOverhead = useMemo(() => {
    const refPoint = userLocation ?? activeCenter;
    let best: { ac: AircraftState; distKm: number; brg: number } | null = null;
    for (const ac of states) {
      if (ac.on_ground || ac.latitude === null || ac.longitude === null) continue;
      const distKm = haversineKm(refPoint[0], refPoint[1], ac.latitude, ac.longitude);
      if (!best || distKm < best.distKm) {
        best = { ac, distKm, brg: bearingDeg(refPoint[0], refPoint[1], ac.latitude, ac.longitude) };
      }
    }
    return best;
  }, [states, userLocation, activeCenter]);

  const handleSearchSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const raw = searchText.trim();
    if (!raw) return;
    setSearchNotice(null);

    const upper = raw.toUpperCase();
    // 1. Check current loaded aircraft by callsign or icao24
    const localMatch = states.find(
      (s) =>
        s.icao24.toUpperCase() === upper ||
        (s.callsign && s.callsign.toUpperCase().includes(upper))
    );
    if (localMatch) {
      onSelectAircraft(localMatch);
      setRightTab('aircraft');
      return;
    }

    // 2. If 6-char hex, query OpenSky directly by ICAO24
    if (/^[0-9A-F]{6}$/.test(upper)) {
      setSearchBusy(true);
      try {
        const res = await fetchLiveStates({ icao24: upper.toLowerCase() });
        onUpdateRemaining(res.meta.remaining);
        if (res.states.length > 0) {
          onMergeStates(res.states);
          onSelectAircraft(res.states[0]);
          setRightTab('aircraft');
        } else {
          setSearchNotice(`Aircraft ${upper} is not currently broadcasting on OpenSky.`);
        }
      } catch (err) {
        setSearchNotice(err instanceof Error ? err.message : 'Search failed.');
      } finally {
        setSearchBusy(false);
      }
      return;
    }

    // 3. If 4-letter airport ICAO code, open Airport Board
    if (/^[A-Z]{4}$/.test(upper)) {
      setAirportIcao(upper);
      setRightTab('airport');
      return;
    }

    setSearchNotice(`No match for "${raw}" in the current sector. Try a 6-char ICAO24 hex or 4-letter airport code.`);
  };

  const handleSelectIcaoFromBoard = async (icao24: string) => {
    const existing = states.find((s) => s.icao24 === icao24.toLowerCase());
    if (existing) {
      onSelectAircraft(existing);
      setRightTab('aircraft');
      return;
    }
    setSearchBusy(true);
    try {
      const res = await fetchLiveStates({ icao24: icao24.toLowerCase() });
      if (res.states.length > 0) {
        onMergeStates(res.states);
        onSelectAircraft(res.states[0]);
        setRightTab('aircraft');
      } else {
        setSearchNotice(`Transponder ${icao24.toUpperCase()} is currently offline.`);
      }
    } catch {
      setSearchNotice(`Could not locate ${icao24.toUpperCase()} live.`);
    } finally {
      setSearchBusy(false);
    }
  };

  const isSaved = selectedAircraft ? savedIcaos.has(selectedAircraft.icao24) : false;

  const flightStatusLabel = (ac: AircraftState) => {
    if (ac.on_ground) return 'On Ground';
    if (ac.vertical_rate !== null && ac.vertical_rate > 2) return 'Climbing';
    if (ac.vertical_rate !== null && ac.vertical_rate < -2) return 'Descending';
    return 'Cruising';
  };

  return (
    <div className="flex-1 grid grid-cols-1 lg:grid-cols-12 min-h-[calc(100vh-56px)] md:min-h-screen bg-[#F6F8FC]">
      {/* Left 7 Columns: Live Vector Map & Floating Controls */}
      <section className="lg:col-span-7 relative flex flex-col border-b lg:border-b-0 lg:border-r border-[#D0D7E6] min-h-[500px] lg:min-h-screen overflow-hidden">
        <div className="absolute inset-0">
          <RadarMap
            states={filteredStates}
            selectedIcao={selectedAircraft?.icao24 ?? null}
            track={track}
            center={activeCenter}
            zoom={activeZoom}
            userLocation={userLocation}
            onSelectAircraft={(ac) => {
              onSelectAircraft(ac);
              setRightTab('aircraft');
            }}
            onBoundsChange={onBoundsChange}
            flyToTrigger={flyToTrigger}
          />
        </div>

        {/* Top Map Search & Quick Region Toolbar */}
        <header className="relative z-10 p-4 md:p-5 flex flex-col gap-2.5 pointer-events-none">
          <div className="flex flex-wrap items-center justify-between gap-2.5">
            <form
              onSubmit={handleSearchSubmit}
              className="pointer-events-auto flex items-center gap-2 bg-white/95 backdrop-blur-md border border-[#D0D7E6] rounded-full px-4 py-2 w-full sm:w-80 shadow-sm focus-within:border-[#1F5BFF] focus-within:ring-2 focus-within:ring-[#1F5BFF]/15 transition-all"
            >
              <Search className="w-4 h-4 text-[#5B6475] shrink-0" />
              <input
                type="search"
                value={searchText}
                onChange={(e) => setSearchText(e.target.value)}
                placeholder="Callsign, ICAO24, or airport ICAO"
                aria-label="Search callsign, ICAO24 transponder, or airport ICAO"
                className="bg-transparent border-0 p-0 text-sm text-[#101828] placeholder:text-[#5B6475] focus:outline-none focus:ring-0 w-full"
              />
              {searchBusy && <RefreshCw className="w-3.5 h-3.5 text-[#1F5BFF] animate-spin shrink-0" />}
            </form>

            <div className="pointer-events-auto flex items-center gap-2">
              <div className="hidden sm:flex items-center gap-1.5 bg-white/95 backdrop-blur-md border border-[#D0D7E6] rounded-full px-3.5 py-1.5 text-xs text-[#101828] shadow-sm">
                <span className="font-semibold">{filteredStates.length}</span>
                <span className="text-[#5B6475]">aircraft</span>
                <span className="text-[#D0D7E6]" aria-hidden="true">·</span>
                <span className="font-mono tabular-nums text-[#5B6475]">
                  {lastUpdated ? formatRelativeSeconds(lastUpdated) : 'Syncing'}
                </span>
              </div>

              <button
                type="button"
                onClick={onRefresh}
                disabled={loading}
                aria-label="Refresh live radar"
                className="inline-flex items-center justify-center w-9 h-9 rounded-full bg-white/95 backdrop-blur-md text-[#101828] border border-[#D0D7E6] hover:border-[#1F5BFF] hover:text-[#1F5BFF] transition-colors shadow-sm disabled:opacity-60"
              >
                <RefreshCw className={`w-4 h-4 ${loading ? 'animate-spin text-[#1F5BFF]' : ''}`} />
              </button>

              <button
                type="button"
                onClick={onLocateMe}
                aria-label="Center radar on my location"
                className="inline-flex items-center justify-center w-9 h-9 rounded-full bg-white/95 backdrop-blur-md text-[#1F5BFF] border border-[#D0D7E6] hover:bg-white hover:border-[#1F5BFF] transition-colors shadow-sm"
              >
                <Crosshair className="w-4 h-4" />
              </button>
            </div>
          </div>

          {/* Interactive region switcher + aircraft filter buttons */}
          <div className="flex flex-wrap items-center gap-1.5 pointer-events-auto">
            {RADAR_REGIONS.map((region) => {
              const isActive = activeRegionId === region.id;
              return (
                <button
                  key={region.id}
                  type="button"
                  onClick={() => onRegionChange(region.id)}
                  className={`px-3 py-1 rounded-full text-xs font-medium whitespace-nowrap transition-colors shadow-sm ${
                    isActive
                      ? 'bg-[#1F5BFF] text-white'
                      : 'bg-white/92 backdrop-blur-md text-[#101828] border border-[#D0D7E6] hover:border-[#1F5BFF]'
                  }`}
                >
                  {region.label}
                </button>
              );
            })}
            <span className="hidden xl:inline text-[#D0D7E6] mx-1" aria-hidden="true">|</span>
            {(
              [
                ['all', 'All'],
                ['airborne', 'Airborne'],
                ['high', 'FL300+'],
                ['ground', 'Ground'],
              ] as [AircraftFilter, string][]
            ).map(([key, label]) => (
              <button
                key={key}
                type="button"
                onClick={() => setFilter(key)}
                className={`px-2.5 py-1 rounded-full text-xs font-medium whitespace-nowrap transition-colors ${
                  filter === key
                    ? 'bg-[#0B1F4D] text-white'
                    : 'bg-white/88 backdrop-blur-md text-[#5B6475] border border-[#D0D7E6] hover:text-[#101828]'
                }`}
              >
                {label}
              </button>
            ))}
          </div>

          {(error || searchNotice) && (
            <div className="pointer-events-auto flex items-center gap-2 max-w-md bg-white/95 backdrop-blur-md border border-[#B45309]/40 rounded-2xl px-3.5 py-2 text-xs text-[#78350F] shadow-sm">
              <AlertCircle className="w-4 h-4 shrink-0 text-[#B45309]" />
              <span>{error || searchNotice}</span>
            </div>
          )}
        </header>

        {/* Bottom Floating Fly-Over Alert (Deep Navy Hero Card) */}
        <div className="relative z-10 mt-auto p-4 md:p-5 pointer-events-none">
          {nearestOverhead && (
            <article className="pointer-events-auto bg-[#0B1F4D] text-white rounded-3xl p-4 shadow-lg flex flex-col sm:flex-row sm:items-center justify-between gap-3 max-w-2xl">
              <div className="flex items-center gap-3.5 min-w-0">
                <div className="w-10 h-10 rounded-full bg-[#1F5BFF] flex items-center justify-center text-white shrink-0">
                  <Plane className="w-5 h-5" />
                </div>
                <div className="min-w-0">
                  <div className="flex items-center gap-2 text-xs text-white/75">
                    <span>Closest overhead</span>
                    <span aria-hidden="true">·</span>
                    <span className="font-mono tabular-nums text-white font-medium">
                      {nearestOverhead.distKm.toFixed(1)} km {compassDirection(nearestOverhead.brg)}
                    </span>
                  </div>
                  <h2 className="font-display text-[15px] font-semibold text-white truncate">
                    {nearestOverhead.ac.callsign || nearestOverhead.ac.icao24.toUpperCase()} · {nearestOverhead.ac.origin_country}
                  </h2>
                  <p className="font-mono tabular-nums text-xs text-white/75 truncate">
                    {metersToFeet(nearestOverhead.ac.baro_altitude)?.toLocaleString() ?? '—'} ft ·{' '}
                    {msToKnots(nearestOverhead.ac.velocity) ?? '—'} kts · Hdg{' '}
                    {nearestOverhead.ac.true_track !== null ? `${Math.round(nearestOverhead.ac.true_track)}°` : '—'}
                  </p>
                </div>
              </div>
              <div className="flex items-center gap-2 shrink-0">
                <button
                  type="button"
                  onClick={() => {
                    onSelectAircraft(nearestOverhead.ac);
                    setRightTab('aircraft');
                  }}
                  className="px-4 py-2 rounded-full bg-white/12 hover:bg-white/20 text-white text-xs font-semibold whitespace-nowrap transition-colors"
                >
                  Inspect
                </button>
                <button
                  type="button"
                  onClick={() => onOpenSpotter(nearestOverhead.ac)}
                  className="px-4 py-2 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-xs font-semibold whitespace-nowrap transition-colors"
                >
                  Spot Aircraft
                </button>
              </div>
            </article>
          )}
        </div>
      </section>

      {/* Right 5 Columns: Selected Aircraft Detail OR Airport Arrivals/Departures Board */}
      <section className="lg:col-span-5 bg-white text-[#101828] p-5 md:p-6 flex flex-col gap-5 pb-24 md:pb-8 lg:max-h-screen lg:overflow-y-auto">
        {/* Segmented mode switch */}
        <div className="flex items-center justify-between gap-3">
          <div className="inline-flex p-1 rounded-xl bg-[#F6F8FC] border border-[#D0D7E6]">
            <button
              type="button"
              onClick={() => setRightTab('aircraft')}
              className={`px-3.5 py-1.5 rounded-lg text-xs font-semibold transition-colors whitespace-nowrap ${
                rightTab === 'aircraft'
                  ? 'bg-white text-[#101828] shadow-sm'
                  : 'text-[#5B6475] hover:text-[#101828]'
              }`}
            >
              Aircraft Details
            </button>
            <button
              type="button"
              onClick={() => setRightTab('airport')}
              className={`px-3.5 py-1.5 rounded-lg text-xs font-semibold transition-colors whitespace-nowrap ${
                rightTab === 'airport'
                  ? 'bg-white text-[#101828] shadow-sm'
                  : 'text-[#5B6475] hover:text-[#101828]'
              }`}
            >
              Airport Board
            </button>
          </div>
          <span className="text-[11px] text-[#5B6475] font-mono tabular-nums whitespace-nowrap">
            OpenSky Live
          </span>
        </div>

        {rightTab === 'aircraft' ? (
          selectedAircraft ? (
            <>
              {/* Header */}
              <header className="flex items-start justify-between gap-3">
                <div className="min-w-0">
                  <div className="flex items-baseline gap-2.5 flex-wrap">
                    <h1 className="font-display text-2xl font-bold tracking-tight text-[#101828] tabular-nums">
                      {selectedAircraft.callsign || selectedAircraft.icao24.toUpperCase()}
                    </h1>
                    <span className="text-xs font-semibold text-[#1F5BFF]">
                      {flightStatusLabel(selectedAircraft)}
                    </span>
                  </div>
                  <p className="text-sm text-[#5B6475] mt-0.5 truncate">
                    {selectedAircraft.origin_country} · {positionSourceLabel(selectedAircraft.position_source)} · Updated{' '}
                    {formatRelativeSeconds(selectedAircraft.last_contact)}
                  </p>
                </div>
                <span className="font-mono text-xs font-semibold text-[#1F5BFF] bg-[#F6F8FC] border border-[#D0D7E6] px-2.5 py-1 rounded-lg uppercase shrink-0">
                  {selectedAircraft.icao24}
                </span>
              </header>

              {/* Aircraft photography banner */}
              <div className="rounded-3xl overflow-hidden border border-[#D0D7E6] bg-[#E8EEF8] h-36 relative">
                {!imgFailed ? (
                  <img
                    src={DREAMLINER_IMG}
                    alt="Commercial airliner cruising above clouds"
                    referrerPolicy="no-referrer"
                    onError={() => setImgFailed(true)}
                    className="w-full h-full object-cover"
                  />
                ) : (
                  <div className="w-full h-full flex flex-col items-center justify-center bg-gradient-to-br from-[#DCE7F7] to-[#EEF2F9] text-[#0B1F4D]">
                    <Plane className="w-8 h-8 mb-1 opacity-70" />
                    <span className="text-xs font-medium">{selectedAircraft.callsign || selectedAircraft.icao24.toUpperCase()}</span>
                  </div>
                )}
              </div>

              {/* Action buttons */}
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => onSaveOffline(selectedAircraft, track)}
                  className={`flex-1 inline-flex items-center justify-center gap-1.5 px-4 py-2 rounded-full text-xs font-semibold transition-colors whitespace-nowrap ${
                    isSaved
                      ? 'bg-[#E8EEF8] text-[#1F5BFF] border border-[#1F5BFF]/30'
                      : 'bg-[#1F5BFF] text-white hover:bg-[#1749D1]'
                  }`}
                >
                  {isSaved ? <BookmarkCheck className="w-4 h-4" /> : <BookmarkPlus className="w-4 h-4" />}
                  <span>{isSaved ? 'Saved Offline' : 'Save Offline'}</span>
                </button>
                <button
                  type="button"
                  onClick={() => onOpenSpotter(selectedAircraft)}
                  className="inline-flex items-center justify-center gap-1.5 px-4 py-2 rounded-full bg-[#F6F8FC] border border-[#D0D7E6] text-[#101828] hover:border-[#1F5BFF] text-xs font-semibold transition-colors whitespace-nowrap"
                >
                  <Eye className="w-4 h-4 text-[#1F5BFF]" />
                  <span>Spotter</span>
                </button>
              </div>

              {/* Telemetry Grid */}
              <article className="bg-[#F6F8FC] border border-[#D0D7E6] rounded-3xl p-4 grid grid-cols-3 gap-x-4 gap-y-4">
                <div>
                  <span className="text-[11px] text-[#5B6475]">Baro Altitude</span>
                  <p className="font-mono text-[15px] font-semibold text-[#101828] tabular-nums">
                    {metersToFeet(selectedAircraft.baro_altitude)?.toLocaleString() ?? '—'} ft
                  </p>
                  <span className="font-mono text-[10px] text-[#5B6475] tabular-nums">
                    {selectedAircraft.baro_altitude !== null ? `${Math.round(selectedAircraft.baro_altitude)} m` : '—'}
                  </span>
                </div>
                <div>
                  <span className="text-[11px] text-[#5B6475]">Ground Speed</span>
                  <p className="font-mono text-[15px] font-semibold text-[#101828] tabular-nums">
                    {msToKnots(selectedAircraft.velocity) ?? '—'} kts
                  </p>
                  <span className="font-mono text-[10px] text-[#5B6475] tabular-nums">
                    {msToKmh(selectedAircraft.velocity) ?? '—'} km/h
                  </span>
                </div>
                <div>
                  <span className="text-[11px] text-[#5B6475]">Heading</span>
                  <p className="font-mono text-[15px] font-semibold text-[#1F5BFF] tabular-nums">
                    {selectedAircraft.true_track !== null ? `${Math.round(selectedAircraft.true_track)}°` : '—'}
                  </p>
                  <span className="text-[10px] text-[#5B6475]">
                    {compassDirection(selectedAircraft.true_track)}
                  </span>
                </div>
                <div>
                  <span className="text-[11px] text-[#5B6475]">Vertical Rate</span>
                  <p className="font-mono text-[14px] font-semibold text-[#101828] tabular-nums">
                    {msToFpm(selectedAircraft.vertical_rate) !== null
                      ? `${msToFpm(selectedAircraft.vertical_rate)! > 0 ? '+' : ''}${msToFpm(selectedAircraft.vertical_rate)} fpm`
                      : '0 fpm'}
                  </p>
                </div>
                <div>
                  <span className="text-[11px] text-[#5B6475]">Geo Altitude</span>
                  <p className="font-mono text-[14px] font-semibold text-[#101828] tabular-nums">
                    {metersToFeet(selectedAircraft.geo_altitude)?.toLocaleString() ?? '—'} ft
                  </p>
                </div>
                <div>
                  <span className="text-[11px] text-[#5B6475]">Squawk</span>
                  <p className="font-mono text-[14px] font-semibold text-[#101828] tabular-nums">
                    {selectedAircraft.squawk || '—'}
                  </p>
                </div>
              </article>

              {/* Altitude Profile */}
              <div className="flex flex-col gap-2">
                <div className="flex items-center justify-between">
                  <h2 className="font-display text-sm font-semibold text-[#101828]">Observed Trajectory</h2>
                  <span className="text-[11px] text-[#5B6475]">
                    {trackLoading ? 'Loading track…' : track.length > 0 ? `${track.length} points plotted` : 'No active track'}
                  </span>
                </div>
                {trackLoading ? (
                  <div className="h-24 rounded-2xl bg-[#F6F8FC] border border-[#D0D7E6] animate-pulse" />
                ) : track.length >= 2 ? (
                  <AltitudeSparkline path={track} />
                ) : (
                  <div className="h-20 rounded-2xl bg-[#F6F8FC] border border-[#D0D7E6] flex items-center justify-center px-4 text-center text-xs text-[#5B6475]">
                    {trackError || 'Select an airborne aircraft to load its OpenSky track.'}
                  </div>
                )}
              </div>

              {/* Recent Flights for this ICAO24 */}
              <div className="flex flex-col gap-2.5">
                <div className="flex items-center justify-between">
                  <h2 className="font-display text-sm font-semibold text-[#101828]">
                    Recent Flights ({selectedAircraft.icao24.toUpperCase()})
                  </h2>
                  <span className="text-[11px] text-[#5B6475]">Past 48h batch log</span>
                </div>

                {flightsLoading ? (
                  <div className="flex flex-col gap-2">
                    <div className="h-12 rounded-2xl bg-[#F6F8FC] animate-pulse" />
                    <div className="h-12 rounded-2xl bg-[#F6F8FC] animate-pulse" />
                  </div>
                ) : aircraftFlights.length > 0 ? (
                  <div className="flex flex-col divide-y divide-[#E3E9F4] border border-[#D0D7E6] rounded-2xl overflow-hidden bg-[#F6F8FC]/60">
                    {aircraftFlights.map((fl, idx) => (
                      <div
                        key={`${fl.icao24}-${fl.firstSeen}-${idx}`}
                        className="px-4 py-3 flex items-center justify-between gap-3 hover:bg-white transition-colors"
                      >
                        <div className="min-w-0">
                          <div className="flex items-center gap-2">
                            <span className="font-display text-sm font-semibold text-[#101828] tabular-nums">
                              {fl.callsign?.trim() || fl.icao24.toUpperCase()}
                            </span>
                            <span className="text-xs text-[#5B6475] font-mono">
                              {fl.estDepartureAirport || '????'} → {fl.estArrivalAirport || '????'}
                            </span>
                          </div>
                          <span className="text-[11px] text-[#5B6475] font-mono tabular-nums">
                            {formatShortDateTime(fl.firstSeen)} · {formatDuration(fl.lastSeen - fl.firstSeen)}
                          </span>
                        </div>
                        <span className="text-xs font-mono tabular-nums text-[#1F5BFF] shrink-0">
                          Arr {formatUtcTime(fl.lastSeen)}
                        </span>
                      </div>
                    ))}
                  </div>
                ) : (
                  <p className="text-xs text-[#5B6475] rounded-2xl bg-[#F6F8FC] border border-[#D0D7E6] p-3.5">
                    OpenSky processes flight history overnight. No completed flights were logged for this aircraft in the last 48 hours.
                  </p>
                )}
              </div>
            </>
          ) : (
            <div className="flex-1 flex flex-col items-center justify-center text-center py-12 gap-3">
              <div className="w-12 h-12 rounded-full bg-[#E8EEF8] text-[#1F5BFF] flex items-center justify-center">
                <Plane className="w-6 h-6" />
              </div>
              <h2 className="font-display text-lg font-semibold text-[#101828]">Select an aircraft</h2>
              <p className="text-sm text-[#5B6475] max-w-xs">
                Tap any aircraft marker on the live map to inspect altitude, speed, heading, observed trajectory, and recent flight history.
              </p>
            </div>
          )
        ) : (
          /* Airport Board Tab */
          <div className="flex flex-col gap-4">
            <div className="flex flex-col gap-2">
              <label htmlFor="airport-icao-select" className="text-xs font-semibold text-[#101828]">
                Airport ICAO Code
              </label>
              <div className="flex items-center gap-2">
                <input
                  id="airport-icao-select"
                  type="text"
                  maxLength={4}
                  value={airportIcao}
                  onChange={(e) => setAirportIcao(e.target.value.toUpperCase())}
                  placeholder="VIDP"
                  className="w-28 px-3 py-2 rounded-xl bg-[#F6F8FC] border border-[#D0D7E6] font-mono text-sm font-semibold text-[#101828] uppercase focus:border-[#1F5BFF] focus:outline-none focus:ring-2 focus:ring-[#1F5BFF]/15"
                />
                <button
                  type="button"
                  onClick={() => loadAirportBoard(airportIcao, airportKind)}
                  className="px-4 py-2 rounded-xl bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-xs font-semibold transition-colors whitespace-nowrap"
                >
                  Load Board
                </button>
              </div>
              <div className="flex flex-wrap gap-1.5 pt-1">
                {AIRPORTS.slice(0, 8).map((apt) => (
                  <button
                    key={apt.icao}
                    type="button"
                    onClick={() => setAirportIcao(apt.icao)}
                    className={`px-2.5 py-1 rounded-lg text-[11px] font-mono transition-colors ${
                      airportIcao === apt.icao
                        ? 'bg-[#0B1F4D] text-white'
                        : 'bg-[#F6F8FC] text-[#5B6475] border border-[#D0D7E6] hover:text-[#101828]'
                    }`}
                  >
                    {apt.iata} · {apt.icao}
                  </button>
                ))}
              </div>
            </div>

            <div className="flex items-center justify-between border-b border-[#E3E9F4] pb-2">
              <div>
                <h2 className="font-display text-base font-semibold text-[#101828]">
                  {AIRPORT_BY_ICAO.get(airportIcao)?.name || airportIcao}
                </h2>
                <p className="text-[11px] text-[#5B6475]">
                  Overnight batch records via OpenSky (last 24h)
                </p>
              </div>
              <div className="inline-flex p-0.5 rounded-lg bg-[#F6F8FC] border border-[#D0D7E6]">
                <button
                  type="button"
                  onClick={() => setAirportKind('arrival')}
                  className={`px-2.5 py-1 rounded-md text-xs font-semibold transition-colors ${
                    airportKind === 'arrival' ? 'bg-white text-[#1F5BFF] shadow-sm' : 'text-[#5B6475]'
                  }`}
                >
                  Arrivals
                </button>
                <button
                  type="button"
                  onClick={() => setAirportKind('departure')}
                  className={`px-2.5 py-1 rounded-md text-xs font-semibold transition-colors ${
                    airportKind === 'departure' ? 'bg-white text-[#1F5BFF] shadow-sm' : 'text-[#5B6475]'
                  }`}
                >
                  Departures
                </button>
              </div>
            </div>

            {airportLoading ? (
              <div className="flex flex-col gap-2">
                {Array.from({ length: 5 }).map((_, i) => (
                  <div key={i} className="h-12 rounded-xl bg-[#F6F8FC] animate-pulse" />
                ))}
              </div>
            ) : airportError ? (
              <div className="p-4 rounded-2xl bg-[#FEF3C7] border border-[#B45309]/30 text-xs text-[#78350F]">
                {airportError}
              </div>
            ) : airportFlights.length === 0 ? (
              <div className="p-6 rounded-2xl bg-[#F6F8FC] border border-[#D0D7E6] text-center text-xs text-[#5B6475] flex flex-col items-center gap-2">
                <Clock className="w-5 h-5 text-[#1F5BFF]" />
                <span>No {airportKind} records returned for {airportIcao} in this window.</span>
              </div>
            ) : (
              <div className="flex flex-col divide-y divide-[#E3E9F4] border border-[#D0D7E6] rounded-2xl overflow-hidden">
                {airportFlights.map((fl, idx) => (
                  <button
                    key={`${fl.icao24}-${fl.firstSeen}-${idx}`}
                    type="button"
                    onClick={() => handleSelectIcaoFromBoard(fl.icao24)}
                    className="w-full px-4 py-3 text-left flex items-center justify-between gap-3 hover:bg-[#F6F8FC] transition-colors"
                  >
                    <div className="min-w-0">
                      <div className="flex items-center gap-2">
                        <span className="font-display text-sm font-semibold text-[#101828] tabular-nums">
                          {fl.callsign?.trim() || fl.icao24.toUpperCase()}
                        </span>
                        <span className="font-mono text-[11px] text-[#5B6475]">
                          {fl.estDepartureAirport || '????'} → {fl.estArrivalAirport || '????'}
                        </span>
                      </div>
                      <span className="font-mono text-[11px] text-[#5B6475] tabular-nums">
                        {formatShortDateTime(airportKind === 'arrival' ? fl.lastSeen : fl.firstSeen)}
                      </span>
                    </div>
                    <span className="inline-flex items-center gap-1 text-xs font-mono text-[#1F5BFF] shrink-0">
                      <span>{fl.icao24.toUpperCase()}</span>
                      <ArrowUpRight className="w-3.5 h-3.5" />
                    </span>
                  </button>
                ))}
              </div>
            )}
          </div>
        )}
      </section>
    </div>
  );
}
