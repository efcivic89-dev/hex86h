import sys, random, math
sys.path.insert(0, '/tmp/claude-0/s/692041324091/scratchpad/bl')
from vlib import *

def ragged_wall(p0, p1, h, th, mat, rng, hmin=0.5):
    """連続した壁（レンガ模様）を作り、上端を乱数の箱でブール差分して崩れた形にする"""
    p0 = Vector(p0); p1 = Vector(p1)
    L = (p1 - p0).length; d = (p1 - p0) / L; ang = math.atan2(d.y, d.x)
    c = (p0 + p1) / 2
    w = box((c.x, c.y, h / 2), (L, th, h), mat, (0, 0, ang), 0.03, 0)
    # ブール用に細分化は不要。切り欠き
    cut_mat = mat_plain('cut', (1, 0, 0))
    n = max(2, int(L / 0.9))
    for i in range(n):
        t = (i + rng.random()) / n
        cx = p0 + d * (L * t)
        cw = rng.uniform(0.3, 1.0); ch = rng.uniform(0.2, h - hmin)
        cutter = box((cx.x, cx.y, h - ch / 2 + 0.01 + rng.uniform(0, 0.2)), (cw, th * 3, ch + 0.4), None, (0, 0, ang + rng.uniform(-0.15, 0.15)), 0, 0)
        cutter.rotation_euler.x = rng.uniform(-0.3, 0.3)
        bm = w.modifiers.new('b', 'BOOLEAN'); bm.object = cutter; bm.operation = 'DIFFERENCE'; bm.solver = 'FLOAT'
        cutter.hide_render = True; cutter.display_type = 'WIRE'; cutter.hide_viewport = True
    return w

def build_house(seed):
    rng = random.Random(seed)
    stone = mat_stone('st', (0.40, 0.38, 0.35), 0.45, 1.0, True)
    wood = mat_wood('wd', (0.22, 0.14, 0.08))
    wood2 = mat_wood('wd2', (0.13, 0.09, 0.06), 0.95)
    plaster = mat_stone('pl', (0.55, 0.5, 0.42), 0.25, 1.6, False)
    roof = mat_wood('rf', (0.17, 0.10, 0.065), 0.95)
    dark = mat_plain('dark', (0.005, 0.005, 0.007), 0, 1.0)
    W, D = 4.4, 3.4; hw, hd = W / 2, D / 2
    t = 0.38
    ragged_wall((-hw, -hd, 0), (hw, -hd, 0), 2.0, t, stone, rng, 0.9)
    ragged_wall((hw, -hd, 0), (hw, hd, 0), 2.0, t, stone, rng, 0.7)
    ragged_wall((hw, hd, 0), (-hw, hd, 0), 1.4, t, stone, rng, 0.4)
    ragged_wall((-hw, hd, 0), (-hw, -hd, 0), 2.0, t, stone, rng, 0.8)
    # 二階：木骨組み＋漆喰
    zf = 2.0
    for x in (-hw + 0.1, -hw / 2.5, hw / 2.5, hw - 0.1):
        beam((x, -hd, zf), (x, -hd, 3.45 + rng.uniform(-0.3, 0.1)), 0.075, wood)
    beam((-hw, -hd, zf + 0.05), (hw, -hd, zf + 0.05), 0.08, wood)
    beam((-hw, -hd, 3.2), (hw, -hd, 3.2), 0.07, wood)
    box((-hw / 1.25, -hd, 2.62), (hw / 2.2, 0.14, 1.1), plaster, bevel=0.02)
    box((hw / 1.25, -hd, 2.62), (hw / 2.2, 0.14, 1.1), plaster, bevel=0.02)
    box((hw, 0, 2.6), (0.14, D * 0.5, 1.2), plaster, bevel=0.02)
    # 屋根（左半分は残り、右半分は梁だけ）
    rz = 4.5; ez = 3.2
    for i in range(9):
        x = -hw - 0.25 + i * (W + 0.5) / 8
        for s in (-1, 1):
            beam((x, s * (hd + 0.35), ez), (x, 0, rz), 0.05, wood2)
    beam((-hw - 0.25, 0, rz), (hw + 0.25, 0, rz), 0.08, wood)
    for s in (-1, 1):
        beam((-hw - 0.25, s * (hd + 0.35), ez), (hw + 0.25, s * (hd + 0.35), ez), 0.06, wood)
    ang = math.atan2(rz - ez, hd + 0.35)
    slope = math.hypot(rz - ez, hd + 0.35)
    for s in (-1, 1):
        for i in range(12):
            if s == -1 and i > 6 and i < 10: continue      # 手前側に穴
            if s == 1 and rng.random() < 0.6: continue      # 奥側は大部分が抜ける
            x0 = -hw - 0.25 + i * (W + 0.5) / 12
            y = s * (hd + 0.35) / 2; z = (rz + ez) / 2 + 0.05
            box((x0 + (W + 0.5) / 24, y, z), ((W + 0.5) / 12 * 0.96, slope, 0.07), roof, (-s * ang * -1 if False else (ang if s == -1 else -ang), 0, 0), 0.012, 0)
    # 煙突
    box((hw - 0.55, 0.2, 2.9), (0.75, 0.75, 5.8), stone, bevel=0.04)
    box((hw - 0.55, 0.2, 5.85), (0.9, 0.9, 0.16), stone, bevel=0.03)
    # 戸・窓
    box((-0.4, -hd - 0.02, 0.58), (0.95, 0.3, 1.16), dark, bevel=0)
    box((-0.05, -hd - 0.2, 0.55), (0.55, 0.07, 1.05), wood2, (0, 0.15, 0.4), 0.01)
    box((hw * 0.6, -hd - 0.02, 1.2), (0.55, 0.3, 0.6), dark, bevel=0)
    # 瓦礫
    for i in range(22):
        a = rng.uniform(0, math.tau); r = rng.uniform(1.0, 1.6)
        box((math.cos(a) * hw * r, math.sin(a) * hd * r, 0.1), (rng.uniform(.15, .45), rng.uniform(.15, .4), rng.uniform(.1, .3)), stone, (0, 0, rng.uniform(0, 3)), 0.03)
    beam((hw + 0.3, hd + 0.5, 0.12), (hw + 1.3, hd + 1.3, 0.55), 0.08, wood2)
    cyl((-hw - 0.55, -hd + 0.2, 0.33), 0.3, 0.66, wood2, seg=14)

if __name__ == '__main__':
    out = sys.argv[-1]; seed = int(sys.argv[-2])
    reset(); build_house(seed)
    W, H = 760, 800
    setup_scene(W, H, 40)
    print(render(out, W, H, 0.12))
