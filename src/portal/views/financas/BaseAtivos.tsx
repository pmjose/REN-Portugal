import { useFinancas } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { BridgeChart, GroupedChart, type Step } from '../../charts/empresa';
import { INDICATOR, PERIOD } from '../../charts/empresa-series';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const NINE = [{ key: 'a', label: 'Janeiro a setembro de 2025', color: PERIOD.anterior }, { key: 'b', label: 'Janeiro a setembro de 2026', color: PERIOD.atual }];
const PERIOD_LABEL: Record<string, string> = { '9M2025': 'Jan.–set. 2025', '9M2026': 'Jan.–set. 2026' };

export default function BaseAtivos() {
  const s = useFinancas();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas['base-ativos'];
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const rab = pub('FIN_RAB_2025'), rab9 = pub('FIN_RAB_9M26'), ror = pub('FIN_ROR_EL_9M26'), yld = pub('FIN_YIELD_9M26'), totex = pub('FIN_PROV_TOTEX'), rem = pub('FIN_REM_RAB');
  const byBusiness = d.negocios.map(n => ({ label: n.negocio, a: n.rab_9m25, b: n.rab_9m26 }));
  const returns = [...d.negocios.map(n => ({ label: n.negocio, a: n.ror_9m25, b: n.ror_9m26 })),
    { label: 'Obrigações do Tesouro a 10 anos', a: factNum(f, 'rendimento_medio_das_obrigacoes_do_tesouro_a_10_anos_de_janeiro_a_setembro_de_2025_pct'), b: yld?.valor ?? null }];
  const group = [...d.anos.map(a => ({ label: String(a.ano), rab: a.rab_medio })), ...d.nove_meses.map(n => ({ label: PERIOD_LABEL[n.periodo] ?? n.periodo, rab: n.rab_medio }))];
  const lines = d.domestico.filter(x => x.nivel === 1);
  const domestic: Step[] = [...lines.map(x => ({ parcela: x.rubrica, meur: x.v2025, tipo: 'variacao' as const })),
    { parcela: 'EBITDA doméstico', meur: Math.round(10 * lines.reduce((t, x) => t + x.v2025, 0)) / 10, tipo: 'total' as const }];
  const checks = d.verificacao.filter(c => c.pagina === 'Base de ativos regulada');
  const sources = d.fontes.filter(x => ['RI25', 'R9M26'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A base de ativos regulada do Grupo REN e o seu retorno, de 2023 a setembro de 2026</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="RAB médio do Grupo" scope="2025 · a custos de referência" value={num(rab?.valor, 1)} unit="M€"
          delta={{ text: `Menos ${pct(factNum(f, 'reducao_do_rab_medio_2025_pct'), 1)} do que em 2024`, tone: 'neutral' }}
          note={rab ? <>Relatório Integrado 2025 <SourceLink url={rab.url} /></> : undefined} />
        <Kpi label="RAB médio de janeiro a setembro" scope="2026 · relatório de resultados" value={num(rab9?.valor, 1)} unit="M€"
          delta={{ text: `${num(factNum(f, 'rab_medio_de_janeiro_a_setembro_de_2025_milhoes_eur'), 1)} M€ no mesmo período de 2025`, tone: 'neutral' }}
          note={rab9 ? <>Eletricidade, transporte e distribuição de gás <SourceLink url={rab9.url} /></> : undefined} />
        <Kpi label="Retorno base do RAB na eletricidade" scope="Janeiro a setembro de 2026" value={pct(ror?.valor, 1)}
          delta={{ text: `${pct(factNum(f, 'retorno_base_do_rab_da_eletricidade_de_janeiro_a_setembro_de_2025_pct'), 1)} em 2025; ${pct(factNum(f, 'retorno_da_eletricidade_com_premio_de_janeiro_a_setembro_de_2026_pct'), 1)} nos ativos com prémio`, tone: 'neutral' }}
          note={ror ? <>Relatório de resultados 9M26 <SourceLink url={ror.url} /></> : undefined} />
        <Kpi label="Obrigações do Tesouro a 10 anos" scope="Rendimento médio, janeiro a setembro de 2026" value={pct(yld?.valor, 2)}
          delta={{ text: `${pct(factNum(f, 'rendimento_medio_das_obrigacoes_do_tesouro_a_10_anos_de_janeiro_a_setembro_de_2025_pct'), 2)} no mesmo período de 2025`, tone: 'neutral' }}
          note={yld ? <>O retorno base do RAB acompanha este rendimento <SourceLink url={yld.url} /></> : undefined} />
        <Kpi label="Proveitos de totex" scope="2025 · transporte de eletricidade" value={num(totex?.valor, 1)} unit="M€"
          delta={{ text: `Proveitos de ativos: ${num(factNum(f, 'proveitos_de_ativos_do_negocio_domestico_2025_milhoes_eur'), 1)} M€`, tone: 'neutral' }}
          note={totex ? <>Receita regulada da atividade de transporte de eletricidade <SourceLink url={totex.url} /></> : undefined} />
        <Kpi label="Remuneração do RAB" scope="2025 · nos proveitos de ativos" value={num(rem?.valor, 1)} unit="M€"
          delta={{ text: 'Sem o transporte de eletricidade, remunerado pelos proveitos de totex', tone: 'neutral' }}
          note={rem ? <>Relatório Integrado 2025, EBITDA doméstico <SourceLink url={rem.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="O RAB médio por negócio" ask="rab-negocios" sub="M€, de janeiro a setembro de 2025 e de 2026"
          legend={<Legend items={NINE.map(n => ({ label: n.label, color: n.color }))} />}
          foot={<>O RAB da eletricidade inclui ativos sem prémio, com prémio e terrenos. Relatório de resultados 9M26 <SourceLink url={d.negocios[0]?.url ?? ''} /></>}>
          <GroupedChart data={byBusiness} series={NINE} unit="M€" />
        </ChartCard>

        <ChartCard title="O retorno base do RAB e as obrigações a 10 anos" ask="retorno-rab" sub="%, de janeiro a setembro de 2025 e de 2026"
          legend={<Legend items={NINE.map(n => ({ label: n.label, color: n.color }))} />}
          foot={<>Na eletricidade, de outubro a setembro; no gás, de janeiro a dezembro. Relatório de resultados 9M26 <SourceLink url={yld?.url ?? ''} /></>}>
          <GroupedChart data={returns} series={NINE} unit="%" digits={2} />
        </ChartCard>

        <ChartCard title="O RAB médio do Grupo, de 2023 a 2026" sub="M€ em cada ano e de janeiro a setembro"
          foot={<>A custos de referência. Relatório Integrado 2025 e relatório de resultados 9M26 <SourceLink url={rab?.url ?? ''} /></>}>
          <GroupedChart data={group} series={[{ key: 'rab', label: 'RAB médio', color: INDICATOR.valor }]} unit="M€" />
        </ChartCard>

        <ChartCard title="O EBITDA doméstico de 2025, linha a linha" sub="M€: os proveitos sobem, os custos descem"
          foot={<>Os rendimentos e os gastos de construção anulam-se. Relatório Integrado 2025 <SourceLink url={d.domestico[0]?.url ?? ''} /></>}>
          <BridgeChart data={domestic} />
        </ChartCard>

        <ChecksCard title="O Grupo soma os seus negócios" checks={checks}
          sub="O RAB dos três negócios face ao do Grupo, e o EBITDA doméstico recalculado das linhas do quadro" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
