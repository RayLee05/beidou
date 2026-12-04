#!/bin/bash
# Gate-level simulation of the hold-repaired six-channel netlist, with SDF.
set -euo pipefail
script=$(readlink -f "$0")
cd "$(dirname "$script")/.."
export EDA_CPUS=${EDA_CPUS:-8}
export EDA_MEMORY_MB=${EDA_MEMORY_MB:-65536}
if [[ -z "${LSB_JOBID:-}" ]]; then
    mkdir -p logs
    exec bsub -n "$EDA_CPUS" -R "span[hosts=1] rusage[mem=$EDA_MEMORY_MB]" \
        -o logs/bsub_6ch_gls.out -e logs/bsub_6ch_gls.err \
        bash "$script"
fi
export BDS_LIB_ROOT="${BDS_LIB_ROOT:-/temp2/proj/yj/beidou/syn/lib/tsmc28}"
export BDS_ALIB_CACHE="$PWD/build/alib_cache"
cell="$BDS_LIB_ROOT/logic/verilog/extracted/TSMCHOME/digital/Front_End/verilog/tcbn28hpcplusbwp40p140_110a/tcbn28hpcplusbwp40p140.v"
pad="$BDS_LIB_ROOT/pad/simulation_vlg/TSMCHOME/digital/Front_End/verilog/tphn28hpcpgv18_110a/tphn28hpcpgv18.v"
test -r "$cell"
test -r "$pad"
test -r output/core_bds_bb_6ch_hold/baseline.v
mkdir -p logs build/vcs activity
printf 'LSF_JOB_ID=%s\nHOST=%s\nPAD=%s\n' "$LSB_JOBID" "$(hostname)" "$pad" | tee logs/gls_environment.txt
if [[ ! -s output/core_bds_bb_6ch_hold/core_tt.sdf ]]; then
    dc_shell -f scripts/write_six_sdf.tcl > logs/six_sdf.log 2>&1
    grep -q SIX_SDF_WRITTEN logs/six_sdf.log
fi
vcs -full64 -sverilog -j"$EDA_CPUS" -negdelay +neg_tchk +define+NTC+RECREM+GLS+SYNTH_PG_BIND \
    -timescale=1ns/1ps \
    "$cell" "$pad" output/core_bds_bb_6ch_hold/baseline.v rtl/bds_bb_6ch_pad_top.sv sim/tb.sv \
    -top tb -o build/vcs/tb_six_gls -l logs/tb_six_gls_compile.log
./build/vcs/tb_six_gls +POWER_CYCLES=81840 -l logs/tb_six_gls_vcs.log
grep -q "POWER_WINDOW" logs/tb_six_gls_vcs.log || exit 1
vcd2saif -input activity/run.vcd -output activity/run.saif > logs/vcd2saif.log 2>&1
dc_shell -f scripts/power_estimate.tcl > logs/power.log 2>&1
grep -q POWER_ESTIMATE_WRITTEN logs/power.log
