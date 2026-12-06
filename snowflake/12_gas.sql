-- REN_INSIGHTS.CORE, part 4: the tables behind the Gás pages. Gestão do sistema de gás is built from REN's public Data
-- Hub (the API since January 2010, the hourly consumption by segment since 2014, and the site's monthly tables, which
-- carry REN's own peaks, year-to-date totals and variations), from ENTSOG's Transparency Platform (daily flows at the
-- VIP Ibérico, Sines and Carriço, with each point's firm technical capacity) and from MIBGAS's yearly files (the
-- Portuguese zone of the Iberian gas market). REN_GAS_CHECKS compares what is calculated here with what REN publishes.
-- Run after 03_core.sql: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/12_gas.sql
use database REN_INSIGHTS;
use schema CORE;
use warehouse REN_WH;

-- ---------- REN's monthly tables, as the Data Hub site exports them ----------
-- One row per table line, numbered as REN prints them. The month is the export's own (the site names it in its header,
-- "nov 26"). GRUPO is the last ENTRADAS / SAÍDAS / EXISTÊNCIAS heading above the line, which keeps apart the two
-- "Interligações" and "Armazenamento Subterrâneo" lines of the transmission table and the two "Navios" lines of the LNG one.
create or replace table REN_GAS_PUBLISHED_MONTHLY as
with l as (
  select c.MODEL_ID, to_date(c.PERIOD || '-01') MONTH, f.index LINE, split(f.value::string, ',') C
  from RAW.REN_DATAHUB_CSV c, lateral flatten(split(replace(c.BODY, '\r', ''), '\n')) f
  where c.MODEL_ID in (2642, 3189, 3190, 2644, 2648) and f.value::string <> ''
)
select MODEL_ID, MONTH, LINE,
  last_value(iff(trim(C[0]::string) in ('ENTRADAS', 'SAÍDAS', 'EXISTÊNCIAS'), trim(C[0]::string), null)) ignore nulls
    over (partition by MODEL_ID, MONTH order by LINE rows between unbounded preceding and current row) GRUPO,
  trim(C[0]::string) LABEL,
  try_to_double(C[1]::string) V1, try_to_double(C[2]::string) V2, try_to_double(C[3]::string) V3,
  try_to_double(C[4]::string) V4, try_to_double(C[5]::string) V5, try_to_double(C[6]::string) V6
from l where LINE > 0;

-- ---------- Hourly consumption by segment over the gas day (05:00 to 05:00, Lisbon time), MW ----------
-- The gas day is named by the date it starts on; days of the clock change have 23 or 25 hours. A day only counts when
-- REN published all its hours (the series start on 31 December 2013 with five hours, and 30-31 October 2015 is split).
create or replace table REN_GAS_HOURLY as
with full_days as (
  select to_date(PERIOD) DAY from RAW.REN_DATAHUB
  where ENDPOINT = 'gas/GasConsumptionBreakdownDaily' and array_size(PAYLOAD:series[0]:data) between 23 and 25
),
h as (
  select to_date(r.PERIOD) DAY, d.index I, r.PAYLOAD:xAxis:categories[d.index]::string HORA, s.value:name::string SERIE, d.value::float MW
  from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD:series) s, lateral flatten(s.value:data) d
  where r.ENDPOINT = 'gas/GasConsumptionBreakdownDaily'
)
select h.DAY, h.I, max(h.HORA) HORA,
  max(iff(SERIE = 'Consumo', MW, null)) TOTAL_MW,
  max(iff(SERIE = 'Mercado Elétrico', MW, null)) ELETRICO_MW,
  max(iff(SERIE = 'GRMS - Distribuição', MW, null)) DISTRIBUICAO_MW,
  max(iff(SERIE = 'AP - Clientes Alta Pressão', MW, null)) AP_MW,
  max(iff(SERIE like 'UAG%', MW, null)) UAG_MW
from h join full_days f on f.DAY = h.DAY
group by h.DAY, h.I;

-- The day's peak hour: the hour of the largest total, and each segment's own largest hour (ties: the first hour).
create or replace table REN_GAS_PEAKS_DAILY as
select DAY, max(TOTAL_MW) PEAK_MW, min_by(HORA, iff(TOTAL_MW = PK, I, 99)) PEAK_HORA,
  max(ELETRICO_MW) ELETRICO_PEAK_MW, max(DISTRIBUICAO_MW) DISTRIBUICAO_PEAK_MW, max(AP_MW) AP_PEAK_MW, count(*) HOURS
from (select h.*, max(TOTAL_MW) over (partition by DAY) PK from REN_GAS_HOURLY h)
group by DAY;

-- The average gas day of each year, hour by hour (the 25th hour of October's clock change folds into its label).
create or replace table REN_GAS_PROFILE_HOURLY as
select year(DAY) YEAR, HORA, min(I) ORD, round(avg(TOTAL_MW)) TOTAL_MW, round(avg(ELETRICO_MW)) ELETRICO_MW,
  round(avg(DISTRIBUICAO_MW)) DISTRIBUICAO_MW, round(avg(AP_MW)) AP_MW, round(avg(UAG_MW)) UAG_MW, count(*) DAYS
from REN_GAS_HOURLY group by 1, 2;

-- ---------- The daily balance of the transmission network (GWh), with REN's comparisons ----------
-- The equivalent day is 364 days back (the same weekday), as REN compares it on the Data Hub. ENTRADAS and SAÍDAS add
-- what REN lists under each; the difference is the change of the gas held in the pipelines (linepack).
create or replace table REN_GAS_BALANCE_DAILY as
select g.DAY,
  g.CONSUMO_GWH, g.MERCADO_ELETRICO_GWH, g.MERCADO_CONVENCIONAL_GWH, g.REDE_DISTRIBUICAO_GWH, g.CLIENTES_AP_GWH, g.UAG_GWH,
  g.RNTG_ENTRADA_TGNL_GWH, g.RNTG_ENTRADA_INTERLIGACOES_GWH, g.RNTG_ENTRADA_ARMAZENAMENTO_GWH,
  g.RNTG_ENTRADA_TGNL_GWH + g.RNTG_ENTRADA_INTERLIGACOES_GWH + g.RNTG_ENTRADA_ARMAZENAMENTO_GWH ENTRADAS_GWH,
  g.RNTG_SAIDA_GRMS_GWH, g.RNTG_SAIDA_INTERLIGACOES_GWH, g.RNTG_SAIDA_ARMAZENAMENTO_GWH,
  g.RNTG_SAIDA_GRMS_GWH + g.RNTG_SAIDA_INTERLIGACOES_GWH + g.RNTG_SAIDA_ARMAZENAMENTO_GWH SAIDAS_GWH,
  g.RNTG_EXISTENCIAS_GWH,
  e.CONSUMO_GWH EQ_CONSUMO_GWH, e.MERCADO_ELETRICO_GWH EQ_ELETRICO_GWH, e.MERCADO_CONVENCIONAL_GWH EQ_CONVENCIONAL_GWH,
  sum(g.CONSUMO_GWH) over (partition by date_trunc(month, g.DAY) order by g.DAY) MTD_GWH,
  p.PEAK_MW, p.PEAK_HORA, p.ELETRICO_PEAK_MW, p.DISTRIBUICAO_PEAK_MW, p.AP_PEAK_MW
from REN_GAS_DAILY g
left join REN_GAS_DAILY e on e.DAY = dateadd(day, -364, g.DAY)
left join REN_GAS_PEAKS_DAILY p on p.DAY = g.DAY;

-- Month to date, against the same calendar days of the month a year earlier.
create or replace view REN_GAS_MTD as
select b.DAY, b.MTD_GWH, p.MTD_GWH MTD_PREV_GWH
from REN_GAS_BALANCE_DAILY b left join REN_GAS_BALANCE_DAILY p on p.DAY = dateadd(year, -1, b.DAY);

-- ---------- Monthly: consumption by segment, the transmission balance and the month's peak hour (GWh, MW) ----------
create or replace table REN_GAS_MONTHLY as
with cons as (
  select to_date(r.PERIOD || '-01') MONTH,
    max(iff(f.value:type = 'CONSUMO_TOTAL', f.value:monthly_Accumulation::float, null)) CONSUMO_GWH,
    max(iff(f.value:type = 'MERCADO_ELETRICO', f.value:monthly_Accumulation::float, null)) ELETRICO_GWH,
    max(iff(f.value:type = 'MERCADO_CONVENCIONAL', f.value:monthly_Accumulation::float, null)) CONVENCIONAL_GWH,
    max(iff(f.value:type = 'REDE_DISTRIBUICAO', f.value:monthly_Accumulation::float, null)) DISTRIBUICAO_GWH,
    max(iff(f.value:type = 'CLIENTES_AP', f.value:monthly_Accumulation::float, null)) AP_GWH,
    max(iff(f.value:type = 'UAG', f.value:monthly_Accumulation::float, null)) UAG_GWH
  from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f where r.ENDPOINT = 'gas/GasConsumptionSupplyMonthly' group by 1
),
rntg as (
  select to_date(r.PERIOD || '-01') MONTH,
    max(iff(f.value:type = 'ENTRADAS_TGNL', f.value:monthly_Accumulation::float, null)) ENTRADA_TGNL_GWH,
    max(iff(f.value:type = 'ENTRADAS_INTERLIGACOES', f.value:monthly_Accumulation::float, null)) ENTRADA_INTERLIGACOES_GWH,
    max(iff(f.value:type = 'ENTRADAS_ARMAZENAMENTO_SUBTERRANEO', f.value:monthly_Accumulation::float, null)) ENTRADA_ARMAZENAMENTO_GWH,
    max(iff(f.value:type = 'SAIDAS_GRMS', f.value:monthly_Accumulation::float, null)) SAIDA_GRMS_GWH,
    max(iff(f.value:type = 'SAIDAS_INTERLIGACOES', f.value:monthly_Accumulation::float, null)) SAIDA_INTERLIGACOES_GWH,
    max(iff(f.value:type = 'SAIDAS_ARMAZENAMENTO_SUBTERRANEO', f.value:monthly_Accumulation::float, null)) SAIDA_ARMAZENAMENTO_GWH
  from RAW.REN_DATAHUB r, lateral flatten(array_cat(r.PAYLOAD:"Entradas":details, r.PAYLOAD:"Saídas":details)) f
  where r.ENDPOINT = 'gas/GasRNTGBalanceMonthly' group by 1
),
pk as (
  select date_trunc(month, DAY) MONTH, max(PEAK_MW) PEAK_MW, max_by(DAY, PEAK_MW) PEAK_DAY from REN_GAS_PEAKS_DAILY group by 1
)
select c.*, r.ENTRADA_TGNL_GWH, r.ENTRADA_INTERLIGACOES_GWH, r.ENTRADA_ARMAZENAMENTO_GWH,
  r.ENTRADA_TGNL_GWH + r.ENTRADA_INTERLIGACOES_GWH + r.ENTRADA_ARMAZENAMENTO_GWH ENTRADAS_GWH,
  r.SAIDA_GRMS_GWH, r.SAIDA_INTERLIGACOES_GWH, r.SAIDA_ARMAZENAMENTO_GWH,
  r.SAIDA_GRMS_GWH + r.SAIDA_INTERLIGACOES_GWH + r.SAIDA_ARMAZENAMENTO_GWH SAIDAS_GWH,
  pk.PEAK_MW, pk.PEAK_DAY
from cons c left join rntg r using (MONTH) left join pk using (MONTH);

-- Supply by origin each month (REN's breakdown of the gas that entered the system), as shares of the month's total.
create or replace table REN_GAS_ORIGIN_MONTHLY as
select MONTH, APROVISIONAMENTO_GWH, ORIGEM, PCT, round(APROVISIONAMENTO_GWH * PCT / 100) GWH
from REN_GAS_ORIGEM_MENSAL where PCT > 0;

-- ---------- Yearly consumption by segment, complete years and the current year to date (GWh) ----------
create or replace table REN_GAS_YEARLY as
select year(MONTH) YEAR, count(*) MONTHS, sum(CONSUMO_GWH) CONSUMO_GWH, sum(ELETRICO_GWH) ELETRICO_GWH, sum(CONVENCIONAL_GWH) CONVENCIONAL_GWH,
  sum(DISTRIBUICAO_GWH) DISTRIBUICAO_GWH, sum(AP_GWH) AP_GWH, sum(UAG_GWH) UAG_GWH,
  sum(ENTRADA_TGNL_GWH) ENTRADA_TGNL_GWH, sum(ENTRADA_INTERLIGACOES_GWH) ENTRADA_INTERLIGACOES_GWH, sum(SAIDA_INTERLIGACOES_GWH) SAIDA_INTERLIGACOES_GWH
from REN_GAS_MONTHLY group by 1;

-- ---------- Records since the series began, as REN defines them (with ties) ----------
-- REN's "consumo máximo diário" leaves out the autonomous gasification units (UAG), supplied by truck from Sines, not
-- through the transmission network: consumption less UAG gives REN's day and value for 2021 to 2025 (Dados Técnicos 2025).
-- The peak hour is the largest hourly total (10 685,6 MW on 20 January 2025 is REN's 10,7 GWh from 19h to 20h).
create or replace table REN_GAS_RECORDS as
with d as (select DAY, CONSUMO_GWH - UAG_GWH REDE_GWH, MERCADO_ELETRICO_GWH, MERCADO_CONVENCIONAL_GWH from REN_GAS_DAILY),
h as (select * from REN_GAS_HOURLY)
select 'CONSUMO_DIA' KIND, 'GWh' UNIT, max(REDE_GWH) VALUE,
  (select listagg(DAY::string, ',') within group (order by DAY) from d where REDE_GWH = (select max(REDE_GWH) from d)) DAYS, min(DAY) SINCE
from d
union all
select 'ELETRICO_DIA', 'GWh', max(MERCADO_ELETRICO_GWH),
  (select listagg(DAY::string, ',') within group (order by DAY) from d where MERCADO_ELETRICO_GWH = (select max(MERCADO_ELETRICO_GWH) from d)), min(DAY)
from d
union all
select 'CONVENCIONAL_DIA', 'GWh', max(MERCADO_CONVENCIONAL_GWH),
  (select listagg(DAY::string, ',') within group (order by DAY) from d where MERCADO_CONVENCIONAL_GWH = (select max(MERCADO_CONVENCIONAL_GWH) from d)), min(DAY)
from d
union all
select 'PONTA_HORA', 'MW', max(TOTAL_MW),
  (select listagg(DAY::string || ' ' || HORA, ',') within group (order by DAY) from h where TOTAL_MW = (select max(TOTAL_MW) from h)), min(DAY)
from h;

-- The year's day of largest consumption and its largest hour, as REN lists them each year.
create or replace table REN_GAS_YEAR_PEAKS as
with d as (
  select year(DAY) YEAR, max(CONSUMO_GWH - UAG_GWH) DIA_MAXIMO_GWH, max_by(DAY, CONSUMO_GWH - UAG_GWH) DIA_MAXIMO
  from REN_GAS_DAILY group by 1
),
h as (
  select year(DAY) YEAR, max(TOTAL_MW) PONTA_MW, max_by(DAY, TOTAL_MW) PONTA_DIA, max_by(HORA, TOTAL_MW) PONTA_HORA
  from REN_GAS_HOURLY group by 1
)
select d.YEAR, d.DIA_MAXIMO_GWH, d.DIA_MAXIMO, h.PONTA_MW, h.PONTA_DIA, h.PONTA_HORA
from d left join h using (YEAR);

-- ---------- REN's published variations of gas consumption, by month (since 2014) ----------
-- Month on the same month of the year before, year to date, and the last 12 months, for the total and both segments.
create or replace table REN_GAS_VARIATIONS as
select date_from_parts(r.PERIOD::int, REN_MONTH_NUM(f.value:tipo::string), 1) MONTH,
  f.value:consumo::float CONSUMO_GWH, f.value:convencional::float CONVENCIONAL_GWH, f.value:electricity::float ELETRICO_GWH,
  f.value:evolConsumoMensal::float VAR_MES_PCT, f.value:evolConsumoAnual::float VAR_ANO_PCT, f.value:evolConsumo12Meses::float VAR_12M_PCT,
  f.value:evolConvencionalMensal::float CONV_VAR_MES_PCT, f.value:evolConvencionalAnual::float CONV_VAR_ANO_PCT, f.value:evolConvencional12Meses::float CONV_VAR_12M_PCT,
  f.value:evolEletricaMensal::float ELET_VAR_MES_PCT, f.value:evolEletricaAnual::float ELET_VAR_ANO_PCT, f.value:evolEletrica12meses::float ELET_VAR_12M_PCT
from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f
where r.ENDPOINT = 'gas/GasConsumptionVariationYearly'
  and (array_size(r.PAYLOAD) <= 12 or f.index >= array_size(r.PAYLOAD) - 12);

-- ---------- Conventional consumption against temperature: working days, heating degree days (base 16 °C) ----------
-- The conventional segment (distribution networks and industry) is the part that follows the weather; the electricity
-- generation segment follows the power market. Same method as the electricity page: one slope per year, our calculation.
create or replace table REN_GAS_TEMP_SENSITIVITY as
with d as (
  select g.DAY, g.MERCADO_CONVENCIONAL_GWH Y, w.TMEAN T, greatest(0, 16 - w.TMEAN) HDD
  from REN_GAS_DAILY g join REN_WEATHER_DAILY w on w.DAY = g.DAY and w.KIND = 'obs'
  left join REN_HOLIDAYS h on h.DAY = g.DAY
  where dayofweekiso(g.DAY) between 1 and 5 and h.DAY is null
    and not (month(g.DAY) = 12 and day(g.DAY) >= 24) and not (month(g.DAY) = 1 and day(g.DAY) = 1)
)
select year(DAY) YEAR, round(regr_slope(Y, HDD), 2) GWH_PER_HDD, round(regr_intercept(Y, HDD), 1) GWH_AT_16C, round(regr_r2(Y, HDD), 2) R2, count(*) DAYS
from d group by 1 having count(*) >= 150;

-- Each working day of the last 12 months, for the scatter beside the slopes.
create or replace table REN_GAS_TEMP_DAYS as
select g.DAY, g.MERCADO_CONVENCIONAL_GWH CONVENCIONAL_GWH, round(w.TMEAN, 1) TMEAN
from REN_GAS_DAILY g join REN_WEATHER_DAILY w on w.DAY = g.DAY and w.KIND = 'obs'
left join REN_HOLIDAYS h on h.DAY = g.DAY
where dayofweekiso(g.DAY) between 1 and 5 and h.DAY is null
  and g.DAY > dateadd(day, -365, (select max(DAY) from REN_GAS_DAILY));

-- ---------- ENTSOG: daily flows and firm technical capacity at REN Gasodutos's points (GWh/d) ----------
-- ENTSOG reports from the network's side: Carriço "exit" is gas leaving the network into storage (injection).
create or replace table REN_GAS_ENTSOG_DAILY as
select GAS_DAY DAY,
  max(iff(INDICATOR = 'Physical Flow' and POINT_KEY = 'ITP-00286' and DIRECTION = 'entry', VALUE, null)) / 1e6 VIP_ENTRADA_GWH,
  max(iff(INDICATOR = 'Physical Flow' and POINT_KEY = 'ITP-00286' and DIRECTION = 'exit', VALUE, null)) / 1e6 VIP_SAIDA_GWH,
  max(iff(INDICATOR = 'Physical Flow' and POINT_KEY = 'LNG-00026' and DIRECTION = 'entry', VALUE, null)) / 1e6 SINES_GWH,
  max(iff(INDICATOR = 'Physical Flow' and POINT_KEY = 'UGS-00010' and DIRECTION = 'exit', VALUE, null)) / 1e6 CARRICO_INJECAO_GWH,
  max(iff(INDICATOR = 'Physical Flow' and POINT_KEY = 'UGS-00010' and DIRECTION = 'entry', VALUE, null)) / 1e6 CARRICO_EXTRACAO_GWH,
  max(iff(INDICATOR = 'GCV' and POINT_KEY = 'LNG-00026' and DIRECTION = 'entry', VALUE, null)) PCS_SINES,
  max(iff(INDICATOR = 'GCV' and POINT_KEY = 'ITP-00286' and DIRECTION = 'entry', VALUE, null)) PCS_VIP_ENTRADA,
  max(iff(INDICATOR = 'GCV' and POINT_KEY = 'UGS-00010' and DIRECTION = 'entry', VALUE, null)) PCS_CARRICO
from RAW.REN_ENTSOG where INDICATOR in ('Physical Flow', 'GCV') group by 1;

-- The latest firm technical capacity ENTSOG publishes for each point and direction.
create or replace table REN_GAS_CAPACITY as
select POINT_KEY, any_value(POINT_LABEL) POINT_LABEL, DIRECTION, max_by(VALUE, GAS_DAY) / 1e6 GWH_D, max(GAS_DAY) VALID_FROM
from RAW.REN_ENTSOG where INDICATOR = 'Firm Technical' group by POINT_KEY, DIRECTION;

-- ---------- The gas market in the Portuguese zone ----------
-- REN's Data Hub gives the day's Portuguese price, which is MIBGAS's day-ahead reference price for that delivery day
-- (REN_GAS_CHECKS compares them); MIBGAS's files add the traded volumes and the within-day product, and the Portuguese
-- imbalance prices, set from the gas REN buys and sells to balance the network. All prices €/MWh, volumes MWh.
create or replace table REN_GAS_MARKET_DAILY as
with dh as (
  select DAY, max(iff(ZONE = 'PT', EUR_MWH, null)) PT_EUR_MWH, max(iff(ZONE = 'ES', EUR_MWH, null)) ES_EUR_MWH
  from REN_GAS_PRICE_DAILY group by 1
),
mb as (
  select FIRST_DAY DAY,
    max(iff(PRODUCT = 'GDAPT_D+1', REFERENCE_PRICE, null)) DA_REF_EUR_MWH, sum(iff(PRODUCT = 'GDAPT_D+1', VOLUME_MWH, 0)) DA_MWH,
    max(iff(PRODUCT = 'GWDPT', REFERENCE_PRICE, null)) WD_REF_EUR_MWH, sum(iff(PRODUCT = 'GWDPT', VOLUME_MWH, 0)) WD_MWH
  from RAW.REN_MIBGAS_TRADES where PRODUCT in ('GDAPT_D+1', 'GWDPT') group by 1
),
im as (
  select DAY, WEIGHTED_AVERAGE_PRICE IMB_MEDIO, MARGINAL_PURCHASE_PRICE IMB_COMPRA, MARGINAL_SALES_PRICE IMB_VENDA,
    TSO_HIGHEST_PURCHASE_PRICE REN_COMPRA_MAX, TSO_LOWEST_SALE_PRICE REN_VENDA_MIN
  from RAW.REN_MIBGAS_IMBALANCE where ZONE = 'PT'
),
el as (select DAY, PT_AVG ELEC_PT_EUR_MWH from REN_PRICE_DAILY)
select coalesce(dh.DAY, mb.DAY, im.DAY) DAY, dh.PT_EUR_MWH, dh.ES_EUR_MWH, mb.DA_REF_EUR_MWH, mb.DA_MWH, mb.WD_REF_EUR_MWH, mb.WD_MWH,
  im.IMB_MEDIO, im.IMB_COMPRA, im.IMB_VENDA, im.REN_COMPRA_MAX, im.REN_VENDA_MIN, el.ELEC_PT_EUR_MWH
from dh full join mb on mb.DAY = dh.DAY full join im on im.DAY = coalesce(dh.DAY, mb.DAY)
left join el on el.DAY = coalesce(dh.DAY, mb.DAY, im.DAY);

-- Monthly: REN's published average prices and interconnection capacity (GWh in the month: the VIP Ibérico's firm daily
-- capacity times the month's days), and MIBGAS's Portuguese volumes by product.
create or replace table REN_GAS_MARKET_MONTHLY as
with dh as (
  select to_date(r.PERIOD || '-01') MONTH, f.value:PT:"Preço Médio"::float PT_EUR_MWH, f.value:ES:"Preço Médio"::float ES_EUR_MWH,
    f.value:"Capacidade de interligação":"Importação"::float CAP_IMPORTACAO_GWH, f.value:"Capacidade de interligação":"Exportação"::float CAP_EXPORTACAO_GWH
  from RAW.REN_DATAHUB r, lateral flatten(r.PAYLOAD) f where r.ENDPOINT = 'gas/GasMarketPricesMonthly'
),
mb as (
  select date_trunc(month, FIRST_DAY) MONTH,
    sum(iff(PRODUCT like 'GDAPT%', VOLUME_MWH, 0)) DIARIO_MWH, sum(iff(PRODUCT = 'GWDPT', VOLUME_MWH, 0)) INTRADIARIO_MWH,
    sum(iff(PRODUCT = 'GWEPT', VOLUME_MWH, 0)) FIM_DE_SEMANA_MWH, sum(VOLUME_MWH) TOTAL_MWH,
    count(distinct iff(PRODUCT = 'GDAPT_D+1' and VOLUME_MWH > 0, FIRST_DAY, null)) DIAS_COM_NEGOCIACAO_DIARIA
  from RAW.REN_MIBGAS_TRADES group by 1
),
-- The electricity price of the month as REN publishes it (the same figure as the Cockpit and Preços de mercado), not an
-- average of the daily prices, which can differ by a few cents.
el as (select MONTH, PT_AVG ELEC_PT_EUR_MWH from REN_PRICE_MONTHLY)
select dh.*, round(dh.PT_EUR_MWH - dh.ES_EUR_MWH, 2) PT_MENOS_ES, mb.DIARIO_MWH, mb.INTRADIARIO_MWH, mb.FIM_DE_SEMANA_MWH, mb.TOTAL_MWH,
  mb.DIAS_COM_NEGOCIACAO_DIARIA, el.ELEC_PT_EUR_MWH
from dh left join mb using (MONTH) left join el using (MONTH);

-- ---------- Terminal de GNL de Sines (REN Atlântico) and Armazenamento do Carriço (REN Armazenagem) ----------
-- REN's monthly tables (Data Hub 3190 for the terminal, 2644 for storage) are the only source of the ship and truck
-- counts and of REN's year-to-date totals; the daily series come from the API (REN_GAS_DAILY). Energies in GWh.
create or replace table REN_GNL_MONTHLY as
select MONTH,
  max(iff(GRUPO = 'ENTRADAS' and LABEL = 'Nº Navios', V1, null)) NAVIOS, max(iff(GRUPO = 'ENTRADAS' and LABEL = 'Navios', V1, null)) DESCARGA_GWH,
  max(iff(GRUPO = 'SAÍDAS' and LABEL = 'Nº Navios', V1, null)) RECARGAS, max(iff(GRUPO = 'SAÍDAS' and LABEL = 'Navios', V1, null)) RECARGA_GWH,
  max(iff(GRUPO = 'SAÍDAS' and LABEL = 'RNTG', V1, null)) EMISSAO_GWH,
  max(iff(GRUPO = 'SAÍDAS' and LABEL = 'Nº Cisternas', V1, null)) CISTERNAS, max(iff(GRUPO = 'SAÍDAS' and LABEL = 'Cisternas', V1, null)) CISTERNAS_GWH,
  max(iff(GRUPO = 'EXISTÊNCIAS' and LABEL = 'EXISTÊNCIAS', V1, null)) EXISTENCIAS_GWH, max(iff(GRUPO = 'EXISTÊNCIAS' and LABEL = '[%]', V1, null)) EXISTENCIAS_PCT,
  max(iff(GRUPO = 'ENTRADAS' and LABEL = 'Nº Navios', V2, null)) NAVIOS_ANO, max(iff(GRUPO = 'ENTRADAS' and LABEL = 'Nº Navios', V4, null)) NAVIOS_ANO_ANTERIOR,
  max(iff(GRUPO = 'ENTRADAS' and LABEL = 'Navios', V2, null)) DESCARGA_ANO_GWH, max(iff(GRUPO = 'ENTRADAS' and LABEL = 'Navios', V4, null)) DESCARGA_ANO_ANTERIOR_GWH,
  max(iff(GRUPO = 'SAÍDAS' and LABEL = 'RNTG', V2, null)) EMISSAO_ANO_GWH, max(iff(GRUPO = 'SAÍDAS' and LABEL = 'RNTG', V4, null)) EMISSAO_ANO_ANTERIOR_GWH,
  max(iff(GRUPO = 'SAÍDAS' and LABEL = 'Nº Cisternas', V2, null)) CISTERNAS_ANO, max(iff(GRUPO = 'SAÍDAS' and LABEL = 'Nº Cisternas', V4, null)) CISTERNAS_ANO_ANTERIOR,
  max(iff(GRUPO = 'SAÍDAS' and LABEL = 'Cisternas', V2, null)) CISTERNAS_ANO_GWH, max(iff(GRUPO = 'SAÍDAS' and LABEL = 'Cisternas', V4, null)) CISTERNAS_ANO_ANTERIOR_GWH
from REN_GAS_PUBLISHED_MONTHLY where MODEL_ID = 3190 group by 1;

-- The LNG unloaded by country of origin each month, as REN's table lists it (a country has a line in the years it sent cargo).
create or replace table REN_GNL_ORIGIN_MONTHLY as
select MONTH, LABEL ORIGEM, V1 GWH from REN_GAS_PUBLISHED_MONTHLY
where MODEL_ID = 3190 and GRUPO = 'ENTRADAS' and LABEL not in ('ENTRADAS', 'Navios', 'Nº Navios', '') and V1 > 0;

-- Each year: ships, energy, the network send-out and the trucks. The averages per ship and per truck are our calculation.
create or replace table REN_GNL_YEARLY as
select year(MONTH) YEAR, count(*) MONTHS, sum(NAVIOS) NAVIOS, sum(DESCARGA_GWH) DESCARGA_GWH, sum(RECARGAS) RECARGAS, sum(RECARGA_GWH) RECARGA_GWH,
  sum(EMISSAO_GWH) EMISSAO_GWH, sum(CISTERNAS) CISTERNAS, sum(CISTERNAS_GWH) CISTERNAS_GWH,
  round(sum(DESCARGA_GWH) / nullif(sum(NAVIOS), 0)) GWH_POR_NAVIO, round(1000 * sum(CISTERNAS_GWH) / nullif(sum(CISTERNAS), 0)) MWH_POR_CISTERNA
from REN_GNL_MONTHLY group by 1;

-- The terminal's day. The Data Hub's stock percentage divides by a reference that no publication found states: REF_GWH
-- recovers it from each day's two values (about 2 666 GWh since 2014), our calculation.
create or replace table REN_GNL_DAILY as
select g.DAY, g.GNL_EXISTENCIAS_GWH EXISTENCIAS_GWH, g.GNL_EXISTENCIAS_PCT EXISTENCIAS_PCT, g.GNL_DESCARGA_NAVIOS_GWH DESCARGA_GWH,
  g.GNL_EMISSAO_RNTG_GWH EMISSAO_GWH, g.GNL_CARGA_NAVIOS_GWH RECARGA_GWH, g.GNL_CISTERNAS_GWH CISTERNAS_GWH,
  round(g.GNL_EXISTENCIAS_GWH / nullif(g.GNL_EXISTENCIAS_PCT, 0) * 100) REF_GWH, e.SINES_GWH ENTSOG_GWH
from REN_GAS_DAILY g left join REN_GAS_ENTSOG_DAILY e on e.DAY = g.DAY;

create or replace table REN_ARM_MONTHLY as
select MONTH,
  max(iff(LABEL = 'Injeção', V1, null)) INJECAO_GWH, max(iff(LABEL = 'Extração', V1, null)) EXTRACAO_GWH,
  max(iff(LABEL = 'EXISTÊNCIAS', V1, null)) EXISTENCIAS_GWH, max(iff(LABEL = '[%]', V1, null)) EXISTENCIAS_PCT,
  max(iff(LABEL = 'EXISTÊNCIAS', V3, null)) EXISTENCIAS_ANO_ANTERIOR_GWH, max(iff(LABEL = '[%]', V3, null)) EXISTENCIAS_ANO_ANTERIOR_PCT,
  max(iff(LABEL = 'Injeção', V2, null)) INJECAO_ANO_GWH, max(iff(LABEL = 'Injeção', V4, null)) INJECAO_ANO_ANTERIOR_GWH,
  max(iff(LABEL = 'Extração', V2, null)) EXTRACAO_ANO_GWH, max(iff(LABEL = 'Extração', V4, null)) EXTRACAO_ANO_ANTERIOR_GWH
from REN_GAS_PUBLISHED_MONTHLY where MODEL_ID = 2644 group by 1;

create or replace table REN_ARM_YEARLY as
select year(MONTH) YEAR, count(*) MONTHS, sum(INJECAO_GWH) INJECAO_GWH, sum(EXTRACAO_GWH) EXTRACAO_GWH, max_by(EXISTENCIAS_GWH, MONTH) EXISTENCIAS_FIM_GWH
from REN_ARM_MONTHLY group by 1;

-- The storage's day. The Data Hub's percentage divides the stock by the capacity available for commercial purposes in
-- the annual storage product (ERSE: 3 570 GWh), not by the six cavities' 3 839 GWh; REF_GWH recovers the divisor from
-- each day's two values, our calculation: a stock above 100% is above the commercial capacity.
create or replace table REN_ARM_DAILY as
select DAY, ARM_EXISTENCIAS_GWH EXISTENCIAS_GWH, ARM_EXISTENCIAS_PCT EXISTENCIAS_PCT, ARM_INJECAO_GWH INJECAO_GWH, ARM_EXTRACAO_GWH EXTRACAO_GWH,
  round(ARM_EXISTENCIAS_GWH / nullif(ARM_EXISTENCIAS_PCT, 0) * 100) REF_GWH
from REN_GAS_DAILY;

-- REN's gas infrastructure at the end of each year, as the Data Hub's network table lists it (2010 to the last year).
create or replace table REN_GAS_NETWORK_YEARLY as
with l as (
  select c.PERIOD::int YEAR, trim(split_part(f.value::string, ',', 1)) K, try_to_double(split_part(f.value::string, ',', 2)) V
  from RAW.REN_DATAHUB_CSV c, lateral flatten(split(replace(c.BODY, '\r', ''), '\n')) f
  where c.MODEL_ID = 3894 and f.index > 0 and f.value::string <> ''
)
select YEAR,
  max(iff(K like 'Gasoduto%', V, null)) KM, max(iff(K = 'GRMS', V, null)) GRMS, max(iff(K = 'BV', V, null)) BV,
  max(iff(K = 'CTS', V, null)) CTS, max(iff(K = 'ICJCT', V, null)) ICJCT, max(iff(K = 'JCT', V, null)) JCT,
  max(iff(K like '%Tanques%', V, null)) TANQUES, max(iff(K like 'Capacidade de Armazenamento GNL%', V, null)) GNL_M3,
  max(iff(K like 'Capacidade de Regaseifica%', V, null)) REGAS_M3N_H, max(iff(K like 'Capacidade M%xima de Navios%', V, null)) NAVIO_MAX_M3,
  max(iff(K like 'Enchimento de Cisternas%', V, null)) CISTERNAS_M3N_H, max(iff(K like '%Cavernas%', V, null)) CAVIDADES,
  max(iff(K like 'Capacidade de Armazenamento GN [%', V, null)) ARM_MM3, max(iff(K like 'Capacidade de Extra%', V, null)) EXTRACAO_MM3N_D,
  max(iff(K like 'Capacidade de Inje%', V, null)) INJECAO_MM3N_D
from l group by 1;

-- The six cavities of the Carriço storage at the end of 2024, as the PDIRG 2026-2035 lists them (Quadro 2-4, GWh).
create or replace table REN_ARM_CAVITIES (CAVIDADE string, GWH int, URL string);
insert into REN_ARM_CAVITIES values
  ('TGC-1S', 325, 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=55'),
  ('TGC-2', 992, 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=55'),
  ('RENC-3', 607, 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=55'),
  ('RENC-4', 723, 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=55'),
  ('RENC-5', 527, 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=55'),
  ('RENC-6', 665, 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=55');

-- The terminal's service indicators that ERSE publishes each year (Quadro 5-1), as hh:mm:ss and in minutes.
create or replace table REN_GNL_TIMES (YEAR int, INDICADOR string, HHMMSS string, URL string);
insert into REN_GNL_TIMES
select y.value::int, i.value[0]::string, i.value[1][y.index]::string, 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=56'
from table(flatten(input => parse_json('[2020, 2021, 2022, 2023, 2024, 2025]'))) y,
  table(flatten(input => parse_json('[
    ["Tempo médio efetivo de descarga de navios metaneiros", ["19:41:12", "19:30:52", "19:06:00", "20:06:42", "20:35:45", "20:38:53"]],
    ["Tempo médio de atraso de descarga de navios metaneiros", ["1:15:00", "0:57:43", "0:48:40", "04:22:00", "04:03:30", "03:43:00"]],
    ["Tempo médio efetivo de enchimento de cisternas", ["1:25:59", "1:27:59", "1:23:33", "1:24:11", "1:27:18", "1:27:44"]],
    ["Tempo médio de atraso de enchimento de cisternas", ["0:26:07", "0:27:19", "0:27:33", "0:23:15", "0:23:28", "0:23:36"]]]'))) i;

-- REN Armazenagem's commercial balance of the gas stored, without the cushion gas (Relatório Integrado 2025, GWh).
create or replace table REN_ARM_COMMERCIAL (YEAR int, EXISTENCIA_GWH int, MEDIA_DIARIA_GWH int, URL string);
insert into REN_ARM_COMMERCIAL values
  (2025, 3231, 3323, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=67'),
  (2024, 3530, 3450, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=67'),
  (2023, 3624, 3502, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=67'),
  (2022, 3696, 3306, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=67'),
  (2021, 2439, 1780, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=67');

-- ---------- Distribuição: the eleven distribution operators at the end of 2025 (ERSE, Quadros 2-1 and 2-2) ----------
-- Delivery points and km of network, low and medium pressure, and the totals at the end of 2024. The operators add up
-- to ERSE's national totals (REN_GAS_CHECKS).
create or replace table REN_DIST_OPERATORS (ORD string, PONTOS_BP int, PONTOS_MP int, PONTOS int, PONTOS_2024 int, KM_BP int, KM_MP int, KM int, KM_2024 int, URL string);
insert into REN_DIST_OPERATORS
select *, 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=31' from values
  ('Paxgás', 6083, 0, 6083, 6120, 67, 0, 67, 66),
  ('Dianagás', 10631, 1, 10632, 10640, 219, 0, 219, 217),
  ('Sonorgás', 32869, 0, 32869, 31287, 1013, 0, 1013, 921),
  ('Medigás', 26077, 0, 26077, 25910, 315, 0, 315, 308),
  ('Duriensegás', 33212, 0, 33212, 33147, 531, 0, 531, 525),
  ('Tagusgás', 42624, 11, 42635, 42532, 908, 143, 1051, 1039),
  ('Beiragás', 60789, 11, 60800, 60433, 918, 46, 964, 951),
  ('Setgás', 175680, 7, 175687, 176496, 2289, 123, 2412, 2365),
  ('Lusitaniagás', 245271, 68, 245339, 244716, 3550, 333, 3883, 3823),
  ('REN Portgás', 410406, 115, 410521, 408562, 6351, 410, 6761, 6626),
  ('Lisboagás', 523994, 23, 524017, 528582, 4693, 135, 4828, 4803);

-- Continuity of supply per operator and year, 2022 to 2025, by type of interruption (ERSE, annex A: Quadros A-3, A-4 and
-- A-5; Sonorgás had no interruptions and is not listed). Non-controllable accidental interruptions are those caused by
-- third parties or force majeure; controllable planned ones are the operator's own works.
create or replace table REN_DIST_CONTINUITY (ORD string, YEAR int, INDICADOR string, NAO_CONTROLAVEL_ACIDENTAL float, NAO_CONTROLAVEL_PREVISTA float,
  CONTROLAVEL_ACIDENTAL float, CONTROLAVEL_PREVISTA_RENOVACAO float, CONTROLAVEL_PREVISTA_OUTRAS float, URL string);
insert into REN_DIST_CONTINUITY
select *, 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=' || iff(column3 = 'INTERRUPCOES_POR_1000_CLIENTES', '92', iff(column3 = 'MINUTOS_POR_CLIENTE', '93', '94')) from values
  ('Beiragás', 2022, 'INTERRUPCOES_POR_1000_CLIENTES', 1.48, 0, 0, 0, 0),
  ('Beiragás', 2023, 'INTERRUPCOES_POR_1000_CLIENTES', 16.14, 0, 0, 0, 0),
  ('Beiragás', 2024, 'INTERRUPCOES_POR_1000_CLIENTES', 8.34, 0, 0, 0, 0),
  ('Beiragás', 2025, 'INTERRUPCOES_POR_1000_CLIENTES', 4.42, 0, 0, 0, 0),
  ('Dianagás', 2022, 'INTERRUPCOES_POR_1000_CLIENTES', 0.09, 0, 0, 0, 0),
  ('Dianagás', 2023, 'INTERRUPCOES_POR_1000_CLIENTES', 0.56, 0, 0, 0, 0),
  ('Dianagás', 2024, 'INTERRUPCOES_POR_1000_CLIENTES', 2.54, 0, 0, 0, 0),
  ('Dianagás', 2025, 'INTERRUPCOES_POR_1000_CLIENTES', 0, 0, 0, 0, 0),
  ('Duriensegás', 2022, 'INTERRUPCOES_POR_1000_CLIENTES', 0.03, 0, 0, 0, 0),
  ('Duriensegás', 2023, 'INTERRUPCOES_POR_1000_CLIENTES', 4.85, 0, 0, 0, 0),
  ('Duriensegás', 2024, 'INTERRUPCOES_POR_1000_CLIENTES', 0, 0, 0, 0, 0),
  ('Duriensegás', 2025, 'INTERRUPCOES_POR_1000_CLIENTES', 0, 0, 0, 0, 0),
  ('Lisboagás', 2022, 'INTERRUPCOES_POR_1000_CLIENTES', 3.33, 0, 0, 1.42, 1.89),
  ('Lisboagás', 2023, 'INTERRUPCOES_POR_1000_CLIENTES', 6.35, 0, 0, 3.85, 1.43),
  ('Lisboagás', 2024, 'INTERRUPCOES_POR_1000_CLIENTES', 2.72, 0, 0, 4.08, 1.95),
  ('Lisboagás', 2025, 'INTERRUPCOES_POR_1000_CLIENTES', 4.38, 0, 0, 0.91, 4.18),
  ('Lusitaniagás', 2022, 'INTERRUPCOES_POR_1000_CLIENTES', 1.13, 0, 0, 0, 0),
  ('Lusitaniagás', 2023, 'INTERRUPCOES_POR_1000_CLIENTES', 1.7, 0, 0, 0, 0),
  ('Lusitaniagás', 2024, 'INTERRUPCOES_POR_1000_CLIENTES', 8.77, 0, 0, 0, 0),
  ('Lusitaniagás', 2025, 'INTERRUPCOES_POR_1000_CLIENTES', 1.18, 0, 0, 0, 0),
  ('Medigás', 2022, 'INTERRUPCOES_POR_1000_CLIENTES', 34.19, 0, 0, 0, 0),
  ('Medigás', 2023, 'INTERRUPCOES_POR_1000_CLIENTES', 2.77, 0, 0, 0, 0),
  ('Medigás', 2024, 'INTERRUPCOES_POR_1000_CLIENTES', 3.01, 0, 0, 0, 0),
  ('Medigás', 2025, 'INTERRUPCOES_POR_1000_CLIENTES', 35.4, 0, 0, 0, 0),
  ('Paxgás', 2022, 'INTERRUPCOES_POR_1000_CLIENTES', 0, 0, 0, 0, 0),
  ('Paxgás', 2023, 'INTERRUPCOES_POR_1000_CLIENTES', 0, 0, 0, 0, 0),
  ('Paxgás', 2024, 'INTERRUPCOES_POR_1000_CLIENTES', 0, 0, 0, 0, 0),
  ('Paxgás', 2025, 'INTERRUPCOES_POR_1000_CLIENTES', 2.47, 0, 0, 0, 0),
  ('REN Portgás', 2022, 'INTERRUPCOES_POR_1000_CLIENTES', 7.48, 0.04, 0.84, 0, 0),
  ('REN Portgás', 2023, 'INTERRUPCOES_POR_1000_CLIENTES', 9.62, 0, 0.002, 0, 0.03),
  ('REN Portgás', 2024, 'INTERRUPCOES_POR_1000_CLIENTES', 14.8, 0.2, 0, 0, 0),
  ('REN Portgás', 2025, 'INTERRUPCOES_POR_1000_CLIENTES', 8.89, 0, 0, 0, 0),
  ('Setgás', 2022, 'INTERRUPCOES_POR_1000_CLIENTES', 3.35, 0, 0, 0, 0),
  ('Setgás', 2023, 'INTERRUPCOES_POR_1000_CLIENTES', 0.62, 0, 0, 0, 0),
  ('Setgás', 2024, 'INTERRUPCOES_POR_1000_CLIENTES', 2.99, 0, 0, 0, 0),
  ('Setgás', 2025, 'INTERRUPCOES_POR_1000_CLIENTES', 3.22, 0, 0, 0, 0),
  ('Tagusgás', 2022, 'INTERRUPCOES_POR_1000_CLIENTES', 0.33, 0, 0, 0, 0),
  ('Tagusgás', 2023, 'INTERRUPCOES_POR_1000_CLIENTES', 3.09, 0, 0, 0, 0),
  ('Tagusgás', 2024, 'INTERRUPCOES_POR_1000_CLIENTES', 57.09, 0, 0, 0, 0),
  ('Tagusgás', 2025, 'INTERRUPCOES_POR_1000_CLIENTES', 4.32, 0, 0, 0, 0),
  ('Beiragás', 2022, 'MINUTOS_POR_CLIENTE', 0.19, 0, 0, 0, 0),
  ('Beiragás', 2023, 'MINUTOS_POR_CLIENTE', 4.12, 0, 0, 0, 0),
  ('Beiragás', 2024, 'MINUTOS_POR_CLIENTE', 1.19, 0, 0, 0, 0),
  ('Beiragás', 2025, 'MINUTOS_POR_CLIENTE', 0.43, 0, 0, 0, 0),
  ('Dianagás', 2022, 'MINUTOS_POR_CLIENTE', 0.01, 0, 0, 0, 0),
  ('Dianagás', 2023, 'MINUTOS_POR_CLIENTE', 0.13, 0, 0, 0, 0),
  ('Dianagás', 2024, 'MINUTOS_POR_CLIENTE', 0.48, 0, 0, 0, 0),
  ('Dianagás', 2025, 'MINUTOS_POR_CLIENTE', 0, 0, 0, 0, 0),
  ('Duriensegás', 2022, 'MINUTOS_POR_CLIENTE', 0, 0, 0, 0, 0),
  ('Duriensegás', 2023, 'MINUTOS_POR_CLIENTE', 0.78, 0, 0, 0, 0),
  ('Duriensegás', 2024, 'MINUTOS_POR_CLIENTE', 0, 0, 0, 0, 0),
  ('Duriensegás', 2025, 'MINUTOS_POR_CLIENTE', 0, 0, 0, 0, 0),
  ('Lisboagás', 2022, 'MINUTOS_POR_CLIENTE', 0.35, 0, 0, 0.28, 0.69),
  ('Lisboagás', 2023, 'MINUTOS_POR_CLIENTE', 1.5, 0, 0, 1.35, 0.22),
  ('Lisboagás', 2024, 'MINUTOS_POR_CLIENTE', 0.38, 0, 0, 1.49, 0.25),
  ('Lisboagás', 2025, 'MINUTOS_POR_CLIENTE', 0.59, 0, 0, 0.37, 0.53),
  ('Lusitaniagás', 2022, 'MINUTOS_POR_CLIENTE', 0.2, 0, 0.07, 0, 0),
  ('Lusitaniagás', 2023, 'MINUTOS_POR_CLIENTE', 0.32, 0, 0, 0, 0),
  ('Lusitaniagás', 2024, 'MINUTOS_POR_CLIENTE', 3.38, 0, 0, 0, 0),
  ('Lusitaniagás', 2025, 'MINUTOS_POR_CLIENTE', 0.14, 0, 0, 0, 0),
  ('Medigás', 2022, 'MINUTOS_POR_CLIENTE', 2.75, 0, 0, 0, 0),
  ('Medigás', 2023, 'MINUTOS_POR_CLIENTE', 0.24, 0, 0, 0, 0),
  ('Medigás', 2024, 'MINUTOS_POR_CLIENTE', 0.27, 0, 0, 0, 0),
  ('Medigás', 2025, 'MINUTOS_POR_CLIENTE', 3.34, 0, 0, 0, 0),
  ('Paxgás', 2022, 'MINUTOS_POR_CLIENTE', 0, 0, 0, 0, 0),
  ('Paxgás', 2023, 'MINUTOS_POR_CLIENTE', 0, 0, 0, 0, 0),
  ('Paxgás', 2024, 'MINUTOS_POR_CLIENTE', 0, 0, 0, 0, 0),
  ('Paxgás', 2025, 'MINUTOS_POR_CLIENTE', 0.54, 0, 0, 0, 0),
  ('REN Portgás', 2022, 'MINUTOS_POR_CLIENTE', 1.05, 0, 0.18, 0, 0),
  ('REN Portgás', 2023, 'MINUTOS_POR_CLIENTE', 1.82, 0, 0, 0, 0),
  ('REN Portgás', 2024, 'MINUTOS_POR_CLIENTE', 3.2, 0.02, 0, 0, 0),
  ('REN Portgás', 2025, 'MINUTOS_POR_CLIENTE', 2.05, 0, 0, 0, 0),
  ('Setgás', 2022, 'MINUTOS_POR_CLIENTE', 0.4, 0, 0, 0, 0),
  ('Setgás', 2023, 'MINUTOS_POR_CLIENTE', 0.07, 0, 0, 0, 0),
  ('Setgás', 2024, 'MINUTOS_POR_CLIENTE', 0.39, 0, 0, 0, 0),
  ('Setgás', 2025, 'MINUTOS_POR_CLIENTE', 0.34, 0, 0, 0, 0),
  ('Tagusgás', 2022, 'MINUTOS_POR_CLIENTE', 0.03, 0, 0, 0, 0),
  ('Tagusgás', 2023, 'MINUTOS_POR_CLIENTE', 0.34, 0, 0, 0, 0),
  ('Tagusgás', 2024, 'MINUTOS_POR_CLIENTE', 8.51, 0, 0, 0, 0),
  ('Tagusgás', 2025, 'MINUTOS_POR_CLIENTE', 0.83, 0, 0, 0, 0),
  ('Beiragás', 2022, 'MINUTOS_POR_INTERRUPCAO', 131.57, 0, 0, 0, 0),
  ('Beiragás', 2023, 'MINUTOS_POR_INTERRUPCAO', 255.72, 0, 0, 0, 0),
  ('Beiragás', 2024, 'MINUTOS_POR_INTERRUPCAO', 142.94, 0, 0, 0, 0),
  ('Beiragás', 2025, 'MINUTOS_POR_INTERRUPCAO', 96.37, 0, 0, 0, 0),
  ('Dianagás', 2022, 'MINUTOS_POR_INTERRUPCAO', 123, 0, 0, 0, 0),
  ('Dianagás', 2023, 'MINUTOS_POR_INTERRUPCAO', 229, 0, 0, 0, 0),
  ('Dianagás', 2024, 'MINUTOS_POR_INTERRUPCAO', 188.6, 0, 0, 0, 0),
  ('Dianagás', 2025, 'MINUTOS_POR_INTERRUPCAO', 0, 0, 0, 0, 0),
  ('Duriensegás', 2022, 'MINUTOS_POR_INTERRUPCAO', 89, 0, 0, 0, 0),
  ('Duriensegás', 2023, 'MINUTOS_POR_INTERRUPCAO', 161.01, 0, 0, 0, 0),
  ('Duriensegás', 2024, 'MINUTOS_POR_INTERRUPCAO', 0, 0, 0, 0, 0),
  ('Duriensegás', 2025, 'MINUTOS_POR_INTERRUPCAO', 0, 0, 0, 0, 0),
  ('Lisboagás', 2022, 'MINUTOS_POR_INTERRUPCAO', 104.97, 0, 0, 339.46, 65.29),
  ('Lisboagás', 2023, 'MINUTOS_POR_INTERRUPCAO', 235.72, 0, 0, 349.67, 153.7),
  ('Lisboagás', 2024, 'MINUTOS_POR_INTERRUPCAO', 138.87, 0, 0, 365.15, 128.48),
  ('Lisboagás', 2025, 'MINUTOS_POR_INTERRUPCAO', 134.27, 0, 0, 411.93, 124.5),
  ('Lusitaniagás', 2022, 'MINUTOS_POR_INTERRUPCAO', 173.71, 0, 105, 0, 0),
  ('Lusitaniagás', 2023, 'MINUTOS_POR_INTERRUPCAO', 189.99, 0, 0, 0, 0),
  ('Lusitaniagás', 2024, 'MINUTOS_POR_INTERRUPCAO', 385.26, 0, 0, 0, 0),
  ('Lusitaniagás', 2025, 'MINUTOS_POR_INTERRUPCAO', 121.48, 0, 0, 0, 0),
  ('Medigás', 2022, 'MINUTOS_POR_INTERRUPCAO', 80.55, 0, 0, 0, 0),
  ('Medigás', 2023, 'MINUTOS_POR_INTERRUPCAO', 85.07, 0, 0, 0, 0),
  ('Medigás', 2024, 'MINUTOS_POR_INTERRUPCAO', 90, 0, 0, 0, 0),
  ('Medigás', 2025, 'MINUTOS_POR_INTERRUPCAO', 94.41, 0, 0, 0, 0),
  ('Paxgás', 2022, 'MINUTOS_POR_INTERRUPCAO', 0, 0, 0, 0, 0),
  ('Paxgás', 2023, 'MINUTOS_POR_INTERRUPCAO', 0, 0, 0, 0, 0),
  ('Paxgás', 2024, 'MINUTOS_POR_INTERRUPCAO', 0, 0, 0, 0, 0),
  ('Paxgás', 2025, 'MINUTOS_POR_INTERRUPCAO', 216.87, 0, 0, 0, 0),
  ('REN Portgás', 2022, 'MINUTOS_POR_INTERRUPCAO', 140.74, 90.21, 212.5, 0, 0),
  ('REN Portgás', 2023, 'MINUTOS_POR_INTERRUPCAO', 189.21, 0, 240, 0, 120),
  ('REN Portgás', 2024, 'MINUTOS_POR_INTERRUPCAO', 213.9, 142, 0, 0, 0),
  ('REN Portgás', 2025, 'MINUTOS_POR_INTERRUPCAO', 230.88, 0, 0, 0, 0),
  ('Setgás', 2022, 'MINUTOS_POR_INTERRUPCAO', 118.92, 0, 0, 0, 0),
  ('Setgás', 2023, 'MINUTOS_POR_INTERRUPCAO', 107.44, 0, 0, 0, 0),
  ('Setgás', 2024, 'MINUTOS_POR_INTERRUPCAO', 129.41, 0, 0, 0, 0),
  ('Setgás', 2025, 'MINUTOS_POR_INTERRUPCAO', 106.13, 0, 0, 0, 0),
  ('Tagusgás', 2022, 'MINUTOS_POR_INTERRUPCAO', 83, 0, 0, 0, 0),
  ('Tagusgás', 2023, 'MINUTOS_POR_INTERRUPCAO', 110.65, 0, 0, 0, 0),
  ('Tagusgás', 2024, 'MINUTOS_POR_INTERRUPCAO', 149.09, 0, 0, 0, 0),
  ('Tagusgás', 2025, 'MINUTOS_POR_INTERRUPCAO', 191.43, 0, 0, 0, 0);

-- ---------- Qualidade do gás: the ten monitored points of the transmission network in 2025 (ERSE, annex B) ----------
-- Higher heating value (PCS, kWh/m3(n): minimum, median, maximum, Quadro B-3), Wobbe index (MJ/m3(n)) and relative
-- density (minimum and maximum, Quadro B-4), and the maximum water (ppmv), hydrogen sulphide and total sulphur (mg/m3(n))
-- where the point measures them. Quadro B-3 names the terminal «Terminal de GNL», Quadro B-4 «Terminal Atlântico».
create or replace table REN_GAS_QUALITY (PONTO string, PCS_MIN float, PCS_MEDIANA float, PCS_MAX float, WOBBE_MIN float, WOBBE_MAX float,
  DENSIDADE_MIN float, DENSIDADE_MAX float, AGUA_MAX_PPMV float, H2S_MAX float, ENXOFRE_MAX float, URL string);
insert into REN_GAS_QUALITY
select *, 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=98' from values
  ('Interligação Badajoz', 11.31, 11.69, 12.19, 52.51, 55.6, 0.57, 0.64, 38.23, 0.77, 3.02),
  ('Interligação Valença do Minho', 11.27, 11.53, 11.8, 53.84, 54.88, 0.57, 0.6, 0.61, 0, 6.9),
  ('Termoelétrica do Ribatejo', 11.26, 11.73, 12.17, 53.78, 55.65, 0.57, 0.62, null, null, null),
  ('Termoelétrica da Tapada do Outeiro', 11.19, 11.74, 12.16, 51.09, 55.62, 0.57, 0.64, null, null, null),
  ('Termoelétrica de Lares', 11.25, 11.75, 12.15, 52.75, 55.58, 0.57, 0.64, null, null, null),
  ('Termoelétrica do Pego', 11.27, 11.75, 12.14, 52.61, 55.58, 0.57, 0.64, null, null, null),
  ('Terminal Atlântico', 11.26, 11.741, 12.17, 53.8, 55.64, 0.57, 0.62, null, null, null),
  ('Armazenamento Subterrâneo', 11.39, 11.79, 12.18, 52.25, 55.68, 0.57, 0.66, 64.9, 0, 0),
  ('Porto de Mós', 11.26, 11.73, 12.15, 52.66, 55.61, 0.57, 0.64, 46.31, null, null),
  ('Taveiro', 11.19, 11.74, 12.16, 51.09, 55.62, 0.57, 0.64, 31.66, null, null);

-- The limits of the Regulamento da Qualidade de Serviço, as the headers of ERSE's Quadros B-2 and B-4 print them.
create or replace table REN_GAS_QUALITY_LIMITS (CARACTERISTICA string, MINIMO float, MAXIMO float, UNIDADE string, URL string);
insert into REN_GAS_QUALITY_LIMITS values
  ('Índice de Wobbe', 48.17, 57.66, 'MJ/m3(n)', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=98'),
  ('Densidade relativa', 0.5549, 0.7001, null, 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=98'),
  ('Concentração de água', null, 88, 'ppmv', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=98'),
  ('Sulfureto de hidrogénio', null, 5, 'mg/m3(n)', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=98'),
  ('Enxofre total', null, 50, 'mg/m3(n)', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=98');

-- ---------- REN Portgás: REN's five-year tables (Relatório Integrado 2025): technical indicators and the emergency line ----------
create or replace table REN_DIST_KPIS (CHAVE string, INDICADOR string, YEAR int, VALOR float, UNIDADE string, URL string);
insert into REN_DIST_KPIS values
  ('GAS_VEICULADO', 'Gás veiculado (TWh)', 2025, 5.2, 'TWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('GAS_VEICULADO', 'Gás veiculado (TWh)', 2024, 5.7, 'TWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('GAS_VEICULADO', 'Gás veiculado (TWh)', 2023, 5.7, 'TWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('GAS_VEICULADO', 'Gás veiculado (TWh)', 2022, 6, 'TWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('GAS_VEICULADO', 'Gás veiculado (TWh)', 2021, 7.6, 'TWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('KM_REDE', 'Extensão da rede (km)', 2025, 6761, 'km', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('KM_REDE', 'Extensão da rede (km)', 2024, 6627, 'km', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('KM_REDE', 'Extensão da rede (km)', 2023, 6485, 'km', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('KM_REDE', 'Extensão da rede (km)', 2022, 6316, 'km', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('KM_REDE', 'Extensão da rede (km)', 2021, 6118, 'km', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('RAMAIS', 'N.º de ramais de abastecimento', 2025, 159478, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('RAMAIS', 'N.º de ramais de abastecimento', 2024, 155969, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('RAMAIS', 'N.º de ramais de abastecimento', 2023, 151739, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('RAMAIS', 'N.º de ramais de abastecimento', 2022, 147149, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('RAMAIS', 'N.º de ramais de abastecimento', 2021, 141457, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('PONTOS_ABASTECIMENTO', 'Pontos de abastecimento ativos', 2025, 410521, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('PONTOS_ABASTECIMENTO', 'Pontos de abastecimento ativos', 2024, 408562, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('PONTOS_ABASTECIMENTO', 'Pontos de abastecimento ativos', 2023, 406209, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('PONTOS_ABASTECIMENTO', 'Pontos de abastecimento ativos', 2022, 402754, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('PONTOS_ABASTECIMENTO', 'Pontos de abastecimento ativos', 2021, 395353, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('TAXA_PENETRACAO', 'Taxa de penetração ativa (%)', 2025, 33, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('TAXA_PENETRACAO', 'Taxa de penetração ativa (%)', 2024, 33, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('TAXA_PENETRACAO', 'Taxa de penetração ativa (%)', 2023, 32, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('TAXA_PENETRACAO', 'Taxa de penetração ativa (%)', 2022, 32, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('TAXA_PENETRACAO', 'Taxa de penetração ativa (%)', 2021, 32, '%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('PONTOS_POR_KM', 'Pontos de abastecimento/km de rede secundária, acumulados', 2025, 71.93, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('PONTOS_POR_KM', 'Pontos de abastecimento/km de rede secundária, acumulados', 2024, 73.15, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('PONTOS_POR_KM', 'Pontos de abastecimento/km de rede secundária, acumulados', 2023, 74.41, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('PONTOS_POR_KM', 'Pontos de abastecimento/km de rede secundária, acumulados', 2022, 75.88, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('PONTOS_POR_KM', 'Pontos de abastecimento/km de rede secundária, acumulados', 2021, 76.99, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('CHAMADAS', 'N.º de chamadas', 2025, 22286, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('CHAMADAS', 'N.º de chamadas', 2024, 24713, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('CHAMADAS', 'N.º de chamadas', 2023, 25523, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('CHAMADAS', 'N.º de chamadas', 2022, 24764, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('CHAMADAS', 'N.º de chamadas', 2021, 27805, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('INTERVENCOES', 'N.º de intervenções em pontos de abastecimento', 2025, 5855, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('INTERVENCOES', 'N.º de intervenções em pontos de abastecimento', 2024, 5374, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('INTERVENCOES', 'N.º de intervenções em pontos de abastecimento', 2023, 5415, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('INTERVENCOES', 'N.º de intervenções em pontos de abastecimento', 2022, 5706, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('INTERVENCOES', 'N.º de intervenções em pontos de abastecimento', 2021, 5756, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('INTERVENCOES_POR_1000', 'N.º de intervenções/1.000 pontos de abastecimento', 2025, 15.2, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('INTERVENCOES_POR_1000', 'N.º de intervenções/1.000 pontos de abastecimento', 2024, 13.2, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('INTERVENCOES_POR_1000', 'N.º de intervenções/1.000 pontos de abastecimento', 2023, 13.3, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('INTERVENCOES_POR_1000', 'N.º de intervenções/1.000 pontos de abastecimento', 2022, 14.2, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('INTERVENCOES_POR_1000', 'N.º de intervenções/1.000 pontos de abastecimento', 2021, 15, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('TEMPO_EMERGENCIAS', 'Tempo médio de resposta às emergências (min.)', 2025, 24.1, 'min', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('TEMPO_EMERGENCIAS', 'Tempo médio de resposta às emergências (min.)', 2024, 29.5, 'min', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('TEMPO_EMERGENCIAS', 'Tempo médio de resposta às emergências (min.)', 2023, 29, 'min', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('TEMPO_EMERGENCIAS', 'Tempo médio de resposta às emergências (min.)', 2022, 27.2, 'min', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('TEMPO_EMERGENCIAS', 'Tempo médio de resposta às emergências (min.)', 2021, 29.1, 'min', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ASSISTENCIAS', 'N.º de assistências técnicas', 2025, 2261, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ASSISTENCIAS', 'N.º de assistências técnicas', 2024, 2040, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ASSISTENCIAS', 'N.º de assistências técnicas', 2023, 2097, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ASSISTENCIAS', 'N.º de assistências técnicas', 2022, 2168, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ASSISTENCIAS', 'N.º de assistências técnicas', 2021, 1972, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('TEMPO_ASSISTENCIAS', 'Tempo médio de resposta às assistências técnicas (min.)', 2025, 27.2, 'min', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('TEMPO_ASSISTENCIAS', 'Tempo médio de resposta às assistências técnicas (min.)', 2024, 40.5, 'min', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('TEMPO_ASSISTENCIAS', 'Tempo médio de resposta às assistências técnicas (min.)', 2023, 39.3, 'min', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('TEMPO_ASSISTENCIAS', 'Tempo médio de resposta às assistências técnicas (min.)', 2022, 38, 'min', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('TEMPO_ASSISTENCIAS', 'Tempo médio de resposta às assistências técnicas (min.)', 2021, 41.5, 'min', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('EMERGENCIAS', 'N.º de emergências', 2025, 3594, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('EMERGENCIAS', 'N.º de emergências', 2024, 3334, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('EMERGENCIAS', 'N.º de emergências', 2023, 3318, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('EMERGENCIAS', 'N.º de emergências', 2022, 3538, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('EMERGENCIAS', 'N.º de emergências', 2021, 3784, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ROTURAS', 'Roturas de rede', 2025, 82, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ROTURAS', 'Roturas de rede', 2024, 86, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ROTURAS', 'Roturas de rede', 2023, 73, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ROTURAS', 'Roturas de rede', 2022, 78, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ROTURAS', 'Roturas de rede', 2021, 79, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ROTURAS_POR_1000_KM', 'Roturas /1.000 km', 2025, 12, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ROTURAS_POR_1000_KM', 'Roturas /1.000 km', 2024, 13, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ROTURAS_POR_1000_KM', 'Roturas /1.000 km', 2023, 11, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ROTURAS_POR_1000_KM', 'Roturas /1.000 km', 2022, 12, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('ROTURAS_POR_1000_KM', 'Roturas /1.000 km', 2021, 13, null, 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71');

-- ---------- Distribuição: the 29 concelhos of REN Portgás, 2022 to 2025 ----------
-- From the sheet of each concelho in Anexo 1 of the PDIRD 2026 (one page each, «Real 22-25»): supply points («Total de
-- Pontos de Abastecimento - Tarifa»), energy conveyed («Energia Veiculada Total», MWh), and for 2025 the km of low-pressure
-- secondary network and the investment (k€). The 29 sheets add up to the concession totals of the PDIRD (Anexo 10) and of
-- ERSE (REN_GAS_CHECKS). WEB_* are the values REN Portgás publishes for each concelho on portgas.pt/autarquias («Dados
-- relativos ao final de 2025»): the same supply points; the MWh of the PDIRD's Anexo 3 rather than Anexo 1, and km that
-- include the service connections.
create or replace table REN_DIST_CONCELHOS (CONCELHO string, DISTRITO string, YEAR int, PONTOS int, MWH int, KM_BP int, INVESTIMENTO_KEUR int,
  WEB_PONTOS int, WEB_MWH int, WEB_KM int, URL string);
insert into REN_DIST_CONCELHOS values
  ('Barcelos', 'Braga', 2022, 10679, 427975, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=171'),
  ('Barcelos', 'Braga', 2023, 10888, 378083, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=171'),
  ('Barcelos', 'Braga', 2024, 10943, 394167, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=171'),
  ('Barcelos', 'Braga', 2025, 10994, 318260, 195, 857, 10994, 317551, 259, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=171'),
  ('Braga', 'Braga', 2022, 50363, 393863, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=172'),
  ('Braga', 'Braga', 2023, 50670, 361437, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=172'),
  ('Braga', 'Braga', 2024, 50882, 355159, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=172'),
  ('Braga', 'Braga', 2025, 50962, 303132, 558, 1741, 50962, 301806, 659, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=172'),
  ('Caminha', 'Viana do Castelo', 2022, 3323, 7848, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=173'),
  ('Caminha', 'Viana do Castelo', 2023, 3462, 6966, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=173'),
  ('Caminha', 'Viana do Castelo', 2024, 3518, 8144, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=173'),
  ('Caminha', 'Viana do Castelo', 2025, 3580, 8580, 50, 175, 3580, 8594, 76, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=173'),
  ('Esposende', 'Braga', 2022, 6607, 55911, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=174'),
  ('Esposende', 'Braga', 2023, 6711, 53154, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=174'),
  ('Esposende', 'Braga', 2024, 6840, 51410, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=174'),
  ('Esposende', 'Braga', 2025, 6950, 53959, 108, 169, 6950, 53825, 130, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=174'),
  ('Fafe', 'Braga', 2022, 5116, 157000, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=175'),
  ('Fafe', 'Braga', 2023, 5241, 141071, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=175'),
  ('Fafe', 'Braga', 2024, 5364, 157428, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=175'),
  ('Fafe', 'Braga', 2025, 5352, 146356, 83, 377, 5352, 146199, 103, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=175'),
  ('Felgueiras', 'Porto', 2022, 5633, 17699, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=176'),
  ('Felgueiras', 'Porto', 2023, 5689, 17780, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=176'),
  ('Felgueiras', 'Porto', 2024, 5675, 18657, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=176'),
  ('Felgueiras', 'Porto', 2025, 5673, 18738, 98, 164, 5673, 18846, 113, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=176'),
  ('Gondomar', 'Porto', 2022, 26159, 101656, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=177'),
  ('Gondomar', 'Porto', 2023, 26150, 98341, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=177'),
  ('Gondomar', 'Porto', 2024, 26064, 100687, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=177'),
  ('Gondomar', 'Porto', 2025, 25886, 89769, 314, 693, 25886, 89740, 363, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=177'),
  ('Guimarães', 'Braga', 2022, 24386, 839172, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=178'),
  ('Guimarães', 'Braga', 2023, 24923, 701877, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=178'),
  ('Guimarães', 'Braga', 2024, 25268, 663397, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=178'),
  ('Guimarães', 'Braga', 2025, 25687, 510449, 340, 1827, 25687, 508950, 448, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=178'),
  ('Lousada', 'Porto', 2022, 3512, 15928, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=179'),
  ('Lousada', 'Porto', 2023, 3508, 15517, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=179'),
  ('Lousada', 'Porto', 2024, 3534, 15463, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=179'),
  ('Lousada', 'Porto', 2025, 3787, 16415, 84, 728, 3787, 16280, 93, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=179'),
  ('Maia', 'Porto', 2022, 28236, 441411, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=180'),
  ('Maia', 'Porto', 2023, 28254, 467881, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=180'),
  ('Maia', 'Porto', 2024, 28151, 482948, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=180'),
  ('Maia', 'Porto', 2025, 27981, 434806, 361, 376, 27981, 428911, 445, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=180'),
  ('Matosinhos', 'Porto', 2022, 32307, 429555, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=181'),
  ('Matosinhos', 'Porto', 2023, 32381, 428392, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=181'),
  ('Matosinhos', 'Porto', 2024, 32193, 429714, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=181'),
  ('Matosinhos', 'Porto', 2025, 32176, 390827, 340, 873, 32176, 390603, 409, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=181'),
  ('Paredes', 'Porto', 2022, 6386, 31580, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=183'),
  ('Paredes', 'Porto', 2023, 6388, 28660, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=183'),
  ('Paredes', 'Porto', 2024, 6469, 25998, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=183'),
  ('Paredes', 'Porto', 2025, 6494, 28861, 95, 82, 6494, 28808, 108, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=183'),
  ('Paredes de Coura', 'Viana do Castelo', 2022, 3, 1498, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=184'),
  ('Paredes de Coura', 'Viana do Castelo', 2023, 13, 4714, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=184'),
  ('Paredes de Coura', 'Viana do Castelo', 2024, 254, 8624, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=184'),
  ('Paredes de Coura', 'Viana do Castelo', 2025, 288, 6972, 17, 317, 288, 7113, 23, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=184'),
  ('Paços de Ferreira', 'Porto', 2022, 3616, 21809, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=182'),
  ('Paços de Ferreira', 'Porto', 2023, 3677, 20953, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=182'),
  ('Paços de Ferreira', 'Porto', 2024, 3838, 22170, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=182'),
  ('Paços de Ferreira', 'Porto', 2025, 3910, 24243, 60, 260, 3910, 24209, 82, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=182'),
  ('Penafiel', 'Porto', 2022, 3185, 42558, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=185'),
  ('Penafiel', 'Porto', 2023, 3176, 43771, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=185'),
  ('Penafiel', 'Porto', 2024, 3151, 42342, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=185'),
  ('Penafiel', 'Porto', 2025, 3117, 43971, 59, 34, 3117, 43892, 65, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=185'),
  ('Ponte de Lima', 'Viana do Castelo', 2022, 2038, 8917, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=186'),
  ('Ponte de Lima', 'Viana do Castelo', 2023, 2049, 9049, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=186'),
  ('Ponte de Lima', 'Viana do Castelo', 2024, 2060, 11796, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=186'),
  ('Ponte de Lima', 'Viana do Castelo', 2025, 2091, 12986, 45, 269, 2091, 13138, 48, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=186'),
  ('Porto', 'Porto', 2022, 35681, 512442, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=187'),
  ('Porto', 'Porto', 2023, 36046, 578321, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=187'),
  ('Porto', 'Porto', 2024, 36280, 591857, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=187'),
  ('Porto', 'Porto', 2025, 36378, 517506, 412, 979, 36378, 516096, 474, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=187'),
  ('Póvoa de Varzim', 'Porto', 2022, 13626, 54722, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=188'),
  ('Póvoa de Varzim', 'Porto', 2023, 13726, 56361, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=188'),
  ('Póvoa de Varzim', 'Porto', 2024, 13827, 62427, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=188'),
  ('Póvoa de Varzim', 'Porto', 2025, 13997, 66989, 135, 332, 13997, 67044, 154, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=188'),
  ('Santo Tirso', 'Porto', 2022, 6360, 255100, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=189'),
  ('Santo Tirso', 'Porto', 2023, 6486, 241610, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=189'),
  ('Santo Tirso', 'Porto', 2024, 6534, 246391, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=189'),
  ('Santo Tirso', 'Porto', 2025, 6642, 261318, 165, 570, 6642, 260400, 224, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=189'),
  ('Trofa', 'Porto', 2022, 6043, 89484, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=190'),
  ('Trofa', 'Porto', 2023, 6079, 102966, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=190'),
  ('Trofa', 'Porto', 2024, 6106, 106451, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=190'),
  ('Trofa', 'Porto', 2025, 6108, 104207, 105, 213, 6108, 104104, 123, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=190'),
  ('Valença', 'Viana do Castelo', 2022, 1267, 9875, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=191'),
  ('Valença', 'Viana do Castelo', 2023, 1376, 11887, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=191'),
  ('Valença', 'Viana do Castelo', 2024, 1399, 12414, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=191'),
  ('Valença', 'Viana do Castelo', 2025, 1395, 12690, 40, 72, 1395, 12717, 42, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=191'),
  ('Valongo', 'Porto', 2022, 16189, 58466, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=192'),
  ('Valongo', 'Porto', 2023, 16328, 56612, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=192'),
  ('Valongo', 'Porto', 2024, 16307, 57006, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=192'),
  ('Valongo', 'Porto', 2025, 16279, 57656, 193, 306, 16279, 57281, 227, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=192'),
  ('Viana do Castelo', 'Viana do Castelo', 2022, 13796, 131505, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=193'),
  ('Viana do Castelo', 'Viana do Castelo', 2023, 14121, 125944, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=193'),
  ('Viana do Castelo', 'Viana do Castelo', 2024, 14323, 128754, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=193'),
  ('Viana do Castelo', 'Viana do Castelo', 2025, 14502, 137193, 239, 1506, 14502, 137250, 279, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=193'),
  ('Vila Nova de Cerveira', 'Viana do Castelo', 2022, 664, 21448, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=195'),
  ('Vila Nova de Cerveira', 'Viana do Castelo', 2023, 672, 17289, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=195'),
  ('Vila Nova de Cerveira', 'Viana do Castelo', 2024, 704, 21425, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=195'),
  ('Vila Nova de Cerveira', 'Viana do Castelo', 2025, 722, 20813, 30, 182, 722, 20733, 38, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=195'),
  ('Vila Nova de Famalicão', 'Braga', 2022, 18539, 779218, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=196'),
  ('Vila Nova de Famalicão', 'Braga', 2023, 18779, 667473, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=196'),
  ('Vila Nova de Famalicão', 'Braga', 2024, 18996, 645548, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=196'),
  ('Vila Nova de Famalicão', 'Braga', 2025, 19259, 567851, 340, 1820, 19259, 566158, 428, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=196'),
  ('Vila Nova de Gaia', 'Porto', 2022, 55103, 811195, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=197'),
  ('Vila Nova de Gaia', 'Porto', 2023, 55065, 796168, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=197'),
  ('Vila Nova de Gaia', 'Porto', 2024, 55194, 775604, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=197'),
  ('Vila Nova de Gaia', 'Porto', 2025, 55169, 782371, 699, 1787, 55169, 782278, 816, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=197'),
  ('Vila Verde', 'Braga', 2022, 3977, 16528, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=198'),
  ('Vila Verde', 'Braga', 2023, 4044, 16182, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=198'),
  ('Vila Verde', 'Braga', 2024, 4160, 18862, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=198'),
  ('Vila Verde', 'Braga', 2025, 4262, 23669, 125, 781, 4262, 23635, 144, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=198'),
  ('Vila do Conde', 'Porto', 2022, 16539, 143306, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=194'),
  ('Vila do Conde', 'Porto', 2023, 16762, 136475, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=194'),
  ('Vila do Conde', 'Porto', 2024, 16857, 122725, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=194'),
  ('Vila do Conde', 'Porto', 2025, 17069, 109133, 272, 766, 17069, 108658, 336, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=194'),
  ('Vizela', 'Braga', 2022, 3432, 145410, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=199'),
  ('Vizela', 'Braga', 2023, 3545, 152513, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=199'),
  ('Vizela', 'Braga', 2024, 3671, 128586, null, null, null, null, null, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=199'),
  ('Vizela', 'Braga', 2025, 3811, 118171, 40, 458, 3811, 117429, 56, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=199');

-- The renewable gas each concelho could inject, as the PDIRD 2026 projects it (Anexo 3, pp. 208 to 215: MWh a year, the
-- concelho's consumption and the share of it replaced, as printed). Gondomar has no project in process at DGEG yet;
-- Penafiel and Vila do Conde are printed with the same 51 596 MWh.
create or replace table REN_DIST_RENOVAVEL_CONCELHOS (CONCELHO string, INJECAO_MWH int, CONSUMO_MWH int, SUBSTITUICAO_PCT float, URL string);
insert into REN_DIST_RENOVAVEL_CONCELHOS values
  ('Barcelos', 185747, 317551, 58, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=208'),
  ('Braga', 33331, 301806, 11, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=209'),
  ('Gondomar', 66043, 89740, 74, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=210'),
  ('Paredes', 17542, 28808, 61, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=211'),
  ('Penafiel', 51596, 43892, 118, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=212'),
  ('Vila do Conde', 51596, 108658, 47, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=213'),
  ('Vila Nova de Famalicão', 165108, 566158, 29, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=214'),
  ('Viana do Castelo', 14401, 137250, 10.5, 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=215');

-- ERSE's ranking of the eleven distribution operators in 2025 (commercial quality, local services): readings within 64
-- days and emergencies reached within 60 minutes, % (Figuras 4.2-2 and 5.2-1).
-- PADRAO is the standard that applies to the operator where a document gives it, and CUMPRE what ERSE says of it. Readings:
-- 98% for operators with less than 15% of their meters inside the client's premises, 96% for the others (p30); REN
-- Portgás's is 98% (its quality report), Lisboagás's 96%, and only Lisboagás misses its standard (p31). Emergencies: 85%
-- for all, and only Tagusgás misses it (p34).
create or replace table REN_DIST_RANKING (ORD string, INDICADOR string, PCT float, PADRAO float, CUMPRE boolean, URL string);
insert into REN_DIST_RANKING values
  ('Paxgás', 'LEITURAS_64_DIAS', 99.3, null, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('Setgás', 'LEITURAS_64_DIAS', 99.3, null, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('Tagusgás', 'LEITURAS_64_DIAS', 99.2, null, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('Lusitaniagás', 'LEITURAS_64_DIAS', 99.0, null, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('REN Portgás', 'LEITURAS_64_DIAS', 98.5, 98, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('Sonorgás', 'LEITURAS_64_DIAS', 98.3, null, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('Beiragás', 'LEITURAS_64_DIAS', 98.1, null, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('Duriensegás', 'LEITURAS_64_DIAS', 97.9, null, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('Medigás', 'LEITURAS_64_DIAS', 97.8, null, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('Dianagás', 'LEITURAS_64_DIAS', 97.8, null, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('Lisboagás', 'LEITURAS_64_DIAS', 94.9, 96, false, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('REN Portgás', 'EMERGENCIAS_60_MIN', 99.2, 85, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('Dianagás', 'EMERGENCIAS_60_MIN', 97.0, 85, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('Setgás', 'EMERGENCIAS_60_MIN', 96.1, 85, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('Lusitaniagás', 'EMERGENCIAS_60_MIN', 93.2, 85, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('Paxgás', 'EMERGENCIAS_60_MIN', 93.1, 85, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('Duriensegás', 'EMERGENCIAS_60_MIN', 92.3, 85, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('Sonorgás', 'EMERGENCIAS_60_MIN', 91.9, 85, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('Beiragás', 'EMERGENCIAS_60_MIN', 89.4, 85, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('Lisboagás', 'EMERGENCIAS_60_MIN', 88.2, 85, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('Medigás', 'EMERGENCIAS_60_MIN', 87.4, 85, true, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('Tagusgás', 'EMERGENCIAS_60_MIN', 84.4, 85, false, 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34');

-- REN Portgás's readings in 2025 by quarter and the year, and 2024 (Quadro 13 of its quality report; QUARTER null = the year).
create or replace table REN_DIST_READINGS (INDICADOR string, YEAR int, QUARTER int, N int, URL string);
insert into REN_DIST_READINGS values
  ('LEITURAS_ORD', 2025, 1, 651699, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_ORD', 2025, 2, 639941, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_ORD', 2025, 3, 649537, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_ORD', 2025, 4, 642979, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_ORD', 2025, null, 2584156, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_ORD', 2024, null, 2571935, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_CLIENTES', 2025, 1, 206603, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_CLIENTES', 2025, 2, 193676, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_CLIENTES', 2025, 3, 189047, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_CLIENTES', 2025, 4, 173751, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_CLIENTES', 2025, null, 763077, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_CLIENTES', 2024, null, 857797, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_64_DIAS', 2025, 1, 843188, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_64_DIAS', 2025, 2, 823335, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_64_DIAS', 2025, 3, 830667, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_64_DIAS', 2025, 4, 798955, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_64_DIAS', 2025, null, 3296145, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('LEITURAS_64_DIAS', 2024, null, 3372739, 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18');

-- ---------- Gases renováveis: the dated milestones the documents record (a planned date says so) ----------
-- PRECISAO says how much of DIA the document gives: the day, or only the month.
create or replace table REN_GAS_RENEWABLE_MILESTONES (DIA date, PRECISAO string, TEMA string, MARCO string, URL string);
insert into REN_GAS_RENEWABLE_MILESTONES values
  ('2022-01-19', 'dia', 'hidrogenio', 'Regulamento da RNTG de 2022 fixa a quota de outros gases em 5% até 2025 (revogado em 2025)', 'https://files.dre.pt/2s/2022/01/013000002/0005900110.pdf#page=2'),
  ('2025-02-28', 'dia', 'hidrogenio', 'Regulamento da Rede Nacional de Distribuição de Gás: até 20% de hidrogénio em volume', 'https://files.diariodarepublica.pt/2s/2025/02/042000000/0014600221.pdf#page=3'),
  ('2025-03-13', 'dia', 'hidrogenio', 'Regulamento da Rede Nacional de Transporte de Gás: até 10% de hidrogénio', 'https://files.diariodarepublica.pt/2s/2025/03/051000000/0020300265.pdf#page=3'),
  ('2025-06-24', 'dia', 'hidrogenio', 'A ERSE aprova o projeto-piloto H2 Braga, 18 meses com misturas até 10%', 'https://www.erse.pt/media/4e5n4ezm/comunicado_pp-ren-h2.pdf#page=1'),
  ('2025-11-04', 'dia', 'biometano', 'Primeira descarga de uma cisterna de BioGNL numa UAG do Sistema Nacional de Gás', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=168'),
  ('2026-02-01', 'mes', 'hidrogenio', 'Comissionamento do H2 Braga previsto para o início de fevereiro de 2026', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=73');

-- ---------- Published figures, with the words and the page of the document they come from ----------
-- Read in each PDF on 5 December 2026; the page in the URL is the PDF's page.
create or replace table REN_GAS_SOURCES (ID string, TITLE string, PUBLISHER string, PUBLISHED string, URL string);
insert into REN_GAS_SOURCES values
  ('DT25', 'Dados Técnicos 2025', 'REN', 'março de 2026', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf'),
  ('RI25', 'Relatório Integrado 2025', 'REN', 'março de 2026', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf'),
  ('PDIRG', 'PDIRG 2026-2035, proposta inicial', 'REN', 'março de 2025', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf'),
  ('ENTSOG', 'Transparency Platform: fluxos físicos, poder calorífico e capacidade firme', 'ENTSOG', 'dados diários', 'https://transparency.entsog.eu/'),
  ('MIBGAS', 'Ficheiros anuais de negociação e preços de desequilíbrio', 'MIBGAS', 'dados diários', 'https://www.mibgas.es/en/file-access'),
  ('QSG25', 'Relatório da qualidade de serviço técnica do setor do gás 2025', 'ERSE', 'setembro de 2026', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf'),
  ('BI4T25', 'Boletim das infraestruturas de gás, 4.º trimestre de 2025', 'ERSE', 'março de 2026', 'https://www.erse.pt/media/cy5hrjtk/boletim-erse-infra-4%C2%BA-t-2025.pdf'),
  ('PQS25', 'Relatório anual de qualidade de serviço 2025', 'REN Portgás', 'maio de 2026', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf'),
  ('PDIRD26', 'PDIRD 2026, período 2027-2031', 'REN Portgás', '30 de abril de 2026', 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf'),
  ('QSC25', 'Qualidade de serviço comercial 2025, serviços locais e remotos', 'ERSE', 'outubro de 2026', 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf'),
  ('PGWEB', 'Autarquias: dados de cada concelho, relativos ao final de 2025', 'REN Portgás', 'página web', 'https://www.portgas.pt/autarquias/'),
  ('CAOP25', 'Carta Administrativa Oficial de Portugal 2025, municípios', 'Direção-Geral do Território', 'API de dados', 'https://ogcapi.dgterritorio.gov.pt/collections/municipios'),
  ('D3264', 'Despacho n.º 3264/2025, Regulamento da Rede Nacional de Transporte de Gás', 'DGEG', 'Diário da República de 13 de março de 2025', 'https://files.diariodarepublica.pt/2s/2025/03/051000000/0020300265.pdf'),
  ('D2791', 'Despacho n.º 2791/2025, Regulamento da Rede Nacional de Distribuição de Gás', 'DGEG', 'Diário da República de 28 de fevereiro de 2025', 'https://files.diariodarepublica.pt/2s/2025/02/042000000/0014600221.pdf'),
  ('D806', 'Despacho n.º 806-C/2022, regulamento da RNTG revogado em 2025', 'DGEG', 'Diário da República de 19 de janeiro de 2022', 'https://files.dre.pt/2s/2022/01/013000002/0005900110.pdf'),
  ('RQS26', 'Regulamento da Qualidade de Serviço, versão consolidada', 'ERSE', 'janeiro de 2026', 'https://www.erse.pt/media/sxlhtvlp/rqs_regulamento-da-qualidade-de-servi%C3%A7o_consolidado-2026.pdf'),
  ('RCM41', 'Resolução do Conselho de Ministros n.º 41/2024, Plano de Ação para o Biometano 2024-2040', 'Governo', 'Diário da República de 15 de março de 2024', 'https://files.diariodarepublica.pt/1s/2024/03/05400/0003000080.pdf'),
  ('H2BRAGA', 'ERSE aprova projeto-piloto de injeção de hidrogénio para testes na rede de transporte de gás', 'ERSE', '24 de junho de 2025', 'https://www.erse.pt/media/4e5n4ezm/comunicado_pp-ren-h2.pdf');

create or replace table REN_GAS_PUBLISHED_FACTS (ID string, PAGINA string, NOME string, VALOR float, UNIDADE string, QUOTE string, URL string);
insert into REN_GAS_PUBLISHED_FACTS values
  ('CONSUMO_2025_DT', 'sistema-gas', 'Consumo de gás em 2025', 45.0, 'TWh', 'Em 2025, o consumo de gás totalizou 45,0 TWh (3,8 bcm)', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('CONSUMO_2025_DT_QUADRO', 'sistema-gas', 'Consumo de gás em 2025, no quadro da evolução do consumo', 45029, 'GWh', 'Consumo Consumption 45 029', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=13'),
  ('CONSUMO_2025_RI', 'sistema-gas', 'Consumo de gás em 2025, no Relatório Integrado', 45.2, 'TWh', '45,2 TWh CONSUMO DE GÁS em 2025', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=51'),
  ('CONSUMO_2025_RI_P23', 'sistema-gas', 'Consumo de gás em 2025, na secção de procura do Relatório Integrado', 45.0, 'TWh', 'em 2025, o consumo situou-se em 45,0 TWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=23'),
  ('ELETRICO_2025', 'sistema-gas', 'Consumo para produção de eletricidade em 2025', 13.8, 'TWh', 'No segmento de produção de energia elétrica o consumo situou-se em 13,8 TWh, 93% acima do ano anterior', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('CONVENCIONAL_2025', 'sistema-gas', 'Consumo no segmento convencional em 2025', 31.2, 'TWh', 'o consumo situou-se em 31,2 TWh, com uma contração de 6,4% face ao ano anterior', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('ABAIXO_2017_DT', 'sistema-gas', 'Consumo de 2025 abaixo do máximo de 2017', 35, '%', 'Este consumo ficou a 35% do máximo histórico registado em 2017.', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('ABAIXO_2017_RI', 'sistema-gas', 'Consumo de 2025 abaixo do máximo de 2017, no Relatório Integrado', 55, '%', '55% abaixo do consumo anual máximo do sistema nacional, registado em 2017', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=23'),
  ('PONTA_2025', 'sistema-gas', 'Ponta horária de 2025, a 20 de janeiro das 19h às 20h', 10.7, 'GWh', '10,7 20 jan 19-20h', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=14'),
  ('DIA_MAXIMO_2025', 'sistema-gas', 'Dia de maior consumo de 2025, 20 de janeiro', 185, 'GWh', '2025 20 jan 185', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=14'),
  ('TRANSPORTADO_2025_DT', 'sistema-gas', 'Gás transportado pela RNTG em 2025', 49.1, 'TWh', 'Em 2025 a RNTG transportou 49,1 TWh', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('TRANSPORTADO_2025_RI', 'sistema-gas', 'Gás transportado pela RNTG em 2025, no Relatório Integrado', 49.2, 'TWh', '49,2 TWh GÁS TRANSPORTADO PELA RNTG', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=51'),
  ('KM_GASODUTO_2025', 'sistema-gas', 'Comprimento dos gasodutos da RNTG no fim de 2025', 1375, 'km', 'km de Gasoduto km of Gas Pipelines 1 375', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=15'),
  ('SINES_PESO_DT', 'sistema-gas', 'Peso do terminal de Sines no aprovisionamento de 2025', 97, '%', 'representando 97% do aprovisionamento nacional', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('SINES_PESO_RI', 'sistema-gas', 'Peso do terminal de Sines nas entradas no sistema de 2025, repartidas entre Sines, o VIP Ibérico e o biometano, no Relatório Integrado', 95, '%', 'foram de 95%, 5% e 0,01% em 2025, respetivamente', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=64'),
  ('IMPORTACAO_2025_TEXTO', 'sistema-gas', 'Importações pelas interligações com Espanha em 2025, no texto', 1.5, 'TWh', 'importações de 1,5 TWh', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('IMPORTACAO_2025_QUADRO', 'sistema-gas', 'Entradas pelas interligações em 2025, no quadro de entradas e saídas', 2717, 'GWh', 'Interligações Interconnections 2 717', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=12'),
  ('EXPORTACAO_2025_TEXTO', 'sistema-gas', 'Exportações pelas interligações com Espanha em 2025, no texto', 3.4, 'TWh', 'registaram 3,4 TWh, um valor 62% inferior ao registado no ano anterior', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('EXPORTACAO_2025_QUADRO', 'sistema-gas', 'Saídas pelas interligações em 2025, no quadro de entradas e saídas', 4600, 'GWh', 'Interligações Interconnections 4 600', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=12'),
  ('VIP_IMPORTACAO', 'sistema-gas', 'Capacidade de importação do VIP Ibérico (Campo Maior e Valença do Minho)', 144, 'GWh/d', 'apresenta um valor de importação de 144 GWh/d e de exportação de 80 GWh/d', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=52'),
  ('VIP_EXPORTACAO', 'sistema-gas', 'Capacidade de exportação do VIP Ibérico', 80, 'GWh/d', 'apresenta um valor de importação de 144 GWh/d e de exportação de 80 GWh/d', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=52'),
  ('CAMPO_MAIOR_ENTRADA', 'sistema-gas', 'Capacidade de entrada da interligação de Campo Maior', 134, 'GWh/d', 'Capacidade de entrada: 134 GWh/d, equivalente a 470 000 m3(n)/h', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=52'),
  ('CAMPO_MAIOR_SAIDA', 'sistema-gas', 'Capacidade de saída da interligação de Campo Maior', 55, 'GWh/d', 'Capacidade de saída: 55 GWh/d, equivalente a 193000 m3(n)/h', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=52'),
  ('VALENCA_ENTRADA', 'sistema-gas', 'Capacidade de entrada da interligação de Valença do Minho', 10, 'GWh/d', 'Capacidade de entrada: 10 GWh/d, equivalente a 35 000 m3(n)/h', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=52'),
  ('VALENCA_SAIDA', 'sistema-gas', 'Capacidade de saída da interligação de Valença do Minho', 25, 'GWh/d', 'Capacidade de saída: 25 GWh/d, equivalente a 88 000 m3(n)/h', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=52'),
  ('SINES_RECECAO', 'sistema-gas', 'Capacidade de receção na rede de transporte do gás regaseificado em Sines', 229, 'GWh/d', 'a capacidade de receção de gás regaseificado na RNTG (a partir do TGNL de Sines) corresponde a 229 GWh/d', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=52'),
  ('SINES_REGASEIFICACAO', 'sistema-gas', 'Capacidade de regaseificação instalada em Sines', 321, 'GWh/d', 'A capacidade de regaseificação instalada no TGNL de Sines é de 321 GWh/d', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=52'),
  ('MIBGAS_VOLUME_2025', 'sistema-gas', 'Gás transacionado na plataforma do MIBGAS em 2025 (Portugal)', 1220026, 'MWh', 'No total do ano de 2025 foram transacionados 1.220.026 MWh de gás na plataforma do MIBGAS', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=64'),
  ('MIBGAS_AGENTES_2025', 'sistema-gas', 'Agentes inscritos no MIBGAS no fim de 2025', 32, null, 'o valor de agentes inscritos na plataforma ascendeu a 32 (mais cinco que no ano anterior)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=64'),
  ('COMPENSACAO_COMPRA_N', 'sistema-gas', 'Ações de compensação da rede para comprar gás em 2025', 54, null, '54 ações de compensação da rede, para a compra de gás, num total de 320.930 MWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=65'),
  ('COMPENSACAO_COMPRA_MWH', 'sistema-gas', 'Gás comprado em ações de compensação da rede em 2025', 320930, 'MWh', '54 ações de compensação da rede, para a compra de gás, num total de 320.930 MWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=65'),
  ('COMPENSACAO_VENDA_N', 'sistema-gas', 'Ações de compensação da rede para vender gás em 2025', 31, null, '31 ações de compensação da rede, para a venda de gás, num total de 200.380 MWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=65'),
  ('COMPENSACAO_VENDA_MWH', 'sistema-gas', 'Gás vendido em ações de compensação da rede em 2025', 200380, 'MWh', '31 ações de compensação da rede, para a venda de gás, num total de 200.380 MWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=65'),
  ('GNL_NAVIOS_2025', 'terminal-gnl', 'Navios descarregados no terminal de Sines em 2025', 46, null, 'No terminal de GNL de Sines descarregaram 46 navios, menos 7 do que no ano anterior, correspondentes a 47,7 TWh de gás natural', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('GNL_DESCARGA_2025', 'terminal-gnl', 'Energia descarregada no terminal de Sines em 2025', 47.7, 'TWh', 'No terminal de GNL de Sines descarregaram 46 navios, menos 7 do que no ano anterior, correspondentes a 47,7 TWh de gás natural', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('GNL_ORIGEM_NIGERIA_2025', 'terminal-gnl', 'Peso da Nigéria no gás recebido em Sines em 2025, em energia', 52, '%', 'A Nigéria com 52% do total e Estados Unidos da América com 41% foram as principais origens do gás recebido', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('GNL_ORIGEM_EUA_2025', 'terminal-gnl', 'Peso dos Estados Unidos no gás recebido em Sines em 2025, em energia', 41, '%', 'A Nigéria com 52% do total e Estados Unidos da América com 41% foram as principais origens do gás recebido', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('GNL_DESCARGAS_NIGERIA_2025', 'terminal-gnl', 'Peso da Nigéria nas operações de descarga de 2025', 50, '%', 'A Nigéria foi o principal país de origem do total de navios metaneiros recebidos, representando 50% das operações de descarga, seguida dos Estados Unidos da América (EUA), com 43%', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=55'),
  ('GNL_DESCARGAS_EUA_2025', 'terminal-gnl', 'Peso dos Estados Unidos nas operações de descarga de 2025', 43, '%', 'A Nigéria foi o principal país de origem do total de navios metaneiros recebidos, representando 50% das operações de descarga, seguida dos Estados Unidos da América (EUA), com 43%', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=55'),
  ('GNL_DESCARGAS_RUSSIA_2025', 'terminal-gnl', 'Peso da Rússia nas operações de descarga de 2025', 7, '%', 'Os restantes 7% das operações de descarga tiveram origem na Rússia', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=55'),
  ('GNL_VOLUME_2025', 'terminal-gnl', 'Volume de GNL descarregado em 2025', 7083533, 'm3', 'Em 2025, o volume total de GNL descarregado no Terminal de GNL atingiu 7 083 533 m3 (GNL)', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=55'),
  ('GNL_EMISSAO_2025', 'terminal-gnl', 'Gás injetado na rede pelo terminal em 2025', 44.6, 'TWh', 'O terminal injetou na rede 44,6 TWh, menos 4,5% do que no ano anterior', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('GNL_EMISSAO_MAX_2025', 'terminal-gnl', 'Maior emissão diária do terminal para a rede em 2025, a 14 de janeiro', 186.3, 'GWh', 'O máximo de emissão diária do Terminal para a rede aconteceu no dia 14 de janeiro, com um total de 186,3 GWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=67'),
  ('GNL_SINES_COMERCIAL', 'terminal-gnl', 'Capacidade de Sines disponível para fins comerciais', 200, 'GWh/d', 'Capacidade disponível para fins comerciais dos pontos relevantes GWh/dia Mm3(n)/dia Sines 200 17', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=57'),
  ('GNL_TANQUES_PDIRG', 'terminal-gnl', 'Capacidade de armazenagem de GNL em Sines', 2569, 'GWh', 'A capacidade de armazenagem é de 2 569 GWh, correspondente a dois tanques de 120 000 m3 de GNL e um tanque de 150 000 m3 de GNL', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=53'),
  ('GNL_TANQUES_RI', 'terminal-gnl', 'Capacidade de armazenagem de GNL em Sines, no Relatório Integrado', 2874, 'GWh', 'A capacidade de armazenagem é de 2.874 GWh, correspondente a dois tanques de 120.000 m3 de GNL e um tanque de 150.000 m3 de GNL', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=57'),
  ('GNL_NAVIOS_ANO_CAP', 'terminal-gnl', 'Capacidade de receção anual de navios metaneiros', 72, null, 'Capacidade de receção anual, 72 navios metaneiros por ano com volumes entre 40 000 e 216 000 m3 de GNL', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('GNL_NAVIO_MAX', 'terminal-gnl', 'Maior navio metaneiro que o terminal recebe', 216000, 'm3', 'Capacidade de receção anual, 72 navios metaneiros por ano com volumes entre 40 000 e 216 000 m3 de GNL', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('GNL_DESCARGA_M3H', 'terminal-gnl', 'Capacidade de descarga de navios', 10000, 'm3/h', 'Capacidade de descarga: 10 000 m3/h de GNL', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('GNL_REGAS_M3NH', 'terminal-gnl', 'Capacidade horária de regaseificação', 1350000, 'm3(n)/h', 'Capacidade horária: 1 350 000 m3(n)/h (6x 225 000 m3(n)/h por vaporizador)', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('GNL_CARGA_NAVIOS_M3H', 'terminal-gnl', 'Capacidade de carregamento de navios metaneiros', 1500, 'm3/h', 'Carregamento de navios metaneiros 1 500 m3/h de GNL', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('GNL_BAIAS', 'terminal-gnl', 'Baías de enchimento de cisternas', 3, null, 'Baías de enchimento de GNL Capacidade horária: 195 m3/h de GNL (3 baías)', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('GNL_BAIAS_M3H', 'terminal-gnl', 'Capacidade das baías de enchimento de cisternas', 195, 'm3/h', 'Baías de enchimento de GNL Capacidade horária: 195 m3/h de GNL (3 baías)', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('GNL_CISTERNAS_2025', 'terminal-gnl', 'Cisternas abastecidas no terminal em 2025', 7546, null, 'abasteceu 7546 cisternas de GNL, correspondentes a 2,2 TWh, dos quais 0,5 TWh destinados à região autónoma da Madeira', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('GNL_CISTERNAS_TWH_2025', 'terminal-gnl', 'Energia expedida por cisterna em 2025', 2.2, 'TWh', 'abasteceu 7546 cisternas de GNL, correspondentes a 2,2 TWh, dos quais 0,5 TWh destinados à região autónoma da Madeira', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('GNL_MADEIRA_2025', 'terminal-gnl', 'Energia expedida por cisterna para a Madeira em 2025', 0.5, 'TWh', 'abasteceu 7546 cisternas de GNL, correspondentes a 2,2 TWh, dos quais 0,5 TWh destinados à região autónoma da Madeira', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('GNL_CISTERNAS_ERSE_2025', 'terminal-gnl', 'Cisternas abastecidas em 2025 a mais do que em 2024, segundo a ERSE', 214, null, 'O número de cisternas abastecidas foi de 7 546 cisternas de GNL, correspondendo a mais 214 cisternas face ao ano anterior', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=19'),
  ('GNL_CISTERNAS_RI_2025', 'terminal-gnl', 'Cisternas expedidas em 2025, no Relatório Integrado', 8868, null, 'Ao total de saídas do TGNL acrescem 2,2 TWh de GNL expedidos por via rodoviária, equivalentes a 8.868 cisternas', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=67'),
  ('GNL_ATRASO_CISTERNAS_2025', 'terminal-gnl', 'Enchimentos de cisternas com atraso (mais de duas horas) em 2025', 14, '%', 'o número de enchimentos de cisternas com atraso, isto é, com tempo de enchimento superior a duas horas, correspondeu no ano 2025 a aproximadamente 14% do número total de enchimentos', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=59'),
  ('GNL_ATRASO_BAIAS_2025', 'terminal-gnl', 'Atrasos de enchimento de 2025 por indisponibilidade das baías', 90, '%', 'Destaca-se a indisponibilidade das baías de enchimento (90% dos casos), a necessidade de arrefecimento das cisternas (5% dos casos) e a indisponibilidade de operação (4% dos casos)', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=59'),
  ('GNL_ATRASO_ARREFECIMENTO_2025', 'terminal-gnl', 'Atrasos de enchimento de 2025 por arrefecimento das cisternas', 5, '%', 'Destaca-se a indisponibilidade das baías de enchimento (90% dos casos), a necessidade de arrefecimento das cisternas (5% dos casos) e a indisponibilidade de operação (4% dos casos)', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=59'),
  ('GNL_ATRASO_OPERACAO_2025', 'terminal-gnl', 'Atrasos de enchimento de 2025 por indisponibilidade de operação', 4, '%', 'Destaca-se a indisponibilidade das baías de enchimento (90% dos casos), a necessidade de arrefecimento das cisternas (5% dos casos) e a indisponibilidade de operação (4% dos casos)', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=59'),
  ('ARM_CAVIDADES', 'armazenamento', 'Cavidades em operação no Carriço no fim de 2024', 6, null, 'Total de seis cavidades em operação, com uma capacidade total de armazenamento de 3 839 GWh (322,6 Mm3)', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('ARM_CAPACIDADE_PDIRG', 'armazenamento', 'Capacidade de armazenamento do Carriço', 3839, 'GWh', 'Total de seis cavidades em operação, com uma capacidade total de armazenamento de 3 839 GWh (322,6 Mm3)', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('ARM_VOLUME_PDIRG', 'armazenamento', 'Volume de armazenamento do Carriço, no PDIRG', 322.6, 'Mm3', 'Total de seis cavidades em operação, com uma capacidade total de armazenamento de 3 839 GWh (322,6 Mm3)', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('ARM_CAPACIDADE_RI', 'armazenamento', 'Capacidade de armazenamento do Carriço, no Relatório Integrado', 3967, 'GWh', 'Total de seis cavidades em operação, com uma capacidade total de armazenamento de 3.967 GWh (322,6 Mm3(n))', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=57'),
  ('ARM_VOLUME_DT', 'armazenamento', 'Volume de armazenamento do Carriço, nos Dados Técnicos', 332, 'Mm3', 'Capacidade de Armazenamento GN [Mm3] NG Storage Capacity [Mm3] 332 332', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=15'),
  ('ARM_COMERCIAL', 'armazenamento', 'Capacidade disponível para fins comerciais no produto anual de armazenamento', 3570, 'GWh', 'O valor percentual é calculado com base na capacidade disponível para fins comerciais no produto anual de armazenamento (3 570 GWh)', 'https://www.erse.pt/media/cy5hrjtk/boletim-erse-infra-4%C2%BA-t-2025.pdf#page=2'),
  ('ARM_INJECAO_CAP', 'armazenamento', 'Capacidade de injeção do Carriço', 24, 'GWh/d', 'Capacidade de injeção de 24 GWh/d (equivalente a 83 000 m3(n)/h)', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('ARM_EXTRACAO_CAP_ALTA', 'armazenamento', 'Capacidade de extração do Carriço com as cavidades acima de 60%', 129, 'GWh/d', 'de extração de 129 GWh/d, equivalente a 450 000 m3(n)/h, com volume operacional de gás nas cavidades superior a 60% da capacidade de armazenagem', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('ARM_EXTRACAO_CAP_BAIXA', 'armazenamento', 'Capacidade de extração do Carriço com as cavidades abaixo de 60%', 71, 'GWh/d', 'e 71 GWh/d, equivalente a 250 000 m3(n)/h, com volume operacional de gás nas cavidades inferior a 60% da capacidade de armazenagem', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=54'),
  ('ARM_EXTRACAO_COMERCIAL', 'armazenamento', 'Capacidade de extração disponível para fins comerciais', 85.7, 'GWh/d', 'Capacidade disponível para fins comerciais dos pontos relevantes GWh/dia Mm3(n)/dia Sines 200 17 Carriço (extração AS) 85,7 7', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=57'),
  ('ARM_EXTRACAO_MAX_2025', 'armazenamento', 'Maior extração diária de 2025, a 13 de novembro', 85.8, 'GWh', 'a utilização máxima diária de extração atingiu um valor de 85,8 GWh no dia 13 de novembro', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=64'),
  ('ARM_INJECAO_MAX_2025', 'armazenamento', 'Maior injeção diária de 2025, a 11 de abril', 26.9, 'GWh', 'tendo a injeção registado um valor de 26,9 GWh no dia 11 de abril', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=64'),
  ('ARM_MOVIMENTOS_2025', 'armazenamento', 'Injeção e extração no Carriço em 2025', 3.6, 'TWh', 'No Armazenamento Subterrâneo do Carriço, as operações de injeção e extração totalizaram 3,6 TWh, 18% abaixo do ano anterior', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('ARM_MOVIMENTOS_VAR_2025', 'armazenamento', 'Injeção e extração no Carriço em 2025 abaixo de 2024', 18, '%', 'No Armazenamento Subterrâneo do Carriço, as operações de injeção e extração totalizaram 3,6 TWh, 18% abaixo do ano anterior', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf#page=11'),
  ('ARM_ENCHIMENTO_1NOV_2025', 'armazenamento', 'Enchimento do armazenamento a 1 de novembro de 2025', 96.2, '%', 'Portugal ultrapassou a meta intermédia europeia de armazenamento de gás, atingindo 96,2% a 1 de novembro (meta: 90%)', 'https://www.erse.pt/media/cy5hrjtk/boletim-erse-infra-4%C2%BA-t-2025.pdf#page=1'),
  ('ARM_META_UE', 'armazenamento', 'Meta europeia de enchimento a 1 de novembro', 90, '%', 'Portugal ultrapassou a meta intermédia europeia de armazenamento de gás, atingindo 96,2% a 1 de novembro (meta: 90%)', 'https://www.erse.pt/media/cy5hrjtk/boletim-erse-infra-4%C2%BA-t-2025.pdf#page=1'),
  ('ARM_31DEZ_2025', 'armazenamento', 'Existências a 31 de dezembro de 2025, em percentagem da capacidade comercial', 93.5, '%', 'Em 31 de dezembro, o stock de gás situou-se em 93,5% da CDFC, o que equivale a 27 dias de consumo médio nacional', 'https://www.erse.pt/media/cy5hrjtk/boletim-erse-infra-4%C2%BA-t-2025.pdf#page=5'),
  ('ARM_DIAS_CONSUMO', 'armazenamento', 'Dias de consumo médio nacional em armazenamento a 31 de dezembro de 2025', 27, null, 'Em 31 de dezembro, o stock de gás situou-se em 93,5% da CDFC, o que equivale a 27 dias de consumo médio nacional', 'https://www.erse.pt/media/cy5hrjtk/boletim-erse-infra-4%C2%BA-t-2025.pdf#page=5'),
  ('ARM_NOVAS_TWH', 'armazenamento', 'Capacidade a acrescentar pelas duas novas cavidades', 1.2, 'TWh', 'obtendo um incremento da capacidade de armazenamento do parque de cavidades do AS do Carriço num valor de 1,2 TWh, através da construção de duas novas cavidades', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=10'),
  ('ARM_CAPACIDADE_FUTURA', 'armazenamento', 'Capacidade do Carriço com as duas novas cavidades', 5039, 'GWh', 'a capacidade de armazenamento do AS do Carriço deverá aumentar de 3839 GWh para 5039 GWh', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=10'),
  ('ARM_NOVAS_PERIODO', 'armazenamento', 'Período previsto para as duas novas cavidades', null, null, 'a concretização das duas novas cavidades está agora prevista para o período 2031-2035, dependendo da data-objetivo pretendida e da decisão, em conformidade, do Concedente', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=181'),
  ('ARM_NOVAS_PRAZO', 'armazenamento', 'Prazo mínimo entre a decisão de investimento e a entrada em operação das novas cavidades', 5, 'anos', 'perspetivando-se que o prazo estimado entre uma decisão final de investimento e a entrada em operação destas cavidades seja de, pelo menos, 5 anos', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=181'),
  ('ARM_NOVAS_INVESTIMENTO', 'armazenamento', 'Investimento nas duas novas cavidades, a custos diretos externos, sem cushion gas', 88.0, 'M€', 'Total 88,0 45,0 43,0 (Unidades: M€)', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=182'),
  ('ARM_CUSHION', 'armazenamento', 'Cushion gas por cavidade nova', 33, 'Mm3(n)', 'Estima-se que o cushion gas por cavidade seja da ordem de 33 Mm3(n).', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=182'),
  ('DIST_CONCELHOS', 'distribuicao', 'Concelhos da área de concessão da REN Portgás', 29, null, 'a Empresa assegurou, de forma segura e contínua, o abastecimento de gás aos 29 concelhos', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('DIST_PONTOS_2025', 'distribuicao', 'Pontos de abastecimento ativos no fim de 2025', 410521, null, 'Pontos de abastecimento ativos 410.521', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('DIST_KM_2025', 'distribuicao', 'Extensão da rede de distribuição no fim de 2025', 6761, 'km', 'Extensão da rede (km) 6.761', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('DIST_PENETRACAO', 'distribuicao', 'Taxa de penetração ativa em 2025', 33, '%', 'correspondentes a uma taxa de penetração de 33%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('DIST_TWH_2025', 'distribuicao', 'Gás veiculado pela REN Portgás em 2025', 5.2, 'TWh', 'Gás veiculado (TWh) 5,2', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('DIST_KM_MP', 'distribuicao', 'Gasodutos em média pressão no fim de 2025', 410, 'km', '410 km gasodutos em média pressão', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('DIST_KM_BP', 'distribuicao', 'Rede de baixa pressão no fim de 2025', 6351, 'km', '6.351 km na rede de baixa pressão', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('DIST_PRM', 'distribuicao', 'Pontos de regulação e medida no fim de 2025', 91, null, '91 pontos de regulação e medida', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('DIST_LIGACOES_RNTG', 'distribuicao', 'Pontos de interligação com a rede de transporte no fim de 2025', 12, null, '12 pontos de interligação com a rede de transporte', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=59'),
  ('DIST_GWH_2025', 'distribuicao', 'Energia veiculada na rede da REN Portgás em 2025', 5164, 'GWh', 'a energia veiculada na rede de distribuição da Portgás ascendeu a 5.164 GWh de gás, verificando-se uma descida na energia distribuída de 9,1%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=69'),
  ('DIST_GWH_VAR_2025', 'distribuicao', 'Descida da energia veiculada em 2025 face a 2024', 9.1, '%', 'a energia veiculada na rede de distribuição da Portgás ascendeu a 5.164 GWh de gás, verificando-se uma descida na energia distribuída de 9,1%', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=69'),
  ('DIST_PONTOS_NOVOS_LIQ', 'distribuicao', 'Aumento dos pontos de abastecimento ligados em 2025', 1959, null, 'estavam ligados 410.521 pontos de abastecimento, um aumento de 1.959 face ao final do ano anterior', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=69'),
  ('DIST_BPI_PONTOS', 'distribuicao', 'Pontos de abastecimento em baixa pressão inferior (até 10 000 m3 por ano)', 408745, null, 'com 408.745 pontos de abastecimento, correspondendo a 99,6% do total', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=69'),
  ('DIST_BPI_GWH', 'distribuicao', 'Energia veiculada em baixa pressão inferior em 2025', 1124, 'GWh', 'foi responsável por 1.124 GWh – 22% do total da energia distribuída', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=69'),
  ('DIST_BPS_PONTOS', 'distribuicao', 'Pontos de abastecimento em baixa pressão superior (mais de 10 000 m3 por ano)', 1661, null, 'com 1.661 pontos de abastecimento ativos em final do ano 2025', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=69'),
  ('DIST_BPS_GWH', 'distribuicao', 'Energia veiculada em baixa pressão superior em 2025', 1255, 'GWh', 'foi responsável por 1.255 GWh – 24% do total, com um aumento de 4,5% face a 2024', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=69'),
  ('DIST_MP_PONTOS', 'distribuicao', 'Pontos de abastecimento em média pressão no fim de 2025', 115, null, 'com 115 ativos em final de 2025, menos 11 face a 2024', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=69'),
  ('DIST_MP_GWH', 'distribuicao', 'Energia veiculada em média pressão em 2025', 2785, 'GWh', 'veiculou 2.785 GWh – 54% do total, decrescendo 17% face ao ano anterior', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=69'),
  ('DIST_KM_SECUNDARIA_2025', 'distribuicao', 'Rede secundária construída em 2025', 121.5, 'km', 'resultou num incremento de 121,5 km na rede secundária e 13,1 km nos ramais', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=74'),
  ('DIST_KM_RAMAIS_2025', 'distribuicao', 'Ramais construídos em 2025, em extensão', 13.1, 'km', 'resultou num incremento de 121,5 km na rede secundária e 13,1 km nos ramais', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=74'),
  ('DIST_RAMAIS_2025', 'distribuicao', 'Ramais construídos em 2025', 3509, null, 'foram construídos 3.509 ramais, correspondendo a um rácio de 1,7 pontos de abastecimento por ramal', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=74'),
  ('DIST_PONTOS_NOVOS', 'distribuicao', 'Novos pontos de abastecimento captados em 2025', 5920, null, 'o que permitiu alcançar um total de 5.920 novos pontos de abastecimento no ano', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=75'),
  ('DIST_CONTADORES', 'distribuicao', 'Contadores instalados em 2025', 22000, null, 'a instalação de cerca de 22 mil contadores. Destes, cerca de 7 mil respeitam a renovação em cumprimento da disposição legal de substituição do equipamento de medição no final de 20 anos', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=75'),
  ('DIST_CONTADORES_RENOV', 'distribuicao', 'Contadores instalados em 2025 por renovação ao fim de 20 anos', 7000, null, 'a instalação de cerca de 22 mil contadores. Destes, cerca de 7 mil respeitam a renovação em cumprimento da disposição legal de substituição do equipamento de medição no final de 20 anos', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=75'),
  ('DIST_CONTADORES_INTELIGENTES', 'distribuicao', 'Campanha de contadores inteligentes em 2025 (a REN não publica quantos)', null, null, 'não foi possível concluir esta campanha em 2025 (ficaram em falta 2,5 mil contadores) devido à necessidade de desvio de recursos para realização da campanha de instalação de contadores inteligentes, por substituição de contadores convencionais', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=70'),
  ('DIST_OPERACOES', 'distribuicao', 'Operações em pontos de consumo em 2025', 64000, null, 'em 2025 foram realizadas cerca de 64 mil operações, mais 0,4% do que em 2024', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=70'),
  ('DIST_EMERGENCIAS', 'distribuicao', 'Intervenções de emergência em 2025', 3594, null, 'Destas intervenções, 3.594 (61%)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('DIST_TEMPO_EMERG', 'distribuicao', 'Tempo médio de resposta às emergências em 2025', 24.1, 'min', 'O tempo médio de resposta a emergências foi reduzido em mais de cinco minutos (de 29,5 para 24,1 minutos)', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('DIST_ROTURAS', 'distribuicao', 'Roturas na rede de distribuição em 2025', 82, null, 'registaram-se 82 roturas na rede de distribuição da Portgás, representando cerca de 12 roturas por 1.000 km', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=71'),
  ('DIST_LEITURAS_PCT', 'distribuicao', 'Leituras locais com intervalo até 64 dias em 2025 (frequência de leitura)', 98.5, '%', 'REN Portgás 98,5%', 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=31'),
  ('DIST_LEITURAS_PADRAO', 'distribuicao', 'Padrão da ERSE para a frequência de leitura da REN Portgás', 98, '%', 'A Portgás deve garantir que o valor anual do indicador acima referido é igual ou superior ao padrão estabelecido pela ERSE de 98%', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('DIST_LEITURAS_PADRAO_96', 'distribuicao', 'Padrão de frequência de leitura dos operadores com 15% ou mais dos contadores dentro das instalações dos clientes', 96, '%', 'Os ORD do setor do gás com menos de 15% de contadores no interior da instalação do cliente devem garantir que, anualmente, o valor do indicador é igual ou superior ao padrão de 98%. Os restantes ORD do setor do gás devem garantir um valor anual do padrão de 96%.', 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=30'),
  ('DIST_LEITURAS_REGRA', 'distribuicao', 'Intervalo máximo entre duas leituras (clientes até 10 000 m3 por ano)', 64, 'dias', 'Isto significa que, entre 2 leituras, não deve ocorrer mais de 64 dias, para clientes com consumo anual inferior ou igual a 10.000m3(n)', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('DIST_LEITURAS_ORD', 'distribuicao', 'Leituras feitas pela REN Portgás em 2025', 2584156, null, 'Número de leituras realizadas pelo operador de rede de 651 699 639 941 649 537 642 979 2 584 156 2 571 935', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('DIST_LEITURAS_CLIENTES', 'distribuicao', 'Leituras comunicadas pelos clientes ou comercializadores em 2025', 763077, null, 'Número de leituras fornecidas pelos clientes ou 206 603 193 676 189 047 173 751 763 077 857 797', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('DIST_LEITURAS_64', 'distribuicao', 'Leituras com intervalo até 64 dias em 2025', 3296145, null, 'Número de leituras com intervalo face à leitura anterior inferior 843 188 823 335 830 667 798 955 3 296 145 3 372 739', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=18'),
  ('DIST_EMERG_60_PCT', 'distribuicao', 'Emergências com chegada ao local até 60 minutos em 2025', 99.2, '%', 'REN Portgás 99,2%', 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('DIST_EMERG_NACIONAL', 'distribuicao', 'Emergências com chegada até 60 minutos no conjunto dos operadores em 2025', 93.1, '%', 'Globalmente, os ORD chegaram atempadamente aos locais de emergência em 93,1% das situações', 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=34'),
  ('DIST_EMERG_PADRAO', 'distribuicao', 'Padrão regulamentar de chegada às emergências', 85, '%', 'Para as redes de distribuição, os respetivos operadores devem demorar até 60 minutos a chegar ao local, pelo menos em 85% das situações.', 'https://www.erse.pt/media/sx3otfex/servicos-locais-e-remotos_2025.pdf#page=33'),
  ('DIST_EMERG_60_N', 'distribuicao', 'Emergências com chegada ao local até 60 minutos em 2025, em número', 3567, null, '917 848 721 1 081 3 567 3 303 926 860 724 1 084 3 594 3 334', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=16'),
  ('DIST_RECLAMACOES', 'distribuicao', 'Reclamações recebidas em 2025', 238, null, 'foi registado um total de 238 processos de reclamação, dos quais a esmagadora maioria – 234, o equivalente a 98% do total – foi devidamente respondida dentro do prazo máximo de 15 dias úteis', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=22'),
  ('DIST_RECLAMACOES_PRAZO', 'distribuicao', 'Reclamações respondidas até 15 dias úteis em 2025', 234, null, 'foi registado um total de 238 processos de reclamação, dos quais a esmagadora maioria – 234, o equivalente a 98% do total – foi devidamente respondida dentro do prazo máximo de 15 dias úteis', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=22'),
  ('DIST_RECLAMACOES_2024', 'distribuicao', 'Reclamações recebidas em 2024', 302, null, 'Número total de reclamações recebidas 80 68 47 43 238 302', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=22'),
  ('DIST_RECLAMACOES_LIMITE', 'distribuicao', 'Prazo máximo de resposta a reclamações', 15, 'dias úteis', 'os ORD devem dar resposta às reclamações num prazo máximo de 15 dias úteis', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=22'),
  ('DIST_INTERRUPCOES', 'distribuicao', 'Interrupções de fornecimento em 2025', 104, null, 'Em 2025, registaram-se 104 interrupções de fornecimento, menos três ocorrências face a 2024', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=8'),
  ('DIST_CLIENTES_INTERROMPIDOS', 'distribuicao', 'Clientes interrompidos em 2025', 3650, null, 'REN Portgás 3 650 3 650', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=47'),
  ('DIST_INCIDENTE_CLIENTES', 'distribuicao', 'Clientes afetados pelo maior incidente de 2025 (Paranhos, Porto, 22 de outubro)', 1339, null, 'ocorrido em 22 de outubro de 2025, na freguesia de Paranhos, concelho do Porto, que afetou 1 339 clientes de baixa pressão e teve uma duração de 472 minutos', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=44'),
  ('DIST_INCIDENTE_MIN', 'distribuicao', 'Duração do maior incidente de 2025', 472, 'min', 'ocorrido em 22 de outubro de 2025, na freguesia de Paranhos, concelho do Porto, que afetou 1 339 clientes de baixa pressão e teve uma duração de 472 minutos', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=44'),
  ('DIST_PDIRD_INVESTIMENTO', 'distribuicao', 'Investimento previsto no PDIRD 2026 para 2027-2031', 128.5, 'M€', 'apresentam um plano global de investimento de 128,5 M€ para os cinco anos de projeção de PDIRD 2026', 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=24'),
  ('DIST_PDIRD_ACRESCIMO', 'distribuicao', 'Acréscimo do investimento do PDIRD 2026 face ao PDIRD 2024', 16, '%', 'acréscimo global de investimento de 16 % face ao PDIRD 2024', 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=24'),
  ('DIST_GWH_PDIRD', 'distribuicao', 'Energia veiculada em 2025, no PDIRD 2026', 5188, 'GWh', 'Em 2025, verificou-se nova redução da energia veiculada para 5.188 GWh (-9,1 %)', 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=74'),
  ('DIST_KM_PDIRD', 'distribuicao', 'Extensão da rede sem ramais no fim de 2025, no PDIRD 2026', 6119, 'km', 'EXT (km) 5 545 5 721 5 872 5 998 6 119', 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=261'),
  ('DIST_SEM_CROMATOGRAFOS', 'distribuicao', 'As redes de distribuição não têm cromatógrafos', null, null, 'razão pela qual se dispensou da instalação de cromatógrafos nas redes de distribuição', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=63'),
  ('H2_LIMITE_RNTG', 'gases-renovaveis', 'Limite técnico de hidrogénio na rede de transporte (RNTG)', 10, '%', 'O limite técnico de concentração máximo de hidrogénio na RNTG é de 10 %', 'https://files.diariodarepublica.pt/2s/2025/03/051000000/0020300265.pdf#page=3'),
  ('H2_LIMITE_RNDG', 'gases-renovaveis', 'Limite técnico de hidrogénio nas redes de distribuição (RNDG), em volume', 20, '%', 'O limite técnico de concentração máximo de hidrogénio na RNDG, em redes operadas com misturas de gás natural e hidrogénio, é fixado em 20 % em volume', 'https://files.diariodarepublica.pt/2s/2025/02/042000000/0014600221.pdf#page=3'),
  ('H2_ENTREGA_RNTG', 'gases-renovaveis', 'Hidrogénio no gás que sai da RNTG, em qualquer ponto de entrega', 10, '%', 'o gás proveniente da RNTG poderá incorporar até 10 % de hidrogénio do volume de gás em qualquer ponto de entrega', 'https://files.diariodarepublica.pt/2s/2025/02/042000000/0014600221.pdf#page=60'),
  ('H2_TRANSITORIO_RNDG', 'gases-renovaveis', 'Hidrogénio admitido na mistura final a injetar na RNDG', 22, '%', 'desde que o volume do hidrogénio na mistura final a injetar na RNDG não ultrapasse 22 %', 'https://files.diariodarepublica.pt/2s/2025/02/042000000/0014600221.pdf#page=65'),
  ('BIO_SEM_LIMITE', 'gases-renovaveis', 'O biometano não tem limite de concentração nas redes de distribuição', null, null, 'não existe limitação para a sua concentração na RNDG', 'https://files.diariodarepublica.pt/2s/2025/02/042000000/0014600221.pdf#page=3'),
  ('H2_REVOGA_806', 'gases-renovaveis', 'O regulamento da RNTG de 2025 revoga o de 2022', null, null, 'Revogo o Despacho n.º 806-C/2022', 'https://files.diariodarepublica.pt/2s/2025/03/051000000/0020300265.pdf#page=2'),
  ('H2_QUOTA_2022', 'gases-renovaveis', 'Quota de outros gases na RNTG no regulamento de 2022, revogado', 5, '%', 'A quota máxima de incorporação de outros gases na RNTG é fixada em 5 % em volume, até 2025, e entre 10 % a 15 % em volume, até 2030.', 'https://files.dre.pt/2s/2022/01/013000002/0005900110.pdf#page=2'),
  ('H2_CERT_RNTG', 'gases-renovaveis', 'Certificação para misturas de hidrogénio na RNTG e no Carriço', 10, '%', 'até 10% na Rede Nacional de Transporte de Gás e no Armazenamento Subterrâneo do Carriço, e até 20% na Rede Nacional de Distribuição de Gás operada pela REN Portgás', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=89'),
  ('H2_CERT_RNDG', 'gases-renovaveis', 'Certificação para misturas de hidrogénio na rede da REN Portgás', 20, '%', 'até 10% na Rede Nacional de Transporte de Gás e no Armazenamento Subterrâneo do Carriço, e até 20% na Rede Nacional de Distribuição de Gás operada pela REN Portgás', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=89'),
  ('H2_CUSTO_10', 'gases-renovaveis', 'Custo estimado de adaptar a RNTG e o Carriço a 10% de hidrogénio', 111, 'M€', 'é de ca. 111 M€, estimado a custos totais, com a seguinte desagregação: ca. 39 M€ na RNTG e ca. 72 M€ no AS do Carriço', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=20'),
  ('H2_ROADMAP_100', 'gases-renovaveis', 'Roadmap de conversão para 100% hidrogénio certificado em 2025', null, null, 'a REN concluiu o processo de certificação, por terceira parte independente, do roadmap de conversão da infraestrutura existente para operar com 100% hidrogénio', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=73'),
  ('H2_BP_100', 'gases-renovaveis', 'Estudo de compatibilidade da baixa pressão da REN Portgás com 100% hidrogénio, concluído em 2025', null, null, 'foi concluído, durante o ano de 2025, o estudo relativo à compatibilidade da rede de baixa pressão para veicular 100% em volume de hidrogénio', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=75'),
  ('H2_BRAGA_DURACAO', 'gases-renovaveis', 'Duração do projeto-piloto H2 Braga aprovado pela ERSE a 24 de junho de 2025', 18, 'meses', 'O projeto-piloto, com a duração de 18 meses', 'https://www.erse.pt/media/4e5n4ezm/comunicado_pp-ren-h2.pdf#page=1'),
  ('H2_BRAGA_MISTURA', 'gases-renovaveis', 'Mistura de hidrogénio testada no H2 Braga', 10, '%', 'avaliar e testar em ambiente controlado o desempenho das infraestruturas já preparadas para operar com misturas de até 10% de hidrogénio', 'https://www.erse.pt/media/4e5n4ezm/comunicado_pp-ren-h2.pdf#page=1'),
  ('H2_BRAGA_COMISSIONAMENTO', 'gases-renovaveis', 'Comissionamento do H2 Braga previsto para fevereiro de 2026', null, null, 'com destaque para o referido projeto-piloto, H2 Braga, perspetivando-se que seja comissionado no início de fevereiro de 2026', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=73'),
  ('H2_BRAGA_CLIENTES', 'gases-renovaveis', 'Clientes do distrito de Braga a abastecer no H2 Braga', 20000, null, 'permitindo abastecer cerca de 20 000 clientes do distrito de Braga', 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=59'),
  ('H2_SEM_INJECAO_2025', 'gases-renovaveis', 'Gás de origem renovável injetado na rede da REN Portgás até 2025', null, null, 'ainda não ocorreu qualquer injeção de gás de origem renovável', 'https://www.portgas.pt/media/ydkcprmt/relatorioanual_qs_ren-portgas-distribuicao_2025.pdf#page=12'),
  ('PEDIDOS_RNTG_H2', 'gases-renovaveis', 'Pedidos de pronúncia para ligar projetos de hidrogénio à RNTG em 2025', 10, null, 'um total de dez pedidos de pronúncia para ligação à RNTG de projetos de produção de hidrogénio “verde” e dois pedidos de pronúncia para ligação à RNTG de projetos de biometano', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=76'),
  ('PEDIDOS_RNTG_BIO', 'gases-renovaveis', 'Pedidos de pronúncia para ligar projetos de biometano à RNTG em 2025', 2, null, 'um total de dez pedidos de pronúncia para ligação à RNTG de projetos de produção de hidrogénio “verde” e dois pedidos de pronúncia para ligação à RNTG de projetos de biometano', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=76'),
  ('PEDIDOS_PORTGAS', 'gases-renovaveis', 'Pedidos de informação sobre injeção de gases renováveis na REN Portgás até março de 2026', 53, null, 'Até março de 2026, a Portgás contabiliza 53 pedidos de informação relacionados com a injeção de gases de origem renovável', 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=57'),
  ('PEDIDOS_PORTGAS_H2', 'gases-renovaveis', 'Pedidos de projetos de hidrogénio na REN Portgás', 19, null, 'os 53 pedidos identificados distribuem‑se por projetos de hidrogénio (19) e de biometano (34)', 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=57'),
  ('PEDIDOS_PORTGAS_BIO', 'gases-renovaveis', 'Pedidos de projetos de biometano na REN Portgás', 34, null, 'os 53 pedidos identificados distribuem‑se por projetos de hidrogénio (19) e de biometano (34)', 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=57'),
  ('LEILAO_RNTG_GWH', 'gases-renovaveis', 'Hidrogénio a injetar na RNTG pelos vencedores do primeiro leilão', 59.058, 'GWh/ano', 'é determinada a injeção de 59,058 GWh/ano na RNTG (para além de 60,222 GWh/ano na RNDG)', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=19'),
  ('LEILAO_RNDG_GWH', 'gases-renovaveis', 'Hidrogénio a injetar nas redes de distribuição pelos vencedores do primeiro leilão', 60.222, 'GWh/ano', 'é determinada a injeção de 59,058 GWh/ano na RNTG (para além de 60,222 GWh/ano na RNDG)', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=19'),
  ('LEILAO_PROJETOS_H2', 'gases-renovaveis', 'Projetos de hidrogénio vencedores do primeiro leilão de gases renováveis', 8, null, 'com a atribuição final a oito projetos de hidrogénio renovável, metade dos quais para injeção na RNTG, bem como um projeto de biometano para injeção na RNDG', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf#page=100'),
  ('PAB_2030_TWH', 'gases-renovaveis', 'Potencial de biometano em 2030 no Plano de Ação para o Biometano', 2.7, 'TWh', 'atinja cerca de 2,7 TWh em 2030, permitindo a substituição de até 9,1 % do consumo de gás natural previsto para o mesmo ano', 'https://files.diariodarepublica.pt/1s/2024/03/05400/0003000080.pdf#page=4'),
  ('PAB_2030_PCT', 'gases-renovaveis', 'Consumo de gás natural de 2030 que o biometano pode substituir, segundo o plano', 9.1, '%', 'atinja cerca de 2,7 TWh em 2030, permitindo a substituição de até 9,1 % do consumo de gás natural previsto para o mesmo ano', 'https://files.diariodarepublica.pt/1s/2024/03/05400/0003000080.pdf#page=4'),
  ('PAB_2040_TWH', 'gases-renovaveis', 'Produção de biometano possível em 2040 com novas tecnologias, segundo o plano', 5.6, 'TWh', 'escalar a produção para 5,6 TWh e atingir valores de substituição do gás natural até 18,6 %', 'https://files.diariodarepublica.pt/1s/2024/03/05400/0003000080.pdf#page=4'),
  ('PAB_2040_PCT', 'gases-renovaveis', 'Substituição de gás natural em 2040, face ao consumo previsto na rede pública para 2030', 18.6, '%', 'escalar a produção para 5,6 TWh e atingir valores de substituição do gás natural até 18,6 %, considerando o consumo previsto na Rede Pública de Gás (RPG) em 2030', 'https://files.diariodarepublica.pt/1s/2024/03/05400/0003000080.pdf#page=4'),
  ('PAB_SEM_METAS', 'gases-renovaveis', 'O plano prevê definir metas vinculativas de produção e injeção, ainda não fixadas', null, null, 'definir metas de produção nacionais vinculativas de produção e injeção na rede', 'https://files.diariodarepublica.pt/1s/2024/03/05400/0003000080.pdf#page=20'),
  ('BIO_PESO_2025', 'gases-renovaveis', 'Produção endógena renovável (BioGNL) nas entradas no sistema em 2025', 0.01, '%', 'e produção endógena renovável, com produção de BioGNL, foram de 95%, 5% e 0,01% em 2025, respetivamente', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=64'),
  ('BIOGNL_PRIMEIRA', 'gases-renovaveis', 'Primeira descarga de BioGNL numa UAG do Sistema Nacional de Gás, a 4 de novembro de 2025', null, null, 'No dia 4 de novembro de 2025, ocorreu a primeira descarga de uma cisterna de BioGNL numa UAG do Sistema Nacional de Gás', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=168'),
  ('BIO_PORTGAS_POTENCIAL', 'gases-renovaveis', 'Potencial de biometano na área da REN Portgás, em percentagem do volume veiculado (mínimo)', 10, '%', 'estimando-o entre 10% e 20% do volume atualmente veiculado, prevendo-se a entrada em ligação das duas primeiras unidades em 2026', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=168'),
  ('BIO_PORTGAS_2026', 'gases-renovaveis', 'Primeiras unidades de biometano a ligar à rede da REN Portgás, previstas para 2026', 2, null, 'estimando-o entre 10% e 20% do volume atualmente veiculado, prevendo-se a entrada em ligação das duas primeiras unidades em 2026', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=168'),
  ('QUAL_WOBBE_MIN', 'gases-renovaveis', 'Índice de Wobbe mínimo regulamentar', 48.17, 'MJ/m3(n)', 'Mín: 48,17', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=98'),
  ('QUAL_WOBBE_MAX', 'gases-renovaveis', 'Índice de Wobbe máximo regulamentar', 57.66, 'MJ/m3(n)', 'Máx: 57,66', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=98'),
  ('QUAL_DENS_H2', 'gases-renovaveis', 'Densidade relativa mínima com até 20% de hidrogénio em volume', 0.49, null, 'o valor mínimo da densidade relativa é igual a 0,4900, calculada para uma incorporação de hidrogénio até 20% em volume', 'https://www.erse.pt/media/sxlhtvlp/rqs_regulamento-da-qualidade-de-servi%C3%A7o_consolidado-2026.pdf#page=144'),
  ('QUAL_CUMPRIMENTO', 'gases-renovaveis', 'Em 2025 foram respeitados todos os limites da qualidade do gás nos pontos monitorizados', null, null, 'foram respeitados todos os limites estabelecidos no RQS para as características do gás, nos pontos monitorizados', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=68'),
  ('QUAL_CINCO_LIMITES', 'gases-renovaveis', 'Só cinco características do gás têm limites regulamentares (o poder calorífico não tem)', null, null, 'Para as primeiras cinco características encontram-se estabelecidos limites regulamentares.', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=63'),
  ('QUAL_METANO_GNL_MIN', 'gases-renovaveis', 'Metano no gás emitido pelo terminal de GNL em 2025, mínimo', 90.39, '%', 'Valores de percentagem molar registados entre 90,39% e 97,65%', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=66'),
  ('QUAL_METANO_GNL_MAX', 'gases-renovaveis', 'Metano no gás emitido pelo terminal de GNL em 2025, máximo', 97.65, '%', 'Valores de percentagem molar registados entre 90,39% e 97,65%', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=66'),
  ('QUAL_METANO_RNTG_MIN', 'gases-renovaveis', 'Metano nos pontos da rede de transporte em 2025, mínimo', 83.76, '%', 'com valores de percentagem molar registados entre 83,76 e 97,67', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=69'),
  ('QUAL_METANO_RNTG_MAX', 'gases-renovaveis', 'Metano nos pontos da rede de transporte em 2025, máximo', 97.67, '%', 'com valores de percentagem molar registados entre 83,76 e 97,67', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=69'),
  ('QUAL_PCS_GNL_MIN', 'gases-renovaveis', 'Poder calorífico superior na descarga de navios em 2025, mínimo', 10.49, 'kWh/m3(n)', 'Descarga de navios metaneiros 10,49 11,02 11,28', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=96'),
  ('QUAL_BIO_CH4', 'gases-renovaveis', 'Metano mínimo dos gases renováveis injetados (exceto hidrogénio)', 90, '%', 'CO2 % mol - 4 CH4 % mol 90 -', 'https://www.erse.pt/media/sxlhtvlp/rqs_regulamento-da-qualidade-de-servi%C3%A7o_consolidado-2026.pdf#page=145'),
  ('QUAL_H2_PUREZA', 'gases-renovaveis', 'Pureza mínima do hidrogénio injetado na rede pública de gás', 98, '%', 'O hidrogénio injetado na RPG, deve respeitar as seguintes gamas de variação admissíveis, para as características: Propriedade Unidade Mínimo Máximo H2 % mol 98', 'https://www.erse.pt/media/sxlhtvlp/rqs_regulamento-da-qualidade-de-servi%C3%A7o_consolidado-2026.pdf#page=146'),
  ('DIST_VIDA_12', 'distribuicao', 'Ciclo de vida dos contadores, reduzido pela Portaria n.º 321/2019', 12, 'anos', 'a redução do ciclo de vida dos contadores, passando de 20 para 12 anos, decorrente da publicação da Portaria n.º 321/2019', 'https://www.erse.pt/media/isce4ton/pdird-g-2026_ren-portg%C3%A1s-distribui%C3%A7%C3%A3o-sa.pdf#page=132'),
  ('DIST_ERSE_TOTAL_PONTOS', 'distribuicao', 'Pontos de entrega dos onze operadores de distribuição no fim de 2025', 1567872, null, 'TOTAL 1 567 636 236 1 567 872 1 568 425', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=31'),
  ('DIST_ERSE_TOTAL_KM', 'distribuicao', 'Extensão das redes dos onze operadores de distribuição no fim de 2025', 22044, 'km', 'TOTAL 20 854 1 190 22 044 21 644', 'https://www.erse.pt/media/hmmj5mvm/relat%C3%B3rio-qst-g%C3%A1s_2025.pdf#page=31'),
  ('PAB_2040_DIGESTAO_TWH', 'gases-renovaveis', 'Biometano possível em 2040 só por digestão anaeróbia, segundo o plano', 3.1, 'TWh', 'em 2040 a digestão anaeróbia permitirá produzir 3,1 TWh', 'https://files.diariodarepublica.pt/1s/2024/03/05400/0003000080.pdf#page=4');

-- Where two of REN's publications (or REN and the market operator) give different values for the same thing. The Data
-- Hub's values are its December 2025 year-to-date totals and MIBGAS's is the sum of its 2025 file, read from the data.
create or replace table REN_GAS_DISCREPANCIES as
with dh as (
  select max(iff(MODEL_ID = 2642 and LABEL = 'CONSUMO TOTAL', V3, null)) CONSUMO,
    max(iff(MODEL_ID = 3189 and GRUPO = 'ENTRADAS' and LABEL = 'Interligações', V2, null)) IMPORTACAO,
    max(iff(MODEL_ID = 3189 and GRUPO = 'SAÍDAS' and LABEL = 'Interligações', V2, null)) EXPORTACAO
  from REN_GAS_PUBLISHED_MONTHLY where MONTH = '2025-12-01'
),
mb as (select sum(VOLUME_MWH) MWH from RAW.REN_MIBGAS_TRADES where year(TRADING_DAY) = 2025),
dc as (select sum(MWH) A1MWH, sum(WEB_MWH) WEBMWH, sum(WEB_KM) WEBKM from REN_DIST_CONCELHOS where YEAR = 2025),
tb as (select (select CISTERNAS from REN_GNL_YEARLY where YEAR = 2025) CIST, (select CISTERNAS_M3N_H from REN_GAS_NETWORK_YEARLY where YEAR = 2025) ENCH,
             (select ARM_MM3 from REN_GAS_NETWORK_YEARLY where YEAR = 2025) MM3, (select EXISTENCIAS_GWH from REN_ARM_DAILY where DAY = '2025-12-31') ARM31),
-- Thousands grouped with a space, as REN writes them.
v as (
  select trim(replace(to_varchar(dh.CONSUMO, '999,999,999'), ',', ' ')) CONSUMO,
    trim(replace(to_varchar(dh.IMPORTACAO, '999,999,999'), ',', ' ')) IMPORTACAO,
    trim(replace(to_varchar(dh.EXPORTACAO, '999,999,999'), ',', ' ')) EXPORTACAO,
    trim(replace(to_varchar(round(mb.MWH), '999,999,999'), ',', ' ')) MIBGAS,
    trim(replace(to_varchar(tb.CIST, '999,999,999'), ',', ' ')) CIST, tb.ENCH::int::string ENCH, tb.MM3::int::string MM3,
    trim(replace(to_varchar(tb.ARM31, '999,999,999'), ',', ' ')) ARM31,
    trim(replace(to_varchar(dc.A1MWH, '999,999,999'), ',', ' ')) A1MWH, trim(replace(to_varchar(dc.WEBMWH, '999,999,999'), ',', ' ')) WEBMWH,
    trim(replace(to_varchar(dc.WEBKM, '999,999,999'), ',', ' ')) WEBKM
  from dh, mb, tb, dc
)
select 'sistema-gas/consumo' PAGINA, 'Consumo de gás em 2025' TEMA, 'Dados Técnicos: 45,0 TWh no texto, 45 029 GWh no quadro' FONTE_A,
  'Relatório Integrado: 45,0 TWh na página 23 e 45,2 TWh na página 51; Data Hub: ' || CONSUMO || ' GWh' FONTE_B from v
union all select 'sistema-gas/consumo', 'Consumo de 2025 face ao máximo de 2017', 'Dados Técnicos: 35% abaixo', 'Relatório Integrado: 55% abaixo'
union all select 'sistema-gas/balanco-mensal', 'Importações pelas interligações em 2025', 'Dados Técnicos, texto: 1,5 TWh',
  'Dados Técnicos, quadro: 2 717 GWh; Data Hub: ' || IMPORTACAO || ' GWh' from v
union all select 'sistema-gas/balanco-mensal', 'Exportações pelas interligações em 2025', 'Dados Técnicos, texto: 3,4 TWh',
  'Dados Técnicos, quadro: 4 600 GWh; Data Hub: ' || EXPORTACAO || ' GWh' from v
union all select 'sistema-gas/balanco-mensal', 'Gás transportado pela RNTG em 2025', 'Dados Técnicos: 49,1 TWh', 'Relatório Integrado: 49,2 TWh'
union all select 'sistema-gas/mercado', 'Gás transacionado no MIBGAS em 2025 (Portugal)', 'Relatório Integrado: 1 220 026 MWh',
  'Soma dos ficheiros do MIBGAS: ' || MIBGAS || ' MWh' from v
union all select 'terminal-gnl/navios', 'Energia descarregada em 2025 face a 2024', 'Dados Técnicos e ERSE: menos 1,5%', 'Relatório Integrado: -0,3%'
union all select 'terminal-gnl/existencias', 'Capacidade de armazenagem dos três tanques de GNL (390 000 m3)', 'PDIRG 2026-2035: 2 569 GWh', 'Relatório Integrado 2025: 2 874 GWh'
union all select 'terminal-gnl/cisternas', 'Cisternas expedidas em 2025', 'Dados Técnicos e ERSE: 7 546; Data Hub: ' || CIST, 'Relatório Integrado: 8 868' from v
union all select 'terminal-gnl/cisternas', 'Capacidade de enchimento de cisternas', 'Dados Técnicos: 195 m3(n)/h; PDIRG: 195 m3/h de GNL, em 3 baías',
  'Quadro da rede do Data Hub: ' || ENCH || ' m3(n)/h' from v
union all select 'armazenamento/cavidades', 'Capacidade das seis cavidades do Carriço', 'PDIRG 2026-2035: 3 839 GWh (322,6 Mm3)', 'Relatório Integrado 2025: 3 967 GWh (322,6 Mm3(n))'
union all select 'armazenamento/cavidades', 'Volume de armazenamento do Carriço', 'Dados Técnicos: 332 Mm3; quadro da rede do Data Hub: ' || MM3 || ' Mm3',
  'PDIRG e Relatório Integrado: 322,6 Mm3' from v
union all select 'armazenamento/existencias', 'Gás armazenado no fim de 2025', 'Relatório Integrado, balanço comercial sem cushion gas: 3 231 GWh',
  'Data Hub, 31 de dezembro: ' || ARM31 || ' GWh' from v
union all select 'distribuicao/clientes', 'Energia veiculada pela REN Portgás em 2025', 'Relatório Integrado: 5 164 GWh; PDIRD 2026: 5 188 GWh',
  'Soma dos 29 concelhos, PDIRD Anexo 1: ' || A1MWH || ' MWh; portgas.pt: ' || WEBMWH || ' MWh' from v
union all select 'distribuicao/rede', 'Extensão da rede da REN Portgás no fim de 2025', 'Relatório Integrado e ERSE: 6 761 km, com ramais; PDIRD 2026: 6 119 km, sem ramais',
  'Soma dos 29 concelhos em portgas.pt: ' || WEBKM || ' km' from v
union all select 'distribuicao/rede', 'Rede construída em 2025', 'Relatório Integrado: 121,5 km de rede secundária', 'PDIRD 2026: 114 643 m de nova extensão construída'
union all select 'distribuicao/contadores', 'Vida útil dos contadores renovados por imposição legal', 'Relatório Integrado: renovação no final de 20 anos',
  'PDIRD 2026: ciclo de vida reduzido de 20 para 12 anos pela Portaria n.º 321/2019'
union all select 'distribuicao/contadores', 'Frequência de leitura da REN Portgás em 2025', 'ERSE: 98,5%; relatório da REN Portgás, quadro: 98%', 'Relatório da REN Portgás, texto: média anual de 99%'
union all select 'gases-renovaveis/hidrogenio', 'Hidrogénio nas redes de distribuição', 'Despacho n.º 2791/2025, artigo 1.º: 20% em volume', 'Mesmo despacho, preâmbulo: percentagem máxima de incorporação de 10% no cálculo da capacidade de injeção'
union all select 'gases-renovaveis/biometano', 'Injeção prevista em Penafiel e em Vila do Conde', 'PDIRD 2026, Penafiel: 51 596 MWh por ano', 'PDIRD 2026, Vila do Conde: 51 596 MWh por ano';

-- ---------- Checks against what REN publishes, recomputed on every refresh ----------
-- The latest complete month in REN's monthly tables and the portal's day in its daily table. Energies in whole GWh, as
-- REN rounds them (TOL 1, or the number of days or months a sum adds); the peak hour in MW (TOL 15: on some days REN's
-- table and the API's hourly series differ by a few MW, 13 MW at most in the days compared on 5 December 2026).
create or replace view REN_GAS_CHECKS as
with mm as (select max(MONTH) M from REN_GAS_PUBLISHED_MONTHLY where MODEL_ID = 2642),
pub as (select * from REN_GAS_PUBLISHED_MONTHLY where MONTH = (select M from mm)),
api as (select * from REN_GAS_MONTHLY where MONTH = (select M from mm)),
ytd as (select sum(CONSUMO_GWH) C from REN_GAS_MONTHLY where year(MONTH) = year((select M from mm)) and MONTH <= (select M from mm)),
-- The portal's day (as REN_PERIODS sets it: the last day with electricity consumption), so the daily checks are those
-- of the day the pages show.
dd as (select max(to_date(PERIOD)) D from RAW.REN_DATAHUB_CSV
       where MODEL_ID = 2635 and to_date(PERIOD) <= (select max(DAY) from REN_ELEC_DAILY where CONSUMO_GWH is not null)),
dpub as (
  select try_to_double(split_part(f.value::string, ',', 2)) PONTA, try_to_double(split_part(f.value::string, ',', 3)) GWH,
    try_to_double(split_part(f.value::string, ',', 4)) EQ, try_to_double(split_part(f.value::string, ',', 5)) MTD
  from RAW.REN_DATAHUB_CSV c, lateral flatten(split(c.BODY, '\n')) f
  where c.MODEL_ID = 2635 and c.PERIOD = (select D from dd)::string and f.value::string ilike 'CONSUMO TOTAL,%'
),
dapi as (select b.*, m.MTD_PREV_GWH from REN_GAS_BALANCE_DAILY b join REN_GAS_MTD m using (DAY) where b.DAY = (select D from dd)),
-- Terminal de GNL and Armazenamento: REN's 2025 publications against its own data, and the latest month of REN's tables
-- against the sum of the API's days (whole GWh a day: TOL from the 24 months compared on 5 December 2026, which leave out
-- the day the API lacks in February 2025). Storage at the month's end is not compared: REN's table restated it in 5 of
-- those 24 months (February to May 2025, May 2026), by up to 68 GWh.
gm as (select * from REN_GNL_MONTHLY where MONTH = (select M from mm)),
gd as (select sum(DESCARGA_GWH) D, sum(EMISSAO_GWH) E, sum(CISTERNAS_GWH) C, max_by(EXISTENCIAS_GWH, DAY) S from REN_GNL_DAILY where date_trunc(month, DAY) = (select M from mm)),
gy as (select * from REN_GNL_YEARLY where YEAR = 2025),
am as (select * from REN_ARM_MONTHLY where MONTH = (select M from mm)),
ad as (select sum(INJECAO_GWH) I, sum(EXTRACAO_GWH) X from REN_ARM_DAILY where date_trunc(month, DAY) = (select M from mm)),
ay as (select * from REN_ARM_YEARLY where YEAR = 2025),
pf as (select ID, VALOR from REN_GAS_PUBLISHED_FACTS),
checks as (
  select 'Consumo total no mês (GWh)' CHECK_NAME, (select V2 from pub where MODEL_ID = 2642 and LABEL = 'CONSUMO TOTAL') EXPECTED,
    (select CONSUMO_GWH from api) ACTUAL, 1 TOL, 'Balanço mensal' PAGINA
  union all select 'Consumo para produção de eletricidade no mês (GWh)', (select V2 from pub where MODEL_ID = 2642 and LABEL = 'MERCADO ELÉTRICO'), (select ELETRICO_GWH from api), 1, 'Balanço mensal'
  union all select 'Consumo convencional no mês (GWh)', (select V2 from pub where MODEL_ID = 2642 and LABEL = 'MERCADO CONVENCIONAL'), (select CONVENCIONAL_GWH from api), 1, 'Balanço mensal'
  union all select 'Consumo acumulado no ano (GWh)', (select V3 from pub where MODEL_ID = 2642 and LABEL = 'CONSUMO TOTAL'), (select C from ytd), 12, 'Balanço mensal'
  union all select 'Ponta do mês (MW)', (select V1 from pub where MODEL_ID = 2642 and LABEL = 'CONSUMO TOTAL'), (select PEAK_MW from api), 15, 'Balanço mensal'
  union all select 'Entradas pelo terminal de GNL (GWh)', (select V1 from pub where MODEL_ID = 3189 and GRUPO = 'ENTRADAS' and LABEL = 'Terminal GNL'), (select ENTRADA_TGNL_GWH from api), 1, 'Balanço mensal'
  union all select 'Entradas pelas interligações (GWh)', (select V1 from pub where MODEL_ID = 3189 and GRUPO = 'ENTRADAS' and LABEL = 'Interligações'), (select ENTRADA_INTERLIGACOES_GWH from api), 1, 'Balanço mensal'
  union all select 'Saídas pelas interligações (GWh)', (select V1 from pub where MODEL_ID = 3189 and GRUPO = 'SAÍDAS' and LABEL = 'Interligações'), (select SAIDA_INTERLIGACOES_GWH from api), 1, 'Balanço mensal'
  union all select 'Saídas para a distribuição e clientes, GRMS (GWh)', (select V1 from pub where MODEL_ID = 3189 and GRUPO = 'SAÍDAS' and LABEL = 'GRMS'), (select SAIDA_GRMS_GWH from api), 1, 'Balanço mensal'
  union all select 'Preço médio do gás em Portugal no mês (€/MWh x100)', (select round(100 * V1) from pub where MODEL_ID = 2648 and LABEL = 'Preço Médio'),
    (select round(100 * PT_EUR_MWH) from REN_GAS_MARKET_MONTHLY where MONTH = (select M from mm)), 1, 'Mercado'
  union all select 'Dias do mês com o preço do Data Hub diferente do de referência do MIBGAS', 0,
    (select count_if(abs(PT_EUR_MWH - DA_REF_EUR_MWH) > 0.005) from REN_GAS_MARKET_DAILY where date_trunc(month, DAY) = (select M from mm) and PT_EUR_MWH is not null), 0, 'Mercado'
  union all select 'Fluxos da ENTSOG face ao balanço do Data Hub no mês, diferença (GWh)', 0,
    (select round(sum(abs(round(e.SINES_GWH) - b.RNTG_ENTRADA_TGNL_GWH) + abs(round(e.VIP_ENTRADA_GWH) - b.RNTG_ENTRADA_INTERLIGACOES_GWH)
                      + abs(round(e.VIP_SAIDA_GWH) - b.RNTG_SAIDA_INTERLIGACOES_GWH)))
     from REN_GAS_ENTSOG_DAILY e join REN_GAS_BALANCE_DAILY b using (DAY) where date_trunc(month, b.DAY) = (select M from mm)),
    (select 3 * day(last_day((select M from mm)))), 'Balanço diário'
  union all select 'Ponta do dia (MW)', (select PONTA from dpub), (select PEAK_MW from dapi), 15, 'Balanço diário'
  union all select 'Consumo do dia (GWh)', (select GWH from dpub), (select CONSUMO_GWH from dapi), 0, 'Balanço diário'
  union all select 'Consumo do dia equivalente do ano anterior (GWh)', (select EQ from dpub), (select EQ_CONSUMO_GWH from dapi), 0, 'Balanço diário'
  union all select 'Consumo acumulado no mês (GWh)', (select MTD from dpub), (select MTD_GWH from dapi), 1, 'Balanço diário'
  union all select 'Dia de maior consumo de 2025, Dados Técnicos (GWh)', (select VALOR from REN_GAS_PUBLISHED_FACTS where ID = 'DIA_MAXIMO_2025'),
    (select DIA_MAXIMO_GWH from REN_GAS_YEAR_PEAKS where YEAR = 2025), 0, 'Evolução do consumo'
  union all select 'Ponta horária de 2025, Dados Técnicos (GWh x10)', (select 10 * VALOR from REN_GAS_PUBLISHED_FACTS where ID = 'PONTA_2025'),
    (select round(PONTA_MW / 100) from REN_GAS_YEAR_PEAKS where YEAR = 2025), 0, 'Evolução do consumo'
  union all select 'Consumo de 2025 abaixo do máximo de 2017, Dados Técnicos (%)', (select VALOR from REN_GAS_PUBLISHED_FACTS where ID = 'ABAIXO_2017_DT'),
    (select round(100 * (1 - a.CONSUMO_GWH / b.CONSUMO_GWH)) from REN_GAS_YEARLY a, REN_GAS_YEARLY b where a.YEAR = 2025 and b.YEAR = 2017), 0, 'Evolução do consumo'
  union all select 'Navios descarregados em 2025, Dados Técnicos', (select VALOR from pf where ID = 'GNL_NAVIOS_2025'), (select NAVIOS from gy), 0, 'Navios e descargas'
  union all select 'Energia descarregada em 2025, Dados Técnicos (TWh x10)', (select 10 * VALOR from pf where ID = 'GNL_DESCARGA_2025'), (select round(DESCARGA_GWH / 100) from gy), 0, 'Navios e descargas'
  union all select 'Energia descarregada de navios no mês, soma dos dias (GWh)', (select DESCARGA_GWH from gm), (select D from gd), 2, 'Navios e descargas'
  union all select 'Emissão para a rede em 2025, Dados Técnicos (TWh x10)', (select 10 * VALOR from pf where ID = 'GNL_EMISSAO_2025'), (select round(EMISSAO_GWH / 100) from gy), 0, 'Existências e regaseificação'
  union all select 'Maior emissão diária de 2025, Relatório Integrado (GWh x10)', (select 10 * VALOR from pf where ID = 'GNL_EMISSAO_MAX_2025'),
    (select round(10 * max(EMISSAO_GWH)) from REN_GNL_DAILY where year(DAY) = 2025), 5, 'Existências e regaseificação'
  union all select 'Emissão para a rede no mês, soma dos dias (GWh)', (select EMISSAO_GWH from gm), (select E from gd), 7, 'Existências e regaseificação'
  union all select 'Existências de GNL no fim do mês (GWh)', (select EXISTENCIAS_GWH from gm), (select S from gd), 1, 'Existências e regaseificação'
  union all select 'Cisternas em 2025, Dados Técnicos e ERSE', (select VALOR from pf where ID = 'GNL_CISTERNAS_2025'), (select CISTERNAS from gy), 0, 'Expedição por cisterna'
  union all select 'Energia expedida por cisterna em 2025, Dados Técnicos (TWh x10)', (select 10 * VALOR from pf where ID = 'GNL_CISTERNAS_TWH_2025'), (select round(CISTERNAS_GWH / 100) from gy), 0, 'Expedição por cisterna'
  union all select 'Energia expedida por cisterna no mês, soma dos dias (GWh)', (select CISTERNAS_GWH from gm), (select C from gd), 16, 'Expedição por cisterna'
  union all select 'Enchimento a 1 de novembro de 2025, ERSE (% x10)', (select 10 * VALOR from pf where ID = 'ARM_ENCHIMENTO_1NOV_2025'),
    (select round(10 * EXISTENCIAS_PCT) from REN_ARM_DAILY where DAY = '2025-11-01'), 0, 'Existências'
  union all select 'Existências a 31 de dezembro de 2025, ERSE (% x10)', (select 10 * VALOR from pf where ID = 'ARM_31DEZ_2025'),
    (select round(10 * EXISTENCIAS_PCT) from REN_ARM_DAILY where DAY = '2025-12-31'), 0, 'Existências'
  union all select 'Capacidade comercial em que assenta a percentagem do Data Hub, ERSE (GWh)', (select VALOR from pf where ID = 'ARM_COMERCIAL'),
    (select median(REF_GWH) from REN_ARM_DAILY where DAY > dateadd(day, -365, (select max(DAY) from REN_ARM_DAILY)) and EXISTENCIAS_PCT > 5), 10, 'Existências'
  union all select 'Injeção e extração no Carriço em 2025, Dados Técnicos (TWh x10)', (select 10 * VALOR from pf where ID = 'ARM_MOVIMENTOS_2025'),
    (select round((INJECAO_GWH + EXTRACAO_GWH) / 100) from ay), 0, 'Injeção e extração'
  union all select 'Maior extração diária de 2025, Relatório Integrado (GWh x10)', (select 10 * VALOR from pf where ID = 'ARM_EXTRACAO_MAX_2025'),
    (select round(10 * max(EXTRACAO_GWH)) from REN_ARM_DAILY where year(DAY) = 2025), 5, 'Injeção e extração'
  union all select 'Maior injeção diária de 2025, Relatório Integrado (GWh x10)', (select 10 * VALOR from pf where ID = 'ARM_INJECAO_MAX_2025'),
    (select round(10 * max(INJECAO_GWH)) from REN_ARM_DAILY where year(DAY) = 2025), 5, 'Injeção e extração'
  union all select 'Injeção no mês, soma dos dias (GWh)', (select INJECAO_GWH from am), (select I from ad), 10, 'Injeção e extração'
  union all select 'Extração no mês, soma dos dias (GWh)', (select EXTRACAO_GWH from am), (select X from ad), 3, 'Injeção e extração'
  union all select 'Soma das seis cavidades, PDIRG (GWh)', (select VALOR from pf where ID = 'ARM_CAPACIDADE_PDIRG'), (select sum(GWH) from REN_ARM_CAVITIES), 0, 'Cavidades do Carriço'
  union all select 'Cavidades no fim de 2025, quadro da rede do Data Hub', (select VALOR from pf where ID = 'ARM_CAVIDADES'), (select CAVIDADES from REN_GAS_NETWORK_YEARLY where YEAR = 2025), 0, 'Cavidades do Carriço'
  union all select 'Pontos de abastecimento dos 29 concelhos, PDIRD, face ao Relatório Integrado', (select VALOR from pf where ID = 'DIST_PONTOS_2025'),
    (select sum(PONTOS) from REN_DIST_CONCELHOS where YEAR = 2025), 0, 'Clientes e consumo'
  union all select 'Pontos de abastecimento da REN Portgás, ERSE, face ao Relatório Integrado', (select VALOR from pf where ID = 'DIST_PONTOS_2025'),
    (select PONTOS from REN_DIST_OPERATORS where ORD = 'REN Portgás'), 0, 'Clientes e consumo'
  union all select 'Pontos de abastecimento dos três segmentos, Relatório Integrado', (select VALOR from pf where ID = 'DIST_PONTOS_2025'),
    (select sum(VALOR) from pf where ID in ('DIST_BPI_PONTOS', 'DIST_BPS_PONTOS', 'DIST_MP_PONTOS')), 0, 'Clientes e consumo'
  union all select 'Energia dos três segmentos, Relatório Integrado (GWh)', (select VALOR from pf where ID = 'DIST_GWH_2025'),
    (select sum(VALOR) from pf where ID in ('DIST_BPI_GWH', 'DIST_BPS_GWH', 'DIST_MP_GWH')), 0, 'Clientes e consumo'
  union all select 'Energia dos 29 concelhos, PDIRD Anexo 1, face ao total do PDIRD (GWh)', (select VALOR from pf where ID = 'DIST_GWH_PDIRD'),
    (select round(sum(MWH) / 1000) from REN_DIST_CONCELHOS where YEAR = 2025), 0, 'Clientes e consumo'
  union all select 'Extensão da rede, ERSE, face ao Relatório Integrado (km)', (select VALOR from pf where ID = 'DIST_KM_2025'),
    (select KM from REN_DIST_OPERATORS where ORD = 'REN Portgás'), 0, 'Rede e ligações'
  union all select 'Rede de baixa e média pressão, Relatório Integrado, face ao total (km)', (select VALOR from pf where ID = 'DIST_KM_2025'),
    (select sum(VALOR) from pf where ID in ('DIST_KM_BP', 'DIST_KM_MP')), 0, 'Rede e ligações'
  union all select 'Pontos de entrega dos onze operadores, ERSE, face ao total nacional', (select VALOR from pf where ID = 'DIST_ERSE_TOTAL_PONTOS'), (select sum(PONTOS) from REN_DIST_OPERATORS), 0, 'Rede e ligações'
  union all select 'Leituras até 64 dias, relatório da REN Portgás, face à ERSE (% x10)', (select 10 * VALOR from pf where ID = 'DIST_LEITURAS_PCT'),
    (select round(1000 * a.VALOR / (b.VALOR + c.VALOR)) from pf a, pf b, pf c where a.ID = 'DIST_LEITURAS_64' and b.ID = 'DIST_LEITURAS_ORD' and c.ID = 'DIST_LEITURAS_CLIENTES'), 0, 'Contadores e leituras'
  union all select 'Emergências com chegada até 60 minutos, relatório da REN Portgás, face à ERSE (% x10)', (select 10 * VALOR from pf where ID = 'DIST_EMERG_60_PCT'),
    (select round(1000 * a.VALOR / b.VALOR) from pf a, pf b where a.ID = 'DIST_EMERG_60_N' and b.ID = 'DIST_EMERGENCIAS'), 0, 'Emergência e assistência'
  -- ERSE names the operators below their standard; recount them from the percentages, against the operator's published
  -- standard or else the lower one (96% for readings), adding 10 for any operator that ERSE and the percentages place differently.
  union all select 'Operadores abaixo do padrão nas leituras e nas emergências, ERSE face às percentagens', (select count_if(not CUMPRE) from REN_DIST_RANKING),
    (select count_if(b) + 10 * count_if(b = CUMPRE) from (select CUMPRE, PCT < coalesce(PADRAO, iff(INDICADOR = 'LEITURAS_64_DIAS', 96, 85)) b from REN_DIST_RANKING)), 0, 'Emergência e assistência'
  union all select 'Emergências e assistências técnicas, face às intervenções de 2025', (select VALOR from REN_DIST_KPIS where CHAVE = 'INTERVENCOES' and YEAR = 2025),
    (select sum(VALOR) from REN_DIST_KPIS where CHAVE in ('EMERGENCIAS', 'ASSISTENCIAS') and YEAR = 2025), 0, 'Emergência e assistência'
  union all select 'Duração por cliente, ERSE, face a interrupções por cliente vezes duração de cada uma (min x100)',
    (select round(100 * NAO_CONTROLAVEL_ACIDENTAL) from REN_DIST_CONTINUITY where ORD = 'REN Portgás' and YEAR = 2025 and INDICADOR = 'MINUTOS_POR_CLIENTE'),
    (select round(100 * a.NAO_CONTROLAVEL_ACIDENTAL * b.NAO_CONTROLAVEL_ACIDENTAL / 1000) from REN_DIST_CONTINUITY a join REN_DIST_CONTINUITY b using (ORD, YEAR)
     where a.ORD = 'REN Portgás' and a.YEAR = 2025 and a.INDICADOR = 'INTERRUPCOES_POR_1000_CLIENTES' and b.INDICADOR = 'MINUTOS_POR_INTERRUPCAO'), 1, 'Emergência e assistência'
  union all select 'Poder calorífico em Sines em 2025, mínimo, ENTSOG face à ERSE (kWh/m3(n) x100)', (select round(100 * PCS_MIN) from REN_GAS_QUALITY where PONTO = 'Terminal Atlântico'),
    (select round(100 * min(PCS_SINES)) from REN_GAS_ENTSOG_DAILY where year(DAY) = 2025), 0, 'Qualidade do gás'
  union all select 'Poder calorífico em Sines em 2025, máximo, ENTSOG face à ERSE (kWh/m3(n) x100)', (select round(100 * PCS_MAX) from REN_GAS_QUALITY where PONTO = 'Terminal Atlântico'),
    (select round(100 * max(PCS_SINES)) from REN_GAS_ENTSOG_DAILY where year(DAY) = 2025), 0, 'Qualidade do gás'
  union all select 'Pontos monitorizados com o índice de Wobbe fora dos limites em 2025', 0,
    (select count_if(WOBBE_MIN < 48.17 or WOBBE_MAX > 57.66) from REN_GAS_QUALITY), 0, 'Qualidade do gás'
)
select CHECK_NAME, EXPECTED, ACTUAL, TOL, PAGINA,
  case when PAGINA in ('Navios e descargas', 'Existências e regaseificação', 'Expedição por cisterna') then 'terminal-gnl'
       when PAGINA in ('Existências', 'Injeção e extração', 'Cavidades do Carriço') then 'armazenamento'
       when PAGINA in ('Clientes e consumo', 'Rede e ligações', 'Contadores e leituras', 'Emergência e assistência') then 'distribuicao'
       when PAGINA in ('Hidrogénio', 'Biometano', 'Qualidade do gás') then 'gases-renovaveis' else 'sistema-gas' end AREA,
  (select M from mm) MES, (select D from dd) DIA, abs(ACTUAL - EXPECTED) <= TOL PASS from checks;

select CHECK_NAME, EXPECTED, ACTUAL, TOL, PASS from REN_GAS_CHECKS order by PAGINA, CHECK_NAME;
