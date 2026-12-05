-- REN_INSIGHTS.CORE: typed tables built from the raw Data Hub and Open-Meteo payloads.
-- Electricity shares follow REN's method: each source over renewables + non-renewables + net imports, which reproduces
-- REN's published November 2026 split (66% / 12% / 22%). The last statement checks that and the other published figures.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/03_core.sql
use database REN_INSIGHTS;
use schema CORE;
use warehouse REN_WH;

-- Portuguese month names as the monthly and yearly endpoints spell them.
create or replace function REN_MONTH_NUM(NAME string) returns number as
$$ array_position(lower(NAME)::variant, ['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro']) + 1 $$;

-- ---------- Electricity: daily balance (GWh, as published) ----------
create or replace table REN_ELEC_DAILY as
with kv as (
  select to_date(r.PERIOD) DAY, f.value:type::string T, f.value:daily_Accumulation::float V
  from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f
  where r.ENDPOINT = 'electricity/ElectricityConsumptionSupplyDaily'
), w as (
  select DAY,
    max(iff(T = 'CONSUMO', V, null)) CONSUMO_GWH,
    max(iff(T = 'CORRIGIDO_TEMPERATURA', V, null)) CONSUMO_CORRIGIDO_GWH,
    max(iff(T = 'HIDRICA', V, null)) HIDRICA_GWH,
    max(iff(T = 'EOLICA', V, null)) EOLICA_GWH,
    max(iff(T = 'SOLAR', V, null)) SOLAR_GWH,
    max(iff(T = 'BIOMASSA', V, null)) BIOMASSA_GWH,
    max(iff(T = 'ONDAS', V, null)) ONDAS_GWH,
    max(iff(T = 'GAS_NATURAL', V, null)) GAS_NATURAL_GWH,
    max(iff(T = 'OUTRA_TERMICA', V, null)) OUTRA_TERMICA_GWH,
    max(iff(T = 'PRODUCAO_RENOVAVEL', V, null)) RENOVAVEL_GWH,
    max(iff(T = 'PRODUCAO_NAO_RENOVAVEL', V, null)) NAO_RENOVAVEL_GWH,
    max(iff(T = 'PRODUCAO_TOTAL', V, null)) PRODUCAO_TOTAL_GWH,
    max(iff(T = 'PRODUCAO_ARMAZENAMENTO', V, null)) PRODUCAO_ARMAZENAMENTO_GWH,
    max(iff(T = 'CONSUMO_ARMAZENAMENTO', V, null)) CONSUMO_ARMAZENAMENTO_GWH,
    max(iff(T = 'IMPORTACAO', V, null)) IMPORTACAO_GWH,
    max(iff(T = 'EXPORTACAO', V, null)) EXPORTACAO_GWH,
    max(iff(T = 'SALDO_IMPORTADOR', V, null)) SALDO_IMPORTADOR_GWH
  from kv group by DAY
)
select w.*,
  -- REN's supply base: renewables + non-renewables + net imports (net exports are not supply).
  RENOVAVEL_GWH + NAO_RENOVAVEL_GWH + greatest(coalesce(SALDO_IMPORTADOR_GWH, 0), 0) ABASTECIMENTO_GWH,
  round(100 * RENOVAVEL_GWH / nullif(ABASTECIMENTO_GWH, 0), 1) RENOVAVEL_PCT,
  round(100 * NAO_RENOVAVEL_GWH / nullif(ABASTECIMENTO_GWH, 0), 1) NAO_RENOVAVEL_PCT,
  round(100 * greatest(coalesce(SALDO_IMPORTADOR_GWH, 0), 0) / nullif(ABASTECIMENTO_GWH, 0), 1) SALDO_IMPORTADOR_PCT
from w;

-- ---------- Electricity: quarter-hourly production by source (MW) ----------
create or replace table REN_ELEC_QH as
select to_date(r.PERIOD) DAY, d.index::int IDX, r.PAYLOAD:xAxis:categories[d.index]::string HHMM,
  s.value:name::string SERIE, d.value::float MW
from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD:series) s, lateral flatten(s.value:data) d
where r.ENDPOINT = 'electricity/ElectricityProductionBreakdownDaily';

-- ---------- Electricity: day-ahead prices (EUR/MWh), one row per market period ----------
-- Until 30 September 2025 the market was hourly and the API sends each day's hours twice (the two halves are identical),
-- so only the first half is kept. Those hours are market hours (CET); since 1 October 2025 the 15-minute periods are in
-- Portugal time. HORA is the Lisbon hour of day the period starts in, for hour-of-day profiles across both regimes.
create or replace table REN_PRICE_QH as
with p as (
  select to_date(r.PERIOD) DAY, d.index::int IDX, r.PAYLOAD:xAxis:categories[d.index]::string HHMM,
    s.value:name::string ZONE, d.value::float EUR_MWH, array_size(s.value:data) N
  from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD:series) s, lateral flatten(s.value:data) d
  where r.ENDPOINT = 'electricity/ElectricityMarketPricesDaily'
)
select DAY, IDX, HHMM, ZONE, EUR_MWH,
  iff(DAY < '2025-10-01', 60, 15) PERIOD_MIN,
  iff(DAY < '2025-10-01', mod(IDX + 23, 24), to_number(left(HHMM, 2))) HORA
from p
where DAY >= '2025-10-01' or IDX < N / 2;

create or replace table REN_PRICE_DAILY as
select DAY,
  round(avg(iff(ZONE = 'PT', EUR_MWH, null)), 2) PT_AVG, max(iff(ZONE = 'PT', EUR_MWH, null)) PT_MAX, min(iff(ZONE = 'PT', EUR_MWH, null)) PT_MIN,
  round(avg(iff(ZONE = 'ES', EUR_MWH, null)), 2) ES_AVG,
  count_if(ZONE = 'PT' and EUR_MWH is not null) PT_POINTS
from REN_PRICE_QH group by DAY;

-- Share of quarter-hours where Portugal and Spain cleared at different prices (market splitting).
create or replace table REN_PRICE_SPLIT_DAILY as
select p.DAY, count(*) QH, count_if(abs(p.EUR_MWH - e.EUR_MWH) >= 0.01) QH_SPLIT, round(100 * QH_SPLIT / nullif(QH, 0), 1) SPLIT_PCT,
  round(avg(p.EUR_MWH - e.EUR_MWH), 2) SPREAD_AVG
from REN_PRICE_QH p join REN_PRICE_QH e on e.DAY = p.DAY and e.IDX = p.IDX and e.ZONE = 'ES'
where p.ZONE = 'PT' and p.EUR_MWH is not null and e.EUR_MWH is not null
group by p.DAY;

-- ---------- Electricity: monthly balance, consumption evolution, capacity, prices ----------
create or replace table REN_ELEC_MONTHLY as
with kv as (
  select to_date(r.PERIOD || '-01') MONTH, f.value:type::string T, f.value:monthly_Accumulation::float V
  from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f
  where r.ENDPOINT = 'electricity/ElectricityConsumptionSupplyMonthly'
), w as (
  select MONTH,
    max(iff(T = 'CONSUMO', V, null)) CONSUMO_GWH,
    max(iff(T = 'HIDRICA', V, null)) HIDRICA_GWH,
    max(iff(T = 'EOLICA', V, null)) EOLICA_GWH,
    max(iff(T = 'SOLAR', V, null)) SOLAR_GWH,
    max(iff(T = 'BIOMASSA', V, null)) BIOMASSA_GWH,
    max(iff(T = 'ONDAS', V, null)) ONDAS_GWH,
    max(iff(T = 'GAS_NATURAL', V, null)) GAS_NATURAL_GWH,
    max(iff(T = 'OUTRA_TERMICA', V, null)) OUTRA_TERMICA_GWH,
    max(iff(T = 'PRODUCAO_RENOVAVEL', V, null)) RENOVAVEL_GWH,
    max(iff(T = 'PRODUCAO_NAO_RENOVAVEL', V, null)) NAO_RENOVAVEL_GWH,
    max(iff(T = 'IMPORTACAO', V, null)) IMPORTACAO_GWH,
    max(iff(T = 'EXPORTACAO', V, null)) EXPORTACAO_GWH,
    max(iff(T = 'SALDO_IMPORTADOR', V, null)) SALDO_IMPORTADOR_GWH
  from kv group by MONTH
)
select w.*,
  RENOVAVEL_GWH + NAO_RENOVAVEL_GWH + greatest(coalesce(SALDO_IMPORTADOR_GWH, 0), 0) ABASTECIMENTO_GWH,
  round(100 * RENOVAVEL_GWH / nullif(ABASTECIMENTO_GWH, 0), 1) RENOVAVEL_PCT,
  round(100 * NAO_RENOVAVEL_GWH / nullif(ABASTECIMENTO_GWH, 0), 1) NAO_RENOVAVEL_PCT,
  round(100 * greatest(coalesce(SALDO_IMPORTADOR_GWH, 0), 0) / nullif(ABASTECIMENTO_GWH, 0), 1) SALDO_IMPORTADOR_PCT
from w;

-- REN's own monthly consumption evolution: year on year, and corrected for temperature and working days (CTWD).
-- The payload for year Y lists 24 months, Y-1 first: keep the second half, so each month comes from its own year.
create or replace table REN_ELEC_CONSUMO_MENSAL as
select date_from_parts(r.PERIOD::int, REN_MONTH_NUM(f.value:type::string), 1) MONTH,
  f.value:consumption::float CONSUMO_GWH,
  f.value:monthEvol::float VAR_MES_PCT, f.value:monthEvolCTWD::float VAR_MES_CTWD_PCT,
  f.value:yearEvol::float VAR_ANO_PCT, f.value:yearEvolCTWD::float VAR_ANO_CTWD_PCT,
  f.value:twelveMonthEvol::float VAR_12M_PCT, f.value:twelveMonthEvolCTWD::float VAR_12M_CTWD_PCT
from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f
where r.ENDPOINT = 'electricity/ElectricityConsumptionVariationYearly'
  and (array_size(r.PAYLOAD) <= 12 or f.index >= array_size(r.PAYLOAD) - 12);

create or replace table REN_CAPACITY_MONTHLY as
select to_date(r.PERIOD || '-01') MONTH, f.value:type::string TECH, f.value:monthly_Accumulation::float MW
from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f
where r.ENDPOINT = 'electricity/ElectricityInstalledPowerMonthly' and f.value:monthly_Accumulation is not null and f.value:type::string <> 'CONSUMO';

create or replace table REN_PRICE_MONTHLY as
select to_date(r.PERIOD || '-01') MONTH,
  get(f.value:PT, 'Preço Médio')::float PT_AVG, get(f.value:PT, 'Fora Vazio')::float PT_FORA_VAZIO, get(f.value:PT, 'Vazio')::float PT_VAZIO,
  get(f.value:ES, 'Preço Médio')::float ES_AVG,
  get(f.value, 'Separação de mercados [%]')::float SPLIT_PCT,
  get(get(f.value, 'Capacidade [MW]'), 'Importação')::float CAP_IMPORT_MW,
  get(get(f.value, 'Capacidade [MW]'), 'Exportação')::float CAP_EXPORT_MW
from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f
where r.ENDPOINT = 'electricity/ElectricityMarketPricesMonthly';

-- ---------- Gas: daily consumption, transmission network, Sines LNG terminal, Carriço storage (GWh) ----------
create or replace table REN_GAS_DAILY as
with cons as (
  select to_date(r.PERIOD) DAY,
    max(iff(f.value:type = 'CONSUMO_TOTAL', f.value:daily_Accumulation::float, null)) CONSUMO_GWH,
    max(iff(f.value:type = 'MERCADO_ELETRICO', f.value:daily_Accumulation::float, null)) MERCADO_ELETRICO_GWH,
    max(iff(f.value:type = 'MERCADO_CONVENCIONAL', f.value:daily_Accumulation::float, null)) MERCADO_CONVENCIONAL_GWH,
    max(iff(f.value:type = 'REDE_DISTRIBUICAO', f.value:daily_Accumulation::float, null)) REDE_DISTRIBUICAO_GWH,
    max(iff(f.value:type = 'CLIENTES_AP', f.value:daily_Accumulation::float, null)) CLIENTES_AP_GWH,
    max(iff(f.value:type = 'UAG', f.value:daily_Accumulation::float, null)) UAG_GWH
  from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f
  where r.ENDPOINT = 'gas/GasConsumptionSupplyDaily' group by 1
), rntg as (
  select to_date(r.PERIOD) DAY,
    -- The Data Hub writes 0 for the gas in the network on a few days a year since 2023: a network holding no gas is
    -- impossible (it never falls below 248 GWh on any other day since 2010), so a zero is a missing value.
    max(nullif(r.PAYLOAD:"Existências":daily_Accumulation::float, 0)) RNTG_EXISTENCIAS_GWH,
    max(iff(f.value:type = 'ENTRADAS_TGNL', f.value:daily_Accumulation::float, null)) RNTG_ENTRADA_TGNL_GWH,
    max(iff(f.value:type = 'ENTRADAS_INTERLIGACOES', f.value:daily_Accumulation::float, null)) RNTG_ENTRADA_INTERLIGACOES_GWH,
    max(iff(f.value:type = 'ENTRADAS_ARMAZENAMENTO_SUBTERRANEO', f.value:daily_Accumulation::float, null)) RNTG_ENTRADA_ARMAZENAMENTO_GWH,
    max(iff(f.value:type = 'SAIDAS_GRMS', f.value:daily_Accumulation::float, null)) RNTG_SAIDA_GRMS_GWH,
    max(iff(f.value:type = 'SAIDAS_INTERLIGACOES', f.value:daily_Accumulation::float, null)) RNTG_SAIDA_INTERLIGACOES_GWH,
    max(iff(f.value:type = 'SAIDAS_ARMAZENAMENTO_SUBTERRANEO', f.value:daily_Accumulation::float, null)) RNTG_SAIDA_ARMAZENAMENTO_GWH
  from RAW.REN_DATAHUB r, lateral flatten(array_cat(r.PAYLOAD:"Entradas":details, r.PAYLOAD:"Saídas":details)) f
  where r.ENDPOINT = 'gas/GasRNTGBalanceDaily' group by 1
), gnl as (
  select to_date(r.PERIOD) DAY,
    max(r.PAYLOAD:"Existências":data:daily_Accumulation::float) GNL_EXISTENCIAS_GWH,
    max(r.PAYLOAD:"Existências":additionalDetails[0]:daily_Accumulation::float) GNL_EXISTENCIAS_PCT,
    max(iff(f.value:type = 'ENTRADAS_NAVIOS', f.value:daily_Accumulation::float, null)) GNL_DESCARGA_NAVIOS_GWH,
    max(iff(f.value:type = 'SAIDAS_RNTG', f.value:daily_Accumulation::float, null)) GNL_EMISSAO_RNTG_GWH,
    max(iff(f.value:type = 'SAIDAS_NAVIOS', f.value:daily_Accumulation::float, null)) GNL_CARGA_NAVIOS_GWH,
    max(iff(f.value:type = 'SAIDAS_CISTERNAS', f.value:daily_Accumulation::float, null)) GNL_CISTERNAS_GWH
  from RAW.REN_DATAHUB r, lateral flatten(array_cat(r.PAYLOAD:"Entradas":details, r.PAYLOAD:"Saídas":details)) f
  where r.ENDPOINT = 'gas/GasLNGTerminalBalanceDaily' group by 1
), arm as (
  select to_date(r.PERIOD) DAY,
    max(r.PAYLOAD:"Existências":data:daily_Accumulation::float) ARM_EXISTENCIAS_GWH,
    max(r.PAYLOAD:"Existências":additionalDetails[0]:daily_Accumulation::float) ARM_EXISTENCIAS_PCT,
    max(iff(f.value:type = 'INJECAO', f.value:daily_Accumulation::float, null)) ARM_INJECAO_GWH,
    max(iff(f.value:type = 'EXTRACAO', f.value:daily_Accumulation::float, null)) ARM_EXTRACAO_GWH
  from RAW.REN_DATAHUB r, lateral flatten(array_cat(r.PAYLOAD:"Entradas":details, r.PAYLOAD:"Saídas":details)) f
  where r.ENDPOINT = 'gas/GasUndergroundStorageBalanceDaily' group by 1
)
select c.*, rntg.* exclude DAY, gnl.* exclude DAY, arm.* exclude DAY
from cons c
left join rntg using (DAY)
left join gnl using (DAY)
left join arm using (DAY);

-- ---------- Gas: monthly consumption evolution, supply origin, prices ----------
create or replace table REN_GAS_MENSAL as
select date_from_parts(r.PERIOD::int, REN_MONTH_NUM(f.value:tipo::string), 1) MONTH,
  f.value:consumo::float CONSUMO_GWH, f.value:convencional::float CONVENCIONAL_GWH, f.value:electricity::float ELETRICO_GWH,
  f.value:evolConsumoMensal::float VAR_MES_PCT, f.value:evolConsumoAnual::float VAR_ANO_PCT, f.value:evolConsumo12Meses::float VAR_12M_PCT,
  f.value:evolConvencionalMensal::float VAR_MES_CONVENCIONAL_PCT, f.value:evolConvencionalAnual::float VAR_ANO_CONVENCIONAL_PCT,
  f.value:evolEletricaMensal::float VAR_MES_ELETRICO_PCT, f.value:evolEletricaAnual::float VAR_ANO_ELETRICO_PCT
from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f
where r.ENDPOINT = 'gas/GasConsumptionVariationYearly'
  and (array_size(r.PAYLOAD) <= 12 or f.index >= array_size(r.PAYLOAD) - 12);

create or replace table REN_GAS_ORIGEM_MENSAL as
select to_date(r.PERIOD || '-01') MONTH, r.PAYLOAD:Total::float APROVISIONAMENTO_GWH, f.key::string ORIGEM, f.value::float PCT
from RAW.REN_DATAHUB r, lateral flatten(get(r.PAYLOAD, 'Breakdown (%)')) f
where r.ENDPOINT = 'gas/GasBreakdownOfSupplyMonthly';

create or replace table REN_GAS_PRICE_DAILY as
select dateadd(day, d.index, to_date(r.PERIOD || '-01')) DAY, s.value:name::string ZONE, d.value::float EUR_MWH
from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD:series) s, lateral flatten(s.value:data) d
where r.ENDPOINT = 'gas/GasMarketPricesDaily' and d.value is not null;

-- ---------- Weather and calendar ----------
-- Population-weighted temperature: Lisbon and Porto metropolitan areas, 60/40.
create or replace table REN_WEATHER_DAILY as
select DAY,
  round(sum(TMEAN * iff(CITY = 'Lisboa', 0.6, 0.4)), 2) TMEAN,
  round(sum(TMIN * iff(CITY = 'Lisboa', 0.6, 0.4)), 2) TMIN,
  round(sum(TMAX * iff(CITY = 'Lisboa', 0.6, 0.4)), 2) TMAX,
  iff(count_if(KIND = 'fc') > 0, 'fc', 'obs') KIND
from RAW.REN_WEATHER group by DAY having count(*) = 2;

-- Portuguese national holidays, 2010-2027 (Easter-based ones from each year's Easter Sunday). Corpo de Deus, 5 October,
-- 1 November and 1 December were suspended from 2013 to 2015 (Lei 23/2012) and restored in 2016 (Lei 8/2016).
create or replace table REN_HOLIDAYS as
with easter(Y, E) as (select * from values (2010, '2010-04-04'::date), (2011, '2011-04-24'::date), (2012, '2012-04-08'::date),
  (2013, '2013-03-31'::date), (2014, '2014-04-20'::date), (2015, '2015-04-05'::date), (2016, '2016-03-27'::date), (2017, '2017-04-16'::date),
  (2018, '2018-04-01'::date), (2019, '2019-04-21'::date), (2020, '2020-04-12'::date), (2021, '2021-04-04'::date), (2022, '2022-04-17'::date),
  (2023, '2023-04-09'::date), (2024, '2024-03-31'::date), (2025, '2025-04-20'::date), (2026, '2026-04-05'::date), (2027, '2027-03-28'::date)),
fixed(MD, NAME) as (select * from values
  ('01-01', 'Ano Novo'), ('04-25', 'Dia da Liberdade'), ('05-01', 'Dia do Trabalhador'), ('06-10', 'Dia de Portugal'),
  ('08-15', 'Assunção de Nossa Senhora'), ('10-05', 'Implantação da República'), ('11-01', 'Dia de Todos os Santos'),
  ('12-01', 'Restauração da Independência'), ('12-08', 'Imaculada Conceição'), ('12-25', 'Natal'))
select to_date(Y || '-' || MD) DAY, NAME from easter, fixed
where not (Y between 2013 and 2015 and MD in ('10-05', '11-01', '12-01'))
union all select dateadd(day, -2, E), 'Sexta-feira Santa' from easter
union all select E, 'Domingo de Páscoa' from easter
union all select dateadd(day, 60, E), 'Corpo de Deus' from easter where Y not between 2013 and 2015;

create or replace table REN_CALENDAR as
with d as (select dateadd(day, seq4(), '2023-01-01'::date) DAY from table(generator(rowcount => 1900)))
select d.DAY, dayofweekiso(d.DAY) DOW, h.NAME HOLIDAY, h.NAME is not null IS_HOLIDAY,
  dayofweekiso(d.DAY) >= 6 or h.NAME is not null IS_NON_WORKING
from d left join REN_HOLIDAYS h on h.DAY = d.DAY
where d.DAY <= dateadd(day, 60, current_date());

-- ---------- Checks against REN's published figures (press release of 2 Dec 2026, from REN's own statistics) ----------
-- TOL is in the check's own unit. The press release gave +3,9% for November corrected; REN's live statistics now say
-- +3,8%, and the portal shows the live figure, so that one check allows the 0,1-point revision.
create or replace view REN_CHECKS as
with nov as (select * from REN_ELEC_MONTHLY where MONTH = '2026-11-01'),
ytd as (
  select sum(RENOVAVEL_GWH) R, sum(NAO_RENOVAVEL_GWH) N, sum(greatest(SALDO_IMPORTADOR_GWH, 0)) S, sum(EOLICA_GWH) EO, sum(HIDRICA_GWH) HI,
    sum(SOLAR_GWH) SO, sum(BIOMASSA_GWH) BI, sum(GAS_NATURAL_GWH) GN
  from REN_ELEC_MONTHLY where MONTH between '2026-01-01' and '2026-11-01'
),
c as (select * from REN_ELEC_CONSUMO_MENSAL where MONTH = '2026-11-01'),
g as (select * from REN_GAS_MENSAL where MONTH = '2026-11-01'),
checks as (
  select 'Nov renováveis %' CHECK_NAME, 66 EXPECTED, round((select RENOVAVEL_PCT from nov)) ACTUAL, 0 TOL
  union all select 'Nov não renováveis %', 12, round((select NAO_RENOVAVEL_PCT from nov)), 0
  union all select 'Nov saldo importador %', 22, round((select SALDO_IMPORTADOR_PCT from nov)), 0
  union all select 'Jan-Nov renováveis %', 63, round(100 * (select R / (R + N + S) from ytd)), 0
  union all select 'Jan-Nov eólica %', 23, round(100 * (select EO / (R + N + S) from ytd)), 0
  union all select 'Jan-Nov hídrica %', 22, round(100 * (select HI / (R + N + S) from ytd)), 0
  union all select 'Jan-Nov solar %', 13, round(100 * (select SO / (R + N + S) from ytd)), 0
  union all select 'Jan-Nov biomassa %', 5, round(100 * (select BI / (R + N + S) from ytd)), 0
  union all select 'Jan-Nov gás natural %', 13, round(100 * (select GN / (R + N + S) from ytd)), 0
  union all select 'Jan-Nov saldo importador %', 24, round(100 * (select S / (R + N + S) from ytd)), 0
  -- REN revised November on 5 December 2026: +1,7% became +1,6%.
  union all select 'Nov consumo var. homóloga % x10', 16, round(10 * (select VAR_MES_PCT from c)), 0
  union all select 'Nov consumo var. corrigida % x10', 39, round(10 * (select VAR_MES_CTWD_PCT from c)), 1
  union all select 'Jan-Nov consumo var. % x10', 28, round(10 * (select VAR_ANO_PCT from c)), 0
  union all select 'Jan-Nov consumo var. corrigida % x10', 26, round(10 * (select VAR_ANO_CTWD_PCT from c)), 0
  union all select 'Nov gás var. homóloga %', -12, round((select VAR_MES_PCT from g)), 0
  union all select 'Jan-Nov gás var. % x10', -28, round(10 * (select VAR_ANO_PCT from g)), 0
)
select *, abs(ACTUAL - EXPECTED) <= TOL PASS from checks;
