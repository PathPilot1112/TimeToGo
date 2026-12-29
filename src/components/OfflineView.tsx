import { useState } from 'react';
import { CloudOff, DownloadCloud, Plane, Radar, Trash2 } from 'lucide-react';
import type { CachedOfflineFlight } from '../types/opensky';
import {
  compassDirection,
  formatRelativeSeconds,
  metersToFeet,
  msToKmh,
  msToKnots,
} from '../lib/geo';

interface OfflineViewProps {
  items: CachedOfflineFlight[];
  onDelete: (icao24: string) => void;
  onOpenRadar: () => void;
}

export function OfflineView({ items, onDelete, onOpenRadar }: OfflineViewProps) {
  const [selectedIcao, setSelectedIcao] = useState<string | null>(items[0]?.state.icao24 ?? null);
  const active = items.find((i) => i.state.icao24 === selectedIcao) ?? items[0] ?? null;

  const trackSvgPoints = (() => {
    if (!active || active.track.length < 2) return null;
    const lats = active.track.map((p) => p.latitude);
    const lons = active.track.map((p) => p.longitude);
    const minLat = Math.min(...lats);
    const maxLat = Math.max(...lats);
    const minLon = Math.min(...lons);
    const maxLon = Math.max(...lons);
    const spanLat = Math.max(0.2, maxLat - minLat);
    const spanLon = Math.max(0.2, maxLon - minLon);

    const w = 640;
    const h = 230;
    const pad = 28;

    const coords = active.track.map((p) => {
      const x = pad + ((p.longitude - minLon) / spanLon) * (w - pad * 2);
      const y = h - pad - ((p.latitude - minLat) / spanLat) * (h - pad * 2);
      return { x, y };
    });

    const d = coords.map((c, idx) => `${idx === 0 ? 'M' : 'L'} ${c.x.toFixed(1)} ${c.y.toFixed(1)}`).join(' ');
    return { d, first: coords[0], last: coords[coords.length - 1] };
  })();

  const estSpeedKmh = active ? msToKmh(active.state.velocity) : null;
  const approxCacheKb = Math.round((JSON.stringify(items).length / 1024) * 10) / 10;

  return (
    <div className="flex-1 p-5 md:p-7 flex flex-col gap-6 pb-24 md:pb-8 max-w-[1440px] mx-auto w-full">
      <header className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl md:text-[28px] font-bold tracking-tight text-[#101828]">
            Offline Flight &amp; Trajectory Cache
          </h1>
          <p className="text-sm text-[#5B6475] mt-0.5">
            View aircraft telemetry and observed OpenSky trajectories saved to this device for airplane mode.
          </p>
        </div>

        <span className="inline-flex items-center gap-2 px-4 py-2 rounded-full bg-white border border-[#D0D7E6] text-xs font-semibold text-[#101828] font-mono tabular-nums">
          <DownloadCloud className="w-4 h-4 text-[#1F5BFF]" />
          <span>{items.length} saved · {approxCacheKb} KB</span>
        </span>
      </header>

      {items.length === 0 ? (
        <article className="bg-white border border-[#D0D7E6] rounded-3xl p-12 flex flex-col items-center justify-center text-center gap-4 shadow-sm">
          <div className="w-14 h-14 rounded-full bg-[#E8EEF8] text-[#1F5BFF] flex items-center justify-center">
            <CloudOff className="w-7 h-7" />
          </div>
          <div>
            <h2 className="font-display text-lg font-semibold text-[#101828]">No flights cached yet</h2>
            <p className="text-sm text-[#5B6475] mt-1 max-w-md">
              Select any live aircraft on the Radar tab and click Save Offline to keep its telemetry and route trail available without a connection.
            </p>
          </div>
          <button
            type="button"
            onClick={onOpenRadar}
            className="inline-flex items-center gap-2 px-5 py-2.5 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-sm font-semibold transition-colors"
          >
            <Radar className="w-4 h-4" />
            <span>Open Live Radar</span>
          </button>
        </article>
      ) : (
        <section className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-stretch">
          {/* Cached Route Map */}
          <article className="lg:col-span-8 bg-white border border-[#D0D7E6] rounded-3xl p-6 flex flex-col justify-between gap-5 shadow-sm">
            {active && (
              <>
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div>
                    <span className="font-mono text-xs font-semibold text-[#1F5BFF]">
                      {active.state.callsign || active.state.icao24.toUpperCase()} · {active.state.icao24.toUpperCase()}
                    </span>
                    <h2 className="font-display text-xl font-bold text-[#101828]">
                      Cached Snapshot · {active.state.origin_country}
                    </h2>
                  </div>
                  <span className="font-mono text-xs text-[#5B6475] tabular-nums">
                    {active.state.latitude?.toFixed(3)}°, {active.state.longitude?.toFixed(3)}°
                  </span>
                </div>

                <div className="rounded-2xl overflow-hidden border border-[#D0D7E6] bg-[#DCE7F7]">
                  <svg viewBox="0 0 640 230" className="w-full h-56" aria-label="Cached aircraft trajectory plot">
                    <rect width="640" height="230" fill="#DCE7F7" />
                    <g stroke="#CFDDF2" strokeWidth="1">
                      <line x1="0" y1="58" x2="640" y2="58" />
                      <line x1="0" y1="115" x2="640" y2="115" />
                      <line x1="0" y1="172" x2="640" y2="172" />
                      <line x1="160" y1="0" x2="160" y2="230" />
                      <line x1="320" y1="0" x2="320" y2="230" />
                      <line x1="480" y1="0" x2="480" y2="230" />
                    </g>
                    {trackSvgPoints ? (
                      <>
                        <path
                          d={trackSvgPoints.d}
                          fill="none"
                          stroke="#1F5BFF"
                          strokeWidth="3.5"
                          strokeLinecap="round"
                          strokeLinejoin="round"
                        />
                        <circle
                          cx={trackSvgPoints.first.x}
                          cy={trackSvgPoints.first.y}
                          r="6"
                          fill="#0B1F4D"
                          stroke="#FFFFFF"
                          strokeWidth="2"
                        />
                        <circle
                          cx={trackSvgPoints.last.x}
                          cy={trackSvgPoints.last.y}
                          r="8"
                          fill="#1F5BFF"
                          stroke="#FFFFFF"
                          strokeWidth="2.5"
                        />
                      </>
                    ) : (
                      <text
                        x="320"
                        y="115"
                        textAnchor="middle"
                        fill="#5B6475"
                        fontSize="13"
                        fontFamily="DM Sans, sans-serif"
                      >
                        Single position snapshot stored ({active.state.latitude?.toFixed(2)}°, {active.state.longitude?.toFixed(2)}°)
                      </text>
                    )}
                  </svg>
                </div>

                <div className="grid grid-cols-3 gap-4">
                  <div>
                    <span className="text-xs text-[#5B6475]">Cached Altitude</span>
                    <p className="font-mono text-lg font-bold text-[#101828] tabular-nums">
                      {metersToFeet(active.state.baro_altitude)?.toLocaleString() ?? '—'} ft
                    </p>
                  </div>
                  <div>
                    <span className="text-xs text-[#5B6475]">Ground Speed</span>
                    <p className="font-mono text-lg font-bold text-[#101828] tabular-nums">
                      {estSpeedKmh ? `${estSpeedKmh} km/h` : '—'}
                    </p>
                  </div>
                  <div>
                    <span className="text-xs text-[#5B6475]">Heading</span>
                    <p className="font-mono text-lg font-bold text-[#1F5BFF] tabular-nums">
                      {active.state.true_track !== null
                        ? `${Math.round(active.state.true_track)}° ${compassDirection(active.state.true_track)}`
                        : '—'}
                    </p>
                  </div>
                </div>
              </>
            )}
          </article>

          {/* Saved Snapshots List */}
          <aside className="lg:col-span-4 bg-white border border-[#D0D7E6] rounded-3xl p-5 flex flex-col gap-3 shadow-sm">
            <h2 className="font-display text-base font-semibold text-[#101828]">Saved Snapshots</h2>
            <div className="flex flex-col gap-2">
              {items.map((item) => {
                const isSelected = active?.state.icao24 === item.state.icao24;
                return (
                  <div
                    key={item.id}
                    className={`p-3.5 rounded-2xl border flex items-center justify-between gap-2 transition-colors ${
                      isSelected
                        ? 'bg-[#E8EEF8] border-[#1F5BFF]/40'
                        : 'bg-[#F6F8FC] border-[#D0D7E6]'
                    }`}
                  >
                    <button
                      type="button"
                      onClick={() => setSelectedIcao(item.state.icao24)}
                      className="text-left min-w-0 flex-1"
                    >
                      <div className="flex items-center gap-2">
                        <Plane className="w-3.5 h-3.5 text-[#1F5BFF] shrink-0" />
                        <span className="font-display text-sm font-semibold text-[#101828] truncate">
                          {item.state.callsign || item.state.icao24.toUpperCase()}
                        </span>
                      </div>
                      <p className="text-[11px] font-mono text-[#5B6475] mt-0.5 tabular-nums">
                        {msToKnots(item.state.velocity) ?? '—'} kts · {item.track.length} pts ·{' '}
                        {formatRelativeSeconds(Math.floor(item.cachedAt / 1000))}
                      </p>
                    </button>
                    <button
                      type="button"
                      onClick={() => onDelete(item.state.icao24)}
                      aria-label={`Remove ${item.state.callsign || item.state.icao24}`}
                      className="w-8 h-8 rounded-full hover:bg-white flex items-center justify-center text-[#5B6475] hover:text-[#B45309]"
                    >
                      <Trash2 className="w-3.5 h-3.5" />
                    </button>
                  </div>
                );
              })}
            </div>
          </aside>
        </section>
      )}
    </div>
  );
}
