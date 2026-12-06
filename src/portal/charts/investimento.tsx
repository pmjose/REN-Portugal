import { Bar, BarChart, CartesianGrid, Cell, ComposedChart, ResponsiveContainer, Scatter, Tooltip, XAxis, YAxis } from 'recharts';
import type { InvSegment } from '../data/types';
import { diaAno, num } from '../data/fmt';
import { C, axisProps, niceScale, reduceMotion, useNarrow } from './scale';
import { Tip, type TipContent } from './kit';
import { DECISIONS, DRIVER_COLOUR, SEGMENTS } from './investimento-series';

const anim = !reduceMotion;

// A period label on two lines (Jan.–set. / 2026), so five periods fit on a phone.
function PeriodTick({ x = 0, y = 0, payload }: { x?: number; y?: number; payload?: { value: string } }) {
  const s = String(payload?.value ?? '');
  const i = s.lastIndexOf(' ');
  const lines = i > 0 ? [s.slice(0, i), s.slice(i + 1)] : [s];
  return (
    <text x={x} y={y} textAnchor="middle" fontSize={12} className="recharts-text">
      {lines.map((l, k) => <tspan key={l} x={x} dy={k ? '1.2em' : '0.71em'}>{l}</tspan>)}
    </text>
  );
}

// One stacked bar per period: the investment (or the transfers to the asset base) of each segment, M€.
export type SegmentRow = { periodo: string; label: string } & Partial<Record<InvSegment, number>>;
export function SegmentsChart({ data, segments }: { data: SegmentRow[]; segments: InvSegment[] }) {
  const shown = SEGMENTS.filter(s => segments.includes(s.key));
  const total = (r: SegmentRow) => shown.reduce((a, s) => a + (r[s.key] ?? 0), 0);
  const tip = (p: SegmentRow): TipContent => ({
    title: `${p.label} · M€`,
    rows: [
      ...shown.filter(s => p[s.key] != null).map(s => ({ name: s.label, value: num(p[s.key], 1), color: s.color })),
      { name: 'Soma dos segmentos', value: num(Math.round(10 * total(p)) / 10, 1), ink: true, strong: true },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(total)), 5);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="30%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" {...axisProps} interval={0} height={data.some(r => r.label.includes(' ')) ? 44 : 30} tick={<PeriodTick />} />
        <YAxis domain={domain} ticks={ticks} width={48} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<SegmentRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        {shown.map(s => <Bar key={s.key} dataKey={s.key} stackId="s" fill={s.color} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- The strategic plan's yearly range for each business and where 2025 stood (organic investment) ----------
export type TargetRow = { label: string; min: number; max: number; valor: number };
type TargetPlot = TargetRow & { span: [number, number] };
export function TargetsChart({ data }: { data: TargetRow[] }) {
  const narrow = useNarrow();
  const rows: TargetPlot[] = data.map(r => ({ ...r, span: [r.min, r.max] }));
  const tip = (p: TargetPlot): TipContent => ({
    title: `${p.label} · M€ por ano`,
    rows: [
      { name: 'Meta do plano estratégico', value: `${num(p.min)} a ${num(p.max)}`, color: C.anterior },
      { name: 'Investimento orgânico de 2025', value: num(p.valor), ink: true, strong: true },
    ],
    note: p.valor > p.max ? 'Acima do intervalo da meta' : p.valor < p.min ? 'Abaixo do intervalo da meta' : 'Dentro do intervalo da meta',
  });
  const { domain, ticks } = niceScale(0, Math.max(...rows.map(r => Math.max(r.max, r.valor))) * 1.08, 5);
  return (
    <ResponsiveContainer width="100%" height={60 + rows.length * 44}>
      <ComposedChart data={rows} layout="vertical" margin={{ top: 8, right: 24, bottom: 0, left: 0 }} barCategoryGap="38%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="label" width={narrow ? 84 : 130} {...axisProps} />
        <Tooltip content={<Tip<TargetPlot> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="span" fill={C.anterior} isAnimationActive={anim} />
        <Scatter dataKey="valor" fill="#1F2C5C" shape="diamond" isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- PDIRT: base and complementary projects in each five years of the proposal, M€ at total costs ----------
export type PeriodBlocks = { label: string; base: number; complementares: number };
export function PlanPeriodsChart({ data }: { data: PeriodBlocks[] }) {
  const tip = (p: PeriodBlocks): TipContent => ({
    title: `${p.label} · M€`,
    rows: [
      { name: 'Projetos Base', value: num(p.base, 1), color: C.hidrica },
      { name: 'Projetos Complementares', value: num(p.complementares, 1), color: C.eolica },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => r.base + r.complementares)), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="38%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={48} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<PeriodBlocks> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="base" stackId="p" fill={C.hidrica} isAnimationActive={anim} />
        <Bar dataKey="complementares" stackId="p" fill={C.eolica} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- PDIRT: the complementary projects, from their sheets (M€ at direct external costs); a range is drawn
// as its minimum with the rest of the range in a lighter shade ----------
export type ProjectRow = { projeto: string; indutor: string; min: number; max: number | null };
type ProjectPlot = ProjectRow & { resto: number };
export function ProjectsChart({ data }: { data: ProjectRow[] }) {
  const narrow = useNarrow();
  const rows: ProjectPlot[] = data.map(r => ({ ...r, resto: r.max != null ? r.max - r.min : 0 }));
  const colour = (r: ProjectRow) => DRIVER_COLOUR[r.indutor] ?? C.media;
  const tip = (p: ProjectPlot): TipContent => ({
    title: p.projeto,
    rows: [{ name: 'Investimento, M€', value: p.max != null ? `${num(p.min, 1)} a ${num(p.max, 1)}` : num(p.min, 1), color: colour(p), strong: true }],
    note: p.indutor,
  });
  const { domain, ticks } = niceScale(0, Math.max(...rows.map(r => r.max ?? r.min)), 5);
  return (
    <ResponsiveContainer width="100%" height={60 + rows.length * (narrow ? 58 : 30)}>
      <BarChart data={rows} layout="vertical" margin={{ top: 4, right: narrow ? 12 : 28, bottom: 0, left: 0 }} barCategoryGap="22%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="projeto" width={narrow ? 140 : 330} {...axisProps} tick={{ fontSize: narrow ? 11 : 12 }} />
        <Tooltip content={<Tip<ProjectPlot> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="min" stackId="r" isAnimationActive={anim}>
          {rows.map(r => <Cell key={r.projeto} fill={colour(r)} />)}
        </Bar>
        <Bar dataKey="resto" stackId="r" isAnimationActive={anim}>
          {rows.map(r => <Cell key={r.projeto} fill={colour(r)} fillOpacity={0.35} />)}
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- PDIRG: what REN Gasodutos proposes for approval in 2026-2030, by infrastructure, and ERSE's scenario ----------
export type ProposalRow = { label: string; rntg?: number; tgnl?: number; as?: number; transversal?: number; erse?: number };
const PARTS = [
  { key: 'rntg', label: 'Rede de transporte', color: C.gas },
  { key: 'tgnl', label: 'Terminal de GNL', color: C.gnl },
  { key: 'as', label: 'Armazenamento', color: C.carrico },
  { key: 'transversal', label: 'Transversal às três', color: C.media },
  { key: 'erse', label: 'Cenário da ERSE', color: '#1F2C5C' },
] as const;
export function ProposalChart({ data }: { data: ProposalRow[] }) {
  const narrow = useNarrow();
  const total = (r: ProposalRow) => PARTS.reduce((a, s) => a + (r[s.key] ?? 0), 0);
  const tip = (p: ProposalRow): TipContent => ({
    title: `${p.label} · M€`,
    rows: PARTS.filter(s => p[s.key] != null).map(s => ({ name: s.label, value: num(p[s.key], 1), color: s.color, strong: s.key === 'erse' })),
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(total)), 5);
  return (
    <ResponsiveContainer width="100%" height={60 + data.length * 52}>
      <BarChart data={data} layout="vertical" margin={{ top: 4, right: 28, bottom: 0, left: 0 }} barCategoryGap="30%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="label" width={narrow ? 96 : 170} {...axisProps} tick={{ fontSize: narrow ? 11 : 12 }} />
        <Tooltip content={<Tip<ProposalRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        {PARTS.map(s => <Bar key={s.key} dataKey={s.key} stackId="q" fill={s.color} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Licenciamento: APA's decisions on REN's cases each year, by outcome ----------
export type DecisionYear = { ano: number } & Record<string, number>;
export function DecisionsChart({ data }: { data: DecisionYear[] }) {
  const narrow = useNarrow();
  const shown = DECISIONS.filter(s => data.some(r => r[s.key]));
  const tip = (p: DecisionYear): TipContent => ({
    title: `${p.ano} · decisões`,
    rows: shown.filter(s => p[s.key]).map(s => ({ name: s.label, value: num(p[s.key]), color: s.color })),
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => shown.reduce((a, s) => a + (r[s.key] ?? 0), 0))), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="18%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" interval={narrow ? 5 : 2} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={32} allowDecimals={false} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<DecisionYear> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        {shown.map(s => <Bar key={s.key} dataKey={s.key} stackId="d" fill={s.color} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Licenciamento: days from the end of the public consultation to APA's decision, case by case ----------
export type DurationRow = { projeto: string; nome: string; dias: number; data: string; decisao: string };
export function DurationsChart({ data }: { data: DurationRow[] }) {
  const narrow = useNarrow();
  const colour = (r: DurationRow) => DECISIONS.find(s => s.key === r.decisao)?.color ?? C.media;
  const tip = (p: DurationRow): TipContent => ({
    title: p.nome,
    rows: [
      { name: 'Dias até à decisão', value: num(p.dias), color: colour(p), strong: true },
      { name: 'Decisão', value: `${p.decisao}, ${diaAno(p.data)}`, ink: true },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => r.dias)), 5);
  return (
    <ResponsiveContainer width="100%" height={60 + data.length * (narrow ? 50 : 30)}>
      <BarChart data={data} layout="vertical" margin={{ top: 4, right: narrow ? 12 : 28, bottom: 0, left: 0 }} barCategoryGap="22%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="projeto" width={narrow ? 140 : 320} {...axisProps} tick={{ fontSize: narrow ? 11 : 12 }} />
        <Tooltip content={<Tip<DurationRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="dias" isAnimationActive={anim}>
          {data.map(r => <Cell key={r.projeto + r.data} fill={colour(r)} />)}
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
}
