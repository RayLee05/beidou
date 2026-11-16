"""Read-only metadata cross-check; runs with the VM's Python 2.7.

This complements but does not impersonate Synopsys check_library. Foundry
source contents remain remote; reports contain comparisons and counts only.
"""
from __future__ import print_function
import csv,json,re,os

PDK=os.environ.get('PD_PDK_ROOT','/home/share/libs/tsmc28')
required=re.search(r'\{(.*?)\}',open('input/required_cells.tcl').read()).group(1).split()
paths={
 'core_lef':PDK+'/icc/sef/extracted/TSMCHOME/digital/Back_End/lef/tcbn28hpcplusbwp40p140_110a/lef/tcbn28hpcplusbwp40p140.lef',
 'pad_lef':PDK+'/pad/icc_sef_9lm/TSMCHOME/digital/Back_End/lef/tphn28hpcpgv18_110a/mt_2/9lm/lef/tphn28hpcpgv18_9lm.lef',
 'core_verilog':PDK+'/logic/verilog/extracted/TSMCHOME/digital/Front_End/verilog/tcbn28hpcplusbwp40p140_110a/tcbn28hpcplusbwp40p140.v',
 'pad_verilog':PDK+'/pad/simulation_vlg/TSMCHOME/digital/Front_End/verilog/tphn28hpcpgv18_110a/tphn28hpcpgv18.v',
}
texts=dict((k,open(v).read()) for k,v in paths.items())
def layers(path):
 text=open(path).read();result={}
 for name,body in re.findall(r'(?ms)^Layer\s+"([^\"]+)"\s*\{(.*?)^\}',text):
  a=re.search(r'layerNumber\s*=\s*(\d+)',body)
  if a:result[name]=int(a.group(1))
 return result
target=layers('techgen/tsmcn28_9lm4X2Y2RUTRDL.tf') if os.path.exists('techgen/tsmcn28_9lm4X2Y2RUTRDL.tf') else {}
# The copied small Milkyway library uses the generated TF from preflight. The
# launcher copies the same generated file privately for metadata comparison.
physical_rows=list(csv.DictReader(open('reports/reference_pin_audit.tsv'),delimiter='\t'))
area_rows=dict((r['CELL'],r) for r in csv.DictReader(open('reports/reference_area_audit.tsv'),delimiter='\t'))
problems=[];used=set();pin_count=0;layer_checks=0
for name in required:
 family='pad' if name=='PDDW04SDGZ_H_G' else 'core'
 m=re.search(r'(?ms)^MACRO\s+'+re.escape(name)+r'\s.*?^END\s+'+re.escape(name)+r'\b',texts[family+'_lef'])
 v=re.search(r'(?ms)^module\s+'+re.escape(name)+r'\b.*?^endmodule',texts[family+'_verilog'])
 if not m or not v:problems.append([name,'missing LEF or Verilog']);continue
 block=m.group(0);ver=v.group(0)
 dirs={}
 for direction,decl in re.findall(r'(?ms)^\s*(input|output|inout)\s+(.*?);',ver):
  for p in decl.split(','):dirs[p.strip().split()[-1]]=dict(input='in',output='out',inout='inout')[direction]
 for row in [r for r in physical_rows if r['CELL']==name]:
  pin_count+=1
  if dirs.get(row['PIN'])!=row['PHYSICAL_DIRECTION']:problems.append([name,row['PIN'],'direction mismatch',dirs.get(row['PIN']),row['PHYSICAL_DIRECTION']])
 width,height=[float(x) for x in re.search(r'SIZE\s+([\d.]+)\s+BY\s+([\d.]+)',block).groups()]
 logical=float(area_rows[name]['LOGICAL_AREA'])
 nums=[float(n) for n in re.findall(r'-?\d+(?:\.\d+)?',area_rows[name]['PHYSICAL_BBOX'])]
 if len(nums)!=4:problems.append([name,'unexpected physical bbox']);continue
 physical=(nums[2]-nums[0])*(nums[3]-nums[1])
 if abs(physical-logical)>0.0001 or abs(width*height-physical)>0.0001:problems.append([name,'area mismatch',logical,physical,width*height])
 ref_layers=layers(family+'.reference.tf')
 for layer in set(re.findall(r'\bLAYER\s+(\S+)\s*;',block)):
  used.add(layer);layer_checks+=1
  if layer not in target or ref_layers.get(layer)!=target[layer]:problems.append([name,layer,'active layer mapping differs',ref_layers.get(layer),target.get(layer)])
summary={'required_cells':len(required),'signal_pins_checked':pin_count,'area_checks':len(area_rows),'active_layer_checks':layer_checks,'active_layers':sorted(used),'issues':problems,'scope':'Verilog logical directions, Milkyway pin names/directions and bbox area, LEF dimensions and used-layer numeric mapping; does not replace Library Compiler characterization or signoff DRC'}
open('reports/reference_metadata_audit.json','w').write(json.dumps(summary,indent=2)+'\n')
print(json.dumps(summary,indent=2))
if problems:raise SystemExit(1)
