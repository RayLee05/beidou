# VCD -> SAIF -> DC Power Compiler flow on the signoff pad-inclusive design.
# Fixed filenames and hierarchy per 北斗六通道基带处理器VCD功耗评估说明.pdf.
source scripts/library.tcl
file mkdir reports
read_ddc output/final.ddc
current_design bds_bb_6ch_pad_top
if {![link]} { error "Final design link failed" }
redirect reports/power_check_design.rpt { check_design }
if {![read_sdc output/final.sdc]} { error "Final SDC read failed" }
if {[sizeof_collection [get_supply_nets -quiet VDD]] > 0} {
    set_voltage 0.81 -min 0.99 -object_list VDD
    set_voltage 1.62 -min 1.98 -object_list {VDDPST POC}
    set_voltage 0.0 -object_list {VSS VSSPST}
}
redirect reports/power_check_timing.rpt { check_timing }
if {![read_saif -input activity/run.saif -instance_name tb/dut]} {
    error "SAIF annotation failed"
}
if {[llength [info commands report_saif]]} {
    redirect reports/activity_mapping.rpt { report_saif -hierarchy }
    redirect reports/activity_missing.rpt { report_saif -hierarchy -missing }
}
report_power > reports/power.rpt
report_power -hierarchy > reports/power_hierarchy.rpt
puts "POWER_REPORTS_WRITTEN"
quit
