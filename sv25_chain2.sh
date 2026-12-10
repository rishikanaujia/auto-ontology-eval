#!/usr/bin/env bash
# Rerun both arms with a 600 s read timeout on routed agent calls (the 60 s
# ChatNVIDIA default made most first runs give up). Reuses the compiled catalog
# and the finished schema-only control from runs/sv25-off-t60.
set -uo pipefail
cd "$(dirname "$0")"
PY=.venv/bin/python
export SV_ROUTED_READ_TIMEOUT_S=600
for arm in off on; do
  flag=$([ $arm = on ] && echo true || echo false)
  rm -rf runs/sv25-$arm; mkdir -p runs/sv25-$arm/control && cp -r runs/sv25-off-t60/control/* runs/sv25-$arm/control/
  echo "[$(date +%T)] $arm"
  TEXT_TO_SQL_REACT_STORED_VALUES=$flag $PY main.py --database-name bird --skip-ingest --skip-semantic --eval-workers 1 --run-dir runs/sv25-$arm --reuse-control > sv25_$arm.log 2>&1; echo "$arm exit $?"
done
echo "[$(date +%T)] compare"
$PY -m auto_ontology_eval.gym.compare --control runs/sv25-off/treatment/bird.jsonl --control-name values-off --treatment runs/sv25-on/treatment/bird.jsonl --treatment-name values-on
