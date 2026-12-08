-- REN_INSIGHTS.AI, part 2: the facts behind each Cockpit view, the Cortex AI briefs written from them, a "why it matters"
-- for each open alert, the semantic view and the Cortex Agent REN_INSIGHTS_AGENT (usable live in Snowflake CoWork).
-- Every figure the model sees is in REN_FACTS, with the table it came from; the briefs may use no other number.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/06_ai.sql
use database REN_INSIGHTS;
use schema AI;
use warehouse REN_WH;

-- ---------- The days and the month the views describe ----------
-- REN publishes the gas day later than the electricity day (the gas day ends at 05:00 the day after), so a morning refresh
-- can have electricity for a day that gas does not have yet: DIA_GAS is the last day up to DIA with gas, and every gas
-- fact, series and check uses it.
create or replace table REN_PERIODS as
with d as (select max(DAY) D from CORE.REN_ELEC_DAILY where CONSUMO_GWH is not null)
select D DIA,
  coalesce((select min(DAY) from CORE.REN_PRICE_DAILY where DAY = dateadd(day, 1, D) and PT_POINTS >= 90), D) DIA_PRECOS,
  (select max(MONTH) from CORE.REN_ELEC_MONTHLY where MONTH < date_trunc(month, D) or last_day(MONTH) <= D) MES,
  year(D) ANO,
  (select max(DAY) from CORE.REN_GAS_DAILY where CONSUMO_GWH is not null and DAY <= D) DIA_GAS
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
g as (select * from CORE.REN_GAS_DAILY where DAY = (select DIA_GAS from p)),
g1 as (select * from CORE.REN_GAS_DAILY where DAY = dateadd(day, -364, (select DIA_GAS from p))),
sigg as (select * from REN_SIGNALS where DAY = (select DIA_GAS from p)),
ship as (
  -- The last unloading: consecutive days with LNG received from ships, up to the latest day.
  with u as (select DAY, GNL_DESCARGA_NAVIOS_GWH G, DAY - row_number() over (order by DAY) GRP from CORE.REN_GAS_DAILY where GNL_DESCARGA_NAVIOS_GWH > 0 and DAY <= (select DIA_GAS from p))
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
  'gas_dia', (select DIA_GAS from p), 'gas_dia_texto', REN_DIA_SEMANA((select DIA_GAS from p)) || ', ' || REN_DIA((select DIA_GAS from p)),
  'gas_consumo_gwh', (select CONSUMO_GWH from g), 'gas_mercado_eletrico_gwh', (select MERCADO_ELETRICO_GWH from g),
  'gas_convencional_gwh', (select MERCADO_CONVENCIONAL_GWH from g),
  'gas_consumo_mesmo_dia_2025_gwh', (select CONSUMO_GWH from g1),
  'gas_mercado_eletrico_mesmo_dia_2025_gwh', (select MERCADO_ELETRICO_GWH from g1),
  'gas_consumo_var_pct', round(100 * ((select CONSUMO_GWH from g) / nullif((select CONSUMO_GWH from g1), 0) - 1), 1),
  'gas_exportacao_espanha_gwh', (select RNTG_SAIDA_INTERLIGACOES_GWH from g),
  'gnl_existencias_gwh', (select GNL_EXISTENCIAS_GWH from g), 'gnl_existencias_pct', (select GNL_EXISTENCIAS_PCT from g),
  'gnl_dias_cobertura', (select GNL_DIAS_COBERTURA from sigg),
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
    years = set(range(1990, 2100))

    def add(x):
        vals.add(round(abs(float(x)), 2))

    def walk(x):
        if isinstance(x, dict):
            for k, v in x.items():
                for n in re.findall(r'\d+', k):
                    add(n)
                # A fact that is a year (its name ends in _ano) is written without the thousands space, like 1951.
                if (k.endswith('_ano') or k == 'ano') and isinstance(v, (int, float)) and not isinstance(v, bool):
                    years.add(int(v))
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
                years.add(int(m.group(1)))
                for g in m.groups():
                    add(int(g))
            for n in re.findall(r'\d+(?:[.,]\d+)?', x):
                add(n.replace(',', '.'))

    walk(facts or {})
    bad = []
    for tok in re.findall(r'\d{1,3}(?: \d{3})+(?:,\d+)?|\d+(?:,\d+)?', txt or ''):
        # A decimal written with a zero at the end (84,20) is not how the fact is written, even when the value matches;
        # nor is a number of 4 or more digits without the thousands space (4254 for 4 254), unless it is a year (1990
        # to 2099, a date's year, or a fact whose name ends in _ano).
        whole = tok.split(',')[0]
        if (round(float(tok.replace(' ', '').replace(',', '.')), 2) not in vals or re.search(r',\d*0$', tok)
                or (re.fullmatch(r'\d{4,}', whole) and not (len(whole) == 4 and int(whole) in years and ',' not in tok))):
            bad.append(tok)
    return bad
$$;

-- A figure we calculate (its fact's name says _calculado or _calculada) must be called a calculation wherever it is
-- written. REN_UNLABELLED lists the numbers of such facts in a text that never says so.
create or replace function REN_UNLABELLED(TXT string, FACTS variant)
returns array
language python
runtime_version = '3.11'
handler = 'f'
as
$$
import re


def f(txt, facts):
    if re.search(r'calcul|cálculo', txt or '', re.I):
        return []
    calc = {round(abs(float(v)), 2) for k, v in (facts or {}).items() if 'calculad' in k and isinstance(v, (int, float)) and not isinstance(v, bool)}
    out = []
    for tok in re.findall(r'\d{1,3}(?: \d{3})+(?:,\d+)?|\d+(?:,\d+)?', txt or ''):
        if round(float(tok.replace(' ', '').replace(',', '.')), 2) in calc:
            out.append(tok)
    return out
$$;

-- The facts as the prompts show them: plain JSON with every number in its shortest form (98.3, not 9.83e+01 or 98.30,
-- and 634, not 634.0), so the model copies the digits the checks expect.
create or replace function REN_FACTS_TEXT(FACTS variant)
returns string
language python
runtime_version = '3.11'
handler = 'f'
as
$$
import json
from decimal import Decimal


def clean(x):
    if isinstance(x, Decimal):
        x = float(x)
    if isinstance(x, float):
        return int(x) if x.is_integer() else round(x, 6)
    if isinstance(x, dict):
        return {k: clean(v) for k, v in x.items()}
    if isinstance(x, list):
        return [clean(v) for v in x]
    return x


def f(facts):
    return json.dumps(clean(facts), ensure_ascii=False)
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
  '- Escreve os números como em Portugal: vírgula decimal e espaço nos milhares (54 364; 239,46). Unidades: GWh, MW, €/MWh, %. Não acrescentes zeros à direita (58,4 e não 58,40). Horas como 19:45, sem «h» a seguir.\n' ||
  '- As percentagens terminadas em _pct_abastecimento são partes do abastecimento (renováveis + não renováveis + saldo importador): escreve "do abastecimento", nunca "do consumo".\n' ||
  '- O gás exportado para Espanha não é consumo nacional. As variações de gás são do consumo de gás, não da produção.\n' ||
  '- Um valor em falta (null) não é zero: se faltar, não o menciones. Não atribuas a um facto a qualificação de outro e não inventes causas.\n' ||
  '- Voz institucional, sem primeira pessoa do singular. Sem nomes de empresas de tecnologia.\n' ||
  '- "titulo": a mensagem principal, uma frase até 110 caracteres.\n' ||
  '- "pontos": exatamente 3 frases curtas, cada uma com números, até 230 caracteres cada.\n' ||
  '- "a_acompanhar": o que acompanhar a seguir, uma frase até 170 caracteres.\n' ||
  'Factos (JSON):\n' || REN_FACTS_TEXT(FACTS) PROMPT
from REN_FACTS;

create or replace table REN_BRIEFS as
select SCOPE, FACTS, SOURCES, PROMPT,
  AI_COMPLETE(model => 'claude-sonnet-4-5', prompt => PROMPT,
    response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING), a_acompanhar STRING)) BRIEF,
  0 RETRIES, 'claude-sonnet-4-5' MODEL, current_timestamp() GENERATED_AT
from REN_BRIEF_PROMPTS;

-- The service can return nothing for one row of a batch without raising an error: ask again, twice at most. A rewrite
-- that returns nothing keeps the version before it, so the next check still sees it.
update REN_BRIEFS set BRIEF = AI_COMPLETE(model => 'claude-sonnet-4-5', prompt => PROMPT,
    response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING), a_acompanhar STRING)), GENERATED_AT = current_timestamp()
where BRIEF:titulo is null;
update REN_BRIEFS set BRIEF = AI_COMPLETE(model => 'claude-sonnet-4-5', prompt => PROMPT,
    response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING), a_acompanhar STRING)), GENERATED_AT = current_timestamp()
where BRIEF:titulo is null;

create or replace view REN_BRIEFS_CHECK as
select SCOPE, REN_UNGROUNDED(BRIEF:titulo::string || ' ' || array_to_string(BRIEF:pontos, ' ') || ' ' || BRIEF:a_acompanhar::string, FACTS) BAD
from REN_BRIEFS;

update REN_BRIEFS b set
  BRIEF = coalesce(AI_COMPLETE(model => 'claude-sonnet-4-5',
    prompt => b.PROMPT || '\nNa versão anterior escreveste números que não estão nos factos, com zeros à direita ou sem o espaço nos milhares: ' || array_to_string(c.BAD, '; ')
      || '. Reescreve usando só valores exatos dos factos, escritos como em Portugal (4 254; 98,3).',
    response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING), a_acompanhar STRING)), b.BRIEF),
  RETRIES = 1, GENERATED_AT = current_timestamp()
from REN_BRIEFS_CHECK c
where c.SCOPE = b.SCOPE and array_size(c.BAD) > 0;

update REN_BRIEFS b set
  BRIEF = coalesce(AI_COMPLETE(model => 'claude-sonnet-4-5',
    prompt => b.PROMPT || '\nAs versões anteriores tinham números que não estão nos factos ou mal escritos, por exemplo: ' || array_to_string(c.BAD, '; ')
      || '. Reescreve copiando cada número tal como está nos factos, com espaço nos milhares, sem zeros à direita, sem arredondar e sem fazer contas.',
    response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING), a_acompanhar STRING)), b.BRIEF),
  RETRIES = 2, GENERATED_AT = current_timestamp()
from REN_BRIEFS_CHECK c
where c.SCOPE = b.SCOPE and array_size(c.BAD) > 0;

-- ---------- Why each open alert matters, in one sentence, checked the same way ----------
create or replace table REN_ALERT_AI as
select ALERT_ID, object_construct('titulo', TITLE, 'resumo', SUMMARY, 'acao', ACTION, 'evidencia', EVIDENCE) FACTS,
  'És um analista da REN. Em português de Portugal (nunca do Brasil, ortografia do Acordo de 1990), escreve uma frase, até 230 caracteres, sobre porque é que este alerta importa para a REN. '
    || 'A REN opera as redes de transporte e gere o sistema elétrico e de gás; não compra nem vende energia. Liga a consequência a esse papel, sem exagerar riscos. '
    || 'Cada número tem de estar no alerta, escrito como em Portugal (vírgula decimal, espaço nos milhares, sem zeros à direita); não calcules números novos. Não repitas o título. Não inventes causas. Sem primeira pessoa do singular.\nAlerta (JSON):\n'
    || REN_FACTS_TEXT(FACTS) PROMPT,
  AI_COMPLETE(model => 'claude-sonnet-4-5', prompt => PROMPT, response_format => TYPE OBJECT(porque_importa STRING)) R,
  0 RETRIES, current_timestamp() GENERATED_AT
from REN_ALERTS where IS_OPEN;

update REN_ALERT_AI set R = AI_COMPLETE(model => 'claude-sonnet-4-5', prompt => PROMPT, response_format => TYPE OBJECT(porque_importa STRING)), GENERATED_AT = current_timestamp()
where R:porque_importa is null;
update REN_ALERT_AI set R = AI_COMPLETE(model => 'claude-sonnet-4-5', prompt => PROMPT, response_format => TYPE OBJECT(porque_importa STRING)), GENERATED_AT = current_timestamp()
where R:porque_importa is null;

update REN_ALERT_AI a set
  R = coalesce(AI_COMPLETE(model => 'claude-sonnet-4-5',
    prompt => a.PROMPT || '\nNa versão anterior escreveste números que não estão no alerta ou mal escritos (zeros à direita, sem espaço nos milhares): ' || array_to_string(REN_UNGROUNDED(a.R:porque_importa::string, a.FACTS), '; ')
      || '. Reescreve com os números exatos do alerta, escritos como em Portugal (4 254; 98,3), ou sem eles.',
    response_format => TYPE OBJECT(porque_importa STRING)), a.R),
  RETRIES = 1, GENERATED_AT = current_timestamp()
where array_size(REN_UNGROUNDED(a.R:porque_importa::string, a.FACTS)) > 0;

-- ---------- Eletricidade: the facts of each page and a short Cortex AI reading, checked the same way ----------
-- One row per portal page («area/tab»). The readings follow the brief rules: every number must be in the page's facts.
create or replace table REN_PAGE_FACTS (ROUTE string, FACTS variant, SOURCES array);

-- Operação do sistema · Balanço diário: the last published day
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
d as (select * from CORE.REN_ELEC_BALANCE_DAILY where DAY = (select DIA from p)),
ref as (
  select percentile_cont(0.95) within group (order by PEAK_MW) P95, max(PEAK_MW) MAX_MW, max_by(DAY, PEAK_MW) MAX_DAY
  from CORE.REN_ELEC_PEAK_DAILY where DAY > dateadd(day, -365, (select DIA from p))
),
pk as (select DAY, FORECAST, UPPER_BOUND from ML.REN_PEAK_FC order by FORECAST desc limit 1),
rec as (select RECORD_MW, RECORD_DAY, RECORD_AT from CORE.REN_ELEC_RECORDS where TYPE = 'CONSUMO'),
m as (select MAPE_PCT, COVERAGE_PCT from ML.REN_MODELS where MODEL = 'REN_PEAK_FORECAST')
select 'operacao-eletrica/balanco-diario', object_construct(
  'dia_texto', REN_DIA_SEMANA((select DIA from p)) || ', ' || REN_DIA((select DIA from p)), 'ano', (select ANO from p),
  'consumo_gwh', (select GWH from d where TYPE = 'CONSUMO'),
  'consumo_ponta_mw', (select PEAK_MW from d where TYPE = 'CONSUMO'), 'consumo_ponta_hora', (select PEAK_AT from d where TYPE = 'CONSUMO'),
  'consumo_dia_equivalente_ano_anterior_gwh', (select EQ_DAY_GWH from d where TYPE = 'CONSUMO'),
  'dia_equivalente_ano_anterior_texto', REN_DIA(dateadd(day, -364, (select DIA from p))) || ' de ' || year(dateadd(day, -364, (select DIA from p))),
  'consumo_acumulado_mes_gwh', (select MTD_GWH from d where TYPE = 'CONSUMO'),
  'consumo_acumulado_mes_var_pct', (select round(100 * (MTD_GWH / nullif(MTD_PREV_GWH, 0) - 1), 1) from d where TYPE = 'CONSUMO'),
  'producao_total_ponta_propria_mw', (select PEAK_MW from d where TYPE = 'PRODUCAO_TOTAL'),
  'producao_renovavel_ponta_propria_mw', (select PEAK_MW from d where TYPE = 'PRODUCAO_RENOVAVEL'), 'producao_renovavel_ponta_propria_hora', (select PEAK_AT from d where TYPE = 'PRODUCAO_RENOVAVEL'),
  'hidrica_gwh', (select GWH from d where TYPE = 'HIDRICA'), 'hidrica_ponta_propria_mw', (select PEAK_MW from d where TYPE = 'HIDRICA'),
  'bombagem_consumo_gwh', (select GWH from d where TYPE = 'CONSUMO_BOMBAGEM'), 'bombagem_ponta_mw', (select PEAK_MW from d where TYPE = 'CONSUMO_BOMBAGEM'),
  'bombagem_ponta_hora', (select PEAK_AT from d where TYPE = 'CONSUMO_BOMBAGEM'),
  'producao_bombagem_gwh', (select GWH from d where TYPE = 'PRODUCAO_BOMBAGEM'),
  'baterias_injecao_ponta_mw', (select PEAK_MW from d where TYPE = 'INJECAO_BATERIAS'),
  'saldo_importador_gwh', (select GWH from d where TYPE = 'SALDO_IMPORTADOR'), 'saldo_importador_ponta_mw', (select PEAK_MW from d where TYPE = 'SALDO_IMPORTADOR'),
  'ponta_prevista_14d_mw', (select FORECAST from pk), 'ponta_prevista_14d_dia_texto', REN_DIA_SEMANA((select DAY from pk)) || ', ' || REN_DIA((select DAY from pk)),
  'ponta_percentil_95_365d_mw', round((select P95 from ref)),
  -- The 365-day maximum only when it is not the all-time record (otherwise the two facts say the same thing).
  'ponta_maxima_365d_mw', iff((select MAX_MW from ref) = (select RECORD_MW from rec), null, (select MAX_MW from ref)),
  'ponta_maxima_365d_dia_texto', iff((select MAX_MW from ref) = (select RECORD_MW from rec), null, REN_DIA((select MAX_DAY from ref)) || ' de ' || year((select MAX_DAY from ref))),
  'ponta_historica_mw', (select RECORD_MW from rec), 'ponta_historica_dia_texto', REN_DIA((select RECORD_DAY from rec)) || ' de ' || year((select RECORD_DAY from rec)), 'ponta_historica_hora', (select RECORD_AT from rec),
  'modelo_ponta_erro_mape_pct', (select MAPE_PCT from m), 'modelo_ponta_cobertura_80_pct', (select COVERAGE_PCT from m)
), array_construct('CORE.REN_ELEC_BALANCE_DAILY', 'CORE.REN_ELEC_PEAK_DAILY', 'CORE.REN_ELEC_RECORDS', 'ML.REN_PEAK_FC', 'ML.REN_MODELS');

-- Operação do sistema · Balanço mensal: the last complete month, against the same month and year to date of the year before
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
m as (select * from CORE.REN_ELEC_BALANCE_MONTHLY where MONTH = (select MES from p)),
coal as (select max(MONTH) LAST_M from CORE.REN_ELEC_BALANCE_MONTHLY where TYPE = 'CARVAO' and GWH > 0)
select 'operacao-eletrica/balanco-mensal', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)), 'mes_ano_anterior_texto', REN_MES_TEXTO(dateadd(year, -1, (select MES from p))),
  'consumo_gwh', (select GWH from m where TYPE = 'CONSUMO'), 'consumo_ponta_mw', (select PEAK_MW from m where TYPE = 'CONSUMO'),
  'consumo_ponta_dia_hora', (select PEAK_AT from m where TYPE = 'CONSUMO'),
  'consumo_acumulado_ano_gwh', (select YTD_GWH from m where TYPE = 'CONSUMO'), 'consumo_acumulado_ano_anterior_gwh', (select PREV_YTD_GWH from m where TYPE = 'CONSUMO'),
  'producao_total_gwh', (select GWH from m where TYPE = 'PRODUCAO_TOTAL'), 'producao_total_ponta_mw', (select PEAK_MW from m where TYPE = 'PRODUCAO_TOTAL'),
  'producao_renovavel_gwh', (select GWH from m where TYPE = 'PRODUCAO_RENOVAVEL'),
  'producao_renovavel_pct_da_producao_nacional', (select round(100 * r.GWH / nullif(t.GWH, 0), 1) from m r join m t on t.TYPE = 'PRODUCAO_TOTAL' where r.TYPE = 'PRODUCAO_RENOVAVEL'),
  'producao_renovavel_var_pct', (select round(100 * (GWH / nullif(PREV_GWH, 0) - 1), 1) from m where TYPE = 'PRODUCAO_RENOVAVEL'),
  'gas_natural_gwh', (select GWH from m where TYPE = 'GAS_NATURAL'), 'gas_natural_var_pct', (select round(100 * (GWH / nullif(PREV_GWH, 0) - 1), 1) from m where TYPE = 'GAS_NATURAL'),
  'ciclo_combinado_gwh', (select GWH from m where TYPE = 'GAS_NATURAL_CICLO_COMBINADO'),
  'consumo_bombagem_gwh', (select GWH from m where TYPE = 'CONSUMO_BOMBAGEM'), 'producao_bombagem_gwh', (select GWH from m where TYPE = 'PRODUCAO_BOMBAGEM'),
  'consumo_bombagem_var_pct', (select round(100 * (GWH / nullif(PREV_GWH, 0) - 1), 1) from m where TYPE = 'CONSUMO_BOMBAGEM'),
  'baterias_injecao_gwh', (select GWH from m where TYPE = 'INJECAO_BATERIAS'), 'baterias_injecao_ano_anterior_gwh', (select PREV_GWH from m where TYPE = 'INJECAO_BATERIAS'),
  'importacao_comercial_gwh', (select GWH from m where TYPE = 'IMPORTACAO'), 'exportacao_comercial_gwh', (select GWH from m where TYPE = 'EXPORTACAO'),
  'saldo_importador_acumulado_ano_gwh', (select YTD_GWH from m where TYPE = 'SALDO_IMPORTADOR'),
  'saldo_importador_acumulado_ano_anterior_gwh', (select PREV_YTD_GWH from m where TYPE = 'SALDO_IMPORTADOR'),
  'ultimo_mes_com_carvao_texto', REN_MES_TEXTO((select LAST_M from coal)),
  'carvao_2015_gwh', (select sum(GWH) from CORE.REN_ELEC_BALANCE_MONTHLY where TYPE = 'CARVAO' and year(MONTH) = 2015)
), array_construct('CORE.REN_ELEC_BALANCE_MONTHLY', 'CORE.REN_ELEC_PEAKS_DAILY');

-- Operação do sistema · Evolução do consumo
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
c as (select * from CORE.REN_ELEC_CONSUMO_MENSAL where MONTH = (select MES from p)),
y as (select year(MONTH) Y, sum(CONSUMO_GWH) G from CORE.REN_ELEC_MONTHLY where year(MONTH) < (select ANO from p) group by 1 having count(*) = 12),
s23 as (select GWH_PER_HDD from CORE.REN_ELEC_TEMP_SENSITIVITY where YEAR = 2023),
s26 as (select GWH_PER_HDD from CORE.REN_ELEC_TEMP_SENSITIVITY where YEAR = (select ANO from p)),
pr as (select HORA, max(iff(YEAR = 2023, CONSUMO_MW, null)) A, max(iff(YEAR = (select ANO from p), CONSUMO_MW, null)) B from CORE.REN_ELEC_PROFILE_HOURLY group by HORA)
select 'operacao-eletrica/consumo', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)),
  'consumo_var_12_meses_pct', (select VAR_12M_PCT from c), 'consumo_var_12_meses_corrigida_pct', (select VAR_12M_CTWD_PCT from c),
  'consumo_var_acumulada_pct', (select VAR_ANO_PCT from c), 'consumo_var_acumulada_corrigida_pct', (select VAR_ANO_CTWD_PCT from c),
  -- Whole calendar years since 2011: a record of the annual total, not of the year to date.
  'ano_de_maior_consumo_anual_desde_2011', (select max_by(Y, G) from y), 'maior_consumo_anual_desde_2011_gwh', (select max(G) from y),
  'ano_de_menor_consumo_anual_desde_2011', (select min_by(Y, G) from y), 'menor_consumo_anual_desde_2011_gwh', (select min(G) from y),
  'gwh_por_grau_dia_aquecimento_2023', (select GWH_PER_HDD from s23), 'gwh_por_grau_dia_aquecimento_ano', (select GWH_PER_HDD from s26),
  'consumo_medio_13h_primavera_2023_mw', (select A from pr where HORA = 13), 'consumo_medio_13h_primavera_ano_mw', (select B from pr where HORA = 13),
  'consumo_medio_13h_primavera_var_desde_2023_pct', (select round(100 * (B / A - 1), 1) from pr where HORA = 13),
  'consumo_medio_21h_primavera_2023_mw', (select A from pr where HORA = 21), 'consumo_medio_21h_primavera_ano_mw', (select B from pr where HORA = 21),
  'consumo_medio_21h_primavera_var_desde_2023_pct', (select round(100 * (B / A - 1), 1) from pr where HORA = 21)
), array_construct('CORE.REN_ELEC_CONSUMO_MENSAL', 'CORE.REN_ELEC_MONTHLY', 'CORE.REN_ELEC_TEMP_SENSITIVITY', 'CORE.REN_ELEC_PROFILE_HOURLY');

-- Operação do sistema · Regimes de produção
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
cap as (select TECH, MW from CORE.REN_CAPACITY_MONTHLY where MONTH = (select MES from p)),
cap0 as (select TECH, MW from CORE.REN_CAPACITY_MONTHLY where MONTH = '2011-01-01'),
u as (select TYPE, UTIL_PCT from CORE.REN_ELEC_UTILISATION where MONTH = (select MES from p)),
ub as (select TYPE, max(UTIL_PCT) U, max_by(MONTH, UTIL_PCT) M from CORE.REN_ELEC_UTILISATION where year(MONTH) = (select ANO from p) group by TYPE),
r as (select TYPE, RECORD_MW, RECORD_DAY from CORE.REN_ELEC_RECORDS)
select 'operacao-eletrica/regimes', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)),
  'potencia_total_mw', (select MW from cap where TECH = 'PRODUCAO_TOTAL'), 'potencia_total_2011_mw', (select MW from cap0 where TECH = 'PRODUCAO_TOTAL'),
  'potencia_solar_instalada_mw', (select MW from cap where TECH = 'SOLAR'), 'potencia_solar_instalada_2011_mw', (select MW from cap0 where TECH = 'SOLAR'),
  'potencia_solar_aumento_desde_2011_mw', (select MW from cap where TECH = 'SOLAR') - (select MW from cap0 where TECH = 'SOLAR'),
  'potencia_eolica_instalada_mw', (select MW from cap where TECH = 'EOLICA'), 'potencia_eolica_instalada_2011_mw', (select MW from cap0 where TECH = 'EOLICA'),
  'potencia_eolica_aumento_desde_2011_mw', (select MW from cap where TECH = 'EOLICA') - (select MW from cap0 where TECH = 'EOLICA'),
  'potencia_bombagem_mw', (select MW from cap where TECH = 'BOMBAGEM'), 'potencia_bombagem_2011_mw', (select MW from cap0 where TECH = 'BOMBAGEM'),
  'potencia_carvao_2011_mw', (select MW from cap0 where TECH = 'CARVAO'),
  'utilizacao_eolica_mes_pct', (select UTIL_PCT from u where TYPE = 'EOLICA'), 'utilizacao_solar_mes_pct', (select UTIL_PCT from u where TYPE = 'SOLAR'),
  'utilizacao_eolica_melhor_mes_pct', (select U from ub where TYPE = 'EOLICA'), 'utilizacao_eolica_melhor_mes_texto', REN_MES_TEXTO((select M from ub where TYPE = 'EOLICA')),
  'utilizacao_solar_melhor_mes_pct', (select U from ub where TYPE = 'SOLAR'), 'utilizacao_solar_melhor_mes_texto', REN_MES_TEXTO((select M from ub where TYPE = 'SOLAR')),
  'ponta_historica_solar_mw', (select RECORD_MW from r where TYPE = 'SOLAR'), 'ponta_historica_solar_dia_texto', REN_DIA((select RECORD_DAY from r where TYPE = 'SOLAR')) || ' de ' || year((select RECORD_DAY from r where TYPE = 'SOLAR')),
  'ponta_historica_eolica_mw', (select RECORD_MW from r where TYPE = 'EOLICA'), 'ponta_historica_eolica_dia_texto', REN_DIA((select RECORD_DAY from r where TYPE = 'EOLICA')) || ' de ' || year((select RECORD_DAY from r where TYPE = 'EOLICA'))
), array_construct('CORE.REN_CAPACITY_MONTHLY', 'CORE.REN_ELEC_UTILISATION', 'CORE.REN_ELEC_RECORDS');

-- Mercado e interligações · Preços de mercado
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
s as (select * from CORE.REN_PRICE_MONTHLY_STATS where MONTH = (select MES from p)),
pm as (select * from CORE.REN_PRICE_MONTHLY where MONTH = (select MES from p)),
ytd as (select sum(HOURS_ZERO_OR_LESS) Z, sum(HOURS_NEGATIVE) NG, sum(HOURS_200_PLUS) H200 from CORE.REN_PRICE_MONTHLY_STATS where year(MONTH) = (select ANO from p) and MONTH <= (select MES from p)),
ytd1 as (select sum(HOURS_ZERO_OR_LESS) Z, sum(HOURS_200_PLUS) H200 from CORE.REN_PRICE_MONTHLY_STATS where year(MONTH) = (select ANO from p) - 1 and month(MONTH) <= month((select MES from p))),
hp as (select HORA, PT_AVG, PCT_ZERO_OR_LESS from CORE.REN_PRICE_HOURLY_PROFILE where YEAR = (select ANO from p)),
-- The year's highest market period in Portugal, with every period that reached it (ties are listed, not picked).
qh as (select DAY, EUR_MWH from CORE.REN_PRICE_QH where ZONE = 'PT' and year(DAY) = (select ANO from p) and DAY <= last_day((select MES from p))),
top as (select DAY from qh where EUR_MWH = (select max(EUR_MWH) from qh)),
drv as (select regr_slope(PT_AVG, RENOVAVEL_PCT) SL, regr_r2(PT_AVG, RENOVAVEL_PCT) R2 from CORE.REN_PRICE_DRIVERS_DAILY where year(DAY) = (select ANO from p))
select 'mercado-eletrico/precos', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)), 'ano', (select ANO from p), 'ano_anterior', (select ANO from p) - 1,
  'periodo_das_horas_texto', 'janeiro a ' || REN_MES_TEXTO((select MES from p)),
  'preco_medio_mes_publicado_pela_ren_eur_mwh', (select PT_AVG from pm), 'preco_ponderado_pelo_consumo_mes_calculado_eur_mwh', (select PT_WEIGHTED from s),
  -- Quarter-hour prices: the hours are counted in quarters (923,5), never rounded, so the page and the agent agree.
  'horas_preco_nulo_ou_negativo_ano', (select Z from ytd), 'horas_preco_negativo_ano', (select NG from ytd),
  'horas_preco_nulo_ou_negativo_mesmo_periodo_ano_anterior', (select Z from ytd1),
  'horas_preco_200_ou_mais_ano', (select H200 from ytd), 'horas_preco_200_ou_mais_mesmo_periodo_ano_anterior', (select H200 from ytd1),
  'preco_maximo_ano_eur_mwh', (select max(EUR_MWH) from qh), 'preco_maximo_ano_periodos_n', (select count(*) from top),
  'preco_maximo_ano_dias_texto', (select regexp_replace(listagg(D::string, ', ') within group (order by D), ', ([0-9]+)$', ' e \\1') || ' de ' || REN_MES_TEXTO(min(M))
      from (select distinct day(DAY) D, date_trunc(month, DAY) M from top) having count(distinct M) = 1),
  'hora_do_dia_mais_barata_em_media', (select min_by(HORA, PT_AVG) from hp), 'preco_medio_hora_mais_barata_eur_mwh', round((select min(PT_AVG) from hp), 2),
  'pct_preco_nulo_ou_negativo_hora_mais_barata', (select min_by(PCT_ZERO_OR_LESS, PT_AVG) from hp),
  'hora_do_dia_mais_cara_em_media', (select max_by(HORA, PT_AVG) from hp), 'preco_medio_hora_mais_cara_eur_mwh', round((select max(PT_AVG) from hp), 2),
  'variacao_preco_por_ponto_renovavel_eur_mwh', round((select SL from drv), 2), 'r2_preco_renovavel', round((select R2 from drv), 2)
), array_construct('CORE.REN_PRICE_MONTHLY', 'CORE.REN_PRICE_MONTHLY_STATS', 'CORE.REN_PRICE_HOURLY_PROFILE', 'CORE.REN_PRICE_QH', 'CORE.REN_PRICE_DRIVERS_DAILY');

-- Mercado e interligações · Interligações com Espanha
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
pm as (select * from CORE.REN_PRICE_MONTHLY where MONTH = (select MES from p)),
low as (select MONTH, CAP_IMPORT_MW from CORE.REN_PRICE_MONTHLY where year(MONTH) >= 2023 order by CAP_IMPORT_MW limit 1),
hp as (select HORA, IMPORT_MW, EXPORT_MW from CORE.REN_EXCHANGE_HOURLY_PROFILE where YEAR = (select ANO from p))
select 'mercado-eletrico/interligacoes', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)),
  'capacidade_importacao_2015_media_mw', (select round(avg(CAP_IMPORT_MW)) from CORE.REN_PRICE_MONTHLY where year(MONTH) = 2015),
  'capacidade_importacao_minima_mw', (select CAP_IMPORT_MW from low), 'capacidade_importacao_minima_mes_texto', REN_MES_TEXTO((select MONTH from low)),
  'separacao_mercado_mes_pct', (select SPLIT_PCT from pm),
  -- The hours come from the profile itself: average physical flows by hour of day (Lisbon time) this year.
  'periodo_das_medias_por_hora_texto', (select '1 de janeiro a ' || REN_DIA(max(DAY)) || ' de ' || year(max(DAY)) from CORE.REN_ELEC_QH_WIDE where year(DAY) = (select ANO from p)),
  'hora_maior_importacao_media', (select max_by(HORA, IMPORT_MW) from hp), 'importacao_media_maxima_mw', (select round(max(IMPORT_MW)) from hp),
  'hora_maior_exportacao_media', (select max_by(HORA, EXPORT_MW) from hp), 'exportacao_media_maxima_mw', (select round(max(EXPORT_MW)) from hp),
  'horas_do_dia_exportadoras_em_media', (select listagg(HORA || 'h', ', ') within group (order by HORA) from hp where EXPORT_MW > IMPORT_MW),
  'horas_do_dia_exportadoras_em_media_n', (select count_if(EXPORT_MW > IMPORT_MW) from hp),
  'linhas_interligacao', (select count(*) from CORE.REN_INTERCONNECTION_LINES),
  'saldo_importador_2025_gwh', (select sum(GWH) from CORE.REN_ELEC_BALANCE_MONTHLY where TYPE = 'SALDO_IMPORTADOR' and year(MONTH) = 2025),
  'aumento_capacidade_nova_linha_mw', 1000, 'nova_linha_inaugurada_texto', '2 de julho de 2026', 'minimo_cimeira_iberica_mw', 3000,
  'capacidade_importacao_media_2025_publicada_mw', (select VALOR from CORE.REN_INTERCONNECTION_FACTS where NOME = 'Capacidade comercial média de importação em 2025 (dias úteis)'),
  'capacidade_exportacao_media_2025_publicada_mw', (select VALOR from CORE.REN_INTERCONNECTION_FACTS where NOME = 'Capacidade comercial média de exportação em 2025'),
  'pct_tempo_exportador_365d', (select round(avg(PCT_QH_EXPORTING)) from CORE.REN_EXCHANGE_DAILY where DAY > dateadd(day, -365, (select DIA from p)) and DAY <= (select DIA from p)),
  'linhas_interligacao_400kv', (select count_if(KV = 400) from CORE.REN_INTERCONNECTION_LINES), 'linhas_interligacao_220kv', (select count_if(KV = 220) from CORE.REN_INTERCONNECTION_LINES)
), array_construct('CORE.REN_PRICE_MONTHLY', 'CORE.REN_EXCHANGE_HOURLY_PROFILE', 'CORE.REN_INTERCONNECTION_LINES', 'CORE.REN_INTERCONNECTION_FACTS');

-- Mercado e interligações · Serviços de sistema
insert into REN_PAGE_FACTS
with b as (select * from CORE.REN_SYSTEM_SERVICES_BALANCING),
f as (select NOME, VALOR from CORE.REN_SYSTEM_SERVICES_FACTS)
select 'mercado-eletrico/servicos-sistema', object_construct(
  'custo_servicos_sistema_2025_eur_mwh', (select VALOR from f where NOME like 'Custo médio ponderado%2025'),
  'custo_servicos_sistema_2024_eur_mwh', (select VALOR from f where NOME like 'Custo médio ponderado%2024'),
  'mfrr_2025_subir_gwh', (select SUBIR_GWH from b where PRODUTO = 'mFRR' and YEAR = 2025), 'mfrr_2025_descer_gwh', (select DESCER_GWH from b where PRODUTO = 'mFRR' and YEAR = 2025),
  'mfrr_2025_preco_subir_eur_mwh', (select PRECO_SUBIR from b where PRODUTO = 'mFRR' and YEAR = 2025), 'mfrr_2025_preco_descer_eur_mwh', (select PRECO_DESCER from b where PRODUTO = 'mFRR' and YEAR = 2025),
  'terre_2025_subir_gwh', (select SUBIR_GWH from b where PRODUTO = 'TERRE' and YEAR = 2025), 'terre_2025_descer_gwh', (select DESCER_GWH from b where PRODUTO = 'TERRE' and YEAR = 2025),
  'banda_secundaria_preco_jan_jul_2025_eur_mw_h', (select VALOR from f where NOME like 'Preço médio da banda%'),
  'afrr_cobertura_desvio_pct', (select VALOR from f where NOME like 'Cobertura do desvio%'),
  'plataforma_por_ligar', 'PICASSO', 'plataforma_terre_terminou_a_texto', '30 de dezembro de 2025', 'plataforma_terre_ligada_desde_texto', '29 de setembro de 2020',
  'mfrr_nome', 'reserva de restabelecimento manual (mFRR)', 'terre_nome', 'reserva de substituição (TERRE)'
), array_construct('CORE.REN_SYSTEM_SERVICES_BALANCING', 'CORE.REN_SYSTEM_SERVICES_FACTS', 'CORE.REN_BALANCING_PLATFORMS');

-- Rede de transporte · Linhas e subestações
insert into REN_PAGE_FACTS
with i as (select * from CORE.REN_RNT_INVENTORY), s as (select * from CORE.REN_RNT_SUBSTATIONS where TIPO = 'Subestação')
select 'rede-transporte/ativos', object_construct(
  'km_total_2025', (select KM_TOTAL from i where YEAR = 2025), 'km_total_2021', (select KM_TOTAL from i where YEAR = 2021),
  'km_400_2025', (select KM_400 from i where YEAR = 2025), 'km_400_2021', (select KM_400 from i where YEAR = 2021),
  'km_220_2025', (select KM_220 from i where YEAR = 2025), 'km_150_2025', (select KM_150 from i where YEAR = 2025),
  'subestacoes_2025', (select SUBESTACOES from i where YEAR = 2025), 'postos_2025', (select POSTOS from i where YEAR = 2025),
  'potencia_transformacao_mva_2025', (select MVA from i where YEAR = 2025),
  -- Ties are real (three substations entered service in 1951), so the oldest is a list of names.
  'subestacoes_mais_antigas', (select listagg(NOME, ', ') within group (order by NOME) from s where ANO_ENTRADA = (select min(ANO_ENTRADA) from s)),
  'subestacoes_mais_antigas_ano', (select min(ANO_ENTRADA) from s),
  'subestacoes_mais_antigas_n', (select count(*) from s where ANO_ENTRADA = (select min(ANO_ENTRADA) from s)),
  'maior_subestacao_mva', (select max_by(NOME, TRANSFORMACAO_MVA + AUTOTRANSFORMACAO_MVA) from s),
  'maior_subestacao_mva_valor', (select max(TRANSFORMACAO_MVA + AUTOTRANSFORMACAO_MVA) from s)
), array_construct('CORE.REN_RNT_INVENTORY', 'CORE.REN_RNT_SUBSTATIONS', 'CORE.REN_RNT_LINES');

-- Rede de transporte · Qualidade de serviço
insert into REN_PAGE_FACTS
with q as (select * from CORE.REN_RNT_QOS), s as (select * from CORE.REN_RNT_QOS_SPLIT), a as (select * from CORE.REN_RNT_AVAILABILITY)
select 'rede-transporte/qualidade', object_construct(
  -- The total and its split come from one document (ERSE's 2025 report); REN's own total (605,55) is shown on the page as a discrepancy.
  'tie_2025_total_erse_min', (select round(PROPRIAS + EXCECIONAIS, 2) from s where YEAR = 2025 and INDICADOR = 'TIE_MIN'),
  'tie_2025_causas_proprias_min', (select PROPRIAS from s where YEAR = 2025 and INDICADOR = 'TIE_MIN'),
  'tie_2025_eventos_excecionais_min', (select EXCECIONAIS from s where YEAR = 2025 and INDICADOR = 'TIE_MIN'),
  'enf_2025_total_mwh', (select round(PROPRIAS + EXCECIONAIS, 1) from s where YEAR = 2025 and INDICADOR = 'ENF_MWH'),
  'enf_2025_causas_proprias_mwh', (select PROPRIAS from s where YEAR = 2025 and INDICADOR = 'ENF_MWH'),
  'tie_2024_total_min', (select round(PROPRIAS + EXCECIONAIS, 2) from s where YEAR = 2024 and INDICADOR = 'TIE_MIN'),
  'tie_2023_total_min', (select round(PROPRIAS + EXCECIONAIS, 2) from s where YEAR = 2023 and INDICADOR = 'TIE_MIN'),
  'tie_2023_eventos_excecionais_min', (select EXCECIONAIS from s where YEAR = 2023 and INDICADOR = 'TIE_MIN'),
  'disponibilidade_combinada_2025_pct', (select COMBINADA_PCT from a where YEAR = 2025), 'disponibilidade_combinada_2024_pct', (select COMBINADA_PCT from a where YEAR = 2024),
  'disponibilidade_referencia_pct', (select VALOR from CORE.REN_RNT_QOS_FACTS where NOME like 'Valor de referência%'), 'disponibilidade_linhas_2025_pct', (select LINHAS_PCT from a where YEAR = 2025),
  'disponibilidade_transformadores_2025_pct', (select TRANSFORMADORES_PCT from a where YEAR = 2025),
  'sem_incumprimentos_padroes_individuais_desde', (select VALOR from CORE.REN_RNT_QOS_FACTS where NOME like 'Ano desde o qual%')
), array_construct('CORE.REN_RNT_QOS', 'CORE.REN_RNT_QOS_SPLIT', 'CORE.REN_RNT_AVAILABILITY');

-- Rede de transporte · Incidentes
insert into REN_PAGE_FACTS
with i as (select * from CORE.REN_RNT_INCIDENTS), b as (select * from CORE.REN_RNT_BLACKOUT_FACTS)
select 'rede-transporte/incidentes', object_construct(
  'incidentes_com_impacto_na_rnt_2025', (select TOTAL from i where YEAR = 2025), 'incidentes_com_impacto_na_rnt_2024', (select TOTAL from i where YEAR = 2024),
  'incidentes_2025_com_origem_na_rede_de_muito_alta_tensao', (select ORIGEM_MAT from i where YEAR = 2025),
  'defeitos_100km_2025', (select DEFEITOS_100KM from i where YEAR = 2025), 'defeitos_100km_2024', (select DEFEITOS_100KM from i where YEAR = 2024),
  'causa_principal_2025', (select CAUSA from CORE.REN_RNT_INCIDENT_CAUSES where YEAR = 2025), 'causa_principal_2025_pct_dos_incidentes_com_repercussao_na_rnt', (select PCT from CORE.REN_RNT_INCIDENT_CAUSES where YEAR = 2025),
  'apagao_dia_texto', '28 de abril de 2025', 'apagao_hora_impacto', '11:33', 'apagao_reposicao_completa_hora_segundo_a_erse', '23:22',
  'apagao_enf_mwh', (select VALOR from b where NOME = 'Energia não fornecida na rede de transporte'),
  'apagao_pontos_entrega', (select VALOR from b where NOME = 'Pontos de entrega interrompidos'),
  'apagao_duracao_publicada_pela_entsoe_horas', (select VALOR from b where NOME like 'Horas até%')
), array_construct('CORE.REN_RNT_INCIDENTS', 'CORE.REN_RNT_INCIDENT_CAUSES', 'CORE.REN_RNT_BLACKOUT', 'CORE.REN_RNT_BLACKOUT_FACTS');

-- Rede de transporte · Capacidade de receção
insert into REN_PAGE_FACTS
with c as (select * from CORE.REN_RNT_CAPACITY_COMMITTED), a as (select * from CORE.REN_RNT_CAPACITY_ATTRIBUTABLE)
select 'rede-transporte/capacidade', object_construct(
  'capacidade_ainda_atribuivel_mva', (select sum(MVA) from a),
  -- The five parts of the attributable capacity: each is already inside the total, none is added to it.
  'parte_da_atribuivel_reserva_sines_mva', (select MVA from a where ORD = 2), 'parte_da_atribuivel_com_pdirt_2025_2034_proposto_mva', (select MVA from a where ORD = 5),
  'parte_da_atribuivel_fecho_tapada_outeiro_mva', (select MVA from a where ORD = 4), 'parte_da_atribuivel_pdirt_2022_2031_mva', (select MVA from a where ORD = 3),
  'parte_da_atribuivel_descativacoes_dgeg_mva', (select MVA from a where ORD = 1),
  'parte_da_atribuivel_disponivel_ja_em_2026_mva', (select sum(MVA) from a where HORIZONTE = '2026'),
  -- Annex N, Quadro II: two columns that add up (centros produtores, not UPP/UPAC; and UPP/UPAC).
  'ja_atribuida_por_ligar_centros_produtores_mva', (select sum(ATRIBUIDA_MVA) from c), 'ja_atribuida_por_ligar_upp_upac_mva', (select sum(UPP_UPAC_MVA) from c),
  'ja_atribuida_por_ligar_total_mva', (select sum(ATRIBUIDA_MVA + UPP_UPAC_MVA) from c),
  'instalacoes_com_capacidade_atribuida_por_ligar_n', (select count_if(ATRIBUIDA_MVA + UPP_UPAC_MVA > 0) from c),
  'instalacao_com_mais_capacidade_atribuida_por_ligar', (select max_by(INSTALACAO, ATRIBUIDA_MVA + UPP_UPAC_MVA) from c),
  'instalacao_com_mais_capacidade_atribuida_por_ligar_total_mva', (select max(ATRIBUIDA_MVA + UPP_UPAC_MVA) from c),
  'leilao_2026_armazenamento_capacidade_maxima_mva', (select VALOR from CORE.REN_RNT_AUCTION_FACTS where NOME like '%armazenamento autónomo'),
  'leilao_2026_armazenamento_lotes_mva', (select sum(MVA) from CORE.REN_RNT_AUCTION_LOTS where PROCEDIMENTO = 'Armazenamento autónomo'),
  'leilao_2026_renovavel_armazenamento_capacidade_maxima_mva', (select VALOR from CORE.REN_RNT_AUCTION_FACTS where NOME like '%renováveis com armazenamento'),
  'leilao_2026_renovavel_armazenamento_lotes_mva', (select sum(MVA) from CORE.REN_RNT_AUCTION_LOTS where PROCEDIMENTO = 'Renovável com armazenamento'),
  'leilao_2026_candidaturas_fecham_texto', '22 de dezembro de 2026'
), array_construct('CORE.REN_RNT_CAPACITY_ATTRIBUTABLE', 'CORE.REN_RNT_CAPACITY_COMMITTED', 'CORE.REN_RNT_AUCTION_LOTS', 'CORE.REN_RNT_AUCTION_FACTS');

-- ---------- Gás: the pages of Gestão do sistema de gás ----------
-- The Cockpit already gives the day's and the month's gas consumption, its variation and the LNG and storage levels:
-- these facts leave them out, so each reading starts from what only its page shows.

-- Sistema de gás · Balanço diário: the transmission network's entries and exits on the portal's day
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
b as (select * from CORE.REN_GAS_BALANCE_DAILY where DAY = (select DIA_GAS from p)),
mtd as (select * from CORE.REN_GAS_MTD where DAY = (select DIA_GAS from p)),
e as (select * from CORE.REN_GAS_ENTSOG_DAILY where DAY = (select DIA_GAS from p))
select 'sistema-gas/balanco-diario', object_construct(
  'dia_texto', REN_DIA_SEMANA((select DIA_GAS from p)) || ', ' || REN_DIA((select DIA_GAS from p)), 'ano', year((select DIA_GAS from p)),
  'ano_anterior', year((select DIA_GAS from p)) - 1,
  'entradas_na_rede_gwh', (select ENTRADAS_GWH from b),
  'entradas_terminal_sines_gwh', (select RNTG_ENTRADA_TGNL_GWH from b),
  'entradas_espanha_gwh', (select RNTG_ENTRADA_INTERLIGACOES_GWH from b),
  'entradas_carrico_extracao_gwh', (select RNTG_ENTRADA_ARMAZENAMENTO_GWH from b),
  'saidas_da_rede_gwh', (select SAIDAS_GWH from b),
  'saidas_distribuicao_e_clientes_grms_gwh', (select RNTG_SAIDA_GRMS_GWH from b),
  'saidas_espanha_gwh', (select RNTG_SAIDA_INTERLIGACOES_GWH from b),
  'saidas_carrico_injecao_gwh', (select RNTG_SAIDA_ARMAZENAMENTO_GWH from b),
  'existencias_na_rede_de_transporte_gwh', (select RNTG_EXISTENCIAS_GWH from b),
  'hora_de_maior_consumo_mw', (select PEAK_MW from b),
  'hora_de_maior_consumo_texto', (select 'entre as ' || to_number(left(PEAK_HORA, 2)) || 'h e as ' || mod(to_number(left(PEAK_HORA, 2)) + 1, 24) || 'h' from b),
  'consumo_acumulado_mes_gwh', (select MTD_GWH from mtd), 'consumo_acumulado_mes_ano_anterior_gwh', (select MTD_PREV_GWH from mtd),
  'consumo_acumulado_mes_var_pct', (select round(100 * (MTD_GWH / nullif(MTD_PREV_GWH, 0) - 1), 1) from mtd),
  'capacidade_rececao_sines_gwh_d', (select VALOR from CORE.REN_GAS_PUBLISHED_FACTS where ID = 'SINES_RECECAO'),
  'capacidade_importacao_vip_iberico_gwh_d', (select VALOR from CORE.REN_GAS_PUBLISHED_FACTS where ID = 'VIP_IMPORTACAO'),
  'capacidade_exportacao_vip_iberico_gwh_d', (select VALOR from CORE.REN_GAS_PUBLISHED_FACTS where ID = 'VIP_EXPORTACAO')
), array_construct('CORE.REN_GAS_BALANCE_DAILY', 'CORE.REN_GAS_HOURLY', 'CORE.REN_GAS_ENTSOG_DAILY', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- Sistema de gás · Balanço mensal: the last month REN published, against the same month of the year before
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
m as (select * from CORE.REN_GAS_MONTHLY where MONTH = (select MES from p)),
m1 as (select * from CORE.REN_GAS_MONTHLY where MONTH = dateadd(year, -1, (select MES from p))),
-- The year to date as REN's monthly balance table publishes it (V2 this year, V4 the same period a year before).
t as (select * from CORE.REN_GAS_PUBLISHED_MONTHLY where MODEL_ID = 3189 and MONTH = (select MES from p) and LABEL = 'Interligações'),
ytd as (select max(iff(GRUPO = 'SAÍDAS', V2, null)) EXP, max(iff(GRUPO = 'ENTRADAS', V2, null)) IMP from t),
ytd1 as (select max(iff(GRUPO = 'SAÍDAS', V4, null)) EXP, max(iff(GRUPO = 'ENTRADAS', V4, null)) IMP from t),
o as (select * from CORE.REN_GAS_ORIGIN_MONTHLY where MONTH = (select MES from p)),
o0 as (select PCT from CORE.REN_GAS_ORIGIN_MONTHLY where MONTH = '2010-01-01' and ORIGEM = 'Interligações Espanha')
select 'sistema-gas/balanco-mensal', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)), 'mes_ano_anterior_texto', REN_MES_TEXTO(dateadd(year, -1, (select MES from p))), 'ano', (select ANO from p),
  'entradas_na_rede_gwh', (select ENTRADAS_GWH from m), 'entradas_terminal_sines_gwh', (select ENTRADA_TGNL_GWH from m),
  'entradas_espanha_gwh', (select ENTRADA_INTERLIGACOES_GWH from m), 'entradas_carrico_extracao_gwh', (select ENTRADA_ARMAZENAMENTO_GWH from m),
  'saidas_espanha_gwh', (select SAIDA_INTERLIGACOES_GWH from m), 'saidas_espanha_mes_ano_anterior_gwh', (select SAIDA_INTERLIGACOES_GWH from m1),
  'saidas_distribuicao_e_clientes_grms_gwh', (select SAIDA_GRMS_GWH from m),
  'peso_de_sines_nas_entradas_pct_calculado', (select round(100 * ENTRADA_TGNL_GWH / nullif(ENTRADAS_GWH, 0), 1) from m),
  'ponta_do_mes_mw', (select PEAK_MW from m), 'ponta_do_mes_dia_texto', (select REN_DIA(PEAK_DAY) from m),
  'saidas_espanha_acumulado_ano_gwh', (select EXP from ytd), 'saidas_espanha_acumulado_ano_anterior_gwh', (select EXP from ytd1),
  'entradas_espanha_acumulado_ano_gwh', (select IMP from ytd), 'entradas_espanha_acumulado_ano_anterior_gwh', (select IMP from ytd1),
  'aprovisionamento_mes_gwh', (select max(APROVISIONAMENTO_GWH) from o),
  'origem_principal_do_aprovisionamento', (select max_by(ORIGEM, PCT) from o), 'origem_principal_do_aprovisionamento_pct', (select max(PCT) from o),
  'origens_do_aprovisionamento_n', (select count(*) from o),
  'pct_espanha_no_aprovisionamento_janeiro_2010', (select PCT from o0)
), array_construct('CORE.REN_GAS_MONTHLY', 'CORE.REN_GAS_ORIGIN_MONTHLY', 'CORE.REN_GAS_PUBLISHED_MONTHLY');

-- Sistema de gás · Evolução do consumo: REN's variations, the long series, records, temperature and the forecast
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
v as (select * from CORE.REN_GAS_VARIATIONS where MONTH = (select MES from p)),
y as (select * from CORE.REN_GAS_YEARLY where MONTHS = 12),
r as (select * from CORE.REN_GAS_RECORDS),
s as (select * from CORE.REN_GAS_TEMP_SENSITIVITY),
fc as (select DAY, FORECAST from ML.REN_GAS_FC order by FORECAST desc, DAY limit 1),
bt as (select round(avg(APE), 1) MAPE from ML.REN_GAS_BT)
select 'sistema-gas/consumo', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)), 'ano', (select ANO from p),
  'consumo_var_12_meses_pct', (select VAR_12M_PCT from v),
  'consumo_convencional_var_12_meses_pct', (select CONV_VAR_12M_PCT from v), 'consumo_eletrico_var_12_meses_pct', (select ELET_VAR_12M_PCT from v),
  'consumo_ano_completo_mais_recente', (select max(YEAR) from y),
  'consumo_ano_completo_mais_recente_gwh', (select CONSUMO_GWH from y where YEAR = (select max(YEAR) from y)),
  'ano_de_maior_consumo_desde_2010', (select max_by(YEAR, CONSUMO_GWH) from y), 'maior_consumo_anual_desde_2010_gwh', (select max(CONSUMO_GWH) from y),
  'ano_de_menor_consumo_desde_2010', (select min_by(YEAR, CONSUMO_GWH) from y), 'menor_consumo_anual_desde_2010_gwh', (select min(CONSUMO_GWH) from y),
  'dia_de_maior_consumo_desde_2010_gwh', (select VALUE from r where KIND = 'CONSUMO_DIA'),
  'dia_de_maior_consumo_desde_2010_texto', (select listagg(REN_DIA(to_date(f.value::string)) || ' de ' || year(to_date(f.value::string)), ' e ') from r, lateral flatten(split(r.DAYS, ',')) f where r.KIND = 'CONSUMO_DIA'),
  'hora_de_maior_consumo_desde_2014_mw', (select VALUE from r where KIND = 'PONTA_HORA'),
  'hora_de_maior_consumo_desde_2014_texto', (select listagg(REN_DIA(to_date(split_part(f.value::string, ' ', 1))) || ' de ' || year(to_date(split_part(f.value::string, ' ', 1)))
      || ', entre as ' || to_number(left(split_part(f.value::string, ' ', 2), 2)) || 'h e as ' || mod(to_number(left(split_part(f.value::string, ' ', 2), 2)) + 1, 24) || 'h', ' e ')
    from r, lateral flatten(split(r.DAYS, ',')) f where r.KIND = 'PONTA_HORA'),
  'gwh_por_grau_dia_aquecimento_ano_calculado', (select GWH_PER_HDD from s where YEAR = (select ANO from p)),
  'gwh_por_grau_dia_aquecimento_2010_calculado', (select GWH_PER_HDD from s where YEAR = 2010),
  'gwh_por_grau_dia_aquecimento_minimo_calculado', (select min(GWH_PER_HDD) from s), 'gwh_por_grau_dia_aquecimento_minimo_ano', (select min_by(YEAR, GWH_PER_HDD) from s),
  'gwh_por_grau_dia_aquecimento_maximo_calculado', (select max(GWH_PER_HDD) from s), 'gwh_por_grau_dia_aquecimento_maximo_ano', (select max_by(YEAR, GWH_PER_HDD) from s),
  'previsao_convencional_maior_dia_14d_gwh', (select FORECAST from fc), 'previsao_convencional_maior_dia_14d_texto', (select REN_DIA_SEMANA(DAY) || ', ' || REN_DIA(DAY) from fc),
  'modelo_convencional_erro_backtest_14d_pct', (select MAPE from bt)
), array_construct('CORE.REN_GAS_VARIATIONS', 'CORE.REN_GAS_YEARLY', 'CORE.REN_GAS_RECORDS', 'CORE.REN_GAS_TEMP_SENSITIVITY', 'ML.REN_GAS_FC', 'ML.REN_GAS_BT');

-- Sistema de gás · Mercado: the Portuguese zone of the Iberian gas market and REN's balancing on it
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
m as (select * from CORE.REN_GAS_MARKET_MONTHLY where MONTH = (select MES from p)),
ytd as (select sum(TOTAL_MWH) V from CORE.REN_GAS_MARKET_MONTHLY where year(MONTH) = (select ANO from p) and MONTH <= (select MES from p)),
ytd1 as (select sum(TOTAL_MWH) V from CORE.REN_GAS_MARKET_MONTHLY where year(MONTH) = (select ANO from p) - 1 and month(MONTH) <= month((select MES from p))),
yr as (select avg(PT_EUR_MWH) GAS, avg(ELEC_PT_EUR_MWH) EL, corr(PT_EUR_MWH, ELEC_PT_EUR_MWH) R
       from CORE.REN_GAS_MARKET_MONTHLY where MONTH >= '2021-03-01' and MONTH <= (select MES from p)),
pk as (select max(PT_EUR_MWH) MX, max_by(MONTH, PT_EUR_MWH) MXM from CORE.REN_GAS_MARKET_MONTHLY where MONTH <= (select MES from p)),
pf as (select * from CORE.REN_GAS_PUBLISHED_FACTS)
select 'sistema-gas/mercado', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)), 'ano', (select ANO from p), 'periodo_acumulado_texto', 'janeiro a ' || REN_MES_TEXTO((select MES from p)),
  'preco_medio_gas_portugal_mes_eur_mwh', (select PT_EUR_MWH from m), 'preco_medio_gas_espanha_mes_eur_mwh', (select ES_EUR_MWH from m),
  'preco_medio_eletricidade_portugal_mes_eur_mwh', (select ELEC_PT_EUR_MWH from m),
  'preco_mensal_mais_alto_gas_portugal_eur_mwh', (select MX from pk), 'preco_mensal_mais_alto_gas_portugal_mes_texto', (select REN_MES_TEXTO(MXM) from pk),
  'correlacao_mensal_preco_gas_eletricidade_desde_marco_2021_calculada', (select round(R, 2) from yr),
  'gas_transacionado_portugal_acumulado_ano_mwh', (select round(V) from ytd), 'gas_transacionado_portugal_acumulado_ano_anterior_mwh', (select round(V) from ytd1),
  'dias_do_mes_com_negociacao_do_produto_diario', (select DIAS_COM_NEGOCIACAO_DIARIA from m),
  'gas_transacionado_mibgas_2025_publicado_pela_ren_mwh', (select VALOR from pf where ID = 'MIBGAS_VOLUME_2025'),
  'agentes_inscritos_mibgas_fim_2025', (select VALOR from pf where ID = 'MIBGAS_AGENTES_2025'),
  'acoes_de_compensacao_compra_2025_n', (select VALOR from pf where ID = 'COMPENSACAO_COMPRA_N'), 'acoes_de_compensacao_compra_2025_mwh', (select VALOR from pf where ID = 'COMPENSACAO_COMPRA_MWH'),
  'acoes_de_compensacao_venda_2025_n', (select VALOR from pf where ID = 'COMPENSACAO_VENDA_N'), 'acoes_de_compensacao_venda_2025_mwh', (select VALOR from pf where ID = 'COMPENSACAO_VENDA_MWH'),
  'capacidade_interligacao_importacao_gwh_d', (select VALOR from pf where ID = 'VIP_IMPORTACAO'), 'capacidade_interligacao_exportacao_gwh_d', (select VALOR from pf where ID = 'VIP_EXPORTACAO')
), array_construct('CORE.REN_GAS_MARKET_MONTHLY', 'CORE.REN_GAS_MARKET_DAILY', 'CORE.REN_GAS_PUBLISHED_FACTS', 'RAW.REN_MIBGAS_TRADES');

-- ---------- Gás: Terminal de GNL de Sines and Armazenamento do Carriço ----------
-- The Cockpit gives today's LNG and Carriço levels and the coverage days: these facts leave them out. "Year to date" is
-- January to the last month REN closed, as REN's monthly tables print it (V2 this year, V4 the same period a year before).

-- Terminal de GNL · Navios e descargas
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
m as (select * from CORE.REN_GNL_MONTHLY where MONTH = (select MES from p)),
t as (select * from CORE.REN_GAS_PUBLISHED_MONTHLY where MODEL_ID = 3190 and MONTH = (select MES from p) and GRUPO = 'ENTRADAS'),
o as (select ORIGEM, sum(GWH) GWH from CORE.REN_GNL_ORIGIN_MONTHLY where year(MONTH) = (select ANO from p) and MONTH <= (select MES from p) group by 1),
l12 as (select sum(NAVIOS) N from CORE.REN_GNL_MONTHLY where MONTH > dateadd(month, -12, (select MES from p)) and MONTH <= (select MES from p)),
tm as (select * from CORE.REN_GNL_TIMES where YEAR = 2025),
pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS)
select 'terminal-gnl/navios', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)), 'ano', (select ANO from p), 'ano_anterior', (select ANO from p) - 1,
  'periodo_texto', 'janeiro a ' || REN_MES_TEXTO((select MES from p)),
  'navios_descarregados_no_ano_n', (select NAVIOS_ANO from m), 'navios_descarregados_no_ano_anterior_n', (select NAVIOS_ANO_ANTERIOR from m),
  'energia_descarregada_no_ano_gwh', (select DESCARGA_ANO_GWH from m), 'energia_descarregada_no_ano_anterior_gwh', (select DESCARGA_ANO_ANTERIOR_GWH from m),
  'energia_descarregada_no_ano_var_pct', (select V6 from t where LABEL = 'Navios'),
  'carga_media_por_navio_no_ano_gwh_calculado', (select round(DESCARGA_ANO_GWH / nullif(NAVIOS_ANO, 0)) from m),
  'navios_descarregados_no_mes_n', (select NAVIOS from m), 'energia_descarregada_no_mes_gwh', (select DESCARGA_GWH from m),
  'origem_principal_no_ano', (select max_by(ORIGEM, GWH) from o), 'origem_principal_no_ano_pct_calculado', (select round(100 * max(GWH) / sum(GWH), 1) from o),
  'origens_no_ano_n', (select count(*) from o),
  'navios_ultimos_12_meses_n', (select N from l12), 'capacidade_rececao_navios_por_ano_n', (select VALOR from pf where ID = 'GNL_NAVIOS_ANO_CAP'),
  'maior_navio_recebido_m3', (select VALOR from pf where ID = 'GNL_NAVIO_MAX'),
  'navios_2025_dados_tecnicos_n', (select VALOR from pf where ID = 'GNL_NAVIOS_2025'), 'energia_descarregada_2025_twh', (select VALOR from pf where ID = 'GNL_DESCARGA_2025'),
  'tempo_medio_de_descarga_2025_texto', (select HHMMSS from tm where INDICADOR like 'Tempo médio efetivo de descarga%'),
  'tempo_medio_de_atraso_de_descarga_2025_texto', (select HHMMSS from tm where INDICADOR like 'Tempo médio de atraso de descarga%')
), array_construct('CORE.REN_GNL_MONTHLY', 'CORE.REN_GNL_ORIGIN_MONTHLY', 'CORE.REN_GNL_TIMES', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- Terminal de GNL · Existências e regaseificação: the send-out against the published capacities, the tanks over the year
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
d as (select * from CORE.REN_GNL_DAILY where DAY <= (select DIA_GAS from p)),
y as (select * from d where year(DAY) = year((select DIA_GAS from p))),
l12 as (select * from d where DAY > dateadd(day, -365, (select DIA_GAS from p))),
pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS)
select 'terminal-gnl/existencias', object_construct(
  'ano', year((select DIA_GAS from p)), 'dia_texto', REN_DIA((select DIA_GAS from p)),
  'maior_emissao_diaria_do_ano_gwh', (select max(EMISSAO_GWH) from y), 'maior_emissao_diaria_do_ano_dia_texto', (select REN_DIA(max_by(DAY, EMISSAO_GWH)) from y),
  'maior_emissao_diaria_2025_relatorio_integrado_gwh', (select VALOR from pf where ID = 'GNL_EMISSAO_MAX_2025'),
  'emissao_media_diaria_365_dias_gwh_calculado', (select round(avg(EMISSAO_GWH)) from l12),
  'uso_medio_da_capacidade_comercial_365_dias_pct_calculado', (select round(100 * avg(EMISSAO_GWH) / (select VALOR from pf where ID = 'GNL_SINES_COMERCIAL'), 1) from l12),
  'dias_acima_de_90_pct_da_capacidade_comercial_365_dias_n', (select count_if(EMISSAO_GWH >= 0.9 * (select VALOR from pf where ID = 'GNL_SINES_COMERCIAL')) from l12),
  'capacidade_comercial_de_sines_gwh_d', (select VALOR from pf where ID = 'GNL_SINES_COMERCIAL'),
  'capacidade_de_rececao_na_rede_gwh_d', (select VALOR from pf where ID = 'SINES_RECECAO'), 'capacidade_de_regaseificacao_instalada_gwh_d', (select VALOR from pf where ID = 'SINES_REGASEIFICACAO'),
  'existencias_medias_do_ano_gwh_calculado', (select round(avg(EXISTENCIAS_GWH)) from y),
  'existencias_minimas_do_ano_gwh', (select min(EXISTENCIAS_GWH) from y), 'existencias_maximas_do_ano_gwh', (select max(EXISTENCIAS_GWH) from y),
  'capacidade_dos_tanques_m3', 390000, 'capacidade_dos_tanques_pdirg_gwh', (select VALOR from pf where ID = 'GNL_TANQUES_PDIRG'),
  'capacidade_dos_tanques_relatorio_integrado_gwh', (select VALOR from pf where ID = 'GNL_TANQUES_RI'),
  'referencia_da_percentagem_do_data_hub_gwh_calculado', (select median(REF_GWH) from l12 where EXISTENCIAS_PCT > 10)
), array_construct('CORE.REN_GNL_DAILY', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- Terminal de GNL · Expedição por cisterna
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
m as (select * from CORE.REN_GNL_MONTHLY where MONTH = (select MES from p)),
t as (select * from CORE.REN_GAS_PUBLISHED_MONTHLY where MODEL_ID = 3190 and MONTH = (select MES from p) and GRUPO = 'SAÍDAS'),
y as (select * from CORE.REN_GNL_YEARLY where MONTHS = 12),
tm as (select * from CORE.REN_GNL_TIMES where YEAR = 2025),
pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS)
select 'terminal-gnl/cisternas', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)), 'ano', (select ANO from p), 'ano_anterior', (select ANO from p) - 1,
  'periodo_texto', 'janeiro a ' || REN_MES_TEXTO((select MES from p)),
  'cisternas_no_ano_n', (select CISTERNAS_ANO from m), 'cisternas_no_ano_anterior_n', (select CISTERNAS_ANO_ANTERIOR from m),
  'cisternas_no_ano_var_pct', (select V6 from t where LABEL = 'Nº Cisternas'),
  'energia_expedida_em_cisternas_no_ano_gwh', (select CISTERNAS_ANO_GWH from m), 'energia_expedida_em_cisternas_no_ano_anterior_gwh', (select CISTERNAS_ANO_ANTERIOR_GWH from m),
  'carga_media_por_cisterna_no_ano_mwh_calculado', (select round(1000 * CISTERNAS_ANO_GWH / nullif(CISTERNAS_ANO, 0)) from m),
  'cisternas_no_mes_n', (select CISTERNAS from m),
  'ano_com_mais_cisternas_desde_2010', (select max_by(YEAR, CISTERNAS) from y), 'cisternas_no_ano_com_mais_n', (select max(CISTERNAS) from y),
  'cisternas_2025_dados_tecnicos_e_erse_n', (select VALOR from pf where ID = 'GNL_CISTERNAS_2025'),
  'cisternas_2025_relatorio_integrado_n', (select VALOR from pf where ID = 'GNL_CISTERNAS_RI_2025'),
  'energia_expedida_em_cisternas_2025_twh', (select VALOR from pf where ID = 'GNL_CISTERNAS_TWH_2025'),
  'energia_expedida_para_a_madeira_2025_twh', (select VALOR from pf where ID = 'GNL_MADEIRA_2025'),
  'enchimentos_com_atraso_2025_pct', (select VALOR from pf where ID = 'GNL_ATRASO_CISTERNAS_2025'),
  'atrasos_por_indisponibilidade_das_baias_2025_pct', (select VALOR from pf where ID = 'GNL_ATRASO_BAIAS_2025'),
  'tempo_medio_de_enchimento_2025_texto', (select HHMMSS from tm where INDICADOR like 'Tempo médio efetivo de enchimento%'),
  'tempo_medio_de_atraso_de_enchimento_2025_texto', (select HHMMSS from tm where INDICADOR like 'Tempo médio de atraso de enchimento%'),
  'baias_de_enchimento_n', (select VALOR from pf where ID = 'GNL_BAIAS')
), array_construct('CORE.REN_GNL_MONTHLY', 'CORE.REN_GNL_YEARLY', 'CORE.REN_GNL_TIMES', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- Armazenamento · Existências: the month's end, the 1 November target and why the Data Hub can show more than 100%
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
m as (select * from CORE.REN_ARM_MONTHLY where MONTH = (select MES from p)),
d as (select * from CORE.REN_ARM_DAILY where DAY <= (select DIA_GAS from p)),
n1 as (select EXISTENCIAS_PCT from d where DAY = date_from_parts(year((select DIA_GAS from p)), 11, 1)),
pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS)
select 'armazenamento/existencias', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)), 'mes_ano_anterior_texto', REN_MES_TEXTO(dateadd(year, -1, (select MES from p))), 'ano', year((select DIA_GAS from p)),
  'existencias_no_fim_do_mes_gwh', (select EXISTENCIAS_GWH from m), 'existencias_no_fim_do_mes_pct', (select EXISTENCIAS_PCT from m),
  'existencias_no_fim_do_mes_ano_anterior_gwh', (select EXISTENCIAS_ANO_ANTERIOR_GWH from m), 'existencias_no_fim_do_mes_ano_anterior_pct', (select EXISTENCIAS_ANO_ANTERIOR_PCT from m),
  'enchimento_a_1_de_novembro_do_ano_pct', (select EXISTENCIAS_PCT from n1),
  'enchimento_a_1_de_novembro_de_2025_pct', (select VALOR from pf where ID = 'ARM_ENCHIMENTO_1NOV_2025'), 'meta_europeia_a_1_de_novembro_pct', (select VALOR from pf where ID = 'ARM_META_UE'),
  'dias_acima_de_100_pct_no_ano_n', (select count_if(EXISTENCIAS_PCT > 100) from d where year(DAY) = year((select DIA_GAS from p))),
  'capacidade_comercial_gwh', (select VALOR from pf where ID = 'ARM_COMERCIAL'), 'capacidade_das_seis_cavidades_gwh', (select VALOR from pf where ID = 'ARM_CAPACIDADE_PDIRG'),
  'maior_existencia_desde_2010_gwh', (select max(EXISTENCIAS_GWH) from d), 'maior_existencia_desde_2010_dia_texto', (select REN_DIA(max_by(DAY, EXISTENCIAS_GWH)) || ' de ' || year(max_by(DAY, EXISTENCIAS_GWH)) from d),
  'existencias_a_31_de_dezembro_de_2025_pct', (select VALOR from pf where ID = 'ARM_31DEZ_2025'), 'dias_de_consumo_a_31_de_dezembro_de_2025_n', (select VALOR from pf where ID = 'ARM_DIAS_CONSUMO')
), array_construct('CORE.REN_ARM_MONTHLY', 'CORE.REN_ARM_DAILY', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- Armazenamento · Injeção e extração
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
m as (select * from CORE.REN_ARM_MONTHLY where MONTH = (select MES from p)),
t as (select * from CORE.REN_GAS_PUBLISHED_MONTHLY where MODEL_ID = 2644 and MONTH = (select MES from p)),
y as (select * from CORE.REN_ARM_DAILY where year(DAY) = year((select DIA_GAS from p)) and DAY <= (select DIA_GAS from p)),
pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS)
select 'armazenamento/injecao-extracao', object_construct(
  'mes_texto', REN_MES_TEXTO((select MES from p)), 'ano', (select ANO from p), 'ano_anterior', (select ANO from p) - 1,
  'periodo_texto', 'janeiro a ' || REN_MES_TEXTO((select MES from p)),
  'injecao_no_ano_gwh', (select INJECAO_ANO_GWH from m), 'injecao_no_ano_anterior_gwh', (select INJECAO_ANO_ANTERIOR_GWH from m), 'injecao_no_ano_var_pct', (select V6 from t where LABEL = 'Injeção'),
  'extracao_no_ano_gwh', (select EXTRACAO_ANO_GWH from m), 'extracao_no_ano_anterior_gwh', (select EXTRACAO_ANO_ANTERIOR_GWH from m), 'extracao_no_ano_var_pct', (select V6 from t where LABEL = 'Extração'),
  'injecao_no_mes_gwh', (select INJECAO_GWH from m), 'extracao_no_mes_gwh', (select EXTRACAO_GWH from m),
  'maior_extracao_diaria_do_ano_gwh', (select max(EXTRACAO_GWH) from y), 'maior_extracao_diaria_do_ano_dia_texto', (select REN_DIA(max_by(DAY, EXTRACAO_GWH)) from y),
  'maior_injecao_diaria_do_ano_gwh', (select max(INJECAO_GWH) from y), 'maior_injecao_diaria_do_ano_dia_texto', (select REN_DIA(max_by(DAY, INJECAO_GWH)) from y),
  'dias_com_injecao_no_ano_n', (select count_if(INJECAO_GWH > 0) from y), 'dias_com_extracao_no_ano_n', (select count_if(EXTRACAO_GWH > 0) from y),
  'capacidade_comercial_de_extracao_gwh_d', (select VALOR from pf where ID = 'ARM_EXTRACAO_COMERCIAL'),
  'capacidade_tecnica_de_extracao_gwh_d', (select VALOR from pf where ID = 'ARM_EXTRACAO_CAP_ALTA'), 'capacidade_de_injecao_gwh_d', (select VALOR from pf where ID = 'ARM_INJECAO_CAP'),
  'injecao_e_extracao_2025_twh', (select VALOR from pf where ID = 'ARM_MOVIMENTOS_2025'), 'injecao_e_extracao_2025_abaixo_de_2024_pct', (select VALOR from pf where ID = 'ARM_MOVIMENTOS_VAR_2025')
), array_construct('CORE.REN_ARM_MONTHLY', 'CORE.REN_ARM_DAILY', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- Armazenamento · Cavidades do Carriço
insert into REN_PAGE_FACTS
with c as (select * from CORE.REN_ARM_CAVITIES),
r as (select * from CORE.REN_GAS_NETWORK_YEARLY),
pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS)
select 'armazenamento/cavidades', object_construct(
  'cavidades_em_operacao_n', (select VALOR from pf where ID = 'ARM_CAVIDADES'),
  'capacidade_das_cavidades_pdirg_gwh', (select VALOR from pf where ID = 'ARM_CAPACIDADE_PDIRG'), 'capacidade_das_cavidades_relatorio_integrado_gwh', (select VALOR from pf where ID = 'ARM_CAPACIDADE_RI'),
  'maior_cavidade', (select max_by(CAVIDADE, GWH) from c), 'maior_cavidade_gwh', (select max(GWH) from c),
  'menor_cavidade', (select min_by(CAVIDADE, GWH) from c), 'menor_cavidade_gwh', (select min(GWH) from c),
  'cavidades_em_2013_n', (select CAVIDADES from r where YEAR = 2013), 'cavidades_em_2014_n', (select CAVIDADES from r where YEAR = 2014),
  'primeiro_ano_com_seis_cavidades', (select min(YEAR) from r where CAVIDADES = 6),
  'volume_em_2013_mm3', (select ARM_MM3 from r where YEAR = 2013), 'volume_no_ultimo_ano_mm3', (select max_by(ARM_MM3, YEAR) from r), 'ultimo_ano_do_quadro', (select max(YEAR) from r),
  'novas_cavidades_n', 2, 'capacidade_adicional_twh', (select VALOR from pf where ID = 'ARM_NOVAS_TWH'), 'capacidade_com_as_novas_cavidades_gwh', (select VALOR from pf where ID = 'ARM_CAPACIDADE_FUTURA'),
  'novas_cavidades_periodo_previsto_texto', '2031-2035', 'prazo_minimo_ate_a_operacao_anos', (select VALOR from pf where ID = 'ARM_NOVAS_PRAZO'),
  'investimento_nas_novas_cavidades_milhoes_eur', (select VALOR from pf where ID = 'ARM_NOVAS_INVESTIMENTO'), 'cushion_gas_por_cavidade_nova_mm3n', (select VALOR from pf where ID = 'ARM_CUSHION')
), array_construct('CORE.REN_ARM_CAVITIES', 'CORE.REN_GAS_NETWORK_YEARLY', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- ---------- Gás: Distribuição (REN Portgás) and Gases renováveis, from the 2025 publications ----------
-- Values from REN's Relatório Integrado, REN Portgás's quality report and PDIRD 2026, ERSE's quality reports, the
-- Despachos that set the network rules and ENTSOG's daily data, all in CORE with their quotes (REN_GAS_PUBLISHED_FACTS).

-- Distribuição · Clientes e consumo
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS),
c as (select * from CORE.REN_DIST_CONCELHOS where YEAR = 2025),
o as (select ORD, PONTOS, rank() over (order by PONTOS desc) R from CORE.REN_DIST_OPERATORS)
select 'distribuicao/clientes', object_construct(
  'ano', 2025, 'concelhos_n', (select VALOR from pf where ID = 'DIST_CONCELHOS'),
  'pontos_de_abastecimento_2025_n', (select VALOR from pf where ID = 'DIST_PONTOS_2025'), 'aumento_liquido_de_pontos_face_ao_fim_de_2024_n', (select VALOR from pf where ID = 'DIST_PONTOS_NOVOS_LIQ'),
  'energia_veiculada_2025_relatorio_integrado_gwh', (select VALOR from pf where ID = 'DIST_GWH_2025'), 'descida_da_energia_veiculada_2025_relatorio_integrado_pct', (select VALOR from pf where ID = 'DIST_GWH_VAR_2025'),
  'energia_veiculada_2025_pdird_gwh', (select VALOR from pf where ID = 'DIST_GWH_PDIRD'),
  'taxa_de_penetracao_pct', (select VALOR from pf where ID = 'DIST_PENETRACAO'),
  'concelho_com_mais_pontos', (select max_by(CONCELHO, PONTOS) from c), 'concelho_com_mais_pontos_n', (select max(PONTOS) from c),
  'concelho_com_mais_energia', (select max_by(CONCELHO, MWH) from c), 'concelho_com_mais_energia_mwh', (select max(MWH) from c),
  'peso_nos_pontos_de_entrega_do_pais_pct_calculado', (select round(100 * max(iff(ORD = 'REN Portgás', PONTOS, 0)) / sum(PONTOS), 1) from o),
  'posicao_entre_os_operadores_por_pontos_n', (select R from o where ORD = 'REN Portgás'), 'operadores_de_distribuicao_n', (select count(*) from o),
  'operador_com_mais_pontos', (select max_by(ORD, PONTOS) from o),
  'media_pressao_gwh', (select VALOR from pf where ID = 'DIST_MP_GWH'), 'media_pressao_pontos_n', (select VALOR from pf where ID = 'DIST_MP_PONTOS'),
  'baixa_pressao_inferior_pontos_n', (select VALOR from pf where ID = 'DIST_BPI_PONTOS'), 'baixa_pressao_inferior_gwh', (select VALOR from pf where ID = 'DIST_BPI_GWH'),
  'baixa_pressao_superior_gwh', (select VALOR from pf where ID = 'DIST_BPS_GWH')
), array_construct('CORE.REN_DIST_CONCELHOS', 'CORE.REN_DIST_OPERATORS', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- Distribuição · Rede e ligações
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS),
k as (select * from CORE.REN_DIST_KPIS),
o as (select ORD, KM, rank() over (order by KM desc) R from CORE.REN_DIST_OPERATORS)
select 'distribuicao/rede', object_construct(
  'ano', 2025, 'extensao_da_rede_2025_km', (select VALOR from pf where ID = 'DIST_KM_2025'),
  'rede_de_baixa_pressao_km', (select VALOR from pf where ID = 'DIST_KM_BP'), 'rede_de_media_pressao_km', (select VALOR from pf where ID = 'DIST_KM_MP'),
  'extensao_da_rede_2024_km', (select VALOR from k where CHAVE = 'KM_REDE' and YEAR = 2024),
  'aumento_da_extensao_da_rede_em_2025_km_calculado', (select a.VALOR - b.VALOR from k a, k b where a.CHAVE = 'KM_REDE' and a.YEAR = 2025 and b.CHAVE = 'KM_REDE' and b.YEAR = 2024),
  'rede_secundaria_construida_2025_km', (select VALOR from pf where ID = 'DIST_KM_SECUNDARIA_2025'), 'ramais_construidos_2025_km', (select VALOR from pf where ID = 'DIST_KM_RAMAIS_2025'),
  'ramais_construidos_2025_n', (select VALOR from pf where ID = 'DIST_RAMAIS_2025'), 'ramais_no_fim_de_2025_n', (select VALOR from k where CHAVE = 'RAMAIS' and YEAR = 2025),
  'novos_pontos_de_abastecimento_2025_n', (select VALOR from pf where ID = 'DIST_PONTOS_NOVOS'),
  'investimento_pdird_2027_2031_milhoes_eur', (select VALOR from pf where ID = 'DIST_PDIRD_INVESTIMENTO'), 'acrescimo_face_ao_pdird_2024_pct', (select VALOR from pf where ID = 'DIST_PDIRD_ACRESCIMO'),
  'peso_na_rede_de_distribuicao_do_pais_pct_calculado', (select round(100 * max(iff(ORD = 'REN Portgás', KM, 0)) / sum(KM), 1) from o),
  'posicao_entre_os_operadores_por_km_n', (select R from o where ORD = 'REN Portgás'),
  'roturas_2025_n', (select VALOR from k where CHAVE = 'ROTURAS' and YEAR = 2025), 'roturas_2024_n', (select VALOR from k where CHAVE = 'ROTURAS' and YEAR = 2024),
  'roturas_por_1000_km_2025_n', (select VALOR from k where CHAVE = 'ROTURAS_POR_1000_KM' and YEAR = 2025),
  'pontos_de_regulacao_e_medida_n', (select VALOR from pf where ID = 'DIST_PRM'), 'ligacoes_a_rede_de_transporte_n', (select VALOR from pf where ID = 'DIST_LIGACOES_RNTG')
), array_construct('CORE.REN_DIST_KPIS', 'CORE.REN_DIST_OPERATORS', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- Distribuição · Contadores e leituras
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS),
r as (select ORD, PCT, rank() over (order by PCT desc) R from CORE.REN_DIST_RANKING where INDICADOR = 'LEITURAS_64_DIAS')
select 'distribuicao/contadores', object_construct(
  'ano', 2025, 'frequencia_de_leitura_2025_pct', (select VALOR from pf where ID = 'DIST_LEITURAS_PCT'), 'padrao_aplicavel_a_ren_portgas_pct', (select VALOR from pf where ID = 'DIST_LEITURAS_PADRAO'),
  'intervalo_maximo_entre_leituras_dias', (select VALOR from pf where ID = 'DIST_LEITURAS_REGRA'),
  'posicao_entre_os_operadores_n', (select R from r where ORD = 'REN Portgás'), 'operadores_n', (select count(*) from r), 'operador_com_melhor_frequencia', (select max_by(ORD, PCT) from r),
  'leituras_feitas_pela_ren_portgas_n', (select VALOR from pf where ID = 'DIST_LEITURAS_ORD'), 'leituras_comunicadas_por_clientes_n', (select VALOR from pf where ID = 'DIST_LEITURAS_CLIENTES'),
  'leituras_comunicadas_por_clientes_2024_n', (select N from CORE.REN_DIST_READINGS where INDICADOR = 'LEITURAS_CLIENTES' and YEAR = 2024),
  'leituras_ate_64_dias_n', (select VALOR from pf where ID = 'DIST_LEITURAS_64'),
  'contadores_instalados_2025_n', (select VALOR from pf where ID = 'DIST_CONTADORES'), 'contadores_renovados_ao_fim_de_20_anos_segundo_o_relatorio_integrado_n', (select VALOR from pf where ID = 'DIST_CONTADORES_RENOV'),
  'ciclo_de_vida_dos_contadores_segundo_o_pdird_2026_anos', (select VALOR from pf where ID = 'DIST_VIDA_12'), 'contadores_inteligentes_publicados_texto', 'a REN não publica quantos contadores inteligentes instalou'
), array_construct('CORE.REN_DIST_RANKING', 'CORE.REN_DIST_READINGS', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- Distribuição · Emergência e assistência
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS),
k as (select * from CORE.REN_DIST_KPIS),
r as (select ORD, PCT, rank() over (order by PCT desc) R from CORE.REN_DIST_RANKING where INDICADOR = 'EMERGENCIAS_60_MIN'),
ct as (select * from CORE.REN_DIST_CONTINUITY where ORD = 'REN Portgás')
select 'distribuicao/emergencia', object_construct(
  'ano', 2025, 'emergencias_2025_n', (select VALOR from k where CHAVE = 'EMERGENCIAS' and YEAR = 2025), 'emergencias_2024_n', (select VALOR from k where CHAVE = 'EMERGENCIAS' and YEAR = 2024),
  'chegada_ate_60_minutos_2025_pct', (select VALOR from pf where ID = 'DIST_EMERG_60_PCT'), 'chegada_ate_60_minutos_no_conjunto_dos_operadores_pct', (select VALOR from pf where ID = 'DIST_EMERG_NACIONAL'),
  'padrao_da_erse_pct', (select VALOR from pf where ID = 'DIST_EMERG_PADRAO'),
  'posicao_entre_os_operadores_n', (select R from r where ORD = 'REN Portgás'), 'operadores_n', (select count(*) from r),
  'tempo_medio_de_resposta_as_emergencias_2025_min', (select VALOR from k where CHAVE = 'TEMPO_EMERGENCIAS' and YEAR = 2025), 'tempo_medio_de_resposta_as_emergencias_2024_min', (select VALOR from k where CHAVE = 'TEMPO_EMERGENCIAS' and YEAR = 2024),
  'chamadas_para_a_linha_de_emergencia_2025_n', (select VALOR from k where CHAVE = 'CHAMADAS' and YEAR = 2025),
  'interrupcoes_2025_n', (select VALOR from pf where ID = 'DIST_INTERRUPCOES'), 'clientes_interrompidos_2025_n', (select VALOR from pf where ID = 'DIST_CLIENTES_INTERROMPIDOS'),
  'interrupcoes_por_1000_clientes_2025_n', (select NAO_CONTROLAVEL_ACIDENTAL from ct where YEAR = 2025 and INDICADOR = 'INTERRUPCOES_POR_1000_CLIENTES'),
  'minutos_por_interrupcao_2025_min', (select round(NAO_CONTROLAVEL_ACIDENTAL) from ct where YEAR = 2025 and INDICADOR = 'MINUTOS_POR_INTERRUPCAO'),
  'minutos_por_interrupcao_2024_min', (select round(NAO_CONTROLAVEL_ACIDENTAL) from ct where YEAR = 2024 and INDICADOR = 'MINUTOS_POR_INTERRUPCAO'),
  'maior_incidente_clientes_n', (select VALOR from pf where ID = 'DIST_INCIDENTE_CLIENTES'), 'maior_incidente_min', (select VALOR from pf where ID = 'DIST_INCIDENTE_MIN'),
  'maior_incidente_texto', '22 de outubro de 2025, em Paranhos, no Porto',
  'reclamacoes_2025_n', (select VALOR from pf where ID = 'DIST_RECLAMACOES'), 'reclamacoes_respondidas_no_prazo_n', (select VALOR from pf where ID = 'DIST_RECLAMACOES_PRAZO'),
  'reclamacoes_2024_n', (select VALOR from pf where ID = 'DIST_RECLAMACOES_2024'), 'prazo_de_resposta_dias_uteis', (select VALOR from pf where ID = 'DIST_RECLAMACOES_LIMITE')
), array_construct('CORE.REN_DIST_KPIS', 'CORE.REN_DIST_RANKING', 'CORE.REN_DIST_CONTINUITY', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- Gases renováveis · Hidrogénio
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS)
select 'gases-renovaveis/hidrogenio', object_construct(
  'limite_na_rede_de_transporte_pct', (select VALOR from pf where ID = 'H2_LIMITE_RNTG'), 'limite_nas_redes_de_distribuicao_pct', (select VALOR from pf where ID = 'H2_LIMITE_RNDG'),
  'limite_na_mistura_a_injetar_na_distribuicao_pct', (select VALOR from pf where ID = 'H2_TRANSITORIO_RNDG'),
  'quota_do_regulamento_de_2022_revogado_pct', (select VALOR from pf where ID = 'H2_QUOTA_2022'),
  'certificacao_transporte_e_carrico_pct', (select VALOR from pf where ID = 'H2_CERT_RNTG'), 'certificacao_distribuicao_ren_portgas_pct', (select VALOR from pf where ID = 'H2_CERT_RNDG'),
  'custo_de_adaptar_a_10_pct_milhoes_eur', (select VALOR from pf where ID = 'H2_CUSTO_10'),
  'h2_braga_duracao_meses', (select VALOR from pf where ID = 'H2_BRAGA_DURACAO'), 'h2_braga_mistura_maxima_pct', (select VALOR from pf where ID = 'H2_BRAGA_MISTURA'),
  'h2_braga_clientes_n', (select VALOR from pf where ID = 'H2_BRAGA_CLIENTES'), 'h2_braga_aprovacao_texto', '24 de junho de 2025',
  'h2_braga_comissionamento_previsto_texto', 'início de fevereiro de 2026',
  'h2_braga_inicio_da_injecao_texto', 'nenhuma publicação encontrada confirma o início da injeção',
  'injecao_de_gas_renovavel_na_ren_portgas_ate_2025_texto', 'nenhuma',
  'pedidos_de_pronuncia_de_hidrogenio_a_rede_de_transporte_2025_n', (select VALOR from pf where ID = 'PEDIDOS_RNTG_H2'),
  'pedidos_de_informacao_de_hidrogenio_a_ren_portgas_ate_marco_de_2026_n', (select VALOR from pf where ID = 'PEDIDOS_PORTGAS_H2'),
  'projetos_de_hidrogenio_do_primeiro_leilao_n', (select VALOR from pf where ID = 'LEILAO_PROJETOS_H2'),
  'hidrogenio_do_leilao_na_rede_de_transporte_gwh_ano', (select VALOR from pf where ID = 'LEILAO_RNTG_GWH'),
  'hidrogenio_do_leilao_nas_redes_de_distribuicao_gwh_ano', (select VALOR from pf where ID = 'LEILAO_RNDG_GWH'),
  'pureza_minima_do_hidrogenio_injetado_pct', (select VALOR from pf where ID = 'QUAL_H2_PUREZA')
), array_construct('CORE.REN_GAS_PUBLISHED_FACTS', 'CORE.REN_GAS_RENEWABLE_MILESTONES');

-- Gases renováveis · Biometano
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS),
b as (select * from CORE.REN_DIST_RENOVAVEL_CONCELHOS)
select 'gases-renovaveis/biometano', object_construct(
  'peso_nas_entradas_no_sistema_2025_pct', (select VALOR from pf where ID = 'BIO_PESO_2025'), 'primeira_descarga_de_biognl_texto', '4 de novembro de 2025',
  'pedidos_de_informacao_de_biometano_a_ren_portgas_ate_marco_de_2026_n', (select VALOR from pf where ID = 'PEDIDOS_PORTGAS_BIO'), 'pedidos_de_pronuncia_de_biometano_a_rede_de_transporte_2025_n', (select VALOR from pf where ID = 'PEDIDOS_RNTG_BIO'),
  'concelhos_com_injecao_projetada_n', (select count(*) from b),
  'concelho_com_maior_injecao_projetada', (select max_by(CONCELHO, INJECAO_MWH) from b), 'maior_injecao_projetada_mwh', (select max(INJECAO_MWH) from b),
  'concelho_com_maior_substituicao', (select max_by(CONCELHO, SUBSTITUICAO_PCT) from b), 'maior_substituicao_pct', (select max(SUBSTITUICAO_PCT) from b),
  'concelho_sem_projeto_em_tramitacao', 'Gondomar',
  'potencial_2030_twh', (select VALOR from pf where ID = 'PAB_2030_TWH'), 'substituicao_em_2030_pct', (select VALOR from pf where ID = 'PAB_2030_PCT'),
  'potencial_2040_twh', (select VALOR from pf where ID = 'PAB_2040_TWH'), 'substituicao_em_2040_pct', (select VALOR from pf where ID = 'PAB_2040_PCT'),
  'potencial_na_area_da_ren_portgas_minimo_pct', (select VALOR from pf where ID = 'BIO_PORTGAS_POTENCIAL'), 'potencial_na_area_da_ren_portgas_maximo_pct', 20,
  'primeiras_unidades_a_ligar_a_ren_portgas_em_2026_n', (select VALOR from pf where ID = 'BIO_PORTGAS_2026'),
  'metano_minimo_do_biometano_injetado_pct', (select VALOR from pf where ID = 'QUAL_BIO_CH4')
), array_construct('CORE.REN_DIST_RENOVAVEL_CONCELHOS', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- Gases renováveis · Qualidade do gás: ERSE's 2025 figures and ENTSOG's daily higher heating value at Sines
insert into REN_PAGE_FACTS
with p as (select * from REN_PERIODS),
pf as (select ID, VALOR from CORE.REN_GAS_PUBLISHED_FACTS),
g as (select * from CORE.REN_GAS_QUALITY),
e as (select * from CORE.REN_GAS_ENTSOG_DAILY where DAY > dateadd(day, -365, (select DIA_GAS from p)) and DAY <= (select DIA_GAS from p))
select 'gases-renovaveis/qualidade', object_construct(
  'ano', 2025, 'pontos_monitorizados_n', (select count(*) from g),
  'wobbe_minimo_registado_2025_mj_m3', (select min(WOBBE_MIN) from g), 'wobbe_maximo_registado_2025_mj_m3', (select max(WOBBE_MAX) from g),
  'wobbe_limite_minimo_mj_m3', (select VALOR from pf where ID = 'QUAL_WOBBE_MIN'), 'wobbe_limite_maximo_mj_m3', (select VALOR from pf where ID = 'QUAL_WOBBE_MAX'),
  'pcs_minimo_registado_2025_kwh_m3', (select min(PCS_MIN) from g), 'pcs_maximo_registado_2025_kwh_m3', (select max(PCS_MAX) from g),
  'ponto_com_pcs_mais_alto', (select max_by(PONTO, PCS_MAX) from g),
  'metano_minimo_na_rede_de_transporte_pct', (select VALOR from pf where ID = 'QUAL_METANO_RNTG_MIN'), 'metano_maximo_na_rede_de_transporte_pct', (select VALOR from pf where ID = 'QUAL_METANO_RNTG_MAX'),
  'limites_cumpridos_em_2025_texto', 'todos, nos pontos monitorizados',
  'pcs_sines_365_dias_minimo_kwh_m3', (select round(min(PCS_SINES), 2) from e), 'pcs_sines_365_dias_maximo_kwh_m3', (select round(max(PCS_SINES), 2) from e),
  'pcs_sines_365_dias_medio_kwh_m3_calculado', (select round(avg(PCS_SINES), 2) from e), 'dias_com_pcs_em_sines_n', (select count(PCS_SINES) from e),
  'dia_texto', REN_DIA((select DIA_GAS from p))
), array_construct('CORE.REN_GAS_QUALITY', 'CORE.REN_GAS_ENTSOG_DAILY', 'CORE.REN_GAS_PUBLISHED_FACTS');

-- ---------- Ativos e território · Investimento e projetos: Relatórios Integrados, resultados, os dois planos, ERSE e SIAIA ----------
-- Investimento e projetos · Investimento realizado
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_ATIVOS_PUBLISHED_FACTS),
c as (select * from CORE.REN_INV_CAPEX)
select 'investimento/realizado', object_construct(
  'investimento_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_2025'), 'crescimento_do_investimento_2025_pct', (select VALOR from pf where ID = 'CAPEX_2025_VAR'),
  'investimento_2024_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_2024'), 'investimento_2023_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_2023'),
  'investimento_na_eletricidade_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_ELEC_2025'),
  'investimento_no_transporte_de_gas_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_GAS_T_2025'),
  'investimento_na_distribuicao_de_gas_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_GAS_D_2025'),
  'investimento_internacional_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_INT_2025'),
  'aquisicao_de_ativos_no_chile_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_CHILE'),
  'novas_linhas_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_NOVAS_LINHAS'), 'novas_subestacoes_e_ampliacoes_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_SUBESTACOES'),
  'remodelacao_em_subestacoes_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_REMOD_SUB'), 'remodelacao_de_linhas_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_REMOD_LINHAS'),
  'transferencias_para_a_base_de_ativos_2025_milhoes_eur', (select VALOR from pf where ID = 'TRANSF_2025'), 'crescimento_das_transferencias_2025_pct', (select VALOR from pf where ID = 'TRANSF_2025_VAR'),
  'investimento_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_9M26'),
  'investimento_de_janeiro_a_setembro_de_2025_milhoes_eur', (select round(sum(CAPEX), 1) from c where PERIODO = '9M2025'),
  'descida_do_investimento_de_janeiro_a_setembro_de_2026_pct', (select VALOR from pf where ID = 'CAPEX_9M26_VAR'),
  'razoes_da_descida_segundo_a_ren_texto', 'atrasos já antecipados no licenciamento dos projetos em curso e a recuperação prioritária das infraestruturas afetadas pela tempestade Kristin',
  'transferencias_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'TRANSF_9M26'),
  'meta_anual_eletricidade_minima_milhoes_eur', (select VALOR from pf where ID = 'META_ELEC_MIN'), 'meta_anual_eletricidade_maxima_milhoes_eur', (select VALOR from pf where ID = 'META_ELEC_MAX'),
  'investimento_organico_eletricidade_2025_milhoes_eur', (select VALOR from pf where ID = 'META_ELEC_2025'),
  'meta_anual_gas_minima_milhoes_eur', (select VALOR from pf where ID = 'META_GAS_MIN'), 'meta_anual_gas_maxima_milhoes_eur', (select VALOR from pf where ID = 'META_GAS_MAX'),
  'investimento_organico_gas_2025_milhoes_eur', (select VALOR from pf where ID = 'META_GAS_2025'),
  'eletricidade_face_a_meta_texto', (select case when a.VALOR > b.VALOR then 'acima do intervalo da meta' when a.VALOR < c.VALOR then 'abaixo do intervalo da meta' else 'dentro do intervalo da meta' end
      from pf a, pf b, pf c where a.ID = 'META_ELEC_2025' and b.ID = 'META_ELEC_MAX' and c.ID = 'META_ELEC_MIN'),
  'gas_face_a_meta_texto', (select case when a.VALOR > b.VALOR then 'acima do intervalo da meta' when a.VALOR < c.VALOR then 'abaixo do intervalo da meta' else 'dentro do intervalo da meta' end
      from pf a, pf b, pf c where a.ID = 'META_GAS_2025' and b.ID = 'META_GAS_MAX' and c.ID = 'META_GAS_MIN'),
  'maior_projeto_entrado_em_servico_2025_texto', 'a linha Ribeira de Pena - Carrapatelo, a 400 kV',
  'maior_projeto_entrado_em_servico_2025_milhoes_eur', (select VALOR from pf where ID = 'ES_RIBEIRA_CARRAPATELO')
), array_construct('CORE.REN_INV_CAPEX', 'CORE.REN_ATIVOS_PUBLISHED_FACTS');

-- Investimento e projetos · PDIRT · eletricidade
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_ATIVOS_PUBLISHED_FACTS),
pc as (select * from CORE.REN_INV_PDIRT_COMPLEMENTARES)
select 'investimento/pdirt', object_construct(
  'estado_texto', 'proposta da REN, enviada à DGEG na versão final em setembro de 2025 e ainda por aprovar; em aplicação está o PDIRT-E 2021, para 2022-2031',
  'total_proposto_2025_2034_milhoes_eur', (select VALOR from pf where ID = 'PDIRT_TOTAL'),
  'projetos_base_2025_2034_milhoes_eur', (select VALOR from pf where ID = 'PDIRT_BASE'), 'projetos_complementares_2025_2034_milhoes_eur', (select VALOR from pf where ID = 'PDIRT_COMPL'),
  'proposta_para_2025_2029_milhoes_eur', (select VALOR from pf where ID = 'PDIRT_Q1'),
  'projetos_complementares_2025_2029_cerca_de_milhoes_eur', (select VALOR from pf where ID = 'PDIRT_COMPL_Q1'),
  'projetos_base_2025_2029_milhoes_eur', (select VALOR from pf where ID = 'PDIRT_BASE_Q1'), 'projetos_base_2030_2034_milhoes_eur', (select VALOR from pf where ID = 'PDIRT_BASE_Q2'),
  'projetos_complementares_2030_2034_milhoes_eur', (select VALOR from pf where ID = 'PDIRT_COMPL_Q2'),
  'investimento_a_realizar_em_2025_2029_com_os_planos_anteriores_milhoes_eur', (select VALOR from pf where ID = 'PDIRT_A_REALIZAR_Q1'),
  'peso_da_proposta_de_2025_2029_no_investimento_total_a_realizar_em_2025_2029_pct', (select VALOR from pf where ID = 'PDIRT_Q1_PCT'),
  'por_realizar_dos_pdirt_de_2019_e_2021_milhoes_eur', (select VALOR from pf where ID = 'PDIRT_ANTERIORES'),
  'decisao_de_investimento_condicionada_pedida_milhoes_eur', (select VALOR from pf where ID = 'PDIRT_DFI_COND'),
  'apreciacao_da_erse_texto', 'equilibrada', 'cenario_da_erse_texto', 'os projetos complementares dois anos mais tarde',
  'projetos_complementares_n', (select count(*) from pc),
  'maior_projeto_complementar_com_valor_unico', (select max_by(PROJETO, MEUR_MIN) from pc where MEUR_MAX is null),
  'maior_projeto_complementar_com_valor_unico_milhoes_eur_custos_diretos', (select max(MEUR_MIN) from pc where MEUR_MAX is null),
  'zona_livre_tecnologica_de_viana_minimo_milhoes_eur_custos_diretos', (select MEUR_MIN from pc where CODIGO = 'PR2414'),
  'zona_livre_tecnologica_de_viana_maximo_milhoes_eur_custos_diretos', (select MEUR_MAX from pc where CODIGO = 'PR2414'),
  'zona_de_grande_procura_de_sines_aprovada_em_agosto_de_2024_milhoes_eur', (select VALOR from pf where ID = 'SINES_ZGP'),
  'capacidade_adicional_de_ligacao_em_sines_ate_gva', (select VALOR from pf where ID = 'SINES_ZGP_GVA'),
  'interligacao_minho_galiza_inaugurada_texto', '2 de julho de 2026', 'aumento_da_capacidade_de_troca_com_espanha_mw', (select VALOR from pf where ID = 'MG_MW')
), array_construct('CORE.REN_INV_PDIRT_COMPLEMENTARES', 'CORE.REN_INV_MILESTONES', 'CORE.REN_ATIVOS_PUBLISHED_FACTS');

-- Investimento e projetos · PDIRG · gás
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_ATIVOS_PUBLISHED_FACTS)
select 'investimento/pdirg', object_construct(
  'estado_texto', 'proposta inicial da REN Gasodutos de março de 2025, com parecer da ERSE de outubro de 2025, ainda por aprovar; em aplicação está o PDIRGN 2017, para 2018-2027',
  'total_proposto_2026_2035_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_TOTAL'),
  'projetos_base_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_BASE'), 'projetos_base_2026_2030_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_BASE_Q1'),
  'novas_cavidades_do_carrico_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_CAVIDADES'), 'adaptacao_a_misturas_de_hidrogenio_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_H2'),
  'gasoduto_monforte_evora_para_o_biometano_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_BIO_GASODUTO'),
  'estacao_piloto_de_monforte_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_BIO_PILOTO'),
  'proposto_para_aprovacao_em_2026_2030_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_Q1_PROPOSTO'),
  'do_proposto_para_2026_2030_na_rede_de_transporte_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_Q1_RNTG'), 'do_proposto_para_2026_2030_no_terminal_de_gnl_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_Q1_TGNL'),
  'do_proposto_para_2026_2030_no_armazenamento_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_Q1_AS'), 'do_proposto_para_2026_2030_transversal_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_Q1_TRANSV'),
  'cenario_da_erse_2026_2030_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_Q1_ERSE'),
  'reducao_do_investimento_a_aprovar_no_cenario_da_erse_pct', (select VALOR from pf where ID = 'PDIRG_ERSE_PCT'),
  'ja_aprovado_a_parte_para_a_injecao_de_hidrogenio_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_H2_AUTONOMO'),
  'ultimo_pdirg_aprovado_milhoes_eur', (select VALOR from pf where ID = 'PDIRG_ULTIMO_APROVADO'), 'ultimo_pdirg_aprovado_texto', 'o PDIR-GN 2017, para 2018 a 2022'
), array_construct('CORE.REN_INV_MILESTONES', 'CORE.REN_ATIVOS_PUBLISHED_FACTS');

-- Investimento e projetos · Licenciamento ambiental
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_ATIVOS_PUBLISHED_FACTS),
a as (select *, datediff(day, CP_FIM, DATA_DECISAO) D from CORE.REN_INV_AIA)
select 'investimento/licenciamento', object_construct(
  'processos_com_proponente_ren_n', (select count(*) from a), 'primeiro_ano_com_decisao', (select min(year(DATA_DECISAO)) from a),
  'favoraveis_condicionados_n', (select count_if(DECISAO = 'Favorável condicionado') from a), 'desfavoraveis_n', (select count_if(DECISAO = 'Desfavorável') from a),
  'desconformidade_do_estudo_n', (select count_if(DECISAO = 'Desconformidade do EIA') from a), 'processos_sem_decisao_registada_n', (select count_if(DECISAO is null) from a),
  'decisoes_ambientais_2025_n', (select VALOR from pf where ID = 'AIA_DIA_2025'), 'decisoes_ambientais_2024_n', (select VALOR from pf where ID = 'AIA_DIA_2024'),
  'decisoes_ambientais_2023_n', (select VALOR from pf where ID = 'AIA_DIA_2023'),
  'linhas_de_muito_alta_tensao_nas_decisoes_de_2025_km', (select VALOR from pf where ID = 'AIA_KM_2025'),
  'dias_entre_o_fim_da_consulta_e_a_decisao_desde_2019_mediana_calculado', (select median(D) from a where year(DATA_DECISAO) >= 2019),
  'processos_com_as_duas_datas_desde_2019_n', (select count(D) from a where year(DATA_DECISAO) >= 2019),
  'ultima_decisao', (select max_by(PROJETO, DATA_DECISAO) from a), 'ultima_decisao_texto', (select REN_DIA(max(DATA_DECISAO)) || ' de ' || year(max(DATA_DECISAO)) from a),
  'limiar_de_tensao_kv', (select VALOR from pf where ID = 'AIA_LIMIAR_KV'), 'limiar_de_comprimento_km', (select VALOR from pf where ID = 'AIA_LIMIAR_KM'),
  'infraestruturas_com_monitorizacao_da_avifauna_2025_n', (select VALOR from pf where ID = 'MON_AVIFAUNA_2025'),
  'risco_de_atraso_no_licenciamento_texto', 'elevado, segundo o Relatório Integrado 2025'
), array_construct('CORE.REN_INV_AIA', 'CORE.REN_ATIVOS_PUBLISHED_FACTS');

-- Gestão de ativos · Idade e renovação: the transformers by year of manufacture (ages are ours), the substations by year
-- in service, the gas network's age, the renewal of 2025 and the PDIRG's end-of-life programmes (a proposal)
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_ATIVOS_PUBLISHED_FACTS),
t as (select * from CORE.REN_ATV_TRANSFORMADORES),
s as (select * from CORE.REN_RNT_SUBSTATIONS where TIPO = 'Subestação'),
pr as (select * from CORE.REN_ATV_PROGRAMAS_FIM_VIDA),
iv as (select * from CORE.REN_ATV_INTERVENCOES),
dec as (select floor(ANO_FABRICO / 10) * 10 D, count(*) N from t group by 1)
select 'ativos/idade', object_construct(
  'transformadores_de_potencia_n', (select count(*) from t),
  'idade_mediana_dos_transformadores_no_fim_de_2025_anos_calculado', (select median(2025 - ANO_FABRICO) from t),
  'transformadores_fabricados_ate_1985_n_calculado', (select count_if(ANO_FABRICO <= 1985) from t), 'transformadores_fabricados_ate_ao_ano', 1985,
  'decada_de_fabrico_com_mais_transformadores', (select max_by(D, N) from dec), 'transformadores_fabricados_nessa_decada_n', (select max(N) from dec),
  'transformador_mais_antigo_texto', (select min_by(UNIDADE || ' da subestação de ' || SUBESTACAO, ANO_FABRICO) from t),
  'fabrico_do_transformador_mais_antigo_ano', (select min(ANO_FABRICO) from t),
  'subestacoes_n', (select count(*) from s), 'subestacoes_em_servico_antes_de_1980_n', (select count_if(ANO_ENTRADA < 1980) from s), 'subestacoes_em_servico_antes_do_ano', 1980,
  'subestacoes_em_servico_desde_2000_n', (select count_if(ANO_ENTRADA >= 2000) from s), 'entrada_em_servico_das_subestacoes_mais_antigas_ano', (select min(ANO_ENTRADA) from s),
  'rede_de_transporte_de_gas_em_servico_na_maior_parte_desde', (select VALOR from pf where ID = 'ATV_GAS_1997'),
  'infraestrutura_de_transporte_de_gas_com_mais_de_25_anos_no_fim_de_2024_pct', (select VALOR from pf where ID = 'ATV_GAS_25ANOS'),
  'remodelacao_em_subestacoes_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_REMOD_SUB'),
  'remodelacao_de_linhas_2025_milhoes_eur', (select VALOR from pf where ID = 'CAPEX_REMOD_LINHAS'),
  'programas_de_fim_de_vida_util_propostos_no_pdirg_n', (select count(*) from pr), 'programas_novos_n', (select count_if(ESTADO = 'Programa novo') from pr),
  'programas_com_a_regra_ie_igual_ou_inferior_a_5_n', (select count_if(CRITERIO like '%IE≤5%') from pr),
  'investimento_anual_dos_programas_mil_eur_calculado', (select sum(KEUR_ANO) from pr),
  'intervencoes_em_ativos_especificos_propostas_n', (select count(*) from iv),
  'maior_intervencao_proposta_texto', (select max_by(INTERVENCAO, CAPEX_MEUR) from iv), 'maior_intervencao_proposta_milhoes_eur', (select max(CAPEX_MEUR) from iv)
), array_construct('CORE.REN_ATV_TRANSFORMADORES', 'CORE.REN_RNT_SUBSTATIONS', 'CORE.REN_ATV_PROGRAMAS_FIM_VIDA', 'CORE.REN_ATV_INTERVENCOES', 'CORE.REN_ATIVOS_PUBLISHED_FACTS');

-- Gestão de ativos · Falhas e manutenção: the equipment failure rates (Quadro B), ERSE's quarterly unavailability, the
-- maintenance REN publishes for the electricity and gas networks, and what it does not publish
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_ATIVOS_PUBLISHED_FACTS),
fb as (select * from CORE.REN_ATV_FIABILIDADE),
q as (select * from CORE.REN_ATV_INDISPONIBILIDADE)
select 'ativos/falhas', object_construct(
  'falhas_em_linhas_por_1000_km_de_circuito_2025', (select V2025 from fb where ORD = 1), 'falhas_em_linhas_por_1000_km_de_circuito_2024', (select V2024 from fb where ORD = 1),
  'falhas_em_subestacoes_por_1000_paineis_2025', (select V2025 from fb where ORD = 3), 'falhas_em_subestacoes_por_1000_paineis_2024', (select V2024 from fb where ORD = 3),
  'variacao_das_falhas_em_subestacoes_pct', (select VARIACAO_PCT from fb where ORD = 3),
  'falhas_por_transformador_2025', (select V2025 from fb where ORD = 4), 'falhas_por_transformador_2024', (select V2024 from fb where ORD = 4),
  'variacao_das_falhas_por_transformador_pct', (select VARIACAO_PCT from fb where ORD = 4),
  'falhas_maiores_por_disjuntor_2025', (select V2025 from fb where ORD = 5), 'falhas_maiores_por_disjuntor_2024', (select V2024 from fb where ORD = 5),
  'seguranca_das_funcoes_de_protecao_2025_pct', (select V2025 from fb where ORD = 7), 'seguranca_das_funcoes_de_protecao_2024_pct', (select V2024 from fb where ORD = 7),
  'trimestre_com_mais_horas_de_indisponibilidade_dos_circuitos_texto', (select max_by(TRIMESTRE, HORAS_CIRCUITOS) || '.º trimestre de 2025' from q),
  'horas_de_indisponibilidade_dos_circuitos_nesse_trimestre', (select max(HORAS_CIRCUITOS) from q),
  'tdcl_mais_baixo_de_2025_pct', (select min(TDCL_PCT) from q), 'tdtp_mais_baixo_de_2025_pct', (select min(TDTP_PCT) from q),
  'circuitos_de_linha_no_fim_de_2025_n', (select max_by(CIRCUITOS, TRIMESTRE) from q), 'transformadores_de_potencia_n', (select max(TRANSFORMADORES) from q),
  'apoios_com_despoluicao_de_isoladores_2025_n', (select VALOR from pf where ID = 'ATV_ISOLADORES'),
  'defeitos_por_100_km_de_circuito_no_texto_do_relatorio_2025', (select VALOR from pf where ID = 'ATV_DEFEITOS_TEXTO'),
  'defeitos_com_origem_em_linhas_por_100_km_no_quadro_b_2025', (select VALOR from pf where ID = 'ATV_DEFEITOS_QUADRO'),
  'interrupcoes_previstas_2025_no_relatorio_da_qualidade_de_servico_n', (select VALOR from pf where ID = 'ATV_PREVISTAS_QS'),
  'interrupcoes_previstas_2025_na_caracterizacao_da_rnt_n', (select VALOR from pf where ID = 'ATV_PREVISTAS_CAR'),
  'campanhas_ldar_nas_infraestruturas_de_gas_2025_n', 2, 'estacoes_da_rede_de_transporte_de_gas_monitorizadas_2025_n', (select VALOR from pf where ID = 'ATV_LDAR_ESTACOES'),
  'rede_de_distribuicao_percorrida_na_pesquisa_de_fugas_2025_km', (select VALOR from pf where ID = 'ATV_PG_KM'),
  'fugas_detetadas_2025_n', (select VALOR from pf where ID = 'ATV_PG_FUGAS'), 'fugas_na_propria_rede_2025_n', (select VALOR from pf where ID = 'ATV_PG_FUGAS_REDE'),
  'fugas_em_caixas_de_corte_ou_postos_de_cliente_2025_n', (select VALOR from pf where ID = 'ATV_PG_FUGAS_CAIXAS'),
  'fugas_por_100_km_de_rede_secundaria_2025', (select VALOR from pf where ID = 'ATV_PG_RACIO'), 'fugas_por_100_km_de_rede_secundaria_2024', (select VALOR from pf where ID = 'ATV_PG_RACIO_2024'),
  'rede_que_a_ren_portgas_se_compromete_a_inspecionar_em_2026_pelo_menos_pct', (select VALOR from pf where ID = 'ATV_PG_META_2026'),
  'rede_de_aco_com_pesquisa_de_falhas_de_isolamento_2025_km', (select VALOR from pf where ID = 'ATV_PG_ISOL_KM'),
  'falhas_de_isolamento_detetadas_2025_n', (select VALOR from pf where ID = 'ATV_PG_ISOL_FALHAS'),
  'falhas_de_isolamento_por_km_2025', (select VALOR from pf where ID = 'ATV_PG_ISOL_RACIO'), 'falhas_de_isolamento_por_km_media_dos_quatro_anos_anteriores', (select VALOR from pf where ID = 'ATV_PG_ISOL_MEDIA'),
  'nao_publicado_texto', 'o índice de estado de cada ativo, o cumprimento do plano de manutenção, as ordens de trabalho preventivas e corretivas e os quilómetros inspecionados por drone ou LiDAR'
), array_construct('CORE.REN_ATV_FIABILIDADE', 'CORE.REN_ATV_INDISPONIBILIDADE', 'CORE.REN_ATIVOS_PUBLISHED_FACTS');

-- Gestão de ativos · Vegetação e servidões: the vegetation REN manages, the afforestation of its servitude strips since 2010
-- and the PDIRG's budget for it (a proposal)
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_ATIVOS_PUBLISHED_FACTS),
e as (select * from CORE.REN_ATV_ARBORIZACAO_ESPECIES)
select 'ativos/vegetacao', object_construct(
  'area_de_vegetacao_da_responsabilidade_da_ren_mais_de_mil_ha', (select VALOR from pf where ID = 'ATV_VEG_RESP'),
  'gestao_da_vegetacao_2025_ha', (select VALOR from pf where ID = 'ATV_VEG_2025'), 'em_faixas_de_servidao_2025_ha', (select VALOR from pf where ID = 'ATV_VEG_2025_SERV'),
  'em_propriedades_proprias_das_concessoes_2025_ha', (select VALOR from pf where ID = 'ATV_VEG_2025_PROP'),
  'gestao_da_vegetacao_2024_ha', (select VALOR from pf where ID = 'ATV_VEG_2024'),
  'aumento_da_area_com_gestao_face_a_2024_pct_calculado', (select round(100 * (a.VALOR / b.VALOR - 1), 1) from pf a, pf b where a.ID = 'ATV_VEG_2025' and b.ID = 'ATV_VEG_2024'),
  'faixas_de_servidao_em_espacos_florestais_pct', (select VALOR from pf where ID = 'ATV_FLORESTA_PCT'),
  'arborizacao_2025_ha', (select VALOR from pf where ID = 'ATV_ARB_2025'), 'arborizacao_2024_cerca_de_ha', (select VALOR from pf where ID = 'ATV_ARB_2024'),
  'area_arborizada_de_2010_a_2025_ha', (select VALOR from pf where ID = 'ATV_ARB_TOTAL'), 'objetivo_de_area_plantada_de_2010_a_2025_ha', (select VALOR from pf where ID = 'ATV_META'),
  'objetivo_alcancado_pct', (select VALOR from pf where ID = 'ATV_META_PCT'),
  'proprietarios_envolvidos_desde_2010_mais_de_mil', (select VALOR from pf where ID = 'ATV_PROPRIETARIOS'),
  'arvores_plantadas_desde_2010_mais_de_milhoes', (select VALOR from pf where ID = 'ATV_ARVORES'),
  'medronheiro_na_area_arborizada_em_2025_pct', (select PCT from e where ANO = 2025 and ESPECIE = 'Medronheiro'),
  'sobreiro_e_azinheira_na_area_arborizada_em_2025_pct', (select PCT from e where ANO = 2025 and ESPECIE = 'Sobreiro e azinheira'),
  'pinheiro_manso_na_area_arborizada_em_2025_pct', (select PCT from e where ANO = 2025 and ESPECIE = 'Pinheiro-manso'),
  'medronheiro_na_area_arborizada_em_2024_pct', (select PCT from e where ANO = 2024 and ESPECIE = 'Medronheiro'),
  'faixa_de_servidao_de_uma_linha_m', (select VALOR from pf where ID = 'ATV_SERVIDAO_45'),
  'gestao_integrada_da_vegetacao_proposta_no_pdirg_2026_2030_milhoes_eur', (select VALOR from pf where ID = 'ATV_PDIRG_VEG'),
  'gestao_integrada_da_vegetacao_proposta_no_pdirg_por_ano_em_2031_2035_milhoes_eur', (select VALOR from pf where ID = 'ATV_PDIRG_VEG_ANO')
), array_construct('CORE.REN_ATIVOS_PUBLISHED_FACTS', 'CORE.REN_ATV_ARBORIZACAO_ESPECIES');

-- Território e resiliência · Áreas protegidas: REN's own figures for classified and sensitive areas, our km of network in
-- DGT's ZEC, ZPE and protected areas (OpenStreetMap lines and pipelines), and the white storks on REN's towers
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_ATIVOS_PUBLISHED_FACTS),
k as (select * from CORE.REN_TER_KM_CLASSIFICADAS),
a as (select * from CORE.REN_TER_KM_POR_AREA),
c as (select * from CORE.REN_TER_CEGONHAS)
select 'territorio/areas-protegidas', object_construct(
  'area_dos_ativos_da_ren_ha', (select VALOR from pf where ID = 'TER_ATIVOS_HA'), 'em_areas_classificadas_do_snac_ha', (select VALOR from pf where ID = 'TER_SNAC_HA'),
  'peso_das_areas_classificadas_do_snac_pct', (select VALOR from pf where ID = 'TER_SNAC_PCT'),
  'gasodutos_e_linhas_em_areas_sensiveis_2025_km', (select VALOR from pf where ID = 'TER_SENS_KM'), 'gasodutos_e_linhas_em_areas_sensiveis_2024_km', (select VALOR from pf where ID = 'TER_SENS_KM_2024'),
  'peso_dos_gasodutos_e_linhas_em_areas_sensiveis_pct', (select VALOR from pf where ID = 'TER_SENS_PCT'),
  'linhas_em_zec_zpe_ou_areas_protegidas_km_calculado', (select KM from k where REDE = 'linha' and CLASSE = 'Qualquer'),
  'linhas_mapeadas_km_calculado', (select KM from k where REDE = 'linha' and CLASSE = 'Total'),
  'peso_das_linhas_em_areas_classificadas_pct_calculado', (select round(100 * a.KM / b.KM, 1) from k a, k b where a.REDE = 'linha' and a.CLASSE = 'Qualquer' and b.REDE = 'linha' and b.CLASSE = 'Total'),
  'gasodutos_em_zec_zpe_ou_areas_protegidas_km_calculado', (select KM from k where REDE = 'gasoduto' and CLASSE = 'Qualquer'),
  'gasodutos_mapeados_km_calculado', (select KM from k where REDE = 'gasoduto' and CLASSE = 'Total'),
  'linhas_em_zec_km_calculado', (select KM from k where REDE = 'linha' and CLASSE = 'ZEC'), 'linhas_em_zpe_km_calculado', (select KM from k where REDE = 'linha' and CLASSE = 'ZPE'),
  'area_classificada_com_mais_linhas_texto', (select max_by(CLASSE || ' ' || AREA, KM_LINHAS) from a), 'linhas_nessa_area_km_calculado', (select max(KM_LINHAS) from a),
  'ninhos_de_cegonha_branca_2025_n', (select NINHOS from c where ANO = 2025), 'ninhos_de_cegonha_branca_2024_n', (select NINHOS from c where ANO = 2024),
  'taxa_de_acidentes_das_cegonhas_2025_pct', (select TAXA_ACIDENTES_PCT from c where ANO = 2025), 'taxa_de_acidentes_das_cegonhas_2024_pct', (select TAXA_ACIDENTES_PCT from c where ANO = 2024),
  'plataformas_para_ninhos_instaladas_2025_n', (select PLATAFORMAS from c where ANO = 2025), 'ninhos_transferidos_2025_n', (select NINHOS_TRANSFERIDOS from c where ANO = 2025),
  'descida_dos_defeitos_causados_por_cegonhas_2025_pct', (select VALOR from pf where ID = 'TER_CEGONHAS_DEFEITOS')
), array_construct('CORE.REN_TER_KM_CLASSIFICADAS', 'CORE.REN_TER_KM_POR_AREA', 'CORE.REN_TER_CEGONHAS', 'CORE.REN_ATIVOS_PUBLISHED_FACTS');

-- Território e resiliência · Incêndios rurais: the strips the law asks for, our minimum estimate of their area, and our km
-- of network inside ICNF's burnt areas of each year since 2009
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_ATIVOS_PUBLISHED_FACTS),
f as (select * from CORE.REN_TER_FAIXAS),
y as (select * from CORE.REN_TER_ARDIDAS_ANO)
select 'territorio/incendios', object_construct(
  'faixa_minima_de_cada_lado_das_linhas_m', (select VALOR from pf where ID = 'TER_LEI_LINHAS'), 'faixa_minima_de_cada_lado_dos_gasodutos_m', (select VALOR from pf where ID = 'TER_LEI_GAS'),
  'faixa_minima_das_linhas_ha_calculado', (select HA_MINIMO from f where REDE = 'linha'), 'faixa_minima_dos_gasodutos_ha_calculado', (select HA_MINIMO from f where REDE = 'gasoduto'),
  'faixas_minimas_no_total_ha_calculado', (select sum(HA_MINIMO) from f),
  'area_de_vegetacao_da_responsabilidade_da_ren_mais_de_mil_ha', (select VALOR from pf where ID = 'ATV_VEG_RESP'),
  'faixas_de_servidao_em_espacos_florestais_pct', (select VALOR from pf where ID = 'ATV_FLORESTA_PCT'),
  'primeiro_ano_ano', (select min(ANO) from y), 'ultimo_ano_ano', (select max(ANO) from y),
  'ano_com_mais_linhas_em_area_ardida_ano', (select max_by(ANO, KM_LINHAS) from y), 'linhas_em_area_ardida_nesse_ano_km_calculado', (select max(KM_LINHAS) from y),
  'gasodutos_em_area_ardida_nesse_ano_km_calculado', (select max_by(KM_GASODUTOS, KM_LINHAS) from y), 'area_ardida_nesse_ano_segundo_o_icnf_ha', (select max_by(HA_ICNF, KM_LINHAS) from y),
  'linhas_em_area_ardida_2025_km_calculado', (select KM_LINHAS from y where ANO = 2025), 'gasodutos_em_area_ardida_2025_km_calculado', (select KM_GASODUTOS from y where ANO = 2025),
  'area_ardida_2025_segundo_o_icnf_ha', (select HA_ICNF from y where ANO = 2025),
  'linhas_em_area_ardida_2024_km_calculado', (select KM_LINHAS from y where ANO = 2024),
  'camaras_de_vigilancia_de_incendios_em_torres_mais_de_n', (select VALOR from pf where ID = 'TER_CAMARAS')
), array_construct('CORE.REN_TER_FAIXAS', 'CORE.REN_TER_ARDIDAS_ANO', 'CORE.REN_ATIVOS_PUBLISHED_FACTS');

-- Território e resiliência · Tempestades e clima: storm Kristin as REN published it, Open-Meteo's gusts at the substations
-- on its days, and each year's days of strong gusts and of heat since 2016
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_ATIVOS_PUBLISHED_FACTS),
r as (select * from CORE.REN_TER_KRISTIN_RAJADAS),
y as (select * from CORE.REN_TER_CLIMA_ANO where ANO <= 2025)
select 'territorio/clima', object_construct(
  'linhas_fora_de_operacao_pela_kristin_km', (select VALOR from pf where ID = 'KRI_KM'), 'parte_da_rede_de_transporte_fora_de_operacao_pct', (select VALOR from pf where ID = 'KRI_PCT'),
  'linhas_afetadas_n', (select VALOR from pf where ID = 'KRI_LINHAS'), 'postes_derrubados_segundo_a_ren_a_29_de_janeiro_n', (select VALOR from pf where ID = 'KRI_POSTES'),
  'postes_derrubados_ou_seriamente_danificados_segundo_a_ren_a_10_de_fevereiro_n', (select VALOR from pf where ID = 'KRI_101'),
  'apoios_perdidos_em_2009_o_maior_evento_anterior_n', (select VALOR from pf where ID = 'KRI_2009'),
  'cabos_danificados_ja_desmontados_a_10_de_fevereiro_pct', (select VALOR from pf where ID = 'KRI_CABOS'),
  'infraestruturas_danificadas_ja_desmontadas_a_10_de_fevereiro_pct', (select VALOR from pf where ID = 'KRI_INFRA'),
  'trabalhadores_na_recuperacao_n', (select VALOR from pf where ID = 'KRI_EQUIPAS'),
  'subestacao_parcialmente_destruida_texto', 'a Subestação do Zêzere, com cortes de abastecimento de âmbito local',
  'danos_no_gas_texto', 'nas instalações de superfície do Armazenamento Subterrâneo do Carriço, sem consequência para a segurança do abastecimento',
  'subestacoes_com_dados_n', (select count(*) from r),
  'rajada_maxima_a_28_de_janeiro_de_2026_kmh_calculado', (select round(max(RAJADA_28)) from r), 'subestacao_com_a_maior_rajada_texto', (select max_by(NAME, RAJADA_28) from r),
  'subestacoes_com_rajada_de_100_kmh_ou_mais_a_28_de_janeiro_n_calculado', (select count_if(RAJADA_28 >= 100) from r),
  'subestacoes_com_rajada_de_120_kmh_ou_mais_a_28_de_janeiro_n_calculado', (select count_if(RAJADA_28 >= 120) from r),
  'rajada_maxima_desde_2016_kmh_calculado', (select max(RAJADA_MAX) from y), 'dia_da_rajada_maxima_desde_2016_texto', (select REN_DIA(max_by(DIA_RAJADA_MAX, RAJADA_MAX)) || ' de ' || year(max_by(DIA_RAJADA_MAX, RAJADA_MAX)) from y),
  'ano_com_mais_dias_de_rajada_de_100_kmh_ou_mais_ano', (select max_by(ANO, DIAS_RAJADA_100) from y), 'dias_nesse_ano_n_calculado', (select max(DIAS_RAJADA_100) from y),
  'ano_com_mais_dias_de_40_c_ou_mais_ano', (select max_by(ANO, DIAS_40C) from y), 'dias_de_40_c_nesse_ano_n_calculado', (select max(DIAS_40C) from y),
  'dias_de_40_c_ou_mais_em_2025_n_calculado', (select DIAS_40C from y where ANO = 2025),
  'plano_de_emergencia_texto', 'ativado a 10 de novembro de 2026, para as tempestades Bruna e Charles',
  'adaptacao_climatica_texto', 'a REN não publica o investimento em adaptação às alterações climáticas'
), array_construct('CORE.REN_ATIVOS_PUBLISHED_FACTS', 'CORE.REN_TER_KRISTIN_RAJADAS', 'CORE.REN_TER_CLIMA_ANO');

-- ---------- Negócios · Internacional and Empresa · Finanças: Relatórios Integrados 2024 e 2025, resultados de 9M26 ----------
-- Finanças · Resultados
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS),
n as (select * from CORE.REN_FIN_NEGOCIOS_9M)
select 'financas/resultados', object_construct(
  'ebitda_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_EBITDA_2025'), 'ebitda_2024_milhoes_eur', (select VALOR from pf where ID = 'FIN_EBITDA_2024'), 'ebitda_2023_milhoes_eur', (select VALOR from pf where ID = 'FIN_EBITDA_2023'),
  'crescimento_do_ebitda_2025_pct', (select VALOR from pf where ID = 'FIN_EBITDA_VAR'),
  'resultado_liquido_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_RL_2025'), 'resultado_liquido_2024_milhoes_eur', (select VALOR from pf where ID = 'FIN_RL_2024'), 'resultado_liquido_2023_milhoes_eur', (select VALOR from pf where ID = 'FIN_RL_2023'),
  'crescimento_do_resultado_liquido_2025_pct', (select VALOR from pf where ID = 'FIN_RL_VAR'),
  'resultado_liquido_recorrente_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_RLR_2025'), 'crescimento_do_resultado_liquido_recorrente_2025_pct', (select VALOR from pf where ID = 'FIN_RLR_VAR'),
  'aumento_do_ebitda_no_resultado_de_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_PONTE_EBITDA'), 'aumento_do_resultado_financeiro_no_resultado_de_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_PONTE_RF'),
  'aumento_das_depreciacoes_e_amortizacoes_em_2025_milhoes_eur', -1 * (select VALOR from pf where ID = 'FIN_PONTE_DEP'), 'aumento_do_imposto_sobre_o_rendimento_em_2025_milhoes_eur', -1 * (select VALOR from pf where ID = 'FIN_PONTE_IMP'),
  'aumento_da_cese_em_2025_milhoes_eur', -1 * (select VALOR from pf where ID = 'FIN_PONTE_CESE'),
  'cese_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_CESE_2025'), 'cese_2024_milhoes_eur', (select VALOR from pf where ID = 'FIN_CESE_2024'),
  'ebitda_do_negocio_domestico_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_EBITDA_DOM'), 'crescimento_do_ebitda_domestico_2025_pct', (select VALOR from pf where ID = 'FIN_EBITDA_DOM_VAR'),
  'ebitda_dos_negocios_internacionais_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_EBITDA_INT'),
  'ebitda_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'FIN_EBITDA_9M26'), 'crescimento_do_ebitda_de_janeiro_a_setembro_pct', (select VALOR from pf where ID = 'FIN_EBITDA_9M26_VAR'),
  'ebitda_de_janeiro_a_setembro_de_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_EBITDA_9M25'),
  'resultado_liquido_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'FIN_RL_9M26'), 'crescimento_do_resultado_liquido_de_janeiro_a_setembro_pct', (select VALOR from pf where ID = 'FIN_RL_9M26_VAR'),
  'resultado_liquido_de_janeiro_a_setembro_de_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_RL_9M25'),
  'razoes_do_resultado_de_janeiro_a_setembro_segundo_a_ren_texto', 'o crescimento dos resultados operacionais e os efeitos fiscais positivos, nomeadamente a eliminação da CESE no negócio do gás e ganhos de decisões judiciais favoráveis relativas a anos anteriores',
  'ebitda_da_eletricidade_de_janeiro_a_setembro_de_2026_milhoes_eur', (select EBITDA_9M26 from n where NEGOCIO = 'Eletricidade'),
  'ebitda_da_eletricidade_de_janeiro_a_setembro_de_2025_milhoes_eur', (select EBITDA_9M25 from n where NEGOCIO = 'Eletricidade'),
  'ebitda_do_transporte_de_gas_de_janeiro_a_setembro_de_2026_milhoes_eur', (select EBITDA_9M26 from n where NEGOCIO = 'Transporte de gás'),
  'ebitda_da_distribuicao_de_gas_de_janeiro_a_setembro_de_2026_milhoes_eur', (select EBITDA_9M26 from n where NEGOCIO = 'Distribuição de gás'),
  'segmento_outros_texto', 'o EBITDA dos três negócios domésticos e do internacional não soma o do Grupo, porque o segmento Outros não é detalhado nesta página'
), array_construct('CORE.REN_FIN_ANOS', 'CORE.REN_FIN_NOVE_MESES', 'CORE.REN_FIN_PONTE_RESULTADO', 'CORE.REN_FIN_NEGOCIOS_9M', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Finanças · Base de ativos regulada
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS),
n as (select * from CORE.REN_FIN_NEGOCIOS_9M)
select 'financas/base-ativos', object_construct(
  'rab_medio_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_RAB_2025'), 'rab_medio_2024_milhoes_eur', (select VALOR from pf where ID = 'FIN_RAB_2024'), 'rab_medio_2023_milhoes_eur', (select VALOR from pf where ID = 'FIN_RAB_2023'),
  'reducao_do_rab_medio_2025_pct', -1 * (select VALOR from pf where ID = 'FIN_RAB_VAR'),
  'rab_medio_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'FIN_RAB_9M26'), 'rab_medio_de_janeiro_a_setembro_de_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_RAB_9M25'),
  'rab_medio_da_eletricidade_de_janeiro_a_setembro_de_2026_milhoes_eur', (select RAB_9M26 from n where NEGOCIO = 'Eletricidade'),
  'rab_medio_do_transporte_de_gas_de_janeiro_a_setembro_de_2026_milhoes_eur', (select RAB_9M26 from n where NEGOCIO = 'Transporte de gás'),
  'rab_medio_da_distribuicao_de_gas_de_janeiro_a_setembro_de_2026_milhoes_eur', (select RAB_9M26 from n where NEGOCIO = 'Distribuição de gás'),
  'retorno_base_do_rab_da_eletricidade_de_janeiro_a_setembro_de_2026_pct', (select ROR_9M26 from n where NEGOCIO = 'Eletricidade'),
  'retorno_base_do_rab_da_eletricidade_de_janeiro_a_setembro_de_2025_pct', (select ROR_9M25 from n where NEGOCIO = 'Eletricidade'),
  'retorno_base_do_rab_do_transporte_de_gas_de_janeiro_a_setembro_de_2026_pct', (select ROR_9M26 from n where NEGOCIO = 'Transporte de gás'),
  'retorno_base_do_rab_da_distribuicao_de_gas_de_janeiro_a_setembro_de_2026_pct', (select ROR_9M26 from n where NEGOCIO = 'Distribuição de gás'),
  'retorno_da_eletricidade_com_premio_de_janeiro_a_setembro_de_2026_pct', (select VALOR from pf where ID = 'FIN_ROR_EL_PREMIO'),
  'rendimento_medio_das_obrigacoes_do_tesouro_a_10_anos_de_janeiro_a_setembro_de_2026_pct', (select VALOR from pf where ID = 'FIN_YIELD_9M26'),
  'rendimento_medio_das_obrigacoes_do_tesouro_a_10_anos_de_janeiro_a_setembro_de_2025_pct', (select VALOR from pf where ID = 'FIN_YIELD_9M25'),
  'proveitos_de_ativos_do_negocio_domestico_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_PROV_ATIVOS'), 'proveitos_de_totex_do_negocio_domestico_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_PROV_TOTEX'),
  'remuneracao_do_rab_nos_proveitos_de_ativos_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_REM_RAB'),
  'incentivo_a_melhoria_do_desempenho_tecnico_do_ort_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_INCENTIVO_ORT'),
  'regime_da_eletricidade_texto', 'o transporte de eletricidade é remunerado pelos proveitos de totex; a remuneração do RAB dos proveitos de ativos exclui essa atividade'
), array_construct('CORE.REN_FIN_ANOS', 'CORE.REN_FIN_NOVE_MESES', 'CORE.REN_FIN_NEGOCIOS_9M', 'CORE.REN_FIN_DOMESTICO', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Finanças · Dívida e financiamento
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS),
m as (select * from CORE.REN_FIN_MATURIDADES), c as (select * from CORE.REN_FIN_CUSTO_DIVIDA), b as (select * from CORE.REN_FIN_PONTE_DIVIDA)
select 'financas/divida', object_construct(
  'divida_liquida_em_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'FIN_DIVIDA_9M26'), 'reducao_face_a_setembro_de_2025_pct', -1 * (select VALOR from pf where ID = 'FIN_DIVIDA_9M26_VAR'),
  'divida_liquida_em_setembro_de_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_DIVIDA_9M25'),
  'divida_liquida_no_fim_de_2025_milhoes_eur', (select VALOR from pf where ID = 'FIN_DIVIDA_2025'), 'divida_liquida_no_fim_de_2024_milhoes_eur', (select VALOR from pf where ID = 'FIN_DIVIDA_2024'),
  'divida_liquida_no_fim_de_2023_milhoes_eur', (select VALOR from pf where ID = 'FIN_DIVIDA_2023'),
  'reducao_desde_dezembro_de_2025_milhoes_eur', -1 * (select VALOR from pf where ID = 'FIN_DIVIDA_DESDE_DEZ'), 'reducao_desde_dezembro_de_2025_pct', -1 * (select VALOR from pf where ID = 'FIN_DIVIDA_DESDE_DEZ_PCT'),
  'divida_liquida_sem_desvios_tarifarios_em_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'FIN_DIVIDA_SEM_DESVIOS'),
  'custo_medio_da_divida_de_janeiro_a_setembro_de_2026_pct', (select VALOR from pf where ID = 'FIN_CUSTO_9M26'), 'custo_medio_da_divida_de_janeiro_a_setembro_de_2025_pct', (select VALOR from pf where ID = 'FIN_CUSTO_9M25'),
  'custo_medio_da_divida_2025_pct', (select VALOR from pf where ID = 'FIN_CUSTO_2025'), 'custo_medio_da_divida_2024_pct', (select VALOR from pf where ID = 'FIN_CUSTO_2024'),
  'custo_medio_da_divida_2016_pct', (select PCT from c where ANO = '2016'),
  'custo_medio_da_divida_mais_baixo_desde_2016_pct', (select min(PCT) from c), 'ano_do_custo_mais_baixo_ano', (select try_to_number(min_by(ANO, PCT)) from c),
  'maturidade_media_da_divida_anos', (select VALOR from pf where ID = 'FIN_MATURIDADE'), 'divida_bruta_ajustada_milhoes_eur', (select VALOR from pf where ID = 'FIN_DIVIDA_BRUTA'),
  'liquidez_disponivel_milhoes_eur', (select VALOR from pf where ID = 'FIN_LIQUIDEZ'),
  'vencimentos_ate_ao_fim_de_2026_milhoes_eur', (select DIVIDA from m where ANO = '2026'), 'vencimentos_depois_de_2030_milhoes_eur', (select DIVIDA from m where ANO = 'Depois de 2030'),
  'cash_flow_operacional_de_janeiro_a_setembro_de_2026_milhoes_eur', (select -MEUR from b where PARCELA = 'Cash flow operacional'),
  'pagamentos_de_investimento_de_janeiro_a_setembro_de_2026_milhoes_eur', (select MEUR from b where PARCELA = 'Investimento (pagamentos)'),
  'dividendos_pagos_de_janeiro_a_setembro_de_2026_milhoes_eur', (select MEUR from b where PARCELA = 'Dividendos pagos'),
  'notacao_da_sp_desde_2_de_fevereiro_de_2026_texto', 'BBB+, com outlook estável (era BBB)',
  'notacoes_da_fitch_texto', 'BBB (emitente) e BBB+ (dívida sénior não garantida), com outlook estável',
  'notacao_da_moodys_texto', 'Baa2, com outlook estável'
), array_construct('CORE.REN_FIN_ANOS', 'CORE.REN_FIN_NOVE_MESES', 'CORE.REN_FIN_PONTE_DIVIDA', 'CORE.REN_FIN_MATURIDADES', 'CORE.REN_FIN_CUSTO_DIVIDA', 'CORE.REN_FIN_NOTACOES', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Negócios · Internacional · Transemel · Chile
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'internacional/transemel', object_construct(
  'linhas_de_transmissao_da_transemel_2025_cerca_de_km', (select VALOR from pf where ID = 'INT_TM_KM'), 'linhas_da_transemel_ate_2024_cerca_de_km', (select VALOR from pf where ID = 'INT_TM_KM_2024'),
  'subestacoes_da_transemel_n', (select VALOR from pf where ID = 'INT_TM_SUBESTACOES'), 'linhas_da_tensa_km', (select VALOR from pf where ID = 'INT_TENSA_KM'),
  'aquisicao_da_transemel_em_2019_milhoes_eur', (select VALOR from pf where ID = 'INT_TM_AQ_2019'), 'aquisicao_da_tensa_a_21_de_abril_de_2025_milhoes_eur', (select VALOR from pf where ID = 'INT_TENSA_AQ'),
  'aquisicao_do_portfolio_de_ativos_a_29_de_setembro_de_2025_milhoes_eur', (select VALOR from pf where ID = 'INT_MLP_AQ'),
  'valor_de_aquisicao_da_transmissao_eletrica_no_chile_milhoes_eur', (select VALOR from pf where ID = 'INT_TM_TOTAL_AQ'),
  'concessoes_adjudicadas_de_2022_a_2025_n', (select VALOR from pf where ID = 'INT_TM_CONCESSOES'), 'subestacoes_a_construir_nas_concessoes_n', (select VALOR from pf where ID = 'INT_TM_NOVAS_SUBESTACOES'),
  'investimento_nas_concessoes_mais_de_milhoes_usd', (select VALOR from pf where ID = 'INT_TM_INV_MAIS_DE'), 'conclusao_das_concessoes_texto', 'prevista até meados de 2030',
  'regioes_do_chile_com_presenca_da_transemel_n', (select VALOR from pf where ID = 'INT_TM_REGIOES'), 'receitas_reguladas_cerca_de_pct', (select VALOR from pf where ID = 'INT_TM_REGULADAS_CERCA_DE'),
  'disponibilidade_dos_ativos_2025_pct', (select VALOR from pf where ID = 'INT_TM_DISPONIBILIDADE'),
  'ebitda_dos_negocios_internacionais_2025_milhoes_eur', (select VALOR from pf where ID = 'INT_EBITDA_2025'), 'ebitda_dos_negocios_internacionais_2024_milhoes_eur', (select VALOR from pf where ID = 'INT_EBITDA_2024'),
  'crescimento_do_ebitda_internacional_2025_pct', (select VALOR from pf where ID = 'INT_EBITDA_VAR'),
  'proveitos_de_transporte_de_energia_eletrica_2025_milhoes_eur', (select VALOR from pf where ID = 'INT_PROVEITOS_TRANSPORTE'),
  'aumento_do_ebitda_da_transemel_2025_milhoes_eur', (select VALOR from pf where ID = 'INT_TM_EBITDA_VAR'), 'ebitda_da_tensa_em_oito_meses_de_2025_milhoes_eur', (select VALOR from pf where ID = 'INT_TENSA_EBITDA'),
  'receitas_da_transemel_e_da_tensa_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'INT_TM_REC_9M26'),
  'receitas_da_transemel_de_janeiro_a_setembro_de_2025_milhoes_eur', (select VALOR from pf where ID = 'INT_TM_REC_9M25'),
  'ebitda_da_transemel_e_da_tensa_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'INT_TM_EBITDA_9M26'),
  'ebitda_da_transemel_de_janeiro_a_setembro_de_2025_milhoes_eur', (select VALOR from pf where ID = 'INT_TM_EBITDA_9M25'),
  'contribuicao_do_chile_para_o_ebitda_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'INT_CHILE_9M26'),
  'peso_do_chile_no_ebitda_de_janeiro_a_setembro_de_2026_pct', (select VALOR from pf where ID = 'INT_CHILE_PCT')
), array_construct('CORE.REN_INT_AQUISICOES', 'CORE.REN_INT_EBITDA', 'CORE.REN_INT_CHILE_9M', 'CORE.REN_INT_CONCESSOES', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Negócios · Internacional · Electrogas · Chile
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'internacional/electrogas', object_construct(
  'participacao_da_ren_na_electrogas_pct', (select VALOR from pf where ID = 'INT_EG_PCT'), 'aquisicao_em_fevereiro_de_2017_milhoes_eur', (select VALOR from pf where ID = 'INT_EG_AQ'),
  'participacao_da_colbun_pct', (select VALOR from pf where ID = 'INT_EG_COLBUN'), 'participacao_da_enap_pct', (select VALOR from pf where ID = 'INT_EG_ENAP'),
  'gasoduto_da_electrogas_cerca_de_km', (select VALOR from pf where ID = 'INT_EG_KM_CERCA_DE'),
  'gas_transportado_por_ano_media_dos_ultimos_quatro_anos_relatorio_integrado_2025_bcm', (select VALOR from pf where ID = 'INT_EG_BCM'),
  'gas_transportado_por_ano_media_dos_ultimos_quatro_anos_relatorio_integrado_2024_bcm', (select VALOR from pf where ID = 'INT_EG_BCM_RI24'),
  'interrupcoes_de_fornecimento_em_2025_texto', 'nenhuma, tal como em anos anteriores',
  'resultado_apropriado_pela_ren_2025_mil_eur', (select VALOR from pf where ID = 'INT_EG_RESULTADO_2025'), 'resultado_apropriado_pela_ren_2024_mil_eur', (select VALOR from pf where ID = 'INT_EG_RESULTADO_2024'),
  'reducao_dos_proveitos_da_participacao_2025_pct', -1 * (select VALOR from pf where ID = 'INT_EG_PROVEITOS_VAR'),
  'resultado_liquido_da_electrogas_a_100_pct_2025_mil_eur', (select VALOR from pf where ID = 'INT_EG_RL_2025'), 'rendimentos_da_electrogas_a_100_pct_2025_mil_eur', (select VALOR from pf where ID = 'INT_EG_REND_2025'),
  'valor_escriturado_da_participacao_fim_de_2025_mil_eur', (select VALOR from pf where ID = 'INT_EG_VALOR_2025'), 'valor_escriturado_da_participacao_fim_de_2024_mil_eur', (select VALOR from pf where ID = 'INT_EG_VALOR_2024'),
  'dividendos_atribuidos_2025_mil_eur', (select VALOR from pf where ID = 'INT_EG_DIV_2025'), 'dividendos_atribuidos_2024_mil_eur', (select VALOR from pf where ID = 'INT_EG_DIV_2024'),
  'dividendos_atribuidos_2023_mil_eur', (select VALOR from pf where ID = 'INT_EG_DIV_2023'),
  'dividendos_de_2025_nas_notas_texto', 'uma nota das contas atribui os 13 028 mil euros à Electrogas e à OMIP, outra só à Electrogas',
  'receitas_da_electrogas_a_100_pct_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'INT_EG_REC_9M26'),
  'ebitda_da_electrogas_a_100_pct_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'INT_EG_EBITDA_9M26'),
  'ebitda_da_electrogas_a_100_pct_de_janeiro_a_setembro_de_2025_milhoes_eur', (select VALOR from pf where ID = 'INT_EG_EBITDA_9M25'),
  'contribuicao_da_electrogas_para_o_ebitda_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'INT_EG_CONTRIB_9M26'),
  'clientes_principais_texto', 'operadores de geração elétrica (ENEL e Colbún), entidades industriais (ENAP) e distribuidoras de gás (Metrogas e GasValpo)'
), array_construct('CORE.REN_INT_ACIONISTAS', 'CORE.REN_INT_SERIES', 'CORE.REN_INT_CHILE_9M', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Negócios · Internacional · Cahora Bassa · Moçambique
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'internacional/cahora-bassa', object_construct(
  'participacao_da_ren_na_hcb_pct', (select VALOR from pf where ID = 'INT_HCB_PCT'), 'participacao_desde_ano', 2012,
  'participacao_do_estado_mocambicano_pct', (select VALOR from pf where ID = 'INT_HCB_ESTADO'), 'participacao_de_cidadaos_empresas_e_instituicoes_mocambicanas_pct', (select VALOR from pf where ID = 'INT_HCB_CIDADAOS'),
  'acoes_proprias_da_hcb_pct', (select VALOR from pf where ID = 'INT_HCB_PROPRIAS'),
  'capacidade_instalada_mw', (select VALOR from pf where ID = 'INT_HCB_MW'), 'linhas_em_corrente_continua_cerca_de_km', (select VALOR from pf where ID = 'INT_HCB_HVDC_CERCA_DE'),
  'producao_da_hcb_2025_gwh', (select VALOR from pf where ID = 'INT_HCB_PROD_2025'), 'producao_da_hcb_2024_gwh', (select VALOR from pf where ID = 'INT_HCB_PROD_2024'),
  'reducao_da_producao_2025_pct', -1 * (select VALOR from pf where ID = 'INT_HCB_PROD_VAR'),
  'razoes_da_reducao_segundo_a_ren_texto', 'condições hidrológicas menos favoráveis e manutenções programadas em algumas unidades geradoras',
  'justo_valor_da_participacao_fim_de_2025_mil_eur', (select VALOR from pf where ID = 'INT_HCB_JV_2025'), 'justo_valor_da_participacao_fim_de_2024_mil_eur', (select VALOR from pf where ID = 'INT_HCB_JV_2024'),
  'justo_valor_da_participacao_fim_de_2023_mil_eur', (select VALOR from pf where ID = 'INT_HCB_JV_2023'), 'custo_de_aquisicao_da_participacao_mil_eur', (select VALOR from pf where ID = 'INT_HCB_CUSTO'),
  'dividendos_da_hcb_2025_mil_eur', (select VALOR from pf where ID = 'INT_HCB_DIV_2025'), 'dividendos_da_hcb_2024_mil_eur', (select VALOR from pf where ID = 'INT_HCB_DIV_2024'),
  'dividendos_da_hcb_2023_mil_eur', (select VALOR from pf where ID = 'INT_HCB_DIV_2023'),
  'papel_da_ren_texto', 'participação financeira: a REN integra o Conselho de Administração da HCB, que explora a barragem'
), array_construct('CORE.REN_INT_ACIONISTAS', 'CORE.REN_INT_SERIES', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- ---------- Empresa · Sustentabilidade and Pessoas e segurança: Relatório Integrado 2025 and the 9M26 results report ----------
-- Negócios · Telecomunicações · Rede e serviços
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'telecom/rede', object_construct(
  'cabo_de_fibra_otica_da_rentelecom_km', (select VALOR from pf where ID = 'TEL_FIBRA_KM'),
  'centros_de_dados_n', (select VALOR from pf where ID = 'TEL_CENTROS_DADOS'),
  'centros_de_dados_texto', 'Ermesinde e Riba de Ave',
  'receitas_de_operadores_de_telecomunicacoes_2025_pct', (select VALOR from pf where ID = 'TEL_RECEITAS_OPERADORES'),
  'receitas_do_mercado_empresarial_2025_pct', (select VALOR from pf where ID = 'TEL_RECEITAS_EMPRESARIAL'),
  'reducao_do_volume_de_negocios_2025_pct', -1 * (select VALOR from pf where ID = 'TEL_VN_VAR'),
  'reducao_das_receitas_de_centros_de_dados_2025_pct', -1 * (select VALOR from pf where ID = 'TEL_CENTROS_VAR'),
  'reducao_das_receitas_de_aluguer_de_fibras_oticas_2025_pct', -1 * (select VALOR from pf where ID = 'TEL_FIBRAS_VAR'),
  'reducao_das_receitas_de_aluguer_de_circuitos_2025_pct', -1 * (select VALOR from pf where ID = 'TEL_CIRCUITOS_VAR'),
  'projetos_e_servicos_de_gestao_e_manutencao_texto', 'mantiveram as receitas',
  'eventos_nacionais_e_internacionais_em_2025_n', (select VALOR from pf where ID = 'TEL_EVENTOS'),
  'reunioes_com_clientes_em_2025_mais_de_n', (select VALOR from pf where ID = 'TEL_REUNIOES_MAIS_DE'),
  'participacao_da_ren_pct', (select VALOR from pf where ID = 'TEL_DETIDA'),
  'ano_de_criacao_ano', (select VALOR from pf where ID = 'TEL_CRIACAO')
), array_construct('CORE.REN_TEL_RECEITAS', 'CORE.REN_TEL_VARIACOES', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Compras e fornecedores · Despesa
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'compras/despesa', object_construct(
  'volume_global_de_compras_2025_milhoes_eur', (select VALOR from pf where ID = 'COM_VOLUME_2025'),
  'volume_global_de_compras_2024_milhoes_eur', (select VALOR from pf where ID = 'COM_VOLUME_2024'),
  'volume_global_de_compras_2023_milhoes_eur', (select VALOR from pf where ID = 'COM_VOLUME_2023'),
  'reducao_do_volume_global_de_compras_2025_pct', -1 * (select VALOR from pf where ID = 'COM_VOLUME_VAR'),
  'volume_da_direcao_de_compras_2025_milhoes_eur', (select VALOR from pf where ID = 'COM_VOLUME_DC_2025'),
  'volume_da_direcao_de_compras_2024_milhoes_eur', (select VALOR from pf where ID = 'COM_VOLUME_DC_2024'),
  'reducao_do_volume_da_direcao_de_compras_2025_pct', -1 * (select VALOR from pf where ID = 'COM_VOLUME_DC_VAR'),
  'processos_de_compra_adjudicados_2025_n', (select VALOR from pf where ID = 'COM_PROCESSOS_2025'),
  'processos_de_compra_adjudicados_2024_n', (select VALOR from pf where ID = 'COM_PROCESSOS_2024'),
  'processos_adjudicados_pela_direcao_de_compras_2025_n', (select VALOR from pf where ID = 'COM_PROCESSOS_DC_2025'),
  'tempo_medio_de_pagamento_de_faturas_2025_dias', (select VALOR from pf where ID = 'COM_PAGAMENTO_DIAS'),
  'prazos_de_pagamento_da_maioria_das_faturas_texto', '30 e 60 dias',
  'compras_a_fornecedores_locais_em_portugal_2025_pct', (select VALOR from pf where ID = 'COM_LOCAIS_PT'),
  'compras_a_fornecedores_locais_no_chile_2025_pct', (select VALOR from pf where ID = 'COM_LOCAIS_CL')
), array_construct('CORE.REN_COM_ANOS', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Compras e fornecedores · Fornecedores
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'compras/fornecedores', object_construct(
  'fornecedores_qualificados_2025_n', (select VALOR from pf where ID = 'COM_QUALIFICADOS_2025'),
  'fornecedores_qualificados_2024_n', (select VALOR from pf where ID = 'COM_QUALIFICADOS_2024'),
  'fornecedores_qualificados_2023_n', (select VALOR from pf where ID = 'COM_QUALIFICADOS_2023'),
  'qualificacoes_de_fornecedores_2025_n', (select VALOR from pf where ID = 'COM_QUALIFICACOES_2025'),
  'aumento_das_qualificacoes_2025_pct', (select VALOR from pf where ID = 'COM_QUALIFICACOES_VAR'),
  'fornecedores_qualificados_de_nivel_1_pct', (select VALOR from pf where ID = 'COM_NIVEL_1'),
  'fornecedores_qualificados_de_nivel_2_pct', (select VALOR from pf where ID = 'COM_NIVEL_2'),
  'fornecedores_qualificados_de_nivel_3_pct', (select VALOR from pf where ID = 'COM_NIVEL_3'),
  'volume_contratado_a_fornecedores_com_metas_sbti_2025_pct', (select VALOR from pf where ID = 'COM_SBTI_2025'),
  'meta_de_volume_contratado_com_metas_sbti_ate_2030_pct', (select VALOR from pf where ID = 'COM_SBTI_META'),
  'participantes_da_academia_de_sustentabilidade_desde_2024_n', (select VALOR from pf where ID = 'COM_ACADEMIA')
), array_construct('CORE.REN_COM_ANOS', 'CORE.REN_COM_NIVEIS', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Compras e fornecedores · Contratos (the contracts on BASE; counts, sums and end dates are our calculations)
insert into REN_PAGE_FACTS
with c as (select *, dateadd(day, PRAZO_DIAS, DATA_CELEBRACAO) FIM, regexp_replace(OBJETO, '^PC-[0-9]{4}-[0-9]+ - ', '') OBJ from CORE.REN_COM_CONTRATOS)
select 'compras/contratos', object_construct(
  'contratos_celebrados_desde_2024_n_calculado', (select count(*) from c),
  'valor_dos_contratos_desde_2024_milhoes_eur_calculado', (select round(sum(PRECO_EUR) / 1e6, 2) from c),
  'contratos_celebrados_em_2024_n_calculado', (select count(*) from c where year(DATA_CELEBRACAO) = 2024),
  'contratos_celebrados_em_2025_n_calculado', (select count(*) from c where year(DATA_CELEBRACAO) = 2025),
  'contratos_celebrados_em_2026_n_calculado', (select count(*) from c where year(DATA_CELEBRACAO) = 2026),
  'valor_dos_contratos_de_2024_milhoes_eur_calculado', (select round(sum(PRECO_EUR) / 1e6, 2) from c where year(DATA_CELEBRACAO) = 2024),
  'valor_dos_contratos_de_2025_milhoes_eur_calculado', (select round(sum(PRECO_EUR) / 1e6, 2) from c where year(DATA_CELEBRACAO) = 2025),
  'valor_dos_contratos_de_2026_milhoes_eur_calculado', (select round(sum(PRECO_EUR) / 1e6, 2) from c where year(DATA_CELEBRACAO) = 2026),
  'contratos_em_execucao_n_calculado', (select count_if(FIM >= current_date()) from c),
  'contratos_que_terminam_nos_proximos_180_dias_n_calculado', (select count_if(FIM between current_date() and dateadd(day, 180, current_date())) from c),
  'maior_contrato_desde_2024_texto', (select max_by(OBJ, PRECO_EUR) from c),
  'empresa_do_maior_contrato_texto', (select max_by(EMPRESA, PRECO_EUR) from c),
  'preco_contratual_do_maior_contrato_eur', (select max(PRECO_EUR) from c),
  'contratos_da_ren_rede_eletrica_desde_2024_n_calculado', (select count_if(EMPRESA = 'REN Rede Elétrica') from c),
  'contratos_por_concurso_limitado_por_previa_qualificacao_n_calculado', (select count_if(PROCEDIMENTO = 'Concurso limitado por prévia qualificação') from c),
  'contratos_por_ajuste_direto_n_calculado', (select count_if(PROCEDIMENTO like 'Ajuste Direto%') from c)
), array_construct('CORE.REN_COM_CONTRATOS');

-- Empresa · Regulação · Proveitos permitidos
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'regulacao/proveitos', object_construct(
  'proveitos_permitidos_da_ren_na_eletricidade_2026_mil_eur', (select VALOR from pf where ID = 'REG_EE_REN_PP_2026'),
  'transporte_de_energia_eletrica_com_ajustamentos_2026_mil_eur', (select VALOR from pf where ID = 'REG_EE_TEE_PP_2026'),
  'transporte_de_energia_eletrica_com_ajustamentos_2025_mil_eur', (select VALOR from pf where ID = 'REG_EE_TEE_PP_2025'),
  'variacao_do_transporte_de_energia_eletrica_com_ajustamentos_2026_pct', (select VALOR from pf where ID = 'REG_EE_TEE_PP_VAR_2026'),
  'transporte_de_energia_eletrica_sem_ajustamentos_2026_mil_eur', (select VALOR from pf where ID = 'REG_EE_TEE_PP_SAJ_2026'),
  'transporte_de_energia_eletrica_sem_ajustamentos_2025_mil_eur', (select VALOR from pf where ID = 'REG_EE_TEE_PP_SAJ_2025'),
  'gestao_global_do_sistema_com_ajustamentos_2026_mil_eur', (select VALOR from pf where ID = 'REG_EE_GGS_PP_2026'),
  'gestao_global_do_sistema_com_ajustamentos_2025_mil_eur', (select VALOR from pf where ID = 'REG_EE_GGS_PP_2025'),
  'aumento_da_gestao_global_do_sistema_2026_pct', (select VALOR from pf where ID = 'REG_EE_GGS_PP_VAR_2026'),
  'taxa_de_remuneracao_dos_ativos_da_eletricidade_2026_pct', (select VALOR from pf where ID = 'REG_EE_WACC_TEE_2026'),
  'taxa_de_remuneracao_dos_ativos_da_eletricidade_2025_pct', (select VALOR from pf where ID = 'REG_EE_WACC_TEE_2025'),
  'taxa_de_remuneracao_dos_ativos_de_alta_pressao_do_gas_2026_2027_pct', (select VALOR from pf where ID = 'REG_GN_WACC_AP_2627'),
  'transporte_de_gas_ano_gas_2026_2027_mil_eur', (select VALOR from pf where ID = 'REG_GN_TRANSP_PP_2627'),
  'transporte_de_gas_ano_gas_2025_2026_mil_eur', (select VALOR from pf where ID = 'REG_GN_TRANSP_PP_2526'),
  'aumento_do_transporte_de_gas_2026_2027_pct', (select VALOR from pf where ID = 'REG_GN_TRANSP_PP_VAR_2627'),
  'terminal_de_gnl_ano_gas_2026_2027_mil_eur', (select VALOR from pf where ID = 'REG_GN_GNL_PP_2627'),
  'terminal_de_gnl_ano_gas_2025_2026_mil_eur', (select VALOR from pf where ID = 'REG_GN_GNL_PP_2526'),
  'reducao_do_terminal_de_gnl_2026_2027_pct', -1 * (select VALOR from pf where ID = 'REG_GN_GNL_PP_VAR_2627'),
  'armazenamento_subterraneo_ano_gas_2026_2027_mil_eur', (select VALOR from pf where ID = 'REG_GN_AS_PP_2627'),
  'gestao_tecnica_global_do_gas_ano_gas_2026_2027_mil_eur', (select VALOR from pf where ID = 'REG_GN_GTG_PP_2627'),
  'aumento_da_gestao_tecnica_global_do_gas_2026_2027_pct', (select VALOR from pf where ID = 'REG_GN_GTG_PP_VAR_2627'),
  'distribuicao_de_gas_da_ren_portgas_ano_gas_2026_2027_mil_eur', (select VALOR from pf where ID = 'REG_GN_PORTGAS_PP_2627'),
  'distribuicao_de_gas_da_ren_portgas_ano_gas_2025_2026_mil_eur', (select VALOR from pf where ID = 'REG_GN_PORTGAS_PP_2526')
), array_construct('CORE.REN_REG_PROVEITOS', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Regulação · Tarifas
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'regulacao/tarifas', object_construct(
  'variacao_da_tarifa_de_uso_da_rede_de_transporte_eletricidade_2026_pct', (select VALOR from pf where ID = 'REG_EE_URT_VAR_2026'),
  'variacao_da_tarifa_de_uso_global_do_sistema_eletricidade_2026_pct', (select VALOR from pf where ID = 'REG_EE_UGS_VAR_2026'),
  'proveitos_a_recuperar_pela_tarifa_urt_2026_mil_eur', (select VALOR from pf where ID = 'REG_EE_URT_REC_2026'),
  'proveitos_a_recuperar_pela_tarifa_urt_2025_mil_eur', (select VALOR from pf where ID = 'REG_EE_URT_REC_2025'),
  'aumento_dos_proveitos_a_recuperar_pela_tarifa_urt_2026_pct', (select VALOR from pf where ID = 'REG_EE_URT_REC_VAR_2026'),
  'proveitos_a_recuperar_pela_tarifa_ugs_da_ren_2026_mil_eur', (select VALOR from pf where ID = 'REG_EE_UGS_ORT_REC_2026'),
  'aumento_dos_proveitos_a_recuperar_pela_tarifa_ugs_da_ren_2026_pct', (select VALOR from pf where ID = 'REG_EE_UGS_REC_VAR_2026'),
  'variacao_da_tarifa_de_transporte_de_gas_2026_2027_pct', (select VALOR from pf where ID = 'REG_GN_URT_VAR_2627'),
  'variacao_da_tarifa_do_terminal_de_gnl_2026_2027_pct', (select VALOR from pf where ID = 'REG_GN_TERMINAL_VAR_2627'),
  'variacao_da_tarifa_do_armazenamento_subterraneo_2026_2027_pct', (select VALOR from pf where ID = 'REG_GN_AS_VAR_2627'),
  'variacao_da_tarifa_de_uso_global_do_sistema_gas_2026_2027_pct', (select VALOR from pf where ID = 'REG_GN_UGS_VAR_2627'),
  'variacao_das_tarifas_de_acesso_em_mat_2026_pct', (select VALOR from pf where ID = 'REG_EE_ACESSO_MAT_VAR_2026'),
  'variacao_das_tarifas_de_acesso_em_btn_2026_pct', (select VALOR from pf where ID = 'REG_EE_ACESSO_BTN_VAR_2026'),
  'variacao_das_tarifas_de_acesso_em_mt_2026_pct', (select VALOR from pf where ID = 'REG_EE_ACESSO_MT_VAR_2026'),
  'variacao_das_tarifas_de_acesso_em_alta_pressao_gas_2026_2027_pct', (select VALOR from pf where ID = 'REG_GN_ACESSO_AP_VAR_2627'),
  'variacao_das_tarifas_de_acesso_em_media_pressao_e_bp_maior_gas_2026_2027_pct', (select VALOR from pf where ID = 'REG_GN_ACESSO_MP_VAR_2627'),
  'variacao_das_tarifas_de_acesso_em_baixa_pressao_gas_2026_2027_pct', (select VALOR from pf where ID = 'REG_GN_ACESSO_BP_VAR_2627')
), array_construct('CORE.REN_REG_TARIFAS', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Regulação · Reporte à ERSE (counts and the next deadline are our calculations)
insert into REN_PAGE_FACTS
with o as (select * from REN_V_REG_OBRIGACOES), nx as (select min(PROXIMO_PRAZO) D from o)
select 'regulacao/reporte', object_construct(
  'obrigacoes_de_reporte_n_calculado', (select count(*) from o),
  'obrigacoes_com_entrega_publica_datada_n_calculado', (select count_if(EVID_TIPO = 'entrega') from o),
  'obrigacoes_com_referencia_publica_n_calculado', (select count_if(EVID_TIPO = 'referencia') from o),
  'obrigacoes_sem_evidencia_publica_n_calculado', (select count_if(EVID_TIPO is null) from o),
  'obrigacoes_com_prazo_em_maio_ou_junho_n_calculado', (select count_if(MES in (5, 6)) from o),
  'obrigacoes_com_prazo_a_15_de_outubro_n_calculado', (select count_if(MES = 10 and DIA = 15) from o),
  'proximo_prazo_calculado', (select to_varchar(D, 'YYYY-MM-DD') from nx),
  'obrigacoes_do_proximo_prazo_texto', (select listagg(OBRIGACAO, '; ') within group (order by ORD) from o where PROXIMO_PRAZO = (select D from nx)),
  'obrigacoes_do_proximo_prazo_n_calculado', (select count(*) from o where PROXIMO_PRAZO = (select D from nx)),
  'prazo_do_relatorio_da_qualidade_de_servico_texto', (select PRAZO_TEXTO from o where ID = 'rqs-121-relatorio-qs-rnt'),
  'relatorio_da_qualidade_de_servico_da_rnt_de_2025_enviado_a_erse_em', (select to_varchar(EVID_DATA, 'YYYY-MM-DD') from o where ID = 'rqs-121-relatorio-qs-rnt'),
  'prazo_da_atualizacao_do_pdirt_texto', (select PRAZO_TEXTO || ', nos anos ímpares' from o where ID = 'dl15-126-4-pdirt'),
  'ultima_proposta_do_pdirt_apresentada_a_erse_em', (select to_varchar(EVID_DATA, 'YYYY-MM-DD') from o where ID = 'dl15-126-4-pdirt'),
  'proposta_de_pdird_g_2026_com_data_de', (select to_varchar(EVID_DATA, 'YYYY-MM-DD') from o where ID = 'dl62-89-1-pdird-g')
), array_construct('CORE.REN_REG_OBRIGACOES');

-- Negócios · Garantias de Origem · Emissão (the years follow the latest edition of the EEGO's statistics in REN_GO_EDICAO)
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS),
k as (select ANO Y, MES M, iff(MES = 12, ANO::string, 'de_janeiro_a_' || MES_NOME || '_de_' || ANO) CUR, (ANO - 1)::string P1, (ANO - 2)::string P2 from CORE.REN_GO_EDICAO)
select 'garantias-origem/emissao', object_construct(
  'garantias_emitidas_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Emissão' and ANO = (select Y - 1 from k)),
  'garantias_emitidas_' || (select P2 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Emissão' and ANO = (select Y - 2 from k)),
  'garantias_emitidas_' || (select CUR from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Emissão' and ANO = (select Y from k)),
  'garantias_emitidas_pelo_mes_de_producao_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Emissão pelo mês de produção' and ANO = (select Y - 1 from k)),
  'garantias_emitidas_solar_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_TECNOLOGIAS where TECNOLOGIA = 'Solar' and ANO = (select Y - 1 from k)),
  'garantias_emitidas_solar_' || (select P2 from k) || '_go', (select GO from CORE.REN_GO_TECNOLOGIAS where TECNOLOGIA = 'Solar' and ANO = (select Y - 2 from k)),
  'garantias_emitidas_eolica_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_TECNOLOGIAS where TECNOLOGIA = 'Eólica' and ANO = (select Y - 1 from k)),
  'garantias_emitidas_hidrica_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_TECNOLOGIAS where TECNOLOGIA = 'Hídrica' and ANO = (select Y - 1 from k)),
  'garantias_emitidas_hidrica_' || (select P2 from k) || '_go', (select GO from CORE.REN_GO_TECNOLOGIAS where TECNOLOGIA = 'Hídrica' and ANO = (select Y - 2 from k)),
  'garantias_emitidas_biomassa_biogas_e_outras_renovaveis_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_TECNOLOGIAS where TECNOLOGIA = 'Biomassa, biogás e outras renováveis' and ANO = (select Y - 1 from k)),
  'garantias_emitidas_cogeracao_fossil_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_TECNOLOGIAS where TECNOLOGIA = 'Cogeração fóssil' and ANO = (select Y - 1 from k)),
  'garantias_emitidas_segundo_a_ense_2025_milhoes_go', (select VALOR from pf where ID = 'GO_ENSE_2025_EMISSAO'),
  'entidades_registadas_na_eego_segundo_a_ense_2025_n', (select VALOR from pf where ID = 'GO_ENSE_2025_ENTIDADES_REGISTADAS'),
  'instalacoes_registadas_na_eego_segundo_a_ense_2025_n', (select VALOR from pf where ID = 'GO_ENSE_2025_INSTALACOES_REGISTADAS')
), array_construct('CORE.REN_GO_FLUXOS', 'CORE.REN_GO_TECNOLOGIAS', 'CORE.REN_GO_EDICAO', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Negócios · Garantias de Origem · Transferências (the years follow the latest edition of the EEGO's statistics in REN_GO_EDICAO)
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS),
k as (select ANO Y, MES M, iff(MES = 12, ANO::string, 'de_janeiro_a_' || MES_NOME || '_de_' || ANO) CUR, (ANO - 1)::string P1, (ANO - 2)::string P2 from CORE.REN_GO_EDICAO)
select 'garantias-origem/transferencias', object_construct(
  'garantias_exportadas_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Exportação' and ANO = (select Y - 1 from k)),
  'garantias_exportadas_' || (select P2 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Exportação' and ANO = (select Y - 2 from k)),
  'garantias_exportadas_' || (select CUR from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Exportação' and ANO = (select Y from k)),
  'garantias_importadas_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Importação' and ANO = (select Y - 1 from k)),
  'garantias_importadas_' || (select P2 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Importação' and ANO = (select Y - 2 from k)),
  'garantias_importadas_' || (select CUR from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Importação' and ANO = (select Y from k)),
  'garantias_transferidas_para_a_dgeg_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Transferência para a DGEG' and ANO = (select Y - 1 from k)),
  'garantias_transferidas_para_o_cur_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Transferência para o CUR' and ANO = (select Y - 1 from k)),
  'garantias_transferidas_entre_outras_contas_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Transferência entre outras contas' and ANO = (select Y - 1 from k)),
  'garantias_transferidas_para_a_dgeg_' || (select P2 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Transferência para a DGEG' and ANO = (select Y - 2 from k)),
  'garantias_importadas_de_espanha_2025_milhoes_go', (select VALOR from pf where ID = 'GO_ENSE_2025_IMPORTACAO_ESPANHA'),
  'quota_de_espanha_nas_importacoes_2025_pct', (select VALOR from pf where ID = 'GO_ENSE_2025_IMPORTACAO_ESPANHA_PCT'),
  'paises_de_origem_das_importacoes_2025_n', (select VALOR from pf where ID = 'GO_ENSE_2025_IMPORTACAO_PAISES'),
  'leiloes_da_dgeg_2025_n', (select VALOR from pf where ID = 'GO_ENSE_2025_LEILOES_NUMERO'),
  'garantias_vendidas_nos_leiloes_da_dgeg_2025_milhoes_go', (select VALOR from pf where ID = 'GO_ENSE_2025_LEILOES_VOLUME'),
  'receita_dos_leiloes_da_dgeg_2025_milhoes_eur', (select VALOR from pf where ID = 'GO_ENSE_2025_LEILOES_RECEITA'),
  'leiloes_desde_julho_de_2021_n', (select VALOR from pf where ID = 'GO_RI25_LEILOES_NUMERO'),
  'garantias_colocadas_em_leilao_desde_julho_de_2021_milhoes_go', (select VALOR from pf where ID = 'GO_RI25_LEILOES_VOLUME'),
  'receita_liquida_dos_leiloes_desde_julho_de_2021_cerca_de_milhoes_eur', (select VALOR from pf where ID = 'GO_RI25_LEILOES_RECEITA')
), array_construct('CORE.REN_GO_FLUXOS', 'CORE.REN_GO_TECNOLOGIAS', 'CORE.REN_GO_EDICAO', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Negócios · Garantias de Origem · Cancelamentos (the years follow the latest edition of the EEGO's statistics in REN_GO_EDICAO)
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS),
k as (select ANO Y, MES M, iff(MES = 12, ANO::string, 'de_janeiro_a_' || MES_NOME || '_de_' || ANO) CUR, (ANO - 1)::string P1, (ANO - 2)::string P2 from CORE.REN_GO_EDICAO)
select 'garantias-origem/cancelamentos', object_construct(
  'garantias_canceladas_por_outros_titulares_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Cancelamento por outros titulares' and ANO = (select Y - 1 from k)),
  'garantias_canceladas_pelo_cur_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Cancelamento pelo CUR' and ANO = (select Y - 1 from k)),
  'garantias_canceladas_por_outros_titulares_' || (select P2 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Cancelamento por outros titulares' and ANO = (select Y - 2 from k)),
  'garantias_canceladas_pelo_cur_' || (select P2 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Cancelamento pelo CUR' and ANO = (select Y - 2 from k)),
  'garantias_canceladas_por_outros_titulares_' || (select CUR from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Cancelamento por outros titulares' and ANO = (select Y from k)),
  'garantias_canceladas_pelo_cur_' || (select CUR from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Cancelamento pelo CUR' and ANO = (select Y from k)),
  'garantias_expiradas_' || (select P1 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Expiradas' and ANO = (select Y - 1 from k)),
  'garantias_expiradas_' || (select P2 from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Expiradas' and ANO = (select Y - 2 from k)),
  'garantias_expiradas_' || (select CUR from k) || '_go', (select GO from CORE.REN_GO_FLUXOS where FLUXO = 'Expiradas' and ANO = (select Y from k)),
  'garantias_canceladas_segundo_a_ense_2025_milhoes_go', (select VALOR from pf where ID = 'GO_ENSE_2025_CANCELAMENTO'),
  'operacoes_de_cancelamento_segundo_a_ense_2025_n', (select VALOR from pf where ID = 'GO_ENSE_2025_CANCELAMENTO_OPERACOES'),
  'consumo_de_eletricidade_nao_coberto_por_garantias_de_origem_2025_pct', (select VALOR from pf where ID = 'GO_AIB_PT_CONSUMO_NAO_RASTREADO_2025_PCT')
), array_construct('CORE.REN_GO_FLUXOS', 'CORE.REN_GO_TECNOLOGIAS', 'CORE.REN_GO_EDICAO', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Sustentabilidade · Emissões
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'sustentabilidade/emissoes', object_construct(
  'emissoes_de_ambitos_1_e_2_2025_tco2eq', (select VALOR from pf where ID = 'SUS_A12_2025'),
  'emissoes_de_ambitos_1_e_2_2024_tco2eq', (select VALOR from pf where ID = 'SUS_A12_2024'),
  'emissoes_de_ambitos_1_e_2_2023_tco2eq', (select VALOR from pf where ID = 'SUS_A12_2023'),
  'emissoes_de_ambito_1_2025_tco2eq', (select VALOR from pf where ID = 'SUS_A1_2025'),
  'emissoes_de_ambito_1_2024_tco2eq', (select VALOR from pf where ID = 'SUS_A1_2024'),
  'reducao_do_ambito_1_em_2025_tco2eq', -1 * (select VALOR from pf where ID = 'SUS_A1_VAR'),
  'emissoes_de_ambito_2_2025_tco2eq', (select VALOR from pf where ID = 'SUS_A2_2025'),
  'emissoes_de_ambito_2_sem_garantias_de_origem_2025_tco2eq', (select VALOR from pf where ID = 'SUS_A2_SEM_GO_2025'),
  'aumento_do_ambito_2_em_2025_tco2eq', (select VALOR from pf where ID = 'SUS_A2_VAR'),
  'emissoes_neutralizadas_por_garantias_de_origem_2025_tco2eq', (select VALOR from pf where ID = 'SUS_GO_TCO2_2025'),
  'garantias_de_origem_compradas_2025_mwh', (select VALOR from pf where ID = 'SUS_GO_MWH'),
  'fator_de_emissao_da_energia_transportada_na_rnt_2025_gco2_kwh', (select VALOR from pf where ID = 'SUS_FE_2025'),
  'aumento_da_producao_de_eletricidade_a_gas_natural_em_2025_pct', (select VALOR from pf where ID = 'SUS_APAGAO_GAS'),
  'emissoes_de_ambito_3_2025_tco2eq', (select VALOR from pf where ID = 'SUS_A3_2025'),
  'reducao_do_ambito_3_em_2025_tco2eq', -1 * (select VALOR from pf where ID = 'SUS_A3_VAR'),
  'emissoes_totais_2025_tco2eq', (select VALOR from pf where ID = 'SUS_TOTAL_2025'),
  'emissoes_totais_2024_tco2eq', (select VALOR from pf where ID = 'SUS_TOTAL_2024'),
  'ambitos_1_e_2_no_ano_base_de_2019_tco2eq', (select VALOR from pf where ID = 'SUS_META_A12_BASE'),
  'meta_dos_ambitos_1_e_2_para_2030_tco2eq', (select VALOR from pf where ID = 'SUS_META_A12'),
  'ambitos_1_e_2_em_2025_face_a_2019_pct', (select VALOR from pf where ID = 'SUS_META_A12_STATUS'),
  'reducao_comprometida_dos_ambitos_1_e_2_ate_2030_face_a_2019_pct', -1 * (select VALOR from pf where ID = 'SUS_META_A12_PCT'),
  'reducao_comprometida_do_ambito_3_ate_2030_face_a_2021_pct', -1 * (select VALOR from pf where ID = 'SUS_META_A3_PCT'),
  'desempenho_face_a_meta_dos_ambitos_1_e_2_pct', (select VALOR from pf where ID = 'SUS_COMP_A12'),
  'ambito_3_no_ano_base_de_2021_tco2eq', (select VALOR from pf where ID = 'SUS_META_A3_BASE'),
  'meta_do_ambito_3_para_2030_tco2eq', (select VALOR from pf where ID = 'SUS_META_A3'),
  'ambito_3_em_2025_face_a_2021_pct', (select VALOR from pf where ID = 'SUS_META_A3_STATUS'),
  'desempenho_face_a_meta_do_ambito_3_pct', (select VALOR from pf where ID = 'SUS_COMP_A3'),
  'neutralidade_carbonica_das_operacoes_ano', (select VALOR from pf where ID = 'SUS_NEUTRALIDADE'),
  'emissoes_de_ambitos_1_e_2_de_janeiro_a_setembro_de_2026_tco2eq', (select VALOR from pf where ID = 'SUS_A12_9M26'),
  'emissoes_de_ambitos_1_e_2_de_janeiro_a_setembro_de_2025_tco2eq', (select VALOR from pf where ID = 'SUS_A12_9M25')
), array_construct('CORE.REN_SUS_EMISSOES', 'CORE.REN_SUS_METAS', 'CORE.REN_SUS_COMPROMISSOS', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Sustentabilidade · Metano e SF6
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'sustentabilidade/metano', object_construct(
  'emissoes_de_metano_2025_tco2eq', (select VALOR from pf where ID = 'SUS_CH4_2025'),
  'emissoes_de_metano_2024_tco2eq', (select VALOR from pf where ID = 'SUS_CH4_2024'),
  'emissoes_de_metano_2023_tco2eq', (select VALOR from pf where ID = 'SUS_CH4_2023'),
  'reducao_do_metano_face_a_2024_pct', -1 * (select VALOR from pf where ID = 'SUS_CH4_VAR'),
  'metano_em_2025_acima_do_ano_base_de_2023_pct', (select VALOR from pf where ID = 'SUS_META_CH4_STATUS'),
  'reducao_comprometida_do_metano_ate_2030_face_a_2023_pct', -1 * (select VALOR from pf where ID = 'SUS_META_CH4_PCT'),
  'desempenho_face_a_meta_do_metano_pct', (select VALOR from pf where ID = 'SUS_COMP_CH4'),
  'metano_da_ren_portgas_2025_tco2eq', (select VALOR from pf where ID = 'SUS_CH4_PORTGAS_2025'),
  'metano_da_ren_gasodutos_2025_tco2eq', (select VALOR from pf where ID = 'SUS_CH4_GASODUTOS_2025'),
  'metano_da_ren_armazenagem_2025_tco2eq', (select VALOR from pf where ID = 'SUS_CH4_ARMAZENAGEM_2025'),
  'metano_da_ren_atlantico_2025_tco2eq', (select VALOR from pf where ID = 'SUS_CH4_ATLANTICO_2025'),
  'emissoes_de_sf6_2025_tco2eq', (select VALOR from pf where ID = 'SUS_SF6_2025'),
  'emissoes_de_sf6_2024_tco2eq', (select VALOR from pf where ID = 'SUS_SF6_2024'),
  'emissoes_de_sf6_2023_tco2eq', (select VALOR from pf where ID = 'SUS_SF6_2023'),
  'aumento_do_sf6_face_a_2024_pct', (select VALOR from pf where ID = 'SUS_SF6_VAR'),
  'aumento_do_sf6_na_rnt_pct', (select VALOR from pf where ID = 'SUS_SF6_RNT_VAR'),
  'reducao_do_sf6_na_transemel_pct', -1 * (select VALOR from pf where ID = 'SUS_SF6_TM_VAR'),
  'sf6_em_2025_face_a_2023_pct', (select VALOR from pf where ID = 'SUS_META_SF6_STATUS'),
  'meta_de_sf6_para_2030_tco2eq', (select VALOR from pf where ID = 'SUS_META_SF6'),
  'reducao_comprometida_do_sf6_ate_2030_face_a_2023_pct', -1 * (select VALOR from pf where ID = 'SUS_META_SF6_PCT'),
  'massa_de_sf6_instalada_2025_ton', (select VALOR from pf where ID = 'SUS_SF6_MASSA_2025'),
  'taxa_de_fuga_de_sf6_2025_pct', (select VALOR from pf where ID = 'SUS_SF6_FUGA_2025'),
  'taxa_de_fuga_de_sf6_2023_pct', (select VALOR from pf where ID = 'SUS_SF6_FUGA_2023'),
  'transformadores_de_400_kv_sem_sf6_instalados_em_2025_n', (select VALOR from pf where ID = 'SUS_SF6_TTSA'),
  'nivel_medio_de_relato_ogmp_2025_nivel', (select VALOR from pf where ID = 'SUS_OGMP_NIVEL'),
  'anos_consecutivos_com_o_gold_standard_reporting_da_ogmp_anos', (select VALOR from pf where ID = 'SUS_OGMP_ANOS'),
  'empresas_com_o_gold_standard_reporting_pct', (select VALOR from pf where ID = 'SUS_OGMP_PCT_EMPRESAS'),
  'estacoes_da_rede_de_transporte_de_gas_monitorizadas_em_2025_n', (select VALOR from pf where ID = 'SUS_LDAR_ESTACOES')
), array_construct('CORE.REN_SUS_METANO', 'CORE.REN_SUS_SF6', 'CORE.REN_SUS_METAS', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Sustentabilidade · Energia e água
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'sustentabilidade/energia-agua', object_construct(
  'consumo_de_energia_2025_mwh', (select VALOR from pf where ID = 'SUS_ENERGIA_2025'),
  'consumo_de_energia_2024_mwh', (select VALOR from pf where ID = 'SUS_ENERGIA_2024'),
  'aumento_do_consumo_de_energia_em_2025_mwh', (select VALOR from pf where ID = 'SUS_ENERGIA_VAR_MWH'),
  'peso_das_perdas_na_rede_eletrica_no_consumo_de_energia_2025_pct', (select VALOR from pf where ID = 'SUS_ENERGIA_PERDAS_PCT'),
  'perdas_na_rnt_2025_pct', (select VALOR from pf where ID = 'SUS_PERDAS_RNT_PCT_2025'),
  'perdas_na_rnt_2024_pct', (select VALOR from pf where ID = 'SUS_PERDAS_RNT_PCT_2024'),
  'energia_transportada_na_rnt_2025_twh', (select VALOR from pf where ID = 'SUS_RNT_TWH_2025'),
  'energia_transportada_na_rnt_2024_twh', (select VALOR from pf where ID = 'SUS_RNT_TWH_2024'),
  'consumo_sem_perdas_e_sem_producao_renovavel_2025_mwh', (select VALOR from pf where ID = 'SUS_ENERGIA_OP_2025'),
  'consumo_sem_perdas_e_sem_producao_renovavel_2021_mwh', (select VALOR from pf where ID = 'SUS_ENERGIA_OP_2021'),
  'reducao_do_consumo_sem_perdas_face_a_2021_pct', -1 * (select VALOR from pf where ID = 'SUS_ENERGIA_OP_VAR_2021'),
  'reducao_comprometida_do_consumo_sem_perdas_ate_2030_face_a_2021_pct', -1 * (select VALOR from pf where ID = 'SUS_META_ENERGIA'),
  'energia_renovavel_no_consumo_2025_pct', (select VALOR from pf where ID = 'SUS_ENERGIA_RENOVAVEL_2025'),
  'energia_renovavel_no_consumo_2024_pct', (select VALOR from pf where ID = 'SUS_ENERGIA_RENOVAVEL_2024'),
  'capacidade_instalada_de_autoconsumo_mw', (select VALOR from pf where ID = 'SUS_AUTOCONSUMO_MW'),
  'capacidade_de_autoconsumo_instalada_em_2025_mw', (select VALOR from pf where ID = 'SUS_AUTOCONSUMO_2025_MW'),
  'compromisso_de_autoconsumo_ate_2030_mw', (select VALOR from pf where ID = 'SUS_META_AUTOCONSUMO'),
  'frota_eletrificada_2025_pct', (select VALOR from pf where ID = 'SUS_FROTA_ELETRIFICADA'),
  'agua_consumida_2025_m3', (select VALOR from pf where ID = 'SUS_AGUA_2025'),
  'agua_consumida_2024_m3', (select VALOR from pf where ID = 'SUS_AGUA_2024'),
  'agua_consumida_2022_m3', (select VALOR from pf where ID = 'SUS_AGUA_2022'),
  'reducao_da_agua_face_a_2022_pct', -1 * (select VALOR from pf where ID = 'SUS_AGUA_VAR_2022'),
  'reducao_da_agua_face_a_2022_m3', -1 * (select VALOR from pf where ID = 'SUS_AGUA_VAR_2022_M3'),
  'reducao_comprometida_da_agua_ate_2030_face_a_2022_pct', -1 * (select VALOR from pf where ID = 'SUS_META_AGUA'),
  'residuos_produzidos_e_valorizados_2025_ton', (select VALOR from pf where ID = 'SUS_RESIDUOS_2025'),
  'consumo_de_energia_de_janeiro_a_setembro_de_2026_mwh', (select VALOR from pf where ID = 'SUS_ENERGIA_9M26'),
  'consumo_de_energia_de_janeiro_a_setembro_de_2025_mwh', (select VALOR from pf where ID = 'SUS_ENERGIA_9M25')
), array_construct('CORE.REN_SUS_ENERGIA', 'CORE.REN_SUS_AGUA', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Sustentabilidade · Indicadores ESG
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'sustentabilidade/indicadores', object_construct(
  'pontuacao_no_corporate_sustainability_assessment_da_sp_2025_pontos', (select VALOR from pf where ID = 'SUS_CSA_2025'),
  'subida_da_pontuacao_da_sp_face_a_2024_pontos', (select VALOR from pf where ID = 'SUS_CSA_SUBIDA'),
  'notacao_cdp_climate_change_2025_texto', 'A',
  'notacao_esg_da_msci_2025_texto', 'AAA',
  'estatuto_no_iss_2025_texto', 'Prime',
  'notacao_cdp_supplier_engagement_2025_texto', 'A',
  'volume_de_negocios_alinhado_com_a_taxonomia_2025_pct', (select VALOR from pf where ID = 'SUS_TAX_VN_2025'),
  'capex_alinhado_com_a_taxonomia_2025_pct', (select VALOR from pf where ID = 'SUS_TAX_CAPEX_2025'),
  'capex_alinhado_com_a_taxonomia_2024_pct', (select VALOR from pf where ID = 'SUS_TAX_CAPEX_2024'),
  'opex_alinhado_com_a_taxonomia_2025_pct', (select VALOR from pf where ID = 'SUS_TAX_OPEX_2025'),
  'capex_alinhado_com_a_taxonomia_de_janeiro_a_setembro_de_2026_pct', (select VALOR from pf where ID = 'SUS_TAX_CAPEX_9M26'),
  'capex_alinhado_com_a_taxonomia_de_janeiro_a_setembro_de_2025_pct', (select VALOR from pf where ID = 'SUS_TAX_CAPEX_9M25'),
  'volume_de_negocios_alinhado_com_a_taxonomia_de_janeiro_a_setembro_de_2026_pct', (select VALOR from pf where ID = 'SUS_TAX_VN_9M26'),
  'compras_a_fornecedores_alinhados_com_o_sbti_2025_pct', (select VALOR from pf where ID = 'SUS_SBTI_2025'),
  'desempenho_face_a_meta_de_compras_sbti_pct', (select VALOR from pf where ID = 'SUS_COMP_SBTI'),
  'mulheres_na_gestao_de_primeira_linha_2025_pct', (select VALOR from pf where ID = 'PES_GESTAO_MULHERES'),
  'colaboradores_com_formacao_esg_pct', (select VALOR from pf where ID = 'PES_FORMACAO_ESG'),
  'nivel_medio_de_relato_ogmp_2025_nivel', (select VALOR from pf where ID = 'SUS_OGMP_NIVEL'),
  'empresas_mais_sustentaveis_do_mundo_da_revista_time_n', (select VALOR from pf where ID = 'SUS_TIME'),
  'investimento_em_conservacao_ambiental_de_janeiro_a_setembro_de_2026_milhoes_eur', (select VALOR from pf where ID = 'SUS_CONSERVACAO_9M26')
), array_construct('CORE.REN_SUS_NOTACOES', 'CORE.REN_SUS_TAXONOMIA', 'CORE.REN_SUS_COMPROMISSOS', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Pessoas e segurança · Colaboradores
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'pessoas/colaboradores', object_construct(
  'colaboradores_no_fim_de_2025_n', (select VALOR from pf where ID = 'PES_TOTAL_2025'),
  'colaboradores_no_fim_de_2024_n', (select VALOR from pf where ID = 'PES_TOTAL_2024'),
  'colaboradores_no_fim_de_2023_n', (select VALOR from pf where ID = 'PES_TOTAL_2023'),
  'colaboradores_em_setembro_de_2026_n', (select VALOR from pf where ID = 'PES_TOTAL_9M26'),
  'crescimento_de_setembro_de_2025_a_setembro_de_2026_pct', (select VALOR from pf where ID = 'PES_TOTAL_9M26_VAR'),
  'colaboradores_em_portugal_no_fim_de_2025_n', (select VALOR from pf where ID = 'PES_PORTUGAL'),
  'colaboradores_no_chile_no_fim_de_2025_n', (select VALOR from pf where ID = 'PES_CHILE'),
  'mulheres_no_fim_de_2025_n', (select VALOR from pf where ID = 'PES_MULHERES_2025'),
  'mulheres_no_total_de_colaboradores_2025_pct', (select VALOR from pf where ID = 'PES_MULHERES_PCT'),
  'colaboradores_do_quadro_permanente_no_fim_de_2025_n', (select VALOR from pf where ID = 'PES_PERMANENTES_2025'),
  'idade_media_2025_anos', (select VALOR from pf where ID = 'PES_IDADE_2025'),
  'idade_media_2023_anos', (select VALOR from pf where ID = 'PES_IDADE_2023'),
  'antiguidade_media_2025_anos', (select VALOR from pf where ID = 'PES_ANTIGUIDADE_2025'),
  'novos_colaboradores_em_2025_n', (select VALOR from pf where ID = 'PES_ENTRADAS_2025'),
  'saidas_de_colaboradores_em_2025_n', (select VALOR from pf where ID = 'PES_SAIDAS_2025'),
  'taxa_de_rotatividade_2025_pct', (select VALOR from pf where ID = 'PES_ROTATIVIDADE_2025'),
  'taxa_de_rotatividade_2024_pct', (select VALOR from pf where ID = 'PES_ROTATIVIDADE_2024'),
  'taxa_de_saidas_voluntarias_2025_pct', (select VALOR from pf where ID = 'PES_SAIDAS_VOLUNTARIAS'),
  'taxa_de_novas_contratacoes_2025_pct', (select VALOR from pf where ID = 'PES_CONTRATACOES_2025'),
  'taxa_de_recrutamento_interno_2025_pct', (select VALOR from pf where ID = 'PES_RECRUTAMENTO_INTERNO'),
  'colaboradores_com_horario_flexivel_cerca_de_pct', (select VALOR from pf where ID = 'PES_FLEXIVEL'),
  'colaboradores_com_formacao_superior_2025_pct', (select VALOR from pf where ID = 'PES_LICENCIADOS'),
  'colaboradores_em_areas_stem_2025_n', (select VALOR from pf where ID = 'PES_STEM'),
  'colaboradores_em_areas_stem_cerca_de_pct', (select VALOR from pf where ID = 'PES_STEM_PCT')
), array_construct('CORE.REN_PES_SERIES', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Pessoas e segurança · Formação e talento
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'pessoas/formacao', object_construct(
  'horas_de_formacao_2025_horas', (select VALOR from pf where ID = 'PES_HORAS_2025'),
  'horas_de_formacao_2024_horas', (select VALOR from pf where ID = 'PES_HORAS_2024'),
  'horas_de_formacao_2023_horas', (select VALOR from pf where ID = 'PES_HORAS_2023'),
  'media_de_horas_de_formacao_por_colaborador_2025_horas', (select VALOR from pf where ID = 'PES_MEDIA_HORAS_2025'),
  'media_de_horas_de_formacao_por_colaborador_2024_horas', (select VALOR from pf where ID = 'PES_MEDIA_HORAS_2024'),
  'colaboradores_com_formacao_2025_pct', (select VALOR from pf where ID = 'PES_COM_FORMACAO'),
  'participacoes_em_formacao_2025_n', (select VALOR from pf where ID = 'PES_PARTICIPANTES_2025'),
  'horas_de_formacao_tecnica_2025_horas', (select VALOR from pf where ID = 'PES_AREA_TECNICA_2025'),
  'horas_de_formacao_tecnica_2024_horas', (select VALOR from pf where ID = 'PES_AREA_TECNICA_2024'),
  'eficacia_da_formacao_2025_pct', (select VALOR from pf where ID = 'PES_EFICACIA'),
  'satisfacao_com_a_formacao_2025_pct', (select VALOR from pf where ID = 'PES_SATISFACAO_FORMACAO'),
  'valor_medio_investido_em_formacao_e_desenvolvimento_por_colaborador_eur', (select VALOR from pf where ID = 'PES_INVESTIMENTO_COLAB'),
  'investimento_em_formacao_em_2025_milhoes_eur', (select VALOR from pf where ID = 'PES_FORMACAO_INVESTIDA'),
  'compromisso_de_investimento_em_formacao_de_2024_a_2027_milhoes_eur', (select VALOR from pf where ID = 'PES_META_FORMACAO'),
  'desempenho_face_ao_compromisso_de_formacao_pct', (select VALOR from pf where ID = 'PES_FORMACAO_PROGRESSO'),
  'colaboradores_com_formacao_esg_pct', (select VALOR from pf where ID = 'PES_FORMACAO_ESG'),
  'trainees_em_2025_n', (select VALOR from pf where ID = 'PES_TRAINEES'),
  'trainees_integrados_na_empresa_pct', (select VALOR from pf where ID = 'PES_TRAINEES_INTEGRADOS'),
  'participacoes_em_eventos_e_feiras_de_emprego_2025_n', (select VALOR from pf where ID = 'PES_FEIRAS')
), array_construct('CORE.REN_PES_SERIES', 'CORE.REN_PES_FORMACAO_AREAS', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- Empresa · Pessoas e segurança · Segurança no trabalho
insert into REN_PAGE_FACTS
with pf as (select ID, VALOR from CORE.REN_EMP_PUBLISHED_FACTS)
select 'pessoas/seguranca', object_construct(
  'acidentes_mortais_em_2025_n', (select VALOR from pf where ID = 'PES_SEG_MORTAIS'),
  'acidentes_com_baixa_de_colaboradores_da_ren_em_2025_n', (select VALOR from pf where ID = 'PES_SEG_ACIDENTES_REN'),
  'dias_perdidos_pelos_colaboradores_da_ren_em_2025_n', (select VALOR from pf where ID = 'PES_SEG_DIAS_REN'),
  'acidentes_com_baixa_de_prestadores_de_servicos_em_2025_n', (select VALOR from pf where ID = 'PES_SEG_ACIDENTES_EPS'),
  'dias_perdidos_pelos_prestadores_de_servicos_em_2025_n', (select VALOR from pf where ID = 'PES_SEG_DIAS_EPS'),
  'indice_de_frequencia_global_2025_por_milhao_de_horas', (select VALOR from pf where ID = 'PES_IF_GLOBAL_2025'),
  'indice_de_frequencia_global_2024_por_milhao_de_horas', (select VALOR from pf where ID = 'PES_IF_GLOBAL_2024'),
  'indice_de_frequencia_global_2023_por_milhao_de_horas', (select VALOR from pf where ID = 'PES_IF_GLOBAL_2023'),
  'indice_de_frequencia_dos_prestadores_de_servicos_2025_por_milhao_de_horas', (select VALOR from pf where ID = 'PES_IF_EPS_2025'),
  'indice_de_frequencia_dos_colaboradores_da_ren_2025_por_milhao_de_horas', (select VALOR from pf where ID = 'PES_IF_REN_2025'),
  'indice_de_gravidade_global_2025_por_milhao_de_horas', (select VALOR from pf where ID = 'PES_IG_GLOBAL_2025'),
  'indice_de_gravidade_global_2024_por_milhao_de_horas', (select VALOR from pf where ID = 'PES_IG_GLOBAL_2024'),
  'indice_de_gravidade_dos_prestadores_de_servicos_2025_por_milhao_de_horas', (select VALOR from pf where ID = 'PES_IG_EPS_2025'),
  'indice_de_gravidade_dos_colaboradores_da_ren_2025_por_milhao_de_horas', (select VALOR from pf where ID = 'PES_IG_REN_2025'),
  'reducao_do_indice_de_frequencia_dos_prestadores_de_servicos_em_2025_pct', -1 * (select VALOR from pf where ID = 'PES_IF_EPS_VAR'),
  'aumento_do_indice_de_gravidade_dos_prestadores_de_servicos_em_2025_pct', (select VALOR from pf where ID = 'PES_IG_EPS_VAR'),
  'indice_de_frequencia_global_de_janeiro_a_setembro_de_2026_por_milhao_de_horas', (select VALOR from pf where ID = 'PES_IF_GLOBAL_9M26'),
  'indice_de_frequencia_global_de_janeiro_a_setembro_de_2025_por_milhao_de_horas', (select VALOR from pf where ID = 'PES_IF_GLOBAL_9M25'),
  'aumento_do_indice_de_frequencia_de_janeiro_a_setembro_de_2026_pct', (select VALOR from pf where ID = 'PES_IF_9M26_VAR'),
  'casos_de_doenca_ocupacional_em_2025_n', (select VALOR from pf where ID = 'PES_SEG_DOENCA'),
  'taxa_de_absentismo_2025_pct', (select VALOR from pf where ID = 'PES_ABSENTISMO_2025'),
  'taxa_de_absentismo_por_doenca_2025_pct', (select VALOR from pf where ID = 'PES_ABSENTISMO_DOENCA'),
  'incidentes_tecnicos_investigados_na_rnt_em_2025_n', (select VALOR from pf where ID = 'PES_INCIDENTES_INVESTIGADOS'),
  'transemel_texto', 'ultrapassou um milhão de horas trabalhadas sem acidentes ou doenças profissionais'
), array_construct('CORE.REN_PES_SEGURANCA', 'CORE.REN_PES_ACIDENTES', 'CORE.REN_EMP_PUBLISHED_FACTS');

-- The readings: a title and two points per page, written from the page's facts only, then checked and rewritten once.
create or replace table REN_PAGE_PROMPTS as
select ROUTE, FACTS, SOURCES,
  'És o analista da REN que escreve a leitura curta da página «' || ROUTE || '» do portal REN Insights. ' ||
  case when ROUTE like 'sistema-gas/%' then
      'A REN opera a rede de transporte de gás e é o Gestor Técnico Global do sistema nacional de gás; só compra ou vende gás nas ações de compensação que equilibram a rede.\n'
    when ROUTE like 'terminal-gnl/%' or ROUTE like 'armazenamento/%' then
      'A REN opera o terminal de GNL de Sines (REN Atlântico) e o armazenamento subterrâneo do Carriço (REN Armazenagem): recebe, guarda e entrega o gás dos agentes de mercado, sem o comprar nem vender.\n'
    when ROUTE like 'distribuicao/%' then
      'A REN Portgás opera a rede de distribuição de gás em 29 concelhos dos distritos do Porto, de Braga e de Viana do Castelo: liga os clientes, lê os contadores e responde às emergências; não vende gás.\n'
    when ROUTE like 'gases-renovaveis/%' then
      'A REN opera as redes de transporte e de distribuição (REN Portgás) onde o hidrogénio e o biometano podem ser injetados, dentro dos limites que a lei e a ERSE fixam; não produz nem vende estes gases.\n'
    when ROUTE like 'investimento/%' then
      'A REN investe nas redes de transporte de eletricidade e de gás e, através da REN Portgás, na distribuição de gás; os planos de investimento das redes são propostos pela REN e aprovados pelo Governo, depois dos pareceres da ERSE e da DGEG.\n'
    when ROUTE like 'ativos/%' then
      'A REN mantém e renova os ativos das redes de transporte de eletricidade e de gás e, através da REN Portgás, da rede de distribuição de gás, e gere a vegetação nas faixas de servidão das linhas e dos gasodutos; não vende energia.\n'
    when ROUTE like 'territorio/%' then
      'A REN opera as redes de transporte de eletricidade e de gás, que atravessam áreas classificadas e florestas e estão expostas a incêndios e a tempestades; os valores sobre o território que não são da REN são cálculos nossos sobre dados abertos.\n'
    when ROUTE like 'financas/%' then
      'A REN é uma empresa cotada que opera as redes de transporte de eletricidade e de gás e, através da REN Portgás, a distribuição de gás; os seus proveitos são regulados pela ERSE.\n'
    when ROUTE like 'internacional/%' then
      'A REN tem a Transemel, empresa de transporte de eletricidade no Chile, 42,5% da Electrogas, que transporta gás no Chile, e 7,5% da Hidroeléctrica de Cahora Bassa, em Moçambique.\n'
    when ROUTE like 'sustentabilidade/%' then
      'A REN opera as redes de transporte de eletricidade e de gás e, através da REN Portgás, a distribuição de gás; as suas emissões vêm sobretudo das perdas na rede elétrica, do metano das redes de gás e do SF6 dos equipamentos elétricos, e o seu compromisso é a neutralidade carbónica das operações em 2040.\n'
    when ROUTE like 'regulacao/%' then
      'As atividades de rede da REN são reguladas pela ERSE, que fixa todos os anos os proveitos permitidos de cada atividade e as tarifas que os recuperam; a REN não fixa as suas tarifas.\n'
    when ROUTE like 'telecom/%' then
      'A RENTELECOM é a empresa de telecomunicações do Grupo REN: usa a capacidade excedentária da fibra ótica instalada nas redes de energia para prestar serviços a operadores e empresas.\n'
    when ROUTE like 'garantias-origem/%' then
      'A REN é a Entidade Emissora de Garantias de Origem (EEGO) em Portugal: regista as instalações, emite as garantias de origem (GO), uma por cada MWh produzido, e regista as suas transferências, importações, exportações e cancelamentos; não compra nem vende garantias de origem.\n'
    when ROUTE like 'compras/%' then
      'O Grupo REN compra sobretudo equipamentos, obras e serviços para as infraestruturas concessionadas que opera.\n'
    when ROUTE like 'pessoas/%' then
      'O Grupo REN tem cerca de 800 colaboradores em Portugal e no Chile, e trabalha com empreiteiros e prestadores de serviços nas obras e na manutenção das redes.\n'
    else 'A REN opera as redes de transporte e gere o sistema elétrico; não compra nem vende energia.\n' end ||
  'Regras, sem exceção:\n' ||
  '- Português de Portugal, nunca do Brasil, com a ortografia do Acordo de 1990 (eletricidade, elétrico, ação; nunca electricidade, acção).\n' ||
  '- Cada número que escreveres tem de ser igual a um valor dos factos, com a mesma precisão. Não calcules diferenças, rácios nem percentagens novas.\n' ||
  '- Números como em Portugal: vírgula decimal e espaço nos milhares em todos os números de 4 ou mais algarismos que não sejam anos (3 099; 10 265; 98,3): o facto 45007 escreve-se 45 007 e 9686.6 escreve-se 9 686,6. Unidades: GWh, GWh/d, GWh/ano, MW, MWh, MVA, GVA, kV, km, €/MWh, %, minutos, m3, Mm3, M€, kWh/m3(n), MJ/m3(n), ha, km/h. Escreve sempre €/MWh. Não acrescentes zeros à direita. Horas como 19:45, sem «h» a seguir; uma hora do dia que nos factos é um número inteiro (11) escreve-se 11h.\n' ||
  '- Escreve as percentagens sem espaço antes do %: 18,1%, nunca 18,1 %.\n' ||
  '- Um facto cujo nome diz mais_de ou cerca_de escreve-se com «mais de» ou «cerca de» antes do número.\n' ||
  '- Copia cada número exatamente como está nos factos, sem arredondar (169,16 e não 169,2) e sem fazer contas: somas, diferenças e médias que não estejam nos factos não podem aparecer.\n' ||
  '- A unidade de cada número é a que está no fim do nome do facto (_mwh é MWh, _gwh é GWh, _gwh_d é GWh/d, _mva é MVA, _min é minutos, _eur_mwh é €/MWh, _m3 é m3, _mm3 é Mm3, _milhoes_eur é M€, _gwh_ano é GWh por ano, _kwh_m3 é kWh/m3(n), _mj_m3 é MJ/m3(n), _meses é meses, _anos é anos, _dias_uteis é dias úteis, _kv é kV, _gva é GVA, _kmh é km/h, _ha é ha, _mil_ha é mil ha, _mil_eur é mil euros, _milhoes_usd é milhões de dólares, _bcm é bcm, _mil é milhares, _milhoes é milhões, _tco2eq é tCO2eq, _gco2_kwh é gCO2/kWh, _ton é toneladas, _twh é TWh, _horas é horas, _pontos é pontos, _eur é euros, _nivel é um nível de relato, _por_milhao_de_horas é por milhão de horas trabalhadas, _dias é dias, _ano é um ano, _go é GO (garantias de origem), _milhoes_go é milhões de GO; _n é um número de navios, cisternas, dias, cavidades, clientes, pedidos, leituras, operadores, subestações, concessões, regiões, colaboradores, trainees, acidentes, casos, incidentes, estações, transformadores, participações, empresas, entidades, instalações, leilões, países ou operações): nunca a troques. Os factos terminados em _texto escrevem-se como estão (horas como 20:38:53).\n' ||
  '- Usa cada facto com o significado do seu nome: um valor de potência instalada não é um crescimento, a ponta de uma linha não é a ponta do consumo, uma média não é um máximo.\n' ||
  '- Um facto terminado em _calculado ou _calculada é um cálculo nosso: escreve «calculado», nunca «calculado pela REN», pela ERSE nem por outra entidade. Não uses termos técnicos que não estejam no nome de um facto.\n' ||
  '- ' || case ROUTE
      when 'operacao-eletrica/balanco-diario' then 'Cada ponta é o máximo dessa linha no dia, à sua própria hora; só a ponta do consumo é a ponta do sistema. Usa os nomes das linhas do balanço da REN: hídrica (não hidráulica), eólica, solar, bombagem, saldo importador. A produção por bombagem é a energia que as centrais hidroelétricas devolveram à rede com a água bombeada: escreve «produção por bombagem».'
      when 'operacao-eletrica/balanco-mensal' then 'O mês compara-se com o mesmo mês do ano anterior; o acumulado vai de janeiro ao fim do mês.'
      when 'operacao-eletrica/consumo' then 'A variação corrigida retira o efeito da temperatura e dos dias úteis; quando deres uma variação corrigida, diz que é corrigida, e no título prefere a variação em bruto com a corrigida ao lado. As variações _12_meses_ são dos últimos 12 meses («em 12 meses»); as _acumulada_ são de janeiro até ao mês («no ano»): nunca juntes um período com os números do outro. O perfil de primavera é o consumo médio de cada hora nos dias úteis de abril e maio: não são pontas, e quando o usares diz sempre «nos dias úteis de abril e maio».'
      when 'operacao-eletrica/regimes' then 'A utilização é a produção do mês a dividir pela potência instalada vezes as horas do mês (definição da REN). Compara a potência de dois anos dando os dois valores, sem calcular a diferença nem a variação em %.'
      when 'mercado-eletrico/precos' then 'A REN não compra nem vende energia. A hora do dia mais barata e a mais cara são a média de cada hora do dia ao longo do ano: escreve «em média, às 12h», nunca «a hora mais cara do ano». O preço médio do mês já está no Cockpit: o título não é sobre ele; começa pelo que só esta página mostra (as horas de preço nulo ou negativo, as horas a 200 €/MWh ou mais, o perfil do dia). Essas horas são do acumulado de janeiro até ao mês (o período está nos factos), não só do mês: diz sempre «de janeiro a novembro». O limiar é «a 200 €/MWh ou mais»: escreve-o sempre inteiro. O preço ponderado pelo consumo é um cálculo nosso, não da REN.'
      when 'mercado-eletrico/interligacoes' then 'As médias por hora são trocas físicas médias do ano; a capacidade é a capacidade comercial oferecida ao mercado. A capacidade do mês está no Cockpit, não aqui; começa pelas trocas ao longo do dia, pelas linhas e pelos valores publicados de 2025. A nova linha Ponte de Lima–Fontefría aumentou a capacidade de interligação em cerca de 1 000 MW, segundo a REN: não é a capacidade da própria linha. As médias por hora são do período que está nos factos (deste ano, não de 2025); as capacidades de 2025 publicadas são médias anuais: diz «em média». Escreve o período das médias como está nos factos, precedido de «de» («de 1 de janeiro a ...»), nunca «entre ... a ...».'
      when 'mercado-eletrico/servicos-sistema' then 'mFRR é a reserva de restabelecimento manual; aFRR, a automática (a antiga regulação secundária); TERRE, a reserva de substituição. Usa estes nomes. A plataforma TERRE terminou a 30 de dezembro de 2025, depois de funcionar desde 29 de setembro de 2020.'
      when 'rede-transporte/ativos' then 'Os dados são do inventário publicado da RNT no fim de cada ano. A potência de transformação é das subestações; os postos (de corte, seccionamento e transição) não transformam tensão: nunca lhes atribuas potência.'
      when 'rede-transporte/qualidade' then 'Os padrões individuais de continuidade de serviço são limites por ponto de entrega (número e duração das interrupções); escreve «padrões individuais de continuidade de serviço». Em 2025, quase toda a ENF e o TIE vêm do apagão de 28 de abril, um evento excecional aprovado pela ERSE. Causas próprias (imputáveis à REN) e eventos excecionais são parcelas separadas do total: as causas próprias nunca são uma parte dos eventos excecionais. Quando deres o TIE ou a ENF total de 2025, diz que vêm do apagão; os padrões individuais são outro indicador: não os ponhas na mesma frase que o TIE.'
      when 'rede-transporte/incidentes' then 'A hora da reposição completa (23:22) é da ERSE; as 12 horas são a duração que a ENTSO-E publica com as suas próprias horas: nunca as juntes na mesma frase nem atribuas uma à outra fonte. Os incidentes são os incidentes com impacto na RNT, de todas as origens; os com origem na rede de muito alta tensão (MAT) são uma parte deles: escreve-os como parte do total («N dos M incidentes tiveram origem na rede de muito alta tensão»). A percentagem da causa principal é, nas palavras da REN, «dos incidentes com repercussão na RNT»: não a apliques só aos de origem MAT. O apagão teve origem em Espanha, segundo a ERSE e a ENTSO-E.'
      when 'rede-transporte/capacidade' then 'A capacidade ainda atribuível e a já atribuída à espera de ligação são conjuntos diferentes: nunca apresentes uma como parte da outra. A já atribuída tem duas parcelas que se somam, centros produtores e UPP/UPAC: nunca escrevas uma como parte da outra. PDIRT é o Plano de Desenvolvimento e Investimento da Rede de Transporte; o PDIRT 2025-2034 ainda está por aprovar, por isso os seus reforços são propostos. As cinco parcelas (Sines, PDIRT, Tapada do Outeiro, descativações) já estão dentro do total da capacidade ainda atribuível: nunca as somes ao total. Nos leilões de 2026 da DGEG, os lotes de cada procedimento somam mais do que a capacidade máxima do procedimento: competem por ela. As instalações com capacidade atribuída por ligar são instalações da RNT onde essa capacidade se vai ligar, não projetos em curso: escreve «repartida por N instalações da RNT, com mais capacidade em Alqueva». Não expandas outras siglas.'
      when 'sistema-gas/balanco-diario' then 'O dia de gás vai das 5h às 5h do dia seguinte. As entradas na rede de transporte vêm do terminal de Sines, de Espanha (VIP Ibérico) e da extração do Carriço; as saídas vão para a distribuição e os clientes ligados à rede (GRMS), para Espanha e para a injeção no Carriço. A hora de maior consumo é em MW, a energia em GWh. As capacidades são diárias, em GWh/d: nunca as compares com MW. Cada entrada e cada saída tem o seu próprio número e a sua própria frase curta: escreve «16 GWh para Espanha; 16 GWh para injeção no Carriço», nunca «16 GWh para Espanha e 16 GWh para injeção» nem «16 GWh para Espanha e injeção».'
      when 'sistema-gas/balanco-mensal' then 'O mês compara-se com o mesmo mês do ano anterior; o acumulado vai de janeiro ao fim do mês. O peso de Sines é um cálculo nosso sobre as entradas na rede de transporte, não um valor publicado pela REN: diz que é calculado. O aprovisionamento por origem é como a REN o publica: o GNL descarregado em Sines por país e, em Interligações Espanha, só o saldo importador de cada dia com Espanha. Num mês em que Portugal exporta mais do que importa todos os dias, Espanha não aparece como origem, mesmo que tenha entrado gás de Espanha: nunca escrevas que não entrou gás de Espanha. Cada entrada e cada saída tem o seu próprio número: nunca juntes duas num só número.'
      when 'sistema-gas/consumo' then 'As variações _12_meses_ são as publicadas pela REN para os últimos 12 meses («em 12 meses»). O dia de maior consumo segue a definição da REN: o consumo servido pela rede, sem as unidades autónomas de gaseificação abastecidas por camião. A sensibilidade à temperatura é um cálculo nosso sobre o segmento convencional: escreve sempre a unidade inteira, «GWh por grau-dia de aquecimento», e diz que é calculada. A previsão é do Snowflake ML para o segmento convencional, não para o consumo total.'
      when 'sistema-gas/mercado' then 'Os preços são do mercado diário de gás (MIBGAS) e o volume é o gás negociado na zona portuguesa. A correlação entre o preço do gás e o da eletricidade é um cálculo nosso sobre médias mensais: escreve-a com vírgula decimal e diz que é calculada. As ações de compensação são as compras e vendas de gás da REN, como Gestor Técnico Global, para equilibrar a rede.'
      when 'terminal-gnl/navios' then 'Os navios e a energia do ano vão de janeiro ao último mês que a REN fechou (o período está nos factos); uma variação do ano é face ao mesmo período do ano anterior: escreve «face ao mesmo período de» e o ano anterior. A origem principal do ano e o seu peso, em energia, e a carga média por navio são cálculos nossos: diz que são calculados. A capacidade de receção anual é um número de navios por ano, não um limite já atingido. Os tempos de descarga são os que a ERSE publica para 2025.'
      when 'terminal-gnl/existencias' then 'O título fala da emissão ou das existências do ano, não de uma capacidade, que não muda. A emissão é o gás que o terminal envia para a rede de transporte, em GWh por dia. Há três capacidades diferentes: a disponível para fins comerciais, a de receção na rede e a de regaseificação instalada: diz sempre qual usas. O uso médio da capacidade e as existências médias são cálculos nossos. A capacidade dos tanques em GWh não é a mesma no PDIRG e no Relatório Integrado: se a usares, dá as duas. A REN não publica a referência da percentagem de existências do Data Hub: o valor nos factos é um cálculo nosso.'
      when 'terminal-gnl/cisternas' then 'As cisternas do ano vão de janeiro ao último mês que a REN fechou; uma variação do ano é face ao mesmo período do ano anterior: escreve «face ao mesmo período de» e o ano anterior. Para 2025, os Dados Técnicos e a ERSE dão um número de cisternas e o Relatório Integrado outro: se falares de 2025, dá os dois. A energia expedida em cisternas é o total do período, não a carga de cada cisterna. A carga média por cisterna é um cálculo nosso, não da REN: escreve «calculada», sem dizer que a REN a calculou. O número de baias de enchimento é uma característica do terminal: não o ligues à carga média nem ao número de cisternas. Os tempos e os atrasos de enchimento são os que a ERSE publica para 2025.'
      when 'armazenamento/existencias' then 'A percentagem do Data Hub divide as existências pela capacidade disponível para fins comerciais (definição da ERSE), não pela capacidade das seis cavidades: acima de 100% é acima da capacidade comercial. Quando escreveres uma percentagem de existências, diz «da capacidade comercial». Não compares as existências com a capacidade das cavidades: o PDIRG e o Relatório Integrado dão valores diferentes para ela. A meta europeia é de enchimento a 1 de novembro.'
      when 'armazenamento/injecao-extracao' then 'A injeção é o gás que entra nas cavidades, vindo da rede de transporte; a extração é o que sai para a rede. A capacidade de extração disponível para fins comerciais e a técnica são diferentes: diz qual usas. Os totais do ano vão de janeiro ao último mês que a REN fechou; uma variação do ano é face ao mesmo período do ano anterior: escreve «face ao mesmo período de» e o ano anterior. Os dias com injeção e com extração são do ano, de janeiro ao fim do mês: nunca os ponhas junto dos valores do mês.'
      when 'distribuicao/clientes' then 'Os valores são de 2025, de documentos publicados. A energia de 2025 não é a mesma no Relatório Integrado e no PDIRD: se usares uma, diz de qual é. O peso no país e a posição entre os operadores comparam a REN Portgás com os onze operadores de distribuição da ERSE, pelos pontos de entrega: diz que a posição é pelos pontos; o peso é um cálculo nosso. O aumento de pontos é líquido, não o número de pontos novos ligados: escreve «mais N pontos do que no fim de 2024».'
      when 'distribuicao/rede' then 'Os valores são de 2025. A extensão da rede inclui os ramais; o PDIRD dá outra extensão, sem ramais. O investimento do PDIRD é previsto para 2027 a 2031, não gasto. O peso no país e o aumento da extensão em 2025 são cálculos nossos: escreve «um peso calculado de N%» e «um aumento calculado de N km»; o aumento da extensão não é a soma da rede e dos ramais construídos.'
      when 'distribuicao/contadores' then 'A frequência de leitura é a percentagem de leituras feitas até 64 dias depois da anterior, para clientes até 10 000 m3 por ano; o padrão aplicável à REN Portgás é de 98%. A renovação ao fim de 20 anos é a do Relatório Integrado e o ciclo de vida de 12 anos é o do PDIRD 2026, e os dois documentos não coincidem: não os ponhas na mesma frase e, se deres o ciclo de vida, diz que é do PDIRD 2026. Os contadores instalados em 2025 são os que a REN Portgás instalou nesse ano, não o total da rede: escreve «instalou em 2025 cerca de», e «cerca de» também para os renovados. A REN não publica quantos contadores inteligentes instalou: não dês um número para eles.'
      when 'distribuicao/emergencia' then 'A chegada até 60 minutos é a percentagem de emergências em que a REN Portgás chegou ao local em 60 minutos; a ERSE exige 85%: põe os 85% junto da percentagem, não do tempo, e escreve «até 60 minutos», não «em menos de uma hora». O tempo médio de resposta é uma média, não o tempo de todas as emergências: escreve «com um tempo médio de resposta de», não «respondeu a N emergências em». O tempo médio de resposta é o das emergências, não o das interrupções nem o das reclamações, que têm um prazo de resposta em dias úteis: não o ponhas na frase das interrupções. A chegada no conjunto dos operadores é o valor global da ERSE, não uma média: escreve «no conjunto dos operadores». As interrupções e o maior incidente são de 2025. Não atribuas causas que os factos não dão.'
      when 'gases-renovaveis/hidrogenio' then 'Os limites de hidrogénio são limites técnicos fixados pelos regulamentos das redes de 2025, não metas: quem os fixa são os regulamentos, não as redes, e o de 20% em volume aplica-se a todas as redes de distribuição, não só à da REN Portgás. Não digas que uma rede está preparada ou pronta: diz o limite e, à parte, a certificação. Os pedidos à rede de transporte são pedidos de pronúncia de 2025, que a DGEG enviou ao operador da rede; os da REN Portgás são pedidos de informação, contados até março de 2026: se deres uns e outros, diz o tipo e a data de cada um. O H2 Braga é um projeto-piloto aprovado pela ERSE, com comissionamento previsto, mas nenhuma publicação confirma que a injeção começou: não digas que começou. Nenhum pedido é uma ligação feita. Até 2025 não houve injeção de gás renovável na rede da REN Portgás. Escreve «na rede de transporte» e «nas redes de distribuição», sempre com a palavra rede.'
      when 'gases-renovaveis/biometano' then 'Os pedidos à rede de transporte são pedidos de pronúncia de 2025; os da REN Portgás são pedidos de informação contados até março de 2026: não os somes nem os ponhas sob o mesmo ano, e escreve «em 2025» para os pedidos de pronúncia e «até março de 2026» para os de informação. A injeção por concelho é uma projeção do PDIRD 2026, não gás injetado. Os 0,01% de 2025 são BioGNL entregue numa unidade autónoma de gás, não injetado nas redes da REN. Os valores do plano para 2030 e 2040 são potenciais do Plano de Ação para o Biometano, não metas vinculativas.'
      when 'gases-renovaveis/qualidade' then 'Os valores de 2025 são da ERSE, nos dez pontos monitorizados da rede de transporte; o poder calorífico dos últimos 365 dias em Sines é da ENTSOG. O índice de Wobbe tem limites regulamentares; o poder calorífico não tem: não digas que cumpre um limite.'
      when 'investimento/realizado' then 'Os valores de 2023 a 2025 são de cada ano; os de janeiro a setembro comparam-se com o mesmo período do ano anterior: escreve «de janeiro a setembro de 2026». O investimento de 2025 inclui a aquisição de ativos no Chile; as metas do plano estratégico comparam-se só com o investimento orgânico, sem aquisições: diz «investimento orgânico» quando o comparares com uma meta (escreve «investimento orgânico no gás», nunca «gás orgânico»), e diz se fica acima, dentro ou abaixo do intervalo da meta como está nos factos; nunca escrevas que uma meta foi cumprida. As transferências para a base de ativos são o investimento que entrou em exploração, não o investimento do ano. As razões da descida de 2026 são as que a REN dá: não acrescentes outras.'
      when 'investimento/pdirt' then 'O PDIRT 2025-2034 é uma proposta da REN, ainda por aprovar: escreve «proposta», nunca «aprovado» nem «em vigor»; em aplicação está o PDIRT-E 2021. O total, os projetos base e os complementares são de 2025 a 2034; os valores de 2025-2029 e de 2030-2034 são parcelas deles: nunca dês números de períodos diferentes como partes de um mesmo total. O peso da proposta compara o seu investimento de 2025-2029 com todo o investimento a realizar na rede nesse período, não com o total da proposta. Escreve os nomes dos projetos como estão nos factos, sem lhes acrescentar lugares. Cada projeto complementar tem uma ficha própria na proposta: não sugiras que alguns não têm. Os totais são a custos totais; os valores das fichas dos projetos complementares são a custos diretos: quando deres um valor de uma ficha, diz que é a custos diretos. O investimento a realizar em 2025-2029 com os planos anteriores é todo o investimento da rede de transporte nesse período, não só o da proposta. Sines e os outros reforços de agosto de 2024 foram aprovados fora do plano. A interligação Minho-Galiza aumentou a capacidade de troca com Espanha, segundo a REN: não é a capacidade da linha.'
      when 'investimento/pdirg' then 'O PDIRG 2026-2035 é uma proposta da REN Gasodutos, com parecer da ERSE, ainda por aprovar: escreve «proposta», nunca «aprovado» nem «em vigor»; em aplicação está o PDIRGN 2017. O cenário da ERSE é uma recomendação, não uma decisão: reduz o investimento a aprovar em 2026-2030 face à proposta; escreve que a ERSE propõe reduzir o investimento a aprovar em N%, e nunca que a proposta fica abaixo ou acima do cenário. As parcelas por infraestrutura (rede de transporte, terminal de GNL, armazenamento e transversal) são do investimento proposto para aprovação em 2026-2030, que inclui projetos complementares: nunca as apresentes como partes dos projetos base. As novas cavidades e a adaptação ao hidrogénio são projetos complementares propostos, não decididos.'
      when 'investimento/licenciamento' then 'Os processos são os do SIAIA, a base de dados da APA, com uma empresa do Grupo REN como proponente; uma decisão favorável condicionada é uma aprovação com condições; um processo sem decisão registada não está necessariamente em curso: escreve «sem decisão registada». As decisões ambientais de cada ano de 2023 a 2025 são as do Relatório Integrado. Os dias entre o fim da consulta pública e a decisão são um cálculo nosso, só dos processos com as duas datas: diz que é calculado e que é a mediana. O risco de atraso no licenciamento é a avaliação da própria REN.'
      when 'ativos/idade' then 'Os anos de fabrico e de entrada em serviço são os da Caracterização da RNT; a idade mediana e as contagens por ano de fabrico são cálculos nossos: diz que são calculadas. Uma década escreve-se «a década de 2000»; a década com mais transformadores não tem a maioria deles: diz quantos são do total («66 dos 217») e não digas que é a mais recente. A remodelação de 2025 é investimento realizado; os programas de fim de vida útil e as intervenções em ativos específicos são da proposta de PDIRG 2026-2035, ainda por aprovar: escreve «propostos», nunca «aprovados». A regra IE≤5 usa o Indicador do Estado do Ativo da proposta, cuja escala o documento não publica: não a expliques. O investimento anual dos programas é a soma que calculámos do quadro da proposta, em milhares de euros por ano.'
      when 'ativos/falhas' then 'As taxas de falhas são do Quadro B do Relatório da Qualidade de Serviço da RNT e comparam 2025 com 2024; a indisponibilidade de cada trimestre de 2025 é da ERSE. O Relatório da Qualidade de Serviço e a Caracterização da RNT dão valores diferentes para os defeitos por 100 km e para as interrupções previstas: se usares um, diz de que documento é. A pesquisa de fugas e de falhas de isolamento é da rede de distribuição da REN Portgás; as campanhas LDAR são das infraestruturas de gás de alta pressão. O que a REN não publica está num facto: não lhe dês valores.'
      when 'ativos/vegetacao' then 'A área de vegetação da responsabilidade da REN é superior a 23,5 mil ha: escreve «mais de». A gestão da vegetação e a arborização são de cada ano; a área arborizada desde 2010 é acumulada e o objetivo é de 5 000 ha até 2025. O aumento da área com gestão face a 2024 é um cálculo nosso. O valor do PDIRG é de uma proposta, ainda por aprovar, a custos totais. A faixa de servidão de uma linha tem 45 metros, centrada no seu eixo.'
      when 'territorio/areas-protegidas' then 'A REN conta a área das faixas de servidão e do seu património nas áreas classificadas do SNAC, e os km de gasodutos e linhas nas suas áreas sensíveis; os nossos cálculos medem só os km das linhas e dos gasodutos do OpenStreetMap dentro das ZEC, ZPE e áreas protegidas da DGT. São medidas diferentes: nunca as dês como o mesmo valor e diz que as nossas são calculadas. Chama «áreas classificadas» ao conjunto das ZEC, ZPE e áreas protegidas, nunca só «áreas protegidas». Os km de linhas e os de gasodutos são valores separados: escreve cada um com a sua rede, nunca um só número para as duas. Se o título tiver um valor nosso, escreve «calculado» no próprio título. As cegonhas-brancas fazem ninhos nos apoios da REN; a taxa de acidentes é a percentagem publicada pela REN.'
      when 'territorio/incendios' then 'A lei (Decreto-Lei n.º 82/2021) exige uma faixa de gestão de combustível de pelo menos 10 m para cada lado dos condutores exteriores das linhas e de 7 m para cada lado do eixo dos gasodutos. A nossa área das faixas é uma estimativa mínima calculada a partir do eixo, sem a largura entre os condutores nem as linhas que partilham o corredor: diz que é calculada e mínima, e nunca a compares como igual à área de vegetação da responsabilidade da REN. Os km dentro das áreas ardidas do ICNF de cada ano são cálculos nossos: não são km danificados. As áreas ardidas do ICNF são as do continente: escreve «no continente», nunca «em Portugal»; os hectares ardidos são os do ICNF, não cálculos nossos. Escreve «calculados» logo depois da unidade («141 km calculados»).'
      when 'territorio/clima' then 'Os números da depressão Kristin são os que a REN publicou: 61 postes derrubados, segundo a REN a 29 de janeiro de 2026, e 101 derrubados ou seriamente danificados, a 10 de fevereiro; se usares um, diz qual. As rajadas e as temperaturas são do Open-Meteo, uma reanálise meteorológica, nas subestações: são cálculos nossos, não medições da REN; escreve km/h. A REN não publica o investimento em adaptação às alterações climáticas.'
      when 'financas/resultados' then 'Os valores de 2023 a 2025 são os do Relatório Integrado 2025, que reapresenta 2023 e 2024; os de janeiro a setembro comparam-se com o mesmo período do ano anterior: escreve «de janeiro a setembro de 2026». CESE é a Contribuição Extraordinária sobre o Setor Energético. O que explica o resultado líquido de 2025 são os aumentos que a REN dá, cada um com o seu sentido: o EBITDA e o resultado financeiro subiram o resultado; as depreciações e amortizações, o imposto e a CESE desceram-no; nunca calcules outras parcelas. Essas parcelas explicam o resultado líquido, não o recorrente: nunca as ponhas na frase do resultado líquido recorrente. O EBITDA dos negócios não soma o do Grupo, porque o segmento Outros não é detalhado: nunca os somes. O investimento está noutra página: não o uses.'
      when 'financas/base-ativos' then 'RAB é a base de ativos regulada; o RAB médio de janeiro a setembro é de cada negócio e do Grupo; o do Grupo é o publicado, e os três negócios somam-no com o arredondamento: nunca dês a soma dos negócios como valor do Grupo. O retorno base do RAB é a taxa que o regulador aplica, como a REN a publica para janeiro a setembro: escreve «retorno base do RAB», nunca rentabilidade. O rendimento das obrigações do Tesouro a 10 anos é a média do período. Os proveitos de ativos, de totex e de opex são linhas do EBITDA doméstico de 2025: a remuneração do RAB é só uma parte dos proveitos de ativos e exclui o transporte de eletricidade, remunerado pelos proveitos de totex; nunca a dês como todo o retorno da base de ativos.'
      when 'financas/divida' then 'A dívida líquida de setembro de 2026 compara-se com a de setembro de 2025 ou com a do fim de 2025: diz sempre com qual, e escreve as duas reduções separadas. Escreve «dívida líquida de N M€», nunca «em N M€». O custo médio da dívida de janeiro a setembro e o de cada ano são valores diferentes: diz o período. A liquidez disponível inclui programas de papel comercial, empréstimos, linhas de crédito e caixa. As notações escrevem-se como estão nos factos, com a agência; a S&P subiu a notação a 2 de fevereiro de 2026. Os vencimentos são da dívida bruta ajustada, não da dívida líquida.'
      when 'internacional/transemel' then 'A Transemel é a empresa de transporte de eletricidade da REN no Chile, com 100% do capital; em 2025 comprou a Tensa e um portfólio de ativos de transmissão. Os km da Transemel são «cerca de». As concessões são projetos adjudicados, com conclusão prevista até meados de 2030: não estão construídos. O investimento das concessões é em dólares: escreve «mais de 200 milhões de dólares». O EBITDA internacional de 2025 inclui a Transemel, a Tensa e a participação na Electrogas: nunca o dês como só da Transemel. Os valores de janeiro a setembro são da Transemel e da Tensa juntas.'
      when 'internacional/electrogas' then 'A REN tem 42,5% da Electrogas, que opera um gasoduto reversível no centro do Chile; a Colbún tem outros 42,5% e a ENAP 15%. Os valores a 100% são da empresa inteira: diz «a 100%» quando os usares; o resultado apropriado é a parte da REN no resultado da Electrogas. O gás transportado é a média dos últimos quatro anos de cada Relatório Integrado: diz de qual é. Os valores em milhares de euros escrevem-se «mil euros». Se usares os dividendos de 2025, diz que uma nota os atribui à Electrogas e à OMIP.'
      when 'internacional/cahora-bassa' then 'A REN tem 7,5% da Hidroeléctrica de Cahora Bassa (HCB), uma participação financeira: a REN não opera a barragem, integra o Conselho de Administração. A produção, a capacidade instalada e as linhas são da HCB inteira. O justo valor é o valor da participação nas contas da REN no fim de cada ano; o custo de aquisição é o valor inicial: não calcules a diferença. Os valores em milhares de euros escrevem-se «mil euros». As razões da redução da produção são as que a REN dá.'
      when 'sustentabilidade/emissoes' then 'As emissões são em tCO2eq; as de âmbito 2 são market-based, com as Garantias de Origem, e o valor sem elas está nos factos. O âmbito 1 são as emissões diretas (metano, SF6, combustíveis), o âmbito 2 sobretudo as perdas na rede elétrica e o âmbito 3 a cadeia de valor. As metas de 2030 comparam-se com o seu ano base, 2019 para os âmbitos 1 e 2 e 2021 para o âmbito 3: diz sempre o ano base. O desempenho face à meta é o que a REN publica. Segundo a REN, o âmbito 2 subiu em 2025 com o apagão de 28 de abril, que levou a mais produção a gás natural e a um fator de emissão maior na RNT. Não calcules variações nem somas. O desempenho face à meta é o valor que a REN publica, sem definição no relatório: escreve «um desempenho de N% face ao objetivo», nunca que a meta foi cumprida nem que está próxima.'
      when 'sustentabilidade/metano' then 'O metano vem das perdas nas infraestruturas de gás, sobretudo na distribuição da REN Portgás. O compromisso é reduzi-lo 30% até 2030 face a 2023; em 2025 desceu face a 2024, mas ficou acima de 2023, o ano base: diz sempre com que ano comparas. O SF6 é o gás isolante dos equipamentos elétricos de alta e muito alta tensão; o compromisso é reduzi-lo 50% até 2030 face a 2023. O nível de relato da OGMP 2.0 vai de 1 a 5. Não uses outra meta de metano além da percentagem.'
      when 'sustentabilidade/energia-agua' then 'As perdas na rede de transporte de eletricidade são a maior parte do consumo de energia da REN e crescem com a energia transportada. O compromisso de reduzir o consumo de energia em 35% até 2030, face a 2021, exclui essas perdas e a produção renovável para autoconsumo: compara-o só com o consumo sem perdas. A água do mar do terminal de Sines é captada e devolvida, não consumida. Não calcules variações. Não digas que uma meta está próxima, cumprida ou em risco: dá o valor e a meta.'
      when 'sustentabilidade/indicadores' then 'As notações ESG são de 2025, como a REN as publica: a S&P Global em pontos do Corporate Sustainability Assessment, a CDP e a MSCI em letras, o ISS como estatuto; não as compares entre si. A Taxonomia europeia mede a parte do volume de negócios, do CAPEX e do OPEX alinhada com atividades sustentáveis: escreve «alinhado com a Taxonomia»; os valores de janeiro a setembro são do relatório de resultados de 9M26. O desempenho dos compromissos é o que a REN publica. Os valores de 2025 e os de janeiro a setembro de 2026 vão em frases separadas, cada um com o seu período.'
      when 'pessoas/colaboradores' then 'Os colaboradores são os do fim de cada ano, segundo o Relatório Integrado 2025; os de setembro de 2026 são do relatório de resultados de 9M26. As taxas de rotatividade, de saídas voluntárias e de novas contratações são as que a REN publica; as entradas e as saídas são números de pessoas. Não atribuas causas que os factos não dão.'
      when 'pessoas/formacao' then 'As horas de formação de 2025 são as do total por género; as horas por área somam mais do que esse total no relatório: não as somes nem as dês como partes do total. A média de horas é por colaborador. O compromisso de investir 2 M€ em formação vai de 2024 a 2027, e o desempenho é o que a REN publica: não o calcules. Começa pelas horas de formação de 2025 face a 2024 e pela média por colaborador.'
      when 'pessoas/seguranca' then 'Os índices de frequência e de gravidade são por milhão de horas trabalhadas, como a REN os publica, separados para os colaboradores da REN, para os prestadores de serviços e para o global; os valores de 2024 foram corrigidos pela REN. Não recalcules os índices a partir dos acidentes nem das horas. Em 2025 não houve acidentes mortais. O índice de janeiro a setembro de 2026 é do relatório de resultados de 9M26. Os índices de frequência de 2025 e de 2024 são quase iguais: não digas que caíram nem que subiram, dá os dois valores. Não ponhas os números de acidentes do quadro na frase dos índices.'
      when 'telecom/rede' then 'A REN Telecom (RENTELECOM) aluga a capacidade excedentária da fibra ótica das redes de energia e presta serviços de centros de dados. O relatório dá a repartição das receitas de 2025 por mercado e a variação de cada serviço em percentagem, sem valores em euros: não os estimes. A descida do aluguer de circuitos resulta do fim de contratos sobre ativos alienados pela concessionária, segundo a REN. Não julgues o desempenho comercial nem digas que a variação de um serviço explica a do volume de negócios: o fim de contratos explica só a descida do aluguer de circuitos, não a do volume de negócios nem a das fibras óticas. Escreve «as receitas dos centros de dados», não «os centros de dados caíram».'
      when 'compras/despesa' then 'O volume global de compras do Grupo e o da Direção de Compras são valores que o relatório dá separados: nunca os somes nem os subtraias. Os processos adjudicados são números de processos de compra. O tempo médio de pagamento é o das faturas de fornecedores, em dias. As compras a fornecedores locais são percentagens do volume de compras em Portugal e no Chile. Não atribuas causas à descida do volume, que o relatório não explica.'
      when 'compras/fornecedores' then 'O número de fornecedores qualificados e o número de qualificações são indicadores diferentes: não os somes. Os níveis 1 a 3 classificam os fornecedores qualificados por tipo, dimensão e localização, do menor ao maior valor. As metas SBTi são as da Science Based Targets initiative, e a percentagem é do volume contratado. A Academia de Sustentabilidade forma fornecedores em temas ESG desde 2024.'
      when 'compras/contratos' then 'Os contratos são os que as empresas do Grupo REN publicaram no portal BASE dos contratos públicos, celebrados desde 2024, e não todos os contratos do Grupo: diz sempre «publicados no portal BASE». Os de 2026 ainda não incluem o ano inteiro. As contagens e as somas são cálculos nossos sobre os contratos publicados, e o valor é o preço contratual inicial, sem as modificações. O BASE não publica a data de fim dos contratos da REN: os contratos em execução e os que terminam nos próximos 180 dias contam-se pela data de celebração mais o prazo de execução, um cálculo nosso. O valor dos contratos não é o volume de compras do Relatório Integrado: nunca os compares.'
      when 'regulacao/proveitos' then 'Os proveitos permitidos são os que a ERSE aceita para cada atividade regulada da REN, em mil euros: na eletricidade são de 2026 e de 2025, no gás são do ano gás 2026-2027 e de 2025-2026, que vai de outubro a setembro; nunca os juntes num só total nem compares a eletricidade com o gás. Os valores com ajustamentos incluem os acertos de anos anteriores; sem eles, a variação é outra: diz sempre qual usas. A taxa de remuneração dos ativos de 2026 é a do primeiro ano do período de regulação 2026-2029. Não digas se os proveitos são altos ou baixos.'
      when 'regulacao/reporte' then 'As obrigações são as principais obrigações recorrentes de envio de informação das empresas reguladas do Grupo REN à ERSE (e à DGEG, nos planos de rede), com o prazo que o regulamento ou o decreto-lei escreve; as contagens e o próximo prazo são cálculos nossos. Uma entrega pública datada é um envio ou uma proposta com data publicada; uma referência pública é a ERSE dizer que usou ou analisou a informação, ou a REN publicá-la. Sem evidência pública não quer dizer que a informação não foi entregue: nunca digas que a REN falhou ou cumpriu um prazo sem um facto que o diga. A última proposta do PDIRT foi apresentada a 2 de dezembro de 2024, no prazo fixado pelo Despacho n.º 9132/2024, e não a 15 de outubro.'
      when 'regulacao/tarifas' then 'As variações das tarifas são as que a ERSE publica, em percentagem: na eletricidade, 2026 face a 2025; no gás, o ano gás 2026-2027 face a 2025-2026. As tarifas de Uso da Rede de Transporte e de Uso Global do Sistema remuneram a REN; as tarifas de acesso às redes são as que os clientes pagam por nível de tensão ou de pressão e incluem outras redes: nunca as dês como tarifas da REN. Os proveitos a recuperar pela tarifa URT são em mil euros e não são proveitos permitidos: escreve sempre «proveitos a recuperar». Os proveitos a recuperar pelas tarifas de URT e de UGS e as suas variações são da eletricidade em 2026; no gás só há as variações das tarifas: nunca ponhas valores da eletricidade numa frase sobre o gás. Não expliques porque uma tarifa sobe ou desce: os factos não o dizem.'
      when 'garantias-origem/emissao' then 'As GO da estatística mensal da EEGO contam-se pela data da emissão; ' || (select iff(MES = 12, 'os valores de ' || ANO || ' são do ano inteiro', 'os valores de ' || ANO || ' vão de janeiro a ' || MES_NOME) from CORE.REN_GO_EDICAO) || ': não os compares com um ano inteiro como se fossem um ano completo. A cogeração fóssil também recebe GO: não digas que todas as GO são renováveis. O relatório de fiscalização da ENSE dá outro total para 2025: se o usares, diz que é da ENSE e dá também o da EEGO. Não expliques porque a emissão desceu ou subiu: os factos não o dizem. Não escrevas a diferença entre dois anos: dá os dois valores.'
      when 'garantias-origem/transferencias' then 'As importações e as exportações são trocas de GO com os registos de outros países europeus; nunca as somes. As transferências para a DGEG são as GO que entram na conta da DGEG, que vende em leilões as GO da produção com regime remuneratório bonificado; as do CUR são as do comercializador de último recurso. Os números de leilões, o volume leiloado e a receita de 2025 são do relatório da ENSE; os acumulados desde julho de 2021 são do Relatório Integrado 2025. ' || initcap(left((select iff(MES = 12, 'os valores de ' || ANO || ' são do ano inteiro', 'os valores de ' || ANO || ' vão de janeiro a ' || MES_NOME) from CORE.REN_GO_EDICAO), 1)) || substr((select iff(MES = 12, 'os valores de ' || ANO || ' são do ano inteiro', 'os valores de ' || ANO || ' vão de janeiro a ' || MES_NOME) from CORE.REN_GO_EDICAO), 2) || '.'
      when 'garantias-origem/cancelamentos' then 'Cancelar uma GO é usá-la para provar ao cliente a origem da energia fornecida. Segundo a ENSE, uma GO pode ser transferida durante 12 meses depois do fim do período de produção e cancelada até 18 meses depois; na estatística da EEGO, as GO consideram-se expiradas 18 meses depois da produção. A estatística da EEGO separa os cancelamentos do CUR dos de outros titulares e não dá um total: não os somes. O relatório da ENSE dá outro valor para 2025: se o usares, diz que é da ENSE. A percentagem do consumo não coberta por garantias de origem é da AIB, a associação europeia dos emissores. ' || initcap(left((select iff(MES = 12, 'os valores de ' || ANO || ' são do ano inteiro', 'os valores de ' || ANO || ' vão de janeiro a ' || MES_NOME) from CORE.REN_GO_EDICAO), 1)) || substr((select iff(MES = 12, 'os valores de ' || ANO || ' são do ano inteiro', 'os valores de ' || ANO || ' vão de janeiro a ' || MES_NOME) from CORE.REN_GO_EDICAO), 2) || '. Não escrevas que um valor duplicou, triplicou ou caiu para metade: dá os dois valores.'
      when 'armazenamento/cavidades' then 'As capacidades por cavidade são as do PDIRG 2026-2035, no fim de 2024. As duas novas cavidades estão previstas, não decididas: dependem da decisão do Concedente. O investimento é a custos diretos externos e não inclui o cushion gas. A capacidade total não é a mesma no PDIRG e no Relatório Integrado: se a usares, dá as duas.'
      else '' end || '\n' ||
  '- Um ano escrito tem de estar nos factos. Um valor em falta (null) não é zero: não o menciones. Não inventes causas nem atribuas a um facto a qualificação de outro. Não escrevas «o mais alto», «o mais baixo», «recorde» ou «máximo» sem um facto com máximo, mínimo ou recorde no nome que o diga.\n' ||
  '- Voz institucional, sem primeira pessoa do singular. Sem nomes de empresas de tecnologia.\n' ||
  '- "titulo": a leitura principal, uma frase até 100 caracteres.\n' ||
  '- "pontos": exatamente 2 frases curtas, cada uma com números, até 200 caracteres cada.\n' ||
  'Factos (JSON):\n' || REN_FACTS_TEXT(FACTS) PROMPT
from REN_PAGE_FACTS;

create or replace table REN_PAGE_READINGS as
select ROUTE, FACTS, SOURCES, PROMPT,
  AI_COMPLETE(model => 'claude-sonnet-4-5', prompt => PROMPT, response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING))) READING,
  0 RETRIES, current_timestamp() GENERATED_AT
from REN_PAGE_PROMPTS;

update REN_PAGE_READINGS set READING = AI_COMPLETE(model => 'claude-sonnet-4-5', prompt => PROMPT, response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING))), GENERATED_AT = current_timestamp()
where READING:titulo is null;
update REN_PAGE_READINGS set READING = AI_COMPLETE(model => 'claude-sonnet-4-5', prompt => PROMPT, response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING))), GENERATED_AT = current_timestamp()
where READING:titulo is null;

-- BAD: numbers that are not in the facts (or written with a zero at the end); UNLABELLED: our calculations not called ours.
create or replace view REN_PAGE_READINGS_CHECK as
select ROUTE, array_cat(REN_UNGROUNDED(TXT, FACTS), REN_UNLABELLED(TXT, FACTS)) BAD, REN_UNLABELLED(TXT, FACTS) UNLABELLED
from (select ROUTE, FACTS, READING:titulo::string || ' ' || array_to_string(READING:pontos, ' ') TXT from REN_PAGE_READINGS);

update REN_PAGE_READINGS r set
  READING = coalesce(AI_COMPLETE(model => 'claude-sonnet-4-5',
    prompt => r.PROMPT || '\nNa versão anterior '
      || iff(array_size(c.BAD) > array_size(c.UNLABELLED), 'escreveste números que não estão nos factos, com zeros à direita ou sem o espaço nos milhares: ' || array_to_string(array_except(c.BAD, c.UNLABELLED), '; ') || '. ', '')
      || iff(array_size(c.UNLABELLED) > 0, 'escreveste valores calculados por nós sem dizer que são calculados: ' || array_to_string(c.UNLABELLED, '; ') || '. ', '')
      || 'Reescreve usando só valores exatos dos factos, com espaço nos milhares (4 254), sem zeros à direita, e diz «calculado» junto de cada valor cujo facto termina em _calculado ou _calculada.',
    response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING))), r.READING),
  RETRIES = 1, GENERATED_AT = current_timestamp()
from REN_PAGE_READINGS_CHECK c
where c.ROUTE = r.ROUTE and array_size(c.BAD) > 0;

-- Still a problem: one more rewrite, then the export withholds whatever is left.
update REN_PAGE_READINGS r set
  READING = coalesce(AI_COMPLETE(model => 'claude-sonnet-4-5',
    prompt => r.PROMPT || '\nAs versões anteriores tinham números que não estão nos factos, mal escritos ou valores calculados sem o dizer, por exemplo: ' || array_to_string(c.BAD, '; ') || '. Reescreve copiando cada número tal como está nos factos, com espaço nos milhares (4 254), sem arredondar, sem zeros à direita e sem fazer contas, e diz que é calculado cada valor cujo facto termina em _calculado ou _calculada.',
    response_format => TYPE OBJECT(titulo STRING, pontos ARRAY(STRING))), r.READING),
  RETRIES = 2, GENERATED_AT = current_timestamp()
from REN_PAGE_READINGS_CHECK c
where c.ROUTE = r.ROUTE and array_size(c.BAD) > 0;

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
  c.VAR_ANO_CTWD_PCT CONSUMO_VAR_ACUMULADA_CORRIGIDA_PCT, c.VAR_12M_PCT CONSUMO_VAR_12M_PCT, c.VAR_12M_CTWD_PCT CONSUMO_VAR_12M_CORRIGIDA_PCT,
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

-- ---------- Eletricidade: views for the semantic view ----------
create or replace view REN_V_BALANCO_DIARIO as
select b.DAY DIA, r.ORD ORDEM, r.LABEL LINHA, b.TYPE TIPO, b.GWH ENERGIA_GWH, b.PEAK_MW PONTA_MW, b.PEAK_AT HORA_PONTA,
  b.EQ_DAY_GWH DIA_EQUIVALENTE_ANO_ANTERIOR_GWH, b.MTD_GWH ACUMULADO_MES_GWH, b.MTD_PREV_GWH ACUMULADO_MES_ANO_ANTERIOR_GWH
from CORE.REN_ELEC_BALANCE_DAILY b join CORE.REN_BALANCE_ROWS r on r.TYPE = b.TYPE;

create or replace view REN_V_BALANCO_MENSAL as
select b.MONTH MES, r.ORD ORDEM, r.LABEL LINHA, b.TYPE TIPO, b.GWH ENERGIA_GWH, b.PEAK_MW PONTA_MW, b.PEAK_AT DIA_HORA_PONTA,
  b.YTD_GWH ACUMULADO_ANO_GWH, b.PREV_GWH MES_ANO_ANTERIOR_GWH, b.PREV_YTD_GWH ACUMULADO_ANO_ANTERIOR_GWH
from CORE.REN_ELEC_BALANCE_MONTHLY b join CORE.REN_BALANCE_ROWS r on r.TYPE = b.TYPE;

create or replace view REN_V_PONTAS as
select p.DAY DIA, p.PEAK_MW PONTA_CONSUMO_MW, p.PEAK_AT HORA_PONTA, f.FORECAST PONTA_PREVISTA_MW, f.LOWER_BOUND PONTA_PREVISTA_MIN_MW, f.UPPER_BOUND PONTA_PREVISTA_MAX_MW
from (select DAY, PEAK_MW, PEAK_AT from CORE.REN_ELEC_PEAK_DAILY union all select DAY, null, null from ML.REN_PEAK_FC where DAY > (select max(DAY) from CORE.REN_ELEC_PEAK_DAILY)) p
left join ML.REN_PEAK_FC f on f.DAY = p.DAY;

create or replace view REN_V_RECORDES as
select r.LABEL LINHA, c.TYPE TIPO, c.RECORD_MW PONTA_HISTORICA_MW, c.RECORD_DAY DIA_PONTA, c.RECORD_AT HORA_PONTA
from CORE.REN_ELEC_RECORDS c join CORE.REN_BALANCE_ROWS r on r.TYPE = c.TYPE;

create or replace view REN_V_UTILIZACAO as
select MONTH MES, TYPE TECNOLOGIA, MW POTENCIA_MW, GWH PRODUCAO_GWH, UTIL_PCT UTILIZACAO_PCT from CORE.REN_ELEC_UTILISATION;

create or replace view REN_V_PRECOS_MENSAIS as
select s.MONTH MES, coalesce(m.PT_AVG, s.PT_AVG) PRECO_MEDIO_PT, s.PT_WEIGHTED PRECO_PONDERADO_CONSUMO, s.HOURS_ZERO_OR_LESS HORAS_PRECO_NULO_OU_NEGATIVO,
  s.HOURS_NEGATIVE HORAS_PRECO_NEGATIVO, s.HOURS_200_PLUS HORAS_PRECO_200_OU_MAIS, s.PT_MIN PRECO_MINIMO_PT, s.PT_MAX PRECO_MAXIMO_PT, s.SPLIT_PCT SEPARACAO_MERCADO_PCT,
  m.ES_AVG PRECO_MEDIO_ES, m.PT_VAZIO PRECO_VAZIO_PT, m.PT_FORA_VAZIO PRECO_FORA_VAZIO_PT, m.CAP_IMPORT_MW CAPACIDADE_IMPORTACAO_MW, m.CAP_EXPORT_MW CAPACIDADE_EXPORTACAO_MW
from CORE.REN_PRICE_MONTHLY_STATS s left join CORE.REN_PRICE_MONTHLY m on m.MONTH = s.MONTH;

create or replace view REN_V_PERFIL_PRECOS as
select YEAR ANO, HORA, PT_AVG PRECO_MEDIO_PT, PCT_ZERO_OR_LESS PCT_PRECO_NULO_OU_NEGATIVO from CORE.REN_PRICE_HOURLY_PROFILE;

create or replace view REN_V_TROCAS_DIARIAS as
select DAY DIA, IMPORT_GWH IMPORTACAO_FISICA_GWH, EXPORT_GWH EXPORTACAO_FISICA_GWH, IMPORT_PEAK_MW PONTA_IMPORTACAO_MW, EXPORT_PEAK_MW PONTA_EXPORTACAO_MW,
  PCT_QH_EXPORTING PCT_QUARTOS_HORA_EXPORTADOR, SPLIT_PCT SEPARACAO_MERCADO_PCT
from CORE.REN_EXCHANGE_DAILY;

create or replace view REN_V_PERFIL_TROCAS as
select YEAR ANO, HORA, IMPORT_MW IMPORTACAO_MEDIA_MW, EXPORT_MW EXPORTACAO_MEDIA_MW, PCT_EXPORTING PCT_TEMPO_EXPORTADOR from CORE.REN_EXCHANGE_HOURLY_PROFILE;

create or replace view REN_V_INTERLIGACOES as select LINHA, KV, ZONA, EM_SERVICO from CORE.REN_INTERCONNECTION_LINES;

create or replace view REN_V_RNT_INVENTARIO as
select YEAR ANO, KM_TOTAL, KM_400, KM_220, KM_150, MVA POTENCIA_TRANSFORMACAO_MVA, SUBESTACOES, POSTOS from CORE.REN_RNT_INVENTORY;

create or replace view REN_V_RNT_SUBESTACOES as
select NOME, SIGLA, ANO_ENTRADA, CONCELHO, TENSOES, TIPO, TRANSFORMACAO_MVA, AUTOTRANSFORMACAO_MVA, TRANSFORMACAO_MVA + AUTOTRANSFORMACAO_MVA POTENCIA_MVA,
  PAINEIS_400 + PAINEIS_220 + PAINEIS_150 + PAINEIS_60 PAINEIS
from CORE.REN_RNT_SUBSTATIONS;

-- Parallel circuits share their two ends, so each circuit gets a number.
create or replace view REN_V_RNT_LINHAS as
select INICIAL || ' – ' || FINAL || iff(count(*) over (partition by INICIAL, FINAL) > 1, ' (circuito ' || row_number() over (partition by INICIAL, FINAL order by KM, CONDUTOR) || ')', '') LINHA,
  INICIAL, FINAL, CONDUTOR, KM, KV, MVA_INVERNO, MVA_VERAO from CORE.REN_RNT_LINES;

create or replace view REN_V_RNT_QUALIDADE as
select q.YEAR ANO, q.ENF_MWH, q.TIE_MIN, q.SAIFI, q.SAIDI_MIN, q.MAIFI, q.TCD_PCT DISPONIBILIDADE_COMBINADA_PCT,
  t.PROPRIAS TIE_CAUSAS_PROPRIAS_MIN, t.EXCECIONAIS TIE_EVENTOS_EXCECIONAIS_MIN, round(t.PROPRIAS + t.EXCECIONAIS, 2) TIE_TOTAL_ERSE_MIN,
  e.PROPRIAS ENF_CAUSAS_PROPRIAS_MWH, e.EXCECIONAIS ENF_EVENTOS_EXCECIONAIS_MWH, round(e.PROPRIAS + e.EXCECIONAIS, 1) ENF_TOTAL_ERSE_MWH
from CORE.REN_RNT_QOS q
left join CORE.REN_RNT_QOS_SPLIT t on t.YEAR = q.YEAR and t.INDICADOR = 'TIE_MIN'
left join CORE.REN_RNT_QOS_SPLIT e on e.YEAR = q.YEAR and e.INDICADOR = 'ENF_MWH';

create or replace view REN_V_RNT_INCIDENTES as
select YEAR ANO, TOTAL INCIDENTES, ORIGEM_MAT INCIDENTES_ORIGEM_MAT, ORIGEM_AT_RNT INCIDENTES_ORIGEM_AT, REDES_EXTERNAS INCIDENTES_REDES_EXTERNAS, DEFEITOS_100KM
from CORE.REN_RNT_INCIDENTS;

create or replace view REN_V_RNT_APAGAO as select AT_LISBOA MOMENTO, FONTE, EVENTO from CORE.REN_RNT_BLACKOUT;

create or replace view REN_V_CAPACIDADE_RECECAO as
select INSTALACAO, ATRIBUIDA_MVA CAPACIDADE_COMPROMETIDA_MVA, UPP_UPAC_MVA CAPACIDADE_UPP_UPAC_MVA from CORE.REN_RNT_CAPACITY_COMMITTED;

create or replace view REN_V_SERVICOS_SISTEMA as
select PRODUTO, YEAR ANO, SUBIR_GWH ENERGIA_SUBIR_GWH, DESCER_GWH ENERGIA_DESCER_GWH, PRECO_SUBIR PRECO_MEDIO_SUBIR, PRECO_DESCER PRECO_MEDIO_DESCER
from CORE.REN_SYSTEM_SERVICES_BALANCING;

-- Quarter-hour flows of the last 45 days: when pumped storage and batteries charged and gave back.
create or replace view REN_V_ARMAZENAMENTO_QH as
select DAY DIA, HHMM QUARTO_HORA, CONSUMO CONSUMO_MW, HIDRICA HIDRICA_MW, BOMBAGEM CONSUMO_BOMBAGEM_MW, SOLAR SOLAR_MW, EOLICA EOLICA_MW,
  INJECAO_BATERIAS INJECAO_BATERIAS_MW, CARGA_BATERIAS CARGA_BATERIAS_MW
from CORE.REN_ELEC_FLEX_QH;

create or replace view REN_V_PERFIL_PRIMAVERA as
select YEAR ANO, HORA, CONSUMO_MW, SOLAR_MW, DAYS DIAS from CORE.REN_ELEC_PROFILE_HOURLY;

create or replace view REN_V_SENSIBILIDADE_TEMPERATURA as
select YEAR ANO, GWH_PER_HDD GWH_POR_GRAU_DIA_AQUECIMENTO, R2_HDD R2, GWH_PER_CDD GWH_POR_GRAU_DIA_ARREFECIMENTO, DAYS DIAS_UTEIS from CORE.REN_ELEC_TEMP_SENSITIVITY;

-- Figures quoted from the publications, each with its document.
create or replace view REN_V_FACTOS_PUBLICADOS as
select 'Interligações' TEMA, NOME, VALOR, UNIDADE, URL FONTE, null::string CITACAO from CORE.REN_INTERCONNECTION_FACTS
union all select 'Serviços de sistema', NOME, VALOR, UNIDADE, URL, null from CORE.REN_SYSTEM_SERVICES_FACTS
union all select 'Apagão de 28 de abril de 2025', NOME, VALOR, UNIDADE, URL, null from CORE.REN_RNT_BLACKOUT_FACTS where VALOR is not null
union all select 'Gás', NOME, VALOR, UNIDADE, URL, QUOTE from CORE.REN_GAS_PUBLISHED_FACTS
union all select 'Ativos e território', NOME, VALOR, UNIDADE, URL, QUOTE from CORE.REN_ATIVOS_PUBLISHED_FACTS
union all select 'Negócios e empresa', NOME, VALOR, UNIDADE, URL, QUOTE from CORE.REN_EMP_PUBLISHED_FACTS;

-- Ativos e território · Investimento e projetos
create or replace view REN_V_INV_INVESTIMENTO as
select PERIODO, ORD, SEGMENTO, CAPEX CAPEX_MEUR, TRANSFERENCIAS TRANSFERENCIAS_MEUR from CORE.REN_INV_CAPEX;

create or replace view REN_V_INV_PDIRT_COMPLEMENTARES as
select CODIGO, PROJETO, INDUTOR, MEUR_MIN INVESTIMENTO_MIN_MEUR, MEUR_MAX INVESTIMENTO_MAX_MEUR from CORE.REN_INV_PDIRT_COMPLEMENTARES;

create or replace view REN_V_INV_AIA as
select N_AIA, PROJETO, PROPONENTE, CONCELHOS, TIPO, KV, CP_INICIO INICIO_CONSULTA, CP_FIM FIM_CONSULTA, DECISAO, DATA_DECISAO,
  year(DATA_DECISAO) ANO_DECISAO, datediff(day, CP_FIM, DATA_DECISAO) DIAS_FIM_CONSULTA_DECISAO
from CORE.REN_INV_AIA;

create or replace view REN_V_INV_MARCOS as
select DIA, PRECISAO, PLANO, MARCO from CORE.REN_INV_MILESTONES;

-- Ativos e território · Gestão de ativos
create or replace view REN_V_ATV_TRANSFORMADORES as
select SIGLA, SUBESTACAO, UNIDADE, TIPO, REFRIGERACAO, TENSOES_KV, MVA, ANO_SERVICO, ANO_FABRICO,
  floor(ANO_FABRICO / 10) * 10 DECADA_FABRICO, 2025 - ANO_FABRICO IDADE_NO_FIM_DE_2025_ANOS
from CORE.REN_ATV_TRANSFORMADORES;

create or replace view REN_V_ATV_FIABILIDADE as
select EQUIPAMENTO, INDICADOR, UNIDADE, V2025 VALOR_2025, V2024 VALOR_2024, VARIACAO_PCT from CORE.REN_ATV_FIABILIDADE;

create or replace view REN_V_ATV_INDISPONIBILIDADE as
select TRIMESTRE, CIRCUITOS, HORAS_CIRCUITOS, TDCL_PCT, TRANSFORMADORES, HORAS_TRANSFORMADORES, TDTP_PCT from CORE.REN_ATV_INDISPONIBILIDADE;

create or replace view REN_V_ATV_PROGRAMAS_FIM_VIDA as
select ORD, PROGRAMA, CLASSE, INSTALACAO, CRITERIO, KEUR_ANO, ESTADO from CORE.REN_ATV_PROGRAMAS_FIM_VIDA;

create or replace view REN_V_ATV_INTERVENCOES as
select QUADRO, INTERVENCAO, INSTALACAO, ESTADO_DO_ATIVO, CAPEX_MEUR from CORE.REN_ATV_INTERVENCOES;

create or replace view REN_V_ATV_ESPECIES as
select ANO, ESPECIE, PCT from CORE.REN_ATV_ARBORIZACAO_ESPECIES;

-- Ativos e território · Território e resiliência (our calculations on open data, beside REN's own figures)
create or replace view REN_V_TER_KM_CLASSIFICADAS as
select REDE, CLASSE, KM from CORE.REN_TER_KM_CLASSIFICADAS;

create or replace view REN_V_TER_KM_POR_AREA as
select CLASSE, AREA, KM_LINHAS, KM_GASODUTOS from CORE.REN_TER_KM_POR_AREA;

create or replace view REN_V_TER_ARDIDAS_ANO as
select ANO, AREAS_ARDIDAS, HA_ICNF HA_ARDIDOS, KM_LINHAS, KM_GASODUTOS from CORE.REN_TER_ARDIDAS_ANO;

create or replace view REN_V_TER_FAIXAS as
select REDE, KM, LARGURA_MINIMA_M, HA_MINIMO from CORE.REN_TER_FAIXAS;

create or replace view REN_V_TER_CLIMA_ANO as
select ANO, DIAS, SUBESTACOES, DIAS_RAJADA_100, RAJADA_MAX RAJADA_MAX_KMH, DIA_RAJADA_MAX, SUBESTACAO_RAJADA_MAX, DIAS_40C, TMAX_MAX, DIA_TMAX, SUBESTACAO_TMAX
from CORE.REN_TER_CLIMA_ANO;

create or replace view REN_V_TER_KRISTIN_RAJADAS as
select POINT_ID, NAME SUBESTACAO, RAJADA_27 RAJADA_27_JAN_KMH, RAJADA_28 RAJADA_28_JAN_KMH from CORE.REN_TER_KRISTIN_RAJADAS;

create or replace view REN_V_TER_CEGONHAS as
select ANO, NINHOS, TAXA_ACIDENTES_PCT, PLATAFORMAS, DISSUASORES, NINHOS_TRANSFERIDOS from CORE.REN_TER_CEGONHAS;

-- Negócios · Internacional and Empresa · Finanças (REN's Relatórios Integrados and results reports)
create or replace view REN_V_FIN_PERIODOS as
select to_varchar(ANO) PERIODO, 'ano' TIPO, EBITDA EBITDA_MEUR, RESULTADO_LIQUIDO RESULTADO_LIQUIDO_MEUR, RESULTADO_RECORRENTE RESULTADO_RECORRENTE_MEUR,
  RESULTADO_FINANCEIRO RESULTADO_FINANCEIRO_MEUR, RAB_MEDIO RAB_MEDIO_MEUR, DIVIDA_LIQUIDA DIVIDA_LIQUIDA_MEUR, CUSTO_DIVIDA_PCT from CORE.REN_FIN_ANOS
union all
select PERIODO, 'janeiro a setembro', EBITDA, RESULTADO_LIQUIDO, null, RESULTADO_FINANCEIRO, RAB_MEDIO, DIVIDA_LIQUIDA, CUSTO_DIVIDA_PCT from CORE.REN_FIN_NOVE_MESES;

create or replace view REN_V_FIN_NEGOCIOS as
select NEGOCIO, EBITDA_9M25 EBITDA_9M25_MEUR, EBITDA_9M26 EBITDA_9M26_MEUR, RAB_9M25 RAB_MEDIO_9M25_MEUR, RAB_9M26 RAB_MEDIO_9M26_MEUR,
  ROR_9M25 RETORNO_BASE_9M25_PCT, ROR_9M26 RETORNO_BASE_9M26_PCT from CORE.REN_FIN_NEGOCIOS_9M;

create or replace view REN_V_FIN_EBITDA_DOMESTICO as
select RUBRICA, NIVEL, V2025 VALOR_2025_MEUR, V2024 VALOR_2024_MEUR from CORE.REN_FIN_DOMESTICO;

create or replace view REN_V_FIN_PONTES as
select 'Resultado líquido de 2024 a 2025' PONTE, ORD, PARCELA, MEUR, TIPO from CORE.REN_FIN_PONTE_RESULTADO
union all select 'Dívida líquida de dezembro de 2025 a setembro de 2026', ORD, PARCELA, MEUR, TIPO from CORE.REN_FIN_PONTE_DIVIDA;

create or replace view REN_V_FIN_MATURIDADES as
select ANO, DIVIDA DIVIDA_BRUTA_AJUSTADA_MEUR, LIQUIDEZ LIQUIDEZ_DISPONIVEL_MEUR from CORE.REN_FIN_MATURIDADES;

create or replace view REN_V_FIN_CUSTO_DIVIDA as
select ANO, PCT CUSTO_MEDIO_PCT from CORE.REN_FIN_CUSTO_DIVIDA;

create or replace view REN_V_FIN_NOTACOES as
select AGENCIA, NOTACAO, PERSPETIVA, DESDE from CORE.REN_FIN_NOTACOES;

create or replace view REN_V_INT_AQUISICOES as
select DIA, PRECISAO, EMPRESA, ATIVO, MEUR VALOR_MEUR from CORE.REN_INT_AQUISICOES;

create or replace view REN_V_INT_EBITDA as
select RUBRICA, V2025 VALOR_2025_MEUR, V2024 VALOR_2024_MEUR from CORE.REN_INT_EBITDA;

create or replace view REN_V_INT_CHILE_9M as
select EMPRESA, INDICADOR, V9M25 VALOR_9M25_MEUR, V9M26 VALOR_9M26_MEUR from CORE.REN_INT_CHILE_9M;

create or replace view REN_V_INT_ACIONISTAS as
select EMPRESA, ACIONISTA, PCT from CORE.REN_INT_ACIONISTAS;

create or replace view REN_V_INT_SERIES as
select EMPRESA, INDICADOR, ANO, VALOR, UNIDADE from CORE.REN_INT_SERIES;

create or replace view REN_V_INT_CONCESSOES as
select NOME, TIPO from CORE.REN_INT_CONCESSOES;

-- Empresa · Sustentabilidade and Pessoas e segurança (REN's Relatório Integrado 2025 and the 9M26 results report)
create or replace view REN_V_SUS_EMISSOES as
select ANO, AMBITO1 AMBITO1_TCO2EQ, AMBITO2 AMBITO2_TCO2EQ, AMBITO2_SEM_GO AMBITO2_SEM_GARANTIAS_TCO2EQ, GARANTIAS_ORIGEM GARANTIAS_ORIGEM_TCO2EQ,
  AMBITOS12 AMBITOS12_TCO2EQ, AMBITO3 AMBITO3_TCO2EQ, TOTAL TOTAL_TCO2EQ from CORE.REN_SUS_EMISSOES;

create or replace view REN_V_SUS_METAS as
select COMPROMISSO, REDUCAO_PCT, ANO_BASE, BASE BASE_TCO2EQ, META META_TCO2EQ, VALOR_2025 VALOR_2025_TCO2EQ, STATUS_PCT, ANO_META from CORE.REN_SUS_METAS;

create or replace view REN_V_SUS_COMPROMISSOS as
select COMPROMISSO, ANO_BASE, ANO_META, EM_2025, DESEMPENHO from CORE.REN_SUS_COMPROMISSOS;

create or replace view REN_V_SUS_METANO as
select EMPRESA, ANO, TCO2 TCO2EQ from CORE.REN_SUS_METANO;

create or replace view REN_V_SUS_SF6 as
select ANO, TCO2 TCO2EQ, MASSA_TON, TAXA_FUGA_PCT from CORE.REN_SUS_SF6;

create or replace view REN_V_SUS_ENERGIA as
select ANO, TOTAL_MWH, PERDAS_MWH, SEM_PERDAS_MWH, RENOVAVEL_PCT from CORE.REN_SUS_ENERGIA;

create or replace view REN_V_SUS_AGUA as
select ANO, CONSUMO_M3 from CORE.REN_SUS_AGUA;

create or replace view REN_V_SUS_TAXONOMIA as
select PERIODO, KPI, ALINHADO_PCT from CORE.REN_SUS_TAXONOMIA;

create or replace view REN_V_SUS_NOTACOES as
select ENTIDADE, NOTACAO, NOTA from CORE.REN_SUS_NOTACOES;

create or replace view REN_V_PES_SERIES as
select INDICADOR, ANO, VALOR, UNIDADE from CORE.REN_PES_SERIES;

create or replace view REN_V_PES_FORMACAO_AREAS as
select AREA, ANO, HORAS, PCT_PARTICIPANTES from CORE.REN_PES_FORMACAO_AREAS;

create or replace view REN_V_PES_SEGURANCA as
select GRUPO, ANO, INDICE_FREQUENCIA, INDICE_GRAVIDADE from CORE.REN_PES_SEGURANCA;

create or replace view REN_V_PES_ACIDENTES as
select GRUPO, HOMENS, MULHERES, HORAS_HOMENS, HORAS_MULHERES, MORTAIS, NAO_MORTAIS, DIAS_PERDIDOS from CORE.REN_PES_ACIDENTES;

-- Negócios · Telecomunicações, Empresa · Compras e fornecedores and Regulação (REN's Relatório Integrado 2025 and ERSE)
create or replace view REN_V_TEL_RECEITAS as
select MERCADO, PCT from CORE.REN_TEL_RECEITAS;

create or replace view REN_V_TEL_VARIACOES as
select SERVICO, VAR_PCT from CORE.REN_TEL_VARIACOES;

create or replace view REN_V_COM_ANOS as
select ANO, VOLUME VOLUME_MEUR, VOLUME_DC VOLUME_DIRECAO_COMPRAS_MEUR, PROCESSOS, PROCESSOS_DC PROCESSOS_DIRECAO_COMPRAS, QUALIFICACOES,
  QUALIFICADOS FORNECEDORES_QUALIFICADOS from CORE.REN_COM_ANOS;

create or replace view REN_V_COM_NIVEIS as
select NIVEL, PCT, PERFIL from CORE.REN_COM_NIVEIS;

-- Without the object and the suppliers: the portal names no technology vendors, and many IT contracts carry their names.
create or replace view REN_V_COM_CONTRATOS as
select ID, EMPRESA, PROCEDIMENTO, TIPO_CONTRATO, PRECO_EUR, DATA_CELEBRACAO, year(DATA_CELEBRACAO) ANO,
  PRAZO_DIAS, dateadd(day, PRAZO_DIAS, DATA_CELEBRACAO) FIM_CALCULADO from CORE.REN_COM_CONTRATOS;

create or replace view REN_V_REG_PROVEITOS as
select SETOR, ATIVIDADE, EMPRESA, ANTERIOR ANTERIOR_MIL_EUR, ATUAL ATUAL_MIL_EUR, PERIODO_ANTERIOR, PERIODO_ATUAL from CORE.REN_REG_PROVEITOS;

create or replace view REN_V_REG_TARIFAS as
select SETOR, TIPO, TARIFA, VAR_PCT, PERIODO from CORE.REN_REG_TARIFAS;

-- The next deadline of each obligation from today (our calculation): every year, or every odd or even year for the network plans.
create or replace view REN_V_REG_OBRIGACOES as
with o as (select *, year(current_date()) Y from CORE.REN_REG_OBRIGACOES),
n as (select *, case when PERIODICIDADE like '%ímpares%' then iff(mod(Y, 2) = 1, Y, Y + 1)
                     when PERIODICIDADE like '%pares%' then iff(mod(Y, 2) = 0, Y, Y + 1) else Y end Y0,
        iff(PERIODICIDADE like 'bienal%', 2, 1) STEP from o)
select ORD, ID, OBRIGACAO, DESCRICAO, EMPRESAS, DESTINATARIO, PRAZO_TEXTO, MES, DIA, PERIODICIDADE, BASE_LEGAL, URL, CITACAO,
  EVID_TIPO, EVID_TEXTO, EVID_DATA, EVID_URL,
  iff(date_from_parts(Y0, MES, DIA) >= current_date(), date_from_parts(Y0, MES, DIA), date_from_parts(Y0 + STEP, MES, DIA)) PROXIMO_PRAZO
from n;

create or replace view REN_V_GO_FLUXOS as
select f.FLUXO, f.ANO, f.GO, iff(f.ANO = e.ANO, e.MES, 12) ATE_MES from CORE.REN_GO_FLUXOS f, CORE.REN_GO_EDICAO e;

create or replace view REN_V_GO_TECNOLOGIAS as
select t.TECNOLOGIA, t.ANO, t.GO, iff(t.ANO = e.ANO, e.MES, 12) ATE_MES from CORE.REN_GO_TECNOLOGIAS t, CORE.REN_GO_EDICAO e;

-- Gás · Gestão do sistema de gás (rede de transporte, consumo por segmento, origem, mercado)
create or replace view REN_V_GAS_BALANCO_DIARIO as
select DAY DIA, ENTRADAS_GWH, RNTG_ENTRADA_TGNL_GWH ENTRADA_SINES_GWH, RNTG_ENTRADA_INTERLIGACOES_GWH ENTRADA_ESPANHA_GWH,
  RNTG_ENTRADA_ARMAZENAMENTO_GWH ENTRADA_CARRICO_GWH, SAIDAS_GWH, RNTG_SAIDA_GRMS_GWH SAIDA_GRMS_GWH, RNTG_SAIDA_INTERLIGACOES_GWH SAIDA_ESPANHA_GWH,
  RNTG_SAIDA_ARMAZENAMENTO_GWH SAIDA_CARRICO_GWH, RNTG_EXISTENCIAS_GWH EXISTENCIAS_REDE_GWH, PEAK_MW HORA_MAIOR_CONSUMO_MW, PEAK_HORA HORA_MAIOR_CONSUMO
from CORE.REN_GAS_BALANCE_DAILY;

create or replace view REN_V_GAS_HORAS as
select DAY DIA, HORA, TOTAL_MW CONSUMO_MW, ELETRICO_MW, DISTRIBUICAO_MW, AP_MW CLIENTES_AP_MW, UAG_MW from CORE.REN_GAS_HOURLY;

create or replace view REN_V_GAS_BALANCO_MENSAL as
select MONTH MES, CONSUMO_GWH, ELETRICO_GWH, CONVENCIONAL_GWH, DISTRIBUICAO_GWH, AP_GWH, UAG_GWH,
  ENTRADA_TGNL_GWH ENTRADA_SINES_GWH, ENTRADA_INTERLIGACOES_GWH ENTRADA_ESPANHA_GWH, ENTRADA_ARMAZENAMENTO_GWH ENTRADA_CARRICO_GWH,
  SAIDA_GRMS_GWH, SAIDA_INTERLIGACOES_GWH SAIDA_ESPANHA_GWH, SAIDA_ARMAZENAMENTO_GWH SAIDA_CARRICO_GWH, PEAK_MW PONTA_MW, PEAK_DAY DIA_PONTA
from CORE.REN_GAS_MONTHLY;

create or replace view REN_V_GAS_ORIGEM as
select MONTH MES, ORIGEM, PCT, GWH, APROVISIONAMENTO_GWH from CORE.REN_GAS_ORIGIN_MONTHLY;

create or replace view REN_V_GAS_ANUAL as
select YEAR ANO, MONTHS MESES, CONSUMO_GWH, ELETRICO_GWH, CONVENCIONAL_GWH from CORE.REN_GAS_YEARLY;

create or replace view REN_V_GAS_TEMPERATURA as
select YEAR ANO, GWH_PER_HDD GWH_POR_GRAU_DIA_AQUECIMENTO, R2, DAYS DIAS_UTEIS from CORE.REN_GAS_TEMP_SENSITIVITY;

create or replace view REN_V_GNL_MENSAL as
select MONTH MES, NAVIOS NAVIOS_DESCARREGADOS, DESCARGA_GWH, RECARGAS RECARGAS_DE_NAVIOS, EMISSAO_GWH EMISSAO_PARA_A_REDE_GWH, CISTERNAS, CISTERNAS_GWH,
  EXISTENCIAS_GWH EXISTENCIAS_FIM_MES_GWH, EXISTENCIAS_PCT EXISTENCIAS_FIM_MES_PCT,
  NAVIOS_ANO NAVIOS_ACUMULADO_ANO, DESCARGA_ANO_GWH DESCARGA_ACUMULADA_ANO_GWH, EMISSAO_ANO_GWH EMISSAO_ACUMULADA_ANO_GWH,
  CISTERNAS_ANO CISTERNAS_ACUMULADO_ANO, CISTERNAS_ANO_GWH CISTERNAS_ACUMULADO_ANO_GWH
from CORE.REN_GNL_MONTHLY;

create or replace view REN_V_GNL_ORIGEM as
select MONTH MES, ORIGEM, GWH from CORE.REN_GNL_ORIGIN_MONTHLY;

create or replace view REN_V_GNL_TEMPOS as
select YEAR ANO, INDICADOR, HHMMSS TEMPO from CORE.REN_GNL_TIMES;

create or replace view REN_V_ARM_MENSAL as
select MONTH MES, INJECAO_GWH, EXTRACAO_GWH, EXISTENCIAS_GWH EXISTENCIAS_FIM_MES_GWH, EXISTENCIAS_PCT EXISTENCIAS_FIM_MES_PCT_CAPACIDADE_COMERCIAL,
  INJECAO_ANO_GWH INJECAO_ACUMULADA_ANO_GWH, EXTRACAO_ANO_GWH EXTRACAO_ACUMULADA_ANO_GWH
from CORE.REN_ARM_MONTHLY;

create or replace view REN_V_ARM_DIARIO as
select DAY DIA, INJECAO_GWH, EXTRACAO_GWH, EXISTENCIAS_GWH, EXISTENCIAS_PCT EXISTENCIAS_PCT_CAPACIDADE_COMERCIAL from CORE.REN_ARM_DAILY;

create or replace view REN_V_GAS_INFRAESTRUTURA as
select YEAR ANO, KM KM_GASODUTO, GRMS, TANQUES TANQUES_GNL, GNL_M3 CAPACIDADE_TANQUES_M3, REGAS_M3N_H REGASEIFICACAO_M3N_H, NAVIO_MAX_M3 MAIOR_NAVIO_M3,
  CISTERNAS_M3N_H ENCHIMENTO_CISTERNAS_M3N_H, CAVIDADES, ARM_MM3 CAPACIDADE_ARMAZENAMENTO_MM3
from CORE.REN_GAS_NETWORK_YEARLY;

create or replace view REN_V_ARM_CAVIDADES as
select CAVIDADE, GWH CAPACIDADE_GWH from CORE.REN_ARM_CAVITIES;

create or replace view REN_V_DIST_CONCELHOS as
select CONCELHO, DISTRITO, YEAR ANO, PONTOS PONTOS_DE_ABASTECIMENTO, MWH ENERGIA_VEICULADA_MWH, KM_BP KM_REDE_SECUNDARIA_BP, INVESTIMENTO_KEUR
from CORE.REN_DIST_CONCELHOS;

create or replace view REN_V_DIST_OPERADORES as
select ORD OPERADOR, PONTOS PONTOS_DE_ENTREGA_2025, PONTOS_2024 PONTOS_DE_ENTREGA_2024, KM KM_REDE_2025, KM_2024 KM_REDE_2024 from CORE.REN_DIST_OPERATORS;

create or replace view REN_V_DIST_INDICADORES as
select INDICADOR, YEAR ANO, VALOR, UNIDADE from CORE.REN_DIST_KPIS;

-- One row per operator, year, indicator and type of interruption, as ERSE prints them: minutes per interruption cannot be
-- added across types (each is an average over its own interruptions), so the view keeps the types apart.
create or replace view REN_V_DIST_CONTINUIDADE as
select ORD OPERADOR, YEAR ANO, INDICADOR, TIPO, VALOR from CORE.REN_DIST_CONTINUITY
unpivot (VALOR for TIPO in (NAO_CONTROLAVEL_ACIDENTAL, NAO_CONTROLAVEL_PREVISTA, CONTROLAVEL_ACIDENTAL, CONTROLAVEL_PREVISTA_RENOVACAO, CONTROLAVEL_PREVISTA_OUTRAS))
where VALOR > 0;

-- The daily higher heating value ENTSOG publishes at the entry points (kWh/m3(n)); a point has a value on the days gas
-- enters through it.
create or replace view REN_V_GAS_PCS_DIARIO as
select DAY DIA, PCS_SINES PCS_SINES_KWH_M3, PCS_VIP_ENTRADA PCS_VIP_IBERICO_KWH_M3, PCS_CARRICO PCS_CARRICO_KWH_M3 from CORE.REN_GAS_ENTSOG_DAILY
where PCS_SINES is not null or PCS_VIP_ENTRADA is not null or PCS_CARRICO is not null;

create or replace view REN_V_DIST_RANKING as
select ORD OPERADOR, INDICADOR, PCT, PADRAO, CUMPRE from CORE.REN_DIST_RANKING;

create or replace view REN_V_GAS_QUALIDADE as
select PONTO, PCS_MIN, PCS_MEDIANA, PCS_MAX, WOBBE_MIN, WOBBE_MAX, DENSIDADE_MIN, DENSIDADE_MAX from CORE.REN_GAS_QUALITY;

create or replace view REN_V_GAS_RENOVAVEL_CONCELHOS as
select CONCELHO, INJECAO_MWH INJECAO_PROJETADA_MWH, CONSUMO_MWH, SUBSTITUICAO_PCT from CORE.REN_DIST_RENOVAVEL_CONCELHOS;

create or replace view REN_V_GAS_MERCADO as
select MONTH MES, PT_EUR_MWH PRECO_GAS_PT, ES_EUR_MWH PRECO_GAS_ES, ELEC_PT_EUR_MWH PRECO_ELETRICIDADE_PT, TOTAL_MWH NEGOCIADO_PT_MWH,
  DIARIO_MWH, INTRADIARIO_MWH, FIM_DE_SEMANA_MWH, CAP_IMPORTACAO_GWH, CAP_EXPORTACAO_GWH
from CORE.REN_GAS_MARKET_MONTHLY;

create or replace view REN_V_CAPACIDADE_ATRIBUIVEL as
select ORD ORDEM, DESCRICAO ORIGEM, MVA, HORIZONTE from CORE.REN_RNT_CAPACITY_ATTRIBUTABLE;

create or replace view REN_V_PLATAFORMAS as
select PLATAFORMA, PRODUTO, LIGADA_EM, TERMINADA_EM, ESTADO from CORE.REN_BALANCING_PLATFORMS;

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
    projecao as REN_V_PROJECAO primary key (ANO) comment = 'Projeção do consumo de eletricidade de 2026: meses publicados mais a previsão até 31 de dezembro',
    bdia as REN_V_BALANCO_DIARIO primary key (DIA, TIPO) comment = 'Balanço energético diário da REN, linha a linha (produção por fonte, armazenamento, trocas, consumo), últimos 45 dias: energia em GWh, ponta em MW e hora, dia equivalente do ano anterior, acumulado do mês',
    bmes as REN_V_BALANCO_MENSAL primary key (MES, TIPO) comment = 'Balanço energético mensal da REN desde janeiro de 2011, linha a linha: energia do mês e acumulado do ano, os mesmos períodos do ano anterior e a ponta do mês (MW, desde 2023)',
    pontas as REN_V_PONTAS primary key (DIA) comment = 'Ponta diária do consumo de eletricidade (MW e hora) desde 2023 e a previsão Snowflake ML da ponta para os próximos 14 dias, com intervalo de 80%',
    recordes as REN_V_RECORDES primary key (TIPO) comment = 'Ponta máxima de cada linha do balanço (MW, dia e hora) na série quarto-horária do Data Hub, que começa em 2023. Para o consumo, a eólica, a solar, a bombagem e a produção total coincidem com as pontas históricas que a REN publica, verificadas em cada atualização',
    utilizacao as REN_V_UTILIZACAO primary key (MES, TECNOLOGIA) comment = 'Utilização da potência instalada por tecnologia e mês, definição da REN: produção do mês / (potência x horas do mês), %',
    precosm as REN_V_PRECOS_MENSAIS primary key (MES) comment = 'Preços do mercado diário por mês desde 2023: a média publicada pela REN, a média ponderada pelo consumo (cálculo nosso), horas com preço nulo ou negativo, separação de mercado e capacidade de interligação',
    perfilp as REN_V_PERFIL_PRECOS primary key (ANO, HORA) comment = 'Preço médio do mercado diário por hora do dia (hora de Lisboa) e ano',
    trocas as REN_V_TROCAS_DIARIAS primary key (DIA) comment = 'Trocas físicas com Espanha por dia: importação e exportação em GWh, pontas em MW, quartos de hora exportadores',
    perfilt as REN_V_PERFIL_TROCAS primary key (ANO, HORA) comment = 'Importação e exportação física média por hora do dia e ano, MW',
    interlig as REN_V_INTERLIGACOES primary key (LINHA) comment = 'Linhas de interligação Portugal-Espanha: as nove em serviço no fim de 2025 e Ponte de Lima-Fontefría, inaugurada a 2 de julho de 2026',
    rnt as REN_V_RNT_INVENTARIO primary key (ANO) comment = 'Inventário da Rede Nacional de Transporte no fim de cada ano, 2021 a 2025: km por tensão, potência de transformação, subestações e postos (relatórios de qualidade da REN)',
    subest as REN_V_RNT_SUBESTACOES primary key (SIGLA) comment = 'Subestações e postos de corte da RNT a 31-12-2025, com concelho, ano de entrada em serviço, tensões e potência (Caracterização da RNT, Anexo A)',
    linhas as REN_V_RNT_LINHAS primary key (LINHA) comment = 'Circuitos de linha da RNT a 31-12-2025 com comprimento, tensão e capacidade térmica de inverno e de verão (Caracterização da RNT, Anexo B)',
    qualidade as REN_V_RNT_QUALIDADE primary key (ANO) comment = 'Qualidade de serviço da RNT, 2021 a 2025: ENF, TIE, SAIFI, SAIDI, MAIFI e disponibilidade combinada (relatórios da REN), e a separação entre causas próprias e eventos excecionais com o respetivo total (relatórios da ERSE)',
    incidentes as REN_V_RNT_INCIDENTES primary key (ANO) comment = 'Incidentes com impacto na RNT por origem e defeitos por 100 km de linha aérea, 2021 a 2025',
    apagao as REN_V_RNT_APAGAO primary key (MOMENTO) comment = 'Cronologia da reposição do sistema português depois do apagão ibérico de 28 de abril de 2025, hora de Lisboa',
    rececao as REN_V_CAPACIDADE_RECECAO primary key (INSTALACAO) comment = 'Capacidade atribuída ou comprometida a nova produção que ainda não estava ligada a 31-12-2025, por instalação da RNT, MVA (Caracterização da RNT, Anexo N): duas colunas que se somam, a atribuída a centros produtores (não UPP/UPAC) e a atribuída a UPP/UPAC',
    servicos as REN_V_SERVICOS_SISTEMA primary key (PRODUTO, ANO) comment = 'Energia de regulação ativada em Portugal (mFRR, TERRE) por sentido, GWh, e preço médio, €/MWh, 2024 e 2025 (relatórios de mercado da ERSE)',
    armaz as REN_V_ARMAZENAMENTO_QH primary key (DIA, QUARTO_HORA) comment = 'Quarto de hora a quarto de hora, últimos 45 dias: consumo, hídrica, consumo em bombagem, solar, eólica e baterias, MW médios. Use para saber a que horas houve bombagem ou carga de baterias',
    primavera as REN_V_PERFIL_PRIMAVERA primary key (ANO, HORA) comment = 'Consumo médio e solar por hora do dia (hora de Lisboa), dias úteis de abril e maio, por ano, MW',
    sensib as REN_V_SENSIBILIDADE_TEMPERATURA primary key (ANO) comment = 'Sensibilidade do consumo de um dia útil à temperatura, por ano: GWh por grau-dia de aquecimento (base 16 °C) e de arrefecimento (base 22 °C), regressão sobre os dias úteis',
    publicados as REN_V_FACTOS_PUBLICADOS primary key (NOME) comment = 'Valores publicados pela REN, ERSE e ENTSO-E: custo dos serviços de sistema, capacidade de interligação de 2025, margens da reserva mFRR, números do apagão de 2025 e, no tema Gás, os valores dos relatórios de gás de 2025 (Dados Técnicos, Relatório Integrado, PDIRG, ERSE) e, no tema Ativos e território, o investimento, as propostas de PDIRT e PDIRG, a vegetação e a arborização das faixas de servidão, a pesquisa de fugas e a manutenção, e, no tema Negócios e empresa, os resultados, a base de ativos, a dívida e as notações do Grupo e os negócios internacionais (Transemel, Electrogas, Cahora Bassa), as emissões, o metano, o SF6, a energia, a água, as notações ESG e a Taxonomia, e os colaboradores, a formação e a segurança no trabalho, cada um com a frase do documento',
    atribuivel as REN_V_CAPACIDADE_ATRIBUIVEL primary key (ORDEM) comment = 'Capacidade de receção de nova produção que ainda pode ser atribuída na RNT, por origem, MVA (Caracterização da RNT de 2025); diferente da capacidade já comprometida',
    plataformas as REN_V_PLATAFORMAS primary key (PLATAFORMA) comment = 'Plataformas europeias de energia de balanço: produto, data de ligação de Portugal e estado',
    gbal as REN_V_GAS_BALANCO_DIARIO primary key (DIA) comment = 'Balanço diário da rede de transporte de gás desde 2010, GWh: entradas (terminal de Sines, Espanha pelo VIP Ibérico, extração do Carriço), saídas (GRMS para a distribuição e clientes, Espanha, injeção no Carriço), existências na rede e a hora de maior consumo (MW, desde 2014). O dia de gás vai das 5h às 5h',
    ghoras as REN_V_GAS_HORAS primary key (DIA, HORA) comment = 'Consumo de gás hora a hora desde 2014, MW médios por segmento: produção de eletricidade, distribuição (GRMS), clientes de alta pressão e UAG. HORA é o início da hora (05:00 é a primeira do dia de gás)',
    gbm as REN_V_GAS_BALANCO_MENSAL primary key (MES) comment = 'Balanço mensal do gás desde janeiro de 2010, GWh: consumo por segmento, entradas e saídas da rede de transporte e a ponta horária do mês (MW, desde 2014)',
    gorigem as REN_V_GAS_ORIGEM primary key (MES, ORIGEM) comment = 'Aprovisionamento por origem em cada mês desde 2010, como a REN o publica, % e GWh: o GNL descarregado em Sines por país e, em Interligações Espanha, só a soma do saldo importador diário com Espanha (nos dias em que Portugal exporta mais do que importa conta zero). Para o gás que entrou de Espanha use o balanço da rede de transporte',
    ganual as REN_V_GAS_ANUAL primary key (ANO) comment = 'Consumo anual de gás desde 2010 por segmento, GWh; MESES = 12 nos anos completos',
    gtemp as REN_V_GAS_TEMPERATURA primary key (ANO) comment = 'Sensibilidade do consumo de gás convencional de um dia útil à temperatura, por ano desde 2010: GWh por grau-dia de aquecimento (base 16 °C), cálculo nosso',
    gmercado as REN_V_GAS_MERCADO primary key (MES) comment = 'Mercado de gás por mês desde março de 2021: preço médio em Portugal e Espanha publicado pela REN, preço médio da eletricidade em Portugal, gás negociado na zona portuguesa do MIBGAS (MWh) e capacidade de interligação do mês (GWh)',
    gnlm as REN_V_GNL_MENSAL primary key (MES) comment = 'Terminal de GNL de Sines por mês desde 2010, do quadro mensal da REN: navios descarregados e a sua energia, recargas de navios, emissão para a rede, cisternas (número e GWh) e existências no fim do mês (GWh e %)',
    gnlo as REN_V_GNL_ORIGEM primary key (MES, ORIGEM) comment = 'GNL descarregado em Sines por país de origem e mês desde 2010, GWh, do quadro mensal da REN',
    gnlt as REN_V_GNL_TEMPOS primary key (ANO, INDICADOR) comment = 'Indicadores de qualidade de serviço do terminal de GNL publicados pela ERSE, 2020 a 2025: tempos médios de descarga de navios e de enchimento de cisternas e os respetivos atrasos (hh:mm:ss)',
    armm as REN_V_ARM_MENSAL primary key (MES) comment = 'Armazenamento subterrâneo do Carriço por mês desde 2010, do quadro mensal da REN: injeção, extração e existências no fim do mês (GWh, e em % da capacidade disponível para fins comerciais)',
    armd as REN_V_ARM_DIARIO primary key (DIA) comment = 'Armazenamento do Carriço por dia desde 2010: injeção e extração (GWh) e existências (GWh, e em % da capacidade disponível para fins comerciais, 3 570 GWh segundo a ERSE)',
    infra as REN_V_GAS_INFRAESTRUTURA primary key (ANO) comment = 'Infraestrutura de gás da REN no fim de cada ano desde 2010, do quadro da rede do Data Hub: km de gasoduto, tanques e capacidade de GNL, regaseificação, maior navio, enchimento de cisternas, cavidades e capacidade de armazenamento',
    cavid as REN_V_ARM_CAVIDADES primary key (CAVIDADE) comment = 'Capacidade de cada uma das seis cavidades do Carriço no fim de 2024, GWh (PDIRG 2026-2035)',
    dconc as REN_V_DIST_CONCELHOS primary key (CONCELHO, ANO) comment = 'Os 29 concelhos da REN Portgás, 2022 a 2025 (PDIRD 2026, Anexo 1): pontos de abastecimento e energia veiculada (MWh); em 2025 também km de rede secundária de baixa pressão e investimento (k€)',
    dop as REN_V_DIST_OPERADORES primary key (OPERADOR) comment = 'Os onze operadores das redes de distribuição de gás no fim de 2025 e de 2024 (ERSE): pontos de entrega e km de rede',
    dind as REN_V_DIST_INDICADORES primary key (INDICADOR, ANO) comment = 'Indicadores da REN Portgás de 2021 a 2025 (Relatório Integrado 2025): gás veiculado, km de rede, ramais, pontos de abastecimento, chamadas e intervenções de emergência, tempos de resposta e roturas',
    dcont as REN_V_DIST_CONTINUIDADE primary key (OPERADOR, ANO, INDICADOR, TIPO) comment = 'Continuidade de serviço de cada operador de distribuição, 2022 a 2025 (ERSE), por tipo de interrupção: interrupções por 1 000 clientes, minutos por cliente e minutos por interrupção. Os minutos por interrupção de tipos diferentes não se somam',
    gpcs as REN_V_GAS_PCS_DIARIO primary key (DIA) comment = 'Poder calorífico superior de cada dia nos pontos de entrada (ENTSOG), kWh/m3(n): Sines (terminal de GNL), VIP Ibérico e Carriço; um ponto só tem valor nos dias em que entra gás por ele',
    drank as REN_V_DIST_RANKING primary key (OPERADOR, INDICADOR) comment = 'Os onze operadores de distribuição em 2025 (ERSE): % de leituras até 64 dias e % de emergências com chegada ao local até 60 minutos, o padrão aplicável quando publicado e se o operador o cumpre',
    gqual as REN_V_GAS_QUALIDADE primary key (PONTO) comment = 'Qualidade do gás nos dez pontos monitorizados da rede de transporte em 2025 (ERSE): poder calorífico superior (kWh/m3(n)), índice de Wobbe (MJ/m3(n)) e densidade relativa',
    grenc as REN_V_GAS_RENOVAVEL_CONCELHOS primary key (CONCELHO) comment = 'Injeção de gases renováveis projetada pelo PDIRD 2026 em oito concelhos da REN Portgás: MWh por ano, consumo do concelho e % substituída',
    icapex as REN_V_INV_INVESTIMENTO primary key (PERIODO, SEGMENTO) comment = 'Investimento (CAPEX) e transferências para a base de ativos do Grupo REN por segmento, M€: os anos de 2023 a 2025 (Relatórios Integrados) e janeiro a setembro de 2025 e de 2026 (relatório de resultados 9M26)',
    ipdirt as REN_V_INV_PDIRT_COMPLEMENTARES primary key (CODIGO) comment = 'Os treze projetos complementares da proposta de PDIRT 2025-2034 (ainda por aprovar), com o investimento da ficha de cada um, M€ a custos diretos externos; a Zona Livre Tecnológica de Viana do Castelo é um intervalo',
    iaia as REN_V_INV_AIA primary key (N_AIA) comment = 'Os processos de avaliação de impacte ambiental com uma empresa do Grupo REN como proponente (APA, SIAIA), desde 1995: projeto, tipo, tensão, consulta pública, sentido e data da decisão',
    imarcos as REN_V_INV_MARCOS primary key (DIA, PLANO) comment = 'As etapas dos planos de investimento das redes de transporte (PDIRT, eletricidade; PDIRG, gás): aprovação do plano em aplicação, proposta, consulta pública e pareceres',
    atrf as REN_V_ATV_TRANSFORMADORES primary key (SIGLA, UNIDADE) comment = 'Os 217 transformadores de potência da RNT no fim de 2025 (Caracterização da RNT, Anexo D): subestação, tensões, MVA, ano de entrada em serviço e ano de fabrico; a idade é um cálculo nosso',
    afiab as REN_V_ATV_FIABILIDADE primary key (INDICADOR) comment = 'Indicadores de fiabilidade dos principais equipamentos da RNT em 2025 e 2024 (Relatório da Qualidade de Serviço 2025, Quadro B): taxas de falhas de linhas, subestações, transformadores e disjuntores, e sistemas de proteção',
    aind as REN_V_ATV_INDISPONIBILIDADE primary key (TRIMESTRE) comment = 'Indisponibilidade dos circuitos de linha e dos transformadores de potência da RNT em cada trimestre de 2025 (ERSE): número em serviço, horas de indisponibilidade e taxa de disponibilidade (Tdcl, Tdtp)',
    aprog as REN_V_ATV_PROGRAMAS_FIM_VIDA primary key (ORD) comment = 'Os 28 programas de gestão de ativos em fim de vida útil da proposta de PDIRG 2026-2035 (ainda por aprovar): classe de equipamento, infraestrutura (RNTG, TGNL, AS), regra, mil euros por ano e se é um programa novo',
    aint as REN_V_ATV_INTERVENCOES primary key (QUADRO) comment = 'Intervenções em ativos específicos propostas no PDIRG 2026-2035 para 2026-2030: infraestrutura, estado do ativo e CAPEX, M€',
    aesp as REN_V_ATV_ESPECIES primary key (ANO, ESPECIE) comment = 'Espécies plantadas pela REN nas faixas de servidão em 2024 e 2025, % da área arborizada de cada ano (Relatórios Integrados)',
    tkm as REN_V_TER_KM_CLASSIFICADAS primary key (REDE, CLASSE) comment = 'Cálculo nosso: km das linhas (150 a 400 kV) e dos gasodutos de transporte do OpenStreetMap dentro das ZEC, ZPE e áreas protegidas da DGT; CLASSE Qualquer conta cada troço uma vez, Total é a rede mapeada',
    tarea as REN_V_TER_KM_POR_AREA primary key (CLASSE, AREA) comment = 'Cálculo nosso: km de linhas e de gasodutos dentro de cada ZEC, ZPE ou área protegida',
    tard as REN_V_TER_ARDIDAS_ANO primary key (ANO) comment = 'Áreas ardidas de cada ano de 2009 a 2025 (ICNF, ha) e, por cálculo nosso, os km de linhas e de gasodutos dentro delas (não são km danificados)',
    tfx as REN_V_TER_FAIXAS primary key (REDE) comment = 'Cálculo nosso: faixas mínimas de gestão de combustível do Decreto-Lei n.º 82/2021 (10 m de cada lado das linhas, 7 m de cada lado dos gasodutos), medidas a partir do eixo: uma estimativa mínima, em ha',
    tclima as REN_V_TER_CLIMA_ANO primary key (ANO) comment = 'Open-Meteo (reanálise) nas subestações da RNT, por ano desde 2016: dias com rajada de 100 km/h ou mais e dias com 40 °C ou mais em pelo menos uma subestação, e os máximos (cálculo nosso; 2026 até novembro)',
    tkri as REN_V_TER_KRISTIN_RAJADAS primary key (POINT_ID) comment = 'Open-Meteo (reanálise): rajada máxima em cada subestação da RNT a 27 e a 28 de janeiro de 2026, durante a depressão Kristin (cálculo nosso)',
    tceg as REN_V_TER_CEGONHAS primary key (ANO) comment = 'Cegonha-branca nos apoios da REN, 2023 a 2025 (Relatório Integrado): ninhos, taxa de acidentes, plataformas, dissuasores e ninhos transferidos',
    fper as REN_V_FIN_PERIODOS primary key (PERIODO) comment = 'Indicadores do Grupo REN, M€ e %: anos de 2023 a 2025 (Relatório Integrado 2025) e janeiro a setembro de 2025 e de 2026 (relatório de resultados 9M26); TIPO ano ou janeiro a setembro',
    fneg as REN_V_FIN_NEGOCIOS primary key (NEGOCIO) comment = 'Eletricidade, transporte de gás e distribuição de gás de janeiro a setembro de 2025 e de 2026: EBITDA, RAB médio e retorno base do RAB (relatório de resultados 9M26)',
    fdom as REN_V_FIN_EBITDA_DOMESTICO primary key (RUBRICA) comment = 'EBITDA doméstico de 2025 e 2024 linha a linha (Relatório Integrado 2025), M€, custos negativos; NIVEL 2 são as parcelas dos proveitos de ativos',
    fpon as REN_V_FIN_PONTES primary key (PONTE, ORD) comment = 'Do resultado líquido de 2024 ao de 2025 e da dívida líquida de dezembro de 2025 à de setembro de 2026, parcela a parcela, M€ (TIPO total ou variacao)',
    fmat as REN_V_FIN_MATURIDADES primary key (ANO) comment = 'Dívida bruta ajustada por ano de vencimento e, por ano, a liquidez dos programas de papel comercial e empréstimos, M€, em setembro de 2026; os totais publicados (dívida bruta ajustada 2 355 M€, liquidez disponível 1 274 M€, com 80 M€ de linhas de crédito e 29 M€ de caixa sem ano) estão nos factos publicados',
    fcus as REN_V_FIN_CUSTO_DIVIDA primary key (ANO) comment = 'Custo médio da dívida de 2016 a janeiro-setembro de 2026, %',
    fnot as REN_V_FIN_NOTACOES primary key (AGENCIA) comment = 'Notações de risco da REN (Fitch, Moodys, S&P), com a perspetiva e a data',
    iaq as REN_V_INT_AQUISICOES primary key (ATIVO) comment = 'Aquisições da REN no Chile: Electrogas (2017), Transemel (2019), Tensa e um portfólio de ativos de transmissão (2025), M€',
    iebt as REN_V_INT_EBITDA primary key (RUBRICA) comment = 'EBITDA dos negócios internacionais de 2025 e 2024 linha a linha, M€, custos negativos (Transemel, Tensa e Electrogas)',
    ichl as REN_V_INT_CHILE_9M primary key (EMPRESA, INDICADOR) comment = 'Receitas e EBITDA no Chile de janeiro a setembro de 2025 e de 2026, M€ (Electrogas a 100%)',
    iacc as REN_V_INT_ACIONISTAS primary key (EMPRESA, ACIONISTA) comment = 'Estrutura acionista da Electrogas e da Hidroeléctrica de Cahora Bassa (HCB), %',
    iser as REN_V_INT_SERIES primary key (EMPRESA, INDICADOR, ANO) comment = 'Electrogas e HCB por ano: valor da participação, resultado apropriado, dividendos (mil euros) e produção da HCB (GWh)',
    icon as REN_V_INT_CONCESSOES primary key (NOME) comment = 'As concessões adjudicadas à Transemel de 2022 a 2025: oito subestações, uma linha e uma expansão',
    semi as REN_V_SUS_EMISSOES primary key (ANO) comment = 'Emissões do Grupo REN por âmbito, 2023 a 2025, tCO2eq (Relatório Integrado 2025); o âmbito 2 é market-based, com e sem as Garantias de Origem',
    smet as REN_V_SUS_METAS primary key (COMPROMISSO) comment = 'Metas de 2030 do quadro do relatório: ano base, valor base, meta, valor de 2025 (tCO2eq) e 2025 face à base (%); a meta de metano do quadro (5 585) é metade da base e não corresponde aos -30% do compromisso',
    scmp as REN_V_SUS_COMPROMISSOS primary key (COMPROMISSO) comment = 'Os compromissos de sustentabilidade da REN, com o valor de 2025 e o desempenho face ao objetivo, como o Relatório Integrado 2025 os escreve (texto)',
    sch4 as REN_V_SUS_METANO primary key (EMPRESA, ANO) comment = 'Emissões de metano das infraestruturas de gás por empresa (REN Gasodutos, Armazenagem, Atlântico e Portgás), 2023 a 2025, tCO2eq',
    ssf6 as REN_V_SUS_SF6 primary key (ANO) comment = 'SF6: emissões (tCO2eq), massa instalada (toneladas) e taxa de fuga (%), 2023 a 2025',
    sene as REN_V_SUS_ENERGIA primary key (ANO) comment = 'Consumo de energia da REN, MWh: total e perdas na rede elétrica (2023 a 2025), consumo sem as perdas e sem a produção renovável (2021 a 2025) e percentagem renovável',
    sagu as REN_V_SUS_AGUA primary key (ANO) comment = 'Água consumida, m3, de 2022 (ano base da meta) a 2025',
    stax as REN_V_SUS_TAXONOMIA primary key (PERIODO, KPI) comment = 'Percentagem do volume de negócios, do CAPEX e do OPEX alinhada com a Taxonomia europeia em 2024, 2025, 9M2025 e 9M2026',
    snot as REN_V_SUS_NOTACOES primary key (ENTIDADE) comment = 'Notações e distinções ESG de 2025: S&P Global CSA, CDP, MSCI, ISS e OGMP 2.0',
    pser as REN_V_PES_SERIES primary key (INDICADOR, ANO) comment = 'Colaboradores do Grupo REN no fim de cada ano, 2023 a 2025: total, homens, mulheres, idade e antiguidade médias, rotatividade, saídas voluntárias, contratações, absentismo, áreas STEM e formação (horas, média por colaborador, participações)',
    pfar as REN_V_PES_FORMACAO_AREAS primary key (AREA, ANO) comment = 'Horas de formação e percentagem de participações por área, 2023 a 2025; em 2025 as quatro áreas somam 56 340 h e o total por género é 53 340 h',
    pseg as REN_V_PES_SEGURANCA primary key (GRUPO, ANO) comment = 'Índices de frequência e de gravidade por milhão de horas trabalhadas, 2023 a 2025, como a REN os publica: colaboradores da REN, prestadores de serviços e global (2024 corrigido pela REN)',
    pacd as REN_V_PES_ACIDENTES primary key (GRUPO) comment = 'Acidentes de trabalho de 2025: pessoas, horas trabalhadas, acidentes mortais e com baixa e dias perdidos dos colaboradores da REN e dos prestadores de serviços',
    trec as REN_V_TEL_RECEITAS primary key (MERCADO) comment = 'Receitas de 2025 da REN Telecom (RENTELECOM) por mercado, %: operadores de telecomunicações e mercado empresarial',
    tvar as REN_V_TEL_VARIACOES primary key (SERVICO) comment = 'Variação das receitas da REN Telecom de 2024 para 2025, %, no volume de negócios e em cada serviço (sem valores em euros)',
    cano as REN_V_COM_ANOS primary key (ANO) comment = 'Compras do Grupo REN de 2023 a 2025: volume global e da Direção de Compras (M€), processos adjudicados, qualificações e fornecedores qualificados',
    cniv as REN_V_COM_NIVEIS primary key (NIVEL) comment = 'Fornecedores qualificados por nível (1 a 3), % e perfil, segundo o Relatório Integrado 2025, que não diz a que data se referem',
    ccon as REN_V_COM_CONTRATOS primary key (ID) comment = 'Contratos publicados no portal BASE pelas empresas do Grupo REN, celebrados desde 2024: preço contratual inicial em euros, prazo de execução em dias e o fim calculado por nós (data de celebração mais o prazo)',
    rprov as REN_V_REG_PROVEITOS primary key (SETOR, ATIVIDADE) comment = 'Proveitos permitidos pela ERSE a cada atividade regulada da REN, mil euros: eletricidade em 2025 e 2026, com ajustamentos de anos anteriores; gás nos anos gás 2025-2026 e 2026-2027',
    rtar as REN_V_REG_TARIFAS primary key (SETOR, TARIFA, TIPO) comment = 'Variação das tarifas fixadas pela ERSE, %: tarifas das infraestruturas da REN e tarifas de acesso por nível de tensão ou de pressão',
    robr as REN_V_REG_OBRIGACOES primary key (ID) comment = 'Principais obrigações recorrentes de envio de informação das empresas reguladas do Grupo REN à ERSE e à DGEG: prazo como o texto legal o escreve, base legal, próximo prazo calculado por nós e a evidência pública (entrega datada, referência pública ou nenhuma)',
    gflu as REN_V_GO_FLUXOS primary key (FLUXO, ANO) comment = 'Garantias de origem (GO, 1 GO = 1 MWh) por fluxo e ano, da estatística mensal da EEGO: emissão (pela data da emissão e, à parte, pelo mês de produção: nunca as somes), importação, exportação, transferências (DGEG, CUR, outras contas), cancelamentos (CUR, outros titulares) e expiradas; ATE_MES diz até que mês vai cada ano (12 nos anos completos)',
    gtec as REN_V_GO_TECNOLOGIAS primary key (TECNOLOGIA, ANO) comment = 'Garantias de origem emitidas por tecnologia e ano (GO), da estatística mensal da EEGO; ATE_MES diz até que mês vai cada ano (12 nos anos completos)'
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
    projecao.projecao_f as PROJECAO_GWH,
    bdia.bd_energia_f as ENERGIA_GWH, bdia.bd_ponta_f as PONTA_MW, bdia.bd_eq_f as DIA_EQUIVALENTE_ANO_ANTERIOR_GWH, bdia.bd_mtd_f as ACUMULADO_MES_GWH, bdia.bd_mtd1_f as ACUMULADO_MES_ANO_ANTERIOR_GWH,
    bmes.bm_energia_f as ENERGIA_GWH, bmes.bm_ponta_f as PONTA_MW, bmes.bm_ytd_f as ACUMULADO_ANO_GWH, bmes.bm_prev_f as MES_ANO_ANTERIOR_GWH, bmes.bm_ytd1_f as ACUMULADO_ANO_ANTERIOR_GWH,
    pontas.pk_real_f as PONTA_CONSUMO_MW, pontas.pk_prev_f as PONTA_PREVISTA_MW, pontas.pk_min_f as PONTA_PREVISTA_MIN_MW, pontas.pk_max_f as PONTA_PREVISTA_MAX_MW,
    recordes.rc_mw_f as PONTA_HISTORICA_MW,
    utilizacao.ut_mw_f as POTENCIA_MW, utilizacao.ut_gwh_f as PRODUCAO_GWH, utilizacao.ut_pct_f as UTILIZACAO_PCT,
    precosm.pm_medio_f as PRECO_MEDIO_PT, precosm.pm_pond_f as PRECO_PONDERADO_CONSUMO, precosm.pm_nulo_f as HORAS_PRECO_NULO_OU_NEGATIVO, precosm.pm_neg_f as HORAS_PRECO_NEGATIVO,
    precosm.pm_200_f as HORAS_PRECO_200_OU_MAIS, precosm.pm_sep_f as SEPARACAO_MERCADO_PCT, precosm.pm_es_f as PRECO_MEDIO_ES, precosm.pm_cimp_f as CAPACIDADE_IMPORTACAO_MW, precosm.pm_cexp_f as CAPACIDADE_EXPORTACAO_MW,
    perfilp.pp_preco_f as PRECO_MEDIO_PT, perfilp.pp_nulo_f as PCT_PRECO_NULO_OU_NEGATIVO,
    trocas.tr_imp_f as IMPORTACAO_FISICA_GWH, trocas.tr_exp_f as EXPORTACAO_FISICA_GWH, trocas.tr_pimp_f as PONTA_IMPORTACAO_MW, trocas.tr_pexp_f as PONTA_EXPORTACAO_MW,
    perfilt.pt_imp_f as IMPORTACAO_MEDIA_MW, perfilt.pt_exp_f as EXPORTACAO_MEDIA_MW, perfilt.pt_pct_f as PCT_TEMPO_EXPORTADOR,
    interlig.il_kv_f as KV,
    rnt.rn_km_f as KM_TOTAL, rnt.rn_400_f as KM_400, rnt.rn_220_f as KM_220, rnt.rn_150_f as KM_150, rnt.rn_mva_f as POTENCIA_TRANSFORMACAO_MVA, rnt.rn_sub_f as SUBESTACOES, rnt.rn_pos_f as POSTOS,
    subest.se_mva_f as POTENCIA_MVA, subest.se_paineis_f as PAINEIS,
    linhas.ln_km_f as KM, linhas.ln_inv_f as MVA_INVERNO, linhas.ln_ver_f as MVA_VERAO,
    qualidade.qs_enf_f as ENF_MWH, qualidade.qs_tie_f as TIE_MIN, qualidade.qs_saifi_f as SAIFI, qualidade.qs_saidi_f as SAIDI_MIN, qualidade.qs_tcd_f as DISPONIBILIDADE_COMBINADA_PCT,
    qualidade.qs_tiep_f as TIE_CAUSAS_PROPRIAS_MIN, qualidade.qs_tiee_f as TIE_EVENTOS_EXCECIONAIS_MIN,
    incidentes.in_total_f as INCIDENTES, incidentes.in_mat_f as INCIDENTES_ORIGEM_MAT, incidentes.in_def_f as DEFEITOS_100KM,
    rececao.rr_mva_f as CAPACIDADE_COMPROMETIDA_MVA, rececao.rr_upp_f as CAPACIDADE_UPP_UPAC_MVA,
    servicos.sv_subir_f as ENERGIA_SUBIR_GWH, servicos.sv_descer_f as ENERGIA_DESCER_GWH, servicos.sv_psubir_f as PRECO_MEDIO_SUBIR, servicos.sv_pdescer_f as PRECO_MEDIO_DESCER,
    qualidade.qs_tiet_f as TIE_TOTAL_ERSE_MIN, qualidade.qs_enfp_f as ENF_CAUSAS_PROPRIAS_MWH, qualidade.qs_enft_f as ENF_TOTAL_ERSE_MWH,
    armaz.ar_consumo_f as CONSUMO_MW, armaz.ar_hidrica_f as HIDRICA_MW, armaz.ar_bombagem_f as CONSUMO_BOMBAGEM_MW, armaz.ar_solar_f as SOLAR_MW,
    armaz.ar_eolica_f as EOLICA_MW, armaz.ar_binj_f as INJECAO_BATERIAS_MW, armaz.ar_bcarga_f as CARGA_BATERIAS_MW,
    primavera.pv_consumo_f as CONSUMO_MW, primavera.pv_solar_f as SOLAR_MW,
    sensib.sb_hdd_f as GWH_POR_GRAU_DIA_AQUECIMENTO, sensib.sb_cdd_f as GWH_POR_GRAU_DIA_ARREFECIMENTO, sensib.sb_r2_f as R2,
    publicados.pb_valor_f as VALOR,
    atribuivel.at_mva_f as MVA,
    gbal.gb_ent_f as ENTRADAS_GWH, gbal.gb_sines_f as ENTRADA_SINES_GWH, gbal.gb_esp_in_f as ENTRADA_ESPANHA_GWH, gbal.gb_car_in_f as ENTRADA_CARRICO_GWH,
    gbal.gb_sai_f as SAIDAS_GWH, gbal.gb_grms_f as SAIDA_GRMS_GWH, gbal.gb_esp_out_f as SAIDA_ESPANHA_GWH, gbal.gb_car_out_f as SAIDA_CARRICO_GWH,
    gbal.gb_exist_f as EXISTENCIAS_REDE_GWH, gbal.gb_ponta_f as HORA_MAIOR_CONSUMO_MW,
    ghoras.gh_total_f as CONSUMO_MW, ghoras.gh_el_f as ELETRICO_MW, ghoras.gh_di_f as DISTRIBUICAO_MW, ghoras.gh_ap_f as CLIENTES_AP_MW,
    gbm.gm2_consumo_f as CONSUMO_GWH, gbm.gm2_el_f as ELETRICO_GWH, gbm.gm2_conv_f as CONVENCIONAL_GWH, gbm.gm2_sines_f as ENTRADA_SINES_GWH,
    gbm.gm2_esp_in_f as ENTRADA_ESPANHA_GWH, gbm.gm2_esp_out_f as SAIDA_ESPANHA_GWH, gbm.gm2_grms_f as SAIDA_GRMS_GWH, gbm.gm2_ponta_f as PONTA_MW,
    gorigem.go_pct_f as PCT, gorigem.go_gwh_f as GWH,
    ganual.ga_consumo_f as CONSUMO_GWH, ganual.ga_el_f as ELETRICO_GWH, ganual.ga_conv_f as CONVENCIONAL_GWH, ganual.ga_meses_f as MESES,
    gtemp.gt_hdd_f as GWH_POR_GRAU_DIA_AQUECIMENTO,
    gmercado.gx_pt_f as PRECO_GAS_PT, gmercado.gx_es_f as PRECO_GAS_ES, gmercado.gx_el_f as PRECO_ELETRICIDADE_PT, gmercado.gx_vol_f as NEGOCIADO_PT_MWH,
    gmercado.gx_cimp_f as CAP_IMPORTACAO_GWH, gmercado.gx_cexp_f as CAP_EXPORTACAO_GWH,
    gnlm.gn_navios_f as NAVIOS_DESCARREGADOS, gnlm.gn_desc_f as DESCARGA_GWH, gnlm.gn_emi_f as EMISSAO_PARA_A_REDE_GWH, gnlm.gn_cist_f as CISTERNAS,
    gnlm.gn_cistg_f as CISTERNAS_GWH, gnlm.gn_exist_f as EXISTENCIAS_FIM_MES_GWH, gnlm.gn_pct_f as EXISTENCIAS_FIM_MES_PCT,
    gnlm.gn_navios_ano_f as NAVIOS_ACUMULADO_ANO, gnlm.gn_desc_ano_f as DESCARGA_ACUMULADA_ANO_GWH, gnlm.gn_emi_ano_f as EMISSAO_ACUMULADA_ANO_GWH,
    gnlm.gn_cist_ano_f as CISTERNAS_ACUMULADO_ANO, gnlm.gn_cistg_ano_f as CISTERNAS_ACUMULADO_ANO_GWH,
    gnlo.go2_gwh_f as GWH,
    armm.am_inj_f as INJECAO_GWH, armm.am_ext_f as EXTRACAO_GWH, armm.am_exist_f as EXISTENCIAS_FIM_MES_GWH, armm.am_pct_f as EXISTENCIAS_FIM_MES_PCT_CAPACIDADE_COMERCIAL,
    armm.am_inj_ano_f as INJECAO_ACUMULADA_ANO_GWH, armm.am_ext_ano_f as EXTRACAO_ACUMULADA_ANO_GWH,
    armd.ad_inj_f as INJECAO_GWH, armd.ad_ext_f as EXTRACAO_GWH, armd.ad_exist_f as EXISTENCIAS_GWH, armd.ad_pct_f as EXISTENCIAS_PCT_CAPACIDADE_COMERCIAL,
    infra.if_km_f as KM_GASODUTO, infra.if_tanques_f as TANQUES_GNL, infra.if_gnlm3_f as CAPACIDADE_TANQUES_M3, infra.if_navio_f as MAIOR_NAVIO_M3,
    infra.if_cav_f as CAVIDADES, infra.if_armm3_f as CAPACIDADE_ARMAZENAMENTO_MM3,
    cavid.cv_gwh_f as CAPACIDADE_GWH,
    dconc.dc_pontos_f as PONTOS_DE_ABASTECIMENTO, dconc.dc_mwh_f as ENERGIA_VEICULADA_MWH, dconc.dc_km_f as KM_REDE_SECUNDARIA_BP, dconc.dc_inv_f as INVESTIMENTO_KEUR,
    dop.do_pontos_f as PONTOS_DE_ENTREGA_2025, dop.do_pontos24_f as PONTOS_DE_ENTREGA_2024, dop.do_km_f as KM_REDE_2025, dop.do_km24_f as KM_REDE_2024,
    dind.di_valor_f as VALOR, dcont.dt_valor_f as VALOR, drank.dr_pct_f as PCT, drank.dr_padrao_f as PADRAO,
    icapex.ic_capex_f as CAPEX_MEUR, icapex.ic_transf_f as TRANSFERENCIAS_MEUR, icapex.ic_ord_f as ORD,
    ipdirt.ip_min_f as INVESTIMENTO_MIN_MEUR, ipdirt.ip_max_f as INVESTIMENTO_MAX_MEUR,
    iaia.ia_dias_f as DIAS_FIM_CONSULTA_DECISAO, iaia.ia_kv_f as KV,
    gpcs.gp_sines_f as PCS_SINES_KWH_M3, gpcs.gp_vip_f as PCS_VIP_IBERICO_KWH_M3, gpcs.gp_car_f as PCS_CARRICO_KWH_M3,
    gqual.gq_pcsmin_f as PCS_MIN, gqual.gq_pcsmed_f as PCS_MEDIANA, gqual.gq_pcsmax_f as PCS_MAX, gqual.gq_wmin_f as WOBBE_MIN, gqual.gq_wmax_f as WOBBE_MAX,
    grenc.gr_inj_f as INJECAO_PROJETADA_MWH, grenc.gr_cons_f as CONSUMO_MWH, grenc.gr_pct_f as SUBSTITUICAO_PCT,
    atrf.at_mva_f as MVA, atrf.at_idade_f as IDADE_NO_FIM_DE_2025_ANOS,
    afiab.af_v25_f as VALOR_2025, afiab.af_v24_f as VALOR_2024, afiab.af_var_f as VARIACAO_PCT,
    aind.ai_circ_f as CIRCUITOS, aind.ai_hc_f as HORAS_CIRCUITOS, aind.ai_tdcl_f as TDCL_PCT, aind.ai_trf_f as TRANSFORMADORES, aind.ai_ht_f as HORAS_TRANSFORMADORES, aind.ai_tdtp_f as TDTP_PCT,
    aprog.ap_k_f as KEUR_ANO, aint.an_capex_f as CAPEX_MEUR, aesp.ae_pct_f as PCT,
    tkm.tk_km_f as KM, tarea.ta_lin_f as KM_LINHAS, tarea.ta_gas_f as KM_GASODUTOS,
    tard.td_ha_f as HA_ARDIDOS, tard.td_n_f as AREAS_ARDIDAS, tard.td_lin_f as KM_LINHAS, tard.td_gas_f as KM_GASODUTOS,
    tfx.tf_km_f as KM, tfx.tf_larg_f as LARGURA_MINIMA_M, tfx.tf_ha_f as HA_MINIMO,
    tclima.tc_d100_f as DIAS_RAJADA_100, tclima.tc_rmax_f as RAJADA_MAX_KMH, tclima.tc_d40_f as DIAS_40C, tclima.tc_tmax_f as TMAX_MAX,
    tkri.tr_r27_f as RAJADA_27_JAN_KMH, tkri.tr_r28_f as RAJADA_28_JAN_KMH,
    tceg.tg_ninhos_f as NINHOS, tceg.tg_taxa_f as TAXA_ACIDENTES_PCT, tceg.tg_plat_f as PLATAFORMAS, tceg.tg_diss_f as DISSUASORES, tceg.tg_transf_f as NINHOS_TRANSFERIDOS,
    fper.fp_ebitda_f as EBITDA_MEUR, fper.fp_rl_f as RESULTADO_LIQUIDO_MEUR, fper.fp_rlr_f as RESULTADO_RECORRENTE_MEUR, fper.fp_rf_f as RESULTADO_FINANCEIRO_MEUR,
    fper.fp_rab_f as RAB_MEDIO_MEUR, fper.fp_div_f as DIVIDA_LIQUIDA_MEUR, fper.fp_custo_f as CUSTO_DIVIDA_PCT,
    fneg.fn_e25_f as EBITDA_9M25_MEUR, fneg.fn_e26_f as EBITDA_9M26_MEUR, fneg.fn_r25_f as RAB_MEDIO_9M25_MEUR, fneg.fn_r26_f as RAB_MEDIO_9M26_MEUR,
    fneg.fn_ror25_f as RETORNO_BASE_9M25_PCT, fneg.fn_ror26_f as RETORNO_BASE_9M26_PCT,
    fdom.fd_v25_f as VALOR_2025_MEUR, fdom.fd_v24_f as VALOR_2024_MEUR, fdom.fd_nivel_f as NIVEL,
    fpon.fo_meur_f as MEUR, fpon.fo_ord_f as ORD,
    fmat.fm_div_f as DIVIDA_BRUTA_AJUSTADA_MEUR, fmat.fm_liq_f as LIQUIDEZ_DISPONIVEL_MEUR,
    fcus.fc_pct_f as CUSTO_MEDIO_PCT,
    iaq.ia_meur_f as VALOR_MEUR,
    iebt.ie_v25_f as VALOR_2025_MEUR, iebt.ie_v24_f as VALOR_2024_MEUR,
    ichl.ic_v25_f as VALOR_9M25_MEUR, ichl.ic_v26_f as VALOR_9M26_MEUR,
    iacc.ix_pct_f as PCT,
    iser.is_valor_f as VALOR,
    semi.se_a1_f as AMBITO1_TCO2EQ, semi.se_a2_f as AMBITO2_TCO2EQ, semi.se_a2s_f as AMBITO2_SEM_GARANTIAS_TCO2EQ, semi.se_go_f as GARANTIAS_ORIGEM_TCO2EQ,
    semi.se_a12_f as AMBITOS12_TCO2EQ, semi.se_a3_f as AMBITO3_TCO2EQ, semi.se_tot_f as TOTAL_TCO2EQ,
    smet.sm_red_f as REDUCAO_PCT, smet.sm_base_f as BASE_TCO2EQ, smet.sm_meta_f as META_TCO2EQ, smet.sm_v25_f as VALOR_2025_TCO2EQ, smet.sm_status_f as STATUS_PCT,
    sch4.sc_t_f as TCO2EQ,
    ssf6.sf_t_f as TCO2EQ, ssf6.sf_massa_f as MASSA_TON, ssf6.sf_fuga_f as TAXA_FUGA_PCT,
    sene.sn_tot_f as TOTAL_MWH, sene.sn_perdas_f as PERDAS_MWH, sene.sn_sem_f as SEM_PERDAS_MWH, sene.sn_ren_f as RENOVAVEL_PCT,
    sagu.sa_m3_f as CONSUMO_M3,
    stax.st_pct_f as ALINHADO_PCT,
    pser.ps_valor_f as VALOR,
    pfar.pf_horas_f as HORAS, pfar.pf_pct_f as PCT_PARTICIPANTES,
    pseg.pg_if_f as INDICE_FREQUENCIA, pseg.pg_ig_f as INDICE_GRAVIDADE,
    pacd.pa_h_f as HOMENS, pacd.pa_m_f as MULHERES, pacd.pa_hh_f as HORAS_HOMENS, pacd.pa_hm_f as HORAS_MULHERES, pacd.pa_mort_f as MORTAIS,
    pacd.pa_nm_f as NAO_MORTAIS, pacd.pa_dias_f as DIAS_PERDIDOS,
    trec.tl_pct_f as PCT, tvar.tv_var_f as VAR_PCT,
    cano.ca_vol_f as VOLUME_MEUR, cano.ca_vdc_f as VOLUME_DIRECAO_COMPRAS_MEUR, cano.ca_proc_f as PROCESSOS, cano.ca_pdc_f as PROCESSOS_DIRECAO_COMPRAS,
    cano.ca_qual_f as QUALIFICACOES, cano.ca_qdos_f as FORNECEDORES_QUALIFICADOS,
    cniv.cn_pct_f as PCT,
    ccon.cc_preco_f as PRECO_EUR, ccon.cc_prazo_f as PRAZO_DIAS,
    rprov.rp_ant_f as ANTERIOR_MIL_EUR, rprov.rp_atu_f as ATUAL_MIL_EUR,
    rtar.rt_var_f as VAR_PCT,
    robr.ro_mes_f as MES,
    gflu.gf_go_f as GO, gtec.gt_go_f as GO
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
    projecao.ano as ANO, projecao.var_projecao as PROJECAO_VAR_PCT comment = 'Variação projetada face a 2025, %', projecao.consumo_2025 as CONSUMO_2025_GWH,
    bdia.bd_dia as DIA comment = 'Dia do balanço', bdia.bd_linha as LINHA comment = 'Linha do balanço da REN, por exemplo Hídrica, Bombagem, Saldo importador, Consumo',
    bdia.bd_tipo as TIPO comment = 'Código da linha: PRODUCAO_TOTAL, HIDRICA, EOLICA, SOLAR, CONSUMO_BOMBAGEM, INJECAO_BATERIAS, SALDO_IMPORTADOR, CONSUMO, CORRIGIDO_TEMPERATURA...',
    bdia.bd_hora as HORA_PONTA comment = 'Hora da ponta (hh:mm)',
    bmes.bm_mes as MES comment = 'Primeiro dia do mês', bmes.bm_linha as LINHA comment = 'Linha do balanço da REN', bmes.bm_tipo as TIPO comment = 'Código da linha do balanço (inclui CARVAO até novembro de 2021)',
    bmes.bm_quando as DIA_HORA_PONTA comment = 'Dia e hora da ponta do mês',
    pontas.pk_dia as DIA comment = 'Dia (inclui os 14 dias previstos)', pontas.pk_hora as HORA_PONTA comment = 'Hora da ponta verificada',
    recordes.rc_linha as LINHA, recordes.rc_tipo as TIPO, recordes.rc_dia as DIA_PONTA, recordes.rc_hora as HORA_PONTA,
    utilizacao.ut_mes as MES comment = 'Primeiro dia do mês', utilizacao.ut_tec as TECNOLOGIA comment = 'HIDRICA, EOLICA, SOLAR, BIOMASSA, GAS_NATURAL ou CARVAO',
    precosm.pm_mes as MES comment = 'Primeiro dia do mês',
    perfilp.pp_ano as ANO, perfilp.pp_hora as HORA comment = 'Hora do dia, 0 a 23, hora de Lisboa',
    trocas.tr_dia as DIA,
    perfilt.pt_ano as ANO, perfilt.pt_hora as HORA comment = 'Hora do dia, 0 a 23, hora de Lisboa',
    interlig.il_linha as LINHA, interlig.il_zona as ZONA, interlig.il_servico as EM_SERVICO comment = 'Data de entrada em serviço, ou 2025 para as linhas já em serviço no fim de 2025',
    interlig.il_tensao as KV comment = 'Tensão da linha: 400 ou 220 kV (agrupe por esta coluna para contar as linhas por tensão)',
    rnt.rn_ano as ANO,
    subest.se_nome as NOME, subest.se_sigla as SIGLA, subest.se_ano as ANO_ENTRADA, subest.se_concelho as CONCELHO, subest.se_tensoes as TENSOES, subest.se_tipo as TIPO comment = 'Subestação ou Posto de corte',
    linhas.ln_linha as LINHA, linhas.ln_ini as INICIAL, linhas.ln_fim as FINAL, linhas.ln_kv as KV comment = '400, 220 ou 150 kV', linhas.ln_condutor as CONDUTOR,
    qualidade.qs_ano as ANO,
    incidentes.in_ano as ANO,
    apagao.ap_momento as MOMENTO comment = 'Data e hora de Lisboa', apagao.ap_fonte as FONTE comment = 'REN, ERSE ou ENTSO-E', apagao.ap_evento as EVENTO,
    rececao.rr_inst as INSTALACAO comment = 'Subestação ou posto da RNT',
    servicos.sv_produto as PRODUTO comment = 'mFRR, TERRE ou Reserva de regulação e mFRR', servicos.sv_ano as ANO,
    mensal.var_acumulada_corrigida as CONSUMO_VAR_ACUMULADA_CORRIGIDA_PCT comment = 'Variação do consumo acumulado desde janeiro, corrigida de temperatura e dias úteis, %, publicada pela REN',
    mensal.var_12m as CONSUMO_VAR_12M_PCT comment = 'Variação do consumo dos últimos 12 meses face aos 12 anteriores, %, publicada pela REN',
    mensal.var_12m_corrigida as CONSUMO_VAR_12M_CORRIGIDA_PCT comment = 'Variação dos últimos 12 meses corrigida de temperatura e dias úteis, %, publicada pela REN',
    armaz.ar_dia as DIA comment = 'Dia', armaz.ar_qh as QUARTO_HORA comment = 'Início do quarto de hora, hh:mm, hora de Lisboa',
    primavera.pv_ano as ANO, primavera.pv_hora as HORA comment = 'Hora do dia, 0 a 23, hora de Lisboa', primavera.pv_dias as DIAS comment = 'Dias úteis de abril e maio na média',
    sensib.sb_ano as ANO, sensib.sb_dias as DIAS_UTEIS,
    publicados.pb_tema as TEMA comment = 'Interligações, Serviços de sistema, Apagão de 28 de abril de 2025, Gás, Ativos e território ou Negócios e empresa', publicados.pb_nome as NOME comment = 'O valor publicado, com o ano',
    publicados.pb_unidade as UNIDADE, publicados.pb_fonte as FONTE comment = 'Endereço do documento',
    publicados.pb_citacao as CITACAO comment = 'A frase do documento de onde vem o valor (tema Gás); quando o VALOR é nulo, a informação está nesta frase',
    atribuivel.at_ordem as ORDEM, atribuivel.at_origem as ORIGEM comment = 'De onde vem a capacidade', atribuivel.at_horizonte as HORIZONTE comment = 'Quando fica disponível',
    plataformas.pl_nome as PLATAFORMA, plataformas.pl_produto as PRODUTO, plataformas.pl_ligada as LIGADA_EM, plataformas.pl_terminada as TERMINADA_EM, plataformas.pl_estado as ESTADO,
    gbal.gb_dia as DIA comment = 'Dia de gás (das 5h às 5h do dia seguinte)', gbal.gb_hora as HORA_MAIOR_CONSUMO comment = 'Início da hora de maior consumo (hh:mm)',
    ghoras.gh_dia as DIA comment = 'Dia de gás', ghoras.gh_hora as HORA comment = 'Início da hora, hh:mm, hora de Lisboa',
    gbm.gm2_mes as MES comment = 'Primeiro dia do mês', gbm.gm2_dia_ponta as DIA_PONTA comment = 'Dia da ponta horária do mês',
    gorigem.go_mes as MES comment = 'Primeiro dia do mês', gorigem.go_origem as ORIGEM comment = 'País de origem do GNL, ou Interligações Espanha (o saldo importador diário com Espanha)',
    ganual.ga_ano as ANO,
    gtemp.gt_ano as ANO,
    gmercado.gx_mes as MES comment = 'Primeiro dia do mês',
    gnlm.gn_mes as MES comment = 'Primeiro dia do mês',
    gnlo.go2_mes as MES comment = 'Primeiro dia do mês', gnlo.go2_origem as ORIGEM comment = 'País de origem do GNL descarregado',
    gnlt.gt2_ano as ANO, gnlt.gt2_ind as INDICADOR comment = 'Indicador da ERSE para o terminal de GNL', gnlt.gt2_tempo as TEMPO comment = 'Tempo médio, hh:mm:ss',
    armm.am_mes as MES comment = 'Primeiro dia do mês',
    armd.ad_dia as DIA comment = 'Dia de gás',
    infra.if_ano as ANO comment = 'Fim do ano',
    cavid.cv_nome as CAVIDADE comment = 'Cavidade do Carriço (TGC-1S, TGC-2, RENC-3 a RENC-6)',
    dconc.dc_concelho as CONCELHO, dconc.dc_distrito as DISTRITO, dconc.dc_ano as ANO,
    dop.do_operador as OPERADOR comment = 'Operador da rede de distribuição (REN Portgás e os outros dez)',
    dind.di_indicador as INDICADOR comment = 'Indicador da REN Portgás no Relatório Integrado', dind.di_ano as ANO, dind.di_unidade as UNIDADE,
    dcont.dt_operador as OPERADOR, dcont.dt_ano as ANO, dcont.dt_indicador as INDICADOR comment = 'INTERRUPCOES_POR_1000_CLIENTES, MINUTOS_POR_CLIENTE ou MINUTOS_POR_INTERRUPCAO',
    dcont.dt_tipo as TIPO comment = 'Tipo de interrupção: NAO_CONTROLAVEL_ACIDENTAL (danos de terceiros, casos fortuitos), NAO_CONTROLAVEL_PREVISTA, CONTROLAVEL_ACIDENTAL, CONTROLAVEL_PREVISTA_RENOVACAO ou CONTROLAVEL_PREVISTA_OUTRAS',
    gpcs.gp_dia as DIA comment = 'Dia de gás',
    drank.dr_operador as OPERADOR, drank.dr_indicador as INDICADOR comment = 'LEITURAS_64_DIAS ou EMERGENCIAS_60_MIN',
    drank.dr_cumpre as CUMPRE comment = 'Se o operador cumpre o padrão aplicável, segundo a ERSE',
    icapex.ic_periodo as PERIODO comment = 'Ano (2023, 2024, 2025) ou janeiro a setembro (9M2025, 9M2026)', icapex.ic_segmento as SEGMENTO comment = 'ELETRICIDADE, GAS_TRANSPORTE, GAS_DISTRIBUICAO, INTERNACIONAL (Transemel e Tensa) ou OUTROS',
    ipdirt.ip_codigo as CODIGO, ipdirt.ip_projeto as PROJETO comment = 'Projeto complementar da proposta de PDIRT', ipdirt.ip_indutor as INDUTOR comment = 'O que motiva o projeto, segundo a sua ficha',
    iaia.ia_n as N_AIA comment = 'Número do processo no SIAIA', iaia.ia_projeto as PROJETO comment = 'Projeto avaliado', iaia.ia_proponente as PROPONENTE, iaia.ia_concelhos as CONCELHOS,
    iaia.ia_tipo as TIPO comment = 'Linha, Eixo de linhas, Subestação, Posto de corte, Gasoduto ou Outro (lido do nome do projeto)',
    iaia.ia_decisao as DECISAO comment = 'Favorável condicionado, Desfavorável, Desconformidade do EIA, Encerrado, ou vazio se o SIAIA não regista decisão',
    iaia.ia_data as DATA_DECISAO, iaia.ia_ano as ANO_DECISAO, iaia.ia_inicio as INICIO_CONSULTA, iaia.ia_fim as FIM_CONSULTA,
    imarcos.im_dia as DIA comment = 'Data da etapa; se PRECISAO é mes, só o mês é publicado', imarcos.im_plano as PLANO comment = 'PDIRT (eletricidade) ou PDIRG (gás)', imarcos.im_marco as MARCO, imarcos.im_precisao as PRECISAO,
    gqual.gq_ponto as PONTO comment = 'Ponto monitorizado da rede de transporte',
    grenc.gr_concelho as CONCELHO,
    atrf.at_sigla as SIGLA, atrf.at_sub as SUBESTACAO comment = 'Subestação da RNT', atrf.at_unidade as UNIDADE comment = 'TRF (transformador) ou AT, ATD (autotransformador)',
    atrf.at_tipo as TIPO comment = 'T: uma única unidade; M: unidades monofásicas; D: fases dissociadas', atrf.at_tensoes as TENSOES_KV comment = 'Tensões primária e secundária, kV',
    atrf.at_fab as ANO_FABRICO, atrf.at_serv as ANO_SERVICO comment = 'Ano de entrada em serviço da unidade', atrf.at_dec as DECADA_FABRICO comment = 'Década de fabrico (1960, 1970, ... 2020)',
    afiab.af_eq as EQUIPAMENTO, afiab.af_ind as INDICADOR, afiab.af_un as UNIDADE comment = 'Unidade do indicador',
    aind.ai_tri as TRIMESTRE comment = 'Trimestre de 2025 (1 a 4)',
    aprog.ap_prog as PROGRAMA, aprog.ap_classe as CLASSE comment = 'Classe de equipamentos', aprog.ap_inst as INSTALACAO comment = 'RNTG (rede de transporte de gás), TGNL (terminal de Sines) ou AS (armazenamento do Carriço)',
    aprog.ap_crit as CRITERIO comment = 'Ciclo de substituição, ou substituição ou intervenção se o Indicador do Estado do Ativo (IE) for 5 ou menos', aprog.ap_estado as ESTADO comment = 'Programa novo ou Extensão programa',
    aint.an_q as QUADRO, aint.an_int as INTERVENCAO, aint.an_inst as INSTALACAO comment = 'RNTG, TGNL ou AS', aint.an_estado as ESTADO_DO_ATIVO,
    aesp.ae_ano as ANO, aesp.ae_esp as ESPECIE,
    tkm.tk_rede as REDE comment = 'linha ou gasoduto', tkm.tk_classe as CLASSE comment = 'ZEC, ZPE, Área protegida, Qualquer (cada troço uma vez) ou Total (rede mapeada)',
    tarea.ta_classe as CLASSE, tarea.ta_area as AREA comment = 'Nome da ZEC, ZPE ou área protegida (DGT)',
    tard.td_ano as ANO, tfx.tf_rede as REDE,
    tclima.tc_ano as ANO comment = 'Ano (2026 até novembro)', tclima.tc_dia as DIA_RAJADA_MAX, tclima.tc_sub as SUBESTACAO_RAJADA_MAX, tclima.tc_diat as DIA_TMAX, tclima.tc_subt as SUBESTACAO_TMAX,
    tkri.tr_sub as SUBESTACAO comment = 'Subestação ou posto de corte da RNT, com o nome do OpenStreetMap; um posto sem nome no OpenStreetMap leva o seu tipo e o número OSM, como Posto de transição (OSM 1495613543)',
    tceg.tg_ano as ANO,
    fper.fp_periodo as PERIODO comment = 'Ano (2023, 2024, 2025) ou 9M2025 e 9M2026 (janeiro a setembro)', fper.fp_tipo as TIPO,
    fneg.fn_negocio as NEGOCIO comment = 'Eletricidade, Transporte de gás ou Distribuição de gás',
    fdom.fd_rubrica as RUBRICA,
    fpon.fo_ponte as PONTE, fpon.fo_parcela as PARCELA, fpon.fo_tipo as TIPO,
    fmat.fm_ano as ANO comment = '2026 a 2030 ou Depois de 2030',
    fcus.fc_ano as ANO comment = '2016 a 2025, e 9M2026',
    fnot.fx_agencia as AGENCIA, fnot.fx_notacao as NOTACAO, fnot.fx_perspetiva as PERSPETIVA, fnot.fx_desde as DESDE,
    iaq.ia_dia as DIA, iaq.ia_empresa as EMPRESA, iaq.ia_ativo as ATIVO,
    iebt.ie_rubrica as RUBRICA,
    ichl.ic_empresa as EMPRESA comment = 'Transemel e Tensa, ou Electrogas (a 100%)', ichl.ic_indicador as INDICADOR,
    iacc.ix_empresa as EMPRESA comment = 'Electrogas ou HCB', iacc.ix_acionista as ACIONISTA,
    iser.is_empresa as EMPRESA, iser.is_indicador as INDICADOR, iser.is_ano as ANO, iser.is_unidade as UNIDADE,
    icon.io_nome as NOME, icon.io_tipo as TIPO,
    semi.se_ano as ANO,
    smet.sm_compromisso as COMPROMISSO comment = 'Âmbitos 1 e 2, SF6, Metano (CH4) ou Âmbito 3', smet.sm_ano_base as ANO_BASE, smet.sm_ano_meta as ANO_META,
    scmp.sp_compromisso as COMPROMISSO, scmp.sp_ano_base as ANO_BASE, scmp.sp_ano_meta as ANO_META,
    scmp.sp_2025 as EM_2025 comment = 'O valor de 2025, como publicado', scmp.sp_desempenho as DESEMPENHO comment = 'O desempenho face ao objetivo, como publicado',
    sch4.sc_empresa as EMPRESA, sch4.sc_ano as ANO,
    ssf6.sf_ano as ANO,
    sene.sn_ano as ANO,
    sagu.sa_ano as ANO,
    stax.st_periodo as PERIODO comment = '2024, 2025, 9M2025 ou 9M2026', stax.st_kpi as KPI comment = 'Volume de negócios, CAPEX ou OPEX',
    snot.so_entidade as ENTIDADE, snot.so_notacao as NOTACAO, snot.so_nota as NOTA,
    pser.ps_indicador as INDICADOR, pser.ps_ano as ANO, pser.ps_unidade as UNIDADE,
    pfar.pf_area as AREA, pfar.pf_ano as ANO,
    pseg.pg_grupo as GRUPO comment = 'Colaboradores REN, Prestadores de serviços ou Global REN', pseg.pg_ano as ANO,
    pacd.pa_grupo as GRUPO,
    trec.tl_mercado as MERCADO, tvar.tv_servico as SERVICO,
    cano.ca_ano as ANO,
    cniv.cn_nivel as NIVEL, cniv.cn_perfil as PERFIL,
    ccon.cc_empresa as EMPRESA comment = 'Empresa do Grupo REN que celebrou o contrato',
    ccon.cc_proc as PROCEDIMENTO, ccon.cc_tipo as TIPO_CONTRATO, ccon.cc_ano as ANO, ccon.cc_data as DATA_CELEBRACAO,
    ccon.cc_fim as FIM_CALCULADO comment = 'Fim do contrato calculado por nós: data de celebração mais o prazo de execução',
    rprov.rp_setor as SETOR comment = 'Eletricidade ou Gás', rprov.rp_atividade as ATIVIDADE, rprov.rp_empresa as EMPRESA,
    rprov.rp_pant as PERIODO_ANTERIOR, rprov.rp_patu as PERIODO_ATUAL,
    rtar.rt_setor as SETOR, rtar.rt_tipo as TIPO comment = 'Infraestrutura (tarifas da REN) ou Acesso (tarifas de acesso às redes)', rtar.rt_tarifa as TARIFA, rtar.rt_periodo as PERIODO,
    gflu.gf_fluxo as FLUXO, gflu.gf_ano as ANO, gflu.gf_ate as ATE_MES comment = 'Último mês incluído no ano (12 nos anos completos)',
    gtec.gt_tecnologia as TECNOLOGIA, gtec.gt_ano as ANO, gtec.gt_ate as ATE_MES,
    robr.ro_obrigacao as OBRIGACAO, robr.ro_empresas as EMPRESAS comment = 'Empresas do Grupo REN obrigadas', robr.ro_dest as DESTINATARIO, robr.ro_prazo as PRAZO_TEXTO,
    robr.ro_dia as DIA, robr.ro_period as PERIODICIDADE, robr.ro_base as BASE_LEGAL,
    robr.ro_evid as EVID_TIPO comment = 'entrega (envio ou proposta com data publicada), referencia (a ERSE diz que usou a informação, ou a REN publicou-a) ou vazio (sem evidência pública)',
    robr.ro_evid_texto as EVID_TEXTO, robr.ro_evid_data as EVID_DATA, robr.ro_proximo as PROXIMO_PRAZO comment = 'Próximo prazo a partir de hoje, cálculo nosso'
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
    gas.gnl_pct as avg(gas.gnl_pct_f) comment = 'Existências de GNL em Sines em %, como a REN as publica no Data Hub, sobre uma referência que a REN não indica (use com um único dia)',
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
    projecao.projecao as sum(projecao.projecao_f) comment = 'Consumo projetado para 2026, GWh',
    bdia.bd_energia as sum(bdia.bd_energia_f) comment = 'Energia da linha do balanço diário, GWh (filtre um dia e uma linha)',
    bdia.bd_ponta as max(bdia.bd_ponta_f) comment = 'Ponta da linha do balanço diário, MW',
    bdia.bd_acumulado as max(bdia.bd_mtd_f) comment = 'Acumulado do mês até ao dia, GWh',
    bdia.bd_acumulado_ant as max(bdia.bd_mtd1_f) comment = 'Acumulado do mesmo período do ano anterior, GWh',
    bdia.bd_eq as sum(bdia.bd_eq_f) comment = 'Energia no dia equivalente do ano anterior (mesmo dia da semana), GWh',
    bmes.bm_energia as sum(bmes.bm_energia_f) comment = 'Energia da linha do balanço mensal, GWh',
    bmes.bm_ponta as max(bmes.bm_ponta_f) comment = 'Ponta do mês da linha do balanço, MW (desde 2023)',
    bmes.bm_ytd as max(bmes.bm_ytd_f) comment = 'Acumulado do ano até ao mês, GWh',
    bmes.bm_ytd1 as max(bmes.bm_ytd1_f) comment = 'Acumulado do mesmo período do ano anterior, GWh',
    bmes.bm_prev as sum(bmes.bm_prev_f) comment = 'Energia do mesmo mês do ano anterior, GWh',
    pontas.pk_real as max(pontas.pk_real_f) comment = 'Maior ponta diária de consumo verificada no período, MW',
    pontas.pk_media as avg(pontas.pk_real_f) comment = 'Ponta diária média no período, MW',
    pontas.pk_prevista as max(pontas.pk_prev_f) comment = 'Maior ponta diária prevista no período, MW',
    recordes.rc_mw as max(recordes.rc_mw_f) comment = 'Ponta histórica, MW',
    utilizacao.ut_pct as avg(utilizacao.ut_pct_f) comment = 'Utilização da potência instalada, % (filtre um mês e uma tecnologia)',
    utilizacao.ut_mw as sum(utilizacao.ut_mw_f) comment = 'Potência instalada, MW (filtre um mês)',
    precosm.pm_medio as avg(precosm.pm_medio_f) comment = 'Preço médio mensal em Portugal, €/MWh (filtre um mês)',
    precosm.pm_pond as avg(precosm.pm_pond_f) comment = 'Preço médio ponderado pelo consumo, €/MWh',
    precosm.pm_nulo as sum(precosm.pm_nulo_f) comment = 'Horas com preço nulo ou negativo no período',
    precosm.pm_neg as sum(precosm.pm_neg_f) comment = 'Horas com preço negativo no período',
    precosm.pm_200 as sum(precosm.pm_200_f) comment = 'Horas com preço de 200 €/MWh ou mais no período',
    precosm.pm_cimp as avg(precosm.pm_cimp_f) comment = 'Capacidade comercial média de importação, MW',
    precosm.pm_cexp as avg(precosm.pm_cexp_f) comment = 'Capacidade comercial média de exportação, MW',
    perfilp.pp_preco as avg(perfilp.pp_preco_f) comment = 'Preço médio a essa hora do dia, €/MWh',
    trocas.tr_imp as sum(trocas.tr_imp_f) comment = 'Importação física, GWh', trocas.tr_exp as sum(trocas.tr_exp_f) comment = 'Exportação física, GWh',
    trocas.tr_pimp as max(trocas.tr_pimp_f) comment = 'Ponta de importação, MW',
    perfilt.pt_imp as avg(perfilt.pt_imp_f) comment = 'Importação média a essa hora, MW', perfilt.pt_exp as avg(perfilt.pt_exp_f) comment = 'Exportação média a essa hora, MW',
    interlig.il_n as count(interlig.il_kv_f) comment = 'Número de linhas de interligação',
    rnt.rn_km as sum(rnt.rn_km_f) comment = 'Circuitos de linha, km (filtre um ano)', rnt.rn_mva as sum(rnt.rn_mva_f) comment = 'Potência de transformação, MVA (filtre um ano)',
    rnt.rn_sub as sum(rnt.rn_sub_f) comment = 'Subestações (filtre um ano)',
    subest.se_n as count(subest.se_mva_f) comment = 'Número de instalações', subest.se_mva as sum(subest.se_mva_f) comment = 'Potência de transformação, MVA',
    linhas.ln_km as sum(linhas.ln_km_f) comment = 'Comprimento de circuitos de linha, km', linhas.ln_n as count(linhas.ln_km_f) comment = 'Número de circuitos de linha',
    qualidade.qs_tie as sum(qualidade.qs_tie_f) comment = 'Tempo de interrupção equivalente, minutos (filtre um ano)',
    qualidade.qs_tiep as sum(qualidade.qs_tiep_f) comment = 'TIE por causas próprias da REN, minutos',
    qualidade.qs_enf as sum(qualidade.qs_enf_f) comment = 'Energia não fornecida, MWh',
    qualidade.qs_tcd as avg(qualidade.qs_tcd_f) comment = 'Taxa combinada de disponibilidade, % (referência 97,5%)',
    incidentes.in_total as sum(incidentes.in_total_f) comment = 'Incidentes com impacto na RNT', incidentes.in_def as avg(incidentes.in_def_f) comment = 'Defeitos por 100 km de linha aérea',
    rececao.rr_mva as sum(rececao.rr_mva_f) comment = 'Capacidade atribuída por ligar a centros produtores (não UPP/UPAC), MVA',
    rececao.rr_total as sum(rececao.rr_mva_f + rececao.rr_upp_f) comment = 'Capacidade atribuída por ligar, total das duas colunas (centros produtores e UPP/UPAC), MVA; use para ordenar as instalações',
    servicos.sv_subir as sum(servicos.sv_subir_f) comment = 'Energia de regulação a subir, GWh', servicos.sv_descer as sum(servicos.sv_descer_f) comment = 'Energia de regulação a descer, GWh',
    armaz.ar_bombagem_max as max(armaz.ar_bombagem_f) comment = 'Maior consumo em bombagem num quarto de hora, MW',
    armaz.ar_bombagem_gwh as sum(armaz.ar_bombagem_f) / 4000 comment = 'Energia consumida em bombagem, GWh (soma dos quartos de hora)',
    armaz.ar_consumo_medio as avg(armaz.ar_consumo_f) comment = 'Consumo médio, MW',
    primavera.pv_consumo as avg(primavera.pv_consumo_f) comment = 'Consumo médio a essa hora, MW (filtre um ano e uma hora)',
    sensib.sb_hdd as avg(sensib.sb_hdd_f) comment = 'GWh a mais num dia útil por cada grau-dia de aquecimento (filtre um ano)',
    publicados.pb_valor as max(publicados.pb_valor_f) comment = 'Valor publicado (filtre um NOME)',
    atribuivel.at_mva as sum(atribuivel.at_mva_f) comment = 'Capacidade ainda atribuível, MVA',
    gbal.gb_entradas as sum(gbal.gb_ent_f) comment = 'Gás que entrou na rede de transporte, GWh',
    gbal.gb_sines as sum(gbal.gb_sines_f) comment = 'Entradas pelo terminal de GNL de Sines, GWh', gbal.gb_espanha_in as sum(gbal.gb_esp_in_f) comment = 'Entradas de Espanha (VIP Ibérico), GWh',
    gbal.gb_carrico_in as sum(gbal.gb_car_in_f) comment = 'Entradas por extração do Carriço, GWh',
    gbal.gb_saidas as sum(gbal.gb_sai_f) comment = 'Gás que saiu da rede de transporte, GWh', gbal.gb_grms as sum(gbal.gb_grms_f) comment = 'Saídas para a distribuição e clientes (GRMS), GWh',
    gbal.gb_espanha_out as sum(gbal.gb_esp_out_f) comment = 'Saídas para Espanha, GWh', gbal.gb_carrico_out as sum(gbal.gb_car_out_f) comment = 'Saídas para injeção no Carriço, GWh',
    gbal.gb_ponta as max(gbal.gb_ponta_f) comment = 'Maior consumo horário de gás no período, MW',
    ghoras.gh_consumo as max(ghoras.gh_total_f) comment = 'Consumo de gás numa hora, MW (filtre um dia e uma hora; max dá a hora de maior consumo)',
    ghoras.gh_eletrico as max(ghoras.gh_el_f) comment = 'Gás para produção de eletricidade numa hora, MW (filtre um dia e uma hora)',
    gbm.gm2_consumo as sum(gbm.gm2_consumo_f) comment = 'Consumo de gás, GWh', gbm.gm2_eletrico as sum(gbm.gm2_el_f) comment = 'Gás para produção de eletricidade, GWh',
    gbm.gm2_convencional as sum(gbm.gm2_conv_f) comment = 'Gás no segmento convencional, GWh', gbm.gm2_sines as sum(gbm.gm2_sines_f) comment = 'Entradas pelo terminal de Sines, GWh',
    gbm.gm2_espanha_in as sum(gbm.gm2_esp_in_f) comment = 'Entradas de Espanha, GWh', gbm.gm2_espanha_out as sum(gbm.gm2_esp_out_f) comment = 'Saídas para Espanha, GWh',
    gbm.gm2_ponta as max(gbm.gm2_ponta_f) comment = 'Ponta horária do mês, MW',
    gorigem.go_pct as max(gorigem.go_pct_f) comment = 'Peso da origem no gás que entrou no mês, % (filtre um mês e uma origem)', gorigem.go_gwh as sum(gorigem.go_gwh_f) comment = 'Gás dessa origem, GWh',
    ganual.ga_consumo as sum(ganual.ga_consumo_f) comment = 'Consumo anual de gás, GWh (filtre um ano)',
    gtemp.gt_hdd as avg(gtemp.gt_hdd_f) comment = 'GWh de gás convencional a mais num dia útil por cada grau-dia de aquecimento (filtre um ano)',
    gmercado.gx_pt as avg(gmercado.gx_pt_f) comment = 'Preço médio do gás em Portugal, €/MWh (filtre um mês)',
    gmercado.gx_el as avg(gmercado.gx_el_f) comment = 'Preço médio da eletricidade em Portugal, €/MWh (filtre um mês)',
    gmercado.gx_vol as sum(gmercado.gx_vol_f) comment = 'Gás negociado na zona portuguesa do MIBGAS, MWh',
    gnlm.gn_navios as sum(gnlm.gn_navios_f) comment = 'Navios metaneiros descarregados em Sines no período',
    gnlm.gn_descarga as sum(gnlm.gn_desc_f) comment = 'GNL descarregado de navios, GWh', gnlm.gn_emissao as sum(gnlm.gn_emi_f) comment = 'Gás emitido para a rede de transporte, GWh',
    gnlm.gn_cisternas as sum(gnlm.gn_cist_f) comment = 'Cisternas de GNL carregadas no terminal', gnlm.gn_cisternas_gwh as sum(gnlm.gn_cistg_f) comment = 'GNL expedido por cisterna, GWh',
    gnlm.gn_existencias as max(gnlm.gn_exist_f) comment = 'Existências de GNL no fim do mês, GWh (filtre um mês)',
    gnlm.gn_existencias_pct as max(gnlm.gn_pct_f) comment = 'Existências de GNL no fim do mês em %, como a REN as publica, sobre uma referência que a REN não indica (filtre um mês)',
    gnlm.gn_navios_ano as max(gnlm.gn_navios_ano_f) comment = 'Navios descarregados de janeiro até ao mês, como a REN os publica (filtre um mês)',
    gnlm.gn_descarga_ano as max(gnlm.gn_desc_ano_f) comment = 'GNL descarregado de janeiro até ao mês, GWh, como a REN o publica (filtre um mês)',
    gnlm.gn_emissao_ano as max(gnlm.gn_emi_ano_f) comment = 'Emissão para a rede de janeiro até ao mês, GWh, como a REN a publica (filtre um mês)',
    gnlm.gn_cisternas_ano as max(gnlm.gn_cist_ano_f) comment = 'Cisternas de janeiro até ao mês, como a REN as publica (filtre um mês)',
    gnlm.gn_cisternas_gwh_ano as max(gnlm.gn_cistg_ano_f) comment = 'GNL expedido por cisterna de janeiro até ao mês, GWh, como a REN o publica (filtre um mês)',
    gnlo.go2_gwh as sum(gnlo.go2_gwh_f) comment = 'GNL descarregado dessa origem, GWh',
    armm.am_injecao as sum(armm.am_inj_f) comment = 'Gás injetado no Carriço, GWh', armm.am_extracao as sum(armm.am_ext_f) comment = 'Gás extraído do Carriço, GWh',
    armm.am_existencias as max(armm.am_exist_f) comment = 'Existências no Carriço no fim do mês, GWh (filtre um mês)',
    armm.am_injecao_ano as max(armm.am_inj_ano_f) comment = 'Gás injetado no Carriço de janeiro até ao mês, GWh, como a REN o publica (filtre um mês)',
    armm.am_extracao_ano as max(armm.am_ext_ano_f) comment = 'Gás extraído do Carriço de janeiro até ao mês, GWh, como a REN o publica (filtre um mês)',
    armd.ad_injecao_max as max(armd.ad_inj_f) comment = 'Maior injeção num dia, GWh', armd.ad_extracao_max as max(armd.ad_ext_f) comment = 'Maior extração num dia, GWh',
    armd.ad_existencias as max(armd.ad_exist_f) comment = 'Existências no Carriço, GWh (filtre um dia; max dá o máximo do período)',
    armd.ad_pct as max(armd.ad_pct_f) comment = 'Existências em % da capacidade disponível para fins comerciais (filtre um dia)',
    infra.if_cavidades as max(infra.if_cav_f) comment = 'Cavidades do Carriço no fim do ano (filtre um ano)',
    cavid.cv_capacidade as sum(cavid.cv_gwh_f) comment = 'Capacidade de armazenamento, GWh',
    dconc.dc_pontos as sum(dconc.dc_pontos_f) comment = 'Pontos de abastecimento (filtre um ano)', dconc.dc_energia as sum(dconc.dc_mwh_f) comment = 'Energia veiculada, MWh (filtre um ano)',
    dop.do_pontos as sum(dop.do_pontos_f) comment = 'Pontos de entrega no fim de 2025', dop.do_km as sum(dop.do_km_f) comment = 'km de rede no fim de 2025',
    dind.di_valor as max(dind.di_valor_f) comment = 'Valor do indicador (filtre um INDICADOR e um ANO)',
    dcont.dt_valor as max(dcont.dt_valor_f) comment = 'Valor do indicador de continuidade (filtre OPERADOR, ANO, INDICADOR e TIPO)',
    gpcs.gp_sines_min as min(gpcs.gp_sines_f) comment = 'Poder calorífico superior mínimo em Sines no período, kWh/m3(n)',
    gpcs.gp_sines_max as max(gpcs.gp_sines_f) comment = 'Poder calorífico superior máximo em Sines no período, kWh/m3(n)',
    gpcs.gp_sines_media as avg(gpcs.gp_sines_f) comment = 'Poder calorífico superior médio em Sines no período, kWh/m3(n)',
    gpcs.gp_dias_sines as count(gpcs.gp_sines_f) comment = 'Dias com valor em Sines',
    drank.dr_pct as max(drank.dr_pct_f) comment = 'Percentagem do indicador (filtre OPERADOR e INDICADOR)',
    drank.dr_padrao as max(drank.dr_padrao_f) comment = 'Padrão aplicável ao operador, %, quando publicado: nas leituras 98% ou 96% conforme os contadores dentro das instalações dos clientes, nas emergências 85%',
    gqual.gq_pcs_max as max(gqual.gq_pcsmax_f) comment = 'Poder calorífico superior máximo, kWh/m3(n)', gqual.gq_wobbe_max as max(gqual.gq_wmax_f) comment = 'Índice de Wobbe máximo, MJ/m3(n)',
    gqual.gq_wobbe_min as min(gqual.gq_wmin_f) comment = 'Índice de Wobbe mínimo, MJ/m3(n)',
    grenc.gr_injecao as sum(grenc.gr_inj_f) comment = 'Injeção projetada, MWh por ano (projeção do PDIRD, não gás injetado)',
    icapex.ic_capex as sum(icapex.ic_capex_f) comment = 'Investimento, M€ (filtre PERIODO; some os segmentos para o Grupo)', icapex.ic_transf as sum(icapex.ic_transf_f) comment = 'Transferências para a base de ativos, M€ (filtre PERIODO)',
    ipdirt.ip_invest as sum(ipdirt.ip_min_f) comment = 'Investimento das fichas, M€ a custos diretos externos (na Zona Livre Tecnológica de Viana, o mínimo do intervalo)',
    iaia.ia_processos as count(iaia.ia_n) comment = 'Número de processos (filtre ANO_DECISAO, DECISAO ou TIPO)',
    iaia.ia_dias_mediana as median(iaia.ia_dias_f) comment = 'Mediana dos dias entre o fim da consulta pública e a decisão (cálculo nosso, só dos processos com as duas datas)',
    atrf.at_n as count(atrf.at_mva_f) comment = 'Número de transformadores (filtre DECADA_FABRICO, ANO_FABRICO, SUBESTACAO ou TENSOES_KV)',
    atrf.at_mva as sum(atrf.at_mva_f) comment = 'Potência dos transformadores, MVA', atrf.at_idade_mediana as median(atrf.at_idade_f) comment = 'Idade mediana no fim de 2025, anos (cálculo nosso)',
    aprog.ap_keur as sum(aprog.ap_k_f) comment = 'Investimento anual dos programas, mil euros por ano (soma nossa do quadro da proposta)',
    aint.an_capex as sum(aint.an_capex_f) comment = 'CAPEX das intervenções em ativos específicos, M€',
    tkm.tk_km as sum(tkm.tk_km_f) comment = 'km de rede (filtre REDE e CLASSE; não some as classes, que se sobrepõem)',
    tard.td_km_linhas as sum(tard.td_lin_f) comment = 'km de linhas dentro das áreas ardidas (filtre ANO)', tard.td_ha as sum(tard.td_ha_f) comment = 'Área ardida, ha (ICNF)',
    tkri.tr_max28 as max(tkri.tr_r28_f) comment = 'Rajada máxima nas subestações a 28 de janeiro de 2026, km/h',
    fper.fp_ebitda as max(fper.fp_ebitda_f) comment = 'EBITDA do período, M€ (filtre PERIODO)', fper.fp_rl as max(fper.fp_rl_f) comment = 'Resultado líquido do período, M€ (filtre PERIODO)',
    fneg.fn_rab26 as sum(fneg.fn_r26_f) comment = 'RAB médio dos negócios de janeiro a setembro de 2026, M€ (o do Grupo é o publicado na tabela de períodos)',
    fmat.fm_div as sum(fmat.fm_div_f) comment = 'Dívida bruta ajustada a vencer, M€', iacc.ix_soma as sum(iacc.ix_pct_f) comment = 'Soma das participações, % (filtre EMPRESA)',
    semi.se_total as max(semi.se_tot_f) comment = 'Emissões totais do ano, tCO2eq (filtre ANO)',
    sch4.sc_soma as sum(sch4.sc_t_f) comment = 'Emissões de metano, tCO2eq (filtre ANO; soma as empresas)',
    pser.ps_max as max(pser.ps_valor_f) comment = 'Valor do indicador de pessoas (filtre INDICADOR e ANO)',
    rprov.rp_soma as sum(rprov.rp_atu_f) comment = 'Proveitos permitidos do período atual, mil euros (filtre SETOR: nunca some a eletricidade com o gás, que são de períodos diferentes)',
    gtec.gt_soma as sum(gtec.gt_go_f) comment = 'Garantias de origem emitidas, GO (filtre ANO; soma as tecnologias)',
    ccon.cc_n as count(ccon.cc_preco_f) comment = 'Número de contratos publicados no BASE (cálculo nosso)',
    ccon.cc_valor as sum(ccon.cc_preco_f) comment = 'Valor dos contratos publicados no BASE, preço contratual inicial em euros (cálculo nosso)',
    robr.ro_n as count(robr.ro_mes_f) comment = 'Número de obrigações de reporte (cálculo nosso)'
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
    response: "Responde sempre em português de Portugal, nunca do Brasil (equipa, registo, utilizador; nunca equipe, registro, usuário, você), com a ortografia do Acordo de 1990 (eletricidade, ação). Todo o texto da resposta é em português: nada de notas em inglês. Começa pelos números, com a unidade (GWh, %, €/MWh, MW; escreve sempre €/MWh, nunca EUR/MWh) e a data a que se referem, com vírgula decimal e espaço nos milhares (1 568 GWh). Depois, uma frase sobre o que isso significa para a REN, que opera as redes e gere o sistema e não compra nem vende energia (no gás, como Gestor Técnico Global, só compra e vende nas ações de compensação que equilibram a rede). Sê breve: no máximo quatro frases. Não cries gráficos. Não uses primeira pessoa do singular."
    orchestration: "Usa a ferramenta de dados para todos os números e nunca os estimes. As quotas no abastecimento (renováveis, não renováveis, eólica, hídrica, solar, saldo importador) vêm sempre das métricas de quota da ferramenta, que seguem o método da REN: cada parcela sobre renováveis + não renováveis + saldo importador, com os meses exportadores a contar zero; nunca as calcules à mão nem faças a média de percentagens diárias. A tabela de preços inclui o dia seguinte (mercado diário). O preço médio de um mês é o publicado pela REN, a métrica de preço médio mensal da tabela de preços mensais; nunca o calcules a partir dos preços diários nem dos quartos de hora. O preço ponderado pelo consumo é um cálculo nosso: diz que não é publicado pela REN. Para existências (GNL, Carriço) usa um único dia, o mais recente pedido. Contexto publicado pela REN (comunicado de 2 de dezembro de 2026): 2025 foi o ano de maior consumo de eletricidade de sempre até então, e a REN estima que 2026 fique cerca de 2,5% acima desse máximo. Os dados da rede de transporte, da qualidade de serviço, dos incidentes, da capacidade de receção e dos serviços de sistema são publicações anuais (REN, ERSE, DGEG, ENTSO-E): diz sempre o ano a que se referem. No balanço, as pontas são em MW e a energia em GWh; o saldo importador positivo é importador. Para o apagão de 28 de abril de 2025 usa só a cronologia publicada. As variações do consumo (homóloga, corrigida, acumulada e dos últimos 12 meses) são as publicadas pela REN: usa-as tal como estão e nunca as recalcules. Para a sensibilidade do consumo à temperatura usa a tabela de sensibilidade; não faças regressões próprias. Para perguntas sobre horas do dia usa as tabelas por quarto de hora ou por hora (armazenamento dos últimos 45 dias, perfil de primavera, perfil de preços e de trocas). O custo dos serviços de sistema, a capacidade de interligação publicada e os números do apagão estão nos factos publicados. A capacidade ainda atribuível e a já comprometida são conjuntos diferentes. As linhas da capacidade comprometida (Anexo N) são instalações da RNT de vários tipos: chama-lhes instalações da RNT, não subestações, e não as situes em regiões que os dados não dão. Na qualidade de serviço, quando usares a separação entre causas próprias e eventos excecionais, usa o total da ERSE e diz que é da ERSE. Para contar linhas, subestações ou circuitos por tensão, usa a métrica de contagem agrupada pela tensão; nunca contes à mão as linhas de uma tabela. Uma duração calcula-se das horas que dás (das 11:33 às 23:22 são 11 horas e 49 minutos); se uma fonte publica a sua própria duração, atribui-a a essa fonte e não a uses para as horas de outra. No gás, o dia de gás vai das 5h às 5h do dia seguinte e as horas são as do início de cada hora; a energia é em GWh e a hora de maior consumo em MW. Para entradas e saídas da rede de transporte usa o balanço diário ou mensal do gás; para a hora de maior consumo e o peso de cada segmento numa hora usa a tabela horária do gás. O dia de maior consumo de gás segue a definição da REN: consumo menos as UAG, abastecidas por camião. Na origem do aprovisionamento, Interligações Espanha é só o saldo importador diário: quando não aparece, não digas que não entrou gás de Espanha; o gás que entrou de Espanha está no balanço da rede de transporte. A sensibilidade do gás à temperatura e o peso de Sines nas entradas são cálculos nossos: diz que são calculados. Os preços do gás são do mercado diário do MIBGAS publicados pela REN; o volume negociado é da zona portuguesa do MIBGAS. Os valores de 2025 publicados nos relatórios da REN estão nos factos publicados (tema Gás); quando dois documentos diferem, diz os dois. A percentagem de existências do Carriço é da capacidade disponível para fins comerciais (3 570 GWh, segundo a ERSE), não da capacidade das cavidades; não digas se uma percentagem acima de 100% fica abaixo ou acima da capacidade física, porque os documentos dão valores diferentes para ela. O gás armazenado no Carriço e no terminal é dos agentes de mercado, não da REN. A percentagem de existências de GNL em Sines é a que a REN publica, sobre uma referência que não indica: escreve «segundo o Data Hub» e nunca «da capacidade». Não digas que algo cresce, diminui ou é «cada vez mais» sem comparar pelo menos dois períodos nos dados, incluindo o ano corrente. Quando um valor publicado não tem número, a informação está na sua citação: usa-a. Sobre a REN Portgás: os pedidos de gases renováveis são pedidos de informação ou de pronúncia, não ligações; a injeção por concelho é uma projeção do PDIRD; até 2025 não houve injeção de gás renovável na sua rede, e nenhuma publicação confirma o início da injeção no H2 Braga. Os limites de hidrogénio (10% no transporte, 20% em volume na distribuição) são limites técnicos dos regulamentos de 2025, não metas. Não digas que um concelho é industrial, residencial ou de outro tipo nem expliques porque consome mais ou menos: os dados por concelho só têm pontos de abastecimento e energia. Sobre o investimento e os planos: o PDIRT 2025-2034 e o PDIRG 2026-2035 são propostas por aprovar; em aplicação estão o PDIRT-E 2021 e o PDIRGN 2017, segundo a DGEG: nunca digas que as propostas estão aprovadas. Os totais dos planos são a custos totais; as fichas dos projetos complementares do PDIRT estão a custos diretos externos. O investimento por segmento e as transferências estão no investimento por período (anos de 2023 a 2025 e janeiro a setembro de 2025 e de 2026); o total do Grupo de cada ano e de janeiro a setembro é o dos factos publicados, nunca a soma dos segmentos, que pode diferir por arredondamento, e as razões de uma subida ou descida são as que a REN publica nesses factos. Os quatro blocos da proposta de PDIRG são os Projetos Base, as novas cavidades do Carriço, a adaptação a misturas de hidrogénio e o biometano (o gasoduto Monforte-Évora e a estação piloto de Monforte); as metas do plano estratégico comparam-se com o investimento orgânico, sem as aquisições no Chile. Os processos de avaliação de impacte ambiental com proponente do Grupo REN estão no SIAIA da APA; um processo sem decisão registada no SIAIA não tem decisão publicada: não digas que está em curso nem que foi aprovado. Os transformadores da RNT, com o ano de fabrico e de entrada em serviço, são os da Caracterização da RNT no fim de 2025; as idades são cálculos nossos. As taxas de falhas do Quadro B comparam 2025 com 2024, e a indisponibilidade de cada trimestre de 2025 é a da ERSE. A REN não publica o índice de estado de cada ativo, o cumprimento do plano de manutenção, as ordens de trabalho preventivas e corretivas nem os quilómetros inspecionados por drone ou LiDAR: diz que não são publicados. Os programas de fim de vida útil e as intervenções em ativos específicos do PDIRG são de uma proposta, ainda por aprovar. Sobre o território, os valores da REN são as áreas classificadas do SNAC e as áreas sensíveis do Relatório Integrado; os km de rede nas ZEC, ZPE, áreas protegidas e áreas ardidas, as faixas mínimas e as rajadas e temperaturas do Open-Meteo são cálculos nossos sobre dados abertos: diz sempre que são calculados e nunca os dês como números da REN. Os números da depressão Kristin são os dos comunicados da REN de 29 de janeiro e de 10 de fevereiro de 2026. Uma percentagem ou uma diferença que não esteja nos factos publicados é um cálculo nosso: diz sempre que é calculada. As fugas da REN Portgás em caixas de corte geral ou em postos de redução e medida de cliente escrevem-se assim, como o Relatório Integrado as descreve, sem dizer de que lado estão. A área com gestão da vegetação em faixas de servidão não é a área das faixas em espaços florestais: não as juntes. O que a REN Portgás construiu num ano (rede secundária e ramais) está nos valores publicados: usa-os e não o calcules pela diferença dos totais. No ranking dos operadores da ERSE, o padrão aplicável e se cada operador o cumpre estão no próprio ranking: nas leituras o padrão é de 98% para os operadores com menos de 15% dos contadores dentro das instalações dos clientes e de 96% para os outros, e nas emergências é de 85%. Para a continuidade de serviço, os minutos por interrupção de cada tipo não se somam: usa o tipo NAO_CONTROLAVEL_ACIDENTAL quando é o único com valor e diz o tipo. O «Terminal Atlântico» da ERSE é o terminal de GNL de Sines. O poder calorífico de cada dia nos pontos de entrada está no poder calorífico diário (ENTSOG). Para navios, cisternas e existências de GNL por mês usa o quadro mensal do terminal; para a origem do GNL descarregado, a origem do GNL por mês. Para um total do terminal ou do Carriço de janeiro até um mês, usa o acumulado do ano que a REN publica nesse mês (e o do mesmo mês do ano anterior), não a soma dos meses: é o valor que a página mostra. Não relaciones um valor com um acontecimento (por exemplo o apagão de 28 de abril de 2025) sem confirmar que as datas coincidem: um mês só pode ser o mês de um acontecimento se o acontecimento ocorreu nesse mês. Sobre as finanças: os valores anuais são os do Relatório Integrado 2025, que reapresenta 2023 e 2024, e os de janeiro a setembro os do relatório de resultados de 9M26; o EBITDA dos negócios não soma o do Grupo, porque o segmento Outros não é detalhado. O RAB médio do Grupo de janeiro a setembro é o publicado na tabela de períodos (3 455,3 M€ em 2026 e 3 437,3 M€ em 2025): nunca o substituas pela soma dos negócios, que difere pelo arredondamento. Não compares a liquidez com os vencimentos nem digas que os cobre. A dívida bruta ajustada (2 355 M€) e a liquidez disponível (1 274 M€) são as dos factos publicados: nunca as substituas pela soma dos anos; a liquidez por ano é só a dos programas de papel comercial e dos empréstimos (1 165 M€). A remuneração do RAB do EBITDA doméstico exclui o transporte de eletricidade, remunerado pelos proveitos de totex. A dívida líquida de setembro de 2026 compara-se com a de setembro de 2025 ou com a do fim de 2025: diz com qual. Sobre os negócios internacionais: a REN tem 100% da Transemel (com a Tensa), 42,5% da Electrogas e 7,5% da Hidroeléctrica de Cahora Bassa; os valores da Electrogas a 100% são da empresa inteira; a produção da HCB é da central inteira, e as razões da sua redução em 2025 estão na citação dos factos publicados; a participação na HCB é financeira, mas a REN integra o seu Conselho de Administração: nunca digas que serve só para receber dividendos. Os dividendos de 2025 da Electrogas (13 028 mil euros) aparecem numa nota das contas como da Electrogas e da OMIP e noutra só da Electrogas: se os deres, diz-o. Os valores das participações nas contas da REN estão em mil euros. Sobre a sustentabilidade: as emissões de âmbito 2 são market-based, com as Garantias de Origem; as metas de 2030 comparam-se com o ano base de cada uma (2019 para os âmbitos 1 e 2, 2021 para o âmbito 3, 2023 para o metano e o SF6). O metano de 2025 desceu face a 2024 mas ficou acima de 2023, o ano base: diz com que ano comparas. A meta de metano em tCO2eq do quadro do relatório (5 585) é metade da base e não corresponde aos -30% do compromisso: se a deres, diz-o. A descida das emissões totais de 2024 para 2025 é de 2 148 tCO2eq pelo quadro (cálculo nosso) e de 2 418 tCO2eq segundo o texto do relatório: se a deres, diz as duas. As perdas na rede elétrica são a maior parte do consumo de energia da REN; o compromisso de reduzir o consumo em 35% até 2030 exclui-as. Sobre as pessoas: os colaboradores são os do fim de cada ano; em setembro de 2026 eram 822, segundo o quadro ESG do relatório de 9M26 e o comunicado de 11 de novembro, e o mesmo relatório dá 795 pessoas nos custos com pessoal do negócio doméstico: se deres um, diz de onde é. As horas de formação de 2025 são 53 340 no total por género; as horas por área somam 56 340: nunca as somes como se fossem o total. Os índices de frequência e de gravidade são os dos gráficos da REN, com 2024 corrigido; o quadro de 2025 dá acidentes e horas que não reproduzem o índice de frequência: não o recalcules. Em 2025 não houve acidentes mortais. Nestes temas, não julgues o caminho até uma meta (quase cumprida, longe, a dois terços) nem digas o que a REN deve melhorar ou onde está a sua aposta: dá os valores, a meta e o desempenho que a REN publica. Os totais de metano de cada ano são os publicados (24 035 tCO2eq em 2024), não a soma das empresas. No quadro de compromissos, o valor de 2025 das linhas de emissões (por exemplo 17% no SF6 e -32% no metano) é a variação face a 2024, e o desempenho é o que a REN publica, sem definição no relatório: não os dês como contradição do quadro de metas. Não digas o que as notações ESG medem nem como avaliam a REN: dá a entidade, a notação e a nota publicada. As 795 pessoas do relatório de 9M26 são as do negócio doméstico, como o relatório as escreve: nunca digas que excluem o Chile nem outra coisa sobre o seu âmbito. Não digas que as equipas ficaram mais estáveis nem compares taxas que medem coisas diferentes (contratações e rotatividade). Não expliques porque o compromisso de energia exclui as perdas na rede: diz só que as exclui. Sobre a regulação: os proveitos permitidos e as tarifas são os que a ERSE fixou, na eletricidade para 2026 e no gás para o ano gás 2026-2027, que vai de outubro a setembro; nunca some a eletricidade com o gás; a soma dos proveitos de várias atividades não é publicada pela ERSE: se a deres, diz na mesma frase que é um cálculo nosso. Os proveitos com ajustamentos incluem acertos de anos anteriores: diz se usas os valores com ou sem ajustamentos. As tarifas de acesso às redes são as que os clientes pagam e incluem outras redes além das da REN. Sobre a REN Telecom: assenta a sua oferta nas redes de telecomunicações essenciais ao transporte de gás e eletricidade; o Relatório Integrado 2025 dá a repartição das receitas por mercado e a variação de cada serviço, sem valores em euros. Sobre as compras: o volume global do Grupo e o da Direção de Compras são valores separados do relatório; não os somes. Sobre os contratos: são os que as empresas do Grupo REN publicaram no portal BASE desde 2024, com o preço contratual inicial; as contagens, as somas e o fim de cada contrato (a data de celebração mais o prazo de execução) são cálculos nossos, e o valor dos contratos não é o volume de compras do Relatório Integrado. Sobre o reporte à ERSE: as obrigações e os prazos são os que os regulamentos e os decretos-lei escrevem; a evidência é o que está publicado (uma entrega datada, uma referência da ERSE ou uma publicação da REN), e sem evidência pública não quer dizer que a obrigação falhou; conta as obrigações de cada tipo de evidência (EVID_TIPO: entrega, referencia ou vazio) com a contagem da ferramenta, nunca à mão. Uma diferença, um rácio ou uma comparação como «o dobro» ou «metade» entre valores publicados é um cálculo nosso: diz sempre que é calculado por nós. Sobre as garantias de origem: a REN é a entidade emissora (EEGO); os valores por ano são da estatística mensal da EEGO, e o ano mais recente só vai até ao mês ATE_MES (diz até que mês). O relatório de fiscalização da ENSE dá outros totais de emissão e de cancelamento para 2025: se os usares, diz de onde vêm. Os cancelamentos do CUR e de outros titulares são separados: se os somares, diz que a soma é um cálculo nosso."
    sample_questions:
      - question: "Qual foi a quota renovável no abastecimento em novembro de 2026?"
      - question: "Quantos dias de cobertura tem o GNL em Sines?"
      - question: "Que alertas estão em aberto?"
  tools:
    - tool_spec:
        type: "cortex_analyst_text_to_sql"
        name: "DadosREN"
        description: "Eletricidade (balanço diário e mensal com pontas, desde 2011 no mensal; potência instalada e utilização; pontas e previsão da ponta), mercado (preços mensais e por hora, horas de preço nulo, trocas e capacidade de interligação), rede de transporte (inventário, subestações, linhas, qualidade de serviço, incidentes, apagão de 2025, capacidade de receção), serviços de sistema, gás, previsões Snowflake ML, alertas e registo de modelos"
  tool_resources:
    DadosREN:
      semantic_view: "REN_INSIGHTS.AI.REN_INSIGHTS_SV"
      execution_environment:
        type: "warehouse"
        warehouse: "REN_WH"
  $$;

select SCOPE, BAD from REN_BRIEFS_CHECK;
select ALERT_ID, REN_UNGROUNDED(R:porque_importa::string, FACTS) BAD from REN_ALERT_AI;
