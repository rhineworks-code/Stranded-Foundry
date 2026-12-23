"""Schleifen und Einzelbewegungen aus den Aufnahmen schneiden -> clips.npz (Weltdrehungen je Knochen, Beckenlage)"""
from mocap import *
FPS=30; B=[b for b,_,_ in MAP]
def smooth(a,s):
    if s<=0: return a
    n=int(s*3); k=np.exp(-.5*(np.arange(-n,n+1)/s)**2); k/=k.sum(); p=np.pad(a,((n,n),)+((0,0),)*(a.ndim-1),mode='edge'); return np.stack([(p[i:i+2*n+1]*k.reshape(-1,*([1]*(a.ndim-1)))).sum(0) for i in range(len(a))])
def smrot(G,s): return {k:mat(smooth(quat(v),s)) for k,v in G.items()}
def feat(G,X):
    P=fk(G,X-X*np.array([1,1,0])); return np.concatenate([P[k] for k in('foot_l','foot_r','toe_l','toe_r','hand_l','hand_r','calf_l','calf_r','head')],1)
def contact(G,X,q):
    P=fk(G,X); return P['toe_'+q][:,2],P['heel_'+q]
def loop(name,lo,hi,s0=0,s1=None,strides=1,head=None,blend=.22,arm=9,sm=.6,phase='l',symm=False,rng=None):
    """beste Schleife der Länge lo..hi Sekunden; dreht in Laufrichtung (head=None: Bewegungsrichtung nach vorn)"""
    G,X=retarget(name,arm=arm,s0=s0,s1=s1); G=smrot(G,sm); X=smooth(X,sm); n=len(X)
    ya=np.unwrap(yaw(G)); ys=smooth(ya,12); G,_=turn(G,X,ys)            # Körper blickt immer nach vorn
    F=feat(G,X); V=np.gradient(F,axis=0)*4; best=None
    for a in range(0,n-int(lo*FPS)):
        for b in range(a+int(lo*FPS),min(n-1,a+int(hi*FPS)+1)):
            if rng and not(rng[0]<=a and b<=rng[1]): continue
            e=np.linalg.norm(F[a]-F[b])+np.linalg.norm(V[a]-V[b])*.6+.6*abs(ys[a]-ys[b])
            if best is None or e<best[0]: best=(e,a,b)
    e,a,b=best; m=b-a
    # Geschwindigkeit in Körperrichtung
    D=(X[b]-X[a]); c,s=math.cos(-ys[a:b].mean()),math.sin(-ys[a:b].mean()); d=np.array([c*D[0]-s*D[1],s*D[0]+c*D[1]])/(m/FPS)
    # Beckenbewegung um die gleichmäßige Fahrt
    t=np.arange(m+1)/m; W=X[a:b+1]-X[a]-t[:,None]*D; W[:,2]=X[a:b+1,2]-t*D[2]; w2=np.stack([c*W[:,0]-s*W[:,1],s*W[:,0]+c*W[:,1],W[:,2]],1); w2[:,:2]-=w2[:-1,:2].mean(0)
    Q={k:quat(v[a:b+1]) for k,v in G.items()}; out={}
    for k,q in Q.items():      # Restabweichung gleichmäßig verteilen
        if q[0]@q[-1]<0: q1=-q[-1]
        else: q1=q[-1]
        M0=mat(q[0]);M1=mat(q1); E=M0@M1.T; ax=quat(E[None])[0]; 
        if ax[0]<0: ax=-ax
        an=2*math.acos(min(1,ax[0])); u=ax[1:]/max(np.linalg.norm(ax[1:]),1e-9); th=an*(t-.5); qq=np.concatenate([np.cos(th/2)[:,None],np.sin(th/2)[:,None]*u],1); out[k]=(mat(qq)@mat(q))[:-1]
    w=w2[:-1].copy()
    if phase:      # Beginn: linker Fuß setzt auf (weitester Punkt vorn)
        P=fk(out,w); fd=np.array([d[0],d[1]])/max(np.linalg.norm(d),1e-6); rel=(P['foot_l'][:,:2]-P['foot_r'][:,:2])@fd; i=int(rel.argmax()); out={k:np.roll(v,-i,0) for k,v in out.items()}; w=np.roll(w,-i,0)
    out,w=floor(out,w); print('%-7s %3d Bilder ab %d  Fehler %.3f  v=(%.2f,%.2f) m/s'%(name,m,a+s0,e,d[0],d[1])); return dict(G=out,X=w,v=d,loop=True,fps=FPS)
def floor(G,w,soft=True):
    """Höhe so, dass der tiefste Fußpunkt den Boden berührt (Sohle), Flugphasen bleiben"""
    g=ground(G,w); w=w.copy(); w[:,2]-=np.percentile(g,20) ; return G,w
def once(name,a,b,arm=9,sm=.6,front=True,keepx=False):
    G,X=retarget(name,arm=arm,s0=a,s1=b); G=smrot(G,sm); X=smooth(X,sm); y=np.median(yaw(G)[:10]) if front else 0; G,X=turn(G,X,y); X=X-X[:1]*np.array([1,1,0]); G,X=floor(G,X); return dict(G=G,X=X,v=np.zeros(2),loop=False,fps=FPS)
def save(cl,fn='/home/claude/astro/work/clips.npz'):
    o={}
    for n,c in cl.items():
        for b in B: o[n+'/'+b]=c['G'][b].astype(np.float32)
        o[n+'/X']=c['X'].astype(np.float32); o[n+'/v']=np.array([*c['v'],c['fps'],c['loop']],np.float32)
    np.savez_compressed(fn,**o)
