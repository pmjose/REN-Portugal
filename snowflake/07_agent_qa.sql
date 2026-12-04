-- REN_INSIGHTS.AI, part 3: the CoWork question bank, answered by the real Cortex Agent REN_INSIGHTS_AGENT.
-- Questions are written with the dates of the data being shown, so a recorded answer always matches the page beside it.
-- ROUTE is the portal page the question belongs to; CHART links a question to the chart whose «Explicar» opens it.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/07_agent_qa.sql
use database REN_INSIGHTS;
use schema AI;
use warehouse REN_WH;

create or replace table REN_AGENT_QUESTIONS as
with f as (select FACTS from REN_FACTS where SCOPE = 'hoje'),
p as (select * from REN_PERIODS),
d as (
  select REN_DIA((select DIA from p)) DIA, REN_DIA((select DIA_PRECOS from p)) DIA_PRECOS,
    REN_DIA(dateadd(day, 1, (select DIA from p))) D1, REN_DIA(dateadd(day, 7, (select DIA from p))) D7,
    get(['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'], month((select MES from p)) - 1)::string MES,
    year((select MES from p)) ANO, year((select MES from p)) - 1 ANO1
)
select ROUTE, ORD, CHART, QUESTION from (
  select 'inicio' ROUTE, 1 ORD, null::string CHART, 'Resume o estado do sistema elétrico e do gás a ' || DIA || ' em quatro números.' QUESTION from d
  union all select 'inicio', 2, null, 'Qual é o erro de previsão dos modelos Snowflake ML em uso e com quantos dias foram treinados?' from d
  union all select 'cockpit/hoje', 1, 'mix', 'Qual foi a quota renovável no abastecimento a ' || DIA || ' e que fontes a asseguraram?' from d
  union all select 'cockpit/hoje', 2, 'precos', 'Como compara o preço médio do mercado diário para ' || DIA_PRECOS || ' com a média dos 30 dias anteriores?' from d
  union all select 'cockpit/hoje', 3, 'previsao', 'Qual é o consumo de eletricidade previsto entre ' || D1 || ' e ' || D7 || ' e em que dia é o pico?' from d
  union all select 'cockpit/hoje', 4, 'gas', 'Quantos dias de cobertura tinha o GNL em Sines a ' || DIA || ' e quanto foi descarregado de navios nos 7 dias anteriores?' from d
  union all select 'cockpit/mes', 1, 'mix-mes', 'Qual foi a quota renovável no abastecimento em ' || MES || ' de ' || ANO || ' e como compara com ' || MES || ' de ' || ANO1 || '?' from d
  union all select 'cockpit/mes', 2, null, 'Que fonte renovável mais cresceu em ' || MES || ' de ' || ANO || ' face a ' || MES || ' de ' || ANO1 || '?' from d
  union all select 'cockpit/mes', 3, 'precos-mes', 'Qual foi o preço médio do mercado diário em ' || MES || ' de ' || ANO || ' e em que percentagem do tempo houve separação de mercado com Espanha?' from d
  union all select 'cockpit/mes', 4, 'gas-mes', 'Quanto variou o consumo de gás para produção de eletricidade em ' || MES || ' de ' || ANO || ' face ao mesmo mês do ano anterior?' from d
  union all select 'cockpit/ano', 1, 'projecao', ANO || ' vai ser o ano de maior consumo de eletricidade de sempre?' from d
  union all select 'cockpit/ano', 2, 'potencia', 'Quanta potência solar foi instalada entre ' || MES || ' de ' || ANO1 || ' e ' || MES || ' de ' || ANO || '?' from d
  union all select 'cockpit/ano', 3, 'renovavel-ano', 'Quais foram os meses de ' || ANO || ' com maior quota renovável no abastecimento?' from d
  union all select 'cockpit/ano', 4, null, 'Qual foi o peso do saldo importador no abastecimento de janeiro a ' || MES || ' de ' || ANO || '?' from d
  union all select 'alertas/abertos', 1, null, 'Que alertas estão em aberto e qual é o mais grave?' from d
  union all select 'alertas/abertos', 2, null, 'Porque é que o Agente de Mercado tem um alerta de preço elevado em aberto?' from d
  union all select 'alertas/abertos', 3, null, 'Quanto produziu a eólica por dia no episódio de eólica fraca em aberto e quanto pesou o saldo importador?' from d
  union all select 'alertas/historico', 1, null, 'Quantos alertas foram encerrados nos últimos 90 dias, por agente?' from d
  union all select 'alertas/historico', 2, null, 'Como foram encerrados os alertas de cobertura de GNL em Sines?' from d
  union all select 'alertas/historico', 3, null, 'Qual foi o episódio de preço elevado mais longo dos últimos 90 dias?' from d
);

-- DATA_AGENT_RUN takes constant arguments, so each question runs as its own statement.
create table if not exists REN_AGENT_QA (ROUTE string, ORD int, CHART string, QUESTION string, RESPONSE string, STARTED_AT timestamp_ltz, ANSWERED_AT timestamp_ltz);

create or replace procedure REN_ANSWER_BANK()
returns string
language sql
as
$$
declare
  c cursor for select ROUTE, ORD, CHART, QUESTION from REN_AGENT_QUESTIONS order by ROUTE, ORD;
  r string; o int; ch string; q string; body string; t0 timestamp_ltz; n int default 0;
begin
  truncate table REN_AGENT_QA;
  for x in c do
    r := x.ROUTE; o := x.ORD; ch := x.CHART; q := x.QUESTION;
    body := to_varchar(object_construct('messages', array_construct(object_construct('role', 'user', 'content', array_construct(object_construct('type', 'text', 'text', :q)))), 'stream', false));
    t0 := current_timestamp();
    execute immediate 'insert into REN_AGENT_QA select ?, ?, ?, ?, SNOWFLAKE.CORTEX.DATA_AGENT_RUN(''REN_INSIGHTS.AI.REN_INSIGHTS_AGENT'', ?), ?, current_timestamp()'
      using (r, o, ch, q, body, t0);
    n := n + 1;
  end for;
  return n || ' questions answered';
end;
$$;

call REN_ANSWER_BANK();

select ROUTE, ORD, try_parse_json(RESPONSE):status::string STATUS, datediff(second, STARTED_AT, ANSWERED_AT) SECS, left(QUESTION, 80) Q
from REN_AGENT_QA order by ROUTE, ORD;
