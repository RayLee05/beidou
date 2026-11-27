#!/usr/bin/env bash
# Wait for CTS LSF job + STAGE_COMPLETE, then submit Route.
set -eo pipefail

PD_ROOT="/temp2/proj/zyf/beidou/physical_design"
CTS_JOB="${1:-406307}"
ROUTE_CORES="${2:-16}"
ROUTE_MEM="${3:-131072}"
LOG="$PD_ROOT/logs/watch_cts_then_route.log"

exec >>"$LOG" 2>&1
echo "[$(date -Is)] watch start cts_job=$CTS_JOB"

while true; do
  if grep -q "STAGE_COMPLETE cts" "$PD_ROOT/logs/cts.log" 2>/dev/null; then
    echo "[$(date -Is)] STAGE_COMPLETE cts seen"
    break
  fi

  stat=$(bjobs -noheader "$CTS_JOB" 2>/dev/null | awk '{print $3}' || true)
  if [[ -n "$stat" ]]; then
    echo "[$(date -Is)] job $CTS_JOB stat=$stat"
    if [[ "$stat" == "EXIT" ]]; then
      echo "[$(date -Is)] job exited before STAGE_COMPLETE"
      tail -n 50 "$PD_ROOT/logs/cts.log" || true
      exit 1
    fi
  else
    echo "[$(date -Is)] job $CTS_JOB no longer in queue; checking log"
    if ! grep -q "STAGE_COMPLETE cts" "$PD_ROOT/logs/cts.log" 2>/dev/null; then
      tail -n 50 "$PD_ROOT/logs/cts.log" || true
      exit 1
    fi
    break
  fi
  sleep 120
done

echo "[$(date -Is)] submitting route cores=$ROUTE_CORES mem=$ROUTE_MEM"
bash "$PD_ROOT/scripts/submit_icc_stage.sh" route 05_route.tcl "$ROUTE_CORES" "$ROUTE_MEM"
echo "[$(date -Is)] route submitted OK"