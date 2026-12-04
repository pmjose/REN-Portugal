import { useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { ArrowRight, Check, ChevronDown, Info, MessageSquareText, RotateCcw, Sparkles, X } from 'lucide-react';
import { useDoc } from '../../data/store';
import { dia, hora, typeset } from '../../data/fmt';
import type { Alert, Doc } from '../../data/types';
import { useCowork, useDecisions, type DecisionKind } from '../../state';
import { AgentStrip, AutonomyTag, Freshness, Provenance, SeverityTag, ViewLoading } from '../kit';
import { EASE } from '../../../lib/ease';

const RANK = { alta: 0, média: 1, baixa: 2 } as const;
const VERB: Record<DecisionKind, string> = { aprovada: 'Aprovada', rejeitada: 'Rejeitada', vista: 'Tomada em conta', dispensada: 'Dispensada' };

function AlertCard({ a, onDecide }: { a: Alert; onDecide: (k: DecisionKind) => void }) {
  const [trace, setTrace] = useState(false);
  const approval = a.autonomia === 'aprovação';
  return (
    <motion.article layout className={`v-alert is-${a.severidade === 'média' ? 'media' : a.severidade}`}
      initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0, x: 40, transition: { duration: 0.25 } }} transition={{ duration: 0.4, ease: EASE }}>
      <header className="v-alert-head">
        <SeverityTag value={a.severidade} />
        <span className="v-alert-agent">{a.agente_nome}</span>
        <AutonomyTag value={a.autonomia} />
        <span className="v-alert-since">Aberto a {dia(a.aberto_em)}{a.dias > 1 ? ` · ${a.dias} dias` : ''}</span>
      </header>
      <h3 className="v-alert-title">{a.titulo}</h3>
      <p className="v-alert-summary">{a.resumo}</p>
      {a.porque && <p className="v-alert-why"><Sparkles size={14} aria-hidden /><span><b>Porque importa.</b> {typeset(a.porque)} <em>Cortex AI</em></span></p>}

      <div className="v-action">
        <div className="v-action-text">
          <div className="v-action-label">Ação recomendada</div>
          <p>{a.acao}</p>
          <div className="v-action-dest">Destino: {a.sistema}</div>
        </div>
        <div className="v-action-btns">
          {approval ? (
            <>
              <button type="button" className="v-btn is-primary" onClick={() => onDecide('aprovada')}><Check size={15} aria-hidden />Aprovar</button>
              <button type="button" className="v-btn" onClick={() => onDecide('rejeitada')}><X size={15} aria-hidden />Rejeitar</button>
            </>
          ) : (
            <>
              <button type="button" className="v-btn is-primary" onClick={() => onDecide('vista')}><Check size={15} aria-hidden />Tomar conhecimento</button>
              <button type="button" className="v-btn" onClick={() => onDecide('dispensada')}><X size={15} aria-hidden />Dispensar</button>
            </>
          )}
        </div>
      </div>

      <button type="button" className="v-trace-btn" aria-expanded={trace} onClick={() => setTrace(t => !t)}>
        Raciocínio do agente · {a.traco.length} passos
        <ChevronDown size={14} className={trace ? 'is-open' : undefined} aria-hidden />
      </button>
      <AnimatePresence initial={false}>
        {trace && (
          <motion.ol className="v-trace" initial={{ height: 0, opacity: 0 }} animate={{ height: 'auto', opacity: 1 }} exit={{ height: 0, opacity: 0 }} transition={{ duration: 0.3, ease: EASE }}>
            {a.traco.map(t => (
              <li key={t.fase}>
                <span className="v-trace-phase">{t.fase}</span>
                <div><p>{t.texto}</p><code>{t.ferramenta}</code></div>
              </li>
            ))}
          </motion.ol>
        )}
      </AnimatePresence>
      <footer className="v-alert-foot">Fontes: {a.fontes.map(f => <code key={f}>{f}</code>)}</footer>
    </motion.article>
  );
}

function Queue({ doc }: { doc: Doc }) {
  const { decisions, decide, undo } = useDecisions();
  const { show } = useCowork();
  const open = doc.alertas.filter(a => a.aberto);
  const pending = open.filter(a => !decisions[a.id]).sort((x, y) => RANK[x.severidade] - RANK[y.severidade] || (x.aberto_em < y.aberto_em ? 1 : -1));
  const decided = open.filter(a => decisions[a.id]).sort((x, y) => decisions[y.id].at - decisions[x.id].at);
  const bySev = (s: Alert['severidade']) => pending.filter(a => a.severidade === s).length;

  return (
    <>
      <div className="v-toolbar">
        <Freshness doc={doc} scope="alertas" />
        <button type="button" className="v-cowork-btn" onClick={show}><MessageSquareText size={16} aria-hidden />Perguntar ao CoWork</button>
      </div>

      <div className="v-queue-sum" aria-live="polite">
        <div><b>{pending.length}</b><span>{pending.length === 1 ? 'alerta à espera de decisão' : 'alertas à espera de decisão'}</span></div>
        <div className="is-alta"><b>{bySev('alta')}</b><span>alta</span></div>
        <div className="is-media"><b>{bySev('média')}</b><span>média</span></div>
        <div className="is-baixa"><b>{bySev('baixa')}</b><span>baixa</span></div>
        <div className="is-done"><b>{decided.length}</b><span>{decided.length === 1 ? 'decidido nesta sessão' : 'decididos nesta sessão'}</span></div>
      </div>

      <div className="v-alerts">
        <AnimatePresence mode="popLayout">
          {pending.map(a => <AlertCard key={a.id} a={a} onDecide={k => decide(a.id, k)} />)}
        </AnimatePresence>
        {pending.length === 0 && <div className="v-empty">Sem alertas à espera de decisão. Os agentes voltam a avaliar os dados na próxima atualização, às 07:00.</div>}
      </div>

      {decided.length > 0 && (
        <section className="v-decided">
          <h3 className="v-section-title">Decididos nesta sessão</h3>
          {decided.map(a => (
            <div key={a.id} className="v-decided-row">
              <SeverityTag value={a.severidade} />
              <span className="v-decided-title">{a.titulo}</span>
              <span className="v-decided-what"><ArrowRight size={13} aria-hidden />{VERB[decisions[a.id].kind]} às {hora(new Date(decisions[a.id].at).toISOString())}
                {decisions[a.id].kind === 'aprovada' && ` · registado em ${a.sistema}`}</span>
              <button type="button" className="v-undo" onClick={() => undo(a.id)}><RotateCcw size={13} aria-hidden />Anular</button>
            </div>
          ))}
        </section>
      )}

      <p className="v-sim"><Info size={14} aria-hidden />Os alertas, a evidência e o raciocínio vêm dos dados reais. As decisões são simuladas: aprovar ou dispensar não contacta nenhum sistema e não fica guardado depois de recarregar a página.</p>

      <h3 className="v-section-title">Os agentes e os seus limites</h3>
      <AgentStrip agents={doc.agentes} alerts={doc.alertas} />
      <Provenance doc={doc} />
    </>
  );
}

export default function EmAberto() {
  const s = useDoc();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  return <div className="v-view"><Queue doc={s.data} /></div>;
}
