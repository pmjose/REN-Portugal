import { C } from './scale';

// The classified areas, the gust bands of the Kristin map and the network, with the colours the maps, the charts and their
// legends share.
export const AREA_COLOUR: Record<string, string> = { ZEC: C.prev, ZPE: C.eolica, 'Área protegida': C.carrico };

export const GUSTS: { min: number; label: string; color: string }[] = [
  { min: 120, label: '120 km/h ou mais', color: C.alerta },
  { min: 100, label: '100 a 120 km/h', color: C.gas },
  { min: 80, label: '80 a 100 km/h', color: C.solar },
  { min: 0, label: 'Menos de 80 km/h', color: C.prev },
];
export const gustColour = (g: number | null) => GUSTS.find(b => (g ?? 0) >= b.min)?.color ?? C.media;

export const NET = { linha: C.hidrica, gasoduto: C.gas, ardida: C.alerta };
