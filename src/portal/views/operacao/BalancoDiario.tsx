import { useState } from 'react';
import type { BalanceCell, Operacao } from '../../data/types';
import { useOperacao } from '../../data/store';
import { addDays, dia, diaAno, diaSemana, factNum, mesNome, num, pct, signed } from '../../data/fmt';
import { FlexChart, PeakChart } from '../../charts/operacao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaAlerts, AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, PeriodReading, Stepper } from '../area-kit';

type Day = Operacao['dias'][number];
type Row = Operacao['linhas'][number];

// A variation only between two values of at least 1 GWh: the published cells are whole GWh.
const change = (a: number | null | undefined, b: number | null | undefined) => (a != null && b != null && a >= 1 && b >= 1 ? (100 * a) / b - 100 : null);
const signedPct = (v: number | null) => (v == null ? '—' : `${signed(v)}%`);
const cellOf = (d: Day, t: string): BalanceCell => d.l[t] ?? { g: null };

/** REN's daily balance, row by row: the day, the equivalent day a year before (364 days, same weekday) and the month to date. */
function DailyBalance({ day, rows }: { day: Day; rows: Row[] }) {
  const eq = addDays(day.d, -364);
  const y1 = Number(day.d.slice(0, 4)) - 1;
  return (
    <div className="v-table-wrap">
      <table className="v-table v-balance">
        <thead>
          <tr>
            <th />
            <th className="is-group" colSpan={3}>{dia(day.d)}</th>
            <th className="is-group" colSpan={2}>Dia equivalente: {diaAno(eq)}</th>
            <th className="is-group" colSpan={3}>Acumulado do mês</th>
          </tr>
          <tr>
            <th>Linha do balanço</th>
            <th className="is-num">GWh</th><th className="is-num">Ponta, MW</th><th className="is-num">Hora</th>
            <th className="is-num">GWh</th><th className="is-num">Variação</th>
            <th className="is-num">{day.d.slice(0, 4)}, GWh</th><th className="is-num">{y1}, GWh</th><th className="is-num">Variação</th>
          </tr>
        </thead>
        <tbody>
          {rows.filter(r => day.l[r.tipo]).map(r => {
            const c = cellOf(day, r.tipo);
            const peak = r.ponta && c.p ? c.p : null;
            return (
              <tr key={r.tipo} className={`is-l${r.nivel}`}>
                <td>{r.rotulo}</td>
                <td className="is-num">{num(c.g)}</td>
                <td className={`is-num${peak ? '' : ' is-dim'}`}>{peak ? num(peak) : '—'}</td>
                <td className={`is-num${peak ? '' : ' is-dim'}`}>{peak ? c.h : '—'}</td>
                <td className="is-num">{num(c.e)}</td>
                <td className="is-num">{signedPct(change(c.g, c.e))}</td>
                <td className="is-num">{num(c.a)}</td>
                <td className="is-num">{num(c.a1)}</td>
                <td className="is-num">{signedPct(change(c.a, c.a1))}</td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

export default function BalancoDiario() {
  const s = useOperacao();
  const [pick, setPick] = useState<number | null>(null);
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const o = s.data;
  const page = o.paginas['balanco-diario'];
  const days = o.dias.map(d => d.d);
  const last = days.length - 1;
  const i = pick ?? last;
  const day = o.dias[i];
  const L = (t: string) => cellOf(day, t);
  const y1 = Number(day.d.slice(0, 4)) - 1;

  const p95 = factNum(page.factos, 'ponta_percentil_95_365d_mw');
  const record = o.recordes.find(r => r.tipo === 'CONSUMO');
  const consumo = L('CONSUMO');
  const corr = L('CORRIGIDO_TEMPERATURA');
  const flex = o.flex.find(f => f.d === day.d);
  const pumpAt = flex ? flex.t[flex.bombagem.reduce<number>((b, v, k) => ((v ?? 0) > (flex.bombagem[b] ?? 0) ? k : b), 0)] : null;
  const hydroAt = flex ? flex.t[flex.hidrica.reduce<number>((b, v, k) => ((v ?? 0) > (flex.hidrica[b] ?? 0) ? k : b), 0)] : null;

  const fc = o.pontas.filter(p => p.prev != null);
  const top = fc.reduce<(typeof fc)[number] | null>((b, p) => (b == null || (p.prev ?? 0) > (b.prev ?? 0) ? p : b), null);
  const bt = o.pontas.filter(p => p.real != null && p.backtest != null);
  const btMape = bt.length ? bt.reduce((sum, p) => sum + Math.abs((p.backtest as number) - (p.real as number)) / (p.real as number), 0) * 100 / bt.length : null;
  const m = o.modelo_ponta;
  const checks = o.verificacao.filter(c => c.nome.startsWith('Balanço diário'));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={o.meta}>Balanço diário de {diaSemana(day.d)}, calculado dos dados quarto-horários do Data Hub</AreaFreshness>
        <div className="v-toolbar-actions">
          <Stepper items={days} index={i} onChange={setPick} label={d => diaSemana(d)} />
          <CoworkButton />
        </div>
      </div>

      <AreaAlerts rules={['PONTA_PREVISTA', 'EOLICA_FRACA', 'ANOMALIA_CONSUMO']} title="Alertas em aberto sobre o equilíbrio do sistema" />
      <PeriodReading page={page} latest={i === last} latestLabel={diaSemana(days[last])} onLatest={() => setPick(null)} />

      <div className="v-kpis">
        <Kpi label="Ponta do consumo" scope={diaSemana(day.d)} value={num(consumo.p)} unit="MW"
          delta={{ text: `Às ${consumo.h}${p95 != null && (consumo.p ?? 0) >= p95 ? ', acima do percentil 95 do último ano' : ''}`, tone: p95 != null && (consumo.p ?? 0) >= p95 ? 'warn' : 'neutral' }}
          note={record ? `Ponta histórica: ${num(record.mw)} MW, a ${diaAno(record.dia)} às ${record.hora}` : undefined} />
        <Kpi label="Consumo acumulado no mês" scope={`1 a ${Number(day.d.slice(8, 10))} de ${mesNome(day.d)}`} value={num(consumo.a)} unit="GWh"
          delta={{ text: `${signedPct(change(consumo.a, consumo.a1))} face ao mesmo período de ${y1}`, tone: 'neutral' }}
          note={`Corrigido da temperatura: ${signedPct(change(corr.a, corr.a1))} (${num(corr.a)} GWh)`} />
        <Kpi label="Ponta da produção nacional" scope={diaSemana(day.d)} value={num(L('PRODUCAO_TOTAL').p)} unit="MW"
          delta={{ text: `Às ${L('PRODUCAO_TOTAL').h}`, tone: 'neutral' }}
          note={`Renovável ${num(L('PRODUCAO_RENOVAVEL').p)} MW às ${L('PRODUCAO_RENOVAVEL').h} · não renovável ${num(L('PRODUCAO_NAO_RENOVAVEL').p)} MW às ${L('PRODUCAO_NAO_RENOVAVEL').h}`} />
        <Kpi label="Bombagem" scope={diaSemana(day.d)} value={num(L('CONSUMO_BOMBAGEM').g)} unit="GWh consumidos"
          delta={{ text: `Ponta de ${num(L('CONSUMO_BOMBAGEM').p)} MW às ${L('CONSUMO_BOMBAGEM').h}`, tone: 'neutral' }}
          note={`Produção por bombagem ${num(L('PRODUCAO_BOMBAGEM').g)} GWh · baterias: ponta de injeção ${num(L('INJECAO_BATERIAS').p)} MW às ${L('INJECAO_BATERIAS').h}`} />
        <Kpi label="Ponta do saldo importador" scope={diaSemana(day.d)} value={num(L('SALDO_IMPORTADOR').p)} unit="MW"
          delta={{ text: `Às ${L('SALDO_IMPORTADOR').h}`, tone: 'neutral' }}
          note={`Valores comerciais do dia: importação ${num(L('IMPORTACAO').g)} GWh, exportação ${num(L('EXPORTACAO').g)} GWh`} />
        <Kpi label="Maior ponta prevista" scope="Snowflake ML, próximos 14 dias" value={num(top?.prev)} unit="MW"
          delta={{ text: top ? diaSemana(top.d) : '—', tone: p95 != null && (top?.prev ?? 0) >= p95 ? 'warn' : 'neutral' }}
          note={top ? `Intervalo de 80%: ${num(top.min)} a ${num(top.max)} MW · percentil 95 do último ano: ${num(p95)} MW` : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title={`Balanço energético de ${diaSemana(day.d)}`} ask="balanco-dia"
          sub="As linhas do balanço diário da REN: energia, ponta e hora, o mesmo dia da semana do ano anterior e o acumulado do mês"
          foot="Consumo para armazenamento: bombagem e carga de baterias. Saldo importador positivo: Portugal importou. Importação e exportação em valores comerciais, como no balanço da REN.">
          <DailyBalance day={day} rows={o.linhas} />
        </ChartCard>

        {flex && (
          <ChartCard title="Bombagem, hídrica e solar ao longo do dia" sub={`${diaSemana(day.d)} · MW médios por quarto de hora; a bombagem abaixo de zero`} ask="flexibilidade"
            legend={<Legend items={[{ label: 'Consumo', ink: true }, { label: 'Hídrica', color: C.hidrica }, { label: 'Solar', color: C.solar }, { label: 'Bombagem', color: C.bombagem }]} />}
            foot={`Bombagem máxima às ${pumpAt} (${num(L('CONSUMO_BOMBAGEM').p)} MW na ponta do balanço) · hídrica máxima às ${hydroAt}.`}>
            <FlexChart day={flex} />
          </ChartCard>
        )}

        <ChartCard title="Ponta diária do consumo e previsão" sub="Últimos 60 dias e próximos 14, MW" ask="ponta-prevista"
          legend={<Legend items={[{ label: 'Verificada', ink: true }, { label: 'O modelo teria previsto', color: C.backtest, dash: true }, { label: 'Previsão Snowflake ML', color: C.prev }, { label: 'Intervalo de 80%', color: C.band, band: true }]} />}
          foot={`${m.algoritmo}, treinado com ${num(m.dias_treino)} dias (${diaAno(m.treino_desde)} a ${diaAno(m.treino_ate)}) · ${m.variaveis.toLowerCase()} · erro médio na validação ${pct(m.mape_pct)}, ${pct(m.cobertura_pct, 0)} dos valores dentro do intervalo de 80%${btMape != null ? ` · nos últimos ${bt.length} dias, a tracejado: ${pct(btMape)}` : ''}.`}>
          <PeakChart data={o.pontas} p95={p95} record={record?.mw ?? null} />
        </ChartCard>

        <ChecksCard title="Os números coincidem com o balanço diário da REN" checks={checks} drop={/^Balanço diário [\d/]+ · /}
          sub={`Calculado no Snowflake a partir dos quartos de hora e comparado com o balanço publicado pela REN para ${diaSemana(days[last])}`} />
      </div>
      <AreaProvenance meta={o.meta} ml />
    </div>
  );
}
