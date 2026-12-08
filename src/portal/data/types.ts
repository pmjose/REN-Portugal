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
    gerado_em: string; dia: Iso; dia_precos: Iso; dia_gas?: Iso; mes: Iso; ano: number; modelos_treinados_em: string;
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

// ---------- Eletricidade: public/data/operacao.json, mercado.json and rede.json (REN_EXPORT_PAGES) ----------
export type Reading = { titulo: string; pontos: string[] };
export type Page = { factos: Facts; fontes: string[]; leitura: Reading | null; gerado_em: string | null };
export type AreaMeta = {
  gerado_em: string; dia: Iso; dia_gas?: Iso; mes: Iso; ano: number; base_de_dados: string; armazem: string; agente: string; vista_semantica: string; modelos_treinados_em: string;
};
export type AreaCheck = { nome: string; publicado: number; calculado: number; tolerancia: number; ok: boolean; fonte?: string };
export type PublishedSource = { id: string; titulo: string; editor: string; publicado: string; url: string };
export type PublishedFact = { nome: string; valor: N; unidade: string | null; citacao: string | null; url: string };

/** One cell of REN's balance table: energy, peak and when, equivalent day, month (or year) to date and the year before. */
export type BalanceCell = { g: N; p?: N; h?: string | null; q?: string | null; e?: N; a?: N; a1?: N; y?: N; ay?: N };
export type BalanceRow = { tipo: string; rotulo: string; nivel: number; grupo: string; ponta: boolean };

export type Operacao = {
  meta: AreaMeta;
  paginas: Record<'balanco-diario' | 'balanco-mensal' | 'consumo' | 'regimes', Page>;
  linhas: BalanceRow[];
  dias: { d: Iso; l: Record<string, BalanceCell> }[];
  flex: { d: Iso; t: string[]; consumo: N[]; hidrica: N[]; bombagem: N[]; solar: N[]; baterias_injecao: N[]; baterias_carga: N[] }[];
  pontas: { d: Iso; real: N; hora: string | null; backtest: N; prev: N; min: N; max: N }[];
  modelo_ponta: { modelo: string; algoritmo: string; dias_treino: number; treino_desde: Iso; treino_ate: Iso; mape_pct: N; cobertura_pct: N; variaveis: string };
  meses: { m: Iso; l: Record<string, BalanceCell> }[];
  historico: { m: Iso; hidrica: N; eolica: N; solar: N; biomassa: N; gas: N; carvao: N; outra: N; saldo: N; consumo: N; bombagem: N; turbinagem_bombagem: N; baterias_injecao: N; baterias_carga: N }[];
  evolucao: { m: Iso; consumo: N; var_mes: N; var_mes_corrigida: N; var_12m: N; var_12m_corrigida: N }[];
  anual: { ano: number; gwh: number; meses: number }[];
  sensibilidade: { ano: number; gwh_por_grau_dia: N; r2: N; gwh_por_grau_dia_arrefecimento: N; dias: number }[];
  dias_temperatura: { d: Iso; consumo: N; t: N }[];
  perfil: { ano: number; hora: number; consumo: N; solar: N }[];
  potencia: { m: Iso; hidrica: N; eolica: N; solar: N; biomassa: N; gas: N; carvao: N; outra: N; bombagem: N; total: N }[];
  utilizacao: { m: Iso; eolica: N; solar: N; hidrica: N; gas: N; biomassa: N; carvao: N }[];
  recordes: { tipo: string; rotulo: string; mw: number; dia: Iso; hora: string; potencia_mw: N }[];
  verificacao: AreaCheck[];
};

export type Mercado = {
  meta: AreaMeta;
  paginas: Record<'precos' | 'interligacoes' | 'servicos-sistema', Page>;
  precos: {
    m: Iso; pt: N; es: N; vazio: N; fora_vazio: N; ponderado: N; horas_nulo: N; horas_negativo: N; horas_200: N; minimo: N; maximo: N;
    separacao: N; cap_importacao: N; cap_exportacao: N;
  }[];
  perfil_precos: { ano: number; hora: number; pt: N; pct_nulo: N }[];
  precos_drivers: { d: Iso; pt: N; renovavel_pct: N; gas: N }[];
  perfil_trocas: { ano: number; hora: number; importacao: N; exportacao: N; pct_exportador: N }[];
  trocas: { d: Iso; importacao: N; exportacao: N; pct_exportador: N; separacao: N }[];
  linhas: { linha: string; kv: number; zona: string; em_servico: string; url: string }[];
  factos_publicados: PublishedFact[];
  regulacao: {
    produto: string; ano: number; subir_gwh: N; descer_gwh: N; preco_subir: N; preco_descer: N;
    ativacoes_pt_subir_gwh: N; ativacoes_pt_descer_gwh: N; interligacao_subir_gwh: N; interligacao_descer_gwh: N; url: string;
  }[];
  servicos_factos: PublishedFact[];
  plataformas: { plataforma: string; produto: string; ligada_em: Iso | null; terminada_em: Iso | null; estado: string; url: string }[];
  reserva_mfrr: { d: Iso; max: N; min: N; media: N }[];
  reserva_mfrr_dia: { t: string; consumo: N; eolica: N; solar: N }[];
  fontes: PublishedSource[];
  verificacao: AreaCheck[];
};

/** public/data/rnt-mapa.json: projected SVG paths of the 150, 220 and 400 kV lines mapped in OpenStreetMap. */
export type RntMap = {
  w: number; h: number; portugal: string; espanha: string;
  linhas: { kv: 400 | 220 | 150; d: string; tracos: number; km_tracado: number }[];
  subestacoes: { x: number; y: number; kv: number; nome: string | null }[];
  fonte: { nome: string; licenca: string; url: string; obtido_em: Iso; servidor: string };
};

export type Rede = {
  meta: AreaMeta;
  paginas: Record<'ativos' | 'qualidade' | 'incidentes' | 'capacidade', Page>;
  inventario: { ano: number; km: number; km_400: number; km_220: number; km_150: number; mva: number; subestacoes: number; postos: number; url: string }[];
  subestacoes: {
    nome: string; sigla: string; ano: N; concelho: string; tensoes: string; tipo: 'Subestação' | 'Posto de corte';
    paineis: number; transformacao_mva: number; autotransformacao_mva: number; condensadores_mvar: number; reatancias_mvar: number;
  }[];
  linhas: { inicial: string; final: string; condutor: string; km: number; kv: number; mva_inverno: N; mva_verao: N }[];
  qualidade: { ano: number; enf_mwh: number; tie_min: number; saifi: number; saidi_min: number; sari_min: number; maifi: number; tcd_pct: number; url: string }[];
  qualidade_causas: { ano: number; indicador: 'ENF_MWH' | 'TIE_MIN' | 'SAIFI' | 'SAIDI_MIN' | 'MAIFI'; proprias: number; excecionais: number }[];
  disponibilidade: { ano: number; linhas: number; transformadores: number; combinada: number }[];
  qualidade_factos: PublishedFact[];
  incidentes: { ano: number; total: number; origem_mat: number; origem_at: number; externas: number; defeitos_100km: number; url: string }[];
  causas: { ano: number; causa: string; pct: number; n: N; citacao: string; url: string }[];
  apagao: { t: string; fonte: string; evento: string; url: string }[];
  apagao_factos: PublishedFact[];
  capacidade_atribuivel: { ordem: number; descricao: string; mva: number; horizonte: string }[];
  capacidade_comprometida: { instalacao: string; mva: number; upp_upac_mva: number; nota: string | null }[];
  leiloes: { procedimento: string; lote: string; mva: number; url: string }[];
  leiloes_factos: PublishedFact[];
  fontes: PublishedSource[];
  discrepancias: { tema: string; a: string; b: string }[];
  verificacao: AreaCheck[];
};

// ---------- Gás: public/data/gas.json (REN_EXPORT_PAGES, Gestão do sistema de gás) ----------
export type GasDay = {
  d: Iso; consumo: N; eletrico: N; convencional: N; e_sines: N; e_espanha: N; e_carrico: N; s_grms: N; s_espanha: N; s_carrico: N;
  existencias: N; ponta_mw: N; ponta_hora: string | null; acumulado_mes: N; equivalente: N;
};
export type GasMonth = {
  m: Iso; consumo: N; eletrico: N; convencional: N; distribuicao: N; ap: N; uag: N; e_sines: N; e_espanha: N; e_carrico: N;
  s_grms: N; s_espanha: N; s_carrico: N; ponta_mw: N; ponta_dia: Iso | null;
};
/** One line of a monthly table as REN's Data Hub exports it (v1..v6 in the table's own column order). */
export type GasTableLine = { modelo: number; linha: number; grupo: string | null; rotulo: string; v1: N; v2: N; v3: N; v4: N; v5: N; v6: N };

export type Gas = {
  meta: AreaMeta;
  paginas: Record<'balanco-diario' | 'balanco-mensal' | 'consumo' | 'mercado', Page>;
  dias: GasDay[];
  acumulado_mes: { d: Iso; gwh: N; ano_anterior: N }[];
  horas: { d: Iso; t: string[]; total: N[]; eletrico: N[]; distribuicao: N[]; ap: N[]; uag: N[] }[];
  meses: GasMonth[];
  origem: { m: Iso; origem: string; pct: number; gwh: number }[];
  quadro_mensal: GasTableLine[];
  anual: { ano: number; meses: number; consumo: number; eletrico: number; convencional: number; distribuicao: N; ap: N; uag: N }[];
  variacoes: { m: Iso; consumo: N; var_mes: N; var_ano: N; var_12m: N; conv_var_12m: N; elet_var_12m: N }[];
  pontas_anuais: { ano: number; dia_maximo_gwh: number; dia_maximo: Iso; ponta_mw: N; ponta_dia: Iso | null; ponta_hora: string | null }[];
  recordes: { tipo: 'CONSUMO_DIA' | 'ELETRICO_DIA' | 'CONVENCIONAL_DIA' | 'PONTA_HORA'; unidade: string; valor: number; quando: string; desde: Iso }[];
  perfil: { ano: number; hora: string; ordem: number; total: N; eletrico: N; distribuicao: N; ap: N }[];
  sensibilidade: { ano: number; gwh_por_grau_dia: N; gwh_a_16: N; r2: N; dias: number }[];
  dias_temperatura: { d: Iso; convencional: N; t: N }[];
  previsao: { d: Iso; real: N; backtest: N; prev: N; min: N; max: N }[];
  modelo: { modelo: string; algoritmo: string; dias_treino: number; treino_desde: Iso; treino_ate: Iso; mape_pct: N; cobertura_pct: N; variaveis: string } | null;
  mercado_mensal: {
    m: Iso; pt: N; es: N; eletricidade: N; cap_importacao_gwh: N; cap_exportacao_gwh: N; diario_mwh: N; intradiario_mwh: N;
    fim_de_semana_mwh: N; total_mwh: N; dias_negociacao_diaria: N;
  }[];
  mercado_diario: { d: Iso; pt: N; es: N; diario_mwh: N; intradiario: N; intradiario_mwh: N; desequilibrio_compra: N; desequilibrio_venda: N; eletricidade: N }[];
  capacidades: { ponto: string; sentido: 'entry' | 'exit'; gwh_d: number; desde: Iso }[];
  factos_publicados: (PublishedFact & { id: string })[];
  fontes: PublishedSource[];
  discrepancias: { pagina: string; tema: string; a: string; b: string }[];
  verificacao: (AreaCheck & { pagina: string; mes: Iso; dia: Iso })[];
};

/** public/data/gas-mapa.json: REN's gas transmission pipelines as mapped in OpenStreetMap, and the network's entry points. */
export type GasMap = {
  w: number; h: number; portugal: string; espanha: string;
  gasodutos: { d: string; tracos: number; km_tracado: number };
  pontos: { id: 'sines' | 'campo-maior' | 'valenca' | 'carrico'; nome: string; x: number; y: number }[];
  fonte: { nome: string; licenca: string; url: string; obtido_em: Iso; servidor: string };
};

// ---------- Gás: public/data/gnl.json (Terminal de GNL de Sines) and armazenamento.json (Carriço) ----------
type GasAreaCommon = {
  meta: AreaMeta;
  factos_publicados: (PublishedFact & { id: string })[];
  fontes: PublishedSource[];
  discrepancias: { pagina: string; tema: string; a: string; b: string }[];
  verificacao: (AreaCheck & { pagina: string; mes: Iso; dia: Iso })[];
  capacidades: { ponto: string; sentido: 'entry' | 'exit'; gwh_d: number; desde: Iso }[];
};

export type Gnl = GasAreaCommon & {
  paginas: Record<'navios' | 'existencias' | 'cisternas', Page>;
  meses: { m: Iso; navios: N; descarga: N; recargas: N; recarga: N; emissao: N; cisternas: N; cisternas_gwh: N; existencias: N; pct: N }[];
  anual: { ano: number; meses: number; navios: number; descarga: number; recargas: number; emissao: number; cisternas: number; cisternas_gwh: number; gwh_por_navio: N; mwh_por_cisterna: N }[];
  origem: { ano: number; origem: string; gwh: number }[];
  dias: { d: Iso; existencias: N; emissao: N; descarga: N; cisternas: N; entsog: N }[];
  /** One value a day from 1 January of each year (null where REN has no value). */
  existencias_anos: { ano: number; gwh: N[] }[];
  tempos: { ano: number; indicador: string; tempo: string }[];
  infraestrutura: { ano: number; tanques: number; gnl_m3: number; regas_m3n_h: number; navio_max_m3: number; cisternas_m3n_h: number }[];
};

export type Armazenamento = GasAreaCommon & {
  paginas: Record<'existencias' | 'injecao-extracao' | 'cavidades', Page>;
  meses: { m: Iso; injecao: N; extracao: N; existencias: N; pct: N }[];
  anual: { ano: number; meses: number; injecao: number; extracao: number; existencias_fim: N }[];
  dias: { d: Iso; injecao: N; extracao: N; existencias: N; pct: N }[];
  enchimento: { ano: number; gwh: N[] }[];
  novembro: { ano: number; pct: N; gwh: N }[];
  /** The capacity the Data Hub's percentage divides by, recovered from each year's days (our calculation). */
  referencia: { ano: number; gwh: number }[];
  comercial: { ano: number; existencia: number; media_diaria: number; url: string }[];
  cavidades: { cavidade: string; gwh: number; url: string }[];
  infraestrutura: { ano: number; cavidades: number; mm3: number; extracao_mm3n_d: number; injecao_mm3n_d: number }[];
};

// ---------- public/data/portgas-mapa.json: the 29 concelhos of REN Portgás, official boundaries (CAOP 2025, DGT) ----------
export type PortgasMap = {
  w: number; h: number;
  concelhos: { nome: string; distrito: string; dtmn: string; area_ha: number; d: string; x: number; y: number }[];
  fonte: { nome: string; url: string; obtido_em: Iso };
};

// ---------- Gás: public/data/distribuicao.json (REN Portgás) and gases-renovaveis.json, from published documents ----------
type GasDocArea = Omit<GasAreaCommon, 'capacidades'>;

export type Distribuicao = GasDocArea & {
  paginas: Record<'clientes' | 'rede' | 'contadores' | 'emergencia', Page>;
  concelhos: { concelho: string; distrito: string; ano: number; pontos: number; mwh: number; km_bp: N; investimento_keur: N; web_pontos: N; web_mwh: N; web_km: N; url: string }[];
  operadores: { ord: string; pontos: number; pontos_2024: number; km: number; km_2024: number; km_bp: number; km_mp: number }[];
  indicadores: { chave: string; indicador: string; ano: number; valor: number; unidade: string | null; url: string }[];
  /** Totals over the types of interruption: interruptions per 1 000 clients and minutes per client (both add up). */
  continuidade: { ord: string; ano: number; indicador: 'INTERRUPCOES_POR_1000_CLIENTES' | 'MINUTOS_POR_CLIENTE'; valor: number }[];
  ranking: { ord: string; indicador: 'LEITURAS_64_DIAS' | 'EMERGENCIAS_60_MIN'; pct: number; padrao: number | null; cumpre: boolean; url: string }[];
  leituras: { indicador: 'LEITURAS_ORD' | 'LEITURAS_CLIENTES' | 'LEITURAS_64_DIAS'; ano: number; trimestre: number | null; n: number }[];
};

export type GasesRenovaveis = GasDocArea & {
  paginas: Record<'hidrogenio' | 'biometano' | 'qualidade', Page>;
  marcos: { dia: Iso; precisao: 'dia' | 'mes'; tema: 'hidrogenio' | 'biometano'; marco: string; url: string }[];
  renovavel_concelhos: { concelho: string; injecao_mwh: number; consumo_mwh: number; substituicao_pct: number; url: string }[];
  qualidade: { ponto: string; pcs_min: number; pcs_mediana: number; pcs_max: number; wobbe_min: number; wobbe_max: number; densidade_min: number; densidade_max: number;
    agua_max: N; h2s_max: N; enxofre_max: N }[];
  limites: { caracteristica: string; minimo: N; maximo: N; unidade: string | null }[];
  pcs_dias: { d: Iso; sines: N; espanha: N; carrico: N }[];
};

// ---------- Ativos e território: public/data/investimento.json, from published documents and APA's SIAIA ----------
export type InvSegment = 'ELETRICIDADE' | 'GAS_TRANSPORTE' | 'GAS_DISTRIBUICAO' | 'INTERNACIONAL' | 'OUTROS';
export type Investimento = {
  meta: AreaMeta;
  paginas: Record<'realizado' | 'pdirt' | 'pdirg' | 'licenciamento', Page>;
  factos_publicados: (PublishedFact & { id: string })[];
  fontes: PublishedSource[];
  discrepancias: { pagina: string; tema: string; a: string; b: string }[];
  verificacao: (AreaCheck & { pagina: string })[];
  /** Years 2023 to 2025 and January to September of 2025 and 2026 (ord orders them), M€. */
  capex: { periodo: string; ord: number; segmento: InvSegment; capex: number; transferencias: N; url: string }[];
  /** The complementary projects of the PDIRT proposal, M€ at direct external costs (max: a range). */
  pdirt_complementares: { codigo: string; projeto: string; indutor: string; min: number; max: N; url: string }[];
  marcos: { dia: Iso; precisao: 'dia' | 'mes'; plano: 'PDIRT' | 'PDIRG'; marco: string; url: string }[];
  aia: { n: number; projeto: string; proponente: string; concelhos: string; tipo: string; kv: N; cp_inicio: Iso | null; cp_fim: Iso | null;
    decisao: string | null; data: Iso | null; url: string }[];
};

export type Ativos = {
  meta: AreaMeta;
  paginas: Record<'idade' | 'falhas' | 'vegetacao', Page>;
  factos_publicados: (PublishedFact & { id: string })[];
  fontes: PublishedSource[];
  discrepancias: { pagina: string; tema: string; a: string; b: string }[];
  verificacao: (AreaCheck & { pagina: string })[];
  /** The RNT's power transformers (Caracterização da RNT, Anexo D): years of entry into service and of manufacture. */
  transformadores: { sigla: string; subestacao: string; unidade: string; tensoes: string; mva: number; servico: number; fabrico: number; url: string }[];
  /** The RNT's substations (not the switching posts) with the year each entered service. */
  subestacoes: { sigla: string; nome: string; ano: number }[];
  /** Quadro B of the 2025 quality-of-service report: each indicator in 2025 and 2024, with the published change (%). */
  fiabilidade: { ord: number; equipamento: string; indicador: string; unidade: string; v2025: number; v2024: number; variacao: N; url: string }[];
  /** ERSE's Quadro 3-6: each quarter of 2025. */
  trimestres: { t: number; circuitos: number; horas_circuitos: number; tdcl: number; transformadores: number; horas_transformadores: number; tdtp: number; url: string }[];
  /** The PDIRG proposal's end-of-life programmes, thousand euros a year. */
  programas: { programa: string; classe: string; instalacao: 'RNTG' | 'TGNL' | 'AS'; criterio: string; keur_ano: number; estado: string; url: string }[];
  intervencoes: { quadro: number; intervencao: string; instalacao: 'RNTG' | 'TGNL' | 'AS'; estado: string; capex: number; url: string }[];
  especies: { ano: number; ord: number; especie: string; pct: number; citacao: string; url: string }[];
};

export type Territorio = {
  meta: AreaMeta;
  paginas: Record<'areas-protegidas' | 'incendios' | 'clima', Page>;
  factos_publicados: (PublishedFact & { id: string })[];
  fontes: PublishedSource[];
  discrepancias: { pagina: string; tema: string; a: string; b: string }[];
  verificacao: (AreaCheck & { pagina: string })[];
  /** Our km of OpenStreetMap lines and pipelines in DGT's classified areas (Qualquer: each stretch once; Total: all mapped). */
  km_classificadas: { rede: 'linha' | 'gasoduto'; classe: 'ZEC' | 'ZPE' | 'Área protegida' | 'Qualquer' | 'Total'; km: number }[];
  km_por_area: { classe: string; area: string; km_linhas: number; km_gasodutos: number }[];
  /** ICNF's burnt areas of each year and our km of network inside them. */
  ardidas: { ano: number; areas: number; ha: number; km_linhas: number; km_gasodutos: number }[];
  faixas: { rede: 'linha' | 'gasoduto'; km: number; largura_m: number; ha: number }[];
  clima_anos: { ano: number; dias: number; dias_rajada_100: number; rajada_max: number; dia_rajada_max: Iso; subestacao_rajada_max: string;
    dias_40c: number; tmax_max: number; dia_tmax: Iso; subestacao_tmax: string }[];
  /** Open-Meteo's maximum gust at each substation on 27 and 28 January 2026, km/h. */
  kristin: { nome: string; lat: number; lon: number; r27: N; r28: N }[];
  cegonhas: { ano: number; ninhos: number; taxa: number; plataformas: number; dissuasores: number; transferidos: number; url: string }[];
};

export type TerritorioMap = {
  w: number; h: number;
  areas: { classe: 'ZEC' | 'ZPE' | 'Área protegida'; d: string; n: number; aneis: number }[];
  ardidas: { ano: number; d: string; n: number; aneis: number }[];
  gasodutos: string; n_gasodutos: number;
  proj: { k: number; x: number; y: number };
  fontes: { nome: string; licenca: string; url: string }[]; obtido_em: Iso;
};

// ---------- Empresa · Finanças and Negócios · Internacional: public/data/financas.json and internacional.json, from REN's
// Relatórios Integrados and the 9M26 results report ----------
type ReportArea = {
  meta: AreaMeta;
  factos_publicados: (PublishedFact & { id: string })[];
  fontes: PublishedSource[];
  discrepancias: { pagina: string; tema: string; a: string; b: string }[];
  verificacao: (AreaCheck & { pagina: string })[];
};
/** A line of a bridge: the first and the last are totals, the others the changes between them, M€. */
export type BridgeStep = { ord: number; parcela: string; meur: number; tipo: 'total' | 'variacao'; url: string };
export type Financas = ReportArea & {
  paginas: Record<'resultados' | 'base-ativos' | 'divida', Page>;
  /** 2023 to 2025 as the Relatório Integrado 2025 restates them, M€ (cost of debt in %). */
  anos: { ano: number; ebitda: number; resultado_liquido: number; resultado_recorrente: number; resultado_financeiro: number; rab_medio: number;
    divida_liquida: number; custo_divida: number; url: string }[];
  nove_meses: { periodo: '9M2025' | '9M2026'; ebitda: number; resultado_liquido: number; resultado_financeiro: number; rab_medio: number; divida_liquida: number;
    custo_divida: number; url: string }[];
  ponte_resultado: BridgeStep[];
  /** The three domestic businesses from January to September: EBITDA and average RAB in M€, base return on the RAB in %. */
  negocios: { negocio: string; ebitda_9m25: number; ebitda_9m26: number; rab_9m25: number; rab_9m26: number; ror_9m25: number; ror_9m26: number; url: string }[];
  /** The domestic EBITDA table of 2025 and 2024, M€, costs negative (nivel 2: the parts of the proveitos de ativos). */
  domestico: { ord: number; rubrica: string; nivel: 1 | 2; v2025: number; v2024: number; url: string }[];
  ponte_divida: BridgeStep[];
  /** Adjusted gross debt by year of maturity and the liquidity of the commercial paper and loans by year, M€. */
  maturidades: { ano: string; divida: number; liquidez: number; url: string }[];
  custo_divida: { ano: string; pct: number; url: string }[];
  notacoes: { agencia: string; notacao: string; perspetiva: string; desde: string; url: string }[];
};
export type Internacional = ReportArea & {
  paginas: Record<'transemel' | 'electrogas' | 'cahora-bassa', Page>;
  aquisicoes: { dia: Iso; precisao: 'dia' | 'mes'; empresa: string; ativo: string; meur: number; url: string }[];
  /** The international EBITDA of 2025 and 2024 line by line, M€, costs negative. */
  ebitda: { ord: number; rubrica: string; v2025: number; v2024: number; url: string }[];
  chile_9m: { empresa: string; indicador: 'Receitas' | 'EBITDA'; v9m25: number; v9m26: number; url: string }[];
  acionistas: { empresa: 'Electrogas' | 'HCB'; acionista: string; pct: number; url: string }[];
  /** Electrogas and HCB by year: values in thousands of euros, HCB's production in GWh. */
  series: { empresa: 'Electrogas' | 'HCB'; indicador: string; ano: number; valor: number; unidade: string; url: string }[];
  concessoes: { nome: string; tipo: string; url: string }[];
};
export type Sustentabilidade = ReportArea & {
  paginas: Record<'emissoes' | 'metano' | 'energia-agua' | 'indicadores', Page>;
  /** Emissions by scope, tCO2eq; scope 2 market-based, with and without Guarantees of Origin. */
  emissoes: { ano: number; ambito1: number; ambito2: number; ambito2_sem_go: number; garantias_origem: N; ambitos12: number; ambito3: number; total: number; url: string }[];
  /** The 2030 targets as the report's table gives them (tCO2eq), with 2025 against the base year (%). */
  metas: { ord: number; compromisso: string; reducao_pct: number; ano_base: number; base: number; meta: number; valor_2025: number; status_pct: number; ano_meta: number; url: string }[];
  /** The commitments table, as printed (text). */
  compromissos: { ord: number; compromisso: string; ano_base: string | null; ano_meta: string | null; em_2025: string; desempenho: string; url: string }[];
  metano: { empresa: string; ano: number; tco2: number; url: string }[];
  sf6: { ano: number; tco2: number; massa_ton: number; taxa_fuga_pct: number; url: string }[];
  /** MWh: the total and the losses in the electricity network (2023 on), and the consumption without both (2021 on). */
  energia: { ano: number; total_mwh: N; perdas_mwh: N; sem_perdas_mwh: number; renovavel_pct: N; url: string }[];
  agua: { ano: number; consumo_m3: number; url: string }[];
  taxonomia: { periodo: '2024' | '2025' | '9M2025' | '9M2026'; kpi: string; alinhado_pct: number; url: string }[];
  notacoes: { entidade: string; notacao: string; nota: string | null; url: string }[];
};
export type Pessoas = ReportArea & {
  paginas: Record<'colaboradores' | 'formacao' | 'seguranca', Page>;
  /** One value per indicator and year (2023 to 2025): headcount, age, turnover, absenteeism, training. */
  series: { indicador: string; ano: number; valor: number; unidade: string; url: string }[];
  formacao_areas: { ord: number; area: string; ano: number; horas: number; pct_participantes: number; url: string }[];
  /** Accidents (frequency) and lost days (severity) per million hours worked, as REN's charts give them. */
  seguranca: { grupo: string; ano: number; indice_frequencia: number; indice_gravidade: number; url: string }[];
  acidentes: { grupo: string; homens: number; mulheres: number; horas_homens: number; horas_mulheres: number; mortais: number; nao_mortais: number; dias_perdidos: number; url: string }[];
};
export type Telecom = ReportArea & {
  paginas: Record<'rede', Page>;
  receitas: { mercado: string; pct: number; url: string }[];
  /** The changes in 2025 against 2024 that REN gives for the turnover and each service line, %. */
  variacoes: { servico: string; var_pct: number; url: string }[];
};
export type Compras = ReportArea & {
  paginas: Record<'despesa' | 'fornecedores' | 'contratos', Page>;
  /** The group's purchasing by year: volumes in M€ (the group and its purchasing department), processes and suppliers. */
  anos: { ano: number; volume: number; volume_dc: number; processos: number; processos_dc: number; qualificacoes: number; qualificados: number; url: string }[];
  niveis: { nivel: number; pct: number; perfil: string; url: string }[];
  /** The export date: the contracts in force and ending soon are counted from it. */
  hoje: string;
  /** Contracts on BASE since 2024, original price in euros; the end is the celebration date plus the execution period (our calculation).
   *  The object and the suppliers are BASE's own words, so they may name technology vendors (data-verbatim cells, which QA allows). */
  contratos: { id: string; url: string; empresa: string; adjudicatarios: string; objeto: string; procedimento: string; tipo_contrato: string;
    preco_eur: number; data_celebracao: string; prazo_dias: number; fim_calculado: string }[];
};
export type Regulacao = ReportArea & {
  paginas: Record<'proveitos' | 'tarifas' | 'reporte', Page>;
  /** ERSE's allowed revenues of each REN activity, thousands of euros: electricity 2025 and 2026, gas years 2024-2025 and 2025-2026. */
  proveitos: { setor: 'Eletricidade' | 'Gás'; atividade: string; empresa: string; anterior: number; atual: number; periodo_anterior: string; periodo_atual: string; url: string }[];
  /** The change in each tariff, as ERSE publishes it (%): the tariffs of REN's infrastructures and the access tariffs by level. */
  tarifas: { setor: 'Eletricidade' | 'Gás'; tipo: 'Infraestrutura' | 'Acesso'; tarifa: string; var_pct: number; periodo: string; url: string }[];
  /** The main recurring reporting obligations to ERSE (and DGEG), with the deadline as the law writes it, the next deadline (our
   *  calculation) and the published evidence: entrega (a dated delivery or proposal), referencia (ERSE used it, or REN published it). */
  obrigacoes: { ord: number; id: string; obrigacao: string; descricao: string; empresas: string; destinatario: string; prazo_texto: string; mes: number; dia: number;
    periodicidade: string; base_legal: string; url: string; citacao: string; evid_tipo: 'entrega' | 'referencia' | null; evid_texto: string | null;
    evid_data: string | null; evid_url: string | null; proximo_prazo: string }[];
};
export type GarantiasOrigem = ReportArea & {
  paginas: Record<'emissao' | 'transferencias' | 'cancelamentos', Page>;
  /** The edition of the EEGO's monthly statistics the flows come from: its year and the last month it covers. */
  edicao: { ano: number; mes: number; mes_nome: string; descricao: string; atualizado: string };
  /** Each flow of guarantees of origin by year, in GO (1 GO = 1 MWh), from the EEGO's monthly statistics; the edition's year runs to its month. */
  fluxos: { fluxo: string; ano: number; go: number }[];
  tecnologias: { tecnologia: string; ano: number; go: number }[];
};
