import { Area, Bar, BarChart, CartesianGrid, Cell, ComposedChart, Line, LineChart, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { Armazenamento, Gnl } from '../data/types';
import { diaCurto, diaSemana, mes, mesCurto, num, pct } from '../data/fmt';
import { C, ORIGIN_COLOUR, axisProps, finite, niceScale, reduceMotion } from './scale';
import { Tip, type TipContent } from './kit';

const anim = !reduceMotion;
const MONTH_START = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
const MONTHS = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];
/** The first of January of every other year (the even ones), for a monthly axis since 2010. */
const januaries = (rows: { m: string }[]) => rows.filter(r => r.m.slice(5) === '01-01' && +r.m.slice(0, 4) % 2 === 0).map(r => r.m);
const doyLabel = (i: number) => {
  const m = MONTH_START.findLastIndex(s => s <= i);
  return `${i - MONTH_START[m] + 1} ${MONTHS[m]}`;
};

// ---------- Navios e descargas: ships unloaded and the energy they brought, year by year since 2010 ----------
type ShipYear = Gnl['anual'][number] & { twh: number; label: string };
export function GnlShipsChart({ data }: { data: Gnl['anual'] }) {
  const rows: ShipYear[] = data.map(y => ({ ...y, twh: y.descarga / 1000, label: y.meses < 12 ? `${y.ano}*` : String(y.ano) }));
  const tip = (p: ShipYear): TipContent => ({
    title: `${p.ano}${p.meses < 12 ? ` · ${p.meses} meses` : ''}`,
    rows: [
      { name: 'Navios descarregados', value: num(p.navios), color: C.gnl, strong: true },
      { name: 'Energia descarregada', value: `${num(p.twh, 1)} TWh`, ink: true },
      ...(p.recargas ? [{ name: 'Navios recarregados', value: num(p.recargas), color: C.media }] : []),
    ],
    note: p.gwh_por_navio != null ? `${num(p.gwh_por_navio)} GWh por navio em média (cálculo nosso)` : undefined,
  });
  const ships = niceScale(0, Math.max(...rows.map(r => r.navios)), 5);
  const twh = niceScale(0, Math.max(...rows.map(r => r.twh)), 5);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" interval={1} {...axisProps} />
        <YAxis yAxisId="n" domain={ships.domain} ticks={ships.ticks} width={36} {...axisProps} />
        <YAxis yAxisId="e" orientation="right" domain={twh.domain} ticks={twh.ticks} width={36} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<ShipYear> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar yAxisId="n" dataKey="navios" fill={C.gnl} isAnimationActive={anim} />
        <Line yAxisId="e" dataKey="twh" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2} dot={{ r: 2.5 }} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Navios e descargas: the LNG unloaded by country of origin, year by year (TWh; the supply shares are on Balanço mensal) ----------
type OriginRow = { ano: number; total: number } & Record<string, number>;
export function GnlOriginChart({ data, names }: { data: Gnl['origem']; names: string[] }) {
  const years = [...new Set(data.map(o => o.ano))].sort((a, b) => a - b);
  const rows: OriginRow[] = years.map(y => {
    const items = data.filter(o => o.ano === y);
    const r = { ano: y, total: items.reduce((s, o) => s + o.gwh, 0) / 1000 } as OriginRow;
    for (const n of names) r[n] = (items.find(o => o.origem === n)?.gwh ?? 0) / 1000;
    return r;
  });
  const tip = (p: OriginRow): TipContent => ({
    title: `${p.ano} · TWh descarregados`,
    rows: [...names.filter(n => p[n] >= 0.005).map(n => ({ name: n, value: num(p[n], 1), color: ORIGIN_COLOUR[n] ?? C.outra })),
      { name: 'Total', value: num(p.total, 1), ink: true, strong: true }],
  });
  const { domain, ticks } = niceScale(0, Math.max(...rows.map(r => r.total)), 5);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="18%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" interval={1} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={36} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<OriginRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        {names.map(n => <Bar key={n} dataKey={n} stackId="o" fill={ORIGIN_COLOUR[n] ?? C.outra} isAnimationActive={anim} />)}
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Existências e regaseificação: the send-out to the network, day by day, against the published capacities ----------
type SendRow = Gnl['dias'][number];
export function GnlSendoutChart({ data, comercial, rececao }: { data: SendRow[]; comercial: number | null; rececao: number | null }) {
  const tip = (p: SendRow): TipContent => ({
    title: `${diaSemana(p.d)} · GWh`,
    rows: [
      { name: 'Emissão para a rede', value: num(p.emissao), color: C.gnl, strong: true },
      ...(p.descarga ? [{ name: 'Descarga de navios', value: num(p.descarga), color: C.descarga }] : []),
      { name: 'Expedido por cisterna', value: num(p.cisternas), color: C.ap },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.map(d => d.emissao)), rececao ?? 0), 5);
  const step = Math.max(1, Math.round(data.length / 8));
  const xt = data.filter((_, i) => i % step === 0).map(p => p.d);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <ComposedChart data={data} margin={{ top: 14, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={xt} tickFormatter={diaCurto} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<SendRow> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        {rececao != null && <ReferenceLine y={rececao} stroke={C.alerta} strokeDasharray="6 4" label={{ value: `Receção na rede: ${num(rececao)} GWh/d`, position: 'insideTopLeft', className: 'p-ref-label' }} />}
        {comercial != null && <ReferenceLine y={comercial} stroke={C.media} strokeDasharray="2 4" label={{ value: `Capacidade comercial: ${num(comercial)} GWh/d`, position: 'insideBottomRight', className: 'p-ref-label' }} />}
        <Area dataKey="emissao" type="monotone" stroke={C.gnl} fill={C.gnl} fillOpacity={0.35} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- A year's stock day by day, against the range of the years before (LNG tanks or the Carriço) ----------
type RangeRow = { i: number; band: [number, number] | null; atual: number | null; anterior: number | null };
export function StockRangeChart({ years, current, from, refs }: {
  years: { ano: number; gwh: (number | null)[] }[]; current: number; from: number; refs?: { y: number; label: string; color: string }[];
}) {
  const past = years.filter(y => y.ano >= from && y.ano < current);
  const cur = years.find(y => y.ano === current);
  const prev = years.find(y => y.ano === current - 1);
  const rows: RangeRow[] = Array.from({ length: 365 }, (_, i) => {
    const vals = finite(past.map(y => y.gwh[i]));
    return { i, band: vals.length ? [Math.min(...vals), Math.max(...vals)] : null, atual: cur?.gwh[i] ?? null, anterior: prev?.gwh[i] ?? null };
  });
  const tip = (p: RangeRow): TipContent => ({
    title: `${doyLabel(p.i)} · GWh`,
    rows: [
      { name: String(current), value: num(p.atual), ink: true, strong: true },
      { name: String(current - 1), value: num(p.anterior), color: C.backtest },
      ...(p.band ? [{ name: `${from} a ${current - 1}, mínimo e máximo`, value: `${num(p.band[0])} a ${num(p.band[1])}`, color: C.media }] : []),
    ],
  });
  const all = finite(rows.flatMap(r => [r.atual, r.anterior, ...(r.band ?? [])]));
  const { domain, ticks } = niceScale(0, Math.max(...all, ...(refs ?? []).map(r => r.y)), 5);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={rows} margin={{ top: 14, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="i" type="number" domain={[0, 364]} ticks={MONTH_START} tickFormatter={i => MONTHS[MONTH_START.indexOf(i)] ?? ''} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<RangeRow> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        {(refs ?? []).map((r, i) => <ReferenceLine key={r.label} y={r.y} stroke={r.color} strokeDasharray="6 4" label={{ value: r.label, position: i % 2 ? 'insideBottomRight' : 'insideTopLeft', className: 'p-ref-label' }} />)}
        <Area dataKey="band" type="monotone" stroke="none" fill={C.media} fillOpacity={0.22} isAnimationActive={anim} />
        <Line dataKey="anterior" type="monotone" stroke={C.backtest} strokeWidth={1.5} strokeDasharray="5 3" dot={false} connectNulls={false} isAnimationActive={anim} />
        <Line dataKey="atual" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.2} dot={false} connectNulls={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Expedição por cisterna: trucks month by month ----------
type TruckMonth = Gnl['meses'][number];
export function TrucksMonthChart({ data }: { data: TruckMonth[] }) {
  const tip = (p: TruckMonth): TipContent => ({
    title: mes(p.m),
    rows: [
      { name: 'Cisternas carregadas', value: num(p.cisternas), color: C.ap, strong: true },
      { name: 'Energia expedida', value: `${num(p.cisternas_gwh)} GWh`, ink: true },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.map(d => d.cisternas))), 5);
  const step = Math.max(1, Math.round(data.length / 8));
  return (
    <ResponsiveContainer width="100%" height={280}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" interval={step - 1} tickFormatter={m => `${mesCurto(m)} ${m.slice(2, 4)}`} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<TruckMonth> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="cisternas" fill={C.ap} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Expedição por cisterna: trucks each year since 2010 and the average load (our calculation) ----------
type TruckYear = Gnl['anual'][number] & { label: string };
export function TrucksYearChart({ data }: { data: Gnl['anual'] }) {
  const rows: TruckYear[] = data.map(y => ({ ...y, label: y.meses < 12 ? `${y.ano}*` : String(y.ano) }));
  const tip = (p: TruckYear): TipContent => ({
    title: `${p.ano}${p.meses < 12 ? ` · ${p.meses} meses` : ''}`,
    rows: [
      { name: 'Cisternas', value: num(p.cisternas), color: C.ap, strong: true },
      { name: 'Energia expedida', value: `${num(p.cisternas_gwh)} GWh`, ink: true },
      { name: 'Carga média (cálculo nosso)', value: `${num(p.mwh_por_cisterna)} MWh`, color: C.media },
    ],
  });
  const n = niceScale(0, Math.max(...rows.map(r => r.cisternas)), 5);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="20%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" interval={1} {...axisProps} />
        <YAxis domain={n.domain} ticks={n.ticks} width={48} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<TruckYear> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="cisternas" fill={C.ap} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- A small bar chart of published shares (the causes of late truck fillings) ----------
export function SharesChart({ data, color }: { data: { label: string; pct: number }[]; color: string }) {
  const tip = (p: { label: string; pct: number }): TipContent => ({ title: p.label, rows: [{ name: 'Dos casos', value: pct(p.pct, 0), color, strong: true }] });
  return (
    <ResponsiveContainer width="100%" height={40 + data.length * 34}>
      <BarChart data={data} layout="vertical" margin={{ top: 4, right: 24, bottom: 0, left: 0 }} barCategoryGap="22%">
        <XAxis type="number" domain={[0, 100]} ticks={[0, 25, 50, 75, 100]} tickFormatter={v => `${v}%`} {...axisProps} />
        <YAxis type="category" dataKey="label" width={190} {...axisProps} />
        <Tooltip content={<Tip<{ label: string; pct: number }> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="pct" fill={color} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Existências (Carriço): the stock at each month's end since 2010, beside the capacity it is a share of ----------
type MonthEnd = Armazenamento['meses'][number] & { ref: number | null };
export function StorageMonthEndChart({ data, referencia }: { data: Armazenamento['meses']; referencia: Armazenamento['referencia'] }) {
  const rows: MonthEnd[] = data.map(m => ({ ...m, ref: referencia.find(r => r.ano === +m.m.slice(0, 4))?.gwh ?? null }));
  const tip = (p: MonthEnd): TipContent => ({
    title: `Fim de ${mes(p.m)}`,
    rows: [
      { name: 'Existências', value: `${num(p.existencias)} GWh`, color: C.carrico, strong: true },
      { name: 'Em % da capacidade comercial', value: pct(p.pct), ink: true },
      ...(p.ref != null ? [{ name: 'Capacidade em que assenta a %', value: `${num(p.ref)} GWh`, color: C.media }] : []),
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...finite(rows.flatMap(r => [r.existencias, r.ref]))), 5);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" ticks={januaries(rows)} interval={0} tickFormatter={m => m.slice(0, 4)} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<MonthEnd> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Area dataKey="existencias" type="monotone" stroke={C.carrico} fill={C.carrico} fillOpacity={0.3} isAnimationActive={anim} />
        <Line dataKey="ref" type="stepAfter" stroke={C.media} strokeWidth={1.5} strokeDasharray="5 3" dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Existências (Carriço): the fill on 1 November of each year ----------
type Nov = Armazenamento['novembro'][number];
export function NovemberFillChart({ data, target }: { data: Nov[]; target: number | null }) {
  const tip = (p: Nov): TipContent => ({
    title: `1 de novembro de ${p.ano}`,
    rows: [
      { name: 'Em % da capacidade comercial', value: pct(p.pct), color: C.carrico, strong: true },
      { name: 'Existências', value: `${num(p.gwh)} GWh`, ink: true },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...finite(data.map(d => d.pct)), 100), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 14, right: 4, bottom: 0, left: 0 }} barCategoryGap="22%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" interval={1} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => `${v}%`} {...axisProps} />
        <Tooltip content={<Tip<Nov> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <ReferenceLine y={100} className="p-today-line" strokeDasharray="3 3" label={{ value: 'Capacidade comercial', position: 'insideTopLeft', className: 'p-ref-label' }} />
        {target != null && <ReferenceLine y={target} stroke={C.alerta} strokeDasharray="6 4" label={{ value: `Meta europeia de 2025: ${num(target)}%`, position: 'insideBottomRight', className: 'p-ref-label' }} />}
        <Bar dataKey="pct" fill={C.carrico} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Injeção e extração: the day's movements over the last year (injection up, extraction down) ----------
type MoveRow = Armazenamento['dias'][number] & { ext: number | null };
export function StorageFlowsChart({ data, injecao, extracao }: { data: Armazenamento['dias']; injecao: number | null; extracao: number | null }) {
  const rows: MoveRow[] = data.map(d => ({ ...d, ext: d.extracao == null ? null : -d.extracao }));
  const tip = (p: MoveRow): TipContent => ({
    title: `${diaSemana(p.d)} · GWh`,
    rows: [
      { name: 'Injeção', value: num(p.injecao), color: C.carrico, strong: (p.injecao ?? 0) > 0 },
      { name: 'Extração', value: num(p.extracao), color: C.gas, strong: (p.extracao ?? 0) > 0 },
      { name: 'Existências', value: num(p.existencias), ink: true },
    ],
  });
  const lo = Math.min(...finite(rows.map(r => r.ext)), extracao != null ? -extracao : 0);
  const hi = Math.max(...finite(rows.map(r => r.injecao)), injecao ?? 0);
  const { domain, ticks } = niceScale(lo, hi, 6);
  const step = Math.max(1, Math.round(rows.length / 8));
  const xt = rows.filter((_, i) => i % step === 0).map(p => p.d);
  return (
    <ResponsiveContainer width="100%" height={300}>
      <ComposedChart data={rows} margin={{ top: 14, right: 8, bottom: 0, left: 0 }} stackOffset="sign">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="d" ticks={xt} tickFormatter={diaCurto} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={44} tickFormatter={v => num(Math.abs(v))} {...axisProps} />
        <Tooltip content={<Tip<MoveRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <ReferenceLine y={0} className="p-today-line" />
        {injecao != null && <ReferenceLine y={injecao} stroke={C.carrico} strokeDasharray="6 4" label={{ value: `Capacidade de injeção: ${num(injecao)} GWh/d`, position: 'insideTopLeft', className: 'p-ref-label' }} />}
        {extracao != null && <ReferenceLine y={-extracao} stroke={C.gas} strokeDasharray="6 4" label={{ value: `Extração, capacidade comercial: ${num(extracao, 1)} GWh/d`, position: 'insideBottomLeft', className: 'p-ref-label' }} />}
        <Bar dataKey="injecao" stackId="m" fill={C.carrico} isAnimationActive={anim} />
        <Bar dataKey="ext" stackId="m" fill={C.gas} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Injeção e extração: the month's net movement since 2010 (more injected than extracted above zero) ----------
type NetRow = Armazenamento['meses'][number] & { net: number };
export function StorageNetChart({ data }: { data: Armazenamento['meses'] }) {
  const rows: NetRow[] = data.map(m => ({ ...m, net: (m.injecao ?? 0) - (m.extracao ?? 0) }));
  const tip = (p: NetRow): TipContent => ({
    title: `${mes(p.m)} · GWh`,
    rows: [
      { name: 'Injeção', value: num(p.injecao), color: C.carrico },
      { name: 'Extração', value: num(p.extracao), color: C.gas },
      { name: 'Saldo', value: num(p.net), ink: true, strong: true },
    ],
  });
  const { domain, ticks } = niceScale(Math.min(...rows.map(r => r.net)), Math.max(...rows.map(r => r.net)), 6);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <BarChart data={rows} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="m" ticks={januaries(rows)} interval={0} tickFormatter={m => m.slice(0, 4)} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={48} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<NetRow> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <ReferenceLine y={0} className="p-today-line" />
        <Bar dataKey="net" isAnimationActive={anim}>
          {rows.map(r => <Cell key={r.m} fill={r.net >= 0 ? C.carrico : C.gas} />)}
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Cavidades do Carriço: each cavity's capacity (PDIRG 2026-2035, end of 2024) ----------
type Cav = Armazenamento['cavidades'][number];
export function CavitiesChart({ data: unsorted }: { data: Cav[] }) {
  const data = [...unsorted].sort((a, b) => Number(b.cavidade.startsWith('TGC')) - Number(a.cavidade.startsWith('TGC')) || a.cavidade.localeCompare(b.cavidade));
  const total = data.reduce((s, c) => s + c.gwh, 0);
  const tip = (p: Cav): TipContent => ({ title: p.cavidade, rows: [{ name: 'Capacidade', value: `${num(p.gwh)} GWh`, color: C.carrico, strong: true }], note: `${pct((100 * p.gwh) / total)} das seis cavidades` });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(c => c.gwh)), 5);
  return (
    <ResponsiveContainer width="100%" height={60 + data.length * 36}>
      <BarChart data={data} layout="vertical" margin={{ top: 4, right: 24, bottom: 0, left: 0 }} barCategoryGap="22%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="cavidade" width={70} {...axisProps} />
        <Tooltip content={<Tip<Cav> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="gwh" fill={C.carrico} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Cavidades do Carriço: cavities and storage volume at each year's end (REN's network table) ----------
type CavYear = Armazenamento['infraestrutura'][number];
export function CavitiesHistoryChart({ data }: { data: CavYear[] }) {
  const tip = (p: CavYear): TipContent => ({
    title: `Fim de ${p.ano}`,
    rows: [
      { name: 'Cavidades', value: num(p.cavidades), color: C.carrico, strong: true },
      { name: 'Volume de armazenamento', value: `${num(p.mm3)} Mm3`, ink: true },
    ],
  });
  const v = niceScale(0, Math.max(...data.map(d => d.mm3)), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <ComposedChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" interval={1} {...axisProps} />
        <YAxis yAxisId="c" domain={[0, 8]} ticks={[0, 2, 4, 6, 8]} width={28} {...axisProps} />
        <YAxis yAxisId="v" orientation="right" domain={v.domain} ticks={v.ticks} width={40} tickFormatter={x => num(x)} {...axisProps} />
        <Tooltip content={<Tip<CavYear> render={tip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar yAxisId="c" dataKey="cavidades" fill={C.carrico} isAnimationActive={anim} />
        <Line yAxisId="v" dataKey="mm3" type="stepAfter" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2} dot={false} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Injeção e extração: the gas injected and extracted each year since 2010 ----------
type MoveYear = Armazenamento['anual'][number] & { label: string };
export function StorageYearsChart({ data }: { data: Armazenamento['anual'] }) {
  const rows: MoveYear[] = data.map(y => ({ ...y, label: y.meses < 12 ? `${y.ano}*` : String(y.ano) }));
  const tip = (p: MoveYear): TipContent => ({
    title: `${p.ano}${p.meses < 12 ? ` · ${p.meses} meses` : ''} · GWh`,
    rows: [
      { name: 'Injeção', value: num(p.injecao), color: C.carrico },
      { name: 'Extração', value: num(p.extracao), color: C.gas },
      { name: 'Existências no fim do período', value: num(p.existencias_fim), ink: true },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...rows.flatMap(r => [r.injecao, r.extracao])), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <LineChart data={rows} margin={{ top: 8, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" interval={1} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={48} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<MoveYear> render={tip} />} cursor={{ strokeDasharray: '3 3' }} />
        <Line dataKey="injecao" type="monotone" stroke={C.carrico} strokeWidth={2} dot={{ r: 2.5 }} isAnimationActive={anim} />
        <Line dataKey="extracao" type="monotone" stroke={C.gas} strokeWidth={2} dot={{ r: 2.5 }} isAnimationActive={anim} />
      </LineChart>
    </ResponsiveContainer>
  );
}
