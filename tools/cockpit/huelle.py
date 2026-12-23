# ---------------------------------------------------------------- Hülle: gleiche Form wie außen – umlaufendes Visier, das seitlich spitz ausläuft
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import map_coordinates
import cv2
_xw=np.array([-1.6,-.4,.30,.70,.95,1.15,1.30,1.42,1.50,1.56,1.60]); _BW=PchipInterpolator(_xw,[1.10,1.10,1.10,1.09,1.045,.94,.80,.62,.44,.24,.03]); _HT=PchipInterpolator(_xw,[1.79,1.79,1.775,1.62,1.44,1.245,1.09,.98,.905,.855,.812]); _EX=PchipInterpolator(_xw,[3.1,3.1,3.0,2.6,2.45,2.35,2.3,2.25,2.2,2.2,2.2]); YB=.80
_u=cr([(0,.80),(.10,.965),(.42,1.085),(YB,1.10)],24)
def _schnitt(x):
    """halber Querschnitt an der Stelle x: (y,z) mit gleichen Schritten von Boden bis Decke"""
    W,Hh,n=float(_BW(x)),float(_HT(x)),float(_EX(x)); th=np.linspace(0,1,160)**2; th=np.concatenate([th*PI/4,(PI/2-th*PI/4)[::-1][1:]]); o=np.stack([YB+(Hh-YB)*np.sin(th)**(2/n),W*np.cos(th)**(2/n)],1); o[-1]=(Hh,0); u=_u*[1,W/1.10]; p=np.concatenate([u[:-1],o]); l=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]); q=np.linspace(0,l[-1],240); return np.stack([np.interp(q,l,p[:,0]),np.interp(q,l,p[:,1])],1)
_XG=np.linspace(-1.6,1.6,641); _TB=np.array([_schnitt(x) for x in _XG])            # [x][q][y,z]
def _tab(x,q,k): x,q=np.broadcast_arrays(np.asarray(x,float),np.asarray(q,float)); return map_coordinates(_TB[:,:,k],[(x.ravel()+1.6)/3.2*640,np.clip(q.ravel(),0,1)*239],order=1,mode='nearest').reshape(x.shape)
_q=_TB[320]; _l=np.linspace(0,1,240)
def KY(q): return np.interp(q,_l,_q[:,0])
def KZ(q): return np.interp(q,_l,_q[:,1])
def qy(y): return np.interp(y,_q[:,0],_l)
def zwand(x,y): return KZ(qy(y))
def zhaut(x,y):
    """halbe Breite der Hülle an x,y"""
    x,y=np.broadcast_arrays(np.asarray(x,float),np.asarray(y,float)); W,Hh,n=_BW(x),_HT(x),_EX(x); t=np.clip((y-YB)/np.maximum(Hh-YB,1e-4),0,1); return np.where(y>YB,W*(1-t**n)**(1/n),np.interp(y,_u[:,0],_u[:,1])*W/1.10)
def wand(s,ein=0.):
    """Punkt der Seitenwand: x längs, q vom Boden bis zur Decke"""
    def f(x,q): return np.stack(np.broadcast_arrays(np.asarray(x,float),_tab(x,q,0),s*_tab(x,q,1)),-1)
    if not callable(ein) and ein==0: return f
    def g(x,q):
        x,q=np.broadcast_arrays(np.asarray(x,float),np.asarray(q,float)); e=6e-3; a=f(x+e,q)-f(x-e,q); b=f(x,np.minimum(q+e,1))-f(x,np.maximum(q-e,0)); n=nrm(np.cross(a,b)); mid=np.zeros(x.shape+(3,)); mid[...,1]=.9; mid[...,0]=np.minimum(x,.4); p=f(x,q); w=np.sign((n*(mid-p)).sum(-1,keepdims=True)); h=ein(x,q) if callable(ein) else ein; return p+n*w*np.asarray(h)[...,None]
    return g
def innen_n(p):
    """Richtung nach innen an einem Punkt der Hülle"""
    x,y,z=p; s=1. if z>=0 else -1.; e=4e-3
    if y>float(_HT(x))-.05: a=np.array([2*e,float(_HT(x+e)-_HT(x-e)),0]); b=np.array([0,-.02*abs(z)-1e-4,s*.05]); b=np.array([0,0,1.]); n=nrm(np.cross(a,b))
    else: a=np.array([2*e,0,s*float(zhaut(x+e,y)-zhaut(x-e,y))]); b=np.array([0,2*e,s*float(zhaut(x,y+e)-zhaut(x,y-e))]); n=nrm(np.cross(a,b))
    return n if n@(np.array([min(x,.4),.9,0])-p)>0 else -n
def smax_(a,b,k): h=np.maximum(k-np.abs(a-b),0)/k; return np.maximum(a,b)+h*h*k*.25
def visier(x,y): return smax_((.860-.05*(1.5-x)-y),(.115+.50*(y-.775)-x)*.894,.11)
LUKE=runde(.80,1.12,.12,6)+[-.42,.92]
def imvieleck(P):
    P=np.array(P)
    def f(a,b):
        i=np.zeros(np.shape(a),bool); n=len(P)
        for k in range(n): x1,y1=P[k];x2,y2=P[(k+1)%n]; c=((y1>b)!=(y2>b))&(a<(x2-x1)*(b-y1)/(y2-y1+1e-12)+x1); i^=c
        return i
    return f
def eck(P,r,n=5):
    P=np.array(P,float); o=[]; m=len(P)
    for k in range(m):
        a,b,c=P[k-1],P[k],P[(k+1)%m]; u=nrm(a-b);w=nrm(c-b); p0=b+u*r;p1=b+w*r
        for t in np.linspace(0,1,n+1): o.append((1-t)**2*p0+2*t*(1-t)*b+t*t*p1)
    return np.array(o)
def loch(s):
    b=imvieleck(LUKE)
    def f(x,q): y=_tab(x,q,0); r=visier(x,y)<0; return r|b(x,y) if s>0 else r
    return f
PERL=mat((.50,.49,.465),0,.46); CREME=mat((.47,.415,.33),0,.60,1); GOLD=mat((.95,.62,.27),1,.24,4); VIOL=LAMPE((.55,.46,1.0),.55)
xs=np.concatenate([np.arange(-1.55,.10,.034),np.linspace(.10,1.592,64)]); qs=np.linspace(0,1,92)
for s in(1,-1): nz.add(flaeche(wand(s),xs,qs,loch(s),zu=(-.3,.9,0)),PERL)
nz.add(flaeche(lambda x,z:np.stack([x,0*x,z],-1),np.linspace(-1.55,1.1,52),np.linspace(-.81,.81,34),zu=(0,1,0)),mat((.060,.060,.063),0,.7,8))
def rueck(a,b):
    q=np.abs(b); z=np.sign(b)*KZ(q)*a; y=.9+(KY(q)-.9)*a; return np.stack([0*a-1.55,y,z],-1)
nz.add(flaeche(rueck,np.linspace(.02,1,18),np.linspace(-1,1,60),zu=(0,1,0)),PERL)
# Spanten
for x in(-1.42,-.905,.045):
    for s in(1,-1):
        q=np.linspace(.0,1,44); p=wand(s,.018)(np.full(44,x),q); nz.add(sweep(p,runde(.052,.036,.008,2),(1,0,0),deckel=False),HELL)
        for k in range(3,43,2):
            for dx in(-.018,.018):
                pp=wand(s,.036)(np.array([x+dx]),q[k:k+1])[0]; n=nrm(wand(s,.05)(np.array([x+dx]),q[k:k+1])[0]-pp); nz.add(lathe([(.0036,0),(.003,.0016),(0,.0022)],7),DUNKELST,axes(X,np.cross(n,X),n,pp))
# Polster zwischen den Spanten (gestepptes Leder), dazwischen eine helle Gürtellinie mit Goldleiste, die in die Visierspitze läuft
def polster(s,x0,x1,q0,q1,m=None,raster=.105,dicke=.020):
    m=m or CREME; LX=x1-x0; LQ=(q1-q0)*2.95; nx=max(1,round(LX/raster)); ny=max(1,round(LQ/raster)); kx=nx*7;ky=ny*7
    def h(x,q):
        a=np.clip((x-x0)/LX,0,1);b=np.clip((q-q0)/(q1-q0),0,1); p=(np.abs(np.sin(a*nx*PI))*np.abs(np.sin(b*ny*PI)))**.42; r=np.minimum(np.minimum(a,1-a)*LX,np.minimum(b,1-b)*LQ); return .004+(dicke*.35+dicke*.65*p)*np.clip(r/.018,0,1)**.5
    nz.add(flaeche(wand(s,h),np.linspace(x0,x1,kx+1),np.linspace(q0,q1,ky+1),zu=(-.4,.9,0)),m)
GY=.775
for s in(1,-1):
    polster(s,-1.385,-.945,qy(.46),qy(GY-.055)); polster(s,-1.385,-.945,qy(GY+.055),.985)
polster(-1,-.865,.005,qy(.46),qy(GY-.055)); polster(-1,-.865,.005,qy(GY+.055),qy(1.60)); polster(1,-.865,.005,qy(1.56),.80); polster(-1,-.865,.005,qy(1.62),.80)
for s in(1,-1):
    for a,b in(((-1.55,.115),) if s<0 else ((-1.55,-.93),(.062,.115))):
        x=np.linspace(a,b,max(3,int((b-a)/.03))); nz.add(sweep(wand(s,.0045)(x,np.full(len(x),qy(GY))),runde(.018,.009,.0035,2),(0,1,0)),GOLD)
        for d in(-.040,.040): nz.add(sweep(wand(s,.003)(x,np.full(len(x),qy(GY+d))),runde(.0035,.006,.0015,1),(0,1,0)),SCHWARZ)
# ---------------------------------------------------------------- Visier: dunkler Rahmen, Goldleiste, schlanke Pfosten – wie außen
def sweepn(P,quer,Nr,zu=False):
    """Querschnitt längs P, zweite Achse = gegebene Normale"""
    P=np.array(P,float);Nr=nrm(np.array(Nr,float)); Q=np.asarray(quer,float); Q=Q[::-1] if (Q[:,0]*np.roll(Q[:,1],-1)-np.roll(Q[:,0],-1)*Q[:,1]).sum()<0 else Q
    tg=nrm(np.roll(P,-1,0)-np.roll(P,1,0)) if zu else nrm(np.gradient(P,axis=0)); W=nrm(Nr-tg*(Nr*tg).sum(1,keepdims=True)); S=np.cross(W,tg); qn=np.roll(Q,-1,0)-np.roll(Q,1,0); qn=nrm(np.stack([qn[:,1],-qn[:,0]],1)); n=len(P);m=len(Q)
    V=(P[:,None]+S[:,None]*Q[None,:,:1]+W[:,None]*Q[None,:,1:]).reshape(-1,3); N=(S[:,None]*qn[None,:,:1]+W[:,None]*qn[None,:,1:]).reshape(-1,3); F=[]
    for i in range(n if zu else n-1): j=np.arange(m);a=i*m+j;b=i*m+(j+1)%m;i2=(i+1)%n;c=i2*m+j;d=i2*m+(j+1)%m; F+=[np.stack([a,b,d],1),np.stack([a,d,c],1)]
    F=np.concatenate(F); g=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); F=F[:,::-1] if (g*N[F].mean(1)).sum()<0 else F
    L=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]); return V,N,np.stack(np.broadcast_arrays(L[:,None],np.arange(m)[None,:]/m),-1).reshape(-1,2).copy(),F
def umriss(c,n=150):
    """geschlossene Linie visier = c auf der Hülle"""
    from skimage.measure import find_contours
    gx=np.linspace(.0,1.62,1000);gy=np.linspace(.6,1.8,740); XX,YY=np.meshgrid(gx,gy,indexing='ij'); V=np.where(YY<_HT(XX)+.02,visier(XX,YY),np.nan); L=max(find_contours(V,c),key=len); x=np.interp(L[:,0],np.arange(1000),gx);y=np.interp(L[:,1],np.arange(740),gy); k=y<_HT(x)-1e-4; x,y=x[k],y[k]; P=np.stack([x,y,zhaut(x,y)],1)
    for e in(0,-1): P=np.insert(P,0 if e==0 else len(P),[P[e][0],float(_HT(P[e][0])),0],0)
    d=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]); t=np.linspace(0,d[-1],n); Q=np.stack([np.interp(t,d,P[:,q]) for q in range(3)],1); Q[1:-1]=cv2.GaussianBlur(Q,(1,5),1.0)[1:-1]; Q[0,2]=Q[-1,2]=0; return np.concatenate([Q,(Q[1:-1]*[1,1,-1])[::-1]])
VR=mat((.024,.025,.028),0,.40)
U0=umriss(.012); NI=np.array([innen_n(p) for p in U0]); NI=nrm(NI+np.roll(NI,1,0)+np.roll(NI,-1,0)+np.roll(NI,2,0)+np.roll(NI,-2,0))
nz.add(sweepn(U0+NI*.012,runde(.078,.046,.012,3),NI,True),VR)
U1=umriss(.052); NJ=np.array([innen_n(p) for p in U1]); NJ=nrm(NJ+np.roll(NJ,1,0)+np.roll(NJ,-1,0)); nz.add(sweepn(U1+NJ*.010,runde(.016,.030,.006,3),NJ,True),GOLD)
U2=umriss(-.030); NK=np.array([innen_n(p) for p in U2]); nz.add(sweepn(U2+NK*.006,runde(.016,.018,.007,3),nrm(NK+np.roll(NK,1,0)+np.roll(NK,-1,0)),True),GUMMI)
for k in range(1,len(U0),4):
    p=U0[k]+NI[k]*.0345; t=nrm(U0[(k+1)%len(U0)]-U0[k-1]); nz.add(lathe([(.0058,0),(.0058,.0018),(.0042,.0032),(0,.0034)],8),DUNKELST,axes(t,np.cross(NI[k],t),NI[k],p))
def pfosten(P,b=.030,d=.040):
    P=np.array(P); n=np.array([innen_n(p) for p in P]); n=nrm(n+np.roll(n,1,0)*0+0); nz.add(sweepn(P+n*(d/2-.004),runde(b,d,.011,3),n),VR); nz.add(sweepn(P+n*(d-.003),runde(.005,.004,.0015,1),n),GOLD)
x_=np.linspace(.40,1.56,70); pfosten([(a,float(_HT(a)),0.) for a in x_ if visier(a,float(_HT(a)))<.004],.026)
def glatt_(P,n=46,r=5):
    P=np.array(P); d=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]); t=np.linspace(0,d[-1],n); Q=np.stack([np.interp(t,d,P[:,k]) for k in range(3)],1)
    for _ in range(r): Q[1:-1]=(Q[:-2]+2*Q[1:-1]+Q[2:])/4
    return Q
def y_bei(a,z):
    """Höhe der Hülle über x=a, Seite z"""
    W,Hh,n=float(_BW(a)),float(_HT(a)),float(_EX(a)); return YB+(Hh-YB)*max(0.,1-(z/W)**n)**(1/n) if z<W else None
for s in(1,-1):
    P=[]
    for a in np.linspace(.35,1.52,140):
        z=.405+.20*(1.5-a); y=y_bei(a,z)
        if y and visier(a,y)<.004: P.append((a,y,s*z))
    pfosten(glatt_(P),.030); P=[]
    for y in np.linspace(.80,1.62,160):
        a=.66*(y-.80)+.50; z=float(zhaut(a,y)) if y<_HT(a) else 0
        if z>.405+.20*(1.5-a)+.005 and visier(a,y)<.004: P.append((a,y,s*z))
    pfosten(glatt_(P),.030)
# Glas: eigene Fläche, je Scheibe ein Feld im Rissbild
gx=np.linspace(.08,1.592,96);gq=np.linspace(.25,1,96); a_,b_=np.meshgrid(gx,gq,indexing='ij'); GP=[];GU=[];GF=[]; k0=0
for s in(1,-1):
    p=wand(s)(a_,b_).reshape(-1,3); i,j=np.mgrid[0:95,0:95]; A=(i*96+j).ravel(); f=np.concatenate([np.stack([A,A+96,A+97],1),np.stack([A,A+97,A+1],1)]); c=p[f].mean(1); f=f[visier(c[:,0],c[:,1])<.012]; c=p[f].mean(1); vorn=np.abs(c[:,2])<.405+.20*(1.5-c[:,0]); seite=c[:,0]<.66*(c[:,1]-.80)+.50; fe=np.where(vorn,0,np.where(seite,2,1))
    for w in range(3):
        g=f[fe==w]; us,inv=np.unique(g,return_inverse=True); P=p[us]; m=P.mean(0); n=innen_n([m[0],min(m[1],float(_HT(m[0]))-.06),s*float(zhaut(m[0],min(m[1],float(_HT(m[0]))-.06)))]); u=nrm(np.cross([0,1,0],n)); v=np.cross(n,u); zelle=w*2+(s<0); uv=np.stack([(P-m)@u/1.36+.5,.5-(P-m)@v/1.36],1); uv=np.clip(uv,.005,.995); uv=(uv+[zelle%3,zelle//3])/[3,2]; GP.append(P);GU.append(uv);GF.append(inv.reshape(-1,3)+k0);k0+=len(P); print('Scheibe',s,w,len(g),'Ausdehnung',np.ptp((P-m)@u).round(2),np.ptp((P-m)@v).round(2))
np.savez('glas.npz',P=np.concatenate(GP),U=np.concatenate(GU),F=np.concatenate(GF))
