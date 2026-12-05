import { Area, AreaChart, Bar, BarChart, CartesianGrid, ComposedChart, Line, LineChart, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { Gas, GasDay, GasMap, GasMonth } from '../data/types';
import { diaCurto, diaSemana, mes, mesCurto, mesNome, num, pct, qty, signed } from '../data/fmt';
import { C, ORIGIN_COLOUR, axisProps, finite, niceScale, reduceMotion } from './scale';
import { GAS_FLOWS as FLOWS, GAS_SEGMENTS as SEGMENTS, originNames } from './gas-series';
import { Tip, type TipContent } from './kit';

const anim = !reduceMotion;

// ---------- Balanço diário: REN's pipelines over mainland Portugal, with the day's flows at each entry point ----------
// The flows through Spain are published for the VIP Ibérico as a whole (Campo Maior and Valença do Minho together).
export function GasMapChart({ map, day }: { map: GasMap; day: GasDay }) {
  const at = (id: GasMap['pontos'][number]['id']) => map.pontos.find(p => p.id === id);
  const labels: { id: GasMap['pontos'][number]['id']; lines: string[]; dx: number; anchor: 'start' | 'end' }[] = [
    { id: 'sines', lines: ['Terminal de Sines', `entram ${num(day.e_sines)} GWh`], dx: 9, anchor: 'start' },
    { id: 'campo-maior', lines: ['Espanha, VIP Ibérico', `entram ${num(day.e_espanha)} · saem ${num(day.s_espanha)} GWh`], dx: -9, anchor: 'end' },
    { id: 'valenca', lines: ['Valença do Minho'], dx: 9, anchor: 'start' },
    { id: 'carrico', lines: ['Carriço', `injeção ${num(day.s_carrico)} · extração ${num(day.e_carrico)} GWh`], dx: 9, anchor: 'start' },
  ];
  return (
    <svg className="v-map" viewBox={`0 0 ${map.w} ${map.h}`} role="img" aria-label="Mapa dos gasodutos da rede de transporte de gás em Portugal continental e dos pontos de entrada">
      <path className="v-map-es" d={map.espanha} />
      <path className="v-map-pt" d={map.portugal} />
      <path d={map.gasodutos.d} fill="none" stroke={C.gas} strokeWidth={1.6} strokeLinecap="round" strokeLinejoin="round" />
      {labels.map(l => {
        const p = at(l.id);
        if (!p) return null;
        return (
          <g key={l.id}>
            <circle className="v-map-sub" cx={p.x} cy={p.y} r={4.2}><title>{p.nome}</title></circle>
            <text className="v-map-label" x={p.x + l.dx} y={p.y + (l.lines.length > 1 ? -3 : 4)} textAnchor={l.anchor}>
              {l.lines.map((t, i) => <tspan key={i} x={p.x + l.dx} dy={i ? 13 : 0} className={i ? 'is-value' : ''}>{t}</tspan>)}
            </text>
          </g>
        );
      })}
    </svg>
  );
}

// ---------- Balanço diário: consumption over the gas day, hour by hour, by segment ----------
type HourRow = { t: string; eletrico: number | null; distribuicao: number | null; ap: number | null; uag: number | null; total: number | null };

export function GasHoursChart({ hours }: { hours: Gas['horas'][number] }) {
  const rows: HourRow[] = hours.t.map((t, i) => ({ t, eletrico: hours.eletrico[i], distribuicao: hours.distribuicao[i], ap: hours.ap[i], uag: hours.uag[i], total: hours.total[i] }));
  const tip = (p: HourRow): TipContent => ({
    title: `${p.t} · MW médios nessa hora`,
    rows: [...[...SEGMENTS].reverse().map(s => ({ name: s.label, value: num(p[s.k]), color: s.color })), { name: 'Consumo', value: num(p.total), ink: true, strong: true }],
  });
  const { domain, ticks } = niceScale(0, Math.max(...finite(rows.map(r => r.total))), 5);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <AreaChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="t" interval={2} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<HourRow> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        {SEGMENTS.map(s => <Area key={s.k} dataKey={s.k} stackId="s" type="monotone" stroke={s.color} fill={s.color} fillOpacity={0.75} isAnimationActive={anim} />)}
      </AreaChart>
    </ResponsiveContainer>
  );
}

// ---------- Entries into and exits from the transmission network, day by day or month by month (GWh) ----------
type FlowRow = { key: string; label: string } & Record<(typeof FLOWS)[number]['k'], number | null>;

function FlowBars({ rows, title, height = 280 }: { rows: FlowRow[]; title: (r: FlowRow) => string; height?: number }) {
  const tip = (p: FlowRow): TipContent => ({
    title: title(p),
    rows: FLOWS.map(f => ({ name: f.label, value: num(Math.abs(p[f.k] ?? 0)), color: f.color })),
  });
  const lo = Math.min(...rows.map(r => FLOWS.filter(f => f.sign < 0).reduce((s, f) => s + (r[f.k] ?? 0), 0)));
  const hi = Math.max(...rows.map(r => FLOWS.filter(f => f.sign > 0).reduce((s, f) => s + (r[f.k] ?? 0), 0)));
  const { domain, ticks } = niceScale(lo, hi, 6);
  const step = Math.max(1, Math.round(rows.length / 8));
  return (
    <ResponsiveContainer width="100%" height={height}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} stackOffset="sign">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" interval={step - 1} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(Math.abs(v))} {...axisProps} />
        <Tooltip content={<Tip<FlowRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <ReferenceLine y={0} className="p-today-line" />
        {FLOWS.map(f => <Bar key={f.k} dataKey={f.k} stackId="f" fill={f.color} fillOpacity={f.sign < 0 ? 0.7 : 1} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}

const signedFlows = (x: GasDay | GasMonth) =>
  Object.fromEntries(FLOWS.map(f => [f.k, x[f.k] == null ? null : f.sign * (x[f.k] as number)])) as Record<(typeof FLOWS)[number]['k'], number | null>;

export function GasDayFlowsChart({ days }: { days: GasDay[] }) {
  const rows: FlowRow[] = days.map(d => ({ key: d.d, label: diaCurto(d.d), ...signedFlows(d) }));
  return <FlowBars rows={rows} title={r => `${diaSemana(r.key)} · GWh`} />;
}

export function GasMonthFlowsChart({ months }: { months: GasMonth[] }) {
  const rows: FlowRow[] = months.map(m => ({ key: m.m, label: `${mesCurto(m.m)} ${m.m.slice(2, 4)}`, ...signedFlows(m) }));
  return <FlowBars rows={rows} title={r => `${mes(r.key)} · GWh`} height={300} />;
}

// ---------- Balanço mensal: REN's supply by origin, year by year since 2010 (LNG unloaded by country, net imports from Spain) ----------
type OriginYear = { ano: string; meses: number; total: number } & Record<string, number | string>;
export function GasOriginChart({ data }: { data: Gas['origem'] }) {
  const names = originNames(data);
  const years = new Map<string, OriginYear>();
  const months = new Map<string, Set<string>>();
  for (const o of data) {
    const y = o.m.slice(0, 4);
    const r = years.get(y) ?? ({ ano: y, meses: 0, total: 0 } as OriginYear);
    r[o.origem] = ((r[o.origem] as number | undefined) ?? 0) + o.gwh;
    r.total += o.gwh;
    years.set(y, r);
    months.set(y, (months.get(y) ?? new Set()).add(o.m));
  }
  const rows = [...years.values()].map(r => {
    const out: OriginYear = { ano: r.ano, meses: months.get(r.ano)?.size ?? 0, total: r.total };
    for (const n of names) out[n] = r.total ? (100 * ((r[n] as number | undefined) ?? 0)) / r.total : 0;
    return out;
  });
  const tip = (p: OriginYear): TipContent => ({
    title: `${p.ano}${p.meses < 12 ? ` · ${p.meses} meses` : ''} · % do aprovisionamento`,
    rows: names.filter(n => (p[n] as number) >= 0.05).map(n => ({ name: n, value: pct(p[n] as number), color: ORIGIN_COLOUR[n] ?? C.outra })),
    note: `${num(p.total)} GWh de aprovisionamento no ano`,
  });
  return (
    <ResponsiveContainer width="100%" height={300}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="18%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" interval={1} {...axisProps} />
        <YAxis domain={[0, 100]} ticks={[0, 25, 50, 75, 100]} width={44} tickFormatter={v => `${v}%`} {...axisProps} />
        <Tooltip content={<Tip<OriginYear> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        {names.map(n => <Bar key={n} dataKey={n} stackId="o" fill={ORIGIN_COLOUR[n] ?? C.outra} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Evolução do consumo: each year since 2010 by segment (the current year to date) ----------
type YearRow = Gas['anual'][number] & { label: string };
export function GasYearsChart({ data }: { data: Gas['anual'] }) {
  const rows: YearRow[] = data.map(y => ({ ...y, label: y.meses < 12 ? `${y.ano}*` : String(y.ano) }));
  const tip = (p: YearRow): TipContent => ({
    title: `${p.ano}${p.meses < 12 ? ` · janeiro a ${mesNome(`${p.ano}-${String(p.meses).padStart(2, '0')}-01`)}` : ''} · GWh`,
    rows: [
      { name: 'Produção de eletricidade', value: num(p.eletrico), color: C.eletrico },
      { name: 'Segmento convencional', value: num(p.convencional), color: C.distribuicao },
      { name: 'Consumo', value: num(p.consumo), ink: true, strong: true },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...rows.map(r => r.consumo)), 5);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="20%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" interval={1} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={56} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<YearRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="convencional" stackId="y" fill={C.distribuicao} isAnimationActive={anim} />
        <Bar dataKey="eletrico" stackId="y" fill={C.eletrico} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Evolução do consumo: REN's variation of the last 12 months, total and by segment ----------
type VarRow = Gas['variacoes'][number];
export function GasVariationChart({ data }: { data: VarRow[] }) {
  const rows = data.filter(v => v.var_12m != null);
  const tip = (p: VarRow): TipContent => ({
    title: `12 meses até ${mes(p.m)} · face aos 12 anteriores`,
    rows: [
      { name: 'Consumo total', value: `${signed(p.var_12m)}%`, ink: true, strong: true },
      { name: 'Segmento convencional', value: `${signed(p.conv_var_12m)}%`, color: C.distribuicao },
      { name: 'Produção de eletricidade', value: `${signed(p.elet_var_12m)}%`, color: C.eletrico },
    ],
  });
  const vals = finite(rows.flatMap(r => [r.var_12m, r.conv_var_12m]));
  const { domain, ticks } = niceScale(Math.min(...vals), Math.max(...vals), 6);
  const step = Math.max(1, Math.round(rows.length / 8));
  return (
    <ResponsiveContainer width="100%" height={280}>
      <LineChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" interval={step - 1} tickFormatter={m => `${mesCurto(m)} ${m.slice(2, 4)}`} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={48} tickFormatter={v => `${num(v)}%`} {...axisProps} allowDataOverflow />
        <Tooltip content={<Tip<VarRow> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        <ReferenceLine y={0} className="p-today-line" />
        <Line dataKey="conv_var_12m" type="monotone" stroke={C.distribuicao} strokeWidth={1.6} dot={false} isAnimationActive={anim} />
        <Line dataKey="var_12m" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.2} dot={false} isAnimationActive={anim} />
      </LineChart>
    </ResponsiveContainer>
  );
}

// ---------- Evolução do consumo: the conventional segment, the backtest and the Snowflake ML forecast (GWh/day) ----------
type FcRow = Gas['previsao'][number];
const fcTip = (p: FcRow): TipContent => ({
  title: `${diaSemana(p.d)} · segmento convencional, GWh`,
  rows: [
    ...(p.real != null ? [{ name: 'Verificado', value: num(p.real), ink: true, strong: true }] : []),
    ...(p.backtest != null ? [{ name: 'O modelo teria previsto', value: num(p.backtest, 1), color: C.backtest }] : []),
    ...(p.prev != null ? [{ name: 'Previsão Snowflake ML', value: num(p.prev, 1), color: C.prev, strong: true }] : []),
  ],
  note: p.min != null && p.max != null ? `Intervalo de 80%: ${num(p.min, 1)} a ${num(p.max, 1)} GWh` : undefined,
});

export function GasForecastChart({ data }: { data: FcRow[] }) {
  const pts = data.map(p => ({ ...p, band: p.min != null && p.max != null ? [p.min, p.max] : null }));
  const vals = finite(data.flatMap(p => [p.real, p.max, p.min, p.backtest]));
  const { domain, ticks } = niceScale(Math.min(...vals), Math.max(...vals), 5, false);
  const lastReal = [...data].reverse().find(p => p.real != null)?.d;
  const step = Math.max(1, Math.round(data.length / 8));
  const xt = data.filter((_, i) => i % step === 0).map(p => p.d);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={pts} margin={{ top: 14, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={xt} interval="preserveStartEnd" minTickGap={6} tickFormatter={diaCurto} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={48} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<FcRow> render={fcTip} />} cursor={{ strokeDasharray: '3 3' }} />
        {lastReal && <ReferenceLine x={lastReal} className="p-today-line" strokeDasharray="3 3" />}
        <Area dataKey="band" type="monotone" stroke="none" fill={C.band} fillOpacity={0.3} isAnimationActive={anim} />
        <Line dataKey="real" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.2} dot={false} connectNulls={false} isAnimationActive={anim} />
        <Line dataKey="backtest" type="monotone" stroke={C.backtest} strokeWidth={1.6} strokeDasharray="5 3" dot={false} isAnimationActive={anim} />
        <Line dataKey="prev" type="monotone" stroke={C.prev} strokeWidth={2.4} dot={{ r: 2.5, fill: C.prev }} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Evolução do consumo: how much a cold working day adds, year by year (our regression) ----------
type SensRow = Gas['sensibilidade'][number];
export function GasSensitivityChart({ data }: { data: SensRow[] }) {
  const tip = (p: SensRow): TipContent => ({
    title: `${p.ano} · ${num(p.dias)} dias úteis`,
    rows: [
      { name: 'Por grau-dia de aquecimento', value: `${qty(p.gwh_por_grau_dia)} GWh`, color: C.distribuicao, strong: true },
      { name: 'Consumo de um dia útil a 16 °C', value: `${qty(p.gwh_a_16)} GWh`, ink: true },
    ],
    note: `R² ${num(p.r2, 2)}: a temperatura explica essa parte da variação de um dia para o outro`,
  });
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.map(d => d.gwh_por_grau_dia))), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="22%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" interval={1} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} tickFormatter={v => num(v, 1)} {...axisProps} />
        <Tooltip content={<Tip<SensRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="gwh_por_grau_dia" fill={C.distribuicao} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Evolução do consumo: the average gas day of a few years, hour by hour (MW) ----------
type ProfRow = { hora: string } & Record<string, number | string | null>;
export function GasProfileChart({ data, years, colours }: { data: Gas['perfil']; years: number[]; colours: string[] }) {
  const hours = [...new Map(data.filter(p => p.ano === years[years.length - 1]).sort((a, b) => a.ordem - b.ordem).map(p => [p.hora, p.ordem])).keys()];
  const rows: ProfRow[] = hours.map(h => {
    const r: ProfRow = { hora: h };
    for (const y of years) r[`y${y}`] = data.find(p => p.ano === y && p.hora === h)?.total ?? null;
    return r;
  });
  const tip = (p: ProfRow): TipContent => ({
    title: `${p.hora} · consumo médio, MW`,
    rows: [...years].reverse().map((y, i) => ({ name: String(y), value: num(p[`y${y}`] as number | null), color: colours[years.length - 1 - i], strong: i === 0 })),
  });
  const { domain, ticks } = niceScale(0, Math.max(...finite(rows.flatMap(r => years.map(y => r[`y${y}`] as number | null)))), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <LineChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="hora" interval={2} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<ProfRow> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        {years.map((y, i) => <Line key={y} dataKey={`y${y}`} type="monotone" stroke={colours[i]} strokeWidth={i === years.length - 1 ? 2.4 : 1.5} dot={false} isAnimationActive={anim} />)}
      </LineChart>
    </ResponsiveContainer>
  );
}

// ---------- Mercado: the monthly gas price in Portugal and Spain, and the electricity price beside it (€/MWh) ----------
type MktRow = Gas['mercado_mensal'][number];
export function GasPriceChart({ data }: { data: MktRow[] }) {
  const tip = (p: MktRow): TipContent => ({
    title: `${mes(p.m)} · €/MWh, média do mês`,
    rows: [
      { name: 'Gás, Portugal', value: num(p.pt, 2), color: C.gas, strong: true },
      { name: 'Gás, Espanha', value: num(p.es, 2), color: C.es },
      { name: 'Eletricidade, Portugal', value: num(p.eletricidade, 2), color: C.pt },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.flatMap(d => [d.pt, d.es, d.eletricidade]))), 5);
  const step = Math.max(1, Math.round(data.length / 8));
  return (
    <ResponsiveContainer width="100%" height={300}>
      <LineChart data={data} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" interval={step - 1} tickFormatter={m => `${mesCurto(m)} ${m.slice(2, 4)}`} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<MktRow> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Line dataKey="eletricidade" type="monotone" stroke={C.pt} strokeWidth={1.5} dot={false} isAnimationActive={anim} />
        <Line dataKey="es" type="monotone" stroke={C.es} strokeWidth={1.5} strokeDasharray="5 3" dot={false} isAnimationActive={anim} />
        <Line dataKey="pt" type="monotone" stroke={C.gas} strokeWidth={2.4} dot={false} isAnimationActive={anim} />
      </LineChart>
    </ResponsiveContainer>
  );
}

// ---------- Mercado: gas traded in the Portuguese zone of MIBGAS each month, by product (GWh) ----------
type VolRow = MktRow & { diario: number; intradiario: number; fim: number };
export function GasVolumeChart({ data }: { data: MktRow[] }) {
  const rows: VolRow[] = data.map(d => ({ ...d, diario: (d.diario_mwh ?? 0) / 1000, intradiario: (d.intradiario_mwh ?? 0) / 1000, fim: (d.fim_de_semana_mwh ?? 0) / 1000 }));
  const tip = (p: VolRow): TipContent => ({
    title: `${mes(p.m)} · GWh negociados`,
    rows: [
      { name: 'Intradiário', value: num(p.intradiario, 1), color: C.gas },
      { name: 'Diário', value: num(p.diario, 1), color: C.pt },
      { name: 'Fim de semana', value: num(p.fim, 1), color: C.media },
      { name: 'Total', value: num((p.total_mwh ?? 0) / 1000, 1), ink: true, strong: true },
    ],
    note: p.dias_negociacao_diaria != null ? `${num(p.dias_negociacao_diaria)} dias com negócio no produto diário` : undefined,
  });
  const { domain, ticks } = niceScale(0, Math.max(...rows.map(r => r.diario + r.intradiario + r.fim)), 5);
  const step = Math.max(1, Math.round(rows.length / 8));
  return (
    <ResponsiveContainer width="100%" height={280}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" interval={step - 1} tickFormatter={m => `${mesCurto(m)} ${m.slice(2, 4)}`} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<VolRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="diario" stackId="v" fill={C.pt} isAnimationActive={anim} />
        <Bar dataKey="intradiario" stackId="v" fill={C.gas} isAnimationActive={anim} />
        <Bar dataKey="fim" stackId="v" fill={C.media} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Mercado: the day's price and the imbalance prices REN's balancing sets, last 12 months (€/MWh) ----------
type ImbRow = Gas['mercado_diario'][number] & { band: [number, number] | null };
export function GasImbalanceChart({ data }: { data: Gas['mercado_diario'] }) {
  const rows: ImbRow[] = data.map(d => ({ ...d, band: d.desequilibrio_venda != null && d.desequilibrio_compra != null ? [d.desequilibrio_venda, d.desequilibrio_compra] : null }));
  const tip = (p: ImbRow): TipContent => ({
    title: `${diaSemana(p.d)} · €/MWh`,
    rows: [
      { name: 'Preço do dia (MIBGAS)', value: num(p.pt, 2), color: C.gas, strong: true },
      { name: 'Desequilíbrio, compra', value: num(p.desequilibrio_compra, 2), color: C.alerta },
      { name: 'Desequilíbrio, venda', value: num(p.desequilibrio_venda, 2), color: C.pt },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.flatMap(d => [d.pt, d.desequilibrio_compra]))), 5);
  const step = Math.max(1, Math.round(rows.length / 8));
  const xt = rows.filter((_, i) => i % step === 0).map(p => p.d);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <ComposedChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={xt} tickFormatter={diaCurto} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<ImbRow> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Area dataKey="band" type="stepAfter" stroke="none" fill={C.media} fillOpacity={0.28} isAnimationActive={anim} />
        <Line dataKey="pt" type="monotone" stroke={C.gas} strokeWidth={2} dot={false} connectNulls isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}
