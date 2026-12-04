# Pre-route max_fanout repair (from yj/post): buffer data nets, skip clock tree nets.
global ROOT
file mkdir $ROOT/reports/fanout

set buf_ref [get_lib_cells -quiet */BUFFD2BWP40P140]
if {[sizeof_collection $buf_ref] == 0} {
    puts "WARN: BUFFD2BWP40P140 not found; skip fanout_fix"
    return
}

redirect -file $ROOT/reports/fanout/before.rpt {
    report_constraint -max_fanout -all_violators -nosplit -significant_digits 6
}

array set clock_net_names {}
foreach_in_collection n [get_nets -segments -of_objects [all_fanout -clock_tree -flat]] {
    set clock_net_names([get_object_name $n]) 1
}

set f [open $ROOT/reports/fanout/before.rpt r]
set lines [split [read $f] \n]
close $f

set seq 0
set skipped 0
array set seen_drivers {}

foreach line $lines {
    if {![regexp {^\s+(\S+)\s+[0-9.]+\s+[0-9.]+\s+-[0-9.]+\s+\(VIOLATED} $line match name]} {continue}
    if {[info exists clock_net_names($name)]} {incr skipped; continue}
    set net [get_nets -quiet -exact $name]
    if {[sizeof_collection $net] != 1} {incr skipped; continue}
    set connected [all_connected -leaf $net]
    set loads {}
    set drivers {}
    foreach_in_collection obj $connected {
        if {[get_attribute $obj object_class] ne "pin"} {continue}
        set direction [get_attribute $obj direction]
        if {$direction eq "in"} {set loads [add_to_collection $loads $obj]}
        if {$direction eq "out"} {set drivers [add_to_collection $drivers $obj]}
    }
    if {[sizeof_collection $loads] < 2 || [sizeof_collection $drivers] != 1} {incr skipped; continue}
    set driver_name [get_object_name $drivers]
    if {[info exists seen_drivers($driver_name)]} {continue}
    set seen_drivers($driver_name) 1
    set count [sizeof_collection $loads]
    set subset [index_collection $loads 0 [expr {($count / 2) - 1}]]
    set parent [file dirname $name]
    if {$parent ne "."} {current_instance $parent}
    set new [insert_buffer $subset $buf_ref -new_cell_names post_fanout_$seq -new_net_names post_fanout_net_$seq]
    if {[sizeof_collection $new] == 0} {error "insert_buffer failed for $name"}
    set_size_only $new true
    current_instance
    incr seq
}

puts "FANOUT_FIX inserted=$seq skipped=$skipped"
if {$seq > 0} {
    legalize_placement -incremental -timing
    bds_pg_connect
    save_mw_cel -as fanout_fixed
}

redirect -file $ROOT/reports/fanout/after.rpt {
    report_constraint -max_fanout -all_violators -nosplit -significant_digits 6
}