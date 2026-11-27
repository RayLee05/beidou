# Stage 6a: Post-Route Parasitic RC Extraction (SPEF) & Netlist/SDC Export
source /temp2/proj/zyf/beidou/physical_design/scripts/00_common.tcl

file mkdir $ROOT/reports/extracted
file mkdir $ROOT/results
file mkdir $ROOT/sta/input

open_mw_lib $MW_LIB
open_mw_cel route
bds_setup_rc
set_propagated_clock [all_clocks]

puts "INFO: Running coupled TLU+ parasitic RC extraction (rcworst max / rcbest min)"
extract_rc -coupling_cap

bds_write_stage_reports extracted
redirect -file $ROOT/reports/extracted/clock_setup_skew.rpt {report_clock_timing -type skew -setup -nworst 20 -significant_digits 6}
redirect -file $ROOT/reports/extracted/clock_hold_skew.rpt  {report_clock_timing -type skew -hold -nworst 20 -significant_digits 6}

puts "INFO: Writing SPEF parasitics, post-route Verilog netlist, and SDC"
write_parasitics -format SPEF -output $ROOT/results/${TOP}
write_verilog -no_physical_only_cells -no_corner_pad_cells -no_pad_filler_cells $ROOT/results/${TOP}_postroute.v
write_sdc -nosplit $ROOT/results/${TOP}_postroute_raw.sdc

save_mw_cel -as extracted

puts "STAGE_COMPLETE extract"
exit 0
