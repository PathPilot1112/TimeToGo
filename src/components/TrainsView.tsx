import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import L from 'leaflet';
import {
  AlertCircle,
  Calendar,
  CheckCircle2,
  ExternalLink,
  List,
  MapPin,
  Navigation,
  RefreshCw,
  Search,
  TrainFront,
  X,
} from 'lucide-react';
import { INDIA_METROS, type IndiaMetroSystem } from '../data/dexCatalog';
import {
  ACTIVE_TRUNK_TRAINS,
  formatDelayShort,
  lookupRailStation,
  trainDelayColor,
  trainStatusLabel,
} from '../data/railStations';
import {
  LokoBlockedError,
  extractRunningTrains,
  fetchOsmStations,
  fetchWikimediaPhoto,
  getIstDateIso,
  lokoLiveStatusWithStops,
  lokoSearchRoute,
  lokoSearchStation,
  lokoSearchTrain,
  lokoStationBoardFull,
  resolveTrainPosition,
  type LiveExtractedTrain,
  type LokoBoardEntry,
  type LokoLiveStatusParsed,
  type LokoStationHit,
  type LokoTrainHit,
  type OsmStation,
  type WikimediaPhoto,
} from '../lib/openskyApi';
import { SwipeCardDeck, type SwipeDeckCard } from './SwipeCardDeck';
import { SeatingPlanModal } from './SeatingPlanModal';

type DrawerMode = null | 'board' | 'metros' | 'search';
type TrainMapStyle = 'street' | 'satellite';

function attachTrainBaseLayers(map: L.Map, style: TrainMapStyle): L.Layer[] {
  if (style === 'satellite') {
    const img = L.tileLayer(
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
      { attribution: 'Tiles &copy; Esri', maxZoom: 18 }
    ).addTo(map);
    const lbl = L.tileLayer(
      'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
      { maxZoom: 18, opacity: 0.9 }
    ).addTo(map);
    return [img, lbl];
  }
  const osm = L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
    attribution: '&copy; OpenStreetMap contributors',
    maxZoom: 19,
  }).addTo(map);
  return [osm];
}

function buildTrainIconSvg(color: string, size: number, selected: boolean): string {
  const ring = selected
    ? `<circle cx="20" cy="20" r="18" fill="${color}26" stroke="${color}" stroke-width="2" />`
    : `<circle cx="20" cy="20" r="14" fill="#FFFFFFF0" stroke="${color}" stroke-width="2" />`;
  return `<div style="width:${size}px;height:${size}px;display:flex;align-items:center;justify-content:center;filter:drop-shadow(0 3px 6px rgba(11,31,77,0.28));">
    <svg viewBox="0 0 40 40" width="${size}" height="${size}" xmlns="http://www.w3.org/2000/svg">
      ${ring}
      <g transform="translate(11, 8)">
        <rect x="2" y="1" width="14" height="17" rx="4.5" fill="${color}"/>
        <rect x="4.3" y="4.2" width="9.4" height="5.3" rx="1.6" fill="#FFFFFF" opacity="0.92"/>
        <line x1="6" y1="0" x2="12" y2="0" stroke="${color}" stroke-width="1.6" stroke-linecap="round"/>
        <circle cx="5.8" cy="14" r="1.4" fill="#FFFFFF"/>
        <circle cx="12.2" cy="14" r="1.4" fill="#FFFFFF"/>
        <path d="M4.5 18 L2.5 22 M13.5 18 L15.5 22 M2 21.5 L16 21.5" stroke="${color}" stroke-width="1.8" stroke-linecap="round"/>
      </g>
    </svg>
  </div>`;
}

function parseBoardDelayMin(delay?: string): number | null {
  if (!delay) return null;
  const lower = delay.toLowerCase();
  if (lower.includes('on time') || lower.includes('rt')) return 0;
  const hMatch = lower.match(/(\d+)\s*h/);
  const mMatch = lower.match(/(\d+)\s*m/);
  if (hMatch || mMatch) {
    return (hMatch ? Number(hMatch[1]) * 60 : 0) + (mMatch ? Number(mMatch[1]) : 0);
  }
  const nMatch = lower.match(/(\d+)/);
  return nMatch ? Number(nMatch[1]) : null;
}

interface MapTrainPin {
  id: string;
  number: string;
  name: string;
  lat: number;
  lon: number;
  color: string;
  subtitle: string;
  isSelected: boolean;
}

function TrainRadarMap({
  metro,
  viewMode,
  stations,
  selectedTrain,
  trainPins,
  onSelectTrainNumber,
}: {
  metro: IndiaMetroSystem | null;
  viewMode: 'india' | 'metro';
  stations: OsmStation[];
  selectedTrain: LokoLiveStatusParsed | null;
  trainPins: MapTrainPin[];
  onSelectTrainNumber: (num: string) => void;
}) {
  const [mapStyle, setMapStyle] = useState<TrainMapStyle>('street');
  const containerRef = useRef<HTMLDivElement | null>(null);
  const mapRef = useRef<L.Map | null>(null);
  const baseLayersRef = useRef<L.Layer[]>([]);
  const stationLayerRef = useRef<L.LayerGroup | null>(null);
  const routeLayerRef = useRef<L.LayerGroup | null>(null);
  const trainLayerRef = useRef<L.LayerGroup | null>(null);
  const lastFocusRef = useRef<string>('');
  const onSelectRef = useRef(onSelectTrainNumber);
  onSelectRef.current = onSelectTrainNumber;

  useEffect(() => {
    if (!containerRef.current || mapRef.current) return;
    const map = L.map(containerRef.current, {
      center: [22.4, 79.0],
      zoom: 5,
      zoomControl: false,
      preferCanvas: true,
    });
    L.control.zoom({ position: 'bottomright' }).addTo(map);
    baseLayersRef.current = attachTrainBaseLayers(map, 'street');

    stationLayerRef.current = L.layerGroup().addTo(map);
    routeLayerRef.current = L.layerGroup().addTo(map);
    trainLayerRef.current = L.layerGroup().addTo(map);
    mapRef.current = map;
    requestAnimationFrame(() => map.invalidateSize());
    return () => {
      map.remove();
      mapRef.current = null;
    };
  }, []);

  useEffect(() => {
    const map = mapRef.current;
    if (!map) return;
    for (const layer of baseLayersRef.current) {
      map.removeLayer(layer);
    }
    baseLayersRef.current = attachTrainBaseLayers(map, mapStyle);
    for (const layer of baseLayersRef.current) {
      if ('bringToBack' in layer && typeof (layer as L.TileLayer).bringToBack === 'function') {
        (layer as L.TileLayer).bringToBack();
      }
    }
  }, [mapStyle]);

  // Draw OSM stations
  useEffect(() => {
    const layer = stationLayerRef.current;
    if (!layer) return;
    layer.clearLayers();
    for (const s of stations) {
      const isMetro = s.kind === 'metro';
      L.circleMarker([s.lat, s.lon], {
        radius: isMetro ? 4.5 : 4,
        fillColor: isMetro ? '#1F5BFF' : '#0B1F4D',
        fillOpacity: 0.78,
        color: '#FFFFFF',
        weight: 1.2,
      })
        .bindTooltip(
          `${s.name} · ${isMetro ? 'Metro' : 'Railway'}${s.operator ? ` (${s.operator})` : ''}`,
          { direction: 'top', offset: [0, -6] }
        )
        .addTo(layer);
    }
  }, [stations]);

  // Draw running train icons + selected route polyline
  useEffect(() => {
    const map = mapRef.current;
    const routeLayer = routeLayerRef.current;
    const trainLayer = trainLayerRef.current;
    if (!map || !routeLayer || !trainLayer) return;

    routeLayer.clearLayers();
    trainLayer.clearLayers();

    for (const pin of trainPins) {
      const icon = L.divIcon({
        className: 'timetogo-train-marker',
        html: buildTrainIconSvg(pin.color, pin.isSelected ? 46 : 34, pin.isSelected),
        iconSize: [pin.isSelected ? 46 : 34, pin.isSelected ? 46 : 34],
        iconAnchor: [pin.isSelected ? 23 : 17, pin.isSelected ? 23 : 17],
      });
      const marker = L.marker([pin.lat, pin.lon], {
        icon,
        zIndexOffset: pin.isSelected ? 900 : 350,
      });
      marker.bindTooltip(`<strong>${pin.number} · ${pin.name}</strong><br/>${pin.subtitle}`, {
        direction: 'top',
        offset: [0, -16],
      });
      marker.on('click', () => onSelectRef.current(pin.number));
      marker.addTo(trainLayer);
    }

    if (selectedTrain) {
      const resolvedStops: Array<{ lat: number; lon: number; label: string; passed: boolean; isCurrent: boolean }> = [];
      for (const st of selectedTrain.stops) {
        const fallback = lookupRailStation(st.code);
        const lat = st.lat ?? fallback?.lat ?? null;
        const lon = st.lon ?? fallback?.lon ?? null;
        if (lat !== null && lon !== null) {
          resolvedStops.push({
            lat,
            lon,
            label: `${st.code || ''} ${st.name}`.trim(),
            passed: st.passed,
            isCurrent: st.isCurrent,
          });
        }
      }

      const originPt = lookupRailStation(selectedTrain.originCode);
      const destPt = lookupRailStation(selectedTrain.destCode);
      if (resolvedStops.length < 2 && originPt && destPt) {
        resolvedStops.push(
          { lat: originPt.lat, lon: originPt.lon, label: originPt.name, passed: true, isCurrent: false },
          { lat: destPt.lat, lon: destPt.lon, label: destPt.name, passed: false, isCurrent: false }
        );
      }

      if (resolvedStops.length >= 2) {
        const curIdx = resolvedStops.findIndex((p) => p.isCurrent);
        const splitAt = curIdx >= 0 ? curIdx : 0;
        if (splitAt > 0) {
          L.polyline(
            resolvedStops.slice(0, splitAt + 1).map((p) => [p.lat, p.lon] as [number, number]),
            { color: '#1F5BFF', weight: 4, opacity: 0.9 }
          ).addTo(routeLayer);
        }
        L.polyline(
          resolvedStops.slice(splitAt).map((p) => [p.lat, p.lon] as [number, number]),
          { color: '#0284C7', weight: 3, dashArray: '6 6', opacity: 0.8 }
        ).addTo(routeLayer);

        for (const p of resolvedStops) {
          L.circleMarker([p.lat, p.lon], {
            radius: p.isCurrent ? 6 : 4,
            fillColor: p.isCurrent ? '#1F5BFF' : p.passed ? '#64748B' : '#FFFFFF',
            fillOpacity: 1,
            color: p.isCurrent ? '#FFFFFF' : '#0B1F4D',
            weight: p.isCurrent ? 2 : 1.5,
          })
            .bindTooltip(p.label, { direction: 'top', offset: [0, -6] })
            .addTo(routeLayer);
        }
      }

      const pos = resolveTrainPosition(selectedTrain);
      if (pos) {
        const color = trainDelayColor(selectedTrain.delayMin, selectedTrain.runningStatus);
        const icon = L.divIcon({
          className: 'timetogo-train-marker',
          html: buildTrainIconSvg(color, 46, true),
          iconSize: [46, 46],
          iconAnchor: [23, 23],
        });
        const label = selectedTrain.currentStationName || selectedTrain.currentStationCode || 'Current location';
        const marker = L.marker([pos.lat, pos.lon], { icon, zIndexOffset: 1000 });
        marker.bindTooltip(
          `<strong>${selectedTrain.trainNumber} · ${selectedTrain.trainName}</strong><br/>${label} · ${formatDelayShort(selectedTrain.delayMin)}`,
          { direction: 'top', offset: [0, -22] }
        );
        marker.addTo(trainLayer);

        const focusKey = `train:${selectedTrain.trainNumber}:${selectedTrain.journeyDate}`;
        if (lastFocusRef.current !== focusKey) {
          lastFocusRef.current = focusKey;
          if (resolvedStops.length >= 2) {
            const bounds = L.latLngBounds(resolvedStops.map((p) => [p.lat, p.lon] as [number, number]));
            map.fitBounds(bounds.pad(0.28), { maxZoom: 10, duration: 0.7 });
          } else {
            map.flyTo([pos.lat, pos.lon], 9, { duration: 0.7 });
          }
        }
      }
    } else if (viewMode === 'metro' && metro) {
      const focusKey = `metro:${metro.id}`;
      if (lastFocusRef.current !== focusKey) {
        lastFocusRef.current = focusKey;
        map.flyTo(metro.center, 11.5, { duration: 0.7 });
      }
    } else {
      const focusKey = 'india-all';
      if (lastFocusRef.current !== focusKey) {
        lastFocusRef.current = focusKey;
        map.flyTo([22.4, 79.0], 5, { duration: 0.7 });
      }
    }
  }, [selectedTrain, trainPins, metro, viewMode]);

  return (
    <div className="relative w-full h-full min-h-[420px]">
      <div
        ref={containerRef}
        className="w-full h-full min-h-[420px]"
        aria-label="Live trains and Indian railway station map"
      />
      <div className="glass-pill absolute bottom-20 right-3 z-[400] flex flex-col p-1 rounded-2xl gap-0.5">
        {(['street', 'satellite'] as TrainMapStyle[]).map((style) => (
          <button
            key={style}
            type="button"
            onClick={() => setMapStyle(style)}
            className={`px-2.5 py-1 rounded-xl text-[10px] font-semibold capitalize transition-all ${
              mapStyle === style
                ? 'bg-[#1F5BFF] text-white shadow-sm'
                : 'text-[#526074] hover:text-[#0F172A]'
            }`}
          >
            {style}
          </button>
        ))}
      </div>
    </div>
  );
}

export function TrainsView() {
  const [viewMode, setViewMode] = useState<'india' | 'metro'>('india');
  const [activeMetroId, setActiveMetroId] = useState<string>(INDIA_METROS[0].id);
  const activeMetro = INDIA_METROS.find((m) => m.id === activeMetroId) ?? INDIA_METROS[0];
  const [drawerMode, setDrawerMode] = useState<DrawerMode>(null);

  // OSM Overpass stations + Wikimedia photos
  const [stations, setStations] = useState<OsmStation[]>([]);
  const [metroPhoto, setMetroPhoto] = useState<WikimediaPhoto | null>(null);
  const [trainPhoto, setTrainPhoto] = useState<WikimediaPhoto | null>(null);
  const [photoBroken, setPhotoBroken] = useState(false);

  // Loko live Indian Railways state (direct browser calls — no proxy/key)
  const [lokoQuery, setLokoQuery] = useState('');
  const [journeyDaysAgo, setJourneyDaysAgo] = useState<0 | 1 | 2>(0);
  const [fromCode, setFromCode] = useState('NDLS');
  const [toCode, setToCode] = useState('MMCT');
  const [stationCode, setStationCode] = useState('NDLS');
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState<string | null>(null);
  const [blockedUrl, setBlockedUrl] = useState<string | null>(null);
  const [trainHits, setTrainHits] = useState<LokoTrainHit[]>([]);
  const [stationHits, setStationHits] = useState<LokoStationHit[]>([]);
  const [routeHits, setRouteHits] = useState<LokoTrainHit[]>([]);
  const [board, setBoard] = useState<LokoBoardEntry[]>([]);
  const [boardAnchor, setBoardAnchor] = useState<{ lat: number; lon: number } | null>(null);

  // Live extracted pan-India trains + active selection (null by default = clean map!)
  const [extractedTrains, setExtractedTrains] = useState<Map<string, LiveExtractedTrain>>(() => new Map());
  const [networkRunningCount, setNetworkRunningCount] = useState<number>(0);
  const [scanProgress, setScanProgress] = useState<{ checked: number; total: number; scanning: boolean }>({
    checked: 0,
    total: ACTIVE_TRUNK_TRAINS.length,
    scanning: false,
  });
  const [selectedTrain, setSelectedTrain] = useState<LokoLiveStatusParsed | null>(null);
  const [showTrainSeating, setShowTrainSeating] = useState(false);
  const scanAbortRef = useRef<AbortController | null>(null);

  const handleLokoError = useCallback((err: unknown, fallback: string) => {
    if (err instanceof LokoBlockedError) {
      setNotice(err.message);
      setBlockedUrl(err.unblockUrl);
    } else {
      setNotice(err instanceof Error ? err.message : fallback);
      setBlockedUrl(null);
    }
  }, []);

  // Load OSM stations only when viewing a metro city
  useEffect(() => {
    if (viewMode !== 'metro') {
      setStations([]);
      return;
    }
    let cancelled = false;
    fetchOsmStations(activeMetro.cityKey)
      .then((list) => {
        if (!cancelled) setStations(list);
      })
      .catch(() => {
        if (!cancelled) setStations([]);
      });

    fetchWikimediaPhoto(activeMetro.wikiQuery).then((p) => {
      if (!cancelled) setMetroPhoto(p);
    });

    return () => {
      cancelled = true;
    };
  }, [viewMode, activeMetro.cityKey, activeMetro.wikiQuery]);

  // Load Wikimedia photo for the currently selected train
  useEffect(() => {
    if (!selectedTrain) {
      setTrainPhoto(null);
      return;
    }
    let cancelled = false;
    setPhotoBroken(false);
    const cleanName = selectedTrain.trainName
      .replace(/\b(express|exp|sf|superfast|special|spl|mail)\b/gi, '')
      .trim();
    const query = cleanName.length >= 4 ? `${cleanName} Indian Railways train` : 'Vande Bharat Express train';
    fetchWikimediaPhoto(query).then((p) => {
      if (!cancelled) setTrainPhoto(p);
    });
    return () => {
      cancelled = true;
    };
  }, [selectedTrain?.trainNumber, selectedTrain?.trainName]);

  const runLiveTrainScan = useCallback(async (extraNumbers: string[] = []) => {
    scanAbortRef.current?.abort();
    const ctrl = new AbortController();
    scanAbortRef.current = ctrl;

    const seeds = Array.from(new Set([...extraNumbers, ...ACTIVE_TRUNK_TRAINS]));
    setScanProgress({ checked: 0, total: seeds.length, scanning: true });
    setBlockedUrl(null);

    const { trains, blockedError, totalNetworkRunning } = await extractRunningTrains({
      trainNumbers: seeds,
      signal: ctrl.signal,
      onTrainFound: (item) => {
        setExtractedTrains((prev) => {
          const next = new Map(prev);
          next.set(item.status.trainNumber, item);
          return next;
        });
      },
      onProgress: (checked, total) => {
        setScanProgress({ checked, total, scanning: checked < total });
      },
    });

    if (trains.length > 0) {
      setExtractedTrains((prev) => {
        const next = new Map(prev);
        for (const item of trains) {
          const existing = next.get(item.status.trainNumber);
          // Preserve already-fetched full stops if the user tapped this train before
          if (existing && existing.status.stops.length > 0 && item.status.stops.length === 0) {
            next.set(item.status.trainNumber, {
              ...item,
              status: { ...existing.status, currentLat: item.lat, currentLon: item.lon, delayMin: item.status.delayMin ?? existing.status.delayMin },
            });
          } else {
            next.set(item.status.trainNumber, item);
          }
        }
        return next;
      });
    }
    if (totalNetworkRunning && totalNetworkRunning > 0) {
      setNetworkRunningCount(totalNetworkRunning);
    }

    if (blockedError) {
      setNotice(blockedError.message);
      setBlockedUrl(blockedError.unblockUrl);
    } else if (trains.length === 0 && !ctrl.signal.aborted) {
      setNotice('No live running trains responded from Loko right now.');
    }
    setScanProgress((prev) => ({ ...prev, scanning: false }));
  }, []);

  // Extract live running trains across India + NDLS board on first load
  useEffect(() => {
    void runLiveTrainScan();
    lokoStationBoardFull('NDLS', 16)
      .then((res) => {
        setBoard(res.trains);
        if (res.stationLat != null && res.stationLon != null) {
          setBoardAnchor({ lat: res.stationLat, lon: res.stationLon });
        }
      })
      .catch((err) => {
        handleLokoError(err, 'Station board unavailable.');
      });

    return () => {
      scanAbortRef.current?.abort();
    };
  }, [runLiveTrainScan, handleLokoError]);

  const handleCheckTrain = useCallback(
    async (num: string, daysAgoOverride?: number) => {
      const clean = num.trim();
      if (!clean) return;
      const existing = extractedTrains.get(clean);
      const effectiveDaysAgo = daysAgoOverride ?? existing?.dayOffset;

      if (existing && daysAgoOverride === undefined) {
        setSelectedTrain(existing.status);
        setDrawerMode(null);
        if (existing.dayOffset !== undefined && existing.dayOffset <= 2) {
          setJourneyDaysAgo(existing.dayOffset as 0 | 1 | 2);
        }
      }

      setBusy(true);
      setNotice(null);
      setBlockedUrl(null);
      setLokoQuery(clean);
      try {
        const parsed = await lokoLiveStatusWithStops(clean, effectiveDaysAgo);
        setSelectedTrain(parsed);
        setDrawerMode(null);

        // Sync selected day chip with the resolved start_date when auto-detected
        if (daysAgoOverride === undefined) {
          const todayIso = getIstDateIso(0);
          const yIso = getIstDateIso(1);
          const twoIso = getIstDateIso(2);
          const pDate = parsed.journeyDate;
          if (pDate === todayIso || pDate === todayIso.split('-').reverse().join('-')) setJourneyDaysAgo(0);
          else if (pDate === yIso || pDate === yIso.split('-').reverse().join('-')) setJourneyDaysAgo(1);
          else if (pDate === twoIso || pDate === twoIso.split('-').reverse().join('-')) setJourneyDaysAgo(2);
        }

        const coords = resolveTrainPosition(parsed) || (existing ? { lat: existing.lat, lon: existing.lon } : null);
        if (coords) {
          setExtractedTrains((prev) => {
            const next = new Map(prev);
            next.set(parsed.trainNumber, { status: parsed, lat: coords.lat, lon: coords.lon, dayOffset: existing?.dayOffset });
            return next;
          });
        }
      } catch (err) {
        handleLokoError(err, 'Live running status unavailable.');
      } finally {
        setBusy(false);
      }
    },
    [extractedTrains, handleLokoError]
  );

  const handleTrainSearch = async (e: React.FormEvent) => {
    e.preventDefault();
    const q = lokoQuery.trim();
    if (!q) return;
    if (/^\d{4,5}$/.test(q)) {
      await handleCheckTrain(q);
      return;
    }
    setBusy(true);
    setNotice(null);
    setBlockedUrl(null);
    setDrawerMode('search');
    try {
      const [tHits, sHits] = await Promise.allSettled([lokoSearchTrain(q), lokoSearchStation(q)]);
      if (tHits.status === 'rejected' && tHits.reason instanceof LokoBlockedError) {
        handleLokoError(tHits.reason, 'Loko search blocked.');
      }
      setTrainHits(tHits.status === 'fulfilled' ? tHits.value.slice(0, 12) : []);
      setStationHits(sHits.status === 'fulfilled' ? sHits.value.slice(0, 8) : []);
      if (
        (tHits.status === 'rejected' || tHits.value.length === 0) &&
        (sHits.status === 'rejected' || sHits.value.length === 0)
      ) {
        setNotice('No matching trains or stations returned by Loko.');
      }
    } finally {
      setBusy(false);
    }
  };

  const handleBoardLoad = async (code = stationCode) => {
    const clean = code.trim().toUpperCase();
    if (!clean) return;
    setStationCode(clean);
    setBusy(true);
    setNotice(null);
    setBlockedUrl(null);
    try {
      const res = await lokoStationBoardFull(clean, 16);
      setBoard(res.trains);
      if (res.stationLat != null && res.stationLon != null) {
        setBoardAnchor({ lat: res.stationLat, lon: res.stationLon });
      } else {
        setBoardAnchor(null);
      }
      if (res.trains.length === 0) setNotice(`No upcoming departures returned for ${clean}.`);
    } catch (err) {
      setBoard([]);
      handleLokoError(err, 'Station board unavailable.');
    } finally {
      setBusy(false);
    }
  };

  const handleRouteSearch = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!fromCode.trim() || !toCode.trim()) return;
    setBusy(true);
    setNotice(null);
    setBlockedUrl(null);
    try {
      const list = await lokoSearchRoute(fromCode, toCode);
      setRouteHits(list.slice(0, 12));
      if (list.length === 0) {
        setNotice(`No trains returned between ${fromCode.toUpperCase()} and ${toCode.toUpperCase()}.`);
      }
    } catch (err) {
      setRouteHits([]);
      handleLokoError(err, 'Route search unavailable.');
    } finally {
      setBusy(false);
    }
  };

  // Merge extracted live running trains + station board ring fallback pins
  const trainPins = useMemo<MapTrainPin[]>(() => {
    const pins: MapTrainPin[] = [];
    const plottedNumbers = new Set<string>();

    for (const item of extractedTrains.values()) {
      const t = item.status;
      plottedNumbers.add(t.trainNumber);
      pins.push({
        id: `live-${t.trainNumber}`,
        number: t.trainNumber,
        name: t.trainName,
        lat: item.lat,
        lon: item.lon,
        color: trainDelayColor(t.delayMin, t.runningStatus),
        subtitle: [
          t.currentStationName || t.currentStationCode || 'En route',
          formatDelayShort(t.delayMin),
        ]
          .filter(Boolean)
          .join(' · '),
        isSelected: selectedTrain?.trainNumber === t.trainNumber,
      });
    }

    const anchor = boardAnchor || lookupRailStation(stationCode);
    if (anchor && board.length > 0) {
      const subset = board
        .filter((b) => b.number && b.number !== '—' && !plottedNumbers.has(b.number))
        .slice(0, 6);
      subset.forEach((b, idx) => {
        const angle = (idx / Math.max(subset.length, 1)) * Math.PI * 2 - Math.PI / 2;
        const radiusDeg = 0.045;
        const delayMin = b.delayMin ?? parseBoardDelayMin(b.delay);
        pins.push({
          id: `brd-${b.number}-${idx}`,
          number: b.number,
          name: b.name,
          lat: anchor.lat + Math.sin(angle) * radiusDeg,
          lon: anchor.lon + Math.cos(angle) * radiusDeg * 1.15,
          color: trainDelayColor(delayMin, b.status || b.delay),
          subtitle: [b.platform ? `PF ${b.platform}` : null, b.expected || b.scheduled, b.delay]
            .filter(Boolean)
            .join(' · ') || 'Scheduled',
          isSelected: selectedTrain?.trainNumber === b.number,
        });
      });
    }
    return pins;
  }, [extractedTrains, board, boardAnchor, stationCode, selectedTrain?.trainNumber]);

  const progressInfo = useMemo(() => {
    if (!selectedTrain || selectedTrain.stops.length < 2) return null;
    const idx = selectedTrain.stops.findIndex((s) => s.isCurrent);
    if (idx < 0) return null;
    const total = selectedTrain.stops.length;
    return {
      pct: Math.min(100, Math.max(4, Math.round((idx / (total - 1)) * 100))),
      passedCount: idx + 1,
      remainingCount: Math.max(0, total - 1 - idx),
    };
  }, [selectedTrain]);

  const statusColor = selectedTrain
    ? trainDelayColor(selectedTrain.delayMin, selectedTrain.runningStatus)
    : '#1F5BFF';
  const heroPhoto = !photoBroken && trainPhoto?.url ? trainPhoto : metroPhoto;

  // Build 3-card swipeable deck for selected Train
  const trainDeckCards: SwipeDeckCard[] = useMemo(() => {
    if (!selectedTrain) return [];
    return [
      {
        id: 'overview',
        label: 'Status',
        content: (
          <div className="flex flex-col gap-3.5">
            {/* Hero Train Photo */}
            <div className="rounded-[22px] overflow-hidden relative h-44 bg-[#0B1F4D] shadow-md">
              {heroPhoto?.url ? (
                <img
                  src={heroPhoto.url}
                  alt={selectedTrain.trainName}
                  referrerPolicy="no-referrer"
                  onError={() => setPhotoBroken(true)}
                  className="w-full h-full object-cover"
                />
              ) : (
                <div className="w-full h-full flex items-center justify-center bg-gradient-to-br from-[#0B1F4D] via-[#1E3A8A] to-[#0284C7] text-white/40">
                  <TrainFront className="w-14 h-14" />
                </div>
              )}
              <div className="absolute inset-0 bg-gradient-to-t from-[#06112A]/95 via-[#06112A]/35 to-transparent" />
              <div className="absolute inset-x-0 bottom-0 p-3.5 text-white flex items-end justify-between gap-2.5">
                <div className="flex items-end gap-2.5 min-w-0">
                  <div className="w-9 h-9 rounded-xl bg-white/18 backdrop-blur-md border border-white/30 flex items-center justify-center shrink-0">
                    <TrainFront className="w-5 h-5 text-white" />
                  </div>
                  <div className="min-w-0">
                    <h2 className="font-display text-lg font-extrabold leading-tight truncate">
                      {selectedTrain.trainNumber} · {selectedTrain.trainName}
                    </h2>
                    <p className="text-[11.5px] text-white/85 truncate">
                      {trainStatusLabel(selectedTrain.runningStatus, selectedTrain.delayMin)}
                    </p>
                  </div>
                </div>
                {heroPhoto?.credit && (
                  <span className="text-[9.5px] text-white/60 truncate max-w-[95px] shrink-0">
                    © {heroPhoto.credit}
                  </span>
                )}
              </div>
            </div>

            {/* Journey Start Date selector */}
            <div className="flex items-center justify-between gap-2">
              <span className="text-[11px] font-medium text-[#526074] inline-flex items-center gap-1">
                <Calendar className="w-3.5 h-3.5" />
                Start Date
              </span>
              <div className="inline-flex gap-1">
                {(
                  [
                    [0, 'Today'],
                    [1, 'Yesterday'],
                    [2, '2d ago'],
                  ] as const
                ).map(([offset, label]) => (
                  <button
                    key={offset}
                    type="button"
                    onClick={() => {
                      setJourneyDaysAgo(offset);
                      void handleCheckTrain(selectedTrain.trainNumber, offset);
                    }}
                    className={`px-2.5 py-1 rounded-full text-[11px] font-semibold transition-all ${
                      journeyDaysAgo === offset
                        ? 'bg-[#1F5BFF] text-white'
                        : 'bg-white/80 text-[#526074] hover:text-[#0B1F4D]'
                    }`}
                  >
                    {label}
                  </button>
                ))}
              </div>
            </div>

            {/* Current Station & Delay Card */}
            <div
              className="rounded-2xl bg-white/92 border p-4 flex flex-col gap-2.5 shadow-sm"
              style={{ borderColor: `${statusColor}4D` }}
            >
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2 min-w-0">
                  <span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ backgroundColor: statusColor }} />
                  <span className="text-xs font-bold truncate" style={{ color: statusColor }}>
                    {trainStatusLabel(selectedTrain.runningStatus, selectedTrain.delayMin)}
                  </span>
                </div>
                <span className="font-mono text-xs font-bold" style={{ color: statusColor }}>
                  {formatDelayShort(selectedTrain.delayMin)}
                </span>
              </div>

              <div>
                <span className="text-[10.5px] text-[#526074]">Current Station</span>
                <p className="font-display text-base font-bold text-[#0B1F4D]">
                  {selectedTrain.currentStationName || selectedTrain.currentStationCode || 'Awaiting live report'}
                  {selectedTrain.currentStationCode && selectedTrain.currentStationName ? (
                    <span className="ml-1.5 font-mono text-xs font-semibold text-[#1F5BFF]">
                      {selectedTrain.currentStationCode}
                    </span>
                  ) : null}
                </p>
                {selectedTrain.positionText && (
                  <p className="text-xs text-[#334155] leading-snug mt-0.5">{selectedTrain.positionText}</p>
                )}
              </div>

              {selectedTrain.nextStationName && (
                <div className="pt-2 border-t border-[#0F172A]/[0.06] flex items-center justify-between text-xs">
                  <span className="text-[#526074] truncate">
                    Next: <strong className="text-[#0B1F4D]">{selectedTrain.nextStationName}</strong>
                  </span>
                  <span className="font-mono font-semibold text-[#1F5BFF] shrink-0">
                    {selectedTrain.nextExpectedTime || '—'}
                  </span>
                </div>
              )}
            </div>

            <button
              type="button"
              onClick={() => setShowTrainSeating(true)}
              className="w-full py-2.5 rounded-full bg-[#0B1F4D] hover:bg-[#1F5BFF] text-white text-xs font-semibold transition-colors shadow-sm flex items-center justify-center gap-2"
            >
              <TrainFront className="w-3.5 h-3.5 text-[#84CC16]" />
              <span>Open Coach Seating Plan</span>
            </button>
          </div>
        ),
      },
      {
        id: 'route',
        label: 'Route',
        content: (
          <div className="flex flex-col gap-3.5">
            {(selectedTrain.originCode || selectedTrain.destCode || selectedTrain.originName || selectedTrain.destName) && (
              <div className="rounded-2xl bg-white/90 border border-white p-4 shadow-sm flex flex-col gap-3">
                <div className="flex items-start justify-between gap-2">
                  <button
                    type="button"
                    onClick={() => {
                      if (selectedTrain.originCode) {
                        void handleBoardLoad(selectedTrain.originCode);
                        setSelectedTrain(null);
                        setDrawerMode('board');
                      }
                    }}
                    className="text-left min-w-0 hover:opacity-80"
                  >
                    <p className="font-display text-2xl font-extrabold text-[#0B1F4D] leading-none">
                      {selectedTrain.originCode || 'SRC'}
                    </p>
                    <p className="text-[11px] text-[#526074] truncate mt-1 max-w-[125px]">
                      {selectedTrain.originName || 'Origin'}
                    </p>
                  </button>
                  <div className="flex flex-col items-center pt-1 shrink-0">
                    <TrainFront className="w-4 h-4 text-[#1F5BFF]" />
                    {progressInfo && (
                      <span className="font-mono text-[10px] text-[#526074] mt-0.5">
                        {progressInfo.remainingCount} stops left
                      </span>
                    )}
                  </div>
                  <button
                    type="button"
                    onClick={() => {
                      if (selectedTrain.destCode) {
                        void handleBoardLoad(selectedTrain.destCode);
                        setSelectedTrain(null);
                        setDrawerMode('board');
                      }
                    }}
                    className="text-right min-w-0 hover:opacity-80"
                  >
                    <p className="font-display text-2xl font-extrabold text-[#0B1F4D] leading-none">
                      {selectedTrain.destCode || 'DST'}
                    </p>
                    <p className="text-[11px] text-[#526074] truncate mt-1 max-w-[125px]">
                      {selectedTrain.destName || 'Destination'}
                    </p>
                  </button>
                </div>
                {progressInfo && (
                  <div className="w-full h-2 rounded-full bg-[#E6EEFC] overflow-hidden">
                    <div
                      className="h-full rounded-full bg-[#1F5BFF] transition-all duration-500"
                      style={{ width: `${progressInfo.pct}%` }}
                    />
                  </div>
                )}
              </div>
            )}

            <div className="rounded-2xl bg-white/85 border border-white p-4 grid grid-cols-2 sm:grid-cols-3 gap-x-4 gap-y-3 shadow-sm">
              <div>
                <p className="text-[10.5px] text-[#526074]">Delay</p>
                <p className="font-mono text-sm font-bold" style={{ color: statusColor }}>
                  {formatDelayShort(selectedTrain.delayMin)}
                </p>
              </div>
              <div>
                <p className="text-[10.5px] text-[#526074]">Platform</p>
                <p className="font-mono text-sm font-bold text-[#0B1F4D]">
                  {selectedTrain.platform ? `PF ${selectedTrain.platform}` : '—'}
                </p>
              </div>
              <div>
                <p className="text-[10.5px] text-[#526074]">Journey Date</p>
                <p className="font-mono text-sm font-bold text-[#0B1F4D]">{selectedTrain.journeyDate}</p>
              </div>
              <div>
                <p className="text-[10.5px] text-[#526074]">Total Stops</p>
                <p className="font-mono text-sm font-bold text-[#0B1F4D]">
                  {selectedTrain.stops.length > 0 ? selectedTrain.stops.length : '—'}
                </p>
              </div>
              <div>
                <p className="text-[10.5px] text-[#526074]">Next Stop</p>
                <p className="font-mono text-sm font-bold text-[#1F5BFF] truncate">
                  {selectedTrain.nextStationCode || '—'}
                </p>
              </div>
              <div>
                <p className="text-[10.5px] text-[#526074]">Updated</p>
                <p className="font-mono text-sm font-bold text-[#0B1F4D] truncate">
                  {selectedTrain.updatedAt || 'Live'}
                </p>
              </div>
            </div>
          </div>
        ),
      },
      {
        id: 'stops',
        label: 'Stops',
        content: (
          <div className="rounded-2xl bg-white/90 border border-white p-4 shadow-sm">
            <h3 className="font-display text-sm font-bold text-[#0B1F4D] mb-3">
              Stoppages ({selectedTrain.stops.length})
            </h3>
            {selectedTrain.stops.length > 0 ? (
              <div className="flex flex-col">
                {selectedTrain.stops.map((st, i) => {
                  const isLast = i === selectedTrain.stops.length - 1;
                  const stopColor = st.isCurrent ? statusColor : st.passed ? '#94A3B8' : '#1F5BFF';
                  return (
                    <div key={`${st.code}-${i}`} className="flex gap-3">
                      <div className="flex flex-col items-center">
                        {st.isCurrent ? (
                          <div
                            className="w-5 h-5 rounded-full flex items-center justify-center text-white shrink-0"
                            style={{ backgroundColor: statusColor }}
                          >
                            <TrainFront className="w-3 h-3" />
                          </div>
                        ) : st.passed ? (
                          <CheckCircle2 className="w-4 h-4 text-[#94A3B8] mt-0.5 shrink-0" />
                        ) : (
                          <span
                            className="w-2.5 h-2.5 rounded-full mt-1.5 border-2 bg-white shrink-0"
                            style={{ borderColor: stopColor }}
                          />
                        )}
                        {!isLast && (
                          <span
                            className="w-0.5 flex-1 min-h-[20px]"
                            style={{ backgroundColor: st.passed ? '#CBD5E1' : '#E2E8F0' }}
                          />
                        )}
                      </div>
                      <div className={`flex-1 pb-3 min-w-0 flex items-start justify-between gap-2 ${st.isCurrent ? 'bg-[#F4F7FC] -mx-1 px-2 py-1 rounded-xl mb-1' : ''}`}>
                        <div className="min-w-0">
                          <p className={`text-xs font-semibold truncate ${st.isCurrent ? 'text-[#0B1F4D]' : st.passed ? 'text-[#64748B]' : 'text-[#0F172A]'}`}>
                            {st.name}
                            {st.code ? <span className="ml-1 font-mono text-[10.5px] text-[#526074]">{st.code}</span> : null}
                          </p>
                          <p className="text-[10.5px] text-[#526074]">
                            {[
                              st.platform ? `PF ${st.platform}` : null,
                              st.distanceKm !== null && st.distanceKm !== undefined ? `${Math.round(st.distanceKm)} km` : null,
                              st.delayMin !== null ? formatDelayShort(st.delayMin) : null,
                            ]
                              .filter(Boolean)
                              .join(' · ') || (st.isCurrent ? 'Current station' : st.passed ? 'Passed' : 'Upcoming')}
                          </p>
                        </div>
                        <div className="text-right font-mono shrink-0">
                          <p className="text-xs font-bold text-[#0B1F4D]">
                            {st.expectedArr || st.scheduledArr || st.expectedDep || st.scheduledDep || '—'}
                          </p>
                          {st.expectedArr && st.scheduledArr && st.expectedArr !== st.scheduledArr && (
                            <p className="text-[10px] text-[#94A3B8] line-through">{st.scheduledArr}</p>
                          )}
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>
            ) : (
              <p className="text-xs text-[#526074]">No stoppages returned for this run date.</p>
            )}
          </div>
        ),
      },
    ];
  }, [selectedTrain, heroPhoto, statusColor, progressInfo, journeyDaysAgo, handleCheckTrain]);

  const hasOverlay = Boolean(selectedTrain || drawerMode !== null);

  return (
    <div className="relative flex-1 min-h-[calc(100vh-56px)] md:min-h-screen overflow-hidden flex flex-col">
      {/* 100% Full-Screen Live India Trains & Metro Map */}
      <div className="absolute inset-0">
        <TrainRadarMap
          metro={activeMetro}
          viewMode={viewMode}
          stations={stations}
          selectedTrain={selectedTrain}
          trainPins={trainPins}
          onSelectTrainNumber={(num) => void handleCheckTrain(num)}
        />
      </div>

      {/* Top Floating Search + Action Buttons + Attribution */}
      <header className="relative z-20 p-3.5 md:p-5 flex flex-col gap-2.5 pointer-events-none">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <form onSubmit={handleTrainSearch} className="pointer-events-auto flex items-center gap-2 w-full max-w-sm">
            <div className="flex-1 flex items-center gap-2 rounded-full glass-pill px-4 py-2.5">
              <Search className="w-4 h-4 text-[#526074] shrink-0" />
              <input
                type="text"
                value={lokoQuery}
                onChange={(e) => setLokoQuery(e.target.value)}
                placeholder="Spot train # (22436, 12951) or station"
                className="bg-transparent border-0 p-0 text-sm text-[#0F172A] placeholder:text-[#526074] focus:outline-none w-full"
              />
            </div>
            <button
              type="submit"
              disabled={busy}
              className="px-4 py-2.5 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-xs font-semibold shrink-0 shadow-md disabled:opacity-60 inline-flex items-center gap-1.5"
            >
              {busy ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <TrainFront className="w-3.5 h-3.5" />}
              <span>Spot</span>
            </button>
          </form>

          <div className="pointer-events-auto flex items-center gap-1.5 flex-wrap">
            <button
              type="button"
              onClick={() => {
                setViewMode('india');
                setSelectedTrain(null);
                setDrawerMode(null);
                void runLiveTrainScan();
              }}
              className={`h-9 px-3 rounded-full glass-pill text-xs font-semibold inline-flex items-center gap-1.5 ${
                viewMode === 'india' && !drawerMode ? 'text-[#1F5BFF]' : 'text-[#0F172A]'
              }`}
            >
              <RefreshCw className={`w-3.5 h-3.5 ${scanProgress.scanning ? 'animate-spin text-[#1F5BFF]' : ''}`} />
              <span>
                {scanProgress.scanning
                  ? 'Updating…'
                  : extractedTrains.size > 0
                    ? `${extractedTrains.size} Trains`
                    : 'Live Trains'}
              </span>
            </button>

            <button
              type="button"
              onClick={() => {
                setSelectedTrain(null);
                setDrawerMode((d) => (d === 'board' ? null : 'board'));
              }}
              className={`h-9 px-3 rounded-full glass-pill text-xs font-semibold inline-flex items-center gap-1.5 ${
                drawerMode === 'board' ? 'bg-[#0B1F4D] text-white' : 'text-[#0F172A]'
              }`}
            >
              <List className="w-3.5 h-3.5" />
              <span>Station Board</span>
            </button>

            <button
              type="button"
              onClick={() => {
                setSelectedTrain(null);
                setDrawerMode((d) => (d === 'metros' ? null : 'metros'));
              }}
              className={`h-9 px-3 rounded-full glass-pill text-xs font-semibold inline-flex items-center gap-1.5 ${
                drawerMode === 'metros' ? 'bg-[#0B1F4D] text-white' : 'text-[#0F172A]'
              }`}
            >
              <MapPin className="w-3.5 h-3.5" />
              <span>Metros</span>
            </button>

            <a
              href="https://loko.devh.in"
              target="_blank"
              rel="noopener noreferrer"
              className="h-9 px-3 rounded-full glass-pill text-[11px] font-semibold text-[#1F5BFF] hover:underline inline-flex items-center gap-1"
            >
              <span>Train data by Loko</span>
              <ExternalLink className="w-3 h-3" />
            </a>
          </div>
        </div>

        {(notice || blockedUrl) && (
          <div className="pointer-events-auto self-start rounded-2xl bg-[#FEF3C7] border border-[#B45309]/30 px-3.5 py-2.5 text-xs text-[#78350F] flex flex-wrap items-center gap-2.5 max-w-xl shadow-md">
            <AlertCircle className="w-4 h-4 shrink-0" />
            <span className="flex-1 min-w-[200px]">{notice}</span>
            {blockedUrl && (
              <a
                href={blockedUrl}
                target="_blank"
                rel="noopener noreferrer"
                className="px-3 py-1 rounded-full bg-[#B45309] text-white text-[11px] font-semibold inline-flex items-center gap-1 shrink-0"
              >
                <span>Open Loko</span>
                <ExternalLink className="w-3 h-3" />
              </a>
            )}
            <button
              type="button"
              onClick={() => {
                setNotice(null);
                setBlockedUrl(null);
              }}
              aria-label="Dismiss notice"
              className="text-[#78350F]/70 hover:text-[#78350F]"
            >
              <X className="w-3.5 h-3.5" />
            </button>
          </div>
        )}
      </header>

      {/* Bottom Floating Smoked-Glass Live Summary Bar when nothing is selected */}
      {!hasOverlay && (
        <div className="relative z-10 mt-auto p-3.5 md:p-5 pointer-events-none">
          <article className="pointer-events-auto glass-dark text-white rounded-3xl p-3.5 md:p-4 flex items-center justify-between gap-4 max-w-xl">
            <div className="flex items-center gap-3 min-w-0">
              <div className="w-10 h-10 rounded-full bg-[#1F5BFF] flex items-center justify-center shrink-0">
                <TrainFront className="w-5 h-5 text-white" />
              </div>
              <div className="min-w-0">
                <p className="text-[11px] text-white/75 truncate">
                  {viewMode === 'metro'
                    ? `${activeMetro.name} · ${stations.length} stations`
                    : networkRunningCount > extractedTrains.size
                      ? `${extractedTrains.size} live trains plotted · ${networkRunningCount.toLocaleString()} active across India`
                      : `${extractedTrains.size} live trains active across India`}
                </p>
                <p className="font-display text-sm md:text-base font-bold truncate">
                  {scanProgress.scanning
                    ? 'Updating live running trains…'
                    : 'Tap any train icon on the map for live running status'}
                </p>
              </div>
            </div>
            <button
              type="button"
              onClick={() => void runLiveTrainScan()}
              disabled={scanProgress.scanning}
              className="px-3.5 py-2 rounded-full bg-white/15 hover:bg-white/25 text-white text-xs font-semibold shrink-0 inline-flex items-center gap-1"
            >
              <RefreshCw className={`w-3 h-3 ${scanProgress.scanning ? 'animate-spin' : ''}`} />
              <span>Rescan</span>
            </button>
          </article>
        </div>
      )}

      {/* Floating Swipeable 3-Card Deck when a Train is selected */}
      {selectedTrain && (
        <SwipeCardDeck
          cards={trainDeckCards}
          resetKey={`trn:${selectedTrain.trainNumber}:${selectedTrain.journeyDate}`}
          onClose={() => setSelectedTrain(null)}
        />
      )}

      {/* Floating Overlay Drawer for Station Board / Metros / Search Results */}
      {!selectedTrain && drawerMode !== null && (
        <aside className="fixed inset-x-3 bottom-20 md:inset-x-auto md:top-5 md:right-5 md:bottom-5 md:w-[420px] max-h-[62vh] md:max-h-[calc(100vh-40px)] z-30 glass-surface rounded-[28px] shadow-[0_24px_60px_rgba(11,31,77,0.22)] border border-white/85 flex flex-col overflow-hidden">
          <div className="px-4 py-3 border-b border-[#0F172A]/[0.07] flex items-center justify-between gap-2 bg-white/45 shrink-0">
            <h2 className="font-display text-sm font-bold text-[#0B1F4D]">
              {drawerMode === 'board'
                ? `Station Board · ${stationCode}`
                : drawerMode === 'metros'
                  ? 'Indian Metro Systems'
                  : 'Search Results'}
            </h2>
            <button
              type="button"
              onClick={() => setDrawerMode(null)}
              aria-label="Close drawer"
              className="w-7 h-7 rounded-full bg-[#0F172A]/[0.07] hover:bg-[#0F172A]/[0.14] flex items-center justify-center text-[#0F172A]"
            >
              <X className="w-4 h-4" />
            </button>
          </div>

          <div className="flex-1 overflow-y-auto p-4 flex flex-col gap-3.5">
            {drawerMode === 'search' && (
              <>
                {trainHits.length > 0 && (
                  <div className="rounded-2xl bg-white/90 border border-white divide-y divide-[#0F172A]/[0.06] overflow-hidden">
                    {trainHits.map((t, i) => (
                      <button
                        key={`${t.number}-${i}`}
                        type="button"
                        onClick={() => t.number && void handleCheckTrain(t.number)}
                        className="w-full px-3.5 py-2.5 text-left hover:bg-[#F4F7FC] flex items-center justify-between gap-2"
                      >
                        <div className="min-w-0">
                          <p className="text-xs font-semibold text-[#0F172A] truncate">{t.name}</p>
                          {(t.from || t.to) && (
                            <p className="text-[10.5px] text-[#526074] truncate">
                              {[t.from, t.to].filter(Boolean).join(' → ')}
                            </p>
                          )}
                        </div>
                        <span className="font-mono text-xs font-semibold text-[#1F5BFF] shrink-0">{t.number}</span>
                      </button>
                    ))}
                  </div>
                )}

                {stationHits.length > 0 && (
                  <div className="flex flex-wrap gap-1.5">
                    {stationHits.map((s) => (
                      <button
                        key={s.code}
                        type="button"
                        onClick={() => {
                          void handleBoardLoad(s.code);
                          setDrawerMode('board');
                        }}
                        className="px-3 py-1.5 rounded-full bg-white border border-white text-xs font-medium text-[#0B1F4D] hover:border-[#1F5BFF] shadow-sm"
                      >
                        {s.name} ({s.code})
                      </button>
                    ))}
                  </div>
                )}

                {trainHits.length === 0 && stationHits.length === 0 && (
                  <p className="text-xs text-[#526074]">Search a train number or station above to inspect results.</p>
                )}
              </>
            )}

            {drawerMode === 'board' && (
              <>
                <form onSubmit={handleRouteSearch} className="grid grid-cols-[1fr_1fr_auto] gap-2">
                  <input
                    type="text"
                    value={fromCode}
                    onChange={(e) => setFromCode(e.target.value.toUpperCase())}
                    placeholder="From (NDLS)"
                    className="rounded-xl bg-white/90 border border-white px-3 py-2 text-xs font-mono font-semibold text-[#0F172A] focus:outline-none"
                  />
                  <input
                    type="text"
                    value={toCode}
                    onChange={(e) => setToCode(e.target.value.toUpperCase())}
                    placeholder="To (MMCT)"
                    className="rounded-xl bg-white/90 border border-white px-3 py-2 text-xs font-mono font-semibold text-[#0F172A] focus:outline-none"
                  />
                  <button
                    type="submit"
                    disabled={busy}
                    className="px-3.5 py-2 rounded-xl bg-[#0B1F4D] text-white text-xs font-semibold hover:bg-[#1F5BFF] inline-flex items-center gap-1"
                  >
                    <Navigation className="w-3.5 h-3.5" />
                    <span>Route</span>
                  </button>
                </form>

                {routeHits.length > 0 && (
                  <div className="rounded-2xl bg-white/90 border border-white divide-y divide-[#0F172A]/[0.06] overflow-hidden">
                    {routeHits.map((t, i) => (
                      <button
                        key={`${t.number}-${i}`}
                        type="button"
                        onClick={() => t.number && void handleCheckTrain(t.number)}
                        className="w-full px-3.5 py-2.5 text-left hover:bg-[#F4F7FC] flex items-center justify-between gap-2"
                      >
                        <div className="min-w-0">
                          <p className="text-xs font-semibold text-[#0F172A] truncate">{t.name}</p>
                          {(t.from || t.to) && (
                            <p className="text-[10.5px] text-[#526074] truncate">
                              {[t.from, t.to].filter(Boolean).join(' · ')}
                            </p>
                          )}
                        </div>
                        <span className="font-mono text-xs font-semibold text-[#1F5BFF] shrink-0">{t.number}</span>
                      </button>
                    ))}
                  </div>
                )}

                <div className="flex items-center justify-between gap-1 flex-wrap">
                  {['NDLS', 'CSMT', 'SBC', 'HWH', 'MAS'].map((c) => (
                    <button
                      key={c}
                      type="button"
                      onClick={() => void handleBoardLoad(c)}
                      className={`px-2.5 py-1 rounded-lg text-[11px] font-mono font-semibold ${
                        stationCode === c ? 'bg-[#1F5BFF] text-white' : 'bg-white/80 text-[#526074]'
                      }`}
                    >
                      {c}
                    </button>
                  ))}
                </div>

                {board.length > 0 ? (
                  <div className="rounded-2xl bg-white/90 border border-white divide-y divide-[#0F172A]/[0.06] overflow-hidden">
                    {board.map((b, i) => {
                      const dMin = parseBoardDelayMin(b.delay);
                      const c = trainDelayColor(dMin, b.delay);
                      return (
                        <button
                          key={`${b.number}-${i}`}
                          type="button"
                          onClick={() => b.number !== '—' && void handleCheckTrain(b.number)}
                          className="w-full px-3.5 py-2.5 text-left hover:bg-[#F4F7FC] flex items-center gap-3"
                        >
                          <div
                            className="w-7 h-7 rounded-lg flex items-center justify-center shrink-0"
                            style={{ backgroundColor: `${c}18`, color: c }}
                          >
                            <TrainFront className="w-4 h-4" />
                          </div>
                          <div className="min-w-0 flex-1">
                            <p className="text-xs font-semibold text-[#0F172A] truncate">
                              {b.number} · {b.name}
                            </p>
                            <p className="text-[10.5px] text-[#526074] truncate">
                              {[b.destination, b.platform ? `PF ${b.platform}` : null, b.delay].filter(Boolean).join(' · ') || 'Scheduled'}
                            </p>
                          </div>
                          <span className="font-mono text-xs font-bold text-[#0B1F4D] shrink-0">
                            {b.expected || b.scheduled || '—'}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                ) : (
                  <p className="text-xs text-[#526074] bg-white/75 rounded-2xl p-3 border border-white">
                    {busy ? 'Loading departure board…' : 'Select a station hub above to inspect scheduled departures.'}
                  </p>
                )}
              </>
            )}

            {drawerMode === 'metros' && (
              <div className="flex flex-col gap-2.5">
                {INDIA_METROS.map((m) => {
                  const selected = viewMode === 'metro' && m.id === activeMetroId;
                  return (
                    <article
                      key={m.id}
                      onClick={() => {
                        setActiveMetroId(m.id);
                        setViewMode('metro');
                        setDrawerMode(null);
                      }}
                      className={`cursor-pointer rounded-2xl p-3.5 bg-white border transition-all ${
                        selected ? 'border-[#1F5BFF] ring-2 ring-[#1F5BFF]/18 shadow-sm' : 'border-white hover:border-[#1F5BFF]/40'
                      }`}
                    >
                      <div className="flex items-start justify-between gap-2">
                        <div className="min-w-0">
                          <h3 className="font-display text-sm font-bold text-[#0B1F4D] truncate">{m.name}</h3>
                          <p className="text-[11px] text-[#526074] mt-0.5">
                            {m.lines} · {m.stations} · {m.gauge}
                          </p>
                        </div>
                        {m.hasRealtimeGtfs && (
                          <span className="text-[10px] font-semibold text-[#059669] bg-[#ECFDF5] px-2 py-0.5 rounded-full shrink-0">
                            GTFS-RT
                          </span>
                        )}
                      </div>
                      <div className="flex items-center justify-between gap-2 mt-2 pt-2 border-t border-[#0F172A]/[0.06] text-[11px]">
                        <span className="text-[#526074] truncate">{m.dataNote}</span>
                        <a
                          href={m.openDataUrl}
                          target="_blank"
                          rel="noopener noreferrer"
                          onClick={(e) => e.stopPropagation()}
                          className="text-[#1F5BFF] font-semibold inline-flex items-center gap-0.5 shrink-0 hover:underline"
                        >
                          <span>Open Data</span>
                          <ExternalLink className="w-3 h-3" />
                        </a>
                      </div>
                    </article>
                  );
                })}
              </div>
            )}
          </div>
        </aside>
      )}

      {showTrainSeating && selectedTrain && (
        <SeatingPlanModal
          kind="train"
          code={selectedTrain.trainNumber}
          name={selectedTrain.trainName}
          onClose={() => setShowTrainSeating(false)}
        />
      )}
    </div>
  );
}
