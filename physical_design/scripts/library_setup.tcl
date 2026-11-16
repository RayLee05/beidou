# Shared configuration for ICC L-2016.03-SP1. Never changes the foundry tree.
namespace eval bds {
    variable pdk /home/share/libs/tsmc28
    if {[info exists ::env(PD_PDK_ROOT)]} {set pdk [file normalize $::env(PD_PDK_ROOT)]}
    variable core_ss $pdk/logic/selected_db/tcbn28hpcplusbwp40p140ssg0p81v125c.db
    variable core_ff $pdk/logic/selected_db/tcbn28hpcplusbwp40p140ffg0p99vm40c.db
    variable pad_dir $pdk/pad/timing_nldm/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a
    variable pad_ss $pad_dir/tphn28hpcpgv18ssg0p81v1p62v125c.db
    variable pad_ff $pad_dir/tphn28hpcpgv18ffg0p99v1p98vm40c.db
    variable core_mw $pdk/icc/apt/extracted/TSMCHOME/digital/Back_End/milkyway/tcbn28hpcplusbwp40p140_110a/cell_frame_VHV_0d5_0/tcbn28hpcplusbwp40p140
    variable pad_mw $pdk/pad/icc_apt_9lm/TSMCHOME/digital/Back_End/milkyway/tphn28hpcpgv18_110a/mt_2/9lm/cell_frame/tphn28hpcpgv18
    variable bond_mw $pdk/pad/bondpad/cup_9m4x2y2r/apt/TSMCHOME/digital/Back_End/milkyway/tpbn28v_140a/cup/9m/9M_4X2Y2R/cell_frame/tpbn28v
    proc set_rc {} {
        variable pdk
        set base $pdk/icc/tluplus/extracted
        set_tlu_plus_files -max_tluplus $base/RC_TLUplus_cln28hpc+_1p09m+ut-alrdl_4x2y2r_rcworst.tar.gz_unpacked/cln28hpc+_1p09m+ut-alrdl_4x2y2r_rcworst.tluplus -min_tluplus $base/RC_TLUplus_cln28hpc+_1p09m+ut-alrdl_4x2y2r_rcbest.tar.gz_unpacked/cln28hpc+_1p09m+ut-alrdl_4x2y2r_rcbest.tluplus
    }
}
set_app_var target_library [list $bds::core_ss]
set_app_var link_library [list * $bds::core_ss $bds::core_ff $bds::pad_ss $bds::pad_ff]
set_min_library $bds::core_ss -min_version $bds::core_ff
set_min_library $bds::pad_ss -min_version $bds::pad_ff
set_host_options -max_cores 4
