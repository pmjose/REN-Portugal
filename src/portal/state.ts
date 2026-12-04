import { createContext, useContext } from 'react';
import type { Alert } from './data/types';

// ---------- CoWork panel: open state and the question a chart or brief asked it to answer ----------
export type CoworkRequest = { key: string; nonce: number; at: number };
export type CoworkCtx = {
  open: boolean;
  request: CoworkRequest | null;
  show: () => void;
  close: () => void;
  /** Opens the panel on a question: a question id («cockpit/hoje#2») or a chart key («precos») of the current page. */
  ask: (key: string) => void;
};
export const CoworkContext = createContext<CoworkCtx>({ open: false, request: null, show: () => {}, close: () => {}, ask: () => {} });
export const useCowork = () => useContext(CoworkContext);

// ---------- Decisions on alerts: kept for this page load only, so a demo is never left half-resolved ----------
export type DecisionKind = 'aprovada' | 'rejeitada' | 'vista' | 'dispensada';
export type Decision = { kind: DecisionKind; at: number };
export type DecisionsCtx = {
  decisions: Record<string, Decision>;
  decide: (alertId: string, kind: DecisionKind) => void;
  undo: (alertId: string) => void;
};
export const DecisionsContext = createContext<DecisionsCtx>({ decisions: {}, decide: () => {}, undo: () => {} });
export const useDecisions = () => useContext(DecisionsContext);

/** Open alerts still waiting for a decision in this session. */
export function useOpenAlerts(alerts: Alert[]) {
  const { decisions } = useDecisions();
  return alerts.filter(a => a.aberto && !decisions[a.id]);
}
