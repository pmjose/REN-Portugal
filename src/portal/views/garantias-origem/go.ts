import { C } from '../../charts/scale';

// The years on the Garantias de Origem pages; 2026 runs to the end of November, the latest edition of the EEGO's statistics.
export const GO_YEARS = [
  { key: 'y2024', ano: 2024, label: '2024', color: C.anterior },
  { key: 'y2025', ano: 2025, label: '2025', color: C.hidrica },
  { key: 'y2026', ano: 2026, label: '2026, até novembro', color: C.atual },
];
/** Millions of GO for the charts: the exact counts are in the indicators and the workbook. */
export const mgo = (x: number | undefined) => (x == null ? null : x / 1e6);
