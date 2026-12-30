import { useEffect, useMemo, useState } from 'react';
import {
  CheckCircle2,
  ExternalLink,
  Plane,
  Search,
  Sparkles,
  TrainFront,
  X,
} from 'lucide-react';
import {
  AIRCRAFT_DEX,
  TRAIN_DEX,
  type AircraftDexCategory,
  type AircraftDexEntry,
  type TrainDexEntry,
} from '../data/dexCatalog';
import {
  fetchWikimediaPhoto,
  lokoLiveStatusWithStops,
  lokoSearchTrain,
  type LokoLiveStatusParsed,
  type LokoTrainHit,
  type WikimediaPhoto,
} from '../lib/openskyApi';

type DexMode = 'aircraft' | 'trains';

interface DexViewProps {
  spottedTypes: Set<string>;
  spottedRegs: string[];
  onTrackType?: (icaoCode: string) => void;
}

const AIRCRAFT_CATS: Array<'All' | AircraftDexCategory> = [
  'All',
  'Superjumbo',
  'Widebody',
  'Narrowbody',
  'Regional',
  'Business Jet',
  'Military',
  'General Aviation',
  'Helicopter',
];

const TRAIN_CATS: Array<'All' | TrainDexEntry['category']> = [
  'All',
  'High-Speed EMU',
  'Express',
  'Locomotive',
  'Metro',
];

function DexPhoto({ query, alt, className = 'h-40 w-full object-cover' }: { query: string; alt: string; className?: string }) {
  const [photo, setPhoto] = useState<WikimediaPhoto | null>(null);
  const [broken, setBroken] = useState(false);

  useEffect(() => {
    let cancelled = false;
    setBroken(false);
    fetchWikimediaPhoto(query).then((p) => {
      if (!cancelled) setPhoto(p);
    });
    return () => {
      cancelled = true;
    };
  }, [query]);

  if (!photo?.url || broken) {
    return (
      <div className="w-full h-full bg-gradient-to-br from-[#0B1F4D] to-[#1F5BFF] flex items-center justify-center text-white/70">
        <Sparkles className="w-7 h-7" />
      </div>
    );
  }

  return (
    <div className="relative w-full h-full">
      <img
        src={photo.url}
        alt={alt}
        loading="lazy"
        referrerPolicy="no-referrer"
        onError={() => setBroken(true)}
        className={className}
      />
      {(photo.credit || photo.license) && (
        <span className="absolute bottom-1.5 right-2 text-[9px] text-white/80 bg-black/45 px-1.5 py-0.5 rounded-md truncate max-w-[80%]">
          {photo.pageUrl ? (
            <a href={photo.pageUrl} target="_blank" rel="noopener noreferrer" className="hover:underline">
              {[photo.credit, photo.license].filter(Boolean).join(' · ')}
            </a>
          ) : (
            [photo.credit, photo.license].filter(Boolean).join(' · ')
          )}
        </span>
      )}
    </div>
  );
}

export function DexView({ spottedTypes, spottedRegs, onTrackType }: DexViewProps) {
  const [mode, setMode] = useState<DexMode>('aircraft');
  const [query, setQuery] = useState('');
  const [acCat, setAcCat] = useState<'All' | AircraftDexCategory>('All');
  const [trCat, setTrCat] = useState<'All' | TrainDexEntry['category']>('All');
  const [selectedAc, setSelectedAc] = useState<AircraftDexEntry | null>(AIRCRAFT_DEX[0]);
  const [selectedTr, setSelectedTr] = useState<TrainDexEntry | null>(TRAIN_DEX[0]);
  const [showSeatingModal, setShowSeatingModal] = useState(false);
  const [showCabin3d, setShowCabin3d] = useState(false);
  const [section, setSection] = useState(1);
  const [selectedSeat, setSelectedSeat] = useState('14A');
  const [mood, setMood] = useState('Excited & Relaxed');

  // Inline Loko live train lookup for Train Dex
  const [lokoBusy, setLokoBusy] = useState(false);
  const [lokoError, setLokoError] = useState<string | null>(null);
  const [lokoHits, setLokoHits] = useState<LokoTrainHit[]>([]);
  const [lokoStatusParsed, setLokoStatusParsed] = useState<LokoLiveStatusParsed | null>(null);

  const isAircraftSpotted = (entry: AircraftDexEntry) =>
    entry.icaoCodes.some((c) => spottedTypes.has(c.toUpperCase()));

  const unlockedCount = useMemo(
    () => AIRCRAFT_DEX.filter((e) => isAircraftSpotted(e)).length,
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [spottedTypes]
  );

  const filteredAircraft = useMemo(() => {
    const q = query.trim().toLowerCase();
    return AIRCRAFT_DEX.filter((item) => {
      if (acCat !== 'All' && item.category !== acCat) return false;
      if (!q) return true;
      return (
        item.name.toLowerCase().includes(q) ||
        item.manufacturer.toLowerCase().includes(q) ||
        item.icaoCodes.some((c) => c.toLowerCase().includes(q)) ||
        item.category.toLowerCase().includes(q)
      );
    });
  }, [query, acCat]);

  const filteredTrains = useMemo(() => {
    const q = query.trim().toLowerCase();
    return TRAIN_DEX.filter((item) => {
      if (trCat !== 'All' && item.category !== trCat) return false;
      if (!q) return true;
      return (
        item.name.toLowerCase().includes(q) ||
        item.operator.toLowerCase().includes(q) ||
        item.country.toLowerCase().includes(q) ||
        item.routes.toLowerCase().includes(q)
      );
    });
  }, [query, trCat]);

  const runLokoLookup = async (entry: TrainDexEntry) => {
    setLokoBusy(true);
    setLokoError(null);
    setLokoHits([]);
    setLokoStatusParsed(null);
    try {
      if (entry.searchNumber) {
        const parsed = await lokoLiveStatusWithStops(entry.searchNumber);
        setLokoStatusParsed(parsed);
      } else {
        const hits = await lokoSearchTrain(entry.name.split(' ')[0]);
        setLokoHits(hits.slice(0, 5));
      }
    } catch (err) {
      setLokoError(err instanceof Error ? err.message : 'Loko lookup failed.');
    } finally {
      setLokoBusy(false);
    }
  };

  useEffect(() => {
    setLokoHits([]);
    setLokoStatusParsed(null);
    setLokoError(null);
  }, [selectedTr?.id]);

  return (
    <div className="flex-1 flex flex-col lg:grid lg:grid-cols-12 min-h-[calc(100vh-56px)] md:min-h-screen bg-[#F4F7FC]">
      {/* Left 7 cols: Visual Dex Grid */}
      <section className="lg:col-span-7 p-5 md:p-7 flex flex-col gap-5 pb-12 lg:max-h-screen lg:overflow-y-auto">
        <header className="flex flex-col sm:flex-row sm:items-end justify-between gap-4">
          <div>
            <h1 className="font-display text-2xl md:text-3xl font-extrabold tracking-tight text-[#0B1F4D]">
              Plane &amp; Train Dex
            </h1>
            <p className="text-sm text-[#526074] mt-0.5">
              {mode === 'aircraft'
                ? `${unlockedCount} of ${AIRCRAFT_DEX.length} iconic types spotted live · ${spottedRegs.length} tail numbers logged`
                : 'Indian Railways, locomotives, metros & global high-speed icons'}
            </p>
          </div>
          <div className="inline-flex p-1 rounded-2xl bg-white/85 border border-white shadow-sm self-start">
            <button
              type="button"
              onClick={() => {
                setMode('aircraft');
                setQuery('');
              }}
              className={`inline-flex items-center gap-1.5 px-4 py-2 rounded-xl text-xs font-semibold transition-all ${
                mode === 'aircraft' ? 'bg-[#0B1F4D] text-white shadow-sm' : 'text-[#526074] hover:text-[#0F172A]'
              }`}
            >
              <Plane className="w-3.5 h-3.5" />
              Aircraft
            </button>
            <button
              type="button"
              onClick={() => {
                setMode('trains');
                setQuery('');
              }}
              className={`inline-flex items-center gap-1.5 px-4 py-2 rounded-xl text-xs font-semibold transition-all ${
                mode === 'trains' ? 'bg-[#0B1F4D] text-white shadow-sm' : 'text-[#526074] hover:text-[#0F172A]'
              }`}
            >
              <TrainFront className="w-3.5 h-3.5" />
              Trains
            </button>
          </div>
        </header>

        {/* Search & progress */}
        <div className="flex flex-col gap-3">
          <div className="flex items-center gap-2.5 glass-pill rounded-2xl px-4 py-2.5">
            <Search className="w-4 h-4 text-[#526074] shrink-0" />
            <input
              type="text"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder={
                mode === 'aircraft'
                  ? 'Search A380, B748, Dreamliner, military, heli...'
                  : 'Search Vande Bharat, WAP-7, Rajdhani, Kochi Metro...'
              }
              className="bg-transparent border-0 p-0 text-sm text-[#0F172A] placeholder:text-[#526074] focus:outline-none w-full"
            />
            {query && (
              <button type="button" onClick={() => setQuery('')} className="text-[#64748B] hover:text-[#0F172A]">
                <X className="w-4 h-4" />
              </button>
            )}
          </div>

          <div className="flex items-center gap-1.5 overflow-x-auto pb-1">
            {(mode === 'aircraft' ? AIRCRAFT_CATS : TRAIN_CATS).map((cat) => {
              const active = mode === 'aircraft' ? acCat === cat : trCat === cat;
              return (
                <button
                  key={cat}
                  type="button"
                  onClick={() => (mode === 'aircraft' ? setAcCat(cat as 'All' | AircraftDexCategory) : setTrCat(cat as 'All' | TrainDexEntry['category']))}
                  className={`px-3 py-1.5 rounded-full text-xs font-medium whitespace-nowrap transition-colors ${
                    active
                      ? 'bg-[#1F5BFF] text-white shadow-sm'
                      : 'bg-white/80 text-[#526074] hover:text-[#0F172A]'
                  }`}
                >
                  {cat}
                </button>
              );
            })}
          </div>
        </div>

        {/* Catalog Grid */}
        {mode === 'aircraft' ? (
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            {filteredAircraft.map((item) => {
              const spotted = isAircraftSpotted(item);
              const active = selectedAc?.id === item.id;
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => setSelectedAc(item)}
                  className={`group text-left rounded-[24px] overflow-hidden bg-white border transition-all duration-200 ${
                    active
                      ? 'border-[#1F5BFF] ring-2 ring-[#1F5BFF]/25 shadow-[0_14px_32px_rgba(31,91,255,0.14)]'
                      : 'border-white hover:border-[#1F5BFF]/40 shadow-[0_8px_24px_rgba(11,31,77,0.06)]'
                  }`}
                >
                  <div className="h-32 overflow-hidden relative bg-[#0B1F4D]">
                    <DexPhoto
                      query={item.wikiQuery}
                      alt={item.name}
                      className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-300"
                    />
                    <div className="absolute inset-0 bg-gradient-to-t from-[#06112A]/80 via-transparent to-transparent" />
                    <div className="absolute top-2.5 left-2.5 font-mono text-[10px] font-bold text-white bg-[#0B1F4D]/75 px-2 py-0.5 rounded-full">
                      {item.icaoCodes[0]}
                    </div>
                    {spotted && (
                      <div className="absolute top-2.5 right-2.5 inline-flex items-center gap-1 text-[10px] font-semibold text-white bg-[#059669]/90 px-2 py-0.5 rounded-full">
                        <CheckCircle2 className="w-3 h-3" />
                        Spotted
                      </div>
                    )}
                    <div className="absolute bottom-2 left-3 right-3 text-white">
                      <p className="font-display text-sm font-bold truncate">{item.name}</p>
                    </div>
                  </div>
                  <div className="px-3.5 py-2.5 flex items-center justify-between text-[11px] text-[#526074]">
                    <span>{item.category} · {item.rarity}</span>
                    <span className="font-mono font-semibold text-[#0B1F4D]">{item.wingspanM}</span>
                  </div>
                </button>
              );
            })}
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            {filteredTrains.map((item) => {
              const active = selectedTr?.id === item.id;
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => setSelectedTr(item)}
                  className={`group text-left rounded-[24px] overflow-hidden bg-white border transition-all duration-200 ${
                    active
                      ? 'border-[#1F5BFF] ring-2 ring-[#1F5BFF]/25 shadow-[0_14px_32px_rgba(31,91,255,0.14)]'
                      : 'border-white hover:border-[#1F5BFF]/40 shadow-[0_8px_24px_rgba(11,31,77,0.06)]'
                  }`}
                >
                  <div className="h-32 overflow-hidden relative bg-[#0B1F4D]">
                    <DexPhoto
                      query={item.wikiQuery}
                      alt={item.name}
                      className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-300"
                    />
                    <div className="absolute inset-0 bg-gradient-to-t from-[#06112A]/82 via-transparent to-transparent" />
                    <div className="absolute top-2.5 left-2.5 text-[10px] font-semibold text-white bg-[#0B1F4D]/75 px-2 py-0.5 rounded-full">
                      {item.country}
                    </div>
                    <div className="absolute bottom-2 left-3 right-3 text-white">
                      <p className="font-display text-sm font-bold truncate">{item.name}</p>
                    </div>
                  </div>
                  <div className="px-3.5 py-2.5 flex items-center justify-between text-[11px] text-[#526074]">
                    <span>{item.category}</span>
                    <span className="font-mono font-semibold text-[#0B1F4D]">{item.topSpeedKmh}</span>
                  </div>
                </button>
              );
            })}
          </div>
        )}
      </section>

      {/* Right 5 cols: Rich Entry Detail Panel */}
      <aside className="lg:col-span-5 glass-panel p-5 md:p-6 flex flex-col gap-5 pb-28 md:pb-8 lg:max-h-screen lg:overflow-y-auto">
        {mode === 'aircraft' && selectedAc ? (
          <>
            <div className="rounded-[28px] overflow-hidden h-56 relative bg-[#0B1F4D] shadow-[0_16px_38px_rgba(11,31,77,0.16)]">
              <DexPhoto
                query={selectedAc.wikiQuery}
                alt={selectedAc.name}
                className="w-full h-full object-cover"
              />
              <div className="absolute inset-x-0 bottom-0 p-4 pt-14 bg-gradient-to-t from-[#06112A]/95 via-[#06112A]/55 to-transparent text-white">
                <div className="flex items-center justify-between gap-2">
                  <span className="font-mono text-xs text-white/80">
                    {selectedAc.icaoCodes.join(' · ')}
                  </span>
                  <span className="text-[11px] font-semibold text-[#38BDF8]">
                    {selectedAc.rarity}
                  </span>
                </div>
                <h2 className="font-display text-2xl font-bold leading-tight mt-0.5">
                  {selectedAc.name}
                </h2>
              </div>
            </div>

            <p className="text-sm leading-relaxed text-[#334155]">
              {selectedAc.summary}
            </p>

            <div className="grid grid-cols-2 gap-3 bg-white/85 border border-white rounded-3xl p-4 text-xs">
              <div>
                <span className="text-[#64748B] block text-[10.5px]">Wingspan</span>
                <span className="font-mono font-bold text-[#0B1F4D] text-sm">{selectedAc.wingspanM}</span>
              </div>
              <div>
                <span className="text-[#64748B] block text-[10.5px]">Cruise Speed</span>
                <span className="font-mono font-bold text-[#0B1F4D] text-sm">{selectedAc.cruiseKts}</span>
              </div>
              <div>
                <span className="text-[#64748B] block text-[10.5px]">Max Range</span>
                <span className="font-mono font-bold text-[#0B1F4D] text-sm">{selectedAc.rangeNm}</span>
              </div>
              <div>
                <span className="text-[#64748B] block text-[10.5px]">Service Ceiling</span>
                <span className="font-mono font-bold text-[#0B1F4D] text-sm">{selectedAc.ceilingFt}</span>
              </div>
              <div className="col-span-2 pt-2 border-t border-[#0F172A]/[0.08]">
                <span className="text-[#64748B] block text-[10.5px]">Powerplant</span>
                <span className="font-semibold text-[#0F172A]">{selectedAc.engines}</span>
              </div>
              <div className="col-span-2">
                <span className="text-[#64748B] block text-[10.5px]">Typical Capacity</span>
                <span className="font-semibold text-[#0F172A]">{selectedAc.capacity}</span>
              </div>
            </div>

            <div className="flex flex-col gap-2">
              <h3 className="font-display text-sm font-semibold text-[#0B1F4D]">Key Identification Clues</h3>
              <ul className="flex flex-col gap-1.5">
                {selectedAc.highlights.map((h) => (
                  <li key={h} className="text-xs text-[#334155] flex items-center gap-2 bg-white/75 rounded-xl px-3.5 py-2 border border-white">
                    <Sparkles className="w-3.5 h-3.5 text-[#1F5BFF] shrink-0" />
                    <span>{h}</span>
                  </li>
                ))}
              </ul>
            </div>

            {onTrackType && (
              <button
                type="button"
                onClick={() => onTrackType(selectedAc.icaoCodes[0])}
                className="w-full py-3 rounded-full bg-[#1F5BFF] hover:bg-[#1749D1] text-white text-xs font-semibold transition-colors shadow-[0_10px_24px_rgba(31,91,255,0.28)]"
              >
                Look for {selectedAc.icaoCodes[0]} on Live Radar
              </button>
            )}

            <button
              type="button"
              onClick={() => setShowSeatingModal(true)}
              className="w-full py-3 rounded-full bg-[#0B1F4D] hover:bg-[#1F5BFF] text-white text-xs font-semibold transition-colors shadow-md flex items-center justify-center gap-2"
            >
              <Sparkles className="w-4 h-4 text-[#84CC16]" />
              <span>Open Seating Plan &amp; 3D Cabin</span>
            </button>
          </>
        ) : mode === 'trains' && selectedTr ? (
          <>
            <div className="rounded-[28px] overflow-hidden h-56 relative bg-[#0B1F4D] shadow-[0_16px_38px_rgba(11,31,77,0.16)]">
              <DexPhoto
                query={selectedTr.wikiQuery}
                alt={selectedTr.name}
                className="w-full h-full object-cover"
              />
              <div className="absolute inset-x-0 bottom-0 p-4 pt-14 bg-gradient-to-t from-[#06112A]/95 via-[#06112A]/55 to-transparent text-white">
                <span className="text-xs text-white/80">
                  {selectedTr.operator} · {selectedTr.country}
                </span>
                <h2 className="font-display text-2xl font-bold leading-tight mt-0.5">
                  {selectedTr.name}
                </h2>
              </div>
            </div>

            <p className="text-sm leading-relaxed text-[#334155]">
              {selectedTr.summary}
            </p>

            <div className="grid grid-cols-2 gap-3 bg-white/85 border border-white rounded-3xl p-4 text-xs">
              <div>
                <span className="text-[#64748B] block text-[10.5px]">Top Speed</span>
                <span className="font-mono font-bold text-[#0B1F4D] text-sm">{selectedTr.topSpeedKmh}</span>
              </div>
              <div>
                <span className="text-[#64748B] block text-[10.5px]">Gauge</span>
                <span className="font-semibold text-[#0B1F4D]">{selectedTr.gauge}</span>
              </div>
              <div>
                <span className="text-[#64748B] block text-[10.5px]">Traction</span>
                <span className="font-semibold text-[#0F172A]">{selectedTr.traction}</span>
              </div>
              <div>
                <span className="text-[#64748B] block text-[10.5px]">Power</span>
                <span className="font-semibold text-[#0F172A]">{selectedTr.power}</span>
              </div>
              <div className="col-span-2 pt-2 border-t border-[#0F172A]/[0.08]">
                <span className="text-[#64748B] block text-[10.5px]">Builder</span>
                <span className="font-semibold text-[#0F172A]">{selectedTr.builder}</span>
              </div>
              <div className="col-span-2">
                <span className="text-[#64748B] block text-[10.5px]">Flagship Routes</span>
                <span className="font-medium text-[#334155]">{selectedTr.routes}</span>
              </div>
            </div>

            {selectedTr.country === 'India' && selectedTr.category !== 'Metro' && (
              <div className="flex flex-col gap-2.5 bg-white/80 border border-white rounded-3xl p-4">
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs font-semibold text-[#0B1F4D]">Live Indian Railways Lookup</span>
                  <a
                    href="https://loko.devh.in"
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex items-center gap-1 text-[10.5px] font-medium text-[#1F5BFF] hover:underline"
                  >
                    Train data by Loko
                    <ExternalLink className="w-3 h-3" />
                  </a>
                </div>
                <button
                  type="button"
                  disabled={lokoBusy}
                  onClick={() => runLokoLookup(selectedTr)}
                  className="w-full py-2.5 rounded-full bg-[#0B1F4D] hover:bg-[#1F5BFF] text-white text-xs font-semibold transition-colors disabled:opacity-60"
                >
                  {lokoBusy
                    ? 'Querying Loko live...'
                    : selectedTr.searchNumber
                      ? `Check Live Status (${selectedTr.searchNumber})`
                      : 'Search Matching Trains on Loko'}
                </button>
                {lokoError && <p className="text-[11px] text-[#B45309]">{lokoError}</p>}
                {lokoHits.length > 0 && (
                  <div className="flex flex-col divide-y divide-[#0F172A]/[0.06] text-xs">
                    {lokoHits.map((h, i) => (
                      <div key={`${h.number}-${i}`} className="py-1.5 flex items-center justify-between gap-2">
                        <span className="font-semibold text-[#0F172A] truncate">{h.name}</span>
                        <span className="font-mono text-[#1F5BFF] shrink-0">{h.number}</span>
                      </div>
                    ))}
                  </div>
                )}
                {lokoStatusParsed && (
                  <div className="rounded-xl bg-[#F4F7FC] p-3 flex flex-col gap-1.5 text-xs">
                    <div className="flex items-center justify-between gap-2">
                      <span className="font-bold text-[#0B1F4D] truncate">{lokoStatusParsed.trainName}</span>
                      <span className="font-mono text-[11px] text-[#1F5BFF] shrink-0">
                        {lokoStatusParsed.delayMin === null
                          ? 'Live'
                          : lokoStatusParsed.delayMin <= 2
                            ? 'On Time'
                            : `+${lokoStatusParsed.delayMin}m`}
                      </span>
                    </div>
                    <p className="text-[11px] text-[#334155]">
                      {lokoStatusParsed.currentStationName || lokoStatusParsed.positionText || lokoStatusParsed.runningStatus || 'Live status active'}
                    </p>
                    {lokoStatusParsed.nextStationName && (
                      <p className="text-[10.5px] text-[#526074]">
                        Next: {lokoStatusParsed.nextStationName} {lokoStatusParsed.nextExpectedTime ? `· ${lokoStatusParsed.nextExpectedTime}` : ''}
                      </p>
                    )}
                  </div>
                )}
              </div>
            )}
          </>
        ) : null}
      </aside>

      {showSeatingModal && selectedAc && (
        <div className="fixed inset-0 z-50 bg-black/75 backdrop-blur-md flex items-center justify-center p-4 overflow-y-auto">
          <div className="bg-[#121212] border border-white/15 rounded-[36px] max-w-4xl w-full p-6 md:p-8 text-white flex flex-col gap-6 shadow-2xl relative overflow-hidden my-auto max-h-[92vh] overflow-y-auto">
            {/* Close Button */}
            <button
              type="button"
              onClick={() => setShowSeatingModal(false)}
              className="absolute top-6 right-6 w-10 h-10 rounded-full bg-white/10 hover:bg-white/20 flex items-center justify-center text-white transition-colors z-20"
            >
              <X className="w-5 h-5" />
            </button>

            {/* Modal Header */}
            <div className="flex items-center gap-3">
              <div className="w-12 h-12 rounded-2xl bg-[#1F5BFF] flex items-center justify-center text-white font-display font-bold text-lg">
                ✈
              </div>
              <div>
                <span className="text-xs font-semibold tracking-widest text-[#84CC16] uppercase">Cabin &amp; Seating Plan</span>
                <h2 className="font-display text-2xl md:text-3xl font-black text-white">{selectedAc.name}</h2>
              </div>
            </div>

            {/* Top Half (Dashboard with Side View & Seat Map) */}
            <div className="bg-[#1A1A24] border border-white/10 rounded-3xl p-5 md:p-6 flex flex-col gap-5">
              <div className="flex items-center justify-between">
                <h3 className="font-display text-lg font-bold text-white">Choose Seats</h3>
                <div className="flex items-center gap-3 text-xs text-white/60">
                  <span className="flex items-center gap-1.5"><span className="w-2.5 h-2.5 rounded-full bg-purple-500 inline-block" /> Selected / Booked</span>
                  <span className="flex items-center gap-1.5"><span className="w-2.5 h-2.5 rounded-full bg-white/30 inline-block" /> Available</span>
                </div>
              </div>

              {/* Section Tabs */}
              <div className="flex items-center gap-2 bg-black/30 p-1.5 rounded-2xl self-start">
                {[1, 2, 3].map((s) => (
                  <button
                    key={s}
                    type="button"
                    onClick={() => setSection(s)}
                    className={`px-5 py-2 rounded-xl text-xs font-bold transition-all ${
                      section === s ? 'bg-[#84CC16] text-black shadow-md' : 'text-white/70 hover:text-white'
                    }`}
                  >
                    Section {s} {s === 1 ? '(Business)' : s === 2 ? '(Premium Economy)' : '(Economy)'}
                  </button>
                ))}
              </div>

              {/* Seat Map Grid & 3D Feature Card */}
              <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-center">
                <button
                  type="button"
                  onClick={() => setShowCabin3d((v) => !v)}
                  className="lg:col-span-4 bg-black border border-white/10 rounded-2xl p-5 flex flex-col justify-between gap-4 shadow-inner relative overflow-hidden group text-left hover:border-[#84CC16]/50 transition-colors"
                >
                  <div className="absolute right-2 top-2 w-16 h-16 bg-[#84CC16]/10 rounded-full blur-xl pointer-events-none" />
                  <div className="flex items-center justify-between">
                    <div className="w-10 h-10 rounded-xl bg-[#84CC16] text-black flex items-center justify-center font-bold shadow-md">
                      <Sparkles className="w-5 h-5" />
                    </div>
                    <span className="text-[10px] font-bold px-2 py-1 rounded-full bg-[#84CC16]/15 text-[#84CC16]">
                      {showCabin3d ? 'Hide 3D' : 'Show 3D'}
                    </span>
                  </div>
                  <div>
                    <h4 className="font-display text-base font-bold text-white">3D Cabin View</h4>
                    <p className="text-xs text-white/60 mt-1 leading-relaxed">
                      Preview the cabin in 3D and see your selected seat {selectedSeat} highlighted in the seat row.
                    </p>
                  </div>
                </button>

                <div className="lg:col-span-8 flex flex-col gap-3">
                {showCabin3d && (
                  <div className="bg-black/50 rounded-2xl p-4 border border-[#84CC16]/30">
                    <div className="flex items-center justify-between mb-1">
                      <span className="text-[11px] font-bold text-[#84CC16]">3D Cabin · {selectedAc.name}</span>
                      <span className="text-[10px] font-mono text-white/70">Selected seat {selectedSeat}</span>
                    </div>
                    <div className="h-48 flex items-center justify-center overflow-hidden" style={{ perspective: '1000px' }}>
                      <div
                        className="relative"
                        style={{ transform: 'rotateX(56deg) rotateZ(-30deg)', transformStyle: 'preserve-3d' }}
                      >
                        <div
                          className="absolute -inset-4 rounded-2xl bg-white/[0.06] border border-white/10"
                          style={{ transform: 'translateZ(-12px)' }}
                        />
                        <div className="grid grid-cols-6 gap-x-3.5 gap-y-1.5" style={{ transformStyle: 'preserve-3d' }}>
                          {Array.from({ length: 14 }).map((_, r) =>
                            ['A', 'B', 'C', 'D', 'E', 'F'].map((col, ci) => {
                              const seatId = `${r + 1}${col}`;
                              const isSel = selectedSeat === seatId;
                              const booked = ((r * 6 + ci) * 7 + section) % 3 === 0;
                              return (
                                <button
                                  key={seatId}
                                  type="button"
                                  onClick={() => !booked && setSelectedSeat(seatId)}
                                  style={{ transformStyle: 'preserve-3d', transform: 'translateZ(12px)' }}
                                  className={`w-7 h-7 rounded-md flex items-center justify-center text-[8px] font-mono font-bold shadow-lg transition-colors ${
                                    isSel
                                      ? 'bg-[#1F5BFF] text-white ring-2 ring-white/70'
                                      : booked
                                        ? 'bg-purple-600/70 text-white/80'
                                        : 'bg-white/15 text-white/80 hover:bg-white/25'
                                  }`}
                                >
                                  {seatId}
                                </button>
                              );
                            })
                          )}
                        </div>
                      </div>
                    </div>
                  </div>
                )}

                <div className="bg-black/40 rounded-2xl p-4 border border-white/10 grid grid-cols-6 gap-2 text-center">
                  {['A', 'B', 'C', 'D', 'E', 'F'].map((col) => (
                    <div key={col} className="text-[10px] font-mono font-bold text-white/40 pb-1">{col}</div>
                  ))}
                  {Array.from({ length: 24 }).map((_, i) => {
                    const row = Math.floor(i / 6) + 1;
                    const col = ['A', 'B', 'C', 'D', 'E', 'F'][i % 6];
                    const seatId = `${row}${col}`;
                    const isSelected = selectedSeat === seatId;
                    const isBooked = (i * 7 + section) % 3 === 0;

                    return (
                      <button
                        key={seatId}
                        type="button"
                        disabled={isBooked}
                        onClick={() => setSelectedSeat(seatId)}
                        className={`py-2 rounded-lg text-xs font-mono font-bold transition-all ${
                          isSelected
                            ? 'bg-[#1F5BFF] text-white ring-2 ring-white/50 scale-105 shadow-md'
                            : isBooked
                              ? 'bg-purple-600/60 text-white/80 cursor-not-allowed'
                              : 'bg-white/10 text-white hover:bg-white/20'
                        }`}
                      >
                        {seatId}
                      </button>
                    );
                  })}
                </div>
                </div>
              </div>
            </div>

            {/* Bottom Half: Mobile interactive mood prompt */}
            <div className="bg-gradient-to-br from-[#1E293B] to-[#0F172A] border border-white/10 rounded-3xl p-5 md:p-6 flex flex-col md:flex-row items-center justify-between gap-4">
              <div className="flex items-center gap-3">
                <div className="w-10 h-10 rounded-full bg-gradient-to-tr from-purple-500 to-pink-500 flex items-center justify-center text-white font-bold text-sm shadow-md">
                  😎
                </div>
                <div>
                  <p className="text-xs text-white/60">Selected Seat: <span className="text-[#84CC16] font-mono font-bold">{selectedSeat}</span></p>
                  <h4 className="font-display text-sm font-bold text-white mt-0.5">What&apos;s your mood after the location?</h4>
                </div>
              </div>

              <div className="flex items-center gap-3 w-full md:w-auto">
                <input
                  type="text"
                  value={mood}
                  onChange={(e) => setMood(e.target.value)}
                  placeholder="e.g. Excited & Ready"
                  className="px-4 py-2.5 rounded-full bg-black/40 border border-white/20 text-xs text-white focus:outline-none focus:border-[#84CC16] flex-1 md:w-48"
                />
                <button
                  type="button"
                  onClick={() => {
                    alert(`Seat ${selectedSeat} confirmed for ${selectedAc.name} with mood: "${mood}"!`);
                    setShowSeatingModal(false);
                  }}
                  className="w-12 h-12 rounded-full bg-[#84CC16] hover:bg-[#65A30D] text-black flex items-center justify-center font-black shadow-lg transition-transform hover:scale-105 shrink-0"
                  title="Confirm Seating & Mood"
                >
                  ✓
                </button>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
