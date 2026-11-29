"""Standalone black-box tests. Build the JS target first; uses only Python stdlib and Node."""
import copy
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[3]
artifact = root / '_build/js/debug/build/001-Elsa/teachverify/cmd/check/check.js'
task = dict(format='teach-task/1',rules=['XOR','OR','AND','LEFT','ZERO'],questions=['00','01','10','11'],labels=[[0,1,1,0],[0,1,1,1],[0,0,0,1],[0,0,1,1],[0,0,0,0]],target='XOR',allowed=['00','01','10','11'])
task['labels'] = [[str(x) for x in row] for row in task['labels']]
cert = dict(format='teach-cert/1',kind='minimum',lesson=[['01','1'],['11','0']],lower=[dict(questions=[q],rival=r) for q,r in zip(task['allowed'],['OR','OR','LEFT','ZERO'])]); rival = dict(format='teach-cert/1',kind='indistinguishable',rival='OR')
with TemporaryDirectory(dir=root/'_build') as d:
    p = Path(d); shutil.copyfile(artifact,p/'check.cjs'); total=0
    def run(t,c,exit_code,expected=None):
        global total
        for filename,v in [('task.json',t),('cert.json',c)]:
            raw=v if isinstance(v,bytes) else json.dumps(v,ensure_ascii=False).encode()
            (p/filename).write_bytes(raw)
        proc=subprocess.run(['node','check.cjs','task.json','cert.json'],cwd=p,capture_output=True,text=True,timeout=10,check=False)
        result=json.loads(proc.stdout)
        assert proc.returncode==exit_code and not proc.stderr,(total,proc.returncode,proc.stdout,proc.stderr)
        assert result['status']==['valid','invalid','inconclusive'][exit_code] and (exit_code==0 or isinstance(result.get('reason'),str)),result
        if expected: assert result==expected,(total,result,expected)
        total+=1
    minimum={'status':'valid','kind':'minimum','size':2}
    run(task,cert,0,minimum);run(task,dict(cert,lesson=[['10','1'],['11','0']]),0,minimum)
    run(dict(task,allowed=task['allowed'][:3]),rival,0,dict(status='valid',kind='indistinguishable',rival='OR',columns=[dict(question=q,target_label=l,rival_label=l) for q,l in zip(task['allowed'],['0','1','1'])]))
    run(task,rival,1);run(task,dict(cert,lower=cert['lower'][:-1]),1);run(task,dict(cert,lower=cert['lower'][::-1]),1)
    w=copy.deepcopy(cert);w['lower'][1]['questions']=['11'];run(task,w,1)
    run(dict(task,extra=True),cert,1);run(task,dict(cert,foo=''),1);run(task,dict(rival,lower=[]),1)
    w=copy.deepcopy(cert);w['lower'][0]['extra']=None;run(task,w,1)
    run(task,dict(cert,lesson=[['01',1],['11','0']]),1);run(task,dict(cert,lower=cert['lower']+[cert['lower'][0]]),1)
    run(task,json.dumps(cert).replace('"kind":','"kind":"unknown", "k\\u0069nd":').encode(),1)
    run(task,b'\xff',1);run(task,b' '*1048577,2);run(task,b' '*1048576,1);run(task,b'['*50+b']'*50,2)
    run(dict(task,rules=['XOR'],labels=task['labels'][:1]),dict(cert,lesson=[],lower=[]),0,dict(status='valid',kind='minimum',size=0))
    run(dict(task,rules=['XOR','OR'],labels=task['labels'][:2]),dict(cert,lesson=[['11','0']],lower=[dict(questions=[],rival='OR')]),0,dict(status='valid',kind='minimum',size=1))
    run(dict(task,allowed=[]),rival,0,dict(status='valid',kind='indistinguishable',rival='OR',columns=[]))
    print(f'{total} CLI cases passed from an isolated three-file directory')
