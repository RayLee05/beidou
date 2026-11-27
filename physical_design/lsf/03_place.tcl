# Stage 3: Standard Cell Placement, Legalization, and Pre-CTS Optimization
source /temp2/proj/zyf/beidou/physical_design/scripts/00_common.tcl

file mkdir $ROOT/reports/place
file mkdir $ROOT/results

open_mw_lib $MW_LIB
open_mw_cel floorplan
bds_setup_rc
remove_propagated_clock -all

set_fix_multiple_port_nets -all -buffer_constants

puts "INFO: Running place_opt -effort high -congestion"
place_opt -effort high -congestion

bds_pg_connect
preroute_standard_cells \
    -connect horizontal -fill_empty_rows \
    -port_filter_mode off -cell_master_filter_mode off \
    -cell_instance_filter_mode off -voltage_area_filter_mode off

redirect -file $ROOT/reports/place/legality.rpt   {check_legality -verbose}
redirect -file $ROOT/reports/place/congestion.rpt {report_congestion}
redirect -file $ROOT/reports/place/pg_verify.rpt  {verify_pg_nets}

save_mw_cel -as place
write_def -output $ROOT/results/place.def
bds_write_stage_reports place

puts "STAGE_COMPLETE place"
exit 0
