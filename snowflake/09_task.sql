-- REN_INSIGHTS: the daily refresh as a Snowflake task graph. Every morning at 07:00 (Lisbon) the root task fetches this
-- repository from GitHub and loads the last days from the REN Data Hub (its API and its site's tables), Open-Meteo,
-- ENTSOG and MIBGAS; the child tasks then run the same versioned scripts as scripts/refresh.sh, straight from the
-- repository: CORE, the Eletricidade tables and the published grid figures, the Gás and Ativos tables, ML (retrained daily), agents
-- and alerts, Cortex AI briefs, the recorded Cortex Agent answers and the export views. A finalizer records the outcome.
-- The portal reads the export as static JSON, so publishing stays a separate step: EXPORT_ONLY=1 scripts/refresh.sh.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/09_task.sql
use database REN_INSIGHTS;
use schema AI;
use warehouse REN_WH;

-- Read-only access to the public repository: no credentials, so only public repositories are reachable.
create or replace api integration REN_GITHUB_API
  api_provider = git_https_api
  api_allowed_prefixes = ('https://github.com/pmjose/')
  enabled = true
  comment = 'REN Insights: read the pipeline scripts from the public GitHub repository';

create or replace git repository REN_INSIGHTS.AI.REN_REPO
  api_integration = REN_GITHUB_API
  origin = 'https://github.com/pmjose/REN-Portugal.git'
  comment = 'REN Insights: the versioned SQL scripts the daily task graph runs';

-- One row per run: when it started and finished, and whether every task succeeded.
create table if not exists REN_INSIGHTS.AI.REN_REFRESH_LOG (
  RUN_GROUP_ID string, STARTED_AT timestamp_ltz, FINISHED_AT timestamp_ltz, STATUS string,
  TASKS_OK number, TASKS_FAILED number, TASKS_SKIPPED number, DETAIL variant
) comment = 'REN Insights daily refresh: outcome of each run of the task graph';

-- Suspend the graph before replacing it (a root task cannot be replaced while it runs the schedule).
alter task if exists REN_REFRESH suspend;

-- Root: fetch the repository, then load yesterday and the nine days before it (the Data Hub revises recent days).
create or replace task REN_REFRESH
  warehouse = REN_WH
  schedule = 'USING CRON 0 7 * * * Europe/Lisbon'
  timezone = 'Europe/Lisbon'
  user_task_timeout_ms = 3600000
  suspend_task_after_num_failures = 3
  task_auto_retry_attempts = 1
  comment = 'REN Insights daily refresh: fetch the repository and load the REN Data Hub, Open-Meteo, ENTSOG and MIBGAS'
as
execute immediate $$
begin
  alter git repository REN_INSIGHTS.AI.REN_REPO fetch;
  call REN_INSIGHTS.RAW.REN_LOAD_DATAHUB(dateadd(day, -10, current_date()), dateadd(day, -1, current_date()));
  call REN_INSIGHTS.RAW.REN_LOAD_WEATHER(dateadd(day, -10, current_date()), dateadd(day, -1, current_date()));
  -- The gas sources outside the Data Hub API: if one of them is down, the refresh goes on and the Gás pages keep the
  -- last data loaded, with its date.
  begin
    call REN_INSIGHTS.RAW.REN_LOAD_DATAHUB_EXPORTS(dateadd(day, -10, current_date()), dateadd(day, -1, current_date()));
  exception when other then null;
  end;
  begin
    -- ENTSOG revises recent days, so the last 30 are reloaded.
    call REN_INSIGHTS.RAW.REN_LOAD_ENTSOG(dateadd(day, -30, current_date()), dateadd(day, -1, current_date()));
  exception when other then null;
  end;
  begin
    call REN_INSIGHTS.RAW.REN_LOAD_MIBGAS(year(dateadd(day, -10, current_date())), year(current_date()));
  exception when other then null;
  end;
end;
$$;

create or replace task REN_REFRESH_CORE
  warehouse = REN_WH timezone = 'Europe/Lisbon' user_task_timeout_ms = 1800000
  comment = 'REN Insights: typed CORE tables and the checks against REN published figures'
  after REN_REFRESH
as execute immediate from @REN_INSIGHTS.AI.REN_REPO/branches/main/snowflake/03_core.sql;

-- The Eletricidade tables: balances in REN's row order, peaks, utilisation, price and flow profiles (the peak model reads them).
create or replace task REN_REFRESH_ELEC
  warehouse = REN_WH timezone = 'Europe/Lisbon' user_task_timeout_ms = 1800000
  comment = 'REN Insights: Eletricidade balances, peaks, utilisation and profiles, checked against REN''s pages'
  after REN_REFRESH_CORE
as execute immediate from @REN_INSIGHTS.AI.REN_REPO/branches/main/snowflake/10_eletricidade.sql;

-- The transmission grid and system services, from REN's, ERSE's, DGEG's and ENTSO-E's published reports.
create or replace task REN_REFRESH_RNT
  warehouse = REN_WH timezone = 'Europe/Lisbon' user_task_timeout_ms = 900000
  comment = 'REN Insights: RNT inventory, quality, incidents, reception capacity and system services from published reports'
  after REN_REFRESH_CORE
as execute immediate from @REN_INSIGHTS.AI.REN_REPO/branches/main/snowflake/11_rede.sql;

-- The Gás tables: hourly profiles, balances, records, temperature, ENTSOG flows and the market, checked against REN's tables.
create or replace task REN_REFRESH_GAS
  warehouse = REN_WH timezone = 'Europe/Lisbon' user_task_timeout_ms = 900000
  comment = 'REN Insights: Gás balances, hourly profiles, records, ENTSOG flows and the gas market, checked against REN''s monthly tables'
  after REN_REFRESH_CORE
as execute immediate from @REN_INSIGHTS.AI.REN_REPO/branches/main/snowflake/12_gas.sql;

-- Ativos e território: investment, the network plans and licensing, from published documents and APA's SIAIA.
create or replace task REN_REFRESH_ATIVOS
  warehouse = REN_WH timezone = 'Europe/Lisbon' user_task_timeout_ms = 900000
  comment = 'REN Insights: Ativos e território, investment, network plans and licensing from published documents, with checks'
  after REN_REFRESH_CORE
as execute immediate from @REN_INSIGHTS.AI.REN_REPO/branches/main/snowflake/13_ativos.sql;

-- Negócios and Empresa: the pages built from REN's publications, plus the nightly loads of the EEGO's statistics and BASE's contracts.
create or replace task REN_REFRESH_EMPRESA
  warehouse = REN_WH timezone = 'Europe/Lisbon' user_task_timeout_ms = 1800000
  comment = 'REN Insights: Internacional and Empresa from the Relatórios Integrados and results reports, with checks, and the newest EEGO statistics and BASE contracts'
  after REN_REFRESH_CORE
as execute immediate from @REN_INSIGHTS.AI.REN_REPO/branches/main/snowflake/14_empresa.sql;

-- The models retrain every day (about 20 minutes on XSMALL): a Snowflake ML forecast starts where its training data
-- ends, so retraining is what keeps D+1 the day after the last day REN published.
create or replace task REN_REFRESH_ML
  warehouse = REN_WH timezone = 'Europe/Lisbon' user_task_timeout_ms = 3600000
  comment = 'REN Insights: retrain the Snowflake ML forecasts (consumption, peak, gas) and anomaly detection'
  after REN_REFRESH_ELEC
as execute immediate from @REN_INSIGHTS.AI.REN_REPO/branches/main/snowflake/04_ml.sql;

create or replace task REN_REFRESH_ALERTS
  warehouse = REN_WH timezone = 'Europe/Lisbon' user_task_timeout_ms = 1800000
  comment = 'REN Insights: agents, signals, episodes and alerts with their reasoning trace'
  after REN_REFRESH_ML
as execute immediate from @REN_INSIGHTS.AI.REN_REPO/branches/main/snowflake/05_alerts.sql;

create or replace task REN_REFRESH_AI
  warehouse = REN_WH timezone = 'Europe/Lisbon' user_task_timeout_ms = 1800000
  comment = 'REN Insights: facts, Cortex AI briefs and page readings checked against the facts, semantic view and Cortex Agent'
  after REN_REFRESH_ALERTS, REN_REFRESH_RNT, REN_REFRESH_GAS, REN_REFRESH_ATIVOS, REN_REFRESH_EMPRESA
as execute immediate from @REN_INSIGHTS.AI.REN_REPO/branches/main/snowflake/06_ai.sql;

create or replace task REN_REFRESH_QA
  warehouse = REN_WH timezone = 'Europe/Lisbon' user_task_timeout_ms = 3600000
  comment = 'REN Insights: re-record the Cortex Agent answers shown in CoWork'
  after REN_REFRESH_AI
as execute immediate from @REN_INSIGHTS.AI.REN_REPO/branches/main/snowflake/07_agent_qa.sql;

create or replace task REN_REFRESH_EXPORT
  warehouse = REN_WH timezone = 'Europe/Lisbon' user_task_timeout_ms = 900000
  comment = 'REN Insights: the export views the portal JSON is written from'
  after REN_REFRESH_QA
as execute immediate from @REN_INSIGHTS.AI.REN_REPO/branches/main/snowflake/08_export.sql;

-- Runs after every run, failed or not: records which tasks succeeded, failed or were skipped.
create or replace task REN_REFRESH_LOG_RUN
  warehouse = REN_WH timezone = 'Europe/Lisbon'
  comment = 'REN Insights: record the outcome of the daily refresh'
  finalize = REN_REFRESH
as
execute immediate $$
begin
  let rg string := system$task_runtime_info('CURRENT_TASK_GRAPH_RUN_GROUP_ID');
  insert into REN_INSIGHTS.AI.REN_REFRESH_LOG
  select :rg, min(QUERY_START_TIME), current_timestamp(),
    iff(count_if(STATE = 'FAILED') > 0, 'FAILED', 'SUCCEEDED'),
    count_if(STATE = 'SUCCEEDED'), count_if(STATE = 'FAILED'), count_if(STATE = 'SKIPPED'),
    array_agg(object_construct('task', NAME, 'state', STATE, 'error', ERROR_MESSAGE)) within group (order by SCHEDULED_TIME)
  from table(REN_INSIGHTS.information_schema.task_history(scheduled_time_range_start => dateadd(hour, -6, current_timestamp()), result_limit => 1000))
  where GRAPH_RUN_GROUP_ID = :rg and NAME <> 'REN_REFRESH_LOG_RUN';
end;
$$;

-- Children and the finalizer first, then the root, which starts the schedule.
alter task REN_REFRESH_LOG_RUN resume;
alter task REN_REFRESH_EXPORT resume;
alter task REN_REFRESH_QA resume;
alter task REN_REFRESH_AI resume;
alter task REN_REFRESH_ALERTS resume;
alter task REN_REFRESH_ML resume;
alter task REN_REFRESH_EMPRESA resume;
alter task REN_REFRESH_ATIVOS resume;
alter task REN_REFRESH_GAS resume;
alter task REN_REFRESH_RNT resume;
alter task REN_REFRESH_ELEC resume;
alter task REN_REFRESH_CORE resume;
alter task REN_REFRESH resume;
