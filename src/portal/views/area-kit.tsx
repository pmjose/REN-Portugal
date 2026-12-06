import { useState, type ReactNode } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { BadgeCheck, BookOpenCheck, ChevronDown, ChevronLeft, ChevronRight, Cpu, Database, ExternalLink, FileText, MessageSquareText, Scale, Sparkles } from 'lucide-react';
import type { AreaCheck, AreaMeta, Page, PublishedSource } from '../data/types';
import { diaAno, diaHora, hora, mes, num, qty, typeset } from '../data/fmt';
import { useDoc } from '../data/store';
import { useCowork, useOpenAlerts } from '../state';
import { portalHref } from '../../lib/route';
import { EASE } from '../../lib/ease';
import { SeverityTag } from './kit';
import './views.css';

// Shared pieces of the Eletricidade pages, which read one file per area (operacao.json, mercado.json, rede.json).

const prettyKey = (k: string) =>
  k.replace(/_/g, ' ').replace(/\bpct\b/g, '%').replace(/\bgwh\b/g, 'GWh').replace(/\beur mwh\b/g, '€/MWh').replace(/\bmw\b/g, 'MW').replace(/\bmva\b/g, 'MVA').replace(/\bkm\b/g, 'km');
const prettyVal = (v: Page['factos'][string]) => (v == null ? '—' : typeof v === 'boolean' ? (v ? 'sim' : 'não') : typeof v === 'number' ? qty(v) : v);

/** The page's Cortex AI reading: a title and two points, written from the facts listed underneath. */
export function ReadingCard({ page, agent = 'Agente de Reporte' }: { page: Page; agent?: string }) {
  const [open, setOpen] = useState(false);
  const r = page.leitura;
  if (!r) return null;
  const keys = Object.keys(page.factos).filter(k => page.factos[k] != null);
  return (
    <section className="v-reading">
      <header className="v-reading-head">
        <span className="v-reading-icon"><Sparkles size={15} aria-hidden /></span>
        <span className="v-reading-label">Leitura</span>
        <span className="v-reading-meta">{agent} · Snowflake Cortex AI{page.gerado_em ? ` · escrito às ${hora(page.gerado_em)}` : ''}</span>
      </header>
      <h2 className="v-reading-title">{typeset(r.titulo)}</h2>
      <ul className="v-reading-points">{r.pontos.map(p => <li key={p}>{typeset(p)}</li>)}</ul>
      <button type="button" className="v-reading-facts-btn" aria-expanded={open} onClick={() => setOpen(o => !o)}>
        <BookOpenCheck size={14} aria-hidden />
        {open ? 'Ocultar os factos' : `Ver os ${keys.length} factos que o modelo recebeu`}
        <ChevronDown size={13} className={open ? 'is-open' : undefined} aria-hidden />
      </button>
      <AnimatePresence initial={false}>
        {open && (
          <motion.div className="v-reading-facts" initial={{ height: 0, opacity: 0 }} animate={{ height: 'auto', opacity: 1 }} exit={{ height: 0, opacity: 0 }} transition={{ duration: 0.3, ease: EASE }}>
            <p>O texto só pode usar estes valores; um verificador no Snowflake rejeita qualquer número que não esteja aqui. Origem: {page.fontes.join(', ')}.</p>
            <dl>{keys.map(k => <div key={k}><dt>{prettyKey(k)}</dt><dd>{prettyVal(page.factos[k])}</dd></div>)}</dl>
          </motion.div>
        )}
      </AnimatePresence>
    </section>
  );
}

/** The reading is written for the latest day or month; on an earlier one, a note and the way back. */
export function PeriodReading({ page, latest, latestLabel, onLatest }: { page: Page; latest: boolean; latestLabel: string; onLatest: () => void }) {
  if (latest) return <ReadingCard page={page} />;
  if (!page.leitura) return null;
  return (
    <div className="v-reading-off">
      <span className="v-note"><Sparkles size={13} aria-hidden /> A leitura do Cortex AI é escrita para o período mais recente, {latestLabel}.</span>
      <button type="button" onClick={onLatest}>Voltar a {latestLabel}</button>
    </div>
  );
}

export function CoworkButton() {
  const { show } = useCowork();
  return <button type="button" className="v-cowork-btn" onClick={show}><MessageSquareText size={16} aria-hidden />Perguntar ao CoWork</button>;
}

/** Where the page's numbers come from and when: the Data Hub, or a publication with its date. */
export function AreaFreshness({ meta, children, published }: { meta: AreaMeta; children: ReactNode; published?: boolean }) {
  return (
    <div className="v-fresh">
      <span className={`v-live${published ? ' is-published' : ''}`}><i aria-hidden />{published ? 'Dados publicados' : 'Dados reais'}</span>
      <span>{children}</span>
      <span>Atualizado a {diaHora(meta.gerado_em)}</span>
    </div>
  );
}

/** Footer: the pipeline for Data Hub pages and the documents a page quotes (both when it uses both). */
export function AreaProvenance({ meta, sources, ml, datahub }: { meta: AreaMeta; sources?: PublishedSource[]; ml?: boolean | string; datahub?: boolean }) {
  return (
    <footer className="v-prov">
      {(!sources || datahub) && (
        <span><Database size={14} aria-hidden />Data Hub REN (API pública), carregado em <code>{meta.base_de_dados}</code> no Snowflake, região UE</span>
      )}
      {sources && (
        <span className="v-prov-docs">
          <FileText size={14} aria-hidden />{datahub ? 'Publicações:' : 'Fontes:'}
          {sources.map(s => (
            <a key={s.id} href={s.url} target="_blank" rel="noreferrer">{s.editor}, {s.titulo} ({s.publicado})<ExternalLink size={11} aria-hidden /></a>
          ))}
        </span>
      )}
      {ml && <span><Cpu size={14} aria-hidden />{typeof ml === 'string' ? ml : 'Previsão da ponta'}: Snowflake ML, treinado a {diaHora(meta.modelos_treinados_em)}</span>}
      <span><Sparkles size={14} aria-hidden />Leitura: Cortex AI, verificada contra os factos · Perguntas: <code>{meta.agente.split('.').pop()}</code></span>
    </footer>
  );
}

/** Where two official publications give different figures for the same thing, both shown as published. */
// A number's thousands stay on one line: the space between digit groups («2 569», «1 220 026») becomes non-breaking.
const keepNumbers = (s: string) => s.replace(/(\d) (?=\d{3}(?!\d))/g, '$1\u00a0');

export function DiscrepancyCard({ title, items, wide }: { title: string; items: { tema: string; a: string; b: string }[]; wide?: boolean }) {
  if (!items.length) return null;
  return (
    <section className={`v-card v-disc${wide ? ' is-wide' : ''}`}>
      <header className="v-card-head">
        <div>
          <h3 className="v-card-title"><Scale size={16} aria-hidden />{title}</h3>
          <p className="v-card-sub">Valores que não coincidem entre documentos oficiais, lado a lado como cada um os publica</p>
        </div>
      </header>
      <ul>
        {items.map(d => (
          <li key={d.tema}><b>{keepNumbers(d.tema)}</b><span>{keepNumbers(d.a)}</span><span>{keepNumbers(d.b)}</span></li>
        ))}
      </ul>
    </section>
  );
}

/** Dated milestones, oldest first, each with the document it comes from. */
// A milestone whose document gives only the month shows the month.
export function MilestonesList({ items }: { items: { dia: string; precisao: 'dia' | 'mes'; marco: string; url: string }[] }) {
  return (
    <ol className="v-milestones">
      {items.map(m => <li key={m.dia + m.marco}><time dateTime={m.precisao === 'mes' ? m.dia.slice(0, 7) : m.dia}>{m.precisao === 'mes' ? mes(m.dia) : diaAno(m.dia)}</time><span>{m.marco} <SourceLink url={m.url} /></span></li>)}
    </ol>
  );
}

// Documents hosted on a file service are named by their publisher, not by the host.
const SITE: Record<string, string> = { 'eepublicdownloads.blob.core.windows.net': 'entsoe.eu' };
/** A link to the document a published figure comes from, named by its site. */
export function SourceLink({ url }: { url: string }) {
  const host = new URL(url).hostname.replace(/^www\./, '');
  return <a className="v-src" href={url} target="_blank" rel="noreferrer">{SITE[host] ?? host}<ExternalLink size={10} aria-hidden /></a>;
}

/** Previous / next through a list of periods, with the current one in the middle. */
export function Stepper({ items, index, onChange, label }: { items: string[]; index: number; onChange: (i: number) => void; label: (v: string) => string }) {
  return (
    <div className="v-stepper" role="group" aria-label="Escolher o período">
      <button type="button" onClick={() => onChange(index - 1)} disabled={index <= 0} aria-label="Período anterior"><ChevronLeft size={16} /></button>
      <select value={index} onChange={e => onChange(Number(e.target.value))} aria-label="Período">
        {items.map((v, i) => <option key={v} value={i}>{label(v)}</option>)}
      </select>
      <button type="button" onClick={() => onChange(index + 1)} disabled={index >= items.length - 1} aria-label="Período seguinte"><ChevronRight size={16} /></button>
    </div>
  );
}

// Check names carry their unit, and a scale when the SQL compares integers: «… (MW)», «… (% x10)», «… (TWh x10)», «… (€/MWh x100)».
function readCheck(c: AreaCheck, drop?: RegExp) {
  const m = c.nome.match(/\s*\((MW|MWh|GWh|TWh|MVA|Mvar|km|ha|min|%|€\/MWh|M€|kWh\/m3\(n\)|fugas\/100 km|falhas\/km)?(?:\s*x(10|100))?\)/);
  const unit = m?.[1] ?? '';
  const scale = m?.[2] ? Number(m[2]) : 1;
  const label = (m ? c.nome.replace(m[0], '') : c.nome).replace(drop ?? /^$/, '');
  const d = scale === 100 ? 2 : scale === 10 ? 1 : 0;
  const show = (v: number) => `${num(v / scale, d)}${unit === '%' ? '%' : unit ? ` ${unit}` : ''}`;
  return { label: label[0].toUpperCase() + label.slice(1), show };
}

/** Our figures beside the ones REN (or ERSE) publishes, with the tolerance each comparison allows. */
export function ChecksCard({ title, sub, checks, drop }: { title: string; sub: string; checks: AreaCheck[]; drop?: RegExp }) {
  const ok = checks.filter(c => c.ok).length;
  return (
    <section className="v-card v-checks">
      <header className="v-card-head">
        <div>
          <h3 className="v-card-title"><BadgeCheck size={16} aria-hidden />{title}</h3>
          <p className="v-card-sub">{sub} · {ok} de {checks.length} coincidem</p>
        </div>
      </header>
      <div className="v-table-wrap">
        <table>
          <thead><tr><th>Valor</th><th>Publicado</th><th>Calculado</th><th>Resultado</th></tr></thead>
          <tbody>
            {checks.map(c => {
              const { label, show } = readCheck(c, drop);
              return (
                <tr key={c.nome}>
                  <td>{label}</td><td>{show(c.publicado)}</td><td>{show(c.calculado)}</td>
                  <td className={c.ok ? 'is-ok' : 'is-bad'}>{c.ok ? (c.publicado === c.calculado ? 'Coincide' : `Coincide (±${show(c.tolerancia)})`) : 'Diferente'}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </section>
  );
}

/** The open alerts of the agents that watch this page, from the same queue as Alertas e decisões. */
export function AreaAlerts({ rules, title }: { rules: string[]; title: string }) {
  const s = useDoc();
  const alerts = s.status === 'ready' ? s.data.alertas : [];
  const open = useOpenAlerts(alerts).filter(a => rules.includes(a.regra));
  if (s.status !== 'ready' || !open.length) return null;
  return (
    <section className="v-area-alerts" aria-label={title}>
      <div className="v-area-alerts-head">{title}</div>
      {open.map(a => (
        <a key={a.id} className="v-area-alert" href={portalHref('alertas', 'abertos')}>
          <SeverityTag value={a.severidade} />
          <span className="v-area-alert-title">{a.titulo}</span>
          <span className="v-area-alert-agent">{a.agente_nome}</span>
          <ChevronRight size={15} aria-hidden />
        </a>
      ))}
    </section>
  );
}
