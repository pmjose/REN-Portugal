import { useFinancas } from '../../data/store';
import { factNum, factStr, num, pct } from '../../data/fmt';
import { BridgeChart, GroupedChart } from '../../charts/empresa';
import { INDICATOR, PERIOD } from '../../charts/empresa-series';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const YEARS = [
  { key: 'ebitda', label: 'EBITDA', color: INDICATOR.ebitda },
  { key: 'resultado', label: 'Resultado líquido', color: INDICATOR.resultado },
  { key: 'recorrente', label: 'Resultado líquido recorrente', color: INDICATOR.recorrente },
];
const NINE = [{ key: 'a', label: 'Janeiro a setembro de 2025', color: PERIOD.anterior }, { key: 'b', label: 'Janeiro a setembro de 2026', color: PERIOD.atual }];

export default function Resultados() {
  const s = useFinancas();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.resultados;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const ebitda = pub('FIN_EBITDA_2025'), rl = pub('FIN_RL_2025'), rlr = pub('FIN_RLR_2025'), e9 = pub('FIN_EBITDA_9M26'), r9 = pub('FIN_RL_9M26'), cese = pub('FIN_CESE_2025');
  const years = d.anos.map(a => ({ label: String(a.ano), ebitda: a.ebitda, resultado: a.resultado_liquido, recorrente: a.resultado_recorrente }));
  const business = d.negocios.map(n => ({ label: n.negocio, a: n.ebitda_9m25, b: n.ebitda_9m26 }));
  const checks = d.verificacao.filter(c => c.pagina === 'Resultados');
  const sources = d.fontes.filter(x => ['RI25', 'R9M26', 'N9M26'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>Os resultados do Grupo REN de 2023 a 2025 e de janeiro a setembro de 2026</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="EBITDA do Grupo REN" scope="2025 · Relatório Integrado" value={num(ebitda?.valor, 1)} unit="M€"
          delta={{ text: `Mais ${pct(factNum(f, 'crescimento_do_ebitda_2025_pct'), 1)} do que em 2024`, tone: 'neutral' }}
          note={ebitda ? <>Negócio doméstico {num(factNum(f, 'ebitda_do_negocio_domestico_2025_milhoes_eur'), 1)} M€ e internacional {num(factNum(f, 'ebitda_dos_negocios_internacionais_2025_milhoes_eur'), 1)} M€ <SourceLink url={ebitda.url} /></> : undefined} />
        <Kpi label="Resultado líquido do Grupo" scope="2025 · Relatório Integrado" value={num(rl?.valor, 1)} unit="M€"
          delta={{ text: `Mais ${pct(factNum(f, 'crescimento_do_resultado_liquido_2025_pct'), 1)} do que em 2024`, tone: 'neutral' }}
          note={rl ? <>{num(factNum(f, 'resultado_liquido_2024_milhoes_eur'), 1)} M€ em 2024 <SourceLink url={rl.url} /></> : undefined} />
        <Kpi label="Resultado líquido recorrente" scope="2025 · sem efeitos não recorrentes" value={num(rlr?.valor, 1)} unit="M€"
          delta={{ text: `Mais ${pct(factNum(f, 'crescimento_do_resultado_liquido_recorrente_2025_pct'), 1)} do que em 2024`, tone: 'neutral' }}
          note={rlr ? <>Relatório Integrado 2025 <SourceLink url={rlr.url} /></> : undefined} />
        <Kpi label="EBITDA de janeiro a setembro" scope="2026 · resultados de 11 de novembro" value={num(e9?.valor, 1)} unit="M€"
          delta={{ text: `Mais ${pct(factNum(f, 'crescimento_do_ebitda_de_janeiro_a_setembro_pct'), 1)} do que no mesmo período de 2025`, tone: 'neutral' }}
          note={e9 ? <>{num(factNum(f, 'ebitda_de_janeiro_a_setembro_de_2025_milhoes_eur'), 1)} M€ de janeiro a setembro de 2025 <SourceLink url={e9.url} /></> : undefined} />
        <Kpi label="Resultado líquido de janeiro a setembro" scope="2026 · resultados de 11 de novembro" value={num(r9?.valor, 1)} unit="M€"
          delta={{ text: `Mais ${pct(factNum(f, 'crescimento_do_resultado_liquido_de_janeiro_a_setembro_pct'), 1)} do que no mesmo período de 2025`, tone: 'neutral' }}
          note={r9 ? <>Com {factStr(f, 'razoes_do_resultado_de_janeiro_a_setembro_segundo_a_ren_texto')}, segundo a REN <SourceLink url={r9.url} /></> : undefined} />
        <Kpi label="Contribuição extraordinária sobre o setor" scope="CESE · 2025" value={num(cese?.valor, 1)} unit="M€"
          delta={{ text: `${num(factNum(f, 'cese_2024_milhoes_eur'), 1)} M€ em 2024`, tone: 'neutral' }}
          note={cese ? <>Contribuição Extraordinária sobre o Setor Energético <SourceLink url={cese.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="EBITDA e resultado líquido, 2023 a 2025" ask="resultados-anos" sub="M€ em cada ano, como o Relatório Integrado 2025 os publica"
          legend={<Legend items={YEARS.map(y => ({ label: y.label, color: y.color }))} />}
          foot={<>O Relatório Integrado 2025 reapresenta 2023 e 2024 <SourceLink url={d.anos[0]?.url ?? ''} /></>}>
          <GroupedChart data={years} series={YEARS} unit="M€" />
        </ChartCard>

        <ChartCard title="Do resultado líquido de 2024 ao de 2025" ask="resultado-ponte" sub="M€: o que subiu e o que desceu o resultado, segundo a REN"
          foot={<>As variações são as do Relatório Integrado 2025 <SourceLink url={d.ponte_resultado[1]?.url ?? ''} /></>}>
          <BridgeChart data={d.ponte_resultado} zoom />
        </ChartCard>

        <ChartCard title="O EBITDA dos negócios, de janeiro a setembro" sub="M€ nos três negócios em Portugal"
          legend={<Legend items={NINE.map(n => ({ label: n.label, color: n.color }))} />}
          foot={<>{factStr(f, 'segmento_outros_texto').replace(/^o /, 'O ')}. Relatório de resultados 9M26 <SourceLink url={d.negocios[0]?.url ?? ''} /></>}>
          <GroupedChart data={business} series={NINE} unit="M€" />
        </ChartCard>

        <ChecksCard title="Os resultados somam as suas parcelas" checks={checks}
          sub="O EBITDA doméstico e internacional, as variações do resultado e as percentagens publicadas, recalculados" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
