"""Download verified chunks over strict SSH; resume completed/partial chunks."""
from pathlib import Path
import argparse,concurrent.futures,hashlib,json,re,subprocess,time
REMOTE='/home/7902_13/beidou_exports/physical_migration_20261116'
SSH=['ssh','-o','BatchMode=yes','-o','StrictHostKeyChecking=yes','-o','ConnectTimeout=12','-o','ServerAliveInterval=15','vm-ic']
def digest(p):
    h=hashlib.sha256()
    with p.open('rb') as f:
        for b in iter(lambda:f.read(4*1024*1024),b''):h.update(b)
    return h.hexdigest()
def capture(cmd):return subprocess.check_output([*SSH,cmd],timeout=40)
def main():
    p=argparse.ArgumentParser();p.add_argument('--kind',required=True,choices=['design','pdk']);p.add_argument('--destination',type=Path,required=True);a=p.parse_args()
    dest=a.destination/'archives';dest.mkdir(parents=True,exist_ok=True)
    raw=capture(f'cd {REMOTE}; test -r {a.kind}.ready && cat {a.kind}_chunks.sha256')
    (dest/(a.kind+'_chunks.sha256')).write_bytes(raw)
    pairs=[]
    for line in raw.decode().splitlines():
        sha,name=line.split()
        if not re.fullmatch(r'[a-f0-9]{64}',sha) or not re.fullmatch(r'chunks/[a-z0-9_]+\.part\d{3}',name):raise ValueError('Bad chunk manifest')
        pairs.append((sha,name))
    def one(pair):
        sha,name=pair;out=dest/Path(name).name;part=out.with_suffix(out.suffix+'.partial')
        if out.exists() and digest(out)==sha:return out
        for attempt in range(3):
            offset=(part.stat().st_size//1048576)*1048576 if part.exists() else 0
            with part.open('ab') as f:
                f.truncate(offset)
                cmd=f'dd if={REMOTE}/{name} bs=1048576 skip={offset//1048576} 2>/dev/null'
                r=subprocess.run([*SSH,cmd],stdout=f,stderr=subprocess.PIPE,timeout=1800)
            if r.returncode==0 and digest(part)==sha:
                part.replace(out);print('VERIFIED',out.name,out.stat().st_size,flush=True);return out
            if r.returncode==0:part.unlink()
        raise RuntimeError('Chunk transfer failed: '+name)
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:results=list(pool.map(one,pairs))
    archive=dest/('tsmc28_pdk_full.tar.gz' if a.kind=='pdk' else 'icc_floorplan_checkpoint.tar.gz')
    with archive.with_suffix('.joining').open('wb') as f:
        for piece in results:
            with piece.open('rb') as src:
                for block in iter(lambda:src.read(4*1024*1024),b''):f.write(block)
    archive.with_suffix('.joining').replace(archive)
    report={'kind':a.kind,'archive':str(archive),'bytes':archive.stat().st_size,'sha256':digest(archive),'chunks':len(pairs),'chunk_hashes_verified':True,'source':REMOTE}
    (dest/(a.kind+'_download_verified.json')).write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report),flush=True)
if __name__=='__main__':main()
