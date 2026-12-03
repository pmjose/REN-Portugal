import { useEffect, useRef, useState, type FormEvent, type RefObject } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { ArrowRight, Check, KeyRound } from 'lucide-react';
import { FlowField } from './FlowField';
import { gate as G } from './copy';
import { EASE, prefersReducedMotion } from '../lib/ease';
import './gate.css';

type Props = {
  /** True once the code is accepted: the text leaves and the particles take over. */
  leaving: boolean;
  /** Returns whether the code unlocked the page. */
  onSubmit: (code: string) => boolean;
  /** Receives the particle engine, so the reveal can drive the morph and the burst. */
  engineRef: RefObject<FlowField | null>;
};

export default function Gate({ leaving, onSubmit, engineRef }: Props) {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const inputRef = useRef<HTMLInputElement>(null);
  const [code, setCode] = useState('');
  const [error, setError] = useState(false);
  const [shake, setShake] = useState(0);
  const [ok, setOk] = useState(false);
  const [line, setLine] = useState(0);
  const total = G.lines.length + 1;

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    let engine: FlowField;
    try { engine = new FlowField(canvas, prefersReducedMotion()); } catch { return; }
    engineRef.current = engine;
    engine.start();
    return () => {
      engine.destroy();
      if (engineRef.current === engine) engineRef.current = null;
    };
  }, [engineRef]);

  // The teaser lines take turns; the last one, with the highlighted word, stays a little longer.
  useEffect(() => {
    if (leaving) return;
    const id = setTimeout(() => setLine(l => (l + 1) % total), line === total - 1 ? 5200 : 3400);
    return () => clearTimeout(id);
  }, [line, total, leaving]);

  // With a mouse and keyboard, the field takes focus once it appears, so the code can simply be typed.
  // Not on touch screens, where focus would pop up the keyboard over the opening.
  useEffect(() => {
    if (!matchMedia('(pointer: fine)').matches) return;
    const id = setTimeout(() => inputRef.current?.focus({ preventScroll: true }), 1300);
    return () => clearTimeout(id);
  }, []);

  const submit = (e: FormEvent) => {
    e.preventDefault();
    if (ok) return;
    if (onSubmit(code)) {
      setOk(true);
      setError(false);
      inputRef.current?.blur();
    } else {
      setError(true);
      setShake(s => s + 1);
    }
  };

  return (
    <div className="gate" aria-hidden={leaving || undefined}>
      <div className="gate-bg" />
      <canvas ref={canvasRef} className="gate-canvas" aria-hidden />
      <div className="gate-vignette" />
      <div className="gate-grain" />

      <motion.main
        className="gate-stage"
        initial={{ opacity: 0 }}
        animate={leaving ? { opacity: 0, y: -14, filter: 'blur(10px)' } : { opacity: 1, y: 0, filter: 'blur(0px)' }}
        transition={{ duration: leaving ? 0.55 : 1.4, delay: leaving ? 0.2 : 0, ease: EASE }}
      >
        <motion.div
          className="gate-badge"
          initial={{ opacity: 0, letterSpacing: '0.6em' }}
          animate={{ opacity: 1, letterSpacing: '0.32em' }}
          transition={{ duration: 2.4, ease: EASE }}
        >
          {G.badge}
        </motion.div>

        <div className="gate-headline-wrap">
          <AnimatePresence mode="wait">
            <motion.h1
              key={line}
              className="gate-headline"
              initial={{ opacity: 0, y: 24, filter: 'blur(14px)' }}
              animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
              exit={{ opacity: 0, y: -20, filter: 'blur(14px)' }}
              transition={{ duration: 0.9, ease: EASE }}
            >
              {line < G.lines.length
                ? G.lines[line]
                : <>{G.last[0]}<span className="gate-shine">{G.last[1]}</span>{G.last[2]}</>}
            </motion.h1>
          </AnimatePresence>
        </div>

        <motion.p className="gate-sub" initial={{ opacity: 0 }} animate={{ opacity: 1 }} transition={{ delay: 0.9, duration: 1.4 }}>
          {G.sub}
        </motion.p>

        <motion.form
          className="gate-form"
          onSubmit={submit}
          initial={{ opacity: 0, y: 16 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 1.1, duration: 0.9, ease: EASE }}
        >
          <motion.div
            key={shake}
            className={`gate-pill${error ? ' is-error' : ''}${ok ? ' is-ok' : ''}`}
            animate={shake ? { x: [0, -12, 11, -8, 6, -3, 0] } : undefined}
            transition={{ duration: 0.5 }}
          >
            <KeyRound size={17} className="gate-pill-icon" aria-hidden />
            <input
              ref={inputRef}
              className="gate-input"
              type="password"
              autoComplete="off"
              autoCapitalize="off"
              spellCheck={false}
              placeholder={G.placeholder}
              aria-label={G.placeholder}
              value={code}
              disabled={ok}
              onChange={e => { setCode(e.target.value); if (error) setError(false); }}
            />
            <button className="gate-btn" type="submit" aria-label={G.enter} disabled={ok}>
              <AnimatePresence mode="wait" initial={false}>
                <motion.span
                  key={ok ? 'ok' : 'go'}
                  initial={{ opacity: 0, scale: 0.6, rotate: ok ? -30 : 0 }}
                  animate={{ opacity: 1, scale: 1, rotate: 0 }}
                  exit={{ opacity: 0, scale: 0.6 }}
                  transition={{ duration: 0.28, ease: EASE }}
                  style={{ display: 'grid' }}
                >
                  {ok ? <Check size={19} strokeWidth={2.6} /> : <ArrowRight size={18} strokeWidth={2.2} />}
                </motion.span>
              </AnimatePresence>
            </button>
          </motion.div>
        </motion.form>
        <div className={`gate-msg${error ? ' is-error' : ''}`} role="status" aria-live="polite">
          {error ? G.wrong : ok ? G.ok : ''}
        </div>
      </motion.main>

      <motion.div
        className="gate-foot"
        initial={{ opacity: 0 }}
        animate={{ opacity: leaving ? 0 : 1 }}
        transition={{ delay: leaving ? 0 : 1.8, duration: 1.2 }}
      >
        {G.foot}
      </motion.div>
    </div>
  );
}
