import { useSyncExternalStore } from 'react';
import type { Cowork, Doc } from './types';

// One fetch per file per page load, shared by every component that needs it. Components read a snapshot and show
// their placeholder until it is ready, so the shell never waits for data.
export type Loaded<T> = { status: 'loading' } | { status: 'ready'; data: T } | { status: 'error'; error: string };

function createStore<T>(url: string) {
  let state: Loaded<T> = { status: 'loading' };
  let started = false;
  const listeners = new Set<() => void>();
  const set = (s: Loaded<T>) => {
    state = s;
    listeners.forEach(l => l());
  };
  const load = () => {
    if (started) return;
    started = true;
    fetch(url, { signal: AbortSignal.timeout(20_000), cache: 'no-cache' })
      .then(r => {
        if (!r.ok) throw new Error(`${url}: ${r.status}`);
        return r.json() as Promise<T>;
      })
      .then(data => set({ status: 'ready', data }))
      .catch(e => {
        started = false;
        set({ status: 'error', error: String(e instanceof Error ? e.message : e) });
      });
  };
  return {
    subscribe(l: () => void) {
      listeners.add(l);
      load();
      return () => { listeners.delete(l); };
    },
    get: () => state,
  };
}

export const docStore = createStore<Doc>('data/visao-geral.json');
export const coworkStore = createStore<Cowork>('data/cowork.json');

export const useDoc = () => useSyncExternalStore(docStore.subscribe, docStore.get, docStore.get);
export const useCoworkData = () => useSyncExternalStore(coworkStore.subscribe, coworkStore.get, coworkStore.get);
