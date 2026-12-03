import { useEffect, useMemo, useRef, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { GEO } from './portugal-geo';
import { hero } from '../content';
import { EASE, prefersReducedMotion } from '../../lib/ease';

type Edge = { a: string; b: string; ax: number; ay: number; bx: number; by: number; len: number; kind: 0 | 1 };
type Pulse = { e: number; t: number; v: number; fwd: boolean };

const KEY_NODES = new Set(hero.callouts.map(c => c.node));
const LABELS: [string, string, number, number][] = [['porto', 'Porto', -46, 4], ['lisboa', 'Lisboa', -50, 4], ['faro', 'Faro', 10, 16], ['coimbra', 'Coimbra', 12, 4]];

/** Gas links run beside the power links, a few units apart, so both stay visible where they share a corridor. */
function buildEdges(): Edge[] {
  const out: Edge[] = [];
  const add = (pairs: [string, string][], kind: 0 | 1) => {
    for (const [a, b] of pairs) {
      const [ax0, ay0] = GEO.nodes[a], [bx0, by0] = GEO.nodes[b];
      const dx = bx0 - ax0, dy = by0 - ay0, len = Math.hypot(dx, dy) || 1;
      const off = kind === 1 ? 3.5 : 0;
      const ox = (-dy / len) * off, oy = (dx / len) * off;
      out.push({ a, b, ax: ax0 + ox, ay: ay0 + oy, bx: bx0 + ox, by: by0 + oy, len, kind });
    }
  };
  add(GEO.power, 0);
  add(GEO.gas, 1);
  return out;
}

export default function PortugalMap({ play }: { play: boolean }) {
  const edges = useMemo(() => buildEdges(), []);
  const wrap = useRef<HTMLDivElement>(null);
  const canvas = useRef<HTMLCanvasElement>(null);
  const [active, setActive] = useState(0);
  const [visible, setVisible] = useState(true);
  const callout = hero.callouts[active];
  const activeNode = GEO.nodes[callout.node];

  // Pause everything while the map is off screen.
  useEffect(() => {
    const el = wrap.current;
    if (!el) return;
    const io = new IntersectionObserver(([e]) => setVisible(e.isIntersecting), { threshold: 0.05 });
    io.observe(el);
    return () => io.disconnect();
  }, []);

  useEffect(() => {
    if (!play || !visible) return;
    const id = setInterval(() => setActive(i => (i + 1) % hero.callouts.length), 4600);
    return () => clearInterval(id);
  }, [play, visible]);

  // Pulses travel the network continuously: at the end of a link each one takes another link of the same kind.
  useEffect(() => {
    const cv = canvas.current, el = wrap.current;
    if (!cv || !el || !play || !visible) return;
    const ctx = cv.getContext('2d');
    if (!ctx) return;
    const reduce = prefersReducedMotion();
    const byNode = new Map<string, number[]>();
    edges.forEach((e, i) => {
      for (const n of [e.a, e.b]) {
        const key = `${n}|${e.kind}`;
        byNode.set(key, [...(byNode.get(key) ?? []), i]);
      }
    });
    const pulses: Pulse[] = [];
    const spawn = (kind: 0 | 1): Pulse => {
      const pool = edges.map((e, i) => (e.kind === kind ? i : -1)).filter(i => i >= 0);
      return { e: pool[(Math.random() * pool.length) | 0], t: Math.random(), v: 55 + Math.random() * 55, fwd: Math.random() < 0.5 };
    };
    for (let i = 0; i < (reduce ? 10 : 26); i++) pulses.push(spawn(0));
    for (let i = 0; i < (reduce ? 6 : 16); i++) pulses.push(spawn(1));

    let dpr = 1, scale = 1;
    const resize = () => {
      dpr = Math.min(window.devicePixelRatio || 1, 2);
      const r = el.getBoundingClientRect();
      cv.width = Math.max(1, Math.round(r.width * dpr));
      cv.height = Math.max(1, Math.round(r.height * dpr));
      scale = (r.width / GEO.w) * dpr;
    };
    resize();
    const ro = new ResizeObserver(resize);
    ro.observe(el);

    let raf = 0, last = performance.now();
    const loop = (now: number) => {
      const dt = Math.min(0.05, (now - last) / 1000) * (reduce ? 0.4 : 1);
      last = now;
      const dark = document.documentElement.dataset.theme === 'dark';
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.clearRect(0, 0, cv.width, cv.height);
      ctx.setTransform(scale, 0, 0, scale, 0, 0);
      ctx.globalCompositeOperation = dark ? 'lighter' : 'source-over';
      for (const p of pulses) {
        const e = edges[p.e];
        p.t += (p.v / e.len) * dt;
        if (p.t >= 1) {
          const end = p.fwd ? e.b : e.a;
          const options = (byNode.get(`${end}|${e.kind}`) ?? []).filter(i => i !== p.e);
          const next = options.length ? options[(Math.random() * options.length) | 0] : p.e;
          p.e = next;
          p.fwd = edges[next].a === end;
          p.t = 0;
          continue;
        }
        const u = p.fwd ? p.t : 1 - p.t;
        const x = e.ax + (e.bx - e.ax) * u, y = e.ay + (e.by - e.ay) * u;
        const tail = Math.min(1, 22 / e.len) * (p.fwd ? 1 : -1);
        const tu = Math.max(0, Math.min(1, u - tail));
        const tx = e.ax + (e.bx - e.ax) * tu, ty = e.ay + (e.by - e.ay) * tu;
        const rgb = e.kind === 0 ? (dark ? '183,212,61' : '120,160,25') : (dark ? '99,197,240' : '22,140,205');
        const g = ctx.createLinearGradient(tx, ty, x, y);
        g.addColorStop(0, `rgba(${rgb},0)`);
        g.addColorStop(1, `rgba(${rgb},0.95)`);
        ctx.strokeStyle = g;
        ctx.lineWidth = 2.2;
        ctx.lineCap = 'round';
        ctx.beginPath(); ctx.moveTo(tx, ty); ctx.lineTo(x, y); ctx.stroke();
        ctx.fillStyle = `rgba(${rgb},0.16)`;
        ctx.beginPath(); ctx.arc(x, y, 7, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = dark ? '#FFFFFF' : `rgba(${rgb},1)`;
        ctx.beginPath(); ctx.arc(x, y, 2.1, 0, Math.PI * 2); ctx.fill();
      }
      raf = requestAnimationFrame(loop);
    };
    raf = requestAnimationFrame(loop);
    return () => { cancelAnimationFrame(raf); ro.disconnect(); };
  }, [edges, play, visible]);

  return (
    <div className="map" role="img" aria-label={hero.mapLabel}>
      <div className="map-stage" ref={wrap}>
        <svg className="map-svg" viewBox={`0 0 ${GEO.w} ${GEO.h}`} aria-hidden>
          <defs>
            <linearGradient id="pt-fill" x1="0" y1="0" x2="1" y2="1">
              <stop offset="0" stopColor="var(--map-fill-a)" />
              <stop offset="1" stopColor="var(--map-fill-b)" />
            </linearGradient>
            <linearGradient id="pt-stroke" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0" stopColor="#B7D43D" />
              <stop offset="1" stopColor="#63C5F0" />
            </linearGradient>
            {/* Spain is context only: it fades out away from the border, so the map's clipped edges never show. */}
            <radialGradient id="es-fade" cx="0.42" cy="0.5" r="0.62">
              <stop offset="0.45" stopColor="#fff" stopOpacity="1" />
              <stop offset="1" stopColor="#fff" stopOpacity="0" />
            </radialGradient>
            <mask id="es-mask"><rect width={GEO.w} height={GEO.h} fill="url(#es-fade)" /></mask>
          </defs>
          <motion.path d={GEO.spain} className="map-spain" mask="url(#es-mask)" initial={{ opacity: 0 }} animate={play ? { opacity: 1 } : undefined} transition={{ duration: 1.4, delay: 0.2 }} />
          <motion.path d={GEO.portugal} fill="url(#pt-fill)" initial={{ opacity: 0 }} animate={play ? { opacity: 1 } : undefined} transition={{ duration: 1.2, delay: 0.6 }} />
          <motion.path
            d={GEO.portugal}
            fill="none"
            stroke="url(#pt-stroke)"
            strokeWidth={1.8}
            strokeLinejoin="round"
            initial={{ pathLength: 0, opacity: 0 }}
            animate={play ? { pathLength: 1, opacity: 1 } : undefined}
            transition={{ duration: 2, ease: EASE }}
          />
          {edges.map((e, i) => (
            <motion.line
              key={i}
              x1={e.ax} y1={e.ay} x2={e.bx} y2={e.by}
              className={e.kind === 0 ? 'map-power' : 'map-gas'}
              initial={{ opacity: 0 }}
              animate={play ? { opacity: 1 } : undefined}
              transition={{ duration: 0.6, delay: 0.9 + (i % 14) * 0.05 }}
            />
          ))}
          {Object.entries(GEO.nodes).map(([id, [x, y]], i) => {
            const key = KEY_NODES.has(id);
            const border = id.startsWith('x');
            return (
              <motion.circle
                key={id}
                cx={x} cy={y} r={key ? 5 : border ? 2.6 : 3.4}
                className={`map-node${key ? ' is-key' : ''}${border ? ' is-border' : ''}`}
                initial={{ opacity: 0, scale: 0 }}
                animate={play ? { opacity: 1, scale: 1 } : undefined}
                transition={{ duration: 0.5, delay: 1.1 + i * 0.025, ease: EASE }}
              />
            );
          })}
          {LABELS.map(([id, label, dx, dy]) => (
            <motion.text key={id} x={GEO.nodes[id][0] + dx} y={GEO.nodes[id][1] + dy} className="map-label"
              initial={{ opacity: 0 }} animate={play ? { opacity: 1 } : undefined} transition={{ delay: 1.6, duration: 0.8 }}>
              {label}
            </motion.text>
          ))}
          {play && (
            <g key={callout.node}>
              <circle cx={activeNode[0]} cy={activeNode[1]} r={9} className="map-ring" />
              <circle cx={activeNode[0]} cy={activeNode[1]} r={9} className="map-ring is-late" />
            </g>
          )}
        </svg>
        <canvas ref={canvas} className="map-canvas" aria-hidden />

        <AnimatePresence mode="wait">
          {play && (
            <motion.div
              key={callout.node}
              className="map-tag glass"
              style={{ left: `${(activeNode[0] / GEO.w) * 100}%`, top: `${(activeNode[1] / GEO.h) * 100}%` }}
              initial={{ opacity: 0, scale: 0.9, x: 16 }}
              animate={{ opacity: 1, scale: 1, x: 18 }}
              exit={{ opacity: 0, scale: 0.94 }}
              transition={{ duration: 0.5, ease: EASE }}
            >
              {callout.title}
            </motion.div>
          )}
        </AnimatePresence>
      </div>

      <motion.div className="map-card glass" initial={{ opacity: 0, y: 20 }} animate={play ? { opacity: 1, y: 0 } : undefined} transition={{ delay: 1.5, duration: 0.9, ease: EASE }}>
        <AnimatePresence mode="wait">
          <motion.div key={callout.node} initial={{ opacity: 0, y: 8, filter: 'blur(6px)' }} animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }} exit={{ opacity: 0, y: -6, filter: 'blur(6px)' }} transition={{ duration: 0.45, ease: EASE }}>
            <div className="map-card-kicker">{callout.kicker}</div>
            <div className="map-card-title">{callout.title}</div>
            <p className="map-card-text">{callout.text}</p>
          </motion.div>
        </AnimatePresence>
        <div className="map-card-dots" aria-hidden>
          {hero.callouts.map((c, i) => <span key={c.node} className={i === active ? 'is-on' : undefined} />)}
        </div>
      </motion.div>

      <motion.div className="map-legend" initial={{ opacity: 0 }} animate={play ? { opacity: 1 } : undefined} transition={{ delay: 1.8, duration: 0.8 }}>
        <span><i className="dot is-power" />{hero.legend.power}</span>
        <span><i className="dot is-gas" />{hero.legend.gas}</span>
        <em>{hero.mapCaption}</em>
      </motion.div>
    </div>
  );
}
