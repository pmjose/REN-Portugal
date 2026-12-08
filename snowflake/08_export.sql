-- REN_INSIGHTS export: one view assembles everything the Visão geral pages show, so the KPIs, charts, briefs and alerts
-- all come from the same tables in one query. Nulls are kept as JSON null (a gap, never a zero).
-- scripts/export.mjs reads REN_EXPORT_DOC and REN_EXPORT_QA and writes public/data/visao-geral.json and cowork.json.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/08_export.sql
use database REN_INSIGHTS;
use schema AI;
use warehouse REN_WH;

create or replace view REN_EXPORT_DOC as
with p as (select * from REN_PERIODS),
mix as (
  select IDX, any_value(HHMM) T,
    max(iff(SERIE = 'Hídrica', MW, null)) H, max(iff(SERIE = 'Eólica', MW, null)) E, max(iff(SERIE = 'Solar', MW, null)) S,
    max(iff(SERIE = 'Biomassa', MW, null)) B, max(iff(SERIE = 'Gás Natural', MW, null)) G,
    nullif(coalesce(max(iff(SERIE = 'Outra Térmica', MW, null)), 0) + coalesce(max(iff(SERIE = 'Carvão', MW, null)), 0) + coalesce(max(iff(SERIE = 'Ondas', MW, null)), 0), 0) O,
    max(iff(SERIE = 'Injeção de Baterias', MW, null)) IB, max(iff(SERIE = 'Importação', MW, null)) I,
    max(iff(SERIE = 'Exportação', MW, null)) X, max(iff(SERIE = 'Bombagem', MW, null)) PB, max(iff(SERIE = 'Consumo Baterias', MW, null)) CB,
    max(iff(SERIE = 'Consumo', MW, null)) C, max(iff(SERIE = 'Consumo + Armazenamento', MW, null)) CA
  from CORE.REN_ELEC_QH where DAY = (select DIA from p) group by IDX
),
pq as (
  select IDX, any_value(HHMM) T, max(iff(ZONE = 'PT', EUR_MWH, null)) PT, max(iff(ZONE = 'ES', EUR_MWH, null)) ES
  from CORE.REN_PRICE_QH where DAY = (select DIA_PRECOS from p) group by IDX
),
fc as (
  select c.DAY, e.CONSUMO_GWH REAL, b.FORECAST BT, f.FORECAST PREV, f.LOWER_BOUND LO, f.UPPER_BOUND HI, t.TSOURCE, c.HOLIDAY
  from CORE.REN_CALENDAR c
  left join CORE.REN_ELEC_DAILY e on e.DAY = c.DAY
  left join ML.REN_DEMAND_BT b on b.DAY = c.DAY
  left join ML.REN_DEMAND_FC f on f.DAY = c.DAY
  left join ML.REN_TEMP t on t.DAY = c.DAY and c.DAY > (select DIA from p)
  where c.DAY between dateadd(day, -41, (select DIA from p)) and dateadd(day, 28, (select DIA from p))
),
gas60 as (
  select g.DAY, g.GNL_EXISTENCIAS_PCT, g.GNL_EXISTENCIAS_GWH, g.GNL_DESCARGA_NAVIOS_GWH, s.GNL_DIAS_COBERTURA, g.ARM_EXISTENCIAS_PCT,
    g.CONSUMO_GWH, g.MERCADO_ELETRICO_GWH, g.MERCADO_CONVENCIONAL_GWH, g.RNTG_SAIDA_INTERLIGACOES_GWH
  from CORE.REN_GAS_DAILY g left join REN_SIGNALS s on s.DAY = g.DAY
  where g.DAY between dateadd(day, -59, (select DIA_GAS from p)) and (select DIA_GAS from p)
),
gasfc as (
  select c.DAY, g.MERCADO_CONVENCIONAL_GWH REAL, f.FORECAST PREV, f.LOWER_BOUND LO, f.UPPER_BOUND HI
  from CORE.REN_CALENDAR c left join CORE.REN_GAS_DAILY g on g.DAY = c.DAY left join ML.REN_GAS_FC f on f.DAY = c.DAY
  where c.DAY between dateadd(day, -27, (select DIA_GAS from p)) and dateadd(day, 14, (select DIA_GAS from p))
),
mesd as (
  select e.DAY, e.HIDRICA_GWH, e.EOLICA_GWH, e.SOLAR_GWH, e.BIOMASSA_GWH, e.GAS_NATURAL_GWH, e.OUTRA_TERMICA_GWH,
    greatest(e.SALDO_IMPORTADOR_GWH, 0) SALDO_GWH, e.CONSUMO_GWH, e.RENOVAVEL_PCT, pr.PT_AVG, pr.ES_AVG, sp.SPLIT_PCT,
    g.MERCADO_ELETRICO_GWH, g.MERCADO_CONVENCIONAL_GWH
  from CORE.REN_ELEC_DAILY e
  left join CORE.REN_PRICE_DAILY pr on pr.DAY = e.DAY
  left join CORE.REN_PRICE_SPLIT_DAILY sp on sp.DAY = e.DAY
  left join CORE.REN_GAS_DAILY g on g.DAY = e.DAY
  where date_trunc(month, e.DAY) = (select MES from p)
),
mesm as (select * from CORE.REN_ELEC_MONTHLY where MONTH = (select MES from p)),
mesm1 as (select * from CORE.REN_ELEC_MONTHLY where MONTH = dateadd(year, -1, (select MES from p))),
mesfontes as (
  select 'Hídrica' FONTE, 1 ORD, (select HIDRICA_GWH from mesm) A, (select HIDRICA_GWH from mesm1) B
  union all select 'Eólica', 2, (select EOLICA_GWH from mesm), (select EOLICA_GWH from mesm1)
  union all select 'Solar', 3, (select SOLAR_GWH from mesm), (select SOLAR_GWH from mesm1)
  union all select 'Biomassa', 4, (select BIOMASSA_GWH from mesm), (select BIOMASSA_GWH from mesm1)
  union all select 'Gás natural', 5, (select GAS_NATURAL_GWH from mesm), (select GAS_NATURAL_GWH from mesm1)
  union all select 'Saldo importador', 6, (select greatest(SALDO_IMPORTADOR_GWH, 0) from mesm), (select greatest(SALDO_IMPORTADOR_GWH, 0) from mesm1)
),
anom as (
  select m.MONTH, m.CONSUMO_GWH C, m1.CONSUMO_GWH C1, cm.VAR_MES_PCT, cm.VAR_MES_CTWD_PCT, m.RENOVAVEL_PCT,
    m.HIDRICA_GWH, m.EOLICA_GWH, m.SOLAR_GWH, m.BIOMASSA_GWH, m.GAS_NATURAL_GWH, greatest(m.SALDO_IMPORTADOR_GWH, 0) SALDO_GWH, m.ABASTECIMENTO_GWH
  from CORE.REN_ELEC_MONTHLY m
  left join CORE.REN_ELEC_MONTHLY m1 on m1.MONTH = dateadd(year, -1, m.MONTH)
  left join CORE.REN_ELEC_CONSUMO_MENSAL cm on cm.MONTH = m.MONTH
  where year(m.MONTH) = (select ANO from p)
),
cap as (
  select MONTH,
    max(iff(TECH = 'SOLAR', MW, null)) SOLAR, max(iff(TECH = 'EOLICA', MW, null)) EOLICA, max(iff(TECH = 'HIDRICA', MW, null)) HIDRICA,
    max(iff(TECH = 'GAS_NATURAL', MW, null)) GAS, max(iff(TECH = 'BIOMASSA', MW, null)) BIOMASSA, max(iff(TECH = 'BOMBAGEM', MW, null)) BOMBAGEM,
    max(iff(TECH = 'PRODUCAO_TOTAL', MW, null)) TOTAL
  from CORE.REN_CAPACITY_MONTHLY
  where MONTH between dateadd(month, -24, (select MES from p)) and (select MES from p)
  group by MONTH
),
al as (
  select a.*, g.NAME AGENT_NAME, t.TRACE, x.R:porque_importa::string WHY
  from REN_ALERTS a join REN_AGENTS g on g.AGENT_ID = a.AGENT_ID
  left join REN_ALERT_TRACE t on t.ALERT_ID = a.ALERT_ID
  left join REN_ALERT_AI x on x.ALERT_ID = a.ALERT_ID
),
brief as (select SCOPE, BRIEF, SOURCES, MODEL, GENERATED_AT from REN_BRIEFS)
select object_construct_keep_null(
  'meta', object_construct_keep_null(
    'gerado_em', to_varchar(current_timestamp(), 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM'),
    'dia', (select DIA from p), 'dia_precos', (select DIA_PRECOS from p), 'dia_gas', (select DIA_GAS from p), 'mes', (select MES from p), 'ano', (select ANO from p),
    'modelos_treinados_em', (select to_varchar(max(TRAINED_AT), 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM') from ML.REN_MODELS),
    'base_de_dados', 'REN_INSIGHTS', 'armazem', 'REN_WH', 'agente', 'REN_INSIGHTS.AI.REN_INSIGHTS_AGENT', 'vista_semantica', 'REN_INSIGHTS.AI.REN_INSIGHTS_SV',
    'dias_de_historico', (select count(*) from CORE.REN_ELEC_DAILY), 'historico_desde', (select min(DAY) from CORE.REN_ELEC_DAILY)
  ),
  'hoje', object_construct_keep_null(
    'factos', (select FACTS from REN_FACTS where SCOPE = 'hoje'),
    'briefing', (select object_construct_keep_null('texto', BRIEF, 'fontes', SOURCES, 'modelo', MODEL, 'gerado_em', to_varchar(GENERATED_AT, 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM')) from brief where SCOPE = 'hoje'),
    'mix', (select array_agg(object_construct_keep_null('t', T, 'hidrica', H, 'eolica', E, 'solar', S, 'biomassa', B, 'gas', G, 'outra', O, 'baterias', IB,
              'importacao', I, 'exportacao', X, 'bombagem', PB, 'carga_baterias', CB, 'consumo', C, 'consumo_armazenamento', CA)) within group (order by IDX) from mix),
    'precos', (select array_agg(object_construct_keep_null('t', T, 'pt', PT, 'es', ES)) within group (order by IDX) from pq),
    'previsao', (select array_agg(object_construct_keep_null('d', DAY, 'real', REAL, 'backtest', BT, 'prev', PREV, 'min', LO, 'max', HI, 'temp', TSOURCE, 'feriado', HOLIDAY)) within group (order by DAY) from fc),
    'gas', (select array_agg(object_construct_keep_null('d', DAY, 'gnl_pct', GNL_EXISTENCIAS_PCT, 'gnl_gwh', GNL_EXISTENCIAS_GWH, 'descarga', GNL_DESCARGA_NAVIOS_GWH,
              'cobertura', GNL_DIAS_COBERTURA, 'carrico_pct', ARM_EXISTENCIAS_PCT, 'consumo', CONSUMO_GWH, 'eletrico', MERCADO_ELETRICO_GWH,
              'convencional', MERCADO_CONVENCIONAL_GWH, 'exportacao', RNTG_SAIDA_INTERLIGACOES_GWH)) within group (order by DAY) from gas60),
    'previsao_gas', (select array_agg(object_construct_keep_null('d', DAY, 'real', REAL, 'prev', PREV, 'min', LO, 'max', HI)) within group (order by DAY) from gasfc)
  ),
  'mes', object_construct_keep_null(
    'factos', (select FACTS from REN_FACTS where SCOPE = 'mes'),
    'briefing', (select object_construct_keep_null('texto', BRIEF, 'fontes', SOURCES, 'modelo', MODEL, 'gerado_em', to_varchar(GENERATED_AT, 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM')) from brief where SCOPE = 'mes'),
    'dias', (select array_agg(object_construct_keep_null('d', DAY, 'hidrica', HIDRICA_GWH, 'eolica', EOLICA_GWH, 'solar', SOLAR_GWH, 'biomassa', BIOMASSA_GWH,
              'gas', GAS_NATURAL_GWH, 'outra', OUTRA_TERMICA_GWH, 'saldo', SALDO_GWH, 'consumo', CONSUMO_GWH, 'renovavel_pct', RENOVAVEL_PCT,
              'pt', PT_AVG, 'es', ES_AVG, 'separacao_pct', SPLIT_PCT, 'gas_eletrico', MERCADO_ELETRICO_GWH, 'gas_convencional', MERCADO_CONVENCIONAL_GWH)) within group (order by DAY) from mesd),
    'fontes', (select array_agg(object_construct_keep_null('fonte', FONTE, 'atual', A, 'anterior', B)) within group (order by ORD) from mesfontes),
    'origem_gas', (select array_agg(object_construct_keep_null('origem', ORIGEM, 'pct', PCT)) within group (order by PCT desc) from CORE.REN_GAS_ORIGEM_MENSAL where MONTH = (select MES from p) and PCT > 0),
    'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'ok', PASS)) from CORE.REN_CHECKS)
  ),
  'ano', object_construct_keep_null(
    'factos', (select FACTS from REN_FACTS where SCOPE = 'ano'),
    'briefing', (select object_construct_keep_null('texto', BRIEF, 'fontes', SOURCES, 'modelo', MODEL, 'gerado_em', to_varchar(GENERATED_AT, 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM')) from brief where SCOPE = 'ano'),
    'meses', (select array_agg(object_construct_keep_null('m', MONTH, 'consumo', C, 'consumo_ano_anterior', C1, 'var_pct', VAR_MES_PCT, 'var_corrigida_pct', VAR_MES_CTWD_PCT,
              'renovavel_pct', RENOVAVEL_PCT, 'hidrica', HIDRICA_GWH, 'eolica', EOLICA_GWH, 'solar', SOLAR_GWH, 'biomassa', BIOMASSA_GWH, 'gas', GAS_NATURAL_GWH,
              'saldo', SALDO_GWH, 'abastecimento', ABASTECIMENTO_GWH)) within group (order by MONTH) from anom),
    'dezembro_ano_anterior', (select CONSUMO_GWH from CORE.REN_ELEC_MONTHLY where MONTH = date_from_parts((select ANO from p) - 1, 12, 1)),
    'projecao', (select object_construct_keep_null('publicado_gwh', JAN_NOV_GWH, 'dezembro_real_gwh', DEC_ACTUAL_GWH, 'dezembro_real_dias', DEC_ACTUAL_DAYS,
              'dezembro_previsto_gwh', round(DEC_FORECAST_GWH, 1), 'dezembro_previsto_dias', DEC_FORECAST_DAYS, 'total_gwh', round(TOTAL_2026_GWH),
              'total_min_gwh', round(TOTAL_2026_LOW_GWH), 'total_max_gwh', round(TOTAL_2026_HIGH_GWH), 'ano_anterior_gwh', TOTAL_2025_GWH, 'var_pct', VAR_PCT) from ML.REN_PROJECTION_2026),
    'potencia', (select array_agg(object_construct_keep_null('m', MONTH, 'solar', SOLAR, 'eolica', EOLICA, 'hidrica', HIDRICA, 'gas', GAS, 'biomassa', BIOMASSA,
              'bombagem', BOMBAGEM, 'total', TOTAL)) within group (order by MONTH) from cap)
  ),
  'modelos', (select array_agg(object_construct_keep_null('modelo', MODEL, 'finalidade', PURPOSE, 'algoritmo', ALGORITHM, 'dias_treino', TRAIN_DAYS,
              'treino_desde', TRAIN_FROM, 'treino_ate', TRAIN_TO, 'variaveis', FEATURES, 'mape_pct', MAPE_PCT, 'cobertura_pct', COVERAGE_PCT,
              'treinado_em', to_varchar(TRAINED_AT, 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM'))) from ML.REN_MODELS),
  'importancia', (select array_agg(object_construct_keep_null('variavel', FEATURE_NAME, 'peso', round(SCORE, 4))) within group (order by SCORE desc) from ML.REN_DEMAND_IMPORTANCE where SCORE > 0),
  'agentes', (select array_agg(object_construct_keep_null('id', g.AGENT_ID, 'nome', g.NAME, 'dominio', g.DOMAIN, 'autonomia', g.AUTONOMY, 'guarda', g.GUARDRAIL,
              'sistema', g.SYSTEM, 'verificacoes', g.CHECKS, 'fontes', g.SOURCES,
              'avaliado_em', (select to_varchar(max(EVALUATED_AT), 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM') from REN_ALERTS))) from REN_AGENTS g),
  'alertas', (select array_agg(object_construct_keep_null('id', ALERT_ID, 'regra', RULE_ID, 'agente', AGENT_ID, 'agente_nome', AGENT_NAME, 'severidade', SEVERITY,
              'aberto', IS_OPEN, 'aberto_em', OPENED_ON, 'encerrado_em', CLOSED_ON, 'inicio', START_DAY, 'fim', END_DAY, 'dias', DAYS,
              'titulo', TITLE, 'resumo', SUMMARY, 'porque', WHY, 'acao', ACTION, 'autonomia', AUTONOMY, 'sistema', SYSTEM, 'verificacao', VERIFY,
              'evidencia', EVIDENCE, 'fontes', SOURCES, 'traco', TRACE)) within group (order by IS_OPEN desc, OPENED_ON desc) from al)
) DOC;

create or replace view REN_EXPORT_QA as
select ROUTE, ORD, CHART, QUESTION, RESPONSE, to_varchar(STARTED_AT, 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM') STARTED_AT, to_varchar(ANSWERED_AT, 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM') ANSWERED_AT
from REN_AGENT_QA;

select array_size(DOC:hoje:mix) MIX_POINTS, array_size(DOC:hoje:precos) PRICE_POINTS, array_size(DOC:hoje:previsao) FC_POINTS, array_size(DOC:alertas) ALERTS, length(to_varchar(DOC)) BYTES
from REN_EXPORT_DOC;

-- ---------- One document per area (operacao, mercado, rede, gas, gnl, armazenamento, distribuicao, gases-renovaveis, investimento, ativos, territorio, financas, internacional, sustentabilidade, pessoas, telecom, compras, regulacao, garantias-origem), written to public/data/<NAME>.json ----------
create or replace view REN_EXPORT_PAGES as
with p as (select * from REN_PERIODS),
-- A reading that still has a number outside its facts after the rewrite is withheld: the page shows no reading.
pg as (
  select f.ROUTE, split_part(f.ROUTE, '/', 2) TAB, split_part(f.ROUTE, '/', 1) AREA, f.FACTS, f.SOURCES,
    iff(array_size(c.BAD) = 0, r.READING, null) READING, iff(array_size(c.BAD) = 0, r.GENERATED_AT, null) GENERATED_AT
  from REN_PAGE_FACTS f left join REN_PAGE_READINGS r on r.ROUTE = f.ROUTE left join REN_PAGE_READINGS_CHECK c on c.ROUTE = f.ROUTE
),
pages as (
  select AREA, object_agg(TAB, object_construct_keep_null('factos', FACTS, 'fontes', SOURCES, 'leitura', READING,
    'gerado_em', to_varchar(GENERATED_AT, 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM'))) PAGINAS
  from pg group by AREA
),
meta as (
  select object_construct_keep_null(
    'gerado_em', to_varchar(current_timestamp(), 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM'),
    'dia', (select DIA from p), 'dia_gas', (select DIA_GAS from p), 'mes', (select MES from p), 'ano', (select ANO from p),
    'base_de_dados', 'REN_INSIGHTS', 'armazem', 'REN_WH', 'agente', 'REN_INSIGHTS.AI.REN_INSIGHTS_AGENT', 'vista_semantica', 'REN_INSIGHTS.AI.REN_INSIGHTS_SV',
    'modelos_treinados_em', (select to_varchar(max(TRAINED_AT), 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM') from ML.REN_MODELS)
  ) M
),
-- Operação do sistema
rows_ as (select array_agg(object_construct_keep_null('tipo', TYPE, 'rotulo', LABEL, 'nivel', LEVEL, 'grupo', KIND, 'ponta', QH_SERIES is not null)) within group (order by ORD) R from CORE.REN_BALANCE_ROWS),
bd as (
  select DAY, object_agg(TYPE, object_construct_keep_null('g', GWH, 'p', PEAK_MW, 'h', PEAK_AT, 'e', EQ_DAY_GWH, 'a', MTD_GWH, 'a1', MTD_PREV_GWH)) L
  from CORE.REN_ELEC_BALANCE_DAILY where DAY > dateadd(day, -31, (select DIA from p)) and DAY <= (select DIA from p) group by DAY
),
fx as (
  select DAY, array_agg(HHMM) within group (order by IDX) T, array_agg(round(CONSUMO)) within group (order by IDX) C,
    array_agg(round(HIDRICA)) within group (order by IDX) H, array_agg(round(BOMBAGEM)) within group (order by IDX) B,
    array_agg(round(SOLAR)) within group (order by IDX) S, array_agg(round(INJECAO_BATERIAS)) within group (order by IDX) BI,
    array_agg(round(CARGA_BATERIAS)) within group (order by IDX) BC
  from CORE.REN_ELEC_FLEX_QH where DAY > dateadd(day, -31, (select DIA from p)) and DAY <= (select DIA from p) group by DAY
),
-- Verified peaks up to the portal's day (the quarter-hours of the next day may already be loaded), then the forecast.
pk as (
  select d.DAY, r.PEAK_MW REAL, r.PEAK_AT HORA, b.FORECAST BT, f.FORECAST PREV, f.LOWER_BOUND LO, f.UPPER_BOUND HI
  from (select DAY from CORE.REN_ELEC_PEAK_DAILY where DAY > dateadd(day, -60, (select DIA from p)) and DAY <= (select DIA from p) union select DAY from ML.REN_PEAK_FC) d
  cross join p
  left join CORE.REN_ELEC_PEAK_DAILY r on r.DAY = d.DAY and r.DAY <= p.DIA
  left join ML.REN_PEAK_BT b on b.DAY = d.DAY
  left join ML.REN_PEAK_FC f on f.DAY = d.DAY
),
bm as (
  select MONTH, object_agg(TYPE, object_construct_keep_null('g', GWH, 'p', PEAK_MW, 'q', PEAK_AT, 'y', YTD_GWH, 'a', PREV_GWH, 'ay', PREV_YTD_GWH)) L
  from CORE.REN_ELEC_BALANCE_MONTHLY where MONTH > dateadd(month, -24, (select MES from p)) group by MONTH
),
hist as (
  select MONTH,
    max(iff(TYPE = 'HIDRICA', GWH, null)) HIDRICA, max(iff(TYPE = 'EOLICA', GWH, null)) EOLICA, max(iff(TYPE = 'SOLAR', GWH, null)) SOLAR,
    max(iff(TYPE = 'BIOMASSA', GWH, null)) BIOMASSA, max(iff(TYPE = 'GAS_NATURAL', GWH, null)) GAS, max(iff(TYPE = 'CARVAO', GWH, null)) CARVAO,
    max(iff(TYPE = 'OUTRA_TERMICA', GWH, null)) OUTRA, max(iff(TYPE = 'SALDO_IMPORTADOR', GWH, null)) SALDO, max(iff(TYPE = 'CONSUMO', GWH, null)) CONSUMO,
    max(iff(TYPE = 'CONSUMO_BOMBAGEM', GWH, null)) BOMBAGEM, max(iff(TYPE = 'PRODUCAO_BOMBAGEM', GWH, null)) TURB_BOMBAGEM,
    max(iff(TYPE = 'INJECAO_BATERIAS', GWH, null)) BAT_INJ, max(iff(TYPE = 'CONSUMO_BATERIAS', GWH, null)) BAT_CARGA
  from CORE.REN_ELEC_BALANCE_MONTHLY group by MONTH
),
cap as (
  select MONTH,
    max(iff(TECH = 'HIDRICA', MW, null)) HIDRICA, max(iff(TECH = 'EOLICA', MW, null)) EOLICA, max(iff(TECH = 'SOLAR', MW, null)) SOLAR,
    max(iff(TECH = 'BIOMASSA', MW, null)) BIOMASSA, max(iff(TECH = 'GAS_NATURAL', MW, null)) GAS, max(iff(TECH = 'CARVAO', MW, null)) CARVAO,
    max(iff(TECH = 'OUTRA_TERMICA', MW, null)) OUTRA, max(iff(TECH = 'BOMBAGEM', MW, null)) BOMBAGEM, max(iff(TECH = 'PRODUCAO_TOTAL', MW, null)) TOTAL
  from CORE.REN_CAPACITY_MONTHLY group by MONTH
),
util as (
  select MONTH, max(iff(TYPE = 'EOLICA', UTIL_PCT, null)) EOLICA, max(iff(TYPE = 'SOLAR', UTIL_PCT, null)) SOLAR, max(iff(TYPE = 'HIDRICA', UTIL_PCT, null)) HIDRICA,
    max(iff(TYPE = 'GAS_NATURAL', UTIL_PCT, null)) GAS, max(iff(TYPE = 'BIOMASSA', UTIL_PCT, null)) BIOMASSA, max(iff(TYPE = 'CARVAO', UTIL_PCT, null)) CARVAO
  from CORE.REN_ELEC_UTILISATION group by MONTH
),
-- Each record beside the power installed now (pumping records beside pumping capacity).
recs as (
  select r.TYPE, b.LABEL, r.RECORD_MW, r.RECORD_DAY, r.RECORD_AT, c.MW CAP_MW
  from CORE.REN_ELEC_RECORDS r join CORE.REN_BALANCE_ROWS b on b.TYPE = r.TYPE cross join p
  left join CORE.REN_CAPACITY_MONTHLY c on c.MONTH = p.MES and c.TECH = iff(r.TYPE = 'CONSUMO_BOMBAGEM', 'BOMBAGEM', r.TYPE)
  where r.TYPE in ('PRODUCAO_TOTAL', 'HIDRICA', 'EOLICA', 'SOLAR', 'BIOMASSA', 'GAS_NATURAL', 'CONSUMO_BOMBAGEM', 'INJECAO_BATERIAS', 'CONSUMO', 'SALDO_IMPORTADOR')
),
ann as (select year(MONTH) Y, sum(CONSUMO_GWH) G, count(*) N from CORE.REN_ELEC_MONTHLY group by 1),
-- Every day from 1 January 2010 to the portal's day, so a year's array keeps one slot a day even where REN has a gap.
spine as (select DAY from (select dateadd(day, row_number() over (order by seq4()) - 1, '2010-01-01'::date) DAY from table(generator(rowcount => 7000)))
          where DAY <= (select DIA_GAS from p)),
-- Mercado e interligações
pmon as (
  select m.MONTH, m.PT_AVG, m.ES_AVG, m.PT_VAZIO, m.PT_FORA_VAZIO, m.SPLIT_PCT, m.CAP_IMPORT_MW, m.CAP_EXPORT_MW,
    s.PT_WEIGHTED, s.HOURS_ZERO_OR_LESS, s.HOURS_NEGATIVE, s.HOURS_200_PLUS, s.PT_MIN, s.PT_MAX
  from CORE.REN_PRICE_MONTHLY m left join CORE.REN_PRICE_MONTHLY_STATS s on s.MONTH = m.MONTH
  where m.MONTH <= (select MES from p)
),
-- The variable part of the upward mFRR reserve (MPGGS art. 70): 2% of consumption + 10% of wind + 5% of solar, applied to
-- each quarter-hour as it happened (the forecasts REN uses are not public), for the last 31 days.
res as (
  select DAY, round(max(0.02 * CONSUMO + 0.10 * EOLICA + 0.05 * SOLAR)) MAX_MW, round(min(0.02 * CONSUMO + 0.10 * EOLICA + 0.05 * SOLAR)) MIN_MW,
    round(avg(0.02 * CONSUMO + 0.10 * EOLICA + 0.05 * SOLAR)) AVG_MW
  from CORE.REN_ELEC_QH_WIDE where DAY > dateadd(day, -31, (select DIA from p)) and DAY <= (select DIA from p) group by DAY
),
resq as (
  select IDX, HHMM, round(0.02 * CONSUMO) C, round(0.10 * EOLICA) E, round(0.05 * SOLAR) S from CORE.REN_ELEC_QH_WIDE where DAY = (select DIA from p)
)
select 'operacao' NAME, object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'operacao-eletrica'),
  'linhas', (select R from rows_),
  'dias', (select array_agg(object_construct_keep_null('d', DAY, 'l', L)) within group (order by DAY) from bd),
  'flex', (select array_agg(object_construct_keep_null('d', DAY, 't', T, 'consumo', C, 'hidrica', H, 'bombagem', B, 'solar', S, 'baterias_injecao', BI, 'baterias_carga', BC)) within group (order by DAY) from fx),
  'pontas', (select array_agg(object_construct_keep_null('d', DAY, 'real', REAL, 'hora', HORA, 'backtest', BT, 'prev', PREV, 'min', LO, 'max', HI)) within group (order by DAY) from pk),
  'modelo_ponta', (select object_construct_keep_null('modelo', MODEL, 'algoritmo', ALGORITHM, 'dias_treino', TRAIN_DAYS, 'treino_desde', TRAIN_FROM, 'treino_ate', TRAIN_TO,
      'mape_pct', MAPE_PCT, 'cobertura_pct', COVERAGE_PCT, 'variaveis', FEATURES) from ML.REN_MODELS where MODEL = 'REN_PEAK_FORECAST'),
  'meses', (select array_agg(object_construct_keep_null('m', MONTH, 'l', L)) within group (order by MONTH) from bm),
  'historico', (select array_agg(object_construct_keep_null('m', MONTH, 'hidrica', HIDRICA, 'eolica', EOLICA, 'solar', SOLAR, 'biomassa', BIOMASSA, 'gas', GAS,
      'carvao', CARVAO, 'outra', OUTRA, 'saldo', SALDO, 'consumo', CONSUMO, 'bombagem', BOMBAGEM, 'turbinagem_bombagem', TURB_BOMBAGEM,
      'baterias_injecao', BAT_INJ, 'baterias_carga', BAT_CARGA)) within group (order by MONTH) from hist),
  'evolucao', (select array_agg(object_construct_keep_null('m', MONTH, 'consumo', CONSUMO_GWH, 'var_mes', VAR_MES_PCT, 'var_mes_corrigida', VAR_MES_CTWD_PCT,
      'var_12m', VAR_12M_PCT, 'var_12m_corrigida', VAR_12M_CTWD_PCT)) within group (order by MONTH) from CORE.REN_ELEC_CONSUMO_MENSAL where MONTH <= (select MES from p)),
  'anual', (select array_agg(object_construct_keep_null('ano', Y, 'gwh', G, 'meses', N)) within group (order by Y) from ann),
  'sensibilidade', (select array_agg(object_construct_keep_null('ano', YEAR, 'gwh_por_grau_dia', GWH_PER_HDD, 'r2', R2_HDD, 'gwh_por_grau_dia_arrefecimento', GWH_PER_CDD, 'dias', DAYS)) within group (order by YEAR) from CORE.REN_ELEC_TEMP_SENSITIVITY),
  'dias_temperatura', (select array_agg(object_construct_keep_null('d', DAY, 'consumo', CONSUMO_GWH, 't', TMEAN)) within group (order by DAY) from CORE.REN_ELEC_TEMP_DAYS),
  'perfil', (select array_agg(object_construct_keep_null('ano', YEAR, 'hora', HORA, 'consumo', CONSUMO_MW, 'solar', SOLAR_MW)) within group (order by YEAR, HORA) from CORE.REN_ELEC_PROFILE_HOURLY),
  'potencia', (select array_agg(object_construct_keep_null('m', MONTH, 'hidrica', HIDRICA, 'eolica', EOLICA, 'solar', SOLAR, 'biomassa', BIOMASSA, 'gas', GAS,
      'carvao', CARVAO, 'outra', OUTRA, 'bombagem', BOMBAGEM, 'total', TOTAL)) within group (order by MONTH) from cap),
  'utilizacao', (select array_agg(object_construct_keep_null('m', MONTH, 'eolica', EOLICA, 'solar', SOLAR, 'hidrica', HIDRICA, 'gas', GAS, 'biomassa', BIOMASSA, 'carvao', CARVAO)) within group (order by MONTH) from util),
  'recordes', (select array_agg(object_construct_keep_null('tipo', TYPE, 'rotulo', LABEL, 'mw', RECORD_MW, 'dia', RECORD_DAY, 'hora', RECORD_AT, 'potencia_mw', CAP_MW)) within group (order by RECORD_MW desc) from recs),
  -- The market checks are shown on Mercado e interligações.
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'fonte', SOURCE))
      from CORE.REN_ELEC_CHECKS where not (CHECK_NAME ilike any ('%preço%', '%separação%', '%saldo importador de 2025%')))
) DOC
union all
select 'mercado', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'mercado-eletrico'),
  'precos', (select array_agg(object_construct_keep_null('m', MONTH, 'pt', PT_AVG, 'es', ES_AVG, 'vazio', PT_VAZIO, 'fora_vazio', PT_FORA_VAZIO, 'ponderado', PT_WEIGHTED,
      'horas_nulo', HOURS_ZERO_OR_LESS, 'horas_negativo', HOURS_NEGATIVE, 'horas_200', HOURS_200_PLUS, 'minimo', PT_MIN, 'maximo', PT_MAX,
      'separacao', SPLIT_PCT, 'cap_importacao', CAP_IMPORT_MW, 'cap_exportacao', CAP_EXPORT_MW)) within group (order by MONTH) from pmon),
  'perfil_precos', (select array_agg(object_construct_keep_null('ano', YEAR, 'hora', HORA, 'pt', PT_AVG, 'pct_nulo', PCT_ZERO_OR_LESS)) within group (order by YEAR, HORA) from CORE.REN_PRICE_HOURLY_PROFILE),
  'precos_drivers', (select array_agg(object_construct_keep_null('d', DAY, 'pt', PT_AVG, 'renovavel_pct', RENOVAVEL_PCT, 'gas', GAS_EUR_MWH)) within group (order by DAY) from CORE.REN_PRICE_DRIVERS_DAILY where DAY <= (select DIA from p)),
  'perfil_trocas', (select array_agg(object_construct_keep_null('ano', YEAR, 'hora', HORA, 'importacao', IMPORT_MW, 'exportacao', EXPORT_MW, 'pct_exportador', PCT_EXPORTING)) within group (order by YEAR, HORA) from CORE.REN_EXCHANGE_HOURLY_PROFILE),
  'trocas', (select array_agg(object_construct_keep_null('d', DAY, 'importacao', IMPORT_GWH, 'exportacao', EXPORT_GWH, 'pct_exportador', PCT_QH_EXPORTING, 'separacao', SPLIT_PCT)) within group (order by DAY)
      from CORE.REN_EXCHANGE_DAILY where DAY > dateadd(day, -365, (select DIA from p)) and DAY <= (select DIA from p)),
  'linhas', (select array_agg(object_construct_keep_null('linha', LINHA, 'kv', KV, 'zona', ZONA, 'em_servico', EM_SERVICO, 'url', URL)) from CORE.REN_INTERCONNECTION_LINES),
  'factos_publicados', (select array_agg(object_construct_keep_null('nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL)) from CORE.REN_INTERCONNECTION_FACTS),
  'regulacao', (select array_agg(object_construct_keep_null('produto', PRODUTO, 'ano', YEAR, 'subir_gwh', SUBIR_GWH, 'descer_gwh', DESCER_GWH, 'preco_subir', PRECO_SUBIR, 'preco_descer', PRECO_DESCER,
      'ativacoes_pt_subir_gwh', ATIVACOES_PT_SUBIR_GWH, 'ativacoes_pt_descer_gwh', ATIVACOES_PT_DESCER_GWH, 'interligacao_subir_gwh', INTERLIGACAO_SUBIR_GWH,
      'interligacao_descer_gwh', INTERLIGACAO_DESCER_GWH, 'url', URL)) from CORE.REN_SYSTEM_SERVICES_BALANCING),
  'servicos_factos', (select array_agg(object_construct_keep_null('nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL)) from CORE.REN_SYSTEM_SERVICES_FACTS),
  'plataformas', (select array_agg(object_construct_keep_null('plataforma', PLATAFORMA, 'produto', PRODUTO, 'ligada_em', LIGADA_EM, 'terminada_em', TERMINADA_EM, 'estado', ESTADO, 'url', URL)) within group (order by LIGADA_EM nulls last) from CORE.REN_BALANCING_PLATFORMS),
  'reserva_mfrr', (select array_agg(object_construct_keep_null('d', DAY, 'max', MAX_MW, 'min', MIN_MW, 'media', AVG_MW)) within group (order by DAY) from res),
  'reserva_mfrr_dia', (select array_agg(object_construct_keep_null('t', HHMM, 'consumo', C, 'eolica', E, 'solar', S)) within group (order by IDX) from resq),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_RNT_SOURCES where ID in ('CI25', 'EM25', 'EM24', 'MPGGS', 'INAUG', 'RI25')),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'fonte', SOURCE)) from CORE.REN_ELEC_CHECKS where CHECK_NAME ilike any ('%preço%', '%separação%', '%saldo importador de 2025%'))
)
union all
select 'rede', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'rede-transporte'),
  'inventario', (select array_agg(object_construct_keep_null('ano', YEAR, 'km', KM_TOTAL, 'km_400', KM_400, 'km_220', KM_220, 'km_150', KM_150, 'mva', MVA, 'subestacoes', SUBESTACOES, 'postos', POSTOS, 'url', URL)) within group (order by YEAR) from CORE.REN_RNT_INVENTORY),
  'subestacoes', (select array_agg(object_construct_keep_null('nome', NOME, 'sigla', SIGLA, 'ano', ANO_ENTRADA, 'concelho', CONCELHO, 'tensoes', TENSOES, 'tipo', TIPO,
      'paineis', PAINEIS_400 + PAINEIS_220 + PAINEIS_150 + PAINEIS_60, 'transformacao_mva', TRANSFORMACAO_MVA, 'autotransformacao_mva', AUTOTRANSFORMACAO_MVA,
      'condensadores_mvar', CONDENSADORES_MVAR, 'reatancias_mvar', REATANCIAS_MVAR)) within group (order by NOME) from CORE.REN_RNT_SUBSTATIONS),
  'linhas', (select array_agg(object_construct_keep_null('inicial', INICIAL, 'final', FINAL, 'condutor', CONDUTOR, 'km', KM, 'kv', KV, 'mva_inverno', MVA_INVERNO, 'mva_verao', MVA_VERAO)) within group (order by KV desc, KM desc) from CORE.REN_RNT_LINES),
  'qualidade', (select array_agg(object_construct_keep_null('ano', YEAR, 'enf_mwh', ENF_MWH, 'tie_min', TIE_MIN, 'saifi', SAIFI, 'saidi_min', SAIDI_MIN, 'sari_min', SARI_MIN, 'maifi', MAIFI, 'tcd_pct', TCD_PCT, 'url', URL)) within group (order by YEAR) from CORE.REN_RNT_QOS),
  'qualidade_causas', (select array_agg(object_construct_keep_null('ano', YEAR, 'indicador', INDICADOR, 'proprias', PROPRIAS, 'excecionais', EXCECIONAIS)) within group (order by INDICADOR, YEAR) from CORE.REN_RNT_QOS_SPLIT),
  'qualidade_factos', (select array_agg(object_construct_keep_null('nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL)) from CORE.REN_RNT_QOS_FACTS),
  'disponibilidade', (select array_agg(object_construct_keep_null('ano', YEAR, 'linhas', LINHAS_PCT, 'transformadores', TRANSFORMADORES_PCT, 'combinada', COMBINADA_PCT)) within group (order by YEAR) from CORE.REN_RNT_AVAILABILITY),
  'incidentes', (select array_agg(object_construct_keep_null('ano', YEAR, 'total', TOTAL, 'origem_mat', ORIGEM_MAT, 'origem_at', ORIGEM_AT_RNT, 'externas', REDES_EXTERNAS, 'defeitos_100km', DEFEITOS_100KM, 'url', URL)) within group (order by YEAR) from CORE.REN_RNT_INCIDENTS),
  'causas', (select array_agg(object_construct_keep_null('ano', YEAR, 'causa', CAUSA, 'pct', PCT, 'n', N, 'citacao', QUOTE, 'url', URL)) within group (order by YEAR) from CORE.REN_RNT_INCIDENT_CAUSES),
  'apagao', (select array_agg(object_construct_keep_null('t', to_varchar(AT_LISBOA, 'YYYY-MM-DD"T"HH24:MI'), 'fonte', FONTE, 'evento', EVENTO, 'url', URL)) within group (order by AT_LISBOA) from CORE.REN_RNT_BLACKOUT),
  'apagao_factos', (select array_agg(object_construct_keep_null('nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL)) from CORE.REN_RNT_BLACKOUT_FACTS),
  'capacidade_atribuivel', (select array_agg(object_construct_keep_null('ordem', ORD, 'descricao', DESCRICAO, 'mva', MVA, 'horizonte', HORIZONTE)) within group (order by ORD) from CORE.REN_RNT_CAPACITY_ATTRIBUTABLE),
  'capacidade_comprometida', (select array_agg(object_construct_keep_null('instalacao', INSTALACAO, 'mva', ATRIBUIDA_MVA, 'upp_upac_mva', UPP_UPAC_MVA, 'nota', NOTA)) within group (order by ATRIBUIDA_MVA desc) from CORE.REN_RNT_CAPACITY_COMMITTED),
  'leiloes', (select array_agg(object_construct_keep_null('procedimento', PROCEDIMENTO, 'lote', LOTE, 'mva', MVA, 'url', URL)) from CORE.REN_RNT_AUCTION_LOTS),
  'leiloes_factos', (select array_agg(object_construct_keep_null('nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL)) from CORE.REN_RNT_AUCTION_FACTS),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_RNT_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_RNT_DISCREPANCIES),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS)) from CORE.REN_RNT_CHECKS)
)
union all
-- Gás · Gestão do sistema de gás: the daily series stop at the portal's day, the monthly ones at the last month REN closed.
select 'gas', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'sistema-gas'),
  'dias', (select array_agg(object_construct_keep_null('d', DAY, 'consumo', CONSUMO_GWH, 'eletrico', MERCADO_ELETRICO_GWH, 'convencional', MERCADO_CONVENCIONAL_GWH,
      'e_sines', RNTG_ENTRADA_TGNL_GWH, 'e_espanha', RNTG_ENTRADA_INTERLIGACOES_GWH, 'e_carrico', RNTG_ENTRADA_ARMAZENAMENTO_GWH,
      's_grms', RNTG_SAIDA_GRMS_GWH, 's_espanha', RNTG_SAIDA_INTERLIGACOES_GWH, 's_carrico', RNTG_SAIDA_ARMAZENAMENTO_GWH, 'existencias', RNTG_EXISTENCIAS_GWH,
      'ponta_mw', PEAK_MW, 'ponta_hora', PEAK_HORA, 'acumulado_mes', MTD_GWH, 'equivalente', EQ_CONSUMO_GWH)) within group (order by DAY)
      from CORE.REN_GAS_BALANCE_DAILY where DAY > dateadd(day, -45, (select DIA_GAS from p)) and DAY <= (select DIA_GAS from p)),
  'acumulado_mes', (select array_agg(object_construct_keep_null('d', DAY, 'gwh', MTD_GWH, 'ano_anterior', MTD_PREV_GWH)) within group (order by DAY)
      from CORE.REN_GAS_MTD where DAY > dateadd(day, -45, (select DIA_GAS from p)) and DAY <= (select DIA_GAS from p)),
  'horas', (select array_agg(object_construct_keep_null('d', DAY, 't', T, 'total', TOT, 'eletrico', EL, 'distribuicao', DI, 'ap', AP, 'uag', UA)) within group (order by DAY)
      from (select DAY, array_agg(HORA) within group (order by I) T, array_agg(TOTAL_MW) within group (order by I) TOT, array_agg(ELETRICO_MW) within group (order by I) EL,
              array_agg(DISTRIBUICAO_MW) within group (order by I) DI, array_agg(AP_MW) within group (order by I) AP, array_agg(UAG_MW) within group (order by I) UA
            from CORE.REN_GAS_HOURLY where DAY > dateadd(day, -45, (select DIA_GAS from p)) and DAY <= (select DIA_GAS from p) group by DAY)),
  'meses', (select array_agg(object_construct_keep_null('m', MONTH, 'consumo', CONSUMO_GWH, 'eletrico', ELETRICO_GWH, 'convencional', CONVENCIONAL_GWH,
      'distribuicao', DISTRIBUICAO_GWH, 'ap', AP_GWH, 'uag', UAG_GWH, 'e_sines', ENTRADA_TGNL_GWH, 'e_espanha', ENTRADA_INTERLIGACOES_GWH,
      'e_carrico', ENTRADA_ARMAZENAMENTO_GWH, 's_grms', SAIDA_GRMS_GWH, 's_espanha', SAIDA_INTERLIGACOES_GWH, 's_carrico', SAIDA_ARMAZENAMENTO_GWH,
      'ponta_mw', PEAK_MW, 'ponta_dia', PEAK_DAY)) within group (order by MONTH) from CORE.REN_GAS_MONTHLY where MONTH <= (select MES from p)),
  'origem', (select array_agg(object_construct_keep_null('m', MONTH, 'origem', ORIGEM, 'pct', PCT, 'gwh', GWH)) within group (order by MONTH, PCT desc)
      from CORE.REN_GAS_ORIGIN_MONTHLY where MONTH <= (select MES from p)),
  -- REN's own monthly tables for the month shown: transmission balance (3189) and consumption with year to date (2642).
  'quadro_mensal', (select array_agg(object_construct_keep_null('modelo', MODEL_ID, 'linha', LINE, 'grupo', GRUPO, 'rotulo', LABEL, 'v1', V1, 'v2', V2, 'v3', V3, 'v4', V4, 'v5', V5, 'v6', V6))
      within group (order by MODEL_ID, LINE) from CORE.REN_GAS_PUBLISHED_MONTHLY where MONTH = (select MES from p) and MODEL_ID in (2642, 3189) and LABEL <> ''),
  'anual', (select array_agg(object_construct_keep_null('ano', YEAR, 'meses', MONTHS, 'consumo', CONSUMO_GWH, 'eletrico', ELETRICO_GWH, 'convencional', CONVENCIONAL_GWH,
      'distribuicao', DISTRIBUICAO_GWH, 'ap', AP_GWH, 'uag', UAG_GWH)) within group (order by YEAR) from CORE.REN_GAS_YEARLY),
  'variacoes', (select array_agg(object_construct_keep_null('m', MONTH, 'consumo', CONSUMO_GWH, 'var_mes', VAR_MES_PCT, 'var_ano', VAR_ANO_PCT, 'var_12m', VAR_12M_PCT,
      'conv_var_12m', CONV_VAR_12M_PCT, 'elet_var_12m', ELET_VAR_12M_PCT)) within group (order by MONTH) from CORE.REN_GAS_VARIATIONS where MONTH <= (select MES from p)),
  'pontas_anuais', (select array_agg(object_construct_keep_null('ano', YEAR, 'dia_maximo_gwh', DIA_MAXIMO_GWH, 'dia_maximo', DIA_MAXIMO, 'ponta_mw', PONTA_MW, 'ponta_dia', PONTA_DIA,
      'ponta_hora', PONTA_HORA)) within group (order by YEAR) from CORE.REN_GAS_YEAR_PEAKS),
  'recordes', (select array_agg(object_construct_keep_null('tipo', KIND, 'unidade', UNIT, 'valor', VALUE, 'quando', DAYS, 'desde', SINCE)) from CORE.REN_GAS_RECORDS),
  'perfil', (select array_agg(object_construct_keep_null('ano', YEAR, 'hora', HORA, 'ordem', ORD, 'total', TOTAL_MW, 'eletrico', ELETRICO_MW, 'distribuicao', DISTRIBUICAO_MW, 'ap', AP_MW))
      within group (order by YEAR, ORD) from CORE.REN_GAS_PROFILE_HOURLY where DAYS >= 300 or YEAR = (select ANO from p)),
  'sensibilidade', (select array_agg(object_construct_keep_null('ano', YEAR, 'gwh_por_grau_dia', GWH_PER_HDD, 'gwh_a_16', GWH_AT_16C, 'r2', R2, 'dias', DAYS)) within group (order by YEAR) from CORE.REN_GAS_TEMP_SENSITIVITY),
  'dias_temperatura', (select array_agg(object_construct_keep_null('d', DAY, 'convencional', CONVENCIONAL_GWH, 't', TMEAN)) within group (order by DAY) from CORE.REN_GAS_TEMP_DAYS where DAY <= (select DIA_GAS from p)),
  -- The conventional segment: what happened, what the model would have said (backtest) and the next 14 days.
  'previsao', (select array_agg(object_construct_keep_null('d', DAY, 'real', REAL, 'backtest', BT, 'prev', PREV, 'min', LO, 'max', HI)) within group (order by DAY)
      from (select d.DAY, g.MERCADO_CONVENCIONAL_GWH REAL, b.FORECAST BT, f.FORECAST PREV, f.LOWER_BOUND LO, f.UPPER_BOUND HI
            from (select DAY from CORE.REN_GAS_DAILY where DAY > dateadd(day, -45, (select DIA_GAS from p)) and DAY <= (select DIA_GAS from p) union select DAY from ML.REN_GAS_FC) d
            left join CORE.REN_GAS_DAILY g on g.DAY = d.DAY and g.DAY <= (select DIA_GAS from p)
            left join ML.REN_GAS_BT b on b.DAY = d.DAY
            left join ML.REN_GAS_FC f on f.DAY = d.DAY)),
  'modelo', (select object_construct_keep_null('modelo', MODEL, 'algoritmo', ALGORITHM, 'dias_treino', TRAIN_DAYS, 'treino_desde', TRAIN_FROM, 'treino_ate', TRAIN_TO,
      'mape_pct', MAPE_PCT, 'cobertura_pct', COVERAGE_PCT, 'variaveis', FEATURES) from ML.REN_MODELS where MODEL = 'REN_GAS_FORECAST'),
  'mercado_mensal', (select array_agg(object_construct_keep_null('m', MONTH, 'pt', PT_EUR_MWH, 'es', ES_EUR_MWH, 'eletricidade', ELEC_PT_EUR_MWH,
      'cap_importacao_gwh', CAP_IMPORTACAO_GWH, 'cap_exportacao_gwh', CAP_EXPORTACAO_GWH, 'diario_mwh', DIARIO_MWH, 'intradiario_mwh', INTRADIARIO_MWH,
      'fim_de_semana_mwh', FIM_DE_SEMANA_MWH, 'total_mwh', TOTAL_MWH, 'dias_negociacao_diaria', DIAS_COM_NEGOCIACAO_DIARIA)) within group (order by MONTH)
      from CORE.REN_GAS_MARKET_MONTHLY where MONTH <= (select MES from p)),
  'mercado_diario', (select array_agg(object_construct_keep_null('d', DAY, 'pt', PT_EUR_MWH, 'es', ES_EUR_MWH, 'diario_mwh', DA_MWH, 'intradiario', WD_REF_EUR_MWH, 'intradiario_mwh', WD_MWH,
      'desequilibrio_compra', IMB_COMPRA, 'desequilibrio_venda', IMB_VENDA, 'eletricidade', ELEC_PT_EUR_MWH)) within group (order by DAY)
      from CORE.REN_GAS_MARKET_DAILY where DAY > dateadd(day, -365, (select DIA_GAS from p)) and DAY <= (select DIA_PRECOS from p)),
  'capacidades', (select array_agg(object_construct_keep_null('ponto', POINT_LABEL, 'sentido', DIRECTION, 'gwh_d', GWH_D, 'desde', VALID_FROM)) from CORE.REN_GAS_CAPACITY),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_GAS_PUBLISHED_FACTS where PAGINA = 'sistema-gas'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_GAS_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_GAS_DISCREPANCIES where PAGINA like 'sistema-gas/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA, 'mes', MES, 'dia', DIA))
      from CORE.REN_GAS_CHECKS where AREA = 'sistema-gas')
)
union all
-- Gás · Terminal de GNL de Sines: REN's monthly table since 2010, the last year day by day, and the stock of every year.
select 'gnl', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'terminal-gnl'),
  'meses', (select array_agg(object_construct_keep_null('m', MONTH, 'navios', NAVIOS, 'descarga', DESCARGA_GWH, 'recargas', RECARGAS, 'recarga', RECARGA_GWH,
      'emissao', EMISSAO_GWH, 'cisternas', CISTERNAS, 'cisternas_gwh', CISTERNAS_GWH, 'existencias', EXISTENCIAS_GWH, 'pct', EXISTENCIAS_PCT)) within group (order by MONTH)
      from CORE.REN_GNL_MONTHLY where MONTH <= (select MES from p)),
  'anual', (select array_agg(object_construct_keep_null('ano', YEAR, 'meses', MONTHS, 'navios', NAVIOS, 'descarga', DESCARGA_GWH, 'recargas', RECARGAS, 'emissao', EMISSAO_GWH,
      'cisternas', CISTERNAS, 'cisternas_gwh', CISTERNAS_GWH, 'gwh_por_navio', GWH_POR_NAVIO, 'mwh_por_cisterna', MWH_POR_CISTERNA)) within group (order by YEAR)
      from CORE.REN_GNL_YEARLY where YEAR <= (select ANO from p)),
  'origem', (select array_agg(object_construct_keep_null('ano', Y, 'origem', ORIGEM, 'gwh', G)) within group (order by Y, G desc)
      from (select year(MONTH) Y, ORIGEM, sum(GWH) G from CORE.REN_GNL_ORIGIN_MONTHLY where MONTH <= (select MES from p) group by 1, 2)),
  'dias', (select array_agg(object_construct_keep_null('d', DAY, 'existencias', EXISTENCIAS_GWH, 'emissao', EMISSAO_GWH, 'descarga', DESCARGA_GWH, 'cisternas', CISTERNAS_GWH,
      'entsog', round(ENTSOG_GWH, 1))) within group (order by DAY)
      from CORE.REN_GNL_DAILY where DAY > dateadd(day, -365, (select DIA_GAS from p)) and DAY <= (select DIA_GAS from p)),
  -- Each year's stock, one value a day from 1 January (GWh), for the range of the years since 2014 beside this one.
  'existencias_anos', (select array_agg(object_construct_keep_null('ano', Y, 'gwh', V)) within group (order by Y)
      from (select year(s.DAY) Y, array_agg(iff(g.EXISTENCIAS_GWH is null, parse_json('null'), to_variant(g.EXISTENCIAS_GWH))) within group (order by s.DAY) V
            from spine s left join CORE.REN_GNL_DAILY g on g.DAY = s.DAY group by 1)),
  'tempos', (select array_agg(object_construct_keep_null('ano', YEAR, 'indicador', INDICADOR, 'tempo', HHMMSS)) within group (order by INDICADOR, YEAR) from CORE.REN_GNL_TIMES),
  'infraestrutura', (select array_agg(object_construct_keep_null('ano', YEAR, 'tanques', TANQUES, 'gnl_m3', GNL_M3, 'regas_m3n_h', REGAS_M3N_H, 'navio_max_m3', NAVIO_MAX_M3,
      'cisternas_m3n_h', CISTERNAS_M3N_H)) within group (order by YEAR) from CORE.REN_GAS_NETWORK_YEARLY),
  'capacidades', (select array_agg(object_construct_keep_null('ponto', POINT_LABEL, 'sentido', DIRECTION, 'gwh_d', GWH_D, 'desde', VALID_FROM)) from CORE.REN_GAS_CAPACITY where POINT_LABEL = 'Sines'),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_GAS_PUBLISHED_FACTS where PAGINA in ('terminal-gnl', 'sistema-gas') and (PAGINA = 'terminal-gnl' or ID in ('SINES_RECECAO', 'SINES_REGASEIFICACAO'))),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_GAS_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_GAS_DISCREPANCIES where PAGINA like 'terminal-gnl/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA, 'mes', MES, 'dia', DIA))
      from CORE.REN_GAS_CHECKS where AREA = 'terminal-gnl')
)
union all
-- Gás · Armazenamento subterrâneo do Carriço
select 'armazenamento', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'armazenamento'),
  'meses', (select array_agg(object_construct_keep_null('m', MONTH, 'injecao', INJECAO_GWH, 'extracao', EXTRACAO_GWH, 'existencias', EXISTENCIAS_GWH, 'pct', EXISTENCIAS_PCT)) within group (order by MONTH)
      from CORE.REN_ARM_MONTHLY where MONTH <= (select MES from p)),
  'anual', (select array_agg(object_construct_keep_null('ano', YEAR, 'meses', MONTHS, 'injecao', INJECAO_GWH, 'extracao', EXTRACAO_GWH, 'existencias_fim', EXISTENCIAS_FIM_GWH)) within group (order by YEAR)
      from CORE.REN_ARM_YEARLY where YEAR <= (select ANO from p)),
  'dias', (select array_agg(object_construct_keep_null('d', DAY, 'injecao', INJECAO_GWH, 'extracao', EXTRACAO_GWH, 'existencias', EXISTENCIAS_GWH, 'pct', EXISTENCIAS_PCT)) within group (order by DAY)
      from CORE.REN_ARM_DAILY where DAY > dateadd(day, -365, (select DIA_GAS from p)) and DAY <= (select DIA_GAS from p)),
  'enchimento', (select array_agg(object_construct_keep_null('ano', Y, 'gwh', V)) within group (order by Y)
      from (select year(s.DAY) Y, array_agg(iff(a.EXISTENCIAS_GWH is null, parse_json('null'), to_variant(a.EXISTENCIAS_GWH))) within group (order by s.DAY) V
            from spine s left join CORE.REN_ARM_DAILY a on a.DAY = s.DAY group by 1)),
  'novembro', (select array_agg(object_construct_keep_null('ano', year(DAY), 'pct', EXISTENCIAS_PCT, 'gwh', EXISTENCIAS_GWH)) within group (order by DAY)
      from CORE.REN_ARM_DAILY where month(DAY) = 11 and day(DAY) = 1 and DAY <= (select DIA_GAS from p)),
  'referencia', (select array_agg(object_construct_keep_null('ano', Y, 'gwh', R)) within group (order by Y)
      from (select year(DAY) Y, median(REF_GWH) R from CORE.REN_ARM_DAILY where EXISTENCIAS_PCT > 5 and DAY <= (select DIA_GAS from p) group by 1)),
  'comercial', (select array_agg(object_construct_keep_null('ano', YEAR, 'existencia', EXISTENCIA_GWH, 'media_diaria', MEDIA_DIARIA_GWH, 'url', URL)) within group (order by YEAR) from CORE.REN_ARM_COMMERCIAL),
  'cavidades', (select array_agg(object_construct_keep_null('cavidade', CAVIDADE, 'gwh', GWH, 'url', URL)) within group (order by CAVIDADE) from CORE.REN_ARM_CAVITIES),
  'infraestrutura', (select array_agg(object_construct_keep_null('ano', YEAR, 'cavidades', CAVIDADES, 'mm3', ARM_MM3, 'extracao_mm3n_d', EXTRACAO_MM3N_D, 'injecao_mm3n_d', INJECAO_MM3N_D))
      within group (order by YEAR) from CORE.REN_GAS_NETWORK_YEARLY),
  'capacidades', (select array_agg(object_construct_keep_null('ponto', POINT_LABEL, 'sentido', DIRECTION, 'gwh_d', GWH_D, 'desde', VALID_FROM)) from CORE.REN_GAS_CAPACITY where POINT_LABEL = 'Carriço'),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_GAS_PUBLISHED_FACTS where PAGINA = 'armazenamento'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_GAS_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_GAS_DISCREPANCIES where PAGINA like 'armazenamento/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA, 'mes', MES, 'dia', DIA))
      from CORE.REN_GAS_CHECKS where AREA = 'armazenamento')
)
union all
-- Gás · Distribuição (REN Portgás): the 29 concelhos 2022-2025, the eleven operators, REN's five-year tables, continuity,
-- ERSE's rankings and the quarterly readings.
select 'distribuicao', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'distribuicao'),
  'concelhos', (select array_agg(object_construct_keep_null('concelho', CONCELHO, 'distrito', DISTRITO, 'ano', YEAR, 'pontos', PONTOS, 'mwh', MWH, 'km_bp', KM_BP,
      'investimento_keur', INVESTIMENTO_KEUR, 'web_pontos', WEB_PONTOS, 'web_mwh', WEB_MWH, 'web_km', WEB_KM, 'url', URL)) within group (order by CONCELHO, YEAR) from CORE.REN_DIST_CONCELHOS),
  'operadores', (select array_agg(object_construct_keep_null('ord', ORD, 'pontos', PONTOS, 'pontos_2024', PONTOS_2024, 'km', KM, 'km_2024', KM_2024, 'km_bp', KM_BP, 'km_mp', KM_MP))
      within group (order by PONTOS desc) from CORE.REN_DIST_OPERATORS),
  'indicadores', (select array_agg(object_construct_keep_null('chave', CHAVE, 'indicador', INDICADOR, 'ano', YEAR, 'valor', VALOR, 'unidade', UNIDADE, 'url', URL))
      within group (order by CHAVE, YEAR) from CORE.REN_DIST_KPIS),
  -- Interruptions per 1 000 clients and minutes per client add up across the types of interruption; minutes per
  -- interruption do not (each type is its own average), so only the total of the first two is exported.
  'continuidade', (select array_agg(object_construct_keep_null('ord', ORD, 'ano', YEAR, 'indicador', INDICADOR,
      'valor', NAO_CONTROLAVEL_ACIDENTAL + NAO_CONTROLAVEL_PREVISTA + CONTROLAVEL_ACIDENTAL + CONTROLAVEL_PREVISTA_RENOVACAO + CONTROLAVEL_PREVISTA_OUTRAS))
      within group (order by INDICADOR, ORD, YEAR) from CORE.REN_DIST_CONTINUITY where INDICADOR in ('INTERRUPCOES_POR_1000_CLIENTES', 'MINUTOS_POR_CLIENTE')),
  'ranking', (select array_agg(object_construct_keep_null('ord', ORD, 'indicador', INDICADOR, 'pct', PCT, 'padrao', PADRAO, 'cumpre', CUMPRE, 'url', URL)) within group (order by INDICADOR, PCT desc) from CORE.REN_DIST_RANKING),
  'leituras', (select array_agg(object_construct_keep_null('indicador', INDICADOR, 'ano', YEAR, 'trimestre', QUARTER, 'n', N)) within group (order by INDICADOR, YEAR, QUARTER) from CORE.REN_DIST_READINGS),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_GAS_PUBLISHED_FACTS where PAGINA = 'distribuicao'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_GAS_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_GAS_DISCREPANCIES where PAGINA like 'distribuicao/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA, 'mes', MES, 'dia', DIA))
      from CORE.REN_GAS_CHECKS where AREA = 'distribuicao')
)
union all
-- Gás · Gases renováveis: the dated milestones, the PDIRD's projected injection per concelho, ERSE's 2025 gas quality with
-- the regulatory limits, and ENTSOG's daily higher heating value at the entry points over the last 365 days.
select 'gases-renovaveis', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'gases-renovaveis'),
  'marcos', (select array_agg(object_construct_keep_null('dia', DIA, 'precisao', PRECISAO, 'tema', TEMA, 'marco', MARCO, 'url', URL)) within group (order by DIA) from CORE.REN_GAS_RENEWABLE_MILESTONES),
  'renovavel_concelhos', (select array_agg(object_construct_keep_null('concelho', CONCELHO, 'injecao_mwh', INJECAO_MWH, 'consumo_mwh', CONSUMO_MWH, 'substituicao_pct', SUBSTITUICAO_PCT, 'url', URL))
      within group (order by INJECAO_MWH desc) from CORE.REN_DIST_RENOVAVEL_CONCELHOS),
  'qualidade', (select array_agg(object_construct_keep_null('ponto', PONTO, 'pcs_min', PCS_MIN, 'pcs_mediana', PCS_MEDIANA, 'pcs_max', PCS_MAX, 'wobbe_min', WOBBE_MIN, 'wobbe_max', WOBBE_MAX,
      'densidade_min', DENSIDADE_MIN, 'densidade_max', DENSIDADE_MAX, 'agua_max', AGUA_MAX_PPMV, 'h2s_max', H2S_MAX, 'enxofre_max', ENXOFRE_MAX)) within group (order by PCS_MEDIANA desc) from CORE.REN_GAS_QUALITY),
  'limites', (select array_agg(object_construct_keep_null('caracteristica', CARACTERISTICA, 'minimo', MINIMO, 'maximo', MAXIMO, 'unidade', UNIDADE)) from CORE.REN_GAS_QUALITY_LIMITS),
  'pcs_dias', (select array_agg(object_construct_keep_null('d', DAY, 'sines', round(PCS_SINES, 3), 'espanha', round(PCS_VIP_ENTRADA, 3), 'carrico', round(PCS_CARRICO, 3))) within group (order by DAY)
      from CORE.REN_GAS_ENTSOG_DAILY where DAY > dateadd(day, -365, (select DIA_GAS from p)) and DAY <= (select DIA_GAS from p)),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_GAS_PUBLISHED_FACTS where PAGINA in ('gases-renovaveis')),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_GAS_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_GAS_DISCREPANCIES where PAGINA like 'gases-renovaveis/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA, 'mes', MES, 'dia', DIA))
      from CORE.REN_GAS_CHECKS where AREA = 'gases-renovaveis')
)
union all
-- Ativos e território · Investimento e projetos: investment and transfers by segment, the two network plans (proposals),
-- their milestones, and the environmental impact assessments with a REN company as proponent (APA, SIAIA).
select 'investimento', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'investimento'),
  'capex', (select array_agg(object_construct_keep_null('periodo', PERIODO, 'ord', ORD, 'segmento', SEGMENTO, 'capex', CAPEX, 'transferencias', TRANSFERENCIAS, 'url', URL))
      within group (order by ORD, SEGMENTO) from CORE.REN_INV_CAPEX),
  'pdirt_complementares', (select array_agg(object_construct_keep_null('codigo', CODIGO, 'projeto', PROJETO, 'indutor', INDUTOR, 'min', MEUR_MIN, 'max', MEUR_MAX, 'url', URL))
      within group (order by coalesce(MEUR_MAX, MEUR_MIN) desc) from CORE.REN_INV_PDIRT_COMPLEMENTARES),
  'marcos', (select array_agg(object_construct_keep_null('dia', DIA, 'precisao', PRECISAO, 'plano', PLANO, 'marco', MARCO, 'url', URL)) within group (order by DIA) from CORE.REN_INV_MILESTONES),
  'aia', (select array_agg(object_construct_keep_null('n', N_AIA, 'projeto', PROJETO, 'proponente', PROPONENTE, 'concelhos', CONCELHOS, 'tipo', TIPO, 'kv', KV,
      'cp_inicio', CP_INICIO, 'cp_fim', CP_FIM, 'decisao', DECISAO, 'data', DATA_DECISAO, 'url', URL)) within group (order by DATA_DECISAO desc nulls first, N_AIA desc) from CORE.REN_INV_AIA),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_ATIVOS_PUBLISHED_FACTS where PAGINA = 'investimento'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_ATIVOS_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_ATIVOS_DISCREPANCIES where PAGINA like 'investimento/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA))
      from CORE.REN_ATIVOS_CHECKS where AREA = 'investimento')
)
union all
-- Ativos e território · Gestão de ativos: the RNT's transformers and substations by age, the equipment failure rates, ERSE's
-- quarterly unavailability, the PDIRG's end-of-life programmes (a proposal) and the vegetation in the servitude strips.
select 'ativos', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'ativos'),
  'transformadores', (select array_agg(object_construct_keep_null('sigla', SIGLA, 'subestacao', SUBESTACAO, 'unidade', UNIDADE, 'tensoes', TENSOES_KV, 'mva', MVA,
      'servico', ANO_SERVICO, 'fabrico', ANO_FABRICO, 'url', URL)) within group (order by ORD) from CORE.REN_ATV_TRANSFORMADORES),
  'subestacoes', (select array_agg(object_construct_keep_null('sigla', SIGLA, 'nome', NOME, 'ano', ANO_ENTRADA)) within group (order by ANO_ENTRADA, NOME)
      from CORE.REN_RNT_SUBSTATIONS where TIPO = 'Subestação'),
  'fiabilidade', (select array_agg(object_construct_keep_null('ord', ORD, 'equipamento', EQUIPAMENTO, 'indicador', INDICADOR, 'unidade', UNIDADE, 'v2025', V2025, 'v2024', V2024,
      'variacao', VARIACAO_PCT, 'url', URL)) within group (order by ORD) from CORE.REN_ATV_FIABILIDADE),
  'trimestres', (select array_agg(object_construct_keep_null('t', TRIMESTRE, 'circuitos', CIRCUITOS, 'horas_circuitos', HORAS_CIRCUITOS, 'tdcl', TDCL_PCT,
      'transformadores', TRANSFORMADORES, 'horas_transformadores', HORAS_TRANSFORMADORES, 'tdtp', TDTP_PCT, 'url', URL)) within group (order by TRIMESTRE) from CORE.REN_ATV_INDISPONIBILIDADE),
  'programas', (select array_agg(object_construct_keep_null('programa', PROGRAMA, 'classe', CLASSE, 'instalacao', INSTALACAO, 'criterio', CRITERIO, 'keur_ano', KEUR_ANO,
      'estado', ESTADO, 'url', URL)) within group (order by ORD) from CORE.REN_ATV_PROGRAMAS_FIM_VIDA),
  'intervencoes', (select array_agg(object_construct_keep_null('quadro', QUADRO, 'intervencao', INTERVENCAO, 'instalacao', INSTALACAO, 'estado', ESTADO_DO_ATIVO,
      'capex', CAPEX_MEUR, 'url', URL)) within group (order by CAPEX_MEUR desc, QUADRO) from CORE.REN_ATV_INTERVENCOES),
  'especies', (select array_agg(object_construct_keep_null('ano', ANO, 'ord', ORD, 'especie', ESPECIE, 'pct', PCT, 'citacao', QUOTE, 'url', URL)) within group (order by ANO, ORD)
      from CORE.REN_ATV_ARBORIZACAO_ESPECIES),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_ATIVOS_PUBLISHED_FACTS where PAGINA = 'ativos' or ID in ('CAPEX_REMOD_SUB', 'CAPEX_REMOD_LINHAS')),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_ATIVOS_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_ATIVOS_DISCREPANCIES where PAGINA like 'ativos/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA))
      from CORE.REN_ATIVOS_CHECKS where AREA = 'ativos')
)
union all
-- Ativos e território · Território e resiliência: REN's figures for classified areas, storks and storm Kristin, beside our
-- calculations on open data (OpenStreetMap, DGT, ICNF, Open-Meteo): km of network in classified and burnt areas, the
-- minimum fuel strips, and the gusts and heat at the substations.
select 'territorio', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'territorio'),
  'km_classificadas', (select array_agg(object_construct_keep_null('rede', REDE, 'classe', CLASSE, 'km', KM)) from CORE.REN_TER_KM_CLASSIFICADAS),
  'km_por_area', (select array_agg(object_construct_keep_null('classe', CLASSE, 'area', AREA, 'km_linhas', KM_LINHAS, 'km_gasodutos', KM_GASODUTOS))
      within group (order by KM_LINHAS + KM_GASODUTOS desc) from (select * from CORE.REN_TER_KM_POR_AREA order by KM_LINHAS + KM_GASODUTOS desc limit 12)),
  'ardidas', (select array_agg(object_construct_keep_null('ano', ANO, 'areas', AREAS_ARDIDAS, 'ha', HA_ICNF, 'km_linhas', KM_LINHAS, 'km_gasodutos', KM_GASODUTOS)) within group (order by ANO)
      from CORE.REN_TER_ARDIDAS_ANO),
  'faixas', (select array_agg(object_construct_keep_null('rede', REDE, 'km', KM, 'largura_m', LARGURA_MINIMA_M, 'ha', HA_MINIMO)) from CORE.REN_TER_FAIXAS),
  'clima_anos', (select array_agg(object_construct_keep_null('ano', ANO, 'dias', DIAS, 'dias_rajada_100', DIAS_RAJADA_100, 'rajada_max', RAJADA_MAX, 'dia_rajada_max', DIA_RAJADA_MAX,
      'subestacao_rajada_max', SUBESTACAO_RAJADA_MAX, 'dias_40c', DIAS_40C, 'tmax_max', TMAX_MAX, 'dia_tmax', DIA_TMAX, 'subestacao_tmax', SUBESTACAO_TMAX)) within group (order by ANO)
      from CORE.REN_TER_CLIMA_ANO),
  'kristin', (select array_agg(object_construct_keep_null('nome', NAME, 'lat', LAT, 'lon', LON, 'r27', RAJADA_27, 'r28', RAJADA_28)) within group (order by RAJADA_28 desc)
      from CORE.REN_TER_KRISTIN_RAJADAS),
  'cegonhas', (select array_agg(object_construct_keep_null('ano', ANO, 'ninhos', NINHOS, 'taxa', TAXA_ACIDENTES_PCT, 'plataformas', PLATAFORMAS, 'dissuasores', DISSUASORES,
      'transferidos', NINHOS_TRANSFERIDOS, 'url', URL)) within group (order by ANO) from CORE.REN_TER_CEGONHAS),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_ATIVOS_PUBLISHED_FACTS where PAGINA = 'territorio' or ID in ('ATV_VEG_RESP', 'ATV_FLORESTA_PCT')),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_ATIVOS_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_ATIVOS_DISCREPANCIES where PAGINA like 'territorio/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA))
      from CORE.REN_ATIVOS_CHECKS where AREA = 'territorio')
)
union all
-- Empresa · Finanças: the group's results, regulated asset base and debt, from the Relatórios Integrados (2025 restates
-- 2023 and 2024) and the 9M26 results report and press release.
select 'financas', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'financas'),
  'anos', (select array_agg(object_construct_keep_null('ano', ANO, 'ebitda', EBITDA, 'resultado_liquido', RESULTADO_LIQUIDO, 'resultado_recorrente', RESULTADO_RECORRENTE,
      'resultado_financeiro', RESULTADO_FINANCEIRO, 'rab_medio', RAB_MEDIO, 'divida_liquida', DIVIDA_LIQUIDA, 'custo_divida', CUSTO_DIVIDA_PCT, 'url', URL)) within group (order by ANO)
      from CORE.REN_FIN_ANOS),
  'nove_meses', (select array_agg(object_construct_keep_null('periodo', PERIODO, 'ebitda', EBITDA, 'resultado_liquido', RESULTADO_LIQUIDO, 'resultado_financeiro', RESULTADO_FINANCEIRO,
      'rab_medio', RAB_MEDIO, 'divida_liquida', DIVIDA_LIQUIDA, 'custo_divida', CUSTO_DIVIDA_PCT, 'url', URL)) within group (order by ORD) from CORE.REN_FIN_NOVE_MESES),
  'ponte_resultado', (select array_agg(object_construct_keep_null('ord', ORD, 'parcela', PARCELA, 'meur', MEUR, 'tipo', TIPO, 'url', URL)) within group (order by ORD)
      from CORE.REN_FIN_PONTE_RESULTADO),
  'negocios', (select array_agg(object_construct_keep_null('negocio', NEGOCIO, 'ebitda_9m25', EBITDA_9M25, 'ebitda_9m26', EBITDA_9M26, 'rab_9m25', RAB_9M25, 'rab_9m26', RAB_9M26,
      'ror_9m25', ROR_9M25, 'ror_9m26', ROR_9M26, 'url', URL)) within group (order by ORD) from CORE.REN_FIN_NEGOCIOS_9M),
  'domestico', (select array_agg(object_construct_keep_null('ord', ORD, 'rubrica', RUBRICA, 'nivel', NIVEL, 'v2025', V2025, 'v2024', V2024, 'url', URL)) within group (order by ORD)
      from CORE.REN_FIN_DOMESTICO),
  'ponte_divida', (select array_agg(object_construct_keep_null('ord', ORD, 'parcela', PARCELA, 'meur', MEUR, 'tipo', TIPO, 'url', URL)) within group (order by ORD)
      from CORE.REN_FIN_PONTE_DIVIDA),
  'maturidades', (select array_agg(object_construct_keep_null('ano', ANO, 'divida', DIVIDA, 'liquidez', LIQUIDEZ, 'url', URL)) within group (order by ORD) from CORE.REN_FIN_MATURIDADES),
  'custo_divida', (select array_agg(object_construct_keep_null('ano', ANO, 'pct', PCT, 'url', URL)) within group (order by ORD) from CORE.REN_FIN_CUSTO_DIVIDA),
  'notacoes', (select array_agg(object_construct_keep_null('agencia', AGENCIA, 'notacao', NOTACAO, 'perspetiva', PERSPETIVA, 'desde', DESDE, 'url', URL)) within group (order by ORD)
      from CORE.REN_FIN_NOTACOES),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_EMP_PUBLISHED_FACTS where PAGINA = 'financas'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_EMP_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_EMP_DISCREPANCIES where PAGINA like 'financas/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA))
      from CORE.REN_EMP_CHECKS where AREA = 'financas')
)
union all
-- Negócios · Internacional: Transemel (with Tensa), the 42,5% stake in Electrogas and the 7,5% stake in Hidroeléctrica de
-- Cahora Bassa, from the Relatórios Integrados and the 9M26 results report.
select 'internacional', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'internacional'),
  'aquisicoes', (select array_agg(object_construct_keep_null('dia', DIA, 'precisao', PRECISAO, 'empresa', EMPRESA, 'ativo', ATIVO, 'meur', MEUR, 'url', URL)) within group (order by DIA)
      from CORE.REN_INT_AQUISICOES),
  'ebitda', (select array_agg(object_construct_keep_null('ord', ORD, 'rubrica', RUBRICA, 'v2025', V2025, 'v2024', V2024, 'url', URL)) within group (order by ORD) from CORE.REN_INT_EBITDA),
  'chile_9m', (select array_agg(object_construct_keep_null('empresa', EMPRESA, 'indicador', INDICADOR, 'v9m25', V9M25, 'v9m26', V9M26, 'url', URL)) within group (order by ORD)
      from CORE.REN_INT_CHILE_9M),
  'acionistas', (select array_agg(object_construct_keep_null('empresa', EMPRESA, 'acionista', ACIONISTA, 'pct', PCT, 'url', URL)) within group (order by EMPRESA, ORD)
      from CORE.REN_INT_ACIONISTAS),
  'series', (select array_agg(object_construct_keep_null('empresa', EMPRESA, 'indicador', INDICADOR, 'ano', ANO, 'valor', VALOR, 'unidade', UNIDADE, 'url', URL))
      within group (order by EMPRESA, INDICADOR, ANO) from CORE.REN_INT_SERIES),
  'concessoes', (select array_agg(object_construct_keep_null('nome', NOME, 'tipo', TIPO, 'url', URL)) within group (order by ORD) from CORE.REN_INT_CONCESSOES),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_EMP_PUBLISHED_FACTS where PAGINA = 'internacional'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_EMP_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_EMP_DISCREPANCIES where PAGINA like 'internacional/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA))
      from CORE.REN_EMP_CHECKS where AREA = 'internacional')
)
union all
-- Empresa · Sustentabilidade: emissions, methane and SF6, energy and water, ESG ratings and the EU Taxonomy, from the
-- Relatório Integrado 2025 (2022 water from the 2024 report) and the 9M26 results report.
select 'sustentabilidade', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'sustentabilidade'),
  'emissoes', (select array_agg(object_construct_keep_null('ano', ANO, 'ambito1', AMBITO1, 'ambito2', AMBITO2, 'ambito2_sem_go', AMBITO2_SEM_GO, 'garantias_origem', GARANTIAS_ORIGEM,
      'ambitos12', AMBITOS12, 'ambito3', AMBITO3, 'total', TOTAL, 'url', URL)) within group (order by ANO) from CORE.REN_SUS_EMISSOES),
  'metas', (select array_agg(object_construct_keep_null('ord', ORD, 'compromisso', COMPROMISSO, 'reducao_pct', REDUCAO_PCT, 'ano_base', ANO_BASE, 'base', BASE, 'meta', META,
      'valor_2025', VALOR_2025, 'status_pct', STATUS_PCT, 'ano_meta', ANO_META, 'url', URL)) within group (order by ORD) from CORE.REN_SUS_METAS),
  'compromissos', (select array_agg(object_construct_keep_null('ord', ORD, 'compromisso', COMPROMISSO, 'ano_base', ANO_BASE, 'ano_meta', ANO_META, 'em_2025', EM_2025,
      'desempenho', DESEMPENHO, 'url', URL)) within group (order by ORD) from CORE.REN_SUS_COMPROMISSOS),
  'metano', (select array_agg(object_construct_keep_null('empresa', EMPRESA, 'ano', ANO, 'tco2', TCO2, 'url', URL)) within group (order by EMPRESA, ANO) from CORE.REN_SUS_METANO),
  'sf6', (select array_agg(object_construct_keep_null('ano', ANO, 'tco2', TCO2, 'massa_ton', MASSA_TON, 'taxa_fuga_pct', TAXA_FUGA_PCT, 'url', URL)) within group (order by ANO) from CORE.REN_SUS_SF6),
  'energia', (select array_agg(object_construct_keep_null('ano', ANO, 'total_mwh', TOTAL_MWH, 'perdas_mwh', PERDAS_MWH, 'sem_perdas_mwh', SEM_PERDAS_MWH, 'renovavel_pct', RENOVAVEL_PCT,
      'url', URL)) within group (order by ANO) from CORE.REN_SUS_ENERGIA),
  'agua', (select array_agg(object_construct_keep_null('ano', ANO, 'consumo_m3', CONSUMO_M3, 'url', URL)) within group (order by ANO) from CORE.REN_SUS_AGUA),
  'taxonomia', (select array_agg(object_construct_keep_null('periodo', PERIODO, 'kpi', KPI, 'alinhado_pct', ALINHADO_PCT, 'url', URL)) within group (order by PERIODO, ORD)
      from CORE.REN_SUS_TAXONOMIA),
  'notacoes', (select array_agg(object_construct_keep_null('entidade', ENTIDADE, 'notacao', NOTACAO, 'nota', NOTA, 'url', URL)) within group (order by ORD) from CORE.REN_SUS_NOTACOES),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_EMP_PUBLISHED_FACTS where PAGINA = 'sustentabilidade'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_EMP_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_EMP_DISCREPANCIES where PAGINA like 'sustentabilidade/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA))
      from CORE.REN_EMP_CHECKS where AREA = 'sustentabilidade')
)
union all
-- Empresa · Pessoas e segurança: the people of the group, training and safety at work, from the Relatório Integrado 2025
-- and the 9M26 results report and press release.
select 'pessoas', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'pessoas'),
  'series', (select array_agg(object_construct_keep_null('indicador', INDICADOR, 'ano', ANO, 'valor', VALOR, 'unidade', UNIDADE, 'url', URL)) within group (order by INDICADOR, ANO)
      from CORE.REN_PES_SERIES),
  'formacao_areas', (select array_agg(object_construct_keep_null('ord', ORD, 'area', AREA, 'ano', ANO, 'horas', HORAS, 'pct_participantes', PCT_PARTICIPANTES, 'url', URL))
      within group (order by ORD, ANO) from CORE.REN_PES_FORMACAO_AREAS),
  'seguranca', (select array_agg(object_construct_keep_null('grupo', GRUPO, 'ano', ANO, 'indice_frequencia', INDICE_FREQUENCIA, 'indice_gravidade', INDICE_GRAVIDADE, 'url', URL))
      within group (order by GRUPO, ANO) from CORE.REN_PES_SEGURANCA),
  'acidentes', (select array_agg(object_construct_keep_null('grupo', GRUPO, 'homens', HOMENS, 'mulheres', MULHERES, 'horas_homens', HORAS_HOMENS, 'horas_mulheres', HORAS_MULHERES,
      'mortais', MORTAIS, 'nao_mortais', NAO_MORTAIS, 'dias_perdidos', DIAS_PERDIDOS, 'url', URL)) within group (order by ORD) from CORE.REN_PES_ACIDENTES),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_EMP_PUBLISHED_FACTS where PAGINA = 'pessoas'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_EMP_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_EMP_DISCREPANCIES where PAGINA like 'pessoas/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA))
      from CORE.REN_EMP_CHECKS where AREA = 'pessoas')
)
union all
-- Negócios · Telecomunicações: the revenues of 2025 by market and the change of each service, from the Relatório Integrado 2025.
select 'telecom', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'telecom'),
  'receitas', (select array_agg(object_construct_keep_null('mercado', MERCADO, 'pct', PCT, 'url', URL)) within group (order by ORD) from CORE.REN_TEL_RECEITAS),
  'variacoes', (select array_agg(object_construct_keep_null('servico', SERVICO, 'var_pct', VAR_PCT, 'url', URL)) within group (order by ORD) from CORE.REN_TEL_VARIACOES),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_EMP_PUBLISHED_FACTS where PAGINA = 'telecom'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_EMP_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_EMP_DISCREPANCIES where PAGINA like 'telecom/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA))
      from CORE.REN_EMP_CHECKS where AREA = 'telecom')
)
union all
-- Empresa · Compras e fornecedores: purchasing volumes, processes and suppliers of 2023 to 2025, from the Relatório Integrado 2025,
-- and the contracts the REN companies published on BASE since 2024 (their end date is our calculation).
select 'compras', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'compras'),
  'anos', (select array_agg(object_construct_keep_null('ano', ANO, 'volume', VOLUME, 'volume_dc', VOLUME_DC, 'processos', PROCESSOS, 'processos_dc', PROCESSOS_DC,
      'qualificacoes', QUALIFICACOES, 'qualificados', QUALIFICADOS, 'url', URL)) within group (order by ANO) from CORE.REN_COM_ANOS),
  'niveis', (select array_agg(object_construct_keep_null('nivel', NIVEL, 'pct', PCT, 'perfil', PERFIL, 'url', URL)) within group (order by NIVEL) from CORE.REN_COM_NIVEIS),
  'hoje', to_varchar(current_date(), 'YYYY-MM-DD'),
  'contratos', (select array_agg(object_construct_keep_null('id', ID, 'url', URL, 'empresa', EMPRESA, 'adjudicatarios', ADJUDICATARIOS, 'objeto', OBJETO,
      'procedimento', PROCEDIMENTO, 'tipo_contrato', TIPO_CONTRATO, 'preco_eur', PRECO_EUR, 'data_celebracao', to_varchar(DATA_CELEBRACAO, 'YYYY-MM-DD'),
      'prazo_dias', PRAZO_DIAS, 'fim_calculado', to_varchar(dateadd(day, PRAZO_DIAS, DATA_CELEBRACAO), 'YYYY-MM-DD')))
      within group (order by DATA_CELEBRACAO desc, ID) from CORE.REN_COM_CONTRATOS),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_EMP_PUBLISHED_FACTS where PAGINA = 'compras'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_EMP_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_EMP_DISCREPANCIES where PAGINA like 'compras/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA))
      from CORE.REN_EMP_CHECKS where AREA = 'compras')
)
union all
-- Empresa · Regulação: ERSE's allowed revenues and tariffs for REN's activities (electricity 2026, gas year 2025-2026), and the
-- reporting obligations to ERSE with their next deadline (our calculation) and the published evidence.
select 'regulacao', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'regulacao'),
  'proveitos', (select array_agg(object_construct_keep_null('setor', SETOR, 'atividade', ATIVIDADE, 'empresa', EMPRESA, 'anterior', ANTERIOR, 'atual', ATUAL,
      'periodo_anterior', PERIODO_ANTERIOR, 'periodo_atual', PERIODO_ATUAL, 'url', URL)) within group (order by ORD) from CORE.REN_REG_PROVEITOS),
  'tarifas', (select array_agg(object_construct_keep_null('setor', SETOR, 'tipo', TIPO, 'tarifa', TARIFA, 'var_pct', VAR_PCT, 'periodo', PERIODO, 'url', URL)) within group (order by ORD)
      from CORE.REN_REG_TARIFAS),
  'obrigacoes', (select array_agg(object_construct_keep_null('ord', ORD, 'id', ID, 'obrigacao', OBRIGACAO, 'descricao', DESCRICAO, 'empresas', EMPRESAS,
      'destinatario', DESTINATARIO, 'prazo_texto', PRAZO_TEXTO, 'mes', MES, 'dia', DIA, 'periodicidade', PERIODICIDADE, 'base_legal', BASE_LEGAL, 'url', URL,
      'citacao', CITACAO, 'evid_tipo', EVID_TIPO, 'evid_texto', EVID_TEXTO, 'evid_data', to_varchar(EVID_DATA, 'YYYY-MM-DD'), 'evid_url', EVID_URL,
      'proximo_prazo', to_varchar(PROXIMO_PRAZO, 'YYYY-MM-DD'))) within group (order by MES, DIA, ORD) from REN_V_REG_OBRIGACOES),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_EMP_PUBLISHED_FACTS where PAGINA = 'regulacao'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_EMP_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_EMP_DISCREPANCIES where PAGINA like 'regulacao/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA))
      from CORE.REN_EMP_CHECKS where AREA = 'regulacao')
)
union all
-- Negócios · Garantias de Origem: the EEGO's monthly statistics workbook (each flow by year, issuance by technology), with the
-- ENSE's audit of the EEGO, the AIB's residual mix and the Relatório Integrado 2025.
select 'garantias-origem', object_construct_keep_null(
  'meta', (select M from meta), 'paginas', (select PAGINAS from pages where AREA = 'garantias-origem'),
  'edicao', (select object_construct_keep_null('ano', ANO, 'mes', MES, 'mes_nome', MES_NOME, 'descricao', DESCRICAO, 'atualizado', to_varchar(ATUALIZADO, 'YYYY-MM-DD'))
      from CORE.REN_GO_EDICAO),
  'fluxos', (select array_agg(object_construct_keep_null('fluxo', FLUXO, 'ano', ANO, 'go', GO)) within group (order by ORD, ANO) from CORE.REN_GO_FLUXOS),
  'tecnologias', (select array_agg(object_construct_keep_null('tecnologia', TECNOLOGIA, 'ano', ANO, 'go', GO)) within group (order by ORD, ANO) from CORE.REN_GO_TECNOLOGIAS),
  'factos_publicados', (select array_agg(object_construct_keep_null('id', ID, 'nome', NOME, 'valor', VALOR, 'unidade', UNIDADE, 'citacao', QUOTE, 'url', URL))
      from CORE.REN_EMP_PUBLISHED_FACTS where PAGINA = 'garantias-origem'),
  'fontes', (select array_agg(object_construct_keep_null('id', ID, 'titulo', TITLE, 'editor', PUBLISHER, 'publicado', PUBLISHED, 'url', URL)) from CORE.REN_EMP_SOURCES),
  'discrepancias', (select array_agg(object_construct_keep_null('pagina', PAGINA, 'tema', TEMA, 'a', FONTE_A, 'b', FONTE_B)) from CORE.REN_EMP_DISCREPANCIES where PAGINA like 'garantias-origem/%'),
  'verificacao', (select array_agg(object_construct_keep_null('nome', CHECK_NAME, 'publicado', EXPECTED, 'calculado', ACTUAL, 'tolerancia', TOL, 'ok', PASS, 'pagina', PAGINA))
      from CORE.REN_EMP_CHECKS where AREA = 'garantias-origem')
);

select NAME, length(to_varchar(DOC)) BYTES from REN_EXPORT_PAGES order by NAME;
