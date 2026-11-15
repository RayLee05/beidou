// Gate-only filelist for bds_bb_6ch_pad_top (no RTL top compiled alongside).
// Uses verified TSMC28 standard-cell and tphn28hpcpgv18 PAD Verilog timing models.
+define+GLS
+define+NTC
+define+RECREM
-negdelay
+neg_tchk
+overlap
-timescale=1ns/1ps
/temp2/proj/yj/beidou/syn/lib/tsmc28/logic/verilog/extracted/TSMCHOME/digital/Front_End/verilog/tcbn28hpcplusbwp40p140_110a/tcbn28hpcplusbwp40p140.v
/temp2/proj/yj/beidou/syn/lib/tsmc28/pad/simulation_vlg/TSMCHOME/digital/Front_End/verilog/tphn28hpcpgv18_110a/tphn28hpcpgv18.v
output/final.v
sim/tb.sv
