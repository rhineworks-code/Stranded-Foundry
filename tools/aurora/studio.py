import bpy, math, os, sys, mathutils, time
from mathutils import Vector
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def setup(w=700, h=1000, samples=24, bg=(0.045,0.05,0.06)):
    s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.device='CPU'; s.cycles.samples=samples; s.cycles.use_denoising=True
    try: s.cycles.denoiser='OPENIMAGEDENOISE'
    except Exception: pass
    s.cycles.max_bounces=5; s.render.resolution_x=w; s.render.resolution_y=h; s.render.threads_mode='AUTO'
    s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'
    wd=bpy.data.worlds.new('w'); s.world=wd; wd.use_nodes=True; wd.node_tree.nodes['Background'].inputs[0].default_value=(*bg,1); wd.node_tree.nodes['Background'].inputs[1].default_value=1.0
def area(loc, target, size, power, col=(1,1,1)):
    l=bpy.data.lights.new('a','AREA'); l.energy=power; l.size=size; l.color=col; o=bpy.data.objects.new('a',l); bpy.context.collection.objects.link(o); o.location=loc
    o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); return o
def lights(h=1.8,k=1.0):
    area((-2.6,-2.8,h*1.45),(0,0,h*.62),1.3,150*k,(1,.965,.91)); area((3.2,-1.9,h*.8),(0,0,h*.5),2.4,20*k,(.70,.83,1)); area((2.0,2.6,h*1.35),(0,0,h*.6),.9,190*k,(.78,.89,1)); area((-2.4,2.2,h*.9),(0,0,h*.55),.9,95*k,(1,.80,.62))
    m=bpy.data.materials.new('Boden'); b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.030,.033,.038,1); b.inputs['Roughness'].default_value=.45
    me=bpy.data.meshes.new('Boden'); 
    V=[];F=[]
    prof=[(-12,-.027),(3.0,-.027)]+[(3.0+2.5*math.sin(a),-.027+2.5*(1-math.cos(a))) for a in [math.pi/2*i/12 for i in range(1,13)]]+[(5.5,9)]
    me.from_pydata([(x,y,z) for y,z in prof for x in(-14,14)],[],[[i*2,i*2+1,i*2+3,i*2+2] for i in range(len(prof)-1)]); [setattr(p,'use_smooth',True) for p in me.polygons]; me.materials.append(m); o=bpy.data.objects.new('Boden',me); bpy.context.collection.objects.link(o); return o
def cam(loc,target,lens=70,ortho=None):
    c=bpy.data.cameras.new('c'); c.lens=lens; o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); bpy.context.scene.camera=o
    if ortho: c.type='ORTHO'; c.ortho_scale=ortho
    return o
def shot(path):
    t=time.time(); bpy.context.scene.render.filepath=path; bpy.ops.render.render(write_still=True); print('BILD',path,round(time.time()-t,1),flush=True)
def bounds(objs):
    ps=[o.matrix_world@Vector(c) for o in objs for c in o.bound_box]; return Vector([min(p[i] for p in ps) for i in range(3)]),Vector([max(p[i] for p in ps) for i in range(3)])
