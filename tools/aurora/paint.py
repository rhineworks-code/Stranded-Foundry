"""Oberfläche der AURORA: Kacheln, Matten, Fugen, Beschriftung, Wetter, Schaden – je Texel aus der Lage im Raum berechnet"""
import sys, time, math, cv2, os
from sdf import *
from PIL import Image, ImageDraw, ImageFont
import schrift
ZUG=schrift.zug().astype(np.float32); TX=schrift.nur_text('AURORA').astype(np.float32); RT=schrift.nur_text('RETTUNG',4,60).astype(np.float32); LG=schrift.emblem().astype(np.float32); LG[...,:3]=np.where(LG[...,:3]<=.04045,LG[...,:3]/12.92,((LG[...,:3]+.055)/1.055)**2.4)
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
    az=abs(z); s=1. if z>0 else -1.; h=0.; me=0.
    n1=fbm(x*3.1,y*3.1,z*3.1,4); n2=fbm(x*14.,y*14.,z*14.,4); n3=vn(x*160.,y*160.,z*160.); strk=fbm(x*1.6+4.,y*26.,z*26.,3)
    # Kantenabstände wie in der bisherigen Bemalung
    nr=min(max((az-.46)/.08,0.),1.); dl=lut(WT,0.,1.9,az,0)-x; dl=min(max(dl,0.),.25)*nr+(1-nr)*.25 if y<.62 else .25
    df=min(max(lut(FTT,.2,1.7,y,0)-x,0.),.25) if (y>.5 and az<.12) else .25
    isfin=y>.56 and az<.13; iswing=(az>.47 and y<.35 and wing(x,y,az)<.03) or az>.62; ispod=(x<-1.22 and y>.17 and az>.10 and not isfin and pod(x,y,az)<.02)
    v=visor(x,y,z) if x>.8 else 9.
    # ---------------- schwarzer Hitzeschutz: Bauch, Bugunterseite, Vorderkanten, Triebwerkswand
    nose=sst(1.7,2.7,x); thr=-.30+(.62+.30)*nose*nose; black=0.
    if ny<thr: black=1.
    chine=-.222+.072*sst(.98,.55,x)-.10*sst(.50,.16,x)
    if y<chine and x>.15 and x<1.75 and az<.62: black=1.
    if y>.58: black=0.
    rcc=dl<.042 or df<.034
    if x<-2.4 and nx<-.76 and y<.56 and az<.47: black=1.
    u=0.;w=0.
    if abs(ny)>.62: u=x;w=z
    elif abs(nz)>abs(nx)*.9: u=x;w=y
    else: u=y;w=z
    gold=0.; hinge=.262; bay=(x>-1.18 and x<.98 and y>hinge and not isfin and not ispod)
    if rcc:                                             # Kohlefaser an Flügel- und Leitwerkskanten, in Segmenten
        q=(az if dl<.042 else y)/.150; f=abs(q-np.floor(q)-.5); gd=(.5-f)*.150; c=.040+.022*n2+.012*(hsh(int(np.floor(q)),3,1)-.5); we=np.sin((u+w)*520.)*np.sin((u-w)*520.); c*=1+.10*we; r=c*1.02;g=c;b=c*1.02; ro=.30+.12*n2; k=sst(.0026,.0008,gd); h-=.0020*k; r*=1-.7*k;g*=1-.7*k;b*=1-.7*k
        k=sst(.0030,.0010,min(abs(dl-.041),abs(df-.033))); h-=.0018*k; r*=1-.7*k;g*=1-.7*k;b*=1-.7*k
    elif black>.5:                                      # schwarze Hitzeschutzkacheln
        t=.0600; uu,vv=u,w
        gd,i=grid2(uu,vv,t,t); c=.019+.022*i*i+.007*(n2-.5)
        if i>.975: c=.085
        r=c*1.0;g=c*1.01;b=c*1.08; ro=.44+.20*i; k=sst(.0023,.0006,gd); h-=.0016*k; h+=.0008*(i-.5)*sst(.002,.004,gd); r=r*(1-k)+.034*k;g=g*(1-k)+.034*k;b=b*(1-k)+.034*k
        e=sst(.007,.002,gd)*sst(.50,.78,n2); r+=.040*e;g+=.039*e;b+=.038*e
    else:                                               # weiße Haut: große Paneele, darin feine Kacheln
        su,sv=(.27,.135)
        if isfin: su,sv=(.24,.17)
        if iswing: su,sv=(.21,.21)
        uo=u+.5*su*(np.floor(w/sv)%2.) if not bay else u
        gd,i=grid2(uo,w,su,sv); g2,i2=grid2(u,w,.045,.045); c=.735+.030*(i-.5)+.014*(i2-.5)+.035*(n1-.5); ro=.36+.07*i+.05*i2+.10*(n2-.5)
        if not bay:
            k=sst(.0021,.0006,gd); h-=.0016*k; c*=1-.42*k; k=sst(.0011,.0003,g2); h-=.0005*k; c*=1-.085*k; h+=.00022*(i2-.5)*sst(.001,.003,g2)
            q=abs(gd-.0085); kn=sst(.0017,.0009,np.sqrt(q*q+((g2*0+abs((uo+w)/.027-np.floor((uo+w)/.027+.5)))*.027)**2)); c*=1-.10*kn
        r=c;g=c*.998;b=c*.985
        if bay: ro=.30+.12*n2
    # ---------------- Fugen: Ladebuchttore, Scharniere, Ruder, Luke, Rumpfstöße
    ln=9.; side=abs(nz)>.6
    if not rcc:
        if x>-1.18 and x<.98 and az<.47 and y>.02 and not isfin and not ispod:
            if y>.3: ln=min(ln,abs(z)*1.0)
            ln=min(ln,abs(y-hinge)*1.15)
            bx=(x+1.18)/.54; rb=abs(bx-np.floor(bx+.5))*.54
            if y>hinge: ln=min(ln,rb)
        if az<.62 and y>-.18 and y<.6 and black<.5 and v>.03: ln=min(ln,abs(x-1.045)*1.5)
        if az>.56 and az<1.36 and y<0. : ln=min(ln,abs(x+1.88)*.9)
        if x<-1.88 and az>.50 and y<.05: ln=min(ln,min(abs(az-.56),min(abs(az-.95),abs(az-1.36))))
        if az<.09 and y>.62:
            rx=x+2.21+.24*(y-.62)
            if y<1.46: ln=min(ln,abs(rx))
            if rx<0: ln=min(ln,min(abs(y-.64),min(abs(y-1.05),abs(y-1.46))))
        if side and az<.50:
            hx=abs(x-1.24)-.075;hy=abs(y)-.10; q=np.sqrt(max(hx+.035,0.)**2+max(hy+.035,0.)**2)+min(max(hx,hy)+.035,0.)-.035; ln=min(ln,abs(q))
            if q<0:                                                                               # Griffmulde und Schild auf der Luke
                m=max(abs(x-1.205)-.012,abs(y+.005)-.020)
                if m<0: r=g=b=.05; h-=.0035; ro=.5
                m=samp(RT,.5+s*(x-1.24)/.075,.5-(y-.062)/(.075*RT.shape[0]/RT.shape[1])); r=r*(1-m)+.55*m;g=g*(1-m)+.03*m;b=b*(1-m)+.015*m
        if ny<-.5 and not iswing:
            q=max(abs(x-1.70)-.17,az-.095); ln=min(ln,min(abs(q),az+9*(q>0)))
        if ny<-.5: q=max(abs(x+.70)-.24,abs(az-.62)-.13); ln=min(ln,abs(q))
        k=sst(.0046,.0016,ln); h-=.0034*k; r*=1-.80*k;g*=1-.80*k;b*=1-.80*k
        if bay:                                                                                   # Nietreihen neben den Querfugen, Verschlüsse in der Mitte
            bx=(x+1.18)/.54; rb=abs(bx-np.floor(bx+.5))*.54; a=np.arctan2(y,az)/.036; a=abs(a-np.floor(a+.5))*.036*.44; q=abs(rb-.012); k=sst(.0019,.0010,np.sqrt(a*a+q*q)); h+=.0007*k; r*=1-.14*k;g*=1-.14*k;b*=1-.14*k
            q=x/.135; q=abs(q-np.floor(q+.5))*.135; k=sst(.0090,.0078,max(q,abs(z)*.70)); h+=.0014*k; r=r*(1-k)+.50*k;g=g*(1-k)+.50*k;b=b*(1-k)+.51*k; me=.6*k
    # ---------------- Gold: Linie aus dem Visier nach hinten, Bögen an den Gondeln, Leitwerkskappe, Schriftzug
    if black<.5 and not rcc:
        gy=y-(.168-.012*(.95-x)); gw=.0022+(.011-.0022)*sst(-1.9,.95,x)
        if x<.975 and x>-1.9 and abs(nz)>.3 and az<.6: gold=max(gold,sst(gw+.0006,gw-.0006,abs(gy)))
        if y>.27 and y<.62 and az>.10 and az<.45: gold=max(gold,sst(.0116,.0104,abs(x+1.93-.35*(y-.33))))
        if isfin and y>1.507 and y<1.528: gold=1.
        if abs(nz)>.45 and az<.62:
            uu=.5+s*(x-.12)/1.36; vv=.5-(y-.02)/.34; m=samp(ZUG,uu,vv)
            if m>0:
                if vv<.82: gold=max(gold,m)
                else: r=r*(1-m)+.040*m;g=g*(1-m)+.040*m;b=b*(1-m)+.045*m
        if iswing and ny>.5 and az>.5 and az<1.4 and y<.2:
            if z<0:
                uu=.5+(z+.96)/.52; vv=.5-(x+1.33)/.52
                if uu>0 and uu<1 and vv>0 and vv<1:
                    j=int(vv*(LG.shape[0]-1));i_=int(uu*(LG.shape[1]-1)); m=LG[j,i_,3]; r=r*(1-m)+LG[j,i_,0]*m*.9;g=g*(1-m)+LG[j,i_,1]*m*.9;b=b*(1-m)+LG[j,i_,2]*m*.9; gold*=1-m; ro=ro*(1-m)+.32*m
            else: m=samp(TX,.5+(z-.93)/.66,.5-(x+1.40)/(.66*TX.shape[0]/TX.shape[1])); r=r*(1-m)+.032*m;g=g*(1-m)+.035*m;b=b*(1-m)+.045*m
    # Visierrahmen: dunkles Band, darum die goldene Zierleiste
    if v<.040:
        k=sst(.0206,.0194,v); r=r*(1-k)+.020*k;g=g*(1-k)+.021*k;b=b*(1-k)+.023*k; ro=ro*(1-k)+.36*k; gold*=1-k; me*=1-k
        gold=max(gold,sst(.0044,.0036,abs(v-.0240))); h+=.0012*sst(.0044,.0030,abs(v-.0240))
    k=gold; r=r*(1-k)+.98*k;g=g*(1-k)+.66*k;b=b*(1-k)+.285*k; me=me*(1-k)+k; ro=ro*(1-k)+(.24+.10*n2)*k; h+=.00035*k
    # ---------------- Heck
    if x<-2.49 and nx<-.6 and y<.56 and not isfin:
        for q in ((.16,0.),(-.10,.19)):
            rr=np.sqrt((y-q[0])**2+(az-q[1])**2); an=np.arctan2(y-q[0],az-q[1])/.2618; an=abs(an-np.floor(an+.5))*.2618*rr; k=sst(.0050,.0036,np.sqrt(an*an+(rr-.116)**2)); h+=.002*k; r+=.10*k;g+=.10*k;b+=.105*k; me=max(me,k)
            k=sst(.0065,.0050,abs(rr-.099)); r=r*(1-k)+.98*k;g=g*(1-k)+.66*k;b=b*(1-k)+.285*k; me=max(me,k); ro=ro*(1-k)+.28*k
    if outer(x,y,z)<-.0075 and wr<.5:                   # Taschen (Lagedüsen, Glocken) und Kabine
        r=g=b=.030; ro=.55; h=0.; me=0.
        if x<1.0 or x>2.05: r=.10;g=.09;b=.085; me=.7; ro=.4
        elif x>.85:
            q=sst(-.030,-.075,outer(x,y,z)); r=.022+.26*q;g=.022+.25*q;b=.024+.23*q; ro=.6
    # ---------------- Positionslichter in den Flügelspitzen
    # ---------------- Gebrauch: ganz leichte Schlieren vom Wiedereintritt
    q=rcs(x,y,az); d=sst(.085,.0,q)*.30*sst(.3,.6,n2); st=sst(.56,.84,strk)*(.05+.13*sst(1.6,2.5,x)+.07*(x<-1.2)); d=max(d,st)*(1. if black<.5 else .3)*(1-.7*gold)
    r=r*(1-d)+.22*d;g=g*(1-d)+.19*d;b=b*(1-d)+.16*d; ro=min(1.,ro+.12*d); ro=ro+.04*(n3-.5)
    cock=v<.03
    # ---------------- Schadensfelder (für das reparierbare Schiff)
    so=fbm(x*1.1,y*3.4,z*3.4,3)*.55+fbm(x*7.,y*18.,z*18.,3)*.45; o[6]=so; pt=fbm(x*2.1+31.,y*5.,z*5.,3); gd,i=grid2(u,w,.046,.046); o[7]=min(1.,max(0.,pt*.8+i*.2))
    if wr>.5:
        k=(.10+.42*sst(.34,.72,n1)+.22*sst(.45,.75,strk))*(1-.5*gold); r=r*(1-k)+.300*k;g=g*(1-k)+.265*k;b=b*(1-k)+.222*k; ro=min(1.,ro+.25*k); me*=1-.5*k; k=.18*sst(.5,.8,n2); r*=1-k;g*=1-k;b*=1-k      # Staub und Schmutz vom Aufprall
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
        k=sst(.44,.60,so2)*(1-sst(.60,.80,so2))*.50; r=r*(1-k)+.120*k;g=g*(1-k)+.090*k;b=b*(1-k)+.066*k                           # bräunlicher Hitzerand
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
