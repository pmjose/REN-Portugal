import { useEffect, useRef, useState } from 'react';
import { motion, useInView } from 'framer-motion';
import { ArrowRight, Check, Sparkles } from 'lucide-react';
import { lineageSteps, shareNodes, vizText } from '../content';
import { EASE } from '../../lib/ease';

// Small illustrative visuals for the benefit tiles. Shapes only: no real REN data.
const once = { once: true, amount: 0.5 } as const;

/** Day-ahead load: actual vs forecast with a confidence band. */
export function ForecastViz() {
  const W = 560, H = 150, n = 48;
  const load = (i: number) => {
    const h = (i / n) * 24;
    return 0.46 - 0.24 * Math.cos(((h - 2.5) / 24) * Math.PI * 2) + 0.2 * Math.exp(-Math.pow((h - 20.5) / 2, 2)) + 0.08 * Math.exp(-Math.pow((h - 11) / 2.2, 2)) - 0.06 * Math.exp(-Math.pow((h - 14) / 1.8, 2));
  };
  const pt = (i: number, v: number) => `${(i / (n - 1)) * W},${H - v * H}`;
  const real = Array.from({ length: 30 }, (_, i) => pt(i, load(i) + Math.sin(i * 1.7) * 0.012)).join(' ');
  const fc = Array.from({ length: n }, (_, i) => pt(i, load(i) + 0.006)).join(' ');
  const band = [
    ...Array.from({ length: n }, (_, i) => pt(i, load(i) + 0.03 + (i / n) * 0.05)),
    ...Array.from({ length: n }, (_, j) => { const i = n - 1 - j; return pt(i, load(i) - 0.03 - (i / n) * 0.05); }),
  ].join(' ');
  return (
    <div className="viz viz-forecast">
      <svg viewBox={`0 0 ${W} ${H + 22}`} aria-hidden>
        <defs>
          <linearGradient id="fc-line" x1="0" x2="1"><stop offset="0" stopColor="#B7D43D" /><stop offset="1" stopColor="#63C5F0" /></linearGradient>
          <linearGradient id="fc-band" x1="0" x2="1"><stop offset="0" stopColor="#B7D43D" stopOpacity="0.16" /><stop offset="1" stopColor="#63C5F0" stopOpacity="0.22" /></linearGradient>
        </defs>
        {[0.25, 0.5, 0.75].map(g => <line key={g} x1="0" x2={W} y1={H * g} y2={H * g} className="viz-grid" />)}
        <motion.polygon points={band} fill="url(#fc-band)" initial={{ opacity: 0 }} whileInView={{ opacity: 1 }} viewport={once} transition={{ duration: 1, delay: 0.6 }} />
        <motion.polyline points={fc} fill="none" stroke="url(#fc-line)" strokeWidth="3" strokeLinecap="round" strokeDasharray="1 0" initial={{ pathLength: 0 }} whileInView={{ pathLength: 1 }} viewport={once} transition={{ duration: 1.8, ease: EASE }} />
        <motion.polyline points={real} fill="none" className="viz-ink" strokeWidth="2.2" strokeLinecap="round" initial={{ pathLength: 0 }} whileInView={{ pathLength: 1 }} viewport={once} transition={{ duration: 1.4, ease: EASE, delay: 0.3 }} />
        <line x1={(29 / (n - 1)) * W} x2={(29 / (n - 1)) * W} y1="0" y2={H} className="viz-now" />
        {vizText.forecast.hours.map((t, i) => <text key={t} x={(i / 4) * W} y={H + 18} className="viz-axis" textAnchor={i === 0 ? 'start' : i === 4 ? 'end' : 'middle'}>{t}</text>)}
      </svg>
      <div className="viz-legend"><span><i className="viz-key is-ink" />{vizText.forecast.real}</span><span><i className="viz-key is-grad" />{vizText.forecast.fc}</span></div>
    </div>
  );
}

/** Transformer temperature with one anomaly flagged. */
export function AnomalyViz() {
  const W = 300, H = 90, n = 40;
  const v = (i: number) => (i === 31 ? 0.92 : i === 30 || i === 32 ? 0.62 : 0.38 + Math.sin(i * 0.55) * 0.08 + Math.sin(i * 1.9) * 0.04);
  const pts = Array.from({ length: n }, (_, i) => `${(i / (n - 1)) * W},${H - v(i) * H}`).join(' ');
  const ax = (31 / (n - 1)) * W, ay = H - v(31) * H;
  return (
    <div className="viz viz-anomaly">
      <svg viewBox={`-6 -10 ${W + 12} ${H + 16}`} aria-hidden>
        <rect x="-6" y={H - 0.72 * H} width={W + 12} height={0.36 * H} className="viz-normal" rx="6" />
        <motion.polyline points={pts} fill="none" className="viz-ink" strokeWidth="2" strokeLinejoin="round" initial={{ pathLength: 0 }} whileInView={{ pathLength: 1 }} viewport={once} transition={{ duration: 1.6, ease: EASE }} />
        <motion.g initial={{ opacity: 0, scale: 0.4 }} whileInView={{ opacity: 1, scale: 1 }} viewport={once} transition={{ delay: 1.3, duration: 0.5, ease: EASE }}>
          <circle cx={ax} cy={ay} r="11" className="viz-alert-halo" />
          <circle cx={ax} cy={ay} r="4.5" className="viz-alert" />
        </motion.g>
      </svg>
      <div className="viz-tag">{vizText.anomaly}</div>
    </div>
  );
}

/** H3-style hexagons along a line corridor, coloured by vegetation risk. */
export function HexViz() {
  const r = 13, w = Math.sqrt(3) * r;
  const cells: { x: number; y: number; risk: number }[] = [];
  for (let row = 0; row < 4; row++) for (let col = 0; col < 11; col++) {
    const x = col * w + (row % 2 ? w / 2 : 0) + r, y = row * r * 1.5 + r;
    const near = Math.abs(row - 1.5 - Math.sin(col * 0.6) * 0.8);
    const risk = near < 0.7 ? (col === 6 || col === 7 ? 3 : col % 4 === 1 ? 2 : 1) : 0;
    cells.push({ x, y, risk });
  }
  const hex = (x: number, y: number) => Array.from({ length: 6 }, (_, i) => {
    const a = (Math.PI / 3) * i + Math.PI / 6;
    return `${(x + (r - 1.2) * Math.cos(a)).toFixed(1)},${(y + (r - 1.2) * Math.sin(a)).toFixed(1)}`;
  }).join(' ');
  return (
    <div className="viz viz-hex">
      <svg viewBox={`0 0 ${11 * w + w / 2 + 2} ${4 * r * 1.5 + r}`} aria-hidden>
        {cells.map((c, i) => (
          <motion.polygon key={i} points={hex(c.x, c.y)} className={`hex is-r${c.risk}`}
            initial={{ opacity: 0 }} whileInView={{ opacity: 1 }} viewport={once} transition={{ duration: 0.4, delay: 0.2 + (i % 11) * 0.05 + Math.floor(i / 11) * 0.03 }} />
        ))}
      </svg>
      <div className="viz-legend is-small">
        {vizText.risk.map((r, i) => <span key={r}><i className={`viz-key is-r${i + 1}`} />{r}</span>)}
      </div>
    </div>
  );
}

/** Relative exposure of the network under each climate scenario (illustrative, no units). */
export function ScenarioViz() {
  return (
    <div className="viz viz-bars">
      <div className="viz-caption">{vizText.scenarios.caption}</div>
      {vizText.scenarios.items.map(([label, v], i) => (
        <div key={label} className="bar-row">
          <span className="bar-label">{label}</span>
          <span className="bar-track">
            <motion.span className={`bar-fill is-s${i}`} initial={{ scaleX: 0 }} whileInView={{ scaleX: v }} viewport={once} transition={{ duration: 1.2, delay: 0.2 + i * 0.12, ease: EASE }} />
          </span>
        </div>
      ))}
    </div>
  );
}

/** Natural gas, biomethane and hydrogen in the mix at each injection point (illustrative). */
export function BlendViz() {
  const { caption, parts, points } = vizText.blend;
  return (
    <div className="viz viz-blend">
      <div className="viz-caption">{caption}</div>
      {points.map(([label, mixes], i) => (
        <div key={label} className="bar-row">
          <span className="bar-label">{label}</span>
          <span className="blend-track">
            {mixes.map((m, j) => (
              <motion.span key={j} className={`blend-part is-p${j}`} style={{ flexGrow: m }} initial={{ opacity: 0 }} whileInView={{ opacity: 1 }} viewport={once} transition={{ duration: 0.6, delay: 0.2 + i * 0.1 + j * 0.15 }} />
            ))}
          </span>
        </div>
      ))}
      <div className="viz-legend is-small">
        {parts.map((p, j) => <span key={p}><i className={`viz-key is-p${j}`} />{p}</span>)}
      </div>
    </div>
  );
}

/** A CoWork prompt that types sample questions in turn, and a link down to the full example. */
export function AskViz() {
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { amount: 0.4 });
  const [text, setText] = useState('');
  const state = useRef({ prompt: 0, chars: 0, erasing: false });

  useEffect(() => {
    if (!inView) return;
    let id = 0;
    const tick = () => {
      const s = state.current, full = vizText.ask.prompts[s.prompt];
      if (!s.erasing) {
        s.chars = Math.min(full.length, s.chars + 1);
        setText(full.slice(0, s.chars));
        if (s.chars === full.length) { s.erasing = true; id = window.setTimeout(tick, 2200); return; }
        id = window.setTimeout(tick, 34);
      } else {
        s.chars = Math.max(0, s.chars - 3);
        setText(full.slice(0, s.chars));
        if (s.chars === 0) { s.erasing = false; s.prompt = (s.prompt + 1) % vizText.ask.prompts.length; id = window.setTimeout(tick, 380); return; }
        id = window.setTimeout(tick, 16);
      }
    };
    id = window.setTimeout(tick, 400);
    return () => clearTimeout(id);
  }, [inView]);

  return (
    <div className="viz viz-ask" ref={ref}>
      <div className="ask-box">
        <Sparkles size={16} className="ask-icon" aria-hidden />
        <span className="ask-text" aria-hidden>{text}<span className="ask-caret" /></span>
        <span className="sr-only">{vizText.ask.prompts[0]}</span>
      </div>
      <a className="ask-cta" href="#cowork">{vizText.ask.cta}<ArrowRight size={15} /></a>
    </div>
  );
}

/** REN at the centre, sharing live data with each party: no copies. */
export function ShareViz() {
  const W = 560, H = 190, cx = W / 2, cy = H / 2;
  const pos = shareNodes.map((_, i) => {
    const a = -Math.PI / 2 + (i / shareNodes.length) * Math.PI * 2;
    return { x: cx + Math.cos(a) * 226, y: cy + Math.sin(a) * 70 };
  });
  return (
    <div className="viz viz-share">
      <svg viewBox={`0 0 ${W} ${H}`} aria-hidden>
        {pos.map((p, i) => (
          <g key={i}>
            <motion.line x1={cx} y1={cy} x2={p.x} y2={p.y} className="share-line" initial={{ pathLength: 0 }} whileInView={{ pathLength: 1 }} viewport={once} transition={{ duration: 0.8, delay: 0.2 + i * 0.07, ease: EASE }} />
            <circle r="3.2" className={`share-packet${i % 2 ? ' is-sky' : ''}`}>
              <animateMotion dur={`${2.4 + (i % 3) * 0.5}s`} repeatCount="indefinite" begin={`${i * 0.3}s`} path={`M${cx},${cy} L${p.x},${p.y}`} />
            </circle>
          </g>
        ))}
        <circle cx={cx} cy={cy} r="30" className="share-hub" />
        <g transform={`translate(${cx - 16} ${cy - 15.5}) scale(0.97)`}>
          <path d="M16.3088 16.4873L0.30957 0.56189V32.4111L16.3088 16.4873Z" fill="#B7D43D" />
          <path d="M32.3093 32.4113V0.560547L16.3086 16.4875L32.3078 32.4113H32.3093Z" fill="#63C5F0" />
        </g>
      </svg>
      {pos.map((p, i) => (
        <span key={shareNodes[i]} className="share-node" style={{ left: `${(p.x / W) * 100}%`, top: `${(p.y / H) * 100}%` }}>{shareNodes[i]}</span>
      ))}
      <span className="share-zero">{vizText.zeroCopies}</span>
    </div>
  );
}

/** From raw measurements to an audited report, every step traceable. */
export function LineageViz() {
  return (
    <div className="viz viz-lineage">
      {lineageSteps.map((s, i) => (
        <motion.div key={s} className="lineage-step" initial={{ opacity: 0, y: 10 }} whileInView={{ opacity: 1, y: 0 }} viewport={once} transition={{ duration: 0.6, delay: 0.2 + i * 0.22, ease: EASE }}>
          <span className="lineage-dot"><Check size={13} strokeWidth={3} /></span>
          <span className="lineage-label">{s}</span>
          {i < lineageSteps.length - 1 && <motion.span className="lineage-bar" initial={{ scaleX: 0 }} whileInView={{ scaleX: 1 }} viewport={once} transition={{ duration: 0.5, delay: 0.4 + i * 0.22, ease: EASE }} />}
        </motion.div>
      ))}
    </div>
  );
}
