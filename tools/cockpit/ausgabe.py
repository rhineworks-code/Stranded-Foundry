"""Netz + gebackenes Licht -> Rohdaten für tools/bake_cockpit.gd (Teile: 0 Cockpit, 1 Luke, 2 Hebel, 3 Schrift)"""
import numpy as np,json,os
from scipy.spatial import cKDTree
from PIL import Image,ImageDraw,ImageFont
from tafel import CHK
d=np.load('pit.npz'); P,N,U,C,M,K,F=[d[k] for k in 'PNUCMKF']; J=json.load(open('lage.json')); os.makedirs('roh',exist_ok=True)
def glatt(L,r=.022,runden=2):
    """Rauschen: Mittel über nahe Ecken gleicher Richtung"""
    L=np.nan_to_num(L.astype(np.float64)); t=cKDTree(P); _,q=t.query(P,k=20,distance_upper_bound=r,workers=-1); gut=q<len(P); q=np.where(gut,q,0)
    w=gut*np.clip((N[q]*N[:,None]).sum(-1)-.75,0,1)*4.*np.exp(-(np.linalg.norm(P[q]-P[:,None],axis=2)/(r*.6))**2); w[:,0]+=1e-6
    for _ in range(runden):
        # Ausreißer (Glühwürmchen) dämpfen
        m=(L[q]*w[...,None]).sum(1)/w.sum(1)[:,None]; L=m
    return L
lad=lambda n:np.load('licht_%s.npy'%n) if os.path.exists('licht_%s.npy'%n) else np.zeros((len(P),3))
clip=lambda L,p=99.7:np.minimum(L,np.percentile(L,p,axis=0)*1.5)
h=glatt(clip(lad('himmel'))); s=glatt(clip(lad('sonne'))); r=glatt(clip(lad('rot'))); b=glatt(clip(lad('schirm'))); ao=glatt(lad('ao'))[:,0]
for n,x in dict(himmel=h,sonne=s,rot=r,schirm=b).items(): print(n,'Mittel',x.mean(0).round(4),'95%',np.percentile(x,95,axis=0).round(3))
HI=h+s*1.0; rs=r[:,0]
srgb=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.maximum(c,1e-9)**(1/2.4)-.055); u8=lambda a:np.clip(a*255+.5,0,255).astype(np.uint8)
OR={0:np.zeros(3),1:np.array([-.42,.92,1.035]),2:np.array([-.42,.96,.975])}
U=U.copy(); 
def tg(n):
    a=np.where(np.abs(n[:,1:2])<.9,[[0,1.,0]],[[1.,0,0]]); return a
for t in(0,1,2):
    m=np.where(K==t)[0]; w=np.full(len(P),-1); w[m]=np.arange(len(m)); f=F[K[F[:,0]]==t]; f=w[f][:,::-1]      # Godot: Vorderseite im Uhrzeigersinn
    (P[m]-OR[t]).astype('<f4').tofile('roh/p%d'%t); N[m].astype('<f4').tofile('roh/n%d'%t); U[m].astype('<f4').tofile('roh/u%d'%t); f.astype('<i4').tofile('roh/i%d'%t)
    np.concatenate([u8(srgb(np.clip(C[m,:3],0,1))),u8(C[m,3:4])],1).tofile('roh/c%d'%t); np.stack([u8(M[m,0]),(M[m,1]*16).astype(np.uint8),u8(M[m,2]),u8(np.clip(ao[m],0,1))],1).tofile('roh/a%d'%t)
    np.concatenate([HI[m],rs[m,None]],1).astype('<f2').tofile('roh/h%d'%t); np.concatenate([b[m],np.zeros((len(m),1))],1).astype('<f2').tofile('roh/s%d'%t); print('Teil',t,len(m),len(f))
# Schrift auf Lampen und Tasten
W=1024; im=Image.new('L',(W,512),0); dr=ImageDraw.Draw(im); x=y=4; ft=ImageFont.truetype(CHK,34); platz={}; V=[];UV=[];CO=[];I=[]
for p,u,v,t,c in J['schrift']:
    if t not in platz:
        w=int(ft.getlength(t))+6
        if x+w>W: x=4;y+=44
        dr.text((x+3,y+20),t,font=ft,fill=255,anchor='lm'); platz[t]=(x,y,w,40); x+=w+6
S_=json.load(open('lage.json'))['schrift']; p_=np.array([s[0] for s in S_]); baum=cKDTree(P); 
for (p,u,v,t,c),g in zip(J['schrift'],[None]*len(J['schrift'])): pass
json.dump(platz,open('platz.json','w'))
G=json.load(open('gross.json'))
for (p,u,v,t,c),z in zip(J['schrift'],G):
    x0,y0,w,hh=platz[t]; H=z*1.55; B=H*w/hh; p=np.array(p);u=np.array(u);v=np.array(v);n=np.cross(u,v); p=p+n*z_ if False else p; k=len(V)
    for a,b_ in((-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)): V.append(p+u*a*B+v*b_*H+n*.0); UV.append(((x0+(a+.5)*w)/W,(y0+(.5-b_)*hh)/512)); CO.append([*c,1])
    I+=[[k,k+2,k+1],[k,k+3,k+2]]
np.array(V,'<f4').tofile('roh/p3'); np.array(UV,'<f4').tofile('roh/u3'); u8(srgb(np.array(CO))).tofile('roh/c3'); np.array(I,'<i4').tofile('roh/i3'); im.save('schrift.png'); print('Schrift',len(G),y)
g=np.load('glas.npz'); g['P'].astype('<f4').tofile('roh/p4'); g['U'].astype('<f4').tofile('roh/u4'); np.full((len(g['P']),4),255,np.uint8).tofile('roh/c4'); g['F'].astype('<i4').tofile('roh/i4')
json.dump(dict(schirme=J['schirme']),open('roh/lage.json','w'))
