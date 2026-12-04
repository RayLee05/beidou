# Stage 1: Data Preparation & Initialization (init checkpoint)
source /temp2/proj/zyf/beidou/physical_design/scripts/00_common.tcl

file mkdir $ROOT/reports/init
file mkdir $ROOT/results

if {[file exists $MW_LIB]} {
    file delete -force $MW_LIB
}

puts "INFO: Creating Milkyway library $MW_LIB"
create_mw_lib -technology $TECH -mw_reference_library [list $STD_MW $IO_MW] -open $MW_LIB

puts "INFO: Importing pre-layout cleaned synthesis netlist $ROOT/inputs/final_prelayout_clean.v"
if {![import_designs -format verilog -top $TOP -cel init $ROOT/inputs/final_prelayout_clean.v]} {
    error "FATAL: import_designs failed"
}

current_design $TOP
if {![link]} {
    error "FATAL: Initial link of $TOP failed"
}

if {[sizeof_collection [get_ports *]] != 111} {
    error "FATAL: Expected 111 functional ports on $TOP"
}

uniquify_fp_mw_cel
if {![link]} {
    error "FATAL: Post-uniquify link failed"
}

set rem_del [sizeof_collection [get_cells -quiet -hierarchical -filter "ref_name == DEL250MD1BWP40P140"]]
puts "INFO: DEL250MD1BWP40P140 cells in init = $rem_del"
if {$rem_del != 0} {
    error "FATAL: Expected 0 DEL250MD1BWP40P140 cells in init, found $rem_del"
}

puts "INFO: Reading pre-CTS SDC $ROOT/inputs/design_prects.sdc"
read_sdc $ROOT/inputs/design_prects.sdc
remove_propagated_clock -all

source $ROOT/scripts/apply_core_limits.tcl
bds_setup_rc
redirect -file $ROOT/reports/init/tlu_check.rpt     {check_tlu_plus_files}
redirect -file $ROOT/reports/init/mw_ref_libs.rpt   {report_mw_lib -mw_reference_library}
redirect -file $ROOT/reports/init/check_design.rpt  {check_design}
redirect -file $ROOT/reports/init/ports.rpt         {report_port -verbose}

bds_pg_connect
save_mw_cel -as init
bds_write_stage_reports init

puts "STAGE_COMPLETE init"
exit 0
