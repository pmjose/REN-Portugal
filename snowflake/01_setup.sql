-- REN_INSIGHTS: the Snowflake side of the REN Insights portal. Real data from REN's public Data Hub API and Open-Meteo,
-- Snowflake ML forecasts and anomaly detection, Cortex AI briefs and a Cortex Agent. Every object is prefixed so the
-- whole footprint is one database, one warehouse, one integration and one network rule.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/01_setup.sql

create database if not exists REN_INSIGHTS comment = 'REN Insights demo: REN Data Hub (public data), Snowflake ML, Cortex AI';
create schema if not exists REN_INSIGHTS.RAW comment = 'Raw API payloads as received';
create schema if not exists REN_INSIGHTS.CORE comment = 'Typed daily, quarter-hourly and monthly tables';
create schema if not exists REN_INSIGHTS.ML comment = 'Snowflake ML models and their outputs';
create schema if not exists REN_INSIGHTS.AI comment = 'Agents, alerts, Cortex AI briefs, semantic view and Cortex Agent';

create warehouse if not exists REN_WH
  warehouse_size = XSMALL auto_suspend = 60 auto_resume = true initially_suspended = true
  comment = 'REN Insights: loads, ML and AI';

-- Egress only to the public sources the pipeline reads: REN's Data Hub (its API and the site's CSV exports),
-- Open-Meteo, the ENTSOG Transparency Platform, MIBGAS's yearly market files, and the open geodata of the Território
-- pages (OpenStreetMap through Overpass, DGT's OGC API and ICNF's burnt areas).
-- Also the EEGO's monthly statistics of guarantees of origin (eego.ren.pt) and BASE, the public contracts portal.
create or replace network rule REN_INSIGHTS.RAW.REN_DATAHUB_NETRULE
  mode = egress type = host_port
  value_list = ('servicebus.ren.pt', 'datahub.ren.pt', 'archive-api.open-meteo.com', 'api.open-meteo.com',
                'transparency.entsog.eu', 'www.mibgas.es', 'overpass-api.de', 'ogcapi.dgterritorio.gov.pt', 'si.icnf.pt',
                'eego.ren.pt', 'www.base.gov.pt');

create or replace external access integration REN_DATAHUB_EAI
  allowed_network_rules = (REN_INSIGHTS.RAW.REN_DATAHUB_NETRULE)
  enabled = true
  comment = 'REN Insights: REN Data Hub, Open-Meteo, ENTSOG, MIBGAS, OpenStreetMap, DGT, ICNF, the EEGO and BASE (public, no keys)';

create table if not exists REN_INSIGHTS.RAW.REN_DATAHUB (
  ENDPOINT string comment 'Data Hub path, e.g. electricity/ElectricityConsumptionSupplyDaily',
  PERIOD string comment 'YYYY-MM-DD for daily endpoints, YYYY-MM for monthly, YYYY for yearly',
  PAYLOAD variant,
  FETCHED_AT timestamp_ltz
) comment = 'REN Data Hub API payloads, one row per endpoint and period';

create table if not exists REN_INSIGHTS.RAW.REN_WEATHER (
  CITY string, DAY date, TMEAN float, TMIN float, TMAX float,
  KIND string comment 'obs (archive) or fc (forecast)',
  FETCHED_AT timestamp_ltz
) comment = 'Open-Meteo daily temperature, Lisbon and Porto';

create table if not exists REN_INSIGHTS.RAW.REN_DATAHUB_CSV (
  MODEL_ID int comment 'Data Hub export model: 2635 daily gas consumption with the peak hour, 3894 gas network by year',
  PERIOD string comment 'YYYY-MM-DD for daily exports, YYYY for yearly',
  BODY string comment 'The CSV exactly as the Data Hub site exports it',
  FETCHED_AT timestamp_ltz
) comment = 'REN Data Hub site exports (datahub.ren.pt/service/exports/csv) for figures the API does not carry';

create table if not exists REN_INSIGHTS.RAW.REN_ENTSOG (
  INDICATOR string comment 'Physical Flow, GCV or Firm Technical', POINT_KEY string, POINT_LABEL string,
  DIRECTION string comment 'entry or exit, as ENTSOG reports it for the Portuguese TSO', GAS_DAY date comment 'Gas day starting at 05:00 UTC',
  VALUE float, UNIT string, FLOW_STATUS string, UPDATED_AT timestamp_tz, FETCHED_AT timestamp_ltz
) comment = 'ENTSOG Transparency Platform, daily data for REN Gasodutos points: VIP Iberico, Sines LNG and Carrico storage';

create table if not exists REN_INSIGHTS.RAW.REN_MIBGAS_TRADES (
  TRADING_DAY date, PRODUCT string, PLACE string, AREA string, FIRST_DAY date, LAST_DAY date,
  REFERENCE_PRICE float, AUCTION_PRICE float, LAST_PRICE float, MAX_PRICE float, MIN_PRICE float,
  AUCTION_VOLUME_MWH float, OTC_VOLUME_MWH float, VOLUME_MWH float, FETCHED_AT timestamp_ltz
) comment = 'MIBGAS yearly data files, sheet Trading Data PVB&VTP, Portuguese zone (VTP) rows only; prices in EUR/MWh';

create table if not exists REN_INSIGHTS.RAW.REN_MIBGAS_IMBALANCE (
  DAY date, ZONE string, WEIGHTED_AVERAGE_PRICE float, TSO_HIGHEST_PURCHASE_PRICE float, TSO_LOWEST_SALE_PRICE float,
  MARGINAL_PURCHASE_PRICE float, MARGINAL_SALES_PRICE float, INTRADAY_REFERENCE_PRICE float, FETCHED_AT timestamp_ltz
) comment = 'MIBGAS yearly data files, sheet Prices PVB&VTP Imbalances Rates, Portuguese zone; EUR/MWh';

create table if not exists REN_INSIGHTS.RAW.REN_OPEN_GEO (
  LAYER string comment 'osm_linhas, osm_gasodutos, osm_subestacoes, dgt_zec, dgt_zpe, dgt_areas_protegidas or icnf_YYYY (burnt areas of a year)',
  FEATURE_ID string, PROPS variant comment 'The feature''s attributes (OSM tags, DGT or ICNF properties)',
  SRID int comment '4326 (longitude, latitude) for OpenStreetMap and DGT; 3763 (PT-TM06) for ICNF',
  GEOJSON string comment 'The geometry as GeoJSON in its SRID', FETCHED_AT timestamp_ltz
) comment = 'Open geodata for the Território pages: OpenStreetMap (ODbL), DGT (CC BY 4.0) and ICNF burnt areas, one row per feature';

create table if not exists REN_INSIGHTS.RAW.REN_WEATHER_POINTS (
  POINT_ID string comment 'OpenStreetMap id of the substation', NAME string, LAT float, LON float, DAY date,
  GUST_MAX_KMH float comment 'Daily maximum wind gust at 10 m, km/h', TMAX float comment 'Daily maximum temperature at 2 m, °C',
  FETCHED_AT timestamp_ltz
) comment = 'Open-Meteo archive, daily gusts and maximum temperature at the RNT substations mapped in OpenStreetMap';
