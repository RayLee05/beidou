# Shared ICC O-2018.06-SP5 setup for bds_bb_6ch_pad_top on LSF cluster
set_app_var sh_continue_on_error false

set ROOT /temp2/proj/zyf/beidou/physical_design
set LIB  /temp2/proj/yj/beidou/syn/lib/tsmc28
set TOP  bds_bb_6ch_pad_top

set TECH   $ROOT/references/tech/tsmcn28_9lm4X2Y2RUTRDL_9T_P140.tf
set STD_MW $ROOT/references/tcbn28hpcplusbwp40p140
set IO_MW  $ROOT/references/tphn28hpcpgv18
set MW_LIB $ROOT/checkpoints/bds_6ch.mw

set STD_DIR $LIB/logic/selected_db
set PAD_DIR $LIB/pad/timing_nldm/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a

set STD_SS tcbn28hpcplusbwp40p140ssg0p81v125c.db
set STD_FF tcbn28hpcplusbwp40p140ffg0p99vm40c.db
set PAD_SS tphn28hpcpgv18ssg0p81v1p62v125c.db
set PAD_FF tphn28hpcpgv18ffg0p99v1p98vm40c.db

set_app_var search_path [concat [list $STD_DIR $PAD_DIR $ROOT/inputs $ROOT/scripts] [get_app_var search_path]]
set_app_var target_library [list $STD_SS]
set_app_var link_library [list * $STD_SS $PAD_SS]
set_min_library $STD_SS -min_version $STD_FF
set_min_library $PAD_SS -min_version $PAD_FF

set ncores 8
if {[info exists ::env(BDS_CORES)]} {
    set ncores $::env(BDS_CORES)
}
if {[catch {set_host_options -max_cores $ncores}]} {
    puts "WARN: Falling back to -max_cores 4"
    set_host_options -max_cores 4
}

set RC_ROOT $LIB/icc/tluplus/extracted
set RC_MAX  $RC_ROOT/RC_TLUplus_cln28hpc+_1p09m+ut-alrdl_4x2y2r_rcworst.tar.gz_unpacked/cln28hpc+_1p09m+ut-alrdl_4x2y2r_rcworst.tluplus
set RC_MIN  $RC_ROOT/RC_TLUplus_cln28hpc+_1p09m+ut-alrdl_4x2y2r_rcbest.tar.gz_unpacked/cln28hpc+_1p09m+ut-alrdl_4x2y2r_rcbest.tluplus

proc bds_setup_rc {} {
    global RC_MAX RC_MIN
    set_tlu_plus_files -max_tluplus $RC_MAX -min_tluplus $RC_MIN
}

proc bds_pg_connect {} {
    derive_pg_connection -power_net VDD -power_pin VDD -ground_net VSS -ground_pin VSS -create_ports top
    derive_pg_connection -power_net VDD -ground_net VSS -tie
    derive_pg_connection -power_net VDDPST -power_pin VDDPST -ground_net VSSPST -ground_pin VSSPST -create_ports top
    # POC is driven by PVDD2POC_H_G cell in the IO ring
    derive_pg_connection -power_net POC -power_pin POC -create_ports none
}

proc bds_write_stage_reports {stage} {
    global ROOT
    set out $ROOT/reports/$stage
    file mkdir $out
    redirect -file $out/qor.rpt             {report_qor}
    redirect -file $out/area.rpt            {report_area -hierarchy}
    redirect -file $out/design_physical.rpt {report_design_physical}
    redirect -file $out/setup.rpt           {report_timing -delay_type max -max_paths 20 -input_pins -nets -transition_time -capacitance -significant_digits 4}
    redirect -file $out/hold.rpt            {report_timing -delay_type min -max_paths 20 -input_pins -nets -transition_time -capacitance -significant_digits 4}
    redirect -file $out/constraints.rpt     {report_constraint -all_violators -significant_digits 4 -nosplit}
    redirect -file $out/clocks.rpt          {report_clock}
    redirect -file $out/check_timing.rpt    {check_timing}
}
