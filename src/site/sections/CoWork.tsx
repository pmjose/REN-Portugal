import { useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion, useInView } from 'framer-motion';
import { Check, Flame, Loader, RotateCcw, ScanSearch, Send, Sparkles, Zap } from 'lucide-react';
import { InView, SectionHead } from '../ui/motion';
import { cowork, type ChatChart } from '../content';
import { EASE, prefersReducedMotion } from '../../lib/ease';
import { formatPt } from '../../lib/format';

const TAB_ICONS = [Zap, Flame, ScanSearch];

function Bars({ chart }: { chart: Extract<ChatChart, { kind: 'bars' }> }) {
  return (
    <div className="cw-bars">
      {chart.rows.map(([label, v], i) => (
        <div key={label} className="cw-bar-row">
          <span className="cw-bar-label">{label}</span>
          <span className="cw-bar-track">
            <motion.span
              className={`cw-bar-fill${v >= chart.limit ? ' is-hot' : ''}`}
              initial={{ scaleX: 0 }} animate={{ scaleX: v / 100 }}
              transition={{ duration: 1, delay: 0.15 + i * 0.08, ease: EASE }}
            />
            <span className="cw-limit" style={{ left: `${chart.limit}%` }} />
          </span>
          <span className="cw-bar-value">{v}{chart.unit}</span>
        </div>
      ))}
      <div className="cw-chart-note"><span className="cw-limit-key" />{chart.limitLabel}: {chart.limit}{chart.unit}</div>
    </div>
  );
}

function Lines({ chart }: { chart: Extract<ChatChart, { kind: 'line' }> }) {
  const W = 560, H = 160, max = 6;
  const n = chart.series[0].values.length;
  const x = (i: number) => (i / (n - 1)) * W;
  const y = (v: number) => H - (v / max) * H;
  const peak = chart.series[1].values.reduce((b, v, i, a) => (v > a[b] ? i : b), 0);
  return (
    <div className="cw-lines">
      <svg viewBox={`0 0 ${W} ${H + 26}`} aria-hidden>
        {[1, 2, 3, 4].map(g => <line key={g} x1="0" x2={W} y1={y(g)} y2={y(g)} className="cw-grid" />)}
        <line x1="0" x2={W} y1={y(chart.limit)} y2={y(chart.limit)} className="cw-limit-line" />
        <text x={W} y={y(chart.limit) - 6} textAnchor="end" className="cw-axis is-limit">{chart.limitLabel} · {chart.limit}{chart.unit}</text>
        {chart.series.map((s, k) => (
          <motion.polyline
            key={s.name}
            points={s.values.map((v, i) => `${x(i)},${y(v)}`).join(' ')}
            fill="none" className={`cw-series is-s${k}`} strokeWidth={k === 1 ? 2.6 : 1.8} strokeLinejoin="round"
            initial={{ pathLength: 0 }} animate={{ pathLength: 1 }} transition={{ duration: 1.4, delay: 0.1 + k * 0.15, ease: EASE }}
          />
        ))}
        <motion.g initial={{ opacity: 0 }} animate={{ opacity: 1 }} transition={{ delay: 1.4, duration: 0.5 }}>
          <circle cx={x(peak)} cy={y(chart.series[1].values[peak])} r="5" className="cw-peak" />
          <text x={x(peak) + 9} y={y(chart.series[1].values[peak]) + 4} className="cw-axis is-peak">{formatPt(chart.series[1].values[peak], 1)}{chart.unit}</text>
        </motion.g>
        {chart.days.map((d, i) => <text key={d} x={(i + 0.5) * (W / chart.days.length)} y={H + 20} textAnchor="middle" className="cw-axis">{d}</text>)}
      </svg>
      <div className="cw-legend">{chart.series.map((s, k) => <span key={s.name}><i className={`cw-key is-s${k}`} />{s.name}</span>)}</div>
    </div>
  );
}

function Table({ chart }: { chart: Extract<ChatChart, { kind: 'table' }> }) {
  return (
    <table className="cw-table">
      <thead><tr>{chart.head.map(h => <th key={h}>{h}</th>)}</tr></thead>
      <tbody>
        {chart.rows.map((r, i) => (
          <motion.tr key={r[0]} initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: 0.15 + i * 0.1, duration: 0.5, ease: EASE }}>
            {r.map((c, j) => <td key={j}>{j === 1 ? <span className="cw-risk">{c}</span> : c}</td>)}
          </motion.tr>
        ))}
      </tbody>
    </table>
  );
}

function Chart({ chart }: { chart: ChatChart }) {
  if (chart.kind === 'bars') return <Bars chart={chart} />;
  if (chart.kind === 'line') return <Lines chart={chart} />;
  return <Table chart={chart} />;
}

/**
 * A simulated Snowflake CoWork conversation. The question types itself, the agent's working steps tick off one by
 * one, then the answer arrives with a chart and its sources. Plays once on first view; tabs and "repeat" replay it.
 */
export default function CoWork() {
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { once: true, amount: 0.35 });
  const [tab, setTab] = useState(0);
  const [run, setRun] = useState(0);
  const [typed, setTyped] = useState(0);
  const [steps, setSteps] = useState(-1);
  const [answer, setAnswer] = useState(false);
  const t = cowork.tabs[tab];

  const restart = (next: number) => {
    setTab(next);
    setTyped(0);
    setSteps(-1);
    setAnswer(false);
    setRun(r => r + 1);
  };

  useEffect(() => {
    if (!inView) return;
    const q = cowork.tabs[tab];
    const timers: number[] = [];
    const later = (fn: () => void, ms: number) => { timers.push(window.setTimeout(fn, ms)); };
    if (prefersReducedMotion()) {
      later(() => { setTyped(q.question.length); setSteps(q.steps.length); setAnswer(true); }, 0);
      return () => timers.forEach(clearTimeout);
    }
    let chars = 0;
    const stepFrom = (k: number) => {
      setSteps(k);
      if (k < q.steps.length) later(() => stepFrom(k + 1), 760);
      else later(() => setAnswer(true), 260);
    };
    const type = () => {
      chars = Math.min(q.question.length, chars + 2);
      setTyped(chars);
      if (chars < q.question.length) later(type, 22);
      else later(() => stepFrom(0), 420);
    };
    later(type, 350);
    return () => timers.forEach(clearTimeout);
  }, [inView, tab, run]);

  return (
    <section className="section cowork" id="cowork" data-nav="dark">
      <div className="cowork-glow" aria-hidden />
      <div className="container">
        <SectionHead eyebrow={cowork.eyebrow} title={cowork.title} lead={cowork.lead} center />

        <InView className="cw-window-wrap">
          <div className="cw-window" ref={ref}>
            <div className="cw-titlebar">
              <span className="cw-dots" aria-hidden><i /><i /><i /></span>
              <span className="cw-title"><img src="brand/snowflake-logo.svg" alt="" className="cw-title-logo" />{cowork.window.replace('Snowflake ', '')}</span>
              <button type="button" className="cw-replay" onClick={() => restart(tab)} aria-label={cowork.replay} title={cowork.replay}>
                <RotateCcw size={15} />
              </button>
            </div>

            <div className="cw-body">
              <div className="cw-tabs" role="tablist" aria-label={cowork.eyebrow}>
                {cowork.tabs.map((c, i) => {
                  const Icon = TAB_ICONS[i];
                  return (
                    <button key={c.id} type="button" role="tab" aria-selected={i === tab} className={`cw-tab${i === tab ? ' is-on' : ''}`} onClick={() => restart(i)}>
                      <Icon size={16} />
                      <span>{c.label}</span>
                      {i === tab && <motion.span layoutId="cw-tab-pill" className="cw-tab-pill" transition={{ type: 'spring', stiffness: 400, damping: 34 }} />}
                    </button>
                  );
                })}
              </div>

              <div className="cw-chat" role="tabpanel" aria-live="polite">
                <div className="cw-msg is-user">
                  <span className="sr-only">{t.question}</span>
                  <span aria-hidden>{t.question.slice(0, typed)}{typed < t.question.length && <span className="cw-caret" />}</span>
                </div>

                {steps >= 0 && (
                  <div className="cw-agent">
                    <span className="cw-avatar" aria-hidden><Sparkles size={15} /></span>
                    <div className="cw-agent-body">
                      <ul className="cw-steps">
                        {t.steps.map((s, i) => i <= steps && (
                          <motion.li key={`${run}-${i}`} initial={{ opacity: 0, x: -6 }} animate={{ opacity: 1, x: 0 }} transition={{ duration: 0.35, ease: EASE }} className={i < steps ? 'is-done' : ''}>
                            {i < steps ? <Check size={14} strokeWidth={3} /> : <Loader size={14} className="cw-spin" />}
                            {s}
                          </motion.li>
                        ))}
                      </ul>

                      <AnimatePresence>
                        {answer && (
                          <motion.div key={`${run}-answer`} initial={{ opacity: 0, y: 10, filter: 'blur(6px)' }} animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }} transition={{ duration: 0.6, ease: EASE }}>
                            <p className="cw-answer">{t.answer}</p>
                            <div className="cw-chart"><Chart chart={t.chart} /></div>
                            <div className="cw-sources">
                              <span>{cowork.sourcesLabel}</span>
                              {t.sources.map(s => <code key={s}>{s}</code>)}
                            </div>
                          </motion.div>
                        )}
                      </AnimatePresence>
                    </div>
                  </div>
                )}

                <div className="cw-input" aria-hidden>
                  <span>{cowork.placeholder}</span>
                  <span className="cw-send"><Send size={15} /></span>
                </div>
              </div>
            </div>
          </div>
          <p className="cw-note">{cowork.note}</p>
        </InView>
      </div>
    </section>
  );
}
