source scripts/library_setup.tcl
proc main {} {
    open_mw_lib work.mw
    open_mw_cel $::env(PD_BASE_CELL)
    link_physical_library
    source input/undriven_nets.tcl
    set nets [get_nets -exact $undriven_net_names]
    set expected [llength $undriven_net_names]
    set found [sizeof_collection $nets]
    set f [open reports/undriven_fanout.rpt w]
    puts $f "Expected undriven net names: $expected"
    puts $f "Resolved nets: $found"
    if {$expected != 6330 || $found != $expected} {close $f;error "Incomplete undriven-net selection"}
    # Trace disabled arcs too, to avoid hiding functional loads with case analysis.
    set endpoints [all_fanout -from $nets -flat -trace_arcs all -endpoints_only]
    set count [sizeof_collection $endpoints]
    puts $f "Timing endpoint fanout (all arcs): $count"
    foreach_in_collection ep $endpoints {puts $f [get_object_name $ep]}
    close $f
    if {$count} {error "Undriven nets reach timing endpoints; inspect before placement"}
    puts "PHYSICAL_STAGE_DONE audit_connectivity"
}
if {[catch {main} message]} {puts "FATAL: $message";exit 1}
exit 0
