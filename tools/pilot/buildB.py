"""Entwurf B „Pilot“: schlanker, moderner Anzug mit leichten Schalen"""
from rig import *
bpy.ops.wm.open_mainfile(filepath='/home/claude/astro/work/suitB.blend')
suit=bpy.data.objects['Suit']; GRA=(.050,.055,.064); LG=(.52,.53,.54); ORG=(.80,.20,.02)
def panels(s,co,c):
    """helle Stoffbahnen: Schulterpasse, Innenseite Arme/Beine dunkel"""
    x=s.n('ShaderNodeSeparateXYZ'); s.l(co,x.inputs[0]); z=x.outputs[2]; ax=s.math('ABSOLUTE',x.outputs[0]); y=x.outputs[1]
    yoke=s.ramp(s.math('ADD',z,s.math('MULTIPLY',ax,.45)),.0,1.0); a=s.math('GREATER_THAN',s.math('ADD',z,s.math('MULTIPLY',ax,.42)),1.485); return s.mix(s.math('MULTIPLY',a,.92),c,LG)
F=fabric('Stoff',GRA,dirtk=.55,stain=.18,rough=.70,crumple=.35,mask=None); F2=fabric('Stoff_hell',LG,dirtk=.7,stain=.2,low=.5); FD=fabric('Stoff_dunkel',(.022,.024,.028),dirtk=.4); FO=fabric('Stoff_orange',ORG,dirtk=.3,stain=.1)
SH=plastic('Schale',(.62,.63,.635),.27,.5,.10,(.30,.30,.30),0,.24); DK=plastic('Dunkel',(.030,.032,.037),.35,.2,.18,(.20,.20,.20),0,.14); ME=metal('Metall'); MD=metal('Metall_dunkel',(.14,.145,.16),.32); RB=rubber('Gummi'); BU=rubber('Gurt',(.035,.037,.041),.75); VI=visor('Visier',(.10,.16,.26),.03); LT=glow('Licht',(.92,.97,1),12); LB=glow('Licht_blau',(.10,.62,1),9); ORP=plastic('Orange',ORG,.35,.3,.1); LEA=rubber('Stiefel',(.034,.036,.040),.5)
IM0=image('Anzeige0','tex/s0.png',emit=1.1); IM1=image('Anzeige1','tex/s1.png',emit=1.1); IMP=image('Aufnaeher','tex/patch.png'); IMT=image('Schild','tex/tag.png'); IMX=image('Schild2','tex/tag2.png',.5,0,0)
taper(suit,wr=.036,hr=(.054,.062),hz=.19)
for q in 'lr':
    th,ca=head('thigh_'+q),head('calf_'+q); L_=(ca-th).length
    for dz in (.055,-.045): cinch(suit,th,ca,L_*.42-dz,.030,.99)
suit.data.materials.clear(); suit.data.materials.append(F); 
low=suit.copy(); low.data=suit.data.copy(); low.name='SuitLow'; bpy.context.collection.objects.link(low); low.hide_render=True
mod(suit,'SOLIDIFY',thickness=.0025,offset=-1); freeze(suit)
for p in suit.data.polygons: p.use_smooth=True
T=bvh([suit]); ST=side_trees(suit); hard=[]; soft=[]
A=lambda o,b:(freeze(o),attach(o,b),hard.append(o),o)[-1]
S=lambda o:(freeze(o),skin(o,suit),soft.append(o),o)[-1]
def cast(t,d,tr=None): d=Vector(d).normalized(); h=(tr or T).ray_cast(Vector(t)+d*.6,-d); return h[0],h[1]
# ------------------------------------------------ Helm: flach, rundum verglast
HC=Vector((0,-.062,1.710)); R=(.133,.163,.158); up,dn,az=33,40,84
rim=rimfn(az,up,dn,3.0,1); sh=dome('Helmschale',rim,(0,.97,.32),R,HC,SH); mod(sh,'SOLIDIFY',thickness=.011,offset=1); bevel(sh,.003); A(sh,'head')
A(dome('Visier',rimfn(az+1.5,up+1.5,dn+1.5,3.0,1),(0,-1,0),R,HC,VI,scale=.99,shape=lambda q,d:q*(1+.055*max(0,-d.y)**2)),'head')
def rt(rf,rad,mat,sc,n=160,seg=12): A(tube('Rahmen',[HC+Vector((d.x*R[0],d.y*R[1],d.z*R[2]))*sc for d in [rf(2*PI*i/n).normalized() for i in range(n+1)]],rad,mat,1,seg),'head')
rt(rimfn(az+1.5,up+1.5,dn+1.5,3.0,1),.0048,DK,1.045); rt(rimfn(az-1,up-1.5,dn-1.5,3.0,1),.0025,RB,1.03)
def on(azd,el,sc=1.09): d=sph(azd,el); return HC+Vector((d.x*R[0],d.y*R[1],d.z*R[2]))*sc
A(tube('Kiel',[on(0,e,1.085) for e in range(40,178,6)],.0085,DK,1,14),'head')
for s in (1,-1):
    A(tube('Zierlinie',[on(s*25,e,1.080) for e in range(41,150,6)],.0028,ORP,1,10),'head')
    p=HC+Vector((s*R[0]*1.02,.030,-.008)); n=Vector((s,.12,0)).normalized(); A(lathe('Ohr',[(0,.024),(.020,.024),(.025,.021),(.027,.012),(.036,.009),(.039,.004),(.039,-.01)],DK,p,n,48),'head'); A(lathe('Ohrlicht',ringprof(.0215,.0022,.004),LB,p+n*.0235,n,40),'head'); A(lathe('Ohrkappe',[(0,.027),(.012,.027),(.014,.025),(.014,.02)],ME,p,n,32),'head')
    lp=on(s*58,36,1.10); ld=Vector((s*.30,-1,.05)).normalized(); A(lathe('Lampe',[(0,-.03),(.010,-.03),(.015,-.022),(.0165,-.004),(.0165,.008),(.0145,.0095),(.0130,.0095),(.0130,.006)],DK,lp,ld,32),'head'); A(lathe('Lampenglas',[(0,.0080),(.008,.0078),(.013,.0066)],LT,lp,ld,32),'head')
A(box('Kinnteil',on(0,-49,1.055),(.070,.026,.026),DK,.008,(math.radians(-38),0,0)),'head')
for s in (1,-1): A(lathe('Kinnventil',[(0,.012),(.010,.012),(.0125,.010),(.0125,0)],MD,on(s*24,-47,1.075),sph(s*24,-40),28),'head')
nc=Vector((0,-.032,1.566)); nx=Vector((0,-.20,1)).normalized(); A(lathe('Halsring',ringprof(.108,.014,.018),MD,nc,nx,96,1,1.14),'neck'); A(lathe('Halsring2',ringprof(.110,.016,.007),ORP,nc-nx*.014,nx,96,1,1.14),'neck')
co=lathe('Kragen',[(.112,.0),(.120,-.010),(.116,-.022),(.124,-.032),(.122,-.044),(.134,-.056),(.146,-.068)],FD,nc-nx*.016,nx,96,.96,.98); mod(co,'SOLIDIFY',thickness=.006); mod(co,'SUBSURF',levels=1); A(co,'spine_03'); TC=bvh([suit,co])
# ------------------------------------------------ Oberkörperschalen
def plate(nm,t,d,w,h,th,mat,b=None,up=(0,0,1),tr=None,**k):
    fu=k.pop('fuge',0); sc=k.pop('screws',0); p,n=cast(t,d,tr); o=pad(nm,tr or T,p,n,w,h,th,mat,up=Vector(up),**k)
    if fu:
        g=groove(o,p,n,up,w,h,fu,DK if mat is SH else MD)
        if g: A(g,b) if b else S(g)
    if sc:
        t2=bvh([o]); r,u,nn=frame(n,Vector(up))
        for x,y in ((1,1),(-1,1),(1,-1),(-1,-1)):
            H=t2.ray_cast(p+r*(x*(w/2-sc))+u*(y*(h/2-sc))+nn*.1,-nn,.2)
            if H[0]: A(lathe('Schraube',[(0,.0012),(.0030,.0012),(.0038,.0004),(.0038,-.002)],MD,H[0],H[1],16),b or 'spine_03')
    return A(o,b) if b else S(o)
for s in (1,-1):
    plate('Brustschale',(s*.082,-.03,1.372),(s*.22,-1,.10),.150,.172,.017,SH,'spine_03',corner=.34,relax=16,puff=.006,edge=.07,res=40,off=.004,fuge=.017,screws=.0095); plate('Brustschale_unten',(s*.074,-.03,1.262),(s*.24,-1,-.02),.118,.056,.012,DK,'spine_03',corner=.5,relax=12,puff=.004,edge=.16,off=.004)
    plate('Rippenschale',(s*.05,-.02,1.215),(s*.85,-.6,0),.105,.090,.010,DK,None,corner=.5,relax=10,puff=.004,edge=.14)
    plate('Schulterkappe',(s*.215,-.022,1.45),(s*.80,-.10,.62),.135,.165,.014,SH,'upperarm_'+('l' if s>0 else 'r'),up=(-s*.62,0,.78),corner=.62,relax=26,puff=.012,edge=.08,res=34,off=.006,fuge=.020)
plate('Brustbein',(0,-.03,1.365),(0,-1,.12),.036,.150,.022,DK,'spine_03',corner=.5,relax=14,edge=.2,off=.003); p,n=cast((0,-.03,1.40),(0,-1,.12)); A(box('Statuslicht',p+n*.0275,(.007,.004,.060),LB,.0015,(math.radians(-7),0,0)),'spine_03')
# Rückenteil
bx=Vector((0,.158,1.335)); A(box('Rueckengeraet',bx,(.290,.105,.330),SH,.034,(math.radians(4),0,0),8),'spine_03'); A(box('Rueckengeraet_Mitte',bx+Vector((0,.044,.0)),(.125,.034,.300),DK,.012,(math.radians(4),0,0)),'spine_03'); A(tube('Fuge',[bx+Vector((s1*.060,.0535,z1)) for s1,z1 in ((-2.25,.145),(2.25,.145))],.0012,DK,1,8),'spine_03'); A(box('Rueckenlicht',bx+Vector((0,.0625,.07)),(.010,.004,.110),LB,.0015,(math.radians(4),0,0)),'spine_03')
for s in (1,-1):
    A(lathe('Patrone',[(0,.105),(.018,.104),(.027,.094),(.029,.080),(.029,-.085),(.022,-.100),(0,-.104)],MD,bx+Vector((s*.095,.046,-.045)),(0,0,1),36),'spine_03'); A(lathe('Patronenring',ringprof(.029,.0025,.012),ORP,bx+Vector((s*.095,.046,.012)),(0,0,1),36),'spine_03')
    A(tube('Schlauch',[bx+Vector((s*.095,.046,.065)),bx+Vector((s*.105,.030,.150)),Vector((s*.128,.085,1.525)),Vector((s*.128,.030,1.555)),Vector((s*.112,.005,1.560))],.0085,BU,10,14,(.006,.0016)),'spine_03')
    S(wrap('Schultergurt',TC,[(s*.105,.120,1.46),(s*.112,.07,1.52),(s*.120,-.01,1.535),(s*.114,-.09,1.49),(s*.100,-.15,1.44)],.034,.006,BU,(-.01,1.36)))
A(quad('Kennung',bx+Vector((-.085,.0545,.115)),.070,.026,axes((0,1,-.06),(0,0,1)),IMX),'spine_03')
# Wirbelsegmente
for i in range(5): plate('Wirbel',(0,.0,1.145-i*.034),(0,1,.0),.060-.004*i,.026,.011,DK,None,corner=.6,relax=8,edge=.25,off=.002,res=14)
# Paspeln
for s in (1,-1):
    S(strap('Paspel',T,[(s*.150,-.165,1.31),(s*.168,-.13,1.22),(s*.152,-.13,1.12),(s*.160,-.13,1.02),(s*.190,-.10,.93)],.007,.0030,FO,14,.0008,6)); q='l' if s>0 else 'r'; th,ca,fo=head('thigh_'+q),head('calf_'+q),head('foot_'+q)
    S(strap('Paspel_Bein',ST['leg_'+q],[Vector((s*.198,-.09,.915)),th.lerp(ca,.35)+Vector((s*.12,-.03,0)),th.lerp(ca,.72)+Vector((s*.11,.0,0)),ca+Vector((s*.10,.02,0)),ca.lerp(fo,.4)+Vector((s*.10,.02,0))],.007,.0030,FO,16,.0008,6)); S(strap('Seitenstreifen',ST['leg_'+q],[Vector((s*.20,.01,.90)),th.lerp(ca,.35)+Vector((s*.12,.035,0)),th.lerp(ca,.75)+Vector((s*.11,.04,0)),ca+Vector((s*.10,.05,0))],.042,.0030,FD,16,.0006,8))
# Gürtel
z=1.075; S(strap('Guertel',T,[(.21*C(a),-.03+.17*Sn(a),z) for a in [2*PI*i/12 for i in range(12)]],.040,.007,BU,8,.003,10,True)); p,n=cast((0,-.03,z),(0,-1,0)); A(box('Schloss',p+n*.013,(.060,.014,.044),DK,.006),'pelvis'); A(box('Schloss2',p+n*.020,(.030,.004,.018),LB if False else ORP,.0015),'pelvis')
for x,w,hh in ((-.15,.055,.085),(.155,.045,.075)): plate('Tasche',(0,-.03,z-.028),(x*2.6,-.24,0),w,hh,.026,DK,None,corner=.3,relax=6,edge=.16)
for q,s in (('l',1),('r',-1)):
    th,ca,fo=head('thigh_'+q),head('calf_'+q),head('foot_'+q); L=ST['leg_'+q]; AR=ST['arm_'+q]
    # Oberschenkeltasche mit Gurt, Knie- und Schienbeinschale
    t=th.lerp(ca,.42); 
    if s<0: plate('Beinholster',t,(s,-.25,0),.080,.150,.022,DK,None,tr=L,corner=.3,relax=9,edge=.12)
    else: plate('Beintasche',t,(s,-.30,0),.095,.130,.016,F2,None,tr=L,corner=.25,relax=8,puff=.004); plate('Beintasche_Klappe',t+Vector((0,0,.05)),(s,-.30,0),.100,.040,.021,F2,None,tr=L,corner=.3,relax=8)
    for dz in (.055,-.045): S(strap('Beingurt',L,[t+Vector((.13*C(k),.13*Sn(k),dz)) for k in [2*PI*i/10 for i in range(10)]],.018,.004,BU,8,.0015,10,True,reach=.045))
    plate('Knieschale',ca+Vector((0,0,.012)),(s*.10,-1,.06),.092,.112,.015,SH,'calf_'+q if False else None,tr=L,corner=.62,relax=18,puff=.010,edge=.09,res=30,off=.003,fuge=.014); plate('Knieschale_oben',ca+Vector((0,0,.092)),(s*.10,-1,.10),.078,.040,.010,DK,None,tr=L,corner=.7,relax=12,puff=.004,edge=.2)
    m=ca.lerp(fo,.45); plate('Schienbein',m,(s*.12,-1,.0),.092,.225,.012,SH,'calf_'+q,tr=L,corner=.42,relax=18,puff=.006,edge=.08,res=30,off=.003,fuge=.013,screws=.0075); plate('Schienbein_Streif',m+Vector((0,0,.045)),(s*.12,-1,.0),.030,.070,.021,DK,'calf_'+q,tr=L,corner=.6,relax=16,edge=.2,off=.003)
    # Unterarmschale
    el,w=head('lowerarm_'+q),tail('lowerarm_'+q); ax=(w-el).normalized(); upv=Vector((s*.45,-.05,.85)); upv=(upv-ax*upv.dot(ax)).normalized(); mm=el.lerp(w,.52)
    plate('Unterarmschale',mm,upv,.074,.140,.012,SH,'lowerarm_twist_'+q,up=ax,tr=AR,corner=.42,relax=16,puff=.004,edge=.09,res=28,off=.003,fuge=.009)
    if s>0:
        p,n=cast(mm-ax*.004,upv,AR); r=ax.cross(upv); Rm=Matrix((-ax,-r,upv)).transposed(); c=p+upv*.0235; A(box('Armanzeige_Rahmen',c,(.086,.050,.010),DK,.004,Rm),'lowerarm_twist_l'); A(quad('Armanzeige',c+upv*.0053,.076,.042,Rm,IM1),'lowerarm_twist_l')
    else: p,n=cast(mm,upv,AR); r=ax.cross(upv); A(box('Armlicht',p+upv*.0205,(.050,.006,.003),LB,.001,Matrix((-ax,-r,upv)).transposed()),'lowerarm_twist_r')
    el2=head('lowerarm_'+q); eb=Vector((s*.35,.9,-.10)).normalized(); plate('Ellbogen',el2,eb,.062,.078,.011,DK,None,up=(head('upperarm_'+q)-el2).normalized(),tr=None,corner=.8,relax=12,puff=.008,edge=.18)
    ua=head('upperarm_'+q); d=Vector((s*.92,-.32,.18)); plate('Abzeichen',ua.lerp(el2,.50),(s*.8,-.45,.40),.060,.060,.003,IMP,None,up=(0,0,1),tr=AR,corner=1.0,relax=14,edge=.05,res=34)
    A(lathe('Armring',ringprof(.0345,.010,.016),MD,w-ax*.018,ax,64),'hand_'+q); A(lathe('Armring2',ringprof(.0350,.0105,.006),ORP,w-ax*.031,ax,64),'lowerarm_twist_'+q)
    for o in boot(q,LEA,RB,RB,shaft=.265,extra=.0075,sole=.022,toe=.007): freeze(o); skin(o,bpy.data.objects['Body']); soft.append(o)
    a=head('foot_'+q); BT=bvh([o for o in soft if o.name=='Stiefel_'+q]); BO=bpy.data.objects['Body']
    def bs(z,w_,tl,dy,th_=.0045,mat=BU): o=strap('Stiefelgurt',BT,[(a.x+.13*C(k),a.y+dy+.13*Sn(k),z-tl*Sn(k)*(1 if Sn(k)<0 else .2)) for k in [2*PI*i/10 for i in range(10)]],w_,th_,mat,8,.0012,8,True); freeze(o); skin(o,BO); soft.append(o)
    bs(.100,.022,.022,-.012); bs(.150,.022,.010,0); bs(.247,.020,0,0,.005,FD)
    for z,dy in ((.104,-.03),(.152,-.01)):
        h=BT.ray_cast(Vector((a.x+s*.3,a.y+dy,z)),Vector((-s,0,0))); A(box('Stiefelschnalle',h[0]+Vector((s*.005,0,0)),(.008,.028,.026),MD,.002),'foot_'+q)
    # Zehenkappe
    b0=tail('ball_'+q); p=BT.ray_cast(Vector((b0.x,b0.y-.2,.035)),Vector((0,1,0))); o=pad('Zehenkappe',BT,Vector((b0.x-s*.004,b0.y+.030,.058)),Vector((0,-.55,.85)),.088,.070,.005,DK,up=Vector((0,.85,.55)),corner=.8,off=.001,relax=5,edge=.12,res=24); freeze(o); skin(o,BO); soft.append(o)
    A(cuff(q,FD,.0345,.0300),'hand_'+q); gloves(q,soft,(LG if False else (.075,.080,.090),(.030,.032,.037),(.022,.022,.024),SH,DK,BU))
BP=bvh([o for o in hard if o.name.startswith('Brustschale') and 'unten' not in o.name]); H=BP.ray_cast(Vector((-.092,-.6,1.408)),Vector((0,1,0))); A(pad('Namensschild',BP,H[0],H[1],.072,.020,.0012,IMT,corner=.1,off=.0003,relax=1,edge=.1,res=24,reach=.03),'spine_03')
for n in ('Body','Tights','Coll'): bpy.data.objects[n].hide_render=True
suit.name='Anzug'; print('Low',[o.name for o in bpy.data.objects if 'Low' in o.name]); rigit([suit]+hard+soft); print('Teile',len(hard)+len(soft)+1,'Flächen',sum(len(o.data.polygons) for o in [suit]+hard+soft))
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/astro/work/B.blend')
