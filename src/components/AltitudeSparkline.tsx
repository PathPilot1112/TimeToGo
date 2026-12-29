import type { TrackWaypoint } from '../types/opensky';
import { formatUtcTime, metersToFeet } from '../lib/geo';

interface AltitudeSparklineProps {
  path: TrackWaypoint[];
}

export function AltitudeSparkline({ path }: AltitudeSparklineProps) {
  const valid = path.filter((p) => p.baro_altitude !== null && p.baro_altitude >= 0);
  if (valid.length < 2) {
    return (
      <div className="h-24 rounded-2xl bg-[#F6F8FC] border border-[#D0D7E6] flex items-center justify-center text-xs text-[#5B6475]">
        No altitude profile available for this track yet
      </div>
    );
  }

  const width = 400;
  const height = 84;
  const padX = 12;
  const padY = 12;

  const alts = valid.map((p) => p.baro_altitude as number);
  const minAlt = Math.min(...alts);
  const maxAlt = Math.max(...alts, minAlt + 300);
  const spanAlt = Math.max(100, maxAlt - minAlt);

  const times = valid.map((p) => p.time);
  const minTime = times[0];
  const maxTime = times[times.length - 1];
  const spanTime = Math.max(1, maxTime - minTime);

  const coords = valid.map((p) => {
    const x = padX + ((p.time - minTime) / spanTime) * (width - padX * 2);
    const y = height - padY - (((p.baro_altitude as number) - minAlt) / spanAlt) * (height - padY * 2);
    return `${x.toFixed(1)},${y.toFixed(1)}`;
  });

  const linePath = `M ${coords.join(' L ')}`;
  const areaPath = `${linePath} L ${(width - padX).toFixed(1)},${height - padY} L ${padX},${height - padY} Z`;

  return (
    <div className="rounded-2xl bg-[#F6F8FC] border border-[#D0D7E6] p-3">
      <div className="flex items-center justify-between text-[11px] text-[#5B6475] mb-1">
        <span>Altitude Profile</span>
        <span className="font-mono tabular-nums text-[#101828]">
          Peak {metersToFeet(maxAlt)?.toLocaleString() ?? '—'} ft
        </span>
      </div>
      <svg viewBox={`0 0 ${width} ${height}`} className="w-full h-20" aria-label="Observed altitude trajectory chart">
        <defs>
          <linearGradient id="altGrad" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor="#1F5BFF" stopOpacity="0.22" />
            <stop offset="100%" stopColor="#1F5BFF" stopOpacity="0.01" />
          </linearGradient>
        </defs>
        <path d={areaPath} fill="url(#altGrad)" />
        <path d={linePath} fill="none" stroke="#1F5BFF" strokeWidth="2.5" strokeLinejoin="round" strokeLinecap="round" />
      </svg>
      <div className="flex items-center justify-between font-mono tabular-nums text-[10px] text-[#5B6475] mt-1">
        <span>{formatUtcTime(minTime)}</span>
        <span>{valid.length} waypoints</span>
        <span>{formatUtcTime(maxTime)}</span>
      </div>
    </div>
  );
}
