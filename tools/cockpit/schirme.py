"""Fünf Bildschirme des Cockpits (Notbetrieb) und die geborstene Scheibe zeichnen"""
from tafel import CHK,CHM
import numpy as np,cv2,math
from PIL import Image,ImageDraw,ImageFont,ImageFilter
B,H=1160,816; K=2; R=np.random.RandomState(5); PI=math.pi
CY=(70,215,255);WS=(228,236,240);AM=(255,170,40);RO=(255,52,36);GR=(80,240,120);GU=(120,136,146);MA=(255,90,220);DU=(26,36,42)
ff={}
def F(g,b=True):
    if (g,b) not in ff: ff[g,b]=ImageFont.truetype(CHK if b else CHM,int(g*K))
    return ff[g,b]
class Bild:
    def __init__(s,titel,rechts,farbe=CY,grund=(4,7,9)):
        s.i=Image.new('RGB',(B*K,H*K),grund); s.d=ImageDraw.Draw(s.i); s.r((0,0,B,54),(12,20,25)); s.t((22,27),titel,26,farbe,'lm'); s.t((B-22,27),rechts,20,WS,'rm'); s.l([(0,54),(B,54)],farbe,2)
    def r(s,b,f=None,o=None,w=1,rd=0): s.d.rounded_rectangle([q*K for q in b],rd*K,fill=f,outline=o,width=int(w*K))
    def l(s,p,f,w=1.5): s.d.line([(x*K,y*K) for x,y in p],fill=f,width=max(1,int(w*K)),joint='curve')
    def t(s,p,t,g,f=WS,a='lt',b=True): s.d.text((p[0]*K,p[1]*K),t,font=F(g,b),fill=f,anchor=a)
    def e(s,x,y,r,f=None,o=None,w=1.5): s.d.ellipse([(x-r)*K,(y-r)*K,(x+r)*K,(y+r)*K],fill=f,outline=o,width=max(1,int(w*K)))
    def bo(s,x,y,r,a,b,f,w): s.d.arc([(x-r)*K,(y-r)*K,(x+r)*K,(y+r)*K],a,b,fill=f,width=int(w*K))
    def fertig(s): return s.i.resize((B,H),Image.LANCZOS)
def antrieb():
    b=Bild('ANTRIEB','T+ 41:12:07',AM)
    for i in range(3):
        x=205+i*250; b.bo(x,190,92,140,400,(40,48,52),14); b.bo(x,190,92,140,146,RO,14); b.bo(x,190,104,340,400,RO,4)
        for k in range(11): a=math.radians(140+26*k); b.l([(x+math.cos(a)*78,190+math.sin(a)*78),(x+math.cos(a)*68,190+math.sin(a)*68)],GU,2)
        a=math.radians(143); b.l([(x,190),(x+math.cos(a)*74,190+math.sin(a)*74)],WS,4); b.e(x,190,7,WS); b.r((x-52,214,x+52,252),(8,10,12),RO,2,3); b.t((x,233),'0.0 %',24,RO,'mm'); b.t((x,284),'TRIEBWERK %d'%(i+1),20,WS,'mm'); b.r((x-60,300,x+60,330),RO,None,0,3); b.t((x,315),'AUSFALL',20,(10,2,2),'mm')
    for i,(n,v,c) in enumerate([('LOX',.08,RO),('CH4',.12,RO),('HELIUM',.41,AM),('RCS',.23,AM)]):
        x=92+i*150; b.r((x,376,x+84,716),(9,13,16),GU,2,5); h=336*v; b.r((x+3,714-h,x+81,714),c,None,0,3)
        for k in range(1,10): b.l([(x,376+34*k),(x+(18 if k%5==0 else 10),376+34*k)],GU,2)
        b.t((x+42,742),n,20,WS,'mm'); b.t((x+42,768),'%d %%'%(v*100),22,c,'mm')
    b.r((690,376,1138,780),(7,11,14),GU,2,6); b.t((706,388),'LEITUNGEN',18,GU)
    for y,c in((450,RO),(530,RO),(610,AM)): b.l([(730,y),(860,y),(900,y+30),(1040,y+30),(1040,690)],c,4); b.e(800,y,15,(7,11,14),c,3); b.l([(790,y-10),(810,y+10)],c,3); b.l([(790,y+10),(810,y-10)],c,3); b.r((930,y+16,968,y+44),(7,11,14),c,3,2)
    b.t((1040,712),'BRENNKAMMER',18,WS,'mm'); b.t((706,742),'LECK  SEKTION 4  ·  VENTILE ZU',20,RO); b.r((890,96,1138,344),(22,5,4),RO,2,6); b.t((1014,130),'HAUPTALARM',26,RO,'mm'); [b.t((906,164+k*34),t,20,c) for k,(t,c) in enumerate([('SCHUB       0 kN',RO),('ISP            ---',GU),('TEMP    612 °C',AM),('DRUCK    0.0 MPa',RO),('ZÜNDUNG GESPERRT',AM)])]; return b.fertig()
def nav():
    b=Bild('NAVIGATION','POSITION UNBEKANNT',CY); w,h=760,700; n=np.zeros((h,w),np.float32)
    for s,a in((90,1),(42,.5),(20,.25),(9,.1)): q=cv2.GaussianBlur(R.randn(h,w).astype(np.float32),(0,0),s); n+=a*q/q.std()
    yy,xx=np.mgrid[0:h,0:w]; n+=1.1*np.hypot((xx-380)/380,(yy-370)/370); im=np.zeros((h,w,3),np.float32); f=(n-n.min())/(n.max()-n.min()); im[:]=np.stack([f*14+4,f*34+12,f*38+16],-1); gy,gx=np.gradient(n); sh=np.clip(.5+(gx-gy)*22,.35,1.6); im*=sh[...,None]
    for k in range(18): m=np.abs(((n*4.2)%1)-.5)>.47; 
    im[m]=im[m]*.4+np.array([40,150,160])*.6; im=cv2.GaussianBlur(im,(0,0),.6); wa=n<n.min()+.9; im[wa]=im[wa]*.3+np.array([8,40,86]); b.i.paste(Image.fromarray(np.clip(im,0,255).astype(np.uint8)).resize((w*K,h*K),Image.BICUBIC),(24*K,84*K)); b.r((24,84,784,784),None,GU,2)
    for k in range(1,8): b.l([(24+95*k,84),(24+95*k,784)],(30,70,80),1); b.l([(24,84+100*k-12),(784,84+100*k-12)],(30,70,80),1)
    P=[(40,170),(150,215),(260,275),(350,350),(405,440)]; [b.l([P[i],P[i+1]],MA,4) for i in range(4)]; x,y=405,440
    for r in(28,62,110): b.e(x,y,r,None,RO,2)
    b.l([(x-130,y),(x-40,y)],RO,2);b.l([(x+40,y),(x+130,y)],RO,2); b.l([(x,y-130),(x,y-40)],RO,2);b.l([(x,y+40),(x,y+130)],RO,2); b.e(x,y,8,RO); b.t((x+44,y-58),'AX-07  NOTLANDUNG',22,WS); b.t((560,250),'GEBIRGE',18,GU); b.t((130,600),'WALD',18,GU)
    for k,(n_,v,c) in enumerate([('BREITE','--° --\' --"',RO),('LÄNGE','--° --\' --"',RO),('HÖHE','412 m',WS),('KURS','087°',WS),('NEIGUNG','13.6° R',AM),('SCHWERE','0.94 g',WS)]): b.t((812,100+k*66),n_,18,GU); b.t((812,122+k*66),v,30,c)
    b.r((806,516,1138,784),(20,8,4),AM,2,6); [b.t((822,532+k*40),t,21,c) for k,(t,c) in enumerate([('GPS        KEIN SIGNAL',RO),('STERNPEILUNG  FEHLER',RO),('RELAIS     KEIN KONTAKT',RO),('FUNKBAKE   SENDET',GR),('KARTE    LIDAR  38 %',AM),('ERDE         4.2 LJ',WS)])]; return b.fertig()
def lage():
    b=Bild('FLUGLAGE','NOTBETRIEB',AM); cx,cy,r=500,420,300; im=Image.new('RGB',(1400*K,1400*K),(30,92,170)); d=ImageDraw.Draw(im); d.rectangle([0,700*K,1400*K,1400*K],fill=(104,64,30)); d.line([0,700*K,1400*K,700*K],fill=WS,width=4*K)
    for g in range(-60,61,5):
        if g==0: continue
        y=700-g*9; w=90 if g%10==0 else 45; d.line([(700-w)*K,y*K,(700+w)*K,y*K],fill=WS,width=3*K)
        if g%10==0: [d.text(((700+s*(w+32))*K,y*K),str(abs(g)),font=F(24),fill=WS,anchor='mm') for s in(-1,1)]
    # Schiff liegt 13.6° nach rechts und 5.7° mit der Nase nach unten: Horizont kippt nach links und steht über der Mitte
    im=im.rotate(13.6,Image.BICUBIC,center=(700*K,751*K)).crop(((700-300)*K,(751-330)*K,(700+300)*K,(751+330)*K)); b.i.paste(im,((cx-300)*K,(cy-330)*K)); b.r((cx-300,cy-330,cx+300,cy+330),None,GU,3)
    for s in(-1,1): b.l([(cx+s*170,cy),(cx+s*70,cy),(cx+s*70,cy+26)],(255,220,40),8)
    b.r((cx-6,cy-6,cx+6,cy+6),(255,220,40)); b.bo(cx,cy,280,215,325,WS,3)
    for a in(-60,-45,-30,-20,-10,0,10,20,30,45,60): q=math.radians(a-90); b.l([(cx+math.cos(q)*280,cy+math.sin(q)*280),(cx+math.cos(q)*(300 if a%30==0 else 292),cy+math.sin(q)*(300 if a%30==0 else 292))],WS,3)
    q=math.radians(-90-13.6); zx,zy=cx+math.cos(q)*274,cy+math.sin(q)*274; ux,uy=math.cos(q),math.sin(q); b.d.polygon([(int(px*K),int(py*K)) for px,py in((zx,zy),(zx-ux*26-uy*15,zy-uy*26+ux*15),(zx-ux*26+uy*15,zy-uy*26-ux*15))],fill=(255,220,40))
    for x,tt,v,st,c in((60,'km/h',0,20,RO),(850,'m',412,20,WS)):
        b.r((x,90,x+120,750),(14,20,24),GU,2); 
        for k in range(-8,9):
            y=cy-k*40; z=(round(v/st)+k)*st
            if 100<y<740 and z>=0: b.l([(x+(96 if x<400 else 0),y),(x+(120 if x<400 else 24),y)],WS,2); b.t((x+(86 if x<400 else 34),y),str(z),22,WS,'rm' if x<400 else 'lm')
        b.r((x-6,cy-28,x+126,cy+28),(6,8,9),c,3,3); b.t((x+60,cy),str(v),36,c,'mm'); b.t((x+60,772),tt,20,GU,'mm')
    b.r((1000,90,1138,750),(9,13,16),GU,2,5); b.t((1069,112),'STATUS',20,GU,'mm'); [ (b.r((1010,136+k*66,1128,190+k*66),(40,6,4) if c==RO else (34,22,4) if c==AM else (6,30,14),c,2,4), b.t((1069,163+k*66),t,19,c,'mm')) for k,(t,c) in enumerate([('HYDR A',RO),('HYDR B',RO),('RCS',AM),('AUTOPILOT',RO),('FAHRWERK',RO),('SITZ',GR),('FUNKBAKE',GR),('NOTSTROM',AM)])]; b.r((330,96,670,138),RO,None,0,4); b.t((500,117),'BODENKONTAKT',28,(12,2,2),'mm'); b.r((360,700,640,742),(6,8,9),WS,2,3); b.t((500,721),'KURS 087°',26,WS,'mm'); return b.fertig()
def warn():
    b=Bild('WARNUNGEN','14 AKTIV',RO,(9,3,3)); L=[('HÜLLENBRUCH SEKTION 4','DRUCKSCHOTT ZU',RO),('TRIEBWERK 1  AUSFALL','',RO),('TRIEBWERK 2  AUSFALL','',RO),('TRIEBWERK 3  FEUER','LÖSCHER 1 LEER',RO),('HYDRAULIK A  DRUCK 0','LEITUNG GERISSEN',RO),('HYDRAULIK B  DRUCK 0','',RO),('BRENNSTOFFZELLE 1 2 3','GETRENNT',RO),('HITZESCHILD BESCHÄDIGT','612 KACHELN FEHLEN',AM),('NOTSTROM  11 %','NOCH 00:38',AM),('SAUERSTOFF  18 %','NOCH 02:10',AM),('FUNK  KEIN KONTAKT','',AM),('LUKE VERKLEMMT','NOTAUSSTIEG BENUTZEN',RO)]
    for k,(a,c_,c) in enumerate(L):
        y=70+k*58; 
        if k in(0,3): b.r((16,y,B-16,y+52),c,None,0,4); f=(16,3,2)
        else: b.r((16,y,B-16,y+52),(26,7,6) if c==RO else (28,18,4),None,0,4); b.r((16,y,26,y+52),c); f=c
        b.l([(52,y+40),(66,y+13),(80,y+40),(52,y+40)],f,3); b.t((66,y+32),'!',16,f,'mm'); b.t((104,y+26),a,27,f,'lm'); b.t((B-130,y+26),c_,20,f if k in(0,3) else WS,'rm'); b.t((B-30,y+26),'41:%02d'%(R.randint(8,12)),19,f if k in(0,3) else GU,'rm')
    b.t((22,786),'SEITE 1 / 2',20,GU,'lm'); b.t((B-22,786),'QUITTIEREN  >  ENT',20,CY,'rm'); return b.fertig()
def leben():
    b=Bild('LEBENSERHALTUNG','PILOT 1',CY); b.r((22,74,B-22,250),(4,11,8),(30,80,50),2,6)
    for x in range(22,B-22,28): b.l([(x,74),(x,250)],(8,28,18),1)
    for y in range(74,250,22): b.l([(22,y),(B-22,y)],(8,28,18),1)
    p=[]; x=24
    while x<B-24:
        u=((x-24)%148)/148; y=0
        for m,s,a in((.18,.03,-12),(.29,.010,10),(.33,.012,-82),(.37,.012,26),(.58,.045,-20)): y+=a*math.exp(-((u-m)/s)**2)
        p.append((x,190+y+R.randn()*1.1)); x+=2
    b.l(p,GR,3); b.t((40,86),'PULS',18,GU); b.t((B-40,86),'118',44,AM,'rt')
    D=[('SAUERSTOFF',.18,'18 %',RO),('KOHLENDIOXID',.71,'3.1 kPa',AM),('KABINENDRUCK',.36,'36 kPa',RO),('TEMPERATUR',.44,'9 °C',AM),('ANZUG',.88,'DICHT',GR),('ANZUGLUFT',.62,'06:40 h',GR)]
    for k,(n,v,t,c) in enumerate(D): y=276+k*58; b.t((26,y+20),n,23,WS,'lm'); b.r((250,y+4,560,y+38),(10,15,18),GU,2,3); b.r((253,y+7,253+304*v,y+35),c,None,0,2); b.t((580,y+21),t,25,c,'lm')
    b.r((730,276,B-22,622),(5,9,11),GU,2,6); b.t((746,286),'KABINENDRUCK  kPa',18,GU); q=[(748+k*3.6,360+(0 if k<62 else min(190,(k-62)*7.5))+R.randn()*2.2) for k in range(106)]; b.l(q,RO,4)
    for k in range(5): b.l([(740,330+k*62),(B-32,330+k*62)],(24,34,40),1)
    b.t((974,344),'ABFALL 41:09',18,RO); b.r((22,646,B-22,794),(30,20,4),AM,2,6); b.t((44,672),'ATMOSPHÄRE AUSSEN',21,AM,'lm'); b.t((44,706),'N2 74 %   O2 22 %   Ar 2 %   CO2 0.9 %   STAUB HOCH',24,WS,'lm'); b.t((44,752),'> ATEMBAR – KABINE VERLASSEN, FEUERGEFAHR',26,GR,'lm'); return b.fertig()
A=Image.new('RGB',(B*2,H*3)); 
for k,f in enumerate((antrieb,nav,lage,warn,leben)): i=f(); g=i.filter(ImageFilter.GaussianBlur(9)); i=Image.fromarray(np.clip(np.asarray(i,np.float32)+np.asarray(g,np.float32)*.30,0,255).astype(np.uint8)); A.paste(i,((k%2)*B,(k//2)*H))
A.save('schirme.png'); print(A.size)
# ---------------------------------------------------------------- Risse im Glas: r = Bruchkante, g = Staub/Schlieren, b = Scherbennummer
W_,H_=3072,2048; ri=np.zeros((H_*2,W_*2),np.uint8); st=np.zeros((H_,W_),np.float32)
# jede der drei Scheiben (Pfosten bei u = .32 und .68) hat ihre eigenen Risse
for (zelle,x0,y0,n,L) in((1,.46,.56,32,860),(0,.66,.36,17,300),(3,.40,.60,25,620),(2,.62,.30,13,210),(4,.52,.48,21,430)):
    u0,u1,v0,v1=(zelle%3)/3,(zelle%3+1)/3,(zelle//3)/2,(zelle//3+1)/2; x0=u0+x0/3;y0=v0+y0/2
    c=np.array([x0*W_*2,y0*H_*2]); S_=[]; an=np.sort(R.rand(n))*2*PI; an=an*.5+np.arange(n)*2*PI/n*.5
    for k in range(n):
        a=an[k]; p=c.copy(); l=L*2*(.10+.95*R.rand()**2.2); P=[p.copy()]; s=0
        while s<l:
            d=10+R.rand()*26; a+=R.randn()*.075+(R.rand()<.07)*R.randn()*.5; p=p+np.array([math.cos(a),math.sin(a)])*d; P.append(p.copy()); s+=d
            if not(u0*W_*2+4<p[0]<u1*W_*2-4 and v0*H_*2+4<p[1]<v1*H_*2-4): break
        P=np.array(P); S_.append(P); m=len(P); he=.45+.55*R.rand()
        for i in range(m-1):
            t=1-i/m; cv2.line(ri,tuple(P[i].astype(int)),tuple(P[i+1].astype(int)),int((55+190*t*(.4+.6*R.rand()))*he),2 if t>.75 and he>.7 else 1,cv2.LINE_AA)
            if R.rand()<.045:
                b_=a+R.choice([-1,1])*(.3+R.rand()*.5); q=P[i].copy()
                for _ in range(R.randint(3,14)): q2=q+np.array([math.cos(b_),math.sin(b_)])*(10+R.rand()*20); b_+=R.randn()*.12; cv2.line(ri,tuple(q.astype(int)),tuple(q2.astype(int)),int((40+80*t)*he),1,cv2.LINE_AA); q=q2
    for k in range(n):
        A_,B_=S_[k],S_[(k+1)%n]; da=np.linalg.norm(A_-c,axis=1);db=np.linalg.norm(B_-c,axis=1); r_=8.
        while True:
            r_+=R.exponential(34*(1+r_/170)); rb=r_*(1+R.randn()*.16)
            if r_>da[-1] or rb>db[-1] or r_>L*1.1: break
            u=A_[np.argmin(abs(da-r_))];v=B_[np.argmin(abs(db-rb))]; mi=(u+v)/2+R.randn(2)*np.linalg.norm(u-v)*.09; h_=int((200*math.exp(-r_/260)+34)*(.4+.6*R.rand()))
            for q,w in((u,mi),(mi,v)): cv2.line(ri,tuple(q.astype(int)),tuple(w.astype(int)),h_,1,cv2.LINE_AA)
    for _ in range(420): a=R.rand()*2*PI; d=abs(R.randn())*34+3; q=c+np.array([math.cos(a),math.sin(a)])*d; b_=R.rand()*PI; e=R.rand()*13+3; cv2.line(ri,tuple((q-[math.cos(b_)*e,math.sin(b_)*e]).astype(int)),tuple((q+[math.cos(b_)*e,math.sin(b_)*e]).astype(int)),int(90+140*R.rand()),1,cv2.LINE_AA)
    yy,xx=np.mgrid[0:H_,0:W_]; rr=np.hypot(xx-c[0]/2,yy-c[1]/2); st+=np.exp(-(rr/20)**2)*.8+np.exp(-(rr/80)**2)*.20
ri=cv2.resize(ri,(W_,H_),interpolation=cv2.INTER_AREA).astype(np.float32)/255; _,num=cv2.connectedComponents((ri<.10).astype(np.uint8),connectivity=4); z=R.rand(num.max()+1); sh=cv2.medianBlur((z[num]*255).astype(np.uint8),5)
f=np.zeros((H_,W_),np.float32)
for s,a in((60,1),(18,.6),(5,.35)): q=cv2.GaussianBlur(R.randn(H_,W_).astype(np.float32),(0,0),s); f+=a*q/q.std()
g=np.clip(.30+.16*f+st*.8,0,1); wisch=cv2.GaussianBlur(R.randn(H_,W_).astype(np.float32),(0,0),sigmaX=60,sigmaY=1.6); g=np.clip(g+.05*wisch/wisch.std(),0,1); r=np.clip(ri*1.15+np.clip(st-.55,0,1)*(.5+.5*R.rand(H_,W_)),0,1)
cv2.imwrite('scheibe.png',np.dstack([sh,g*255,r*255]).astype(np.uint8)); print('Scherben',num.max())
