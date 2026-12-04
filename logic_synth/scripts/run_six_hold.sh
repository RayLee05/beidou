#!/bin/bash
set -u
script=$(readlink -f "$0")
cd "$(dirname "$script")/.."
export EDA_CPUS=${EDA_CPUS:-4}
export EDA_MEMORY_MB=${EDA_MEMORY_MB:-65536}
if [[ -z "${LSB_JOBID:-}" ]]; then
    mkdir -p logs
    exec bsub -n "$EDA_CPUS" -R "span[hosts=1] rusage[mem=$EDA_MEMORY_MB]" \
        -o logs/bsub_6ch_hold.out -e logs/bsub_6ch_hold.err \
        bash "$script"
fi
export BDS_LIB_ROOT="${BDS_LIB_ROOT:-/temp2/proj/yj/beidou/syn/lib/tsmc28}"
export BDS_ALIB_CACHE="$PWD/build/alib_cache"
export BASE_DDC="$PWD/output/core_bds_bb_6ch_core/baseline.ddc"
export MAX_CORES="$EDA_CPUS"
mkdir -p logs
printf 'LSF_JOB_ID=%s\nHOST=%s\n' "$LSB_JOBID" "$(hostname)" | tee logs/hold_environment.txt
dc_shell -f scripts/fix_six_hold.tcl > logs/core_6ch_hold.log 2>&1
status=$?
printf 'HOLD_EXIT:%s\n' "$status"
exit "$status"
