# Stage 4: Clock Tree Synthesis (CTS) and Propagated-Clock Timing Optimization
source /temp2/proj/zyf/beidou/physical_design/scripts/00_common.tcl

file mkdir $ROOT/reports/cts
file mkdir $ROOT/results

open_mw_lib $MW_LIB
open_mw_cel place
bds_setup_rc

# Enable compact delay cells for physical hold fixing
catch {remove_attribute [get_lib_cells */DEL*] dont_use}
catch {remove_attribute [get_lib_cells */DEL*] dont_touch}

set clk_refs {}
foreach pat {CKBD1BWP40P140 CKBD2BWP40P140 CKBD4BWP40P140 CKBD8BWP40P140 CKBD16BWP40P140 CKND1BWP40P140 CKND2BWP40P140 CKND4BWP40P140 CKND8BWP40P140 CKND16BWP40P140} {
    if {[sizeof_collection [get_lib_cells -quiet */$pat]] > 0} {
        lappend clk_refs $pat
    }
}
if {[llength $clk_refs] > 0} {
    puts "INFO: Setting CTS buffer/inverter references: $clk_refs"
    set_clock_tree_references -references $clk_refs
}

set_fix_hold [all_clocks]
set_app_var cts_use_sdc_max_fanout true
set_clock_tree_options \
    -clock_trees clk \
    -target_skew 0.150 \
    -max_transition 0.400 \
    -max_capacitance 0.200 \
    -max_fanout 32

puts "INFO: Running clock_opt -operating_condition min_max -fix_hold_all_clocks"
clock_opt -operating_condition min_max -fix_hold_all_clocks

set_propagated_clock [all_clocks]
bds_pg_connect
preroute_standard_cells \
    -connect horizontal -fill_empty_rows \
    -port_filter_mode off -cell_master_filter_mode off \
    -cell_instance_filter_mode off -voltage_area_filter_mode off

redirect -file $ROOT/reports/cts/clock_tree_summary.rpt {report_clock_tree -summary}
redirect -file $ROOT/reports/cts/clock_skew.rpt         {report_clock_timing -type skew -significant_digits 4}
redirect -file $ROOT/reports/cts/clock_latency.rpt      {report_clock_timing -type latency -significant_digits 4}
redirect -file $ROOT/reports/cts/clock_transition.rpt   {report_clock_timing -type transition -significant_digits 4}
redirect -file $ROOT/reports/cts/legality.rpt           {check_legality -verbose}
redirect -file $ROOT/reports/cts/pg_verify.rpt          {verify_pg_nets}

save_mw_cel -as cts
write_def -output $ROOT/results/cts.def
bds_write_stage_reports cts

puts "STAGE_COMPLETE cts"
exit 0
