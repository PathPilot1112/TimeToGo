import { useEffect, useRef } from 'react';
import L from 'leaflet';
import type { AircraftState, TrackWaypoint } from '../types/opensky';
import { AIRPORTS } from '../lib/airports';

interface RadarMapProps {
  states: AircraftState[];
  selectedIcao: string | null;
  track: TrackWaypoint[];
  center: [number, number];
  zoom: number;
  userLocation: [number, number] | null;
  onSelectAircraft: (aircraft: AircraftState) => void;
  onBoundsChange?: (bounds: { lamin: number; lomin: number; lamax: number; lomax: number; center: [number, number]; zoom: number }) => void;
  flyToTrigger?: number;
}

function buildPlaneIcon(heading: number | null, selected: boolean, onGround: boolean) {
  const rot = heading !== null && Number.isFinite(heading) ? Math.round(heading) : 0;
  const fill = selected ? '#1F5BFF' : onGround ? '#5B6475' : '#0B1F4D';
  const size = selected ? 38 : 26;
  const halo = selected
    ? `<circle cx="19" cy="19" r="17" fill="#1F5BFF" fill-opacity="0.18" stroke="#1F5BFF" stroke-opacity="0.35" stroke-width="1"/>`
    : '';
  const scale = selected ? 1.15 : 0.85;
  const cx = size / 2;

  const html = `<svg width="${size}" height="${size}" viewBox="0 0 ${size} ${size}" style="display:block;overflow:visible;">
    ${halo}
    <g transform="translate(${cx}, ${cx}) rotate(${rot}) scale(${scale})">
      <path d="M0 -11 L2.6 -3.2 L10.5 1.8 L10.5 3.6 L2.6 1.5 L2.6 7.4 L5.4 9.5 L5.4 11 L0 9.4 L-5.4 11 L-5.4 9.5 L-2.6 7.4 L-2.6 1.5 L-10.5 3.6 L-10.5 1.8 L-2.6 -3.2 Z" fill="${fill}" stroke="#FFFFFF" stroke-width="0.9" stroke-linejoin="round"/>
    </g>
  </svg>`;

  return L.divIcon({
    className: 'aircraft-marker-wrapper',
    html,
    iconSize: [size, size],
    iconAnchor: [cx, cx],
  });
}

function buildAirportIcon(iata: string) {
  return L.divIcon({
    className: 'airport-marker-wrapper',
    html: `<div style="display:flex;align-items:center;gap:4px;white-space:nowrap;transform:translate(-5px,-50%);pointer-events:none;">
      <span style="width:9px;height:9px;border-radius:9999px;background:#FFFFFF;border:2.2px solid #1F5BFF;display:inline-block;box-shadow:0 1px 3px rgba(11,31,77,0.2);"></span>
      <span style="font-family:'Plus Jakarta Sans',sans-serif;font-size:11px;font-weight:700;color:#0B1F4D;text-shadow:0 0 3px #FFFFFF,0 0 5px #FFFFFF;">${iata}</span>
    </div>`,
    iconSize: [52, 18],
    iconAnchor: [5, 9],
  });
}

export function RadarMap({
  states,
  selectedIcao,
  track,
  center,
  zoom,
  userLocation,
  onSelectAircraft,
  onBoundsChange,
  flyToTrigger = 0,
}: RadarMapProps) {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const mapRef = useRef<L.Map | null>(null);
  const aircraftLayerRef = useRef<L.LayerGroup | null>(null);
  const trackLayerRef = useRef<L.LayerGroup | null>(null);
  const airportLayerRef = useRef<L.LayerGroup | null>(null);
  const userMarkerRef = useRef<L.CircleMarker | null>(null);
  const onSelectRef = useRef(onSelectAircraft);
  const onBoundsRef = useRef(onBoundsChange);
  const initialMountRef = useRef(true);

  onSelectRef.current = onSelectAircraft;
  onBoundsRef.current = onBoundsChange;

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

    L.tileLayer('https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png', {
      attribution: '&copy; OpenStreetMap &copy; CARTO',
      subdomains: 'abcd',
      maxZoom: 19,
    }).addTo(map);

    airportLayerRef.current = L.layerGroup().addTo(map);
    trackLayerRef.current = L.layerGroup().addTo(map);
    aircraftLayerRef.current = L.layerGroup().addTo(map);

    // Draw major reference airport markers
    for (const apt of AIRPORTS) {
      L.marker([apt.lat, apt.lon], {
        icon: buildAirportIcon(apt.iata),
        interactive: false,
      }).addTo(airportLayerRef.current);
    }

    const emitBounds = () => {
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
    };

    map.on('moveend', emitBounds);
    mapRef.current = map;

    // Ensure accurate sizing inside flex/grid containers
    requestAnimationFrame(() => map.invalidateSize());

    return () => {
      map.off('moveend', emitBounds);
      map.remove();
      mapRef.current = null;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // Fly to new center when explicitly triggered (region switch / locate me / select search)
  useEffect(() => {
    if (initialMountRef.current) {
      initialMountRef.current = false;
      return;
    }
    const map = mapRef.current;
    if (!map) return;
    map.flyTo(center, zoom, { duration: 0.9 });
  }, [flyToTrigger, center[0], center[1], zoom]);

  // Update user GPS pin
  useEffect(() => {
    const map = mapRef.current;
    if (!map) return;
    if (userMarkerRef.current) {
      userMarkerRef.current.remove();
      userMarkerRef.current = null;
    }
    if (userLocation) {
      userMarkerRef.current = L.circleMarker(userLocation, {
        radius: 7,
        fillColor: '#1F5BFF',
        fillOpacity: 0.95,
        color: '#FFFFFF',
        weight: 2.5,
      }).addTo(map);
    }
  }, [userLocation]);

  // Render live aircraft markers
  useEffect(() => {
    const layer = aircraftLayerRef.current;
    if (!layer) return;
    layer.clearLayers();

    for (const ac of states) {
      if (ac.latitude === null || ac.longitude === null) continue;
      const isSelected = ac.icao24 === selectedIcao;
      const marker = L.marker([ac.latitude, ac.longitude], {
        icon: buildPlaneIcon(ac.true_track, isSelected, ac.on_ground),
        zIndexOffset: isSelected ? 1000 : ac.on_ground ? -100 : 100,
      });

      const label = ac.callsign || ac.icao24.toUpperCase();
      marker.bindTooltip(label, {
        direction: 'top',
        offset: [0, isSelected ? -14 : -10],
        opacity: 0.96,
      });

      marker.on('click', () => {
        onSelectRef.current(ac);
      });

      marker.addTo(layer);
    }
  }, [states, selectedIcao]);

  // Render observed trajectory polyline
  useEffect(() => {
    const layer = trackLayerRef.current;
    if (!layer) return;
    layer.clearLayers();

    if (track.length >= 2) {
      const latLngs: [number, number][] = track.map((w) => [w.latitude, w.longitude]);
      L.polyline(latLngs, {
        color: '#1F5BFF',
        weight: 3,
        opacity: 0.9,
      }).addTo(layer);

      const start = latLngs[0];
      L.circleMarker(start, {
        radius: 4.5,
        fillColor: '#FFFFFF',
        fillOpacity: 1,
        color: '#1F5BFF',
        weight: 2,
      }).addTo(layer);
    }
  }, [track]);

  return <div ref={containerRef} className="w-full h-full min-h-[420px]" aria-label="Live ADS-B flight radar map" />;
}
