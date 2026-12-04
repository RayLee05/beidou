# Stage 5: Global + Detail Routing (yj-style: fanout fix, then medium/low route_opt, hold settle)
source /temp2/proj/zyf/beidou/physical_design/scripts/00_common.tcl

file mkdir $ROOT/reports/route
file mkdir $ROOT/results

open_mw_lib $MW_LIB
open_mw_cel cts
bds_setup_rc

catch {remove_attribute [get_lib_cells */DEL*] dont_use}
catch {remove_attribute [get_lib_cells */DEL*] dont_touch}

set_propagated_clock [all_clocks]
set_fix_hold [all_clocks]

# medium | low — override: export BDS_ROUTE_EFFORT=low
set ROUTE_EFFORT medium
if {[info exists ::env(BDS_ROUTE_EFFORT)]} {
    set ROUTE_EFFORT $::env(BDS_ROUTE_EFFORT)
}
if {$ROUTE_EFFORT ni {low medium high}} {
    error "BDS_ROUTE_EFFORT must be low|medium|high, got $ROUTE_EFFORT"
}
puts "INFO: BDS_ROUTE_EFFORT=$ROUTE_EFFORT"

puts "INFO: Pre-route fanout repair (signal nets only)"
source $ROOT/scripts/fanout_fix.tcl

puts "INFO: route_opt -effort $ROUTE_EFFORT"
route_opt -effort $ROUTE_EFFORT

bds_pg_connect
save_mw_cel -as route_raw

puts "INFO: Post-route hold settle (incremental uses same effort)"
source $ROOT/scripts/route_hold_settle.tcl

bds_pg_connect

redirect -file $ROOT/reports/route/zrt_verify.rpt {verify_zrt_route}
redirect -file $ROOT/reports/route/lvs_verify.rpt {verify_lvs -max_error 200}
redirect -file $ROOT/reports/route/pg_verify.rpt  {verify_pg_nets}
redirect -file $ROOT/reports/route/congestion.rpt {report_congestion}
redirect -file $ROOT/reports/route/legality.rpt   {check_legality -verbose}
redirect -file $ROOT/reports/route/clock_skew.rpt {report_clock_timing -type skew -significant_digits 4}

save_mw_cel -as route
write_def -output $ROOT/results/route.def
bds_write_stage_reports route

puts "STAGE_COMPLETE route"
exit 0