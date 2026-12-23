import cv2,numpy as np,glob,sys
from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.basePen import BasePen
class Fl(BasePen):
    def __init__(s,gs): super().__init__(gs); s.c=[]
    def _moveTo(s,p): s.c.append([p])
    def _lineTo(s,p): s.c[-1].append(p)
    def _curveToOne(s,a,b,c):
        p=s.c[-1][-1]
        for i in range(1,13):
            t=i/12; s.c[-1].append(tuple((1-t)**3*p[k]+3*(1-t)**2*t*a[k]+3*(1-t)*t*t*b[k]+t**3*c[k] for k in (0,1)))
def glyph(f,ch):
    gs=f.getGlyphSet(); cm=f.getBestCmap()
    if ord(ch) not in cm: return None
    p=Fl(gs); gs[cm[ord(ch)]].draw(p); return [np.array(c,float) for c in p.c if len(c)>2]
if __name__=="__main__":
    im=cv2.imread('/mnt/user-data/uploads/a9d30968-image.jpg'); m=(im[...,2]<150).astype(np.uint8)*255
    sets={"RHINEWORKS":[(868,633,119,212),(1009,633,117,212),(1159,633,37,211),(1229,633,125,212),(1386,633,101,212),(1508,633,189,212),(1713,631,114,216),(1855,633,118,212),(1994,633,125,212),(2127,631,112,216)],"GMNG":[(870,893,159,141),(1058,893,208,141),(1295,893,166,141),(1489,893,160,141)],
     "GAMEDEVELOPMENT":[(868,1072,40,46),(922,1073,42,43),(978,1073,45,43),(1042,1073,29,43),(1113,1073,38,43),(1168,1073,29,44),(1209,1073,39,43),(1262,1073,29,43),(1308,1073,25,44),(1345,1072,46,45),(1408,1073,29,43),(1452,1073,46,43),(1517,1073,29,43),(1563,1073,37,43),(1615,1073,34,43)]}
    for w,bx in sets.items():
        res=[]
        for fn in glob.glob('node_modules/@fontsource/*/files/*-latin-*-normal.woff2'):
            if 'ext' in fn.split('/')[-1]: continue
            f=TTFont(fn); t=0; asp=0
            for ch,(x,y,ww,h) in zip(w,bx):
                g=glyph(f,ch)
                if g is None: break
                a=np.vstack(g); lo,hi=a.min(0),a.max(0); o=np.zeros((h*4,ww*4),np.uint8)
                q=[np.c_[(c[:,0]-lo[0])/(hi[0]-lo[0])*ww*4,(hi[1]-c[:,1])/(hi[1]-lo[1])*h*4].round().astype(np.int32) for c in g]
                cv2.fillPoly(o,q,255); ref=cv2.resize(m[y:y+h,x:x+ww],(ww*4,h*4),interpolation=cv2.INTER_LINEAR)>127
                t+=(ref&(o>0)).sum()/(ref|(o>0)).sum(); asp+=abs(np.log((hi[0]-lo[0])/(hi[1]-lo[1])/(ww/h)))
            else: res.append((t/len(w),round(asp/len(w),3),fn.split('/')[-1]))
        res.sort(reverse=True); print(w); [print('  %.3f %s %s'%r) for r in res[:5]]
