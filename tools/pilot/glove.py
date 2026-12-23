"""Handschuhe aus der echten Handform: aufgedoppelt, Nähte, Knöchelschutz, gummierte Fingerkuppen, Beugefalten"""
from cloth import *
import mathutils
FN=('thumb','index','middle','ring','pinky')
def bones(q): return {n:(head(n),tail(n)) for n in RIG if n.endswith('_'+q) and any(n.startswith(f) for f in FN)}
def make_glove(q,thick=.0032,style='soft'):
    b=bpy.data.objects['Body']; o=b.copy(); o.data=b.data.copy(); o.name='Glove_'+q; bpy.context.collection.objects.link(o)
    w=head('hand_'+q); el=head('lowerarm_'+q); ax=(w-el).normalized()
    bm=bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if (v.co.x>0)!=(w.x>0) or (v.co-w).dot(ax)<-.075 or (v.co-w).length>.32],context='VERTS'); bm.to_mesh(o.data); bm.free()
    bpy.context.view_layer.objects.active=o
    m=o.modifiers.new('s','SUBSURF'); m.levels=3; bpy.ops.object.modifier_apply(modifier='s')
    me=o.data; n=len(me.vertices); co=np.zeros(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); 
    e=np.zeros(len(me.edges)*2,int); me.edges.foreach_get('vertices',e); e=e.reshape(-1,2); cnt=np.maximum(np.bincount(e.ravel(),minlength=n),1)
    def lap(a,k,f=.5):
        for _ in range(k):
            s=np.zeros_like(a); np.add.at(s,e[:,0],a[e[:,1]]); np.add.at(s,e[:,1],a[e[:,0]]); a=a*(1-f)+(s/(cnt[:,None] if a.ndim>1 else cnt))*f
        return a
    vol=co.copy(); co=lap(co,24)                                   # Nägel, Adern und Hautfalten glätten
    me.vertices.foreach_set('co',co.ravel()); me.update(); nn=np.zeros(n*3); me.vertices.foreach_get('normal',nn); nn=nn.reshape(-1,3)
    # Lage relativ zu den Fingerknochen
    B=bones(q); names=list(B); D=np.full(n,9.0); S=np.zeros(n); K=np.zeros(n,int); 
    for k,nm in enumerate(names):
        a,c=np.array(B[nm][0]),np.array(B[nm][1]); ab=c-a; t=np.clip(((co-a)@ab)/(ab@ab),0,1); d=np.linalg.norm(co-(a+t[:,None]*ab),axis=1); u=d<D; D[u]=d[u]; S[u]=t[u]; K[u]=k
    seg=np.array([int(x.split('_')[1]) for x in names])[K]; fin=np.array([FN.index(x.split('_')[0]) for x in names])[K]
    # Handrücken-Richtung
    m1,m4=np.array(head('index_01_'+q)),np.array(head('pinky_01_'+q)); wn=np.array(w); palm=np.cross(m1-wn,m4-wn); palm/=np.linalg.norm(palm); 
    tip=np.array(tail('middle_03_'+q)); base=np.array(head('middle_01_'+q)); curl=(tip-base)/np.linalg.norm(tip-base)-(base-wn)/np.linalg.norm(base-wn)
    if curl@palm<0: palm=-palm                                     # Finger krümmen sich zur Handfläche
    back=-(nn@palm); fingerz=(((co-base)@((base-wn)/np.linalg.norm(base-wn)))>-.004)|(fin==0)
    T=np.full(n,thick); onf=(D<.016)&fingerz
    # Beugefalten an den Gelenken (Ober- und Unterseite), Wulst dazwischen
    L=np.array([ (B[x][1]-B[x][0]).length for x in names])[K]; dist0=S*L; dist1=(1-S)*L
    jd=np.where((seg>1)|(fin==0),dist0,9); jd=np.minimum(jd,np.where(seg<3,dist1,9))
    f=np.exp(-(jd/.0065)**2)*onf; T+= f*(.0011*np.cos(jd/.0042*2*np.pi)-.0002)
    # Seitennaht an den Fingern, Kappe an den Kuppen
    side=np.exp(-(back/.16)**2)*onf*(seg>=1); T+=side*.0007
    cap=onf*(seg==3)*np.clip((S-.30)/.05,0,1); T+=cap*.0009
    # Handrücken: Polster in drei Bahnen
    ba=base-wn; lb=np.linalg.norm(ba); ba/=lb; h=(co-wn)@ba/lb; lat=np.cross(ba,palm); lat/=np.linalg.norm(lat); x=(co-wn)@lat; body=(~onf)&(back>.25)&(h>.1)&(h<1.02)
    T+=body*(.0016*np.clip(np.sin(h*np.pi)*1.6,0,1)*(np.abs(np.sin((x-x[body].min() if body.any() else x)/.0165*np.pi))**.35))*np.clip((back-.25)/.3,0,1)
    # Stulpe
    s=(co-wn)@np.array(ax); cuff=np.clip((-s-.012)/.02,0,1); T+=cuff*.004; T+=np.exp(-((s+.016)/.0045)**2)*-.0016
    T+=.00035*np.sin(co@np.array([310,170,240]))*np.sin(co@np.array([-190,330,120]))*(1-cap)
    T=lap(T,1,.35); co+=nn*T[:,None]; me.vertices.foreach_set('co',co.ravel()); me.update()
    # Masken als Farbattribute: R Gummi (Kuppen, Handfläche), G Rücken-Polster, B Naht
    c=me.color_attributes.new('Maske','FLOAT_COLOR','POINT'); A=np.zeros((n,4)); palmz=np.clip((-back-.15)/.25,0,1); A[:,0]=np.maximum(cap,palmz*(h>.08)*(1-cuff)); A[:,1]=body*np.clip((back-.25)/.3,0,1); A[:,2]=side; A[:,3]=1; c.data.foreach_set('color',A.ravel())
    for p in me.polygons: p.use_smooth=True
    return o,dict(w=w,ax=ax,palm=Vector(palm),base=Vector(base),lat=Vector(lat),ba=Vector(ba))
if __name__=='__main__':
    bpy.ops.wm.open_mainfile(filepath='/home/claude/astro/work/body.blend')
    o,i=make_glove('l'); print(len(o.data.vertices))
    m=bpy.data.materials.new('g'); nt=m.node_tree; bs=nt.nodes['Principled BSDF']; at=nt.nodes.new('ShaderNodeVertexColor'); at.layer_name='Maske'; sp=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(at.outputs[0],sp.inputs[0]); mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.inputs[6].default_value=(.55,.54,.5,1); mx.inputs[7].default_value=(.03,.03,.035,1); nt.links.new(sp.outputs[0],mx.inputs[0]); nt.links.new(mx.outputs[2],bs.inputs['Base Color']); bs.inputs['Roughness'].default_value=.6
    o.data.materials.clear(); o.data.materials.append(m); bpy.data.objects['Body'].hide_render=True; bpy.data.objects['Tights'].hide_render=True
    setup(600,700,20); c=i['w']+(i['base']-i['w'])*1.1
    area(c+Vector((-.5,-.8,.8)),c,.4,14); area(c+Vector((.9,-.2,.3)),c,.5,6,(.8,.9,1)); area(c+Vector((.2,.9,.5)),c,.4,14)
    for k,v in enumerate((-i['palm']*1.0+i['lat']*.15, i['palm']*1.0+i['lat']*.2)): cam(c+v.normalized()*.75,c,85); shot('/tmp/as/g%d.png'%k)
