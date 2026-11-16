source scripts/library_setup.tcl
proc main {} {
    file mkdir reports
    foreach {name path} [list core $bds::core_mw pad $bds::pad_mw bond $bds::bond_mw] {
        # Private exported metadata for comparison; never returned to Git.
        write_mw_lib_files -technology -output $name.reference.tf $path
    }
    open_mw_lib work.mw
    open_mw_cel import_checked
    link_physical_library
    read_db $bds::core_ss
    read_db $bds::pad_ss
    redirect reports/physical_cell_attributes.rpt {list_attributes -application -class physical_lib_cell}
    redirect reports/physical_pin_attributes.rpt {list_attributes -application -class physical_lib_pin}
    set f [open reports/reference_pin_audit.tsv w]
    set af [open reports/reference_area_audit.tsv w]
    puts $af "CELL\tLOGICAL_AREA\tPHYSICAL_BBOX"
    puts $f "CELL\tLOGICAL_AREA\tPHYSICAL_CELL\tPIN\tLOGICAL_DIRECTION\tPHYSICAL_DIRECTION\tPHYSICAL_PIN_TYPE"
    source input/required_cells.tcl
    set missing 0
    foreach ref $required_cells {
        set lib [file rootname [file tail $bds::core_ss]]
        set plib tcbn28hpcplusbwp40p140
        if {$ref eq "PDDW04SDGZ_H_G"} {set lib [file rootname [file tail $bds::pad_ss]];set plib tphn28hpcpgv18}
        set lc [get_lib_cells -quiet $lib/$ref]
        set pc [get_physical_lib_cells -quiet $plib/$ref]
        if {[sizeof_collection $lc]!=1 || [sizeof_collection $pc]!=1} {puts $f "$ref\tMISSING_CELL";incr missing;continue}
        set area [get_attribute $lc area]
        puts $af "$ref\t$area\t[get_attribute $pc bbox]"
        foreach_in_collection lp [get_lib_pins $lib/$ref/*] {
            set pn [file tail [get_object_name $lp]]
            set pp [get_physical_lib_pins -quiet -all $plib/$ref/$pn]
            if {[sizeof_collection $pp]!=1} {puts $f "$ref\t$area\t[get_object_name $pc]\t$pn\tMISSING_PIN";incr missing;continue}
            puts $f "$ref\t$area\t[get_object_name $pc]\t$pn\t[get_attribute $lp direction]\t[get_attribute $pp direction]\t[get_attribute $pp pin_type]"
        }
    }
    close $f
    close $af
    puts "REFERENCE_PIN_AUDIT missing=$missing"
    if {$missing} {error "Required reference/pin audit failed"}
    puts "PHYSICAL_STAGE_DONE audit_library"
}
if {[catch {main} message]} {puts "FATAL: $message";exit 1}
exit 0
