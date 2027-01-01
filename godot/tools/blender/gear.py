"""装備品179種。1つの立体から、装備画面の絵(アイコン)と、身につける3Dモデルの両方を作る。
武器は握りの中心が原点、+Z が刃先、±X が刃。身につける物は人体の骨(bones())に合わせて作る。"""
import sys, os, json, zlib, traceback
os.environ.setdefault('CAGE', '.010'); os.environ.setdefault('RAY', '.05')
from hum import *
import sc, hum
from hum import _hc
OUT = '/home/claude/hex86h/godot/assets/m4'; ICO = '/home/claude/gear/ico'
def mt(a, b, r, m, e=0, t=(.25, 0, 0, .6)): return (a, b, r, m, e, t)
GM = {
 'silver': mt((.70, .70, .73), (.30, .29, .31), .24, 1), 'mith': mt((.50, .60, .70), (.18, .24, .34), .22, 1), 'copper': mt((.55, .26, .12), (.18, .10, .06), .36, 1), 'bronze': mt((.44, .30, .13), (.15, .11, .05), .38, 1),
 'black': mt((.075, .07, .085), (.025, .02, .03), .32, 1), 'void': mt((.13, .06, .22), (.03, .015, .06), .28, .8), 'holy': mt((.80, .76, .64), (.42, .35, .22), .28, .7), 'divine': mt((.66, .72, .84), (.24, .28, .42), .18, 1),
 'scale': mt((.26, .045, .035), (.07, .015, .02), .36, .35, 0, (.5, 0, .3, .3)), 'scaleg': mt((.06, .16, .10), (.02, .05, .035), .36, .35, 0, (.5, 0, .3, .3)), 'dbone': mt((.62, .54, .38), (.24, .16, .09), .5, 0, 0, (.5, 0, .7, .2)),
 'dleather': mt((.17, .06, .045), (.06, .02, .018), .5, 0, 0, (.8, 0, .5, .2)), 'bleather': mt((.05, .045, .055), (.018, .016, .02), .5, 0, 0, (.8, 0, .35, .2)), 'gwood': mt((.22, .16, .08), (.08, .07, .03), .7, 0, 0, (.4, 0, .4, .7)), 'dwood': mt((.075, .05, .045), (.03, .02, .02), .65, 0, 0, (.5, 0, .4, .7)), 'wwood': mt((.50, .44, .34), (.24, .19, .13), .6, 0, 0, (.3, 0, .3, .7)),
 'blue': mt((.045, .07, .22), (.015, .022, .08), .9, 0, 0, (.3, 1, 0, 0)), 'violet': mt((.14, .04, .20), (.05, .015, .08), .9, 0, 0, (.3, 1, 0, 0)), 'white': mt((.62, .58, .48), (.34, .29, .22), .9, 0, 0, (.3, 1, 0, 0)), 'crim': mt((.30, .025, .03), (.10, .01, .015), .9, 0, 0, (.3, 1, 0, 0)), 'green': mt((.06, .13, .06), (.02, .05, .025), .9, 0, 0, (.3, 1, 0, 0)), 'bcloth': mt((.03, .028, .04), (.012, .011, .016), .92, 0, 0, (.3, 1, 0, 0)), 'linen': mt((.36, .30, .21), (.18, .14, .09), .95, 0, 0, (.35, 1, 0, 0)),
 'gr': mt((1, .06, .05), (.6, .01, .02), .12, 0, .6, (0, 0, 0, 0)), 'gb': mt((.10, .32, 1), (.03, .10, .7), .12, 0, .6, (0, 0, 0, 0)), 'gg': mt((.08, .9, .32), (.02, .45, .14), .12, 0, .6, (0, 0, 0, 0)), 'gw': mt((.75, .88, 1), (.45, .62, .95), .12, 0, .6, (0, 0, 0, 0)), 'gy': mt((1, .68, .14), (.9, .38, .05), .12, 0, .6, (0, 0, 0, 0)), 'gv': mt((.62, .16, 1), (.32, .04, .75), .12, 0, .6, (0, 0, 0, 0)), 'glass': mt((.42, .52, .55), (.20, .28, .32), .08, .1, 0, (0, 0, 0, 0)), 'string': mt((.62, .56, .42), (.35, .3, .2), .8, 0),
}
# ------------------------------------------------ 部品
W = 'w'
def soft(M):   # 小物は汚れのまだらを弱くする
    out = {}
    for k, v in {**MATS, **M}.items():
        a, b = np.array(v[0], float), np.array(v[1], float); f = .30 if v[3] > .4 else .55
        if v[4] < .3: b = a * (1 - f) + b * f; v = (tuple(a * (.72 if v[3] > .4 else .9)), tuple(b * (.72 if v[3] > .4 else .9))) + tuple(v[2:])
        out[k] = v
    return out
def new(h=.006, seed=0): S = Sculpt({'w': ((0, 0, 0), (0, 0, 1), None)}, h, soft(GM), seed); S.ao = .10; S.bd = .18; return S
def rod(S, p, m, a, b, seg=12): S.mesh(m_lathe(p, seg, a, b), m, W, True)
def band(S, z, r, t, m='gold', c=(0, 0)): S.add(torus((c[0], c[1], z), r, t), m, W, k=.002)
def gem(S, c, r, m, sc_=(1, 1, 1)): S.add(ell(c, tuple(r * x for x in sc_)), m, W, k=.0005)
def blade(S, prof, th, m, zf=None, fd=.45, bx=.45, curve=None, M=None):
    """断面＝刃・しのぎ・樋。prof=[(z, 左幅, 右幅)]"""
    prof = [np.array(p, float) for p in prof]; q = [prof[0]]
    for a, b in zip(prof, prof[1:]):
        for i in range(1, 4): q.append(a + (b - a) * i / 3)
    vs, fs = [], []; n = 8; zt = q[-1][0]
    for z, l, r in q:
        c = curve(z) if curve else 0; w = max(l, r); t = th * min(1, (w / max(p[1:].max() for p in prof)) ** .5 + .05); f = t * (fd if zf and z < zf else 1.0)
        mid = (r - l) / 2 if zf is None else (r - l) / 2
        vs += [(c - l, 0, z), (c + mid - (l + r) / 2 * bx, -t, z), (c + mid, -f, z), (c + mid + (l + r) / 2 * bx, -t, z), (c + r, 0, z), (c + mid + (l + r) / 2 * bx, t, z), (c + mid, f, z), (c + mid - (l + r) / 2 * bx, t, z)]
    for j in range(len(q) - 1):
        for i in range(n): k = (i + 1) % n; fs.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
    fs.append(tuple(range(n))[::-1]); fs.append(tuple((len(q) - 1) * n + i for i in range(n))); S.mesh(xf((vs, fs), M), m, W)
def flat(S, o, th, m, bv=.6, M=None): S.mesh(m_blade(o, th, bv, M), m, W)
def grip(S, z0, z1, r, m='leather', wrap=True, pom='steel', pr=.02, pk='ball'):
    S.add(disp(rcone((0, 0, z0), (0, 0, z1), r, r * 1.08), (lambda p: .0022 * np.sin(p[..., 2] * 520 + np.arctan2(p[..., 1], p[..., 0]))) if wrap else lambda p: p[..., 0] * 0), m, W, k=.002)
    if pk == 'ball': S.add(ell((0, 0, z0 - pr * .7), (pr, pr, pr * .9)), pom, W, k=.004)
    elif pk == 'disc': S.add(ell((0, 0, z0 - pr * .8), (pr * 1.25, pr * .6, pr * 1.25)), pom, W, k=.004)
    elif pk == 'spike': S.add(rcone((0, 0, z0), (0, 0, z0 - pr * 3), pr * .8, .001), pom, W, k=.004)
    band(S, z1, r * 1.12, .004, pom)
def guard(S, z, w, m='steel', kind='bar', t=.011):
    if kind == 'bar': S.add(path([(-w, 0, z), (0, 0, z), (w, 0, z)], [t * .8, t * 1.25, t * .8]), m, W, k=.004); S.mir(lambda s: ell((s * w, 0, z), t * 1.35), m, W.replace('#', ''), k=.003)
    elif kind == 'up': S.add(path([(-w, 0, z + w * .32), (-w * .55, 0, z + .01), (0, 0, z), (w * .55, 0, z + .01), (w, 0, z + w * .32)], [t * .45, t, t * 1.4, t, t * .45]), m, W, k=.005)
    elif kind == 'down': S.add(path([(-w, 0, z - w * .30), (-w * .5, 0, z), (0, 0, z + .004), (w * .5, 0, z), (w, 0, z - w * .30)], [t * .4, t, t * 1.4, t, t * .4]), m, W, k=.005)
    elif kind == 'cup': S.add(ell((0, 0, z), (w, w * .62, .010)), m, W, k=.004); S.add(path([(w * .8, 0, z), (w * 1.05, 0, z - .06), (w * .4, 0, z - .145)], [t * .6, t * .6, t * .5]), m, W, k=.004)
    elif kind == 'wing':
        for s in (1, -1): [S.add(path([(0, 0, z), (s * w * (.55 - .1 * i), 0, z + .02 + .018 * i), (s * w * (1 - .2 * i), 0, z + .05 + .045 * i)], [t, t * .8, .0015]), m, W, k=.004) for i in range(3)]
    elif kind == 'skull': S.add(path([(-w, 0, z + .03), (0, 0, z), (w, 0, z + .03)], [.004, t, .004]), m, W, k=.004); sk(S, (0, -.012, z), .5)
def sk(S, c, s_, m='bone'):
    c = V(*c); S.add(ell(c + V(0, 0, .012 * s_), (.034 * s_, .036 * s_, .036 * s_)), m, W, k=.004); S.add(ell(c + V(0, -.012 * s_, -.02 * s_), (.022 * s_, .022 * s_, .018 * s_)), m, W, k=.006); [S.add(ell(c + V(x * .014 * s_, -.034 * s_, .006 * s_), (.009 * s_, .013 * s_, .010 * s_)), 'dark', W, k=.002, sub=True) for x in (1, -1)]
def runes(S, z0, z1, n, m, y=.0095, w=.007, x=0):
    R = np.random.default_rng(n)
    for i in range(n):
        z = z0 + (z1 - z0) * (i + .5) / n
        for s in (1, -1): S.add(rbox((x, s * y, z), (w * (.35 + .3 * R.random()), .0022, (z1 - z0) / n * .32), .001, (0, (R.random() - .5) * 1.2, 0)), m, W, k=.0005)
SW = {
 0: dict(l=.56, w=.034, m='steel', g=('bar', .075, 'iron')), 1: dict(l=.66, w=.036, m='steel', g=('cup', .055, 'bronze'), cv=.16), 2: dict(l=.80, w=.032, m='steel', g=('bar', .105, 'steel'), zf=.55), 3: dict(l=.76, w=.05, m='steel', g=('up', .10, 'bronze'), zf=.5),
 4: dict(l=1.0, w=.042, m='steel', g=('down', .14, 'iron'), zf=.65, gr=.2), 5: dict(l=1.08, w=.062, m='iron', g=('up', .16, 'steel'), zf=.8, gr=.22, wv=1), 6: dict(l=.92, w=.036, m='mith', g=('wing', .13, 'silver'), zf=.7, ru='gb', gem='gb'), 7: dict(l=1.12, w=.085, m='black', g=('skull', .15, 'dbone'), gr=.23, jag=1, ru='gr'),
 8: dict(l=1.0, w=.034, m='silver', g=('wing', .15, 'silver'), zf=.8, ru='gw', gem='gw'), 9: dict(l=.96, w=.046, m='holy', g=('up', .15, 'gold'), zf=.7, ru='gy', gem='gr', pm='gold'), 10: dict(l=1.18, w=.075, m='divine', g=('wing', .2, 'gold'), zf=.9, ru='gb', gem='gy', gr=.24, pm='gold', wv=1)}
def sword(S, i):
    q = SW[i]; l, w = q['l'], q['w']; gl = q.get('gr', .15); z0 = .045; a, b = q['g'][2], q.get('pm', q['g'][2]); grip(S, z0 - gl + .02, z0, .0125, 'bleather' if i > 5 else 'leather', True, b, .02 + .004 * (gl > .18), 'disc' if i in (2, 4, 9) else 'ball'); guard(S, z0 + .012, q['g'][1], a, q['g'][0], .011 if w < .06 else .014)
    cv = (lambda z: -q['cv'] * (max(0, z - .1) / l) ** 2) if q.get('cv') else None; z1 = z0 + .015
    if q.get('cv'): P = [(z1, w * .8, w * .55), (z1 + l * .5, w * .95, w * .6), (z1 + l * .75, w * 1.25, w * .6), (z1 + l * .92, w * .8, w * .35), (z1 + l, .001, .001)]
    elif q.get('jag'): P = [(z1, w * .5, w * .5), (z1 + .1, w * .6, w * .6), (z1 + .16, w * 1.05, w * .9), (z1 + l * .4, w * .8, w * .72), (z1 + l * .46, w * 1.1, w * .72), (z1 + l * .66, w * .86, w * .8), (z1 + l * .7, w * .9, w * 1.1), (z1 + l * .88, w * .75, w * .8), (z1 + l, .001, .001)]
    elif q.get('wv'): P = [(z1, w * .55, w * .55), (z1 + .07, w * .6, w * .6), (z1 + .13, w * 1.05, w * 1.05), (z1 + .2, w * .85, w * .85), (z1 + l * .8, w * .74, w * .74), (z1 + l * .9, w * .8, w * .8), (z1 + l, .001, .001)]
    else: P = [(z1, w, w), (z1 + l * .6, w * .86, w * .86), (z1 + l * .86, w * .72, w * .72), (z1 + l, .001, .001)]
    blade(S, P, .0085 if w < .06 else .012, q['m'], q.get('zf'), curve=cv)
    if q.get('ru'): runes(S, z1 + .1, z1 + l * .62, 7, q['ru'], .0062 if w < .06 else (.0125 if q.get('jag') else .0095), .009)
    if q.get('gem'): [gem(S, (0, s * .014, z0 + .012), .013, q['gem'], (1, .7, 1)) for s in (1, -1)]
DG = {0: ('steel', 'wood', .20, 'none'), 1: ('steel', 'leather', .25, 'bar'), 2: ('steel', 'leather', .27, 'kid'), 3: ('black', 'bleather', .30, 'curve'), 4: ('mith', 'leather', .30, 'up'), 5: ('void', 'bleather', .34, 'shadow'), 6: ('dbone', 'dleather', .34, 'fang'), 7: ('black', 'bleather', .36, 'wave'), 8: ('divine', 'bleather', .38, 'rift')}
def dagger(S, i):
    m, gm, l, k = DG[i]; pm = {0: 'iron', 1: 'steel', 2: 'bronze', 3: 'black', 4: 'silver', 5: 'void', 6: 'dbone', 7: 'iron', 8: 'gold'}[i]; grip(S, -.055, .042, .0125, gm, i > 0, pm, .016, 'spike' if i in (3, 5, 7) else 'ball'); z = .05; w = .022 + .001 * i; cv = None
    if k == 'none': P = [(z, .012, .012), (z + l * .3, .006, .022), (z + l * .7, .010, .024), (z + l, .012, -.010)]
    elif k in ('curve', 'fang'): cv = lambda q: -.10 * (max(0, q - z) / l) ** 1.7; P = [(z, w * .9, w * .9), (z + l * .4, w * 1.15, w * .8), (z + l * .8, w * .7, w * .5), (z + l, .001, .001)]
    elif k == 'wave': cv = lambda q: .012 * sin((q - z) / l * 14); P = [(z, w, w), (z + l * .4, w * .85, w * .85), (z + l * .8, w * .6, w * .6), (z + l, .001, .001)]
    else: P = [(z, w, w), (z + l * .55, w * .85, w * .85), (z + l * .85, w * .55, w * .55), (z + l, .001, .001)]
    blade(S, P, .006, m, z + l * .5 if k in ('bar', 'up', 'kid') else None, curve=cv)
    if k == 'bar': guard(S, .05, .05, pm)
    elif k == 'kid': S.mir(lambda s: ell((s * .018, 0, .043), (.018, .014, .016)), 'bronze', W, k=.006)
    elif k == 'curve': guard(S, .05, .05, pm, 'down', .008)
    elif k == 'up': guard(S, .05, .06, pm, 'wing', .008); [gem(S, (0, s * .010, .05), .010, 'gb') for s in (1, -1)]
    elif k == 'shadow': guard(S, .05, .08, pm, 'up', .009); runes(S, .1, .1 + l * .5, 5, 'gv', .005, .006)
    elif k == 'fang': S.add(torus((0, 0, .05), .02, .009), 'dbone', W, k=.005); [S.add(rcone((s * .02, 0, .05), (s * .055, 0, .085), .009, .001), 'dbone', W, k=.004) for s in (1, -1)]; gem(S, (0, -.022, .05), .009, 'gr')
    elif k == 'wave': guard(S, .05, .065, 'iron', 'skull', .009); runes(S, .1, .1 + l * .5, 5, 'gg', .005, .005)
    elif k == 'rift': guard(S, .05, .09, 'gold', 'wing', .009); runes(S, .08, .08 + l * .7, 7, 'gv', .005, .008); [gem(S, (0, s * .012, .05), .013, 'gv') for s in (1, -1)]
def axehead(S, z, L, h0, h1, m, th=.012, s=-1, beard=.0, spike=False):
    o = [(0, z - h0 * .5), (s * L * .35, z - h0 * .55), (s * L * .8, z - h1 * .55 - beard), (s * L * .98, z - h1 * .3 - beard * .6), (s * L * 1.04, z), (s * L * .98, z + h1 * .32), (s * L * .82, z + h1 * .55), (s * L * .35, z + h0 * .5), (0, z + h0 * .5)]
    if spike: o[7:7] = [(s * L * .55, z + h1 * .42), (s * L * .5, z + h1 * .62)]
    flat(S, o, th, m, .72); S.add(rbox((s * .012, 0, z), (.03, .018, h0 * .5), .006), m, W, k=.004)
def haft(S, z0, z1, m='wood', r=.014, bands=None, tip=None, wrap=None):
    S.add(disp(path([(0, 0, z0), (0, 0, (z0 + z1) / 2), (0, 0, z1)], [r * 1.1, r * .95, r * 1.05]), lambda p: .0012 * np.sin(p[..., 2] * 60 + fbm(p, 20, 2) * 9)), m, W, k=.003); S.add(ell((0, 0, z0), (r * 1.6, r * 1.6, r * 1.5)), bands or 'iron', W, k=.004)
    if wrap: S.add(disp(rcone((0, 0, -.08), (0, 0, .08), r * 1.2, r * 1.2), lambda p: .002 * np.sin(p[..., 2] * 480)), wrap, W, k=.002)
    if bands: [band(S, z0 + (z1 - z0) * t, r * 1.15, .004, bands) for t in (.12, .55, .85)]
    if tip: S.add(rcone((0, 0, z1), (0, 0, z1 + .1), r * 1.2, .001), tip, W, k=.004)
def axe(S, i):
    m = ['steel', 'steel', 'steel', 'steel', 'black', 'dbone', 'holy', 'divine'][i]; hm = ['wood', 'wood', 'wood', 'wood', 'dwood', 'dwood', 'black', 'black'][i]; z1 = [.40, .56, .62, .66, .74, .74, .80, .84][i]; z0 = [-.16, -.22, -.26, -.28, -.30, -.30, -.32, -.34][i]; bm = ['iron', 'iron', 'steel', 'bronze', 'iron', 'dbone', 'gold', 'gold'][i]
    haft(S, z0, z1, hm, .0135 + .0006 * i, bm, m if i in (1, 3, 6, 7) else None, 'leather' if i < 4 else 'bleather'); z = z1 - .07
    if i == 0: axehead(S, z, .13, .07, .13, m, .010)
    elif i == 1: axehead(S, z, .17, .08, .22, m, .011, beard=.03); S.add(rcone((.01, 0, z), (.10, 0, z), .016, .001), m, W, k=.004)
    elif i == 2: axehead(S, z, .20, .09, .30, m, .012, beard=.05); axehead(S, z, .07, .07, .08, m, .012, 1)
    elif i == 3: [axehead(S, z, .19, .09, .30, m, .012, s) for s in (1, -1)]
    elif i == 4: axehead(S, z, .28, .12, .42, m, .014, beard=.07, spike=True); S.add(path([(.01, 0, z), (.09, 0, z + .02), (.14, 0, z - .03)], [.018, .012, .001]), m, W, k=.004); sk(S, (0, -.022, z), .8)
    elif i == 5: axehead(S, z, .27, .10, .38, m, .015, beard=.06, spike=True); [S.add(path([(.0, 0, z + .05 - .05 * j), (.08, 0, z + .06 - .05 * j), (.13 - .02 * j, 0, z + .11 - .06 * j)], [.016, .011, .001]), 'dbone', W, k=.004) for j in range(3)]; runes(S, z - .06, z + .06, 3, 'gr', .013, .012, -.12)
    elif i == 6: [axehead(S, z, .24, .11, .38, m, .014, s, .03) for s in (1, -1)]; [S.add(torus((x * .12, s * .012, z), .035, .005, (pi / 2, 0, 0)), 'gold', W, k=.002) for x in (1, -1) for s in (1, -1)]; [gem(S, (0, s * .024, z), .02, 'gr') for s in (1, -1)]
    else: [axehead(S, z, .30, .13, .48, m, .015, s, .05, True) for s in (1, -1)]; [gem(S, (0, s * .026, z), .026, 'gv') for s in (1, -1)]; [runes(S, z - .1, z + .1, 5, 'gv', .013, .010, x * .16) for x in (1, -1)]; band(S, z - .1, .02, .007); band(S, z + .1, .02, .007)
def spikes(S, c, r, n, L, m, sz=.012):
    for k in range(n): a = k * 2.39996; zz = 1 - 2 * (k + .5) / n; q = math.sqrt(1 - zz * zz); d = V(cos(a) * q, sin(a) * q, zz); S.add(rcone(V(*c) + d * r * .8, V(*c) + d * (r + L), sz, .001), m, W, k=.003)
def mace(S, i):
    m = ['iron', 'iron', 'iron', 'steel', 'black', 'holy', 'holy', 'iron', 'divine'][i]; z1 = [.40, .44, .34, .56, .5, .6, .62, .66, .74][i]; haft(S, -.16 - .015 * i, z1, ['wood', 'wood', 'wood', 'wood', 'dwood', 'holy', 'gwood', 'dwood', 'black'][i], .0135 + .0005 * i, ['iron', 'iron', 'iron', 'steel', 'iron', 'gold', 'gold', 'iron', 'gold'][i], None, 'leather' if i < 5 else 'crim' if i == 5 else 'bleather'); c = (0, 0, z1 + .03)
    if i == 0: S.add(ell(c, (.045, .045, .055)), m, W, k=.006); [S.add(rbox((cos(a) * .045, sin(a) * .045, c[2]), (.026, .006, .05), .003, (0, 0, a)), 'steel', W, k=.003) for a in np.arange(7) / 7 * T2]
    elif i == 1: S.add(ell(c, .058), m, W, k=.006); spikes(S, c, .058, 22, .035, 'steel', .010)
    elif i in (2, 4):
        r = .055 if i == 2 else .07; e = V(-.05, 0, z1 - .10) if i == 2 else V(-.09, 0, z1 - .12); pts = [V(0, 0, z1), V(-.06, 0, z1 + .05), V(-.12, 0, z1 + .0), V(-.15, 0, z1 - .08)]; 
        for a, b in zip(pts, pts[1:]):
            for t in (0, .33, .66): p = a + (b - a) * t; k_ = int(round(t * 3)); S.add(torus(p, .013, .0042, (pi / 2 * (k_ % 2), pi / 4, 0)), 'steel', W, k=.001)
        e = pts[-1] - V(0, 0, r + .015); S.add(ell(e, r), m, W, k=.003); spikes(S, e, r, 20 if i == 2 else 28, .035 if i == 2 else .05, 'steel' if i == 2 else 'gr', .010)
    elif i == 3: S.add(rbox((-.06, 0, z1), (.07, .042, .042), .01), m, W, k=.005); S.add(rcone((.0, 0, z1), (.14, 0, z1 - .01), .03, .002), m, W, k=.005); S.add(rcone((0, 0, z1), (0, 0, z1 + .12), .018, .001), m, W, k=.005); [S.add(rbox((-.125, y * .02, z1 + z * .02), (.012, .012, .012), .003), m, W, k=.002) for y in (1, -1) for z in (1, -1)]
    elif i in (5, 6): 
        S.add(rbox((0, 0, z1), (.115 + .02 * (i == 6), .048, .055), .012), m, W, k=.004); S.mir(lambda s: rbox((s * (.115 + .02 * (i == 6)), 0, z1), (.014, .056, .064), .006), 'gold', W, k=.003); [S.add(rbox((0, s * .05, z1), (.010, .006, .042), .002), 'gold', W, k=.001) for s in (1, -1)]; [S.add(rbox((0, s * .05, z1 + .012), (.028, .006, .009), .002), 'gold', W, k=.001) for s in (1, -1)]; S.add(rcone((0, 0, z1 + .05), (0, 0, z1 + .12), .014, .001), 'gold', W, k=.004)
        if i == 6: [gem(S, (x * .075, s * .05, z1), .018, 'gy') for x in (1, -1) for s in (1, -1)]; S.mir(lambda s: path([(s * .12, 0, z1 + .06), (s * .19, 0, z1 + .10), (s * .22, 0, z1 + .18)], [.012, .010, .001]), 'gold', W, k=.004)
    elif i == 7: S.add(rcone((-.16, 0, z1), (.10, 0, z1), .075, .062), 'iron', W, k=.004); [S.add(torus((x, 0, z1), .07, .010, (0, pi / 2, 0)), 'bronze', W, k=.003) for x in (-.14, -.02, .09)]; S.add(ell((-.18, 0, z1), (.05, .05, .055)), 'iron', W, k=.01); S.mir(lambda s: path([(-.18, s * .04, z1 + .03), (-.2, s * .1, z1 + .06), (-.26, s * .1, z1 + .04)], [.014, .011, .001]), 'dbone', W, k=.004); [S.add(ell((-.212, s * .022, z1 + .02), .009), 'gr', W, k=.001) for s in (1, -1)]
    else: S.add(rbox((0, 0, z1), (.17, .062, .075), .014), m, W, k=.004); S.mir(lambda s: rbox((s * .17, 0, z1), (.018, .074, .088), .006), 'gold', W, k=.003); [S.add(torus((0, s * .062, z1), .045, .008, (pi / 2, 0, 0)), 'gold', W, k=.002) for s in (1, -1)]; [gem(S, (0, s * .062, z1), .032, 'gb', (1, .5, 1)) for s in (1, -1)]; [runes(S, z1 - .05, z1 + .05, 3, 'gy', .064, .02, x * .10) for x in (1, -1)]; S.add(rcone((0, 0, z1 + .07), (0, 0, z1 + .18), .02, .001), 'gold', W, k=.004); S.mir(lambda s: path([(s * .12, 0, z1 + .08), (s * .2, 0, z1 + .14), (s * .2, 0, z1 + .25)], [.014, .012, .001]), 'gold', W, k=.004)
def shaft(S, z0, z1, r=.014, m='wood', tw=0.0, bands=None, seed=0):
    n = 9; pts = [(tw * sin(i * 1.9 + seed), tw * cos(i * 2.3 + seed), z0 + (z1 - z0) * i / (n - 1)) for i in range(n)]; pts[4] = (0, 0, pts[4][2]); S.add(disp(path(pts, [r * (.75 + .5 * (i / (n - 1))) for i in range(n)]), lambda p: .0016 * np.sin(p[..., 2] * 45 + fbm(p, 22, 2) * 10)), m, W, k=.004)
    if bands: [band(S, z, r * 1.25, .0045, bands) for z in (-.10, .10)]; S.add(rcone((0, 0, z0 - .05), (0, 0, z0 + .03), .004, r * 1.05), bands, W, k=.003)
def claws(S, z, n, R, h, r, m, inw=.35):
    for i in range(n): a = i / n * T2 + .4; d = V(cos(a), sin(a), 0); S.add(path([d * .008 + V(0, 0, z - .05), d * R + V(0, 0, z), d * R * .95 + V(0, 0, z + h * .6), d * R * inw + V(0, 0, z + h)], [r, r, r * .75, .0015]), m, W, k=.006)
def halo(S, c, R, t, m, rot=(pi / 2, 0, 0)): S.add(torus(c, R, t, rot), m, W, k=.002)
def staff(S, i):
    m = ['wood', 'wood', 'dwood', 'gwood', 'wwood', 'black', 'gwood', 'silver', 'void'][i]; z1 = .74 + .012 * i; shaft(S, -.78, z1, .0125 + .0006 * i, m, [.008, .006, .003, .004, .001, 0, .009, 0, 0][i], [None, 'iron', 'bronze', 'gold', 'silver', 'gold', 'bronze', 'silver', 'gold'][i], i)
    if i == 0: S.add(path([(0, 0, z1), (.04, 0, z1 + .06), (.02, 0, z1 + .13), (-.04, 0, z1 + .12), (-.045, 0, z1 + .06), (-.01, 0, z1 + .045)], [.016, .015, .013, .011, .008, .004]), m, W, k=.005)
    elif i == 1: S.add(ell((0, 0, z1 + .03), (.036, .034, .055)), 'wood', W, k=.01, d=wrinkle(.004, 40)); [S.add(path([(0, 0, z1 - .02), (cos(a) * .05, sin(a) * .05, z1 + .06), (cos(a) * .045, sin(a) * .045, z1 + .14)], [.012, .009, .002]), 'wood', W, k=.008) for a in (0, 2.1, 4.2)]
    elif i == 2: claws(S, z1, 4, .055, .16, .010, 'bronze'); gem(S, (0, 0, z1 + .055), .040, 'gb', (1, 1, 1.25))
    elif i == 3: S.add(path([(0, 0, z1 - .02), (.075, 0, z1 + .02), (.105, 0, z1 + .10), (.07, 0, z1 + .19), (0, 0, z1 + .215), (-.05, 0, z1 + .18), (-.06, 0, z1 + .13)], [.016, .015, .014, .012, .010, .007, .002]), 'gwood', W, k=.006); gem(S, (.01, 0, z1 + .11), .040, 'gg'); [S.add(ell((.09 * cos(a) + .01, .012 * (-1) ** j, z1 + .10 + .10 * sin(a)), (.022, .006, .011), (0, -a, 0)), 'moss', W, k=.002) for j, a in enumerate(np.linspace(-.6, 2.6, 7))]
    elif i == 4:
        halo(S, (0, 0, z1 + .11), .09, .009, 'silver'); gem(S, (0, 0, z1 + .11), .036, 'gw'); [S.add(rcone((cos(a) * .035, 0, z1 + .11 + sin(a) * .035), (cos(a) * (.15 if k % 2 == 0 else .12), 0, z1 + .11 + sin(a) * (.15 if k % 2 == 0 else .12)), .009, .001), 'silver', W, k=.002) for k, a in enumerate(np.arange(8) / 8 * T2 + pi / 2)]
    elif i == 5: S.mir(lambda s: path([(0, 0, z1 - .04), (s * .09, 0, z1 + .02), (s * .12, 0, z1 + .12), (s * .07, 0, z1 + .23)], [.016, .015, .012, .001]), 'gold', W, k=.005); S.mir(lambda s: path([(s * .10, 0, z1 + .04), (s * .17, 0, z1 + .06), (s * .19, 0, z1 + .14)], [.010, .008, .001]), 'gold', W, k=.004); gem(S, (0, 0, z1 + .10), .046, 'gr', (1, 1, 1.2)); halo(S, (0, 0, z1 + .10), .058, .005, 'gold'); halo(S, (0, 0, z1 + .10), .058, .005, 'gold', (0, 0, 0))
    elif i == 6:
        for j in range(7): a = j / 7 * T2; d = V(cos(a), sin(a) * .8, 0); S.add(path([V(0, 0, z1 - .06), d * .05 + V(0, 0, z1 + .04), d * .10 + V(0, 0, z1 + .12), d * (.13 + .03 * (j % 2)) + V(0, 0, z1 + .21)], [.013, .011, .008, .002]), 'gwood', W, k=.008); [S.add(ell(d * (.09 + .03 * q) + V(.02 * (-1) ** q, 0, z1 + .10 + .05 * q), (.024, .020, .009), (.4 * q, .5, a)), 'moss', W, k=.002) for q in range(3)]
        gem(S, (0, 0, z1 + .10), .042, 'gg', (1, 1, 1.2))
    elif i == 7: halo(S, (0, 0, z1 + .13), .12, .008, 'silver'); halo(S, (0, 0, z1 + .13), .10, .006, 'gold', (pi / 2 + .5, 0, .7)); halo(S, (0, 0, z1 + .13), .08, .005, 'silver', (.5, .3, 0)); gem(S, (0, 0, z1 + .13), .048, 'gb'); [gem(S, (cos(a) * .12, 0, z1 + .13 + sin(a) * .12), .013, 'gw') for a in np.arange(5) / 5 * T2 + pi / 2]; S.add(rcone((0, 0, z1), (0, 0, z1 + .03), .02, .012), 'silver', W, k=.004)
    else: S.mir(lambda s: path([(0, 0, z1 - .06), (s * .12, 0, z1 + .0), (s * .17, 0, z1 + .14), (s * .11, 0, z1 + .30)], [.02, .02, .015, .001]), 'black', W, k=.006); [S.mir(lambda s: path([(s * .14, 0, z1 + .05 + .07 * j), (s * .22, 0, z1 + .09 + .08 * j), (s * (.24 - .02 * j), 0, z1 + .16 + .08 * j)], [.011, .008, .001]), 'black', W, k=.004) for j in range(2)]; gem(S, (0, 0, z1 + .13), .062, 'gv', (1, 1, 1.15)); halo(S, (0, 0, z1 + .13), .085, .006, 'gold', (pi / 2 + .35, 0, .3)); sk(S, (0, -.02, z1 - .01), .95); runes(S, -.5, .6, 12, 'gv', .016, .007)
def wand(S, i):
    gm = [None, 'gg', 'gb', 'gw', 'gy', 'gr', 'gv', 'gw'][i]; z1 = [.30, .32, .30, .34, .34, .36, .38, .40][i]
    if i == 0: S.add(disp(path([(0, 0, -.09), (.004, 0, .1), (0, 0, z1)], [.013, .010, .012]), lambda p: .002 * np.sin(p[..., 2] * 90)), 'bone', W, k=.003); S.mir(lambda s: ell((s * .013, 0, z1 + .008), (.017, .014, .018)), 'bone', W, k=.005); S.mir(lambda s: ell((s * .010, 0, -.095), (.014, .012, .014)), 'bone', W, k=.005); sk(S, (0, -.004, z1 + .035), .62); S.add(disp(rcone((0, 0, -.05), (0, 0, .05), .0145, .0145), lambda p: .0018 * np.sin(p[..., 2] * 520)), 'bleather', W, k=.002)
    elif i == 1:
        S.add(rcone((0, 0, -.10), (0, 0, z1 - .02), .012, .010), 'dwood', W, k=.003); pts = [(cos(t * 14) * .019, sin(t * 14) * .019, -.08 + t * (z1 + .06)) for t in np.linspace(0, 1, 30)]; S.add(disp(path(pts, [.004 + .005 * min(1, k / 8) for k in range(30)]), lambda p: .001 * np.sin(p[..., 2] * 700)), 'scaleg', W, k=.002); hd = V(*pts[-1]); S.add(path([hd, hd + V(.0, -.02, .03), V(0, -.05, z1 + .045)], [.010, .015, .009]), 'scaleg', W, k=.004); [gem(S, (s * .011, -.03, z1 + .045), .0055, 'gr') for s in (1, -1)]; gem(S, (0, .0, z1 + .012), .016, 'gg')
    else:
        m = [0, 0, 'wwood', 'silver', 'dwood', 'black', 'void', 'divine'][i]; tm = [0, 0, 'silver', 'silver', 'gold', 'bronze', 'black', 'gold'][i]; S.add(rcone((0, 0, -.10), (0, 0, z1), .013, .009), m, W, k=.003, d=lambda p: .0012 * np.sin(p[..., 2] * 90 + np.arctan2(p[..., 1], p[..., 0]) * 2)); S.add(ell((0, 0, -.105), .017), tm, W, k=.004); [band(S, z, .014, .004, tm) for z in (-.055, .055, z1 - .02)]
        if i == 2: [S.add(rbox((cos(a) * .012 * q, sin(a) * .012 * q, z1 + .035 + .01 * (1 - q)), (.009, .009, .04 - .012 * q), .002, (.2 * q * sin(a), -.2 * q * cos(a), .7 + a)), 'gb', W, k=.001) for q, a in ((0, 0), (1, .5), (1, 2.6), (1, 4.7))]
        elif i in (3, 5):
            S.add((lambda f: (lambda p: np.maximum(f[0][0](p), -f[1][0](p)), f[0][1], f[0][2]))((ell((0, 0, z1 + .055), (.058, .010, .058)), ell((.024, 0, z1 + .062), (.048, .05, .048)))), tm, W, k=.002); gem(S, (.018, 0, z1 + .058), .021, gm)
            if i == 5: [S.add(rcone((-.045 * cos(a), 0, z1 + .055 + .045 * sin(a)), (-.085 * cos(a), 0, z1 + .055 + .085 * sin(a)), .007, .001), tm, W, k=.002) for a in (-.7, 0, .7)]
        elif i == 4: [S.add(rcone((0, 0, z1 + .05), (cos(a) * .062, 0, z1 + .05 + sin(a) * .062), .013, .001), 'gold', W, k=.002) for a in np.arange(5) / 5 * T2 + pi / 2]; gem(S, (0, 0, z1 + .05), .02, 'gy'); [gem(S, (.03 * cos(j * 2.2), .03 * sin(j * 2.2), z1 - .03 - .035 * j), .0055, 'gy') for j in range(5)]
        elif i == 6: claws(S, z1 + .02, 5, .034, .10, .007, 'black', .5); gem(S, (0, 0, z1 + .055), .024, 'gv'); runes(S, .08, z1 - .03, 5, 'gv', .0115, .005)
        else: guard_ = [S.add(path([(0, 0, z1), (s * (.05 - .01 * j), 0, z1 + .02 + .015 * j), (s * (.085 - .014 * j), 0, z1 + .06 + .035 * j)], [.009, .007, .001]), 'gold', W, k=.003) for s in (1, -1) for j in range(3)]; gem(S, (0, 0, z1 + .055), .028, 'gw', (1, 1, 1.25)); halo(S, (0, 0, z1 + .055), .042, .004, 'gold'); runes(S, .08, z1 - .03, 5, 'gb', .0115, .005)
def scepter(S, i):
    m = ['wood', 'copper', 'silver', 'gold', 'holy', 'silver', 'gold', 'divine'][i]; z1 = [.34, .36, .38, .42, .44, .46, .48, .52][i]; tm = ['iron', 'bronze', 'silver', 'gold', 'gold', 'gold', 'silver', 'gold'][i]; S.add(rcone((0, 0, -.13), (0, 0, z1), .0125, .012), m, W, k=.003, d=(lambda p: .0014 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 6)) if i else wrinkle(.002, 40)); S.add(ell((0, 0, -.14), (.018, .018, .022)), tm, W, k=.004); [band(S, z, .0145, .0045, tm) for z in (-.07, .06, z1 - .05)]; S.add(disp(rcone((0, 0, -.06), (0, 0, .05), .0145, .0145), lambda p: .0016 * np.sin(p[..., 2] * 500)), 'leather' if i < 3 else 'white' if i in (4, 7) else 'crim', W, k=.002); c = z1 + .05
    if i == 0: S.add(ell((0, 0, z1 + .02), (.036, .036, .045)), 'wood', W, k=.008, d=wrinkle(.003, 40)); band(S, z1 + .02, .036, .005, 'iron')
    elif i == 1: S.add(ell((0, 0, z1 + .03), .036), 'copper', W, k=.006); [S.add(rbox((cos(a) * .036, sin(a) * .036, z1 + .03), (.014, .004, .038), .002, (0, 0, a)), 'copper', W, k=.003) for a in np.arange(6) / 6 * T2]
    elif i == 2: claws(S, z1 + .01, 4, .036, .10, .007, 'silver', .1); gem(S, (0, 0, z1 + .045), .024, 'gw')
    elif i == 3: S.add(rbox((0, 0, c + .02), (.013, .010, .085), .003), 'gold', W, k=.003); S.add(rbox((0, 0, c + .035), (.058, .010, .013), .003), 'gold', W, k=.003); [S.add(ell(q, .015), 'gold', W, k=.003) for q in ((.06, 0, c + .035), (-.06, 0, c + .035), (0, 0, c + .108))]; [gem(S, (0, s * .012, c + .035), .012, 'gr') for s in (1, -1)]
    elif i == 4: halo(S, (0, 0, c + .03), .062, .007, 'gold'); S.add(rbox((0, 0, c + .02), (.009, .007, .085), .002), 'holy', W, k=.003); S.add(rbox((0, 0, c + .03), (.062, .007, .009), .002), 'holy', W, k=.003); gem(S, (0, 0, c + .03), .020, 'gy'); [S.add(rcone((cos(a) * .065, 0, c + .03 + sin(a) * .065), (cos(a) * .092, 0, c + .03 + sin(a) * .092), .006, .001), 'gold', W, k=.002) for a in np.arange(8) / 8 * T2 + pi / 8]
    elif i == 5: [S.add(path([(0, 0, z1), (s * (.06 - .008 * j), 0, z1 + .02 + .016 * j), (s * (.12 - .018 * j), 0, z1 + .06 + .045 * j)], [.011, .010, .0012]), 'wwood' if 0 else 'holy', W, k=.003) for s in (1, -1) for j in range(4)]; gem(S, (0, 0, c + .015), .026, 'gw'); halo(S, (0, 0, c + .11), .03, .004, 'gold', (.3, 0, 0))
    elif i == 6: S.add(ell((0, 0, c), .042), 'gold', W, k=.004); band(S, c, .043, .006, 'silver'); S.add(torus((0, 0, c), .043, .005, (pi / 2, 0, 0)), 'silver', W, k=.002); S.add(rbox((0, 0, c + .085), (.009, .007, .042), .002), 'gold', W, k=.003); S.add(rbox((0, 0, c + .093), (.03, .007, .009), .002), 'gold', W, k=.003); [gem(S, (cos(a) * .042, sin(a) * .042, c + .018), .011, 'gb') for a in np.arange(4) / 4 * T2 + .78]
    else: halo(S, (0, 0, c + .06), .085, .007, 'gold'); [S.add(path([(s * .05, 0, z1 + .02), (s * (.12 - .01 * j), 0, z1 + .04 + .03 * j), (s * (.17 - .02 * j), 0, z1 + .11 + .055 * j)], [.010, .009, .001]), 'divine', W, k=.003) for s in (1, -1) for j in range(4)]; gem(S, (0, 0, c + .06), .038, 'gy', (1, .8, 1.2)); [S.add(rcone((cos(a) * .088, 0, c + .06 + sin(a) * .088), (cos(a) * .125, 0, c + .06 + sin(a) * .125), .007, .001), 'gold', W, k=.002) for a in np.linspace(.5, pi - .5, 5)]
def bow(S, i):
    H = [.46, .62, .52, .56, .66, .64, .66, .70, .76][i]; m = ['wood', 'wood', 'dwood', 'gwood', 'dwood', 'wwood', 'silver', 'holy', 'divine'][i]; tm = ['leather', 'leather', 'horn', 'bronze', 'dbone', 'silver', 'mith', 'gold', 'gold'][i]; r = .013 + .0006 * i; rc = i in (2, 3, 5, 6, 7, 8); ys = .15 if not rc else .13
    S.add(disp(rcone((0, 0, -.065), (0, 0, .065), r * 1.35, r * 1.35), lambda p: .002 * np.sin(p[..., 2] * 420)), 'bleather' if i > 4 else 'leather', W, k=.003)
    for q in (1, -1):
        P = [(0, 0, q * .05), (0, -.03, q * H * .3), (0, .01, q * H * .62), (0, .085, q * H * .87)] + ([(0, ys, q * H * .97), (0, ys - .05, q * H * 1.09)] if rc else [(0, ys, q * H)]); R = [r * 1.15, r * 1.3, r, r * .72] + ([r * .6, .003] if rc else [.004]); S.add(path(P, R), m, W, k=.006)
        if i >= 1: [S.add(torus((0, P[k][1], P[k][2]), R[k] * 1.12, .0042), tm, W, k=.002) for k in (1, 2)]
        if i == 2: S.add(path([(0, -.022, q * .08), (0, -.05, q * H * .3), (0, -.012, q * H * .6)], [.005, .008, .003]), 'horn', W, k=.004)
        if i == 4: [S.add(rcone((0, -.03 + .02 * j, q * H * (.3 + .16 * j)), (0, -.10 + .03 * j, q * H * (.38 + .17 * j)), .010, .001), 'dbone', W, k=.004) for j in range(3)]
        if i == 5: [S.add(ell((s * .014, -.02 + .03 * j, q * H * (.25 + .17 * j)), (.006, .012, .026), (q * .5, 0, 0)), 'moss', W, k=.002) for j in range(3) for s in (1, -1)]
        if i in (6, 7, 8): [S.add(path([(0, -.03, q * H * (.22 + .1 * j)), (0, -.09 - .015 * j, q * H * (.34 + .13 * j)), (0, -.08 - .01 * j, q * H * (.50 + .15 * j))], [.010, .008, .001]), tm, W, k=.004) for j in range(1 + (i > 6) + (i > 7))]
        if i in (6, 7, 8): gem(S, (0, -.034, q * H * .3), .013, ['gg', 'gy', 'gb'][i - 6], (1.3, .9, 1.4))
        if i == 3: S.add(ell((0, -.03, q * H * .3), (.016, .014, .03)), 'bronze', W, k=.004)
    S.mesh(m_lathe([(0, .0026), (1, .0026)], 4, (0, ys - .004, -H * .96), (0, ys - .004, H * .96)), 'gw' if i > 6 else 'string', W)
def xbow(S, i):
    m = ['wood', 'dwood', 'wood', 'iron', 'black', 'void', 'divine'][i]; pm = ['steel', 'iron', 'bronze', 'steel', 'mith', 'black', 'gold'][i]; L = [.42, .50, .46, .58, .52, .60, .64][i]; w = [.22, .27, .24, .32, .29, .34, .36][i]; S.add(rbox((0, .012, L / 2 - .19), (.018, .024, L / 2 + .05), .007), m, W, k=.005); S.add(path([(0, .0, -.17), (0, -.03, -.26), (0, -.035, -.33)], [.024, .026, .034]), m, W, k=.02); S.add(rcone((0, -.01, .0), (0, -.075, -.03), .014, .012), m, W, k=.008); S.add(path([(0, -.01, .03), (0, -.045, .05), (0, -.05, .015)], [.004] * 3), pm, W, k=.002); z = L - .19
    S.add(rbox((0, .03, z - .01), (.027, .022, .035), .006), pm, W, k=.004)
    for s in (1, -1): S.add(path([(0, .035, z), (s * w * .5, .037, z + .02), (s * w * .85, .037, z - .045), (s * w, .037, z - .12)], [.017, .015, .010, .005]), pm, W, k=.005); S.mesh(m_lathe([(0, .0024), (1, .0024)], 4, (s * w * .98, .042, z - .11), (0, .044, z - .20)), 'string', W)
    S.add(rcone((0, .043, z - .20), (0, .043, z + .07), .0045, .0045), 'wood' if i < 4 else 'silver', W, k=.001); S.add(rcone((0, .043, z + .06), (0, .043, z + .11), .010, .001), 'steel' if i < 4 else ['gb', 'gv', 'gy'][i - 4], W, k=.001); S.add(torus((0, .012, z + .055), .028, .005, (pi / 2, 0, 0)), pm, W, k=.003)
    if i in (2, 4): S.add(rbox((0, .075, z - .13), (.022, .032, .055), .006), m, W, k=.004); band_ = [S.add(rbox((0, .075, z - .13 + q * .045), (.025, .035, .006), .002), pm, W, k=.002) for q in (1, -1)]; S.add(path([(.024, .06, z - .13), (.055, .06, z - .13), (.055, .10, z - .16)], [.006, .006, .006]), pm, W, k=.003)
    if i in (3, 5, 6): [S.add(rbox((0, .012, q), (.023, .03, .012), .003), pm, W, k=.002) for q in (-.06, .08, .2)]
    if i >= 4: g_ = ['gb', 'gv', 'gy'][i - 4]; [gem(S, (s * .021, .012, .1), .012, g_, (.6, 1, 1.6)) for s in (1, -1)]; S.mir(lambda s: path([(s * w * .3, .037, z + .02), (s * w * .5, .037, z + .08), (s * w * .72, .037, z + .09)], [.010, .008, .001]), pm, W, k=.004)
    if i == 5: sk(S, (0, .045, z + .03), .7)
    if i == 6: S.mir(lambda s: path([(s * w * .55, .037, z + .01), (s * w * .85, .037, z + .06), (s * w * 1.1, .037, z + .05)], [.010, .008, .001]), pm, W, k=.004)
def orbx(S, i):
    g = ['glass', 'gv', 'gb', 'gy', 'gw', 'gv', 'gw'][i]; tm = ['iron', 'bronze', 'silver', 'gold', 'silver', 'black', 'gold'][i]; r = .055 + .003 * i; z = .15; S.add(rcone((0, 0, -.055), (0, 0, .06), .012, .014), 'bleather' if i > 1 else 'leather', W, k=.003, d=lambda p: .0016 * np.sin(p[..., 2] * 480)); S.add(ell((0, 0, -.06), .016), tm, W, k=.004); S.add(rcone((0, 0, .06), (0, 0, .09), .014, .034), tm, W, k=.006); gem(S, (0, 0, z), r, g); claws(S, .10, 3 if i < 2 else 4, r * 1.08, r * 1.55, .0065, tm, .72)
    if i in (2, 3, 4, 6): halo(S, (0, 0, z), r * 1.28, .0045, tm, (.45, .2, 0))
    if i in (3, 6): halo(S, (0, 0, z), r * 1.45, .004, 'gold', (1.2, .5, .4)); [gem(S, (cos(a) * r * 1.36, sin(a) * r * 1.2, z + sin(a) * r * .45), .010, 'gw') for a in np.arange(5) / 5 * T2]
    if i == 4: S.add((lambda a, b: (lambda p: np.maximum(a[0](p), -b[0](p)), a[1], a[2]))(ell((0, 0, z + .01), (r * 1.7, .008, r * 1.7)), ell((.02, 0, z + .02), (r * 1.5, .05, r * 1.5))), 'silver', W, k=.002)
    if i == 5: [S.add(path([(cos(a) * r, sin(a) * r, z - .02), (cos(a) * r * 1.5, sin(a) * r * 1.5, z + .03), (cos(a) * r * 1.35, sin(a) * r * 1.35, z + .11)], [.011, .008, .001]), 'black', W, k=.004) for a in np.arange(4) / 4 * T2 + .78]
    if i == 6: S.mir(lambda s: path([(s * .03, 0, .09), (s * .11, 0, .12), (s * .15, 0, .21), (s * .11, 0, .27)], [.010, .010, .007, .001]), 'gold', W, k=.004)
def quiver_(S, i):
    m = ['leather', 'leather', 'green', 'blue', 'bleather', 'white', 'violet'][i]; tm = ['leather', 'iron', 'bronze', 'silver', 'steel', 'gold', 'gold'][i]; fl = ['pale', 'pale', 'green', 'white', 'crim', 'white', 'gb'][i]; S.add(rcone((0, 0, -.24), (0, 0, .22), .045, .058), m, W, k=.006, d=wrinkle(.0025, 26)); S.add(ell((0, 0, .235), (.050, .050, .03)), 'dark', W, k=.002, sub=True); [S.add(torus((0, 0, z), r, .0075, None, (1, 1, 1.4)), tm, W, k=.003) for z, r in ((-.21, .047), (.0, .053), (.205, .058))]; S.add(ell((0, 0, -.245), (.043, .043, .02)), tm, W, k=.005); S.add(path([(0, -.055, .18), (0, -.085, .0), (0, -.052, -.18)], [.010, .010, .010]), 'leather', W, k=.004)
    R = np.random.default_rng(4)
    for k in range(8): a = k * 2.4; x, y = cos(a) * .008 * (k ** .5 + 1), sin(a) * .008 * (k ** .5 + 1) * 1.6; h = .30 + .05 * R.random(); S.mesh(m_lathe([(0, .0042), (1, .0042)], 5, (x, y, .05), (x * 1.5, y * 1.5, h + .05)), 'wood' if i < 4 else 'black', W); [S.add(rbox((x * 1.5, y * 1.5, h), (.0175, .0022, .034), .001, (0, 0, a + q)), fl, W, k=.001) for q in (0, pi / 2)]
    if i >= 2: g_ = ['gg', 'gb', 'gr', 'gy', 'gv'][i - 2]; [gem(S, (s * .054, 0, .10), .014, g_, (.7, 1, 1.4)) for s in (1, -1)]; gem(S, (0, .056, .10), .014, g_, (1, .7, 1.4))
    if i >= 5: [S.add(path([(s * .05, .02, .12), (s * .09, .02, .17), (s * .10, .02, .26)], [.009, .007, .001]), 'gold', W, k=.004) for s in (1, -1)]
SH = {0: ('round', .165, 'wood', 'iron'), 1: ('round', .235, 'wood', 'iron'), 2: ('kite', .20, 'steel', 'bronze'), 3: ('tower', .22, 'iron', 'steel'), 4: ('kite', .235, 'steel', 'gold'), 5: ('kite', .24, 'scale', 'dbone'), 6: ('kite', .25, 'holy', 'gold'), 7: ('round', .28, 'divine', 'gold')}
def shieldx(S, i):
    k, w, m, tm = SH[i]; hh = {'round': (w, w), 'kite': (w * 1.45, w * 1.95), 'tower': (w * 1.65, w * 1.6)}[k]; cv = {'round': 1.1, 'kite': 1.0, 'tower': 1.4}[k]
    def W_(z):
        if k == 'round': return np.sqrt(np.maximum(w * w - z * z, 0))
        t = np.clip(-(z - hh[0] * .1) / (hh[1] + hh[0] * .1), 0, 1)
        return w * (1 - t ** 1.9) if k == 'kite' else w * (1 - .35 * t ** 4)
    def dd(p, off):   # 縁までの距離と面からの距離
        x, y, z = p[..., 0], p[..., 1], p[..., 2]; yy = y - cv * x * x - (cv * z * z * .6 if k == 'round' else .12 * z * z); e = (np.hypot(x, z) - w) if k == 'round' else np.maximum((np.abs(x) - W_(z)) * .82, np.maximum(z - hh[0] + .55 * np.abs(x) * (k == 'kite') * .6, -hh[1] - z)); return yy, e + off
    lo, hi = V(-w - .05, -.12, -hh[1] - .05), V(w + .05, .22, hh[0] + .05)
    def body_(p): yy, e = dd(p, 0); return np.maximum(np.abs(yy) - .010, e)
    def rim(p): yy, e = dd(p, .006); return np.hypot(yy * .85, e) - .0135
    dp = (lambda p: plankd(.055, .005, 0)(p)) if m == 'wood' else (lambda p: .005 * (np.maximum(np.abs(np.sin(p[..., 2] * 62 + (np.floor(p[..., 0] / .045) % 2) * pi / 2)), .2))) if m == 'scale' else lumpy(.003, 12)
    S.add((body_, lo, hi), m, W, k=.003, d=dp); S.add((rim, lo, hi), tm, W, k=.003)
    if k == 'round': S.add(ell((0, -.008, 0), (.05 + .02 * (i == 7), .035, .05 + .02 * (i == 7))), tm, W, k=.006); [S.add(ell((cos(a) * w * .8, cv * (w * .8) ** 2 * (cos(a) ** 2 + .6 * sin(a) ** 2) - .012, sin(a) * w * .8), .010), tm, W, k=.002) for a in np.arange(8 + 4 * (i > 0)) / (8 + 4 * (i > 0)) * T2]
    if i == 1: [S.add(path([(cos(a) * .05, -.008, sin(a) * .05), (cos(a) * w * .5, cv * (w * .5) ** 2 * .8 - .010, sin(a) * w * .5), (cos(a) * w * .95, cv * (w * .95) ** 2 * (cos(a) ** 2 + .6 * sin(a) ** 2) - .010, sin(a) * w * .95)], [.011, .009, .009]), tm, W, k=.003) for a in np.arange(4) / 4 * T2 + .78]
    if i == 2: S.add(path([(0, -.004, hh[0] * .92), (0, -.016, 0), (0, .02, -hh[1] * .92)], [.010, .016, .008]), tm, W, k=.004); S.add(path([(-w * .9, cv * w * w * .81 - .006, .05), (0, -.014, .05), (w * .9, cv * w * w * .81 - .006, .05)], [.009, .014, .009]), tm, W, k=.004); S.add(ell((0, -.012, .05), (.035, .025, .035)), tm, W, k=.004)
    if i == 3: [S.add(path([(-w * .92, cv * w * w * .85 + .12 * z * z - .008, z), (0, .12 * z * z - .012, z), (w * .92, cv * w * w * .85 + .12 * z * z - .008, z)], [.012, .012, .012]), tm, W, k=.003) for z in (.2, -.02, -.24)]; [S.add(ell((x, cv * x * x + .12 * z * z - .018, z), .013), tm, W, k=.002) for z in (.2, -.02, -.24) for x in (-w * .7, 0, w * .7)]
    if i in (4, 6):   # 獅子・十字の紋章
        if i == 4: S.add(ell((0, -.016, .06), (.05, .04, .055)), tm, W, k=.01); S.add(ell((0, -.045, .04), (.028, .03, .024)), tm, W, k=.01); [S.add(path([(cos(a) * .04, -.018, .06 + sin(a) * .045), (cos(a) * .095, cv * (.095 * cos(a)) ** 2 - .014, .06 + sin(a) * .105)], [.016, .004]), tm, W, k=.006) for a in np.arange(13) / 13 * T2]; [gem(S, (s * .019, -.05, .073), .007, 'gr') for s in (1, -1)]
        else: S.add(path([(0, .0, .28), (0, -.018, 0), (0, .02, -.36)], [.016, .022, .010]), tm, W, k=.004); S.add(path([(-w * .8, cv * w * w * .64 - .012, .07), (0, -.018, .07), (w * .8, cv * w * w * .64 - .012, .07)], [.014, .022, .014]), tm, W, k=.004); gem(S, (0, -.036, .07), .034, 'gy', (1, .6, 1)); halo(S, (0, -.008, .07), .085, .008, tm); [S.add(rcone((cos(a) * .06, -.008, .07 + sin(a) * .06), (cos(a) * .13, cv * (.13 * cos(a)) ** 2 - .010, .07 + sin(a) * .13), .010, .001), tm, W, k=.003) for a in np.arange(4) / 4 * T2 + .78]
    if i == 5: [S.add(path([(s * .05, -.014, .10 - .13 * j), (s * .13, cv * .0169 - .025, .15 - .13 * j), (s * .20, cv * .04 - .05, .23 - .13 * j)], [.018, .013, .001]), 'dbone', W, k=.005) for s in (1, -1) for j in range(3)]; S.add(path([(0, 0, .26), (0, -.022, .05), (0, .01, -.4)], [.012, .02, .006]), 'dbone', W, k=.005); [gem(S, (s * .045, -.012, .05), .017, 'gy', (1.3, .7, .8)) for s in (1, -1)]
    if i == 7: halo(S, (0, .03, 0), .15, .009, 'gold'); sk(S, (0, -.035, 0), 1.35, 'gold'); [S.add(path([(cos(a) * .06, -.012, sin(a) * .06), (cos(a + .3) * .10, .0, sin(a + .3) * .10), (cos(a) * .135, .008, sin(a) * .135)], [.010, .008, .003]), 'gold', W, k=.004) for a in np.arange(10) / 10 * T2]; [gem(S, (cos(a) * .215, cv * .046 * (cos(a) ** 2 + .6 * sin(a) ** 2) - .012, sin(a) * .215), .016, 'gb', (1, .7, 1)) for a in np.arange(8) / 8 * T2 + .39]
def ring(S, i):
    m = ['iron', 'copper', 'silver', 'gold', 'silver', 'gold', 'gold', 'silver', 'black'][i]; S.add(torus((0, 0, 0), .10, .017, (pi / 2, 0, 0), (1, 1, 1.5)), m, W, k=.004); g = {4: 'gb', 5: 'gr', 6: 'gg', 7: 'gw', 8: 'gy'}.get(i)
    if i in (1, 2, 3): [S.add(ell((cos(a) * .115, 0, sin(a) * .115), (.012, .018, .012), (0, -a, 0)), m, W, k=.004) for a in np.arange(12) / 12 * T2]
    if i == 3: S.add(ell((0, 0, .118), (.035, .028, .014)), m, W, k=.006)
    if g:
        S.add(ell((0, 0, .115), (.045, .034, .022)), m, W, k=.008); gem(S, (0, 0, .142), .036, g, (1.1, .9, .75)); [S.add(path([(x * .03, y * .025, .115), (x * .037, y * .028, .14), (x * .024, y * .018, .163)], [.007, .006, .003]), m, W, k=.003) for x in (1, -1) for y in (1, -1)]
        if i in (6, 8): S.mir(lambda s: path([(s * .10, 0, .05), (s * .075, -.0, .10), (s * .045, 0, .125)], [.016, .013, .006]), m if i == 6 else 'scale', W, k=.004)
        if i == 7: [gem(S, (s * .062, 0, .098), .012, 'gw') for s in (1, -1)]
        if i == 8: gem(S, (0, -.006, .162), .020, 'dark', (.28, 1.2, .5)); S.add(torus((0, 0, 0), .10, .019, (pi / 2, 0, 0), (1, 1, 1.4)), 'scale', W, k=.002, d=lambda p: .003 * np.sin(np.arctan2(p[..., 2], p[..., 0]) * 40))
def amulet(S, i):
    m = ['leather', 'leather', 'silver', 'gold', 'leather', 'silver', 'silver', 'gold', 'gwood'][i]; n = 30
    for k in range(n):
        a = -pi / 2 + .16 + (T2 - .32) * k / (n - 1); p = (cos(a) * .115, 0, .06 + sin(a) * .15)
        if m == 'leather' or m == 'gwood': S.add(ell(p, .0085 if k % 5 else .012), 'leather' if m == 'leather' and k % 5 else 'gwood' if m == 'gwood' else 'bone', W, k=.012)
        else: S.add(torus(p, .013, .004, (pi / 2 * (k % 2), a + pi / 2, 0)), m, W, k=.0008)
    c = V(0, -.004, -.115)
    if i == 0: S.add(ell(c, (.028, .016, .034)), 'stone', W, k=.006)
    elif i == 1: S.add(ell(c, (.042, .012, .042)), 'wood', W, k=.004); S.add(torus(c, .042, .006, (pi / 2, 0, 0)), 'wood', W, k=.002); S.add(path([c + V(0, -.012, -.025), c + V(0, -.014, .025)], [.004, .004]), 'dark', W, k=.001); S.add(path([c + V(-.018, -.012, .012), c + V(0, -.014, -.004), c + V(.018, -.012, .012)], [.004] * 3), 'dark', W, k=.001)
    elif i == 2: S.add(rbox(c, (.010, .007, .05), .003), 'silver', W, k=.003); S.add(rbox(c + V(0, 0, .014), (.034, .007, .010), .003), 'silver', W, k=.003); gem(S, c + V(0, -.008, .014), .010, 'gw')
    elif i == 3: S.add(ell(c, (.045, .010, .045)), 'gold', W, k=.004); S.add(torus(c, .044, .006, (pi / 2, 0, 0)), 'gold', W, k=.002); gem(S, c + V(0, -.010, 0), .020, 'gr', (1, .6, 1)); [S.add(ell(c + V(cos(a) * .031, -.009, sin(a) * .031), .005), 'gold', W, k=.001) for a in np.arange(10) / 10 * T2]
    elif i == 4: [S.add(path([c + V(x * .03, 0, .05 - abs(x) * .012), c + V(x * .034, -.004, .0), c + V(x * .03 - .012, -.004, -.05 + abs(x) * .02)], [.013, .010, .001]), 'dbone', W, k=.004) for x in (-1.4, 0, 1.4)]; [S.add(torus(c + V(x * .03, 0, .047 - abs(x) * .012), .012, .004), 'bronze', W, k=.002) for x in (-1.4, 0, 1.4)]
    elif i == 5: [S.add(rcone(c, c + V(cos(a) * (.058 if k % 2 == 0 else .036), 0, sin(a) * (.058 if k % 2 == 0 else .036)), .013, .001), 'silver', W, k=.002) for k, a in enumerate(np.arange(10) / 10 * T2 + pi / 2)]; gem(S, c + V(0, -.008, 0), .017, 'gb')
    elif i == 6: S.add((lambda a, b: (lambda p: np.maximum(a[0](p), -b[0](p)), a[1], a[2]))(ell(c, (.052, .010, .052)), ell(c + V(.016, 0, .012), (.044, .05, .044))), 'silver', W, k=.002); gem(S, c + V(.012, -.002, -.006), .020, 'gw', (.85, .85, 1.35))
    elif i == 7: S.add(torus(c, .044, .009, (pi / 2, 0, 0)), 'scale', W, k=.003, d=lambda p: .002 * np.sin(np.arctan2(p[..., 2] + .115, p[..., 0]) * 26)); S.add(path([c + V(.03, -.006, .035), c + V(.048, -.012, .05), c + V(.062, -.012, .044)], [.013, .012, .005]), 'scale', W, k=.004); gem(S, c, .030, 'gy', (1, .7, 1)); gem(S, c + V(0, -.018, 0), .017, 'dark', (.3, .4, 1.2))
    else: gem(S, c, .030, 'gg', (.9, .7, 1.35)); [S.add(path([c + V(s * .008, 0, .055), c + V(s * .042, 0, .025), c + V(s * .036, 0, -.03), c + V(0, 0, -.055)], [.007, .007, .006, .003]), 'gwood', W, k=.004) for s in (1, -1)]; [S.add(ell(c + V(s * (.045 + .008 * k), -.002, .035 - .028 * k), (.015, .005, .008), (0, s * (.5 + .3 * k), 0)), 'moss', W, k=.002) for s in (1, -1) for k in range(3)]
def scroll(S, i):
    S.add(disp(rcone((0, 0, -.13), (0, 0, .13), .040, .040), lambda p: .002 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 3 + np.hypot(p[..., 0], p[..., 1]) * 400)), 'wrap', W, k=.002); S.add(rbox((.035, -.030, 0), (.012, .003, .128), .002, (0, 0, -.5)), 'wrap', W, k=.004)
    for q in (1, -1): S.add(rcone((0, 0, q * .12), (0, 0, q * .175), .014, .014), 'dwood', W, k=.002); S.add(ell((0, 0, q * .185), (.022, .022, .018)), 'gold', W, k=.003); S.add(torus((0, 0, q * .128), .034, .006), 'gold', W, k=.002)
    S.add(torus((0, 0, 0), .043, .008, None, (1, 1, 1.6)), 'crim', W, k=.002); S.add(ell((0, -.048, 0), (.020, .010, .020)), 'gb', W, k=.001)
FN_X = {'scroll': scroll}
# ================================================= 絵(アイコン)
def icon_cb(name, view):
    """view: dir=見る向き, roll=画面の傾き, z0=下を切る高さ, pad=余白"""
    def cb(objs, mat, H):
        sc_ = bpy.context.scene; nt = H['nt']; L = H['L']; bs = H['bs']; L(H['col'], bs.inputs['Base Color']); sp = nt.nodes.new('ShaderNodeSeparateColor'); L(H['orm'], sp.inputs[0]); L(sp.outputs[1], bs.inputs['Roughness']); mm = nt.nodes.new('ShaderNodeMath'); mm.operation = 'MULTIPLY'; mm.inputs[1].default_value = .92; L(sp.outputs[2], mm.inputs[0]); L(mm.outputs[0], bs.inputs['Metallic'])
        L(H['col'], bs.inputs['Emission Color']); me = nt.nodes.new('ShaderNodeMath'); me.operation = 'MULTIPLY'; me.inputs[1].default_value = .55; L(sp.outputs[0], me.inputs[0]); L(me.outputs[0], bs.inputs['Emission Strength']); bs.inputs['Coat Weight'].default_value = .0; L(bs.outputs[0], H['out'].inputs[0])
        co_ = lambda o: (lambda b: (o.data.vertices.foreach_get('co', b), b.reshape(-1, 3)[::max(1, len(o.data.vertices) // 6000)])[1])(np.empty(len(o.data.vertices) * 3, np.float32)); pts = np.concatenate([co_(o) for o in objs]); pts = pts[pts[:, 2] >= view.get('z0', -9)]; pts = pts[pts[:, 0] * view.get('side', 0) >= 0]
        d = Vector(view.get('dir', (.25, -1, .15))).normalized(); q = d.to_track_quat('Z', 'Y') @ Matrix.Rotation(view.get('roll', 0), 3, 'Z').to_quaternion(); R = np.array(q.to_matrix()); uv = pts @ R; lo, hi = uv.min(0), uv.max(0); c = (lo + hi) / 2; s = max(hi[0] - lo[0], hi[1] - lo[1]) * view.get('pad', 1.10)
        if 'box' in view: c = np.append(np.array(view['box'][0]) @ R, 0)[:3]; s = view['box'][1]
        extra = []; cd = bpy.data.cameras.new('ic'); cd.type = 'ORTHO'; cd.ortho_scale = s; cd.clip_end = 50; co = bpy.data.objects.new('ic', cd); bpy.context.collection.objects.link(co); co.location = Vector(R @ np.array([c[0], c[1], hi[2] + 4])); co.rotation_euler = q.to_euler(); sc_.camera = co; extra.append(co)
        ctr = Vector(R @ c)
        for (lx, ly, lz), e, col, sz in view.get('lights') or (((-1.3, 1.6, 2.2), 62, (1, .90, .74), 1.5), ((2.0, .2, 1.2), 24, (.62, .76, 1), 1.8), ((.2, -1.6, 1.4), 12, (1, .62, .38), 1.6), ((.8, 1.6, -1.6), 40, (.75, .85, 1), 1.0)):
            l = bpy.data.lights.new('l', 'AREA'); l.energy = e * s * s; l.color = col; l.size = sz * s; o = bpy.data.objects.new('l', l); o.location = ctr + Vector(R @ np.array([lx, ly, lz])) * s; o.rotation_euler = (ctr - o.location).to_track_quat('-Z', 'Y').to_euler(); bpy.context.collection.objects.link(o); extra.append(o)
        w = sc_.world; w.use_nodes = True; bg = next((n for n in w.node_tree.nodes if n.type == 'BACKGROUND'), None) or w.node_tree.nodes.new('ShaderNodeBackground')
        if not bg.inputs[0].links: g = w.node_tree.nodes.new('ShaderNodeTexGradient'); g.gradient_type = 'EASING'; tc = w.node_tree.nodes.new('ShaderNodeTexCoord'); mp = w.node_tree.nodes.new('ShaderNodeMapping'); mp.inputs['Rotation'].default_value = (0, 1.2, .6); w.node_tree.links.new(tc.outputs['Generated'], mp.inputs[0]); w.node_tree.links.new(mp.outputs[0], g.inputs[0]); cr = w.node_tree.nodes.new('ShaderNodeValToRGB'); cr.color_ramp.elements[0].color = (.05, .055, .07, 1); cr.color_ramp.elements[1].color = (.75, .72, .66, 1); w.node_tree.links.new(g.outputs[0], cr.inputs[0]); w.node_tree.links.new(cr.outputs[0], bg.inputs[0])
        ow = next((n for n in w.node_tree.nodes if n.type == 'OUTPUT_WORLD'), None) or w.node_tree.nodes.new('ShaderNodeOutputWorld'); w.node_tree.links.new(bg.outputs[0], ow.inputs[0]); bg.inputs[1].default_value = view.get('amb', .85)
        hid = [o for o in bpy.data.objects if o.type == 'MESH' and o not in objs]
        for o in hid: o.hide_render = True
        r = sc_.render; r.film_transparent = True; r.resolution_x = r.resolution_y = view.get('res', 256); r.image_settings.file_format = 'PNG'; r.image_settings.color_mode = 'RGBA'; sc_.cycles.samples = 40; sc_.cycles.use_denoising = True; sc_.view_settings.view_transform = 'AgX'; sc_.view_settings.look = 'AgX - Medium High Contrast'; sc_.view_settings.exposure = -.15; r.filepath = '%s/%s.png' % (ICO, name); os.makedirs(ICO, exist_ok=True); bpy.ops.render.render(write_still=True)
        for o in extra: bpy.data.objects.remove(o)
        for o in hid: o.hide_render = False
        sc_.view_settings.view_transform = 'Standard'; sc_.view_settings.look = 'None'; sc_.view_settings.exposure = 0
        bs.inputs['Coat Weight'].default_value = 0
    return cb
DIAG = dict(dir=(.22, -1, .10), roll=.72)
VW = {'dagger': DIAG, 'sword': DIAG, 'axe': dict(dir=(.25, -1, .12), roll=.62), 'mace': dict(dir=(.3, -1, .2), roll=.62), 'staff': dict(dir=(.2, -1, .15), roll=.55, z0=.12), 'wand': DIAG, 'scepter': dict(dir=(.2, -1, .15), roll=.62), 'bow': dict(dir=(-1, -.25, .1), roll=.55), 'xbow': dict(dir=(.45, 1, -.25), roll=-2.4), 'orb': dict(dir=(.25, -1, .25), roll=.12), 'quiver': dict(dir=(.35, -1, .30), roll=.45), 'shield': dict(dir=(.35, -1, .12), roll=.0), 'ring': dict(dir=(.55, -1, .45), roll=.15), 'amulet': dict(dir=(.12, -1, .08), roll=0)}
FN = {'dagger': dagger, 'sword': sword, 'axe': axe, 'mace': mace, 'staff': staff, 'wand': wand, 'scepter': scepter, 'bow': bow, 'xbow': xbow, 'orb': orbx, 'quiver': quiver_, 'shield': shieldx, 'ring': ring, 'amulet': amulet}
FN.update(FN_X); VW['scroll'] = dict(dir=(.25, -1, .25), roll=.7)
CNT = {'dagger': 9, 'sword': 11, 'axe': 8, 'mace': 9, 'staff': 9, 'wand': 8, 'scepter': 8, 'bow': 9, 'xbow': 7, 'shield': 8, 'orb': 7, 'quiver': 7, 'ring': 9, 'amulet': 9}
FINE = {'scroll': .003, 'dagger': .0032, 'wand': .0032, 'scepter': .0042, 'ring': .0028, 'amulet': .0030, 'orb': .0034, 'quiver': .0045, 'shield': .0055, 'staff': .0050, 'bow': .0045, 'xbow': .0045, 'mace': .0045, 'sword': .0045, 'axe': .0045}
def item(t, i):
    nm = 'g_%s%d' % (t, i); reset(); r = np.random.default_rng(zlib.crc32(nm.encode())); sc.RNG = hum.RNG = r; S = new(FINE[t], i); FN[t](S, i); S.icon = icon_cb(nm, VW[t])
    if t in ('ring', 'amulet', 'scroll') or os.environ.get('ICO'):
        class Stop(Exception): pass
        f = S.icon
        def g(*a): f(*a); raise Stop
        S.icon = g
        try: finish(S, nm, '/tmp/gx', 600, 64, blood=0, ground=0, dirt=.35, seed=i)
        except Stop: print('ICON', nm, flush=True)
        return
    finish(S, nm, OUT, {'shield': 3000, 'orb': 2400, 'quiver': 2600}.get(t, 2800), 512, blood=0, ground=0, dirt=.38, seed=i)
def sheet(names, out, w=128, cols=12):
    from PIL import Image
    import math as m_; W_ = Image.new('RGB', (w * cols, w * m_.ceil(len(names) / cols)), (26, 21, 18))
    for k, n in enumerate(names):
        p = '%s/%s.png' % (ICO, n)
        if os.path.exists(p): a = Image.open(p).convert('RGBA').resize((w, w), Image.LANCZOS); W_.paste(a, (k % cols * w, k // cols * w), a)
    W_.save(out)
# ================================================= 身につける物
def BN(): return bones(1, 1, 1, 1, 1, (cape_bones,))
HS = 1.1
def bnew(h, seed): S = Sculpt(BN(), h, soft(GM), seed); S.hs = HS; S.ao = .14; S.bd = .35; return S
def lamel(row=.030, col=.030, dep=.006):   # うろこ・小札
    def f(p):
        z = p[..., 2] / row; r_ = np.floor(z); th = np.arctan2(p[..., 1], p[..., 0]) * np.hypot(p[..., 0], p[..., 1]) / col; u = (th + .5 * (r_ % 2)) % 1 - .5; return dep * (1 - (z - r_)) - dep * 1.4 * np.clip(np.abs(u) * 2 + (1 - (z - r_)) * .5 - .85, 0, 1)
    return f
mailp = lambda p: .0022 * np.sin(p[..., 2] * 420) * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 70)
cl = lambda p: .005 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 9 + fbm(p, 6, 2) * 6)
def Hf(S, k=1.0): c = _hc(S); return (lambda x, y, z: tuple(c + V(x, y, z) * k)), (lambda *a: tuple(np.array(a) * k)), c
def shellhead(S, m, k=1.0, face=True, neck=True, d=None, open_=.0):
    """頭をおおう殻。face=顔を開ける"""
    f, r, c = Hf(S, k); S.add(ell(f(0, .012, .032), r(.102, .122, .118)), m, 'head', k=.01, d=d)
    if neck: S.add(rcone(f(0, .02, .0), f(0, .035, -.10), .102 * k, .106 * k), m, 'head', k=.02, d=d)
    if face: S.add(rbox(f(0, -.115, -.045 + open_), r(.056, .085, .085), .03), 'dark', 'head', k=.008, sub=True)
    S.add(ell(f(0, .012, -.02), r(.088, .102, .12)), 'dark', 'head', k=.003, sub=True)
    S.add(rcone(f(0, .02, -.05), f(0, .03, -.2), .088 * k, .094 * k), 'dark', 'head', k=.003, sub=True)
def rim(S, m, z, R, t=.009, sy=1.19, y=.012, rot=None, k=1.0): f, r, c = Hf(S, k); S.add(torus(f(0, y, z), R * k, t, rot, (1, sy, 1)), m, 'head', k=.003)
KEEP = {0: 1, 1: 0, 3: 1, 6: 1, 7: 1, 11: 1}   # 髪を残す兜
def helmx(S, i):
    f, r, c = Hf(S); hd = 'head'; A = lambda *a, **k: S.add(*a, **k)
    if i == 0: shellhead(S, 'leather', 1.04, True, False, wrinkle(.003, 22), .02); [A(path([f(0, -.12, .06), f(0, -.08, .135), f(0, .02, .162), f(0, .12, .10), f(0, .142, .02)], [.006] * 5), 'leather', hd, k=.004)]; rim(S, 'leather', .035, .106, .010); S.mir(lambda s: rbox(f(s * .098, -.02, -.045), r(.010, .032, .055), .008, (0, s * .1, 0)), 'leather', hd, k=.008); [A(ell(f(cos(a) * .113, .012 + sin(a) * .134, .036), .0065), 'iron', hd, k=.001) for a in np.arange(14) / 14 * T2]
    elif i == 1: hood_(S, 'cloth')
    elif i == 2: shellhead(S, 'iron', 1.03, True, True, lumpy(.002, 14)); rim(S, 'steel', .045, .108, .010); A(rbox(f(0, -.126, .005), r(.011, .008, .048), .004), 'steel', hd, k=.003); A(path([f(0, -.115, .06), f(0, -.07, .142), f(0, .03, .168), f(0, .13, .08)], [.009, .010, .010, .008]), 'steel', hd, k=.004)
    elif i == 3:   # つば広のとんがり帽子
        d = lambda p: .006 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 5 + p[..., 2] * 20); A(ell(f(0, .01, .072), r(.225, .235, .014)), 'blue', hd, k=.02, d=lumpy(.012, 6)); A(path([f(0, .01, .07), f(0, .015, .16), f(.01, .05, .27), f(.03, .11, .36), f(.05, .19, .39)], [.108, .088, .056, .030, .006]), 'blue', hd, k=.02, d=d); A(torus(f(0, .01, .095), .108, .013, None, (1, 1.06, 1.3)), 'gold', hd, k=.003); A(rbox(f(0, -.112, .098), r(.022, .010, .020), .004), 'gold', hd, k=.002); A(ell(f(0, -.122, .098), (.011, .007, .012)), 'gb', hd, k=.001); A(ell(f(0, .012, .01), r(.092, .108, .072)), 'dark', hd, k=.003, sub=True)
    elif i == 4: shellhead(S, 'steel', 1.03, False, True, lumpy(.002, 14)); A(rcone(f(0, .02, .10), f(0, .05, .20), .06, .006), 'steel', hd, k=.05); A(path([f(0, -.06, .012), f(0, -.15, -.02), f(0, -.175, -.035)], [.088, .050, .022]), 'steel', hd, k=.012); S.mir(lambda s: rbox(f(s * .036, -.135, .022), r(.030, .05, .0055), .003, (0, 0, s * .35)), 'dark', hd, k=.002, sub=True); [S.mir(lambda s: ell(f(s * (.026 + .012 * (j % 2)), -.15, -.028 - .012 * j), r(.0045, .05, .0045)), 'dark', hd, k=.001, sub=True) for j in range(4)]; S.mir(lambda s: ell(f(s * .102, -.01, .02), r(.014, .022, .022)), 'bronze', hd, k=.003); A(rcone(f(0, .02, -.08), f(0, .02, -.16), .108, .135), 'mail', 'neck', k=.01, d=mailp)
    elif i == 5: helm(S, 'great', 'steel', 1.06, 'dark'); A(rbox(f(0, -.115, -.02), r(.010, .014, .085), .004), 'gold', hd, k=.003); A(rbox(f(0, -.122, .036), r(.075, .012, .008), .003), 'gold', hd, k=.003); rim(S, 'gold', .10, .092, .007)
    elif i in (6, 7, 11):
        m, g, n, h_ = {6: ('silver', 'gb', 5, .05), 7: ('gold', 'gy', 8, .06), 11: ('gold', 'gv', 7, .10)}[i]; A(torus(f(0, .012, .058), .098, .011, None, (1, 1.18, 1.7)), m, hd, k=.003)
        for j in range(n): a = -pi / 2 + (j - (n - 1) / 2) * (.42 if i != 7 else .78); x, y = cos(a) * .1, sin(a) * .118 + .012; q = 1 - abs(j - (n - 1) / 2) / n * 1.1; A(rcone(f(x, y, .06), f(x * 1.10, y * 1.10, .065 + h_ * 1.7 * q), .012, .0015), m, hd, k=.005); (A(ell(f(x * 1.12, y * 1.12, .066), (.009, .009, .011)), g, hd, k=.001) if j % 2 == (n // 2) % 2 or i == 11 else None)
        if i == 7: A(torus(f(0, .10, .20), .085, .006, (pi / 2 - .25, 0, 0)), 'gold', hd, k=.002)
        if i == 11: S.mir(lambda s: path([f(s * .095, -.02, .06), f(s * .15, .02, .10), f(s * .16, .06, .19)], [.012, .010, .001]), 'gold', hd, k=.004); A(ell(f(0, -.125, .10), (.015, .010, .024)), 'gv', hd, k=.001)
    elif i in (8, 12):   # 面
        m, tm = ('black', 'crim') if i == 8 else ('crim', 'gold'); shellhead(S, 'black', 1.03, False, True, None); A(ell(f(0, -.055, -.02), r(.082, .078, .10)), m, hd, k=.008); S.mir(lambda s: path([f(s * .012, -.13, .034), f(s * .045, -.128, .055), f(s * .078, -.09, .066)], [.010, .012, .006]), tm if i == 8 else m, hd, k=.006); S.mir(lambda s: ell(f(s * .034, -.128, .018), r(.019, .03, .009), (0, s * .35, 0)), 'dark', hd, k=.003, sub=True); A(path([f(0, -.128, .03), f(0, -.158, -.012), f(0, -.142, -.022)], [.010, .014, .010]), m, hd, k=.008); A(ell(f(0, -.135, -.062), r(.042, .03, .017)), 'dark', hd, k=.003, sub=True)
        for j in range(6): x = -.034 + j * .0136; A(rcone(f(x, -.128 + abs(x) * .4, -.048), f(x, -.13 + abs(x) * .4, -.066 - .014 * (j in (1, 4))), .0055, .001), 'dbone', hd, k=.001)
        S.mir(lambda s: path([f(s * .05, -.05, .11), f(s * .085, -.075, .18), f(s * (.07 if i == 8 else .10), -.10, .26 if i == 8 else .30)], [.020, .015, .001]), 'dbone' if i == 12 else 'black', hd, k=.008)
        if i == 12: strands(S, 14, 1.12, .2, 'white'); S.mir(lambda s: ell(f(s * .034, -.112, .018), (.010, .006, .006)), 'gy', hd, k=.001)
        else: S.mir(lambda s: ell(f(s * .034, -.112, .018), (.010, .006, .006)), 'gr', hd, k=.001)
    elif i == 9: shellhead(S, 'black', 1.03, True, True); A(ell(f(0, .0, .085), r(.10, .125, .085)), 'dbone', hd, k=.01, d=wrinkle(.004, 24)); A(path([f(0, -.08, .10), f(0, -.18, .075), f(0, -.215, .055)], [.062, .038, .020]), 'dbone', hd, k=.02); S.mir(lambda s: ell(f(s * .046, -.125, .112), r(.018, .024, .014)), 'dark', hd, k=.004, sub=True); [S.mir(lambda s: rcone(f(s * (.035 + .008 * j), -.20 + .035 * j, .05), f(s * (.036 + .009 * j), -.205 + .035 * j, .008), .008, .001), 'teeth', hd, k=.002) for j in range(4)]; S.mir(lambda s: path([f(s * .065, .04, .13), f(s * .14, .10, .19), f(s * .16, .20, .18), f(s * .13, .27, .23)], [.026, .022, .014, .001]), 'dbone', hd, k=.01)
    elif i == 10: shellhead(S, 'scale', 1.04, False, True, lamel(.024, .024, .004)); A(path([f(0, -.05, .02), f(0, -.15, .0), f(0, -.19, -.03)], [.084, .050, .016]), 'black', hd, k=.014); S.mir(lambda s: rbox(f(s * .042, -.13, .028), r(.030, .045, .0065), .003, (0, s * -.25, s * .35)), 'gy', hd, k=.002, sub=True); S.mir(lambda s: path([f(s * .09, .0, .06), f(s * .155, .05, .12), f(s * .19, .13, .21)], [.024, .018, .001]), 'dbone', hd, k=.008); S.mir(lambda s: path([f(s * .098, .02, .01), f(s * .15, .09, .04), f(s * .165, .17, .09)], [.018, .013, .001]), 'dbone', hd, k=.008); [A(rcone(f(0, .0 + .045 * j, .15 - .02 * j), f(0, .05 + .05 * j, .23 - .03 * j), .016, .001), 'dbone', hd, k=.006) for j in range(4)]
    else: shellhead(S, 'divine', 1.04, True, True, None, -.012); rim(S, 'gold', .052, .110, .010); A(path([f(0, -.135, .03), f(0, -.12, .09), f(0, -.05, .165), f(0, .06, .17), f(0, .15, .08)], [.012, .016, .015, .014, .008]), 'gold', hd, k=.005); A(ell(f(0, -.134, .075), (.016, .010, .022)), 'gb', hd, k=.001); S.mir(lambda s: rbox(f(s * .066, -.095, -.055), r(.030, .014, .055), .008, (0, 0, s * .6)), 'divine', hd, k=.006); [S.mir(lambda s: path([f(s * .10, .0, .04), f(s * (.155 - .01 * j), .05 + .02 * j, .09 + .03 * j), f(s * (.18 - .02 * j), .13 + .02 * j, .17 + .055 * j)], [.014, .011, .001]), 'gold', hd, k=.004) for j in range(3)]
def hood_(S, m, peak=.4, sc_=1.06):
    f, r, c = Hf(S, sc_); d = lambda p: .005 * np.sin(p[..., 1] * 60 + fbm(p, 9, 2) * 7); S.add(ell(f(0, .018, .03), r(.112, .135, .13)), m, 'head', k=.03, d=d); S.add(path([f(0, .05, .11), f(0, .12, .13 + .05 * peak), f(0, .19 + .05 * peak, .08 + .08 * peak)], [.07 * sc_, .045 * sc_, .012 * sc_]), m, 'head', k=.03, d=d); nz = P_(S.B, 'neck')[2]
    S.add(rcone(f(0, .02, -.06), (0, .015, nz - .03), .1 * sc_, .165), m, 'neck', k=.05, d=d); S.add(torus(f(0, -.085, .005), .078 * sc_, .017 * sc_, (1.42, 0, 0), (1, 1.32, 1)), m, 'head', k=.02); S.add(ell(f(0, -.10, -.005), r(.074, .135, .100)), 'dark', 'head', k=.008, sub=True); S.add(ell(f(0, .01, .0), r(.090, .105, .115)), 'dark', 'head', k=.006, sub=True); S.add(rcone(f(0, .02, -.08), (0, .015, nz - .06), .075, .12), 'dark', 'neck', k=.004, sub=True)
AR = {0: ('cloth',), 1: ('robe', 'blue', 'silver'), 2: ('jerkin', 'leather'), 3: ('robe', 'white', 'gold'), 4: ('jerkin', 'green'), 5: ('mail', 'mail'), 6: ('robe', 'violet', 'gold'), 7: ('plate', 'steel'), 8: ('plate', 'holy'), 9: ('jerkin', 'dleather'), 10: ('plate', 'black'), 11: ('robe', 'crim', 'gold'), 12: ('plate', 'scale'), 13: ('robe', 'blue', 'gold'), 14: ('coat', 'bcloth'), 15: ('robe', 'white', 'gold'), 16: ('plate', 'divine')}
def torsoB(S, m, b=1.0, d=None, z1=0, low=.02): 
    hz, nz, tz = S.B['hips'][0][2], S.B['neck'][0][2], S.B['chest'][0][2]; S.add(ell((0, .0, tz + .09), (.186 * b, .142 * b, .195)), m, 'chest', k=.02, d=d); S.add(rcone((0, .008, tz + .03), (0, .01, hz + low), .152 * b, .152 * b), m, 'spine', k=.03, d=d)
def neckhole(S, r=.082):
    nz = S.B['neck'][0][2]; S.add(rcone((0, .008, nz - .05), (0, .0, nz + .12), r * .9, r * 1.15), 'dark', 'chest', k=.004, sub=True)
def sleeves(S, m, r0=.068, r1=.058, full=True, d=None, w1=.056, cut=.55):
    for n, s in (('L', 1), ('R', -1)):
        a, e, w = P_(S.B, 'arm_' + n), P_(S.B, 'fore_' + n), P_(S.B, 'hand_' + n); dd = d or (lambda p: .004 * np.sin(p[..., 2] * 70 + fbm(p, 8, 2) * 7))
        if full: S.add(rcone(a, e, r0, r1), m, 'arm_' + n, k=.035, d=dd); S.add(rcone(e, e * .06 + w * .94, r1, w1), m, 'fore_' + n, k=.025, d=dd)
        else: S.add(rcone(a, a * (1 - cut) + e * cut, r0, r1), m, 'arm_' + n, k=.035, d=dd)
def pauld(S, m, tm=None, n_=3, k_=1.0, sp=0, spm='iron', d=None):
    for n, s in (('L', 1), ('R', -1)):
        a = P_(S.B, 'arm_' + n)
        for i in range(n_): S.add(ell(a + V(s * (.014 + .024 * i), 0, .040 - .046 * i) * k_, ((.094 - .006 * i) * k_, (.098 - .006 * i) * k_, .050 * k_), (0, s * .55, 0)), m, 'arm_' + n, k=.004, d=d)
        if tm: S.add(torus(a + V(s * .066, 0, -.070) * k_, .083 * k_, .008, (0, s * .95, 0)), tm, 'arm_' + n, k=.003); S.add(ell(a + V(s * .03, -.085, .03) * k_, .016), tm, 'arm_' + n, k=.004)
        for i in range(sp): q = a + V(s * (.0 + .045 * i), 0, .075 - .022 * i) * k_; S.add(rcone(q, q + V(s * (.04 + .035 * i), (i - 1) * .03, .13 - .02 * i) * k_, .022 * k_, .001), spm, 'arm_' + n, k=.008)
def armor(S, i):
    q = AR[i]; k = q[0]; m = q[1] if len(q) > 1 else 'linen'; B = S.B; hz, nz, tz = B['hips'][0][2], B['neck'][0][2], B['chest'][0][2]
    if k == 'cloth': torsoB(S, 'linen', 1.0, cl); S.add(skirt(hz + .07, hz - .16, .152, .195, 8, .014, .05, 3, dy=.01), 'linen', 'hips', k=.02, w=leg_w(S, hz)); sleeves(S, 'linen', .070, .068, False); S.add(path([(0, -.143, nz - .06), (0, -.152, tz + .06)], [.008, .008]), 'leather', 'chest', k=.003); neckhole(S)
    elif k == 'robe':
        tm = q[2]; big = i in (6, 11, 13, 15); torsoB(S, m, 1.03, cl); S.add(skirt(hz + .07, .035, .156, .305 + .02 * big, 10, .020, .06, i, dy=.012), m, 'hips', k=.03, w=leg_w(S, hz)); neckhole(S)
        for n, s in (('L', 1), ('R', -1)):
            a, e, w = P_(B, 'arm_' + n), P_(B, 'fore_' + n), P_(B, 'hand_' + n); dd = lambda p: .005 * np.sin(p[..., 2] * 70 + fbm(p, 8, 2) * 7); u = (w - e) / np.linalg.norm(w - e); S.add(rcone(a, e, .076, .068), m, 'arm_' + n, k=.04, d=dd); S.add(rcone(e, w - u * .01, .066, .098), m, 'fore_' + n, k=.03, d=dd); S.add(torus(w - u * .012, .092, .010, tuple(Vector(u).to_track_quat('Z', 'Y').to_euler())), tm, 'fore_' + n, k=.004); S.add(rcone(w - u * .06, w + u * .10, .060, .086), 'dark', 'fore_' + n, k=.005, sub=True)
        S.add(rbox((0, -.150, tz + .02), (.050, .014, .18), .008), tm, 'chest', k=.008, d=lambda p: .003 * np.sin(p[..., 2] * 130) * np.sin(p[..., 0] * 130)); S.add(disp(rbox((0, -.185, hz - .20), (.062, .014, .30), .008, (-.18, 0, 0)), lambda p: .005 * np.sin(p[..., 2] * 90) * np.sin(p[..., 0] * 110)), tm if i in (3, 11) else ('white' if i == 13 else 'violet' if i == 1 else 'crim'), 'hips', k=.01, w=leg_w(S, hz)); S.add(torus((0, .012, .055), .300 + .02 * big, .011, None, (1, .85, 1.5)), tm, 'hips', k=.01, w=leg_w(S, hz))
        S.add(torus((0, .008, nz - .028), .108, .020, None, (1.15, 1, 1.1)), tm, 'chest', k=.006)
        if big: pauld(S, m if i != 15 else 'gold', tm, 2, .96); S.add(ell((0, -.168, tz + .13), (.022, .014, .028)), {6: 'gv', 11: 'gr', 13: 'gb', 15: 'gy'}[i], 'chest', k=.001)
        if i in (11, 13): S.mir(lambda s: path([(s * .10, .05, nz - .04), (s * .17, .07, nz + .06), (s * .19, .05, nz + .15)], [.026, .022, .004]), tm if i == 13 else m, 'chest', k=.012)
        if i == 15: S.mir(lambda s: path([(s * .09, -.13, nz - .08), (s * .10, -.165, tz), (s * .09, -.17, hz + .1)], [.018, .018, .018]), 'gold', 'chest', k=.004)
    elif k == 'jerkin':
        dl = i == 9; torsoB(S, m, 1.03, (lamel(.034, .036, .005) if dl else wrinkle(.003, 18)), low=.0); neckhole(S); sleeves(S, m if not dl else 'dleather', .072, .062, False, cut=.5)
        for j, a in enumerate((-2.25, -1.57, -.89, .3, 1.57, 2.84)): x, y = cos(a) * .165, sin(a) * .142; S.add(rbox((x * 1.05, y * 1.05, hz - .07), (.066, .012, .115), .01, (sin(a) * .16, cos(a) * .16, a + pi / 2)), m, 'hips', k=.008, w=leg_w(S, hz), d=wrinkle(.003, 18))
        if i == 2: [S.add(ell((x, -.148 + x * x * 1.4, z), .0085), 'iron', 'chest' if z > tz else 'spine', k=.001) for x in (-.09, -.045, .045, .09) for z in (tz + .16, tz + .10, tz + .04, tz - .02, tz - .08)]; pauld(S, 'leather', None, 1, .92, d=wrinkle(.003, 18))
        if i == 4: S.add(rcone((.14, -.10, tz + .2), (-.13, -.125, hz + .1), .016, .016), 'leather', 'chest', k=.003); S.add(rcone((-.14, -.10, tz + .2), (.13, -.125, hz + .1), .014, .014), 'leather', 'chest', k=.003); pauld(S, 'leather', 'bronze', 2, .90); S.add(ell((0, -.157, tz + .055), (.024, .012, .024)), 'bronze', 'chest', k=.003); S.mir(lambda s: rbox((s * .15, -.10, hz - .01), (.032, .024, .042), .008), 'leather', 'hips', k=.004)
        if dl: pauld(S, 'dleather', 'dbone', 3, .98, 2, 'dbone', lamel(.03, .03, .004)); [S.add(path([(s * .04, -.150, tz + .16 - .055 * j), (s * .11, -.142, tz + .18 - .055 * j)], [.010, .003]), 'dbone', 'chest', k=.004) for s in (1, -1) for j in range(4)]
    elif k == 'mail':
        torsoB(S, 'mail', 1.02, mailp, low=.0); S.add(skirt(hz + .07, hz - .24, .154, .205, 8, .010, .02, 2, dy=.01), 'mail', 'hips', k=.02, w=leg_w(S, hz), d=mailp); neckhole(S); sleeves(S, 'mail', .072, .062, True, mailp, .054); S.add(torus((0, .008, nz - .025), .104, .016, None, (1.12, 1, 1.1)), 'leather', 'chest', k=.004); S.add(torus((0, .01, hz - .225), .196, .009, None, (1, .85, 1.2)), 'leather', 'hips', k=.004, w=leg_w(S, hz)); S.mir(lambda s: rbox((s * .125, -.09, nz - .07), (.045, .035, .035), .012, (0, 0, s * .5)), 'iron', 'chest', k=.006)
    elif k == 'coat':
        torsoB(S, m, 1.04, cl); S.add(skirt(hz + .07, .16, .158, .275, 9, .022, .22, 5, dy=.012), m, 'hips', k=.03, w=leg_w(S, hz)); neckhole(S); sleeves(S, m, .074, .064, True, None, .066); pauld(S, 'bleather', 'void', 3, .95, 1, 'void'); S.mir(lambda s: path([(s * .10, .04, nz - .04), (s * .155, .05, nz + .05), (s * .16, .02, nz + .14)], [.028, .024, .005]), m, 'chest', k=.012); S.add(rcone((.14, -.10, tz + .2), (-.13, -.13, hz + .1), .015, .015), 'bleather', 'chest', k=.003); S.add(rcone((-.14, -.10, tz + .2), (.13, -.13, hz + .1), .015, .015), 'bleather', 'chest', k=.003); S.add(ell((0, -.165, tz + .055), (.020, .012, .026)), 'gv', 'chest', k=.001); S.add(ell((0, -.158, tz + .055), (.030, .012, .036)), 'void', 'chest', k=.003); [S.add(path([(x, -.16, hz + .02), (x * 1.3, -.2, hz - .2), (x * 1.4, -.22, hz - .44 - .1 * (abs(x) > .05))], [.02, .017, .002]), 'violet', 'hips', k=.006, w=leg_w(S, hz)) for x in (-.09, -.03, .04, .10)]
    else:
        tm = {7: None, 8: 'gold', 10: 'silver', 12: 'dbone', 16: 'gold'}[i]; dd = lamel(.036, .036, .006) if i == 12 else lumpy(.0025, 11); cz = tz + (nz - tz) * .42; A = lambda *a, **kw: S.add(*a, **kw)
        A(ell((0, 0, cz), (.198, .154, .185)), m, 'chest', k=.012, d=dd); A(path([(0, -.142, cz + .12), (0, -.166, cz), (0, -.136, cz - .14)], [.02, .03, .014]), m, 'chest', k=.035); A(rcone((0, .008, tz), (0, .01, hz + .06), .154, .150), 'mail', 'spine', k=.012, d=mailp); [A(torus((0, .006, tz - .015 - j * .045), .156 - .003 * j, .021, None, (1.02, .85, 1.35)), m, 'spine', k=.006) for j in range(4)]; A(torus((0, .006, nz - .018), .100, .022, None, (1.1, 1, 1.3)), tm or m, 'chest', k=.008); neckhole(S)
        for j, a in enumerate((-2.25, -1.57, -.89, .5, 1.57, 2.64)): x, y = cos(a) * .168, sin(a) * .142; [A(rbox((x * (1.06 + .03 * t), y * (1.06 + .03 * t), hz - .035 - .075 * t), (.064 + .004 * t, .012, .05), .008, (sin(a) * .16, cos(a) * .16, a + pi / 2)), m, 'hips', k=.004, d=dd, w=leg_w(S, hz)) for t in range(2)]
        sleeves(S, 'mail', .064, .054, True, mailp, .050); pauld(S, m, tm, 3, {7: 1.0, 8: 1.04, 10: 1.12, 12: 1.12, 16: 1.22}[i], {10: 2, 12: 3, 16: 0}.get(i, 0), 'black' if i == 10 else 'dbone', dd)
        for n, s in (('L', 1), ('R', -1)):
            a, e, h, kn = P_(B, 'arm_' + n), P_(B, 'fore_' + n), P_(B, 'thigh_' + n), P_(B, 'shin_' + n); A(rcone(a * .6 + e * .4, e * .96 + a * .04, .060, .054), m, 'arm_' + n, k=.008, d=dd); A(ell(e + V(s * .010, .012, 0), .057), m, 'fore_' + n, k=.008); A(rcone(h * .72 + kn * .28, kn + V(0, 0, .06), .098, .076), m, 'thigh_' + n, k=.008, d=dd)
            if i in (10, 12): A(rcone(e + V(s * .028, .03, 0), e + V(s * .06, .10, .02), .024, .001), tm, 'fore_' + n, k=.008)
            if i == 16: [A(path([a + V(s * .06, .02, .06), a + V(s * (.14 - .01 * j), .06, .10 + .035 * j), a + V(s * (.20 - .025 * j), .13, .17 + .07 * j)], [.018, .014, .001]), 'gold', 'arm_' + n, k=.005) for j in range(3)]
        if i == 8: A(rbox((0, -.172, cz + .02), (.011, .012, .085), .004), 'gold', 'chest', k=.003); A(rbox((0, -.170, cz + .045), (.055, .012, .011), .004), 'gold', 'chest', k=.003); A(disp(rbox((0, -.178, hz - .16), (.07, .010, .2), .006, (-.1, 0, 0)), cl), 'white', 'hips', k=.006, w=leg_w(S, hz))
        if i == 10: [S.mir(lambda s: path([(s * .02, -.166, cz + .10 - .05 * j), (s * .10, -.140, cz + .13 - .05 * j), (s * .17, -.08, cz + .14 - .05 * j)], [.007, .007, .005]), 'silver', 'chest', k=.003) for j in range(4)]; skull_ornament(S, (0, -.168, hz + .055), .6, 'hips')
        if i == 12: A(ell((0, -.172, cz + .05), (.032, .020, .036)), 'gy', 'chest', k=.001); A(torus((0, -.166, cz + .05), .036, .010, (pi / 2, 0, 0), (1, 1.12, 1)), 'dbone', 'chest', k=.004); [S.mir(lambda s: path([(s * .035, -.165, cz + .05 - .04 * j), (s * .11, -.150, cz + .07 - .05 * j), (s * .165, -.10, cz + .11 - .05 * j)], [.012, .010, .003]), 'dbone', 'chest', k=.004) for j in range(3)]
        if i == 16: A(ell((0, -.178, cz + .05), (.030, .018, .038)), 'gb', 'chest', k=.001); [S.mir(lambda s: path([(s * .03, -.170, cz + .05), (s * .09, -.160, cz + .10 - .035 * j), (s * .165, -.10, cz + .15 - .05 * j)], [.010, .009, .003]), 'gold', 'chest', k=.004) for j in range(4)]; A(disp(rbox((0, -.180, hz - .18), (.07, .010, .22), .006, (-.1, 0, 0)), cl), 'blue', 'hips', k=.006, w=leg_w(S, hz)); A(rbox((0, -.186, hz - .12), (.012, .010, .08), .003, (-.1, 0, 0)), 'gold', 'hips', k=.002, w=leg_w(S, hz))
GL = {0: ('linen', None, 0), 1: ('leather', 'iron', 0), 2: ('mail', 'leather', 0), 3: ('violet', 'gold', 3), 4: ('green', 'leather', 0), 5: ('steel', None, 1), 6: ('mith', 'silver', 1), 7: ('scale', 'dbone', 2), 8: ('white', 'silver', 4), 9: ('blue', 'gold', 3), 10: ('divine', 'gold', 2)}
def gloves(S, i):
    m, tm, k = GL[i]; S.__dict__['grip'] = {'L': True, 'R': True}; d = {'mail': mailp, 'scale': lamel(.022, .022, .003)}.get(m, wrinkle(.002, 30) if k in (0, 3, 4) else None)
    for n, s in (('L', 1), ('R', -1)):
        e, w, h = P_(S.B, 'fore_' + n), P_(S.B, 'hand_' + n), P_(S.B, 'hand_' + n, 1); u = (w - e) / np.linalg.norm(w - e); fa = 'fore_' + n; ha = 'hand_' + n; hm = m if m not in ('scale',) else 'black'; rot = tuple(Vector(u).to_track_quat('Z', 'Y').to_euler())
        hand_(S, S.B, n, s, hm if k != 9 else 'leather', 1.30, 0, True, 'horn', True); st = .50 if k in (1, 2) else .62 if k else .70; a = e * (1 - st) + w * st
        if i == 0: a = e * .22 + w * .78
        S.add(rcone(a, w + u * .01, .068 if k else .056, .050), m, fa, k=.012, d=d)
        if tm: S.add(torus(a + u * .006, .068 if k else .057, .009, rot), tm, fa, k=.004)
        if k in (1, 2): S.add(torus(w - u * .006, .052, .010, rot), tm or m, fa, k=.004); S.add(ell(w + u * .05 + V(s * .022, 0, .0), (.020, .046, .050), (0, -s * .42, 0)), m, ha, k=.004); [S.add(ell(w + u * .100 + V(s * .016, (-.027 + q * .018) * 1.3, 0), .014), tm or m, ha, k=.003) for q in range(4)]
        if k == 2: [S.add(path([a * (1 - t) + w * t + V(s * .045, .02, 0), a * (1 - t) + w * t + V(s * .085, .055, .045), a * (1 - t) + w * t + V(s * .10, .08, .10)], [.018, .012, .001]), tm, fa, k=.006) for t in (.1, .5)]
        if k == 3: S.add(ell(w + u * .045 + V(s * .034, 0, 0), (.009, .016, .018)), 'gv' if i == 3 else 'gb', ha, k=.001); S.add(torus(w - u * .02, .053, .006, rot), tm, fa, k=.003); S.add(rcone(a + u * .02, a - u * .05, .066, .088), m, fa, k=.01)
        if k == 4: [S.add(path([a + V(s * .05, .02 * (j - 1), .0) + u * .06 * j, a + V(s * .10, .05, .06) + u * .05 * j, a + V(s * .11, .09, .12) + u * .05 * j], [.010, .008, .001]), tm, fa, k=.004) for j in range(3)]
        if i == 4: [S.add(rcone(a * (1 - t) + w * t + V(0, -.055, 0), a * (1 - t) + w * t + V(s * .055, 0, 0), .008, .008), 'leather', fa, k=.003) for t in (.25, .5, .75)]
        if i == 10: S.add(ell(w + u * .045 + V(s * .040, 0, 0), (.009, .014, .018)), 'gb', ha, k=.001)
        if i in (0, 1, 2, 3, 4, 8, 9): pass
        S.add(rcone(a - u * .06, a + u * .02, .050 if k else .044, .044), 'dark', fa, k=.003, sub=True)
BT = {0: ('leather', None, 0, .30), 1: ('leather', 'iron', 0, .60), 2: ('mail', 'leather', 0, .62), 3: ('blue', 'gold', 3, .66), 4: ('steel', None, 1, .84), 5: ('leather', 'bronze', 4, .76), 6: ('scale', 'dbone', 2, .82), 7: ('white', 'gold', 4, .72), 8: ('black', 'dbone', 2, .86), 9: ('divine', 'gold', 2, .90)}
def bootsx(S, i):
    m, tm, k, top = BT[i]; d = {'mail': mailp, 'scale': lamel(.026, .026, .004)}.get(m, wrinkle(.0025, 22) if k in (0, 3, 4) else lumpy(.002, 14)); so = 'bleather'
    for n, s in (('L', 1), ('R', -1)):
        kn, f, f2 = P_(S.B, 'shin_' + n), P_(S.B, 'foot_' + n), P_(S.B, 'foot_' + n, 1); sh, ft = 'shin_' + n, 'foot_' + n; a = kn * top + f * (1 - top); u = (f - a) / np.linalg.norm(f - a); r0 = .066 if k in (1, 2) else .070
        S.add(rcone(a, f, r0, .052), m, sh, k=.012, d=d); S.add(rcone(f + V(0, .03, -.040), f2 + V(0, .0, .022), .054, .046), m, ft, k=.03, d=d if m != 'mail' else None); S.add(rbox((f[0] + s * .005, -.050, .012), (.047, .132, .012), .010, (0, 0, s * .06)), so, ft, k=.004)
        if tm: S.add(torus(a + u * .006, r0 * 1.02, .010, None, (1, 1, 1.4)), tm, sh, k=.004)
        if k in (1, 2):
            S.add(ell(kn + V(0, -.034, -.005), (.060, .050, .066)), m, sh, k=.006); S.add(path([a + V(0, -.05, 0), f + V(0, -.046, .03)], [.022, .016]), m, sh, k=.018); [S.add(ell(f2 + V(0, .10 - .045 * j, .038 - .012 * j), (.050 - .002 * j, .034, .030)), m, ft, k=.003) for j in range(4)]; S.add(torus(f + V(0, 0, .03), .055, .010, None, (1, 1, 1.2)), tm or m, sh, k=.004)
        if k == 2: S.add(path([kn + V(0, -.07, .0), kn + V(0, -.12, .05), kn + V(0, -.12, .12)], [.020, .014, .001]), tm, sh, k=.006); S.add(path([f + V(s * .04, .03, .05), f + V(s * .09, .09, .09), f + V(s * .09, .12, .16)], [.016, .011, .001]), tm, sh, k=.006)
        if k == 3: S.add(path([f2 + V(0, .0, .015), f2 + V(0, -.055, .015), f2 + V(0, -.085, .055), f2 + V(0, -.065, .08)], [.034, .022, .012, .008]), m, ft, k=.02); S.add(ell(f + V(0, -.058, .05), (.012, .008, .016)), 'gb', sh, k=.001)
        if k == 4: [S.add(path([f + V(s * .045, .02, .06 + .02 * j), f + V(s * .10, .07, .11 + .035 * j), f + V(s * (.11 - .01 * j), .13, .18 + .06 * j)], [.011, .009, .001]), 'white' if i == 5 else 'gold', sh, k=.004) for j in range(3)]
        if i == 1: [S.add(torus(a * (1 - t) + f * t, .066 - .012 * t, .0065, (.15, 0, 0)), 'leather', sh, k=.002) for t in (.3, .6)]; S.add(rbox(a * .7 + f * .3 + V(s * .062, 0, 0), (.008, .014, .014), .003), 'iron', sh, k=.002)
        if i == 9: S.add(ell(kn + V(0, -.082, .0), (.014, .010, .020)), 'gb', sh, k=.001)
        S.add(rcone(a - u * .06, a + u * .025, r0 * .86, r0 * .84), 'dark', sh, k=.003, sub=True)
BL = {0: ('linen', None), 1: ('leather', 'iron'), 2: ('mail', 'iron'), 3: ('leather', 'steel'), 4: ('crim', 'bronze'), 5: ('scale', 'dbone'), 6: ('scale', 'gold'), 7: ('white', 'gold'), 8: ('divine', 'gold')}
def beltx(S, i):
    m, tm = BL[i]; hz = S.B['hips'][0][2]; z = hz + .055; R0 = .170; d = {'mail': mailp, 'scale': lamel(.022, .024, .003)}.get(m, wrinkle(.002, 26)); W_ = dict(w=None); T = lambda zz, rr, t, mm, sz=1.0: S.add(torus((0, .008, zz), rr, t, None, (1, .87, sz)), mm, 'hips', k=.003, d=d if mm == m else None)
    T(z, R0, .015, m, [1.5, 1.6, 1.6, 2.4, 2.6, 2.2, 2.4, 2.4, 2.6][i]); y = -.148 - .004 * i
    if tm and i > 1: hh = .015 * [0, 0, 1.6, 2.4, 2.6, 2.2, 2.4, 2.4, 2.6][i]; T(z + hh, R0 + .001, .006, tm); T(z - hh, R0 + .001, .006, tm)
    if i == 0: S.add(path([(.02, -.155, z), (.035, -.175, z - .10), (.045, -.18, z - .20)], [.016, .013, .012]), m, 'hips', k=.006, d=cl, w=leg_w(S, hz)); S.add(path([(-.0, -.155, z), (-.01, -.178, z - .08), (.0, -.185, z - .15)], [.016, .013, .012]), m, 'hips', k=.006, w=leg_w(S, hz)); S.add(ell((.01, -.160, z), (.026, .020, .024)), m, 'hips', k=.006)
    elif i in (1, 2, 3): S.add((lambda a, b: (lambda p: np.maximum(a[0](p), -b[0](p)), a[1], a[2]))(rbox((0, -.160, z), (.036, .010, .032 + .008 * (i == 3)), .005), rbox((0, -.160, z), (.022, .03, .019 + .008 * (i == 3)), .003)), tm, 'hips', k=.001); S.add(rcone((-.02, -.170, z), (.024, -.170, z), .0045, .0045), tm, 'hips', k=.001); [S.add(ell((s * (.075 + .03 * j), .008 - .148 * math.sqrt(max(0, 1 - ((.075 + .03 * j) / .185) ** 2)) - .004, z), .008), tm, 'hips', k=.001) for s in (1, -1) for j in range(3)]
    if i == 3: S.mir(lambda s: rbox((s * .140, -.085, z - .055), (.034, .026, .045), .010, (0, 0, s * .85)), 'leather', 'hips', k=.004)
    if i >= 4:
        g = {4: 'gr', 5: 'gg', 6: 'gy', 7: 'gb', 8: 'gb'}[i]; S.add(ell((0, -.164, z), (.048, .018, .044)), tm, 'hips', k=.004); S.add(ell((0, -.180, z), (.022, .012, .024)), g, 'hips', k=.001)
        if i == 4: S.add(disp(rbox((0, -.178, z - .17), (.055, .008, .13), .005, (-.1, 0, 0)), cl), 'crim', 'hips', k=.006, w=leg_w(S, hz))
        if i in (5, 6): S.mir(lambda s: path([(s * .035, -.165, z + .02), (s * .075, -.17, z + .045), (s * .095, -.165, z + .085)], [.012, .010, .001]), 'dbone' if i == 5 else 'gold', 'hips', k=.004); S.mir(lambda s: path([(s * .035, -.165, z - .02), (s * .07, -.175, z - .05), (s * .08, -.17, z - .095)], [.012, .010, .001]), 'dbone' if i == 5 else 'gold', 'hips', k=.004)
        if i == 7: [S.add(disp(rbox((s * .045, -.180, z - .20), (.030, .007, .17), .005, (-.1, 0, 0)), cl), 'white', 'hips', k=.004, w=leg_w(S, hz)) for s in (1, -1)]; [S.add(rbox((s * .045, -.196, z - .345), (.030, .009, .012), .003, (-.1, 0, 0)), 'gold', 'hips', k=.002, w=leg_w(S, hz)) for s in (1, -1)]
        if i == 8:
            for a in (-2.5, -2.03, -1.1, -.62, .2, 1.0, 2.1, 2.95): x, y_ = cos(a) * .182, sin(a) * .160; S.add(rbox((x, y_ + .008, z - .085), (.045, .011, .062), .008, (sin(a) * .16, cos(a) * .16, a + pi / 2)), m, 'hips', k=.003, w=leg_w(S, hz)); S.add(rbox((x * 1.03, y_ * 1.03 + .008, z - .143), (.045, .012, .008), .003, (sin(a) * .16, cos(a) * .16, a + pi / 2)), 'gold', 'hips', k=.002, w=leg_w(S, hz))
    S.add(rcone((0, .008, z + .10), (0, .008, z - .06), .147, .147), 'dark', 'hips', k=.002, sub=True) if 0 else None
VB = {'helm': dict(dir=(.55, -1, .22), pad=1.1), 'armor': dict(dir=(.28, -1, .10), pad=1.06), 'gloves': dict(dir=(.6, -1, .25), roll=-.25, side=1), 'boots': dict(dir=(.9, -1, .45), pad=1.1), 'belt': dict(dir=(.25, -1, .42), pad=1.08)}
FB = {'helm': (helmx, 14, .0046, 2200), 'armor': (armor, 17, .0072, 4200), 'gloves': (gloves, 11, .0040, 2200), 'boots': (bootsx, 10, .0050, 2200), 'belt': (beltx, 9, .0052, 1400)}
def wear(t, i):
    nm = 'g_%s%d' % (t, i); reset(); r = np.random.default_rng(zlib.crc32(nm.encode())); sc.RNG = hum.RNG = r; fn, _, h, tri = FB[t]; S = bnew(h, i); fn(S, i); v = dict(VB[t]); 
    if t == 'armor' and AR[i][0] in ('robe', 'coat'): v['pad'] = 1.04
    S.icon = icon_cb(nm, v)
    if os.environ.get('ICO'):
        class Stop(Exception): pass
        f = S.icon
        def g(*a): f(*a); raise Stop
        S.icon = g
        try: finish(S, nm, '/tmp/gx', 600, 64, blood=0, ground=0, dirt=.35, seed=i)
        except Stop: print('ICON', nm, flush=True)
        return
    finish(S, nm, OUT, int(tri * 1.7), 512, make_arm(S.B), None, blood=.0, ground=0, dirt=.38, seed=i)
CNT.update({k: v[1] for k, v in FB.items()})
# ================================================= 素の体（装備の下）と、職業ごとの髪・ローブ・マント
import cat
CL = {'warrior': dict(skin='skin', cloth='#4a3426', cape='#6a1016', eye='#ffd890', hair='short', hairc='#3a2414', beard=.5, hunch=.05),
 'mage': dict(skin='skin', cloth='#2c2a6a', cape='#241848', eye='#a0d8ff', hair='long', hairc='#a8a4a0', beard=1.3, robe='gold', gaunt=.25),
 'healer': dict(skin='skin', cloth='#cfc6ae', cape='#7a2a30', eye='#ffe8a0', hair='long', hairc='#c8a868', fem=True, robe='gold', gaunt=.2),
 'archer': dict(skin='skin', cloth='#33402a', cape='#28382a', eye='#c0ffb0', hair='long', hairc='#5a3018', fem=True, gaunt=.2),
 'assassin': dict(skin='skin', cloth='#22222c', cape='#1c1420', eye='#ff4040', hood=1, hunch=.22, style='imp', hairc='#14100e', beard=0),
 'necromancer': dict(skin='pale', cloth='#1c241c', eye='#60ff80', hood=1, skull=1, robe='leather', gaunt=.6, hunch=.18),
 'warlock': dict(skin='pale', cloth='#3a1444', cloth2='#7a1020', cape='#240a2c', eye='#e060ff', hood=1, horns=3, robe='cloth2', gaunt=.4, hunch=.05, hairc='#14100e', beard=0)}
def set_anims(style, hunch):
    one = anims(style, 'one', hunch, 0); stf = anims(style, 'staff', hunch, 0)
    def go(arm):
        one(arm); names = ['idle', 'walk', 'attack', 'cast', 'death']
        for n in names: bpy.data.actions[n].name = 'o_' + n
        stf(arm)
        for n in names: a = bpy.data.actions[n]; (bpy.data.actions.remove(a) if n in ('death', 'attack') else setattr(a, 'name', n + '_s'))
        for n in names: bpy.data.actions['o_' + n].name = n
        sm = lambda a, b, t: (lambda x: x * x * (3 - 2 * x))(min(1, max(0, (t - a) / (b - a)))); H = hunch; D = .36; imp = style == 'imp'; dz = -.018 - .055 * imp; C = lambda v: (lambda t: v); u = lambda t: sm(0, .28, t) * (1 - sm(.78, 1, t)); rl = lambda t: sm(.48, .56, t) * (1 - sm(.7, 1, t))
        leg = [('thigh_L', 'Y', C(-.08)), ('thigh_R', 'Y', C(.08)), ('thigh_L', 'X', lambda t: -.12 - .22 * imp - .22 * u(t)), ('thigh_R', 'X', lambda t: .08 - .22 * imp + .16 * u(t)), ('shin_L', 'X', lambda t: .16 + .4 * imp + .16 * u(t)), ('shin_R', 'X', C(.14 + .4 * imp)), ('foot_L', 'X', C(-.06 - .18 * imp)), ('foot_R', 'X', C(-.2 - .1 * imp)), ('hips', 'loc', lambda t: (0, .02 * rl(t), dz - .02 * u(t))), ('cape1', 'X', lambda t: .05 + .12 * rl(t)), ('cape2', 'X', lambda t: .05 + .16 * rl(t))]
        tr = lambda s_: [('spine', 'X', lambda t: H * .55 * (1 - u(t)) - .04 * rl(t)), ('chest', 'X', lambda t: H * .45 * (1 - u(t))), ('chest', 'Z', lambda t: s_ * .42 * u(t)), ('neck', 'X', C(-H * .55)), ('head', 'X', C(-H * .3)), ('head', 'Z', lambda t: -s_ * .40 * u(t))]
        act(arm, 'shoot', 20, leg + tr(-1) + [('arm_L', 'Y', C(D)), ('arm_L', 'X', lambda t: -.2 - 1.28 * u(t)), ('arm_L', 'Z', lambda t: .36 * u(t)), ('fore_L', 'X', lambda t: -.6 * (1 - u(t)) - .06 * u(t)), ('arm_R', 'Y', lambda t: -D + 1.0 * u(t)), ('arm_R', 'X', lambda t: -.12 - .30 * u(t)), ('fore_R', 'X', lambda t: -.6 - 1.35 * u(t) + .35 * rl(t)), ('fore_R', 'Z', lambda t: .35 * u(t) - .5 * rl(t)), ('hand_R', 'X', C(.2))], 1)
        act(arm, 'aim', 18, leg + tr(1) + [('arm_R', 'Y', C(-D)), ('arm_R', 'X', lambda t: -.12 - .88 * u(t) - .10 * rl(t)), ('arm_R', 'Z', lambda t: -.42 * u(t)), ('fore_R', 'X', lambda t: -.6 * (1 - u(t)) - .52 * u(t) - .10 * rl(t)), ('hand_R', 'X', lambda t: .2 * (1 - u(t))), ('arm_L', 'Y', C(D)), ('arm_L', 'X', lambda t: -.2 - .95 * u(t)), ('arm_L', 'Z', lambda t: -.55 * u(t)), ('fore_L', 'X', lambda t: -.6 - .35 * u(t))], 1)
        arm.animation_data.action = None
    return go
def hmats(c):
    M = {}
    for k, m in (('cloth', 'cloth'), ('cloth2', 'cloth2'), ('hairc', 'hair')):
        if k in c: cat.recol(M, m, c[k])
    if 'cape' in c: a, d = cat.pair(c['cape']); M['capec'] = (a, d) + MATS['cloth2'][2:]
    M['glow'] = cat.glowc(c['eye']) + MATS['glow'][2:]; return M
def hero(part, cls):
    nm = 'h%s_%s' % (part, cls); reset(); r = np.random.default_rng(zlib.crc32(('hero_' + cls).encode())); sc.RNG = hum.RNG = r; c = CL[cls]; S = Sculpt(BN(), .0098, {**GM, **hmats(c)}, 0); S.hs = HS; S.bd = .5; B = S.B; hz = B['hips'][0][2]; an = None; tri = 2600; tex = 512
    if part == 'b':
        S.__dict__['grip'] = {'L': True, 'R': True}; g = c.get('gaunt', 0); body(S, c['skin'], .84, min(g, .4), 0, hand=1.33 if False else 1.12, legs=False, thick=.86); torsoB(S, 'cloth', .93, cl); sleeves(S, 'cloth', .055, .047, True, None, .041); S.add(torus((0, .01, hz + .06), .148, .014, None, (1, .86, 1.2)), 'leather', 'hips', k=.004); dd = lambda p: .005 * np.sin(p[..., 2] * 45 + fbm(p, 7, 2) * 8); S.add(ell((0, .012, hz), (.146, .112, .1)), 'cloth', 'hips', k=.02, d=dd)
        for n, s in (('L', 1), ('R', -1)): a, k_, f, f2 = P_(B, 'thigh_' + n), P_(B, 'shin_' + n), P_(B, 'foot_' + n), P_(B, 'foot_' + n, 1); S.add(rcone(a, k_, .087, .057), 'cloth', 'thigh_' + n, k=.03, d=dd); S.add(rcone(k_, f * .9 + k_ * .1, .055, .042), 'cloth', 'shin_' + n, k=.02, d=dd); S.add(rcone(f + V(0, .03, -.040), f2 + V(0, .0, .02), .046, .040), 'leather', 'foot_' + n, k=.03); S.add(rcone(f + V(0, 0, .03), f, .043, .046), 'leather', 'shin_' + n, k=.01)
        if c.get('skull'): skull(S, 'bone', .92, .4, eyes=.017)
        else: face(S, c['skin'], hair=None, beard=c.get('beard', 0), fem=c.get('fem', False), eye='glow'); (S.add(ell(tuple(_hc(S) + V(0, .024, .046)), (.080, .094, .080)), 'hair', 'head', k=.006) if 'hairc' in c else 0)
        an = set_anims(c.get('style', 'hero'), c.get('hunch', .05)); tri = 5200; tex = 1024
    elif part == 'c':
        torsoB(S, 'cloth', .965, cl); S.add(skirt(hz + .065, .035, .148, .268, 9, .022, .12, 1, dy=.012), 'cloth', 'hips', k=.03, w=leg_w(S, hz)); sleeves(S, 'cloth', .061, .054, True, None, .056); neckhole(S); o = c['robe']; S.add(torus((0, .008, hz + .07), .155, .016, None, (1, .88, 1.5)), o if o != 'cloth2' else 'leather', 'hips', k=.005); S.add(rbox((0, -.139, B['chest'][0][2] + .02), (.048, .013, .17), .008), o, 'chest', k=.01); S.add(disp(rbox((0, -.172, hz - .17), (.058, .013, .25), .008, (-.16, 0, 0)), lambda p: .008 * np.sin(p[..., 0] * 60)), o, 'hips', k=.01, w=leg_w(S, hz))
    elif part == 'p':
        if cls == 'necromancer': cat.bone_collar(S); tri = 2200
        else: S.mats['cloth2'] = S.mats['capec']; cape(S, 'cloth2', .175, .345, 1.18, 0); tri = 1800
    elif part == 'w':
        if c.get('hood'): hood_(S, 'cloth', .5 if cls == 'necromancer' else .4, 1.08); (horn(S, c['horns'], 1.0) if c.get('horns') else 0)
        elif c['hair'] == 'short': S.add(ell(tuple(_hc(S) + V(0, .026, .05)), (.087, .100, .088)), 'hair', 'head', k=.008, d=fur(.012, 24, (0, .6, -1)))
        else: strands(S, 16, 1.0, .24, cap=True)
        tri = 1600
    finish(S, nm, OUT, tri, tex, make_arm(B), an, blood=0, ground=.3 if part in 'cp' else .12, dirt=.42)
if __name__ == '__main__':
    if sys.argv[1] == 'sheet': sheet(sys.argv[3].split(','), sys.argv[2], int(sys.argv[4]) if len(sys.argv) > 4 else 128, int(sys.argv[5]) if len(sys.argv) > 5 else 12); sys.exit()
    for n in sys.argv[1].split(','):
        t = n.rstrip('0123456789'); i = int(n[len(t):] or 0)
        try: hero(n[1], n[3:]) if n[0] == 'h' and n[2] == '_' else (wear if t in FB else item)(t, i)
        except Exception: print('FAIL', n); traceback.print_exc()
