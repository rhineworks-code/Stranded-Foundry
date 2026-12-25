"""Alle Bewegungen des Piloten: Aufnahmen + gezielte Griffe (IK). Ergebnis: Weltdrehung D je Knochen, Beckenlage, Werkzeug-Rahmen"""
from clips import *
Y=np.array([0,1,0.]); Zz=np.array([0,0,1.]); FW=np.array([0,-1,0.])
def nz(v): v=np.asarray(v,float); return v/np.linalg.norm(v,axis=-1,keepdims=True)
def axrot(u,a):
    """Drehung um Achse u (n,3)|(3,) Winkel a (n,)|float"""
    a=np.asarray(a,float); u=nz(u); u=np.broadcast_to(u,a.shape+(3,)) if a.ndim else u; K=np.zeros(u.shape[:-1]+(3,3)); K[...,0,1]=-u[...,2];K[...,0,2]=u[...,1];K[...,1,0]=u[...,2];K[...,1,2]=-u[...,0];K[...,2,0]=-u[...,1];K[...,2,1]=u[...,0]
    s=np.sin(a)[...,None,None]; c=np.cos(a)[...,None,None]; return np.eye(3)+s*K+(1-c)*(K@K)
# ---------------------------------------------------------------- Ruhelage der Hand
HR={}
for q in 'lr':
    w,i,p,m=H('hand_'+q),H('index_01_'+q),H('pinky_01_'+q),H('middle_01_'+q); f=nz(m-w); pn=nz(np.cross(i-w,p-w)); tip=T('middle_03_'+q); cu=nz(tip-m)-f
    if cu@pn<0: pn=-pn
    lat=nz(i-p); lat=nz(lat-pn*(lat@pn)); f2=np.cross(lat,pn); s=1 if f2@f>0 else -1; HR[q]=dict(F=np.stack([s*f2,lat,pn],1),s=s,L=np.linalg.norm(m-w),ax=nz(i-p))
FING=('thumb','index','middle','ring','pinky')
def fingers(D,q,spec):
    """spec: Finger -> (a1,a2,a3) Grad Beugung; thumb: (Gegenstellen, Beugen1, Beugen2, Beugen3)"""
    Dh=D['hand_'+q]; ax=HR[q]['ax']; f=HR[q]['F'][:,0]; pn=HR[q]['F'][:,2]
    sg=1 if (axrot(ax,.3)@f)@pn>0 else -1
    for fn in FING:
        if fn=='thumb':
            op,b1,b2,b3=spec['thumb']; d=nz(T('thumb_03_'+q)-H('thumb_01_'+q)); axt=nz(np.cross(d,HR[q]['F'][:,1]*-1)); 
            if (axrot(axt,.3)@d)@(-HR[q]['F'][:,1])<d@(-HR[q]['F'][:,1]): axt=-axt      # beugt zur Kleinfingerseite
            so=1 if (axrot(f,.3)@d)@pn>d@pn else -1
            R=Dh@axrot(f,so*math.radians(op)); 
            for k,b in ((1,b1),(2,b2),(3,b3)): R=R@axrot(axt,math.radians(b)); D['thumb_0%d_%s'%(k,q)]=R
        else:
            R=Dh; a=spec[fn]
            if len(a)>3: R=R@axrot(pn,math.radians(a[3]))
            for k in (1,2,3): R=R@axrot(ax,sg*math.radians(a[k-1])); D['%s_0%d_%s'%(fn,k,q)]=R
RELAX=dict(thumb=(6,4,8,10),index=(10,16,10),middle=(14,22,14),ring=(18,26,16),pinky=(20,28,18))
FIST=dict(thumb=(22,14,26,30),index=(34,52,28),middle=(42,60,34),ring=(46,62,36),pinky=(48,62,36))
GRIP=dict(thumb=(34,22,30,24),index=(40,62,34),middle=(46,66,36),ring=(50,66,38),pinky=(54,64,38))
TRIG=dict(thumb=(18,20,14,10),index=(30,68,30),middle=(44,66,36),ring=(48,66,38),pinky=(52,64,38))
SUPP=dict(thumb=(14,18,12,8),index=(34,52,28),middle=(38,54,30),ring=(42,56,32),pinky=(46,56,34))
UNDER=dict(thumb=(4,2,14,16),index=(28,44,26),middle=(32,46,28),ring=(34,48,28),pinky=(36,48,30))
def hands(D,l=RELAX,r=RELAX): fingers(D,'l',l); fingers(D,'r',r)
def twists(D):
    """Verdrehung der Hand auf den Unterarm, der Schulter auf den Oberarm verteilen"""
    for q in 'lr':
        for par,ch,out,k in (('lowerarm_','hand_','lowerarm_twist_',.65),):
            a=nz(H('hand_'+q)-H('lowerarm_'+q)); R=np.swapaxes(D[par+q],-1,-2)@D[ch+q]; Q=quat(R); an=2*np.arctan2(Q[...,1:]@a,Q[...,0]); an=(an+PI)%(2*PI)-PI; D[out+q]=D[par+q]@axrot(a,an*k)
        a=nz(H('lowerarm_'+q)-H('upperarm_'+q)); D['upperarm_twist_'+q]=D['upperarm_'+q].copy(); R=np.swapaxes(D['clavicle_'+q],-1,-2)@D['upperarm_'+q]; Q=quat(R); an=2*np.arctan2(Q[...,1:]@a,Q[...,0]); an=(an+PI)%(2*PI)-PI; D['upperarm_'+q]=D['upperarm_'+q]@axrot(a,-an*.45)
PI=math.pi
def armik(D,P,q,W,Dh,pole,clav=.25,still=False):
    """Handgelenk W, Handdrehung Dh; pole = Richtung des Ellbogens; Schlüsselbein geht etwas mit"""
    n=len(W); s0=P['clavicle_'+q]; Dc=D['spine_03']; rs=H('upperarm_'+q)-H('clavicle_'+q); S=s0+np.einsum('nij,j->ni',Dc,rs)
    if clav:
        d0=nz(np.einsum('nij,j->ni',Dc,rs)); d1=nz(W-s0); ax=np.cross(d0,d1); sn=np.linalg.norm(ax,axis=1); an=np.arctan2(sn,(d0*d1).sum(1)); R=axrot(ax/np.maximum(sn,1e-6)[:,None],np.minimum(an*clav,.42)); Dc=R@Dc; S=s0+np.einsum('nij,j->ni',Dc,rs)
    D['clavicle_'+q]=Dc; a,b,c=H('upperarm_'+q),H('lowerarm_'+q),H('hand_'+q); L1,L2=np.linalg.norm(b-a),np.linalg.norm(c-b); v=W-S; d=np.linalg.norm(v,axis=1); over=d>(L1+L2)*.992; dc=np.clip(d,abs(L1-L2)+.02,(L1+L2)*.992); u=v/d[:,None]
    pole=np.broadcast_to(np.asarray(pole,float),v.shape); pp=pole-u*(pole*u).sum(1)[:,None]; pp=nz(pp); x=(L1*L1-L2*L2+dc*dc)/(2*dc); h=np.sqrt(np.maximum(L1*L1-x*x,0)); E=S+u*x[:,None]+pp*h[:,None]; W2=S+u*dc[:,None]
    def fr(e,w,s): X=nz(e-s); Nn=nz(np.cross(e-s,w-e)); return np.stack([X,np.cross(Nn,X),Nn],-1),np.stack([nz(w-e),np.cross(Nn,nz(w-e)),Nn],-1)
    F1,F2=fr(E,W2,S); R1,R2=fr(b,c,a); D['upperarm_'+q]=F1@R1.T; D['lowerarm_'+q]=F2@R2.T; D['hand_'+q]=np.broadcast_to(Dh,(n,3,3)).copy()
    if over.any() and not still: print('   zu weit',q,over.mean().round(2),(d.max()-(L1+L2)).round(3),'Phase',round(float(d.argmax()/n),2),'von',[round(float(i)/n,2) for i in np.nonzero(over)[0][[0,-1]]],'Ziel',W[d.argmax()].round(2),'Schulter',S[d.argmax()].round(2))
def grip(q,G,t,p,r=.018,dia=16,fwd=.0,depth=0):
    """Hand umfasst einen Stiel: Mitte G, Richtung t (zum Zeigefinger hin), p = aus der Handfläche heraus. -> Handgelenk, Drehung"""
    t=nz(t); p=np.broadcast_to(np.asarray(p,float),t.shape); p=nz(p-t*(p*t).sum(-1,keepdims=True)); s=HR[q]['s']; f=s*np.cross(t,p); an=np.radians(dia)
    R=axrot(p,np.ones(len(t))*an*s); lat=np.einsum('nij,nj->ni',R,t); f=np.einsum('nij,nj->ni',R,f); F=np.stack([f,lat,p],-1); Dh=F@HR[q]['F'].T; W=G-f*(HR[q]['L']*.90+fwd)-p*(r+.021+depth); return W,Dh
FR0=FW
def bein(D,P,q,AN,pole):
    """Fußgelenk AN (n,3) fest, Knie zeigt nach pole; setzt Ober- und Unterschenkel"""
    a,b,c=H('thigh_'+q),H('calf_'+q),H('foot_'+q); L1,L2=np.linalg.norm(b-a),np.linalg.norm(c-b); S=P['pelvis']+np.einsum('nij,j->ni',D['pelvis'],a-H('pelvis')); v=AN-S; d=np.linalg.norm(v,axis=1); dc=np.minimum(d,(L1+L2)*.9985); u=v/d[:,None]
    pp=np.broadcast_to(np.asarray(pole,float),v.shape); pp=nz(pp-u*(pp*u).sum(1)[:,None]); x=(L1*L1-L2*L2+dc*dc)/(2*dc); h=np.sqrt(np.maximum(L1*L1-x*x,0)); K=S+u*x[:,None]+pp*h[:,None]
    def fr(X,p): X=nz(X); p=np.broadcast_to(p,X.shape); p=nz(p-X*(p*X).sum(-1,keepdims=True)); return np.stack([X,p,np.cross(X,p)],-1)
    D['thigh_'+q]=fr(K-S,pp)@fr(b-a,FR0).T; D['calf_'+q]=fr(AN-K,pp)@fr(c-b,FR0).T; w=(d-(L1+L2)).max(); 
    if w>0: print('   Bein zu kurz',q,round(float(w),3))
    return np.degrees(np.arccos(np.clip(((K-S)/L1*(AN-K)/L2).sum(1),-1,1)))
def fuss(D,q,ort,yw,ferse=0.):
    """Fuß steht mit dem Ballen auf ort (x,y), Drehung yw Grad nach außen (+ = links), ferse = Grad angehoben -> Fußgelenk"""
    ferse=np.asarray(ferse,float); n=len(D['pelvis']); f=np.zeros(n)+np.radians(ferse); Z0=rz(np.full(n,math.radians(yw))); D['foot_'+q]=Z0@rx(f); D['ball_'+q]=Z0.copy(); b=H('ball_'+q); B_=np.array([ort[0],ort[1],b[2]]); return B_+np.einsum('nij,j->ni',D['foot_'+q],H('foot_'+q)-b), Z0[0]@FW
def body(c): return {k:v.copy() for k,v in c['G'].items()},c['X'].copy()
def relax_neck(G,k=.6):
    """Kopf aufrechter: der Helm sitzt starr"""
    for b,w in (('neck',k*.5),('head',k)):
        q=quat(G[b]); ys=np.arctan2(*(G[b]@FW).T[[0,1]]*np.array([[1],[-1]])); U=rz(ys); q2=quat(U); 
        sg=np.sign((q*q2).sum(1)); q2*=sg[:,None]; G[b]=mat(q*(1-w)+q2*w)
def amp(G,X,k):
    """Beinschwung vergrößern (längere Schritte)"""
    for q in 'lr':
        th=G['thigh_'+q]; pel=G['pelvis']; rel=np.swapaxes(pel,1,2)@th; Q=quat(rel); m=Q.mean(0); m/=np.linalg.norm(m); M=mat(m[None])[0]; dl=M.T@rel; qd=quat(dl); qd*=np.sign(qd[:,:1]); an=2*np.arccos(np.clip(qd[:,0],-1,1)); ax=qd[:,1:]/np.maximum(np.linalg.norm(qd[:,1:],axis=1),1e-6)[:,None]; new=pel@(M@axrot(ax,an*k)); 
        for b in('calf_','foot_','ball_'): G[b+q]=new@np.swapaxes(th,1,2)@G[b+q]
        G['thigh_'+q]=new
CL={}
def put(n,D,X,v=(0,0),loop=True,tool=None,fps=30):
    D=dict(D); twists(D); CL[n]=dict(D=D,X=X,v=np.array(v,float),loop=loop,tool=tool,fps=fps)
# ================================================================= Fortbewegung
c=loop('77_02',2.6,3.9,phase=None,sm=1.2,rng=(0,128)); G,X=body(c); X[:,:2]-=X[:,:2].mean(0); relax_neck(G,.75); hands(G)
def stand(G,X):
    """Aufnahme behält Atmen und Wiegen, aber die Füße stehen fest unter der Hüfte und der Rumpf ist aufrecht"""
    n=len(X); m=X.mean(0); X=X-m; X=X*np.array([.7,.7,.5])+np.array([.004,-.034,.972])
    for b in('pelvis','spine_01','spine_02','spine_03'):
        up=(G[b]@Zz).mean(0); G[b]=axrot(np.array([1,0,0.]),np.full(n,-math.atan2(-up[1],up[2])+math.radians({'pelvis':2,'spine_01':1,'spine_02':0,'spine_03':3}[b])))@G[b]
    P=dict(pelvis=X)
    for q,o,yw in(('l',(.150,-.165),9),('r',(-.158,-.085),-17)):
        A,pl=fuss(G,q,o,yw); print('Stand Knie',q,bein(G,P,q,A,pl).mean().round(1))
    return G,X
G,X=stand(G,X); put('idle',G,X); IDLE=(G,X)
c=loop('35_01',.85,1.35,arm=8); G,X=body(c); relax_neck(G,.5); hands(G); put('walk',G,X,c['v'])
c=loop('35_20',.55,.95,arm=7); G,X=body(c); relax_neck(G,.6); amp(G,X,1.22); G,X=floor(G,X); hands(G,FIST,FIST); 
P=fk(G,X); st=(P['toe_l'][:,1].max()-P['toe_l'][:,1].min()); put('run',G,X,c['v']*1.22)
c=loop('69_34',.9,1.5,arm=9); G,X=body(c); relax_neck(G,.8); hands(G); put('back',G,X,c['v'])
print({k:(len(v['X']),v['v'].round(2)) for k,v in CL.items()})
# ================================================================= Spitzhacke: Körper aus der Holzhacker-Aufnahme, Hände am Stiel
def pickpath(ph):
    """ph 0..1; Aufschlag bei .75. -> Fußpunkt des Stiels, Richtung, Schlagrichtung"""
    k=[(0.0,14,(-.02,-.40,1.10)),(.16,58,(-.05,-.40,1.24)),(.34,104,(-.08,-.36,1.36)),(.48,126,(-.09,-.33,1.42)),(.58,106,(-.08,-.38,1.42)),(.67,38,(-.05,-.50,1.22)),(.75,-34,(-.02,-.50,.90)),(.80,-31,(-.02,-.49,.92)),(.90,-12,(-.02,-.44,.98))]
    pt=np.array([a for a,_,_ in k]); an=np.array([b for _,b,_ in k],float); po=np.array([c for _,_,c in k])
    def ip(v):  # periodische, monotone Kurve
        from scipy.interpolate import PchipInterpolator as I
        x=np.concatenate([pt-1,pt,pt+1]); return I(x,np.concatenate([v,v,v]),axis=0)(ph)
    th=np.radians(ip(an)); B=ip(po); a=np.stack([-.10*np.sin(np.clip(th,0,3)),-np.cos(th),np.sin(th)],1); a=nz(a); b=np.stack([0*th,-np.sin(th),-np.cos(th)],1); b=nz(b-a*(a*b).sum(1)[:,None]); return B,a,b

def resamp(G,X,t):
    """an beliebigen (Bruch-)Bildern abtasten"""
    i=np.clip(np.floor(t).astype(int),0,len(X)-2); f=(t-i); out={}
    for b,v in G.items():
        q=quat(v); a,c=q[i],q[i+1]; c=c*np.sign((a*c).sum(1))[:,None]; out[b]=mat(a*(1-f)[:,None]+c*f[:,None])
    return out,X[i]*(1-f)[:,None]+X[i+1]*f[:,None]
def close(G,X):
    """Anfang und Ende gleich machen (Rest gleichmäßig verteilt)"""
    n=len(X); t=np.arange(n)/(n-1); X=X-(t-.5)[:,None]*(X[-1]-X[0])
    for b,v in G.items():
        E=quat((v[0]@v[-1].T)[None])[0]; E=E if E[0]>0 else -E; an=2*math.acos(min(1,E[0])); u=E[1:]/max(np.linalg.norm(E[1:]),1e-9); G[b]=axrot(u,an*(t-.5))@v
    return G,X
from scipy.interpolate import PchipInterpolator
def kurve(ph,auf,ab):
    """Schlagkurve: ab = Stützstellen ab dem Aufprall (.75..1.5), auf = Ausholen bis Aufprall (1.5..1.75) mit einem Ziel dahinter.
    Beide Teile treffen sich beim Aufprall ohne weiches Abbremsen: volle Geschwindigkeit hinein, dann Stillstand"""
    k1=np.array([a for a,_ in ab]); v1=np.array([np.atleast_1d(v) for _,v in ab],float); k2=np.array([a for a,_ in auf]); v2=np.array([np.atleast_1d(v) for _,v in auf],float)
    f1=PchipInterpolator(np.concatenate([k1,k2[1:]]),np.concatenate([v1,v2[1:]])); f2=PchipInterpolator(np.concatenate([k1,k2[1:]]),np.concatenate([v1,v2[1:]])); u=np.where(ph<.75-1e-9,ph+1,ph)
    return f1(u)
def greif(D,P,X,q,g,a,p0,pole,clav,k=.85,it=9):
    """Hand um den Stiel legen und so um ihn drehen, dass das Handgelenk möglichst gerade bleibt"""
    dia=np.full(len(g),20.); gl3=lambda v:(np.roll(v,1,0)+2*v+np.roll(v,-1,0))/4; p=nz(p0); s_=HR[q]['s']; r0=nz(H('hand_'+q)-H('lowerarm_'+q)); r1=nz(H('middle_01_'+q)-H('hand_'+q))
    for i in range(it+1):
        W,Dh=grip(q,g,a,p,dia=dia); armik(D,P,q,W,Dh,pole,clav=clav,still=i<it)
        u=np.einsum('nij,j->ni',D['lowerarm_'+q],r0); h=np.einsum('nij,j->ni',D['hand_'+q],r1); w=np.degrees(np.arccos(np.clip((u*h).sum(1),-1,1)))
        if i==it: break
        f=nz(u-a*(u*a).sum(1)[:,None]); pn=s_*np.cross(f,a); p=nz(nz(p0)*(1-k)+pn*k)
        p=nz(gl3(p)); dia=gl3(.5*dia+.5*np.clip(np.degrees(np.arcsin(np.clip((u*a).sum(1),-1,1))),-6,40))
    print('   Handgelenk',q,'max',w.max().round(0),'Phase',round(float(w.argmax()/len(w)),2),'mittel',w.mean().round(0),' Ruhe',np.degrees(np.arccos(r0@r1)).round(0))
def schlag(n=60):
    ph=np.arange(n)/n; ex=np.array([1,0,0.])
    K=lambda ab,auf:kurve(ph,[ab[-1]]+auf,ab)
    # Becken: vor/zurück, Höhe; Neigung und Drehung je Abschnitt (Grad). Nach 1.75 folgt ein Durchschwung-Ziel, das nie erreicht wird
    by=K([(.75,-.058),(.79,-.070),(.90,-.050),(1.08,-.015),(1.26,.022),(1.42,.052),(1.50,.056)],[(1.58,.020),(1.66,-.030),(1.75,-.058),(1.80,-.070)])[:,0]
    bz=K([(.75,.868),(.79,.856),(.90,.872),(1.08,.905),(1.26,.930),(1.42,.930),(1.50,.918)],[(1.58,.918),(1.66,.896),(1.75,.868),(1.80,.850)])[:,0]
    pp=K([(.75,25),(.79,27),(.90,22),(1.08,12),(1.26,3),(1.42,-3),(1.50,-4)],[(1.58,2),(1.66,14),(1.75,25),(1.80,31)])[:,0]
    py=K([(.75,6),(.79,7),(.90,4),(1.08,-3),(1.26,-9),(1.42,-15),(1.50,-17)],[(1.58,-8),(1.66,1),(1.75,6),(1.80,8)])[:,0]
    cp=K([(.75,47),(.79,50),(.90,42),(1.08,24),(1.26,6),(1.42,-6),(1.50,-9)],[(1.58,-5),(1.66,19),(1.75,47),(1.80,62)])[:,0]
    cy=K([(.75,9),(.79,10),(.90,6),(1.08,-6),(1.26,-19),(1.42,-31),(1.50,-34)],[(1.58,-26),(1.66,-6),(1.75,9),(1.80,14)])[:,0]
    hp=K([(.75,30),(.79,31),(.90,28),(1.08,21),(1.26,13),(1.42,8),(1.50,7)],[(1.58,9),(1.66,20),(1.75,30),(1.80,34)])[:,0]
    G={}; R=lambda p,y:rz(np.radians(y))@rx(np.radians(p))
    G['pelvis']=R(pp,py)
    for b,k in(('spine_01',.30),('spine_02',.62),('spine_03',1.)): G[b]=R(pp+(cp-pp)*k,py+(cy-py)*k)
    G['neck']=R(cp*.45+hp*.55,cy*.35); G['head']=R(hp,cy*.08); X=np.stack([np.interp(py,[-17,7],[-.020,.012]),by,bz],1)
    for q in 'lr': G['clavicle_'+q]=G['spine_03'].copy()
    P=dict(pelvis=X)
    # Füße: links vorn fest, rechts hinten, Ferse löst sich beim Durchziehen
    fe=K([(.75,20),(.79,23),(.90,15),(1.08,4),(1.26,0),(1.42,0),(1.50,0)],[(1.58,3),(1.66,12),(1.75,20),(1.80,24)])[:,0]
    for q,o,yw,f in(('l',(.150,-.340),10,0*fe),('r',(-.165,.115),-32,fe)):
        A,pl=fuss(G,q,o,yw,f); k=bein(G,P,q,A,pl); print('Schlag Knie',q,k.min().round(0),k.max().round(0))
    P=fk({**G,**{b+q:G['spine_03'] for b in('upperarm_','lowerarm_','hand_') for q in 'lr'}},X)
    # Spitzhacke: Stielende, Winkel (0 = waagerecht nach vorn, 90 = senkrecht), seitliche Neigung, Lage der oberen Hand
    th=np.radians(K([(.75,-36),(.772,-31.5),(.80,-35),(.90,-27),(1.08,8),(1.26,66),(1.42,124),(1.50,141)],[(1.575,136),(1.655,80),(1.75,-36),(1.80,-92)])[:,0])
    sx=K([(.75,.0),(.80,.0),(.90,-.02),(1.08,-.08),(1.26,-.24),(1.42,-.52),(1.50,-.62)],[(1.575,-.52),(1.655,-.20),(1.75,.0),(1.80,.02)])[:,0]
    B=K([(.75,(.0,-.600,.850)),(.78,(.0,-.596,.858)),(.90,(-.005,-.560,.905)),(1.08,(-.02,-.470,1.060)),(1.26,(-.045,-.385,1.260)),(1.42,(-.060,-.345,1.430)),(1.50,(-.062,-.330,1.470))],[(1.575,(-.055,-.375,1.480)),(1.655,(-.030,-.545,1.300)),(1.75,(.0,-.600,.850)),(1.80,(.01,-.590,.60))])
    sl=K([(.75,.205),(.80,.205),(.90,.225),(1.08,.310),(1.20,.335),(1.28,.390),(1.42,.425),(1.50,.420)],[(1.575,.400),(1.655,.300),(1.75,.205),(1.80,.18)])[:,0]
    a=nz(np.stack([sx,-np.cos(th),np.sin(th)],1)); b=np.stack([0*th,-np.sin(th),-np.cos(th)],1); b=nz(b-a*(a*b).sum(1)[:,None]); gl=B+a*.06; gr=B+a*sl[:,None]; D=G
    for q,g,pl in(('l',gl,(.9,.25,-.9)),('r',gr,(-1.,.30,-.75))):
        S=P['upperarm_'+q]; p=nz(g-S); side=np.array([1. if q=='r' else -1.,0,0]); p=nz(p*.35+side*.55+np.array([0,-.05,-.25])); greif(D,P,X,q,g,a,p,pl,.45)
    hands(D,GRIP,GRIP); T_=np.zeros((n,4,4)); T_[:,:3,0]=a;T_[:,:3,1]=b;T_[:,:3,2]=np.cross(a,b);T_[:,:3,3]=B;T_[:,3,3]=1; put('mine',D,X,tool=T_)
    hk=B+a*.752; hm=fk(D,X)['head']+np.einsum('nij,j->ni',D['head'],np.array([0,0,.09])); t=np.linspace(0,.75,30); ab=np.min([np.linalg.norm(B+a*x-hm,axis=1) for x in t],0); print('Stiel zu Helmmitte min',ab.min().round(3),'bei',ph[ab.argmin()].round(2),'Kopf beim Aufprall',hk[45].round(2))
print("schlag"); schlag()
# ================================================================= Zielen: Atmen aus dem Stand, Hände an der Waffe
def gunframe(o,yaw=0,pitch=0):
    """Waffe: Lauf -Z, oben +Y. o = Griff (n,3)"""
    n=len(o); R=axrot(Zz,np.zeros(n)+yaw)@axrot(np.array([1,0,0.]),np.zeros(n)+pitch); T_=np.zeros((n,4,4)); T_[:,:3,0]=R@np.array([-1,0,0.]); T_[:,:3,1]=R@Zz; T_[:,:3,2]=R@Y; T_[:,:3,3]=o; T_[:,3,3]=1; return T_
def lp(T_,v): return np.einsum('nij,j->ni',T_[:,:3,:3],np.array(v,float))+T_[:,:3,3]
def ld(T_,v): return np.einsum('nij,j->ni',T_[:,:3,:3],np.array(v,float))
def aim(name,kind,kick=0.):
    G,X=IDLE; n=60; G={k:v[:1].repeat(n,0).copy() for k,v in G.items()}; X=X[:1].repeat(n,0).copy(); t=np.arange(n)/n*2*PI; br=np.sin(t)*.004
    tw=math.radians(-24 if kind=='mg' else -6); R=axrot(Zz,np.zeros(n)+0.); 
    for b,k in (('spine_01',.3),('spine_02',.65),('spine_03',1.0)): G[b]=axrot(Zz,np.full(n,tw*k))@axrot(np.array([1,0,0.]),np.full(n,math.radians((7-kick*9)*k)))@np.eye(3)
    for b in('neck','head'): G[b]=axrot(Zz,np.full(n,tw*(.45 if b=='neck' else .12)))@axrot(np.array([1,0,0.]),np.full(n,math.radians(4)))
    for q in 'lr': G['clavicle_'+q]=G['spine_03'].copy()
    P=fk(G,X); D=G
    if kind=='pistol': o=np.array([-.045,-.56,1.425]); T_=gunframe(o[None]+np.stack([0*t,0*t,br],1)+np.array([0,kick*.055,kick*.03]),0,math.radians(-kick*13))
    else: o=np.array([-.120,-.365,1.385]); T_=gunframe(o[None]+np.stack([0*t,0*t,br],1)+np.array([0,kick*.035,kick*.006]),0,math.radians(-kick*2.5))
    up=nz(np.array([0,1.,.25*0+.22])); W,Dh=grip('r',lp(T_,(0,-.006,.020)),ld(T_,(0,1,-.24)),ld(T_,(-1,0,0)),r=.016,dia=4,depth=-.004); armik(D,P,'r',W,Dh,(-.75,.25,-.75) if kind=='pistol' else (-.9,.35,-.35),clav=.35)
    if kind=='pistol': W,Dh=grip('l',lp(T_,(0,-.020,-.012)),ld(T_,(0,1,-.24)),ld(T_,(1,0,.25)),r=.030,dia=2,depth=.012); armik(D,P,'l',W,Dh,(.8,.1,-.75),clav=.5); hands(D,SUPP,TRIG)
    else: W,Dh=grip('l',lp(T_,(0,.075,-.30)),ld(T_,(0,0,-1)),ld(T_,(.25,1,0)),r=.036,dia=14); armik(D,P,'l',W,Dh,(.55,.0,-.95),clav=.5); hands(D,UNDER,TRIG)
    put(name,D,X,tool=T_)
aim('pistol','pistol'); aim('pistol_kick','pistol',1.); aim('mg','mg'); aim('mg_kick','mg',1.)
# ================================================================= Sitzen im Rover (Ursprung = Rover am Boden)
def sit():
    G,X=IDLE; n=60; G={k:v[:1].repeat(n,0).copy() for k,v in G.items()}; t=np.arange(n)/n*2*PI; ex=np.array([1,0,0.]); X=np.zeros((n,3))+np.array([-.25,.02,1.085])
    G['pelvis']=axrot(ex,np.full(n,math.radians(-10)))
    for b,a in (('spine_01',-8),('spine_02',-4),('spine_03',2),('neck',4),('head',2)): G[b]=axrot(ex,np.radians(a+np.sin(t)*.6))
    for q,s in (('l',1),('r',-1)):
        # Oberschenkel nach vorn (Drehung um x hebt das Bein nach -Y)
        G['thigh_'+q]=axrot(Zz,np.full(n,math.radians(s*7)))@axrot(ex,np.full(n,math.radians(-80))); G['calf_'+q]=axrot(Zz,np.full(n,math.radians(s*4)))@axrot(ex,np.full(n,math.radians(-22))); G['foot_'+q]=axrot(ex,np.full(n,math.radians(-12))); G['ball_'+q]=G['foot_'+q].copy(); G['clavicle_'+q]=G['spine_03'].copy()
    P=fk(G,X); c=np.array([-.248,-.149-.02,1.205]); nr=nz(np.array([0,.80,.60])); e1=np.array([1,0,0.]); e2=np.cross(nr,e1); D=G
    for q,s in (('l',1),('r',-1)):
        an=math.radians(20); rd=e1*s*math.cos(an)+e2*(-1 if e2[2]<0 else 1)*math.sin(an); g=c+rd*.112; tn=nz(np.cross(nr,rd)); tn=tn if tn[2]>0 else -tn; W,Dh=grip(q,np.repeat(g[None],n,0),np.repeat(tn[None],n,0),np.repeat((-rd*.55-nr*.8)[None],n,0),r=.014,dia=12); armik(D,P,q,W,Dh,(s*.8,.4,-.7),clav=.3)
    hands(D,GRIP,GRIP); put('sit',D,X)
sit()
# ================================================================= Ego-Ansicht: Auge bei (0,-.10,1.70), nur Arme sichtbar
def fpbase(n,off=(0,-.075,-.12)):
    # nur die Arme sind zu sehen: Schultern dürfen für die Kamera tiefer und weiter vorn sitzen
    G={b:np.repeat(np.eye(3)[None],n,0) for b in CHAIN}; X=np.repeat((H('pelvis')+np.array(off))[None],n,0); return G,X
def fp_gun(name,kind,kick=0.):
    n=60; t=np.arange(n)/n*2*PI; G,X=fpbase(n); P=fk(G,X); D=G; sw=np.stack([np.sin(t)*.0015,0*t,np.sin(2*t)*.0012+0*t],1)
    if kind=='pistol': T_=gunframe(np.array([-.085,-.62,1.535])+sw+np.array([0,kick*.05,kick*.022]),math.radians(2),math.radians(-kick*11))
    else: T_=gunframe(np.array([-.110,-.385,1.500])+sw+np.array([0,kick*.030,kick*.004]),math.radians(2.5),math.radians(-kick*1.8))
    W,Dh=grip('r',lp(T_,(0,-.006,.020)),ld(T_,(0,1,-.24)),ld(T_,(-1,0,0)),r=.016,dia=4,depth=-.004); armik(D,P,'r',W,Dh,(-.8,.2,-.8),clav=.3)
    if kind=='pistol': W,Dh=grip('l',lp(T_,(0,-.020,-.012)),ld(T_,(0,1,-.24)),ld(T_,(1,0,.25)),r=.030,dia=2,depth=.012); armik(D,P,'l',W,Dh,(.8,.1,-.8),clav=.5); hands(D,SUPP,TRIG)
    else: W,Dh=grip('l',lp(T_,(0,.075,-.30)),ld(T_,(0,0,-1)),ld(T_,(.25,1,0)),r=.036,dia=14); armik(D,P,'l',W,Dh,(.6,.0,-.95),clav=.5); hands(D,UNDER,TRIG)
    put(name,D,X,tool=T_)
fp_gun('fp_pistol','pistol'); fp_gun('fp_pistol_kick','pistol',1.); fp_gun('fp_mg','mg'); fp_gun('fp_mg_kick','mg',1.)
def fp_pick(n=60):
    ph=np.arange(n)/n; K=lambda ab,auf:kurve(ph,[ab[-1]]+auf,ab)
    th=np.radians(K([(.75,-10),(.772,-4),(.80,-9),(.92,-1),(1.12,27),(1.30,66),(1.42,91),(1.50,96)],[(1.575,89),(1.66,46),(1.75,-10),(1.80,-38)])[:,0])
    B=K([(.75,(-.115,-.620,1.420)),(.78,(-.115,-.610,1.425)),(.92,(-.120,-.590,1.418)),(1.12,(-.145,-.550,1.422)),(1.30,(-.195,-.505,1.445)),(1.42,(-.215,-.485,1.462)),(1.50,(-.220,-.480,1.465))],[(1.575,(-.210,-.510,1.470)),(1.66,(-.165,-.600,1.440)),(1.75,(-.115,-.620,1.420)),(1.80,(-.100,-.615,1.380))])
    a=np.stack([.20-.06*np.sin(np.clip(th,0,3)),-np.cos(th),np.sin(th)],1); a=nz(a); b=np.stack([0*th,-np.sin(th),-np.cos(th)],1); b=nz(b-a*(a*b).sum(1)[:,None]); G,X=fpbase(n,(-.03,-.10,-.17)); lift=np.clip((np.degrees(th)-15)/80,0,1)[:,None]; tief=np.clip((45-np.degrees(th))/60,0,1)[:,None]; X=X+lift*np.array([0,-.075,.115])+tief*np.array([.0,-.105,.045]); P=fk(G,X); D=G
    gl=B+a*.06; gr=B+a*(.25-.05*lift-.055*tief)
    for q,g,pl in (('l',gl,(.9,.25,-.8)),('r',gr,(-.9,.0,-1.0))):
        side=np.array([1. if q=='r' else -1.,0,0]); p=nz(np.repeat((side*.8+np.array([0,-.35,-.15]))[None],n,0)); greif(D,P,X,q,g,a,p,pl,.4)
    hands(D,GRIP,GRIP); T_=np.zeros((n,4,4)); T_[:,:3,0]=a;T_[:,:3,1]=b;T_[:,:3,2]=np.cross(a,b);T_[:,:3,3]=B;T_[:,3,3]=1; put('fp_mine',D,X,tool=T_)
print("fp_pick"); fp_pick()
def fp_scan(n=60):
    """linker Unterarm quer vor dem Visier, Blick auf den Armcomputer"""
    t=np.arange(n)/n*2*PI; G,X=fpbase(n); P=fk(G,X); D=G; sw=np.stack([np.sin(t)*.002,0*t,np.sin(2*t)*.0015],1)
    ax=nz(np.array([-.90,-.24,.13])); L_=np.linalg.norm(H('hand_l')-H('lowerarm_l')); W=np.array([.030,-.425,1.592])+ax*L_*.48+sw; L=np.linalg.norm(H('hand_l')-H('lowerarm_l')); 
    # Unterarm-Drehung so, dass die Anzeige (Oberseite) zum Auge zeigt
    el,w=H('lowerarm_l'),H('hand_l'); axr=nz(w-el); upr=np.array([.45,-.05,.85]); upr=nz(upr-axr*(upr@axr)); eye=np.array([0,-.10,1.70]); mid=W-ax*L*.48; u=nz(eye-mid+np.array([0,-.02,.03])); u=nz(u-ax*(u@ax)[:,None]); F=np.stack([np.repeat(ax[None],n,0),u,np.cross(ax,u)],-1); Fr=np.stack([axr,upr,np.cross(axr,upr)],-1); Dl=F@Fr.T
    D['lowerarm_l']=Dl; D['lowerarm_twist_l']=Dl; E=W-ax*L; a,b=H('upperarm_l'),H('lowerarm_l'); uu=nz(np.array([-.45,-.75,.42])); X=X+(E-uu*np.linalg.norm(b-a)-P['upperarm_l']); P=fk(G,X); S=P['upperarm_l']; d=nz(E-S); Rr=nz(b-a); D['upperarm_l']=np.stack([swing(Rr,x) for x in d]); 
    fh=nz(H('middle_01_l')-w); D['hand_l']=np.einsum('nij,njk->nik',np.repeat(np.eye(3)[None],n,0),Dl)
    # Hand gerade in Verlängerung des Unterarms
    D['hand_l']=np.stack([swing(x@fh,nz(ax+np.array([0,-.10,-.06])))@x for x in Dl]); Rb=swing(nz(H('lowerarm_r')-H('upperarm_r')),nz(np.array([-.3,1.,-.3]))); [D.__setitem__(k+'_r',np.repeat(Rb[None],n,0)) for k in('upperarm','lowerarm','hand')]; hands(D); D0=dict(D); tw=D0['lowerarm_twist_l']; put('fp_scan',D0,X); 
fp_scan()
o={}
for n,c in CL.items():
    for b,v in c['D'].items(): o[n+'/'+b]=v.astype(np.float32)
    o[n+'/X']=c['X'].astype(np.float32); o[n+'/i']=np.array([*c['v'],c['fps'],c['loop']],np.float32)
    if c['tool'] is not None: o[n+'/T']=c['tool'].astype(np.float32)
np.savez_compressed('/home/claude/astro/work/anim.npz',**o); print({k:len(c['X']) for k,c in CL.items()})
import stick; stick.sheet('anim.npz',list(CL)[:10],'/tmp/s3.png',k=8)
