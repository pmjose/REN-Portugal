import { Bar, BarChart, CartesianGrid, Cell, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { num, pct } from '../data/fmt';
import { C, axisProps, niceScale, reduceMotion, useNarrow } from './scale';
import { Tip, type TipContent } from './kit';
import { INFRAS, SPECIES_COLOUR, VOLTAGES } from './ativos-series';

const anim = !reduceMotion;
const cursor = { fill: 'rgba(99, 197, 240, 0.08)' };

// ---------- Idade e renovação: transformers by decade of manufacture, stacked by primary voltage ----------
export type DecadeRow = { decada: number; label: string } & Record<string, number>;
export function DecadesChart({ data, unit }: { data: DecadeRow[]; unit: string }) {
  const shown = VOLTAGES.filter(s => data.some(r => r[s.key]));
  const total = (r: DecadeRow) => shown.reduce((a, s) => a + (r[s.key] ?? 0), 0);
  const tip = (p: DecadeRow): TipContent => ({
    title: `Década de ${p.decada}`,
    rows: [...shown.filter(s => p[s.key]).map(s => ({ name: s.label, value: num(p[s.key]), color: s.color })),
      { name: unit, value: num(total(p)), ink: true, strong: true }],
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(total)), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="22%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={36} allowDecimals={false} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<DecadeRow> render={tip} />} cursor={cursor} />
        {shown.map(s => <Bar key={s.key} dataKey={s.key} stackId="d" fill={s.color} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Substations by decade of entry into service ----------
export type CountRow = { label: string; n: number; nota?: string };
export function CountsChart({ data, unit, color = C.hidrica }: { data: CountRow[]; unit: string; color?: string }) {
  const tip = (p: CountRow): TipContent => ({ title: p.label, rows: [{ name: unit, value: num(p.n), color, strong: true }], note: p.nota });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => r.n)), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="22%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={36} allowDecimals={false} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<CountRow> render={tip} />} cursor={cursor} />
        <Bar dataKey="n" fill={color} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- The PDIRG's end-of-life programmes: thousand euros a year in each group, stacked by infrastructure ----------
export type ProgramRow = { label: string } & Partial<Record<'RNTG' | 'TGNL' | 'AS', number>>;
export function ProgramsChart({ data }: { data: ProgramRow[] }) {
  const narrow = useNarrow();
  const total = (r: ProgramRow) => INFRAS.reduce((a, s) => a + (r[s.key] ?? 0), 0);
  const tip = (p: ProgramRow): TipContent => ({
    title: `${p.label} · mil € por ano`,
    rows: [...INFRAS.filter(s => p[s.key]).map(s => ({ name: s.label, value: num(p[s.key]), color: s.color })),
      { name: 'Total do grupo (cálculo nosso)', value: num(total(p)), ink: true, strong: true }],
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(total)), 5);
  return (
    <ResponsiveContainer width="100%" height={60 + data.length * (narrow ? 64 : 48)}>
      <BarChart data={data} layout="vertical" margin={{ top: 4, right: narrow ? 12 : 28, bottom: 0, left: 0 }} barCategoryGap="28%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="label" width={narrow ? 120 : 240} {...axisProps} tick={{ fontSize: narrow ? 11 : 12 }} />
        <Tooltip content={<Tip<ProgramRow> render={tip} />} cursor={cursor} />
        {INFRAS.map(s => <Bar key={s.key} dataKey={s.key} stackId="p" fill={s.color} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Falhas e manutenção: the change of each reliability indicator from 2024 to 2025 (published, %) ----------
export type ChangeRow = { label: string; variacao: number; v2025: number; v2024: number; unidade: string; melhor: 'baixo' | 'alto' };
export function ChangesChart({ data }: { data: ChangeRow[] }) {
  const narrow = useNarrow();
  const worse = (r: ChangeRow) => (r.melhor === 'baixo' ? r.variacao > 0 : r.variacao < 0);
  const tip = (p: ChangeRow): TipContent => ({
    title: p.label,
    rows: [
      { name: `2025, ${p.unidade}`, value: num(p.v2025, p.v2025 < 0.1 ? 4 : 2), ink: true, strong: true },
      { name: `2024, ${p.unidade}`, value: num(p.v2024, p.v2024 < 0.1 ? 4 : 2), color: C.anterior },
      { name: 'Variação publicada', value: `${p.variacao > 0 ? '+' : ''}${pct(p.variacao)}`, color: worse(p) ? C.alerta : C.prev },
    ],
  });
  // From zero up; below zero only as far as the falls need (a tick there only for a fall of half a step or more).
  const lo = Math.min(0, ...data.map(r => r.variacao)), hi = Math.max(...data.map(r => r.variacao));
  const up = niceScale(0, hi, 5);
  const step = up.ticks[1] - up.ticks[0];
  const below = lo <= -step / 2 ? Math.ceil(-lo / step) : 0;
  const ticks = [...Array.from({ length: below }, (_, i) => -step * (below - i)), ...up.ticks];
  const domain: [number, number] = [below ? ticks[0] : Math.min(0, lo * 1.5), up.domain[1]];
  return (
    <ResponsiveContainer width="100%" height={60 + data.length * (narrow ? 50 : 38)}>
      <BarChart data={data} layout="vertical" margin={{ top: 4, right: narrow ? 12 : 28, bottom: 0, left: 0 }} barCategoryGap="24%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => `${num(v)}%`} {...axisProps} />
        <YAxis type="category" dataKey="label" width={narrow ? 120 : 250} {...axisProps} tick={{ fontSize: narrow ? 11 : 12 }} />
        <ReferenceLine x={0} stroke="currentColor" strokeOpacity={0.35} />
        <Tooltip content={<Tip<ChangeRow> render={tip} />} cursor={cursor} />
        <Bar dataKey="variacao" isAnimationActive={anim}>
          {data.map(r => <Cell key={r.label} fill={worse(r) ? C.alerta : C.prev} />)}
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- ERSE's quarterly hours of unavailability, line circuits and power transformers ----------
export type QuarterRow = { label: string; circuitos: number; transformadores: number; tdcl: number; tdtp: number; nc: number; nt: number };
export function QuartersChart({ data }: { data: QuarterRow[] }) {
  const tip = (p: QuarterRow): TipContent => ({
    title: `${p.label} de 2025`,
    rows: [
      { name: `Circuitos de linha (${num(p.nc)}), horas`, value: num(p.circuitos, 2), color: C.hidrica },
      { name: 'Disponibilidade dos circuitos (Tdcl)', value: pct(p.tdcl, 2), color: C.hidrica },
      { name: `Transformadores (${num(p.nt)}), horas`, value: num(p.transformadores, 2), color: C.carrico },
      { name: 'Disponibilidade dos transformadores (Tdtp)', value: pct(p.tdtp, 2), color: C.carrico },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => Math.max(r.circuitos, r.transformadores))), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="26%" barGap={3}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<QuarterRow> render={tip} />} cursor={cursor} />
        <Bar dataKey="circuitos" fill={C.hidrica} isAnimationActive={anim} />
        <Bar dataKey="transformadores" fill={C.carrico} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Vegetação e servidões: the area managed each year, in servitude strips and in REN's own land (ha) ----------
export type ManagedRow = { label: string; servidoes: number; proprias: number };
export function ManagedChart({ data }: { data: ManagedRow[] }) {
  const tip = (p: ManagedRow): TipContent => ({
    title: `${p.label} · ha`,
    rows: [
      { name: 'Faixas de servidão', value: num(p.servidoes), color: C.prev },
      { name: 'Propriedades das concessões', value: num(p.proprias), color: C.gas },
      { name: 'Total', value: num(p.servidoes + p.proprias), ink: true, strong: true },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => r.servidoes + r.proprias)), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="42%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={56} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<ManagedRow> render={tip} />} cursor={cursor} />
        <Bar dataKey="servidoes" stackId="v" fill={C.prev} isAnimationActive={anim} />
        <Bar dataKey="proprias" stackId="v" fill={C.gas} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- The area afforested since 2010 against the 5 000 ha target ----------
export type PlantedRow = { label: string; acumulado: number; ano: number };
export function PlantedChart({ data, target }: { data: PlantedRow[]; target: number }) {
  const tip = (p: PlantedRow): TipContent => ({
    title: `De 2010 a ${p.label}`,
    rows: [
      { name: 'Área arborizada, ha', value: num(p.acumulado), color: C.prev, strong: true },
      { name: `Arborizados em ${p.label}, ha`, value: num(p.ano), ink: true },
      { name: 'Objetivo até 2025, ha', value: num(target), color: C.anterior },
    ],
  });
  const { domain, ticks } = niceScale(0, target * 1.05, 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 16, right: 8, bottom: 0, left: 0 }} barCategoryGap="42%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={56} tickFormatter={v => num(v)} {...axisProps} />
        <ReferenceLine y={target} stroke={C.alerta} strokeDasharray="4 4" label={{ value: `Objetivo: ${num(target)} ha`, position: 'insideTopLeft', fontSize: 12, fill: 'currentColor' }} />
        <Tooltip content={<Tip<PlantedRow> render={tip} />} cursor={cursor} />
        <Bar dataKey="acumulado" fill={C.prev} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- The species planted each year, % of the year's afforested area ----------
export type SpeciesRow = { label: string } & Record<string, number | string>;
export function SpeciesChart({ data, species }: { data: SpeciesRow[]; species: string[] }) {
  const tip = (p: SpeciesRow): TipContent => ({
    title: `Arborizados em ${p.label} · % da área`,
    rows: species.filter(s => p[s] != null).map(s => ({ name: s, value: pct(Number(p[s]), Number.isInteger(Number(p[s])) ? 0 : 1), color: SPECIES_COLOUR[s] ?? C.media })),
  });
  return (
    <ResponsiveContainer width="100%" height={170}>
      <BarChart data={data} layout="vertical" margin={{ top: 4, right: 16, bottom: 0, left: 0 }} barCategoryGap="30%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={[0, 100]} ticks={[0, 25, 50, 75, 100]} tickFormatter={v => `${num(v)}%`} {...axisProps} />
        <YAxis type="category" dataKey="label" width={48} {...axisProps} />
        <Tooltip content={<Tip<SpeciesRow> render={tip} />} cursor={cursor} />
        {species.map(s => <Bar key={s} dataKey={s} stackId="e" fill={SPECIES_COLOUR[s] ?? C.media} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}
