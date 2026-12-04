# Hold repair for the mapped six-channel core. Clock, uncertainty and delays stay
# as in core_exploration.sdc. Delay cells are from the same TT library used to map it.
source scripts/library.tcl
proc main {} {
    global CORE_TT
    if {![info exists ::env(BASE_DDC)] || ![file readable $::env(BASE_DDC)]} {
        error "BASE_DDC missing"
    }
    read_ddc $::env(BASE_DDC)
    current_design bds_bb_6ch_core
    if {![link]} { error "Six-channel link failed" }
    source constraints/core_exploration.sdc
    set lib [file rootname [file tail $CORE_TT]]
    set delay [get_lib_cells $lib/DEL250MD1BWP40P140]
    if {[sizeof_collection $delay] != 1} { error "Delay cell missing from $lib" }
    set out output/core_bds_bb_6ch_hold
    set rpt reports/core_bds_bb_6ch_hold
    file mkdir $out $rpt
    set dpins [all_registers -data_pins]
    puts "SIX_HOLD_START data_pins=[sizeof_collection $dpins] time=[clock seconds]"
    set added [insert_buffer $dpins $delay -no_of_cells 4 -new_cell_names HOLD_DATA -new_net_names HOLD_DATA_NET]
    if {[sizeof_collection $added] == 0} { error "Data delay insertion failed" }
    puts "SIX_HOLD_DATA inserted=[sizeof_collection $added] time=[clock seconds]"
    set added [insert_buffer [all_outputs] $delay -no_of_cells 4 -new_cell_names HOLD_OUT -new_net_names HOLD_OUT_NET]
    if {[sizeof_collection $added] == 0} { error "Output delay insertion failed" }
    puts "SIX_HOLD_OUTPUT inserted=[sizeof_collection $added] time=[clock seconds]"
    redirect $rpt/qor.rpt { report_qor }
    redirect $rpt/setup.rpt { report_timing -delay_type max -max_paths 5 }
    redirect $rpt/hold.rpt { report_timing -delay_type min -max_paths 5 }
    redirect $rpt/constraints.rpt { report_constraint -all_violators -max_delay -min_delay -max_transition -max_capacitance -max_fanout }
    if {[sizeof_collection [get_cells -hierarchical -filter is_unmapped]]} { error "Unmapped cells after hold repair" }
    change_names -rules verilog -hierarchy
    write -format verilog -hierarchy -output $out/baseline.v
    write -format ddc -hierarchy -output $out/baseline.ddc
    write_sdc $out/exploratory.sdc
    foreach_in_collection p [get_timing_paths -delay_type min -max_paths 1] {
        puts "SIX_HOLD_WORST=[get_attribute $p slack]"
    }
    foreach_in_collection p [get_timing_paths -delay_type max -max_paths 1] {
        puts "SIX_SETUP_WORST=[get_attribute $p slack]"
    }
    puts "SIX_HOLD_REPAIR_DONE"
}
if {[catch {main} message]} { puts "FATAL: $message"; exit 1 }
exit 0
