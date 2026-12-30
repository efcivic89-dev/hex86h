import sys, random, math, json
sys.path.insert(0, '/tmp/claude-0/s/692041324091/scratchpad/bl')
from vlib import *
def build_house(seed, mirror=False, W=4.2, D=3.4):
    rng = random.Random(seed)
    stone = mat_stone('st', (0.36, 0.35, 0.33), 0.5, 1.0, True)
    stone2 = mat_stone('st2', (0.28, 0.27, 0.26), 0.7, 0.8, True, 0.2)
    wood = mat_wood('wd')
    wood2 = mat_wood('wd2', (0.12, 0.08, 0.05), 0.95)
    plaster = mat_stone('pl', (0.52, 0.48, 0.4), 0.3, 1.4, False)
    roof = mat_wood('rf', (0.16, 0.09, 0.06), 0.95)
    sx = -1 if mirror else 1
    hw, hd = W / 2, D / 2
    # 基礎の石壁（4面）。手前の面は低く崩れる
    jag_wall(-hw, -hd, hw, -hd, 1.7, 0.34, stone, rng, broken=0.35)
    jag_wall(hw, -hd, hw, hd, 1.7, 0.34, stone, rng, broken=0.4)
    jag_wall(hw, hd, -hw, hd, 1.1, 0.34, stone, rng, broken=0.7, base_h=0.4)
    jag_wall(-hw, hd, -hw, -hd, 1.7, 0.34, stone, rng, broken=0.3)
    # 二階の骨組み（半木造）：残った柱・梁・漆喰
    for x in (-hw + 0.1, -hw / 3, hw / 3, hw - 0.1):
        top = 3.3 + rng.uniform(-0.25, 0.1)
        beam((x, -hd, 1.6), (x, -hd, top), 0.07, wood)
        beam((x, hd, 1.2), (x, hd, top - 0.6 * rng.random()), 0.07, wood)
    beam((-hw, -hd, 2.2), (hw, -hd, 2.2), 0.06, wood); beam((-hw, -hd, 3.1), (hw, -hd, 3.1), 0.06, wood)
    for (a, b) in ((-hw + 0.1, -hw / 3), (hw / 3, hw - 0.1)):
        box(((a + b) / 2, -hd, 2.55), (abs(b - a) - 0.1, 0.12, 1.0), plaster, bevel=0.02, disp=0.04)
    box((hw, 0, 2.6), (0.12, D * 0.45, 1.6), plaster, bevel=0.02, disp=0.04)
    # 屋根：残った半分＋むき出しの垂木
    ridge_h = 4.4
    for side in (-1, 1):
        for i in range(8):
            x = -hw - 0.3 + i * (W + 0.6) / 7
            y0 = side * (hd + 0.45); z0 = 2.9
            beam((x, y0, z0), (x, 0, ridge_h), 0.045, wood2)
    beam((-hw - 0.3, 0, ridge_h), (hw + 0.3, 0, ridge_h), 0.07, wood)
    # 屋根板（片側は大きく抜ける）
    for side in (-1, 1):
        for i in range(10):
            if (side == 1 and rng.random() < 0.55) or rng.random() < 0.15:
                continue
            x = -hw - 0.3 + i * (W + 0.6) / 10
            y0 = side * (hd + 0.45); y1 = 0
            ym = (y0 + y1) / 2; zm = (2.9 + ridge_h) / 2
            ang = math.atan2(ridge_h - 2.9, abs(y0))
            o = box((x + 0.2, ym, zm + 0.03), ((W + 0.6) / 10 * 0.98, abs(y0) / math.cos(ang), 0.06), roof, (side * -ang, 0, 0), 0.01, 0, 0.03, 0.3)
    # 煙突
    box((hw - 0.4, 0, 2.6), (0.7, 0.7, 5.2), stone2, bevel=0.04, disp=0.05)
    box((hw - 0.4, 0, 5.3), (0.82, 0.82, 0.15), stone2, bevel=0.03)
    # 戸口と窓：暗い穴と傾いた戸板
    box((-0.2, -hd - 0.2, 0.55), (0.9, 0.12, 1.1), mat_plain('dark', (0.01, 0.01, 0.012), 0, 1.0), bevel=0)
    box((0.0, -hd - 0.24, 0.55), (0.55, 0.06, 1.0), wood2, (0, 0.1, 0.35), 0.01)
    box((hw * 0.65, -hd - 0.19, 1.15), (0.5, 0.1, 0.55), mat_plain('dark2', (0.01, 0.01, 0.012), 0, 1.0), bevel=0)
    box((hw * 0.65 + 0.35, -hd - 0.24, 1.1), (0.3, 0.04, 0.55), wood2, (0, 0, -0.25), 0.01)
    # 瓦礫・折れた梁・樽
    for i in range(18):
        a = rng.uniform(0, math.tau); r = rng.uniform(hw * 0.8, hw * 1.5)
        box((math.cos(a) * r * 1.1, math.sin(a) * r * 0.9, 0.1), (rng.uniform(0.15, 0.4), rng.uniform(0.15, 0.35), rng.uniform(0.1, 0.25)), stone, (0, 0, rng.uniform(0, 3)), 0.03, 0, 0.05, 0.4)
    beam((hw + 0.2, hd + 0.6, 0.15), (hw + 1.4, hd + 1.4, 0.7), 0.08, wood2)
    beam((-hw - 0.2, hd + 0.5, 0.12), (-hw + 1.1, hd + 1.6, 0.12), 0.07, wood2)
    cyl((-hw - 0.5, -hd + 0.3, 0.32), 0.3, 0.64, wood2, (0, 0, 0), 14)
    # 全体を左右反転
    if mirror:
        for o in bpy.context.scene.objects:
            if o.type == 'MESH' and not o.is_shadow_catcher:
                o.location.x *= -1; o.scale.x *= -1
                o.rotation_euler.z *= -1
    return

if __name__ == '__main__':
    out = sys.argv[-1]
    seed = int(sys.argv[-2])
    reset()
    build_house(seed, False)
    W, H = 1100, 1100
    cam = setup_scene(W, H, 48)
    print(render(out, W, H, 0.20))
