import { useState } from 'react';
import { History } from 'lucide-react';
import { useDoc } from '../../data/store';
import { addDays, dia, diaCurto, num } from '../../data/fmt';
import type { Alert } from '../../data/types';
import { Freshness, Provenance, SeverityTag, ViewLoading } from '../kit';

/** The last 90 days, one lane per kind of alert, each episode a bar from its first to its last day. */
function Timeline({ alerts, from, to }: { alerts: Alert[]; from: string; to: string }) {
  const span = Math.max(1, (new Date(to).getTime() - new Date(from).getTime()) / 86_400_000 + 1);
  const pos = (d: string) => (100 * ((new Date(d).getTime() - new Date(from).getTime()) / 86_400_000)) / span;
  const lanes = [...new Map(alerts.map(a => [a.regra, a.titulo.replace(/ há \d+ dias$/, '').replace(/ \(\d.*$/, '').replace(/ em [\d,]+% dos quartos de hora$/, '')])).entries()];
  const ticks = Array.from({ length: Math.floor(span / 15) + 1 }, (_, i) => addDays(from, i * 15));
  return (
    <div className="v-tl">
      {lanes.map(([rule, label]) => (
        <div key={rule} className="v-tl-lane">
          <div className="v-tl-label">{label}</div>
          <div className="v-tl-track">
            {alerts.filter(a => a.regra === rule).map(a => {
              // An episode can end after the window (a price alert covers the next day's market): keep it inside the track.
              const start = Math.max(0, pos(a.inicio)), end = Math.min(100, pos(addDays(a.fim, 1)));
              return (
                <span key={a.id} className={`v-tl-bar is-${a.severidade === 'média' ? 'media' : a.severidade}${a.aberto ? ' is-open' : ''}`}
                  style={{ left: `min(${start}%, calc(100% - 6px))`, width: `max(6px, ${end - start}%)` }}
                  title={`${a.titulo} · ${dia(a.inicio)} a ${dia(a.fim)}${a.aberto ? ' · em aberto' : ''}`} />
              );
            })}
          </div>
        </div>
      ))}
      <div className="v-tl-axis">{ticks.map(t => <span key={t} style={{ left: `${pos(t)}%` }}>{diaCurto(t)}</span>)}</div>
    </div>
  );
}

export default function Historico() {
  const s = useDoc();
  const [agent, setAgent] = useState<string>('todos');
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const doc = s.data;
  const end = doc.meta.dia_precos;
  // The alerts are exactly what Snowflake computed for the last 90 days of each rule: no second window here.
  const inWindow = doc.alertas;
  const from = inWindow.reduce((m, a) => (a.inicio < m ? a.inicio : m), addDays(end, -89));
  const shown = agent === 'todos' ? inWindow : inWindow.filter(a => a.agente === agent);
  const closed = shown.filter(a => !a.aberto).sort((a, b) => (a.inicio < b.inicio ? 1 : -1));
  const avg = closed.length ? closed.reduce((t, a) => t + a.dias, 0) / closed.length : null;
  const counts = new Map<string, number>();
  closed.forEach(a => counts.set(a.regra, (counts.get(a.regra) ?? 0) + 1));
  const top = [...counts.entries()].sort((a, b) => b[1] - a[1])[0];
  const topTitle = top ? closed.find(a => a.regra === top[0])?.titulo.replace(/ há \d+ dias$/, '').replace(/ \(\d.*$/, '').replace(/ em [\d,]+% dos quartos de hora$/, '') : null;
  const agentsWith = doc.agentes.filter(g => inWindow.some(a => a.agente === g.id));

  return (
    <div className="v-view">
      <div className="v-toolbar"><Freshness doc={doc} scope="alertas" /></div>

      <div className="v-filters" role="group" aria-label="Filtrar por agente">
        <button type="button" className={agent === 'todos' ? 'is-on' : undefined} onClick={() => setAgent('todos')}>Todos <b>{inWindow.length}</b></button>
        {agentsWith.map(g => (
          <button key={g.id} type="button" className={agent === g.id ? 'is-on' : undefined} onClick={() => setAgent(g.id)}>
            {g.nome.replace('Agente de ', '').replace('Agente do ', '')} <b>{inWindow.filter(a => a.agente === g.id).length}</b>
          </button>
        ))}
      </div>

      <div className="v-kpis is-three">
        <div className="v-kpi"><div className="v-kpi-label">Episódios encerrados</div><div className="v-kpi-scope">Últimos 90 dias</div><div className="v-kpi-value">{closed.length}</div></div>
        <div className="v-kpi"><div className="v-kpi-label">Duração média</div><div className="v-kpi-scope">Do primeiro ao último dia</div><div className="v-kpi-value">{num(avg, 1)}<small> dias</small></div></div>
        <div className="v-kpi"><div className="v-kpi-label">Mais frequente</div><div className="v-kpi-scope">{top ? `${top[1]} episódios` : '—'}</div><div className="v-kpi-value is-text">{topTitle ?? '—'}</div></div>
      </div>

      <section className="v-card">
        <header className="v-card-head">
          <div>
            <h3 className="v-card-title">Os episódios dos últimos 90 dias</h3>
            <p className="v-card-sub">{dia(from)} a {dia(end)} · as mesmas regras, aplicadas dia a dia aos dados reais; a cheio os que continuam em aberto</p>
          </div>
        </header>
        <Timeline alerts={shown} from={from} to={end} />
      </section>

      <section className="v-card">
        <header className="v-card-head">
          <div>
            <h3 className="v-card-title"><History size={17} aria-hidden /> Encerrados, e como</h3>
            <p className="v-card-sub">Cada alerta fecha no primeiro dia em que a condição deixa de se verificar; a verificação descreve o que os dados mostraram nesse dia</p>
          </div>
        </header>
        <div className="v-table-wrap">
          <table className="v-table">
            <thead><tr><th>Período</th><th>Agente</th><th>Alerta</th><th>Severidade</th><th>Verificação</th></tr></thead>
            <tbody>
              {closed.map(a => (
                <tr key={a.id}>
                  <td className="is-nowrap">{a.inicio === a.fim ? dia(a.inicio) : `${dia(a.inicio)} a ${dia(a.fim)}`}<small>{a.dias === 1 ? '1 dia' : `${a.dias} dias`}</small></td>
                  <td>{a.agente_nome}</td>
                  <td>{a.titulo}</td>
                  <td><SeverityTag value={a.severidade} /></td>
                  <td>{a.verificacao}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
      <Provenance doc={doc} extra="As decisões tomadas em cada alerta seriam registadas nos sistemas da REN; aqui só se mostra o que os dados dizem." />
    </div>
  );
}
