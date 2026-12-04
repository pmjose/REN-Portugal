import { useCallback, useMemo, useState, type ReactNode } from 'react';
import { CoworkContext, DecisionsContext, type CoworkRequest, type Decision, type DecisionKind } from './state';

/** The CoWork panel and the alert decisions, shared by the shell, the views and the sidebar badge. */
export default function PortalProviders({ children }: { children: ReactNode }) {
  const [open, setOpen] = useState(false);
  const [request, setRequest] = useState<CoworkRequest | null>(null);
  const show = useCallback(() => setOpen(true), []);
  const close = useCallback(() => setOpen(false), []);
  const ask = useCallback((key: string) => {
    const at = Date.now();
    setRequest(r => ({ key, nonce: (r?.nonce ?? 0) + 1, at }));
    setOpen(true);
  }, []);
  const cowork = useMemo(() => ({ open, request, show, close, ask }), [open, request, show, close, ask]);

  const [decisions, setDecisions] = useState<Record<string, Decision>>({});
  const decide = useCallback((id: string, kind: DecisionKind) => setDecisions(d => ({ ...d, [id]: { kind, at: Date.now() } })), []);
  const undo = useCallback((id: string) => setDecisions(d => {
    const next = { ...d };
    delete next[id];
    return next;
  }), []);
  const dec = useMemo(() => ({ decisions, decide, undo }), [decisions, decide, undo]);

  return (
    <CoworkContext.Provider value={cowork}>
      <DecisionsContext.Provider value={dec}>{children}</DecisionsContext.Provider>
    </CoworkContext.Provider>
  );
}
