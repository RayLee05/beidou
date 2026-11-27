# Headless ICC GUI screenshot capture for Floorplan, Place, CTS, and Route
source /temp2/proj/zyf/beidou/physical_design/scripts/00_common.tcl
set_host_options -max_cores 2

file mkdir $ROOT/reports/screenshots
gui_start
open_mw_lib -readonly $MW_LIB

set stages {floorplan place cts route}
if {[info exists ::env(CAPTURE_STAGES)]} {
    set stages $::env(CAPTURE_STAGES)
}

foreach stage $stages {
    open_mw_cel $stage
    set win [gui_get_current_window -types Layout]
    gui_zoom -window $win -full
    update
    gui_write_window_image -file $ROOT/reports/screenshots/${stage}_full.png -window $win

    if {$stage eq "place" || $stage eq "route"} {
        gui_zoom -window $win -rect {{300 300} {750 750}} -fit
        update
        gui_write_window_image -file $ROOT/reports/screenshots/${stage}_detail.png -window $win
    }

    if {$stage eq "cts"} {
        catch {
            gui_change_highlight -remove -all_colors
            set clk_nets [get_nets -hierarchical -filter "full_name =~ *clk*"]
            if {[sizeof_collection $clk_nets] > 0} {
                gui_change_highlight -color yellow -collection $clk_nets
            }
            gui_zoom -window $win -full
            update
            gui_write_window_image -file $ROOT/reports/screenshots/cts_clock_tree.png -window $win
            gui_change_highlight -remove -all_colors
        }
    }
    close_mw_cel
}

close_mw_lib
puts "STAGE_COMPLETE capture"
exit 0
