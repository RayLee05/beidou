# Independent single-PVT STA signoff and SDF export in dc_shell for SS (max) and FF (min)
# reading the exported output/final.v and output/final.sdc without resynthesis.
set corner [expr {[info exists ::env(STA_CORNER)] ? $::env(STA_CORNER) : "ss"}]
if {$corner eq "ss"} {
    set sc ssg0p81v125c
    set pc ssg0p81v1p62v125c
    set sdf_out output/final_max.sdf
} elseif {$corner eq "ff"} {
    set sc ffg0p99vm40c
    set pc ffg0p99v1p98vm40c
    set sdf_out output/final_min.sdf
} else {
    error "Unsupported STA_CORNER=$corner (expected ss or ff)"
}

set PDK_ROOT /home/share/libs/tsmc28
if {[info exists ::env(BDS_LIB_ROOT)] && $::env(BDS_LIB_ROOT) ne ""} {
    set PDK_ROOT $::env(BDS_LIB_ROOT)
} elseif {![file isdirectory $PDK_ROOT] && [file isdirectory /temp2/proj/yj/beidou/syn/lib/tsmc28]} {
    set PDK_ROOT /temp2/proj/yj/beidou/syn/lib/tsmc28
}

set std_dir $PDK_ROOT/logic/selected_db
set pad_dir $PDK_ROOT/pad/timing_nldm/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a
set std_name tcbn28hpcplusbwp40p140$sc
set pad_name tphn28hpcpgv18$pc

# Load ONLY this corner's standard-cell and PAD .db files so every cell and PAD
# delay/check in STA and in the exported SDF comes strictly from this single corner.
set_app_var search_path [concat [list $std_dir $pad_dir] $search_path]
set_app_var target_library [list $std_dir/$std_name.db]
set_app_var link_library [list * $std_dir/$std_name.db $pad_dir/$pad_name.db dw_foundation.sldb]

proc main {} {
    global corner sc pc sdf_out std_name pad_name
    set rpt_dir reports/sta_$corner
    file mkdir $rpt_dir output build

    if {[read_verilog output/final.v] == 0} { error "Failed to read output/final.v" }
    current_design bds_bb_6ch_pad_top
    if {![link]} { error "Failed to link bds_bb_6ch_pad_top (unresolved black box)" }

    # Filter out any multi-corner set_operating_conditions line from final.sdc before
    # applying single-corner operating conditions, while keeping all timing/DRC budgets.
    set sdc_in [open output/final.sdc r]
    set sdc_tmp build/final_${corner}_clean.sdc
    set sdc_out [open $sdc_tmp w]
    while {[gets $sdc_in line] >= 0} {
        if {[string match "set_operating_conditions *" [string trimleft $line]]} { continue }
        puts $sdc_out $line
    }
    close $sdc_in
    close $sdc_out
    if {![read_sdc $sdc_tmp]} { error "Failed to read cleaned output/final.sdc" }

    if {[sizeof_collection [get_cells -hierarchical -filter {ref_name == PDDW04SDGZ_H_G}]] != 111} {
        error "Expected 111 real PDDW04SDGZ_H_G PADs"
    }

    set_operating_conditions -analysis_type bc_wc \
        -max $sc -max_library $std_name \
        -min $sc -min_library $std_name
    set_propagated_clock [get_clocks clk]

    if {[file readable output/pad_delay_align.tcl]} {
        source output/pad_delay_align.tcl
        redirect $rpt_dir/annotated_delays.rpt { report_annotated_delay -net -list_annotated -max_line 200 }
    }

    update_timing

    redirect $rpt_dir/check_design.rpt { check_design }
    redirect $rpt_dir/check_timing.rpt { check_timing }
    redirect $rpt_dir/design_environment.rpt { report_design }
    redirect $rpt_dir/qor.rpt { report_qor }
    redirect $rpt_dir/area.rpt { report_area -hierarchy }
    redirect $rpt_dir/references.rpt { report_reference -hierarchy }
    redirect $rpt_dir/constraints.rpt { report_constraint -all_violators -verbose -significant_digits 6 -nosplit }
    redirect $rpt_dir/reset_and_pulse.rpt {
        echo "=== MIN PULSE WIDTH & PERIOD ==="
        report_constraint -min_pulse_width -min_period -all_violators -verbose -significant_digits 6 -nosplit
        echo "=== RESET RECOVERY (MAX) ==="
        report_timing -from [get_ports rst_n] -delay_type max -max_paths 5 -significant_digits 6
        echo "=== RESET REMOVAL (MIN) ==="
        report_timing -from [get_ports rst_n] -delay_type min -max_paths 5 -significant_digits 6
    }
    redirect $rpt_dir/setup.rpt {
        report_timing -delay_type max -max_paths 20 -path_type full_clock_expanded -input_pins -nets -transition_time -capacitance -significant_digits 6
    }
    redirect $rpt_dir/hold.rpt {
        report_timing -delay_type min -max_paths 20 -path_type full_clock_expanded -input_pins -nets -transition_time -capacitance -significant_digits 6
    }

    set d_in [remove_from_collection [all_inputs] [get_ports clk]]
    set r_ck [all_registers -clock_pins]
    set r_d  [all_registers -data_pins]
    set d_out [all_outputs]
    foreach {cat f_col t_col} [list \
        in_to_reg  $d_in $r_d \
        reg_to_reg $r_ck $r_d \
        reg_to_out $r_ck $d_out \
        in_to_out  $d_in $d_out] {
        foreach dt {max min} {
            redirect $rpt_dir/${cat}_${dt}.rpt {
                report_timing -from $f_col -to $t_col -delay_type $dt -max_paths 5 -path_type full_clock_expanded -significant_digits 6
            }
        }
    }
    redirect $rpt_dir/std_library.rpt { report_lib $std_name }
    redirect $rpt_dir/pad_library.rpt { report_lib $pad_name }

    set total_viol 0
    foreach dt {max min} {
        set p [get_timing_paths -delay_type $dt -max_paths 1]
        set wns [expr {[sizeof_collection $p] ? [get_attribute $p slack] : "NA"}]
        set viol [sizeof_collection [get_timing_paths -delay_type $dt -slack_lesser_than 0.0 -nworst 1 -max_paths 1000000]]
        puts "STA_SUMMARY corner=$corner delay=$dt wns=$wns violators=$viol"
        incr total_viol $viol
    }

    write_sdf -version 3.0 -context verilog -significant_digits 6 $sdf_out
    if {$total_viol != 0 && ![info exists ::env(ALLOW_PRE_ALIGN_VIOL)]} {
        error "Corner $corner STA failed timing signoff: total_violators=$total_viol"
    }
    puts "STA_CORNER_DONE corner=$corner sdf=$sdf_out"
}

if {[catch {main} msg]} {
    puts stderr "FATAL: $msg"
    puts stderr $::errorInfo
    exit 1
}
exit 0
