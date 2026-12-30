import { useEffect, useRef, useState, type ReactNode } from 'react';
import { ChevronLeft, ChevronRight, X } from 'lucide-react';

export interface SwipeDeckCard {
  id: string;
  label: string;
  content: ReactNode;
}

interface SwipeCardDeckProps {
  cards: SwipeDeckCard[];
  resetKey: string;
  headerBadge?: ReactNode;
  onClose: () => void;
}

export function SwipeCardDeck({ cards, resetKey, headerBadge, onClose }: SwipeCardDeckProps) {
  const [index, setIndex] = useState(0);
  const touchStartRef = useRef<{ x: number; y: number } | null>(null);

  useEffect(() => {
    setIndex(0);
  }, [resetKey]);

  const safeIndex = Math.min(index, Math.max(0, cards.length - 1));
  const currentCard = cards[safeIndex];

  const prev = () => setIndex((i) => Math.max(0, i - 1));
  const next = () => setIndex((i) => Math.min(cards.length - 1, i + 1));

  return (
    <aside
      aria-label="Details drawer"
      onTouchStart={(e) => {
        const t = e.touches[0];
        if (t) touchStartRef.current = { x: t.clientX, y: t.clientY };
      }}
      onTouchEnd={(e) => {
        const start = touchStartRef.current;
        touchStartRef.current = null;
        const t = e.changedTouches[0];
        if (!start || !t) return;
        const dx = t.clientX - start.x;
        const dy = t.clientY - start.y;
        if (Math.abs(dx) > 42 && Math.abs(dx) > Math.abs(dy) * 1.2) {
          if (dx < 0) next();
          else prev();
        }
      }}
      className="fixed inset-x-3 bottom-20 md:inset-x-auto md:top-5 md:right-5 md:bottom-5 md:w-[420px] max-h-[62vh] md:max-h-[calc(100vh-40px)] z-30 glass-surface rounded-[28px] shadow-[0_24px_60px_rgba(11,31,77,0.22)] border border-white/85 flex flex-col overflow-hidden"
    >
      {/* Drag Handle + Pager Controls + Close */}
      <div className="px-4 pt-2.5 pb-2 border-b border-[#0F172A]/[0.07] flex flex-col gap-2 shrink-0 bg-white/45 backdrop-blur-md">
        <div className="mx-auto w-9 h-1 rounded-full bg-[#0F172A]/15 md:hidden" />
        <div className="flex items-center justify-between gap-2">
          <div className="flex items-center gap-1.5 min-w-0">
            {headerBadge}
            <div className="inline-flex items-center gap-1 bg-[#0F172A]/[0.05] rounded-full p-0.5">
              {cards.map((c, i) => (
                <button
                  key={c.id}
                  type="button"
                  onClick={() => setIndex(i)}
                  className={`px-2.5 py-1 rounded-full text-[11px] font-semibold transition-all whitespace-nowrap ${
                    safeIndex === i
                      ? 'bg-white text-[#0B1F4D] shadow-sm'
                      : 'text-[#526074] hover:text-[#0F172A]'
                  }`}
                >
                  {c.label}
                </button>
              ))}
            </div>
          </div>

          <div className="flex items-center gap-1 shrink-0">
            <button
              type="button"
              onClick={prev}
              disabled={safeIndex === 0}
              aria-label="Previous card"
              className="w-7 h-7 rounded-full hover:bg-[#0F172A]/[0.08] disabled:opacity-30 flex items-center justify-center text-[#0F172A]"
            >
              <ChevronLeft className="w-4 h-4" />
            </button>
            <button
              type="button"
              onClick={next}
              disabled={safeIndex >= cards.length - 1}
              aria-label="Next card"
              className="w-7 h-7 rounded-full hover:bg-[#0F172A]/[0.08] disabled:opacity-30 flex items-center justify-center text-[#0F172A]"
            >
              <ChevronRight className="w-4 h-4" />
            </button>
            <button
              type="button"
              onClick={onClose}
              aria-label="Close overlay"
              className="w-7 h-7 rounded-full bg-[#0F172A]/[0.07] hover:bg-[#0F172A]/[0.14] flex items-center justify-center text-[#0F172A]"
            >
              <X className="w-4 h-4" />
            </button>
          </div>
        </div>
      </div>

      {/* Active Card Content */}
      <div className="flex-1 overflow-y-auto p-4 flex flex-col gap-3.5">
        {currentCard?.content}
      </div>

      {/* Subtle Swipe Dots Footer */}
      {cards.length > 1 && (
        <div className="px-4 py-2 border-t border-[#0F172A]/[0.06] bg-white/35 flex items-center justify-between text-[10.5px] text-[#64748B] shrink-0">
          <span>Swipe cards</span>
          <div className="flex items-center gap-1.5">
            {cards.map((c, i) => (
              <button
                key={c.id}
                type="button"
                aria-label={`Card ${i + 1}: ${c.label}`}
                onClick={() => setIndex(i)}
                className={`h-1.5 rounded-full transition-all ${
                  safeIndex === i ? 'w-4 bg-[#1F5BFF]' : 'w-1.5 bg-[#0F172A]/20'
                }`}
              />
            ))}
          </div>
          <span className="font-mono tabular-nums">
            {safeIndex + 1}/{cards.length}
          </span>
        </div>
      )}
    </aside>
  );
}
