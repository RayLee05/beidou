# Stage 5: Global + Detail Routing and Post-Route Timing/DRC Optimization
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

# medium：少做 Detail-Route 迭代，换更短墙钟（课程后仿/PT 仍可 ECO）；原 high 在集群 Iter≥3、>3 天未完成
set ROUTE_EFFORT medium
puts "INFO: Running route_opt -effort $ROUTE_EFFORT"
route_opt -effort $ROUTE_EFFORT

# 仅 hold 未闭合时做轻量 incremental（避免 high 下多轮全长 route_opt）
redirect -variable viol_txt {report_constraint -all_violators -max_paths 20 -nosplit}
if {[regexp -nocase {hold.*VIOLATED|max_transition.*VIOLATED} $viol_txt]} {
    puts "INFO: Hold/transition violations, running incremental route_opt"
    route_opt -incremental -effort $ROUTE_EFFORT
}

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
