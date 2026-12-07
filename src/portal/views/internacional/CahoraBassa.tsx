import { useInternacional } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { INDICATOR } from '../../charts/empresa-series';
import { BarsChart } from '../../charts/distribuicao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const STAKE = [{ key: 'valor', label: 'Justo valor no fim do ano', color: INDICATOR.valor }, { key: 'dividendos', label: 'Dividendos', color: INDICATOR.dividendos }];

export default function CahoraBassa() {
  const s = useInternacional();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas['cahora-bassa'];
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const share = pub('INT_HCB_PCT'), prod = pub('INT_HCB_PROD_2025'), mw = pub('INT_HCB_MW'), jv = pub('INT_HCB_JV_2025'), div = pub('INT_HCB_DIV_2025'), cost = pub('INT_HCB_CUSTO');
  const serie = (ind: string, ano: number) => d.series.find(x => x.empresa === 'HCB' && x.indicador === ind && x.ano === ano)?.valor ?? null;
  const production = [2024, 2025].map(ano => ({ label: String(ano), gwh: serie('Produção', ano) }));
  const stake = [2023, 2024, 2025].map(ano => ({ label: String(ano), valor: serie('Justo valor da participação', ano), dividendos: serie('Dividendos', ano) }));
  const owners = d.acionistas.filter(a => a.empresa === 'HCB').map(a => ({ label: a.acionista, valor: a.pct, color: a.acionista === 'REN' ? C.hidrica : C.anterior }));
  const checks = d.verificacao.filter(c => c.pagina === 'Cahora Bassa · Moçambique');
  const sources = d.fontes.filter(x => ['RI25', 'RI24'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A participação de 7,5% na Hidroeléctrica de Cahora Bassa, em Moçambique: a produção da barragem, o valor da participação e os dividendos</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Participação da REN na HCB" scope={`Desde ${factNum(f, 'participacao_desde_ano')} · financeira`} value={pct(share?.valor, 1)}
          delta={{ text: 'A REN integra o Conselho de Administração', tone: 'neutral' }}
          note={share ? <>Relatório Integrado 2025 <SourceLink url={share.url} /></> : undefined} />
        <Kpi label="Produção da HCB" scope="2025 · central inteira" value={num(prod?.valor)} unit="GWh"
          delta={{ text: `Menos ${pct(factNum(f, 'reducao_da_producao_2025_pct'), 0)} do que em 2024`, tone: 'neutral' }}
          note={prod ? <>Condições hidrológicas menos favoráveis e manutenções programadas, segundo a REN <SourceLink url={prod.url} /></> : undefined} />
        <Kpi label="Capacidade instalada" scope="Central de Cahora Bassa" value={num(mw?.valor)} unit="MW"
          delta={{ text: `Cerca de ${num(factNum(f, 'linhas_em_corrente_continua_cerca_de_km'))} km de linhas em corrente contínua`, tone: 'neutral' }}
          note={mw ? <>Na província de Tete, no centro-oeste de Moçambique <SourceLink url={mw.url} /></> : undefined} />
        <Kpi label="Justo valor da participação" scope="Fim de 2025 · contas da REN" value={num(jv?.valor)} unit="mil €"
          delta={{ text: `${num(factNum(f, 'justo_valor_da_participacao_fim_de_2024_mil_eur'))} mil € no fim de 2024`, tone: 'neutral' }}
          note={jv ? <>Por uma abordagem do rendimento <SourceLink url={jv.url} /></> : undefined} />
        <Kpi label="Dividendos da HCB" scope="2025" value={num(div?.valor)} unit="mil €"
          delta={{ text: `${num(factNum(f, 'dividendos_da_hcb_2024_mil_eur'))} mil € em 2024`, tone: 'neutral' }}
          note={div ? <>Relatório Integrado 2025, dividendos por entidade <SourceLink url={div.url} /></> : undefined} />
        <Kpi label="Custo de aquisição" scope="A participação de 7,5%" value={num(cost?.valor)} unit="mil €"
          delta={{ text: 'Registada pelo custo e depois pelo justo valor', tone: 'neutral' }}
          note={cost ? <>Relatório Integrado 2025 <SourceLink url={cost.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="A produção da HCB, 2024 e 2025" ask="hcb-producao" sub="GWh produzidos pela central inteira"
          foot={<>Relatórios Integrados 2024 e 2025 <SourceLink url={prod?.url ?? ''} /></>}>
          <GroupedChart data={production} series={[{ key: 'gwh', label: 'Produção', color: C.hidrica }]} unit="GWh" digits={0} height={220} />
        </ChartCard>

        <ChartCard title="O justo valor e os dividendos" ask="hcb-participacao" sub="Mil euros, de 2023 a 2025"
          legend={<Legend items={STAKE.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>A participação foi registada inicialmente pelo custo de aquisição, {num(cost?.valor)} mil euros. Relatórios Integrados 2024 e 2025 <SourceLink url={jv?.url ?? ''} /></>}>
          <GroupedChart data={stake} series={STAKE} unit="mil €" digits={0} />
        </ChartCard>

        <ChartCard title="Quem detém a HCB" sub="% do capital"
          foot={<>Relatório Integrado 2025 <SourceLink url={d.acionistas.find(a => a.empresa === 'HCB')?.url ?? ''} /></>}>
          <BarsChart data={owners} unit="%" digits={1} />
        </ChartCard>

        <ChecksCard title="Os acionistas e os dois relatórios" checks={checks}
          sub="As participações somam 100%, a variação da produção recalculada, e 2024 igual nos dois Relatórios Integrados" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
