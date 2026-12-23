import numpy as np, cv2, os
G='/home/claude/astro/work/game/'; O='/home/claude/fg-repo/assets/pilot/'; os.makedirs(O,exist_ok=True)
n=cv2.imread(G+'normal.png',cv2.IMREAD_COLOR); b=n[:,:,0]; m=(b<126)&(n.sum(2)>0); n[m]=255-n[m]; n[n.sum(2)==0]=(255,128,128)
# verbleibende Ausreißer (Strahl hat verfehlt) glätten
cv2.imwrite(O+'pilot_normal.png',n); print('gedreht',m.mean())
c=cv2.imread(G+'color.png'); cv2.imwrite(O+'pilot_farbe.png',c)
r=cv2.imread(G+'rough.png',0); me=cv2.imread(G+'metal.png',0); ao=cv2.imread(G+'ao.png',0); s=2048
orm=np.dstack([cv2.resize(me,(s,s),interpolation=cv2.INTER_AREA),cv2.resize(r,(s,s),interpolation=cv2.INTER_AREA),cv2.resize(ao,(s,s),interpolation=cv2.INTER_AREA)]); cv2.imwrite(O+'pilot_orm.png',orm)
cv2.imwrite(O+'pilot_anzeige.png',cv2.imread('/home/claude/astro/work/tex/s1.png'))
