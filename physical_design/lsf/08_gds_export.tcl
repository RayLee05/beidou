# Stage 8a: Export routed top-level GDS from ICC using gdsout_4X2Y2R.map
source /temp2/proj/zyf/beidou/physical_design/scripts/00_common.tcl
set_host_options -max_cores 4

file mkdir $ROOT/gds
file mkdir $ROOT/reports/gds

set MAP_FILE $LIB/icc/technology/extracted/N28_PRTF_Syn_v1d5a.tar.gz_unpacked/N28_PRTF_Syn_v1d5a/PR_tech/Synopsys/GdsOutMap/gdsout_4X2Y2R.map
if {![file isfile $MAP_FILE]} {
    error "FATAL: Missing GDS layer map $MAP_FILE"
}

open_mw_lib -readonly $MW_LIB
open_mw_cel route

set rename_file $ROOT/gds/top_rename.map
set fp [open $rename_file w]
puts $fp "route $TOP"
close $fp

set_write_stream_options -reset
set_write_stream_options \
    -map_layer $MAP_FILE \
    -rename_cell $rename_file \
    -child_depth 99 \
    -skip_ref_lib_cells \
    -keep_data_type \
    -output_pin {text geometry}

redirect -file $ROOT/reports/gds/write_stream_options.rpt {report_write_stream_options}

if {![write_stream -format gds -cells {route} $ROOT/gds/top_routing_only.gds]} {
    error "FATAL: write_stream failed"
}

close_mw_cel
close_mw_lib
puts "STAGE_COMPLETE gds_export"
exit 0
