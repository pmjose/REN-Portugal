import { useState, type ReactNode } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { BookOpenCheck, Bot, ChevronDown, Cpu, Database, Hand, ShieldCheck, Sparkles, UserCheck } from 'lucide-react';
import type { Agent, Alert, Autonomy, Briefing, Doc, Facts, Severity } from '../data/types';
import type { Loaded } from '../data/store';
import { diaHora, diaSemana, hora, typeset } from '../data/fmt';
import { useCowork, useOpenAlerts } from '../state';
import { portalHref } from '../../lib/route';
import { EASE } from '../../lib/ease';
import Placeholder from '../Placeholder';
import './views.css';

/** The placeholder while the data loads; a plain message if it cannot. */
export function ViewLoading({ state }: { state: Loaded<unknown> }) {
  if (state.status === 'error') return <div className="v-error">Não foi possível carregar os dados ({state.error}). Tente recarregar a página.</div>;
  return <Placeholder />;
}

// ---------- Indicator ----------
export type Tone = 'good' | 'bad' | 'warn' | 'neutral';
export function Kpi({ label, scope, value, unit, delta, note }: {
  label: string; scope: string; value: string; unit?: string; delta?: { text: string; tone: Tone }; note?: ReactNode;
}) {
  return (
    <div className="v-kpi">
      <div className="v-kpi-label">{label}</div>
      <div className="v-kpi-scope">{scope}</div>
      <div className="v-kpi-value">{value}{unit && <small>{unit}</small>}</div>
      {delta && <div className={`v-kpi-delta is-${delta.tone}`}>{delta.text}</div>}
      {note && <div className="v-kpi-note">{note}</div>}
    </div>
  );
}

// ---------- Chart card with «Explicar», which opens CoWork on this chart's recorded question ----------
export function ChartCard({ title, sub, ask, wide, legend, children, foot }: {
  title: string; sub?: string; ask?: string; wide?: boolean; legend?: ReactNode; children: ReactNode; foot?: ReactNode;
}) {
  const { ask: open } = useCowork();
  return (
    <section className={`v-card v-chart${wide ? ' is-wide' : ''}`}>
      <header className="v-card-head">
        <div>
          <h3 className="v-card-title">{title}</h3>
          {sub && <p className="v-card-sub">{sub}</p>}
        </div>
        {ask && (
          <button type="button" className="v-ask" onClick={() => open(ask)}>
            <Sparkles size={14} aria-hidden />Explicar
          </button>
        )}
      </header>
      {legend}
      <div className="v-chart-body">{children}</div>
      {foot && <footer className="v-card-foot">{foot}</footer>}
    </section>
  );
}

// ---------- The Cortex AI brief, with the facts it was given ----------
const prettyKey = (k: string) => k.replace(/_/g, ' ').replace(/\bpct\b/g, '%').replace(/\bgwh\b/g, 'GWh').replace(/\beur mwh\b/g, '€/MWh').replace(/\bmw\b/g, 'MW');
const prettyVal = (v: Facts[string]) => (v == null ? '—' : typeof v === 'boolean' ? (v ? 'sim' : 'não') : typeof v === 'number' ? String(v).replace('.', ',') : v);

export function BriefCard({ label, briefing, facts }: { label: string; briefing: Briefing; facts: Facts }) {
  const [open, setOpen] = useState(false);
  const b = briefing.texto;
  const keys = Object.keys(facts).filter(k => facts[k] != null);
  return (
    <section className="v-brief">
      <div className="v-brief-glow" aria-hidden />
      <header className="v-brief-head">
        <span className="v-brief-icon"><Sparkles size={18} /></span>
        <div>
          <div className="v-brief-label">{label}</div>
          <div className="v-brief-meta">Agente de Reporte · Snowflake Cortex AI · escrito às {hora(briefing.gerado_em)}</div>
        </div>
      </header>
      <h2 className="v-brief-title">{typeset(b.titulo)}</h2>
      <ul className="v-brief-points">{b.pontos.map(p => <li key={p}>{typeset(p)}</li>)}</ul>
      <p className="v-brief-watch"><strong>A acompanhar.</strong> {typeset(b.a_acompanhar)}</p>
      <button type="button" className="v-brief-facts-btn" aria-expanded={open} onClick={() => setOpen(o => !o)}>
        <BookOpenCheck size={15} aria-hidden />
        {open ? 'Ocultar os factos' : `Ver os ${keys.length} factos que o modelo recebeu`}
        <ChevronDown size={14} className={open ? 'is-open' : undefined} aria-hidden />
      </button>
      <AnimatePresence initial={false}>
        {open && (
          <motion.div className="v-brief-facts" initial={{ height: 0, opacity: 0 }} animate={{ height: 'auto', opacity: 1 }} exit={{ height: 0, opacity: 0 }} transition={{ duration: 0.3, ease: EASE }}>
            <p>O texto só pode usar estes valores; um verificador no Snowflake rejeita qualquer número que não esteja aqui. Origem: {briefing.fontes.join(', ')}.</p>
            <dl>{keys.map(k => <div key={k}><dt>{prettyKey(k)}</dt><dd>{prettyVal(facts[k])}</dd></div>)}</dl>
          </motion.div>
        )}
      </AnimatePresence>
    </section>
  );
}

// ---------- Where the numbers on this view come from, and when ----------
export function Freshness({ doc, scope }: { doc: Doc; scope: 'hoje' | 'mes' | 'ano' | 'alertas' }) {
  const m = doc.meta;
  return (
    <div className="v-fresh">
      <span className="v-live"><i aria-hidden />Dados reais</span>
      {scope === 'hoje' && <span>Último dia publicado pela REN: <b>{diaSemana(m.dia)}</b> · mercado diário para <b>{diaSemana(m.dia_precos)}</b></span>}
      {scope === 'mes' && <span>Último mês completo publicado pela REN</span>}
      {scope === 'ano' && <span>De janeiro ao último mês publicado, com dezembro projetado pelo Snowflake ML</span>}
      {scope === 'alertas' && <span>Regras avaliadas sobre os dados até <b>{diaSemana(m.dia)}</b></span>}
      <span>Atualizado a {diaHora(m.gerado_em)}</span>
    </div>
  );
}

export function Provenance({ doc, extra }: { doc: Doc; extra?: string }) {
  const m = doc.meta;
  return (
    <footer className="v-prov">
      <span><Database size={14} aria-hidden />Data Hub REN (API pública) e Open-Meteo, carregados em <code>{m.base_de_dados}</code> no Snowflake, região UE</span>
      <span><Cpu size={14} aria-hidden />Previsões e anomalias: Snowflake ML, treinado a {diaHora(m.modelos_treinados_em)} com {m.dias_de_historico} dias</span>
      <span><Sparkles size={14} aria-hidden />Textos: Cortex AI, verificados contra os factos · Perguntas: <code>{m.agente.split('.').pop()}</code></span>
      {extra && <span>{extra}</span>}
    </footer>
  );
}

// ---------- Agents ----------
const AUTONOMY: Record<Autonomy, { label: string; icon: typeof Bot; text: string }> = {
  automático: { label: 'Automático', icon: Bot, text: 'Executa sozinho, dentro dos limites' },
  aprovação: { label: 'Com aprovação', icon: UserCheck, text: 'Prepara a ação; uma pessoa aprova' },
  aconselhamento: { label: 'Aconselhamento', icon: Hand, text: 'Recomenda; não executa nada' },
};

export function AutonomyTag({ value }: { value: Autonomy }) {
  const a = AUTONOMY[value];
  const Icon = a.icon;
  return <span className={`v-tag is-auto-${value === 'automático' ? 'auto' : value === 'aprovação' ? 'approval' : 'advisory'}`} title={a.text}><Icon size={13} aria-hidden />{a.label}</span>;
}

export function SeverityTag({ value }: { value: Severity }) {
  return <span className={`v-sev is-${value === 'média' ? 'media' : value}`}>{value === 'alta' ? 'Alta' : value === 'média' ? 'Média' : 'Baixa'}</span>;
}

export function AgentStrip({ agents, alerts, compact }: { agents: Agent[]; alerts: Alert[]; compact?: boolean }) {
  const pending = useOpenAlerts(alerts);
  return (
    <section className={`v-agents${compact ? ' is-compact' : ''}`}>
      {agents.map(g => {
        const n = pending.filter(a => a.agente === g.id).length;
        const total = alerts.filter(a => a.agente === g.id && a.aberto).length;
        return (
          <article key={g.id} className="v-agent">
            <header>
              <span className="v-agent-icon"><Bot size={16} aria-hidden /></span>
              <div>
                <h4>{g.nome}</h4>
                <span className="v-agent-domain">{g.dominio}</span>
              </div>
              {total > 0 ? (
                <a className={`v-agent-count${n ? '' : ' is-done'}`} href={portalHref('alertas', 'abertos')}>{n ? `${n} por decidir` : 'Decidido'}</a>
              ) : (
                <span className="v-agent-count is-ok">Sem alertas</span>
              )}
            </header>
            <AutonomyTag value={g.autonomia} />
            {!compact && <ul className="v-agent-checks">{g.verificacoes.map(c => <li key={c}>{c}</li>)}</ul>}
            <p className="v-agent-guard"><ShieldCheck size={14} aria-hidden />{g.guarda}</p>
            <div className="v-agent-foot">Grava em: {g.sistema} · avaliado às {hora(g.avaliado_em)}</div>
          </article>
        );
      })}
    </section>
  );
}
