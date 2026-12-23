"""Wahre Abstände zu Flügel und Leitwerk nahe am Rumpf (Punktwolke + Suchbaum) -> felder.npz; damit werden die Übergänge glatt"""
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter
def feld(pkt,innen,x,y,z):
    t=cKDTree(pkt); G=np.stack(np.meshgrid(x,y,z,indexing='ij'),-1).reshape(-1,3); d,_=t.query(G,k=1,workers=-1,distance_upper_bound=.6); d=np.minimum(d,.6); d=np.where(innen(G),-d,d); return d.reshape(len(x),len(y),len(z)).astype(np.float32)
def foil(u): return 10.*(.2969*np.sqrt(u)-.126*u-.3516*u*u+.2843*u**3-.1015*u**4)
def bauen(WT,FTT):
    lz=lambda z,k:np.interp(z,np.linspace(0,1.9,len(WT)),WT[:,k]); ly=lambda y,k:np.interp(y,np.linspace(.2,1.7,len(FTT)),FTT[:,k])
    lift=lambda z:-.215+.02*z+1.05*(np.sqrt(np.maximum(z-1.30,0)**2+.0225)-.15)
    s=np.linspace(0,1,700)**2; z=np.arange(-.30,1.25,.0045); U,Z=np.meshgrid(s,z,indexing='ij'); az=np.abs(Z); le,te,th=lz(az,0),lz(az,1),lz(az,2); X=le-U*(le-te); T=th*foil(U)+.005*U
    P=np.concatenate([np.stack([X,lift(az)+q*T,Z],-1).reshape(-1,3) for q in(1,-1)])
    def ci(G): a=np.abs(G[:,2]); l,t,h=lz(a,0),lz(a,1),lz(a,2); u=(l-G[:,0])/(l-t); return (u>0)&(u<1)&(np.abs(G[:,1]-lift(a))<h*foil(np.clip(u,0,1))+.005*u)
    gx=np.arange(-1.45,2.05,.0125);gy=np.arange(-.62,.64,.0125);gz=np.arange(0,1.05,.0125); W=feld(P,ci,gx,gy,gz)
    y=np.arange(.10,1.2,.0045); U,Y=np.meshgrid(s,y,indexing='ij'); yy=np.maximum(Y,.2); le,te,th=ly(yy,0),ly(yy,1),ly(yy,2); X=le-U*(le-te); T=th*foil(U)+.005*U; P=np.concatenate([np.stack([X,Y,q*T],-1).reshape(-1,3) for q in(1,-1)])
    def cf(G): a=np.maximum(G[:,1],.2); l,t,h=ly(a,0),ly(a,1),ly(a,2); u=(l-G[:,0])/(l-t); return (u>0)&(u<1)&(np.abs(G[:,2])<h*foil(np.clip(u,0,1))+.005*u)
    fx=np.arange(-2.15,.30,.0125);fy=np.arange(.20,1.05,.0125);fz=np.arange(0,.62,.0125); F=feld(P,cf,fx,fy,fz)
    np.savez('felder.npz',W=W,F=F)
