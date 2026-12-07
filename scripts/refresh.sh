#!/usr/bin/env bash
# Rebuilds REN Insights end to end on Snowflake and exports the portal data:
#   load the last days from the REN Data Hub (API and site exports), Open-Meteo, ENTSOG and MIBGAS, rebuild CORE and
#   the area tables, retrain the Snowflake ML models,
#   re-run the agents, rewrite the Cortex AI briefs, re-record the Cortex Agent answers, export and check.
# Usage: scripts/refresh.sh [connection]            (default SFSEEUROPE-PJOSE_AWS3)
#        SKIP_ML=1 scripts/refresh.sh               reuse the trained models (the ML step takes about 15 minutes)
#        EXPORT_ONLY=1 scripts/refresh.sh           only export and check what is already in Snowflake
set -euo pipefail
cd "$(dirname "$0")/.."
CONN="${1:-SFSEEUROPE-PJOSE_AWS3}"
OUT="$(mktemp -d)"
run() { echo "== $1"; snow sql -c "$CONN" --enable-templating NONE -f "$1" > "$OUT/log.txt" 2>&1 || { tail -30 "$OUT/log.txt"; exit 1; }; }
q() { snow sql -c "$CONN" --enable-templating NONE --format json -q "$1"; }

if [ -z "${EXPORT_ONLY:-}" ]; then
  echo "== loading the last 10 days"
  q "call REN_INSIGHTS.RAW.REN_LOAD_DATAHUB(dateadd(day, -10, current_date()), dateadd(day, -1, current_date()))" > /dev/null
  q "call REN_INSIGHTS.RAW.REN_LOAD_WEATHER(dateadd(day, -10, current_date()), dateadd(day, -1, current_date()))" > /dev/null
  q "call REN_INSIGHTS.RAW.REN_LOAD_DATAHUB_EXPORTS(dateadd(day, -10, current_date()), dateadd(day, -1, current_date()))" > /dev/null
  q "call REN_INSIGHTS.RAW.REN_LOAD_ENTSOG(dateadd(day, -30, current_date()), dateadd(day, -1, current_date()))" > /dev/null
  q "call REN_INSIGHTS.RAW.REN_LOAD_MIBGAS(year(dateadd(day, -10, current_date())), year(current_date()))" > /dev/null
  run snowflake/03_core.sql
  run snowflake/10_eletricidade.sql
  run snowflake/11_rede.sql
  run snowflake/12_gas.sql
  run snowflake/13_ativos.sql
  run snowflake/14_empresa.sql
  [ -n "${SKIP_ML:-}" ] || run snowflake/04_ml.sql
  run snowflake/05_alerts.sql
  run snowflake/06_ai.sql
  run snowflake/07_agent_qa.sql
  run snowflake/08_export.sql
fi

echo "== exporting"
q "select DOC from REN_INSIGHTS.AI.REN_EXPORT_DOC" > "$OUT/doc.json"
q "select ROUTE, ORD, CHART, QUESTION, RESPONSE, ANSWERED_AT from REN_INSIGHTS.AI.REN_EXPORT_QA" > "$OUT/qa.json"
q "select NAME, DOC from REN_INSIGHTS.AI.REN_EXPORT_PAGES" > "$OUT/pages.json"
node scripts/export.mjs --doc "$OUT/doc.json" --qa "$OUT/qa.json" --pages "$OUT/pages.json"
rm -rf "$OUT"
