#!/usr/bin/env bash
# Open floorplan + place + cts in three separate ICC GUI windows (readonly).
# Run inside VNC: bash scripts/launch_viewer_all.sh
set -eo pipefail

PD=/temp2/proj/zyf/beidou/physical_design
export DISPLAY="${DISPLAY:-:39}"

for stage in floorplan place cts; do
    nohup "$PD/scripts/launch_viewer.sh" "$stage" >>"$PD/logs/view_${stage}_gui.log" 2>&1 &
    echo "started $stage pid=$!"
    sleep 30
done

echo "Three ICC sessions launched. Each window loads ~30-90s (place/cts are larger)."
echo "Logs: $PD/logs/view_{floorplan,place,cts}_gui.log"