import { useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { Check, ChevronDown, Code2, Database, Loader2, MessageSquareText, Search, Sparkles, X } from 'lucide-react';
import { useCoworkData } from '../data/store';
import { diaAno, hora, num, typeset } from '../data/fmt';
import type { CoworkAnswer } from '../data/types';
import { useCowork } from '../state';
import { EASE } from '../../lib/ease';
import './cowork.css';

// The phases a Cortex Agent really runs, staged over a few seconds so a recorded answer does not read as a lookup.
type Phase = { label: string; detail: string; ms: number };
function phasesOf(a: CoworkAnswer, view: string, wh: string): Phase[] {
  const queries = a.sql.length;
  const rows = a.steps.filter(s => s.kind === 'sql').reduce((t, s) => t + (s.rows ?? 0), 0);
  return [
    { label: 'Planear', detail: 'Interpreta a pergunta e escolhe a ferramenta DadosREN', ms: 650 },
    { label: 'Cortex Analyst', detail: `Gera SQL sobre ${view}`, ms: 1100 },
    { label: `Executar no armazém ${wh}`, detail: `${queries === 1 ? '1 consulta' : `${queries} consultas`}${rows ? ` · ${num(rows)} linhas` : ''}`, ms: 850 + 250 * Math.max(0, queries - 1) },
    { label: 'Compor a resposta', detail: 'Escreve em português, só com os números devolvidos', ms: 700 },
  ];
}

type Entry = { a: CoworkAnswer; start: number; key: number };

/** A result cell. Snowflake returns a FLOAT as its full binary expansion (146.19999999999999): show the shortest decimal
 *  that reads back as the same number, written the Portuguese way. Whole numbers, years, dates and text stay as returned. */
function cell(v: string | null) {
  if (v == null) return '—';
  if (!/^-?\d+\.\d+$/.test(v)) return v;
  const short = String(Number(v));
  return short.includes('e') ? v : num(Number(v), short.split('.')[1]?.length ?? 0);
}

/** **bold** and paragraphs, nothing else: the agent answers in plain prose. */
function Prose({ text }: { text: string }) {
  return (
    <>
      {text.split(/\n{2,}/).map((p, i) => (
        <p key={i}>{p.split(/(\*\*[^*]+\*\*)/g).map((s, j) => (s.startsWith('**') ? <strong key={j}>{typeset(s.slice(2, -2))}</strong> : <span key={j}>{typeset(s)}</span>))}</p>
      ))}
    </>
  );
}

function AnswerBlock({ e, now, view, wh }: { e: Entry; now: number; view: string; wh: string }) {
  const phases = phasesOf(e.a, view, wh);
  const total = phases.reduce((t, p) => t + p.ms, 0);
  const elapsed = Math.max(0, now - e.start);
  const done = elapsed >= total;
  const [showTrace, setShowTrace] = useState(false);
  const [showSql, setShowSql] = useState(false);
  const starts = phases.map((_, i) => phases.slice(0, i).reduce((s, p) => s + p.ms, 0));
  const states = phases.map((p, i) => (elapsed >= starts[i] + p.ms ? 'done' : elapsed >= starts[i] ? 'active' : 'queued'));
  const traceList = (
    <ol className="cwp-trace">
      {phases.map((p, i) => (
        <li key={p.label} className={`is-${states[i]}`}>
          <span className="cwp-trace-icon">{states[i] === 'done' ? <Check size={13} /> : states[i] === 'active' ? <Loader2 size={13} className="cwp-spin" /> : null}</span>
          <div><b>{p.label}</b><span>{p.detail}</span></div>
        </li>
      ))}
    </ol>
  );
  return (
    <div className="cwp-turn">
      <div className="cwp-q">{e.a.question}</div>
      <div className="cwp-a">
        {!done ? (
          <div className="cwp-working">
            <div className="cwp-working-head"><Loader2 size={14} className="cwp-spin" aria-hidden />A trabalhar · {num(elapsed / 1000, 1)} s</div>
            {traceList}
          </div>
        ) : (
          <motion.div initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.35, ease: EASE }}>
            <button type="button" className="cwp-trace-btn" aria-expanded={showTrace} onClick={() => setShowTrace(s => !s)}>
              <Sparkles size={13} aria-hidden />Raciocínio · {phases.length} passos · {num(total / 1000, 1)} s<ChevronDown size={13} className={showTrace ? 'is-open' : undefined} aria-hidden />
            </button>
            {showTrace && traceList}
            <div className="cwp-text"><Prose text={e.a.text} /></div>
            {e.a.tables[0] && (
              <div className="cwp-table-wrap">
                <table className="cwp-table">
                  <thead><tr>{e.a.tables[0].cols.map(c => <th key={c}>{c.replace(/_/g, ' ').toLowerCase()}</th>)}</tr></thead>
                  <tbody>{e.a.tables[0].rows.slice(0, 8).map((r, i) => <tr key={i}>{r.map((v, j) => <td key={j}>{cell(v)}</td>)}</tr>)}</tbody>
                </table>
              </div>
            )}
            {e.a.sql.length > 0 && (
              <>
                <button type="button" className="cwp-sql-btn" aria-expanded={showSql} onClick={() => setShowSql(s => !s)}>
                  <Code2 size={13} aria-hidden />{showSql ? 'Ocultar o SQL' : e.a.sql.length === 1 ? 'Ver o SQL gerado' : `Ver as ${e.a.sql.length} consultas SQL`}
                </button>
                {showSql && e.a.sql.map((q, i) => <pre key={i} className="cwp-sql"><code>{q}</code></pre>)}
              </>
            )}
            <div className="cwp-meta"><Database size={12} aria-hidden />{view} · gravado a {diaAno(e.a.answeredAt)}, {hora(e.a.answeredAt)}</div>
          </motion.div>
        )}
      </div>
    </div>
  );
}

/** Snowflake CoWork over REN Insights: recorded answers from the real Cortex Agent, for the page being viewed. */
export default function CoworkPanel({ routeKey, pageLabel }: { routeKey: string; pageLabel: string }) {
  const { open, request, close, show } = useCowork();
  const data = useCoworkData();
  const [thread, setThread] = useState<Entry[]>([]);
  const [shownRoute, setShownRoute] = useState(routeKey);
  const [seen, setSeen] = useState(0);
  const [now, setNow] = useState(() => Date.now());
  const bodyRef = useRef<HTMLDivElement>(null);
  const closeRef = useRef<HTMLButtonElement>(null);

  const cw = data.status === 'ready' ? data.data : null;
  const own = cw?.routes[routeKey] ?? [];
  const questions = own.length ? own : cw?.routes.inicio ?? [];
  const general = !own.length;

  // A new page starts a new conversation: an answer is about the page it was asked on.
  if (routeKey !== shownRoute) {
    setShownRoute(routeKey);
    setThread([]);
  }

  const askAnswer = (a: CoworkAnswer) => {
    const t = Date.now();
    setNow(t);
    setThread(th => [...th, { a, start: t, key: t }]);
  };

  // «Explicar» on a chart, or a question id, arrives as a request stamped when it was clicked; it is answered once.
  if (cw && request && request.nonce !== seen) {
    setSeen(request.nonce);
    const a = questions.find(q => q.id === request.key || q.chart === request.key);
    if (a && thread[thread.length - 1]?.a.id !== a.id) setThread(th => [...th, { a, start: request.at, key: request.at }]);
  }

  const busy = thread.some(e => now - e.start < 4800);
  useEffect(() => {
    if (!busy) return;
    const id = setInterval(() => setNow(Date.now()), 100);
    return () => clearInterval(id);
  }, [busy]);

  useEffect(() => {
    bodyRef.current?.scrollTo({ top: bodyRef.current.scrollHeight, behavior: 'smooth' });
  }, [thread.length, busy]);

  useEffect(() => {
    if (!open) return;
    closeRef.current?.focus();
    const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') close(); };
    addEventListener('keydown', onKey);
    return () => removeEventListener('keydown', onKey);
  }, [open, close]);

  const asked = new Set(thread.map(e => e.a.id));
  const view = cw?.semanticView.split('.').pop() ?? 'REN_INSIGHTS_SV';
  const wh = cw?.warehouse ?? 'REN_WH';
  const recorded = cw ? Object.values(cw.routes).flat().map(q => q.answeredAt).sort().pop() : null;

  return (
    <>
      <AnimatePresence>
        {!open && (
          <motion.button type="button" className="cwp-launcher" onClick={show} initial={{ opacity: 0, y: 16, scale: 0.9 }} animate={{ opacity: 1, y: 0, scale: 1 }} exit={{ opacity: 0, y: 16, scale: 0.9 }} transition={{ duration: 0.35, ease: EASE }}>
            <span className="cwp-launcher-icon"><img src="brand/snowflake-mark.svg" alt="" width={16} height={16} /></span>
            Perguntar ao CoWork
          </motion.button>
        )}
      </AnimatePresence>
      <AnimatePresence>
        {open && (
          <>
            <motion.div className="cwp-backdrop" onClick={close} initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} />
            <motion.aside className="cwp-panel" role="dialog" aria-label="Snowflake CoWork" initial={{ x: '104%' }} animate={{ x: 0 }} exit={{ x: '104%' }} transition={{ duration: 0.45, ease: EASE }}>
              <header className="cwp-head">
                <span className="cwp-head-icon"><img src="brand/snowflake-mark.svg" alt="" width={18} height={18} /></span>
                <div>
                  <div className="cwp-head-title">Snowflake CoWork</div>
                  <div className="cwp-head-sub">Agente {cw?.agent.split('.').pop() ?? 'REN_INSIGHTS_AGENT'} · {pageLabel}</div>
                </div>
                <button ref={closeRef} type="button" className="cwp-close" onClick={close} aria-label="Fechar o CoWork"><X size={18} /></button>
              </header>

              <div className="cwp-body" ref={bodyRef}>
                {data.status === 'loading' && <div className="cwp-note">A carregar as respostas…</div>}
                {data.status === 'error' && <div className="cwp-note">Não foi possível carregar as respostas ({data.error}).</div>}
                {cw && thread.length === 0 && (
                  <div className="cwp-intro">
                    <Sparkles size={20} aria-hidden />
                    <p>Pergunte sobre os dados desta página. O agente responde com o Cortex Analyst sobre a vista semântica <code>{view}</code>, com os dados reais da REN no Snowflake.</p>
                  </div>
                )}
                {thread.map(e => <AnswerBlock key={e.key} e={e} now={now} view={view} wh={wh} />)}

                {cw && (
                  <div className="cwp-questions">
                    <div className="cwp-questions-label">{general ? 'Ainda não há perguntas preparadas para esta área. Perguntas gerais:' : thread.length ? 'Outras perguntas sobre esta página' : 'Perguntas sobre esta página'}</div>
                    {questions.filter(q => !asked.has(q.id)).map(q => (
                      <button key={q.id} type="button" className="cwp-chip" disabled={busy} onClick={() => askAnswer(q)}>
                        <MessageSquareText size={14} aria-hidden />{q.question}
                      </button>
                    ))}
                  </div>
                )}
              </div>

              <footer className="cwp-foot">
                <div className="cwp-input" aria-hidden><Search size={14} />Pergunte em linguagem natural…</div>
                <p>Respostas reais do agente, gravadas{recorded ? ` a ${diaAno(recorded)}` : ''}. Num portal estático não há conversa livre: uma pergunta nova exigiria um modelo em direto. No Snowflake CoWork da REN, o mesmo agente responde a qualquer pergunta.</p>
              </footer>
            </motion.aside>
          </>
        )}
      </AnimatePresence>
    </>
  );
}
