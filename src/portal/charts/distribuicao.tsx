import { useState } from 'react';
import { Bar, BarChart, CartesianGrid, Cell, ComposedChart, Line, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { PortgasMap } from '../data/types';
import { num, pct } from '../data/fmt';
import { C, axisProps, niceScale, reduceMotion, useNarrow } from './scale';
import { Tip, type TipContent } from './kit';

const anim = !reduceMotion;

// Five classes of one hue, light to dark (the portal's gas blue).
const SHADES = ['#dcecf8', '#b4d6f0', '#7fb8e3', '#4693cf', '#1f63a8'];

export type ConcelhoValue = { concelho: string; distrito: string; valor: number; nota?: string };

/** Class breaks at the quintiles of the 29 values, so each shade holds about six concelhos. */
function quintiles(values: number[]) {
  const s = [...values].sort((a, b) => a - b);
  return [0.2, 0.4, 0.6, 0.8].map(p => s[Math.min(s.length - 1, Math.floor(p * s.length))]);
}

/** The concelhos of REN Portgás shaded by one value; hover or focus a concelho to read it. */
export function ConcelhoMap({ map, values, unit, label }: { map: PortgasMap; values: ConcelhoValue[]; unit: string; label: string }) {
  const [hover, setHover] = useState<string | null>(null);
  const byName = new Map(values.map(v => [v.concelho, v]));
  const breaks = quintiles(values.map(v => v.valor));
  const shade = (x: number) => SHADES[breaks.filter(b => x >= b).length];
  const top = [...values].sort((a, b) => b.valor - a.valor)[0];
  const shown = (hover && byName.get(hover)) || top;
  const total = values.reduce((s, v) => s + v.valor, 0);
  const lo = Math.min(...values.map(v => v.valor));
  const edges = [lo, ...breaks];
  return (
    <div className="v-choro">
      <svg viewBox={`0 0 ${map.w} ${map.h}`} role="img" aria-label={`Mapa dos 29 concelhos da REN Portgás: ${label}`}>
        {map.concelhos.map(c => {
          const v = byName.get(c.nome);
          return (
            <path key={c.nome} d={c.d} fillRule="evenodd" fill={v ? shade(v.valor) : 'var(--bg-soft)'} tabIndex={0}
              aria-label={`${c.nome}: ${v ? `${num(v.valor)} ${unit}` : 'sem valor'}`}
              onMouseEnter={() => setHover(c.nome)} onMouseLeave={() => setHover(null)} onFocus={() => setHover(c.nome)} onBlur={() => setHover(null)}>
              <title>{`${c.nome}: ${v ? `${num(v.valor)} ${unit}` : 'sem valor'}`}</title>
            </path>
          );
        })}
      </svg>
      <div className="v-choro-side" aria-live="polite">
        <b>{shown?.concelho}</b>
        <span>{shown?.distrito ? `Distrito ${shown.distrito === 'Porto' ? 'do' : 'de'} ${shown.distrito}` : ''}</span>
        <div className="is-value">{num(shown?.valor)} <small>{unit}</small></div>
        <span>{total ? `${num((100 * (shown?.valor ?? 0)) / total, 1)}% dos 29 concelhos` : ''}</span>
        {shown?.nota && <div>{shown.nota}</div>}
        <ul className="v-choro-legend" aria-label="Classes do mapa">
          {SHADES.map((c, i) => (
            <li key={c}><i style={{ background: c }} />{i < 4 ? `${num(edges[i])} a ${num(edges[i + 1])}` : `${num(edges[4])} ou mais`} {unit}</li>
          ))}
        </ul>
      </div>
    </div>
  );
}

// ---------- The eleven distribution operators at the end of 2025 (ERSE), REN Portgás highlighted ----------
export type OperatorRow = { ord: string; valor: number; anterior: number };
export function OperatorsChart({ data, unit }: { data: OperatorRow[]; unit: string }) {
  const rows = [...data].sort((a, b) => b.valor - a.valor);
  const total = rows.reduce((s, r) => s + r.valor, 0);
  const tip = (p: OperatorRow): TipContent => ({
    title: p.ord,
    rows: [
      { name: 'Fim de 2025', value: `${num(p.valor)} ${unit}`, color: p.ord === 'REN Portgás' ? C.gas : C.media, strong: true },
      { name: 'Fim de 2024', value: `${num(p.anterior)} ${unit}`, ink: true },
    ],
    note: `${num((100 * p.valor) / total, 1)}% do total nacional (cálculo nosso)`,
  });
  const { domain, ticks } = niceScale(0, Math.max(...rows.map(r => r.valor)), 5);
  return (
    <ResponsiveContainer width="100%" height={40 + rows.length * 28}>
      <BarChart data={rows} layout="vertical" margin={{ top: 4, right: 24, bottom: 0, left: 0 }} barCategoryGap="20%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="ord" width={96} {...axisProps} />
        <Tooltip content={<Tip<OperatorRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="valor" isAnimationActive={anim}>
          {rows.map(r => <Cell key={r.ord} fill={r.ord === 'REN Portgás' ? C.gas : C.media} />)}
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- One of REN's five-year Portgás indicators (bars), optionally with a second one (line, right axis) ----------
export type YearValue = { ano: number; valor: number; linha?: number | null };
export function YearsChart({ data, unit, lineUnit, barName, lineName, color }: {
  data: YearValue[]; unit: string; lineUnit?: string; barName: string; lineName?: string; color?: string;
}) {
  const rows = [...data].sort((a, b) => a.ano - b.ano);
  const tip = (p: YearValue): TipContent => ({
    title: String(p.ano),
    rows: [
      { name: barName, value: `${num(p.valor, p.valor % 1 ? 1 : 0)} ${unit}`, color: color ?? C.gas, strong: true },
      ...(lineName && p.linha != null ? [{ name: lineName, value: `${num(p.linha, p.linha % 1 ? 1 : 0)} ${lineUnit ?? ''}`, ink: true }] : []),
    ],
  });
  const b = niceScale(0, Math.max(...rows.map(r => r.valor)), 5);
  const l = lineName ? niceScale(0, Math.max(...rows.map(r => r.linha ?? 0)), 5) : null;
  return (
    <ResponsiveContainer width="100%" height={260}>
      <ComposedChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="28%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" {...axisProps} />
        <YAxis yAxisId="b" domain={b.domain} ticks={b.ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        {l && <YAxis yAxisId="l" orientation="right" domain={l.domain} ticks={l.ticks} width={40} tickFormatter={v => num(v)} {...axisProps} />}
        <Tooltip content={<Tip<YearValue> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar yAxisId="b" dataKey="valor" fill={color ?? C.gas} isAnimationActive={anim} />
        {l && <Line yAxisId="l" dataKey="linha" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2} dot={{ r: 3 }} isAnimationActive={anim} />}
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Continuity of supply: one indicator for the operators with more than 100 000 clients, 2022 to 2025 ----------
export type ContinuityRow = { ano: number } & Record<string, number>;
export function ContinuityChart({ data, operators, unit }: { data: ContinuityRow[]; operators: string[]; unit: string }) {
  const colors: Record<string, string> = { 'REN Portgás': C.gas, Lisboagás: C.media, Lusitaniagás: C.backtest, Setgás: C.ap };
  const tip = (p: ContinuityRow): TipContent => ({
    title: `${p.ano} · ${unit}`,
    rows: operators.map(o => ({ name: o, value: num(p[o], 2), color: colors[o] ?? C.outra, strong: o === 'REN Portgás' })),
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.flatMap(r => operators.map(o => r[o] ?? 0))), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="22%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<ContinuityRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        {operators.map(o => <Bar key={o} dataKey={o} fill={colors[o] ?? C.outra} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- ERSE's ranking of the eleven operators on one indicator (%), with the regulatory standards ----------
// ERSE says which operators meet the standard that applies to them; the tooltip repeats it rather than guess the standard.
export type RankRow = { ord: string; pct: number; cumpre: boolean };
export function RankingChart({ data, standards, label }: { data: RankRow[]; standards: number[]; label: string }) {
  const rows = [...data].sort((a, b) => b.pct - a.pct);
  const tip = (p: RankRow): TipContent => ({
    title: p.ord,
    rows: [{ name: label, value: pct(p.pct), color: p.ord === 'REN Portgás' ? C.gas : C.media, strong: true }],
    note: p.cumpre ? 'Cumpre o padrão que lhe é aplicável, segundo a ERSE' : 'Abaixo do padrão que lhe é aplicável, segundo a ERSE',
  });
  const lo = Math.floor(Math.min(...rows.map(r => r.pct), ...standards) / 5) * 5 - 5;
  return (
    <ResponsiveContainer width="100%" height={48 + rows.length * 28}>
      <BarChart data={rows} layout="vertical" margin={{ top: 22, right: 28, bottom: 0, left: 0 }} barCategoryGap="20%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={[lo, 100]} tickFormatter={v => `${v}%`} {...axisProps} />
        <YAxis type="category" dataKey="ord" width={96} {...axisProps} />
        <Tooltip content={<Tip<RankRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        {standards.map(s => <ReferenceLine key={s} x={s} stroke={C.alerta} strokeDasharray="6 4" label={{ value: `${standards.length > 1 ? '' : 'Padrão: '}${num(s)}%`, position: 'top', className: 'p-ref-label' }} />)}
        <Bar dataKey="pct" isAnimationActive={anim}>
          {rows.map(r => <Cell key={r.ord} fill={r.ord === 'REN Portgás' ? C.gas : C.media} />)}
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Contadores e leituras: readings by quarter, by REN Portgás and sent in by clients or suppliers ----------
export type ReadingQuarter = { t: string; ord: number; clientes: number; ate64: number };
export function ReadingsChart({ data }: { data: ReadingQuarter[] }) {
  const tip = (p: ReadingQuarter): TipContent => ({
    title: `${p.t} de 2025`,
    rows: [
      { name: 'Feitas pela REN Portgás', value: num(p.ord), color: C.gas },
      { name: 'Comunicadas por clientes ou comercializadores', value: num(p.clientes), color: C.media },
      { name: 'Até 64 dias após a anterior', value: num(p.ate64), ink: true, strong: true },
    ],
    note: `${pct((100 * p.ate64) / (p.ord + p.clientes), 1)} das leituras do trimestre (cálculo nosso)`,
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => r.ord + r.clientes)), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <ComposedChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="30%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="t" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={64} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<ReadingQuarter> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="ord" stackId="l" fill={C.gas} isAnimationActive={anim} />
        <Bar dataKey="clientes" stackId="l" fill={C.media} isAnimationActive={anim} />
        <Line dataKey="ate64" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2} dot={{ r: 3 }} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Biometano: the renewable gas the PDIRD projects for a concelho, beside the concelho's consumption ----------
export type ProjectionRow = { concelho: string; injecao_mwh: number; consumo_mwh: number; substituicao_pct: number };
export function ProjectionChart({ data }: { data: ProjectionRow[] }) {
  const rows = [...data].sort((a, b) => b.injecao_mwh - a.injecao_mwh);
  const tip = (p: ProjectionRow): TipContent => ({
    title: `${p.concelho} · MWh por ano`,
    rows: [
      { name: 'Injeção projetada', value: num(p.injecao_mwh), color: C.carrico, strong: true },
      { name: 'Consumo do concelho', value: num(p.consumo_mwh), color: C.media },
      { name: 'Substituição, segundo o PDIRD', value: pct(p.substituicao_pct, p.substituicao_pct % 1 ? 1 : 0), ink: true },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...rows.flatMap(r => [r.injecao_mwh, r.consumo_mwh])), 5);
  return (
    <ResponsiveContainer width="100%" height={60 + rows.length * 40}>
      <BarChart data={rows} layout="vertical" margin={{ top: 4, right: 24, bottom: 0, left: 0 }} barCategoryGap="22%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="concelho" width={150} {...axisProps} />
        <Tooltip content={<Tip<ProjectionRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="consumo_mwh" fill={C.media} fillOpacity={0.45} isAnimationActive={anim} />
        <Bar dataKey="injecao_mwh" fill={C.carrico} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- A few published values side by side (limits, requests), one colour each ----------
export type BarItem = { label: string; valor: number; color: string; nota?: string };
export function BarsChart({ data, unit, digits = 0 }: { data: BarItem[]; unit: string; digits?: number }) {
  const narrow = useNarrow();
  const tip = (p: BarItem): TipContent => ({ title: p.label, rows: [{ name: unit, value: num(p.valor, digits), color: p.color, strong: true }], note: p.nota });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => r.valor)), 5);
  return (
    <ResponsiveContainer width="100%" height={60 + data.length * (narrow ? 50 : 38)}>
      <BarChart data={data} layout="vertical" margin={{ top: 4, right: 28, bottom: 0, left: 0 }} barCategoryGap="24%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v, Number.isInteger(v) ? 0 : 1)} {...axisProps} />
        <YAxis type="category" dataKey="label" width={narrow ? 120 : 230} {...axisProps} tick={{ fontSize: narrow ? 11 : 12 }} />
        <Tooltip content={<Tip<BarItem> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="valor" isAnimationActive={anim}>
          {data.map(r => <Cell key={r.label} fill={r.color} />)}
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
}
