"""Bild aus dem Cockpit (Cycles) zur Kontrolle der Form"""
import bpy,numpy as np,sys,math
from mathutils import Matrix,Vector
def laden(F_=None):
    d=np.load('pit.npz'); P,N,U,C,M,K,F=[d[k] for k in 'PNUCMKF']; F=F if F_ is None else F_; b=lambda a:np.stack([a[:,0],-a[:,2],a[:,1]],1)
    me=bpy.data.meshes.new('pit'); me.vertices.add(len(P)); me.vertices.foreach_set('co',b(P).astype(np.float32).ravel()); me.loops.add(len(F)*3); me.loops.foreach_set('vertex_index',F.astype(np.int32).ravel()); me.polygons.add(len(F)); me.polygons.foreach_set('loop_start',np.arange(0,len(F)*3,3,dtype=np.int32)); me.update(calc_edges=True); me.polygons.foreach_set('use_smooth',np.ones(len(F),bool)); me.normals_split_custom_set_from_vertices(b(N).tolist())
    l=me.uv_layers.new(name='UVMap'); u=U[F.ravel()].copy(); u[:,1]=1-u[:,1]; l.data.foreach_set('uv',u.astype(np.float32).ravel())
    for n,v in(('Col',np.concatenate([C[:,:3],np.ones((len(P),1))],1)),('Mat',np.stack([C[:,3],M[:,0],(M[:,1]==3)*1.,M[:,2]],1))): a=me.attributes.new(n,'FLOAT_COLOR','POINT'); a.data.foreach_set('color',v.astype(np.float32).ravel())
    o=bpy.data.objects.new('pit',me); bpy.context.collection.objects.link(o)
    m=bpy.data.materials.new('m'); nt=m.node_tree; B=nt.nodes['Principled BSDF']; n=lambda t:nt.nodes.new(t); c=n('ShaderNodeAttribute'); c.attribute_name='Col'; q=n('ShaderNodeAttribute'); q.attribute_name='Mat'; s=n('ShaderNodeSeparateColor'); t=n('ShaderNodeTexImage'); t.image=bpy.data.images.load('//tafeln.png' if False else '/home/claude/pit/tafeln.png'); x=n('ShaderNodeMix'); x.data_type='RGBA'; L=nt.links.new; L(q.outputs['Color'],s.inputs[0]); L(s.outputs[2],x.inputs[0]); L(c.outputs['Color'],x.inputs[6]); L(t.outputs[0],x.inputs[7]); L(x.outputs[2],B.inputs['Base Color']); L(s.outputs[0],B.inputs['Metallic']); L(s.outputs[1],B.inputs['Roughness']); L(x.outputs[2],B.inputs['Emission Color']); mu=n('ShaderNodeMath'); mu.operation='MULTIPLY'; mu.inputs[1].default_value=4.; L(q.outputs['Alpha'],mu.inputs[0]); L(mu.outputs[0],B.inputs['Emission Strength']); me.materials.append(m); return o,d
if __name__=='__main__':
    [bpy.data.objects.remove(o) for o in list(bpy.data.objects)]; laden(); sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=int(sys.argv[2]) if len(sys.argv)>2 else 24; sc.cycles.use_denoising=True; sc.render.resolution_x=1000; sc.render.resolution_y=516
    w=sc.world or bpy.data.worlds.new('w'); sc.world=w; w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.68,.95,1); w.node_tree.nodes['Background'].inputs[1].default_value=2.2
    su=bpy.data.lights.new('s','SUN'); su.energy=6; su.color=(1,.8,.58); su.angle=.02; so=bpy.data.objects.new('s',su); bpy.context.collection.objects.link(so); so.rotation_mode='QUATERNION'; so.rotation_quaternion=Vector((.86,.42,.42)).to_track_quat('Z','Y')
    pl=bpy.data.lights.new('p','POINT'); pl.energy=6; pl.shadow_soft_size=.15; po=bpy.data.objects.new('p',pl); po.location=(-.6,0,1.4); bpy.context.collection.objects.link(po)
    cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); bpy.context.collection.objects.link(co); sc.camera=co; cam.clip_start=.01; cam.sensor_fit='VERTICAL'
    for k,v in enumerate(sys.argv[1].split(';')):
        e=[float(q) for q in v.split(',')]; p=Vector((e[0],-e[2],e[1])); t=Vector((e[3],-e[5],e[4])); cam.angle=math.radians(e[6]); co.matrix_world=Matrix.Translation(p)@(t-p).to_track_quat('-Z','Y').to_matrix().to_4x4(); sc.render.filepath='/tmp/pv_%d.png'%k; bpy.ops.render.render(write_still=True)
