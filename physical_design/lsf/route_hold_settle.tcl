# Post-route hold cleanup (from yj/settle_hold): local buffers or incremental -only_hold_time.
global ROOT ROUTE_EFFORT
file mkdir $ROOT/reports/route

set buf_ref [get_lib_cells -quiet */BUFFD1BWP40P140]
if {[sizeof_collection $buf_ref] == 0} {
    puts "WARN: BUFFD1BWP40P140 missing; skip hold_settle"
    return
}

array set settle_clock_pins {}
foreach_in_collection pin [all_fanout -clock_tree -flat] {
    set settle_clock_pins([get_object_name $pin]) 1
}

if {[info exists ::env(LSB_JOBID)]} {
    set hold_tag "hold_$::env(LSB_JOBID)"
} else {
    set hold_tag "hold_local"
}

set settle_changes 0
for {set pass 1} {$pass <= 2} {incr pass} {
    set path $ROOT/reports/route/hold_settle_${pass}.rpt
    redirect -file $path {report_constraint -min_delay -all_violators -nosplit -significant_digits 6}
    set f [open $path r]
    set text [read $f]
    close $f
    set endpoints {}
    foreach line [split $text \n] {
        if {[regexp {^\s+(\S+)\s+.*\(VIOLATED} $line match name]} {
            lappend endpoints $name
        }
    }
    set endpoints [lsort -unique $endpoints]
    puts "HOLD_SETTLE pass=$pass violations=[llength $endpoints]"
    if {[llength $endpoints] == 0} {break}

    if {[llength $endpoints] > 32} {
        puts "INFO: Many hold violations; incremental -only_hold_time effort=$ROUTE_EFFORT"
        set_fix_hold [all_clocks]
        route_opt -incremental -effort $ROUTE_EFFORT -only_hold_time
        incr settle_changes
        continue
    }

    set seq 0
    foreach name $endpoints {
        if {[info exists settle_clock_pins($name)]} {continue}
        set pin [get_pins -quiet -exact $name]
        if {[sizeof_collection $pin] != 1} {continue}
        if {[get_attribute $pin direction] ne "in"} {continue}
        set parent [file dirname [file dirname $name]]
        if {$parent ne "."} {current_instance $parent}
        set new [insert_buffer $pin $buf_ref -new_cell_names ${hold_tag}_${pass}_${seq} -new_net_names ${hold_tag}_net_${pass}_${seq}]
        if {[sizeof_collection $new] == 0} {error "hold buffer failed at $name"}
        set_size_only $new true
        current_instance
        incr seq
    }
    puts "HOLD_SETTLE pass=$pass buffers=$seq"
    if {$seq == 0} {break}
    incr settle_changes $seq
    legalize_placement -incremental -timing
    bds_pg_connect
    route_zrt_eco
}

puts "HOLD_SETTLE total_changes=$settle_changes"