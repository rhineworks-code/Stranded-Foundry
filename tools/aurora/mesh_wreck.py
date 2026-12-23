import sys, time
from sdf import *
from skimage.measure import marching_cubes, label
import fast_simplification
H=float(sys.argv[1]); BOX=[((-1.15,2.79),(-.40,.60),(-1.05,1.05)),((-2.78,-.35),(-.40,1.45),(-1.84,1.45)),((-2.35,.4),(-.36,.45),(.60,1.84)),((-2.78,-1.55),(.80,1.60),(-.12,.12))]; TG=[int(a) for a in sys.argv[2].split(',')]; out={}
BOX[0]=((-1.15,2.79),(-.40,.60),(-1.80,1.45))
for p,(bx,by,bz) in enumerate(BOX):
    t=time.time(); xs=np.arange(bx[0],bx[1],H); ys=np.arange(by[0],by[1],H); zs=np.arange(bz[0],bz[1],H); V=wgrid(xs,ys,zs,p); V[0]=V[-1]=1; V[:,0]=V[:,-1]=1; V[:,:,0]=V[:,:,-1]=1
    v,f,_,_=marching_cubes(V,0.,spacing=(H,H,H)); v=(v+np.array([xs[0],ys[0],zs[0]])).astype(np.float32); del V
    # lose Splitter entfernen
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    n,l=connected_components(coo_matrix((np.ones(len(f)*2),(np.concatenate([f[:,0],f[:,1]]),np.concatenate([f[:,1],f[:,2]]))),shape=(len(v),len(v))),directed=False); cnt=np.bincount(l[f[:,0]]); f=f[cnt[l[f[:,0]]]>1500]
    use,inv=np.unique(f,return_inverse=True); v=v[use]; f=inv.reshape(-1,3)
    v3,f3=fast_simplification.simplify(v,f.astype(np.int32),target_count=TG[p],agg=5); v3=v3.astype(np.float64)
    g=wgrad(v3,.0025,p); n=g[:,:3]/np.maximum(np.linalg.norm(g[:,:3],axis=1,keepdims=True),1e-6); a,b,cc=v3[f3[:,0]],v3[f3[:,1]],v3[f3[:,2]]; fn=np.cross(b-a,cc-a); fl=(fn*n[f3].sum(1)).sum(1)<0; print('gedreht',fl.mean().round(3),end=' '); f3[fl]=f3[fl][:,::-1] if fl.mean()>.5 else f3[fl]
    out['v%d'%p]=v3; out['f%d'%p]=f3; out['n%d'%p]=n; print('Teil',p,'roh',len(f),'fertig',len(f3),round(time.time()-t,1),flush=True)
np.savez(sys.argv[3],**out)
