import { useEffect, useRef, useState } from 'react';
import L from 'leaflet';
import type { AircraftState, GlobalAirport, TrackWaypoint } from '../types/opensky';
import { fetchAirportsInBounds } from '../lib/openskyApi';
import { computeFlightPhase, deadReckonPoint } from '../lib/geo';
import {
  AIRCRAFT_CATEGORY_STYLE,
  classifyAircraft,
  type AircraftMeta,
  type FlightRouteInfo,
} from '../lib/aircraftTypes';

export type MapStyle = 'street' | 'satellite';

interface RadarMapProps {
  states: AircraftState[];
  selectedIcao: string | null;
  selectedAirportIcao: string | null;
  track: TrackWaypoint[];
  center: [number, number];
  zoom: number;
  userLocation: [number, number] | null;
  metaByIcao: Map<string, AircraftMeta>;
  route?: FlightRouteInfo | null;
  onSelectAircraft: (aircraft: AircraftState) => void;
  onSelectAirport?: (airport: GlobalAirport) => void;
  onBoundsChange?: (bounds: {
    lamin: number;
    lomin: number;
    lamax: number;
    lomax: number;
    center: [number, number];
    zoom: number;
  }) => void;
  flyToTrigger?: number;
}

interface PooledMarker {
  marker: L.Marker;
  iconKey: string;
  label: string;
  ac: AircraftState;
  anchorLat: number;
  anchorLon: number;
  anchorAtMs: number;
  visLat: number;
  visLon: number;
  velocityMs: number;
  headingDeg: number | null;
  onGround: boolean;
}

function buildPlaneIcon(
  ac: AircraftState,
  meta: AircraftMeta | undefined,
  selected: boolean,
  isSatellite: boolean
) {
  const effectiveType = meta?.typeCode || ac.typeCode || null;
  const category = classifyAircraft({
    typeCode: effectiveType,
    callsign: ac.callsign,
    baroAltitude: ac.baro_altitude,
    velocity: ac.velocity,
    onGround: ac.on_ground,
  });
  const phase = computeFlightPhase({
    onGround: ac.on_ground,
    velocityMs: ac.velocity,
    baroAltitudeM: ac.baro_altitude,
    verticalRateMs: ac.vertical_rate,
  });
  const style = AIRCRAFT_CATEGORY_STYLE[category];
  // Snap rotation to 2° steps for smooth visual turns without excessive DOM thrash
  const rawRot = ac.true_track !== null && Number.isFinite(ac.true_track) ? ac.true_track : 0;
  const rot = Math.round(rawRot / 2) * 2;

  let fill = style.color;
  if (selected) {
    fill = '#1F5BFF';
  } else if (phase.key === 'parked') {
    fill = '#64748B';
  } else if (phase.key === 'taxiing' || phase.key === 'rollout') {
    fill = '#D97706';
  } else if (phase.key === 'landing' || phase.key === 'approaching') {
    fill = '#0284C7';
  } else if (isSatellite && style.color === '#0B1F4D') {
    fill = '#FFFFFF';
  }

  const stroke = isSatellite && fill === '#FFFFFF' ? '#0B1F4D' : '#FFFFFF';
  const hasSpecialLivery = Boolean(meta?.specialLivery && meta.specialLivery !== 'Cargo Freighter');
  const size = selected ? Math.max(style.size + 10, 42) : hasSpecialLivery ? Math.max(style.size + 4, 34) : style.size;
  const cx = size / 2;
  const iconKey = `${category}|${rot}|${selected ? 1 : 0}|${hasSpecialLivery ? 1 : 0}|${phase.key}|${isSatellite ? 1 : 0}`;
  const reg = meta?.registration || ac.registration || null;
  const title = ac.callsign || ac.icao24.toUpperCase();
  const subtitle = effectiveType || style.label;
  const liveryNote = hasSpecialLivery && meta?.specialLivery ? ` ★ ${meta.specialLivery}` : '';
  const label = reg
    ? `${title} · ${reg} (${subtitle}) — ${phase.shortLabel}${liveryNote}`
    : `${title} · ${subtitle} — ${phase.shortLabel}${liveryNote}`;

  const createIcon = () => {
    const halo = selected
      ? `<circle cx="${cx}" cy="${cx}" r="${cx - 1.5}" fill="#1F5BFF" fill-opacity="0.18" stroke="#1F5BFF" stroke-opacity="0.45" stroke-width="1.2"/>`
      : hasSpecialLivery
        ? `<circle cx="${cx}" cy="${cx}" r="${cx - 2}" fill="#F59E0B" fill-opacity="0.18" stroke="#F59E0B" stroke-opacity="0.85" stroke-width="1.3"/>`
        : phase.key === 'parked'
          ? `<circle cx="${cx}" cy="${cx}" r="${cx - 3.5}" fill="#64748B" fill-opacity="0.14" stroke="#64748B" stroke-opacity="0.35" stroke-width="0.9"/>`
          : '';
    const scale = size / 32;
    const html = `<svg width="${size}" height="${size}" viewBox="0 0 ${size} ${size}" style="display:block;overflow:visible;">
      ${halo}
      <g transform="translate(${cx}, ${cx}) rotate(${rot}) scale(${scale.toFixed(2)})">
        <path d="${style.path}" fill="${hasSpecialLivery && !selected ? '#D97706' : fill}" stroke="${stroke}" stroke-width="0.95" stroke-linejoin="round"/>
      </g>
    </svg>`;
    return L.divIcon({
      className: 'aircraft-marker-wrapper',
      html,
      iconSize: [size, size],
      iconAnchor: [cx, cx],
    });
  };

  return { iconKey, label, createIcon };
}

function buildCleanAirportIcon(apt: GlobalAirport, selected: boolean, isSatellite: boolean) {
  const isLarge = apt.type === 'large_airport';
  const isMedium = apt.type === 'medium_airport';
  const color = isLarge ? '#1F5BFF' : isMedium ? '#0284C7' : '#059669';
  const dotSize = selected ? 13 : isLarge ? 9 : isMedium ? 7 : 5.5;
  const code = apt.iata || apt.icao;
  const textColor = isSatellite ? '#FFFFFF' : '#0B1F4D';
  const textShadow = isSatellite
    ? '0 1px 4px rgba(0,0,0,0.9), 0 0 2px rgba(0,0,0,0.85)'
    : '0 0 4px rgba(255,255,255,0.98), 0 1px 3px rgba(255,255,255,0.95)';
  const ring = selected
    ? `box-shadow: 0 0 0 5px ${color}38, 0 0 0 2px #FFFFFF;`
    : `box-shadow: 0 0 0 2px rgba(255,255,255,0.92), 0 2px 6px rgba(11,31,77,0.22);`;
  const fontSize = isLarge || selected ? '10.5px' : '9.5px';
  const fontWeight = isLarge || selected ? '800' : '600';

  return L.divIcon({
    className: 'airport-marker-wrapper',
    html: `<div style="display:inline-flex;align-items:center;gap:4px;white-space:nowrap;cursor:pointer;transform:translate(-${dotSize / 2}px,-50%);">
      <span style="width:${dotSize}px;height:${dotSize}px;border-radius:9999px;background:${color};display:inline-block;flex-shrink:0;${ring}"></span>
      <span style="font-family:'Plus Jakarta Sans',sans-serif;font-size:${fontSize};font-weight:${fontWeight};color:${textColor};text-shadow:${textShadow};letter-spacing:0.02em;">${code}</span>
    </div>`,
    iconSize: [48, 16],
    iconAnchor: [dotSize / 2, 8],
  });
}

function attachBaseLayer(map: L.Map, style: MapStyle): L.Layer[] {
  if (style === 'satellite') {
    const img = L.tileLayer(
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
      {
        attribution: 'Tiles &copy; Esri',
        maxZoom: 18,
      }
    ).addTo(map);
    const lbl = L.tileLayer(
      'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
      {
        maxZoom: 18,
        opacity: 0.9,
      }
    ).addTo(map);
    return [img, lbl];
  }
  const l = L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
    attribution: '&copy; OpenStreetMap contributors',
    maxZoom: 19,
  }).addTo(map);
  return [l];
}

export function RadarMap({
  states,
  selectedIcao,
  selectedAirportIcao,
  track,
  center,
  zoom,
  userLocation,
  metaByIcao,
  route,
  onSelectAircraft,
  onSelectAirport,
  onBoundsChange,
  flyToTrigger = 0,
}: RadarMapProps) {
  const [mapStyle, setMapStyle] = useState<MapStyle>('street');
  const [visibleAirports, setVisibleAirports] = useState<GlobalAirport[]>([]);
  const containerRef = useRef<HTMLDivElement | null>(null);
  const mapRef = useRef<L.Map | null>(null);
  const baseLayersRef = useRef<L.Layer[]>([]);
  const aircraftLayerRef = useRef<L.LayerGroup | null>(null);
  const markerPoolRef = useRef<Map<string, PooledMarker>>(new Map());
  const trackLayerRef = useRef<L.LayerGroup | null>(null);
  const airportLayerRef = useRef<L.LayerGroup | null>(null);
  const userLayerRef = useRef<L.LayerGroup | null>(null);
  const airportTimerRef = useRef<number | null>(null);
  const onSelectRef = useRef(onSelectAircraft);
  const onSelectAirportRef = useRef(onSelectAirport);
  const onBoundsRef = useRef(onBoundsChange);
  const initialMountRef = useRef(true);

  onSelectRef.current = onSelectAircraft;
  onSelectAirportRef.current = onSelectAirport;
  onBoundsRef.current = onBoundsChange;

  const loadViewportAirports = (map: L.Map) => {
    const b = map.getBounds();
    const z = map.getZoom();
    fetchAirportsInBounds({
      lamin: b.getSouth(),
      lomin: b.getWest(),
      lamax: b.getNorth(),
      lomax: b.getEast(),
      zoom: z,
      limit: z >= 8 ? 260 : 180,
    })
      .then((res) => {
        setVisibleAirports(res.airports);
      })
      .catch(() => {
        // Retry on next move
      });
  };

  // Initialize Leaflet map once
  useEffect(() => {
    if (!containerRef.current || mapRef.current) return;

    const map = L.map(containerRef.current, {
      center,
      zoom,
      zoomControl: false,
      preferCanvas: true,
      worldCopyJump: true,
    });

    L.control.zoom({ position: 'bottomright' }).addTo(map);
    baseLayersRef.current = attachBaseLayer(map, 'street');

    airportLayerRef.current = L.layerGroup().addTo(map);
    trackLayerRef.current = L.layerGroup().addTo(map);
    userLayerRef.current = L.layerGroup().addTo(map);
    aircraftLayerRef.current = L.layerGroup().addTo(map);

    const handleMoveEnd = () => {
      const b = map.getBounds();
      const c = map.getCenter();
      onBoundsRef.current?.({
        lamin: b.getSouth(),
        lomin: b.getWest(),
        lamax: b.getNorth(),
        lomax: b.getEast(),
        center: [c.lat, c.lng],
        zoom: map.getZoom(),
      });
      if (airportTimerRef.current !== null) window.clearTimeout(airportTimerRef.current);
      airportTimerRef.current = window.setTimeout(() => loadViewportAirports(map), 260);
    };

    map.on('moveend', handleMoveEnd);
    mapRef.current = map;

    requestAnimationFrame(() => {
      map.invalidateSize();
      loadViewportAirports(map);
    });

    return () => {
      if (airportTimerRef.current !== null) window.clearTimeout(airportTimerRef.current);
      markerPoolRef.current.clear();
      map.off('moveend', handleMoveEnd);
      map.remove();
      mapRef.current = null;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // Continuous silky-smooth dead-reckoning motion loop (zero teleporting between polls!)
  useEffect(() => {
    let rafId = 0;
    let lastTickMs = 0;

    const tick = (nowMs: number) => {
      rafId = window.requestAnimationFrame(tick);
      if (document.hidden) return;
      // Smooth ~16 Hz update keeps CPU ultra-low even with 1,000+ moving aircraft
      if (nowMs - lastTickMs < 60) return;
      const dtFactor = lastTickMs === 0 ? 1 : Math.min(0.45, ((nowMs - lastTickMs) / 1000) * 3.0);
      lastTickMs = nowMs;

      const map = mapRef.current;
      const bounds = map ? map.getBounds().pad(0.15) : null;
      const wallNow = Date.now();
      const pool = markerPoolRef.current;

      for (const entry of pool.values()) {
        if (entry.velocityMs < 1.5 || entry.headingDeg === null) continue;
        // Skip off-screen markers to keep frame times super fast
        if (bounds && !bounds.contains([entry.visLat, entry.visLon])) continue;

        const elapsedSec = Math.max(0, (wallNow - entry.anchorAtMs) / 1000);
        const [targetLat, targetLon] = deadReckonPoint(
          entry.anchorLat,
          entry.anchorLon,
          entry.headingDeg,
          entry.velocityMs,
          elapsedSec
        );

        const dLat = targetLat - entry.visLat;
        const dLon = targetLon - entry.visLon;
        // Snap if antimeridian jump or huge correction, otherwise ease smoothly
        if (Math.abs(dLat) > 1.2 || Math.abs(dLon) > 1.2) {
          entry.visLat = targetLat;
          entry.visLon = targetLon;
        } else {
          entry.visLat += dLat * dtFactor;
          entry.visLon += dLon * dtFactor;
        }

        if (Math.abs(dLat) > 0.000005 || Math.abs(dLon) > 0.000005) {
          entry.marker.setLatLng([entry.visLat, entry.visLon]);
        }
      }
    };

    rafId = window.requestAnimationFrame(tick);
    return () => window.cancelAnimationFrame(rafId);
  }, []);

  // Switch basemap tiles
  useEffect(() => {
    const map = mapRef.current;
    if (!map) return;
    for (const layer of baseLayersRef.current) {
      map.removeLayer(layer);
    }
    baseLayersRef.current = attachBaseLayer(map, mapStyle);
    for (const layer of baseLayersRef.current) {
      if ('bringToBack' in layer && typeof (layer as L.TileLayer).bringToBack === 'function') {
        (layer as L.TileLayer).bringToBack();
      }
    }
  }, [mapStyle]);

  // Render airports in viewport as clean dot + floating text (zero pill tags)
  useEffect(() => {
    const layer = airportLayerRef.current;
    if (!layer) return;
    layer.clearLayers();
    const isSat = mapStyle === 'satellite';

    for (const apt of visibleAirports) {
      const isSelected = Boolean(selectedAirportIcao && apt.icao === selectedAirportIcao.toUpperCase());
      const m = L.marker([apt.lat, apt.lon], {
        icon: buildCleanAirportIcon(apt, isSelected, isSat),
        interactive: true,
        zIndexOffset: isSelected ? 400 : apt.type === 'large_airport' ? 200 : 120,
      });
      const rwyTxt = apt.longestRunwayM ? ` · ${apt.longestRunwayM.toLocaleString()}m rwy` : '';
      m.bindTooltip(
        `${apt.name}${apt.city ? ` — ${apt.city}` : ''}, ${apt.countryName}${rwyTxt}`,
        { direction: 'top', offset: [0, -10], opacity: 0.96 }
      );
      m.on('click', () => onSelectAirportRef.current?.(apt));
      m.addTo(layer);
    }
  }, [visibleAirports, selectedAirportIcao, mapStyle]);

  // Fly to new center when explicitly triggered
  useEffect(() => {
    if (initialMountRef.current) {
      initialMountRef.current = false;
      return;
    }
    const map = mapRef.current;
    if (!map) return;
    map.flyTo(center, zoom, { duration: 0.9 });
  }, [flyToTrigger, center[0], center[1], zoom]);

  // Update user GPS pulsing pin & soft halo
  useEffect(() => {
    const layer = userLayerRef.current;
    if (!layer) return;
    layer.clearLayers();
    if (!userLocation) return;

    L.circleMarker(userLocation, {
      radius: 18,
      fillColor: '#1F5BFF',
      fillOpacity: 0.14,
      color: '#1F5BFF',
      opacity: 0.28,
      weight: 1,
      interactive: false,
    }).addTo(layer);

    L.circleMarker(userLocation, {
      radius: 7,
      fillColor: '#1F5BFF',
      fillOpacity: 1,
      color: '#FFFFFF',
      weight: 2.5,
    })
      .bindTooltip('Your location', { direction: 'top', offset: [0, -8] })
      .addTo(layer);
  }, [userLocation]);

  // Sync live ADS-B anchors into persistent marker pool (never jumps — motion loop eases cleanly!)
  useEffect(() => {
    const layer = aircraftLayerRef.current;
    if (!layer) return;
    const pool = markerPoolRef.current;
    const isSat = mapStyle === 'satellite';
    const seen = new Set<string>();
    const nowMs = Date.now();

    for (const ac of states) {
      if (ac.latitude === null || ac.longitude === null) continue;
      const key = ac.icao24;
      seen.add(key);

      const isSelected = key === selectedIcao;
      const meta = metaByIcao.get(key);
      const { iconKey, label, createIcon } = buildPlaneIcon(ac, meta, isSelected, isSat);
      const existing = pool.get(key);
      const posAgeSec = ac.time_position ? Math.min(20, Math.max(0, nowMs / 1000 - ac.time_position)) : 0;
      const anchorAtMs = nowMs - posAgeSec * 1000;
      const vel = ac.velocity ?? 0;

      if (existing) {
        existing.ac = ac;
        existing.anchorLat = ac.latitude;
        existing.anchorLon = ac.longitude;
        existing.anchorAtMs = anchorAtMs;
        existing.velocityMs = vel;
        existing.headingDeg = ac.true_track;
        existing.onGround = ac.on_ground;

        // If stationary parked plane shifted slightly, update immediately
        if (vel < 1.5) {
          if (Math.abs(existing.visLat - ac.latitude) > 0.00005 || Math.abs(existing.visLon - ac.longitude) > 0.00005) {
            existing.visLat = ac.latitude;
            existing.visLon = ac.longitude;
            existing.marker.setLatLng([ac.latitude, ac.longitude]);
          }
        }
        if (existing.iconKey !== iconKey) {
          existing.marker.setIcon(createIcon());
          existing.iconKey = iconKey;
          existing.marker.setZIndexOffset(isSelected ? 1000 : ac.on_ground ? -100 : 300);
        }
        if (existing.label !== label) {
          existing.marker.setTooltipContent(label);
          existing.label = label;
        }
      } else {
        const [startLat, startLon] = deadReckonPoint(
          ac.latitude,
          ac.longitude,
          ac.true_track,
          vel,
          posAgeSec
        );
        const marker = L.marker([startLat, startLon], {
          icon: createIcon(),
          zIndexOffset: isSelected ? 1000 : ac.on_ground ? -100 : 300,
        });
        marker.bindTooltip(label, {
          direction: 'top',
          offset: [0, isSelected ? -16 : -11],
          opacity: 0.96,
        });
        const entry: PooledMarker = {
          marker,
          iconKey,
          label,
          ac,
          anchorLat: ac.latitude,
          anchorLon: ac.longitude,
          anchorAtMs,
          visLat: startLat,
          visLon: startLon,
          velocityMs: vel,
          headingDeg: ac.true_track,
          onGround: ac.on_ground,
        };
        marker.on('click', () => {
          onSelectRef.current(entry.ac);
        });
        marker.addTo(layer);
        pool.set(key, entry);
      }
    }

    for (const [key, entry] of pool) {
      if (!seen.has(key)) {
        layer.removeLayer(entry.marker);
        pool.delete(key);
      }
    }
  }, [states, selectedIcao, metaByIcao, mapStyle]);

  // Render observed trajectory polyline + planned route arc
  useEffect(() => {
    const layer = trackLayerRef.current;
    if (!layer) return;
    layer.clearLayers();

    if (
      route?.origin?.lat != null &&
      route.origin.lon != null &&
      route.destination?.lat != null &&
      route.destination.lon != null
    ) {
      const originPt: [number, number] = [route.origin.lat, route.origin.lon];
      const destPt: [number, number] = [route.destination.lat, route.destination.lon];
      L.polyline([originPt, destPt], {
        color: '#28A7E1',
        weight: 2,
        opacity: 0.65,
        dashArray: '6 8',
      }).addTo(layer);

      L.circleMarker(originPt, {
        radius: 5,
        fillColor: '#FFFFFF',
        fillOpacity: 1,
        color: '#0B1F4D',
        weight: 2.5,
      })
        .bindTooltip(`Dep: ${route.origin.name || route.origin.iata || route.origin.icao}`, {
          direction: 'top',
          offset: [0, -6],
        })
        .addTo(layer);

      L.circleMarker(destPt, {
        radius: 5.5,
        fillColor: '#1F5BFF',
        fillOpacity: 1,
        color: '#FFFFFF',
        weight: 2.5,
      })
        .bindTooltip(`Arr: ${route.destination.name || route.destination.iata || route.destination.icao}`, {
          direction: 'top',
          offset: [0, -6],
        })
        .addTo(layer);
    }

    if (track.length >= 2) {
      const latLngs: [number, number][] = track.map((w) => [w.latitude, w.longitude]);
      L.polyline(latLngs, {
        color: '#1F5BFF',
        weight: 3.2,
        opacity: 0.92,
      }).addTo(layer);

      L.circleMarker(latLngs[0], {
        radius: 4.5,
        fillColor: '#FFFFFF',
        fillOpacity: 1,
        color: '#1F5BFF',
        weight: 2,
      }).addTo(layer);
    }
  }, [track, route]);

  return (
    <div className="relative w-full h-full min-h-[420px]">
      <div ref={containerRef} className="w-full h-full min-h-[420px]" aria-label="Live ADS-B flight radar map" />
      <div className="glass-pill absolute bottom-20 right-3 z-[400] flex flex-col p-1 rounded-2xl gap-0.5">
        {(['street', 'satellite'] as MapStyle[]).map((style) => (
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
