import { useFinancas } from '../../data/store';
import { factNum, factStr, num, pct } from '../../data/fmt';
import { BridgeChart, GroupedChart, RateChart } from '../../charts/empresa';
import { INDICATOR } from '../../charts/empresa-series';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const DUE = [{ key: 'divida', label: 'Dívida bruta ajustada a vencer', color: INDICATOR.divida }, { key: 'liquidez', label: 'Liquidez de papel comercial e empréstimos', color: INDICATOR.liquidez }];
// Eleven points on a phone: ’16 to ’25, and the first nine months of 2026 as REN writes them (9M2026).
const YEAR_LABEL = (a: string) => (a === '9M2026' ? '9M ’26' : `’${a.slice(2)}`);

export default function Divida() {
  const s = useFinancas();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.divida;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const net = pub('FIN_DIVIDA_9M26'), sem = pub('FIN_DIVIDA_SEM_DESVIOS'), cost = pub('FIN_CUSTO_9M26'), mat = pub('FIN_MATURIDADE'), liq = pub('FIN_LIQUIDEZ'), sp = pub('FIN_RATING_SP');
  const due = d.maturidades.map(m => ({ label: m.ano === 'Depois de 2030' ? 'Depois de 2030' : m.ano, divida: m.divida, liquidez: m.liquidez }));
  const rates = d.custo_divida.map(c => ({ label: YEAR_LABEL(c.ano), pct: c.pct }));
  const checks = d.verificacao.filter(c => c.pagina === 'Dívida e financiamento');
  const sources = d.fontes.filter(x => ['RI25', 'R9M26', 'N9M26'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A dívida do Grupo REN, os vencimentos, a liquidez, o custo e as notações de risco, até setembro de 2026</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Dívida líquida" scope="Fim de setembro de 2026" value={num(net?.valor, 1)} unit="M€"
          delta={{ text: `Menos ${num(factNum(f, 'reducao_desde_dezembro_de_2025_milhoes_eur'), 1)} M€ (${pct(factNum(f, 'reducao_desde_dezembro_de_2025_pct'), 1)}) do que no fim de 2025`, tone: 'neutral' }}
          note={net ? <>Menos {pct(factNum(f, 'reducao_face_a_setembro_de_2025_pct'), 1)} do que em setembro de 2025 <SourceLink url={net.url} /></> : undefined} />
        <Kpi label="Dívida líquida sem os desvios tarifários" scope="Fim de setembro de 2026" value={num(sem?.valor, 1)} unit="M€"
          delta={{ text: 'Os desvios tarifários são incorporados nas tarifas dos dois anos seguintes', tone: 'neutral' }}
          note={sem ? <>Comunicado de resultados de 11 de novembro de 2026 <SourceLink url={sem.url} /></> : undefined} />
        <Kpi label="Custo médio da dívida" scope="Janeiro a setembro de 2026" value={pct(cost?.valor, 2)}
          delta={{ text: `${pct(factNum(f, 'custo_medio_da_divida_de_janeiro_a_setembro_de_2025_pct'), 2)} no mesmo período de 2025`, tone: 'neutral' }}
          note={cost ? <>{pct(factNum(f, 'custo_medio_da_divida_2025_pct'), 1)} em 2025, segundo o Relatório Integrado <SourceLink url={cost.url} /></> : undefined} />
        <Kpi label="Maturidade média da dívida" scope="Fim de setembro de 2026" value={num(mat?.valor, 1)} unit="anos"
          delta={{ text: `Dívida bruta ajustada de ${num(factNum(f, 'divida_bruta_ajustada_milhoes_eur'))} M€`, tone: 'neutral' }}
          note={mat ? <>Num exercício que usa todos os instrumentos, emitidos ou disponíveis <SourceLink url={mat.url} /></> : undefined} />
        <Kpi label="Liquidez disponível" scope="Fim de setembro de 2026" value={num(liq?.valor)} unit="M€"
          delta={{ text: `${num(pub('FIN_LIQUIDEZ_PROGRAMAS')?.valor)} M€ em papel comercial e empréstimos, ${num(pub('FIN_LIQUIDEZ_LINHAS')?.valor)} M€ em linhas de crédito e ${num(pub('FIN_LIQUIDEZ_CAIXA')?.valor)} M€ em caixa`, tone: 'neutral' }}
          note={liq ? <>Relatório de resultados 9M26 <SourceLink url={liq.url} /></> : undefined} />
        <Kpi label="Notação da S&P" scope="Desde 2 de fevereiro de 2026" value="BBB+"
          delta={{ text: `Era BBB. Fitch: ${factStr(f, 'notacoes_da_fitch_texto').split(' (')[0]}; Moody’s: ${factStr(f, 'notacao_da_moodys_texto').split(',')[0]}`, tone: 'neutral' }}
          note={sp ? <>Relatório Integrado 2025 <SourceLink url={sp.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Da dívida de dezembro à de setembro" ask="divida-ponte" sub="M€, de 31 de dezembro de 2025 a 30 de setembro de 2026: o que subiu e o que desceu a dívida"
          foot={<>«Outros» são sobretudo valores a receber dos acordos solares. Relatório de resultados 9M26 <SourceLink url={d.ponte_divida[0]?.url ?? ''} /></>}>
          <BridgeChart data={d.ponte_divida} zoom />
        </ChartCard>

        <ChartCard title="Os vencimentos da dívida e a liquidez" ask="divida-vencimentos" sub="M€ por ano: a dívida bruta ajustada a vencer e a liquidez de papel comercial e empréstimos"
          legend={<Legend items={DUE.map(u => ({ label: u.label, color: u.color }))} />}
          foot={<>A liquidez disponível soma ainda {num(pub('FIN_LIQUIDEZ_LINHAS')?.valor)} M€ de linhas de crédito e {num(pub('FIN_LIQUIDEZ_CAIXA')?.valor)} M€ de caixa, sem ano. Relatório de resultados 9M26 <SourceLink url={d.maturidades[0]?.url ?? ''} /></>}>
          <GroupedChart data={due} series={DUE} unit="M€" digits={0} />
        </ChartCard>

        <ChartCard title="O custo médio da dívida desde 2016" sub="%, de 2016 a janeiro-setembro de 2026"
          foot={<>De 2023 a 2025 coincide com o Relatório Integrado 2025. Relatório de resultados 9M26 <SourceLink url={d.custo_divida[0]?.url ?? ''} /></>}>
          <RateChart data={rates} />
        </ChartCard>

        <ChartCard title="As notações de risco da REN" sub="As três agências, com a perspetiva">
          <ul className="v-rules">
            {d.notacoes.map(n => (
              <li key={n.agencia}><b>{n.agencia}.</b> {n.notacao}, perspetiva {n.perspetiva} ({n.desde}) <SourceLink url={n.url} /></li>
            ))}
          </ul>
        </ChartCard>

        <ChecksCard title="A dívida soma os seus movimentos" checks={checks}
          sub="Os movimentos do gráfico, os vencimentos e a liquidez face aos totais publicados" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
