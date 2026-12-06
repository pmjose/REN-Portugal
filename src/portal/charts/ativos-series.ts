import { C } from './scale';

// The transformers' primary voltage, the three gas infrastructures and the species planted, with the colours the charts
// and their legends share.
export const VOLTAGES: { key: string; label: string; color: string }[] = [
  { key: '400', label: '400 kV', color: C.hidrica },
  { key: '220', label: '220 kV', color: C.eolica },
  { key: '150', label: '150 kV', color: C.carrico },
  { key: 'outra', label: 'Outra (instalação de utilizador)', color: C.media },
];

export const INFRAS: { key: 'RNTG' | 'TGNL' | 'AS'; label: string; color: string }[] = [
  { key: 'RNTG', label: 'Rede de transporte', color: C.gas },
  { key: 'TGNL', label: 'Terminal de GNL', color: C.gnl },
  { key: 'AS', label: 'Armazenamento', color: C.carrico },
];

export const SPECIES_COLOUR: Record<string, string> = {
  Medronheiro: C.alerta,
  'Sobreiro e azinheira': C.prev,
  'Pinheiro-manso': C.hidrica,
  'Carvalhos e outras folhosas autóctones': C.es,
  'Espécies agrícolas para produção de fruto': C.solar,
};
