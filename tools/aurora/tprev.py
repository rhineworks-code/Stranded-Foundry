from prev import *
import cv2
from asm import place, rot
def tex(name,wreck=False,mat=None):
    d=np.load('%s_uv.npz'%('wreck' if wreck else 'hull')); v,n=d['v'],d['n'].copy(); pt=d['part']
    if wreck: v=v.copy(); [v.__setitem__(pt==p,place(p,v[pt==p])) or n.__setitem__(pt==p,rot(p,n[pt==p])) for p in range(4)]
    B=lambda a:np.stack([a[:,0],-a[:,2],a[:,1]],1); me=bpy.data.meshes.new(name); me.from_pydata(B(v).tolist(),[],d['f'].tolist()); [setattr(p,'use_smooth',True) for p in me.polygons]; l=me.uv_layers.new(name='UVMap'); l.data.foreach_set('uv',d['uv'].astype(np.float32).ravel()); me.normals_split_custom_set_from_vertices(B(n).tolist()); o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    r=np.load('out/%s_rm.npy'%name); cv2.imwrite('out/%s_rm.png'%name,np.dstack([r[:,:,1],r[:,:,0],r[:,:,0]*0+255]))
    m=bpy.data.materials.new(name); t=m.node_tree; b=t.nodes['Principled BSDF']
    def im(f,c):
        x=t.nodes.new('ShaderNodeTexImage'); x.image=bpy.data.images.load('/home/claude/ship/out/'+f); x.image.colorspace_settings.name=c; return x
    t.links.new(im(name+'_farbe.png','sRGB').outputs[0],b.inputs['Base Color']); s=t.nodes.new('ShaderNodeSeparateColor'); t.links.new(im(name+'_rm.png','Non-Color').outputs[0],s.inputs[0]); t.links.new(s.outputs[1],b.inputs['Roughness']); t.links.new(s.outputs[2],b.inputs['Metallic']); nm=t.nodes.new('ShaderNodeNormalMap'); t.links.new(im(name+'_normal.png','Non-Color').outputs[0],nm.inputs['Color']); t.links.new(nm.outputs[0],b.inputs['Normal']); me.materials.append(m); return o
def inner():
    d=np.load('wreck_uv_innen.npz'); v,n=d['v'].copy(),d['n'].copy(); pt=d['part']; 
    for p in range(4): v[pt==p]=place(p,v[pt==p]); n[pt==p]=rot(p,n[pt==p])
    np.savez('/tmp/inn.npz',v=v,f=d['f'],n=n); o=load('/tmp/inn.npz','innen'); m=bpy.data.materials.new('i'); b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.09,.085,.07,1); b.inputs['Metallic'].default_value=.6; b.inputs['Roughness'].default_value=.55; o.data.materials.append(m)
if __name__=='__main__':
    wr=len(sys.argv)>1 and sys.argv[1]=='w'; reset(); setup(1100,520,14,(.10,.115,.14)); light()
    if wr:
        tex('wrack',True); inner(); me=bpy.data.meshes.new('g'); me.from_pydata([(-20,-20,0),(20,-20,0),(20,20,0),(-20,20,0)],[],[[0,1,2,3]]); g=bpy.data.objects.new('g',me); bpy.context.collection.objects.link(g); mg=bpy.data.materials.new('g'); mg.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.16,.09,.06,1); me.materials.append(mg)
        S=(((4.6,-4.6,1.9),(-.4,0,.45),36),((-6.0,-4.0,2.4),(-.8,0,.45),36),((1.6,3.4,1.5),(-.2,0,.4),40),((-.3,-3.2,1.5),(-.4,0,.4),40))
    else: tex('schiff'); S=(((4.6,-4.6,1.9),(.1,0,.15),36),((-4.4,-4.4,2.4),(-.3,0,.3),34),((3.3,-1.9,.75),(1.6,-.05,.1),50),((2.6,-3.4,-1.6),(0,0,.1),34))
    for i,(a,b,l) in enumerate(S): cam(a,b,l); shot('/tmp/as/ship%d.png'%i)
    from PIL import Image
    o=Image.new('RGB',(2200,1040)); [o.paste(Image.open('/tmp/as/ship%d.png'%i),(i%2*1100,i//2*520)) for i in range(4)]; o.save('/tmp/s1.png')
