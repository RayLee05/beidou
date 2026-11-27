#!/usr/bin/env bash
set -eo pipefail

STAGE="$1"
SCRIPT="$2"
CORES="${3:-8}"

PD_ROOT="/temp2/proj/zyf/beidou/physical_design"
source /etc/profile
module load synopsys/icc/O-2018.06-SP5
export SNPSLMD_LICENSE_FILE="27020@10.10.10.6:${SNPSLMD_LICENSE_FILE:-}"
export BDS_CORES="$CORES"

cd "$PD_ROOT"
mkdir -p "$PD_ROOT/logs" "$PD_ROOT/reports/$STAGE"

echo "[START] stage=$STAGE host=$(hostname) cores=$CORES time=$(date -Is)"
/usr/bin/time -v icc_shell -64bit -f "$PD_ROOT/scripts/$SCRIPT" < /dev/null > "$PD_ROOT/logs/${STAGE}.log" 2>&1 || true

grep -E "STAGE_COMPLETE|Error:|FATAL:" "$PD_ROOT/logs/${STAGE}.log" | tail -n 30 || true
if ! grep -q "STAGE_COMPLETE $STAGE" "$PD_ROOT/logs/${STAGE}.log"; then
    echo "[FAILED] stage=$STAGE did not reach STAGE_COMPLETE; see logs/${STAGE}.log"
    tail -n 40 "$PD_ROOT/logs/${STAGE}.log"
    exit 1
fi
echo "[DONE] stage=$STAGE time=$(date -Is)"
