#!/usr/bin/env bash
# Sync LSF ICC flow scripts from local repo to cluster (run from Git Bash / WSL).
set -eo pipefail

REMOTE="vnc.buptic.top"
DEST="/temp2/proj/zyf/beidou/physical_design/scripts"
SRC="$(cd "$(dirname "$0")" && pwd)"

FILES=(
    00_common.tcl 00b_strip_del250_dc.tcl apply_core_limits.tcl
    fanout_fix.tcl route_hold_settle.tcl
    01_init.tcl 02_floorplan.tcl 03_place.tcl 04_cts.tcl 05_route.tcl
    06_extract.tcl 08_gds_export.tcl run_sta.tcl clean_postroute_sdc.py
    merge_vendor_gds.py capture_screenshots.tcl capture_floorplan.sh
    view_layout.tcl view_layout.sh launch_viewer.sh launch_viewer_all.sh
    setup_workspace.py icc_worker.sh run_icc_stage.sh submit_icc_stage.sh
    run_init_and_floorplan.sh
)

scp "${FILES[@]/#/$SRC/}" "${REMOTE}:${DEST}/"
echo "Synced ${#FILES[@]} files -> ${REMOTE}:${DEST}/"