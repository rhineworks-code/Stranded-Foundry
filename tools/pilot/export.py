"""Spielmodell zusammensetzen: Netze + Skelett + Bewegungen -> pilot.glb, pilot_arme.glb"""
from rig import *
import numpy as np, sys
bpy.ops.wm.open_mainfile(filepath='/home/claude/astro/work/G1.blend')
OUT='/home/claude/astro/work/game/'
base=lambda n:n.split('.')[0]
SEP={'Visier':'Visier','Lampenglas':'Licht','Ohrlicht':'Licht_blau','Statuslicht':'Licht_blau','Rueckenlicht':'Licht_blau','Armlicht':'Licht_blau','Armanzeige':'Anzeige'}
rig=bpy.data.objects['Rig']; lows=[o for o in bpy.data.objects if o.type=='MESH' and 'src' in o]
for o in [o for o in bpy.data.objects if o.type=='MESH' and 'src' not in o]: bpy.data.objects.remove(o)
M={n:bpy.data.materials.new('P_'+n) for n in ['Pilot',*set(SEP.values())]}
for n,m in M.items(): m.use_backface_culling=n!='Anzeige'
for o in lows:
    o.modifiers.clear(); s=base(o['src']); o.data.materials.clear(); o.data.materials.append(M[SEP.get(s,'Pilot')])
    for p in o.data.polygons: p.material_index=0
    for g in list(o.vertex_groups):
        if g.name not in RIG: o.vertex_groups.remove(g)
    while o.data.color_attributes: o.data.color_attributes.remove(o.data.color_attributes[0])
    if s in('Armring','Manschette'):   # Armring sitzt am Unterarm, die Manschette biegt sich zur Hand
        q='l' if sum(v.co.x for v in o.data.vertices)>0 else 'r'; w=tail('lowerarm_'+q); ax=(w-head('lowerarm_'+q)).normalized(); o.vertex_groups.clear(); ga=o.vertex_groups.new(name='lowerarm_twist_'+q); gh=o.vertex_groups.new(name='hand_'+q)
        for v in o.data.vertices: t=0 if s=='Armring' else ss(-.012,.016,(v.co-w).dot(ax)); ga.add([v.index],1-t,'REPLACE'); gh.add([v.index],t,'REPLACE')
    if not o.data.uv_layers: o.data.uv_layers.new(name='UVMap')
    o.data.uv_layers[0].name='UVMap'
bpy.context.view_layer.update()
for v in [x for x in bpy.context.view_layer.objects if x]: v.select_set(False)
for o in lows: o.hide_viewport=False; o.hide_set(False); o.select_set(True)
bpy.context.view_layer.objects.active=lows[0]; bpy.ops.object.join(); P=bpy.context.view_layer.objects.active; P.name='Pilot'; P.data.name='Pilot'
for k in list(P.keys()): del P[k]
# höchstens 4 Knochen je Punkt
n4=0
for v in P.data.vertices:
    g=sorted([(x.weight,x.group) for x in v.groups],reverse=True); t=sum(w for w,_ in g[:4]) or 1
    for w,i in g[4:]: P.vertex_groups[i].remove([v.index]); n4+=1
    for w,i in g[:4]: P.vertex_groups[i].add([v.index],w/t,'REPLACE')
print('Punkte',len(P.data.vertices),'Dreiecke',sum(len(p.vertices)-2 for p in P.data.polygons),'ohne Gewicht',sum(1 for v in P.data.vertices if not v.groups))
# Werkzeugknochen
bpy.context.view_layer.objects.active=rig
bpy.context.view_layer.update()
for v in [x for x in bpy.context.view_layer.objects if x]: v.select_set(False)
rig.select_set(True); rig.hide_set(False); bpy.ops.object.mode_set(mode='EDIT'); b=rig.data.edit_bones.new('tool'); b.head=(0,0,1); b.tail=(0,.1,1); b.roll=0; b.parent=rig.data.edit_bones['spine_03']; b.use_deform=False; bpy.ops.object.mode_set(mode='OBJECT')
for pb in rig.pose.bones: pb.rotation_mode='QUATERNION'; pb.matrix_basis=Matrix.Identity(4)
rig.data.pose_position='POSE'; m=P.modifiers.new('Rig','ARMATURE'); m.object=rig; P.parent=rig
# ---------------------------------------------------------------- Bewegungen
Z=np.load('anim.npz'); names=[]; [names.append(k.split('/')[0]) for k in Z.files if k.split('/')[0] not in names]
R0={b.name:np.array(b.matrix_local.to_3x3()) for b in rig.data.bones}; PAR={b.name:(b.parent.name if b.parent else None) for b in rig.data.bones}; HL={b.name:np.array(b.head_local) for b in rig.data.bones}
from mocap import quat,fk,CHAIN
def action(n):
    a=bpy.data.actions.new(n); rig.animation_data_create(); rig.animation_data.action=a; info=Z[n+'/i']; X=Z[n+'/X'].astype(float); N=len(X); lp=info[3]>0; D={b:np.repeat(np.eye(3)[None],N,0) for b in R0}
    for b in R0:
        if n+'/'+b in Z: D[b]=Z[n+'/'+b].astype(float)
    idx=list(range(N))+([0] if lp else [])
    slot=a.slots.new(id_type='OBJECT',name='Rig') if hasattr(a,'slots') and not a.slots else None
    if slot: rig.animation_data.action_slot=slot
    lay=a.layers[0] if a.layers else a.layers.new('L'); st=lay.strips[0] if lay.strips else lay.strips.new(type='KEYFRAME'); cb=st.channelbag(a.slots[0],ensure=True)
    def fc(path,i,val):
        c=cb.fcurves.new(path,index=i); c.keyframe_points.add(len(val)); co=np.zeros(len(val)*2); co[0::2]=np.arange(len(val)); co[1::2]=val; c.keyframe_points.foreach_set('co',co); [setattr(k,'interpolation','LINEAR') for k in c.keyframe_points]; c.update()
    for b in R0:
        p=PAR[b]; Dp=D[p] if p else np.repeat(np.eye(3)[None],N,0)
        if b=='tool':
            if n+'/T' not in Z: continue
            T=Z[n+'/T'].astype(float); Pf=fk({k:D[k] for k in CHAIN},X)[p]; Rp=D[p]@R0[p]; rr=R0[p].T@R0[b]; rl=R0[p].T@(HL[b]-HL[p])
            lr=np.swapaxes(Rp,1,2)@T[:,:3,:3]; ll=np.einsum('nji,nj->ni',Rp,T[:,:3,3]-Pf); Q=quat(rr.T@lr); loc=(ll-rl)@rr
        else:
            if b=='root': continue
            Q=quat(R0[b].T@np.swapaxes(Dp,1,2)@D[b]@R0[b]); loc=None
            if b=='pelvis': loc=np.einsum('nij,nj->ni',np.repeat(R0[b].T[None],N,0),X-HL[b])
        Q=Q[idx].copy()
        for k in range(1,len(Q)):
            if Q[k]@Q[k-1]<0: Q[k]*=-1
        for i in range(4): fc('pose.bones["%s"].rotation_quaternion'%b,i,Q[:,i])
        if loc is not None:
            for i in range(3): fc('pose.bones["%s"].location'%b,i,loc[idx][:,i])
    a.use_fake_user=True; return a
bpy.context.scene.render.fps=30; acts=[action(n) for n in names]; rig.animation_data.action=None
for pb in rig.pose.bones: pb.matrix_basis=Matrix.Identity(4)
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/astro/work/G2.blend')
def out(fn,objs,anims):
    bpy.context.view_layer.update(); [v.select_set(False) for v in bpy.context.view_layer.objects if v]
    for o in objs: o.select_set(True)
    for a in list(bpy.data.actions):
        if a.name not in anims: bpy.data.actions.remove(a)
    bpy.ops.export_scene.gltf(filepath=OUT+fn,export_format='GLB',use_selection=True,export_apply=False,export_tangents=True,export_animations=True,export_animation_mode='ACTIONS',export_force_sampling=True,export_optimize_animation_size=True,export_materials='EXPORT',export_image_format='NONE',export_yup=True,export_skins=True,export_def_bones=False,export_morph=False,export_anim_single_armature=True,export_reset_pose_bones=True)
import os
body=[n for n in names if not n.startswith('fp_')]; fp=[n for n in names if n.startswith('fp_')]
out('pilot.glb',[rig,P],body)
bpy.ops.wm.open_mainfile(filepath='/home/claude/astro/work/G2.blend'); rig=bpy.data.objects['Rig']; P=bpy.data.objects['Pilot']
# nur Arme: alles, was an Unterarm, Hand und unterer Hälfte des Oberarms hängt
keep=set(); GN={g.index:g.name for g in P.vertex_groups}
ARM=lambda n:n.startswith(('upperarm','lowerarm','hand_','thumb','index','middle','ring','pinky'))
for v in P.data.vertices:
    w=sum(g.weight for g in v.groups if ARM(GN[g.group])); q='l' if v.co.x>0 else 'r'; a,b=head('upperarm_'+q),head('lowerarm_'+q); t=(v.co-a).dot(b-a)/(b-a).length_squared
    if w>.9 and t>.30: keep.add(v.index)
bm=bmesh.new(); bm.from_mesh(P.data); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.index not in keep],context='VERTS'); bm.to_mesh(P.data); bm.free(); P.name='Arme'; P.data.name='Arme'; print('Arme Dreiecke',sum(len(p.vertices)-2 for p in P.data.polygons))
out('pilot_arme.glb',[rig,P],fp)
