-- REN_INSIGHTS.ML: Snowflake ML on REN's real daily data.
--   REN_DEMAND_FORECAST   electricity consumption, D+1..D+28, with temperature, holidays and day of week as inputs
--   REN_DEMAND_BACKTEST   the same model trained up to D-14, scored on the last 14 days with observed temperature
--   REN_GAS_FORECAST      conventional gas consumption (distribution and industry), D+1..D+14
--   REN_PEAK_FORECAST     the daily consumption peak (MW), D+1..D+14, with a 14-day backtest
--   REN_DEMAND_ANOMALY    unsupervised anomaly detection on electricity consumption, last 60 days
-- D is the last day REN has published. Days beyond the 16-day weather forecast use the 2023-2025 normal for that date.
-- The models and their inputs are fully qualified: EXECUTE IMMEDIATE FROM (the daily task) resolves them before the
-- script's own USE SCHEMA applies.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/04_ml.sql
use database REN_INSIGHTS;
use schema ML;
use warehouse REN_WH;

create or replace table REN_INSIGHTS.ML.REN_ASOF as
select max(DAY) D from REN_INSIGHTS.CORE.REN_ELEC_DAILY where CONSUMO_GWH is not null;

-- REN publishes the gas day later than the electricity day: the gas model's day is the last one up to REN_ASOF with gas,
-- so its 14-day forecast and backtest follow the gas data.
create or replace table REN_INSIGHTS.ML.REN_ASOF_GAS as
select max(DAY) D from REN_INSIGHTS.CORE.REN_GAS_DAILY
where MERCADO_CONVENCIONAL_GWH is not null and DAY <= (select D from REN_INSIGHTS.ML.REN_ASOF);

-- Temperature for every day the models need: observed, then forecast, then the 2023-2025 normal (same day +/- 3 days).
create or replace table REN_INSIGHTS.ML.REN_TEMP as
with normals as (
  select c.DAY, avg(w.TMEAN) TNORMAL
  from REN_INSIGHTS.CORE.REN_CALENDAR c join REN_INSIGHTS.CORE.REN_WEATHER_DAILY w
    on w.KIND = 'obs' and year(w.DAY) between 2023 and 2025
   and abs(datediff(day, date_from_parts(year(c.DAY), month(w.DAY), day(w.DAY)), c.DAY)) <= 3
  where c.DAY > (select D from REN_INSIGHTS.ML.REN_ASOF)
  group by c.DAY
)
select c.DAY, coalesce(w.TMEAN, n.TNORMAL) TMEAN,
  iff(w.TMEAN is not null, w.KIND, 'normal') TSOURCE
from REN_INSIGHTS.CORE.REN_CALENDAR c
left join REN_INSIGHTS.CORE.REN_WEATHER_DAILY w on w.DAY = c.DAY
left join normals n on n.DAY = c.DAY
where c.DAY <= dateadd(day, 28, (select D from REN_INSIGHTS.ML.REN_ASOF));

-- Inputs shared by every model: heating and cooling degree days, holiday, festive season, day of week.
create or replace view REN_INSIGHTS.ML.REN_FEATURES as
select c.DAY, c.DAY::timestamp_ntz TS, t.TMEAN, t.TSOURCE,
  greatest(0, 16 - t.TMEAN) HDD, greatest(0, t.TMEAN - 22) CDD,
  iff(c.IS_HOLIDAY, 1, 0) HOLIDAY,
  iff((month(c.DAY) = 12 and day(c.DAY) >= 24) or (month(c.DAY) = 1 and day(c.DAY) = 1), 1, 0) FESTIVE,
  'D' || c.DOW DOW
from REN_INSIGHTS.CORE.REN_CALENDAR c join REN_INSIGHTS.ML.REN_TEMP t on t.DAY = c.DAY;

-- ---------- Electricity demand ----------
create or replace table REN_INSIGHTS.ML.REN_DEMAND_TRAIN as
select f.TS, e.CONSUMO_GWH Y, f.TMEAN, f.HDD, f.CDD, f.HOLIDAY, f.FESTIVE, f.DOW
from REN_INSIGHTS.CORE.REN_ELEC_DAILY e join REN_INSIGHTS.ML.REN_FEATURES f on f.DAY = e.DAY
where e.CONSUMO_GWH is not null and e.DAY <= (select D from REN_INSIGHTS.ML.REN_ASOF);

create or replace table REN_INSIGHTS.ML.REN_DEMAND_FUTURE as
select TS, TMEAN, HDD, CDD, HOLIDAY, FESTIVE, DOW from REN_INSIGHTS.ML.REN_FEATURES
where DAY > (select D from REN_INSIGHTS.ML.REN_ASOF) order by TS;

create or replace SNOWFLAKE.ML.FORECAST REN_INSIGHTS.ML.REN_DEMAND_FORECAST(
  INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_DEMAND_TRAIN), TIMESTAMP_COLNAME => 'TS', TARGET_COLNAME => 'Y',
  CONFIG_OBJECT => {'evaluate': true, 'evaluation_config': {'n_splits': 4, 'prediction_interval': 0.8}});

create or replace table REN_INSIGHTS.ML.REN_DEMAND_FC as
select TS::date DAY, round(FORECAST, 1) FORECAST, round(LOWER_BOUND, 1) LOWER_BOUND, round(UPPER_BOUND, 1) UPPER_BOUND, current_timestamp() SCORED_AT
from table(REN_INSIGHTS.ML.REN_DEMAND_FORECAST!FORECAST(INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_DEMAND_FUTURE), TIMESTAMP_COLNAME => 'TS', CONFIG_OBJECT => {'prediction_interval': 0.8}));

create or replace table REN_INSIGHTS.ML.REN_DEMAND_METRICS as select * from table(REN_INSIGHTS.ML.REN_DEMAND_FORECAST!SHOW_EVALUATION_METRICS());

create or replace table REN_INSIGHTS.ML.REN_DEMAND_IMPORTANCE as select * from table(REN_INSIGHTS.ML.REN_DEMAND_FORECAST!EXPLAIN_FEATURE_IMPORTANCE());

-- Backtest: what the model would have said for the last 14 days, trained only on what it knew before them.
create or replace table REN_INSIGHTS.ML.REN_DEMAND_BT_TRAIN as
select * from REN_INSIGHTS.ML.REN_DEMAND_TRAIN where TS::date <= dateadd(day, -14, (select D from REN_INSIGHTS.ML.REN_ASOF));
create or replace table REN_INSIGHTS.ML.REN_DEMAND_BT_FUTURE as
select f.TS, f.TMEAN, f.HDD, f.CDD, f.HOLIDAY, f.FESTIVE, f.DOW from REN_INSIGHTS.ML.REN_FEATURES f
where f.DAY > dateadd(day, -14, (select D from REN_INSIGHTS.ML.REN_ASOF)) and f.DAY <= (select D from REN_INSIGHTS.ML.REN_ASOF) order by f.TS;

create or replace SNOWFLAKE.ML.FORECAST REN_INSIGHTS.ML.REN_DEMAND_BACKTEST(
  INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_DEMAND_BT_TRAIN), TIMESTAMP_COLNAME => 'TS', TARGET_COLNAME => 'Y');

create or replace table REN_INSIGHTS.ML.REN_DEMAND_BT as
select b.TS::date DAY, round(b.FORECAST, 1) FORECAST, round(b.LOWER_BOUND, 1) LOWER_BOUND, round(b.UPPER_BOUND, 1) UPPER_BOUND, e.CONSUMO_GWH ACTUAL,
  round(100 * abs(e.CONSUMO_GWH - b.FORECAST) / e.CONSUMO_GWH, 2) APE
from table(REN_INSIGHTS.ML.REN_DEMAND_BACKTEST!FORECAST(INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_DEMAND_BT_FUTURE), TIMESTAMP_COLNAME => 'TS', CONFIG_OBJECT => {'prediction_interval': 0.8})) b
join REN_INSIGHTS.CORE.REN_ELEC_DAILY e on e.DAY = b.TS::date;

-- ---------- Conventional gas demand (distribution networks and industry: the temperature-driven segment) ----------
create or replace table REN_INSIGHTS.ML.REN_GAS_TRAIN as
select f.TS, g.MERCADO_CONVENCIONAL_GWH Y, f.TMEAN, f.HDD, f.CDD, f.HOLIDAY, f.FESTIVE, f.DOW
from REN_INSIGHTS.CORE.REN_GAS_DAILY g join REN_INSIGHTS.ML.REN_FEATURES f on f.DAY = g.DAY
where g.MERCADO_CONVENCIONAL_GWH is not null and g.DAY <= (select D from REN_INSIGHTS.ML.REN_ASOF_GAS);

create or replace SNOWFLAKE.ML.FORECAST REN_INSIGHTS.ML.REN_GAS_FORECAST(
  INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_GAS_TRAIN), TIMESTAMP_COLNAME => 'TS', TARGET_COLNAME => 'Y',
  CONFIG_OBJECT => {'evaluate': true, 'evaluation_config': {'n_splits': 4, 'prediction_interval': 0.8}});

create or replace table REN_INSIGHTS.ML.REN_GAS_FUTURE as
select TS, TMEAN, HDD, CDD, HOLIDAY, FESTIVE, DOW from REN_INSIGHTS.ML.REN_FEATURES
where DAY > (select D from REN_INSIGHTS.ML.REN_ASOF_GAS) and DAY <= dateadd(day, 14, (select D from REN_INSIGHTS.ML.REN_ASOF_GAS)) order by TS;

create or replace table REN_INSIGHTS.ML.REN_GAS_FC as
select TS::date DAY, round(FORECAST, 1) FORECAST, round(LOWER_BOUND, 1) LOWER_BOUND, round(UPPER_BOUND, 1) UPPER_BOUND, current_timestamp() SCORED_AT
from table(REN_INSIGHTS.ML.REN_GAS_FORECAST!FORECAST(INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_GAS_FUTURE), TIMESTAMP_COLNAME => 'TS', CONFIG_OBJECT => {'prediction_interval': 0.8}));

create or replace table REN_INSIGHTS.ML.REN_GAS_METRICS as select * from table(REN_INSIGHTS.ML.REN_GAS_FORECAST!SHOW_EVALUATION_METRICS());

-- Backtest: what the gas model would have said for the last 14 days, trained only on what it knew before them.
create or replace table REN_INSIGHTS.ML.REN_GAS_BT_TRAIN as
select * from REN_INSIGHTS.ML.REN_GAS_TRAIN where TS::date <= dateadd(day, -14, (select D from REN_INSIGHTS.ML.REN_ASOF_GAS));
create or replace table REN_INSIGHTS.ML.REN_GAS_BT_FUTURE as
select f.TS, f.TMEAN, f.HDD, f.CDD, f.HOLIDAY, f.FESTIVE, f.DOW from REN_INSIGHTS.ML.REN_FEATURES f
where f.DAY > dateadd(day, -14, (select D from REN_INSIGHTS.ML.REN_ASOF_GAS)) and f.DAY <= (select D from REN_INSIGHTS.ML.REN_ASOF_GAS) order by f.TS;

create or replace SNOWFLAKE.ML.FORECAST REN_INSIGHTS.ML.REN_GAS_BACKTEST(
  INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_GAS_BT_TRAIN), TIMESTAMP_COLNAME => 'TS', TARGET_COLNAME => 'Y');

create or replace table REN_INSIGHTS.ML.REN_GAS_BT as
select b.TS::date DAY, round(b.FORECAST, 1) FORECAST, round(b.LOWER_BOUND, 1) LOWER_BOUND, round(b.UPPER_BOUND, 1) UPPER_BOUND,
  g.MERCADO_CONVENCIONAL_GWH ACTUAL, round(100 * abs(g.MERCADO_CONVENCIONAL_GWH - b.FORECAST) / g.MERCADO_CONVENCIONAL_GWH, 2) APE
from table(REN_INSIGHTS.ML.REN_GAS_BACKTEST!FORECAST(INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_GAS_BT_FUTURE), TIMESTAMP_COLNAME => 'TS', CONFIG_OBJECT => {'prediction_interval': 0.8})) b
join REN_INSIGHTS.CORE.REN_GAS_DAILY g on g.DAY = b.TS::date;

-- ---------- Daily consumption peak (MW), D+1..D+14: what the Centro de Despacho plans reserves against ----------
create or replace table REN_INSIGHTS.ML.REN_PEAK_TRAIN as
select f.TS, p.PEAK_MW Y, f.TMEAN, f.HDD, f.CDD, f.HOLIDAY, f.FESTIVE, f.DOW
from REN_INSIGHTS.CORE.REN_ELEC_PEAK_DAILY p join REN_INSIGHTS.ML.REN_FEATURES f on f.DAY = p.DAY
where p.DAY <= (select D from REN_INSIGHTS.ML.REN_ASOF);

create or replace SNOWFLAKE.ML.FORECAST REN_INSIGHTS.ML.REN_PEAK_FORECAST(
  INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_PEAK_TRAIN), TIMESTAMP_COLNAME => 'TS', TARGET_COLNAME => 'Y',
  CONFIG_OBJECT => {'evaluate': true, 'evaluation_config': {'n_splits': 4, 'prediction_interval': 0.8}});

create or replace table REN_INSIGHTS.ML.REN_PEAK_FUTURE as
select * from REN_INSIGHTS.ML.REN_DEMAND_FUTURE where TS::date <= dateadd(day, 14, (select D from REN_INSIGHTS.ML.REN_ASOF)) order by TS;

create or replace table REN_INSIGHTS.ML.REN_PEAK_FC as
select TS::date DAY, round(FORECAST) FORECAST, round(LOWER_BOUND) LOWER_BOUND, round(UPPER_BOUND) UPPER_BOUND, current_timestamp() SCORED_AT
from table(REN_INSIGHTS.ML.REN_PEAK_FORECAST!FORECAST(INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_PEAK_FUTURE), TIMESTAMP_COLNAME => 'TS', CONFIG_OBJECT => {'prediction_interval': 0.8}));

create or replace table REN_INSIGHTS.ML.REN_PEAK_METRICS as select * from table(REN_INSIGHTS.ML.REN_PEAK_FORECAST!SHOW_EVALUATION_METRICS());

-- Backtest: the last 14 published days, from a model trained only on what came before them.
create or replace table REN_INSIGHTS.ML.REN_PEAK_BT_TRAIN as
select * from REN_INSIGHTS.ML.REN_PEAK_TRAIN where TS::date <= dateadd(day, -14, (select D from REN_INSIGHTS.ML.REN_ASOF));
create or replace table REN_INSIGHTS.ML.REN_PEAK_BT_FUTURE as
select f.TS, f.TMEAN, f.HDD, f.CDD, f.HOLIDAY, f.FESTIVE, f.DOW from REN_INSIGHTS.ML.REN_FEATURES f
where f.DAY > dateadd(day, -14, (select D from REN_INSIGHTS.ML.REN_ASOF)) and f.DAY <= (select D from REN_INSIGHTS.ML.REN_ASOF) order by f.TS;

create or replace SNOWFLAKE.ML.FORECAST REN_INSIGHTS.ML.REN_PEAK_BACKTEST(
  INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_PEAK_BT_TRAIN), TIMESTAMP_COLNAME => 'TS', TARGET_COLNAME => 'Y');

create or replace table REN_INSIGHTS.ML.REN_PEAK_BT as
select b.TS::date DAY, round(b.FORECAST) FORECAST, round(b.LOWER_BOUND) LOWER_BOUND, round(b.UPPER_BOUND) UPPER_BOUND, p.PEAK_MW ACTUAL,
  round(100 * abs(p.PEAK_MW - b.FORECAST) / p.PEAK_MW, 2) APE
from table(REN_INSIGHTS.ML.REN_PEAK_BACKTEST!FORECAST(INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_PEAK_BT_FUTURE), TIMESTAMP_COLNAME => 'TS', CONFIG_OBJECT => {'prediction_interval': 0.8})) b
join REN_INSIGHTS.CORE.REN_ELEC_PEAK_DAILY p on p.DAY = b.TS::date;

-- ---------- Anomalies in electricity consumption, last 60 days, given temperature and calendar ----------
create or replace table REN_INSIGHTS.ML.REN_ANOM_TRAIN as
select * from REN_INSIGHTS.ML.REN_DEMAND_TRAIN where TS::date <= dateadd(day, -60, (select D from REN_INSIGHTS.ML.REN_ASOF));
create or replace table REN_INSIGHTS.ML.REN_ANOM_NEW as
select * from REN_INSIGHTS.ML.REN_DEMAND_TRAIN where TS::date > dateadd(day, -60, (select D from REN_INSIGHTS.ML.REN_ASOF));

create or replace SNOWFLAKE.ML.ANOMALY_DETECTION REN_INSIGHTS.ML.REN_DEMAND_ANOMALY(
  INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_ANOM_TRAIN), TIMESTAMP_COLNAME => 'TS', TARGET_COLNAME => 'Y', LABEL_COLNAME => '');

create or replace table REN_INSIGHTS.ML.REN_DEMAND_ANOMALIES as
select TS::date DAY, Y ACTUAL, round(FORECAST, 1) EXPECTED, round(LOWER_BOUND, 1) LOWER_BOUND, round(UPPER_BOUND, 1) UPPER_BOUND,
  IS_ANOMALY, round(PERCENTILE, 4) PERCENTILE, round(DISTANCE, 2) DISTANCE
from table(REN_INSIGHTS.ML.REN_DEMAND_ANOMALY!DETECT_ANOMALIES(INPUT_DATA => TABLE(REN_INSIGHTS.ML.REN_ANOM_NEW), TIMESTAMP_COLNAME => 'TS', TARGET_COLNAME => 'Y',
  CONFIG_OBJECT => {'prediction_interval': 0.99}));

-- ---------- 2026 projection: published months, published December days, then the forecast to 31 December ----------
create or replace table REN_INSIGHTS.ML.REN_PROJECTION_2026 as
with jan_nov as (select sum(CONSUMO_GWH) G from REN_INSIGHTS.CORE.REN_ELEC_MONTHLY where year(MONTH) = 2026 and month(MONTH) <= 11),
dec_actual as (select coalesce(sum(CONSUMO_GWH), 0) G, count(*) N from REN_INSIGHTS.CORE.REN_ELEC_DAILY where DAY >= '2026-12-01' and DAY <= (select D from REN_INSIGHTS.ML.REN_ASOF)),
dec_fc as (select sum(FORECAST) G, sum(LOWER_BOUND) LO, sum(UPPER_BOUND) HI, count(*) N from REN_INSIGHTS.ML.REN_DEMAND_FC where DAY <= '2026-12-31'),
y2025 as (select sum(CONSUMO_GWH) G from REN_INSIGHTS.CORE.REN_ELEC_MONTHLY where year(MONTH) = 2025)
select (select G from jan_nov) JAN_NOV_GWH, (select G from dec_actual) DEC_ACTUAL_GWH, (select N from dec_actual) DEC_ACTUAL_DAYS,
  (select G from dec_fc) DEC_FORECAST_GWH, (select N from dec_fc) DEC_FORECAST_DAYS,
  JAN_NOV_GWH + DEC_ACTUAL_GWH + DEC_FORECAST_GWH TOTAL_2026_GWH,
  JAN_NOV_GWH + DEC_ACTUAL_GWH + (select LO from dec_fc) TOTAL_2026_LOW_GWH,
  JAN_NOV_GWH + DEC_ACTUAL_GWH + (select HI from dec_fc) TOTAL_2026_HIGH_GWH,
  (select G from y2025) TOTAL_2025_GWH,
  round(100 * (TOTAL_2026_GWH / TOTAL_2025_GWH - 1), 1) VAR_PCT;

-- ---------- Model register: what each model is for, what it learned from, how good it is ----------
create or replace table REN_INSIGHTS.ML.REN_MODELS as
select 'REN_DEMAND_FORECAST' MODEL, 'Consumo de eletricidade, D+1 a D+28' PURPOSE, 'Snowflake ML FORECAST' ALGORITHM,
  'Gestão do Sistema' OWNER, (select count(*) from REN_INSIGHTS.ML.REN_DEMAND_TRAIN) TRAIN_DAYS,
  (select min(TS)::date from REN_INSIGHTS.ML.REN_DEMAND_TRAIN) TRAIN_FROM, (select max(TS)::date from REN_INSIGHTS.ML.REN_DEMAND_TRAIN) TRAIN_TO,
  'Temperatura (graus-dia), feriados, época festiva, dia da semana' FEATURES,
  (select round(avg(METRIC_VALUE) * 100, 2) from REN_INSIGHTS.ML.REN_DEMAND_METRICS where ERROR_METRIC = 'MAPE') MAPE_PCT,
  (select round(avg(METRIC_VALUE) * 100, 1) from REN_INSIGHTS.ML.REN_DEMAND_METRICS where ERROR_METRIC = 'COVERAGE_INTERVAL=0.8') COVERAGE_PCT,
  current_timestamp() TRAINED_AT
union all
select 'REN_GAS_FORECAST', 'Consumo de gás no segmento convencional, D+1 a D+14', 'Snowflake ML FORECAST',
  'Gestão do Sistema', (select count(*) from REN_INSIGHTS.ML.REN_GAS_TRAIN), (select min(TS)::date from REN_INSIGHTS.ML.REN_GAS_TRAIN), (select max(TS)::date from REN_INSIGHTS.ML.REN_GAS_TRAIN),
  'Temperatura (graus-dia), feriados, época festiva, dia da semana',
  (select round(avg(METRIC_VALUE) * 100, 2) from REN_INSIGHTS.ML.REN_GAS_METRICS where ERROR_METRIC = 'MAPE'),
  (select round(avg(METRIC_VALUE) * 100, 1) from REN_INSIGHTS.ML.REN_GAS_METRICS where ERROR_METRIC = 'COVERAGE_INTERVAL=0.8'),
  current_timestamp()
union all
select 'REN_PEAK_FORECAST', 'Ponta diária do consumo de eletricidade, D+1 a D+14', 'Snowflake ML FORECAST',
  'Gestão do Sistema', (select count(*) from REN_INSIGHTS.ML.REN_PEAK_TRAIN), (select min(TS)::date from REN_INSIGHTS.ML.REN_PEAK_TRAIN), (select max(TS)::date from REN_INSIGHTS.ML.REN_PEAK_TRAIN),
  'Temperatura (graus-dia), feriados, época festiva, dia da semana',
  (select round(avg(METRIC_VALUE) * 100, 2) from REN_INSIGHTS.ML.REN_PEAK_METRICS where ERROR_METRIC = 'MAPE'),
  (select round(avg(METRIC_VALUE) * 100, 1) from REN_INSIGHTS.ML.REN_PEAK_METRICS where ERROR_METRIC = 'COVERAGE_INTERVAL=0.8'),
  current_timestamp()
union all
select 'REN_DEMAND_ANOMALY', 'Anomalias no consumo de eletricidade, últimos 60 dias', 'Snowflake ML ANOMALY_DETECTION',
  'Gestão do Sistema', (select count(*) from REN_INSIGHTS.ML.REN_ANOM_TRAIN), (select min(TS)::date from REN_INSIGHTS.ML.REN_ANOM_TRAIN), (select max(TS)::date from REN_INSIGHTS.ML.REN_ANOM_TRAIN),
  'Temperatura (graus-dia), feriados, época festiva, dia da semana', null, null, current_timestamp();

select * from REN_INSIGHTS.ML.REN_MODELS;
select * from REN_INSIGHTS.ML.REN_PROJECTION_2026;
select ERROR_METRIC, round(avg(METRIC_VALUE), 4) V from REN_INSIGHTS.ML.REN_DEMAND_METRICS group by 1 order by 1;
