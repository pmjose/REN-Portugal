import { C } from './scale';

// The colours of Finanças and Internacional: the two periods compared (the earlier one in grey), the group's indicators,
// and the steps of a bridge (a rise, a fall, a total).
export const PERIOD = { anterior: C.anterior, atual: C.hidrica };
export const INDICATOR = { ebitda: C.hidrica, resultado: C.prev, recorrente: C.eolica, divida: '#1F2C5C', liquidez: C.prev, dividendos: C.prev, valor: C.hidrica };
export const STEP = { sobe: C.hidrica, desce: C.gas, total: '#1F2C5C' };
