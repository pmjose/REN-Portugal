import { useLayoutEffect, useRef, useState } from 'react';
import { motion } from 'framer-motion';
import { SectionHead, InView } from '../ui/motion';
import { platform } from '../content';
import { EASE } from '../../lib/ease';

type Link = { d: string; kind: 'in' | 'out' };

/**
 * Sources flow into the Snowflake core and out to results. The curved links are measured from the laid-out chips,
 * so they stay attached at any width; below 980 px the columns stack and the links are hidden.
 */
export default function Platform() {
  const wrap = useRef<HTMLDivElement>(null);
  const core = useRef<HTMLDivElement>(null);
  const [links, setLinks] = useState<Link[]>([]);
  const [size, setSize] = useState({ w: 0, h: 0 });

  useLayoutEffect(() => {
    const el = wrap.current, c = core.current;
    if (!el || !c) return;
    // Layout offsets, not bounding boxes: the chips' entrance transforms must not bend the links.
    const offsetIn = (n: HTMLElement) => {
      let x = 0, y = 0;
      let cur: HTMLElement | null = n;
      while (cur && cur !== el) { x += cur.offsetLeft; y += cur.offsetTop; cur = cur.offsetParent as HTMLElement | null; }
      return { l: x, r: x + n.offsetWidth, t: y, b: y + n.offsetHeight, y: y + n.offsetHeight / 2 };
    };
    const measure = () => {
      if (window.innerWidth < 980) { setLinks([]); return; }
      const k = offsetIn(c);
      const top = k.t + 70, bottom = k.b - 40;
      const fan = (i: number, n: number) => top + ((i + 0.5) / n) * (bottom - top);
      const ins = [...el.querySelectorAll<HTMLElement>('[data-src]')].map(offsetIn);
      const outs = [...el.querySelectorAll<HTMLElement>('[data-out]')].map(offsetIn);
      const next: Link[] = [];
      ins.forEach((s, i) => {
        const y2 = fan(i, ins.length), mx = (s.r + k.l) / 2;
        next.push({ kind: 'in', d: `M${s.r + 6},${s.y} C${mx},${s.y} ${mx},${y2} ${k.l - 2},${y2}` });
      });
      outs.forEach((o, i) => {
        const y1 = fan(i, outs.length), mx = (k.r + o.l) / 2;
        next.push({ kind: 'out', d: `M${k.r + 2},${y1} C${mx},${y1} ${mx},${o.y} ${o.l - 6},${o.y}` });
      });
      setSize({ w: el.offsetWidth, h: el.offsetHeight });
      setLinks(next);
    };
    measure();
    void document.fonts?.ready.then(measure);
    const ro = new ResizeObserver(measure);
    ro.observe(el);
    return () => ro.disconnect();
  }, []);

  return (
    <section className="section platform" id="plataforma">
      <div className="container">
        <SectionHead eyebrow={platform.eyebrow} title={platform.title} lead={platform.lead} />

        <div className="flow" ref={wrap}>
          {links.length > 0 && (
            <svg className="flow-links" width={size.w} height={size.h} viewBox={`0 0 ${size.w} ${size.h}`} aria-hidden>
              <defs>
                <linearGradient id="flow-in" x1="0" x2="1"><stop offset="0" stopColor="#B7D43D" stopOpacity="0.2" /><stop offset="1" stopColor="#B7D43D" /></linearGradient>
                <linearGradient id="flow-out" x1="0" x2="1"><stop offset="0" stopColor="#63C5F0" /><stop offset="1" stopColor="#63C5F0" stopOpacity="0.25" /></linearGradient>
              </defs>
              {links.map((l, i) => (
                <g key={i}>
                  <motion.path d={l.d} className="flow-base" initial={{ pathLength: 0 }} whileInView={{ pathLength: 1 }} viewport={{ once: true, amount: 0.3 }} transition={{ duration: 1.2, delay: 0.2 + i * 0.05, ease: EASE }} />
                  <path d={l.d} className={`flow-dash is-${l.kind}`} stroke={`url(#flow-${l.kind})`} style={{ animationDelay: `${-i * 0.37}s` }} />
                </g>
              ))}
            </svg>
          )}

          <div className="flow-col">
            <div className="flow-col-title">{platform.sourcesTitle}</div>
            {platform.sources.map((s, i) => (
              <InView key={s} delay={i * 0.04} y={14}><div className="chip" data-src>{s}</div></InView>
            ))}
          </div>

          <InView className="flow-core-wrap" delay={0.1}>
            <div className="flow-core" ref={core}>
              <div className="flow-core-head">
                <img src="brand/snowflake-logo.svg" alt="Snowflake" className="flow-core-logo" />
                <div className="flow-core-title">{platform.coreTitle}</div>
                <div className="flow-core-note">{platform.coreNote}</div>
              </div>
              <ol className="flow-layers">
                {platform.layers.map((l, i) => (
                  <motion.li key={l.title} initial={{ opacity: 0, x: -10 }} whileInView={{ opacity: 1, x: 0 }} viewport={{ once: true, amount: 0.5 }} transition={{ duration: 0.7, delay: 0.3 + i * 0.09, ease: EASE }}>
                    <span className="flow-layer-n">{String(i + 1).padStart(2, '0')}</span>
                    <span className="flow-layer-title">{l.title}</span>
                    <span className="flow-layer-tech">{l.tech}</span>
                  </motion.li>
                ))}
              </ol>
            </div>
          </InView>

          <div className="flow-col is-out">
            <div className="flow-col-title">{platform.outcomesTitle}</div>
            {platform.outcomes.map((o, i) => (
              <InView key={o} delay={0.2 + i * 0.05} y={14}><div className="chip is-out" data-out>{o}</div></InView>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
