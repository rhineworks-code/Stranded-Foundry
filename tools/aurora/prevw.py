from prev import *
reset(); setup(1100,520,10,(.10,.115,.14)); light(); o=load('wreck_all.npz'); m=bpy.data.materials.new('w'); b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.45,.45,.44,1); b.inputs['Roughness'].default_value=.5; o.data.materials.append(m)
me=bpy.data.meshes.new('g'); me.from_pydata([(-20,-20,0),(20,-20,0),(20,20,0),(-20,20,0)],[],[[0,1,2,3]]); g=bpy.data.objects.new('g',me); bpy.context.collection.objects.link(g)
for i,(a,b,l) in enumerate((((4.6,-4.6,1.9),(-.4,0,.45),36),((-6.0,-4.0,2.4),(-.8,0,.45),36),((1.6,3.4,1.5),(-.2,0,.4),40),((-.3,-3.2,1.5),(-.4,0,.4),40))): cam(a,b,l); shot('/tmp/as/ship%d.png'%i)
from PIL import Image
o=Image.new('RGB',(2200,1040)); [o.paste(Image.open('/tmp/as/ship%d.png'%i),(i%2*1100,i//2*520)) for i in range(4)]; o.save('/tmp/s1.png')
