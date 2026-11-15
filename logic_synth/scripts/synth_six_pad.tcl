# Six-channel pad-top synthesis at SS max / FF min using shared-channel bottom-up
# mapping: maps the 6-times-instantiated channel design once, then maps the core
# glue and 111 real PDDW04SDGZ_H_G signal PADs under constraints/pad_interface.sdc.
set ::env(SYNTH_CORNER) SS
set ::env(SYNTH_PAD) 1
source scripts/library.tcl

proc main {} {
    global CORE_SS CORE_FF PAD_SS PAD_FF
    set requested 16
    if {[info exists ::env(MAX_CORES)]} { set requested $::env(MAX_CORES) }
    set available [string trim [exec /usr/bin/getconf _NPROCESSORS_ONLN]]
    set used [expr {min(16, min($requested, $available))}]
    set_host_options -max_cores $used
    puts "HOST_CORES requested=$requested available=$available configured=$used"

    file mkdir build/six_pad output/six_pad reports/six_pad
    define_design_lib WORK -path build/six_pad

    set RTL {}
    set f [open rtl/core.f r]
    while {[gets $f line] >= 0} {
        set line [string trim $line]
        if {$line ne "" && ![string match +* $line] && ![string match //* $line]} {
            lappend RTL $line
        }
    }
    close $f

    if {![analyze -format sverilog $RTL]} { error "Core RTL analysis failed" }
    if {![analyze -format sverilog -define SYNTH_PG_BIND rtl/bds_bb_6ch_pad_top.sv]} {
        error "Pad-top RTL analysis failed"
    }
    if {![elaborate bds_bb_6ch_pad_top]} { error "Pad-top elaboration failed" }
    current_design bds_bb_6ch_pad_top
    if {![link]} { error "Pad-top link failed (unresolved reference)" }

    # Remove unconnected logical PG placeholders so exported netlist matches the
    # 5-pin tphn28hpcpgv18.v PAD simulation model specified in PAD库使用说明.docx.
    remove_port [get_ports -quiet {POC VDD VSS VDDPST VSSPST}]
    foreach_in_collection pn [get_nets -quiet {POC VDD VSS VDDPST VSSPST}] { remove_net $pn }

    set cores [get_cells -hierarchical -filter {ref_name == bds_bb_6ch_core}]
    set ch_cells [get_cells -hierarchical -filter {ref_name =~ bds_channel*}]
    set pads [get_cells -hierarchical -filter {ref_name == PDDW04SDGZ_H_G}]
    puts "SIX_PAD_ELAB cores=[sizeof_collection $cores] channels=[sizeof_collection $ch_cells] pads=[sizeof_collection $pads]"
    if {[sizeof_collection $cores] != 1} { error "Expected 1 bds_bb_6ch_core instance" }
    if {[sizeof_collection $ch_cells] != 6} { error "Expected 6 bds_channel instances" }
    if {[sizeof_collection $pads] != 111} { error "Expected 111 PDDW04SDGZ_H_G signal PADs" }

    set ch_design [get_attribute [index_collection $ch_cells 0] ref_name]
    puts "SHARED_CHANNEL_DESIGN=$ch_design"

    set ss_name [file rootname [file tail $CORE_SS]]
    set ff_name [file rootname [file tail $CORE_FF]]
    set pad_ss_name [file rootname [file tail $PAD_SS]]
    set pad_ff_name [file rootname [file tail $PAD_FF]]

    # Step 1: Map the shared single-channel design once at SS max / FF min
    # (without set_fix_hold so Stage 1 preserves genuine pre-hold-repair timing).
    current_design $ch_design
    uniquify
    if {![link]} { error "Channel link failed" }
    set_min_library $CORE_SS -min_version $CORE_FF
    set_operating_conditions -analysis_type bc_wc \
        -max ssg0p81v125c -max_library $ss_name \
        -min ffg0p99vm40c -min_library $ff_name
    create_clock -name clk -period 61.0948191593 -waveform {0 30.5474095797} [get_ports clk]
    set_clock_uncertainty 0.5 [get_clocks clk]
    set_clock_transition 0.2 [get_clocks clk]
    set_propagated_clock [get_clocks clk]
    set ch_in [remove_from_collection [all_inputs] [get_ports {clk rst_n}]]
    set_input_delay -clock clk -max 8.0 $ch_in
    set_input_delay -clock clk -min 0.2 $ch_in
    set_input_delay -clock clk -max 33.0 [get_ports rst_n]
    set_input_delay -clock clk -min 30.0 [get_ports rst_n]
    set_input_transition 0.2 [all_inputs]
    set_output_delay -clock clk -max 8.0 [all_outputs]
    set_output_delay -clock clk -min -0.5 [all_outputs]
    set_load 0.05 [all_outputs]
    set_max_transition 1.0 [current_design]
    set_max_capacitance 0.1 [current_design]
    set_max_fanout 16 [current_design]
    set_auto_disable_drc_nets -clock false -on_clock_network false
    set_fix_multiple_port_nets -all -buffer_constants

    puts "CHANNEL_COMPILE_START time=[clock seconds]"
    if {![compile_ultra -no_autoungroup]} { error "Channel SS/FF mapping failed" }
    puts "CHANNEL_COMPILE_DONE time=[clock seconds]"
    write -format ddc -hierarchy -output output/six_pad/channel_initial.ddc

    # Step 2: Lock the mapped channel, map 6-channel core glue + PAD top under pad_interface.sdc.
    set_dont_touch [get_designs $ch_design] true
    current_design bds_bb_6ch_pad_top
    if {![link]} { error "Top re-link failed" }
    set_dont_touch [get_cells -hierarchical -filter {ref_name == PDDW04SDGZ_H_G}] true
    set_min_library $CORE_SS -min_version $CORE_FF
    set_min_library $PAD_SS -min_version $PAD_FF
    set_operating_conditions -analysis_type bc_wc \
        -max ssg0p81v125c -max_library $ss_name \
        -min ffg0p99vm40c -min_library $ff_name

    source constraints/pad_interface.sdc
    # Keep Stage 1 as genuine pre-hold-repair baseline; finalize_six_pad.tcl performs
    # area optimization + explicit hold/DRC closure and records before/after reports.
    remove_attribute -quiet [get_clocks clk] fix_hold
    set_auto_disable_drc_nets -clock false -on_clock_network false
    set_fix_multiple_port_nets -all -buffer_constants

    puts "TOP_COMPILE_START time=[clock seconds]"
    if {![compile_ultra -no_autoungroup]} { error "Top glue mapping failed" }
    puts "TOP_COMPILE_DONE time=[clock seconds]"

    set unmapped [sizeof_collection [get_cells -hierarchical -filter "is_unmapped == true"]]
    set pad_cnt  [sizeof_collection [get_cells -hierarchical -filter {ref_name == PDDW04SDGZ_H_G}]]
    set ch_cnt   [sizeof_collection [get_cells -hierarchical -filter "ref_name == $ch_design"]]
    puts "SIX_PAD_CHECK unmapped=$unmapped pads=$pad_cnt channels=$ch_cnt"
    if {$unmapped != 0} { error "Unmapped cells remain: $unmapped" }
    if {$pad_cnt != 111} { error "Signal pad count changed: $pad_cnt" }
    if {$ch_cnt != 6} { error "Shared channel instance count changed: $ch_cnt" }

    remove_attribute -quiet [get_designs $ch_design] dont_touch

    redirect reports/six_pad/design_environment.rpt { report_design }
    redirect reports/six_pad/check_design.rpt { check_design }
    redirect reports/six_pad/check_timing.rpt { check_timing }
    redirect reports/six_pad/qor.rpt { report_qor }
    redirect reports/six_pad/area.rpt { report_area -hierarchy }
    redirect reports/six_pad/setup.rpt { report_timing -delay_type max -max_paths 20 }
    redirect reports/six_pad/hold.rpt { report_timing -delay_type min -max_paths 20 }
    redirect reports/six_pad/constraints.rpt {
        report_constraint -all_violators -max_delay -min_delay -max_transition -max_capacitance -max_fanout
    }

    write -format ddc -hierarchy -output output/six_pad/baseline.ddc
    write -format verilog -hierarchy -output output/six_pad/baseline.v
    write_sdc -nosplit output/six_pad/baseline.sdc
    puts "SIX_PAD_DONE"
}

if {[catch {main} message]} {
    puts stderr "FATAL: $message"
    puts stderr $::errorInfo
    exit 1
}
exit 0
