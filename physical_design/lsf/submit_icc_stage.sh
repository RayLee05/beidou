#!/usr/bin/env bash
# Non-interactive LSF submit (no bsub -Ip). Usage:
#   submit_icc_stage.sh <stage> <script.tcl> [cores] [mem_mb]
set -eo pipefail

STAGE="$1"
SCRIPT="$2"
CORES="${3:-16}"
MEM_MB="${4:-131072}"

PD_ROOT="/temp2/proj/zyf/beidou/physical_design"
mkdir -p "$PD_ROOT/logs"

bsub -q normal -J "bds_${STAGE}" -n "$CORES" \
    -R "span[hosts=1] rusage[mem=${MEM_MB}]" \
    -o "$PD_ROOT/logs/${STAGE}.bsub.out" \
    -e "$PD_ROOT/logs/${STAGE}.bsub.err" \
    bash "$PD_ROOT/scripts/icc_worker.sh" "$STAGE" "$SCRIPT" "$CORES"