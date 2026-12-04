// The shape of public/data/visao-geral.json and cowork.json, as written by scripts/export.mjs from Snowflake.
// Values that REN has not published are null: a gap on a chart, never a zero.

export type Iso = string;
type N = number | null;

export type Brief = { titulo: string; pontos: string[]; a_acompanhar: string };
export type Briefing = { texto: Brief; fontes: string[]; modelo: string; gerado_em: string };
export type Facts = Record<string, number | string | boolean | null>;

export type MixPoint = {
  t: string; hidrica: N; eolica: N; solar: N; biomassa: N; gas: N; outra: N; baterias: N;
  importacao: N; exportacao: N; bombagem: N; carga_baterias: N; consumo: N; consumo_armazenamento: N;
};
export type PricePoint = { t: string; pt: N; es: N };
export type ForecastPoint = { d: Iso; real: N; backtest: N; prev: N; min: N; max: N; temp: 'obs' | 'fc' | 'normal' | null; feriado: string | null };
export type GasPoint = { d: Iso; gnl_pct: N; gnl_gwh: N; descarga: N; cobertura: N; carrico_pct: N; consumo: N; eletrico: N; convencional: N; exportacao: N };
export type GasForecastPoint = { d: Iso; real: N; prev: N; min: N; max: N };

export type MonthDay = {
  d: Iso; hidrica: N; eolica: N; solar: N; biomassa: N; gas: N; outra: N; saldo: N; consumo: N; renovavel_pct: N;
  pt: N; es: N; separacao_pct: N; gas_eletrico: N; gas_convencional: N;
};
export type SourceCompare = { fonte: string; atual: N; anterior: N };
export type Check = { nome: string; publicado: number; calculado: number; ok: boolean };

export type YearMonth = {
  m: Iso; consumo: N; consumo_ano_anterior: N; var_pct: N; var_corrigida_pct: N; renovavel_pct: N;
  hidrica: N; eolica: N; solar: N; biomassa: N; gas: N; saldo: N; abastecimento: N;
};
export type Projection = {
  publicado_gwh: number; dezembro_real_gwh: number; dezembro_real_dias: number; dezembro_previsto_gwh: number; dezembro_previsto_dias: number;
  total_gwh: number; total_min_gwh: number; total_max_gwh: number; ano_anterior_gwh: number; var_pct: number;
};
export type CapacityMonth = { m: Iso; solar: N; eolica: N; hidrica: N; gas: N; biomassa: N; bombagem: N; total: N };

export type Model = {
  modelo: string; finalidade: string; algoritmo: string; dias_treino: number; treino_desde: Iso; treino_ate: Iso;
  variaveis: string; mape_pct: N; cobertura_pct: N; treinado_em: string;
};
export type Autonomy = 'automático' | 'aprovação' | 'aconselhamento';
export type Agent = {
  id: string; nome: string; dominio: string; autonomia: Autonomy; guarda: string; sistema: string;
  verificacoes: string[]; fontes: string[]; avaliado_em: string;
};
export type TraceStep = { fase: 'Observar' | 'Raciocinar' | 'Decidir' | 'Agir' | 'Verificar'; texto: string; ferramenta: string };
export type Severity = 'alta' | 'média' | 'baixa';
export type Alert = {
  id: string; regra: string; agente: string; agente_nome: string; severidade: Severity; aberto: boolean;
  aberto_em: Iso; encerrado_em: Iso | null; inicio: Iso; fim: Iso; dias: number;
  titulo: string; resumo: string; porque: string | null; acao: string; autonomia: Autonomy; sistema: string; verificacao: string;
  evidencia: Record<string, unknown>; fontes: string[]; traco: TraceStep[];
};

export type Doc = {
  meta: {
    gerado_em: string; dia: Iso; dia_precos: Iso; mes: Iso; ano: number; modelos_treinados_em: string;
    base_de_dados: string; armazem: string; agente: string; vista_semantica: string; dias_de_historico: number; historico_desde: Iso;
  };
  hoje: { factos: Facts; briefing: Briefing; mix: MixPoint[]; precos: PricePoint[]; previsao: ForecastPoint[]; gas: GasPoint[]; previsao_gas: GasForecastPoint[] };
  mes: { factos: Facts; briefing: Briefing; dias: MonthDay[]; fontes: SourceCompare[]; origem_gas: { origem: string; pct: number }[]; verificacao: Check[] };
  ano: { factos: Facts; briefing: Briefing; meses: YearMonth[]; dezembro_ano_anterior: N; projecao: Projection; potencia: CapacityMonth[] };
  modelos: Model[];
  importancia: { variavel: string; peso: number }[];
  agentes: Agent[];
  alertas: Alert[];
};

export type AgentStep = { kind: 'plan' | 'tool' | 'sql'; tool?: string; rows?: number | null };
export type AgentTable = { title: string; cols: string[]; rows: (string | null)[][] };
export type CoworkAnswer = {
  id: string; chart: string | null; question: string; answeredAt: string; status: string | null;
  text: string; sql: string[]; tables: AgentTable[]; steps: AgentStep[]; suggestions: string[];
};
export type Cowork = { agent: string; semanticView: string; warehouse: string; dia: Iso; routes: Record<string, CoworkAnswer[]> };
