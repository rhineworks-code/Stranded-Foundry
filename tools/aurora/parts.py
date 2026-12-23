"""Bauteile: Helm, Ringe, Polster, Gurte, Schläuche, Kästen, Stiefel, Werkstoffe"""
from cloth import *
from mathutils.bvhtree import BVHTree
import mathutils
from mathutils import Matrix, noise
C=math.cos; Sn=math.sin; PI=math.pi
def obj(name,verts,faces,mat,smooth=True,uv=None):
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts],[],faces); me.validate(clean_customdata=False)
    if uv:
        l=me.uv_layers.new(name='UVMap'); 
        for lp in me.loops: l.data[lp.index].uv=uv[lp.vertex_index]
    for p in me.polygons: p.use_smooth=smooth
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    if mat: me.materials.append(mat)
    return o
def mod(o,t,**k):
    m=o.modifiers.new(t,t)
    for a,b in k.items(): setattr(m,a,b)
    return m
def bevel(o,w,seg=3,ang=32): 
    mod(o,'BEVEL',width=w,segments=seg,limit_method='ANGLE',angle_limit=math.radians(ang),harden_normals=False); return o
def bvh(objs):
    dg=bpy.context.evaluated_depsgraph_get(); V=[];F=[]
    for o in objs:
        e=o.evaluated_get(dg); me=e.to_mesh(); n=len(V); V+=[o.matrix_world@v.co for v in me.vertices]; F+=[[n+i for i in p.vertices] for p in me.polygons]; e.to_mesh_clear()
    return BVHTree.FromPolygons(V,F)
def frame(n,up=Vector((0,0,1))):
    n=n.normalized(); r=up.cross(n); r=r.normalized() if r.length>1e-4 else Vector((1,0,0)); return r,n.cross(r).normalized(),n
# ---------------------------------------------------------------- Drehkörper, Rohre, Kästen
def lathe(name,prof,mat,c=(0,0,0),axis=(0,0,1),seg=64,sx=1,sy=1,ref=None,cap=False):
    """prof: [(radius, höhe)], um axis; sx/sy: elliptisch"""
    c=Vector(c); n=Vector(axis).normalized(); r=ref or (Vector((1,0,0)) if abs(n.x)<.9 else Vector((0,1,0))); a=(r-n*r.dot(n)).normalized(); b=n.cross(a); V=[];F=[]
    for (rr,h) in prof:
        for i in range(seg): t=2*PI*i/seg; V.append(c+n*h+a*(C(t)*rr*sx)+b*(Sn(t)*rr*sy))
    for j in range(len(prof)-1):
        for i in range(seg): k=(i+1)%seg; F.append([j*seg+i,j*seg+k,(j+1)*seg+k,(j+1)*seg+i])
    if cap: F.append(list(range(seg))[::-1]); F.append([ (len(prof)-1)*seg+i for i in range(seg)])
    o=obj(name,V,F,mat); mod(o,'EDGE_SPLIT',split_angle=math.radians(38)) if False else None; bpy.context.view_layer.objects.active=o; o.data.set_sharp_from_angle(angle=math.radians(38)); return o
def ringprof(R,w,h,b=.25):
    """Ring mit rechteckigem, gerundetem Querschnitt: Radius R, Dicke w, Höhe h"""
    p=[]; q=min(w,h)*b
    for cx,cz,a0 in ((R+w-q,h/2-q,0),(R+q,h/2-q,1),(R+q,-h/2+q,2),(R+w-q,-h/2+q,3)):
        for k in range(5): t=(a0+k/4)*PI/2; p.append((cx+q*C(t),cz+q*Sn(t)))
    return p[::-1]+[p[-1]]
def box(name,c,s,mat,b=.01,rot=None,seg=4):
    s=[x/2 for x in s]; V=[Vector((x*s[0],y*s[1],z*s[2])) for x in(-1,1) for y in(-1,1) for z in(-1,1)]; F=[[0,1,3,2],[4,6,7,5],[0,4,5,1],[2,3,7,6],[0,2,6,4],[1,5,7,3]]
    o=obj(name,V,F,mat); bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.bevel(bm,geom=list(bm.edges),offset=min(b,min(s)*.95),segments=seg,profile=.5,affect='EDGES'); bm.to_mesh(o.data); bm.free()
    for p in o.data.polygons: p.use_smooth=True
    o.data.set_sharp_from_angle(angle=math.radians(60))
    if rot: o.matrix_world=Matrix.Translation(c)@(rot.to_4x4() if isinstance(rot,Matrix) else mathutils.Euler(rot).to_matrix().to_4x4())
    else: o.location=c
    return o
def cr(pts,n):
    """Catmull-Rom durch Punkte, n Schritte je Abschnitt"""
    P=[Vector(p) for p in pts]; P=[P[0]*2-P[1]]+P+[P[-1]*2-P[-2]]; o=[]
    for i in range(1,len(P)-2):
        for k in range(n):
            t=k/n; a,b,c,d=P[i-1:i+3]; o.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    o.append(P[-2]); return o
def tube(name,pts,r,mat,n=10,seg=16,ribs=None):
    p=cr(pts,n) if n>1 else [Vector(x) for x in pts]; 
    if ribs:   # Wellschlauch: Abstand, Tiefe
        L=[0]; [L.append(L[-1]+(b-a).length) for a,b in zip(p,p[1:])]; m=max(int(L[-1]/ribs[0]*6),8); q=[]; j=0
        for i in range(m+1):
            s=L[-1]*i/m
            while j<len(L)-2 and L[j+1]<s: j+=1
            q.append(p[j].lerp(p[j+1],(s-L[j])/max(L[j+1]-L[j],1e-6)))
        p=q; rad=[r+ribs[1]*(.5+.5*C(i/6*2*PI)) for i in range(m+1)]
    else: rad=[r]*len(p)
    V=[];F=[]; t=(p[1]-p[0]).normalized(); u=t.orthogonal().normalized()
    for i,x in enumerate(p):
        t=(p[min(i+1,len(p)-1)]-p[max(i-1,0)]).normalized(); u=(u-t*u.dot(t)).normalized(); v=t.cross(u)
        for k in range(seg): a=2*PI*k/seg; V.append(x+(u*C(a)+v*Sn(a))*rad[i])
    for i in range(len(p)-1):
        for k in range(seg): l=(k+1)%seg; F.append([i*seg+k,i*seg+l,(i+1)*seg+l,(i+1)*seg+k])
    F.append(list(range(seg))[::-1]); F.append([(len(p)-1)*seg+k for k in range(seg)]); return obj(name,V,F,mat)
# ---------------------------------------------------------------- Teile, die sich der Oberfläche anlegen
def pad(name,tree,c,n,w,h,th,mat,up=Vector((0,0,1)),corner=.35,off=.002,res=26,puff=0.0,edge=.18,relax=6,reach=.12):
    """Polster/Tasche/Aufnäher: Raster in der Tangentialebene, auf die Fläche gestrahlt, relax = Glättung der Falten darunter"""
    n=Vector(n).normalized(); r,u,n=frame(n,up); c=Vector(c); nx=res; ny=max(int(res*h/w),6); D=np.zeros((ny+1,nx+1)); 
    for j in range(ny+1):
        for i in range(nx+1):
            p=c+r*((i/nx-.5)*w)+u*((j/ny-.5)*h)+n*reach; hit=tree.ray_cast(p,-n,reach*2.2); D[j,i]=reach-hit[3] if hit[0] else np.nan
    if np.isnan(D).any(): D=np.where(np.isnan(D),np.nanmin(D) if not np.isnan(D).all() else 0,D)
    D0=D.copy()
    for _ in range(relax*4):
        E=np.pad(D,1,mode='edge'); D=(E[1:-1,:-2]+E[1:-1,2:]+E[:-2,1:-1]+E[2:,1:-1])/4
    D=D+max(0,np.percentile(D0-D,80))*.8
    V=[];uv=[];F=[]; k=corner*min(w,h)/2
    def outline(a,b):   # abgerundetes Rechteck: Abbildung des Rasters
        x=a*w/2; y=b*h/2; 
        ex,ey=abs(x)-(w/2-k),abs(y)-(h/2-k)
        if ex>0 and ey>0:
            m=max(ex,ey); l=math.hypot(ex,ey); f=m/l if l>0 else 1; x=math.copysign(w/2-k+ex*f,x); y=math.copysign(h/2-k+ey*f,y)
        return x,y
    def pt(i,j,z):
        x,y=outline(i/nx*2-1,j/ny*2-1); return c+r*x+u*y+n*(D[j,i]+z)
    for lay in (0,1):
        for j in range(ny+1):
            for i in range(nx+1):
                a=min(i,nx-i)/nx*w; b=min(j,ny-j)/ny*h; e=min(a,b)/(edge*min(w,h)); q=min(e,1); prof=math.sqrt(max(0,1-(1-q)**2)); bul=puff*Sn(PI*i/nx)*Sn(PI*j/ny)
                V.append(pt(i,j,off-.006 if lay==0 else off+th*(.55+.45*prof)+bul)); uv.append((i/nx,j/ny))
    m=(nx+1)*(ny+1); I=lambda l,j,i:l*m+j*(nx+1)+i
    for j in range(ny):
        for i in range(nx): F.append([I(1,j,i),I(1,j,i+1),I(1,j+1,i+1),I(1,j+1,i)])
    for i in range(nx): F.append([I(0,0,i),I(0,0,i+1),I(1,0,i+1),I(1,0,i)]); F.append([I(0,ny,i+1),I(0,ny,i),I(1,ny,i),I(1,ny,i+1)])
    for j in range(ny): F.append([I(0,j+1,0),I(0,j,0),I(1,j,0),I(1,j+1,0)]); F.append([I(0,j,nx),I(0,j+1,nx),I(1,j+1,nx),I(1,j,nx)])
    o=obj(name,V,F,mat,uv=uv); o.data.set_sharp_from_angle(angle=math.radians(50)); return o
def strap(name,tree,pts,w,th,mat,n=14,off=.003,relax=8,closed=False,free=None,reach=.03):
    p=cr(pts+[pts[0]] if closed else pts,n); P=[];N=[]
    for i,x in enumerate(p):
        h=tree.find_nearest(x)
        nn=(x-h[0]); nn=nn.normalized() if nn.length>.004 and nn.dot(h[1])>0 else h[1]
        P.append(h[0]+nn*off if not(free and free(x)) else x); N.append(nn)
    m=len(P)
    for _ in range(relax):
        P=[(P[i-1 if i or closed else 0]+P[i]*2+P[(i+1)%m if closed else min(i+1,m-1)])/4 for i in range(m)]; N=[(N[i-1 if i or closed else 0]+N[i]*2+N[(i+1)%m if closed else min(i+1,m-1)]).normalized() for i in range(m)]
    G=[]
    for i in range(m):
        t=(P[(i+1)%m if closed else min(i+1,m-1)]-P[i-1 if i or closed else 0]).normalized(); sd=t.cross(N[i]); g=0
        for a in (-w*.48,-w*.2,w*.2,w*.48):
            x=P[i]+sd*a; hh=tree.ray_cast(x+N[i]*reach,-N[i],reach*2)
            if hh[0]: g=max(g,(hh[0]-x).dot(N[i])+.0012)
        G.append(min(g,reach))
    G=[max(G[(i+d)%m if closed else min(max(i+d,0),m-1)] for d in (-1,0,1)) for i in range(m)]
    for _ in range(3): G=[(G[i-1 if i or closed else 0]+G[i]*2+G[(i+1)%m if closed else min(i+1,m-1)])/4 for i in range(m)]
    P=[P[i]+N[i]*G[i] for i in range(m)]
    V=[];F=[]; q=th*.35; prof=[(-w/2,0),(-w/2,th-q),(-w/2+q,th),(-w*.42,th*.9),(w*.42,th*.9),(w/2-q,th),(w/2,th-q),(w/2,0)]; k=len(prof)
    for i in range(m):
        t=(P[(i+1)%m if closed else min(i+1,m-1)]-P[i-1 if i or closed else 0]).normalized(); nn=(N[i]-t*N[i].dot(t)).normalized(); s=t.cross(nn)
        for a,b in prof: V.append(P[i]+s*a+nn*b)
    for i in range(m if closed else m-1):
        for a in range(k-1): j=(i+1)%m; F.append([i*k+a,j*k+a,j*k+a+1,i*k+a+1])
    if not closed: F.append(list(range(k))); F.append([(m-1)*k+a for a in range(k)][::-1])
    o=obj(name,V,F,mat); o.data.set_sharp_from_angle(angle=math.radians(45)); return o
def wrap(name,tree,pts,w,th,mat,core,n=14,off=.004,relax=10):
    """Gurt um eine waagerechte Achse (Schulter): von außen auf die Fläche gestrahlt, dadurch ohne Verdrehung"""
    p=cr(pts,n); P=[];N=[]; X=Vector((1,0,0)); m=len(p)
    for x in p:
        c=Vector((x.x,core[0],core[1])); d=(x-c); d.x=0; d.normalize(); r=[]
        for a in (-w*.5,-w*.25,0,w*.25,w*.5):
            h=tree.ray_cast(c+X*a+d*.5,-d,.5); r.append(.5-h[3] if h[0] else (x-c).length)
        P.append((c,d,max(r)*.6+sorted(r)[2]*.4+off)); 
    R=[q[2] for q in P]
    R=[max(R[max(i-1,0)],R[i],R[min(i+1,m-1)]) for i in range(m)]
    for _ in range(relax): R=[(R[max(i-1,0)]+2*R[i]+R[min(i+1,m-1)])/4 for i in range(m)]
    Q=[P[i][0]+P[i][1]*R[i] for i in range(m)]; V=[];F=[]; q=th*.35; prof=[(-w/2,-.004),(-w/2,th-q),(-w/2+q,th),(-w*.42,th*.9),(w*.42,th*.9),(w/2-q,th),(w/2,th-q),(w/2,-.004)]; k=len(prof)
    for i in range(m):
        t=(Q[min(i+1,m-1)]-Q[max(i-1,0)]).normalized(); d=P[i][1]; s=t.cross(d).normalized(); nn=s.cross(t).normalized()
        for a,b in prof: V.append(Q[i]+s*a+nn*b)
    for i in range(m-1):
        for a in range(k-1): F.append([i*k+a,(i+1)*k+a,(i+1)*k+a+1,i*k+a+1])
    F.append(list(range(k))); F.append([(m-1)*k+a for a in range(k)][::-1]); o=obj(name,V,F,mat); bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(o.data); bm.free(); o.data.set_sharp_from_angle(angle=math.radians(45)); return o
def groove(o,c,n,up,w,h,ins,mat,rad=.0011,corner=.35,k=60):
    """Fuge auf einer Platte: abgerundetes Rechteck, auf die Platte gestrahlt"""
    t=bvh([o]); r,u,n=frame(Vector(n),Vector(up)); a,b=w/2-ins,h/2-ins; q=min(a,b)*corner; L=[]
    for i in range(k):
        g=2*PI*i/k; x=math.copysign(abs(C(g))**.38,C(g))*a; y=math.copysign(abs(Sn(g))**.38,Sn(g))*b; H=t.ray_cast(Vector(c)+r*x+u*y+n*.1,-n,.2)
        if H[0]: L.append(H[0]-n*.0002)
    if len(L)<8: return None
    x=tube('Fuge',L+[L[0]],rad,mat,1,8); return x
# ---------------------------------------------------------------- Helm
def dome(name,rim,pole,R,c,mat,nv=26,nu=112,scale=1.0,shape=None):
    """Kugelschale vom Rand rim(u)->Richtung bis zum Pol"""
    V=[];F=[]; pole=Vector(pole).normalized(); uv=[]
    def P(d): 
        q=Vector((d.x*R[0],d.y*R[1],d.z*R[2]))*scale
        return Vector(c)+(shape(q,d) if shape else q)
    for j in range(nv):
        for i in range(nu):
            a=rim(2*PI*i/nu).normalized(); w=a.angle(pole); t=j/nv; d=(a*Sn((1-t)*w)+pole*Sn(t*w))/Sn(w); V.append(P(d.normalized())); uv.append((i/nu,t))
    V.append(P(pole)); uv.append((0,1))
    for j in range(nv-1):
        for i in range(nu): k=(i+1)%nu; F.append([j*nu+i,j*nu+k,(j+1)*nu+k,(j+1)*nu+i])
    F+=[[(nv-1)*nu+i,(nv-1)*nu+(i+1)%nu,nv*nu] for i in range(nu)]
    o=obj(name,V,F,mat,uv=uv); bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(o.data); bm.free(); return o
def sph(az,el): az=math.radians(az); el=math.radians(el); return Vector((Sn(az)*C(el),-C(az)*C(el),Sn(el)))
def rimfn(az,up,dn,p=2.6,tilt=0):
    """Sichtfenster als Superellipse in Winkelkoordinaten"""
    def f(u):
        x=math.copysign(abs(C(u))**(2/p),C(u)); y=math.copysign(abs(Sn(u))**(2/p),Sn(u)); return sph(az*x,(up if y>0 else dn)*y+tilt)
    return f
# ---------------------------------------------------------------- Stiefel
def boot(q,mat_u,mat_s,mat_t,shaft=.27,extra=.011,sole=.026,toe=.010,treads=True):
    b=bpy.data.objects['Body']; o=b.copy(); o.data=b.data.copy(); o.name='Stiefel_'+q; bpy.context.collection.objects.link(o); s=1 if head('foot_'+q).x>0 else -1
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.co.z>shaft+.05 or v.co.x*s<0],context='VERTS'); bmesh.ops.subdivide_edges(bm,edges=bm.edges,cuts=1,use_grid_fill=True); bm.normal_update()
    an=head('foot_'+q)
    for v in bm.verts:
        f=ss(.20,.10,v.co.z); z=v.co.z; e=extra+(1-f)*.010+toe*ss(an.y-.07,an.y-.17,v.co.y); v.co+=v.normal*e
    bmesh.ops.holes_fill(bm,edges=[e for e in bm.edges if e.is_boundary]); bm.to_mesh(o.data); bm.free(); o.data.materials.clear(); o.data.materials.append(mat_u); o.vertex_groups.clear()
    bpy.context.view_layer.objects.active=o; m=mod(o,'REMESH',mode='VOXEL',voxel_size=.0045); bpy.ops.object.modifier_apply(modifier=m.name)
    m=mod(o,'SMOOTH',factor=.5,iterations=14); bpy.ops.object.modifier_apply(modifier=m.name)
    me=o.data; pts=[]
    bm=bmesh.new(); bm.from_mesh(me)
    for v in bm.verts:
        z=v.co.z
        if z<.012: v.co.z=-sole*.35+(z)*.2 if z<0 else z*.9-sole*.2
        # Schnürzone / Falten über dem Spann
        d=(v.co-an); fl=math.exp(-((z-.105)/.03)**2)*ss(an.y+.02,an.y-.06,v.co.y); v.co+=v.normal*(.0022*Sn(z*420)*fl)
        if .05<z<.055 or .148<z<.153: v.co-=v.normal*.0012
        pts.append(v.co.copy())
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.co.z>shaft],context='VERTS'); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth=True
    # Sohle: Hülle des Fußabdrucks
    foot=[(p.x,p.y) for p in pts if p.z<.045]; h=mathutils.geometry.convex_hull_2d([Vector(p) for p in foot]); H=[Vector(foot[i]) for i in h]; L=[]; N=90
    per=[0]; [per.append(per[-1]+(H[(i+1)%len(H)]-H[i]).length) for i in range(len(H))]
    for i in range(N):
        s0=per[-1]*i/N; j=max(k for k in range(len(H)) if per[k]<=s0); L.append(H[j].lerp(H[(j+1)%len(H)],(s0-per[j])/max(per[j+1]-per[j],1e-6)))
    for _ in range(6): L=[(L[i-1]+L[i]*2+L[(i+1)%N])/4 for i in range(N)]
    cx=sum((p for p in L),Vector((0,0)))/N; y0=min(p.y for p in L); y1=max(p.y for p in L); 
    def waist(p):   # Taille in der Fußmitte
        t=(p.y-y0)/(y1-y0); k=1-.13*math.exp(-((t-.60)/.13)**2); return Vector((cx.x+(p.x-cx.x)*k,p.y))
    L=[waist(p) for p in L]
    def ly(sc,z,lift=True): 
        return [Vector((cx.x+(p.x-cx.x)*(1+sc/.05),cx.y+(p.y-cx.y)*(1+sc/.14),z+(.016*ss(y0+.075,y0,p.y) if lift else 0))) for p in L]
    lay=[ly(-.001,.020),ly(.0035,.017),ly(.0045,.010),ly(.0035,.004),ly(.0055,.001),ly(.006,-sole*.5),ly(.004,-sole+.002),ly(.001,-sole)]
    V=[v for l in lay for v in l]; F=[[j*N+i,(j+1)*N+i,(j+1)*N+(i+1)%N,j*N+(i+1)%N] for j in range(len(lay)-1) for i in range(N)]; F+=[list(range((len(lay)-1)*N,len(lay)*N))[::-1],list(range(N))]
    so=obj('Sohle_'+q,V,F,mat_s); bm=bmesh.new(); bm.from_mesh(so.data); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(so.data); bm.free(); so.data.set_sharp_from_angle(angle=math.radians(40))
    out=[o,so]
    if treads:
        for i in range(0,N,3):
            a=L[i]; t=(L[(i+1)%N]-L[i-1]).normalized(); nn=Vector((t.y,-t.x)); nn=nn if nn.dot(a-cx)>0 else -nn; R=Matrix(((t.x,nn.x,0),(t.y,nn.y,0),(0,0,1))); z=-sole*.62+.016*ss(y0+.075,y0,a.y)
            out.append(box('Stollen',Vector((a.x+nn.x*.0045,a.y+nn.y*.0045,z)),(.0105,.010,sole*.62),mat_s,.002,R,2))
    return out
# ---------------------------------------------------------------- Werkstoffe
class N:
    def __init__(s,name):
        s.m=bpy.data.materials.new(name); s.t=s.m.node_tree; s.b=s.t.nodes['Principled BSDF']
    def n(s,t,**k):
        x=s.t.nodes.new(t)
        for a,b in k.items():
            if a[0]=='i' and a[1:].isdigit(): x.inputs[int(a[1:])].default_value=b
            else: setattr(x,a,b)
        return x
    def l(s,a,b): s.t.links.new(a,b)
    def coord(s): return s.n('ShaderNodeTexCoord').outputs['Object']
    def noise(s,sc,det=4,ro=.55,vec=None,dist=0): x=s.n('ShaderNodeTexNoise'); x.inputs['Scale'].default_value=sc; x.inputs['Detail'].default_value=det; x.inputs['Roughness'].default_value=ro; x.inputs['Distortion'].default_value=dist; s.l(vec or s.coord(),x.inputs['Vector']); return x.outputs[0]
    def ramp(s,f,a,b,ca=(0,0,0,1),cb=(1,1,1,1)): x=s.n('ShaderNodeValToRGB'); x.color_ramp.elements[0].position=a; x.color_ramp.elements[1].position=b; x.color_ramp.elements[0].color=ca; x.color_ramp.elements[1].color=cb; s.l(f,x.inputs[0]); return x.outputs[0]
    def math(s,op,a,b=0.0): 
        x=s.n('ShaderNodeMath',operation=op); 
        for i,v in enumerate((a,b)):
            if isinstance(v,(int,float)): x.inputs[i].default_value=v
            else: s.l(v,x.inputs[i])
        return x.outputs[0]
    def mix(s,f,a,b):
        x=s.n('ShaderNodeMix'); x.data_type='RGBA'
        for i,v in ((0,f),(6,a),(7,b)):
            if isinstance(v,(tuple,int,float)): x.inputs[i].default_value=v if not isinstance(v,tuple) or len(v)==4 else (*v,1)
            else: s.l(v,x.inputs[i])
        return x.outputs[2]
    def bump(s,h,st=.3,d=.001,nrm=None): x=s.n('ShaderNodeBump'); x.inputs['Strength'].default_value=st; x.inputs['Distance'].default_value=d; s.l(h,x.inputs['Height']); (nrm and s.l(nrm,x.inputs['Normal'])); return x.outputs[0]
    def set(s,**k):
        M=dict(col='Base Color',rough='Roughness',metal='Metallic',normal='Normal',coat='Coat Weight',coatr='Coat Roughness',emit='Emission Color',es='Emission Strength',spec='Specular IOR Level',trans='Transmission Weight',ior='IOR',sheen='Sheen Weight',alpha='Alpha')
        for a,v in k.items():
            i=s.b.inputs[M[a]]
            if isinstance(v,(tuple,int,float)): i.default_value=(*v,1) if isinstance(v,tuple) and len(v)==3 else v
            else: s.l(v,i)
        return s.m
def fabric(name,col,dirt=(.215,.130,.074),dirtk=.95,weave=1500,rough=.82,crumple=.5,low=.45,stain=.25,mask=None):
    """Gewebe mit Fadenstruktur, feiner Knitterung, Staub von unten und Abrieb"""
    s=N(name); co=s.coord(); sx=s.n('ShaderNodeSeparateXYZ'); s.l(co,sx.inputs[0]); z=sx.outputs[2]
    w1=s.n('ShaderNodeTexWave',wave_type='BANDS',bands_direction='DIAGONAL'); w1.inputs['Scale'].default_value=weave/6; s.l(co,w1.inputs[0]); 
    w2=s.n('ShaderNodeTexWave',wave_type='BANDS',bands_direction='Z'); w2.inputs['Scale'].default_value=weave/6; s.l(co,w2.inputs[0]); wv=s.math('MULTIPLY',w1.outputs[1],w2.outputs[1])
    cr1=s.noise(42,6,.62,co,1.2); cr2=s.noise(150,3,.6,co,.6); h=s.math('ADD',s.math('MULTIPLY',cr1,1.0),s.math('MULTIPLY',cr2,.28))
    nb=s.bump(h,crumple,.006); nb=s.bump(wv,.16,.0006,nb)
    gr=s.math('SUBTRACT',1.0,s.math('DIVIDE',z,low)); gr=s.math('MAXIMUM',gr,0.0); big=s.noise(5.5,6,.65,co,.4); fine=s.noise(38,5,.7,co)
    d=s.math('ADD',s.math('MULTIPLY',gr,.95),s.math('MULTIPLY',s.ramp(big,.46,.80),stain)); d=s.math('MULTIPLY',d,s.ramp(fine,.18,.72,(.35,.35,.35,1))); d=s.math('MULTIPLY',d,dirtk); d=s.math('MINIMUM',d,.92)
    # Schmutz sitzt in den Falten
    ge=s.n('ShaderNodeNewGeometry').outputs['Pointiness']; cav=s.ramp(ge,.40,.50,(1,1,1,1),(0,0,0,1)); base=s.mix(s.math('MULTIPLY',cav,.35),col,tuple(c*.45 for c in col[:3]))
    ao=s.n('ShaderNodeAmbientOcclusion',samples=6); ao.inputs['Distance'].default_value=.028; oc=s.math('SUBTRACT',1.0,ao.outputs['AO']); oc=s.math('MULTIPLY',s.ramp(oc,.10,.75),s.ramp(s.noise(26,5,.65,co),.2,.6,(.45,.45,.45,1))); base=s.mix(s.math('MULTIPLY',oc,.85),base,tuple(c*k for c,k in zip(col[:3],(.30,.24,.19))))
    v=s.noise(9,4,.6,co); base=s.mix(s.math('MULTIPLY',s.ramp(v,.35,.7),.16),base,tuple(c*.72 for c in col[:3])); c=s.mix(d,base,dirt)
    if mask: c=mask(s,co,c)
    return s.set(col=c,rough=rough,normal=nb,sheen=.12,spec=.35)
def plastic(name,col,rough=.35,coat=.0,wear=.35,edge=(.45,.44,.42),metal=0,dirtk=.35):
    s=N(name); co=s.coord(); ge=s.n('ShaderNodeNewGeometry').outputs['Pointiness']; e=s.ramp(ge,.515,.56); n1=s.noise(60,5,.7,co); e=s.math('MULTIPLY',e,s.ramp(n1,.42,.60)); e=s.math('MULTIPLY',e,wear*2); d=s.math('MULTIPLY',s.ramp(s.noise(14,6,.7,co),.48,.78),dirtk)
    c=s.mix(s.math('MINIMUM',e,1.0),col,edge); c=s.mix(d,c,(.17,.10,.06)); r=s.math('ADD',s.math('MULTIPLY',s.noise(30,5,.65,co),.22),rough-.11); r=s.math('ADD',r,s.math('MULTIPLY',d,.3))
    return s.set(col=c,rough=r,metal=metal,coat=coat,normal=s.bump(s.noise(700,2,.5,co),.05,.0004))
def metal(name,col=(.55,.56,.58),rough=.28): return plastic(name,col,rough,0,.2,(.8,.8,.8),1.0,.2)
def rubber(name,col=(.022,.022,.024),rough=.6,grip=0):
    s=N(name); co=s.coord(); h=s.noise(260,3,.6,co); nb=s.bump(h,.15,.0008)
    if grip: v=s.n('ShaderNodeTexVoronoi',feature='DISTANCE_TO_EDGE'); v.inputs['Scale'].default_value=grip; s.l(co,v.inputs['Vector']); nb=s.bump(s.ramp(v.outputs[0],.0,.12),.5,.0012,nb)
    d=s.math('MULTIPLY',s.ramp(s.noise(16,6,.7,co),.42,.75),.45); return s.set(col=s.mix(d,col,(.15,.095,.06)),rough=rough,normal=nb)
def visor(name,col=(1.0,.55,.12),rough=.035,k=1.0): s=N(name); return s.set(col=tuple(c*k for c in col),metal=1.0,rough=rough,coat=1.0,coatr=.02)
def glow(name,col,e): s=N(name); return s.set(col=(.02,.02,.02),emit=col,es=e)
