import bpy, bmesh, math, random, sys
from mathutils import Vector, Euler
import bpy_extras

S = 2.0                      # 描画倍率（ゲームの1ピクセル = S ピクセル）
PXU = 45.2548 * S            # 1マスあたりのピクセル（1マス=64x32 の菱形）

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.cycles.max_bounces = 4
    sc.cycles.diffuse_bounces = 3
    return sc

# ---------------------------------------------------------------- 材質
def _n(nt, t, **kw):
    n = nt.nodes.new(t)
    for k, v in kw.items():
        setattr(n, k, v)
    return n

def mat_stone(name='stone', base=(0.36, 0.35, 0.33), moss=0.55, scale=1.0, brick=True, wet=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = _n(nt, 'ShaderNodeOutputMaterial'); bs = _n(nt, 'ShaderNodeBsdfPrincipled')
    tc = _n(nt, 'ShaderNodeTexCoord')
    mp = _n(nt, 'ShaderNodeMapping'); mp.inputs['Scale'].default_value = (scale, scale, scale)
    mp.inputs['Rotation'].default_value = (math.pi/2, 0, 0) if brick else (0,0,0)
    nt.links.new(tc.outputs['Object'], mp.inputs['Vector'])
    big = _n(nt, 'ShaderNodeTexNoise'); big.inputs['Scale'].default_value = 1.6; big.inputs['Detail'].default_value = 8
    mid = _n(nt, 'ShaderNodeTexNoise'); mid.inputs['Scale'].default_value = 9.0; mid.inputs['Detail'].default_value = 10
    fine = _n(nt, 'ShaderNodeTexNoise'); fine.inputs['Scale'].default_value = 70.0; fine.inputs['Detail'].default_value = 6
    for t in (big, mid, fine):
        nt.links.new(mp.outputs['Vector'], t.inputs['Vector'])
    if brick:
        br = _n(nt, 'ShaderNodeTexBrick')
        br.inputs['Scale'].default_value = 2.6; br.inputs['Mortar Size'].default_value = 0.035
        br.inputs['Mortar Smooth'].default_value = 0.1; br.inputs['Bias'].default_value = 0.0
        br.inputs['Brick Width'].default_value = 0.6; br.inputs['Row Height'].default_value = 0.28
        br.inputs['Color1'].default_value = (base[0]*1.15, base[1]*1.15, base[2]*1.12, 1)
        br.inputs['Color2'].default_value = (base[0]*0.7, base[1]*0.7, base[2]*0.68, 1)
        br.inputs['Mortar'].default_value = (base[0]*0.35, base[1]*0.34, base[2]*0.32, 1)
        nt.links.new(mp.outputs['Vector'], br.inputs['Vector'])
        col = br.outputs['Color']
        hgt = br.outputs['Fac']
    else:
        ramp = _n(nt, 'ShaderNodeValToRGB')
        ramp.color_ramp.elements[0].color = (base[0]*0.45, base[1]*0.45, base[2]*0.45, 1)
        ramp.color_ramp.elements[1].color = (base[0]*1.2, base[1]*1.2, base[2]*1.15, 1)
        nt.links.new(big.outputs['Fac'], ramp.inputs['Fac'])
        col = ramp.outputs['Color']
        hgt = big.outputs['Fac']
    # 色むら
    mixc = _n(nt, 'ShaderNodeMix'); mixc.data_type = 'RGBA'; mixc.blend_type = 'MULTIPLY'
    mixc.inputs['Factor'].default_value = 0.9
    nt.links.new(col, mixc.inputs[6])
    gray = _n(nt, 'ShaderNodeValToRGB')
    gray.color_ramp.elements[0].color = (0.45, 0.43, 0.42, 1); gray.color_ramp.elements[1].color = (1.15, 1.12, 1.08, 1)
    nt.links.new(mid.outputs['Fac'], gray.inputs['Fac'])
    nt.links.new(gray.outputs['Color'], mixc.inputs[7])
    # 汚れ（AO：隅に溜まる）
    ao = _n(nt, 'ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value = 0.7
    dirt = _n(nt, 'ShaderNodeMix'); dirt.data_type = 'RGBA'; dirt.blend_type = 'MULTIPLY'
    nt.links.new(mixc.outputs[2], dirt.inputs[6])
    dk = _n(nt, 'ShaderNodeMix'); dk.data_type = 'RGBA'
    dk.inputs[6].default_value = (0.05, 0.045, 0.04, 1); dk.inputs[7].default_value = (1, 1, 1, 1)
    nt.links.new(ao.outputs['AO'], dk.inputs['Factor'])
    nt.links.new(dk.outputs[2], dirt.inputs[7])
    dirt.inputs['Factor'].default_value = 1.0
    # 苔：上向きの面と低い場所＋ノイズ
    geo = _n(nt, 'ShaderNodeNewGeometry')
    sep = _n(nt, 'ShaderNodeSeparateXYZ')
    nt.links.new(geo.outputs['Normal'], sep.inputs['Vector'])
    zc = _n(nt, 'ShaderNodeMapRange'); zc.inputs['From Min'].default_value = 0.25; zc.inputs['From Max'].default_value = 0.95
    nt.links.new(sep.outputs['Z'], zc.inputs['Value'])
    sepp = _n(nt, 'ShaderNodeSeparateXYZ'); nt.links.new(tc.outputs['Object'], sepp.inputs['Vector'])
    lowz = _n(nt, 'ShaderNodeMapRange'); lowz.inputs['From Min'].default_value = 0.2; lowz.inputs['From Max'].default_value = 1.6
    lowz.inputs['To Min'].default_value = 1.0; lowz.inputs['To Max'].default_value = 0.0
    nt.links.new(sepp.outputs['Z'], lowz.inputs['Value'])
    mm = _n(nt, 'ShaderNodeMath'); mm.operation = 'ADD'
    nt.links.new(zc.outputs['Result'], mm.inputs[0]); nt.links.new(lowz.outputs['Result'], mm.inputs[1])
    m2 = _n(nt, 'ShaderNodeMath'); m2.operation = 'MULTIPLY'
    nt.links.new(mm.outputs['Value'], m2.inputs[0]); nt.links.new(mid.outputs['Fac'], m2.inputs[1])
    m3 = _n(nt, 'ShaderNodeMath'); m3.operation = 'MULTIPLY'; m3.inputs[1].default_value = moss * 2.2
    nt.links.new(m2.outputs['Value'], m3.inputs[0])
    msk = _n(nt, 'ShaderNodeMath'); msk.operation = 'SMOOTH_MAX' if False else 'MULTIPLY'; msk.inputs[1].default_value = 1.0
    nt.links.new(m3.outputs['Value'], msk.inputs[0])
    clamp = _n(nt, 'ShaderNodeClamp'); nt.links.new(msk.outputs['Value'], clamp.inputs['Value'])
    mossc = _n(nt, 'ShaderNodeMix'); mossc.data_type = 'RGBA'
    nt.links.new(clamp.outputs['Result'], mossc.inputs['Factor'])
    nt.links.new(dirt.outputs[2], mossc.inputs[6])
    mg = _n(nt, 'ShaderNodeValToRGB')
    mg.color_ramp.elements[0].color = (0.05, 0.1, 0.03, 1); mg.color_ramp.elements[1].color = (0.18, 0.3, 0.07, 1)
    nt.links.new(fine.outputs['Fac'], mg.inputs['Fac'])
    nt.links.new(mg.outputs['Color'], mossc.inputs[7])
    nt.links.new(mossc.outputs[2], bs.inputs['Base Color'])
    # 凹凸
    bump = _n(nt, 'ShaderNodeBump'); bump.inputs['Strength'].default_value = 1.4; bump.inputs['Distance'].default_value = 0.05
    h2 = _n(nt, 'ShaderNodeMath'); h2.operation = 'ADD'
    nt.links.new(hgt, h2.inputs[0]); nt.links.new(fine.outputs['Fac'], h2.inputs[1])
    nt.links.new(h2.outputs['Value'], bump.inputs['Height'])
    bev = _n(nt, 'ShaderNodeBevel'); bev.inputs['Radius'].default_value = 0.025; bev.samples = 4
    nt.links.new(bev.outputs['Normal'], bump.inputs['Normal'])
    nt.links.new(bump.outputs['Normal'], bs.inputs['Normal'])
    rr = _n(nt, 'ShaderNodeMath'); rr.operation = 'SUBTRACT'; rr.inputs[0].default_value = 0.92 - wet * 0.5
    nt.links.new(clamp.outputs['Result'], rr.inputs[1])
    nt.links.new(rr.outputs['Value'], bs.inputs['Roughness'])
    nt.links.new(bs.outputs['BSDF'], out.inputs['Surface'])
    return m

def mat_wood(name='wood', base=(0.2, 0.125, 0.07), rough=0.9, rot=0.5):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = _n(nt, 'ShaderNodeOutputMaterial'); bs = _n(nt, 'ShaderNodeBsdfPrincipled')
    tc = _n(nt, 'ShaderNodeTexCoord')
    mp = _n(nt, 'ShaderNodeMapping'); mp.inputs['Scale'].default_value = (2.0, 2.0, 0.35)  # 木目は縦に長く
    nt.links.new(tc.outputs['Object'], mp.inputs['Vector'])
    wv = _n(nt, 'ShaderNodeTexWave'); wv.wave_type = 'BANDS'; wv.inputs['Scale'].default_value = 7; wv.inputs['Distortion'].default_value = 5; wv.inputs['Detail'].default_value = 4
    nt.links.new(mp.outputs['Vector'], wv.inputs['Vector'])
    nz = _n(nt, 'ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 18; nz.inputs['Detail'].default_value = 8
    nt.links.new(mp.outputs['Vector'], nz.inputs['Vector'])
    ramp = _n(nt, 'ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = (base[0]*0.35, base[1]*0.35, base[2]*0.35, 1)
    ramp.color_ramp.elements[1].color = (base[0]*1.3, base[1]*1.25, base[2]*1.2, 1)
    mx = _n(nt, 'ShaderNodeMath'); mx.operation = 'MULTIPLY_ADD'; mx.inputs[1].default_value = 0.6; 
    nt.links.new(wv.outputs['Fac'], mx.inputs[0]); nt.links.new(nz.outputs['Fac'], mx.inputs[2])
    nt.links.new(mx.outputs['Value'], ramp.inputs['Fac'])
    ao = _n(nt, 'ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value = 0.5
    mu = _n(nt, 'ShaderNodeMix'); mu.data_type = 'RGBA'; mu.blend_type = 'MULTIPLY'; mu.inputs['Factor'].default_value = 1.0
    nt.links.new(ramp.outputs['Color'], mu.inputs[6])
    ar = _n(nt, 'ShaderNodeValToRGB'); ar.color_ramp.elements[0].color = (0.1, 0.09, 0.08, 1); ar.color_ramp.elements[1].color = (1, 1, 1, 1)
    nt.links.new(ao.outputs['AO'], ar.inputs['Fac']); nt.links.new(ar.outputs['Color'], mu.inputs[7])
    nt.links.new(mu.outputs[2], bs.inputs['Base Color'])
    bump = _n(nt, 'ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.9
    nt.links.new(wv.outputs['Fac'], bump.inputs['Height'])
    nt.links.new(bump.outputs['Normal'], bs.inputs['Normal'])
    bs.inputs['Roughness'].default_value = rough
    nt.links.new(bs.outputs['BSDF'], out.inputs['Surface'])
    return m

def mat_plain(name, col, metal=0.0, rough=0.7, emit=None, emit_s=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    bs = m.node_tree.nodes['Principled BSDF']
    bs.inputs['Base Color'].default_value = (col[0], col[1], col[2], 1)
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Roughness'].default_value = rough
    if emit:
        bs.inputs['Emission Color'].default_value = (emit[0], emit[1], emit[2], 1)
        bs.inputs['Emission Strength'].default_value = emit_s
    return m

def mat_cloth(name, col, rough=0.95):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; bs = nt.nodes['Principled BSDF']
    tc = _n(nt, 'ShaderNodeTexCoord'); nz = _n(nt, 'ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 25; nz.inputs['Detail'].default_value = 8
    nt.links.new(tc.outputs['Object'], nz.inputs['Vector'])
    ramp = _n(nt, 'ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = (col[0]*0.35, col[1]*0.35, col[2]*0.35, 1); ramp.color_ramp.elements[1].color = (col[0]*1.1, col[1]*1.1, col[2]*1.1, 1)
    nt.links.new(nz.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], bs.inputs['Base Color'])
    bump = _n(nt, 'ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.6
    nt.links.new(nz.outputs['Fac'], bump.inputs['Height']); nt.links.new(bump.outputs['Normal'], bs.inputs['Normal'])
    bs.inputs['Roughness'].default_value = rough
    return m

# ---------------------------------------------------------------- 形
def _fin(o, mat, bevel=0.025, sub=0, smooth=True, disp=0.0, dscale=0.6, shadow=True):
    if bevel > 0:
        b = o.modifiers.new('bev', 'BEVEL'); b.width = bevel; b.segments = 2; b.limit_method = 'ANGLE'
    if sub > 0:
        s = o.modifiers.new('sub', 'SUBSURF'); s.levels = sub; s.render_levels = sub
    if disp > 0:
        tex = bpy.data.textures.new('d', 'CLOUDS'); tex.noise_scale = dscale; tex.noise_depth = 2
        d = o.modifiers.new('dsp', 'DISPLACE'); d.texture = tex; d.strength = disp; d.mid_level = 0.5
    if mat is not None:
        o.data.materials.append(mat)
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    return o

def box(c, size, mat, rot=(0, 0, 0), bevel=0.03, sub=0, disp=0.0, dscale=0.6):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c)
    o = bpy.context.object
    o.scale = size
    o.rotation_euler = rot
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if disp > 0 and sub == 0:
        # 変位用に細かく分割する
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.subdivide(number_cuts=6)
        bpy.ops.object.mode_set(mode='OBJECT')
    return _fin(o, mat, bevel, sub, True, disp, dscale)

def cyl(c, r, h, mat, rot=(0, 0, 0), seg=16, bevel=0.02, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=h, location=c)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r, radius2=r2, depth=h, location=c)
    o = bpy.context.object
    o.rotation_euler = rot
    return _fin(o, mat, bevel, 0, True)

def beam(p0, p1, r, mat, sq=True):
    p0 = Vector(p0); p1 = Vector(p1)
    d = p1 - p0; L = d.length
    bpy.ops.mesh.primitive_cube_add(size=1, location=tuple((p0 + p1) / 2))
    o = bpy.context.object
    o.scale = (r * 2, r * 2, L)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = q
    return _fin(o, mat, 0.012, 0, False, 0.012, 0.15)

def sphere(c, r, mat, scale=(1, 1, 1), sub=3):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=c)
    o = bpy.context.object; o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _fin(o, mat, 0, 0, True)

def jag_wall(x0, y0, x1, y1, h, th, mat, rng, step=0.38, broken=0.45, base_h=0.5):
    """崩れた壁：細い柱の並びを高さをばらつかせて作る。(x0,y0)-(x1,y1)が壁の中心線"""
    p0 = Vector((x0, y0, 0)); p1 = Vector((x1, y1, 0))
    L = (p1 - p0).length
    n = max(1, int(L / step))
    d = (p1 - p0) / L
    ang = math.atan2(d.y, d.x)
    objs = []
    for i in range(n):
        c = p0 + d * (L * (i + 0.5) / n)
        hh = h
        r = rng.random()
        if r < broken:
            hh = h * rng.uniform(0.2, 0.85)
        hh = max(hh, base_h)
        o = box((c.x, c.y, hh / 2), (L / n * 1.01, th, hh), mat, (0, 0, ang), 0.04, 0, 0.05, 0.4)
        objs.append(o)
    return objs

# ---------------------------------------------------------------- 描画
def setup_scene(res_w, res_h, samples=64, moon=(0.62, 0.72, 1.0), moon_e=2.4, amb_e=0.8):
    sc = bpy.context.scene
    sc.render.resolution_x = res_w; sc.render.resolution_y = res_h
    sc.cycles.samples = samples
    w = bpy.data.worlds.new('w'); w.use_nodes = True
    bg = w.node_tree.nodes['Background']
    bg.inputs['Color'].default_value = (0.20, 0.24, 0.36, 1); bg.inputs['Strength'].default_value = amb_e
    sc.world = w
    # 月（左奥上から：影は手前右へ落ちる）
    bpy.ops.object.light_add(type='SUN', location=(-6, 6, 9))
    s = bpy.context.object; s.data.energy = moon_e; s.data.color = moon; s.data.angle = math.radians(6)
    s.rotation_euler = (math.radians(52), math.radians(8), math.radians(-135))
    # 弱い暖色の補助光（松明の名残）
    bpy.ops.object.light_add(type='SUN', location=(6, -6, 4))
    s2 = bpy.context.object; s2.data.energy = 0.35; s2.data.color = (1.0, 0.7, 0.45); s2.data.angle = math.radians(25)
    s2.rotation_euler = (math.radians(70), 0, math.radians(45))
    # 影を受ける地面（透明背景に影だけ落とす）
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, -0.001))
    g = bpy.context.object; g.is_shadow_catcher = True
    # カメラ：ゲームと同じ 2:1 の斜め見下ろし（Blender X=ゲームx, Y=-ゲームy）
    bpy.ops.object.camera_add(location=(30, -30, 30 * math.sqrt(2) * math.tan(math.radians(30))))
    c = bpy.context.object
    c.data.type = 'ORTHO'
    c.data.ortho_scale = res_w / PXU
    c.data.clip_end = 400
    d = Vector((0, 0, 0)) - c.location
    c.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sc.camera = c
    return c

def anchor_px(cam, res_w, res_h, shift_y):
    """原点（足元）の画素位置。cam.data.shift_y を使って画像の下寄りに置く"""
    cam.data.shift_y = shift_y
    bpy.context.view_layer.update()
    sc = bpy.context.scene
    co = bpy_extras.object_utils.world_to_camera_view(sc, cam, Vector((0, 0, 0)))
    return co.x * res_w, (1.0 - co.y) * res_h

def render(path, res_w, res_h, shift_y=0.18):
    cam = bpy.context.scene.camera
    ax, ay = anchor_px(cam, res_w, res_h, shift_y)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return ax / S, ay / S, res_w / S, res_h / S   # ゲーム側の画素（1倍）

CATS = {'st': 'stone', 'st2': 'stone', 'cs': 'stone', 'ts': 'stone', 'ts2': 'stone', 'gs': 'stone', 'pl': 'plaster',
        'wd': 'wood', 'wd2': 'wood2', 'rf': 'roof', 'cw': 'wood', 'cw2': 'wood2', 'w1': 'wood', 'w2': 'wood2', 'bark': 'bark',
        'dark': 'dark', 'dark2': 'dark', 'cd': 'dark', 'td': 'dark', 'soil': 'soil', 'iron': 'iron', 'glow': 'glow', 'sack': 'cloth', 'rust': 'rust', 'eye': 'eye', 'win': 'win', 'bone': 'bone', 'body': 'trainbody', 'cut': 'stone', 'banner': 'banner', 'gold': 'gold'}

KEEP = {'skin','tunic','armor','leather','hair','eyeg','orbg','cloak','bonec','fur','chitin','slime','ectoplasm','claw','bone','ecto','gold'}

def export_glb(path, anim=False):
    """作ったものをglTF(.glb)で書き出す。材質名はゲーム側の材質種別に置き換える（Godotで質感を割り当て直す）"""
    for o in list(bpy.context.scene.objects):
        if o.type == 'MESH':
            for ms in o.material_slots:
                if ms.material:
                    nm0 = ms.material.name.split('.')[0]
                    ms.material.name = CATS.get(nm0, nm0 if nm0 in KEEP else 'stone')
            if o.hide_viewport or o.display_type == 'WIRE':
                o.hide_viewport = True
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_apply=True, use_visible=True,
                              export_yup=True, export_materials='EXPORT', export_cameras=False, export_lights=False, **(dict(export_animations=True, export_animation_mode='ACTIONS', export_force_sampling=True, export_skins=True) if anim else dict(export_animations=False)))
