"""もっと怖い敵（7種）・鏡の枠・流れる骨や手・布にくるまれた亡骸"""
import sys, os, traceback
import cat, world, hum, sc
from cat import *
from cat import H, C, _hc
from hum import rotface, strands, face, _hc, teeth_row, hand_
from world import model, W, A, bx, rough, beam, chains, half, ragtop
base_bones = hum.bones
def with_bones(mod, nm):      # 骨組みを少し変えてから作る
    f = C[nm]
    def mk(name, out):
        o = cat.bones; cat.bones = lambda *a, **k: mod(o(*a, **k))
        try: f(name, out)
        finally: cat.bones = o
    C[nm] = mk
def with_anims(an, nm, legs=True):
    f = C[nm]
    def mk(name, out):
        o, ob = cat.anims, cat.body; cat.anims = lambda *a, **k: an
        if not legs: cat.body = lambda S, *a, **k: ob(S, *a, **{**k, 'legs': False})
        try: f(name, out)
        finally: cat.anims, cat.body = o, ob
    C[nm] = mk
class At:      # 顔を好きな骨・場所・大きさで付ける
    def __init__(s, S, bone, d, sc_=1.0, jaw=None): s.S, s.bone, s.jaw, s.mats, s.hs = S, bone, jaw or bone, S.mats, sc_; s.B = {'head': (tuple(np.array(d, np.float32)), None, None)}
    def add(s, g, m, b, **k): s.S.add(g, m, s.jaw if b == 'jaw' else s.bone, **k)
    def mir(s, mk, m, b, **k): [s.add(mk(g), m, b, **k) for g in (1, -1)]
    def mesh(s, vf, m, b, smooth=False): s.S.mesh(vf, m, s.bone, smooth)
sm = lambda a, b, t: (lambda x: x * x * (3 - 2 * x))(min(1, max(0, (t - a) / (b - a))))
# ---------------- 1. 首長の女：濡れ髪の頭が、長くねじれた首の先で揺れる
def neck_up(B):
    d = V(0, -.16, .50); B = dict(B)
    for n in ('head', 'jaw'): h, t, p = B[n]; B[n] = (tuple(np.array(h) + d), tuple(np.array(t) + d), p)
    h, t, p = B['neck']; B['neck'] = (h, tuple(np.array(h) * .5 + np.array(B['head'][0]) * .5), p); B['neck2'] = (B['neck'][1], B['head'][0], 'neck'); B['head'] = (B['head'][0], B['head'][1], 'neck2'); o = {}
    for k in B:
        if k == 'neck2': continue
        o[k] = B[k]
        if k == 'neck': o['neck2'] = B['neck2']
    return o
def longneck_x(S):
    a, m, h = P_(S.B, 'neck'), P_(S.B, 'neck2'), P_(S.B, 'head'); d = lambda p: .006 * np.sin(p[..., 2] * 95) + .004 * np.sin(p[..., 2] * 31 + 6 * np.arctan2(p[..., 1], p[..., 0]))
    S.add(path([a + V(0, .01, -.05), a * .5 + m * .5 + V(.05, .03, 0), m + V(.03, .01, 0)], [.062, .045, .040]), 'pale', 'neck', k=.03, d=d); S.add(path([m + V(.03, .01, 0), m * .5 + h * .5 + V(-.045, -.01, .0), h + V(0, .0, .05)], [.040, .038, .046]), 'pale', 'neck2', k=.03, d=d)
    for i in range(11): t = i / 10; p = a * (1 - t) + h * t; S.add(ell(tuple(p + V(.03 * sin(t * 6), .045, 0)), (.012, .018, .015)), 'pale', 'neck' if t < .5 else 'neck2', k=.012)
    strands(S, 12, 1.05, .30, cap=True); strands(S, 5, 1.0, .52)
C['x_longneck'] = H('pale', '#9a9690', head='rot', headk=dict(jaw=2.0), hairc='#050506', torso='robe2', cloth='#4a1216', gaunt=.9, musc=0, arm=1.22, hand=1.5, hunch=.30, reach=.5, eye='#f4f4ec', blood=.8, dirt=.9, tri=5600, extra=longneck_x)
with_bones(neck_up, 'x_longneck')
# ---------------- 2. 縫い合わされた二人：頭が二つ、腕が四本
def sewn_x(S):
    B = S.B; n_, t_ = P_(B, 'neck'), P_(B, 'chest'); dw = wrinkle(.004, 18); o = V(.175, -.02, .02)
    S.add(ell(tuple(n_ + V(.15, .01, -.17)), (.125, .105, .20)), 'flesh', 'chest', k=.03, d=dw); S.add(rcone(n_ + V(.15, .01, -.04), n_ + V(.20, -.02, .10), .055, .045), 'pale', 'clav_L', k=.02, d=dw); rotface(At(S, 'clav_L', P_(B, 'head') + V(.21, -.03, -.03), .98), 'pale', 1.0, 1.9, 'glow', 0, True)
    for i in range(12): z = t_[2] - .12 + i * .032; S.add(path([(.045, -.13, z), (.075, -.15, z + .008), (.105, -.13, z)], [.0045] * 3), 'dark', 'chest', k=.001)
    for s, z, r in ((1, -.24, .9), (-1, -.27, 1.0)):
        a = n_ + V(s * .13, -.02, z); e = a + V(s * .20, -.10, -.16) * r; w = e + V(-s * .02, -.27, .02) * r; S.add(ell(tuple(a), (.06, .06, .06)), 'flesh', 'chest', k=.03); S.add(rcone(a, e, .042, .030), 'pale', 'chest', k=.02, d=dw); S.add(rcone(e, w, .031, .020), 'pale', 'chest', k=.012, d=dw)
        for i in range(4): p = w + V((i - 1.5) * .022, -.03, .012 * (i % 2)); S.add(path([w, p + V(0, -.05, .01), p + V((i - 1.5) * .008, -.12, -.03)], [.016, .010, .003]), 'pale', 'chest', k=.006)
    strands(S, 9, 1.0, .22)
C['x_sewn'] = H('pale', '#8c7f70', cloth='#2a2018', head='rot', headk=dict(jaw=1.5), hairc='#17110d', torso='rags', bulk=1.14, gaunt=.55, musc=0, hunch=.24, reach=.55, style='zombie', eye='#ffe9a0', blood=.95, dirt=.9, tri=6400, extra=sewn_x)
# ---------------- 3. 耳まで裂けて笑う長身
def smile_x(S):
    c = _hc(S); f = lambda x, y, z: tuple(c + V(x, y, z) * 1.30); d = wrinkle(.0028, 30)
    S.B['head'] = (S.B['head'][0], tuple(np.array(S.B['head'][1]) + V(0, 0, .14)), S.B['head'][2]); S.add(ell(f(0, .008, .035), (.112, .138, .155)), 'pale', 'head', k=.02, d=d); S.add(ell(f(0, -.038, -.045), (.094, .086, .100)), 'pale', 'head', k=.03, d=d)
    S.mir(lambda s: ell(f(s * .036, -.098, .034), (.032, .032, .030)), 'dark', 'head', k=.003, sub=True); S.mir(lambda s: ell(f(s * .036, -.084, .034), .0105), 'glow', 'head', k=.001); S.add(ell(f(0, -.102, -.002), (.008, .012, .014)), 'dark', 'head', k=.002, sub=True)
    q = lambda t: f(sin(t) * .084, -.104 * cos(t) - .002, -.058 + .058 * (abs(t) / 1.25) ** 2)
    S.add(path([q(t) for t in np.linspace(-1.25, 1.25, 11)], [.004, .013, .020, .024, .026, .027, .026, .024, .020, .013, .004]), 'dark', 'head', k=.002, sub=True)
    for i in range(15):
        t = -1.10 + i / 14 * 2.20; p = np.array(q(t)); h = .023 * (1 - .5 * abs(t) / 1.25); n = V(sin(t), -cos(t), 0)
        S.add(rcone(p + V(0, 0, h * 1.25) - n * .010, p + V(0, 0, .001) - n * .005, .0100, .0075), 'teeth', 'head', k=.001); S.add(rcone(p - V(0, 0, h * 1.25) - n * .010, p - V(0, 0, .002) - n * .006, .0098, .0072), 'teeth', 'head', k=.001)
    S.mir(lambda s: path([f(s * .080, -.028, .008), f(s * .088, -.005, .030), f(s * .080, .025, .055)], [.006, .005, .002]), 'flesh', 'head', k=.006)
    strands(S, 9, 1.36, .30)
C['x_smile'] = H('pale', '#b4aba4', cloth='#0c0b0d', hairc='#0a0909', head='none', torso='rags', ribs=True, gaunt=.95, musc=0, leg=1.34, tor=1.12, arm=1.62, hand=1.75, hs=1.12, hunch=.16, reach=.10, bulk=.90, eye='#ffffff', blood=.35, dirt=.7, tri=6400, h=.0100, extra=smile_x)
# ---------------- 4. 逆さ這い：腹を上に、四つん這いで走る。首だけがこちらを向く
def bridge(arm):
    Z = arm.data.bones['hips'].head_local[2]
    def K(g, up=0, jaw=.35, sh=0, hd=0):
        s = lambda p: (lambda t: sin(T2 * (t * (1 if g < 1.2 else 1) + p))); a = .10 if g == 0 else .42 * g
        return [('hips', 'X', lambda t: -1.52 + .04 * s(.1)(t) - up * hit(t)), ('hips', 'Z', lambda t: pi), ('hips', 'loc', lambda t: (0, -.05 - .22 * sh * hit(t), -(Z - .47) + .03 * g * abs(s(0)(t)) + .02 * sin(T2 * t))), ('hips', 'Y', lambda t: .10 * g * s(0)(t)), ('spine', 'X', lambda t: -.28), ('chest', 'X', lambda t: -.24), ('chest', 'Z', lambda t: .16 * g * s(.25)(t)), ('neck', 'X', lambda t: -.55), ('head', 'X', lambda t: -.75 - hd * hit(t)), ('head', 'Z', lambda t: .10 * sin(T2 * t * 2) + 2.6 * 0), ('jaw', 'X', lambda t: jaw + .12 * sin(T2 * t * 3)),
                ('arm_L', 'X', lambda t: 1.75 + a * s(0)(t)), ('arm_R', 'X', lambda t: 1.75 + a * s(.5)(t)), ('arm_L', 'Y', lambda t: -.25), ('arm_R', 'Y', lambda t: .25), ('fore_L', 'X', lambda t: .25 + .35 * g * max(0, s(.25)(t))), ('fore_R', 'X', lambda t: .25 + .35 * g * max(0, s(.75)(t))), ('hand_L', 'X', lambda t: -.9), ('hand_R', 'X', lambda t: -.9),
                ('thigh_L', 'X', lambda t: .10 + a * s(.5)(t)), ('thigh_R', 'X', lambda t: .10 + a * s(0)(t)), ('thigh_L', 'Y', lambda t: -.30), ('thigh_R', 'Y', lambda t: .30), ('shin_L', 'X', lambda t: 1.42 + .30 * g * max(0, s(.75)(t))), ('shin_R', 'X', lambda t: 1.42 + .30 * g * max(0, s(.25)(t))), ('foot_L', 'X', lambda t: .0), ('foot_R', 'X', lambda t: .0)]
    hit = lambda t: sin(pi * sm(.2, 1, t)); act(arm, 'idle', 50, K(0), 2); act(arm, 'walk', 14, K(1), 1); act(arm, 'attack', 18, K(.3, .45, .9, 1, .5), 1); act(arm, 'cast', 20, K(.2, .3, 1.1, 0, .5), 1)
    fl = lambda t: sm(.1, .7, t); act(arm, 'death', 28, [(b, x, (lambda f, b, x: (lambda t: tuple(np.array(f(t)) + np.array((0, 0, -(.47 - .14) * fl(t))))) if x == 'loc' else (lambda t: f(t) * (1 - .55 * fl(t) * (b[:3] in ('arm', 'thi', 'shi')))))(f, b, x)) for b, x, f in K(0, 0, .9)], 2)
C['x_bridge'] = H('pale', '#a59c94', cloth='#1c1718', hairc='#060506', head='rot', headk=dict(jaw=1.7), torso='rags', gaunt=.95, musc=0, arm=1.22, hand=1.55, leg=.98, eye='#ffffff', blood=.7, dirt=.9, tri=5600, extra=lambda S: strands(S, 20, 1.03, .50, cap=True))
with_anims(bridge, 'x_bridge')
# ---------------- 5. 下半身のない屍：腕だけで這う
def drag(arm):
    Z = arm.data.bones['hips'].head_local[2]; hit = lambda t: sin(pi * sm(.15, 1, t))
    def K(g, h=0, jaw=.3):
        s = lambda p: (lambda t: sin(T2 * (t + p))); a = .55 * g
        return [('hips', 'X', lambda t: 1.36 - .35 * h * hit(t)), ('hips', 'loc', lambda t: (0, .28 - .30 * h * hit(t) - .05 * g * s(.1)(t), -(Z - .15) + .10 * h * hit(t))), ('hips', 'Z', lambda t: .12 * g * s(0)(t)), ('spine', 'X', lambda t: -.30 - .06 * g * s(.25)(t)), ('chest', 'X', lambda t: -.26), ('chest', 'Z', lambda t: .22 * g * s(0)(t)), ('neck', 'X', lambda t: -.42), ('head', 'X', lambda t: -.55 + .05 * sin(T2 * t)), ('head', 'Z', lambda t: .22 * sin(T2 * t + 1)), ('head', 'Y', lambda t: .28), ('jaw', 'X', lambda t: jaw + .1 * sin(T2 * t * 2) + .5 * h * hit(t)),
                ('arm_L', 'X', lambda t: -.92 + a * s(0)(t) - .5 * h * hit(t)), ('arm_R', 'X', lambda t: -.92 + a * s(.5)(t) - .7 * h * hit(t)), ('arm_L', 'Y', lambda t: -.35), ('arm_R', 'Y', lambda t: .35), ('fore_L', 'X', lambda t: -.32 - .55 * g * max(0, s(.25)(t))), ('fore_R', 'X', lambda t: -.32 - .55 * g * max(0, s(.75)(t))), ('hand_L', 'X', lambda t: -.5), ('hand_R', 'X', lambda t: -.5)]
    act(arm, 'idle', 60, K(0), 3); act(arm, 'walk', 30, K(1), 1); act(arm, 'attack', 20, K(.2, 1, .5), 1); act(arm, 'cast', 20, K(0, .6, 1), 1); fl = lambda t: sm(.1, .6, t)
    act(arm, 'death', 24, [(b, x, (lambda f, b: (lambda t: f(t) if b not in ('spine', 'chest', 'neck', 'head') else f(t) * (1 - fl(t))))(f, b) if x == 'X' else f) for b, x, f in K(0)], 2)
def drag_x(S):
    h = P_(S.B, 'hips'); R = np.random.default_rng(4); S.add(ell(tuple(h + V(0, 0, -.05)), (.135, .10, .06)), 'flesh', 'hips', k=.03, d=rough(.02, 14)); S.add(rcone(h + V(0, .04, -.02), h + V(.01, .05, -.26), .026, .014), 'bone', 'hips', k=.006, d=lambda p: .008 * np.sin(p[..., 2] * 120))
    for i in range(7): a = i * 1.1; x, y = cos(a) * .07, sin(a) * .05; L = .30 + .34 * R.random(); S.add(path([h + V(x, y, -.04), h + V(x * 1.6 + .03 * sin(i), y - .02, -.04 - L * .5), h + V(x * 1.2 + .06 * (R.random() - .5), y - .03, -.04 - L)], [.026, .021, .012]), 'flesh', 'hips', k=.012, d=lambda p: .004 * np.sin(p[..., 2] * 80))
    strands(S, 12, 1.0, .30)
C['x_drag'] = H('rot', '#7d8068', cloth='#2b241b', hairc='#120f0c', head='rot', headk=dict(jaw=1.6), torso='none', gaunt=.75, musc=0, arm=1.18, hand=1.35, ribs=True, eye='#fff2b0', blood=1.0, dirt=1.0, tri=5200, extra=drag_x)
with_anims(drag, 'x_drag', legs=False)
# ---------------- 6. 腹に口を持つ者：頭はうなだれ、胴が縦に裂けて歯が並ぶ
def gape_x(S):
    B = S.B; hz, nz = B['hips'][0][2], B['neck'][0][2]; c = V(0, -.10, (hz + nz) / 2 + .02); L = (nz - hz) * .43; w = lambda t: .072 * (1 - t * t) ** .7 + .006
    S.add(ell(tuple(c + V(0, .03, 0)), (.105, .16, L * 1.02)), 'dark', 'spine', k=.02, sub=True)
    for s in (1, -1): S.add(path([tuple(c + V(s * (w(t) + .026), -.012 + .045 * t * t, t * L)) for t in np.linspace(-1, 1, 9)], [.012, .024, .030, .033, .034, .033, .030, .024, .012]), 'flesh', 'spine', k=.02, d=lumpy(.005, 18))
    for i in range(15):
        t = -.88 + i / 14 * 1.76
        for s in (1, -1): p = c + V(s * (w(t) + .014), -.020 + .045 * t * t, t * L + .010 * s); S.add(rcone(p, p + V(-s * (.045 + .022 * (i % 3 == 0)), -.010, .004), .0105, .0008), 'teeth', 'spine', k=.003)
    S.add(path([c + V(0, .02, -.10), c + V(.02, -.10, -.09), c + V(-.03, -.20, -.18), c + V(.04, -.24, -.32), c + V(.0, -.22, -.42)], [.040, .036, .030, .020, .004]), 'flesh', 'spine', k=.02, d=lumpy(.004, 24)); strands(S, 22, 1.0, .40, front=True, cap=True)
C['x_gape'] = H('pale', '#a08c80', cloth='#241c1e', hairc='#0b0909', head='rot', headk=dict(jaw=.4), torso='loin', bulk=1.16, gaunt=.35, musc=0, belly=.3, arm=1.28, hand=1.6, hunch=.34, reach=.30, eye='#ff5a30', blood=1.0, dirt=.9, tri=6000, extra=gape_x)
# ---------------- 7. 顔の塊：いくつもの顔が泣き叫ぶ肉
def faces_x(S):
    for i, (x, y, z, s, j) in enumerate(((.0, -.20, .86, 1.15, 1.8), (.23, -.15, .55, .95, 1.2), (-.24, -.17, .60, 1.0, 1.9), (.02, -.30, .36, .90, 1.4), (.30, -.02, .24, .85, .9), (-.31, -.06, .28, .88, 1.6), (.17, -.05, .98, .80, 1.0))): rotface(At(S, 'b2' if z > .7 else 'b1' if z > .33 else 'b0', (x, y + .06, z - .10), 1.0), ['pale', 'flesh', 'rot'][i % 3], s, j, 'glow', 0, i % 2 == 0)
    for i in range(8): a = i * 2.4 + .4; z = .15 + .09 * i; r = .36 - .15 * z; p = V(cos(a) * r, sin(a) * r, z); q = p + V(cos(a) * .16, sin(a) * .16 - .03, .05); S.add(path([p, q, q + V(cos(a) * .05, -.10, .10)], [.036, .027, .018]), 'pale', 'b1' if z > .33 else 'b0', k=.02); [S.add(path([q + V(cos(a) * .05, -.10, .10), q + V(cos(a) * .06 + (k - 1.5) * .022, -.17, .14)], [.011, .003]), 'pale', 'b1' if z > .33 else 'b0', k=.004) for k in range(4)]
C['x_faces'] = creature('blob', '#8d6a60', bodym='flesh', eye='#fff0c0', orb='#7a2a2a', blood=1.0, tri=6800, extra=faces_x)
# ================================================= 動かない物
@model('mirror', 6000, 1024, .012, .05, .6, 1.6, blood=.12, mats={'gold': ((.40, .27, .10), (.12, .07, .03), .45, 1, 0, (.7, 0, .2, .8))})
def mirror(S):   # 縦長の姿見。鏡面は 1.0 x 1.9（中心の高さ 1.35）でゲーム側が描く
    hw, z0, z1 = .56, .34, 2.36; d = rough(.008, 22)
    for s in (1, -1): beam(S, (s * hw, .02, z0), (s * hw, .02, z1), .050, 'gold'); A(S, path([(s * (hw + .03), .0, z0), (s * (hw + .10), -.01, .9), (s * (hw + .03), .0, 1.35), (s * (hw + .11), -.01, 1.8), (s * (hw + .02), .0, z1)], [.030, .038, .026, .038, .030]), 'gold', .02, d); beam(S, (s * .50, .02, .30), (s * .62, -.26, .03), .040, 'wood'); beam(S, (s * .50, .05, .30), (s * .60, .40, .03), .040, 'wood')
    beam(S, (-hw, .02, z0), (hw, .02, z0), .055, 'gold'); A(S, path([(-hw, .02, z1), (-.32, .01, z1 + .16), (0, .0, z1 + .10), (.32, .01, z1 + .16), (hw, .02, z1)], [.050, .046, .058, .046, .050]), 'gold', .02, d); bx(S, (0, .075, 1.35), (.56, .018, 1.02), 'wood', rough(.004, 10))
    skull_ornament(S, (0, -.05, z1 + .17), 2.0, 'root'); [skull_ornament(S, (s * hw, -.05, z0 - .02), 1.2, 'root') for s in (1, -1)]
    for s in (1, -1):     # 枠をつかむ骨の手
        for i in range(4): A(S, path([(s * (hw + .06), .06, 1.98 - i * .032), (s * (hw + .02), -.055, 1.985 - i * .032), (s * (hw - .055), -.055, 1.975 - i * .034)], [.012, .012, .008]), 'bone', .004)
        for i in range(7): A(S, path([(s * hw, -.03, 1.2 - i * .1), (s * (hw + .05 * sin(i)), -.05, 1.12 - i * .1)], [.008, .003]), 'blood', .01)
@model('skull1', 1300, 256, .0062, .1, .6, 1.4, blood=.25)
def skull1(S): S.B['head'] = ((0, 0, .09), (0, 0, .3), None); S.B['jaw'] = S.B['head']; o = S.add; S.add = lambda g, m, b, **k: o(g, m, 'root', **k); hum.skull(S, 'bone', 1.0, .7, None)
@model('arm1', 1500, 256, .0070, .1, .6, 1.4, blood=.8)
def arm1(S):     # ちぎれた腕（水に浮く向き）
    d = wrinkle(.004, 26); A(S, path([(.0, .36, .02), (.02, .12, .05), (.0, -.10, .03)], [.044, .036, .025]), 'rot', .02, d); A(S, ell((0, .37, .02), (.040, .03, .040)), 'flesh', .01, rough(.014, 30)); A(S, rcone((0, .34, .02), (.0, .45, .025), .016, .013), 'bone', .003); A(S, ell((0, -.15, .035), (.042, .055, .020)), 'rot', .02, d)
    for i in range(4): x = (i - 1.5) * .022; A(S, path([(x, -.18, .038), (x * 1.3, -.25, .060 + .01 * (i % 2)), (x * 1.4, -.30, .030)], [.012, .010, .005]), 'rot', .005)
    A(S, path([(.035, -.13, .04), (.075, -.17, .05), (.085, -.22, .035)], [.013, .011, .005]), 'rot', .006)
@model('handup', 2200, 256, .0085, .35, .6, 1.5, blood=.4)
def handup(S):   # 泥や墓土から突き出た腕
    d = wrinkle(.005, 24); A(S, path([(.05, .05, -.25), (.02, .02, .15), (-.02, -.02, .42), (.0, -.05, .60)], [.050, .044, .036, .026]), 'rot', .02, d); A(S, ell((0, -.06, .66), (.044, .022, .055)), 'rot', .02, d); A(S, ell((0, 0, .0), (.22, .20, .05)), 'soil', .03, rough(.03, 9)); A(S, rcone((.03, .02, .16), (-.01, -.01, .36), .046, .044), 'cloth', .004, lambda p: .010 * np.sin(p[..., 2] * 60))
    for i in range(4): x = (i - 1.5) * .024; b = i % 2; A(S, path([(x, -.06, .70), (x * 1.8, -.07 - .02 * b, .79 + .02 * b), (x * 2.1, -.12 - .02 * b, .84)], [.0125, .0105, .004]), 'rot', .005)
    A(S, path([(.04, -.05, .63), (.085, -.07, .69), (.085, -.11, .74)], [.0135, .0115, .005]), 'rot', .006)
@model('shroud', 3000, 512, .013, .15, .6, 1.5, blood=.55)
def shroud(S):   # 布にくるまれ、縄で縛られた亡骸（横たわる）
    f = lambda p: .012 * np.sin(p[..., 1] * 26 + 5 * np.sin(p[..., 0] * 9)) + .010 * (fbm(p, 9, 3) - .5); A(S, ell((0, -.72, .13), (.115, .135, .115)), 'wrap', .08, f); A(S, ell((0, -.36, .14), (.215, .30, .135)), 'wrap', .09, f); A(S, ell((0, .08, .13), (.175, .32, .115)), 'wrap', .09, f); A(S, ell((0, .52, .11), (.13, .36, .095)), 'wrap', .09, f); A(S, ell((0, .86, .14), (.10, .08, .125)), 'wrap', .07, f)
    for y, r in ((-.56, .15), (-.24, .215), (.06, .185), (.38, .15), (.70, .12)): A(S, torus((0, y, .125), r, .011, (pi / 2, 0, 0), (1, .66, 1)), 'wood', .004)
    for x, y in ((-.035, -.80), (.035, -.80)): A(S, ell((x, y + .02, .235), (.022, .026, .02)), 'dark', .012, sub=True)
    A(S, ell((0, -.70, .245), (.030, .022, .016)), 'dark', .012, sub=True)
if __name__ == '__main__':
    out = '/home/claude/hex86h/godot/assets/m4'
    for n in sys.argv[1].split(','):
        try: (C[n](n, out) if n in C else W[n](out))
        except Exception: print('FAIL', n); traceback.print_exc()
