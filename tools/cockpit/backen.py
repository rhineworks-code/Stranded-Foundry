"""Licht je Ecke backen: Himmel (+ Rückstrahlung der Sonne), Warnlicht, Bildschirme und Lampen, Verdeckung -> licht_*.npy"""
import sys; from vorschau import *; import json,time,os,bmesh
from mathutils import Euler
art=sys.argv[1]; SPP=int(sys.argv[2]); [bpy.data.objects.remove(o) for o in list(bpy.data.objects)]
NEU=os.path.exists('neu.npy') and len(sys.argv)>3        # nur geänderte Ecken nachbacken
if NEU:
    m=np.load('neu.npy'); D=np.load('pit.npz'); F0=D['F']; k=m[F0].any(1); idx=np.unique(F0[k]); lage=np.full(len(m),-1); lage[idx]=np.arange(len(idx)); rest,_=laden(F0[~k]); o,d=laden(F0[k])
    # Netz auf die benutzten Ecken verkleinern
    bm=bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table(); lay=bm.verts.layers.int.new('nr')
    for v in bm.verts: v[lay]=v.index
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS'); bm.to_mesh(o.data); bm.free(); nr=np.zeros(len(o.data.vertices),np.int32); o.data.attributes['nr'].data.foreach_get('value',nr)
    b=lambda a:np.stack([a[:,0],-a[:,2],a[:,1]],1); o.data.normals_split_custom_set_from_vertices(b(D['N'][nr]).tolist()); print('neu',len(nr),flush=True)
else: o,d=laden()
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=SPP; sc.cycles.use_denoising=False; sc.cycles.max_bounces=6; sc.cycles.diffuse_bounces=5; sc.cycles.sample_clamp_indirect=6.; J=json.load(open('lage.json'))
w=sc.world or bpy.data.worlds.new('w'); sc.world=w; nt=w.node_tree; bg=nt.nodes['Background']
# Leuchten im Netz strahlen beim Himmel nicht mit
if art!='schirm': o.data.materials[0].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=0; [[mm.node_tree.links.remove(l) for l in list(mm.node_tree.links) if l.to_socket.name=='Emission Strength'] and setattr(mm.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'],'default_value',0) for mm in bpy.data.materials if mm.node_tree and 'Principled BSDF' in mm.node_tree.nodes]
B=lambda v:Vector((v[0],-v[2],v[1]))
# Drehung des Cockpits im Wrack (Godot: YXZ-Euler) -> Richtungen in Cockpitachsen
def godot(e):
    cx,sx,cy,sy,cz,sz=math.cos(e[0]),math.sin(e[0]),math.cos(e[1]),math.sin(e[1]),math.cos(e[2]),math.sin(e[2]); RX=np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]]);RY=np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]]);RZ=np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]]); return RY@RX@RZ
RP=godot((.24,.10,-.10)); inn=lambda v:RP.T@np.array(v,float); SUN=inn((.90,.215,-.42)); SUN/=np.linalg.norm(SUN); UP=inn((0,1,0))
bg.inputs[0].default_value=(0,0,0,1); passes={'DIRECT','INDIRECT'}
if art=='himmel':
    n=lambda t:nt.nodes.new(t); L=nt.links.new; tc=n('ShaderNodeTexCoord'); dp=n('ShaderNodeVectorMath'); dp.operation='DOT_PRODUCT'; dp.inputs[1].default_value=B(UP); L(tc.outputs['Generated'],dp.inputs[0]); mr=n('ShaderNodeMapRange'); mr.inputs[1].default_value=-1; mr.inputs[2].default_value=1; L(dp.outputs['Value'],mr.inputs[0]); r=n('ShaderNodeValToRGB'); e=r.color_ramp.elements; e[0].position=.47; e[0].color=(.16,.12,.085,1); e[1].position=.505; e[1].color=(.62,.56,.52,1)
    for p,c in((.60,(.40,.46,.58,1)),(1.,(.13,.23,.46,1))): q=e.new(p); q.color=c
    L(mr.outputs[0],r.inputs[0]); L(r.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=3.14159*.55
if art=='sonne': su=bpy.data.lights.new('s','SUN'); su.energy=3.14159; su.color=(1,.79,.57); su.angle=.01; so=bpy.data.objects.new('s',su); bpy.context.collection.objects.link(so); so.rotation_mode='QUATERNION'; so.rotation_quaternion=B(SUN).to_track_quat('Z','Y'); passes={'INDIRECT'}
if art=='rot':
    for p in((-.10,1.50,-.62),(-.95,1.55,.45)): pl=bpy.data.lights.new('p','POINT'); pl.energy=10; pl.shadow_soft_size=.05; po=bpy.data.objects.new('p',pl); po.location=B(p); bpy.context.collection.objects.link(po)
if art=='schirm':
    F_=[(1.0,.26,.08),(.95,.55,.18),(1.0,.18,.06),(.55,.85,1.0),(1.0,.30,.10)]
    for k,s in enumerate(J['schirme']):
        a=bpy.data.lights.new('a','AREA'); a.shape='RECTANGLE'; a.size=s['w']; a.size_y=s['h']; a.energy=1.0; a.color=F_[k]; q=bpy.data.objects.new('a',a); R=np.array(s['R']); M=Matrix.Identity(4); u,v,n_=[B(R[:,i]) for i in range(3)]; t=B(np.array(s['t'])+R[:,2]*.004)
        for i in range(3): M[i][0]=u[i];M[i][1]=v[i];M[i][2]=n_[i];M[i][3]=t[i]
        # Flächenlicht strahlt entlang -z
        M=M@Matrix.Rotation(math.pi,4,'Y'); q.matrix_world=M; bpy.context.collection.objects.link(q)
a=o.data.attributes.new('Licht','FLOAT_COLOR','POINT'); o.data.color_attributes.active_color=a; o.data.attributes.active_color=a; bpy.context.view_layer.update(); o.select_set(True); bpy.context.view_layer.objects.active=o; t0=time.time()
if art=='ao': w.light_settings.distance=.22; bpy.ops.object.bake(type='AO',target='VERTEX_COLORS')
else: bpy.ops.object.bake(type='DIFFUSE',pass_filter=passes,target='VERTEX_COLORS')
r=np.zeros(len(o.data.vertices)*4,np.float32); o.data.attributes['Licht'].data.foreach_get('color',r); r=r.reshape(-1,4)[:,:3]; r_=r
if NEU: r_=np.load('licht_%s.npy'%art); r_[nr]=r
np.save('licht_%s.npy'%art,r_); print('LICHT',art,round(time.time()-t0,1),'Mittel',r.mean(0),'max',r.max(0),flush=True)
