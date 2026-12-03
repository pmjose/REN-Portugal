import { useEffect, useState } from 'react';
import { motion, useScroll, useSpring } from 'framer-motion';
import { Moon, Sun } from 'lucide-react';
import RenLogo from './ui/RenLogo';
import { nav } from './content';
import { EASE } from '../lib/ease';
import type { Theme } from '../lib/theme';

type Props = { play: boolean; theme: Theme; onTheme: () => void };

/** Floating glass bar: the REN logo assembles when the page opens; a lime-to-sky line tracks reading progress. */
export default function Nav({ play, theme, onTheme }: Props) {
  const { scrollYProgress } = useScroll();
  const progress = useSpring(scrollYProgress, { stiffness: 140, damping: 30, mass: 0.3 });
  const [current, setCurrent] = useState('');
  const [scrolled, setScrolled] = useState(false);

  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 24);
    onScroll();
    addEventListener('scroll', onScroll, { passive: true });
    const io = new IntersectionObserver(
      entries => entries.forEach(e => { if (e.isIntersecting) setCurrent(e.target.id); }),
      { rootMargin: '-45% 0px -50% 0px' },
    );
    nav.links.forEach(l => { const el = document.getElementById(l.id); if (el) io.observe(el); });
    return () => { removeEventListener('scroll', onScroll); io.disconnect(); };
  }, []);

  return (
    <motion.header
      className={`nav${scrolled ? ' is-scrolled' : ''}`}
      initial={{ opacity: 0, y: -18 }}
      animate={play ? { opacity: 1, y: 0 } : undefined}
      transition={{ duration: 0.9, ease: EASE }}
    >
      <div className="nav-bar glass">
        <a className="nav-logo" href="#topo" aria-label={nav.home}>
          <RenLogo white={theme === 'dark'} play={play} height={24} />
        </a>
        <nav className="nav-links" aria-label="Secções">
          {nav.links.map(l => (
            <a key={l.id} href={`#${l.id}`} className={current === l.id ? 'is-current' : undefined}>{l.label}</a>
          ))}
        </nav>
        <button className="nav-theme" type="button" onClick={onTheme} aria-label={theme === 'dark' ? nav.toLight : nav.toDark} title={theme === 'dark' ? nav.toLight : nav.toDark}>
          <motion.span key={theme} initial={{ rotate: -90, opacity: 0, scale: 0.6 }} animate={{ rotate: 0, opacity: 1, scale: 1 }} transition={{ duration: 0.4, ease: EASE }} style={{ display: 'grid' }}>
            {theme === 'dark' ? <Sun size={17} /> : <Moon size={17} />}
          </motion.span>
        </button>
        <motion.span className="nav-progress" style={{ scaleX: progress }} aria-hidden />
      </div>
    </motion.header>
  );
}
