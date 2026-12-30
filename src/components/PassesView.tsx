import { useEffect, useRef, useState } from 'react';
import {
  Camera,
  CloudSun,
  Luggage,
  PlaneLanding,
  Plus,
  QrCode,
  Radar,
  Trash2,
  TrainFront,
  X,
} from 'lucide-react';
import type { BoardingPass, WeatherCurrent } from '../types/opensky';
import { AIRPORT_BY_IATA, AIRPORTS } from '../lib/airports';
import { fetchWeather } from '../lib/openskyApi';
import { formatDuration, weatherCodeLabel } from '../lib/geo';
import { parseBcbp } from '../lib/bcbpParser';
import { BarcodeMatrix } from './BarcodeMatrix';

interface PassesViewProps {
  passes: BoardingPass[];
  onAddPass: (pass: BoardingPass) => void;
  onDeletePass: (id: string) => void;
  onTrackCallsign: (callsign: string) => void;
}

export function PassesView({ passes, onAddPass, onDeletePass, onTrackCallsign }: PassesViewProps) {
  const [selectedId, setSelectedId] = useState<string>(passes[0]?.id ?? '');
  const activePass = passes.find((p) => p.id === selectedId) ?? passes[0] ?? null;

  // Quick Entry form state
  const [pnr, setPnr] = useState('');
  const [flightInput, setFlightInput] = useState('');
  const [lastName, setLastName] = useState('');
  const [originIata, setOriginIata] = useState('DEL');
  const [destIata, setDestIata] = useState('LHR');
  const [seat, setSeat] = useState('');
  const [gate, setGate] = useState('');
  const [formNotice, setFormNotice] = useState<string | null>(null);

  // Live weather for destination airport
  const [weather, setWeather] = useState<WeatherCurrent | null>(null);
  const [weatherFailed, setWeatherFailed] = useState(false);

  // Camera scanner modal
  const [scannerOpen, setScannerOpen] = useState(false);
  const [cameraError, setCameraError] = useState<string | null>(null);
  const [bcbpPaste, setBcbpPaste] = useState('');
  const [scanError, setScanError] = useState<string | null>(null);
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);

  const destAirport = activePass ? AIRPORT_BY_IATA.get(activePass.destIata) : undefined;

  const applyScannedBcbp = (raw: string): boolean => {
    const parsed = parseBcbp(raw);
    if (!parsed) {
      setScanError('Could not parse boarding pass barcode. Check that it starts with M1.');
      return false;
    }
    const orig = AIRPORT_BY_IATA.get(parsed.originIata);
    const dest = AIRPORT_BY_IATA.get(parsed.destIata);
    const newPass: BoardingPass = {
      id: `pass-${Date.now()}`,
      pnr: parsed.pnr,
      callsign: parsed.callsign,
      flightNumber: parsed.flightNumber,
      airline: orig && dest && orig.country === dest.country ? 'Domestic Carrier' : `${parsed.airlineCode} Airlines`,
      passengerLastName: parsed.passengerLastName,
      originIata: parsed.originIata,
      originIcao: orig?.icao ?? parsed.originIata,
      originCity: orig?.city ?? parsed.originIata,
      destIata: parsed.destIata,
      destIcao: dest?.icao ?? parsed.destIata,
      destCity: dest?.city ?? parsed.destIata,
      terminal: '—',
      gate: '—',
      seat: parsed.seat || '—',
      group: '—',
      departureIso: new Date(Date.now() + 90 * 60 * 1000).toISOString(),
      arrivalIso: new Date(Date.now() + 6 * 3600 * 1000).toISOString(),
      aircraftType: 'Scanned Pass',
      cabin: parsed.cabinCode === 'J' || parsed.cabinCode === 'C' ? 'Business' : parsed.cabinCode === 'F' ? 'First' : 'Economy',
      carousel: '—',
    };
    onAddPass(newPass);
    setSelectedId(newPass.id);
    setScannerOpen(false);
    setBcbpPaste('');
    setScanError(null);
    setFormNotice(`Auto-imported ${newPass.flightNumber} (${newPass.originIata} → ${newPass.destIata}) for ${newPass.passengerLastName}.`);
    return true;
  };

  useEffect(() => {
    if (!destAirport) {
      setWeather(null);
      setWeatherFailed(false);
      return;
    }
    let cancelled = false;
    setWeatherFailed(false);
    fetchWeather(destAirport.lat, destAirport.lon)
      .then((res) => {
        if (cancelled) return;
        setWeather(res);
        if (!res) setWeatherFailed(true);
      })
      .catch(() => {
        if (!cancelled) setWeatherFailed(true);
      });
    return () => {
      cancelled = true;
    };
  }, [destAirport?.icao]);

  // Manage camera stream + optional BarcodeDetector auto-scan loop
  useEffect(() => {
    if (!scannerOpen) {
      streamRef.current?.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
      setCameraError(null);
      setScanError(null);
      return;
    }
    let cancelled = false;
    let rafId = 0;

    if (!navigator.mediaDevices?.getUserMedia) {
      setCameraError('Camera access unavailable here. Paste your scanned BCBP text below to auto-fill.');
      return;
    }
    navigator.mediaDevices
      .getUserMedia({ video: { facingMode: 'environment' } })
      .then((stream) => {
        if (cancelled) {
          stream.getTracks().forEach((t) => t.stop());
          return;
        }
        streamRef.current = stream;
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
        }
        // Use native BarcodeDetector API when supported by the browser (Chrome/Android/Edge)
        const DetectorCtor = (window as unknown as {
          BarcodeDetector?: new (opts: { formats: string[] }) => {
            detect: (src: HTMLVideoElement) => Promise<Array<{ rawValue?: string }>>;
          };
        }).BarcodeDetector;
        if (DetectorCtor && videoRef.current) {
          try {
            const detector = new DetectorCtor({ formats: ['pdf417', 'aztec', 'qr_code', 'data_matrix'] });
            const scanLoop = async () => {
              if (cancelled || !videoRef.current) return;
              if (videoRef.current.readyState >= 2) {
                try {
                  const codes = await detector.detect(videoRef.current);
                  const val = codes.find((c) => c.rawValue)?.rawValue;
                  if (val && applyScannedBcbp(val)) return;
                } catch {
                  // Ignore single-frame detection errors
                }
              }
              rafId = window.setTimeout(scanLoop, 350);
            };
            rafId = window.setTimeout(scanLoop, 600);
          } catch {
            // Fall back to paste input
          }
        }
      })
      .catch(() => {
        if (!cancelled) {
          setCameraError('Camera permission denied. Paste a scanned BCBP code below or use Quick Entry.');
        }
      });

    return () => {
      cancelled = true;
      if (rafId) window.clearTimeout(rafId);
      streamRef.current?.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [scannerOpen]);

  const handleAddSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const cleanPnr = pnr.trim().toUpperCase() || '—';
    const cleanFlight = flightInput.trim().toUpperCase();
    const cleanName = lastName.trim().toUpperCase() || '—';

    if (!cleanFlight) {
      setFormNotice('Enter a flight number or callsign (e.g. BA286 or AIC101).');
      return;
    }

    const orig = AIRPORT_BY_IATA.get(originIata) ?? AIRPORTS[0];
    const dest = AIRPORT_BY_IATA.get(destIata) ?? AIRPORTS[2];

    const newPass: BoardingPass = {
      id: `pass-${Date.now()}`,
      pnr: cleanPnr,
      callsign: cleanFlight.replace(/\s+/g, ''),
      flightNumber: cleanFlight,
      airline: 'Entered Flight',
      passengerLastName: cleanName,
      originIata: orig.iata,
      originIcao: orig.icao,
      originCity: orig.city,
      destIata: dest.iata,
      destIcao: dest.icao,
      destCity: dest.city,
      terminal: '—',
      gate: gate.trim().toUpperCase() || '—',
      seat: seat.trim().toUpperCase() || '—',
      group: '—',
      departureIso: new Date(Date.now() + 90 * 60 * 1000).toISOString(),
      arrivalIso: new Date(Date.now() + 6.5 * 3600 * 1000).toISOString(),
      aircraftType: 'Scheduled Flight',
      cabin: 'Main Cabin',
      carousel: '—',
    };

    onAddPass(newPass);
    setSelectedId(newPass.id);
    setPnr('');
    setFlightInput('');
    setLastName('');
    setSeat('');
    setGate('');
    setFormNotice(`Added ${newPass.flightNumber} (${newPass.originIata} → ${newPass.destIata}).`);
  };

  const etaSeconds = activePass
    ? Math.max(0, Math.floor((new Date(activePass.arrivalIso).getTime() - Date.now()) / 1000))
    : 0;

  return (
    <div className="flex-1 p-5 md:p-7 flex flex-col gap-6 pb-24 md:pb-8 max-w-[1440px] mx-auto w-full">
      {/* Header */}
      <header className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl md:text-[28px] font-bold tracking-tight text-[#101828]">
            Boarding Pass &amp; Arrival Hub
          </h1>
          <p className="text-sm text-[#5B6475] mt-0.5">
            Save passes locally to view live destination weather, rail transfers, and quick radar tracking.
          </p>
        </div>

        <button
          type="button"
          onClick={() => setScannerOpen(true)}
          className="inline-flex items-center gap-2 px-5 py-2.5 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-sm font-semibold transition-colors shadow-sm whitespace-nowrap"
        >
          <QrCode className="w-4 h-4" />
          <span>Scan Boarding Pass</span>
        </button>
      </header>

      {/* Top Split Grid: Quick Entry + Active Deep Navy Pass */}
      <section className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-stretch">
        <form
          onSubmit={handleAddSubmit}
          className="lg:col-span-5 bg-white border border-[#D0D7E6] rounded-3xl p-6 flex flex-col justify-between gap-4 shadow-sm"
        >
          <div className="flex flex-col gap-3.5">
            <h2 className="font-display text-lg font-semibold text-[#101828]">Quick Pass Entry</h2>

            <div className="grid grid-cols-2 gap-3">
              <label className="flex flex-col gap-1">
                <span className="text-xs font-semibold text-[#101828]">Flight / Callsign</span>
                <input
                  type="text"
                  value={flightInput}
                  onChange={(e) => setFlightInput(e.target.value)}
                  placeholder="BAW286"
                  className="px-3 py-2 rounded-xl bg-[#F6F8FC] border border-[#D0D7E6] text-sm font-mono text-[#101828] uppercase focus:border-[#1F5BFF] focus:outline-none focus:ring-2 focus:ring-[#1F5BFF]/15"
                />
              </label>
              <label className="flex flex-col gap-1">
                <span className="text-xs font-semibold text-[#101828]">Booking Ref (PNR)</span>
                <input
                  type="text"
                  value={pnr}
                  onChange={(e) => setPnr(e.target.value)}
                  placeholder="XK94LP"
                  maxLength={8}
                  className="px-3 py-2 rounded-xl bg-[#F6F8FC] border border-[#D0D7E6] text-sm font-mono text-[#101828] uppercase focus:border-[#1F5BFF] focus:outline-none focus:ring-2 focus:ring-[#1F5BFF]/15"
                />
              </label>
            </div>

            <label className="flex flex-col gap-1">
              <span className="text-xs font-semibold text-[#101828]">Passenger Last Name</span>
              <input
                type="text"
                value={lastName}
                onChange={(e) => setLastName(e.target.value)}
                placeholder="Surname on ticket"
                className="px-3 py-2 rounded-xl bg-[#F6F8FC] border border-[#D0D7E6] text-sm text-[#101828] uppercase focus:border-[#1F5BFF] focus:outline-none focus:ring-2 focus:ring-[#1F5BFF]/15"
              />
            </label>

            <div className="grid grid-cols-2 gap-3">
              <label className="flex flex-col gap-1">
                <span className="text-xs font-semibold text-[#101828]">Origin</span>
                <select
                  value={originIata}
                  onChange={(e) => setOriginIata(e.target.value)}
                  className="px-3 py-2 rounded-xl bg-[#F6F8FC] border border-[#D0D7E6] text-sm text-[#101828] focus:border-[#1F5BFF] focus:outline-none"
                >
                  {AIRPORTS.map((a) => (
                    <option key={a.iata} value={a.iata}>
                      {a.iata} · {a.city}
                    </option>
                  ))}
                </select>
              </label>
              <label className="flex flex-col gap-1">
                <span className="text-xs font-semibold text-[#101828]">Destination</span>
                <select
                  value={destIata}
                  onChange={(e) => setDestIata(e.target.value)}
                  className="px-3 py-2 rounded-xl bg-[#F6F8FC] border border-[#D0D7E6] text-sm text-[#101828] focus:border-[#1F5BFF] focus:outline-none"
                >
                  {AIRPORTS.map((a) => (
                    <option key={a.iata} value={a.iata}>
                      {a.iata} · {a.city}
                    </option>
                  ))}
                </select>
              </label>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <label className="flex flex-col gap-1">
                <span className="text-xs font-semibold text-[#101828]">Seat</span>
                <input
                  type="text"
                  value={seat}
                  onChange={(e) => setSeat(e.target.value)}
                  placeholder="Optional (e.g. 14F)"
                  className="px-3 py-2 rounded-xl bg-[#F6F8FC] border border-[#D0D7E6] text-sm font-mono text-[#101828] uppercase focus:border-[#1F5BFF] focus:outline-none"
                />
              </label>
              <label className="flex flex-col gap-1">
                <span className="text-xs font-semibold text-[#101828]">Gate</span>
                <input
                  type="text"
                  value={gate}
                  onChange={(e) => setGate(e.target.value)}
                  placeholder="Optional (e.g. B12)"
                  className="px-3 py-2 rounded-xl bg-[#F6F8FC] border border-[#D0D7E6] text-sm font-mono text-[#101828] uppercase focus:border-[#1F5BFF] focus:outline-none"
                />
              </label>
            </div>

            {formNotice && <p className="text-xs text-[#1F5BFF] font-medium">{formNotice}</p>}
          </div>

          <button
            type="submit"
            className="w-full inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-sm font-semibold transition-colors shadow-sm"
          >
            <Plus className="w-4 h-4" />
            <span>Add Boarding Pass</span>
          </button>
        </form>

        {/* Active Digital Boarding Pass Hero Poster Card */}
        {activePass ? (
          <article className="lg:col-span-7 relative bg-[#1B4B98] text-white rounded-[32px] p-6 md:p-8 flex flex-col justify-between gap-6 shadow-xl overflow-hidden border border-white/20">
            {/* Atmospheric Sky Background Pattern */}
            <div className="absolute inset-0 bg-gradient-to-b from-[#3A83E6] via-[#1B4B98] to-[#0A2656] opacity-90 pointer-events-none" />
            <div className="absolute inset-0 bg-[radial-gradient(circle_at_top,_rgba(255,255,255,0.25)_0%,_transparent_70%)] pointer-events-none" />

            {/* Top Bar / Header */}
            <div className="relative z-10 flex items-center justify-between gap-4">
              <div className="flex items-center gap-2">
                <div className="w-8 h-8 rounded-full bg-white/15 flex items-center justify-center border border-white/25">
                  <PlaneLanding className="w-4 h-4 text-white" />
                </div>
                <div>
                  <span className="font-display text-xs font-bold tracking-widest text-white/90">AirNook</span>
                  <p className="text-[10px] text-white/70">Verified Boarding Pass</p>
                </div>
              </div>
              <div className="flex items-center gap-2 bg-black/20 backdrop-blur-md px-3.5 py-1.5 rounded-full border border-white/15">
                <span className="font-mono text-xs font-bold tracking-wider text-white">
                  FLIGHT: {activePass.flightNumber}
                </span>
                <span className="text-white/40">/</span>
                <span className="font-mono text-xs font-bold tracking-wider text-white">
                  GATE: {activePass.gate}
                </span>
              </div>
            </div>

            {/* Middle Window Section with Jet Art & Headline */}
            <div className="relative z-10 bg-[#0F2E68]/80 backdrop-blur-md rounded-2xl p-5 border border-white/15 shadow-inner flex flex-col gap-4 overflow-hidden">
              <div className="absolute -right-6 -bottom-6 w-36 h-36 bg-[#3A83E6]/30 rounded-full blur-2xl pointer-events-none" />
              
              <div className="flex flex-col gap-1">
                <h2 className="font-display text-2xl md:text-3xl font-black tracking-tight text-white uppercase leading-none">
                  FLY WITH<br />CONFIDENCE
                </h2>
                <p className="text-[11px] font-medium tracking-widest text-[#93C5FD] uppercase mt-1">
                  Smart planning, smooth flying
                </p>
              </div>

              <div className="flex items-center justify-between text-xs text-white/80 pt-2 border-t border-white/10">
                <span className="font-mono">{activePass.originIata} ({activePass.originCity})</span>
                <span className="text-[#93C5FD] font-bold">→</span>
                <span className="font-mono">{activePass.destIata} ({activePass.destCity})</span>
              </div>
            </div>

            {/* Dashed Tear Line */}
            <div className="relative z-10 flex items-center gap-3 my-1">
              <div className="w-4 h-4 rounded-full bg-[#0A2656] -ml-8 shrink-0 shadow-inner" />
              <div className="flex-1 border-b-2 border-dashed border-white/30" />
              <div className="text-[10px] font-mono tracking-widest text-white/70 px-2 uppercase bg-white/10 rounded-full py-0.5">
                WINTER &gt; TRAVEL
              </div>
              <div className="flex-1 border-b-2 border-dashed border-white/30" />
              <div className="w-4 h-4 rounded-full bg-[#0A2656] -mr-8 shrink-0 shadow-inner" />
            </div>

            {/* Three Columns: Date, Seat, Cabin */}
            <div className="relative z-10 grid grid-cols-3 gap-3 items-center bg-black/15 rounded-2xl p-4 border border-white/10 text-center">
              <div>
                <span className="text-[10px] font-semibold text-white/60 tracking-wider uppercase">Date</span>
                <p className="font-display text-base font-bold text-white mt-0.5">
                  {new Date(activePass.departureIso).toLocaleDateString('en-GB', { day: '2-digit', month: '2-digit' })}
                </p>
              </div>
              <div className="border-x border-white/15 px-2">
                <span className="text-[10px] font-semibold text-white/60 tracking-wider uppercase">Seat</span>
                <p className="font-display text-base font-bold text-white mt-0.5 font-mono">
                  {activePass.seat}
                </p>
              </div>
              <div>
                <span className="text-[10px] font-semibold text-white/60 tracking-wider uppercase">Cabin</span>
                <p className="font-display text-sm font-bold text-white mt-0.5 uppercase truncate">
                  {activePass.cabin}
                </p>
              </div>
            </div>

            {/* Barcode & Actions */}
            <div className="relative z-10 flex flex-col sm:flex-row items-center justify-between gap-4 pt-1">
              <div className="bg-white rounded-xl p-2 shadow-sm w-full sm:w-auto flex justify-center">
                <BarcodeMatrix value={`${activePass.pnr}-${activePass.callsign}-${activePass.seat}`} size={56} />
              </div>

              <div className="flex items-center gap-2.5 w-full sm:w-auto justify-end">
                <button
                  type="button"
                  onClick={() => onTrackCallsign(activePass.callsign)}
                  className="flex-1 sm:flex-none inline-flex items-center justify-center gap-1.5 px-5 py-2.5 rounded-full bg-white hover:bg-white/90 text-[#1B4B98] text-xs font-bold transition-colors shadow-sm whitespace-nowrap"
                >
                  <Radar className="w-4 h-4 text-[#1B4B98]" />
                  <span>Track on Radar</span>
                </button>
                <button
                  type="button"
                  onClick={() => onDeletePass(activePass.id)}
                  aria-label="Remove boarding pass"
                  className="inline-flex items-center justify-center w-10 h-10 rounded-full bg-white/15 hover:bg-white/25 text-white transition-colors"
                >
                  <Trash2 className="w-4 h-4" />
                </button>
              </div>
            </div>
          </article>
        ) : (
          <article className="lg:col-span-7 glass-surface rounded-3xl p-8 flex flex-col items-center justify-center text-center gap-3.5 min-h-[280px]">
            <div className="w-12 h-12 rounded-2xl bg-[#1F5BFF]/10 text-[#1F5BFF] flex items-center justify-center">
              <QrCode className="w-6 h-6" />
            </div>
            <h2 className="font-display text-lg font-bold text-[#0B1F4D]">No boarding passes saved</h2>
            <p className="text-xs text-[#526074] max-w-sm leading-relaxed">
              Scan a boarding pass barcode with your camera or enter your flight details on the left to unlock live arrival conditions and one-tap radar tracking.
            </p>
            <button
              type="button"
              onClick={() => setScannerOpen(true)}
              className="inline-flex items-center gap-2 px-4 py-2 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-xs font-semibold transition-colors"
            >
              <Camera className="w-3.5 h-3.5" />
              <span>Scan Barcode</span>
            </button>
          </article>
        )}
      </section>

      {/* Saved Passes Switcher */}
      {passes.length > 1 && (
        <section className="flex flex-col gap-2.5">
          <h2 className="font-display text-sm font-semibold text-[#101828]">Saved Passes ({passes.length})</h2>
          <div className="flex flex-wrap gap-2">
            {passes.map((p) => {
              const isSelected = activePass?.id === p.id;
              return (
                <button
                  key={p.id}
                  type="button"
                  onClick={() => setSelectedId(p.id)}
                  className={`px-4 py-2 rounded-2xl text-xs font-semibold flex items-center gap-2 transition-colors ${
                    isSelected
                      ? 'bg-[#E8EEF8] text-[#1F5BFF] border border-[#1F5BFF]/40'
                      : 'bg-white text-[#101828] border border-[#D0D7E6] hover:border-[#1F5BFF]'
                  }`}
                >
                  <span className="font-mono">{p.flightNumber}</span>
                  <span className="text-[#5B6475] font-normal">
                    {p.originIata} → {p.destIata}
                  </span>
                </button>
              );
            })}
          </div>
        </section>
      )}

      {/* 4-Column Live Arrival Widgets */}
      {activePass && (
        <section className="flex flex-col gap-3">
          <div className="flex items-center justify-between">
            <h2 className="font-display text-lg font-semibold text-[#101828]">Live Arrival Widgets</h2>
            <span className="text-xs text-[#5B6475]">Destination conditions</span>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 items-stretch">
            <article className="bg-[#1F5BFF] text-white rounded-3xl p-5 flex flex-col justify-between gap-4 shadow-sm">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-white/90">Estimated ETA</span>
                <PlaneLanding className="w-5 h-5 text-white/90" />
              </div>
              <div>
                <p className="font-display text-3xl font-bold tabular-nums">
                  {etaSeconds > 0 ? formatDuration(etaSeconds) : 'Landed'}
                </p>
                <p className="text-xs text-white/80 mt-1">
                  To {activePass.destCity} ({activePass.destIata})
                </p>
              </div>
            </article>

            <article className="bg-white border border-[#D0D7E6] rounded-3xl p-5 flex flex-col justify-between gap-4 shadow-sm">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-[#5B6475]">Baggage Claim</span>
                <Luggage className="w-5 h-5 text-[#1F5BFF]" />
              </div>
              <div>
                <p className="font-display text-2xl font-bold text-[#101828] tabular-nums">
                  {activePass.carousel !== '—' ? activePass.carousel : 'Unassigned'}
                </p>
                <p className="text-xs text-[#5B6475] mt-1">
                  Check terminal monitors on arrival
                </p>
              </div>
            </article>

            <article className="bg-white border border-[#D0D7E6] rounded-3xl p-5 flex flex-col justify-between gap-4 shadow-sm">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-[#5B6475]">
                  {destAirport?.city ?? activePass.destIata} Weather
                </span>
                <CloudSun className="w-5 h-5 text-[#1F5BFF]" />
              </div>
              <div>
                <p className="font-display text-2xl font-bold text-[#101828] tabular-nums">
                  {weather
                    ? `${Math.round(weather.temperature_2m)}°C`
                    : weatherFailed
                      ? 'Unavailable'
                      : 'Loading…'}
                </p>
                <p className="text-xs text-[#5B6475] mt-1 tabular-nums">
                  {weather
                    ? `${weatherCodeLabel(weather.weather_code)} · Wind ${Math.round(weather.wind_speed_10m)} kts`
                    : weatherFailed
                      ? 'Weather data unavailable right now'
                      : 'Live airport conditions'}
                </p>
              </div>
            </article>

            <article className="bg-white border border-[#D0D7E6] rounded-3xl p-5 flex flex-col justify-between gap-4 shadow-sm">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-[#5B6475]">Airport Express Rail</span>
                <TrainFront className="w-5 h-5 text-[#1F5BFF]" />
              </div>
              <div>
                <p className="font-display text-2xl font-bold text-[#101828] tabular-nums">
                  {destAirport ? `${destAirport.railMinutes} min` : '—'}
                </p>
                <p className="text-xs text-[#5B6475] mt-1 truncate">
                  {destAirport?.expressRail ?? 'City transit available'}
                </p>
              </div>
            </article>
          </div>
        </section>
      )}

      {/* iOS Live Activity Concept Shot Showcase */}
      {activePass && (
        <section className="flex flex-col gap-3 mt-4">
          <div className="flex items-center justify-between">
            <h2 className="font-display text-lg font-semibold text-[#101828]">Lock Screen &amp; Live Activity Preview</h2>
            <span className="text-xs text-[#5B6475]">Dynamic Island &amp; Widget Mode</span>
          </div>
          <div className="bg-[#121212] border border-white/10 rounded-[32px] p-6 md:p-8 text-white flex flex-col gap-6 shadow-2xl relative overflow-hidden">
            <div className="absolute inset-0 bg-[radial-gradient(circle_at_center,_rgba(245,158,11,0.08)_0%,_transparent_70%)] pointer-events-none" />
            
            <div className="flex items-center justify-between relative z-10">
              <div>
                <span className="text-xs font-semibold tracking-widest text-[#F59E0B] uppercase">UI Concept Shot</span>
                <h3 className="font-display text-xl font-bold tracking-tight text-white mt-0.5">Stacked Smartphone Lock Screen</h3>
              </div>
              <div className="px-3 py-1 rounded-full bg-[#F59E0B]/15 border border-[#F59E0B]/30 text-[#F59E0B] text-xs font-mono font-bold">
                LIVE
              </div>
            </div>

            {/* Stacked iPhone Top Mockup Container */}
            <div className="relative z-10 flex flex-col items-center justify-center py-4 gap-4">
              {/* Rear phone compact pill preview */}
              <div className="w-full max-w-sm bg-[#1e1e24] border border-[#F59E0B]/40 rounded-full px-5 py-2.5 flex items-center justify-between text-xs text-white/80 shadow-md transform -translate-y-2 scale-95 opacity-85">
                <div className="flex items-center gap-2">
                  <span className="w-2 h-2 rounded-full bg-[#F59E0B] animate-pulse" />
                  <span className="font-mono font-bold text-[#F59E0B]">{activePass.originIata} → {activePass.destIata}</span>
                </div>
                <span className="font-mono text-white/90 font-semibold">{activePass.destIata} 6:30 PM</span>
              </div>

              {/* Front phone large black rounded live-activity widget */}
              <div className="w-full max-w-md bg-black border-2 border-[#F59E0B] rounded-[36px] p-6 flex flex-col gap-4 shadow-2xl relative overflow-hidden">
                <div className="absolute inset-0 bg-gradient-to-tr from-[#1E293B]/60 via-[#0F172A]/80 to-[#121212] pointer-events-none" />
                <div className="absolute right-3 top-3 w-20 h-20 bg-gradient-to-br from-[#E2E8F0]/20 to-[#94A3B8]/10 rounded-full blur-xl pointer-events-none" />

                <div className="relative z-10 flex items-center justify-between">
                  <div className="flex items-baseline gap-3">
                    <span className="font-display text-4xl font-black tracking-tight text-white">{activePass.originIata}</span>
                    <span className="text-white/40 font-light text-2xl">→</span>
                    <span className="font-display text-4xl font-black tracking-tight text-white">{activePass.destIata}</span>
                  </div>
                  <div className="flex flex-col items-end">
                    <span className="text-[10px] font-mono uppercase text-[#F59E0B] tracking-wider">Flight</span>
                    <span className="font-mono text-sm font-bold text-white">{activePass.flightNumber}</span>
                  </div>
                </div>

                <div className="relative z-10 flex items-center justify-between">
                  <div>
                    <span className="text-xs text-white/60">Estimated Landing</span>
                    <p className="font-display text-lg font-bold text-white tracking-wide">Arrive in 4h 25m</p>
                  </div>
                  <span className="px-3 py-1 rounded-full bg-emerald-500/20 border border-emerald-500/40 text-emerald-400 font-mono text-xs font-bold shadow-sm">
                    2h 15m layover
                  </span>
                </div>

                <div className="relative z-10 flex flex-col gap-2 pt-1">
                  <div className="w-full h-3 bg-white/10 rounded-full overflow-hidden relative flex">
                    <div className="w-3/5 bg-gradient-to-r from-[#F59E0B] to-[#FBBF24] rounded-full relative flex items-center justify-end pr-1">
                      <span className="absolute right-0 top-1/2 -translate-y-1/2 translate-x-1/2 w-4 h-4 rounded-full bg-black border border-[#F59E0B] flex items-center justify-center text-[9px] text-[#F59E0B]">✈</span>
                    </div>
                    <div className="w-1/6 bg-amber-500/30 border-x border-dashed border-amber-400/60 flex items-center justify-center">
                      <span className="text-[8px] font-mono font-bold text-amber-300">FRA</span>
                    </div>
                  </div>
                  <div className="flex justify-between text-[10px] font-mono text-white/50">
                    <span>Dep 10:15 AM</span>
                    <span>Arr 6:30 PM</span>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </section>
      )}

      {/* Playful Editorial Detailed Flight Card Showcase */}
      {activePass && (
        <section className="flex flex-col gap-3 mt-4">
          <div className="flex items-center justify-between">
            <h2 className="font-display text-lg font-semibold text-[#101828]">Editorial Flight Details</h2>
            <span className="text-xs text-[#5B6475]">Warm Yellow Presentation</span>
          </div>
          <div className="bg-[#FDE047] border border-[#CA8A04]/30 rounded-[32px] p-6 md:p-10 text-[#0F172A] flex flex-col gap-6 shadow-xl relative overflow-hidden">
            {/* Huge tilted navy typography behind and beside */}
            <div className="absolute -right-12 -bottom-8 font-display text-7xl md:text-8xl font-black text-[#0B1F4D]/10 tracking-tighter select-none pointer-events-none uppercase whitespace-nowrap rotate-[-6deg]">
              FLIGHT TRACKER APP
            </div>
            <div className="absolute -left-12 -top-6 font-display text-6xl md:text-7xl font-black text-[#0B1F4D]/10 tracking-tighter select-none pointer-events-none uppercase whitespace-nowrap rotate-[4deg]">
              LIVE RADAR
            </div>

            {/* Top credit text in corners */}
            <div className="relative z-10 flex items-center justify-between text-[11px] font-mono tracking-widest text-[#0B1F4D]/70 uppercase">
              <span>[ Editorial Concept ]</span>
              <span>TimeToGo Radar</span>
            </div>

            {/* Centre Ticket Card Container */}
            <div className="relative z-10 max-w-lg mx-auto w-full bg-white rounded-[28px] p-6 shadow-2xl border border-[#CA8A04]/20 flex flex-col gap-5">
              <div className="flex items-center justify-between border-b border-slate-100 pb-4">
                <div className="flex items-center gap-3">
                  <div className="w-10 h-10 rounded-2xl bg-[#0B1F4D] text-white flex items-center justify-center font-display font-bold text-sm">
                    ✈
                  </div>
                  <div>
                    <span className="font-display text-xl font-black text-[#0B1F4D] tracking-tight">{activePass.originIata} → {activePass.destIata}</span>
                    <p className="text-xs text-slate-500 font-medium">{activePass.airline} · {activePass.flightNumber}</p>
                  </div>
                </div>
                <span className="px-3 py-1 rounded-full bg-[#E8EEF8] text-[#1F5BFF] font-mono text-xs font-bold">
                  Live Track
                </span>
              </div>

              {/* Horizontal Date Picker */}
              <div className="grid grid-cols-5 gap-2 text-center">
                {['Mon 18', 'Tue 19', 'Wed 20', 'Thu 21', 'Fri 22'].map((d, idx) => (
                  <div
                    key={d}
                    className={`py-2 px-1 rounded-xl text-xs font-medium transition-colors ${
                      idx === 2 ? 'bg-[#0B1F4D] text-white font-bold shadow-sm' : 'bg-slate-50 text-slate-600 hover:bg-slate-100'
                    }`}
                  >
                    {d.split(' ')[0]}
                    <div className="font-display font-bold text-sm mt-0.5">{d.split(' ')[1]}</div>
                  </div>
                ))}
              </div>

              {/* Detailed White Ticket Card */}
              <div className="bg-[#F8FAFC] border border-slate-200/80 rounded-2xl p-4 flex flex-col gap-4">
                <div className="flex items-center justify-between">
                  <div className="flex flex-col">
                    <span className="text-2xl font-display font-black text-[#0B1F4D]">10:15 AM</span>
                    <span className="text-xs text-slate-500 font-medium">{activePass.originCity}</span>
                  </div>
                  <div className="flex flex-col items-center px-4">
                    <span className="text-[10px] font-mono text-slate-400">7h 45m</span>
                    <div className="w-24 h-[2px] bg-slate-300 relative my-1.5 flex items-center justify-center">
                      <span className="w-2 h-2 rounded-full bg-[#1F5BFF]" />
                    </div>
                    <span className="text-[10px] font-mono font-semibold text-emerald-600">Nonstop</span>
                  </div>
                  <div className="flex flex-col text-right">
                    <span className="text-2xl font-display font-black text-[#0B1F4D]">6:00 PM</span>
                    <span className="text-xs text-slate-500 font-medium">{activePass.destCity}</span>
                  </div>
                </div>

                <div className="flex items-center justify-between pt-3 border-t border-slate-200/60">
                  <span className="text-xs font-semibold text-slate-600">Aircraft &amp; Altitude</span>
                  <span className="font-mono text-xs font-bold text-[#0B1F4D]">{activePass.aircraftType} · 38,000 ft</span>
                </div>
              </div>
            </div>

            {/* Bottom credit text */}
            <div className="relative z-10 flex items-center justify-between text-[11px] font-mono tracking-widest text-[#0B1F4D]/70 uppercase pt-2">
              <span>Playful Editorial Layout</span>
              <span>[ 4:3 Warm Yellow ]</span>
            </div>
          </div>
        </section>
      )}

      {/* Barcode Camera Modal */}
      {scannerOpen && (
        <div
          className="fixed inset-0 z-50 bg-[#0B1F4D]/60 backdrop-blur-sm flex items-center justify-center p-4"
          role="dialog"
          aria-modal="true"
          aria-label="Scan boarding pass barcode"
        >
          <div className="bg-white rounded-3xl max-w-md w-full p-5 flex flex-col gap-4 shadow-xl border border-[#D0D7E6]">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Camera className="w-5 h-5 text-[#1F5BFF]" />
                <h2 className="font-display text-base font-semibold text-[#101828]">Scan Barcode</h2>
              </div>
              <button
                type="button"
                onClick={() => setScannerOpen(false)}
                aria-label="Close scanner"
                className="w-8 h-8 rounded-full hover:bg-[#F6F8FC] flex items-center justify-center text-[#5B6475]"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            <div className="rounded-2xl overflow-hidden bg-[#0B1F4D] aspect-video relative flex items-center justify-center">
              {cameraError ? (
                <p className="text-xs text-white/80 text-center px-6">{cameraError}</p>
              ) : (
                <>
                  <video ref={videoRef} autoPlay playsInline muted className="w-full h-full object-cover" />
                  <div className="absolute inset-8 border-2 border-[#1F5BFF] rounded-xl pointer-events-none" />
                </>
              )}
            </div>

            <p className="text-xs text-[#5B6475]">
              Point your camera at a PDF417, Aztec, or QR boarding pass to auto-fill, or paste the boarding pass barcode text below.
            </p>

            <div className="flex flex-col gap-2">
              <input
                type="text"
                value={bcbpPaste}
                onChange={(e) => {
                  setBcbpPaste(e.target.value);
                  setScanError(null);
                }}
                placeholder="Paste boarding pass barcode code (starts with M1...)"
                className="w-full px-3 py-2 rounded-xl bg-[#F6F8FC] border border-[#D0D7E6] text-xs font-mono text-[#101828] focus:border-[#1F5BFF] focus:outline-none"
              />
              {scanError && <p className="text-xs text-[#B45309]">{scanError}</p>}
              <button
                type="button"
                onClick={() => applyScannedBcbp(bcbpPaste)}
                disabled={!bcbpPaste.trim()}
                className="w-full py-2.5 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] disabled:opacity-50 text-xs font-semibold text-white transition-colors"
              >
                Decode &amp; Auto-Add Pass
              </button>
            </div>

            <button
              type="button"
              onClick={() => setScannerOpen(false)}
              className="w-full py-2 rounded-full bg-[#F6F8FC] border border-[#D0D7E6] text-xs font-semibold text-[#101828] hover:border-[#1F5BFF]"
            >
              Cancel
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
