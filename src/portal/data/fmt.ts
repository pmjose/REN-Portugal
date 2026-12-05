// European Portuguese formatting: decimal comma, thousands grouped with a space from 1 000 (as REN writes them),
// dates parsed as calendar days so a time zone can never move them.
import type { Iso } from './types';

const nfCache = new Map<number, Intl.NumberFormat>();
const nf = (d: number) => {
  let f = nfCache.get(d);
  if (!f) {
    f = new Intl.NumberFormat('pt-PT', { minimumFractionDigits: d, maximumFractionDigits: d, useGrouping: 'always' });
    nfCache.set(d, f);
  }
  return f;
};

/** A number, or a dash when REN has not published it (never a zero). */
export const num = (x: number | null | undefined, d = 0) => (x == null || Number.isNaN(x) ? '—' : nf(d).format(x));
export const pct = (x: number | null | undefined, d = 1) => (x == null ? '—' : `${num(x, d)}%`);
/** A measured quantity as REN writes it: up to two decimals, no trailing zeros (923,5 horas; 606,23 minutos; 40 849 MVA). */
export const qty = (x: number | null | undefined) => (x == null || Number.isNaN(x) ? '—' : nf(2).format(x).replace(/,00$/, '').replace(/(,\d)0$/, '$1'));
/** With an explicit sign and a true minus. */
export const signed = (x: number | null | undefined, d = 1) => (x == null ? '—' : `${x > 0 ? '+' : x < 0 ? '−' : ''}${num(Math.abs(x), d)}`);
/** AI text as it is set on screen: no line break inside «9 064» or between a number and its unit. */
export const typeset = (s: string) =>
  s.replace(/(\d) (?=\d{3}(?!\d))/g, '$1\u00a0').replace(/(\d) (?=(?:GWh|MWh|MW|MVA|kV|km|€\/MWh|%|minutos|horas|dias|pontos)(?![\p{L}]))/gu, '$1\u00a0');

const day = (iso: Iso) => new Date(`${iso.slice(0, 10)}T12:00:00Z`);
const df = (opts: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat('pt-PT', { timeZone: 'UTC', ...opts });
const fDia = df({ day: 'numeric', month: 'long' });
const fDiaAno = df({ day: 'numeric', month: 'long', year: 'numeric' });
const fSemana = df({ weekday: 'long', day: 'numeric', month: 'long' });
const fCurto = df({ day: 'numeric', month: 'short' });
const fMes = df({ month: 'long', year: 'numeric' });
const fMesCurto = df({ month: 'short' });
const fMesNome = df({ month: 'long' });
const fHora = new Intl.DateTimeFormat('pt-PT', { hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Lisbon' });
const fDiaHora = new Intl.DateTimeFormat('pt-PT', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Lisbon' });

/** «3 de dezembro» */
export const dia = (iso: Iso) => fDia.format(day(iso));
/** «3 de dezembro de 2026» */
export const diaAno = (iso: Iso) => fDiaAno.format(day(iso));
/** «quinta-feira, 3 de dezembro» */
export const diaSemana = (iso: Iso) => fSemana.format(day(iso));
/** «3/12», for dense axes */
export const diaCurto = (iso: Iso) => fCurto.format(day(iso)).replace('.', '');
/** «novembro de 2026» */
export const mes = (iso: Iso) => fMes.format(day(iso));
/** «nov», for axes */
export const mesCurto = (iso: Iso) => fMesCurto.format(day(iso)).replace('.', '');
/** «novembro» */
export const mesNome = (iso: Iso) => fMesNome.format(day(iso));
/** «12:06», Lisbon time */
export const hora = (ts: string) => fHora.format(new Date(ts));
/** «4/12, 12:06», Lisbon time */
export const diaHora = (ts: string) => fDiaHora.format(new Date(ts));

/** Calendar arithmetic on ISO days. */
export const addDays = (iso: Iso, n: number) => {
  const d = day(iso);
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
};
export const daysBetween = (a: Iso, b: Iso) => Math.round((day(b).getTime() - day(a).getTime()) / 86_400_000);

/** A numeric fact, or null if REN has not published it. */
export const factNum = (f: Record<string, unknown>, k: string) => (typeof f[k] === 'number' ? (f[k] as number) : null);
export const factStr = (f: Record<string, unknown>, k: string) => (typeof f[k] === 'string' ? (f[k] as string) : '');
