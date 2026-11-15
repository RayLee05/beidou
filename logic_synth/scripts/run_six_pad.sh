#!/bin/bash
# Synthesize the six-channel pad top from RTL at SS max / FF min (16 cores).
set -u
script=$(readlink -f "$0")
cd "$(dirname "$script")/.."
export EDA_CPUS=${EDA_CPUS:-16}
export EDA_MEMORY_MB=${EDA_MEMORY_MB:-65536}
if [[ -z "${LSB_JOBID:-}" ]]; then
    mkdir -p logs
    exec bsub -n "$EDA_CPUS" -R "span[hosts=1] rusage[mem=$EDA_MEMORY_MB]" \
        -o logs/bsub_six_pad.out -e logs/bsub_six_pad.err \
        bash "$script"
fi
export BDS_LIB_ROOT="${BDS_LIB_ROOT:-/temp2/proj/yj/beidou/syn/lib/tsmc28}"
export BDS_ALIB_CACHE="$PWD/build/alib_cache"
export MAX_CORES="$EDA_CPUS"
mkdir -p logs output reports build
printf 'LSF_JOB_ID=%s\nHOST=%s\nCPUS=%s\nLIB=%s\n' \
    "$LSB_JOBID" "$(hostname)" "$EDA_CPUS" "$BDS_LIB_ROOT" | tee logs/six_pad_environment.txt
dc_shell -f scripts/synth_six_pad.tcl > logs/six_pad_dc.log 2>&1
status=$?
printf 'SIX_PAD_EXIT:%s\n' "$status"
exit "$status"
