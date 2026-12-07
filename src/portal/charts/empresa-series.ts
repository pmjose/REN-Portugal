import { C } from './scale';

// The colours of Finanças and Internacional: the two periods compared (the earlier one in grey), the group's indicators,
// and the steps of a bridge (a rise, a fall, a total).
export const PERIOD = { anterior: C.anterior, atual: C.hidrica };
export const INDICATOR = { ebitda: C.hidrica, resultado: C.prev, recorrente: C.eolica, divida: '#1F2C5C', liquidez: C.prev, dividendos: C.prev, valor: C.hidrica };
export const STEP = { sobe: C.hidrica, desce: C.gas, total: '#1F2C5C' };

// Sustentabilidade and Pessoas e segurança: the three emission scopes, the gas companies' methane, a base year beside 2025
// and its target, and the three groups of REN's safety indices.
export const SCOPE = { ambito1: C.gas, ambito2: C.hidrica, ambito3: C.eolica };
export const COMPANY: Record<string, string> = { 'REN Portgás': C.gas, 'REN Gasodutos': C.hidrica, 'REN Armazenagem': C.importacao, 'REN Atlântico': C.eolica };
export const TARGET = { base: C.anterior, atual: C.hidrica, meta: C.prev };
export const SAFETY: Record<string, string> = { 'Colaboradores REN': C.hidrica, 'Prestadores de serviços': C.gas, 'Global REN': '#1F2C5C' };
