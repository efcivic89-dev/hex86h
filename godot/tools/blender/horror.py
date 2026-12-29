"""鍛冶場・鍛冶屋・新しい怪異・技の部品"""
import sys, traceback, os
import cat, world, hum, sc
from cat import *
from cat import H, C, _hc
from hum import rotface, strands, face, _hc
from world import model, W, A, bx, rough, beam, plankd, brickd, chains, wheel, half, ragtop
import gear
MATS['coal'] = sc.MATS['coal'] = ((.03, .026, .024), (.012, .01, .01), .9, 0, 0, (.5, 0, .5, .2))
MATS['hot'] = sc.MATS['hot'] = ((1, .34, .04), (1, .10, .01), .7, 0, .9, (.4, 0, 0, .3))
# ---------------- 鍛冶屋
def smith_x(S):
    B = S.B; hz, tz, nz = B['hips'][0][2], B['chest'][0][2], B['neck'][0][2]; d = wrinkle(.004, 16)
    S.add(ell((0, -.135, tz + .02), (.155, .055, .20)), 'leather', 'chest', k=.02, d=d); S.add(disp(rbox((0, -.205, hz - .16), (.185, .016, .34), .01, (-.10, 0, 0)), lambda p: .010 * np.sin(p[..., 0] * 34)), 'leather', 'hips', k=.02, w=leg_w(S, hz)); S.add(torus((0, .0, hz + .09), .215, .022, None, (1, .92, 1.5)), 'leather', 'hips', k=.006); S.mir(lambda s: path([(s * .10, -.13, tz + .20), (s * .09, -.05, nz + .01), (s * .05, .09, nz)], [.014, .014, .012]), 'leather', 'chest', k=.006)
    p, q = P_(B, 'hand_R'), P_(B, 'hand_R', 1); c = p * .45 + q * .55 + V(.018, 0, 0); a = V(0, -.985, .17)
    S.add(rcone(c - a * .12, c + a * .30, .015, .014), 'wood', 'hand_R', k=.002); S.add(rbox(c + a * .32, (.042, .040, .085), .008, (.17, 0, 0)), 'iron', 'hand_R', k=.002)
    S.mir(lambda s: ell(tuple(P_(B, 'fore_L' if s > 0 else 'fore_R') * .4 + P_(B, 'hand_L' if s > 0 else 'hand_R') * .6), (.062, .062, .075)), 'leather', 'fore_#', k=.012)
C['vil_smith'] = H('skin', '#8a6248', head='face', headk=dict(hair=None, beard=2.0, eye='dark'), hairc='#5a2a16', torso='shirt', cloth='#3a3230', extra=smith_x, bulk=1.34, belly=.8, musc=1.0, wp=None, tri=5200, blood=0, gaunt=0, hunch=.10)
@model('forge', 12000, 1024, .026, .12, .7, 2.0, mats={'hot': MATS['hot'], 'coal': MATS['coal']}, blood=.0)
def forge(S):
    # 炉
    d = brickd(.03, (.42, .42, .2), .05); bx(S, (-1.05, .55, .5), (.75, .6, .5), 'brick', d); bx(S, (-1.05, .85, 1.5), (.72, .32, .75), 'brick', d); A(S, rcone((-1.05, .85, 2.0), (-1.0, .85, 3.85), .42, .32), 'brick', .04, d); bx(S, (-1.05, .40, 1.28), (.48, .40, .30), 'dark', sub=True, k=.02); A(S, ell((-1.05, .42, 1.02), (.46, .36, .12)), 'coal', .03, rough(.05, 9)); [A(S, ell((-1.05 + .3 * cos(i * 2.4) * (i / 9) ** .5, .36 + .24 * sin(i * 2.4) * (i / 9) ** .5, 1.10), (.09, .08, .06)), 'hot' if i % 3 else 'coal', .01, rough(.02, 9)) for i in range(10)]; A(S, rcone((-1.05, .06, 1.10), (-1.05, .5, 1.12), .012, .02), 'hot'); A(S, torus((-1.05, .10, 1.66), .5, .07, (pi / 2, 0, 0)), 'stone', .02, rough(.02, 8))
    # ふいご
    A(S, half(ell((-2.05, .6, .95), (.36, .30, .26)), lambda p: p[..., 0] * 0 + 1), 'leather', .02, lambda p: .02 * np.sin(p[..., 2] * 46)); bx(S, (-2.05, .6, 1.2), (.38, .3, .025), 'plank', rot=(0, -.12, 0)); bx(S, (-2.05, .6, .70), (.38, .3, .025), 'plank'); beam(S, (-2.4, .6, 1.24), (-2.85, .6, 1.42), .035); [beam(S, (-2.05 + sx * .3, .6 + sy * .22, 0), (-2.05 + sx * .3, .6 + sy * .22, .72), .04) for sx in (1, -1) for sy in (1, -1)]
    # 金床
    A(S, rcone((.25, -.55, -.02), (.25, -.55, .50), .33, .28), 'bark', .02, lambda p: .02 * np.sin(np.arctan2(p[..., 1] + .55, p[..., 0] - .25) * 11)); bx(S, (.25, -.55, .54), (.20, .13, .05), 'iron'); bx(S, (.25, -.55, .64), (.11, .08, .08), 'iron', k=.03); bx(S, (.27, -.55, .77), (.26, .105, .06), 'iron', k=.02, rd=.012); A(S, path([(0.02, -.55, .775), (-.18, -.55, .785), (-.34, -.55, .80)], [.085, .06, .008]), 'iron', .02); bx(S, (.30, -.55, .842), (.24, .028, .010), 'hot')
    # 水おけ・武器かけ・屋根
    A(S, rcone((1.15, -.35, 0), (1.15, -.35, .62), .30, .36), 'plank', .0, lambda p: .012 * np.abs(np.sin(np.arctan2(p[..., 1] + .35, p[..., 0] - 1.15) * 7))); A(S, rcone((1.15, -.35, .5), (1.15, -.35, .8), .30, .33), 'dark', sub=True); [A(S, torus((1.15, -.35, z), r, .022), 'rust') for z, r in ((.14, .32), (.48, .35))]
    beam(S, (.9, 1.0, 0), (.9, 1.0, 1.55), .05); beam(S, (2.3, 1.0, 0), (2.3, 1.0, 1.55), .05); [beam(S, (.85, 1.0, z), (2.35, 1.0, z), .045) for z in (.5, 1.35)]
    for i in range(5): x = 1.05 + i * .28; S.mesh(m_blade([(x - .028, .42), (x + .028, .42), (x + .024, 1.38), (x, 1.5), (x - .024, 1.38)], .010, .6, TR((0, .90, 0))), 'steel', 'root') if i % 2 == 0 else (A(S, rcone((x, .9, .2), (x, .9, 1.5), .018, .016), 'wood'), bx(S, (x, .9, 1.42), (.10, .02, .11), 'iron')); (A(S, rcone((x, .9, .16), (x, .9, .42), .014, .014), 'leather'), bx(S, (x, .9, .42), (.075, .018, .014), 'iron')) if i % 2 == 0 else 0
    for x, y in ((-2.0, .02), (2.45, .02), (2.45, 1.35), (-2.0, 1.40)): beam(S, (x, y, 0), (x, y, 2.55 + (y > 1) * .25), .085)
    for x in (-2.0, 2.45): beam(S, (x, -.25, 2.52), (x, 1.55, 2.86), .07)
    R = S.R
    for i in range(15): x = -2.2 + i * .335; (i in (4, 5, 11)) or bx(S, (x, .68 + .10 * R.random(), 2.76), (.155, .92 + .12 * R.random(), .024), 'plank', plankd(.2, .012), rot=(.187, .02 * (R.random() - .5), .03 * (R.random() - .5)))
    chains(S, [(1.9, -.10, 2.50), (1.9, -.10, 1.90)], 'iron', 'root', .045, .014); world.lantern_w(S, (1.9, -.10, 1.73)); skull_ornament(S, (.2, -.14, 2.62), 3.0, 'root')
# ---------------- 怪異
def onryo_x(S): strands(S, 26, 1.05, .62, front=True, cap=True)
C['ev_onryo'] = H('pale', '#a8a29c', head='rot', headk=dict(jaw=1.9, hair=30), hairc='#070608', torso='robe2', cloth='#bdb8b0', gaunt=.9, musc=0, arm=1.28, hand=1.35, hunch=1.05, style='imp', reach=.75, eye='#e8e8e0', blood=.55, dirt=.9, tri=5600, extra=onryo_x)
C['ev_stalker'] = H('pale', '#3a3634', head='blank', torso='wrap', cloth='#14110f', gaunt=1.0, musc=0, leg=1.75, tor=1.25, arm=1.95, hand=1.8, hs=1.0, sh=.9, hunch=.42, style='zombie', eye='#ffffff', blood=.35, dirt=.9, tri=6000, h=.017)
C['ev_cultist'] = H('dark', head='hood', headk=dict(peak=.9), torso='robe', cloth='#3a0a0c', robe_over='cloth2', cloth2='#120608', eye='#ff3010', gaunt=.5, musc=0, hunch=.16, blood=.3, skullbelt=True)
def mimic_x(S):   # 縦に割れた頭：左右の半分が開き、割れ目に歯が並ぶ
    c = _hc(S) + V(0, -.005, .02)
    for s in (1, -1):
        q = lambda x, y, z: tuple(c + V(s * (x + .052 + .030 * max(0, z / .1 + .35)), y, z)); S.add(ell(q(.028, .01, .02), (.050, .092, .100), (0, s * .28, 0)), 'pale', 'head', k=.012, d=wrinkle(.002, 26)); S.add(ell(q(.026, -.052, -.060), (.032, .040, .040), (0, s * .2, 0)), 'pale', 'head', k=.02); S.add(ell(q(.040, -.075, .012), (.018, .020, .014)), 'dark', 'head', k=.004, sub=True); S.add(ell(q(.040, -.066, .012), .012), 'white' if 'white' in S.mats else 'bone', 'head', k=.001); S.add(path([q(-.004, -.085, .10), q(-.010, -.095, .02), q(-.004, -.075, -.075)], [.016, .020, .014]), 'flesh', 'head', k=.01); S.add(ell(q(.034, .03, .062), (.052, .078, .060), (0, s * .3, 0)), 'hair', 'head', k=.006, d=fur(.006, 26))
        for i in range(9): z = .095 - i * .021; b = V(*q(-.012, -.088 + abs(i - 4) * .004, z)); S.add(rcone(b, b + V(-s * (.026 + .012 * (i % 3 == 1)), -.012, -.004), .0062, .0006), 'teeth', 'head', k=.002)
    S.add(path([c + V(0, .02, -.10), c + V(.004, -.07, -.02), c + V(-.012, -.15, .03), c + V(.012, -.21, -.02)], [.030, .022, .016, .003]), 'flesh', 'head', k=.01, d=rough(.003, 30)); S.add(ell(c + V(0, .03, -.02), (.045, .06, .085)), 'dark', 'head', k=.006)
C['ev_mimic'] = H('pale', '#b09a88', head='none', torso='shirt', cloth='#4a4238', gaunt=.6, musc=0, arm=1.25, hand=1.5, hunch=.30, style='imp', reach=.5, blood=1.0, tri=5600, extra=mimic_x)
@model('well', 7000, 1024, .02, .55, .6, 1.8, cell=(.42, .42, .22), blood=.25)
def well(S):
    d = brickd(.028, (.42, .42, .22), .05); A(S, half(rcone((0, 0, -.05), (0, 0, .82), 1.02, .95), ragtop(.76, .12)), 'brick', 0, d); A(S, rcone((0, 0, .02), (0, 0, 1.2), .74, .70), 'dark', sub=True, k=.01)
    for i in range(13): a = i / 13 * T2; bx(S, (cos(a) * .86, sin(a) * .86, .80), (.19, .15, .07), 'stone', rough(.025, 8), rot=(.1 * sin(i * 3), .08 * cos(i * 5), a), rd=.04)
    beam(S, (-.95, 0, 0), (-1.05, .02, 2.15), .08); beam(S, (.95, 0, 0), (.98, -.03, 1.45), .08); beam(S, (-1.1, 0, 2.02), (.99, -.05, 1.38), .06); A(S, rcone((-.35, 0, 1.79), (.35, 0, 1.57), .10, .10), 'wood', 0, lambda p: .012 * np.sin(p[..., 0] * 120)); A(S, path([(.0, 0, 1.68), (.02, .02, .9), (.05, .0, .3)], [.016] * 3), 'linen' if 'linen' in MATS else 'leather')
    for i in range(18): a = -1.9 + i * .05; A(S, path([(cos(a) * .72, sin(a) * .72, .72), (cos(a) * .90, sin(a) * .90, .90), (cos(a) * 1.04, sin(a) * 1.04, .55), (cos(a + .1) * 1.10, sin(a + .1) * 1.10, .12 + .2 * S.R.random())], [.010, .012, .010, .004]), 'hair', .006)
    A(S, ell((0, 0, .20), (.70, .70, .03)), 'dark')
@model('pram', 5200, 512, .010, .05, .35, 1.4, blood=.2)
def pram(S):
    A(S, half(ell((0, 0, .78), (.30, .52, .30)), lambda p: .84 - p[..., 2]), 'leather', .01, wrinkle(.006, 14)); A(S, ell((0, -.02, .86), (.24, .44, .20)), 'dark', sub=True, k=.008); A(S, half(half(ell((0, .20, .84), (.31, .36, .42)), lambda p: p[..., 1] - .10 - (p[..., 2] - .84) * -.25), lambda p: p[..., 2] - .80), 'cloth2', .006, lambda p: .016 * np.sin(np.arctan2(p[..., 2] - .84, p[..., 1] - .1) * 11)); A(S, ell((0, .10, .86), (.25, .30, .33)), 'dark', sub=True, k=.006)
    A(S, torus((0, 0, .82), .30, .014, None, (1, 1.72, 1)), 'bronze' if 'bronze' in MATS else 'gold'); [wheel(S, (sx * .33, sy * .36, .27), .26, 'iron', 10, .016) for sx in (1, -1) for sy in (1, -1)]; [A(S, rcone((-.34, sy * .36, .27), (.34, sy * .36, .27), .014, .014), 'iron') for sy in (1, -1)]; [A(S, path([(sx * .24, sy * .36, .27), (sx * .27, sy * .22, .42), (sx * .20, sy * .1, .52)], [.014, .016, .014]), 'iron') for sx in (1, -1) for sy in (1, -1)]
    A(S, path([(-.20, .45, .74), (-.21, .78, 1.02), (.21, .78, 1.02), (.20, .45, .74)], [.013] * 4), 'iron'); A(S, ell((0, -.18, .80), (.20, .28, .08)), 'white' if 'white' in MATS else 'cloth', .02, wrinkle(.012, 12)); A(S, ell((0, .16, .84), (.085, .09, .09)), 'dark'); [A(S, ell((s * .03, .075, .86), (.012, .010, .012)), 'eyered') for s in (1, -1)]
@model('maw', 8000, 1024, .018, .0, .7, 1.8, blood=.9)
def maw(S):
    A(S, torus((0, 0, .02), 1.12, .24, None, (1, 1, .9)), 'flesh', .03, lambda p: rough(.05, 5)(p) + .02 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 26)); A(S, torus((0, 0, -.10), .84, .20, None, (1, 1, 1)), 'flesh', .05, rough(.04, 7)); A(S, ell((0, 0, -.35), (.80, .80, .22)), 'dark', .02)
    for ring, n, L, r in ((1.02, 21, .52, .075), (.80, 17, .40, .06)):
        for i in range(n): a = i / n * T2 + ring; o = V(cos(a), sin(a), 0); l = L * (.65 + .5 * S.R.random()); A(S, path([o * ring + V(0, 0, .02), o * (ring - .05) + V(0, 0, l * .6), o * (ring - .30) + V(0, 0, l)], [r, r * .72, .004]), 'teeth', .012, rough(.006, 14))
    A(S, path([(0, 0, -.2), (.15, -.1, .15), (-.10, -.25, .42), (.05, -.55, .50)], [.20, .17, .13, .03]), 'flesh', .04, rough(.02, 9))
# ---------------- 技の部品
FXM = {'ice': ((.42, .68, .92), (.16, .36, .66), .10, 0, .22, (0, 0, .2, 0))}
@model('fx_shard', 500, 256, .006, 0, .1, .3, mats=FXM)
def fx_shard(S): S.mesh(m_lathe([(0, .001), (.18, .075), (.62, .060), (1, .001)], 6, (0, .38, 0), (0, -.52, 0)), 'ice', 'root'); [S.mesh(m_lathe([(0, .02), (.3, .03), (1, .001)], 5, (0, .1, 0), (cos(a) * .15, .34, sin(a) * .15)), 'ice', 'root') for a in np.arange(4) / 4 * T2]
@model('fx_spikes', 1600, 512, .010, 0, .3, .5, mats=FXM)
def fx_spikes(S):
    for i in range(19): a = i * 2.4; r = .20 * i ** .5; l = 1.25 * (1 - r / 1.3) + .35 * S.R.random(); d = V(cos(a), sin(a), 0); S.mesh(m_lathe([(0, .11), (.55, .075), (1, .001)], 6, tuple(d * r * .8 + V(0, 0, -.1)), tuple(d * (r * 1.35 + .10) + V(0, 0, l))), 'ice', 'root')
@model('fx_bone', 700, 256, .006, 0, .2, .6)
def fx_bone(S): A(S, disp(path([(0, .5, 0), (.01, .1, .0), (0, -.35, 0)], [.045, .034, .042]), lambda p: .006 * np.sin(p[..., 1] * 60)), 'bone'); S.mesh(m_lathe([(0, .05), (.2, .07), (1, .001)], 6, (0, -.30, 0), (0, -.75, 0)), 'bone', 'root'); [A(S, path([(0, y, 0), (s * .08, y + .08, 0), (s * .10, y + .20, 0)], [.022, .016, .002]), 'bone', .004) for s in (1, -1) for y in (-.12, .08)]
@model('fx_arrow', 260, 128, .005, 0, .1, .4)
def fx_arrow(S): S.mesh(m_lathe([(0, .012), (1, .012)], 6, (0, .42, 0), (0, -.32, 0)), 'wood', 'root'); S.mesh(m_lathe([(0, .012), (.15, .038), (1, .001)], 4, (0, -.30, 0), (0, -.48, 0)), 'steel', 'root'); [A(S, rbox((0, .34, 0), (.055 if k else .004, .075, .004 if k else .055), .002), 'cloth', .001) for k in (0, 1)]
# ---------------- 顔の大写し
# ---------------- 顔の大写し（専用に細かく彫る）
def scare(nm, fn, box, d, lights, mats={}):
    def go(out):
        reset(); r = np.random.default_rng(len(nm)); sc.RNG = hum.RNG = r; M = {'glow': ((.85, .84, .78), (.55, .50, .45), .12, 0, .0, (0, 0, 0, 0)), **mats}; S = Sculpt(bones(1, 1, 1, 1, 1), .0032, M, 3); S.hs = 1.0; S.ao = .10; S.bd = .22; fn(S); f = gear.icon_cb('scare_' + nm, dict(dir=d, box=box, res=900, amb=.03, lights=lights))
        class Stop(Exception): pass
        def cb(*a): f(*a); raise Stop
        S.icon = cb
        try: finish(S, 'scare', '/tmp/gx', 900, 64, blood=.5, ground=0, dirt=.6, seed=2)
        except Stop: print('SCARE', nm, flush=True)
    return go
def sf_onryo(S):
    c = _hc(S); S.add(ell(c + V(0, .026, .052), (.084, .096, .084)), 'hair', 'head', k=.004, d=fur(.008, 30, (0, .3, -1))); rotface(S, 'pale', 1.0, jaw=2.1, eye='glow', hair=0, eyes=.0175); S.mir(lambda s: ell(c + V(s * .030, -.099, .006), (.0055, .0045, .0055)), 'dark', 'head', k=.0005); S.add(rcone(c + V(0, .02, -.08), c + V(0, .03, -.30), .055, .075), 'pale', 'neck', k=.03, d=wrinkle(.004, 20)); R = np.random.default_rng(4)
    for i in range(30):
        a = -.12 * pi + i / 29 * 1.24 * pi; x, y = cos(a), sin(a); l = .30 + .16 * R.random(); S.add(path([c + V(x * .05, y * .06 + .01, .125), c + V(x * .088, y * .10 + .01, .04), c + V(x * .098, y * .10 + .005, -.10), c + V(x * (.10 + .03 * R.random()), y * .10, -.10 - l)], [.013, .015, .011, .002]), 'hair', 'head', k=.003)
    for x, e in ((-.062, -.20), (-.040, -.12), (.018, -.05), (.052, -.24), (.070, -.16)): S.add(path([c + V(x * .5, -.075, .125), c + V(x, -.118, .06), c + V(x * 1.05, -.128, -.03), c + V(x * .9 + .01, -.125, e)], [.006, .0055, .0045, .001]), 'hair', 'head', k=.002)
def sf_girl(S):
    c = _hc(S); face(S, 'pale', 1.0, 'long', fem=True, eye='dark'); S.mir(lambda s: ell(c + V(s * .031, -.094, .008), (.022, .018, .024)), 'dark', 'head', k=.004, sub=True); S.mir(lambda s: ell(c + V(s * .031, -.080, .008), (.017, .010, .019)), 'dark', 'head', k=.002); S.mir(lambda s: path([c + V(s * .031, -.092, -.010), c + V(s * .036, -.090, -.045), c + V(s * .034, -.082, -.085)], [.007, .005, .002]), 'dark', 'head', k=.004)
    S.add(path([c + V(-.062, -.066, -.030), c + V(-.030, -.100, -.056), c + V(0, -.108, -.064), c + V(.030, -.100, -.056), c + V(.062, -.066, -.030)], [.006, .011, .014, .011, .006]), 'dark', 'head', k=.004, sub=True); [S.add(rcone(c + V(x, -.094 + abs(x) * .45, -.052 + abs(x) * .35), c + V(x, -.098 + abs(x) * .45, -.068 + abs(x) * .35), .0052, .0010), 'teeth', 'head', k=.001) for x in np.linspace(-.046, .046, 11)]; S.add(rcone(c + V(0, .02, -.08), c + V(0, .03, -.30), .045, .07), 'pale', 'neck', k=.03)
def sf_mimic(S): mimic_x(S); c = _hc(S); S.add(rcone(c + V(0, .02, -.08), c + V(0, .03, -.30), .055, .085), 'flesh', 'neck', k=.03, d=wrinkle(.005, 20))
UL = lambda c1, c2: (((-.5, -1.3, 1.5), 60, c1, .6), ((1.5, .9, .5), 30, c2, .8), ((-1.8, .3, -.6), 34, c2, .8))
SC = {'onryo': scare('onryo', sf_onryo, ((0, -.05, 1.615), .40), (.10, -1, -.10), UL((.75, .9, 1), (.35, .5, 1))), 'mimic': scare('mimic', sf_mimic, ((0, -.05, 1.64), .46), (.06, -1, -.06), UL((1, .85, .7), (1, .2, .1))), 'girl': scare('girl', sf_girl, ((0, -.05, 1.64), .36), (.06, -1, .04), UL((.9, .95, 1), (.8, .15, .1)))}
if __name__ == '__main__':
    out = '/home/claude/hex86h/godot/assets/m4'
    for n in sys.argv[1].split(','):
        try:
            if n in SC: SC[n](out)
            elif n in C: C[n](n, out)
            else: W[n](out)
        except Exception: print('FAIL', n); traceback.print_exc()
