import type { InvSegment } from '../data/types';
import { C } from './scale';

// The segments of the REN Group as REN reports its investment, and APA's decisions, with the colours the charts and
// their legends share.
export const SEGMENTS: { key: InvSegment; label: string; color: string }[] = [
  { key: 'ELETRICIDADE', label: 'Eletricidade', color: C.hidrica },
  { key: 'GAS_TRANSPORTE', label: 'Transporte de gás', color: C.gas },
  { key: 'GAS_DISTRIBUICAO', label: 'Distribuição de gás', color: C.carrico },
  { key: 'INTERNACIONAL', label: 'Internacional', color: C.prev },
  { key: 'OUTROS', label: 'Outros', color: C.media },
];

export const DECISIONS: { key: string; label: string; color: string }[] = [
  { key: 'Favorável condicionado', label: 'Favorável condicionado', color: C.prev },
  { key: 'Favorável', label: 'Favorável', color: C.atual },
  { key: 'Desconformidade do EIA', label: 'Desconformidade do estudo', color: C.es },
  { key: 'Desfavorável', label: 'Desfavorável', color: C.alerta },
  { key: 'Encerrado', label: 'Encerrado', color: C.media },
];

// What drives each complementary project of the PDIRT, as its sheet names it.
export const DRIVER_COLOUR: Record<string, string> = {
  'Desenvolvimento do aproveitamento do potencial de energia renovável': C.prev,
  'Ligação a polos de consumo': C.hidrica,
  Sustentabilidade: C.carrico,
};
