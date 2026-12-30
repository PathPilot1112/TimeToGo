import {
  BookOpen,
  Box,
  Radar,
  Ticket,
  TrainFront,
} from 'lucide-react';
import type { AppRoute } from '../types/opensky';

const LOGO_SRC = '/assets/aistudio/image_8f0139ed.png';

interface NavRailProps {
  activeRoute: AppRoute;
  onNavigate: (route: AppRoute) => void;
}

const NAV_ITEMS: { id: AppRoute; label: string; icon: typeof Radar }[] = [
  { id: 'radar', label: 'Radar', icon: Radar },
  { id: '3d', label: '3D', icon: Box },
  { id: 'passes', label: 'Passes', icon: Ticket },
  { id: 'trains', label: 'Trains', icon: TrainFront },
  { id: 'dex', label: 'Dex', icon: BookOpen },
];

export function NavRail({ activeRoute, onNavigate }: NavRailProps) {
  return (
    <>
      {/* Desktop persistent frosted glass navigation rail */}
      <aside className="hidden md:flex w-[84px] shrink-0 glass-surface border-r border-white/75 flex-col items-center justify-start py-6 z-20 relative">
        <div className="flex flex-col items-center gap-6 w-full">
          <button
            type="button"
            onClick={() => onNavigate('radar')}
            className="flex flex-col items-center gap-1.5 group focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#1F5BFF] rounded-2xl p-1"
            aria-label="TimeToGo Home"
          >
            <div className="w-12 h-12 rounded-full overflow-hidden bg-white shadow-[0_8px_22px_rgba(11,31,77,0.18)] ring-2 ring-white/90 group-hover:scale-105 transition-transform duration-200">
              <img
                src={LOGO_SRC}
                alt="TimeToGo wing logo"
                className="w-full h-full object-cover"
              />
            </div>
            <span className="font-display text-[11px] font-bold tracking-tight text-[#0B1F4D] whitespace-nowrap">
              TimeToGo
            </span>
          </button>

          <nav aria-label="Primary navigation" className="flex flex-col items-center gap-2 w-full px-2">
            {NAV_ITEMS.map(({ id, label, icon: Icon }) => {
              const active = activeRoute === id;
              return (
                <button
                  key={id}
                  type="button"
                  onClick={() => onNavigate(id)}
                  aria-current={active ? 'page' : undefined}
                  className={`w-full py-2.5 rounded-2xl flex flex-col items-center gap-1 transition-all duration-200 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#1F5BFF] ${
                    active
                      ? 'bg-[#1F5BFF]/12 text-[#1F5BFF] font-semibold shadow-[inset_0_1px_0_rgba(255,255,255,0.85)] ring-1 ring-[#1F5BFF]/20'
                      : 'text-[#526074] hover:bg-white/65 hover:text-[#0F172A]'
                  }`}
                >
                  <Icon className="w-5 h-5" strokeWidth={active ? 2.3 : 1.8} />
                  <span className="text-[11px] leading-none whitespace-nowrap">{label}</span>
                </button>
              );
            })}
          </nav>
        </div>
      </aside>

      {/* Mobile floating frosted glass bottom tab bar */}
      <nav
        aria-label="Mobile navigation"
        className="md:hidden fixed bottom-3 left-3 right-3 z-40 glass-surface rounded-3xl flex items-center justify-around px-2 py-1.5"
      >
        {NAV_ITEMS.map(({ id, label, icon: Icon }) => {
          const active = activeRoute === id;
          return (
            <button
              key={id}
              type="button"
              onClick={() => onNavigate(id)}
              aria-current={active ? 'page' : undefined}
              className={`min-h-[46px] flex-1 rounded-2xl flex flex-col items-center justify-center gap-0.5 text-[11px] transition-all ${
                active ? 'text-[#1F5BFF] font-semibold bg-[#1F5BFF]/12' : 'text-[#526074]'
              }`}
            >
              <Icon className="w-5 h-5" strokeWidth={active ? 2.2 : 1.8} />
              <span className="whitespace-nowrap">{label}</span>
            </button>
          );
        })}
      </nav>
    </>
  );
}
