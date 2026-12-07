import { useInternacional } from '../../data/store';
import { factNum, factStr, mesNome, num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { PERIOD } from '../../charts/empresa-series';
import { BarsChart } from '../../charts/distribuicao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const YEARS = [{ key: 'a', label: '2024', color: PERIOD.anterior }, { key: 'b', label: '2025', color: PERIOD.atual }];
const NINE = [{ key: 'a', label: 'Janeiro a setembro de 2025', color: PERIOD.anterior }, { key: 'b', label: 'Janeiro a setembro de 2026', color: PERIOD.atual }];
const SHORT: Record<string, string> = { 'Proveitos de Transporte de Energia Elétrica': 'Transporte', 'Outros proveitos': 'Outros proveitos', 'TPE (capitalizados no Investimento)': 'TPE', OPEX: 'OPEX', 'Provisões': 'Provisões', Imparidades: 'Imparidades' };

export default function Transemel() {
  const s = useInternacional();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.transemel;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const km = pub('INT_TM_KM'), subs = pub('INT_TM_SUBESTACOES'), ebitda = pub('INT_EBITDA_2025'), e9 = pub('INT_TM_EBITDA_9M26'), disp = pub('INT_TM_DISPONIBILIDADE'), inv = pub('INT_TM_INV_MAIS_DE');
  const when = (a: (typeof d.aquisicoes)[number]) => (a.precisao === 'mes' ? `${mesNome(a.dia)} de ${a.dia.slice(0, 4)}` : `${Number(a.dia.slice(8))} de ${mesNome(a.dia)} de ${a.dia.slice(0, 4)}`);
  const buys = d.aquisicoes.map(a => ({ label: a.ativo, valor: a.meur, color: a.empresa === 'Electrogas' ? C.gas : C.hidrica, nota: when(a) }));
  const lines = d.ebitda.map(e => ({ label: SHORT[e.rubrica] ?? e.rubrica, a: e.v2024, b: e.v2025 }));
  const nine = d.chile_9m.filter(c => c.empresa === 'Transemel e Tensa').map(c => ({ label: c.indicador, a: c.v9m25, b: c.v9m26 }));
  const checks = d.verificacao.filter(c => c.pagina === 'Transemel · Chile');
  const sources = d.fontes.filter(x => ['RI25', 'R9M26'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A Transemel, o transporte de eletricidade da REN no Chile: a rede, as aquisições de 2025, as concessões e o EBITDA</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Linhas de transmissão no Chile" scope="Transemel · 2025" value={`cerca de ${num(km?.valor)}`} unit="km"
          delta={{ text: `Cerca de ${num(factNum(f, 'linhas_da_transemel_ate_2024_cerca_de_km'))} km até 2024; a Tensa trouxe ${num(factNum(f, 'linhas_da_tensa_km'))} km`, tone: 'neutral' }}
          note={km ? <>Com a Tensa e o portfólio comprado em setembro de 2025 <SourceLink url={km.url} /></> : undefined} />
        <Kpi label="Subestações da Transemel" scope="Norte e centro do Chile" value={num(subs?.valor)}
          delta={{ text: `Presença em ${num(factNum(f, 'regioes_do_chile_com_presenca_da_transemel_n'))} regiões do Chile`, tone: 'neutral' }}
          note={subs ? <>Relatório Integrado 2025 <SourceLink url={subs.url} /></> : undefined} />
        <Kpi label="EBITDA dos negócios internacionais" scope="2025 · Relatório Integrado" value={num(ebitda?.valor, 1)} unit="M€"
          delta={{ text: `Mais ${pct(factNum(f, 'crescimento_do_ebitda_internacional_2025_pct'), 1)} do que em 2024`, tone: 'neutral' }}
          note={ebitda ? <>Transemel, Tensa e a participação na Electrogas <SourceLink url={ebitda.url} /></> : undefined} />
        <Kpi label="EBITDA da Transemel e da Tensa" scope="Janeiro a setembro de 2026 · 100%" value={num(e9?.valor, 1)} unit="M€"
          delta={{ text: `${num(factNum(f, 'ebitda_da_transemel_de_janeiro_a_setembro_de_2025_milhoes_eur'), 1)} M€ no mesmo período de 2025`, tone: 'neutral' }}
          note={e9 ? <>O Chile pesou {pct(factNum(f, 'peso_do_chile_no_ebitda_de_janeiro_a_setembro_de_2026_pct'), 1)} do EBITDA do Grupo <SourceLink url={e9.url} /></> : undefined} />
        <Kpi label="Disponibilidade dos ativos" scope="Transemel · 2025" value={pct(disp?.valor, 2)}
          delta={{ text: `Cerca de ${pct(factNum(f, 'receitas_reguladas_cerca_de_pct'), 0)} das receitas são reguladas`, tone: 'neutral' }}
          note={disp ? <>Sem acidentes nas equipas internas nem nas subcontratadas <SourceLink url={disp.url} /></> : undefined} />
        <Kpi label="Investimento nas novas concessões" scope={`Conclusão ${factStr(f, 'conclusao_das_concessoes_texto')}`} value={`mais de ${num(inv?.valor)}`} unit="M$"
          delta={{ text: `${num(factNum(f, 'concessoes_adjudicadas_de_2022_a_2025_n'))} concessões e ${num(factNum(f, 'subestacoes_a_construir_nas_concessoes_n'))} subestações adjudicadas de 2022 a 2025`, tone: 'neutral' }}
          note={inv ? <>Em milhões de dólares <SourceLink url={inv.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As aquisições da REN no Chile" ask="aquisicoes-chile" sub="M€ pagos em cada aquisição, de 2017 a 2025"
          legend={<Legend items={[{ label: 'Transporte de eletricidade (Transemel)', color: C.hidrica }, { label: 'Transporte de gás (Electrogas)', color: C.gas }]} />}
          foot={<>Na transmissão elétrica, o valor de aquisição publicado é de {num(pub('INT_TM_TOTAL_AQ')?.valor)} M€. Relatório Integrado 2025 <SourceLink url={d.aquisicoes[0]?.url ?? ''} /></>}>
          <BarsChart data={buys} unit="M€" />
        </ChartCard>

        <ChartCard title="O EBITDA internacional, linha a linha" ask="ebitda-internacional" sub="M€ em 2024 e 2025; os custos são negativos"
          legend={<Legend items={YEARS.map(y => ({ label: y.label, color: y.color }))} />}
          foot={<>Transemel, Tensa e a participação na Electrogas. TPE: trabalhos para a própria empresa, capitalizados no investimento. Relatório Integrado 2025 <SourceLink url={d.ebitda[0]?.url ?? ''} /></>}>
          <GroupedChart data={lines} series={YEARS} unit="M€" />
        </ChartCard>

        <ChartCard title="A Transemel e a Tensa de janeiro a setembro" sub="M€ a 100%, nos primeiros nove meses de 2025 e de 2026"
          legend={<Legend items={NINE.map(n => ({ label: n.label, color: n.color }))} />}
          foot={<>A Tensa conta desde maio de 2025. Relatório de resultados 9M26 <SourceLink url={d.chile_9m[0]?.url ?? ''} /></>}>
          <GroupedChart data={nine} series={NINE} unit="M€" height={220} />
        </ChartCard>

        <ChartCard title="As concessões adjudicadas desde 2022" sub="Sete concessões, com conclusão prevista até meados de 2030">
          <ul className="v-rules">
            {d.concessoes.map(c => <li key={c.nome}><b>{c.tipo}.</b> {c.nome}</li>)}
          </ul>
        </ChartCard>

        <ChecksCard title="As aquisições e o EBITDA somam os totais" checks={checks}
          sub="As aquisições face ao valor publicado e as linhas do EBITDA internacional face ao total" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
