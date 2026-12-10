#!/usr/bin/env bash
# Database-wide stored-value lookup (fork commit c43a4a24) on the same 25
# questions, catalog and control; compared with runs/sv25-on (PR head 240aeff3).
set -uo pipefail
cd "$(dirname "$0")"
PY=.venv/bin/python
export SV_ROUTED_READ_TIMEOUT_S=600
rm -rf runs/sv25-dbwide; mkdir -p runs/sv25-dbwide/control && cp -r runs/sv25-off-t60/control/* runs/sv25-dbwide/control/
echo "[$(date +%T)] dbwide"
TEXT_TO_SQL_REACT_STORED_VALUES=true TEXT_TO_SQL_REACT_STORED_VALUES_DATABASE_WIDE=true $PY main.py --database-name bird --skip-ingest --skip-semantic --eval-workers 1 --run-dir runs/sv25-dbwide --reuse-control > sv25_dbwide.log 2>&1; echo "dbwide exit $?"
echo "[$(date +%T)] compare"
$PY -m auto_ontology_eval.gym.compare --control runs/sv25-on/treatment/bird.jsonl --control-name values-on --treatment runs/sv25-dbwide/treatment/bird.jsonl --treatment-name db-wide
$PY -m auto_ontology_eval.gym.compare --control runs/sv25-off/treatment/bird.jsonl --control-name values-off --treatment runs/sv25-dbwide/treatment/bird.jsonl --treatment-name db-wide
