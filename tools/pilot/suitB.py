from cloth import *
bpy.ops.wm.open_mainfile(filepath='/home/claude/astro/work/body.blend')
def th(p):
    arm=ss(.19,.26,abs(p.x)) if p.z>1.0 else 0
    leg=ss(HZ+.02,HZ-.15,p.z)
    t=.0135*(1-arm)+.0105*arm
    return t*(1-leg)+.0125*leg*(1-arm)
o,bd=garment('Suit',th,smooth=40,sub=3)
wl,wr=tail('lowerarm_l'),tail('lowerarm_r'); belt=head('spine_01').z+.02
RG=[]
for q in 'lr':
    a,b,c=head('upperarm_'+q),head('lowerarm_'+q),tail('lowerarm_'+q); L=(b-a).length; M=(c-b).length
    RG+=[(a,b,.12,.02),(b,c,M*.55,.03),(b,c,M-.012,.02)]
    a,b,c=head('thigh_'+q),head('calf_'+q),head('foot_'+q); L=(b-a).length; M=(c-b).length
    RG+=[(a,b,L*.5,.04),(b,c,M*.42,.05),(b,c,M+.02,.05)]
def pin(p):
    w=1.0 if (p.z>1.49 and abs(p.x)<.13) or (abs(p.z-belt)<.018 and abs(p.x)<.24) else 0
    if w: return w
    for a,b,t,wd in RG:
        if (p.x>0)==(a.x>0) and ringw(p,a,b,t,wd): return 1.0
    return 0
vg(o,'pin',pin); simulate(o,26,shrink=-.012,pin='pin',pressure=1.2,grav=.3,bend=.35,tension=25,rest=stretch(.15,.20,.07),air=4,quality=5)
bpy.ops.wm.save_as_mainfile(filepath='/home/claude/astro/work/suitB.blend')
bpy.data.objects['Body'].hide_render=True; bpy.data.objects['Tights'].hide_render=True; bpy.data.objects['Coll'].hide_render=True
m=bpy.data.materials.new('x'); m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.6,.58,.54,1); m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.8; o.data.materials.clear(); o.data.materials.append(m)
sm=o.modifiers.new('s','SUBSURF'); sm.render_levels=1; sm.levels=1
setup(560,1000,12); lights(); cam((-1.6,-5,1.2),(0,0,.86),88); shot('/tmp/as/cB0.png'); cam((1.9,4.8,1.2),(0,0,.86),88); shot('/tmp/as/cB1.png')
