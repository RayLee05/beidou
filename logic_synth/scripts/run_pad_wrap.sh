#!/bin/bash
# Synthesize real PAD cells around the hold-repaired six-channel netlist.
set -u
script=$(readlink -f "$0")
cd "$(dirname "$script")/.."
export EDA_CPUS=${EDA_CPUS:-4}
export EDA_MEMORY_MB=${EDA_MEMORY_MB:-65536}
if [[ -z "${LSB_JOBID:-}" ]]; then
    mkdir -p logs
    exec bsub -n "$EDA_CPUS" -R "span[hosts=1] rusage[mem=$EDA_MEMORY_MB]" \
        -o logs/bsub_pad_wrap.out -e logs/bsub_pad_wrap.err \
        bash "$script"
fi
export BDS_LIB_ROOT="${BDS_LIB_ROOT:-/temp2/proj/yj/beidou/syn/lib/tsmc28}"
export BDS_ALIB_CACHE="$PWD/build/alib_cache"
export MAX_CORES="$EDA_CPUS"
mkdir -p logs output reports build
printf 'LSF_JOB_ID=%s\nHOST=%s\nLIB=%s\n' "$LSB_JOBID" "$(hostname)" "$BDS_LIB_ROOT" | tee logs/pad_wrap_environment.txt
dc_shell -f scripts/synth_pad_wrap.tcl > logs/pad_wrap_dc.log 2>&1
status=$?
printf 'PAD_WRAP_EXIT:%s\n' "$status"
exit "$status"
