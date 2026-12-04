import { useMemo, useState, type KeyboardEvent } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { CornerDownLeft, Search as SearchIcon } from 'lucide-react';
import { ICONS } from './icons';
import { areas, portal, type IconName } from './menu';
import { navigate, portalHref } from '../lib/route';
import { EASE } from '../lib/ease';

type Hit = { href: string; title: string; sub: string; icon: IconName; kind: 'area' | 'tab' };

const HOME: Hit = { href: portalHref(), title: portal.home, sub: portal.homeText, icon: 'House', kind: 'area' };
const AREAS: Hit[] = areas.map(a => ({ href: portalHref(a.id), title: a.name, sub: a.group.label, icon: a.icon, kind: 'area' }));
const TABS: Hit[] = areas.flatMap(a => a.tabs.map(t => ({ href: portalHref(a.id, t.id), title: t.label, sub: `${a.short} · ${a.group.label}`, icon: a.icon, kind: 'tab' as const })));

/** Accent- and case-insensitive, so «hidrogenio» finds «Hidrogénio». */
const norm = (s: string) => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();

function Palette({ onClose }: { onClose: () => void }) {
  const [q, setQ] = useState('');
  const [sel, setSel] = useState(0);
  const hits = useMemo(() => {
    const n = norm(q.trim());
    if (!n) return [HOME, ...AREAS];
    return [HOME, ...AREAS, ...TABS].filter(h => norm(`${h.title} ${h.sub}`).includes(n)).slice(0, 14);
  }, [q]);

  const go = (h: Hit) => { navigate(h.href); onClose(); };
  const onKey = (e: KeyboardEvent) => {
    if (e.key === 'ArrowDown') { e.preventDefault(); setSel(s => Math.min(hits.length - 1, s + 1)); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); setSel(s => Math.max(0, s - 1)); }
    else if (e.key === 'Enter' && hits[sel]) { e.preventDefault(); go(hits[sel]); }
    else if (e.key === 'Escape') { e.preventDefault(); onClose(); }
  };

  return (
    <motion.div className="p-palette-backdrop" onMouseDown={onClose} initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} transition={{ duration: 0.2 }}>
      <motion.div
        className="p-palette"
        role="dialog"
        aria-modal="true"
        aria-label={portal.searchHint}
        onMouseDown={e => e.stopPropagation()}
        initial={{ opacity: 0, y: -12, scale: 0.98 }}
        animate={{ opacity: 1, y: 0, scale: 1 }}
        exit={{ opacity: 0, y: -8, scale: 0.98 }}
        transition={{ duration: 0.25, ease: EASE }}
      >
        <div className="p-palette-input">
          <SearchIcon size={18} aria-hidden />
          <input
            autoFocus
            value={q}
            onChange={e => { setQ(e.target.value); setSel(0); }}
            onKeyDown={onKey}
            placeholder={portal.searchPlaceholder}
            aria-label={portal.searchPlaceholder}
            role="combobox"
            aria-expanded="true"
            aria-controls="p-palette-list"
            aria-activedescendant={hits[sel] ? `p-hit-${sel}` : undefined}
          />
          <kbd>Esc</kbd>
        </div>
        <div className="p-palette-list" id="p-palette-list" role="listbox">
          {hits.length === 0 && <div className="p-palette-empty">{portal.searchEmpty(q.trim())}</div>}
          {hits.map((h, i) => {
            const Icon = ICONS[h.icon];
            return (
              <button
                key={h.href}
                id={`p-hit-${i}`}
                type="button"
                role="option"
                aria-selected={i === sel}
                className={`p-hit${i === sel ? ' is-sel' : ''}${h.kind === 'tab' ? ' is-tab' : ''}`}
                onMouseEnter={() => setSel(i)}
                onClick={() => go(h)}
              >
                <span className="p-hit-icon"><Icon size={16} /></span>
                <span className="p-hit-text"><strong>{h.title}</strong><small>{h.sub}</small></span>
                {i === sel && <CornerDownLeft size={15} className="p-hit-enter" aria-hidden />}
              </button>
            );
          })}
        </div>
        <div className="p-palette-foot">{portal.searchHelp}</div>
      </motion.div>
    </motion.div>
  );
}

/** ⌘K search over every area and view of the portal. State resets each time it opens. */
export default function Search({ open, onClose }: { open: boolean; onClose: () => void }) {
  return <AnimatePresence>{open && <Palette onClose={onClose} />}</AnimatePresence>;
}
