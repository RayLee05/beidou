# Post-synthesis area optimization, DRC/hold closure, and final export on
# output/six_pad/baseline.ddc (SS max / FF min, shared-channel hierarchy).
set ::env(SYNTH_CORNER) SS
set ::env(SYNTH_PAD) 1
source scripts/library.tcl

proc save_stage_reports {dir is_final} {
    file mkdir $dir
    redirect $dir/check_design.rpt { check_design }
    redirect $dir/check_timing.rpt { check_timing }
    redirect $dir/design_environment.rpt { report_design }
    redirect $dir/qor.rpt { report_qor }
    redirect $dir/area.rpt { report_area -hierarchy }
    redirect $dir/cells.rpt { report_reference -hierarchy }
    redirect $dir/setup.rpt { report_timing -delay_type max -max_paths 20 -significant_digits 6 }
    redirect $dir/hold.rpt { report_timing -delay_type min -max_paths 20 -significant_digits 6 }
    if {$is_final} {
        redirect $dir/constraints.rpt {
            report_constraint -all_violators -verbose -significant_digits 6 -nosplit
        }
    } else {
        redirect $dir/constraints.rpt {
            report_constraint -all_violators -max_delay -max_transition -max_capacitance -max_fanout -significant_digits 6 -nosplit
        }
    }
    redirect $dir/reset_and_pulse.rpt {
        echo "=== MIN PULSE WIDTH & PERIOD ==="
        report_constraint -min_pulse_width -min_period -all_violators -verbose -significant_digits 6 -nosplit
        echo "=== RESET RECOVERY (MAX) ==="
        report_timing -from [get_ports rst_n] -delay_type max -max_paths 5 -significant_digits 6
        echo "=== RESET REMOVAL (MIN) ==="
        report_timing -from [get_ports rst_n] -delay_type min -max_paths 5 -significant_digits 6
    }
}

proc repair_remaining_hold {ss_lib unit_delay} {
    # Fast polish pass after bulk channel hold buffering (~0 or tiny residual paths).
    set scale [expr {$unit_delay / 0.245}]
    set choices [list \
        [list [expr {0.010 * $scale}] DEL025D1BWP40P140] \
        [list [expr {0.030 * $scale}] DEL050MD1BWP40P140] \
        [list [expr {0.068 * $scale}] DEL075MD1BWP40P140] \
        [list [expr {0.090 * $scale}] DEL100MD1BWP40P140] \
        [list [expr {0.142 * $scale}] DEL150MD1BWP40P140] \
        [list [expr {0.192 * $scale}] DEL200MD1BWP40P140] \
        [list [expr {0.245 * $scale}] DEL250MD1BWP40P140]]
    for {set iter 0} {$iter < 6} {incr iter} {
        current_design bds_bb_6ch_pad_top
        set bad [get_timing_paths -delay_type min -slack_lesser_than 0.020 -nworst 1 -max_paths 50000]
        set nbad [sizeof_collection $bad]
        puts "FINAL_HOLD_SCAN iter=$iter count=$nbad time=[clock seconds]"
        if {$nbad == 0} { return }
        array unset need
        array unset des_cache
        foreach_in_collection p $bad {
            set ep [get_attribute $p endpoint]
            set ep_class [get_attribute -quiet $ep object_class]
            set slack [get_attribute $p slack]
            set req [expr {0.030 - $slack}]
            if {$ep_class eq "port"} {
                set pnet [get_nets -of_objects $ep]
                set pad_cells [filter_collection [get_cells -of_objects [get_pins -of_objects $pnet]] {ref_name == PDDW04SDGZ_H_G}]
                if {[sizeof_collection $pad_cells] == 1} {
                    set ipin "[get_object_name $pad_cells]/I"
                    set key [list bds_bb_6ch_pad_top $ipin]
                    if {![info exists need($key)] || $req > $need($key)} { set need($key) $req }
                }
                continue
            }
            set name [get_object_name $ep]
            set parts [split $name /]
            if {[llength $parts] < 2} { continue }
            set pin_leaf [lindex $parts end]
            if {$pin_leaf in {CDN SDN RD SD RN SN}} {
                set rst_drv [get_pins -quiet -of_objects [get_nets -quiet core_rst_n] -filter "pin_direction == out"]
                if {[sizeof_collection $rst_drv] == 1} {
                    set rpin [get_object_name $rst_drv]
                    set key [list bds_bb_6ch_pad_top $rpin]
                    if {![info exists need($key)] || $req > $need($key)} { set need($key) $req }
                }
                continue
            }
            if {$pin_leaf ni {D E SI SE}} {
                puts "FINAL_HOLD_SKIP_NONDATA endpoint=$name slack=$slack"
                continue
            }
            set local [join [lrange $parts end-1 end] /]
            set parent [join [lrange $parts 0 end-2] /]
            if {$parent eq ""} {
                set dname bds_bb_6ch_pad_top
            } elseif {[info exists des_cache($parent)]} {
                set dname $des_cache($parent)
            } else {
                set dname [get_attribute [get_cells -quiet $parent] ref_name]
                set des_cache($parent) $dname
            }
            set key [list $dname $local]
            if {![info exists need($key)] || $req > $need($key)} { set need($key) $req }
        }
        if {[array size need] == 0} {
            puts "FINAL_HOLD_NO_INSERTABLE_PINS remaining=$nbad"
            return
        }
        array unset batches
        foreach key [array names need] {
            set r $need($key)
            if {$r <= $unit_delay} {
                set ncells 1
                set chosen DEL250MD1BWP40P140
                foreach c $choices {
                    if {[lindex $c 0] >= $r} {
                        set chosen [lindex $c 1]
                        break
                    }
                }
            } else {
                set chosen DEL250MD1BWP40P140
                set ncells [expr {int(ceil($r / $unit_delay))}]
            }
            lappend batches([list [lindex $key 0] $chosen $ncells]) [lindex $key 1]
        }
        set total_ins 0
        foreach bkey [lsort [array names batches]] {
            set dname  [lindex $bkey 0]
            set cell   [lindex $bkey 1]
            set ncells [lindex $bkey 2]
            current_design $dname
            set plist $batches($bkey)
            set pins [get_pins -quiet $plist]
            set npins [sizeof_collection $pins]
            if {$npins > 0} {
                if {$dname eq "bds_bb_6ch_pad_top"} {
                    foreach raw_pin $plist {
                        set p_obj [get_pins -quiet $raw_pin]
                        if {[sizeof_collection $p_obj] == 0} { continue }
                        if {[get_attribute $p_obj pin_direction] eq "out"} {
                            set loads [remove_from_collection [get_pins -leaf -of_objects [get_nets -of_objects $p_obj]] $p_obj]
                            if {[sizeof_collection $loads] > 0} {
                                insert_buffer $loads $ss_lib/$cell -no_of_cells $ncells -new_cell_names HOLD_RST_${iter}_${ncells} -new_net_names HOLD_RST_NET_${iter}_${ncells}
                                incr total_ins $ncells
                            }
                        } else {
                            insert_buffer $p_obj $ss_lib/$cell -no_of_cells $ncells -new_cell_names HOLD_OUT_${iter}_${ncells} -new_net_names HOLD_OUT_NET_${iter}_${ncells}
                            incr total_ins $ncells
                        }
                    }
                } else {
                    insert_buffer $pins $ss_lib/$cell -no_of_cells $ncells -new_cell_names HOLD_FIX_${iter}_${ncells} -new_net_names HOLD_NET_${iter}_${ncells}
                    incr total_ins [expr {$npins * $ncells}]
                }
            }
        }
        current_design bds_bb_6ch_pad_top
        puts "FINAL_HOLD_INSERTED iter=$iter unique_pins=[array size need] cells=$total_ins time=[clock seconds]"
    }
}

proc main {} {
    global CORE_SS CORE_FF PAD_SS PAD_FF
    set requested 16
    if {[info exists ::env(MAX_CORES)]} { set requested $::env(MAX_CORES) }
    set available [string trim [exec /usr/bin/getconf _NPROCESSORS_ONLN]]
    set_host_options -max_cores [expr {min(16, min($requested, $available))}]

    if {![file readable output/six_pad/baseline.ddc]} {
        error "Missing output/six_pad/baseline.ddc"
    }
    read_ddc output/six_pad/baseline.ddc
    current_design bds_bb_6ch_pad_top
    if {![link]} { error "Link of six_pad baseline failed" }

    remove_attribute -quiet [get_designs -quiet bds_channel*] dont_touch

    set ss_name [file rootname [file tail $CORE_SS]]
    set ff_name [file rootname [file tail $CORE_FF]]
    set delay_cell $ss_name/DEL250MD1BWP40P140

    if {[sizeof_collection [get_cells -hierarchical -filter {ref_name == PDDW04SDGZ_H_G}]] != 111} {
        error "Expected 111 signal PADs"
    }
    set_dont_touch [get_cells -hierarchical -filter {ref_name == PDDW04SDGZ_H_G}] true
    set_min_library $CORE_SS -min_version $CORE_FF
    set_min_library $PAD_SS -min_version $PAD_FF
    set_operating_conditions -analysis_type bc_wc \
        -max ssg0p81v125c -max_library $ss_name \
        -min ffg0p99vm40c -min_library $ff_name

    source constraints/pad_interface.sdc
    set core_designs [remove_from_collection [get_designs *] [get_designs bds_bb_6ch_pad_top]]
    if {[sizeof_collection $core_designs] > 0} {
        set_max_transition 1.0 $core_designs
        set_max_capacitance 0.1 $core_designs
        set_max_fanout 16 $core_designs
    }
    set_auto_disable_drc_nets -clock false -on_clock_network false
    set_fix_multiple_port_nets -all -buffer_constants

    # Stage 1: pre-area-opt, pre-hold-repair snapshot on bds_bb_6ch_pad_top (skip if already saved).
    if {![file readable reports/stage1_initial/qor.rpt]} {
        puts "STAGE1_SNAPSHOT_START time=[clock seconds]"
        update_timing
        save_stage_reports reports/stage1_initial 0
    } else {
        puts "STAGE1_SNAPSHOT_REUSED"
    }

    # Stage 2: area optimization across shared channel and top while preserving 6 channels & 111 PADs.
    set ch_cells [get_cells -hierarchical -filter {ref_name =~ bds_channel*}]
    set ch_design [get_attribute [index_collection $ch_cells 0] ref_name]
    if {[file readable output/six_pad/stage2_area_opt.ddc]} {
        puts "STAGE2_CHECKPOINT_REUSED"
        remove_design -all
        read_ddc output/six_pad/stage2_area_opt.ddc
        current_design bds_bb_6ch_pad_top
        link
        set_dont_touch [get_cells -hierarchical -filter {ref_name == PDDW04SDGZ_H_G}] true
        set_min_library $CORE_SS -min_version $CORE_FF
        set_min_library $PAD_SS -min_version $PAD_FF
        set_operating_conditions -analysis_type bc_wc \
            -max ssg0p81v125c -max_library $ss_name \
            -min ffg0p99vm40c -min_library $ff_name
        source constraints/pad_interface.sdc
        set core_designs [remove_from_collection [get_designs *] [get_designs bds_bb_6ch_pad_top]]
        set_max_transition 1.0 $core_designs
        set_max_capacitance 0.1 $core_designs
        set_max_fanout 16 $core_designs
    } else {
        puts "STAGE2_AREA_OPT_START time=[clock seconds]"
        current_design $ch_design
        optimize_netlist -area
        current_design bds_bb_6ch_pad_top
        optimize_netlist -area

        current_design $ch_design
        compile_ultra -incremental -no_autoungroup -only_design_rule
        current_design bds_bb_6ch_pad_top
        set_dont_touch [get_designs $ch_design] true
        compile_ultra -incremental -no_autoungroup -only_design_rule
        remove_attribute -quiet [get_designs $ch_design] dont_touch

        update_timing
        save_stage_reports reports/stage2_area_opt 0
        write -format ddc -hierarchy -output output/six_pad/stage2_area_opt.ddc
    }

    # Stage 3: Fast vectorized C-level hold repair on the shared channel (1/6th of chip, ~20s)
    # plus PAD core-side output pins, followed by targeted polish for any residual path.
    puts "STAGE3_BULK_HOLD_START time=[clock seconds]"
    current_design $ch_design
    set ch_dpins [all_registers -data_pins]
    puts "CHANNEL_DATA_PINS=[sizeof_collection $ch_dpins]"
    insert_buffer $ch_dpins $delay_cell -no_of_cells 5 -new_cell_names HOLD_CH -new_net_names HOLD_CH_NET
    puts "STAGE3_BULK_CHANNEL_DONE time=[clock seconds]"

    current_design bds_bb_6ch_pad_top
    set out_pad_ipins [get_pins -quiet g_output_pad[*].u_pad/I]
    if {[sizeof_collection $out_pad_ipins] > 0} {
        insert_buffer $out_pad_ipins $delay_cell -no_of_cells 3 -new_cell_names HOLD_PAD_OUT -new_net_names HOLD_PAD_OUT_NET
    }
    puts "STAGE3_BULK_PAD_OUT_DONE time=[clock seconds]"

    update_timing
    repair_remaining_hold $ss_name 0.245

    puts "STAGE3B_SS_HOLD_CHECK time=[clock seconds]"
    set_operating_conditions -analysis_type bc_wc \
        -max ssg0p81v125c -max_library $ss_name \
        -min ssg0p81v125c -min_library $ss_name
    update_timing
    repair_remaining_hold $ss_name 0.500

    set_operating_conditions -analysis_type bc_wc \
        -max ssg0p81v125c -max_library $ss_name \
        -min ffg0p99vm40c -min_library $ff_name
    update_timing
    repair_remaining_hold $ss_name 0.245
    update_timing

    set final_setup_bad [sizeof_collection [get_timing_paths -delay_type max -slack_lesser_than 0.0 -nworst 1 -max_paths 100000]]
    set final_hold_bad  [sizeof_collection [get_timing_paths -delay_type min -slack_lesser_than 0.0 -nworst 1 -max_paths 100000]]
    puts "FINAL_TIMING_CHECK setup_violators=$final_setup_bad hold_violators=$final_hold_bad time=[clock seconds]"

    if {[sizeof_collection [get_cells -hierarchical -filter "is_unmapped == true"]] != 0} {
        error "Unmapped cells in final design"
    }
    if {[sizeof_collection [get_cells -hierarchical -filter {ref_name == PDDW04SDGZ_H_G}]] != 111} {
        error "PAD count changed during finalization"
    }
    if {[sizeof_collection [get_cells -hierarchical -filter "ref_name == $ch_design"]] != 6} {
        error "Channel count changed during finalization"
    }

    change_names -rules verilog -hierarchy
    save_stage_reports reports/final 1

    if {$final_setup_bad != 0 || $final_hold_bad != 0} {
        write -format ddc -hierarchy -output output/six_pad/unclosed_debug.ddc
        error "Timing not closed before export: setup_violators=$final_setup_bad hold_violators=$final_hold_bad"
    }

    write -format verilog -hierarchy -output output/final.v
    write -format ddc -hierarchy -output output/final.ddc
    write_sdc -nosplit output/final.sdc
    puts "FINAL_DESIGN_EXPORTED"
}

if {[catch {main} msg]} {
    puts stderr "FATAL: $msg"
    puts stderr $::errorInfo
    exit 1
}
exit 0
