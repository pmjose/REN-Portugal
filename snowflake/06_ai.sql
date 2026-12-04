-- REN_INSIGHTS.AI, part 2: the facts behind each Cockpit view, the Cortex AI briefs written from them, a "why it matters"
-- for each open alert, the semantic view and the Cortex Agent REN_INSIGHTS_AGENT (usable live in Snowflake CoWork).
-- Every figure the model sees is in REN_FACTS, with the table it came from; the briefs may use no other number.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/06_ai.sql
use database REN_INSIGHTS;
use schema AI;
use warehouse REN_WH;

-- ---------- The days and the month the views describe ----------
create or replace table REN_PERIODS as
with d as (select max(DAY) D from CORE.REN_ELEC_DAILY where CONSUMO_GWH is not null)
select D DIA,
  coalesce((select min(DAY) from CORE.REN_PRICE_DAILY where DAY = dateadd(day, 1, D) and PT_POINTS >= 90), D) DIA_PRECOS,
  (select max(MONTH) from CORE.REN_ELEC_MONTHLY where MONTH < date_trunc(month, D) or last_day(MONTH) <= D) MES,
  year(D) ANO
from d;

-- ---------- Facts: Hoje ----------
create or replace table REN_FACTS as
with p as (select * from REN_PERIODS),
e as (select * from CORE.REN_ELEC_DAILY where DAY = (select DIA from p)),
e1 as (select * from CORE.REN_ELEC_DAILY where DAY = dateadd(day, -364, (select DIA from p))),
wn as (select median(EOLICA_GWH) W from CORE.REN_ELEC_DAILY where year(DAY) between 2023 and 2025 and month(DAY) = month((select DIA from p))),
pr as (select * from CORE.REN_PRICE_DAILY where DAY = (select DIA_PRECOS from p)),
pr30 as (select avg(PT_AVG) A from CORE.REN_PRICE_DAILY where DAY between dateadd(day, -30, (select DIA_PRECOS from p)) and dateadd(day, -1, (select DIA_PRECOS from p))),
sig as (select * from REN_SIGNALS where DAY = (select DIA_PRECOS from p)),
sigd as (select * from REN_SIGNALS where DAY = (select DIA from p)),
sp as (select * from CORE.REN_PRICE_SPLIT_DAILY where DAY = (select DIA_PRECOS from p)),
g as (select * from CORE.REN_GAS_DAILY where DAY = (select DIA from p)),
g1 as (select * from CORE.REN_GAS_DAILY where DAY = dateadd(day, -364, (select DIA from p))),
ship as (
  -- The last unloading: consecutive days with LNG received from ships, up to the latest day.
  with u as (select DAY, GNL_DESCARGA_NAVIOS_GWH G, DAY - row_number() over (order by DAY) GRP from CORE.REN_GAS_DAILY where GNL_DESCARGA_NAVIOS_GWH > 0 and DAY <= (select DIA from p))
  select min(DAY) INICIO, sum(G) GWH from u group by GRP order by INICIO desc limit 1
),
t as (select TMEAN from CORE.REN_WEATHER_DAILY where DAY = (select DIA from p)),
fc as (select * from ML.REN_DEMAND_FC where DAY = (select DIA_PRECOS from p)),
pk as (select DAY, FORECAST from ML.REN_DEMAND_FC where DAY between (select DIA_PRECOS from p) and dateadd(day, 13, (select DIA_PRECOS from p)) order by FORECAST desc limit 1),
al as (select count_if(IS_OPEN) N, count_if(IS_OPEN and SEVERITY = 'alta') NA from REN_ALERTS)
select 'hoje' SCOPE, object_construct(
  'dia', (select DIA from p), 'dia_texto', REN_DIA_SEMANA((select DIA from p)) || ', ' || REN_DIA((select DIA from p)),
  'dia_precos', (select DIA_PRECOS from p), 'dia_precos_texto', REN_DIA_SEMANA((select DIA_PRECOS from p)) || ', ' || REN_DIA((select DIA_PRECOS from p)),
  'consumo_gwh', (select CONSUMO_GWH from e),
  'consumo_mesmo_dia_2025_gwh', (select CONSUMO_GWH from e1),
  'consumo_var_pct', round(100 * ((select CONSUMO_GWH from e) / nullif((select CONSUMO_GWH from e1), 0) - 1), 1),
  'consumo_corrigido_gwh', (select CONSUMO_CORRIGIDO_GWH from e),
  'abastecimento_gwh', (select ABASTECIMENTO_GWH from e),
  'renovavel_pct_abastecimento', (select RENOVAVEL_PCT from e), 'nao_renovavel_pct_abastecimento', (select NAO_RENOVAVEL_PCT from e), 'saldo_importador_pct_abastecimento', (select SALDO_IMPORTADOR_PCT from e),
  'saldo_importador_gwh', (select SALDO_IMPORTADOR_GWH from e),
  'hidrica_gwh', (select HIDRICA_GWH from e), 'eolica_gwh', (select EOLICA_GWH from e), 'solar_gwh', (select SOLAR_GWH from e),
  'biomassa_gwh', (select BIOMASSA_GWH from e), 'gas_natural_gwh', (select GAS_NATURAL_GWH from e),
  'eolica_mediana_mes_gwh', round((select W from wn), 1),
  'temperatura_c', round((select TMEAN from t), 1),
  'preco_medio_eur_mwh', (select PT_AVG from pr), 'preco_maximo_eur_mwh', (select PT_MAX from pr), 'preco_minimo_eur_mwh', (select PT_MIN from pr),
  'preco_espanha_eur_mwh', (select ES_AVG from pr),
  'preco_media_30d_eur_mwh', round((select A from pr30), 2),
  'preco_vs_media_30d_pct', round(100 * ((select PT_AVG from pr) / nullif((select A from pr30), 0) - 1), 1),
  'preco_p95_365d_eur_mwh', (select P95_365 from sig),
  'separacao_mercado_pct', (select SPLIT_PCT from sp),
  'gas_consumo_gwh', (select CONSUMO_GWH from g), 'gas_mercado_eletrico_gwh', (select MERCADO_ELETRICO_GWH from g),
  'gas_convencional_gwh', (select MERCADO_CONVENCIONAL_GWH from g),
  'gas_consumo_mesmo_dia_2025_gwh', (select CONSUMO_GWH from g1),
  'gas_mercado_eletrico_mesmo_dia_2025_gwh', (select MERCADO_ELETRICO_GWH from g1),
  'gas_consumo_var_pct', round(100 * ((select CONSUMO_GWH from g) / nullif((select CONSUMO_GWH from g1), 0) - 1), 1),
  'gas_exportacao_espanha_gwh', (select RNTG_SAIDA_INTERLIGACOES_GWH from g),
  'gnl_existencias_gwh', (select GNL_EXISTENCIAS_GWH from g), 'gnl_existencias_pct', (select GNL_EXISTENCIAS_PCT from g),
  'gnl_dias_cobertura', (select GNL_DIAS_COBERTURA from sigd),
  'gnl_ultima_descarga_inicio_texto', REN_DIA((select INICIO from ship)), 'gnl_ultima_descarga_gwh', (select GWH from ship),
  'carrico_existencias_gwh', (select ARM_EXISTENCIAS_GWH from g), 'carrico_pct', (select ARM_EXISTENCIAS_PCT from g),
  'previsao_consumo_gwh', (select FORECAST from fc), 'previsao_consumo_min_gwh', (select LOWER_BOUND from fc), 'previsao_consumo_max_gwh', (select UPPER_BOUND from fc),
  'pico_previsto_14d_gwh', (select FORECAST from pk), 'pico_previsto_14d_dia_texto', REN_DIA_SEMANA((select DAY from pk)) || ', ' || REN_DIA((select DAY from pk)),
  'alertas_abertos', (select N from al), 'alertas_abertos_alta', (select NA from al)
) FACTS,
array_construct('CORE.REN_ELEC_DAILY', 'CORE.REN_PRICE_DAILY', 'CORE.REN_PRICE_SPLIT_DAILY', 'CORE.REN_GAS_DAILY', 'CORE.REN_WEATHER_DAILY', 'ML.REN_DEMAND_FC', 'AI.REN_ALERTS') SOURCES;

-- ---------- Facts: Mês (the last complete month against the same month a year before) ----------
insert into REN_FACTS
with p as (select * from REN_PERIODS),
m as (select * from CORE.REN_ELEC_MONTHLY where MONTH = (select MES from p)),
m1 as (select * from CORE.REN_ELEC_MONTHLY where MONTH = dateadd(year, -1, (select MES from p))),
c as (select * from CORE.REN_ELEC_CONSUMO_MENSAL where MONTH = (select MES from p)),
pm as (select * from CORE.REN_PRICE_MONTHLY where MONTH = (select MES from p)),
pm1 as (select * from CORE.REN_PRICE_MONTHLY where MONTH = dateadd(year, -1, (select MES from p))),
gm as (select * from CORE.REN_GAS_MENSAL where MONTH = (select MES from p)),
src as (
  select 'Hídrica' FONTE, (select HIDRICA_GWH from m) A, (select HIDRICA_GWH from m1) B
  union all select 'Eólica', (select EOLICA_GWH from m), (select EOLICA_GWH from m1)
  union all select 'Solar', (select SOLAR_GWH from m), (select SOLAR_GWH from m1)
  union all select 'Biomassa', (select BIOMASSA_GWH from m), (select BIOMASSA_GWH from m1)
),
best as (select FONTE, round(100 * (A / nullif(B, 0) - 1), 1) V from src order by V desc limit 1),
orig as (select ORIGEM, PCT from CORE.REN_GAS_ORIGEM_MENSAL where MONTH = (select MES from p) and PCT > 0 order by PCT desc limit 1)
select 'mes', object_construct(
  'mes', (select MES from p),
  'mes_texto', get(['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'], month((select MES from p)) - 1)::string || ' de ' || year((select MES from p)),
  'mes_ano_anterior_texto', get(['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'], month((select MES from p)) - 1)::string || ' de ' || (year((select MES from p)) - 1),
  'consumo_gwh', (select CONSUMO_GWH from m), 'consumo_mesmo_mes_ano_anterior_gwh', (select CONSUMO_GWH from m1),
  'consumo_var_pct', (select VAR_MES_PCT from c), 'consumo_var_corrigida_pct', (select VAR_MES_CTWD_PCT from c),
  'renovavel_pct_abastecimento', (select RENOVAVEL_PCT from m), 'nao_renovavel_pct_abastecimento', (select NAO_RENOVAVEL_PCT from m), 'saldo_importador_pct_abastecimento', (select SALDO_IMPORTADOR_PCT from m),
  'renovavel_pct_abastecimento_ano_anterior', (select RENOVAVEL_PCT from m1),
  'hidrica_gwh', (select HIDRICA_GWH from m), 'eolica_gwh', (select EOLICA_GWH from m), 'solar_gwh', (select SOLAR_GWH from m),
  'biomassa_gwh', (select BIOMASSA_GWH from m), 'gas_natural_gwh', (select GAS_NATURAL_GWH from m),
  'importacao_gwh', (select IMPORTACAO_GWH from m), 'exportacao_gwh', (select EXPORTACAO_GWH from m), 'saldo_importador_gwh', (select SALDO_IMPORTADOR_GWH from m),
  'fonte_maior_crescimento', (select FONTE from best), 'fonte_maior_crescimento_var_pct', (select V from best),
  'preco_medio_eur_mwh', (select PT_AVG from pm), 'preco_espanha_eur_mwh', (select ES_AVG from pm),
  'preco_fora_vazio_eur_mwh', (select PT_FORA_VAZIO from pm), 'preco_vazio_eur_mwh', (select PT_VAZIO from pm),
  'preco_medio_ano_anterior_eur_mwh', (select PT_AVG from pm1),
  'separacao_mercado_pct', (select SPLIT_PCT from pm),
  'capacidade_importacao_mw', (select CAP_IMPORT_MW from pm), 'capacidade_exportacao_mw', (select CAP_EXPORT_MW from pm),
  'consumo_gas_gwh', (select CONSUMO_GWH from gm), 'consumo_gas_var_pct', (select VAR_MES_PCT from gm),
  'consumo_gas_para_eletricidade_var_pct', (select VAR_MES_ELETRICO_PCT from gm), 'consumo_gas_convencional_var_pct', (select VAR_MES_CONVENCIONAL_PCT from gm),
  'gas_origem_principal', (select ORIGEM from orig), 'gas_origem_principal_pct', (select PCT from orig)
),
array_construct('CORE.REN_ELEC_MONTHLY', 'CORE.REN_ELEC_CONSUMO_MENSAL', 'CORE.REN_PRICE_MONTHLY', 'CORE.REN_GAS_MENSAL', 'CORE.REN_GAS_ORIGEM_MENSAL');

-- ---------- Facts: Ano (January to the last complete month, and the projection to 31 December) ----------
insert into REN_FACTS
with p as (select * from REN_PERIODS),
y as (
  select sum(CONSUMO_GWH) C, sum(RENOVAVEL_GWH) R, sum(NAO_RENOVAVEL_GWH) N, sum(greatest(SALDO_IMPORTADOR_GWH, 0)) S,
    sum(EOLICA_GWH) EO, sum(HIDRICA_GWH) HI, sum(SOLAR_GWH) SO, sum(BIOMASSA_GWH) BI, sum(GAS_NATURAL_GWH) GN
  from CORE.REN_ELEC_MONTHLY where year(MONTH) = (select ANO from p) and MONTH <= (select MES from p)
),
c as (select * from CORE.REN_ELEC_CONSUMO_MENSAL where MONTH = (select MES from p)),
gm as (select * from CORE.REN_GAS_MENSAL where MONTH = (select MES from p)),
-- Ties are real (January and February 2026 both reached 80,3%), so the best month is a list of names, not one date.
best as (
  select listagg(get(['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'], month(MONTH) - 1)::string, ' e ')
      within group (order by MONTH) MESES, max(RENOVAVEL_PCT) PCT, count(*) N
  from CORE.REN_ELEC_MONTHLY
  where year(MONTH) = (select ANO from p) and MONTH <= (select MES from p)
    and RENOVAVEL_PCT = (select max(RENOVAVEL_PCT) from CORE.REN_ELEC_MONTHLY where year(MONTH) = (select ANO from p) and MONTH <= (select MES from p))
),
cap as (select TECH, MW from CORE.REN_CAPACITY_MONTHLY where MONTH = (select MES from p)),
cap1 as (select TECH, MW from CORE.REN_CAPACITY_MONTHLY where MONTH = dateadd(year, -1, (select MES from p))),
pj as (select * from ML.REN_PROJECTION_2026),
rec as (select year(MONTH) Y, sum(CONSUMO_GWH) G from CORE.REN_ELEC_MONTHLY where year(MONTH) < (select ANO from p) group by 1 having count(*) = 12 order by G desc limit 1)
select 'ano', object_construct(
  'ano', (select ANO from p), 'ate_mes_texto', get(['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'], month((select MES from p)) - 1)::string,
  'consumo_gwh', (select C from y), 'consumo_var_pct', (select VAR_ANO_PCT from c), 'consumo_var_corrigida_pct', (select VAR_ANO_CTWD_PCT from c),
  'renovavel_pct_abastecimento', round(100 * (select R / (R + N + S) from y), 1),
  'eolica_pct_abastecimento', round(100 * (select EO / (R + N + S) from y), 1), 'hidrica_pct_abastecimento', round(100 * (select HI / (R + N + S) from y), 1),
  'solar_pct_abastecimento', round(100 * (select SO / (R + N + S) from y), 1), 'biomassa_pct_abastecimento', round(100 * (select BI / (R + N + S) from y), 1),
  'producao_gas_natural_pct_abastecimento', round(100 * (select GN / (R + N + S) from y), 1), 'saldo_importador_pct_abastecimento', round(100 * (select S / (R + N + S) from y), 1),
  'meses_maior_renovavel', (select MESES from best), 'meses_maior_renovavel_n', (select N from best), 'maior_renovavel_mensal_pct_abastecimento', (select PCT from best),
  'projecao_gwh', round((select TOTAL_2026_GWH from pj)), 'projecao_min_gwh', round((select TOTAL_2026_LOW_GWH from pj)), 'projecao_max_gwh', round((select TOTAL_2026_HIGH_GWH from pj)),
  'projecao_var_pct', (select VAR_PCT from pj),
  'maximo_anterior_ano', (select Y from rec), 'maximo_anterior_gwh', (select G from rec),
  'projecao_supera_maximo', (select TOTAL_2026_LOW_GWH from pj) > (select G from rec),
  'potencia_total_mw', (select MW from cap where TECH = 'PRODUCAO_TOTAL'),
  'potencia_solar_mw', (select MW from cap where TECH = 'SOLAR'), 'potencia_solar_ano_anterior_mw', (select MW from cap1 where TECH = 'SOLAR'),
  'potencia_solar_aumento_mw', (select MW from cap where TECH = 'SOLAR') - (select MW from cap1 where TECH = 'SOLAR'),
  'potencia_eolica_mw', (select MW from cap where TECH = 'EOLICA'), 'potencia_eolica_aumento_mw', (select MW from cap where TECH = 'EOLICA') - (select MW from cap1 where TECH = 'EOLICA'),
  'potencia_hidrica_mw', (select MW from cap where TECH = 'HIDRICA'),
  'consumo_gas_var_pct', (select VAR_ANO_PCT from gm), 'consumo_gas_convencional_var_pct', (select VAR_ANO_CONVENCIONAL_PCT from gm), 'consumo_gas_para_eletricidade_var_pct', (select VAR_ANO_ELETRICO_PCT from gm)
),
array_construct('CORE.REN_ELEC_MONTHLY', 'CORE.REN_ELEC_CONSUMO_MENSAL', 'CORE.REN_CAPACITY_MONTHLY', 'CORE.REN_GAS_MENSAL', 'ML.REN_PROJECTION_2026');

-- ---------- Cortex AI briefs, checked against their facts ----------
-- Every number in an AI text must be a value in its facts (or part of a date or a fact's name). REN_UNGROUNDED lists the
-- ones that are not; a text that fails is rewritten once with those numbers named. The export refuses any that still fail.
create or replace function REN_UNGROUNDED(TXT string, FACTS variant)
returns array
language python
runtime_version = '3.11'
handler = 'f'
as
$$
import re


def f(txt, facts):
    vals = set()

    def add(x):
        vals.add(round(abs(float(x)), 2))

    def walk(x):
        if isinstance(x, dict):
            for k, v in x.items():
                for n in re.findall(r'\d+', k):
                    add(n)
                walk(v)
        elif isinstance(x, list):
            for v in x:
                walk(v)
        elif isinstance(x, bool) or x is None:
            pass
        elif isinstance(x, (int, float)):
            add(x)
        elif isinstance(x, str):
            m = re.match(r'(\d{4})-(\d{2})-(\d{2})', x)
            if m:
                for g in m.groups():
                    add(int(g))
            for n in re.findall(r'\d+(?:[.,]\d+)?', x):
                add(n.replace(',', '.'))

    walk(facts or {})
    bad = []
    for tok in re.findall(r'\d{1,3}(?: \d{3})+(?:,\d+)?|\d+(?:,\d+)?', txt or ''):
        if round(float(tok.replace(' ', '').replace(',', '.')), 2) not in vals:
            bad.append(tok)
    return bad
$$;

create or replace table REN_BRIEF_PROMPTS as
select SCOPE, FACTS, SOURCES,
  'És o Agente de Reporte da REN. Escreve o briefing ' ||
  case SCOPE when 'hoje' then 'do dia para a Comissão Executiva, sobre o dia indicado em dia_texto e os preços do mercado diário para dia_precos_texto'
    when 'mes' then 'do mês indicado em mes_texto para a Comissão Executiva'
    else 'do ano, de janeiro até ao mês indicado em ate_mes_texto, para a Comissão Executiva' end || '.\n' ||
  'Regras, sem exceção:\n' ||
  '- Português de Portugal, nunca do Brasil (equipa, registo, utilizador; nunca equipe, registro, usuário, você), com a ortografia do Acordo de 1990 (eletricidade, elétrico, ação, objetivo; nunca electricidade, eléctrico, acção).\n' ||
  '- Cada número que escreveres tem de ser igual a um valor dos factos, com a mesma precisão. Não calcules diferenças, rácios nem percentagens novas (nada de "X% acima da média").\n' ||
  '- Escreve os números como em Portugal: vírgula decimal e espaço nos milhares (54 364; 239,46). Unidades: GWh, MW, €/MWh, %. Não acrescentes zeros à direita (58,4 e não 58,40).\n' ||
  '- As percentagens terminadas em _pct_abastecimento são partes do abastecimento (renováveis + não renováveis + saldo importador): escreve "do abastecimento", nunca "do consumo".\n' ||
  '- O gás exportado para Espanha não é consumo nacional. As variações de gás são do consumo de gás, não da produção.\n' ||
  '- Um valor em falta (null) não é zero: se faltar, não o menciones. Não atribuas a um facto a qualificação de outro e não inventes causas.\n' ||
  '- Voz institucional, sem primeira pessoa do singular. Sem nomes de empresas de tecnologia.\n' ||
  '- "titulo": a mensagem principal, uma frase até 110 caracteres.\n' ||
  '- "pontos": exatamente 3 frases curtas, cada uma com números, até 230 caracteres cada.\n' ||
  '- "a_acompanhar": o que acompanhar a seguir, uma frase até 170 caracteres.\n' ||
  'Factos (JSON):\n' || to_varchar(FACTS) PROMPT
from REN_FACTS;

create or replace table REN_BRIEFS as
select SCOPE, FACTS, SOURCES, PROMPT,
  AI_COMPLETE(model => 'claude-sonnet-4-5', prompt => PROMPT,
    response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING), a_acompanhar STRING)) BRIEF,
  0 RETRIES, 'claude-sonnet-4-5' MODEL, current_timestamp() GENERATED_AT
from REN_BRIEF_PROMPTS;

create or replace view REN_BRIEFS_CHECK as
select SCOPE, REN_UNGROUNDED(BRIEF:titulo::string || ' ' || array_to_string(BRIEF:pontos, ' ') || ' ' || BRIEF:a_acompanhar::string, FACTS) BAD
from REN_BRIEFS;

update REN_BRIEFS b set
  BRIEF = AI_COMPLETE(model => 'claude-sonnet-4-5',
    prompt => b.PROMPT || '\nNa versão anterior escreveste números que não estão nos factos: ' || array_to_string(c.BAD, '; ')
      || '. Reescreve sem esses números, usando só valores exatos dos factos.',
    response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING), a_acompanhar STRING)),
  RETRIES = 1, GENERATED_AT = current_timestamp()
from REN_BRIEFS_CHECK c
where c.SCOPE = b.SCOPE and array_size(c.BAD) > 0;

-- ---------- Why each open alert matters, in one sentence, checked the same way ----------
create or replace table REN_ALERT_AI as
select ALERT_ID, object_construct('titulo', TITLE, 'resumo', SUMMARY, 'acao', ACTION, 'evidencia', EVIDENCE) FACTS,
  'És um analista da REN. Em português de Portugal (nunca do Brasil, ortografia do Acordo de 1990), escreve uma frase, até 230 caracteres, sobre porque é que este alerta importa para a REN. '
    || 'A REN opera as redes de transporte e gere o sistema elétrico e de gás; não compra nem vende energia. Liga a consequência a esse papel, sem exagerar riscos. '
    || 'Cada número tem de estar no alerta, escrito como em Portugal (vírgula decimal, espaço nos milhares, sem zeros à direita); não calcules números novos. Não repitas o título. Não inventes causas. Sem primeira pessoa do singular.\nAlerta (JSON):\n'
    || to_varchar(FACTS) PROMPT,
  AI_COMPLETE(model => 'claude-sonnet-4-5', prompt => PROMPT, response_format => TYPE OBJECT(porque_importa STRING)) R,
  0 RETRIES, current_timestamp() GENERATED_AT
from REN_ALERTS where IS_OPEN;

update REN_ALERT_AI a set
  R = AI_COMPLETE(model => 'claude-sonnet-4-5',
    prompt => a.PROMPT || '\nNa versão anterior escreveste números que não estão no alerta: ' || array_to_string(REN_UNGROUNDED(a.R:porque_importa::string, a.FACTS), '; ')
      || '. Reescreve sem esses números.',
    response_format => TYPE OBJECT(porque_importa STRING)),
  RETRIES = 1, GENERATED_AT = current_timestamp()
where array_size(REN_UNGROUNDED(a.R:porque_importa::string, a.FACTS)) > 0;

-- ---------- Views for the semantic view (Portuguese names: the agent answers in Portuguese) ----------
create or replace view REN_V_ELEC_DIARIO as
select e.DAY DIA, e.CONSUMO_GWH, e.CONSUMO_CORRIGIDO_GWH, e.HIDRICA_GWH, e.EOLICA_GWH, e.SOLAR_GWH, e.BIOMASSA_GWH, e.GAS_NATURAL_GWH,
  e.RENOVAVEL_GWH, e.NAO_RENOVAVEL_GWH, e.SALDO_IMPORTADOR_GWH, e.IMPORTACAO_GWH, e.EXPORTACAO_GWH, e.ABASTECIMENTO_GWH,
  e.RENOVAVEL_PCT, e.SALDO_IMPORTADOR_PCT, w.TMEAN TEMPERATURA_C
from CORE.REN_ELEC_DAILY e left join CORE.REN_WEATHER_DAILY w on w.DAY = e.DAY;

create or replace view REN_V_ELEC_MENSAL as
select m.MONTH MES, m.CONSUMO_GWH, m.HIDRICA_GWH, m.EOLICA_GWH, m.SOLAR_GWH, m.BIOMASSA_GWH, m.GAS_NATURAL_GWH, m.RENOVAVEL_GWH, m.NAO_RENOVAVEL_GWH,
  m.SALDO_IMPORTADOR_GWH, m.IMPORTACAO_GWH, m.EXPORTACAO_GWH, m.ABASTECIMENTO_GWH, m.RENOVAVEL_PCT, m.SALDO_IMPORTADOR_PCT,
  c.VAR_MES_PCT CONSUMO_VAR_HOMOLOGA_PCT, c.VAR_MES_CTWD_PCT CONSUMO_VAR_CORRIGIDA_PCT, c.VAR_ANO_PCT CONSUMO_VAR_ACUMULADA_PCT,
  p.PT_AVG PRECO_MEDIO_PT, p.ES_AVG PRECO_MEDIO_ES, p.SPLIT_PCT SEPARACAO_MERCADO_PCT, p.CAP_IMPORT_MW CAPACIDADE_IMPORTACAO_MW
from CORE.REN_ELEC_MONTHLY m
left join CORE.REN_ELEC_CONSUMO_MENSAL c on c.MONTH = m.MONTH
left join CORE.REN_PRICE_MONTHLY p on p.MONTH = m.MONTH;

create or replace view REN_V_PRECOS as
select p.DAY DIA, p.PT_AVG PRECO_MEDIO_PT, p.PT_MAX PRECO_MAXIMO_PT, p.PT_MIN PRECO_MINIMO_PT, p.ES_AVG PRECO_MEDIO_ES, s.SPLIT_PCT SEPARACAO_MERCADO_PCT
from CORE.REN_PRICE_DAILY p left join CORE.REN_PRICE_SPLIT_DAILY s on s.DAY = p.DAY;

create or replace view REN_V_GAS_DIARIO as
select g.DAY DIA, g.CONSUMO_GWH GAS_CONSUMO_GWH, g.MERCADO_ELETRICO_GWH, g.MERCADO_CONVENCIONAL_GWH,
  g.GNL_EXISTENCIAS_GWH, g.GNL_EXISTENCIAS_PCT, g.GNL_DESCARGA_NAVIOS_GWH, g.GNL_EMISSAO_RNTG_GWH, g.GNL_CISTERNAS_GWH,
  s.GNL_DIAS_COBERTURA, g.ARM_EXISTENCIAS_GWH CARRICO_EXISTENCIAS_GWH, g.ARM_EXISTENCIAS_PCT CARRICO_PCT,
  g.RNTG_SAIDA_INTERLIGACOES_GWH EXPORTACAO_ESPANHA_GWH, g.RNTG_ENTRADA_INTERLIGACOES_GWH IMPORTACAO_ESPANHA_GWH
from CORE.REN_GAS_DAILY g left join REN_SIGNALS s on s.DAY = g.DAY;

create or replace view REN_V_GAS_MENSAL as
select MONTH MES, CONSUMO_GWH GAS_CONSUMO_GWH, CONVENCIONAL_GWH, ELETRICO_GWH, VAR_MES_PCT GAS_VAR_HOMOLOGA_PCT, VAR_MES_ELETRICO_PCT, VAR_MES_CONVENCIONAL_PCT
from CORE.REN_GAS_MENSAL;

create or replace view REN_V_POTENCIA as
select MONTH MES, TECH TECNOLOGIA, MW from CORE.REN_CAPACITY_MONTHLY;

create or replace view REN_V_PREVISAO as
select DAY DIA, 'Eletricidade' SERIE, FORECAST PREVISAO_GWH, LOWER_BOUND MINIMO_GWH, UPPER_BOUND MAXIMO_GWH from ML.REN_DEMAND_FC
union all select DAY, 'Gás convencional', FORECAST, LOWER_BOUND, UPPER_BOUND from ML.REN_GAS_FC;

create or replace view REN_V_ALERTAS as
select a.ALERT_ID ALERTA_ID, g.NAME AGENTE, a.RULE_ID REGRA, a.SEVERITY SEVERIDADE, iff(a.IS_OPEN, 'Em aberto', 'Encerrado') ESTADO,
  a.OPENED_ON ABERTO_EM, a.CLOSED_ON ENCERRADO_EM, a.START_DAY INICIO, a.END_DAY FIM, a.DAYS DIAS,
  a.TITLE TITULO, a.SUMMARY RESUMO, a.ACTION ACAO_RECOMENDADA, a.AUTONOMY AUTONOMIA, a.SYSTEM SISTEMA_DESTINO, a.VERIFY VERIFICACAO
from REN_ALERTS a join REN_AGENTS g on g.AGENT_ID = a.AGENT_ID;

create or replace view REN_V_MODELOS as
select MODEL MODELO, PURPOSE FINALIDADE, ALGORITHM ALGORITMO, TRAIN_DAYS DIAS_TREINO, TRAIN_FROM TREINO_DESDE, TRAIN_TO TREINO_ATE,
  FEATURES VARIAVEIS, MAPE_PCT ERRO_MAPE_PCT, COVERAGE_PCT COBERTURA_INTERVALO_80_PCT, TRAINED_AT TREINADO_EM
from ML.REN_MODELS;

create or replace view REN_V_PROJECAO as
select 2026 ANO, round(TOTAL_2026_GWH) PROJECAO_GWH, round(TOTAL_2026_LOW_GWH) PROJECAO_MIN_GWH, round(TOTAL_2026_HIGH_GWH) PROJECAO_MAX_GWH,
  TOTAL_2025_GWH CONSUMO_2025_GWH, VAR_PCT PROJECAO_VAR_PCT, JAN_NOV_GWH CONSUMO_PUBLICADO_GWH, DEC_ACTUAL_DAYS DIAS_DEZEMBRO_PUBLICADOS
from ML.REN_PROJECTION_2026;

-- ---------- Semantic view ----------
create or replace semantic view REN_INSIGHTS_SV
  tables (
    elec as REN_V_ELEC_DIARIO primary key (DIA) comment = 'Balanço diário de eletricidade em Portugal continental, dados do Data Hub REN, GWh por dia, desde 2023',
    mensal as REN_V_ELEC_MENSAL primary key (MES) comment = 'Balanço mensal de eletricidade, evolução do consumo publicada pela REN e preços médios mensais',
    precos as REN_V_PRECOS primary key (DIA) comment = 'Preços do mercado diário (mercado ibérico) por dia, Portugal e Espanha, €/MWh; inclui o dia seguinte',
    gas as REN_V_GAS_DIARIO primary key (DIA) comment = 'Gás por dia: consumo por segmento, terminal de GNL de Sines, armazenamento do Carriço e interligações com Espanha, GWh',
    gasm as REN_V_GAS_MENSAL primary key (MES) comment = 'Consumo mensal de gás e evolução homóloga publicada pela REN',
    potencia as REN_V_POTENCIA primary key (MES, TECNOLOGIA) comment = 'Potência instalada por tecnologia no fim de cada mês, MW. TECNOLOGIA: HIDRICA, EOLICA, SOLAR, BIOMASSA, GAS_NATURAL, BOMBAGEM, OUTRA_TERMICA, PRODUCAO_TOTAL',
    previsao as REN_V_PREVISAO primary key (DIA, SERIE) comment = 'Previsões Snowflake ML do consumo de eletricidade (D+1 a D+28) e de gás convencional (D+1 a D+14), GWh, com intervalo de 80%',
    alertas as REN_V_ALERTAS primary key (ALERTA_ID) comment = 'Alertas dos agentes REN Insights: em aberto e encerrados nos últimos 90 dias, com resumo, ação recomendada e verificação',
    modelos as REN_V_MODELOS primary key (MODELO) comment = 'Registo dos modelos Snowflake ML: finalidade, dados de treino, erro MAPE e cobertura do intervalo de 80%',
    projecao as REN_V_PROJECAO primary key (ANO) comment = 'Projeção do consumo de eletricidade de 2026: meses publicados mais a previsão até 31 de dezembro'
  )
  facts (
    elec.consumo_f as CONSUMO_GWH, elec.corrigido_f as CONSUMO_CORRIGIDO_GWH, elec.hidrica_f as HIDRICA_GWH, elec.eolica_f as EOLICA_GWH,
    elec.solar_f as SOLAR_GWH, elec.biomassa_f as BIOMASSA_GWH, elec.gas_natural_f as GAS_NATURAL_GWH, elec.renovavel_f as RENOVAVEL_GWH,
    elec.nao_renovavel_f as NAO_RENOVAVEL_GWH, elec.saldo_f as SALDO_IMPORTADOR_GWH, elec.abastecimento_f as ABASTECIMENTO_GWH, elec.temperatura_f as TEMPERATURA_C,
    mensal.m_consumo_f as CONSUMO_GWH, mensal.m_hidrica_f as HIDRICA_GWH, mensal.m_eolica_f as EOLICA_GWH, mensal.m_solar_f as SOLAR_GWH,
    mensal.m_biomassa_f as BIOMASSA_GWH, mensal.m_gas_natural_f as GAS_NATURAL_GWH, mensal.m_renovavel_f as RENOVAVEL_GWH, mensal.m_nao_renovavel_f as NAO_RENOVAVEL_GWH,
    mensal.m_saldo_f as SALDO_IMPORTADOR_GWH, mensal.m_abastecimento_f as ABASTECIMENTO_GWH,
    precos.preco_pt_f as PRECO_MEDIO_PT, precos.preco_max_f as PRECO_MAXIMO_PT, precos.preco_es_f as PRECO_MEDIO_ES, precos.separacao_f as SEPARACAO_MERCADO_PCT,
    gas.gas_consumo_f as GAS_CONSUMO_GWH, gas.gas_eletrico_f as MERCADO_ELETRICO_GWH, gas.gas_convencional_f as MERCADO_CONVENCIONAL_GWH,
    gas.gnl_gwh_f as GNL_EXISTENCIAS_GWH, gas.gnl_pct_f as GNL_EXISTENCIAS_PCT, gas.descarga_f as GNL_DESCARGA_NAVIOS_GWH, gas.cobertura_f as GNL_DIAS_COBERTURA,
    gas.carrico_f as CARRICO_PCT, gas.exportacao_f as EXPORTACAO_ESPANHA_GWH,
    gasm.gm_consumo_f as GAS_CONSUMO_GWH,
    potencia.mw_f as MW,
    previsao.previsao_f as PREVISAO_GWH, previsao.minimo_f as MINIMO_GWH, previsao.maximo_f as MAXIMO_GWH,
    alertas.dias_f as DIAS,
    projecao.projecao_f as PROJECAO_GWH
  )
  dimensions (
    elec.dia as DIA comment = 'Dia de operação',
    mensal.mes as MES comment = 'Primeiro dia do mês',
    mensal.var_homologa as CONSUMO_VAR_HOMOLOGA_PCT comment = 'Variação do consumo face ao mesmo mês do ano anterior, %, publicada pela REN',
    mensal.var_corrigida as CONSUMO_VAR_CORRIGIDA_PCT comment = 'Variação do consumo corrigida de temperatura e dias úteis, %, publicada pela REN',
    mensal.var_acumulada as CONSUMO_VAR_ACUMULADA_PCT comment = 'Variação do consumo acumulado desde janeiro face ao mesmo período do ano anterior, %',
    mensal.separacao_mensal as SEPARACAO_MERCADO_PCT comment = 'Percentagem do tempo com preços diferentes em Portugal e Espanha no mês',
    mensal.preco_mensal as PRECO_MEDIO_PT comment = 'Preço médio mensal do mercado diário em Portugal, €/MWh',
    precos.dia_preco as DIA comment = 'Dia de entrega do mercado diário',
    gas.dia_gas as DIA comment = 'Dia de gás',
    gasm.mes_gas as MES comment = 'Primeiro dia do mês',
    gasm.gas_var as GAS_VAR_HOMOLOGA_PCT comment = 'Variação homóloga do consumo de gás, %',
    gasm.gas_var_eletrico as VAR_MES_ELETRICO_PCT comment = 'Variação homóloga do gás para produção de eletricidade, %',
    gasm.gas_var_convencional as VAR_MES_CONVENCIONAL_PCT comment = 'Variação homóloga do gás no segmento convencional, %',
    potencia.mes_potencia as MES comment = 'Fim do mês',
    potencia.tecnologia as TECNOLOGIA comment = 'HIDRICA, EOLICA, SOLAR, BIOMASSA, GAS_NATURAL, BOMBAGEM, OUTRA_TERMICA ou PRODUCAO_TOTAL (total do sistema)',
    previsao.dia_previsao as DIA comment = 'Dia previsto', previsao.serie as SERIE comment = 'Eletricidade ou Gás convencional',
    alertas.alerta_id as ALERTA_ID, alertas.agente as AGENTE comment = 'Agente que levantou o alerta', alertas.regra as REGRA,
    alertas.severidade as SEVERIDADE comment = 'alta, média ou baixa', alertas.estado as ESTADO comment = 'Em aberto ou Encerrado',
    alertas.aberto_em as ABERTO_EM, alertas.encerrado_em as ENCERRADO_EM, alertas.titulo as TITULO, alertas.resumo as RESUMO,
    alertas.acao as ACAO_RECOMENDADA, alertas.autonomia as AUTONOMIA comment = 'automático, aprovação ou aconselhamento', alertas.verificacao as VERIFICACAO,
    modelos.modelo as MODELO, modelos.finalidade as FINALIDADE, modelos.erro as ERRO_MAPE_PCT comment = 'Erro médio absoluto percentual no backtest, %',
    modelos.cobertura_intervalo as COBERTURA_INTERVALO_80_PCT comment = 'Percentagem dos valores reais dentro do intervalo de 80% no backtest',
    modelos.dias_treino as DIAS_TREINO comment = 'Número de dias de dados usados no treino',
    modelos.treino_desde as TREINO_DESDE comment = 'Primeiro dia dos dados de treino', modelos.treino_ate as TREINO_ATE comment = 'Último dia dos dados de treino',
    modelos.variaveis as VARIAVEIS comment = 'Variáveis explicativas do modelo',
    projecao.ano as ANO, projecao.var_projecao as PROJECAO_VAR_PCT comment = 'Variação projetada face a 2025, %', projecao.consumo_2025 as CONSUMO_2025_GWH
  )
  metrics (
    elec.consumo_total as sum(elec.consumo_f) comment = 'Consumo de eletricidade no período, GWh',
    elec.consumo_medio as avg(elec.consumo_f) comment = 'Consumo médio diário, GWh',
    elec.eolica_total as sum(elec.eolica_f) comment = 'Produção eólica no período, GWh',
    elec.hidrica_total as sum(elec.hidrica_f) comment = 'Produção hídrica no período, GWh',
    elec.solar_total as sum(elec.solar_f) comment = 'Produção solar no período, GWh',
    elec.gas_natural_total as sum(elec.gas_natural_f) comment = 'Produção a gás natural no período, GWh',
    elec.saldo_total as sum(elec.saldo_f) comment = 'Saldo importador no período, GWh (negativo = exportador)',
    elec.renovavel_quota as sum(elec.renovavel_f) / sum(elec.abastecimento_f) * 100 comment = 'Quota renovável no abastecimento, %, método da REN: renováveis / (renováveis + não renováveis + saldo importador)',
    elec.saldo_quota as sum(greatest(elec.saldo_f, 0)) / sum(elec.abastecimento_f) * 100 comment = 'Peso do saldo importador no abastecimento, %, método da REN',
    elec.temperatura_media as avg(elec.temperatura_f) comment = 'Temperatura média ponderada Lisboa/Porto, graus C',
    mensal.consumo_mensal as sum(mensal.m_consumo_f) comment = 'Consumo de eletricidade, GWh',
    mensal.renovavel_quota_mensal as sum(mensal.m_renovavel_f) / sum(mensal.m_abastecimento_f) * 100 comment = 'Quota renovável no abastecimento, %, método da REN',
    mensal.saldo_quota_mensal as sum(greatest(mensal.m_saldo_f, 0)) / sum(mensal.m_abastecimento_f) * 100 comment = 'Peso do saldo importador no abastecimento, %, método da REN (meses exportadores contam zero)',
    mensal.nao_renovavel_quota_mensal as sum(mensal.m_nao_renovavel_f) / sum(mensal.m_abastecimento_f) * 100 comment = 'Peso da produção não renovável no abastecimento, %, método da REN',
    mensal.eolica_quota_mensal as sum(mensal.m_eolica_f) / sum(mensal.m_abastecimento_f) * 100 comment = 'Peso da eólica no abastecimento, %, método da REN',
    mensal.hidrica_quota_mensal as sum(mensal.m_hidrica_f) / sum(mensal.m_abastecimento_f) * 100 comment = 'Peso da hídrica no abastecimento, %, método da REN',
    mensal.solar_quota_mensal as sum(mensal.m_solar_f) / sum(mensal.m_abastecimento_f) * 100 comment = 'Peso da solar no abastecimento, %, método da REN',
    mensal.eolica_mensal as sum(mensal.m_eolica_f) comment = 'Produção eólica, GWh',
    mensal.hidrica_mensal as sum(mensal.m_hidrica_f) comment = 'Produção hídrica, GWh',
    mensal.solar_mensal as sum(mensal.m_solar_f) comment = 'Produção solar, GWh',
    mensal.biomassa_mensal as sum(mensal.m_biomassa_f) comment = 'Produção a biomassa, GWh',
    mensal.gas_natural_mensal as sum(mensal.m_gas_natural_f) comment = 'Produção a gás natural, GWh',
    mensal.saldo_mensal as sum(mensal.m_saldo_f) comment = 'Saldo importador, GWh',
    precos.preco_medio as avg(precos.preco_pt_f) comment = 'Preço médio do mercado diário em Portugal, €/MWh (média dos dias)',
    precos.preco_maximo as max(precos.preco_max_f) comment = 'Preço máximo de um quarto de hora em Portugal, €/MWh',
    precos.preco_espanha as avg(precos.preco_es_f) comment = 'Preço médio do mercado diário em Espanha, €/MWh',
    precos.separacao_media as avg(precos.separacao_f) comment = 'Percentagem média dos quartos de hora com separação de mercado',
    gas.gas_consumo_total as sum(gas.gas_consumo_f) comment = 'Consumo de gás, GWh',
    gas.gas_eletrico_total as sum(gas.gas_eletrico_f) comment = 'Gás para produção de eletricidade, GWh',
    gas.gas_convencional_total as sum(gas.gas_convencional_f) comment = 'Gás no segmento convencional, GWh',
    gas.descarga_total as sum(gas.descarga_f) comment = 'GNL descarregado de navios em Sines, GWh',
    gas.gnl_existencias as avg(gas.gnl_gwh_f) comment = 'Existências de GNL em Sines, GWh (use com um único dia)',
    gas.gnl_pct as avg(gas.gnl_pct_f) comment = 'Existências de GNL em Sines, % da capacidade (use com um único dia)',
    gas.cobertura as avg(gas.cobertura_f) comment = 'Dias de cobertura do GNL em Sines ao ritmo de saída dos últimos 7 dias',
    gas.carrico as avg(gas.carrico_f) comment = 'Existências do armazenamento do Carriço, % (use com um único dia)',
    gas.exportacao_total as sum(gas.exportacao_f) comment = 'Gás exportado para Espanha pelas interligações, GWh',
    gasm.gas_consumo_mensal as sum(gasm.gm_consumo_f) comment = 'Consumo mensal de gás, GWh',
    potencia.potencia_mw as sum(potencia.mw_f) comment = 'Potência instalada, MW (filtre um mês e uma tecnologia; PRODUCAO_TOTAL já é o total)',
    previsao.previsao_total as sum(previsao.previsao_f) comment = 'Consumo previsto no período, GWh',
    previsao.previsao_media as avg(previsao.previsao_f) comment = 'Consumo previsto por dia, GWh',
    previsao.previsao_max as max(previsao.previsao_f) comment = 'Maior consumo diário previsto, GWh',
    alertas.alertas_n as count(alertas.dias_f) comment = 'Número de alertas',
    alertas.alertas_dias as avg(alertas.dias_f) comment = 'Duração média dos episódios, dias',
    projecao.projecao as sum(projecao.projecao_f) comment = 'Consumo projetado para 2026, GWh'
  )
  comment = 'REN Insights: dados públicos do Data Hub REN (eletricidade, mercado e gás), previsões Snowflake ML e alertas dos agentes';

-- ---------- Cortex Agent ----------
create or replace agent REN_INSIGHTS_AGENT
  comment = 'REN Insights: assistente de dados do Grupo REN'
  profile = '{"display_name": "REN Insights", "color": "green"}'
  from specification
  $$
  models:
    orchestration: auto
  instructions:
    response: "Responde sempre em português de Portugal, nunca do Brasil (equipa, registo, utilizador; nunca equipe, registro, usuário, você), com a ortografia do Acordo de 1990 (eletricidade, ação). Todo o texto da resposta é em português: nada de notas em inglês. Começa pelos números, com a unidade (GWh, %, €/MWh, MW; escreve sempre €/MWh, nunca EUR/MWh) e a data a que se referem, com vírgula decimal e espaço nos milhares (1 568 GWh). Depois, uma frase sobre o que isso significa para a REN, que opera as redes e gere o sistema e não compra nem vende energia. Sê breve: no máximo quatro frases. Não cries gráficos. Não uses primeira pessoa do singular."
    orchestration: "Usa a ferramenta de dados para todos os números e nunca os estimes. As quotas no abastecimento (renováveis, não renováveis, eólica, hídrica, solar, saldo importador) vêm sempre das métricas de quota da ferramenta, que seguem o método da REN: cada parcela sobre renováveis + não renováveis + saldo importador, com os meses exportadores a contar zero; nunca as calcules à mão nem faças a média de percentagens diárias. A tabela de preços inclui o dia seguinte (mercado diário). Para existências (GNL, Carriço) usa um único dia, o mais recente pedido. Contexto publicado pela REN (comunicado de 2 de dezembro de 2026): 2025 foi o ano de maior consumo de eletricidade de sempre até então, e a REN estima que 2026 fique cerca de 2,5% acima desse máximo."
    sample_questions:
      - question: "Qual foi a quota renovável no abastecimento em novembro de 2026?"
      - question: "Quantos dias de cobertura tem o GNL em Sines?"
      - question: "Que alertas estão em aberto?"
  tools:
    - tool_spec:
        type: "cortex_analyst_text_to_sql"
        name: "DadosREN"
        description: "Eletricidade (balanço diário e mensal, potência instalada), preços do mercado diário, gás (consumo, GNL de Sines, Carriço), previsões Snowflake ML, projeção de 2026, alertas dos agentes e registo de modelos"
  tool_resources:
    DadosREN:
      semantic_view: "REN_INSIGHTS.AI.REN_INSIGHTS_SV"
      execution_environment:
        type: "warehouse"
        warehouse: "REN_WH"
  $$;

select SCOPE, BAD from REN_BRIEFS_CHECK;
select ALERT_ID, REN_UNGROUNDED(R:porque_importa::string, FACTS) BAD from REN_ALERT_AI;
