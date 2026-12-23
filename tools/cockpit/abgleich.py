"""Licht unveränderter Ecken vom alten Netz (pit_alt.npz, alt_*.npy) übernehmen, der Rest kommt nach neu.npy"""
import numpy as np
a=np.load('pit_alt.npz');b=np.load('pit.npz'); s=lambda d:np.round(np.concatenate([d['P']*1e4,d['N']*1e2],1)).astype(np.int64)
A=s(a);B=s(b); v=lambda X:X.copy().view([('',X.dtype)]*X.shape[1]).ravel(); VA,VB=v(np.ascontiguousarray(A)),v(np.ascontiguousarray(B)); o=np.argsort(VA); i=np.clip(np.searchsorted(VA[o],VB),0,len(o)-1); j=o[i]; gl=VA[j]==VB
print('gleich',gl.sum(),'neu',(~gl).sum()); np.save('neu.npy',~gl)
for n in('himmel','sonne','rot','schirm','ao'): x=np.load('alt_%s.npy'%n)[j]; x[~gl]=0; np.save('licht_%s.npy'%n,x)
