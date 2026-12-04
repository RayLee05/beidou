# Average power from the short gate-level activity window.
# The netlist is the hold-repaired six-channel core, not a pad-ring top.
source scripts/library.tcl
read_ddc output/core_bds_bb_6ch_hold/baseline.ddc
current_design bds_bb_6ch_core
if {![link]} { error "Link failed" }
read_sdc output/core_bds_bb_6ch_hold/exploratory.sdc
read_saif -input activity/run.saif -instance_name tb/dut
redirect reports/power.rpt { report_power }
redirect reports/power_hierarchy.rpt { report_power -hierarchy }
puts "POWER_ESTIMATE_WRITTEN"
exit
