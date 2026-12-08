// The REN Insights menu: groups, areas and tabs, in European Portuguese, using REN's own vocabulary (Data Hub
// sections, REN group companies, PDIRT/PDIRGN, ERSE). The sidebar, search, breadcrumbs and home directory are all
// built from this one file.

export type IconName =
  | 'House' | 'LayoutDashboard' | 'BellRing' | 'Activity' | 'UtilityPole' | 'ArrowLeftRight' | 'Waypoints' | 'Ship'
  | 'Cylinder' | 'Flame' | 'Atom' | 'Wrench' | 'HardHat' | 'Trees' | 'RadioTower' | 'Globe' | 'BadgeCheck' | 'Euro'
  | 'Scale' | 'Leaf' | 'Users' | 'Handshake';

/** Where an area's figures will come from in the content phase. */
export type Source = 'datahub' | 'renpt' | 'oficial' | 'abertos' | 'exemplo';

export type Tab = { id: string; label: string; text: string };
export type Area = { id: string; name: string; short: string; icon: IconName; owner: string; text: string; sources: Source[]; tabs: Tab[] };
export type Group = { id: string; label: string; areas: Area[] };

export const portal = {
  brand: 'REN Insights',
  tagline: 'Dados e inteligência do Grupo REN',
  home: 'Início',
  homeText: 'Todas as áreas do portal, num só lugar.',
  greeting: { morning: 'Bom dia', afternoon: 'Boa tarde', evening: 'Boa noite' },
  homeLead: (areas: number, views: number) => `${areas} áreas e ${views} vistas de análise, da operação das redes à gestão da empresa, sobre a mesma plataforma de dados.`,
  searchHint: 'Procurar no portal',
  searchPlaceholder: 'Procurar áreas e vistas…',
  searchEmpty: (q: string) => `Sem resultados para «${q}».`,
  searchHelp: 'Use ↑ ↓ para escolher e Enter para abrir.',
  dataChip: 'Dados no Snowflake · região UE',
  owner: 'Responsável',
  sourcesLabel: 'Fonte dos dados',
  prepBadge: 'Em preparação',
  prepNote: (notes: string) => `Esta vista vai ser preenchida na próxima fase, com ${notes}.`,
  views: (n: number) => (n === 1 ? '1 vista' : `${n} vistas`),
  session: 'Sessão de demonstração',
  back: 'Voltar à apresentação',
  lock: 'Bloquear',
  poweredBy: 'Powered by',
  openMenu: 'Abrir menu',
  closeMenu: 'Fechar menu',
  toggleGroup: (label: string) => `Mostrar ou ocultar ${label}`,
  menuLabel: 'Áreas do portal',
  tabsLabel: 'Vistas',
  crumbsLabel: 'Localização',
  toLight: 'Mudar para tema claro',
  toDark: 'Mudar para tema escuro',
};

export const SOURCES: Record<Source, { label: string; note: string }> = {
  datahub: { label: 'Data Hub REN', note: 'dados públicos do Data Hub da REN' },
  renpt: { label: 'Publicações da REN', note: 'números publicados pela REN' },
  oficial: { label: 'Publicações oficiais', note: 'relatórios publicados pela REN, pela ERSE, pela DGEG e pela ENTSO-E' },
  abertos: { label: 'Dados abertos', note: 'dados abertos do OpenStreetMap, da DGT, do ICNF, do Open-Meteo e do portal BASE, com cálculos nossos' },
  exemplo: { label: 'Exemplo ilustrativo', note: 'dados ilustrativos, até à ligação aos sistemas da REN' },
};

const REN_ELETRICA = 'REN — Rede Elétrica Nacional';
const GRUPO = 'Grupo REN';

export const groups: Group[] = [
  {
    id: 'visao-geral',
    label: 'Visão geral',
    areas: [
      {
        id: 'cockpit', name: 'Cockpit executivo', short: 'Cockpit executivo', icon: 'LayoutDashboard', owner: GRUPO, sources: ['datahub'],
        text: 'Os indicadores que a comissão executiva acompanha, numa única vista.',
        tabs: [
          { id: 'hoje', label: 'Hoje', text: 'O estado das redes elétrica e de gás neste momento.' },
          { id: 'mes', label: 'Mês', text: 'O balanço do mês, comparado com o mesmo mês do ano anterior.' },
          { id: 'ano', label: 'Ano', text: 'O acumulado do ano face às metas e ao ano anterior.' },
        ],
      },
      {
        id: 'alertas', name: 'Alertas e decisões', short: 'Alertas e decisões', icon: 'BellRing', owner: GRUPO, sources: ['datahub'],
        text: 'Os sinais que os agentes encontram nos dados, com o contexto e a ação recomendada para decidir.',
        tabs: [
          { id: 'abertos', label: 'Em aberto', text: 'Alertas por analisar, ordenados por criticidade.' },
          { id: 'historico', label: 'Histórico', text: 'Decisões tomadas e o seu efeito.' },
        ],
      },
    ],
  },
  {
    id: 'eletricidade',
    label: 'Eletricidade',
    areas: [
      {
        id: 'operacao-eletrica', name: 'Operação do sistema elétrico', short: 'Operação do sistema', icon: 'Activity', owner: REN_ELETRICA, sources: ['datahub'],
        text: 'A gestão técnica global do Sistema Elétrico Nacional: produção, consumo e equilíbrio a cada momento.',
        tabs: [
          { id: 'balanco-diario', label: 'Balanço diário', text: 'Produção por fonte, consumo e saldo de trocas de cada dia.' },
          { id: 'balanco-mensal', label: 'Balanço mensal', text: 'O mês em produção, consumo e trocas com Espanha.' },
          { id: 'consumo', label: 'Evolução do consumo', text: 'O consumo elétrico ao longo do tempo, corrigido do efeito de temperatura e dias úteis.' },
          { id: 'regimes', label: 'Regimes de produção', text: 'Potência instalada e produção por tecnologia.' },
        ],
      },
      {
        id: 'rede-transporte', name: 'Rede de transporte (RNT)', short: 'Rede de transporte', icon: 'UtilityPole', owner: REN_ELETRICA, sources: ['oficial'],
        text: 'A Rede Nacional de Transporte de Eletricidade, que liga os centros produtores aos de consumo e à rede espanhola.',
        tabs: [
          { id: 'ativos', label: 'Linhas e subestações', text: 'O inventário da rede por nível de tensão, as maiores subestações e o mapa das linhas.' },
          { id: 'qualidade', label: 'Qualidade de serviço', text: 'Continuidade de serviço e disponibilidade da rede, com o efeito do apagão de 2025.' },
          { id: 'incidentes', label: 'Incidentes', text: 'Defeitos e interrupções, com a causa e o tempo de reposição.' },
          { id: 'capacidade', label: 'Capacidade de receção', text: 'A capacidade ainda disponível para ligar nova produção, a já comprometida por instalação e os leilões de 2026.' },
        ],
      },
      {
        id: 'mercado-eletrico', name: 'Mercado e interligações', short: 'Mercado e interligações', icon: 'ArrowLeftRight', owner: REN_ELETRICA, sources: ['datahub', 'oficial'],
        text: 'O sistema português no mercado ibérico: preços, trocas com Espanha e serviços de sistema.',
        tabs: [
          { id: 'precos', label: 'Preços de mercado', text: 'Preços diários e mensais do mercado ibérico de eletricidade.' },
          { id: 'interligacoes', label: 'Interligações com Espanha', text: 'Fluxos e capacidade de interligação, nos dois sentidos.' },
          { id: 'servicos-sistema', label: 'Serviços de sistema', text: 'Reservas e energia de regulação para manter o equilíbrio do sistema.' },
        ],
      },
    ],
  },
  {
    id: 'gas',
    label: 'Gás',
    areas: [
      {
        id: 'sistema-gas', name: 'Gestão do sistema de gás (RNTG)', short: 'Sistema de gás', icon: 'Waypoints', owner: 'REN Gasodutos', sources: ['datahub', 'oficial'],
        text: 'A Rede Nacional de Transporte de Gás: entradas, saídas e equilíbrio do sistema, todos os dias.',
        tabs: [
          { id: 'balanco-diario', label: 'Balanço diário', text: 'Entradas e saídas da rede de transporte, hora a hora e no mapa da rede.' },
          { id: 'balanco-mensal', label: 'Balanço mensal', text: 'O mês na rede de transporte, o quadro mensal da REN e a origem do gás desde 2010.' },
          { id: 'consumo', label: 'Evolução do consumo', text: 'O consumo de gás desde 2010 por segmento, o peso do frio e a previsão do Snowflake ML.' },
          { id: 'mercado', label: 'Mercado', text: 'Preços e negociação do gás na zona portuguesa do MIBGAS e os preços de desequilíbrio.' },
        ],
      },
      {
        id: 'terminal-gnl', name: 'Terminal de GNL de Sines', short: 'Terminal de GNL', icon: 'Ship', owner: 'REN Atlântico', sources: ['datahub', 'oficial'],
        text: 'Receção, armazenamento e regaseificação de gás natural liquefeito em Sines.',
        tabs: [
          { id: 'navios', label: 'Navios e descargas', text: 'Navios e energia descarregada desde 2010, a origem do GNL e os tempos de descarga.' },
          { id: 'existencias', label: 'Existências e regaseificação', text: 'A emissão para a rede face às capacidades publicadas e os tanques ao longo do ano.' },
          { id: 'cisternas', label: 'Expedição por cisterna', text: 'As cisternas carregadas em Sines desde 2010, a carga média e os atrasos de enchimento.' },
        ],
      },
      {
        id: 'armazenamento', name: 'Armazenamento subterrâneo', short: 'Armazenamento', icon: 'Cylinder', owner: 'REN Armazenagem', sources: ['datahub', 'oficial'],
        text: 'As reservas de gás natural nas cavidades salinas do Carriço.',
        tabs: [
          { id: 'existencias', label: 'Existências', text: 'O enchimento ao longo do ano, a 1 de novembro e face à capacidade comercial.' },
          { id: 'injecao-extracao', label: 'Injeção e extração', text: 'Os movimentos de cada dia e o saldo de cada mês desde 2010, face às capacidades.' },
          { id: 'cavidades', label: 'Cavidades do Carriço', text: 'A capacidade de cada cavidade, a história desde 2010 e as duas cavidades previstas.' },
        ],
      },
      {
        id: 'distribuicao', name: 'Distribuição · REN Portgás', short: 'Distribuição', icon: 'Flame', owner: 'REN Portgás', sources: ['oficial'],
        text: 'A rede de distribuição de gás em 29 concelhos do litoral norte.',
        tabs: [
          { id: 'clientes', label: 'Clientes e consumo', text: 'Os 29 concelhos no mapa, os segmentos de clientes e o peso no país, em 2025.' },
          { id: 'rede', label: 'Rede e ligações', text: 'A rede, os ramais e as roturas de 2021 a 2025, e o investimento previsto até 2031.' },
          { id: 'contadores', label: 'Contadores e leituras', text: 'A frequência de leitura face aos outros operadores e os contadores instalados em 2025.' },
          { id: 'emergencia', label: 'Emergência e assistência', text: 'Emergências e tempos de chegada, interrupções e reclamações, de 2021 a 2025.' },
        ],
      },
      {
        id: 'gases-renovaveis', name: 'Gases renováveis', short: 'Gases renováveis', icon: 'Atom', owner: 'REN Gasodutos', sources: ['oficial'],
        text: 'A integração de hidrogénio e de biometano nas redes de gás.',
        tabs: [
          { id: 'hidrogenio', label: 'Hidrogénio', text: 'Os limites legais de 2025, o projeto-piloto H2 Braga e os pedidos de ligação.' },
          { id: 'biometano', label: 'Biometano', text: 'O que entrou no sistema em 2025, a injeção projetada por concelho e o plano nacional.' },
          { id: 'qualidade', label: 'Qualidade do gás', text: 'Índice de Wobbe e poder calorífico em 2025, face aos limites, e o poder calorífico diário.' },
        ],
      },
    ],
  },
  {
    id: 'ativos-territorio',
    label: 'Ativos e território',
    areas: [
      {
        id: 'ativos', name: 'Gestão de ativos', short: 'Gestão de ativos', icon: 'Wrench', owner: GRUPO, sources: ['oficial'],
        text: 'A idade e a renovação dos ativos, as falhas e a manutenção, e a vegetação nas faixas de servidão.',
        tabs: [
          { id: 'idade', label: 'Idade e renovação', text: 'A idade dos transformadores e das subestações da RNT e da rede de gás, a remodelação de 2025 e os programas de fim de vida útil propostos.' },
          { id: 'falhas', label: 'Falhas e manutenção', text: 'As taxas de falhas dos equipamentos, a indisponibilidade de cada trimestre e a manutenção que a REN publica.' },
          { id: 'vegetacao', label: 'Vegetação e servidões', text: 'A gestão da vegetação nas faixas de servidão, a arborização desde 2010 e a faixa de 45 metros das linhas.' },
        ],
      },
      {
        id: 'investimento', name: 'Investimento e projetos', short: 'Investimento e projetos', icon: 'HardHat', owner: GRUPO, sources: ['oficial'],
        text: 'O investimento realizado, os planos de investimento das redes e a avaliação ambiental dos projetos.',
        tabs: [
          { id: 'realizado', label: 'Investimento realizado', text: 'O investimento e as transferências para a base de ativos por segmento, de 2023 a setembro de 2026.' },
          { id: 'pdirt', label: 'PDIRT · eletricidade', text: 'A proposta de plano de investimento da rede de transporte de eletricidade para 2025-2034 e o parecer da ERSE.' },
          { id: 'pdirg', label: 'PDIRG · gás', text: 'A proposta de plano de investimento da rede de transporte de gás para 2026-2035 e o parecer da ERSE.' },
          { id: 'licenciamento', label: 'Licenciamento ambiental', text: 'Os processos de avaliação de impacte ambiental dos projetos da REN desde 1995, e o tempo até à decisão.' },
        ],
      },
      {
        id: 'territorio', name: 'Território e resiliência', short: 'Território e resiliência', icon: 'Trees', owner: GRUPO, sources: ['oficial', 'abertos'],
        text: 'As redes no território: áreas protegidas, incêndios rurais, tempestades e calor.',
        tabs: [
          { id: 'areas-protegidas', label: 'Áreas protegidas', text: 'As linhas e os gasodutos nas áreas classificadas, segundo a REN e pelos nossos cálculos, e a proteção da cegonha-branca.' },
          { id: 'incendios', label: 'Incêndios rurais', text: 'As faixas de gestão de combustível que a lei exige e a rede dentro das áreas ardidas de cada ano, desde 2009.' },
          { id: 'clima', label: 'Tempestades e clima', text: 'A depressão Kristin como a REN a publicou, e as rajadas e o calor nas subestações desde 2016.' },
        ],
      },
    ],
  },
  {
    id: 'negocios',
    label: 'Negócios',
    areas: [
      {
        id: 'telecom', name: 'Telecomunicações · RENTELECOM', short: 'Telecomunicações', icon: 'RadioTower', owner: 'RENTELECOM', sources: ['renpt', 'exemplo'],
        text: 'Serviços de telecomunicações para utilities e operadores, sobre a infraestrutura da REN.',
        tabs: [
          { id: 'rede', label: 'Rede e serviços', text: 'A fibra ótica das redes de energia, os centros de dados e as receitas de 2025 por mercado e por serviço.' },
          { id: 'clientes', label: 'Clientes e contratos', text: 'Exemplo ilustrativo: os clientes por segmento, os contratos por serviço e os que renovam primeiro.' },
          { id: 'disponibilidade', label: 'Disponibilidade', text: 'Exemplo ilustrativo: a disponibilidade de cada serviço face ao nível acordado e os incidentes.' },
        ],
      },
      {
        id: 'internacional', name: 'Internacional', short: 'Internacional', icon: 'Globe', owner: GRUPO, sources: ['renpt'],
        text: 'As participações da REN no Chile e em Moçambique.',
        tabs: [
          { id: 'transemel', label: 'Transemel · Chile', text: 'Transporte de eletricidade no Chile: cerca de 423 km de linhas, as aquisições de 2025, as concessões e o EBITDA.' },
          { id: 'electrogas', label: 'Electrogas · Chile', text: 'A participação de 42,5% no transporte de gás no centro do Chile: os acionistas, o gás transportado e o que rende à REN.' },
          { id: 'cahora-bassa', label: 'Cahora Bassa · Moçambique', text: 'A participação de 7,5% na Hidroeléctrica de Cahora Bassa: a produção da barragem, o justo valor e os dividendos.' },
        ],
      },
      {
        id: 'garantias-origem', name: 'Garantias de Origem', short: 'Garantias de Origem', icon: 'BadgeCheck', owner: GRUPO, sources: ['renpt', 'oficial'],
        text: 'A REN é a entidade emissora das garantias que certificam a origem da eletricidade produzida em Portugal.',
        tabs: [
          { id: 'emissao', label: 'Emissão', text: 'As garantias emitidas de 2024 a novembro de 2026, por tecnologia, pela data da emissão e pelo mês de produção.' },
          { id: 'transferencias', label: 'Transferências', text: 'As importações e exportações, as transferências para a DGEG, para o CUR e entre contas, e os leilões da DGEG.' },
          { id: 'cancelamentos', label: 'Cancelamentos', text: 'As garantias canceladas pelo CUR e por outros titulares, as que expiraram e o consumo sem garantias de origem.' },
        ],
      },
    ],
  },
  {
    id: 'empresa',
    label: 'Empresa',
    areas: [
      {
        id: 'financas', name: 'Finanças', short: 'Finanças', icon: 'Euro', owner: GRUPO, sources: ['renpt'],
        text: 'Os resultados, a base de ativos e o financiamento do Grupo REN.',
        tabs: [
          { id: 'resultados', label: 'Resultados', text: 'EBITDA e resultado líquido de 2023 a 2025 e de janeiro a setembro de 2026, e o que os explica.' },
          { id: 'base-ativos', label: 'Base de ativos regulada', text: 'O RAB médio de cada negócio, o seu retorno base e os proveitos regulados de 2025.' },
          { id: 'divida', label: 'Dívida e financiamento', text: 'Dívida líquida, vencimentos, liquidez, custo médio da dívida e notações de risco.' },
        ],
      },
      {
        id: 'regulacao', name: 'Regulação', short: 'Regulação', icon: 'Scale', owner: GRUPO, sources: ['oficial'],
        text: 'A relação com a ERSE: proveitos, tarifas e obrigações de reporte.',
        tabs: [
          { id: 'proveitos', label: 'Proveitos permitidos', text: 'Os proveitos que a ERSE permitiu a cada atividade da REN: eletricidade em 2026 e gás no ano gás 2026-2027.' },
          { id: 'tarifas', label: 'Tarifas', text: 'A variação das tarifas das infraestruturas da REN e das tarifas de acesso às redes, fixadas pela ERSE.' },
          { id: 'reporte', label: 'Reporte à ERSE', text: 'Os prazos das principais obrigações de informação à ERSE e à DGEG, com a base legal e a última entrega pública conhecida.' },
        ],
      },
      {
        id: 'sustentabilidade', name: 'Sustentabilidade', short: 'Sustentabilidade', icon: 'Leaf', owner: GRUPO, sources: ['renpt'],
        text: 'O caminho para a neutralidade carbónica em 2040 e os restantes compromissos ESG.',
        tabs: [
          { id: 'emissoes', label: 'Emissões', text: 'Emissões de âmbito 1, 2 e 3 de 2023 a 2025 e as metas para 2030.' },
          { id: 'metano', label: 'Metano e SF6', text: 'O metano das redes de gás, por empresa, e o SF6 dos equipamentos elétricos, face às metas de 2030.' },
          { id: 'energia-agua', label: 'Energia e água', text: 'O consumo de energia, as perdas na rede elétrica, a energia renovável e a água consumida.' },
          { id: 'indicadores', label: 'Indicadores ESG', text: 'As notações ESG de 2025, a Taxonomia europeia e os compromissos de sustentabilidade.' },
        ],
      },
      {
        id: 'pessoas', name: 'Pessoas e segurança', short: 'Pessoas e segurança', icon: 'Users', owner: GRUPO, sources: ['renpt'],
        text: 'As pessoas da REN: equipas, formação e segurança no trabalho.',
        tabs: [
          { id: 'colaboradores', label: 'Colaboradores', text: 'Os colaboradores no fim de cada ano, por género, idade e país, e a rotatividade.' },
          { id: 'formacao', label: 'Formação e talento', text: 'Horas de formação, por colaborador e por área, e o programa de trainees.' },
          { id: 'seguranca', label: 'Segurança no trabalho', text: 'Acidentes, frequência e gravidade, de colaboradores e de prestadores de serviços.' },
        ],
      },
      {
        id: 'compras', name: 'Compras e fornecedores', short: 'Compras e fornecedores', icon: 'Handshake', owner: GRUPO, sources: ['renpt', 'abertos'],
        text: 'As compras do Grupo REN, os seus fornecedores e os contratos publicados no portal BASE.',
        tabs: [
          { id: 'despesa', label: 'Despesa', text: 'O volume de compras e os processos adjudicados de 2023 a 2025, o prazo de pagamento e os fornecedores locais.' },
          { id: 'fornecedores', label: 'Fornecedores', text: 'A qualificação de fornecedores, os seus níveis, as metas SBTi e a Academia de Sustentabilidade.' },
          { id: 'contratos', label: 'Contratos', text: 'Os contratos que as empresas do Grupo REN publicaram no portal BASE desde 2024, por empresa e procedimento, e os que terminam primeiro.' },
        ],
      },
    ],
  },
];

export const areas = groups.flatMap(g => g.areas.map(a => ({ ...a, group: g })));
export type AreaInGroup = (typeof areas)[number];

export const findArea = (id?: string) => (id ? areas.find(a => a.id === id) : undefined);
export const viewCount = areas.reduce((n, a) => n + a.tabs.length, 0);

// Fail at load, not mid-demo: area ids and tab ids must be unique and every area needs at least one tab.
(() => {
  const seen = new Set<string>();
  for (const a of areas) {
    if (seen.has(a.id)) throw new Error(`Duplicate portal area id: ${a.id}`);
    seen.add(a.id);
    if (!a.tabs.length) throw new Error(`Portal area without tabs: ${a.id}`);
    if (new Set(a.tabs.map(t => t.id)).size !== a.tabs.length) throw new Error(`Duplicate tab id in area: ${a.id}`);
  }
})();
