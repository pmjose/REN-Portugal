import { C } from '../../charts/scale';
import type { GarantiasOrigem } from '../../data/types';

type Edicao = GarantiasOrigem['edicao'];

/** The three years on the Garantias de Origem pages: the two before the edition's year and the edition's year itself, which
 *  runs to the last month the EEGO's statistics cover. */
export const goYears = (e: Edicao) => [
  { key: `y${e.ano - 2}`, ano: e.ano - 2, label: String(e.ano - 2), color: C.anterior },
  { key: `y${e.ano - 1}`, ano: e.ano - 1, label: String(e.ano - 1), color: C.hidrica },
  { key: `y${e.ano}`, ano: e.ano, label: e.mes === 12 ? String(e.ano) : `${e.ano}, até ${e.mes_nome}`, color: C.atual },
];
/** The edition's year as a scope: the whole year, or January to the last month covered. */
export const goCurrent = (e: Edicao) => (e.mes === 12 ? String(e.ano) : `Janeiro a ${e.mes_nome} de ${e.ano}`);
/** A flow of one year, in GO. */
export const goFlow = (d: GarantiasOrigem, fluxo: string, ano: number) => d.fluxos.find(x => x.fluxo === fluxo && x.ano === ano)?.go;
/** Millions of GO for the charts: the exact counts are in the indicators and the workbook. */
export const mgo = (x: number | undefined) => (x == null ? null : x / 1e6);
