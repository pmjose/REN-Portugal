import { Bar, BarChart, CartesianGrid, ComposedChart, Line, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { CapacityMonth, YearMonth } from '../data/types';
import { mes, mesCurto, num, pct, signed } from '../data/fmt';
import { C, axisProps, finite, niceScale, reduceMotion } from './scale';
import { Tip, type TipContent } from './kit';

const anim = !reduceMotion;

// ---------- Consumption by month, this year against last year ----------
const consTip = (p: YearMonth): TipContent => ({
  title: mes(p.m),
  rows: [
    { name: 'Este ano', value: `${num(p.consumo)} GWh`, color: C.atual, strong: true },
    { name: 'Ano anterior', value: `${num(p.consumo_ano_anterior)} GWh`, color: C.anterior },
    { name: 'Variação', value: `${signed(p.var_pct)}%` },
    { name: 'Corrigida de temperatura e dias úteis', value: `${signed(p.var_corrigida_pct)}%` },
  ],
});

export function YearConsumptionChart({ data }: { data: YearMonth[] }) {
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.flatMap(p => [p.consumo, p.consumo_ano_anterior]))), 5);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barGap={2}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" interval="preserveStartEnd" minTickGap={6} tickFormatter={mesCurto} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<YearMonth> render={consTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="consumo_ano_anterior" fill={C.anterior} radius={[3, 3, 0, 0]} isAnimationActive={anim} />
        <Bar dataKey="consumo" fill={C.atual} radius={[3, 3, 0, 0]} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Renewable share of supply by month, by source (REN's method) ----------
type ShareRow = { m: string; hidrica: number | null; eolica: number | null; solar: number | null; biomassa: number | null; total: number | null };
const share = (x: number | null, base: number | null) => (x != null && base ? Number(((100 * x) / base).toFixed(1)) : null);
const shareTip = (p: ShareRow): TipContent => ({
  title: mes(p.m),
  rows: [
    { name: 'Renováveis', value: pct(p.total), strong: true, ink: true },
    { name: 'Hídrica', value: pct(p.hidrica), color: C.hidrica },
    { name: 'Eólica', value: pct(p.eolica), color: C.eolica },
    { name: 'Solar', value: pct(p.solar), color: C.solar },
    { name: 'Biomassa', value: pct(p.biomassa), color: C.biomassa },
  ],
  note: 'Percentagens do abastecimento: renováveis + não renováveis + saldo importador',
});

export function RenewableShareChart({ data }: { data: YearMonth[] }) {
  const rows: ShareRow[] = data.map(p => ({
    m: p.m, hidrica: share(p.hidrica, p.abastecimento), eolica: share(p.eolica, p.abastecimento),
    solar: share(p.solar, p.abastecimento), biomassa: share(p.biomassa, p.abastecimento), total: p.renovavel_pct,
  }));
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" interval="preserveStartEnd" minTickGap={6} tickFormatter={mesCurto} {...axisProps} />
        <YAxis domain={[0, 100]} ticks={[0, 20, 40, 60, 80, 100]} width={40} tickFormatter={v => `${v}%`} {...axisProps} />
        <Tooltip content={<Tip<ShareRow> render={shareTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="hidrica" stackId="r" fill={C.hidrica} isAnimationActive={anim} />
        <Bar dataKey="eolica" stackId="r" fill={C.eolica} isAnimationActive={anim} />
        <Bar dataKey="solar" stackId="r" fill={C.solar} isAnimationActive={anim} />
        <Bar dataKey="biomassa" stackId="r" fill={C.biomassa} radius={[3, 3, 0, 0]} isAnimationActive={anim} />
        <Line dataKey="total" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={0} dot={{ r: 3, strokeWidth: 0, className: 'p-ink-fill' }} isAnimationActive={false} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Installed capacity, last 24 months ----------
const capTip = (p: CapacityMonth): TipContent => ({
  title: `Fim de ${mes(p.m)}`,
  rows: [
    { name: 'Hídrica', value: `${num(p.hidrica)} MW`, color: C.hidrica },
    { name: 'Eólica', value: `${num(p.eolica)} MW`, color: C.eolica },
    { name: 'Solar', value: `${num(p.solar)} MW`, color: C.solar },
    { name: 'Gás natural', value: `${num(p.gas)} MW`, color: C.gas },
    { name: 'Total do sistema', value: `${num(p.total)} MW`, ink: true, strong: true },
  ],
});

export function CapacityChart({ data }: { data: CapacityMonth[] }) {
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.flatMap(p => [p.hidrica, p.eolica, p.solar, p.gas]))), 5);
  const xt = data.map(p => p.m).filter((_, i) => i % 3 === 0);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" ticks={xt} interval="preserveStartEnd" minTickGap={6} tickFormatter={m => `${mesCurto(m)} ${m.slice(2, 4)}`} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<CapacityMonth> render={capTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Line dataKey="hidrica" type="monotone" stroke={C.hidrica} strokeWidth={2} dot={false} isAnimationActive={anim} />
        <Line dataKey="gas" type="monotone" stroke={C.gas} strokeWidth={2} dot={false} isAnimationActive={anim} />
        <Line dataKey="eolica" type="monotone" stroke={C.eolica} strokeWidth={2.4} dot={false} isAnimationActive={anim} />
        <Line dataKey="solar" type="monotone" stroke={C.solar} strokeWidth={2.8} dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}
