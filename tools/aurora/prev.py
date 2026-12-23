import sys; sys.path.insert(0,'/home/claude/ship2')
from studio import *
import numpy as np
def load(fn,name='Rumpf'):
    d=np.load(fn); v=d['v']; V=np.stack([v[:,0],-v[:,2],v[:,1]],1); me=bpy.data.meshes.new(name); me.from_pydata(V.tolist(),[],d['f'].tolist()); n=d['n']; N=np.stack([n[:,0],-n[:,2],n[:,1]],1)
    for p in me.polygons: p.use_smooth=True
    me.normals_split_custom_set_from_vertices(N.tolist()); o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); return o
def light():
    area((3,5,5),(0,0,0),3,650,(1,.96,.9)); area((-5,4,2),(0,0,0),3,250,(.7,.82,1)); area((1,-5,3),(0,0,0),3,300,(.8,.88,1))
if __name__=='__main__':
    reset(); setup(1100,520,10,(.10,.115,.14)); light(); o=load(sys.argv[1]); m=bpy.data.materials.new('w'); b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.55,.55,.54,1); b.inputs['Roughness'].default_value=.38; o.data.materials.append(m)
    for i,(a,b,l) in enumerate((((4.6,-4.6,1.9),(.1,0,.15),40),((-4.4,-4.4,2.4),(-.3,0,.15),40),((3.4,-1.9,1.2),(1.45,-.05,.25),60),((3.2,-3.4,-1.6),(.3,-.2,-.1),50))): cam(a,b,l); shot('/tmp/as/ship%d.png'%i)
    from PIL import Image
    o=Image.new('RGB',(2200,1040)); [o.paste(Image.open('/tmp/as/ship%d.png'%i),(i%2*1100,i//2*520)) for i in range(4)]; o.save('/tmp/s1.png')
