import { lazy, type ComponentType, type LazyExoticComponent } from 'react';

// Views with real content, by «area/tab». Each is its own chunk, so the shell and the charts load separately.
const VIEWS: Record<string, LazyExoticComponent<ComponentType>> = {
  'cockpit/hoje': lazy(() => import('./cockpit/Hoje')),
  'cockpit/mes': lazy(() => import('./cockpit/Mes')),
  'cockpit/ano': lazy(() => import('./cockpit/Ano')),
  'alertas/abertos': lazy(() => import('./alertas/EmAberto')),
  'alertas/historico': lazy(() => import('./alertas/Historico')),
  'operacao-eletrica/balanco-diario': lazy(() => import('./operacao/BalancoDiario')),
  'operacao-eletrica/balanco-mensal': lazy(() => import('./operacao/BalancoMensal')),
  'operacao-eletrica/consumo': lazy(() => import('./operacao/Consumo')),
  'operacao-eletrica/regimes': lazy(() => import('./operacao/Regimes')),
  'mercado-eletrico/precos': lazy(() => import('./mercado/Precos')),
  'mercado-eletrico/interligacoes': lazy(() => import('./mercado/Interligacoes')),
  'mercado-eletrico/servicos-sistema': lazy(() => import('./mercado/ServicosSistema')),
  'rede-transporte/ativos': lazy(() => import('./rede/Ativos')),
  'rede-transporte/qualidade': lazy(() => import('./rede/Qualidade')),
  'rede-transporte/incidentes': lazy(() => import('./rede/Incidentes')),
  'rede-transporte/capacidade': lazy(() => import('./rede/Capacidade')),
  'sistema-gas/balanco-diario': lazy(() => import('./gas/BalancoDiario')),
  'sistema-gas/balanco-mensal': lazy(() => import('./gas/BalancoMensal')),
  'sistema-gas/consumo': lazy(() => import('./gas/Consumo')),
  'sistema-gas/mercado': lazy(() => import('./gas/Mercado')),
  'terminal-gnl/navios': lazy(() => import('./gnl/Navios')),
  'terminal-gnl/existencias': lazy(() => import('./gnl/Existencias')),
  'terminal-gnl/cisternas': lazy(() => import('./gnl/Cisternas')),
  'armazenamento/existencias': lazy(() => import('./armazenamento/Existencias')),
  'armazenamento/injecao-extracao': lazy(() => import('./armazenamento/InjecaoExtracao')),
  'armazenamento/cavidades': lazy(() => import('./armazenamento/Cavidades')),
  'distribuicao/clientes': lazy(() => import('./distribuicao/Clientes')),
  'distribuicao/rede': lazy(() => import('./distribuicao/Rede')),
  'distribuicao/contadores': lazy(() => import('./distribuicao/Contadores')),
  'distribuicao/emergencia': lazy(() => import('./distribuicao/Emergencia')),
  'gases-renovaveis/hidrogenio': lazy(() => import('./renovaveis/Hidrogenio')),
  'gases-renovaveis/biometano': lazy(() => import('./renovaveis/Biometano')),
  'gases-renovaveis/qualidade': lazy(() => import('./renovaveis/Qualidade')),
  'investimento/realizado': lazy(() => import('./investimento/Realizado')),
  'investimento/pdirt': lazy(() => import('./investimento/Pdirt')),
  'investimento/pdirg': lazy(() => import('./investimento/Pdirg')),
  'investimento/licenciamento': lazy(() => import('./investimento/Licenciamento')),
  'ativos/idade': lazy(() => import('./ativos/Idade')),
  'ativos/falhas': lazy(() => import('./ativos/Falhas')),
  'ativos/vegetacao': lazy(() => import('./ativos/Vegetacao')),
};

export const viewFor = (area: string, tab: string) => VIEWS[`${area}/${tab}`];
export const hasView = (area: string, tab: string) => `${area}/${tab}` in VIEWS;
export const hasAnyView = (area: string) => Object.keys(VIEWS).some(k => k.startsWith(`${area}/`));
