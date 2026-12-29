import { useMemo, useState } from 'react';
import { Compass, Eye, Plane, Radar, RefreshCw } from 'lucide-react';
import type { AircraftState } from '../types/opensky';
import {
  bearingDeg,
  compassDirection,
  elevationAngleDeg,
  haversineKm,
  metersToFeet,
  msToFpm,
  msToKnots,
  positionSourceLabel,
} from '../lib/geo';

const A380_IMG = '/src/assets/images/aircraft_a380_spotter_1798545027216.jpg';

interface SpotterViewProps {
  states: AircraftState[];
  referencePoint: [number, number];
  highlightedIcao: string | null;
  loading: boolean;
  onRefresh: () => void;
  onTrackOnRadar: (ac: AircraftState) => void;
}

export function SpotterView({
  states,
  referencePoint,
  highlightedIcao,
  loading,
  onRefresh,
  onTrackOnRadar,
}: SpotterViewProps) {
  const [radiusKm, setRadiusKm] = useState(120);
  const [featuredIcao, setFeaturedIcao] = useState<string | null>(highlightedIcao);
  const [imgFailed, setImgFailed] = useState(false);

  const nearby = useMemo(() => {
    return states
      .filter((ac) => !ac.on_ground && ac.latitude !== null && ac.longitude !== null)
      .map((ac) => {
        const groundKm = haversineKm(
          referencePoint[0],
          referencePoint[1],
          ac.latitude as number,
          ac.longitude as number
        );
        const altKm = Math.max(0, (ac.baro_altitude ?? 0) / 1000);
        const slantKm = Math.sqrt(groundKm * groundKm + altKm * altKm);
        const elevation = elevationAngleDeg(groundKm, ac.baro_altitude);
        const bearing = bearingDeg(
          referencePoint[0],
          referencePoint[1],
          ac.latitude as number,
          ac.longitude as number
        );
        return { ac, groundKm, slantKm, elevation, bearing };
      })
      .filter((item) => item.groundKm <= radiusKm)
      .sort((a, b) => a.groundKm - b.groundKm);
  }, [states, referencePoint, radiusKm]);

  const activeItem =
    nearby.find((n) => n.ac.icao24 === (featuredIcao ?? highlightedIcao)) ?? nearby[0] ?? null;

  return (
    <div className="flex-1 p-5 md:p-7 flex flex-col gap-6 pb-24 md:pb-8 max-w-[1440px] mx-auto w-full">
      <header className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl md:text-[28px] font-bold tracking-tight text-[#101828]">
            Overhead Sky Spotter
          </h1>
          <p className="text-sm text-[#5B6475] mt-0.5">
            Live aircraft passing above your current horizon, ranked by ground distance and elevation angle.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <div className="inline-flex p-1 rounded-full bg-white border border-[#D0D7E6]">
            {[65, 120, 250].map((r) => (
              <button
                key={r}
                type="button"
                onClick={() => setRadiusKm(r)}
                className={`px-3 py-1 rounded-full text-xs font-semibold transition-colors whitespace-nowrap ${
                  radiusKm === r
                    ? 'bg-[#1F5BFF] text-white'
                    : 'text-[#5B6475] hover:text-[#101828]'
                }`}
              >
                {r} km
              </button>
            ))}
          </div>
          <span className="font-mono tabular-nums text-xs bg-white border border-[#D0D7E6] px-3 py-1.5 rounded-full text-[#101828]">
            {referencePoint[0].toFixed(3)}°, {referencePoint[1].toFixed(3)}°
          </span>
          <button
            type="button"
            onClick={onRefresh}
            aria-label="Refresh overhead aircraft"
            className="w-9 h-9 rounded-full bg-white border border-[#D0D7E6] flex items-center justify-center text-[#1F5BFF] hover:border-[#1F5BFF] transition-colors"
          >
            <RefreshCw className={`w-4 h-4 ${loading ? 'animate-spin' : ''}`} />
          </button>
        </div>
      </header>

      <section className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-stretch">
        {/* Hero Featured Overhead Aircraft (Deep Navy) */}
        <article className="lg:col-span-8 bg-[#0B1F4D] text-white rounded-3xl overflow-hidden flex flex-col shadow-md">
          <div className="relative h-64 md:h-72 bg-[#162038]">
            {!imgFailed ? (
              <img
                src={A380_IMG}
                alt="Wide-body airliner climbing overhead against a clear blue sky"
                referrerPolicy="no-referrer"
                onError={() => setImgFailed(true)}
                className="w-full h-full object-cover"
              />
            ) : (
              <div className="w-full h-full flex items-center justify-center bg-gradient-to-br from-[#0B1F4D] to-[#1F5BFF]/60">
                <Plane className="w-16 h-16 text-white/40" />
              </div>
            )}
            <div className="absolute inset-x-0 bottom-0 p-4 bg-gradient-to-t from-[#0B1F4D] via-[#0B1F4D]/80 to-transparent flex flex-wrap items-center justify-between gap-2">
              <div className="flex items-center gap-2 text-xs text-white/90">
                <Eye className="w-4 h-4 text-[#7CB3FF]" />
                <span>{activeItem ? (activeItem.elevation >= 30 ? 'High overhead' : 'Approaching horizon') : 'Scanning sky'}</span>
              </div>
              {activeItem && (
                <span className="font-mono tabular-nums text-xs font-semibold text-white">
                  Elevation {activeItem.elevation}° · {activeItem.slantKm.toFixed(1)} km slant
                </span>
              )}
            </div>
          </div>

          {activeItem ? (
            <div className="p-6 flex flex-col gap-5 flex-1 justify-between">
              <div className="flex flex-wrap items-start justify-between gap-4">
                <div>
                  <h2 className="font-display text-2xl font-bold text-white tabular-nums">
                    {activeItem.ac.callsign || activeItem.ac.icao24.toUpperCase()}
                  </h2>
                  <p className="text-sm text-white/75 mt-0.5">
                    {activeItem.ac.origin_country} · ICAO24 {activeItem.ac.icao24.toUpperCase()} · {positionSourceLabel(activeItem.ac.position_source)}
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() => onTrackOnRadar(activeItem.ac)}
                  className="inline-flex items-center gap-2 px-5 py-2.5 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-xs font-semibold transition-colors whitespace-nowrap"
                >
                  <Radar className="w-4 h-4" />
                  <span>Track on Radar</span>
                </button>
              </div>

              <div className="grid grid-cols-2 sm:grid-cols-4 gap-4 pt-4 border-t border-white/15">
                <div>
                  <span className="text-xs text-white/65">Altitude</span>
                  <p className="font-mono text-base font-semibold text-white tabular-nums">
                    {metersToFeet(activeItem.ac.baro_altitude)?.toLocaleString() ?? '—'} ft
                  </p>
                </div>
                <div>
                  <span className="text-xs text-white/65">Ground Speed</span>
                  <p className="font-mono text-base font-semibold text-white tabular-nums">
                    {msToKnots(activeItem.ac.velocity) ?? '—'} kts
                  </p>
                </div>
                <div>
                  <span className="text-xs text-white/65">Bearing to Look</span>
                  <p className="font-mono text-base font-semibold text-[#7CB3FF] tabular-nums">
                    {Math.round(activeItem.bearing)}° {compassDirection(activeItem.bearing)}
                  </p>
                </div>
                <div>
                  <span className="text-xs text-white/65">Vertical Rate</span>
                  <p className="font-mono text-base font-semibold text-white tabular-nums">
                    {msToFpm(activeItem.ac.vertical_rate) !== null
                      ? `${msToFpm(activeItem.ac.vertical_rate)! > 0 ? '+' : ''}${msToFpm(activeItem.ac.vertical_rate)} fpm`
                      : '0 fpm'}
                  </p>
                </div>
              </div>
            </div>
          ) : (
            <div className="p-8 text-center flex flex-col items-center gap-2">
              <Compass className="w-8 h-8 text-[#7CB3FF]" />
              <p className="text-sm text-white/85 font-medium">
                No airborne aircraft detected within {radiusKm} km right now.
              </p>
              <button
                type="button"
                onClick={() => setRadiusKm(250)}
                className="mt-2 px-4 py-2 rounded-full bg-[#1F5BFF] text-white text-xs font-semibold"
              >
                Expand Radius to 250 km
              </button>
            </div>
          )}
        </article>

        {/* Right 4 Columns: Nearby Aircraft List */}
        <aside className="lg:col-span-4 bg-white border border-[#D0D7E6] rounded-3xl p-5 flex flex-col gap-3 shadow-sm">
          <div className="flex items-center justify-between">
            <h2 className="font-display text-base font-semibold text-[#101828]">Nearby Aircraft</h2>
            <span className="font-mono text-xs text-[#1F5BFF] tabular-nums">{nearby.length} in range</span>
          </div>

          <div className="flex flex-col gap-2 max-h-[420px] overflow-y-auto pr-1">
            {nearby.slice(0, 12).map((item) => {
              const isSelected = activeItem?.ac.icao24 === item.ac.icao24;
              return (
                <button
                  key={item.ac.icao24}
                  type="button"
                  onClick={() => setFeaturedIcao(item.ac.icao24)}
                  className={`w-full text-left p-3.5 rounded-2xl border transition-colors flex flex-col gap-1 ${
                    isSelected
                      ? 'bg-[#E8EEF8] border-[#1F5BFF]/40'
                      : 'bg-[#F6F8FC] border-[#D0D7E6] hover:border-[#1F5BFF]'
                  }`}
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-display text-sm font-semibold text-[#101828] tabular-nums truncate">
                      {item.ac.callsign || item.ac.icao24.toUpperCase()}
                    </span>
                    <span className="font-mono text-xs text-[#1F5BFF] tabular-nums shrink-0">
                      {item.groundKm.toFixed(1)} km
                    </span>
                  </div>
                  <p className="text-xs text-[#5B6475] font-mono tabular-nums truncate">
                    {metersToFeet(item.ac.baro_altitude)?.toLocaleString() ?? '—'} ft · {item.elevation}° elev ·{' '}
                    {compassDirection(item.bearing)}
                  </p>
                </button>
              );
            })}
            {nearby.length === 0 && (
              <p className="text-xs text-[#5B6475] py-8 text-center">
                Try increasing the spotter radius or switching radar sectors to find overhead flights.
              </p>
            )}
          </div>
        </aside>
      </section>
    </div>
  );
}
