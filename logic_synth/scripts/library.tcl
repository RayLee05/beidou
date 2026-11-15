# Library settings only. No design operations or quit; reusable by power.tcl.
# On the IC VM the foundry tree is /home/share/libs/tsmc28; on the lab cluster
# we reference the shared tree at /temp2/proj/yj/beidou/syn/lib/tsmc28 via
# BDS_LIB_ROOT or automatic fallback without copying TSMC files into git.
set PDK_ROOT /home/share/libs/tsmc28
if {[info exists ::env(BDS_LIB_ROOT)] && $::env(BDS_LIB_ROOT) ne ""} {
    set PDK_ROOT $::env(BDS_LIB_ROOT)
} elseif {![file isdirectory $PDK_ROOT] && [file isdirectory /temp2/proj/yj/beidou/syn/lib/tsmc28]} {
    set PDK_ROOT /temp2/proj/yj/beidou/syn/lib/tsmc28
}

set ALIB_CACHE /home/7902_13/beidou_runs/alib_cache_K2015
if {[info exists ::env(BDS_ALIB_CACHE)] && $::env(BDS_ALIB_CACHE) ne ""} {
    set ALIB_CACHE $::env(BDS_ALIB_CACHE)
} elseif {![file isdirectory [file dirname $ALIB_CACHE]] || ![file writable [file dirname $ALIB_CACHE]]} {
    set ALIB_CACHE [file normalize ./build/alib_cache]
}
file mkdir $ALIB_CACHE
set_app_var alib_library_analysis_path $ALIB_CACHE

set STD_DIR $PDK_ROOT/logic/selected_db
set CORE_TT $STD_DIR/tcbn28hpcplusbwp40p140tt0p9v25c.db
set CORE_SS $STD_DIR/tcbn28hpcplusbwp40p140ssg0p81v125c.db
set CORE_FF $STD_DIR/tcbn28hpcplusbwp40p140ffg0p99vm40c.db

set PAD_DIR $PDK_ROOT/pad/timing_nldm/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a
set PAD_SS $PAD_DIR/tphn28hpcpgv18ssg0p81v1p62v125c.db
set PAD_FF $PAD_DIR/tphn28hpcpgv18ffg0p99v1p98vm40c.db

set CORE_MODEL $PDK_ROOT/logic/verilog/extracted/TSMCHOME/digital/Front_End/verilog/tcbn28hpcplusbwp40p140_110a/tcbn28hpcplusbwp40p140.v
set PAD_MODEL $PDK_ROOT/pad/simulation_vlg/TSMCHOME/digital/Front_End/verilog/tphn28hpcpgv18_110a/tphn28hpcpgv18.v

foreach lib [list $CORE_TT $CORE_SS $CORE_FF] {
    if {![file readable $lib]} { error "Missing TSMC28 standard-cell library: $lib" }
}

set corner SS
if {[info exists ::env(SYNTH_CORNER)] && $::env(SYNTH_CORNER) ne ""} {
    set corner $::env(SYNTH_CORNER)
}
set use_pad 1
if {[info exists ::env(SYNTH_PAD)] && $::env(SYNTH_PAD) ne ""} {
    set use_pad $::env(SYNTH_PAD)
}

set synthetic_library [list dw_foundation.sldb]
if {$corner eq "TT"} {
    set target_library [list $CORE_TT]
    set link_library [list * $CORE_TT $CORE_SS $CORE_FF dw_foundation.sldb]
} else {
    set target_library [list $CORE_SS]
    set link_library [list * $CORE_SS $CORE_FF dw_foundation.sldb]
}

if {$use_pad eq "1"} {
    foreach lib [list $PAD_SS $PAD_FF] {
        if {![file readable $lib]} { error "Missing verified PAD library: $lib" }
    }
    # PADs are explicit instances in bds_bb_6ch_pad_top, never core mapping targets.
    set link_library [concat $link_library [list $PAD_SS $PAD_FF]]
}

set search_path [concat [list $STD_DIR $PAD_DIR ../rtl/include ../rtl/common] $search_path]
