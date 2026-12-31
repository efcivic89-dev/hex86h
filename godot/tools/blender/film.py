"""物語の動画：ゲームの3Dモデルを使った短編をBlenderで撮る。 film.py 場面 [秒の一覧=試し撮り]"""
import sys, os, math, random; sys.path.insert(0, '/home/claude/bl')
from sc import *
from math import sin, cos, pi
D = '/home/claude/hex86h/godot/assets/m4'; HUD = '/home/claude/hex86h/godot/assets/hud'; FPS = 8
OUT = '/home/claude/film'; RX, RY = 704, 296
class Shot:
    def __init__(s, dur, fog=(.02, .03, .05), dens=.03, amb=(.03, .04, .07), exp=0.0):
        reset(); s.dur = dur; s.n = int(dur * FPS); s.fog, s.dens = fog, dens; s.sc = bpy.context.scene; s.flames = []; s.cb = []; s.mats = {}
        for c in (bpy.data.actions, bpy.data.images, bpy.data.materials): [c.remove(x) for x in list(c)]
        w = s.sc.world; w.use_nodes = True; bg = w.node_tree.nodes.get('Background') or w.node_tree.nodes.new('ShaderNodeBackground'); o = w.node_tree.nodes.get('World Output') or w.node_tree.nodes.new('ShaderNodeOutputWorld'); w.node_tree.links.new(bg.outputs[0], o.inputs[0]); lp = w.node_tree.nodes.new('ShaderNodeLightPath'); mx = w.node_tree.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.inputs[6].default_value = (*amb, 1); mx.inputs[7].default_value = (*fog, 1); w.node_tree.links.new(lp.outputs['Is Camera Ray'], mx.inputs[0]); w.node_tree.links.new(mx.outputs[2], bg.inputs[0])
        N = w.node_tree; tc = N.nodes.new('ShaderNodeTexCoord'); sp = N.nodes.new('ShaderNodeSeparateXYZ'); N.links.new(tc.outputs['Generated'], sp.inputs[0]); mr = N.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value = -.02; mr.inputs[2].default_value = .55; mr.interpolation_type = 'SMOOTHSTEP'; N.links.new(sp.outputs[2], mr.inputs[0]); mp = N.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1.6, 1.6, 5.0); N.links.new(tc.outputs['Generated'], mp.inputs[0]); no = N.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value = 1.7; no.inputs['Detail'].default_value = 7; no.inputs['Distortion'].default_value = .5; N.links.new(mp.outputs[0], no.inputs[0]); s.sky = mp
        cl = N.nodes.new('ShaderNodeMapRange'); cl.inputs[1].default_value = .36; cl.inputs[2].default_value = .70; cl.inputs[3].default_value = .30; cl.inputs[4].default_value = 1.55; N.links.new(no.outputs[0], cl.inputs[0]); m2 = N.nodes.new('ShaderNodeMix'); m2.data_type = 'RGBA'; m2.inputs[6].default_value = (*fog, 1); m2.inputs[7].default_value = (*[x * .30 for x in fog], 1); N.links.new(mr.outputs[0], m2.inputs[0]); vm = N.nodes.new('ShaderNodeVectorMath'); vm.operation = 'SCALE'; N.links.new(m2.outputs[2], vm.inputs[0]); m3 = N.nodes.new('ShaderNodeMix'); m3.data_type = 'FLOAT'; m3.inputs[2].default_value = 1.0; N.links.new(mr.outputs[0], m3.inputs[0]); mr3 = N.nodes.new('ShaderNodeMapRange'); mr3.inputs[1].default_value = -.02; mr3.inputs[2].default_value = .10; N.links.new(sp.outputs[2], mr3.inputs[0]); N.links.new(mr3.outputs[0], m3.inputs[0]); N.links.new(cl.outputs[0], m3.inputs[3]); N.links.new(m3.outputs[0], vm.inputs['Scale']); N.links.new(vm.outputs[0], mx.inputs[7])
        c = s.sc.cycles; s.sc.render.engine = 'CYCLES'; c.device = 'CPU'; c.samples = int(os.environ.get('SPP', '5')); c.use_adaptive_sampling = True; c.adaptive_threshold = .06; c.use_denoising = True; c.max_bounces = 3; c.diffuse_bounces = 1; c.glossy_bounces = 2; c.transparent_max_bounces = 10; c.caustics_reflective = c.caustics_refractive = False; c.sample_clamp_indirect = 3; c.sample_clamp_direct = 12
        r = s.sc.render; r.resolution_x, r.resolution_y, r.resolution_percentage = RX, RY, 100; r.use_persistent_data = True; r.threads_mode = 'FIXED'; r.threads = int(os.environ.get('THR', '2')); r.use_motion_blur = False; s.sc.view_settings.view_transform = 'AgX'; s.sc.view_settings.look = 'AgX - Medium High Contrast'; s.sc.view_settings.exposure = exp; r.image_settings.file_format = 'JPEG'; r.image_settings.quality = 95
        cd = bpy.data.cameras.new('cam'); s.cam = bpy.data.objects.new('cam', cd); bpy.context.collection.objects.link(s.cam); s.sc.camera = s.cam; cd.clip_end = 900; cd.lens = 35
    def _fog(s, nt, sh, k=1.0):
        out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'); cd = nt.nodes.new('ShaderNodeCameraData'); m = nt.nodes.new('ShaderNodeMath'); m.operation = 'MULTIPLY'; m.inputs[1].default_value = -s.dens * k; e = nt.nodes.new('ShaderNodeMath'); e.operation = 'EXPONENT'; em = nt.nodes.new('ShaderNodeEmission'); em.inputs[0].default_value = (*s.fog, 1); mx = nt.nodes.new('ShaderNodeMixShader')
        nt.links.new(cd.outputs['View Distance'], m.inputs[0]); nt.links.new(m.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], mx.inputs[0]); nt.links.new(em.outputs[0], mx.inputs[1]); nt.links.new(sh, mx.inputs[2]); nt.links.new(mx.outputs[0], out.inputs[0])
    def tmat(s, nm, eye=(1, .25, .05), em=5.0, tint=None, key=''):
        k = nm + str(eye) + str(em) + str(tint) + key
        if k in s.mats: return s.mats[k]
        m = bpy.data.materials.new(k[:40]); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
        def T(x, cs):
            n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load('%s/%s_%s.webp' % (D, nm, x), check_existing=True); n.image.colorspace_settings.name = cs; return n
        a, n, p = T('a', 'sRGB'), T('n', 'Non-Color'), T('p', 'Non-Color'); col = a.outputs[0]
        if tint: mu = nt.nodes.new('ShaderNodeMix'); mu.data_type = 'RGBA'; mu.blend_type = 'MULTIPLY'; mu.inputs[0].default_value = 1; mu.inputs[7].default_value = (*tint, 1); nt.links.new(col, mu.inputs[6]); col = mu.outputs[2]
        nt.links.new(col, b.inputs['Base Color']); nn = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(n.outputs[0], nn.inputs[1]); nt.links.new(nn.outputs[0], b.inputs['Normal']); sp = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(p.outputs[0], sp.inputs[0]); nt.links.new(sp.outputs[1], b.inputs['Roughness']); nt.links.new(sp.outputs[2], b.inputs['Metallic']); mr = nt.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value = .3; mr.inputs[2].default_value = .7; mr.inputs[4].default_value = em; nt.links.new(sp.outputs[0], mr.inputs[0]); nt.links.new(mr.outputs[0], b.inputs['Emission Strength']); b.inputs['Emission Color'].default_value = (*eye, 1)
        s._fog(nt, b.outputs[0]); s.mats[k] = m; return m
    def flat(s, name, col, rough=1.0, em=0, noise=None, metal=0, fog=1.0):
        m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*col, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
        if em: b.inputs['Emission Color'].default_value = (*col, 1); b.inputs['Emission Strength'].default_value = em
        if noise:
            sc_, c2, bump = noise; tc = nt.nodes.new('ShaderNodeTexCoord'); no = nt.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value = sc_; no.inputs['Detail'].default_value = 8; nt.links.new(tc.outputs['Object'], no.inputs[0]); mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.inputs[6].default_value = (*col, 1); mx.inputs[7].default_value = (*c2, 1); cr = nt.nodes.new('ShaderNodeMapRange'); cr.inputs[1].default_value = .35; cr.inputs[2].default_value = .65; nt.links.new(no.outputs[0], cr.inputs[0]); nt.links.new(cr.outputs[0], mx.inputs[0]); nt.links.new(mx.outputs[2], b.inputs['Base Color']); bp = nt.nodes.new('ShaderNodeBump'); bp.inputs[0].default_value = bump; bp.inputs[1].default_value = .3; nt.links.new(no.outputs[0], bp.inputs['Height']); nt.links.new(bp.outputs[0], b.inputs['Normal'])
        s._fog(nt, b.outputs[0], fog); return m
    def add(s, nm, loc=(0, 0, 0), yaw=0, sc=1.0, act=None, start=0, speed=1.0, rev=False, rep=1, eye=(1, .25, .05), em=5.0, tint=None, tilt=(0, 0), hold=None):
        """act: 動きの名前。start: 始まる秒。hold: この割合の姿勢で止める"""
        ac0 = set(bpy.data.actions); ob0 = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath='%s/%s.glb' % (D, nm)); new = [o for o in bpy.data.objects if o not in ob0]; acts = [a for a in bpy.data.actions if a not in ac0]
        for o in list(new):
            if o.name.startswith('Ico'): new.remove(o); bpy.data.objects.remove(o)
        root = bpy.data.objects.new(nm + '_r', None); bpy.context.collection.objects.link(root); arm = None; m = s.tmat(nm, eye, em, tint); root['ms'] = []; ms = []
        for o in new:
            if o.type == 'MESH': o.data.materials.clear(); o.data.materials.append(m); ms.append(o)
            if o.type == 'ARMATURE': arm = o
        for o in new:
            if o.parent is None: o.parent = root
        root.location = loc; root.rotation_euler = (tilt[0], tilt[1], yaw); root.scale = (sc,) * 3
        if arm:
            arm.animation_data_create(); arm.animation_data.action = None
            for t in list(arm.animation_data.nla_tracks): arm.animation_data.nla_tracks.remove(t)
            A = next((a for a in acts if a.name.split('.')[0].split('_Arm')[0] == (act or 'idle')), None) or next((a for a in acts if a.name.startswith(act or 'idle')), None)
            if A:
                tr = arm.animation_data.nla_tracks.new(); L = A.frame_range[1] - A.frame_range[0]; k = FPS / 30.0 / speed
                if hold is not None: s.cb.append((lambda f, st: None, None)); st = tr.strips.new('s', 0, A); st.use_animated_time = False; st.scale = 10000.0; st.frame_start = -hold * L * 10000.0; st.frame_end = st.frame_start + L * 10000.0
                else: st = tr.strips.new('s', 0, A); st.scale = k; st.repeat = rep if rep > 1 else 1; st.use_reverse = rev; d = start * FPS; st.frame_start = d; st.frame_end = d + L * k * max(1, rep); st.extrapolation = 'HOLD'
                if hasattr(st, 'action_slot') and A.slots and st.action_slot is None: st.action_slot = A.slots[0]
        root['x'] = 1; s.last = ms; return root
    def ground(s, col=(.05, .045, .04), c2=(.02, .02, .018), size=60, amp=.25, z=0, seed=0, n=90, scale=.3, bump=.6, flat_r=4.0, center=(0, 0)):
        bpy.ops.mesh.primitive_grid_add(x_subdivisions=n, y_subdivisions=n, size=size, location=(center[0], center[1], 0)); o = bpy.context.object; me = o.data; v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3); q = np.c_[v[:, :2] + np.array(center) + seed * 13.7, np.zeros(len(v))].astype(np.float32); r = np.hypot(v[:, 0], v[:, 1]); v[:, 2] = z + (fbm(q, scale, 4) - .5) * 2 * amp * np.clip((r - flat_r * .4) / flat_r, .12, 1); me.vertices.foreach_set('co', v.ravel()); me.update(); [setattr(p, 'use_smooth', True) for p in me.polygons]; o.data.materials.append(s.flat('gr', col, .95, 0, (3.0, c2, bump))); return o
    def light(s, kind, loc, e, col, size=.5, to=None, spot=None, cam=False):
        l = bpy.data.lights.new('l', kind); l.energy = e; l.color = col
        if kind == 'AREA': l.size = size
        elif kind == 'SUN': l.angle = size
        else: l.shadow_soft_size = size
        if spot: l.spot_size, l.spot_blend = spot
        o = bpy.data.objects.new('l', l); o.location = loc; bpy.context.collection.objects.link(o)
        if to is not None: o.rotation_euler = (Vector(to) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        if not cam: o.visible_camera = o.visible_glossy = False
        return o
    def flick(s, o, e, seed=0, amt=.3): s.on(lambda t: setattr(o.data, 'energy', e * (1 - amt * .5 + amt * .5 * sin(t * 17 + seed) * sin(t * 7.3 + seed * 2))))
    def flame(s, loc, h=1.0, seed=0, power=60, light=True, par=None, em=4.0):
        bpy.ops.mesh.primitive_plane_add(size=1); o = bpy.context.object; o.scale = (h * .43, h, 1); m = bpy.data.materials.new('fl'); m.use_nodes = True; nt = m.node_tree; nt.nodes.remove(nt.nodes['Principled BSDF']); im = nt.nodes.new('ShaderNodeTexImage'); im.image = bpy.data.images.load(HUD + '/fx_flame.webp', check_existing=True); im.extension = 'CLIP'; mp = nt.nodes.new('ShaderNodeMapping'); tc = nt.nodes.new('ShaderNodeTexCoord'); mp.inputs['Scale'].default_value = (1 / 8, 1 / 4, 1); nt.links.new(tc.outputs['UV'], mp.inputs[0]); nt.links.new(mp.outputs[0], im.inputs[0]); em_ = nt.nodes.new('ShaderNodeEmission'); em_.inputs[1].default_value = em; nt.links.new(im.outputs[0], em_.inputs[0]); tr = nt.nodes.new('ShaderNodeBsdfTransparent'); mx = nt.nodes.new('ShaderNodeMixShader'); nt.links.new(im.outputs[1], mx.inputs[0]); nt.links.new(tr.outputs[0], mx.inputs[1]); nt.links.new(em_.outputs[0], mx.inputs[2]); nt.links.new(mx.outputs[0], next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL').inputs[0]); o.data.materials.append(m); o.location = (loc[0], loc[1], loc[2] + h * .48); o.visible_shadow = False; o.visible_diffuse = False
        if par: o.parent = par
        L = s.light('POINT', (loc[0], loc[1], loc[2] + h * .6), power, (1, .45, .14), .15) if light else None
        if L and par: L.parent = par
        def up(t):
            f = int(t * 14 + seed * 5) % 32; mp.inputs['Location'].default_value = ((f % 8) / 8, 1 - (f // 8 + 1) / 4, 0); c = s.cam.matrix_world.translation; w = o.matrix_world.translation; o.rotation_euler = (pi / 2, 0, math.atan2(c.y - w.y, c.x - w.x) + pi / 2) if not par else (pi / 2, 0, 0)
            if L: L.data.energy = power * (.8 + .2 * sin(t * 19 + seed) * sin(t * 7 + seed))
        s.cb.append((lambda t, _: up(t), None)); return o
    def orb(s, loc, r=.06, col=(1, .75, .3), em=40, power=30):
        bpy.ops.mesh.primitive_ico_sphere_add(radius=r, subdivisions=2, location=loc); o = bpy.context.object; o.scale = (.6, .5, 1.3); m = bpy.data.materials.new('o'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (0, 0, 0, 1); b.inputs['Emission Color'].default_value = (*col, 1); b.inputs['Emission Strength'].default_value = em; o.data.materials.append(m); L = s.light('POINT', (0, 0, 0), power, col, .1); L.parent = o; o['L'] = 1; o.visible_shadow = False; return o, L, b
    def motes(s, n, box, col=(1, .5, .2), em=12, r=.012, vz=.3, seed=1):
        rr = random.Random(seed); m = bpy.data.materials.new('mo'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (0, 0, 0, 1); b.inputs['Emission Color'].default_value = (*col, 1); b.inputs['Emission Strength'].default_value = min(em * .28, 4); r *= .62; me = None; L = []
        for i in range(n):
            if me is None: bpy.ops.mesh.primitive_ico_sphere_add(radius=1, subdivisions=1); o = bpy.context.object; me = o.data; me.materials.append(m)
            else: o = bpy.data.objects.new('m', me); bpy.context.collection.objects.link(o)
            o.visible_shadow = o.visible_diffuse = o.visible_glossy = False; q = r * rr.uniform(.5, 1.6); o.scale = (q, q, q); L.append((o, [rr.uniform(box[k], box[k + 3]) for k in range(3)], rr.random() * 6, rr.uniform(.5, 1.5)))
        H = box[5] - box[2]
        def up(t):
            for o, p, ph, v in L: q = Vector((p[0] + .25 * sin(t * v + ph), p[1] + .25 * cos(t * v * .8 + ph), box[2] + (p[2] - box[2] + vz * v * t) % H)); o.location = q; o.hide_render = (q - s.cam.location).length < 1.6
        s.on(up)
    def moon(s, loc, r=6, col=(.7, .8, 1), em=2.2):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=48, ring_count=24, location=loc); o = bpy.context.object; m = bpy.data.materials.new('mn'); m.use_nodes = True; nt = m.node_tree; nt.nodes.remove(nt.nodes['Principled BSDF']); e = nt.nodes.new('ShaderNodeEmission'); no = nt.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value = .35; no.inputs['Detail'].default_value = 6; tc = nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(tc.outputs['Object'], no.inputs[0]); cr = nt.nodes.new('ShaderNodeMapRange'); cr.inputs[1].default_value = .3; cr.inputs[2].default_value = .7; cr.inputs[3].default_value = em * .45; cr.inputs[4].default_value = em; nt.links.new(no.outputs[0], cr.inputs[0]); nt.links.new(cr.outputs[0], e.inputs[1]); e.inputs[0].default_value = (*col, 1); nt.links.new(e.outputs[0], next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL').inputs[0]); o.data.materials.append(m); o.visible_shadow = o.visible_diffuse = False; [setattr(p, 'use_smooth', True) for p in o.data.polygons]; return o
    def on(s, f): s.cb.append((lambda t, _: f(t), None))
    def look(s, f):   # f(t) → (位置, 注視点, 焦点距離)
        def up(t): p, a, l = f(t); s.cam.location = p; s.cam.rotation_euler = (Vector(a) - Vector(p)).to_track_quat('-Z', 'Y').to_euler(); s.cam.data.lens = l; bpy.context.view_layer.update()
        s.cb.insert(0, (lambda t, _: up(t), None))
    def render(s, name, only=None):
        os.makedirs('%s/%s' % (OUT, name), exist_ok=True)
        for i in (range(s.n) if only is None else [int(x * FPS) for x in only]):
            fp = '%s/%s/%04d.jpg' % (OUT, name, i)
            if only is None and os.path.exists(fp): continue
            s.sc.frame_set(i)
            for f, _ in s.cb: f(i / FPS, None)
            s.sc.render.filepath = fp if only is None else '%s/t_%s_%02d.jpg' % (OUT, name, i); bpy.ops.render.render(write_still=True)
E3 = lambda t: t * t * (3 - 2 * t)
ss = lambda a, b, t: E3(min(1, max(0, (t - a) / (b - a))))
mix = lambda a, b, k: tuple(np.array(a, float) * (1 - k) + np.array(b, float) * k)
S = {}
def shot(f): S[f.__name__] = f; return f
def island(s, par):    # 空に浮かぶ聖域
    P = lambda o: (setattr(o, 'parent', par), o)[1]
    P(s.add('church', (0, 0, 0), 0, 2.3)); [P(s.add('tower', (x, y, -.1), y_, z)) for x, y, y_, z in ((-6.2, 1.2, .3, 1.7), (6.4, .8, -.4, 1.9), (-3.8, 5.5, 0, 2.3), (4.2, 5.8, 0, 2.1))]; [P(s.add('column', (x, -4.4, 0), 0, 1.5)) for x in (-4.4, -2.4, 2.4, 4.4)]; P(s.add('statue1', (-1.9, -5.2, 0), 0, 1.0)); P(s.add('statue1', (1.9, -5.2, 0), 0, 1.0))
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, segments=120, ring_count=80); o = bpy.context.object; me = o.data; v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3); r = np.hypot(v[:, 0], v[:, 1]); z = np.where(v[:, 2] > 0, v[:, 2] * .03, -np.power(np.abs(v[:, 2]), 1.0) * 1.0); n = fbm((v * 1.0).astype(np.float32), 2.6, 5) - .5; low = z < -.02; v[:, 2] = z * 10.5 * (1 + 1.1 * n * low); k = 1 + .55 * n * low; v[:, 0] *= 10.0 * k; v[:, 1] *= 10.0 * k; me.vertices.foreach_set('co', v.ravel()); me.update(); [setattr(p, 'use_smooth', True) for p in me.polygons]; o.data.materials.append(s.flat('rock', (.16, .14, .12), .95, 0, (.6, (.05, .05, .055), 1.0))); P(o)
def clouds(s, col, c2, z=-9, amp=5):
    g = s.ground(col, c2, 260, amp, z, 3, 200, .035, .3, 1); g.data.materials.clear(); g.data.materials.append(s.flat('cl', col, 1, .22, (.06, c2, .5), 0, .55)); return g
@shot
def op1():      # 空の聖域と、弔いの鐘
    s = Shot(7, (.50, .30, .19), .0055, (.20, .19, .24), .2); r = bpy.data.objects.new('isl', None); bpy.context.collection.objects.link(r); island(s, r); clouds(s, (.55, .42, .36), (.22, .20, .28)); s.light('SUN', (0, 0, 0), 4.5, (1, .70, .42), .03, (-2.2, 1.6, -.9)); s.light('SUN', (0, 0, 0), .5, (.5, .6, 1), .5, (1, 1, -1)); s.light('POINT', (0, -4.6, 2.2), 260, (1, .72, .35), .5); s.motes(60, (-14, -26, -6, 14, 2, 10), (1, .8, .5), 6, .03, .2)
    s.on(lambda t: setattr(r, 'location', (0, 0, .25 * sin(t * .7)))); s.look(lambda t: (mix((-26, -60, 4.0), (-14, -42, 7.5), E3(t / 7)), mix((3, 0, 3.0), (0, 0, 3.6), E3(t / 7)), 33)); return s
@shot
def op2():      # 皇帝ネクロスが、鐘を割る
    s = Shot(7, (.05, .035, .05), .035, (.035, .035, .06), .25); s.ground((.12, .11, .11), (.05, .05, .055), 40, .02, 0, 1, 40, 1, .5); [s.add('column', (x, y, 0), 0, 1.5) for x in (-4.6, 4.6) for y in (-1.5, 2.5, 6.5)]; s.add('arch', (0, 4.6, 0), 0, 2.0); b = s.add('bell', (0, 2.2, 1.7), 0, 2.6)
    n = s.add('boss_18', (-1.9, .9, 0), -pi / 2 - .9 + pi, 1.35, 'attack', 2.2, .55, eye=(.7, .4, 1)); s.add('coffin', (2.4, .4, 0), .4, 1.1); [s.add('candles', (x, y, 0), x, .9) for x, y in ((3.6, .2), (1.4, -.7), (3.1, 1.6))]; k = s.light('POINT', (2.6, -.2, 1.0), 45, (1, .6, .25), .2); s.flick(k, 45); s.light('AREA', (-3, 7, 7), 420, (.45, .55, 1), 2.5, (0, 1.5, 1)); s.light('AREA', (-5, -3, 3.5), 260, (.62, .55, .95), 1.5, (-1.5, 1, 1.5)); s.light('AREA', (3.5, -3, 4), 120, (1, .7, .45), 1.5, (0, 2, 2.4)); fl = s.light('POINT', (0, 1.2, 2.2), 0, (1, .55, .2), .2); s.motes(45, (-4, -3, 0, 4, 4, 5), (1, .55, .25), 14, .012, .25)
    HT = 3.6
    def up(t): u = t - HT; fl.data.energy = (2600 * math.exp(-u * 1.3) + 160 * (1 + .4 * sin(t * 23))) if u > 0 else 0; b.rotation_euler = ((.20 * math.exp(-u * .7) * sin(u * 6)) if u > 0 else 0, 0, 0)
    s.on(up)
    def cam(t): j = .10 * math.exp(-(t - HT) * 2.2) if t > HT else 0; return (mix((3.4, -6.6, 1.3), (1.6, -4.8, 1.5), E3(t / 7)) + np.array((j * sin(t * 61), 0, j * cos(t * 53))), (0, 1.8, 2.0), 28)
    s.look(cam); return s
def village(s, yaw=0):
    [s.add(n, (x, y, 0), w, 1.0) for n, x, y, w in (('house0', -7.5, 5, .3), ('house1', 7.2, 6, -.4), ('house2', -13, 12, .8), ('house3', 12.5, 13, -.6), ('church', .5, 17, 0))]; [s.add('tree%d' % (i % 4), (x, y, 0), i, 1.1) for i, (x, y) in enumerate(((-11, 1), (11, 1.5), (-17, 6), (17, 7), (5, 22), (-6, 21)))]
@shot
def op3():      # 聖域が墜ちる
    s = Shot(7, (.055, .04, .06), .013, (.05, .055, .095), .35); s.ground((.07, .075, .06), (.03, .03, .028), 160, 2.2, 0, 2, 120, .06, .5, 14); village(s); s.moon((-60, 150, 62), 7); r = bpy.data.objects.new('isl', None); bpy.context.collection.objects.link(r); island(s, r); [s.flame((x, y, z), h, i, 900, i < 3, r, 7) for i, (x, y, z, h) in enumerate(((-4, -5, 1, 9), (4, -4, 1.5, 11), (0, -6, 4, 12), (-7, -3, -2, 9), (6, -5, -3, 9), (1, -8, -5, 8)))]
    rr = random.Random(4); deb = [(s.add('boulder', (0, 0, 0), i, rr.uniform(.6, 2.0)), rr.uniform(-15, 15), rr.uniform(-6, 6), rr.uniform(3, 16)) for i in range(9)]; [s.add(n, (x, y, 0), pi + w, 1.05, 'idle', -i) for i, (n, x, y, w) in enumerate((('vil_215', -1.6, -2.4, .2), ('vil_218', -.5, -1.8, -.1), ('vil_219', 1.2, -2.2, -.3), ('vil_merchant', 2.2, -1.5, -.2)))]; s.light('SUN', (0, 0, 0), .7, (.5, .62, 1), .05, (.4, -.8, -.7)); g = s.light('POINT', (0, 36, 20), 60000, (1, .42, .14), 4); s.motes(70, (-9, -5, 0, 9, 12, 10), (1, .45, .15), 14, .02, -.8)
    def up(t):
        k = (t / 7) ** 1.7; p = Vector(mix((10, 62, 45), (-6, 60, 9), k)); r.location = p; r.rotation_euler = (.12 + .25 * k, -.1 - .35 * k, .3 + .3 * k); r.scale = (1.35,) * 3; g.location = p + Vector((0, -16, -4)); g.data.energy = 60000 * (1 + 1.2 * k)
        for o, x, y, h in deb: o.location = p + Vector((x + 4 * k, y, h + 9 * k)); o.rotation_euler = (t * 1.3 + x, t + y, 0)
    s.on(up); s.look(lambda t: (mix((-1.0, -7.4, 1.0), (-.2, -8.2, 1.1), t / 7), mix((2, 20, 9.0), (-1, 20, 5.2), E3(t / 7)), 24)); return s
@shot
def op4():      # 眠れなくなった死者
    s = Shot(7, (.035, .05, .065), .05, (.022, .03, .05), .45); s.ground((.05, .045, .035), (.022, .022, .02), 60, .25, 0, 5, 120, .3, .8); rr = random.Random(2); [s.add('grave%d' % (i % 4), (x, y, 0), rr.uniform(-.3, .3), 1.05, tilt=(rr.uniform(-.1, .1), rr.uniform(-.12, .12))) for i, (x, y) in enumerate(((-2.4, 1.4), (0.0, 2.2), (2.5, 1.6), (-4.2, 4), (-1.3, 5), (1.6, 5.2), (4.4, 4.2), (-3, 8), (3.2, 8.4), (0, 9)))]; s.add('tree4', (-5.8, 7, 0), 0, 1.3); s.add('tree5', (6.2, 8, 0), 2, 1.3); s.moon((7, 60, 20), 7, (.75, .85, 1), 2.6); s.light('SUN', (0, 0, 0), 1.6, (.55, .70, 1), .03, (-.25, -1, -.42)); s.light('AREA', (-4, -4, 3), 40, (.5, .6, .9), 2, (0, 1.5, .5))
    for i, (x, y, t0) in enumerate(((-.9, -1.0, .5), (1.3, -.3, 1.2), (-2.2, .2, 1.9), (2.6, .5, 2.3), (.3, .7, 1.6))):
        o = s.add('handup', (x, y, -1), i * 1.7, 1.15); s.on(lambda t, o=o, t0=t0, i=i: (setattr(o, 'location', (o.location.x, o.location.y, -1 + 1.0 * ss(t0, t0 + .9, t))), setattr(o, 'rotation_euler', (.14 * sin(t * 3 + i), .12 * sin(t * 2.3 + i), i * 1.7 + .3 * sin(t * 1.5)))))
    [s.add(n, (x, y, 0), w, 1.1, 'death', t0, .55, True) for n, x, y, w, t0 in (('zombie', -1.5, 3.4, .2, 2.4), ('skeleton', 1.4, 3.8, -.2, 3.0), ('v_rotzombie', -3.4, 5.6, .3, 3.4), ('x_sewn', 3.4, 5.6, -.4, 2.8))]; s.motes(30, (-5, -2, 0, 5, 9, 3), (.5, .8, 1), 4, .02, .12); s.look(lambda t: (mix((.5, -5.2, .55), (-.1, -3.9, 1.0), E3(t / 7)), mix((0, 2, .75), (0, 4, 1.25), E3(t / 7)), 27)); return s
@shot
def op5():      # 明けない夜の村。火の外に、何かがいる
    s = Shot(6, (.022, .028, .042), .055, (.020, .026, .045), .4); s.ground((.06, .055, .045), (.025, .025, .022), 60, .12, 0, 6, 80, .3, .6); s.add('house0', (-6.5, 6, 0), .4, 1); s.add('house2', (6.3, 6.5, 0), -.4, 1); s.add('bonfire', (0, 0, 0), 0, 1); s.flame((0, 0, .15), 1.7, 0, 260); s.flame((.22, .1, .1), 1.2, 3, 0, False)
    [s.add(n, (cos(a) * 1.9, sin(a) * 1.9, 0), a - pi / 2 + (pi if n != 'vil_217' else 0), 1.0, 'idle', -i) for i, (n, a) in enumerate((('vil_215', .5), ('vil_216', 2.6), ('vil_217', 1.6), ('vil_218', 3.3), ('vil_219', -.25)))]
    far = [(s.add(n, (x, y, 0), 0, z, 'walk', -i, .5, rep=9, eye=(1, .9, .6), em=16), x, y) for i, (n, x, y, z) in enumerate((('x_smile', -3.6, 8.6, 1.1), ('x_longneck', 2.8, 8.2, 1.1), ('zombie', .2, 10.5, 1.1), ('x_gape', 5.6, 9.6, 1.1), ('v_graveman', -6.2, 9.5, 1.1), ('ev_onryo', -.9, 9.0, 1.1)))]
    def up(t): [(setattr(o, 'location', (x * (1 - .16 * t / 6), y - .36 * t, 0)), setattr(o, 'rotation_euler', (0, 0, math.atan2(-x, y)*-1))) for o, x, y in far]
    s.on(up); s.light('AREA', (0, 14, 6), 130, (.4, .55, 1), 5, (0, 6, 1)); s.motes(40, (-1.2, -1.2, .4, 1.2, 1.2, 5), (1, .5, .15), 16, .014, .9); s.look(lambda t: (mix((-2.2, -5.6, 1.5), (-.6, -4.6, 1.45), E3(t / 6)), mix((0, 1, 1.0), (0, 5, 1.35), E3(t / 6)), 30)); return s
@shot
def op6():      # 最後の一打を胸に受けて、死者が目を覚ます
    s = Shot(8, (.030, .036, .055), .045, (.022, .028, .05), .4); s.ground((.075, .068, .06), (.03, .03, .03), 60, .18, 0, 7, 90, .4, .8, 3); [s.add('rubble', (x, y, 0), x, z) for x, y, z in ((-2.4, 1.4, 1.2), (2.7, 1.8, 1.4), (-3.6, 3.4, 1.6), (.6, 4.2, 1.5))]; s.add('column_b', (-3.0, 4.5, 0), .4, 1.4); s.add('column_b', (3.4, 5, 0), 1.4, 1.4); s.add('arch', (0, 8, 0), 0, 1.7); s.moon((0, 60, 15), 8, (.7, .8, 1), 2.6); h = s.add('hero_warrior', (0, .6, 0), 0, 1.1, 'death', 4.4, .42, True, eye=(1, .8, .4)); o, L, b = s.orb((0, 0, 5), .07, (1, .72, .28), 60, 60); s.light('SUN', (0, 0, 0), 1.3, (.5, .65, 1), .04, (.05, -1, -.35)); s.light('AREA', (3.5, -3, 3), 45, (.55, .6, .9), 2, (0, .6, .6)); rim = s.light('POINT', (0, .5, .8), 0, (1, .65, .25), .3)
    def up(t):
        k = ss(.3, 3.4, t); o.location = (1.0 * (1 - k) * cos(t * 1.6), .45 + .8 * (1 - k) * sin(t * 1.6), 4.6 * (1 - k) + .28); z = 1 - ss(3.4, 3.8, t); o.scale = (.6 * z + .001, .5 * z + .001, 1.3 * z + .001); L.data.energy = 60 * z; rim.data.energy = 620 * math.exp(-max(0, t - 3.6) * .9) * (t > 3.55) + 18 * (t > 3.6); rim.location = (0, .1, .7 + .7 * ss(4.4, 6.5, t))
    s.on(up); s.motes(60, (-2.5, -1.5, 0, 2.5, 3, 3.5), (1, .7, .3), 14, .011, .35); s.look(lambda t: (mix((1.9, -3.4, .75), (0, -4.6, .80), ss(2.5, 8, t)), mix((0, .5, .5), (0, .8, 1.25), ss(3.8, 7, t)), 30)); return s
@shot
def act2():     # 死を恐れた王たち
    s = Shot(7, (.10, .065, .03), .035, (.05, .04, .03), .35); s.ground((.20, .14, .075), (.09, .06, .035), 50, .10, 0, 8, 70, .4, .6); [s.add('column', (x, y, 0), 0, 1.6) for x in (-3.6, 3.6) for y in (0, 4, 8)]; s.add('altar', (0, 7.2, 0), 0, 1.5); s.add('boss_6', (0, 8.2, .4), 0, 1.5, 'idle', eye=(1, .7, .2), em=10); [s.add('sarcoph', (x, y, 0), pi / 2 * (1 if x < 0 else -1), 1.0) for x in (-2.2, 2.2) for y in (1.5, 4.6)]; [s.add('mummy', (x, y, 0), w, 1.1, 'death', t0, .5, True, eye=(.4, .9, 1), em=9) for x, y, w, t0 in ((-1.2, 2.2, .3, 1.0), (1.3, 4.0, -.3, 1.8), (-1.5, 5.2, .2, 2.5))]; [(s.add('candela', (x, y, 0), 0, 1), s.flame((x, y, 1.45), .4, x + y, 40)) for x, y in ((-2.6, 3), (2.6, 3), (-2.4, 7), (2.4, 7))]; o, L, b = s.orb((0, 6.6, 2.0), .10, (1, .72, .25), 60, 120); s.on(lambda t: setattr(o, 'location', (0, 6.7, 2.3 + .08 * sin(t * 2)))); s.motes(50, (-3, -2, 0, 3, 8, 4), (1, .8, .4), 5, .012, .1); s.light('AREA', (0, 10, 6), 160, (1, .7, .35), 3, (0, 4, 0)); s.look(lambda t: (mix((-.9, -3.6, 1.2), (.2, -1.0, 1.5), E3(t / 7)), (0, 7, 1.7), 28)); return s
@shot
def act3():     # 奪われた魂の寺院
    s = Shot(7, (.025, .055, .030), .042, (.022, .038, .028), .45); s.ground((.05, .065, .035), (.02, .03, .018), 50, .16, 0, 9, 80, .4, .7); s.add('arch', (0, 8.5, 0), 0, 2.0); s.add('statue0', (-3.2, 6.8, 0), .3, 1.4); s.add('statue1', (3.2, 6.8, 0), -.3, 1.4); [s.add('tree2', (x, y, 0), x, 1.4) for x, y in ((-6, 5), (6, 6), (-5, 11), (5, 12))]; s.add('altar', (0, 5.6, 0), 0, 1.2); s.add('boss_9', (0, 6.4, .2), 0, 1.4, 'cast', .4, .35, rep=5, eye=(.5, 1, .4), em=10); [s.add('ev_cultist', (cos(a) * 3, 3.6 + sin(a) * 2.2, 0), math.atan2(cos(a), -sin(a)) * -1 + pi, 1.05, 'idle', -i, eye=(.5, 1, .4)) for i, a in enumerate((3.4, 4.2, 5.2, 6.0))]; o, L, b = s.orb((0, 5.8, 2.6), .10, (.55, 1, .45), 50, 190); s.on(lambda t: setattr(o, 'location', (0, 5.6, 2.7 + .1 * sin(t * 2)))); g = [(s.add(n, (0, 0, 0), 0, .9, 'idle', -i, eye=(.6, 1, .8), em=6, tint=(.5, .9, .75)), i) for i, n in enumerate(('ev_wander', 'banshee', 'ev_girl', 'wraith'))]
    def up(t):
        for q, i in g: a = t * .55 + i * pi / 2; r = 3.4 - .28 * t; q.location = (cos(a) * r, 5.6 + sin(a) * r, 1.3 + .16 * t + .3 * sin(t + i)); q.rotation_euler = (.35, 0, a + pi)
    s.on(up); s.motes(70, (-4, -2, 0, 4, 8, 4), (.6, 1, .4), 8, .013, .2); s.light('AREA', (3, 10, 7), 150, (.5, .9, .6), 3, (0, 4, 0)); s.light('AREA', (-3, -3, 3), 26, (.6, .8, .8), 2, (0, 3, 1)); s.look(lambda t: (mix((1.8, -3.0, 1.0), (.3, -1.0, 1.7), E3(t / 7)), mix((0, 5.5, 1.5), (0, 5.8, 2.1), E3(t / 7)), 27)); return s
@shot
def act4():     # 鏡に、自分が映らない
    s = Shot(8, (.045, .065, .095), .035, (.035, .05, .08), .4); s.ground((.30, .36, .42), (.14, .18, .24), 40, .07, 0, 10, 60, .5, .5); s.add('mirror', (0, 3.0, 0), 0, 1.25); bpy.ops.mesh.primitive_plane_add(size=1); q = bpy.context.object; q.scale = (1.02 * 1.25, 1.92 * 1.25, 1); q.rotation_euler = (pi / 2, 0, 0); q.location = (0, 3.0 + .044 * 1.25, 1.352 * 1.25); q.data.materials.append(s.flat('mir', (.80, .86, .9), .025, 0, None, 1, .3)); h = s.add('hero_warrior', (.18, .75, 0), pi, 1.1, 'idle'); [setattr(m, 'visible_glossy', False) for m in s.last]; w = s.add('ev_onryo', (-.75, -1.2, 0), pi, 1.12, 'idle', eye=(1, 1, 1), em=6); wm = s.last; [setattr(m, 'visible_camera', False) for m in wm]; [setattr(m, 'visible_shadow', False) for m in wm]
    [s.add('column', (x, y, 0), 0, 1.6, tint=(.7, .85, 1)) for x, y in ((-2.8, 4.5), (2.8, 4.5), (-3.2, .5), (3.2, .5), (-3, -4), (3, -4))]; [s.add('icicle', (x, 4.4, 4.2), x, 1.3) for x in (-1.8, 0, 1.6)]; [s.add('sarcoph', (x, 5.6, 0), .2, 1, tint=(.7, .85, 1)) for x in (-1.6, 1.7)]; s.light('AREA', (-2.6, .5, 4), 120, (.55, .75, 1), 1.5, (0, 1.6, 1)); s.light('AREA', (2.5, -4, 3.5), 100, (.6, .75, 1), 2, (0, .5, 1)); k = s.light('POINT', (.9, 1.2, 1.5), 28, (1, .65, .3), .1); s.flick(k, 28); e = s.light('POINT', (-.7, -1.9, 1.9), 0, (.6, .8, 1), .2)
    def up(t): v = ss(4.0, 6.8, t); w.location = (.78 - .12 * v, -2.2 + 2.0 * v, 0); e.location = (.3, -1.2 + 2.0 * v, 2.3); e.data.energy = 60 * ss(3.4, 4.4, t); [setattr(m, 'visible_glossy', t > 3.4) for m in wm]
    s.on(up); s.motes(60, (-3, -3, 0, 3, 3, 4), (.8, .9, 1), 4, .012, -.18); s.look(lambda t: (mix((-1.9, -3.2, 1.75), (-.85, -1.55, 1.72), E3(t / 8)), mix((.1, 2.4, 1.35), (.0, 3, 1.6), E3(t / 8)), 32)); return s
@shot
def act5():     # 皇帝にささやいた魔王
    s = Shot(7, (.13, .035, .012), .034, (.05, .025, .02), .3); s.ground((.06, .045, .04), (.025, .018, .016), 26, .25, 0, 11, 70, .4, 1, 5, (0, 7)); bpy.ops.mesh.primitive_plane_add(size=120, location=(0, 0, -.35)); lv = bpy.context.object; m = bpy.data.materials.new('lava'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; no = nt.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value = .5; no.inputs['Detail'].default_value = 8; tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping'); nt.links.new(tc.outputs['Object'], mp.inputs[0]); nt.links.new(mp.outputs[0], no.inputs[0]); cr = nt.nodes.new('ShaderNodeMapRange'); cr.inputs[1].default_value = .48; cr.inputs[2].default_value = .72; cr.inputs[4].default_value = 9; nt.links.new(no.outputs[0], cr.inputs[0]); nt.links.new(cr.outputs[0], b.inputs['Emission Strength']); b.inputs['Emission Color'].default_value = (1, .20, .03, 1); b.inputs['Base Color'].default_value = (.03, .015, .01, 1); s._fog(nt, b.outputs[0]); lv.data.materials.append(m); s.on(lambda t: setattr(mp.inputs['Location'], 'default_value', (0, t * .12, 0)))
    s.add('altar', (0, 9.5, 0), 0, 2.2); s.add('boss_15', (0, 9.4, .5), 0, 1.75, 'cast', 1.8, .4, eye=(1, .5, .1), em=14); s.add('boss_14', (-2.8, 6.4, 0), .5, 1.1, 'idle', eye=(1, .5, .2)); [s.add('column_b', (x, y, 0), x, 1.7) for x, y in ((-5, 9), (5, 9), (-4.4, 4), (4.6, 4.5))]; [s.flame((x, y, -.3), h, i, 420) for i, (x, y, h) in enumerate(((-4, 11.5, 4), (4, 11.5, 4.5), (-6.5, 6, 3), (6.5, 6.5, 3)))]; o, L, b2 = s.orb((0, 8.4, 3), .12, (1, .6, .2), 60, 160); s.on(lambda t: setattr(o, 'location', (.9, 7.9, 3.0 + .1 * sin(t * 2)))); s.light('AREA', (0, 15, 8), 700, (1, .3, .1), 4, (0, 8, 2)); s.light('AREA', (3, 0, 4), 90, (1, .6, .4), 2, (0, 9, 2)); s.motes(90, (-5, -1, 0, 5, 11, 6), (1, .4, .1), 18, .016, .9); s.look(lambda t: (mix((-1.6, -1.2, .9), (.3, 1.2, 1.2), E3(t / 7)), mix((0, 9, 2.0), (0, 9, 3.0), E3(t / 7)), 26)); return s
@shot
def act6():     # 星墜ちの橋：娘リゼ
    s = Shot(8, (.05, .028, .095), .020, (.04, .035, .085), .4); s.moon((-14, 90, 30), 10, (.75, .55, 1), 2.0); rr = random.Random(9); [s.add('boulder', (rr.uniform(-22, 22), rr.uniform(8, 50), rr.uniform(-7, 12)), i, rr.uniform(1, 3.5), tint=(.6, .5, .9)) for i in range(14)]; [s.add('bridge_s', (0, y, 0), pi / 2 if False else 0, 1.0) for y in ()]; g = s.ground((.13, .10, .20), (.05, .04, .09), 5, .05, 0, 12, 40, .8, .8, 1, (0, 2)); g.scale = (.8, 5, 1); [s.add('column_b', (x, y, 0), x + y, 1.4, tint=(.7, .6, 1)) for x, y in ((-2, 3), (2, 5.5), (-2, 9), (2, 12.5))]; s.add('boss_18', (0, 14.5, .1), 0, 2.4, 'idle', eye=(.8, .5, 1), em=14); gl = s.add('ev_girl', (0, 4.2, .05), 0, .95, 'idle', eye=(.8, .7, 1), em=3); o, L, b = s.orb((0, 4, 1), .06, (.85, .7, 1), 60, 45); s.on(lambda t: setattr(o, 'location', (.0, 3.85, .95 + .05 * sin(t * 2)))); [s.add('crystal', (x, y, 0), x, .9, eye=(.6, .4, 1)) for x, y in ((-1.5, 6), (1.6, 8), (-1.6, 11))]; s.light('AREA', (0, 20, 9), 900, (.6, .4, 1), 4, (0, 8, 1)); s.light('AREA', (-3, -1, 3), 45, (.7, .7, 1), 2, (0, 4, 1))
    star = [s.orb((0, 0, 0), .10, (.9, .8, 1), 60, 0)[0] for _ in range(9)]; sp = [(rr.uniform(-25, 25), rr.uniform(35, 60), rr.uniform(0, 3)) for _ in star]
    def up(t):
        for q, (x, y, t0) in zip(star, sp): u = (t * .55 + t0) % 2.2; q.location = (x - 9 * u, y, 26 - 17 * u); q.scale = (.7, .7, 3.5); q.rotation_euler = (0, .49, 0)
    s.on(up); s.motes(60, (-5, 0, -2, 5, 14, 6), (.8, .6, 1), 8, .015, .25); s.look(lambda t: (mix((.9, -1.0, 1.1), (.35, 1.3, 1.05), E3(t / 8)), mix((0, 4.2, .95), (0, 6, 1.75), ss(3, 8, t)), 30)); return s
@shot
def end1():     # 鐘が鳴り、死者が眠る
    s = Shot(7, (.06, .055, .075), .028, (.04, .045, .07), .35); s.ground((.09, .085, .07), (.04, .04, .035), 60, .16, 0, 13, 80, .3, .6); s.add('arch', (0, 6, 0), 0, 1.9); b = s.add('bell', (0, 5.8, 1.75), 0, 2.2); L = s.light('POINT', (0, 5.0, 2.4), 0, (1, .78, .42), .3); s.moon((-20, 70, 24), 6); s.light('SUN', (0, 0, 0), 1.0, (.55, .68, 1), .04, (.3, -1, -.5)); s.light('AREA', (3, -4, 3), 110, (.62, .68, .95), 2, (0, 2, 1)); s.light('AREA', (-3, 1, 5), 160, (1, .75, .45), 2, (0, 5.8, 2.4)); d = [(s.add(n, (x, y, 0), w, 1.08, 'death', 2.2 + .28 * (6 - y) , .5), x, y) for n, x, y, w in (('zombie', -1.6, 3.6, .3 + pi), ('skeleton', 1.5, 3.2, -.3 + pi), ('x_longneck', -2.9, 1.8, .4 + pi), ('v_graveman', 2.8, 1.4, -.4 + pi), ('zombie', .3, 1.9, pi), ('mummy', -1.1, .3, pi)) ]
    ws = [(s.orb((x, y, 0), .05, (1, .85, .55), 60, 12), x, y) for _, x, y in d]
    def up(t):
        u = t - 1.4; b.rotation_euler = (.42 * sin(u * 2.6) * math.exp(-max(0, u) * .18) if u > 0 else 0, 0, 0); L.data.energy = (900 * abs(sin(max(0, u) * 2.6 * .5 + .4)) * ss(0, 1, u) + 240 * ss(0, 1.5, u))
        for (q, l, _), x, y in ws: k = max(0, t - (3.4 + .28 * (6 - y))); q.location = (x + .2 * sin(t + x), y, .3 + k * .85 if k > 0 else -3); l.data.energy = 14 if k > 0 else 0
    s.on(up); s.motes(80, (-4, -2, 0, 4, 7, 5), (1, .8, .45), 12, .013, .4); s.look(lambda t: (mix((-1.4, -4.6, 1.1), (0, -4.0, 1.6), E3(t / 7)), mix((0, 5, 1.9), (0, 5, 2.3), E3(t / 7)), 28)); return s
@shot
def end2():     # 夜明け。鏡に映る自分
    s = Shot(8, (.55, .36, .22), .012, (.22, .20, .24), .15); s.ground((.14, .15, .08), (.07, .065, .04), 120, 1.4, 0, 14, 120, .08, .5, 10); s.add('mirror', (0, 3.0, 0), 0, 1.25); bpy.ops.mesh.primitive_plane_add(size=1); q = bpy.context.object; q.scale = (1.02 * 1.25, 1.92 * 1.25, 1); q.rotation_euler = (pi / 2, 0, 0); q.location = (0, 3.0 + .044 * 1.25, 1.352 * 1.25); q.data.materials.append(s.flat('mir', (.9, .92, .92), .02, 0, None, 1, .2)); h = s.add('hero_warrior', (.18, .85, 0), pi, 1.1, 'idle'); s.add('house0', (-9, 9, 0), .4, 1); s.add('house1', (9, 10, 0), -.3, 1); s.add('church', (4, 24, 0), 0, 1.2); [s.add('tree%d' % (i % 4), (x, y, 0), i, 1.2) for i, (x, y) in enumerate(((-6, 14), (7, 16), (-12, 18), (13, 20)))]; [s.add('grave%d' % i, (x, y, 0), .1 * i, 1) for i, (x, y) in enumerate(((-2.6, 4.2), (-3.8, 5.2), (2.7, 4.4), (3.9, 5.4)))]; sun = s.moon((-16, 90, 9), 5, (1, .72, .38), 14); L = s.light('SUN', (0, 0, 0), 4.0, (1, .66, .36), .03, (.25, -1, -.20)); s.light('AREA', (-3, -4, 4), 130, (1, .8, .6), 3, (0, 1, 1)); s.motes(50, (-4, -2, 0, 4, 8, 3), (1, .85, .5), 6, .014, .15); s.on(lambda t: setattr(sun, 'location', (-16, 90, 4 + 1.1 * t))); s.look(lambda t: (mix((-1.35, -1.9, 1.7), (-3.2, -5.2, 2.0), ss(2, 8, t)), mix((.05, 3, 1.55), (.2, 6, 1.7), ss(2, 8, t)), 32)); return s
if __name__ == '__main__':
    only = [float(x) for x in sys.argv[2].split(',')] if len(sys.argv) > 2 else None
    for n in sys.argv[1].split(','): S[n]().render(n, only); print('SHOT', n, flush=True)
