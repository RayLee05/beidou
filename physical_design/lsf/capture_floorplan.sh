#!/usr/bin/env bash
# Export floorplan PNG via ICC GUI (VNC terminal with DISPLAY set).
set -eo pipefail

PD_ROOT="/temp2/proj/zyf/beidou/physical_design"
export CAPTURE_STAGES=floorplan

if [[ -z "${DISPLAY:-}" ]]; then
    echo "DISPLAY is not set. Run inside VNC." >&2
    exit 1
fi

source /etc/profile
type module >/dev/null 2>&1 || source /app/c7/modules/init/bash
module load synopsys/icc/O-2018.06-SP5
export SNPSLMD_LICENSE_FILE="27020@10.10.10.6:${SNPSLMD_LICENSE_FILE:-}"

mkdir -p "$PD_ROOT/reports/screenshots"
bsub -I -q interactive -J zyf_cap_fp -n 2 -R 'span[hosts=1] rusage[mem=16000]' \
    icc_shell -64bit -f "$PD_ROOT/scripts/capture_screenshots.tcl"
ls -la "$PD_ROOT/reports/screenshots/"