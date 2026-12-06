// Chart helpers that are not components: palette, labels, scales and series utilities.
import { useSyncExternalStore } from 'react';

// Colours per source, chosen to read on both themes. Lines that should follow the theme's ink use the
// .p-ink-stroke / .p-ink-fill classes instead (styled in views.css).
export const C = {
  hidrica: '#2F7FD3',
  eolica: '#63C5F0',
  solar: '#F2C94C',
  biomassa: '#86A93A',
  gas: '#F2994A',
  outra: '#A3ABB6',
  baterias: '#B7D43D',
  importacao: '#8E7CE6',
  pt: '#2F7FD3',
  es: '#E9A23B',
  prev: '#7FA324',
  band: '#B7D43D',
  backtest: '#3FA9DB',
  alerta: '#EB5757',
  media: '#94A0AE',
  gnl: '#63C5F0',
  descarga: '#A5C756',
  atual: '#A5C756',
  anterior: '#B9C1CC',
  carvao: '#5B6472',
  bombagem: '#5468D4',
  ano2023: '#94A0AE',
  // Gás: where gas enters and leaves the transmission network, and the consumption segments (as on the Cockpit:
  // electricity generation in the gas orange, the conventional segment in blue).
  sines: '#63C5F0',
  espanha: '#E9A23B',
  carrico: '#8E7CE6',
  grms: '#2F7FD3',
  eletrico: '#F2994A',
  distribuicao: '#2F7FD3',
  ap: '#86A93A',
  uag: '#B9C1CC',
} as const;

// The origin of the gas that entered the system (REN's breakdown), one colour per country.
export const ORIGIN_COLOUR: Record<string, string> = {
  'Nigéria': '#2F7FD3', 'Estados Unidos': '#63C5F0', 'Qatar': '#8E7CE6', 'Rússia': '#EB5757', 'Trinidade e Tobago': '#86A93A',
  'Argélia': '#F2C94C', 'Noruega': '#5468D4', 'Egito': '#D98C5F', 'Interligações Espanha': '#E9A23B', 'Outros': '#B9C1CC',
};

// Transmission lines by voltage, on the map and the charts.
export const KV_COLOUR: Record<number, string> = { 400: '#EB5757', 220: '#2F7FD3', 150: '#7FA324' };

// One colour per year on the year-by-year charts, the latest year the strongest.
const YEAR_COLOURS = ['#B9C1CC', '#94A0AE', '#63C5F0', '#2F7FD3'];
export const yearColour = (i: number, n: number) => YEAR_COLOURS[YEAR_COLOURS.length - n + i] ?? YEAR_COLOURS[0];

export const SOURCE_LABEL: Record<string, string> = {
  hidrica: 'Hídrica', eolica: 'Eólica', solar: 'Solar', biomassa: 'Biomassa', gas: 'Gás natural',
  outra: 'Outra térmica', baterias: 'Baterias', importacao: 'Importação', saldo: 'Saldo importador', carvao: 'Carvão', bombagem: 'Bombagem',
};

/** Domain and ticks from one 1/2/5 x 10^n step, rounded outward, so the top tick sits on the edge. */
export function niceScale(lo: number, hi: number, maxTicks = 5, includeZero = true) {
  if (includeZero) { lo = Math.min(0, lo); hi = Math.max(0, hi); }
  if (!(hi > lo)) hi = lo + 1;
  const raw = (hi - lo) / maxTicks;
  const mag = 10 ** Math.floor(Math.log10(raw));
  const step = [1, 2, 5, 10].map(m => m * mag).find(s => s >= raw) ?? 10 * mag;
  const start = Math.floor(lo / step) * step;
  const end = Math.ceil(hi / step) * step;
  const ticks: number[] = [];
  for (let v = start; v <= end + step / 2; v += step) ticks.push(Number(v.toFixed(10)));
  return { domain: [start, end] as [number, number], ticks };
}

export const finite = (xs: (number | null | undefined)[]) => xs.filter((x): x is number => typeof x === 'number' && Number.isFinite(x));

export const reduceMotion = typeof window !== 'undefined' && window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;

export const axisProps = { tickLine: false, axisLine: false, tick: { fontSize: 12 }, tickMargin: 8 } as const;

// Phones: horizontal bar charts give their category labels less room, so the bars keep most of the width.
const NARROW = '(max-width: 640px)';
const subscribeNarrow = (cb: () => void) => {
  const m = window.matchMedia?.(NARROW);
  m?.addEventListener('change', cb);
  return () => m?.removeEventListener('change', cb);
};
export const useNarrow = () => useSyncExternalStore(subscribeNarrow, () => !!window.matchMedia?.(NARROW).matches, () => false);
