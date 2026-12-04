import type { Operacao } from '../../data/types';
import { useOperacao } from '../../data/store';
import { diaAno, mes, mesNome, num, pct } from '../../data/fmt';
import { CapacityHistoryChart, UtilisationChart } from '../../charts/operacao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard } from '../area-kit';

type Cap = Operacao['potencia'][number];
const listed = (p: Cap) => (p.carvao ?? 0) + (p.gas ?? 0) + (p.outra ?? 0) + (p.hidrica ?? 0) + (p.eolica ?? 0) + (p.solar ?? 0) + (p.biomassa ?? 0);
const renewable = (p: Cap) => (p.hidrica ?? 0) + (p.eolica ?? 0) + (p.solar ?? 0) + (p.biomassa ?? 0);
// The records REN publishes beside the installed power, and the check that compares each one.
const PUBLISHED: Record<string, string> = {
  CONSUMO: 'Ponta histórica do consumo', EOLICA: 'Ponta histórica eólica', SOLAR: 'Ponta histórica solar',
  CONSUMO_BOMBAGEM: 'Ponta histórica da bombagem', PRODUCAO_TOTAL: 'Ponta histórica da produção total',
};

export default function Regimes() {
  const s = useOperacao();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const o = s.data;
  const page = o.paginas.regimes;
  const cap = o.potencia[o.potencia.length - 1];
  const cap0 = o.potencia[0];
  const batteries = Math.max(0, (cap.total ?? 0) - listed(cap));
  const lastCoalIdx = o.potencia.findLastIndex(p => (p.carvao ?? 0) > 0);
  const noCoalSince = lastCoalIdx >= 0 ? o.potencia[lastCoalIdx + 1]?.m : undefined;

  const util = o.utilizacao[o.utilizacao.length - 1];
  const year = util.m.slice(0, 4);
  const thisYear = o.utilizacao.filter(u => u.m.startsWith(year));
  const best = (k: 'eolica' | 'solar') => thisYear.reduce((b, u) => ((u[k] ?? 0) > (b[k] ?? 0) ? u : b), thisYear[0]);
  const prod = o.historico.find(h => h.m === util.m);
  const capAt = o.potencia.find(p => p.m === util.m);

  const checks = o.verificacao.filter(c => c.nome.startsWith('Ponta histórica'));
  const verified = (t: string) => PUBLISHED[t] != null && checks.some(c => c.ok && c.nome.startsWith(PUBLISHED[t]));
  const rec = (t: string) => o.recordes.find(r => r.tipo === t);
  const wind = rec('EOLICA');
  const solar = rec('SOLAR');
  const installed = (t: string, r: Operacao['recordes'][number]) => (t === 'INJECAO_BATERIAS' ? (batteries || null) : r.potencia_mw);

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={o.meta}>Potência instalada publicada pela REN até {mes(cap.m)}, com a produção de cada mês</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Potência renovável instalada" scope={`Fim de ${mes(cap.m)}`} value={num(renewable(cap))} unit="MW"
          delta={{ text: `${pct(cap.total ? (100 * renewable(cap)) / cap.total : null)} dos ${num(cap.total)} MW do sistema`, tone: 'good' }}
          note={`${mes(cap0.m)}: ${num(renewable(cap0))} MW, ${pct(cap0.total ? (100 * renewable(cap0)) / cap0.total : null)} do sistema`} />
        <Kpi label="Potência térmica instalada" scope={`Fim de ${mes(cap.m)}`} value={num((cap.gas ?? 0) + (cap.outra ?? 0) + (cap.carvao ?? 0))} unit="MW"
          delta={{ text: noCoalSince ? `Sem carvão desde ${mes(noCoalSince)}` : 'Inclui carvão', tone: 'neutral' }}
          note={`Gás natural ${num(cap.gas)} MW · outra térmica ${num(cap.outra)} MW`} />
        <Kpi label="Utilização da eólica" scope={mes(util.m)} value={pct(util.eolica)}
          delta={{ text: `Melhor mês de ${year}: ${pct(best('eolica').eolica)} em ${mesNome(best('eolica').m)}`, tone: 'neutral' }}
          note={prod && capAt ? `${num(prod.eolica)} GWh com ${num(capAt.eolica)} MW instalados` : undefined} />
        <Kpi label="Utilização da solar" scope={mes(util.m)} value={pct(util.solar)}
          delta={{ text: `Melhor mês de ${year}: ${pct(best('solar').solar)} em ${mesNome(best('solar').m)}`, tone: 'neutral' }}
          note={prod && capAt ? `${num(prod.solar)} GWh com ${num(capAt.solar)} MW instalados` : undefined} />
        {wind && (
          <Kpi label="Ponta histórica eólica" scope={`${diaAno(wind.dia)}, ${wind.hora}`} value={num(wind.mw)} unit="MW"
            delta={{ text: `${pct(wind.potencia_mw ? (100 * wind.mw) / wind.potencia_mw : null, 0)} da potência eólica de hoje`, tone: 'neutral' }}
            note={`${num(wind.potencia_mw)} MW instalados em ${mes(cap.m)}`} />
        )}
        {solar && (
          <Kpi label="Ponta histórica solar" scope={`${diaAno(solar.dia)}, ${solar.hora}`} value={num(solar.mw)} unit="MW"
            delta={{ text: `${pct(solar.potencia_mw ? (100 * solar.mw) / solar.potencia_mw : null, 0)} da potência solar de hoje`, tone: 'neutral' }}
            note={`${num(solar.potencia_mw)} MW instalados em ${mes(cap.m)}`} />
        )}
      </div>

      <div className="v-grid">
        <ChartCard wide title="Potência instalada por tecnologia desde 2011" ask="potencia-historico"
          sub={`MW no fim de cada ano e em ${mes(cap.m)}`}
          legend={<Legend items={[
            { label: 'Carvão', color: C.carvao }, { label: 'Gás natural', color: C.gas }, { label: 'Outra térmica', color: C.outra }, { label: 'Hídrica', color: C.hidrica },
            { label: 'Eólica', color: C.eolica }, { label: 'Solar', color: C.solar }, { label: 'Biomassa', color: C.biomassa }, { label: 'Baterias', color: C.baterias },
          ]} />}
          foot={`As baterias são a diferença entre o total publicado e as tecnologias listadas (${num(batteries)} MW em ${mes(cap.m)}). A bombagem (${num(cap.bombagem)} MW) é capacidade de consumo e não entra no total.`}>
          <CapacityHistoryChart data={o.potencia} />
        </ChartCard>

        <ChartCard wide title="Utilização da potência instalada, mês a mês" sub="Últimos 36 meses · produção ÷ (potência × horas do mês), a definição da REN" ask="utilizacao"
          legend={<Legend items={[{ label: 'Eólica', color: C.eolica }, { label: 'Solar', color: C.solar }, { label: 'Hídrica', color: C.hidrica }, { label: 'Gás natural', color: C.gas }]} />}>
          <UtilisationChart data={o.utilizacao} />
        </ChartCard>

        <section className="v-card is-wide">
          <header className="v-card-head">
            <div>
              <h3 className="v-card-title">Pontas de cada linha do balanço</h3>
              <p className="v-card-sub">Máximo de um quarto de hora desde 2023, a série quarto-horária do Data Hub, com a potência instalada em {mes(cap.m)}</p>
            </div>
          </header>
          <div className="v-table-wrap">
            <table className="v-table v-records">
              <thead><tr><th>Linha</th><th>Ponta, MW</th><th>Quando</th><th>Potência, MW</th><th>Ponta / potência</th></tr></thead>
              <tbody>
                {o.recordes.map(r => {
                  const p = installed(r.tipo, r);
                  const share = p ? (100 * r.mw) / p : null;
                  return (
                    <tr key={r.tipo}>
                      <td>
                        {r.tipo === 'CONSUMO_BOMBAGEM' ? 'Bombagem (consumo)' : r.rotulo}{' '}
                        {verified(r.tipo) ? <span className="v-pill is-good">Ponta histórica da REN</span> : null}
                      </td>
                      <td><b>{num(r.mw)}</b></td>
                      <td>{diaAno(r.dia)}, {r.hora}</td>
                      <td>{p ? num(p) : '—'}</td>
                      <td>{share != null ? <>{pct(share, 0)}<span className="v-bar-cell" aria-hidden><i style={{ width: `${Math.min(100, share)}%` }} /></span></> : '—'}</td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
          <footer className="v-card-foot">
            As linhas assinaladas coincidem com as pontas históricas que a REN publica; nas outras, o máximo pode ser anterior a 2023. A potência das baterias é a diferença entre o total e as tecnologias listadas.
          </footer>
        </section>

        <ChecksCard title="As pontas coincidem com as publicadas pela REN" checks={checks}
          sub="Calculadas no Snowflake a partir dos quartos de hora e comparadas com o balanço mensal da REN" />
      </div>
      <AreaProvenance meta={o.meta} />
    </div>
  );
}
