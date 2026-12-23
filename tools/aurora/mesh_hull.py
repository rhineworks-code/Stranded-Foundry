import sys, time
from sdf import *
from skimage.measure import marching_cubes
import fast_simplification
H=float(sys.argv[1]); TG=int(sys.argv[2]); OUT=sys.argv[3]
t=time.time(); xs=np.arange(-2.78,2.79,H); ys=np.arange(-.40,1.60,H); zs=np.arange(-H*1.5,1.84,H); V=grid(xs,ys,zs); print('Raster',V.shape,round(time.time()-t,1))
v,f,_,_=marching_cubes(V,0.,spacing=(H,H,H)); v+=np.array([xs[0],ys[0],zs[0]]); del V
c=v[f].mean(1); f=f[c[:,2]>0]; use,inv=np.unique(f,return_inverse=True); v=v[use]; f=inv.reshape(-1,3); e=v[:,2]<H*.75; v[e,2]=0; f=f[v[f][:,:,2].max(1)>0]
v2=np.concatenate([v,v*[1,1,-1]]); f2=np.concatenate([f,f[:,::-1]+len(v)]); key=np.round(v2/1e-5).astype(np.int64); _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); v2=v2[first]; f2=inv.reshape(-1)[f2]; f2=f2[(f2[:,0]!=f2[:,1])&(f2[:,1]!=f2[:,2])&(f2[:,0]!=f2[:,2])]; print('roh',len(f2))
v3,f3=fast_simplification.simplify(v2.astype(np.float32),f2.astype(np.int32),target_count=TG,agg=4); v3=v3.astype(np.float64)
for _ in range(3): g=grad(v3,.0015); gg=(g[:,:3]**2).sum(1); st=np.clip(g[:,3]/np.maximum(gg,.2),-.004,.004); v3-=g[:,:3]*st[:,None]
g=grad(v3,.003); n=g[:,:3]/np.maximum(np.linalg.norm(g[:,:3],axis=1,keepdims=True),1e-6); a,b,cc=v3[f3[:,0]],v3[f3[:,1]],v3[f3[:,2]]; fn=np.cross(b-a,cc-a); fl=(fn*n[f3].sum(1)).sum(1)<0; f3[fl]=f3[fl][:,::-1]
np.savez(OUT,v=v3,f=f3,n=n); print('fertig',len(v3),len(f3),v3.min(0).round(3),v3.max(0).round(3),round(time.time()-t,1))
