"""lade.py <1k|2k> id … : glTF samt Texturen; lade.py tex <2k> id … : Texturen (diff, nor_gl, rough, ao, disp)"""
import json, os, sys, urllib.request, hashlib
UA={'User-Agent':'StrandedFoundry-Dev/1.0'}
def hol(u, z=None):
    r=urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=300)
    if z is None: return r.read()
    os.makedirs(os.path.dirname(z),exist_ok=True)
    with open(z,'wb') as f:
        while (b:=r.read(1<<20)): f.write(b)
def files(i):
    p=f'roh/{i}.files.json'
    if not os.path.exists(p): os.makedirs('roh',exist_ok=True); open(p,'wb').write(hol(f'https://api.polyhaven.com/files/{i}'))
    return json.load(open(p))
def nimm(e,z):
    if not (os.path.exists(z) and os.path.getsize(z)==e['size']):
        hol(e['url'],z)
        assert hashlib.md5(open(z,'rb').read()).hexdigest()==e['md5'],z
if __name__=='__main__':
    a=sys.argv[1:]
    if a[0]=='liste':
        for i in a[2:]:
            f=files(i)
            if 'gltf' in f:
                g=f['gltf'][a[1]]['gltf']; print(i, round((g['size']+sum(x['size'] for x in g['include'].values()))/1e6,1),'MB', [(k,round(v['size']/1e6,1)) for k,v in g['include'].items()])
            else: print(i, {k:round(v[a[1]]['jpg']['size']/1e6,1) for k,v in f.items() if isinstance(v,dict) and a[1] in v and 'jpg' in v[a[1]]})
    elif a[0]=='tex':
        for i in a[2:]:
            for k,v in files(i).items():
                if k in ['Diffuse','nor_gl','Rough','AO','Displacement','arm','Translucent'] and a[1] in v and k!='arm':
                    e=v[a[1]].get('jpg') or v[a[1]]['png']; nimm(e,f"tex/{i}/{k}."+e['url'].rsplit('.',1)[1])
            print('ok',i)
    else:
        for i in a[1:]:
            g=files(i)['gltf'][a[0]]['gltf']; nimm(g,f'mod/{i}/{i}.gltf')
            for k,v in g['include'].items(): nimm(v,f'mod/{i}/{k}')
            print('ok',i,flush=True)
