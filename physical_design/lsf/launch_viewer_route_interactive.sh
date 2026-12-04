#!/usr/bin/env bash
# Run IN VNC terminal (needs TTY for bsub -I). Best zoom/pan experience on compute node.
# Usage: export DISPLAY=:39; bash scripts/launch_viewer_route_interactive.sh
set -eo pipefail

PD=/temp2/proj/zyf/beidou/physical_design
export DISPLAY="${DISPLAY:-:39}"
case "$DISPLAY" in
    unix:*) export DISPLAY="$(hostname -f):${DISPLAY#unix:}" ;;
    :*) export DISPLAY="$(hostname -f):${DISPLAY}" ;;
esac

export SNPSLMD_LICENSE_FILE="27020@10.10.10.6:${SNPSLMD_LICENSE_FILE:-}"
source /etc/profile
source /app/c7/modules/init/bash
module load synopsys/icc/O-2018.06-SP5

echo "DISPLAY=$DISPLAY (submit with bsub -I to cs node; keep this terminal open)"
cd "$PD"
exec bsub -I -q interactive -J zyf_route_view -n 2 \
    -R 'span[hosts=1] rusage[mem=32000]' \
    icc_shell -64bit -gui -f "$PD/scripts/view_route_final.tcl"