"""Notausstieg des Wracks: Rahmen mit kurzem Schacht (im Raum des Wracks) und die abgesprengte Luke (um ihre Mitte).
Das Loch selbst schneidet der Shader (Uniform tuer: Wrackraum -> Lukenraum)."""
import warnings; warnings.filterwarnings('ignore')
from assemble import *
from asm import POSE
CX,CY,HX,HY,RR=1.24,0.,.075,.10,.035
def qd(x,y):
    hx=abs(x)-HX;hy=abs(y)-HY; return math.sqrt(max(hx+RR,0)**2+max(hy+RR,0)**2)+min(max(hx,hy)+RR,0)-RR
def rand(o,n=16):
    """Umriss im Abstand o (gegen den Uhrzeigersinn, von außen gesehen)"""
    p=[]; r=RR+o
    for k,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for i in range(n+1): a=(k+i/n)*math.pi/2; p.append((sx*(HX-RR)+max(r,.002)*math.cos(a),sy*(HY-RR)+max(r,.002)*math.sin(a)))
    return np.array(p)
def oben(x,y):
    a,b=.1,.7
    for _ in range(40):
        m=(a+b)/2
        if outer(CX+x,CY+y,m)<0: a=m
        else: b=m
    return a
ZC=oben(0,0)
class Teil:
    def __init__(s): s.v=[];s.f=[];s.n=[];s.c=[];s.k=0
    def add(s,v,f,n,c): s.v.append(np.asarray(v,float));s.f.append(np.asarray(f,int)+s.k);s.n.append(np.asarray(n,float));s.c.append(np.tile(np.asarray(c,float),(len(v),1)) if np.ndim(c)==1 else np.asarray(c,float)); s.k+=len(v)
    def band(s,A,B,c,cb=None):
        """Streifen zwischen zwei geschlossenen Linien; Seite: Umlauf A x (B-A)"""
        m=len(A); t=np.roll(A,-1,0)-np.roll(A,1,0); n=np.cross(t,B-A); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-12; v=np.concatenate([A,B]); f=[]
        for i in range(m): j=(i+1)%m; f+=[[i,j,m+j],[i,m+j,m+i]]
        col=np.concatenate([np.tile(c,(m,1)),np.tile(cb if cb is not None else c,(m,1))]); s.add(v,f,np.concatenate([n,n]),col)
    def deckel(s,A,c,nach):
        m=len(A); z=A.mean(0); s.add(np.concatenate([A,z[None]]),[[i,(i+1)%m,m] if nach>0 else [(i+1)%m,i,m] for i in range(m)],np.tile([0,0,nach],(m+1,1)),c)
    def kiste(s,c,g,col,r=.0):
        c=np.array(c,float);g=np.array(g,float)/2
        for ax in range(3):
            for sg in(1,-1):
                n=np.zeros(3);n[ax]=sg;u=np.zeros(3);u[(ax+1)%3]=1;w=np.cross(n,u); q=[c+n*g+(-u-w)*g,c+n*g+(u-w)*g,c+n*g+(u+w)*g,c+n*g+(-u+w)*g]; s.add(q,[[0,1,2],[0,2,3]],[n]*4,col)
    def rohr(s,P,r,col,m=10):
        P=np.asarray(P,float); R=[]
        for i,p in enumerate(P):
            t=P[min(i+1,len(P)-1)]-P[max(i-1,0)]; t/=np.linalg.norm(t); a=np.cross(t,[0,0,1.] if abs(t[2])<.9 else [0,1.,0]); a/=np.linalg.norm(a); b=np.cross(t,a); R.append([(math.cos(w),math.sin(w),a,b) for w in np.linspace(0,2*math.pi,m,endpoint=False)])
        v=[];n=[];f=[]
        for p,q in zip(P,R):
            for (c_,s_,a,b) in q: d=a*c_+b*s_; v.append(p+d*r); n.append(d)
        for i in range(len(P)-1):
            for k in range(m): j=(k+1)%m; f+=[[i*m+k,i*m+j,(i+1)*m+j],[i*m+k,(i+1)*m+j,(i+1)*m+k]]
        s.add(v,f,n,col)
    def fertig(s): return np.concatenate(s.v),np.concatenate(s.f),np.concatenate(s.n),np.concatenate(s.c)
WS=np.array((.58,.57,.54,.0,.55)); GR=np.array((.34,.34,.34,.6,.45)); DK=np.array((.045,.045,.048,.1,.7)); RO=np.array((.55,.035,.015,.0,.45)); GE=np.array((.62,.36,.03,.0,.5)); GU=np.array((.02,.02,.021,.0,.85))
def linie(o,z): p=rand(o); return np.array([[x,y,(oben(x,y) if z is None else oben(x,y)+z)] for x,y in p])
reset()
# ---------------- Rahmen und Schacht (Rumpfraum, danach in die Lage des Bugteils)
T=Teil(); Z=lambda o,z:linie(o,z)+np.array([CX,CY,0]); L=[(.017,-.002,WS),(.0155,.0035,WS),(.004,.0045,WS),(.0015,.003,GU),(.0010,-.010,GU),(-.0035,-.012,GR),(-.0035,-.030,GR),(.004,-.034,WS*.9),(.004,-.170,WS*np.array((.34,.34,.35,1,1)))]
for a,b in zip(L,L[1:]): T.band(Z(a[0],a[1]),Z(b[0],b[1]),b[2])
E=Z(.004,-.170); T.deckel(E,DK*np.array((.7,.7,.7,1,1)),1)
for y in(-.055,.0,.055): T.rohr([(CX-HX-.003,y,ZC-.080),(CX-HX+.02,y,ZC-.066),(CX+HX-.02,y,ZC-.066),(CX+HX+.003,y,ZC-.080)],.0052,GE)          # Griffstangen
for s in(-1,1):
    for y in(-.06,.06): T.kiste((CX+s*(HX-.004),y,ZC-.026),(.014,.020,.012),GR)                    # Riegelhalter, gesprengt
    for k in range(6): pass
v,f,n,c=T.fertig(); fl=np.zeros(len(f),bool)
RA=mesh('Rahmen',place(0,v),f,rot(0,n),'Innen',None,c)
# ---------------- Luke: Außenhaut mit der Bemalung des Wracks
d=np.load('wreck_uv.npz'); V=d['v'];F=d['f']; m=(d['part'][F]==0).all(1)&(V[F][:,:,2]>.25).all(1); q=np.array([qd(p[0]-CX,p[1]-CY) if abs(p[0]-CX)<.2 and abs(p[1]-CY)<.2 else 9. for p in V]); m&=(q[F].min(1)<.012)&(q[F].max(1)<.09); idx=np.where(m)[0]; us,inv=np.unique(F[idx],return_inverse=True); v=V[us]-np.array([CX,CY,ZC]); print('Lukenhaut',len(idx),v.min(0),v.max(0))
LU=mesh('Luke',v,inv.reshape(-1,3),d['n'][us],'Haut',d['uv'][idx])
T=Teil(); Z=lambda o,z:linie(o,z)-np.array([0,0,ZC]); L=[(-.0002,-.0004,WS),(-.0012,-.010,GU),(-.006,-.012,GR),(-.006,-.022,GR),(-.012,-.0235,WS)]
for a,b in zip(L,L[1:]): T.band(Z(a[0],a[1]),Z(b[0],b[1]),b[2])
E=Z(-.012,-.0235); v_=np.concatenate([E,E.mean(0)[None]]); T.add(v_,[[(i+1)%len(E),i,len(E)] for i in range(len(E))],np.tile([0,0,-1.],(len(v_),1)),WS)
zi=-.0265
for y in(-.052,.052): T.kiste((0,y,zi-.002),(.112,.012,.010),GR)
for x in(-.046,.046): T.kiste((x,0,zi-.002),(.010,.150,.009),GR)
T.kiste((0,0,zi-.004),(.040,.040,.014),DK); T.rohr([(0,0,zi-.008),(0,0,zi-.020)],.013,RO,16); T.rohr([(0,0,zi-.016),(.016,.018,zi-.022),(.030,.036,zi-.022)],.0048,RO); T.rohr([(.026,.031,zi-.022),(.040,.048,zi-.022)],.0068,GU)
for a,b in(((.018,0),(.058,0)),((-.018,0),(-.058,0)),((0,.018),(0,.082)),((0,-.018),(0,-.082))): T.rohr([(a[0],a[1],zi-.006),(b[0],b[1],zi-.006)],.0035,GR); T.kiste((b[0],b[1],zi-.004),(.014,.014,.014),GE)
v,f,n,c=T.fertig(); LI=mesh('Luke_i',v,f,n,'Innen',None,c)
export('aurora_luke.glb',[RA,LU,LI])
R_,t_=POSE[0][1],np.array(POSE[0][2]); c0=np.array(POSE[0][0])
print('Mitte im Wrack',place(0,np.array([[CX,CY,ZC]]))[0].round(4)); M_=R_.T; o=c0-R_.T@t_-np.array([CX,CY,ZC]); print('tuer = Spalten',[tuple(M_[:,k].round(6)) for k in range(3)],'o',tuple(o.round(6)))
