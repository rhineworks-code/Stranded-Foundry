# Höhenkarte des Wracks von oben (für Kollision und Laufwege): assets/aurora/wrack_hoehe.bin
# 8 Bit je Punkt, 0 = Boden, 255 = 2.0 Einheiten; Raster 0.02, Ursprung (-4.6, -2.6), 384 x 264 Punkte
import json,struct,sys,numpy as np
from numba import njit
F=sys.argv[1] if len(sys.argv)>1 else '/home/claude/fg-repo/assets/aurora/aurora_wrack.glb'
b=open(F,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); bi=b[20+n+8:]
def acc(i):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; o=v.get('byteOffset',0)+a.get('byteOffset',0)
    t={5126:'f4',5123:'u2',5125:'u4',5121:'u1'}[a['componentType']]; c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
    return np.frombuffer(bi,t,a['count']*c,o).reshape(-1,c)
X0,Z0,ST,W,H=-4.6,-2.6,.02,384,264
@njit
def ras(T,im):
    for t in range(len(T)):
        a,b,c=T[t]; x0=min(a[0],b[0],c[0]); x1=max(a[0],b[0],c[0]); z0=min(a[2],b[2],c[2]); z1=max(a[2],b[2],c[2])
        # Punkte der Ecken zählen immer, damit dünne Teile nicht verloren gehen
        for p in (a,b,c):
            i=int((p[0]-X0)/ST+.5); k=int((p[2]-Z0)/ST+.5)
            if 0<=i<W and 0<=k<H and p[1]>im[k,i]: im[k,i]=p[1]
        d=(b[2]-c[2])*(a[0]-c[0])+(c[0]-b[0])*(a[2]-c[2])
        if abs(d)<1e-12: continue
        for k in range(max(0,int(np.ceil((z0-Z0)/ST))),min(H-1,int((z1-Z0)/ST))+1):
            for i in range(max(0,int(np.ceil((x0-X0)/ST))),min(W-1,int((x1-X0)/ST))+1):
                x=X0+i*ST; z=Z0+k*ST
                u=((b[2]-c[2])*(x-c[0])+(c[0]-b[0])*(z-c[2]))/d; v=((c[2]-a[2])*(x-c[0])+(a[0]-c[0])*(z-c[2]))/d; w=1-u-v
                if u>=-1e-6 and v>=-1e-6 and w>=-1e-6:
                    y=u*a[1]+v*b[1]+w*c[1]
                    if y>im[k,i]: im[k,i]=y
im=np.zeros((H,W))
for nd in j['nodes']:
    if 'mesh' not in nd or nd['name'].startswith('Luke'): continue
    for p in j['meshes'][nd['mesh']]['primitives']:
        P=acc(p['attributes']['POSITION']).astype(np.float64); ras(P[acc(p['indices']).ravel().astype(np.int64).reshape(-1,3)],im)
# schmale Lücken und Löcher im Rumpf schließen: dort passt niemand durch
from scipy import ndimage as nd2
r=9; yy,xx=np.mgrid[-r:r+1,-r:r+1]; im=np.maximum(im,nd2.grey_closing(im,footprint=xx*xx+yy*yy<=r*r))
zu=nd2.binary_fill_holes(im>.2); im[zu&(im<.5)&~(im>.2)]=.6
o=np.clip(im/2*255,0,255).round().astype(np.uint8); open('/home/claude/fg-repo/assets/aurora/wrack_hoehe.bin','wb').write(o.tobytes())
print('max',im.max(),'belegt',(o>0).mean())
from PIL import Image; Image.fromarray(o).save('/tmp/z.png')
