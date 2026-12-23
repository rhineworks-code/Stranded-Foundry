"""Anzugstoff: Trikot-Hülle -> weiter Schnitt -> Stoffsimulation gegen den Körper"""
import sys; sys.path.insert(0,'.')
from studio import *
import bmesh, json, numpy as np
RIG=json.load(open('rig.json'))
def head(b): return Vector(RIG[b][0])
def tail(b): return Vector(RIG[b][1])
def dseg(p,a,b):
    ab=b-a; t=max(0,min(1,(p-a).dot(ab)/ab.length_squared)); return (p-(a+ab*t)).length,t
def garment(name,thick,cut_foot=.135,sub=2,smooth=12):
    t=bpy.data.objects['Tights']; o=t.copy(); o.data=t.data.copy(); o.name=name; bpy.context.collection.objects.link(o)
    bm=bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.calc_center_median().z<cut_foot],context='FACES'); bm.to_mesh(o.data); bm.free()
    bpy.context.view_layer.objects.active=o; o.select_set(True)
    m=o.modifiers.new('s','SUBSURF'); m.levels=sub; bpy.ops.object.modifier_apply(modifier='s')
    me=o.data; n=len(me.vertices); co=np.zeros(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); nn=np.zeros(n*3); me.vertices.foreach_get('normal',nn); nn=nn.reshape(-1,3)
    T=np.array([thick(Vector(c)) for c in co]); co+=nn*T[:,None]
    e=np.zeros(len(me.edges)*2,int); me.edges.foreach_get('vertices',e); e=e.reshape(-1,2); cnt=np.bincount(e.ravel(),minlength=n)
    ec=np.zeros(len(me.loops),int); 
    # Rand festhalten
    from collections import Counter
    ek=Counter(); [ek.update([tuple(sorted(k)) for k in p.edge_keys]) for p in me.polygons]; bd=np.zeros(n,bool); 
    for k,c in ek.items():
        if c==1: bd[list(k)]=True
    for it in range(smooth):
        s=np.zeros_like(co); np.add.at(s,e[:,0],co[e[:,1]]); np.add.at(s,e[:,1],co[e[:,0]]); a=s/cnt[:,None]; w=.5*(~bd)[:,None]; co=co*(1-w)+a*w
    me.vertices.foreach_set('co',co.ravel()); me.update(); return o,bd
def vg(o,name,fn):
    g=o.vertex_groups.get(name) or o.vertex_groups.new(name=name)
    for v in o.data.vertices:
        w=fn(v.co)
        if w>0: g.add([v.index],min(w,1),'REPLACE')
    return name
def simulate(o,frames,shrink=-.08,pin=None,shr=None,mass=.25,tension=18,bend=.6,pressure=0,grav=1.0,quality=6,air=2.0,dist=.004,rest=None):
    c=bpy.data.objects.get('Coll')
    if not c:
        t=bpy.data.objects['Tights']; c=t.copy(); c.data=t.data.copy(); c.name='Coll'; bpy.context.collection.objects.link(c); m=c.modifiers.new('s','SUBSURF'); m.levels=1
        cm=c.modifiers.new('c','COLLISION'); c.collision.thickness_outer=.004; c.collision.cloth_friction=8
    s=bpy.context.scene; s.gravity=(0,0,-9.81*grav); s.frame_start=1; s.frame_end=frames
    m=o.modifiers.new('cloth','CLOTH'); st=m.settings; st.quality=quality; st.mass=mass; st.tension_stiffness=tension; st.compression_stiffness=tension; st.shear_stiffness=tension*.4; st.bending_stiffness=bend; st.tension_damping=8; st.compression_damping=8; st.shear_damping=8; st.bending_damping=.6; st.air_damping=air
    st.shrink_min=shrink; st.shrink_max=shrink
    if rest:
        o.shape_key_add(name='Basis'); k=o.shape_key_add(name='Rest'); 
        for i,v in enumerate(o.data.vertices): k.data[i].co=rest(v.co)
        k.value=0; st.rest_shape_key=k
    if pin: st.vertex_group_mass=pin; st.pin_stiffness=1.0
    if shr: st.vertex_group_shrink=shr[0]; st.shrink_min=shr[1]; st.shrink_max=shr[2]
    if pressure: st.use_pressure=True; st.uniform_pressure_force=pressure
    cs=m.collision_settings; cs.use_collision=True; cs.distance_min=dist; cs.collision_quality=2; cs.use_self_collision=False
    m.point_cache.frame_end=frames
    t=time.time()
    for f in range(1,frames+1): s.frame_set(f)
    print('Simulation',o.name,len(o.data.vertices),round(time.time()-t,1),'s',flush=True)
    dg=bpy.context.evaluated_depsgraph_get(); ev=o.evaluated_get(dg); me=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=dg); o.modifiers.clear(); old=o.data; o.data=me
    for p in me.polygons: p.use_smooth=True

def ss(a,b,x):
    t=max(0,min(1,(x-a)/(b-a))); return t*t*(3-2*t)
SH={q:(head('upperarm_'+q),(tail('lowerarm_'+q)-head('upperarm_'+q))) for q in 'lr'}
HZ=head('thigh_l').z
def stretch(leg,arm,torso):
    """Ruhelänge des Stoffs: entlang von Bein, Arm und Rumpf länger als der Körper -> Querfalten"""
    def f(p):
        q=Vector(p); 
        if p.z<HZ+.02: q.z+=leg*(p.z-HZ-.02)
        else: q.z+=torso*(p.z-HZ-.02)
        for k in 'lr':
            a,ax=SH[k]; u=ax.normalized(); s=(p-a).dot(u)
            if (p.x>0)==(a.x>0) and s>.0 and p.z>1.0-0*s: q+=u*(arm*s)*ss(.15,.24,abs(p.x))
        return q
    return f
def ringw(p,a,b,t0,w):
    """Band quer um ein Glied: a->b, Lage t0 (Meter ab a), Breite w"""
    u=(b-a).normalized(); s=(p-a).dot(u); r=(p-a-u*s).length
    return 1.0 if abs(s-t0)<w and r<.16 else 0.0
