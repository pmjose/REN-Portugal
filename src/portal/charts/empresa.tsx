import { Bar, BarChart, CartesianGrid, Cell, Line, LineChart, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { num } from '../data/fmt';
import { axisProps, niceScale, reduceMotion, useNarrow } from './scale';
import { Tip, type TipContent } from './kit';
import { STEP } from './empresa-series';

const anim = !reduceMotion;
const cursor = { fill: 'rgba(99, 197, 240, 0.08)' };

// ---------- Grouped bars: one group per category (a year, a business), one bar per series ----------
// A long category name (Obrigações do Tesouro a 10 anos) goes on two lines, split at the space nearest its middle.
function WrapTick({ x = 0, y = 0, payload, size = 12 }: { x?: number; y?: number; payload?: { value: string }; size?: number }) {
  const s = String(payload?.value ?? '');
  const spaces = [...s.matchAll(/ /g)].map(m => m.index ?? 0);
  const cut = s.length > 14 && spaces.length ? spaces.reduce((b, i) => (Math.abs(i - s.length / 2) < Math.abs(b - s.length / 2) ? i : b)) : -1;
  const lines = cut > 0 ? [s.slice(0, cut), s.slice(cut + 1)] : [s];
  return (
    <text x={x} y={y} textAnchor="middle" fontSize={size} className="recharts-text">
      {lines.map((l, k) => <tspan key={l} x={x} dy={k ? '1.2em' : '0.71em'}>{l}</tspan>)}
    </text>
  );
}
export type Series = { key: string; label: string; color: string };
export type GroupRow = { label: string } & Record<string, number | string | null>;
export function GroupedChart({ data, series, unit, digits = 1, height = 260 }: { data: GroupRow[]; series: Series[]; unit: string; digits?: number; height?: number }) {
  const narrow = useNarrow();
  const long = data.some(r => r.label.length > 14);
  const vals = data.flatMap(r => series.map(s => r[s.key])).filter((v): v is number => typeof v === 'number');
  const { domain, ticks } = niceScale(Math.min(0, ...vals), Math.max(...vals), 5);
  const tip = (p: GroupRow): TipContent => ({
    title: `${p.label} · ${unit}`,
    rows: series.filter(s => typeof p[s.key] === 'number').map(s => ({ name: s.label, value: num(p[s.key] as number, digits), color: s.color })),
  });
  return (
    <ResponsiveContainer width="100%" height={height}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="24%" barGap={2}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" interval={0} {...axisProps} height={long ? 44 : 30} tick={<WrapTick size={narrow ? 10.5 : 12} />} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<GroupRow> render={tip} />} cursor={cursor} />
        {domain[0] < 0 && <ReferenceLine y={0} stroke="var(--line-strong, #9AA5B4)" />}
        {series.map(s => <Bar key={s.key} dataKey={s.key} fill={s.color} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- A bridge: from a first total to a last one through the changes between them, M€ ----------
export type Step = { parcela: string; meur: number; tipo: 'total' | 'variacao' };
type StepPlot = Step & { base: number; size: number; fim: number };
export function BridgeChart({ data, unit = 'M€', digits = 1, zoom = false }: { data: Step[]; unit?: string; digits?: number; zoom?: boolean }) {
  const narrow = useNarrow();
  const rows = data.reduce<StepPlot[]>((acc, s) => {
    if (s.tipo === 'total') return [...acc, { ...s, base: Math.min(0, s.meur), size: Math.abs(s.meur), fim: s.meur }];
    const from = acc.at(-1)?.fim ?? 0, fim = from + s.meur;
    return [...acc, { ...s, base: Math.min(from, fim), size: Math.abs(s.meur), fim }];
  }, []);
  // A bridge between two large totals (net debt) starts its axis below its lowest step, so the changes stay readable.
  const lo = zoom ? 0.95 * Math.min(...rows.map(r => (r.tipo === 'total' ? r.fim : r.base))) : Math.min(0, ...rows.map(r => r.base));
  const { domain, ticks } = niceScale(lo, Math.max(...rows.map(r => r.base + r.size)), 5, !zoom);
  const tip = (p: StepPlot): TipContent => ({
    title: p.parcela,
    rows: [{ name: p.tipo === 'total' ? unit : `${p.meur > 0 ? 'Sobe' : 'Desce'}, ${unit}`, value: `${p.tipo === 'total' || p.meur < 0 ? '' : '+'}${num(p.meur, digits)}`, strong: true,
      color: p.tipo === 'total' ? STEP.total : p.meur > 0 ? STEP.sobe : STEP.desce }],
  });
  return (
    <ResponsiveContainer width="100%" height={40 + rows.length * (narrow ? 40 : 34)}>
      <BarChart data={rows} layout="vertical" margin={{ top: 4, right: narrow ? 12 : 28, bottom: 0, left: 0 }} barCategoryGap="22%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} allowDataOverflow tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="parcela" width={narrow ? 120 : 210} {...axisProps} tick={{ fontSize: narrow ? 11 : 12 }} />
        <Tooltip content={<Tip<StepPlot> render={tip} />} cursor={cursor} />
        <Bar dataKey="base" stackId="b" fill="transparent" isAnimationActive={false} />
        <Bar dataKey="size" stackId="b" isAnimationActive={anim}>
          {rows.map(r => <Cell key={r.parcela} fill={r.tipo === 'total' ? STEP.total : r.meur > 0 ? STEP.sobe : STEP.desce} />)}
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- The average cost of debt, year by year (%) ----------
export type RateRow = { label: string; pct: number };
export function RateChart({ data }: { data: RateRow[] }) {
  const tip = (p: RateRow): TipContent => ({ title: p.label, rows: [{ name: 'Custo médio da dívida', value: `${num(p.pct, 1)}%`, strong: true, color: STEP.total }] });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => r.pct)), 4);
  return (
    <ResponsiveContainer width="100%" height={240}>
      <LineChart data={data} margin={{ top: 12, right: 12, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" interval={0} {...axisProps} tick={{ fontSize: 11 }} />
        <YAxis domain={domain} ticks={ticks} width={36} tickFormatter={v => `${num(v, 1)}%`} {...axisProps} />
        <Tooltip content={<Tip<RateRow> render={tip} />} cursor={{ stroke: '#B9C1CC' }} />
        <Line dataKey="pct" type="monotone" className="p-ink-stroke" stroke={STEP.total} strokeWidth={2.2} dot={{ r: 3 }} isAnimationActive={anim} />
      </LineChart>
    </ResponsiveContainer>
  );
}
