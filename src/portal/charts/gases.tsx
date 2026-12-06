import { Bar, CartesianGrid, ComposedChart, Line, ReferenceArea, ReferenceLine, ResponsiveContainer, Scatter, Tooltip, XAxis, YAxis } from 'recharts';
import { diaCurto, diaSemana, num } from '../data/fmt';
import { C, axisProps, finite, niceScale, reduceMotion } from './scale';
import { Tip, type TipContent } from './kit';

const anim = !reduceMotion;

// ---------- Qualidade do gás: a value's range at each monitored point (minimum to maximum, with the median) ----------
export type RangeRow = { ponto: string; min: number; max: number; mediana?: number | null };
type RangePlot = RangeRow & { span: [number, number] };
export function PointRangeChart({ data, unit, limits, digits = 2, color }: {
  data: RangeRow[]; unit: string; limits?: { min?: number | null; max?: number | null }; digits?: number; color?: string;
}) {
  const rows: RangePlot[] = data.map(r => ({ ...r, span: [r.min, r.max] }));
  const tip = (p: RangePlot): TipContent => ({
    title: `${p.ponto} · ${unit}`,
    rows: [
      { name: 'Máximo', value: num(p.max, digits), color: color ?? C.gas },
      ...(p.mediana != null ? [{ name: 'Mediana', value: num(p.mediana, digits), ink: true, strong: true }] : []),
      { name: 'Mínimo', value: num(p.min, digits), color: color ?? C.gas },
    ],
  });
  const lo = Math.min(...rows.map(r => r.min), limits?.min ?? Infinity);
  const hi = Math.max(...rows.map(r => r.max), limits?.max ?? -Infinity);
  const pad = (hi - lo) * 0.08;
  const { domain, ticks } = niceScale(lo - pad, hi + pad, 5, false);
  return (
    <ResponsiveContainer width="100%" height={70 + rows.length * 30}>
      <ComposedChart data={rows} layout="vertical" margin={{ top: 24, right: 24, bottom: 0, left: 0 }} barCategoryGap="34%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v, 1)} {...axisProps} />
        <YAxis type="category" dataKey="ponto" width={190} {...axisProps} />
        <Tooltip content={<Tip<RangePlot> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        {limits?.min != null && limits?.max != null && <ReferenceArea x1={limits.min} x2={limits.max} fill={C.media} fillOpacity={0.08} />}
        {limits?.min != null && <ReferenceLine x={limits.min} stroke={C.alerta} strokeDasharray="6 4" label={{ value: `Mínimo regulamentar: ${num(limits.min, digits)}`, position: 'top', className: 'p-ref-label' }} />}
        {limits?.max != null && <ReferenceLine x={limits.max} stroke={C.alerta} strokeDasharray="6 4" label={{ value: `Máximo regulamentar: ${num(limits.max, digits)}`, position: 'top', className: 'p-ref-label' }} />}
        <Bar dataKey="span" fill={color ?? C.gas} fillOpacity={0.55} isAnimationActive={anim} />
        {rows.some(r => r.mediana != null) && <Scatter dataKey="mediana" fill="#1F2C5C" shape="diamond" isAnimationActive={anim} />}
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Qualidade do gás: the daily higher heating value at the entry points (ENTSOG) ----------
export type PcsDay = { d: string; sines: number | null; espanha: number | null; carrico: number | null };
export function PcsDailyChart({ data }: { data: PcsDay[] }) {
  const tip = (p: PcsDay): TipContent => ({
    title: `${diaSemana(p.d)} · kWh/m3(n)`,
    rows: [
      { name: 'Sines (terminal de GNL)', value: num(p.sines, 2), color: C.gnl, strong: true },
      { name: 'VIP Ibérico, entrada', value: num(p.espanha, 2), color: C.media },
      { name: 'Carriço, extração', value: num(p.carrico, 2), color: C.carrico },
    ],
  });
  const vals = finite(data.flatMap(r => [r.sines, r.espanha, r.carrico]));
  const { domain, ticks } = niceScale(Math.min(...vals) - 0.05, Math.max(...vals) + 0.05, 5, false);
  const step = Math.max(1, Math.round(data.length / 8));
  const xt = data.filter((_, i) => i % step === 0).map(p => p.d);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <ComposedChart data={data} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={xt} tickFormatter={diaCurto} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => num(v, 2)} {...axisProps} />
        <Tooltip content={<Tip<PcsDay> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Line dataKey="sines" type="monotone" stroke={C.gnl} strokeWidth={1.8} dot={false} connectNulls={false} isAnimationActive={anim} />
        <Line dataKey="espanha" type="monotone" stroke={C.media} strokeWidth={0} dot={{ r: 1.6, fill: C.media }} connectNulls={false} isAnimationActive={anim} />
        <Line dataKey="carrico" type="monotone" stroke={C.carrico} strokeWidth={0} dot={{ r: 1.6, fill: C.carrico }} connectNulls={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}
