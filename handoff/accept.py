"""Black-box acceptance: solver and producer are inaccessible in the consumer cwd.
Invoke: python3 handoff/accept.py [compiled-check.cjs]
"""
import copy,itertools,json,os,pathlib,shutil,subprocess,sys,tempfile
HERE=pathlib.Path(__file__).resolve().parent
TOOL=pathlib.Path(sys.argv[1]).resolve() if len(sys.argv)>1 else HERE/'check.cjs'
NODE=shutil.which('node'); assert NODE, 'Node.js required'

def produce(t):
    # A different executable creates the proof; not linked to the MoonBit checker.
    with tempfile.TemporaryDirectory() as tmp:
        p=pathlib.Path(tmp)/'t.json';p.write_text(json.dumps(t));return json.loads(subprocess.check_output([sys.executable,HERE/'external_example.py',p]))

def check(t,c,code,status,reason=None):
    with tempfile.TemporaryDirectory() as tmp:
        p=pathlib.Path(tmp);shutil.copyfile(TOOL,p/'check.cjs');(p/'table.json').write_text(json.dumps(t,ensure_ascii=False));(p/'cert.json').write_text(json.dumps(c,ensure_ascii=False));assert len(list(p.iterdir()))==3
        # No package manager, source tree, inherited NODE_OPTIONS or module search path.
        r=subprocess.run([NODE,'check.cjs','table.json','cert.json'],cwd=p,capture_output=True,text=True,env={'HOME':tmp,'PATH':''},timeout=10)
        assert r.returncode==code,(code,r.returncode,r.stdout,r.stderr)
        d=json.loads(r.stdout);assert d['status']==status,d
        if reason: assert d.get('reason'), d
        return d

def reject(t,c):return check(t,c,1,'invalid',True)

def main():
    t=json.loads((HERE/'xor.task.json').read_text());c=produce(t);assert c==json.loads((HERE/'xor.cert.json').read_text());d=check(t,c,0,'valid');assert (d['kind'],d['size'])==('minimum',2)
    assert c['lesson']==[['01','亮'],['11','灭']]
    for i in range(4):
        bad=copy.deepcopy(c);del bad['lower'][i];reject(t,bad)
    bad=copy.deepcopy(c);bad['lower'][2]=bad['lower'][1];reject(t,bad)
    bad=copy.deepcopy(c);bad['lower'][1]['rival']='AND';reject(t,bad)
    bad=copy.deepcopy(c);bad['lesson'][0][1]='灭';reject(t,bad)
    other=copy.deepcopy(c);other['lesson']=[['10','亮'],['11','灭']];check(t,other,0,'valid')
    # Distinguish "inclusion-minimal" from globally shortest. Neither a nor b can
    # be removed from {a,b}, but {c} teaches the target by itself.
    l={'format':'teach-task/1','rules':['target','A','B'],'questions':['a','b','c'],'labels':[['0','0','0'],['1','0','1'],['0','1','1']],'target':'target','allowed':['a','b','c']}
    shortest=produce(l);assert check(l,shortest,0,'valid')['size']==1
    fake={'format':'teach-cert/1','kind':'minimum','lesson':[['a','0'],['b','0']],'lower':[{'questions':['a'],'rival':'B'},{'questions':['b'],'rival':'A'},{'questions':['c'],'rival':'A'}]};reject(l,fake)
    restricted=json.loads((HERE/'restricted.task.json').read_text());r=produce(restricted);d=check(restricted,r,0,'valid');assert d['kind']=='indistinguishable' and d['rival']=='OR';assert d['columns']==[{'question':q,'target_label':v,'rival_label':v} for q,v in [('00','灭'),('01','亮'),('10','亮')]]
    reject(t,r) # re-enable 11: OR is no longer a witness
    reject(restricted,{**r,'rival':'XOR'});reject(restricted,c)
    one=copy.deepcopy(t);one['rules']=['XOR'];one['labels']=one['labels'][:1];assert check(one,produce(one),0,'valid')['size']==0
    # Covers width=2, custom allowed order and every single missing witness.
    tri={'format':'teach-task/1','rules':['T','A','B','C'],'questions':['x','y','z'],'target':'T','labels':[['0','0','0'],['1','0','0'],['0','1','0'],['0','0','1']],'allowed':['z','x','y']};tc=produce(tri);assert check(tri,tc,0,'valid')['size']==3
    for i in range(3):
        bad=copy.deepcopy(tc);del bad['lower'][i];reject(tri,bad)
    reject(t,{**c,'minimum':2})  # caller cannot declare an answer instead of proving it
    check(t,{**r,'rival':'A'*1048577},2,'inconclusive',True)
    print('PASS: external minimum, every omitted witness, false/non-global certificates, column-by-column rival, changed pool, k=0/1/3, and bounded input.')
if __name__=='__main__':main()
