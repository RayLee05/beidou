# Pre-step in DC: Deterministically remove pre-layout ZeroWireload DEL250MD1BWP40P140 hold buffers
# from logic_synth/output/final.v prior to ICC Milkyway import (avoids MWDC-101 pre-uniquify limitation).
set_app_var sh_continue_on_error false

set ROOT /temp2/proj/zyf/beidou/physical_design
set LIB  /temp2/proj/yj/beidou/syn/lib/tsmc28
set TOP  bds_bb_6ch_pad_top

set STD_DIR $LIB/logic/selected_db
set PAD_DIR $LIB/pad/timing_nldm/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a
set STD_SS  tcbn28hpcplusbwp40p140ssg0p81v125c.db
set PAD_SS  tphn28hpcpgv18ssg0p81v1p62v125c.db

set_app_var search_path [concat [list $STD_DIR $PAD_DIR] [get_app_var search_path]]
set_app_var target_library [list $STD_SS]
set_app_var link_library [list * $STD_SS $PAD_SS]

file mkdir $ROOT/reports/init

read_verilog $ROOT/inputs/final.v
current_design $TOP
if {![link]} {
    error "FATAL: DC link of final.v failed"
}

redirect -file $ROOT/reports/init/dc_area_before_del250_strip.rpt {report_area -hierarchy}

set t0 [clock seconds]
set total_removed_defs 0
set total_removed_cells 0
foreach_in_collection d [get_designs *] {
    set dname [get_object_name $d]
    current_design $dname
    set del_cells [get_cells -quiet -filter "ref_name == DEL250MD1BWP40P140"]
    set cnt [sizeof_collection $del_cells]
    if {$cnt > 0} {
        puts "INFO: \[DC\] Removing $cnt DEL250MD1BWP40P140 cells in module $dname"
        remove_buffer $del_cells
        incr total_removed_defs
        incr total_removed_cells $cnt
    }
}
set t1 [clock seconds]
puts "INFO: \[DC\] Removed $total_removed_cells module-level DEL250 buffers across $total_removed_defs modules in [expr {$t1 - $t0}] s"

current_design $TOP
if {![link]} {
    error "FATAL: DC post-strip link failed"
}

set rem [sizeof_collection [get_cells -quiet -hierarchical -filter "ref_name == DEL250MD1BWP40P140"]]
puts "INFO: \[DC\] Remaining hierarchical DEL250MD1BWP40P140 cells = $rem"
if {$rem != 0} {
    error "FATAL: Expected 0 DEL250 cells remaining, got $rem"
}

redirect -file $ROOT/reports/init/dc_area_after_del250_strip.rpt {report_area -hierarchy}
change_names -rules verilog -hierarchy
write -format verilog -hierarchy -output $ROOT/inputs/final_prelayout_clean.v

puts "DC_STRIP_COMPLETE"
exit 0
