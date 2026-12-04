import { Area, Bar, BarChart, CartesianGrid, ComposedChart, Line, LineChart, ReferenceLine, ResponsiveContainer, Scatter, ScatterChart, Tooltip, XAxis, YAxis, ZAxis } from 'recharts';
import type { Operacao } from '../data/types';
import { diaCurto, diaSemana, mes, mesCurto, num, pct, signed } from '../data/fmt';
import { C, SOURCE_LABEL, axisProps, finite, niceScale, reduceMotion } from './scale';
import { Tip, type TipContent } from './kit';

const anim = !reduceMotion;
type Flex = Operacao['flex'][number];
type PeakPoint = Operacao['pontas'][number];

// ---------- Balanço diário: what pumped storage and batteries did through the day ----------
type FlexPoint = { t: string; consumo: number | null; hidrica: number | null; bombagem: number | null; solar: number | null; baterias: number | null };
const flexTip = (p: FlexPoint): TipContent => ({
  title: `${p.t} · MW médios do quarto de hora`,
  rows: [
    { name: 'Consumo', value: num(p.consumo), ink: true, strong: true },
    { name: 'Hídrica (turbinagem)', value: num(p.hidrica), color: C.hidrica },
    { name: 'Solar', value: num(p.solar), color: C.solar },
    { name: 'Bombagem (consumo)', value: num(p.bombagem == null ? null : -p.bombagem), color: C.bombagem },
    ...((p.baterias ?? 0) !== 0 ? [{ name: 'Baterias (injeção − carga)', value: num(p.baterias), color: C.baterias }] : []),
  ],
});

export function FlexChart({ day }: { day: Flex }) {
  const data: FlexPoint[] = day.t.map((t, i) => ({
    t, consumo: day.consumo[i], hidrica: day.hidrica[i], solar: day.solar[i],
    bombagem: day.bombagem[i] == null ? null : -(day.bombagem[i] as number),
    baterias: (day.baterias_injecao[i] ?? 0) - (day.baterias_carga[i] ?? 0),
  }));
  const lo = Math.min(0, ...finite(data.map(p => p.bombagem)));
  const hi = Math.max(...finite(data.map(p => p.consumo)));
  const { domain, ticks } = niceScale(lo, hi, 6);
  const xt = data.map(p => p.t).filter(t => t.endsWith(':00') && Number(t.slice(0, 2)) % 3 === 0);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="t" ticks={xt} interval="preserveStartEnd" minTickGap={6} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<FlexPoint> render={flexTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <ReferenceLine y={0} className="p-today-line" />
        <Area dataKey="solar" type="monotone" stroke="none" fill={C.solar} fillOpacity={0.5} isAnimationActive={anim} />
        <Area dataKey="hidrica" type="monotone" stroke={C.hidrica} strokeWidth={1.6} fill={C.hidrica} fillOpacity={0.22} isAnimationActive={anim} />
        <Area dataKey="bombagem" type="monotone" stroke={C.bombagem} strokeWidth={1.6} fill={C.bombagem} fillOpacity={0.35} isAnimationActive={anim} />
        <Line dataKey="consumo" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.2} dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Balanço diário: daily peak, real, backtest and the Snowflake ML forecast ----------
const peakTip = (p: PeakPoint): TipContent => ({
  title: diaSemana(p.d),
  rows: [
    ...(p.real != null ? [{ name: `Ponta verificada${p.hora ? ` às ${p.hora}` : ''}`, value: `${num(p.real)} MW`, ink: true, strong: true }] : []),
    ...(p.backtest != null ? [{ name: 'O modelo teria previsto', value: `${num(p.backtest)} MW`, color: C.backtest }] : []),
    ...(p.prev != null ? [{ name: 'Previsão Snowflake ML', value: `${num(p.prev)} MW`, color: C.prev, strong: true }] : []),
    ...(p.min != null ? [{ name: 'Intervalo de 80%', value: `${num(p.min)}–${num(p.max)} MW` }] : []),
  ],
});

export function PeakChart({ data, p95, record }: { data: PeakPoint[]; p95: number | null; record: number | null }) {
  const pts = data.map(p => ({ ...p, band: p.min != null && p.max != null ? [p.min, p.max] : null }));
  const vals = finite(data.flatMap(p => [p.real, p.max, p.min, p.backtest]));
  const { domain, ticks } = niceScale(Math.min(...vals), Math.max(...vals, record ?? 0, p95 ?? 0), 5, false);
  const lastReal = [...data].reverse().find(p => p.real != null)?.d;
  const step = Math.max(1, Math.round(data.length / 8));
  const xt = data.filter((_, i) => i % step === 0).map(p => p.d);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={pts} margin={{ top: 14, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={xt} interval="preserveStartEnd" minTickGap={6} tickFormatter={diaCurto} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<PeakPoint> render={peakTip} />} cursor={{ strokeDasharray: '3 3' }} />
        {record != null && <ReferenceLine y={record} stroke={C.alerta} strokeDasharray="6 4" strokeWidth={1.4} label={{ value: `Ponta histórica ${num(record)} MW`, position: 'insideTopLeft', className: 'p-ref-label' }} />}
        {p95 != null && <ReferenceLine y={p95} stroke={C.media} strokeDasharray="2 4" strokeWidth={1.4} label={{ value: `Percentil 95 dos últimos 365 dias`, position: 'insideBottomLeft', className: 'p-ref-label' }} />}
        {lastReal && <ReferenceLine x={lastReal} className="p-today-line" strokeDasharray="3 3" />}
        <Area dataKey="band" type="monotone" stroke="none" fill={C.band} fillOpacity={0.3} isAnimationActive={anim} />
        <Line dataKey="real" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.2} dot={false} connectNulls={false} isAnimationActive={anim} />
        <Line dataKey="backtest" type="monotone" stroke={C.backtest} strokeWidth={1.6} strokeDasharray="5 3" dot={false} isAnimationActive={anim} />
        <Line dataKey="prev" type="monotone" stroke={C.prev} strokeWidth={2.4} dot={{ r: 2.5, fill: C.prev }} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Balanço mensal: production by source each year since 2011 (complete years, plus the current year to date) ----------
const YEAR_SRC = ['carvao', 'gas', 'outra', 'hidrica', 'eolica', 'solar', 'biomassa', 'saldo'] as const;
type YearMix = { ano: string } & Record<(typeof YEAR_SRC)[number], number> & { consumo: number; meses: number };
const yearTip = (p: YearMix): TipContent => ({
  title: `${p.ano}${p.meses < 12 ? ` · ${p.meses} meses` : ''} · GWh`,
  rows: [...[...YEAR_SRC].reverse().filter(k => Math.abs(p[k]) >= 1).map(k => ({ name: SOURCE_LABEL[k], value: num(p[k]), color: C[k === 'saldo' ? 'importacao' : k] })),
    { name: 'Consumo', value: num(p.consumo), ink: true, strong: true }],
});

export function YearMixChart({ data }: { data: Operacao['historico'] }) {
  const by = new Map<string, YearMix>();
  for (const m of data) {
    const y = m.m.slice(0, 4);
    const r = by.get(y) ?? ({ ano: y, consumo: 0, meses: 0, ...Object.fromEntries(YEAR_SRC.map(k => [k, 0])) } as YearMix);
    for (const k of YEAR_SRC) r[k] += k === 'saldo' ? Math.max(0, m.saldo ?? 0) : (m[k] ?? 0);
    r.consumo += m.consumo ?? 0;
    r.meses += 1;
    by.set(y, r);
  }
  const rows = [...by.values()];
  const { domain, ticks } = niceScale(0, Math.max(...rows.map(r => YEAR_SRC.reduce((s, k) => s + r[k], 0))), 5);
  return (
    <ResponsiveContainer width="100%" height={320}>
      <ComposedChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" interval="preserveStartEnd" minTickGap={4} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={56} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<YearMix> render={yearTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        {YEAR_SRC.map(k => <Bar key={k} dataKey={k} stackId="y" fill={C[k === 'saldo' ? 'importacao' : k]} isAnimationActive={anim} />)}
        <Line dataKey="consumo" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2} dot={{ r: 2.5 }} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Balanço mensal: pumped storage and batteries, month by month (last 36 months) ----------
type StorePoint = { m: string; bombagem: number | null; turbinagem: number | null; baterias: number | null; rendimento: number | null };
const storeTip = (p: StorePoint): TipContent => ({
  title: `${mes(p.m)} · GWh`,
  rows: [
    { name: 'Consumo em bombagem', value: num(p.bombagem == null ? null : -p.bombagem), color: C.bombagem },
    { name: 'Produção por bombagem', value: num(p.turbinagem), color: C.hidrica },
    ...(p.baterias ? [{ name: 'Injeção de baterias', value: num(p.baterias), color: C.baterias }] : []),
  ],
  note: p.rendimento != null ? `Devolvido à rede: ${pct(p.rendimento, 0)} do que foi bombeado` : undefined,
});

export function StorageChart({ data }: { data: Operacao['historico'] }) {
  const rows: StorePoint[] = data.slice(-36).map(m => ({
    m: m.m, bombagem: m.bombagem == null ? null : -m.bombagem, turbinagem: m.turbinagem_bombagem, baterias: m.baterias_injecao,
    rendimento: m.bombagem ? (100 * (m.turbinagem_bombagem ?? 0)) / m.bombagem : null,
  }));
  const { domain, ticks } = niceScale(Math.min(...finite(rows.map(r => r.bombagem))), Math.max(...finite(rows.map(r => r.turbinagem))), 6);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} stackOffset="sign">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" tickFormatter={m => `${mesCurto(m)} ${m.slice(2, 4)}`} interval="preserveStartEnd" minTickGap={10} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={46} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<StorePoint> render={storeTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <ReferenceLine y={0} className="p-today-line" />
        <Bar dataKey="turbinagem" stackId="s" fill={C.hidrica} isAnimationActive={anim} />
        <Bar dataKey="baterias" stackId="s" fill={C.baterias} isAnimationActive={anim} />
        <Bar dataKey="bombagem" stackId="s" fill={C.bombagem} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Balanço mensal: the month's peaks of consumption, wind, solar and the import balance (last 24 months) ----------
type MPeak = { m: string; consumo: number | null; eolica: number | null; solar: number | null; saldo: number | null; quando: string | null };
const mpeakTip = (p: MPeak): TipContent => ({
  title: `${mes(p.m)} · pontas do mês, MW`,
  rows: [
    { name: 'Consumo', value: num(p.consumo), ink: true, strong: true },
    { name: 'Eólica', value: num(p.eolica), color: C.eolica },
    { name: 'Solar', value: num(p.solar), color: C.solar },
    { name: 'Saldo importador', value: num(p.saldo), color: C.importacao },
  ],
  note: p.quando ? `Ponta do consumo a ${Number(p.quando.slice(8, 10))} às ${p.quando.slice(11, 16)}` : undefined,
});

export function MonthlyPeaksChart({ data }: { data: Operacao['meses'] }) {
  const rows: MPeak[] = data.map(m => ({
    m: m.m, consumo: m.l.CONSUMO?.p ?? null, eolica: m.l.EOLICA?.p ?? null, solar: m.l.SOLAR?.p ?? null, saldo: m.l.SALDO_IMPORTADOR?.p ?? null, quando: m.l.CONSUMO?.q ?? null,
  }));
  const { domain, ticks } = niceScale(0, Math.max(...finite(rows.flatMap(r => [r.consumo, r.eolica, r.solar, r.saldo]))), 5);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <LineChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" tickFormatter={m => `${mesCurto(m)} ${m.slice(2, 4)}`} interval="preserveStartEnd" minTickGap={10} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<MPeak> render={mpeakTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Line dataKey="saldo" type="monotone" stroke={C.importacao} strokeWidth={1.8} dot={false} isAnimationActive={anim} />
        <Line dataKey="solar" type="monotone" stroke={C.solar} strokeWidth={2} dot={false} isAnimationActive={anim} />
        <Line dataKey="eolica" type="monotone" stroke={C.eolica} strokeWidth={2} dot={false} isAnimationActive={anim} />
        <Line dataKey="consumo" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.4} dot={{ r: 2.5 }} isAnimationActive={anim} />
      </LineChart>
    </ResponsiveContainer>
  );
}

// ---------- Evolução do consumo: growth over 12 months, raw and corrected for temperature and working days ----------
type EvoPoint = Operacao['evolucao'][number];
const evoTip = (p: EvoPoint): TipContent => ({
  title: `12 meses até ${mes(p.m)}`,
  rows: [
    { name: 'Variação', value: `${signed(p.var_12m)}%`, ink: true, strong: true },
    { name: 'Corrigida de temperatura e dias úteis', value: `${signed(p.var_12m_corrigida)}%`, color: C.prev },
  ],
});

export function GrowthChart({ data }: { data: EvoPoint[] }) {
  const rows = data.filter(p => p.var_12m != null);
  const { domain, ticks } = niceScale(Math.min(...finite(rows.flatMap(p => [p.var_12m, p.var_12m_corrigida]))), Math.max(...finite(rows.flatMap(p => [p.var_12m, p.var_12m_corrigida]))), 6);
  const xt = rows.filter(p => p.m.slice(5, 7) === '01').map(p => p.m);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <LineChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" ticks={xt} interval="preserveStartEnd" minTickGap={6} tickFormatter={m => m.slice(0, 4)} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} tickFormatter={v => `${num(v)}%`} {...axisProps} />
        <Tooltip content={<Tip<EvoPoint> render={evoTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <ReferenceLine y={0} className="p-today-line" />
        <Line dataKey="var_12m_corrigida" type="monotone" stroke={C.prev} strokeWidth={2.2} dot={false} isAnimationActive={anim} />
        <Line dataKey="var_12m" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={1.8} dot={false} isAnimationActive={anim} />
      </LineChart>
    </ResponsiveContainer>
  );
}

// ---------- Evolução do consumo: working-day consumption against the day's mean temperature (last 12 months) ----------
type TempPoint = { d: string; t: number; consumo: number };
const tempTip = (p: TempPoint): TipContent => ({
  title: diaSemana(p.d),
  rows: [{ name: 'Consumo', value: `${num(p.consumo)} GWh`, ink: true, strong: true }, { name: 'Temperatura média', value: `${num(p.t, 1)} °C` }],
});

export function TempChart({ data }: { data: Operacao['dias_temperatura'] }) {
  const pts = data.filter(p => p.t != null && p.consumo != null) as TempPoint[];
  const x = niceScale(Math.min(...pts.map(p => p.t)), Math.max(...pts.map(p => p.t)), 6, false);
  const y = niceScale(Math.min(...pts.map(p => p.consumo)), Math.max(...pts.map(p => p.consumo)), 5, false);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ScatterChart margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid />
        <XAxis type="number" dataKey="t" domain={x.domain} ticks={x.ticks} tickFormatter={v => `${num(v)} °C`} {...axisProps} />
        <YAxis type="number" dataKey="consumo" domain={y.domain} ticks={y.ticks} width={44} tickFormatter={v => num(v)} {...axisProps} />
        <ZAxis range={[22, 22]} />
        <Tooltip content={<Tip<TempPoint> render={tempTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <ReferenceLine x={16} stroke={C.media} strokeDasharray="2 4" label={{ value: '16 °C', position: 'insideTop', className: 'p-ref-label' }} />
        <Scatter data={pts} fill={C.hidrica} fillOpacity={0.55} isAnimationActive={anim} />
      </ScatterChart>
    </ResponsiveContainer>
  );
}

// ---------- Evolução do consumo: spring working-day profile by hour, 2023 against the latest year ----------
type ProfilePoint = { hora: string; a: number | null; b: number | null; solar: number | null };
export function ProfileChart({ data, from, to }: { data: Operacao['perfil']; from: number; to: number }) {
  const rows: ProfilePoint[] = Array.from({ length: 24 }, (_, h) => ({
    hora: `${String(h).padStart(2, '0')}:00`,
    a: data.find(p => p.ano === from && p.hora === h)?.consumo ?? null,
    b: data.find(p => p.ano === to && p.hora === h)?.consumo ?? null,
    solar: data.find(p => p.ano === to && p.hora === h)?.solar ?? null,
  }));
  const tip = (p: ProfilePoint): TipContent => ({
    title: `${p.hora} · dias úteis de abril e maio · MW médios`,
    rows: [
      { name: String(to), value: num(p.b), ink: true, strong: true },
      { name: String(from), value: num(p.a), color: C.ano2023 },
      { name: `Solar em ${to}`, value: num(p.solar), color: C.solar },
    ],
    note: p.a && p.b ? `${signed((100 * p.b) / p.a - 100)}% face a ${from}` : undefined,
  });
  const { domain, ticks } = niceScale(0, Math.max(...finite(rows.flatMap(r => [r.a, r.b]))), 5);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="hora" interval={2} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<ProfilePoint> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Area dataKey="solar" type="monotone" stroke="none" fill={C.solar} fillOpacity={0.35} isAnimationActive={anim} />
        <Line dataKey="a" type="monotone" stroke={C.ano2023} strokeWidth={2} strokeDasharray="5 3" dot={false} isAnimationActive={anim} />
        <Line dataKey="b" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.4} dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Regimes: installed power by technology since 2011 (December of each year, and the latest month) ----------
// REN's total is the generating technologies plus batteries, which the API does not list: the remainder is shown as
// batteries. Pumping capacity is consumption, not in the total, so it is in the tooltip only.
const CAP_SRC = ['carvao', 'gas', 'outra', 'hidrica', 'eolica', 'solar', 'biomassa', 'baterias'] as const;
type CapPoint = { m: string } & Record<(typeof CAP_SRC)[number], number | null> & { total: number | null; bombagem: number | null };
const capTip = (p: CapPoint): TipContent => ({
  title: `${mes(p.m)} · MW instalados`,
  rows: [...[...CAP_SRC].reverse().filter(k => (p[k] ?? 0) > 0).map(k => ({ name: k === 'baterias' ? 'Baterias (total − tecnologias)' : SOURCE_LABEL[k], value: num(p[k]), color: C[k] })),
    { name: 'Total', value: num(p.total), ink: true, strong: true }],
  note: p.bombagem ? `Capacidade de bombagem: ${num(p.bombagem)} MW` : undefined,
});

export function CapacityHistoryChart({ data }: { data: Operacao['potencia'] }) {
  const last = data[data.length - 1];
  const rows = data.filter(p => p.m.slice(5, 7) === '12' || p === last).map(p => {
    const listed = (p.carvao ?? 0) + (p.gas ?? 0) + (p.outra ?? 0) + (p.hidrica ?? 0) + (p.eolica ?? 0) + (p.solar ?? 0) + (p.biomassa ?? 0);
    const rest = (p.total ?? listed) - listed;
    return { ...p, baterias: rest >= 1 ? rest : null };
  }) as CapPoint[];
  const { domain, ticks } = niceScale(0, Math.max(...finite(rows.map(r => r.total))), 5);
  return (
    <ResponsiveContainer width="100%" height={320}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" tickFormatter={m => (m === last.m ? `${mesCurto(m)} ${m.slice(2, 4)}` : m.slice(0, 4))} interval="preserveStartEnd" minTickGap={4} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<CapPoint> render={capTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        {CAP_SRC.map(k => <Bar key={k} dataKey={k} stackId="c" fill={C[k]} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Regimes: monthly utilisation of wind and solar (REN's definition), last 36 months ----------
type UtilPoint = Operacao['utilizacao'][number];
const utilTip = (p: UtilPoint): TipContent => ({
  title: `${mes(p.m)} · produção / (potência × horas)`,
  rows: [
    { name: 'Eólica', value: pct(p.eolica), color: C.eolica, strong: true },
    { name: 'Solar', value: pct(p.solar), color: C.solar },
    { name: 'Hídrica', value: pct(p.hidrica), color: C.hidrica },
    { name: 'Gás natural', value: pct(p.gas), color: C.gas },
  ],
});

export function UtilisationChart({ data }: { data: UtilPoint[] }) {
  const rows = data.slice(-36);
  const { domain, ticks } = niceScale(0, Math.max(...finite(rows.flatMap(r => [r.eolica, r.solar, r.hidrica, r.gas]))), 5);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <LineChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" tickFormatter={m => `${mesCurto(m)} ${m.slice(2, 4)}`} interval="preserveStartEnd" minTickGap={10} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} tickFormatter={v => `${num(v)}%`} {...axisProps} />
        <Tooltip content={<Tip<UtilPoint> render={utilTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Line dataKey="eolica" type="monotone" stroke={C.eolica} strokeWidth={2.4} dot={false} isAnimationActive={anim} />
        <Line dataKey="solar" type="monotone" stroke={C.solar} strokeWidth={2.4} dot={false} isAnimationActive={anim} />
        <Line dataKey="hidrica" type="monotone" stroke={C.hidrica} strokeWidth={1.6} dot={false} isAnimationActive={anim} />
        <Line dataKey="gas" type="monotone" stroke={C.gas} strokeWidth={1.6} dot={false} isAnimationActive={anim} />
      </LineChart>
    </ResponsiveContainer>
  );
}

