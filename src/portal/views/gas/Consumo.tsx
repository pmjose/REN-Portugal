import { useGas } from '../../data/store';
import { dia, diaAno, factNum, factStr, mes, num, pct, qty, signed } from '../../data/fmt';
import { GasForecastChart, GasProfileChart, GasSensitivityChart, GasVariationChart, GasYearsChart } from '../../charts/gas';
import { C, yearColour } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const signedPct = (v: number | null) => (v == null ? '—' : `${signed(v)}%`);

export default function Consumo() {
  const s = useGas();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const g = s.data;
  const page = g.paginas.consumo;
  const f = page.factos;
  const pub = (id: string) => g.factos_publicados.find(x => x.id === id);
  const v = g.variacoes[g.variacoes.length - 1];

  const full = g.anual.filter(y => y.meses === 12);
  const lastFull = full[full.length - 1];
  const top = full.reduce((a, b) => (b.consumo > a.consumo ? b : a));
  const below = lastFull && top ? 100 - (100 * lastFull.consumo) / top.consumo : null;
  const recDay = g.recordes.find(r => r.tipo === 'CONSUMO_DIA');
  const recHour = g.recordes.find(r => r.tipo === 'PONTA_HORA');
  const dt25 = pub('CONSUMO_2025_DT'), ri25 = pub('CONSUMO_2025_RI'), ri23 = pub('CONSUMO_2025_RI_P23'), day25 = pub('DIA_MAXIMO_2025'), hour25 = pub('PONTA_2025');

  const fc = g.previsao.filter(p => p.prev != null);
  const fcTop = fc.reduce<(typeof fc)[number] | null>((b, p) => (b == null || (p.prev ?? 0) > (b.prev ?? 0) ? p : b), null);
  const bt = g.previsao.filter(p => p.real != null && p.backtest != null);
  const btMape = bt.length ? (bt.reduce((sum, p) => sum + Math.abs((p.backtest as number) - (p.real as number)) / (p.real as number), 0) * 100) / bt.length : null;
  const model = g.modelo;

  const sens = g.sensibilidade;
  const sLast = sens[sens.length - 1];
  const s2010 = sens.find(x => x.ano === 2010);
  // The average gas day of the first year with hours, the year of largest consumption, the last complete year and this one.
  const profYears = [...new Set([Math.min(...g.perfil.map(p => p.ano)), top.ano, lastFull.ano, g.meta.ano])].filter(y => g.perfil.some(p => p.ano === y)).sort((a, b) => a - b);
  const profColours = profYears.map((_, i) => yearColour(i, profYears.length));
  const checks = g.verificacao.filter(c => c.pagina === 'Evolução do consumo');
  const discrepancies = g.discrepancias.filter(d => d.pagina === 'sistema-gas/consumo');
  const sources = g.fontes.filter(x => ['DT25', 'RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={g.meta}>Consumo de gás desde janeiro de 2010, dados diários e horários do Data Hub até {mes(g.meta.mes)}</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Variação em 12 meses" scope={`12 meses até ${mes(v.m)}`} value={signedPct(v.var_12m)}
          delta={{ text: `Convencional ${signedPct(v.conv_var_12m)} · produção de eletricidade ${signedPct(v.elet_var_12m)}`, tone: 'neutral' }}
          note="Publicada pela REN: os últimos 12 meses face aos 12 anteriores" />
        <Kpi label={`Consumo de ${lastFull.ano}`} scope="O ano completo mais recente" value={num(lastFull.consumo)} unit="GWh"
          delta={{ text: below != null ? `${pct(below, 0)} abaixo de ${top.ano}, o ano de maior consumo (${num(top.consumo)} GWh)` : '—', tone: 'neutral' }}
          note={dt25 && ri25 && ri23 ? <>A REN publica {num(dt25.valor, 1)} TWh nos Dados Técnicos <SourceLink url={dt25.url} />; no Relatório Integrado, {num(ri23.valor, 1)} TWh <SourceLink url={ri23.url} /> e {num(ri25.valor, 1)} TWh <SourceLink url={ri25.url} /></> : undefined} />
        <Kpi label="Dia de maior consumo desde 2010" scope="Sem as UAG, como a REN o calcula" value={num(recDay?.valor)} unit="GWh"
          delta={{ text: factStr(f, 'dia_de_maior_consumo_desde_2010_texto') || '—', tone: 'neutral' }}
          note={day25 ? <>Em 2025: {num(day25.valor)} GWh a 20 de janeiro <SourceLink url={day25.url} /></> : undefined} />
        <Kpi label="Hora de maior consumo desde 2014" scope="Série horária do Data Hub" value={num(recHour?.valor)} unit="MW"
          delta={{ text: factStr(f, 'hora_de_maior_consumo_desde_2014_texto') || '—', tone: 'neutral' }}
          note={hour25 ? <>Em 2025: {qty(hour25.valor)} GWh numa hora, a 20 de janeiro entre as 19h e as 20h <SourceLink url={hour25.url} /></> : undefined} />
        <Kpi label="Consumo a mais por grau de frio" scope={`Dias úteis de ${sLast.ano} · cálculo nosso`} value={qty(sLast.gwh_por_grau_dia)} unit="GWh por grau-dia"
          delta={{ text: s2010 ? `${qty(s2010.gwh_por_grau_dia)} GWh em 2010` : '—', tone: 'neutral' }}
          note="Segmento convencional: o consumo a mais num dia útil por cada grau de temperatura média abaixo de 16 °C" />
        <Kpi label="Maior consumo convencional previsto" scope="Snowflake ML, próximos 14 dias" value={num(fcTop?.prev, 1)} unit="GWh"
          delta={{ text: factStr(f, 'previsao_convencional_maior_dia_14d_texto') || '—', tone: 'neutral' }}
          note={fcTop ? `Intervalo de 80%: ${num(fcTop.min, 1)} a ${num(fcTop.max, 1)} GWh${btMape != null ? ` · erro nos últimos ${bt.length} dias: ${pct(btMape)}` : ''}` : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="O consumo de gás desde 2010" ask="anual-gas" sub={`GWh por ano e segmento; ${g.meta.ano}* de janeiro a ${mes(g.meta.mes).split(' de ')[0]}`}
          legend={<Legend items={[{ label: 'Segmento convencional', color: C.distribuicao }, { label: 'Produção de eletricidade', color: C.eletrico }]} />}
          foot={`O segmento convencional junta a distribuição, os clientes em alta pressão e as UAG. Ano de maior consumo: ${top.ano}, ${num(top.consumo)} GWh.`}>
          <GasYearsChart data={g.anual} />
        </ChartCard>

        <ChartCard title="Variação do consumo de gás em 12 meses" sub="Os últimos 12 meses face aos 12 anteriores, %, publicada pela REN"
          legend={<Legend items={[{ label: 'Consumo total', ink: true }, { label: 'Segmento convencional', color: C.distribuicao }]} />}
          foot={`Em ${mes(v.m)}: ${signedPct(v.var_12m)} no total, ${signedPct(v.conv_var_12m)} no segmento convencional e ${signedPct(v.elet_var_12m)} na produção de eletricidade.`}>
          <GasVariationChart data={g.variacoes} />
        </ChartCard>

        {model && (
          <ChartCard title="Consumo convencional e previsão" ask="previsao-gas" sub="Últimos 45 dias e próximos 14, GWh por dia"
            legend={<Legend items={[{ label: 'Verificado', ink: true }, { label: 'O modelo teria previsto', color: C.backtest, dash: true }, { label: 'Previsão Snowflake ML', color: C.prev }, { label: 'Intervalo de 80%', color: C.band, band: true }]} />}
            foot={`${model.algoritmo}, treinado com ${num(model.dias_treino)} dias (${diaAno(model.treino_desde)} a ${diaAno(model.treino_ate)}) · ${model.variaveis.toLowerCase()} · erro médio na validação ${pct(model.mape_pct)}, ${pct(model.cobertura_pct, 0)} dos valores dentro do intervalo de 80%${btMape != null ? ` · nos últimos ${bt.length} dias, a tracejado: ${pct(btMape)}` : ''}.`}>
            <GasForecastChart data={g.previsao} />
          </ChartCard>
        )}

        <ChartCard title="Quanto pesa o frio, ano a ano" ask="temperatura-gas" sub="GWh a mais num dia útil por grau-dia de aquecimento, segmento convencional"
          foot={`Regressão sobre os dias úteis de cada ano com pelo menos 150 dias: consumo convencional contra os graus-dia de aquecimento (base 16 °C) da temperatura média ponderada de Lisboa e do Porto. Cálculo nosso. Mínimo: ${qty(factNum(f, 'gwh_por_grau_dia_aquecimento_minimo_calculado'))} GWh em ${factNum(f, 'gwh_por_grau_dia_aquecimento_minimo_ano') ?? '—'}.`}>
          <GasSensitivityChart data={sens} />
        </ChartCard>

        <ChartCard title="O dia de gás médio" sub="Consumo médio em cada hora do dia de gás, das 5h às 5h, MW"
          legend={<Legend items={profYears.map((y, i) => ({ label: String(y), color: profColours[i] }))} />}
          foot={`Média dos dias de cada ano com todas as horas publicadas; ${g.meta.ano} até ${dia((g.meta.dia_gas ?? g.meta.dia))}. A série horária do Data Hub começa em 2014. A hora é a do início, das 5h às 4h do dia seguinte.`}>
          <GasProfileChart data={g.perfil} years={profYears} colours={profColours} />
        </ChartCard>

        <ChecksCard title="Os números coincidem com os Dados Técnicos de 2025" checks={checks}
          sub="Calculado no Snowflake a partir dos dados diários e horários do Data Hub e comparado com o que a REN publica nos Dados Técnicos 2025" />
        <DiscrepancyCard title="O consumo de 2025 nos relatórios" items={discrepancies} />
      </div>
      <AreaProvenance meta={g.meta} sources={sources} datahub ml="Previsão do consumo convencional" />
    </div>
  );
}
