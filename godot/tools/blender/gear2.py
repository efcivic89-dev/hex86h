"""追加の武器・防具（刀・槍・拳・手裏剣・呪符・和の防具）と、追加の職業・男女の体"""
import gear, sys, traceback
from gear import *
from gear import _hc
GM.update({'lacq': mt((.30, .025, .022), (.09, .008, .008), .30, .15, 0, (.35, 0, 0, .3)), 'lacb': mt((.045, .043, .055), (.015, .014, .02), .28, .2, 0, (.35, 0, 0, .3)), 'navy': mt((.030, .042, .085), (.010, .014, .032), .92, 0, 0, (.3, 1, 0, 0)), 'gi': mt((.60, .57, .50), (.34, .31, .26), .95, 0, 0, (.35, 1, 0, 0)), 'cord': mt((.42, .05, .04), (.18, .02, .015), .85, 0, 0, (.3, 1, 0, 0)), 'paper': mt((.72, .66, .50), (.44, .36, .24), .95, 0, 0, (.35, .3, 0, 0)), 'dsteel': mt((.16, .26, .36), (.05, .09, .14), .25, 1)})
gear.MATS.update({})
KT = {0: ('steel', .62, .026, 'leather', 'iron', None), 1: ('steel', .74, .027, 'navy', 'bronze', None), 2: ('silver', .82, .028, 'cord', 'gold', None), 3: ('black', .84, .030, 'bcloth', 'void', 'gr'), 4: ('mith', .90, .030, 'white', 'silver', 'gb'), 5: ('dbone', .94, .040, 'crim', 'dbone', 'gr'), 6: ('divine', 1.02, .034, 'violet', 'gold', 'gv')}
def katana(S, i):
    m, l, w, wr, tm, g = KT[i]; z = .10; k = .10 if i else .08; S.add(disp(rcone((0, 0, -.16), (0, 0, z - .01), .0145, .0150), lambda p: .0032 * np.abs(np.sin(p[..., 2] * 95 + np.arctan2(p[..., 1], p[..., 0]) * 2)) - .001), wr, W, k=.002); S.add(ell((0, 0, -.165), (.017, .013, .012)), tm, W, k=.003); S.add(ell((0, 0, z), (.047, .040, .0075)), tm, W, k=.002)
    if i >= 2: [S.add(ell((cos(a) * .034, sin(a) * .029, z), (.008, .008, .02)), 'dark', W, k=.001, sub=True) for a in np.arange(4) / 4 * T2 + .78]
    cv = lambda q: -k * (max(0, q - z) / l) ** 1.8; blade(S, [(z + .005, w * .55, w * .50), (z + l * .5, w * .55, w * .46), (z + l * .90, w * .50, w * .38), (z + l * .965, w * .42, w * .18), (z + l, .001, .001)], .0060, m, z + l * .8, .75, .55, cv); S.add(rcone((0, 0, z), (0, 0, z + .03), .016, .015), 'gold', W, k=.002)
    if g: [S.add(rbox((cv(z + l * t) + .002, s * .0062, z + l * t), (.004, .0022, l * .035), .001, (0, .25 * (-1) ** j, 0)), g, W, k=.0005) for j, t in enumerate(np.linspace(.15, .75, 8)) for s in (1, -1)]
    if i == 5: [S.add(rcone((cv(z + l * t) + w * .4, 0, z + l * t), (cv(z + l * t) + w * 1.3, 0, z + l * t + .04), .009, .001), 'dbone', W, k=.004) for t in (.2, .35, .5, .65)]
    if i in (4, 6): S.add(path([(.012, 0, -.165), (.05, .01, -.22), (.03, .02, -.30), (.06, .01, -.38)], [.005, .006, .006, .003]), 'cord' if i == 4 else 'gold', W, k=.003)
SP = {0: ('steel', 'wood', 'iron', .20), 1: ('steel', 'wood', 'bronze', .27), 2: ('steel', 'gwood', 'steel', .30), 3: ('black', 'dwood', 'crim', .36), 4: ('dsteel', 'dwood', 'silver', .40), 5: ('dbone', 'dleather', 'gr', .44), 6: ('divine', 'black', 'gold', .50)}
def spear(S, i):
    m, sm, tm, L = SP[i]; z1 = 1.12; haft(S, -.78, z1, sm, .0155, tm if tm not in ('crim', 'gr') else 'iron', None, 'leather'); w = .034 + .004 * i; z = z1 + .01; S.add(rcone((0, 0, z1 - .05), (0, 0, z + .03), .022, .013), m if m != 'dbone' else 'iron', W, k=.004); S.add(rcone((0, 0, -.78), (0, 0, -.88), .016, .002), 'iron', W, k=.004)
    blade(S, [(z, .012, .012), (z + L * .18, w, w), (z + L * .35, w * .9, w * .9), (z + L * .8, w * .45, w * .45), (z + L, .001, .001)], .010, m, z + L * .6)
    if i in (2, 4): S.mir(lambda s: path([(s * .01, 0, z + .02), (s * .10, 0, z + .03), (s * .15, 0, z + .13)], [.013, .012, .001]), m, W, k=.004)
    if i in (3, 5): flat(S, [(0, z + .02), (.08, z + .0), (.19, z + .06), (.235, z + .17), (.13, z + .12), (.05, z + .11), (0, z + .12)], .010, m, .6); S.add(path([(0, 0, z), (-.07, 0, z + .01), (-.12, 0, z - .05)], [.014, .011, .001]), m, W, k=.004)
    if i in (1, 3): [S.add(path([(cos(a) * .015, sin(a) * .015, z1 - .06), (cos(a) * .045, sin(a) * .045, z1 - .12), (cos(a) * .035, sin(a) * .035, z1 - .22)], [.011, .013, .002]), 'crim', W, k=.006) for a in np.arange(7) / 7 * T2]
    if i == 6: S.mir(lambda s: path([(0, 0, z + .01), (s * .10, 0, z + .04), (s * .15, 0, z + .16)], [.014, .012, .001]), 'gold', W, k=.004); S.mir(lambda s: path([(0, 0, z), (s * .08, 0, z + .0), (s * .14, 0, z + .07)], [.012, .010, .001]), 'gold', W, k=.004); [gem(S, (0, s * .016, z + .03), .017, 'gb') for s in (1, -1)]
    if i >= 4: runes(S, z + .08, z + L * .75, 5, {4: 'gb', 5: 'gr', 6: 'gy'}[i], .0085, .007)
KN = {0: ('wrap', 'leather', 0), 1: ('iron', 'leather', 0), 2: ('steel', 'bleather', 1), 3: ('black', 'bleather', 2), 4: ('lacq', 'bleather', 3), 5: ('dbone', 'dleather', 4), 6: ('divine', 'white', 5)}
def knuckle(S, i):   # 原点＝握り。拳の外側をおおう籠手
    m, lm, k = KN[i]; S.add(disp(rcone((0, .0, -.10), (0, 0, .045), .052, .047), lambda p: .0022 * np.sin(p[..., 2] * 210 + p[..., 0] * 40)), lm, W, k=.004); S.add(rbox((0, 0, .068), (.030, .050, .030), .016), lm if k else m, W, k=.02); S.add(rcone((0, 0, -.115), (0, 0, .0), .036, .034), 'dark', W, k=.003, sub=True)
    if k == 0: [S.add(torus((0, 0, z), r, .0085, (.2 * (-1) ** j, 0, 0)), 'wrap', W, k=.003) for j, (z, r) in enumerate(((-.08, .052), (-.05, .051), (-.02, .050), (.01, .049)))]; S.add(torus((0, 0, .075), .040, .010, (0, 0, 0), (.85, 1.25, 1)), 'wrap', W, k=.004); return
    S.add(rbox((0, 0, .098), (.024, .052, .012), .006), m, W, k=.004); [S.add(ell((0, y, .108), .0135), m, W, k=.004) for y in (-.039, -.013, .013, .039)]; [S.add(torus((0, 0, z), .054, .007), m, W, k=.002) for z in (-.09, -.03)]; S.add(ell((.036, 0, -.03), (.022, .040, .055)), m, W, k=.006)
    if k in (1, 2, 4): [S.add(rcone((0, y, .105), (0 if k < 4 else -.02, y * 1.15, .15 + .05 * (k == 4) + .03 * (k == 2)), .011, .001), m if k != 4 else 'dbone', W, k=.003) for y in (-.039, -.013, .013, .039)]
    if k == 2: gem(S, (.058, 0, -.03), .013, 'gr')
    if k == 3: S.add(ell((.050, 0, -.02), (.020, .038, .045)), 'lacq', W, k=.005); S.mir(lambda s: rcone((.055, s * .02, .01), (.075, s * .045, .075), .010, .001), 'dbone', W, k=.004); S.mir(lambda s: ell((.068, s * .015, -.010), (.006, .008, .005)), 'gy', W, k=.001); [S.add(rcone((.066, y, -.045), (.074, y, -.065), .005, .001), 'teeth', W, k=.001) for y in (-.02, -.007, .007, .02)]
    if k == 4: S.mir(lambda s: path([(.045, s * .02, -.07), (.085, s * .04, -.10), (.09, s * .05, -.17)], [.015, .012, .001]), 'dbone', W, k=.004); gem(S, (.060, 0, -.03), .014, 'gg')
    if k == 5: [S.mir(lambda s: path([(.045, s * .03, -.03 - .02 * j), (.075, s * .06, -.05 - .03 * j), (.085, s * .07, -.12 - .035 * j)], [.010, .008, .001]), 'gold', W, k=.003) for j in range(3)]; gem(S, (.060, 0, -.02), .016, 'gy'); S.add(torus((0, 0, .098), .034, .005, None, (1, 1.6, 1)), 'gold', W, k=.002)
def shuri(S, i):
    m = ['steel', 'black', 'dsteel', 'divine'][i]; n = [4, 6, 4, 8][i]; R_ = [.085, .09, .15, .15][i]
    for q in range(3 if i < 2 else 1):
        M = TR((.018 * q, .012 * q, .02 * q), (pi / 2 + .12 * q, .1 * q, .3 * q)); o = []
        for j in range(n): a = j / n * T2; o += [(cos(a) * R_, sin(a) * R_), (cos(a + .30) * R_ * .45, sin(a + .30) * R_ * .45), (cos(a + pi / n) * R_ * .30, sin(a + pi / n) * R_ * .30)]
        S.mesh(m_blade(o, .005 if i < 2 else .010, .5, M @ TR((0, 0, 0), (pi / 2, 0, 0))), m, W); S.add(torus((.018 * q, .012 * q, .02 * q), R_ * .2, .006, (.12 * q, .1 * q, 0)), 'iron' if i < 3 else 'gold', W, k=.001)
    if i >= 2: [gem(S, (0, 0, s * .008), .016, 'gb' if i == 2 else 'gv') for s in (1, -1)]
def charm(S, i):   # 呪符の束
    n = [3, 5, 6, 7][i]; g = ['crim', 'gr', 'gb', 'gv'][i]
    for q in range(n):
        a = (q - (n - 1) / 2) * .26; M = TR((0, .008 * q, 0), (0, a, 0)); S.mesh(m_blade([(-.032, -.02), (.032, -.02), (.034, .19), (-.034, .19)], .0025, .9, M), 'paper', W); R = np.random.default_rng(q + i)
        for z in (.02, .05, .08, .11, .14, .165): c = np.array(M @ Vector(((R.random() - .5) * .014, 0, z))); S.add(rbox(c, (.010 + .010 * R.random(), .0042, .0040), .001, (0, a + (R.random() - .5) * .7, 0)), g, W, k=.0005)
    S.add(rcone((0, .015, -.05), (0, .015, .0), .016, .022), 'cord' if i < 3 else 'gold', W, k=.004); S.add(path([(0, .015, -.05), (.02, .02, -.10), (.0, .02, -.17)], [.006, .008, .010]), 'cord', W, k=.003)
FN.update(katana=katana, spear=spear, knuckle=knuckle, shuri=shuri, charm=charm); CNT.update(katana=7, spear=7, knuckle=7, shuri=4, charm=4); FINE.update(katana=.0042, spear=.0055, knuckle=.0036, shuri=.0036, charm=.0036)
VW.update(katana=DIAG, spear=dict(dir=(.2, -1, .12), roll=.62, z0=.62), knuckle=dict(dir=(.9, -.6, .35), roll=.5), shuri=dict(dir=(.25, -.55, 1), roll=.3), charm=dict(dir=(.15, -1, .15), roll=.3))
# ------------------------------------------------ 防具
_h0, _a0 = gear.helmx, gear.armor
def helm2(S, i):
    if i < 14: return _h0(S, i)
    f, r, c = Hf(S); hd = 'head'; A = lambda *a, **k: S.add(*a, **k)
    if i == 14: rim(S, 'white', .050, .094, .012, 1.16, .018); A(rbox(f(0, -.098, .052), r(.030, .008, .015), .003), 'white', hd, k=.004); A(ell(f(0, -.105, .052), (.011, .005, .011)), 'crim', hd, k=.001); A(ell(f(0, .125, .046), r(.020, .018, .018)), 'white', hd, k=.006); [A(path([f(s * .01, .13, .045), f(s * .05, .20, .02), f(s * .06, .27, -.07 - .04 * (s > 0))], [.010, .013, .008]), 'white', hd, k=.004) for s in (1, -1)]
    elif i == 15: shellhead(S, 'navy', 1.04, False, True, lambda p: .0035 * np.sin(p[..., 2] * 90 + p[..., 0] * 30)); A(rbox(f(0, -.115, .010), r(.066, .05, .020), .010), 'dark', hd, k=.006, sub=True); A(ell(f(0, -.050, -.062), r(.074, .080, .064)), 'navy', hd, k=.012, d=lambda p: .003 * np.sin(p[..., 2] * 90 + p[..., 0] * 30)); A(rbox(f(0, -.118, .058), r(.048, .012, .020), .004), 'steel', hd, k=.004); A(ell(f(0, .14, .03), r(.022, .02, .02)), 'navy', hd, k=.008); [A(path([f(0, .145, .03), f(s * .05, .22, .0), f(s * .08, .30, -.08)], [.011, .015, .006]), 'navy', hd, k=.004) for s in (1, -1)]
    elif i == 16:
        shellhead(S, 'lacb', 1.04, True, True, lambda p: .0035 * np.abs(np.sin(np.arctan2(p[..., 1], p[..., 0]) * 9)), .0); [A(torus(f(0, .03, -.02 - .032 * j), .125 + .018 * j, .014, (.10, 0, 0), (1, 1.04, 1.5)), 'lacq', hd, k=.004) for j in range(4)]; A(rbox(f(0, -.21, -.07), r(.075, .10, .12), .02), 'dark', hd, k=.004, sub=True); A(ell(f(0, -.13, .055), r(.082, .045, .009), (.25, 0, 0)), 'lacb', hd, k=.004); A(ell(f(0, .01, .152), (.020, .020, .012)), 'gold', hd, k=.003); S.mir(lambda s: path([f(s * .02, -.135, .075), f(s * .09, -.15, .14), f(s * .13, -.14, .25), f(s * .115, -.13, .30)], [.013, .015, .010, .001]), 'gold', hd, k=.004); A(ell(f(0, -.142, .082), (.022, .010, .022)), 'gold', hd, k=.003); S.mir(lambda s: ell(f(s * .125, -.06, .0), r(.012, .032, .030)), 'lacq', hd, k=.005)
        A(ell(f(0, -.075, -.060), r(.062, .055, .040)), 'lacb', hd, k=.006); [A(rcone(f(x, -.128 + abs(x) * .4, -.045), f(x, -.13 + abs(x) * .4, -.060), .006, .001), 'teeth', hd, k=.001) for x in np.linspace(-.03, .03, 6)]
    elif i == 17: shellhead(S, 'dsteel', 1.04, True, True, lamel(.026, .026, .003), .005); rim(S, 'silver', .045, .110, .010); A(path([f(0, -.12, .07), f(0, -.19, .06), f(0, -.215, .03)], [.050, .030, .010]), 'dsteel', hd, k=.02); [S.mir(lambda s: path([f(s * .085, .0, .07 + .03 * j), f(s * .13, .10, .13 + .05 * j), f(s * .12, .24, .15 + .10 * j)], [.024 - .006 * j, .018 - .004 * j, .001]), 'silver', hd, k=.008) for j in range(2)]; S.mir(lambda s: ell(f(s * .045, -.128, .082), (.010, .008, .006)), 'gb', hd, k=.001)
    else: A(ell(f(0, .018, .055), r(.095, .108, .065)), 'lacb', hd, k=.01); A(path([f(0, .03, .10), f(0, .05, .20), f(0, .075, .30)], [.075, .062, .040]), 'lacb', hd, k=.03, d=lambda p: .002 * np.sin(p[..., 2] * 160)); A(ell(f(0, .012, .0), r(.092, .108, .070)), 'dark', hd, k=.003, sub=True); S.mir(lambda s: path([f(s * .09, -.03, .04), f(s * .075, -.06, -.05), f(s * .02, -.085, -.118)], [.005] * 3), 'cord', hd, k=.002); A(rbox(f(0, -.098, .085), r(.024, .010, .034), .003), 'gold', hd, k=.003)
gear.KEEP.update({14: 1, 18: 1})
AR.update({17: ('gi',), 18: ('ninja',), 19: ('oyoroi',), 20: ('plate2',), 21: ('kari',), 22: ('gi2',)})
def armor2(S, i):
    if i < 17: return _a0(S, i)
    B = S.B; hz, nz, tz = B['hips'][0][2], B['neck'][0][2], B['chest'][0][2]; A = lambda *a, **k: S.add(*a, **k)
    if i in (17, 22):
        m, tm = ('gi', 'bcloth') if i == 17 else ('crim', 'gold'); torsoB(S, m, 1.03, cl); neckhole(S, .09); A(skirt(hz + .07, hz - .19, .156, .205, 8, .012, .03, 3, dy=.01), m, 'hips', k=.02, w=leg_w(S, hz)); sleeves(S, m, .076, .076, False, cut=.95); [A(path([(s * .085, -.02, nz + .015), (s * .055, -.128, nz - .06), (-s * .05, -.158, tz + .0), (-s * .10, -.135, hz + .12)], [.016, .017, .017, .015]), 'white' if i == 17 else 'gold', 'chest', k=.005) for s in ((1, -1) if i == 17 else (1,))]; A(torus((0, .008, hz + .085), .162, .020, None, (1, .88, 1.4)), tm, 'hips', k=.004); A(ell((0, -.155, hz + .085), (.028, .020, .022)), tm, 'hips', k=.004); [A(path([(s * .01, -.16, hz + .08), (s * .05, -.185, hz - .03), (s * .07, -.19, hz - .17)], [.013, .015, .013]), tm, 'hips', k=.003, w=leg_w(S, hz)) for s in (1, -1)]
        if i == 22: A(torus((0, .15, tz + .10), .085, .010, (pi / 2, 0, 0)), 'gold', 'chest', k=.003); pauld(S, 'black', 'gold', 2, .92)
    elif i == 18:
        torsoB(S, 'navy', 1.02, cl); neckhole(S); A(skirt(hz + .07, hz - .13, .154, .19, 8, .012, .05, 3, dy=.01), 'navy', 'hips', k=.02, w=leg_w(S, hz)); sleeves(S, 'navy', .068, .058, True, None, .050); [A(path([(s * .08, -.02, nz + .01), (s * .05, -.128, nz - .06), (-s * .05, -.152, tz + .0)], [.013, .014, .013]), 'black', 'chest', k=.005) for s in (1, -1)]; A(rbox((0, -.142, tz + .16), (.055, .015, .05), .01), 'mail', 'chest', k=.006, d=mailp); A(torus((0, .008, hz + .085), .160, .024, None, (1, .88, 1.5)), 'crim', 'hips', k=.004); A(path([(.09, .14, hz + .08), (.12, .20, hz - .05), (.10, .22, hz - .22)], [.016, .018, .012]), 'crim', 'hips', k=.004, w=leg_w(S, hz))
        for n, s in (('L', 1), ('R', -1)): e, w = P_(B, 'fore_' + n), P_(B, 'hand_' + n); A(rcone(e * .75 + w * .25, w, .060, .053), 'black', 'fore_' + n, k=.005); A(rbox((e + w) / 2 + V(s * .03, -.03, 0), (.016, .03, .08), .006, (.18, -s * .4, 0)), 'steel', 'fore_' + n, k=.004)
        A(rcone((.13, .13, tz + .22), (-.15, .15, hz + .10), .016, .016), 'black', 'chest', k=.003); pauld(S, 'black', None, 1, .9)
    elif i == 19:
        d = lambda p: .005 * np.abs(np.sin(p[..., 2] * 88)) + .002 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 40); torsoB(S, 'lacq', 1.08, d); neckhole(S); A(rbox((0, -.150, tz + .12), (.105, .022, .085), .015), 'lacb', 'chest', k=.01); A(torus((0, -.17, tz + .12), .040, .007, (pi / 2, 0, 0)), 'gold', 'chest', k=.002); A(ell((0, -.172, tz + .12), (.016, .008, .016)), 'gold', 'chest', k=.002); A(torus((0, .008, hz + .085), .168, .020, None, (1, .88, 1.5)), 'white', 'hips', k=.004)
        for j, a in enumerate((-2.35, -1.57, -.79, .0, .79, 1.57, 2.36, 3.14)): x, y = cos(a) * .185, sin(a) * .158; [A(rbox((x * (1.02 + .05 * t), y * (1.02 + .05 * t), hz - .01 - .072 * t), (.064 + .004 * t, .011, .036), .005, (sin(a) * .2, cos(a) * .2, a + pi / 2)), 'lacq' if t % 2 == 0 else 'lacb', 'hips', k=.003, w=leg_w(S, hz)) for t in range(4)]
        for n, s in (('L', 1), ('R', -1)):
            a = P_(B, 'arm_' + n); [A(rbox(a + V(s * (.075 + .012 * t), 0, .05 - .056 * t), (.012, .100, .034), .004, (0, -s * .22, 0)), 'lacq' if t % 2 == 0 else 'lacb', 'arm_' + n, k=.003) for t in range(5)]; A(ell(a + V(s * .02, 0, .04), (.07, .075, .045)), 'lacb', 'arm_' + n, k=.01)
        sleeves(S, 'navy', .066, .060, True, None, .050); [A(rcone(P_(B, 'fore_' + n) * .8 + P_(B, 'hand_' + n) * .2, P_(B, 'hand_' + n), .062, .054), 'lacb', 'fore_' + n, k=.005) for n in 'LR']
    elif i == 20:
        dd = lamel(.034, .034, .005); cz = tz + (nz - tz) * .42; A(ell((0, 0, cz), (.196, .152, .185)), 'dsteel', 'chest', k=.012, d=dd); A(rcone((0, .008, tz), (0, .01, hz + .06), .152, .148), 'dsteel', 'spine', k=.015, d=dd); neckhole(S); A(path([(0, -.142, cz + .12), (0, -.168, cz), (0, -.136, cz - .16)], [.018, .026, .010]), 'silver', 'chest', k=.02); [S.mir(lambda s: path([(s * .02, -.166, cz + .08 - .06 * j), (s * .10, -.145, cz + .13 - .06 * j), (s * .17, -.08, cz + .17 - .06 * j)], [.011, .010, .002]), 'silver', 'chest', k=.004) for j in range(3)]; A(ell((0, -.176, cz + .03), (.020, .013, .026)), 'gb', 'chest', k=.001)
        A(skirt(hz + .07, hz - .34, .156, .235, 9, .016, .20, 5, dy=.012), 'blue', 'hips', k=.02, w=leg_w(S, hz)); [A(rbox((cos(a) * .180, sin(a) * .156, hz - .04), (.056, .011, .085), .008, (sin(a) * .18, cos(a) * .18, a + pi / 2)), 'dsteel', 'hips', k=.004, d=dd, w=leg_w(S, hz)) for a in (-2.4, -.74, .3, 2.84)]; sleeves(S, 'mail', .064, .054, True, mailp, .050); pauld(S, 'dsteel', 'silver', 3, 1.08, 2, 'silver', dd); [A(rcone(P_(B, 'fore_' + n) * .85 + P_(B, 'hand_' + n) * .15, P_(B, 'hand_' + n), .062, .054), 'dsteel', 'fore_' + n, k=.006) for n in 'LR']
    else:
        torsoB(S, 'white', 1.04, cl); neckhole(S); A(skirt(hz + .07, .05, .158, .290, 8, .022, .03, 4, dy=.012), 'violet', 'hips', k=.03, w=leg_w(S, hz)); A(skirt(hz + .10, hz - .30, .162, .235, 6, .012, .03, 6, dy=.01), 'white', 'hips', k=.01, w=leg_w(S, hz)); A(torus((0, .008, nz - .015), .100, .018, None, (1.1, 1, 1.4)), 'violet', 'chest', k=.005); A(torus((0, .008, hz + .085), .164, .014, None, (1, .88, 1.6)), 'gold', 'hips', k=.004); [A(ell((x, -.158 + x * x, z), (.013, .006, .013)), 'violet', 'chest' if z > tz else 'spine', k=.002) for x in (-.06, .06) for z in (tz + .15, tz + .02)]
        for n, s in (('L', 1), ('R', -1)):
            a, e, w = P_(B, 'arm_' + n), P_(B, 'fore_' + n), P_(B, 'hand_' + n); u = (w - e) / np.linalg.norm(w - e); A(rcone(a, e, .080, .085), 'white', 'arm_' + n, k=.04, d=cl); A(rcone(e, w, .085, .100), 'white', 'fore_' + n, k=.03); A(rbox(w * .8 + e * .2 + V(0, .07, -.09), (.018, .075, .15), .012, (.2, 0, 0)), 'white', 'fore_' + n, k=.04); A(rbox(w * .8 + e * .2 + V(0, .075, -.235), (.020, .078, .010), .004, (.2, 0, 0)), 'cord', 'fore_' + n, k=.003); A(rcone(w - u * .05, w + u * .10, .05, .080), 'dark', 'fore_' + n, k=.005, sub=True)
FB['helm'] = (helm2, 19) + FB['helm'][2:]; FB['armor'] = (armor2, 23) + FB['armor'][2:]; CNT.update(helm=19, armor=23)
# ------------------------------------------------ 職業（男女）
CL['warrior'].update(hunch=.05)
CL.update({
 'karate': dict(skin='skin', cloth='#cfc8b8', eye='#ffd890', hair='short', hairc='#14100e', beard=0, cape='#8a1010', sash='#8a1010', hunch=.08, musc=1),
 'ninja': dict(skin='skin', cloth='#1a2236', cape='#7a1018', eye='#ff5040', hood=1, hunch=.24, style='imp', hairc='#0c0a0a', beard=0, scarf=1),
 'samurai': dict(skin='skin', cloth='#26304a', cloth2='#8a7a5a', cape='#1c2236', eye='#ffe0a0', hair='topknot', hairc='#0e0c0c', beard=.35, robe='cloth2', hunch=.06, sash='#6a1016'),
 'lancer': dict(skin='skin', cloth='#28405a', cape='#1c4468', eye='#90d8ff', hair='long', hairc='#b8b8bc', beard=0, hunch=.05),
 'onmyoji': dict(skin='pale', cloth='#d8d4cc', cloth2='#3a1c5a', eye='#c090ff', hair='long', hairc='#121014', beard=0, robe='cloth2', gaunt=.2, hunch=.05, beads=1)})
SEX = {'healer': 'f', 'archer': 'f'}   # 元の体の性別（ほかは男性）
HAIRF = {'warrior': ('pony', '#6a2c16'), 'mage': ('long', '#d8d0c8'), 'healer': ('short', '#a07838'), 'archer': ('short', '#4a2a14'), 'assassin': ('pony', '#14100e'), 'necromancer': ('long', '#d8d8d8'), 'warlock': ('long', '#5a1020'), 'karate': ('pony', '#1c1210'), 'ninja': ('pony', '#0c0a0a'), 'samurai': ('pony', '#0e0c0c'), 'lancer': ('long', '#d8b868'), 'onmyoji': ('long', '#121014')}
def alt(cls):   # 反対の性別
    c = dict(CL[cls]); f = SEX.get(cls) != 'f'; h, hc = HAIRF[cls]; c.update(fem=f, hair=h, hairc=hc, beard=0 if f else (.9 if cls == 'healer' else .45), gaunt=.15 if f else c.get('gaunt', 0)); return c
_sa = gear.set_anims
def set_anims2(style, hunch):
    g0 = _sa(style, hunch)
    def go(arm):
        g0(arm); sm = lambda a, b, t: (lambda x: x * x * (3 - 2 * x))(min(1, max(0, (t - a) / (b - a)))); H = hunch; D = .36; imp = style == 'imp'; dz = -.018 - .055 * imp; C = lambda v: (lambda t: v); S_ = lambda t, p=0: sin(T2 * t + p)
        def up(tw, tl, extra=()): return [('spine', 'X', lambda t: H * .55 + tl(t)), ('chest', 'X', C(H * .45)), ('spine', 'Z', lambda t: tw(t) * .5), ('chest', 'Z', lambda t: tw(t) * .6), ('neck', 'X', lambda t: -H * .55 - tl(t) * .5), ('head', 'X', C(-H * .3)), ('head', 'Z', lambda t: -tw(t) * .95), ('hand_R', 'X', C(.1))] + list(extra)
        def legs(l, r, kl, kr, loc, yaw=None): return [('thigh_L', 'Y', C(-.10)), ('thigh_R', 'Y', C(.10)), ('thigh_L', 'X', l), ('thigh_R', 'X', r), ('shin_L', 'X', kl), ('shin_R', 'X', kr), ('foot_L', 'X', C(-.12)), ('foot_R', 'X', C(-.16)), ('hips', 'loc', loc), ('cape1', 'X', C(.12)), ('cape2', 'X', C(.16))] + ([('hips', 'Z', yaw)] if yaw else [])
        # 拳の構え
        gd = lambda t: .03 * S_(t); GA = [('arm_L', 'Y', C(D * .7)), ('arm_R', 'Y', C(-D * .7)), ('arm_L', 'X', lambda t: -.95 + gd(t)), ('arm_R', 'X', lambda t: -.55 - gd(t)), ('fore_L', 'X', lambda t: -1.05 + gd(t)), ('fore_R', 'X', lambda t: -1.55 + gd(t))]
        act(arm, 'idle_k', 48, up(lambda t: -.28 + .03 * S_(t), lambda t: .05 + .02 * S_(t)) + GA + legs(lambda t: -.42 - .03 * S_(t), lambda t: .20 - .03 * S_(t), lambda t: .48 + .05 * S_(t), lambda t: .34 + .05 * S_(t), lambda t: (0, 0, -.060 + .010 * S_(t, 1))), 3)
        for nm, s in (('punch', 1), ('punch2', -1)):
            wu = lambda t: sm(0, .25, t) * (1 - sm(.28, .42, t)); ht = lambda t: sm(.28, .42, t) * (1 - sm(.62, 1, t)); a, b = ('R', 'L') if s > 0 else ('L', 'R')
            act(arm, nm, 14, up(lambda t, s=s: -.28 * (1 - ht(t)) + s * (-.45 * wu(t) + .75 * ht(t)), lambda t: .05 - .06 * wu(t) + .16 * ht(t)) + [('arm_' + a, 'Y', lambda t, s=s: -s * D * .7 * (1 - ht(t)) - s * .05 * ht(t)), ('arm_' + b, 'Y', C(s * D * .7)), ('arm_' + a, 'X', lambda t: -.55 + .55 * wu(t) - 1.00 * ht(t)), ('fore_' + a, 'X', lambda t: -1.55 * (1 - ht(t)) - .06 * ht(t)), ('arm_' + b, 'X', lambda t: -.95 + .75 * ht(t)), ('fore_' + b, 'X', lambda t: -1.05 - .75 * ht(t))] + legs(lambda t: -.42 - .25 * ht(t), lambda t: .20 + .22 * ht(t), lambda t: .48 + .16 * ht(t), lambda t: .34 - .2 * ht(t), lambda t: (0, .04 * wu(t) - .16 * ht(t), -.06 - .03 * ht(t))), 1)
        # 回し蹴り（右脚）
        k0 = lambda t: sm(0, .34, t) * (1 - sm(.70, 1, t)); k1 = lambda t: sm(.32, .48, t) * (1 - sm(.62, .84, t))
        act(arm, 'kick', 20, up(lambda t: -.28 - .3 * k1(t), lambda t: -.05 - .40 * k0(t)) + GA + legs(lambda t: -.42 + .30 * k0(t), lambda t: .20 - 1.75 * k0(t), lambda t: .48 - .22 * k0(t), lambda t: .34 + 1.35 * k0(t) - 1.60 * k1(t), lambda t: (0, -.10 * k1(t), -.06 + .05 * k0(t)), lambda t: 1.0 * k0(t) * (1 - k1(t)) - .35 * k1(t)), 1)
        # 一回転（旋風）
        sp = lambda t: sm(.08, .92, t); mid = lambda t: sin(pi * sm(0, 1, t))
        act(arm, 'spin', 18, up(lambda t: .35 * mid(t), lambda t: .10 * mid(t)) + [('arm_L', 'Y', lambda t: D + .85 * mid(t)), ('arm_R', 'Y', lambda t: -D - .85 * mid(t)), ('arm_L', 'X', lambda t: -.2 - .3 * mid(t)), ('arm_R', 'X', lambda t: -.12 - .5 * mid(t)), ('fore_L', 'X', lambda t: -.6 + .3 * mid(t)), ('fore_R', 'X', lambda t: -.6 + .45 * mid(t))] + legs(lambda t: -.12 - .35 * mid(t), lambda t: .08 + .30 * mid(t), lambda t: .16 + .45 * mid(t), lambda t: .14 + .35 * mid(t), lambda t: (0, 0, dz - .06 * mid(t)), lambda t: T2 * sp(t)), 1)
        # 槍の突き（両手）
        pb = lambda t: sm(0, .30, t) * (1 - sm(.34, .48, t)); th = lambda t: sm(.34, .48, t) * (1 - sm(.66, 1, t)); SPL = lambda f=lambda t: 0: [('arm_L', 'Y', C(D)), ('arm_L', 'Z', C(-.42)), ('arm_L', 'X', lambda t: -.95 - .30 * f(t)), ('fore_L', 'X', lambda t: -.55 + .35 * f(t))]
        act(arm, 'idle_p', 60, up(lambda t: -.22 + .02 * S_(t), lambda t: .02 * S_(t)) + SPL() + [('arm_R', 'Y', C(-D)), ('arm_R', 'X', lambda t: .10 + .03 * S_(t)), ('fore_R', 'X', lambda t: -.85 + .03 * S_(t)), ('hand_R', 'X', C(.28))] + legs(C(-.30), C(.16), C(.34), C(.24), lambda t: (0, 0, -.035 + .006 * S_(t, 1))), 3)
        act(arm, 'thrust', 18, up(lambda t: -.22 - .35 * pb(t) + .70 * th(t), lambda t: -.05 * pb(t) + .24 * th(t)) + SPL(lambda t: th(t) - .6 * pb(t)) + [('arm_R', 'Y', C(-D * .8)), ('arm_R', 'X', lambda t: .10 + .55 * pb(t) - 1.15 * th(t)), ('fore_R', 'X', lambda t: -.85 - .45 * pb(t) + .65 * th(t)), ('hand_R', 'X', lambda t: .28 - .12 * pb(t) + .30 * th(t))] + legs(lambda t: -.30 + .10 * pb(t) - .45 * th(t), lambda t: .16 - .08 * pb(t) + .35 * th(t), lambda t: .34 + .40 * th(t), lambda t: .24 - .1 * th(t), lambda t: (0, .06 * pb(t) - .26 * th(t), -.035 - .05 * th(t))), 1)
        # 居合（左腰から横に抜き払う）
        dr = lambda t: sm(0, .34, t) * (1 - sm(.38, .50, t)); sl = lambda t: sm(.38, .50, t) * (1 - sm(.70, 1, t))
        act(arm, 'iai', 20, up(lambda t: .65 * dr(t) - .85 * sl(t), lambda t: .22 * dr(t) + .10 * sl(t)) + [('arm_R', 'Y', lambda t: -D + .55 * dr(t) - .75 * sl(t)), ('arm_R', 'Z', lambda t: .75 * dr(t) - .55 * sl(t)), ('arm_R', 'X', lambda t: -.12 - .45 * dr(t) - .75 * sl(t)), ('fore_R', 'X', lambda t: -.6 - .75 * dr(t) + .5 * sl(t)), ('arm_L', 'Y', C(D)), ('arm_L', 'X', lambda t: -.2 - .2 * dr(t) + .35 * sl(t)), ('fore_L', 'X', lambda t: -.6 - .5 * dr(t))] + legs(lambda t: -.12 - .40 * dr(t) - .55 * sl(t), lambda t: .08 + .25 * dr(t) + .40 * sl(t), lambda t: .16 + .45 * dr(t) + .50 * sl(t), lambda t: .14 + .35 * dr(t), lambda t: (0, -.16 * sl(t), dz - .07 * dr(t) - .06 * sl(t))), 1)
        arm.animation_data.action = None
    return go
gear.set_anims = set_anims2
_hero = gear.hero; _face = gear.face
def bust(S, k=1.0):
    tz = S.B['chest'][0][2]; hz = S.B['hips'][0][2]; S.mir(lambda s: ell((s * .062, -.088, tz + .075), (.060 * k, .058 * k, .056 * k)), 'cloth', 'chest', k=.03); S.mir(lambda s: ell((s * .07, .02, hz + .0), (.085, .10, .09)), 'cloth', 'hips', k=.04)
def hero2(part, name):
    """name: 職業 または 職業_x（反対の性別）"""
    x = name.endswith('_x'); cls = name[:-2] if x else name; c = alt(cls) if x else CL[cls]; keep = CL.get(name); CL[name] = c; ex = []
    if part == 'b' and c.get('fem'): ex.append(lambda S: bust(S))
    if part == 'b' and c.get('beads'): ex.append(lambda S: [S.add(ell((cos(a) * .115, sin(a) * .115 - .03, S.B['neck'][0][2] - .02 - .10 * max(0, -sin(a))), .013), 'gold' if j % 6 == 0 else 'dark', 'chest', k=.001) for j, a in enumerate(np.arange(22) / 22 * T2)])
    if part == 'p':
        if c.get('scarf'): ex.append('scarf')
        elif c.get('sash') : ex.append('sash')
    fin = gear.finish
    def fin2(S, *a, **k):
        for e in ex:
            if callable(e): e(S)
        nz, hz = S.B['neck'][0][2], S.B['hips'][0][2]
        if ex and isinstance(ex[0], str):
            S.P.clear(); S.M.clear(); r_ = cat.lin(c.get('sash', c.get('cape', '#7a1018'))) if hasattr(cat, 'lin') else (.25, .02, .02); S.mats['cloth2'] = (tuple(r_), tuple(np.array(r_) * .35)) + S.mats['cloth2'][2:]
            if ex[0] == 'scarf': S.add(torus((0, .008, nz + .01), .098, .034, (.15, 0, 0), (1.05, 1, 1.1)), 'cloth2', 'neck', k=.01, d=wrinkle(.006, 14)); [S.add(path([(s * .03, .09, nz + .01), (s * .06, .16, nz - .10), (s * .05, .19, nz - .38), (s * .09, .20, nz - .62 - .1 * (s > 0))], [.028, .034, .036, .014]), 'cloth2', 'cape1', k=.01, d=wrinkle(.005, 10), w=None) for s in (1, -1)]
            else: S.add(torus((0, .008, hz + .10), .160, .022, None, (1, .88, 1.5)), 'cloth2', 'hips', k=.004, d=wrinkle(.004, 18)); S.add(ell((.10, -.115, hz + .10), (.03, .025, .026)), 'cloth2', 'hips', k=.005); [S.add(path([(.10 + .02 * q, -.125, hz + .09), (.13 + .04 * q, -.15, hz - .06), (.13 + .06 * q, -.16, hz - .26 - .06 * q)], [.018, .022, .014]), 'cloth2', 'hips', k=.004, w=leg_w(S, hz)) for q in (0, 1)]
        if part == 'w' and not c.get('hood'):
            h = c.get('hair'); f, r, cc = Hf(S)
            if h in ('pony', 'topknot'):
                S.P.clear(); S.M.clear(); S.add(ell(f(0, .022, .048), r(.087, .102, .088)), 'hair', 'head', k=.01, d=fur(.010, 26, (0, .6, .4)))
                if h == 'pony': S.add(ell(f(0, .12, .085), r(.026, .024, .026)), 'crim' if 'crim' in S.mats else 'hair', 'head', k=.004); S.add(path([f(0, .12, .09), f(.01, .20, .08), f(.02, .235, -.06), f(.0, .22, -.24), f(.02, .20, -.36)], [.026, .040, .040, .030, .003]), 'hair', 'head', k=.012, d=fur(.010, 22, (0, .2, -1))); S.mir(lambda s: path([f(s * .06, -.07, .07), f(s * .085, -.075, .0), f(s * .082, -.06, -.09)], [.014, .012, .002]), 'hair', 'head', k=.008)
                else: S.add(path([f(0, .09, .11), f(0, .06, .155), f(0, -.02, .165)], [.020, .024, .014]), 'hair', 'head', k=.008); S.add(torus(f(0, .085, .125), .022, .007, (.6, 0, 0)), 'crim' if 'crim' in S.mats else 'hair', 'head', k=.002); S.add(ell(f(0, .10, .02), r(.075, .045, .07)), 'hair', 'head', k=.01)
        if part == 'w' and c.get('fem') and c.get('hood') and HAIRF[cls][0] == 'long': f, r, cc = Hf(S); S.mir(lambda s: path([f(s * .06, -.095, .0), f(s * .075, -.12, -.12), f(s * .07, -.14, -.30)], [.018, .022, .003]), 'hair', 'head', k=.008, d=fur(.008, 22, (0, .2, -1)))
        return fin(S, *a, **k)
    gear.finish = fin2
    try: _hero(part, name)
    finally: gear.finish = fin; (CL.pop(name) if keep is None else CL.__setitem__(name, keep))
if __name__ == '__main__':
    for n in sys.argv[1].split(','):
        t = n.rstrip('0123456789'); i = int(n[len(t):] or 0)
        try: hero2(n[1], n[3:]) if n[0] == 'h' and n[2] == '_' else (wear if t in FB else item)(t, i)
        except Exception: print('FAIL', n); traceback.print_exc()
