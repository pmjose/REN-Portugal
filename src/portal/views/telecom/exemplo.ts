// Illustrative data for the two RENTELECOM views whose figures sit in REN's internal systems (clients, contracts and the
// availability of each service). Every number and every client below is invented to show the layout; the segments and
// services are the ones the Relatório Integrado 2025 names. These values never reach Snowflake, the readings or the agent.

export const SEGMENTOS = [
  { segmento: 'Operadores de telecomunicações', clientes: 18, contratos: 74 },
  { segmento: 'Utilities', clientes: 9, contratos: 31 },
  { segmento: 'Hyperscalers', clientes: 5, contratos: 22 },
  { segmento: 'Integradores de TI', clientes: 14, contratos: 37 },
  { segmento: 'Outras empresas', clientes: 16, contratos: 25 },
];

export const SERVICOS = [
  { servico: 'Aluguer de fibras óticas', contratos: 82 },
  { servico: 'Aluguer de circuitos', contratos: 46 },
  { servico: 'Centros de dados', contratos: 39 },
  { servico: 'Projetos, gestão e manutenção', contratos: 22 },
];

export const RENOVACOES = [
  { cliente: 'Cliente A', segmento: 'Operadores de telecomunicações', servico: 'Aluguer de fibras óticas', fim: '2027-01-31' },
  { cliente: 'Cliente B', segmento: 'Hyperscalers', servico: 'Centros de dados', fim: '2027-02-28' },
  { cliente: 'Cliente C', segmento: 'Integradores de TI', servico: 'Aluguer de circuitos', fim: '2027-03-15' },
  { cliente: 'Cliente D', segmento: 'Utilities', servico: 'Aluguer de fibras óticas', fim: '2027-03-31' },
  { cliente: 'Cliente E', segmento: 'Operadores de telecomunicações', servico: 'Aluguer de circuitos', fim: '2027-04-30' },
  { cliente: 'Cliente F', segmento: 'Outras empresas', servico: 'Centros de dados', fim: '2027-05-31' },
];

/** Minutes without service in each month of 2026, by service, and the availability agreed with the clients (%). */
export const NIVEIS = [
  { servico: 'Aluguer de fibras óticas', acordado: 99.95, obtido: 99.97 },
  { servico: 'Aluguer de circuitos', acordado: 99.9, obtido: 99.92 },
  { servico: 'Centros de dados', acordado: 99.98, obtido: 99.99 },
];
export const MINUTOS = [
  { mes: 'jan.', fibra: 4, circuitos: 27, dc: 0 },
  { mes: 'fev.', fibra: 12, circuitos: 36, dc: 3 },
  { mes: 'mar.', fibra: 31, circuitos: 62, dc: 0 },
  { mes: 'abr.', fibra: 9, circuitos: 22, dc: 4 },
  { mes: 'mai.', fibra: 4, circuitos: 18, dc: 0 },
  { mes: 'jun.', fibra: 17, circuitos: 35, dc: 13 },
  { mes: 'jul.', fibra: 4, circuitos: 13, dc: 0 },
  { mes: 'ago.', fibra: 9, circuitos: 31, dc: 0 },
  { mes: 'set.', fibra: 13, circuitos: 43, dc: 4 },
  { mes: 'out.', fibra: 27, circuitos: 54, dc: 0 },
  { mes: 'nov.', fibra: 4, circuitos: 22, dc: 4 },
];

export const INCIDENTES = [
  { causa: 'Corte de cabo por obras de terceiros', n: 5, horas: 4.1 },
  { causa: 'Avaria de equipamento', n: 4, horas: 2.3 },
  { causa: 'Intempérie', n: 3, horas: 5.6 },
  { causa: 'Energia nos centros de dados', n: 1, horas: 0.8 },
  { causa: 'Outras', n: 2, horas: 1.5 },
];
