import { Suspense, lazy, useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react';
import Gate from './gate/Gate';
import Reveal from './reveal/Reveal';
import ThemeProvider from './lib/ThemeProvider';
import type { FlowField } from './gate/FlowField';
import { isUnlocked, lock, unlock } from './lib/access';
import { useRoute } from './lib/route';

// The story page and the portal are their own chunks: the gate loads fast, and nothing behind it is on screen
// before the code.
const loadSite = () => import('./site/Site');
const loadPortal = () => import('./portal/Portal');
const Site = lazy(loadSite);
const Portal = lazy(loadPortal);

type Phase = 'gate' | 'reveal' | 'site';

/** Tab icon, and the title for the gate and the story page. The portal titles its own pages. */
function setHead(unlocked: boolean, story: boolean) {
  const icon = document.querySelector<HTMLLinkElement>('link[rel="icon"]');
  if (icon) icon.href = unlocked ? './brand/ren-mark.svg' : './favicon-gate.svg';
  if (!unlocked) document.title = 'Acesso restrito · 2026';
  else if (story) document.title = 'REN × Snowflake · A rede de todas as redes, agora também a dos dados';
}

export default function App() {
  const [phase, setPhase] = useState<Phase>(() => (isUnlocked() ? 'site' : 'gate'));
  const [play, setPlay] = useState(() => phase === 'site');
  const engine = useRef<FlowField | null>(null);
  const host = useRef<HTMLDivElement>(null);
  const route = useRoute();

  // Fetch both chunks while the visitor reads the teaser, so neither the reveal nor the first click on
  // «Portal» waits for the network.
  useEffect(() => {
    const id = setTimeout(() => { void loadSite(); void loadPortal(); }, 1200);
    return () => clearTimeout(id);
  }, []);

  useEffect(() => { setHead(phase !== 'gate', route.view === 'story'); }, [phase, route.view]);

  // Before paint: hide the page behind a zero-area clip for the reveal, and keep the gate from scrolling.
  useLayoutEffect(() => {
    if (phase === 'reveal' && host.current) host.current.style.clipPath = 'polygon(0px 0px, 0px 0px, 0px 0px)';
    document.documentElement.dataset.phase = phase === 'site' ? 'site' : 'gate';
    document.body.style.overflow = phase === 'site' ? '' : 'hidden';
  }, [phase]);

  const submit = useCallback((code: string) => {
    if (!unlock(code)) return false;
    window.scrollTo(0, 0);
    setPhase('reveal');
    return true;
  }, []);

  const relock = useCallback(() => {
    lock();
    setPlay(false);
    window.scrollTo({ top: 0, behavior: 'instant' });
    setPhase('gate');
  }, []);

  const startIntro = useCallback(() => setPlay(true), []);
  const finish = useCallback(() => setPhase('site'), []);
  const paint = useCallback((clip: string, opacity = 1) => {
    const el = host.current;
    if (!el) return;
    el.style.clipPath = clip;
    el.style.opacity = opacity >= 1 ? '' : String(opacity);
  }, []);

  return (
    <>
      {phase !== 'site' && <Gate leaving={phase === 'reveal'} onSubmit={submit} engineRef={engine} />}
      {phase !== 'gate' && (
        <div ref={host} className="site-host" aria-hidden={phase === 'reveal' || undefined}>
          <ThemeProvider>
            <Suspense fallback={null}>
              {route.view === 'portal' ? <Portal route={route} play={play} onReplay={relock} /> : <Site play={play} onReplay={relock} />}
            </Suspense>
          </ThemeProvider>
        </div>
      )}
      {phase === 'reveal' && <Reveal engine={engine} paint={paint} onIntro={startIntro} onDone={finish} />}
    </>
  );
}
