import { useState } from 'react';
import { useGas, useGasMap } from '../../data/store';
import { addDays, dia, diaSemana, factNum, mesNome, num, pct, signed } from '../../data/fmt';
import { GasDayFlowsChart, GasHoursChart, GasMapChart } from '../../charts/gas';
import { GAS_SEGMENTS } from '../../charts/gas-series';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaAlerts, AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, PeriodReading, SourceLink, Stepper } from '../area-kit';

const signedPct = (v: number | null) => (v == null ? '—' : `${signed(v)}%`);
const change = (a: number | null | undefined, b: number | null | undefined) => (a != null && b != null && b > 0 ? (100 * a) / b - 100 : null);
/** «entre as 19h e as 20h» from the hour the published peak starts. */
const hourSpan = (h: string | null) => (h ? `Entre as ${Number(h.slice(0, 2))}h e as ${(Number(h.slice(0, 2)) + 1) % 24}h` : '—');

export default function BalancoDiario() {
  const s = useGas();
  const map = useGasMap();
  const [pick, setPick] = useState<number | null>(null);
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const g = s.data;
  const page = g.paginas['balanco-diario'];
  const f = page.factos;
  const days = g.dias.map(d => d.d);
  const last = days.length - 1;
  const i = pick ?? last;
  const day = g.dias[i];
  // REN leaves the gas in the pipelines unpublished on some days: show the last day it did publish, named.
  const stockAt = [...g.dias.slice(0, i + 1)].reverse().find(d => d.existencias != null);
  const stockPrev = stockAt ? [...g.dias.slice(0, g.dias.indexOf(stockAt))].reverse().find(d => d.existencias != null) : undefined;
  const hours = g.horas.find(h => h.d === day.d);
  const mtd = g.acumulado_mes.find(a => a.d === day.d);
  const y1 = Number(day.d.slice(0, 4)) - 1;

  const entradas = (day.e_sines ?? 0) + (day.e_espanha ?? 0) + (day.e_carrico ?? 0);
  const saidas = (day.s_grms ?? 0) + (day.s_espanha ?? 0) + (day.s_carrico ?? 0);
  const sinesCap = factNum(f, 'capacidade_rececao_sines_gwh_d');
  const vipExp = factNum(f, 'capacidade_exportacao_vip_iberico_gwh_d');
  const vipImp = factNum(f, 'capacidade_importacao_vip_iberico_gwh_d');
  const peakAt = hours && day.ponta_hora ? hours.t.indexOf(day.ponta_hora) : -1;
  const peakEl = peakAt >= 0 ? hours?.eletrico[peakAt] ?? null : null;
  const pub = (id: string) => g.factos_publicados.find(x => x.id === id);
  const km = pub('KM_GASODUTO_2025'), sinesPub = pub('SINES_RECECAO'), vipPub = pub('VIP_EXPORTACAO');
  const checks = g.verificacao.filter(c => c.pagina === 'Balanço diário');
  const sources = g.fontes.filter(x => ['PDIRG', 'DT25', 'ENTSOG'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={g.meta}>Balanço da rede de transporte de gás de {diaSemana(day.d)}, dados diários e horários do Data Hub</AreaFreshness>
        <div className="v-toolbar-actions">
          <Stepper items={days} index={i} onChange={setPick} label={d => diaSemana(d)} />
          <CoworkButton />
        </div>
      </div>

      <AreaAlerts rules={['GNL_COBERTURA', 'CARRICO_CHEIO']} title="Alertas em aberto sobre o abastecimento de gás" />
      <PeriodReading page={page} latest={i === last} latestLabel={diaSemana(days[last])} onLatest={() => setPick(null)} />

      <div className="v-kpis">
        <Kpi label="Gás que entrou na rede" scope={diaSemana(day.d)} value={num(entradas)} unit="GWh"
          delta={{ text: `Sines ${num(day.e_sines)} · Espanha ${num(day.e_espanha)} · Carriço ${num(day.e_carrico)} GWh`, tone: 'neutral' }}
          note={`Saíram ${num(saidas)} GWh: distribuição e clientes ${num(day.s_grms)}, Espanha ${num(day.s_espanha)}, injeção no Carriço ${num(day.s_carrico)}`} />
        <Kpi label="Receção de Sines usada" scope={`${diaSemana(day.d)} · cálculo nosso`} value={sinesCap ? pct((100 * (day.e_sines ?? 0)) / sinesCap, 0) : '—'}
          delta={{ text: `${num(day.e_sines)} de ${num(sinesCap)} GWh/d`, tone: 'neutral' }}
          note={<>Capacidade de receção na rede do gás regaseificado em Sines, segundo o plano de desenvolvimento da rede (PDIRG){sinesPub && <> <SourceLink url={sinesPub.url} /></>}</>} />
        <Kpi label="Hora de maior consumo" scope={diaSemana(day.d)} value={num(day.ponta_mw)} unit="MW"
          delta={{ text: hourSpan(day.ponta_hora), tone: 'neutral' }}
          note={peakEl != null && day.ponta_mw ? `Produção de eletricidade nessa hora: ${num(peakEl)} MW (${pct((100 * peakEl) / day.ponta_mw, 0)})` : undefined} />
        <Kpi label="Gás consumido no mês" scope={`1 a ${Number(day.d.slice(8, 10))} de ${mesNome(day.d)}`} value={num(mtd?.gwh)} unit="GWh"
          delta={{ text: `${signedPct(change(mtd?.gwh, mtd?.ano_anterior))} face ao mesmo período de ${y1}`, tone: 'neutral' }}
          note={`${num(mtd?.ano_anterior)} GWh de 1 a ${Number(day.d.slice(8, 10))} de ${mesNome(day.d)} de ${y1}`} />
        <Kpi label="Gás dentro dos gasodutos" scope={stockAt ? `Fim de ${diaSemana(stockAt.d)}` : diaSemana(day.d)} value={num(stockAt?.existencias)} unit="GWh"
          delta={{ text: stockAt?.existencias != null && stockPrev?.existencias != null ? `${signed(stockAt.existencias - stockPrev.existencias, 0)} GWh face a ${diaSemana(stockPrev.d)}` : '—', tone: 'neutral' }}
          note={stockAt && stockAt.d !== day.d ? `A REN não publicou este valor para ${diaSemana(day.d)}: é o do último dia publicado` : 'Existências na rede de transporte: o gás em linha que amortece a diferença entre entradas e saídas'} />
        <Kpi label="Exportação para Espanha" scope={`${diaSemana(day.d)} · cálculo nosso`} value={vipExp ? pct((100 * (day.s_espanha ?? 0)) / vipExp, 0) : '—'} unit="da capacidade"
          delta={{ text: `${num(day.s_espanha)} de ${num(vipExp)} GWh/d pelo VIP Ibérico`, tone: 'neutral' }}
          note={<>Importação: {num(day.e_espanha)} de {num(vipImp)} GWh/d{vipPub && <> <SourceLink url={vipPub.url} /></>}</>} />
      </div>

      <div className="v-grid">
        {map.status === 'ready' && (
          <ChartCard title="A rede de transporte e os fluxos do dia" ask="entradas-saidas"
            sub={`${diaSemana(day.d)} · GWh nos pontos de entrada e de saída`}
            foot={`Gasodutos da REN mapeados no OpenStreetMap: ${num(map.data.gasodutos.km_tracado)} km de traçado${km ? ` (a REN publica ${num(km.valor)} km no fim de 2025)` : ''}, © OpenStreetMap contributors, ODbL. Os fluxos com Espanha são publicados para o VIP Ibérico, que junta Campo Maior e Valença do Minho.`}>
            <GasMapChart map={map.data} day={day} />
          </ChartCard>
        )}

        {hours && (
          <ChartCard title="O dia de gás hora a hora" ask="horas-gas"
            sub={`${diaSemana(day.d)} · MW médios por segmento, das 5h às 5h do dia seguinte`}
            legend={<Legend items={[...GAS_SEGMENTS].reverse().map(x => ({ label: x.label, color: x.color }))} />}
            foot={`${hours.t.length} horas neste dia de gás${hours.t.length !== 24 ? ' (mudança de hora)' : ''}. Hora de maior consumo: ${hourSpan(day.ponta_hora).toLowerCase()}, ${num(day.ponta_mw)} MW.`}>
            <GasHoursChart hours={hours} />
          </ChartCard>
        )}

        <ChartCard wide title="Entradas e saídas da rede, dia a dia" sub={`Últimos ${days.length} dias até ${dia(days[last])} · GWh; as saídas abaixo de zero`}
          legend={<Legend items={[{ label: 'Terminal de Sines', color: C.sines }, { label: 'Espanha', color: C.espanha }, { label: 'Carriço', color: C.carrico }, { label: 'Distribuição e clientes (GRMS)', color: C.grms }]} />}
          foot={`Espanha e Carriço têm a mesma cor nos dois sentidos: acima de zero entram na rede, abaixo saem. Dia equivalente do ano anterior: ${diaSemana(addDays(day.d, -364))} de ${addDays(day.d, -364).slice(0, 4)}, ${num(day.equivalente)} GWh de consumo.`}>
          <GasDayFlowsChart days={g.dias} />
        </ChartCard>

        <ChecksCard title="O balanço do gás coincide com o da REN" checks={checks}
          sub={`Calculado no Snowflake a partir dos dados diários e horários do Data Hub e comparado com o quadro que a REN publica para ${diaSemana((g.meta.dia_gas ?? g.meta.dia))}`} />
      </div>
      <AreaProvenance meta={g.meta} sources={sources} datahub />
    </div>
  );
}
