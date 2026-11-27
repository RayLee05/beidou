# Stage 2: Floorplan, I/O Ring, Channel Soft Bounds, and Power Network Synthesis
source /temp2/proj/zyf/beidou/physical_design/scripts/00_common.tcl

file mkdir $ROOT/reports/floorplan
file mkdir $ROOT/results

open_mw_lib $MW_LIB
open_mw_cel init
bds_setup_rc
remove_propagated_clock -all

# 1. Create 16 Supply PADs (4 per side; PD_vddio_1 is PVDD2POC_H_G to drive POC) and 4 Corner Cells
for {set side 1} {$side <= 4} {incr side} {
    foreach {kind ref} {vdd PVDD1DGZ_H_G vss PVSS1DGZ_H_G vddio PVDD2DGZ_H_G vssio PVSS2DGZ_H_G} {
        if {$side == 1 && $kind eq "vddio"} {
            set ref PVDD2POC_H_G
        }
        create_cell PD_${kind}_${side} $ref
    }
}

set cside 0
foreach corner {ul ur lr ll} {
    create_cell PD_corner_${corner} PCORNER_G
    incr cside
    set_pad_physical_constraints -pad_name PD_corner_${corner} -side $cside
}

proc bds_constrain_side {side sig_pads} {
    set n [llength $sig_pads]
    set order 0
    set idx 0
    foreach kind {vdd vss vddio vssio} {
        set stop [expr {int(($idx * $n) / 3.0)}]
        while {[llength $sig_pads] > ($n - $stop)} {
            incr order
            set_pad_physical_constraints -pad_name [lindex $sig_pads 0] -side $side -order $order
            set sig_pads [lrange $sig_pads 1 end]
        }
        incr order
        set_pad_physical_constraints -pad_name PD_${kind}_${side} -side $side -order $order
        incr idx
    }
    foreach name $sig_pads {
        incr order
        set_pad_physical_constraints -pad_name $name -side $side -order $order
    }
}

# Side 1 (Left): cfg_bins[0..7], clk/rst_n/IF[1:0] centered, cfg_valid/cfg_channel/cfg_enable/cfg_prn (23 signal PADs)
set side1_pads {}
for {set i 0} {$i <= 7} {incr i} { lappend side1_pads g_input_pad_${i}__u_pad }
foreach i {86 85 84 83 82 81 80 79 78 77 76 75 74 73 72} { lappend side1_pads g_input_pad_${i}__u_pad }

# Side 2 (Top): cfg_dop_min[0..31] (32 signal PADs)
set side2_pads {}
for {set i 40} {$i <= 71} {incr i} { lappend side2_pads g_input_pad_${i}__u_pad }

# Side 3 (Right): 24 Channel Outputs grouped by ch0..ch5 (capture_ok, bit_sync_ok, nav_data, nav_valid)
set side3_pads {}
for {set ch 0} {$ch < 6} {incr ch} {
    lappend side3_pads g_output_pad_[expr {18 + $ch}]__u_pad
    lappend side3_pads g_output_pad_[expr {12 + $ch}]__u_pad
    lappend side3_pads g_output_pad_[expr {6 + $ch}]__u_pad
    lappend side3_pads g_output_pad_${ch}__u_pad
}

# Side 4 (Bottom): cfg_dop_step[0..31] (32 signal PADs)
set side4_pads {}
for {set i 8} {$i <= 39} {incr i} { lappend side4_pads g_input_pad_${i}__u_pad }

if {[expr {[llength $side1_pads] + [llength $side2_pads] + [llength $side3_pads] + [llength $side4_pads]}] != 111} {
    error "FATAL: Signal PAD list count mismatch"
}

bds_constrain_side 1 $side1_pads
bds_constrain_side 2 $side2_pads
bds_constrain_side 3 $side3_pads
bds_constrain_side 4 $side4_pads

# 2. Create Core Floorplan: 1820.0 x 1819.8 um (13000 x 2022 unit tiles, ~54.7% initial utilization), 30 um io2core
create_floorplan \
    -control_type width_and_height \
    -core_width 1820.0 \
    -core_height 1819.8 \
    -left_io2core 30.0 \
    -right_io2core 30.0 \
    -bottom_io2core 30.0 \
    -top_io2core 30.0 \
    -start_first_row

# Fill IO Ring gaps so VDD/VSS/VDDPST/VSSPST/POC abutment rails are continuous
insert_pad_filler \
    -cell {PFILLER20_G PFILLER10_G PFILLER5_G PFILLER1_G PFILLER05_G PFILLER0005_G} \
    -overlap_cell PFILLER0005_G \
    -prefix PD_fill_

set_dont_touch_placement [get_cells -all -filter "ref_name =~ P*"]

# 3. Soft Placement Bounds for the 6 Channels (2x3 grid in Core [140..1960, 140..1959.8])
# Leaves left margin [140..240] for shared IF/config/clock spine distribution
set x_splits {{240.0 1100.0} {1100.0 1960.0}}
set y_splits {{140.0 746.6} {746.6 1353.2} {1353.2 1959.8}}
for {set ch 0} {$ch < 6} {incr ch} {
    set col [expr {$ch / 3}]
    set row [expr {$ch % 3}]
    set x0 [lindex [lindex $x_splits $col] 0]
    set x1 [lindex [lindex $x_splits $col] 1]
    set y0 [lindex [lindex $y_splits $row] 0]
    set y1 [lindex [lindex $y_splits $row] 1]
    set ch_cells [get_cells -quiet -hierarchical -filter "full_name =~ u_core/g_ch_${ch}__u_channel/* && is_hierarchical == false"]
    if {[sizeof_collection $ch_cells] > 0} {
        create_bounds -name bound_ch${ch} -coordinate [list [list $x0 $y0] [list $x1 $y1]] -type soft $ch_cells
    }
}

# 4. Logical PG Connection & Physical Power Network Synthesis (M8/M9 Ring + Straps + M1 Stdcell Rails)
bds_pg_connect

create_rectangular_rings \
    -nets {VDD VSS} \
    -left_segment_layer M8 -right_segment_layer M8 \
    -top_segment_layer M9 -bottom_segment_layer M9 \
    -left_segment_width 5.0 -right_segment_width 5.0 \
    -top_segment_width 5.0 -bottom_segment_width 5.0 \
    -left_offset 4.0 -right_offset 4.0 \
    -bottom_offset 4.0 -top_offset 4.0

create_power_straps \
    -direction vertical -start_at 180.0 -nets {VDD VSS} -layer M8 \
    -width 2.0 -configure step_and_stop -step 80.0 -stop 1920.0 -pitch_within_group 6.0

create_power_straps \
    -direction horizontal -start_at 180.0 -nets {VDD VSS} -layer M9 \
    -width 2.0 -configure step_and_stop -step 80.0 -stop 1920.0 -pitch_within_group 6.0

preroute_instances \
    -connect_instances specified \
    -cells [get_cells -all "PD_vdd_* PD_vss_*"] \
    -select_net_by_type specified -nets {VDD VSS} \
    -primary_routing_layer specified \
    -specified_horizontal_layer M9 -specified_vertical_layer M8

preroute_standard_cells \
    -connect horizontal -fill_empty_rows \
    -port_filter_mode off -cell_master_filter_mode off \
    -cell_instance_filter_mode off -voltage_area_filter_mode off

set_ignored_layers -min_routing_layer M2 -max_routing_layer M7

# Record Floorplan Geometry & PAD Table
set gf [open $ROOT/reports/floorplan/geometry.rpt w]
puts $gf "DIE_BBOX  [get_attribute [get_die_area] bbox]"
puts $gf "CORE_BBOX [get_attribute [get_core_area] bbox]"
puts $gf "SIGNAL_PADS 111"
puts $gf "SUPPLY_PADS 16"
puts $gf "CORNER_PADS 4"
puts $gf "FILLER_PADS [sizeof_collection [get_cells -all PD_fill_*]]"
close $gf

set pf [open $ROOT/reports/floorplan/pad_placement.tsv w]
puts $pf "CELL\tREF\tBBOX\tORIENTATION"
foreach_in_collection c [get_cells -all -filter "ref_name =~ P* && ref_name !~ PFILLER*"] {
    puts $pf "[get_object_name $c]\t[get_attribute $c ref_name]\t[get_attribute $c bbox]\t[get_attribute $c orientation]"
}
close $pf

redirect -file $ROOT/reports/floorplan/pg_nets.rpt        {report_pg_net}
redirect -file $ROOT/reports/floorplan/pg_verify.rpt      {verify_pg_nets}
redirect -file $ROOT/reports/floorplan/pre_place_check.rpt {check_physical_design -stage pre_place_opt}

save_mw_cel -as floorplan
write_def -output $ROOT/results/floorplan.def
bds_write_stage_reports floorplan

puts "STAGE_COMPLETE floorplan"
exit 0
