import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  AlertCircle,
  ArrowUpRight,
  Bell,
  BellOff,
  BookOpen,
  Camera,
  ChevronRight,
  Clock,
  Compass,
  Crosshair,
  ExternalLink,
  Globe2,
  MapPin,
  Plane,
  RefreshCw,
  Search,
  SlidersHorizontal,
  Sparkles,
  TrainFront,
  Wind,
  X,
} from 'lucide-react';
import type {
  AircraftState,
  AltitudeSource,
  GlobalAirport,
  GlobalAirportDetail,
  LocationPermissionState,
  OpenSkyFlight,
  TrackWaypoint,
  UserLocationInfo,
  WeatherCurrent,
} from '../types/opensky';
import { AIRPORT_BY_ICAO, RADAR_REGIONS } from '../lib/airports';
import {
  fetchAircraftFlights,
  fetchAircraftTrack,
  fetchAirportDetail,
  fetchAirportFlights,
  fetchFlightRoute,
  fetchGroundSpot,
  fetchLiveStates,
  fetchWeather,
  searchGlobalAirports,
  type GroundSpotResult,
} from '../lib/openskyApi';
import {
  airportTypeLabel,
  compassDirection,
  computeFlightPhase,
  computeFlyoverMetrics,
  formatClockUtc,
  formatDistanceKm,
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
  weatherCodeLabel,
} from '../lib/geo';
import { RadarMap } from './RadarMap';
import { AltitudeSparkline } from './AltitudeSparkline';
import { SwipeCardDeck, type SwipeDeckCard } from './SwipeCardDeck';
import { SkyArModal } from './SkyArModal';
import {
  AIRCRAFT_CATEGORY_STYLE,
  classifyAircraft,
  type AircraftMeta,
  type FlightRouteInfo,
} from '../lib/aircraftTypes';

const DREAMLINER_IMG = '/src/assets/images/aircraft_dreamliner_1798545026605.jpg';

function safeHttpUrl(url: string | null | undefined): string | null {
  if (!url) return null;
  try {
    const parsed = new URL(url);
    return parsed.protocol === 'https:' || parsed.protocol === 'http:' ? parsed.toString() : null;
  } catch {
    return null;
  }
}

type AircraftFilter = 'all' | 'airborne' | 'high' | 'landing' | 'ground';

export interface LiveryAlertItem {
  id: string;
  icao24: string;
  callsign: string;
  registration: string | null;
  model: string | null;
  livery: string;
  detectedAt: number;
}

interface RadarViewProps {
  states: AircraftState[];
  loading: boolean;
  error: string | null;
  lastUpdated: number | null;
  selectedAircraft: AircraftState | null;
  userLocation: [number, number] | null;
  userLocationInfo: UserLocationInfo | null;
  userAltitudeM: number | null;
  userAltitudeSource: AltitudeSource | null;
  locationPermission: LocationPermissionState;
  locating: boolean;
  activeCenter: [number, number];
  activeZoom: number;
  activeRegionId: string;
  flyToTrigger: number;
  initialSearchCallsign?: string | null;
  onClearInitialSearch?: () => void;
  onSelectAircraft: (ac: AircraftState | null) => void;
  onRegionChange: (regionId: string) => void;
  onFlyToPoint: (lat: number, lon: number, zoom?: number) => void;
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
  onOpenDex: (typeCode?: string | null) => void;
  onMergeStates: (newStates: AircraftState[]) => void;
  onUpdateRemaining: (remaining: number | null) => void;
  metaByIcao: Map<string, AircraftMeta>;
  liveryScanProgress: { checked: number; total: number; scanning: boolean };
  liveryAlerts: LiveryAlertItem[];
  activeLiveryToast: {
    icao24: string;
    callsign: string;
    livery: string;
    registration: string | null;
  } | null;
  onDismissLiveryToast: () => void;
  notificationsEnabled: boolean;
  onEnableNotifications: () => void;
}

export function RadarView({
  states,
  loading,
  error,
  lastUpdated,
  selectedAircraft,
  userLocation,
  userLocationInfo,
  userAltitudeM,
  userAltitudeSource,
  locationPermission,
  locating,
  activeCenter,
  activeZoom,
  activeRegionId,
  flyToTrigger,
  initialSearchCallsign,
  onClearInitialSearch,
  onSelectAircraft,
  onRegionChange,
  onFlyToPoint,
  onLocateMe,
  onBoundsChange,
  onRefresh,
  onOpenDex,
  onMergeStates,
  onUpdateRemaining,
  metaByIcao,
  liveryScanProgress,
  liveryAlerts,
  activeLiveryToast,
  onDismissLiveryToast,
  notificationsEnabled,
  onEnableNotifications,
}: RadarViewProps) {
  const [searchText, setSearchText] = useState('');
  const [searchBusy, setSearchBusy] = useState(false);
  const [searchNotice, setSearchNotice] = useState<string | null>(null);
  const [searchOpen, setSearchOpen] = useState(false);
  const [airportSearchResults, setAirportSearchResults] = useState<GlobalAirport[]>([]);
  const [filterMenuOpen, setFilterMenuOpen] = useState(false);
  const [liveryMenuOpen, setLiveryMenuOpen] = useState(false);
  const [filter, setFilter] = useState<AircraftFilter>('all');
  const [flyoverIdx, setFlyoverIdx] = useState(0);
  const [skyArOpen, setSkyArOpen] = useState(false);

  // Track & route state for selected aircraft
  const [track, setTrack] = useState<TrackWaypoint[]>([]);
  const [trackLoading, setTrackLoading] = useState(false);
  const [trackError, setTrackError] = useState<string | null>(null);
  const [aircraftFlights, setAircraftFlights] = useState<OpenSkyFlight[]>([]);
  const [flightsLoading, setFlightsLoading] = useState(false);
  const [routeInfo, setRouteInfo] = useState<FlightRouteInfo | null>(null);
  const [routeLoading, setRouteLoading] = useState(false);
  const [groundSpot, setGroundSpot] = useState<GroundSpotResult | null>(null);
  const [groundSpotLoading, setGroundSpotLoading] = useState(false);
  const [photoStage, setPhotoStage] = useState(0);

  // Selected Global Airport profile (null = closed/pure map)
  const [selectedAirportIcao, setSelectedAirportIcao] = useState<string | null>(null);
  const [airportQuery, setAirportQuery] = useState('');
  const [airportDropdown, setAirportDropdown] = useState<GlobalAirport[]>([]);
  const [airportDetail, setAirportDetail] = useState<GlobalAirportDetail | null>(null);
  const [airportDetailLoading, setAirportDetailLoading] = useState(false);
  const [airportKind, setAirportKind] = useState<'arrival' | 'departure'>('arrival');
  const [airportFlights, setAirportFlights] = useState<OpenSkyFlight[]>([]);
  const [airportLoading, setAirportLoading] = useState(false);
  const [airportError, setAirportError] = useState<string | null>(null);
  const [airportWeather, setAirportWeather] = useState<WeatherCurrent | null>(null);
  const [airportThumbError, setAirportThumbError] = useState(false);

  const searchWrapRef = useRef<HTMLDivElement | null>(null);
  const filterWrapRef = useRef<HTMLDivElement | null>(null);
  const liveryWrapRef = useRef<HTMLDivElement | null>(null);

  // Close popovers on outside click
  useEffect(() => {
    const onDocClick = (e: MouseEvent) => {
      if (searchWrapRef.current && !searchWrapRef.current.contains(e.target as Node)) {
        setSearchOpen(false);
      }
      if (filterWrapRef.current && !filterWrapRef.current.contains(e.target as Node)) {
        setFilterMenuOpen(false);
      }
      if (liveryWrapRef.current && !liveryWrapRef.current.contains(e.target as Node)) {
        setLiveryMenuOpen(false);
      }
    };
    document.addEventListener('mousedown', onDocClick);
    return () => document.removeEventListener('mousedown', onDocClick);
  }, []);

  // Debounced global airport search for the top search bar
  useEffect(() => {
    const q = searchText.trim();
    if (q.length < 2) {
      setAirportSearchResults([]);
      return;
    }
    const timer = window.setTimeout(() => {
      searchGlobalAirports(q, 8)
        .then((res) => setAirportSearchResults(res.airports))
        .catch(() => setAirportSearchResults([]));
    }, 180);
    return () => window.clearTimeout(timer);
  }, [searchText]);

  // Debounced global airport search inside the airport drawer
  useEffect(() => {
    const q = airportQuery.trim();
    if (q.length < 2) {
      setAirportDropdown([]);
      return;
    }
    const timer = window.setTimeout(() => {
      searchGlobalAirports(q, 12)
        .then((res) => setAirportDropdown(res.airports))
        .catch(() => setAirportDropdown([]));
    }, 180);
    return () => window.clearTimeout(timer);
  }, [airportQuery]);

  // Load track, route & flight history whenever aircraft selection changes
  useEffect(() => {
    setPhotoStage(0);
    if (!selectedAircraft) {
      setTrack([]);
      setAircraftFlights([]);
      setRouteInfo(null);
      setTrackError(null);
      return;
    }

    let cancelled = false;
    setTrackLoading(true);
    setTrackError(null);
    setFlightsLoading(true);

    if (selectedAircraft.callsign && selectedAircraft.callsign.trim().length >= 3) {
      setRouteLoading(true);
      fetchFlightRoute(selectedAircraft.callsign)
        .then((res) => {
          if (!cancelled) setRouteInfo(res);
        })
        .catch(() => {
          if (!cancelled) setRouteInfo(null);
        })
        .finally(() => {
          if (!cancelled) setRouteLoading(false);
        });
    } else {
      setRouteInfo(null);
      setRouteLoading(false);
    }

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
  }, [selectedAircraft?.icao24, selectedAircraft?.callsign, onUpdateRemaining]);

  // Lookup real airport gate / parking stand / terminal via OpenStreetMap when grounded or approaching
  useEffect(() => {
    if (!selectedAircraft || selectedAircraft.latitude === null || selectedAircraft.longitude === null) {
      setGroundSpot(null);
      return;
    }
    const phase = computeFlightPhase({
      onGround: selectedAircraft.on_ground,
      velocityMs: selectedAircraft.velocity,
      baroAltitudeM: selectedAircraft.baro_altitude,
      verticalRateMs: selectedAircraft.vertical_rate,
    });
    if (!phase.needsGroundSpot) {
      setGroundSpot(null);
      setGroundSpotLoading(false);
      return;
    }
    let cancelled = false;
    setGroundSpotLoading(true);
    fetchGroundSpot(selectedAircraft.latitude, selectedAircraft.longitude)
      .then((res) => {
        if (!cancelled) setGroundSpot(res);
      })
      .finally(() => {
        if (!cancelled) setGroundSpotLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [
    selectedAircraft?.icao24,
    selectedAircraft?.on_ground,
    selectedAircraft?.latitude ? selectedAircraft.latitude.toFixed(3) : null,
    selectedAircraft?.longitude ? selectedAircraft.longitude.toFixed(3) : null,
  ]);

  // Handle cross-view search trigger (e.g., "Track on Radar" from Boarding Pass)
  useEffect(() => {
    if (!initialSearchCallsign) return;
    setSearchText(initialSearchCallsign);
    const clean = initialSearchCallsign.trim().toUpperCase();
    const match = states.find(
      (s) =>
        s.callsign?.toUpperCase().includes(clean) ||
        s.icao24.toUpperCase() === clean
    );
    if (match) {
      setSelectedAirportIcao(null);
      onSelectAircraft(match);
      setSearchNotice(null);
    } else {
      setSearchNotice(`Callsign ${clean} is not in the current radar sector.`);
    }
    onClearInitialSearch?.();
  }, [initialSearchCallsign, onClearInitialSearch, onSelectAircraft, states]);

  // Load airport detail & board whenever an airport is opened
  const loadAirportBoard = useCallback(async (code: string, kind: 'arrival' | 'departure') => {
    const clean = code.trim().toUpperCase();
    if (!/^[A-Z0-9]{3,5}$/.test(clean)) {
      setAirportError('Select or search a valid airport.');
      return;
    }
    setAirportLoading(true);
    setAirportError(null);
    try {
      const res = await fetchAirportFlights(kind, clean);
      const sorted = [...res.flights].sort((a, b) =>
        kind === 'arrival' ? b.lastSeen - a.lastSeen : b.firstSeen - a.firstSeen
      );
      setAirportFlights(sorted);
    } catch (err) {
      setAirportFlights([]);
      setAirportError(err instanceof Error ? err.message : 'Unable to fetch airport flight records.');
    } finally {
      setAirportLoading(false);
    }
  }, []);

  useEffect(() => {
    if (!selectedAirportIcao) return;
    let cancelled = false;
    setAirportThumbError(false);
    setAirportDetailLoading(true);
    setAirportWeather(null);

    fetchAirportDetail(selectedAirportIcao)
      .then((detail) => {
        if (cancelled) return;
        setAirportDetail(detail);
        const targetIcao = detail?.icao || selectedAirportIcao;
        void loadAirportBoard(targetIcao, airportKind);
        if (detail) {
          fetchWeather(detail.lat, detail.lon)
            .then((w) => {
              if (!cancelled) setAirportWeather(w);
            })
            .catch(() => {
              if (!cancelled) setAirportWeather(null);
            });
        }
      })
      .finally(() => {
        if (!cancelled) setAirportDetailLoading(false);
      });

    return () => {
      cancelled = true;
    };
  }, [selectedAirportIcao, airportKind, loadAirportBoard]);

  const openAirport = useCallback(
    (codeOrApt: string | GlobalAirport, fly = true) => {
      onSelectAircraft(null);
      setSearchOpen(false);
      setAirportDropdown([]);
      setAirportQuery('');
      if (typeof codeOrApt === 'string') {
        const clean = codeOrApt.trim().toUpperCase();
        if (!clean) return;
        setSelectedAirportIcao(clean);
        if (fly) {
          fetchAirportDetail(clean).then((d) => {
            if (d) onFlyToPoint(d.lat, d.lon, d.type === 'large_airport' ? 9 : 10);
          });
        }
      } else {
        setSelectedAirportIcao(codeOrApt.icao);
        if (fly) {
          onFlyToPoint(codeOrApt.lat, codeOrApt.lon, codeOrApt.type === 'large_airport' ? 9 : 10);
        }
      }
    },
    [onFlyToPoint, onSelectAircraft]
  );

  const filteredStates = useMemo(() => {
    return states.filter((ac) => {
      if (filter === 'airborne' && ac.on_ground) return false;
      if (filter === 'ground' && !ac.on_ground) return false;
      if (filter === 'high' && ((ac.baro_altitude ?? 0) < 9000 || ac.on_ground)) return false;
      if (filter === 'landing') {
        const ph = computeFlightPhase({
          onGround: ac.on_ground,
          velocityMs: ac.velocity,
          baroAltitudeM: ac.baro_altitude,
          verticalRateMs: ac.vertical_rate,
        });
        if (!ph.needsGroundSpot) return false;
      }
      return true;
    });
  }, [states, filter]);

  const matchingLiveAircraft = useMemo(() => {
    const q = searchText.trim().toUpperCase();
    if (q.length < 2) return [];
    return states
      .filter(
        (s) =>
          s.icao24.toUpperCase().includes(q) ||
          (s.callsign && s.callsign.toUpperCase().includes(q))
      )
      .slice(0, 6);
  }, [states, searchText]);

  const flyoverCandidates = useMemo(() => {
    const refPoint = userLocation ?? activeCenter;
    const list: Array<{ ac: AircraftState; metrics: ReturnType<typeof computeFlyoverMetrics> }> = [];
    for (const ac of states) {
      if (ac.on_ground || ac.latitude === null || ac.longitude === null) continue;
      const metrics = computeFlyoverMetrics({
        userLat: refPoint[0],
        userLon: refPoint[1],
        userAltM: userAltitudeM,
        acLat: ac.latitude,
        acLon: ac.longitude,
        acBaroAltM: ac.baro_altitude,
        acGeoAltM: ac.geo_altitude,
        acTrackDeg: ac.true_track,
      });
      list.push({ ac, metrics });
    }
    list.sort((a, b) => {
      if (a.metrics.isOverhead !== b.metrics.isOverhead) {
        return a.metrics.isOverhead ? -1 : 1;
      }
      if (a.metrics.isOverhead && b.metrics.isOverhead) {
        return b.metrics.elevationDeg - a.metrics.elevationDeg || a.metrics.slantKm - b.metrics.slantKm;
      }
      return a.metrics.slantKm - b.metrics.slantKm;
    });
    return list.slice(0, 4);
  }, [states, userLocation, activeCenter, userAltitudeM]);

  const activeFlyover =
    flyoverCandidates.length > 0 ? flyoverCandidates[flyoverIdx % flyoverCandidates.length] : null;

  const selectAircraftClean = useCallback(
    (ac: AircraftState) => {
      setSelectedAirportIcao(null);
      onSelectAircraft(ac);
    },
    [onSelectAircraft]
  );

  const handleSelectByIcao = useCallback(
    async (icao24: string) => {
      const key = icao24.toLowerCase();
      const existing = states.find((s) => s.icao24 === key);
      if (existing) {
        selectAircraftClean(existing);
        if (existing.latitude !== null && existing.longitude !== null) {
          onFlyToPoint(existing.latitude, existing.longitude, 8);
        }
        return;
      }
      setSearchBusy(true);
      try {
        const res = await fetchLiveStates({ icao24: key });
        if (res.states.length > 0) {
          onMergeStates(res.states);
          selectAircraftClean(res.states[0]);
          if (res.states[0].latitude !== null && res.states[0].longitude !== null) {
            onFlyToPoint(res.states[0].latitude, res.states[0].longitude, 8);
          }
        } else {
          setSearchNotice(`Transponder ${key.toUpperCase()} is currently offline.`);
        }
      } catch {
        setSearchNotice(`Could not locate ${key.toUpperCase()} live.`);
      } finally {
        setSearchBusy(false);
      }
    },
    [states, selectAircraftClean, onFlyToPoint, onMergeStates]
  );

  const handleSearchSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const raw = searchText.trim();
    if (!raw) return;
    setSearchNotice(null);
    setSearchOpen(false);

    const upper = raw.toUpperCase();
    const localMatch = states.find(
      (s) =>
        s.icao24.toUpperCase() === upper ||
        (s.callsign && s.callsign.toUpperCase().includes(upper))
    );
    if (localMatch) {
      selectAircraftClean(localMatch);
      if (localMatch.latitude !== null && localMatch.longitude !== null) {
        onFlyToPoint(localMatch.latitude, localMatch.longitude, 8);
      }
      return;
    }

    if (airportSearchResults.length > 0) {
      openAirport(airportSearchResults[0], true);
      return;
    }

    if (/^[0-9A-F]{6}$/.test(upper)) {
      setSearchBusy(true);
      try {
        const res = await fetchLiveStates({ icao24: upper.toLowerCase() });
        onUpdateRemaining(res.meta.remaining);
        if (res.states.length > 0) {
          onMergeStates(res.states);
          selectAircraftClean(res.states[0]);
        } else {
          setSearchNotice(`Aircraft ${upper} is not currently broadcasting.`);
        }
      } catch (err) {
        setSearchNotice(err instanceof Error ? err.message : 'Search failed.');
      } finally {
        setSearchBusy(false);
      }
      return;
    }

    if (/^[A-Z0-9]{3,4}$/.test(upper)) {
      openAirport(upper, true);
      return;
    }

    setSearchNotice(`No matching aircraft or airport found for "${raw}".`);
  };

  const flightStatusLabel = (ac: AircraftState) =>
    computeFlightPhase({
      onGround: ac.on_ground,
      velocityMs: ac.velocity,
      baroAltitudeM: ac.baro_altitude,
      verticalRateMs: ac.vertical_rate,
    }).label;

  const activeRegionLabel =
    activeRegionId === 'gps' && (userLocationInfo?.city || userLocationInfo?.label)
      ? userLocationInfo.city || userLocationInfo.label
      : RADAR_REGIONS.find((r) => r.id === activeRegionId)?.label || 'Custom Area';

  // Build 3-card swipeable deck for selected aircraft
  const aircraftDeckCards: SwipeDeckCard[] = useMemo(() => {
    if (!selectedAircraft) return [];
    const meta = metaByIcao.get(selectedAircraft.icao24);
    const effTypeCode = meta?.typeCode || selectedAircraft.typeCode || null;
    const effRegistration = meta?.registration || selectedAircraft.registration || null;
    const category = classifyAircraft({
      typeCode: effTypeCode,
      callsign: selectedAircraft.callsign,
      baroAltitude: selectedAircraft.baro_altitude,
      velocity: selectedAircraft.velocity,
      onGround: selectedAircraft.on_ground,
    });
    const catStyle = AIRCRAFT_CATEGORY_STYLE[category];
    const photoCandidates = [
      safeHttpUrl(meta?.photoUrl),
      safeHttpUrl(meta?.photoUrlAlt),
      DREAMLINER_IMG,
    ].filter((u): u is string => Boolean(u));
    const displayPhoto = photoStage < photoCandidates.length ? photoCandidates[photoStage] : null;
    const usingRealPhoto = displayPhoto !== null && displayPhoto !== DREAMLINER_IMG;
    const realPhotoLink = safeHttpUrl(meta?.photoLink);

    const airlineName = routeInfo?.airline?.name || meta?.owner || selectedAircraft.origin_country;
    const airlineCode =
      routeInfo?.airline?.iata ||
      routeInfo?.airline?.icao ||
      meta?.operatorIcao ||
      selectedAircraft.callsign?.slice(0, 3) ||
      'AC';
    const displayFlightNum =
      routeInfo?.callsignIata || selectedAircraft.callsign || selectedAircraft.icao24.toUpperCase();

    const origin = routeInfo?.origin ?? null;
    const dest = routeInfo?.destination ?? null;
    const hasCoords =
      origin?.lat != null &&
      origin.lon != null &&
      dest?.lat != null &&
      dest.lon != null &&
      selectedAircraft.latitude !== null &&
      selectedAircraft.longitude !== null;

    let totalKm: number | null = null;
    let flownKm: number | null = null;
    let remainingKm: number | null = null;
    let progressPct = 0;
    let estDepSec: number | null = null;
    let estArrSec: number | null = null;
    let totalDurationSec: number | null = null;
    let depTimeSource = 'Estimated';

    if (hasCoords) {
      totalKm = haversineKm(origin!.lat!, origin!.lon!, dest!.lat!, dest!.lon!);
      flownKm = haversineKm(origin!.lat!, origin!.lon!, selectedAircraft.latitude!, selectedAircraft.longitude!);
      remainingKm = haversineKm(selectedAircraft.latitude!, selectedAircraft.longitude!, dest!.lat!, dest!.lon!);
      progressPct = totalKm > 5 ? Math.max(4, Math.min(96, (flownKm / totalKm) * 100)) : 50;

      const avgSpeedMs =
        selectedAircraft.velocity && selectedAircraft.velocity > 80
          ? selectedAircraft.velocity
          : 225;
      const nowSec = Math.floor(Date.now() / 1000);
      const observedStart = track.length > 0 ? track[0].time : null;
      if (observedStart && observedStart > 0 && observedStart < nowSec) {
        estDepSec = observedStart;
        depTimeSource = 'Observed';
      } else {
        estDepSec = Math.round(nowSec - (flownKm * 1000) / avgSpeedMs);
        depTimeSource = 'Estimated';
      }
      estArrSec = Math.round(nowSec + (remainingKm * 1000) / avgSpeedMs);
      totalDurationSec = estArrSec - estDepSec;
    }

    const flyoverToUser =
      userLocation && selectedAircraft.latitude !== null && selectedAircraft.longitude !== null
        ? computeFlyoverMetrics({
            userLat: userLocation[0],
            userLon: userLocation[1],
            userAltM: userAltitudeM,
            acLat: selectedAircraft.latitude,
            acLon: selectedAircraft.longitude,
            acBaroAltM: selectedAircraft.baro_altitude,
            acGeoAltM: selectedAircraft.geo_altitude,
            acTrackDeg: selectedAircraft.true_track,
          })
        : null;

    const phase = computeFlightPhase({
      onGround: selectedAircraft.on_ground,
      velocityMs: selectedAircraft.velocity,
      baroAltitudeM: selectedAircraft.baro_altitude,
      verticalRateMs: selectedAircraft.vertical_rate,
    });

    return [
      {
        id: 'overview',
        label: 'Overview',
        content: (
          <div className="flex flex-col gap-3.5">
            {/* Hero Aircraft Photo */}
            <div className="rounded-[22px] overflow-hidden relative h-44 shadow-md border border-white/80 bg-[#0B1F4D]">
              {displayPhoto ? (
                <img
                  src={displayPhoto}
                  alt={
                    meta?.registration
                      ? `${meta.model || 'Aircraft'} registered ${meta.registration}`
                      : `${airlineName} aircraft`
                  }
                  referrerPolicy="no-referrer"
                  onError={() => setPhotoStage((s) => s + 1)}
                  className="w-full h-full object-cover"
                />
              ) : (
                <div className="w-full h-full flex flex-col items-center justify-center bg-gradient-to-br from-[#0B1F4D] to-[#1F5BFF] text-white">
                  <Plane className="w-10 h-10 mb-1 opacity-70" />
                  <span className="text-xs font-medium">{displayFlightNum}</span>
                </div>
              )}

              <div className="absolute inset-x-0 bottom-0 p-3.5 pt-12 bg-gradient-to-t from-[#06112A]/95 via-[#06112A]/60 to-transparent text-white flex items-end justify-between gap-2.5">
                <div className="flex items-center gap-2.5 min-w-0">
                  <div className="w-10 h-10 rounded-xl bg-white/16 backdrop-blur-md border border-white/25 flex items-center justify-center font-display font-bold text-xs tracking-wide shrink-0">
                    {airlineCode.slice(0, 3)}
                  </div>
                  <div className="min-w-0">
                    <div className="flex items-baseline gap-1.5">
                      <h2 className="font-display text-xl font-bold tracking-tight tabular-nums">
                        {displayFlightNum}
                      </h2>
                      {selectedAircraft.callsign && selectedAircraft.callsign !== displayFlightNum && (
                        <span className="font-mono text-[11px] text-white/70">
                          {selectedAircraft.callsign}
                        </span>
                      )}
                    </div>
                    <p className="text-[11.5px] text-white/85 truncate">
                      {airlineName} · {flightStatusLabel(selectedAircraft)}
                    </p>
                  </div>
                </div>
                <div className="text-right shrink-0">
                  {effRegistration && (
                    <div className="font-mono text-xs font-semibold text-white">
                      {effRegistration}
                    </div>
                  )}
                  {usingRealPhoto && meta?.photographer && (
                    <span className="text-[9.5px] text-white/65 block truncate max-w-[115px]">
                      ©{' '}
                      {realPhotoLink ? (
                        <a href={realPhotoLink} target="_blank" rel="noopener noreferrer" className="underline hover:text-white">
                          {meta.photographer}
                        </a>
                      ) : (
                        meta.photographer
                      )}
                    </span>
                  )}
                </div>
              </div>
            </div>

            {meta?.specialLivery && (
              <div className="flex items-center gap-2 rounded-2xl bg-[#FEF3C7] border border-[#F59E0B]/30 px-3 py-2 text-xs text-[#92400E] font-semibold">
                <Sparkles className="w-4 h-4 shrink-0 text-[#D97706]" />
                <span>Special Livery: {meta.specialLivery}</span>
              </div>
            )}

            {/* Ground Gate / Stand / Landing Card */}
            {phase.needsGroundSpot && (
              <div className="rounded-2xl bg-white/90 border border-white p-3.5 shadow-sm flex flex-col gap-2">
                <div className="flex items-center justify-between gap-2">
                  <div className="flex items-center gap-2">
                    <span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ backgroundColor: phase.color }} />
                    <span className="font-display text-xs font-bold text-[#0B1F4D]">{phase.label}</span>
                  </div>
                  <span className="font-mono text-[11px] font-semibold text-[#526074]">
                    {selectedAircraft.on_ground
                      ? `${msToKnots(selectedAircraft.velocity) ?? 0} kts ground`
                      : `${metersToFeet(selectedAircraft.baro_altitude)?.toLocaleString() ?? '—'} ft`}
                  </span>
                </div>

                {groundSpotLoading && !groundSpot ? (
                  <p className="text-[11px] text-[#526074]">Checking airport gates &amp; parking stands…</p>
                ) : groundSpot?.airport ? (
                  <div className="grid grid-cols-2 gap-3 pt-2 border-t border-[#0F172A]/[0.07] text-xs">
                    <button
                      type="button"
                      onClick={() => openAirport(groundSpot.airport!.icao, true)}
                      className="text-left group"
                    >
                      <span className="text-[10px] text-[#64748B] block">Airport</span>
                      <span className="font-semibold text-[#1F5BFF] group-hover:underline">
                        {groundSpot.airport.iata || groundSpot.airport.icao} · {groundSpot.airport.city || groundSpot.airport.name}
                      </span>
                    </button>

                    <div>
                      <span className="text-[10px] text-[#64748B] block">Gate / Parking Stand</span>
                      {groundSpot.gate || groundSpot.stand ? (
                        <>
                          <span className="font-mono font-bold text-[#0B1F4D]">
                            {[
                              groundSpot.gate ? `Gate ${groundSpot.gate.ref}` : null,
                              groundSpot.stand ? `Stand ${groundSpot.stand.ref}` : null,
                            ]
                              .filter(Boolean)
                              .join(' · ')}
                          </span>
                          {groundSpot.terminal && (
                            <span className="block text-[10px] text-[#526074]">{groundSpot.terminal.ref}</span>
                          )}
                        </>
                      ) : groundSpot.terminal ? (
                        <span className="font-semibold text-[#0B1F4D]">{groundSpot.terminal.ref}</span>
                      ) : (
                        <span className="text-[11px] text-[#526074]">
                          {selectedAircraft.on_ground ? 'Gate not broadcast' : 'Approaching runway'}
                        </span>
                      )}
                    </div>
                  </div>
                ) : (
                  <p className="text-[11px] text-[#526074]">
                    {selectedAircraft.on_ground ? 'Parked / taxiing · apron coordinates detected.' : 'Descending at low altitude.'}
                  </p>
                )}
              </div>
            )}

            {/* Airline, Model & Quick Metrics */}
            <div className="bg-white/85 border border-white rounded-2xl p-3.5 grid grid-cols-2 gap-x-3 gap-y-2.5 text-xs shadow-sm">
              <div>
                <span className="text-[10px] text-[#64748B] block">Airline / Operator</span>
                <span className="font-semibold text-[#0F172A]">{airlineName}</span>
              </div>
              <div>
                <span className="text-[10px] text-[#64748B] block">Aircraft Model</span>
                <span className="font-semibold text-[#0F172A]">{meta?.model || catStyle.label}</span>
                <span className="block font-mono text-[10px] text-[#526074]">
                  {[effTypeCode, effRegistration].filter(Boolean).join(' · ') || selectedAircraft.icao24.toUpperCase()}
                </span>
              </div>
              <div>
                <span className="text-[10px] text-[#64748B] block">Altitude / Speed</span>
                <span className="font-mono font-semibold text-[#0F172A]">
                  {metersToFeet(selectedAircraft.baro_altitude)?.toLocaleString() ?? 'Ground'} ft ·{' '}
                  {msToKnots(selectedAircraft.velocity) ?? '0'} kts
                </span>
              </div>
              <div>
                <span className="text-[10px] text-[#64748B] block">Sky / Distance from You</span>
                <span className="font-mono font-semibold text-[#1F5BFF]">
                  {flyoverToUser
                    ? `${formatDistanceKm(flyoverToUser.slantKm)} · ${flyoverToUser.elevationDeg}° up ${compassDirection(flyoverToUser.bearingDeg)}`
                    : 'Location off'}
                </span>
              </div>
            </div>

            <button
              type="button"
              onClick={() => onOpenDex(effTypeCode)}
              className="w-full inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-full bg-[#1F5BFF] text-white hover:bg-[#1749D1] text-xs font-semibold transition-colors whitespace-nowrap shadow-sm"
            >
              <BookOpen className="w-4 h-4" />
              <span>Open in Plane &amp; Train Dex</span>
            </button>
          </div>
        ),
      },
      {
        id: 'route',
        label: 'Route & Stats',
        content: (
          <div className="flex flex-col gap-3.5">
            <article className="bg-white/85 border border-white rounded-2xl p-4 flex flex-col gap-3.5 shadow-sm">
              {routeLoading ? (
                <div className="h-24 rounded-xl bg-[#0F172A]/[0.05] animate-pulse" />
              ) : origin && dest ? (
                <>
                  <div className="flex items-start justify-between gap-2">
                    <button
                      type="button"
                      onClick={() => openAirport(origin.icao || origin.iata || '', true)}
                      className="text-left group min-w-0 max-w-[115px]"
                    >
                      <span className="font-display text-2xl font-extrabold text-[#0B1F4D] group-hover:text-[#1F5BFF]">
                        {origin.iata || origin.icao || 'DEP'}
                      </span>
                      <p className="text-[11px] font-semibold text-[#0F172A] truncate">
                        {origin.city || origin.icao}
                      </p>
                    </button>

                    <div className="flex-1 flex flex-col items-center gap-1 pt-1.5 px-1">
                      <span className="font-mono text-[10px] font-semibold text-[#1F5BFF]">
                        {totalDurationSec ? formatDuration(totalDurationSec) : 'En route'}
                      </span>
                      <div className="relative w-full h-1.5 rounded-full bg-[#0B1F4D]/12">
                        <div
                          className="absolute inset-y-0 left-0 rounded-full bg-gradient-to-r from-[#28A7E1] to-[#1F5BFF]"
                          style={{ width: `${progressPct}%` }}
                        />
                        <div
                          className="absolute top-1/2 -translate-y-1/2 -translate-x-1/2 w-4 h-4 rounded-full bg-white shadow border border-[#1F5BFF]/40 flex items-center justify-center"
                          style={{ left: `${progressPct}%` }}
                        >
                          <Plane className="w-2.5 h-2.5 text-[#1F5BFF] rotate-90" />
                        </div>
                      </div>
                      <span className="font-mono text-[10px] text-[#526074]">
                        {remainingKm !== null ? `${Math.round(remainingKm).toLocaleString()} km left` : 'Live'}
                      </span>
                    </div>

                    <button
                      type="button"
                      onClick={() => openAirport(dest.icao || dest.iata || '', true)}
                      className="text-right group min-w-0 max-w-[115px]"
                    >
                      <span className="font-display text-2xl font-extrabold text-[#0B1F4D] group-hover:text-[#1F5BFF]">
                        {dest.iata || dest.icao || 'ARR'}
                      </span>
                      <p className="text-[11px] font-semibold text-[#0F172A] truncate">
                        {dest.city || dest.icao}
                      </p>
                    </button>
                  </div>

                  <div className="grid grid-cols-2 gap-3 pt-2.5 border-t border-[#0F172A]/[0.08]">
                    <div>
                      <span className="text-[10px] uppercase tracking-wider font-semibold text-[#526074]">
                        {depTimeSource} Dep
                      </span>
                      <p className="font-mono text-sm font-bold text-[#0F172A] mt-0.5">
                        {estDepSec ? formatUtcTime(estDepSec) : '—'}
                      </p>
                      <p className="font-mono text-[10px] text-[#526074]">
                        {estDepSec ? formatClockUtc(estDepSec) : ''}
                      </p>
                    </div>
                    <div className="text-right">
                      <span className="text-[10px] uppercase tracking-wider font-semibold text-[#1F5BFF]">
                        Estimated Arr
                      </span>
                      <p className="font-mono text-sm font-bold text-[#0F172A] mt-0.5">
                        {estArrSec ? formatUtcTime(estArrSec) : '—'}
                      </p>
                      <p className="font-mono text-[10px] text-[#526074]">
                        {estArrSec ? formatClockUtc(estArrSec) : ''}
                      </p>
                    </div>
                  </div>
                </>
              ) : (
                <div className="flex items-center justify-between gap-2 text-xs text-[#526074]">
                  <span>Route not filed publicly for {selectedAircraft.callsign || selectedAircraft.icao24.toUpperCase()}.</span>
                  <span className="font-mono shrink-0">{formatRelativeSeconds(selectedAircraft.last_contact)}</span>
                </div>
              )}
            </article>

            {/* Telemetry Grid */}
            <article className="bg-white/85 border border-white rounded-2xl p-3.5 grid grid-cols-3 gap-x-3 gap-y-3 shadow-sm">
              <div>
                <span className="text-[10.5px] text-[#5B6475]">Baro Altitude</span>
                <p className="font-mono text-sm font-semibold text-[#101828] tabular-nums">
                  {metersToFeet(selectedAircraft.baro_altitude)?.toLocaleString() ?? '—'} ft
                </p>
                <span className="font-mono text-[10px] text-[#5B6475]">
                  {selectedAircraft.baro_altitude !== null ? `${Math.round(selectedAircraft.baro_altitude)} m` : '—'}
                </span>
              </div>
              <div>
                <span className="text-[10.5px] text-[#5B6475]">Ground Speed</span>
                <p className="font-mono text-sm font-semibold text-[#101828] tabular-nums">
                  {msToKnots(selectedAircraft.velocity) ?? '—'} kts
                </p>
                <span className="font-mono text-[10px] text-[#5B6475]">
                  {msToKmh(selectedAircraft.velocity) ?? '—'} km/h
                </span>
              </div>
              <div>
                <span className="text-[10.5px] text-[#5B6475]">Heading</span>
                <p className="font-mono text-sm font-semibold text-[#1F5BFF] tabular-nums">
                  {selectedAircraft.true_track !== null ? `${Math.round(selectedAircraft.true_track)}°` : '—'}
                </p>
                <span className="text-[10px] text-[#5B6475]">
                  {compassDirection(selectedAircraft.true_track)}
                </span>
              </div>
              <div>
                <span className="text-[10.5px] text-[#5B6475]">Vertical Rate</span>
                <p className="font-mono text-xs font-semibold text-[#101828] tabular-nums">
                  {msToFpm(selectedAircraft.vertical_rate) !== null
                    ? `${msToFpm(selectedAircraft.vertical_rate)! > 0 ? '+' : ''}${msToFpm(selectedAircraft.vertical_rate)} fpm`
                    : '0 fpm'}
                </p>
              </div>
              <div>
                <span className="text-[10.5px] text-[#5B6475]">Source</span>
                <p className="font-mono text-xs font-semibold text-[#101828] truncate">
                  {positionSourceLabel(selectedAircraft.position_source)}
                </p>
              </div>
              <div>
                <span className="text-[10.5px] text-[#5B6475]">Squawk</span>
                <p className="font-mono text-xs font-semibold text-[#101828]">
                  {selectedAircraft.squawk || '—'}
                </p>
              </div>
            </article>
          </div>
        ),
      },
      {
        id: 'history',
        label: 'Track & Log',
        content: (
          <div className="flex flex-col gap-3.5">
            <div className="flex flex-col gap-2">
              <div className="flex items-center justify-between">
                <h3 className="font-display text-sm font-semibold text-[#101828]">Observed Trajectory</h3>
                <span className="text-[11px] text-[#5B6475]">
                  {trackLoading ? 'Loading…' : track.length > 0 ? `${track.length} points` : 'No active track'}
                </span>
              </div>
              {trackLoading ? (
                <div className="h-24 rounded-2xl bg-white/70 border border-[#D0D7E6] animate-pulse" />
              ) : track.length >= 2 ? (
                <AltitudeSparkline path={track} />
              ) : (
                <div className="h-20 rounded-2xl bg-white/70 border border-[#D0D7E6] flex items-center justify-center px-4 text-center text-xs text-[#5B6475]">
                  {trackError || 'No observed altitude history available yet.'}
                </div>
              )}
            </div>

            <div className="flex flex-col gap-2">
              <div className="flex items-center justify-between">
                <h3 className="font-display text-sm font-semibold text-[#101828]">Recent Flights</h3>
                <span className="text-[11px] text-[#5B6475]">Past 48 hours</span>
              </div>
              {flightsLoading ? (
                <div className="h-14 rounded-2xl bg-white/70 animate-pulse" />
              ) : aircraftFlights.length > 0 ? (
                <div className="flex flex-col divide-y divide-[#E3E9F4] border border-white rounded-2xl overflow-hidden bg-white/80">
                  {aircraftFlights.map((fl, idx) => (
                    <div
                      key={`${fl.icao24}-${fl.firstSeen}-${idx}`}
                      className="px-3.5 py-2.5 flex items-center justify-between gap-2"
                    >
                      <div className="min-w-0">
                        <div className="flex items-center gap-1.5 text-xs">
                          <span className="font-semibold text-[#101828]">
                            {fl.callsign?.trim() || fl.icao24.toUpperCase()}
                          </span>
                          <button
                            type="button"
                            onClick={() => fl.estDepartureAirport && openAirport(fl.estDepartureAirport, true)}
                            className="text-[#1F5BFF] hover:underline font-mono"
                          >
                            {fl.estDepartureAirport || '????'}
                          </button>
                          <span className="text-[#64748B]">→</span>
                          <button
                            type="button"
                            onClick={() => fl.estArrivalAirport && openAirport(fl.estArrivalAirport, true)}
                            className="text-[#1F5BFF] hover:underline font-mono"
                          >
                            {fl.estArrivalAirport || '????'}
                          </button>
                        </div>
                        <span className="text-[10.5px] text-[#5B6475] font-mono">
                          Dep {formatShortDateTime(fl.firstSeen)} · {formatDuration(fl.lastSeen - fl.firstSeen)}
                        </span>
                      </div>
                      <span className="text-[11px] font-mono text-[#1F5BFF] shrink-0">
                        Arr {formatUtcTime(fl.lastSeen)}
                      </span>
                    </div>
                  ))}
                </div>
              ) : (
                <p className="text-xs text-[#5B6475] rounded-2xl bg-white/70 border border-white p-3">
                  No completed flights logged in the last 48 hours.
                </p>
              )}
            </div>
          </div>
        ),
      },
    ];
  }, [
    selectedAircraft,
    metaByIcao,
    photoStage,
    routeInfo,
    routeLoading,
    track,
    trackLoading,
    trackError,
    userLocation,
    userAltitudeM,
    groundSpot,
    groundSpotLoading,
    aircraftFlights,
    flightsLoading,
    openAirport,
    onOpenDex,
  ]);

  // Build 3-card swipeable deck for selected Global Airport
  const airportDeckCards: SwipeDeckCard[] = useMemo(() => {
    if (!selectedAirportIcao) return [];
    const railInfo = airportDetail ? AIRPORT_BY_ICAO.get(airportDetail.icao) : undefined;
    const aptDistanceKm =
      userLocation && airportDetail
        ? haversineKm(userLocation[0], userLocation[1], airportDetail.lat, airportDetail.lon)
        : null;
    const wikiThumb = airportDetail && !airportThumbError ? safeHttpUrl(airportDetail.thumbnailUrl) : null;
    const homeUrl = safeHttpUrl(airportDetail?.homeLink);
    const wikiUrl = safeHttpUrl(airportDetail?.wikipediaLink);

    return [
      {
        id: 'profile',
        label: 'Airport',
        content: (
          <div className="flex flex-col gap-3">
            {/* Switch any global airport inline */}
            <div className="relative">
              <div className="flex items-center gap-2 rounded-2xl bg-white/90 border border-white px-3 py-2 shadow-sm">
                <Globe2 className="w-4 h-4 text-[#1F5BFF] shrink-0" />
                <input
                  type="text"
                  value={airportQuery}
                  onChange={(e) => setAirportQuery(e.target.value)}
                  placeholder="Switch airport worldwide (name, city, IATA)"
                  className="bg-transparent border-0 p-0 text-xs text-[#0F172A] placeholder:text-[#526074] focus:outline-none w-full"
                />
                {airportQuery && (
                  <button
                    type="button"
                    onClick={() => {
                      setAirportQuery('');
                      setAirportDropdown([]);
                    }}
                    className="text-[#64748B]"
                  >
                    <X className="w-3.5 h-3.5" />
                  </button>
                )}
              </div>
              {airportDropdown.length > 0 && (
                <div className="absolute inset-x-0 mt-1 z-30 glass-surface rounded-2xl p-1.5 shadow-xl max-h-52 overflow-y-auto">
                  {airportDropdown.map((apt) => (
                    <button
                      key={apt.icao}
                      type="button"
                      onClick={() => openAirport(apt, true)}
                      className="w-full px-3 py-2 rounded-xl text-left hover:bg-[#1F5BFF]/10 flex items-center justify-between gap-2"
                    >
                      <div className="min-w-0">
                        <div className="text-xs font-semibold text-[#0F172A] truncate">{apt.name}</div>
                        <div className="text-[10.5px] text-[#526074] truncate">
                          {[apt.city, apt.countryName].filter(Boolean).join(', ')}
                        </div>
                      </div>
                      <span className="font-mono text-[10.5px] font-semibold text-[#1F5BFF] shrink-0">
                        {apt.iata ? `${apt.iata} · ${apt.icao}` : apt.icao}
                      </span>
                    </button>
                  ))}
                </div>
              )}
            </div>

            {airportDetailLoading && !airportDetail ? (
              <div className="h-44 rounded-2xl bg-white/70 animate-pulse" />
            ) : airportDetail ? (
              <div className="rounded-2xl overflow-hidden bg-white/90 border border-white shadow-sm">
                <div
                  className="relative h-40 flex items-end p-4 text-white"
                  style={{
                    background:
                      airportDetail.type === 'large_airport'
                        ? 'linear-gradient(145deg, #1F5BFF, #0B1F4D)'
                        : airportDetail.type === 'medium_airport'
                          ? 'linear-gradient(145deg, #0284C7, #0B1F4D)'
                          : 'linear-gradient(145deg, #059669, #0B1F4D)',
                  }}
                >
                  {wikiThumb && (
                    <img
                      src={wikiThumb}
                      alt={airportDetail.name}
                      referrerPolicy="no-referrer"
                      onError={() => setAirportThumbError(true)}
                      className="absolute inset-0 w-full h-full object-cover"
                    />
                  )}
                  <div className="absolute inset-0 bg-gradient-to-t from-[#06112A]/92 via-[#06112A]/45 to-transparent" />
                  <div className="relative flex items-end justify-between gap-2 w-full">
                    <div className="min-w-0">
                      <div className="flex items-baseline gap-2">
                        <span className="font-display text-2xl font-extrabold">{airportDetail.iata || airportDetail.icao}</span>
                        {airportDetail.iata && <span className="font-mono text-xs text-white/75">{airportDetail.icao}</span>}
                      </div>
                      <h3 className="text-xs font-semibold text-white truncate">{airportDetail.name}</h3>
                      <p className="text-[10.5px] text-white/80 truncate">
                        {[airportDetail.city, airportDetail.countryName].filter(Boolean).join(', ')} ·{' '}
                        {airportTypeLabel(airportDetail.type)}
                      </p>
                    </div>
                    {airportWeather && (
                      <div className="text-right shrink-0">
                        <div className="font-display text-xl font-bold">{Math.round(airportWeather.temperature_2m)}°C</div>
                        <div className="text-[10px] text-white/80">{weatherCodeLabel(airportWeather.weather_code)}</div>
                      </div>
                    )}
                  </div>
                </div>

                <div className="p-3.5 flex flex-col gap-3">
                  {airportDetail.description && (
                    <p className="text-xs leading-relaxed text-[#334155]">{airportDetail.description}</p>
                  )}

                  <div className="grid grid-cols-3 gap-2 pt-2 border-t border-[#0F172A]/[0.08] text-xs">
                    <div>
                      <span className="text-[10px] text-[#64748B] block">Elevation</span>
                      <span className="font-mono font-semibold text-[#0F172A]">
                        {airportDetail.elevationFt !== null ? `${airportDetail.elevationFt.toLocaleString()} ft` : '—'}
                      </span>
                    </div>
                    <div>
                      <span className="text-[10px] text-[#64748B] block">Runway</span>
                      <span className="font-mono font-semibold text-[#0F172A]">
                        {airportDetail.longestRunwayM ? `${airportDetail.longestRunwayM.toLocaleString()} m` : '—'}
                      </span>
                    </div>
                    <div>
                      <span className="text-[10px] text-[#64748B] block">From You</span>
                      <span className="font-mono font-semibold text-[#1F5BFF]">
                        {aptDistanceKm !== null ? formatDistanceKm(aptDistanceKm) : '—'}
                      </span>
                    </div>
                  </div>

                  {airportWeather && (
                    <div className="flex items-center gap-2 text-[11px] text-[#526074] pt-2 border-t border-[#0F172A]/[0.08]">
                      <Wind className="w-3.5 h-3.5 text-[#1F5BFF] shrink-0" />
                      <span>
                        Wind {Math.round(airportWeather.wind_speed_10m)} kts {compassDirection(airportWeather.wind_direction_10m)} ·{' '}
                        {airportWeather.relative_humidity_2m}% humidity
                      </span>
                    </div>
                  )}

                  {railInfo && (
                    <div className="flex items-center gap-2 text-[11px] text-[#0F172A] pt-2 border-t border-[#0F172A]/[0.08]">
                      <TrainFront className="w-3.5 h-3.5 text-[#1F5BFF] shrink-0" />
                      <span className="font-medium truncate">{railInfo.expressRail}</span>
                      <span className="font-mono text-[#526074] ml-auto shrink-0">{railInfo.railMinutes}m</span>
                    </div>
                  )}

                  {(homeUrl || wikiUrl) && (
                    <div className="flex items-center gap-4 pt-2 border-t border-[#0F172A]/[0.08] text-xs font-medium">
                      {homeUrl && (
                        <a href={homeUrl} target="_blank" rel="noopener noreferrer" className="inline-flex items-center gap-1 text-[#1F5BFF] hover:underline">
                          <span>Official Site</span>
                          <ExternalLink className="w-3 h-3" />
                        </a>
                      )}
                      {wikiUrl && (
                        <a href={wikiUrl} target="_blank" rel="noopener noreferrer" className="inline-flex items-center gap-1 text-[#526074] hover:underline">
                          <span>Wikipedia</span>
                          <ExternalLink className="w-3 h-3" />
                        </a>
                      )}
                    </div>
                  )}
                </div>
              </div>
            ) : (
              <div className="p-4 rounded-2xl bg-white/80 text-xs text-[#526074]">
                No airport profile found for {selectedAirportIcao}.
              </div>
            )}
          </div>
        ),
      },
      {
        id: 'runways',
        label: 'Runways',
        content: (
          <div className="flex flex-col gap-3">
            {airportDetail && airportDetail.runways.length > 0 ? (
              <div className="rounded-2xl bg-white/85 border border-white p-4 shadow-sm">
                <h3 className="font-display text-sm font-bold text-[#0B1F4D] mb-2">
                  Runways ({airportDetail.runways.length})
                </h3>
                <div className="flex flex-col divide-y divide-[#0F172A]/[0.07]">
                  {airportDetail.runways.map((r, i) => (
                    <div key={`${r.leIdent}-${r.heIdent}-${i}`} className="py-2 flex items-center justify-between text-xs">
                      <span className="font-mono font-bold text-[#0B1F4D]">
                        {r.leIdent} / {r.heIdent}
                      </span>
                      <span className="font-mono text-[#526074]">
                        {r.lengthFt
                          ? `${Math.round(r.lengthFt * 0.3048).toLocaleString()} m`
                          : '—'}
                        {r.surface && r.surface !== 'Unknown' ? ` · ${r.surface}` : ''}
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            ) : (
              <div className="p-4 rounded-2xl bg-white/80 text-xs text-[#526074]">
                Runway directory unavailable for this airfield.
              </div>
            )}
          </div>
        ),
      },
      {
        id: 'flights',
        label: 'Flights',
        content: (
          <div className="flex flex-col gap-3">
            <div className="flex items-center justify-between">
              <h3 className="font-display text-sm font-semibold text-[#0F172A]">
                {airportKind === 'arrival' ? 'Recent Arrivals' : 'Recent Departures'}
              </h3>
              <div className="inline-flex p-0.5 rounded-xl bg-[#0F172A]/[0.06] border border-white/70">
                <button
                  type="button"
                  onClick={() => setAirportKind('arrival')}
                  className={`px-2.5 py-1 rounded-lg text-xs font-semibold ${
                    airportKind === 'arrival' ? 'bg-white text-[#1F5BFF] shadow-sm' : 'text-[#5B6475]'
                  }`}
                >
                  Arrivals
                </button>
                <button
                  type="button"
                  onClick={() => setAirportKind('departure')}
                  className={`px-2.5 py-1 rounded-lg text-xs font-semibold ${
                    airportKind === 'departure' ? 'bg-white text-[#1F5BFF] shadow-sm' : 'text-[#5B6475]'
                  }`}
                >
                  Departures
                </button>
              </div>
            </div>

            {airportLoading ? (
              <div className="h-32 rounded-2xl bg-white/70 animate-pulse" />
            ) : airportError ? (
              <div className="p-3 rounded-2xl bg-[#FEF3C7] text-xs text-[#78350F]">{airportError}</div>
            ) : airportFlights.length === 0 ? (
              <div className="p-4 rounded-2xl bg-white/75 text-center text-xs text-[#5B6475] flex flex-col items-center gap-1.5">
                <Clock className="w-4 h-4 text-[#1F5BFF]" />
                <span>No recent {airportKind}s logged for {selectedAirportIcao}.</span>
              </div>
            ) : (
              <div className="flex flex-col divide-y divide-[#E3E9F4] border border-white rounded-2xl overflow-hidden bg-white/85">
                {airportFlights.map((fl, idx) => (
                  <button
                    key={`${fl.icao24}-${fl.firstSeen}-${idx}`}
                    type="button"
                    onClick={() => handleSelectByIcao(fl.icao24)}
                    className="w-full px-3.5 py-2.5 text-left flex items-center justify-between gap-2 hover:bg-white transition-colors"
                  >
                    <div className="min-w-0">
                      <div className="flex items-center gap-1.5 text-xs">
                        <span className="font-semibold text-[#101828]">
                          {fl.callsign?.trim() || fl.icao24.toUpperCase()}
                        </span>
                        <span className="font-mono text-[10.5px] text-[#5B6475]">
                          {fl.estDepartureAirport || '????'} → {fl.estArrivalAirport || '????'}
                        </span>
                      </div>
                      <span className="font-mono text-[10px] text-[#5B6475]">
                        {formatShortDateTime(airportKind === 'arrival' ? fl.lastSeen : fl.firstSeen)}
                      </span>
                    </div>
                    <ArrowUpRight className="w-4 h-4 text-[#1F5BFF] shrink-0" />
                  </button>
                ))}
              </div>
            )}
          </div>
        ),
      },
    ];
  }, [
    selectedAirportIcao,
    airportDetail,
    airportDetailLoading,
    airportWeather,
    airportThumbError,
    airportQuery,
    airportDropdown,
    airportKind,
    airportFlights,
    airportLoading,
    airportError,
    userLocation,
    openAirport,
    handleSelectByIcao,
  ]);

  const hasOverlayOpen = Boolean(selectedAircraft || selectedAirportIcao);

  return (
    <div className="relative flex-1 min-h-[calc(100vh-56px)] md:min-h-screen overflow-hidden flex flex-col">
      {/* 100% Full-Screen Live Global Map */}
      <div className="absolute inset-0">
        <RadarMap
          states={filteredStates}
          selectedIcao={selectedAircraft?.icao24 ?? null}
          selectedAirportIcao={selectedAirportIcao}
          track={track}
          center={activeCenter}
          zoom={activeZoom}
          userLocation={userLocation}
          metaByIcao={metaByIcao}
          route={routeInfo}
          onSelectAircraft={selectAircraftClean}
          onSelectAirport={(apt) => openAirport(apt, false)}
          onBoundsChange={onBoundsChange}
          flyToTrigger={flyToTrigger}
        />
      </div>

      {/* Top Floating Search + Compact Apple-Glass Controls */}
      <header className="relative z-20 p-3.5 md:p-5 flex flex-col gap-2.5 pointer-events-none">
        <div className="flex items-start justify-between gap-2">
          <div ref={searchWrapRef} className="pointer-events-auto relative w-full max-w-sm">
            <form
              onSubmit={handleSearchSubmit}
              className="glass-pill flex items-center gap-2.5 rounded-full px-4 py-2.5 focus-within:ring-2 focus-within:ring-[#1F5BFF]/30 transition-all"
            >
              <Search className="w-4 h-4 text-[#526074] shrink-0" />
              <input
                type="text"
                value={searchText}
                onFocus={() => setSearchOpen(true)}
                onChange={(e) => {
                  setSearchText(e.target.value);
                  setSearchOpen(true);
                }}
                placeholder="Search flights, cities, or airports"
                aria-label="Search flights, cities, or airports"
                className="bg-transparent border-0 p-0 text-sm text-[#0F172A] placeholder:text-[#526074] focus:outline-none w-full"
              />
              {searchBusy && <RefreshCw className="w-3.5 h-3.5 text-[#1F5BFF] animate-spin shrink-0" />}
              {searchText && (
                <button
                  type="button"
                  onClick={() => {
                    setSearchText('');
                    setAirportSearchResults([]);
                    setSearchOpen(false);
                  }}
                  aria-label="Clear search"
                  className="text-[#64748B] hover:text-[#0F172A]"
                >
                  <X className="w-4 h-4" />
                </button>
              )}
            </form>

            {searchOpen && (matchingLiveAircraft.length > 0 || airportSearchResults.length > 0) && (
              <div className="mt-2 glass-surface rounded-3xl p-2 shadow-[0_20px_50px_rgba(11,31,77,0.18)] max-h-80 overflow-y-auto flex flex-col gap-1">
                {matchingLiveAircraft.map((ac) => (
                  <button
                    key={ac.icao24}
                    type="button"
                    onClick={() => {
                      selectAircraftClean(ac);
                      if (ac.latitude !== null && ac.longitude !== null) {
                        onFlyToPoint(ac.latitude, ac.longitude, 8);
                      }
                      setSearchOpen(false);
                    }}
                    className="w-full px-3 py-2 rounded-2xl text-left hover:bg-[#1F5BFF]/10 flex items-center justify-between gap-2"
                  >
                    <div className="min-w-0">
                      <div className="text-sm font-semibold text-[#0F172A] truncate">
                        {ac.callsign || ac.icao24.toUpperCase()}
                      </div>
                      <div className="text-[11px] text-[#526074] truncate">
                        {ac.origin_country} · {metersToFeet(ac.baro_altitude)?.toLocaleString() ?? 'Ground'} ft
                      </div>
                    </div>
                    <Plane className="w-4 h-4 text-[#1F5BFF] shrink-0" />
                  </button>
                ))}

                {airportSearchResults.map((apt) => (
                  <button
                    key={apt.icao}
                    type="button"
                    onClick={() => openAirport(apt, true)}
                    className="w-full px-3 py-2 rounded-2xl text-left hover:bg-[#1F5BFF]/10 flex items-center justify-between gap-2"
                  >
                    <div className="min-w-0">
                      <div className="text-sm font-semibold text-[#0F172A] truncate">{apt.name}</div>
                      <div className="text-[11px] text-[#526074] truncate">
                        {[apt.city, apt.countryName].filter(Boolean).join(', ')}
                      </div>
                    </div>
                    <span className="font-mono text-xs font-semibold text-[#1F5BFF] shrink-0">
                      {apt.iata ? `${apt.iata} · ${apt.icao}` : apt.icao}
                    </span>
                  </button>
                ))}
              </div>
            )}
          </div>

          <div className="pointer-events-auto flex items-center gap-1.5 shrink-0">
            {/* Live Livery Scanner & Notifications Button */}
            <div ref={liveryWrapRef} className="relative">
              <button
                type="button"
                onClick={() => setLiveryMenuOpen((o) => !o)}
                aria-label="Special livery radar alerts"
                className={`inline-flex items-center gap-1.5 h-10 px-3 rounded-full glass-pill text-xs font-semibold transition-colors whitespace-nowrap ${
                  liveryAlerts.length > 0 ? 'text-[#B45309]' : 'text-[#0F172A] hover:text-[#1F5BFF]'
                }`}
              >
                <Sparkles className={`w-3.5 h-3.5 ${liveryScanProgress.scanning ? 'animate-pulse text-[#D97706]' : ''}`} />
                <span className="hidden sm:inline">
                  {liveryAlerts.length > 0
                    ? `${liveryAlerts.length} Special`
                    : liveryScanProgress.scanning
                      ? 'Liveries…'
                      : 'Liveries'}
                </span>
                {liveryAlerts.length > 0 && (
                  <span className="w-2 h-2 rounded-full bg-[#F59E0B] sm:hidden" />
                )}
              </button>

              {liveryMenuOpen && (
                <div className="absolute right-0 mt-2 w-72 glass-surface rounded-3xl p-4 shadow-[0_20px_50px_rgba(11,31,77,0.18)] flex flex-col gap-3 z-40">
                  <div className="flex items-center justify-between gap-2">
                    <div>
                      <div className="text-xs font-bold text-[#0B1F4D]">Special Livery Scanner</div>
                      <div className="text-[10.5px] text-[#526074]">
                        {liveryScanProgress.scanning
                          ? 'Scanning nearby flights for special liveries…'
                          : liveryAlerts.length > 0
                            ? `${liveryAlerts.length} special liveries spotted nearby`
                            : 'Monitoring nearby flights for special liveries'}
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={onEnableNotifications}
                      aria-label={notificationsEnabled ? 'Alerts enabled' : 'Enable browser alerts'}
                      className={`inline-flex items-center gap-1 px-2.5 py-1.5 rounded-full text-[10.5px] font-semibold transition-colors ${
                        notificationsEnabled
                          ? 'bg-[#ECFDF5] text-[#059669]'
                          : 'bg-[#1F5BFF] text-white hover:bg-[#1749D1]'
                      }`}
                    >
                      {notificationsEnabled ? <Bell className="w-3 h-3" /> : <BellOff className="w-3 h-3" />}
                      <span>{notificationsEnabled ? 'On' : 'Notify'}</span>
                    </button>
                  </div>

                  {liveryAlerts.length > 0 ? (
                    <div className="flex flex-col divide-y divide-[#0F172A]/[0.07] max-h-56 overflow-y-auto rounded-2xl bg-white/80 border border-white">
                      {liveryAlerts.map((item) => (
                        <button
                          key={item.id}
                          type="button"
                          onClick={() => {
                            setLiveryMenuOpen(false);
                            void handleSelectByIcao(item.icao24);
                          }}
                          className="px-3 py-2 text-left hover:bg-[#1F5BFF]/10 flex items-center justify-between gap-2"
                        >
                          <div className="min-w-0">
                            <p className="text-xs font-bold text-[#0B1F4D] truncate">
                              {item.callsign} {item.registration ? `· ${item.registration}` : ''}
                            </p>
                            <p className="text-[10.5px] font-semibold text-[#B45309] truncate">{item.livery}</p>
                          </div>
                          <ArrowUpRight className="w-3.5 h-3.5 text-[#1F5BFF] shrink-0" />
                        </button>
                      ))}
                    </div>
                  ) : (
                    <p className="text-[11px] text-[#526074] bg-white/75 rounded-2xl p-3">
                      Scanning tail registrations &amp; carrier liveries in view. Spotted special liveries will appear here and highlight gold on the map.
                    </p>
                  )}
                </div>
              )}
            </div>

            {/* Regions & Filters */}
            <div ref={filterWrapRef} className="relative">
              <button
                type="button"
                onClick={() => setFilterMenuOpen((o) => !o)}
                aria-label="Regions and filters"
                className="inline-flex items-center gap-1.5 h-10 px-3 rounded-full glass-pill text-xs font-semibold text-[#0F172A] hover:text-[#1F5BFF]"
              >
                <SlidersHorizontal className="w-3.5 h-3.5" />
                <span className="hidden md:inline max-w-[100px] truncate">{activeRegionLabel}</span>
              </button>

              {filterMenuOpen && (
                <div className="absolute right-0 mt-2 w-64 glass-surface rounded-3xl p-4 shadow-[0_20px_50px_rgba(11,31,77,0.18)] flex flex-col gap-3 z-40">
                  <div>
                    <div className="text-[10px] font-semibold uppercase tracking-wider text-[#64748B] mb-2">
                      Traffic Filter
                    </div>
                    <div className="grid grid-cols-2 gap-1.5">
                      {(
                        [
                          ['all', 'All Traffic'],
                          ['airborne', 'Airborne'],
                          ['high', 'FL300+'],
                          ['landing', 'Landing / Apt'],
                          ['ground', 'Parked / Taxi'],
                        ] as [AircraftFilter, string][]
                      ).map(([k, label]) => (
                        <button
                          key={k}
                          type="button"
                          onClick={() => setFilter(k)}
                          className={`px-3 py-1.5 rounded-xl text-xs font-medium text-left transition-colors ${
                            filter === k
                              ? 'bg-[#0B1F4D] text-white'
                              : 'bg-[#0F172A]/[0.05] text-[#0F172A] hover:bg-[#0F172A]/[0.1]'
                          }`}
                        >
                          {label}
                        </button>
                      ))}
                    </div>
                  </div>

                  <div className="border-t border-[#0F172A]/10 pt-3">
                    <div className="text-[10px] font-semibold uppercase tracking-wider text-[#64748B] mb-2">
                      Jump to Region
                    </div>
                    <div className="flex flex-col gap-1 max-h-48 overflow-y-auto">
                      {RADAR_REGIONS.map((region) => (
                        <button
                          key={region.id}
                          type="button"
                          onClick={() => {
                            onRegionChange(region.id);
                            setFilterMenuOpen(false);
                          }}
                          className={`px-3 py-1.5 rounded-xl text-xs font-medium text-left transition-colors ${
                            activeRegionId === region.id
                              ? 'bg-[#1F5BFF] text-white'
                              : 'text-[#0F172A] hover:bg-[#0F172A]/[0.06]'
                          }`}
                        >
                          {region.label}
                        </button>
                      ))}
                    </div>
                  </div>

                  <div className="border-t border-[#0F172A]/10 pt-2.5 flex items-center justify-between text-[11px] text-[#526074]">
                    <span>{filteredStates.length} live flights</span>
                    <span className="font-mono tabular-nums">
                      {lastUpdated ? formatRelativeSeconds(lastUpdated) : 'Syncing'}
                    </span>
                  </div>
                </div>
              )}
            </div>

            <button
              type="button"
              onClick={onRefresh}
              disabled={loading}
              aria-label="Refresh live radar"
              className="inline-flex items-center justify-center w-10 h-10 rounded-full glass-pill text-[#0F172A] hover:text-[#1F5BFF] disabled:opacity-60"
            >
              <RefreshCw className={`w-4 h-4 ${loading ? 'animate-spin text-[#1F5BFF]' : ''}`} />
            </button>

            <button
              type="button"
              onClick={() => setSkyArOpen(true)}
              aria-label="Open Sky AR flight spotter"
              className="inline-flex items-center gap-1.5 h-10 px-3 rounded-full bg-[#0B1F4D] hover:bg-[#1F5BFF] text-white text-xs font-semibold transition-colors whitespace-nowrap shadow-sm"
            >
              <Camera className="w-3.5 h-3.5" />
              <span className="hidden sm:inline">Sky AR</span>
            </button>

            <button
              type="button"
              onClick={onLocateMe}
              disabled={locating}
              aria-label="Detect my GPS location and altitude"
              title={
                userLocationInfo
                  ? `${userLocationInfo.label}${userAltitudeM !== null ? ` · Alt ${userAltitudeM}m` : ''}`
                  : 'Allow GPS location & altitude'
              }
              className={`inline-flex items-center gap-1.5 h-10 px-3 rounded-full glass-pill text-xs font-semibold transition-colors whitespace-nowrap ${
                locationPermission === 'granted'
                  ? 'text-[#059669]'
                  : userLocation
                    ? 'text-[#1F5BFF]'
                    : 'text-[#0F172A] hover:text-[#1F5BFF]'
              }`}
            >
              <Crosshair className={`w-4 h-4 ${locating ? 'animate-spin' : ''}`} />
              <span className="hidden sm:inline max-w-[145px] truncate">
                {locating
                  ? 'Locating…'
                  : userLocationInfo?.city
                    ? `${userLocationInfo.city}${userAltitudeM !== null ? ` · ${userAltitudeM}m` : ''}`
                    : locationPermission === 'denied'
                      ? 'Enable GPS'
                      : userLocationInfo?.label || 'Locate'}
              </span>
            </button>
          </div>
        </div>

        {/* Live Special Livery Notification Toast */}
        {activeLiveryToast && (
          <div className="pointer-events-auto self-start glass-dark text-white rounded-2xl px-3.5 py-2.5 flex items-center gap-3 shadow-lg max-w-md border border-[#F59E0B]/40">
            <Sparkles className="w-4 h-4 text-[#FBBF24] shrink-0" />
            <div className="min-w-0">
              <p className="text-xs font-bold truncate">
                Special Livery Spotted: {activeLiveryToast.callsign}
                {activeLiveryToast.registration ? ` · ${activeLiveryToast.registration}` : ''}
              </p>
              <p className="text-[11px] text-[#FDE68A] truncate">{activeLiveryToast.livery}</p>
            </div>
            <button
              type="button"
              onClick={() => {
                void handleSelectByIcao(activeLiveryToast.icao24);
                onDismissLiveryToast();
              }}
              className="px-2.5 py-1 rounded-full bg-[#F59E0B] text-[#0B1F4D] text-[11px] font-bold shrink-0"
            >
              Inspect
            </button>
            <button
              type="button"
              onClick={onDismissLiveryToast}
              aria-label="Dismiss livery alert"
              className="text-white/70 hover:text-white"
            >
              <X className="w-3.5 h-3.5" />
            </button>
          </div>
        )}

        {(error || searchNotice) && (
          <div className="pointer-events-auto glass-pill flex items-center gap-2 max-w-md border-[#B45309]/40 rounded-2xl px-3.5 py-2 text-xs text-[#78350F]">
            <AlertCircle className="w-4 h-4 shrink-0 text-[#B45309]" />
            <span>{error || searchNotice}</span>
          </div>
        )}
      </header>

      {/* Bottom Floating Spot Flyover Overhead Tracker (Visible when no card deck is open) */}
      {!hasOverlayOpen && (
        <div className="relative z-10 mt-auto p-3.5 md:p-5 flex items-end justify-between gap-3 pointer-events-none">
          {activeFlyover ? (
            <article className="pointer-events-auto glass-dark text-white rounded-3xl p-3.5 md:p-4 flex flex-col gap-2.5 max-w-xl w-full sm:w-auto">
              <div className="flex items-center justify-between gap-3 text-[10.5px]">
                <div className="flex items-center gap-2 min-w-0">
                  <span
                    className={`w-2 h-2 rounded-full shrink-0 ${
                      activeFlyover.metrics.isOverhead
                        ? 'bg-[#38BDF8] animate-pulse'
                        : activeFlyover.metrics.isApproaching
                          ? 'bg-[#34D399]'
                          : 'bg-white/60'
                    }`}
                  />
                  <span className="font-bold uppercase tracking-wider text-[#7DD3FC] truncate">
                    {activeFlyover.metrics.isOverhead
                      ? 'Flying Overhead'
                      : activeFlyover.metrics.isApproaching
                        ? 'Approaching You'
                        : userLocation
                          ? 'Spot Flyover'
                          : 'Closest in View'}
                  </span>
                  {userAltitudeM !== null && (
                    <span className="font-mono text-white/70 shrink-0">
                      · Your Alt {userAltitudeM}m
                    </span>
                  )}
                </div>

                {locationPermission !== 'granted' && (
                  <button
                    type="button"
                    onClick={onLocateMe}
                    className="text-[#7DD3FC] hover:text-white font-semibold underline shrink-0"
                  >
                    Allow GPS
                  </button>
                )}
              </div>

              <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                <div className="flex items-center gap-3 min-w-0">
                  <div className="w-11 h-11 rounded-2xl bg-gradient-to-br from-[#28A7E1] to-[#1F5BFF] flex flex-col items-center justify-center text-white shrink-0 shadow-[0_6px_18px_rgba(31,91,255,0.4)]">
                    <Compass className="w-4 h-4 mb-0.5" />
                    <span className="font-mono text-[10px] font-bold leading-none">
                      {activeFlyover.metrics.elevationDeg}°
                    </span>
                  </div>
                  <div className="min-w-0">
                    <h2 className="font-display text-sm md:text-[15px] font-semibold text-white truncate">
                      {activeFlyover.ac.callsign || activeFlyover.ac.icao24.toUpperCase()} ·{' '}
                      {metaByIcao.get(activeFlyover.ac.icao24)?.typeCode ||
                        activeFlyover.ac.typeCode ||
                        activeFlyover.ac.origin_country}
                    </h2>
                    <p className="font-mono text-[11px] text-white/85 truncate">
                      Look {activeFlyover.metrics.elevationDeg}° up {compassDirection(activeFlyover.metrics.bearingDeg)} (
                      {Math.round(activeFlyover.metrics.bearingDeg)}°) ·{' '}
                      {formatDistanceKm(activeFlyover.metrics.slantKm)} slant
                    </p>
                    <p className="font-mono text-[10.5px] text-[#7DD3FC] truncate">
                      +{metersToFeet(activeFlyover.metrics.altAboveUserM)?.toLocaleString() ?? 0} ft above you ·{' '}
                      {msToKnots(activeFlyover.ac.velocity) ?? '—'} kts
                    </p>
                  </div>
                </div>

                <div className="flex items-center gap-1.5 shrink-0">
                  {flyoverCandidates.length > 1 && (
                    <button
                      type="button"
                      onClick={() => setFlyoverIdx((i) => (i + 1) % flyoverCandidates.length)}
                      title="Next overhead aircraft"
                      className="inline-flex items-center gap-1 px-2.5 py-2 rounded-full bg-white/12 hover:bg-white/22 text-white text-xs font-semibold transition-colors"
                    >
                      <span>Next</span>
                      <ChevronRight className="w-3.5 h-3.5" />
                    </button>
                  )}
                  <button
                    type="button"
                    onClick={() => setSkyArOpen(true)}
                    className="inline-flex items-center gap-1 px-3 py-2 rounded-full bg-white/16 hover:bg-white/26 text-white text-xs font-semibold whitespace-nowrap transition-colors"
                  >
                    <Camera className="w-3.5 h-3.5" />
                    <span>Sky AR</span>
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      const ac = activeFlyover.ac;
                      selectAircraftClean(ac);
                      if (ac.latitude !== null && ac.longitude !== null) {
                        onFlyToPoint(ac.latitude, ac.longitude, 9);
                      }
                    }}
                    className="px-3.5 py-2 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-xs font-semibold whitespace-nowrap transition-colors"
                  >
                    Spot
                  </button>
                </div>
              </div>
            </article>
          ) : (
            <div className="pointer-events-auto glass-dark text-white rounded-full px-4 py-2 text-xs flex items-center gap-2">
              <MapPin className="w-3.5 h-3.5 text-[#38BDF8]" />
              <span>{filteredStates.length} live aircraft in view · Tap any aircraft or airport</span>
            </div>
          )}
        </div>
      )}

      {/* Floating Overlay Swipeable Card Deck for Selected Aircraft */}
      {selectedAircraft && (
        <SwipeCardDeck
          cards={aircraftDeckCards}
          resetKey={`ac:${selectedAircraft.icao24}`}
          onClose={() => onSelectAircraft(null)}
        />
      )}

      {/* Floating Overlay Swipeable Card Deck for Selected Airport */}
      {!selectedAircraft && selectedAirportIcao && (
        <SwipeCardDeck
          cards={airportDeckCards}
          resetKey={`apt:${selectedAirportIcao}`}
          onClose={() => setSelectedAirportIcao(null)}
        />
      )}

      {/* Live Camera Sky AR Spotter */}
      <SkyArModal
        open={skyArOpen}
        onClose={() => setSkyArOpen(false)}
        states={states}
        metaByIcao={metaByIcao}
        userLocation={userLocation}
        userLocationInfo={userLocationInfo}
        userAltitudeM={userAltitudeM}
        activeCenter={activeCenter}
        onLocateMe={onLocateMe}
        onSelectAircraft={(ac) => {
          selectAircraftClean(ac);
          if (ac.latitude !== null && ac.longitude !== null) {
            onFlyToPoint(ac.latitude, ac.longitude, 9);
          }
        }}
      />
    </div>
  );
}
