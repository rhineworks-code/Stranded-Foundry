from parts import *
import glove as GL, os
def attach(o,bone):
    o.vertex_groups.clear(); g=o.vertex_groups.new(name=bone); g.add(range(len(o.data.vertices)),1.0,'REPLACE'); o['bone']=bone; return o
def skin(o,src):
    """Gewichte der nächstgelegenen Stelle des Anzugs übernehmen"""
    kd=mathutils.kdtree.KDTree(len(src.data.vertices)); [kd.insert(v.co,v.index) for v in src.data.vertices]; kd.balance(); names={g.index:g.name for g in src.vertex_groups}; gs={}
    M=o.matrix_world
    for v in o.data.vertices:
        acc={}; tot=0
        for co,i,d in kd.find_n(M@v.co,4):
            w=1/(d+.003); tot+=w
            for g in src.data.vertices[i].groups:
                nm=names[g.group]
                if nm in RIG: acc[nm]=acc.get(nm,0)+w*g.weight
        for nm,w in acc.items():
            if nm not in gs: gs[nm]=o.vertex_groups.get(nm) or o.vertex_groups.new(name=nm)
            gs[nm].add([v.index],w/tot,'REPLACE')
    return o
def freeze(o):
    """Modifikatoren und Lage anwenden"""
    dg=bpy.context.evaluated_depsgraph_get(); e=o.evaluated_get(dg); me=bpy.data.meshes.new_from_object(e,preserve_all_data_layers=True,depsgraph=dg); o.modifiers.clear(); o.data=me; me.transform(o.matrix_world); o.matrix_world=Matrix.Identity(4); return o
def rigit(objs):
    r=bpy.data.objects['Rig']
    for o in objs:
        for g in list(o.vertex_groups):
            if g.name not in RIG: o.vertex_groups.remove(g)
        m=o.modifiers.new('Rig','ARMATURE'); m.object=r; m.use_deform_preserve_volume=False
def pose(P):
    """P: Knochen -> Drehung (Achse in Weltkoordinaten, Grad), in Reihenfolge"""
    r=bpy.data.objects['Rig']; bpy.context.view_layer.objects.active=r
    for b,ax,deg in P:
        pb=r.pose.bones[b]; bpy.context.view_layer.update(); M=pb.matrix.copy(); h=M.translation.copy(); R=Matrix.Rotation(math.radians(deg),4,Vector(ax)); pb.matrix=Matrix.Translation(h)@R@Matrix.Translation(-h)@M; bpy.context.view_layer.update()
def curl(q,amount,thumb=.6,spread=0):
    r=bpy.data.objects['Rig']; bpy.context.view_layer.update()
    P=[]; 
    w,a,b,mi=[r.pose.bones[n+'_'+q].head for n in('hand','index_01','pinky_01','middle_01')]; pn=(a-w).cross(b-w).normalized(); t=(r.pose.bones['middle_03_'+q].tail-mi).normalized(); f=(mi-w).normalized()
    ax=(a-b).normalized()   # quer über die Hand
    # Vorzeichen: Krümmung zur Handfläche
    R=Matrix.Rotation(.3,3,ax); c=(R@f); s=1 if c.dot(t)>f.dot(t) else -1
    for i,(fn,k) in enumerate((('index',.75),('middle',1.0),('ring',1.12),('pinky',1.2))):
        for j,(g) in enumerate((.55,1.0,.7)): P.append(('%s_0%d_%s'%(fn,j+1,q),ax,s*amount*k*g))
    pose(P); f2=(mi-w).normalized(); pose([('thumb_01_'+q,f2,(1 if q=='l' else -1)*thumb*14),('thumb_02_'+q,ax,s*amount*thumb*.5),('thumb_03_'+q,ax,s*amount*thumb*.7)])
RELAX=[]
for q,s in (('l',1),('r',-1)):
    RELAX+=[('clavicle_'+q,(0,1,0),s*4),('upperarm_'+q,(0,1,0),s*24),('upperarm_'+q,(1,0,0),4),('lowerarm_'+q,(0,1,0),s*8),('lowerarm_'+q,(1,0,0),10),('hand_'+q,(0,1,0),s*6),('thigh_'+q,(0,1,0),s*2.5),('foot_'+q,(0,1,0),-s*2.5)]

def image(name,path,rough=.7,emit=0,bumpk=.25):
    """Bild auf Polster/Anzeige (UV)"""
    s=N(name); t=s.n('ShaderNodeTexImage'); t.image=bpy.data.images.load(os.path.abspath(path)); uv=s.n('ShaderNodeTexCoord').outputs['UV']; s.l(uv,t.inputs[0])
    if emit: return s.set(col=(.004,.006,.008),emit=t.outputs[0],es=emit,rough=.08,coat=1.0,coatr=.03)
    w=s.n('ShaderNodeTexWave',bands_direction='DIAGONAL'); w.inputs['Scale'].default_value=60; s.l(uv,w.inputs[0]); d=s.math('MULTIPLY',s.ramp(s.noise(30,6,.7),.42,.75),.4); return s.set(col=s.mix(d,t.outputs[0],(.17,.10,.06)),rough=rough,normal=s.bump(w.outputs[1],bumpk,.0006))
def quad(name,c,w,h,R,mat):
    """ebene Anzeige mit UV; R: Spalten rechts, oben, normal"""
    V=[Vector(c)+R.col[0]*x*w/2+R.col[1]*y*h/2 for x,y in((-1,-1),(1,-1),(1,1),(-1,1))]; return obj(name,V,[[0,1,2,3]],mat,uv=[(0,0),(1,0),(1,1),(0,1)])
def axes(n,up): r,u,n=frame(Vector(n),Vector(up)); return Matrix((r,u,n)).transposed()
def side_trees(o):
    """getrennte Suchbäume für linkes/rechtes Bein und Arm, damit Bänder nicht überspringen"""
    V=[v.co for v in o.data.vertices]; out={}
    for q,s in (('l',1),('r',-1)):
        a,ax=SH[q]; u=ax.normalized(); arm=[];leg=[]
        for p in o.data.polygons:
            c=p.center
            if c.x*s<=0: continue
            isarm=c.z>1.0 and abs(c.x)>.19 and (c-a).dot(u)>-.02 and ((c-a)-u*(c-a).dot(u)).length<.14
            if isarm: arm.append(list(p.vertices))
            elif c.z<HZ-.02: leg.append(list(p.vertices))
        out['arm_'+q]=BVHTree.FromPolygons(V,arm); out['leg_'+q]=BVHTree.FromPolygons(V,leg)
    return out
def taper(o,wr=.043,hr=(.066,.072),wl=.075,hz=.17,hl=.10,puff=0):
    """Ärmel und Hosenbein laufen sauber in Armring und Stiefel"""
    for v in o.data.vertices:
        p=v.co
        for q,s in (('l',1),('r',-1)):
            if p.x*s<=0: continue
            w=tail('lowerarm_'+q); u=(w-head('lowerarm_'+q)).normalized(); d=(p-w).dot(u); r=(p-w)-u*d
            if p.z>.95 and -wl<d and r.length<.12:
                k=ss(-wl,-.026,d); L=r.length; v.co=w+u*min(d,-.012)+r*((L*(1-k)+(wr+(L-wr)*.10)*k)/max(L,1e-5)); p=v.co
            if p.z<hz+hl:
                k=ss(hz+hl,hz,p.z); c=head('calf_'+q).lerp(head('foot_'+q),(head('calf_'+q).z-p.z)/(head('calf_'+q).z-head('foot_'+q).z)); x,y=p.x-c.x,p.y-c.y-.008; L=math.hypot(x,y); t=math.atan2(y,x); R=1/math.sqrt((C(t)/hr[0])**2+(Sn(t)/hr[1])**2); f=(L*(1-k)+(R+(L-R)*.18)*k)/max(L,1e-5); v.co=Vector((c.x+x*f,c.y+.008+y*f,max(p.z,hz-.03)))
def gloves(q,parts_soft,cols,pads=True,body=None):
    """Handschuh mit Schutzplatten. cols: Stoff, Polsterstoff, Gummi, mat_hart, mat_weich, mat_band"""
    cloth,quilt,rub,hard_m,soft_m,band_m=cols
    g,i=GL.make_glove(q); gm=N('Handschuh_'+q); co=gm.coord(); at=gm.n('ShaderNodeVertexColor',layer_name='Maske'); sp=gm.n('ShaderNodeSeparateColor'); gm.l(at.outputs[0],sp.inputs[0]); d=gm.math('MULTIPLY',gm.ramp(gm.noise(30,6,.7,co),.38,.72),.5)
    fc=gm.mix(gm.math('MULTIPLY',sp.outputs[1],.7),cloth,quilt); fc=gm.mix(gm.math('MULTIPLY',sp.outputs[2],.8),fc,tuple(c*.3 for c in cloth)); fc=gm.mix(sp.outputs[0],fc,rub); cav=gm.ramp(gm.n('ShaderNodeNewGeometry').outputs['Pointiness'],.44,.50,(1,1,1,1),(0,0,0,1)); fc=gm.mix(gm.math('MULTIPLY',cav,.6),fc,(.05,.042,.035)); fc=gm.mix(d,fc,(.16,.10,.06))
    v=gm.n('ShaderNodeTexVoronoi',feature='DISTANCE_TO_EDGE'); v.inputs['Scale'].default_value=420; gm.l(co,v.inputs['Vector']); nb=gm.bump(gm.math('MULTIPLY',gm.ramp(v.outputs[0],0,.15),sp.outputs[0]),.5,.0008); w1=gm.n('ShaderNodeTexWave',bands_direction='DIAGONAL'); w1.inputs['Scale'].default_value=420; gm.l(co,w1.inputs[0]); nb=gm.bump(w1.outputs[1],.2,.0004,nb); nb=gm.bump(gm.noise(120,5,.65,co),.45,.002,nb)
    g.data.materials.clear(); g.data.materials.append(gm.set(col=fc,rough=.74,normal=nb)); parts_soft.append(g); GT=bvh([g]); n=-i['palm']; add=lambda o:(freeze(o),skin(o,g),parts_soft.append(o))
    for fn,wd in (('index',.0150),('middle',.0155),('ring',.0148),('pinky',.0134)):
        p=head(fn+'_01_'+q); d=(tail(fn+'_01_'+q)-p).normalized(); nn=(n-d*n.dot(d)).normalized(); h=GT.ray_cast(p+nn*.05-d*.004,-nn); add(pad('Knoechel',GT,h[0],(nn+d*.10).normalized(),wd,.0225,.0036,hard_m,up=d,corner=.75,off=.0004,res=14,relax=2,puff=.0016,reach=.03,edge=.35))
        if pads:
            for sg,L,W in ((1,.42,.74),(2,.50,.66)):
                a,b=head('%s_0%d_%s'%(fn,sg,q)),tail('%s_0%d_%s'%(fn,sg,q)); d2=(b-a).normalized(); pm=a.lerp(b,.5); nn=(n-d2*n.dot(d2)).normalized(); h=GT.ray_cast(pm+nn*.04,-nn); add(pad('Fingerplatte',GT,h[0],nn,wd*W,(b-a).length*L,.0020,soft_m,up=d2,corner=.6,off=.0003,res=12,relax=1,puff=.0006,reach=.025,edge=.35))
    a,b=head('thumb_02_'+q),tail('thumb_02_'+q); d2=(b-a).normalized(); nn=(n*.6+i['lat']*(-.8 if (i['lat'].dot(a-i['w'])<0) else .8)); nn=(nn-d2*nn.dot(d2)).normalized(); h=GT.ray_cast(a.lerp(b,.5)+nn*.05,-nn); 
    if h[0]: add(pad('Daumenplatte',GT,h[0],nn,.0125,.017,.0024,soft_m,up=d2,corner=.6,off=.0003,res=12,relax=1,puff=.0008,reach=.025,edge=.35))
    cw=i['w'].lerp(i['base'],.50); h=GT.ray_cast(cw+n*.08,-n); add(pad('Handruecken',GT,h[0],n,.052,.044,.0042,soft_m,up=i['ba'],corner=.45,off=.0006,res=22,relax=3,puff=.0010,reach=.05,edge=.12)); add(pad('Handruecken_Platte',GT,h[0]-i['ba']*.002,n,.034,.022,.0068,hard_m,up=i['ba'],corner=.45,off=.0006,res=14,relax=3,puff=.0008,reach=.05,edge=.22))
    ww=i['w']; axh=i['ax']; e1=axh.orthogonal().normalized(); e2=axh.cross(e1); o=strap('Riegel_Hand',GT,[ww+axh*.008+(e1*C(k)+e2*Sn(k))*.045 for k in [2*PI*j/10 for j in range(10)]],.016,.0030,band_m,8,.0008,6,True); freeze(o); attach(o,'hand_'+q); parts_soft.append(o)
    return g,i

def cuff(q,mat,r0=.036,r1=.031,L=.040,n=5):
    """gerippter Übergang vom Armring in den Handschuh"""
    w=tail('lowerarm_'+q); ax=(w-head('lowerarm_'+q)).normalized(); hx=(head('middle_01_'+q)-w).normalized(); P=[]
    m=n*6
    for i in range(m+1): t=i/m; P.append((r0+(r1-r0)*ss(0,1,t)+.0016*Sn(t*n*2*PI),-.022+t*L))
    return lathe('Manschette',P,mat,w,(ax*.5+hx*.5).normalized(),48,1,.86,ref=None)

def cinch(o,a,b,t,w,k=1.0,leg=True):
    """Falten in einem Band quer um das Glied glätten, damit ein Ring sauber sitzt"""
    u=(b-a).normalized(); e1=u.orthogonal().normalized(); e2=u.cross(e1); X=[]
    for v in o.data.vertices:
        if (v.co.x>0)!=(a.x>0) or (leg and v.co.z>1.0): continue
        s_=(v.co-a).dot(u)-t
        if abs(s_)>w: continue
        r=v.co-a-u*(s_+t); L=r.length
        if L<.17: X.append((v,s_,math.atan2(r.dot(e2),r.dot(e1)),L,r))
    H=np.zeros(48); c=np.zeros(48)
    for v,s_,an,L,r in X: i=int((an+PI)/(2*PI)*48)%48; H[i]+=L; c[i]+=1
    H=np.where(c>0,H/np.maximum(c,1),np.nan); m=np.nanmean(H); H=np.where(np.isnan(H),m,H)
    for _ in range(6): H=(np.roll(H,1)+np.roll(H,-1)+2*H)/4
    for v,s_,an,L,r in X:
        f=ss(w,w*.45,abs(s_)); x=(an+PI)/(2*PI)*48-.5; i=int(math.floor(x)); g=x-i; R=(H[i%48]*(1-g)+H[(i+1)%48]*g)*k; v.co+=r.normalized()*((R-L)*f)
    o.data.update()
