"""画面の飾り：枝が絡む壁紙・枝の縁（くり返せる）・角の骨の手・骨のボタン・動く頭蓋・ろうそく"""
import sys, os, random; sys.path.insert(0, '/home/claude/bl')
import plate, hum
from plate import *
from world import model, W
from PIL import Image
TD = '/home/claude/bl/tmpm'; os.makedirs(TD, exist_ok=True)
def sk(j):
    @model('skj%d' % j, 2600, 512, .0050, .1, .6, 1.4, blood=.18)
    def f(S): S.B['head'] = ((0, 0, .09), (0, 0, .3), None); S.B['jaw'] = S.B['head']; o = S.add; S.add = lambda g, m, b, **k: o(g, m, 'root', **k); hum.skull(S, 'bone', 1.0, (.12, .62, 1.15)[j], None)
for j in range(3): sk(j)
def clean(): reset(); [bpy.data.materials.remove(x) for x in list(bpy.data.materials)]; [bpy.data.images.remove(x) for x in list(bpy.data.images)]
def cam(w, h, sx, **k): scene(w, h, sx); s = bpy.context.scene; s.cycles.samples = 40; s.view_settings.exposure = k.get('exp', .3); return s
def wood(): return mat('wd', (.20, .135, .085), (.045, .028, .02), .82, 0, 0, 5, .9)
def out(n, s, q=86):
    s.render.filepath = '/tmp/ui.png'; bpy.ops.render.render(write_still=True); i = Image.open('/tmp/ui.png').convert('RGBA'); i.save('%s/%s.webp' % (O, n), quality=q, alpha_quality=90); print('UI', n, i.size, os.path.getsize('%s/%s.webp' % (O, n))); return i
def branch(rr, p, a, L, r, m, z, off, depth=0, bend=.35, thorn=None):
    pts, rad = [], []; n = max(4, int(L / .28)); x, y = p
    for i in range(n + 1):
        t = i / n; pts.append((x, y, z + .10 * sin(i * 1.3 + p[0] * 5))); rad.append(max(.006, r * (1 - .82 * t) * (1 + .22 * sin(i * 2.1 + p[1] * 7)))); a += rr.uniform(-bend, bend); x += cos(a) * L / n; y += sin(a) * L / n
        if depth < 2 and i > 0 and rr.random() < .42: branch(rr, (x, y), a + rr.choice((1, -1)) * rr.uniform(.5, 1.2), L * rr.uniform(.30, .52), rad[-1] * .72, m, z + rr.uniform(-.05, .08), off, depth + 1, bend)
        if thorn and rr.random() < .55: q = a + rr.choice((1, -1)) * 1.3; [cone((x + ox, y + oy, z + .03), (x + ox + cos(q) * r * 2.6, y + oy + sin(q) * r * 2.6, z + .08), r * .42, thorn) for ox, oy in off]
    for ox, oy in off: cur([(u + ox, v + oy, w) for u, v, w in pts], rad, m)
def wall():      # くり返せる壁紙
    clean(); rr = random.Random(11); T_ = 8.0; m = wood(); m2 = mat('w2', (.11, .085, .065), (.03, .022, .018), .9, 0, 0, 6, .8); off = [(x * T_, y * T_) for x in (-1, 0, 1) for y in (-1, 0, 1)]
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -.75)); bpy.context.object.data.materials.append(mat('bg', (.055, .042, .038), (.018, .013, .013), .95, 0, 0, 1.2, .5))
    for i in range(13): branch(rr, (rr.uniform(-4, 4), rr.uniform(-4, 4)), rr.uniform(0, 6.28), rr.uniform(4, 7), rr.uniform(.05, .10), m2, -.50, off)
    for i in range(9): branch(rr, (rr.uniform(-4, 4), rr.uniform(-4, 4)), rr.uniform(0, 6.28), rr.uniform(5, 8), rr.uniform(.09, .17), m, -.12, off, thorn=m2 if i % 2 else None)
    for x, y, s_, rz in ((-2.3, 1.7, 2.6, .5), (2.2, -2.1, 2.2, -.7), (1.6, 2.7, 1.6, 2.2)):
        for ox, oy in off:
            if abs(x + ox) < 5.5 and abs(y + oy) < 5.5: skull((x + ox, y + oy, -.55), s_, rz)
    s = cam(640, 640, T_, exp=-.15); s.render.film_transparent = False
    for l in [o for o in bpy.data.objects if o.type == 'LIGHT']: bpy.data.objects.remove(l)
    l = bpy.data.lights.new('s', 'SUN'); l.energy = 2.6; l.color = (1, .80, .62); l.angle = .1; o = bpy.data.objects.new('s', l); o.rotation_euler = (.75, -.65, 0); bpy.context.collection.objects.link(o)
    return out('ui_wall', s, 80)
def edge():      # 横にくり返せる枝の縁
    clean(); m = wood(); t = mat('t', (.30, .21, .13), (.08, .05, .03), .7, 0, 0, 7, .7); b = mat('bo', (.62, .54, .40), (.26, .19, .11), .6, 0, 0, 6, .6); T_ = 8.0; N = 48; w = lambda k, ph: [(-T_ * 1.5 + i * T_ * 3 / (N * 3), .23 * sin(2 * pi * k * i / N + ph), .16 * cos(2 * pi * k * i / N + ph)) for i in range(N * 3 + 1)]
    for k, ph, r in ((2, 0, .115), (2, 2.1, .095), (3, 4.2, .075), (1, 1.0, .06)): cur(w(k, ph), [r * (1 + .25 * sin(2 * pi * i / N * 5 + ph)) for i in range(N * 3 + 1)], m if r > .08 else t)
    rr = random.Random(3)
    for i in range(11):
        x = -4 + i * T_ / 11 + rr.uniform(-.2, .2); s_ = rr.choice((1, 1, -1)); L = rr.uniform(.25, .55)
        for o in (-T_, 0, T_): cur([(x + o, s_ * .15, .05), (x + o + .12, s_ * (.2 + L * .5), .10), (x + o + rr.choice((.25,)), s_ * (.22 + L), .06)], [.045, .03, .004], t)
    s = cam(1024, 192, T_); return out('ui_edge', s)
def corner():    # 角：枝のこぶを、骨の手がつかむ
    clean(); m = wood(); t = mat('t', (.30, .21, .13), (.08, .05, .03), .7, 0, 0, 7, .7); b = mat('bo', (.70, .61, .45), (.30, .22, .13), .55, 0, 0, 7, .6); X, Y = -1.35, 1.35      # 枠の線が通る所
    for k in range(5): a = k * 1.26; cur([(3.2, Y + .2 * sin(a), .16 * cos(a)), (1.2, Y + .24 * sin(a + 1), .18 * cos(a + 1)), (-.5, Y + .20 * sin(a + 2), .2 * cos(a + 2)), (X + .12, Y - .10, .2 * cos(a)), (X + .2 * sin(a + 2), .5, .2 * cos(a + 2)), (X + .24 * sin(a + 1), -1.2, .18 * cos(a + 1)), (X + .2 * sin(a), -3.2, .16 * cos(a))], [.10, .10, .11, .12, .11, .10, .10], m if k % 2 else t)
    for k, (dx, dy) in enumerate(((-.9, .5), (-.5, .95), (.3, .85), (-.95, -.3))): cur([(X, Y, 0), (X + dx * .6, Y + dy * .5, .1), (X + dx * .9 + .15, Y + dy * 1.0, .1), (X + dx * 1.15, Y + dy * .9, 0)], [.10, .07, .04, .004], t)
    H = (X + .62, Y - .72, .42); ball(H, (.24, .22, .10), b); cur([H, (H[0] + .55, H[1] - .75, .3), (H[0] + 1.0, H[1] - 1.5, -.2)], [.09, .075, .06], b); cur([(H[0] + .10, H[1] - .06, .36), (H[0] + .68, H[1] - .68, .24), (H[0] + 1.15, H[1] - 1.4, -.25)], [.05, .045, .04], b)
    for i, (a, L) in enumerate(((2.85, .95), (2.50, 1.12), (2.15, 1.16), (1.80, 1.02))):
        d = (cos(a), sin(a)); q = [(H[0] + d[0] * u, H[1] + d[1] * u, z) for u, z in ((.18, .42), (.52 * L, .62), (.80 * L, .52), (1.02 * L, .20))]
        for u in range(3): cur([q[u], tuple((np.array(q[u]) + np.array(q[u + 1])) / 2 + np.array((0, 0, .015))), q[u + 1]], [.060 - u * .010, .040 - u * .006, .056 - u * .010], b); ball(q[u + 1], (.062 - u * .010,) * 3, b)
    cur([(H[0] + .12, H[1] + .10, .40), (H[0] + .42, H[1] + .38, .48), (H[0] + .30, H[1] + .72, .30)], [.055, .05, .02], b); s = cam(320, 320, 4.0); return out('ui_corner', s)
def button():    # 骨でふちどった古い板
    clean(); p = mat('pl', (.30, .20, .12), (.085, .05, .03), .85, 0, 0, 2.2, .9); b = mat('bo', (.66, .57, .42), (.27, .19, .11), .55, 0, 0, 6, .6); g = mat('rs', (.24, .15, .09), (.09, .05, .03), .5, .8, 0, 9, .6)
    for s_ in (1, -1):
        cur([(-3.55 + i * .1775, s_ * (.78 + .025 * sin(i * 1.7)), .02) for i in range(41)], [.075 * (1 + .22 * cos(i * pi / 5)) for i in range(41)], b)
        for u in (1, -1): cur([(u * 3.55, s_ * .80, .02), (u * 3.72, s_ * .55, .05), (u * 3.66, s_ * .2, .06), (u * 3.72, 0, .06)], [.10, .085, .07, .08], b); ball((u * 3.55, s_ * .79, .04), (.15, .14, .10), b); cur([(u * 3.5, s_ * .85, .05), (u * 3.75, s_ * .98, .08), (u * 3.92, s_ * .90, .05)], [.05, .035, .004], b)
    s = cam(768, 200, 8.0, exp=.1); return out('ui_btn', s)
def candle():
    clean(); w = mat('wx', (.78, .68, .48), (.45, .33, .18), .4, 0, 0, 3, .3); k = mat('bo', (.62, .54, .40), (.24, .17, .10), .6, 0, 0, 6, .6); skull((0, -.95, .0), 3.0)
    cur([(0, -.62, .25), (.02, .2, .28), (0, .62, .25)], [.26, .25, .235], w); [cur([(x, y, .45), (x * 1.05, y - .4, .48), (x * 1.08, y - .75, .42)], [.045, .06, .05], w) for x, y in ((-.17, .55), (.12, .35), (.20, .60))]; cur([(0, .62, .28), (.02, .82, .28)], .02, mat('k', (.02, .02, .02), (.01, .01, .01), .9, 0)); s = cam(128, 192, 2.9 * 2 / 3 * 1.0 if False else 3.0); return out('ui_candle', s)
def skulls():
    Z = 96; sh = Image.new('RGBA', (Z * 8, Z * 6)); plate.D = TD
    for lit in range(2):
        for j in range(3):
            clean(); ob = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=TD + '/skj%d.glb' % j); m = bpy.data.materials.new('m'); m.use_nodes = True; nt = m.node_tree
            for x, c in (('a', 'Base Color'), ('n', 'Normal')):
                t = nt.nodes.new('ShaderNodeTexImage'); f = [q for q in ('%s/skj%d_%s.png' % (TD, j, x), '%s/skj%d_%s.webp' % (TD, j, x)) if os.path.exists(q)][0]; t.image = bpy.data.images.load(f)
                if x == 'n': t.image.colorspace_settings.name = 'Non-Color'; k = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t.outputs[0], k.inputs[1]); nt.links.new(k.outputs[0], nt.nodes['Principled BSDF'].inputs[c])
                else: nt.links.new(t.outputs[0], nt.nodes['Principled BSDF'].inputs[c])
            e = bpy.data.objects.new('e', None); bpy.context.collection.objects.link(e); mn, mx = Vector((9, 9, 9)), Vector((-9, -9, -9))
            for o in [o for o in bpy.data.objects if o not in ob and o != e]:
                if o.type == 'MESH':
                    if o.name.startswith('Ico'): bpy.data.objects.remove(o); continue
                    o.data.materials.clear(); o.data.materials.append(m); vs = [o.matrix_world @ Vector(c) for c in o.bound_box]; mn = Vector(map(min, mn, *vs)); mx = Vector(map(max, mx, *vs))
                if o.parent is None: o.parent = e
            C = (mn + mx) / 2; R0 = max(mx.x - mn.x, .30 if j == 0 else .30); s = cam(Z, Z, .30); s.cycles.samples = 24; s.camera.location = (0, -5, .015)  ; s.camera.rotation_euler = (pi / 2, 0, 0)
            for l in [o for o in bpy.data.objects if o.type == 'LIGHT']: bpy.data.objects.remove(l)
            for p, en, c_, sz in (((1.2, -2, 1.6), 55, (1, .82, .6), .6), ((-1.6, .6, 1.0), 60, (.5, .65, 1), .8), ((0, -2, -1.2), 9, (1, .4, .2), 1)): l = bpy.data.lights.new('l', 'AREA'); l.energy = en; l.color = c_; l.size = sz; q = bpy.data.objects.new('l', l); q.location = p; q.rotation_euler = (-Vector(p)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.collection.objects.link(q)
            if lit:
                for x in (-.036, .036): l = bpy.data.lights.new('e', 'POINT'); l.energy = .35; l.color = (1, .22, .05); l.shadow_soft_size = .01; q = bpy.data.objects.new('e', l); q.location = (x, C.y - .055 if False else -.078, .188); q.parent = e; bpy.context.collection.objects.link(q); u = ball((x, -.066, .188), (.0085, .0085, .0085), mat('ey', (1, .30, .06), (1, .2, .04), .3, 0, 14)); u.parent = e
            for i in range(8): e.rotation_euler = (0, 0, (i - 3.5) / 3.5 * -.85); e.location = (0, 0, -C.z + (.0)); s.render.filepath = '/tmp/ui.png'; bpy.ops.render.render(write_still=True); sh.paste(Image.open('/tmp/ui.png').convert('RGBA'), (i * Z, (lit * 3 + j) * Z))
    sh.save(O + '/ui_skull.webp', quality=90, alpha_quality=92); print('UI skull'); return sh
if __name__ == '__main__':
    F_ = {'wall': wall, 'edge': edge, 'corner': corner, 'btn': button, 'candle': candle, 'skull': skulls}
    if not os.path.exists(TD + '/skj2.glb'): [W['skj%d' % j](TD) for j in range(3)]
    L = []
    for n in (sys.argv[1].split(',') if len(sys.argv) > 1 else F_):
        i = F_[n](); b = Image.new('RGBA', i.size, (45, 40, 40, 255)); b.alpha_composite(i); b.convert('RGB').save('/home/claude/chk/ui_%s.png' % n)
