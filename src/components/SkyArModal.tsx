import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  ArrowLeft,
  ArrowRight,
  Camera,
  ChevronRight,
  Compass,
  Crosshair,
  Navigation,
  Plane,
  RefreshCw,
  X,
} from 'lucide-react';
import type { AircraftMeta } from '../lib/aircraftTypes';
import {
  compassDirection,
  formatDistanceKm,
  metersToFeet,
  msToKnots,
  predictApproachToUser,
  type ApproachPrediction,
} from '../lib/geo';
import type { AircraftState, UserLocationInfo } from '../types/opensky';

interface SkyArModalProps {
  open: boolean;
  onClose: () => void;
  states: AircraftState[];
  metaByIcao: Map<string, AircraftMeta>;
  userLocation: [number, number] | null;
  userLocationInfo: UserLocationInfo | null;
  userAltitudeM: number | null;
  activeCenter: [number, number];
  onLocateMe: () => void;
  onSelectAircraft: (ac: AircraftState) => void;
}

interface ArTarget {
  ac: AircraftState;
  prediction: ApproachPrediction;
  meta: AircraftMeta | undefined;
}

const HFOV_DEG = 68;
const VFOV_DEG = 54;
const CARDINAL_TICKS = [
  { deg: 0, label: 'N' },
  { deg: 45, label: 'NE' },
  { deg: 90, label: 'E' },
  { deg: 135, label: 'SE' },
  { deg: 180, label: 'S' },
  { deg: 225, label: 'SW' },
  { deg: 270, label: 'W' },
  { deg: 315, label: 'NW' },
];

function wrapAngleDiff(targetDeg: number, refDeg: number): number {
  return ((targetDeg - refDeg + 540) % 360) - 180;
}

export function SkyArModal({
  open,
  onClose,
  states,
  metaByIcao,
  userLocation,
  userLocationInfo,
  userAltitudeM,
  activeCenter,
  onLocateMe,
  onSelectAircraft,
}: SkyArModalProps) {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const dragRef = useRef<{ active: boolean; x: number; y: number; az: number; pitch: number }>({
    active: false,
    x: 0,
    y: 0,
    az: 0,
    pitch: 24,
  });

  const [cameraReady, setCameraReady] = useState(false);
  const [cameraNotice, setCameraNotice] = useState<string | null>(null);
  const [sensorMode, setSensorMode] = useState<'auto' | 'manual'>('auto');
  const [sensorActive, setSensorActive] = useState(false);
  const [needsIosSensorPrompt, setNeedsIosSensorPrompt] = useState(false);
  const [aimAzimuth, setAimAzimuth] = useState(0);
  const [aimPitch, setAimPitch] = useState(26);
  const [incomingIdx, setIncomingIdx] = useState(0);
  const hasAutoAimedRef = useRef(false);

  const observerLatLng = userLocation ?? activeCenter;

  // Compute all nearby airborne targets & approach predictions
  const arTargets: ArTarget[] = useMemo(() => {
    if (!open) return [];
    const list: ArTarget[] = [];
    for (const ac of states) {
      if (ac.on_ground || ac.latitude === null || ac.longitude === null) continue;
      const meta = metaByIcao.get(ac.icao24);
      const prediction = predictApproachToUser({
        userLat: observerLatLng[0],
        userLon: observerLatLng[1],
        userAltM: userAltitudeM,
        acLat: ac.latitude,
        acLon: ac.longitude,
        acBaroAltM: ac.baro_altitude,
        acGeoAltM: ac.geo_altitude,
        acTrackDeg: ac.true_track,
        velocityMs: ac.velocity,
        verticalRateMs: ac.vertical_rate,
        onGround: ac.on_ground,
        callsign: ac.callsign,
        owner: meta?.owner,
        originCountry: ac.origin_country,
      });
      if (prediction.metrics.slantKm <= 115) {
        list.push({ ac, prediction, meta });
      }
    }
    list.sort((a, b) => b.prediction.score - a.prediction.score);
    return list.slice(0, 28);
  }, [open, states, metaByIcao, observerLatLng, userAltitudeM]);

  const incomingRankings = useMemo(() => {
    const incoming = arTargets.filter((t) => t.prediction.isLikelyIncoming);
    return incoming.length > 0 ? incoming : arTargets;
  }, [arTargets]);

  const activeIncoming =
    incomingRankings.length > 0
      ? incomingRankings[incomingIdx % incomingRankings.length]
      : null;

  const aimAtTarget = useCallback((target: ArTarget | null) => {
    if (!target) return;
    setSensorMode('manual');
    setAimAzimuth(Math.round(target.prediction.metrics.bearingDeg));
    setAimPitch(Math.max(4, Math.min(82, target.prediction.metrics.elevationDeg)));
  }, []);

  // Auto-aim once when opening Sky AR if sensors haven't fired yet
  useEffect(() => {
    if (!open) {
      hasAutoAimedRef.current = false;
      setIncomingIdx(0);
      return;
    }
    if (!hasAutoAimedRef.current && incomingRankings.length > 0) {
      hasAutoAimedRef.current = true;
      setAimAzimuth(Math.round(incomingRankings[0].prediction.metrics.bearingDeg));
      setAimPitch(Math.max(6, Math.min(78, incomingRankings[0].prediction.metrics.elevationDeg)));
    }
  }, [open, incomingRankings]);

  // Rear Camera Lifecycle
  useEffect(() => {
    if (!open) {
      streamRef.current?.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
      setCameraReady(false);
      setCameraNotice(null);
      return;
    }

    let cancelled = false;
    if (!navigator.mediaDevices?.getUserMedia) {
      setCameraNotice('Camera preview unavailable on this browser · Drag sky view to scan');
      return;
    }

    navigator.mediaDevices
      .getUserMedia({
        video: { facingMode: { ideal: 'environment' } },
        audio: false,
      })
      .then((stream) => {
        if (cancelled) {
          stream.getTracks().forEach((t) => t.stop());
          return;
        }
        streamRef.current = stream;
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
        }
        setCameraReady(true);
        setCameraNotice(null);
      })
      .catch(() => {
        if (!cancelled) {
          setCameraReady(false);
          setCameraNotice('Sky dome simulation active · Allow camera access for live video');
        }
      });

    return () => {
      cancelled = true;
      streamRef.current?.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    };
  }, [open]);

  // Device Compass & Pitch Listener
  useEffect(() => {
    if (!open || sensorMode !== 'auto' || typeof window === 'undefined') return;

    const DevOrient = window.DeviceOrientationEvent as
      | (typeof DeviceOrientationEvent & { requestPermission?: () => Promise<'granted' | 'denied'> })
      | undefined;

    if (DevOrient && typeof DevOrient.requestPermission === 'function') {
      setNeedsIosSensorPrompt(true);
    }

    const handleOrientation = (ev: DeviceOrientationEvent & { webkitCompassHeading?: number }) => {
      let heading: number | null = null;
      if (typeof ev.webkitCompassHeading === 'number' && Number.isFinite(ev.webkitCompassHeading)) {
        heading = ev.webkitCompassHeading;
      } else if (typeof ev.alpha === 'number' && Number.isFinite(ev.alpha)) {
        heading = (360 - ev.alpha) % 360;
      }

      if (heading !== null) {
        setSensorActive(true);
        setAimAzimuth((prev) => {
          const delta = wrapAngleDiff(heading!, prev);
          return (prev + delta * 0.35 + 360) % 360;
        });
      }

      if (typeof ev.beta === 'number' && Number.isFinite(ev.beta)) {
        // Vertical phone held upright ~ beta 90° => horizon 0°; tilted up toward sky => beta 0°..90°
        const estPitch = Math.max(-10, Math.min(88, 90 - ev.beta));
        setAimPitch((prev) => prev + (estPitch - prev) * 0.35);
      }
    };

    window.addEventListener('deviceorientation', handleOrientation);
    return () => window.removeEventListener('deviceorientation', handleOrientation);
  }, [open, sensorMode]);

  const requestIosSensors = async () => {
    const DevOrient = window.DeviceOrientationEvent as
      | (typeof DeviceOrientationEvent & { requestPermission?: () => Promise<'granted' | 'denied'> })
      | undefined;
    if (!DevOrient?.requestPermission) return;
    try {
      const res = await DevOrient.requestPermission();
      if (res === 'granted') {
        setNeedsIosSensorPrompt(false);
        setSensorMode('auto');
      }
    } catch {
      setNeedsIosSensorPrompt(false);
    }
  };

  if (!open) return null;

  // Project targets onto [0..100]% screen space
  const projectedTargets = arTargets.map((item) => {
    const dxDeg = wrapAngleDiff(item.prediction.metrics.bearingDeg, aimAzimuth);
    const dyDeg = item.prediction.metrics.elevationDeg - aimPitch;
    const xPct = 50 + (dxDeg / HFOV_DEG) * 100;
    const yPct = 50 - (dyDeg / VFOV_DEG) * 100;
    const inView = xPct >= 4 && xPct <= 96 && yPct >= 10 && yPct <= 84;
    return { ...item, dxDeg, dyDeg, xPct, yPct, inView };
  });

  const horizonPct = Math.max(8, Math.min(94, 50 + (aimPitch / VFOV_DEG) * 100));
  const activeDeltaAz = activeIncoming
    ? Math.round(wrapAngleDiff(activeIncoming.prediction.metrics.bearingDeg, aimAzimuth))
    : 0;
  const activeInView =
    activeIncoming &&
    Math.abs(activeDeltaAz) <= HFOV_DEG / 2 &&
    Math.abs(activeIncoming.prediction.metrics.elevationDeg - aimPitch) <= VFOV_DEG / 2;

  return (
    <div
      className="fixed inset-0 z-50 bg-[#050E24] text-white flex flex-col select-none overflow-hidden"
      role="dialog"
      aria-modal="true"
      aria-label="Sky AR Flight Spotter"
    >
      {/* Live Camera Layer or Atmospheric Sky Fallback */}
      <div
        className="absolute inset-0 cursor-grab active:cursor-grabbing"
        onPointerDown={(e) => {
          dragRef.current = {
            active: true,
            x: e.clientX,
            y: e.clientY,
            az: aimAzimuth,
            pitch: aimPitch,
          };
        }}
        onPointerMove={(e) => {
          if (!dragRef.current.active) return;
          const dx = e.clientX - dragRef.current.x;
          const dy = e.clientY - dragRef.current.y;
          if (Math.abs(dx) > 4 || Math.abs(dy) > 4) {
            setSensorMode('manual');
          }
          setAimAzimuth(((dragRef.current.az - dx * 0.28) % 360 + 360) % 360);
          setAimPitch(Math.max(-8, Math.min(88, dragRef.current.pitch + dy * 0.22)));
        }}
        onPointerUp={() => {
          dragRef.current.active = false;
        }}
        onPointerCancel={() => {
          dragRef.current.active = false;
        }}
      >
        <video
          ref={videoRef}
          autoPlay
          playsInline
          muted
          className={`w-full h-full object-cover transition-opacity duration-300 ${
            cameraReady ? 'opacity-100' : 'opacity-0'
          }`}
        />

        {!cameraReady && (
          <div
            className="absolute inset-0"
            style={{
              background:
                'radial-gradient(ellipse at 50% 25%, rgba(40,167,225,0.28), transparent 60%), linear-gradient(180deg, #06122E 0%, #0E295E 58%, #163A70 86%, #091326 100%)',
            }}
          />
        )}

        {/* Measured Scrim for Daylight HUD Legibility */}
        <div className="absolute inset-0 bg-gradient-to-b from-[#040B1C]/65 via-transparent to-[#040B1C]/80 pointer-events-none" />

        {/* Sky Pitch & Horizon Reticle Lines */}
        <div
          className="absolute inset-x-0 border-t border-dashed border-[#38BDF8]/55 pointer-events-none flex justify-between px-4"
          style={{ top: `${horizonPct}%` }}
        >
          <span className="font-mono text-[10px] text-[#7DD3FC] -mt-4 bg-[#06112A]/65 px-1.5 py-0.5 rounded">
            HORIZON 0°
          </span>
          <span className="font-mono text-[10px] text-[#7DD3FC] -mt-4 bg-[#06112A]/65 px-1.5 py-0.5 rounded">
            {compassDirection(aimAzimuth)}
          </span>
        </div>

        {/* Center Aim Crosshair */}
        <div className="absolute inset-0 flex items-center justify-center pointer-events-none">
          <div className="w-14 h-14 rounded-full border border-white/35 flex items-center justify-center">
            <div className="w-2 h-2 rounded-full bg-[#38BDF8] shadow-[0_0_10px_#38BDF8]" />
          </div>
        </div>

        {/* Projected Aircraft AR Pins */}
        {projectedTargets.map((item) => {
          if (!item.inView) return null;
          const isFocus = activeIncoming?.ac.icao24 === item.ac.icao24;
          const callsign = item.ac.callsign?.trim() || item.ac.icao24.toUpperCase();
          return (
            <button
              key={item.ac.icao24}
              type="button"
              onClick={(e) => {
                e.stopPropagation();
                onSelectAircraft(item.ac);
                onClose();
              }}
              style={{
                left: `${item.xPct}%`,
                top: `${item.yPct}%`,
                transform: 'translate(-50%, -50%)',
              }}
              className={`absolute z-20 flex flex-col items-center gap-1 group focus-visible:outline-none`}
            >
              <div
                className={`px-2.5 py-1.5 rounded-2xl backdrop-blur-md border transition-transform group-hover:scale-105 text-left min-w-[138px] max-w-[205px] ${
                  isFocus
                    ? 'bg-[#1F5BFF]/85 border-[#7DD3FC] shadow-[0_10px_28px_rgba(31,91,255,0.55)]'
                    : item.prediction.isLikelyIncoming
                      ? 'bg-[#0B1F4D]/82 border-[#34D399]/65 shadow-lg'
                      : 'bg-[#06112A]/75 border-white/25 shadow-md'
                }`}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="font-display text-xs font-bold text-white truncate">
                    {callsign}
                  </span>
                  <span className="font-mono text-[10px] text-[#7DD3FC] tabular-nums shrink-0">
                    {formatDistanceKm(item.prediction.metrics.slantKm)}
                  </span>
                </div>
                <p className="text-[10.5px] text-white/90 font-medium truncate">
                  {item.prediction.predictedAirline}
                </p>
                <p className="font-mono text-[9.5px] text-white/75 tabular-nums truncate">
                  {metersToFeet(item.ac.baro_altitude)?.toLocaleString() ?? '—'} ft · {item.prediction.metrics.elevationDeg}° up
                </p>
              </div>
              <div
                className={`w-6 h-6 rounded-full flex items-center justify-center border ${
                  isFocus
                    ? 'bg-[#38BDF8] text-[#06112A] border-white'
                    : 'bg-[#06112A]/85 text-[#7DD3FC] border-[#38BDF8]/60'
                }`}
              >
                <Plane
                  className="w-3.5 h-3.5"
                  style={{
                    transform: `rotate(${Math.round(item.ac.true_track ?? 0)}deg)`,
                  }}
                />
              </div>
            </button>
          );
        })}
      </div>

      {/* Top AR Header & Azimuth Compass Ribbon */}
      <header className="relative z-30 p-3.5 md:p-5 flex flex-col gap-2.5 pointer-events-none">
        <div className="flex items-center justify-between gap-2">
          <div className="pointer-events-auto flex items-center gap-2.5">
            <button
              type="button"
              onClick={onClose}
              aria-label="Close Sky AR view"
              className="min-w-[44px] min-h-[44px] rounded-full bg-[#06112A]/75 backdrop-blur-md border border-white/20 flex items-center justify-center text-white hover:bg-white/15 transition-colors"
            >
              <X className="w-5 h-5" />
            </button>
            <div>
              <h2 className="font-display text-sm md:text-base font-bold text-white leading-tight">
                Sky AR Approach Spotter
              </h2>
              <p className="text-[11px] text-white/75 truncate max-w-[230px] sm:max-w-md">
                {userLocationInfo?.city
                  ? `From ${userLocationInfo.city}${userAltitudeM !== null ? ` · ${userAltitudeM}m elev` : ''}`
                  : 'Using map center · Tap Locate for exact sky angles'}
              </p>
            </div>
          </div>

          <div className="pointer-events-auto flex items-center gap-1.5">
            {!userLocation && (
              <button
                type="button"
                onClick={onLocateMe}
                className="min-h-[40px] px-3 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-xs font-semibold inline-flex items-center gap-1.5"
              >
                <Crosshair className="w-3.5 h-3.5" />
                <span>Locate</span>
              </button>
            )}
            {needsIosSensorPrompt && (
              <button
                type="button"
                onClick={() => void requestIosSensors()}
                className="min-h-[40px] px-3 rounded-full bg-[#059669] text-white text-xs font-semibold inline-flex items-center gap-1.5"
              >
                <Compass className="w-3.5 h-3.5" />
                <span>Enable Compass</span>
              </button>
            )}
            <button
              type="button"
              onClick={() => setSensorMode((m) => (m === 'auto' ? 'manual' : 'auto'))}
              className="min-h-[40px] px-3 rounded-full bg-[#06112A]/75 backdrop-blur-md border border-white/20 text-xs font-semibold text-white inline-flex items-center gap-1.5"
            >
              <Compass className="w-3.5 h-3.5 text-[#38BDF8]" />
              <span>{sensorMode === 'auto' && sensorActive ? 'Compass Live' : 'Drag Aim'}</span>
            </button>
          </div>
        </div>

        {/* Live Compass Strip */}
        <div className="relative h-8 rounded-full bg-[#06112A]/70 backdrop-blur-md border border-white/15 overflow-hidden flex items-center justify-center max-w-xl w-full mx-auto">
          {CARDINAL_TICKS.map((t) => {
            const diff = wrapAngleDiff(t.deg, aimAzimuth);
            if (Math.abs(diff) > 55) return null;
            const leftPct = 50 + (diff / HFOV_DEG) * 100;
            return (
              <span
                key={t.label}
                style={{ left: `${leftPct}%`, transform: 'translateX(-50%)' }}
                className="absolute font-mono text-[11px] font-bold text-white/85"
              >
                {t.label}
              </span>
            );
          })}
          <div className="px-2.5 py-0.5 rounded-full bg-[#1F5BFF] font-mono text-[11px] font-bold text-white tabular-nums z-10 shadow">
            {compassDirection(aimAzimuth)} {String(Math.round(aimAzimuth)).padStart(3, '0')}° · +{Math.round(aimPitch)}°
          </div>
        </div>

        {cameraNotice && (
          <div className="self-center px-3 py-1 rounded-full bg-[#06112A]/75 border border-white/15 text-[11px] text-[#7DD3FC] inline-flex items-center gap-1.5">
            <Camera className="w-3.5 h-3.5" />
            <span>{cameraNotice}</span>
          </div>
        )}
      </header>

      {/* Directional Cue when top incoming flight is outside current field of view */}
      {activeIncoming && !activeInView && (
        <div className="relative z-20 mx-auto my-auto pointer-events-auto">
          <button
            type="button"
            onClick={() => aimAtTarget(activeIncoming)}
            className="px-4 py-2.5 rounded-full bg-[#1F5BFF]/90 hover:bg-[#1749D1] backdrop-blur-md border border-[#7DD3FC]/60 text-white text-xs font-semibold shadow-xl inline-flex items-center gap-2"
          >
            {activeDeltaAz < 0 ? (
              <ArrowLeft className="w-4 h-4 shrink-0" />
            ) : (
              <Navigation className="w-4 h-4 shrink-0" />
            )}
            <span>
              Point {Math.abs(activeDeltaAz)}° {activeDeltaAz < 0 ? 'Left' : 'Right'} ·{' '}
              {activeIncoming.prediction.predictedAirline} ({activeIncoming.ac.callsign?.trim() || activeIncoming.ac.icao24.toUpperCase()})
            </span>
            {activeDeltaAz >= 0 && <ArrowRight className="w-4 h-4 shrink-0" />}
          </button>
        </div>
      )}

      {/* Bottom Smoked-Glass Airline & Approach Prediction Card */}
      <footer className="relative z-30 mt-auto p-3.5 md:p-5 pointer-events-none">
        {activeIncoming ? (
          <article className="pointer-events-auto glass-dark rounded-3xl p-4 max-w-2xl mx-auto flex flex-col gap-3">
            <div className="flex items-center justify-between gap-2 text-[11px]">
              <div className="flex items-center gap-2 min-w-0">
                <span className="font-bold uppercase tracking-wider text-[#34D399] truncate">
                  {activeIncoming.prediction.phaseGuess}
                </span>
                {activeIncoming.prediction.etaMinutes !== null && (
                  <span className="font-mono text-white/80 tabular-nums shrink-0">
                    · ~{activeIncoming.prediction.etaMinutes === 0 ? 'Overhead now' : `${activeIncoming.prediction.etaMinutes}m away`}
                  </span>
                )}
              </div>
              <span className="font-mono text-[#7DD3FC] tabular-nums shrink-0">
                {arTargets.length} flights within range
              </span>
            </div>

            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
              <div className="flex items-center gap-3 min-w-0">
                <div className="w-12 h-12 rounded-2xl bg-[#1F5BFF]/30 border border-[#7DD3FC]/40 flex flex-col items-center justify-center shrink-0">
                  <span className="font-display text-sm font-extrabold text-white">
                    {activeIncoming.prediction.airlineCode}
                  </span>
                </div>
                <div className="min-w-0">
                  <h3 className="font-display text-base font-bold text-white truncate">
                    {activeIncoming.prediction.predictedAirline} ·{' '}
                    {activeIncoming.ac.callsign?.trim() || activeIncoming.ac.icao24.toUpperCase()}
                  </h3>
                  <p className="font-mono text-[11.5px] text-white/85 tabular-nums truncate">
                    {formatDistanceKm(activeIncoming.prediction.metrics.slantKm)} away ·{' '}
                    {activeIncoming.prediction.metrics.elevationDeg}° up {compassDirection(activeIncoming.prediction.metrics.bearingDeg)} ·{' '}
                    {metersToFeet(activeIncoming.ac.baro_altitude)?.toLocaleString() ?? '—'} ft ·{' '}
                    {msToKnots(activeIncoming.ac.velocity) ?? '—'} kts
                  </p>
                </div>
              </div>

              <div className="flex items-center gap-2 shrink-0">
                <button
                  type="button"
                  onClick={() => aimAtTarget(activeIncoming)}
                  className="min-h-[40px] px-3 rounded-full bg-white/12 hover:bg-white/22 text-white text-xs font-semibold inline-flex items-center gap-1"
                >
                  <RefreshCw className="w-3.5 h-3.5" />
                  <span>Aim</span>
                </button>
                {incomingRankings.length > 1 && (
                  <button
                    type="button"
                    onClick={() => {
                      const nextIdx = (incomingIdx + 1) % incomingRankings.length;
                      setIncomingIdx(nextIdx);
                      aimAtTarget(incomingRankings[nextIdx]);
                    }}
                    className="min-h-[40px] px-3 rounded-full bg-white/12 hover:bg-white/22 text-white text-xs font-semibold inline-flex items-center gap-1"
                  >
                    <span>Next</span>
                    <ChevronRight className="w-3.5 h-3.5" />
                  </button>
                )}
                <button
                  type="button"
                  onClick={() => {
                    onSelectAircraft(activeIncoming.ac);
                    onClose();
                  }}
                  className="min-h-[40px] px-4 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-xs font-semibold"
                >
                  Inspect
                </button>
              </div>
            </div>
          </article>
        ) : (
          <div className="pointer-events-auto glass-dark rounded-3xl p-4 max-w-md mx-auto text-center text-xs text-white/85">
            No airborne flights within 115 km of this point right now. Pan the radar map or check back shortly.
          </div>
        )}
      </footer>
    </div>
  );
}
