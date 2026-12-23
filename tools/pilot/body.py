"""MakeHuman-Grundkörper (CC0) -> männlicher Körper + schlankes Skelett (Spieltauglich), body.blend"""
import sys, json; sys.path.insert(0,'.')
from studio import *
S='../src/'
V=[];groups={};g=None;UV=[]
for l in open(S+'base.obj'):
    p=l.split()
    if not p: continue
    if p[0]=='v': V.append([float(x) for x in p[1:4]])
    elif p[0]=='g': g=p[1]; groups.setdefault(g,[])
    elif p[0]=='f': groups[g].append([int(x.split('/')[0])-1 for x in p[1:]])
def tgt(f,w):
    for l in open(S+f):
        if l[0]=='#' or not l.strip(): continue
        i,x,y,z=l.split(); i=int(i); V[i][0]+=float(x)*w; V[i][1]+=float(y)*w; V[i][2]+=float(z)*w
tgt('caucasian-male-young.target',1.0); tgt('universal-male-young-averagemuscle-averageweight.target',.55); tgt('universal-male-young-maxmuscle-averageweight.target',.45); tgt('male-young-averagemuscle-averageweight-idealproportions.target',.6)
bi=sorted({i for f in groups['body'] for i in f}); ys=[V[i][1] for i in bi]; lo=min(ys); k=1.82/(max(ys)-lo)
P=[Vector((v[0]*k,-v[2]*k,(v[1]-lo)*k)) for v in V]
sk=json.load(open(S+'default.mhskel')); W=json.load(open(S+'default_weights.mhw'))['weights']
def J(n): ix=sk['joints'][n]; return sum((P[i] for i in ix),Vector())/len(ix)
def H(b): return J(sk['bones'][b]['head'])
def T(b): return J(sk['bones'][b]['tail'])
B={}  # name:(parent,head,tail,[quellknochen])
allb=set(sk['bones'])
B['root']=(None,Vector((0,0,0)),Vector((0,0,.15)),[])
B['pelvis']=('root',H('spine05'),T('spine05'),['root','spine05','pelvis.L','pelvis.R'])
B['spine_01']=('pelvis',H('spine04'),T('spine04'),['spine04']); B['spine_02']=('spine_01',H('spine03'),T('spine03'),['spine03'])
B['spine_03']=('spine_02',H('spine02'),T('spine01'),['spine02','spine01','breast.L','breast.R'])
B['neck']=('spine_03',H('neck01'),T('neck03'),['neck01','neck02','neck03']); B['head']=('neck',H('head'),T('head'),['head'])
def desc(b): 
    o=[]; 
    for n,x in sk['bones'].items():
        if x['parent']==b: o+= [n]+desc(n)
    return o
B['head'][3].extend(desc('head'))
for s,q in (('L','_l'),('R','_r')):
    f=lambda n:n+'.'+s
    B['clavicle'+q]=('spine_03',H(f('clavicle')),T(f('shoulder01')),[f('clavicle'),f('shoulder01')])
    B['upperarm'+q]=('clavicle'+q,H(f('upperarm01')),T(f('upperarm02')),[f('upperarm01')]); a=H(f('upperarm01')); b=T(f('upperarm02'))
    B['upperarm_twist'+q]=('upperarm'+q,a.lerp(b,.5),b,[f('upperarm02')])
    B['lowerarm'+q]=('upperarm'+q,H(f('lowerarm01')),T(f('lowerarm02')),[f('lowerarm01')]); a=H(f('lowerarm01')); b=T(f('lowerarm02'))
    B['lowerarm_twist'+q]=('lowerarm'+q,a.lerp(b,.5),b,[f('lowerarm02')])
    B['hand'+q]=('lowerarm'+q,H(f('wrist')),T(f('metacarpal2')),[f('wrist')]+[f('metacarpal%d'%i) for i in range(1,5)])
    for i,n in enumerate(('thumb','index','middle','ring','pinky')):
        for j in range(3):
            nm='%s_0%d%s'%(n,j+1,q); B[nm]=(('hand'+q) if j==0 else '%s_0%d%s'%(n,j,q),H(f('finger%d-%d'%(i+1,j+1))),T(f('finger%d-%d'%(i+1,j+1))),[f('finger%d-%d'%(i+1,j+1))])
    B['thigh'+q]=('pelvis',H(f('upperleg01')),T(f('upperleg02')),[f('upperleg01'),f('upperleg02')])
    B['calf'+q]=('thigh'+q,H(f('lowerleg01')),T(f('lowerleg02')),[f('lowerleg01'),f('lowerleg02')])
    B['foot'+q]=('calf'+q,H(f('foot')),T(f('foot')),[f('foot')]); toes=[n for n in allb if n.startswith('toe') and n.endswith('.'+s)]
    h=sum((H('toe%d-1.%s'%(i,s)) for i in range(1,6)),Vector())/5; t=T('toe2-3.'+s); B['ball'+q]=('foot'+q,h,t,toes)
used=[x for b in B.values() for x in b[3]]; print('fehlend',allb-set(used))
reset()
def mkmesh(name,faces):
    ix=sorted({i for f in faces for i in f}); m={i:n for n,i in enumerate(ix)}; me=bpy.data.meshes.new(name); me.from_pydata([P[i] for i in ix],[],[[m[i] for i in f] for f in faces]); me.validate(); o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    for bn,(pa,h,t,src) in B.items():
        w={}
        for s in src:
            for i,x in W.get(s,[]):
                if i in m: w[m[i]]=w.get(m[i],0)+x
        if w:
            vg=o.vertex_groups.new(name=bn)
            for i,x in w.items(): vg.add([i],x,'REPLACE')
    for p in me.polygons: p.use_smooth=True
    return o
body=mkmesh('Body',groups['body']); tights=mkmesh('Tights',groups['helper-tights'])
arm=bpy.data.armatures.new('Rig'); ro=bpy.data.objects.new('Rig',arm); bpy.context.collection.objects.link(ro); bpy.context.view_layer.objects.active=ro; bpy.ops.object.mode_set(mode='EDIT')
for n,(pa,h,t,_) in B.items():
    e=arm.edit_bones.new(n); e.head=h; e.tail=t if (t-h).length>.004 else h+Vector((0,0,.03))
    if pa: e.parent=arm.edit_bones[pa]
bpy.ops.object.mode_set(mode='OBJECT')
json.dump({n:[list(h),list(t),pa] for n,(pa,h,t,_) in B.items()},open('rig.json','w'))
print(len(B),'Knochen', len(body.data.vertices), len(tights.data.vertices), bounds([body]), bounds([tights]))
bpy.ops.wm.save_as_mainfile(filepath=bpy.path.abspath('/home/claude/astro/work/body.blend'))
setup(500,900,10); lights()
for o in (body,tights):
    m=bpy.data.materials.new('x'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.5,.4,.35,1); o.data.materials.append(m)
tights.location.x=0; tights.hide_render=True; cam((-1.6,-5,1.3),(0,0,.92),80); shot('/tmp/as/b0.png'); tights.hide_render=False; body.hide_render=True; shot('/tmp/as/b1.png')
body.hide_render=False; tights.hide_render=True; h=B['hand_l'][1]; cam(h+Vector((.35,-.7,.1)),h+Vector((.05,0,-.06)),90); shot('/tmp/as/b2.png')
