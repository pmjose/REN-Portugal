import { useState } from 'react';
import type { Gas } from '../../data/types';
import { useGas } from '../../data/store';
import { factNum, factStr, mes, mesNome, num, pct, signed } from '../../data/fmt';
import { GasMonthFlowsChart, GasOriginChart } from '../../charts/gas';
import { originNames } from '../../charts/gas-series';
import { ORIGIN_COLOUR, C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, PeriodReading, Stepper } from '../area-kit';

type Month = Gas['meses'][number];
const signedPct = (v: number | null) => (v == null ? '—' : `${signed(v)}%`);
const change = (a: number | null | undefined, b: number | null | undefined) => (a != null && b != null && b > 0 ? (100 * a) / b - 100 : null);
const sameMonthYearBefore = (months: Month[], m: Month) => months.find(x => x.m === `${Number(m.m.slice(0, 4)) - 1}${m.m.slice(4)}`);

/** REN's own monthly table of the transmission network, as the Data Hub exports it: month, year to date and the year before. */
function RenTable({ lines, month }: { lines: Gas['quadro_mensal']; month: string }) {
  const rows = lines.filter(l => l.modelo === 3189 && l.grupo !== 'EXISTÊNCIAS');
  const y = Number(month.slice(0, 4));
  return (
    <div className="v-table-wrap">
      <table className="v-table v-balance">
        <thead>
          <tr>
            <th />
            <th className="is-group" colSpan={2}>{mesNome(month)} de {y}</th>
            <th className="is-group" colSpan={2}>{mesNome(month)} de {y - 1}</th>
            <th className="is-group" colSpan={2}>Variação</th>
          </tr>
          <tr>
            <th>Rede de transporte, GWh</th>
            <th className="is-num">Mês</th><th className="is-num">Acumulado</th>
            <th className="is-num">Mês</th><th className="is-num">Acumulado</th>
            <th className="is-num">Mês</th><th className="is-num">Acumulado</th>
          </tr>
        </thead>
        <tbody>
          {rows.map(l => {
            const total = l.rotulo === l.grupo;
            return (
              <tr key={l.linha} className={total ? 'is-l0' : 'is-l1'}>
                <td>{total ? (l.grupo === 'ENTRADAS' ? 'Entradas' : 'Saídas') : l.rotulo}</td>
                <td className="is-num">{num(l.v1)}</td><td className="is-num">{num(l.v2)}</td>
                <td className="is-num">{num(l.v3)}</td><td className="is-num">{num(l.v4)}</td>
                <td className="is-num">{l.v5 == null ? '—' : `${signed(l.v5)}%`}</td><td className="is-num">{l.v6 == null ? '—' : `${signed(l.v6)}%`}</td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

export default function BalancoMensal() {
  const s = useGas();
  const [pick, setPick] = useState<number | null>(null);
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const g = s.data;
  const page = g.paginas['balanco-mensal'];
  const f = page.factos;
  const months = g.meses.map(m => m.m);
  const last = months.length - 1;
  const i = pick ?? last;
  const m = g.meses[i];
  const m1 = sameMonthYearBefore(g.meses, m);
  const y1 = Number(m.m.slice(0, 4)) - 1;
  const entradas = (m.e_sines ?? 0) + (m.e_espanha ?? 0) + (m.e_carrico ?? 0);
  const entradas1 = m1 ? (m1.e_sines ?? 0) + (m1.e_espanha ?? 0) + (m1.e_carrico ?? 0) : null;
  // The origins from January to the month shown, summed from REN's monthly breakdown (the same sums as the chart's bar).
  const year = m.m.slice(0, 4);
  const byOrigin = new Map<string, number>();
  for (const o of g.origem) if (o.m.slice(0, 4) === year && o.m <= m.m) byOrigin.set(o.origem, (byOrigin.get(o.origem) ?? 0) + o.gwh);
  const ytdTotal = [...byOrigin.values()].reduce((a, b) => a + b, 0);
  const ytdOrig = [...byOrigin.entries()].map(([origem, gwh]) => ({ origem, gwh, pct: ytdTotal ? (100 * gwh) / ytdTotal : 0 })).sort((a, b) => b.gwh - a.gwh);
  const top = ytdOrig[0];
  const ytdScope = m.m.slice(5, 7) === '01' ? mes(m.m) : `Janeiro a ${mesNome(m.m)} de ${year}`;
  const recent = g.meses.slice(Math.max(0, i - 23), i + 1);
  const names = originNames(g.origem);
  const isLatest = i === last;
  const checks = g.verificacao.filter(c => c.pagina === 'Balanço mensal');
  const discrepancies = g.discrepancias.filter(d => d.pagina === 'sistema-gas/balanco-mensal');
  const sources = g.fontes.filter(x => ['DT25', 'RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={g.meta}>Balanço mensal do gás de {mes(m.m)}, dados do Data Hub desde janeiro de 2010</AreaFreshness>
        <div className="v-toolbar-actions">
          <Stepper items={months} index={i} onChange={setPick} label={x => mes(x)} />
          <CoworkButton />
        </div>
      </div>

      <PeriodReading page={page} latest={isLatest} latestLabel={mes(months[last])} onLatest={() => setPick(null)} />

      <div className="v-kpis">
        <Kpi label="Entradas pelo terminal de Sines" scope={mes(m.m)} value={num(m.e_sines)} unit="GWh"
          delta={{ text: `${entradas ? pct((100 * (m.e_sines ?? 0)) / entradas) : '—'} das entradas na rede (cálculo nosso)`, tone: 'neutral' }}
          note={`Entraram ${num(entradas)} GWh no total${entradas1 != null ? `, ${signedPct(change(entradas, entradas1))} face a ${mesNome(m.m)} de ${y1}` : ''}`} />
        <Kpi label="Entradas de Espanha" scope={mes(m.m)} value={num(m.e_espanha)} unit="GWh"
          delta={{ text: m1 ? `${num(m1.e_espanha)} GWh em ${mesNome(m.m)} de ${y1}` : '—', tone: 'neutral' }}
          note={isLatest ? `De janeiro a ${mesNome(m.m)}: ${num(factNum(f, 'entradas_espanha_acumulado_ano_gwh'))} GWh (${num(factNum(f, 'entradas_espanha_acumulado_ano_anterior_gwh'))} em ${y1})` : 'Pelo VIP Ibérico (Campo Maior e Valença do Minho)'} />
        <Kpi label="Saídas para Espanha" scope={mes(m.m)} value={num(m.s_espanha)} unit="GWh"
          delta={{ text: m1 ? `${num(m1.s_espanha)} GWh em ${mesNome(m.m)} de ${y1}` : '—', tone: 'neutral' }}
          note={isLatest ? `De janeiro a ${mesNome(m.m)}: ${num(factNum(f, 'saidas_espanha_acumulado_ano_gwh'))} GWh (${num(factNum(f, 'saidas_espanha_acumulado_ano_anterior_gwh'))} em ${y1}), segundo o quadro da REN` : undefined} />
        <Kpi label="Saídas para a distribuição e clientes" scope={mes(m.m)} value={num(m.s_grms)} unit="GWh"
          delta={{ text: m1 ? `${signedPct(change(m.s_grms, m1.s_grms))} face a ${mesNome(m.m)} de ${y1}` : '—', tone: 'neutral' }}
          note="GRMS, as estações de regulação e medida: a entrega às redes de distribuição e aos clientes ligados à rede de transporte" />
        <Kpi label="Ponta horária do mês" scope={mes(m.m)} value={num(m.ponta_mw)} unit="MW"
          delta={{ text: m.ponta_dia ? `A ${Number(m.ponta_dia.slice(8, 10))} de ${mesNome(m.ponta_dia)}` : '—', tone: 'neutral' }}
          note={m1?.ponta_mw != null ? `${num(m1.ponta_mw)} MW em ${mesNome(m.m)} de ${y1}` : 'A série horária começa em 2014'} />
        <Kpi label="Origem principal no ano" scope={ytdScope} value={top ? pct(top.pct) : '—'} unit={top?.origem}
          delta={{ text: `${ytdOrig.length} ${ytdOrig.length === 1 ? 'origem' : 'origens'} · ${num(ytdTotal)} GWh`, tone: 'neutral' }}
          note={ytdOrig.slice(1).map(o => `${o.origem} ${pct(o.pct)}`).join(' · ') || undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="Entradas e saídas da rede, mês a mês" ask="balanco-gas-mes"
          sub={`${mes(recent[0].m)} a ${mes(m.m)} · GWh; as saídas abaixo de zero`}
          legend={<Legend items={[{ label: 'Terminal de Sines', color: C.sines }, { label: 'Espanha', color: C.espanha }, { label: 'Carriço', color: C.carrico }, { label: 'Distribuição e clientes (GRMS)', color: C.grms }]} />}
          foot="Espanha e Carriço têm a mesma cor nos dois sentidos: acima de zero entram na rede, abaixo saem. A soma das saídas difere das entradas pela variação do gás dentro dos gasodutos.">
          <GasMonthFlowsChart months={recent} />
        </ChartCard>

        {isLatest && g.quadro_mensal.length > 0 && (
          <ChartCard wide title={`O quadro mensal da REN de ${mes(m.m)}`} sub="Entradas e saídas da rede de transporte, como a REN as publica no Data Hub"
            foot={`Os números do quadro são os da REN, sem cálculo nosso; onde a REN não publica a variação, o quadro mostra um traço.${factStr(f, 'origem_principal_do_aprovisionamento') ? ` Aprovisionamento do mês: ${num(factNum(f, 'aprovisionamento_mes_gwh'))} GWh.` : ''}`}>
            <RenTable lines={g.quadro_mensal} month={m.m} />
          </ChartCard>
        )}

        <ChartCard title="A origem do aprovisionamento, ano a ano" ask="origem-gas" sub="Percentagem do aprovisionamento de cada ano por origem, como a REN o publica, desde 2010"
          legend={<Legend items={names.map(n => ({ label: n, color: ORIGIN_COLOUR[n] ?? C.outra }))} />}
          foot={`Somamos os GWh de cada origem que a REN publica mês a mês. As origens por país são o GNL descarregado em Sines; Interligações Espanha é só o saldo importador de cada dia com Espanha, como confirmámos em 200 dos 203 meses desde 2010: nos dias em que Portugal exporta mais do que importa, o gás vindo de Espanha não conta como origem.${factNum(f, 'pct_espanha_no_aprovisionamento_janeiro_2010') != null ? ` Em janeiro de 2010, Espanha pesava ${pct(factNum(f, 'pct_espanha_no_aprovisionamento_janeiro_2010'))}.` : ''}`}>
          <GasOriginChart data={g.origem} />
        </ChartCard>

        <ChecksCard title="Os números coincidem com o quadro mensal da REN" checks={checks}
          sub={`Calculado no Snowflake a partir dos dados diários do Data Hub e comparado com os quadros mensais que a REN publica para ${mes(months[last])}`} />
        <DiscrepancyCard title="Trocas com Espanha e gás transportado em 2025, nos relatórios" items={discrepancies} />
      </div>
      <AreaProvenance meta={g.meta} sources={sources} datahub />
    </div>
  );
}
