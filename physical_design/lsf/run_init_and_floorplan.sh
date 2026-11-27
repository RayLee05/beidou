#!/usr/bin/env bash
set -eo pipefail

PD_ROOT="/temp2/proj/zyf/beidou/physical_design"
source /etc/profile
module load synopsys/icc/O-2018.06-SP5
export SNPSLMD_LICENSE_FILE="27020@10.10.10.6:${SNPSLMD_LICENSE_FILE:-}"
export BDS_CORES="${1:-8}"

cd "$PD_ROOT"
mkdir -p "$PD_ROOT/logs" "$PD_ROOT/reports/init" "$PD_ROOT/reports/floorplan"

if [[ ! -s "$PD_ROOT/inputs/final_prelayout_clean.v" ]]; then
    echo "[START] dc_strip_del250 host=$(hostname) time=$(date -Is)"
    /usr/bin/time -v dc_shell -f "$PD_ROOT/scripts/00b_strip_del250_dc.tcl" < /dev/null > "$PD_ROOT/logs/00b_strip_del250_dc.log" 2>&1 || true
    grep -E "DC_STRIP_COMPLETE|Removed |Error:|FATAL:" "$PD_ROOT/logs/00b_strip_del250_dc.log" | tail -n 20 || true
    grep -q "DC_STRIP_COMPLETE" "$PD_ROOT/logs/00b_strip_del250_dc.log"
    echo "[DONE] dc_strip_del250 time=$(date -Is)"
fi

bash "$PD_ROOT/scripts/icc_worker.sh" init 01_init.tcl "$BDS_CORES"
bash "$PD_ROOT/scripts/icc_worker.sh" floorplan 02_floorplan.tcl "$BDS_CORES"
echo "ALL_INIT_FLOORPLAN_DONE"
