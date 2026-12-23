"""B „Pilot“ -> Spielmodell: wenige Dreiecke, ein Texturblatt, Details in Farb-, Normal-, Rauheits-, Metall- und Schattenkarte"""
from rig import *
import time, sys
RES=int(os.environ.get('RES','1024')); OUT='/home/claude/astro/work/game/'; os.makedirs(OUT,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath='/home/claude/astro/work/B.blend')
for o in list(bpy.data.objects):
    if o.name in('Body','Tights','Coll') or (o.type in('CAMERA','LIGHT')): bpy.data.objects.remove(o)
low0=bpy.data.objects['SuitLow']; hi=[o for o in bpy.data.objects if o.type=='MESH' and o is not low0]
base=lambda o:o.name.split('.')[0]
DECAL=('Fuge','Schraube','Namensschild','Abzeichen','Paspel','Seitenstreifen','Kennung','Fingerplatte','Daumenplatte','Zierlinie')
SEP={'Visier':'Visier','Lampenglas':'Licht','Ohrlicht':'Licht_blau','Statuslicht':'Licht_blau','Rueckenlicht':'Licht_blau','Armlicht':'Licht_blau','Armanzeige':'Anzeige1'}
TRI={'Anzug':30000,'Glove_l':7400,'Glove_r':7400,'Helmschale':2600,'Visier':1200,'Stiefel_l':3000,'Stiefel_r':3000,'Kragen':1500,'Kiel':140,'Rahmen':1100,'Schlauch':1000,'Sohle_l':620,'Sohle_r':620,'Halsring':640,'Halsring2':420,'Armring':520,'Armring2':320,'Manschette':640,'Brustschale':520,'Schulterkappe':560,'Schienbein':460,'Knieschale':420,'Unterarmschale':440,'Rueckengeraet':420,'Patrone':300,'Patronenring':140,'Schultergurt':420,'Guertel':520,'Ohr':360,'Ohrkappe':90,'Ohrlicht':140,'Lampe':220,'Lampenglas':48,'Knoechel':110,'Handruecken':240,'Handruecken_Platte':120,'Stollen':20,'Zehenkappe':260,'Brustbein':260,'Riegel_Hand':240}
hidden=lambda o:any(base(o).startswith(d) for d in DECAL)
issep=lambda o:base(o) in SEP
parts=[o for o in hi if not hidden(o)]; decals=[o for o in hi if hidden(o)]
# --------------------------------------------- Zuordnung der Aufsätze zum nächsten Bauteil
kd=[(p,bvh([p])) for p in parts if not issep(p)]
par={}
for d in decals:
    ks=[d.matrix_world@v.co for v in list(d.data.vertices)[::max(1,len(d.data.vertices)//40)]]; best=None
    for p,t in kd:
        if base(d).startswith(('Paspel','Seitenstreifen','Abzeichen')) and base(p)!='Anzug': continue
        e=np.mean([min(t.find_nearest(k)[3] or 9,.5) for k in ks])
        if best is None or e<best[0]: best=(e,p)
    par[d]=best[1]
# --------------------------------------------- einfache Netze
def tris(o): return sum(len(p.vertices)-2 for p in o.data.polygons)
def simple(o,src=None):
    s=src or o; l=s.copy(); l.data=s.data.copy(); l.modifiers.clear(); l.name='L_'+o.name; bpy.context.collection.objects.link(l); l.hide_render=False; l.hide_viewport=False; l['src']=o.name
    for v in bpy.context.view_layer.objects: v.select_set(False)
    bpy.context.view_layer.objects.active=l; l.select_set(True)
    t=TRI.get(base(o),max(60,min(300,tris(o)))); n=tris(l)
    bm=bmesh.new(); bm.from_mesh(l.data); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5); bmesh.ops.triangulate(bm,faces=bm.faces); bm.to_mesh(l.data); bm.free()
    if n>t*1.05: m=l.modifiers.new('d','DECIMATE'); m.ratio=t/n; m.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier='d')
    for p in l.data.polygons: p.use_smooth=True
    if base(o) not in('Anzug','Glove_l','Glove_r','Stiefel_l','Stiefel_r','Kragen','Schlauch','Visier','Helmschale'): l.data.set_sharp_from_angle(angle=math.radians(50))
    return l
L={}
for o in parts: L[o]=simple(o,low0 if base(o)=='Anzug' else None)
bpy.data.objects.remove(low0)
print('Dreiecke',sum(tris(l) for l in L.values()),flush=True)
# --------------------------------------------- Abwicklung
def seams(l,lab):
    bm=bmesh.new(); bm.from_mesh(l.data); bm.faces.ensure_lookup_table(); k=[lab(f.calc_center_median(),f.normal) for f in bm.faces]
    for _ in range(14):   # Inselchen glätten
        k2=list(k)
        for f in bm.faces:
            c={}; 
            for e in f.edges:
                for g in e.link_faces:
                    if g is not f: c[k[g.index]]=c.get(k[g.index],0)+1
            m=max(c,key=c.get) if c else k[f.index]
            if c and c[m]>=2: k2[f.index]=m
        k=k2
    for e in bm.edges: e.seam=len(e.link_faces)!=2 or k[e.link_faces[0].index]!=k[e.link_faces[1].index]
    bm.to_mesh(l.data); bm.free()
def suitlab(c,n):
    s='l' if c.x>0 else 'r'; a,ax=SH[s]; u=ax.normalized(); t=(c-a).dot(u); r=(c-a)-u*t
    if c.z>1.0 and abs(c.x)>.17 and t>-.01+(.05 if r.z>0 else -.02) and r.length<.16:
        b=head('lowerarm_'+s); q=b if t>0 else a; w=tail('lowerarm_'+s); p=a.lerp(b,max(0,min(1,(c-a).dot(b-a)/(b-a).length_squared))) if (c-b).dot(w-b)<0 else b.lerp(w,min(1,(c-b).dot(w-b)/(w-b).length_squared)); return ('arm',s,(c-p).y>.004)
    if c.z<HZ-.045-abs(c.x)*.15+.03:
        th,ca,fo=head('thigh_'+s),head('calf_'+s),head('foot_'+s); p=th.lerp(ca,(th.z-c.z)/(th.z-ca.z)) if c.z>ca.z else ca.lerp(fo,(ca.z-c.z)/(ca.z-fo.z)); return ('leg',s,c.y>p.y+.006)
    return ('torso',0,c.y>-.02)
def clean(l):
    bm=bmesh.new(); bm.from_mesh(l.data); bad=[e for e in bm.edges if len(e.link_faces)>2]; 
    if bad: bmesh.ops.split_edges(bm,edges=bad)
    # lose Splitter entfernen
    seen=set(); bm.faces.ensure_lookup_table(); I=[]
    for f in bm.faces:
        if f in seen: continue
        st=[f]; seen.add(f); c=[]
        while st:
            x=st.pop(); c.append(x)
            for e in x.edges:
                for g in e.link_faces:
                    if g not in seen: seen.add(g); st.append(g)
        I.append(c)
    m=max(len(c) for c in I); bmesh.ops.delete(bm,geom=[f for c in I if len(c)<m*.02 for f in c],context='FACES'); bm.to_mesh(l.data); bm.free()
METH=os.environ.get('METH','ANGLE_BASED')
def unwrap(l,mode):
    for v in bpy.context.view_layer.objects: v.select_set(False)
    bpy.context.view_layer.objects.active=l; l.select_set(True)
    while l.data.uv_layers: l.data.uv_layers.remove(l.data.uv_layers[0])
    l.data.uv_layers.new(name='UVMap'); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    if mode=='seam': bpy.ops.uv.unwrap(method=METH,margin=.002)
    else: bpy.ops.uv.smart_project(angle_limit=math.radians(76),island_margin=.002,area_weight=.2)
    bpy.ops.object.mode_set(mode='OBJECT')
keepuv={}
for o,l in L.items():
    b=base(o)
    if b=='Armanzeige': continue
    if b=='Anzug': clean(l); seams(l,suitlab); unwrap(l,'seam')
    elif b.startswith('Glove'):
        q=b[-1]; w=head('hand_'+q); m1=head('middle_01_'+q); ax=(m1-w).normalized(); a,p_=head('index_01_'+q),head('pinky_01_'+q); pn=(a-w).cross(p_-w).normalized(); lat=(a-p_).normalized(); segs=[]
        for fn in('thumb','index','middle','ring','pinky'):
            for i in(1,2,3): segs.append((head('%s_0%d_%s'%(fn,i,q)),tail('%s_0%d_%s'%(fn,i,q)),fn))
        segs.append((w-ax*.03,m1,'palm')); segs.append((w,a,'palm')); segs.append((w,p_,'palm'))
        thn=(head('thumb_02_'+q)-head('thumb_01_'+q)).normalized()
        def gl(c,n):
            best=min(((dseg(c,x,y),x,y,f) for x,y,f in segs),key=lambda t:t[0][0]); (d,t),x,y,f=best; r=c-x.lerp(y,t); nn=pn
            if f=='thumb': nn=(pn*.5+lat*.8).normalized(); nn=(nn-(y-x).normalized()*nn.dot((y-x).normalized())).normalized(); return ('t',r.dot(nn)>0)
            return ('h',r.dot(nn)>0)
        clean(l); seams(l,gl); unwrap(l,'seam')
    else: unwrap(l,'smart')
atlas=[l for o,l in L.items() if not issep(o)]
# Maßstab je Bauteil: Hände (Ego-Ansicht) feiner
def uvarea(l): 
    a=0; u=l.data.uv_layers[0].data
    for p in l.data.polygons:
        q=[u[i].uv for i in p.loop_indices]; a+=abs(sum(q[i].x*q[(i+1)%len(q)].y-q[(i+1)%len(q)].x*q[i].y for i in range(len(q))))/2
    return a
DENS={'Glove':1.9,'Handruecken':1.7,'Knoechel':1.7,'Riegel':1.6,'Manschette':1.5,'Armring':1.5,'Unterarmschale':1.4,'Armanzeige_Rahmen':1.4,'Brust':1.25,'Helmschale':1.0,'Sohle':.45,'Stollen':.35,'Rueckengeraet':.9,'Kragen':.8,'Wirbel':.7,'Rippen':.8}
for l in atlas:
    A=sum(p.area for p in l.data.polygons); U=uvarea(l); k=next((v for n,v in DENS.items() if base(bpy.data.objects[l['src']]).startswith(n)),1.0); f=k*math.sqrt(A/max(U,1e-12))*.25
    for d in l.data.uv_layers[0].data: d.uv=d.uv*f
for v in bpy.context.view_layer.objects: v.select_set(False)
for l in atlas: l.select_set(True)
bpy.context.view_layer.objects.active=atlas[0]; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); t=time.time()
bpy.ops.uv.pack_islands(rotate=True,scale=True,margin_method='FRACTION',margin=.0016,shape_method='CONCAVE'); bpy.ops.object.mode_set(mode='OBJECT')
print('gepackt',round(time.time()-t,1),'Füllung',round(sum(uvarea(l) for l in atlas),3),flush=True)
bpy.data.use_autopack=False
for d in decals: d['par']=par[d].name
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/astro/work/G1.blend')
