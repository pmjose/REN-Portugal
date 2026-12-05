import { useRede } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { IncidentsChart } from '../../charts/rede';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const minutes = (a: string, b: string) => Math.round((new Date(`${b}:00Z`).getTime() - new Date(`${a}:00Z`).getTime()) / 60_000);

export default function Incidentes() {
  const s = useRede();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const r = s.data;
  const page = r.paginas.incidentes;
  const f = page.factos;
  const n = (k: string) => factNum(f, k);
  const inc = r.incidentes;
  const last = inc[inc.length - 1];
  const prev = inc[inc.length - 2];
  const cause = r.causas.find(c => c.ano === last.ano);
  const chron = r.apagao;
  const span = chron.length > 1 ? minutes(chron[0].t, chron[chron.length - 1].t) : null;
  const blackout = (nome: string) => r.apagao_factos.find(x => x.nome.startsWith(nome));
  const enf = blackout('Energia não fornecida');
  const points = blackout('Pontos de entrega');
  const disc = r.discrepancias.filter(d => /Incidentes|reposição/i.test(d.tema));
  const sources = r.fontes.filter(x => ['QS25', 'EQ25', 'EFR', 'RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={r.meta} published>Relatórios de qualidade de serviço da REN de 2021 a 2025 e a cronologia do apagão de 28 de abril de 2025 (REN, ERSE e ENTSO-E)</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis is-four">
        <Kpi label="Incidentes com impacto na RNT" scope={String(last.ano)} value={num(last.total)}
          delta={{ text: `${prev.ano}: ${num(prev.total)}`, tone: 'neutral' }}
          note={`${num(last.origem_mat)} com origem na rede de muito alta tensão, ${num(last.origem_at)} na alta tensão da RNT e ${num(last.externas)} em redes externas`} />
        <Kpi label="Defeitos por 100 km de linha" scope={`${last.ano}, linhas aéreas`} value={num(last.defeitos_100km, 2)}
          delta={{ text: `${prev.ano}: ${num(prev.defeitos_100km, 2)}`, tone: last.defeitos_100km <= prev.defeitos_100km ? 'good' : 'warn' }}
          note={`${inc[0].ano}: ${num(inc[0].defeitos_100km, 2)}`} />
        <Kpi label="Principal causa" scope={String(last.ano)} value={pct(cause?.pct)}
          delta={{ text: cause?.causa ?? '—', tone: 'neutral' }}
          note={cause ? <>Dos incidentes com repercussão na RNT, segundo a REN <SourceLink url={cause.url} /></> : undefined} />
        <Kpi label="Reposição depois do apagão" scope="28 de abril de 2025, hora de Lisboa" value={span != null ? `${Math.floor(span / 60)} h ${span % 60} min` : '—'}
          delta={{ text: `Das ${chron[0]?.t.slice(11)} às ${chron[chron.length - 1]?.t.slice(11)}`, tone: 'neutral' }}
          note={`${num(points?.valor)} pontos de entrega interrompidos · ${num(enf?.valor, 1)} MWh não fornecidos (${num(n('apagao_duracao_publicada_pela_entsoe_horas'))} horas, segundo a ENTSO-E)`} />
      </div>

      <div className="v-grid">
        <ChartCard title="Incidentes por origem" sub={`${inc[0].ano} a ${last.ano} · número de incidentes e, à direita, defeitos por 100 km de linha aérea`} ask="incidentes"
          legend={<Legend items={[{ label: 'Rede de muito alta tensão', color: C.alerta }, { label: 'Alta tensão da RNT', color: C.gas }, { label: 'Redes externas', color: C.anterior }, { label: 'Defeitos por 100 km', color: C.hidrica }]} />}>
          <IncidentsChart data={inc} />
        </ChartCard>

        <section className="v-card">
          <header className="v-card-head">
            <div>
              <h3 className="v-card-title">A principal causa, ano a ano</h3>
              <p className="v-card-sub">Nas palavras de cada relatório de qualidade de serviço da REN</p>
            </div>
          </header>
          <div className="v-table-wrap">
            <table className="v-table v-causes">
              <thead><tr><th>Ano</th><th>Causa</th><th>Parte</th><th>Citação</th></tr></thead>
              <tbody>
                {[...r.causas].sort((a, b) => b.ano - a.ano).map(c => (
                  <tr key={c.ano}>
                    <td><b>{c.ano}</b></td><td>{c.causa}</td><td>{pct(c.pct)}{c.n != null ? ` (${num(c.n)})` : ''}</td>
                    <td><q>{c.citacao}</q> <SourceLink url={c.url} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>

        <ChartCard wide title="A reposição do sistema depois do apagão" sub="28 de abril de 2025, hora de Lisboa · cada passo como o descrevem a REN, a ERSE e a ENTSO-E" ask="apagao"
          foot="A ENTSO-E não identifica as centrais no relatório («HPP 1-Centro», «CCGT 1-Norte»). As horas do relatório da ENTSO-E estão aqui em hora de Lisboa.">
          <ol className="v-timeline">
            {chron.map((e, i) => (
              <li key={e.t + e.fonte} className={i === chron.length - 1 ? 'is-last' : undefined}>
                <time dateTime={e.t}>{e.t.slice(11)}</time>
                <div>{e.evento}<small>{e.fonte} <SourceLink url={e.url} /></small></div>
              </li>
            ))}
          </ol>
        </ChartCard>

        <DiscrepancyCard title="Incidentes de 2021 e hora da reposição, fonte a fonte" items={disc} wide />
      </div>
      <AreaProvenance meta={r.meta} sources={sources} />
    </div>
  );
}
