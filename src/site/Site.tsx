import { useEffect, useState } from 'react';
import Nav from './Nav';
import Hero from './sections/Hero';
import Numbers from './sections/Numbers';
import Platform from './sections/Platform';
import Benefits from './sections/Benefits';
import CoWork from './sections/CoWork';
import Roadmap from './sections/Roadmap';
import Why from './sections/Why';
import Closing from './sections/Closing';
import { closing } from './content';
import RenLogo from './ui/RenLogo';
import { applyTheme, initialTheme, type Theme } from '../lib/theme';
import './site.css';
import './sections.css';

type Props = {
  /** True when the page's own opening should play (after the reveal, or straight away on a reload). */
  play: boolean;
  /** Locks the page and plays the gate again. */
  onReplay: () => void;
};

export default function Site({ play, onReplay }: Props) {
  const [theme, setTheme] = useState<Theme>(initialTheme);
  useEffect(() => { applyTheme(theme); }, [theme]);

  return (
    <div className="site">
      <Nav play={play} theme={theme} onTheme={() => setTheme(t => (t === 'dark' ? 'light' : 'dark'))} />
      <main>
        <Hero play={play} />
        <Numbers />
        <Platform />
        <Benefits />
        <CoWork />
        <Roadmap />
        <Why />
        <Closing />
      </main>
      <footer className="footer">
        <div className="container footer-inner">
          <div className="footer-logos">
            <RenLogo white={theme === 'dark'} height={26} />
            <span className="footer-x" aria-hidden>×</span>
            <img src="brand/snowflake-logo.svg" alt="Snowflake" className="footer-sf" />
          </div>
          <div className="footer-text">
            <p>{closing.prepared}</p>
            <p>{closing.sources} {closing.marks}</p>
          </div>
          <button type="button" className="footer-replay" onClick={onReplay}>{closing.replay}</button>
        </div>
      </footer>
    </div>
  );
}
