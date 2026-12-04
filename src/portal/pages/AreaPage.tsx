import { motion } from 'framer-motion';
import { Clock, Database, Landmark } from 'lucide-react';
import { ICONS } from '../icons';
import { SOURCES, portal, type AreaInGroup, type Tab } from '../menu';
import { portalHref } from '../../lib/route';
import { EASE } from '../../lib/ease';

/** The shape a view will take: an indicator row, two charts and a table. No figures until real data arrives. */
function Placeholder() {
  return (
    <div className="p-sk" aria-hidden>
      {[0, 1, 2, 3].map(i => (
        <div key={i} className="p-sk-card is-kpi">
          <span className="p-sk-line w45" />
          <span className="p-sk-line w70 is-big" />
          <span className="p-sk-line w35" />
        </div>
      ))}
      <div className="p-sk-card is-chart">
        <span className="p-sk-line w30" />
        <svg className="p-sk-wave" viewBox="0 0 400 140" preserveAspectRatio="none">
          <path d="M0 112 C 50 96, 80 44, 140 58 S 240 122, 300 72 S 370 34, 400 46" />
          <path className="is-soft" d="M0 124 C 60 116, 100 82, 160 92 S 260 128, 320 102 S 380 80, 400 86" />
        </svg>
      </div>
      <div className="p-sk-card is-chart">
        <span className="p-sk-line w30" />
        <div className="p-sk-bars">{[58, 82, 46, 70, 94, 52, 76, 64].map((h, i) => <span key={i} style={{ height: `${h}%` }} />)}</div>
      </div>
      <div className="p-sk-card is-table">
        <span className="p-sk-line w20" />
        {[0, 1, 2, 3, 4].map(r => <div key={r} className="p-sk-row"><span /><span /><span /><span /></div>)}
      </div>
    </div>
  );
}

export default function AreaPage({ area, tab }: { area: AreaInGroup; tab: Tab }) {
  const Icon = ICONS[area.icon];
  return (
    <div className="p-area">
      <header className="p-head">
        <span className="p-head-icon"><Icon size={26} /></span>
        <div className="p-head-body">
          <div className="p-kicker">{area.group.label}</div>
          <h1 className="p-title">{area.name}</h1>
          <p className="p-text">{area.text}</p>
          <div className="p-meta">
            <span className="p-chip"><Landmark size={14} aria-hidden />{portal.owner}: {area.owner}</span>
            {area.sources.map(s => <span key={s} className={`p-chip is-${s}`}><Database size={14} aria-hidden />{SOURCES[s].label}</span>)}
          </div>
        </div>
      </header>

      <nav className="p-tabs" aria-label={portal.tabsLabel}>
        {area.tabs.map(t => {
          const on = t.id === tab.id;
          return (
            <a key={t.id} href={portalHref(area.id, t.id)} className={`p-tab${on ? ' is-on' : ''}`} aria-current={on ? 'page' : undefined}>
              {on && <motion.span layoutId={`p-tab-pill-${area.id}`} className="p-tab-pill" transition={{ type: 'spring', stiffness: 420, damping: 36 }} />}
              <span className="p-tab-label">{t.label}</span>
            </a>
          );
        })}
      </nav>

      <motion.section key={tab.id} className="p-view" initial={{ opacity: 0, y: 10, filter: 'blur(4px)' }} animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }} transition={{ duration: 0.4, ease: EASE }}>
        <div className="p-view-head">
          <div>
            <h2 className="p-view-title">{tab.label}</h2>
            <p className="p-view-text">{tab.text}</p>
          </div>
          <span className="p-prep"><Clock size={14} aria-hidden />{portal.prepBadge}</span>
        </div>
        <p className="p-prep-note">{portal.prepNote(area.sources.map(s => SOURCES[s].note).join(' e '))}</p>
        <Placeholder />
      </motion.section>
    </div>
  );
}
