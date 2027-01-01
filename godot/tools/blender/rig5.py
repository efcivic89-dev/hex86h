"""新しい骨組み：浮くもの・長い虫や蛇・四つ足の器物や獣。それと、既存の骨組みに骨と動きを足す道具"""
import cat, hum, crea, sc, zlib
from cat import *
from cat import H, C, _hc
from hum import rotface, skull, face, strands, teeth_row, skull_ornament, chains, trislab, wings, wing_bones, hp, leg_w
from horror2 import At, sm
A3 = lambda p: np.array(p, np.float32)
def seg(a, b, n): return [tuple(A3(a) + (A3(b) - A3(a)) * i / n) for i in range(n + 1)]
def setup(name, B, c=None, eye='#ff5020', orb='#80c0ff', mats=None, h=.0112, seed=None):
    reset(); r = np.random.default_rng(zlib.crc32(name.encode())); sc.RNG = hum.RNG = crea.RNG = cat.RNG = r; M = {}
    M['glow'] = glowc(eye) + MATS['glow'][2:]; M['orb'] = glowc(orb) + MATS['orb'][2:]
    for m, col in (c or {}).items(): recol(M, m, col)
    M.update(mats or {}); S = Sculpt(B, h, M, zlib.crc32(name.encode()) % 97); S.hs = 1.08; S.rng = r; return S
# ================= 浮くもの
def float_bones(z=1.15, n=6, r=.16, L=.75):
    B = {'root': ((0, 0, .02), (0, 0, .2), None), 'body': ((0, 0, z), (0, 0, z + .25), 'root'), 'jaw': ((0, .05, z - .05), (0, -.25, z - .12), 'body'), 'ring': ((0, 0, z), (0, 0, z + .2), 'body')}
    for s, n_ in ((1, 'L'), (-1, 'R')): B['w_' + n_] = ((s * .2, .05, z + .05), (s * .6, .1, z + .15), 'body')
    for k in range(n):
        a = k / n * T2 + .4; d = V(cos(a), sin(a), 0); q = V(0, 0, z - .15); p = None
        for j, u in enumerate('abc'): B['t%d%s' % (k, u)] = (tuple(q + d * r * (1 + .35 * j) - V(0, 0, L * j / 3)), tuple(q + d * r * (1 + .35 * (j + 1)) - V(0, 0, L * (j + 1) / 3)), 'body' if j == 0 else 't%d%s' % (k, 'abc'[j - 1]))
    return B
def float_tent(S, n=6, r0=.045, m='flesh', d=None, suck=None, tip=None):
    for k in range(n):
        for j, u in enumerate('abc'):
            a, b = P_(S.B, 't%d%s' % (k, u)), P_(S.B, 't%d%s' % (k, u), 1); f = lambda q: r0 * (1 - q / 3.05); S.add(rcone(a, b, f(j), f(j + 1)), m, 't%d%s' % (k, u), k=.02, d=d)
            if suck: [S.add(ell(a + (b - a) * q + V(0, -.6 * f(j + q), 0), f(j + q) * .5), suck, 't%d%s' % (k, u), k=.004) for q in (.25, .7)]
        if tip: S.add(ell(b, r0 * .8), tip, 't%dc' % k, k=.006)
def float_anims(n=6, spin=0.0, flap=.25, still=False):
    def go(arm):
        z = arm.data.bones['body'].head_local[2]
        def T(a, f=1, drag=0): return [x for k in range(n) for j, u in enumerate('abc') for x in (('t%d%s' % (k, u), 'X', (lambda k, j: lambda t: drag + a * sin(T2 * t * f + k * 1.1 - j * .9))(k, j)), ('t%d%s' % (k, u), 'Y', (lambda k, j: lambda t: a * cos(T2 * t * f + k * .9 - j * .9))(k, j)))]
        W = lambda a, f=1: [('w_L', 'Y', lambda t: -a * sin(T2 * t * f)), ('w_R', 'Y', lambda t: a * sin(T2 * t * f))]; R = [('ring', 'Z', lambda t: T2 * t)] if spin else []
        act(arm, 'idle', 60, T(.16) + W(flap) + R + [('body', 'loc', lambda t: (.02 * sin(T2 * t), 0, .06 * sin(T2 * t + 1))), ('body', 'Z', lambda t: .22 * sin(T2 * t)), ('body', 'X', lambda t: .06 * sin(T2 * t * 2)), ('jaw', 'X', lambda t: .1 + .1 * sin(T2 * t * 2))], 3)
        act(arm, 'walk', 30, T(.2, 1, .28) + W(flap * 1.5) + R + [('body', 'loc', lambda t: (.03 * sin(T2 * t), 0, .05 * sin(T2 * t * 2))), ('body', 'X', lambda t: .2 + .05 * sin(T2 * t)), ('body', 'Y', lambda t: .1 * sin(T2 * t)), ('jaw', 'X', lambda t: .15 + .12 * sin(T2 * t * 2))], 2)
        wu = lambda t: sm(0, .35, t) * (1 - sm(.38, .5, t)); hit = lambda t: sm(.38, .5, t) * (1 - sm(.65, 1, t))
        act(arm, 'attack', 20, T(.2, 1, 0) + R + [('body', 'loc', lambda t: (0, .18 * wu(t) - .42 * hit(t), .12 * wu(t) - .18 * hit(t))), ('body', 'X', lambda t: -.5 * wu(t) + .6 * hit(t)), ('jaw', 'X', lambda t: .9 * wu(t) + .05), ('w_L', 'Y', lambda t: -.9 * wu(t) + .4 * hit(t)), ('w_R', 'Y', lambda t: .9 * wu(t) - .4 * hit(t))], 1)
        act(arm, 'cast', 26, T(.35, 2) + R + [('body', 'loc', lambda t: (0, 0, .2 * sin(pi * t))), ('body', 'X', lambda t: -.3 * sin(pi * t)), ('jaw', 'X', lambda t: .8 * sin(pi * t)), ('w_L', 'Y', lambda t: -.8 * sin(pi * t)), ('w_R', 'Y', lambda t: .8 * sin(pi * t))], 1)
        fl = lambda t: sm(.0, .6, t) ** 1.9
        act(arm, 'death', 30, T(.3, 1, 0) + [('body', 'loc', lambda t: (0, 0, -(z - .24) * fl(t) + .06 * sin(pi * sm(.6, 1, t)))), ('body', 'Y', lambda t: 1.1 * fl(t) + .4 * sin(T2 * t * 2) * (1 - fl(t))), ('body', 'X', lambda t: .5 * fl(t)), ('jaw', 'X', lambda t: .7 * sm(0, .3, t))] + [('t%d%s' % (k, u), 'X', (lambda k: lambda t: (1.2 if k % 2 else -1.2) * sm(.4, 1, t))(k)) for k in range(n) for u in 'a'], 2)
    return go
def FL(build, z=1.15, n=6, r=.16, L=.75, spin=0, flap=.25, tri=4200, tex=512, blood=.25, dirt=.5, **s):
    def mk(name, out):
        B = float_bones(z, n, r, L); S = setup(name, B, **s); S.z = z; build(S); finish(S, name, out, tri, tex, make_arm(B), float_anims(n, spin, flap), blood=blood, ground=0, dirt=dirt, seed=S.seed)
    mk.kind = 'float'; return mk
# ================= 長いもの（蛇・ムカデ・大地の虫）
def chain_bones(up=.0, n=6, L=.20, z=.16, legs=False, legl=.3):
    """s0=中心。f1..f3=前（up=鎌首の高さ）、b1..bn=後ろ。"""
    F = [(0, -.05, z), (0, -.28, z + up * .30), (0, -.34, z + up * .68), (0, -.42, z + up * 1.0)] if up > .2 else [(0, -.05, z), (0, -.25, z + .02), (0, -.45, z + .05), (0, -.65, z + .08)]
    hd = (0, F[3][1] - .28, F[3][2] - (.02 if up > .2 else 0)); B = {'s0': ((0, .18, z), F[0], None), 'f1': (F[0], F[1], 's0'), 'f2': (F[1], F[2], 'f1'), 'f3': (F[2], F[3], 'f2'), 'head': (F[3], hd, 'f3'), 'jaw': (tuple(A3(F[3]) + V(0, -.02, -.04)), tuple(A3(hd) + V(0, .02, -.07)), 'head')}
    for i in range(1, n + 1): B['b%d' % i] = ((0, .18 + L * (i - 1), z * (1 - .5 * (i - 1) / n)), (0, .18 + L * i, z * (1 - .5 * i / n)), 's0' if i == 1 else 'b%d' % (i - 1))
    if legs:
        for b in ['f2', 'f1', 's0'] + ['b%d' % i for i in range(1, n + 1)]:
            m = (A3(B[b][0]) + A3(B[b][1])) / 2
            for q, s in (('L', 1), ('R', -1)): B['l%s_%s' % (b, q)] = (tuple(m + V(s * .07, 0, 0)), tuple(m + V(s * legl, .03, -m[2] + .01)), b)
    return B
def chain_body(S, m='chitin', r=.12, n=6, d=None, belly=None, seg_=False, taper=.25, neck=.8):
    B = S.B; N = ['f3', 'f2', 'f1', 's0'] + ['b%d' % i for i in range(1, n + 1)]
    for k, b in enumerate(N):
        a, e = P_(B, b), P_(B, b, 1); (a, e) = (e, a) if b[0] in 'fs' else (a, e); w = lambda q: r * (neck + (1 - neck) * min(1, q / 3)) if q < 3 else r * (1 - (1 - taper) * ((q - 3) / (len(N) - 3)) ** 1.3); S.add(rcone(a, e, w(k), w(k + 1)), m, b, k=.03, d=d)
        if seg_: q = (a + e) / 2; S.add(ell(q + V(0, 0, w(k) * .25), (w(k) * 1.12, np.linalg.norm(e - a) * .56, w(k) * .9)), m, b, k=.006, d=lumpy(.006, 12))
        if belly: S.add(rcone(a + V(0, -.02 if b[0] == 'f' else 0, -w(k) * .35), e + V(0, -.02 if b[0] == 'f' else 0, -w(k + 1) * .35), w(k) * .78, w(k + 1) * .78), belly, b, k=.02, d=lambda p: .006 * np.sin((p[..., 1] + p[..., 2]) * 120))
def chain_legs(S, m='horn', r=.02):
    for b in [x for x in S.B if x[0] == 'l' and '_' in x]:
        a, e = P_(S.B, b), P_(S.B, b, 1); q = (a + e) / 2 + V(0, 0, .12); S.add(path([a, q, e], [r, r * .8, .002]), m, b, k=.008)
def chain_anims(n=6, up=0.0, legs=False, amp=.3):
    def go(arm):
        hz = arm.data.bones['head'].head_local[2]; F = ['f3', 'f2', 'f1']; Bk = ['b%d' % i for i in range(1, n + 1)]; LG = [b.name for b in arm.data.bones if b.name[0] == 'l' and '_' in b.name]
        wv = lambda a, f=1: [(b, 'Z', (lambda i: lambda t: a * sin(T2 * t * f - i * .9))(i)) for i, b in enumerate(Bk)] + [(b, 'Z', (lambda i: lambda t: a * (.3 if up > .2 else .8) * sin(T2 * t * f + (i + 1) * .9))(i)) for i, b in enumerate(F)] + ([('s0', 'loc', lambda t: (.02 * sin(T2 * t * f), 0, 0))])
        lg = lambda a, f=1: [(b, ax, (lambda i, s, ax: lambda t: s * a * (sin if ax == 'Z' else lambda x: -max(0, cos(x)))(T2 * t * f - i * .8 + (pi if s > 0 else 0)))(k // 2, 1 if b[-1] == 'L' else -1, ax)) for k, b in enumerate(LG) for ax in 'ZY']
        act(arm, 'idle', 60, wv(.10) + [('f2', 'X', lambda t: .08 * sin(T2 * t)), ('head', 'X', lambda t: -.06 * sin(T2 * t)), ('head', 'Z', lambda t: .25 * sin(T2 * t + .5)), ('jaw', 'X', lambda t: .1 + .1 * sin(T2 * t * 2))] + lg(.08), 3)
        act(arm, 'walk', 22, wv(amp) + [('head', 'Z', lambda t: -amp * .5 * sin(T2 * t + 1)), ('jaw', 'X', lambda t: .2 + .1 * sin(T2 * t * 2))] + lg(.45, 2), 1)
        wu = lambda t: sm(0, .38, t) * (1 - sm(.4, .5, t)); hit = lambda t: sm(.4, .5, t) * (1 - sm(.65, 1, t)); g = 1 if up > .2 else -.9
        act(arm, 'attack', 20, wv(.08) + [('f1', 'X', lambda t: -.45 * wu(t) + .35 * hit(t) * g), ('f2', 'X', lambda t: -.35 * wu(t) + .45 * hit(t) * g), ('f3', 'X', lambda t: -.1 * wu(t) + .2 * hit(t) * g), ('head', 'X', lambda t: .5 * wu(t) - (.7 if up > .2 else -.3) * hit(t)), ('jaw', 'X', lambda t: 1.0 * wu(t) + .25 * hit(t)), ('s0', 'loc', lambda t: (0, .1 * wu(t) - .28 * hit(t), 0))] + lg(.2), 1)
        act(arm, 'cast', 24, wv(.1) + [('f1', 'X', lambda t: -.5 * sin(pi * t)), ('f2', 'X', lambda t: -.4 * sin(pi * t)), ('head', 'X', lambda t: .5 * sin(pi * t)), ('jaw', 'X', lambda t: 1.0 * sin(pi * t))] + lg(.2), 1)
        fl = lambda t: sm(.1, .8, t) ** 1.4; act(arm, 'death', 32, wv(.25) + [('f1', 'X', lambda t: -.4 * sm(0, .25, t) * (1 - fl(t)) + (1.0 if up > .2 else 0) * fl(t)), ('f2', 'X', lambda t: -.3 * sm(0, .25, t) * (1 - fl(t)) + (.35 if up > .2 else 0) * fl(t)), ('head', 'X', lambda t: -(1.0 if up > .2 else 0) * fl(t)), ('jaw', 'X', lambda t: .9 * sm(0, .3, t)), ('s0', 'Y', lambda t: (2.8 if legs else .9) * fl(t)), ('s0', 'loc', lambda t: (0, 0, .25 * sin(pi * fl(t)) * (1 if legs else 0)))] + lg(.3, 2), 2)
    return go
def CH(build, up=0.0, n=6, L=.2, z=.16, legs=False, legl=.3, amp=.3, tri=4200, tex=512, blood=.3, dirt=.5, **s):
    def mk(name, out):
        B = chain_bones(up, n, L, z, legs, legl); S = setup(name, B, **s); S.n = n; build(S); finish(S, name, out, tri, tex, make_arm(B), chain_anims(n, up, legs, amp), blood=blood, ground=.3, dirt=dirt, seed=S.seed)
    mk.kind = 'chain'; return mk
# ================= 四つ足（箱・壺・椅子・亀・蛙・とかげ）
def quad_bones(z=.45, lx=.2, ly=.22, out=.16, tail=True, knee=.14, headz=.12, heady=.3):
    B = {'body': ((0, .15, z), (0, -.15, z), None), 'head': ((0, -heady, z + headz), (0, -heady - .25, z + headz), 'body'), 'jaw': ((0, -heady - .02, z + headz - .04), (0, -heady - .24, z + headz - .08), 'head'), 'lid': ((0, .22, z + .2), (0, -.1, z + .3), 'body')}
    if tail: B['tail1'] = ((0, ly + .12, z), (0, ly + .34, z - .04), 'body'); B['tail2'] = ((0, ly + .34, z - .04), (0, ly + .58, z - .12), 'tail1'); B['tail3'] = ((0, ly + .58, z - .12), (0, ly + .8, z - .2), 'tail2')
    for s, n in ((1, 'L'), (-1, 'R')):
        for f, y in (('f', -ly), ('h', ly)): a = V(s * lx, y, z - .02); k = a + V(s * out, (-.04 if f == 'f' else .06), knee - z * .2); e = V(k[0] + s * out * .2, k[1] + (-.04), .02); B['%sa_%s' % (f, n)] = (tuple(a), tuple(k), 'body'); B['%sb_%s' % (f, n)] = (tuple(k), tuple(e), '%sa_%s' % (f, n))
    return B
def quad_legs(S, m='flesh', r=.06, d=None, claw='horn', k=.03, foot=True):
    for n, s in (('L', 1), ('R', -1)):
        for f in 'fh':
            a, k_, e = P_(S.B, '%sa_%s' % (f, n)), P_(S.B, '%sb_%s' % (f, n)), P_(S.B, '%sb_%s' % (f, n), 1); S.add(rcone(a, k_, r * 1.2, r * .85), m, '%sa_%s' % (f, n), k=k, d=d); S.add(rcone(k_, e + V(0, 0, .03), r * .85, r * .6), m, '%sb_%s' % (f, n), k=.02, d=d)
            if foot: S.add(ell(e + V(0, -.03, .02), (r * .95, r * 1.35, r * .5)), m, '%sb_%s' % (f, n), k=.02); [S.add(rcone(e + V((i - 1) * r * .6, -r * 1.1, .02), e + V((i - 1) * r * .85, -r * 2.1, .004), r * .26, .001), claw, '%sb_%s' % (f, n), k=.004) for i in range(3)]
def quad_anims(hop=False, lid=0.0):
    def go(arm):
        LG = [(f, n, s, p) for f, n, s, p in (('f', 'L', 1, 0), ('f', 'R', -1, .5), ('h', 'L', 1, .5), ('h', 'R', -1, 0))]; tl = lambda a, f=1: [('tail%d' % i, 'Z', (lambda i: lambda t: a * sin(T2 * t * f - i * .8))(i)) for i in (1, 2, 3)]; z = arm.data.bones['body'].head_local[2]
        act(arm, 'idle', 60, tl(.2) + [('body', 'loc', lambda t: (0, 0, .012 * sin(T2 * t))), ('head', 'Z', lambda t: .15 * sin(T2 * t)), ('head', 'X', lambda t: .05 * sin(T2 * t * 2)), ('jaw', 'X', lambda t: .1 + .1 * sin(T2 * t * 2)), ('lid', 'X', lambda t: -lid * (.25 + .25 * sin(T2 * t * 2)))], 3)
        if hop:
            j = lambda t: sin(pi * min(1, max(0, (t - .15) / .6))); K = [('body', 'loc', lambda t: (0, 0, .34 * j(t) - .05 * (1 - j(t)))), ('body', 'X', lambda t: -.3 * cos(pi * t) * j(t))] + [(f + 'a_' + n, 'X', (lambda f: lambda t: (.9 if f == 'h' else -.7) * j(t))(f)) for f, n, s, p in LG] + [(f + 'b_' + n, 'X', (lambda f: lambda t: (.6 if f == 'h' else -.3) * j(t))(f)) for f, n, s, p in LG]; N = 20
        else: K = [(f + 'a_' + n, 'X', (lambda p: lambda t: .5 * sin(T2 * (t + p)))(p)) for f, n, s, p in LG] + [(f + 'a_' + n, 'Y', (lambda p, s: lambda t: -s * .35 * max(0, cos(T2 * (t + p))))(p, s)) for f, n, s, p in LG] + [('body', 'loc', lambda t: (.015 * sin(T2 * t), 0, .02 * abs(sin(T2 * t)))), ('body', 'Z', lambda t: .08 * sin(T2 * t)), ('body', 'Y', lambda t: .05 * sin(T2 * t))]; N = 18
        act(arm, 'walk', N, K + tl(.3) + [('jaw', 'X', lambda t: .15 + .1 * sin(T2 * t)), ('lid', 'X', lambda t: -lid * (.3 + .3 * sin(T2 * t * 2)))], 1)
        wu = lambda t: sm(0, .35, t) * (1 - sm(.38, .5, t)); hit = lambda t: sm(.38, .5, t) * (1 - sm(.65, 1, t))
        act(arm, 'attack', 20, tl(.3) + [('body', 'loc', lambda t: (0, .1 * wu(t) - .34 * hit(t), -.06 * wu(t) + .1 * hit(t))), ('body', 'X', lambda t: -.3 * wu(t) + .2 * hit(t)), ('head', 'X', lambda t: -.4 * wu(t) + .4 * hit(t)), ('jaw', 'X', lambda t: 1.0 * wu(t) + .1), ('lid', 'X', lambda t: -lid * (1.5 * wu(t) + .1)), ('fa_L', 'X', lambda t: -.9 * wu(t) + .4 * hit(t)), ('fa_R', 'X', lambda t: -.9 * wu(t) + .4 * hit(t))], 1)
        act(arm, 'cast', 24, tl(.2) + [('body', 'X', lambda t: -.3 * sin(pi * t)), ('head', 'X', lambda t: -.4 * sin(pi * t)), ('jaw', 'X', lambda t: 1.0 * sin(pi * t)), ('lid', 'X', lambda t: -lid * 1.6 * sin(pi * t))], 1)
        fl = lambda t: sm(.05, .7, t); act(arm, 'death', 30, [('body', 'Y', lambda t: 2.6 * fl(t)), ('body', 'loc', lambda t: (0, 0, .3 * sin(pi * fl(t)) - (z - .26) * fl(t))), ('jaw', 'X', lambda t: .8 * sm(0, .4, t)), ('lid', 'X', lambda t: -lid * 1.2 * sm(.4, 1, t))] + [(f + 'a_' + n, 'Y', (lambda s: lambda t: -s * .9 * sm(.35, 1, t))(s)) for f, n, s, p in LG] + tl(.2), 2)
    return go
def QD(build, hop=False, lid=0.0, tri=4200, tex=512, blood=.25, dirt=.55, bk=None, **s):
    def mk(name, out):
        B = quad_bones(**(bk or {})); S = setup(name, B, **s); S.z = B['body'][0][2]; build(S); finish(S, name, out, tri, tex, make_arm(B), quad_anims(hop, lid), blood=blood, ground=.3, dirt=dirt, seed=S.seed)
    mk.kind = 'quad'; return mk
# ================= 既存の骨組みに、骨と動きを足す
def plus(f, bones_=None, keys=None, which=('hum', 'cat')):
    """bones_(B)->追加する骨  keys(動きの名前)->追加する動き"""
    def mk(name, out):
        o = (cat.bones, cat.beast_bones, cat.bug_bones, cat.bat_bones, hum.act, crea.act)
        def wb(g): return lambda *a, **k: (lambda B: {**B, **(bones_(B) if bones_ else {})})(g(*a, **k))
        cat.bones, cat.beast_bones, cat.bug_bones, cat.bat_bones = [wb(g) for g in o[:4]]; crea_b = crea.beast_bones
        a2 = lambda arm, nm, fr, ks, step=2: o[4](arm, nm, fr, list(ks) + (keys(nm) if keys else []), step); hum.act = crea.act = a2
        try: f(name, out)
        finally: cat.bones, cat.beast_bones, cat.bug_bones, cat.bat_bones, hum.act, crea.act = o
    mk.kind = getattr(f, 'kind', 'hum'); return mk
def tail_keys(pre, n, a=.25, lift=0.0, ax='Z'):
    def k(nm): f = {'idle': 1, 'walk': 1, 'attack': 1, 'cast': 1, 'death': 1}[nm]; am = {'idle': .7, 'walk': 1.2, 'attack': 1.3, 'cast': 1, 'death': .3}[nm] * a; return [(pre + str(i), ax, (lambda i: lambda t: am * sin(T2 * t * f - i * .9))(i)) for i in range(n)]
    return k
