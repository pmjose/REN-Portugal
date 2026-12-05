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

-- ---------- Published figures, with the words and the page of the document they come from ----------
-- Read in each PDF on 5 December 2026; the page in the URL is the PDF's page.
create or replace table REN_GAS_SOURCES (ID string, TITLE string, PUBLISHER string, PUBLISHED string, URL string);
insert into REN_GAS_SOURCES values
  ('DT25', 'Dados Técnicos 2025', 'REN', 'março de 2026', 'https://www.ren.pt/media/2cbfm5p4/ren-dados-te-cnicos-2025.pdf'),
  ('RI25', 'Relatório Integrado 2025', 'REN', 'março de 2026', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf'),
  ('PDIRG', 'PDIRG 2026-2035, proposta inicial', 'REN', 'março de 2025', 'https://www.erse.pt/media/b4cknwij/pdirg-2026-2035-proposta-inicial-sem-anexos.pdf'),
  ('ENTSOG', 'Transparency Platform: fluxos físicos, poder calorífico e capacidade firme', 'ENTSOG', 'dados diários', 'https://transparency.entsog.eu/'),
  ('MIBGAS', 'Ficheiros anuais de negociação e preços de desequilíbrio', 'MIBGAS', 'dados diários', 'https://www.mibgas.es/en/file-access');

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
  ('COMPENSACAO_VENDA_MWH', 'sistema-gas', 'Gás vendido em ações de compensação da rede em 2025', 200380, 'MWh', '31 ações de compensação da rede, para a venda de gás, num total de 200.380 MWh', 'https://www.ren.pt/media/ckybesi2/ren-relatorio-integrado-2025.pdf#page=65');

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
-- Thousands grouped with a space, as REN writes them.
v as (
  select trim(replace(to_varchar(dh.CONSUMO, '999,999,999'), ',', ' ')) CONSUMO,
    trim(replace(to_varchar(dh.IMPORTACAO, '999,999,999'), ',', ' ')) IMPORTACAO,
    trim(replace(to_varchar(dh.EXPORTACAO, '999,999,999'), ',', ' ')) EXPORTACAO,
    trim(replace(to_varchar(round(mb.MWH), '999,999,999'), ',', ' ')) MIBGAS
  from dh, mb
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
  'Soma dos ficheiros do MIBGAS: ' || MIBGAS || ' MWh' from v;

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
)
select CHECK_NAME, EXPECTED, ACTUAL, TOL, PAGINA, (select M from mm) MES, (select D from dd) DIA, abs(ACTUAL - EXPECTED) <= TOL PASS from checks;

select CHECK_NAME, EXPECTED, ACTUAL, TOL, PASS from REN_GAS_CHECKS order by PAGINA, CHECK_NAME;
