// The gas series the charts and their legends share: consumption segments, network flows and supply origins.
import type { Gas } from '../data/types';
import { C } from './scale';

export const GAS_SEGMENTS = [
  { k: 'distribuicao', label: 'Distribuição (GRMS)', color: C.distribuicao },
  { k: 'ap', label: 'Clientes em alta pressão', color: C.ap },
  { k: 'uag', label: 'UAG (por camião)', color: C.uag },
  { k: 'eletrico', label: 'Produção de eletricidade', color: C.eletrico },
] as const;

export const GAS_FLOWS = [
  { k: 'e_sines', label: 'Entrada: terminal de Sines', color: C.sines, sign: 1 },
  { k: 'e_espanha', label: 'Entrada: Espanha', color: C.espanha, sign: 1 },
  { k: 'e_carrico', label: 'Entrada: extração do Carriço', color: C.carrico, sign: 1 },
  { k: 's_grms', label: 'Saída: distribuição e clientes', color: C.grms, sign: -1 },
  { k: 's_espanha', label: 'Saída: Espanha', color: C.espanha, sign: -1 },
  { k: 's_carrico', label: 'Saída: injeção no Carriço', color: C.carrico, sign: -1 },
] as const;

const gwhOf = (data: Gas['origem'], name: string) => data.filter(o => o.origem === name).reduce((s, o) => s + o.gwh, 0);
/** The origins in the data, the largest over the whole period first. */
export const originNames = (data: Gas['origem']) => [...new Set(data.map(o => o.origem))].sort((a, b) => gwhOf(data, b) - gwhOf(data, a));
