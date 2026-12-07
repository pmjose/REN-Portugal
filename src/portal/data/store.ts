import { useSyncExternalStore } from 'react';
import type { Armazenamento, Ativos, Compras, Cowork, Distribuicao, Doc, Financas, GarantiasOrigem, Gas, GasMap, GasesRenovaveis, Gnl, Internacional, Investimento, Mercado, Operacao, Pessoas, PortgasMap, Rede, Regulacao, RntMap, Sustentabilidade, Telecom, Territorio, TerritorioMap } from './types';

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
const operacaoStore = createStore<Operacao>('data/operacao.json');
const mercadoStore = createStore<Mercado>('data/mercado.json');
const redeStore = createStore<Rede>('data/rede.json');
const rntMapStore = createStore<RntMap>('data/rnt-mapa.json');
const gasStore = createStore<Gas>('data/gas.json');
const gasMapStore = createStore<GasMap>('data/gas-mapa.json');
const gnlStore = createStore<Gnl>('data/gnl.json');
const armStore = createStore<Armazenamento>('data/armazenamento.json');
const portgasMapStore = createStore<PortgasMap>('data/portgas-mapa.json');
const distStore = createStore<Distribuicao>('data/distribuicao.json');
const renovStore = createStore<GasesRenovaveis>('data/gases-renovaveis.json');
const invStore = createStore<Investimento>('data/investimento.json');
const atvStore = createStore<Ativos>('data/ativos.json');
const terStore = createStore<Territorio>('data/territorio.json');
const finStore = createStore<Financas>('data/financas.json');
const intStore = createStore<Internacional>('data/internacional.json');
const susStore = createStore<Sustentabilidade>('data/sustentabilidade.json');
const pesStore = createStore<Pessoas>('data/pessoas.json');
const telStore = createStore<Telecom>('data/telecom.json');
const comStore = createStore<Compras>('data/compras.json');
const regStore = createStore<Regulacao>('data/regulacao.json');
const goStore = createStore<GarantiasOrigem>('data/garantias-origem.json');
const terMapStore = createStore<TerritorioMap>('data/territorio-mapa.json');

export const useDoc = () => useSyncExternalStore(docStore.subscribe, docStore.get, docStore.get);
export const useCoworkData = () => useSyncExternalStore(coworkStore.subscribe, coworkStore.get, coworkStore.get);
export const useOperacao = () => useSyncExternalStore(operacaoStore.subscribe, operacaoStore.get, operacaoStore.get);
export const useMercado = () => useSyncExternalStore(mercadoStore.subscribe, mercadoStore.get, mercadoStore.get);
export const useRede = () => useSyncExternalStore(redeStore.subscribe, redeStore.get, redeStore.get);
export const useRntMap = () => useSyncExternalStore(rntMapStore.subscribe, rntMapStore.get, rntMapStore.get);
export const useGas = () => useSyncExternalStore(gasStore.subscribe, gasStore.get, gasStore.get);
export const useGasMap = () => useSyncExternalStore(gasMapStore.subscribe, gasMapStore.get, gasMapStore.get);
export const useGnl = () => useSyncExternalStore(gnlStore.subscribe, gnlStore.get, gnlStore.get);
export const useArmazenamento = () => useSyncExternalStore(armStore.subscribe, armStore.get, armStore.get);
export const usePortgasMap = () => useSyncExternalStore(portgasMapStore.subscribe, portgasMapStore.get, portgasMapStore.get);
export const useDistribuicao = () => useSyncExternalStore(distStore.subscribe, distStore.get, distStore.get);
export const useGasesRenovaveis = () => useSyncExternalStore(renovStore.subscribe, renovStore.get, renovStore.get);
export const useInvestimento = () => useSyncExternalStore(invStore.subscribe, invStore.get, invStore.get);
export const useAtivos = () => useSyncExternalStore(atvStore.subscribe, atvStore.get, atvStore.get);
export const useTerritorio = () => useSyncExternalStore(terStore.subscribe, terStore.get, terStore.get);
export const useFinancas = () => useSyncExternalStore(finStore.subscribe, finStore.get, finStore.get);
export const useInternacional = () => useSyncExternalStore(intStore.subscribe, intStore.get, intStore.get);
export const useSustentabilidade = () => useSyncExternalStore(susStore.subscribe, susStore.get, susStore.get);
export const usePessoas = () => useSyncExternalStore(pesStore.subscribe, pesStore.get, pesStore.get);
export const useTelecom = () => useSyncExternalStore(telStore.subscribe, telStore.get, telStore.get);
export const useCompras = () => useSyncExternalStore(comStore.subscribe, comStore.get, comStore.get);
export const useRegulacao = () => useSyncExternalStore(regStore.subscribe, regStore.get, regStore.get);
export const useGarantiasOrigem = () => useSyncExternalStore(goStore.subscribe, goStore.get, goStore.get);
export const useTerritorioMap = () => useSyncExternalStore(terMapStore.subscribe, terMapStore.get, terMapStore.get);
