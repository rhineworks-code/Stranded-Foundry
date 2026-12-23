"""Netzbaukasten fürs Cockpit: gerundete Kästen, Drehkörper, Rohre, Flächen, Rahmen. Achsen wie im Spiel: x vorn, y oben, z rechts."""
import numpy as np, math
PI=math.pi
def nrm(v): v=np.asarray(v,float); return v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-12)
def rx(a): c,s=math.cos(a),math.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]],float)
def ry(a): c,s=math.cos(a),math.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]],float)
def rz(a): c,s=math.cos(a),math.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]],float)
class T:
    """Lage: Spalten von R = lokale Achsen, t = Ursprung"""
    def __init__(s,R=None,t=(0,0,0)): s.R=np.eye(3) if R is None else np.asarray(R,float); s.t=np.asarray(t,float)
    def __mul__(s,o): return T(s.R@o.R,s.R@o.t+s.t)
    def at(s,*p): return s.R@np.asarray(p,float)+s.t
    def off(s,x,y,z,R=None): return s*T(R,(x,y,z))
def axes(u,v,n,t): return T(np.stack([nrm(u),nrm(v),nrm(n)],1),t)
class Netz:
    def __init__(s): s.P=[];s.N=[];s.U=[];s.C=[];s.M=[];s.F=[];s.n=0;s.teil=0;s.K=[]
    def add(s,m,mat,t=None):
        v,n,uv,f=m
        if t is not None:
            v=v@t.R.T+t.t; n=n@t.R.T
            if np.linalg.det(t.R)<0: f=f[:,::-1]
        k=len(v); s.P.append(v); s.N.append(n); s.U.append(uv if uv is not None else np.zeros((k,2))); s.C.append(np.tile(np.array(mat[:4],float),(k,1))); s.M.append(np.tile(np.array([mat[4],mat[5],mat[6]],float),(k,1))); s.K.append(np.full(k,s.teil)); s.F.append(f+s.n); s.n+=k
    def fertig(s): return [np.concatenate(a) for a in(s.P,s.N,s.U,s.C,s.M,s.K,s.F)]
def rbox(sx,sy,sz,r=.01,seg=2,div=.09):
    """Kasten mit runden Kanten, Flächen fein genug geteilt fürs Licht je Ecke"""
    h=np.array([sx,sy,sz])/2; r=min(r,h.min()*.98); V=[];N=[];F=[];n0=0
    def ax(L):
        q=[-L+r-r*math.cos(PI/4*k/seg)/math.cos(0)*1. if False else -L+r*(1-math.sin(PI/4*(k/seg)*1.0)/math.sin(PI/4)*1.) if False else 0 for k in range(seg+1)]
        k=max(1,int(math.ceil(2*(L-r)/div))); t=np.tan(np.linspace(-PI/4,0,seg+1)); return np.concatenate([-(L-r)+t*r,np.linspace(-(L-r),L-r,k+1)[1:-1],(L-r)-t[::-1]*r])
    for a in range(3):
        b=(a+1)%3;c=(a+2)%3; B=ax(h[b]);C=ax(h[c]); bb,cc=np.meshgrid(B,C,indexing='ij')
        for sg in(1,-1):
            p=np.zeros(bb.shape+(3,)); p[...,a]=sg*h[a]; p[...,b]=bb; p[...,c]=cc; q=np.clip(p,-(h-r),h-r); d=nrm(p-q); v=q+d*r; V.append(v.reshape(-1,3)); N.append(d.reshape(-1,3)); nb,nc=len(B),len(C)
            i,j=np.mgrid[0:nb-1,0:nc-1]; i=i.ravel();j=j.ravel(); A=i*nc+j; f=np.concatenate([np.stack([A,A+nc,A+nc+1],1),np.stack([A,A+nc+1,A+1],1)]); F.append((f if sg>0 else f[:,::-1])+n0); n0+=nb*nc
    V=np.concatenate(V); return V,np.concatenate(N),V[:,[0,2]].copy(),np.concatenate(F)
def lathe(prof,seg=24,glatt=42):
    """prof: [(Radius, Höhe längs +z)] von unten nach oben; scharfe Knicke bleiben scharf"""
    P=np.array(prof,float); D=np.diff(P,axis=0); sn=nrm(np.stack([D[:,1],-D[:,0]],1)); a=np.linspace(0,2*PI,seg+1); ca,sa=np.cos(a),np.sin(a); V=[];N=[];U=[];F=[];n0=0
    for k in range(len(D)):
        n=[sn[k],sn[k]]
        if k>0 and (sn[k]*sn[k-1]).sum()>math.cos(math.radians(glatt)): n[0]=nrm(sn[k]+sn[k-1])
        if k<len(D)-1 and (sn[k]*sn[k+1]).sum()>math.cos(math.radians(glatt)): n[1]=nrm(sn[k]+sn[k+1])
        for q in(0,1):
            V.append(np.stack([P[k+q,0]*ca,P[k+q,0]*sa,np.full(seg+1,P[k+q,1])],1)); N.append(np.stack([n[q][0]*ca,n[q][0]*sa,np.full(seg+1,n[q][1])],1)); U.append(np.stack([a/(2*PI),np.full(seg+1,P[k+q,1])],1))
        i=np.arange(seg); A=n0+i; B=n0+seg+1+i; f=[]
        if P[k,0]>1e-6: f.append(np.stack([A,A+1,B+1],1) if P[k+1,0]>1e-6 else np.stack([A,A+1,B],1))
        if P[k+1,0]>1e-6: f.append(np.stack([A,B+1,B],1))
        F+=f; n0+=2*(seg+1)
    return np.concatenate(V),np.concatenate(N),np.concatenate(U),np.concatenate(F)
def cyl(r,h,seg=20,b=.0015,r2=None):
    r2=r if r2 is None else r2; b=min(b,r*.4,r2*.4,h*.45); return lathe([(0,0),(r-b,0),(r-b*.3,b*.3),(r,b),(r2,h-b),(r2-b*.3,h-b*.3),(r2-b,h),(0,h)],seg)
def kugel(r,seg=16,sy=1.):
    a=np.linspace(-PI/2,PI/2,seg//2+1); return lathe([(max(0,r*math.cos(x)),r*math.sin(x)*sy) for x in a],seg,80)
def cr(pts,n=6):
    P=np.array(pts,float); P=np.concatenate([[2*P[0]-P[1]],P,[2*P[-1]-P[-2]]]); o=[]
    for i in range(1,len(P)-2):
        a,b,c,d=P[i-1:i+3]
        for k in range(n): t=k/n; o.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    o.append(P[-2]); return np.array(o)
def runde(w,h,r,n=4):
    """Umriss Rechteck mit runden Ecken, gegen den Uhrzeiger"""
    r=min(r,w/2*.999,h/2*.999); o=[]
    for cx,cy,a0 in((w/2-r,h/2-r,0),(-w/2+r,h/2-r,1),(-w/2+r,-h/2+r,2),(w/2-r,-h/2+r,3)):
        for k in range(n+1): t=(a0+k/n)*PI/2; o.append((cx+r*math.cos(t),cy+r*math.sin(t)))
    return np.array(o)
def sweep(path,quer,up=(0,1,0),zu=False,deckel=True,skal=None):
    """Querschnitt (Radius oder Umriss [m,2]) längs path; up: feste Richtung für die zweite Querachse"""
    P=np.array(path,float); n=len(P); tg=np.gradient(P,axis=0) if not zu else np.roll(P,-1,0)-np.roll(P,1,0); tg=nrm(tg)
    if np.isscalar(quer): m=max(8,min(28,int(8+quer*500))); a=np.linspace(0,2*PI,m,endpoint=False); Q=np.stack([np.cos(a),np.sin(a)],1)*quer
    else:
        Q=np.asarray(quer,float); m=len(Q)
        if (Q[:,0]*np.roll(Q[:,1],-1)-np.roll(Q[:,0],-1)*Q[:,1]).sum()<0: Q=Q[::-1]
    if up is None:
        r=np.array([1,0,0]) if abs(tg[0][0])<.8 else np.array([0,0,1]); b=[]; r=nrm(r-tg[0]*(r@tg[0]))
        for k in range(n): r=nrm(r-tg[k]*(r@tg[k])); b.append(r)
        S=np.array(b); W=np.cross(tg,S)
    else: U=np.tile(np.array(up,float),(n,1)); S=nrm(np.cross(U,tg)); W=np.cross(tg,S)
    qn=np.roll(Q,-1,0)-np.roll(Q,1,0); qn=nrm(np.stack([qn[:,1],-qn[:,0]],1)); sk=np.ones(n) if skal is None else np.asarray(skal)
    V=P[:,None]+(S[:,None]*Q[None,:,:1]+W[:,None]*Q[None,:,1:])*sk[:,None,None]; N=S[:,None]*qn[None,:,:1]+W[:,None]*qn[None,:,1:]
    L=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]); per=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=1))]); uv=np.stack(np.broadcast_arrays(L[:,None],per[None,:]),-1)
    F=[]; K=n if zu else n-1
    for i in range(K):
        j=np.arange(m); a=i*m+j; b=i*m+(j+1)%m; i2=(i+1)%n; c=i2*m+j; d=i2*m+(j+1)%m; F+=[np.stack([a,b,d],1),np.stack([a,d,c],1)]
    V=V.reshape(-1,3);N=N.reshape(-1,3);uv=uv.reshape(-1,2).copy()
    if deckel and not zu:
        for e,sg in((0,-1),(n-1,1)):
            k=len(V); ring=V[e*m:(e+1)*m]; V=np.concatenate([V,ring,[ring.mean(0)]]); N=np.concatenate([N,np.tile(tg[e]*sg,(m+1,1))]); uv=np.concatenate([uv,np.zeros((m+1,2))]); j=np.arange(m); f=np.stack([k+j,k+(j+1)%m,np.full(m,k+m)],1); F.append(f if sg>0 else f[:,::-1])
    F=np.concatenate(F); g=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); 
    if (g*N[F].mean(1)).sum()<0: F=F[:,::-1]
    return V,N,uv,F
def flaeche(fn,us,vs,loch=None,dreh=False,zu=None):
    """Fläche fn(u,v)->Punkte; loch(u,v)->True lässt Zellen weg"""
    u,v=np.meshgrid(us,vs,indexing='ij'); P=fn(u,v); e=1e-4; du=fn(u+e,v)-fn(u-e,v); dv=fn(u,v+e)-fn(u,v-e); N=nrm(np.cross(du,dv)); a,b=len(us),len(vs); i,j=np.mgrid[0:a-1,0:b-1]; i=i.ravel();j=j.ravel()
    if loch is not None: k=~loch((us[i]+us[i+1])/2,(vs[j]+vs[j+1])/2); i=i[k];j=j[k]
    A=i*b+j; F=np.concatenate([np.stack([A,A+b,A+b+1],1),np.stack([A,A+b+1,A+1],1)]); N=N.reshape(-1,3)
    if zu is not None: dreh=((np.asarray(zu,float)-P.reshape(-1,3))*N).sum()<0
    if dreh: F=F[:,::-1]; N=-N
    return P.reshape(-1,3),N,np.stack([u,v],-1).reshape(-1,2).copy(),F
def ringe(R,glatt=50,kappe=None):
    """geschlossene Umrisse [k][m,3] zu einer Haut verbinden (Rahmen, Blenden, Platten)"""
    V=[];N=[];F=[];n0=0; R=[np.asarray(r,float) for r in R]; m=len(R[0]); G=[]
    for k in range(len(R)-1): a=R[k];b=R[k+1]; t=np.roll(a,-1,0)-np.roll(a,1,0)+np.roll(b,-1,0)-np.roll(b,1,0); G.append(nrm(np.cross(t,b-a)))
    for k in range(len(R)-1):
        n=[G[k],G[k]]
        if k>0: w=(G[k]*G[k-1]).sum(1,keepdims=True)>math.cos(math.radians(glatt)); n[0]=np.where(w,nrm(G[k]+G[k-1]),G[k])
        if k<len(R)-2: w=(G[k]*G[k+1]).sum(1,keepdims=True)>math.cos(math.radians(glatt)); n[1]=np.where(w,nrm(G[k]+G[k+1]),G[k])
        V+=[R[k],R[k+1]]; N+=n; j=np.arange(m); a=n0+j;b=n0+(j+1)%m;c=a+m;d=b+m; F+=[np.stack([a,b,d],1),np.stack([a,d,c],1)]; n0+=2*m
    if kappe is not None:
        r=R[-1]; k=nrm(kappe); V+=[r,[r.mean(0)]]; N.append(np.tile(k,(m+1,1))); j=np.arange(m); F.append(np.stack([n0+j,n0+(j+1)%m,np.full(m,n0+m)],1))
    V=np.concatenate(V); return V,np.concatenate(N),V[:,:2].copy(),np.concatenate(F)
def _z(o,z): return np.concatenate([o,np.full((len(o),1),z)],1)
def rahmen(w,h,iw,ih,d,r=.02,ri=.01,b=.003,tief=0.,oy=0.):
    """Blende in der x-y-Ebene, Vorderseite +z bei d; Öffnung iw x ih"""
    i=lambda a,z:_z(runde(iw+2*a,ih+2*a,ri+a,5)+[0,oy],z); o=lambda a,z:_z(runde(w-2*a,h-2*a,max(r-a,.001),5),z)
    return ringe([o(0,0),o(0,d-b),o(b*.3,d-b*.3),o(b,d),i(b,d),i(b*.3,d-b*.3),i(0,d-b),i(0,tief)])
def platte(w,h,d,r=.01,b=.002):
    o=lambda a,z:_z(runde(w-2*a,h-2*a,max(r-a,.0005),4),z); return ringe([o(0,0),o(0,d-b),o(b*.3,d-b*.3),o(b,d)],kappe=(0,0,1))
