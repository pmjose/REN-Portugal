import { Area, Bar, BarChart, CartesianGrid, ComposedChart, Line, LineChart, ReferenceLine, ResponsiveContainer, Scatter, Tooltip, XAxis, YAxis, ZAxis } from 'recharts';
import type { Mercado } from '../data/types';
import { diaCurto, diaSemana, mes, mesCurto, num, pct } from '../data/fmt';
import { C, axisProps, finite, niceScale, reduceMotion, yearColour } from './scale';
import { Tip, type TipContent } from './kit';

const anim = !reduceMotion;
type PriceMonth = Mercado['precos'][number];

// ---------- Preços: the monthly average since 2011, Portugal and Spain ----------
const monthTip = (p: PriceMonth): TipContent => ({
  title: `${mes(p.m)} · €/MWh`,
  rows: [
    { name: 'Portugal', value: num(p.pt, 2), color: C.pt, strong: true },
    { name: 'Espanha', value: num(p.es, 2), color: C.es },
    ...(p.ponderado != null ? [{ name: 'Portugal, ponderado pelo consumo', value: num(p.ponderado, 2) }] : []),
    ...(p.vazio != null ? [{ name: 'Vazio · fora do vazio', value: `${num(p.vazio, 2)} · ${num(p.fora_vazio, 2)}` }] : []),
  ],
  note: p.separacao != null ? `Separação de mercado em ${pct(p.separacao)} do tempo` : undefined,
});

export function MonthlyPriceChart({ data }: { data: PriceMonth[] }) {
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.flatMap(p => [p.pt, p.es]))), 5);
  const xt = data.filter(p => p.m.slice(5, 7) === '01').map(p => p.m);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <LineChart data={data} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" ticks={xt} interval="preserveStartEnd" minTickGap={6} tickFormatter={m => m.slice(0, 4)} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<PriceMonth> render={monthTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Line dataKey="es" type="monotone" stroke={C.es} strokeWidth={1.6} strokeDasharray="5 3" dot={false} isAnimationActive={anim} />
        <Line dataKey="pt" type="monotone" stroke={C.pt} strokeWidth={2.4} dot={false} isAnimationActive={anim} />
      </LineChart>
    </ResponsiveContainer>
  );
}

// ---------- Preços: the extremes, month by month: hours at 200 €/MWh or more above zero, hours at or below zero under it ----------
type Extreme = { m: string; alto: number | null; nulo: number | null; negativo: number | null };
const extremeTip = (p: Extreme): TipContent => ({
  title: `${mes(p.m)} · horas`,
  rows: [
    { name: 'A 200 €/MWh ou mais', value: num(p.alto, 2).replace(/,00$/, ''), color: C.gas, strong: true },
    { name: 'Preço nulo', value: num(p.nulo == null ? null : -p.nulo, 2).replace(/,00$/, ''), color: C.anterior },
    { name: 'Preço negativo', value: num(p.negativo == null ? null : -p.negativo, 2).replace(/,00$/, ''), color: C.alerta },
  ],
});

export function PriceExtremesChart({ data }: { data: PriceMonth[] }) {
  const rows: Extreme[] = data.filter(p => p.horas_nulo != null).map(p => ({
    m: p.m, alto: p.horas_200, negativo: p.horas_negativo == null ? null : -p.horas_negativo,
    nulo: p.horas_nulo == null ? null : -((p.horas_nulo ?? 0) - (p.horas_negativo ?? 0)),
  }));
  const lo = Math.min(...finite(rows.map(r => (r.nulo ?? 0) + (r.negativo ?? 0))));
  const hi = Math.max(...finite(rows.map(r => r.alto)));
  const { domain, ticks } = niceScale(lo, hi, 6);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} stackOffset="sign">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" tickFormatter={m => `${mesCurto(m)} ${m.slice(2, 4)}`} interval="preserveStartEnd" minTickGap={10} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => num(Math.abs(v))} {...axisProps} />
        <Tooltip content={<Tip<Extreme> render={extremeTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <ReferenceLine y={0} className="p-today-line" />
        <Bar dataKey="alto" stackId="e" fill={C.gas} isAnimationActive={anim} />
        <Bar dataKey="nulo" stackId="e" fill={C.anterior} isAnimationActive={anim} />
        <Bar dataKey="negativo" stackId="e" fill={C.alerta} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Preços: the average price at each hour of the day (Lisbon time), one line per year ----------
type HourRow = { hora: string; [year: `y${number}`]: number | null; [share: `z${number}`]: number | null };
export function HourlyPriceChart({ data }: { data: Mercado['perfil_precos'] }) {
  const years = [...new Set(data.map(p => p.ano))].sort();
  const rows: HourRow[] = Array.from({ length: 24 }, (_, h) => {
    const r: HourRow = { hora: `${String(h).padStart(2, '0')}h` };
    for (const y of years) {
      const p = data.find(x => x.ano === y && x.hora === h);
      r[`y${y}`] = p?.pt ?? null;
      r[`z${y}`] = p?.pct_nulo ?? null;
    }
    return r;
  });
  const last = years[years.length - 1];
  const tip = (p: HourRow): TipContent => ({
    title: `${p.hora} · preço médio, €/MWh`,
    rows: [...years].reverse().map((y, i) => ({ name: String(y), value: num(p[`y${y}`], 2), color: yearColour(years.length - 1 - i, years.length), strong: y === last })),
    note: p[`z${last}`] != null ? `Em ${last}, preço nulo ou negativo em ${pct(p[`z${last}`] as number)} das vezes a esta hora` : undefined,
  });
  const { domain, ticks } = niceScale(0, Math.max(...finite(rows.flatMap(r => years.map(y => r[`y${y}`])))), 5);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <LineChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="hora" interval={2} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<HourRow> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        {years.map((y, i) => (
          <Line key={y} dataKey={`y${y}`} type="monotone" stroke={yearColour(i, years.length)} strokeWidth={y === last ? 2.6 : 1.6} dot={false} isAnimationActive={anim} />
        ))}
      </LineChart>
    </ResponsiveContainer>
  );
}

// ---------- Preços: each day's price against the renewable share of its supply, with the least-squares line ----------
type DriverPoint = Mercado['precos_drivers'][number];
function fitLine(pts: { x: number; y: number }[]) {
  const n = pts.length;
  const mx = pts.reduce((s, p) => s + p.x, 0) / n;
  const my = pts.reduce((s, p) => s + p.y, 0) / n;
  const sxy = pts.reduce((s, p) => s + (p.x - mx) * (p.y - my), 0);
  const sxx = pts.reduce((s, p) => s + (p.x - mx) ** 2, 0);
  const slope = sxy / sxx;
  return { slope, intercept: my - slope * mx };
}

export function PriceRenewablesChart({ data, year }: { data: DriverPoint[]; year: number }) {
  const pts = data.filter(p => p.pt != null && p.renovavel_pct != null);
  const cur = pts.filter(p => Number(p.d.slice(0, 4)) === year);
  const prev = pts.filter(p => Number(p.d.slice(0, 4)) !== year);
  const { slope, intercept } = fitLine(cur.map(p => ({ x: p.renovavel_pct as number, y: p.pt as number })));
  const xs = cur.map(p => p.renovavel_pct as number);
  const x0 = Math.min(...xs), x1 = Math.max(...xs);
  const line = [{ renovavel_pct: x0, fit: intercept + slope * x0 }, { renovavel_pct: x1, fit: intercept + slope * x1 }];
  const x = niceScale(Math.min(...pts.map(p => p.renovavel_pct as number)), Math.max(...pts.map(p => p.renovavel_pct as number)), 6, false);
  const y = niceScale(Math.min(0, ...pts.map(p => p.pt as number)), Math.max(...pts.map(p => p.pt as number)), 5, false);
  const tip = (p: DriverPoint): TipContent => ({
    title: diaSemana(p.d) + `, ${p.d.slice(0, 4)}`,
    rows: [
      { name: 'Preço médio do dia', value: `${num(p.pt, 2)} €/MWh`, ink: true, strong: true },
      { name: 'Renováveis no abastecimento', value: pct(p.renovavel_pct) },
      ...(p.gas != null ? [{ name: 'Gás no mercado ibérico', value: `${num(p.gas, 2)} €/MWh` }] : []),
    ],
  });
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid />
        <XAxis type="number" dataKey="renovavel_pct" domain={x.domain} ticks={x.ticks} tickFormatter={v => `${num(v)}%`} {...axisProps} />
        <YAxis type="number" dataKey="pt" domain={y.domain} ticks={y.ticks} width={44} tickFormatter={v => num(v)} {...axisProps} />
        <ZAxis range={[20, 20]} />
        <Tooltip content={<Tip<DriverPoint> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Scatter data={prev} fill={C.anterior} fillOpacity={0.55} isAnimationActive={anim} />
        <Scatter data={cur} fill={C.pt} fillOpacity={0.6} isAnimationActive={anim} />
        <Line data={line} dataKey="fit" type="linear" stroke={C.alerta} strokeWidth={2} strokeDasharray="6 4" dot={false} isAnimationActive={false} legendType="none" />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Interligações: commercial capacity offered to the market, month by month since 2011 ----------
const capTip = (p: PriceMonth): TipContent => ({
  title: `${mes(p.m)} · capacidade comercial média, MW`,
  rows: [
    { name: 'Espanha → Portugal (importação)', value: num(p.cap_importacao), color: C.importacao, strong: true },
    { name: 'Portugal → Espanha (exportação)', value: num(p.cap_exportacao), color: C.eolica },
  ],
  note: p.separacao != null ? `Separação de mercado em ${pct(p.separacao)} do tempo` : undefined,
});

export function CapacityChart({ data, minimum, newLine }: { data: PriceMonth[]; minimum: number | null; newLine: string | null }) {
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.flatMap(p => [p.cap_importacao, p.cap_exportacao]))), 5);
  const xt = data.filter(p => p.m.slice(5, 7) === '01').map(p => p.m);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <LineChart data={data} margin={{ top: 14, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" ticks={xt} interval="preserveStartEnd" minTickGap={6} tickFormatter={m => m.slice(0, 4)} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<PriceMonth> render={capTip} />} cursor={{ strokeDasharray: '3 3' }} />
        {minimum != null && <ReferenceLine y={minimum} stroke={C.media} strokeDasharray="2 4" strokeWidth={1.4} label={{ value: `Mínimo acordado: ${num(minimum)} MW`, position: 'insideBottomLeft', className: 'p-ref-label' }} />}
        {newLine && <ReferenceLine x={newLine} stroke={C.alerta} strokeDasharray="4 4" label={{ value: 'Nova linha', position: 'insideTopRight', className: 'p-ref-label' }} />}
        <Line dataKey="cap_exportacao" type="monotone" stroke={C.eolica} strokeWidth={1.8} dot={false} isAnimationActive={anim} />
        <Line dataKey="cap_importacao" type="monotone" stroke={C.importacao} strokeWidth={2.4} dot={false} isAnimationActive={anim} />
      </LineChart>
    </ResponsiveContainer>
  );
}

// ---------- Interligações: average physical flows at each hour of the day (latest year) ----------
type FlowHour = { hora: string; importacao: number | null; exportacao: number | null; pct: number | null };
const flowTip = (p: FlowHour): TipContent => ({
  title: `${p.hora} · trocas físicas médias, MW`,
  rows: [
    { name: 'Importação', value: num(p.importacao), color: C.importacao, strong: true },
    { name: 'Exportação', value: num(p.exportacao == null ? null : -p.exportacao), color: C.eolica },
  ],
  note: p.pct != null ? `Portugal exportador em ${pct(p.pct, 0)} das vezes a esta hora` : undefined,
});

export function FlowProfileChart({ data, year }: { data: Mercado['perfil_trocas']; year: number }) {
  const rows: FlowHour[] = data.filter(p => p.ano === year).sort((a, b) => a.hora - b.hora).map(p => ({
    hora: `${String(p.hora).padStart(2, '0')}h`, importacao: p.importacao, exportacao: p.exportacao == null ? null : -p.exportacao, pct: p.pct_exportador,
  }));
  const { domain, ticks } = niceScale(Math.min(...finite(rows.map(r => r.exportacao))), Math.max(...finite(rows.map(r => r.importacao))), 6);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} stackOffset="sign">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="hora" interval={2} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={48} tickFormatter={v => num(Math.abs(v))} {...axisProps} />
        <Tooltip content={<Tip<FlowHour> render={flowTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <ReferenceLine y={0} className="p-today-line" />
        <Bar dataKey="importacao" stackId="f" fill={C.importacao} isAnimationActive={anim} />
        <Bar dataKey="exportacao" stackId="f" fill={C.eolica} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Interligações: each day's physical import and export (last 365 days) ----------
type FlowDay = Mercado['trocas'][number] & { exp: number | null };
const dayTip = (p: FlowDay): TipContent => ({
  title: diaSemana(p.d),
  rows: [
    { name: 'Importação', value: `${num(p.importacao, 1)} GWh`, color: C.importacao, strong: true },
    { name: 'Exportação', value: `${num(p.exportacao, 1)} GWh`, color: C.eolica },
  ],
  note: `Exportador em ${pct(p.pct_exportador, 0)} dos quartos de hora · separação de mercado em ${pct(p.separacao)}`,
});

export function DailyFlowsChart({ data }: { data: Mercado['trocas'] }) {
  const rows: FlowDay[] = data.map(p => ({ ...p, exp: p.exportacao == null ? null : -p.exportacao }));
  const { domain, ticks } = niceScale(Math.min(...finite(rows.map(r => r.exp))), Math.max(...finite(rows.map(r => r.importacao))), 6);
  const step = Math.max(1, Math.round(rows.length / 7));
  return (
    <ResponsiveContainer width="100%" height={280}>
      <ComposedChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={rows.filter((_, i) => i % step === 0).map(r => r.d)} tickFormatter={diaCurto} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} tickFormatter={v => num(Math.abs(v))} {...axisProps} />
        <Tooltip content={<Tip<FlowDay> render={dayTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <ReferenceLine y={0} className="p-today-line" />
        <Area dataKey="importacao" type="monotone" stroke={C.importacao} strokeWidth={1.2} fill={C.importacao} fillOpacity={0.35} isAnimationActive={anim} />
        <Area dataKey="exp" type="monotone" stroke={C.eolica} strokeWidth={1.2} fill={C.eolica} fillOpacity={0.4} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Serviços de sistema: balancing energy activated, by product, year and direction ----------
type Bal = Mercado['regulacao'][number];
type BalRow = { k: string; subir: number | null; descer: number | null; ps: number | null; pd: number | null };
const balTip = (p: BalRow): TipContent => ({
  title: `${p.k} · GWh ativados`,
  rows: [
    { name: 'A subir', value: num(p.subir), color: C.gas, strong: true },
    { name: 'A descer', value: num(p.descer == null ? null : -p.descer), color: C.hidrica },
    { name: 'Preço médio a subir · a descer', value: `${num(p.ps, 2)} · ${num(p.pd, 2)} €/MWh` },
  ],
});

export function BalancingChart({ data }: { data: Bal[] }) {
  // mFRR first, then TERRE, each by year; in 2024 ERSE published the regulation reserve and mFRR as one figure (marked *).
  const group = (p: string) => (p.includes('TERRE') ? 1 : 0);
  const rows: BalRow[] = [...data].sort((a, b) => group(a.produto) - group(b.produto) || a.ano - b.ano).map(r => ({
    k: `${group(r.produto) ? 'TERRE' : 'mFRR'} ${r.ano}${r.produto === 'Reserva de regulação e mFRR' ? '*' : ''}`,
    subir: r.subir_gwh, descer: r.descer_gwh == null ? null : -r.descer_gwh, ps: r.preco_subir, pd: r.preco_descer,
  }));
  const { domain, ticks } = niceScale(Math.min(...finite(rows.map(r => r.descer))), Math.max(...finite(rows.map(r => r.subir))), 6);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} stackOffset="sign" barCategoryGap="28%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="k" interval={0} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={48} tickFormatter={v => num(Math.abs(v))} {...axisProps} />
        <Tooltip content={<Tip<BalRow> render={balTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <ReferenceLine y={0} className="p-today-line" />
        <Bar dataKey="subir" stackId="b" fill={C.gas} isAnimationActive={anim} />
        <Bar dataKey="descer" stackId="b" fill={C.hidrica} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Serviços de sistema: the variable part of the upward mFRR reserve through one day ----------
type ResQh = Mercado['reserva_mfrr_dia'][number];
const resTip = (p: ResQh): TipContent => ({
  title: `${p.t} · MW`,
  rows: [
    { name: '2% do consumo', value: num(p.consumo), ink: true },
    { name: '10% da eólica', value: num(p.eolica), color: C.eolica },
    { name: '5% da solar', value: num(p.solar), color: C.solar },
    { name: 'Parte variável', value: num((p.consumo ?? 0) + (p.eolica ?? 0) + (p.solar ?? 0)), strong: true },
  ],
});

export function ReserveDayChart({ data }: { data: ResQh[] }) {
  const { domain, ticks } = niceScale(0, Math.max(...data.map(p => (p.consumo ?? 0) + (p.eolica ?? 0) + (p.solar ?? 0))), 5);
  const xt = data.map(p => p.t).filter(t => t.endsWith(':00') && Number(t.slice(0, 2)) % 3 === 0);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <ComposedChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="t" ticks={xt} interval="preserveStartEnd" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<ResQh> render={resTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Area dataKey="consumo" stackId="r" type="monotone" stroke="none" fill={C.media} fillOpacity={0.55} isAnimationActive={anim} />
        <Area dataKey="eolica" stackId="r" type="monotone" stroke="none" fill={C.eolica} fillOpacity={0.85} isAnimationActive={anim} />
        <Area dataKey="solar" stackId="r" type="monotone" stroke="none" fill={C.solar} fillOpacity={0.85} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Serviços de sistema: the same variable part, day by day over the last month (range and mean) ----------
type ResDay = Mercado['reserva_mfrr'][number] & { band: [number, number] | null };
const resDayTip = (p: ResDay): TipContent => ({
  title: diaSemana(p.d),
  rows: [
    { name: 'Média do dia', value: `${num(p.media)} MW`, ink: true, strong: true },
    { name: 'Mínimo e máximo', value: `${num(p.min)}–${num(p.max)} MW`, color: C.band },
  ],
});

export function ReserveMonthChart({ data }: { data: Mercado['reserva_mfrr'] }) {
  const rows: ResDay[] = data.map(p => ({ ...p, band: p.min != null && p.max != null ? [p.min, p.max] : null }));
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.map(p => p.max))), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <ComposedChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" tickFormatter={diaCurto} interval="preserveStartEnd" minTickGap={14} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<ResDay> render={resDayTip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Area dataKey="band" type="monotone" stroke="none" fill={C.band} fillOpacity={0.35} isAnimationActive={anim} />
        <Line dataKey="media" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.2} dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}
