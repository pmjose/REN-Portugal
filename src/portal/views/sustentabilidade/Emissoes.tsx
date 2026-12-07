import { useSustentabilidade } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { SCOPE, TARGET } from '../../charts/empresa-series';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const SCOPES = [{ key: 'a1', label: 'Âmbito 1', color: SCOPE.ambito1 }, { key: 'a2', label: 'Âmbito 2', color: SCOPE.ambito2 }, { key: 'a3', label: 'Âmbito 3', color: SCOPE.ambito3 }];
const TARGETS = [{ key: 'base', label: 'Ano base', color: TARGET.base }, { key: 'v2025', label: '2025', color: TARGET.atual }, { key: 'meta', label: 'Meta de 2030', color: TARGET.meta }];
const GO = [{ key: 'sem', label: 'Sem Garantias de Origem', color: C.anterior }, { key: 'com', label: 'Com Garantias de Origem', color: C.hidrica }];

export default function Emissoes() {
  const s = useSustentabilidade();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.emissoes;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const a12 = pub('SUS_A12_2025'), a1 = pub('SUS_A1_2025'), a2 = pub('SUS_A2_2025'), a3 = pub('SUS_A3_2025'), go = pub('SUS_GO_MWH'), fe = pub('SUS_FE_2025');
  const years = d.emissoes.map(e => ({ label: String(e.ano), a1: e.ambito1, a2: e.ambito2, a3: e.ambito3 }));
  const targets = d.metas.filter(m => m.compromisso.startsWith('Âmbito')).map(m => ({ label: `${m.compromisso} (base ${m.ano_base})`, base: m.base, v2025: m.valor_2025, meta: m.meta }));
  const guarantees = d.emissoes.filter(e => e.ano >= 2024).map(e => ({ label: String(e.ano), sem: e.ambito2_sem_go, com: e.ambito2 }));
  const checks = d.verificacao.filter(c => c.pagina === 'Emissões');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'sustentabilidade/emissoes');
  const sources = d.fontes.filter(x => ['RI25', 'R9M26'].includes(x.id));
  const down = (k: string) => pct(Math.abs(factNum(f, k) ?? 0), 0);

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>As emissões de gases com efeito de estufa do Grupo REN de 2023 a 2025, por âmbito, e as metas para 2030</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Emissões de âmbitos 1 e 2" scope="2025 · market-based" value={num(a12?.valor)} unit="tCO2eq"
          delta={{ text: `Menos ${down('ambitos_1_e_2_em_2025_face_a_2019_pct')} do que em 2019, o ano base`, tone: 'neutral' }}
          note={a12 ? <>{num(factNum(f, 'emissoes_de_ambitos_1_e_2_2024_tco2eq'))} tCO2eq em 2024 <SourceLink url={a12.url} /></> : undefined} />
        <Kpi label="Emissões de âmbito 1" scope="2025 · emissões diretas" value={num(a1?.valor)} unit="tCO2eq"
          delta={{ text: `Menos ${num(factNum(f, 'reducao_do_ambito_1_em_2025_tco2eq'))} tCO2eq do que em 2024`, tone: 'neutral' }}
          note={a1 ? <>Sobretudo com menos metano e menos combustível na frota, segundo a REN <SourceLink url={pub('SUS_A1_VAR')?.url ?? a1.url} /></> : undefined} />
        <Kpi label="Emissões de âmbito 2" scope="2025 · com Garantias de Origem" value={num(a2?.valor)} unit="tCO2eq"
          delta={{ text: `Mais ${num(factNum(f, 'aumento_do_ambito_2_em_2025_tco2eq'))} tCO2eq do que em 2024`, tone: 'neutral' }}
          note={a2 ? <>O apagão de 28 de abril levou a mais produção a gás natural, segundo a REN <SourceLink url={pub('SUS_A2_VAR')?.url ?? a2.url} /></> : undefined} />
        <Kpi label="Emissões de âmbito 3" scope="2025 · cadeia de valor" value={num(a3?.valor)} unit="tCO2eq"
          delta={{ text: `Menos ${down('ambito_3_em_2025_face_a_2021_pct')} do que em 2021, o ano base`, tone: 'neutral' }}
          note={a3 ? <>Relatório Integrado 2025 <SourceLink url={a3.url} /></> : undefined} />
        <Kpi label="Garantias de Origem" scope="Compradas em 2025" value={num(go?.valor)} unit="MWh"
          delta={{ text: `Neutralizaram ${num(factNum(f, 'emissoes_neutralizadas_por_garantias_de_origem_2025_tco2eq'))} tCO2eq`, tone: 'neutral' }}
          note={go ? <>Sem elas, o âmbito 2 seria de {num(factNum(f, 'emissoes_de_ambito_2_sem_garantias_de_origem_2025_tco2eq'))} tCO2eq <SourceLink url={go.url} /></> : undefined} />
        <Kpi label="Fator de emissão da RNT" scope="2025 · energia transportada" value={num(fe?.valor)} unit="gCO2/kWh"
          delta={{ text: 'Subiu com mais produção a gás natural, segundo a REN', tone: 'neutral' }}
          note={fe ? <>O valor de 2024 não é o mesmo no texto e no quadro do relatório <SourceLink url={fe.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As emissões por âmbito, 2023 a 2025" ask="emissoes-ambitos" sub="tCO2eq em cada ano; o âmbito 2 é market-based, com as Garantias de Origem"
          legend={<Legend items={SCOPES.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Relatório Integrado 2025, pegada carbónica <SourceLink url={d.emissoes[0]?.url ?? ''} /></>}>
          <GroupedChart data={years} series={SCOPES} unit="tCO2eq" digits={0} />
        </ChartCard>

        <ChartCard title="Os âmbitos face às metas de 2030" ask="emissoes-metas" sub="tCO2eq no ano base, em 2025 e na meta de 2030"
          legend={<Legend items={TARGETS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Compromissos: {pct(pub('SUS_META_A12_PCT')?.valor, 0)} nos âmbitos 1 e 2 face a 2019 e {pct(pub('SUS_META_A3_PCT')?.valor, 0)} no âmbito 3 face a 2021. Relatório Integrado 2025 <SourceLink url={d.metas[0]?.url ?? ''} /></>}>
          <GroupedChart data={targets} series={TARGETS} unit="tCO2eq" digits={0} />
        </ChartCard>

        <ChartCard title="O âmbito 2 com e sem Garantias de Origem" sub="tCO2eq em 2024 e 2025"
          legend={<Legend items={GO.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>As perdas e o autoconsumo da RNT contam sempre pelo fator de emissão da rede (location-based), segundo o relatório. Relatório Integrado 2025 <SourceLink url={pub('SUS_A2_SEM_GO_2025')?.url ?? ''} /></>}>
          <GroupedChart data={guarantees} series={GO} unit="tCO2eq" digits={0} height={220} />
        </ChartCard>

        <ChecksCard title="Os âmbitos somam os totais publicados" checks={checks}
          sub="Os âmbitos face aos totais de cada ano, as variações do texto face ao quadro e o desempenho face às metas, recalculados" />
        <DiscrepancyCard title="As emissões, no texto e nos quadros" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
