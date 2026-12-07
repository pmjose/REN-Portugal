import { Bar, BarChart, CartesianGrid, Cell, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { RntMap, TerritorioMap } from '../data/types';
import { num } from '../data/fmt';
import { C, axisProps, niceScale, reduceMotion, useNarrow } from './scale';
import { Tip, type TipContent } from './kit';
import { AREA_COLOUR, NET, gustColour } from './territorio-series';

const anim = !reduceMotion;
const cursor = { fill: 'rgba(99, 197, 240, 0.08)' };

// ---------- The map: the RNT map's outline and lines, with one overlay (classified areas, a year's burnt areas, or the
// gusts at the substations during storm Kristin) ----------
export type GustPoint = { nome: string; lat: number; lon: number; r28: number | null };
export type MapMode = { kind: 'areas' } | { kind: 'ardidas'; ano: number } | { kind: 'rajadas'; pontos: GustPoint[] };
// A longitude and latitude on the map, with the projection the map was built with (scripts/build-territorio-map.mjs).
const project = ({ k, x, y }: TerritorioMap['proj'], lon: number, lat: number) => {
  const r = Math.PI / 180;
  return [x + k * lon * r, y - k * Math.log(Math.tan(Math.PI / 4 + (lat * r) / 2))];
};
export function TerritoryMap({ base, over, mode, label }: { base: RntMap; over: TerritorioMap; mode: MapMode; label: string }) {
  const burnt = mode.kind === 'ardidas' ? over.ardidas.find(a => a.ano === mode.ano) : undefined;
  return (
    <svg className="v-map" viewBox={`0 0 ${base.w} ${base.h}`} role="img" aria-label={label}>
      <path className="v-map-es" d={base.espanha} />
      <path className="v-map-pt" d={base.portugal} />
      {mode.kind === 'areas' && over.areas.map(a => (
        <path key={a.classe} d={a.d} fill={AREA_COLOUR[a.classe]} fillOpacity={0.28} stroke={AREA_COLOUR[a.classe]} strokeOpacity={0.6} strokeWidth={0.5} fillRule="evenodd" />
      ))}
      {burnt && <path d={burnt.d} fill={NET.ardida} fillOpacity={0.55} stroke="none" />}
      {base.linhas.map(l => (
        <path key={l.kv} d={l.d} fill="none" stroke={NET.linha} strokeOpacity={mode.kind === 'rajadas' ? 0.35 : 0.75} strokeWidth={l.kv === 400 ? 1.2 : 0.8} strokeLinecap="round" strokeLinejoin="round" />
      ))}
      {mode.kind !== 'rajadas' && <path d={over.gasodutos} fill="none" stroke={NET.gasoduto} strokeWidth={1.1} strokeLinecap="round" strokeLinejoin="round" />}
      {mode.kind === 'rajadas' && mode.pontos.map(p => {
        const [cx, cy] = project(over.proj, p.lon, p.lat);
        return (
          <circle key={`${p.lon},${p.lat}`} cx={cx} cy={cy} r={3.4} fill={gustColour(p.r28)} stroke="var(--card-bg)" strokeWidth={0.8}>
            <title>{`${p.nome} · rajada máxima de ${num(p.r28)} km/h a 28 de janeiro de 2026`}</title>
          </circle>
        );
      })}
    </svg>
  );
}

// ---------- Áreas protegidas: our km of lines and pipelines in each kind of classified area ----------
export type ClassRow = { label: string; linhas: number; gasodutos: number };
export function ClassesChart({ data }: { data: ClassRow[] }) {
  const narrow = useNarrow();
  const tip = (p: ClassRow): TipContent => ({
    title: `${p.label} · km (cálculo nosso)`,
    rows: [{ name: 'Linhas', value: num(p.linhas, 1), color: NET.linha }, { name: 'Gasodutos', value: num(p.gasodutos, 1), color: NET.gasoduto }],
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => Math.max(r.linhas, r.gasodutos))), 5);
  return (
    <ResponsiveContainer width="100%" height={60 + data.length * (narrow ? 64 : 52)}>
      <BarChart data={data} layout="vertical" margin={{ top: 4, right: narrow ? 12 : 28, bottom: 0, left: 0 }} barCategoryGap="24%" barGap={2}>
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="label" width={narrow ? 110 : 190} {...axisProps} tick={{ fontSize: narrow ? 11 : 12 }} />
        <Tooltip content={<Tip<ClassRow> render={tip} />} cursor={cursor} />
        <Bar dataKey="linhas" fill={NET.linha} isAnimationActive={anim} />
        <Bar dataKey="gasodutos" fill={NET.gasoduto} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Áreas protegidas: what REN did for the white storks each year ----------
export type StorkRow = { ano: number; plataformas: number; dissuasores: number; transferidos: number; ninhos: number; taxa: number };
export function StorksChart({ data }: { data: StorkRow[] }) {
  const tip = (p: StorkRow): TipContent => ({
    title: `${p.ano} · cegonha-branca`,
    rows: [
      { name: 'Plataformas instaladas', value: num(p.plataformas), color: C.prev },
      { name: 'Dissuasores de poiso instalados', value: num(p.dissuasores), color: C.eolica },
      { name: 'Ninhos transferidos', value: num(p.transferidos), color: C.carrico },
      { name: 'Ninhos nos apoios', value: num(p.ninhos), ink: true },
      { name: 'Taxa de acidentes', value: `${num(p.taxa, 2)}%`, ink: true, strong: true },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => Math.max(r.plataformas, r.dissuasores, r.transferidos))), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="26%" barGap={3}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} allowDecimals={false} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<StorkRow> render={tip} />} cursor={cursor} />
        <Bar dataKey="plataformas" fill={C.prev} isAnimationActive={anim} />
        <Bar dataKey="dissuasores" fill={C.eolica} isAnimationActive={anim} />
        <Bar dataKey="transferidos" fill={C.carrico} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Incêndios rurais: our km of lines and pipelines inside each year's burnt areas ----------
export type BurntRow = { ano: number; km_linhas: number; km_gasodutos: number; ha: number; areas: number };
export function BurntYearsChart({ data }: { data: BurntRow[] }) {
  const tip = (p: BurntRow): TipContent => ({
    title: `${p.ano} · cálculo nosso`,
    rows: [
      { name: 'Linhas em área ardida, km', value: num(p.km_linhas, 1), color: NET.linha },
      { name: 'Gasodutos em área ardida, km', value: num(p.km_gasodutos, 1), color: NET.gasoduto },
      { name: 'Área ardida (ICNF), ha', value: num(p.ha), ink: true, strong: true },
    ],
    note: `${num(p.areas)} áreas ardidas no ano`,
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => r.km_linhas + r.km_gasodutos)), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="18%">
        <CartesianGrid vertical={false} />
        <XAxis dataKey="ano" interval={1} {...axisProps} />
        <YAxis domain={domain} ticks={ticks} width={40} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<BurntRow> render={tip} />} cursor={cursor} />
        <Bar dataKey="km_linhas" stackId="b" fill={NET.linha} isAnimationActive={anim} />
        <Bar dataKey="km_gasodutos" stackId="b" fill={NET.gasoduto} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Tempestades e clima: the strongest gusts at the substations on 28 January 2026 ----------
export type GustRow = { nome: string; r28: number; r27: number | null };
export function GustsChart({ data }: { data: GustRow[] }) {
  const narrow = useNarrow();
  const tip = (p: GustRow): TipContent => ({
    title: p.nome,
    rows: [
      { name: '28 de janeiro, km/h', value: num(p.r28), color: gustColour(p.r28), strong: true },
      { name: '27 de janeiro, km/h', value: num(p.r27), ink: true },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => r.r28)), 5);
  return (
    <ResponsiveContainer width="100%" height={60 + data.length * (narrow ? 40 : 26)}>
      <BarChart data={data} layout="vertical" margin={{ top: 4, right: narrow ? 12 : 28, bottom: 0, left: 0 }} barCategoryGap="22%">
        <CartesianGrid horizontal={false} />
        <XAxis type="number" domain={domain} ticks={ticks} tickFormatter={v => num(v)} {...axisProps} />
        <YAxis type="category" dataKey="nome" width={narrow ? 130 : 230} {...axisProps} tick={{ fontSize: narrow ? 11 : 12 }} />
        <Tooltip content={<Tip<GustRow> render={tip} />} cursor={cursor} />
        <Bar dataKey="r28" isAnimationActive={anim}>
          {data.map(r => <Cell key={r.nome} fill={gustColour(r.r28)} />)}
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
}

// ---------- Tempestades e clima: each year's days of strong gusts and of heat at any substation ----------
export type ClimateRow = { label: string; ano: number; rajadas: number; calor: number; rajada_max: number; tmax: number; parcial: boolean };
export function ClimateYearsChart({ data }: { data: ClimateRow[] }) {
  const tip = (p: ClimateRow): TipContent => ({
    title: `${p.ano}${p.parcial ? ', até novembro' : ''} · cálculo nosso`,
    rows: [
      { name: 'Dias com rajada de 100 km/h ou mais', value: num(p.rajadas), color: C.hidrica },
      { name: 'Dias com 40 °C ou mais', value: num(p.calor), color: C.alerta },
      { name: 'Rajada máxima, km/h', value: num(p.rajada_max), ink: true },
      { name: 'Temperatura máxima, °C', value: num(p.tmax, 1), ink: true },
    ],
  });
  const { domain, ticks } = niceScale(0, Math.max(...data.map(r => Math.max(r.rajadas, r.calor))), 5);
  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 4, bottom: 0, left: 0 }} barCategoryGap="22%" barGap={2}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" interval={0} {...axisProps} tick={{ fontSize: 11 }} />
        <YAxis domain={domain} ticks={ticks} width={32} allowDecimals={false} tickFormatter={v => num(v)} {...axisProps} />
        <Tooltip content={<Tip<ClimateRow> render={tip} />} cursor={cursor} />
        <Bar dataKey="rajadas" fill={C.hidrica} isAnimationActive={anim} />
        <Bar dataKey="calor" fill={C.alerta} isAnimationActive={anim} />
      </BarChart>
    </ResponsiveContainer>
  );
}
