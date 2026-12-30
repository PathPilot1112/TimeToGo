import { useMemo, useState } from 'react';
import { Crosshair, Plane, Shield, TrainFront, Wrench, X } from 'lucide-react';
import {
  getSeatBadge,
  layoutCode,
  resolveSeatMap,
  resolveTrainSeatMap,
  type SeatMapSpec,
} from '../lib/seatMaps';

interface SeatingPlanModalProps {
  kind: 'aircraft' | 'train';
  code: string;
  name: string;
  onClose: () => void;
}

export function SeatingPlanModal({ kind, code, name, onClose }: SeatingPlanModalProps) {
  const seatSpec: SeatMapSpec = useMemo(
    () => (kind === 'train' ? resolveTrainSeatMap(`${name} ${code}`) : resolveSeatMap(code || name)),
    [kind, code, name],
  );

  const [deckIndex, setDeckIndex] = useState(0);
  const [sectionIndex, setSectionIndex] = useState(0);
  const [showCabin3d, setShowCabin3d] = useState(false);
  const [seatZoom, setSeatZoom] = useState(1);
  const [mood, setMood] = useState('');
  const [seatNotice, setSeatNotice] = useState<string | null>(null);

  const safeDeckIdx = Math.min(deckIndex, seatSpec.decks.length - 1);
  const activeDeck = seatSpec.decks[safeDeckIdx];
  const safeSecIdx = Math.min(sectionIndex, activeDeck.sections.length - 1);
  const activeSec = activeDeck.sections[safeSecIdx];
  const seatLetters = activeSec.blocks.flat();
  const rows = Array.from(
    { length: activeSec.endRow - activeSec.startRow + 1 },
    (_, i) => activeSec.startRow + i,
  );

  const defaultSeat = `${activeSec.startRow}${activeSec.blocks[0]?.[0] ?? 'A'}`;
  const [selectedSeat, setSelectedSeat] = useState<string>(defaultSeat);

  const mode = seatSpec.mode ?? (kind === 'train' ? 'train' : 'aircraft');
  const isSpecialSingleCrew = mode === 'fighter' || mode === 'cab';
  const isWideCabin = seatLetters.length >= 9;
  const isLabelWide = seatLetters.some((l) => l.length > 1);
  const previewRows = rows.slice(0, 8);

  const isBooked = (row: number, letter: string) => {
    if (isSpecialSingleCrew || mode === 'helicopter' || mode === 'cargo') return false;
    const ci = seatLetters.indexOf(letter);
    return (row * 11 + ci * 7 + safeDeckIdx * 5 + safeSecIdx * 3) % 5 === 0;
  };

  const HeaderIcon =
    mode === 'fighter'
      ? Crosshair
      : mode === 'cargo'
        ? Shield
        : mode === 'cab'
          ? Wrench
          : kind === 'train' || mode === 'train'
            ? TrainFront
            : Plane;

  const modeLabel =
    mode === 'fighter'
      ? 'Ejection Cockpit'
      : mode === 'helicopter'
        ? 'Rotorcraft Cabin'
        : mode === 'cargo'
          ? 'Troop / Cargo Deck'
          : mode === 'cab'
            ? 'Driver Cab'
            : mode === 'train'
              ? 'Coach Layout'
              : 'Cabin Layout';

  const pickDeck = (di: number) => {
    const nextDeck = seatSpec.decks[di];
    const nextSec = nextDeck?.sections[0];
    setDeckIndex(di);
    setSectionIndex(0);
    setSelectedSeat(`${nextSec?.startRow ?? 1}${nextSec?.blocks[0]?.[0] ?? 'A'}`);
    setSeatNotice(null);
  };

  const pickSection = (si: number) => {
    const nextSec = activeDeck.sections[si];
    setSectionIndex(si);
    setSelectedSeat(`${nextSec?.startRow ?? 1}${nextSec?.blocks[0]?.[0] ?? 'A'}`);
    setSeatNotice(null);
  };

  const unitLabel = mode === 'cab' ? 'crew' : mode === 'fighter' ? 'seat(s)' : 'seats';
  const frontIndicator =
    mode === 'fighter'
      ? '▲ NOSE / RADOME · BUBBLE CANOPY ▲'
      : mode === 'helicopter'
        ? '▲ MAIN ROTOR · COCKPIT NOSE ▲'
        : mode === 'cargo'
          ? '▲ FLIGHT DECK FORWARD · REAR RAMP AFT ▼'
          : mode === 'cab'
            ? '▲ WINDSHIELD / TRACK DIRECTION ▲'
            : mode === 'train'
              ? '▲ DIRECTION OF TRAVEL / FRONT OF COACH ▲'
              : '▲ NOSE / FLIGHT DECK ▲';

  return (
    <div className="fixed inset-0 z-50 bg-black/75 flex items-center justify-center p-4 overflow-y-auto">
      <div className="bg-[#1F242B] border border-white/15 rounded-[28px] max-w-4xl w-full p-5 md:p-7 text-white flex flex-col gap-4 shadow-2xl relative my-auto max-h-[92vh] overflow-y-auto">
        <button
          type="button"
          onClick={onClose}
          className="absolute top-5 right-5 w-9 h-9 rounded-full bg-white/10 hover:bg-white/20 flex items-center justify-center text-white transition-colors z-20"
        >
          <X className="w-5 h-5" />
        </button>

        <div className="flex items-center gap-3 pr-10">
          <div className="w-11 h-11 rounded-2xl bg-[#374151] border border-white/20 flex items-center justify-center text-white shrink-0">
            <HeaderIcon className="w-5 h-5" />
          </div>
          <div className="min-w-0">
            <span className="text-[10px] font-semibold tracking-widest text-[#D1D5DB] uppercase block truncate">
              {code || modeLabel} · {seatSpec.family} · ~{seatSpec.approxSeats} {unitLabel}
            </span>
            <h2 className="font-display text-xl md:text-2xl font-black text-white truncate">
              {name}
            </h2>
          </div>
        </div>

        {(seatSpec.note || activeSec.note) && (
          <div className="rounded-2xl bg-[#2A3038] border border-white/10 px-4 py-2.5 text-xs text-[#E5E7EB] leading-relaxed">
            {seatSpec.note}
            {activeSec.note && seatSpec.note ? ' ' : ''}
            {activeSec.note && <span className="text-[#CBD5E1]">{activeSec.note}</span>}
          </div>
        )}

        <div className="bg-[#2A3038] border border-white/10 rounded-2xl p-4 md:p-5 flex flex-col gap-4">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <h3 className="font-display text-base font-bold text-white">
              {activeDeck.name} · {activeSec.name} ({layoutCode(activeSec)})
            </h3>
            <div className="flex flex-wrap items-center gap-3 text-[11px] text-[#D1D5DB]">
              {!isSpecialSingleCrew && mode !== 'helicopter' && mode !== 'cargo' && (
                <span className="flex items-center gap-1.5">
                  <span className="w-2.5 h-2.5 rounded-full bg-[#4B5563] inline-block" /> Occupied
                </span>
              )}
              <span className="flex items-center gap-1.5">
                <span className="w-2.5 h-2.5 rounded-full bg-[#9CA3AF] inline-block" /> Available
              </span>
              <span className="flex items-center gap-1.5">
                <span className="w-2.5 h-2.5 rounded-full bg-white inline-block" /> Selected
              </span>
              {activeSec.exitRows && activeSec.exitRows.length > 0 && (
                <span className="flex items-center gap-1.5">
                  <span className="w-2.5 h-2.5 rounded-full bg-amber-500 inline-block" />
                  {mode === 'train' ? 'Door' : 'Exit Row'}
                </span>
              )}
            </div>
          </div>

          {seatSpec.decks.length > 1 && (
            <div className="flex flex-wrap items-center gap-2">
              {seatSpec.decks.map((d, di) => (
                <button
                  key={d.name}
                  type="button"
                  onClick={() => pickDeck(di)}
                  className={`px-3.5 py-1.5 rounded-full text-xs font-bold border transition-colors ${
                    safeDeckIdx === di
                      ? 'bg-white text-[#111827] border-white'
                      : 'bg-[#374151] text-[#E5E7EB] border-[#6B7280] hover:bg-[#4B5563]'
                  }`}
                >
                  {d.name}
                </button>
              ))}
            </div>
          )}

          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex flex-wrap items-center gap-2">
              {activeDeck.sections.map((s, si) => (
                <button
                  key={s.name}
                  type="button"
                  onClick={() => pickSection(si)}
                  className={`px-3.5 py-1.5 rounded-xl text-xs font-bold border transition-colors ${
                    safeSecIdx === si
                      ? 'bg-[#D1D5DB] text-[#111827] border-white'
                      : 'bg-[#1F242B] text-[#E5E7EB] border-[#4B5563] hover:bg-[#374151]'
                  }`}
                >
                  {s.name} ({layoutCode(s)})
                </button>
              ))}
            </div>
            <div className="flex items-center gap-1.5 text-xs text-[#D1D5DB]">
              <button
                type="button"
                onClick={() => setSeatZoom((z) => Math.max(0.75, +(z - 0.15).toFixed(2)))}
                className="px-2 py-1 rounded-lg bg-[#1F242B] border border-[#4B5563] hover:bg-[#374151]"
              >
                −
              </button>
              <span className="font-mono text-[11px] w-10 text-center">{Math.round(seatZoom * 100)}%</span>
              <button
                type="button"
                onClick={() => setSeatZoom((z) => Math.min(1.6, +(z + 0.15).toFixed(2)))}
                className="px-2 py-1 rounded-lg bg-[#1F242B] border border-[#4B5563] hover:bg-[#374151]"
              >
                +
              </button>
              {!isSpecialSingleCrew && (
                <button
                  type="button"
                  onClick={() => setShowCabin3d((v) => !v)}
                  className="ml-1 px-3 py-1 rounded-lg bg-[#374151] border border-[#6B7280] text-white font-semibold hover:bg-[#4B5563]"
                >
                  {showCabin3d ? 'Hide 3D' : 'Show 3D'}
                </button>
              )}
            </div>
          </div>

          {showCabin3d && !isSpecialSingleCrew && (
            <div className="bg-[#171A1F] rounded-2xl p-4 border border-white/10 overflow-hidden">
              <div className="flex items-center justify-between mb-1">
                <span className="text-[11px] font-bold text-[#E5E7EB]">
                  3D {modeLabel} · {name} ({layoutCode(activeSec)})
                </span>
                <span className="text-[10px] font-mono text-[#9CA3AF]">Selected {selectedSeat}</span>
              </div>
              <div className="h-44 flex items-center justify-center" style={{ perspective: '900px' }}>
                <div
                  className="p-3 rounded-2xl bg-[#2D333C] border border-white/15"
                  style={{ transform: 'rotateX(52deg) rotateZ(-22deg)' }}
                >
                  <div className="flex flex-col gap-1">
                    {previewRows.map((row) => (
                      <div key={row} className="flex items-center justify-center">
                        {activeSec.blocks.map((block, bi) => (
                          <div key={bi} className={`flex gap-1 ${bi > 0 ? 'ml-3' : ''}`}>
                            {block.map((letter) => {
                              const id = `${row}${letter}`;
                              const booked = isBooked(row, letter);
                              const isSel = selectedSeat === id;
                              return (
                                <button
                                  key={id}
                                  type="button"
                                  disabled={booked}
                                  onClick={() => setSelectedSeat(id)}
                                  className={`${isWideCabin ? 'w-5 h-4 text-[7px]' : isLabelWide ? 'px-1.5 min-w-8 h-5 text-[7px]' : 'w-6 h-5 text-[8px]'} rounded font-mono font-bold transition-colors ${
                                    isSel
                                      ? 'bg-white text-[#111827] ring-1 ring-white'
                                      : booked
                                        ? 'bg-[#4B5563] text-[#CBD5E1] cursor-not-allowed'
                                        : 'bg-[#9CA3AF] text-[#111827] hover:bg-white'
                                  }`}
                                >
                                  {letter}
                                </button>
                              );
                            })}
                          </div>
                        ))}
                      </div>
                    ))}
                  </div>
                </div>
              </div>
            </div>
          )}

          <div className="bg-[#1F242B] rounded-2xl p-4 border border-white/10 overflow-x-auto">
            <div className="text-center text-[9.5px] font-mono tracking-widest text-[#9CA3AF] uppercase mb-3">
              {frontIndicator}
            </div>
            <div
              className={`inline-flex flex-col gap-1.5 min-w-max origin-top-left ${
                isSpecialSingleCrew ? 'mx-auto flex w-full items-center' : ''
              }`}
              style={{ transform: `scale(${seatZoom})` }}
            >
              {isSpecialSingleCrew ? (
                <div className="mx-auto flex flex-col items-center gap-3 px-10 py-6 rounded-[44px] bg-[#262B33] border-2 border-[#6B7280] shadow-inner">
                  {rows.map((row) => (
                    <div key={row} className="flex items-center justify-center gap-3">
                      {activeSec.blocks.map((block, bi) => (
                        <div key={bi} className="flex gap-3">
                          {block.map((letter) => {
                            const seatId = `${row}${letter}`;
                            const badge = getSeatBadge(activeSec, row, letter);
                            const isSel = selectedSeat === seatId;
                            return (
                              <button
                                key={seatId}
                                type="button"
                                onClick={() => setSelectedSeat(seatId)}
                                className={`min-w-[88px] px-4 py-4 rounded-2xl border-2 flex flex-col items-center gap-1 transition-all ${
                                  isSel
                                    ? 'bg-white text-[#111827] border-white shadow-lg'
                                    : 'bg-[#374151] text-white border-[#9CA3AF] hover:bg-[#4B5563]'
                                }`}
                              >
                                <span className="font-mono text-sm font-black">
                                  {badge || letter}
                                </span>
                                <span className={`text-[9.5px] font-semibold uppercase tracking-wide ${isSel ? 'text-[#374151]' : 'text-[#D1D5DB]'}`}>
                                  {mode === 'fighter'
                                    ? row === 1 ? 'Front · Pilot' : 'Rear · WSO'
                                    : `Station ${letter}`}
                                </span>
                              </button>
                            );
                          })}
                        </div>
                      ))}
                    </div>
                  ))}
                </div>
              ) : (
                <>
                  <div className="flex items-center pb-1">
                    <span className="w-7" />
                    {activeSec.blocks.map((block, bi) => (
                      <div key={bi} className={`flex gap-1.5 ${bi > 0 ? 'ml-5' : ''}`}>
                        {block.map((letter) => (
                          <span
                            key={letter}
                            className={`${isWideCabin ? 'w-7' : isLabelWide ? 'w-12' : 'w-8'} text-center text-[10px] font-mono font-bold text-[#9CA3AF]`}
                          >
                            {letter}
                          </span>
                        ))}
                      </div>
                    ))}
                  </div>
                  {rows.map((row) => {
                    const isExit = activeSec.exitRows?.includes(row);
                    const onWing =
                      activeSec.wingRange && row >= activeSec.wingRange[0] && row <= activeSec.wingRange[1];
                    return (
                      <div
                        key={row}
                        className={`flex items-center px-1 py-0.5 rounded ${
                          isExit ? 'border-t border-amber-500 pt-1.5 mt-1' : ''
                        } ${onWing ? 'border-x-2 border-[#9CA3AF]' : ''}`}
                      >
                        <span
                          className={`w-7 pr-1.5 text-right text-[10px] font-mono ${
                            isExit ? 'text-amber-400 font-bold' : 'text-[#9CA3AF]'
                          }`}
                        >
                          {row}
                        </span>
                        {activeSec.blocks.map((block, bi) => (
                          <div key={bi} className={`flex gap-1.5 ${bi > 0 ? 'ml-5' : ''}`}>
                            {block.map((letter) => {
                              const seatId = `${row}${letter}`;
                              const booked = isBooked(row, letter);
                              const isSel = selectedSeat === seatId;
                              const badge = getSeatBadge(activeSec, row, letter);
                              return (
                                <button
                                  key={seatId}
                                  type="button"
                                  disabled={booked}
                                  onClick={() => setSelectedSeat(seatId)}
                                  title={`${seatId}${badge ? ` · ${badge}` : ''}${isExit ? (mode === 'train' ? ' (Door)' : ' (Exit Row)') : ''}${onWing ? ' (Over Wing)' : ''}`}
                                  className={`${isWideCabin ? 'w-7 h-7 text-[10px]' : isLabelWide ? 'w-12 min-h-9 py-1 text-[9px]' : 'w-8 min-h-7 py-0.5 text-[10px]'} rounded-md font-mono font-bold transition-colors flex flex-col items-center justify-center leading-tight ${
                                    isSel
                                      ? 'bg-white text-[#111827] ring-2 ring-[#E5E7EB]'
                                      : booked
                                        ? 'bg-[#4B5563] text-[#CBD5E1] cursor-not-allowed'
                                        : 'bg-[#9CA3AF] text-[#111827] hover:bg-white'
                                  }`}
                                >
                                  <span>{letter}</span>
                                  {badge && !isWideCabin && (
                                    <span className="text-[7px] font-semibold opacity-80">{badge}</span>
                                  )}
                                </button>
                              );
                            })}
                          </div>
                        ))}
                      </div>
                    );
                  })}
                </>
              )}
            </div>
          </div>
        </div>

        <div className="bg-[#2D333C] border border-white/10 rounded-2xl p-4 flex flex-col md:flex-row items-center justify-between gap-3">
          <div>
            <p className="text-xs text-[#D1D5DB]">
              Selected: <span className="text-white font-mono font-bold">{selectedSeat}</span> · {layoutCode(activeSec)} · {activeDeck.name}
            </p>
            {seatNotice && <p className="text-[11px] text-emerald-300 mt-0.5">{seatNotice}</p>}
          </div>
          <div className="flex items-center gap-2 w-full md:w-auto">
            <input
              type="text"
              value={mood}
              onChange={(e) => setMood(e.target.value)}
              placeholder={mode === 'train' ? 'Window / lower berth note' : 'Seat preference note'}
              className="px-3.5 py-2 rounded-full bg-[#1F242B] border border-[#6B7280] text-xs text-white focus:outline-none focus:border-white flex-1 md:w-52"
            />
            <button
              type="button"
              onClick={() => {
                setSeatNotice(`Confirmed ${selectedSeat} (${layoutCode(activeSec)}) on ${name}${mood.trim() ? ` — ${mood.trim()}` : ''}`);
              }}
              className="px-5 py-2 rounded-full bg-white hover:bg-[#E5E7EB] text-[#111827] text-xs font-extrabold transition-colors shrink-0"
            >
              Confirm
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
