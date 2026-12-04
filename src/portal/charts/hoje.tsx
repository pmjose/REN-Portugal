import { Area, Bar, CartesianGrid, ComposedChart, Line, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { ForecastPoint, GasPoint, MixPoint, PricePoint } from '../data/types';
import { daysBetween, diaCurto, diaSemana, num, pct } from '../data/fmt';
import { C, SOURCE_LABEL, axisProps, finite, niceScale, reduceMotion } from './scale';
import { Tip, type TipContent } from './kit';

const anim = !reduceMotion;

// ---------- Production by source, quarter-hour by quarter-hour ----------
const MIX = ['hidrica', 'eolica', 'solar', 'biomassa', 'gas', 'outra', 'baterias', 'importacao'] as const;
const quarterEnd = (t: string) => {
  const [h, m] = t.split(':').map(Number);
  const e = h * 60 + m + 15;
  return `${String(Math.floor(e / 60) % 24).padStart(2, '0')}:${String(e % 60).padStart(2, '0')}`;
};

const mixTip = (p: MixPoint): TipContent => ({
  title: `${p.t}–${quarterEnd(p.t)} · MW médios`,
  rows: [
    ...MIX.filter(k => (p[k] ?? 0) > 0.5).map(k => ({ name: SOURCE_LABEL[k], value: num(p[k], 0), color: C[k] })),
    { name: 'Consumo', value: num(p.consumo, 0), ink: true, strong: true },
    ...((p.exportacao ?? 0) > 0.5 ? [{ name: 'Exportação', value: num(p.exportacao, 0) }] : []),
    ...((p.bombagem ?? 0) > 0.5 ? [{ name: 'Bombagem', value: num(p.bombagem, 0) }] : []),
  ],
});

export function MixChart({ data }: { data: MixPoint[] }) {
  const top = Math.max(...data.map(p => MIX.reduce((s, k) => s + (p[k] ?? 0), 0)), ...finite(data.map(p => p.consumo_armazenamento)));
  const { domain, ticks } = niceScale(0, top, 5);
  const xt = data.map(p => p.t).filter(t => t.endsWith(':00') && Number(t.slice(0, 2)) % 3 === 0);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="t" ticks={xt} interval="preserveStartEnd" minTickGap={6} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<MixPoint> render={mixTip} />} cursor={{ strokeDasharray: '3 3' }} />
        {MIX.map(k => (
          <Area key={k} dataKey={k} stackId="mix" type="monotone" stroke="none" fill={C[k]} fillOpacity={0.9} isAnimationActive={anim} animationDuration={900} />
        ))}
        <Line dataKey="consumo_armazenamento" type="monotone" className="p-ink-stroke is-soft" stroke="#1F2C5C" strokeWidth={1.2} strokeDasharray="4 4" dot={false} isAnimationActive={false} />
        <Line dataKey="consumo" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.4} dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Day-ahead prices, Portugal and Spain ----------
const priceTip = (p: PricePoint): TipContent => ({
  title: `${p.t}–${quarterEnd(p.t)}`,
  rows: [
    { name: 'Portugal', value: `${num(p.pt, 2)} €/MWh`, color: C.pt, strong: true },
    { name: 'Espanha', value: `${num(p.es, 2)} €/MWh`, color: C.es },
  ],
  note: p.pt != null && p.es != null && Math.abs(p.pt - p.es) >= 0.01 ? 'Separação de mercado neste quarto de hora' : undefined,
});

export function PriceChart({ data, p95, avg30 }: { data: PricePoint[]; p95: number | null; avg30: number | null }) {
  const vals = [...finite(data.flatMap(p => [p.pt, p.es])), ...finite([p95, avg30])];
  const { domain, ticks } = niceScale(Math.min(...vals), Math.max(...vals), 5, false);
  const xt = data.map(p => p.t).filter(t => t.endsWith(':00') && Number(t.slice(0, 2)) % 3 === 0);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="t" ticks={xt} interval="preserveStartEnd" minTickGap={6} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<PricePoint> render={priceTip} />} cursor={{ strokeDasharray: '3 3' }} />
        {p95 != null && <ReferenceLine y={p95} stroke={C.alerta} strokeDasharray="6 4" strokeWidth={1.4} />}
        {avg30 != null && <ReferenceLine y={avg30} stroke={C.media} strokeDasharray="2 4" strokeWidth={1.4} />}
        <Line dataKey="es" type="stepAfter" stroke={C.es} strokeWidth={1.6} strokeDasharray="5 3" dot={false} isAnimationActive={anim} />
        <Line dataKey="pt" type="stepAfter" stroke={C.pt} strokeWidth={2.4} dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Electricity demand: actual, backtest and the Snowflake ML forecast ----------
type FcRow = ForecastPoint & { band: [number, number] | null };
const forecastTip = (p: FcRow): TipContent => ({
  title: diaSemana(p.d) + (p.feriado ? ` · ${p.feriado}` : ''),
  rows: [
    ...(p.real != null ? [{ name: 'Real', value: `${num(p.real)} GWh`, ink: true, strong: true }] : []),
    ...(p.backtest != null ? [{ name: 'Backtest', value: `${num(p.backtest, 1)} GWh`, color: C.backtest }] : []),
    ...(p.prev != null ? [{ name: 'Previsão', value: `${num(p.prev, 1)} GWh`, color: C.prev, strong: true }] : []),
    ...(p.min != null ? [{ name: 'Intervalo de 80%', value: `${num(p.min, 1)} a ${num(p.max, 1)} GWh`, color: C.band }] : []),
  ],
  note: p.temp === 'fc' ? 'Temperatura: previsão meteorológica' : p.temp === 'normal' ? 'Temperatura: normal de 2023 a 2025 (além dos 16 dias de previsão)' : undefined,
});

export function ForecastChart({ data, today }: { data: ForecastPoint[]; today: string }) {
  const rows: FcRow[] = data.map(p => ({ ...p, band: p.min != null && p.max != null ? [p.min, p.max] : null }));
  const vals = finite(data.flatMap(p => [p.real, p.backtest, p.prev, p.min, p.max]));
  const { domain, ticks } = niceScale(Math.min(...vals), Math.max(...vals), 5, false);
  const xt = data.map(p => p.d).filter(d => daysBetween(today, d) % 7 === 0);
  const holidays = data.filter(p => p.feriado && p.d > today);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={rows} margin={{ top: 18, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={xt} interval="preserveStartEnd" minTickGap={6} tickFormatter={diaCurto} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<FcRow> render={forecastTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <ReferenceLine x={today} className="p-today-line" strokeDasharray="3 3" label={{ value: 'Último dia publicado', position: 'insideTopRight', fontSize: 11, className: 'p-ref-label' }} />
        {holidays.map(h => <ReferenceLine key={h.d} x={h.d} stroke={C.es} strokeOpacity={0.6} strokeDasharray="2 3" />)}
        <Area dataKey="band" stroke="none" fill={C.band} fillOpacity={0.3} isAnimationActive={anim} />
        <Line dataKey="backtest" type="monotone" stroke={C.backtest} strokeWidth={1.6} strokeDasharray="5 4" dot={false} isAnimationActive={anim} />
        <Line dataKey="real" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.2} dot={false} isAnimationActive={anim} />
        <Line dataKey="prev" type="monotone" stroke={C.prev} strokeWidth={2.4} dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Gas: Sines LNG stock, ship unloadings and Carriço storage ----------
const gasTip = (p: GasPoint): TipContent => ({
  title: diaSemana(p.d),
  rows: [
    { name: 'GNL em Sines', value: `${pct(p.gnl_pct)} · ${num(p.gnl_gwh)} GWh`, color: C.gnl, strong: true },
    { name: 'Cobertura', value: p.cobertura != null ? `${num(p.cobertura, 1)} dias` : '—', color: C.gnl },
    ...((p.descarga ?? 0) > 0 ? [{ name: 'Descarga de navios', value: `${num(p.descarga)} GWh`, color: C.descarga }] : []),
    { name: 'Carriço', value: pct(p.carrico_pct), ink: true },
  ],
});

export function GasChart({ data }: { data: GasPoint[] }) {
  const { domain: gd, ticks: gt } = niceScale(0, Math.max(...finite(data.map(p => p.descarga)), 1), 4);
  const first = data[0]?.d ?? '';
  const xt = data.map(p => p.d).filter(d => daysBetween(first, d) % 10 === 0);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={data} margin={{ top: 8, right: 0, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={xt} interval="preserveStartEnd" minTickGap={6} tickFormatter={diaCurto} {...axisProps} />
        <YAxis yAxisId="pct" domain={[0, 110]} ticks={[0, 25, 50, 75, 100]} width={40} tickFormatter={v => `${v}%`} {...axisProps} />
        <YAxis yAxisId="gwh" orientation="right" domain={gd} ticks={gt} width={44} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<GasPoint> render={gasTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Bar yAxisId="gwh" dataKey="descarga" fill={C.descarga} barSize={7} radius={[3, 3, 0, 0]} isAnimationActive={anim} />
        <Area yAxisId="pct" dataKey="gnl_pct" type="monotone" stroke={C.gnl} strokeWidth={2} fill={C.gnl} fillOpacity={0.22} isAnimationActive={anim} />
        <Line yAxisId="pct" dataKey="carrico_pct" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={1.8} dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

