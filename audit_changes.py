"""Recheck the release sources in registry-delta.json; uses only Python stdlib."""
import concurrent.futures, hashlib, io, json, pathlib, re, urllib.request, zipfile
base=pathlib.Path(__file__).resolve().parent
pat=re.compile(r'teaching[\s_-]*(?:dimension|sets?|examples?|samples?)\b|machine[\s_-]*teaching|indistinguishable[\s_-]*rival|机器教学|教学维数|最小教学集', re.I)
def audit(change):
    name,ver,desc=change; url=f'https://download.mooncakes.io/user/{name}/{ver}.zip'; raw=urllib.request.urlopen(url,timeout=90).read();hits=[];files=0;examples=[]
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        for f in z.namelist():
            if not f.endswith(('.mbt','.rs','.js','.ts','.c','.md')):continue
            s=z.read(f).decode('utf-8','replace');files+=1
            for m in pat.finditer(s): hits.append([f,1+s.count('\n',0,m.start()),m.group()]);
            if f.endswith('.mbt') and len(examples)<3:
                m=re.search(r'^pub fn [^\n]{1,180}',s,re.M)
                if m:examples.append([f,m.group()])
    return dict(module=name,version=ver,sha256=hashlib.sha256(raw).hexdigest(),read_files=files,examples=examples,hits=hits)
if __name__=='__main__':
    changes=json.loads((base/'registry-delta.json').read_text())['changed'];
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex: results=list(ex.map(audit,changes))
    (base/'delta-evidence.json').write_text(json.dumps(results,ensure_ascii=False,indent=1));print('Releases:',len(results),'files:',sum(x['read_files'] for x in results),'domain hits:',[(x['module'],x['hits'][:2]) for x in results if x['hits']]);
