"""AURORA v2: Außenform als Distanzfeld (Godot-Achsen: Nase +X, oben +Y, rechts +Z)"""
import numpy as np, math
from numba import njit, prange
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d
#        x     Breite  oben   unten   Mitte   Exp. oben  Exp. unten
SEC=np.array([
 [-2.60,.405,.395,.300,.000,2.35,4.6],[-2.20,.440,.425,.318,.000,2.30,5.2],[-1.30,.455,.440,.328,.000,2.25,5.6],[-0.40,.458,.446,.330,.000,2.25,5.6],
 [.60,.455,.452,.330,.000,2.25,5.2],[1.05,.444,.462,.327,.000,2.30,4.6],[1.40,.418,.452,.317,.000,2.40,4.0],[1.70,.375,.402,.297,-.008,2.45,3.4],
 [2.00,.316,.330,.262,-.026,2.40,2.9],[2.25,.254,.230,.216,-.048,2.30,2.5],[2.45,.188,.160,.165,-.070,2.20,2.3],[2.60,.124,.104,.110,-.086,2.10,2.1],[2.70,.066,.056,.060,-.096,2.0,2.0],[2.745,.022,.020,.022,-.100,2.0,2.0],[2.755,.003,.003,.003,-.100,2,2]])
X0,X1=-2.7,2.8; XT=np.linspace(X0,X1,2400)
TAB=np.stack([PchipInterpolator(SEC[:,0],SEC[:,k])(np.clip(XT,-2.6,2.755)) for k in range(1,7)],1)
for k in range(6):
    s=gaussian_filter1d(TAB[:,k],40,mode='nearest'); w=np.clip((2.42-XT)/.22,0,1); TAB[:,k]=TAB[:,k]*(1-w)+s*w
NOSE=np.array([[1.0,.18],[1.40,.235],[1.60,.262],[1.80,.262],[2.00,.248],[2.25,.206],[2.45,.151],[2.60,.101],[2.70,.055],[2.745,.020],[2.755,.003]])
NT=PchipInterpolator(NOSE[:,0],NOSE[:,1])(np.clip(XT,1.0,2.755)).reshape(-1,1).copy()
ZS=[0.,.30,.46,.58,.72,.90,1.12,1.32,1.48,1.62,1.74,1.80]
LE=[1.72,1.10,.50,.10,-.22,-.52,-.84,-1.12,-1.36,-1.60,-1.86,-2.02]
TE=[-2.10,-2.10,-2.10,-2.10,-2.09,-2.08,-2.065,-2.06,-2.07,-2.11,-2.17,-2.21]
TH=[.090,.088,.082,.076,.068,.058,.047,.038,.031,.026,.021,.016]
ZT=np.linspace(0,1.9,900); WT=np.stack([PchipInterpolator(ZS,a)(np.clip(ZT,0,1.8)) for a in(LE,TE,TH)],1)
YS=[.2,.40,.56,.80,1.10,1.40,1.56]; FL=[-.80,-1.18,-1.40,-1.62,-1.88,-2.14,-2.30]; FT=[-2.42,-2.42,-2.44,-2.50,-2.58,-2.66,-2.70]; FH=[.080,.074,.066,.056,.046,.036,.028]
YT=np.linspace(.2,1.7,700); FTT=np.stack([PchipInterpolator(YS,a)(np.clip(YT,.2,1.56)) for a in(FL,FT,FH)],1)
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
    if u>1: return np.sqrt(max(abs(h)-.006,0.)**2+((u-1)*c)**2)
    t=th*foil(u)+.006*u; sl=th*10*.148/max(np.sqrt(u),.08)/c; return (abs(h)-t)/np.sqrt(1+sl*sl)
@njit(cache=True,fastmath=True)
def fus(x,y,z):
    w=lut(TAB,X0,X1,x,0); top=lut(TAB,X0,X1,x,1); bot=lut(TAB,X0,X1,x,2); cy=lut(TAB,X0,X1,x,3); yy=y-cy; a=z/w
    if yy>=0: b=yy/top; n=lut(TAB,X0,X1,x,4)
    else: b=-yy/bot; n=lut(TAB,X0,X1,x,5)
    n0=lut(TAB,X0,X1,x,4); f=min(b*3.,1.); 
    if yy<0: n=n0+(n-n0)*f
    r=(a**n+b**n)**(1./n); return (r-1.)*min(w,.5*(top+bot))
@njit(cache=True,fastmath=True)
def nosec(x,y,z):
    """flacher Bug unter den Scheiben"""
    w=lut(TAB,X0,X1,x,0); top=lut(NT,X0,X1,x,0); bot=lut(TAB,X0,X1,x,2); cy=lut(TAB,X0,X1,x,3); yy=y-cy; a=z/w
    if yy>=0: b=yy/top; n=2.55
    else: b=-yy/bot; n=2.55+(lut(TAB,X0,X1,x,5)-2.55)*min(b*3.,1.)
    r=(a**n+b**n)**(1./n); return max((r-1.)*min(w,.5*(top+bot)),x-2.755)
@njit(cache=True,fastmath=True)
def wing(x,y,z):
    le=lut(WT,0.,1.9,z,0); te=lut(WT,0.,1.9,z,1); th=lut(WT,0.,1.9,z,2); q=max(z-1.40,0.); hy=np.sqrt(q*q+.010); lift=-.243+.035*z+1.15*(hy-.10); sl=.035+1.15*q/hy; g=np.sqrt(1+sl*sl)
    h=(y-lift)/g
    if h<0: h=h*1.18      # Unterseite flacher
    d=blade(h,x,le,te,th); return smax(d,z-1.795,.02)
@njit(cache=True,fastmath=True)
def fin(x,y,z):
    d=blade(z,x,lut(FTT,.2,1.7,y,0),lut(FTT,.2,1.7,y,1),lut(FTT,.2,1.7,y,2)); return smax(smax(d,y-1.555,.02),.2-y,.05)
@njit(cache=True,fastmath=True)
def pod(x,y,z):
    t=(x+2.62)/1.42; t=min(max(t,0.),1.); rr=.168*(max(1.-t**3.0,0.))**.55+.002; dy=(y-.330); dz=(z-.262)*.96; d=np.sqrt(dy*dy+dz*dz+max(x+1.20,0.)**2)-rr; return max(d,-(x+2.62))
# Cockpitscheiben: ebene Flächen. je Zeile: Normale (z>0), Abstand, Ursprung, u-Achse, v-Achse, Trapez (u-,u+ unten; u-,u+ oben; v-,v+)
PL=np.zeros((5,16))
def _surf(px,pz,n):
    """Rumpfpunkt senkrecht über (px,pz)"""
    lo,hi=0.0,.6
    for _ in range(60):
        m=(lo+hi)/2
        if fus(px,m,pz)<0: lo=m
        else: hi=m
    return lo
def _mk(i,c,n,dep,quad):
    n=np.array(n,float); n/=np.linalg.norm(n); c=np.array(c,float); d=n@c-dep; u=np.cross([0,1,0],n); u/=np.linalg.norm(u); v=np.cross(n,u); PL[i,:3]=n; PL[i,3]=d; o=c-n*dep; PL[i,4:7]=o; PL[i,7:10]=u; PL[i,10:16]=quad
#   (Kanten: Halbbreiten unten/oben innen und außen)
def _c(px,pz): return (px,_surf(px,pz,None),pz)
_mk(0,_c(1.655,.082),(.74,.665,.10),.020,(-.066,.072,-.060,.064,-.062,.066))
_mk(1,_c(1.560,.232),(.56,.60,.57),.018,(-.076,.080,-.062,.066,-.062,.064))
_mk(2,_c(1.345,.328),(.10,.565,.82),.014,(-.082,.090,-.072,.062,-.056,.058))
@njit(cache=True,fastmath=True)
def pane(i,x,y,z):
    """Umriss der Scheibe i in ihrer Ebene (negativ = innen)"""
    dx=x-PL[i,4]; dy=y-PL[i,5]; dz=z-PL[i,6]; ux,uy,uz=PL[i,7],PL[i,8],PL[i,9]; nx,ny,nz=PL[i,0],PL[i,1],PL[i,2]; vx=ny*uz-nz*uy; vy=nz*ux-nx*uz; vz=nx*uy-ny*ux
    u=dx*ux+dy*uy+dz*uz; v=dx*vx+dy*vy+dz*vz; a0,a1,b0,b1,v0,v1=PL[i,10],PL[i,11],PL[i,12],PL[i,13],PL[i,14],PL[i,15]; t=(v-v0)/(v1-v0); l=a0+(b0-a0)*t; r=a1+(b1-a1)*t
    k=.016; return smax(smax(l-u,u-r,k),smax(v0-v,v-v1,k),k)
@njit(cache=True,fastmath=True)
def panes(x,y,z):
    d=9.
    for i in range(3):
        n=x*PL[i,0]+y*PL[i,1]+z*PL[i,2]-PL[i,3]
        if abs(n)<.09: d=min(d,pane(i,x,y,z))
    return d
@njit(cache=True,fastmath=True)
def outer(x,y,z):
    """glatte Außenhaut ohne Taschen"""
    z=abs(z); d=fus(x,y,z); d=max(d,x-2.755)
    if x>1.0:
        nb=nosec(x,y,z)
        if y>0:
            for i in range(3): d=smax(d,x*PL[i,0]+y*PL[i,1]+z*PL[i,2]-PL[i,3],.014)
            t=min(y/.12,1.)*min((x-1.0)/.35,1.); k=.045*t*t*(3-2*t); d=smin(d,nb,k) if k>.002 else min(d,nb)
        else: d=min(d,nb)
    d=smin(d,wing(x,y,z),.085); d=smin(d,fin(x,y,z),.13); d=smin(d,pod(x,y,z),.075)
    if y<.56: d=smax(d,-(x+2.55),.03)
    return d
@njit(cache=True,fastmath=True)
def rcs(x,y,z):
    """Lagedüsen: Vertiefungen an Nase und Gondeln (negativ = innen)"""
    d=9.
    for k in range(3):       # Nase oben
        cx=2.10+k*.085; cz=.0+.055*(k%2)*0+.0; 
        d=min(d,max(np.sqrt((x-cx)**2+(z-.050)**2)-.020,.05-y))
    for k in range(2):       # Nase seitlich
        for m in range(2): d=min(d,max(np.sqrt((x-(2.03+k*.075))**2+(y-(-.02+m*.062))**2)-.0185,.12-z))
    for k in range(3):       # Gondel seitlich
        for m in range(2): d=min(d,max(np.sqrt((x-(-2.50+k*.075))**2+(y-(.29+m*.068))**2)-.0185,.36-z))
    for k in range(2): d=min(d,max(np.sqrt((x-(-2.47+k*.09))**2+(z-.30)**2)-.0195,.44-y))
    return d
@njit(cache=True,fastmath=True)
def sdf(x,y,z):
    d=outer(x,y,z); az=abs(z)
    if x>1.1 and y>.05:
        p=panes(x,y,az)
        if p<.05: d=smax(d,-max(p,-(d+.055)),.007)      # Fenstertasche
    r=rcs(x,y,az)
    if r<.05: d=smax(d,-max(r,-(d+.035)),.006)
    # Triebwerkswand: drei Mulden für die Glocken
    if x<-2.40 and y<.45:
        for (cy,cz,rr) in ((.175,0.,.150),(-.105,.192,.150)):
            q=np.sqrt((y-cy)**2+(az-cz)**2)-rr; d=smax(d,-max(q,x+2.44),.02)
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
    d=min(d,ell(x,y,z,-.05,.10,.47,.44,.21,.16)); d=min(d,ell(x,y,z,-1.75,.10,-.46,.36,.20,.17)); d=min(d,ell(x,y,z,-1.35,.46,.14,.20,.10,.20)); d=min(d,ell(x,y,z,2.42,.02,.20,.20,.14,.14))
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
        p=panes(x,y,az)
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
        for (cy,cz,rq) in ((.175,0.,.150),(-.105,.192,.150)):
            q=np.sqrt((y-cy)**2+(az-cz)**2)-rq; d=smax(d,-max(q,x+2.44),.01)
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
