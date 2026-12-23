# Vorschau: Schummerung von oben
import numpy as np, cv2
N=2048; r=np.fromfile('berge.raw',np.float32).reshape(3,N,N); H,F,D=r
gy,gx=np.gradient(cv2.GaussianBlur(H,(0,0),.7)); n=np.dstack([-gx,np.ones_like(gx),-gy]); n/=np.linalg.norm(n,axis=2,keepdims=True)
l=np.clip((n*np.array([-.6,.5,.62])).sum(2),0,1)
cv2.imwrite('/tmp/berge.png',cv2.resize((l*230).astype(np.uint8),(1024,1024),interpolation=cv2.INTER_AREA))
for R in (60,100,150,200,300,400,600,900):
    a=np.linspace(0,2*np.pi,360,False); h=H[(1024+R*np.sin(a)).astype(int),(1024+R*np.cos(a)).astype(int)]; print(R,h.min().round(1),h.mean().round(1),h.max().round(1))
