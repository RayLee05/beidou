#!/usr/bin/env bash
# Open final routed design (group util80 route:1) in ICC GUI — full metal visible.
set -eo pipefail
PD=/temp2/proj/zyf/beidou/physical_design
export DISPLAY="${DISPLAY:-:39}"
export SNPSLMD_LICENSE_FILE="27020@10.10.10.6:${SNPSLMD_LICENSE_FILE:-}"
source /etc/profile
source /app/c7/modules/init/bash
module load synopsys/icc/O-2018.06-SP5
cd "$PD"
exec icc_shell -64bit -gui -f "$PD/scripts/view_route_final.tcl" >>"$PD/logs/view_route_gui.log" 2>&1