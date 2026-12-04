source scripts/library.tcl
read_ddc output/core_bds_bb_6ch_hold/baseline.ddc
current_design bds_bb_6ch_core
if {![link]} { error "Link failed" }
source constraints/core_exploration.sdc
write_sdf -version 3.0 -significant_digits 6 output/core_bds_bb_6ch_hold/core_tt.sdf
puts "SIX_SDF_WRITTEN"
exit
