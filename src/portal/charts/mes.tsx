import { Bar, BarChart, CartesianGrid, ComposedChart, Line, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { MonthDay, SourceCompare } from '../data/types';
import { diaSemana, num, pct, signed } from '../data/fmt';
import { C, SOURCE_LABEL, axisProps, finite, niceScale, reduceMotion } from './scale';
import { Tip, type TipContent } from './kit';

const anim = !reduceMotion;
const dayNum = (iso: string) => String(Number(iso.slice(8, 10)));
const monthTicks = (data: { d: string }[]) => data.map(p => p.d).filter(d => [1, 5, 10, 15, 20, 25, 30].includes(Number(d.slice(8, 10))));

// ---------- The month day by day: supply by source and consumption ----------
const STACK = ['hidrica', 'eolica', 'solar', 'biomassa', 'gas', 'outra', 'saldo'] as const;
const colorOf = (k: (typeof STACK)[number]) => (k === 'saldo' ? C.importacao : C[k]);

const mixTip = (p: MonthDay): TipContent => ({
  title: diaSemana(p.d),
  rows: [
    ...STACK.filter(k => (p[k] ?? 0) > 0).map(k => ({ name: SOURCE_LABEL[k], value: `${num(p[k])} GWh`, color: colorOf(k) })),
    { name: 'Consumo', value: `${num(p.consumo)} GWh`, ink: true, strong: true },
    { name: 'Renováveis', value: pct(p.renovavel_pct) },
  ],
});

export function MonthMixChart({ data }: { data: MonthDay[] }) {
  const top = Math.max(...data.map(p => STACK.reduce((s, k) => s + (p[k] ?? 0), 0)), ...finite(data.map(p => p.consumo)));
  const { domain, ticks } = niceScale(0, top, 5);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={monthTicks(data)} interval="preserveStartEnd" minTickGap={6} tickFormatter={dayNum} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<MonthDay> render={mixTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        {STACK.map((k, i) => (
          <Bar key={k} dataKey={k} stackId="m" fill={colorOf(k)} radius={i === STACK.length - 1 ? [3, 3, 0, 0] : undefined} isAnimationActive={anim} />
        ))}
        <Line dataKey="consumo" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.2} dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Prices by day and market splitting ----------
const priceTip = (p: MonthDay): TipContent => ({
  title: diaSemana(p.d),
  rows: [
    { name: 'Portugal', value: `${num(p.pt, 2)} €/MWh`, color: C.pt, strong: true },
    { name: 'Espanha', value: `${num(p.es, 2)} €/MWh`, color: C.es },
    { name: 'Separação de mercado', value: pct(p.separacao_pct), color: C.anterior },
  ],
});

export function MonthPriceChart({ data }: { data: MonthDay[] }) {
  const vals = finite(data.flatMap(p => [p.pt, p.es]));
  const { domain, ticks } = niceScale(Math.min(...vals), Math.max(...vals), 5, false);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={data} margin={{ top: 8, right: 0, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={monthTicks(data)} interval="preserveStartEnd" minTickGap={6} tickFormatter={dayNum} {...axisProps} />
        <YAxis yAxisId="eur" domain={domain} ticks={ticks} width={40} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis yAxisId="pct" orientation="right" domain={[0, 100]} ticks={[0, 25, 50, 75, 100]} width={40} tickFormatter={v => `${v}%`} {...axisProps} />
        <Tooltip content={<Tip<MonthDay> render={priceTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar yAxisId="pct" dataKey="separacao_pct" fill={C.anterior} fillOpacity={0.55} radius={[3, 3, 0, 0]} isAnimationActive={anim} />
        <Line yAxisId="eur" dataKey="es" type="monotone" stroke={C.es} strokeWidth={1.6} strokeDasharray="5 3" dot={false} isAnimationActive={anim} />
        <Line yAxisId="eur" dataKey="pt" type="monotone" stroke={C.pt} strokeWidth={2.4} dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Each source against the same month a year before ----------
type CmpRow = SourceCompare & { var: number | null };
const cmpTip = (p: CmpRow): TipContent => ({
  title: p.fonte,
  rows: [
    { name: 'Este ano', value: `${num(p.atual)} GWh`, color: C.atual, strong: true },
    { name: 'Ano anterior', value: `${num(p.anterior)} GWh`, color: C.anterior },
    { name: 'Variação', value: `${signed(p.var)}%` },
  ],
});

export function SourcesCompareChart({ data }: { data: SourceCompare[] }) {
  const rows: CmpRow[] = data.map(s => ({ ...s, var: s.atual != null && s.anterior ? Number((100 * (s.atual / s.anterior - 1)).toFixed(1)) : null }));
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.flatMap(s => [s.atual, s.anterior]))), 4);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <BarChart data={rows} layout="vertical" margin={{ top: 4, right: 12, bottom: 0, left: 0 }} barGap={2}>
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="fonte" width={116} interval="preserveStartEnd" minTickGap={6} {...axisProps} />
        <Tooltip content={<Tip<CmpRow> render={cmpTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="anterior" fill={C.anterior} radius={[0, 3, 3, 0]} barSize={10} isAnimationActive={anim} />
        <Bar dataKey="atual" fill={C.atual} radius={[0, 3, 3, 0]} barSize={10} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Gas by day: power sector and conventional segment ----------
const gasTip = (p: MonthDay): TipContent => ({
  title: diaSemana(p.d),
  rows: [
    { name: 'Produção de eletricidade', value: `${num(p.gas_eletrico)} GWh`, color: C.gas },
    { name: 'Segmento convencional', value: `${num(p.gas_convencional)} GWh`, color: C.hidrica },
  ],
});

export function MonthGasChart({ data }: { data: MonthDay[] }) {
  const { domain, ticks } = niceScale(0, Math.max(...data.map(p => (p.gas_eletrico ?? 0) + (p.gas_convencional ?? 0))), 4);
  return (
    <ResponsiveContainer width="100%" height={240}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={monthTicks(data)} interval="preserveStartEnd" minTickGap={6} tickFormatter={dayNum} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<MonthDay> render={gasTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="gas_convencional" stackId="g" fill={C.hidrica} isAnimationActive={anim} />
        <Bar dataKey="gas_eletrico" stackId="g" fill={C.gas} radius={[3, 3, 0, 0]} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}
