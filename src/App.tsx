import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import type {
  AircraftState,
  AppRoute,
  BoardingPass,
  CachedOfflineFlight,
  TrackWaypoint,
} from './types/opensky';
import { RADAR_REGIONS } from './lib/airports';
import { fetchLiveStates, getOpenSkyStatus } from './lib/openskyApi';
import {
  loadBoardingPasses,
  loadOfflineFlights,
  saveBoardingPasses,
  saveOfflineFlights,
  upsertOfflineFlight,
} from './lib/storage';
import { bboxAroundPoint } from './lib/geo';
import { NavRail } from './components/NavRail';
import { RadarView } from './components/RadarView';
import { PassesView } from './components/PassesView';
import { SpotterView } from './components/SpotterView';
import { OfflineView } from './components/OfflineView';
import { TrainsView } from './components/TrainsView';

const DEFAULT_REGION = RADAR_REGIONS[1]; // London & Channel (dense live traffic 24/7)

export default function App() {
  const [activeRoute, setActiveRoute] = useState<AppRoute>('radar');
  const [authMode, setAuthMode] = useState<'oauth2' | 'anonymous' | 'loading'>('loading');
  const [remainingCredits, setRemainingCredits] = useState<number | null>(null);

  // Radar & live aircraft state
  const [states, setStates] = useState<AircraftState[]>([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [lastUpdated, setLastUpdated] = useState<number | null>(null);
  const [selectedAircraft, setSelectedAircraft] = useState<AircraftState | null>(null);
  const [spotterHighlightIcao, setSpotterHighlightIcao] = useState<string | null>(null);
  const [pendingCallsignSearch, setPendingCallsignSearch] = useState<string | null>(null);

  // Map viewport & geolocation
  const [activeRegionId, setActiveRegionId] = useState<string>(DEFAULT_REGION.id);
  const [activeCenter, setActiveCenter] = useState<[number, number]>(DEFAULT_REGION.center);
  const [activeZoom, setActiveZoom] = useState<number>(DEFAULT_REGION.zoom);
  const [flyToTrigger, setFlyToTrigger] = useState(0);
  const [userLocation, setUserLocation] = useState<[number, number] | null>(null);
  const currentBoundsRef = useRef(DEFAULT_REGION.bounds);
  const moveTimerRef = useRef<number | null>(null);

  // Persistent user data
  const [passes, setPasses] = useState<BoardingPass[]>(() => loadBoardingPasses());
  const [offlineFlights, setOfflineFlights] = useState<CachedOfflineFlight[]>(() =>
    loadOfflineFlights()
  );

  const savedIcaos = useMemo(
    () => new Set(offlineFlights.map((o) => o.state.icao24)),
    [offlineFlights]
  );

  // Load OpenSky auth mode once
  useEffect(() => {
    getOpenSkyStatus()
      .then((status) => {
        setAuthMode(status.authMode);
        if (status.remaining !== null) setRemainingCredits(status.remaining);
      })
      .catch(() => {
        setAuthMode('anonymous');
      });
  }, []);

  // Core OpenSky states fetcher
  const loadStates = useCallback(
    async (bounds = currentBoundsRef.current) => {
      setLoading(true);
      setError(null);
      try {
        const res = await fetchLiveStates({
          lamin: bounds.lamin,
          lomin: bounds.lomin,
          lamax: bounds.lamax,
          lomax: bounds.lomax,
        });
        setStates(res.states);
        setLastUpdated(res.time);
        if (res.meta.remaining !== null) setRemainingCredits(res.meta.remaining);
        if (res.meta.authMode) setAuthMode(res.meta.authMode);

        // Keep selected aircraft fresh or auto-select the highest airborne flight on first load
        setSelectedAircraft((prev) => {
          if (prev) {
            const refreshed = res.states.find((s) => s.icao24 === prev.icao24);
            return refreshed ?? prev;
          }
          const airborne = res.states
            .filter((s) => !s.on_ground && s.callsign)
            .sort((a, b) => (b.baro_altitude ?? 0) - (a.baro_altitude ?? 0));
          return airborne[0] ?? res.states[0] ?? null;
        });
      } catch (err) {
        setError(err instanceof Error ? err.message : 'Unable to reach OpenSky Network.');
      } finally {
        setLoading(false);
      }
    },
    []
  );

  // Initial fetch + periodic 30s refresh when visible
  useEffect(() => {
    loadStates(DEFAULT_REGION.bounds);

    const interval = window.setInterval(() => {
      if (document.hidden) return;
      if (activeRoute === 'radar' || activeRoute === 'spotter') {
        loadStates(currentBoundsRef.current);
      }
    }, 30000);

    return () => {
      window.clearInterval(interval);
      if (moveTimerRef.current !== null) window.clearTimeout(moveTimerRef.current);
    };
  }, [loadStates, activeRoute]);

  const handleRegionChange = useCallback(
    (regionId: string) => {
      const region = RADAR_REGIONS.find((r) => r.id === regionId);
      if (!region) return;
      setActiveRegionId(region.id);
      setActiveCenter(region.center);
      setActiveZoom(region.zoom);
      setFlyToTrigger((t) => t + 1);
      currentBoundsRef.current = region.bounds;
      loadStates(region.bounds);
    },
    [loadStates]
  );

  const handleBoundsChange = useCallback(
    (bounds: {
      lamin: number;
      lomin: number;
      lamax: number;
      lomax: number;
      center: [number, number];
      zoom: number;
    }) => {
      const { lamin, lomin, lamax, lomax, center } = bounds;
      // Only fetch when zoomed into a regional box to conserve credits
      if (Math.abs(lamax - lamin) > 35 || Math.abs(lomax - lomin) > 55) return;
      currentBoundsRef.current = { lamin, lomin, lamax, lomax };
      setActiveCenter(center);

      if (moveTimerRef.current !== null) window.clearTimeout(moveTimerRef.current);
      moveTimerRef.current = window.setTimeout(() => {
        loadStates(currentBoundsRef.current);
      }, 850);
    },
    [loadStates]
  );

  const handleLocateMe = useCallback(() => {
    if (!navigator.geolocation) {
      setError('Geolocation is not supported by this browser.');
      return;
    }
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        const coords: [number, number] = [pos.coords.latitude, pos.coords.longitude];
        setUserLocation(coords);
        setActiveRegionId('gps');
        setActiveCenter(coords);
        setActiveZoom(8);
        setFlyToTrigger((t) => t + 1);
        const box = bboxAroundPoint(coords[0], coords[1], 220);
        currentBoundsRef.current = box;
        loadStates(box);
      },
      () => {
        setError('Location permission denied. Pick a region chip above to explore live skies.');
      },
      { timeout: 8000 }
    );
  }, [loadStates]);

  const handleMergeStates = useCallback((newStates: AircraftState[]) => {
    setStates((prev) => {
      const map = new Map(prev.map((s) => [s.icao24, s]));
      for (const s of newStates) {
        map.set(s.icao24, s);
      }
      return Array.from(map.values());
    });
  }, []);

  const handleSaveOffline = useCallback((ac: AircraftState, track: TrackWaypoint[]) => {
    const next = upsertOfflineFlight({
      id: `offline-${ac.icao24}`,
      cachedAt: Date.now(),
      state: ac,
      track,
    });
    setOfflineFlights(next);
  }, []);

  const handleDeleteOffline = useCallback((icao24: string) => {
    setOfflineFlights((prev) => {
      const next = prev.filter((item) => item.state.icao24 !== icao24);
      saveOfflineFlights(next);
      return next;
    });
  }, []);

  const handleAddPass = useCallback((pass: BoardingPass) => {
    setPasses((prev) => {
      const next = [pass, ...prev];
      saveBoardingPasses(next);
      return next;
    });
  }, []);

  const handleDeletePass = useCallback((id: string) => {
    setPasses((prev) => {
      const next = prev.filter((p) => p.id !== id);
      saveBoardingPasses(next);
      return next;
    });
  }, []);

  const handleOpenSpotter = useCallback((ac: AircraftState) => {
    setSpotterHighlightIcao(ac.icao24);
    setActiveRoute('spotter');
  }, []);

  const handleTrackOnRadarFromSpotter = useCallback((ac: AircraftState) => {
    setSelectedAircraft(ac);
    if (ac.latitude !== null && ac.longitude !== null) {
      setActiveCenter([ac.latitude, ac.longitude]);
      setActiveZoom(8);
      setFlyToTrigger((t) => t + 1);
    }
    setActiveRoute('radar');
  }, []);

  const handleTrackCallsignFromPass = useCallback((callsign: string) => {
    setPendingCallsignSearch(callsign);
    setActiveRoute('radar');
  }, []);

  return (
    <div className="min-h-screen flex bg-[#F6F8FC] text-[#101828]">
      <NavRail
        activeRoute={activeRoute}
        onNavigate={setActiveRoute}
        authMode={authMode}
        remainingCredits={remainingCredits}
      />

      <main className="flex-1 flex flex-col min-w-0">
        {activeRoute === 'radar' && (
          <RadarView
            states={states}
            loading={loading}
            error={error}
            lastUpdated={lastUpdated}
            selectedAircraft={selectedAircraft}
            userLocation={userLocation}
            activeCenter={activeCenter}
            activeZoom={activeZoom}
            activeRegionId={activeRegionId}
            flyToTrigger={flyToTrigger}
            initialSearchCallsign={pendingCallsignSearch}
            onClearInitialSearch={() => setPendingCallsignSearch(null)}
            onSelectAircraft={setSelectedAircraft}
            onRegionChange={handleRegionChange}
            onLocateMe={handleLocateMe}
            onBoundsChange={handleBoundsChange}
            onRefresh={() => loadStates(currentBoundsRef.current)}
            onSaveOffline={handleSaveOffline}
            onOpenSpotter={handleOpenSpotter}
            onMergeStates={handleMergeStates}
            onUpdateRemaining={setRemainingCredits}
            savedIcaos={savedIcaos}
          />
        )}

        {activeRoute === 'passes' && (
          <PassesView
            passes={passes}
            onAddPass={handleAddPass}
            onDeletePass={handleDeletePass}
            onTrackCallsign={handleTrackCallsignFromPass}
          />
        )}

        {activeRoute === 'trains' && <TrainsView />}

        {activeRoute === 'spotter' && (
          <SpotterView
            states={states}
            referencePoint={userLocation ?? activeCenter}
            highlightedIcao={spotterHighlightIcao}
            loading={loading}
            onRefresh={() => loadStates(currentBoundsRef.current)}
            onTrackOnRadar={handleTrackOnRadarFromSpotter}
          />
        )}

        {activeRoute === 'offline' && (
          <OfflineView
            items={offlineFlights}
            onDelete={handleDeleteOffline}
            onOpenRadar={() => setActiveRoute('radar')}
          />
        )}
      </main>
    </div>
  );
}
