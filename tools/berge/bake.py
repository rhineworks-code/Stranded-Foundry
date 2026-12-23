# Höhenfeld -> Normalen, Masken, Ringnetz und Höhen der Mitte
import numpy as np, cv2, os
N=2048; H,F,D=np.fromfile('berge.raw',np.float32).reshape(3,N,N)
H=cv2.GaussianBlur(H,(0,0),.55); H=np.maximum(H,-1.0)
yy,xx=np.mgrid[0:N,0:N].astype(np.float32); x=xx-N/2; z=yy-N/2; R=np.hypot(x,z)
H*=np.clip((R-30)/30,0,1)
gz,gx=np.gradient(H); L=np.sqrt(gx*gx+gz*gz+1); nx,nz=-gx/L,-gz/L
rau=np.random.default_rng(1).random((N,N))-.5
img=np.dstack([np.full((N,N),.5),nz*.5+.5,nx*.5+.5])*255+rau[...,None]
img[...,0]=np.sqrt(np.clip(1-nx*nx-nz*nz,0,1))*127.5+127.5
cv2.imwrite('berge_normal.png',np.clip(img+.5,0,255).astype(np.uint8))
fl=cv2.GaussianBlur(np.log1p(F),(0,0),1.0); fl=np.clip((fl-1.6)/3.6,0,1)
ao=np.ones((N,N),np.float32)
for s,k in((4,.10),(14,.045),(45,.016)): ao*=np.clip(1+(H-cv2.GaussianBlur(H,(0,0),s))*k,.35,1.25)
ao=np.clip(ao*.8,0,1); ho=np.clip(H/260,0,1)
cv2.imwrite('berge_maske.png',np.clip(np.dstack([ho,ao,fl])*255+rau[...,None]+.5,0,255).astype(np.uint8))   # r=Rinnen g=Verdeckung b=Höhe
c=H[1024-160:1024+160,1024-160:1024+160].astype('<f4'); c.tofile('mitte.f32')
# Ring
A=960; r=[112.0]
while r[-1]<1010: r.append(r[-1]*1.0145)
r=np.array(r); a=np.arange(A)/A*2*np.pi; X=(r[:,None]*np.cos(a)).astype(np.float32); Z=(r[:,None]*np.sin(a)).astype(np.float32)
Y=cv2.remap(H,X+N/2,Z+N/2,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE); Y[0]-=1.5
P=np.dstack([X,Y,Z]).reshape(-1,3).astype('<f4'); K=len(r)
i,j=np.mgrid[0:K-1,0:A]; j2=(j+1)%A; q=np.stack([i*A+j,(i+1)*A+j,(i+1)*A+j2,i*A+j,(i+1)*A+j2,i*A+j2],-1).reshape(-1,6)
# in 12 Sektoren, damit nur Sichtbares gezeichnet wird
S=12; order=np.argsort((j.reshape(-1)*S)//A,kind='stable'); q=q[order].reshape(S,-1).astype('<i4')
P.tofile('ring_p.f32'); q.tofile('ring_i.i32'); print(K,A,len(P),q.shape,H.max())
