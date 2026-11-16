source scripts/library_setup.tcl
source scripts/floorplan_common.tcl
proc main {} {
    open_mw_lib work.mw
    open_mw_cel $::env(PD_BASE_CELL)
    link_physical_library
    if {[current_design] ne "bds_bb_6ch_pad_top"} {error "Incorrect final design"}
    if {[sizeof_collection [get_ports *]] != 111} {error "Incorrect functional port count"}
    read_sdc input/final.sdc
    bds::set_rc
    redirect reports/tlu_check.rpt {check_tlu_plus_files}
    set ins [lsort -dictionary [get_object_name [get_cells g_input_pad*]]]
    set outs [lsort -dictionary [get_object_name [get_cells g_output_pad*]]]
    if {[llength $ins] != 87 || [llength $outs] != 24} {error "Incorrect functional PAD population"}
    bds::add_supply_pads
    bds::constrain_side 1 [lrange $ins 0 29]
    bds::constrain_side 2 [lrange $ins 30 58]
    bds::constrain_side 3 [lrange $ins 59 86]
    bds::constrain_side 4 $outs
    create_floorplan -control_type width_and_height -core_width $bds::core_size -core_height $bds::core_size -left_io2core $bds::io_gap -right_io2core $bds::io_gap -bottom_io2core $bds::io_gap -top_io2core $bds::io_gap -start_first_row
    set_dont_touch_placement [get_cells -all -hier -filter "ref_name =~ P*"]
    bds::pg_connect
    bds::write_pad_table reports/pad_placement.tsv
    set f [open reports/floorplan_geometry.rpt w]
    puts $f "DIE [get_attribute [get_die_area] bbox]"
    puts $f "CORE [get_attribute [get_core_area] bbox]"
    puts $f "FUNCTIONAL_PORTS 111"
    puts $f "TOP_PORTS_WITH_SUPPLIES [sizeof_collection [get_ports -all *]]"
    puts $f "NOTE Initial physical implementation; no power-grid, placement, CTS, routing or signoff acceptance."
    close $f
    redirect reports/pg_nets.rpt {report_pg_net}
    redirect reports/design_physical.rpt {report_design_physical}
    redirect reports/pad_constraints.rpt {report_pin_pad_physical_constraints}
    save_mw_cel -as floorplan_initialized
    puts "CHECKPOINT_SAVED floorplan_initialized"
    redirect reports/physical_check.rpt {check_physical_design -stage pre_place_opt -output reports/pre_place_check}
    puts "PHYSICAL_STAGE_DONE prepare_floorplan"
}
if {[catch {main} message]} {puts "FATAL: $message";exit 1}
exit 0
