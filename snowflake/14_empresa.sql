-- REN_INSIGHTS.CORE, part 6: the tables behind the Negócios · Internacional and Empresa pages, built only from REN's
-- publications: the Relatórios Integrados 2024 and 2025 (the 2025 one restates 2024), the 9M26 results report and its
-- press release of 11 November 2026. Finanças: results, the regulated asset base and debt; Internacional: Transemel,
-- Electrogas and Cahora Bassa. Every published figure is stored with its words and its page; REN_EMP_CHECKS adds up the
-- parts and compares them with the totals. Read in each PDF on 7 December 2026; the page in the URL is the PDF's page.
-- Run after 03_core.sql: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/14_empresa.sql
use database REN_INSIGHTS;
use schema CORE;
use warehouse REN_WH;

-- ---------- Finanças: the group's indicators each year (Relatório Integrado 2025, p348, which restates 2023 and 2024) ----------
create or replace table REN_FIN_ANOS (ANO int, EBITDA float, RESULTADO_LIQUIDO float, RESULTADO_RECORRENTE float, RESULTADO_FINANCEIRO float,
  RAB_MEDIO float, DIVIDA_LIQUIDA float, CUSTO_DIVIDA_PCT float, URL string);
insert into REN_FIN_ANOS values
  (2023, 514, 149.2, 143.6, -40.6, 3547.8, 2748.7, 2.5, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  (2024, 506.1, 152.5, 147.4, -61.2, 3509.5, 2521, 2.7, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  (2025, 516.1, 159.8, 159.6, -44.5, 3502.9, 2520.6, 2.5, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348');

-- The first nine months of 2025 and 2026 (9M26 results report p8; its press release gives the 2026 figures in Portuguese)
create or replace table REN_FIN_NOVE_MESES (PERIODO string, ORD int, EBITDA float, RESULTADO_LIQUIDO float, RESULTADO_FINANCEIRO float,
  RAB_MEDIO float, DIVIDA_LIQUIDA float, CUSTO_DIVIDA_PCT float, URL string);
insert into REN_FIN_NOVE_MESES values
  ('9M2025', 1, 383.6, 103.9, -39.4, 3437.3, 2441.7, 2.55, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=8'),
  ('9M2026', 2, 422.9, 139.3, -42.4, 3455.3, 2330.9, 2.57, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=8');

-- From the net profit of 2024 to that of 2025, by the changes the Relatório Integrado gives (p347-348, M€)
create or replace table REN_FIN_PONTE_RESULTADO (ORD int, PARCELA string, MEUR float, TIPO string, URL string);
insert into REN_FIN_PONTE_RESULTADO values
  (1, 'Resultado líquido de 2024', 152.5, 'total', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  (2, 'EBITDA', 10, 'variacao', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=347'),
  (3, 'Resultado financeiro', 16.8, 'variacao', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=347'),
  (4, 'Depreciações e amortizações', -12.3, 'variacao', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=347'),
  (5, 'Imposto sobre o rendimento', -1.4, 'variacao', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=347'),
  (6, 'CESE', -5.8, 'variacao', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  (7, 'Resultado líquido de 2025', 159.8, 'total', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=347');

-- The three domestic businesses from January to September (9M26 results report p13-15): EBITDA, average RAB and base
-- return on the RAB. The electricity RAB includes 1 271,4 M€ without premium, 804,0 M€ with premium and 148,4 M€ of lands.
create or replace table REN_FIN_NEGOCIOS_9M (ORD int, NEGOCIO string, EBITDA_9M25 float, EBITDA_9M26 float, RAB_9M25 float, RAB_9M26 float,
  ROR_9M25 float, ROR_9M26 float, URL string);
insert into REN_FIN_NEGOCIOS_9M values
  (1, 'Eletricidade', 264.4, 300.7, 2176.2, 2223.8, 5.2, 6.3, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=13'),
  (2, 'Transporte de gás', 85.2, 82.4, 766.3, 730.9, 5.3, 5.4, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=14'),
  (3, 'Distribuição de gás', 37.3, 37.9, 494.9, 500.6, 5.7, 5.8, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=15');

-- The domestic EBITDA of 2025 and 2024, line by line (Relatório Integrado 2025, p349, M€; costs negative). NIVEL 1 is
-- a line of the table, NIVEL 2 a part of its first line, the proveitos de ativos. Electricity transmission is paid under
-- a totex regime, so the RAB remuneration line is not the whole return on the group's asset base.
create or replace table REN_FIN_DOMESTICO (ORD int, RUBRICA string, NIVEL int, V2025 float, V2024 float, URL string);
insert into REN_FIN_DOMESTICO values
  (1, 'Proveitos de Ativos', 1, 218.5, 213.7, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (2, 'Proveitos de Totex', 1, 286.9, 284.7, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (3, 'Proveitos de Opex', 1, 135.1, 135.2, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (4, 'Outros Proveitos', 1, 28.4, 20.1, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (5, 'TPE (capitalizados no Investimento)', 1, 31.6, 31.4, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (6, 'Rendimentos de construção', 1, 371.7, 323, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (7, 'OPEX', 1, -207.3, -200.8, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (8, 'Gastos de Construção', 1, -371.7, -323, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (9, 'Provisões', 1, -0.3, -0.4, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (10, 'Imparidades', 1, -2.4, 0, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (21, 'Remuneração do RAB', 2, 73.7, 74.5, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (22, 'Renda dos terrenos da zona de proteção', 2, 0.6, 0.7, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (23, 'Incentivo à melhoria do desempenho técnico do ORT', 2, 18, 18.5, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (24, 'Receitas de acordos solares', 2, 7.3, 6.7, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (25, 'Recuperação de amortizações', 2, 96.1, 94.4, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  (26, 'Amortização dos subsídios ao investimento', 2, 22.8, 19, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349');

-- Net debt from December 2025 to September 2026 (9M26 results report p20, M€; a chart, read on the page)
create or replace table REN_FIN_PONTE_DIVIDA (ORD int, PARCELA string, MEUR float, TIPO string, URL string);
insert into REN_FIN_PONTE_DIVIDA values
  (1, 'Dívida líquida em dezembro de 2025', 2520.6, 'total', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (2, 'Cash flow operacional', -425, 'variacao', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (3, 'Desvios tarifários', -40.8, 'variacao', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (4, 'Investimento (pagamentos)', 283.7, 'variacao', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (5, 'Juros (líquidos)', 42.3, 'variacao', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (6, 'Dividendos recebidos', -12.2, 'variacao', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (7, 'Imposto sobre o rendimento (pagamentos)', 53.8, 'variacao', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (8, 'Outros', -155.3, 'variacao', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (9, 'Dividendos pagos', 63.7, 'variacao', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (10, 'Dívida líquida em setembro de 2026', 2330.9, 'total', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20');

-- The adjusted gross debt by year of maturity and the liquidity available (p20, M€): 2 355 M€ of debt, 1 274 M€ of
-- liquidity, of which the bars are the commercial paper programmes and loans (the page's note adds credit lines and cash)
create or replace table REN_FIN_MATURIDADES (ORD int, ANO string, DIVIDA float, LIQUIDEZ float, URL string);
insert into REN_FIN_MATURIDADES values
  (1, '2026', 482, 0, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (2, '2027', 67, 150, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (3, '2028', 359, 0, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (4, '2029', 359, 0, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (5, '2030', 329, 765, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (6, 'Depois de 2030', 760, 250, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20');

-- The average cost of debt since 2016 (p20, %): the chart of the results report
create or replace table REN_FIN_CUSTO_DIVIDA (ORD int, ANO string, PCT float, URL string);
insert into REN_FIN_CUSTO_DIVIDA values
  (1, '2016', 3.2, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (2, '2017', 2.5, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (3, '2018', 2.2, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (4, '2019', 2.1, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (5, '2020', 1.8, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (6, '2021', 1.6, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (7, '2022', 1.8, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (8, '2023', 2.5, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (9, '2024', 2.7, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (10, '2025', 2.5, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  (11, '9M2026', 2.6, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20');

-- The credit ratings at the end of 2025 (Relatório Integrado 2025, p357) and S&P's upgrade of 2 February 2026 (p457)
create or replace table REN_FIN_NOTACOES (ORD int, AGENCIA string, NOTACAO string, PERSPETIVA string, DESDE string, URL string);
insert into REN_FIN_NOTACOES values
  (1, 'Fitch', 'BBB (emitente); BBB+ (dívida sénior não garantida)', 'estável', 'fim de 2025', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=357'),
  (2, 'Moody''s', 'Baa2', 'estável', 'fim de 2025', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=357'),
  (3, 'S&P', 'BBB+ (era BBB no fim de 2025)', 'estável', '2 de fevereiro de 2026', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=457');

-- ---------- Internacional: the acquisitions in Chile (Relatório Integrado 2025, p81) ----------
create or replace table REN_INT_AQUISICOES (DIA date, PRECISAO string, EMPRESA string, ATIVO string, MEUR float, URL string);
insert into REN_INT_AQUISICOES values
  ('2017-02-01', 'mes', 'Electrogas', 'Participação de 42,5% na Electrogas', 169, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=81'),
  ('2019-10-01', 'dia', 'Transemel', 'Transemel (100%)', 155, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=81'),
  ('2025-04-21', 'dia', 'Transemel', 'Tensa (100%)', 58, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=81'),
  ('2025-09-29', 'dia', 'Transemel', 'Portfólio de ativos de transmissão', 61, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=81');

-- The international EBITDA of 2025 and 2024, line by line (p351, M€; costs negative): Transemel, Tensa and Electrogas
create or replace table REN_INT_EBITDA (ORD int, RUBRICA string, V2025 float, V2024 float, URL string);
insert into REN_INT_EBITDA values
  (1, 'Proveitos de Transporte de Energia Elétrica', 23.3, 15.5, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  (2, 'Outros proveitos', 10.1, 11.4, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  (3, 'TPE (capitalizados no Investimento)', 1.5, 1.3, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  (4, 'OPEX', -9.2, -5.3, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  (5, 'Provisões', -0.1, -0.6, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  (6, 'Imparidades', 0, 0, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351');

-- Chile from January to September (9M26 results report p17, M€; Electrogas at 100%)
create or replace table REN_INT_CHILE_9M (ORD int, EMPRESA string, INDICADOR string, V9M25 float, V9M26 float, URL string);
insert into REN_INT_CHILE_9M values
  (1, 'Transemel e Tensa', 'Receitas', 16.7, 23.1, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  (2, 'Transemel e Tensa', 'EBITDA', 11.1, 17.4, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  (3, 'Electrogas', 'Receitas', 34.2, 34.7, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  (4, 'Electrogas', 'EBITDA', 30.7, 30.8, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17');

-- Who owns Electrogas (p83) and Hidroeléctrica de Cahora Bassa (p84), %
create or replace table REN_INT_ACIONISTAS (EMPRESA string, ORD int, ACIONISTA string, PCT float, URL string);
insert into REN_INT_ACIONISTAS values
  ('Electrogas', 1, 'REN', 42.5, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=81'),
  ('Electrogas', 2, 'Colbún', 42.5, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=83'),
  ('Electrogas', 3, 'ENAP', 15, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=83'),
  ('HCB', 1, 'Estado moçambicano', 85, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('HCB', 2, 'REN', 7.5, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('HCB', 3, 'Cidadãos, empresas e instituições moçambicanas', 4, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('HCB', 4, 'Ações próprias', 3.5, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84');

-- Electrogas and Cahora Bassa year by year, from the notes to the accounts (thousands of euros) and the profiles (GWh)
create or replace table REN_INT_SERIES (EMPRESA string, INDICADOR string, ANO int, VALOR float, UNIDADE string, URL string);
insert into REN_INT_SERIES values
  ('Electrogas', 'Valor escriturado da participação', 2024, 167404, 'milhares de €', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('Electrogas', 'Valor escriturado da participação', 2025, 146017, 'milhares de €', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('Electrogas', 'Valor escriturado da participação', 2023, 157256, 'milhares de €', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=350'),
  ('Electrogas', 'Resultado apropriado pela REN', 2023, 12154, 'milhares de €', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=350'),
  ('Electrogas', 'Resultado apropriado pela REN', 2024, 11392, 'milhares de €', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('Electrogas', 'Resultado apropriado pela REN', 2025, 10972, 'milhares de €', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('Electrogas', 'Dividendos atribuídos', 2023, 15729, 'milhares de €', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=351'),
  ('Electrogas', 'Dividendos atribuídos', 2024, 11289, 'milhares de €', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=419'),
  ('Electrogas', 'Dividendos atribuídos', 2025, 13028, 'milhares de €', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=455'),
  ('HCB', 'Justo valor da participação', 2023, 51410, 'milhares de €', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=361'),
  ('HCB', 'Justo valor da participação', 2024, 44920, 'milhares de €', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=429'),
  ('HCB', 'Justo valor da participação', 2025, 37837, 'milhares de €', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=427'),
  ('HCB', 'Dividendos', 2023, 4534, 'milhares de €', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=363'),
  ('HCB', 'Dividendos', 2024, 7891, 'milhares de €', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=431'),
  ('HCB', 'Dividendos', 2025, 7689, 'milhares de €', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=431'),
  ('HCB', 'Produção', 2024, 15754, 'GWh', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=85'),
  ('HCB', 'Produção', 2025, 10921, 'GWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84');

-- The seven concessions awarded to Transemel from 2022 to 2025 (p82): eight substations, a line and an extension
create or replace table REN_INT_CONCESSOES (ORD int, NOME string, TIPO string, URL string);
insert into REN_INT_CONCESSOES values
  (1, 'Buenavista', 'Subestação', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  (2, 'Buli', 'Subestação', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  (3, 'Las Delicias', 'Subestação', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  (4, 'Coiquén', 'Subestação', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  (5, 'Llolleo', 'Subestação', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  (6, 'Nos', 'Subestação', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  (7, 'Valentín Letelier', 'Subestação', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  (8, 'Schwager', 'Subestação', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  (9, 'Linha de transmissão de cerca de oito quilómetros', 'Linha', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  (10, 'Expansão da subestação de Calama', 'Expansão', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82');

-- ---------- Sustentabilidade: emissions by scope (Relatório Integrado 2025, pp181-186; market-based, with Guarantees of Origin) ----------
create or replace table REN_SUS_EMISSOES (ANO int, AMBITO1 float, AMBITO2 float, AMBITO2_SEM_GO float, GARANTIAS_ORIGEM float, AMBITOS12 float,
  AMBITO3 float, TOTAL float, URL string);
insert into REN_SUS_EMISSOES values
  (2023, 30377, 112248, 112248, null, 142625, 72273, 214898, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=181'),
  (2024, 40361, 71507, 71701, 194, 111869, 65951, 177820, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=181'),
  (2025, 31680, 79182, 89198, 10016, 110862, 64810, 175672, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=181');

-- The 2030 targets as the report's table gives them (p179): base year and value, target, 2025, and 2025 against the base (%).
create or replace table REN_SUS_METAS (ORD int, COMPROMISSO string, REDUCAO_PCT float, ANO_BASE int, BASE float, META float, VALOR_2025 float,
  STATUS_PCT float, ANO_META int, URL string);
insert into REN_SUS_METAS values
  (1, 'Âmbitos 1 e 2', -60, 2019, 258725, 103490, 110862, -57, 2030, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  (2, 'SF6', -50, 2023, 2063, 1032, 1435, -30, 2030, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  (3, 'Metano (CH4)', -30, 2023, 11170, 5585, 16334, 46, 2030, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  (4, 'Âmbito 3', -30, 2021, 91711, 64190, 64810, -29, 2030, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179');

-- The commitments table of the strategy chapter (p92): the 2025 column and the progress towards each target, as printed.
create or replace table REN_SUS_COMPROMISSOS (ORD int, COMPROMISSO string, ANO_BASE string, ANO_META string, EM_2025 string, DESEMPENHO string, URL string);
insert into REN_SUS_COMPROMISSOS values
  (1, 'Redução das emissões de âmbito 1 e 2 em 60%', '2019', '2030', '-1%', '95%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (2, 'Redução das emissões de âmbito 3 em 30%', '2021', '2030', '-2%', '97%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (3, 'Atingir a neutralidade carbónica das operações', null, '2040', 'On track', 'On track', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (4, 'Eletrificação de 80% da frota', null, '2030', '64%', '80%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (5, 'Redução das emissões de SF6 em 50%', '2023', '2030', '17%', '28%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (6, 'Redução das emissões de CH4 em 30%', '2023', '2030', '-32%', '0%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (7, 'Instalação de 15 MW de capacidade renovável para autoconsumo', null, '2030', '0,4 MW', '33%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (8, 'Contratação de 50% do volume a fornecedores alinhados com o SBTi', null, '2030', '46%', '92%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (9, 'Ter mais de 1/3 das posições de gestão de primeira linha ocupadas por mulheres', null, '2030', '40%', '✓', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (10, 'Ter 100% dos colaboradores com formação ESG', null, '2030', '99,5%', '99,5%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (11, 'Investir 2 M€ em formação', '2024', '2027', '0,65 M€', '67%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (12, 'Permanecer no 1.º escalão de satisfação dos colaboradores', null, null, '✓', '✓', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (13, 'Investir 3 M€ nas comunidades', '2024', '2027', '0,7 M€', '43%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (14, 'Implementar objetivos de sustentabilidade como uma métrica de desempenho para todos os colaboradores', null, null, '✓', '✓', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  (15, 'Garantir 100% de dívida verde', null, '2030', 'On track', 'On track', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92');

-- Methane from the gas infrastructures, by company (p185), tCO2eq.
create or replace table REN_SUS_METANO (EMPRESA string, ANO int, TCO2 float, URL string);
insert into REN_SUS_METANO values
  ('REN Gasodutos', 2023, 3284, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('REN Gasodutos', 2024, 5533, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('REN Gasodutos', 2025, 2361, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('REN Armazenagem', 2023, 453, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('REN Armazenagem', 2024, 785, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('REN Armazenagem', 2025, 948, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('REN Atlântico', 2023, 222, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('REN Atlântico', 2024, 927, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('REN Atlântico', 2025, 242, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('REN Portgás', 2023, 7211, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('REN Portgás', 2024, 16789, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('REN Portgás', 2025, 12783, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185');

-- SF6 (pp183-184): emissions in tCO2eq, the installed mass and the leak rate.
create or replace table REN_SUS_SF6 (ANO int, TCO2 float, MASSA_TON float, TAXA_FUGA_PCT float, URL string);
insert into REN_SUS_SF6 values
  (2023, 2063, 73.2, 0.12, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=184'),
  (2024, 1224, 74.7, 0.065, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=184'),
  (2025, 1435, 75.9, 0.075, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=184');

-- Energy (pp188-191): the total, the losses in the electricity transmission network, the consumption without those losses and
-- without REN's own renewable production (the chart of p191, since 2021), and the renewable share, MWh.
create or replace table REN_SUS_ENERGIA (ANO int, TOTAL_MWH float, PERDAS_MWH float, SEM_PERDAS_MWH float, RENOVAVEL_PCT float, URL string);
insert into REN_SUS_ENERGIA values
  (2021, null, null, 216142, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=191'),
  (2022, null, null, 201370, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=191'),
  (2023, 1201527, 1014960, 186224, 55, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=189'),
  (2024, 1280746, 1104414, 173018, 64, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=189'),
  (2025, 1306693, 1143761, 158778, 66, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=189');

-- Water consumed (RI25 p219; 2022, the base year of the target, from RI24 p194), m3.
create or replace table REN_SUS_AGUA (ANO int, CONSUMO_M3 float, URL string);
insert into REN_SUS_AGUA values
  (2022, 21952, 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=194'),
  (2023, 21193, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=219'),
  (2024, 17328, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=219'),
  (2025, 16693, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=219');

-- The EU Taxonomy: the aligned share of turnover, CAPEX and OPEX (RI25 p237; 9M from the 9M26 report, p23).
create or replace table REN_SUS_TAXONOMIA (PERIODO string, ORD int, KPI string, ALINHADO_PCT float, URL string);
insert into REN_SUS_TAXONOMIA values
  ('2024', 1, 'Volume de negócios', 67.1, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('2024', 2, 'CAPEX', 87.7, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('2024', 3, 'OPEX', 67.8, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('2025', 1, 'Volume de negócios', 67.5, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('2025', 2, 'CAPEX', 77.2, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('2025', 3, 'OPEX', 69.6, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('9M2025', 1, 'Volume de negócios', 67.0, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('9M2025', 2, 'CAPEX', 89.7, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('9M2025', 3, 'OPEX', 67.5, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('9M2026', 1, 'Volume de negócios', 69.6, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('9M2026', 2, 'CAPEX', 85.0, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('9M2026', 3, 'OPEX', 69.8, 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23');

-- ESG ratings and recognitions of 2025 (RI25 pp13, 14, 88 and 171).
create or replace table REN_SUS_NOTACOES (ORD int, ENTIDADE string, NOTACAO string, NOTA string, URL string);
insert into REN_SUS_NOTACOES values
  (1, 'S&P Global, Corporate Sustainability Assessment', '78 pontos', 'Mais 15 pontos do que em 2024', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  (2, 'CDP Climate Change', 'A', 'A pontuação máxima', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  (3, 'MSCI ESG', 'AAA', 'A pontuação máxima', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  (4, 'ISS ESG', 'Prime', null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  (5, 'CDP Supplier Engagement', 'A', null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=13'),
  (6, 'OGMP 2.0', 'Gold Standard Reporting', 'Pelo quinto ano consecutivo, com um nível médio de 4,9 em 5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=171');

-- ---------- Pessoas e segurança: the people of the group at the end of each year (Relatório Integrado 2025, pp248-274) ----------
create or replace table REN_PES_SERIES (INDICADOR string, ANO int, VALOR float, UNIDADE string, URL string);
insert into REN_PES_SERIES values
  ('Colaboradores', 2023, 748, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('Colaboradores', 2024, 775, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('Colaboradores', 2025, 792, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('Homens', 2023, 560, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('Homens', 2024, 581, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('Homens', 2025, 593, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('Mulheres', 2023, 188, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('Mulheres', 2024, 194, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('Mulheres', 2025, 199, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('Idade média', 2023, 45.5, 'anos', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=250'),
  ('Idade média', 2024, 44.8, 'anos', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=250'),
  ('Idade média', 2025, 44.7, 'anos', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=250'),
  ('Antiguidade média', 2023, 16.5, 'anos', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=250'),
  ('Antiguidade média', 2024, 15.6, 'anos', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=250'),
  ('Antiguidade média', 2025, 15.1, 'anos', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=250'),
  ('Taxa de rotatividade', 2023, 6.8, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('Taxa de rotatividade', 2024, 7.7, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('Taxa de rotatividade', 2025, 6.3, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('Taxa de saídas voluntárias', 2023, 2.7, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('Taxa de saídas voluntárias', 2024, 2.3, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('Taxa de saídas voluntárias', 2025, 2.2, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('Taxa de novas contratações', 2023, 8.7, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('Taxa de novas contratações', 2024, 9.4, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('Taxa de novas contratações', 2025, 7.3, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('Taxa de absentismo', 2023, 2.0, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=274'),
  ('Taxa de absentismo', 2024, 1.9, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=274'),
  ('Taxa de absentismo', 2025, 2.1, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=274'),
  ('Colaboradores em áreas STEM', 2023, 393, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=252'),
  ('Colaboradores em áreas STEM', 2024, 423, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=252'),
  ('Colaboradores em áreas STEM', 2025, 437, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=252'),
  ('Horas de formação', 2023, 37726, 'h', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('Horas de formação', 2024, 36538, 'h', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('Horas de formação', 2025, 53340, 'h', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('Média de horas de formação', 2023, 50, 'h', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('Média de horas de formação', 2024, 47, 'h', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('Média de horas de formação', 2025, 67, 'h', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('Participações em formação', 2023, 5727, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('Participações em formação', 2024, 6346, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('Participações em formação', 2025, 7302, 'n.º', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262');

-- Training hours and the share of participations by area (p263). The four areas of 2025 add up to 56 340 h, the total by gender
-- (p262) is 53 340 h: the pages show both.
create or replace table REN_PES_FORMACAO_AREAS (ORD int, AREA string, ANO int, HORAS float, PCT_PARTICIPANTES float, URL string);
insert into REN_PES_FORMACAO_AREAS values
  (1, 'Cultura REN', 2023, 7686, 44, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  (1, 'Cultura REN', 2024, 4129, 20, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  (1, 'Cultura REN', 2025, 8552, 37, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  (2, 'Gestão e liderança', 2023, 4052, 12, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  (2, 'Gestão e liderança', 2024, 5411, 21, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  (2, 'Gestão e liderança', 2025, 4235, 8, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  (3, 'Digital e inovação', 2023, 2715, 14, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  (3, 'Digital e inovação', 2024, 5760, 29, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  (3, 'Digital e inovação', 2025, 4694, 23, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  (4, 'Técnica', 2023, 23273, 30, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  (4, 'Técnica', 2024, 21239, 30, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  (4, 'Técnica', 2025, 38859, 32, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263');

-- The frequency and severity indices (p273, charts read on the rendered page; 2024 corrected by REN): accidents and lost days per
-- million hours worked.
create or replace table REN_PES_SEGURANCA (GRUPO string, ANO int, INDICE_FREQUENCIA float, INDICE_GRAVIDADE float, URL string);
insert into REN_PES_SEGURANCA values
  ('Colaboradores REN', 2023, 1.8, 89.5, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('Colaboradores REN', 2024, 0.0, 0.0, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('Colaboradores REN', 2025, 0.7, 5.2, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('Prestadores de serviços', 2023, 7.6, 404.3, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('Prestadores de serviços', 2024, 5.5, 184.3, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('Prestadores de serviços', 2025, 5.1, 233.8, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('Global REN', 2023, 5.9, 315.2, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('Global REN', 2024, 3.9, 131.2, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('Global REN', 2025, 3.8, 165.1, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273');

-- The 2025 table of work accidents (p272): people, hours worked, fatal and lost-time accidents and lost days, by gender.
create or replace table REN_PES_ACIDENTES (ORD int, GRUPO string, HOMENS int, MULHERES int, HORAS_HOMENS float, HORAS_MULHERES float, MORTAIS int,
  NAO_MORTAIS int, DIAS_PERDIDOS int, URL string);
insert into REN_PES_ACIDENTES values
  (1, 'Colaboradores REN', 593, 199, 1022510, 325611, 0, 2, 7, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  (2, 'Prestadores de serviços', 1375, 136, 2853285, 282966, 0, 24, 734, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272');

-- ---------- Telecomunicações · RENTELECOM (Relatório Integrado 2025, pp12 and 77-78) ----------
create or replace table REN_TEL_RECEITAS (ORD int, MERCADO string, PCT float, URL string);
insert into REN_TEL_RECEITAS values
  (1, 'Operadores de telecomunicações', 58, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  (2, 'Mercado empresarial', 42, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78');

-- The changes in 2025 against 2024 that REN gives for the turnover and each service line (projects and maintenance: kept).
create or replace table REN_TEL_VARIACOES (ORD int, SERVICO string, VAR_PCT float, URL string);
insert into REN_TEL_VARIACOES values
  (1, 'Volume de negócios', -3, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  (2, 'Centros de dados', -2, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  (3, 'Aluguer de fibras óticas', -7, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  (4, 'Aluguer de circuitos', -10, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78');

-- ---------- Compras e fornecedores (Relatório Integrado 2025, pp280 and 294-295) ----------
create or replace table REN_COM_ANOS (ANO int, VOLUME float, VOLUME_DC float, PROCESSOS int, PROCESSOS_DC int, QUALIFICACOES int, QUALIFICADOS int, URL string);
insert into REN_COM_ANOS values
  (2023, 474, 445, 1303, 330, 254, 176, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  (2024, 522, 492, 1428, 372, 245, 160, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  (2025, 389, 348, 1315, 383, 250, 164, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294');

create or replace table REN_COM_NIVEIS (NIVEL int, PCT float, PERFIL string, URL string);
insert into REN_COM_NIVEIS values
  (1, 16, 'Pequenas empresas nacionais, de valor reduzido', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=295'),
  (2, 71, 'Empresas nacionais e europeias, de valor médio ou elevado', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=295'),
  (3, 13, 'Multinacionais e grandes empreiteiros ibéricos, de valor muito elevado', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=295');

-- ---------- Regulação: ERSE's allowed revenues and tariffs for REN's activities (electricity 2026, gas year 2025-2026) ----------
create or replace table REN_REG_PROVEITOS (ORD int, SETOR string, ATIVIDADE string, EMPRESA string, ANTERIOR float, ATUAL float, PERIODO_ANTERIOR string,
  PERIODO_ATUAL string, URL string);
insert into REN_REG_PROVEITOS values
  (1, 'Eletricidade', 'Transporte de energia elétrica', 'REN', 372057, 370662, '2025', '2026', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=98'),
  (2, 'Eletricidade', 'Gestão global do sistema', 'REN', 287213, 314617, '2025', '2026', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=73'),
  (3, 'Gás', 'Transporte de gás', 'REN Gasodutos', 78521, 76672, '2024-2025', '2025-2026', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=131'),
  (4, 'Gás', 'Gestão técnica global do sistema', 'REN Gasodutos', 20859, 21585, '2024-2025', '2025-2026', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=123'),
  (5, 'Gás', 'Terminal de GNL', 'REN Atlântico', 32521, 31923, '2024-2025', '2025-2026', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=100'),
  (6, 'Gás', 'Armazenamento subterrâneo', 'REN Armazenagem', 14945, 13940, '2024-2025', '2025-2026', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=110'),
  (7, 'Gás', 'Distribuição de gás', 'REN Portgás', 63055, 70147, '2024-2025', '2025-2026', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=248');

-- The change in each tariff of REN's infrastructures and in the access tariffs, as ERSE publishes them (%).
create or replace table REN_REG_TARIFAS (ORD int, SETOR string, TIPO string, TARIFA string, VAR_PCT float, PERIODO string, URL string);
insert into REN_REG_TARIFAS values
  (1, 'Eletricidade', 'Infraestrutura', 'Uso da Rede de Transporte', 1.9, '2026', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=32'),
  (2, 'Eletricidade', 'Infraestrutura', 'Uso Global do Sistema', -5.0, '2026', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=32'),
  (3, 'Gás', 'Infraestrutura', 'Uso da Rede de Transporte', 6.4, '2025-2026', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=20'),
  (4, 'Gás', 'Infraestrutura', 'Uso do Terminal de GNL', 8.3, '2025-2026', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=20'),
  (5, 'Gás', 'Infraestrutura', 'Uso do Armazenamento Subterrâneo', 8.3, '2025-2026', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=20'),
  (6, 'Gás', 'Infraestrutura', 'Uso Global do Sistema', 45.2, '2025-2026', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=20'),
  (7, 'Eletricidade', 'Acesso', 'MAT', -2.9, '2026', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=30'),
  (8, 'Eletricidade', 'Acesso', 'AT', -0.8, '2026', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=30'),
  (9, 'Eletricidade', 'Acesso', 'MT', 1.8, '2026', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=30'),
  (10, 'Eletricidade', 'Acesso', 'BTE', 2.7, '2026', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=30'),
  (11, 'Eletricidade', 'Acesso', 'BTN', 3.5, '2026', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=30'),
  (12, 'Gás', 'Acesso', 'AP', 23.0, '2025-2026', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=18'),
  (13, 'Gás', 'Acesso', 'MP e BP>', 11.4, '2025-2026', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=18'),
  (14, 'Gás', 'Acesso', 'BP<', 8.5, '2025-2026', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=18');

-- Guarantees of origin (1 GO = 1 MWh) in the EEGO's monthly statistics workbook (November 2026 edition): each flow by
-- year of the transaction (and the issuance by month of production), and the issuance by technology. 2026 runs to the end of November.
create or replace table REN_GO_FLUXOS (ORD number, FLUXO varchar, ANO number, GO number);
insert into REN_GO_FLUXOS values
  (1, 'Emissão', 2024, 37519842),
  (1, 'Emissão', 2025, 34785542),
  (1, 'Emissão', 2026, 33833181),
  (2, 'Importação', 2024, 16966079),
  (2, 'Importação', 2025, 16605961),
  (2, 'Importação', 2026, 11373417),
  (3, 'Exportação', 2024, 34455326),
  (3, 'Exportação', 2025, 33140328),
  (3, 'Exportação', 2026, 25770828),
  (4, 'Transferência para a DGEG', 2024, 23735181),
  (4, 'Transferência para a DGEG', 2025, 16613229),
  (4, 'Transferência para a DGEG', 2026, 15720500),
  (5, 'Transferência para o CUR', 2024, 2145251),
  (5, 'Transferência para o CUR', 2025, 2056593),
  (5, 'Transferência para o CUR', 2026, 1695647),
  (6, 'Transferência entre outras contas', 2024, 34317269),
  (6, 'Transferência entre outras contas', 2025, 31769133),
  (6, 'Transferência entre outras contas', 2026, 25129923),
  (7, 'Cancelamento pelo CUR', 2024, 404160),
  (7, 'Cancelamento pelo CUR', 2025, 998100),
  (7, 'Cancelamento pelo CUR', 2026, 854744),
  (8, 'Cancelamento por outros titulares', 2024, 14850689),
  (8, 'Cancelamento por outros titulares', 2025, 16066766),
  (8, 'Cancelamento por outros titulares', 2026, 17443789),
  (9, 'Expiradas', 2024, 911572),
  (9, 'Expiradas', 2025, 469882),
  (9, 'Expiradas', 2026, 552974),
  (10, 'Emissão pelo mês de produção', 2024, 36667478),
  (10, 'Emissão pelo mês de produção', 2025, 36014873),
  (10, 'Emissão pelo mês de produção', 2026, 29855265);

create or replace table REN_GO_TECNOLOGIAS (ORD number, TECNOLOGIA varchar, ANO number, GO number);
insert into REN_GO_TECNOLOGIAS values
  (1, 'Solar', 2024, 4161150),
  (1, 'Solar', 2025, 5534256),
  (1, 'Solar', 2026, 5944785),
  (2, 'Eólica', 2024, 14099171),
  (2, 'Eólica', 2025, 13330580),
  (2, 'Eólica', 2026, 12785058),
  (3, 'Hídrica', 2024, 14924609),
  (3, 'Hídrica', 2025, 12320668),
  (3, 'Hídrica', 2026, 11858500),
  (4, 'Biomassa, biogás e outras renováveis', 2024, 2984893),
  (4, 'Biomassa, biogás e outras renováveis', 2025, 2520214),
  (4, 'Biomassa, biogás e outras renováveis', 2026, 2359094),
  (5, 'Cogeração fóssil', 2024, 1350019),
  (5, 'Cogeração fóssil', 2025, 1079824),
  (5, 'Cogeração fóssil', 2026, 885744);

-- ---------- Published figures, with the words and the page of the document they come from ----------
create or replace table REN_EMP_SOURCES (ID string, TITLE string, PUBLISHER string, PUBLISHED string, URL string);
insert into REN_EMP_SOURCES values
  ('RI25', 'Relatório Integrado 2025', 'REN', 'março de 2026', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf'),
  ('RI24', 'Relatório Integrado 2024', 'REN', 'março de 2025', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf'),
  ('R9M26', 'Results report 9M26', 'REN', '12 de novembro de 2026', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf'),
  ('N9M26', '9M2026: Consumo elétrico recorde em Portugal e concretização do regresso do Estado ao capital da REN', 'REN', '11 de novembro de 2026', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren'),
  ('ERSE_EE_PROV26', 'Proveitos permitidos e ajustamentos para 2026 das empresas reguladas do setor elétrico', 'ERSE', 'Dezembro de 2025', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf'),
  ('ERSE_EE_TAR26', 'Tarifas e preços para a energia elétrica e outros serviços em 2026 e parâmetros para o período de regulação 2026-2029', 'ERSE', 'Dezembro de 2025', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf'),
  ('ERSE_GAS_PROV2526', 'Proveitos permitidos e ajustamentos para o ano gás 2025-2026 das empresas reguladas do setor do gás', 'ERSE', 'Junho de 2025', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf'),
  ('ERSE_GAS_TAR2526', 'Tarifas e preços de gás para o ano gás 2025-2026', 'ERSE', 'Junho de 2025', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf'),
  ('EEGO_STAT', 'Estatística mensal da EEGO, novembro de 2026 (ficheiro Excel)', 'REN · Entidade Emissora de Garantias de Origem', '2 de dezembro de 2026', 'https://eego.ren.pt/EEGO/Statistics'),
  ('ENSE_EEGO25', 'Relatório de fiscalização da atividade da EEGO de 2025', 'ENSE', 'Junho de 2026', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf'),
  ('ENSE_EEGO24', 'Relatório de fiscalização anual de 2024 à EEGO', 'ENSE', 'Outubro de 2025', 'https://www.ense-epe.pt/wp-content/uploads/2025/10/Relatorio_EEGO_2024.pdf'),
  ('AIB_AR25', 'AIB Annual Report 2025', 'Association of Issuing Bodies', 'Junho de 2026', 'https://www.aib-net.org/sites/default/files/assets/aib/AIB%20Annual%20Report%20full%20version%202025%20Final_June%202026.pdf'),
  ('AIB_RM25', 'European Residual Mixes 2025', 'Association of Issuing Bodies', 'Maio de 2026', 'https://www.aib-net.org/sites/default/files/assets/eecs/Residual%20Mix/AIB_2025_Residual_Mix_Final%20Results_%2026052026.pdf');

-- Chart readings (a table's or a chart's numbers, as printed on the page) are joined with «;» in QUOTE. The liquidity
-- footnote of the 9M26 report's p20 is printed on the page but is not in the PDF's text layer: read on the rendered page.
-- So were the safety indices of the Relatório Integrado 2025 (charts, p273), the training investment per employee (p263),
-- the fatal accidents (p272, printed as «-») and a few cells of the commitments (p92) and 9M26 ESG (p23) tables.
create or replace table REN_EMP_PUBLISHED_FACTS (ID string, PAGINA string, NOME string, VALOR float, UNIDADE string, QUOTE string, URL string);
insert into REN_EMP_PUBLISHED_FACTS values
  ('FIN_EBITDA_2025', 'financas', 'EBITDA do Grupo REN em 2025', 516.1, 'M€', 'EBITDA 516,1 506,1 514,0 2,0%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_EBITDA_2024', 'financas', 'EBITDA do Grupo REN em 2024', 506.1, 'M€', 'EBITDA 516,1 506,1 514,0 2,0%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_EBITDA_2023', 'financas', 'EBITDA do Grupo REN em 2023', 514, 'M€', 'EBITDA 516,1 506,1 514,0 2,0%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_EBITDA_VAR', 'financas', 'Variação do EBITDA de 2025 face a 2024', 2, '%', 'EBITDA 516,1 506,1 514,0 2,0%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RL_2025', 'financas', 'Resultado líquido do Grupo REN em 2025', 159.8, 'M€', 'Em 2025, o resultado líquido do Grupo REN ascendeu a 159,8 milhões de euros, o que representa um aumento de 7,3 milhões de euros (+4,8%) face ao ano anterior.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=347'),
  ('FIN_RL_VAR', 'financas', 'Variação do resultado líquido de 2025 face a 2024', 4.8, '%', 'Em 2025, o resultado líquido do Grupo REN ascendeu a 159,8 milhões de euros, o que representa um aumento de 7,3 milhões de euros (+4,8%) face ao ano anterior.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=347'),
  ('FIN_RL_2024', 'financas', 'Resultado líquido do Grupo REN em 2024', 152.5, 'M€', 'Resultado líquido 159,8 152,5 149,2', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RL_2023', 'financas', 'Resultado líquido do Grupo REN em 2023', 149.2, 'M€', 'Resultado líquido 159,8 152,5 149,2', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RLR_2025', 'financas', 'Resultado líquido recorrente em 2025', 159.6, 'M€', 'Resultado líquido recorrente 159,6 147,4 143,6 8,2%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RLR_2024', 'financas', 'Resultado líquido recorrente em 2024', 147.4, 'M€', 'Resultado líquido recorrente 159,6 147,4 143,6 8,2%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RLR_2023', 'financas', 'Resultado líquido recorrente em 2023', 143.6, 'M€', 'Resultado líquido recorrente 159,6 147,4 143,6 8,2%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RLR_VAR', 'financas', 'Variação do resultado líquido recorrente de 2025 face a 2024', 8.2, '%', 'Resultado líquido recorrente 159,6 147,4 143,6 8,2%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RF_2025', 'financas', 'Resultado financeiro em 2025', -44.5, 'M€', 'Resultado financeiro -44,5 -61,2 -40,6 27,4%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RF_2024', 'financas', 'Resultado financeiro em 2024', -61.2, 'M€', 'Resultado financeiro -44,5 -61,2 -40,6 27,4%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RF_2023', 'financas', 'Resultado financeiro em 2023', -40.6, 'M€', 'Resultado financeiro -44,5 -61,2 -40,6 27,4%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_PONTE_EBITDA', 'financas', 'Efeito do EBITDA no resultado líquido de 2025, face a 2024', 10, 'M€', 'o aumento em 10,0 milhões de euros no EBITDA do Grupo', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=347'),
  ('FIN_PONTE_RF', 'financas', 'Efeito do resultado financeiro no resultado líquido de 2025', 16.8, 'M€', 'o aumento do resultado financeiro em 16,8 milhões de euros (+27,4%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=347'),
  ('FIN_PONTE_DEP', 'financas', 'Efeito das depreciações e amortizações no resultado líquido de 2025', -12.3, 'M€', 'o aumento de 12,3 milhões de euros nas depreciações e amortizações', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=347'),
  ('FIN_PONTE_IMP', 'financas', 'Efeito do imposto sobre o rendimento no resultado líquido de 2025', -1.4, 'M€', 'o aumento de 1,4 milhões de euros no imposto sobre o rendimento (+9,3%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=347'),
  ('FIN_PONTE_CESE', 'financas', 'Efeito da CESE no resultado líquido de 2025', -5.8, 'M€', 'o aumento da Contribuição Extraordinária sobre o Setor Energético (CESE) em 5,8 milhões de euros', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_CESE_2025', 'financas', 'Contribuição Extraordinária sobre o Setor Energético em 2025', 28.5, 'M€', 'Assim, os resultados de 2025 refletem o valor da CESE de 28,5 milhões de euros (22,7 milhões de euros em 2024).', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_CESE_2024', 'financas', 'Contribuição Extraordinária sobre o Setor Energético em 2024', 22.7, 'M€', 'Assim, os resultados de 2025 refletem o valor da CESE de 28,5 milhões de euros (22,7 milhões de euros em 2024).', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_EBITDA_DOM', 'financas', 'EBITDA do negócio doméstico em 2025', 490.5, 'M€', 'No ano de 2025, o EBITDA do negócio doméstico atingiu os 490,5 milhões de euros, o que representa um crescimento de 1,4% (+6,7 milhões de euros) em comparação com o ano anterior.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  ('FIN_EBITDA_DOM_VAR', 'financas', 'Variação do EBITDA do negócio doméstico em 2025', 1.4, '%', 'No ano de 2025, o EBITDA do negócio doméstico atingiu os 490,5 milhões de euros, o que representa um crescimento de 1,4% (+6,7 milhões de euros) em comparação com o ano anterior.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  ('FIN_EBITDA_INT', 'financas', 'EBITDA dos negócios internacionais em 2025', 25.6, 'M€', 'Os negócios internacionais contribuíram com 25,6 milhões de euros para o EBITDA do Grupo, mais 3,3 milhões de euros (+14,6%) quando comparado com o ano anterior', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  ('FIN_EBITDA_GD', 'financas', 'EBITDA da distribuição de gás em 2025', 49.3, 'M€', 'o negócio de distribuição de gás contribuiu com um EBITDA de 49,3 milhões de euros', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=350'),
  ('FIN_EBITDA_9M26', 'financas', 'EBITDA de janeiro a setembro de 2026', 422.9, 'M€', 'O EBITDA atingiu 422,9M€ , um crescimento de 10,2% face ao mesmo período do ano anterior', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren'),
  ('FIN_EBITDA_9M26_VAR', 'financas', 'Variação do EBITDA de janeiro a setembro de 2026', 10.2, '%', 'O EBITDA atingiu 422,9M€ , um crescimento de 10,2% face ao mesmo período do ano anterior', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren'),
  ('FIN_EBITDA_9M25', 'financas', 'EBITDA de janeiro a setembro de 2025', 383.6, 'M€', 'EBITDA +€ 39.2M Financial Results (+10.2%) €422.9M 9M26 €383.6M 9M25', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=8'),
  ('FIN_RL_9M26', 'financas', 'Resultado líquido de janeiro a setembro de 2026', 139.3, 'M€', 'O resultado líquido atingiu 139,3M€ , um aumento de 34,1% face aos primeiros nove meses de 2025.', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren'),
  ('FIN_RL_9M26_VAR', 'financas', 'Variação do resultado líquido de janeiro a setembro de 2026', 34.1, '%', 'O resultado líquido atingiu 139,3M€ , um aumento de 34,1% face aos primeiros nove meses de 2025.', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren'),
  ('FIN_RL_9M25', 'financas', 'Resultado líquido de janeiro a setembro de 2025', 103.9, 'M€', '+€ 35.4M (+34.1 %) €139.3M 9M26 €103.9M 9M25', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=8'),
  ('FIN_RF_9M26', 'financas', 'Resultado financeiro de janeiro a setembro de 2026', -42.4, 'M€', '- € 3.0M Net Profit (-7.5 %) - €42.4M 9M26 - €39.4M 9M25', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=8'),
  ('FIN_RF_9M25', 'financas', 'Resultado financeiro de janeiro a setembro de 2025', -39.4, 'M€', '- € 3.0M Net Profit (-7.5 %) - €42.4M 9M26 - €39.4M 9M25', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=8'),
  ('FIN_RAB_2025', 'financas', 'RAB médio em 2025, a custos de referência', 3502.9, 'M€', 'RAB médio (a custos de referência) 3.502,9 3.509,5 3.547,8 -0,2%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RAB_2024', 'financas', 'RAB médio em 2024, a custos de referência', 3509.5, 'M€', 'RAB médio (a custos de referência) 3.502,9 3.509,5 3.547,8 -0,2%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RAB_2023', 'financas', 'RAB médio em 2023, a custos de referência', 3547.8, 'M€', 'RAB médio (a custos de referência) 3.502,9 3.509,5 3.547,8 -0,2%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RAB_VAR', 'financas', 'Variação do RAB médio de 2025 face a 2024', -0.2, '%', 'O RAB médio fixou-se nos 3.502,9 milhões de euros no final de 2025, uma redução de 6,6 milhões de euros (-0,2%) face ao ano anterior.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_RAB_9M26', 'financas', 'RAB médio de janeiro a setembro de 2026', 3455.3, 'M€', '€3,455.3M 9M26 €3,437.3M 9M25', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=8'),
  ('FIN_RAB_9M25', 'financas', 'RAB médio de janeiro a setembro de 2025', 3437.3, 'M€', '€3,455.3M 9M26 €3,437.3M 9M25', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=8'),
  ('FIN_RAB_EL_9M26', 'financas', 'RAB médio da eletricidade de janeiro a setembro de 2026', 2223.8, 'M€', '€2,223.8M AVERAGE; RAB 2 IV 9M25 : € 2,176.2 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=13'),
  ('FIN_RAB_EL_9M25', 'financas', 'RAB médio da eletricidade de janeiro a setembro de 2025', 2176.2, 'M€', 'RAB 2 IV 9M25 : € 2,176.2 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=13'),
  ('FIN_RAB_GT_9M26', 'financas', 'RAB médio do transporte de gás de janeiro a setembro de 2026', 730.9, 'M€', '€730.9M AVERAGE -€ 35.4M (- 4.6 %) RAB IV 9M25 : € 766.3 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=14'),
  ('FIN_RAB_GT_9M25', 'financas', 'RAB médio do transporte de gás de janeiro a setembro de 2025', 766.3, 'M€', '€730.9M AVERAGE -€ 35.4M (- 4.6 %) RAB IV 9M25 : € 766.3 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=14'),
  ('FIN_RAB_GD_9M26', 'financas', 'RAB médio da distribuição de gás de janeiro a setembro de 2026', 500.6, 'M€', '€500.6M AVERAGE +€ 5.7M (+1.2%) RAB IV 9M25 : € 494.9 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=15'),
  ('FIN_RAB_GD_9M25', 'financas', 'RAB médio da distribuição de gás de janeiro a setembro de 2025', 494.9, 'M€', '€500.6M AVERAGE +€ 5.7M (+1.2%) RAB IV 9M25 : € 494.9 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=15'),
  ('FIN_ROR_EL_9M26', 'financas', 'Retorno base do RAB da eletricidade, janeiro a setembro de 2026', 6.3, '%', '6.3% 1.05PP BASE ROR 3 9M25 : 5.2 %', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=13'),
  ('FIN_ROR_EL_9M25', 'financas', 'Retorno base do RAB da eletricidade, janeiro a setembro de 2025', 5.2, '%', '6.3% 1.05PP BASE ROR 3 9M25 : 5.2 %', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=13'),
  ('FIN_ROR_GT_9M26', 'financas', 'Retorno base do RAB do transporte de gás, janeiro a setembro de 2026', 5.4, '%', '5.4% 0.10PP -0.7 BASE ROR 9M25 : 5.3 %', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=14'),
  ('FIN_ROR_GT_9M25', 'financas', 'Retorno base do RAB do transporte de gás, janeiro a setembro de 2025', 5.3, '%', '5.4% 0.10PP -0.7 BASE ROR 9M25 : 5.3 %', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=14'),
  ('FIN_ROR_GD_9M26', 'financas', 'Retorno base do RAB da distribuição de gás, janeiro a setembro de 2026', 5.8, '%', '5.8% 0.10PP BASE ROR 9M25 : 5.7 %', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=15'),
  ('FIN_ROR_GD_9M25', 'financas', 'Retorno base do RAB da distribuição de gás, janeiro a setembro de 2025', 5.7, '%', '5.8% 0.10PP BASE ROR 9M25 : 5.7 %', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=15'),
  ('FIN_ROR_EL_PREMIO', 'financas', 'Retorno da eletricidade com prémio, janeiro a setembro de 2026', 7, '%', 'RoR for Electricity with premium was 7.0% (6.0% in 9M25)', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=13'),
  ('FIN_YIELD_9M26', 'financas', 'Rendimento médio das obrigações do Tesouro a 10 anos, janeiro a setembro de 2026', 3.41, '%', '9M25: 3.07% 9M 26: 3.41%', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=10'),
  ('FIN_YIELD_9M25', 'financas', 'Rendimento médio das obrigações do Tesouro a 10 anos, janeiro a setembro de 2025', 3.07, '%', '9M25: 3.07% 9M 26: 3.41%', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=10'),
  ('FIN_EBITDA_EL_9M26', 'financas', 'EBITDA da eletricidade de janeiro a setembro de 2026', 300.7, 'M€', '€ 36.3M (13.7%) 5.3 0.1 300.7 36.0 -4.5; 264.4', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=13'),
  ('FIN_EBITDA_EL_9M25', 'financas', 'EBITDA da eletricidade de janeiro a setembro de 2025', 264.4, 'M€', '€ 36.3M (13.7%) 5.3 0.1 300.7 36.0 -4.5; 264.4', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=13'),
  ('FIN_EBITDA_GT_9M26', 'financas', 'EBITDA do transporte de gás de janeiro a setembro de 2026', 82.4, 'M€', '€- 2.8M (- 3.2 %) 85.2; 82.4', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=14'),
  ('FIN_EBITDA_GT_9M25', 'financas', 'EBITDA do transporte de gás de janeiro a setembro de 2025', 85.2, 'M€', '€- 2.8M (- 3.2 %) 85.2; 82.4', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=14'),
  ('FIN_EBITDA_GD_9M26', 'financas', 'EBITDA da distribuição de gás de janeiro a setembro de 2026', 37.9, 'M€', '+€ 0.5M III (+1.5%) 0.2 0.6 37.9; 37.3', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=15'),
  ('FIN_EBITDA_GD_9M25', 'financas', 'EBITDA da distribuição de gás de janeiro a setembro de 2025', 37.3, 'M€', '+€ 0.5M III (+1.5%) 0.2 0.6 37.9; 37.3', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=15'),
  ('FIN_PROV_ATIVOS', 'financas', 'Proveitos de ativos do negócio doméstico em 2025', 218.5, 'M€', '1) Proveitos de Ativos 218,5 213,7 2,3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  ('FIN_PROV_TOTEX', 'financas', 'Proveitos de totex do negócio doméstico em 2025', 286.9, 'M€', '2) Proveitos de Totex 286,9 284,7 0,8%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  ('FIN_REM_RAB', 'financas', 'Remuneração do RAB nos proveitos de ativos de 2025', 73.7, 'M€', 'Remuneração do RAB 73,7 74,5 -1,0%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  ('FIN_INCENTIVO_ORT', 'financas', 'Incentivo à melhoria do desempenho técnico do ORT em 2025', 18, 'M€', 'Incentivo à melhoria do desempenho técnico do ORT 18,0 18,5 -2,7%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  ('FIN_EBITDA_DOM_2024', 'financas', 'EBITDA do negócio doméstico em 2024', 483.8, 'M€', '490,5 483,8 1,4% 1) Proveitos de Ativos 11) EBITDA (1+2+3+4+5+6-7-8-9-10)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=349'),
  ('FIN_DIVIDA_2025', 'financas', 'Dívida líquida no fim de 2025', 2520.6, 'M€', 'Dívida líquida 2.520,6 2.521,0 2.748,7 0,0%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_DIVIDA_2024', 'financas', 'Dívida líquida no fim de 2024', 2521, 'M€', 'Dívida líquida 2.520,6 2.521,0 2.748,7 0,0%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_DIVIDA_2023', 'financas', 'Dívida líquida no fim de 2023', 2748.7, 'M€', 'Dívida líquida 2.520,6 2.521,0 2.748,7 0,0%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_CUSTO_2025', 'financas', 'Custo médio da dívida em 2025', 2.5, '%', 'Custo médio da dívida; 2,5% 2,7% 2,5% -0,3 p.p.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_CUSTO_2024', 'financas', 'Custo médio da dívida em 2024', 2.7, '%', 'Custo médio da dívida; 2,5% 2,7% 2,5% -0,3 p.p.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_CUSTO_2023', 'financas', 'Custo médio da dívida em 2023', 2.5, '%', 'Custo médio da dívida; 2,5% 2,7% 2,5% -0,3 p.p.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=348'),
  ('FIN_DIVIDA_9M26', 'financas', 'Dívida líquida no fim de setembro de 2026', 2330.9, 'M€', 'A dívida líquida situou-se nos 2.330,9M€ , uma redução de 4,5% face a setembro de 2025.', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren'),
  ('FIN_DIVIDA_9M26_VAR', 'financas', 'Variação da dívida líquida face a setembro de 2025', -4.5, '%', 'A dívida líquida situou-se nos 2.330,9M€ , uma redução de 4,5% face a setembro de 2025.', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren'),
  ('FIN_DIVIDA_9M25', 'financas', 'Dívida líquida no fim de setembro de 2025', 2441.7, 'M€', '- € 110.9M (-4.5 %) €2,330.9M 9M26 €2,441.7M 9M25', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=8'),
  ('FIN_DIVIDA_SEM_DESVIOS', 'financas', 'Dívida líquida sem os desvios tarifários, setembro de 2026', 2304.5, 'M€', 'Excluindo os desvios tarifários, atingiu 2.304,5M€, menos 2,6% do que no período homólogo.', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren'),
  ('FIN_CUSTO_9M26', 'financas', 'Custo médio da dívida de janeiro a setembro de 2026', 2.57, '%', 'O custo médio da dívida foi de 2,57%, comparando com 2,55% nos primeiros nove meses de 2025.', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren'),
  ('FIN_CUSTO_9M25', 'financas', 'Custo médio da dívida de janeiro a setembro de 2025', 2.55, '%', 'O custo médio da dívida foi de 2,57%, comparando com 2,55% nos primeiros nove meses de 2025.', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren'),
  ('FIN_MATURIDADE', 'financas', 'Maturidade média da dívida, setembro de 2026', 5, 'anos', 'Average debt maturity 5.0 years', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  ('FIN_DIVIDA_BRUTA', 'financas', 'Dívida bruta ajustada, setembro de 2026', 2355, 'M€', 'Gross debt adjusted 2,3551; Adjusted Gross Debt Maturity - €M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  ('FIN_LIQUIDEZ', 'financas', 'Liquidez disponível, setembro de 2026', 1274, 'M€', 'Liquidity available 1,2742', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  ('FIN_DIVIDA_DESDE_DEZ', 'financas', 'Variação da dívida líquida de dezembro de 2025 a setembro de 2026', -189.7, 'M€', '€- 189.7M (- 7.5 %)', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  ('FIN_DIVIDA_DESDE_DEZ_PCT', 'financas', 'Variação da dívida líquida de dezembro de 2025 a setembro de 2026, em percentagem', -7.5, '%', '€- 189.7M (- 7.5 %)', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  ('FIN_FCF', 'financas', 'Cash flow livre antes de dividendos, janeiro a setembro de 2026', -253, 'M€', 'Free Cash Flow before dividends 1,2742 42.3 - 253', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  ('FIN_RATING_SP', 'financas', 'Notação da S&P desde 2 de fevereiro de 2026', null, 'BBB+', 'No dia 2 de fevereiro de 2026, a agência de notação financeira Standard and Poor''s Ratings Services subiu o rating de longo prazo da REN, de "BBB" (outlook estável) para "BBB+", com o outlook estável.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=457'),
  ('FIN_RATINGS_2025', 'financas', 'Notações de risco no fim de 2025', null, null, 'notações de risco da REN são BBB (IDR – Issuer Default Rating) e BBB+ (Senior Unsecured Debt) na Fitch (outlook estável), Baa2 na Moody''s (outlook estável) e BBB na S&P', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=357'),
  ('INT_TM_AQ_2019', 'internacional', 'Aquisição da Transemel, a 1 de outubro de 2019', 155, 'M€', 'A REN adquiriu, a 1 de outubro de 2019, a totalidade do capital social da Empresa de Transmisión Eléctrica Transemel, S.A., por 155 M€.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=81'),
  ('INT_TENSA_AQ', 'internacional', 'Aquisição da Tensa, a 21 de abril de 2025', 58, 'M€', 'a empresa adquiriu, a 21 de abril, a totalidade do capital social da Transmisora de Energía Nacimiento, S.A. (TENSA), por 58 M€, e a 29 de setembro, um portfólio de ativos de transmissão de eletricidade no Chile por 61 M€.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=81'),
  ('INT_MLP_AQ', 'internacional', 'Aquisição do portfólio de ativos de transmissão, a 29 de setembro de 2025', 61, 'M€', 'a empresa adquiriu, a 21 de abril, a totalidade do capital social da Transmisora de Energía Nacimiento, S.A. (TENSA), por 58 M€, e a 29 de setembro, um portfólio de ativos de transmissão de eletricidade no Chile por 61 M€.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=81'),
  ('INT_TM_TOTAL_AQ', 'internacional', 'Valor de aquisição da transmissão elétrica no Chile', 275, 'M€', '275 M€ 42,5% Transmissão elétrica', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=81'),
  ('INT_TM_KM_2024', 'internacional', 'Linhas da Transemel até 2024', 92, 'km', 'até 2024, operava cerca de 92 km de linhas de transmissão elétrica e cinco subestações nas regiões norte e centro do Chile', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  ('INT_TM_KM', 'internacional', 'Linhas de transmissão da Transemel em 2025', 423, 'km', 'Com estas operações, a rede da Transemel passou a totalizar cerca de 423 km de linhas de transmissão', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  ('INT_TM_SUBESTACOES', 'internacional', 'Subestações da Transemel no norte e centro do Chile', 5, 'subestações', '423 km 5 200 M$ LINHAS DE TRANSMISSÃO ELÉTRICA em 2025 SUBESTAÇÕES NAS REGIÕES norte e centro do Chile', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  ('INT_TENSA_KM', 'internacional', 'Linhas de transmissão da Tensa', 187, 'km', 'A Tensa é uma empresa que atua no Transporte de Energia Elétrica no Chile, possuindo 187 km de linhas de transmissão elétrica', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  ('INT_TM_CONCESSOES', 'internacional', 'Concessões adjudicadas à Transemel de 2022 a 2025', 7, 'concessões', 'Entre 2022 e 2025, foram adjudicadas sete novas concessões, que incluem a construção e operação de oito subestações', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  ('INT_TM_NOVAS_SUBESTACOES', 'internacional', 'Subestações a construir nas novas concessões', 8, 'subestações', 'Entre 2022 e 2025, foram adjudicadas sete novas concessões, que incluem a construção e operação de oito subestações — Buenavista, Buli, Las Delicias, Coiquén, Llolleo, Nos, Valentín Letelier e Schwager —, uma linha de transmissão com cerca de oito quilómetros e um projeto de expansão da subestação de Calama.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  ('INT_TM_INV_MAIS_DE', 'internacional', 'Investimento nas novas concessões até 2030, mais de', 200, 'M$', 'Estes projetos representam um investimento superior a 200 milhões de dólares, com conclusão prevista até meados de 2030.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  ('INT_TM_REGIOES', 'internacional', 'Regiões do Chile com presença da Transemel', 9, 'regiões', 'a Transemel estabelece presença em nove regiões do país', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  ('INT_TM_REGULADAS_CERCA_DE', 'internacional', 'Receitas reguladas da Transemel, cerca de', 90, '%', 'Aproximadamente 90% das receitas da Transemel são reguladas, correspondendo a licenças perpétuas.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  ('INT_TM_DISPONIBILIDADE', 'internacional', 'Disponibilidade dos ativos da Transemel em 2025', 99.99, '%', 'uma taxa de disponibilidade dos seus ativos de 99,99% em 2025 (99,99% de taxa média nos últimos três anos)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=82'),
  ('INT_TM_EBITDA_VAR', 'internacional', 'Aumento do EBITDA da Transemel em 2025', 1.5, 'M€', 'O aumento de 1,5 milhões de euros (+13,4%) no EBITDA da Transemel/empresa de Transporte de Energia Elétrica no Chile.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  ('INT_TENSA_EBITDA', 'internacional', 'EBITDA da Tensa em oito meses de 2025', 2.2, 'M€', 'O reconhecimento de um EBITDA de 2,2 milhões de euros referentes a oito meses de resultados da nova empresa Transmisora de Energía Nacimiento (Tensa) adquirida pelo Grupo REN a 21 de abril de 2025.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  ('INT_EBITDA_2025', 'internacional', 'EBITDA dos negócios internacionais em 2025', 25.6, 'M€', '7) EBITDA (1+2+3-4-5-6) 25,6 22,4 14,6%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  ('INT_EBITDA_2024', 'internacional', 'EBITDA dos negócios internacionais em 2024', 22.4, 'M€', '7) EBITDA (1+2+3-4-5-6) 25,6 22,4 14,6%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  ('INT_EBITDA_VAR', 'internacional', 'Variação do EBITDA internacional em 2025', 14.6, '%', '7) EBITDA (1+2+3-4-5-6) 25,6 22,4 14,6%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  ('INT_PROVEITOS_TRANSPORTE', 'internacional', 'Proveitos de transporte de energia elétrica no Chile em 2025', 23.3, 'M€', '1) Proveitos de Transporte de Energia Elétrica 23,3 15,5 50,1%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  ('INT_TM_REC_9M26', 'internacional', 'Receitas da Transemel e da Tensa de janeiro a setembro de 2026', 23.1, 'M€', 'REVENUES €23.1M; EBITDA € 6.4M (38.3 %) 9M25 : € 16.7 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  ('INT_TM_REC_9M25', 'internacional', 'Receitas da Transemel de janeiro a setembro de 2025', 16.7, 'M€', 'EBITDA € 6.4M (38.3 %) 9M25 : € 16.7 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  ('INT_TM_EBITDA_9M26', 'internacional', 'EBITDA da Transemel e da Tensa de janeiro a setembro de 2026', 17.4, 'M€', '€17.4M € 6.4M (57.7 %) 9M25 : € 11.1M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  ('INT_TM_EBITDA_9M25', 'internacional', 'EBITDA da Transemel de janeiro a setembro de 2025', 11.1, 'M€', '€17.4M € 6.4M (57.7 %) 9M25 : € 11.1M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  ('INT_CHILE_9M26', 'internacional', 'Contribuição do Chile para o EBITDA de janeiro a setembro de 2026', 26.9, 'M€', '26.9 International 17.4 Transemel andTensa; 9.4 Electrogas (42.5%)', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  ('INT_CHILE_PCT', 'internacional', 'Peso do Chile no EBITDA de janeiro a setembro de 2026', 6, '%', 'Solid performance from the Chilean businesses, contributing 6.0% 1 to total EBITDA in 9M26', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  ('INT_9M_VAR', 'internacional', 'Aumento da contribuição internacional de janeiro a setembro de 2026', 7.2, 'M€', 'Higher contribution from international business (+ €7.2M), driven by Transemel and Tensa (+€6.4M) and Electrogas (+€0.8M)', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=4'),
  ('INT_EG_PCT', 'internacional', 'Participação da REN na Electrogas', 42.5, '%', 'A REN concretizou, em fevereiro de 2017, a compra de uma participação de 42,5% do capital social da Electrogas, S.A., por 169 M€.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=81'),
  ('INT_EG_AQ', 'internacional', 'Aquisição da participação na Electrogas, em fevereiro de 2017', 169, 'M€', 'A REN concretizou, em fevereiro de 2017, a compra de uma participação de 42,5% do capital social da Electrogas, S.A., por 169 M€.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=81'),
  ('INT_EG_KM_CERCA_DE', 'internacional', 'Gasoduto da Electrogas, cerca de', 166, 'km', 'A Electrogas detém e opera um sistema de transporte de gás com cerca de 166 km, localizado na região centro do Chile.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=83'),
  ('INT_EG_BCM', 'internacional', 'Gás transportado pela Electrogas por ano, média dos últimos quatro anos (Relatório Integrado 2025)', 3.1, 'bcm', 'Nos últimos quatro anos, a Electrogas transportou em média 3,1 bcm de gás por ano.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=83'),
  ('INT_EG_BCM_RI24', 'internacional', 'Gás transportado pela Electrogas por ano, média dos últimos quatro anos (Relatório Integrado 2024)', 3.2, 'bcm', 'Nos últimos quatro anos, a Electrogas transportou em média 3,2 bcm de gás por ano.', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=84'),
  ('INT_EG_COLBUN', 'internacional', 'Participação da Colbún na Electrogas', 42.5, '%', 'Além da REN, a estrutura acionista da Electrogas é composta pela Colbún, S.A. (42,5%) e pela Empresa Nacional del Petróleo (ENAP) (15%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=83'),
  ('INT_EG_ENAP', 'internacional', 'Participação da ENAP na Electrogas', 15, '%', 'Além da REN, a estrutura acionista da Electrogas é composta pela Colbún, S.A. (42,5%) e pela Empresa Nacional del Petróleo (ENAP) (15%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=83'),
  ('INT_EG_INTERRUPCOES', 'internacional', 'Interrupções de fornecimento na Electrogas em 2025', 0, 'interrupções', 'não tendo em 2025, tal como em anos transatos, ocorrido quaisquer interrupções de fornecimento de gás no sistema de transporte da Electrogas', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=83'),
  ('INT_EG_RESULTADO_2025', 'internacional', 'Resultado da Electrogas apropriado pela REN em 2025', 10972, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 18.099 10.231 18.404 4.477 3.631 44.750 25.817 20.527 42,5 146.017 10.972', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('INT_EG_RESULTADO_2024', 'internacional', 'Resultado da Electrogas apropriado pela REN em 2024', 11392, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 20.470 13.074 24.165 3.806 4.903 46.777 26.805 28.530 42,5 167.404 11.392', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('INT_EG_RL_2025', 'internacional', 'Resultado líquido da Electrogas em 2025', 25817, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 18.099 10.231 18.404 4.477 3.631 44.750 25.817 20.527 42,5 146.017 10.972', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('INT_EG_RL_2024', 'internacional', 'Resultado líquido da Electrogas em 2024', 26805, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 20.470 13.074 24.165 3.806 4.903 46.777 26.805 28.530 42,5 167.404 11.392', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('INT_EG_REND_2025', 'internacional', 'Rendimentos da Electrogas em 2025', 44750, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 18.099 10.231 18.404 4.477 3.631 44.750 25.817 20.527 42,5 146.017 10.972', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('INT_EG_REND_2024', 'internacional', 'Rendimentos da Electrogas em 2024', 46777, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 20.470 13.074 24.165 3.806 4.903 46.777 26.805 28.530 42,5 167.404 11.392', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('INT_EG_VALOR_2025', 'internacional', 'Valor escriturado da participação na Electrogas, fim de 2025', 146017, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 18.099 10.231 18.404 4.477 3.631 44.750 25.817 20.527 42,5 146.017 10.972', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('INT_EG_VALOR_2024', 'internacional', 'Valor escriturado da participação na Electrogas, fim de 2024', 167404, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 20.470 13.074 24.165 3.806 4.903 46.777 26.805 28.530 42,5 167.404 11.392', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=418'),
  ('INT_EG_PROVEITOS_VAR', 'internacional', 'Variação dos proveitos da participação na Electrogas em 2025', -3.7, '%', 'A redução de 0,4 milhões de euros (-3,7%); nos proveitos reconhecidos com a participação de 42,5% detida pela REN na empresa chilena Electrogas', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=351'),
  ('INT_EG_DIV_2025', 'internacional', 'Dividendos da Electrogas em 2025, nas partes relacionadas', 13028, 'milhares de €', 'Dividendos; Electrogas (Nota 10) 13.028 11.289', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=455'),
  ('INT_EG_DIV_2024', 'internacional', 'Dividendos da Electrogas em 2024', 11289, 'milhares de €', 'Atribuição de dividendos da Electrogas (11.289)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=419'),
  ('INT_EG_DIV_2023', 'internacional', 'Dividendos da Electrogas em 2023', 15729, 'milhares de €', 'Atribuição de dividendos da Electrogas (Nota 34) (15.729)', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=351'),
  ('INT_EG_REC_9M26', 'internacional', 'Receitas da Electrogas (100%) de janeiro a setembro de 2026', 34.7, 'M€', 'REVENUES €34.7M 9M25 : € 34.2 M EBITDA € 0.5 M (1.6%) €30.8M € 0.2 M (0.5 %) 9M25 : € 30.7 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  ('INT_EG_REC_9M25', 'internacional', 'Receitas da Electrogas (100%) de janeiro a setembro de 2025', 34.2, 'M€', 'REVENUES €34.7M 9M25 : € 34.2 M EBITDA € 0.5 M (1.6%) €30.8M € 0.2 M (0.5 %) 9M25 : € 30.7 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  ('INT_EG_EBITDA_9M26', 'internacional', 'EBITDA da Electrogas (100%) de janeiro a setembro de 2026', 30.8, 'M€', 'REVENUES €34.7M 9M25 : € 34.2 M EBITDA € 0.5 M (1.6%) €30.8M € 0.2 M (0.5 %) 9M25 : € 30.7 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  ('INT_EG_EBITDA_9M25', 'internacional', 'EBITDA da Electrogas (100%) de janeiro a setembro de 2025', 30.7, 'M€', 'REVENUES €34.7M 9M25 : € 34.2 M EBITDA € 0.5 M (1.6%) €30.8M € 0.2 M (0.5 %) 9M25 : € 30.7 M', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  ('INT_EG_CONTRIB_9M26', 'internacional', 'Contribuição da Electrogas (42,5%) para o EBITDA de janeiro a setembro de 2026', 9.4, 'M€', '9.4 Electrogas (42.5%)', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=17'),
  ('INT_HCB_PCT', 'internacional', 'Participação da REN na Hidroeléctrica de Cahora Bassa', 7.5, '%', 'Desde 2012, a REN detém uma participação de 7,5% do capital social e dos direitos de voto da Hidroeléctrica de Cahora Bassa, S.A. (HCB)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('INT_HCB_MW', 'internacional', 'Capacidade instalada da central de Cahora Bassa', 2075, 'MW', 'que integra uma central hidroelétrica com uma capacidade instalada de 2.075 MW, duas subestações, cerca de 1.400 km de linhas de transporte em alta tensão em corrente contínua (HVDC)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('INT_HCB_HVDC_CERCA_DE', 'internacional', 'Linhas de transporte em corrente contínua da HCB, cerca de', 1400, 'km', 'que integra uma central hidroelétrica com uma capacidade instalada de 2.075 MW, duas subestações, cerca de 1.400 km de linhas de transporte em alta tensão em corrente contínua (HVDC)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('INT_HCB_ESTADO', 'internacional', 'Participação do Estado moçambicano na HCB', 85, '%', 'A estrutura acionista da HCB é composta maioritariamente pelo Estado moçambicano, que detém 85% do capital social, seguindo-se os cidadãos, empresas e instituições moçambicanas, com 4%. A sociedade detém ainda 3,5% do capital através de ações próprias, além da participação da REN.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('INT_HCB_CIDADAOS', 'internacional', 'Participação de cidadãos, empresas e instituições moçambicanas na HCB', 4, '%', 'seguindo-se os cidadãos, empresas e instituições moçambicanas, com 4%.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('INT_HCB_PROPRIAS', 'internacional', 'Ações próprias da HCB', 3.5, '%', 'A sociedade detém ainda 3,5% do capital através de ações próprias, além da participação da REN.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('INT_HCB_PROD_2025', 'internacional', 'Produção da HCB em 2025', 10921, 'GWh', 'Em 2025, a HCB alcançou uma produção total de 10.921 GWh, representando uma redução de 31% face ao registado no ano anterior', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('INT_HCB_PROD_VAR', 'internacional', 'Variação da produção da HCB em 2025', -31, '%', 'Em 2025, a HCB alcançou uma produção total de 10.921 GWh, representando uma redução de 31% face ao registado no ano anterior', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('INT_HCB_PROD_2024', 'internacional', 'Produção da HCB em 2024', 15754, 'GWh', 'Em 2024, a empresa alcançou uma produção total de 15.754 GWh', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=85'),
  ('INT_HCB_JV_2025', 'internacional', 'Justo valor da participação na HCB, fim de 2025', 37837, 'milhares de €', 'O justo valor da participação ascendeu, no exercício findo em 31 de dezembro de 2025, a 37.837 milhares de euros (Nota 13).', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=427'),
  ('INT_HCB_JV_2024', 'internacional', 'Justo valor da participação na HCB, fim de 2024', 44920, 'milhares de €', 'Hidroeléctrica de Cahora Bassa ("HCB") Maputo Moçambique 7,50% 37.837 44.920', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=429'),
  ('INT_HCB_JV_2023', 'internacional', 'Justo valor da participação na HCB, fim de 2023', 51410, 'milhares de €', 'Hidroeléctrica de Cahora Bassa ("HCB") Maputo Moçambique 7,50% 44.920 51.410', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=361'),
  ('INT_HCB_JV_2024_RI24', 'internacional', 'Justo valor da participação na HCB, fim de 2024, no Relatório Integrado 2024', 44920, 'milhares de €', 'Hidroeléctrica de Cahora Bassa ("HCB") Maputo Moçambique 7,50% 44.920 51.410', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=361'),
  ('INT_HCB_CUSTO', 'internacional', 'Custo de aquisição da participação na HCB', 38400, 'milhares de €', 'Esta participação foi inicialmente registada pelo seu custo de aquisição (38.400 milhares de euros)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=430'),
  ('INT_HCB_DIV_2025', 'internacional', 'Dividendos da HCB em 2025', 7689, 'milhares de €', 'Hidroeléctrica de Cahora Bassa, S.A 7.689 7.891', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=431'),
  ('INT_HCB_DIV_2024', 'internacional', 'Dividendos da HCB em 2024', 7891, 'milhares de €', 'Hidroeléctrica de Cahora Bassa, S.A 7.689 7.891', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=431'),
  ('INT_HCB_DIV_2024_RI24', 'internacional', 'Dividendos da HCB em 2024, no Relatório Integrado 2024', 7891, 'milhares de €', 'Hidroeléctrica de Cahora Bassa, S.A 7.891 4.534', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=363'),
  ('INT_HCB_DIV_2023', 'internacional', 'Dividendos da HCB em 2023', 4534, 'milhares de €', 'Hidroeléctrica de Cahora Bassa, S.A 7.891 4.534', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=363'),
  ('INT_HCB_ACOES', 'internacional', 'Ações da REN na HCB', 2060661943, 'ações', 'A REN é detentora de 2.060.661.943 ações representativas de 7,5% na Hidroeléctrica de Cahora Bassa, S.A. ("HCB")', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=430'),
  ('INT_HCB_PROD_RAZAO', 'internacional', 'Razões da redução da produção da HCB em 2025, segundo a REN', null, null, 'Em 2025, a HCB alcançou uma produção total de 10.921 GWh, representando uma redução de 31% face ao registado no ano anterior, essencialmente decorrente de condições hidrológicas menos favoráveis e da realização de manutenções programadas em algumas unidades geradoras.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('INT_HCB_CONSELHO', 'internacional', 'Papel da REN na HCB', null, null, 'A REN participa ativamente na gestão e no desenvolvimento estratégico da empresa, integrando o seu Conselho de Administração', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=84'),
  ('FIN_LIQUIDEZ_PROGRAMAS', 'financas', 'Liquidez em programas de papel comercial e empréstimos, setembro de 2026', 1165, 'M€', 'Includes €1,165M of available commercial paper programs and loans, €80M of credit lines available (automatically renewed), and €29M of cash and cash equivalents', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  ('FIN_LIQUIDEZ_LINHAS', 'financas', 'Liquidez em linhas de crédito, setembro de 2026', 80, 'M€', 'Includes €1,165M of available commercial paper programs and loans, €80M of credit lines available (automatically renewed), and €29M of cash and cash equivalents', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  ('FIN_LIQUIDEZ_CAIXA', 'financas', 'Caixa e equivalentes, setembro de 2026', 29, 'M€', 'Includes €1,165M of available commercial paper programs and loans, €80M of credit lines available (automatically renewed), and €29M of cash and cash equivalents', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=20'),
  ('INT_EG_RESULTADO_2023', 'internacional', 'Resultado da Electrogas apropriado pela REN em 2023', 12154, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 19.245 10.198 26.714 4.829 5.576 48.875 28.598 26.507 42,5 157.256 12.154', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=350'),
  ('INT_EG_RL_2023', 'internacional', 'Resultado líquido da Electrogas em 2023', 28598, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 19.245 10.198 26.714 4.829 5.576 48.875 28.598 26.507 42,5 157.256 12.154', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=350'),
  ('INT_EG_VALOR_2023', 'internacional', 'Valor escriturado da participação na Electrogas, fim de 2023', 157256, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 19.245 10.198 26.714 4.829 5.576 48.875 28.598 26.507 42,5 157.256 12.154', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=350'),
  ('SUS_A1_2025', 'sustentabilidade', 'Emissões de âmbito 1 em 2025', 31680, 'tCO2eq', 'Total (âmbito 1) 31.680 40.361 30.377 -22%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=183'),
  ('SUS_A1_2024', 'sustentabilidade', 'Emissões de âmbito 1 em 2024', 40361, 'tCO2eq', 'Total (âmbito 1) 31.680 40.361 30.377 -22%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=183'),
  ('SUS_A1_2023', 'sustentabilidade', 'Emissões de âmbito 1 em 2023', 30377, 'tCO2eq', 'Total (âmbito 1) 31.680 40.361 30.377 -22%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=183'),
  ('SUS_A2_2025', 'sustentabilidade', 'Emissões de âmbito 2 em 2025, com Garantias de Origem', 79182, 'tCO2eq', 'Total (com Garantias de Origem) 79.182 71.507 112.248', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=182'),
  ('SUS_A2_2024', 'sustentabilidade', 'Emissões de âmbito 2 em 2024, com Garantias de Origem', 71507, 'tCO2eq', 'Total (com Garantias de Origem) 79.182 71.507 112.248', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=182'),
  ('SUS_A2_2023', 'sustentabilidade', 'Emissões de âmbito 2 em 2023', 112248, 'tCO2eq', 'Total (com Garantias de Origem) 79.182 71.507 112.248', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=182'),
  ('SUS_A2_SEM_GO_2025', 'sustentabilidade', 'Emissões de âmbito 2 em 2025, sem Garantias de Origem', 89198, 'tCO2eq', 'Total (sem Garantias de Origem) 89.198 71.701 112.248', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=182'),
  ('SUS_A2_SEM_GO_2024', 'sustentabilidade', 'Emissões de âmbito 2 em 2024, sem Garantias de Origem', 71701, 'tCO2eq', 'Total (sem Garantias de Origem) 89.198 71.701 112.248', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=182'),
  ('SUS_GO_TCO2_2025', 'sustentabilidade', 'Emissões neutralizadas por Garantias de Origem em 2025', 10016, 'tCO2eq', 'Garantias de Origem 10.016 194 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=182'),
  ('SUS_GO_TCO2_2024', 'sustentabilidade', 'Emissões neutralizadas por Garantias de Origem em 2024', 194, 'tCO2eq', 'Garantias de Origem 10.016 194 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=182'),
  ('SUS_A12_2025', 'sustentabilidade', 'Emissões de âmbitos 1 e 2 em 2025', 110862, 'tCO2eq', 'Verificou-se uma redução de 1% no total de emissões de âmbitos 1 e 2 (de 110.862 tCO2eq em 2025 que compara com os 111.869 tCO2eq em 2024)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=183'),
  ('SUS_A12_2024', 'sustentabilidade', 'Emissões de âmbitos 1 e 2 em 2024', 111869, 'tCO2eq', 'Verificou-se uma redução de 1% no total de emissões de âmbitos 1 e 2 (de 110.862 tCO2eq em 2025 que compara com os 111.869 tCO2eq em 2024)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=183'),
  ('SUS_A12_2023', 'sustentabilidade', 'Emissões de âmbitos 1 e 2 em 2023', 142625, 'tCO2eq', 'Total (âmbitos 1 e 2) (com Garantias de Origem) 110.862 111.869 142.625 -1%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=183'),
  ('SUS_A3_2025', 'sustentabilidade', 'Emissões de âmbito 3 em 2025', 64810, 'tCO2eq', 'C.15 Investimentos 6.153 6.088 7.356 1% 64.810 65.951 72.273 -2% Total', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=186'),
  ('SUS_A3_2024', 'sustentabilidade', 'Emissões de âmbito 3 em 2024', 65951, 'tCO2eq', 'C.15 Investimentos 6.153 6.088 7.356 1% 64.810 65.951 72.273 -2% Total', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=186'),
  ('SUS_A3_2023', 'sustentabilidade', 'Emissões de âmbito 3 em 2023', 72273, 'tCO2eq', 'C.15 Investimentos 6.153 6.088 7.356 1% 64.810 65.951 72.273 -2% Total', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=186'),
  ('SUS_TOTAL_2025', 'sustentabilidade', 'Emissões totais de 2025 (âmbitos 1, 2 e 3)', 175672, 'tCO2eq', 'Emissões totais (âmbitos 1, 2 e 3) de GEE (CO2eq) (market-based) - - 175.672 177.820 214.898 -1%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=181'),
  ('SUS_TOTAL_2024', 'sustentabilidade', 'Emissões totais de 2024 (âmbitos 1, 2 e 3)', 177820, 'tCO2eq', 'Emissões totais (âmbitos 1, 2 e 3) de GEE (CO2eq) (market-based) - - 175.672 177.820 214.898 -1%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=181'),
  ('SUS_TOTAL_2023', 'sustentabilidade', 'Emissões totais de 2023 (âmbitos 1, 2 e 3)', 214898, 'tCO2eq', 'Emissões totais (âmbitos 1, 2 e 3) de GEE (CO2eq) (market-based) - - 175.672 177.820 214.898 -1%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=181'),
  ('SUS_TOTAL_VAR_TEXTO', 'sustentabilidade', 'Descida das emissões totais de 2024 para 2025, segundo o texto', -2418, 'tCO2eq', 'Em 2025, registou-se uma redução global de 1% nas emissões de gases com efeito de estufa (âmbitos 1, 2 e 3), correspondente a menos 2.418 tCO₂eq face a 2024.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=180'),
  ('SUS_A1_VAR', 'sustentabilidade', 'Variação das emissões de âmbito 1 de 2024 para 2025', -8681, 'tCO2eq', 'As emissões de âmbito 1 diminuíram 22% em 2025 (-8.681 tCO₂eq)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=180'),
  ('SUS_A2_VAR', 'sustentabilidade', 'Variação das emissões de âmbito 2 de 2024 para 2025', 7674, 'tCO2eq', 'As emissões de âmbito 2 registaram um aumento de 11% (+7.674 tCO₂eq)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=180'),
  ('SUS_A3_VAR', 'sustentabilidade', 'Variação das emissões de âmbito 3 de 2024 para 2025', -1141, 'tCO2eq', 'As emissões de âmbito 3 registaram uma redução de 2% (-1.141 tCO₂eq)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=180'),
  ('SUS_GO_MWH', 'sustentabilidade', 'Garantias de Origem compradas em 2025', 74250, 'MWh', 'caso a REN não tivesse adquirido 74.250 MWh de Garantias de Origem (GO), que permitiram neutralizar, no total, 10.016 tCO₂', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=180'),
  ('SUS_FE_2025', 'sustentabilidade', 'Fator de emissão da energia transportada na RNT em 2025', 66, 'gCO2/kWh', '(66 gCO₂/kWh em 2025, face a 52 gCO₂/kWh em 2024)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=180'),
  ('SUS_FE_2024_TEXTO', 'sustentabilidade', 'Fator de emissão de 2024, segundo o texto', 52, 'gCO2/kWh', '(66 gCO₂/kWh em 2025, face a 52 gCO₂/kWh em 2024)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=180'),
  ('SUS_FE_2024_QUADRO', 'sustentabilidade', 'Fator de emissão de 2024, segundo o quadro', 51, 'gCO2/kWh', 'Portugal – Perdas e autoconsumos 66 51 86', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=182'),
  ('SUS_APAGAO_GAS', 'sustentabilidade', 'Aumento da produção de eletricidade a gás natural em 2025, com o apagão', 54, '%', 'devido principalmente ao evento excecional do apagão de 28 de abril, que conduziu a uma maior utilização de grupos de produção de eletricidade a gás natural (54% superior a 2024)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=180'),
  ('SUS_META_A12_BASE', 'sustentabilidade', 'Emissões de âmbitos 1 e 2 no ano base de 2019', 258725, 'tCO2eq', 'Base 2019: 258.725 tCO₂eq Meta: 103.490 tCO₂eq Status 2025: -57%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_A12', 'sustentabilidade', 'Meta de emissões de âmbitos 1 e 2 para 2030', 103490, 'tCO2eq', 'Base 2019: 258.725 tCO₂eq Meta: 103.490 tCO₂eq Status 2025: -57%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_A12_STATUS', 'sustentabilidade', 'Âmbitos 1 e 2 em 2025 face a 2019', -57, '%', 'Base 2019: 258.725 tCO₂eq Meta: 103.490 tCO₂eq Status 2025: -57%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_A12_PCT', 'sustentabilidade', 'Compromisso de redução dos âmbitos 1 e 2 até 2030, face a 2019', -60, '%', 'Compromisso de redução de emissões -60% Âmbitos 1 e 2 até 2030', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_A3_BASE', 'sustentabilidade', 'Emissões de âmbito 3 no ano base de 2021', 91711, 'tCO2eq', 'Base 2021: 91.711 tCO₂eq Meta: 64.190 tCO₂eq Status 2025: -29%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_A3', 'sustentabilidade', 'Meta de emissões de âmbito 3 para 2030', 64190, 'tCO2eq', 'Base 2021: 91.711 tCO₂eq Meta: 64.190 tCO₂eq Status 2025: -29%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_A3_STATUS', 'sustentabilidade', 'Âmbito 3 em 2025 face a 2021', -29, '%', 'Base 2021: 91.711 tCO₂eq Meta: 64.190 tCO₂eq Status 2025: -29%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_A3_PCT', 'sustentabilidade', 'Compromisso de redução do âmbito 3 até 2030, face a 2021', -30, '%', '-30% Âmbito 3 até 2030', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_NEUTRALIDADE', 'sustentabilidade', 'Neutralidade carbónica das operações (âmbitos 1 e 2)', 2040, 'ano', 'Neutralidade Carbónica das operações (âmbitos 1 e 2) até 2040 Status 2025: on track', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_CH4_2025', 'sustentabilidade', 'Emissões de metano das infraestruturas de gás em 2025', 16334, 'tCO2eq', 'Total 16.334 24.035 11.170 -32%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_2024', 'sustentabilidade', 'Emissões de metano das infraestruturas de gás em 2024', 24035, 'tCO2eq', 'Total 16.334 24.035 11.170 -32%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_2023', 'sustentabilidade', 'Emissões de metano das infraestruturas de gás em 2023', 11170, 'tCO2eq', 'Total 16.334 24.035 11.170 -32%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_VAR', 'sustentabilidade', 'Variação das emissões de metano de 2024 para 2025', -32, '%', 'As emissões de metano associadas às infraestruturas de gás registaram uma redução de -32% em 2025 face a 2024.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=184'),
  ('SUS_CH4_GASODUTOS_2025', 'sustentabilidade', 'Emissões de metano da REN Gasodutos em 2025', 2361, 'tCO2eq', 'REN GASODUTOS 2.361 5.533 3.284 -57%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_GASODUTOS_2024', 'sustentabilidade', 'Emissões de metano da REN Gasodutos em 2024', 5533, 'tCO2eq', 'REN GASODUTOS 2.361 5.533 3.284 -57%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_GASODUTOS_2023', 'sustentabilidade', 'Emissões de metano da REN Gasodutos em 2023', 3284, 'tCO2eq', 'REN GASODUTOS 2.361 5.533 3.284 -57%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_ARMAZENAGEM_2025', 'sustentabilidade', 'Emissões de metano da REN Armazenagem em 2025', 948, 'tCO2eq', 'REN ARMAZENAGEM 948 785 453 21%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_ARMAZENAGEM_2024', 'sustentabilidade', 'Emissões de metano da REN Armazenagem em 2024', 785, 'tCO2eq', 'REN ARMAZENAGEM 948 785 453 21%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_ARMAZENAGEM_2023', 'sustentabilidade', 'Emissões de metano da REN Armazenagem em 2023', 453, 'tCO2eq', 'REN ARMAZENAGEM 948 785 453 21%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_ATLANTICO_2025', 'sustentabilidade', 'Emissões de metano da REN Atlântico em 2025', 242, 'tCO2eq', 'REN ATLÂNTICO 242 927 222 -74%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_ATLANTICO_2024', 'sustentabilidade', 'Emissões de metano da REN Atlântico em 2024', 927, 'tCO2eq', 'REN ATLÂNTICO 242 927 222 -74%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_ATLANTICO_2023', 'sustentabilidade', 'Emissões de metano da REN Atlântico em 2023', 222, 'tCO2eq', 'REN ATLÂNTICO 242 927 222 -74%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_PORTGAS_2025', 'sustentabilidade', 'Emissões de metano da REN Portgás em 2025', 12783, 'tCO2eq', 'REN PORTGÁS 12.783 16.789 7.211 -24%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_PORTGAS_2024', 'sustentabilidade', 'Emissões de metano da REN Portgás em 2024', 16789, 'tCO2eq', 'REN PORTGÁS 12.783 16.789 7.211 -24%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_CH4_PORTGAS_2023', 'sustentabilidade', 'Emissões de metano da REN Portgás em 2023', 7211, 'tCO2eq', 'REN PORTGÁS 12.783 16.789 7.211 -24%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=185'),
  ('SUS_META_CH4_PCT', 'sustentabilidade', 'Compromisso de redução das emissões de metano até 2030, face a 2023', -30, '%', '-30% de emissões de CH4 (face a 2023)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_CH4', 'sustentabilidade', 'Meta de emissões de metano no quadro do relatório', 5585, 'tCO2eq', 'Base 2023: 11.170 tCO2eq Meta: 5.585 tCO2eq Status 2025: 46% Desempenho 2025: 16.334 tCO₂eq', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_CH4_STATUS', 'sustentabilidade', 'Metano em 2025 face a 2023, segundo o quadro', 46, '%', 'Base 2023: 11.170 tCO2eq Meta: 5.585 tCO2eq Status 2025: 46% Desempenho 2025: 16.334 tCO₂eq', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_CH4_PROGRESSO', 'sustentabilidade', 'Desempenho face ao objetivo de metano em 2025', 0, '%', 'Redução das emissões de CH4 em 30% 2023 2030 -32% 0%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_SF6_2025', 'sustentabilidade', 'Emissões de SF6 em 2025', 1435, 'tCO2eq', 'Base 2023: 2.063 tCO2eq Meta: 1.032 tCO2eq II Status 2025: -30% Desempenho 2025: 1.435 tCO₂eq', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_SF6_2024', 'sustentabilidade', 'Emissões de SF6 em 2024', 1224, 'tCO2eq', '1.435 1.224 2.063 17%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=183'),
  ('SUS_SF6_2023', 'sustentabilidade', 'Emissões de SF6 em 2023 (ano base)', 2063, 'tCO2eq', 'Base 2023: 2.063 tCO2eq Meta: 1.032 tCO2eq II Status 2025: -30% Desempenho 2025: 1.435 tCO₂eq', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_SF6', 'sustentabilidade', 'Meta de emissões de SF6 para 2030', 1032, 'tCO2eq', 'Base 2023: 2.063 tCO2eq Meta: 1.032 tCO2eq II Status 2025: -30% Desempenho 2025: 1.435 tCO₂eq', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_SF6_STATUS', 'sustentabilidade', 'SF6 em 2025 face a 2023', -30, '%', 'Base 2023: 2.063 tCO2eq Meta: 1.032 tCO2eq II Status 2025: -30% Desempenho 2025: 1.435 tCO₂eq', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_META_SF6_PCT', 'sustentabilidade', 'Compromisso de redução das emissões de SF6 até 2030, face a 2023', -50, '%', '-50% de emissões de SF6 (face a 2023)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=179'),
  ('SUS_SF6_VAR', 'sustentabilidade', 'Variação das emissões de SF6 de 2024 para 2025', 17, '%', 'sofreram um aumento do valor absoluto de 17%, resultado do aumento na RNT (+44%) e da redução na operação da Transemel (-61%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=184'),
  ('SUS_SF6_RNT_VAR', 'sustentabilidade', 'Variação das emissões de SF6 na RNT em 2025', 44, '%', 'sofreram um aumento do valor absoluto de 17%, resultado do aumento na RNT (+44%) e da redução na operação da Transemel (-61%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=184'),
  ('SUS_SF6_TM_VAR', 'sustentabilidade', 'Variação das emissões de SF6 na Transemel em 2025', -61, '%', 'sofreram um aumento do valor absoluto de 17%, resultado do aumento na RNT (+44%) e da redução na operação da Transemel (-61%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=184'),
  ('SUS_SF6_MASSA_2025', 'sustentabilidade', 'Massa de SF6 instalada em 2025', 75.9, 'ton', 'Massa de SF6 instalada (ton) 75,9 74,7 73,2 Taxa de fuga (%) 0,075 0,065 0,12', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=184'),
  ('SUS_SF6_FUGA_2025', 'sustentabilidade', 'Taxa de fuga de SF6 em 2025', 0.075, '%', 'Massa de SF6 instalada (ton) 75,9 74,7 73,2 Taxa de fuga (%) 0,075 0,065 0,12', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=184'),
  ('SUS_SF6_FUGA_2024', 'sustentabilidade', 'Taxa de fuga de SF6 em 2024', 0.065, '%', 'Massa de SF6 instalada (ton) 75,9 74,7 73,2 Taxa de fuga (%) 0,075 0,065 0,12', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=184'),
  ('SUS_SF6_FUGA_2023', 'sustentabilidade', 'Taxa de fuga de SF6 em 2023', 0.12, '%', 'Massa de SF6 instalada (ton) 75,9 74,7 73,2 Taxa de fuga (%) 0,075 0,065 0,12', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=184'),
  ('SUS_SF6_TTSA', 'sustentabilidade', 'Transformadores de serviços auxiliares de 400 kV sem SF6 instalados em 2025', 9, 'n.º', 'tendo sido instalados nove transformadores de tensão de serviços auxiliares (TTSA) de 400kV', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=170'),
  ('SUS_OGMP_NIVEL', 'sustentabilidade', 'Nível médio de relato OGMP 2.0 em 2025 (máximo 5)', 4.9, 'nível', 'Em 2025, a REN obteve um nível médio de 4,9 (máximo de 5).', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=171'),
  ('SUS_OGMP_ANOS', 'sustentabilidade', 'Anos consecutivos com o Gold Standard Reporting da OGMP 2.0', 5, 'anos', 'a REN recebeu pelo quinto ano consecutivo o galardão máximo Gold Standard Reporting atribuído pela OGMP 2.0', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=171'),
  ('SUS_OGMP_PCT_EMPRESAS', 'sustentabilidade', 'Empresas que atingiram o Gold Standard Reporting', 17, '%', 'Apenas 17% das empresas atingiram este nível', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=171'),
  ('SUS_LDAR_ESTACOES', 'sustentabilidade', 'Estações da rede de transporte de gás monitorizadas em 2025', 248, 'n.º', 'foram monitorizadas 248 estações da rede de transporte entre GRMS', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=171'),
  ('SUS_ENERGIA_2025', 'sustentabilidade', 'Consumo total de energia em 2025', 1306693, 'MWh', '1.306.693 1.280.746 1.201.527 2% 12,4 12,3 11,0 2%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=189'),
  ('SUS_ENERGIA_2024', 'sustentabilidade', 'Consumo total de energia em 2024', 1280746, 'MWh', '1.306.693 1.280.746 1.201.527 2% 12,4 12,3 11,0 2%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=189'),
  ('SUS_ENERGIA_2023', 'sustentabilidade', 'Consumo total de energia em 2023', 1201527, 'MWh', '1.306.693 1.280.746 1.201.527 2% 12,4 12,3 11,0 2%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=189'),
  ('SUS_ENERGIA_PERDAS_2025', 'sustentabilidade', 'Perdas na rede de transporte de eletricidade em 2025', 1143761, 'MWh', '1.143.761 1.104.414 1.014.960 4%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=189'),
  ('SUS_ENERGIA_PERDAS_2024', 'sustentabilidade', 'Perdas na rede de transporte de eletricidade em 2024', 1104414, 'MWh', '1.143.761 1.104.414 1.014.960 4%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=189'),
  ('SUS_ENERGIA_PERDAS_2023', 'sustentabilidade', 'Perdas na rede de transporte de eletricidade em 2023', 1014960, 'MWh', '1.143.761 1.104.414 1.014.960 4%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=189'),
  ('SUS_ENERGIA_PERDAS_PCT', 'sustentabilidade', 'Peso das perdas na rede elétrica no consumo de energia de 2025', 88, '%', 'que inclui as perdas nas infraestruturas de transporte de eletricidade que constitui a maior categoria, representando 88%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=188'),
  ('SUS_ENERGIA_RENOVAVEL_2025', 'sustentabilidade', 'Energia renovável no consumo de 2025', 66, '%', '863.078 443.616 824.067 455.428 663.891 537.636 66% 34% 64% 36% 55% 45%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=190'),
  ('SUS_ENERGIA_RENOVAVEL_2024', 'sustentabilidade', 'Energia renovável no consumo de 2024', 64, '%', '863.078 443.616 824.067 455.428 663.891 537.636 66% 34% 64% 36% 55% 45%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=190'),
  ('SUS_ENERGIA_RENOVAVEL_2023', 'sustentabilidade', 'Energia renovável no consumo de 2023', 55, '%', '863.078 443.616 824.067 455.428 663.891 537.636 66% 34% 64% 36% 55% 45%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=190'),
  ('SUS_PERDAS_RNT_PCT_2025', 'sustentabilidade', 'Perdas na RNT em 2025, em percentagem', 2.37, '%', 'a percentagem de perdas na RNT reduziu de 2,39% em 2024 para 2,37% em 2025', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=188'),
  ('SUS_PERDAS_RNT_PCT_2024', 'sustentabilidade', 'Perdas na RNT em 2024, em percentagem', 2.39, '%', 'a percentagem de perdas na RNT reduziu de 2,39% em 2024 para 2,37% em 2025', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=188'),
  ('SUS_RNT_TWH_2025', 'sustentabilidade', 'Energia transportada na RNT em 2025', 48.1, 'TWh', 'materializada nos 48,1 TWh em 2025 transportados na RNT vs. 46,1 TWh em 2024', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=188'),
  ('SUS_RNT_TWH_2024', 'sustentabilidade', 'Energia transportada na RNT em 2024', 46.1, 'TWh', 'materializada nos 48,1 TWh em 2025 transportados na RNT vs. 46,1 TWh em 2024', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=188'),
  ('SUS_ENERGIA_SEM_PERDAS_VAR', 'sustentabilidade', 'Variação do consumo de energia sem o efeito das perdas, segundo a REN', -8, '%', 'Retirando este efeito, inevitável devido à descarbonização do sistema elétrico, a redução da energia teria sido de 8%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=188'),
  ('SUS_META_ENERGIA', 'sustentabilidade', 'Compromisso de redução do consumo de energia até 2030, face a 2021 (sem as perdas e o autoconsumo renovável)', -35, '%', 'a REN tem o compromisso de redução de energia em 35% em 2030, face a 2021', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=188'),
  ('SUS_ENERGIA_OP_2025', 'sustentabilidade', 'Consumo de energia sem as perdas na RNT e sem a produção renovável, 2025', 158778, 'MWh', '158.778 173.018 186.224 201.370 216.142 2025 2024 2023 2022 2021', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=191'),
  ('SUS_ENERGIA_OP_2024', 'sustentabilidade', 'Consumo de energia sem as perdas na RNT e sem a produção renovável, 2024', 173018, 'MWh', '158.778 173.018 186.224 201.370 216.142 2025 2024 2023 2022 2021', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=191'),
  ('SUS_ENERGIA_OP_2023', 'sustentabilidade', 'Consumo de energia sem as perdas na RNT e sem a produção renovável, 2023', 186224, 'MWh', '158.778 173.018 186.224 201.370 216.142 2025 2024 2023 2022 2021', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=191'),
  ('SUS_ENERGIA_OP_2022', 'sustentabilidade', 'Consumo de energia sem as perdas na RNT e sem a produção renovável, 2022', 201370, 'MWh', '158.778 173.018 186.224 201.370 216.142 2025 2024 2023 2022 2021', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=191'),
  ('SUS_ENERGIA_OP_2021', 'sustentabilidade', 'Consumo de energia sem as perdas na RNT e sem a produção renovável, 2021', 216142, 'MWh', '158.778 173.018 186.224 201.370 216.142 2025 2024 2023 2022 2021', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=191'),
  ('SUS_ENERGIA_OP_VAR_2021', 'sustentabilidade', 'Consumo de energia de 2025 face a 2021, no gráfico', -27, '%', '250.000 200.000 -7% -20% -27%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=191'),
  ('SUS_AUTOCONSUMO_MW', 'sustentabilidade', 'Capacidade instalada de autoconsumo', 4.96, 'MW', 'Capacidade instalada de autoconsumo energético de 4,96 MW, dos quais 0,4 MW instalados em 2025.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  ('SUS_AUTOCONSUMO_2025_MW', 'sustentabilidade', 'Capacidade de autoconsumo instalada em 2025', 0.4, 'MW', 'Capacidade instalada de autoconsumo energético de 4,96 MW, dos quais 0,4 MW instalados em 2025.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  ('SUS_META_AUTOCONSUMO', 'sustentabilidade', 'Compromisso de capacidade renovável para autoconsumo até 2030', 15, 'MW', 'Instalação de 15 MW de capacidade renovável para autoconsumo - 2030 0,4 MW 33%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_FROTA_ELETRIFICADA', 'sustentabilidade', 'Frota eletrificada em 2025', 64, '%', 'Eletrificação de 80% da frota - 2030 64% 80%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_FROTA_9M26', 'sustentabilidade', 'Frota eletrificada em setembro de 2026', 66, '%', 'Electrified fleet % 66 63 3.0 p.p.', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('SUS_AGUA_2025', 'sustentabilidade', 'Água consumida em 2025', 16693, 'm3', '97.159.064 16.693 97.142.371 102.233.068 17.328 102.215.740 111.168.410 21.193 111.147.216', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=219'),
  ('SUS_AGUA_2024', 'sustentabilidade', 'Água consumida em 2024', 17328, 'm3', '97.159.064 16.693 97.142.371 102.233.068 17.328 102.215.740 111.168.410 21.193 111.147.216', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=219'),
  ('SUS_AGUA_2023', 'sustentabilidade', 'Água consumida em 2023', 21193, 'm3', '97.159.064 16.693 97.142.371 102.233.068 17.328 102.215.740 111.168.410 21.193 111.147.216', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=219'),
  ('SUS_AGUA_2022', 'sustentabilidade', 'Água consumida em 2022 (ano base)', 21952, 'm3', '128.045.193 21.952 128.023.241', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=194'),
  ('SUS_AGUA_MAR_2025', 'sustentabilidade', 'Água do mar captada e devolvida em 2025', 97075598, 'm3', '97.075.598 - 97.075.598', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=219'),
  ('SUS_AGUA_VAR_2022', 'sustentabilidade', 'Redução do consumo de água face a 2022', -24, '%', 'já permitiram uma redução de 24%, face ao ano base de 2022 (-5.259 m3)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=218'),
  ('SUS_AGUA_VAR_2022_M3', 'sustentabilidade', 'Redução do consumo de água face a 2022, em m3', -5259, 'm3', 'já permitiram uma redução de 24%, face ao ano base de 2022 (-5.259 m3)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=218'),
  ('SUS_META_AGUA', 'sustentabilidade', 'Compromisso de redução do consumo de água até 2030, face a 2022', -40, '%', 'com o objetivo de alcançar, até 2030, uma redução de 40% no consumo de água, tendo como referência o ano de 2022', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=218'),
  ('SUS_RESIDUOS_2025', 'sustentabilidade', 'Resíduos produzidos em 2025, todos valorizados', 4591, 'ton', 'Resíduos produzidos dos quais 100% valorizados', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=217'),
  ('SUS_CSA_2025', 'sustentabilidade', 'Pontuação no Corporate Sustainability Assessment da S&P em 2025', 78, 'pontos', 'Em 2025, a REN alcançou 78 pontos no Corporate Sustainability Assessment da S&P, uma subida de 15 pontos face a 2024', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  ('SUS_CSA_SUBIDA', 'sustentabilidade', 'Subida da pontuação da S&P face a 2024', 15, 'pontos', 'Em 2025, a REN alcançou 78 pontos no Corporate Sustainability Assessment da S&P, uma subida de 15 pontos face a 2024', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  ('SUS_CDP', 'sustentabilidade', 'Classificação CDP Climate Change em 2025: A', null, null, 'manteve a classificação A no CDP e a classificação ESG AAA da MSCI, as pontuações máximas atribuídas, bem como o estatuto Prime no ISS', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  ('SUS_MSCI', 'sustentabilidade', 'Classificação ESG da MSCI em 2025: AAA', null, null, 'manteve a classificação A no CDP e a classificação ESG AAA da MSCI, as pontuações máximas atribuídas, bem como o estatuto Prime no ISS', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  ('SUS_ISS', 'sustentabilidade', 'Estatuto no ISS em 2025: Prime', null, null, 'manteve a classificação A no CDP e a classificação ESG AAA da MSCI, as pontuações máximas atribuídas, bem como o estatuto Prime no ISS', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  ('SUS_CDP_FORNECEDORES', 'sustentabilidade', 'Classificação CDP Supplier Engagement em 2025: A', null, null, 'Melhoria do rating CDP Supplier Engagement para A', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=13'),
  ('SUS_TIME', 'sustentabilidade', 'Distinção da revista TIME', 500, 'empresas', 'Revista TIME distingue REN como uma das 500 empresas mais sustentáveis do mundo', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=14'),
  ('SUS_FT', 'sustentabilidade', 'Financial Times: Europe’s Climate Leaders 2025', null, null, 'REN nomeada pelo Financial Times como uma das Europe’s Climate Leaders 2025 pelo progresso na redução das emissões de GEE', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=13'),
  ('SUS_TAX_VN_2025', 'sustentabilidade', 'Volume de negócios alinhado com a Taxonomia em 2025', 67.5, '%', 'VOLUME DE NEGÓCIOS 647.906.883 68,8 437.168.115 67,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_CAPEX_2025', 'sustentabilidade', 'CAPEX alinhado com a Taxonomia em 2025', 77.2, '%', 'CAPEX 474.864.807 90,3 366.718.408 77,2', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_OPEX_2025', 'sustentabilidade', 'OPEX alinhado com a Taxonomia em 2025', 69.6, '%', 'OPEX 20.864.291 74,9 14.513.752 69,6', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_VN_2024', 'sustentabilidade', 'Volume de negócios alinhado com a Taxonomia em 2024', 67.1, '%', '421.832.699 67,1', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_CAPEX_2024', 'sustentabilidade', 'CAPEX alinhado com a Taxonomia em 2024', 87.7, '%', '323.075.094 87,7', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_OPEX_2024', 'sustentabilidade', 'OPEX alinhado com a Taxonomia em 2024', 67.8, '%', '11.019.640 67,8', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_VN_ELEG', 'sustentabilidade', 'Volume de negócios elegível para a Taxonomia em 2025', 68.8, '%', 'VOLUME DE NEGÓCIOS 647.906.883 68,8 437.168.115 67,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_CAPEX_ELEG', 'sustentabilidade', 'CAPEX elegível para a Taxonomia em 2025', 90.3, '%', 'CAPEX 474.864.807 90,3 366.718.408 77,2', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_VN_9M26', 'sustentabilidade', 'Volume de negócios alinhado com a Taxonomia, janeiro a setembro de 2026', 69.6, '%', 'Revenues aligned with EU Taxonomy % 69.6 67.0 2.6 p.p.', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('SUS_TAX_CAPEX_9M26', 'sustentabilidade', 'CAPEX alinhado com a Taxonomia, janeiro a setembro de 2026', 85, '%', 'Capex aligned with EU taxonomy % 85.0 89.7 -4.7 p.p.', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('SUS_TAX_CAPEX_9M25', 'sustentabilidade', 'CAPEX alinhado com a Taxonomia, janeiro a setembro de 2025', 89.7, '%', 'Capex aligned with EU taxonomy % 85.0 89.7 -4.7 p.p.', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('SUS_TAX_OPEX_9M26', 'sustentabilidade', 'OPEX alinhado com a Taxonomia, janeiro a setembro de 2026', 69.8, '%', 'Opex aligned with EU taxonomy % 69.8 67.5 2.3 p.p.', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('SUS_A12_9M26', 'sustentabilidade', 'Emissões de âmbitos 1 e 2 de janeiro a setembro de 2026', 88912, 'tCO2eq', '88 912 88 671 0.3%', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('SUS_A12_9M25', 'sustentabilidade', 'Emissões de âmbitos 1 e 2 de janeiro a setembro de 2025', 88671, 'tCO2eq', '88 912 88 671 0.3%', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('SUS_ENERGIA_9M26', 'sustentabilidade', 'Consumo de energia de janeiro a setembro de 2026', 1062350, 'MWh', 'Energy consumption UNIT 1 MWh 9M26 1 062 350 9M25 YoY 988 855 7.4%', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('SUS_ENERGIA_9M25', 'sustentabilidade', 'Consumo de energia de janeiro a setembro de 2025', 988855, 'MWh', 'Energy consumption UNIT 1 MWh 9M26 1 062 350 9M25 YoY 988 855 7.4%', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('SUS_CONSERVACAO_9M26', 'sustentabilidade', 'Investimento em conservação ambiental, janeiro a setembro de 2026', 5.2, 'M€', 'M€ 5.2 5.3 -1.9%', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('PES_TOTAL_2025', 'pessoas', 'Colaboradores no fim de 2025', 792, 'n.º', 'Número de colaboradores 593 199 792 581 194 775 560 188 748', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('PES_HOMENS_2025', 'pessoas', 'Homens no fim de 2025', 593, 'n.º', 'Número de colaboradores 593 199 792 581 194 775 560 188 748', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('PES_MULHERES_2025', 'pessoas', 'Mulheres no fim de 2025', 199, 'n.º', 'Número de colaboradores 593 199 792 581 194 775 560 188 748', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('PES_TOTAL_2024', 'pessoas', 'Colaboradores no fim de 2024', 775, 'n.º', 'Número de colaboradores 593 199 792 581 194 775 560 188 748', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('PES_HOMENS_2024', 'pessoas', 'Homens no fim de 2024', 581, 'n.º', 'Número de colaboradores 593 199 792 581 194 775 560 188 748', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('PES_MULHERES_2024', 'pessoas', 'Mulheres no fim de 2024', 194, 'n.º', 'Número de colaboradores 593 199 792 581 194 775 560 188 748', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('PES_TOTAL_2023', 'pessoas', 'Colaboradores no fim de 2023', 748, 'n.º', 'Número de colaboradores 593 199 792 581 194 775 560 188 748', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('PES_HOMENS_2023', 'pessoas', 'Homens no fim de 2023', 560, 'n.º', 'Número de colaboradores 593 199 792 581 194 775 560 188 748', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('PES_MULHERES_2023', 'pessoas', 'Mulheres no fim de 2023', 188, 'n.º', 'Número de colaboradores 593 199 792 581 194 775 560 188 748', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('PES_PERMANENTES_2025', 'pessoas', 'Colaboradores do quadro permanente no fim de 2025', 787, 'n.º', 'Número de colaboradores quadro permanente 589 198 787', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=249'),
  ('PES_PORTUGAL', 'pessoas', 'Colaboradores em Portugal no fim de 2025', 767, 'n.º', 'Dos 792 colaboradores, 767 estão em Portugal e 25 no Chile.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=248'),
  ('PES_CHILE', 'pessoas', 'Colaboradores no Chile no fim de 2025', 25, 'n.º', 'Dos 792 colaboradores, 767 estão em Portugal e 25 no Chile.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=248'),
  ('PES_MULHERES_PCT', 'pessoas', 'Mulheres no total de colaboradores em 2025', 25.1, '%', '25,1%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=248'),
  ('PES_IDADE_2025', 'pessoas', 'Idade média dos colaboradores em 2025', 44.7, 'anos', 'Idade média global 44,7 44,8 45,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=250'),
  ('PES_IDADE_2023', 'pessoas', 'Idade média dos colaboradores em 2023', 45.5, 'anos', 'Idade média global 44,7 44,8 45,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=250'),
  ('PES_ANTIGUIDADE_2025', 'pessoas', 'Antiguidade média em 2025', 15.1, 'anos', 'Antiguidade média global 15,1 15,6 16,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=250'),
  ('PES_FLEXIVEL', 'pessoas', 'Colaboradores com horário flexível', 74.5, '%', 'cerca de 74,5% dos colaboradores têm um horário flexível', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=248'),
  ('PES_LICENCIADOS', 'pessoas', 'Colaboradores com formação superior em 2025', 71.8, '%', 'O peso dos colaboradores licenciados na REN é de 71,8%.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=252'),
  ('PES_STEM', 'pessoas', 'Colaboradores em áreas STEM em 2025', 437, 'n.º', 'N.º de colaboradores em áreas STEM 437 423 393', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=252'),
  ('PES_STEM_PCT', 'pessoas', 'Colaboradores em áreas STEM, em percentagem', 55.2, '%', 'Aproximadamente 55,2% do nosso quadro de colaboradores estão alocados a áreas relacionadas às STEM, sendo 23% dos cargos ocupados por mulheres.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=252'),
  ('PES_ENTRADAS_2025', 'pessoas', 'Novos colaboradores em 2025', 58, 'n.º', 'Em 2025 entraram na REN 58 novos colaboradores.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('PES_SAIDAS_2025', 'pessoas', 'Saídas de colaboradores em 2025', 41, 'n.º', 'Em 2025 saíram da REN 41 colaboradores.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('PES_ROTATIVIDADE_2025', 'pessoas', 'Taxa de rotatividade em 2025', 6.3, '%', 'Rotatividade global (%) 6,3 7,7 6,8 Taxa de saídas voluntárias (%) 2,2 2,3 2,7', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('PES_ROTATIVIDADE_2024', 'pessoas', 'Taxa de rotatividade em 2024', 7.7, '%', 'Rotatividade global (%) 6,3 7,7 6,8 Taxa de saídas voluntárias (%) 2,2 2,3 2,7', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('PES_ROTATIVIDADE_2023', 'pessoas', 'Taxa de rotatividade em 2023', 6.8, '%', 'Rotatividade global (%) 6,3 7,7 6,8 Taxa de saídas voluntárias (%) 2,2 2,3 2,7', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('PES_SAIDAS_VOLUNTARIAS', 'pessoas', 'Taxa de saídas voluntárias em 2025', 2.2, '%', 'Rotatividade global (%) 6,3 7,7 6,8 Taxa de saídas voluntárias (%) 2,2 2,3 2,7', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('PES_CONTRATACOES_2025', 'pessoas', 'Taxa de novas contratações em 2025', 7.3, '%', 'Taxa de novas contratações global (%) 7,3 9,4 8,7', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('PES_RECRUTAMENTO_INTERNO', 'pessoas', 'Taxa de recrutamento interno em 2025', 35, '%', 'Taxa de recrutamento interno (%) 35 32,6 44,0', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=251'),
  ('PES_GESTAO_MULHERES', 'pessoas', 'Mulheres em cargos de gestão de primeira linha em 2025', 40, '%', 'Ter mais de 1/3 das posições de gestão de primeira linha ocupadas por mulheres - 2030 40%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('PES_TOTAL_9M26', 'pessoas', 'Colaboradores em setembro de 2026', 822, 'n.º', 'Employees No 822 792 3.8 %', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('PES_TOTAL_9M26_NOTICIA', 'pessoas', 'Colaboradores em setembro de 2026, no comunicado', 822, 'n.º', 'Nos custos com pessoal destaca-se o aumento de colaboradores para 822', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren'),
  ('PES_DOMESTICO_9M26', 'pessoas', 'Pessoas no negócio doméstico em setembro de 2026', 795, 'n.º', 'General increases and headcount increase (+3% growth YoY, achieving 795 people in September 2026)', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=16'),
  ('PES_HORAS_2025', 'pessoas', 'Horas de formação em 2025', 53340, 'h', 'N.º de horas de formação por género 2025 2024 2023 Total 53.340 36.538 37.726 Homens 43.586 26.316 28.125 Mulheres 9.754 10.222 9.601', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('PES_HORAS_2024', 'pessoas', 'Horas de formação em 2024', 36538, 'h', 'N.º de horas de formação por género 2025 2024 2023 Total 53.340 36.538 37.726 Homens 43.586 26.316 28.125 Mulheres 9.754 10.222 9.601', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('PES_HORAS_2023', 'pessoas', 'Horas de formação em 2023', 37726, 'h', 'N.º de horas de formação por género 2025 2024 2023 Total 53.340 36.538 37.726 Homens 43.586 26.316 28.125 Mulheres 9.754 10.222 9.601', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('PES_HORAS_HOMENS_2025', 'pessoas', 'Horas de formação dos homens em 2025', 43586, 'h', 'N.º de horas de formação por género 2025 2024 2023 Total 53.340 36.538 37.726 Homens 43.586 26.316 28.125 Mulheres 9.754 10.222 9.601', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('PES_HORAS_MULHERES_2025', 'pessoas', 'Horas de formação das mulheres em 2025', 9754, 'h', 'N.º de horas de formação por género 2025 2024 2023 Total 53.340 36.538 37.726 Homens 43.586 26.316 28.125 Mulheres 9.754 10.222 9.601', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('PES_AREA_CULTURA_2025', 'pessoas', 'Horas de formação em Cultura REN, 2025', 8552, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_AREA_CULTURA_2024', 'pessoas', 'Horas de formação em Cultura REN, 2024', 4129, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_AREA_CULTURA_2023', 'pessoas', 'Horas de formação em Cultura REN, 2023', 7686, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_AREA_GESTAO_2025', 'pessoas', 'Horas de formação em Gestão e liderança, 2025', 4235, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_AREA_GESTAO_2024', 'pessoas', 'Horas de formação em Gestão e liderança, 2024', 5411, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_AREA_GESTAO_2023', 'pessoas', 'Horas de formação em Gestão e liderança, 2023', 4052, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_AREA_DIGITAL_2025', 'pessoas', 'Horas de formação em Digital e inovação, 2025', 4694, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_AREA_DIGITAL_2024', 'pessoas', 'Horas de formação em Digital e inovação, 2024', 5760, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_AREA_DIGITAL_2023', 'pessoas', 'Horas de formação em Digital e inovação, 2023', 2715, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_AREA_TECNICA_2025', 'pessoas', 'Horas de formação em Técnica, 2025', 38859, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_AREA_TECNICA_2024', 'pessoas', 'Horas de formação em Técnica, 2024', 21239, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_AREA_TECNICA_2023', 'pessoas', 'Horas de formação em Técnica, 2023', 23273, 'h', 'Área de formação (horas) 2025 2024 2023 Cultura REN 8.552 4.129 7.686 Gestão e liderança 4.235 5.411 4.052 Digital e inovação 4.694 5.760 2.715 Técnica 38.859 21.239 23.273', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_MEDIA_HORAS_2025', 'pessoas', 'Média de horas de formação por colaborador em 2025', 67, 'h', 'Média de horas de formação 67 47 50', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_MEDIA_HORAS_2024', 'pessoas', 'Média de horas de formação por colaborador em 2024', 47, 'h', 'Média de horas de formação 67 47 50', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_COM_FORMACAO', 'pessoas', 'Colaboradores com formação em 2025', 100, '%', '% anual de colaboradores com formação 100 100 100', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_PARTICIPANTES_2025', 'pessoas', 'Participações em formação em 2025', 7302, 'n.º', 'N.º de participantes por género 2025 2024 2023 Total 7.302 6.346 5.727', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('PES_EFICACIA', 'pessoas', 'Índice de eficácia da formação em 2025', 93, '%', 'resultados muito positivos relativamente aos índices de monitorização da eficácia da formação (93%) e da satisfação da formação (91%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('PES_SATISFACAO_FORMACAO', 'pessoas', 'Índice de satisfação com a formação em 2025', 91, '%', 'resultados muito positivos relativamente aos índices de monitorização da eficácia da formação (93%) e da satisfação da formação (91%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=262'),
  ('PES_INVESTIMENTO_COLAB', 'pessoas', 'Valor médio investido em formação e desenvolvimento por colaborador', 817, '€', '817€ VALOR MÉDIO INVESTIDO EM FORMAÇÃO E DESENVOLVIMENTO POR COLABORADOR', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=263'),
  ('PES_META_FORMACAO', 'pessoas', 'Compromisso de investir em formação de 2024 a 2027', 2, 'M€', 'Investir 2 M€ em formação', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('PES_FORMACAO_INVESTIDA', 'pessoas', 'Investido em formação em 2025, no compromisso de 2 M€ de 2024 a 2027', 0.65, 'M€', 'Investir 2 M€ em formação 2024 2027 0,65 M€ 67%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('PES_FORMACAO_ESG', 'pessoas', 'Colaboradores com formação ESG', 99.5, '%', 'Ter 100% dos colaboradores com formação ESG - 2030 99,5% 99,5%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('PES_TRAINEES', 'pessoas', 'Trainees em 2025', 16, 'n.º', 'Em 2025, o programa de Trainees REN recebeu 16 jovens talentos', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=254'),
  ('PES_TRAINEES_INTEGRADOS', 'pessoas', 'Trainees de 2025 integrados na empresa', 44, '%', 'Destes jovens, 44% foram integrados na empresa', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=254'),
  ('PES_FEIRAS', 'pessoas', 'Participações em eventos e feiras de emprego em 2025', 25, 'n.º', 'N.º de participações em eventos/feiras de emprego 25 2025 24 2024 18', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=253'),
  ('PES_SEG_HORAS_REN_H', 'pessoas', 'Horas trabalhadas pelos colaboradores da REN (homens) em 2025', 1022510, 'h', 'Colaboradores REN69 593 199 1.022.510 325.611 - - 2 - 7 - Empreiteiros e Prestadores de Serviços (EPS) 1.375 136 2.853.285 282.966 - - 24 - 734 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_SEG_HORAS_REN_M', 'pessoas', 'Horas trabalhadas pelos colaboradores da REN (mulheres) em 2025', 325611, 'h', 'Colaboradores REN69 593 199 1.022.510 325.611 - - 2 - 7 - Empreiteiros e Prestadores de Serviços (EPS) 1.375 136 2.853.285 282.966 - - 24 - 734 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_SEG_HORAS_EPS_H', 'pessoas', 'Horas trabalhadas pelos prestadores de serviços (homens) em 2025', 2853285, 'h', 'Colaboradores REN69 593 199 1.022.510 325.611 - - 2 - 7 - Empreiteiros e Prestadores de Serviços (EPS) 1.375 136 2.853.285 282.966 - - 24 - 734 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_SEG_HORAS_EPS_M', 'pessoas', 'Horas trabalhadas pelos prestadores de serviços (mulheres) em 2025', 282966, 'h', 'Colaboradores REN69 593 199 1.022.510 325.611 - - 2 - 7 - Empreiteiros e Prestadores de Serviços (EPS) 1.375 136 2.853.285 282.966 - - 24 - 734 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_SEG_ACIDENTES_REN', 'pessoas', 'Acidentes com baixa de colaboradores da REN em 2025', 2, 'n.º', 'Colaboradores REN69 593 199 1.022.510 325.611 - - 2 - 7 - Empreiteiros e Prestadores de Serviços (EPS) 1.375 136 2.853.285 282.966 - - 24 - 734 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_SEG_ACIDENTES_EPS', 'pessoas', 'Acidentes com baixa de prestadores de serviços em 2025', 24, 'n.º', 'Colaboradores REN69 593 199 1.022.510 325.611 - - 2 - 7 - Empreiteiros e Prestadores de Serviços (EPS) 1.375 136 2.853.285 282.966 - - 24 - 734 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_SEG_DIAS_REN', 'pessoas', 'Dias perdidos por colaboradores da REN em 2025', 7, 'dias', 'Colaboradores REN69 593 199 1.022.510 325.611 - - 2 - 7 - Empreiteiros e Prestadores de Serviços (EPS) 1.375 136 2.853.285 282.966 - - 24 - 734 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_SEG_DIAS_EPS', 'pessoas', 'Dias perdidos por prestadores de serviços em 2025', 734, 'dias', 'Colaboradores REN69 593 199 1.022.510 325.611 - - 2 - 7 - Empreiteiros e Prestadores de Serviços (EPS) 1.375 136 2.853.285 282.966 - - 24 - 734 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_SEG_MORTAIS', 'pessoas', 'Acidentes mortais em 2025 (colaboradores e prestadores de serviços)', 0, 'n.º', 'N.º de acidentes mortais: «-» para colaboradores da REN e para prestadores de serviços, homens e mulheres', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_SEG_DOENCA', 'pessoas', 'Casos de doença ocupacional em 2025', 1, 'n.º', 'Em 2025 registou-se um caso de doença ocupacional (colaborador REN).', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_IF_EPS_2025', 'pessoas', 'Índice de frequência eps em 2025', 5.1, 'acidentes por milhão de horas', 'Índice de frequência: EPS 5,1 (2025), 5,5 (2024), 7,6 (2023); Global REN 3,8, 3,9, 5,9; Colaboradores 0,7, 0,0, 1,8', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IF_EPS_2024', 'pessoas', 'Índice de frequência eps em 2024', 5.5, 'acidentes por milhão de horas', 'Índice de frequência: EPS 5,1 (2025), 5,5 (2024), 7,6 (2023); Global REN 3,8, 3,9, 5,9; Colaboradores 0,7, 0,0, 1,8', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IF_EPS_2023', 'pessoas', 'Índice de frequência eps em 2023', 7.6, 'acidentes por milhão de horas', 'Índice de frequência: EPS 5,1 (2025), 5,5 (2024), 7,6 (2023); Global REN 3,8, 3,9, 5,9; Colaboradores 0,7, 0,0, 1,8', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IF_GLOBAL_2025', 'pessoas', 'Índice de frequência global em 2025', 3.8, 'acidentes por milhão de horas', 'Índice de frequência: EPS 5,1 (2025), 5,5 (2024), 7,6 (2023); Global REN 3,8, 3,9, 5,9; Colaboradores 0,7, 0,0, 1,8', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IF_GLOBAL_2024', 'pessoas', 'Índice de frequência global em 2024', 3.9, 'acidentes por milhão de horas', 'Índice de frequência: EPS 5,1 (2025), 5,5 (2024), 7,6 (2023); Global REN 3,8, 3,9, 5,9; Colaboradores 0,7, 0,0, 1,8', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IF_GLOBAL_2023', 'pessoas', 'Índice de frequência global em 2023', 5.9, 'acidentes por milhão de horas', 'Índice de frequência: EPS 5,1 (2025), 5,5 (2024), 7,6 (2023); Global REN 3,8, 3,9, 5,9; Colaboradores 0,7, 0,0, 1,8', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IF_REN_2025', 'pessoas', 'Índice de frequência ren em 2025', 0.7, 'acidentes por milhão de horas', 'Índice de frequência: EPS 5,1 (2025), 5,5 (2024), 7,6 (2023); Global REN 3,8, 3,9, 5,9; Colaboradores 0,7, 0,0, 1,8', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IF_REN_2024', 'pessoas', 'Índice de frequência ren em 2024', 0, 'acidentes por milhão de horas', 'Índice de frequência: EPS 5,1 (2025), 5,5 (2024), 7,6 (2023); Global REN 3,8, 3,9, 5,9; Colaboradores 0,7, 0,0, 1,8', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IF_REN_2023', 'pessoas', 'Índice de frequência ren em 2023', 1.8, 'acidentes por milhão de horas', 'Índice de frequência: EPS 5,1 (2025), 5,5 (2024), 7,6 (2023); Global REN 3,8, 3,9, 5,9; Colaboradores 0,7, 0,0, 1,8', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IG_EPS_2025', 'pessoas', 'Índice de gravidade eps em 2025', 233.8, 'dias por milhão de horas', 'Índice de gravidade: EPS 233,8 (2025), 184,3 (2024), 404,3 (2023); Global REN 165,1, 131,2, 315,2; Colaboradores 5,2, 0,0, 89,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IG_EPS_2024', 'pessoas', 'Índice de gravidade eps em 2024', 184.3, 'dias por milhão de horas', 'Índice de gravidade: EPS 233,8 (2025), 184,3 (2024), 404,3 (2023); Global REN 165,1, 131,2, 315,2; Colaboradores 5,2, 0,0, 89,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IG_EPS_2023', 'pessoas', 'Índice de gravidade eps em 2023', 404.3, 'dias por milhão de horas', 'Índice de gravidade: EPS 233,8 (2025), 184,3 (2024), 404,3 (2023); Global REN 165,1, 131,2, 315,2; Colaboradores 5,2, 0,0, 89,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IG_GLOBAL_2025', 'pessoas', 'Índice de gravidade global em 2025', 165.1, 'dias por milhão de horas', 'Índice de gravidade: EPS 233,8 (2025), 184,3 (2024), 404,3 (2023); Global REN 165,1, 131,2, 315,2; Colaboradores 5,2, 0,0, 89,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IG_GLOBAL_2024', 'pessoas', 'Índice de gravidade global em 2024', 131.2, 'dias por milhão de horas', 'Índice de gravidade: EPS 233,8 (2025), 184,3 (2024), 404,3 (2023); Global REN 165,1, 131,2, 315,2; Colaboradores 5,2, 0,0, 89,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IG_GLOBAL_2023', 'pessoas', 'Índice de gravidade global em 2023', 315.2, 'dias por milhão de horas', 'Índice de gravidade: EPS 233,8 (2025), 184,3 (2024), 404,3 (2023); Global REN 165,1, 131,2, 315,2; Colaboradores 5,2, 0,0, 89,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IG_REN_2025', 'pessoas', 'Índice de gravidade ren em 2025', 5.2, 'dias por milhão de horas', 'Índice de gravidade: EPS 233,8 (2025), 184,3 (2024), 404,3 (2023); Global REN 165,1, 131,2, 315,2; Colaboradores 5,2, 0,0, 89,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IG_REN_2024', 'pessoas', 'Índice de gravidade ren em 2024', 0, 'dias por milhão de horas', 'Índice de gravidade: EPS 233,8 (2025), 184,3 (2024), 404,3 (2023); Global REN 165,1, 131,2, 315,2; Colaboradores 5,2, 0,0, 89,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IG_REN_2023', 'pessoas', 'Índice de gravidade ren em 2023', 89.5, 'dias por milhão de horas', 'Índice de gravidade: EPS 233,8 (2025), 184,3 (2024), 404,3 (2023); Global REN 165,1, 131,2, 315,2; Colaboradores 5,2, 0,0, 89,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IF_EPS_VAR', 'pessoas', 'Variação do índice de frequência dos prestadores de serviços em 2025', -7, '%', 'verificou-se um ligeiro decréscimo (7%) face a 2024. O índice de gravidade teve um aumento de 27% face ao ano anterior.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IG_EPS_VAR', 'pessoas', 'Variação do índice de gravidade dos prestadores de serviços em 2025', 27, '%', 'verificou-se um ligeiro decréscimo (7%) face a 2024. O índice de gravidade teve um aumento de 27% face ao ano anterior.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=273'),
  ('PES_IF_GLOBAL_9M26', 'pessoas', 'Índice de frequência global de janeiro a setembro de 2026', 5.9, 'acidentes por milhão de horas', 'Accident frequency index (Global REN)3 No 5.9 4.3 37.2%', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('PES_IF_GLOBAL_9M25', 'pessoas', 'Índice de frequência global de janeiro a setembro de 2025', 4.3, 'acidentes por milhão de horas', 'Accident frequency index (Global REN)3 No 5.9 4.3 37.2%', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('PES_ABSENTISMO_2025', 'pessoas', 'Taxa de absentismo em 2025', 2.1, '%', 'Taxa de absentismo global (%) 2,1 1,9 2,0', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=274'),
  ('PES_ABSENTISMO_DOENCA', 'pessoas', 'Taxa de absentismo por doença em 2025', 1.1, '%', 'Taxa de absentismo por doença (%) 1,1 1,0 1,2', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=274'),
  ('PES_INCIDENTES_INVESTIGADOS', 'pessoas', 'Incidentes técnicos investigados na RNT em 2025', 6, 'n.º', 'Durante este ano foram investigados seis incidentes técnicos ocorridos em infraestruturas e instalações da Rede Nacional de Transporte de eletricidade.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=274'),
  ('PES_TM_HORAS', 'pessoas', 'Horas trabalhadas na Transemel sem acidentes ou doenças profissionais', 1000000, 'h', 'Transemel ultrapassa um milhão de horas trabalhadas sem acidentes ou doenças profissionais', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=14'),
  ('PES_SEG_EPS_H', 'pessoas', 'Trabalhadores de prestadores de serviços (homens) em 2025', 1375, 'n.º', 'Colaboradores REN69 593 199 1.022.510 325.611 - - 2 - 7 - Empreiteiros e Prestadores de Serviços (EPS) 1.375 136 2.853.285 282.966 - - 24 - 734 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_SEG_EPS_M', 'pessoas', 'Trabalhadores de prestadores de serviços (mulheres) em 2025', 136, 'n.º', 'Colaboradores REN69 593 199 1.022.510 325.611 - - 2 - 7 - Empreiteiros e Prestadores de Serviços (EPS) 1.375 136 2.853.285 282.966 - - 24 - 734 -', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=272'),
  ('PES_FORMACAO_PROGRESSO', 'pessoas', 'Desempenho face ao compromisso de investir 2 M€ em formação', 67, '%', 'Investir 2 M€ em formação 2024 2027 0,65 M€ 67%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_COMP_A12', 'sustentabilidade', 'Desempenho face ao objetivo em 2025: Redução das emissões de âmbito 1 e 2 em 60%', 95, '%', 'Redução das emissões de âmbito 1 e 2 em 60%18 2019 2030 -1% 95%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_COMP_A3', 'sustentabilidade', 'Desempenho face ao objetivo em 2025: Redução das emissões de âmbito 3 em 30%', 97, '%', 'Redução das emissões de âmbito 3 em 30% 2021 2030 -2% 97%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_COMP_SF6', 'sustentabilidade', 'Desempenho face ao objetivo em 2025: Redução das emissões de SF6 em 50%', 28, '%', 'Redução das emissões de SF6 em 50% 2023 2030 17% 28%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_COMP_CH4', 'sustentabilidade', 'Desempenho face ao objetivo em 2025: Redução das emissões de CH4 em 30%', 0, '%', 'Redução das emissões de CH4 em 30% 2023 2030 -32% 0%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_COMP_FROTA', 'sustentabilidade', 'Desempenho face ao objetivo em 2025: Eletrificação de 80% da frota', 80, '%', 'Eletrificação de 80% da frota - 2030 64% 80%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_COMP_AUTOCONSUMO', 'sustentabilidade', 'Desempenho face ao objetivo em 2025: Instalação de 15 MW de capacidade renovável para autoconsumo', 33, '%', 'Instalação de 15 MW de capacidade renovável para autoconsumo - 2030 0,4 MW 33%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_COMP_SBTI', 'sustentabilidade', 'Desempenho face ao objetivo em 2025: Contratação de 50% do volume a fornecedores alinhados com o SBTi', 92, '%', 'Contratação de 50% do volume a fornecedores alinhados com o SBTi - 2030 46% 92%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_COMP_ESG', 'sustentabilidade', 'Desempenho face ao objetivo em 2025: Ter 100% dos colaboradores com formação ESG', 99.5, '%', 'Ter 100% dos colaboradores com formação ESG - 2030 99,5% 99,5%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_SBTI_2025', 'sustentabilidade', 'Volume de compras a fornecedores alinhados com o SBTi em 2025', 46, '%', 'Contratação de 50% do volume a fornecedores alinhados com o SBTi - 2030 46% 92%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('SUS_ENERGIA_FV_2025', 'sustentabilidade', 'Produção solar fotovoltaica para autoconsumo em 2025', 3269, 'MWh', '3.269 2.826 302 16% 886 487 - 82%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=189'),
  ('SUS_ENERGIA_TERMICO_2025', 'sustentabilidade', 'Produção solar térmica para autoconsumo em 2025', 886, 'MWh', '3.269 2.826 302 16% 886 487 - 82%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=189'),
  ('SUS_ENERGIA_VAR_MWH', 'sustentabilidade', 'Aumento do consumo total de energia em 2025', 25948, 'MWh', 'verificou-se um acréscimo do consumo total de energia de cerca de 2% (25.948 MWh)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=188'),
  ('SUS_AGUA_REDE_2025', 'sustentabilidade', 'Água da rede consumida em 2025', 11685, 'm3', '58.423 11.685 46.739', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=219'),
  ('SUS_AGUA_FURO_2025', 'sustentabilidade', 'Água de furo consumida em 2025', 5009, 'm3', '25.043 5.009 20.035', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=219'),
  ('SUS_TAX_VN_TOTAL_EUR', 'sustentabilidade', 'Volume de negócios total na Taxonomia em 2025', 647906883, '€', 'VOLUME DE NEGÓCIOS 647.906.883 68,8 437.168.115 67,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_VN_ALINHADO_EUR', 'sustentabilidade', 'Volume de negócios alinhado com a Taxonomia em 2025', 437168115, '€', 'VOLUME DE NEGÓCIOS 647.906.883 68,8 437.168.115 67,5', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_CAPEX_TOTAL_EUR', 'sustentabilidade', 'CAPEX total na Taxonomia em 2025', 474864807, '€', 'CAPEX 474.864.807 90,3 366.718.408 77,2', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_CAPEX_ALINHADO_EUR', 'sustentabilidade', 'CAPEX alinhado com a Taxonomia em 2025', 366718408, '€', 'CAPEX 474.864.807 90,3 366.718.408 77,2', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_OPEX_TOTAL_EUR', 'sustentabilidade', 'OPEX total na Taxonomia em 2025', 20864291, '€', 'OPEX 20.864.291 74,9 14.513.752 69,6', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_OPEX_ALINHADO_EUR', 'sustentabilidade', 'OPEX alinhado com a Taxonomia em 2025', 14513752, '€', 'OPEX 20.864.291 74,9 14.513.752 69,6', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('SUS_TAX_OPEX_ELEG', 'sustentabilidade', 'OPEX elegível para a Taxonomia em 2025', 74.9, '%', 'OPEX 20.864.291 74,9 14.513.752 69,6', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=237'),
  ('PES_TOTAL_9M25', 'pessoas', 'Colaboradores em setembro de 2025', 792, 'n.º', 'Employees No 822 792 3.8 %', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('PES_TOTAL_9M26_VAR', 'pessoas', 'Variação dos colaboradores de setembro de 2025 a setembro de 2026', 3.8, '%', 'Employees No 822 792 3.8 %', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('PES_IF_9M26_VAR', 'pessoas', 'Variação do índice de frequência global de janeiro a setembro de 2026', 37.2, '%', 'No 5.9 4.3 37.2%', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf#page=23'),
  ('TEL_FIBRA_KM', 'telecom', 'Cabo de fibra ótica da RENTELECOM', 8100, 'km', '8.100 km — CABO DE FIBRA ÓTICA RENTELECOM', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=12'),
  ('TEL_CENTROS_DADOS', 'telecom', 'Centros de dados da REN Telecom em Portugal (Ermesinde e Riba de Ave)', 2, 'n.º', 'a REN Telecom oferece serviços de alojamento em dois centros de dados localizados em Portugal (Ermesinde e Riba de Ave)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=77'),
  ('TEL_RECEITAS_OPERADORES', 'telecom', 'Receitas de 2025 dos operadores de telecomunicações', 58, '%', 'com as receitas divididas entre o mercado empresarial (42%) e os operadores de telecomunicações (58%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  ('TEL_RECEITAS_EMPRESARIAL', 'telecom', 'Receitas de 2025 do mercado empresarial', 42, '%', 'com as receitas divididas entre o mercado empresarial (42%) e os operadores de telecomunicações (58%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  ('TEL_VN_VAR', 'telecom', 'Variação do volume de negócios da REN Telecom em 2025', -3, '%', 'a REN Telecom reduziu o seu volume de negócios (-3%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  ('TEL_CENTROS_VAR', 'telecom', 'Variação das receitas dos serviços de centro de dados em 2025', -2, '%', 'Verificou-se um decréscimo nas receitas provenientes dos serviços de centro de dados (-2%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  ('TEL_FIBRAS_VAR', 'telecom', 'Variação das receitas de aluguer de fibras óticas em 2025', -7, '%', 'A área de aluguer de fibras óticas, em particular, apesar da redução verificada (-7%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  ('TEL_CIRCUITOS_VAR', 'telecom', 'Variação das receitas de aluguer de circuitos em 2025', -10, '%', 'No segmento de aluguer de circuitos, as receitas reduziram em relação ao ano anterior (-10%), resultado do término de contratos que estavam suportados em ativos que foram alienados pela concessionária.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  ('TEL_PROJETOS', 'telecom', 'Receitas de projetos e serviços de gestão e manutenção em 2025', null, null, 'Na área de projetos e serviços de gestão e manutenção, registou-se uma manutenção das receitas, como esperado.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  ('TEL_EVENTOS', 'telecom', 'Eventos nacionais e internacionais em que a REN Telecom participou em 2025', 8, 'n.º', 'A empresa participou em oito eventos nacionais e internacionais nos quais realizou mais de 80 reuniões presenciais com clientes atuais e potenciais.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  ('TEL_REUNIOES_MAIS_DE', 'telecom', 'Reuniões presenciais com clientes atuais e potenciais em 2025', 80, 'n.º', 'A empresa participou em oito eventos nacionais e internacionais nos quais realizou mais de 80 reuniões presenciais com clientes atuais e potenciais.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  ('TEL_DETIDA', 'telecom', 'Participação da REN na RENTELECOM', 100, '%', '100% Operadora de redes públicas de telecomunicações detida pela REN', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=78'),
  ('TEL_REDE_NEUTRA', 'telecom', 'A rede da REN Telecom', null, null, 'A REN Telecom disponibiliza acesso às fibras óticas da maior e mais estável rede troncal neutra em Portugal, destacando-se pelo maior número de interligações entre Portugal e Espanha.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=77'),
  ('TEL_CRIACAO', 'telecom', 'Ano de criação da RENTELECOM', 2002, 'ano', 'A RENTELECOM — Comunicações, S.A. (REN Telecom), criada em 2002', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=77'),
  ('COM_VOLUME_2025', 'compras', 'Volume global de compras do Grupo em 2025', 389, 'M€', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_VOLUME_2024', 'compras', 'Volume global de compras do Grupo em 2024', 522, 'M€', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_VOLUME_2023', 'compras', 'Volume global de compras do Grupo em 2023', 474, 'M€', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_VOLUME_DC_2025', 'compras', 'Volume de compras da Direção de Compras em 2025', 348, 'M€', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_VOLUME_DC_2024', 'compras', 'Volume de compras da Direção de Compras em 2024', 492, 'M€', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_VOLUME_DC_2023', 'compras', 'Volume de compras da Direção de Compras em 2023', 445, 'M€', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_PROCESSOS_2025', 'compras', 'Processos de compra adjudicados em 2025', 1315, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_PROCESSOS_2024', 'compras', 'Processos de compra adjudicados em 2024', 1428, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_PROCESSOS_2023', 'compras', 'Processos de compra adjudicados em 2023', 1303, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_PROCESSOS_DC_2025', 'compras', 'Processos adjudicados pela Direção de Compras em 2025', 383, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_PROCESSOS_DC_2024', 'compras', 'Processos adjudicados pela Direção de Compras em 2024', 372, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_PROCESSOS_DC_2023', 'compras', 'Processos adjudicados pela Direção de Compras em 2023', 330, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_QUALIFICACOES_2025', 'compras', 'Qualificações de fornecedores em 2025', 250, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_QUALIFICACOES_2024', 'compras', 'Qualificações de fornecedores em 2024', 245, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_QUALIFICACOES_2023', 'compras', 'Qualificações de fornecedores em 2023', 254, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_QUALIFICADOS_2025', 'compras', 'Fornecedores qualificados em 2025', 164, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_QUALIFICADOS_2024', 'compras', 'Fornecedores qualificados em 2024', 160, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_QUALIFICADOS_2023', 'compras', 'Fornecedores qualificados em 2023', 176, 'n.º', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_VOLUME_VAR', 'compras', 'Variação do volume global de compras em 2025', -25, '%', 'Realizou-se, em 2025, um volume global de compras de 389 milhões de euros (menos 25% do que o valor registado em 2024), o que correspondeu a 1.315 processos de compra adjudicados.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_VOLUME_DC_VAR', 'compras', 'Variação do volume de compras da Direção de Compras em 2025', -29, '%', 'A Direção de Compras registou um volume global de compras de 348 milhões de euros, 29% abaixo quando comparado com o registado em 2024, o que correspondeu a 383 processos adjudicados.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_PAGAMENTO_DIAS', 'compras', 'Tempo médio de pagamento de faturas a fornecedores em 2025', 43, 'dias', 'Em 2025, o tempo médio de pagamento de faturas a fornecedores foi de 43 dias', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_PRAZOS', 'compras', 'Prazos de pagamento da maioria das faturas', null, null, 'a maioria das faturas emitidas pelos fornecedores do Grupo REN possui prazos de pagamento de 30 e 60 dias', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_LOCAIS_PT', 'compras', 'Compras a fornecedores locais em Portugal em 2025', 91.1, '%', '91,1% Compras efetuadas a fornecedores locais em Portugal', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=280'),
  ('COM_LOCAIS_CL', 'compras', 'Compras a fornecedores locais no Chile em 2025', 99.7, '%', '99,7% Compras efetuadas a fornecedores locais no Chile', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=280'),
  ('COM_SBTI_META', 'compras', 'Meta de volume contratado a fornecedores com metas SBTi definidas ou alinhadas até 2030', 50, '%', '50% do volume contratado a fornecedores com metas SBTi definidas ou alinhadas até 2030', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=280'),
  ('COM_SBTI_2025', 'compras', 'Volume contratado a fornecedores alinhados com o SBTi em 2025', 46, '%', 'Contratação de 50% do volume a fornecedores alinhados com o SBTi - 2030 46% 92%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=92'),
  ('COM_NIVEL_1', 'compras', 'Fornecedores qualificados de nível 1', 16, '%', 'Nível 1 16% dos fornecedores qualificados', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=295'),
  ('COM_NIVEL_2', 'compras', 'Fornecedores qualificados de nível 2', 71, '%', 'Nível 2 71% dos fornecedores qualificados', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=295'),
  ('COM_NIVEL_3', 'compras', 'Fornecedores qualificados de nível 3', 13, '%', 'Nível 3 13% dos fornecedores qualificados', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=295'),
  ('COM_ACADEMIA', 'compras', 'Participantes da Academia de Sustentabilidade desde a criação, em 2024', 139, 'n.º', 'Desde a sua criação a Academia já contou com 139 participantes.', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=88'),
  ('COM_PROCESSOS_VAR', 'compras', 'Variação dos processos de compra adjudicados em 2025', -8, '%', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_PROCESSOS_DC_VAR', 'compras', 'Variação dos processos adjudicados pela Direção de Compras em 2025', 3, '%', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_QUALIFICACOES_VAR', 'compras', 'Variação das qualificações de fornecedores em 2025', 2, '%', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('COM_QUALIFICADOS_VAR', 'compras', 'Variação dos fornecedores qualificados em 2025', 3, '%', '389 522 474 -25% 348 492 445 -29% 1.315 1.428 1.303 -8% 383 372 330 3% Número de qualificações 250 245 254 2% Número de fornecedores qualificados 164 160 176 3%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=294'),
  ('REG_EE_TEE_PP_2025', 'regulacao', 'Proveitos permitidos da atividade de Transporte de Energia Elétrica (TEE) da REN, com ajustamentos, considerados nas tarifas de 2025 (Quadro 5-16)', 372057, 'milhares de €', 'Proveitos permitidos da atividade de TEE do ORT (C/ ajustamentos)                                      372 057', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=98'),
  ('REG_EE_TEE_PP_2026', 'regulacao', 'Proveitos permitidos da atividade de Transporte de Energia Elétrica (TEE) da REN, com ajustamentos, para 2026 (Quadro 5-16)', 370662, 'milhares de €', 'Proveitos permitidos da atividade de TEE do ORT (C/ ajustamentos)                                      372 057           370 662', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=98'),
  ('REG_EE_TEE_PP_VAR_2026', 'regulacao', 'Variação dos proveitos permitidos da atividade de TEE (com ajustamentos), 2026 face a 2025', -0.4, '%', 'Proveitos permitidos da atividade de TEE do ORT (C/ ajustamentos)                                      372 057           370 662       -0,4%', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=98'),
  ('REG_EE_TEE_PP_SAJ_2025', 'regulacao', 'Proveitos permitidos da atividade de TEE da REN, sem ajustamentos de anos anteriores, tarifas de 2025 (Quadro 5-16)', 321023, 'milhares de €', 'Proveitos permitidos da atividade de TEE do ORT (S/ ajustamentos)                                      321 023', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=98'),
  ('REG_EE_TEE_PP_SAJ_2026', 'regulacao', 'Proveitos permitidos da atividade de TEE da REN, sem ajustamentos de anos anteriores, para 2026 (Quadro 5-16)', 369129, 'milhares de €', 'Proveitos permitidos da atividade de TEE do ORT (S/ ajustamentos)                                      321 023           369 129       15,0%', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=98'),
  ('REG_EE_GGS_PP_2025', 'regulacao', 'Proveitos permitidos da atividade de Gestão Global do Sistema (GGS) da REN, com ajustamentos, tarifas de 2025 (Quadro 5-9)', 287213, 'milhares de €', 'Proveitos permitidos da atividade de GGS do ORT (C/ ajustamentos)                                                      287 213', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=73'),
  ('REG_EE_GGS_PP_2026', 'regulacao', 'Proveitos permitidos da atividade de Gestão Global do Sistema (GGS) da REN, com ajustamentos, para 2026 (Quadro 5-9)', 314617, 'milhares de €', 'Proveitos permitidos da atividade de GGS do ORT (C/ ajustamentos)                                                      287 213           314 617', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=73'),
  ('REG_EE_GGS_PP_VAR_2026', 'regulacao', 'Variação dos proveitos permitidos da atividade de GGS (com ajustamentos), 2026 face a 2025', 9.5, '%', 'Proveitos permitidos da atividade de GGS do ORT (C/ ajustamentos)                                                      287 213           314 617             9,5%', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=73'),
  ('REG_EE_REN_PP_2026', 'regulacao', 'Proveitos permitidos totais da REN no setor elétrico (GGS + TEE), por atividade, em 2026 (Quadro 4-1)', 685279, 'milhares de €', 'REN                                                                  685 279', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=51'),
  ('REG_EE_WACC_TEE_2025', 'regulacao', 'Taxa de remuneração dos ativos das atividades de TEE e GGS considerada nas tarifas de 2025 (Quadro 3-5, coluna 2025 Tarifas)', 5.23, '%', 'Taxa de remuneração a aplicar aos ativos das atividades de TEE1,
                                                                                5,27%       5,23%        5,23%       5,21%       6,19%', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=38'),
  ('REG_EE_WACC_TEE_2026', 'regulacao', 'Taxa de remuneração dos ativos das atividades de TEE e GGS para 2026, 1.º ano do período de regulação 2026-2029 (Quadro 3-5)', 6.19, '%', 'Taxa de remuneração a aplicar aos ativos das atividades de TEE1,
                                                                                5,27%       5,23%        5,23%       5,21%       6,19%', 'https://www.erse.pt/media/5ycdh1pk/proveitos-e-ajustamentos-2026.pdf#page=38'),
  ('REG_EE_URT_REC_2025', 'regulacao', 'Proveitos a recuperar com as tarifas de Uso da Rede de Transporte (URT), tarifas de 2025 (Quadro 0-8)', 364993, 'milhares de €', 'Proveitos a recuperar com as tarifas de URT aplicadas pelo ORD                                            364 993', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=35'),
  ('REG_EE_URT_REC_2026', 'regulacao', 'Proveitos a recuperar com as tarifas de Uso da Rede de Transporte (URT) em 2026 (Quadro 0-8)', 378817, 'milhares de €', 'Proveitos a recuperar com as tarifas de URT aplicadas pelo ORD                                            364 993         378 817              13 823             3,8%', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=35'),
  ('REG_EE_UGS_ORT_REC_2025', 'regulacao', 'Proveitos a recuperar com a tarifa de Uso Global do Sistema do ORT (REN), tarifas de 2025 (Quadro 0-8)', 299929, 'milhares de €', '(1) Uso Global do Sistema do ORT (ao nível do Transporte)                                                 299 929', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=35'),
  ('REG_EE_UGS_ORT_REC_2026', 'regulacao', 'Proveitos a recuperar com a tarifa de Uso Global do Sistema do ORT (REN) em 2026 (Quadro 0-8)', 316449, 'milhares de €', '(1) Uso Global do Sistema do ORT (ao nível do Transporte)                                                 299 929         316 449              16 520              5,5%', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=35'),
  ('REG_EE_TEE_UNIT_2025', 'regulacao', 'Proveitos permitidos da atividade de TEE por unidade de energia, tarifas de 2025 (Figura 2-16, valor unitário)', 7.74, '€/MWh', '7,74                            7,85', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=82'),
  ('REG_EE_TEE_UNIT_2026', 'regulacao', 'Proveitos permitidos da atividade de TEE por unidade de energia, tarifas de 2026 (Figura 2-16, valor unitário)', 7.85, '€/MWh', '7,74                            7,85', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=82'),
  ('REG_EE_URT_VAR_2026', 'regulacao', 'Variação anual da tarifa de Uso da Rede de Transporte (URT) em Portugal continental, 2026 face a 2025 (Quadro 0-6)', 1.9, '%', 'Uso da Rede de Transporte                                              +1,9%', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=32'),
  ('REG_EE_UGS_VAR_2026', 'regulacao', 'Variação anual da tarifa de Uso Global do Sistema (UGS) em Portugal continental, 2026 face a 2025 (Quadro 0-6)', -5, '%', 'Tarifa de Uso Global do Sistema                                                -5,0%', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=32'),
  ('REG_EE_ACESSO_MAT_VAR_2026', 'regulacao', 'Variação anual das tarifas de Acesso às Redes de eletricidade em MAT, Portugal continental, 2026 face a 2025 (Quadro 0-5)', -2.9, '%', 'MAT                   -2,9%', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=30'),
  ('REG_EE_ACESSO_AT_VAR_2026', 'regulacao', 'Variação anual das tarifas de Acesso às Redes de eletricidade em AT, Portugal continental, 2026 face a 2025 (Quadro 0-5)', -0.8, '%', 'AT                    -0,8%', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=30'),
  ('REG_EE_ACESSO_MT_VAR_2026', 'regulacao', 'Variação anual das tarifas de Acesso às Redes de eletricidade em MT, Portugal continental, 2026 face a 2025 (Quadro 0-5)', 1.8, '%', 'MT                    +1,8%', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=30'),
  ('REG_EE_ACESSO_BTE_VAR_2026', 'regulacao', 'Variação anual das tarifas de Acesso às Redes de eletricidade em BTE, Portugal continental, 2026 face a 2025 (Quadro 0-5)', 2.7, '%', 'BTE                    +2,7%', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=30'),
  ('REG_EE_ACESSO_BTN_VAR_2026', 'regulacao', 'Variação anual das tarifas de Acesso às Redes de eletricidade em BTN, Portugal continental, 2026 face a 2025 (Quadro 0-5)', 3.5, '%', 'BTN                    +3,5%', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=30'),
  ('REG_GN_TRANSP_PP_2425', 'regulacao', 'Proveitos permitidos da atividade de Transporte de gás (REN Gasodutos), ano gás 2024-2025 (Quadro 4-18)', 78521, 'milhares de €', 'Proveitos permitidos para o ano gás t da atividade de Transporte de gás                                                                                                        78 521', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=131'),
  ('REG_GN_TRANSP_PP_2526', 'regulacao', 'Proveitos permitidos da atividade de Transporte de gás (REN Gasodutos), ano gás 2025-2026 (Quadro 4-18)', 76672, 'milhares de €', 'Proveitos permitidos para o ano gás t da atividade de Transporte de gás                                                                                                        78 521                                                                     76 672     -2,4%', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=131'),
  ('REG_GN_GTG_PP_2425', 'regulacao', 'Proveitos permitidos da atividade de Gestão Técnica Global do SNG (REN Gasodutos), parcela I da tarifa de UGS, ano gás 2024-2025 (Quadro 4-14)', 20859, 'milhares de €', 'Gestão Técnica Global do SNG, por aplicação da parcela I da tarifa de Uso
                                                                                                                                                                                                    20 859', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=123'),
  ('REG_GN_GTG_PP_2526', 'regulacao', 'Proveitos permitidos da atividade de Gestão Técnica Global do SNG (REN Gasodutos), parcela I da tarifa de UGS, ano gás 2025-2026 (Quadro 4-14)', 21585, 'milhares de €', '20 859                  13 479                 13 426                  21 585         3,5%
     H-I-J     Global do Sistema', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=123'),
  ('REG_GN_GNL_PP_2425', 'regulacao', 'Proveitos permitidos da atividade de Receção, Armazenamento e Regaseificação de GNL (REN Atlântico, Terminal de Sines), ano gás 2024-2025 (Quadro 4-2)', 32521, 'milhares de €', 'Proveitos permitidos da atividade de Receção, Armazenamento e Regaseificação de GNL do operador de terminal de GNL                                                                      32 521', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=100'),
  ('REG_GN_GNL_PP_2526', 'regulacao', 'Proveitos permitidos da atividade de Receção, Armazenamento e Regaseificação de GNL (REN Atlântico, Terminal de Sines), ano gás 2025-2026 (Quadro 4-2)', 31923, 'milhares de €', 'Proveitos permitidos da atividade de Receção, Armazenamento e Regaseificação de GNL do operador de terminal de GNL                                                                      32 521                                                              31 923     -1,8%', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=100'),
  ('REG_GN_AS_PP_2425', 'regulacao', 'Proveitos permitidos da atividade de Armazenamento Subterrâneo de gás (REN Armazenagem), ano gás 2024-2025 (Quadro 4-7)', 14945, 'milhares de €', 'Proveitos permitidos da atividade de Armazenamento Subterrâneo de gás                                                                                                     14 945', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=110'),
  ('REG_GN_AS_PP_2526', 'regulacao', 'Proveitos permitidos da atividade de Armazenamento Subterrâneo de gás (REN Armazenagem), ano gás 2025-2026 (Quadro 4-7)', 13940, 'milhares de €', 'Proveitos permitidos da atividade de Armazenamento Subterrâneo de gás                                                                                                     14 945                                                           13 940         -6,7%', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=110'),
  ('REG_GN_PORTGAS_PP_2425', 'regulacao', 'Proveitos permitidos da atividade de Distribuição de gás da REN Portgás Distribuição, tarifas 2024-2025 (Quadro 4-120)', 63055, 'milhares de €', 'Proveitos permitidos da atividade de Distribuição de gás, do operador de rede de distribuição k, previstos para o ano gás t                                    63 055', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=248'),
  ('REG_GN_PORTGAS_PP_2526', 'regulacao', 'Proveitos permitidos da atividade de Distribuição de gás da REN Portgás Distribuição, tarifas 2025-2026 (Quadro 4-120)', 70147, 'milhares de €', 'Proveitos permitidos da atividade de Distribuição de gás, do operador de rede de distribuição k, previstos para o ano gás t                                    63 055          70 147', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=248'),
  ('REG_GN_WACC_AP_2526', 'regulacao', 'Taxa de remuneração dos ativos regulados de Alta Pressão (transporte, GNL, armazenamento subterrâneo, GTG) prevista para 2025 e 2026 (Quadro 2-1)', 5.27, '%', 'Alta Pressão                       5,70%               5,24%            5,27%           5,27%', 'https://www.erse.pt/media/hmiolwgz/proveitos-e-ajustamentos-2025-2026.pdf#page=36'),
  ('REG_GN_URT_VAR_2526', 'regulacao', 'Variação tarifária da tarifa de Uso da Rede de Transporte de gás, ano gás 2025-2026 face a 2024-2025 (Quadro 0-4)', 6.4, '%', 'Tarifa de Uso da Rede de Transporte                                  +6,4%', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=20'),
  ('REG_GN_TERMINAL_VAR_2526', 'regulacao', 'Variação tarifária da tarifa de Uso do Terminal de GNL, ano gás 2025-2026 face a 2024-2025 (Quadro 0-4)', 8.3, '%', 'Tarifa de Uso do Terminal de GNL                                     +8,3%', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=20'),
  ('REG_GN_AS_VAR_2526', 'regulacao', 'Variação tarifária da tarifa de Uso do Armazenamento Subterrâneo, ano gás 2025-2026 face a 2024-2025 (Quadro 0-4)', 8.3, '%', 'Tarifa de Uso do Armazenamento Subterrâneo                           +8,3%', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=20'),
  ('REG_GN_UGS_VAR_2526', 'regulacao', 'Variação tarifária da tarifa de Uso Global do Sistema de gás, ano gás 2025-2026 face a 2024-2025 (Quadro 0-4)', 45.2, '%', 'Tarifa de Uso Global do Sistema                                  +45,2%', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=20'),
  ('REG_GN_ACESSO_AP_VAR_2526', 'regulacao', 'Variação tarifária das tarifas de Acesso às Redes de gás para clientes em Alta Pressão, ano gás 2025-2026 face a 2024-2025 (Quadro 0-2)', 23, '%', 'Clientes em AP (> 50 milhões de m3/ano) *                        +23,0%', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=18'),
  ('REG_GN_ACESSO_MP_VAR_2526', 'regulacao', 'Variação tarifária das tarifas de Acesso às Redes de gás para clientes em Média Pressão e BP> (> 10 000 m3/ano), ano gás 2025-2026 face a 2024-2025 (Quadro 0-2)', 11.4, '%', 'Clientes em MP e BP> (> 10 000 m3/ano)                            +11,4%', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=18'),
  ('REG_GN_ACESSO_BP_VAR_2526', 'regulacao', 'Variação tarifária das tarifas de Acesso às Redes de gás para clientes em Baixa Pressão BP< (< 10 000 m3/ano), ano gás 2025-2026 face a 2024-2025 (Quadro 0-2)', 8.5, '%', 'Clientes em BP< (< 10 000 m /ano)                                     +8,5%', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=18'),
  ('REG_GN_URT_PRECO_2425', 'regulacao', 'Preço médio da tarifa de Uso da Rede de Transporte de gás, ano gás 2024-2025 (Figura 6-5, rótulo do gráfico)', 1.29, '€/MWh', '1,29      1,40', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=170'),
  ('REG_GN_URT_PRECO_2526', 'regulacao', 'Preço médio da tarifa de Uso da Rede de Transporte de gás, ano gás 2025-2026 (Figura 6-5, rótulo do gráfico)', 1.4, '€/MWh', '1,29      1,40', 'https://www.erse.pt/media/ssbndzo1/tep-g%C3%A1s-2025-2026.pdf#page=170'),
  ('REG_EE_UGS_REC_VAR_2026', 'regulacao', 'Variação dos proveitos a recuperar com a tarifa de Uso Global do Sistema do ORT (REN), 2026 face a 2025', 5.5, '%', '(1) Uso Global do Sistema do ORT (ao nível do Transporte) 299 929 316 449 16 520 5,5%', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=35'),
  ('REG_EE_URT_REC_VAR_2026', 'regulacao', 'Variação dos proveitos a recuperar com as tarifas de URT, 2026 face a 2025', 3.8, '%', 'Proveitos a recuperar com as tarifas de URT aplicadas pelo ORD 364 993 378 817 13 823 3,8%', 'https://www.erse.pt/media/irglmtt3/tarifas-e-pre%C3%A7os-se-2026.pdf#page=35'),
  ('GO_EEGO_2024_EMISSAO_TRANSACAO', 'garantias-origem', 'GO emitidas (por data de emissão/transação), 2024; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 37519842, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Emissão | GW21=4161150; GW22=14099171; GW23=14924609; GW26=280759; GW28=1557795; GW29=24940; GW30=160; GW31=926166; GW32=296; GW33=100172; GW34=9268; GW36=85337; GW42=5567; GW43=20170; GW44=1322797; GW45=1485 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_EMISSAO_PRODUCAO', 'garantias-origem', 'GO emitidas relativas à eletricidade produzida no ano (por mês de produção), 2024; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 36667478, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Produção | Emissão | GQ21=4364710; GQ22=14156597; GQ23=13728054; GQ26=294995; GQ28=1563673; GQ29=24896; GQ30=152; GQ31=930826; GQ32=237; GQ33=102848; GQ34=8475; GQ36=85592; GQ42=5532; GQ43=19487; GQ44=1379843; GQ45=1561 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_IMPORTACAO', 'garantias-origem', 'GO importadas de outros registos europeus via AIB Hub (por data de transação), 2024; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 16966079, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Importação | HA21=5418811; HA22=6827278; HA23=3757591; HA24=3036; HA25=11316; HA26=45331; HA27=7216; HA28=231363; HA29=299020; HA30=2489; HA31=70539; HA32=124513; HA33=673; HA34=25; HA35=16408; HA36=5983; HA39=89385; HA40=1602; HA44=53500 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_EXPORTACAO', 'garantias-origem', 'GO exportadas para outros registos europeus via AIB Hub (por data de transação), 2024; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 34455326, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Exportação | HB21=6331453; HB22=12853091; HB23=12535965; HB25=3810; HB26=141831; HB28=1108308; HB29=17392; HB30=119; HB31=802639; HB32=8519; HB33=68313; HB34=7336; HB35=633; HB36=60145; HB39=5026; HB40=3; HB44=510743 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_EXPIRADAS', 'garantias-origem', 'GO expiradas (por data de transação), 2024; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 911572, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Expiradas | HC21=90414; HC22=4917; HC23=76246; HC28=394; HC30=54; HC31=183750; HC32=1049; HC33=652; HC43=15750; HC44=538346 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_TRANSFERENCIA_DGEG', 'garantias-origem', 'GO transferidas para a conta da DGEG (produção com regime bonificado, para leilão) (por data de transação), 2024; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 23735181, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Transferência | DGEG | GX21=345725; GX22=13868293; GX23=6666817; GX26=176386; GX28=1687468; GX29=24940; GX30=151; GX31=797254; GX32=212; GX33=81871; GX34=9280; GX36=76319; GX43=41; GX44=424 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_TRANSFERENCIA_CUR', 'garantias-origem', 'GO transferidas para o Comercializador de Último Recurso (CUR) (por data de transação), 2024; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 2145251, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Transferência | CUR | GY28=262118; GY30=151; GY31=898536; GY32=212; GY42=5567; GY43=21279; GY44=955903; GY45=1485 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_TRANSFERENCIA_OUTROS', 'garantias-origem', 'GO transferidas entre outras contas (por data de transação), 2024; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 34317269, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Transferência | Outros | GZ21=2115040; GZ22=15698654; GZ23=13683969; GZ26=176531; GZ28=1410380; GZ29=21250; GZ30=185; GZ31=1021420; GZ32=423; GZ33=90087; GZ34=9669; GZ36=79035; GZ44=10626 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_CANCELAMENTO_CUR', 'garantias-origem', 'GO canceladas pelo CUR (por data de transação), 2024; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 404160, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Cancelamento | CUR | HD42=4451; HD43=20121; HD44=378138; HD45=1450 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_CANCELAMENTO_OUTROS', 'garantias-origem', 'GO canceladas por outros titulares (por data de transação), 2024; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 14850689, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Cancelamento | Outros | HE21=2628958; HE22=6953837; HE23=3939864; HE24=3045; HE25=7036; HE26=76476; HE27=6722; HE28=423849; HE29=310599; HE30=2509; HE31=214032; HE32=117349; HE33=20657; HE34=968; HE35=17809; HE36=21204; HE39=104176; HE40=1599 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_EMISSAO_TRANSACAO_SOLAR', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Solar, 2024 (1 GO = 1 MWh)', 4161150, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Emissão | GW21=4161150 [T01xxxx - Solar / F010401xx - Solar]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_EMISSAO_TRANSACAO_EOLICA', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Eólica, 2024 (1 GO = 1 MWh)', 14099171, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Emissão | GW22=14099171 [T02xxxx - Wind / F010501xx - Wind]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_EMISSAO_TRANSACAO_HIDRICA', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Hídrica, 2024 (1 GO = 1 MWh)', 14924609, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Emissão | GW23=14924609 [T03xxxx - Hydro-electric head installations / F010502xx - Hydro & marine]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_EMISSAO_TRANSACAO_BIOMASSA_BIOGAS_OUTRAS', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Biomassa, biogás e outras renováveis térmicas, 2024 (1 GO = 1 MWh)', 2984893, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Emissão | GW26=280759 [T05xxxx - Thermal / F010101xx - Municipal waste]; GW28=1557795 [T05xxxx - Thermal / F010103xx - Wood]; GW29=24940 [T05xxxx - Thermal / F010105xx - Biomass from agriculture]; GW30=160 [T05xxxx - Thermal / F010200xx - Unspecified]; GW31=926166 [T05xxxx - Thermal / F010202xx - Black liquor]; GW32=296 [T05xxxx - Thermal / F010300xx - Unspecified]; GW33=100172 [T0', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2024_EMISSAO_TRANSACAO_COGERACAO_FOSSIL', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Cogeração (fóssil), 2024 (1 GO = 1 MWh)', 1350019, 'GO', 'Estatística mensal da EEGO, novembro de 2026: e)InfoGOs 2024 | Ano de Transação | Emissão | GW42=5567 [T05xxxx - Thermal / F020201xx - Crude oil]; GW43=20170 [T05xxxx - Thermal / F020203xx - Petroleum products]; GW44=1322797 [T05xxxx - Thermal / F020301xx - Natural gas]; GW45=1485 [T05xxxx - Thermal / F020401xx - Process heat]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_EMISSAO_TRANSACAO', 'garantias-origem', 'GO emitidas (por data de emissão/transação), 2025; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 34785542, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Emissão | GW21=5534256; GW22=13330580; GW23=12320668; GW26=291481; GW28=1306535; GW29=20291; GW30=64; GW31=738852; GW32=192; GW33=89955; GW34=1276; GW36=71568; GW43=2760; GW44=8478; GW45=1066783; GW46=1803 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_EMISSAO_PRODUCAO', 'garantias-origem', 'GO emitidas relativas à eletricidade produzida no ano (por mês de produção), 2025; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 36014873, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Produção | Emissão | GQ21=5470099; GQ22=13472591; GQ23=13445383; GQ26=289397; GQ28=1301168; GQ29=18055; GQ30=181; GQ31=740569; GQ32=243; GQ33=92737; GQ34=1360; GQ36=72912; GQ43=2939; GQ44=6325; GQ45=1099103; GQ46=1811 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_IMPORTACAO', 'garantias-origem', 'GO importadas de outros registos europeus via AIB Hub (por data de transação), 2025; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 16605961, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Importação | HA21=6517936; HA22=5188365; HA23=3333184; HA24=34744; HA25=431309; HA26=141648; HA27=28832; HA28=241933; HA29=296166; HA30=117748; HA31=113627; HA32=15179; HA33=6931; HA34=1001; HA35=3640; HA36=9174; HA37=364; HA38=1670; HA39=121656; HA41=849; HA45=5 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_EXPORTACAO', 'garantias-origem', 'GO exportadas para outros registos europeus via AIB Hub (por data de transação), 2025; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 33140328, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Exportação | HB21=7959479; HB22=13639838; HB23=8739878; HB25=389129; HB26=103944; HB27=3067; HB28=1261486; HB29=68219; HB30=2474; HB31=688021; HB32=5499; HB33=68966; HB34=1567; HB36=65103; HB39=103922; HB45=39736 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_EXPIRADAS', 'garantias-origem', 'GO expiradas (por data de transação), 2025; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 469882, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Expiradas | HC21=63726; HC22=77667; HC23=14170; HC28=152; HC30=26; HC31=95472; HC32=315; HC33=2861; HC36=37; HC44=1886; HC45=213570 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_TRANSFERENCIA_DGEG', 'garantias-origem', 'GO transferidas para a conta da DGEG (produção com regime bonificado, para leilão) (por data de transação), 2025; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 16613229, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Transferência | DGEG | GX21=475517; GX22=12886588; GX23=962861; GX28=1334845; GX29=20291; GX30=64; GX31=801023; GX32=192; GX33=66295; GX34=448; GX36=65105 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_TRANSFERENCIA_CUR', 'garantias-origem', 'GO transferidas para o Comercializador de Último Recurso (CUR) (por data de transação), 2025; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 2056593, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Transferência | CUR | GY28=214512; GY30=64; GY31=799143; GY32=192; GY43=2760; GY44=8478; GY45=1029641; GY46=1803 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_TRANSFERENCIA_OUTROS', 'garantias-origem', 'GO transferidas entre outras contas (por data de transação), 2025; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 31769133, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Transferência | Outros | GZ21=2645574; GZ22=18496861; GZ23=7890653; GZ26=250736; GZ28=1458310; GZ29=25721; GZ30=66; GZ31=812366; GZ32=160; GZ33=98741; GZ34=698; GZ36=82484; GZ43=89; GZ45=6674 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_CANCELAMENTO_CUR', 'garantias-origem', 'GO canceladas pelo CUR (por data de transação), 2025; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 998100, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Cancelamento | CUR | HD43=4747; HD44=17956; HD45=973912; HD46=1485 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_CANCELAMENTO_OUTROS', 'garantias-origem', 'GO canceladas por outros titulares (por data de transação), 2025; soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 16066766, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Cancelamento | Outros | HE21=3050110; HE22=5689190; HE23=6172363; HE24=34744; HE25=39840; HE26=143468; HE27=24858; HE28=303971; HE29=226266; HE30=115354; HE31=203080; HE32=8224; HE33=16062; HE34=1399; HE35=3640; HE36=15033; HE37=364; HE38=813; HE39=17041; HE41=849; HE45=97 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_EMISSAO_TRANSACAO_SOLAR', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Solar, 2025 (1 GO = 1 MWh)', 5534256, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Emissão | GW21=5534256 [T01xxxx - Solar / F010401xx - Solar]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_EMISSAO_TRANSACAO_EOLICA', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Eólica, 2025 (1 GO = 1 MWh)', 13330580, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Emissão | GW22=13330580 [T02xxxx - Wind / F010501xx - Wind]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_EMISSAO_TRANSACAO_HIDRICA', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Hídrica, 2025 (1 GO = 1 MWh)', 12320668, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Emissão | GW23=12320668 [T03xxxx - Hydro-electric head installations / F010502xx - Hydro & marine]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_EMISSAO_TRANSACAO_BIOMASSA_BIOGAS_OUTRAS', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Biomassa, biogás e outras renováveis térmicas, 2025 (1 GO = 1 MWh)', 2520214, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Emissão | GW26=291481 [T05xxxx - Thermal / F010101xx - Municipal waste]; GW28=1306535 [T05xxxx - Thermal / F010103xx - Biomass from forestry and forest industry]; GW29=20291 [T05xxxx - Thermal / F010105xx - Agricultural biomass]; GW30=64 [T05xxxx - Thermal / F010200xx - Unspecified]; GW31=738852 [T05xxxx - Thermal / F010202xx - Black liquor]; GW32=192 [T05xxxx - Thermal / F010300xx', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2025_EMISSAO_TRANSACAO_COGERACAO_FOSSIL', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Cogeração (fóssil), 2025 (1 GO = 1 MWh)', 1079824, 'GO', 'Estatística mensal da EEGO, novembro de 2026: d)InfoGOs 2025 | Ano de Transação | Emissão | GW43=2760 [T05xxxx - Thermal / F020201xx - Crude oil]; GW44=8478 [T05xxxx - Thermal / F020203xx - Petroleum products]; GW45=1066783 [T05xxxx - Thermal / F020301xx - Natural gas]; GW46=1803 [T05xxxx - Thermal / F020401xx - Process heat]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_EMISSAO_TRANSACAO', 'garantias-origem', 'GO emitidas (por data de emissão/transação), 2026 (ano parcial, dados até à atualização de 2026-12-02); soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 33833181, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Emissão | GW21=5944785; GW22=12785058; GW23=11858500; GW25=259294; GW27=1290936; GW28=16836; GW29=293; GW30=633940; GW31=302; GW32=91779; GW33=1644; GW34=64070; GW39=2820; GW40=35; GW41=881073; GW42=1816 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_EMISSAO_PRODUCAO', 'garantias-origem', 'GO emitidas relativas à eletricidade produzida no ano (por mês de produção), 2026 (ano parcial, dados até à atualização de 2026-12-02); soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 29855265, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Produção | Emissão | GQ21=5601978; GQ22=11369220; GQ23=10147302; GQ25=233381; GQ27=1156290; GQ28=16836; GQ29=176; GQ30=527669; GQ31=251; GQ32=78103; GQ33=1423; GQ34=55915; GQ39=1856; GQ40=7; GQ41=663126; GQ42=1732 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_IMPORTACAO', 'garantias-origem', 'GO importadas de outros registos europeus via AIB Hub (por data de transação), 2026 (ano parcial, dados até à atualização de 2026-12-02); soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 11373417, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Importação | HA21=5080258; HA22=3455738; HA23=2454119; HA24=48778; HA25=17766; HA26=2240; HA27=48047; HA28=98638; HA29=23436; HA30=110726; HA31=24357; HA32=2060; HA34=494; HA36=3853; HA37=1520; HA38=1387 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_EXPORTACAO', 'garantias-origem', 'GO exportadas para outros registos europeus via AIB Hub (por data de transação), 2026 (ano parcial, dados até à atualização de 2026-12-02); soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 25770828, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Exportação | HB21=5998251; HB22=10358615; HB23=7704848; HB25=150494; HB27=941089; HB28=10544; HB29=8463; HB30=455416; HB31=3275; HB32=62415; HB33=248; HB34=47903; HB36=3000; HB41=26267 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_EXPIRADAS', 'garantias-origem', 'GO expiradas (por data de transação), 2026 (ano parcial, dados até à atualização de 2026-12-02); soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 552974, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Expiradas | HC21=84050; HC22=21698; HC23=108668; HC25=81359; HC26=1137; HC27=12849; HC28=1351; HC30=66; HC31=69; HC32=9800; HC33=428; HC34=175; HC35=857; HC36=693; HC39=1908; HC40=2033; HC41=225548; HC42=285 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_TRANSFERENCIA_DGEG', 'garantias-origem', 'GO transferidas para a conta da DGEG (produção com regime bonificado, para leilão) (por data de transação), 2026 (ano parcial, dados até à atualização de 2026-12-02); soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 15720500, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Transferência | DGEG | GX21=923818; GX22=12197369; GX23=622241; GX27=1289412; GX28=16836; GX29=263; GX30=572906; GX31=227; GX32=41907; GX33=494; GX34=55027 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_TRANSFERENCIA_CUR', 'garantias-origem', 'GO transferidas para o Comercializador de Último Recurso (CUR) (por data de transação), 2026 (ano parcial, dados até à atualização de 2026-12-02); soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 1695647, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Transferência | CUR | GY27=184653; GY29=293; GY30=653010; GY31=302; GY39=2820; GY40=22; GY41=852731; GY42=1816 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_TRANSFERENCIA_OUTROS', 'garantias-origem', 'GO transferidas entre outras contas (por data de transação), 2026 (ano parcial, dados até à atualização de 2026-12-02); soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 25129923, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Transferência | Outros | GZ21=2602936; GZ22=14317127; GZ23=5888939; GZ25=145118; GZ27=1352505; GZ28=14732; GZ29=272; GZ30=662248; GZ31=278; GZ32=76283; GZ33=500; GZ34=68985 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_CANCELAMENTO_CUR', 'garantias-origem', 'GO canceladas pelo CUR (por data de transação), 2026 (ano parcial, dados até à atualização de 2026-12-02); soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 854744, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Cancelamento | CUR | HD39=979; HD40=5626; HD41=846621; HD42=1518 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_CANCELAMENTO_OUTROS', 'garantias-origem', 'GO canceladas por outros titulares (por data de transação), 2026 (ano parcial, dados até à atualização de 2026-12-02); soma das linhas de tecnologia/combustível da folha (1 GO = 1 MWh)', 17443789, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Cancelamento | Outros | HE21=4062027; HE22=6597723; HE23=5733574; HE24=51780; HE25=179372; HE26=2548; HE27=383279; HE28=58411; HE29=15196; HE30=279829; HE31=22873; HE32=28440; HE33=93; HE34=25204; HE36=533; HE37=1520; HE38=1387 (restantes linhas a 0 ou vazias)', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_EMISSAO_TRANSACAO_SOLAR', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Solar, 2026 (ano parcial, dados até à atualização de 2026-12-02) (1 GO = 1 MWh)', 5944785, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Emissão | GW21=5944785 [T01xxxx - Solar / F010401xx - Solar]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_EMISSAO_TRANSACAO_EOLICA', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Eólica, 2026 (ano parcial, dados até à atualização de 2026-12-02) (1 GO = 1 MWh)', 12785058, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Emissão | GW22=12785058 [T02xxxx - Wind / F010501xx - Wind]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_EMISSAO_TRANSACAO_HIDRICA', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Hídrica, 2026 (ano parcial, dados até à atualização de 2026-12-02) (1 GO = 1 MWh)', 11858500, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Emissão | GW23=11858500 [T03xxxx - Hydro-electric head installations / F010502xx - Hydro & marine]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_EMISSAO_TRANSACAO_BIOMASSA_BIOGAS_OUTRAS', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Biomassa, biogás e outras renováveis térmicas, 2026 (ano parcial, dados até à atualização de 2026-12-02) (1 GO = 1 MWh)', 2359094, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Emissão | GW25=259294 [T05xxxx - Thermal / F010101xx - Municipal waste]; GW27=1290936 [T05xxxx - Thermal / F010103xx - Biomass from forestry and forest industry]; GW28=16836 [T05xxxx - Thermal / F010105xx - Agricultural biomass]; GW29=293 [T05xxxx - Thermal / F010200xx - Unspecified]; GW30=633940 [T05xxxx - Thermal / F010202xx - Black liquor]; GW31=302 [T05xxxx - Thermal / F010300x', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_EEGO_2026_EMISSAO_TRANSACAO_COGERACAO_FOSSIL', 'garantias-origem', 'GO emitidas (por data de emissão/transação) - Cogeração (fóssil), 2026 (ano parcial, dados até à atualização de 2026-12-02) (1 GO = 1 MWh)', 885744, 'GO', 'Estatística mensal da EEGO, novembro de 2026: c)InfoGOs 2026 | Ano de Transação | Emissão | GW39=2820 [T05xxxx - Thermal / F020201xx - Crude oil]; GW40=35 [T05xxxx - Thermal / F020203xx - Petroleum products]; GW41=881073 [T05xxxx - Thermal / F020301xx - Natural gas]; GW42=1816 [T05xxxx - Thermal / F020401xx - Process heat]', 'https://eego.ren.pt/EEGO/Statistics'),
  ('GO_ENSE_2025_EMISSAO', 'garantias-origem', 'GO emitidas em 2025 (Tabela 1, ENSE; milhões de GO, 1 GO = 1 MWh)', 31.9, 'milhões de GO', 'Emissão 31,9', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=26'),
  ('GO_ENSE_2025_EXPORTACAO', 'garantias-origem', 'GO exportadas em 2025 (Tabela 1, ENSE; milhões de GO)', 33.1, 'milhões de GO', 'Exportação 33,1', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=26'),
  ('GO_ENSE_2025_IMPORTACAO', 'garantias-origem', 'GO importadas em 2025 (Tabela 1, ENSE; milhões de GO)', 16.6, 'milhões de GO', 'Importação 16,6', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=26'),
  ('GO_ENSE_2025_CANCELAMENTO', 'garantias-origem', 'GO canceladas em 2025 (Tabela 1, ENSE; milhões de GO) - difere do ficheiro EEGO (17,07 M)', 11.1, 'milhões de GO', 'Cancelamento 11,1', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=26'),
  ('GO_ENSE_2025_TRANSFERENCIA', 'garantias-origem', 'GO transferidas entre contas no sistema EEGO em 2025 (Tabela 1, ENSE; milhões de GO)', 50.4, 'milhões de GO', 'Transferência 50,4', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=26'),
  ('GO_ENSE_2025_IMPORTACAO_ESPANHA', 'garantias-origem', 'GO importadas de Espanha em 2025 (milhões de GO)', 9.2, 'milhões de GO', 'com 9,2 milhões de GO, representando 55,2% do volume total de GO importadas', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=18'),
  ('GO_ENSE_2025_IMPORTACAO_ESPANHA_PCT', 'garantias-origem', 'Peso de Espanha no volume de GO importadas em 2025', 55.2, '%', 'com 9,2 milhões de GO, representando 55,2% do volume total de GO importadas', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=18'),
  ('GO_ENSE_2025_IMPORTACAO_PAISES', 'garantias-origem', 'Número de países de origem das GO importadas em 2025', 23, 'países', 'foram importadas 16,6 milhões de GO com origem em 23 países', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=18'),
  ('GO_ENSE_2025_LEILOES_NUMERO', 'garantias-origem', 'Número de leilões de GO promovidos pela DGEG (OMIP) em 2025', 7, 'leilões', '7 leilões de GO, dos quais resultou uma receita no valor de 8,4 milhões de euros', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=13'),
  ('GO_ENSE_2025_LEILOES_RECEITA', 'garantias-origem', 'Receita dos leilões de GO da DGEG em 2025 (milhões de euros)', 8.4, 'milhões de EUR', '7 leilões de GO, dos quais resultou uma receita no valor de 8,4 milhões de euros', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=13'),
  ('GO_ENSE_2025_LEILOES_VOLUME', 'garantias-origem', 'GO leiloadas pela DGEG em 2025 (milhões de GO)', 19.14, 'milhões de GO', '(19,14milhões de GO em 2025', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=13'),
  ('GO_ENSE_2025_GASES_EMITIDAS', 'garantias-origem', 'GO de gases de origem renovável e de baixo teor de carbono emitidas em 2025 (segundo a EEGO, citada pela ENSE)', 3331, 'GO', 'em 2025 foram emitidas 3.331 GO relativas a gases de origem renovável e de baixo teor de carbono', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=27'),
  ('GO_ENSE_2025_ENTIDADES_REGISTADAS', 'garantias-origem', 'Entidades registadas no portal da EEGO (relatório de 2025)', 478, 'entidades', '478 entidades e 1405 instalações de geração de energia', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=26'),
  ('GO_ENSE_2025_INSTALACOES_REGISTADAS', 'garantias-origem', 'Instalações de geração registadas no portal da EEGO (relatório de 2025)', 1405, 'instalações', '478 entidades e 1405 instalações de geração de energia', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=26'),
  ('GO_ENSE_2025_EXPORTACAO_PAISES_ORIGEM', 'garantias-origem', 'Número de países de emissão das GO exportadas em 2025', 21, 'países', 'atingindo u m máximo de 21 países em 2025', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=17'),
  ('GO_RI25_EMPRESAS_REGISTADAS', 'garantias-origem', 'Empresas registadas no sistema EEGO (produtores, comercializadores e brokers), REN RI 2025', 471, 'empresas', 'registadas no seu sistema 471 empresas (incluindo produtores, comercializadores e brokers) e 1.291 instalações', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=165'),
  ('GO_RI25_INSTALACOES_REGISTADAS', 'garantias-origem', 'Instalações que certificam mensalmente a produção no sistema EEGO, REN RI 2025', 1291, 'instalações', 'registadas no seu sistema 471 empresas (incluindo produtores, comercializadores e brokers) e 1.291 instalações', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=165'),
  ('GO_RI25_LEILOES_NUMERO', 'garantias-origem', 'Leilões de GO realizados desde julho de 2021 (REN RI 2025)', 32, 'leilões', 'realizaram 32 leilões, tendo sido colocadas em leilão um total de 103,7 milhões de GO', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=165'),
  ('GO_RI25_LEILOES_VOLUME', 'garantias-origem', 'GO colocadas em leilão desde 2021, acumulado (milhões de GO)', 103.7, 'milhões de GO', 'realizaram 32 leilões, tendo sido colocadas em leilão um total de 103,7 milhões de GO', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=165'),
  ('GO_RI25_LEILOES_RECEITA', 'garantias-origem', 'Receita global líquida dos leilões de GO para os consumidores desde 2021 (milhões de euros)', 207, 'milhões de EUR', 'receita global líquida para os consumidores portugueses de cerca de 207 milhões de euros', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=165'),
  ('GO_AIB_PT_CAPACIDADE_SOLAR_MW', 'garantias-origem', 'Capacidade instalada registada no EECS em Portugal - eletricidade solar (MW, AIB AR 2025)', 4261, 'MW', 'Electricity - solar 728 4 261', 'https://www.aib-net.org/sites/default/files/assets/aib/AIB%20Annual%20Report%20full%20version%202025%20Final_June%202026.pdf#page=59'),
  ('GO_AIB_PT_CAPACIDADE_EOLICA_MW', 'garantias-origem', 'Capacidade instalada registada no EECS em Portugal - eletricidade wind (MW, AIB AR 2025)', 5927, 'MW', 'Electricity - wind 297 5 927', 'https://www.aib-net.org/sites/default/files/assets/aib/AIB%20Annual%20Report%20full%20version%202025%20Final_June%202026.pdf#page=59'),
  ('GO_AIB_PT_CAPACIDADE_HIDRICA_MW', 'garantias-origem', 'Capacidade instalada registada no EECS em Portugal - eletricidade hydro (MW, AIB AR 2025)', 8284, 'MW', 'Electricity - hydro 154 8 284', 'https://www.aib-net.org/sites/default/files/assets/aib/AIB%20Annual%20Report%20full%20version%202025%20Final_June%202026.pdf#page=59'),
  ('GO_AIB_PT_CONSUMO_NAO_RASTREADO_2025_PCT', 'garantias-origem', 'Consumo de eletricidade em Portugal não coberto por GO canceladas em 2025 ("Untracked %", Residual Mix 2025, Tabela 2)', 64.87, '%', 'PT 21.88% 0.02% 3.02% 11.85% 0.42% 1.19% 5.37% 12.66% 65.46% 3.41% 20.27% 0.20% 4.10% 37.49% 64.87% 392.86 0.39', 'https://www.aib-net.org/sites/default/files/assets/eecs/Residual%20Mix/AIB_2025_Residual_Mix_Final%20Results_%2026052026.pdf#page=8'),
  ('GO_ENSE_2024_EMISSAO', 'garantias-origem', 'GO emitidas em 2024 (Tabela 1, ENSE; milhões de GO)', 34, 'milhões de GO', 'Emissão 34', 'https://www.ense-epe.pt/wp-content/uploads/2025/10/Relatorio_EEGO_2024.pdf#page=17'),
  ('GO_ENSE_2024_EXPORTACAO', 'garantias-origem', 'GO exportadas em 2024 (Tabela 1, ENSE; milhões de GO)', 34.5, 'milhões de GO', 'Exportação 34,5', 'https://www.ense-epe.pt/wp-content/uploads/2025/10/Relatorio_EEGO_2024.pdf#page=17'),
  ('GO_ENSE_2024_IMPORTACAO', 'garantias-origem', 'GO importadas em 2024 (Tabela 1, ENSE; milhões de GO)', 17, 'milhões de GO', 'Importação 17', 'https://www.ense-epe.pt/wp-content/uploads/2025/10/Relatorio_EEGO_2024.pdf#page=17'),
  ('GO_ENSE_2024_CANCELAMENTO', 'garantias-origem', 'GO canceladas em 2024 (Tabela 1, ENSE; milhões de GO)', 15, 'milhões de GO', 'Cancelamento 15', 'https://www.ense-epe.pt/wp-content/uploads/2025/10/Relatorio_EEGO_2024.pdf#page=17'),
  ('GO_ENSE_2024_TRANSFERENCIA', 'garantias-origem', 'GO transferidas entre contas no sistema EEGO em 2024 (Tabela 1, ENSE; milhões de GO)', 60.2, 'milhões de GO', 'Transferência 60,2', 'https://www.ense-epe.pt/wp-content/uploads/2025/10/Relatorio_EEGO_2024.pdf#page=17'),
  ('GO_ENSE_2025_TRANSFERENCIA_DGEG', 'garantias-origem', 'GO transferidas a favor da DGEG em 2025 (milhões de GO)', 16.6, 'milhões de GO', 'foram registadas 5 230 operações de transação a favor da DGEG, correspondentes a um volume global de aproximadamente 16,6 milhões de GO', 'https://www.ense-epe.pt/wp-content/uploads/2026/06/Relatorio_ENSE_Fiscalizacao_EEGO_2025.pdf#page=24');

-- ---------- Where two parts of the reports give the same thing differently, the pages show both ----------
create or replace table REN_EMP_DISCREPANCIES (PAGINA string, TEMA string, FONTE_A string, FONTE_B string);
insert into REN_EMP_DISCREPANCIES values
  ('internacional/electrogas', 'Dividendos da Electrogas atribuídos em 2025 (milhares de euros)', 'Relatório Integrado 2025, nota 10: «Atribuição de dividendos da Electrogas e OMIP (13.028)»', 'Relatório Integrado 2025, partes relacionadas: «Dividendos Electrogas (Nota 10) 13.028»'),
  ('sustentabilidade/metano', 'Meta de metano para 2030 (tCO2eq)', 'Relatório Integrado 2025, compromissos: «-30% de emissões de CH4 (face a 2023)»', 'Relatório Integrado 2025, quadro dos compromissos: «Base 2023: 11.170 tCO2eq Meta: 5.585 tCO2eq», metade da base'),
  ('sustentabilidade/emissoes', 'Descida das emissões totais de 2024 para 2025 (tCO2eq)', 'Relatório Integrado 2025, texto: «menos 2.418 tCO₂eq face a 2024»', 'Relatório Integrado 2025, quadro: 177.820 em 2024 e 175.672 em 2025, menos 2.148 (cálculo nosso)'),
  ('sustentabilidade/emissoes', 'Fator de emissão da energia transportada na RNT em 2024 (gCO2/kWh)', 'Relatório Integrado 2025, texto: «52 gCO₂/kWh em 2024»', 'Relatório Integrado 2025, quadro dos fatores de emissão: «Portugal – Perdas e autoconsumos 66 51 86»'),
  ('pessoas/formacao', 'Horas de formação em 2025', 'Relatório Integrado 2025, por género: «Total 53.340» (43.586 homens e 9.754 mulheres)', 'Relatório Integrado 2025, por área: 8.552 + 4.235 + 4.694 + 38.859 = 56.340 (soma nossa)'),
  ('pessoas/seguranca', 'Índice de frequência de 2025 (acidentes por milhão de horas)', 'Relatório Integrado 2025, gráfico: colaboradores 0,7, prestadores de serviços 5,1, global 3,8', 'Relatório Integrado 2025, quadro: 2 e 24 acidentes em 1.348.121 e 3.136.251 horas, o que dá 1,5, 7,7 e 5,8 (cálculo nosso)'),
  ('pessoas/colaboradores', 'Colaboradores em setembro de 2026', 'Relatório de resultados 9M26, quadro ESG, e comunicado de 11 de novembro: 822 colaboradores', 'Relatório de resultados 9M26, custos com pessoal do negócio doméstico: «795 people in September 2026»'),
  ('garantias-origem/emissao', 'Garantias de origem emitidas em 2025 (milhões de GO)', 'ENSE, relatório de fiscalização da EEGO de 2025, Tabela 1: «Emissão 31,9»', 'Estatística mensal da EEGO (novembro de 2026): 34,79 milhões pela data da emissão e 36,01 milhões pelo mês de produção'),
  ('garantias-origem/cancelamentos', 'Garantias de origem canceladas em 2025 (milhões de GO)', 'ENSE, relatório de fiscalização da EEGO de 2025, Tabela 1: «Cancelamento 11,1»', 'Estatística mensal da EEGO (novembro de 2026): 1,00 milhões pelo CUR e 16,07 milhões por outros titulares, 17,06 milhões no total (soma nossa)');

-- ---------- Checks: the parts against the totals the documents publish ----------
-- Amounts in tenths of a million euros (M€ x10), as the documents round them; a sum of rounded parts may differ from the
-- published total by the rounding (TOL). The chart readings of the 9M26 report are checked the same way.
create or replace view REN_EMP_CHECKS as
with pf as (select ID, VALOR from REN_EMP_PUBLISHED_FACTS),
v as (select ID, VALOR V from pf),
checks as (
  -- Finanças · Resultados
  select 'EBITDA doméstico e internacional de 2025 face ao do Grupo (M€ x10)' CHECK_NAME,
    (select 10 * V from v where ID = 'FIN_EBITDA_2025') EXPECTED, (select round(10 * sum(V)) from v where ID in ('FIN_EBITDA_DOM', 'FIN_EBITDA_INT')) ACTUAL, 0 TOL, 'Resultados' PAGINA
  union all select 'Do resultado líquido de 2024 ao de 2025, pelas variações publicadas (M€ x10)', (select 10 * V from v where ID = 'FIN_RL_2025'),
    (select round(10 * sum(MEUR)) from REN_FIN_PONTE_RESULTADO where ORD < 7), 1, 'Resultados'
  union all select 'Variação do EBITDA de 2025 face a 2024, recalculada (% x10)', (select 10 * V from v where ID = 'FIN_EBITDA_VAR'),
    (select round(1000 * (a.V / b.V - 1)) from v a, v b where a.ID = 'FIN_EBITDA_2025' and b.ID = 'FIN_EBITDA_2024'), 0, 'Resultados'
  union all select 'Variação do resultado líquido recorrente de 2025, recalculada (% x10)', (select 10 * V from v where ID = 'FIN_RLR_VAR'),
    (select round(1000 * (a.V / b.V - 1)) from v a, v b where a.ID = 'FIN_RLR_2025' and b.ID = 'FIN_RLR_2024'), 1, 'Resultados'
  union all select 'Variação do EBITDA de janeiro a setembro de 2026, recalculada (% x10)', (select 10 * V from v where ID = 'FIN_EBITDA_9M26_VAR'),
    (select round(1000 * (a.V / b.V - 1)) from v a, v b where a.ID = 'FIN_EBITDA_9M26' and b.ID = 'FIN_EBITDA_9M25'), 0, 'Resultados'
  union all select 'Variação do resultado líquido de janeiro a setembro de 2026, recalculada (% x10)', (select 10 * V from v where ID = 'FIN_RL_9M26_VAR'),
    (select round(1000 * (a.V / b.V - 1)) from v a, v b where a.ID = 'FIN_RL_9M26' and b.ID = 'FIN_RL_9M25'), 0, 'Resultados'
  -- Finanças · Base de ativos regulada
  union all select 'RAB médio de janeiro a setembro de 2026: os três negócios face ao do Grupo (M€ x10)', (select 10 * RAB_MEDIO from REN_FIN_NOVE_MESES where PERIODO = '9M2026'),
    (select round(10 * sum(RAB_9M26)) from REN_FIN_NEGOCIOS_9M), 0, 'Base de ativos regulada'
  union all select 'RAB médio de janeiro a setembro de 2025: os três negócios face ao do Grupo (M€ x10)', (select 10 * RAB_MEDIO from REN_FIN_NOVE_MESES where PERIODO = '9M2025'),
    (select round(10 * sum(RAB_9M25)) from REN_FIN_NEGOCIOS_9M), 1, 'Base de ativos regulada'
  union all select 'Proveitos de ativos de 2025: as seis parcelas face ao total (M€ x10)', (select 10 * V from v where ID = 'FIN_PROV_ATIVOS'),
    (select round(10 * sum(V2025)) from REN_FIN_DOMESTICO where NIVEL = 2), 0, 'Base de ativos regulada'
  union all select 'EBITDA doméstico de 2025, das linhas do quadro (M€ x10)', (select 10 * V from v where ID = 'FIN_EBITDA_DOM'),
    (select round(10 * sum(V2025)) from REN_FIN_DOMESTICO where NIVEL = 1), 0, 'Base de ativos regulada'
  union all select 'EBITDA doméstico de 2024, das linhas do quadro (M€ x10)', (select 10 * V from v where ID = 'FIN_EBITDA_DOM_2024'),
    (select round(10 * sum(V2024)) from REN_FIN_DOMESTICO where NIVEL = 1), 1, 'Base de ativos regulada'
  -- Finanças · Dívida e financiamento
  union all select 'Dívida líquida de dezembro de 2025 a setembro de 2026, pelos movimentos do gráfico (M€ x10)', (select 10 * V from v where ID = 'FIN_DIVIDA_9M26'),
    (select round(10 * sum(MEUR)) from REN_FIN_PONTE_DIVIDA where ORD < 10), 2, 'Dívida e financiamento'
  union all select 'Variação da dívida líquida desde dezembro de 2025, face às duas datas (M€ x10)', (select 10 * V from v where ID = 'FIN_DIVIDA_DESDE_DEZ'),
    (select round(10 * (a.V - b.V)) from v a, v b where a.ID = 'FIN_DIVIDA_9M26' and b.ID = 'FIN_DIVIDA_2025'), 0, 'Dívida e financiamento'
  union all select 'Cash flow livre antes de dividendos, das parcelas do gráfico (M€)', (select V from v where ID = 'FIN_FCF'),
    (select round(sum(MEUR)) from REN_FIN_PONTE_DIVIDA where ORD between 2 and 8), 1, 'Dívida e financiamento'
  union all select 'Maturidades da dívida bruta ajustada face ao total (M€)', (select V from v where ID = 'FIN_DIVIDA_BRUTA'),
    (select sum(DIVIDA) from REN_FIN_MATURIDADES), 1, 'Dívida e financiamento'
  union all select 'Liquidez por ano de vencimento face aos programas de papel comercial e empréstimos (M€)', (select V from v where ID = 'FIN_LIQUIDEZ_PROGRAMAS'),
    (select sum(LIQUIDEZ) from REN_FIN_MATURIDADES), 0, 'Dívida e financiamento'
  union all select 'Liquidez disponível: programas, linhas de crédito e caixa face ao total (M€)', (select V from v where ID = 'FIN_LIQUIDEZ'),
    (select sum(V) from v where ID in ('FIN_LIQUIDEZ_PROGRAMAS', 'FIN_LIQUIDEZ_LINHAS', 'FIN_LIQUIDEZ_CAIXA')), 0, 'Dívida e financiamento'
  union all select 'Custo médio da dívida de 2023 a 2025: anos em que o gráfico de 9M26 coincide com o Relatório Integrado', 3,
    (select count(*) from REN_FIN_CUSTO_DIVIDA c join REN_FIN_ANOS a on c.ANO = to_varchar(a.ANO) where c.PCT = a.CUSTO_DIVIDA_PCT), 0, 'Dívida e financiamento'
  -- Internacional · Transemel
  union all select 'Aquisições da transmissão elétrica no Chile face ao total publicado (M€)', (select V from v where ID = 'INT_TM_TOTAL_AQ'),
    (select sum(MEUR) from REN_INT_AQUISICOES where EMPRESA = 'Transemel'), 1, 'Transemel · Chile'
  union all select 'EBITDA internacional de 2025, das linhas do quadro (M€ x10)', (select 10 * V from v where ID = 'INT_EBITDA_2025'),
    (select round(10 * sum(V2025)) from REN_INT_EBITDA), 0, 'Transemel · Chile'
  union all select 'EBITDA internacional de 2024, das linhas do quadro (M€ x10)', (select 10 * V from v where ID = 'INT_EBITDA_2024'),
    (select round(10 * sum(V2024)) from REN_INT_EBITDA), 1, 'Transemel · Chile'
  union all select 'Contribuição do Chile de janeiro a setembro de 2026: Transemel e Tensa mais Electrogas (M€ x10)', (select 10 * V from v where ID = 'INT_CHILE_9M26'),
    (select round(10 * sum(V)) from v where ID in ('INT_TM_EBITDA_9M26', 'INT_EG_CONTRIB_9M26')), 1, 'Transemel · Chile'
  -- Internacional · Electrogas
  union all select 'Estrutura acionista da Electrogas, soma das participações (% x10)', 1000,
    (select round(10 * sum(PCT)) from REN_INT_ACIONISTAS where EMPRESA = 'Electrogas'), 0, 'Electrogas · Chile'
  union all select 'Resultado apropriado em 2025 face a 42,5% do resultado líquido da Electrogas (milhares de €)', (select V from v where ID = 'INT_EG_RESULTADO_2025'),
    (select round(0.425 * V) from v where ID = 'INT_EG_RL_2025'), 1, 'Electrogas · Chile'
  union all select 'Resultado apropriado em 2024 face a 42,5% do resultado líquido da Electrogas (milhares de €)', (select V from v where ID = 'INT_EG_RESULTADO_2024'),
    (select round(0.425 * V) from v where ID = 'INT_EG_RL_2024'), 1, 'Electrogas · Chile'
  union all select 'Resultado apropriado em 2023 face a 42,5% do resultado líquido da Electrogas (milhares de €)', (select V from v where ID = 'INT_EG_RESULTADO_2023'),
    (select round(0.425 * V) from v where ID = 'INT_EG_RL_2023'), 1, 'Electrogas · Chile'
  union all select 'Variação dos proveitos da participação em 2025, recalculada do resultado apropriado (% x10)', (select 10 * V from v where ID = 'INT_EG_PROVEITOS_VAR'),
    (select round(1000 * (a.V / b.V - 1)) from v a, v b where a.ID = 'INT_EG_RESULTADO_2025' and b.ID = 'INT_EG_RESULTADO_2024'), 0, 'Electrogas · Chile'
  -- Internacional · Cahora Bassa
  union all select 'Estrutura acionista da HCB, soma das participações (% x10)', 1000,
    (select round(10 * sum(PCT)) from REN_INT_ACIONISTAS where EMPRESA = 'HCB'), 0, 'Cahora Bassa · Moçambique'
  union all select 'Produção da HCB em 2025 face a 2024, variação recalculada (%)', (select V from v where ID = 'INT_HCB_PROD_VAR'),
    (select round(100 * (a.V / b.V - 1)) from v a, v b where a.ID = 'INT_HCB_PROD_2025' and b.ID = 'INT_HCB_PROD_2024'), 0, 'Cahora Bassa · Moçambique'
  union all select 'Justo valor de 2024 nos Relatórios Integrados de 2024 e de 2025 (milhares de €)', (select V from v where ID = 'INT_HCB_JV_2024_RI24'),
    (select V from v where ID = 'INT_HCB_JV_2024'), 0, 'Cahora Bassa · Moçambique'
  union all select 'Dividendos de 2024 nos Relatórios Integrados de 2024 e de 2025 (milhares de €)', (select V from v where ID = 'INT_HCB_DIV_2024_RI24'),
    (select V from v where ID = 'INT_HCB_DIV_2024'), 0, 'Cahora Bassa · Moçambique'
  -- Sustentabilidade · Emissões
  union all select 'Âmbitos 1 e 2 de 2025: âmbito 1 mais âmbito 2 face ao total (tCO2eq)', (select V from v where ID = 'SUS_A12_2025'),
    (select AMBITO1 + AMBITO2 from REN_SUS_EMISSOES where ANO = 2025), 0, 'Emissões'
  union all select 'Âmbitos 1 e 2 de 2024: âmbito 1 mais âmbito 2 face ao total (tCO2eq)', (select V from v where ID = 'SUS_A12_2024'),
    (select AMBITO1 + AMBITO2 from REN_SUS_EMISSOES where ANO = 2024), 1, 'Emissões'
  union all select 'Âmbitos 1 e 2 de 2023: âmbito 1 mais âmbito 2 face ao total (tCO2eq)', (select V from v where ID = 'SUS_A12_2023'),
    (select AMBITO1 + AMBITO2 from REN_SUS_EMISSOES where ANO = 2023), 0, 'Emissões'
  union all select 'Emissões totais de 2025: âmbitos 1 e 2 mais âmbito 3 face ao total (tCO2eq)', (select V from v where ID = 'SUS_TOTAL_2025'),
    (select AMBITOS12 + AMBITO3 from REN_SUS_EMISSOES where ANO = 2025), 1, 'Emissões'
  union all select 'Emissões totais de 2024: âmbitos 1 e 2 mais âmbito 3 face ao total (tCO2eq)', (select V from v where ID = 'SUS_TOTAL_2024'),
    (select AMBITOS12 + AMBITO3 from REN_SUS_EMISSOES where ANO = 2024), 1, 'Emissões'
  union all select 'Emissões totais de 2023: âmbitos 1 e 2 mais âmbito 3 face ao total (tCO2eq)', (select V from v where ID = 'SUS_TOTAL_2023'),
    (select AMBITOS12 + AMBITO3 from REN_SUS_EMISSOES where ANO = 2023), 1, 'Emissões'
  union all select 'Âmbito 2 de 2025: sem Garantias de Origem, menos as Garantias de Origem (tCO2eq)', (select V from v where ID = 'SUS_A2_2025'),
    (select AMBITO2_SEM_GO - GARANTIAS_ORIGEM from REN_SUS_EMISSOES where ANO = 2025), 0, 'Emissões'
  union all select 'Variações dos três âmbitos de 2024 para 2025 face às emissões totais do quadro (tCO2eq)', (select a.TOTAL - b.TOTAL from REN_SUS_EMISSOES a, REN_SUS_EMISSOES b where a.ANO = 2025 and b.ANO = 2024),
    (select sum(V) from v where ID in ('SUS_A1_VAR', 'SUS_A2_VAR', 'SUS_A3_VAR')), 0, 'Emissões'
  union all select 'Âmbitos 1 e 2 em 2025 face a 2019, recalculado (%)', (select V from v where ID = 'SUS_META_A12_STATUS'),
    (select round(100 * (VALOR_2025 / BASE - 1)) from REN_SUS_METAS where ORD = 1), 0, 'Emissões'
  union all select 'Âmbito 3 em 2025 face a 2021, recalculado (%)', (select V from v where ID = 'SUS_META_A3_STATUS'),
    (select round(100 * (VALOR_2025 / BASE - 1)) from REN_SUS_METAS where ORD = 4), 0, 'Emissões'
  union all select 'Desempenho face à meta dos âmbitos 1 e 2, recalculado como a parte do caminho de 2019 à meta de 2030 (%)', (select V from v where ID = 'SUS_COMP_A12'),
    (select round(100 * (BASE - VALOR_2025) / (BASE - META)) from REN_SUS_METAS where ORD = 1), 1, 'Emissões'
  union all select 'Desempenho face à meta do âmbito 3, recalculado como a parte do caminho de 2021 à meta de 2030 (%)', (select V from v where ID = 'SUS_COMP_A3'),
    (select round(100 * (BASE - VALOR_2025) / (BASE - META)) from REN_SUS_METAS where ORD = 4), 1, 'Emissões'
  -- Sustentabilidade · Metano e SF6
  union all select 'Metano de 2025: as quatro empresas face ao total (tCO2eq)', (select V from v where ID = 'SUS_CH4_2025'),
    (select sum(TCO2) from REN_SUS_METANO where ANO = 2025), 0, 'Metano e SF6'
  union all select 'Metano de 2024: as quatro empresas face ao total (tCO2eq)', (select V from v where ID = 'SUS_CH4_2024'),
    (select sum(TCO2) from REN_SUS_METANO where ANO = 2024), 1, 'Metano e SF6'
  union all select 'Metano de 2023: as quatro empresas face ao total (tCO2eq)', (select V from v where ID = 'SUS_CH4_2023'),
    (select sum(TCO2) from REN_SUS_METANO where ANO = 2023), 0, 'Metano e SF6'
  union all select 'Variação do metano de 2024 para 2025, recalculada (%)', (select V from v where ID = 'SUS_CH4_VAR'),
    (select round(100 * (a.V / b.V - 1)) from v a, v b where a.ID = 'SUS_CH4_2025' and b.ID = 'SUS_CH4_2024'), 0, 'Metano e SF6'
  union all select 'Metano em 2025 face ao ano base de 2023, recalculado (%)', (select V from v where ID = 'SUS_META_CH4_STATUS'),
    (select round(100 * (VALOR_2025 / BASE - 1)) from REN_SUS_METAS where ORD = 3), 0, 'Metano e SF6'
  union all select 'SF6 em 2025 face ao ano base de 2023, recalculado (%)', (select V from v where ID = 'SUS_META_SF6_STATUS'),
    (select round(100 * (VALOR_2025 / BASE - 1)) from REN_SUS_METAS where ORD = 2), 0, 'Metano e SF6'
  union all select 'Variação do SF6 de 2024 para 2025, recalculada (%)', (select V from v where ID = 'SUS_SF6_VAR'),
    (select round(100 * (a.TCO2 / b.TCO2 - 1)) from REN_SUS_SF6 a, REN_SUS_SF6 b where a.ANO = 2025 and b.ANO = 2024), 0, 'Metano e SF6'
  union all select 'Meta de SF6: metade das emissões de 2023 (tCO2eq)', (select V from v where ID = 'SUS_META_SF6'),
    (select round(0.5 * BASE) from REN_SUS_METAS where ORD = 2), 1, 'Metano e SF6'
  -- Sustentabilidade · Energia e água
  union all select 'Consumo de 2025 sem as perdas e sem a produção renovável: o total menos as perdas e o solar (MWh)', (select V from v where ID = 'SUS_ENERGIA_OP_2025'),
    (select a.V - b.V - c.V - d.V from v a, v b, v c, v d where a.ID = 'SUS_ENERGIA_2025' and b.ID = 'SUS_ENERGIA_PERDAS_2025' and c.ID = 'SUS_ENERGIA_FV_2025' and d.ID = 'SUS_ENERGIA_TERMICO_2025'), 1, 'Energia e água'
  union all select 'Consumo de 2025 face a 2021, sem as perdas, recalculado (%)', (select V from v where ID = 'SUS_ENERGIA_OP_VAR_2021'),
    (select round(100 * (a.SEM_PERDAS_MWH / b.SEM_PERDAS_MWH - 1)) from REN_SUS_ENERGIA a, REN_SUS_ENERGIA b where a.ANO = 2025 and b.ANO = 2021), 0, 'Energia e água'
  union all select 'Aumento do consumo total de energia em 2025, das duas somas anuais (MWh)', (select V from v where ID = 'SUS_ENERGIA_VAR_MWH'),
    (select a.V - b.V from v a, v b where a.ID = 'SUS_ENERGIA_2025' and b.ID = 'SUS_ENERGIA_2024'), 1, 'Energia e água'
  union all select 'Água consumida em 2025: da rede mais de furo face ao total (m3)', (select V from v where ID = 'SUS_AGUA_2025'),
    (select a.V + b.V from v a, v b where a.ID = 'SUS_AGUA_REDE_2025' and b.ID = 'SUS_AGUA_FURO_2025'), 1, 'Energia e água'
  union all select 'Redução da água desde 2022, com o consumo de 2022 do Relatório Integrado 2024 (m3)', (select V from v where ID = 'SUS_AGUA_VAR_2022_M3'),
    (select a.CONSUMO_M3 - b.CONSUMO_M3 from REN_SUS_AGUA a, REN_SUS_AGUA b where a.ANO = 2025 and b.ANO = 2022), 0, 'Energia e água'
  union all select 'Redução da água desde 2022, recalculada (%)', (select V from v where ID = 'SUS_AGUA_VAR_2022'),
    (select round(100 * (a.CONSUMO_M3 / b.CONSUMO_M3 - 1)) from REN_SUS_AGUA a, REN_SUS_AGUA b where a.ANO = 2025 and b.ANO = 2022), 0, 'Energia e água'
  -- Sustentabilidade · Indicadores ESG
  union all select 'Taxonomia de 2025: o volume de negócios alinhado face ao total em euros (% x10)', 10 * (select V from v where ID = 'SUS_TAX_VN_2025'),
    (select round(1000 * a.V / b.V) from v a, v b where a.ID = 'SUS_TAX_VN_ALINHADO_EUR' and b.ID = 'SUS_TAX_VN_TOTAL_EUR'), 0, 'Indicadores ESG'
  union all select 'Taxonomia de 2025: o CAPEX alinhado face ao total em euros (% x10)', 10 * (select V from v where ID = 'SUS_TAX_CAPEX_2025'),
    (select round(1000 * a.V / b.V) from v a, v b where a.ID = 'SUS_TAX_CAPEX_ALINHADO_EUR' and b.ID = 'SUS_TAX_CAPEX_TOTAL_EUR'), 0, 'Indicadores ESG'
  union all select 'Taxonomia de 2025: o OPEX alinhado face ao total em euros (% x10)', 10 * (select V from v where ID = 'SUS_TAX_OPEX_2025'),
    (select round(1000 * a.V / b.V) from v a, v b where a.ID = 'SUS_TAX_OPEX_ALINHADO_EUR' and b.ID = 'SUS_TAX_OPEX_TOTAL_EUR'), 0, 'Indicadores ESG'
  -- Pessoas · Colaboradores
  union all select 'Colaboradores no fim de 2025: homens mais mulheres face ao total', (select V from v where ID = 'PES_TOTAL_2025'),
    (select a.V + b.V from v a, v b where a.ID = 'PES_HOMENS_2025' and b.ID = 'PES_MULHERES_2025'), 0, 'Colaboradores'
  union all select 'Colaboradores no fim de 2024: homens mais mulheres face ao total', (select V from v where ID = 'PES_TOTAL_2024'),
    (select a.V + b.V from v a, v b where a.ID = 'PES_HOMENS_2024' and b.ID = 'PES_MULHERES_2024'), 0, 'Colaboradores'
  union all select 'Colaboradores no fim de 2023: homens mais mulheres face ao total', (select V from v where ID = 'PES_TOTAL_2023'),
    (select a.V + b.V from v a, v b where a.ID = 'PES_HOMENS_2023' and b.ID = 'PES_MULHERES_2023'), 0, 'Colaboradores'
  union all select 'Colaboradores no fim de 2025: Portugal mais Chile face ao total', (select V from v where ID = 'PES_TOTAL_2025'),
    (select a.V + b.V from v a, v b where a.ID = 'PES_PORTUGAL' and b.ID = 'PES_CHILE'), 0, 'Colaboradores'
  union all select 'Do fim de 2024 ao fim de 2025, pelas entradas e saídas', (select V from v where ID = 'PES_TOTAL_2025'),
    (select a.V + b.V - c.V from v a, v b, v c where a.ID = 'PES_TOTAL_2024' and b.ID = 'PES_ENTRADAS_2025' and c.ID = 'PES_SAIDAS_2025'), 0, 'Colaboradores'
  union all select 'Taxa de rotatividade de 2025: a média das entradas e saídas sobre o efetivo (% x10)', 10 * (select V from v where ID = 'PES_ROTATIVIDADE_2025'),
    (select round(1000 * (b.V + c.V) / 2 / a.V) from v a, v b, v c where a.ID = 'PES_TOTAL_2025' and b.ID = 'PES_ENTRADAS_2025' and c.ID = 'PES_SAIDAS_2025'), 1, 'Colaboradores'
  union all select 'Mulheres no total de colaboradores em 2025, recalculado (% x10)', 10 * (select V from v where ID = 'PES_MULHERES_PCT'),
    (select round(1000 * a.V / b.V) from v a, v b where a.ID = 'PES_MULHERES_2025' and b.ID = 'PES_TOTAL_2025'), 0, 'Colaboradores'
  union all select 'Colaboradores de setembro de 2025 a setembro de 2026, variação recalculada (% x10)', 10 * (select V from v where ID = 'PES_TOTAL_9M26_VAR'),
    (select round(1000 * (a.V / b.V - 1)) from v a, v b where a.ID = 'PES_TOTAL_9M26' and b.ID = 'PES_TOTAL_9M25'), 1, 'Colaboradores'
  -- Pessoas · Formação e talento
  union all select 'Horas de formação de 2025: homens mais mulheres face ao total (h)', (select V from v where ID = 'PES_HORAS_2025'),
    (select a.V + b.V from v a, v b where a.ID = 'PES_HORAS_HOMENS_2025' and b.ID = 'PES_HORAS_MULHERES_2025'), 0, 'Formação e talento'
  union all select 'Média de horas de formação de 2025: as horas sobre os colaboradores (h)', (select V from v where ID = 'PES_MEDIA_HORAS_2025'),
    (select round(a.V / b.V) from v a, v b where a.ID = 'PES_HORAS_2025' and b.ID = 'PES_TOTAL_2025'), 0, 'Formação e talento'
  union all select 'Média de horas de formação de 2024: as horas sobre os colaboradores (h)', (select V from v where ID = 'PES_MEDIA_HORAS_2024'),
    (select round(a.V / b.V) from v a, v b where a.ID = 'PES_HORAS_2024' and b.ID = 'PES_TOTAL_2024'), 0, 'Formação e talento'
  union all select 'Horas de formação de 2024: as quatro áreas face ao total (h)', (select V from v where ID = 'PES_HORAS_2024'),
    (select sum(HORAS) from REN_PES_FORMACAO_AREAS where ANO = 2024), 1, 'Formação e talento'
  union all select 'Horas de formação de 2023: as quatro áreas face ao total (h)', (select V from v where ID = 'PES_HORAS_2023'),
    (select sum(HORAS) from REN_PES_FORMACAO_AREAS where ANO = 2023), 0, 'Formação e talento'
  -- Pessoas · Segurança no trabalho
  union all select 'Índice de gravidade de 2025, colaboradores ren: dias perdidos por milhão de horas do quadro (x10)', (select round(10 * INDICE_GRAVIDADE) from REN_PES_SEGURANCA where GRUPO = 'Colaboradores REN' and ANO = 2025),
    (select round(1e7 * DIAS_PERDIDOS / (HORAS_HOMENS + HORAS_MULHERES)) from REN_PES_ACIDENTES where ORD = 1), 1, 'Segurança no trabalho'
  union all select 'Índice de gravidade de 2025, prestadores de serviços: dias perdidos por milhão de horas do quadro (x10)', (select round(10 * INDICE_GRAVIDADE) from REN_PES_SEGURANCA where GRUPO = 'Prestadores de serviços' and ANO = 2025),
    (select round(1e7 * DIAS_PERDIDOS / (HORAS_HOMENS + HORAS_MULHERES)) from REN_PES_ACIDENTES where ORD = 2), 3, 'Segurança no trabalho'
  union all select 'Índice de gravidade global de 2025: dias perdidos por milhão de horas do quadro (x10)', (select round(10 * INDICE_GRAVIDADE) from REN_PES_SEGURANCA where GRUPO = 'Global REN' and ANO = 2025),
    (select round(1e7 * sum(DIAS_PERDIDOS) / sum(HORAS_HOMENS + HORAS_MULHERES)) from REN_PES_ACIDENTES), 1, 'Segurança no trabalho'
  union all select 'Variação do índice de frequência dos prestadores de serviços em 2025, recalculada (%)', (select V from v where ID = 'PES_IF_EPS_VAR'),
    (select round(100 * (a.INDICE_FREQUENCIA / b.INDICE_FREQUENCIA - 1)) from REN_PES_SEGURANCA a, REN_PES_SEGURANCA b where a.GRUPO = 'Prestadores de serviços' and b.GRUPO = a.GRUPO and a.ANO = 2025 and b.ANO = 2024), 0, 'Segurança no trabalho'
  union all select 'Variação do índice de gravidade dos prestadores de serviços em 2025, recalculada (%)', (select V from v where ID = 'PES_IG_EPS_VAR'),
    (select round(100 * (a.INDICE_GRAVIDADE / b.INDICE_GRAVIDADE - 1)) from REN_PES_SEGURANCA a, REN_PES_SEGURANCA b where a.GRUPO = 'Prestadores de serviços' and b.GRUPO = a.GRUPO and a.ANO = 2025 and b.ANO = 2024), 0, 'Segurança no trabalho'
  union all select 'Índice de frequência global de janeiro a setembro de 2026, variação recalculada (% x10)', 10 * (select V from v where ID = 'PES_IF_9M26_VAR'),
    (select round(1000 * (a.V / b.V - 1)) from v a, v b where a.ID = 'PES_IF_GLOBAL_9M26' and b.ID = 'PES_IF_GLOBAL_9M25'), 1, 'Segurança no trabalho'
  -- Telecomunicações · Rede e serviços
  union all select 'Receitas de 2025 por mercado, soma das partes (%)', 100,
    (select sum(PCT) from REN_TEL_RECEITAS), 0, 'Rede e serviços'
  -- Compras e fornecedores
  union all select 'Volume global de compras: variação de 2024 para 2025, recalculada (%)', (select V from v where ID = 'COM_VOLUME_VAR'),
    (select round(100 * (a.VOLUME / b.VOLUME - 1)) from REN_COM_ANOS a, REN_COM_ANOS b where a.ANO = 2025 and b.ANO = 2024), 0, 'Despesa'
  union all select 'Volume da Direção de Compras: variação de 2024 para 2025, recalculada (%)', (select V from v where ID = 'COM_VOLUME_DC_VAR'),
    (select round(100 * (a.VOLUME_DC / b.VOLUME_DC - 1)) from REN_COM_ANOS a, REN_COM_ANOS b where a.ANO = 2025 and b.ANO = 2024), 0, 'Despesa'
  union all select 'Processos de compra adjudicados: variação de 2024 para 2025, recalculada (%)', (select V from v where ID = 'COM_PROCESSOS_VAR'),
    (select round(100 * (a.PROCESSOS / b.PROCESSOS - 1)) from REN_COM_ANOS a, REN_COM_ANOS b where a.ANO = 2025 and b.ANO = 2024), 0, 'Despesa'
  union all select 'Processos adjudicados pela Direção de Compras: variação de 2024 para 2025, recalculada (%)', (select V from v where ID = 'COM_PROCESSOS_DC_VAR'),
    (select round(100 * (a.PROCESSOS_DC / b.PROCESSOS_DC - 1)) from REN_COM_ANOS a, REN_COM_ANOS b where a.ANO = 2025 and b.ANO = 2024), 0, 'Despesa'
  union all select 'Fornecedores qualificados: variação de 2024 para 2025, recalculada (%)', (select V from v where ID = 'COM_QUALIFICADOS_VAR'),
    (select round(100 * (a.QUALIFICADOS / b.QUALIFICADOS - 1)) from REN_COM_ANOS a, REN_COM_ANOS b where a.ANO = 2025 and b.ANO = 2024), 0, 'Fornecedores'
  union all select 'Qualificações de fornecedores: variação de 2024 para 2025, recalculada (%)', (select V from v where ID = 'COM_QUALIFICACOES_VAR'),
    (select round(100 * (a.QUALIFICACOES / b.QUALIFICACOES - 1)) from REN_COM_ANOS a, REN_COM_ANOS b where a.ANO = 2025 and b.ANO = 2024), 0, 'Fornecedores'
  union all select 'Fornecedores qualificados por nível, soma das partes (%)', 100,
    (select sum(PCT) from REN_COM_NIVEIS), 0, 'Fornecedores'
  -- Regulação · Proveitos permitidos and Tarifas
  union all select 'Proveitos permitidos da REN na eletricidade em 2026: transporte mais gestão global do sistema (mil €)', (select V from v where ID = 'REG_EE_REN_PP_2026'),
    (select sum(ATUAL) from REN_REG_PROVEITOS where SETOR = 'Eletricidade'), 0, 'Proveitos permitidos'
  union all select 'Variação dos proveitos permitidos de transporte de energia elétrica em 2026, recalculada (% x10)', 10 * (select V from v where ID = 'REG_EE_TEE_PP_VAR_2026'),
    (select round(1000 * (ATUAL / ANTERIOR - 1)) from REN_REG_PROVEITOS where ORD = 1), 0, 'Proveitos permitidos'
  union all select 'Variação dos proveitos permitidos de gestão global do sistema em 2026, recalculada (% x10)', 10 * (select V from v where ID = 'REG_EE_GGS_PP_VAR_2026'),
    (select round(1000 * (ATUAL / ANTERIOR - 1)) from REN_REG_PROVEITOS where ORD = 2), 0, 'Proveitos permitidos'
  union all select 'Proveitos a recuperar com as tarifas de URT em 2026, variação recalculada (% x10)', 10 * (select V from v where ID = 'REG_EE_URT_REC_VAR_2026'),
    (select round(1000 * (a.V / b.V - 1)) from v a, v b where a.ID = 'REG_EE_URT_REC_2026' and b.ID = 'REG_EE_URT_REC_2025'), 0, 'Tarifas'
  union all select 'Proveitos a recuperar com as tarifa de UGS da REN em 2026, variação recalculada (% x10)', 10 * (select V from v where ID = 'REG_EE_UGS_REC_VAR_2026'),
    (select round(1000 * (a.V / b.V - 1)) from v a, v b where a.ID = 'REG_EE_UGS_ORT_REC_2026' and b.ID = 'REG_EE_UGS_ORT_REC_2025'), 0, 'Tarifas'
  -- Garantias de Origem · the EEGO workbook against itself and against the ENSE's audit (Tabela 1, millions of GO)
  union all select 'GO emitidas em 2025: as cinco tecnologias face ao total (GO)', (select V from v where ID = 'GO_EEGO_2025_EMISSAO_TRANSACAO'),
    (select sum(GO) from REN_GO_TECNOLOGIAS where ANO = 2025), 0, 'Emissão'
  union all select 'GO emitidas em 2024: as cinco tecnologias face ao total (GO)', (select V from v where ID = 'GO_EEGO_2024_EMISSAO_TRANSACAO'),
    (select sum(GO) from REN_GO_TECNOLOGIAS where ANO = 2024), 0, 'Emissão'
  union all select 'GO emitidas de janeiro a novembro de 2026: as cinco tecnologias face ao total (GO)', (select V from v where ID = 'GO_EEGO_2026_EMISSAO_TRANSACAO'),
    (select sum(GO) from REN_GO_TECNOLOGIAS where ANO = 2026), 0, 'Emissão'
  union all select 'GO exportadas em 2025: a estatística da EEGO face ao relatório da ENSE (milhões x10)', 10 * (select V from v where ID = 'GO_ENSE_2025_EXPORTACAO'),
    (select round(GO / 1e5) from REN_GO_FLUXOS where FLUXO = 'Exportação' and ANO = 2025), 1, 'Transferências'
  union all select 'GO importadas em 2025: a estatística da EEGO face ao relatório da ENSE (milhões x10)', 10 * (select V from v where ID = 'GO_ENSE_2025_IMPORTACAO'),
    (select round(GO / 1e5) from REN_GO_FLUXOS where FLUXO = 'Importação' and ANO = 2025), 1, 'Transferências'
  union all select 'GO exportadas em 2024: a estatística da EEGO face ao relatório da ENSE (milhões x10)', 10 * (select V from v where ID = 'GO_ENSE_2024_EXPORTACAO'),
    (select round(GO / 1e5) from REN_GO_FLUXOS where FLUXO = 'Exportação' and ANO = 2024), 1, 'Transferências'
  union all select 'GO importadas em 2024: a estatística da EEGO face ao relatório da ENSE (milhões x10)', 10 * (select V from v where ID = 'GO_ENSE_2024_IMPORTACAO'),
    (select round(GO / 1e5) from REN_GO_FLUXOS where FLUXO = 'Importação' and ANO = 2024), 1, 'Transferências'
  union all select 'GO transferidas em 2025, para a DGEG, para o CUR e entre outras contas, face ao relatório da ENSE (milhões x10)', 10 * (select V from v where ID = 'GO_ENSE_2025_TRANSFERENCIA'),
    (select round(sum(GO) / 1e5) from REN_GO_FLUXOS where FLUXO like 'Transferência%' and ANO = 2025), 1, 'Transferências'
  union all select 'GO transferidas em 2024, para a DGEG, para o CUR e entre outras contas, face ao relatório da ENSE (milhões x10)', 10 * (select V from v where ID = 'GO_ENSE_2024_TRANSFERENCIA'),
    (select round(sum(GO) / 1e5) from REN_GO_FLUXOS where FLUXO like 'Transferência%' and ANO = 2024), 1, 'Transferências'
  union all select 'GO transferidas para a DGEG em 2025: a estatística da EEGO face ao relatório da ENSE (milhões x10)', 10 * (select V from v where ID = 'GO_ENSE_2025_TRANSFERENCIA_DGEG'),
    (select round(GO / 1e5) from REN_GO_FLUXOS where FLUXO = 'Transferência para a DGEG' and ANO = 2025), 1, 'Transferências'
)
select CHECK_NAME, EXPECTED, ACTUAL, TOL, PAGINA,
  case when PAGINA in ('Resultados', 'Base de ativos regulada', 'Dívida e financiamento') then 'financas'
       when PAGINA in ('Transemel · Chile', 'Electrogas · Chile', 'Cahora Bassa · Moçambique') then 'internacional'
       when PAGINA in ('Emissões', 'Metano e SF6', 'Energia e água', 'Indicadores ESG') then 'sustentabilidade'
       when PAGINA in ('Colaboradores', 'Formação e talento', 'Segurança no trabalho') then 'pessoas'
       when PAGINA = 'Rede e serviços' then 'telecom'
       when PAGINA in ('Despesa', 'Fornecedores') then 'compras'
       when PAGINA in ('Proveitos permitidos', 'Tarifas') then 'regulacao'
       when PAGINA in ('Emissão', 'Transferências', 'Cancelamentos') then 'garantias-origem' end AREA,
  abs(ACTUAL - EXPECTED) <= TOL PASS from checks;

select AREA, count(*) CHECKS, count_if(PASS) PASSING, listagg(iff(PASS, null, CHECK_NAME), ' | ') FAILING from REN_EMP_CHECKS group by AREA order by AREA;
