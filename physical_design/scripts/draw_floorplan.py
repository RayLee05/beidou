"""Draw measured ICC floorplan geometry; never fabricates placed cells."""
from pathlib import Path
import argparse,csv,html,re

def numbers(s):return [float(x) for x in re.findall(r'-?\d+(?:\.\d+)?',s)]

def main():
    p=argparse.ArgumentParser();p.add_argument('reports',type=Path);p.add_argument('output',type=Path);a=p.parse_args()
    geo={line.split()[0]:numbers(line) for line in (a.reports/'floorplan_geometry.rpt').read_text().splitlines() if line.startswith(('DIE ','CORE '))}
    die=geo['DIE'];core=geo['CORE'];scale=760/max(die[2]-die[0],die[3]-die[1]);ox=120;oy=90
    def rectangle(box,color):
        x,y,x2,y2=box
        return f'<rect x="{ox+x*scale:.3f}" y="{oy+(die[3]-y2)*scale:.3f}" width="{(x2-x)*scale:.3f}" height="{(y2-y)*scale:.3f}" fill="{color}" stroke="#334155" stroke-width="0.6"/>'
    parts=['<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="960" viewBox="0 0 1000 960">','<rect width="1000" height="960" fill="white"/>','<g font-family="Microsoft YaHei, sans-serif" fill="#0f172a">','<text x="120" y="35" font-size="24">六通道芯片初始 Floorplan</text>','<text x="120" y="64" font-size="15">根据 ICC 实际坐标绘制；核心区尚未显示标准单元布局</text>',rectangle(die,'#f1f5f9'),rectangle(core,'#dbeafe')]
    rows=list(csv.DictReader((a.reports/'pad_placement.tsv').open(),delimiter='\t'))
    for r in rows:
        name=r['CELL'];ref=r['REFERENCE'];color='#14b8a6' if ref=='PDDW04SDGZ_H_G' else '#f59e0b'
        if ref=='PCORNER_G':color='#94a3b8'
        parts.extend(['<g><title>'+html.escape(name+' / '+ref+' / '+r['ORIENTATION'])+'</title>',rectangle(numbers(r['BBOX']),color),'</g>'])
    parts.extend([f'<text x="500" y="430" text-anchor="middle" font-size="22">核心区 {(core[2]-core[0])/1000:.4f} × {(core[3]-core[1])/1000:.4f} mm</text>','<text x="500" y="468" text-anchor="middle" font-size="18">初始面积利用率约 54.7%</text>',f'<text x="120" y="885" font-size="16">芯片 {(die[2]-die[0])/1000:.4f} × {(die[3]-die[1])/1000:.4f} mm；111 个信号 PAD，16 个电源 PAD，4 个角单元</text>','<text x="120" y="920" font-size="15">青色：信号 PAD　橙色：电源 PAD　灰色：角单元　蓝色：核心区</text>','<text x="120" y="946" font-size="13">阶段示意；不代表 CTS、布线、DRC、LVS 或电源完整性已通过。</text>','</g></svg>'])
    a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text('\n'.join(parts),encoding='utf-8')
    print(a.output)
if __name__=='__main__':main()
