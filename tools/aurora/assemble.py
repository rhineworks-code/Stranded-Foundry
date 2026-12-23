"""Schiff, Fahrwerk, Wrack und Trümmer zusammensetzen, Umgebungsschatten backen, GLB schreiben"""
from parts import *
import numpy as np, cv2, sys, time
from sdf import *
from asm import place, rot
from numba import njit, prange
B=lambda a:np.stack([a[:,0],-a[:,2],a[:,1]],1); OUT='/home/claude/ship2/neu/'; os.makedirs(OUT,exist_ok=True)
@njit(parallel=True)
def innen(P,part):
    o=np.zeros((len(P),5))
    for i in prange(len(P)):
        x,y,z=P[i]; n1=fbm(x*3.,y*3.,z*3.,3); n2=fbm(x*16.,y*16.,z*16.,3); h=holes(x,y,z); c=cutp(x,y,z,part[i]); di=min(max(min(h,c),0.),1.)
        t=min(max((n1-.42)/.12,0.),1.); r=.155*(1-t)+.30*t; g=.180*(1-t)+.295*t; b=.085*(1-t)+.285*t; me=.35+.5*t; ro=.50+.25*n2
        so=n1*.5+n2*.25+(1-min(di/.30,1.))*.34+.22*max(0.,min(1.,(y+.05)/.4)); k=min(max((so-.48)/.34,0.),1.)*.93; r=r*(1-k)+.022*k;g=g*(1-k)+.020*k;b=b*(1-k)+.0185*k; me*=1-.75*k; ro=ro*(1-k)+.85*k
        if n2>.60 and k<.8: r=r*.6+.13;g=g*.6+.062;b=b*.6+.028
        o[i,0]=r;o[i,1]=g;o[i,2]=b;o[i,3]=me;o[i,4]=ro
    return o
mats={}
def M(n):
    if n not in mats: mats[n]=bpy.data.materials.new('S_'+n); mats[n].use_backface_culling=n not in('Glas',)
    return mats[n]
def mesh(name,v,f,n,mat,uv=None,col=None):
    me=bpy.data.meshes.new(name); me.from_pydata(B(v).tolist(),[],f.tolist()); [setattr(p,'use_smooth',True) for p in me.polygons]; l=me.uv_layers.new(name='UVMap'); li=np.zeros(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',li)
    if uv is not None: l.data.foreach_set('uv',uv.astype(np.float32).ravel())
    if col is not None:
        a=me.color_attributes.new('Col','FLOAT_COLOR','POINT'); a.data.foreach_set('color',col[:,:4].astype(np.float32).ravel()); u=np.stack([col[li,4],np.ones(len(li))],1).astype(np.float32); l.data.foreach_set('uv',u.ravel())
    me.normals_split_custom_set_from_vertices(B(n).tolist()); me.materials.append(M(mat)); o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); return o
def tosc(d,wr=False):
    v,n,p=d['v'].copy(),d['n'].copy(),d['part'] if 'part' in d else None
    if wr:
        for q in range(4): v[p==q]=place(q,v[p==q]); n[p==q]=rot(q,n[p==q])
    return v,n
def glas(wr=False):
    """Visier aus einem Stück, minimal unter der Haut; im Wrack zersprungen, große Teile fehlen"""
    from skimage.measure import marching_cubes
    import fast_simplification
    H=.0085; xs=np.arange(.86,2.24,H);ys=np.arange(.10,.60,H);zs=np.arange(-.50,.50,H); X,Y,Z=np.meshgrid(xs,ys,zs,indexing='ij'); q=np.array(_outn(X.ravel(),Y.ravel(),Z.ravel())).reshape(X.shape)+.0028
    v,f,_,_=marching_cubes(q,0.,spacing=(H,)*3); v+=[xs[0],ys[0],zs[0]]; vs=np.array([visor(*p) for p in v]); f=f[(vs[f]<.0075).all(1)]; us,inv=np.unique(f,return_inverse=True); v=v[us]; f=inv.reshape(-1,3)
    if wr:
        c=v[f].mean(1); n=np.array([fbm(p[0]*7+3,p[1]*7,p[2]*7,3) for p in c]); zell=np.array([vn(p[0]*23,p[1]*23,p[2]*23) for p in c]); rand=np.array([visor(*p) for p in c]); f=f[(n+zell*.10+np.clip((rand+.05)/.05,0,1)*.13)>.56]; us,inv=np.unique(f,return_inverse=True); v=v[us]; f=inv.reshape(-1,3)
    v,f=fast_simplification.simplify(v.astype(np.float32),f.astype(np.int32),target_count=min(len(f),5200),agg=3); v=v.astype(np.float64); g=grad_o(v,.004); v-=g[:,:3]*(g[:,3:]+.0028); n=g[:,:3]/np.linalg.norm(g[:,:3],axis=1,keepdims=True); fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); fl=(fn*n[f].sum(1)).sum(1)<0; f[fl]=f[fl][:,::-1]
    if wr: v=place(0,v);n=rot(0,n)
    return v,f,n
@njit(parallel=True)
def _outn(x,y,z):
    o=np.empty(len(x))
    for i in prange(len(x)): o[i]=outer(x[i],y[i],z[i])
    return o
@njit(parallel=True)
def grad_o(P,e):
    G=np.empty((len(P),4))
    for i in prange(len(P)): x,y,z=P[i]; G[i,0]=(outer(x+e,y,z)-outer(x-e,y,z))/(2*e);G[i,1]=(outer(x,y+e,z)-outer(x,y-e,z))/(2*e);G[i,2]=(outer(x,y,z+e)-outer(x,y,z-e))/(2*e);G[i,3]=outer(x,y,z)
    return G
def aoimg(o,others,name,res=1024,sp=40):
    s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.device='CPU'; s.cycles.samples=sp; s.world=s.world or bpy.data.worlds.new('w'); s.world.light_settings.distance=.35
    for x in bpy.data.objects: x.hide_render=x is not o and x not in others
    m=bpy.data.materials.new('ao'); t=m.node_tree.nodes.new('ShaderNodeTexImage'); m.node_tree.nodes.active=t; im=bpy.data.images.new(name,res,res); im.colorspace_settings.name='Non-Color'; t.image=im; old=o.data.materials[0]; o.data.materials[0]=m
    bpy.context.view_layer.update(); [x.select_set(False) for x in bpy.context.view_layer.objects if x]; o.select_set(True); bpy.context.view_layer.objects.active=o; t0=time.time(); bpy.ops.object.bake(type='AO',margin=10,margin_type='EXTEND'); o.data.materials[0]=old; a=np.array(im.pixels[:],np.float32).reshape(res,res,4)[::-1,:,0]; print('AO',name,round(time.time()-t0,1),a.mean(),flush=True); return a
def aovert(o,others,sp=24):
    s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.samples=sp; s.world=s.world or bpy.data.worlds.new('w'); s.world.light_settings.distance=.30
    for x in bpy.data.objects: x.hide_render=x is not o and x not in others
    a=o.data.color_attributes.new('AO','FLOAT_COLOR','POINT'); o.data.color_attributes.active_color=a; o.data.attributes.active_color=a; bpy.context.view_layer.update(); [x.select_set(False) for x in bpy.context.view_layer.objects if x]; o.select_set(True); bpy.context.view_layer.objects.active=o; t0=time.time(); bpy.ops.object.bake(type='AO',target='VERTEX_COLORS'); c=np.zeros(len(o.data.vertices)*4,np.float32); a.data.foreach_get('color',c); c=c.reshape(-1,4)[:,0]; li=np.zeros(len(o.data.loops),np.int32); o.data.loops.foreach_get('vertex_index',li); u=np.zeros(len(li)*2,np.float32); l=o.data.uv_layers[0]; l.data.foreach_get('uv',u); u=u.reshape(-1,2); u[:,1]=c[li]; l.data.foreach_set('uv',u.ravel()); o.data.color_attributes.remove(o.data.color_attributes['AO']); o.data.color_attributes.active_color=o.data.color_attributes['Col']; o.data.color_attributes.render_color_index=0; print('AO',o.name,round(time.time()-t0,1),c.mean(),flush=True)
def orm(name,ao):
    r=np.load('out/%s_rm.npy'%name); R=r.shape[0]; a=cv2.resize(ao,(R,R),interpolation=cv2.INTER_LINEAR); h=R//2; o=np.dstack([r[:,:,1],r[:,:,0],np.clip(a*255,0,255).astype(np.uint8)]); cv2.imwrite(OUT+name+'_orm.png',cv2.resize(o,(h,h),interpolation=cv2.INTER_AREA)); 
    if name=='schiff': d=np.dstack([r[:,:,3]*0,r[:,:,3],r[:,:,2]]); cv2.imwrite(OUT+'schiff_schaden.png',cv2.resize(d,(h,h),interpolation=cv2.INTER_AREA))
    for k in('farbe','normal'): cv2.imwrite(OUT+'%s_%s.png'%(name,k),cv2.imread('out/%s_%s.png'%(name,k)))
def export(fn,objs):
    bpy.context.view_layer.update(); [x.select_set(False) for x in bpy.context.view_layer.objects if x]
    for o in objs: o.hide_viewport=False; o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT+fn,export_format='GLB',use_selection=True,export_tangents=True,export_animations=False,export_materials='EXPORT',export_image_format='NONE',export_yup=True,export_vertex_color='ACTIVE' if False else 'NAME',export_vertex_color_name='Col'); print('GLB',fn,round(os.path.getsize(OUT+fn)/1e6,2),flush=True)
def pieces(d):
    """Trümmer: Stücke der Außenhaut mit Rückseite, flach gelegt"""
    from scipy.spatial import cKDTree
    v,f,n,uv=d['v'],d['f'],d['n'],d['uv']; c=v[f].mean(1); rs=np.random.RandomState(4); C0=[(.35,.02,.45,.34),(-1.3,-.2,1.05,.36),(-1.5,-.2,-.95,.30),(.2,.44,.05,.36),(1.3,-.32,.05,.26),(-1.9,.9,.05,.26),(.9,.1,-.45,.22),(-1.0,-.28,.75,.22),(-.4,-.33,0.,.30),(1.75,.2,.2,.18)]; out=[]
    for k,(x,y,z,r) in enumerate(C0):
        q=c-np.array([x,y,z]); an=np.array([fbm(*(p*7+k*3.1),3) for p in c[(np.abs(q)<r*1.6).all(1)]]); idx=np.where((np.abs(q)<r*1.6).all(1))[0]; m=np.linalg.norm(q[idx],axis=1)+(an-.5)*r*1.1<r; idx=idx[m]; ff=f[idx]; nn0=n[ff].reshape(-1,3).mean(0); keep=(n[ff].mean(1)@nn0)>.2; idx=idx[keep]; ff=f[idx]
        if len(idx)<8: continue
        us,inv=np.unique(ff,return_inverse=True); vv=v[us]; nn=n[us]; ff=inv.reshape(-1,3); u=uv[idx]; ce=vv.mean(0); ax=nn.mean(0); ax/=np.linalg.norm(ax); t=np.cross(ax,[0,0,1.] if abs(ax[2])<.8 else [1.,0,0]); t/=np.linalg.norm(t); R_=np.stack([t,ax,np.cross(t,ax)]); p=(vv-ce)@R_.T; pn=nn@R_.T; bend=rs.uniform(-.9,.9); ph=rs.uniform(0,3); a=p[:,0]*math.cos(ph)+p[:,2]*math.sin(ph); p[:,1]+=bend*a*a
        ed={}; [ed.__setitem__(e,ed.get(e,0)+1) for tr in ff for e in((tr[0],tr[1]),(tr[1],tr[2]),(tr[2],tr[0]))]; bd=[e for e in ed if (e[1],e[0]) not in ed]; th=.014
        o1=mesh('T%d'%k,p,ff,pn,'Haut',u); m=len(p); q2=p-pn*th; Fb=[tr[::-1] for tr in ff.tolist()]; V2=list(q2);N2=list(-pn);F2=list(Fb)
        for e in bd: i=len(V2); a_,b_=e; d_=p[b_]-p[a_]; nn_=np.cross(d_,pn[a_]); nn_/=np.linalg.norm(nn_)+1e-9; V2+=[p[a_],p[b_],q2[b_],q2[a_]]; N2+=[nn_]*4; F2+=[[i+2,i+1,i],[i+3,i+2,i]]
        V2=np.array(V2);N2=np.array(N2); col=np.tile([.13,.12,.105,.6,.55],(len(V2),1)); col[:,:3]*=(.6+.8*np.array([fbm(*(q_*12),3) for q_ in V2]))[:,None]; o2=mesh('T%d_i'%k,V2,np.array(F2),N2,'Innen',None,col); u2=np.zeros(len(o2.data.loops)*2,np.float32); o2.data.uv_layers[0].data.foreach_get('uv',u2); u2[1::2]=.8; o2.data.uv_layers[0].data.foreach_set('uv',u2); out+=[o1,o2]
    return out
if __name__=='__main__':
    wr=sys.argv[-1]=='w'
    if not wr:
        reset(); hu=np.load('hull_uv.npz'); a=mesh('Rumpf',hu['v'],hu['f'],hu['n'],'Haut',hu['uv']); te=np.load('technik.npz'); T1=mesh('Technik',te['v'][:,[0,2,1]]*[1,1,-1],te['f'],te['n'][:,[0,2,1]]*[1,1,-1],'Technik',None,te['c']); fw=np.load('fahrwerk.npz'); FW=mesh('Fahrwerk',fw['v'][:,[0,2,1]]*[1,1,-1],fw['f'],fw['n'][:,[0,2,1]]*[1,1,-1],'Technik',None,fw['c']); g=glas(); G1=mesh('Scheiben',g[0],g[1],g[2],'Glas')
        orm('schiff',aoimg(a,[T1],'schiff')); aovert(T1,[a]); aovert(FW,[a]); [setattr(x,'hide_render',False) for x in bpy.data.objects]; export('aurora.glb',[a,T1,FW,G1])
        pc=pieces(hu); export('aurora_truemmer.glb',pc)
    else:
        reset()
        d=np.load('wreck_uv.npz'); v,n=tosc(d,True); W=mesh('Haut',v,d['f'],n,'Haut',d['uv']); i=np.load('wreck_uv_innen.npz'); us,inv=np.unique(i['f'],return_inverse=True); j={'v':i['v'][us],'n':i['n'][us],'part':i['part'][us]}; c=innen(j['v'].astype(np.float64),j['part'].astype(np.int64)); v,n=tosc(j,True); I=mesh('Innen',v,inv.reshape(-1,3),n,'Innen',None,c); t=np.load('technik_wrack.npz'); T2=mesh('Technik',t['v'][:,[0,2,1]]*[1,1,-1],t['f'],t['n'][:,[0,2,1]]*[1,1,-1],'Technik',None,t['c']); g=glas(True); G2=mesh('Scheiben',g[0],g[1],g[2],'Glas')
        gr=bpy.data.meshes.new('b'); gr.from_pydata([(-9,-9,.02),(9,-9,.02),(9,9,.02),(-9,9,.02)],[],[[0,1,2,3]]); gr=bpy.data.objects.new('b',gr); bpy.context.collection.objects.link(gr)
        orm('wrack',aoimg(W,[I,T2,gr],'wrack')); aovert(I,[W,T2,gr]); aovert(T2,[W,I,gr]); export('aurora_wrack.glb',[W,I,T2,G2])
