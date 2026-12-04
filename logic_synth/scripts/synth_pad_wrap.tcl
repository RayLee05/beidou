# Wrap the hold-repaired six-channel gate netlist with real tphn28hpcpgv18 pads.
# The core design stays dont_touch so its leaves are not copied or remapped.
set ::env(SYNTH_CORNER) SS
set ::env(SYNTH_PAD) 1
source scripts/library.tcl
proc main {} {
    global CORE_SS CORE_FF PAD_SS PAD_FF
    if {![file readable output/core_bds_bb_6ch_hold/baseline.ddc]} {
        error "Hold-repaired six-channel DDC is missing"
    }
    file mkdir build/padwrap output reports
    define_design_lib WORK -path build/padwrap
    read_ddc output/core_bds_bb_6ch_hold/baseline.ddc
    current_design bds_bb_6ch_core
    if {![link]} { error "Core link failed" }
    set_dont_touch [get_designs bds_bb_6ch_core]
    if {![analyze -format sverilog -define SYNTH_PG_BIND rtl/bds_bb_6ch_pad_top.sv]} {
        error "Pad-top analysis failed"
    }
    if {![elaborate bds_bb_6ch_pad_top]} { error "Pad-top elaboration failed" }
    current_design bds_bb_6ch_pad_top
    if {![link]} { error "Pad-top link failed" }
    set cores [get_cells -hierarchical -filter {ref_name == bds_bb_6ch_core}]
    set pads [get_cells -hierarchical -filter {ref_name == PDDW04SDGZ_H_G}]
    puts "PAD_WRAP cores=[sizeof_collection $cores] pads=[sizeof_collection $pads]"
    if {[sizeof_collection $cores] != 1} { error "Expected one six-channel core instance" }
    if {[sizeof_collection $pads] != 111} { error "Expected 111 signal pads" }
    remove_port [get_ports -quiet {POC VDD VSS VDDPST VSSPST}]
    foreach_in_collection pn [get_nets -quiet {POC VDD VSS VDDPST VSSPST}] { remove_net $pn }
    if {![load_upf scripts/power_intent.upf]} { error "Power-intent read failed" }
    foreach rail {VDD VSS VDDPST VSSPST POC} {
        set ports {}
        foreach_in_collection pad $pads { lappend ports "[get_object_name $pad]/$rail" }
        set rc [connect_supply_net $rail -ports $ports]
        puts "PAD_WRAP_RAIL $rail count=[llength $ports] rc=$rc"
    }
    set ss_name [file rootname [file tail $CORE_SS]]
    set ff_name [file rootname [file tail $CORE_FF]]
    set_min_library $CORE_SS -min_version $CORE_FF
    set_min_library $PAD_SS -min_version $PAD_FF
    set_operating_conditions -analysis_type bc_wc \
        -max ssg0p81v125c -max_library $ss_name \
        -min ffg0p99vm40c -min_library $ff_name
    set_voltage 0.81 -min 0.99 -object_list VDD
    set_voltage 1.62 -min 1.98 -object_list {VDDPST POC}
    set_voltage 0.0 -object_list {VSS VSSPST}
    set_dont_touch [get_cells u_core]
    set_dont_touch [get_cells -hierarchical -filter {ref_name == PDDW04SDGZ_H_G}]
    set core_leaves [sizeof_collection [get_cells -hierarchical u_core/* -filter {is_hierarchical == false}]]
    puts "PAD_WRAP_CORE_LEAVES=$core_leaves"
    source constraints/pad_interface.sdc
    set_fix_hold [get_clocks clk]
    set_leakage_optimization false
    if {![compile_ultra -no_autoungroup]} { error "Pad wrapper mapping failed" }
    set core_after [sizeof_collection [get_cells -hierarchical u_core/* -filter {is_hierarchical == false}]]
    puts "PAD_WRAP_CORE_LEAVES_AFTER=$core_after"
    if {$core_after != $core_leaves} { error "Hold-repaired core was remapped" }
    set stray [filter_collection [get_cells -hierarchical -filter is_unmapped] {ref_name != bds_bb_6ch_core}]
    if {[sizeof_collection $stray] != 0} { error "Unmapped cells remain outside the core" }
    redirect reports/final_qor.rpt { report_qor }
    redirect reports/final_setup.rpt { report_timing -delay_type max -max_paths 5 }
    redirect reports/final_hold.rpt { report_timing -delay_type min -max_paths 5 }
    redirect reports/final_constraints.rpt { report_constraint -all_violators -max_delay -min_delay -max_transition -max_capacitance -max_fanout }
    change_names -rules verilog -hierarchy
    write -format verilog -hierarchy -output output/final.v
    write -format ddc -hierarchy -output output/final.ddc
    write_sdc output/final.sdc
    write_sdf -version 3.0 -significant_digits 6 output/final_max.sdf
    puts "PAD_WRAP_DONE"
}
if {[catch {main} message]} { puts "FATAL: $message"; exit 1 }
exit 0
