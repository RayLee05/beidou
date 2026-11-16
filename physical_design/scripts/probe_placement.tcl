source scripts/library_setup.tcl
source scripts/placement_common.tcl
proc main {} {
    open_mw_lib work.mw
    open_mw_cel $::env(PD_BASE_CELL)
    link_physical_library
    if {[current_design] ne "physical_probe"} {error "Wrong probe"}
    bds::run_initial_placement
    puts "PHYSICAL_STAGE_DONE probe_placement"
}
if {[catch {main} message]} {puts "FATAL: $message";exit 1}
exit 0
