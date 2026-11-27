#!/usr/bin/env bash
set -eo pipefail

STAGE="$1"
SCRIPT="$2"
CORES="${3:-8}"
MEM_MB="${4:-65536}"

PD_ROOT="/temp2/proj/zyf/beidou/physical_design"
bsub -Ip -q normal -n "$CORES" -R "span[hosts=1] rusage[mem=${MEM_MB}]" bash "$PD_ROOT/scripts/icc_worker.sh" "$STAGE" "$SCRIPT" "$CORES"
