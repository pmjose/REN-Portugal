-- REN_INSIGHTS loaders: Python procedures that call REN's Data Hub API and Open-Meteo through REN_DATAHUB_EAI and
-- upsert the raw payloads. Re-running a range replaces what was there, so the daily task can reload the last days.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/02_load.sql
use database REN_INSIGHTS;
use schema RAW;
use warehouse REN_WH;

-- SCOPE 'all' (the daily task) loads every endpoint; 'electricity-history' loads only the monthly and yearly electricity
-- endpoints, which REN serves back to 2011 (run once: call REN_LOAD_DATAHUB('2011-01-01', '2022-12-31', 'electricity-history'));
-- 'gas-history' loads every gas endpoint, daily ones included, which REN serves back to January 2010
-- (run once, a few years per call: call REN_LOAD_DATAHUB('2010-01-01', '2013-12-31', 'gas-history')).
drop procedure if exists REN_LOAD_DATAHUB(date, date);
create or replace procedure REN_LOAD_DATAHUB(START_DATE date, END_DATE date, SCOPE string default 'all')
returns string
language python
runtime_version = '3.11'
packages = ('snowflake-snowpark-python', 'requests')
handler = 'run'
external_access_integrations = (REN_DATAHUB_EAI)
comment = 'Loads REN Data Hub payloads for a date range: daily endpoints per day, monthly per month, yearly per year, plus the next day''s day-ahead prices; SCOPE electricity-history loads only the monthly and yearly electricity endpoints, gas-history every gas endpoint'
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
    'gas/GasConsumptionBreakdownDaily',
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
    # A history scope keeps only that family's endpoints (and gas history keeps its daily ones too).
    family = {'electricity-history': 'electricity/', 'gas-history': 'gas/'}.get(scope)
    keep = (lambda eps: [e for e in eps if e.startswith(family)]) if family else (lambda eps: eps)
    daily = [] if scope == 'electricity-history' else keep(DAILY)
    monthly = keep(MONTHLY)
    yearly = keep(YEARLY)
    http = requests.Session()
    http.mount('https://', HTTPAdapter(pool_maxsize=16, max_retries=Retry(total=4, backoff_factor=0.8, status_forcelist=[429, 500, 502, 503, 504])))
    http.headers['User-Agent'] = 'REN-Insights-demo/1.0 (Snowflake)'

    jobs = []
    days = [start_date + dt.timedelta(days=i) for i in range((end_date - start_date).days + 1)]
    for d in days:
        for ep in daily:
            jobs.append((ep, d.isoformat(), {'culture': 'pt-PT', 'date': d.isoformat()}))
    # Day-ahead prices are published the day before delivery.
    if not family:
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

-- The Data Hub site exports a few figures the API leaves out: the day's peak hour by gas segment (model 2635, one
-- day per call), REN's monthly gas tables with their year-to-date totals and published variations (2642 consumption
-- and the month's peak hour, 3189 transmission network, 3190 LNG terminal with ship and truck counts, 2644 storage,
-- 2648 market; one month per call) and the gas network inventory at the end of each year since 2010 (3894).
drop procedure if exists REN_LOAD_DATAHUB_EXPORTS(date, date);
create or replace procedure REN_LOAD_DATAHUB_EXPORTS(START_DATE date, END_DATE date, DAILY boolean default true)
returns string
language python
runtime_version = '3.11'
packages = ('snowflake-snowpark-python', 'requests')
handler = 'run'
external_access_integrations = (REN_DATAHUB_EAI)
comment = 'Loads REN Data Hub site CSV exports: daily gas consumption with the peak hour, REN''s monthly gas tables for each month in the range, and the gas network inventory for every year from 2010'
as
$$
import calendar
import datetime as dt
from concurrent.futures import ThreadPoolExecutor

import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

URL = 'https://datahub.ren.pt/service/exports/csv'
MONTHLY = [2642, 3189, 3190, 2644, 2648]


def run(session, start_date, end_date, daily):
    http = requests.Session()
    http.mount('https://', HTTPAdapter(pool_maxsize=8, max_retries=Retry(total=4, backoff_factor=0.8, status_forcelist=[429, 500, 502, 503, 504])))
    http.headers['User-Agent'] = 'Mozilla/5.0 (compatible; REN-Insights-demo/1.0)'
    days = [start_date + dt.timedelta(days=i) for i in range((end_date - start_date).days + 1)]
    # DAILY false skips the per-day exports, for a backfill of the monthly tables only.
    jobs = [(2635, d.isoformat(), d.isoformat()) for d in days] if daily else []
    # A month is asked for by its last day (or the range's last day for the month in progress).
    for y, m in sorted({(d.year, d.month) for d in days}):
        last = min(dt.date(y, m, calendar.monthrange(y, m)[1]), end_date)
        jobs += [(model, f'{y}-{m:02d}', last.isoformat()) for model in MONTHLY]
    jobs += [(3894, str(y), f'{y}-12-31') for y in range(2010, end_date.year + 1)]

    def fetch(job):
        model, period, day = job
        try:
            r = http.get(URL, params={'startDateString': day, 'endDateString': day, 'culture': 'pt-PT', 'country': 'PT', 'modelId': model}, timeout=40)
            body = r.content.decode('utf-8-sig').strip() if r.status_code == 200 else ''
            # A period not yet published comes back as a header with no rows.
            return (model, period, body) if body.count('\n') >= 1 else None
        except Exception:
            return None

    with ThreadPoolExecutor(6) as pool:
        rows = [r for r in pool.map(fetch, jobs) if r]
    if not rows:
        return f'0 of {len(jobs)} exports loaded'
    session.create_dataframe(rows, schema=['MODEL_ID', 'PERIOD', 'BODY']) \
        .write.mode('overwrite').save_as_table('REN_INSIGHTS.RAW.REN_DATAHUB_CSV_INBOX', table_type='transient')
    session.sql("""
        merge into REN_INSIGHTS.RAW.REN_DATAHUB_CSV t using REN_INSIGHTS.RAW.REN_DATAHUB_CSV_INBOX s
        on t.MODEL_ID = s.MODEL_ID and t.PERIOD = s.PERIOD
        when matched then update set BODY = s.BODY, FETCHED_AT = current_timestamp()
        when not matched then insert (MODEL_ID, PERIOD, BODY, FETCHED_AT) values (s.MODEL_ID, s.PERIOD, s.BODY, current_timestamp())
    """).collect()
    return f'{len(rows)} of {len(jobs)} exports loaded'
$$;

-- ENTSOG publishes, for each REN Gasodutos point, the daily physical flow, the gross calorific value and the firm
-- technical capacity. Its API keeps a rolling five years; the daily task reloads the last 30 days, which ENTSOG revises.
create or replace procedure REN_LOAD_ENTSOG(START_DATE date, END_DATE date)
returns string
language python
runtime_version = '3.11'
packages = ('snowflake-snowpark-python', 'requests')
handler = 'run'
external_access_integrations = (REN_DATAHUB_EAI)
comment = 'Loads ENTSOG Transparency Platform daily physical flow, GCV and firm technical capacity for VIP Iberico, Sines LNG and Carrico storage'
as
$$
import datetime as dt

import requests
from requests.adapters import HTTPAdapter
from snowflake.snowpark.types import DoubleType, StringType, StructField, StructType
from urllib3.util.retry import Retry

URL = 'https://transparency.entsog.eu/api/v1/operationaldatas'
SCHEMA = StructType([StructField(c, DoubleType() if c == 'VALUE' else StringType()) for c in
                     ['INDICATOR', 'POINT_KEY', 'POINT_LABEL', 'DIRECTION', 'GAS_DAY_TXT', 'VALUE', 'UNIT', 'FLOW_STATUS', 'UPDATED_TXT']])
POINTS = ['PT-TSO-0001ITP-00286entry', 'PT-TSO-0001ITP-00286exit', 'PT-TSO-0001LNG-00026entry',
          'PT-TSO-0001UGS-00010entry', 'PT-TSO-0001UGS-00010exit']


def run(session, start_date, end_date):
    http = requests.Session()
    http.mount('https://', HTTPAdapter(max_retries=Retry(total=4, backoff_factor=1.5, status_forcelist=[429, 500, 502, 503, 504])))
    rows, d = [], start_date
    while d <= end_date:
        e = min(d + dt.timedelta(days=59), end_date)
        r = http.get(URL, params={'indicator': 'Physical Flow,GCV,Firm Technical', 'periodType': 'day', 'pointDirection': ','.join(POINTS),
                                  'from': d.isoformat(), 'to': e.isoformat(), 'timezone': 'WET', 'limit': -1}, timeout=120)
        if r.status_code == 200:
            for x in r.json().get('operationaldatas', []):
                v = x['value']
                rows.append((x['indicator'], x['pointKey'], x['pointLabel'], x['directionKey'], x['periodFrom'][:10], None if v is None else float(v),
                             x['unit'], x.get('flowStatus'), x.get('lastUpdateDateTime')))
        d = e + dt.timedelta(days=1)
    if not rows:
        return '0 ENTSOG rows loaded'
    session.create_dataframe(rows, schema=SCHEMA) \
        .write.mode('overwrite').save_as_table('REN_INSIGHTS.RAW.REN_ENTSOG_INBOX', table_type='transient')
    session.sql("""
        merge into REN_INSIGHTS.RAW.REN_ENTSOG t
        using (select INDICATOR, POINT_KEY, POINT_LABEL, DIRECTION, to_date(GAS_DAY_TXT) GAS_DAY, VALUE::float VALUE, UNIT, FLOW_STATUS,
                      try_to_timestamp_tz(UPDATED_TXT) UPDATED_AT from REN_INSIGHTS.RAW.REN_ENTSOG_INBOX
               qualify row_number() over (partition by INDICATOR, POINT_KEY, DIRECTION, GAS_DAY_TXT order by UPDATED_TXT desc) = 1) s
        on t.INDICATOR = s.INDICATOR and t.POINT_KEY = s.POINT_KEY and t.DIRECTION = s.DIRECTION and t.GAS_DAY = s.GAS_DAY
        when matched then update set VALUE = s.VALUE, UNIT = s.UNIT, FLOW_STATUS = s.FLOW_STATUS, UPDATED_AT = s.UPDATED_AT, FETCHED_AT = current_timestamp()
        when not matched then insert (INDICATOR, POINT_KEY, POINT_LABEL, DIRECTION, GAS_DAY, VALUE, UNIT, FLOW_STATUS, UPDATED_AT, FETCHED_AT)
          values (s.INDICATOR, s.POINT_KEY, s.POINT_LABEL, s.DIRECTION, s.GAS_DAY, s.VALUE, s.UNIT, s.FLOW_STATUS, s.UPDATED_AT, current_timestamp())
    """).collect()
    return f'{len(rows)} ENTSOG rows loaded'
$$;

-- MIBGAS publishes one Excel file per year with every trade and the imbalance prices. Only the Portuguese zone (VTP)
-- is kept; the daily task reloads the current year's file.
create or replace procedure REN_LOAD_MIBGAS(START_YEAR int, END_YEAR int)
returns string
language python
runtime_version = '3.11'
packages = ('snowflake-snowpark-python', 'requests', 'openpyxl')
handler = 'run'
external_access_integrations = (REN_DATAHUB_EAI)
comment = 'Loads the Portuguese zone of the MIBGAS yearly data files: trades (sheet Trading Data PVB&VTP) and imbalance prices'
as
$$
import io

import openpyxl
import requests
from snowflake.snowpark.types import DoubleType, StringType, StructField, StructType

TRADE_COLS = ['TRADING_DAY', 'PRODUCT', 'PLACE', 'AREA', 'FIRST_DAY', 'LAST_DAY', 'REFERENCE_PRICE', 'AUCTION_PRICE', 'LAST_PRICE', 'MAX_PRICE',
              'MIN_PRICE', 'AUCTION_VOLUME_MWH', 'OTC_VOLUME_MWH', 'VOLUME_MWH']
IMB_COLS = ['DAY', 'ZONE', 'WEIGHTED_AVERAGE_PRICE', 'TSO_HIGHEST_PURCHASE_PRICE', 'TSO_LOWEST_SALE_PRICE', 'MARGINAL_PURCHASE_PRICE',
            'MARGINAL_SALES_PRICE', 'INTRADAY_REFERENCE_PRICE']


def schema(cols, text):
    return StructType([StructField(c, StringType() if c in text else DoubleType()) for c in cols])


def day(v):
    return v.date().isoformat() if hasattr(v, 'date') else None


def num(v):
    return float(v) if isinstance(v, (int, float)) else None


# The files change their columns from year to year ("Daily Reference Price" in 2022, "Reference Price" later; an OTC
# column only since 2023), so each field is found by its header, never by its position.
TRADE_FIELDS = [
    ('TRADING_DAY', lambda h: h.startswith('trading day')), ('PRODUCT', lambda h: h == 'product'),
    ('PLACE', lambda h: h.startswith('place of delivery')), ('AREA', lambda h: h == 'area'),
    ('FIRST_DAY', lambda h: h.startswith('first day')), ('LAST_DAY', lambda h: h.startswith('last day')),
    ('REFERENCE_PRICE', lambda h: 'reference price' in h), ('AUCTION_PRICE', lambda h: 'auction price' in h),
    ('LAST_PRICE', lambda h: h.startswith('last') and 'price' in h and 'delivery' not in h),
    ('MAX_PRICE', lambda h: h.startswith('maximum')), ('MIN_PRICE', lambda h: h.startswith('minimum')),
    ('AUCTION_VOLUME_MWH', lambda h: h.startswith('auction volume')), ('OTC_VOLUME_MWH', lambda h: h.startswith('otc volume')),
    ('VOLUME_MWH', lambda h: 'volume traded' in h and not h.startswith('auction')),
]
IMB_FIELDS = [
    ('DAY', lambda h: h == 'date'), ('ZONE', lambda h: h == 'zone'),
    ('WEIGHTED_AVERAGE_PRICE', lambda h: h.startswith('weighted average price')),
    ('TSO_HIGHEST_PURCHASE_PRICE', lambda h: h.startswith('tso highest purchase')), ('TSO_LOWEST_SALE_PRICE', lambda h: h.startswith('tso lowest sale')),
    ('MARGINAL_PURCHASE_PRICE', lambda h: h.startswith('marginal purchase')), ('MARGINAL_SALES_PRICE', lambda h: h.startswith('marginal sale')),
    ('INTRADAY_REFERENCE_PRICE', lambda h: 'reference price for intraday' in h),
]


def columns(header, fields):
    names = [' '.join(str(h or '').replace('\xa0', ' ').lower().split()) for h in header]
    used, out = set(), []
    for _, match in fields:
        i = next((i for i, h in enumerate(names) if i not in used and h and match(h)), None)
        if i is not None:
            used.add(i)
        out.append(i)
    return out


def pick(row, idx, kinds):
    vals = []
    for i, k in zip(idx, kinds):
        v = row[i] if i is not None and i < len(row) else None
        vals.append(day(v) if k == 'd' else num(v) if k == 'n' else v)
    return tuple(vals)


def run(session, start_year, end_year):
    trades, imb = [], []
    tkinds = ['d', 's', 's', 's', 'd', 'd'] + ['n'] * 8
    ikinds = ['d', 's'] + ['n'] * 6
    for y in range(start_year, end_year + 1):
        r = requests.get(f'https://www.mibgas.es/en/file-access/MIBGAS_Data_{y}.xlsx', params={'path': f'AGNO_{y}/XLS'}, timeout=180)
        if r.status_code != 200 or not r.content.startswith(b'PK'):
            continue
        wb = openpyxl.load_workbook(io.BytesIO(r.content), read_only=True, data_only=True)
        if 'Trading Data PVB&VTP' in wb.sheetnames:
            rows = wb['Trading Data PVB&VTP'].iter_rows(max_col=24, values_only=True)
            idx = columns(next(rows), TRADE_FIELDS)
            for x in rows:
                t = pick(x, idx, tkinds)
                if t[3] == 'PT' and t[1]:
                    trades.append(t)
        if 'Prices PVB&VTP Imbalances Rates' in wb.sheetnames:
            rows = wb['Prices PVB&VTP Imbalances Rates'].iter_rows(max_col=12, values_only=True)
            idx = columns(next(rows), IMB_FIELDS)
            for x in rows:
                t = pick(x, idx, ikinds)
                if t[1] == 'PT' and t[0]:
                    imb.append(t)
    if trades:
        session.create_dataframe(trades, schema=schema(TRADE_COLS, TRADE_COLS[:6])) \
            .write.mode('overwrite').save_as_table('REN_INSIGHTS.RAW.REN_MIBGAS_TRADES_INBOX', table_type='transient')
        session.sql("""
            merge into REN_INSIGHTS.RAW.REN_MIBGAS_TRADES t
            using (select to_date(TRADING_DAY) TRADING_DAY, PRODUCT, PLACE, AREA, to_date(FIRST_DAY) FIRST_DAY, to_date(LAST_DAY) LAST_DAY,
                          REFERENCE_PRICE, AUCTION_PRICE, LAST_PRICE, MAX_PRICE, MIN_PRICE, AUCTION_VOLUME_MWH, OTC_VOLUME_MWH, VOLUME_MWH
                   from REN_INSIGHTS.RAW.REN_MIBGAS_TRADES_INBOX
                   qualify row_number() over (partition by TRADING_DAY, PRODUCT order by VOLUME_MWH desc nulls last) = 1) s
            on t.TRADING_DAY = s.TRADING_DAY and t.PRODUCT = s.PRODUCT
            when matched then update set PLACE = s.PLACE, AREA = s.AREA, FIRST_DAY = s.FIRST_DAY, LAST_DAY = s.LAST_DAY, REFERENCE_PRICE = s.REFERENCE_PRICE,
              AUCTION_PRICE = s.AUCTION_PRICE, LAST_PRICE = s.LAST_PRICE, MAX_PRICE = s.MAX_PRICE, MIN_PRICE = s.MIN_PRICE,
              AUCTION_VOLUME_MWH = s.AUCTION_VOLUME_MWH, OTC_VOLUME_MWH = s.OTC_VOLUME_MWH, VOLUME_MWH = s.VOLUME_MWH, FETCHED_AT = current_timestamp()
            when not matched then insert (TRADING_DAY, PRODUCT, PLACE, AREA, FIRST_DAY, LAST_DAY, REFERENCE_PRICE, AUCTION_PRICE, LAST_PRICE, MAX_PRICE,
              MIN_PRICE, AUCTION_VOLUME_MWH, OTC_VOLUME_MWH, VOLUME_MWH, FETCHED_AT)
              values (s.TRADING_DAY, s.PRODUCT, s.PLACE, s.AREA, s.FIRST_DAY, s.LAST_DAY, s.REFERENCE_PRICE, s.AUCTION_PRICE, s.LAST_PRICE, s.MAX_PRICE,
              s.MIN_PRICE, s.AUCTION_VOLUME_MWH, s.OTC_VOLUME_MWH, s.VOLUME_MWH, current_timestamp())
        """).collect()
    if imb:
        session.create_dataframe(imb, schema=schema(IMB_COLS, IMB_COLS[:2])) \
            .write.mode('overwrite').save_as_table('REN_INSIGHTS.RAW.REN_MIBGAS_IMBALANCE_INBOX', table_type='transient')
        session.sql("""
            merge into REN_INSIGHTS.RAW.REN_MIBGAS_IMBALANCE t
            using (select to_date(DAY) DAY, ZONE, WEIGHTED_AVERAGE_PRICE, TSO_HIGHEST_PURCHASE_PRICE, TSO_LOWEST_SALE_PRICE, MARGINAL_PURCHASE_PRICE,
                          MARGINAL_SALES_PRICE, INTRADAY_REFERENCE_PRICE from REN_INSIGHTS.RAW.REN_MIBGAS_IMBALANCE_INBOX
                   qualify row_number() over (partition by DAY, ZONE order by DAY) = 1) s
            on t.DAY = s.DAY and t.ZONE = s.ZONE
            when matched then update set WEIGHTED_AVERAGE_PRICE = s.WEIGHTED_AVERAGE_PRICE, TSO_HIGHEST_PURCHASE_PRICE = s.TSO_HIGHEST_PURCHASE_PRICE,
              TSO_LOWEST_SALE_PRICE = s.TSO_LOWEST_SALE_PRICE, MARGINAL_PURCHASE_PRICE = s.MARGINAL_PURCHASE_PRICE, MARGINAL_SALES_PRICE = s.MARGINAL_SALES_PRICE,
              INTRADAY_REFERENCE_PRICE = s.INTRADAY_REFERENCE_PRICE, FETCHED_AT = current_timestamp()
            when not matched then insert (DAY, ZONE, WEIGHTED_AVERAGE_PRICE, TSO_HIGHEST_PURCHASE_PRICE, TSO_LOWEST_SALE_PRICE, MARGINAL_PURCHASE_PRICE,
              MARGINAL_SALES_PRICE, INTRADAY_REFERENCE_PRICE, FETCHED_AT)
              values (s.DAY, s.ZONE, s.WEIGHTED_AVERAGE_PRICE, s.TSO_HIGHEST_PURCHASE_PRICE, s.TSO_LOWEST_SALE_PRICE, s.MARGINAL_PURCHASE_PRICE,
              s.MARGINAL_SALES_PRICE, s.INTRADAY_REFERENCE_PRICE, current_timestamp())
        """).collect()
    return f'{len(trades)} PT trades and {len(imb)} PT imbalance days loaded'
$$;

-- ---------- Território: open geodata, loaded once per layer and reloaded on demand (call again to refresh a layer) ----------
-- OpenStreetMap through Overpass (ODbL; the public server is often busy, so it retries with a long backoff), DGT's OGC
-- API (CC BY 4.0) and ICNF's burnt areas of each year (WFS, in PT-TM06). Each call replaces the rows of its layer.
create or replace procedure REN_LOAD_OPEN_GEO(LAYER string)
returns string
language python
runtime_version = '3.11'
packages = ('snowflake-snowpark-python', 'requests')
handler = 'run'
external_access_integrations = (REN_DATAHUB_EAI)
comment = 'Loads one open geodata layer into RAW.REN_OPEN_GEO: osm_linhas, osm_gasodutos, osm_subestacoes, dgt_zec, dgt_zpe, dgt_areas_protegidas or icnf_YYYY'
as
$$
import json
import time

import requests
from requests.adapters import HTTPAdapter
from snowflake.snowpark.types import IntegerType, StringType, StructField, StructType
from urllib3.util.retry import Retry

UA = {'User-Agent': 'REN-Insights-open-data-load'}
PT = 'area["ISO3166-1"="PT"]["admin_level"="2"]->.pt;'
KV = '["voltage"~"(^|;)(150000|220000|400000)(;|$)"]'
OSM = {
    'osm_linhas': f'way["power"="line"]{KV}(area.pt);out tags geom;',
    'osm_gasodutos': 'way["man_made"="pipeline"]["substance"~"gas"](area.pt);out tags geom;',
    'osm_subestacoes': f'(node["power"="substation"]{KV}(area.pt);way["power"="substation"]{KV}(area.pt););out tags center;',
}
DGT = {'dgt_zec': 'srup_zec', 'dgt_zpe': 'srup_zpe', 'dgt_areas_protegidas': 'srup_areas_protegidas'}
SCHEMA = StructType([StructField('FEATURE_ID', StringType()), StructField('PROPS', StringType()), StructField('SRID', IntegerType()),
                     StructField('GEOJSON', StringType())])


def overpass(http, q):
    status = None
    for attempt in range(6):
        r = http.post('https://overpass-api.de/api/interpreter', data={'data': '[out:json][timeout:240];' + PT + q}, headers=UA, timeout=330)
        status = r.status_code
        if status == 200 and r.text.lstrip().startswith('{'):
            return r.json()['elements']
        time.sleep(30 * (attempt + 1))
    raise Exception(f'Overpass did not answer (last status {status})')


def osm_rows(elements):
    rows = []
    for e in elements:
        if e['type'] == 'way' and e.get('geometry'):
            geom = {'type': 'LineString', 'coordinates': [[p['lon'], p['lat']] for p in e['geometry']]}
        else:
            c = e.get('center') or {'lat': e.get('lat'), 'lon': e.get('lon')}
            if c.get('lat') is None:
                continue
            geom = {'type': 'Point', 'coordinates': [c['lon'], c['lat']]}
        rows.append((f"{e['type']}/{e['id']}", json.dumps(e.get('tags', {}), ensure_ascii=False), 4326, json.dumps(geom)))
    return rows


def dgt_rows(http, collection):
    rows, offset = [], 0
    while True:
        r = http.get(f'https://ogcapi.dgterritorio.gov.pt/collections/{collection}/items', params={'f': 'json', 'limit': 200, 'offset': offset},
                     headers=UA, timeout=300)
        r.raise_for_status()
        feats = r.json().get('features', [])
        rows += [(str(f.get('id')), json.dumps(f.get('properties', {}), ensure_ascii=False), 4326, json.dumps(f['geometry'])) for f in feats if f.get('geometry')]
        if len(feats) < 200:
            return rows
        offset += 200


def icnf_rows(http, year):
    # The older layers carry only Ano and AreaHaSIG, so there is no key to sort the pages by: the rows loaded must add up
    # to the number the server matches, or the year is not replaced.
    wfs = 'https://si.icnf.pt/geoserverplinia/BDG/areas_ardidas/wfs'
    base = {'service': 'WFS', 'version': '2.0.0', 'request': 'GetFeature', 'typeNames': f'BDG:ardida_{year}'}
    hits = http.get(wfs, headers=UA, timeout=300, params={**base, 'resultType': 'hits'})
    hits.raise_for_status()
    matched = int(hits.text.split('numberMatched="')[1].split('"')[0])
    rows, ids, start = [], set(), 0
    while start < matched:
        r = http.get(wfs, headers=UA, timeout=300, params={**base, 'outputFormat': 'application/json', 'srsName': 'EPSG:3763', 'count': 500, 'startIndex': start})
        r.raise_for_status()
        feats = r.json().get('features', [])
        if not feats:
            break
        for f in feats:
            if f.get('geometry') and str(f.get('id')) not in ids:
                ids.add(str(f.get('id')))
                rows.append((str(f.get('id')), json.dumps(f.get('properties', {}), ensure_ascii=False), 3763, json.dumps(f['geometry'])))
        start += len(feats)
    if len(rows) != matched:
        raise Exception(f'icnf_{year}: {len(rows)} features read, the server matches {matched}')
    return rows


def run(session, layer):
    http = requests.Session()
    http.mount('https://', HTTPAdapter(max_retries=Retry(total=4, backoff_factor=2, status_forcelist=[429, 500, 502, 503, 504])))
    if layer in OSM:
        rows = osm_rows(overpass(http, OSM[layer]))
    elif layer in DGT:
        rows = dgt_rows(http, DGT[layer])
    elif layer.startswith('icnf_') and layer[5:].isdigit():
        rows = icnf_rows(http, int(layer[5:]))
    else:
        return f'unknown layer {layer}'
    if not rows:
        return f'{layer}: nothing loaded, the layer keeps its rows'
    session.create_dataframe(rows, schema=SCHEMA).write.mode('overwrite').save_as_table('REN_INSIGHTS.RAW.REN_OPEN_GEO_INBOX', table_type='transient')
    session.sql('delete from REN_INSIGHTS.RAW.REN_OPEN_GEO where LAYER = ?', params=[layer]).collect()
    session.sql("""insert into REN_INSIGHTS.RAW.REN_OPEN_GEO (LAYER, FEATURE_ID, PROPS, SRID, GEOJSON, FETCHED_AT)
                   select ?, FEATURE_ID, parse_json(PROPS), SRID, GEOJSON, current_timestamp() from REN_INSIGHTS.RAW.REN_OPEN_GEO_INBOX""", params=[layer]).collect()
    return f'{layer}: {len(rows)} features loaded'
$$;

-- Open-Meteo's archive at each RNT substation mapped in OpenStreetMap (osm_subestacoes): the daily maximum wind gust and
-- temperature, for the storms and heat of the Tempestades e clima page.
create or replace procedure REN_LOAD_WEATHER_POINTS(START_DATE date, END_DATE date)
returns string
language python
runtime_version = '3.11'
packages = ('snowflake-snowpark-python', 'requests')
handler = 'run'
external_access_integrations = (REN_DATAHUB_EAI)
comment = 'Loads Open-Meteo daily maximum gusts and temperatures at the RNT substations into RAW.REN_WEATHER_POINTS'
as
$$
import time

import requests
from requests.adapters import HTTPAdapter
from snowflake.snowpark.types import DoubleType, StringType, StructField, StructType
from urllib3.util.retry import Retry

SCHEMA = StructType([StructField('POINT_ID', StringType()), StructField('NAME', StringType()), StructField('LAT', DoubleType()), StructField('LON', DoubleType()),
                     StructField('DAY_TXT', StringType()), StructField('GUST_MAX_KMH', DoubleType()), StructField('TMAX', DoubleType())])


def run(session, start_date, end_date):
    pts = session.sql("""select FEATURE_ID, coalesce(PROPS:name::string, PROPS:"name:pt"::string, FEATURE_ID),
                                parse_json(GEOJSON):coordinates[1]::float, parse_json(GEOJSON):coordinates[0]::float
                         from REN_INSIGHTS.RAW.REN_OPEN_GEO where LAYER = 'osm_subestacoes'
                           and (PROPS:operator::string ilike '%REN%' or PROPS:operator is null)""").collect()
    http = requests.Session()
    http.mount('https://', HTTPAdapter(max_retries=Retry(total=5, backoff_factor=3, status_forcelist=[429, 500, 502, 503, 504])))
    rows = []
    for i in range(0, len(pts), 10):
        chunk = pts[i:i + 10]
        r = http.get('https://archive-api.open-meteo.com/v1/archive', timeout=300, params={
            'latitude': ','.join(f'{p[2]:.4f}' for p in chunk), 'longitude': ','.join(f'{p[3]:.4f}' for p in chunk),
            'start_date': start_date.isoformat(), 'end_date': end_date.isoformat(), 'daily': 'wind_gusts_10m_max,temperature_2m_max', 'timezone': 'Europe/Lisbon'})
        r.raise_for_status()
        data = r.json()
        for p, d in zip(chunk, data if isinstance(data, list) else [data]):
            daily = d['daily']
            rows += [(p[0], p[1], p[2], p[3], day, g, t) for day, g, t in zip(daily['time'], daily['wind_gusts_10m_max'], daily['temperature_2m_max'])]
        time.sleep(2)
    if not rows:
        return '0 points loaded'
    session.create_dataframe(rows, schema=SCHEMA).write.mode('overwrite').save_as_table('REN_INSIGHTS.RAW.REN_WEATHER_POINTS_INBOX', table_type='transient')
    session.sql("""delete from REN_INSIGHTS.RAW.REN_WEATHER_POINTS where DAY between ? and ?""", params=[start_date, end_date]).collect()
    session.sql("""insert into REN_INSIGHTS.RAW.REN_WEATHER_POINTS (POINT_ID, NAME, LAT, LON, DAY, GUST_MAX_KMH, TMAX, FETCHED_AT)
                   select POINT_ID, NAME, LAT, LON, to_date(DAY_TXT), GUST_MAX_KMH, TMAX, current_timestamp() from REN_INSIGHTS.RAW.REN_WEATHER_POINTS_INBOX""").collect()
    return f'{len(pts)} substations, {len(rows)} days loaded'
$$;
