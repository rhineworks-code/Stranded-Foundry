"""Wellen-Normalkarte (512², nahtlos): RG Normale, B Schaummuster"""
import sys, numpy as np, cv2
N=512; r=np.random.default_rng(3)
kx,ky=np.meshgrid(np.fft.fftfreq(N)*N,np.fft.fftfreq(N)*N); k=np.hypot(kx,ky)+1e-6; a=np.arctan2(ky,kx)
S=np.where(k>2.5,k**-2.1,0)*np.exp(-(k/110)**2)*(0.35+np.cos(a-0.5)**2)
h=np.real(np.fft.ifft2(np.fft.fft2(r.standard_normal((N,N)))*S)); h/=h.std()
dx=np.roll(h,-1,1)-np.roll(h,1,1); dy=np.roll(h,-1,0)-np.roll(h,1,0)
n=np.dstack([-dx*3,dy*3,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True)
c=[]
for s,m in ((5,60),(9,190)):
    p=np.random.default_rng(s).random((m,2))*N; yy,xx=np.mgrid[0:N,0:N]; d=np.full((2,N,N),1e9)
    for x,y in p:
        q=np.hypot((xx-x+N/2)%N-N/2,(yy-y+N/2)%N-N/2); d[1]=np.where(q<d[0],d[0],np.minimum(d[1],q)); d[0]=np.minimum(d[0],q)
    c.append(np.clip(1-(d[1]-d[0])/(N/np.sqrt(m))*4.5,0,1))
f=np.clip(c[0]*0.7+c[1]*0.6,0,1)
cv2.imwrite(sys.argv[1],np.dstack([f*255,(n[:,:,1]*.5+.5)*255,(n[:,:,0]*.5+.5)*255]).astype(np.uint8))
