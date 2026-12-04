import { useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { ChevronDown, House, Lock, Presentation } from 'lucide-react';
import RenLogo from '../site/ui/RenLogo';
import { ICONS } from './icons';
import { groups, portal } from './menu';
import { portalHref } from '../lib/route';
import { EASE } from '../lib/ease';
import { useDoc } from './data/store';
import { useDecisions } from './state';

const KEY = 'ren-insights.closed-groups';

function loadClosed(): string[] {
  try { return JSON.parse(localStorage.getItem(KEY) ?? '[]') as string[]; } catch { return []; }
}

/** REN navy sidebar: the official white logo, every area by group (groups fold), and the session controls. */
export default function Sidebar({ activeArea, play, onReplay }: { activeArea?: string; play: boolean; onReplay: () => void }) {
  // Arriving at a page whose group is folded opens that group, so the highlighted item is visible.
  const activeGroup = groups.find(g => g.areas.some(a => a.id === activeArea))?.id;
  const [closed, setClosed] = useState<string[]>(() => loadClosed().filter(id => id !== activeGroup));
  const [shownGroup, setShownGroup] = useState(activeGroup);
  if (activeGroup !== shownGroup) {
    setShownGroup(activeGroup);
    if (activeGroup && closed.includes(activeGroup)) setClosed(closed.filter(x => x !== activeGroup));
  }
  useEffect(() => { try { localStorage.setItem(KEY, JSON.stringify(closed)); } catch { /* storage blocked */ } }, [closed]);

  // Keep the highlighted item in view when the page changes from outside the sidebar (search, home cards).
  const side = useRef<HTMLElement>(null);
  useEffect(() => {
    const box = side.current;
    const el = box?.querySelector<HTMLElement>('.p-link.is-active');
    if (!box || !el) return;
    const visible = el.offsetTop >= box.scrollTop && el.offsetTop + el.offsetHeight <= box.scrollTop + box.clientHeight;
    if (!visible) box.scrollTo({ top: Math.max(0, el.offsetTop - box.clientHeight / 2), behavior: 'smooth' });
  }, [activeArea]);

  const toggle = (id: string) => setClosed(c => (c.includes(id) ? c.filter(x => x !== id) : [...c, id]));

  // Alerts still waiting for a decision in this session: the same count as the queue in Alertas e decisões.
  const doc = useDoc();
  const { decisions } = useDecisions();
  const pending = doc.status === 'ready' ? doc.data.alertas.filter(a => a.aberto && !decisions[a.id]).length : 0;

  return (
    <aside className="p-side" aria-label={portal.menuLabel} ref={side}>
      <a className="p-brand" href={portalHref()} aria-label={portal.brand}>
        <RenLogo white play={play} height={22} />
        <span className="p-brand-name">Insights</span>
      </a>
      <div className="p-brand-tag">{portal.tagline}</div>

      <nav className="p-nav">
        <a className={`p-link${activeArea ? '' : ' is-active'}`} href={portalHref()} aria-current={activeArea ? undefined : 'page'}>
          <House size={18} /><span>{portal.home}</span>
        </a>
        {groups.map(g => {
          const open = !closed.includes(g.id);
          return (
            <div key={g.id} className="p-group">
              <button type="button" className="p-group-btn" aria-expanded={open} aria-label={portal.toggleGroup(g.label)} onClick={() => toggle(g.id)}>
                <span>{g.label}</span>
                <ChevronDown size={14} className={`p-group-chev${open ? ' is-open' : ''}`} aria-hidden />
              </button>
              <AnimatePresence initial={false}>
                {open && (
                  <motion.div
                    className="p-group-items"
                    initial={{ height: 0, opacity: 0 }}
                    animate={{ height: 'auto', opacity: 1 }}
                    exit={{ height: 0, opacity: 0 }}
                    transition={{ duration: 0.3, ease: EASE }}
                  >
                    {g.areas.map(a => {
                      const Icon = ICONS[a.icon];
                      const on = a.id === activeArea;
                      return (
                        <a key={a.id} className={`p-link${on ? ' is-active' : ''}`} href={portalHref(a.id)} aria-current={on ? 'page' : undefined}>
                          <Icon size={18} /><span>{a.short}</span>
                          {a.id === 'alertas' && pending > 0 && <span className="p-badge" aria-label={`${pending} por decidir`}>{pending}</span>}
                        </a>
                      );
                    })}
                  </motion.div>
                )}
              </AnimatePresence>
            </div>
          );
        })}
      </nav>

      <div className="p-side-foot">
        <div className="p-session"><span className="p-session-dot" aria-hidden />{portal.session}</div>
        <a className="p-foot-link" href="#/"><Presentation size={16} />{portal.back}</a>
        <button type="button" className="p-foot-link" onClick={onReplay}><Lock size={16} />{portal.lock}</button>
        <div className="p-powered">{portal.poweredBy}<img src="brand/snowflake-logo.svg" alt="Snowflake" /></div>
      </div>
    </aside>
  );
}
