#!/bin/bash
# End-to-end post-synthesis verification & power pipeline on output/six_pad/baseline.ddc:
# 1) Area optimization + hold/DRC closure -> output/final.{v,ddc,sdc}
# 2) Pure SS max STA + output/final_max.sdf, and pure FF min STA + output/final_min.sdf
# 3) Max-delay (SS) + VCD GLS and Min-delay (FF) GLS on bds_bb_6ch_pad_top
# 4) vcd2saif + dc_shell -f scripts/power.tcl -> reports/power*.rpt
set -euo pipefail
script=$(readlink -f "$0")
cd "$(dirname "$script")/.."
export EDA_CPUS=${EDA_CPUS:-16}
export EDA_MEMORY_MB=${EDA_MEMORY_MB:-65536}
if [[ -z "${LSB_JOBID:-}" ]]; then
    mkdir -p logs
    if [[ -n "${BSUB_DEPEND:-}" ]]; then
        exec bsub -w "$BSUB_DEPEND" -n "$EDA_CPUS" -R "span[hosts=1] rusage[mem=$EDA_MEMORY_MB]" \
            -o logs/bsub_final_flow.out -e logs/bsub_final_flow.err \
            bash "$script"
    else
        exec bsub -n "$EDA_CPUS" -R "span[hosts=1] rusage[mem=$EDA_MEMORY_MB]" \
            -o logs/bsub_final_flow.out -e logs/bsub_final_flow.err \
            bash "$script"
    fi
fi

export BDS_LIB_ROOT="${BDS_LIB_ROOT:-/temp2/proj/yj/beidou/syn/lib/tsmc28}"
export BDS_ALIB_CACHE="$PWD/build/alib_cache"
export MAX_CORES="$EDA_CPUS"
mkdir -p logs output reports activity build/vcs_max build/vcs_min

printf 'LSF_JOB_ID=%s\nHOST=%s\nCPUS=%s\nLIB=%s\n' \
    "$LSB_JOBID" "$(hostname)" "$EDA_CPUS" "$BDS_LIB_ROOT" | tee logs/final_flow_env.txt

if [[ "${FORCE_FINALIZE:-0}" == "1" || ! -s output/final.v || ! -s output/final.ddc || ! -s output/final.sdc ]]; then
    echo "[1/5] Finalizing netlist (area opt + hold/DRC closure)..."
    dc_shell -f scripts/finalize_six_pad.tcl > logs/finalize_six_pad.log 2>&1
    grep -q "FINAL_DESIGN_EXPORTED" logs/finalize_six_pad.log
else
    echo "[1/5] Reusing already-exported output/final.{v,ddc,sdc}"
fi

echo "[2/5] Running pure SS max and pure FF min STA + SDF export..."
rm -f output/pad_delay_align.tcl
STA_CORNER=ss dc_shell -f scripts/sta_final_corners.tcl > logs/sta_ss.log 2>&1
grep -q "STA_CORNER_DONE corner=ss" logs/sta_ss.log
STA_CORNER=ff dc_shell -f scripts/sta_final_corners.tcl > logs/sta_ff.log 2>&1
grep -q "STA_CORNER_DONE corner=ff" logs/sta_ff.log

# Check if PAD-to-core threshold shift created tiny negative rising INTERCONNECT
# arcs (< 10 ps magnitude) that VCS cannot represent negatively; if so, align them
# to 0.000000 in STA and re-verify both corners before exporting final SDFs.
python3 - <<'PY'
import re
from pathlib import Path

pairs = set()
for sdf_name in ("output/final_max.sdf", "output/final_min.sdf"):
    with open(sdf_name, "r", encoding="ascii", errors="replace") as f:
        for line in f:
            if "(INTERCONNECT " not in line:
                continue
            m = re.search(r'\(INTERCONNECT\s+(\S+)\s+(\S+)\s+\(([^)]+)\)\s+\(([^)]+)\)', line)
            if not m:
                continue
            rvals = [float(x) for x in m.group(3).split(":") if x != ""]
            fvals = [float(x) for x in m.group(4).split(":") if x != ""]
            if any(v < 0.0 for v in rvals + fvals):
                pairs.add((m.group(1), m.group(2), min(rvals), min(fvals)))

if pairs:
    out = Path("output/pad_delay_align.tcl")
    with out.open("w") as wf:
        wf.write("# Align negative wireload threshold-shift interconnect arcs to 0 for VCS SDF parity.\n")
        for src, dst, rmin, fmin in sorted(pairs):
            if rmin < 0.0:
                wf.write(f"set_annotated_delay -net -rise -from [get_pins {{{src}}}] -to [get_pins {{{dst}}}] 0.000000\n")
            if fmin < 0.0:
                wf.write(f"set_annotated_delay -net -fall -from [get_pins {{{src}}}] -to [get_pins {{{dst}}}] 0.000000\n")
    print(f"ALIGN_NEEDED count={len(pairs)}")
else:
    print("ALIGN_NONE")
PY

if [[ -s output/pad_delay_align.tcl ]]; then
    echo "[2b/5] Re-verifying SS/FF STA and re-exporting SDF after interconnect threshold alignment..."
    STA_CORNER=ss dc_shell -f scripts/sta_final_corners.tcl > logs/sta_ss_aligned.log 2>&1
    grep -q "STA_CORNER_DONE corner=ss" logs/sta_ss_aligned.log
    STA_CORNER=ff dc_shell -f scripts/sta_final_corners.tcl > logs/sta_ff_aligned.log 2>&1
    grep -q "STA_CORNER_DONE corner=ff" logs/sta_ff_aligned.log
fi

POWER_CYCLES="${POWER_CYCLES:-32736}"
PG_DEF=""
if python3 -c 'import re, pathlib
txt = ""
with open("output/final.v", "r", errors="replace") as f:
    for line in f:
        if "module bds_bb_6ch_pad_top" in line:
            txt = line
            while ";" not in line:
                line = next(f, ";")
                txt += line
            break
raise SystemExit(0 if re.search(r"\bVDDPST\b", txt) else 1)'; then
    PG_DEF="+define+GLS_PG_PORTS"
    echo "Detected PG supply ports on bds_bb_6ch_pad_top -> enabling GLS_PG_PORTS"
fi

FGP_COMPILE=""
FGP_RUN=""
if [[ "${USE_FGP:-1}" == "1" ]]; then
    mkdir -p build/fgp_probe
    printf 'module fp; reg c=0; always #5 c=~c; initial begin #20 $finish; end endmodule\n' > build/fgp_probe/fp.sv
    if vcs -full64 -sverilog -fgp build/fgp_probe/fp.sv -top fp -Mdir=build/fgp_probe/csrc -o build/fgp_probe/simv > build/fgp_probe/c.log 2>&1 \
       && ./build/fgp_probe/simv -fgp=num_threads:2,allow_less_cores > build/fgp_probe/r.log 2>&1; then
        FGP_COMPILE="-fgp"
        FGP_RUN="-fgp=num_threads:${EDA_CPUS},allow_less_cores"
        echo "VCS FGP enabled (${EDA_CPUS} threads)"
    else
        echo "VCS FGP unavailable; falling back to standard single-thread simv"
    fi
fi

echo "[3/5] Compiling and running SS Max-Delay GLS + VCD (${POWER_CYCLES} cycles)..."
vcs -full64 -sverilog -j"$EDA_CPUS" $FGP_COMPILE $PG_DEF -debug_access+all \
    -f sim/gls.f -top tb -Mdir=build/vcs_max/csrc -o simv_power \
    -l logs/compile.log
./simv_power $FGP_RUN +POWER_CYCLES="$POWER_CYCLES" -l logs/sim.log
grep -q "TEST PASSED" logs/sim.log
if grep -Ei 'Timing violation|\$(setup|hold|recovery|removal|width)' logs/sim.log; then
    echo "ERROR: Timing violation in SS max GLS" >&2
    exit 1
fi

echo "[4/5] Compiling and running FF Min-Delay GLS (${POWER_CYCLES} cycles)..."
vcs -full64 -sverilog -j"$EDA_CPUS" $FGP_COMPILE $PG_DEF -debug_access+r \
    +define+GLS_MIN+NO_VCD \
    -f sim/gls.f -top tb -Mdir=build/vcs_min/csrc -o build/vcs_min/simv_min \
    -l logs/compile_min.log
./build/vcs_min/simv_min $FGP_RUN +POWER_CYCLES="$POWER_CYCLES" -l logs/sim_min.log
grep -q "TEST PASSED" logs/sim_min.log
if grep -Ei 'Timing violation|\$(setup|hold|recovery|removal|width)' logs/sim_min.log; then
    echo "ERROR: Timing violation in FF min GLS" >&2
    exit 1
fi

echo "[5/5] Converting VCD -> SAIF and running DC Power Compiler..."
vcd2saif -input activity/run.vcd -output activity/run.saif > logs/vcd2saif.log 2>&1
dc_shell -f scripts/power.tcl > logs/power.log 2>&1
grep -q "POWER_REPORTS_WRITTEN" logs/power.log

echo "FINAL_FLOW_COMPLETE"
