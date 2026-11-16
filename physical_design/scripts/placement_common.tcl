proc bds::run_initial_placement {} {
    bds::set_rc
    create_pad_rings -create pg
    save_mw_cel -as before_initial_placement
    puts "CHECKPOINT_SAVED before_initial_placement"
    set_fp_placement_strategy -congestion_effort low
    create_fp_placement -effort Low -num_cpus 4 -congestion_driven
    save_mw_cel -as initial_placement
    puts "CHECKPOINT_SAVED initial_placement"
    redirect reports/legality.rpt {check_legality -verbose}
    redirect reports/design_physical.rpt {report_design_physical}
    redirect reports/physical_check.rpt {check_physical_design -stage post_initial_placement -output reports/post_place_check}
}
