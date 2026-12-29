"""新しい職業の傭兵・分身用モデル（装備ごと1体にまとめた軽い版）"""
import cat, sys, traceback
from cat import *
from cat import H, C, _hc
_w = cat.weapon
def weapon2(S, kind, n='R', sc=1.0, tilt=.35, mat='steel'):
    if kind not in ('katana', 'spear'): return _w(S, kind, n, sc, tilt, mat)
    S.__dict__.setdefault('grip', {})[n] = True; c = hp(S, n); b = 'hand_' + n; A = lambda L=(0, 0, 0): TR(tuple(c), (pi / 2 - tilt, 0, 0)) @ TR(L, (0, 0, 0), sc)
    if kind == 'katana': S.mesh(xf(m_lathe([(0, .014), (1, .015)], 8, (0, 0, -.16), (0, 0, .08)), A()), 'leather', b, True); S.mesh(xf(m_lathe([(0, .042), (1, .042)], 10, (0, 0, .08), (0, 0, .092)), A()), 'gold', b, True); S.mesh(m_blade([(-.016, .09), (-.026, .4), (-.052, .68), (-.088, .88), (-.060, .80), (-.020, .60), (.004, .36), (.014, .09)], .008, .35, A()), mat, b)
    else: S.mesh(xf(m_lathe([(0, .012), (.5, .016), (1, .015)], 8, (0, 0, -.75), (0, 0, 1.05)), A()), 'wood', b, True); S.mesh(m_blade([(-.018, 1.03), (-.044, 1.14), (-.030, 1.28), (0, 1.46), (.030, 1.28), (.044, 1.14), (.018, 1.03)], .012, .4, A()), mat, b); S.mesh(m_blade([(-.14, 1.12), (0, 1.03), (.14, 1.12), (0, 1.07)], .012, .6, A()), 'gold', b)
cat.weapon = weapon2
def belt(S, m, r=.17): hz = S.B['hips'][0][2]; S.add(torus((0, .008, hz + .09), r, .022, None, (1, .9, 1.4)), m, 'hips', k=.004); [S.add(path([(s * .01, -.16, hz + .08), (s * .05, -.185, hz - .05), (s * .07, -.19, hz - .2)], [.014, .016, .012]), m, 'hips', k=.003, w=leg_w(S, hz)) for s in (1, -1)]
def band(S, m): c = _hc(S); S.add(torus(tuple(c + V(0, .018, .050)), .094, .012, None, (1, 1.16, 1.2)), m, 'head', k=.003); [S.add(path([c + V(s * .01, .13, .045), c + V(s * .05, .21, .02), c + V(s * .06, .28, -.09)], [.010, .013, .006]), m, 'head', k=.004) for s in (1, -1)]
def scarf(S): nz = S.B['neck'][0][2]; S.add(torus((0, .008, nz + .01), .098, .034, (.15, 0, 0), (1.05, 1, 1.1)), 'cloth2', 'neck', k=.01, d=wrinkle(.006, 14)); [S.add(path([(s * .03, .09, nz + .01), (s * .06, .17, nz - .12), (s * .08, .21, nz - .45)], [.028, .034, .010]), 'cloth2', 'chest', k=.01) for s in (1, -1)]
def topknot(S): c = _hc(S); S.add(path([c + V(0, .09, .11), c + V(0, .06, .155), c + V(0, -.02, .165)], [.020, .024, .014]), 'hair', 'head', k=.008)
def skirtx(S): hz = S.B['hips'][0][2]; S.add(skirt(hz + .06, .10, .155, .26, 8, .022, .04, 2, dy=.012), 'cloth', 'hips', k=.02, w=leg_w(S, hz))
def eboshi(S): c = _hc(S); S.add(path([c + V(0, .02, .08), c + V(0, .05, .20), c + V(0, .075, .30)], [.088, .064, .040]), 'dark', 'head', k=.02)
C['hero_karate'] = H('skin', head='face', headk=dict(hair='short', eye='glow'), hairc='#14100e', torso='shirt', cloth='#cfc8b8', cloth2='#8a1010', wp=None, eye='#ffd890', extra=lambda S: (belt(S, 'dark'), band(S, 'cloth2')), musc=.8, **hero)
C['hero_ninja'] = H('skin', head='hood', torso='jerkin', cloth='#1a2236', cloth2='#7a1018', wp='katana', eye='#ff5040', bulk=.95, extra=lambda S: scarf(S), **{**hero, 'style': 'imp', 'hunch': .24})
C['hero_samurai'] = H('skin', head='face', headk=dict(hair='short', eye='glow', beard=.3), hairc='#0e0c0c', torso='pauld', metal='steel', metalc='#8a2018', cloth='#26304a', cloth2='#c8c0a8', wp='katana', eye='#ffe0a0', extra=lambda S: (topknot(S), skirtx(S), belt(S, 'cloth2')), **hero)
C['hero_lancer'] = H('skin', head='face', headk=dict(hair='long', eye='glow'), hairc='#b8b8bc', torso='plate', metal='steel', metalc='#4a6a88', capec='#1c4468', wp='spear', eye='#90d8ff', **hero)
C['hero_onmyoji'] = H('pale', head='face', headk=dict(hair='long', eye='glow'), hairc='#121014', torso='robe', cloth='#d8d4cc', robe_over='cloth2', cloth2='#3a1c5a', wp=None, eye='#c090ff', gaunt=.2, musc=0, extra=eboshi, **hero)
if __name__ == '__main__':
    for n in sys.argv[1].split(','):
        try: C[n](n, '/home/claude/hex86h/godot/assets/m4')
        except Exception: print('FAIL', n); traceback.print_exc()
