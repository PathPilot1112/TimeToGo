import {
  CloudOff,
  Eye,
  PlaneTakeoff,
  Radar,
  Ticket,
  TrainFront,
} from 'lucide-react';
import type { AppRoute } from '../types/opensky';

interface NavRailProps {
  activeRoute: AppRoute;
  onNavigate: (route: AppRoute) => void;
  authMode: 'oauth2' | 'anonymous' | 'loading';
  remainingCredits: number | null;
}

const NAV_ITEMS: { id: AppRoute; label: string; icon: typeof Radar }[] = [
  { id: 'radar', label: 'Radar', icon: Radar },
  { id: 'passes', label: 'Passes', icon: Ticket },
  { id: 'trains', label: 'Trains', icon: TrainFront },
  { id: 'spotter', label: 'Spotter', icon: Eye },
  { id: 'offline', label: 'Offline', icon: CloudOff },
];

export function NavRail({ activeRoute, onNavigate, authMode, remainingCredits }: NavRailProps) {
  return (
    <>
      {/* Desktop persistent left navigation rail */}
      <aside className="hidden md:flex w-20 shrink-0 bg-white border-r border-[#D0D7E6] flex-col items-center justify-between py-6 z-20">
        <div className="flex flex-col items-center gap-6 w-full">
          <button
            type="button"
            onClick={() => onNavigate('radar')}
            className="flex flex-col items-center gap-1.5 group focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#1F5BFF] rounded-xl p-1"
            aria-label="TimeToGo Home"
          >
            <div className="w-11 h-11 rounded-full bg-[#1F5BFF] flex items-center justify-center text-white shadow-sm group-hover:bg-[#1749D1] transition-colors">
              <PlaneTakeoff className="w-5 h-5" strokeWidth={2.2} />
            </div>
            <span className="font-display text-[11px] font-bold tracking-tight text-[#101828] whitespace-nowrap">
              TimeToGo
            </span>
          </button>

          <nav aria-label="Primary navigation" className="flex flex-col items-center gap-1.5 w-full px-2">
            {NAV_ITEMS.map(({ id, label, icon: Icon }) => {
              const active = activeRoute === id;
              return (
                <button
                  key={id}
                  type="button"
                  onClick={() => onNavigate(id)}
                  aria-current={active ? 'page' : undefined}
                  className={`w-full py-2.5 rounded-2xl flex flex-col items-center gap-1 transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#1F5BFF] ${
                    active
                      ? 'bg-[#E8EEF8] text-[#1F5BFF] font-semibold'
                      : 'text-[#5B6475] hover:bg-[#F6F8FC] hover:text-[#101828]'
                  }`}
                >
                  <Icon className="w-5 h-5" strokeWidth={active ? 2.3 : 1.8} />
                  <span className="text-[11px] leading-none whitespace-nowrap">{label}</span>
                </button>
              );
            })}
          </nav>
        </div>

        <div className="flex flex-col items-center gap-1 px-1 text-center">
          <span
            className="text-[10px] font-semibold tracking-wide text-[#1F5BFF] uppercase"
            title={
              authMode === 'oauth2'
                ? 'Authenticated via OpenSky OAuth2'
                : 'OpenSky anonymous mode'
            }
          >
            {authMode === 'oauth2' ? 'OAuth' : authMode === 'anonymous' ? 'Open' : 'Sync'}
          </span>
          {remainingCredits !== null && (
            <span className="font-mono tabular-nums text-[10px] text-[#5B6475]" title="Remaining OpenSky API credits">
              {remainingCredits} cr
            </span>
          )}
        </div>
      </aside>

      {/* Mobile bottom tab bar */}
      <nav
        aria-label="Mobile navigation"
        className="md:hidden fixed bottom-0 left-0 right-0 z-40 bg-white border-t border-[#D0D7E6] flex items-center justify-around px-2 py-1.5"
      >
        {NAV_ITEMS.map(({ id, label, icon: Icon }) => {
          const active = activeRoute === id;
          return (
            <button
              key={id}
              type="button"
              onClick={() => onNavigate(id)}
              aria-current={active ? 'page' : undefined}
              className={`min-h-[44px] flex-1 rounded-xl flex flex-col items-center justify-center gap-0.5 text-[11px] transition-colors ${
                active ? 'text-[#1F5BFF] font-semibold bg-[#E8EEF8]/70' : 'text-[#5B6475]'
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
