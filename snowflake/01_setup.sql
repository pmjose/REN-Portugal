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

-- Egress only to the two public APIs the pipeline reads.
create or replace network rule REN_INSIGHTS.RAW.REN_DATAHUB_NETRULE
  mode = egress type = host_port
  value_list = ('servicebus.ren.pt', 'archive-api.open-meteo.com', 'api.open-meteo.com');

create or replace external access integration REN_DATAHUB_EAI
  allowed_network_rules = (REN_INSIGHTS.RAW.REN_DATAHUB_NETRULE)
  enabled = true
  comment = 'REN Insights: REN Data Hub API and Open-Meteo (public, no keys)';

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
