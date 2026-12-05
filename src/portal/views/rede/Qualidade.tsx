import { useRede } from '../../data/store';
import { factNum, num, pct, qty } from '../../data/fmt';
import { AvailabilityChart } from '../../charts/rede';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

export default function Qualidade() {
  const s = useRede();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const r = s.data;
  const page = r.paginas.qualidade;
  const f = page.factos;
  const n = (k: string) => factNum(f, k);
  const ref = r.qualidade_factos.find(x => x.nome.startsWith('Valor de referência'));
  const since = r.qualidade_factos.find(x => x.nome.startsWith('Ano desde o qual'));
  const tieREN = r.apagao_factos.find(x => x.nome.startsWith('TIE imputado à REN'));
  const q25 = r.qualidade[r.qualidade.length - 1];
  const q24 = r.qualidade.find(x => x.ano === q25.ano - 1);
  const split = (ind: 'TIE_MIN' | 'ENF_MWH') => r.qualidade_causas.filter(x => x.indicador === ind).sort((a, b) => b.ano - a.ano);
  const tie = split('TIE_MIN');
  const enf = split('ENF_MWH');
  const years = tie.map(x => x.ano);
  const checks = r.verificacao.filter(c => /TIE|ENF|Disponibilidade/i.test(c.nome));
  const disc = r.discrepancias.filter(d => /TIE|disponibilidade/i.test(d.tema));
  const sources = r.fontes.filter(x => ['QS25', 'EQ25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={r.meta} published>Relatórios de qualidade de serviço de 2021 a 2025 da REN e da ERSE, com a separação entre causas próprias e eventos excecionais</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis is-four">
        <Kpi label="Disponibilidade combinada" scope={String(q25.ano)} value={pct(n('disponibilidade_combinada_2025_pct'), 2)}
          delta={{ text: `Referência da ERSE: ${pct(ref?.valor, 1)}`, tone: 'good' }}
          note={`Linhas ${pct(n('disponibilidade_linhas_2025_pct'), 2)} · transformadores ${pct(n('disponibilidade_transformadores_2025_pct'), 2)}`} />
        <Kpi label="TIE por causas próprias" scope={`${q25.ano}, ERSE`} value={qty(n('tie_2025_causas_proprias_min'))} unit="minutos"
          delta={{ text: tieREN ? `${num(tieREN.valor, 1)} segundos, segundo a REN` : '—', tone: 'good' }}
          note={`Total: ${qty(n('tie_2025_total_erse_min'))} minutos, quase todos do apagão de 28 de abril`} />
        <Kpi label="Energia não fornecida" scope={`${q25.ano}, ERSE`} value={qty(n('enf_2025_total_mwh'))} unit="MWh"
          delta={{ text: `Por causas próprias: ${qty(n('enf_2025_causas_proprias_mwh'))} MWh`, tone: 'neutral' }}
          note={q24 ? `${q24.ano}: ${qty(q24.enf_mwh)} MWh` : undefined} />
        <Kpi label="Padrões individuais de continuidade" scope="Pontos de entrega da RNT" value={since?.valor ? `Desde ${since.valor}` : '—'}
          delta={{ text: 'sem um único incumprimento', tone: 'good' }}
          note={since ? <>ERSE, relatório de {q25.ano} <SourceLink url={since.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Disponibilidade dos elementos da rede" sub={`${r.disponibilidade[0].ano} a ${q25.ano} · % do tempo em que linhas e transformadores estiveram disponíveis`} ask="disponibilidade"
          legend={<Legend items={[{ label: 'Combinada', ink: true }, { label: 'Linhas', color: C.hidrica }, { label: 'Transformadores', color: C.gas }, { label: 'Referência', color: C.alerta, dash: true }]} />}
          foot="A taxa combinada pesa 0,78 a disponibilidade das linhas e 0,22 a dos transformadores (ERSE).">
          <AvailabilityChart data={r.disponibilidade} reference={ref?.valor ?? null} />
        </ChartCard>

        <ChartCard title="TIE e energia não fornecida, ano a ano" sub="Separados entre causas próprias da REN e eventos excecionais, como a ERSE os classifica" ask="tie"
          foot="Destacados os anos com eventos excecionais. O de 2025 é o apagão de 28 de abril, com origem na rede espanhola (ERSE).">
          <div className="v-table-wrap">
            <table className="v-table v-balance v-quality">
              <thead>
                <tr><th /><th className="is-group" colSpan={2}>TIE, minutos</th><th className="is-group" colSpan={2}>ENF, MWh</th></tr>
                <tr><th>Ano</th><th className="is-num">Próprias</th><th className="is-num">Excecionais</th><th className="is-num">Próprias</th><th className="is-num">Excecionais</th></tr>
              </thead>
              <tbody>
                {years.map(y => {
                  const t = tie.find(x => x.ano === y);
                  const e = enf.find(x => x.ano === y);
                  return (
                    <tr key={y} className={(t?.excecionais ?? 0) > 0 ? 'is-l0' : undefined}>
                      <td>{y}</td>
                      <td className="is-num">{qty(t?.proprias)}</td><td className="is-num">{qty(t?.excecionais)}</td>
                      <td className="is-num">{qty(e?.proprias)}</td><td className="is-num">{qty(e?.excecionais)}</td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </ChartCard>

        <section className="v-card is-wide">
          <header className="v-card-head">
            <div>
              <h3 className="v-card-title">Indicadores gerais de continuidade de serviço</h3>
              <p className="v-card-sub">Os valores publicados pela REN em cada relatório anual, eventos excecionais incluídos</p>
            </div>
          </header>
          <div className="v-table-wrap">
            <table className="v-table v-balance">
              <thead><tr><th>Indicador</th>{r.qualidade.map(x => <th key={x.ano} className="is-num">{x.ano}</th>)}</tr></thead>
              <tbody>
                {([
                  ['ENF, energia não fornecida (MWh)', 'enf_mwh'], ['TIE, tempo de interrupção equivalente (minutos)', 'tie_min'],
                  ['SAIFI, interrupções por ponto de entrega', 'saifi'], ['SAIDI, duração por ponto de entrega (minutos)', 'saidi_min'],
                  ['SARI, duração média de cada interrupção (minutos)', 'sari_min'], ['MAIFI, interrupções breves por ponto de entrega', 'maifi'],
                  ['Taxa combinada de disponibilidade (%)', 'tcd_pct'],
                ] as const).map(([label, k]) => (
                  <tr key={k}><td>{label}</td>{r.qualidade.map(x => <td key={x.ano} className="is-num">{qty(x[k])}</td>)}</tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>

        <ChecksCard title="Os números coincidem entre as publicações" checks={checks}
          sub="Totais da ERSE somados a partir da separação entre causas próprias e eventos excecionais, e a disponibilidade do relatório da REN" />
        <DiscrepancyCard title="TIE e disponibilidade de 2025 nas várias publicações" items={disc} wide />
      </div>
      <AreaProvenance meta={r.meta} sources={sources} />
    </div>
  );
}
