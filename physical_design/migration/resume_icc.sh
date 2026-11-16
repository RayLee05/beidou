#!/bin/bash
set -euo pipefail
PACKAGE_DIR=$(cd "$(dirname "$0")" && pwd)
TARGET_DIR=${1:-$HOME/beidou_local_20261116}
test -r "$TARGET_DIR/checkpoint/work.mw/lib"
command -v icc_shell >/dev/null || { echo 'icc_shell is unavailable. ICC Milkyway checkpoints require ICC; Innovus needs a separate TSMC28 import flow.' >&2;exit 2; }
RUN_DIR="$TARGET_DIR/runs/initial_placement_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$RUN_DIR/scripts" "$RUN_DIR/input" "$RUN_DIR/logs" "$RUN_DIR/reports"
cp -a "$TARGET_DIR/checkpoint/work.mw" "$RUN_DIR/work.mw"
cp -a "$TARGET_DIR/checkpoint/techgen" "$RUN_DIR/techgen"
cp "$TARGET_DIR/project/physical_design/scripts/"*.tcl "$RUN_DIR/scripts/"
cp "$TARGET_DIR/project/physical_design/input/final.sdc" "$RUN_DIR/input/final.sdc"
export PD_PDK_ROOT="$TARGET_DIR/pdk/tsmc28"
export PD_BASE_CELL=floorplan_initialized
cat >"$RUN_DIR/resume.tcl" <<'TCL'
source scripts/library_setup.tcl
set_mw_lib_reference -mw_reference_library [list $bds::core_mw $bds::pad_mw $bds::bond_mw] work.mw
source scripts/initial_placement.tcl
TCL
cd "$RUN_DIR"
echo "RUN_DIR=$RUN_DIR"
echo 'Laboratory pre-place checks peaked at 8.03 GiB RSS; full placement can require more.'
free -m
set +e
/usr/bin/time -v icc_shell -64bit -f resume.tcl >logs/icc.log 2>&1
result=$?
set -e
if grep -rE '(^Error:|^FATAL:)' logs/icc.log reports >/dev/null;then result=1;fi
if ! grep -q '^PHYSICAL_STAGE_DONE initial_placement' logs/icc.log;then result=1;fi
echo "$result" >exit_code
mkdir -p "$PACKAGE_DIR/local_runs/$(basename "$RUN_DIR")"
cp -a logs reports exit_code "$PACKAGE_DIR/local_runs/$(basename "$RUN_DIR")/"
echo "EXIT_CODE=$result; database remains in $RUN_DIR/work.mw"
exit "$result"
