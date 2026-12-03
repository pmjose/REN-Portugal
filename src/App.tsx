import { Suspense, lazy, useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react';
import Gate from './gate/Gate';
import Reveal from './reveal/Reveal';
import type { FlowField } from './gate/FlowField';
import { isUnlocked, lock, unlock } from './lib/access';

// The page is its own chunk: the gate loads fast, and nothing about the page is on screen before the code.
const loadSite = () => import('./site/Site');
const Site = lazy(loadSite);

type Phase = 'gate' | 'reveal' | 'site';

/** Tab title and icon: neutral on the gate, REN once unlocked. */
function setHead(unlocked: boolean) {
  document.title = unlocked ? 'REN × Snowflake · A rede de todas as redes, agora também a dos dados' : 'Acesso restrito · 2026';
  const icon = document.querySelector<HTMLLinkElement>('link[rel="icon"]');
  if (icon) icon.href = unlocked ? './brand/ren-mark.svg' : './favicon-gate.svg';
}

export default function App() {
  const [phase, setPhase] = useState<Phase>(() => (isUnlocked() ? 'site' : 'gate'));
  const [play, setPlay] = useState(() => phase === 'site');
  const engine = useRef<FlowField | null>(null);
  const host = useRef<HTMLDivElement>(null);

  // Fetch the page's chunk while the visitor reads the teaser, so the reveal never waits for the network.
  useEffect(() => {
    if (phase !== 'gate') return;
    const id = setTimeout(() => { void loadSite(); }, 1200);
    return () => clearTimeout(id);
  }, [phase]);

  useEffect(() => { setHead(phase !== 'gate'); }, [phase]);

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
          <Suspense fallback={null}>
            <Site play={play} onReplay={relock} />
          </Suspense>
        </div>
      )}
      {phase === 'reveal' && <Reveal engine={engine} paint={paint} onIntro={startIntro} onDone={finish} />}
    </>
  );
}
