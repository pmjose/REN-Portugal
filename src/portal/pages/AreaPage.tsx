import { motion } from 'framer-motion';
import { Clock, Database, Landmark } from 'lucide-react';
import Placeholder from '../Placeholder';
import ViewOutlet from '../views/ViewOutlet';
import { hasView } from '../views/registry';
import { ICONS } from '../icons';
import { SOURCES, portal, type AreaInGroup, type Tab } from '../menu';
import { portalHref } from '../../lib/route';
import { EASE } from '../../lib/ease';

export default function AreaPage({ area, tab }: { area: AreaInGroup; tab: Tab }) {
  const Icon = ICONS[area.icon];
  const live = hasView(area.id, tab.id);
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
          {!live && <span className="p-prep"><Clock size={14} aria-hidden />{portal.prepBadge}</span>}
        </div>
        {live ? (
          <ViewOutlet area={area.id} tab={tab.id} />
        ) : (
          <>
            <p className="p-prep-note">{portal.prepNote(area.sources.map(s => SOURCES[s].note).join(' e '))}</p>
            <Placeholder />
          </>
        )}
      </motion.section>
    </div>
  );
}
