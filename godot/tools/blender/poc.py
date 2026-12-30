import bpy, bmesh, math, random, sys
from mathutils import Vector
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.device='CPU'
sc.cycles.samples=48
sc.cycles.use_denoising=True
sc.render.resolution_x=640; sc.render.resolution_y=640
sc.render.film_transparent=True
sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_mode='RGBA'

def stone_mat(name, base, rough=0.85, moss=0.0):
    m=bpy.data.materials.new(name); m.use_nodes=True
    nt=m.node_tree; nt.nodes.clear()
    out=nt.nodes.new('ShaderNodeOutputMaterial'); bs=nt.nodes.new('ShaderNodeBsdfPrincipled')
    tc=nt.nodes.new('ShaderNodeTexCoord')
    n1=nt.nodes.new('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value=3.0; n1.inputs['Detail'].default_value=12
    n2=nt.nodes.new('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value=40.0; n2.inputs['Detail'].default_value=8
    vor=nt.nodes.new('ShaderNodeTexVoronoi'); vor.feature='DISTANCE_TO_EDGE'; vor.inputs['Scale'].default_value=6.0
    ramp=nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color=(base[0]*0.35,base[1]*0.35,base[2]*0.35,1)
    ramp.color_ramp.elements[1].color=(base[0]*1.15,base[1]*1.15,base[2]*1.1,1)
    mixn=nt.nodes.new('ShaderNodeMath'); mixn.operation='MULTIPLY_ADD'
    bump=nt.nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value=1.2
    add=nt.nodes.new('ShaderNodeMath'); add.operation='ADD'
    nt.links.new(tc.outputs['Object'],n1.inputs['Vector']); nt.links.new(tc.outputs['Object'],n2.inputs['Vector']); nt.links.new(tc.outputs['Object'],vor.inputs['Vector'])
    nt.links.new(n1.outputs['Fac'],ramp.inputs['Fac'])
    nt.links.new(n2.outputs['Fac'],add.inputs[0]); nt.links.new(vor.outputs['Distance'],add.inputs[1])
    nt.links.new(add.outputs['Value'],bump.inputs['Height'])
    nt.links.new(ramp.outputs['Color'],bs.inputs['Base Color'])
    nt.links.new(bump.outputs['Normal'],bs.inputs['Normal'])
    bs.inputs['Roughness'].default_value=rough
    nt.links.new(bs.outputs['BSDF'],out.inputs['Surface'])
    return m
stone=stone_mat('stone',(0.30,0.29,0.28))
wood=stone_mat('wood',(0.22,0.14,0.08),0.9)

def rough_block(loc,size,mat,rot=0.0,subd=2,noise=0.06):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc); o=bpy.context.object
    o.scale=size; o.rotation_euler=(random.uniform(-.04,.04),random.uniform(-.04,.04),rot)
    bpy.ops.object.transform_apply(scale=True)
    bv=o.modifiers.new('bev','BEVEL'); bv.width=0.04; bv.segments=2
    sd=o.modifiers.new('sub','SUBSURF'); sd.levels=2; sd.render_levels=2
    tex=bpy.data.textures.new('d'+str(random.random()),'CLOUDS'); tex.noise_scale=0.5
    ds=o.modifiers.new('dsp','DISPLACE'); ds.texture=tex; ds.strength=noise
    o.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return o

# ruined stone wall with a broken top and a corner tower stub
for row in range(5):
    x=-1.6
    while x<1.6:
        w=random.uniform(0.35,0.7)
        # broken top: skip blocks above random height
        if row>=3 and random.random()<0.5+0.12*row: x+=w; continue
        rough_block((x+w/2,0,0.18+row*0.34+random.uniform(-0.01,0.01)),(w*0.97,0.5,0.32),stone,random.uniform(-0.05,0.05))
        x+=w
for row in range(5):
    y=0.3
    while y<1.6:
        w=random.uniform(0.35,0.7)
        if row>=2 and random.random()<0.55: y+=w; continue
        rough_block((-1.6,y+w/2,0.18+row*0.34),(0.5,w*0.97,0.32),stone,random.uniform(-0.05,0.05))
        y+=w
# rubble
for i in range(14):
    rough_block((random.uniform(-1.5,1.7),random.uniform(-1.2,1.0),0.1),(random.uniform(0.15,0.35),random.uniform(0.15,0.3),random.uniform(0.1,0.22)),stone,random.uniform(0,3),noise=0.05)
# wooden beam leaning
rough_block((0.4,-0.6,0.55),(0.12,1.6,0.12),wood,0.5,noise=0.02).rotation_euler=(0.6,0,0.5)
# ground
bpy.ops.mesh.primitive_plane_add(size=8,location=(0,0,0)); g=bpy.context.object
g.data.materials.append(stone_mat('ground',(0.10,0.13,0.07),0.95))
# lights: moon + torch
bpy.ops.object.light_add(type='SUN',location=(4,-4,6)); s=bpy.context.object; s.data.energy=2.2; s.data.color=(0.6,0.7,1.0); s.rotation_euler=(math.radians(50),0,math.radians(35))
bpy.ops.object.light_add(type='POINT',location=(0.8,-0.9,1.1)); p=bpy.context.object; p.data.energy=260; p.data.color=(1.0,0.55,0.22); p.data.shadow_soft_size=0.15
# camera: iso (yaw 45, 30 deg elev look), ortho
bpy.ops.object.camera_add(location=(7,-7,5.7)); c=bpy.context.object
c.data.type='ORTHO'; c.data.ortho_scale=4.6
d=Vector((0,0,0.5))-c.location; c.rotation_euler=d.to_track_quat('-Z','Y').to_euler()
sc.camera=c
w=bpy.data.worlds.new('w'); w.use_nodes=True; w.node_tree.nodes['Background'].inputs['Color'].default_value=(0.02,0.03,0.06,1); w.node_tree.nodes['Background'].inputs['Strength'].default_value=0.6
sc.world=w
sc.render.filepath=sys.argv[-1]
bpy.ops.render.render(write_still=True)
