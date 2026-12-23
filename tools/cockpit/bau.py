"""Cockpit der AURORA: Form. Schreibt pit.npz (Ecken, Werkstoffe), Bildtafeln und lage.json (Bildschirme, Lampen)"""
import sys,json
from tafel import *
nz=Netz(); RN2=np.random.RandomState(21); J={'schirme':[],'lampen':[]}
X=np.array([1.,0,0]);Y=np.array([0,1.,0]);Z=np.array([0,0,1.])
# ---------------------------------------------------------------- Hülle
_q=cr([(0,.80),(.10,.965),(.45,1.09),(1.0,1.10),(1.35,1.05),(1.58,.95),(1.70,.80),(1.765,.55),(1.79,0)],24); _l=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(_q,axis=0),axis=1))]); _l/=_l[-1]
def KY(q): return np.interp(q,_l,_q[:,0])
def KZ(q): return np.interp(q,_l,_q[:,1])
PROF=np.array([(1.42,.82),(1.34,.96),(1.22,1.13),(1.07,1.31),(.90,1.47),(.68,1.60),(.44,1.69)])
def yw(x): return np.interp(x,PROF[::-1,0],PROF[::-1,1])
def zw(x): return np.interp(x,PROF[::-1,0],np.linspace(1.0,.86,7)[::-1]) if False else np.interp(yw(x),PROF[:,1],np.linspace(1.0,.86,7))
def wand(s,ein=0.):
    """Punkt der Seitenwand: x längs, q vom Boden bis zur Decke"""
    def f(x,q):
        qm=np.where(x>.42,np.interp(yw(x),_q[:,0],_l),1.); d=(zw(x)-KZ(qm))*np.where(x>.42,1,0)*np.clip((x-.42)/.15,0,1); y=KY(q*qm); z=KZ(q*qm)+d*q**3
        return np.stack([x,y,s*z],-1)
    if ein==0: return f
    def g(x,q):
        e=1e-3; a=f(x+e,q)-f(x-e,q); b=f(x,q+e)-f(x,q-e); n=nrm(np.cross(a,b)); mid=f(x,q)*0; mid[...,1]=.9; mid[...,0]=x; w=np.sign((n*(mid-f(x,q))).sum(-1,keepdims=True)); h=ein(x,q) if callable(ein) else ein; return f(x,q)+n*w*np.asarray(h)[...,None]
    return g
def qy(y): return np.interp(y,_q[:,0],_l)
def zwand(x,y): return KZ(qy(y))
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
SF=eck([(.53,1.00),(.99,1.00),(.87,1.29),(.585,1.42)],.06); LUKE=runde(.80,1.12,.12,6)+[-.42,.92]
def loch(s):
    a=imvieleck(SF); b=imvieleck(LUKE)
    def f(x,q):
        qm=np.where(x>.42,np.interp(yw(x),_q[:,0],_l),1.); y=KY(q*qm); r=a(x,y)
        return r|b(x,y) if s>0 else r
    return f
xs=np.concatenate([np.arange(-1.55,.42,.034),np.linspace(.42,1.44,31)]); qs=np.linspace(0,1,66)
for s in(1,-1): nz.add(flaeche(wand(s),xs,qs,loch(s),zu=(-.3,.9,0)),GRAU)
# Boden, Rückwand
nz.add(flaeche(lambda x,z:np.stack([x,0*x,z],-1),np.linspace(-1.55,1.1,52),np.linspace(-.81,.81,34),zu=(0,1,0)),mat((.085,.088,.09),0,.7,8))
def rueck(a,b):
    q=np.abs(b); z=np.sign(b)*KZ(q)*a; y=.9+(KY(q)-.9)*a; return np.stack([0*a-1.55,y,z],-1)
nz.add(flaeche(rueck,np.linspace(.02,1,18),np.linspace(-1,1,60),zu=(0,1,0)),MITTE)
# Spanten
for x in(-1.42,-.905,.055,.40):
    for s in(1,-1):
        q=np.linspace(.0,1,44); p=wand(s,.018)(np.full(44,x),q); nz.add(sweep(p,runde(.052,.036,.008,2),(1,0,0),deckel=False),HELL)
        for k in range(3,43,2):
            for dx in(-.018,.018): 
                pp=wand(s,.036)(np.array([x+dx]),q[k:k+1])[0]; pc=np.array([x+dx,.9,0]); n=nrm(wand(s,.05)(np.array([x+dx]),q[k:k+1])[0]-pp); nz.add(lathe([(.0036,0),(.003,.0016),(0,.0022)],7),STAHL,axes(np.cross(n,X) if False else X,np.cross(n,X),n,pp))
# Polster zwischen den Spanten (gesteppt)
def polster(s,x0,x1,q0,q1,m=POLST,raster=.105,dicke=.020):
    LX=x1-x0; LQ=(q1-q0)*2.95; nx=max(1,round(LX/raster)); ny=max(1,round(LQ/raster)); kx=nx*7;ky=ny*7
    def h(x,q):
        a=np.clip((x-x0)/LX,0,1);b=np.clip((q-q0)/(q1-q0),0,1); p=(np.abs(np.sin(a*nx*PI))*np.abs(np.sin(b*ny*PI)))**.42; r=np.minimum(np.minimum(a,1-a)*LX,np.minimum(b,1-b)*LQ); return .004+(dicke*.35+dicke*.65*p)*np.clip(r/.018,0,1)**.5
    nz.add(flaeche(wand(s,h),np.linspace(x0,x1,kx+1),np.linspace(q0,q1,ky+1),zu=(-.4,.9,0)),m)
for s in(1,-1):
    polster(s,-1.385,-.945,qy(.56),.985); polster(s,.09,.365,qy(.98),qy(1.62))
polster(-1,-.865,.015,qy(.56),qy(1.60)); polster(1,-.865,.015,qy(1.56),.80); polster(-1,-.865,.015,qy(1.62),.80)
# ---------------------------------------------------------------- Scheiben: Rahmen, Dichtungen, Schrauben
def zp(i,t): return i*(1-t*.14)
HP=cr(np.column_stack([PROF,np.linspace(0,1,7)]),5)
for i in(-1.02,-.36,.36,1.02):
    p=np.stack([HP[:,0]-.012,HP[:,1]-.012,i*(1-HP[:,2]*.14)],1); br=.080 if abs(i)<1 else .11
    nz.add(sweep(p,runde(br,.066,.014,3),(0,0,1) if False else None,deckel=True) if False else sweep(p,runde(.066,br,.014,3)[:, ::-1]*[1,1],np.array([-.72,-.69,0.])),HELL)
    for dz in(-br/2-.004,br/2+.004): nz.add(sweep(p+[.010,.010,dz],.0085,(0,0,1)),GUMMI)
    for k in range(2,len(p)-1,3):
        for dz in(-.026,.026): n=nrm([-.72,-.69,0]); nz.add(lathe([(.0052,0),(.0052,.0018),(.0040,.003),(0,.0032)],8),STAHL,axes(Z,np.cross(n,Z),n,(p[k]+p[k-1])/2+n*.033+[0,0,dz]))
nz.add(rbox(.11,.10,1.84,.02,3),HELL,T(rz(-.35),(.425,1.695,0))); nz.add(rbox(.10,.07,2.08,.02,3),HELL,T(None,(1.43,.80,0)))
for s in(1,-1): # Seitenfenster
    p=np.stack([SF[:,0],SF[:,1],s*(np.array([wand(1)(np.array([a]),np.array([np.interp(b,_q[:,0],_l)/np.interp(yw(a),_q[:,0],_l)]))[0,2] for a,b in SF])-.012)],1)
    nz.add(sweep(p,runde(.052,.055,.012,2),(0,0,1),zu=True),HELL); c=p.mean(0); nz.add(sweep(c+(p-c)*.925,.008,None,zu=True),GUMMI)
    for k in range(0,len(p),2): nz.add(lathe([(.0048,0),(.0048,.0018),(.0036,.003),(0,.0032)],8),STAHL,axes(X,Y*s,Z*-s,p[k]+[0,0,-s*.027]))
J['seitenfenster']=[[float(a),float(b),float(wand(1)(np.array([a]),np.array([np.interp(b,_q[:,0],_l)/np.interp(yw(a),_q[:,0],_l)]))[0,2])] for a,b in SF]
# Haltegriffe am Rahmen
for s in(1,-1): nz.add(sweep(cr([(.98,1.36,s*.30),(.94,1.30,s*.30),(.80,1.43,s*.30),(.66,1.52,s*.30),(.66,1.59,s*.30)] if False else [(1.12,1.22,s*.415),(1.06,1.20,s*.43),(.96,1.31,s*.43),(.84,1.41,s*.43),(.86,1.46,s*.415)],5),.012,None),GELB)
# ---------------------------------------------------------------- Pult
def WR(z): return .17*(np.abs(z)/1.05)**2.2
def zug(P,n): P=np.array(P,float); l=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]); t=np.linspace(0,l[-1],n); return np.stack([np.interp(t,l,P[:,0]),np.interp(t,l,P[:,1])],1)
def pult(P,m,zmax=1.07,dz=.035):
    P=np.array(P); n=len(P); f=lambda z,k:np.stack([np.interp(k,np.arange(n),P[:,0])-WR(z),np.interp(k,np.arange(n),P[:,1]),z],-1); nz.add(flaeche(f,np.linspace(-zmax,zmax,int(2*zmax/dz)),np.arange(n),zu=(-1.,2.4,0)),m)
pult(cr([(1.50,.76),(1.42,.80),(1.25,.842),(1.05,.862),(.90,.864),(.83,.858),(.800,.845),(.793,.830),(.805,.818),(.85,.812),(.893,.806)],4),LEDER)
A0=np.array([.880,.800]); d1=np.array([-.408,-.913]); n1=np.array([-.913,.408]); B0=np.array([.700,.372]); d2=np.array([-.150,-.9887]); n2=np.array([-.9887,.150])
pult(np.concatenate([zug([A0-n1*.006+[.008,.008],A0-n1*.006+d1*.445],15),zug([(.690,.386),(.678,.384),(.676,.376),(.700,.370)],6),zug([B0-n2*.006,B0-n2*.006+d2*.262],10),zug([(.668,.104),(.70,.085),(.80,.05),(1.0,.0)],8)]),KOHLE)
# Naht am Blendschutz
for z in np.arange(-1.0,1.0,.022): nz.add(rbox(.0022,.0016,.011,.0007,1,9),mat((.30,.12,.03),0,.8),T(None,(.838-WR(z),.8615,z)))
SP=.395
def ps(zc,w,s,A=A0,d=d1,n=n1,vor=0.):
    a=math.atan(.17*2.2/1.05*(abs(zc)/1.05)**1.2)*(-1 if zc>0 else 1); R=ry(a)@np.stack([Z,[-d[0],-d[1],0],[n[0],n[1],0]],1); p=np.array([A[0]+d[0]*s-WR(zc),A[1]+d[1]*s,zc]); return T(R,p-R[:,0]*w/2+R[:,2]*vor)
BW=.385
def warnfeld(t,u,v,sp,zl,texte,an):
    b,h=.034,.0125
    for j in range(zl):
        for i in range(sp):
            k=j*sp+i; x,y=u+i*b,v+j*h; c=an.get(k); tx=texte[k%len(texte)]; q=(20,20,20); 
            nz.add(rbox(b-.0022,h-.0022,.003,.0008,1),{None:mat((.045,.045,.042),0,.25),'r':L_ROT,'g':L_GELB,'w':L_GRUEN}[c],t.off(x+b/2,-y-h/2,.0008))
            nz_text(t,x+b/2,y+h/2,tx,(.045,.02,.01) if c else (.24,.24,.22),.0024)
_schr=[]
_gr=[]
def nz_text(t,u,v,tx,c,z,hoch=None): _schr.append((t.at(u,-v,(.0062 if z>.003 else .0025) if hoch is None else hoch).tolist(),t.R[:,0].tolist(),t.R[:,1].tolist(),tx,c)); _gr.append(z)
WT_=['TRIEBW 1','TRIEBW 2','TRIEBW 3','HYDR 1','HYDR 2','HYDR 3','BUS A','BUS B','BUS C','KABINE','O2 DRUCK','FEUER','HITZESCH','RCS L','RCS R','FAHRW','APU 1','APU 2','ZELLE 1','ZELLE 2','ZELLE 3','KÜHLKR','COMP 1','COMP 2','FUNK','NAV','TANK LOX','TANK CH4','LUKE','NOTSTROM']
for i in range(5):
    zc=(i-2)*SP
    # Augenbraue: Warnfelder
    t=Tafel(nz,ps(zc,BW,.004),BW,.052,(44,46,49)).t if False else None
    br=Tafel(nz,ps(zc,BW,.003),BW,.050,(40,42,45))
    if i in(1,3): warnfeld(br.t,.045,.006,8,3,WT_[(i*7)%9:]+WT_,{1:'r',4:'g',7:'r',10:'g',12:'r',17:'r',21:'g'} if i==1 else {0:'r',3:'r',9:'g',14:'r',15:'g',22:'g'})
    elif i==2:
        for u,m,tx in((.055,L_ROT,'ALARM'),(.330,L_GELB,'WARNUNG')): br.taste(u,.024,.052,.026,m,None,.006); nz_text(br.t,u,.024,tx,(.05,.01,.005),.0066)
        br.text(.192,.012,'AURORA  AX-07',.0085); br.text(.192,.026,'RHINEWORKS ORBITAL',.0052,(224,120,40)); br.text(.192,.038,'MAX. FLUGMASSE 78 t   ·   NUR FÜR GESCHULTE BESATZUNG',.0030,(160,160,155))
    else:
        for k in range(9): br.taste(.045+k*.037,.022,.024,.014,[MITTE,MITTE,AUS_,L_GELB][RN2.randint(4) if k%4==1 else 0],['HDG','ALT','SPD','V/S','ATT','NAV','APP','HOLD','OFF'][k])
    # Bildschirm mit Blende und Tasten
    t=ps(zc,0,.180); fr=t.off(0,0,.004); nz.add(rahmen(.378,.270,.292,.206,.030,.020,.006,.0035,.008),KOHLE if i%2 else mat((.040,.042,.046),0,.5),fr); nz.add(rahmen(.300,.214,.288,.202,.024,.008,.005,.002,.010),GUMMI,fr)
    J['schirme'].append(dict(R=t.R.tolist(),t=t.at(0,0,.018).tolist(),w=.290,h=.204))
    for s in(-1,1):
        for k in range(5): nz.add(rbox(.019,.0135,.010,.002,1),MITTE,fr.off(s*.1665,.072-k*.036,.030)); nz.add(rbox(.010,.0012,.0005,.0002,1),WEISS,fr.off(s*.1665,.072-k*.036,.0352))
    for k in range(6): nz.add(rbox(.024,.0125,.010,.002,1),MITTE if k!=3 else ORANGE,fr.off(-.0875+k*.035,-.1185,.030))
    for u in(-.166,.166): nz.add(lathe([(.0095,0),(.0095,.009),(.0082,.0115),(0,.0115)],18,40),SCHWARZ,fr.off(u,-.1185,.030)); nz.add(rbox(.0015,.006,.0008,.0003,1),WEISS,fr.off(u,-.1145,.0417))
    for u in(-.181,.181):
        for v in(-.127,.127): nz.add(lathe([(.0042,0),(.0042,.0012),(.003,.0022),(0,.0022)],8),STAHL,fr.off(u,v,.029))
    for u in np.arange(-.10,.11,.02): nz.add(rbox(.011,.0032,.001,.0004,1),SCHWARZ,fr.off(u,.119,.0296))
    # Tastenleiste
    b=Tafel(nz,ps(zc,BW,.322),BW,.116,(52,54,57)); b.feld(.012,.014,.176,.092,['HYDRAULIK','LAGEREGELUNG','TRIEBWERKE','ENERGIE','LEBENSERHALTUNG'][i],(47,49,52)); b.feld(.197,.014,.176,.092,['FAHRWERK','NAVIGATION','NOTFALL','BRENNSTOFFZELLEN','KLIMA'][i],(47,49,52))
    for k in range(5): b.kipp(.030+k*.035,.043,RN2.rand()<.6,['1','2','3','A','B'][k],unten=['EIN','AUTO','AUS','TEST','RES'][k]); 
    for k in (0,1,2,3): b.buegel(.0475+k*.035,.043)
    ein=[{0:L_ROTB,3:L_GELB},{2:L_ROTB},{1:L_GELB},{0:L_ROTB,1:L_ROTB,4:L_GELB},{3:L_GRUEN,0:L_GELB}][i]
    for k in range(5): b.taste(.030+k*.035,.083,.026,.017,ein.get(k,AUS_),['PMP 1','PMP 2','VENTIL','DRUCK','RES'][k])
    if i==2:
        for k,tx in enumerate(['FUNKBAKE','LÖSCHER 1','LÖSCHER 2']): b.kipp(.228+k*.054,.050,k!=1,tx,1 if k else 2,1.15); b.taste(.228+k*.054,.088,.030,.013,[L_ROT,AUS_,L_ROTB][k])
    else:
        for k in range(3): b.dreh(.226+k*.058,.052,.0115,RN2.rand()*4-2,['HELL','VOL','KANAL'][k],7,['0','1','2','3','4','5','6'])
        for k in range(4): b.taste(.220+k*.043,.092,.032,.012,ein.get(k+1,AUS_) if k%2 else MITTE)
    # untere Tafel
    u=Tafel(nz,ps(zc,BW,.004,B0,d2,n2),BW,.246,(50,52,55))
    if i in(1,3):
        sk=[0,20,40,60,80,100]
        for k,(tt,e,f) in enumerate([('KABINE','kPa',.18),('O2','%',.10),('TEMP','°C x10',.93)] if i==3 else [('HYDR','MPa',.05),('TANK LOX','%',.08),('TANK CH4','%',.12)]): u.uhr(.068+k*.124,.066,.046,sk if e!='kPa' else [0,25,50,75,100,125],f,e,tt)
        u.feld(.012,.136,.361,.098,'STROMKREISE' if i==1 else 'LUFT UND WASSER',(45,47,50))
        for j in range(2):
            for k in range(9): u.kipp(.034+k*.0395,.165+j*.044,RN2.rand()<.55,'%d%s'%(j*9+k+1,'AB'[j]))
    elif i==2:
        u.feld(.012,.014,.361,.105,'SCHLEUDERSITZ GESPERRT  ·  LANDEKLAPPEN  ·  BREMSSCHIRM',(45,47,50))
        for k in range(4): u.kipp(.060+k*.088,.070,k%2==0,['SCHIRM','KLAPPE L','KLAPPE R','TRENNUNG'][k],[1,2,2,1][k],1.25)
        u.feld(.012,.136,.361,.098,'FUNK',(45,47,50)); 
        for k in range(2): u.dreh(.050+k*.285,.190,.017,k*1.3-.7,['MHz','kHz'][k],10)
        x,y=u.px(.100,.166); XX,YY=u.px(.285,.206); DF.rectangle([x,y,XX,YY],fill=(10,10,11)); u.text(.192,.186,'121.500',.024,(255,150,40)); J['lampen'].append(u.t.at(.192,-.186,.01).tolist())
        for k in range(5): u.taste(.110+k*.041,.221,.030,.011,MITTE)
    else:
        u.feld(.012,.014,.361,.220,'SICHERUNGEN  '+('A' if i==0 else 'E'),(45,47,50))
        for j in range(6):
            for k in range(10): u.sicher(.034+k*.0352,.036+j*.035,RN2.rand()<.16,['5','10','15','3','7.5'][RN2.randint(5)])
# kleines Foto am Pult: die Erde und ein Gruß
f=Tafel(nz,ps(.62,.062,-.0) if False else T(axes(Z,nrm([.35,.93,0]),nrm([-.93,.35,0]),(0,0,0)).R@rz(.09),(.862-WR(.60),.822+.046,.575)) if False else T(ps(.60,0,.115,vor=.041).R@rz(-.07),ps(.60,0,.115,vor=.041).at(-.004,.03,0)),.056,.068,(226,222,210),.001,.0006,False)
x,y=f.px(.004,.004); XX,YY=f.px(.052,.050); DF.rectangle([x,y,XX,YY],fill=(6,7,14)); cx,cy=f.px(.030,.040); r_=.026*S; DF.pieslice([cx-r_,cy-r_,cx+r_,cy+r_],0,360,fill=(38,84,150)); 
for _ in range(26): a,b_=RN2.rand()*6.28,RN2.rand()**.5*r_*.82; q=RN2.rand()*7+3; DF.ellipse([cx+math.cos(a)*b_-q*2,cy+math.sin(a)*b_-q*.7,cx+math.cos(a)*b_+q*2,cy+math.sin(a)*b_+q*.7],fill=(200,212,222) if _%2 else (74,120,70))
DF.rectangle([XX,y,XX+8,YY],fill=(226,222,210)); DF.rectangle([x,YY,XX+8,YY+int(.017*S)],fill=(226,222,210)); f.text(.028,.0585,'KOMM HEIM',.0052,(40,46,90))
nz.add(rbox(.020,.010,.0004,.0001,1),mat((.55,.50,.36),0,.6),f.t.off(.028,.001,.0010,rz(.1)))
# ---------------------------------------------------------------- Deckentafeln
vu=nrm([-1,.055,0]); ot=T(np.stack([Z,vu,np.cross(Z,vu)],1),(.345,1.640,-.28)); OL=.92
o=Tafel(nz,T(ot.R,ot.at(0,OL,0)),.56,OL,(52,54,57))
def raster(tf,u,v,w,h,titel,sp,zl,art,texte=None,p=.5):
    tf.feld(u,v,w,h,titel,(46,48,51)); ax_=w/sp; ay=(h-.018)/zl
    for j in range(zl):
        for i in range(sp):
            a,b=u+ax_*(i+.5),v+.014+ay*(j+.5); tx=(texte or ['%d'%(j*sp+i+1)])[(j*sp+i)%len(texte or [0])] if texte else '%d'%(j*sp+i+1)
            if art=='k': tf.kipp(a,b,RN2.rand()<p,tx,unten='AUS' if j==zl-1 else None)
            elif art=='s': tf.sicher(a,b-.003,RN2.rand()<p*.35,tx)
            elif art=='g': tf.kipp(a,b,RN2.rand()<p,tx,1 if (i+j)%3 else 2,1.1)
            elif art=='d': tf.dreh(a,b+.004,.013,RN2.rand()*4-2,tx,8,'01234567')
            elif art=='t': tf.taste(a,b,ax_*.72,min(ay*.52,.018),[AUS_,AUS_,AUS_,MITTE,L_GELB,L_ROTB,L_CYAN][RN2.randint(7)],tx)
    if art=='k':
        for j in range(zl):
            for i in range(0,sp-1): tf.buegel(u+ax_*(i+1),v+.014+ay*(j+.5),.026,.019) if ax_>.030 else None
raster(o,.012,.020,.262,.150,'LAGEREGELUNG RCS',6,2,'k',['L1','L2','L3','R1','R2','R3','BUG','HECK','TANK','VENT','AUTO','HAND']); raster(o,.286,.020,.262,.150,'FEUERLÖSCHER',4,2,'g',['TRIEB 1','TRIEB 2','TRIEB 3','APU','KABINE','FRACHT','AVIONIK','RES'])
raster(o,.012,.186,.262,.165,'ELEKTRIK  BUS A · B · C',7,2,'k',None,.6); raster(o,.286,.186,.262,.165,'BRENNSTOFFZELLEN',3,2,'d',['ZELLE 1','ZELLE 2','ZELLE 3','LAST','KÜHLUNG','HEIZUNG'])
raster(o,.012,.367,.536,.080,'WARNANZEIGE',12,1,'t',['O2','N2','CO2','H2O','LOX','CH4','BUS A','BUS B','BUS C','HYD 1','HYD 2','HYD 3']); raster(o,.012,.463,.536,.200,'SICHERUNGEN',15,5,'s',['5','10','15','7.5'],.5)
raster(o,.012,.679,.262,.220,'LEBENSERHALTUNG',6,3,'k'); raster(o,.286,.679,.262,.220,'KABINE',3,2,'d',['LICHT','LÜFTER','TEMP','FEUCHTE','DRUCK','LÄRM'])
for s in(1,-1):
    a=.40; u_=np.array([0,-math.sin(a)*s,math.cos(a)]); R=np.stack([u_,vu,np.cross(u_,vu)],1); e=ot.at(.56 if s>0 else 0,OL-.02,0); t=T(R,e if s>0 else e-R[:,0]*.29); w_=Tafel(nz,T(t.R,t.at(.006,0,0)),.284,OL-.06,(52,54,57))
    raster(w_,.012,.020,.26,.15,'HYDRAULIK' if s>0 else 'TREIBSTOFF',5,2,'k'); raster(w_,.012,.186,.26,.12,'UMSCHALTER',3,1,'d',['1','2','3']); raster(w_,.012,.322,.26,.22,'SICHERUNGEN '+('R' if s>0 else 'L'),8,5,'s',['5','10','3'],.5); raster(w_,.012,.560,.26,.075,'ANZEIGE',6,1,'t'); raster(w_,.012,.650,.26,.18,'PUMPEN' if s>0 else 'HEIZUNG',5,2,'k')
    nz.add(rbox(.90,.07,.33,.012,2),GRAU,T(np.stack([X,-np.cross(u_,vu),np.cross(X,-np.cross(u_,vu))],1),T(t.R,t.at(.145,-.43,-.042)).t)); nz.add(sweep(cr([t.at(.30 if s>0 else -.01,-.86,-.01),t.at(.33 if s>0 else -.04,-.84,.03),t.at(.33 if s>0 else -.04,-.45,.034),t.at(.33 if s>0 else -.04,-.06,.03),t.at(.30 if s>0 else -.01,-.03,-.01)],5),.0125,None),GELB)
nz.add(rbox(.95,.09,.58,.02,2),GRAU,T(rz(-.055),(-.11,1.715,0))); nz.add(rbox(.06,.10,1.02,.02,2),HELL,T(None,(.375,1.665,0)))
# ---------------------------------------------------------------- Seitenkonsolen
for s in(-1,1):
    z0=s*.475; R=np.stack([[0,s*.12,.9928],[1,0,0],np.cross([0,s*.12,.9928],[1,0,0])],1); t=T(R,(0,0,0)); org=np.array([.625,.502,z0])-R[:,0]*.12; c=Tafel(nz,T(R,org),.24,.70,(52,54,57)); nz.add(rbox(.73,.42,.225,.02,2),KOHLE,T(None,(.265,.270,z0))); nz.add(rbox(.76,.045,.27,.014,2),GRAU,T(rx(s*.12) if False else R@np.array([[0,0,1],[1,0,0],[0,1,0]],float),np.array([.272,.474,z0])))
    if s<0:
        c.feld(.015,.030,.21,.25,'SCHUB',(44,46,49))
        for k in range(3):
            u=.060+k*.060; x,y=c.px(u-.006,.060); XX,YY=c.px(u+.006,.255); DF.rectangle([x,y,XX,YY],fill=(8,8,9)); DH.rectangle([x,y,XX,YY],fill=20)
            for j in range(9): xx,yy=c.px(u+.011,.066+j*.0225); DF.line([xx,yy,xx+14,yy],fill=(210,210,203),width=2)
            h=[.13,.17,.13][k]; q=c.t.off(u,-(.205 if k!=1 else .165),0,rx([.5,.25,.5][k])); nz.add(rbox(.007,.030,h*2,.002,1),STAHL,q); nz.add(rbox(.030,.040,.060,.011,3),SCHWARZ if k!=1 else ORANGE,q.off(0,0,h)); nz.add(rbox(.026,.004,.030,.001,1),WEISS,q.off(0,-.020,h)); c.text(u,.268,['T1','T2','T3'][k],.006)
        raster(c,.015,.300,.21,.13,'ZÜNDUNG',3,1,'g',['1','2','3']); raster(c,.015,.445,.21,.11,'TRIMMUNG',3,1,'d',['ROLL','NICK','GIER']); raster(c,.015,.570,.21,.11,'FUNK',4,2,'t',['K1','K2','K3','K4','SQ','VOX','INT','PA'])
    else:
        q=c.t.off(.12,-.115,0); nz.add(lathe([(.062,0),(.062,.006),(.056,.010),(.050,.010)]+[(.050-.004*k+(.0035 if k%2 else 0),.012+k*.0058) for k in range(8)]+[(.016,.060)],28,30),GUMMI,q); g=q*T(rx(-.10)@ry(.12)); nz.add(sweep(cr([(0,0,.05),(0,-.004,.085),(0,.004,.125),(0,.010,.165),(0,.020,.186)],6),runde(.034,.042,.015,3),(0,1,0),skal=np.interp(np.arange(25),[0,6,12,18,24],[.85,1.12,1.0,1.18,1.0])),LEDER,g); nz.add(cyl(.0075,.010,12),ROT,g.off(.0,.034,.178,rx(-.5))); nz.add(rbox(.012,.020,.026,.004,2),SCHWARZ,g.off(0,.032,.140)); nz.add(kugel(.0075,10),DUNKELST,g.off(-.012,.022,.190))
        c.feld(.015,.030,.21,.175,'LAGESTEUERUNG',(44,46,49)); raster(c,.015,.222,.21,.20,'EINGABE',4,5,'x'); 
        for j in range(5):
            for k in range(4): a,b=.042+k*.052,.246+j*.037; c.taste(a,b,.040,.026,MITTE if k<3 else mat((.10,.11,.12),0,.5)); nz_text(c.t,a,b,['1','2','3','ESC','4','5','6','CLR','7','8','9','DIR','.','0','-','ENT','A','B','C','PGM'][j*4+k],(.75,.75,.72),.0062)
        raster(c,.015,.445,.21,.11,'SICHTGERÄT',3,1,'d',['HELL','KONTR','WAHL']); raster(c,.015,.570,.21,.11,'LICHT',4,2,'t',['PULT','DECKE','BODEN','LESE','NAV','STROBE','LUKE','TEST'])
    # Ablage an der Bordwand, darauf Kästen
    nz.add(rbox(.86,.30,.20,.02,2),GRAU,T(None,(.55,.19,s*.93))); nz.add(rbox(.88,.03,.23,.012,2),KOHLE,T(None,(.55,.352,s*.92)))
    if s<0: nz.add(rbox(1.35,.40,.20,.02,2),GRAU,T(None,(-.60,.22,s*.955))); nz.add(rbox(1.36,.05,.24,.018,3),LEDER,T(None,(-.60,.445,s*.93)))
    else: nz.add(rbox(.50,.36,.20,.02,2),GRAU,T(None,(-1.22,.20,.955)))
    # Schalttafel an der Bordwand
    if s>0: w_=Tafel(nz,T(np.stack([-X,Y,-Z],1),(.62,.915,1.052)),.50,.33,(52,54,57))
    else: w_=Tafel(nz,T(np.stack([X,Y,Z],1),(.12,.915,-1.052)),.50,.33,(52,54,57))
    nz.add(rbox(.53,.36,.05,.012,2),GRAU,T(None,(.37,.75,s*1.085))); raster(w_,.014,.020,.23,.29,'SICHERUNGEN',7,6,'s',['5','10','15'],.6); raster(w_,.256,.020,.23,.14,'BORDNETZ',5,1,'k'); raster(w_,.256,.176,.23,.134,'SAUERSTOFF',2,1,'d',['DRUCK','FLUSS'])
# Pedale
for z in(-.13,.13): nz.add(rbox(.030,.13,.10,.008,2),DUNKELST,T(rz(.5),(.60,.115,z))); [nz.add(rbox(.006,.008,.09,.002,1),GUMMI,T(rz(.5),(.60,.115,z)).off(-.017,-.045+k*.018,0)) for k in range(6)]; nz.add(cyl(.012,.12,12),STAHL,T(axes(Z,Y,X,(0,0,0)).R,(.60,.10,z)))
# ---------------------------------------------------------------- Sitz
def kissen(t,w,l,h,m,nx,ny):
    f=lambda a,b:np.stack([(a-.5)*w,(b-.5)*l,h*(np.clip(np.minimum(np.minimum(a,1-a)*w,np.minimum(b,1-b)*l)/.045,0,1)**.5)*(.72+.28*np.abs(np.sin(a*nx*PI))**.35*np.abs(np.sin(b*ny*PI))**.35)],-1); nz.add(flaeche(f,np.linspace(0,1,nx*8+1),np.linspace(0,1,ny*8+1),zu=(0,0,9)),m,t)
sr=T(np.stack([Z,X,Y],1),(-.06,.40,0)); nz.add(rbox(.50,.09,.50,.03,3),KOHLE,T(rz(.06),(-.06,.365,0))); kissen(sr,.44,.46,.065,LEDER,3,4)
bk=T(rz(.20)@np.stack([Z,Y,-X*-1.],1)); bk=T(rz(.18)@np.stack([Z,Y,np.cross(Z,Y)*-1],1),(-.335,.80,0)); nz.add(rbox(.07,.86,.50,.03,3),KOHLE,T(rz(.18),(-.385,.80,0))); kissen(T(rz(.18)@np.stack([-Z,Y,X],1),(-.345,.76,0)),.42,.70,.06,LEDER,3,5); nz.add(rbox(.11,.20,.30,.045,4),LEDER,T(rz(.18),(-.44,1.25,0)))
for s in(1,-1): nz.add(rbox(.40,.09,.055,.025,3),LEDER,T(rz(.06),(-.08,.455,s*.235))); nz.add(rbox(.075,.62,.06,.028,3),LEDER,T(rz(.18),(-.33,.78,s*.235))); nz.add(rbox(.66,.05,.045,.01,2),STAHL,T(None,(-.10,.04,s*.18))); nz.add(rbox(.05,.30,.045,.01,2),DUNKELST,T(rz(.12),(-.06,.20,s*.18)))
def gurt(P,b=.045): P=cr(P,8); nz.add(sweep(P,runde(b,.0035,.0014,1)[:,::-1] if False else runde(b,.0035,.0014,1),None),GURT)
gurt([(-.40,1.10,.09),(-.30,1.06,.10),(-.24,.86,.13),(-.18,.62,.17),(-.10,.50,.215),(.02,.44,.262),(.06,.32,.275)]); gurt([(-.40,1.10,-.09),(-.30,1.05,-.09),(-.25,.82,-.12),(-.20,.60,-.09),(-.12,.505,-.06),(.03,.495,-.02)])
nz.add(rbox(.055,.016,.05,.006,2),STAHL,T(rz(-.3),(.045,.505,-.015))); nz.add(rbox(.05,.05,.012,.005,2),STAHL,T(None,(.055,.30,.277)))
# ---------------------------------------------------------------- Notausstieg: Rahmen fest, Tür teil 1, Hebel teil 2
LR=np.stack([-X,Y,-Z],1); lt=T(LR,(-.42,.92,1.112)); nz.add(rahmen(.97,1.29,.79,1.11,.115,.16,.115,.008,-.05),HELL,lt); nz.add(rahmen(.815,1.135,.785,1.105,.090,.118,.110,.006,-.03),GUMMI,lt)
for q in eck(runde(.88,1.20,.14,1),.04,1)[::1]: pass
for k,(a,b) in enumerate(runde(.882,1.202,.14,3)): nz.add(lathe([(.010,0),(.010,.002),(.0075,.0055),(.0075,.0065),(0,.007)],6,20),STAHL,lt.off(a,b,.115))
for a in np.linspace(-.40,.40,9)[1:-1]:
    for b in(-.602,.602): nz.add(lathe([(.0075,0),(.0075,.0045),(0,.0055)],6,20),STAHL,lt.off(a,b,.115))
for b in np.linspace(-.50,.50,11)[1:-1]:
    for a in(-.442,.442): nz.add(lathe([(.0075,0),(.0075,.0045),(0,.0055)],6,20),STAHL,lt.off(a,b,.115))
nz.teil=1; dt=T(LR,(-.42,.92,1.070)); W_=np.array([-.42,.92,1.035])
nz.add(platte(.775,1.095,.045,.105,.010),HELL,dt.off(0,0,-.03)); m=rbox(.70,.02,.004,.002,1)
f=lambda a,b:np.stack([(a-.5)*.76,(b-.5)*1.08,0*a+.0152],-1); nz.add(flaeche(f,np.linspace(.03,.97,24),np.linspace(.02,.98,32),zu=(0,0,5)),HELL,dt)
for b in(-.44,-.16,.16): nz.add(rbox(.68,.050,.022,.008,2),MITTE,dt.off(0,b,.024))
for a in(-.30,.30): nz.add(rbox(.050,.98,.026,.008,2),MITTE,dt.off(a,0,.0245))
pt=dt.off(0,.335,.015); nz.add(lathe([(.150,0),(.150,.016),(.144,.022),(.118,.022),(.112,.016),(.112,.0)],44,35),STAHL,pt); nz.add(lathe([(.114,.016),(.114,.021),(.108,.021),(.108,.004)],40,35),GUMMI,pt); nz.add(lathe([(.110,.006),(0,.006)][::1],36),mat((.02,.022,.025),0,.06,6),pt)
for k in range(12): a=k*PI/6; nz.add(lathe([(.0075,0),(.0075,.0045),(0,.0055)],6,20),DUNKELST,pt.off(math.cos(a)*.131,math.sin(a)*.131,.022))
hb=dt.off(0,.04,.030); nz.add(lathe([(.100,0),(.100,.010),(.094,.016),(.074,.016),(.070,.024),(.050,.028),(.050,.034),(0,.034)],36,30),STAHL,hb)
for a,l in((0,.27),(PI,.27),(-PI/4*1.02,.36),(-PI*3/4*.995,.36)):
    nz.add(cyl(.0095,l,12),STAHL,hb*T(np.stack([[-math.sin(a),math.cos(a),0],[0,0,1],[math.cos(a),math.sin(a),0]],1),(math.cos(a)*.085,math.sin(a)*.085,.008))); nz.add(rbox(.040,.040,.030,.006,2),ORANGE,hb*T(rz(a),(math.cos(a)*(l+.06),math.sin(a)*(l+.06),.006)))
for b in(-.42,-.20,.05,.30): 
    for a in(-.355,.355): nz.add(rbox(.050,.060,.034,.008,2),DUNKELST,dt.off(a,b,.030)); nz.add(cyl(.009,.034,10),STAHL,dt.off(a,b,.034))
g=Tafel(nz,dt.off(-.25,-.235,.036),.50,.135,(196,34,20),.008,.003); g.text(.25,.045,'NOTAUSSTIEG',.043,(246,244,236)); g.text(.25,.098,'HEBEL NACH LINKS DREHEN  ·  LUKE WIRD ABGESPRENGT',.0078,(246,244,236))
g=Tafel(nz,dt.off(-.25,-.385,.036),.50,.040,(30,30,30),.004,.003,False); x,y=g.p
for k in range(-2,26): a=x+k*.022*S*1.6; DF.polygon([(a,y+.040*S),(a+.022*S*.8,y+.040*S),(a+.022*S*.8+.040*S,y),(a+.040*S,y)],fill=(226,170,24))
DF.rectangle([x+.5*S+1,y-2,x+.5*S+90,y+.040*S+2],fill=(58,60,63)); DF.rectangle([x-90,y-2,x-1,y+.040*S+2],fill=(58,60,63))
nz.teil=2; hv=np.array([-.42,.96,.975]); ht=T(LR,hv); nz.add(lathe([(.034,-.012),(.034,.014),(.028,.020),(0,.020)],26,35),ROT,ht); nz.add(sweep(cr([(0,0,.004),(0,.07,.010),(0,.15,.030),(0,.23,.034),(0,.285,.034)],6),runde(.030,.017,.006,3),(1,0,0)),ROT,ht)
nz.add(sweep(cr([(0,.200,.034),(0,.245,.034),(0,.290,.034),(0,.330,.034)],5),.0175,(1,0,0),skal=np.interp(np.arange(16),[0,2,8,14,15],[.85,1,.93,1.05,.8])),GUMMI,ht); [nz.add(sweep([(0,.215+k*.014,.034),(0,.219+k*.014,.034)],.0190,(1,0,0)),GUMMI,ht) for k in range(8)]
nz.teil=0
# Leuchtpfeile und Schilder rund um die Luke
g=Tafel(nz,lt.off(-.46,.70,.090),.46,.052,(170,190,120),.004,.003); g.text(.23,.028,'▲  AUSSTIEG  ▲' if False else 'AUSSTIEG',.030,(24,54,30))
# ---------------------------------------------------------------- Kabel, Schläuche, lose Teile
def kabel(P,r,m): nz.add(sweep(cr(P,7),r,None),m)
FAR=[KOHLE,ORANGE,GUMMI,mat((.42,.33,.05),0,.5),mat((.04,.09,.24),0,.5),GUMMI,WEISS]
for s in(1,-1): # Kabelstränge an der Wand mit Schellen
    for k in range(5):
        q=qy(1.63)+.012*k; xx=np.linspace(-1.5,.36,26); p=wand(s,.046+.004*(k%2))(xx,np.full(26,q)+RN2.randn(26)*.0012); nz.add(sweep(p,.0062+.002*(k%3),(0,1,0)),FAR[(k*3)%7])
    for x in np.arange(-1.3,.3,.29): p=wand(s,.05)(np.array([x]),np.array([qy(1.63)+.024]))[0]; q_=wand(s,.06)(np.array([x]),np.array([qy(1.63)+.024]))[0]; n=nrm(q_-p); nz.add(rbox(.022,.095,.022,.005,1),STAHL,axes(X,np.cross(n,X),n,p))
for i in range(11):
    x=RN2.uniform(-.55,.30); z=RN2.choice([-1,1])*RN2.uniform(.10,.62); l=RN2.uniform(.14,.44); y=1.60-abs(z)*.10; a=RN2.randn(2)*.07; m=FAR[RN2.randint(7)]; r=RN2.uniform(.0035,.0065); P=[(x,y+.08,z),(x+a[0]*.2,y-l*.35,z+a[1]*.2),(x+a[0],y-l*.85,z+a[1]),(x+a[0]*1.9,y-l,z+a[1]*2.0)]; kabel(P,r,m)
    if i%2==0: p=np.array(P[-1]);q=nrm(p-np.array(P[-2])); nz.add(lathe([(r*1.9,0),(r*1.9,.022),(r*1.3,.022),(r*1.3,.030),(0,.030)],12,30),STAHL,T(axes(*( (np.cross(q,X),np.cross(q,np.cross(q,X)),q) ),p).R,p-q*.006)); 
for i in range(3): x=.05+i*.12; kabel([(x,1.62,-.20-i*.05),(x-.05,1.40,-.24-i*.03),(x-.02,1.36,-.33),(x+.05,1.43,-.45),(x+.04,1.57,-.50)],.0055,FAR[i*2])
# aufgesprungene Abdeckung, hängt am Scharnier
g=Tafel(nz,T(np.stack([nrm([0,.25,1.]),nrm(np.cross(np.cross([0,.25,1.],[.35,1,0]),[0,.25,1.])),nrm(np.cross([0,.25,1.],np.cross(np.cross([0,.25,1.],[.35,1,0]),[0,.25,1.])))],1),(-.18,1.585,-.62)),.20,.17,(60,62,65)); g.text(.10,.05,'ABDECKUNG 14',.009); g.text(.10,.09,'NUR BEI STROMLOS ÖFFNEN',.0052,(225,170,40))
# Sauerstoffschlauch an der Konsole, Feuerlöscher, Taschen
kabel([(.10,.50,.62),(.05,.60,.70),(-.02,.62,.80),(.02,.50,.90),(.10,.40,.98)],.017,mat((.10,.11,.12),0,.6,1)); 
fl=T(axes(X,-Z,Y,(0,0,0)).R,(-.20,.50,-.95)); nz.add(lathe([(.0,0),(.045,0),(.052,.008),(.052,.27),(.046,.30),(.026,.325),(.018,.330),(.018,.352)],30,40),ROT,fl); nz.add(rbox(.030,.09,.022,.006,2),SCHWARZ,fl.off(0,.02,.365)); [nz.add(lathe([(.0545,h),(.0545,h+.022),(.053,h+.022)],30),STAHL,fl) for h in(.06,.20)]; kabel([(-.20,.862,-.93),(-.17,.88,-.88),(-.12,.80,-.87),(-.125,.66,-.885)],.007,GUMMI)
for x,m in((-.62,STOFF),(-1.17,mat((.06,.10,.18),0,.9,2))): nz.add(rbox(.30,.24,.10,.035,4),m,T(None,(x,.60,-.965))); nz.add(rbox(.31,.07,.105,.02,3),m,T(None,(x,.695,-.96))); [nz.add(rbox(.03,.06,.008,.002,1),GURT,T(None,(x+d,.655,-.905))) for d in(-.09,.09)]
g=Tafel(nz,T(np.stack([X,Y,Z],1),(-.70,.64,-.9135)),.16,.085,(220,220,214),.006,.001,False); g.text(.095,.042,'ERSTE HILFE',.0125,(30,30,32)); a,b=g.px(.026,.042); DF.rectangle([a-26,b-9,a+26,b+9],fill=(196,28,20)); DF.rectangle([a-9,b-26,a+9,b+26],fill=(196,28,20))
# Splitter der Scheibe und Kleinteile auf Pult und Boden
GL=mat((.30,.36,.38),0,.05,6)
for i in range(150):
    if i<95: z=RN2.uniform(-.95,.95); x=RN2.uniform(.86,1.30); y=np.interp(x,[.80,.90,1.05,1.25,1.42],[.845,.865,.8635,.8435,.802]); c=np.array([x-WR(z),y+.002,z])
    else: c=np.array([RN2.uniform(-.5,.55),.004,RN2.uniform(-.36,.36)*(1 if RN2.rand()<.6 else 2)])
    r=.004+.013*RN2.rand()**2.2; a=np.sort(RN2.rand(RN2.randint(3,6)))*6.28; o=np.stack([np.cos(a)*r*(.5+RN2.rand(len(a))),np.sin(a)*r*(.5+RN2.rand(len(a)))],1)
    if len(o)<3: continue
    nz.add(ringe([_zz for _zz in (np.concatenate([o,np.zeros((len(o),1))],1),np.concatenate([o,np.full((len(o),1),.003)],1))],10,(0,0,1)),GL,T(ry(RN2.rand()*6)@rx(-PI/2+RN2.randn()*.16),c))
# Bordbuch auf dem Boden
g=Tafel(nz,T(np.stack([nrm([-.3,0,.95]),nrm([.95,0,.3]),Y],1),(.20,.022,.02)),.15,.21,(206,202,190),.004,.018,False); g.text(.075,.03,'BORDBUCH AX-07',.012,(170,60,20)); [g.text(.075,.06+k*.016,t,.0068,(50,50,52)) for k,t in enumerate(['NOTLANDUNG','1  GURTE FEST','2  TRIEBWERKE AUS','3  TREIBSTOFF AUS','4  FUNKBAKE EIN','5  LUKE SPRENGEN','6  ABSTAND 100 m'])]
# Lichtleisten (Notlicht) unter dem Blendschutz und am Boden
for i in range(5): z=(i-2)*SP; t=ps(z,.34,-.010,vor=.028); nz.add(rbox(.30,.005,.005,.002,1),LAMPE((.72,.88,1.0),.55),t.off(.17,.004,0)); J['lampen'].append(t.at(.17,0,.01).tolist())
for s in(1,-1): nz.add(rbox(1.2,.008,.008,.003,1,.1),LAMPE((.35,1.0,.45),.30),T(None,(-.55,.012,s*.33)))
# Warnleuchte
wl=T(axes(X,Z*-1,-Y,(0,0,0)).R,(-.02,1.632,-.40)); 
WLP=(-.10,1.50,-.62); 
if __name__=='__main__':
    P,N,U,C,M,K,F=nz.fertig(); J['schrift']=_schr; print('Ecken',len(P),'Dreiecke',len(F)); np.savez('pit.npz',P=P,N=N,U=U,C=C,M=M,K=K,F=F); json.dump(J,open('lage.json','w')); json.dump(_gr,open('gross.json','w')); ablegen('.')
