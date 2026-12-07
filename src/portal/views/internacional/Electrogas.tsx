import { useInternacional } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { INDICATOR, PERIOD } from '../../charts/empresa-series';
import { BarsChart } from '../../charts/distribuicao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const STAKE = [{ key: 'resultado', label: 'Resultado apropriado pela REN', color: INDICATOR.valor }, { key: 'dividendos', label: 'Dividendos atribuídos', color: INDICATOR.dividendos }];
const NINE = [{ key: 'a', label: 'Janeiro a setembro de 2025', color: PERIOD.anterior }, { key: 'b', label: 'Janeiro a setembro de 2026', color: PERIOD.atual }];

export default function Electrogas() {
  const s = useInternacional();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.electrogas;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const share = pub('INT_EG_PCT'), km = pub('INT_EG_KM_CERCA_DE'), bcm = pub('INT_EG_BCM'), res = pub('INT_EG_RESULTADO_2025'), e9 = pub('INT_EG_EBITDA_9M26'), noint = pub('INT_EG_INTERRUPCOES');
  const owners = d.acionistas.filter(a => a.empresa === 'Electrogas').map(a => ({ label: a.acionista, valor: a.pct, color: a.acionista === 'REN' ? C.hidrica : C.anterior }));
  const serie = (ind: string, ano: number) => d.series.find(x => x.empresa === 'Electrogas' && x.indicador === ind && x.ano === ano)?.valor ?? null;
  const stake = [2023, 2024, 2025].map(ano => ({ label: String(ano), resultado: serie('Resultado apropriado pela REN', ano), dividendos: serie('Dividendos atribuídos', ano) }));
  const nine = d.chile_9m.filter(c => c.empresa === 'Electrogas').map(c => ({ label: c.indicador, a: c.v9m25, b: c.v9m26 }));
  const checks = d.verificacao.filter(c => c.pagina === 'Electrogas · Chile');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'internacional/electrogas');
  const sources = d.fontes.filter(x => ['RI25', 'RI24', 'R9M26'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A participação de 42,5% na Electrogas, que transporta gás no centro do Chile: os acionistas, o gás transportado e o que rende à REN</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Participação da REN na Electrogas" scope="Desde fevereiro de 2017" value={pct(share?.valor, 1)}
          delta={{ text: `Comprada por ${num(factNum(f, 'aquisicao_em_fevereiro_de_2017_milhoes_eur'))} M€`, tone: 'neutral' }}
          note={share ? <>Relatório Integrado 2025 <SourceLink url={share.url} /></> : undefined} />
        <Kpi label="Gasoduto reversível" scope="Centro do Chile" value={`cerca de ${num(km?.valor)}`} unit="km"
          delta={{ text: 'Liga o terminal de GNL de Quintero a Santiago e ao gasoduto GasAndes', tone: 'neutral' }}
          note={km ? <>Contratos firmes de transporte, sem risco de volume <SourceLink url={km.url} /></> : undefined} />
        <Kpi label="Gás transportado por ano" scope="Média dos últimos quatro anos" value={num(bcm?.valor, 1)} unit="bcm"
          delta={{ text: `${num(factNum(f, 'gas_transportado_por_ano_media_dos_ultimos_quatro_anos_relatorio_integrado_2024_bcm'), 1)} bcm no Relatório Integrado 2024`, tone: 'neutral' }}
          note={bcm ? <>Relatório Integrado 2025 <SourceLink url={bcm.url} /></> : undefined} />
        <Kpi label="Resultado apropriado pela REN" scope="2025 · 42,5% do resultado" value={num(res?.valor)} unit="mil €"
          delta={{ text: `Menos ${pct(factNum(f, 'reducao_dos_proveitos_da_participacao_2025_pct'), 1)} do que em 2024`, tone: 'neutral' }}
          note={res ? <>Contas consolidadas, participações em associadas <SourceLink url={res.url} /></> : undefined} />
        <Kpi label="EBITDA da Electrogas" scope="Janeiro a setembro de 2026 · a 100%" value={num(e9?.valor, 1)} unit="M€"
          delta={{ text: `${num(factNum(f, 'ebitda_da_electrogas_a_100_pct_de_janeiro_a_setembro_de_2025_milhoes_eur'), 1)} M€ no mesmo período de 2025`, tone: 'neutral' }}
          note={e9 ? <>A parte da REN no EBITDA do Grupo: {num(factNum(f, 'contribuicao_da_electrogas_para_o_ebitda_de_janeiro_a_setembro_de_2026_milhoes_eur'), 1)} M€ <SourceLink url={e9.url} /></> : undefined} />
        <Kpi label="Interrupções no transporte de gás" scope="Electrogas · 2025" value={num(noint?.valor)}
          delta={{ text: 'Tal como em anos anteriores', tone: 'neutral' }}
          note={noint ? <>Relatório Integrado 2025 <SourceLink url={noint.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Quem detém a Electrogas" ask="electrogas-acionistas" sub="% do capital"
          foot={<>A ENAP é integralmente detida pelo Estado chileno. Relatório Integrado 2025 <SourceLink url={d.acionistas.find(a => a.empresa === 'Electrogas' && a.acionista === 'Colbún')?.url ?? ''} /></>}>
          <BarsChart data={owners} unit="%" digits={1} />
        </ChartCard>

        <ChartCard title="A participação nas contas da REN" ask="electrogas-participacao" sub="Mil euros por ano: a parte da REN no resultado e os dividendos atribuídos"
          legend={<Legend items={STAKE.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Relatórios Integrados 2024 e 2025, participações em associadas <SourceLink url={res?.url ?? ''} /></>}>
          <GroupedChart data={stake} series={STAKE} unit="mil €" digits={0} />
        </ChartCard>

        <ChartCard title="A Electrogas de janeiro a setembro" sub="M€ a 100%: as receitas e o EBITDA da empresa inteira"
          legend={<Legend items={NINE.map(n => ({ label: n.label, color: n.color }))} />}
          foot={<>O EBITDA subiu com as tarifas, segundo a REN. Relatório de resultados 9M26 <SourceLink url={d.chile_9m.find(c => c.empresa === 'Electrogas')?.url ?? ''} /></>}>
          <GroupedChart data={nine} series={NINE} unit="M€" height={220} />
        </ChartCard>

        <ChecksCard title="A parte da REN é 42,5% do resultado" checks={checks}
          sub="Os acionistas somam 100%, e o resultado apropriado é 42,5% do resultado líquido da Electrogas" />
        <DiscrepancyCard title="Os dividendos de 2025, nas contas" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
