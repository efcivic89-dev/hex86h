from hum import *
import sc, zlib, traceback
from cat import glowc, recol, pair, lin, crystals as _cr
W = {}
def rcone(a, b, ra, rb):   # 端が平らな円柱・円錐
    a = V(*a); b = V(*b); ab = b - a; L = float(np.linalg.norm(ab)) + 1e-9; u = ab / L; sl = L / math.hypot(L, ra - rb); rd = min(.012, ra * .3 + .002, L * .2)
    def f(p):
        q = p - a; t = q @ u; r = np.linalg.norm(q - t[..., None] * u, axis=-1); d1 = (r - (ra + (rb - ra) * np.clip(t / L, 0, 1))) * sl + rd; d2 = np.abs(t - L / 2) - L / 2 + rd
        return np.hypot(np.maximum(d1, 0), np.maximum(d2, 0)) + np.minimum(np.maximum(d1, d2), 0) - rd
    m = max(ra, rb); e = m * np.sqrt(np.maximum(0, 1 - u * u)) + .02; return f, np.minimum(a, b) - e, np.maximum(a, b) + e
def model(name, tri=5000, tex=512, h=.02, moss=.35, ao=.6, bd=1.4, cell=None, blood=0.0, seed=0, mats=None, mossc=None, hs=1.0, ground=.5):
    def deco(fn):
        def mk(out):
            reset(); r = np.random.default_rng(zlib.crc32(name.encode()) + seed); sc.RNG = hum_RNG(r); sc.MOSS = moss; sc.MOSSC = mossc or (.05, .075, .022); sc.CELL = cell or (.52, .52, .24)
            S = Sculpt({'root': ((0, 0, 0), (0, 0, 1), None), 'head': ((0, 0, 1.58), (0, 0, 1.8), None)}, h, mats, seed); S.ao = ao; S.bd = bd; S.R = r; fn(S); finish(S, name, out, tri, tex, None, None, blood=blood, ground=ground, seed=seed)
        W[name] = mk; return fn
    return deco
def hum_RNG(r): import hum; hum.RNG = r; return r
A = lambda S, g, m, k=.0, d=None, sub=False: S.add(g, m, 'root', k=max(k, .001), d=d, sub=sub)
bx = lambda S, c, h_, m, d=None, rot=None, rd=.02, k=.0, sub=False: A(S, rbox(c, h_, rd, rot), m, k, d, sub)
rough = lambda a=.02, f=5: lambda p: a * (fbm(p, f, 4) - .5) * 2
beam = lambda S, a, b, r=.07, m='wood': A(S, sqb(a, b, r), m, .0, lambda p: .006 * (fbm(p * V(3, 3, 3), 4, 3) - .5) * 2)
def sqb(a, b, r):
    a, b = V(*a), V(*b); q = Vector(b - a).to_track_quat('Z', 'Y').to_matrix(); R = np.array(q, np.float32); L = float(np.linalg.norm(b - a)) / 2; c = (a + b) / 2; hh = V(r, r, L) - .012
    def f(p): x = np.abs((p - c) @ R) - hh; return np.linalg.norm(np.maximum(x, 0), axis=-1) + np.minimum(x.max(-1), 0) - .012
    e = np.abs(b - a) / 2 + r * 1.5; return f, c - e, c + e
def half(g, fn):   # g を fn>0 の範囲だけ残す（壊れた壁など）
    f, lo, hi = g; return (lambda p: np.maximum(f(p), fn(p))), lo, hi
def ragtop(z, a=.5, f=1.3, s=0): return lambda p: (p[..., 2] - z + a * (fbm(p * V(1, 1, .0) + s, f, 3) - .5) * 2.4) * .7
def window(S, x, y, z, ax, w=.26, h_=.42, lit=True, bars=True):   # ax: 0=±Y面 1=±X面（向きは座標の符号で決まる）
    sg = np.sign(y if ax == 0 else x); H_ = (w, .16, h_) if ax == 0 else (.16, w, h_); bx(S, (x, y, z), H_, 'dark', sub=True, rd=.01, k=.01); q = (x, y - sg * .13, z) if ax == 0 else (x - sg * .13, y, z); bx(S, q, (w, .02, h_) if ax == 0 else (.02, w, h_), 'win' if lit else 'dark', rd=.004)
    o = lambda u, v_: (x + u, y + sg * .03, z + v_) if ax == 0 else (x + sg * .03, y + u, z + v_); fr = w + .05
    for u in (-fr, fr): beam(S, o(u, -h_ - .1), o(u, h_ + .1), .05)
    for v_ in (-h_ - .06, h_ + .06): beam(S, o(-fr - .06, v_), o(fr + .06, v_), .055)
    if bars: beam(S, o(0, -h_), o(.02, h_), .022); beam(S, o(-w, .06), o(w, .0), .022)
    if not lit: beam(S, o(-w - .1, -.2), o(w + .1, .16), .055, 'plank'); beam(S, o(-w - .08, .28), o(w + .1, .02), .05, 'plank')
def door(S, x, y, z, w=.42, h_=.85): bx(S, (x, y, z + h_), (w, .16, h_), 'dark', sub=True, k=.01); bx(S, (x + .05, y + .10, z + h_), (w, .03, h_), 'plank', plankd(.17), rd=.01); [beam(S, (x + u, y - .03, z), (x + u, y - .03, z + 2 * h_ + .05), .075) for u in (-w - .05, w + .05)]; beam(S, (x - w - .18, y - .04, z + 2 * h_ + .08), (x + w + .18, y - .04, z + 2 * h_ + .05), .085); [bx(S, (x + .05, y + .06, z + q), (w - .02, .02, .03), 'iron', rd=.005) for q in (.4, 1.3)]; bx(S, (x, y - .3, z + .02), (w + .15, .25, .08), 'stone', rough(.02), rd=.02); skull_ornament(S, (x, y - .16, z + 2 * h_ + .26), 2.0, 'root')
def roof(S, x0, x1, y0, y1, z, hgt, over=.35, holes=2, seed=0, m='tile'):
    yc = (y0 + y1) / 2; W_ = (y1 - y0) / 2 + over; xc = (x0 + x1) / 2; L = (x1 - x0) / 2 + over; an = math.atan2(hgt, W_); sl = math.hypot(hgt, W_) / 2; R = np.random.default_rng(seed + 11)
    hs_ = [(xc + (R.random() - .5) * L * 1.3, R.choice([-1, 1]), .2 + .5 * R.random(), .28 + .25 * R.random()) for _ in range(holes)]
    for s in (1, -1):
        c = (xc, yc + s * W_ / 2, z + hgt / 2 + .02); rot = (-s * an, 0, 0); RR = rotm(rot); cc = V(*c)
        def shing(p, s=s): q = (p - cc) @ RR; u = q[..., 1] * s / .2; r_ = np.floor(u); v_ = q[..., 0] / .22 + .5 * (r_ % 2); return .035 * (u - r_) + .012 * (vnoise(np.stack([np.floor(v_) * 3.1, r_ * 2.7, r_ * 0], -1), 1.) - .5) * 2 - .016 * np.clip((np.abs(v_ - np.floor(v_) - .5) * 2 - .88) / .12, 0, 1)
        g = rbox(c, (L, sl + .03, .055), .01, rot); f0 = disp(g, shing)
        def hol(p, s=s, f=f0[0]):
            d = f(p)
            for hx, side, t, r_ in hs_:
                if side == s: q = np.linalg.norm((p - V(hx, yc + s * W_ * (1 - t), z + hgt * t)) * V(1, .8, .8), axis=-1) + .16 * (fbm(p, 3.5, 3) - .5) * 2; d = np.maximum(d, r_ - q)
            return d
        A(S, (hol, f0[1], f0[2]), m)
        for i in range(int(L / .3)): x = xc - L + .12 + i * .6; beam(S, (x, yc + s * (W_ + .06), z - .1), (x, yc, z + hgt - .08), .045)
        beam(S, (x0 - over - .02, yc + s * (W_ + .02), z - .02), (x0 - over - .02, yc - s * .12, z + hgt + .16), .06); beam(S, (x1 + over + .02, yc + s * (W_ + .02), z - .02), (x1 + over + .02, yc - s * .12, z + hgt + .16), .06)
    A(S, path([(xc - L, yc, z + hgt + .05), (xc, yc, z + hgt - .02), (xc + L, yc, z + hgt + .07)], [.09, .08, .09]), m, .02)
def gable(S, x, y0, y1, z, hgt, t, m='plaster', d=None):
    yc = (y0 + y1) / 2; w = (y1 - y0) / 2
    def f(p): return np.maximum(np.maximum(np.abs(p[..., 0] - x) - t, z - .05 - p[..., 2]), (np.abs(p[..., 1] - yc) / w + (p[..., 2] - z) / hgt - 1) * min(w, hgt) * .7)
    A(S, (f, V(x - t, y0, z - .06), V(x + t, y1, z + hgt)), m, .0, d)
def crook(ax=.05, ay=.03, tw=.0, s=0): return lambda p: np.stack([p[..., 0] - ax * p[..., 2] - .05 * np.sin(p[..., 2] * 1.1 + s), p[..., 1] - ay * p[..., 2] - .04 * np.sin(p[..., 2] * 1.4 + s + 1), p[..., 2] + .05 * np.sin(p[..., 0] * 1.2 + s) * np.clip(p[..., 2], 0, 3) / 3], -1)
def lantern_w(S, p): p = V(*p); A(S, rcone(p + V(0, 0, .13), p + V(0, 0, .2), .09, .02), 'iron'); A(S, rcone(p + V(0, 0, -.12), p + V(0, 0, -.1), .075, .075), 'iron'); A(S, ell(p, (.05, .05, .09)), 'win'); [A(S, rcone(p + V(x, y, -.12), p + V(x, y, .13), .01, .01), 'iron') for x in (-.065, .065) for y in (-.065, .065)]
def deadvine(S, pts, r=.04): A(S, path(pts, list(np.linspace(r, .008, len(pts)))), 'bark', .02, rough(.012, 12))

def house(S, v):
    R = S.R; S.warp = crook([.05, -.04, .03, -.055][v], [.02, .03, -.03, .01][v], s=v); x0, x1, y0, y1 = [(-2.6, 2.6, -1.9, 1.9), (-2.7, 2.3, -1.8, 1.9), (-2.4, 2.7, -1.9, 1.8), (-2.7, 2.7, -1.6, 1.9)][v]; xc, yc = (x0 + x1) / 2, (y0 + y1) / 2; hx, hy = (x1 - x0) / 2, (y1 - y0) / 2; z1, z2 = 1.55, 3.0
    bx(S, (xc, yc, z1 / 2 - .1), (hx, hy, z1 / 2 + .1), 'brick', brickd(.03, j=.05), rd=.03); br = lambda p: rough(.03, 3)(p); g = rbox((xc, yc, (z1 + z2) / 2 + .05), (hx + .14, hy + .14, (z2 - z1) / 2 + .1), .02); A(S, g, 'plaster', 0, lambda p: .03 * (fbm(p, 2.4, 4) - .5) * 2 - .05 * np.clip((fbm(p + v * 5, 1.5, 3) - .6) * 9, 0, 1))
    X, Y = hx + .17, hy + .17
    for s in (-1, 1):
        for i in range(6): x = xc - X + i * 2 * X / 5; beam(S, (x, yc + s * Y, z1 - .05), (x, yc + s * Y, z2 + .1), .075)
        for i in range(4): y = yc - Y + i * 2 * Y / 3; beam(S, (xc + s * X, y, z1 - .05), (xc + s * X, y, z2 + .1), .075)
        for z in (z1, z2): beam(S, (xc - X - .15, yc + s * Y, z), (xc + X + .15, yc + s * Y, z), .095); beam(S, (xc + s * X, yc - Y - .1, z), (xc + s * X, yc + Y + .1, z), .095)
        for i in (0, 4): x = xc - X + i * 2 * X / 5; beam(S, (x, yc + s * Y, z1 if i else z2), (x + 2 * X / 5, yc + s * Y, z2 if i else z1), .055)
        beam(S, (xc + s * X, yc - Y, z1), (xc + s * X, yc - Y / 3, z2), .055); gable(S, xc + s * (hx - .02), yc - hy - .1, yc + hy + .1, z2 + .05, 2.25, .09, 'plank', plankd(.2, .02, 1)); beam(S, (xc + s * (hx + .1), yc, z2), (xc + s * (hx + .1), yc, z2 + 2.3), .07); beam(S, (xc + s * (hx + .1), yc - hy * .55, z2 + .85), (xc + s * (hx + .1), yc + hy * .55, z2 + .85), .06)
    roof(S, xc - hx, xc + hx, yc - hy, yc + hy, z2 + .1, 2.45, .42, 3, v)
    lit = [(1, 0, 1), (0, 1, 1), (1, 1, 0), (0, 0, 1)][v]
    window(S, xc - hx * .55, yc - hy - .15, 2.3, 0, lit=lit[0]); window(S, xc + hx * .5, yc - hy - .15, 2.3, 0, lit=lit[1]); window(S, xc + hx + .15, yc + .1, 2.3, 1, lit=lit[2]); window(S, xc - hx - .15, yc, 2.3, 1, lit=1); window(S, xc + hx * .3, yc + hy + .15, 2.3, 0, lit=0); window(S, xc + hx + .08, yc, 3.75, 1, .16, .22, lit=1, bars=False)
    door(S, xc + [.3, -.9, .6, -.4][v], yc - hy, .0); window(S, xc + [-1.5, 1.2, -1.2, 1.4][v], yc - hy, .85, 0, .3, .28, lit=lit[1])
    cx, cy = xc + [-1.5, 1.4, 1.5, -1.4][v], yc + .55; bx(S, (cx, cy, 4.75), (.3, .27, 1.15), 'brick', brickd(.03, (.3, .3, .16)), rot=(.03, -.05, 0)); bx(S, (cx, cy, 5.95), (.36, .33, .07), 'stone', rough(.02)); lx = xc + [1.05, -.1, 1.4, .4][v]; beam(S, (lx, yc - hy - .1, 1.95), (lx, yc - hy - .75, 2.05), .04, 'iron'); lantern_w(S, (lx, yc - hy - .7, 1.75))
    for i in range(3): a = R.random() * 6; deadvine(S, [(xc - hx - .1 + i * .3, yc - hy - .1, 0), (xc - hx + .1 + i * .4, yc - hy - .16, 1.0), (xc - hx + .5 + i * .3, yc - hy - .28, 1.9), (xc - hx + .3 + i * .7, yc - hy - .25, 2.8)])
    for i in range(9): a = i * 2.4; bx(S, (xc + cos(a) * (hx + .35), yc + sin(a) * (hy + .3), .05), (.16 + .1 * R.random(), .13, .1 + .08 * R.random()), 'stone', rough(.03, 6), rot=(R.random(), R.random(), a), rd=.04)
    if v in (1, 3): p = V(xc + hx + .1, yc - hy - .1, 3.0); beam(S, p, p + V(.05, -1.0, .1), .06); chains(S, [p + V(.04, -.8, .05), p + V(.04, -.8, -.45)], 'iron', 'root', .05, .014); q = p + V(.04, -.8, -.95); [A(S, torus(q + V(0, 0, z), .27, .02), 'iron') for z in (-.42, 0, .42)]; [A(S, rcone(q + V(cos(a) * .27, sin(a) * .27, -.42), q + V(cos(a) * .27, sin(a) * .27, .42), .016, .016), 'iron') for a in np.linspace(0, T2, 9)[:-1]]; A(S, rcone(q + V(0, 0, .42), q + V(0, 0, .52), .27, .05), 'iron'); skull_ornament(S, q + V(0, -.02, .12), 2.2, 'root'); A(S, path([q + V(0, .02, .02), q + V(.03, .04, -.18), q + V(.1, -.1, -.34)], [.05, .08, .04]), 'bone', .03)
for v in range(4): model('house%d' % v, 10000, 1024, .032, .42, .9, 2.2, seed=v)(lambda S, v=v: house(S, v))
@model('church', 15000, 1024, .042, .45, 1.1, 2.6, cell=(.62, .62, .3))
def church(S):
    S.warp = crook(.015, .012, s=2); d = brickd(.035, (.62, .62, .3), .06); A(S, half(rbox((.6, 0, 1.9), (3.9, 2.0, 2.0), .03), ragtop(3.9, .12)), 'brick', 0, d); roof(S, -3.2, 4.4, -2.0, 2.0, 3.75, 2.2, .3, 4, 5)
    for x in (-3.25, 4.45): gable(S, x, -2.05, 2.05, 3.7, 2.25, .16, 'brick', d)
    bx(S, (-4.1, 0, 2.7), (1.05, 1.15, 2.75), 'brick', d); [bx(S, (-4.1 + sx * 1.05, sy * 1.15, 2.4), (.18, .18, 2.5), 'stone', rough(.03)) for sx in (-1, 1) for sy in (-1, 1)]; bx(S, (-4.1, 0, 5.5), (1.2, 1.3, .1), 'stone', rough(.03)); [bx(S, (-4.1 + sx * .9, sy * 1.0, 5.95), (.16, .16, .42), 'brick', d) for sx in (-1, 1) for sy in (-1, 1)]; A(S, rcone((-4.1, 0, 5.75), (-4.1, 0, 6.05), .32, .4), 'gold', .03); A(S, rcone((-4.1, 0, 6.35), (-4.05, .05, 7.6), 1.45, .03), 'tile', .0, lambda p: .03 * (np.sin(p[..., 2] * 26) > 0) + .02 * (fbm(p, 6, 3) - .5)); beam(S, (-4.05, 0, 7.4), (-3.95, 0, 8.3), .045, 'iron'); beam(S, (-4.0, -.32, 7.95), (-4.0, .32, 8.05), .045, 'iron')
    for sy in (-1, 1):
        for x in (-2.1, -.5, 1.1, 2.7): bx(S, (x, sy * 2.0, 2.1), (.34, .2, .85), 'dark', sub=True, k=.01); A(S, rcone((x, sy * 1.8, 2.95), (x, sy * 2.25, 2.95), .34, .34), 'dark', sub=True); bx(S, (x, sy * 1.86, 2.25), (.34, .03, 1.0), 'win' if (x > 0) == (sy < 0) else 'dark', rd=.01); beam(S, (x, sy * 1.95, 1.25), (x, sy * 1.95, 3.25), .03, 'iron'); beam(S, (x - .34, sy * 1.95, 2.3), (x + .34, sy * 1.95, 2.3), .03, 'iron')
        for x in (-2.9, -1.3, .3, 1.9, 3.5, 4.4): bx(S, (x, sy * 2.2, 1.45), (.17, .28, 1.5), 'brick', d); bx(S, (x, sy * 2.15, 3.05), (.17, .16, .3), 'stone', rough(.02), rot=(sy * .4, 0, 0)); A(S, rcone((x, sy * 2.12, 3.3), (x, sy * 2.12, 3.95), .13, .01), 'stone')
    bx(S, (-4.1, -1.15, 1.2), (.5, .25, 1.2), 'dark', sub=True); bx(S, (-4.1, -1.0, 1.15), (.5, .04, 1.2), 'plank', plankd(.2)); A(S, torus((-4.1, -1.17, 2.3), .56, .11, (pi / 2, 0, 0)), 'stone', .02); bx(S, (-4.1, -1.55, .05), (.9, .4, .1), 'stone', rough(.02)); bx(S, (-4.1, -1.15, 4.5), (.45, .2, .6), 'dark', sub=True); A(S, torus((-5.15, 0, 3.4), .55, .08, (0, pi / 2, 0)), 'stone'); A(S, ell((-5.12, 0, 3.4), (.06, .52, .52)), 'win'); [beam(S, (-5.2, cos(a) * .52, 3.4 + sin(a) * .52), (-5.2, -cos(a) * .52, 3.4 - sin(a) * .52), .025, 'iron') for a in (0, .78, 1.57, 2.36)]
    for i in range(14): a = i * 2.4; bx(S, (cos(a) * 4.7 + .3, sin(a) * 2.65, .06), (.24, .2, .14), 'brick', rough(.03, 6), rot=(i, i * .7, a), rd=.04)
@model('tower', 9000, 1024, .04, .5, 1.0, 2.4, cell=(.55, .55, .28))
def tower(S):
    d = lambda p: brickd(.0, (.55, .55, .28), .06)(p) - .035 * np.maximum(np.clip((np.abs((p[..., 2] / .28) % 1 - .5) * 2 - .88) / .12, 0, 1), np.clip((np.abs((np.arctan2(p[..., 1], p[..., 0]) * 3.6 + .5 * (np.floor(p[..., 2] / .28) % 2)) % 1 - .5) * 2 - .92) / .08, 0, 1)); S.warp = crook(.03, -.02, s=1)
    A(S, half(rcone((0, 0, 0), (0, 0, 7.0), 1.95, 1.6), lambda p: (p[..., 2] - 6.6 + 1.3 * np.clip(p[..., 0] * .5 + p[..., 1] * -.5, -.3, 2) + .5 * (fbm(p, 1.6, 3) - .5)) * .7), 'brick', 0, d); A(S, rcone((0, 0, 3.4), (0, 0, 8.0), 1.35, 1.3), 'dark', sub=True); bx(S, (0, 0, 3.5), (1.4, 1.4, .06), 'plank', plankd(.22)); A(S, torus((0, 0, .25), 2.0, .17), 'stone', .03, rough(.03)); A(S, torus((0, 0, 4.7), 1.78, .11), 'stone', .02, rough(.03))
    for i in range(9): a = i / 9 * T2 + .6; (cos(a) - sin(a) < .45) and bx(S, (cos(a) * 1.75, sin(a) * 1.75, 6.75), (.24, .24, .38), 'brick', d, rot=(0, 0, a))
    bx(S, (0, -1.95, 1.0), (.42, .5, 1.0), 'dark', sub=True); bx(S, (.02, -1.62, .95), (.42, .05, 1.0), 'plank', plankd(.18)); A(S, torus((0, -1.9, 1.7), .5, .12, (pi / 2, 0, 0)), 'stone', .03); [(bx(S, (cos(a) * 1.8, sin(a) * 1.8, z), (.3, .1, .36), 'dark', sub=True, rot=(0, 0, a)), bx(S, (cos(a) * 1.5, sin(a) * 1.5, z), (.03, .12, .34), 'win', rot=(0, 0, a))) for a, z in ((-1.2, 3.0), (-.2, 4.0), (-2.3, 4.1), (1.6, 3.2))]
    beam(S, (-.4, .3, 3.5), (.9, -.7, 6.4), .09); beam(S, (.5, .6, 3.5), (.3, -.3, 6.9), .08); [bx(S, (1.5 + .5 * cos(i), -1.5 + .5 * sin(i * 2.1), .1), (.3, .24, .18), 'brick', rough(.04, 5), rot=(i, i * .6, i), rd=.05) for i in range(9)]; deadvine(S, [(-1.6, -1.2, 0), (-1.5, -1.25, 1.6), (-1.2, -1.4, 3.0), (-1.4, -1.0, 4.6)], .08); deadvine(S, [(-1.2, -1.6, 0), (-1.0, -1.65, 1.2), (-.5, -1.72, 2.4), (-.6, -1.6, 3.6)], .07)
def slab_grave(S, kind):
    A(S, ell((0, -.35, -.04), (.42, .78, .16)), 'soil', .05, rough(.04, 6)); d = lambda p: rough(.014, 8)(p) - .02 * np.clip((fbm(p, 3, 3) - .62) * 12, 0, 1)
    if kind == 0: bx(S, (0, .5, .5), (.34, .09, .55), 'stone', d, rot=(-.06, .05, 0), rd=.03); A(S, rcone((.03, .42, 1.05), (.03, .6, 1.05), .33, .33), 'stone', .03, d); skull_ornament(S, (.03, .37, .98), 2.3, 'root'); [bx(S, (0, .4, .62 - i * .11), (.2 - .03 * i, .03, .014), 'dark', sub=True, rd=.004) for i in range(4)]
    elif kind == 1: S.warp = crook(.16, -.05); bx(S, (0, .5, .62), (.1, .09, .7), 'stone', d); bx(S, (0, .5, .88), (.36, .09, .1), 'stone', d); A(S, torus((0, .5, .88), .22, .045, (pi / 2, 0, 0)), 'stone', .02, d); bx(S, (0, .5, .08), (.3, .22, .12), 'stone', d); chains(S, [(-.3, .4, .95), (0, .34, .6), (.3, .4, .9)], 'rust', 'root', .035, .011)
    elif kind == 2: A(S, half(rbox((.06, .5, .42), (.38, .1, .5), .03, (.1, -.18, 0)), lambda p: (p[..., 2] + p[..., 0] * .7 - .78 + .2 * (fbm(p, 4, 3) - .5)) * .7), 'stone', 0, d); bx(S, (.45, -.1, .06), (.22, .16, .08), 'stone', d, rot=(.2, .1, .7)); [A(S, path([(x, -.55, -.02), (x + .02, -.62, .22), (x + .05, -.7, .3)], [.035, .03, .02]), 'rot', .01) for x in (-.05,)]; [A(S, path([(0 + .02 * (i - 2), -.7, .3), (.02 + .035 * (i - 2), -.74, .4), (.03 + .04 * (i - 2), -.82, .42)], [.014, .012, .005]), 'rot', .01) for i in range(5)]
    else: A(S, rcone((0, .5, 0), (0, .5, 1.3), .2, .12), 'stone', 0, d); bx(S, (0, .5, .1), (.32, .3, .16), 'stone', d); A(S, rcone((0, .5, 1.3), (0, .5, 1.7), .15, .01), 'stone', .02, d); skull_ornament(S, (0, .33, .95), 2.6, 'root')
for i in range(4): model('grave%d' % i, 1800, 512, .014, .5, .35, 1.3, seed=i)(lambda S, i=i: slab_grave(S, i))
@model('tomb', 5000, 512, .02, .45, .5, 1.6)
def tomb(S):
    d = rough(.014, 8); bx(S, (0, 0, .1), (1.0, .62, .12), 'stone', d); bx(S, (0, 0, .48), (.82, .46, .32), 'stone', d); [bx(S, (sx * .82, sy * .46, .48), (.09, .09, .36), 'stone', d) for sx in (-1, 1) for sy in (-1, 1)]; bx(S, (.06, .05, .9), (.94, .55, .08), 'stone', d, rot=(.03, -.02, .06)); [skull_ornament(S, (x, -.47, .5), 2.4, 'root') for x in (-.45, 0, .45)]; A(S, path([(-.5, .05, 1.02), (0, .06, 1.08), (.45, .05, 1.03), (.7, .05, 1.0)], [.12, .15, .09, .06]), 'stone', .05, wrinkle(.02, 9)); A(S, ell((-.66, .05, 1.06), (.11, .1, .11)), 'stone', .04); [A(S, path([(.8, -.35 + i * .05, .8), (.93, -.4 + i * .06, .82), (.98, -.42 + i * .065, .72)], [.03, .024, .008]), 'bone', .01) for i in range(4)]
@model('statue0', 7000, 1024, .02, .35, .5, 1.6, blood=.35)
def statue0(S):   # 骸骨の死神像
    d = rough(.012, 9); bx(S, (0, 0, .12), (.75, .75, .14), 'stone', d); bx(S, (0, 0, .5), (.58, .58, .3), 'brick', brickd(.02, (.4, .4, .2))); bx(S, (0, 0, .85), (.66, .66, .08), 'stone', d); [skull_ornament(S, (cos(a) * .58, sin(a) * .58, .52), 2.6, 'root') for a in (-pi / 2, 0)]; o = V(0, .05, .9); f = lambda x, y, z: o + V(x, y, z)
    A(S, skirt(2.95, .9, .3, .58, 9, .05, .1, 1, dy=.05), 'stone', .05, d); A(S, ell(f(0, 0, 2.05), (.36, .27, .42)), 'stone', .12, d); A(S, ell(f(0, -.02, 2.72), (.21, .25, .27)), 'stone', .1, d); A(S, path([f(0, .08, 2.9), f(0, .2, 3.02), f(0, .32, 2.95)], [.13, .08, .02]), 'stone', .08); A(S, ell(f(0, -.22, 2.68), (.13, .2, .19)), 'dark', .02, sub=True); skull_ornament(S, f(0, -.1, 2.7), 2.3, 'root'); [A(S, ell(f(s * .046, -.205, 2.72), .024), 'eyered') for s in (1, -1)]
    A(S, path([f(-.3, 0, 2.25), f(-.52, -.15, 1.85), f(-.45, -.42, 1.95)], [.15, .13, .14]), 'stone', .08, d); A(S, path([f(.3, 0, 2.25), f(.5, -.12, 1.8), f(.3, -.42, 1.6)], [.15, .13, .14]), 'stone', .08, d); A(S, rcone(f(-.5, -.5, -.02), f(-.42, -.48, 3.2), .035, .03), 'iron', .0); S.mesh(m_blade([(.02, 3.0), (.3, 3.3), (.75, 3.3), (1.15, 2.95), (1.3, 2.5), (1.02, 2.8), (.7, 3.02), (.3, 3.06), (.02, 2.86)], .018, .6, TR(tuple(f(-.45, -.48, 0)))), 'steel', 'root'); [A(S, path([f(-.45 + .02 * i, -.5, 1.98 - .05 * i), f(-.5, -.56, 1.98 - .05 * i)], [.025, .02]), 'bone', .01) for i in range(4)]
    chains(S, [f(-.35, -.3, 1.6), f(0, -.5, 1.3), f(.4, -.3, 1.6)], 'rust', 'root', .055, .017)
sc.MATS["eyered"] = MATS["eyered"] = ((1, .06, .02), (1, .03, .01), .4, 0, 1, (0, 0, 0, 0))
@model('statue1', 7000, 1024, .02, .5, .5, 1.6)
def statue1(S):   # 嘆きの天使像（折れた翼・黒い涙）
    d = rough(.012, 9); bx(S, (0, 0, .1), (.72, .66, .12), 'stone', d); bx(S, (0, 0, .32), (.55, .5, .16), 'stone', d); o = V(0, .05, .4); f = lambda x, y, z: o + V(x, y, z); A(S, skirt(1.75, .42, .2, .46, 10, .04, .05, 2, dy=.05), 'stone', .05, d); A(S, ell(f(0, 0, 1.5), (.2, .15, .28)), 'stone', .08, d); A(S, ell(f(0, -.08, 2.0), (.125, .15, .16)), 'stone', .05, d); A(S, ell(f(0, .0, 2.03), (.15, .15, .17)), 'stone', .03, fur(.03, 14, (0, .4, -1)))
    for s in (1, -1): A(S, path([f(s * .2, 0, 1.68), f(s * .28, -.14, 1.42), f(s * .09, -.26, 1.88)], [.08, .068, .05]), 'stone', .04, d); [A(S, rcone(f(s * (.09 - .02 * i), -.24, 1.88), f(s * (.07 - .02 * i), -.23, 2.04), .02, .012), 'stone', .01) for i in range(4)]
    for s, L in ((1, 1.0), (-1, .55)):
        A(S, path([f(s * .1, .14, 1.62), f(s * .55, .26, 2.15), f(s * (1.0 * L + .1), .3, 2.3)], [.09, .09, .05]), 'stone', .04, d)
        for i in range(int(11 * L)): t = i / 10; a = f(s * (.12 + 1.05 * t), .2 + .1 * t, 1.75 + .5 * min(1, t * 1.7)); A(S, path([a, a + V(s * (.12 + .28 * t), .06, -.35), a + V(s * (.16 + .5 * t), .08, -.95 + .25 * t)], [.055, .058, .012]), 'stone', .025, d)
    [A(S, rcone(f(s * .05, -.235, 1.93), f(s * .06, -.22, 1.55), .012, .018), 'dark', .005) for s in (1, -1)]
@model('stash', 5000, 512, .018, .1, .5, 1.5, blood=.1)
def stash(S):
    d = plankd(.2, .02, 2); bx(S, (0, 0, .5), (1.0, .62, .46), 'plank', d); A(S, half(rcone((-1.0, 0, .92), (1.0, 0, .92), .62, .62), lambda p: .94 - p[..., 2]), 'plank', .0, plankd(.2, .02, 1)); [(bx(S, (x, 0, .5), (.07, .66, .5), 'iron', rough(.006, 14)), A(S, half(torus((x, 0, .92), .63, .05, (0, pi / 2, 0)), lambda p: .92 - p[..., 2]), 'iron')) for x in (-.88, -.3, .3, .88)]; bx(S, (0, 0, .96), (1.04, .66, .045), 'iron', rough(.006, 14)); bx(S, (0, 0, .06), (1.05, .67, .06), 'iron'); skull_ornament(S, (0, -.68, .92), 3.4, 'root'); [A(S, torus((s * 1.08, 0, .6), .14, .028, (0, pi / 2, 0)), 'iron') for s in (1, -1)]; chains(S, [(-1.0, -.6, 1.2), (-.3, -.7, .5), (.4, -.7, .75), (1.02, -.5, .3)], 'rust', 'root', .06, .018)
def chest(S, op):
    bx(S, (0, 0, .24), (.42, .27, .22), 'plank', plankd(.12, .012, 2)); [bx(S, (x, 0, .24), (.035, .29, .235), 'iron') for x in (-.34, 0, .34)]; bx(S, (0, 0, .45), (.44, .29, .025), 'gold')
    if op: bx(S, (0, 0, .46), (.37, .22, .1), 'dark', sub=True); lid = [(0, .28, .5)]; A(S, half(rcone((-.42, .33, .72), (.42, .33, .72), .27, .27), lambda p: (p[..., 1] - .38) * -1 + (p[..., 2] - .72) * .25), 'plank', 0, plankd(.12, .012, 2)); [A(S, torus((x, .36, .72), .275, .025, (0, pi / 2, 0)), 'iron') for x in (-.34, .34)]; A(S, ell((0, 0, .40), (.34, .19, .08)), 'gold', .02, lumpy(.03, 22)); [A(S, ell((.2 * cos(i * 2.4), .1 * sin(i * 2.4), .46), .035), 'orb' if i % 2 else 'eyered') for i in range(5)]
    else: A(S, half(rcone((-.42, 0, .47), (.42, 0, .47), .27, .27), lambda p: .47 - p[..., 2]), 'plank', 0, plankd(.12, .012, 1)); [A(S, half(torus((x, 0, .47), .275, .026, (0, pi / 2, 0)), lambda p: .47 - p[..., 2]), 'iron') for x in (-.34, 0, .34)]; skull_ornament(S, (0, -.3, .47), 1.7, 'root')
model('chest0', 2600, 512, .011, 0, .3, 1.2)(lambda S: chest(S, 0)); model('chest1', 3000, 512, .011, 0, .3, 1.2, mats={'orb': glowc('#60c8ff') + (.3, 0, 1, (0, 0, 0, 0))})(lambda S: chest(S, 1))
@model('bonfire', 4500, 512, .016, .05, .4, 1.4)
def bonfire(S):
    for i in range(12): a = i / 12 * T2; bx(S, (cos(a) * .72, sin(a) * .72, .1), (.15, .12, .13), 'stone', rough(.03, 8), rot=(.2 * sin(i), .2, a), rd=.05)
    A(S, ell((0, 0, 0), (.62, .62, .09)), 'magma', .03, rough(.04, 8))
    for i in range(7): a = i / 7 * T2; A(S, rcone((cos(a) * .55, sin(a) * .55, .05), (-cos(a) * .06, -sin(a) * .06, .62), .075, .05), 'magma' if i % 2 else 'bark', .01, rough(.014, 12))
    [skull_ornament(S, (cos(a) * .85, sin(a) * .85, .1), 1.9, 'root') for a in (-1.2, .5, 2.6)]; [A(S, rcone((.55 * s, -.3, 0), (.42 * s, -.1, 1.0), .03, .025), 'iron') for s in (1, -1)]
@model('waypoint', 7000, 1024, .022, .25, .5, 1.6, cell=(.6, .6, .3), mats={'orb': glowc('#38b8d8') + (.4, 0, .85, (0, 0, 0, 0))})
def waypoint(S):
    d = rough(.014, 7); A(S, rcone((0, 0, -.05), (0, 0, .16), 1.5, 1.42), 'stone', 0, lambda p: d(p) - .03 * np.clip((np.abs((np.arctan2(p[..., 1], p[..., 0]) / T2 * 14) % 1 - .5) * 2 - .92) / .08, 0, 1)); A(S, rcone((0, 0, .1), (0, 0, .27), 1.2, 1.14), 'stone', 0, d); A(S, torus((0, 0, .27), .9, .022), 'orb'); A(S, torus((0, 0, .27), .42, .02), 'orb'); [A(S, rcone((cos(a) * .9, sin(a) * .9, .27), (cos(a + 4 * pi / 5) * .9, sin(a + 4 * pi / 5) * .9, .27), .016, .016), 'orb') for a in np.linspace(0, T2, 6)[:-1] + pi / 2]
    for i in range(4): a = i / 4 * T2 + pi / 4; p = V(cos(a) * 1.2, sin(a) * 1.2, 0); A(S, path([p, p + V(0, 0, 1.0), p * .82 + V(0, 0, 1.75), p * .55 + V(0, 0, 2.05)], [.17, .14, .10, .02]), 'stone', .03, d); skull_ornament(S, p * 1.02 + V(-cos(a) * .0, -.14, 1.0), 2.1, 'root'); A(S, ell(p * .8 + V(0, 0, 1.5) - V(cos(a), sin(a), 0) * .12, .055), 'orb')
def stall(S, v):
    d = plankd(.18, .016, 0); bx(S, (0, -.3, .85), (1.7, .42, .05), 'plank', plankd(.2, .016, 1)); bx(S, (0, -.66, .42), (1.65, .04, .42), 'plank', d); [beam(S, (x, y, 0), (x + .03, y, 2.4 + .3 * (y > 0)), .06) for x in (-1.75, 1.75) for y in (-.65, .65)]; col = 'cloth2'; g = lambda p: .06 * np.sin(p[..., 0] * 7) * .5 + .02 * (fbm(p, 6, 3) - .5); f0 = rbox((0, 0, 2.5), (1.95, .85, .03), .01, (.2, 0, 0)); A(S, half((f0[0], f0[1], f0[2]), lambda p: .22 - np.linalg.norm((p - V(.9 - 1.8 * v, -.4, 2.45)) * V(1, 1, .5), axis=-1) - .1 * (fbm(p, 5, 3) - .5)), col, 0, g); [A(S, path([(-1.8 + i * .4, -.84, 2.34), (-1.8 + i * .4, -.88, 2.1), (-1.78 + i * .4, -.88, 2.0 - .12 * (i % 3))], [.09, .07, .01]), col, .03) for i in range(10)]
    if v == 0: [(chains(S, [(x, -.5, 2.3), (x, -.5, 1.95)], 'iron', 'root', .035, .01), A(S, path([(x, -.5, 1.95), (x + .03, -.5, 1.7), (x, -.5, 1.4)], [.05, .11, .04]), 'flesh', .02, lumpy(.03, 12))) for x in (-1.2, -.5, .3, 1.1)]; [A(S, ell((x, -.35, .98), (.16, .11, .09)), 'flesh', .02, lumpy(.03, 14)) for x in (-1.2, -.6, 1.2)]; S.mesh(m_blade([(-.1, 0), (-.12, .3), (.1, .32), (.1, 0)], .01, .7, TR((.4, -.4, .95), (1.3, .2, .5))), 'steel', 'root'); [skull_ornament(S, (x, -.3, .98), 1.8, 'root') for x in (.0, .75)]
    else: [A(S, rcone((x, -.35, .9), (x, -.35, 1.05 + .1 * (i % 3)), .06, .05), 'orb' if i % 2 else 'eyered', .01) for i, x in enumerate(np.linspace(-1.4, 1.4, 9))]; [A(S, rcone((x, -.35, 1.05 + .1 * (i % 3)), (x, -.35, 1.14 + .1 * (i % 3)), .022, .025), 'bone') for i, x in enumerate(np.linspace(-1.4, 1.4, 9))]; skull_ornament(S, (0, -.6, 1.05), 2.2, 'root')
    A(S, rcone((1.35, .35, 0), (1.35, .35, .7), .28, .28), 'plank', .02, lambda p: .04 * np.sin(np.clip(p[..., 2] / .7, 0, 1) * pi)); bx(S, (-1.2, .3, .25), (.3, .28, .25), 'plank', d, rot=(0, 0, .3)); lantern_w(S, (-1.6, -.85, 2.0))
model('stall0', 6000, 1024, .02, 0, .5, 1.5, blood=.4)(lambda S: stall(S, 0)); model('stall1', 6000, 1024, .02, 0, .5, 1.5, mats={'orb': glowc('#50ff70') + (.3, 0, .8, (0, 0, 0, 0))}, seed=1)(lambda S: stall(S, 1))
@model('banner', 2400, 512, .015, 0, .3, 1.3, blood=.5)
def banner(S):
    A(S, rcone((0, 0, 0), (0.02, 0, 3.45), .05, .035), 'wood', 0, rough(.01, 10)); A(S, rcone((0, 0, 3.4), (0, 0, 3.75), .05, .002), 'iron'); beam(S, (-.08, 0, 3.2), (.92, 0, 3.24), .028, 'wood'); skull_ornament(S, (0, -.06, 3.3), 2.0, 'root')
    def f(p): x, z = p[..., 0], p[..., 2]; y = .05 * np.sin(z * 5 + x * 4) * (3.3 - z) / 1.6; hem = 1.45 + .35 * vnoise(np.stack([x * 11, x * 0, x * 0], -1), 1) + .3 * np.abs(x - .45); return np.maximum(np.maximum((np.abs(p[..., 1] - y) - .014) * .7, np.abs(x - .45) - .38), np.maximum(z - 3.2, hem - z))
    A(S, (f, V(.05, -.15, 1.3), V(.85, .15, 3.22)), 'cloth2'); skull_ornament(S, (.45, -.03, 2.6), 2.4, 'root')
@model('lamp', 2000, 512, .013, .1, .3, 1.2)
def lamp(S): bx(S, (0, 0, .08), (.17, .17, .1), 'stone', rough(.02)); A(S, path([(0, 0, 0), (.02, 0, 1.2), (-.02, 0, 2.25), (.1, 0, 2.5), (.32, 0, 2.52), (.46, 0, 2.38)], [.055, .045, .04, .035, .028, .012]), 'iron', .01, rough(.008, 12)); [A(S, rcone((0, 0, z), (.12 * cos(i * 2), .12 * sin(i * 2), z + .1), .015, .001), 'iron', .01) for i, z in enumerate(np.linspace(.6, 2.1, 7))]; chains(S, [(.44, 0, 2.4), (.44, 0, 2.2)], 'iron', 'root', .025, .007); lantern_w(S, (.44, 0, 1.98)); skull_ornament(S, (0, -.05, 1.75), 1.5, 'root')
def wheel(S, c, r, m='wood', sp=8, t=.05): c = V(*c); A(S, torus(c, r, t, (pi / 2, 0, 0), (1, 1, 1)), m, .0, rough(.008, 12)); A(S, rcone(c - V(0, t * 1.5, 0), c + V(0, t * 1.5, 0), t * 1.7, t * 1.7), 'iron'); [A(S, rcone(c, c + V(cos(a) * r, 0, sin(a) * r), t * .5, t * .5), m, .01) for a in np.linspace(0, T2, sp + 1)[:-1]]
@model('cart', 6000, 1024, .018, .1, .5, 1.4, blood=.5)
def cart(S):
    [wheel(S, (-.2, y, .55), .52) for y in (-.72, .72)]; bx(S, (0, 0, .72), (1.15, .58, .05), 'plank', plankd(.2, .016, 1)); [bx(S, (0, y, .95), (1.15, .035, .22), 'plank', plankd(.15, .014, 2), rot=(.12 * np.sign(y), 0, 0)) for y in (-.62, .62)]; [beam(S, (1.1, y, .7), (2.9, y * .8, .35), .045) for y in (-.45, .45)]; beam(S, (2.7, -.42, .4), (2.7, .42, .4), .04)
    for i in range(6): a = i * 2.1; p = V(-.75 + i * .3, -.2 + .4 * (i % 2), .92 + .1 * (i % 3)); A(S, path([p, p + V(.3, .1, .08), p + V(.55, -.05, .02)], [.12, .13, .07]), 'cloth' if i % 2 else 'pale', .04, wrinkle(.012, 12)); A(S, ell(p + V(-.12, 0, .02), .09), 'pale', .03)
    [A(S, path([(-.6 + i * .5, -.55, .95), (-.55 + i * .5, -.8, .85), (-.5 + i * .5, -.84, .55)], [.045, .036, .03]), 'pale', .01) for i in range(4)]; [skull_ornament(S, (.8, -.1, 1.02), 2.0, 'root')]; lantern_w(S, (1.2, -.5, .95))
@model('hearse', 9000, 1024, .024, .05, .6, 1.6)
def hearse(S):   # 霊柩馬車（骨の馬つき）
    [wheel(S, (x, y, r), r - .06, 'paint', 10, .055) for x, r in ((-.75, .72), (.95, .58)) for y in (-.85, .85)]; bx(S, (0, 0, .95), (1.4, .66, .1), 'paint', rough(.008)); bx(S, (-.1, 0, 1.65), (1.15, .6, .62), 'paint', rough(.008)); [bx(S, (x, s * .6, 1.7), (.32, .1, .4), 'dark', sub=True) for x in (-.75, .1) for s in (1, -1)]; [bx(S, (x, s * .5, 1.7), (.32, .02, .4), 'win') for x in (-.75, .1) for s in (1, -1)]; bx(S, (-.1, 0, 2.32), (1.3, .72, .06), 'paint', rough(.01)); A(S, ell((-.1, 0, 2.35), (1.1, .55, .22)), 'paint', .03); [A(S, path([(x, y, 2.3), (x, y, 2.6), (x + .03, y, 2.8)], [.05, .07, .01]), 'gold', .02) for x in (-1.25, 1.05) for y in (-.62, .62)]; [skull_ornament(S, (x, -.68, 2.2), 1.8, 'root') for x in (-.75, -.1, .55)]; bx(S, (1.35, 0, 1.4), (.22, .55, .05), 'leather'); bx(S, (1.15, 0, 1.7), (.05, .55, .3), 'leather'); [lantern_w(S, (1.35, y, 1.95)) for y in (-.72, .72)]; beam(S, (1.4, 0, .8), (4.3, 0, .95), .045, 'paint')
    for y in (-.45, .45):   # 骨の馬
        o = V(3.2, y, 0); f = lambda x, yy, z: o + V(x, yy, z); A(S, path([f(-.6, 0, 1.45), f(0, 0, 1.38), f(.45, 0, 1.45), f(.8, 0, 1.85), f(.95, 0, 2.1)], [.06, .055, .06, .055, .05]), 'bone', .02); [A(S, torus(f(-.25 + i * .12, 0, 1.18), .2 - .012 * abs(i - 2), .018, (0, pi / 2, 0), (1.2, .8, 1)), 'bone', .008) for i in range(6)]; A(S, path([f(.92, 0, 2.12), f(1.15, 0, 1.98), f(1.42, 0, 1.75)], [.10, .08, .05]), 'bone', .02); A(S, rcone(f(1.0, 0, 1.92), f(1.36, 0, 1.68), .04, .03), 'bone'); [A(S, ell(f(1.05, s * .07, 2.08), .035), 'eyered') for s in (1, -1)]; [A(S, path([f(.95 - i * .08, 0, 2.2 - i * .09), f(.8 - i * .1, .04, 2.3 - i * .1), f(.7 - i * .1, .06, 2.1 - i * .1)], [.03, .025, .003]), 'hair', .01) for i in range(6)]
        [A(S, path([f(x, s * .13, 1.35), f(x + b, s * .14, .78), f(x + b * .2, s * .14, .42), f(x + b * .5, s * .14, .06)], [.06, .04, .03, .05]), 'bone', .015) for x, b in ((-.55, -.12), (.42, .14)) for s in (1, -1)]; A(S, path([f(-.62, 0, 1.42), f(-.85, 0, 1.2), f(-.9, 0, .7)], [.04, .05, .01]), 'hair', .02)
def tree(S, v, big=True):
    R = np.random.default_rng(100 + v * 7); bk = lambda p: .035 * (np.abs(fbm(p * V(1, 1, .28), 5, 3) - .5) * -4 + .6)
    def br(p, d, L, r, dep):
        pts = [p]; q = p; n = 4
        for i in range(n): d = d + V(*(R.random(3) - .5)) * .7; d[2] += .06 if dep > 0 else .25; d = d / np.linalg.norm(d); q = q + d * L / n; pts.append(q)
        rs = [r * (1 - .72 * i / n) for i in range(n + 1)]; rs[-1] = rs[-1] if dep < 3 else .006; A(S, path(pts, rs), 'bark', r * .7, bk if r > .05 else None)
        if dep >= 3 or r < .02: return
        for k in range(3 if dep else 5): i = R.integers(1 if dep else 2, n + 1); a = R.random() * T2; dd = V(cos(a), sin(a), .25 + R.random() * .5); br(pts[i], dd / np.linalg.norm(dd), L * (.62 + .2 * R.random()), rs[i] * .72, dep + 1)
    H_ = [2.6, 3.4, 3.0, 2.2, 2.6, 2.9][v]; br(V(0, 0, -.1), V(.12 * (v % 3 - 1), .1, 1), H_, [.30, .36, .33, .2, .24, .22][v], 0); [A(S, path([(cos(a) * .12, sin(a) * .12, .45), (cos(a) * .4, sin(a) * .4, .08), (cos(a + .3) * .8, sin(a + .3) * .8, -.08)], [.15, .10, .03]), 'bark', .08, bk) for a in np.linspace(0, T2, 7)[:-1] + v]
    if v in (0, 1): A(S, ell((0, -.27, 1.35), (.09, .14, .17)), 'dark', .03, sub=True); [A(S, ell((s * .12, -.27, 1.72), (.055, .12, .035), (0, s * .4, 0)), 'dark', .02, sub=True) for s in (1, -1)]; [A(S, ell((s * .115, -.215, 1.72), .02), 'eyered') for s in (1, -1)]
    if v == 2: A(S, rcone((.75, -.1, 2.9), (.75, -.1, 2.0), .014, .014), 'wrap'); A(S, torus((.75, -.1, 1.86), .13, .02, (pi / 2, 0, 0), (.8, 1, 1)), 'wrap')
for v in range(6): model('tree%d' % v, [3600, 3800, 3600, 1700, 1700, 1700][v], 512, [.026, .028, .027, .024, .024, .024][v], .22, .4, 2.0, seed=v)(lambda S, v=v: tree(S, v))
@model('stump', 1200, 256, .022, .5, .3, 1.8)
def stump(S): bk = lambda p: .035 * (np.abs(fbm(p * V(1, 1, .28), 5, 3) - .5) * -4 + .6); A(S, half(rcone((0, 0, -.05), (.05, 0, .75), .36, .26), lambda p: (p[..., 2] - .5 - .35 * (fbm(p * V(1, 1, 0), 5, 2) - .5) * 2) * .7), 'bark', 0, bk); [A(S, path([(cos(a) * .2, sin(a) * .2, .25), (cos(a) * .5, sin(a) * .5, .05), (cos(a) * .85, sin(a) * .85, -.06)], [.13, .08, .02]), 'bark', .07, bk) for a in np.linspace(0, T2, 6)[:-1]]
# ------------------------------------------------ 幽霊列車
@model('loco', 13000, 1024, .026, 0, .6, 1.6, mats={'win': glowc('#70ffb8') + (.5, 0, 1, (.2, 0, 0, 0))}, blood=.25)
def loco(S):
    lp = rough(.008, 9); riv = lambda p: lp(p) - .014 * np.clip((np.abs((p[..., 0] / .42) % 1 - .5) * 2 - .93) / .07, 0, 1); A(S, rcone((-.75, 0, 1.28), (1.45, 0, 1.28), .5, .5), 'paint', 0, riv); [A(S, torus((x, 0, 1.28), .5, .03, (0, pi / 2, 0)), 'iron') for x in (-.7, 0, .7, 1.4)]
    # 正面：巨大な髑髏の顔
    o = V(1.62, 0, 1.3); f = lambda x, y, z: o + V(x, y, z); A(S, ell(f(-.08, 0, .06), (.3, .5, .47)), 'bone', .03, wrinkle(.012, 8)); A(S, ell(f(.02, 0, -.3), (.24, .34, .26)), 'bone', .06, wrinkle(.012, 8)); [A(S, ell(f(.2, s * .2, .08), (.2, .145, .13), (s * .3, 0, 0)), 'dark', .02, sub=True) for s in (1, -1)]; [A(S, ell(f(.09, s * .2, .08), .085), 'eyered') for s in (1, -1)]; A(S, ell(f(.26, 0, -.12), (.15, .055, .1)), 'dark', .02, sub=True); [A(S, path([f(.17, s * .05, .22), f(.16, s * .22, .28), f(.03, s * .4, .17)], [.06, .07, .05]), 'bone', .05) for s in (1, -1)]
    for i in range(9): y = (i - 4) * .075; A(S, rcone(f(.2 - abs(y) * .45, y, -.34), f(.23 - abs(y) * .45, y, -.5), .038, .022), 'teeth', .004); A(S, rcone(f(.18 - abs(y) * .45, y, -.70), f(.21 - abs(y) * .45, y, -.55), .036, .02), 'teeth', .004)
    A(S, path([f(-.1, -.42, -.35), f(.05, -.32, -.72), f(.2, 0, -.78), f(.05, .32, -.72), f(-.1, .42, -.35)], [.08, .09, .10, .09, .08]), 'bone', .03); [A(S, path([f(-.1, s * .4, .3), f(-.05, s * .72, .5), f(.1, s * .85, .85), f(.25, s * .75, 1.05)], [.11, .09, .055, .004]), 'horn', .03, lambda p: .012 * np.sin(p[..., 2] * 60)) for s in (1, -1)]
    A(S, rcone((1.05, 0, 1.7), (1.05, 0, 2.35), .15, .13), 'paint', .02); A(S, rcone((1.05, 0, 2.3), (1.05, 0, 2.62), .15, .28), 'paint'); [A(S, rcone((1.05 + cos(a) * .26, sin(a) * .26, 2.58), (1.05 + cos(a) * .34, sin(a) * .34, 2.85), .035, .002), 'iron', .01) for a in np.linspace(0, T2, 9)[:-1]]; A(S, rcone((1.05, 0, 2.55), (1.05, 0, 2.7), .2, .2), 'dark', sub=True); A(S, ell((.45, 0, 1.78), (.19, .19, .24)), 'gold', .03); A(S, ell((-.15, 0, 1.76), (.15, .15, .2)), 'paint', .03); skull_ornament(S, (.45, -.16, 1.9), 1.8, 'root')
    bx(S, (-1.1, 0, 1.6), (.5, .64, .72), 'paint', riv); [bx(S, (-1.1, s * .64, 1.8), (.26, .14, .26), 'dark', sub=True) for s in (1, -1)]; [bx(S, (-1.1, s * .52, 1.8), (.26, .02, .26), 'win') for s in (1, -1)]; A(S, half(rcone((-1.72, 0, 1.75), (-.5, 0, 1.75), .82, .82), lambda p: 2.24 - p[..., 2]), 'paint', .0, lp); bx(S, (-.05, 0, .72), (1.6, .5, .1), 'iron', lp)
    for s in (1, -1): [wheel(S, (x, s * .6, r + .06), r, 'iron', 9, .05) for x, r in ((-1.0, .44), (-.1, .44), (.75, .44), (1.42, .24))]; beam(S, (-1.0, s * .72, .38), (.75, s * .72, .38), .04, 'steel'); A(S, rcone((1.0, s * .62, .62), (1.5, s * .62, .62), .14, .14), 'paint'); beam(S, (.75, s * .72, .4), (1.3, s * .65, .62), .03, 'steel'); [A(S, path([(x, s * .5, 1.5), (x + .05, s * .62, 1.3), (x - .02, s * .56, 1.0)], [.035, .03, .02]), 'rot', .01) for x in (-.4, .1, .6)]
    [A(S, rcone((1.75, y, .42), (2.25, y * .55, .06), .04, .028), 'iron') for y in np.linspace(-.6, .6, 9)]; bx(S, (1.75, 0, .44), (.05, .64, .05), 'iron'); chains(S, [(-.6, -.55, 1.05), (.2, -.62, .85), (1.0, -.55, 1.05)], 'rust', 'root', .06, .018)
@model('coach', 9000, 1024, .026, 0, .6, 1.6, mats={'win': glowc('#70ffb8') + (.5, 0, 1, (.2, 0, 0, 0))}, blood=.35)
def coach(S):
    lp = rough(.01, 8); bx(S, (0, 0, .62), (1.08, .52, .1), 'iron', lp); bx(S, (0, 0, 1.35), (1.05, .56, .68), 'paint', lambda p: lp(p) + plankd(.16, .012, 0)(p)); A(S, half(rcone((-1.12, 0, 1.62), (1.12, 0, 1.62), .78, .78), lambda p: 2.0 - p[..., 2]), 'paint', 0, lp); bx(S, (0, 0, 2.02), (1.14, .64, .045), 'gold', lp)
    for s in (1, -1):
        for x in (-.72, 0, .72): bx(S, (x, s * .56, 1.55), (.24, .12, .3), 'dark', sub=True, k=.01); bx(S, (x, s * .46, 1.55), (.24, .015, .3), 'win'); A(S, ell((x + .03, s * .49, 1.46), (.085, .035, .11)), 'dark', .01); A(S, ell((x + .03, s * .49, 1.28), (.17, .035, .12)), 'dark', .02); [A(S, path([(x - .1 + .05 * i, s * .5, 1.36), (x - .11 + .055 * i, s * .565, 1.52), (x - .115 + .06 * i, s * .565, 1.62 + .02 * (i % 2))], [.014, .012, .008]), 'pale', .004) for i in range(4)]; beam(S, (x - .28, s * .58, 1.23), (x + .28, s * .58, 1.22), .025, 'gold')
        [wheel(S, (x, s * .55, .3), .25, 'iron', 7, .045) for x in (-.72, -.18, .35, .8)]; [skull_ornament(S, (x, s * .58 if s < 0 else .6, .98), 1.6, 'root') for x in (-.36, .36) if s < 0]
    for x in (-1.1, 1.1): bx(S, (x, 0, 1.25), (.03, .3, .58), 'wood'); beam(S, (x * 1.0, 0, .55), (x * 1.12, 0, .55), .06, 'iron')
    [A(S, rcone((x, 0, 2.36), (x + .03, 0, 2.62), .035, .002), 'iron', .01) for x in np.linspace(-1, 1, 7)]
@model('station', 10000, 1024, .032, .4, .8, 2.0, mats={'win': glowc('#90ffb0') + (.5, 0, 1, (.2, 0, 0, 0))})
def station(S):
    S.warp = crook(.02, .02, s=4); bx(S, (0, .2, .12), (3.75, 1.5, .16), 'brick', brickd(.02, (.5, .5, .2))); bx(S, (0, .2, .3), (3.8, 1.55, .035), 'plank', plankd(.24, .02, 0)); [beam(S, (x, y, .3), (x, y, 2.5 + .25 * (y > 0)), .075) for x in (-3.4, -1.2, 1.1, 3.4) for y in (-.95, 1.25)]; f0 = rbox((0, .15, 2.72), (3.8, 1.5, .05), .01, (.12, 0, 0)); A(S, half(f0, lambda p: np.maximum(.42 - np.linalg.norm((p - V(1.6, -.3, 2.7)) * V(.8, 1, .3), axis=-1), .3 - np.linalg.norm((p - V(-2.6, .6, 2.75)) * V(1, .8, .3), axis=-1)) + .15 * (fbm(p, 4, 3) - .5)), 'tile', 0, lambda p: .03 * ((p[..., 1] / .22) % 1)); [beam(S, (x, -1.35, 2.5), (x, 1.6, 2.86), .05) for x in np.linspace(-3.6, 3.6, 9)]
    bx(S, (0, 1.35, 1.35), (2.3, .06, 1.05), 'plank', plankd(.2, .02, 0)); window(S, -1.4, 1.27, 1.45, 0, .32, .36, lit=True); window(S, 1.4, 1.27, 1.45, 0, .32, .36, lit=False); bx(S, (.0, .75, .62), (1.0, .2, .04), 'plank', plankd(.13, .012, 1)); [beam(S, (x, .75, .3), (x, .75, .62), .05) for x in (-.85, .85)]; A(S, path([(-.45, .72, .72), (-.45, .8, 1.0), (-.44, .72, 1.25)], [.13, .15, .05]), 'cloth', .05, wrinkle(.012, 12)); skull_ornament(S, (-.44, .62, 1.38), 2.0, 'root'); A(S, path([(-.52, .7, .72), (-.54, .42, .68), (-.54, .4, .34)], [.07, .05, .04]), 'cloth', .02); A(S, path([(-.36, .7, .72), (-.34, .42, .68), (-.33, .4, .34)], [.07, .05, .04]), 'cloth', .02)
    chains(S, [(2.3, -.95, 2.4), (2.3, -.95, 2.05)], 'iron', 'root', .04, .012); chains(S, [(3.0, -.95, 2.4), (3.0, -.95, 2.0)], 'iron', 'root', .04, .012); bx(S, (2.65, -.95, 1.85), (.55, .035, .17), 'plank', plankd(.12, .012, 2), rot=(0, .05, 0)); skull_ornament(S, (2.65, -1.0, 1.85), 1.7, 'root'); A(S, rcone((-3.1, -1.05, .3), (-3.1, -1.05, 2.1), .05, .04), 'iron'); A(S, rcone((-3.1, -1.12, 2.3), (-3.1, -.98, 2.3), .26, .26), 'iron'); A(S, rcone((-3.1, -1.13, 2.3), (-3.1, -1.12, 2.3), .22, .22), 'win'); A(S, rcone((-3.1, -1.15, 2.3), (-3.1, -1.15, 2.47), .016, .01), 'dark'); A(S, rcone((-3.1, -1.15, 2.3), (-2.98, -1.15, 2.24), .016, .01), 'dark'); [lantern_w(S, (x, -1.15, 2.15)) for x in (-1.2, 1.1)]; bx(S, (3.0, .7, .55), (.35, .22, .22), 'leather', rough(.01, 12)); bx(S, (3.05, .7, .85), (.25, .17, .1), 'leather', rough(.01, 12), rot=(0, 0, .3))
@model('track', 1800, 512, .016, .2, .35, 1.4)
def track(S): [bx(S, (x, 0, .05), (.1, .66, .05), 'plank', rough(.012, 10), rot=(0, 0, .06 * sin(x * 9)), rd=.02) for x in (-.8, -.4, 0, .4, .8)]; [(bx(S, (0, y, .15), (1.0, .022, .05), 'rust', rd=.006), bx(S, (0, y, .2), (1.0, .04, .014), 'steel', rd=.006), bx(S, (0, y, .105), (1.0, .055, .01), 'rust', rd=.004)) for y in (-.42, .42)]; [A(S, ell((S.R.random() * 1.9 - .95, S.R.random() * 1.6 - .8, .0), .05 + .05 * S.R.random()), 'stone', .01, rough(.02, 12)) for _ in range(46)]
# ------------------------------------------------ 迷宮・イベント
@model('shrine', 6000, 1024, .017, .3, .45, 1.5, mats={'orb': ((.9, .9, .9), (.8, .8, .8), .3, 0, 1, (0, 0, 0, 0))}, blood=.3)
def shrine(S):
    d = rough(.012, 9); bx(S, (0, 0, .07), (.62, .62, .09), 'stone', d); bx(S, (0, 0, .24), (.46, .46, .1), 'stone', d); A(S, rcone((0, 0, .3), (0, 0, .8), .2, .15), 'stone', .03, d); A(S, rcone((0, 0, .8), (0, 0, 1.0), .18, .34), 'stone', .03, d); A(S, ell((0, 0, 1.07), (.27, .27, .1)), 'dark', .01, sub=True); A(S, ell((0, 0, 1.28), .17), 'orb')
    for s in (1, -1): A(S, path([(s * .46, .1, .3), (s * .56, .1, .9), (s * .46, .1, 1.5), (s * .16, .1, 1.95), (0, .1, 2.0)], [.09, .08, .07, .06, .05]), 'bone', .02, rough(.01, 10)); [A(S, rcone((s * (.53 - .05 * i), .1, .75 + .28 * i), (s * (.72 - .04 * i), .05, .95 + .3 * i), .03, .002), 'bone', .01) for i in range(4)]; [A(S, path([(s * (.12 + .05 * i), -.2, 1.0), (s * (.16 + .05 * i), -.24, 1.2), (s * (.12 + .04 * i), -.16, 1.36)], [.025, .02, .008]), 'bone', .01) for i in range(3)]
    skull_ornament(S, (0, .02, 2.02), 3.4, 'root'); [skull_ornament(S, (cos(a) * .5, sin(a) * .5, .2), 1.8, 'root') for a in (-1.2, -1.9, -.3)]; [A(S, rcone((cos(a) * .55, sin(a) * .55, .14), (cos(a) * .55, sin(a) * .55, .26 + .1 * sin(a * 7)), .035, .03), 'bone') for a in np.linspace(-2.8, -.2, 6)]
@model('cave', 7000, 1024, .03, .4, .9, 2.4)
def cave(S):
    d = rough(.10, 1.6); d2 = lambda p: d(p) + rough(.03, 7)(p); A(S, ell((0, .7, .5), (1.9, 1.35, 1.9)), 'stone', .1, d2); [A(S, ell((cos(a) * 1.7, .5 + sin(a) * .9, .2), .55 + .2 * sin(a * 5)), 'stone', .15, d2) for a in np.linspace(0, T2, 9)[:-1]]; A(S, ell((0, -.7, .75), (.8, 1.5, 1.05)), 'dark', .06, sub=True); bx(S, (0, -1.6, -.5), (2.5, 2.5, .5), 'dark', sub=True) if False else 0
    for i in range(9): x = (i - 4) * .175; t = 1 - (x / .82) ** 2; A(S, rcone((x, -.62, .82 + .98 * t ** .5), (x * .95, -.72, .52 + .75 * t ** .5 - .12 * (i % 2)), .09, .005), 'bone', .02); (abs(x) > .3) and A(S, rcone((x, -.72, -.05), (x * .97, -.74, .42 - .1 * (i % 2)), .085, .005), 'bone', .02)
    [A(S, ell((s * .62, -.55, 2.0), (.2, .22, .15)), 'dark', .04, sub=True) for s in (1, -1)]; [A(S, ell((s * .62, -.42, 2.0), .07), 'eyered') for s in (1, -1)]; [skull_ornament(S, p, 2.4, 'root') for p in ((1.25, -.85, .15), (-1.2, -.9, .12), (1.0, -1.1, .1))]; [A(S, path([(x, -.9, .05), (x + .3, -1.1, .08)], [.03, .04]), 'bone', .02) for x in (-.9, .4)]
def trap(S, k):
    d = rough(.01, 12); A(S, rcone((0, 0, -.05), (0, 0, .03), .52, .5), 'stone', 0, d); A(S, torus((0, 0, .03), .44, .035), 'iron', .01)
    if k == 'F': A(S, rcone((0, 0, -.02), (0, 0, .05), .38, .38), 'magma', 0, rough(.02, 9)); [bx(S, (x, 0, .06), (.022, math.sqrt(max(.01, .42 ** 2 - x * x)), .018), 'iron') for x in np.linspace(-.33, .33, 7)]
    elif k == 'S': A(S, rcone((0, 0, .0), (0, 0, .045), .4, .4), 'iron', 0, d); [A(S, rcone((x, y, .0), (x, y, .2), .045, .045), 'dark', sub=True) for x, y in [(0, 0)] + [(cos(a) * .26, sin(a) * .26) for a in np.linspace(0, T2, 7)[:-1]]]
    else: A(S, ell((0, 0, .02), (.36, .36, .10)), 'stone', .02, d); skull_ornament(S, (0, 0, .10), 5.2, 'root')
for k in 'FSG': model('trap' + k, 1500, 256, .011, .1, .25, 1.2)(lambda S, k=k: trap(S, k))
@model('spikes', 700, 256, .01, 0, .2, 1, blood=.9)
def spikes(S): [S.mesh(m_lathe([(0, .035), (.8, .02), (1, .001)], 6, (x, y, 0), (x, y, .62)), 'steel', 'root') for x, y in [(0, 0)] + [(cos(a) * .26, sin(a) * .26) for a in np.linspace(0, T2, 7)[:-1]]]
@model('torch', 1300, 256, .010, 0, .25, 1.1)
def torch(S): bx(S, (0, 0, 1.25), (.09, .09, .16), 'iron', rough(.006, 14)); A(S, path([(0, 0, 1.2), (.08, -.08, 1.3), (.14, -.14, 1.5)], [.03, .03, .035]), 'iron', .01); A(S, rcone((.14, -.14, 1.3), (.16, -.16, 1.72), .035, .055), 'wood', .01); A(S, torus((.155, -.155, 1.66), .062, .016), 'iron'); A(S, ell((.165, -.165, 1.78), (.06, .06, .09)), 'win', .01); skull_ornament(S, (.03, -.03, 1.12), 1.7, 'root')
@model('fence', 2200, 512, .014, .15, .35, 1.3)
def fence(S):
    [A(S, rcone((x, .02 * sin(x * 9), -.05), (x + .03 * sin(x * 5), 0, 1.0 + .16 * sin(x * 13)), .05, .045), 'wood', 0, rough(.012, 10)) for x in np.linspace(-.42, .42, 4)]; [A(S, rcone((x + .03 * sin(x * 5), 0, 1.0 + .16 * sin(x * 13)), (x + .035 * sin(x * 5), 0, 1.24 + .16 * sin(x * 13)), .047, .002), 'wood') for x in np.linspace(-.42, .42, 4)]; [beam(S, (-.52, .05, z), (.52, .05, z + .03), .032) for z in (.35, .78)]; [A(S, torus((x, .02, z), .062, .013, (.3, .2, 0)), 'wrap') for x in (-.42, .14) for z in (.36, .79)]
@model('gatepost', 4200, 512, .018, .15, .4, 1.4, blood=.3)
def gatepost(S): A(S, rcone((0, 0, -.05), (0, 0, 2.5), .16, .13), 'wood', 0, rough(.02, 8)); [A(S, torus((0, 0, z), .16, .025), 'iron') for z in (.5, 1.6, 2.3)]; [A(S, rcone((cos(a) * .12, sin(a) * .12, 1.2 + .2 * i), (cos(a) * .42, sin(a) * .42, 1.45 + .2 * i), .035, .002), 'wood', .01) for i, a in enumerate(np.linspace(0, 9, 6))]; skull_ornament(S, (0, -.16, 1.95), 3.2, 'root'); [A(S, path([(s * .1, -.05, 2.05), (s * .4, -.05, 2.3), (s * .5, -.15, 2.7)], [.05, .04, .002]), 'horn', .02) for s in (1, -1)]; A(S, rcone((0, 0, 2.5), (0, 0, 2.7), .1, .26), 'iron'); A(S, ell((0, 0, 2.72), (.21, .21, .09)), 'magma', .01, rough(.03, 9))
@model('portal', 6000, 1024, .02, .1, .5, 1.6)
def portal(S):   # 骨と角でできた門（中の渦はゲーム側）
    for s in (1, -1): A(S, path([(s * .72, 0, -.1), (s * .86, 0, .7), (s * .8, 0, 1.5), (s * .48, 0, 2.15), (s * .1, 0, 2.42)], [.18, .15, .13, .11, .07]), 'bone', .04, rough(.025, 7)); [A(S, path([(s * (.84 - .03 * i * i * .5), 0, .5 + .42 * i), (s * (1.1 - .03 * i * i * .5), -.03, .68 + .45 * i), (s * (1.18 - .05 * i * i * .5), -.1, .95 + .46 * i)], [.06, .045, .002]), 'horn', .03) for i in range(4)]; [skull_ornament(S, (s * .8, -.16, .45 + .5 * i), 2.0, 'root') for i in range(3)]
    skull_ornament(S, (0, -.08, 2.42), 4.4, 'root'); [A(S, ell((s * .085, -.24, 2.46), .035), 'eyered') for s in (1, -1)]; [bx(S, (cos(a) * .95, sin(a) * .5, .03), (.2, .16, .09), 'stone', rough(.03, 7), rot=(0, .1, a), rd=.04) for a in np.linspace(0, T2, 10)[:-1]]
@model('stairs', 6000, 1024, .024, .2, .7, 1.8, cell=(.5, .5, .25))
def stairs(S):
    d = brickd(.02, (.5, .5, .25), .04); bx(S, (0, 0, -.05), (1.25, 1.25, .12), 'stone', rough(.02, 6)); [bx(S, (0, -.55 + i * .3, -.05 - .16 * i + .02), (.7, .15, .16), 'stone', rough(.02, 6)) for i in range(5)]; bx(S, (0, .1, .1), (.68, .85, .3), 'dark', sub=True); [bx(S, (0, -.62 + i * .3, .04 - .09 * i), (.68, .15, .05), 'stone', rough(.02, 6)) for i in range(5)]; [bx(S, (s * .92, .15, .28), (.2, 1.0, .32), 'brick', d) for s in (1, -1)]; bx(S, (0, 1.05, .5), (1.12, .16, .55), 'brick', d); [(A(S, rcone((s * .92, -.85, 0), (s * .92, -.85, 1.25), .17, .13), 'stone', .02, rough(.02, 6)), skull_ornament(S, (s * .92, -1.0, 1.05), 2.8, 'root'), A(S, ell((s * .92, -.85, 1.36), (.12, .12, .08)), 'magma', .02, rough(.03, 9))) for s in (1, -1)]; skull_ornament(S, (0, .85, .75), 5.0, 'root'); [A(S, ell((s * .1, .66, .8), .04), 'eyered') for s in (1, -1)]
@model('coffin', 3600, 512, .014, .1, .35, 1.3, blood=.4)
def coffin(S):
    def f(p): x, y, z = p[..., 0], np.abs(p[..., 1]), p[..., 2]; w = np.where(x > .35, .40 - (x - .35) * .28, .40 - (.35 - x) * .19); return np.maximum(np.maximum((y - w) * .9, np.abs(x) - 1.0), np.abs(z - .28) - .28)
    A(S, (f, V(-1, -.45, 0), V(1, .45, .56)), 'plank', 0, plankd(.18, .014, 1)); f2 = lambda p: np.maximum(np.maximum((np.abs(p[..., 1]) - (np.where(p[..., 0] > .35, .40 - (p[..., 0] - .35) * .28, .40 - (.35 - p[..., 0]) * .19)) - .05) * .9, np.abs(p[..., 0]) - 1.05), np.abs(p[..., 2] - .61) - .05); A(S, (f2, V(-1.1, -.5, .5), V(1.1, .5, .7)), 'plank', 0, plankd(.18, .014, 1)); bx(S, (.05, 0, .67), (.6, .04, .02), 'gold'); bx(S, (.35, 0, .67), (.04, .2, .02), 'gold'); skull_ornament(S, (.35, -.02, .72), 1.6, 'root')
    for x in (-.55, .1, .65): w = .46; chains(S, [(x, -w, .05), (x + .05, -w - .01, .6), (x + .1, -.2, .72), (x + .05, .2, .72), (x, w, .6), (x, w, .05)], 'iron', 'root', .055, .017)
    bx(S, (.1, -.3, .74), (.09, .06, .08), 'iron')
@model('hand', 1500, 256, .010, 0, .2, 1.1, blood=.5)
def hand(S): A(S, path([(0, 0, -.1), (.02, .01, .2), (.0, -.02, .48)], [.055, .045, .038]), 'rot', .02, wrinkle(.006, 18)); A(S, ell((0, -.03, .56), (.06, .035, .075)), 'rot', .03); [A(S, path([(.022 * (i - 1.5), -.03, .6), (.036 * (i - 1.5), -.05, .7), (.042 * (i - 1.5), -.11, .75), (.04 * (i - 1.5), -.15, .72)], [.017, .015, .012, .003]), 'rot', .008) for i in range(4)]; A(S, path([(.05, -.03, .54), (.11, -.06, .59), (.12, -.11, .64)], [.017, .014, .004]), 'rot', .008); A(S, ell((0, 0, -.02), (.2, .2, .07)), 'soil', .03, rough(.04, 9))
@model('meteor', 1500, 512, .02, 0, .3, 1.6)
def meteor(S): A(S, ell((0, 0, 0), (.42, .38, .4)), 'magma', 0, lambda p: rough(.09, 3)(p) + rough(.02, 12)(p))
@model('spring', 5000, 512, .02, .4, .5, 1.6)
def spring(S): [bx(S, (cos(a) * .85, sin(a) * .85, .08), (.2, .15, .17), 'stone', rough(.04, 6), rot=(.1, .1 * sin(a * 3), a), rd=.05) for a in np.linspace(0, T2, 14)[:-1]]; A(S, rcone((0, .55, 0), (0, .5, .9), .3, .18), 'stone', .05, rough(.05, 5)); skull_ornament(S, (0, .33, .85), 4.4, 'root')
@model('rubble', 1800, 512, .018, .3, .35, 1.6)
def rubble(S): [bx(S, (cos(i * 2.4) * .1 * i ** .5 * 1.6, sin(i * 2.4) * .1 * i ** .5 * 1.6, .18 - .012 * i), (.16, .13, .11), 'brick', rough(.03, 7), rot=(i * .9, i * .5, i), rd=.04) for i in range(12)]; [A(S, ell((S.R.random() * 1.2 - .6, S.R.random() * 1.2 - .6, 0), .05), 'stone', .01, rough(.02, 12)) for _ in range(10)]
@model('bones', 2600, 512, .012, .05, .3, 1.2)
def bones_(S):
    [skull_ornament(S, (cos(a) * r, sin(a) * r, z), 2.1, 'root') for a, r, z in ((0, .0, .2), (1.4, .22, .1), (3.2, .25, .1), (4.7, .2, .11), (5.6, .34, .08))]; [A(S, path([(cos(a) * .15, sin(a) * .15, .06), (cos(a) * .55, sin(a) * .55, .035)], [.035, .035]), 'bone', .01) for a in np.linspace(0, T2, 9)[:-1]]; [A(S, ell((cos(a) * .55, sin(a) * .55, .035), .05), 'bone', .02) for a in np.linspace(0, T2, 9)[:-1]]; [A(S, path([(-.3 + .1 * i, .3, .02), (-.32 + .1 * i, .42, .22), (-.3 + .1 * i, .3, .36)], [.018, .018, .006]), 'bone', .008) for i in range(5)]
@model('candles', 1300, 256, .009, 0, .2, 1.0)
def candles_(S): [(A(S, rcone((x, y, 0), (x, y, z), .045, .04), 'bone', .02, lambda p: .006 * np.sin(p[..., 0] * 90)), A(S, ell((x, y, z + .05), (.016, .016, .045)), 'win')) for x, y, z in ((0, 0, .34), (.11, .04, .2), (-.1, .06, .26), (.03, -.11, .15), (-.09, -.08, .1), (.14, -.08, .27))]; A(S, ell((0, 0, 0), (.24, .22, .03)), 'bone', .03); skull_ornament(S, (.26, -.12, .08), 1.5, 'root')
@model('pillar', 3600, 512, .022, .2, .5, 1.7, cell=(.5, .5, .3))
def pillar(S): bx(S, (0, 0, .15), (.42, .42, .18), 'stone', rough(.02, 7)); A(S, rcone((0, 0, .3), (0, 0, 2.5), .29, .26), 'stone', .02, lambda p: rough(.02, 6)(p) - .022 * np.clip(np.sin(np.arctan2(p[..., 1], p[..., 0]) * 10) - .3, 0, 1)); bx(S, (0, 0, 2.55), (.4, .4, .14), 'stone', rough(.02, 7)); [skull_ornament(S, (cos(a) * .36, sin(a) * .36 - .06, 2.2), 2.8, 'root') for a in (-pi / 2,)]; chains(S, [(-.3, -.2, 1.8), (0, -.36, 1.5), (.3, -.2, 1.75)], 'rust', 'root', .05, .015)
@model('gibbet', 3600, 512, .016, .1, .35, 1.3, blood=.6)
def gibbet(S): A(S, rcone((0, 0, -.05), (0, 0, 3.0), .1, .08), 'wood', 0, rough(.015, 9)); beam(S, (-.1, 0, 2.85), (1.0, 0, 2.9), .06); beam(S, (0, 0, 2.3), (.5, 0, 2.85), .045); chains(S, [(.85, 0, 2.85), (.85, 0, 2.35)], 'iron', 'root', .045, .013); q = V(.85, 0, 1.75); [A(S, torus(q + V(0, 0, z), .26 - .06 * abs(z), .018), 'iron') for z in (-.55, -.2, .15, .5)]; [A(S, path([q + V(cos(a) * .22, sin(a) * .22, -.55), q + V(cos(a) * .27, sin(a) * .27, 0), q + V(cos(a) * .2, sin(a) * .2, .5), q + V(0, 0, .62)], [.014] * 4), 'iron') for a in np.linspace(0, T2, 9)[:-1]]; skull_ornament(S, q + V(0, -.03, .32), 2.1, 'root'); A(S, path([q + V(0, .02, .2), q + V(.02, .05, -.1), q + V(.03, -.05, -.35)], [.05, .09, .05]), 'bone', .03); [A(S, torus(q + V(0, .02, .12 - i * .07), .095, .013, None, (1.1, .8, 1)), 'bone', .005) for i in range(4)]; A(S, path([q + V(-.1, 0, .15), q + V(-.24, -.18, .0), q + V(-.26, -.36, -.12)], [.025, .022, .015]), 'bone', .01)
@model('ribs', 4200, 512, .035, .15, .6, 2.4)
def ribs(S): [A(S, path([(x, 0, .1), (x, s * .75 * k, .55 * k), (x + .05, s * .85 * k, 1.35 * k), (x + .1, s * .3 * k, 1.95 * k)], [.11 * k, .10 * k, .075 * k, .02]), 'bone', .03, rough(.02, 6)) for x, k in ((-1.4, .75), (-.7, 1.0), (0, 1.1), (.7, 1.0), (1.4, .7)) for s in (1, -1)]; A(S, path([(-2.0, 0, .0), (0, 0, .1), (2.0, 0, -.05)], [.09, .13, .06]), 'bone', .04, lambda p: .03 * np.sin(p[..., 0] * 16)); skull_ornament(S, (-2.35, 0, .25), 9.0, 'root')
@model('crystal', 1600, 512, .02, 0, .4, 1.4, mats={'crystal': ((.5, .32, .85), (.22, .1, .5), .15, 0, .5, (.1, 0, .3, 0))})
def crystal(S): A(S, ell((0, 0, 0), (.45, .4, .16)), 'stone', .03, rough(.05, 6)); [S.mesh(m_lathe([(0, r), (.75, r * .85), (1, .002)], 6, (cos(a) * .1, sin(a) * .1, 0), (cos(a) * t, sin(a) * t, z)), 'crystal', 'root') for a, t, z, r in ((0, .05, 1.5, .15), (1.2, .45, 1.0, .11), (2.9, .5, .8, .1), (4.1, .4, 1.15, .12), (5.3, .55, .6, .08))]
@model('boulder', 1200, 512, .03, .35, .5, 2.2)
def boulder(S): A(S, ell((0, 0, .25), (.62, .5, .5)), 'stone', 0, lambda p: rough(.16, 2)(p) + rough(.03, 8)(p)); A(S, ell((.5, -.3, .1), (.28, .25, .24)), 'stone', .04, lambda p: rough(.08, 3)(p))
@model('cage', 100, 64, .05)
def cage(S): bx(S, (0, 0, .1), (.1, .1, .1), 'iron')
del W['cage']
if __name__ == '__main__':
    out = '/home/claude/hex86h/godot/assets/m4'
    for n in (sys.argv[1].split(',') if len(sys.argv) > 1 else list(W)):
        if os.path.exists('%s/%s.glb' % (out, n)) and not os.environ.get('FORCE'): continue
        try: W[n](out)
        except Exception: print('FAIL', n); traceback.print_exc()
