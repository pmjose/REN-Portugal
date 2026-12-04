-- REN_INSIGHTS loaders: Python procedures that call REN's Data Hub API and Open-Meteo through REN_DATAHUB_EAI and
-- upsert the raw payloads. Re-running a range replaces what was there, so the daily task can reload the last days.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/02_load.sql
use database REN_INSIGHTS;
use schema RAW;
use warehouse REN_WH;

-- SCOPE 'all' (the daily task) loads every endpoint; 'electricity-history' loads only the monthly and yearly electricity
-- endpoints, which REN serves back to 2011 (run once: call REN_LOAD_DATAHUB('2011-01-01', '2022-12-31', 'electricity-history')).
drop procedure if exists REN_LOAD_DATAHUB(date, date);
create or replace procedure REN_LOAD_DATAHUB(START_DATE date, END_DATE date, SCOPE string default 'all')
returns string
language python
runtime_version = '3.11'
packages = ('snowflake-snowpark-python', 'requests')
handler = 'run'
external_access_integrations = (REN_DATAHUB_EAI)
comment = 'Loads REN Data Hub payloads for a date range: daily endpoints per day, monthly per month, yearly per year, plus the next day''s day-ahead prices; SCOPE electricity-history loads only the monthly and yearly electricity endpoints'
as
$$
import datetime as dt
import json
from concurrent.futures import ThreadPoolExecutor

import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

BASE = 'https://servicebus.ren.pt/datahubapi'
DAILY = [
    'electricity/ElectricityConsumptionSupplyDaily',
    'electricity/ElectricityProductionBreakdownDaily',
    'electricity/ElectricityMarketPricesDaily',
    'gas/GasConsumptionSupplyDaily',
    'gas/GasRNTGBalanceDaily',
    'gas/GasLNGTerminalBalanceDaily',
    'gas/GasUndergroundStorageBalanceDaily',
]
MONTHLY = [
    'electricity/ElectricityConsumptionSupplyMonthly',
    'electricity/ElectricityInstalledPowerMonthly',
    'electricity/ElectricityMarketPricesMonthly',
    'gas/GasConsumptionSupplyMonthly',
    'gas/GasBreakdownOfSupplyMonthly',
    'gas/GasMarketPricesDaily',
    'gas/GasMarketPricesMonthly',
    'gas/GasRNTGBalanceMonthly',
    'gas/GasLNGTerminalBalanceMonthly',
    'gas/GasUndergroundStorageBalanceMonthly',
]
YEARLY = ['electricity/ElectricityConsumptionVariationYearly', 'gas/GasConsumptionVariationYearly']


def run(session, start_date, end_date, scope):
    history = scope == 'electricity-history'
    daily = [] if history else DAILY
    monthly = [e for e in MONTHLY if e.startswith('electricity/')] if history else MONTHLY
    yearly = [e for e in YEARLY if e.startswith('electricity/')] if history else YEARLY
    http = requests.Session()
    http.mount('https://', HTTPAdapter(pool_maxsize=16, max_retries=Retry(total=4, backoff_factor=0.8, status_forcelist=[429, 500, 502, 503, 504])))
    http.headers['User-Agent'] = 'REN-Insights-demo/1.0 (Snowflake)'

    jobs = []
    days = [start_date + dt.timedelta(days=i) for i in range((end_date - start_date).days + 1)]
    for d in days:
        for ep in daily:
            jobs.append((ep, d.isoformat(), {'culture': 'pt-PT', 'date': d.isoformat()}))
    # Day-ahead prices are published the day before delivery.
    if not history:
        nxt = end_date + dt.timedelta(days=1)
        jobs.append(('electricity/ElectricityMarketPricesDaily', nxt.isoformat(), {'culture': 'pt-PT', 'date': nxt.isoformat()}))
    months = sorted({(d.year, d.month) for d in days})
    for y, m in months:
        for ep in monthly:
            jobs.append((ep, f'{y}-{m:02d}', {'culture': 'pt-PT', 'year': y, 'month': f'{m:02d}'}))
    for y in sorted({y for y, _ in months}):
        for ep in yearly:
            jobs.append((ep, str(y), {'culture': 'pt-PT', 'year': y}))

    def fetch(job):
        ep, period, params = job
        try:
            r = http.get(f'{BASE}/{ep}', params=params, timeout=40)
            if r.status_code != 200:
                return None
            body = r.json()
            # Days and months not yet published answer {"message": "No data ..."}.
            if isinstance(body, dict) and set(body.keys()) == {'message'}:
                return None
            return (ep, period, json.dumps(body, ensure_ascii=False))
        except Exception:
            return None

    with ThreadPoolExecutor(8) as pool:
        rows = [r for r in pool.map(fetch, jobs) if r]
    if not rows:
        return f'0 of {len(jobs)} payloads loaded'

    session.create_dataframe(rows, schema=['ENDPOINT', 'PERIOD', 'PAYLOAD_TXT']) \
        .write.mode('overwrite').save_as_table('REN_INSIGHTS.RAW.REN_DATAHUB_INBOX', table_type='transient')
    session.sql("""
        merge into REN_INSIGHTS.RAW.REN_DATAHUB t
        using (select ENDPOINT, PERIOD, parse_json(PAYLOAD_TXT) PAYLOAD from REN_INSIGHTS.RAW.REN_DATAHUB_INBOX) s
        on t.ENDPOINT = s.ENDPOINT and t.PERIOD = s.PERIOD
        when matched then update set PAYLOAD = s.PAYLOAD, FETCHED_AT = current_timestamp()
        when not matched then insert (ENDPOINT, PERIOD, PAYLOAD, FETCHED_AT) values (s.ENDPOINT, s.PERIOD, s.PAYLOAD, current_timestamp())
    """).collect()
    return f'{len(rows)} of {len(jobs)} payloads loaded'
$$;

create or replace procedure REN_LOAD_WEATHER(START_DATE date, END_DATE date)
returns string
language python
runtime_version = '3.11'
packages = ('snowflake-snowpark-python', 'requests')
handler = 'run'
external_access_integrations = (REN_DATAHUB_EAI)
comment = 'Loads Open-Meteo daily temperature for Lisbon and Porto: observed (archive) for the range, and the 16-day forecast'
as
$$
import requests

CITIES = {'Lisboa': (38.72, -9.14), 'Porto': (41.15, -8.61)}
DAILY = 'temperature_2m_mean,temperature_2m_min,temperature_2m_max'


def rows_from(body, city, kind):
    d = body['daily']
    return [(city, t, a, b, c, kind) for t, a, b, c in zip(d['time'], d['temperature_2m_mean'], d['temperature_2m_min'], d['temperature_2m_max']) if a is not None]


def run(session, start_date, end_date):
    http = requests.Session()
    rows = []
    for city, (lat, lon) in CITIES.items():
        common = {'latitude': lat, 'longitude': lon, 'daily': DAILY, 'timezone': 'Europe/Lisbon'}
        obs = http.get('https://archive-api.open-meteo.com/v1/archive', params={**common, 'start_date': start_date.isoformat(), 'end_date': end_date.isoformat()}, timeout=60)
        obs.raise_for_status()
        rows += rows_from(obs.json(), city, 'obs')
        fc = http.get('https://api.open-meteo.com/v1/forecast', params={**common, 'forecast_days': 16}, timeout=60)
        fc.raise_for_status()
        rows += rows_from(fc.json(), city, 'fc')

    session.create_dataframe(rows, schema=['CITY', 'DAY_TXT', 'TMEAN', 'TMIN', 'TMAX', 'KIND']) \
        .write.mode('overwrite').save_as_table('REN_INSIGHTS.RAW.REN_WEATHER_INBOX', table_type='transient')
    # Observations replace forecasts for the same day; a new forecast replaces the old one.
    session.sql("""
        merge into REN_INSIGHTS.RAW.REN_WEATHER t
        using (select CITY, to_date(DAY_TXT) DAY, TMEAN, TMIN, TMAX, KIND from REN_INSIGHTS.RAW.REN_WEATHER_INBOX
               qualify row_number() over (partition by CITY, DAY_TXT order by iff(KIND = 'obs', 0, 1)) = 1) s
        on t.CITY = s.CITY and t.DAY = s.DAY
        when matched then update set TMEAN = s.TMEAN, TMIN = s.TMIN, TMAX = s.TMAX, KIND = s.KIND, FETCHED_AT = current_timestamp()
        when not matched then insert (CITY, DAY, TMEAN, TMIN, TMAX, KIND, FETCHED_AT) values (s.CITY, s.DAY, s.TMEAN, s.TMIN, s.TMAX, s.KIND, current_timestamp())
    """).collect()
    return f'{len(rows)} weather rows loaded'
$$;
