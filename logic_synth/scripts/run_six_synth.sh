#!/bin/bash
# Six-channel logic synthesis. Batch bsub keeps the job alive after logout.
# Interactive checks should source lsf_guard.sh instead.
set -u
script=$(readlink -f "$0")
cd "$(dirname "$script")/.."
export EDA_CPUS=${EDA_CPUS:-4}
export EDA_MEMORY_MB=${EDA_MEMORY_MB:-65536}
if [[ -z "${LSB_JOBID:-}" ]]; then
    mkdir -p logs
    exec bsub -n "$EDA_CPUS" -R "span[hosts=1] rusage[mem=$EDA_MEMORY_MB]" \
        -o logs/bsub_6ch.out -e logs/bsub_6ch.err \
        bash "$script"
fi
export BDS_LIB_ROOT="${BDS_LIB_ROOT:-/temp2/proj/yj/beidou/syn/lib/tsmc28}"
export BDS_ALIB_CACHE="$PWD/build/alib_cache"
export CORE_TOP=bds_bb_6ch_core
export MAX_CORES="$EDA_CPUS"
mkdir -p logs output reports build
printf 'LSF_JOB_ID=%s\nHOST=%s\nLIB=%s\n' "$LSB_JOBID" "$(hostname)" "$BDS_LIB_ROOT" | tee logs/environment.txt
dc_shell -f scripts/synth_core.tcl > logs/core_6ch_dc.log 2>&1
status=$?
printf 'COMPILE_EXIT:%s\n' "$status"
exit "$status"
