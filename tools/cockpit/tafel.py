"""Bedientafeln: Beschriftung (Bild) und Bedienteile (Netz) aus derselben Anordnung"""
from geo import *
from geo import _z
import cv2
from PIL import Image, ImageDraw, ImageFont
FD='/home/claude/fg-repo/assets/fonts/'; import glob
def _f(*k): return [f for f in sorted(glob.glob(FD+'*')) if all(q in f for q in k) and f.endswith(('ttf','otf'))]
CHK=(_f('hakra','old') or _f('hakra'))[0]; CHM=(_f('hakra','edium') or _f('hakra','egular') or [CHK])[0]
S=1700.; W,H=4096,4096; RN=np.random.RandomState(7)
farbe=Image.new('RGB',(W,H),(58,60,63)); hoehe=Image.new('L',(W,H),128); DF=ImageDraw.Draw(farbe); DH=ImageDraw.Draw(hoehe)
_x=8;_y=8;_h=0; _fc={}
def font(px,b=True):
    k=(int(px),b)
    if k not in _fc: _fc[k]=ImageFont.truetype(CHK if b else CHM,max(6,int(px)))
    return _fc[k]
def platz(w,h):
    global _x,_y,_h
    pw,ph=int(math.ceil(w*S)),int(math.ceil(h*S))
    if _x+pw+8>W: _x=8;_y+=_h+8;_h=0
    if _y+ph+8>H: raise SystemExit('Bild voll %d %d'%(_y,ph))
    r=(_x,_y); _x+=pw+8; _h=max(_h,ph); return r
# Werkstoffe: r,g,b (linear), Metall, Rauheit, Art, Leuchten   Art: 0 Lack 1 Gummi/Leder 2 Stoff 3 Bildtafel 4 blankes Metall 5 Leuchte 6 Glas dunkel 7 Polster
def mat(c,me=0.,ro=.5,art=0,le=0.): return (c[0],c[1],c[2],me,ro,art,le)
KOHLE=mat((.030,.032,.036),0,.55); GRAU=mat((.115,.120,.125),0,.50); HELL=mat((.36,.365,.355),0,.48); MITTE=mat((.19,.195,.20),0,.5); GUMMI=mat((.016,.016,.018),0,.78,1); LEDER=mat((.035,.034,.036),0,.62,1)
STOFF=mat((.34,.325,.29),0,.92,2); GURT=mat((.42,.36,.20),0,.85,2); POLST=mat((.40,.39,.36),0,.9,7); STAHL=mat((.56,.57,.58),1,.30,4); DUNKELST=mat((.20,.20,.21),1,.42,4); MESS=mat((.60,.46,.22),1,.35,4)
ROT=mat((.55,.018,.012),0,.38); ORANGE=mat((.62,.135,.012),0,.42); GELB=mat((.70,.42,.03),0,.45); WEISS=mat((.62,.62,.60),0,.45); SCHWARZ=mat((.012,.012,.013),0,.40); BLAU=mat((.03,.10,.30),0,.45); TAFEL=mat((1,1,1),0,.50,3); GRUEN=mat((.05,.22,.07),0,.45)
def LAMPE(c,e): return mat(c,0,.3,5,e)
L_ROT=LAMPE((1.0,.07,.03),1.); L_ROTB=LAMPE((1.0,.07,.03),.5); L_GELB=LAMPE((1.0,.42,.05),.72); L_WEISS=LAMPE((.85,.92,1.0),.30); L_CYAN=LAMPE((.25,.85,1.0),.42); L_GRUEN=LAMPE((.25,1.0,.35),.42); AUS_=mat((.10,.095,.085),0,.28)
G=(58,60,63)
sys_=__import__('sys'); sys_.path.append('/home/claude/ship2'); import schrift as _sch
_ZUG=Image.fromarray((_sch.zug(2)[:int(512*.82)]*255).astype(np.uint8)); _EMB=Image.fromarray((_sch.emblem(3)*255).astype(np.uint8))
def marke(t,u,v,w):
    """goldener Schriftzug mit Welle, erhaben: Bild plus Goldton"""
    b=int(w*S); z=_ZUG.resize((b,int(b*_ZUG.height/_ZUG.width)),Image.LANCZOS); x,y=t.px(u,v); p=(int(x-b/2),int(y-z.height/2)); g=np.zeros((z.height,b,3),np.uint8); k=np.linspace(0,1,z.height)[:,None]; g[:]=(np.array([[236,196,120]])*(1-k)+np.array([[176,122,52]])*k)[:,None,:]; farbe.paste(Image.fromarray(g),p,z); hoehe.paste(170,(p[0],p[1],p[0]+b,p[1]+z.height),z)
def emblem(nz,t,d):
    """rundes Abzeichen"""
    p=platz(d,d); b=int(d*S); e=_EMB.resize((b,b),Image.LANCZOS); farbe.paste(e,p,e); o=np.array([(math.cos(a)*d/2,math.sin(a)*d/2) for a in np.linspace(0,2*PI,48,endpoint=False)]); m=ringe([_z(o*.99,-.004),_z(o*.99,.003),_z(o*.965,.0045)],kappe=(0,0,1)); v,n,uv,f=m; uv=np.stack([(p[0]+(v[:,0]/d+.5)*b)/W,(p[1]+(.5-v[:,1]/d)*b)/H],1); nz.add((v,n,uv,f),TAFEL,t)
class Tafel:
    """Ebene Tafel: Ursprung oben links, u nach rechts, v nach unten (m), Vorderseite +n"""
    def __init__(s,netz,t,w,h,ton=(58,60,63),r=.006,d=.004,schrauben=True):
        s.nz=netz; s.t=t; s.w=w; s.h=h; s.p=platz(w,h); x,y=s.p; DF.rectangle([x-3,y-3,x+w*S+3,y+h*S+3],fill=ton); s.ton=ton
        m=platte(w,h,d,r,.0012); v,n,uv,f=m; v=v+[w/2,-h/2,0]; uv=np.stack([(x+v[:,0]*S)/W,(y-v[:,1]*S)/H],1); netz.add((v,n,uv,f),TAFEL,t.off(0,0,-d)); 
        # Lichtpunkte fein genug: Fläche zusätzlich unterteilt
        k=max(2,int(w/.03));l=max(2,int(h/.03)); us=np.linspace(.004,w-.004,k+1);vs=np.linspace(.004,h-.004,l+1); a,b=np.meshgrid(us,vs,indexing='ij'); V=np.stack([a,-b,np.full(a.shape,.0002)],-1).reshape(-1,3); i,j=np.mgrid[0:k,0:l]; A=(i*(l+1)+j).ravel(); F=np.concatenate([np.stack([A,A+1,A+l+2],1),np.stack([A,A+l+2,A+l+1],1)]); netz.add((V,np.tile([0,0,1.],(len(V),1)),np.stack([(x+V[:,0]*S)/W,(y-V[:,1]*S)/H],1),F),TAFEL,t)
        if schrauben:
            for u in(.007,w-.007):
                for vv in(.007,h-.007): s.schraube(u,vv)
    def px(s,u,v): return s.p[0]+u*S,s.p[1]+v*S
    def schraube(s,u,v,r=.0036):
        x,y=s.px(u,v); q=r*S; DF.ellipse([x-q,y-q,x+q,y+q],fill=(120,121,122)); DH.ellipse([x-q*1.25,y-q*1.25,x+q*1.25,y+q*1.25],fill=70); DH.ellipse([x-q,y-q,x+q,y+q],fill=150); a=RN.rand()*PI; c,z=math.cos(a)*q*.8,math.sin(a)*q*.8; DF.line([x-c,y-z,x+c,y+z],fill=(30,30,32),width=max(2,int(q*.35))); DH.line([x-c,y-z,x+c,y+z],fill=60,width=max(2,int(q*.35)))
    def text(s,u,v,t,gr=.0052,c=(214,214,206),a='mm',b=True):
        DF.text(s.px(u,v),t,font=font(gr*S*1.35,b),fill=c,anchor=a)
    def feld(s,u,v,w,h,titel=None,ton=None,linie=(150,151,147)):
        x,y=s.px(u,v); X,Y=s.px(u+w,v+h)
        if ton: DF.rounded_rectangle([x,y,X,Y],6,fill=ton)
        DF.rounded_rectangle([x,y,X,Y],8,outline=linie,width=2)
        if titel: q=font(.0050*S*1.35).getlength(titel); m=(x+X)/2; DF.rectangle([m-q/2-6,y-6,m+q/2+6,y+6],fill=ton or s.ton); DF.text((m,y),titel,font=font(.0050*S*1.35),fill=(222,222,214),anchor='mm')
    def loch(s,u,v,r): x,y=s.px(u,v); q=r*S; DF.ellipse([x-q,y-q,x+q,y+q],fill=(16,16,17)); DH.ellipse([x-q,y-q,x+q,y+q],fill=50)
    def st(s,u,v,z=0.,R=None): return s.t.off(u,-v,z,R)
    # ---------------- Bedienteile
    def kipp(s,u,v,oben=True,t=None,schutz=None,g=1.,unten=None):
        n=s.nz; n.add(lathe([(.0072*g,0),(.0072*g,.0022*g),(.0062*g,.003*g),(.0050*g,.003*g),(.0050*g,.0058*g),(.0040*g,.0064*g),(.0026*g,.0064*g)],12,30),STAHL,s.st(u,v)); a=(-1 if oben else 1)*.42+RN.randn()*.03
        n.add(lathe([(.0018*g,0),(.0020*g,.006*g),(.0033*g,.0195*g),(.0031*g,.0215*g),(.0020*g,.0232*g),(0,.0236*g)],12,70),STAHL,s.st(u,v,.004*g,rx(a)@rz(.3)))
        if schutz is not None: # Klappe
            c=ROT if schutz==1 else GELB; o=RN.rand()<.3; n.add(rbox(.019*g,.040*g,.017*g,.003,1),c,s.st(u,v-(.034*g if o else .003),.026*g if o else .0165*g,rx(-1.75 if o else 0.))); n.add(rbox(.021*g,.006*g,.008*g,.002,1),SCHWARZ,s.st(u,v-.0225*g,.004*g))
        if t: s.text(u,v-.0185*g,t,.0042)
        if unten: s.text(u,v+.0185*g,unten,.0036,(176,177,172))
    def buegel(s,u,v,h=.030,z=.021):
        p=[(0,-h/2,0),(0,-h/2,z*.7),(0,-h/2+z*.3,z),(0,h/2-z*.3,z),(0,h/2,z*.7),(0,h/2,0)]; s.nz.add(sweep(cr(p,3),.0017,(1,0,0),deckel=False),STAHL,s.st(u,v))
    def dreh(s,u,v,r=.011,a=0.,t=None,n=8,stufen=None):
        z=s.nz; z.add(lathe([(r*1.25,0),(r*1.25,.0025),(r*1.12,.004),(r,.004),(r*.93,.0165),(r*.84,.0185),(0,.0185)],22,40),SCHWARZ,s.st(u,v)); z.add(rbox(r*.42,r*1.75,.006,.0012,1),SCHWARZ,s.st(u,v,.0205,rz(a))); z.add(rbox(.0016,r*.75,.0012,.0003,1),WEISS,s.st(u,v,.0238,rz(a)).off(0,r*.42,0))
        for k in range(n):
            q=-2.35+4.7*k/(n-1); c,d=math.sin(q),-math.cos(q); x,y=s.px(u+c*r*1.42,v+d*r*1.42); X,Y=s.px(u+c*r*1.72,v+d*r*1.72); DF.line([x,y,X,Y],fill=(205,205,198),width=2)
            if stufen and k<len(stufen): s.text(u+c*r*2.15,v+d*r*2.15,stufen[k],.0032)
        if t: s.text(u,v-r*2.05,t,.0042)
    def taste(s,u,v,w=.016,h=.013,m=None,t=None,d=.0055,oben=None):
        s.nz.add(rbox(w,h,d*2,.0018,1),m or MITTE,s.st(u,v)); x,y=s.px(u-w/2,v-h/2);X,Y=s.px(u+w/2,v+h/2); DF.rectangle([x-3,y-3,X+3,Y+3],fill=(20,20,21)); DH.rectangle([x-3,y-3,X+3,Y+3],fill=60)
        if t: s.text(u,v+h/2+.0055,t,.0034)
        if oben: s.text(u,v-h/2-.0055,oben,.0036)
    def sicher(s,u,v,raus=False,t=None):
        z=s.nz; z.add(lathe([(.0068,0),(.0068,.002),(.0058,.0032),(.0044,.0032)],14,30),DUNKELST,s.st(u,v)); q=.0075 if raus else 0.
        if raus: z.add(cyl(.0034,.012,12,.0003),WEISS,s.st(u,v))
        z.add(cyl(.0046,.0085,14,.0012),SCHWARZ,s.st(u,v,.0025+q))
        if t: s.text(u,v+.0115,t,.0030,(190,190,184))
    def uhr(s,u,v,r,skala,zeig,einheit,tt,rot=(.8,1.)):
        """Zeigerinstrument"""
        x,y=s.px(u,v); q=r*S; DF.ellipse([x-q,y-q,x+q,y+q],fill=(9,9,10))
        A=lambda f:(-2.3+4.6*f)
        for a,b,c in((.0,.55,(60,150,70)),(.55,rot[0],(200,160,40)),(rot[0],rot[1],(205,40,28))): DF.arc([x-q*.88,y-q*.88,x+q*.88,y+q*.88],math.degrees(A(a))-90,math.degrees(A(b))-90,fill=c,width=int(q*.06))
        for k in range(41):
            f=k/40; c,d=math.sin(A(f)),-math.cos(A(f)); l=.72 if k%8==0 else .79; DF.line([x+c*q*.86,y+d*q*.86,x+c*q*l,y+d*q*l],fill=(225,225,215),width=3 if k%8==0 else 2)
            if k%8==0: DF.text((x+c*q*.55,y+d*q*.55),str(skala[k//8]),font=font(r*S*.24),fill=(225,225,215),anchor='mm')
        DF.text((x,y+q*.36),einheit,font=font(r*S*.17),fill=(190,190,180),anchor='mm'); DF.text((x,y-q*.26),tt,font=font(r*S*.17),fill=(190,190,180),anchor='mm')
        z=s.nz; z.add(lathe([(r*1.16,0),(r*1.16,.004),(r*1.10,.0062),(r*1.02,.0062),(r*.98,.0012)],36,35),SCHWARZ,s.st(u,v)); a=-A(zeig); z.add(rbox(r*.055,r*.95,.0008,.0003,1),mat((.8,.25,.05),0,.4),s.st(u,v,.0022,rz(a)).off(0,r*.30,0)); z.add(cyl(r*.13,.003,14),SCHWARZ,s.st(u,v,.001))
        for k in range(4): b=PI/4+k*PI/2; z.add(lathe([(.0028,0),(.0028,.001),(.002,.0016),(0,.0016)],8),DUNKELST,s.st(u+math.cos(b)*r*1.30,v+math.sin(b)*r*1.30))
def ablegen(ordner):
    c=np.asarray(farbe,np.float32); rs=np.random.RandomState(3)
    # Gebrauch: feine Körnung, Kratzer, Fingerspuren
    g=cv2.GaussianBlur(rs.randn(H,W).astype(np.float32),(0,0),.8)*2.2; w=cv2.resize(cv2.GaussianBlur(rs.randn(H//16,W//16).astype(np.float32),(0,0),3),(W,H),interpolation=cv2.INTER_CUBIC); w/=w.std(); kr=np.zeros((H,W),np.uint8)
    for _ in range(2600): x,y=rs.randint(0,W),rs.randint(0,H); a=rs.rand()*6.28; l=rs.exponential(30)+6; cv2.line(kr,(x,y),(int(x+math.cos(a)*l),int(y+math.sin(a)*l)),int(rs.randint(20,90)),1,cv2.LINE_AA)
    c=c*(1+.035*w)[...,None]+g[...,None]+kr[...,None]*.22; cv2.imwrite(ordner+'/tafeln.png',np.clip(c,0,255).astype(np.uint8)[...,::-1]); hh=np.asarray(hoehe,np.float32); hh=cv2.GaussianBlur(hh,(0,0),1.0)+cv2.GaussianBlur(g,(0,0),1.)*1.6-kr*.15; cv2.imwrite(ordner+'/tafeln_hoehe.png',np.clip(hh,0,255).astype(np.uint8)); print('Bild belegt bis',_y+_h)
