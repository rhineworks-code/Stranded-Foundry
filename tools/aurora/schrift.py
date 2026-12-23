"""Schriftzug und Emblem der AURORA in hoher Auflösung (gleiche Gestaltung wie bisher)"""
import cairocffi as cairo, math, numpy as np
from PIL import Image
def fl(w,h,k): s=cairo.ImageSurface(cairo.FORMAT_ARGB32,w*k,h*k); c=cairo.Context(s); c.scale(k,k); return s,c
def arr(s): a=np.frombuffer(bytes(s.get_data()),np.uint8).reshape(s.get_height(),s.get_stride()//4,4)[:,:s.get_width()].astype(np.float32)/255; al=a[...,3:]; return np.concatenate([np.where(al>0,a[...,2::-1]/np.maximum(al,1e-6),0),al],2)
def zug(k=4):
    s,c=fl(1024,256,k); c.set_source_rgb(1,1,1)
    for dy,lw in((0,10),(16,6)): c.move_to(30,70+dy); c.curve_to(110,20+dy,170,120+dy,250,60+dy); c.curve_to(285,38+dy,320,50+dy,345,62+dy); c.set_line_width(lw); c.set_line_cap(cairo.LINE_CAP_ROUND); c.stroke()
    c.select_font_face("DejaVu Sans",cairo.FONT_SLANT_NORMAL,cairo.FONT_WEIGHT_BOLD); c.set_font_size(150); c.move_to(250,200); c.show_text("AURORA"); c.set_font_size(30); c.move_to(560,245); c.show_text("AURORA \u2022 ORBITER-01"); return arr(s)[...,3]
def nur_text(t,k=4,sz=150):
    s,c=fl(1024,256,k); c.set_source_rgb(1,1,1); c.select_font_face("DejaVu Sans",cairo.FONT_SLANT_NORMAL,cairo.FONT_WEIGHT_BOLD); c.set_font_size(sz); e=c.text_extents(t); c.move_to(10,200); c.show_text(t); a=arr(s)[...,3]; ys,xs=np.where(a>.02); return a[ys.min():ys.max()+1,xs.min():xs.max()+1].copy()
def emblem(k=4):
    s,c=fl(256,256,k); cx=cy=128; TP=2*math.pi
    c.arc(cx,cy,122,0,TP); c.set_source_rgb(.95,.95,.96); c.fill(); c.arc(cx,cy,114,0,TP); g=cairo.RadialGradient(cx-30,cy-40,10,cx,cy,120); g.add_color_stop_rgb(0,.12,.3,.62); g.add_color_stop_rgb(1,.03,.08,.25); c.set_source(g); c.fill()
    c.save(); c.arc(cx,cy,114,0,TP); c.clip()
    for i,col in enumerate([(.1,.85,.55),(.2,.95,.8),(.6,.4,.95)]): c.arc(cx,cy+210,180-i*14,math.pi*1.15,math.pi*1.85); c.set_line_width(9); c.set_source_rgba(*col,.85); c.stroke()
    c.arc(cx,cy+230,175,0,TP); c.set_source_rgb(.02,.05,.14); c.fill(); c.restore()
    c.save(); c.translate(cx,cy-8); c.rotate(-.35); c.scale(1,.36); c.arc(0,0,86,0,TP); c.restore(); c.set_line_width(5); c.set_source_rgb(1,.55,.15); c.stroke()
    for q in range(8): a=q*math.pi/4-math.pi/2; r=44 if q%2==0 else 9; (c.move_to if q==0 else c.line_to)(cx+math.cos(a)*r,cy-18+math.sin(a)*r)
    c.close_path(); c.set_source_rgb(1,1,1); c.fill()
    for x,y,r in((70,70,3),(190,62,2.5),(60,140,2),(200,130,2.5),(150,50,2)): c.arc(x,y,r,0,TP); c.fill()
    c.select_font_face("DejaVu Sans",cairo.FONT_SLANT_NORMAL,cairo.FONT_WEIGHT_BOLD); c.set_font_size(34); e=c.text_extents("AURORA"); c.move_to(cx-e[4]/2,cy+62); c.show_text("AURORA"); c.set_font_size(14); e=c.text_extents("AX-07"); c.move_to(cx-e[4]/2,cy+84); c.set_source_rgb(1,.7,.35); c.show_text("AX-07"); return arr(s)
if __name__=='__main__': Image.fromarray((zug()*255).astype(np.uint8)).save('zug.png'); Image.fromarray((emblem()*255).astype(np.uint8)).save('emblem.png'); print(zug().shape)
