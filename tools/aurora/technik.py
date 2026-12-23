"""Triebwerke, Fahrwerk, Innenleben, Kabel, Trümmer – Farbe je Punkt (rgb + Metall), Rauheit in uv.x"""
from parts import *
import numpy as np, random
from asm import POSE, place
from sdf import outer, visor, fus, PchipInterpolator
GOLD=(1.0,.70,.32)
g2b=lambda p:Vector((p[0],-p[2],p[1])); b2g=lambda v:np.array([v[0],v[2],-v[1]])
rnd=random.Random(7)
class Set:
    def __init__(s): s.o=[]
    def add(s,o,col,metal=0.,rough=.5,fn=None,vary=.18):
        dg=bpy.context.evaluated_depsgraph_get(); e=o.evaluated_get(dg); me=bpy.data.meshes.new_from_object(e,depsgraph=dg); me.transform(o.matrix_world); bpy.data.objects.remove(o); me.materials.clear()
        n=len(me.vertices); C_=np.zeros((n,5))
        for i,v in enumerate(me.vertices):
            c=np.array(col,float); m,r=metal,rough
            if fn: c,m,r=fn(v.co,c,m,r)
            k=1+vary*(noise.noise(v.co*9)+.5*noise.noise(v.co*31)); C_[i]=[*(np.asarray(c)*k),m,min(max(r+.12*noise.noise(v.co*17),.05),1)]
        s.o.append((me,C_)); return me
    def arrays(s,sharp=38):
        V=[];F=[];N=[];C5=[];k=0
        for me,c in s.o:
            me.set_sharp_from_angle(angle=math.radians(sharp)); me.calc_loop_triangles(); co=np.array([v.co for v in me.vertices]); cn=np.array([x.vector for x in me.corner_normals]); 
            for t in me.loop_triangles: pass
            tv=np.array([t.vertices for t in me.loop_triangles]); tl=np.array([t.loops for t in me.loop_triangles]); n=len(tv)
            v=co[tv].reshape(-1,3); nn=cn[tl].reshape(-1,3); cc=c[tv].reshape(-1,5); key=np.round(np.concatenate([v*1e4,nn*50],1)).astype(np.int64); _,fi,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); V.append(v[fi]);N.append(nn[fi]);C5.append(cc[fi]);F.append(inv.reshape(-1,3)+k);k+=len(fi)
        F=np.concatenate(F); F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]; return dict(v=np.concatenate(V),n=np.concatenate(N),c=np.concatenate(C5),f=F)
STEEL=(.42,.41,.40); DARK=(.045,.046,.05)
def bell(S,at,ax,L=.46,r0=.058,r1=.162,ribs=72,dent=0.,soot=0.):
    """Glocke mit Kühlrohren, Spannringen und heißer Verfärbung; at/ax in Godot-Achsen"""
    a=g2b(at); ax=g2b(ax).normalized(); e1=ax.orthogonal().normalized(); e2=ax.cross(e1); nu=ribs*2; nv=18; V=[];F=[]
    rad=lambda t:r0+(r1-r0)*(1-(1-t)**2.1)**.92
    for lay in (0,1):
        for j in range(nv+1):
            t=j/nv
            for i in range(nu):
                an=2*PI*i/nu; r=rad(t)+(.0022*(i%2)*(1 if lay==0 else 0))-(0 if lay==0 else .007); 
                if dent: r*=1-dent*max(0,Sn(an+1.2))**3*t*t*(1+.4*Sn(an*5))
                V.append(a+ax*(t*L)+(e1*C(an)+e2*Sn(an))*r)
    m=(nv+1)*nu
    for lay in(0,1):
        for j in range(nv):
            for i in range(nu): k=(i+1)%nu; q=[lay*m+j*nu+i,lay*m+j*nu+k,lay*m+(j+1)*nu+k,lay*m+(j+1)*nu+i]; F.append(q if lay==1 else q[::-1])
    for i in range(nu): k=(i+1)%nu; F.append([nv*nu+i,nv*nu+k,m+nv*nu+k,m+nv*nu+i][::-1])
    o=obj('Glocke',V,F,None); o.data.set_sharp_from_angle(angle=math.radians(60))
    def col(p,c,mm,r):
        t=((p-a).dot(ax))/L; inn=((p-a)-ax*((p-a).dot(ax))).length<rad(min(max(t,0),1))-.004; h=max(0,1-abs(t-.55)/.5); c=np.array((.26,.25,.245))*(1-h*.35)+np.array([.16,.10,.06])*h*.30+np.array([.06,.07,.20])*max(0,1-abs(t-.88)/.20)*.55
        if inn: c=np.array([.075,.068,.062])*(1.2-t*.5)
        return c*(1-soot*.72),.92 if not inn else .5,(.34 if not inn else .62)+soot*.25
    S.add(o,STEEL,.9,.35,col)
    for t in (.10,.22,.36,.52,.70,.88): S.add(tube('Band',[a+ax*(t*L)+(e1*C(q)+e2*Sn(q))*(rad(t)*(1-dent*max(0,Sn(q+1.2))**3*t*t*(1+.4*Sn(q*5)))+.0045) for q in [2*PI*i/48 for i in range(49)]],.0046,None,1,6),(.30,.29,.28),.9,.4)
    t=1.; S.add(tube('Sammler',[a+ax*L+(e1*C(q)+e2*Sn(q))*(rad(1)*(1-dent*max(0,Sn(q+1.2))**3*(1+.4*Sn(q*5)))+.002) for q in [2*PI*i/64 for i in range(65)]],.0085,None,1,8),(.36,.33,.30),.9,.35)
    if soot<.3 and L>.3: S.add(lathe('Goldring',[(rad(.06)+.004,L*.030),(rad(.06)+.016,L*.036),(rad(.06)+.018,L*.060),(rad(.06)+.016,L*.084),(rad(.06)+.004,L*.090)],None,a,ax,56),GOLD,1.,.22,None,.04)
    # Brennkammer, Pumpen, Leitungen
    S.add(lathe('Kammer',[(0,-.12),(.045,-.118),(.066,-.10),(.070,-.05),(.060,-.015),(.052,0.),(.056,.01)],None,a,ax,40),(.34,.33,.33),.9,.38)
    for k in range(5):
        q=2*PI*k/5+.4; d=e1*C(q)+e2*Sn(q); d2=e1*C(q+.7)+e2*Sn(q+.7); S.add(tube('Leitung',[a-ax*.10+d*.055,a-ax*.03+d*.105,a+ax*.05+d2*.100,a+ax*(.10*L/.4)+d2*(rad(.25)+.008)],.0125 if k%2 else .0095,None,10,10),((.40,.39,.38) if k%2 else (.50,.36,.20)),.9,.34)
    for k in (0,1): q=PI*k+.9; d=e1*C(q)+e2*Sn(q); S.add(lathe('Pumpe',[(0,-.055),(.022,-.053),(.032,-.035),(.032,.035),(.022,.053),(0,.055)],None,a-ax*.045+d*.098,ax,28),(.30,.30,.31),.9,.36)
ENG=[((-2.53,.16,0),(-1,.05,0)),((-2.53,-.10,.19),(-1,-.02,.03)),((-2.53,-.10,-.19),(-1,-.02,-.03))]
def small(S,flap=True,oms=True,soot=0.,pod=(1,-1)):
    if oms:
        for s in pod: bell(S,(-2.56,.335,s*.265),(-1,.06,s*.03),.155,.030,.083,28,soot=soot)
    if flap:
        o=box('Klappe',g2b((-2.70,-.300,0)),(.36,.70,.055),None,.022,(0,math.radians(-2),0)); S.add(o,(.026,.027,.030),0,.5)
def rcsr(S):
    """Düsenränder an der Nase"""
    from sdf import RCS
    for s in(1,-1):
        for (cx,cy) in RCS:
            lo,hi=0.,.5
            for _ in range(50):
                m=(lo+hi)/2
                if outer(cx,cy,m)<0: lo=m
                else: hi=m
            e=.004; n=np.array([outer(cx+e,cy,lo)-outer(cx-e,cy,lo),outer(cx,cy+e,lo)-outer(cx,cy-e,lo),outer(cx,cy,lo+e)-outer(cx,cy,lo-e)]); n/=np.linalg.norm(n); r=.0165
            S.add(lathe('Duese',[(r*1.22,-.004),(r*1.22,.0016),(r*1.06,.0026),(r*.86,-.003),(r*.55,-.024),(0,-.026)],None,g2b((cx,cy,s*lo)),g2b((n[0],n[1],s*n[2])),22),(.16,.15,.145),.9,.36)
def flz(x,y,tief=0.):
    """z der Haut an x,y (None, wenn keine)"""
    if outer(x,y,0.)>-tief: return None
    lo,hi=0.,.6
    for _ in range(46):
        m=(lo+hi)/2
        if outer(x,y,m)<-tief: lo=m
        else: hi=m
    return lo
def fly(x,z,tief=0.):
    lo,hi=0.05,.7
    for _ in range(46):
        m=(lo+hi)/2
        if outer(x,m,z)<-tief: lo=m
        else: hi=m
    return lo
def umriss(c,tief=0.):
    """geschlossene Linie visor = c auf der Haut (Godot-Punkte)"""
    from skimage.measure import find_contours
    X=np.linspace(.85,2.3,730);Y=np.linspace(.05,.62,290); V=np.array([[visor(x,y,0.) for y in Y] for x in X]); L=max(find_contours(V,c),key=len); P=[]
    for i,j in L: x=np.interp(i,range(len(X)),X);y=np.interp(j,range(len(Y)),Y); z=flz(x,y,tief); P.append((x,y,z) if z is not None else None)
    k=[i for i,p in enumerate(P) if p is not None]; P=[P[i] for i in k]; P=np.array(P)
    # Enden genau auf die Mittelebene
    d=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]); t=np.linspace(0,d[-1],110); Q=np.stack([np.interp(t,d,P[:,q]) for q in range(3)],1); Q[0,2]=0;Q[-1,2]=0; return np.concatenate([Q,(Q[1:-1]*[1,1,-1])[::-1]])
def rohr(S,P,r,col,me,ro,zu=True,vary=.05):
    P=[g2b(p) for p in P]; P=P+[P[0],P[1]] if zu else P; S.add(tube('Leiste',P,r,None,1,8),col,me,ro,None,vary)
def rahmen(S):
    """Dichtung, Goldleiste, Pfosten hinter dem Glas"""
    rohr(S,umriss(-.001,.0015),.0048,(.012,.012,.013),0,.55); rohr(S,umriss(.0240,-.0006),.0042,GOLD,1.,.20)
    t=.016; ff=lambda x,y,z:(x,y,z)
    def pf(P,r=.0072): rohr(S,P,r,(.022,.023,.026),.3,.38,False)
    x=np.linspace(1.0,2.1,60); P=[(a,fly(a,0.,t),0.) for a in x]; pf([p for p in P if visor(*p)<.012],.0066)
    for s in(1,-1):
        P=[]
        for a in np.linspace(1.02,2.05,90):
            z=.165+.20*(1.95-a); y=fly(a,z,t)
            if y>.06 and outer(a,y,z)<0 and visor(a,y,z)<.012: P.append((a,y,s*z))
        pf(P); P=[]
        for y in np.linspace(.12,.46,60):
            a=.62*y+1.335; z=flz(a,y,t)
            if z and z>.165+.20*(1.95-a)-.01 and visor(a,y,z)<.012: P.append((a,y,s*z))
        pf(P)
def kabine(S):
    """Innenraum hinter dem Visier: Pult, Bildschirme, zwei Sitze, Rückwand"""
    WS=(.50,.49,.46);DK=(.030,.031,.034);LE=(.40,.36,.29)
    S.add(box('Boden',g2b((1.36,.060,0)),(.70,.56,.02),None,.004),DK,0,.7)
    S.add(box('Pult',g2b((1.70,.125,0)),(.20,.40,.070),None,.022,(0,math.radians(10),0)),DK,0,.55); S.add(box('Blende',g2b((1.665,.170,0)),(.17,.38,.013),None,.006,(0,math.radians(13),0)),(.022,.022,.024),0,.7)
    S.add(box('Goldkante',g2b((1.582,.152,0)),(.006,.36,.006),None,.002),GOLD,1,.25)
    S.add(box('Sitz',g2b((1.30,.125,0)),(.17,.150,.055),None,.022),LE,0,.6); S.add(box('Lehne',g2b((1.195,.215,0)),(.050,.150,.20),None,.024,(0,math.radians(-14),0)),LE,0,.6); S.add(box('Kopf',g2b((1.160,.330,0)),(.040,.095,.065),None,.018,(0,math.radians(-14),0)),LE,0,.6); S.add(box('Schale',g2b((1.168,.212,0)),(.030,.165,.23),None,.014,(0,math.radians(-14),0)),(.05,.05,.055),0,.4)
    for s in(1,-1):
        S.add(box('Wange',g2b((1.30,.140,s*.085)),(.15,.028,.045),None,.012),LE,0,.6); S.add(box('Seitenpult',g2b((1.44,.110,s*.180)),(.30,.090,.080),None,.014),WS,0,.42); S.add(box('Platte',g2b((1.44,.1515,s*.180)),(.27,.070,.004),None,.0015),DK,0,.5); S.add(box('Bord',g2b((1.30,.115,s*.285)),(.52,.050,.075),None,.014),WS,0,.45)
        S.add(tube('Knueppel',[g2b((1.40,.15,s*.180)),g2b((1.392,.185,s*.180)),g2b((1.398,.205,s*.180))],.0085,None,4,8),DK if s>0 else (.55,.13,.01),0,.45)
def gear():
    """Fahrwerk (Godot: Boden bei -0.85)"""
    S=Set(); ch=(.62,.62,.63)
    def wheel(c,r,w):
        prof=[(r*.50,-w*.42),(r*.86,-w*.50),(r*.97,-w*.36),(r,-w*.18),(r*.985,-w*.12),(r,-w*.06),(r*.985,0),(r,w*.06),(r*.985,w*.12),(r,w*.18),(r*.97,w*.36),(r*.86,w*.5),(r*.5,w*.42)]
        S.add(lathe('Reifen',prof,None,g2b(c),g2b((0,0,1)),48),(.028,.028,.030),0,.82)
        for s in(1,-1): S.add(lathe('Felge',[(r*.53,w*.40*s),(r*.46,w*.30*s),(r*.30,w*.26*s),(r*.20,w*.36*s),(r*.10,w*.42*s),(0,w*.43*s)],None,g2b(c),g2b((0,0,1)),32),(.50,.50,.51),.85,.35); [S.add(lathe('Bolzen',[(0,.004),(.0055,.004),(.0065,-.004)],None,g2b((c[0]+C(k*PI/4)*r*.36,c[1]+Sn(k*PI/4)*r*.36,c[2]+s*w*.285)),g2b((0,0,s)),8),(.3,.3,.3),.9,.4) for k in range(8)]
    def leg(x,z,top,r,w,main):
        y0=-.85+r
        for s in(1,-1): wheel((x,y0,z+s*w*.72),r,w)
        S.add(lathe('Achse',[(0,-w*1.1),(.016,-w*1.1),(.016,w*1.1),(0,w*1.1)],None,g2b((x,y0,z)),g2b((0,0,1)),16),ch,.9,.25)
        S.add(lathe('Kolben',[(.019,0),(.019,.30)],None,g2b((x,y0,z)),g2b((0,1,0)),24),(.75,.75,.77),1,.10)
        S.add(lathe('Federbein',[(.021,.0),(.034,.0),(.036,.012),(.036,top-y0-.36),(.030,top-y0-.35),(.030,top-y0-.205)],None,g2b((x,y0+.20,z)),g2b((0,1,0)),28),(.66,.66,.65),.1,.38)
        # Schere, Streben, Leitungen
        for s in(1,-1): S.add(tube('Schere',[g2b((x-.03,y0+.03,z+s*.012)),g2b((x-.085,y0+.12,z+s*.012)),g2b((x-.034,y0+.215,z+s*.012))],.0075,None,1,8),(.6,.6,.6),.2,.4)
        S.add(tube('Strebe',[g2b((x+.02,y0+.24,z)),g2b((x+(.32 if main else -.32),top-.030,z))],.0145,None,1,14),(.64,.64,.63),.1,.4)
        if main: S.add(tube('Seitenstrebe',[g2b((x,y0+.26,z)),g2b((x+.02,top-.045,z-math.copysign(.20,z)))],.0135,None,1,14),(.64,.64,.63),.1,.4)
        S.add(tube('Schlauch',[g2b((x+.03,top-.02,z+.02)),g2b((x+.048,y0+.32,z+.022)),g2b((x+.05,y0+.16,z+.02)),g2b((x+.02,y0+.03,z+.025))],.0045,None,10,6),(.05,.05,.05),0,.6)
        S.add(lathe('Scheinwerfer',[(0,.012),(.018,.010),(.022,0),(.016,-.02),(0,-.024)],None,g2b((x+.045,y0+.30,z)),g2b((1,-.12,0)),20),(.85,.85,.82),.6,.15) if not main else None
        # Klappen
        L=.30 if not main else .44; wd=.095 if not main else .15
        for s in((1,-1) if not main else (math.copysign(1,z),)):
            zc=z+s*(wd+.012); o=box('Klappe',g2b((x+(0.0 if main else .02),top-.075 if not main else top-.115,zc)),(L,.012,.15 if not main else .23),None,.004,(math.radians(10*s),0,0)); S.add(o,(.60,.60,.585),0,.5)
    leg(1.70,0,-.285,.105,.070,False); [leg(-.70,s*.62,-.262,.130,.085,True) for s in(1,-1)]
    return S
def cable(S,a,b,sag,r,col,n=5,wob=.05):
    a,b=np.array(a,float),np.array(b,float); P=[g2b(a+(b-a)*t+np.array([rnd.uniform(-wob,wob),-sag*4*t*(1-t)+rnd.uniform(-wob,wob)*.4,rnd.uniform(-wob,wob)])*(0<t<1)) for t in [i/n for i in range(n+1)]]; S.add(tube('Kabel',P,r,None,8,7),col,0 if max(col)<.3 else .1,.55)
def junk(S):
    """Innenleben des Wracks (in Lage der Bruchstücke)"""
    T=lambda p,v:place(p,np.array([v],float))[0]
    def at(p,o): # Netz mit dem Bruchstück drehen
        me=o
        for v in me.vertices: v.co=g2b(T(p,b2g(v.co)))
    def put(p,o,*a,**k): at(p,S.add(o,*a,**k))
    # Tanks und Kästen im Laderaum
    for (x,z,r,c) in ((.55,.14,.115,(.46,.30,.10)),(.28,-.16,.10,(.42,.42,.42)),(-.10,.15,.105,(.46,.30,.10))): put(0,lathe('Tank',[(0,r),(r*.5,r*.87),(r*.87,r*.5),(r,0),(r*.87,-r*.5),(r*.5,-r*.87),(0,-r)],None,g2b((x,-.05,z)),(0,0,1),30),c,.7,.38); put(0,tube('Gurt',[g2b((x+C(q)*(r+.004),-.05,z+Sn(q)*(r+.004))) for q in [2*PI*i/28 for i in range(29)]],.006,None,1,6),(.2,.2,.2),.8,.4)
    for i in range(17):
        p=0 if i<11 else 1; x=rnd.uniform(-.45,.95) if p==0 else rnd.uniform(-2.2,-.95); z=rnd.choice((-1,1))*rnd.uniform(.16,.33); s=(rnd.uniform(.07,.17),rnd.uniform(.05,.10),rnd.uniform(.05,.13)); put(p,box('Kasten',g2b((x,-.155+s[2]/2,z)),s,None,.007,(rnd.uniform(-.1,.1),rnd.uniform(-.1,.1),rnd.uniform(-.2,.2))),rnd.choice(((.16,.17,.18),(.30,.31,.32),(.09,.13,.18),(.40,.13,.03),(.20,.19,.12))),.35,.5)
    for i in range(9):    # Rohrleitungen längs
        p=0 if i<5 else 1; y=rnd.uniform(-.10,.26); z=rnd.choice((-1,1))*rnd.uniform(.25,.37); x0,x1=((-.55,1.0) if p==0 else (-2.3,-.72)); put(p,tube('Rohr',[g2b((x0+(x1-x0)*t,y+rnd.uniform(-.015,.015),z+rnd.uniform(-.01,.01))) for t in [k/6 for k in range(7)]],rnd.uniform(.007,.014),None,4,8),rnd.choice(((.42,.42,.43),(.40,.24,.10),(.12,.12,.12))),.8,.4)
    # Kabelbäume an Bruch und Löchern
    for i in range(34):
        q=rnd.uniform(0,2*PI); r=rnd.uniform(.20,.37); a=T(0,(-.50+rnd.uniform(-.1,.12),r*Sn(q)*.9,r*C(q))); b=T(1,(-.84+rnd.uniform(-.1,.1),r*Sn(q+rnd.uniform(-.5,.5))*.9,r*C(q))) if i%3==0 else a+np.array([rnd.uniform(-.28,.02),-rnd.uniform(.08,.32),rnd.uniform(-.15,.15)]); b[1]=max(b[1],.03); cable(S,a,b,rnd.uniform(0,.08),rnd.uniform(.0035,.0085),rnd.choice(((.02,.02,.022),(.02,.02,.022),(.42,.12,.02),(.30,.03,.02),(.05,.10,.22),(.36,.30,.06))))
    for i in range(16):
        x=rnd.uniform(-.5,.8); z=rnd.uniform(-.38,.05); a=T(0,(x,.40-.35*abs(z)**2,z)); b=a+np.array([rnd.uniform(-.1,.1),-rnd.uniform(.12,.40),rnd.uniform(-.08,.08)]); cable(S,a,b,0,rnd.uniform(.003,.006),rnd.choice(((.02,.02,.022),(.35,.10,.02),(.04,.08,.18))),wob=.04)
    for i in range(6): # herabhängende Isolierung
        x=rnd.uniform(-1.9,.6); p=0 if x>-.6 else 1; 
if __name__=='__main__':
    import sys
    reset(); S=Set(); [bell(S,a,x) for a,x in ENG]; small(S); rcsr(S); rahmen(S); kabine(S); np.savez('technik.npz',**S.arrays()); G=gear(); np.savez('fahrwerk.npz',**G.arrays())
    W=Set(); T=lambda p,v:place(p,np.array([v],float))[0]
    def eng(i,dent):
        a,x=ENG[i]; a2=T(1,a); x2=T(1,np.array(a)+np.array(x))-a2; bell(W,a2,x2,dent=dent,soot=.55)
    eng(0,.10); eng(2,.28); bell(W,(-3.75,.13,.95),(-.55,.05,.75),dent=.16,soot=.4)
    for s in(1,-1): a=np.array((-2.56,.335,s*.265)); a2=T(1,a); bell(W,a2,T(1,a+np.array((-1,.06,s*.03)))-a2,.155,.030,.083,28,soot=.4)
    Z=Set(); rahmen(Z); kabine(Z)                         # Visierrahmen und Kabine liegen mit dem Vorderteil
    for me,c in Z.o:
        for v in me.vertices: v.co=g2b(T(0,b2g(v.co)))
        c[:,:3]=c[:,:3]*.62+.02; W.o.append((me,c))
    junk(W); np.savez('technik_wrack.npz',**W.arrays())
    for n in('technik','fahrwerk','technik_wrack'): d=np.load(n+'.npz'); print(n,len(d['v']),len(d['f']))
