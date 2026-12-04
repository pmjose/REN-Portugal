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
  where g.DAY between dateadd(day, -59, (select DIA from p)) and (select DIA from p)
),
gasfc as (
  select c.DAY, g.MERCADO_CONVENCIONAL_GWH REAL, f.FORECAST PREV, f.LOWER_BOUND LO, f.UPPER_BOUND HI
  from CORE.REN_CALENDAR c left join CORE.REN_GAS_DAILY g on g.DAY = c.DAY left join ML.REN_GAS_FC f on f.DAY = c.DAY
  where c.DAY between dateadd(day, -27, (select DIA from p)) and dateadd(day, 14, (select DIA from p))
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
    'dia', (select DIA from p), 'dia_precos', (select DIA_PRECOS from p), 'mes', (select MES from p), 'ano', (select ANO from p),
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
