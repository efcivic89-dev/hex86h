"""悪魔の馬車：焦げた黒い皮の割れ目から火がのぞく悪夢の馬・大きな肋骨に抱かれた棺の車・骨の車輪"""
import sys, os, traceback, zlib
import cat, world, crea, sc, hum
from cat import *
from cat import _hc
from crea import *
from hum import *
from world import W, A, bx, rough, beam, half, chains, model
from world import rcone as cyl
from sc import rcone, plankd
CH = {'char': ((.050, .040, .040), (.014, .010, .011), .50, 0, 0, (.9, 0, .45, .5)), 'ember': ((1, .30, .04), (1, .10, .01), .5, 0, 1, (.5, 0, .3, 0)), 'core': ((1, .55, .14), (1, .26, .04), .5, 0, 1, (.4, 0, 0, 0)),
      'paint': ((.040, .036, .040), (.014, .011, .012), .34, .5, 0, (.5, 0, .2, .9)), 'cloth2': ((.20, .012, .016), (.06, .004, .006), .92, 0, 0, (.35, 1, 0, 0)), 'cloth': ((.040, .032, .038), (.014, .011, .014), .95, 0, 0, (.35, 1, 0, 0)), 'soot': ((.075, .062, .055), (.022, .018, .017), .8, 0, 0, (.8, 0, .6, .3)),
      'bone': ((.52, .45, .34), (.17, .115, .07), .6, 0, 0, (.6, 0, .8, .2)), 'horn': ((.11, .085, .07), (.03, .022, .02), .4, 0, 0, (.4, 0, .6, .7))}
def crack(a=.03, f=5.5, base=.006, mask=None):      # 皮の割れ目：細い線だけ深くへこませる（下の溶けた火が見える）
    def g(p):
        r = 1 - np.abs(fbm(p + .15 * (fbm(p, 4, 2)[..., None] - .5), f, 2) - .5) * 9; c = np.clip((r - .36) / .36, 0, 1); c = c * c * (3 - 2 * c)
        if mask is not None: c = c * np.clip(mask(p), 0, 1)
        return base * (fbm(p, 16, 3) - .5) * 2 - a * c
    return g
# ================================================= 悪夢の馬
def nm_bones():
    B = {'hips': ((0, .56, 1.30), (0, .18, 1.30), None), 'spine': ((0, .18, 1.30), (0, -.24, 1.28), 'hips'), 'chest': ((0, -.24, 1.28), (0, -.62, 1.32), 'spine'), 'neck': ((0, -.60, 1.36), (0, -.98, 1.88), 'chest'), 'head': ((0, -.98, 1.88), (0, -1.46, 1.58), 'neck'), 'jaw': ((0, -1.06, 1.76), (0, -1.42, 1.50), 'head'),
         'tail1': ((0, .74, 1.30), (0, .96, 1.20), 'hips'), 'tail2': ((0, .96, 1.20), (0, 1.12, .96), 'tail1'), 'tail3': ((0, 1.12, .96), (0, 1.18, .62), 'tail2')}
    for n, s in (('L', 1), ('R', -1)):
        x = s * .19; B['fu_' + n] = ((x, -.50, 1.10), (x, -.45, .66), 'chest'); B['fl_' + n] = ((x, -.45, .66), (x, -.47, .20), 'fu_' + n); B['fp_' + n] = ((x, -.47, .20), (x, -.57, .03), 'fl_' + n)
        x = s * .18; B['hu_' + n] = ((x, .50, 1.16), (x, .40, .74), 'hips'); B['hl_' + n] = ((x, .40, .74), (x, .70, .52), 'hu_' + n); B['hp_' + n] = ((x, .70, .52), (x, .58, .04), 'hl_' + n)
    return B
def nightmare(S):
    P = lambda n, e=0: P_(S.B, n, e); m = 'char'; flank = lambda p: 1.3 - np.linalg.norm((p - V(0, -.02, 1.24)) * V(0, 2.2, 2.6), axis=-1) * 0
    D4 = crack(.040, 9.5); D = crack(.048, 6.5); D2 = crack(.036, 8); D3 = lumpy(.006, 14)
    # 中で燃える芯（皮の割れ目と、肋骨のすき間から見える）
    for c, r, b in (((0, -.40, 1.22), (.205, .33, .295), 'chest'), ((0, .02, 1.20), (.165, .34, .225), 'spine'), ((0, .50, 1.24), (.195, .26, .25), 'hips')): S.add(ell(c, r), 'ember', b, k=.06)
    S.add(rcone((0, -.55, 1.33), (0, -.97, 1.86), .180, .094), 'ember', 'neck', k=.05)
    # 皮
    S.add(ell((0, -.40, 1.23), (.225, .35, .315)), m, 'chest', k=.05, d=D); S.add(ell((0, .02, 1.22), (.185, .37, .245)), m, 'spine', k=.10, d=D); S.add(ell((0, .50, 1.25), (.215, .28, .27)), m, 'hips', k=.09, d=D)
    S.add(rcone((0, -.52, 1.32), (0, -.98, 1.87), .205, .116), m, 'neck', k=.08, d=D4); S.add(ell((0, -.66, 1.18), (.17, .15, .20)), m, 'chest', k=.08, d=D2)
    # 脇腹：皮がなく、肋骨の奥で火が燃える
    for s in (1, -1): S.add(ell((s * .215, .02, 1.20), (.115, .25, .185)), 'ember', 'spine', k=.012, sub=True)
    S.add(ell((0, .02, 1.20), (.115, .27, .17)), 'core', 'spine', k=.01, d=lumpy(.02, 9))
    for i in range(6):
        y = -.21 + i * .088; r = .218 - .010 * abs(i - 1.5); S.mir(lambda s: path([(s * r * sin(a) * .93, y + .05 * a - .03, 1.215 + .225 * cos(a)) for a in np.linspace(.45, 2.55, 8)], [.019, .020, .019, .018, .017, .016, .014, .011]), 'bone', 'chest' if i < 2 else 'spine', k=.004, d=lumpy(.004, 22))
    # 背骨と逆立つ骨のとげ
    for i in range(15):
        t = i / 14; y = -.52 + t * 1.24; z = 1.545 - .045 * sin(pi * t) - .03 * (t > .85); b = 'chest' if t < .3 else 'spine' if t < .62 else 'hips'; S.add(ell((0, y, z), (.030, .038, .040)), 'bone', b, k=.016)
        if i % 2 == 0: L = .10 + .09 * sin(pi * min(1, t * 1.2)); S.add(path([(0, y, z), (0, y + .035, z + L * .6), (0, y + .10, z + L)], [.024, .015, .001]), 'bone', b, k=.008)
    for i in range(7): t = i / 6; a = P('chest', 1) * (1 - t) + P('head') * t + V(0, .125 - .02 * t, .07); S.add(path([a, a + V(0, .06, .05), a + V(0, .14, .06 + .02 * (i % 2))], [.026, .016, .001]), 'bone', 'neck', k=.012)
    # たてがみ・尾の芯（燃える毛束。炎はゲーム側で重ねる）
    for i in range(46):
        t = RNG.random(); a = P('chest', 1) * (1 - t) + (P('head') + V(0, .0, .06)) * t + V((RNG.random() - .5) * .09, .10, .06); l = .16 + .16 * RNG.random(); S.add(path([a, a + V((RNG.random() - .5) * .10, l * .55, .07), a + V((RNG.random() - .5) * .2, l, .02 + .10 * RNG.random())], [.017, .012, .001]), 'ember' if i % 3 else 'soot', 'neck' if t > .25 else 'chest', k=.008)
    tl = [P('tail1'), P('tail2'), P('tail3'), P('tail3', 1)]; wt = lambda v: (lambda t: {'tail1': np.clip(1 - t * 2, 0, 1) + .01, 'tail2': np.clip(1 - np.abs(t - .5) * 2, 0, 1), 'tail3': np.clip(t * 2 - 1, 0, 1)})(np.clip((1.30 - v[:, 2]) / .68, 0, 1))
    S.add(path(tl, [.045, .040, .034, .004]), 'soot', 'tail2', k=.02, w=wt, d=fur(.012, 15, (0, .3, -1)))
    for i in range(16): o = V((RNG.random() - .5) * .16, (RNG.random() - .3) * .16, -.08 * RNG.random()); S.add(path([tl[0], tl[1] + o * .4, tl[2] + o, tl[3] + o * 1.8], [.016, .015, .012, .001]), 'ember' if i % 2 else 'soot', 'tail2', k=.006, w=wt)
    # 頭：骨がむき出しの馬の頭
    hd = P('head'); f = lambda x, y, z: hd + V(x, y, z); q = 'bone'; bn = lambda a=.004, fr=20: lumpy(a, fr)
    S.add(ell(f(0, -.03, -.01), (.098, .155, .125)), q, 'head', k=.05, d=bn()); S.add(path([f(0, -.10, .015), f(0, -.24, -.07), f(0, -.40, -.18), f(0, -.475, -.235)], [.082, .064, .052, .047]), q, 'head', k=.04, d=bn()); S.add(path([f(0, -.02, .085), f(0, -.20, .02), f(0, -.42, -.13)], [.03, .024, .016]), q, 'head', k=.03)
    S.mir(lambda s: path([f(s * .088, -.02, -.055), f(s * .092, -.13, -.055), f(s * .060, -.25, -.125)], [.026, .024, .012]), q, 'head', k=.015); S.mir(lambda s: ell(f(s * .085, -.105, .0), (.040, .050, .036)), 'dark', 'head', k=.008, sub=True); S.mir(lambda s: ell(f(s * .064, -.108, -.002), .026), 'glow', 'head', k=.001)
    S.mir(lambda s: path([f(s * .05, -.03, .06), f(s * .088, -.09, .046), f(s * .082, -.17, .0)], [.022, .021, .008]), q, 'head', k=.012); S.mir(lambda s: ell(f(s * .034, -.445, -.195), (.016, .038, .022), (.6, 0, 0)), 'ember', 'head', k=.004, sub=True)
    S.add(path([f(0, -.10, -.10), f(0, -.26, -.17), f(0, -.42, -.255)], [.045, .036, .028]), 'core', 'head', k=.004)
    S.mir(lambda s: path([f(s * .072, -.03, -.13), f(s * .058, -.16, -.235), f(s * .035, -.36, -.335), f(s * .012, -.43, -.36)], [.036, .030, .022, .022]), q, 'jaw', k=.018, d=bn()); S.add(ell(f(0, -.415, -.352), (.040, .042, .024)), q, 'jaw', k=.015); S.add(path([f(0, -.10, -.19), f(0, -.24, -.262), f(0, -.38, -.335)], [.034, .030, .02]), 'ember', 'jaw', k=.006)
    for i in range(7):
        y = -.20 - i * .040; z = -.105 - i * .029; w = .052 - .003 * i; L = .040 if i in (5, 6) else .024; S.mir(lambda s: rcone(f(s * w, y, z), f(s * w * .98, y - .012, z - L * 1.25), .0125, .002), 'teeth', 'head', k=.002); S.mir(lambda s: rcone(f(s * (w - .010), y + .02, z - .125 + .005 * i), f(s * (w - .010), y + .012, z - .088 + .005 * i), .011, .002), 'teeth', 'jaw', k=.002)
    S.mir(lambda s: path([f(s * .058, .03, .085), f(s * .10, .08, .19), f(s * .19, .16, .29), f(s * .24, .15, .43), f(s * .20, .05, .54)], [.042, .038, .030, .019, .001]), 'horn', 'head', k=.014, d=lambda p: .0055 * np.sin((p[..., 2] * .8 + p[..., 1] * .6) * 190)); S.mir(lambda s: path([f(s * .075, -.0, .03), f(s * .15, .06, .04), f(s * .21, .13, .10)], [.024, .017, .001]), 'horn', 'head', k=.01)
    S.mir(lambda s: path([f(s * .082, .06, .06), f(s * .115, .10, .12), f(s * .10, .15, .17)], [.026, .020, .002]), m, 'head', k=.012)
    # 脚：上は割れた黒い肉、膝から下は骨と腱、ひづめは焼けた鉄
    for n, s in (('L', 1), ('R', -1)):
        a, k_, f_, t_ = P('fu_' + n), P('fl_' + n), P('fp_' + n), P('fp_' + n, 1); S.add(ell(a + V(-s * .01, .0, .08), (.095, .16, .23)), m, 'fu_' + n, k=.07, d=D); S.add(rcone(a + V(0, 0, .02), k_, .105, .058), m, 'fu_' + n, k=.04, d=D2)
        S.add(ell(k_, (.050, .056, .062)), q, 'fl_' + n, k=.018); S.add(path([k_, k_ * .5 + f_ * .5 + V(0, .004, 0), f_], [.040, .030, .036]), q, 'fl_' + n, k=.014, d=wrinkle(.004, 20)); S.add(path([k_ + V(0, .05, .02), k_ * .5 + f_ * .5 + V(0, .05, 0), f_ + V(0, .035, 0)], [.018, .013, .016]), m, 'fl_' + n, k=.02)
        a2, k2, c2, t2 = P('hu_' + n), P('hl_' + n), P('hp_' + n), P('hp_' + n, 1); S.add(ell(a2 + V(0, .0, .03), (.105, .21, .25)), m, 'hu_' + n, k=.08, d=D); S.add(rcone(a2 + V(0, -.02, -.06), k2, .135, .072), m, 'hu_' + n, k=.05, d=D); S.add(rcone(k2, c2, .070, .040), m, 'hl_' + n, k=.03, d=D2); S.add(ell(c2 + V(0, .015, .01), (.040, .058, .055)), q, 'hp_' + n, k=.018)
        S.add(path([c2, c2 * .5 + t2 * .5, t2 + V(0, .03, .16)], [.036, .029, .036]), q, 'hp_' + n, k=.014, d=wrinkle(.004, 20)); S.add(path([c2 + V(0, .045, 0), t2 + V(0, .085, .16)], [.018, .015]), m, 'hp_' + n, k=.02)
        for g, u, b in ((f_, t_, 'fp_' + n), (t2 + V(0, .04, .17), t2 + V(0, -.02, -.01), 'hp_' + n)):
            S.add(rcone(g, u + V(0, .035, .09), .036, .046), q, b, k=.012); S.add(cyl(u + V(0, .02, .115), u + V(0, .0, -.028), .056, .082), 'iron', b, k=.006, d=lumpy(.004, 16)); S.add(torus(u + V(0, .018, .110), .056, .010), 'ember', b, k=.002)
            for i in range(6): a_ = i / 6 * T2; S.add(path([u + V(cos(a_) * .05, .02 + sin(a_) * .05, .12), u + V(cos(a_) * .095, .04 + sin(a_) * .10, .17), u + V(cos(a_) * .11, .08 + sin(a_) * .11, .24)], [.014, .010, .001]), 'ember' if i % 2 else 'soot', b, k=.004)
    # 馬具：とげのある鉄の胸当て・面当て・くびき・鎖・破れた布
    lp = lumpy(.004, 11); S.add(path([(s * .235 * cos(a), -.60 - .175 * sin(a), 1.30 - .20 * sin(a)) for s in (1,) for a in np.linspace(0, pi, 11)], [.040] * 11), 'iron', 'chest', k=.004, d=lp); S.add(torus((0, -.50, 1.40), .232, .036, (1.05, 0, 0), (1.0, 1.12, 1)), 'iron', 'chest', k=.004, d=lp)
    for i, a in enumerate(np.linspace(.25, pi - .25, 6)): b = V(.235 * cos(a), -.60 - .175 * sin(a), 1.30 - .20 * sin(a)); S.add(rcone(b, b + V(.09 * cos(a), -.15 * sin(a) - .02, -.05), .026, .001), 'steel', 'chest', k=.003)
    skull_ornament(S, (0, -.815, 1.11), 1.9, 'chest'); S.add(torus((0, .30, 1.20), .250, .017, (pi / 2, 0, 0), (.86, 1.08, 1)), 'leather', 'hips', k=.002)
    S.add(rbox(f(0, -.215, .038), (.045, .155, .012), .008, (.58, 0, 0)), 'iron', 'head', k=.004); S.add(rcone(f(0, -.10, .10), f(0, -.19, .29), .020, .001), 'steel', 'head', k=.004); S.mir(lambda s: torus(f(s * .062, -.33, -.20), .030, .007, (0, pi / 2, 0)), 'iron', 'head', k=.001)
    for s in (1, -1): chains(S, [f(s * .068, -.32, -.215), (s * .16, -.95, 1.50), (s * .245, -.55, 1.42)], 'iron', 'neck', .022, .0065); chains(S, [(s * .25, -.52, 1.24), (s * .275, .0, 1.03), (s * .245, .62, 1.12)], 'iron', 'spine', .026, .008)
    g = lambda p: np.maximum(np.maximum((np.abs(np.linalg.norm((p - V(0, .47, 1.25)) * V(1, 0, .86), axis=-1) - .262 - .018 * np.sin(p[..., 1] * 34 + p[..., 2] * 7)) - .011) * .8, np.abs(p[..., 1] - .47) - .15), 1.02 - .10 * np.sin(p[..., 1] * 60) - .22 * vnoise(np.stack([p[..., 1] * 12, p[..., 0] * 3, p[..., 0] * 0], -1), 1) - p[..., 2]); S.add((g, V(-.33, .28, .74), V(.33, .66, 1.60)), 'cloth2', 'hips', k=.003)
def nm_anims(arm):
    beast_anims(0, 1)(arm); sm = lambda a, b, t: (lambda x: x * x * (3 - 2 * x))(min(1, max(0, (t - a) / (b - a)))); T = lambda a, f=1: [('tail%d' % i, 'Z', (lambda i: lambda t: a * sin(T2 * t * f - i * .8))(i)) for i in (1, 2, 3)]
    for n in ('attack', 'cast', 'death', 'idle', 'walk'): a = bpy.data.actions.get(n); a and bpy.data.actions.remove(a)
    # 待つ：首を上下に振り、前足で地面をかく。途中で火を吐く（口が開く）
    pw = lambda t: sm(.55, .62, t) * (1 - sm(.86, .93, t)); st = lambda t: max(0, sin(T2 * t * 6)) * pw(t); br = lambda t: sm(.12, .22, t) * (1 - sm(.40, .50, t))
    act(arm, 'idle', 96, [('chest', 'X', lambda t: .02 * sin(T2 * t * 2)), ('spine', 'X', lambda t: .012 * sin(T2 * t * 2 + 1)), ('hips', 'loc', lambda t: (0, 0, .008 * sin(T2 * t * 2))), ('neck', 'X', lambda t: .05 * sin(T2 * t) - .16 * br(t) + .22 * pw(t)), ('head', 'X', lambda t: .07 * sin(T2 * t * 2 - 1) + .20 * br(t) + .08 * pw(t)), ('neck', 'Z', lambda t: .10 * sin(T2 * t)), ('head', 'Z', lambda t: .10 * sin(T2 * t + .6)), ('jaw', 'X', lambda t: .05 + .03 * sin(T2 * t * 4) + .34 * br(t)), ('fu_L', 'X', lambda t: -.50 * st(t) + .10 * pw(t)), ('fl_L', 'X', lambda t: .95 * st(t)), ('fp_L', 'X', lambda t: .5 * st(t))] + T(.22, 2), 3)
    # 駆ける：四本の脚が大きく伸び縮みする
    ph = {'fu_L': 0, 'fu_R': .13, 'hu_L': .52, 'hu_R': .40}; K = []
    for b, p in ph.items():
        f = b[0] == 'f'; K.append((b, 'X', (lambda p, f: lambda t: (.72 if f else .66) * sin(T2 * (t + p)) - (.06 if f else -.05))(p, f))); lo = b.replace('u_', 'l_'); pp = b.replace('u_', 'p_'); K.append((lo, 'X', (lambda p, f: lambda t: (1.25 if f else -.85) * max(0, sin(T2 * (t + p) + 1.75)) ** 1.2 + (0 if f else .10))(p, f))); K.append((pp, 'X', (lambda p, f: lambda t: (.85 if f else .75) * max(0, sin(T2 * (t + p) + 1.6)) - .14)(p, f)))
    act(arm, 'walk', 16, K + [('hips', 'loc', lambda t: (0, 0, .075 * sin(T2 * t + .6))), ('hips', 'X', lambda t: .11 * sin(T2 * t)), ('spine', 'X', lambda t: -.13 * sin(T2 * t + .5)), ('chest', 'X', lambda t: .06 * sin(T2 * t)), ('neck', 'X', lambda t: .16 + .12 * sin(T2 * t + 2)), ('head', 'X', lambda t: -.10 * sin(T2 * t + 2)), ('jaw', 'X', lambda t: .20 + .06 * sin(T2 * t)), ('tail1', 'X', lambda t: .75 + .1 * sin(T2 * t)), ('tail2', 'X', lambda t: .35 + .12 * sin(T2 * t - .8))] + T(.12), 1)
def mk_nightmare(name, out):
    reset(); r = np.random.default_rng(66); sc.RNG = hum.RNG = crea.RNG = r; M = dict(CH); M['glow'] = ((1, .85, .45), (1, .6, .2), .5, 0, 1, (0, 0, 0, 0)); S = Sculpt(nm_bones(), .0105, M, 3); S.bd = 1.5; S.ao = .22; nightmare(S); arm = make_arm(S.B); finish(S, name, out, 11000, 1024, arm, nm_anims, blood=.08, ground=.15, seed=3, dirt=.35)
cat.C['nightmare'] = mk_nightmare
# ================================================= 棺の車（前は -Y）
def bigskull(S, c, k, m='bone', horn=True, rot=0.0):
    c = V(*c); f = lambda x, y, z: c + V(x, y * cos(rot) - z * sin(rot), y * sin(rot) + z * cos(rot)) * k; d = rough(.012 * k * 2, 9)
    A(S, ell(f(0, 0, .06), V(.20, .20, .20) * k), m, .02, d); A(S, path([f(0, -.08, .02), f(0, -.20, -.12), f(0, -.27, -.30)], [.135 * k, .10 * k, .070 * k]), m, .04 * k, d); [A(S, path([f(s * .17, -.06, .0), f(s * .165, -.15, -.06), f(s * .08, -.20, -.20)], [.045 * k, .045 * k, .02 * k]), m, .02) for s in (1, -1)]
    [A(S, ell(f(s * .092, -.185, .035), V(.062, .075, .052) * k), 'dark', .01, sub=True) for s in (1, -1)]; [A(S, ell(f(s * .085, -.135, .03), .036 * k), 'ember') for s in (1, -1)]; [A(S, path([f(s * .03, -.17, .135), f(s * .10, -.215, .105), f(s * .18, -.14, .065)], [.03 * k, .036 * k, .02 * k]), m, .012) for s in (1, -1)]; [A(S, ell(f(s * .026, -.30, -.15), V(.018, .05, .045) * k), 'dark', .004, sub=True) for s in (1, -1)]
    [S.mesh(m_lathe([(0, .017 * k), (.6, .013 * k), (1, .001)], 6, tuple(f(x, -.29 + abs(x) * 1.1, -.31 + abs(x) * .5)), tuple(f(x * .95, -.31 + abs(x) * 1.1, -.31 - L))), 'teeth', 'root') for x, L in ((-.06, .06), (-.035, .12), (-.012, .07), (.012, .07), (.035, .12), (.06, .06))]
    if horn: [A(S, path([f(s * .13, .0, .17), f(s * .30, .05, .25), f(s * .48, .08, .22), f(s * .60, .02, .36), f(s * .58, -.08, .56), f(s * .48, -.14, .70)], np.array([.075, .070, .058, .044, .028, .002]) * k), 'horn', .02, lambda p: .010 * k * np.sin((p[..., 0] ** 2 + p[..., 2] ** 2) ** .5 * 75 / k)) for s in (1, -1)]
def arch(S, x, y, z, w, h_, s):      # とがった窓：奥で地獄の火が燃える
    g = lambda gr: (lambda p: np.maximum(np.maximum(np.maximum(np.hypot(p[..., 1] - (y - w * .9), np.maximum(p[..., 2] - z, 0)) - w * 1.9 - gr, np.hypot(p[..., 1] - (y + w * .9), np.maximum(p[..., 2] - z, 0)) - w * 1.9 - gr), z - h_ - gr - p[..., 2]), np.abs(p[..., 0] - s * x) - .24))
    lo, hi = V(s * x - .3, y - w - .1, z - h_ - .1), V(s * x + .3, y + w + .1, z + w * 1.75 + .1); S.add((lambda p: np.maximum(np.maximum(g(.055)(p), -g(.0)(p)), np.abs(p[..., 0] - s * (x + .035)) - .055), lo, hi), 'iron', 'root', k=.004, d=rough(.006, 12)); S.add((g(.0), lo, hi), 'dark', 'root', k=.004, sub=True)
    S.add((lambda p: np.maximum(g(-.0)(p), np.abs(p[..., 0] - s * (x - .045)) - .02), lo, hi), 'win', 'root', k=.001, d=rough(.014, 7)); A(S, path([(s * (x + .01), y, z - h_), (s * (x + .02), y, z + w * 1.55)], [.016, .012]), 'bone'); [A(S, path([(s * (x + .01), y, z + .02), (s * (x + .01), y + q * w * .5, z + .10), (s * (x + .01), y + q * w * .78, z + .03)], [.013, .012, .010]), 'bone', .004) for q in (1, -1)]
    [A(S, path([(s * (x - .04), y + (i - 1.5) * .06, z - h_ + .02), (s * (x + .02), y + (i - 1.5) * .065, z - h_ + .20), (s * (x + .055), y + (i - 1.5) * .07, z - h_ + .30 + .03 * (i % 2)), (s * (x + .085), y + (i - 1.5) * .07, z - h_ + .25)], [.020, .015, .012, .005]), 'soot', .004) for i in range(4)] if S.R.random() < .6 else None
@model('hellcoach', 15000, 2048, .0175, .0, .55, 1.7, blood=.15, mats={**CH, 'win': ((1, .36, .05), (.9, .13, .015), .5, 0, 1, (.9, 0, .3, 0))}, ground=.2, seed=2)
def hellcoach(S):
    R = S.R; T_ = lambda z: np.clip((z - 1.0) / 1.15, 0, 1); lp = rough(.009, 7)
    def hull(gr=0.0):    # 上へ広がる棺の形の胴
        def f(p):
            t = T_(p[..., 2]); x = np.abs(p[..., 0]); y = np.abs(p[..., 1] - .12); w = .50 + .20 * t; l = 1.02 + .24 * t; d = np.maximum(np.maximum(x - w, y - l), (x - w + (y - l) * .55 + .16) * .85); return np.maximum(np.maximum(d * .95, p[..., 2] - 2.16), .98 - p[..., 2]) - gr
        return f, V(-.85, -1.3, .9), V(.85, 1.55, 2.25)
    A(S, hull(), 'paint', 0, lambda p: lp(p) + plankd(.20, .018, 2)(p[..., [0, 2, 1]]))
    for z, m in ((1.02, 'iron'), (1.24, 'iron'), (2.12, 'iron')): h_ = hull(.030); S.add((lambda p, z=z, h_=h_: np.maximum(h_[0](p), np.abs(p[..., 2] - z) - (.045 if z < 2 else .06)), h_[1], h_[2]), m, 'root', k=.004, d=rough(.007, 10))
    for s in (1, -1):
        for y in (-.62, .12, .86): arch(S, .655, y, 1.70, .165, .30, s)
        for y in np.linspace(-.95, 1.2, 12): A(S, ell((s * .70, y, 2.12), .022), 'steel')
    # 車を抱く巨大な肋骨：下の背骨から伸び、屋根の上で爪のように反る
    for i, y in enumerate((-.99, -.25, .49, 1.23)):
        for s in (1, -1): A(S, path([(0, y, .80), (s * .42, y, .82), (s * .74, y + .02, 1.10), (s * .92, y + .03, 1.62), (s * 1.04, y + .04, 2.02), (s * 1.12, y + .07, 2.40), (s * 1.06, y + .11, 2.78), (s * .84, y + .16, 3.08), (s * .60, y + .20, 3.22)], [.095, .100, .092, .082, .070, .058, .044, .028, .002]), 'bone', .03, rough(.012, 7))
    for y in np.linspace(-1.35, 1.5, 15): A(S, ell((0, y, .80), (.115, .085, .10)), 'bone', .02, rough(.014, 9)); A(S, path([(0, y, .72), (0, y + .03, .58), (0, y + .08, .50)], [.045, .03, .002]), 'bone', .015)
    # とがった屋根：竜のうろこの瓦・背骨の棟・黒い尖塔
    rf = lambda p: np.maximum(np.maximum((np.abs(p[..., 0]) - .86 * np.clip(1 - (p[..., 2] - 2.14) / 1.50, 0, 1) ** 2.1 - .045) * .55, np.abs(p[..., 1] - .12) - 1.36 + .42 * np.clip((p[..., 2] - 2.14) / 1.3, 0, 1)), np.maximum(2.13 - p[..., 2], p[..., 2] - 3.50))
    def sc_(p): u = p[..., 1] / .15; r = p[..., 2] / .135; i = np.floor(r); u = u + .5 * (i % 2); a = np.abs(u % 1 - .5); v = r % 1; return .050 * (1 - v) - .060 * np.clip((a * 2) ** 2 * 1.1 - v * 1.7, 0, 1)
    S.add((rf, V(-.95, -1.35, 2.1), V(.95, 1.6, 3.6)), 'paint', 'root', k=.001, d=sc_)
    for i, y in enumerate(np.linspace(-.86, 1.10, 11)): z = 3.46 + .04 * sin(i); A(S, ell((0, y, z - .02), (.075, .085, .07)), 'bone', .02, rough(.01, 9)); L = .22 + .20 * sin(pi * i / 10) + .06 * (i % 2); A(S, path([(0, y, z), (0, y + .05, z + L * .6), (0, y + .15, z + L)], [.045, .028, .001]), 'bone' if i % 2 else 'iron', .012)
    for x in (-.74, .74):
        for y in (-1.18, 1.42): A(S, cyl((x, y, 1.95), (x, y, 2.55), .085, .060), 'iron', .004, rough(.008, 9)); [A(S, torus((x, y, z), .083, .022), 'iron', .002) for z in (2.05, 2.30, 2.54)]; A(S, rcone((x, y, 2.54), (x, y, 3.62), .062, .003), 'iron', .004); [A(S, path([(x, y, 2.72), (x + cos(a) * .10, y + sin(a) * .10, 2.70), (x + cos(a) * .17, y + sin(a) * .17, 2.86)], [.024, .018, .001]), 'iron', .004) for a in np.arange(4) * pi / 2 + .78]
    # 破れた赤い垂れ布（屋根のふち）
    for s in (1, -1):
        def dr(p, s=s): y = p[..., 1]; z = p[..., 2]; hem = 1.93 + .10 * np.sin(y * 9 + s) + .20 * (vnoise(np.stack([y * 9 + s * 5, y * 0, y * 0], -1), 1) - .5); return np.maximum(np.maximum((np.abs(p[..., 0] - s * (.845 + .022 * np.sin(y * 26) + .10 * (2.14 - z))) - .011) * .7, np.abs(y - .12) - 1.30), np.maximum(z - 2.17, hem - z))
        S.add((dr, V(min(s * .75, s * 1.0), -1.25, 1.65), V(max(s * .75, s * 1.0), 1.5, 2.2)), 'cloth2', 'root', k=.002)
    # 台枠・車軸・ばね
    for x in (-.40, .40): A(S, path([(x, -1.75, 1.02), (x, -1.25, .86), (x, 0, .84), (x, 1.2, .90), (x * 1.05, 1.62, 1.20), (x * 1.1, 1.72, 1.52), (x * 1.1, 1.60, 1.70)], [.050, .062, .062, .062, .052, .040, .012]), 'iron', .01, rough(.007, 10))
    for y, z, w in ((-1.15, .56, 1.02), (1.02, .86, 1.06)): A(S, cyl((-w, y, z), (w, y, z), .055, .055), 'iron', .004); [A(S, path([(s * .42, y - .42, .92), (s * .5, y, z + .06), (s * .42, y + .42, .92)], [.030, .045, .030]), 'iron', .01) for s in (1, -1)]
    A(S, path([(0, -1.30, .80), (0, -2.4, .86), (0, -3.9, 1.02), (0, -4.35, 1.10)], [.060, .055, .045, .035]), 'iron', .01, rough(.008, 9)); A(S, rcone((0, -4.3, 1.09), (0, -4.75, 1.20), .055, .002), 'steel', .004); A(S, path([(-.98, -2.30, 1.0), (-.5, -2.34, .93), (0, -2.32, .88), (.5, -2.34, .93), (.98, -2.30, 1.0)], [.022, .042, .055, .042, .022]), 'iron', .01, rough(.008, 9)); skull_ornament(S, (0, -4.28, 1.16), 1.8, 'root'); [chains(S, [(s * .95, -2.32, 1.0), (s * .72, -2.0, .82), (s * .42, -1.65, 1.0)], 'iron', 'root', .045, .013) for s in (1, -1)]
    # 前：角のある大きなどくろ、その上に御者
    bigskull(S, (0, -1.50, 1.50), 1.62, rot=.12); bx(S, (0, -1.42, 2.02), (.58, .27, .045), 'paint', lp); bx(S, (0, -1.17, 2.28), (.56, .04, .28), 'paint', lp, rot=(-.12, 0, 0)); [A(S, path([(s * .60, -1.62, 1.98), (s * .66, -1.60, 2.20), (s * .62, -1.36, 2.32), (s * .60, -1.18, 2.34)], [.030, .035, .035, .020]), 'bone', .01) for s in (1, -1)]
    h0 = V(0, -1.42, 2.06); A(S, skirt(2.98, 2.0, .15, .33, 9, .035, .10, 3, -1.40, .95), 'cloth', .02, wrinkle(.012, 12)); [A(S, path([h0 + V(s * .10, -.05, .10), h0 + V(s * .17, -.26, .10), h0 + V(s * .20, -.33, -.06)], [.11, .09, .075]), 'cloth', .05, wrinkle(.01, 12)) for s in (1, -1)]; A(S, ell((0, -1.40, 2.92), (.25, .16, .13)), 'cloth', .06, wrinkle(.012, 12))
    A(S, ell((0, -1.46, 3.16), (.155, .175, .195)), 'cloth', .05, wrinkle(.010, 12)); A(S, path([(0, -1.36, 3.28), (0, -1.24, 3.36), (0, -1.14, 3.33)], [.10, .055, .008]), 'cloth', .05); A(S, ell((0, -1.60, 3.13), (.108, .115, .140)), 'dark', .01, sub=True); skull_ornament(S, (0, -1.585, 3.12), 2.0, 'root'); [A(S, ell((s * .040, -1.668, 3.136), .017), 'ember') for s in (1, -1)]
    [A(S, path([(s * .22, -1.40, 2.90), (s * .34, -1.52, 2.62), (s * .20, -1.80, 2.55)], [.085, .075, .090]), 'cloth', .04, wrinkle(.012, 12)) for s in (1, -1)]; [[A(S, path([(s * .20, -1.82, 2.55), (s * .20 + (i - 1.5) * .024, -1.90, 2.56), (s * .20 + (i - 1.5) * .022, -1.92, 2.51)], [.022, .014, .008]), 'bone', .006) for i in range(4)] for s in (1, -1)]
    [A(S, path([(s * .20, -1.90, 2.53), (s * .30, -2.40, 2.12), (s * .45, -3.0, 1.72), (s * .52, -3.75, 1.62)], [.014] * 4), 'leather') for s in (1, -1)]; A(S, path([(-.21, -1.88, 2.40), (-.24, -1.98, 2.9), (-.34, -2.12, 3.45), (-.52, -2.45, 3.70), (-.70, -2.95, 3.50), (-.74, -3.3, 3.05)], [.026, .024, .021, .018, .016, .012]), 'leather', .004)
    # 灯り・さげた頭・鎖・うしろの扉
    for s in (1, -1): A(S, path([(s * .60, -1.16, 2.05), (s * .92, -1.34, 2.36), (s * 1.10, -1.50, 2.34), (s * 1.12, -1.53, 2.22)], [.032, .028, .022, .012]), 'iron', .008); p = V(s * 1.12, -1.53, 1.98); [A(S, cyl(p + V(cos(a) * .10, sin(a) * .10, -.15), p + V(cos(a) * .085, sin(a) * .085, .12), .011, .011), 'iron') for a in np.arange(6) * T2 / 6]; A(S, cyl(p + V(0, 0, .11), p + V(0, 0, .25), .13, .02), 'iron', .004); A(S, cyl(p + V(0, 0, -.19), p + V(0, 0, -.14), .07, .12), 'iron', .004); A(S, ell(p + V(0, 0, -.02), (.062, .062, .10)), 'win')
    for s in (1, -1): chains(S, [(s * .95, -.98, 2.05), (s * .98, -.62, 1.62), (s * .97, -.24, 2.0)], 'iron', 'root', .045, .013); chains(S, [(s * .97, .50, 2.0), (s * 1.0, .86, 1.55), (s * .97, 1.23, 2.0)], 'iron', 'root', .045, .013); [skull_ornament(S, (s * .99, y, z), 2.3, 'root') for y, z in ((-.62, 1.50), (.86, 1.42))]
    bx(S, (0, 1.40, 1.55), (.34, .06, .46), 'dark', sub=True, k=.01); bx(S, (0, 1.34, 1.55), (.34, .03, .46), 'win', rough(.012, 6)); [A(S, cyl((x, 1.42, 1.06), (x, 1.42, 2.04), .022, .022), 'iron') for x in (-.27, -.135, 0, .135, .27)]; [A(S, path([(x, 1.36, 1.2), (x + .02, 1.46, 1.5), (x + .01, 1.52, 1.68), (x + .03, 1.60, 1.58)], [.035, .028, .024, .008]), 'soot', .006) for x in (-.20, .07)]
@model('hellwheel', 3200, 512, .0145, .0, .3, 1.5, mats=CH, ground=.3, blood=.15)
def hellwheel(S):    # 軸は X。半径 1 で作り、使う側で縮める
    f0 = torus((0, 0, 0), .90, .072, (0, pi / 2, 0)); A(S, f0, 'iron', 0, rough(.012, 9)); A(S, torus((0, 0, 0), .955, .040, (0, pi / 2, 0)), 'ember', .002, crack(.03, 5, .008)); A(S, cyl((-.17, 0, 0), (.17, 0, 0), .15, .15), 'iron', .01, rough(.01, 9)); [A(S, rcone((s * .15, 0, 0), (s * .36, 0, 0), .075, .002), 'steel', .004) for s in (1, -1)]
    for a in np.arange(10) * T2 / 10: u = V(0, cos(a), sin(a)); A(S, path([u * .12, u * .30, u * .62, u * .88], [.055, .034, .032, .056]), 'bone', .014, rough(.008, 12)); [A(S, ell(u * .84 + V(0, -sin(a), cos(a)) * q * .035, .036), 'bone', .01) for q in (1, -1)]
    for a in np.arange(10) * T2 / 10 + .314: u = V(0, cos(a), sin(a)); A(S, rcone(u * .95, u * 1.11, .038, .002), 'steel', .004)
    [skull_ornament(S, (s * .10, 0, 0), .1, 'root') for s in (1,)]
if __name__ == '__main__':
    out = '/home/claude/hex86h/godot/assets/m4'
    for n in sys.argv[1].split(','):
        try: (cat.C[n](n, out) if n in cat.C else W[n](out))
        except Exception: print('FAIL', n); traceback.print_exc()
