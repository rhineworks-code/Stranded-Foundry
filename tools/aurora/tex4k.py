"""nur die Bilder neu ablegen (Netze unverändert): Farbe/Normale 4096, ORM 2048 mit der vorhandenen Verdeckung"""
import numpy as np, cv2
OUT='/home/claude/fg-repo/assets/aurora/'
for name in('schiff','wrack'):
    alt=cv2.imread(OUT+name+'_orm.png',cv2.IMREAD_UNCHANGED); r=np.load('out/%s_rm.npy'%name); h=r.shape[0]//2
    ao=cv2.resize(alt[:,:,2],(h,h),interpolation=cv2.INTER_LINEAR); r2=cv2.resize(r,(h,h),interpolation=cv2.INTER_AREA)
    cv2.imwrite(OUT+name+'_orm.png',np.dstack([r2[:,:,1],r2[:,:,0],ao]))
    if name=='schiff': cv2.imwrite(OUT+'schiff_schaden.png',np.dstack([r2[:,:,3]*0,r2[:,:,3],r2[:,:,2]]))
    for k in('farbe','normal'): cv2.imwrite(OUT+'%s_%s.png'%(name,k),cv2.imread('out/%s_%s.png'%(name,k)))
