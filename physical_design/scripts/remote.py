"""Immutable, resource-guarded ICC stage jobs on the verified laboratory VM."""
from pathlib import Path
import argparse, hashlib, io, json, re, socket, subprocess, tarfile, time
ROOT=Path(__file__).resolve().parents[2]
LOCAL=ROOT/'physical_design/jobs'
BASE='/home/7902_13/beidou_runs/'+socket.gethostname().lower()
SSH=['ssh','-o','BatchMode=yes','-o','StrictHostKeyChecking=yes','-o','ConnectTimeout=12','-o','ServerAliveInterval=20','vm-ic']
def call(cmd, **kw):
    r=subprocess.run(cmd,capture_output=True,timeout=kw.pop('timeout',60),**kw)
    if r.returncode:raise RuntimeError(r.stderr.decode('utf-8','replace'))
    return r.stdout
def token(s):
    if not re.fullmatch('[A-Za-z0-9_.-]+',s) or s in ['.','..']:raise ValueError('Invalid name')
    return s
def main():
    p=argparse.ArgumentParser();p.add_argument('action',choices=['submit','status','fetch']);p.add_argument('--job',required=True);p.add_argument('--stage');p.add_argument('--base-job');p.add_argument('--base-cell',default='import_checked');a=p.parse_args()
    job=token(a.job);local=LOCAL/job;remote=BASE+'/'+job
    if a.action=='submit':
        if local.exists():raise ValueError('Choose a new immutable job')
        stage=token(a.stage);base_job=token(a.base_job);base=BASE+'/'+base_job
        if not (ROOT/f'physical_design/scripts/{stage}.tcl').is_file():raise ValueError('Unknown stage')
        files={f'scripts/{f.name}':f.read_bytes().replace(b'\r\n',b'\n') for f in (ROOT/'physical_design/scripts').iterdir() if f.suffix in ['.tcl','.py'] and f.name!='remote.py'}
        refs=json.loads((ROOT/'physical_design/config/required_references.json').read_text())['required']
        files['input/required_cells.tcl']=('set required_cells {'+' '.join(refs)+'}\n').encode()
        files['input/final.sdc']=(ROOT/'版图设计/输入/final_icc2016.sdc').read_bytes()
        names=json.loads((ROOT/'physical_design/config/undriven_nets.json').read_text())['nets']
        files['input/undriven_nets.tcl']=('set undriven_net_names {'+' '.join('{'+n+'}' for n in sorted(set(names)))+'}\n').encode()
        worker=r'''#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")"
trap 'result=$?; if test ! -r exit_code;then echo "$result" >exit_code;fi' EXIT
test -r __BASE__/exit_code
if test "__STAGE__" != probe_floorplan && test "__STAGE__" != audit_library;then
 test "$(cat __BASE__/exit_code)" = 0
fi
mkdir -p logs reports output
SOURCE_MW=__BASE__/mw/preflight
if test ! -r "$SOURCE_MW/lib"; then SOURCE_MW=__BASE__/work.mw;fi
cp -a "$SOURCE_MW" work.mw
mkdir -p techgen
cp __BASE__/techgen/tsmcn28_9lm4X2Y2RUTRDL.tf techgen/
export PD_BASE_CELL=__CELL__
/usr/bin/time -v timeout -s TERM 3600 icc_shell -64bit -f scripts/__STAGE__.tcl >logs/icc.log 2>&1 &
task_pid=$!
(
while kill -0 "$task_pid" 2>/dev/null;do
 free_mb=$(awk '/MemFree:|Buffers:|^Cached:/ {s+=$2} END {print int(s/1024)}' /proc/meminfo)
 if test "$free_mb" -lt 1024;then echo "MEMORY_GUARD free_mb=$free_mb" >memory_guard.txt;pkill -TERM -P "$task_pid" 2>/dev/null || true;exit;fi
 sleep 3
done
) &
guard_pid=$!
set +e
wait "$task_pid"
result=$?
set -e
kill "$guard_pid" 2>/dev/null || true
if test "$result" = 0;then
 if grep -rE '(^Error:|^FATAL:)' logs/icc.log reports >/dev/null;then result=1;fi
 if ! grep -q '^PHYSICAL_STAGE_DONE' logs/icc.log;then result=1;fi
fi
if test "$result" = 0 && test "__STAGE__" = audit_library;then
 python scripts/audit_lef_metadata.py >logs/metadata.log 2>&1 || result=$?
fi
echo "$result" >exit_code
'''.replace('__BASE__',base).replace('__CELL__',token(a.base_cell)).replace('__STAGE__',stage)
        files['worker.sh']=worker.encode()
        m={'job':job,'remote':remote,'stage':stage,'base_job':base_job,'base_cell':a.base_cell,'source_git':call(['git','rev-parse','HEAD'],cwd=ROOT).decode().strip(),'sha256':{n:hashlib.sha256(d).hexdigest() for n,d in files.items()}}
        files['source_sha256.txt']=''.join(f'{v}  {k}\n' for k,v in m['sha256'].items()).encode()
        local.mkdir(parents=True);(local/'manifest.json').write_text(json.dumps(m,indent=2)+'\n')
        stream=io.BytesIO()
        with tarfile.open(fileobj=stream,mode='w:gz') as tar:
            for name,data in files.items():
                info=tarfile.TarInfo(name);info.size=len(data);info.mode=0o600;info.mtime=int(time.time());tar.addfile(info,io.BytesIO(data))
        (local/'source.tgz').write_bytes(stream.getvalue())
        cmd=f'set -e; test "$(id -un)" = 7902_13; test "$(hostname)" = IC; mkdir {remote}; cd {remote}; tar xzf -; sha256sum -c source_sha256.txt >/dev/null; nohup setsid bash worker.sh </dev/null >worker.log 2>&1 &'
        print(call([*SSH,cmd],input=stream.getvalue()).decode());print('SUBMITTED',remote);return
    m=json.loads((local/'manifest.json').read_text());remote=m['remote']
    if a.action=='status':
        print(call([*SSH,f'cd {remote}; if test -r exit_code;then echo EXIT_CODE=$(cat exit_code);else echo RUNNING_OR_INTERRUPTED;fi; tail -20 logs/icc.log; test ! -r memory_guard.txt || cat memory_guard.txt']).decode('utf-8','replace'));return
    data=call([*SSH,f'cd {remote}; test -r exit_code; tar -czf - logs reports output exit_code source_sha256.txt worker.log'],timeout=120)
    dest=local/'results';dest.mkdir(exist_ok=True)
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:tar.extractall(dest,filter='data')
    print('FETCHED',dest)
if __name__=='__main__':main()
