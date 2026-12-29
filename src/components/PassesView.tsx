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
  const [seat, setSeat] = useState('12A');
  const [gate, setGate] = useState('G14');
  const [formNotice, setFormNotice] = useState<string | null>(null);

  // Live weather for destination airport
  const [weather, setWeather] = useState<WeatherCurrent | null>(null);

  // Camera scanner modal
  const [scannerOpen, setScannerOpen] = useState(false);
  const [cameraError, setCameraError] = useState<string | null>(null);
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);

  const destAirport = activePass ? AIRPORT_BY_IATA.get(activePass.destIata) : undefined;

  useEffect(() => {
    if (!destAirport) {
      setWeather(null);
      return;
    }
    let cancelled = false;
    fetchWeather(destAirport.lat, destAirport.lon).then((res) => {
      if (!cancelled) setWeather(res);
    });
    return () => {
      cancelled = true;
    };
  }, [destAirport?.icao]);

  // Manage camera stream lifecycle
  useEffect(() => {
    if (!scannerOpen) {
      streamRef.current?.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
      setCameraError(null);
      return;
    }
    let cancelled = false;
    if (!navigator.mediaDevices?.getUserMedia) {
      setCameraError('Camera access is not available in this browser context. Use Quick Entry below.');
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
      })
      .catch(() => {
        if (!cancelled) {
          setCameraError('Camera permission denied. You can still import passes using the Quick Entry form.');
        }
      });

    return () => {
      cancelled = true;
      streamRef.current?.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    };
  }, [scannerOpen]);

  const handleAddSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const cleanPnr = pnr.trim().toUpperCase() || 'TT' + Math.random().toString(36).slice(2, 6).toUpperCase();
    const cleanFlight = flightInput.trim().toUpperCase();
    const cleanName = lastName.trim().toUpperCase() || 'TRAVELER';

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
      airline: orig.country === dest.country ? 'Domestic Carrier' : 'International Carrier',
      passengerLastName: cleanName,
      originIata: orig.iata,
      originIcao: orig.icao,
      originCity: orig.city,
      destIata: dest.iata,
      destIcao: dest.icao,
      destCity: dest.city,
      terminal: 'T3',
      gate: gate.trim().toUpperCase() || 'TBD',
      seat: seat.trim().toUpperCase() || '12A',
      group: 'Group 2',
      departureIso: new Date(Date.now() + 90 * 60 * 1000).toISOString(),
      arrivalIso: new Date(Date.now() + 6.5 * 3600 * 1000).toISOString(),
      aircraftType: 'Commercial Jet',
      cabin: 'Main Cabin',
      carousel: 'Carousel 05',
    };

    onAddPass(newPass);
    setSelectedId(newPass.id);
    setPnr('');
    setFlightInput('');
    setLastName('');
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
                  placeholder="12A"
                  className="px-3 py-2 rounded-xl bg-[#F6F8FC] border border-[#D0D7E6] text-sm font-mono text-[#101828] uppercase focus:border-[#1F5BFF] focus:outline-none"
                />
              </label>
              <label className="flex flex-col gap-1">
                <span className="text-xs font-semibold text-[#101828]">Gate</span>
                <input
                  type="text"
                  value={gate}
                  onChange={(e) => setGate(e.target.value)}
                  placeholder="G14"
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

        {/* Active Digital Boarding Pass Hero Card */}
        {activePass ? (
          <article className="lg:col-span-7 bg-[#0B1F4D] text-white rounded-3xl p-6 flex flex-col justify-between gap-6 shadow-md">
            <div className="flex items-center justify-between gap-3">
              <div className="flex items-center gap-2.5 min-w-0">
                <span className="font-display text-sm font-bold text-white bg-[#1F5BFF] px-3 py-1 rounded-full whitespace-nowrap">
                  {activePass.flightNumber}
                </span>
                <span className="text-sm text-white/80 truncate">
                  {activePass.airline} · {activePass.cabin}
                </span>
              </div>
              <span className="font-mono text-xs text-white/75 shrink-0">PNR: {activePass.pnr}</span>
            </div>

            <div className="grid grid-cols-3 items-center gap-4 py-4 border-y border-white/15">
              <div>
                <span className="font-display text-4xl font-bold tracking-tight text-white">
                  {activePass.originIata}
                </span>
                <p className="text-xs text-white/75 mt-1">{activePass.originCity}</p>
              </div>
              <div className="flex flex-col items-center gap-1">
                <PlaneLanding className="w-6 h-6 text-[#7CB3FF]" />
                <span className="font-mono text-xs text-white/75 tabular-nums">
                  {activePass.callsign}
                </span>
              </div>
              <div className="text-right">
                <span className="font-display text-4xl font-bold tracking-tight text-white">
                  {activePass.destIata}
                </span>
                <p className="text-xs text-white/75 mt-1">{activePass.destCity}</p>
              </div>
            </div>

            <div className="grid grid-cols-2 sm:grid-cols-4 gap-4 items-center">
              <div>
                <span className="text-xs text-white/65">Terminal / Gate</span>
                <p className="font-display text-lg font-semibold text-white tabular-nums">
                  {activePass.terminal} · {activePass.gate}
                </p>
              </div>
              <div>
                <span className="text-xs text-white/65">Seat</span>
                <p className="font-display text-lg font-semibold text-white tabular-nums">
                  {activePass.seat}
                </p>
              </div>
              <div>
                <span className="text-xs text-white/65">Passenger</span>
                <p className="font-display text-lg font-semibold text-white truncate">
                  {activePass.passengerLastName}
                </p>
              </div>
              <div className="flex justify-start sm:justify-end">
                <div className="bg-white rounded-2xl p-1.5 shadow-sm">
                  <BarcodeMatrix value={`${activePass.pnr}-${activePass.callsign}-${activePass.seat}`} size={64} />
                </div>
              </div>
            </div>

            <div className="flex flex-wrap items-center justify-between gap-3 pt-2">
              <span className="text-xs text-white/70">{activePass.aircraftType}</span>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => onTrackCallsign(activePass.callsign)}
                  className="inline-flex items-center gap-1.5 px-4 py-2 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-xs font-semibold transition-colors whitespace-nowrap"
                >
                  <Radar className="w-3.5 h-3.5" />
                  <span>Track on Radar</span>
                </button>
                {passes.length > 1 && (
                  <button
                    type="button"
                    onClick={() => onDeletePass(activePass.id)}
                    aria-label="Remove boarding pass"
                    className="inline-flex items-center justify-center w-8 h-8 rounded-full bg-white/10 hover:bg-white/20 text-white transition-colors"
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                  </button>
                )}
              </div>
            </div>
          </article>
        ) : null}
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
            <span className="text-xs text-[#5B6475]">Destination weather via Open-Meteo</span>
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
                  {activePass.carousel}
                </p>
                <p className="text-xs text-[#5B6475] mt-1">
                  Verify belt number on arrival screens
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
                  {weather ? `${Math.round(weather.temperature_2m)}°C` : 'Loading…'}
                </p>
                <p className="text-xs text-[#5B6475] mt-1 tabular-nums">
                  {weather
                    ? `${weatherCodeLabel(weather.weather_code)} · Wind ${Math.round(weather.wind_speed_10m)} kts`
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
              Align your PDF417, Aztec, or QR boarding pass code inside the frame, or close to enter your PNR and callsign manually.
            </p>

            <button
              type="button"
              onClick={() => setScannerOpen(false)}
              className="w-full py-2.5 rounded-full bg-[#F6F8FC] border border-[#D0D7E6] text-xs font-semibold text-[#101828] hover:border-[#1F5BFF]"
            >
              Use Quick Entry Instead
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
