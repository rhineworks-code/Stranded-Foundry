from rig import *
import time, sys
RES=int(os.environ.get('RES','1024')); OUT='/home/claude/astro/work/game/'; ONLY=os.environ.get('ONLY','')
bpy.ops.wm.open_mainfile(filepath='/home/claude/astro/work/G1.blend')
base=lambda o:o.name.split('.')[0]
lows={o['src']:o for o in bpy.data.objects if o.type=='MESH' and 'src' in o}; his=[o for o in bpy.data.objects if o.type=='MESH' and 'src' not in o]
SEP=('Visier','Lampenglas','Ohrlicht','Statuslicht','Rueckenlicht','Armlicht','Armanzeige')
for o in his+list(lows.values()): o.modifiers.clear(); o.hide_render=False
for o in bpy.data.objects:
    if o.type=='ARMATURE': o.data.pose_position='REST'
s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.device='CPU'; s.cycles.use_denoising=False
if s.world is None: s.world=bpy.data.worlds.new('w')
idx={n:i for i,n in enumerate(lows)}; off=lambda n:Vector((idx[n]%14*2.6,idx[n]//14*2.6,0))
def gk(n): b=base(bpy.data.objects[n]); return 'fein' if b.startswith('Glove') else 'stoff' if b=='Anzug' else 'rest'
HG={'fein':[],'stoff':[],'rest':[]}; sepnames=[n for n in lows if base(bpy.data.objects[n]) in SEP]; mainnames=[n for n in lows if n not in sepnames]; kind={n:gk(n) for n in mainnames}
for o in his:
    n=o.get('par',o.name)
    if o.name in sepnames: o.hide_render=True; continue
    me=o.data; at=me.attributes.new('orig','FLOAT_VECTOR','POINT'); co=np.zeros(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',co); at.data.foreach_set('vector',co)
    if o.data.users>1: o.data=o.data.copy()
    o.data.transform(Matrix.Translation(off(n))); HG[kind[n]].append(o)
mats=set(m for k in HG for o in HG[k] for m in o.data.materials if m)
for m in mats:
    t=m.node_tree
    for n in list(t.nodes):
        if n.type=='TEX_COORD':
            for l in list(n.outputs['Object'].links): a=t.nodes.new('ShaderNodeAttribute'); a.attribute_name='orig'; t.links.new(a.outputs['Vector'],l.to_socket)
Hj={}
for k,v in HG.items():
    for x in bpy.context.view_layer.objects: x.select_set(False)
    for o in v:
        if o.data.uv_layers: o.data.uv_layers[0].name='UVMap'
        o.select_set(True)
    bpy.context.view_layer.objects.active=v[0]; 
    if len(v)>1: bpy.ops.object.join()
    Hj[k]=bpy.context.view_layer.objects.active; Hj[k].name='H_'+k
# niedrige Netze in zwei Gruppen
def join(names,nm,explode=True):
    cp=[]
    for n in names: c=lows[n].copy(); c.data=lows[n].data.copy(); bpy.context.collection.objects.link(c); c.data.transform(Matrix.Translation(off(n))) if explode else None; cp.append(c)
    for v in bpy.context.view_layer.objects: v.select_set(False)
    for c in cp: c.select_set(True)
    bpy.context.view_layer.objects.active=cp[0]; bpy.ops.object.join(); o=bpy.context.view_layer.objects.active; o.name=nm; return o
main=mainnames; G={k:[n for n in main if kind[n]==k] for k in HG}; EX={'fein':(.0042,.010),'stoff':(.013,.034),'rest':(.0060,.016)}
J={k:join(v,'J_'+k) for k,v in G.items()}
for l in lows.values(): l.hide_render=True
for j in J.values(): j.hide_render=True
mt=bpy.data.materials.new('Ziel'); tn=mt.node_tree.nodes.new('ShaderNodeTexImage'); mt.node_tree.nodes.active=tn
for j in J.values(): j.data.materials.clear(); j.data.materials.append(mt)
OUTN={}
def wire(ch):
    """Kanal auf Leuchten legen, damit genau der Wert gebacken wird"""
    for m in mats:
        t=m.node_tree; b=next(n for n in t.nodes if n.type=='BSDF_PRINCIPLED'); out=next(n for n in t.nodes if n.type=='OUTPUT_MATERIAL')
        if ch is None: t.links.new(b.outputs[0],out.inputs[0]); continue
        e=t.nodes.get('BK') or t.nodes.new('ShaderNodeEmission'); e.name='BK'; i=b.inputs[ch]; e.inputs[1].default_value=1.0
        for l in list(e.inputs[0].links): t.links.remove(l)
        if i.is_linked: t.links.new(i.links[0].from_socket,e.inputs[0])
        else: v=i.default_value; e.inputs[0].default_value=(v,v,v,1) if isinstance(v,float) else tuple(v)
        t.links.new(e.outputs[0],out.inputs[0])
def bake(name,ch,sp,typ='EMIT',col='Non-Color'):
    im=bpy.data.images.new(name,RES,RES,float_buffer=False); im.colorspace_settings.name=col; tn.image=im; wire(ch); s.cycles.samples=sp; t0=time.time()
    for k,j in J.items():
        for v in bpy.context.view_layer.objects: v.select_set(False)
        for q,h in Hj.items(): h.hide_render=q!=k
        Hj[k].select_set(True)
        j.hide_render=False; j.select_set(True); bpy.context.view_layer.objects.active=j
        bpy.ops.object.bake(type=typ,use_selected_to_active=True,cage_extrusion=EX[k][0],max_ray_distance=EX[k][1],margin=max(4,RES//256),margin_type='EXTEND',use_clear=False,normal_space='TANGENT'); j.hide_render=True; print('  ',name,k,round(time.time()-t0,1),flush=True)
    im.filepath_raw=OUT+name+'.png'; im.file_format='PNG'; im.save(); print('GEBACKEN',name,round(time.time()-t0,1),flush=True)
if not ONLY or 'c' in ONLY: bake('color','Base Color',int(os.environ.get('SP','6')),col='sRGB')
if not ONLY or 'n' in ONLY: bake('normal',None,2,'NORMAL')
if not ONLY or 'r' in ONLY: bake('rough','Roughness',2)
if not ONLY or 'm' in ONLY: bake('metal','Metallic',1)
if not ONLY or 'a' in ONLY:
    for h in Hj.values(): h.hide_render=True
    a=join(list(lows),'AO',False); a.hide_render=False; a.data.materials.clear(); a.data.materials.append(mt); s.world.light_settings.distance=.22
    ims=sepnames
    # Sonderteile haben eigene UV: aus dem Blatt schieben
    b=join(main,'AOm',False); b.hide_render=False; b.data.materials.clear(); b.data.materials.append(mt); a.hide_render=True
    c=join(ims,'AOs',False); c.hide_render=False
    im=bpy.data.images.new('ao',RES//2,RES//2); im.colorspace_settings.name='Non-Color'; tn.image=im; s.cycles.samples=48; t0=time.time()
    for v in bpy.context.view_layer.objects: v.select_set(False)
    b.select_set(True); bpy.context.view_layer.objects.active=b; bpy.ops.object.bake(type='AO',margin=max(4,RES//512),margin_type='EXTEND'); im.filepath_raw=OUT+'ao.png'; im.file_format='PNG'; im.save(); print('GEBACKEN ao',round(time.time()-t0,1),flush=True)
print('FERTIG')
