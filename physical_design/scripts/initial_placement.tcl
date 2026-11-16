source scripts/library_setup.tcl
source scripts/placement_common.tcl
proc main {} {
    open_mw_lib work.mw
    open_mw_cel $::env(PD_BASE_CELL)
    link_physical_library
    if {[current_design] ne "bds_bb_6ch_pad_top"} {error "Incorrect final design"}
    read_sdc input/final.sdc
    # Coarse placement and legalization only. No changes to the synthesis intent.
    bds::run_initial_placement
    puts "PHYSICAL_STAGE_DONE initial_placement"
}
if {[catch {main} message]} {puts "FATAL: $message";exit 1}
exit 0
