import { useEffect, useRef } from 'react';
import { animate, useInView } from 'framer-motion';
import { prefersReducedMotion } from '../../lib/ease';
import { formatPt } from '../../lib/format';

/** Counts up from zero the first time it scrolls into view. Years are shown as they are. */
export default function Counter({ value, decimals = 0, year = false }: { value: number; decimals?: number; year?: boolean }) {
  const ref = useRef<HTMLSpanElement>(null);
  const inView = useInView(ref, { once: true, amount: 0.6 });

  useEffect(() => {
    const el = ref.current;
    if (!el || !inView || year) return;
    if (prefersReducedMotion()) { el.textContent = formatPt(value, decimals); return; }
    const controls = animate(0, value, {
      duration: 1.8,
      ease: [0.16, 1, 0.3, 1],
      onUpdate: v => { el.textContent = formatPt(v, decimals); },
    });
    return () => controls.stop();
  }, [inView, value, decimals, year]);

  return <span ref={ref}>{year ? String(value) : formatPt(0, decimals)}</span>;
}
