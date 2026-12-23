import numpy as np, math
def R(yaw,pitch,roll):
    """Grad; Godot-Achsen: yaw um Y, pitch um Z (Nase hoch +), roll um X"""
    y,p,r=map(math.radians,(yaw,pitch,roll)); Ry=np.array([[math.cos(y),0,math.sin(y)],[0,1,0],[-math.sin(y),0,math.cos(y)]]); Rz=np.array([[math.cos(p),-math.sin(p),0],[math.sin(p),math.cos(p),0],[0,0,1]]); Rx=np.array([[1,0,0],[0,math.cos(r),-math.sin(r)],[0,math.sin(r),math.cos(r)]]); return Ry@Rz@Rx
# Teil: Drehpunkt, Drehung, Ziel des Drehpunkts (Boden bei y=0 der Szene; Rumpfmitte 0)
POSE={0:((.6,-.2,0),R(3,-2.0,5),(.66,.115,.0)),1:((-1.6,-.2,0),R(-11,3.5,-4),(-1.86,.135,-.16)),2:((-1.45,-.12,1.30),R(-38,4,-10),(-1.05,.06,2.25)),3:((-2.35,1.25,0),R(28,16,82),(-3.55,.10,-1.55))}
def place(p,v):
    c,r,t=POSE[p]; return (v-np.array(c))@r.T+np.array(t)
def rot(p,n): return n@POSE[p][1].T
def normals(v,f,n):
    fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); m=np.zeros_like(v); [np.add.at(m,f[:,k],fn) for k in range(3)]; m/=np.maximum(np.linalg.norm(m,axis=1,keepdims=True),1e-12); g=(n*m).sum(1); w=np.clip((g-.5)/.4,0,1)[:,None]; o=n*w+m*(1-w); return o/np.maximum(np.linalg.norm(o,axis=1,keepdims=True),1e-12)
if __name__=='__main__':
    d=np.load('wreck.npz'); V=[];F=[];N=[];k=0
    for p in range(4): v,f,n=d['v%d'%p],d['f%d'%p],d['n%d'%p]; n=normals(v,f,n); V.append(place(p,v)); N.append(rot(p,n)); F.append(f+k); k+=len(v)
    np.savez('wreck_all.npz',v=np.concatenate(V),f=np.concatenate(F),n=np.concatenate(N))
