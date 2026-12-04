#!/usr/bin/env bash
set -eo pipefail
PD=/temp2/proj/zyf/beidou/physical_design
STAGE="${1:-floorplan}"
export DISPLAY="${DISPLAY:-:39}"
export POST_VIEW_STAGE="$STAGE"
export SNPSLMD_LICENSE_FILE="27020@10.10.10.6:${SNPSLMD_LICENSE_FILE:-}"
source /etc/profile
source /app/c7/modules/init/bash
module load synopsys/icc/O-2018.06-SP5
cd "$PD"
# One cell per ICC session; run this script three times (or use launch_viewer_all.sh) for floorplan/place/cts in parallel.
exec icc_shell -64bit -gui -f "$PD/scripts/view_layout.tcl" >>"$PD/logs/view_${STAGE}_gui.log" 2>&1