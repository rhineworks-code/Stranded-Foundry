"""Bewegungsdaten (CMU, BVH) auf das 57-Knochen-Skelett übertragen, Schleifen finden, Füße beruhigen"""
import numpy as np, json, math, os
RIG=json.load(open('/home/claude/astro/work/rig.json')); BV='/home/claude/astro/src/mc/bvh/'
C=np.array([[1,0,0],[0,0,-1],[0,1,0]],float)
def rx(a): c,s=np.cos(a),np.sin(a); o=np.zeros_like(a); i=o+1; return np.stack([np.stack([i,o,o],-1),np.stack([o,c,-s],-1),np.stack([o,s,c],-1)],-2)
def ry(a): c,s=np.cos(a),np.sin(a); o=np.zeros_like(a); i=o+1; return np.stack([np.stack([c,o,s],-1),np.stack([o,i,o],-1),np.stack([-s,o,c],-1)],-2)
def rz(a): c,s=np.cos(a),np.sin(a); o=np.zeros_like(a); i=o+1; return np.stack([np.stack([c,-s,o],-1),np.stack([s,c,o],-1),np.stack([o,o,i],-1)],-2)
ROT={'X':rx,'Y':ry,'Z':rz}
def load(name,step=4):
    """-> dict Gelenk: globale Drehung (n,3,3), Lage (n,3) in Blender-Achsen, Einheit Zoll*? roh; 30 Bilder/s"""
    L=open(BV+name+'.bvh').read().replace('\r','').split('\n'); J=[];st=[]; i=0; ch=0
    while not L[i].startswith('MOTION'):
        t=L[i].split()
        if t and t[0] in('ROOT','JOINT'): J.append(dict(n=t[1],p=st[-1] if st else -1,o=None,c=[])); st.append(len(J)-1)
        elif t and t[0]=='End': J.append(dict(n=J[st[-1]]['n']+'_End',p=st[-1],o=None,c=[])); st.append(len(J)-1)
        elif t and t[0]=='OFFSET': J[st[-1]]['o']=np.array([float(x) for x in t[1:4]])
        elif t and t[0]=='CHANNELS': J[st[-1]]['c']=t[2:]; J[st[-1]]['i']=ch; ch+=int(t[1])
        elif t and t[0]=='}': st.pop()
        i+=1
    n=int(L[i+1].split()[1]); D=np.array([[float(x) for x in l.split()] for l in L[i+3:i+3+n] if l.strip()]); ft=float(L[i+2].split()[-1]); st_=max(1,int(round((1/30)/ft))); D=D[1::st_]
    R={};P={};O={}
    for j in J:
        r=np.broadcast_to(np.eye(3),(len(D),3,3)); t=np.broadcast_to(j['o'],(len(D),3))
        if j['c']:
            k=j['i']
            if len(j['c'])==6: t=D[:,k:k+3]; cs=j['c'][3:]; k+=3
            else: cs=j['c'][-3:]
            for a,cn in enumerate(cs): r=r@ROT[cn[0]](np.radians(D[:,k+a]))
        if j['p']<0: G=r; X=t
        else: pn=J[j['p']]['n']; G=R[pn]@r; X=P[pn]+np.einsum('nij,nj->ni',R[pn],t)
        R[j['n']]=G; P[j['n']]=X; O[j['n']]=j['o']
    return {k:C@v@C.T for k,v in R.items()},{k:v@C.T for k,v in P.items()},{k:C@v for k,v in O.items()}
MAP=[('pelvis','Hips',None),('spine_01','LowerBack',None),('spine_02','Spine',None),('spine_03','Spine1',None),('neck','Neck1',None),('head','Head',None)]
for q,s in (('l','Left'),('r','Right')): MAP+=[('clavicle_'+q,s+'Shoulder',None),('upperarm_'+q,s+'Arm',s+'ForeArm'),('lowerarm_'+q,s+'ForeArm',s+'Hand'),('hand_'+q,s+'Hand',s+'HandIndex1'),('thigh_'+q,s+'UpLeg',s+'Leg'),('calf_'+q,s+'Leg',s+'Foot'),('foot_'+q,s+'Foot',None),('ball_'+q,s+'ToeBase',None)]
NEXT={'upperarm':'lowerarm','lowerarm':'hand','thigh':'calf','calf':'foot'}
def swing(a,b):
    """kürzeste Drehung a->b"""
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=a@b; K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c)
def H(b): return np.array(RIG[b][0])
def T(b): return np.array(RIG[b][1])
ALIGN={}
def retarget(name,arm=9,leg=1.5,lean=0,s0=0,s1=None):
    """-> dict Knochen: Weltdrehung gegenüber Ruhelage (n,3,3) und Beckenlage (n,3)"""
    R,P,O=load(name); G={}
    for b,s,ch in MAP:
        A=np.eye(3)
        if ch:
            k,q=b.rsplit('_',1); d=(H(NEXT[k]+'_'+q)-H(b)) if k in NEXT else (H('middle_01_'+q)-H(b)); A=swing(d,O[ch])
        G[b]=(R[s]@A)[s0:s1]
    for q,sg in (('l',1),('r',-1)):   # der Anzug ist dick: Arme und Beine etwas weiter außen
        fw=G['spine_03']@np.array([0,-1,0.]); 
        for bs,dg in ((('upperarm_','lowerarm_','hand_'),arm),(('thigh_','calf_'),leg)):
            f=fw if bs[0]=='upperarm_' else G['pelvis']@np.array([0,-1,0.]); an=math.radians(-dg*sg); K=np.zeros((len(f),3,3)); K[:,0,1]=-f[:,2];K[:,0,2]=f[:,1];K[:,1,0]=f[:,2];K[:,1,2]=-f[:,0];K[:,2,0]=-f[:,1];K[:,2,1]=f[:,0]
            Rr=np.eye(3)+math.sin(an)*K+(1-math.cos(an))*(K@K)
            for b in bs: G[b+q]=Rr@G[b+q]
    # Maßstab über die Beinlänge
    src=np.linalg.norm(O['LeftLeg'])+np.linalg.norm(O['LeftFoot']); tgt=np.linalg.norm(H('calf_l')-H('thigh_l'))+np.linalg.norm(H('foot_l')-H('calf_l')); k=tgt/src
    X=P['Hips'][s0:s1]*k; return G,X
CHAIN={}
for b,p in (('pelvis',None),('spine_01','pelvis'),('spine_02','spine_01'),('spine_03','spine_02'),('neck','spine_03'),('head','neck')): CHAIN[b]=p
for q in 'lr': CHAIN.update({'clavicle_'+q:'spine_03','upperarm_'+q:'clavicle_'+q,'lowerarm_'+q:'upperarm_'+q,'hand_'+q:'lowerarm_'+q,'thigh_'+q:'pelvis','calf_'+q:'thigh_'+q,'foot_'+q:'calf_'+q,'ball_'+q:'foot_'+q})
def fk(G,X):
    """Gelenklagen in Weltkoordinaten; X = Lage des Beckenkopfs"""
    P={'pelvis':X}
    for b,p in CHAIN.items():
        if p: P[b]=P[p]+np.einsum('nij,j->ni',G[p],H(b)-H(p))
    for q in 'lr': P['toe_'+q]=P['ball_'+q]+np.einsum('nij,j->ni',G['ball_'+q],T('ball_'+q)-H('ball_'+q)); P['heel_'+q]=P['foot_'+q]+np.einsum('nij,j->ni',G['foot_'+q],np.array([H('foot_'+q)[0],H('foot_'+q)[1]+.05,0.01])-H('foot_'+q))
    return P
def ground(G,X):
    P=fk(G,X); z=np.min([P[k+q][:,2] for k in('toe_','heel_') for q in 'lr'],0); return z
def yaw(G):
    f=G['pelvis']@np.array([0,-1,0.]); return np.arctan2(f[:,0],-f[:,1])
def turn(G,X,a):
    a=np.broadcast_to(a,(len(X),)); M=rz(-a); return {k:M@v for k,v in G.items()},np.einsum('nij,nj->ni',M,X)
def quat(M):
    """Matrizen -> Quaternionen (w,x,y,z), stetig"""
    M=np.asarray(M); q=np.zeros(M.shape[:-2]+(4,)); t=np.trace(M,axis1=-2,axis2=-1)
    K=np.stack([t,M[...,0,0],M[...,1,1],M[...,2,2]],-1); i=K.argmax(-1); it=np.ndindex(i.shape)
    for n in it:
        m=M[n]; c=i[n]
        if c==0: s=math.sqrt(max(1+t[n],1e-12))*2; q[n]=(s/4,(m[2,1]-m[1,2])/s,(m[0,2]-m[2,0])/s,(m[1,0]-m[0,1])/s)
        elif c==1: s=math.sqrt(max(1+m[0,0]-m[1,1]-m[2,2],1e-12))*2; q[n]=((m[2,1]-m[1,2])/s,s/4,(m[0,1]+m[1,0])/s,(m[0,2]+m[2,0])/s)
        elif c==2: s=math.sqrt(max(1+m[1,1]-m[0,0]-m[2,2],1e-12))*2; q[n]=((m[0,2]-m[2,0])/s,(m[0,1]+m[1,0])/s,s/4,(m[1,2]+m[2,1])/s)
        else: s=math.sqrt(max(1+m[2,2]-m[0,0]-m[1,1],1e-12))*2; q[n]=((m[1,0]-m[0,1])/s,(m[0,2]+m[2,0])/s,(m[1,2]+m[2,1])/s,s/4)
    for n in range(1,len(q)):
        if q.ndim==2 and q[n]@q[n-1]<0: q[n]*=-1
    return q
def mat(q):
    q=q/np.linalg.norm(q,axis=-1,keepdims=True); w,x,y,z=np.moveaxis(q,-1,0); return np.stack([np.stack([1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],-1),np.stack([2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],-1),np.stack([2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)],-1)],-2)
if __name__=='__main__':
    import sys
    for n in sys.argv[1:]:
        G,X=retarget(n); g=ground(G,X); P=fk(G,X); y=np.degrees(np.unwrap(yaw(G))); v=np.linalg.norm(np.diff(X[:,:2],axis=0),axis=1)*30
        print(n,'Bilder',len(X),'Becken z',X[:,2].min().round(2),X[:,2].max().round(2),'Boden',np.percentile(g,2).round(3),np.percentile(g,50).round(3),'v m/s',np.percentile(v,[10,50,90]).round(2),'Richtung',y[0].round(0),y[-1].round(0),'Weg',(X[-1]-X[0]).round(2))
