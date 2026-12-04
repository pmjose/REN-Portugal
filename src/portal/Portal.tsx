import { useEffect, useState } from 'react';
import { motion } from 'framer-motion';
import Sidebar from './Sidebar';
import Topbar from './Topbar';
import Search from './Search';
import PortalProviders from './PortalProviders';
import CoworkPanel from './cowork/CoworkPanel';
import Home from './pages/Home';
import AreaPage from './pages/AreaPage';
import { findArea, portal } from './menu';
import { navigate, portalHref, type Route } from '../lib/route';
import { EASE } from '../lib/ease';
import './portal.css';

type Props = {
  route: Extract<Route, { view: 'portal' }>;
  /** True once the gate's reveal hands over (or straight away on a reload): the sidebar logo assembles. */
  play: boolean;
  onReplay: () => void;
};

/** REN Insights: sidebar, glass top bar, ⌘K search and the page for the current address. */
export default function Portal({ route, play, onReplay }: Props) {
  const area = findArea(route.area);
  const tab = area ? area.tabs.find(t => t.id === route.tab) ?? area.tabs[0] : undefined;
  const [menuOpen, setMenuOpen] = useState(false);
  const [searchOpen, setSearchOpen] = useState(false);
  const [shownPage, setShownPage] = useState('');
  const page = area ? `${area.id}/${tab?.id}` : 'home';

  // A new page closes the phone drawer (adjusted during render rather than in an effect).
  if (page !== shownPage) {
    setShownPage(page);
    if (menuOpen) setMenuOpen(false);
  }

  // Unknown areas go home; unknown tabs go to the area's first view.
  useEffect(() => {
    if (route.area && !area) navigate(portalHref(), true);
    else if (area && route.tab && tab && route.tab !== tab.id) navigate(portalHref(area.id, tab.id), true);
  }, [route.area, route.tab, area, tab]);

  useEffect(() => {
    window.scrollTo({ top: 0, behavior: 'instant' });
    document.title = area && tab ? `${portal.brand} · ${area.short} · ${tab.label}` : `${portal.brand} · ${portal.home}`;
  }, [area, tab]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); setSearchOpen(o => !o); }
    };
    addEventListener('keydown', onKey);
    return () => removeEventListener('keydown', onKey);
  }, []);

  // CoWork's question set follows the page: «cockpit/hoje», «alertas/abertos», or «inicio» everywhere else.
  const coworkKey = area && tab ? `${area.id}/${tab.id}` : 'inicio';
  const pageLabel = area && tab ? `${area.short} · ${tab.label}` : portal.home;

  return (
    <PortalProviders>
      <div className={`portal${menuOpen ? ' is-menu-open' : ''}`}>
        <Sidebar activeArea={area?.id} play={play} onReplay={onReplay} />
        {menuOpen && <button type="button" className="p-backdrop" aria-label={portal.closeMenu} onClick={() => setMenuOpen(false)} />}
        <div className="p-main">
          <Topbar area={area} tab={tab} menuOpen={menuOpen} onMenu={() => setMenuOpen(o => !o)} onSearch={() => setSearchOpen(true)} />
          <main className="p-content">
            <motion.div
              key={area?.id ?? 'home'}
              initial={{ opacity: 0, y: 14, filter: 'blur(6px)' }}
              animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
              transition={{ duration: 0.45, ease: EASE }}
            >
              {area && tab ? <AreaPage area={area} tab={tab} /> : <Home />}
            </motion.div>
          </main>
        </div>
        <Search open={searchOpen} onClose={() => setSearchOpen(false)} />
        <CoworkPanel routeKey={coworkKey} pageLabel={pageLabel} />
      </div>
    </PortalProviders>
  );
}
