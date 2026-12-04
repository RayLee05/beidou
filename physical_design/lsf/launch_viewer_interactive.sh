#!/usr/bin/env bash
# Your own MW checkpoints — run inside VNC terminal (bsub -I, interactive zoom/pan).
# Usage: export DISPLAY=:39; bash scripts/launch_viewer_interactive.sh [floorplan|place|cts|init]
set -eo pipefail

PD=/temp2/proj/zyf/beidou/physical_design
STAGE="${1:-floorplan}"
export POST_VIEW_STAGE="$STAGE"
export DISPLAY="${DISPLAY:-:39}"
case "$DISPLAY" in
    unix:*) export DISPLAY="$(hostname -f):${DISPLAY#unix:}" ;;
    :*) export DISPLAY="$(hostname -f):${DISPLAY}" ;;
esac

export SNPSLMD_LICENSE_FILE="27020@10.10.10.6:${SNPSLMD_LICENSE_FILE:-}"
source /etc/profile
source /app/c7/modules/init/bash
module load synopsys/icc/O-2018.06-SP5

echo "Own design viewer stage=$STAGE DISPLAY=$DISPLAY (keep terminal open)"
cd "$PD"
exec bsub -I -q interactive -J "zyf_${STAGE}_view" -n 2 \
    -R 'span[hosts=1] rusage[mem=16000]' \
    icc_shell -64bit -gui -f "$PD/scripts/view_layout.tcl"