"""地形とダンジョンの部品：崖の岩・橋・石段・壁の装飾・部屋の置物"""
import sys, os, traceback
import world, sc
from world import *
from world import model, W, A, bx, rough, beam, plankd, brickd, chains, half, ragtop
S1 = dict(moss=.55, ao=.55, bd=1.8, blood=0, ground=.35)
def crag(S, seed, wide=.82):   # 縦に割れた岩の柱の集まり。高さ約1.6、正面は-Y
    R = np.random.default_rng(seed); st = lambda p: .040 * np.abs(np.sin(p[..., 2] * 9 + fbm(p, 2.2, 2) * 6)) + rough(.07, 4)(p) + rough(.022, 13)(p)
    for i in range(7):
        x = -wide + i * wide / 3 + .10 * (R.random() - .5); y = .16 + .26 * R.random() - .10 * (i % 2); h = 1.45 + .42 * R.random(); w = .23 + .10 * R.random(); A(S, rcone((x, y, -.35), (x + .10 * (R.random() - .5), y + .22, h), w * 1.35, w * .80), 'stone', .035, st)
    for i in range(6): x = -wide + R.random() * wide * 2; A(S, ell((x, -.18 + .12 * R.random(), .02 + .12 * R.random()), (.17 + .10 * R.random(), .15, .15 + .10 * R.random())), 'stone', .03, rough(.05, 6))
    A(S, rbox((0, .45, .60), (wide, .22, .95), .08), 'stone', .05, st)
for k in range(3): model('cliff%d' % k, 460, 256, .028, seed=k, **S1)(lambda S, k=k: crag(S, 11 + k * 7))
@model('bridge', 620, 256, .016, .15, .5, 1.4, blood=.05)
def bridge(S):   # 進む向き=X、長さ1.02、幅2.4
    for i in range(4): x = -.38 + i * .255; bx(S, (x, .02 * (i % 2), .02 + .012 * (i % 3)), (.112, 1.17 - .05 * (i % 3), .030), 'plank', plankd(.16, .010), rot=(.012 * (i - 1.5), 0, .02 * ((i * 7) % 3 - 1)), rd=.012)
    for s in (1, -1): beam(S, (-.51, s * .92, -.10), (.51, s * .92, -.10), .075); beam(S, (0, s * 1.14, -.25), (0, s * 1.16, .82), .055); A(S, path([(-.51, s * 1.15, .74), (-.25, s * 1.15, .66), (0, s * 1.15, .78), (.25, s * 1.15, .66), (.51, s * 1.15, .74)], [.026] * 5), 'linen' if 'linen' in MATS else 'leather', .004, lambda p: .004 * np.sin(p[..., 0] * 90)); A(S, torus((0, s * 1.15, .74), .062, .018), 'leather')
    beam(S, (0, -1.1, -.20), (0, 1.1, -.20), .07)
@model('bridge_s', 620, 256, .018, .35, .55, 1.6)
def bridge_s(S):
    d = brickd(.018, (.34, .30, .20), .03); bx(S, (0, 0, -.12), (.515, 1.18, .16), 'brick', d)
    for s in (1, -1): bx(S, (0, s * 1.12, .16), (.515, .10, .13), 'stone', rough(.018, 9)); bx(S, (0, s * 1.12, .34), (.13, .14, .30), 'stone', rough(.018, 9)); bx(S, (0, s * 1.12, .66), (.16, .17, .045), 'stone', rough(.012, 9)); A(S, half(ell((0, s * 1.0, -.30), (.52, .30, .55)), lambda p: -.20 - p[..., 2]), 'brick', .02, d)
@model('steps', 1500, 512, .022, .30, .55, 1.6)
def steps(S):   # +Yへ登る。奥行3、高さ1.2、幅2.7
    for i in range(6): bx(S, (0, -1.25 + i * .5, .10 + i * .2 - .5), (1.34, .27, .50), 'stone', rough(.018, 8), rd=.03)
    for s in (1, -1): bx(S, (s * 1.42, 0, .30), (.15, 1.55, .20), 'stone', rough(.02, 8), rot=(.38, 0, 0)); bx(S, (s * 1.42, -1.42, .28), (.20, .20, .42), 'stone', rough(.02, 8)); A(S, ell((s * 1.42, -1.42, .82), .17), 'stone', .02, rough(.02, 9)); bx(S, (s * 1.42, 1.45, 1.30), (.20, .20, .42), 'stone', rough(.02, 8)); A(S, ell((s * 1.42, 1.45, 1.84), .17), 'stone', .02, rough(.02, 9))
# ------------------------------------------------ 壁の部品（正面は-Y、壁の面は y=0、幅1マス）
@model('wtrim', 420, 256, .016, .15, .55, 1.5)
def wtrim(S):   # 腰の帯と上の縁
    bx(S, (0, -.05, .14), (.505, .09, .15), 'stone', rough(.014, 9), rd=.02); A(S, rcone((-.505, -.06, .34), (.505, -.06, .34), .055, .055), 'stone', .01, rough(.008, 12)); bx(S, (0, -.05, 2.24), (.505, .11, .10), 'stone', rough(.014, 9), rd=.02); A(S, rcone((-.505, -.06, 2.10), (.505, -.06, 2.10), .05, .05), 'stone', .01, rough(.008, 12)); [bx(S, (x, -.07, 2.02), (.05, .07, .06), 'stone', rough(.006, 12)) for x in (-.38, -.13, .13, .38)]
@model('buttress', 1300, 512, .020, .30, .55, 1.7)
def buttress(S):   # 半分埋まった柱と、燭台を持つ骸骨の持ち送り
    d = brickd(.018, (.32, .32, .22), .03); bx(S, (0, -.10, .22), (.34, .30, .24), 'stone', rough(.018, 8)); bx(S, (0, -.08, 1.15), (.24, .22, .85), 'brick', d); [A(S, rcone((x, -.30, .45), (x, -.30, 1.92), .055, .055), 'stone', .012, rough(.008, 12)) for x in (-.15, 0, .15)]; bx(S, (0, -.12, 2.03), (.33, .30, .10), 'stone', rough(.015, 8)); bx(S, (0, -.14, 2.24), (.40, .36, .12), 'stone', rough(.018, 8)); skull_ornament(S, (0, -.44, 2.06), 1.35, 'root')
@model('arch', 2400, 512, .024, .30, .55, 1.7)
def arch(S):   # くぐれる門（幅2.6、進む向き=Y）
    d = brickd(.022, (.40, .40, .24), .035)
    for s in (1, -1): bx(S, (s * 1.62, 0, .22), (.36, .42, .24), 'stone', rough(.02, 8)); bx(S, (s * 1.62, 0, 1.25), (.27, .32, .95), 'brick', d); bx(S, (s * 1.60, 0, 2.18), (.36, .42, .10), 'stone', rough(.02, 8)); skull_ornament(S, (s * 1.60, -.42, 1.55), 1.5, 'root')
    for i in range(11): a = pi * (i + .5) / 11; bx(S, (cos(a) * 1.55, 0, 2.28 + sin(a) * .85), (.235, .34, .20), 'stone', rough(.018, 8), rot=(0, pi / 2 - a, 0), rd=.03)
    skull_ornament(S, (0, -.38, 3.10), 2.4, 'root')
@model('alcove', 1500, 512, .020, .20, .7, 1.6, blood=.15)
def alcove(S):   # 壁のくぼみに積まれた骸骨
    bx(S, (0, -.05, 1.12), (.50, .10, .72), 'stone', rough(.018, 8)); A(S, rbox((0, -.10, 1.02), (.36, .13, .44), .04), 'dark', .01, sub=True); A(S, ell((0, -.10, 1.44), (.36, .13, .24)), 'dark', .01, sub=True); R = np.random.default_rng(5)
    for i in range(9): skull_ornament(S, (-.24 + (i % 4) * .16 + .03 * R.random(), -.09, .70 + .17 * (i // 4)), 1.05, 'root')
    for i in range(6): z = .60 + .02 * i; A(S, path([(-.30 + .1 * i, -.12, z), (-.12 + .08 * i, -.16, z + .03)], [.022, .022]), 'bone', .004)
@model('wbanner', 380, 256, .012, .0, .3, 1.2, blood=.35)
def wbanner(S): A(S, rcone((-.40, -.12, 2.02), (.40, -.12, 2.02), .022, .022), 'iron'); A(S, disp(half(rbox((0, -.12, 1.38), (.31, .012, .64), .006), lambda p: p[..., 2] - .92 - .16 * np.abs(np.sin(p[..., 0] * 9)) + .14), lambda p: .018 * np.sin(p[..., 0] * 17)), 'cloth2'); A(S, torus((0, -.142, 1.55), .13, .016, (pi / 2, 0, 0)), 'gold', .002); A(S, ell((0, -.145, 1.55), (.05, .010, .07)), 'gold', .002)
@model('grate', 520, 256, .012, .0, .4, 1.2, blood=.2)
def grate(S):   # 鉄格子の牢
    [A(S, rcone((x, -.05, .02), (x, -.05, 1.95), .022, .022), 'rust', .002, rough(.004, 20)) for x in np.linspace(-.44, .44, 7)]; [bx(S, (0, -.05, z), (.50, .022, .035), 'rust') for z in (.12, 1.05, 1.92)]; bx(S, (0, .02, 1.0), (.50, .02, 1.0), 'dark'); bx(S, (.30, -.09, 1.05), (.07, .03, .09), 'iron')
@model('column', 1500, 512, .022, .30, .55, 1.7)
def column(S):
    bx(S, (0, 0, .12), (.46, .46, .14), 'stone', rough(.02, 7)); A(S, torus((0, 0, .32), .34, .075), 'stone', .02, rough(.012, 10)); A(S, rcone((0, 0, .3), (0, 0, 2.75), .31, .27), 'stone', .02, lambda p: .022 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 12) + rough(.014, 9)(p)); A(S, torus((0, 0, 2.70), .30, .06), 'stone', .02, rough(.012, 10)); bx(S, (0, 0, 2.92), (.44, .44, .15), 'stone', rough(.02, 7)); [skull_ornament(S, (cos(a) * .33, sin(a) * .33, 2.55), 1.0, 'root') for a in (-pi / 2, 0, pi / 2, pi)]
@model('column_b', 1100, 512, .024, .45, .55, 1.7)
def column_b(S): bx(S, (0, 0, .12), (.46, .46, .14), 'stone', rough(.02, 7)); A(S, half(rcone((0, 0, .2), (0, 0, 1.6), .31, .28), ragtop(1.05, .5)), 'stone', .02, lambda p: .022 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 12) + rough(.02, 8)(p)); A(S, rcone((.75, -.35, .24), (1.75, .15, .22), .29, .26), 'stone', 0, lambda p: .022 * np.sin(p[..., 2] * 40) + rough(.02, 8)(p)); [A(S, ell((.4 + .3 * i, .5 - .3 * i, .08), (.15, .12, .11)), 'stone', .0, rough(.05, 6)) for i in range(4)]
@model('sarcoph', 2200, 512, .020, .20, .55, 1.6)
def sarcoph(S):   # 横たわる像の石棺
    bx(S, (0, 0, .12), (.52, 1.05, .12), 'stone', rough(.02, 8)); bx(S, (0, 0, .46), (.42, .95, .26), 'stone', rough(.014, 9)); bx(S, (0, 0, .76), (.50, 1.02, .07), 'stone', rough(.014, 9)); [skull_ornament(S, (s * .43, y, .46), 1.2, 'root') for s in (1, -1) for y in (-.55, 0, .55)]
    A(S, ell((0, .05, .90), (.24, .62, .13)), 'stone', .03, rough(.012, 12)); A(S, ell((0, .74, .96), (.12, .13, .12)), 'stone', .03); A(S, ell((0, .22, 1.0), (.19, .12, .07)), 'stone', .03); A(S, rbox((0, -.18, 1.02), (.022, .46, .016), .006), 'stone', .01); A(S, rbox((0, .16, 1.03), (.11, .02, .018), .006), 'stone', .01)
@model('altar', 2400, 512, .020, .10, .6, 1.5, blood=1.0)
def altar(S):
    bx(S, (0, 0, .10), (1.05, .62, .11), 'stone', rough(.018, 8)); bx(S, (0, 0, .48), (.78, .40, .30), 'brick', brickd(.018, (.34, .34, .20), .03)); bx(S, (0, 0, .84), (1.0, .55, .08), 'stone', rough(.014, 9)); A(S, half(rbox((0, -.30, .62), (.40, .30, .28), .02), lambda p: p[..., 2] - .42 - .1 * np.sin(p[..., 0] * 11)), 'cloth2', .004, lambda p: .012 * np.sin(p[..., 0] * 22)); skull_ornament(S, (-.55, 0, 1.0), 2.0, 'root')
    for x, y, h in ((.62, .1, .26), (.78, -.12, .18), (.50, -.15, .14), (-.82, .2, .22)): A(S, rcone((x, y, .9), (x, y, .92 + h), .045, .040), 'bone', .01); A(S, ell((x, y, .96 + h), (.016, .016, .035)), 'win')
    A(S, ell((.08, .05, .95), (.17, .17, .05)), 'gold', .004); A(S, ell((.08, .05, .99), (.13, .13, .03)), 'blood')
@model('candela', 700, 256, .012, .0, .3, 1.2)
def candela(S):
    A(S, rcone((0, 0, 0), (0, 0, .06), .22, .16), 'iron'); A(S, rcone((0, 0, .05), (0, 0, 1.35), .026, .022), 'iron', .01); A(S, ell((0, 0, .7), .05), 'iron', .01)
    for i in range(5): a = i / 5 * T2; q = V(cos(a) * .24, sin(a) * .24, 1.38); A(S, path([(0, 0, 1.15), (q[0] * .7, q[1] * .7, 1.18), tuple(q)], [.018, .016, .014]), 'iron', .006); A(S, rcone(q, q + V(0, 0, .16), .034, .030), 'bone', .003); A(S, ell(q + V(0, 0, .20), (.014, .014, .035)), 'win')
@model('shelf', 1500, 512, .016, .10, .5, 1.3)
def shelf(S):   # 朽ちた本棚
    [bx(S, (s * .92, 0, 1.0), (.05, .24, 1.0), 'plank', plankd(.2, .01)) for s in (1, -1)]; [bx(S, (0, 0, z), (.92, .23, .032), 'plank') for z in (.08, .55, 1.02, 1.49, 1.98)]; bx(S, (0, .22, 1.0), (.92, .02, 1.0), 'dark'); R = np.random.default_rng(3)
    for z in (.12, .59, 1.06, 1.53):
        x = -.84
        while x < .8:
            w = .03 + .035 * R.random(); h = .24 + .12 * R.random(); g = R.random()
            if g > .22: bx(S, (x + w, -.05 + .03 * R.random(), z + h / 2), (w * .92, .13, h / 2), ['cloth2', 'leather', 'cloth', 'leather'][int(R.random() * 4)], rot=(0, .25 * (g > .9), 0), rd=.008)
            x += w * 2 + .01
        if R.random() < .6: skull_ornament(S, (R.random() * 1.2 - .6, -.10, z + .12), 1.2, 'root')
@model('rack', 1300, 256, .016, .0, .4, 1.3, blood=1.0)
def rack(S):   # 拷問台
    beam(S, (-.42, -.95, .55), (-.42, .95, .62), .06); beam(S, (.42, -.95, .55), (.42, .95, .62), .06); [bx(S, (0, -.75 + i * .25, .60 + .01 * i), (.42, .09, .02), 'plank') for i in range(7)]; [beam(S, (x, y, 0), (x, y, .55), .05) for x in (-.42, .42) for y in (-.85, .85)]; A(S, rcone((-.55, .95, .66), (.55, .95, .66), .07, .07), 'wood'); world.wheel(S, (.62, .95, .66), .30, 'iron', 6, .02); chains(S, [(-.2, .9, .72), (-.22, .5, .66), (-.2, .2, .64)], 'rust', 'root', .03, .010); chains(S, [(.2, .9, .72), (.22, .5, .66), (.2, .2, .64)], 'rust', 'root', .03, .010)
@model('urns', 900, 256, .014, .15, .5, 1.4)
def urns(S):
    for x, y, r, h in ((0, 0, .20, .52), (.42, .12, .16, .40), (.18, -.36, .13, .32)): A(S, path([(x, y, 0), (x, y, h * .4), (x, y, h * .75), (x, y, h * .9), (x, y, h)], [r * .55, r, r * .75, r * .42, r * .55]), 'plaster', .02, rough(.008, 12)); A(S, ell((x, y, h * 1.02), (r * .42, r * .42, .05)), 'dark', .005, sub=True)
    A(S, half(ell((-.38, -.1, .10), (.17, .17, .16)), ragtop(.13, .2)), 'plaster', .0, rough(.01, 10)); [A(S, ell((-.55 + .12 * i, .15 - .1 * i, .03), (.06, .05, .02)), 'plaster', 0) for i in range(4)]
@model('chain_h', 260, 128, .012, .0, .3, 1.2, blood=.4)
def chain_h(S): chains(S, [(0, 0, 2.6), (.02, 0, 1.55)], 'rust', 'root', .045, .015); A(S, path([(.02, 0, 1.55), (.02, 0, 1.40), (.10, 0, 1.28), (.0, 0, 1.20), (-.08, 0, 1.30)], [.022, .024, .022, .018, .003]), 'iron', .006)
@model('stalag', 700, 256, .024, .30, .55, 1.6)
def stalag(S): R = np.random.default_rng(8); [A(S, rcone((x, y, -.1), (x + .05 * (R.random() - .5), y, h), r, .02), 'stone', .06, lambda p: rough(.03, 7)(p) + .012 * np.sin(p[..., 2] * 26)) for x, y, r, h in ((0, 0, .30, 1.55), (.42, .15, .22, .95), (-.35, .22, .20, .78), (.12, -.40, .18, .55), (-.30, -.28, .13, .36))]
@model('icicle', 700, 256, .022, .0, .4, 1.0)
def icicle(S): R = np.random.default_rng(4); [S.mesh(m_lathe([(0, r), (.6, r * .7), (1, .002)], 6, (x, y, -.05), (x + .12 * (R.random() - .5), y + .1 * (R.random() - .5), h)), 'ice', 'root') for x, y, r, h in ((0, 0, .22, 1.7), (.34, .1, .16, 1.1), (-.30, .16, .15, .9), (.10, -.33, .14, .7), (-.26, -.24, .10, .5), (.5, -.25, .09, .45))]
@model('reed', 200, 128, .010, .3, .2, .6)
def reed(S): R = np.random.default_rng(6); [A(S, path([(x, y, -.1), (x + .04, y, .35), (x + .16 * (R.random() - .5), y + .1 * (R.random() - .5), .6 + .35 * R.random())], [.014, .012, .002]), 'moss', .002) for x, y in [(cos(i * 2.4) * .05 * i ** .7, sin(i * 2.4) * .05 * i ** .7) for i in range(14)]]
@model('rail', 520, 256, .014, .25, .55, 1.6)
def rail(S):   # 石の手すり（幅1）
    bx(S, (0, 0, .07), (.505, .13, .075), 'stone', rough(.010, 9)); bx(S, (0, 0, .66), (.505, .12, .06), 'stone', rough(.012, 9), rd=.02)
    for x in (-.32, 0, .32): A(S, path([(x, 0, .12), (x, 0, .26), (x, 0, .40), (x, 0, .62)], [.055, .085, .05, .06]), 'stone', .01, rough(.006, 12))
@model('railpost', 700, 256, .014, .25, .55, 1.6)
def railpost(S): bx(S, (0, 0, .42), (.19, .19, .44), 'stone', rough(.014, 9)); bx(S, (0, 0, .88), (.23, .23, .05), 'stone', rough(.012, 9)); skull_ornament(S, (0, -.04, 1.06), 2.0, 'root')
@model('bankrock', 420, 256, .020, .45, .55, 1.8)
def bankrock(S): R = np.random.default_rng(21); [A(S, ell((x, y, z), (a, b, c)), 'stone', .03, rough(.06, 6)) for x, y, z, a, b, c in ((0, 0, .05, .38, .28, .24), (.42, .10, .0, .26, .22, .17), (-.40, -.06, .0, .24, .20, .15), (.15, -.26, -.02, .20, .15, .11))]
if __name__ == '__main__':
    out = '/home/claude/hex86h/godot/assets/m4'
    for n in (sys.argv[1].split(',') if len(sys.argv) > 1 else ['cliff0', 'cliff1', 'cliff2', 'bridge', 'bridge_s', 'steps', 'wtrim', 'buttress', 'arch', 'alcove', 'wbanner', 'grate', 'column', 'column_b', 'sarcoph', 'altar', 'candela', 'shelf', 'rack', 'urns', 'chain_h', 'stalag', 'icicle', 'reed']):
        try: W[n](out)
        except Exception: print('FAIL', n); traceback.print_exc()
