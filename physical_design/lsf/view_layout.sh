#!/usr/bin/env bash
# Open ICC GUI on existing VNC display (run this INSIDE server VNC terminal).
# Usage: bash scripts/view_layout.sh [floorplan|place|cts|init]
set -eo pipefail

PD_ROOT="/temp2/proj/zyf/beidou/physical_design"
STAGE="${1:-floorplan}"

case "$STAGE" in
    init|floorplan|place|cts) ;;
    *)
        echo "Usage: bash $0 [init|floorplan|place|cts]" >&2
        exit 2
        ;;
esac

if [[ -z "${DISPLAY:-}" ]]; then
    echo "DISPLAY is not set. Open a VNC desktop terminal first (e.g. DISPLAY=:39)." >&2
    exit 1
fi

source /etc/profile
type module >/dev/null 2>&1 || source /app/c7/modules/init/bash
module load synopsys/icc/O-2018.06-SP5
export SNPSLMD_LICENSE_FILE="27020@10.10.10.6:${SNPSLMD_LICENSE_FILE:-}"
export POST_VIEW_STAGE="$STAGE"

echo "Opening ICC read-only viewer: stage=$STAGE DISPLAY=$DISPLAY"
exec bsub -I -q interactive -J "zyf_view_${STAGE}" -n 2 \
    -R 'span[hosts=1] rusage[mem=16000]' \
    icc_shell -64bit -f "$PD_ROOT/scripts/view_layout.tcl"