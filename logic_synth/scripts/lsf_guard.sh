#!/usr/bin/env bash
# Source this from every EDA entry. Existing interactive allocations are reused.
if [[ -z "${LSB_JOBID:-}" ]]; then
    caller=$(readlink -f "${BASH_SOURCE[1]}")
    export EDA_CPUS=${EDA_CPUS:-1}
    export EDA_MEMORY_MB=${EDA_MEMORY_MB:-4096}
    exec bsub -I -n "$EDA_CPUS" -R "span[hosts=1] rusage[mem=$EDA_MEMORY_MB]" bash "$caller" "$@"
fi
