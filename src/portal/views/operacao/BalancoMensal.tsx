import { useState } from 'react';
import type { BalanceCell, Operacao } from '../../data/types';
import { useOperacao } from '../../data/store';
import { diaAno, mes, mesCurto, mesNome, num, pct, signed } from '../../data/fmt';
import { MonthlyPeaksChart, StorageChart, YearMixChart } from '../../charts/operacao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, PeriodReading, Stepper } from '../area-kit';

type Month = Operacao['meses'][number];
type Row = Operacao['linhas'][number];

const change = (a: number | null | undefined, b: number | null | undefined) => (a != null && b != null && a >= 1 && b >= 1 ? (100 * a) / b - 100 : null);
const signedPct = (v: number | null) => (v == null ? '—' : `${signed(v)}%`);
const cellOf = (m: Month, t: string): BalanceCell => m.l[t] ?? { g: null };
// «2026-11-25 19:30» as «25 nov, 19:30»
const when = (q: string | null | undefined) => (q ? `${Number(q.slice(8, 10))} ${mesCurto(`${q.slice(0, 7)}-01`)}, ${q.slice(11, 16)}` : '—');

/** REN's monthly balance: the month and the same month a year before, January to date in both years, and the month's peak. */
function MonthlyBalance({ month, rows }: { month: Month; rows: Row[] }) {
  const y = Number(month.m.slice(0, 4));
  const name = mesNome(month.m);
  return (
    <div className="v-table-wrap">
      <table className="v-table v-balance">
        <thead>
          <tr>
            <th />
            <th className="is-group" colSpan={3}>{name[0].toUpperCase() + name.slice(1)}</th>
            <th className="is-group" colSpan={3}>Janeiro a {name}</th>
            <th className="is-group" colSpan={2}>Ponta do mês</th>
          </tr>
          <tr>
            <th>Linha do balanço</th>
            <th className="is-num">{y}, GWh</th><th className="is-num">{y - 1}, GWh</th><th className="is-num">Variação</th>
            <th className="is-num">{y}, GWh</th><th className="is-num">{y - 1}, GWh</th><th className="is-num">Variação</th>
            <th className="is-num">MW</th><th className="is-num">Dia e hora</th>
          </tr>
        </thead>
        <tbody>
          {rows.filter(r => month.l[r.tipo]).map(r => {
            const c = cellOf(month, r.tipo);
            const peak = r.ponta && c.p ? c.p : null;
            return (
              <tr key={r.tipo} className={`is-l${r.nivel}`}>
                <td>{r.rotulo}</td>
                <td className="is-num">{num(c.g)}</td><td className="is-num">{num(c.a)}</td><td className="is-num">{signedPct(change(c.g, c.a))}</td>
                <td className="is-num">{num(c.y)}</td><td className="is-num">{num(c.ay)}</td><td className="is-num">{signedPct(change(c.y, c.ay))}</td>
                <td className={`is-num${peak ? '' : ' is-dim'}`}>{peak ? num(peak) : '—'}</td>
                <td className={`is-num${peak ? '' : ' is-dim'}`}>{peak ? when(c.q) : '—'}</td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

export default function BalancoMensal() {
  const s = useOperacao();
  const [pick, setPick] = useState<number | null>(null);
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const o = s.data;
  const page = o.paginas['balanco-mensal'];
  const months = o.meses.map(m => m.m);
  const last = months.length - 1;
  const i = pick ?? last;
  const month = o.meses[i];
  const L = (t: string) => cellOf(month, t);
  const prev = o.meses.find(m => m.m === `${Number(month.m.slice(0, 4)) - 1}${month.m.slice(4)}`);
  const lastYear = mes(`${Number(month.m.slice(0, 4)) - 1}${month.m.slice(4)}`);

  const ren = L('PRODUCAO_RENOVAVEL');
  const total = L('PRODUCAO_TOTAL');
  const gas = L('GAS_NATURAL');
  const pump = L('CONSUMO_BOMBAGEM');
  const back = L('PRODUCAO_BOMBAGEM');
  const batIn = L('INJECAO_BATERIAS');
  const batOut = L('CONSUMO_BATERIAS');
  const windRecord = o.recordes.find(r => r.tipo === 'EOLICA');
  const lastCoal = [...o.historico].reverse().find(h => (h.carvao ?? 0) > 0);
  const coalTop = o.historico.reduce<(typeof o.historico)[number] | null>((b, h) => ((h.carvao ?? 0) > (b?.carvao ?? 0) ? h : b), null);
  const checks = o.verificacao.filter(c => c.nome.startsWith('Balanço mensal'));
  const hasBatteries = (batIn.g ?? 0) > 0 || (batOut.g ?? 0) > 0;

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={o.meta}>Balanço mensal de {mes(month.m)}, publicado pela REN no Data Hub</AreaFreshness>
        <div className="v-toolbar-actions">
          <Stepper items={months} index={i} onChange={setPick} label={m => mes(m)} />
          <CoworkButton />
        </div>
      </div>

      <PeriodReading page={page} latest={i === last} latestLabel={mes(months[last])} onLatest={() => setPick(null)} />

      <div className="v-kpis">
        <Kpi label="Ponta do consumo do mês" scope={mes(month.m)} value={num(L('CONSUMO').p)} unit="MW"
          delta={{ text: when(L('CONSUMO').q), tone: 'neutral' }}
          note={prev ? `${lastYear}: ${num(prev.l.CONSUMO?.p)} MW, a ${when(prev.l.CONSUMO?.q)}` : undefined} />
        <Kpi label="Ponta da produção eólica" scope={mes(month.m)} value={num(L('EOLICA').p)} unit="MW"
          delta={{ text: when(L('EOLICA').q), tone: 'neutral' }}
          note={windRecord ? `Ponta histórica: ${num(windRecord.mw)} MW, a ${diaAno(windRecord.dia)} às ${windRecord.hora}` : undefined} />
        <Kpi label="Produção renovável" scope={mes(month.m)} value={num(ren.g)} unit="GWh"
          delta={{ text: `${signedPct(change(ren.g, ren.a))} face a ${lastYear}`, tone: 'neutral' }}
          note={`${pct(ren.g != null && total.g ? (100 * ren.g) / total.g : null)} da produção nacional, sem contar o saldo importador`} />
        <Kpi label="Produção a gás natural" scope={mes(month.m)} value={num(gas.g)} unit="GWh"
          delta={{ text: `${signedPct(change(gas.g, gas.a))} face a ${lastYear}`, tone: 'neutral' }}
          note={`Ciclo combinado ${num(L('GAS_NATURAL_CICLO_COMBINADO').g)} GWh · cogeração ${num(L('GAS_NATURAL_COGERACAO').g)} GWh`} />
        <Kpi label="Energia devolvida pela bombagem" scope={mes(month.m)} value={pct(pump.g ? (100 * (back.g ?? 0)) / pump.g : null, 0)}
          delta={{ text: `${num(back.g)} GWh produzidos, de ${num(pump.g)} GWh consumidos a bombear`, tone: 'neutral' }}
          note={`${lastYear}: ${pct(pump.a ? (100 * (back.a ?? 0)) / pump.a : null, 0)} (${num(back.a)} de ${num(pump.a)} GWh)`} />
        <Kpi label="Baterias" scope={mes(month.m)} value={hasBatteries ? num(batIn.g) : '—'} unit={hasBatteries ? 'GWh injetados' : undefined}
          delta={{ text: hasBatteries ? `Carregaram ${num(batOut.g)} GWh` : 'Sem baterias no balanço deste mês', tone: 'neutral' }}
          note={hasBatteries && batIn.p ? `Ponta de injeção de ${num(batIn.p)} MW, a ${when(batIn.q)}` : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title={`Balanço energético de ${mes(month.m)}`} ask="balanco-mes"
          sub={`As linhas do balanço mensal da REN, face a ${lastYear}, com o acumulado do ano e a ponta de cada linha`}
          foot="As pontas são máximos de um quarto de hora. Saldo importador positivo: Portugal importou. Importação e exportação em valores comerciais, como no balanço da REN.">
          <MonthlyBalance month={month} rows={o.linhas} />
        </ChartCard>

        <ChartCard wide title="Produção por fonte e consumo, ano a ano desde 2011" ask="historico"
          sub={`GWh por ano; ${months[last].slice(0, 4)} de janeiro a ${mesNome(months[last])}`}
          legend={<Legend items={[
            { label: 'Carvão', color: C.carvao }, { label: 'Gás natural', color: C.gas }, { label: 'Outra térmica', color: C.outra }, { label: 'Hídrica', color: C.hidrica },
            { label: 'Eólica', color: C.eolica }, { label: 'Solar', color: C.solar }, { label: 'Biomassa', color: C.biomassa }, { label: 'Saldo importador', color: C.importacao }, { label: 'Consumo', ink: true },
          ]} />}
          foot={`As barras somam a produção nacional e o saldo importador dos meses importadores; o consumo não inclui a bombagem.${coalTop && lastCoal ? ` Carvão: máximo mensal de ${num(coalTop.carvao)} GWh em ${mes(coalTop.m)}, última produção em ${mes(lastCoal.m)} (${num(lastCoal.carvao)} GWh).` : ''}`}>
          <YearMixChart data={o.historico} />
        </ChartCard>

        <ChartCard title="Bombagem e baterias, mês a mês" sub="Últimos 36 meses, GWh: o que voltou à rede acima de zero, o consumo abaixo" ask="armazenamento"
          legend={<Legend items={[{ label: 'Produção por bombagem', color: C.hidrica }, { label: 'Injeção de baterias', color: C.baterias }, { label: 'Consumo em bombagem', color: C.bombagem }]} />}>
          <StorageChart data={o.historico} />
        </ChartCard>

        <ChartCard title="As pontas de cada mês" sub={`${mes(months[0])} a ${mes(months[last])}, MW num quarto de hora`}
          legend={<Legend items={[{ label: 'Consumo', ink: true }, { label: 'Eólica', color: C.eolica }, { label: 'Solar', color: C.solar }, { label: 'Saldo importador', color: C.importacao }]} />}>
          <MonthlyPeaksChart data={o.meses} />
        </ChartCard>

        <ChecksCard title="Os números coincidem com o balanço mensal da REN" checks={checks} drop={/^Balanço mensal \S+ · /}
          sub={`Calculado no Snowflake e comparado com o balanço publicado pela REN para ${mes(months[last])}`} />
      </div>
      <AreaProvenance meta={o.meta} />
    </div>
  );
}
