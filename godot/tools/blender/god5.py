"""召喚する神々と従者（大写し用の細かいモデル）"""
import sys, traceback, mon5
from mon5 import *
from mon5 import _hc
import cat
G5 = dict(tri=12000, tex=1024, h=.0100, blood=0, dirt=.12)
def swing(S, a, e, t, m, L=1.0, n=10, b='chest'):   # 骨に固定の小さめの翼
    a, e, t = A3(a), A3(e), A3(t); S.add(path([a, e, t], [.03, .024, .006]), m, b, k=.01)
    for i in range(n): u = i / (n - 1); p = e + (t - e) * u; S.add(path([p, p + V(.1 * u * np.sign(t[0]), .10, -.20) * L, p + V(.22 * u * np.sign(t[0]), .14, -.52 + .2 * u) * L], [.034, .044, .004]), m, b, k=.005, d=wrinkle(.003, 30))
def wing3(S, m='snow', sc_=1.6):    # 羽ばたく大きな翼（下へ流れる長い羽根）
    for n, s in (('L', 1), ('R', -1)):
        a, e, t = P_(S.B, 'wg1_' + n), P_(S.B, 'wg2_' + n), P_(S.B, 'wg2_' + n, 1); S.add(rcone(a, e, .045, .036), m, 'wg1_' + n, k=.02); S.add(rcone(e, t, .034, .01), m, 'wg2_' + n, k=.014)
        for lay, (L, r, y) in enumerate(((1.0, .052, .02), (.6, .046, -.01), (.32, .04, -.03))):
            for i in range(13): u = i / 12; p = e + (t - e) * u; S.add(path([p + V(0, y, 0), p + V(s * .10 * u, .08 + y, -.30 * L) * 1, p + V(s * .34 * u * L, .10 + y, (-.95 + .40 * u) * L)], [r * .7, r, .006]), m, 'wg2_' + n, k=.004, d=wrinkle(.003, 30))
            for i in range(6): u = i / 5; p = a + (e - a) * u; S.add(path([p + V(0, y, 0), p + V(0, .08 + y, -.28 * L), p + V(-s * .03, .08 + y, -.72 * L)], [r * .7, r, .006]), m, 'wg1_' + n, k=.004, d=wrinkle(.003, 30))
def halo3(S, R=.46, m='gold'): z = nz(S) + .22; [S.add(torus((0, .2, z), r, w, (pi / 2, 0, 0)), m, 'chest', k=.002) for r, w in ((R, .016), (R * .82, .008), (R * 1.16, .007))]; [S.add(rcone((cos(a) * R * 1.02, .2, z + sin(a) * R * 1.02), (cos(a) * R * (1.62 if i % 2 == 0 else 1.34), .2, z + sin(a) * R * (1.62 if i % 2 == 0 else 1.34)), .024, .001), m, 'chest', k=.003) for i, a in enumerate(np.linspace(0, T2, 24, endpoint=False))]; [S.add(ell((cos(a) * R * .91, .2, z + sin(a) * R * .91), .02), 'orb', 'chest', k=.001) for a in np.linspace(0, T2, 12, endpoint=False)]
def crownray(S, m='gold', n=9, L=.2): [S.add(rcone(at(S, cos(a) * .085, .01 + sin(a) * .1, .085), at(S, cos(a) * .12, .01 + sin(a) * .14, .085 + L * (1.3 if i % 2 == 0 else .8)), .016, .001), m, 'head', k=.004) for i, a in enumerate(np.linspace(0, T2, n, endpoint=False))]; S.add(torus(at(S, 0, .01, .08), .09, .014, None, (1, 1.15, 1)), m, 'head', k=.004); S.add(ell(at(S, 0, -.1, .09), .02), 'orb', 'head', k=.002)
def longtrain(S, m='cloth', n=12): [S.add(path([(cos(a) * .12, sin(a) * .1 + .02, hz_(S) - .1), (cos(a) * .22, sin(a) * .2 + .08, .35), (cos(a) * .3, sin(a) * .26 + .2, -.05), (cos(a) * .34, sin(a) * .3 + .34, -.42)], [.06, .06, .045, .004]), m, 'hips', k=.03, w=leg_w(S, hz_(S)), d=wrinkle(.006, 14)) for a in np.linspace(0, T2, n, endpoint=False)]
def icehammer(S):   # 角ばった氷塊の大槌
    g = held(S); b = 'hand_R'; S.add(rcone(g(0, -.5), g(0, 1.0), .03, .034), 'steel', b, k=.006); [S.add(torus(g(0, l), .038, .010, (.35 - pi / 2, 0, 0)), 'gold', b, k=.003) for l in (-.45, -.1, .3, .7)]
    c = V(*g(0, 1.08)); R = (pi / 2 - .35, 0, 0); S.add(rbox(c, (.34, .17, .17), .03, R), 'ice', b, k=.004, d=lumpy(.012, 9)); [S.add(rbox(c + V(x, 0, 0), (.035, .20, .20), .02, R), 'steel', b, k=.006) for x in (-.24, 0, .24)]; S.mir(lambda s: ell(c + V(s * .35, 0, 0), (.05, .12, .12)), 'orb', b.replace('R', 'R'), k=.006) if False else [S.add(ell(c + V(s * .345, 0, 0), (.03, .10, .10)), 'orb', b, k=.006) for s in (1, -1)]
    for i in range(14): a = i * 2.4; d = V(.9 * (1 if i % 2 else -1) * (.3 + .7 * abs(sin(a))), cos(a), sin(a)); d = d / np.linalg.norm(d); S.add(rcone(c + d * .12, c + d * (.34 + .1 * (i % 3)), .045, .002), 'ice', b, k=.006)
P5 = {}
P5['gd_sky'] = plus(H('pale', '#efe6dc', head='face', headk=dict(hair='long', fem=True), hairc='#f0e4c0', torso='robe2', cloth='#e8e6e0', metal='gold', eye='#fff0a0', orb='#fff0b0', gaunt=.1, musc=.1, style='float', leg=1.1, reach=.12, extra=lambda S: (halo3(S), wing3(S, 'snow'), [swing(S, (s * .08, .14, nz(S) - .25), (s * .42, .26, nz(S) - .28), (s * .95, .3, nz(S) - .55), 'snow', .8) for s in (1, -1)], crownray(S), longtrain(S), gem(S, -.16, .04), plate_shoulders(S, 'gold', .95), strands(S, 18, 1.02, .6, cap=True)), **G5), wg_bones('chest', 1.7), wg_keys(.22, 1))
P5['gd_reaper'] = plus(H('bone', head='hoodskull', torso='robe2', cloth='#0c0a12', cloth2='#3a0a20', capec='#14060e', wp='scythe', metal='iron', eye='#ff3060', orb='#b040ff', gaunt=1, musc=0, style='float', leg=1.12, arm=1.1, skullbelt=True, extra=lambda S: (halo3(S, .44, 'iron'), wing3(S, 'hair'), longtrain(S), bone_collar(S), plate_shoulders(S, 'iron', 1.15, 3), bodychains(S)), **G5), wg_bones('chest', 1.6), wg_keys(.2, 1))
P5['gd_ice'] = H('frostrock', '#8ab4d0', head='rot', headk=dict(jaw=.1, nose=True), hairc='#e0f0ff', torso='plate', metal='ice', metalc='#90c8e8', cloth='#284868', capec='#c8e4f4', eye='#d0ffff', orb='#80e0ff', bulk=1.4, musc=1, gaunt=0, style='heavy', spikes=2, extra=lambda S: (crownray(S, 'ice', 11, .34), bk_cryst(S, 'ice', 16, .6), icehammer(S), halo3(S, .5, 'ice'), gem(S, -.21, .06), strands(S, 18, 1.05, .34, cap=True)), **G5)
P5['gd_valk'] = plus(H('pale', '#e8d4c8', head='face', headk=dict(hair='long', fem=True), hairc='#d8b060', helmk=None, torso='plate', metal='gold', metalc='#d0a850', cloth='#4a6aa0', eye='#a0e0ff', orb='#a0e0ff', shieldk='round', bulk=.95, style='hero', extra=lambda S: (wing3(S, 'snow'), w_trident(S, 'R', 'gold'), crownray(S, 'gold', 7, .12)), **{**G5, 'tri': 8000, 'tex': 512}), wg_bones('chest', 1.35), wg_keys(.25, 1))
def ryu(S):
    chain_body(S, 'paint', .15, S.n, SC_, 'gold', False, .2, .9); hd_drg(S, P_(S.B, 'head'))
    for b in [x for x in S.B if x[0] in 'fsb']:
        p, q = P_(S.B, b), P_(S.B, b, 1); [S.add(trislab([p * (1 - u) + q * u + V(0, 0, .09), p * (1 - u) + q * u + V(0, .09, .09), p * (1 - u) + q * u + V(0, .12, .33)], .012), 'orb', b, k=.006) for u in (.1, .5, .85)]
    for b in ('f1', 'b3', 'b6'):
        for s in (1, -1): p = P_(S.B, b); S.add(path([p + V(s * .1, 0, -.02), p + V(s * .28, -.05, -.08), p + V(s * .30, -.2, -.24)], [.05, .04, .03]), 'paint', b, k=.02, d=SC_); [S.add(path([p + V(s * .30, -.2, -.24), p + V(s * (.30 + .05 * j), -.28, -.28), p + V(s * (.30 + .06 * j), -.32, -.36)], [.018, .015, .001]), 'gold', b, k=.006) for j in (-1, 0, 1)]
P5['gd_ryu'] = CH(ryu, up=.7, n=12, L=.26, z=.3, amp=.34, tri=12000, tex=1024, c={'paint': '#2a4a8a'}, eye='#ffffa0', orb='#80d0ff', blood=0, dirt=.1)
def phx(S):
    d = fur(.012, 22, (0, .8, -.5)); S.add(ell((0, .05, 1.0), (.12, .24, .13)), 'ph5', 'body', k=.03, d=d); S.add(path([(0, -.10, 1.04), (0, -.24, 1.16), (0, -.34, 1.34)], [.10, .065, .05]), 'ph5', 'head', k=.03, d=d); S.add(ell((0, -.37, 1.38), (.056, .075, .056)), 'ph5', 'head', k=.02); S.add(path([(0, -.42, 1.38), (0, -.53, 1.35), (0, -.56, 1.29)], [.03, .018, .001]), 'gold', 'head', k=.006); S.add(rcone((0, -.41, 1.35), (0, -.50, 1.325), .018, .002), 'gold', 'jaw', k=.005); S.mir(lambda s: ell((s * .042, -.405, 1.40), .014), 'glow', 'head', k=.001)
    [S.add(path([(x * .012, -.34, 1.42), (x * .035, -.26, 1.56), (x * .06, -.12, 1.64 - .02 * abs(x))], [.016, .014, .001]), 'glow', 'head', k=.004) for x in range(-3, 4)]
    for n, s in (('L', 1), ('R', -1)):
        a, e, t = P_(S.B, 'w1_' + n), P_(S.B, 'w2_' + n), P_(S.B, 'w2_' + n, 1); S.add(rcone(a, e, .045, .034), 'ph5', 'w1_' + n, k=.02); S.add(rcone(e, t, .032, .01), 'ph5', 'w2_' + n, k=.014)
        for lay, (L, r, z, m) in enumerate(((1.0, .050, -.01, 'glow'), (.72, .050, .005, 'ph5'), (.40, .042, .02, 'ph5'))):
            for i in range(14): u = i / 13; p = e + (t - e) * u + V(0, 0, z); S.add(path([p, p + V(s * .10 * u, .28 * L, -.02), p + V(s * .26 * u * L, .56 * L, -.03), p + V(s * (.44 * u) * L, (.95 - .42 * u) * L, .03)], [r * .7, r, r * .7, .003]), m, 'w2_' + n, k=.004, d=wrinkle(.003, 30))
            for i in range(7): u = i / 6; p = a + (e - a) * u + V(0, 0, z); S.add(path([p, p + V(0, .26 * L, -.02), p + V(0, .5 * L, -.04), p + V(0, .80 * L, -.01)], [r * .7, r, r * .7, .003]), m, 'w1_' + n, k=.004, d=wrinkle(.003, 30))
        S.add(rcone(P_(S.B, 'lg_' + n), P_(S.B, 'lg_' + n, 1), .026, .014), 'gold', 'lg_' + n, k=.01); [S.add(path([P_(S.B, 'lg_' + n, 1), P_(S.B, 'lg_' + n, 1) + V(x, -.05, -.03), P_(S.B, 'lg_' + n, 1) + V(x * 1.4, -.06, -.09)], [.012, .01, .001]), 'gold', 'lg_' + n, k=.004) for x in (-.03, 0, .03)]
    for x in range(-3, 4):   # 長く波うつ尾羽
        f = x / 3; P = [(f * .05, .24, .98), (f * .14, .62, .90), (f * .26, 1.02, .96), (f * .34 + .06, 1.42, .86), (f * .42, 1.85 - .18 * abs(f), .96)]; S.add(path(P, [.03, .036, .03, .022, .002]), 'ph5' if x % 2 else 'glow', 'body', k=.006, d=wrinkle(.003, 30)); [S.add(path([V(*P[j]), V(*P[j]) + V(q * .09, .12, .0), V(*P[j]) + V(q * .12, .26, .02)], [.02, .018, .001]), 'ph5', 'body', k=.006) for j in (1, 2, 3) for q in (1, -1)]; S.add(ell(P[3], (.042, .07, .016)), 'orb', 'body', k=.006)
P5['gd_phoenix'] = FLY(phx, eye='#ffffff', orb='#fff0a0', c={'gold': '#ffc040'}, mats={'ph5': ((.9, .20, .03), (.50, .05, .01), .5, 0, .20, (.4, 0, 0, .6)), 'glow': ((1, .55, .10), (1, .34, .04), .5, 0, 1, (0, 0, 0, 0))}, tri=12000, tex=1024, blood=0)
if __name__ == '__main__':
    out = os.environ.get('OUT', '/home/claude/hex86h/godot/assets/m4')
    for n in (sys.argv[1].split(',') if len(sys.argv) > 1 else list(P5)):
        try: P5[n](n, out)
        except Exception: print('FAIL', n); traceback.print_exc()
