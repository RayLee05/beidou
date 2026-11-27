# PrimeTime Post-Route STA Script (strictly follows PrimeTime最简STA分析指导手册.docx)
# Run from /temp2/proj/zyf/beidou/physical_design/sta:
#   STA_CORNER=ss pt_shell -f run_sta.tcl > run_ss.log 2>&1
#   STA_CORNER=ff pt_shell -f run_sta.tcl > run_ff.log 2>&1

set_app_var sh_continue_on_error false
catch {set_host_options -max_cores 4}

set corner "ss"
if {[info exists ::env(STA_CORNER)]} {
    set corner $::env(STA_CORNER)
}

set TOP bds_bb_6ch_pad_top
set NETLIST ./input/bds_bb_6ch_pad_top_postroute.v
set SDC ./input/bds_bb_6ch_pad_top.sdc
set REAL_CLOCKS [list clk]

if {$corner eq "ss"} {
    set SPEF ./input/bds_bb_6ch_pad_top_rcworst.spef
    set STD_LIB_NAME tcbn28hpcplusbwp40p140ssg0p81v125c
    set PAD_LIB_NAME tphn28hpcpgv18ssg0p81v1p62v125c
    set STD_COND ssg0p81v125c
    set PAD_COND ssg0p81v1p62v125c
    set CORE_V 0.81
    set IO_V   1.62
    set OUT ./reports/ss_rcworst
} elseif {$corner eq "ff"} {
    set SPEF ./input/bds_bb_6ch_pad_top_rcbest.spef
    set STD_LIB_NAME tcbn28hpcplusbwp40p140ffg0p99vm40c
    set PAD_LIB_NAME tphn28hpcpgv18ffg0p99v1p98vm40c
    set STD_COND ffg0p99vm40c
    set PAD_COND ffg0p99v1p98vm40c
    set CORE_V 0.99
    set IO_V   1.98
    set OUT ./reports/ff_rcbest
} else {
    error "Unsupported STA_CORNER=$corner (expected ss or ff)"
}

set LIBS [list ./libs/${STD_LIB_NAME}.db ./libs/${PAD_LIB_NAME}.db]

file mkdir $OUT

set_app_var search_path [list . ./libs ./input]
set_app_var link_path [concat [list *] $LIBS]
set_app_var link_create_black_boxes false

read_verilog $NETLIST
if {![link_design $TOP]} {
    error "FATAL: link_design $TOP failed"
}

read_sdc $SDC

# Bind single-corner operating condition & dual-rail I/O PAD voltages (VDD=Core, VDDPST/POC=IO)
set_operating_conditions -analysis_type single -library $STD_LIB_NAME $STD_COND
set pad_cells [get_cells -hierarchical -filter "ref_name == PDDW04SDGZ_H_G"]
if {[sizeof_collection $pad_cells] != 111} {
    error "FATAL: Expected 111 PDDW04SDGZ_H_G cells, got [sizeof_collection $pad_cells]"
}
set_operating_conditions -library $PAD_LIB_NAME -object_list $pad_cells $PAD_COND
foreach_in_collection p $pad_cells {
    set pname [get_object_name $p]
    set_voltage -cell $pname -pg_pin_name VDD    -min $CORE_V $CORE_V
    set_voltage -cell $pname -pg_pin_name VDDPST -min $IO_V   $IO_V
    set_voltage -cell $pname -pg_pin_name POC    -min $IO_V   $IO_V
}

read_parasitics -format SPEF $SPEF

set_propagated_clock [get_clocks $REAL_CLOCKS]

report_design > $OUT/design.rpt
report_clock > $OUT/clocks.rpt
report_units > $OUT/units.rpt
check_timing -verbose > $OUT/check.rpt
report_annotated_parasitics -check > $OUT/rc.rpt

update_timing -full

report_global_timing > $OUT/summary.rpt
report_timing -delay_type max -max_paths 20 -path_type full_clock_expanded -input_pins -nets -transition_time -capacitance -significant_digits 4 > $OUT/setup.rpt
report_timing -delay_type min -max_paths 20 -path_type full_clock_expanded -input_pins -nets -transition_time -capacitance -significant_digits 4 > $OUT/hold.rpt
report_constraint -all_violators -verbose -significant_digits 4 -nosplit > $OUT/violations.rpt
report_analysis_coverage -nosplit > $OUT/coverage.rpt

write_sdf -version 2.1 -significant_digits 4 $OUT/${TOP}.sdf

puts "PT_STA_COMPLETE corner=$corner"
quit
