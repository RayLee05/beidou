source scripts/library_setup.tcl
source scripts/floorplan_common.tcl
proc main {} {
    open_mw_lib work.mw
    open_mw_cel $::env(PD_BASE_CELL)
    link_physical_library
    read_db $bds::core_ss
    read_db $bds::pad_ss
    bds::set_rc
    bds::add_supply_pads
    set pads [get_cells -hier -filter "ref_name == PDDW04SDGZ_H_G"]
    set i 0
    foreach_in_collection pad $pads {
        incr i
        set_pad_physical_constraints $pad -side $i -order 2
    }
    for {set side 1} {$side <= 4} {incr side} {
        set order 1
        foreach kind {vdd vss vddio vssio} {
            set_pad_physical_constraints -pad_name PD_${kind}_${side} -side $side -order $order
            incr order 2
        }
    }
    create_floorplan -control_type width_and_height -core_width 400 -core_height 400 -left_io2core 30 -right_io2core 30 -bottom_io2core 30 -top_io2core 30 -start_first_row
    bds::pg_connect
    set_dont_touch_placement [get_cells -all -hier -filter "ref_name =~ P*"]
    puts "DIE_BBOX [get_attribute [get_die_area] bbox]"
    puts "CORE_BBOX [get_attribute [get_core_area] bbox]"
    puts "PORTS_WITH_PG [sizeof_collection [get_ports -all *]]"
    bds::write_pad_table reports/pad_placement.tsv
    redirect reports/design_physical.rpt {report_design_physical}
    redirect reports/pg_nets.rpt {report_pg_net -connections}
    create_pad_rings -create pg
    save_mw_cel -as pad_ring_probe
    redirect reports/physical_check.rpt {check_physical_design -stage pre_place_opt -output reports/pre_place_check}
    save_mw_cel -as floorplan_probe
    puts "PHYSICAL_STAGE_DONE probe_floorplan"
}
if {[catch {main} message]} {puts "FATAL: $message";exit 1}
exit 0
