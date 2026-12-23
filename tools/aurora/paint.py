"""Oberfläche der AURORA: Kacheln, Matten, Fugen, Beschriftung, Wetter, Schaden – je Texel aus der Lage im Raum berechnet"""
import sys, time, math, cv2, os
from sdf import *
from PIL import Image, ImageDraw, ImageFont
FD='/home/claude/fg-repo/assets/fonts/'
def textmask(t,font,w,h,sp=0,fs=None):
    f=ImageFont.truetype(font,fs or int(h*1.02)); wd=sum(f.getlength(c)+sp for c in t)-sp; W=int(wd)+20; i=Image.new('L',(W,int(h*1.7))); d=ImageDraw.Draw(i); x=10
    for c in t: d.text((x,h*.35),c,font=f,fill=255); x+=f.getlength(c)+sp
    b=i.getbbox(); i=i.crop(b); return np.asarray(i.resize((w,int(w*i.height/i.width)),Image.LANCZOS),np.float32)/255
import glob
MIC=[f for f in glob.glob(FD+'*') if 'ichroma' in f and f.endswith(('ttf','otf'))][0]; CHK=[f for f in glob.glob(FD+'*') if 'hakra' in f and 'old' in f and f.endswith('ttf')][0]
A1=textmask('AURORA',MIC,1500,200,14); A2=textmask('AX-07',CHK,700,200,6); A3=textmask('RHINEWORKS ORBITAL',CHK,1200,120,8); A4=textmask('NOTAUSSTIEG  ▸  RESCUE',CHK,900,60,3) if False else textmask('RESCUE',CHK,400,60,3)
LG=cv2.imread('/home/claude/ship/patch.png'); LG=cv2.cvtColor(LG,cv2.COLOR_BGR2RGB).astype(np.float32)/255; LG=cv2.resize(LG,(512,512),interpolation=cv2.INTER_AREA); LG=np.where(LG<=.04045,LG/12.92,((LG+.055)/1.055)**2.4).astype(np.float32)
@njit(cache=True,fastmath=True)
def samp(I,u,v):
    """Bild an u,v (0..1, v nach unten) bilinear"""
    if u<=0 or v<=0 or u>=1 or v>=1: return 0.
    h,w=I.shape; x=u*(w-1);y=v*(h-1); i=int(x);j=int(y);a=x-i;b=y-j; i1=min(i+1,w-1);j1=min(j+1,h-1); return (I[j,i]*(1-a)+I[j,i1]*a)*(1-b)+(I[j1,i]*(1-a)+I[j1,i1]*a)*b
@njit(cache=True,fastmath=True)
def sst(a,b,x):
    t=(x-a)/(b-a); t=min(max(t,0.),1.); return t*t*(3-2*t)
@njit(cache=True,fastmath=True)
def grid2(u,v,su,sv):
    """Kachelraster: (Abstand zur Fuge, Kennzahl)"""
    a=u/su; j=np.floor(v/sv); b=v/sv; i=np.floor(a); fu=abs(a-i-.5); fv=abs(b-j-.5); return min((.5-fu)*su,(.5-fv)*sv),hsh(int(i)+91,int(j)+17,int(su*1e4))
@njit(cache=True,fastmath=True)
def wrdist(x,y,z,part):
    """Abstand zur Bruch-/Lochkante im Wrack"""
    h=holes(x,y,z); c=cutp(x,y,z,part)
    if part==0 and x<.6: c=min(c,-cutp(x,y,z,2))
    if part==1: c=min(c,min(-cutp(x,y,z,2),-cutp(x,y,z,3)))
    return min(h,c)
@njit(cache=True,fastmath=True)
def surf(x,y,z,nx,ny,nz,wr,part,o):
    """o: r,g,b,Rauheit,Metall,Höhe,Ruß-Schwelle,Kachelverlust"""
    az=abs(z); s=1. if z>0 else -1.; h=0.
    n1=fbm(x*3.1,y*3.1,z*3.1,4); n2=fbm(x*14.,y*14.,z*14.,4); n3=vn(x*160.,y*160.,z*160.); strk=fbm(x*1.6+4.,y*26.,z*26.,3)
    isfin=y>.50 and az<.13; w=wing(x,y,az); iswing=(az>.47 and w<.03); ispod=(x<-1.22 and y>.17 and az>.10 and not isfin and pod(x,y,az)<.012)
    dl=lut(WT,0.,1.9,az,0)-x if iswing else 9.; df=lut(FTT,.2,1.7,y,0)-x if isfin else 9.; bay=(x>-1.16 and x<1.0 and y>.20 and not isfin and not ispod)
    # ---------------- Grundstoffe
    chine=-.205+.075*sst(1.05,.55,x)-.10*sst(.5,.1,x); nose=sst(1.95,2.62,x); black=0.
    if ny<-.30+.55*nose*nose: black=1.
    if not iswing and not isfin and y<chine and x>.10 and x<2.0: black=1.
    if not iswing and y<chine-.10 and x<=.10: black=1.
    if y>.55: black=0.
    p=panes(x,y,az) if (x>1.1 and y>.05) else 9.; cock=(p<.030)
    rcc=(dl<.075 and az>.60) or x>2.52; rim=(df<.055)
    u=0.;v=0.
    if abs(ny)>.62: u=x;v=z
    elif abs(nz)>abs(nx)*.9: u=x;v=y
    else: u=y;v=z
    r=g=b=.7; ro=.6; me=0.
    if rcc:                                             # Nasenkappe und Flügelkanten: Kohlefaser
        q=az/.135 if x<2.0 else 5.; f=abs(q-np.floor(q)-.5); gd=(.5-f)*.135 if x<2. else 9.
        if x>2.5: gd=abs(x-2.52)
        c=.105+.05*n2+.03*(hsh(int(np.floor(q)),3,1)-.5); r=c*1.02;g=c;b=c*.98; ro=.42+.15*n2; k=sst(.0028,.0008,gd); h-=.0022*k; r*=1-.8*k;g*=1-.8*k;b*=1-.8*k
        if x<2. : k=sst(.0035,.0012,abs(dl-.073)); h-=.002*k; r*=1-.7*k;g*=1-.7*k;b*=1-.7*k
    elif black>.5 or cock or rim:                       # schwarze Hitzeschutzkacheln
        t=.046; uu,vv=u,v
        if abs(ny)>.62: uu=(x+z*s*.62)*.85; vv=(z*s-x*.62)*.85
        gd,i=grid2(uu,vv,t,t); c=.018+.030*i*i+.010*(n2-.5)
        if i>.965: c=.115
        r=c*1.0;g=c*1.01;b=c*1.06; ro=.50+.22*i; k=sst(.0021,.0005,gd); h-=.0015*k; h+=.0009*(i-.5)*sst(.002,.004,gd); r=r*(1-k)+.045*k;g=g*(1-k)+.043*k;b=b*(1-k)+.040*k
        e=sst(.008,.002,gd)*sst(.45,.75,n2); r+=.05*e;g+=.047*e;b+=.043*e                   # ausgebleichte Kanten
        if cock and p>.004: k=sst(.0024,.0008,abs(p-.024)); h-=.0012*k
    elif bay:                                           # Ladebuchttore: glatte Verbundplatten
        c=.70+.05*n1; r=c;g=c*.997;b=c*.985; ro=.40+.16*n2; bx=(x+1.16)/.432; q=abs(bx-np.floor(bx+.5))*.432; gd=min(q,abs(z)); gd=min(gd,abs(x-1.0)); gd=min(gd,abs(x+1.16)); gd=min(gd,abs(y-.205))
        k=sst(.0042,.0014,gd); h-=.0034*k; r*=1-.82*k;g*=1-.82*k;b*=1-.80*k
        q2=abs(bx-np.floor(bx)-.5)*.432; k=sst(.0016,.0005,min(q2,abs(abs(np.arctan2(y,az))-.95)*.42)); h-=.0010*k; r*=1-.35*k;g*=1-.35*k;b*=1-.35*k
        # Verriegelungen an der Mittelfuge
        q=x/.108; q=abs(q-np.floor(q+.5))*.108; k=sst(.011,.0095,max(q*1.0,abs(z)*.62)); h+=.0022*k; r=r*(1-k)+.33*k;g=g*(1-k)+.33*k;b=b*(1-k)+.34*k
        # Nietreihen
        rv=min(abs(q2-0.),abs(q-9.)); 
        a=np.arctan2(y,az)/.034; a=abs(a-np.floor(a+.5))*.034*.44; q=abs(abs(x-(np.floor(bx+.5)*.432-1.16))-.010); k=sst(.0021,.0011,np.sqrt(a*a+q*q)); h+=.0009*k; r*=1-.22*k;g*=1-.22*k;b*=1-.22*k
    else:                                               # weiße Matten (gesteppt) und weiße Kacheln
        front=(x>1.0 and y>-.2 and not iswing)
        if front:
            gd,i=grid2(u,v,.046,.046); c=.62+.11*i+.05*(n1-.5); ro=.52+.14*i; k=sst(.0021,.0005,gd); h-=.0014*k; h+=.0007*(i-.5)*sst(.002,.004,gd); c*=1-.62*k; r=c;g=c*.995;b=c*.975
        else:
            su,sv=(.20,.125); 
            if isfin: su,sv=(.17,.15)
            gd,i=grid2(u+.02*np.floor(v/sv),v,su,sv); c=.655+.075*(i-.5)*1.2+.05*(n1-.5); ro=.74+.10*i
            qu=u/.0125;qv=v/.0125; st=abs(np.sin(qu*PI_))*abs(np.sin(qv*PI_)); h+=.00085*st**.5; k=sst(.0030,.0009,gd); h-=.0016*k; c*=(1-.50*k)*(.93+.07*st**.4); r=c;g=c*.992;b=c*.965
    # ---------------- Ruder, Klappen, Luken
    ln=9.
    if iswing and az>.56 and az<1.40: ln=min(ln,abs(x+1.80)); 
    if iswing and x<-1.80 and az<1.42: ln=min(ln,min(abs(az-.56),min(abs(az-.98),abs(az-1.40))))
    if isfin:
        rx=x+2.20+.29*(y-.62)
        if y>.62 and y<1.46: ln=min(ln,abs(rx))
        if rx<0: ln=min(ln,min(abs(y-.62),min(abs(y-1.04),abs(y-1.46))))
    if ispod: ln=min(ln,min(abs(x+1.62),abs(x+2.30)))
    if az>.36 and not iswing:
        hx=abs(x-1.235)-.080;hy=abs(y-.035)-.100; q=np.sqrt(max(hx+.03,0.)**2+max(hy+.03,0.)**2)+min(max(hx,hy)+.03,0.)-.03; ln=min(ln,abs(q))      # Einstiegsluke
        if abs(np.sqrt((x-1.235)**2+(y-.055)**2)-.026)<.004: h+=.0015
        if np.sqrt((x-1.235)**2+(y-.055)**2)<.023: r=g=b=.01; ro=.05
        q=max(abs(x-.70)-.035,abs(y-.02)-.022); ln=min(ln,abs(q)); q=max(abs(x+.45)-.05,abs(y-.06)-.03); ln=min(ln,abs(q))
        for k_ in range(6):                                                                   # Entlüftungsöffnungen
            q=max(abs(x-(.82-k_*.34))-.022,abs(y+.045)-.011)
            if q<0: r=g=b=.02; h-=.003; ro=.8
    if ny<-.5 and not iswing:
        q=max(abs(x-1.62)-.17,az-.095); ln=min(ln,min(abs(q),az+9*(q>0)))
    if ny<-.5: q=max(abs(x+.72)-.24,abs(az-.60)-.13); ln=min(ln,abs(q))
    k=sst(.0045,.0016,ln); h-=.0032*k; r*=1-.85*k;g*=1-.85*k;b*=1-.85*k
    # ---------------- Bemalung
    if az>.30 and abs(nz)>.35 and y<.35 and not iswing:
        uu=.5+s*(x-.02)/1.22; vv=.5-(y-.060)/(1.22*A1.shape[0]/A1.shape[1]); m=samp(A1,uu,vv)
        if m>0: m*=(1-black)*(.80+.20*sst(.25,.5,n2)); r=r*(1-m)+.62*m;g=g*(1-m)+.135*m;b=b*(1-m)+.012*m; ro=ro*(1-m)+.45*m
        uu=.5+s*(x-.02)/.62; vv=.5-(y+.062)/(.62*A3.shape[0]/A3.shape[1]); m=samp(A3,uu,vv)*(1-black); r=r*(1-m)+.05*m;g=g*(1-m)+.053*m;b=b*(1-m)+.06*m
        uu=.5+s*(x-1.235)/.10; vv=.5-(y+.030)/(.10*A4.shape[0]/A4.shape[1]); m=samp(A4,uu,vv); r=r*(1-m)+.55*m;g=g*(1-m)+.05*m;b=b*(1-m)+.02*m
    if not iswing and not isfin and black<.5 and not cock and az>.2 and x<2.1:                # orange Zierlinie, darunter schmale dunkle
        yy=.192-.020*sst(1.1,2.1,x)-.0*x; m=sst(.0092,.0078,abs(y-yy-.0)); m*=.92 if x>-2.5 else 0.; r=r*(1-m)+.62*m;g=g*(1-m)+.135*m;b=b*(1-m)+.012*m; m=sst(.0040,.0030,abs(y-yy+.0165)); r=r*(1-m)+.05*m;g=g*(1-m)+.053*m;b=b*(1-m)+.06*m
    if iswing and ny>.5 and az>.55 and az<1.4:
        if z<0:
            uu=.5+(z+1.02)/.44; vv=.5-(x+1.36)/.44; q=np.sqrt((uu-.5)**2+(vv-.5)**2)
            if q<.47:
                i=int(uu*511);j=int(vv*511); r,g,b=LG[j,i,0]*.8,LG[j,i,1]*.8,LG[j,i,2]*.8; ro=.5
        uu=.5+(z-1.00)/.60; vv=.5-(x+1.36)/(.60*A2.shape[0]/A2.shape[1])
        if z>0: m=samp(A2,uu,vv); r=r*(1-m)+.045*m;g=g*(1-m)+.048*m;b=b*(1-m)+.055*m
    if isfin and y>.70 and y<1.02:
        uu=.5+s*(x+1.98)/.40; vv=.5-(y-.86)/(.40*A2.shape[0]/A2.shape[1]); m=samp(A2,uu,vv); r=r*(1-m)+.62*m;g=g*(1-m)+.135*m;b=b*(1-m)+.012*m
    if isfin and y>1.46: r=.62;g=.135;b=.012; ro=.5
    # ---------------- Heck
    if x<-2.49 and nx<-.6 and y<.60 and not isfin:
        c=.045+.03*n2; r=c;g=c*.97;b=c*.92; ro=.7; gd,i=grid2(y,z,.075,.075); k=sst(.003,.001,gd); h-=.0016*k; r*=1-.5*k;g*=1-.5*k;b*=1-.5*k
        for q in ((.175,0.),(-.105,.192)):
            rr=np.sqrt((y-q[0])**2+(az-q[1])**2); an=np.arctan2(y-q[0],az-q[1])/.2618; an=abs(an-np.floor(an+.5))*.2618*rr; k=sst(.0055,.004,np.sqrt(an*an+(rr-.166)**2)); h+=.002*k; r+=.10*k;g+=.10*k;b+=.105*k; me=max(me,k)
    if outer(x,y,z)<-.0075 and wr<.5:                   # Taschen (Fenster, Lagedüsen)
        r=g=b=.012; ro=.6; h=0.
        if x<1.0 or x>1.9 or y<.1: r=.10;g=.09;b=.085; me=.7; ro=.4
    # ---------------- Wetter: Schlieren vom Wiedereintritt, Staub in den Fugen
    q=rcs(x,y,az); d=sst(.10,.0,q)*.5*sst(.3,.6,n2); st=sst(.52,.80,strk)*(.16+.26*sst(1.6,2.5,x)+.18*(x<-1.2)); d=max(d,st)*(1. if black<.5 else .3)
    r=r*(1-d)+.20*d;g=g*(1-d)+.17*d;b=b*(1-d)+.14*d; ro=min(1.,ro+.1*d)
    m=sst(.55,.85,n1)*.10; r=r*(1-m)+.36*m;g=g*(1-m)+.31*m;b=b*(1-m)+.25*m; ro=ro*(1-.0)+.06*(n3-.5)
    # ---------------- Schadensfelder (für das reparierbare Schiff)
    so=fbm(x*1.1,y*3.4,z*3.4,3)*.55+fbm(x*7.,y*18.,z*18.,3)*.45; o[6]=so; pt=fbm(x*2.1+31.,y*5.,z*5.,3); gd,i=grid2(u,v,.046,.046); o[7]=min(1.,max(0.,pt*.8+i*.2))
    if wr>.5:
        di=wrdist(x,y,z,part); fire=max(sst(1.0,.15,ell(x,y,z,-.75,.25,0.,.5,.35,.5)+.5),max(sst(.8,.0,ell(x,y,z,-1.9,.1,-.4,.4,.4,.3)+.3),sst(.7,.0,ell(x,y,z,.2,.4,-.1,.7,.3,.4)+.3)))
        # fehlende Kacheln und Matten: darunter Klebefilz, ausgefranst
        lost=pt*.50+i*.10+(1-min(di/.22,1.))*.33+.06*(n2-.5)-.045
        if i>.988: lost=max(lost,.64)
        if lost>.60 and not cock:
            k=sst(.60,.615,lost); c=.8+.5*n2; r=r*(1-k)+.052*c*k;g=g*(1-k)+.046*c*k;b=b*(1-k)+.041*c*k; ro=ro*(1-k)+.92*k; h=h*(1-k)-.0052*k; me*=1-k
            if i>.55: k2=k*sst(.72,.80,lost); c=.30+.18*n2; r=r*(1-k2)+c*k2;g=g*(1-k2)+c*1.0*k2;b=b*(1-k2)+c*.98*k2; me=max(me,k2*.9); ro=ro*(1-k2)+.42*k2; h-=.0015*k2
        # Kratzer vom Aufschlag, quer zur Flugrichtung ausgefranst
        sc=fbm(x*2.3+11.,y*55.,z*55.,3); k=sst(.66,.76,sc)*sst(.35,.65,n1)*(1. if y<.15 else .35); r=r*(1-k)+.33*k;g=g*(1-k)+.32*k;b=b*(1-k)+.31*k; me=me*(1-k)+.55*k; h-=.0012*k
        # blankes, verbogenes Metall an der Kante, dahinter verbrannt
        k=sst(.016,.004,di+.012*(n2-.5)); r=r*(1-k)+.40*k;g=g*(1-k)+.38*k;b=b*(1-k)+.36*k; me=me*(1-k)+.95*k; ro=ro*(1-k)+.38*k
        so2=so*.66+.42*fire+(1-min(max(di,0.)/.34,1.))*.34+.05*strk-.04*(y<-.1); k=sst(.50,.90,so2); k=min(.95,k); 
        r=r*(1-k)+.017*k;g=g*(1-k)+.0155*k;b=b*(1-k)+.0145*k; ro=ro*(1-k)+.88*k; me*=1-.85*k
        k=sst(.44,.60,so2)*(1-sst(.60,.80,so2))*.55; r=r*(1-k)+.15*k;g=g*(1-k)+.105*k;b=b*(1-k)+.070*k                           # bräunlicher Hitzerand
    o[0]=r;o[1]=g;o[2]=b;o[3]=ro;o[4]=me;o[5]=h
PI_=math.pi
@njit(parallel=True,fastmath=True)
def raster(uv,RES,ID,BC):
    """Dreiecke ins Blatt zeichnen (in Streifen, damit parallel ohne Konflikte)"""
    ns=64
    for st in prange(ns):
        y0=st*RES//ns; y1=(st+1)*RES//ns
        for t in range(len(uv)):
            ax,ay=uv[t,0,0]*RES-.5,(1-uv[t,0,1])*RES-.5; bx,by=uv[t,1,0]*RES-.5,(1-uv[t,1,1])*RES-.5; cx,cy=uv[t,2,0]*RES-.5,(1-uv[t,2,1])*RES-.5
            lo=max(int(np.floor(min(ay,by,cy)))-1,y0); hi=min(int(np.ceil(max(ay,by,cy)))+2,y1)
            if lo>=hi: continue
            x0=max(int(np.floor(min(ax,bx,cx)))-1,0); x1=min(int(np.ceil(max(ax,bx,cx)))+2,RES); D=(bx-ax)*(cy-ay)-(cx-ax)*(by-ay)
            if abs(D)<1e-9: continue
            for j in range(lo,hi):
                for i in range(x0,x1):
                    v=((i-ax)*(cy-ay)-(cx-ax)*(j-ay))/D; w=((bx-ax)*(j-ay)-(i-ax)*(by-ay))/D; u=1-v-w; m=min(u,v,w)
                    if m>=-1e-4: ID[j,i]=t; BC[j,i,0]=u;BC[j,i,1]=v;BC[j,i,2]=w
@njit(parallel=True,fastmath=True)
def fill(ID,BC,V,F,N,T,S,part,wr,C,NM,RM,DM,e):
    R=ID.shape[0]
    for j in prange(R):
        o=np.zeros(8);o1=np.zeros(8);o2=np.zeros(8)
        for i in range(R):
            t=ID[j,i]
            if t<0: continue
            a,b,c=F[t]; u,v,w=BC[j,i]; P=V[a]*u+V[b]*v+V[c]*w; n=N[a]*u+N[b]*v+N[c]*w; n/=np.sqrt((n*n).sum())+1e-12; tg=T[t,0]*u+T[t,1]*v+T[t,2]*w; tg=tg-n*(tg*n).sum(); tg/=np.sqrt((tg*tg).sum())+1e-12; bt=np.cross(n,tg)*S[t,0]
            x,y,z=P; pt=part[a]
            # wahre Flächennormale
            q=.002; gx=outer(x+q,y,z)-outer(x-q,y,z);gy=outer(x,y+q,z)-outer(x,y-q,z);gz=outer(x,y,z+q)-outer(x,y,z-q); l=np.sqrt(gx*gx+gy*gy+gz*gz)+1e-12; m=np.array([gx/l,gy/l,gz/l]); ok=(m*n).sum()
            if ok<.8 or wr>.5: m=n
            surf(x,y,z,m[0],m[1],m[2],wr,pt,o); P1=P+tg*e; P2=P+bt*e; surf(P1[0],P1[1],P1[2],m[0],m[1],m[2],wr,pt,o1); surf(P2[0],P2[1],P2[2],m[0],m[1],m[2],wr,pt,o2)
            dx=(o1[5]-o[5])/e; dy=(o2[5]-o[5])/e; dx=min(max(dx,-1.6),1.6);dy=min(max(dy,-1.6),1.6); mx=(m*tg).sum();my=(m*bt).sum();mz=max((m*n).sum(),.2); nx=mx/mz-dx;ny=my/mz-dy; l=np.sqrt(nx*nx+ny*ny+1)
            NM[j,i,0]=nx/l;NM[j,i,1]=ny/l;NM[j,i,2]=1/l
            for k in range(3): C[j,i,k]=o[k]
            RM[j,i,0]=o[3];RM[j,i,1]=o[4]; DM[j,i,0]=o[6];DM[j,i,1]=o[7]
def dilate(im,mask,n):
    im=im.copy(); m=mask.astype(np.uint8); k=np.ones((3,3),np.uint8)
    for _ in range(n):
        s=cv2.blur(im*m[...,None].astype(np.float32),(3,3)); w=cv2.blur(m.astype(np.float32),(3,3)); g=(m==0)&(w>1e-6); im[g]=(s.reshape(im.shape)[g]/w[g][:,None]); m=cv2.dilate(m,k)
    return im,m
def main(src,name,wr,RES):
    t0=time.time(); d=np.load(src); V,F,N,uv,T,S,part=[d[k] for k in('v','f','n','uv','t','s','part')]; T=T.astype(np.float64); ID=np.full((RES,RES),-1,np.int32); BC=np.zeros((RES,RES,3),np.float32); raster(uv.astype(np.float64),RES,ID,BC); mk=ID>=0; print('Fläche',mk.mean().round(3),round(time.time()-t0,1),flush=True)
    C=np.zeros((RES,RES,3),np.float32); NM=np.zeros_like(C); NM[...,2]=1; RM=np.zeros((RES,RES,2),np.float32); DM=np.zeros((RES,RES,2),np.float32); fill(ID,BC,V.astype(np.float64),F.astype(np.int64),N.astype(np.float64),T,S.astype(np.float64),part.astype(np.int64),float(wr),C,NM,RM,DM,.0011); print('gemalt',round(time.time()-t0,1),flush=True)
    M=12; C,_=dilate(C,mk,M); NM,_=dilate(NM,mk,M); R3=np.dstack([RM,DM]); R3,_=dilate(R3,mk,M); C=np.clip(C,0,1); C=np.where(C<=.0031308,C*12.92,1.055*np.maximum(C,1e-9)**(1/2.4)-.055); u8=lambda a:np.clip(a*255+.5,0,255).astype(np.uint8)
    cv2.imwrite('out/%s_farbe.png'%name,u8(C)[:,:,::-1]); cv2.imwrite('out/%s_normal.png'%name,u8(NM*.5+.5)[:,:,::-1]); np.save('out/%s_rm.npy'%name,u8(R3)); print('fertig',name,round(time.time()-t0,1),flush=True)
if __name__=='__main__':
    os.makedirs('out',exist_ok=True); main(sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]))
