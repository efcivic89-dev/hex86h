"""敵の情報の枠（種類ごとに形がちがう）と、精鋭の飾り"""
import sys, os; sys.path.insert(0, '/home/claude/bl')
from sc import *
from math import sin, cos, pi
D = '/home/claude/hex86h/godot/assets/m4'; O = '/home/claude/hex86h/godot/assets/hud'
CX, R = -3.86, .70
def mat(n, col, c2, rough=.35, metal=1.0, em=0, sc_=6, bump=.35):
    m = bpy.data.materials.new(n); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; tc = nt.nodes.new('ShaderNodeTexCoord'); no = nt.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value = sc_; no.inputs['Detail'].default_value = 7; nt.links.new(tc.outputs['Object'], no.inputs[0]); mr = nt.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value = .36; mr.inputs[2].default_value = .62; nt.links.new(no.outputs[0], mr.inputs[0]); mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.inputs[6].default_value = (*c2, 1); mx.inputs[7].default_value = (*col, 1); nt.links.new(mr.outputs[0], mx.inputs[0]); ao = nt.nodes.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value = .22; m2 = nt.nodes.new('ShaderNodeMix'); m2.data_type = 'RGBA'; m2.blend_type = 'MULTIPLY'; m2.inputs[0].default_value = .85; nt.links.new(mx.outputs[2], m2.inputs[6]); nt.links.new(ao.outputs[0], m2.inputs[7]); nt.links.new(m2.outputs[2], b.inputs['Base Color']); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal; bp = nt.nodes.new('ShaderNodeBump'); bp.inputs[0].default_value = bump; bp.inputs[1].default_value = .05; nt.links.new(no.outputs[0], bp.inputs['Height']); nt.links.new(bp.outputs[0], b.inputs['Normal'])
    if em: b.inputs['Emission Color'].default_value = (*col, 1); b.inputs['Emission Strength'].default_value = em
    return m
def cur(pts, rad, m, cyc=False, tip=None):
    c = bpy.data.curves.new('c', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = 1; c.bevel_resolution = 5; c.use_fill_caps = True; s = c.splines.new('NURBS'); s.points.add(len(pts) - 1); s.use_cyclic_u = cyc; s.use_endpoint_u = not cyc; s.order_u = 3; s.resolution_u = 10
    for i, p in enumerate(pts): s.points[i].co = (*p, 1); s.points[i].radius = rad[i] if hasattr(rad, '__len__') else rad
    o = bpy.data.objects.new('c', c); bpy.context.collection.objects.link(o); c.materials.append(m); return o
def ring(r, t, m, z=0, sq=1.0): bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=t, major_segments=96, minor_segments=20, location=(CX, 0, z)); o = bpy.context.object; o.scale = (1, 1, sq); o.data.materials.append(m); [setattr(p, 'use_smooth', True) for p in o.data.polygons]; return o
def ball(p, s, m): bpy.ops.mesh.primitive_uv_sphere_add(radius=1, segments=32, ring_count=20, location=p); o = bpy.context.object; o.scale = s; o.data.materials.append(m); [setattr(q, 'use_smooth', True) for q in o.data.polygons]; return o
def cone(a, b, r, m, bend=(0, 0, 0), r2=.004): a, b, k = Vector(a), Vector(b), Vector(bend); return cur([a, a.lerp(b, .35) + k * .8, a.lerp(b, .7) + k, b], [r, r * .8, r * .45, r2], m)
def skull(p, s, rz=0, tilt=.15):
    ob = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=D + '/skull1.glb'); m = bpy.data.materials.get('skm')
    if m is None:
        m = bpy.data.materials.new('skm'); m.use_nodes = True; nt = m.node_tree; t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(D + '/skull1_a.webp'); nt.links.new(t.outputs[0], nt.nodes['Principled BSDF'].inputs['Base Color']); nn = nt.nodes.new('ShaderNodeTexImage'); nn.image = bpy.data.images.load(D + '/skull1_n.webp'); nn.image.colorspace_settings.name = 'Non-Color'; k = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(nn.outputs[0], k.inputs[1]); nt.links.new(k.outputs[0], nt.nodes['Principled BSDF'].inputs['Normal']); nt.nodes['Principled BSDF'].inputs['Roughness'].default_value = .6
    e = bpy.data.objects.new('e', None); bpy.context.collection.objects.link(e)
    for o in [o for o in bpy.data.objects if o not in ob]:
        if o.type == 'MESH':
            if o.name.startswith('Ico'): bpy.data.objects.remove(o); continue
            o.data.materials.clear(); o.data.materials.append(m)
        if o != e and o.parent is None: o.parent = e
    e.scale = (s,) * 3; e.location = p; e.rotation_euler = (-pi / 2 + tilt + pi, pi, rz) if False else (-pi / 2 + tilt, 0, rz); return e
def base(m, m2, th=.052, open_=True):
    ring(R, .115, m, 0, .8); ring(R - .10, .035, m2, .05); ring(R + .11, .030, m2, .03)
    for s in (1, -1): cur([(CX + .62, s * .30, 0), (-3.05, s * .215, 0), (0, s * .215, 0), (4.0, s * .215, 0)], th, m); cur([(-3.0, s * .165, .05), (0, s * .165, .05), (4.1, s * .165, .05)], .014, m2)
    cur([(4.0, .23, 0), (4.22, .13, 0), (4.30, 0, 0), (4.22, -.13, 0), (4.0, -.23, 0)], th * 1.1, m)
def scene(w, h, sx):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.samples = 48; s.cycles.use_denoising = True; s.render.film_transparent = True; s.render.resolution_x, s.render.resolution_y = w, h; s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGBA'; s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'AgX - Punchy'; s.view_settings.exposure = .5
    c = bpy.data.cameras.new('c'); c.type = 'ORTHO'; c.ortho_scale = sx; o = bpy.data.objects.new('c', c); o.location = (0, 0, 10); bpy.context.collection.objects.link(o); s.camera = o; w_ = s.world; w_.use_nodes = True; bg = next((n for n in w_.node_tree.nodes if n.type == 'BACKGROUND'), None) or w_.node_tree.nodes.new('ShaderNodeBackground'); bg.inputs[0].default_value = (.25, .27, .33, 1); bg.inputs[1].default_value = .7
    ou = next((n for n in w_.node_tree.nodes if n.type == 'OUTPUT_WORLD'), None) or w_.node_tree.nodes.new('ShaderNodeOutputWorld'); w_.node_tree.links.new(bg.outputs[0], ou.inputs[0])
    for p, e, c_, sz in (((-6, 6, 6), 900, (1, .9, .75), 3), ((5, 5, 5), 500, (1, .85, .65), 3), ((0, -6, 4), 180, (.5, .6, 1), 4)): l = bpy.data.lights.new('l', 'AREA'); l.energy = e; l.color = c_; l.size = sz; q = bpy.data.objects.new('l', l); q.location = p; q.rotation_euler = (-Vector(p)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.collection.objects.link(q)
P = lambda a, r, z=0: (CX + cos(a) * r, sin(a) * r, z)
def f_undead():
    m = mat('bone', (.72, .64, .48), (.30, .23, .14), .6, 0, 0, 5, .6); g = mat('g', (.55, .34, .12), (.16, .08, .03)); base(m, g); skull((CX, .80, .02), 1.9); [cone(P(a, .74), P(a + s * .10, 1.16), .055, m, (0, .03, 0)) for a, s in ((pi / 2 + .75, 1), (pi / 2 - .75, -1), (pi / 2 + 1.15, 1), (pi / 2 - 1.15, -1), (-pi / 2 + .5, -1), (-pi / 2 - .5, 1))]
    for i in range(9): x = -2.7 + i * .8; [ball((x, s * .215, 0), (.07, .075, .07), m) for s in (1, -1)]
    skull((4.42, 0, .02), 1.35, -.5)
def f_beast():
    m = mat('br', (.62, .36, .15), (.18, .08, .03), .35); h = mat('horn', (.55, .45, .30), (.12, .08, .05), .4, 0, 0, 8, .5); base(m, h)
    for s in (1, -1): cur([P(pi / 2 + s * .5, .72), P(pi / 2 + s * .75, 1.05), P(pi / 2 + s * .45, 1.32), P(pi / 2 + s * .12, 1.36)], [.11, .085, .05, .005], h); [cone((4.05 + i * .02, s * (.10 + i * .1), .05), (4.75 - i * .12, s * (.02 + i * .22), .1), .055, h, (0, s * .05, 0)) for i in range(2)]
    [cone(P(-pi / 2 + a, .72), P(-pi / 2 + a * 1.1, 1.05), .05, h) for a in (-.7, -.25, .25, .7)]; [ball((x, 0 + s * .215, .02), (.10, .07, .06), m) for x in (-2, 0, 2) for s in (1, -1)]
def f_spirit():
    m = mat('sv', (.62, .74, .86), (.16, .24, .36), .22); g = mat('gl', (.35, .75, 1), (.2, .5, .9), .3, 0, 2.2); base(m, g, .04)
    for s in (1, -1):
        cur([P(pi / 2 + s * .3, .78), P(pi / 2 + s * .9, 1.05), P(pi / 2 + s * 1.3, 1.25), P(pi / 2 + s * 1.15, 1.5), P(pi / 2 + s * .95, 1.3)], [.05, .045, .035, .022, .004], m); cur([P(-pi / 2 + s * .3, .78), P(-pi / 2 + s * .8, 1.0), P(-pi / 2 + s * .6, 1.2)], [.045, .03, .004], m); cur([(4.1, s * .16, 0), (4.5, s * .34, 0), (4.72, s * .12, 0), (4.5, s * .06, 0)], [.045, .035, .02, .004], m); cur([(-2.6, s * .22, .03), (-2.2, s * .38, .03), (-1.8, s * .30, .03), (-2.0, s * .23, .03)], [.012, .026, .02, .004], m)
    ball((CX, .86, .06), (.085, .15, .06), g); ball((4.40, 0, .05), (.12, .07, .05), g)
def f_demon():
    m = mat('ir', (.20, .16, .16), (.05, .03, .03), .35); r = mat('rd', (1, .16, .04), (.5, .03, .01), .3, 0, 2.0); h = mat('hn', (.16, .07, .05), (.04, .02, .02), .28, .2, 0, 10, .6); base(m, r)
    for s in (1, -1): cur([P(pi / 2 + s * .55, .70), P(pi / 2 + s * .95, 1.15), P(pi / 2 + s * .72, 1.55), P(pi / 2 + s * .40, 1.62)], [.135, .105, .06, .004], h); [cone((-2.5 + i * 1.1, s * .24, 0), (-2.35 + i * 1.1, s * .50, .02), .05, m) for i in range(6)]; cone((4.1, s * .1, .02), (4.72, s * .34, .05), .07, h, (0, -s * .06, 0))
    [cone(P(-pi / 2 + a, .74), P(-pi / 2 + a, 1.02 + .10 * (a == 0)), .06, m) for a in (-.8, -.4, 0, .4, .8)]; ball((CX, .84, .08), (.09, .09, .07), r); cone((4.2, 0, .03), (4.78, 0, .03), .06, m)
def f_stone():
    m = mat('st', (.46, .46, .45), (.16, .17, .18), .85, 0, 0, 7, .9); g = mat('ru', (.45, .85, 1), (.2, .5, .7), .4, 0, 1.6); base(m, m, .06)
    for i in range(10): a = i * pi / 5; bpy.ops.mesh.primitive_cube_add(size=1, location=P(a, .84)); o = bpy.context.object; o.scale = (.20, .30, .18); o.rotation_euler = (0, 0, a); o.data.materials.append(m); b = o.modifiers.new('b', 'BEVEL'); b.width = .035; b.segments = 3
    for i in range(7):
        for s in (1, -1): bpy.ops.mesh.primitive_cube_add(size=1, location=(-2.75 + i * 1.08, s * .24, 0)); o = bpy.context.object; o.scale = (.98, .13, .14); o.data.materials.append(m); b = o.modifiers.new('b', 'BEVEL'); b.width = .03; b.segments = 3; cur([(-2.95 + i * 1.08, s * .24, .075), (-2.85 + i * 1.08, s * .27, .075), (-2.75 + i * 1.08, s * .22, .075)], .010, g)
    ball((4.36, 0, .02), (.16, .16, .10), g); ring_ = ball((4.36, 0, -.04), (.23, .23, .09), m)
def f_dread():      # 怪異：肉と歯
    m = mat('fl', (.42, .07, .06), (.12, .015, .02), .28, 0, 0, 7, .9); t = mat('te', (.82, .74, .55), (.40, .28, .16), .35, 0); base(m, m, .06)
    for i in range(22): a = i * 2 * pi / 22; cone(P(a, .74, .06), P(a + .04, .50, .12), .042, t)
    for s in (1, -1):
        for i in range(17): cone((-2.75 + i * .41, s * .22, .05), (-2.72 + i * .41, s * .12, .10), .030, t)
        cur([(4.1, s * .15, 0), (4.4, s * .30, 0), (4.62, s * .10, 0), (4.78, s * .16, 0)], [.06, .045, .03, .004], m)
        for i in range(4): a = pi / 2 + s * (.62 + i * .17); cur([P(a, 1.08 - .02 * i, -.05), P(a - s * .02, .98, .12), P(a - s * .03, .80, .16), P(a - s * .03, .66, .10)], [.042, .040, .034, .012], t)
    ball((CX, .88, .02), (.17, .12, .09), t); ball((CX, .87, .08), (.07, .07, .06), mat('ey', (.05, .01, .01), (.4, .02, .01), .1, 0)); [cur([P(-pi / 2 + a, .78), P(-pi / 2 + a * 1.1, .95), P(-pi / 2 + a * 1.05, 1.12 + .1 * cos(a * 9))], [.05, .035, .008], m) for a in (-.9, -.5, -.1, .3, .7)]
def f_boss():
    m = mat('go', (.95, .62, .22), (.28, .12, .03), .22); k = mat('bk', (.16, .13, .13), (.04, .03, .03), .35); r = mat('rb', (1, .06, .04), (.4, .0, .01), .1, 0, 1.4); base(m, k, .065); ring(R + .19, .06, k)
    for s in (1, -1):
        cur([P(pi / 2 + s * .5, .8), P(pi / 2 + s * .95, 1.25), P(pi / 2 + s * .70, 1.65), P(pi / 2 + s * .42, 1.68)], [.13, .10, .06, .004], k); [cur([(-2.95 + i * .10, s * .24, .02), (-2.5 + i * .5, s * (.62 - i * .10), .04), (-1.8 + i * .85, s * (.50 - i * .10), .02), (-1.3 + i * .9, s * .25, 0)], [.05, .045, .03, .004], m) for i in range(3)]; cur([(4.0, s * .2, 0), (4.45, s * .52, 0), (4.8, s * .22, 0), (4.62, s * .08, 0)], [.065, .05, .03, .004], m); [ball((x, s * .215, .06), (.05, .05, .04), r) for x in (.8, 1.8, 2.8, 3.6)]
    skull((CX, .86, .06), 2.3); skull((4.42, 0, .06), 1.5, 0); [cone(P(-pi / 2 + a, .88), P(-pi / 2 + a, 1.25 - abs(a) * .2), .07, m) for a in (-.75, -.38, 0, .38, .75)]
def f_elite():     # 精鋭につける翼と冠
    m = mat('go', (1, .70, .26), (.35, .16, .04), .22); r = mat('rb', (1, .5, .1), (.5, .2, .01), .1, 0, 1.6)
    for s in (1, -1):
        for i in range(5): a = pi / 2 + s * (1.02 + i * .20); cur([P(a - s * .15, .80, -.05), P(a, 1.02 + .05 * i, -.03), P(a + s * (.05), 1.42 - .10 * i, -.06)], [.05, .055, .006], m)
    [cone(P(pi / 2 + a, .80, .1), P(pi / 2 + a * .9, 1.15 + .12 * (a == 0), .12), .05, m) for a in (-.36, -.18, 0, .18, .36)]; ball((CX, .88, .16), (.07, .07, .05), r)
F = {k[2:]: v for k, v in list(globals().items()) if k.startswith('f_')}
if __name__ == '__main__':
    from PIL import Image
    ns = sys.argv[1].split(',') if len(sys.argv) > 1 else list(F); L = []
    for n in ns:
        reset(); [bpy.data.materials.remove(x) for x in list(bpy.data.materials)]; F[n](); scene(1000, 340, 10.0); bpy.context.scene.render.filepath = '/tmp/pl.png'; bpy.ops.render.render(write_still=True); i = Image.open('/tmp/pl.png').convert('RGBA'); i.save('%s/plate_%s.webp' % (O, n), quality=88, alpha_quality=92); b = Image.new('RGBA', i.size, (60, 66, 58, 255)); b.alpha_composite(i); L.append(b.convert('RGB').resize((800, 272)))
    o = Image.new('RGB', (1600, 272 * ((len(L) + 1) // 2))); [o.paste(i, (k % 2 * 800, k // 2 * 272)) for k, i in enumerate(L)]; o.save('/home/claude/chk/pl.png')
