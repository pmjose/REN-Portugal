import { useInvestimento } from '../../data/store';
import { factNum, factStr, num, pct } from '../../data/fmt';
import type { InvSegment } from '../../data/types';
import { SegmentsChart, TargetsChart, type SegmentRow } from '../../charts/investimento';
import { SEGMENTS } from '../../charts/investimento-series';
import { BarsChart } from '../../charts/distribuicao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const LABEL: Record<string, string> = { '2023': '2023', '2024': '2024', '2025': '2025', '9M2025': 'Jan.–set. 2025', '9M2026': 'Jan.–set. 2026' };
const ALL: InvSegment[] = ['ELETRICIDADE', 'GAS_TRANSPORTE', 'GAS_DISTRIBUICAO', 'INTERNACIONAL', 'OUTROS'];
const DOMESTIC: InvSegment[] = ['ELETRICIDADE', 'GAS_TRANSPORTE', 'GAS_DISTRIBUICAO'];

export default function Realizado() {
  const s = useInvestimento();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.realizado;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const rows = (periods: string[], field: 'capex' | 'transferencias'): SegmentRow[] => periods.map(p => {
    const r: SegmentRow = { periodo: p, label: LABEL[p] ?? p };
    for (const c of d.capex.filter(x => x.periodo === p)) {
      const v = c[field];
      if (v != null) r[c.segmento] = v;
    }
    return r;
  });
  const years = rows(['2023', '2024', '2025'], 'capex');
  const nine = rows(['9M2025', '9M2026'], 'capex');
  const transfers = rows(['2023', '2024', '2025', '9M2025', '9M2026'], 'transferencias');
  const capex = pub('CAPEX_2025'), transf = pub('TRANSF_2025'), n9 = pub('CAPEX_9M26'), chile = pub('CAPEX_CHILE'), meta = pub('META_ELEC_2025'), linhas = pub('CAPEX_NOVAS_LINHAS');
  const types = [
    { id: 'CAPEX_NOVAS_LINHAS', label: 'Novas linhas' }, { id: 'CAPEX_SUBESTACOES', label: 'Subestações novas e ampliações' },
    { id: 'CAPEX_REMOD_SUB', label: 'Remodelação em subestações' }, { id: 'CAPEX_REMOD_LINHAS', label: 'Remodelação de linhas' },
    { id: 'CAPEX_SI_ELEC', label: 'Sistemas de informação' }, { id: 'CAPEX_OUTROS_ELEC', label: 'Outros projetos' },
  ].map(t => ({ label: t.label, valor: pub(t.id)?.valor ?? 0, color: C.hidrica }));
  const projects = [
    { id: 'ES_RIBEIRA_CARRAPATELO', label: 'Linha Ribeira de Pena - Carrapatelo, 400 kV' }, { id: 'ES_PONTE_LIMA', label: 'Subestação de Ponte de Lima, instalação inicial' },
    { id: 'ES_ESTREMOZ_ALANDROAL', label: 'Linha Estremoz - Alandroal' }, { id: 'ES_CARRAPATELO_ESTARREJA', label: 'Linha Carrapatelo - Estarreja 3' },
  ].map(t => ({ label: t.label, valor: pub(t.id)?.valor ?? 0, color: C.prev }));
  const targets = [
    { label: 'Eletricidade', min: pub('META_ELEC_MIN')?.valor ?? 0, max: pub('META_ELEC_MAX')?.valor ?? 0, valor: pub('META_ELEC_2025')?.valor ?? 0 },
    { label: 'Gás', min: pub('META_GAS_MIN')?.valor ?? 0, max: pub('META_GAS_MAX')?.valor ?? 0, valor: pub('META_GAS_2025')?.valor ?? 0 },
  ];
  const checks = d.verificacao.filter(c => c.pagina === 'Investimento realizado');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'investimento/realizado');
  const sources = d.fontes.filter(x => ['RI25', 'RI24', 'R9M26', 'N9M26'].includes(x.id));
  const legend = (keys: InvSegment[]) => <Legend items={SEGMENTS.filter(s => keys.includes(s.key)).map(s => ({ label: s.label, color: s.color }))} />;

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>O investimento do Grupo REN de 2023 a 2025 e de janeiro a setembro de 2026, por segmento</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Investimento do Grupo REN" scope="2025 · Relatório Integrado" value={num(capex?.valor, 1)} unit="M€"
          delta={{ text: `Mais ${pct(factNum(f, 'crescimento_do_investimento_2025_pct'), 1)} do que em 2024`, tone: 'neutral' }}
          note={chile ? <>Inclui {num(chile.valor, 1)} M€ da aquisição de ativos de transmissão no Chile <SourceLink url={chile.url} /></> : undefined} />
        <Kpi label="Transferências para a base de ativos" scope="2025 · investimento que entrou em exploração" value={num(transf?.valor, 1)} unit="M€"
          delta={{ text: `Mais ${pct(factNum(f, 'crescimento_das_transferencias_2025_pct'), 1)} do que em 2024`, tone: 'neutral' }}
          note={transf ? <>Eletricidade, transporte e distribuição de gás <SourceLink url={transf.url} /></> : undefined} />
        <Kpi label="Investimento de janeiro a setembro" scope="2026 · resultados de 11 de novembro" value={num(n9?.valor, 1)} unit="M€"
          delta={{ text: `Menos ${pct(factNum(f, 'descida_do_investimento_de_janeiro_a_setembro_de_2026_pct'), 1)} do que no mesmo período de 2025`, tone: 'neutral' }}
          note={n9 ? <>Atrasos no licenciamento e a recuperação depois da tempestade Kristin, segundo a REN <SourceLink url={n9.url} /></> : undefined} />
        <Kpi label="Eletricidade face ao plano estratégico" scope="2025 · investimento orgânico" value={num(meta?.valor)} unit="M€"
          delta={{ text: `Meta de ${num(factNum(f, 'meta_anual_eletricidade_minima_milhoes_eur'))} a ${num(factNum(f, 'meta_anual_eletricidade_maxima_milhoes_eur'))} M€ por ano: ${factStr(f, 'eletricidade_face_a_meta_texto')}`, tone: 'neutral' }}
          note={meta ? <>Plano estratégico 2024-2027, sem as aquisições no Chile <SourceLink url={meta.url} /></> : undefined} />
        <Kpi label="Gás face ao plano estratégico" scope="2025 · transporte e distribuição" value={num(factNum(f, 'investimento_organico_gas_2025_milhoes_eur'))} unit="M€"
          delta={{ text: `Meta de ${num(factNum(f, 'meta_anual_gas_minima_milhoes_eur'))} a ${num(factNum(f, 'meta_anual_gas_maxima_milhoes_eur'))} M€ por ano: ${factStr(f, 'gas_face_a_meta_texto')}`, tone: 'neutral' }}
          note={meta ? <>Plano estratégico 2024-2027 <SourceLink url={meta.url} /></> : undefined} />
        <Kpi label="Novas linhas" scope="2025 · eletricidade" value={num(linhas?.valor, 1)} unit="M€"
          delta={{ text: `E ${num(factNum(f, 'novas_subestacoes_e_ampliacoes_2025_milhoes_eur'), 1)} M€ em subestações novas e ampliações`, tone: 'neutral' }}
          note={linhas ? <>Com a nova interligação Minho-Galiza e a ligação Vieira do Minho - Ribeira de Pena - Feira <SourceLink url={linhas.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="O investimento por segmento, 2023 a 2025" ask="investimento-segmentos" sub="M€ em cada ano, segundo os Relatórios Integrados"
          legend={legend(ALL)}
          foot={<>Em 2025, o internacional inclui a aquisição de ativos no Chile. Relatórios Integrados 2024 e 2025 <SourceLink url={capex?.url ?? ''} /></>}>
          <SegmentsChart data={years} segments={ALL} />
        </ChartCard>

        <ChartCard title="De janeiro a setembro, 2025 e 2026" ask="investimento-9m" sub="M€ por segmento nos primeiros nove meses de cada ano"
          legend={legend(ALL)}
          foot={<>Relatório de resultados 9M26, quadro do anexo <SourceLink url={d.capex.find(c => c.periodo === '9M2026')?.url ?? ''} /></>}>
          <SegmentsChart data={nine} segments={ALL} />
        </ChartCard>

        <ChartCard title="O que entrou na base de ativos" sub="Transferências para a base de ativos por segmento, M€, nos anos e de janeiro a setembro"
          legend={legend(DOMESTIC)}
          foot={<>Só o negócio nacional. Relatórios Integrados e relatório de resultados 9M26 <SourceLink url={transf?.url ?? ''} /></>}>
          <SegmentsChart data={transfers} segments={DOMESTIC} />
        </ChartCard>

        <ChartCard title="As metas do plano estratégico e 2025" sub="Intervalo anual da meta (barra) e investimento orgânico de 2025 (losango), M€"
          foot={<>Plano estratégico 2024-2027. O valor de 2025 é só o orgânico, sem as aquisições no Chile <SourceLink url={meta?.url ?? ''} /></>}>
          <TargetsChart data={targets} />
        </ChartCard>

        <ChartCard title="A eletricidade em 2025, por tipo de projeto" sub="M€ investidos na rede de transporte de eletricidade"
          foot={<>Relatório Integrado 2025, principais projetos realizados <SourceLink url={pub('CAPEX_SI_ELEC')?.url ?? ''} /></>}>
          <BarsChart data={types} unit="M€" digits={1} />
        </ChartCard>

        <ChartCard title="Os maiores projetos que entraram em serviço em 2025" sub="M€ transferidos para a base de ativos, na eletricidade"
          foot={<>A Ponte de Lima permitirá a nova interligação a Espanha; a linha Estremoz - Alandroal alimenta o corredor ferroviário Sul - Évora - Caia. Relatório Integrado 2025 <SourceLink url={pub('ES_PONTE_LIMA')?.url ?? ''} /></>}>
          <BarsChart data={projects} unit="M€" digits={1} />
        </ChartCard>

        <ChecksCard title="Os segmentos somam os totais publicados" checks={checks}
          sub="A soma dos segmentos, em cada ano e de janeiro a setembro, comparada com os totais dos relatórios" />
        <DiscrepancyCard title="O investimento de 2024, nos relatórios" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
