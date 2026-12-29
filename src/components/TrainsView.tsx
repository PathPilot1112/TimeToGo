import { useEffect, useRef, useState } from 'react';
import L from 'leaflet';
import { Gauge, TrainFront } from 'lucide-react';
import { RAIL_CORRIDORS, type RailCorridor } from '../lib/airports';
import { fetchWeather } from '../lib/openskyApi';
import { weatherCodeLabel } from '../lib/geo';
import type { WeatherCurrent } from '../types/opensky';

const RAIL_IMG = '/src/assets/images/rail_highspeed_1798545026602.jpg';

function CorridorMap({ corridor }: { corridor: RailCorridor }) {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const mapRef = useRef<L.Map | null>(null);
  const layerRef = useRef<L.LayerGroup | null>(null);

  useEffect(() => {
    if (!containerRef.current || mapRef.current) return;
    const map = L.map(containerRef.current, {
      center: [corridor.stops[0].lat, corridor.stops[0].lon],
      zoom: 7,
      zoomControl: false,
    });
    L.control.zoom({ position: 'bottomright' }).addTo(map);
    L.tileLayer('https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png', {
      attribution: '&copy; OpenStreetMap &copy; CARTO',
      subdomains: 'abcd',
      maxZoom: 18,
    }).addTo(map);
    layerRef.current = L.layerGroup().addTo(map);
    mapRef.current = map;
    requestAnimationFrame(() => map.invalidateSize());
    return () => {
      map.remove();
      mapRef.current = null;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    const map = mapRef.current;
    const layer = layerRef.current;
    if (!map || !layer) return;
    layer.clearLayers();

    const coords: [number, number][] = corridor.stops.map((s) => [s.lat, s.lon]);
    L.polyline(coords, {
      color: '#1F5BFF',
      weight: 4.5,
      opacity: 0.9,
    }).addTo(layer);

    corridor.stops.forEach((s, idx) => {
      const isEndpoint = idx === 0 || idx === corridor.stops.length - 1;
      L.circleMarker([s.lat, s.lon], {
        radius: isEndpoint ? 7 : 5,
        fillColor: isEndpoint ? '#0B1F4D' : '#FFFFFF',
        fillOpacity: 1,
        color: '#1F5BFF',
        weight: 2.5,
      })
        .bindTooltip(s.name, { permanent: isEndpoint, direction: 'top', offset: [0, -8] })
        .addTo(layer);
    });

    const bounds = L.latLngBounds(coords);
    map.fitBounds(bounds, { padding: [50, 50], maxZoom: 13 });
  }, [corridor]);

  return <div ref={containerRef} className="w-full h-full min-h-[420px]" aria-label="Rail corridor map" />;
}

export function TrainsView() {
  const [activeId, setActiveId] = useState(RAIL_CORRIDORS[0].id);
  const corridor = RAIL_CORRIDORS.find((c) => c.id === activeId) ?? RAIL_CORRIDORS[0];
  const [weather, setWeather] = useState<WeatherCurrent | null>(null);
  const [imgFailed, setImgFailed] = useState(false);

  useEffect(() => {
    let cancelled = false;
    fetchWeather(corridor.destWeatherCoords.lat, corridor.destWeatherCoords.lon).then((res) => {
      if (!cancelled) setWeather(res);
    });
    return () => {
      cancelled = true;
    };
  }, [corridor.id]);

  // Compute upcoming estimated departure from frequency interval
  const nextDep = new Date(Date.now() + 8 * 60 * 1000);
  const formatStopTime = (offsetMin: number) =>
    new Date(nextDep.getTime() + offsetMin * 60 * 1000).toLocaleTimeString([], {
      hour: '2-digit',
      minute: '2-digit',
      hour12: false,
    });

  const lastStop = corridor.stops[corridor.stops.length - 1];

  return (
    <div className="flex-1 grid grid-cols-1 lg:grid-cols-12 min-h-[calc(100vh-56px)] md:min-h-screen bg-[#F6F8FC]">
      {/* Left 7 Columns: Live Rail Corridor Map */}
      <section className="lg:col-span-7 relative min-h-[460px] lg:min-h-screen border-b lg:border-b-0 lg:border-r border-[#D0D7E6] overflow-hidden flex flex-col">
        <div className="absolute inset-0">
          <CorridorMap corridor={corridor} />
        </div>

        <header className="relative z-10 p-4 md:p-5 flex flex-wrap items-center gap-2 pointer-events-none">
          <div className="pointer-events-auto flex flex-wrap items-center gap-1.5">
            {RAIL_CORRIDORS.map((c) => (
              <button
                key={c.id}
                type="button"
                onClick={() => setActiveId(c.id)}
                className={`px-3.5 py-1.5 rounded-full text-xs font-semibold transition-colors shadow-sm whitespace-nowrap ${
                  activeId === c.id
                    ? 'bg-[#1F5BFF] text-white'
                    : 'bg-white/95 backdrop-blur-md text-[#101828] border border-[#D0D7E6] hover:border-[#1F5BFF]'
                }`}
              >
                {c.name}
              </button>
            ))}
          </div>
        </header>

        <div className="relative z-10 mt-auto p-4 md:p-5 pointer-events-none">
          <article className="pointer-events-auto bg-[#0B1F4D] text-white rounded-3xl p-4 shadow-lg flex items-center justify-between gap-4 max-w-xl">
            <div className="flex items-center gap-3.5">
              <div className="w-10 h-10 rounded-full bg-[#1F5BFF] flex items-center justify-center shrink-0">
                <Gauge className="w-5 h-5" />
              </div>
              <div>
                <p className="text-xs text-white/70">Line Max Speed</p>
                <p className="font-display text-xl font-bold tabular-nums">{corridor.topSpeedKmh} km/h</p>
              </div>
            </div>
            <div className="text-right">
              <p className="text-xs text-white/70">Est. Arrival {lastStop.name}</p>
              <p className="font-display text-base font-semibold tabular-nums">
                {formatStopTime(lastStop.offsetMinutes)} · {lastStop.platform}
              </p>
            </div>
          </article>
        </div>
      </section>

      {/* Right 5 Columns: Stops, Image, Weather & Metro */}
      <section className="lg:col-span-5 bg-white p-5 md:p-6 flex flex-col gap-5 pb-24 md:pb-8 lg:max-h-screen lg:overflow-y-auto">
        <header className="flex items-start justify-between gap-3">
          <div>
            <div className="flex items-baseline gap-2.5">
              <h1 className="font-display text-2xl font-bold text-[#101828] tabular-nums">
                {corridor.code}
              </h1>
              <span className="text-xs font-semibold text-[#1F5BFF]">
                Every {corridor.frequencyMin} min
              </span>
            </div>
            <p className="text-sm text-[#5B6475] mt-0.5">{corridor.operator}</p>
          </div>
          <span className="text-[11px] font-mono text-[#5B6475] bg-[#F6F8FC] border border-[#D0D7E6] px-2.5 py-1 rounded-lg">
            Schedule
          </span>
        </header>

        <div className="rounded-3xl overflow-hidden border border-[#D0D7E6] h-36 bg-[#E8EEF8]">
          {!imgFailed ? (
            <img
              src={RAIL_IMG}
              alt="Modern high-speed airport rail train"
              referrerPolicy="no-referrer"
              onError={() => setImgFailed(true)}
              className="w-full h-full object-cover"
            />
          ) : (
            <div className="w-full h-full flex items-center justify-center text-[#0B1F4D]">
              <TrainFront className="w-10 h-10 opacity-50" />
            </div>
          )}
        </div>

        <div className="flex flex-col gap-2.5">
          <h2 className="font-display text-sm font-semibold text-[#101828]">
            Route Stops &amp; Estimated Times
          </h2>
          <div className="flex flex-col gap-2">
            {corridor.stops.map((stop, idx) => {
              const isLast = idx === corridor.stops.length - 1;
              return (
                <div
                  key={stop.name}
                  className={`px-4 py-3 rounded-2xl border flex items-center justify-between gap-3 ${
                    isLast
                      ? 'bg-[#E8EEF8] border-[#1F5BFF]/40'
                      : 'bg-[#F6F8FC] border-[#D0D7E6]'
                  }`}
                >
                  <div className="min-w-0">
                    <p className="text-sm font-semibold text-[#101828] truncate">{stop.name}</p>
                    <p className="text-xs text-[#5B6475]">
                      {stop.subtitle} · {stop.platform}
                    </p>
                  </div>
                  <span
                    className={`font-mono text-sm font-semibold tabular-nums shrink-0 ${
                      isLast ? 'text-[#1F5BFF]' : 'text-[#5B6475]'
                    }`}
                  >
                    {formatStopTime(stop.offsetMinutes)}
                  </span>
                </div>
              );
            })}
          </div>
        </div>

        <div className="grid grid-cols-2 gap-3">
          <article className="bg-[#F6F8FC] border border-[#D0D7E6] rounded-2xl p-4">
            <span className="text-xs text-[#5B6475]">Metro Connection</span>
            <p className="font-display text-sm font-semibold text-[#101828] mt-1">
              {corridor.metroConnection}
            </p>
          </article>
          <article className="bg-[#F6F8FC] border border-[#D0D7E6] rounded-2xl p-4">
            <span className="text-xs text-[#5B6475]">{corridor.destWeatherCoords.city} Weather</span>
            <p className="font-display text-lg font-bold text-[#101828] tabular-nums mt-0.5">
              {weather ? `${Math.round(weather.temperature_2m)}°C` : 'Loading…'}
            </p>
            <p className="text-xs text-[#5B6475]">
              {weather ? weatherCodeLabel(weather.weather_code) : 'Open-Meteo live'}
            </p>
          </article>
        </div>
      </section>
    </div>
  );
}
