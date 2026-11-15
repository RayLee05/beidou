#!/bin/bash
# RTL six-channel simulation with VCS. The cell library is not linked here;
# BDS_LIB_ROOT is the same switch synthesis uses for the classmate's TSMC28 tree.
set -u
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lsf_guard.sh" "$@"
cd "$(dirname "$0")/.."
export BDS_LIB_ROOT="${BDS_LIB_ROOT:-/temp2/proj/yj/beidou/syn/lib/tsmc28}"
mkdir -p logs build/vcs
vcs -full64 -sverilog -timescale=1ns/1ps -f rtl/core.f sim/tb_six_signal.sv \
    -top tb_six_signal -o build/vcs/tb_six_signal -l logs/tb_six_signal_compile.log
./build/vcs/tb_six_signal -l logs/tb_six_signal_vcs.log
grep -q "TEST PASSED" logs/tb_six_signal_vcs.log
