# Final detailed route viewer (util80 sign-off milestone, readonly).
set MW_LIB /temp2/proj/yj/beidou/post/experiments/util80_20261127/checkpoints/submission_mw_406564
set STAGE route

set_host_options -max_cores 1

if {![file isdirectory $MW_LIB]} {
    error "FATAL: Missing route library $MW_LIB"
}

gui_start
open_mw_lib -readonly $MW_LIB
open_mw_cel $STAGE

set win ""
for {set i 0} {$i < 40} {incr i} {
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

catch {
    set layers [gui_get_setting -window $win -list]
    if {[lsearch $layers "*route*"] >= 0 || [lsearch $layers "*Route*"] >= 0} {
        gui_set_setting -window $win -setting showRoutes -value true
        gui_set_setting -window $win -setting showWires -value true
    }
}
gui_zoom -window $win -full
update

puts "VIEWER_OPEN stage=route mw=$MW_LIB (final sign-off util80)"
puts "Zoom: Layout window toolbar (magnifier) or mouse wheel; avoid typing in icc_shell while panning."
puts "Close ICC GUI or type quit in the shell to exit."

# Short-period after keeps the GUI event loop responsive (long while+sleep can block zoom).
proc viewer_heartbeat {} {
    after 200 viewer_heartbeat
}
viewer_heartbeat
return