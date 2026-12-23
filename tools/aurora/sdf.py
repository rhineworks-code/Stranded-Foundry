"""AURORA im vorherigen Design (Panoramavisier, geschwungene Winglets) als Distanzfeld; Godot-Achsen: Nase +X, oben +Y, rechts +Z"""
import numpy as np, math
from numba import njit, prange
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d
#        x     halbe Breite  oben   unten   Mitte y
SEC = np.array([
    [-2.60, 0.400, 0.400, 0.300, 0.000], [-2.20, 0.430, 0.425, 0.315, 0.000], [-1.20, 0.450, 0.440, 0.325, 0.000],
    [0.00, 0.455, 0.450, 0.325, 0.000], [0.80, 0.450, 0.462, 0.325, 0.000], [1.20, 0.435, 0.462, 0.318, 0.000],
    [1.55, 0.400, 0.430, 0.300, -0.005], [1.90, 0.340, 0.350, 0.270, -0.020], [2.25, 0.250, 0.238, 0.210, -0.050],
    [2.50, 0.165, 0.143, 0.145, -0.080], [2.68, 0.080, 0.066, 0.070, -0.098], [2.76, 0.004, 0.004, 0.004, -0.105]])
XT = np.linspace(-2.7, 2.8, 2200)
TAB = np.stack([PchipInterpolator(SEC[:, 0], SEC[:, k], extrapolate=False)(np.clip(XT, -2.6, 2.76)) for k in range(1, 5)], 1)
for k in range(4):
    s = gaussian_filter1d(TAB[:, k], 45, mode='nearest')
    w = np.clip((2.45 - XT) / 0.25, 0, 1)       # die Nasenspitze bleibt exakt
    TAB[:, k] = TAB[:, k] * (1 - w) + s * w
# Flügel: z -> Vorderkante x, Hinterkante x, halbe Dicke
ZS = [0.0, 0.35, 0.55, 0.8, 1.05, 1.35, 1.55, 1.72, 1.80]
LE = [1.55, 0.72, 0.05, -0.42, -0.78, -1.18, -1.47, -1.80, -2.02]
TE = [-2.12, -2.12, -2.11, -2.09, -2.07, -2.06, -2.09, -2.17, -2.22]
TH = [0.085, 0.080, 0.070, 0.056, 0.045, 0.034, 0.028, 0.021, 0.015]
ZT = np.linspace(0, 1.9, 800)
WT = np.stack([PchipInterpolator(ZS, a)(np.clip(ZT, 0, 1.8)) for a in (LE, TE, TH)], 1)
# Leitwerk: y -> Vorderkante x, Hinterkante x, halbe Dicke
YS = [0.2, 0.42, 0.6, 0.9, 1.25, 1.5, 1.58]
FL = [-0.55, -1.12, -1.42, -1.72, -2.03, -2.26, -2.42]
FT = [-2.45, -2.45, -2.47, -2.53, -2.61, -2.68, -2.70]
FH = [0.075, 0.066, 0.056, 0.046, 0.036, 0.027, 0.014]
YT = np.linspace(0.2, 1.7, 700)
FTAB = np.stack([PchipInterpolator(YS, a)(np.clip(YT, 0.2, 1.58)) for a in (FL, FT, FH)], 1)


X0,X1=-2.7,2.8; FTT=FTAB.astype(np.float64).copy(); TAB=TAB.astype(np.float64).copy(); WT=WT.astype(np.float64).copy()
@njit(cache=True,fastmath=True)
def lut(tab,x0,x1,x,k):
    n=tab.shape[0]; f=(x-x0)/(x1-x0)*(n-1)
    if f<0: f=0.
    if f>n-1.001: f=n-1.001
    i=int(f); t=f-i; return tab[i,k]*(1-t)+tab[i+1,k]*t
@njit(cache=True,fastmath=True)
def smin(a,b,k):
    h=max(k-abs(a-b),0.)/k; return min(a,b)-h*h*h*k/6.
@njit(cache=True,fastmath=True)
def smax(a,b,k): return -smin(-a,-b,k)
@njit(cache=True,fastmath=True)
def foil(u):
    if u<=0: return 0.
    if u>1: u=1.
    return 10.*(.2969*np.sqrt(u)-.126*u-.3516*u*u+.2843*u**3-.1015*u**4)
@njit(cache=True,fastmath=True)
def blade(h,x,le,te,th):
    c=le-te; u=(le-x)/c
    if u<0: return np.sqrt(h*h+(u*c)**2)
    if u>1: return np.sqrt(max(abs(h)-.005,0.)**2+((u-1)*c)**2)
    t=th*foil(u)+.005*u; sl=th*10*.148/max(np.sqrt(u),.08)/c; return (abs(h)-t)/np.sqrt(1+sl*sl)
import os,felder
_fp=os.path.join(os.path.dirname(os.path.abspath(__file__)),'felder.npz')
if not os.path.exists(_fp): felder.bauen(WT,FTT)
_fd=np.load(_fp); WF=_fd['W'];FF=_fd['F']
@njit(cache=True,fastmath=True)
def tri(A,x,y,z):
    n=A.shape; x=min(max(x,0.),n[0]-1.001);y=min(max(y,0.),n[1]-1.001);z=min(max(z,0.),n[2]-1.001); i=int(x);j=int(y);k=int(z);a=x-i;b=y-j;c=z-k
    a=a;q=0.
    for di in range(2):
        for dj in range(2):
            for dk in range(2): q+=A[i+di,j+dj,k+dk]*(a if di else 1-a)*(b if dj else 1-b)*(c if dk else 1-c)
    return q
@njit(cache=True,fastmath=True)
def st3(a,b,x):
    t=min(max((x-a)/(b-a),0.),1.); return t*t*(3-2*t)
@njit(cache=True,fastmath=True)
def fus(x,y,z):
    w=lut(TAB,X0,X1,x,0); top=lut(TAB,X0,X1,x,1); bot=lut(TAB,X0,X1,x,2); cy=lut(TAB,X0,X1,x,3); yy=y-cy; a=abs(z)/w
    if yy>=0: b=yy/top; n=2.25
    else: b=-yy/bot; n=min(2.25+1.1*min(b,1.),3.)
    r=(a**n+b**n)**(1./n); return max((r-1.)*min(w,.5*(top+bot)),x-2.76)
@njit(cache=True,fastmath=True)
def wing(x,y,z):
    z=abs(z); le=lut(WT,0.,1.9,z,0); te=lut(WT,0.,1.9,z,1); th=lut(WT,0.,1.9,z,2); q=max(z-1.30,0.); hy=np.sqrt(q*q+.0225); lift=-.215+.02*z+1.05*(hy-.15); sl=.02+1.05*q/hy; g=np.sqrt(1+sl*sl)
    d=smax(blade((y-lift)/g,x,le,te,th),z-1.795,.02); w=st3(-1.30,-.85,x)*(1-st3(.72,.98,z))
    if w>0 and x<2.03: d=d*(1-w)+w*tri(WF,(x+1.45)/.0125,(y+.62)/.0125,z/.0125)
    elif w>0: d=.6
    return d
@njit(cache=True,fastmath=True)
def fin(x,y,z):
    d=blade(z,x,lut(FTT,.2,1.7,y,0),lut(FTT,.2,1.7,y,1),lut(FTT,.2,1.7,y,2)); w=st3(-2.0,-1.7,x)*(1-st3(.70,.95,y))
    if w>0 and x<.28: d=d*(1-w)+w*tri(FF,(x+2.15)/.0125,(y-.20)/.0125,abs(z)/.0125)
    elif w>0: d=.6
    return smax(smax(d,y-1.575,.03),.2-y,.05)
@njit(cache=True,fastmath=True)
def pod(x,y,z):
    z=abs(z); t=(x+2.62)/1.35; t=min(max(t,0.),1.); rr=.150*np.sqrt(max(1.-t**2.6,0.))+.002; return max(np.sqrt((y-.330)**2+(z-.265)**2+max(x+1.27,0.)**2)-rr,-(x+2.62))
@njit(cache=True,fastmath=True)
def outer(x,y,z):
    """glatte Außenhaut, genau die vorherige Form"""
    z=abs(z); d=fus(x,y,z); d=smin(d,wing(x,y,z),.30); d=smin(d,fin(x,y,z),.24); d=smin(d,pod(x,y,z),.16)
    if y<.55: d=smax(d,-(x+2.55),.05)
    return d
@njit(cache=True,fastmath=True)
def smax4(a,b,k):
    h=max(k-abs(a-b),0.)/k; return max(a,b)+h*h*k*.25
@njit(cache=True,fastmath=True)
def visor(x,y,z):
    """Umriss der Verglasung (negativ = innen): umlaufendes Visier, läuft seitlich spitz nach hinten"""
    low=(.215+.17*(x-1.35)-y)*.986; back=(.905+1.15*y-x)*.656; return max(smax4(low,back,.07),.9-x)
@njit(cache=True,fastmath=True)
def panes(x,y,z):
    """einzelne Scheiben: Visier minus schlanke Pfosten"""
    z=abs(z); v=visor(x,y,z); post=z-.0065; post=min(post,abs(z-.165-.20*(1.95-x))-.0075)
    if z>=.2: post=min(post,abs(x-.62*y-1.335)*.85-.0075)
    return smax4(v+.016,-post,.016)
RCS=np.array([[2.10,.060],[2.162,.048],[2.224,.036]])
@njit(cache=True,fastmath=True)
def rcs(x,y,z):
    """drei Lagedüsen je Seite an der Nase (negativ = innen)"""
    d=9.
    for k in range(3): d=min(d,max(np.sqrt((x-RCS[k,0])**2+(y-RCS[k,1])**2)-.0165,.10-abs(z)))
    return d
ENG=((.16,0.),(-.10,.19))
@njit(cache=True,fastmath=True)
def cabin(x,y,z):
    """Hohlraum hinter den Scheiben (negativ = innen)"""
    return max(max(fus(x,y,z)+.034,x-2.12),max(.93-x,.02-y))
@njit(cache=True,fastmath=True)
def sdf(x,y,z):
    d=outer(x,y,z); az=abs(z)
    if x>.85 and x<2.2 and y>-.02 and d>-.35:
        p=visor(x,y,az)+.003; c=cabin(x,y,az); f=min(c,max(p,-(d+.06))); d2=smax(d,-f,.0035)
        # Rahmen: Scheiben liegen minimal tiefer als die Haut
        d=d2
    r=rcs(x,y,az)
    if r<.05: d=smax(d,-max(r,-(d+.030)),.005)
    # Triebwerkswand: Mulden für die Glocken
    if x<-2.40 and y<.45:
        for (cy,cz) in ENG: q=np.sqrt((y-cy)**2+(az-cz)**2)-.095; d=smax(d,-max(q,x+2.47),.02)
        q=np.sqrt((y-.335)**2+(az-.265)**2)-.062; d=smax(d,-max(q,x+2.53),.012)
    return d
@njit(parallel=True,fastmath=True)
def grid(xs,ys,zs):
    o=np.empty((xs.size,ys.size,zs.size),np.float32)
    for i in prange(xs.size):
        for j in range(ys.size):
            for k in range(zs.size): o[i,j,k]=sdf(xs[i],ys[j],zs[k])
    return o
@njit(parallel=True,fastmath=True)
def grad(P,e):
    G=np.empty((P.shape[0],4))
    for i in prange(P.shape[0]):
        x,y,z=P[i]; G[i,0]=(sdf(x+e,y,z)-sdf(x-e,y,z))/(2*e); G[i,1]=(sdf(x,y+e,z)-sdf(x,y-e,z))/(2*e); G[i,2]=(sdf(x,y,z+e)-sdf(x,y,z-e))/(2*e); G[i,3]=sdf(x,y,z)
    return G

# ================================================================= Wrack
@njit(cache=True,fastmath=True)
def hsh(i,j,k):
    n=(i*73856093)^(j*19349663)^(k*83492791); n=(n^(n>>13))*1274126177&0x7fffffff; n=(n^(n>>11))&0xffff; return n/65535.
@njit(cache=True,fastmath=True)
def vn(x,y,z):
    i=int(np.floor(x));j=int(np.floor(y));k=int(np.floor(z)); fx=x-i;fy=y-j;fz=z-k; fx=fx*fx*(3-2*fx);fy=fy*fy*(3-2*fy);fz=fz*fz*(3-2*fz)
    a=hsh(i,j,k)*(1-fx)+hsh(i+1,j,k)*fx; b=hsh(i,j+1,k)*(1-fx)+hsh(i+1,j+1,k)*fx; c=hsh(i,j,k+1)*(1-fx)+hsh(i+1,j,k+1)*fx; d=hsh(i,j+1,k+1)*(1-fx)+hsh(i+1,j+1,k+1)*fx
    return (a*(1-fy)+b*fy)*(1-fz)+(c*(1-fy)+d*fy)*fz
@njit(cache=True,fastmath=True)
def fbm(x,y,z,o):
    s=0.;a=.5;t=0.
    for _ in range(o): s+=a*vn(x,y,z); t+=a; a*=.5; x=x*2.03+7.1; y=y*2.03+3.7; z=z*2.03+1.9
    return s/t
@njit(cache=True,fastmath=True)
def ell(x,y,z,cx,cy,cz,rx,ry,rz):
    return (np.sqrt(((x-cx)/rx)**2+((y-cy)/ry)**2+((z-cz)/rz)**2)-1.)*min(rx,ry,rz)
@njit(cache=True,fastmath=True)
def holes(x,y,z):
    """Löcher in der Haut (negativ = weg). z mit Vorzeichen: -z = linke Seite"""
    e=(fbm(x*5.,y*5.,z*5.,3)-.5)*.30+(vn(x*21.,y*21.,z*21.)-.5)*.055+(vn(x*47.,y*47.,z*47.)-.5)*.018
    d=ell(x,y,z,.10,.42,-.16,.86,.26,.34)
    d=min(d,ell(x,y,z,-.45,.12,.47,.25,.19,.16)); d=min(d,ell(x,y,z,-1.75,.10,-.46,.36,.20,.17)); d=min(d,ell(x,y,z,-1.35,.46,.14,.20,.10,.20)); d=min(d,ell(x,y,z,2.42,.02,.20,.20,.14,.14))
    d=min(d,ell(x,y,z,-1.35,-.17,-1.0,.30,.10,.22)); d=min(d,ell(x,y,z,-1.05,-.20,.80,.24,.10,.16)); d=min(d,ell(x,y,z,.95,-.12,-.45,.22,.13,.10))
    return d+e
@njit(cache=True,fastmath=True)
def cutp(x,y,z,which):
    """Bruchflächen: positiv = gehört zum Teil"""
    e=(fbm(x*4.+9.,y*4.,z*4.,3)-.5)*.34+(vn(x*17.,y*17.+5.,z*17.)-.5)*.07
    if which==0: return x+.62+e+.22*y                                   # Vorderteil
    if which==1: return -(x+.70+e+.22*y)                                # Heck
    if which==2: return z-(.93+e*.9+.10*x)                              # rechter Außenflügel
    if which==3: return y-(1.02+e*.8+.35*(x+2.1))                       # Leitwerksspitze
    return 9.
@njit(cache=True,fastmath=True)
def dent(x,y,z):
    """Beulen: Verschiebung entlang der Fläche nach innen"""
    k=fbm(x*2.2+3.,y*2.2,z*2.2+8.,2); w=max(0.,min(1.,(x-1.75)/.5))*.9+max(0.,1.-abs(x+.1)/1.3)*.55+max(0.,min(1.,(-x-1.2)/.8))*.4
    return max(k-.46,0.)*.20*w+(vn(x*7.,y*7.,z*7.)-.5)*.010*w
@njit(cache=True,fastmath=True)
def wsdf(x,y,z,part):
    c=cutp(x,y,z,part)
    if part==0: c=min(c,min(-cutp(x,y,z,2)-.012 if x<.6 else 9.,9.))
    if part==1: c=min(c,min(-cutp(x,y,z,2)-.012,-cutp(x,y,z,3)-.012))
    if part==3: c=min(c,.12-abs(z))
    o=outer(x,y,z)+dent(x,y,z); az=abs(z)
    if o<.09 and x>1.1 and y>.05:
        p=visor(x,y,az)+.003
        if p<.05: o2=smax(o,-max(p,-(o+.5)),.005)
        else: o2=o
    else: o2=o
    if o<.06:
        r=rcs(x,y,az)
        if r<.05: o2=smax(o2,-max(r,-(o+.035)),.006)
    h=holes(x,y,z)
    skin=max(max(o2,-(o+.017)),-h)
    d=max(skin,-c)                                                        # Haut endet am Bruch
    # Gerippe reicht über die Bruchkante hinaus und bleibt in den Löchern stehen
    cr=c+.10+.10*vn(x*2.,y*9.,z*9.); f=fus(x,y,az); fo=max(f,x-2.6)+dent(x,y,z)
    if part<2 and fo<.03 and x<1.95:
        rb=vn(x*1.7+3.,y*2.5,z*2.5)
        # Spanten
        q=x/.185; q=abs(q-np.floor(q+.5))*.185; wob=.010*(vn(y*6.,z*6.,np.floor(x/.185+.5))-.5); ring=max(max(fo+.014,-(fo+.062)),abs(q+wob)-.0075); web=max(max(fo+.052,-(fo+.064)),abs(q+wob)-.018); web2=max(max(fo+.012,-(fo+.022)),abs(q+wob)-.016)
        rr=min(ring,min(web,web2)); rr=max(rr,-(rb-.30)*.3) if h<.02 else rr
        # Längsträger
        an=np.arctan2(y,z); m=an/.30; m=abs(m-np.floor(m+.5))*.30*.42; st=max(max(fo+.012,-(fo+.040)),m-.0055); rr=min(rr,st)
        # Boden, Schotte
        fl=max(max(abs(y+.165)-.008,fo+.02),-(fbm(x*3.,1.,z*3.,2)-.40)*.4); rr=min(rr,fl)
        for bx in (1.02,-1.28): rr=min(rr,max(max(abs(x-bx)-.010,fo+.015),.13-np.sqrt((y-.05)**2+z*z*.6)) )
        if x>1.03: rr=max(rr,y-.03)
        rr=max(rr,-(x+2.50)); rr=max(rr,-cr); d=min(d,rr)
    # Flügelholme
    w=wing(x,y,az)
    if az>.42 and w<.02:
        q=(x+.05*az)/.26; q=abs(q-np.floor(q+.5))*.26; r=az/.21; r=abs(r-np.floor(r+.5))*.21; sp=max(w+.014,min(q,r)-.006); d=min(d,max(sp,-(c+.05+.07*vn(x*8.,2.,z*8.))))
    fi=fin(x,y,az)
    if y>.55 and fi<.02:
        q=(x+.33*y)/.20; q=abs(q-np.floor(q+.5))*.20; r=y/.17; r=abs(r-np.floor(r+.5))*.17; sp=max(fi+.012,min(q,r)-.005); d=min(d,max(sp,-(c+.04+.07*vn(x*8.,y*8.,2.))))
    if x<-2.40 and y<.45:
        for (cy,cz,rq) in ((.16,0.,.095),(-.10,.19,.095)):
            q=np.sqrt((y-cy)**2+(az-cz)**2)-rq; d=smax(d,-max(q,x+2.47),.01)
    return d
@njit(parallel=True,fastmath=True)
def wgrid(xs,ys,zs,part):
    o=np.empty((xs.size,ys.size,zs.size),np.float32)
    for i in prange(xs.size):
        for j in range(ys.size):
            for k in range(zs.size): o[i,j,k]=wsdf(xs[i],ys[j],zs[k],part)
    return o
@njit(parallel=True,fastmath=True)
def wgrad(P,e,part):
    G=np.empty((P.shape[0],4))
    for i in prange(P.shape[0]):
        x,y,z=P[i]; G[i,0]=(wsdf(x+e,y,z,part)-wsdf(x-e,y,z,part))/(2*e); G[i,1]=(wsdf(x,y+e,z,part)-wsdf(x,y-e,z,part))/(2*e); G[i,2]=(wsdf(x,y,z+e,part)-wsdf(x,y,z-e,part))/(2*e); G[i,3]=wsdf(x,y,z,part)
    return G
