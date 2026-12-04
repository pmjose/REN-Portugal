import { ChevronRight, Menu, Moon, Search as SearchIcon, Sun, X } from 'lucide-react';
import { portal, type AreaInGroup, type Tab } from './menu';
import { portalHref } from '../lib/route';
import { useTheme } from '../lib/theme';

const isMac = typeof navigator !== 'undefined' && /Mac|iPhone|iPad/.test(navigator.platform || navigator.userAgent);

type Props = { area?: AreaInGroup; tab?: Tab; menuOpen: boolean; onMenu: () => void; onSearch: () => void };

/** Glass top bar: breadcrumbs, search (⌘K), the data platform chip and the theme toggle. */
export default function Topbar({ area, tab, menuOpen, onMenu, onSearch }: Props) {
  const { theme, toggle } = useTheme();
  return (
    <header className="p-top">
      <button type="button" className="p-icon-btn p-burger" onClick={onMenu} aria-label={menuOpen ? portal.closeMenu : portal.openMenu} aria-expanded={menuOpen}>
        {menuOpen ? <X size={19} /> : <Menu size={19} />}
      </button>

      <nav className="p-crumbs" aria-label={portal.crumbsLabel}>
        <a href={portalHref()} className="p-crumb-root">{portal.brand}</a>
        <ChevronRight size={14} className="p-crumb-root" aria-hidden />
        {area ? (
          <>
            <span className="p-crumb-group">{area.group.label}</span>
            <ChevronRight size={14} className="p-crumb-group" aria-hidden />
            <a href={portalHref(area.id)} className="p-crumb-area">{area.short}</a>
            {tab && (
              <>
                <ChevronRight size={14} className="p-crumb-area" aria-hidden />
                <span className="is-here" aria-current="page">{tab.label}</span>
              </>
            )}
          </>
        ) : (
          <span className="is-here" aria-current="page">{portal.home}</span>
        )}
      </nav>

      <button type="button" className="p-search-btn" onClick={onSearch} aria-label={portal.searchHint}>
        <SearchIcon size={16} aria-hidden />
        <span className="p-search-label">{portal.searchHint}</span>
        <kbd>{isMac ? '⌘K' : 'Ctrl K'}</kbd>
      </button>
      <span className="p-data-chip"><img src="brand/snowflake-mark.svg" alt="" width={14} height={14} />{portal.dataChip}</span>
      <button type="button" className="p-icon-btn" onClick={toggle} aria-label={theme === 'dark' ? portal.toLight : portal.toDark} title={theme === 'dark' ? portal.toLight : portal.toDark}>
        {theme === 'dark' ? <Sun size={17} /> : <Moon size={17} />}
      </button>
    </header>
  );
}
