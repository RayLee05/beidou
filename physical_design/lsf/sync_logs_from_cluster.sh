#!/usr/bin/env bash
# Mirror important ICC/STA logs from cluster into physical_design/evidence/logs/
set -eo pipefail

REMOTE="${REMOTE:-vnc.buptic.top}"
PD="/temp2/proj/zyf/beidou/physical_design"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/evidence/logs"
mkdir -p "$DEST"

FULL=(
  init.log floorplan.log place.log cts.log
  watch_cts_then_route.log
  route_medium_aborted_20261126.log
  route_high_effort_aborted_20261124.log
  route.bsub.out route.bsub.err
  place.bsub.out cts.bsub.out
  sta_ss.log
  capture_floorplan.log
)

for f in "${FULL[@]}"; do
  scp "${REMOTE}:${PD}/logs/${f}" "$DEST/" 2>/dev/null || echo "WARN: missing ${f}" >&2
done

# 00b_strip DC log is ~100MB+; keep grep summary + tail only
ssh "$REMOTE" "grep -E 'DC_STRIP_COMPLETE|Removed |^Error:|^FATAL:|Elapsed|Maximum resident' ${PD}/logs/00b_strip_del250_dc.log | tail -n 80; echo '---TAIL---'; tail -n 120 ${PD}/logs/00b_strip_del250_dc.log" \
  > "$DEST/00b_strip_del250_dc_excerpt.log"

# route.log / route_low are ~180MB; keep tail for abort diagnosis
ssh "$REMOTE" "tail -n 4000 ${PD}/logs/route_low_aborted_20261129.log" \
  > "$DEST/route_low_aborted_20261129_tail4000.log"
ssh "$REMOTE" "grep -E 'STAGE_COMPLETE|Error:|FATAL:|route_opt|CPU time' ${PD}/logs/route.log | tail -n 200" \
  > "$DEST/route_progress_grep.log"

echo "Synced ICC evidence logs -> $DEST"
ls -la "$DEST"