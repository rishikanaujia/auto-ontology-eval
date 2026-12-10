#!/usr/bin/env bash
# 25 targeted questions. Compile with Haiku via the gateway (.env.haiku);
# both question runs on local qwen3-ao32k-t0:8b (temperature 0, seed 42), from .env.
set -uo pipefail
cd "$(dirname "$0")"
PY=.venv/bin/python
DBS="debit_card_specializing card_games california_schools student_club superhero financial thrombosis_prediction european_football_2 codebase_community"
CS=$(grep '^CONNECTION_STRINGS=' .env | cut -d= -f2- | tr ',' '\n' | grep -E "/($(echo $DBS | tr ' ' '|'))/" | paste -sd, -)
echo "[$(date +%T)] compile $(echo "$CS" | tr ',' '\n' | wc -l | tr -d ' ') dbs"
( set -a; . ./.env.haiku; set +a; CONNECTION_STRINGS="$CS" $PY main.py --database-name bird --skip-eval ) > sv25_compile.log 2>&1 || { echo "compile failed"; exit 1; }
if grep -q -E 'placeholder Term|Compilation complete — 0 table' sv25_compile.log; then
  echo "compile left placeholders or processed no tables:"; grep -E 'placeholder Term|Compilation complete — 0 table' sv25_compile.log | cut -c1-200; exit 1
fi
echo "[$(date +%T)] compiled; stored values per db:"
PW=$(grep '^POSTGRES_PASSWORD=' .env | cut -d= -f2-)
docker exec -e PGPASSWORD="$PW" ao-eval-sv-postgres psql -U postgres -d auto_ontology -tAc "select count(distinct column_id), count(*) from catalog_column_value"
rm -rf runs/sv25-off runs/sv25-on
echo "[$(date +%T)] off"
TEXT_TO_SQL_REACT_STORED_VALUES=false $PY main.py --database-name bird --skip-ingest --skip-semantic --eval-workers 1 --run-dir runs/sv25-off > sv25_off.log 2>&1; echo "off exit $?"
mkdir -p runs/sv25-on/control && cp runs/sv25-off/control/* runs/sv25-on/control/ 2>/dev/null
echo "[$(date +%T)] on"
TEXT_TO_SQL_REACT_STORED_VALUES=true $PY main.py --database-name bird --skip-ingest --skip-semantic --eval-workers 1 --run-dir runs/sv25-on --reuse-control > sv25_on.log 2>&1; echo "on exit $?"
echo "[$(date +%T)] compare"
$PY -m auto_ontology_eval.gym.compare --control runs/sv25-off/treatment/bird.jsonl --control-name values-off --treatment runs/sv25-on/treatment/bird.jsonl --treatment-name values-on
