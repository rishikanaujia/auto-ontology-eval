#!/usr/bin/env bash
# Stored-values A/B for NVIDIA/auto-ontology#869 on BIRD Mini-Dev.
#
# Same PR code (rishikanaujia/auto-ontology@240aeff3), same compiled catalog,
# same model; the only difference between the two treatment runs is
# TEXT_TO_SQL_REACT_STORED_VALUES. The schema-only control runs once and is
# reused.
#
# Note: the flag gates the STORED VALUES block in retrieve only. The PR's
# word lookup in the empty-result check is on in both runs, so this measures
# the retrieve half of the PR.
#
# Usage:
#   ./sv_ab.sh compile          # ingest + compile (LLM calls), then count stored values
#   ./sv_ab.sh off  [LIMIT]     # control + treatment with stored values OFF
#   ./sv_ab.sh on   [LIMIT]     # treatment with stored values ON (reuses control)
#   ./sv_ab.sh compare          # OFF vs ON, plus each vs control
# Set WORKERS (default 3) to the gateway's rate limit.
set -euo pipefail
cd "$(dirname "$0")"

PY=.venv/bin/python
WORKERS="${WORKERS:-3}"
stage="${1:?compile|off|on|compare}"
limit_args=()
[[ -n "${2:-}" ]] && limit_args=(--limit "$2")

case "$stage" in
  compile)
    "$PY" main.py --database-name bird --skip-eval
    PW=$(grep '^POSTGRES_PASSWORD=' .env | cut -d= -f2-)
    docker exec -e PGPASSWORD="$PW" ao-eval-sv-postgres psql -U postgres -d auto_ontology -c \
      "select count(distinct column_id) as columns_with_values, count(*) as stored_values from catalog_column_value;"
    ;;
  off)
    TEXT_TO_SQL_REACT_STORED_VALUES=false "$PY" main.py --database-name bird \
      --skip-ingest --skip-semantic --eval-workers "$WORKERS" \
      --run-dir runs/sv-off "${limit_args[@]}"
    ;;
  on)
    mkdir -p runs/sv-on/control
    cp -n runs/sv-off/control/* runs/sv-on/control/ 2>/dev/null || true
    TEXT_TO_SQL_REACT_STORED_VALUES=true "$PY" main.py --database-name bird \
      --skip-ingest --skip-semantic --eval-workers "$WORKERS" \
      --run-dir runs/sv-on --reuse-control "${limit_args[@]}"
    ;;
  compare)
    echo "=== stored values OFF vs ON ==="
    "$PY" -m auto_ontology_eval.gym.compare \
      --control runs/sv-off/treatment/bird.jsonl --control-name values-off \
      --treatment runs/sv-on/treatment/bird.jsonl --treatment-name values-on
    ;;
  *) echo "unknown stage: $stage" >&2; exit 1 ;;
esac
