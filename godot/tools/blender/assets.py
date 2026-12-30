import sys, json, random, math
sys.path.insert(0, '/tmp/claude-0/s/692041324091/scratchpad/bl')
import house2
from vlib import *

def dead_tree(seed):
    rng = random.Random(seed)
    bark = mat_wood('bark', (0.11, 0.09, 0.075), 0.98)
    def br(p, d, L, r, depth):
        d = d.normalized(); q = p + d * L
        beam(p, q, r, bark)
        if depth <= 0 or r < 0.02: return
        n = 2 if rng.random() < 0.7 else 3
        for _ in range(n):
            nd = Vector((d.x + rng.uniform(-0.8, 0.8), d.y + rng.uniform(-0.8, 0.8), d.z * 0.5 + rng.uniform(0.0, 0.6)))
            br(q, nd, L * rng.uniform(0.6, 0.8), r * 0.62, depth - 1)
    h = rng.uniform(2.4, 3.4)
    br(Vector((0, 0, 0)), Vector((rng.uniform(-.15, .15), rng.uniform(-.15, .15), 1)), h * 0.5, 0.17, 0)
    br(Vector((0, 0, h * 0.5)), Vector((rng.uniform(-.2, .2), rng.uniform(-.2, .2), 1)), h * 0.45, 0.12, 4)
    cyl((0, 0, 0.25), 0.28, 0.5, bark, seg=10, r2=0.15)
    for i in range(3):
        a = rng.uniform(0, 6.28); beam((math.cos(a) * .1, math.sin(a) * .1, .2), (math.cos(a) * .6, math.sin(a) * .6, 0.02), 0.05, bark)

def grave(kind, seed):
    rng = random.Random(seed)
    st = mat_stone('gs', (0.42, 0.41, 0.38), 0.7, 1.2, False)
    soil = mat_plain('soil', (0.07, 0.05, 0.04), 0, 1.0)
    box((0, 0.2, 0.08), (0.9, 1.6, 0.16), soil, bevel=0.05, sub=1)
    if kind == 0:
        box((0, -0.55, 0.5), (0.7, 0.14, 1.0), st, (0.05, 0, 0.08), 0.05, 0, 0.03, 0.5)
        cyl((0, -0.55, 1.0), 0.35, 0.14, st, (math.pi / 2, 0, 0.08), 18)
    elif kind == 1:
        box((0, -0.5, 0.55), (0.16, 0.16, 1.1), st, (0, 0.25, 0.1), 0.02)
        box((0.0, -0.5, 0.85), (0.6, 0.15, 0.16), st, (0, 0.25, 0.1), 0.02)
    else:
        box((0, -0.5, 0.35), (0.8, 0.16, 0.7), st, (0.0, -0.4, 0.15), 0.06, 0, 0.04, 0.5)
        box((0.3, 0.1, 0.07), (0.5, 0.4, 0.14), st, (0, 0, 0.5), 0.05)

def lamp():
    iron = mat_plain('iron', (0.04, 0.04, 0.045), 0.8, 0.5)
    beam((0, 0, 0), (0, 0, 2.2), 0.05, iron)
    cyl((0, 0, 0.1), 0.14, 0.2, iron, seg=8)
    beam((0, 0, 2.1), (0.4, 0, 2.3), 0.025, iron)
    glow = mat_plain('glow', (1, 0.45, 0.1), 0, 0.4, (1, 0.42, 0.08), 3)
    box((0.4, 0, 2.05), (0.2, 0.2, 0.28), glow, bevel=0.02)
    box((0.4, 0, 2.22), (0.28, 0.28, 0.05), iron, bevel=0.01)
    box((0.4, 0, 1.9), (0.24, 0.24, 0.04), iron, bevel=0.01)
    bpy.ops.object.light_add(type='POINT', location=(0.4, 0, 2.0)); l = bpy.context.object
    l.data.energy = 8; l.data.color = (1, 0.6, 0.25); l.data.shadow_soft_size = 0.1

def cart(seed):
    wood = mat_wood('w1', (0.2, 0.13, 0.08)); wood2 = mat_wood('w2', (0.12, 0.08, 0.05), 0.95)
    box((0, 0, 0.75), (2.4, 1.3, 0.12), wood, bevel=0.02)
    for s in (-1, 1):
        box((0, s * 0.65, 1.0), (2.4, 0.1, 0.5), wood2, (0, 0, 0), 0.02)
    box((-1.2, 0, 1.0), (0.1, 1.3, 0.5), wood2, bevel=0.02)
    for s in (-1, 1):
        cyl((0.1, s * 0.75, 0.55), 0.55, 0.1, wood2, (math.pi / 2, 0, 0), 20)
        for k in range(4):
            a = k * math.pi / 4
            beam((0.1 - math.cos(a) * .52, s * 0.75, 0.55 - math.sin(a) * .52), (0.1 + math.cos(a) * .52, s * 0.75, 0.55 + math.sin(a) * .52), 0.03, wood2)
    beam((1.2, 0.3, 0.7), (3.0, 0.2, 0.3), 0.06, wood2); beam((1.2, -0.3, 0.7), (3.0, -0.2, 0.3), 0.06, wood2)
    sack = mat_cloth('sack', (0.35, 0.3, 0.2))
    sphere((-0.4, 0.1, 1.1), 0.4, sack, (1, 0.8, 0.8)); sphere((0.3, -0.2, 1.05), 0.33, sack, (1, 0.9, 0.7))

def tomb(seed):
    st = mat_stone('ts', (0.4, 0.4, 0.37), 0.6, 1.0, True)
    box((0, 0, 0.15), (2.0, 1.2, 0.3), st, bevel=0.05)
    box((0, 0, 0.6), (1.7, 0.9, 0.6), st, bevel=0.05)
    box((0.1, 0.0, 1.0), (1.8, 1.0, 0.18), st, (0, 0, 0.12), 0.04)
    box((0.7, 0.4, 1.12), (0.5, 0.3, 0.08), st, (0, 0, 0.5), 0.02)


def church(seed):
    rng = random.Random(seed)
    stone = mat_stone('cs', (0.40, 0.38, 0.35), 0.5, 0.8, True)
    wood = mat_wood('cw', (0.15, 0.10, 0.065)); wood2 = mat_wood('cw2', (0.11, 0.08, 0.05), 0.95)
    dark = mat_plain('cd', (0.004, 0.004, 0.006), 0, 1.0)
    L, Wd = 6.4, 3.4; hl, hw = L / 2, Wd / 2
    t = 0.5
    house2.ragged_wall((-hl, -hw, 0), (hl, -hw, 0), 3.6, t, stone, rng, 1.4)
    house2.ragged_wall((hl, -hw, 0), (hl, hw, 0), 4.6, t, stone, rng, 2.0)
    house2.ragged_wall((hl, hw, 0), (-hl, hw, 0), 3.2, t, stone, rng, 1.0)
    house2.ragged_wall((-hl, hw, 0), (-hl, -hw, 0), 3.6, t, stone, rng, 1.6)
    # 鐘楼（正面の角）
    box((-hl - 0.2, -hw - 0.2, 3.2), (1.9, 1.9, 6.4), stone, bevel=0.05)
    box((-hl - 0.2, -hw - 0.2, 6.5), (2.1, 2.1, 0.22), stone, bevel=0.04)
    for k in range(4):
        a = k * math.pi / 2
        box((-hl - 0.2 + math.cos(a) * 0.9, -hw - 0.2 + math.sin(a) * 0.9, 6.9), (0.3, 0.3, 0.55), stone, bevel=0.03)
    for k in (0, 1):
        box((-hl - 0.2, -hw - 0.2 - 0.96 * (1 - k), 5.2), (0.6, 0.6 if k else 0.1, 1.2) if False else (0.6, 0.1, 1.2), dark, bevel=0)
    box((-hl - 0.2 + 0.96, -hw - 0.2, 5.2), (0.1, 0.6, 1.2), dark, bevel=0)
    # 窓（尖頭アーチ風の暗い穴）
    for x in (-1.5, 0.0, 1.5):
        box((x, -hw - 0.02, 2.0), (0.6, 0.3, 1.5), dark, bevel=0)
        box((x, -hw - 0.02, 2.85), (0.4, 0.3, 0.3), dark, (0, 0, 0), 0)
    # 大扉
    box((-hl + 0.0, -hw - 0.4, 1.0), (1.2, 0.12, 2.0), wood2, (0, 0, 0), 0.02)
    box((-hl - 0.0, -hw - 0.35, 1.0), (1.0, 0.3, 1.8), dark, bevel=0)
    # 屋根の残骸（骨組みだけ）
    for i in range(7):
        x = -hl + 0.3 + i * (L - 0.6) / 6
        for s in (-1, 1):
            beam((x, s * (hw + 0.2), 3.7), (x, 0, 5.5), 0.07, wood2)
    beam((-hl, 0, 5.5), (hl, 0, 5.5), 0.1, wood)
    for i in range(4):
        x = -hl + 0.5 + i * 0.9
        box((x, -(hw + 0.2) / 2, 4.65), (0.8, 2.2, 0.08), wood, (-math.atan2(1.8, hw + 0.2), 0, 0), 0.01)
    # 折れた十字架
    beam((hl + 0.6, 0.0, 4.6), (hl + 0.6, 0.0, 5.7), 0.09, stone); beam((hl + 0.6 - 0.35, 0.0, 5.35), (hl + 0.6 + 0.35, 0.0, 5.35), 0.07, stone)
    for i in range(26):
        a = rng.uniform(0, math.tau); r = rng.uniform(1.15, 1.8)
        box((math.cos(a) * hl * r, math.sin(a) * hw * r * 1.1, 0.12), (rng.uniform(.2, .5), rng.uniform(.2, .45), rng.uniform(.12, .35)), stone, (0, 0, rng.uniform(0, 3)), 0.03)

def tower(seed):
    rng = random.Random(seed)
    stone = mat_stone('ts2', (0.38, 0.37, 0.35), 0.55, 0.9, True)
    dark = mat_plain('td', (0.004, 0.004, 0.006), 0, 1.0)
    cyl((0, 0, 3.4), 1.25, 6.8, stone, seg=28, bevel=0.0)
    cyl((0, 0, 6.9), 1.45, 0.3, stone, seg=28, bevel=0.0)
    for k in range(10):
        a = k * math.tau / 10
        if k in (2, 3, 7): continue
        box((math.cos(a) * 1.38, math.sin(a) * 1.38, 7.3), (0.45, 0.35, 0.55), stone, (0, 0, a + math.pi / 2), 0.03)
    for z in (2.0, 4.2, 5.8):
        for a in (math.radians(-45), math.radians(60)):
            box((math.cos(a) * 1.22, math.sin(a) * 1.22, z), (0.14, 0.4, 0.8), dark, (0, 0, a + math.pi / 2), 0)
    box((1.0, -1.1, 0.6), (0.9, 0.2, 1.2), dark, (0, 0, math.radians(-45)), 0)
    for i in range(22):
        a = rng.uniform(0, math.tau); r = rng.uniform(1.5, 2.3)
        box((math.cos(a) * r, math.sin(a) * r, 0.12), (rng.uniform(.2, .5), rng.uniform(.2, .45), rng.uniform(.12, .35)), stone, (0, 0, rng.uniform(0, 3)), 0.03)

JOBS = {
 'house0': (lambda: house2.build_house(3), 760, 800, 40, 0.12),
 'house1': (lambda: house2.build_house(11), 760, 800, 40, 0.12),
 'house2': (lambda: house2.build_house(27), 760, 800, 40, 0.12),
 'house3': (lambda: house2.build_house(42), 760, 800, 40, 0.12),
 'tree0': (lambda: dead_tree(1), 520, 640, 36, 0.12),
 'tree1': (lambda: dead_tree(2), 520, 640, 36, 0.12),
 'tree2': (lambda: dead_tree(5), 520, 640, 36, 0.12),
 'grave0': (lambda: grave(0, 1), 260, 260, 40, 0.06),
 'grave1': (lambda: grave(1, 2), 260, 260, 40, 0.06),
 'grave2': (lambda: grave(2, 3), 260, 260, 40, 0.06),
 'lamp': (lamp, 260, 460, 40, 0.1),
 'cart': (lambda: cart(1), 560, 440, 40, 0.1),
 'church': (lambda: church(7), 1000, 1050, 36, 0.14),
 'tower': (lambda: tower(3), 560, 960, 36, 0.1),
 'tomb': (lambda: tomb(1), 420, 360, 40, 0.1),
}
if __name__ == '__main__':
    name = sys.argv[-1]
    fn, W, H, spp, sh = JOBS[name]
    reset(); fn()
    setup_scene(W, H, spp)
    meta = render('/tmp/claude-0/s/692041324091/scratchpad/bl/out/%s.png' % name, W, H, sh)
    json.dump(meta, open('/tmp/claude-0/s/692041324091/scratchpad/bl/out/%s.json' % name, 'w'))
    print('META', name, meta)

# ================= 幽霊列車（SL・客車・無人駅・線路） =================
def _train_mats():
    iron = mat_plain('iron', (0.03, 0.03, 0.035), 0.9, 0.5)
    rust = mat_plain('rust', (0.12, 0.05, 0.03), 0.6, 0.8)
    eye = mat_plain('eye', (1, 0.05, 0.02), 0, 0.3, (1, 0.04, 0.02), 6)
    win = mat_plain('win', (0.4, 1, 0.8), 0, 0.3, (0.4, 1, 0.8), 4)
    dark = mat_plain('dark', (0.004, 0.004, 0.006), 0, 1.0)
    bone = mat_plain('bone', (0.7, 0.68, 0.6), 0, 0.7)
    return iron, rust, eye, win, dark, bone

def wheel(cx, cy, r, mat):
    cyl((cx, cy, r), r, 0.1, mat, (math.pi / 2, 0, 0), 20, bevel=0.01)
    for k in range(6):
        a = k * math.pi / 6 + 0.2
        beam((cx - math.cos(a) * r * .92, cy, r - math.sin(a) * r * .92), (cx + math.cos(a) * r * .92, cy, r + math.sin(a) * r * .92), 0.025, mat)

def loco():
    iron, rust, eye, win, dark, bone = _train_mats()
    box((0, 0, 0.5), (3.0, 0.95, 0.22), iron, bevel=0.02)
    cyl((0.45, 0, 1.0), 0.46, 1.9, rust, (0, math.pi / 2, 0), 24, bevel=0.0)
    cyl((1.42, 0, 1.0), 0.47, 0.12, iron, (0, math.pi / 2, 0), 24, bevel=0.0)
    box((-0.95, 0, 1.35), (0.95, 1.0, 1.25), iron, bevel=0.03)
    box((-0.95, 0, 2.05), (1.2, 1.2, 0.1), rust, bevel=0.02)
    for s in (-1, 1):
        box((-0.95, s * 0.51, 1.55), (0.45, 0.04, 0.4), win, bevel=0)
    box((-1.46, 0, 1.55), (0.04, 0.5, 0.4), win, bevel=0)
    cyl((1.0, 0, 1.72), 0.12, 0.7, iron, seg=14, r2=0.2)
    sphere((0.4, 0, 1.55), 0.22, rust, (1, 1, 0.7))
    sphere((-0.1, 0, 1.52), 0.15, iron, (1, 1, 0.8))
    # 顔：暗い口と赤い目と牙
    box((1.5, 0, 0.8), (0.1, 0.5, 0.2), dark, bevel=0)
    for s in (-1, 1):
        sphere((1.5, s * 0.2, 1.1), 0.08, eye, (0.5, 1, 1))
    for k in range(5):
        box((1.52, -0.22 + k * 0.11, 0.78), (0.05, 0.05, 0.13), bone, bevel=0)
    # 排障器
    for k in range(7):
        y = -0.4 + k * 0.133
        beam((1.45, y, 0.28), (1.95, y * 1.6, 0.15), 0.025, iron)
    beam((1.95, -0.64, 0.15), (1.95, 0.64, 0.15), 0.03, iron)
    for s in (-1, 1):
        for cx in (-0.95, -0.1, 0.75):
            wheel(cx, s * 0.55, 0.36 if cx < 0.7 else 0.3, iron)
        beam((-0.95, s * 0.6, 0.38), (0.75, s * 0.6, 0.32), 0.03, rust)

def coach(seed):
    iron, rust, eye, win, dark, bone = _train_mats()
    rng = random.Random(seed)
    box((0, 0, 0.5), (2.15, 0.95, 0.2), iron, bevel=0.02)
    box((0, 0, 1.25), (2.1, 1.0, 1.3), mat_plain('body', (0.05, 0.065, 0.06), 0.5, 0.6), bevel=0.03)
    cyl((0, 0, 1.9), 0.55, 2.1, rust, (0, math.pi / 2, 0), 20, bevel=0.0).scale = (1, 1, 0.45)
    for s in (-1, 1):
        for k in range(5):
            if rng.random() < 0.15: continue
            box((-0.8 + k * 0.4, s * 0.51, 1.45), (0.22, 0.04, 0.4), win, bevel=0)
        for cx in (-0.7, 0.7):
            wheel(cx, s * 0.55, 0.28, iron)
    box((1.07, 0, 0.85), (0.08, 0.5, 0.3), iron, bevel=0)

def station():
    st = mat_stone('ts', (0.4, 0.4, 0.37), 0.7, 1.0, True)
    wd = mat_wood('w1', (0.18, 0.115, 0.07)); wd2 = mat_wood('w2', (0.11, 0.075, 0.05), 0.95)
    glow = mat_plain('glow', (0.4, 1, 0.8), 0, 0.4, (0.4, 1, 0.75), 3)
    iron = mat_plain('iron', (0.03, 0.03, 0.035), 0.9, 0.5)
    rng = random.Random(4)
    box((0, 0, 0.15), (6.4, 2.0, 0.3), st, bevel=0.04)
    for x in (-2.6, 2.6):
        beam((x, 0.8, 0.3), (x, 0.8, 2.6), 0.08, wd)
        beam((x, -0.8, 0.3), (x, -0.8, 2.6), 0.08, wd)
    roof = box((0, 0, 2.7), (6.6, 2.4, 0.18), wd2, bevel=0.02)
    cm = mat_plain('cut', (1, 0, 0))
    for k in range(3):
        c = box((rng.uniform(-2.5, 2.5), rng.uniform(-0.7, 0.7), 2.7), (rng.uniform(.8, 1.4), rng.uniform(.5, .9), 0.6), None, (0, 0, rng.uniform(0, 3)), 0, 0)
        bm = roof.modifiers.new('b', 'BOOLEAN'); bm.object = c; bm.operation = 'DIFFERENCE'; bm.solver = 'FLOAT'
        c.hide_viewport = True; c.hide_render = True
    box((0, 0.85, 2.0), (2.0, 0.08, 0.6), wd, (0, 0, 0), 0.01)
    box((-2.0, -0.7, 0.55), (1.4, 0.4, 0.1), wd, bevel=0.02)
    for x in (-2.5, -1.5):
        box((x, -0.7, 0.35), (0.1, 0.35, 0.3), wd2, bevel=0)
    beam((-2.6, 0.6, 2.6), (-2.6, 0.6, 2.25), 0.015, iron)
    box((-2.6, 0.6, 2.1), (0.2, 0.2, 0.3), glow, bevel=0.02)
    bpy.ops.object.light_add(type='POINT', location=(-2.6, 0.6, 2.1)); l = bpy.context.object
    l.data.energy = 30; l.data.color = (0.5, 1, 0.8)
    for i in range(10):
        a = rng.uniform(0, 6.28)
        box((math.cos(a) * 3.8, math.sin(a) * 1.8, 0.08), (rng.uniform(.15, .4), rng.uniform(.15, .35), rng.uniform(.1, .2)), st, (0, 0, a), 0.03)

def track_seg():
    iron = mat_plain('iron', (0.2, 0.2, 0.22), 0.9, 0.4)
    wd2 = mat_wood('w2', (0.1, 0.07, 0.05), 0.95)
    for s in (-1, 1):
        box((0, s * 0.4, 0.16), (2.0, 0.07, 0.1), iron, bevel=0.01)
    for k in (-0.5, 0.5):
        box((k, 0, 0.07), (0.22, 1.3, 0.09), wd2, bevel=0.01)

CATS_EXTRA = {'rust': 'rust', 'eye': 'eye', 'win': 'win', 'bone': 'bone', 'body': 'trainbody', 'cut': 'stone'}
JOBS.update({
 'loco': (loco, 760, 560, 36, 0.12), 'coach0': (lambda: coach(1), 700, 520, 36, 0.12),
})

# ================= 村の小物 =================
def stall(seed):
    rng = random.Random(seed)
    wd = mat_wood('w1', (0.2, 0.13, 0.08)); wd2 = mat_wood('w2', (0.12, 0.08, 0.05), 0.95)
    a = mat_cloth('sack', (0.45, 0.12, 0.1)); b = mat_cloth('sack', (0.7, 0.62, 0.5))
    box((0, 0, 0.55), (2.4, 1.0, 0.9), wd, bevel=0.03)
    box((0, 0, 1.03), (2.5, 1.1, 0.07), wd2, bevel=0.02)
    for x in (-1.15, 1.15):
        for y in (-0.5, 0.5):
            beam((x, y, 0.0), (x, y, 2.3), 0.05, wd)
    for i in range(8):
        x = -1.4 + i * 0.4
        mat = a if i % 2 == 0 else b
        o = box((x + 0.2, 0, 2.5), (0.4, 1.5, 0.05), mat, (math.radians(12), 0, 0), 0.0)
    box((0, -0.62, 2.18), (2.8, 0.05, 0.28), a, bevel=0)
    for k in range(5):
        box((-0.8 + k * 0.4, -0.15, 1.15), (0.22, 0.2, 0.14), mat_cloth('sack', (0.3 + 0.1 * k % 0.4, 0.2, 0.15)), (0, 0, rng.uniform(0, 3)), 0.02)
    box((1.6, 0.2, 0.25), (0.6, 0.6, 0.5), wd2, (0, 0, 0.3), 0.03)
    cyl((-1.7, 0.4, 0.3), 0.28, 0.6, wd2, seg=14)

def banner():
    iron = mat_plain('iron', (0.03, 0.03, 0.035), 0.8, 0.5)
    bn = mat_cloth('banner', (0.35, 0.08, 0.45))
    gold = mat_plain('gold', (0.8, 0.6, 0.2), 1.0, 0.35)
    beam((0, 0, 0), (0, 0, 3.4), 0.05, iron)
    sphere((0, 0, 3.45), 0.09, gold)
    beam((0, 0, 3.2), (0.9, 0, 3.2), 0.025, iron)
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0.45, 0, 2.55)); p = bpy.context.object
    p.scale = (0.8, 1, 1.3); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    p.rotation_euler = (math.radians(90), 0, 0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.subdivide(number_cuts=6); bpy.ops.object.mode_set(mode='OBJECT')
    # 裾をぎざぎざに
    for v in p.data.vertices:
        if v.co.z < 2.0: v.co.z += 0.12 * math.sin(v.co.x * 14)
        v.co.y += 0.05 * math.sin(v.co.z * 5)
    sol = p.modifiers.new('s', 'SOLIDIFY'); sol.thickness = 0.01
    p.data.materials.append(bn)
    box((0.45, -0.02, 2.7), (0.08, 0.02, 0.7), gold, bevel=0.005)
    box((0.45, -0.02, 2.75), (0.4, 0.02, 0.08), gold, bevel=0.005)

def bonfire():
    st = mat_stone('gs', (0.35, 0.34, 0.32), 0.3, 1.0, False)
    wd = mat_wood('w2', (0.07, 0.05, 0.04), 0.95)
    glow = mat_plain('glow', (1, 0.4, 0.08), 0, 0.5, (1, 0.35, 0.05), 5)
    for k in range(10):
        a = k * math.tau / 10
        box((math.cos(a) * 0.7, math.sin(a) * 0.7, 0.12), (0.34, 0.28, 0.24), st, (0, 0, a), 0.04, 0, 0.04, 0.4)
    for k in range(6):
        a = k * math.tau / 6 + 0.3
        beam((math.cos(a) * 0.55, math.sin(a) * 0.55, 0.12), (0, 0, 0.55), 0.07, wd)
    sphere((0, 0, 0.2), 0.3, glow, (1, 1, 0.5))

def statue_knight():
    st = mat_stone('ts', (0.32, 0.32, 0.31), 0.5, 1.0, False)
    box((0, 0, 0.35), (1.5, 1.5, 0.7), st, bevel=0.05)
    box((0, 0, 0.8), (1.2, 1.2, 0.2), st, bevel=0.04)
    for x in (-0.14, 0.14):
        capsule_ = beam((x, 0, 0.9), (x, 0, 1.85), 0.1, st)
    box((0, 0, 2.2), (0.55, 0.32, 0.7), st, bevel=0.06, sub=1)
    sphere((0, 0, 2.75), 0.17, st)
    box((0, -0.05, 2.9), (0.2, 0.05, 0.12), st, bevel=0.01)
    beam((0.34, 0, 2.5), (0.34, 0, 2.0), 0.07, st); beam((-0.34, 0, 2.5), (-0.5, -0.1, 3.2), 0.07, st)
    box((-0.5, -0.1, 3.8), (0.08, 0.03, 1.3), st, bevel=0.01)
    box((0.48, -0.1, 2.1), (0.1, 0.45, 0.7), st, bevel=0.03)

def statue_angel():
    st = mat_stone('ts', (0.4, 0.4, 0.4), 0.45, 1.0, False)
    box((0, 0, 0.3), (1.4, 1.4, 0.6), st, bevel=0.05)
    cyl((0, 0, 1.5), 0.42, 1.8, st, seg=18, r2=0.22)
    sphere((0, 0, 2.55), 0.19, st)
    beam((0.2, 0, 2.2), (0.5, -0.4, 2.0), 0.06, st); beam((-0.2, 0, 2.2), (-0.5, -0.4, 2.0), 0.06, st)
    for s in (-1, 1):
        for k in range(4):
            beam((s * 0.15, 0.2, 2.3), (s * (0.6 + k * 0.35), 0.45, 2.9 - k * 0.3), 0.04, st)
        box((s * 0.9, 0.35, 2.4), (0.9, 0.04, 0.6), st, (0, 0, s * 0.3), 0.01)

def stash():
    wd = mat_wood('w1', (0.22, 0.14, 0.08)); iron = mat_plain('iron', (0.05, 0.05, 0.055), 0.8, 0.5); gold = mat_plain('gold', (0.8, 0.6, 0.2), 1.0, 0.35)
    st = mat_stone('ts', (0.4, 0.4, 0.38), 0.2, 1.0, False)
    box((0, 0, 0.1), (2.2, 1.6, 0.2), st, bevel=0.03)
    box((0, 0, 0.75), (1.7, 1.1, 1.1), wd, bevel=0.04)
    cyl((0, 0, 1.3), 0.55, 1.7, wd, (0, math.pi / 2, 0), 20, bevel=0.0).scale = (0.5, 1, 1)
    for x in (-0.7, 0, 0.7):
        box((x, 0, 0.9), (0.1, 1.15, 1.2), iron, bevel=0.01)
    box((0, -0.58, 0.9), (0.22, 0.06, 0.3), gold, bevel=0.01)

def waypoint():
    st = mat_stone('ts', (0.42, 0.42, 0.4), 0.4, 1.0, True)
    glow = mat_plain('win', (0.4, 0.8, 1.0), 0, 0.3, (0.4, 0.8, 1.0), 4)
    cyl((0, 0, 0.12), 1.5, 0.24, st, seg=32, bevel=0.0)
    cyl((0, 0, 0.3), 1.2, 0.12, st, seg=32, bevel=0.0)
    cyl((0, 0, 0.37), 0.95, 0.03, glow, seg=32, bevel=0.0)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        x, y = math.cos(a) * 1.15, math.sin(a) * 1.15
        box((x, y, 0.9), (0.28, 0.28, 1.3), st, (0, 0, a), 0.03)
        cone = cyl((x, y, 1.75), 0.14, 0.5, glow, seg=4, r2=0.01)

def hearse():
    bn = mat_plain('iron', (0.025, 0.025, 0.03), 0.6, 0.5)
    rust = mat_plain('rust', (0.12, 0.05, 0.03), 0.6, 0.8)
    bone = mat_plain('bone', (0.78, 0.74, 0.62), 0, 0.7)
    wd2 = mat_wood('w2', (0.08, 0.055, 0.04), 0.95)
    eye = mat_plain('eye', (1, 0.1, 0.02), 0, 0.3, (1, 0.1, 0.02), 6)
    glow = mat_plain('glow', (1, 0.4, 0.08), 0, 0.5, (1, 0.35, 0.05), 5)
    box((0, 0, 0.9), (2.8, 1.6, 0.18), wd2, bevel=0.02)
    box((0, 0, 1.7), (2.6, 1.5, 1.5), bn, bevel=0.05)
    box((0, 0, 2.55), (2.9, 1.7, 0.2), rust, bevel=0.03)
    for s in (-1, 1):
        cyl((-0.6, s * 0.95, 0.65), 0.65, 0.12, wd2, (math.pi / 2, 0, 0), 22, bevel=0.0)
        cyl((0.8, s * 0.95, 0.5), 0.5, 0.12, wd2, (math.pi / 2, 0, 0), 22, bevel=0.0)
    sphere((1.35, 0, 2.0), 0.3, bone, (0.9, 0.9, 1.0)); box((1.4, 0, 1.9), (0.1, 0.3, 0.1), bn, bevel=0)
    for s in (-1, 1): sphere((1.58, s * 0.12, 2.05), 0.06, eye)
    for h in (-1, 1):
        y = h * 0.55; x0 = 3.0
        box((x0, y, 1.35), (1.5, 0.45, 0.55), bone, bevel=0.1, sub=1)
        for lx in (x0 - 0.55, x0 + 0.55):
            for ly in (y - 0.15, y + 0.15):
                beam((lx, ly, 1.1), (lx, ly, 0.08), 0.05, bone)
        beam((x0 + 0.7, y, 1.45), (x0 + 1.15, y, 2.05), 0.1, bone)
        sphere((x0 + 1.3, y, 2.1), 0.18, bone, (1.6, 0.8, 0.8))
        for s in (-1, 1): sphere((x0 + 1.4, y + s * 0.1, 2.18), 0.04, eye)
        beam((x0 + 1.2, y - 0.1, 2.25), (x0 + 1.15, y - 0.25, 2.7), 0.03, bone)
        beam((x0 + 1.2, y + 0.1, 2.25), (x0 + 1.15, y + 0.25, 2.7), 0.03, bone)
        for k in range(5):
            cyl((x0 + 0.5 - k * 0.2, y, 1.9 + 0.1 * math.sin(k)), 0.12, 0.5, glow, seg=6, r2=0.01)
        sphere((x0 - 0.75, y, 1.25), 0.3, bone, (0.5, 0.8, 0.8))
    beam((1.4, 0, 0.9), (2.5, 0, 1.05), 0.05, wd2)

JOBS3 = {'stall0': lambda: stall(1), 'stall1': lambda: stall(2), 'banner': banner, 'bonfire': bonfire, 'statue0': statue_knight, 'statue1': statue_angel, 'stash': stash, 'waypoint': waypoint, 'hearse': hearse}
