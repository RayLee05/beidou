# Read-only ICC layout viewer for zyf physical_design milestones.
source /temp2/proj/zyf/beidou/physical_design/scripts/00_common.tcl
set_host_options -max_cores 1

set stages {init floorplan place cts}
set stage floorplan
if {[info exists ::env(POST_VIEW_STAGE)]} {
    set stage $::env(POST_VIEW_STAGE)
}
if {[lsearch -exact $stages $stage] < 0} {
    error "Unknown stage '$stage'. Choose: $stages"
}

gui_start
open_mw_lib -readonly $MW_LIB
open_mw_cel $stage

set win ""
for {set i 0} {$i < 30} {incr i} {
    update
    after 500
    set win [gui_get_current_window -types Layout]
    if {$win ne ""} { break }
}
if {$win eq ""} {
    catch { gui_create_window -type Layout }
    update
    after 1000
    set win [gui_get_current_window -types Layout]
}
if {$win eq ""} {
    error "FATAL: ICC Layout window not available (need VNC DISPLAY)"
}
gui_zoom -window $win -full
update

puts "VIEWER_OPEN stage=$stage mw=$MW_LIB"
puts "Zoom: click Layout pane, use toolbar magnifier / mouse wheel."

proc viewer_heartbeat {} {
    after 200 viewer_heartbeat
}
viewer_heartbeat
return