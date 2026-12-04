// Every word and figure on the page, in European Portuguese (new spelling, as REN writes it).
// REN figures come from ren.pt and carry their source and date; the CoWork answers are illustrative and say so.

export const nav = {
  links: [
    { id: 'contexto', label: 'Contexto' },
    { id: 'plataforma', label: 'Plataforma' },
    { id: 'beneficios', label: 'Benefícios' },
    { id: 'cowork', label: 'CoWork' },
    { id: 'plano', label: 'Plano' },
  ],
  toLight: 'Mudar para tema claro',
  toDark: 'Mudar para tema escuro',
  home: 'Voltar ao início',
  portal: 'Portal',
};

export const hero = {
  eyebrowPre: 'Preparado pela',
  eyebrowPost: 'para a REN · dezembro de 2026',
  line1: 'A rede de todas as redes.',
  line2: 'Agora, também a dos dados.',
  lead: 'Eletricidade, gás e operação numa só plataforma de dados e IA, governada de ponta a ponta. Para prever melhor, decidir mais depressa e partilhar com confiança.',
  primary: 'Ver os benefícios',
  secondary: 'Como funciona',
  scroll: 'Deslizar',
  legend: { power: 'Eletricidade', gas: 'Gás' },
  mapCaption: 'Representação ilustrativa de fluxos de energia e de dados.',
  mapLabel: 'Mapa de Portugal continental com fluxos de eletricidade e de gás',
  callouts: [
    { node: 'sines', kicker: 'Terminal de GNL', title: 'Sines', text: '96% do gás natural chegou ao sistema por aqui entre janeiro e novembro de 2026.' },
    { node: 'carrico', kicker: 'Armazenamento subterrâneo', title: 'Carriço', text: 'Reservas estratégicas de gás natural em cavidades salinas.' },
    { node: 'braga', kicker: 'REN Portgás', title: 'Litoral Norte', text: 'Mais de 5 000 km de rede de distribuição de gás em 29 concelhos.' },
    { node: 'campomaior', kicker: 'Interligações', title: 'Fronteira com Espanha', text: 'Eletricidade e gás a circular nos dois sentidos, no mercado ibérico.' },
    { node: 'santarem', kicker: 'Muito alta tensão', title: 'Rede Nacional de Transporte', text: 'Liga os centros produtores aos de consumo e à rede espanhola.' },
  ],
};

export const numbers = {
  eyebrow: 'A rede em números',
  title: 'Uma infraestrutura crítica que nunca pode parar.',
  lead: 'A escala da REN mede-se em quilómetros, em terawatts-hora e em décadas de compromisso. E cada um destes números gera dados, a toda a hora.',
  items: [
    { value: 9895, decimals: 0, unit: 'km', label: 'de linhas na Rede Nacional de Transporte de Eletricidade', note: '2025' },
    { value: 1375, decimals: 0, unit: 'km', label: 'de gasodutos na Rede Nacional de Transporte de Gás', note: '2025' },
    { value: 40.5, decimals: 1, unit: 'TWh', label: 'de consumo elétrico em Portugal, o valor mais alto de sempre para o período', note: 'jan.–set. 2026' },
    { value: 66, decimals: 0, unit: '%', label: 'do consumo de eletricidade abastecido por fontes renováveis', note: 'novembro de 2026' },
    { value: 2040, decimals: 0, unit: '', label: 'ano da neutralidade carbónica da REN (âmbitos 1 e 2), dez anos antes da meta europeia', note: 'compromisso', year: true },
  ],
  sources: 'Fontes: ren.pt — «O que fazemos»; «9M2026: Consumo elétrico recorde em Portugal» (11 nov. 2026); «Consumo de energia elétrica sobe e renováveis abastecem 66%» (3 dez. 2026); «Transição energética».',
  challengeEyebrow: 'O desafio',
  challengeTitle: 'Mais energia, mais variáveis, mais dados.',
  challenges: [
    { icon: 'sun', title: 'Mais renováveis, mais variabilidade', text: 'Com cada vez mais sol, vento e água na rede, equilibrar a procura e a oferta exige previsões mais finas e decisões mais rápidas.' },
    { icon: 'storm', title: 'Fenómenos extremos', text: 'A tempestade Kristin obrigou a intervenções prioritárias nas infraestruturas em 2026. Antecipar o risco climático passou a ser crítico.' },
    { icon: 'h2', title: 'Novos gases na rede', text: 'Hidrogénio e biometano vão partilhar os gasodutos: a REN aponta para 10 a 15% de hidrogénio em 2030. Cada ponto da rede tem de ser medido.' },
    { icon: 'silos', title: 'Dados dispersos', text: 'Num operador de rede, os dados vivem em sistemas separados: SCADA, séries temporais, ERP, SIG, inspeções e mercado. Cruzá-los pode levar semanas.' },
  ],
};

export const platform = {
  eyebrow: 'A plataforma',
  title: 'Uma plataforma. Todos os dados. Nenhuma cópia.',
  lead: 'A Snowflake junta dados operacionais, de ativos, de mercado e documentos num único sítio governado, com a IA a trabalhar ao lado dos dados, e não o contrário.',
  sourcesTitle: 'Fontes',
  sources: ['SCADA / EMS', 'Séries temporais da rede', 'ERP e gestão de ativos', 'SIG / GIS', 'Drones e LiDAR', 'Meteorologia', 'Mercado ibérico', 'Contadores e telemetria', 'Documentos e normas'],
  coreTitle: 'Snowflake AI Data Cloud',
  coreNote: 'Numa região da União Europeia',
  layers: [
    { title: 'Ingestão contínua', tech: 'Openflow · Snowpipe Streaming' },
    { title: 'Lakehouse aberto', tech: 'Apache Iceberg · Horizon Catalog' },
    { title: 'Pipelines declarativos', tech: 'Dynamic Tables · Snowpark' },
    { title: 'IA e aprendizagem automática', tech: 'Cortex AI · Snowflake ML' },
    { title: 'Governação e segurança', tech: 'Horizon · acessos, mascaramento, linhagem' },
  ],
  outcomesTitle: 'Resultados',
  outcomes: ['Centro de controlo', 'Gestão de ativos', 'Planeamento (PDIRT e PDIRGN)', 'Reporte regulatório (ERSE)', 'Data Hub e Marketplace', 'Snowflake CoWork'],
};

export type Benefit = { id: string; wide?: boolean; title: string; text: string; tech: string[]; viz?: 'forecast' | 'anomaly' | 'hex' | 'scenario' | 'blend' | 'share' | 'ask' | 'lineage' };

export const benefits: { eyebrow: string; title: string; lead: string; items: Benefit[] } = {
  eyebrow: 'Benefícios',
  title: 'O que muda para a REN.',
  lead: 'Nove ganhos concretos, do centro de controlo à comissão executiva.',
  items: [
    { id: 'forecast', wide: true, viz: 'forecast', title: 'Prever o imprevisível', text: 'Previsões de consumo e de produção solar, eólica e hídrica, treinadas com os dados meteorológicos e de mercado, e atualizadas ao longo do dia.', tech: ['Snowflake ML', 'FORECAST', 'Notebooks'] },
    { id: 'assets', viz: 'anomaly', title: 'Ativos que avisam antes de falhar', text: 'Telemetria de transformadores, disjuntores e estações de compressão cruzada com ordens de trabalho e histórico de avarias, para intervir antes da falha.', tech: ['ANOMALY_DETECTION', 'Dynamic Tables', 'ASOF JOIN'] },
    { id: 'corridors', viz: 'hex', title: 'Corredores sob vigilância', text: 'Imagens de drones e LiDAR analisadas com IA multimodal e georreferenciadas em hexágonos H3, para priorizar a gestão de vegetação junto às linhas.', tech: ['Cortex AI', 'H3', 'Geoespacial'] },
    { id: 'climate', viz: 'scenario', title: 'Resiliência climática', text: 'Cenários de tempestade, incêndio e calor extremo sobrepostos à rede, para planear reforços e priorizar a reposição do serviço.', tech: ['Geoespacial', 'Snowpark', 'Marketplace'] },
    { id: 'hydrogen', viz: 'blend', title: 'Hidrogénio com rigor', text: 'Qualidade do gás e percentagem de hidrogénio e biometano medidas em cada ponto da rede, com alertas quando um limite se aproxima.', tech: ['RESAMPLE', 'Dynamic Tables', 'Alertas'] },
    { id: 'sharing', wide: true, viz: 'share', title: 'Partilhar sem copiar', text: 'Dados em tempo real partilhados com reguladores, operadores vizinhos, agentes de mercado e universidades, sem ficheiros nem extrações. E colaboração com privacidade em Data Clean Rooms, o tema distinguido no Prémio REN 2026.', tech: ['Secure Data Sharing', 'Data Clean Rooms', 'Marketplace'] },
    { id: 'cowork', viz: 'ask', title: 'Pergunte à rede, em português', text: 'Com o Snowflake CoWork, engenheiros e gestores perguntam em linguagem natural sobre dados e documentos, e recebem gráficos, mapas e a fonte de cada resposta.', tech: ['Snowflake CoWork', 'Cortex Agents', 'Cortex Search'] },
    { id: 'trust', title: 'Confiança e conformidade', text: 'Dados em regiões da União Europeia, encriptação com chaves próprias, acessos por função, mascaramento dinâmico e linhagem: uma base sólida para responder à NIS2.', tech: ['Horizon Catalog', 'Tri-Secret Secure', 'Ligação privada'] },
    { id: 'esg', wide: true, viz: 'lineage', title: 'ESG com dados auditáveis', text: 'Emissões de metano, perdas e indicadores de sustentabilidade calculados a partir da mesma fonte de verdade, com rastreabilidade de ponta a ponta para auditoria e reporte.', tech: ['Linhagem', 'Streamlit', 'Partilha com auditores'] },
  ],
};

export const shareNodes = ['ERSE', 'DGEG', 'ENTSO-E', 'ENTSOG', 'Operadores vizinhos', 'Agentes de mercado', 'Universidades'];
export const lineageSteps = ['Medições', 'Cálculo de emissões', 'Indicador ESG', 'Relatório auditado'];

/** Labels inside the benefit tiles' small visuals (shapes only, no REN data). */
export const vizText = {
  forecast: { real: 'Consumo real', fc: 'Previsão', hours: ['00h', '06h', '12h', '18h', '24h'] },
  anomaly: 'Anomalia · transformador T-3 · 03:40',
  risk: ['Baixo', 'Médio', 'Elevado'],
  scenarios: {
    caption: 'Exposição relativa da rede, por cenário',
    items: [['Calor extremo', 0.88], ['Tempestade', 0.66], ['Incêndio florestal', 0.44]] as [string, number][],
  },
  blend: {
    caption: 'Composição do gás por ponto de injeção',
    parts: ['Gás natural', 'Biometano', 'Hidrogénio'],
    points: [['Ponto A', [0.9, 0.07, 0.03]], ['Ponto B', [0.83, 0.1, 0.07]], ['Ponto C', [0.95, 0.03, 0.02]]] as [string, number[]][],
  },
  ask: {
    prompts: ['Que subestações tiveram mais alarmes esta semana?', 'Resume a norma interna de manutenção de disjuntores.', 'Mostra no mapa a carga das linhas de 400 kV.'],
    cta: 'Ver o exemplo',
  },
  zeroCopies: '0 cópias',
};

export type ChatChart =
  | { kind: 'bars'; unit: string; limit: number; limitLabel: string; rows: [string, number][] }
  | { kind: 'line'; unit: string; limit: number; limitLabel: string; days: string[]; series: { name: string; values: number[] }[] }
  | { kind: 'table'; head: string[]; rows: string[][] };

export type ChatTab = { id: string; label: string; question: string; steps: string[]; answer: string; chart: ChatChart; sources: string[] };

// Hydrogen share every 6 hours over the last 7 days (illustrative). P-2 peaks at 4.6% on Thursday at 03:00.
const h2 = (base: number, amp: number, peakAt = -1, peak = 0) =>
  Array.from({ length: 28 }, (_, i) => {
    const v = base + amp * Math.sin(i * 0.9 + base * 3) + amp * 0.5 * Math.cos(i * 2.3);
    return Math.round((i === peakAt ? peak : Math.max(0.2, v)) * 10) / 10;
  });

export const cowork: {
  eyebrow: string; title: string; lead: string; note: string; window: string; sourcesLabel: string; working: string; replay: string; placeholder: string; tabs: ChatTab[];
} = {
  eyebrow: 'Snowflake CoWork',
  title: 'Perguntar à rede, como quem pergunta a um colega.',
  lead: 'Perguntas em português, respostas com dados, gráficos e fontes. Um exemplo do que as equipas da REN poderiam perguntar amanhã de manhã.',
  note: 'Exemplo ilustrativo, com dados fictícios.',
  window: 'Snowflake CoWork',
  sourcesLabel: 'Fontes',
  working: 'A trabalhar',
  replay: 'Repetir pergunta',
  placeholder: 'Pergunte qualquer coisa sobre a rede…',
  tabs: [
    {
      id: 'operacao',
      label: 'Operação',
      question: 'Que linhas de muito alta tensão vão estar mais carregadas amanhã à tarde, com a onda de calor prevista?',
      steps: ['A ler a previsão meteorológica para amanhã', 'A cruzar com as previsões de consumo e de produção renovável', 'A calcular a carga prevista por linha, das 14h às 18h'],
      answer: 'Três linhas de 400 kV podem passar os 90% da capacidade entre as 15h e as 17h. Sugiro preparar o plano de redespacho e adiar a manutenção prevista para a Linha C.',
      chart: { kind: 'bars', unit: '%', limit: 90, limitLabel: 'limiar de alerta', rows: [['Linha A · 400 kV', 94], ['Linha B · 400 kV', 92], ['Linha C · 400 kV', 91], ['Linha D · 220 kV', 84], ['Linha E · 220 kV', 78]] },
      sources: ['previsao_meteorologica', 'carga_prevista_linhas', 'plano_manutencao'],
    },
    {
      id: 'gas',
      label: 'Gás',
      question: 'Quanto hidrogénio entrou na rede por ponto de injeção na última semana? Algum ponto esteve perto do limite?',
      steps: ['A consultar as medições de qualidade do gás', 'A agregar por hora e por ponto de injeção', 'A comparar com os limites de mistura configurados'],
      answer: 'A média semanal foi de 1,5% de hidrogénio. O ponto P-2 chegou aos 4,6% na madrugada de quinta-feira, perto do limite configurado de 5%. Os outros pontos não passaram dos 2%.',
      chart: {
        kind: 'line', unit: '%', limit: 5, limitLabel: 'limite configurado',
        days: ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'],
        series: [
          { name: 'P-1', values: h2(1.3, 0.45) },
          { name: 'P-2', values: h2(2.1, 0.6, 12, 4.6) },
          { name: 'P-3', values: h2(1.0, 0.35) },
        ],
      },
      sources: ['qualidade_gas_horaria', 'pontos_injecao', 'limites_mistura'],
    },
    {
      id: 'ativos',
      label: 'Ativos',
      question: 'Resume as inspeções por drone de novembro e diz-me que apoios precisam de intervenção urgente.',
      steps: ['A analisar 1 284 relatórios e imagens de inspeção', 'A classificar o risco de vegetação e de corrosão', 'A ordenar por criticidade e por proximidade'],
      answer: 'Encontrei 7 apoios com risco elevado: 4 por vegetação a menos de 3 m dos condutores e 3 por corrosão avançada. Os três mais urgentes ficam no mesmo corredor, por isso basta uma equipa.',
      chart: { kind: 'table', head: ['Apoio', 'Risco', 'Motivo', 'Distrito'], rows: [['AP-0412', 'Elevado', 'Vegetação', 'Viseu'], ['AP-0415', 'Elevado', 'Vegetação', 'Viseu'], ['AP-0419', 'Elevado', 'Corrosão', 'Viseu'], ['AP-1187', 'Elevado', 'Corrosão', 'Beja']] },
      sources: ['inspecoes_drone', 'imagens_lidar', 'ativos_apoios'],
    },
  ],
};

export const roadmap = {
  eyebrow: 'Plano de implementação',
  title: 'Do primeiro dado ao primeiro valor.',
  lead: 'Uma abordagem por fases, com resultados visíveis desde as primeiras semanas.',
  phases: [
    { when: 'Semanas 1 a 6', title: 'Fundação', text: 'Ligar as fontes prioritárias, por exemplo séries temporais da rede, ERP e meteorologia, com Openflow e Snowpipe Streaming. Definir o modelo de governação no Horizon.', deliver: ['Plataforma numa região da UE', 'Primeiras fontes ligadas', 'Modelo de acessos'] },
    { when: 'Semanas 6 a 12', title: 'Primeiros casos de uso', text: 'Previsão de consumo e de renováveis e manutenção preditiva num conjunto piloto de subestações, com indicadores de valor acordados com as equipas.', deliver: ['Dois casos de uso em produção', 'Indicadores de valor', 'Painéis para a Operação'] },
    { when: 'A partir do mês 4', title: 'Escala e IA', text: 'Snowflake CoWork para Operação e Ativos, partilha segura com reguladores e parceiros e publicação de dados do Data Hub no Marketplace.', deliver: ['CoWork em português', 'Partilha com parceiros', 'Data Hub no Marketplace'] },
  ],
  note: 'Proposta indicativa, a ajustar em conjunto com as equipas da REN.',
};

export const why = {
  eyebrow: 'Porquê a Snowflake',
  title: 'Feita para infraestruturas que não podem parar.',
  items: [
    { icon: 'managed', title: 'Totalmente gerida', text: 'Sem servidores, sem atualizações, sem afinação manual. As equipas focam-se nos dados, não na infraestrutura.' },
    { icon: 'open', title: 'Aberta por natureza', text: 'Tabelas Apache Iceberg e Horizon Catalog: os dados ficam em formato aberto e acessíveis a outros motores.' },
    { icon: 'eu', title: 'Na União Europeia', text: 'Contas em regiões europeias das três principais clouds públicas, à escolha da REN.' },
    { icon: 'elastic', title: 'Paga o que usa', text: 'Capacidade que escala em segundos e se suspende sozinha, com orçamentos e alertas por equipa.' },
    { icon: 'ai', title: 'IA onde estão os dados', text: 'Os modelos de IA correm dentro do perímetro de segurança da Snowflake, com as mesmas regras de acesso que os dados.' },
    { icon: 'one', title: 'Uma só plataforma', text: 'Engenharia de dados, análise, ML, IA, aplicações e partilha no mesmo sítio: menos integrações, menos cópias.' },
  ],
};

export const closing = {
  line1: 'A energia de Portugal é cada vez mais renovável.',
  line2: 'A próxima energia da REN está nos dados.',
  nextTitle: 'Próximo passo',
  nextText: 'Um workshop de descoberta de meio dia com as equipas de Operação, Ativos, Sistemas de Informação e Regulação.',
  agenda: ['Mapear as fontes e os casos de uso prioritários', 'Demonstração em direto com dados de exemplo', 'Plano para uma prova de valor de seis semanas'],
  prepared: 'Documento preparado pela Snowflake para a REN — Redes Energéticas Nacionais, SGPS, S.A. · Dezembro de 2026.',
  sources: 'Números da REN a partir de ren.pt. Os exemplos do Snowflake CoWork usam dados fictícios.',
  marks: 'REN e Snowflake são marcas dos respetivos titulares.',
  replay: 'Rever a abertura',
  top: 'Voltar ao topo',
  portal: 'Entrar no REN Insights',
  portalNote: 'O portal de dados e inteligência, com todas as áreas do Grupo REN.',
};
