import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  ArrowUpRight,
  Box,
  Clock,
  Compass,
  Layers,
  MapPin,
  Navigation,
  Plane,
  Radio,
  RefreshCw,
} from 'lucide-react';
import type { AircraftState, OpenSkyFlight, WeatherCurrent } from '../types/opensky';
import {
  fetchAirportFlights,
  fetchFlightRoute,
  fetchLiveStates,
  fetchWeather,
  lookupAircraftMeta,
} from '../lib/openskyApi';
import {
  bboxAroundPoint,
  compassDirection,
  weatherCodeLabel,
  haversineKm,
} from '../lib/geo';
import { classifyAircraft, type AircraftMeta, type FlightRouteInfo } from '../lib/aircraftTypes';
import { TOP_AIRPORTS_3D, type TopAirport3D } from '../data/topAirports3d';
import {
  Airport3DScene,
  type SceneFlight,
  type SceneRoute,
} from './Airport3DScene';

interface Airports3DViewProps {
  onOpenRadar?: (lat: number, lon: number) => void;
}

interface SelectedFlightInfo {
  icao24: string;
  callsign: string;
  typeCode: string | null;
  registration: string | null;
  lat: number;
  lon: number;
  altM: number | null;
  velocityMs: number | null;
  headingDeg: number | null;
  onGround: boolean;
  live: boolean;
  originHint: string | null;
  destHint: string | null;
}

function toSelected(state: AircraftState, live: boolean): SelectedFlightInfo {
  return {
    icao24: state.icao24,
    callsign: state.callsign?.trim() || state.icao24.toUpperCase(),
    typeCode: state.typeCode ?? null,
    registration: state.registration ?? null,
    lat: state.latitude ?? 0,
    lon: state.longitude ?? 0,
    altM: state.baro_altitude,
    velocityMs: state.velocity,
    headingDeg: state.true_track,
    onGround: state.on_ground,
    live,
    originHint: null,
    destHint: null,
  };
}

export function Airports3DView({ onOpenRadar }: Airports3DViewProps) {
  const [airport, setAirport] = useState<TopAirport3D>(TOP_AIRPORTS_3D[5]); // London Heathrow
  const [liveStates, setLiveStates] = useState<AircraftState[]>([]);
  const [liveLoading, setLiveLoading] = useState(false);
  const [liveError, setLiveError] = useState<string | null>(null);
  const [weather, setWeather] = useState<WeatherCurrent | null>(null);
  const [refreshTick, setRefreshTick] = useState(0);

  const [boardFlights, setBoardFlights] = useState<OpenSkyFlight[]>([]);
  const [boardLoading, setBoardLoading] = useState(false);

  const [selected, setSelected] = useState<SelectedFlightInfo | null>(null);
  const [selectedMeta, setSelectedMeta] = useState<AircraftMeta | null>(null);
  const [routeInfo, setRouteInfo] = useState<FlightRouteInfo | null>(null);
  const [routeLoading, setRouteLoading] = useState(false);

  const metaRequestRef = useRef<Set<string>>(new Set());

  // Reset selection when switching airport
  useEffect(() => {
    setSelected(null);
    setSelectedMeta(null);
    setRouteInfo(null);
  }, [airport.icao]);

  // Load live traffic, weather and recent departures for the airport
  useEffect(() => {
    let cancelled = false;
    setLiveLoading(true);
    setLiveError(null);

    const box = bboxAroundPoint(airport.lat, airport.lon, 110);
    fetchLiveStates(box)
      .then((res) => {
        if (cancelled) return;
        const sorted = res.states
          .filter((s) => s.latitude !== null && s.longitude !== null)
          .sort(
            (a, b) =>
              haversineKm(airport.lat, airport.lon, a.latitude!, a.longitude!) -
              haversineKm(airport.lat, airport.lon, b.latitude!, b.longitude!)
          );
        setLiveStates(sorted);
      })
      .catch((err) => {
        if (cancelled) return;
        setLiveStates([]);
        setLiveError(err instanceof Error ? err.message : 'Live traffic unavailable.');
      })
      .finally(() => {
        if (!cancelled) setLiveLoading(false);
      });

    fetchWeather(airport.lat, airport.lon)
      .then((w) => {
        if (!cancelled) setWeather(w);
      })
      .catch(() => {
        if (!cancelled) setWeather(null);
      });

    return () => {
      cancelled = true;
    };
  }, [airport, refreshTick]);

  useEffect(() => {
    let cancelled = false;
    setBoardLoading(true);
    setBoardFlights([]);
    fetchAirportFlights('departure', airport.icao)
      .then((res) => {
        if (cancelled) return;
        const sorted = [...res.flights].sort((a, b) => b.firstSeen - a.firstSeen).slice(0, 8);
        setBoardFlights(sorted);
      })
      .catch(() => {
        if (!cancelled) setBoardFlights([]);
      })
      .finally(() => {
        if (!cancelled) setBoardLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [airport.icao]);

  // Periodic live refresh
  useEffect(() => {
    const timer = window.setInterval(() => {
      if (!document.hidden) setRefreshTick((t) => t + 1);
    }, 20000);
    return () => window.clearInterval(timer);
  }, []);

  // Lookup aircraft type/registration metadata for the selected aircraft
  useEffect(() => {
    if (!selected) {
      setSelectedMeta(null);
      return;
    }
    const key = selected.icao24.toLowerCase();
    if (!/^[0-9a-f]{6}$/.test(key) || metaRequestRef.current.has(key)) return;
    metaRequestRef.current.add(key);
    lookupAircraftMeta(key)
      .then((meta) => {
        if (meta) setSelectedMeta(meta);
      })
      .catch(() => {
        // ignore lookup failure
      });
  }, [selected]);

  // Fetch route (origin → destination) for selected callsign
  useEffect(() => {
    if (!selected) {
      setRouteInfo(null);
      return;
    }
    const cs = selected.callsign.trim().toUpperCase();
    if (!/^[A-Z0-9]{3,10}$/.test(cs)) {
      setRouteInfo(null);
      return;
    }
    let cancelled = false;
    setRouteLoading(true);
    fetchFlightRoute(cs)
      .then((res) => {
        if (!cancelled) setRouteInfo(res);
      })
      .catch(() => {
        if (!cancelled) setRouteInfo(null);
      })
      .finally(() => {
        if (!cancelled) setRouteLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [selected]);

  const selectLive = useCallback((ac: AircraftState) => {
    if (ac.latitude === null || ac.longitude === null) return;
    setSelected(toSelected(ac, true));
  }, []);

  const selectFromBoard = useCallback(
    (fl: OpenSkyFlight) => {
      const live = liveStates.find((s) => s.icao24.toLowerCase() === fl.icao24.toLowerCase());
      if (live && live.latitude !== null && live.longitude !== null) {
        setSelected(toSelected(live, true));
        return;
      }
      // Board flight not live: park the 3D model on the apron near the terminal
      setSelected({
        icao24: fl.icao24.toLowerCase().padEnd(6, '0').slice(0, 6),
        callsign: fl.callsign?.trim() || fl.icao24.toUpperCase(),
        typeCode: null,
        registration: null,
        lat: airport.lat + 0.012,
        lon: airport.lon + 0.018,
        altM: 0,
        velocityMs: 0,
        headingDeg: 90,
        onGround: true,
        live: false,
        originHint: fl.estDepartureAirport,
        destHint: fl.estArrivalAirport,
      });
    },
    [liveStates, airport]
  );

  const sceneFlights: SceneFlight[] = useMemo(() => {
    const list: SceneFlight[] = liveStates.slice(0, 40).map((s) => ({
      icao24: s.icao24,
      callsign: s.callsign?.trim() || s.icao24.toUpperCase(),
      typeCode: s.typeCode ?? null,
      lat: s.latitude!,
      lon: s.longitude!,
      altM: s.baro_altitude,
      velocityMs: s.velocity,
      headingDeg: s.true_track,
      onGround: s.on_ground,
      category: classifyAircraft({
        typeCode: s.typeCode,
        callsign: s.callsign,
        baroAltitude: s.baro_altitude,
        velocity: s.velocity,
        onGround: s.on_ground,
      }),
    }));

    if (selected) {
      if (!selected.live || !list.some((f) => f.icao24 === selected.icao24)) {
        const typeCode = selected.typeCode || selectedMeta?.typeCode || null;
        list.push({
          icao24: selected.icao24,
          callsign: selected.callsign,
          typeCode,
          lat: selected.lat,
          lon: selected.lon,
          altM: selected.altM,
          velocityMs: selected.velocityMs,
          headingDeg: selected.headingDeg,
          onGround: selected.onGround,
          category: classifyAircraft({
            typeCode,
            callsign: selected.callsign,
            baroAltitude: selected.altM,
            velocity: selected.velocityMs,
            onGround: selected.onGround,
          }),
        });
      } else {
        list.forEach((f) => {
          if (f.icao24 === selected.icao24) {
            f.typeCode = f.typeCode || selected.typeCode || selectedMeta?.typeCode || null;
          }
        });
      }
    }
    return list;
  }, [liveStates, selected, selectedMeta]);

  const sceneRoute: SceneRoute | null = useMemo(() => {
    if (!routeInfo) return null;
    const o = routeInfo.origin;
    const d = routeInfo.destination;
    return {
      origin:
        o && o.lat !== null && o.lon !== null
          ? {
              lat: o.lat,
              lon: o.lon,
              label: o.iata || o.icao || o.name || 'ORIGIN',
            }
          : null,
      destination:
        d && d.lat !== null && d.lon !== null
          ? {
              lat: d.lat,
              lon: d.lon,
              label: d.iata || d.icao || d.name || 'DEST',
            }
          : null,
    };
  }, [routeInfo]);

  const selectedCategory = selected
    ? classifyAircraft({
        typeCode: selected.typeCode || selectedMeta?.typeCode,
        callsign: selected.callsign,
        baroAltitude: selected.altM,
        velocity: selected.velocityMs,
        onGround: selected.onGround,
      })
    : null;

  const selectedTypeLabel =
    selectedMeta?.model || selectedMeta?.typeCode || selected?.typeCode || 'Unknown type';
  const selectedRegistration = selectedMeta?.registration || selected?.registration || '—';
  const selectedDistanceKm = selected
    ? haversineKm(airport.lat, airport.lon, selected.lat, selected.lon)
    : null;

  return (
    <div className="flex-1 bg-[#F4F7FC] min-h-[calc(100vh-56px)] md:min-h-screen flex flex-col">
      <div className="p-4 md:p-6 flex flex-col gap-4 max-w-[1500px] mx-auto w-full">
        <header className="flex flex-wrap items-end justify-between gap-3">
          <div>
            <h1 className="font-display text-2xl md:text-3xl font-extrabold tracking-tight text-[#0B1F4D] flex items-center gap-2">
              <Box className="w-6 h-6 text-[#1F5BFF]" />
              World Airports 3D
            </h1>
            <p className="text-sm text-[#526074] mt-0.5">
              Top 10 busiest airports, live aircraft mapped in 3D, and route coordinates on the model.
            </p>
          </div>
          <button
            type="button"
            onClick={() => setRefreshTick((t) => t + 1)}
            className="inline-flex items-center gap-1.5 h-9 px-3.5 rounded-full bg-white border border-white shadow-sm text-xs font-semibold text-[#0F172A] hover:text-[#1F5BFF]"
          >
            <RefreshCw className={`w-3.5 h-3.5 ${liveLoading ? 'animate-spin' : ''}`} />
            Refresh live
          </button>
        </header>

        {/* Top 10 airport picker */}
        <div className="flex gap-2 overflow-x-auto pb-1">
          {TOP_AIRPORTS_3D.map((apt) => {
            const active = apt.icao === airport.icao;
            return (
              <button
                key={apt.icao}
                type="button"
                onClick={() => setAirport(apt)}
                className={`shrink-0 px-3.5 py-2 rounded-2xl border text-left transition-all ${
                  active
                    ? 'bg-[#0B1F4D] border-[#0B1F4D] text-white shadow-md'
                    : 'bg-white border-white text-[#0F172A] hover:border-[#1F5BFF]/40 shadow-sm'
                }`}
              >
                <div className="flex items-center gap-1.5">
                  <span
                    className={`font-mono text-[10px] font-bold ${
                      active ? 'text-[#7DD3FC]' : 'text-[#94A3B8]'
                    }`}
                  >
                    #{apt.rank}
                  </span>
                  <span className="font-display text-sm font-extrabold">{apt.iata}</span>
                </div>
                <div
                  className={`text-[10px] whitespace-nowrap ${active ? 'text-white/75' : 'text-[#64748B]'}`}
                >
                  {apt.city} · {apt.passengersM}M
                </div>
              </button>
            );
          })}
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-12 gap-4 items-start">
          {/* 3D viewport */}
          <section className="lg:col-span-8 flex flex-col gap-3">
            <div className="relative rounded-[28px] overflow-hidden border border-white shadow-[0_20px_50px_rgba(11,31,77,0.16)] h-[54vh] min-h-[420px] lg:h-[590px] bg-[#060F22]">
              <Airport3DScene
                airport={airport}
                flights={sceneFlights}
                selectedIcao={selected?.icao24 ?? null}
                route={sceneRoute}
                onSelectFlight={(icao) => {
                  const live = liveStates.find((s) => s.icao24 === icao);
                  if (live) {
                    selectLive(live);
                    return;
                  }
                  if (selected && selected.icao24 === icao) return;
                  const f = sceneFlights.find((x) => x.icao24 === icao);
                  if (f) {
                    setSelected({
                      icao24: f.icao24,
                      callsign: f.callsign,
                      typeCode: f.typeCode,
                      registration: null,
                      lat: f.lat,
                      lon: f.lon,
                      altM: f.altM,
                      velocityMs: f.velocityMs,
                      headingDeg: f.headingDeg,
                      onGround: f.onGround,
                      live: false,
                      originHint: null,
                      destHint: null,
                    });
                  }
                }}
              />

              {/* Airport info overlay */}
              <div className="absolute top-3 left-3 right-3 flex items-start justify-between gap-2 pointer-events-none">
                <div className="glass-dark text-white rounded-2xl px-3.5 py-2.5 border border-white/15 max-w-[70%]">
                  <div className="flex items-center gap-2">
                    <span className="font-display text-lg font-extrabold">{airport.iata}</span>
                    <span className="font-mono text-[11px] text-[#7DD3FC]">{airport.icao}</span>
                    <span className="text-[10px] px-1.5 py-0.5 rounded-full bg-white/15">
                      #{airport.rank} busiest · {airport.passengersM}M pax
                    </span>
                  </div>
                  <p className="text-[11px] text-white/85 truncate">{airport.name}</p>
                  <p className="font-mono text-[10px] text-white/65">
                    {airport.lat.toFixed(4)}°, {airport.lon.toFixed(4)}° · {airport.runwaysLabel}
                  </p>
                </div>
                <div className="flex flex-col items-end gap-1.5 pointer-events-auto">
                  {weather && (
                    <div className="glass-dark text-white rounded-2xl px-3 py-2 border border-white/15 text-right">
                      <div className="font-display text-lg font-bold leading-none">
                        {Math.round(weather.temperature_2m)}°C
                      </div>
                      <div className="text-[10px] text-white/75 mt-0.5">
                        {weatherCodeLabel(weather.weather_code)}
                      </div>
                      <div className="font-mono text-[10px] text-[#7DD3FC]">
                        {Math.round(weather.wind_speed_10m)} kts{' '}
                        {compassDirection(weather.wind_direction_10m)}
                      </div>
                    </div>
                  )}
                  {onOpenRadar && (
                    <button
                      type="button"
                      onClick={() => onOpenRadar(airport.lat, airport.lon)}
                      className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-[11px] font-semibold shadow"
                    >
                      <Compass className="w-3.5 h-3.5" />
                      Open on Radar
                    </button>
                  )}
                </div>
              </div>

              {/* Legend / hint */}
              <div className="absolute bottom-3 left-3 right-3 flex flex-wrap items-center justify-between gap-2 pointer-events-none">
                <div className="glass-dark text-white/85 rounded-full px-3 py-1.5 text-[10.5px] flex items-center gap-2">
                  <Navigation className="w-3 h-3 text-[#7DD3FC]" />
                  Drag to orbit · Scroll to zoom · Tap an aircraft model
                </div>
                <div className="glass-dark text-white/85 rounded-full px-3 py-1.5 text-[10.5px] flex items-center gap-2.5">
                  <span className="flex items-center gap-1">
                    <span className="w-2 h-2 rounded-full bg-[#1F5BFF] inline-block" /> Jumbo
                  </span>
                  <span className="flex items-center gap-1">
                    <span className="w-2 h-2 rounded-full bg-[#38BDF8] inline-block" /> Jet
                  </span>
                  <span className="flex items-center gap-1">
                    <span className="w-2 h-2 rounded-full bg-[#F59E0B] inline-block" /> Selected
                  </span>
                  <span className="flex items-center gap-1">
                    <span className="w-2 h-2 rounded-full bg-[#22D3EE] inline-block" /> Route
                  </span>
                </div>
              </div>

              {selected && (
                <div className="absolute bottom-14 left-3 glass-dark text-white rounded-2xl px-3.5 py-2 border border-[#F59E0B]/40 text-[11px] max-w-[78%] pointer-events-none">
                  <span className="font-bold text-[#FDE68A]">{selected.callsign}</span>
                  <span className="text-white/75"> · {selectedTypeLabel}</span>
                  <span className="font-mono text-white/70">
                    {' '}
                    · {selected.lat.toFixed(3)}°, {selected.lon.toFixed(3)}°
                  </span>
                </div>
              )}
            </div>

            {/* Runway list strip */}
            <div className="bg-white/85 border border-white rounded-2xl px-3.5 py-2.5 flex items-center gap-2 overflow-x-auto shadow-sm">
              <Layers className="w-4 h-4 text-[#1F5BFF] shrink-0" />
              <span className="text-[11px] font-semibold text-[#0B1F4D] shrink-0">
                Runways ({airport.runways.length})
              </span>
              {airport.runways.map((r) => (
                <span
                  key={r.ident}
                  className="shrink-0 font-mono text-[10.5px] text-[#334155] bg-[#0F172A]/[0.05] rounded-full px-2.5 py-1"
                >
                  {r.ident} · {r.lengthM.toLocaleString()} m
                </span>
              ))}
            </div>
          </section>

          {/* Side panel */}
          <aside className="lg:col-span-4 flex flex-col gap-3">
            {/* Selected flight + route coordinates */}
            <div className="bg-white rounded-[24px] border border-white shadow-sm p-4 flex flex-col gap-3">
              <div className="flex items-center justify-between">
                <h2 className="font-display text-sm font-bold text-[#0B1F4D] flex items-center gap-1.5">
                  <Plane className="w-4 h-4 text-[#1F5BFF]" />
                  Route Lineup &amp; Coordinates
                </h2>
                {routeLoading && <RefreshCw className="w-3.5 h-3.5 text-[#1F5BFF] animate-spin" />}
              </div>

              {!selected ? (
                <p className="text-xs text-[#526074] bg-[#F4F7FC] rounded-2xl p-3">
                  Pick an aircraft from the live lineup below or tap a 3D model to see its type,
                  route and airport coordinates mapped on the model.
                </p>
              ) : (
                <>
                  <div className="flex items-center justify-between gap-2">
                    <div className="min-w-0">
                      <div className="font-display text-lg font-extrabold text-[#0B1F4D] truncate">
                        {selected.callsign}
                      </div>
                      <div className="text-[11px] text-[#526074] truncate">
                        {selectedTypeLabel}
                        {selectedCategory ? ` · ${selectedCategory}` : ''} · {selectedRegistration}
                      </div>
                    </div>
                    <span
                      className={`shrink-0 text-[10px] font-semibold px-2 py-1 rounded-full ${
                        selected.live
                          ? 'bg-[#ECFDF5] text-[#059669]'
                          : 'bg-[#FEF3C7] text-[#B45309]'
                      }`}
                    >
                      {selected.live ? 'LIVE' : 'ON GROUND'}
                    </span>
                  </div>

                  <div className="grid grid-cols-2 gap-2 text-xs">
                    <div className="bg-[#F4F7FC] rounded-xl px-3 py-2">
                      <span className="text-[10px] text-[#64748B] block">Position</span>
                      <span className="font-mono text-[11px] font-semibold text-[#0F172A]">
                        {selected.lat.toFixed(4)}°, {selected.lon.toFixed(4)}°
                      </span>
                    </div>
                    <div className="bg-[#F4F7FC] rounded-xl px-3 py-2">
                      <span className="text-[10px] text-[#64748B] block">From Airport</span>
                      <span className="font-mono text-[11px] font-semibold text-[#1F5BFF]">
                        {selectedDistanceKm !== null ? `${selectedDistanceKm.toFixed(1)} km` : '—'}
                      </span>
                    </div>
                    <div className="bg-[#F4F7FC] rounded-xl px-3 py-2">
                      <span className="text-[10px] text-[#64748B] block">Altitude</span>
                      <span className="font-mono text-[11px] font-semibold text-[#0F172A]">
                        {selected.altM !== null && selected.altM > 0
                          ? `${Math.round(selected.altM * 3.28084).toLocaleString()} ft`
                          : 'Ground'}
                      </span>
                    </div>
                    <div className="bg-[#F4F7FC] rounded-xl px-3 py-2">
                      <span className="text-[10px] text-[#64748B] block">Speed / Heading</span>
                      <span className="font-mono text-[11px] font-semibold text-[#0F172A]">
                        {selected.velocityMs !== null
                          ? `${Math.round(selected.velocityMs * 1.94384)} kts`
                          : '—'}
                        {selected.headingDeg !== null
                          ? ` · ${Math.round(selected.headingDeg)}°`
                          : ''}
                      </span>
                    </div>
                  </div>

                  {/* Route origin → destination */}
                  <div className="rounded-2xl border border-[#D0D7E6] p-3 flex flex-col gap-2">
                    <div className="flex items-center justify-between text-[11px] font-semibold text-[#0B1F4D]">
                      <span>Flight Route</span>
                      <span className="text-[10px] font-normal text-[#64748B]">
                        {routeInfo?.airline?.name || 'Route lookup'}
                      </span>
                    </div>
                    {routeInfo?.origin || routeInfo?.destination ? (
                      <>
                        <div className="flex items-center justify-between gap-2">
                          <div className="min-w-0">
                            <div className="font-display text-base font-extrabold text-[#0B1F4D]">
                              {routeInfo.origin?.iata || routeInfo.origin?.icao || '—'}
                            </div>
                            <div className="text-[10.5px] text-[#526074] truncate">
                              {routeInfo.origin?.city || routeInfo.origin?.name || selected.originHint || 'Origin'}
                            </div>
                            <div className="font-mono text-[10px] text-[#64748B]">
                              {routeInfo.origin?.lat != null && routeInfo.origin?.lon != null
                                ? `${routeInfo.origin.lat.toFixed(2)}°, ${routeInfo.origin.lon.toFixed(2)}°`
                                : 'Coords unavailable'}
                            </div>
                          </div>
                          <Plane className="w-4 h-4 text-[#1F5BFF] rotate-90 shrink-0" />
                          <div className="min-w-0 text-right">
                            <div className="font-display text-base font-extrabold text-[#1F5BFF]">
                              {routeInfo.destination?.iata || routeInfo.destination?.icao || '—'}
                            </div>
                            <div className="text-[10.5px] text-[#526074] truncate">
                              {routeInfo.destination?.city || routeInfo.destination?.name || selected.destHint || 'Destination'}
                            </div>
                            <div className="font-mono text-[10px] text-[#64748B]">
                              {routeInfo.destination?.lat != null && routeInfo.destination?.lon != null
                                ? `${routeInfo.destination.lat.toFixed(2)}°, ${routeInfo.destination.lon.toFixed(2)}°`
                                : 'Coords unavailable'}
                            </div>
                          </div>
                        </div>
                        {sceneRoute?.origin && sceneRoute.destination && (
                          <p className="text-[10px] text-[#64748B] bg-[#F4F7FC] rounded-lg px-2 py-1.5">
                            Route arc mapped on the 3D model from {sceneRoute.origin.label} to{' '}
                            {sceneRoute.destination.label}. Both endpoints show their coordinates on
                            the model.
                          </p>
                        )}
                      </>
                    ) : routeLoading ? (
                      <div className="h-10 rounded-xl bg-[#F4F7FC] animate-pulse" />
                    ) : (
                      <p className="text-[11px] text-[#64748B]">
                        No public route filed for {selected.callsign}.
                      </p>
                    )}
                  </div>
                </>
              )}
            </div>

            {/* Live aircraft lineup */}
            <div className="bg-white rounded-[24px] border border-white shadow-sm p-4 flex flex-col gap-2.5">
              <div className="flex items-center justify-between">
                <h2 className="font-display text-sm font-bold text-[#0B1F4D] flex items-center gap-1.5">
                  <Radio className="w-4 h-4 text-[#1F5BFF]" />
                  Live Aircraft near {airport.iata}
                </h2>
                <span className="text-[10.5px] text-[#64748B] font-mono">
                  {liveLoading ? 'Loading…' : `${liveStates.length} in range`}
                </span>
              </div>
              {liveError ? (
                <div className="text-[11px] text-[#78350F] bg-[#FEF3C7] rounded-xl p-2.5">
                  {liveError}
                </div>
              ) : liveLoading && liveStates.length === 0 ? (
                <div className="h-24 rounded-2xl bg-[#F4F7FC] animate-pulse" />
              ) : liveStates.length === 0 ? (
                <p className="text-[11px] text-[#64748B] bg-[#F4F7FC] rounded-2xl p-3">
                  No live aircraft in range right now. Try another airport or refresh.
                </p>
              ) : (
                <div className="flex flex-col divide-y divide-[#E3E9F4] max-h-64 overflow-y-auto rounded-2xl bg-[#FAFBFE] border border-[#E3E9F4]">
                  {liveStates.slice(0, 16).map((ac) => {
                    const cs = ac.callsign?.trim() || ac.icao24.toUpperCase();
                    const dist = haversineKm(airport.lat, airport.lon, ac.latitude!, ac.longitude!);
                    const active = selected?.icao24 === ac.icao24;
                    return (
                      <button
                        key={ac.icao24}
                        type="button"
                        onClick={() => selectLive(ac)}
                        className={`px-3 py-2 text-left flex items-center justify-between gap-2 transition-colors ${
                          active ? 'bg-[#1F5BFF]/10' : 'hover:bg-white'
                        }`}
                      >
                        <div className="min-w-0">
                          <div className="text-xs font-bold text-[#0F172A] truncate">
                            {cs}{' '}
                            <span className="font-mono font-normal text-[10px] text-[#64748B]">
                              {ac.typeCode || ''}
                            </span>
                          </div>
                          <div className="font-mono text-[10px] text-[#64748B]">
                            {ac.latitude!.toFixed(2)}°, {ac.longitude!.toFixed(2)}° ·{' '}
                            {ac.on_ground
                              ? 'Ground'
                              : `${Math.round((ac.baro_altitude ?? 0) * 3.28084).toLocaleString()} ft`}
                          </div>
                        </div>
                        <span className="font-mono text-[10px] text-[#1F5BFF] shrink-0">
                          {dist.toFixed(0)} km
                        </span>
                      </button>
                    );
                  })}
                </div>
              )}
            </div>

            {/* Recent departure board */}
            <div className="bg-white rounded-[24px] border border-white shadow-sm p-4 flex flex-col gap-2.5">
              <div className="flex items-center justify-between">
                <h2 className="font-display text-sm font-bold text-[#0B1F4D] flex items-center gap-1.5">
                  <Clock className="w-4 h-4 text-[#1F5BFF]" />
                  Recent Departures from {airport.iata}
                </h2>
                {boardLoading && <RefreshCw className="w-3.5 h-3.5 text-[#1F5BFF] animate-spin" />}
              </div>
              {boardFlights.length === 0 ? (
                <p className="text-[11px] text-[#64748B] bg-[#F4F7FC] rounded-2xl p-3">
                  {boardLoading ? 'Loading departure board…' : 'No recent departures logged.'}
                </p>
              ) : (
                <div className="flex flex-col gap-1">
                  {boardFlights.map((fl, idx) => (
                    <button
                      key={`${fl.icao24}-${fl.firstSeen}-${idx}`}
                      type="button"
                      onClick={() => selectFromBoard(fl)}
                      className="px-2.5 py-2 rounded-xl text-left hover:bg-[#1F5BFF]/10 flex items-center justify-between gap-2"
                    >
                      <div className="min-w-0">
                        <div className="text-xs font-semibold text-[#0F172A] truncate">
                          {fl.callsign?.trim() || fl.icao24.toUpperCase()}
                        </div>
                        <div className="font-mono text-[10px] text-[#64748B]">
                          {fl.estDepartureAirport || '????'} → {fl.estArrivalAirport || '????'}
                        </div>
                      </div>
                      <ArrowUpRight className="w-3.5 h-3.5 text-[#1F5BFF] shrink-0" />
                    </button>
                  ))}
                </div>
              )}
            </div>

            <div className="bg-white/70 border border-white rounded-2xl px-3.5 py-2.5 text-[10.5px] text-[#64748B] flex items-start gap-2">
              <MapPin className="w-3.5 h-3.5 text-[#1F5BFF] shrink-0 mt-0.5" />
              <span>
                Live aircraft positions are mapped around the airport model at true local scale
                (1 unit = 100 m). Route arcs are compressed to fit the model and labeled with
                origin and destination coordinates. Aircraft models are drawn by type (jumbo,
                quad, widebody, narrowbody, regional, helicopter, military).
              </span>
            </div>
          </aside>
        </div>
      </div>
    </div>
  );
}
