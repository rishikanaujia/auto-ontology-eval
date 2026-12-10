#!/usr/bin/env bash
# Database-wide stored-value lookup (fork commit 4ff02cae) on the same 25
# questions, catalog and control; compared with runs/sv25-on (PR head 240aeff3).
set -uo pipefail
cd "$(dirname "$0")"
PY=.venv/bin/python
export SV_ROUTED_READ_TIMEOUT_S=600
rm -rf runs/sv25-ranked; mkdir -p runs/sv25-ranked/control && cp -r runs/sv25-off-t60/control/* runs/sv25-ranked/control/ && rm -f runs/sv25-ranked/control/bird.jsonl.tasks.sha256
echo "[$(date +%T)] ranked"
TEXT_TO_SQL_REACT_STORED_VALUES=true TEXT_TO_SQL_REACT_STORED_VALUES_DATABASE_WIDE=true $PY main.py --database-name bird --skip-ingest --skip-semantic --eval-workers 1 --run-dir runs/sv25-ranked --reuse-control > sv25_ranked.log 2>&1; echo "ranked exit $?"
echo "[$(date +%T)] compare"
$PY -m auto_ontology_eval.gym.compare --control runs/sv25-dbwide/treatment/bird.jsonl --control-name db-wide --treatment runs/sv25-ranked/treatment/bird.jsonl --treatment-name ranked
$PY -m auto_ontology_eval.gym.compare --control runs/sv25-off/treatment/bird.jsonl --control-name values-off --treatment runs/sv25-ranked/treatment/bird.jsonl --treatment-name ranked
