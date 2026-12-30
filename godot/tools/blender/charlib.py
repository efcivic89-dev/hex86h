import sys, math, random
sys.path.insert(0, '/tmp/claude-0/s/692041324091/scratchpad/bl')
from vlib import *

def M(name, col=(0.5, 0.5, 0.5)):
    m = bpy.data.materials.new(name); m.use_nodes = True
    m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (col[0], col[1], col[2], 1)
    return m

BONES = {}   # name -> (head, tail, parent)
def def_bones():
    B = BONES
    B['hips'] = ((0, 0, 0.92), (0, 0, 1.02), None)
    B['spine'] = ((0, 0, 1.02), (0, 0, 1.42), 'hips')
    B['neck'] = ((0, 0, 1.42), (0, 0, 1.55), 'spine')
    B['head'] = ((0, 0, 1.55), (0, 0, 1.85), 'neck')
    for s, x in (('L', 0.27), ('R', -0.27)):
        B['arm_' + s] = ((x, 0, 1.40), (x, 0, 1.12), 'spine')
        B['fore_' + s] = ((x, 0, 1.12), (x, 0, 0.86), 'arm_' + s)
        B['hand_' + s] = ((x, 0, 0.86), (x, 0, 0.74), 'fore_' + s)
        B['thigh_' + s] = ((x * 0.4, 0, 0.92), (x * 0.4, 0, 0.5), 'hips')
        B['shin_' + s] = ((x * 0.4, 0, 0.5), (x * 0.4, 0, 0.09), 'thigh_' + s)
        B['foot_' + s] = ((x * 0.4, 0, 0.09), (x * 0.4, -0.18, 0.04), 'shin_' + s)

def make_armature():
    bpy.ops.object.armature_add(enter_editmode=True, location=(0, 0, 0))
    arm = bpy.context.object; arm.name = 'Rig'
    eb = arm.data.edit_bones
    for b in list(eb): eb.remove(b)
    for n, (h, t, p) in BONES.items():
        b = eb.new(n); b.head = h; b.tail = t
    for n, (h, t, p) in BONES.items():
        if p: eb[n].parent = eb[p]
    bpy.ops.object.mode_set(mode='OBJECT')
    return arm

PARTS = []
def skin_to(obj, bone, arm):
    vg = obj.vertex_groups.new(name=bone)
    vg.add([v.index for v in obj.data.vertices], 1.0, 'REPLACE')
    obj.parent = arm
    md = obj.modifiers.new('Armature', 'ARMATURE'); md.object = arm
    PARTS.append(obj)

def part(obj, bone, arm, name):
    obj.name = name
    skin_to(obj, bone, arm)
    return obj

def smooth_box(c, size, mat, bevel=0.03, sub=1, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c)
    o = bpy.context.object; o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.rotation_euler = rot
    b = o.modifiers.new('bev', 'BEVEL'); b.width = bevel; b.segments = 3
    if sub: s = o.modifiers.new('sub', 'SUBSURF'); s.levels = sub; s.render_levels = sub
    o.data.materials.append(mat)
    for p in o.data.polygons: p.use_smooth = True
    return o

def capsule(p0, p1, r0, r1, mat, seg=14):
    p0 = Vector(p0); p1 = Vector(p1); d = p1 - p0; L = d.length
    bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r0, radius2=r1, depth=L, location=tuple((p0 + p1) / 2))
    o = bpy.context.object
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    o.data.materials.append(mat)
    for p in o.data.polygons: p.use_smooth = True
    return o

def ball(c, r, mat, sc=(1, 1, 1), sub=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=c)
    o = bpy.context.object; o.scale = sc
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(mat)
    for p in o.data.polygons: p.use_smooth = True
    return o

def build_human():
    reset(); def_bones(); PARTS.clear()
    arm = make_armature()
    skin = M('skin', (0.8, 0.6, 0.48)); tunic = M('tunic'); armor = M('armor'); leather = M('leather'); hair = M('hair'); eyeg = M('eyeg'); cloak = M('cloak')
    # 骨盤・胴
    part(smooth_box((0, 0, 0.97), (0.36, 0.22, 0.2), tunic, 0.03), 'hips', arm, 'pelvis')
    part(smooth_box((0, 0, 1.22), (0.42, 0.25, 0.5), tunic, 0.05), 'spine', arm, 'torso')
    part(smooth_box((0, 0, 0.99), (0.4, 0.26, 0.06), leather, 0.01, 0), 'hips', arm, 'belt')
    part(smooth_box((0, -0.01, 1.28), (0.46, 0.28, 0.34), armor, 0.04), 'spine', arm, 'chestplate')
    for s, x in (('L', 1), ('R', -1)):
        part(ball((x * 0.27, 0, 1.4), 0.11, armor, (1, 1, 0.8)), 'spine', arm, 'pauldron_' + s)
    part(capsule((0, 0, 1.42), (0, 0, 1.58), 0.05, 0.045, skin), 'neck', arm, 'neck')
    part(ball((0, 0, 1.69), 0.125, skin, (0.92, 1.0, 1.08), 3), 'head', arm, 'head')
    part(smooth_box((0, -0.12, 1.665), (0.04, 0.05, 0.07), skin, 0.01, 0), 'head', arm, 'nose')
    for x in (-0.05, 0.05):
        part(ball((x, -0.112, 1.70), 0.017, eyeg, (1, 0.6, 1), 1), 'head', arm, 'eye')
    part(ball((0, 0.01, 1.72), 0.13, hair, (1.0, 1.0, 0.95), 2), 'head', arm, 'hair')
    for s, x in (('L', 1), ('R', -1)):
        X = x * 0.27
        part(capsule((X, 0, 1.38), (X, 0, 1.13), 0.058, 0.05, tunic), 'arm_' + s, arm, 'upperarm_' + s)
        part(ball((X, 0, 1.12), 0.055, tunic), 'arm_' + s, arm, 'elbow_' + s)
        part(capsule((X, 0, 1.12), (X, 0, 0.88), 0.05, 0.042, leather), 'fore_' + s, arm, 'forearm_' + s)
        part(ball((X, 0, 0.8), 0.05, skin), 'hand_' + s, arm, 'handb_' + s)
        T = x * 0.108
        part(capsule((T, 0, 0.95), (T, 0, 0.52), 0.085, 0.062, tunic), 'thigh_' + s, arm, 'thighm_' + s)
        part(ball((T, 0, 0.5), 0.065, tunic), 'thigh_' + s, arm, 'knee_' + s)
        part(capsule((T, 0, 0.5), (T, 0, 0.12), 0.06, 0.05, leather), 'shin_' + s, arm, 'shinm_' + s)
        part(smooth_box((T, -0.06, 0.05), (0.11, 0.3, 0.09), leather, 0.02), 'foot_' + s, arm, 'boot_' + s)
    # 帽子
    part(ball((0, 0, 1.73), 0.145, armor, (1.0, 1.05, 0.95)), 'head', arm, 'hat_helm')
    part(smooth_box((0, -0.12, 1.69), (0.12, 0.04, 0.12), armor, 0.01, 0), 'head', arm, 'hat_helm_visor')
    part(ball((0, 0.02, 1.72), 0.15, cloak, (1.0, 1.1, 1.0)), 'head', arm, 'hat_hood')
    cone = None
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.15, radius2=0.01, depth=0.5, location=(0, 0, 1.98)); cone = bpy.context.object; cone.data.materials.append(cloak)
    part(cone, 'head', arm, 'hat_wizard')
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.26, depth=0.025, location=(0, 0, 1.8)); br = bpy.context.object; br.data.materials.append(cloak)
    part(br, 'head', arm, 'hat_wizard_brim')
    for s, x in (('L', 1), ('R', -1)):
        part(capsule((x * 0.12, 0, 1.78), (x * 0.24, 0, 1.98), 0.03, 0.005, M('bonec', (0.85, 0.82, 0.7))), 'head', arm, 'hat_horn_' + s)
    # マント（背面）
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0.17, 1.0)); cp = bpy.context.object
    cp.scale = (0.5, 1, 0.85); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    cp.rotation_euler = (math.radians(90), 0, 0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.subdivide(number_cuts=6); bpy.ops.object.mode_set(mode='OBJECT')
    cp.modifiers.new('sol', 'SOLIDIFY').thickness = 0.015
    cp.data.materials.append(cloak)
    part(cp, 'spine', arm, 'cape')
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.33, radius2=0.2, depth=0.86, location=(0, 0, 0.55)); rb = bpy.context.object
    rb.data.materials.append(tunic)
    for p in rb.data.polygons: p.use_smooth = True
    part(rb, 'hips', arm, 'robe')
    # 髑髏・仮面・翼・背中の棘・棍棒
    bone = M('bonec', (0.86, 0.83, 0.72)); dk = M('dark', (0.01, 0.01, 0.012))
    part(ball((0, 0.0, 1.71), 0.135, bone, (0.95, 1.0, 1.05), 3), 'head', arm, 'hat_skull')
    for x in (-0.05, 0.05):
        part(ball((x, -0.11, 1.72), 0.03, dk, (1, 0.6, 1.1), 2), 'head', arm, 'hat_skull_eye')
    part(smooth_box((0, -0.12, 1.64), (0.1, 0.05, 0.07), bone, 0.01, 0), 'head', arm, 'hat_skull_jaw')
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.05, radius2=0.004, depth=0.28, location=(0, -0.2, 1.66), rotation=(math.radians(90), 0, 0)); bk = bpy.context.object
    bk.data.materials.append(leather); part(bk, 'head', arm, 'hat_mask')
    part(ball((0, -0.06, 1.72), 0.135, leather, (1.0, 1.1, 1.0)), 'head', arm, 'hat_mask_cap')
    import bmesh
    for sd, sx in (('L', 1), ('R', -1)):
        me = bpy.data.meshes.new('wing'); ob = bpy.data.objects.new('wing_' + sd, me); bpy.context.collection.objects.link(ob)
        bm = bmesh.new()
        pts = [(0.1, 0.12, 1.38), (0.7, 0.3, 1.9), (1.4, 0.4, 1.7), (1.2, 0.38, 1.35), (0.9, 0.34, 1.2), (0.6, 0.3, 1.25), (0.3, 0.2, 1.1)]
        vs = [bm.verts.new((p[0] * sx, p[1], p[2])) for p in pts]
        bm.faces.new(vs if sx > 0 else vs[::-1]); bm.to_mesh(me); bm.free()
        sol = ob.modifiers.new('s', 'SOLIDIFY'); sol.thickness = 0.015
        ob.data.materials.append(leather)
        bpy.context.view_layer.objects.active = ob
        part(ob, 'spine', arm, 'wings_' + sd)
    for k in range(5):
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.04, radius2=0.004, depth=0.2, location=(0, 0.16, 1.4 - k * 0.1), rotation=(math.radians(-70), 0, 0)); sp = bpy.context.object
        sp.data.materials.append(bone); part(sp, 'spine', arm, 'spikes_%d' % k)
    part(capsule((X0 := -0.27, 0, 0.5), (-0.27, 0, 1.12), 0.05, 0.075, leather), 'hand_R', arm, 'w_club')
    # 武器（右手）
    steel = M('armor'); wood = M('leather')
    X = -0.27
    part(smooth_box((X, -0.02, 0.8), (0.04, 0.04, 0.16), leather, 0.01, 0), 'hand_R', arm, 'w_grip')
    part(smooth_box((X, -0.04, 0.88), (0.04, 0.22, 0.04), steel, 0.005, 0), 'hand_R', arm, 'w_guard')
    part(smooth_box((X, -0.04, 1.30), (0.035, 0.07, 0.82), steel, 0.008, 0), 'hand_R', arm, 'w_sword')
    part(capsule((X, 0, 0.4), (X, 0, 1.95), 0.025, 0.025, leather), 'hand_R', arm, 'w_staff')
    ob = ball((X, 0, 2.02), 0.07, M('orbg'), (1, 1, 1), 2); part(ob, 'hand_R', arm, 'w_staff_orb')
    part(smooth_box((X, -0.04, 0.9), (0.025, 0.1, 0.22), steel, 0.005, 0), 'hand_R', arm, 'w_dagger')
    part(capsule((X, 0, 0.5), (X, 0, 1.2), 0.03, 0.03, leather), 'hand_R', arm, 'w_axe_haft')
    part(smooth_box((X, -0.1, 1.16), (0.03, 0.26, 0.2), steel, 0.01, 0), 'hand_R', arm, 'w_axe_head')
    part(capsule((X, 0, 0.55), (X, 0, 1.1), 0.028, 0.028, leather), 'hand_R', arm, 'w_mace_haft')
    part(ball((X, 0, 1.18), 0.09, steel, (1, 1, 1), 2), 'hand_R', arm, 'w_mace_head')
    part(smooth_box((-X, -0.1, 0.98), (0.04, 0.4, 0.5), steel, 0.02, 1), 'fore_L', arm, 'w_shield')
    # 弓（左手）
    bpy.ops.mesh.primitive_torus_add(major_radius=0.5, minor_radius=0.015, major_segments=24, minor_segments=6, location=(-X, -0.1, 0.9), rotation=(0, math.radians(90), 0))
    bw = bpy.context.object; bw.scale = (1, 1, 1)
    bw.data.materials.append(leather)
    part(bw, 'hand_L', arm, 'w_bow')
    # 傷・ツノなどは敵用に別途
    return arm

def act(arm, name, frames, keys):
    a = bpy.data.actions.new(name); a.use_fake_user = True
    arm.animation_data_create(); arm.animation_data.action = a
    for pb in arm.pose.bones: pb.rotation_mode = 'XYZ'
    for f in range(frames + 1):
        for (bone, axis, fn) in keys:
            pb = arm.pose.bones[bone]
            v = fn(f / frames)
            if axis == 'loc':
                pb.location = v
                pb.keyframe_insert('location', frame=f + 1)
            else:
                e = list(pb.rotation_euler); e['XYZ'.index(axis)] = v; pb.rotation_euler = e
                pb.keyframe_insert('rotation_euler', index='XYZ'.index(axis), frame=f + 1)
    for pb in arm.pose.bones:
        pb.rotation_euler = (0, 0, 0); pb.location = (0, 0, 0)
    return a

def make_anims(arm):
    sin = math.sin; pi = math.pi; T = 2 * pi
    # idle：呼吸
    act(arm, 'idle', 48, [('spine', 'X', lambda t: 0.02 * sin(T * t)), ('arm_L', 'X', lambda t: 0.05 * sin(T * t + 1)), ('arm_R', 'X', lambda t: -0.05 * sin(T * t + 1)),
        ('head', 'X', lambda t: -0.02 * sin(T * t)), ('hips', 'loc', lambda t: (0, 0, 0.006 * sin(T * t * 2)))])
    # walk
    A = 0.75
    act(arm, 'walk', 24, [
        ('thigh_L', 'X', lambda t: -A * sin(T * t)), ('thigh_R', 'X', lambda t: A * sin(T * t)),
        ('shin_L', 'X', lambda t: 0.9 * max(0, sin(T * t + 1.4))), ('shin_R', 'X', lambda t: 0.9 * max(0, -sin(T * t + 1.4))),
        ('arm_L', 'X', lambda t: 0.7 * sin(T * t)), ('arm_R', 'X', lambda t: -0.7 * sin(T * t)),
        ('fore_L', 'X', lambda t: -0.5 - 0.3 * sin(T * t)), ('fore_R', 'X', lambda t: -0.5 + 0.3 * sin(T * t)),
        ('spine', 'Z', lambda t: 0.1 * sin(T * t)), ('hips', 'Z', lambda t: -0.08 * sin(T * t)),
        ('hips', 'loc', lambda t: (0, 0, 0.035 * abs(sin(T * t)) - 0.01))])
    # attack：振りかぶって斬る
    def ar(t):
        if t < 0.3: return 1.2 * (t / 0.3)
        if t < 0.5: return 1.2 - 3.5 * ((t - 0.3) / 0.2)
        return -2.3 + 2.3 * ((t - 0.5) / 0.5)
    act(arm, 'attack', 20, [('arm_R', 'X', ar), ('fore_R', 'X', lambda t: -0.3 - 0.5 * sin(pi * min(1, t * 1.6))), ('spine', 'Z', lambda t: (-0.25 * t / 0.3 if t < 0.3 else (-0.25 + 0.7 * (t - 0.3) / 0.2 if t < 0.5 else 0.45 * (1 - (t - 0.5) / 0.5)))),
        ('arm_L', 'X', lambda t: -0.4), ('thigh_L', 'X', lambda t: -0.3 * sin(pi * t)), ('thigh_R', 'X', lambda t: 0.3 * sin(pi * t))])
    # cast：両腕を掲げる
    act(arm, 'cast', 30, [('arm_R', 'X', lambda t: -2.4 * sin(pi * min(1, t * 1.2)) ** 0.5), ('arm_L', 'X', lambda t: -2.2 * sin(pi * min(1, t * 1.2)) ** 0.5),
        ('fore_R', 'X', lambda t: -0.4), ('fore_L', 'X', lambda t: -0.4), ('spine', 'X', lambda t: -0.15 * sin(pi * t)), ('head', 'X', lambda t: -0.2 * sin(pi * t))])
    # death
    act(arm, 'death', 30, [('hips', 'X', lambda t: min(1.0, t * 1.4) * 1.45), ('hips', 'loc', lambda t: (0, 0, -0.6 * min(1.0, t * 1.4) ** 1.5)),
        ('arm_L', 'X', lambda t: -1.2 * min(1, t * 2)), ('arm_R', 'X', lambda t: -1.0 * min(1, t * 2)), ('head', 'X', lambda t: 0.4 * min(1, t * 2))])
    arm.animation_data.action = None

if __name__ == '__main__':
    arm = build_human(); make_anims(arm)
    import os
    out = '/home/claude/hex86h/godot/assets/m3d/human.glb'
    export_glb(out, anim=True)
    print('OK', os.path.getsize(out))
