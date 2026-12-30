import { useCallback, useEffect, useRef, useState } from 'react';
import type {
  AircraftState,
  AltitudeSource,
  AppRoute,
  BoardingPass,
  LocationPermissionState,
  UserLocationInfo,
} from './types/opensky';
import { RADAR_REGIONS } from './lib/airports';
import {
  fetchElevation,
  fetchIpLocation,
  fetchLiveStates,
  getOpenSkyStatus,
  lookupAircraftMeta,
  reverseGeocodeLocation,
} from './lib/openskyApi';
import type { AircraftMeta } from './lib/aircraftTypes';
import { SPECIAL_LIVERY_ICAOS } from './lib/specialLiveries';
import { loadBoardingPasses, saveBoardingPasses } from './lib/storage';
import { bboxAroundPoint, haversineKm } from './lib/geo';
import { NavRail } from './components/NavRail';
import { RadarView } from './components/RadarView';
import { PassesView } from './components/PassesView';
import { TrainsView } from './components/TrainsView';
import { DexView } from './components/DexView';
import { Airports3DView } from './components/Airports3DView';

const DEFAULT_REGION = RADAR_REGIONS[1]; // London & Channel (dense live traffic 24/7)
const DEX_TYPES_KEY = 'timetogo_dex_types_v1';
const DEX_REGS_KEY = 'timetogo_dex_regs_v1';

function loadStringSet(key: string): Set<string> {
  try {
    const raw = localStorage.getItem(key);
    const parsed = raw ? (JSON.parse(raw) as unknown) : [];
    return new Set(Array.isArray(parsed) ? parsed.filter((x): x is string => typeof x === 'string') : []);
  } catch {
    return new Set();
  }
}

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
  const [pendingCallsignSearch, setPendingCallsignSearch] = useState<string | null>(null);

  // Map viewport & geolocation
  const [activeRegionId, setActiveRegionId] = useState<string>(DEFAULT_REGION.id);
  const [activeCenter, setActiveCenter] = useState<[number, number]>(DEFAULT_REGION.center);
  const [activeZoom, setActiveZoom] = useState<number>(DEFAULT_REGION.zoom);
  const [flyToTrigger, setFlyToTrigger] = useState(0);
  const [userLocation, setUserLocation] = useState<[number, number] | null>(null);
  const [userLocationInfo, setUserLocationInfo] = useState<UserLocationInfo | null>(null);
  const [userAltitudeM, setUserAltitudeM] = useState<number | null>(null);
  const [userAltitudeSource, setUserAltitudeSource] = useState<AltitudeSource | null>(null);
  const [locationPermission, setLocationPermission] = useState<LocationPermissionState>(() =>
    typeof navigator !== 'undefined' && 'geolocation' in navigator ? 'prompt' : 'unsupported'
  );
  const [locating, setLocating] = useState(false);
  const [metaByIcao, setMetaByIcao] = useState<Map<string, AircraftMeta>>(() => new Map());
  const [liveryScanProgress, setLiveryScanProgress] = useState<{ checked: number; total: number; scanning: boolean }>({
    checked: 0,
    total: 0,
    scanning: false,
  });
  const [liveryAlerts, setLiveryAlerts] = useState<
    Array<{
      id: string;
      icao24: string;
      callsign: string;
      registration: string | null;
      model: string | null;
      livery: string;
      detectedAt: number;
    }>
  >([]);
  const [activeLiveryToast, setActiveLiveryToast] = useState<{
    icao24: string;
    callsign: string;
    livery: string;
    registration: string | null;
  } | null>(null);
  const [notificationsEnabled, setNotificationsEnabled] = useState<boolean>(
    () => typeof window !== 'undefined' && 'Notification' in window && Notification.permission === 'granted'
  );
  const notifiedLiveryIcaosRef = useRef<Set<string>>(new Set());
  const requestedMetaRef = useRef<Set<string>>(new Set());
  const currentBoundsRef = useRef<{ lamin: number; lomin: number; lamax: number; lomax: number } | null>(
    DEFAULT_REGION.bounds
  );
  const moveTimerRef = useRef<number | null>(null);
  const locationPromptedRef = useRef(false);
  const watchIdRef = useRef<number | null>(null);
  const lastElevPtRef = useRef<[number, number] | null>(null);
  const lastGpsRefreshPtRef = useRef<[number, number] | null>(null);

  // Persistent user data
  const [passes, setPasses] = useState<BoardingPass[]>(() => loadBoardingPasses());
  const [spottedTypes, setSpottedTypes] = useState<Set<string>>(() => loadStringSet(DEX_TYPES_KEY));
  const [spottedRegs, setSpottedRegs] = useState<string[]>(() => Array.from(loadStringSet(DEX_REGS_KEY)));

  const recordSpotted = useCallback((typeCode?: string | null, registration?: string | null) => {
    const cleanType = typeCode?.trim().toUpperCase();
    const cleanReg = registration?.trim().toUpperCase();
    if (cleanType) {
      setSpottedTypes((prev) => {
        if (prev.has(cleanType)) return prev;
        const next = new Set(prev);
        next.add(cleanType);
        try {
          localStorage.setItem(DEX_TYPES_KEY, JSON.stringify(Array.from(next)));
        } catch {
          // ignore storage quota errors
        }
        return next;
      });
    }
    if (cleanReg) {
      setSpottedRegs((prev) => {
        if (prev.includes(cleanReg) || prev.length > 500) return prev;
        const next = [cleanReg, ...prev];
        try {
          localStorage.setItem(DEX_REGS_KEY, JSON.stringify(next));
        } catch {
          // ignore storage quota errors
        }
        return next;
      });
    }
  }, []);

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

  // Core fused ADSB.lol + OpenSky states fetcher (supports global view when bounds === null)
  const loadStates = useCallback(
    async (bounds: { lamin: number; lomin: number; lamax: number; lomax: number } | null = currentBoundsRef.current) => {
      setLoading(true);
      setError(null);
      try {
        const res = await fetchLiveStates(
          bounds
            ? {
                lamin: bounds.lamin,
                lomin: bounds.lomin,
                lamax: bounds.lamax,
                lomax: bounds.lomax,
              }
            : {}
        );
        setStates(res.states);
        setLastUpdated(res.time);
        if (res.meta.remaining !== null) setRemainingCredits(res.meta.remaining);
        if (res.meta.authMode) setAuthMode(res.meta.authMode);

        // Automatically unlock spotted unique types/registrations for the Aircraft Dex
        for (const ac of res.states.slice(0, 200)) {
          if (ac.typeCode || ac.registration) {
            recordSpotted(ac.typeCode, ac.registration);
          }
        }

        // Keep already-selected aircraft fresh without auto-selecting on initial boot
        setSelectedAircraft((prev) => {
          if (!prev) return null;
          const refreshed = res.states.find((s) => s.icao24 === prev.icao24);
          return refreshed ?? prev;
        });
      } catch (err) {
        setError(err instanceof Error ? err.message : 'Unable to reach live ADS-B feed.');
      } finally {
        setLoading(false);
      }
    },
    [recordSpotted]
  );

  // Fetch real aircraft metadata, Planespotters photo, and special livery check
  const ensureMeta = useCallback(
    async (icao24: string, callsignHint?: string | null): Promise<AircraftMeta | null> => {
      const key = icao24.trim().toLowerCase();
      if (!/^[0-9a-f]{6}$/.test(key) || requestedMetaRef.current.has(key)) {
        return metaByIcao.get(key) ?? null;
      }
      requestedMetaRef.current.add(key);
      try {
        const meta = await lookupAircraftMeta(key);
        if (!meta) return null;
        recordSpotted(meta.typeCode, meta.registration);
        setMetaByIcao((prev) => {
          const next = new Map(prev);
          next.set(key, meta);
          return next;
        });

        const isNotableLivery =
          Boolean(meta.specialLivery) &&
          meta.specialLivery !== 'Cargo Freighter';
        if (isNotableLivery && meta.specialLivery && !notifiedLiveryIcaosRef.current.has(key)) {
          notifiedLiveryIcaosRef.current.add(key);
          const cs = callsignHint?.trim() || meta.registration || key.toUpperCase();
          const alertItem = {
            id: `${key}-${Date.now()}`,
            icao24: key,
            callsign: cs,
            registration: meta.registration,
            model: meta.model,
            livery: meta.specialLivery,
            detectedAt: Date.now(),
          };
          setLiveryAlerts((prev) => [alertItem, ...prev.filter((a) => a.icao24 !== key)].slice(0, 12));
          setActiveLiveryToast({
            icao24: key,
            callsign: cs,
            livery: meta.specialLivery,
            registration: meta.registration,
          });
          if (typeof window !== 'undefined' && 'Notification' in window && Notification.permission === 'granted') {
            try {
              new Notification(`Special Livery Spotted: ${cs}`, {
                body: `${meta.specialLivery}${meta.registration ? ` · ${meta.registration}` : ''}${meta.model ? ` (${meta.model})` : ''}`,
              });
            } catch {
              // Ignore restricted notification context in embedded iframes
            }
          }
        }
        return meta;
      } catch {
        requestedMetaRef.current.delete(key);
        return null;
      }
    },
    [metaByIcao, recordSpotted]
  );

  useEffect(() => {
    if (selectedAircraft) {
      void ensureMeta(selectedAircraft.icao24, selectedAircraft.callsign);
    }
  }, [selectedAircraft?.icao24, selectedAircraft?.callsign, ensureMeta]);

  // Background special-livery & photo scanner across nearby flights (airborne + landed at airports)
  useEffect(() => {
    const refPt = userLocation ?? activeCenter;
    const candidates = states
      .filter(
        (s) =>
          s.latitude !== null &&
          s.longitude !== null &&
          !requestedMetaRef.current.has(s.icao24.toLowerCase())
      )
      .sort((a, b) => {
        const aKnown = SPECIAL_LIVERY_ICAOS[a.icao24.toLowerCase()] ? -1 : 0;
        const bKnown = SPECIAL_LIVERY_ICAOS[b.icao24.toLowerCase()] ? -1 : 0;
        if (aKnown !== bKnown) return aKnown - bKnown;
        const da = haversineKm(refPt[0], refPt[1], a.latitude!, a.longitude!);
        const db = haversineKm(refPt[0], refPt[1], b.latitude!, b.longitude!);
        return da - db;
      })
      .slice(0, 36);

    if (candidates.length === 0) return;

    let cancelled = false;
    setLiveryScanProgress((prev) => ({
      checked: prev.checked,
      total: prev.total + candidates.length,
      scanning: true,
    }));

    (async () => {
      for (let i = 0; i < candidates.length; i += 4) {
        if (cancelled) break;
        const batch = candidates.slice(i, i + 4);
        await Promise.all(batch.map((ac) => ensureMeta(ac.icao24, ac.callsign)));
        if (!cancelled) {
          setLiveryScanProgress((prev) => ({
            ...prev,
            checked: Math.min(prev.total, prev.checked + batch.length),
          }));
        }
        if (i + 4 < candidates.length) {
          await new Promise((r) => setTimeout(r, 280));
        }
      }
      if (!cancelled) {
        setLiveryScanProgress((prev) => ({ ...prev, scanning: false }));
      }
    })();

    return () => {
      cancelled = true;
    };
  }, [states, userLocation, activeCenter, ensureMeta]);

  // Initial fetch + periodic 12s refresh when visible (smoothly blended by dead-reckoning loop)
  useEffect(() => {
    loadStates(DEFAULT_REGION.bounds);

    const interval = window.setInterval(() => {
      if (document.hidden) return;
      if (activeRoute === 'radar') {
        loadStates(currentBoundsRef.current);
      }
    }, 12000);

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
      const isGlobalZoom = Math.abs(lamax - lamin) > 38 || Math.abs(lomax - lomin) > 58;
      // Allow zoomed-out global view to fetch up to 1,200 flights worldwide!
      currentBoundsRef.current = isGlobalZoom ? null : { lamin, lomin, lamax, lomax };
      setActiveCenter(center);

      if (moveTimerRef.current !== null) window.clearTimeout(moveTimerRef.current);
      moveTimerRef.current = window.setTimeout(() => {
        loadStates(currentBoundsRef.current);
      }, 750);
    },
    [loadStates]
  );

  const syncElevationForPoint = useCallback(
    async (lat: number, lon: number, gpsAltitude: number | null) => {
      if (gpsAltitude !== null && Number.isFinite(gpsAltitude)) {
        setUserAltitudeM(Math.round(gpsAltitude));
        setUserAltitudeSource('gps');
        return;
      }
      const prev = lastElevPtRef.current;
      if (prev && haversineKm(prev[0], prev[1], lat, lon) < 0.5) {
        return;
      }
      lastElevPtRef.current = [lat, lon];
      const elev = await fetchElevation(lat, lon);
      if (elev !== null) {
        setUserAltitudeM(elev);
        setUserAltitudeSource('terrain');
      }
    },
    []
  );

  const applyDetectedLocation = useCallback(
    (
      coords: [number, number],
      info?: UserLocationInfo | null,
      options: { flyTo?: boolean; gpsAltitude?: number | null } = {}
    ) => {
      const { flyTo = true, gpsAltitude = null } = options;
      setUserLocation(coords);
      setLocating(false);
      void syncElevationForPoint(coords[0], coords[1], gpsAltitude);

      if (flyTo) {
        setActiveRegionId('gps');
        setActiveCenter(coords);
        setActiveZoom(8);
        setFlyToTrigger((t) => t + 1);
        const box = bboxAroundPoint(coords[0], coords[1], 420);
        currentBoundsRef.current = box;
        lastGpsRefreshPtRef.current = coords;
        loadStates(box);
      } else {
        const lastRef = lastGpsRefreshPtRef.current;
        if (!lastRef || haversineKm(lastRef[0], lastRef[1], coords[0], coords[1]) > 25) {
          lastGpsRefreshPtRef.current = coords;
          const box = bboxAroundPoint(coords[0], coords[1], 420);
          if (activeRegionId === 'gps') {
            currentBoundsRef.current = box;
            loadStates(box);
          }
        }
      }

      if (info) {
        setUserLocationInfo(info);
      } else if (flyTo || !userLocationInfo) {
        reverseGeocodeLocation(coords[0], coords[1]).then((rev) => {
          if (rev) setUserLocationInfo(rev);
          else {
            setUserLocationInfo({
              lat: coords[0],
              lon: coords[1],
              label: `${coords[0].toFixed(2)}°, ${coords[1].toFixed(2)}°`,
            });
          }
        });
      }
    },
    [loadStates, syncElevationForPoint, activeRegionId, userLocationInfo]
  );

  const startContinuousLocationWatch = useCallback(() => {
    if (typeof navigator === 'undefined' || !navigator.geolocation) return;
    if (watchIdRef.current !== null) return;
    watchIdRef.current = navigator.geolocation.watchPosition(
      (pos) => {
        setLocationPermission('granted');
        applyDetectedLocation(
          [pos.coords.latitude, pos.coords.longitude],
          null,
          { flyTo: false, gpsAltitude: pos.coords.altitude }
        );
      },
      (err) => {
        if (err.code === err.PERMISSION_DENIED) {
          setLocationPermission('denied');
          if (watchIdRef.current !== null) {
            navigator.geolocation.clearWatch(watchIdRef.current);
            watchIdRef.current = null;
          }
        }
      },
      { enableHighAccuracy: true, timeout: 15000, maximumAge: 4000 }
    );
  }, [applyDetectedLocation]);

  const handleLocateMe = useCallback(
    (silentOnDeny = false) => {
      setLocating(true);
      const fallbackToIp = async () => {
        const ipInfo = await fetchIpLocation();
        if (ipInfo) {
          applyDetectedLocation([ipInfo.lat, ipInfo.lon], ipInfo, { flyTo: true, gpsAltitude: null });
          return;
        }
        setLocating(false);
        if (!silentOnDeny) {
          setError('Location unavailable. Grant GPS permission in browser settings or pick a region.');
        }
      };

      if (typeof navigator === 'undefined' || !navigator.geolocation) {
        setLocationPermission('unsupported');
        void fallbackToIp();
        return;
      }

      navigator.geolocation.getCurrentPosition(
        (pos) => {
          setLocationPermission('granted');
          applyDetectedLocation(
            [pos.coords.latitude, pos.coords.longitude],
            null,
            { flyTo: true, gpsAltitude: pos.coords.altitude }
          );
          startContinuousLocationWatch();
        },
        (err) => {
          if (err.code === err.PERMISSION_DENIED) {
            setLocationPermission('denied');
          }
          void fallbackToIp();
        },
        { timeout: 10000, enableHighAccuracy: true, maximumAge: 5000 }
      );
    },
    [applyDetectedLocation, startContinuousLocationWatch]
  );

  const handleEnableNotifications = useCallback(async () => {
    if (typeof window === 'undefined' || !('Notification' in window)) {
      setNotificationsEnabled(true);
      return;
    }
    try {
      const perm = await Notification.requestPermission();
      setNotificationsEnabled(perm === 'granted');
    } catch {
      setNotificationsEnabled(false);
    }
  }, []);

  // Monitor GPS permission state and always track live position & altitude once allowed
  useEffect(() => {
    let cleanupPerm: (() => void) | null = null;
    if (typeof navigator !== 'undefined' && navigator.permissions?.query) {
      navigator.permissions
        .query({ name: 'geolocation' })
        .then((status) => {
          setLocationPermission(status.state as LocationPermissionState);
          if (status.state === 'granted') {
            startContinuousLocationWatch();
          }
          const onChange = () => {
            setLocationPermission(status.state as LocationPermissionState);
            if (status.state === 'granted') {
              handleLocateMe(true);
            }
          };
          status.addEventListener('change', onChange);
          cleanupPerm = () => status.removeEventListener('change', onChange);
        })
        .catch(() => {
          // Permissions API unavailable in some webviews
        });
    }
    return () => {
      cleanupPerm?.();
      if (watchIdRef.current !== null && typeof navigator !== 'undefined' && navigator.geolocation) {
        navigator.geolocation.clearWatch(watchIdRef.current);
        watchIdRef.current = null;
      }
    };
  }, [handleLocateMe, startContinuousLocationWatch]);

  // Detect location automatically on first mount (GPS with seamless IP fallback)
  useEffect(() => {
    if (locationPromptedRef.current) return;
    locationPromptedRef.current = true;
    handleLocateMe(true);
  }, [handleLocateMe]);

  const handleFlyToPoint = useCallback(
    (lat: number, lon: number, zoom = 9) => {
      setActiveRegionId('custom');
      setActiveCenter([lat, lon]);
      setActiveZoom(zoom);
      setFlyToTrigger((t) => t + 1);
      const box = bboxAroundPoint(lat, lon, 220);
      currentBoundsRef.current = box;
      loadStates(box);
    },
    [loadStates]
  );

  const handleMergeStates = useCallback((newStates: AircraftState[]) => {
    setStates((prev) => {
      const map = new Map(prev.map((s) => [s.icao24, s]));
      for (const s of newStates) {
        map.set(s.icao24, s);
      }
      return Array.from(map.values());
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

  const handleTrackCallsignFromPass = useCallback((callsign: string) => {
    setPendingCallsignSearch(callsign);
    setActiveRoute('radar');
  }, []);

  const handleTrackTypeFromDex = useCallback(
    (icaoCode: string) => {
      const upper = icaoCode.toUpperCase();
      const match = states.find(
        (s) =>
          s.typeCode?.toUpperCase() === upper ||
          metaByIcao.get(s.icao24)?.typeCode?.toUpperCase() === upper
      );
      if (match) {
        setSelectedAircraft(match);
        if (match.latitude !== null && match.longitude !== null) {
          setActiveCenter([match.latitude, match.longitude]);
          setActiveZoom(8);
          setFlyToTrigger((t) => t + 1);
        }
      } else {
        setPendingCallsignSearch(upper);
      }
      setActiveRoute('radar');
    },
    [states, metaByIcao]
  );

  return (
    <div className="min-h-screen flex bg-[#F6F8FC] text-[#101828]">
      <NavRail
        activeRoute={activeRoute}
        onNavigate={setActiveRoute}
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
            userLocationInfo={userLocationInfo}
            userAltitudeM={userAltitudeM}
            userAltitudeSource={userAltitudeSource}
            locationPermission={locationPermission}
            locating={locating}
            activeCenter={activeCenter}
            activeZoom={activeZoom}
            activeRegionId={activeRegionId}
            flyToTrigger={flyToTrigger}
            initialSearchCallsign={pendingCallsignSearch}
            onClearInitialSearch={() => setPendingCallsignSearch(null)}
            onSelectAircraft={setSelectedAircraft}
            onRegionChange={handleRegionChange}
            onFlyToPoint={handleFlyToPoint}
            onLocateMe={() => handleLocateMe(false)}
            onBoundsChange={handleBoundsChange}
            onRefresh={() => loadStates(currentBoundsRef.current)}
            onOpenDex={() => setActiveRoute('dex')}
            onMergeStates={handleMergeStates}
            onUpdateRemaining={setRemainingCredits}
            metaByIcao={metaByIcao}
            liveryScanProgress={liveryScanProgress}
            liveryAlerts={liveryAlerts}
            activeLiveryToast={activeLiveryToast}
            onDismissLiveryToast={() => setActiveLiveryToast(null)}
            notificationsEnabled={notificationsEnabled}
            onEnableNotifications={handleEnableNotifications}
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

        {activeRoute === '3d' && (
          <Airports3DView
            onOpenRadar={(lat, lon) => {
              handleFlyToPoint(lat, lon, 9);
              setActiveRoute('radar');
            }}
          />
        )}

        {activeRoute === 'trains' && <TrainsView />}

        {activeRoute === 'dex' && (
          <DexView
            spottedTypes={spottedTypes}
            spottedRegs={spottedRegs}
            onTrackType={handleTrackTypeFromDex}
          />
        )}
      </main>
    </div>
  );
}
