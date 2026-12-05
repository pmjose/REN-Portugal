import { Bar, BarChart, CartesianGrid, ComposedChart, Line, LineChart, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { Rede, RntMap } from '../data/types';
import { num, pct } from '../data/fmt';
import { C, KV_COLOUR, axisProps, finite, niceScale, reduceMotion } from './scale';
import { Tip, type TipContent } from './kit';

const anim = !reduceMotion;

// ---------- Linhas e subestações: the mapped network over mainland Portugal ----------
export function RntMapChart({ map, show }: { map: RntMap; show: Record<number, boolean> }) {
  return (
    <svg className="v-map" viewBox={`0 0 ${map.w} ${map.h}`} role="img" aria-label="Mapa das linhas de 150, 220 e 400 kV em Portugal continental">
      <path className="v-map-es" d={map.espanha} />
      <path className="v-map-pt" d={map.portugal} />
      {[...map.linhas].sort((a, b) => a.kv - b.kv).filter(l => show[l.kv]).map(l => (
        <path key={l.kv} d={l.d} fill="none" stroke={KV_COLOUR[l.kv]} strokeWidth={l.kv === 400 ? 1.7 : 1.15} strokeLinecap="round" strokeLinejoin="round" />
      ))}
      {map.subestacoes.filter(s => show[s.kv]).map((s, i) => (
        <circle key={i} className="v-map-sub" cx={s.x} cy={s.y} r={s.kv === 400 ? 2.6 : 2.1}>
          <title>{`${s.nome ?? 'Subestação'} · ${s.kv} kV`}</title>
        </circle>
      ))}
    </svg>
  );
}

// ---------- Linhas e subestações: circuit length by voltage at the end of each year ----------
type Inv = Rede['inventario'][number];
const invTip = (p: Inv): TipContent => ({
  title: `31 de dezembro de ${p.ano} · km de circuitos`,
  rows: [
    { name: '400 kV', value: num(p.km_400), color: KV_COLOUR[400] },
    { name: '220 kV', value: num(p.km_220), color: KV_COLOUR[220] },
    { name: '150 kV', value: num(p.km_150), color: KV_COLOUR[150] },
    { name: 'Total', value: num(p.km), ink: true, strong: true },
  ],
  note: `${num(p.subestacoes)} subestações e ${num(p.postos)} postos · ${num(p.mva)} MVA de transformação`,
});

export function InventoryChart({ data }: { data: Inv[] }) {
  const { domain, ticks } = niceScale(0, Math.max(...data.map(p => p.km)), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="30%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={52} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<Inv> render={invTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="km_150" stackId="k" fill={KV_COLOUR[150]} isAnimationActive={anim} />
        <Bar dataKey="km_220" stackId="k" fill={KV_COLOUR[220]} isAnimationActive={anim} />
        <Bar dataKey="km_400" stackId="k" fill={KV_COLOUR[400]} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Linhas e subestações: the largest substations by transformation power ----------
type Sub = Rede['subestacoes'][number] & { total: number };
const subTip = (p: Sub): TipContent => ({
  title: `${p.nome} (${p.sigla}) · ${p.concelho}`,
  rows: [
    { name: 'Transformação', value: `${num(p.transformacao_mva)} MVA`, color: C.hidrica },
    { name: 'Autotransformação', value: `${num(p.autotransformacao_mva)} MVA`, color: C.eolica },
    { name: 'Total', value: `${num(p.total)} MVA`, ink: true, strong: true },
  ],
  note: `${p.tensoes} kV · em serviço desde ${p.ano ?? '—'} · ${num(p.paineis)} painéis`,
});

export function SubstationsChart({ data, top = 12 }: { data: Rede['subestacoes']; top?: number }) {
  const rows: Sub[] = data.map(s => ({ ...s, total: s.transformacao_mva + s.autotransformacao_mva })).sort((a, b) => b.total - a.total || a.nome.localeCompare(b.nome, 'pt')).slice(0, top);
  const { domain, ticks } = niceScale(0, Math.max(...rows.map(r => r.total)), 4);
  return (
    <ResponsiveContainer width="100%" height={Math.max(240, rows.length * 26 + 30)}>
      <BarChart data={rows} layout="vertical" margin={{ top: 4, right: 12, bottom: 0, left: 4 }} barCategoryGap="22%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="nome" width={112} interval={0} {...axisProps} />
        <Tooltip content={<Tip<Sub> render={subTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="transformacao_mva" stackId="s" fill={C.hidrica} isAnimationActive={anim} />
        <Bar dataKey="autotransformacao_mva" stackId="s" fill={C.eolica} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Qualidade: availability of lines, transformers and combined, against the 97,5% reference ----------
type Avail = Rede['disponibilidade'][number];
const availTip = (p: Avail): TipContent => ({
  title: `${p.ano} · disponibilidade`,
  rows: [
    { name: 'Combinada', value: pct(p.combinada, 2), ink: true, strong: true },
    { name: 'Linhas', value: pct(p.linhas, 2), color: C.hidrica },
    { name: 'Transformadores', value: pct(p.transformadores, 2), color: C.gas },
  ],
});

export function AvailabilityChart({ data, reference }: { data: Avail[]; reference: number | null }) {
  const vals = finite(data.flatMap(p => [p.linhas, p.transformadores, p.combinada]));
  const { domain, ticks } = niceScale(Math.min(...vals, reference ?? 100), Math.max(...vals), 5, false);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <LineChart data={data} margin={{ top: 14, right: 8, bottom: 0, left: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={48} tickFormatter={v => `${num(v, 1)}%`} {...axisProps} />
        <Tooltip content={<Tip<Avail> render={availTip} />} cursor={{ strokeDasharray: '3 3' }} />
        {reference != null && <ReferenceLine y={reference} stroke={C.alerta} strokeDasharray="6 4" strokeWidth={1.4} label={{ value: `Referência: ${num(reference, 1)}%`, position: 'insideBottomLeft', className: 'p-ref-label' }} />}
        <Line dataKey="transformadores" type="monotone" stroke={C.gas} strokeWidth={1.8} dot={{ r: 2.5 }} isAnimationActive={anim} />
        <Line dataKey="linhas" type="monotone" stroke={C.hidrica} strokeWidth={1.8} dot={{ r: 2.5 }} isAnimationActive={anim} />
        <Line dataKey="combinada" type="monotone" className="p-ink-stroke" stroke="#1F2C5C" strokeWidth={2.6} dot={{ r: 3 }} isAnimationActive={anim} />
      </LineChart>
    </ResponsiveContainer>
  );
}

// ---------- Incidentes: incidents by origin each year, with the faults per 100 km of overhead line ----------
type Inc = Rede['incidentes'][number];
const incTip = (p: Inc): TipContent => ({
  title: `${p.ano} · incidentes com impacto na RNT`,
  rows: [
    { name: 'Origem na rede de muito alta tensão', value: num(p.origem_mat), color: C.alerta },
    { name: 'Origem na alta tensão da RNT', value: num(p.origem_at), color: C.gas },
    { name: 'Origem em redes externas', value: num(p.externas), color: C.anterior },
    { name: 'Total', value: num(p.total), ink: true, strong: true },
    { name: 'Defeitos por 100 km', value: num(p.defeitos_100km, 2), color: C.hidrica },
  ],
});

export function IncidentsChart({ data }: { data: Inc[] }) {
  const { domain, ticks } = niceScale(0, Math.max(...data.map(p => p.total)), 5);
  const d2 = niceScale(0, Math.max(...data.map(p => p.defeitos_100km)), 5);
  return (
    <ResponsiveContainer width="100%" height={280}>
      <ComposedChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="30%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" {...axisProps} />
        <YAxis yAxisId="n" domain={domain} ticks={ticks} width={40} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis yAxisId="d" orientation="right" domain={d2.domain} ticks={d2.ticks} width={36} tickFormatter={v => num(v, 1)} {...axisProps} />
        <Tooltip content={<Tip<Inc> render={incTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar yAxisId="n" dataKey="origem_mat" stackId="i" fill={C.alerta} isAnimationActive={anim} />
        <Bar yAxisId="n" dataKey="origem_at" stackId="i" fill={C.gas} isAnimationActive={anim} />
        <Bar yAxisId="n" dataKey="externas" stackId="i" fill={C.anterior} isAnimationActive={anim} />
        <Line yAxisId="d" dataKey="defeitos_100km" type="monotone" stroke={C.hidrica} strokeWidth={2.2} dot={{ r: 3 }} isAnimationActive={anim} />
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---------- Capacidade de receção: capacity already given to new generation not yet connected, by installation ----------
// Annex N has two columns that add up: capacity given to generation (not UPP/UPAC) and to small production and self-consumption units.
type Com = Rede['capacidade_comprometida'][number] & { total: number };
const comTip = (p: Com): TipContent => ({
  title: `${p.instalacao} · MVA atribuídos, por ligar`,
  rows: [
    { name: 'Atribuída (não UPP/UPAC)', value: num(p.mva), color: C.importacao },
    { name: 'Atribuída a UPP/UPAC', value: num(p.upp_upac_mva), color: C.solar },
    { name: 'Total', value: num(p.total), ink: true, strong: true },
  ],
  note: p.nota ?? undefined,
});

export function CommittedChart({ data, top = 15 }: { data: Rede['capacidade_comprometida']; top?: number }) {
  const rows: Com[] = data.map(r => ({ ...r, total: r.mva + r.upp_upac_mva })).sort((a, b) => b.total - a.total || a.instalacao.localeCompare(b.instalacao, 'pt')).slice(0, top);
  const { domain, ticks } = niceScale(0, Math.max(...rows.map(r => r.total)), 4);
  return (
    <ResponsiveContainer width="100%" height={rows.length * 26 + 34}>
      <BarChart data={rows} layout="vertical" margin={{ top: 4, right: 12, bottom: 0, left: 4 }} barCategoryGap="20%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="instalacao" width={128} interval={0} {...axisProps} />
        <Tooltip content={<Tip<Com> render={comTip} />} cursor={{ fill: 'rgba(99, 197, 240, 0.08)' }} />
        <Bar dataKey="mva" stackId="c" fill={C.importacao} isAnimationActive={anim} />
        <Bar dataKey="upp_upac_mva" stackId="c" fill={C.solar} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}
