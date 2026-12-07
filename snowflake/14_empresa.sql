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

-- ---------- Published figures, with the words and the page of the document they come from ----------
create or replace table REN_EMP_SOURCES (ID string, TITLE string, PUBLISHER string, PUBLISHED string, URL string);
insert into REN_EMP_SOURCES values
  ('RI25', 'Relatório Integrado 2025', 'REN', 'março de 2026', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf'),
  ('RI24', 'Relatório Integrado 2024', 'REN', 'março de 2025', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf'),
  ('R9M26', 'Results report 9M26', 'REN', '12 de novembro de 2026', 'https://www.ren.pt/media/ijidfjfh/ren-results-report_9m26.pdf'),
  ('N9M26', '9M2026: Consumo elétrico recorde em Portugal e concretização do regresso do Estado ao capital da REN', 'REN', '11 de novembro de 2026', 'https://www.ren.pt/media/noticias/9m2026-consumo-eletrico-recorde-em-portugal-e-concretizacao-do-regresso-do-estado-ao-capital-da-ren');

-- Chart readings (a table's or a chart's numbers, as printed on the page) are joined with «;» in QUOTE. The liquidity
-- footnote of the 9M26 report's p20 is printed on the page but is not in the PDF's text layer: read on the rendered page.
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
  ('INT_EG_VALOR_2023', 'internacional', 'Valor escriturado da participação na Electrogas, fim de 2023', 157256, 'milhares de €', 'Electrogas, S.A. Transporte de gás Chile 19.245 10.198 26.714 4.829 5.576 48.875 28.598 26.507 42,5 157.256 12.154', 'https://www.ren.pt/media/wotd5sts/relatorio-integrado-2024-ren.pdf#page=350');

-- ---------- Where two parts of the reports give the same thing differently, the pages show both ----------
create or replace table REN_EMP_DISCREPANCIES (PAGINA string, TEMA string, FONTE_A string, FONTE_B string);
insert into REN_EMP_DISCREPANCIES values
  ('internacional/electrogas', 'Dividendos da Electrogas atribuídos em 2025 (milhares de euros)', 'Relatório Integrado 2025, nota 10: «Atribuição de dividendos da Electrogas e OMIP (13.028)»', 'Relatório Integrado 2025, partes relacionadas: «Dividendos Electrogas (Nota 10) 13.028»');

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
)
select CHECK_NAME, EXPECTED, ACTUAL, TOL, PAGINA,
  case when PAGINA in ('Resultados', 'Base de ativos regulada', 'Dívida e financiamento') then 'financas'
       when PAGINA in ('Transemel · Chile', 'Electrogas · Chile', 'Cahora Bassa · Moçambique') then 'internacional' end AREA,
  abs(ACTUAL - EXPECTED) <= TOL PASS from checks;

select AREA, count(*) CHECKS, count_if(PASS) PASSING, listagg(iff(PASS, null, CHECK_NAME), ' | ') FAILING from REN_EMP_CHECKS group by AREA order by AREA;
