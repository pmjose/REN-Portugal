-- REN_INSIGHTS.CORE, part 2: the tables behind the Eletricidade pages (Operação do sistema, Mercado e interligações).
-- Everything comes from REN's public Data Hub API already loaded in RAW: the daily and monthly balances in REN's own row
-- order, the peak of every row from the quarter-hourly series, utilisation of the installed power, hourly price and
-- flow profiles, and consumption against temperature. REN_ELEC_CHECKS compares the result with REN's own published pages.
-- Run after 03_core.sql: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/10_eletricidade.sql
use database REN_INSIGHTS;
use schema CORE;
use warehouse REN_WH;

-- ---------- REN's balance rows, in the order of REN's "Balanço energético" table ----------
-- QH_SERIES names the quarter-hourly series whose sum gives the row's peak (MW); rows REN only publishes as daily energy
-- (cogeneration splits, commercial imports and exports) have none.
create or replace table REN_BALANCE_ROWS (ORD int, TYPE string, LABEL string, LEVEL int, KIND string, QH_SERIES array);
insert into REN_BALANCE_ROWS
select column1, column2, column3, column4, column5, parse_json(column6) from values
  (1,  'PRODUCAO_TOTAL', 'Produção total', 0, 'total', '["Hídrica","Eólica","Solar","Ondas","Biomassa","Gás Natural","Outra Térmica","Carvão","Injeção de Baterias"]'),
  (2,  'PRODUCAO_RENOVAVEL', 'Produção renovável', 1, 'renovavel', '["Hídrica","Eólica","Solar","Ondas","Biomassa"]'),
  (3,  'HIDRICA', 'Hídrica', 2, 'renovavel', '["Hídrica"]'),
  (4,  'EOLICA', 'Eólica', 2, 'renovavel', '["Eólica"]'),
  (5,  'SOLAR', 'Solar', 2, 'renovavel', '["Solar"]'),
  (6,  'ONDAS', 'Ondas', 2, 'renovavel', '["Ondas"]'),
  (7,  'BIOMASSA', 'Biomassa', 2, 'renovavel', '["Biomassa"]'),
  (8,  'BIOMASSA_COGERACAO', 'Cogeração', 3, 'renovavel', null),
  (9,  'BIOMASSA_OUTROS', 'Outros', 3, 'renovavel', null),
  (10, 'PRODUCAO_NAO_RENOVAVEL', 'Produção não renovável', 1, 'nao_renovavel', '["Gás Natural","Outra Térmica","Carvão"]'),
  (11, 'CARVAO', 'Carvão', 2, 'nao_renovavel', '["Carvão"]'),
  (12, 'GAS_NATURAL', 'Gás natural', 2, 'nao_renovavel', '["Gás Natural"]'),
  (13, 'GAS_NATURAL_CICLO_COMBINADO', 'Ciclo combinado', 3, 'nao_renovavel', null),
  (14, 'GAS_NATURAL_COGERACAO', 'Cogeração', 3, 'nao_renovavel', null),
  (15, 'OUTRA_TERMICA', 'Outra térmica', 2, 'nao_renovavel', '["Outra Térmica"]'),
  (16, 'OUTRA_TERMICA_COGERACAO', 'Cogeração', 3, 'nao_renovavel', null),
  (17, 'OUTRA_TERMICA_OUTROS', 'Outros', 3, 'nao_renovavel', null),
  (18, 'PRODUCAO_ARMAZENAMENTO', 'Produção por armazenamento', 1, 'armazenamento', null),
  (19, 'PRODUCAO_BOMBAGEM', 'Produção por bombagem', 2, 'armazenamento', null),
  (20, 'INJECAO_BATERIAS', 'Injeção de baterias', 2, 'armazenamento', '["Injeção de Baterias"]'),
  (21, 'CONSUMO_ARMAZENAMENTO', 'Consumo para armazenamento', 0, 'armazenamento', '["Bombagem","Consumo Baterias"]'),
  (22, 'CONSUMO_BOMBAGEM', 'Bombagem', 1, 'armazenamento', '["Bombagem"]'),
  (23, 'CONSUMO_BATERIAS', 'Baterias', 1, 'armazenamento', '["Consumo Baterias"]'),
  (24, 'SALDO_IMPORTADOR', 'Saldo importador', 0, 'trocas', '["Importação"]'),
  (25, 'IMPORTACAO', 'Importação (valor comercial)', 1, 'trocas', null),
  (26, 'EXPORTACAO', 'Exportação (valor comercial)', 1, 'trocas', null),
  (27, 'CONSUMO', 'Consumo', 0, 'consumo', '["Consumo"]'),
  (28, 'CORRIGIDO_TEMPERATURA', '(corrigido da temperatura)', 1, 'consumo', null);

-- ---------- Quarter-hourly helpers ----------
-- One row per quarter-hour with the Lisbon hour of day read from REN's label (the October clock change repeats 01:00).
create or replace table REN_ELEC_QH_WIDE as
select DAY, IDX, HHMM, to_number(left(HHMM, 2)) HORA,
  sum(iff(SERIE = 'Consumo', MW, 0)) CONSUMO, sum(iff(SERIE = 'Hídrica', MW, 0)) HIDRICA, sum(iff(SERIE = 'Eólica', MW, 0)) EOLICA,
  sum(iff(SERIE = 'Solar', MW, 0)) SOLAR, sum(iff(SERIE = 'Biomassa', MW, 0)) BIOMASSA, sum(iff(SERIE = 'Gás Natural', MW, 0)) GAS,
  sum(iff(SERIE = 'Outra Térmica', MW, 0)) OUTRA, sum(iff(SERIE = 'Carvão', MW, 0)) CARVAO,
  sum(iff(SERIE = 'Bombagem', MW, 0)) BOMBAGEM, sum(iff(SERIE = 'Consumo Baterias', MW, 0)) CARGA_BATERIAS,
  sum(iff(SERIE = 'Injeção de Baterias', MW, 0)) INJECAO_BATERIAS,
  sum(iff(SERIE = 'Importação', MW, 0)) IMPORTACAO, sum(iff(SERIE = 'Exportação', MW, 0)) EXPORTACAO
from REN_ELEC_QH group by 1, 2, 3;

-- The peak of each balance row on each day: the largest quarter-hourly sum of its series, and when it happened.
create or replace table REN_ELEC_PEAKS_DAILY as
with map as (select b.TYPE, f.value::string SERIE from REN_BALANCE_ROWS b, lateral flatten(b.QH_SERIES) f),
s as (
  select q.DAY, q.IDX, q.HHMM, m.TYPE, sum(q.MW) MW
  from REN_ELEC_QH q join map m on m.SERIE = q.SERIE
  group by 1, 2, 3, 4
)
select DAY, TYPE, round(max(MW)) PEAK_MW, max_by(HHMM, MW) PEAK_AT from s group by 1, 2;

-- ---------- Daily balance, long: REN's columns for every day (day, equivalent day last year, month to date) ----------
-- REN compares a day with the same weekday a year earlier (364 days), and the month to date with the same calendar dates.
create or replace table REN_ELEC_BALANCE_DAILY as
with kv as (
  select to_date(r.PERIOD) DAY, f.value:type::string TYPE, f.value:daily_Accumulation::float GWH
  from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f
  where r.ENDPOINT = 'electricity/ElectricityConsumptionSupplyDaily'
), mtd as (
  select DAY, TYPE, GWH, sum(GWH) over (partition by TYPE, date_trunc(month, DAY) order by DAY) MTD_GWH from kv
)
select f.DAY, b.ORD, f.TYPE, f.GWH, p.PEAK_MW, p.PEAK_AT,
  e.GWH EQ_DAY_GWH, f.MTD_GWH, y.MTD_GWH MTD_PREV_GWH
from mtd f join REN_BALANCE_ROWS b on b.TYPE = f.TYPE
left join REN_ELEC_PEAKS_DAILY p on p.DAY = f.DAY and p.TYPE = f.TYPE
left join kv e on e.DAY = dateadd(day, -364, f.DAY) and e.TYPE = f.TYPE
left join mtd y on y.DAY = dateadd(year, -1, f.DAY) and y.TYPE = f.TYPE
where f.DAY >= dateadd(day, -45, (select max(DAY) from kv)) and f.GWH is not null;

-- ---------- Monthly balance, long, since 2011: month, year to date, and the same periods a year earlier ----------
create or replace table REN_ELEC_BALANCE_MONTHLY as
with kv as (
  select to_date(r.PERIOD || '-01') MONTH, f.value:type::string TYPE, f.value:monthly_Accumulation::float GWH
  from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f
  where r.ENDPOINT = 'electricity/ElectricityConsumptionSupplyMonthly'
), peaks as (
  select date_trunc(month, DAY) MONTH, TYPE, max(PEAK_MW) PEAK_MW, max_by(DAY::string || ' ' || PEAK_AT, PEAK_MW) PEAK_AT
  from REN_ELEC_PEAKS_DAILY group by 1, 2
)
select k.MONTH, b.ORD, k.TYPE, k.GWH, p.PEAK_MW, p.PEAK_AT,
  sum(k.GWH) over (partition by k.TYPE, year(k.MONTH) order by k.MONTH) YTD_GWH,
  y.GWH PREV_GWH,
  sum(y.GWH) over (partition by k.TYPE, year(k.MONTH) order by k.MONTH) PREV_YTD_GWH
from kv k join REN_BALANCE_ROWS b on b.TYPE = k.TYPE
left join kv y on y.TYPE = k.TYPE and y.MONTH = dateadd(year, -1, k.MONTH)
left join peaks p on p.MONTH = k.MONTH and p.TYPE = k.TYPE;

-- All-time peaks in the quarter-hourly data (from 2023), the column REN publishes beside the installed power.
create or replace table REN_ELEC_RECORDS as
select TYPE, max(PEAK_MW) RECORD_MW, max_by(DAY, PEAK_MW) RECORD_DAY, max_by(PEAK_AT, PEAK_MW) RECORD_AT
from REN_ELEC_PEAKS_DAILY group by 1;

-- ---------- Flexibility: what pumped storage and batteries did, quarter by quarter, last 45 days ----------
create or replace table REN_ELEC_FLEX_QH as
select DAY, IDX, HHMM, CONSUMO, HIDRICA, BOMBAGEM, CARGA_BATERIAS, INJECAO_BATERIAS, SOLAR, EOLICA, IMPORTACAO, EXPORTACAO
from REN_ELEC_QH_WIDE where DAY >= dateadd(day, -45, (select max(DAY) from REN_ELEC_QH_WIDE));

-- ---------- Daily consumption peak, the input of the peak forecast ----------
create or replace table REN_ELEC_PEAK_DAILY as
select DAY, PEAK_MW, PEAK_AT from REN_ELEC_PEAKS_DAILY where TYPE = 'CONSUMO';

-- ---------- Utilisation of installed power (REN's definition): monthly production / (power x hours in the month) ----------
create or replace table REN_ELEC_UTILISATION as
with prod as (
  select MONTH, TYPE, GWH from REN_ELEC_BALANCE_MONTHLY where TYPE in ('HIDRICA','EOLICA','SOLAR','BIOMASSA','GAS_NATURAL','CARVAO')
), cap as (
  select MONTH, TECH TYPE, MW from REN_CAPACITY_MONTHLY where TECH in ('HIDRICA','EOLICA','SOLAR','BIOMASSA','GAS_NATURAL','CARVAO')
)
select c.MONTH, c.TYPE, c.MW, p.GWH, 24 * day(last_day(c.MONTH)) HOURS,
  round(100 * 1000 * p.GWH / nullif(c.MW * 24 * day(last_day(c.MONTH)), 0), 1) UTIL_PCT
from cap c left join prod p on p.MONTH = c.MONTH and p.TYPE = c.TYPE;

-- ---------- Consumption profile by hour of day: spring working days, by year ----------
create or replace table REN_ELEC_PROFILE_HOURLY as
select year(q.DAY) YEAR, q.HORA, round(avg(q.CONSUMO)) CONSUMO_MW, round(avg(q.SOLAR)) SOLAR_MW, count(distinct q.DAY) DAYS
from REN_ELEC_QH_WIDE q join REN_CALENDAR c on c.DAY = q.DAY
where month(q.DAY) in (4, 5) and c.DOW between 1 and 5 and not c.IS_HOLIDAY
group by 1, 2;

-- ---------- Consumption against temperature: working days, heating and cooling degree days ----------
create or replace table REN_ELEC_TEMP_SENSITIVITY as
with d as (
  select e.DAY, e.CONSUMO_GWH Y, w.TMEAN T, greatest(0, 16 - w.TMEAN) HDD, greatest(0, w.TMEAN - 22) CDD
  from REN_ELEC_DAILY e join REN_WEATHER_DAILY w on w.DAY = e.DAY and w.KIND = 'obs'
  join REN_CALENDAR c on c.DAY = e.DAY
  where c.DOW between 1 and 5 and not c.IS_HOLIDAY and not (month(e.DAY) = 12 and day(e.DAY) >= 24) and not (month(e.DAY) = 1 and day(e.DAY) = 1)
)
select year(DAY) YEAR, round(regr_slope(Y, HDD), 2) GWH_PER_HDD, round(regr_r2(Y, HDD), 2) R2_HDD,
  round(regr_slope(iff(CDD > 0, Y, null), iff(CDD > 0, CDD, null)), 2) GWH_PER_CDD, count(*) DAYS
from d group by 1;

-- Each working day's consumption and temperature, for the scatter beside the slopes (last 12 months).
create or replace table REN_ELEC_TEMP_DAYS as
select e.DAY, e.CONSUMO_GWH, round(w.TMEAN, 1) TMEAN
from REN_ELEC_DAILY e join REN_WEATHER_DAILY w on w.DAY = e.DAY and w.KIND = 'obs'
join REN_CALENDAR c on c.DAY = e.DAY
where c.DOW between 1 and 5 and not c.IS_HOLIDAY and e.DAY > dateadd(day, -365, (select max(DAY) from REN_ELEC_DAILY));

-- ---------- Prices: monthly statistics from the market periods (time-weighted, as REN publishes them) ----------
create or replace table REN_PRICE_MONTHLY_STATS as
-- PT_WEIGHTED weighs each period by the consumption in it (hourly days: the mean of that Lisbon hour); it is our own
-- measure, beside REN's time-weighted average.
with p as (
  select date_trunc(month, q.DAY) MONTH, q.DAY, q.IDX, q.HORA, q.PERIOD_MIN, q.EUR_MWH PT, e.EUR_MWH ES
  from REN_PRICE_QH q join REN_PRICE_QH e on e.DAY = q.DAY and e.IDX = q.IDX and e.ZONE = 'ES'
  where q.ZONE = 'PT'
), cq as (
  select DAY, IDX, CONSUMO from REN_ELEC_QH_WIDE
), ch as (
  select DAY, HORA, avg(CONSUMO) CONSUMO from REN_ELEC_QH_WIDE group by 1, 2
), pc as (
  select p.*, iff(p.PERIOD_MIN = 60, ch.CONSUMO, cq.CONSUMO) CONSUMO
  from p left join cq on p.PERIOD_MIN = 15 and cq.DAY = p.DAY and cq.IDX = p.IDX
  left join ch on p.PERIOD_MIN = 60 and ch.DAY = p.DAY and ch.HORA = p.HORA
)
select p.MONTH,
  round(sum(p.PT * p.PERIOD_MIN) / sum(p.PERIOD_MIN), 2) PT_AVG,
  round(sum(iff(p.CONSUMO is null, 0, p.PT * p.CONSUMO * p.PERIOD_MIN)) / nullif(sum(iff(p.CONSUMO is null, 0, p.CONSUMO * p.PERIOD_MIN)), 0), 2) PT_WEIGHTED,
  round(sum(iff(p.PT <= 0, p.PERIOD_MIN, 0)) / 60, 2) HOURS_ZERO_OR_LESS,
  round(sum(iff(p.PT < 0, p.PERIOD_MIN, 0)) / 60, 2) HOURS_NEGATIVE,
  round(sum(iff(p.PT >= 200, p.PERIOD_MIN, 0)) / 60, 2) HOURS_200_PLUS,
  min(p.PT) PT_MIN, max(p.PT) PT_MAX,
  round(100 * sum(iff(abs(p.PT - p.ES) >= 0.01, p.PERIOD_MIN, 0)) / sum(p.PERIOD_MIN), 1) SPLIT_PCT
from pc p
group by 1;

-- Average price by Lisbon hour of day, by year (hourly market before October 2025, quarter-hours since).
create or replace table REN_PRICE_HOURLY_PROFILE as
select year(DAY) YEAR, HORA, round(sum(EUR_MWH * PERIOD_MIN) / sum(PERIOD_MIN), 2) PT_AVG,
  round(100 * sum(iff(EUR_MWH <= 0, PERIOD_MIN, 0)) / sum(PERIOD_MIN), 1) PCT_ZERO_OR_LESS
from REN_PRICE_QH where ZONE = 'PT' group by 1, 2;

-- Daily price against the renewable share of supply and the Iberian gas price, for the merit-order scatter.
create or replace table REN_PRICE_DRIVERS_DAILY as
select p.DAY, p.PT_AVG, e.RENOVAVEL_PCT, g.EUR_MWH GAS_EUR_MWH
from REN_PRICE_DAILY p join REN_ELEC_DAILY e on e.DAY = p.DAY
left join REN_GAS_PRICE_DAILY g on g.DAY = p.DAY and g.ZONE = 'PT'
where p.DAY >= '2025-01-01';

-- ---------- Interconnection: physical flows by hour of day and by day ----------
create or replace table REN_EXCHANGE_HOURLY_PROFILE as
select year(DAY) YEAR, HORA, round(avg(IMPORTACAO)) IMPORT_MW, round(avg(EXPORTACAO)) EXPORT_MW,
  round(100 * count_if(EXPORTACAO > 0) / count(*)) PCT_EXPORTING
from REN_ELEC_QH_WIDE group by 1, 2;

create or replace table REN_EXCHANGE_DAILY as
select q.DAY, round(sum(q.IMPORTACAO) / 4000, 1) IMPORT_GWH, round(sum(q.EXPORTACAO) / 4000, 1) EXPORT_GWH,
  round(max(q.IMPORTACAO)) IMPORT_PEAK_MW, round(max(q.EXPORTACAO)) EXPORT_PEAK_MW,
  round(100 * count_if(q.EXPORTACAO > 0) / count(*)) PCT_QH_EXPORTING, s.SPLIT_PCT
from REN_ELEC_QH_WIDE q left join REN_PRICE_SPLIT_DAILY s on s.DAY = q.DAY
group by q.DAY, s.SPLIT_PCT;

-- ---------- Checks against REN's own Data Hub pages, as published on 5 December 2026 ----------
-- Balanço diário of 3 December 2026, Balanço mensal of November 2026 (with the historical peaks beside the installed
-- power), and Mercado of November 2026. REN revised 3 December and November on 5 December (the 3 December peaks rose by
-- about 17 MW): the values below are the revised ones, read from the pages and their CSV exports that day. Peaks are compared in MW (tolerance 10 MW: REN's table rounds the 15-minute
-- values it adds); energies in whole GWh, as the API publishes them, so a sum of N rounded months may differ by N GWh.
create or replace view REN_ELEC_CHECKS as
with d as (select * from REN_ELEC_BALANCE_DAILY where DAY = '2026-12-03'),
m as (select * from REN_ELEC_BALANCE_MONTHLY where MONTH = '2026-11-01'),
r as (select * from REN_ELEC_RECORDS),
checks as (
  select 'Balanço diário 03/12 · ponta do consumo (MW)' CHECK_NAME, 9082 EXPECTED, (select PEAK_MW from d where TYPE = 'CONSUMO') ACTUAL, 10 TOL, 'datahub.ren.pt/pt/eletricidade/balanco-diario' SOURCE
  union all select 'Balanço diário 03/12 · ponta da produção total (MW)', 9951, (select PEAK_MW from d where TYPE = 'PRODUCAO_TOTAL'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-diario'
  union all select 'Balanço diário 03/12 · ponta da produção renovável (MW)', 7072, (select PEAK_MW from d where TYPE = 'PRODUCAO_RENOVAVEL'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-diario'
  union all select 'Balanço diário 03/12 · ponta hídrica (MW)', 6010, (select PEAK_MW from d where TYPE = 'HIDRICA'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-diario'
  union all select 'Balanço diário 03/12 · ponta solar (MW)', 2459, (select PEAK_MW from d where TYPE = 'SOLAR'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-diario'
  union all select 'Balanço diário 03/12 · ponta do consumo para armazenamento (MW)', 1726, (select PEAK_MW from d where TYPE = 'CONSUMO_ARMAZENAMENTO'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-diario'
  union all select 'Balanço diário 03/12 · ponta do saldo importador (MW)', 3577, (select PEAK_MW from d where TYPE = 'SALDO_IMPORTADOR'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-diario'
  union all select 'Balanço diário 03/12 · consumo, dia equivalente de 2025 (GWh)', 177, (select EQ_DAY_GWH from d where TYPE = 'CONSUMO'), 0, 'datahub.ren.pt/pt/eletricidade/balanco-diario'
  union all select 'Balanço diário 03/12 · consumo acumulado no mês (GWh)', 487, (select MTD_GWH from d where TYPE = 'CONSUMO'), 0, 'datahub.ren.pt/pt/eletricidade/balanco-diario'
  union all select 'Balanço diário 03/12 · variação mensal do consumo (% x10)', -20, (select round(1000 * (MTD_GWH / MTD_PREV_GWH - 1)) from d where TYPE = 'CONSUMO'), 1, 'datahub.ren.pt/pt/eletricidade/balanco-diario'
  union all select 'Balanço mensal nov · ponta do consumo (MW)', 8894, (select PEAK_MW from m where TYPE = 'CONSUMO'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Balanço mensal nov · ponta da produção total (MW)', 10180, (select PEAK_MW from m where TYPE = 'PRODUCAO_TOTAL'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Balanço mensal nov · ponta eólica (MW)', 4773, (select PEAK_MW from m where TYPE = 'EOLICA'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Balanço mensal nov · ponta do saldo importador (MW)', 5860, (select PEAK_MW from m where TYPE = 'SALDO_IMPORTADOR'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Balanço mensal nov · consumo acumulado 2026 (GWh)', 49400, (select YTD_GWH from m where TYPE = 'CONSUMO'), 11, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Balanço mensal nov · consumo acumulado 2025 (GWh)', 48056, (select PREV_YTD_GWH from m where TYPE = 'CONSUMO'), 0, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Balanço mensal nov · saldo importador acumulado 2026 (GWh)', 11884, (select YTD_GWH from m where TYPE = 'SALDO_IMPORTADOR'), 11, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Ponta histórica do consumo (MW), 20/01/2026 19:45', 10265, (select RECORD_MW from r where TYPE = 'CONSUMO'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Ponta histórica eólica (MW), 19/03/2025 10:15', 5095, (select RECORD_MW from r where TYPE = 'EOLICA'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Ponta histórica solar (MW), 10/08/2026 13:15', 3809, (select RECORD_MW from r where TYPE = 'SOLAR'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Ponta histórica da bombagem (MW), 23/08/2026 13:00', 3093, (select RECORD_MW from r where TYPE = 'CONSUMO_BOMBAGEM'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Ponta histórica da produção total (MW), 26/01/2026 19:30', 12192, (select RECORD_MW from r where TYPE = 'PRODUCAO_TOTAL'), 10, 'datahub.ren.pt/pt/eletricidade/balanco-mensal'
  union all select 'Saldo importador de 2025 (GWh), Caracterização das Interligações', 9291, (select sum(GWH) from REN_ELEC_BALANCE_MONTHLY where TYPE = 'SALDO_IMPORTADOR' and year(MONTH) = 2025), 0, 'mercado.ren.pt · CIRel2025.pdf'
  union all select 'Preço médio de novembro de 2026 em Portugal (€/MWh x100)', 16916, (select round(100 * PT_AVG) from REN_PRICE_MONTHLY_STATS where MONTH = '2026-11-01'), 5, 'datahub.ren.pt/pt/eletricidade/mercado'
  union all select 'Separação de mercados em novembro de 2026 (% x10)', 52, (select round(10 * SPLIT_PCT) from REN_PRICE_MONTHLY_STATS where MONTH = '2026-11-01'), 1, 'datahub.ren.pt/pt/eletricidade/mercado'
)
select *, abs(ACTUAL - EXPECTED) <= TOL PASS from checks;

select CHECK_NAME, EXPECTED, ACTUAL, PASS from REN_ELEC_CHECKS order by PASS, CHECK_NAME;
