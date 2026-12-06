import { useAtivos } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { ManagedChart, PlantedChart, SpeciesChart, type SpeciesRow } from '../../charts/ativos';
import { SPECIES_COLOUR } from '../../charts/ativos-series';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

export default function Vegetacao() {
  const s = useAtivos();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.vegetacao;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const v = (id: string) => pub(id)?.valor ?? 0;
  const managed = [
    { label: '2024', servidoes: v('ATV_VEG_2024_SERV'), proprias: v('ATV_VEG_2024_PROP') },
    { label: '2025', servidoes: v('ATV_VEG_2025_SERV'), proprias: v('ATV_VEG_2025_PROP') },
  ];
  const planted = [
    { label: '2024', acumulado: v('ATV_ARB_TOTAL_2024'), ano: v('ATV_ARB_2024') },
    { label: '2025', acumulado: v('ATV_ARB_TOTAL'), ano: v('ATV_ARB_2025') },
  ];
  const species = [...new Set([...d.especies].sort((a, b) => a.ord - b.ord).map(e => e.especie))];
  const shares: SpeciesRow[] = [2024, 2025].map(y => {
    const row: SpeciesRow = { label: String(y) };
    for (const e of d.especies.filter(x => x.ano === y)) row[e.especie] = e.pct;
    return row;
  });
  const veg = pub('ATV_VEG_2025'), resp = pub('ATV_VEG_RESP'), arb = pub('ATV_ARB_TOTAL'), meta = pub('ATV_META_PCT'), faixa = pub('ATV_SERVIDAO_45'), pdirg = pub('ATV_PDIRG_VEG');
  const checks = d.verificacao.filter(c => c.pagina === 'Vegetação e servidões');
  const sources = d.fontes.filter(x => ['RI25', 'RI24', 'PDIRG'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A vegetação que a REN gere nas faixas de servidão das linhas e dos gasodutos, e a arborização desde 2010</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Área com gestão da vegetação" scope="2025 · Relatório Integrado" value={num(veg?.valor)} unit="ha"
          delta={{ text: `${num(factNum(f, 'gestao_da_vegetacao_2024_ha'))} ha em 2024: mais ${pct(factNum(f, 'aumento_da_area_com_gestao_face_a_2024_pct_calculado'))} (cálculo nosso)`, tone: 'neutral' }}
          note={veg ? <>{num(factNum(f, 'em_faixas_de_servidao_2025_ha'))} ha em faixas de servidão <SourceLink url={veg.url} /></> : undefined} />
        <Kpi label="Vegetação à responsabilidade da REN" scope="Espaços florestais" value={`mais de ${num(resp?.valor, 1)}`} unit="mil ha"
          delta={{ text: `${num(factNum(f, 'faixas_de_servidao_em_espacos_florestais_pct'))}% das faixas de servidão estão em espaços florestais`, tone: 'neutral' }}
          note={resp ? <>Relatório Integrado 2025 <SourceLink url={resp.url} /></> : undefined} />
        <Kpi label="Área arborizada desde 2010" scope="2010 a 2025 · faixas de servidão" value={num(arb?.valor)} unit="ha"
          delta={{ text: `${num(meta?.valor)}% do objetivo de ${num(factNum(f, 'objetivo_de_area_plantada_de_2010_a_2025_ha'))} ha até 2025`, tone: 'neutral' }}
          note={arb ? <>Mais de {num(factNum(f, 'proprietarios_envolvidos_desde_2010_mais_de_mil'))} mil proprietários e mais de {num(factNum(f, 'arvores_plantadas_desde_2010_mais_de_milhoes'), 1)} milhões de árvores <SourceLink url={arb.url} /></> : undefined} />
        <Kpi label="Arborizados em 2025" scope="Faixas de servidão" value={num(factNum(f, 'arborizacao_2025_ha'))} unit="ha"
          delta={{ text: `Cerca de ${num(factNum(f, 'arborizacao_2024_cerca_de_ha'))} ha em 2024`, tone: 'neutral' }}
          note={`${num(factNum(f, 'medronheiro_na_area_arborizada_em_2025_pct'))}% com medronheiro e ${pct(factNum(f, 'sobreiro_e_azinheira_na_area_arborizada_em_2025_pct'))} com sobreiro e azinheira`} />
        <Kpi label="Faixa de servidão de uma linha" scope="Centrada no eixo da linha" value={num(faixa?.valor)} unit="m"
          delta={{ text: 'Definida com o traçado, depois do licenciamento', tone: 'neutral' }}
          note={faixa ? <>Relatório Integrado 2025 <SourceLink url={faixa.url} /></> : undefined} />
        <Kpi label="Vegetação no PDIRG para 2026-2030" scope="Proposta · a custos totais" value={num(pdirg?.valor, 1)} unit="M€"
          delta={{ text: `E ${num(factNum(f, 'gestao_integrada_da_vegetacao_proposta_no_pdirg_por_ano_em_2031_2035_milhoes_eur'), 1)} M€ por ano em 2031-2035`, tone: 'neutral' }}
          note={pdirg ? <>Gestão integrada da vegetação nos Projetos Base da rede de gás <SourceLink url={pdirg.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="A área com gestão da vegetação, 2024 e 2025" ask="vegetacao-anos" sub="Hectares geridos pela REN em cada ano"
          legend={<Legend items={[{ label: 'Faixas de servidão', color: C.prev }, { label: 'Propriedades das concessões', color: C.gas }]} />}
          foot={<>Relatórios Integrados 2024 e 2025 <SourceLink url={veg?.url ?? ''} /></>}>
          <ManagedChart data={managed} />
        </ChartCard>

        <ChartCard title="A arborização das faixas de servidão desde 2010" ask="arborizacao" sub="Área arborizada acumulada desde 2010, ha, face ao objetivo de 5 000 ha até 2025"
          foot={<>O de 2024 é «uma área aproximada de 461 ha». Relatórios Integrados 2024 e 2025 <SourceLink url={arb?.url ?? ''} /></>}>
          <PlantedChart data={planted} target={factNum(f, 'objetivo_de_area_plantada_de_2010_a_2025_ha') ?? 5000} />
        </ChartCard>

        <ChartCard wide title="As espécies plantadas em 2024 e 2025" sub="Percentagem da área arborizada em cada ano, por espécie"
          legend={<Legend items={species.map(e => ({ label: e === 'Carvalhos e outras folhosas autóctones' ? 'Carvalhos e outras folhosas' : e, color: SPECIES_COLOUR[e] ?? C.media }))} />}
          foot={<>Em 2024, «mais de 31%» com sobreiro e azinheira e 17% com carvalhos. Relatórios Integrados 2024 e 2025 <SourceLink url={d.especies.find(e => e.ano === 2025)?.url ?? ''} /></>}>
          <SpeciesChart data={shares} species={species} />
        </ChartCard>

        <ChecksCard title="As áreas somam os totais publicados" checks={checks}
          sub="As parcelas da gestão da vegetação, a arborização acumulada, o objetivo alcançado e as espécies de cada ano" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
