-- REN_INSIGHTS.AI, part 1: agents and alerts. Rules run day by day over REN's real data and the Snowflake ML outputs.
-- Consecutive days that meet a rule form one episode: open if it reaches the latest published day, otherwise closed on
-- the first day the condition stopped holding, with what the data showed that day as the verification.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/05_alerts.sql
use database REN_INSIGHTS;
use schema AI;
use warehouse REN_WH;

-- Portuguese number and date formats for the texts the agents write (decimal comma, thousands grouped with a space).
create or replace function REN_FMT(X float, D int) returns string as
$$
  iff(X is null, null, replace(replace(
    to_varchar(round(X, D), 'FM999,999,990' || iff(D > 0, '.' || repeat('0', D), '')),
    ',', ' '), '.', ','))
$$;

create or replace function REN_DIA(D date) returns string as
$$ day(D) || ' de ' || get(['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'], month(D) - 1)::string $$;

create or replace function REN_MES_TEXTO(D date) returns string as
$$ get(['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'], month(D) - 1)::string || ' de ' || year(D) $$;

create or replace function REN_DIA_SEMANA(D date) returns string as
$$ get(['segunda-feira','terça-feira','quarta-feira','quinta-feira','sexta-feira','sábado','domingo'], dayofweekiso(D) - 1)::string $$;

-- ---------- The agents ----------
create or replace table REN_AGENTS as
select column1 AGENT_ID, column2 NAME, column3 DOMAIN, column4 AUTONOMY, column5 GUARDRAIL, column6 SYSTEM, parse_json(column7) CHECKS, parse_json(column8) SOURCES
from values
  ('EQUILIBRIO', 'Agente de Equilíbrio do Sistema', 'Eletricidade', 'aconselhamento',
   'Não emite ordens de despacho nem altera programas: a decisão operacional é do Centro de Despacho, que responde por ela.',
   'Plano de operação D+1',
   '["Eólica abaixo de metade do normal durante cinco dias ou mais", "Peso do saldo importador no abastecimento", "Anomalias de consumo (Snowflake ML)", "Ponta prevista acima do percentil 95 do último ano (Snowflake ML)"]',
   '["CORE.REN_ELEC_DAILY", "ML.REN_DEMAND_ANOMALIES", "ML.REN_PEAK_FC"]'),
  ('MERCADO', 'Agente de Mercado', 'Mercado', 'aprovação',
   'Não comunica para fora da REN: uma comunicação pública ou a agentes de mercado exige sempre aprovação humana.',
   'Notas internas de mercado',
   '["Preço do mercado diário acima do percentil 95 do último ano", "Separação de mercado com Espanha"]',
   '["CORE.REN_PRICE_DAILY", "CORE.REN_PRICE_SPLIT_DAILY"]'),
  ('GAS_GNL', 'Agente de Gás e GNL', 'Gás', 'aprovação',
   'Não altera nomeações nem a programação de navios: são compromissos dos agentes de mercado com o terminal.',
   'Programação do terminal de Sines',
   '["Dias de cobertura do GNL em Sines", "Existências do armazenamento do Carriço"]',
   '["CORE.REN_GAS_DAILY"]'),
  ('PREVISAO', 'Agente de Previsão', 'Modelos', 'automático',
   'Publica previsões sozinho enquanto o erro e a calibração ficarem dentro dos limites; alterar um modelo exige aprovação.',
   'Registo de modelos (Snowflake)',
   '["Erro de validação (MAPE) de cada modelo", "Cobertura real dos intervalos de previsão"]',
   '["ML.REN_MODELS"]'),
  ('REPORTE', 'Agente de Reporte', 'Gestão', 'automático',
   'Escreve o briefing interno sozinho; nada sai da REN sem aprovação da Comunicação.',
   'Briefing diário da Comissão Executiva',
   '["Briefing de hoje, do mês e do ano, a partir dos factos do dia"]',
   '["AI.REN_FACTS"]');

-- ---------- Daily signals, last 160 days (prices run one day ahead: the day-ahead market) ----------
create or replace table REN_SIGNALS as
with wn as (
  select month(DAY) M, median(EOLICA_GWH) W_P50 from CORE.REN_ELEC_DAILY where year(DAY) between 2023 and 2025 group by 1
),
spine as (
  select dateadd(day, -seq4(), (select max(DAY) from CORE.REN_PRICE_DAILY)) DAY from table(generator(rowcount => 160))
),
el as (
  select e.DAY, e.CONSUMO_GWH, e.EOLICA_GWH, e.GAS_NATURAL_GWH, e.SALDO_IMPORTADOR_PCT, e.RENOVAVEL_PCT, wn.W_P50,
    avg(e.GAS_NATURAL_GWH) over (order by e.DAY rows between 30 preceding and 1 preceding) GN_30D
  from CORE.REN_ELEC_DAILY e join wn on wn.M = month(e.DAY)
),
pr as (
  select p.DAY, p.PT_AVG, p.PT_MAX, p.PT_POINTS,
    percentile_cont(0.95) within group (order by q.PT_AVG) P95_365, max(q.PT_AVG) MAX_365
  from CORE.REN_PRICE_DAILY p join CORE.REN_PRICE_DAILY q on q.DAY between dateadd(day, -365, p.DAY) and dateadd(day, -1, p.DAY)
  where p.DAY >= dateadd(day, -170, current_date())
  group by p.DAY, p.PT_AVG, p.PT_MAX, p.PT_POINTS
),
gs as (
  select DAY, GNL_EXISTENCIAS_GWH, GNL_EXISTENCIAS_PCT, GNL_DESCARGA_NAVIOS_GWH, ARM_EXISTENCIAS_GWH, ARM_EXISTENCIAS_PCT,
    avg(coalesce(GNL_EMISSAO_RNTG_GWH, 0) + coalesce(GNL_CISTERNAS_GWH, 0) + coalesce(GNL_CARGA_NAVIOS_GWH, 0))
      over (order by DAY rows between 6 preceding and current row) GNL_SAIDA_7D
  from CORE.REN_GAS_DAILY
)
select s.DAY, el.CONSUMO_GWH, el.EOLICA_GWH, el.W_P50, el.GAS_NATURAL_GWH, round(el.GN_30D, 1) GN_30D, el.SALDO_IMPORTADOR_PCT, el.RENOVAVEL_PCT,
  pr.PT_AVG, pr.PT_MAX, pr.PT_POINTS, round(pr.P95_365, 2) P95_365, pr.MAX_365,
  sp.SPLIT_PCT, sp.SPREAD_AVG,
  gs.GNL_EXISTENCIAS_GWH, gs.GNL_EXISTENCIAS_PCT, gs.GNL_DESCARGA_NAVIOS_GWH, round(gs.GNL_SAIDA_7D, 1) GNL_SAIDA_7D,
  round(gs.GNL_EXISTENCIAS_GWH / nullif(gs.GNL_SAIDA_7D, 0), 1) GNL_DIAS_COBERTURA,
  gs.ARM_EXISTENCIAS_GWH, gs.ARM_EXISTENCIAS_PCT
from spine s
left join el using (DAY)
left join pr using (DAY)
left join CORE.REN_PRICE_SPLIT_DAILY sp using (DAY)
left join gs using (DAY);

-- ---------- Rules, day by day ----------
create or replace table REN_RULE_HITS as
select 'PRECO_ELEVADO' RULE_ID, DAY, PT_AVG > P95_365 HIT from REN_SIGNALS where PT_AVG is not null and P95_365 is not null
union all select 'EOLICA_FRACA', DAY, EOLICA_GWH <= 0.5 * W_P50 from REN_SIGNALS where EOLICA_GWH is not null
union all select 'GNL_COBERTURA', DAY, GNL_DIAS_COBERTURA < 5 from REN_SIGNALS where GNL_DIAS_COBERTURA is not null
union all select 'CARRICO_CHEIO', DAY, ARM_EXISTENCIAS_PCT >= 100 from REN_SIGNALS where ARM_EXISTENCIAS_PCT is not null
union all select 'SEPARACAO_MERCADO', DAY, SPLIT_PCT >= 25 from REN_SIGNALS where SPLIT_PCT is not null;

-- Episodes: runs of consecutive hit days. Low wind only counts from the fifth day in a row.
create or replace table REN_EPISODES as
with h as (
  select RULE_ID, DAY, HIT,
    row_number() over (partition by RULE_ID order by DAY) - row_number() over (partition by RULE_ID, HIT order by DAY) GRP
  from REN_RULE_HITS
),
isl as (select RULE_ID, GRP, min(DAY) START_DAY, max(DAY) END_DAY, count(*) DAYS from h where HIT group by RULE_ID, GRP),
lastd as (select RULE_ID, max(DAY) LAST_DAY from REN_RULE_HITS group by RULE_ID)
select i.RULE_ID, i.START_DAY, i.END_DAY, i.DAYS, l.LAST_DAY, i.END_DAY = l.LAST_DAY IS_OPEN,
  iff(i.RULE_ID = 'EOLICA_FRACA', dateadd(day, 4, i.START_DAY), i.START_DAY) OPENED_ON,
  iff(i.END_DAY = l.LAST_DAY, null, dateadd(day, 1, i.END_DAY)) CLOSED_ON
from isl i join lastd l using (RULE_ID)
where (i.RULE_ID <> 'EOLICA_FRACA' or i.DAYS >= 5)
  and i.END_DAY >= dateadd(day, -90, l.LAST_DAY);

-- ---------- Alerts: one per episode, plus ML anomalies and model calibration ----------
create or replace table REN_ALERTS as
with ep as (
  select e.*, a.SIG A, c.SIG C,
    (select object_construct('eolica_media', round(avg(EOLICA_GWH), 1), 'saldo_importador_pct_medio', round(avg(SALDO_IMPORTADOR_PCT), 1),
            'gas_natural_medio', round(avg(GAS_NATURAL_GWH), 1), 'preco_medio', round(avg(PT_AVG), 2))
       from REN_SIGNALS s where s.DAY between e.START_DAY and e.END_DAY) AGG
  from REN_EPISODES e
  join (select DAY, object_construct(*) SIG from REN_SIGNALS) a on a.DAY = e.END_DAY
  left join (select DAY, object_construct(*) SIG from REN_SIGNALS) c on c.DAY = e.CLOSED_ON
),
rules as (
  select
    RULE_ID || '-' || to_char(START_DAY, 'YYYYMMDD') ALERT_ID, RULE_ID, START_DAY, END_DAY, DAYS, OPENED_ON, CLOSED_ON, IS_OPEN,
    case RULE_ID when 'PRECO_ELEVADO' then 'MERCADO' when 'SEPARACAO_MERCADO' then 'MERCADO' when 'EOLICA_FRACA' then 'EQUILIBRIO' else 'GAS_GNL' end AGENT_ID,
    case RULE_ID
      when 'PRECO_ELEVADO' then iff(A:PT_AVG::float >= A:MAX_365::float, 'alta', 'média')
      when 'EOLICA_FRACA' then iff(DAYS >= 7 and AGG:saldo_importador_pct_medio::float >= 25, 'alta', 'média')
      when 'GNL_COBERTURA' then iff(A:GNL_DIAS_COBERTURA::float < 3.5, 'alta', 'média')
      when 'SEPARACAO_MERCADO' then 'média'
      else 'baixa' end SEVERITY,
    case RULE_ID
      when 'PRECO_ELEVADO' then 'Preço do mercado diário acima do percentil 95 do último ano'
      when 'EOLICA_FRACA' then 'Eólica abaixo de metade do normal há ' || DAYS || ' dias'
      when 'GNL_COBERTURA' then 'GNL em Sines com menos de 5 dias de cobertura'
      when 'CARRICO_CHEIO' then 'Armazenamento do Carriço no máximo (' || REN_FMT(A:ARM_EXISTENCIAS_PCT::float, 1) || '%)'
      when 'SEPARACAO_MERCADO' then 'Separação de mercado com Espanha em ' || REN_FMT(A:SPLIT_PCT::float, 1) || '% dos quartos de hora'
    end TITLE,
    case RULE_ID
      when 'PRECO_ELEVADO' then 'Para ' || REN_DIA(END_DAY) || ', o preço médio em Portugal é de ' || REN_FMT(A:PT_AVG::float, 2) || ' €/MWh, com máximo de '
        || REN_FMT(A:PT_MAX::float, 2) || ' €/MWh. O percentil 95 dos 365 dias anteriores é ' || REN_FMT(A:P95_365::float, 2) || ' €/MWh'
        || iff(DAYS > 1, ', e o preço está acima dele há ' || DAYS || ' dias seguidos.', '.')
      when 'EOLICA_FRACA' then 'Entre ' || REN_DIA(START_DAY) || ' e ' || REN_DIA(END_DAY) || ', a eólica produziu em média ' || REN_FMT(AGG:eolica_media::float, 1)
        || ' GWh por dia, contra uma mediana de ' || REN_FMT(A:W_P50::float, 1) || ' GWh neste mês (2023 a 2025). O saldo importador cobriu em média '
        || REN_FMT(AGG:saldo_importador_pct_medio::float, 1) || '% do abastecimento e o gás natural produziu ' || REN_FMT(AGG:gas_natural_medio::float, 1) || ' GWh por dia.'
      when 'GNL_COBERTURA' then 'A ' || REN_DIA(END_DAY) || ', as existências eram de ' || REN_FMT(A:GNL_EXISTENCIAS_GWH::float, 0) || ' GWh (' || REN_FMT(A:GNL_EXISTENCIAS_PCT::float, 1)
        || '%) para uma saída média de ' || REN_FMT(A:GNL_SAIDA_7D::float, 1) || ' GWh por dia nos últimos 7 dias: ' || REN_FMT(A:GNL_DIAS_COBERTURA::float, 1) || ' dias de cobertura.'
      when 'CARRICO_CHEIO' then 'As existências estão em ' || REN_FMT(A:ARM_EXISTENCIAS_GWH::float, 0) || ' GWh desde ' || REN_DIA(START_DAY)
        || ': não há margem para injetar, e a extração fica disponível para as pontas de inverno.'
      when 'SEPARACAO_MERCADO' then 'A ' || REN_DIA(END_DAY) || ', Portugal e Espanha tiveram preços diferentes em ' || REN_FMT(A:SPLIT_PCT::float, 1)
        || '% dos quartos de hora, com uma diferença média de ' || REN_FMT(A:SPREAD_AVG::float, 2) || ' €/MWh.'
    end SUMMARY,
    case RULE_ID
      when 'PRECO_ELEVADO' then 'Preparar uma nota interna sobre o preço do mercado diário e as suas causas, para a Gestão do Sistema e a Comunicação.'
      when 'EOLICA_FRACA' then 'Recomendar ao Centro de Despacho que reveja a margem de reserva e a capacidade de interligação para D+1 e D+2.'
      when 'GNL_COBERTURA' then 'Confirmar com os agentes de mercado a data do próximo navio e preparar o plano de emissão do terminal.'
      when 'CARRICO_CHEIO' then 'Informar a Gestão do Sistema de que não há margem de injeção e confirmar a capacidade de extração disponível.'
      when 'SEPARACAO_MERCADO' then 'Analisar a utilização da capacidade de interligação nos quartos de hora com separação.'
    end ACTION,
    case RULE_ID when 'PRECO_ELEVADO' then 'aprovação' when 'GNL_COBERTURA' then 'aprovação' else 'aconselhamento' end AUTONOMY,
    case RULE_ID
      when 'PRECO_ELEVADO' then 'Notas internas de mercado'
      when 'EOLICA_FRACA' then 'Plano de operação D+1'
      when 'GNL_COBERTURA' then 'Programação do terminal de Sines'
      when 'CARRICO_CHEIO' then 'Gestão do armazenamento'
      when 'SEPARACAO_MERCADO' then 'Relatório de interligações'
    end SYSTEM,
    case
      when IS_OPEN then 'Reavaliado na próxima atualização, às 07:00. ' || case RULE_ID
        when 'PRECO_ELEVADO' then 'Fecha quando o preço médio descer abaixo de ' || REN_FMT(A:P95_365::float, 2) || ' €/MWh.'
        when 'EOLICA_FRACA' then 'Fecha quando a eólica passar de ' || REN_FMT(0.5 * A:W_P50::float, 1) || ' GWh por dia.'
        when 'GNL_COBERTURA' then 'Fecha quando a cobertura voltar a 5 dias ou mais.'
        when 'CARRICO_CHEIO' then 'Fecha quando as existências descerem abaixo de 100%.'
        when 'SEPARACAO_MERCADO' then 'Fecha quando a separação descer abaixo de 25% dos quartos de hora.' end
      else 'Encerrado a ' || REN_DIA(CLOSED_ON) || ': ' || case RULE_ID
        when 'PRECO_ELEVADO' then 'o preço médio desceu para ' || REN_FMT(C:PT_AVG::float, 2) || ' €/MWh.'
        when 'EOLICA_FRACA' then 'a eólica recuperou para ' || REN_FMT(C:EOLICA_GWH::float, 1) || ' GWh.'
        when 'GNL_COBERTURA' then iff(coalesce(C:GNL_DESCARGA_NAVIOS_GWH::float, 0) > 0,
            'um navio descarregou ' || REN_FMT(C:GNL_DESCARGA_NAVIOS_GWH::float, 0) || ' GWh e a cobertura subiu para ' || REN_FMT(C:GNL_DIAS_COBERTURA::float, 1) || ' dias.',
            'a cobertura subiu para ' || REN_FMT(C:GNL_DIAS_COBERTURA::float, 1) || ' dias.')
        when 'CARRICO_CHEIO' then 'as existências desceram para ' || REN_FMT(C:ARM_EXISTENCIAS_PCT::float, 1) || '%.'
        when 'SEPARACAO_MERCADO' then 'a separação desceu para ' || REN_FMT(C:SPLIT_PCT::float, 1) || '% dos quartos de hora.' end
    end VERIFY,
    object_construct('dia', END_DAY, 'inicio', START_DAY, 'dias', DAYS, 'sinal', A, 'episodio', AGG, 'fecho', C) EVIDENCE,
    case RULE_ID
      when 'PRECO_ELEVADO' then array_construct('CORE.REN_PRICE_DAILY', 'CORE.REN_PRICE_QH')
      when 'SEPARACAO_MERCADO' then array_construct('CORE.REN_PRICE_SPLIT_DAILY', 'CORE.REN_PRICE_QH')
      when 'EOLICA_FRACA' then array_construct('CORE.REN_ELEC_DAILY')
      else array_construct('CORE.REN_GAS_DAILY') end SOURCES
  from ep
),
anom as (
  select 'ANOMALIA_CONSUMO-' || to_char(a.DAY, 'YYYYMMDD') ALERT_ID, 'ANOMALIA_CONSUMO' RULE_ID, a.DAY START_DAY, a.DAY END_DAY, 1 DAYS, a.DAY OPENED_ON,
    iff(c.IS_HOLIDAY, a.DAY, null) CLOSED_ON, not c.IS_HOLIDAY IS_OPEN, 'EQUILIBRIO' AGENT_ID, iff(c.IS_HOLIDAY, 'baixa', 'média') SEVERITY,
    'Consumo de ' || REN_DIA(a.DAY) || ' fora do intervalo esperado' TITLE,
    'O consumo foi de ' || REN_FMT(a.ACTUAL, 0) || ' GWh, contra ' || REN_FMT(a.EXPECTED, 1) || ' GWh esperados pelo modelo (intervalo de 99%: '
      || REN_FMT(a.LOWER_BOUND, 1) || ' a ' || REN_FMT(a.UPPER_BOUND, 1) || ' GWh).' SUMMARY,
    'Confirmar a causa com o Centro de Despacho e, se for um efeito de calendário, acrescentá-lo às variáveis do modelo.' ACTION,
    'aconselhamento' AUTONOMY, 'Plano de operação D+1' SYSTEM,
    iff(c.IS_HOLIDAY, 'Encerrado pelo agente: o calendário explica o desvio (' || c.HOLIDAY || ', ' || REN_DIA_SEMANA(a.DAY) || ').',
      'Reavaliado na próxima atualização, às 07:00, com o calendário e a temperatura do dia.') VERIFY,
    object_construct('dia', a.DAY, 'consumo', a.ACTUAL, 'esperado', a.EXPECTED, 'limite_inferior', a.LOWER_BOUND, 'limite_superior', a.UPPER_BOUND,
      'percentil', a.PERCENTILE, 'feriado', c.HOLIDAY) EVIDENCE,
    array_construct('ML.REN_DEMAND_ANOMALIES', 'CORE.REN_CALENDAR') SOURCES
  from ML.REN_DEMAND_ANOMALIES a join CORE.REN_CALENDAR c on c.DAY = a.DAY
  where a.IS_ANOMALY
),
peak as (
  -- The highest forecast peak of the next 14 days against the 95th percentile of the daily peaks of the last 365 days.
  with ref as (
    select percentile_cont(0.95) within group (order by PEAK_MW) P95, max(PEAK_MW) MAX_MW, max_by(DAY, PEAK_MW) MAX_DAY
    from CORE.REN_ELEC_PEAK_DAILY where DAY > dateadd(day, -365, (select max(DAY) from CORE.REN_ELEC_PEAK_DAILY))
  ), top as (
    select max_by(DAY, FORECAST) DAY, max(FORECAST) FORECAST, max_by(UPPER_BOUND, FORECAST) UPPER_BOUND, count_if(FORECAST >= (select P95 from ref)) DAYS_OVER,
      min(SCORED_AT)::date SCORED_ON
    from ML.REN_PEAK_FC
  )
  select 'PONTA_PREVISTA-' || to_char(t.DAY, 'YYYYMMDD') ALERT_ID, 'PONTA_PREVISTA' RULE_ID, t.DAY START_DAY, t.DAY END_DAY, t.DAYS_OVER DAYS, t.SCORED_ON OPENED_ON,
    null::date CLOSED_ON, true IS_OPEN, 'EQUILIBRIO' AGENT_ID, iff(t.FORECAST >= r.MAX_MW, 'alta', 'média') SEVERITY,
    'Ponta de consumo prevista de ' || REN_FMT(t.FORECAST, 0) || ' MW para ' || REN_DIA(t.DAY) TITLE,
    'A previsão Snowflake ML para ' || REN_DIA(t.DAY) || ' é de ' || REN_FMT(t.FORECAST, 0) || ' MW (até ' || REN_FMT(t.UPPER_BOUND, 0)
      || ' MW no intervalo de 80%), acima do percentil 95 das pontas dos últimos 365 dias, ' || REN_FMT(r.P95, 0) || ' MW. A ponta do último ano foi de '
      || REN_FMT(r.MAX_MW, 0) || ' MW, a ' || REN_DIA(r.MAX_DAY) || '.' SUMMARY,
    'Recomendar ao Centro de Despacho que confirme a reserva de regulação e a disponibilidade das centrais para a ponta prevista.' ACTION,
    'aconselhamento' AUTONOMY, 'Plano de operação D+1' SYSTEM,
    'Reavaliado na próxima atualização, às 07:00, com a nova previsão. Fecha quando nenhuma ponta prevista passar de ' || REN_FMT(r.P95, 0) || ' MW.' VERIFY,
    object_construct('dia', t.DAY, 'ponta_prevista_mw', t.FORECAST, 'limite_superior_mw', t.UPPER_BOUND, 'percentil_95_mw', round(r.P95), 'dias_acima', t.DAYS_OVER,
      'ponta_ultimo_ano_mw', r.MAX_MW, 'dia_ponta_ultimo_ano', r.MAX_DAY) EVIDENCE,
    array_construct('ML.REN_PEAK_FC', 'CORE.REN_ELEC_PEAK_DAILY') SOURCES
  from top t cross join ref r
  where t.FORECAST >= r.P95
),
calib as (
  select 'CALIBRACAO_MODELO-' || MODEL ALERT_ID, 'CALIBRACAO_MODELO' RULE_ID, TRAINED_AT::date START_DAY, TRAINED_AT::date END_DAY, 1 DAYS, TRAINED_AT::date OPENED_ON,
    null::date CLOSED_ON, true IS_OPEN, 'PREVISAO' AGENT_ID, 'média' SEVERITY,
    'Intervalo do modelo ' || iff(MODEL = 'REN_GAS_FORECAST', 'de consumo de gás', 'de consumo de eletricidade') || ' mais estreito do que devia' TITLE,
    'No backtest em 4 janelas, o intervalo de 80% conteve ' || REN_FMT(COVERAGE_PCT, 1) || '% dos valores reais (erro médio de ' || REN_FMT(MAPE_PCT, 1)
      || '%). As previsões continuam publicadas, mas a incerteza está subestimada.' SUMMARY,
    'Recalibrar o intervalo de previsão e rever as variáveis do segmento convencional antes de o modelo voltar a ser aprovado.' ACTION,
    'aprovação' AUTONOMY, 'Registo de modelos (Snowflake)' SYSTEM,
    'Reavaliado no próximo treino, às 07:00. Fecha quando a cobertura do intervalo de 80% voltar a 75% ou mais.' VERIFY,
    object_construct('modelo', MODEL, 'cobertura_pct', COVERAGE_PCT, 'mape_pct', MAPE_PCT, 'dias_treino', TRAIN_DAYS) EVIDENCE,
    array_construct('ML.REN_MODELS', 'ML.REN_GAS_METRICS') SOURCES
  from ML.REN_MODELS where COVERAGE_PCT < 75
)
select *, current_timestamp() EVALUATED_AT from rules
union all select *, current_timestamp() from anom
union all select *, current_timestamp() from peak
union all select *, current_timestamp() from calib;

-- ---------- The agent's reasoning trace for each alert: observe, reason, decide, act, verify ----------
create or replace table REN_ALERT_TRACE as
select ALERT_ID, array_construct(
  object_construct('fase', 'Observar', 'texto', 'Lê ' || array_to_string(SOURCES, ' e ') || ' até ' || REN_DIA(END_DAY) || '.',
    'ferramenta', 'sql.select(' || SOURCES[0]::string || ', dia = ''' || END_DAY || ''')'),
  object_construct('fase', 'Raciocinar', 'texto', case RULE_ID
      when 'PRECO_ELEVADO' then 'Compara o preço médio com a distribuição dos 365 dias anteriores.'
      when 'EOLICA_FRACA' then 'Compara a eólica de cada dia com a mediana do mesmo mês em 2023 a 2025 e conta os dias seguidos abaixo de metade.'
      when 'GNL_COBERTURA' then 'Divide as existências do terminal pela saída média dos últimos 7 dias.'
      when 'CARRICO_CHEIO' then 'Verifica as existências do armazenamento face à capacidade.'
      when 'SEPARACAO_MERCADO' then 'Compara, quarto de hora a quarto de hora, os preços de Portugal e de Espanha.'
      when 'ANOMALIA_CONSUMO' then 'O modelo de anomalias compara o consumo com o esperado para a temperatura e o calendário; o agente cruza com os feriados.'
      when 'CALIBRACAO_MODELO' then 'Lê as métricas do backtest do modelo e compara a cobertura do intervalo com o valor nominal.'
      when 'PONTA_PREVISTA' then 'Compara a maior ponta prevista para os próximos 14 dias com o percentil 95 das pontas diárias dos últimos 365 dias.' end,
    'ferramenta', case RULE_ID
      when 'PRECO_ELEVADO' then 'percentile_cont(0.95) sobre CORE.REN_PRICE_DAILY, 365 dias'
      when 'EOLICA_FRACA' then 'median(EOLICA_GWH) por mês, 2023 a 2025'
      when 'GNL_COBERTURA' then 'GNL_EXISTENCIAS_GWH / média 7 dias da saída'
      when 'CARRICO_CHEIO' then 'ARM_EXISTENCIAS_PCT >= 100'
      when 'SEPARACAO_MERCADO' then 'count_if(PT <> ES) / quartos de hora'
      when 'ANOMALIA_CONSUMO' then 'ML.REN_DEMAND_ANOMALY!DETECT_ANOMALIES(intervalo de 99%)'
      when 'CALIBRACAO_MODELO' then 'ML.REN_GAS_FORECAST!SHOW_EVALUATION_METRICS()'
      when 'PONTA_PREVISTA' then 'ML.REN_PEAK_FORECAST!FORECAST(D+1 a D+14) vs percentile_cont(0.95)' end),
  object_construct('fase', 'Decidir', 'texto', 'Regra ' || RULE_ID || ' verificada · severidade ' || SEVERITY || ' · autonomia: ' || AUTONOMY || '.',
    'ferramenta', 'regras.avaliar(''' || RULE_ID || ''')'),
  object_construct('fase', 'Agir', 'texto', case AUTONOMY
      when 'aprovação' then 'Prepara a ação e deixa-a à espera de aprovação: ' || lower(substr(ACTION, 1, 1)) || substr(ACTION, 2)
      else 'Envia a recomendação, sem executar nada: ' || lower(substr(ACTION, 1, 1)) || substr(ACTION, 2) end,
    'ferramenta', 'acoes.propor(destino = ''' || SYSTEM || ''')'),
  object_construct('fase', 'Verificar', 'texto', VERIFY, 'ferramenta', 'agenda.reavaliar(''07:00'')')
) TRACE
from REN_ALERTS;

select AGENT_ID, RULE_ID, IS_OPEN, SEVERITY, OPENED_ON, CLOSED_ON, TITLE from REN_ALERTS order by IS_OPEN desc, OPENED_ON desc;
