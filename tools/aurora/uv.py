"""Abwicklung: Netz -> Blender (smart project) -> Felder für das Bemalen"""
import sys; sys.path.insert(0,'/home/claude/ship2')
from studio import *
import numpy as np, time
from asm import normals
from sdf import outer
from numba import njit, prange
@njit(parallel=True)
def outv(P,e):
    o=np.empty((len(P),4))
    for i in prange(len(P)):
        x,y,z=P[i]; o[i,0]=outer(x,y,z); o[i,1]=outer(x+e,y,z)-outer(x-e,y,z); o[i,2]=outer(x,y+e,z)-outer(x,y-e,z); o[i,3]=outer(x,y,z+e)-outer(x,y,z-e)
    return o
def run(src,dst,ang=62,margin=.0009,skin=False):
    d=np.load(src); Vs=[];Fs=[];Ns=[];Ps=[]; k=0
    if 'v' in d: Vs=[d['v']];Fs=[d['f']];Ns=[d['n']];Ps=[np.zeros(len(d['f']),int)]
    else:
        for p in range(4): v,f,n=d['v%d'%p],d['f%d'%p],normals(d['v%d'%p],d['f%d'%p],d['n%d'%p]); Vs.append(v);Fs.append(f+k);Ns.append(n);Ps.append(np.full(len(f),p));k+=len(v)
    V=np.concatenate(Vs);F=np.concatenate(Fs);N=np.concatenate(Ns);P=np.concatenate(Ps); vp=np.concatenate([np.full(len(v),i) for i,v in enumerate(Vs)])
    if skin:      # nur die Außenhaut bekommt ein eigenes Texturblatt, das Innenleben eine Kacheltextur
        c=V[F].mean(1); q=outv(c,.003); g=q[:,1:]/np.maximum(np.linalg.norm(q[:,1:],axis=1,keepdims=True),1e-9); fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); fn/=np.maximum(np.linalg.norm(fn,axis=1,keepdims=True),1e-12); sk=(q[:,0]>-.0095)|((q[:,0]>-.03)&((g*fn).sum(1)>.55)); sk&=(g*fn).sum(1)>.15
        # kleine Flecken der Mehrheit anpassen
        from collections import defaultdict
        for _ in range(3):
            cnt=np.zeros((len(V),2)); [np.add.at(cnt,(F[:,k],sk.astype(int)),1) for k in range(3)]; s_=cnt[F].sum(1); r=s_[:,1]/s_.sum(1); sk=np.where(r>.72,True,np.where(r<.28,False,sk))
        inner=F[~sk]; np.savez(dst.replace('.npz','_innen.npz'),v=V,f=inner,n=N,part=vp); F=F[sk]; print('Haut',sk.sum(),'innen',(~sk).sum())
    # Rumpf, Flügel, Leitwerk trennen, damit sich in der Abwicklung nichts überdeckt
    c=V[F].mean(1); az=np.abs(c[:,2]); g=np.where((c[:,1]>.50)&(az<.17),1,np.where(az>.50,2+(c[:,2]>0),0)); g=np.where((g==0)&(c[:,0]<-2.52),4,g); key=F.astype(np.int64)*5+g[:,None]; u_,inv=np.unique(key,return_inverse=True); vi=u_//5; F=inv.reshape(-1,3).astype(np.int64); V=V[vi];N=N[vi];vp=vp[vi]
    reset(); me=bpy.data.meshes.new('m'); me.from_pydata(V.tolist(),[],F.tolist()); o=bpy.data.objects.new('m',me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active=o; o.select_set(True); [setattr(p,'use_smooth',True) for p in me.polygons]; me.uv_layers.new(name='UVMap')
    t=time.time(); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(ang),island_margin=margin,area_weight=.3,rotate_method='AXIS_ALIGNED'); bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True,scale=True,margin_method='FRACTION',margin=margin,shape_method='CONCAVE'); bpy.ops.object.mode_set(mode='OBJECT')
    print('abgewickelt',round(time.time()-t,1),flush=True)
    me.normals_split_custom_set_from_vertices(N.tolist()); me.calc_tangents(uvmap='UVMap'); nl=len(me.loops); uv=np.zeros(nl*2,np.float32); me.uv_layers[0].data.foreach_get('uv',uv); T=np.zeros(nl*3,np.float32); me.loops.foreach_get('tangent',T); S=np.zeros(nl,np.float32); me.loops.foreach_get('bitangent_sign',S); li=np.zeros(nl,np.int32); me.loops.foreach_get('vertex_index',li)
    uv=uv.reshape(-1,3,2); ar=np.abs((uv[:,1,0]-uv[:,0,0])*(uv[:,2,1]-uv[:,0,1])-(uv[:,2,0]-uv[:,0,0])*(uv[:,1,1]-uv[:,0,1])).sum()/2; print('Füllung',ar.round(3)); np.savez(dst,v=V,f=li.reshape(-1,3),n=N,uv=uv,t=T.reshape(-1,3,3),s=S.reshape(-1,3),part=vp)
if __name__=='__main__': run(sys.argv[1],sys.argv[2],skin=len(sys.argv)>3)
