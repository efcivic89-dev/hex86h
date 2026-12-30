"""できごと用の追加モデル：鴉・弔いの鐘・骨の時計"""
import sys, traceback, os
import horror
from horror import *
import world
from world import skull_ornament
MATS['raven'] = sc.MATS['raven'] = ((.020, .021, .030), (.006, .006, .010), .42, 0, 0, (0, 0, 0, 0))
F = dict(mats={}, blood=0)
@model('crow_b', 620, 256, .010, 0, .25, .5, **F)
def crow_b(S):   # 頭は-Y
    fd = fur(.012, 26, (0, 1, -.2)); A(S, ell((0, .02, 0), (.085, .20, .080)), 'raven', .03, fd); A(S, ell((0, -.20, .045), (.058, .070, .056)), 'raven', .05, fd); A(S, rcone((0, -.25, .040), (0, -.37, .018), .024, .004), 'iron', .008); S.mir(lambda s: ell((s * .038, -.225, .062), (.010, .011, .010)), 'eyered', 'root', k=.001)
    for i in range(7): x = (i - 3) / 3; A(S, path([(x * .03, .16, .0), (x * .075, .30, -.004), (x * .11, .42 - .05 * abs(x), -.010)], [.018, .022, .006]), 'raven', .004)
@model('crow_w', 420, 256, .009, 0, .2, .4, **F)
def crow_w(S):   # 付け根が原点、+Xへのびる
    A(S, path([(0, -.04, 0), (.20, -.10, .012), (.40, -.06, .006)], [.034, .028, .014]), 'raven', .02)
    for i in range(12): t = i / 11; a = V(.04 + .36 * t, -.07 + .01 * i / 11, .004); L = .20 + .12 * sin(t * 2.6) + (.10 if t > .6 else 0); an = 1.45 - 1.15 * max(0, t - .35) / .65; A(S, path([a, a + V(cos(an) * L * .6, sin(an) * L * .6, 0), a + V(cos(an) * L, sin(an) * L, -.006)], [.018, .024, .005]), 'raven', .004)
@model('bell', 5200, 512, .016, .15, .6, 1.6, blood=.5)
def bell(S):   # つり下がる鐘。原点は鐘の口の高さ
    d = rough(.010, 12)
    for (z0, r0), (z1, r1) in zip([(0, .62), (.10, .53), (.35, .43), (.70, .36), (.95, .24)], [(.10, .53), (.35, .43), (.70, .36), (.95, .24), (1.06, .10)]): A(S, rcone((0, 0, z0), (0, 0, z1), r0, r1), 'rust', .03, d)
    A(S, rcone((0, 0, -.3), (0, 0, .62), .52, .28), 'dark', .02, sub=True); A(S, torus((0, 0, .02), .60, .045), 'iron', .02, d); A(S, torus((0, 0, .40), .425, .022), 'iron', .01); A(S, torus((0, 0, .74), .35, .020), 'iron', .01)
    for i in range(6): a = i / 6 * 2 * pi; skull_ornament(S, (cos(a) * .47, sin(a) * .47, .22), 1.9, 'root')
    A(S, rcone((0, 0, .5), (0, 0, -.10), .022, .030), 'iron'); A(S, ell((0, 0, -.14), .095), 'iron', .01, d); A(S, torus((0, 0, 1.16), .12, .035, (pi / 2, 0, 0)), 'iron'); chains(S, [(0, 0, 1.24), (.02, 0, 3.6)], 'rust', 'root', .11, .034)
@model('boneclock', 9000, 1024, .016, .1, .6, 1.6, blood=.6)
def boneclock(S):   # 骨の文字盤（針は別）。文字盤の中心が原点、正面は-Y
    d = rough(.014, 9); A(S, disp(ell((0, .05, 0), (1.04, .085, 1.04)), rough(.014, 7)), "plank"); A(S, torus((0, -.03, 0), 1.06, .085, (pi / 2, 0, 0)), 'rust', .02, d); A(S, torus((0, -.05, 0), .62, .022, (pi / 2, 0, 0)), 'rust', .01)
    for i in range(12):
        a = i / 12 * 2 * pi; u = V(sin(a), 0, cos(a)); w = V(cos(a), 0, -sin(a))
        if i % 3 == 0: skull_ornament(S, tuple(u * .84 + V(0, -.10, 0)), 3.0, 'root')
        else: A(S, path([u * .72 + V(0, -.07, 0), u * .95 + V(0, -.07, 0)], [.024, .024]), 'bone', .004); [A(S, ell(u * r + w * s * .022 + V(0, -.07, 0), .030), 'bone', .008) for r in (.71, .96) for s in (1, -1)]
    for i in range(16): a = i / 16 * 2 * pi; u = V(sin(a), 0, cos(a)); w = V(cos(a), 0, -sin(a)); A(S, path([u * 1.08, u * 1.22 + w * .06 + V(0, -.05, 0), u * 1.36 + w * .02 + V(0, -.16, 0)], [.05, .034, .006]), 'bone', .02, rough(.006, 14))
    skull_ornament(S, (0, -.10, .30), 3.6, 'root')
@model('boneh', 420, 256, .008, 0, .4, 1.0)
def boneh(S): A(S, path([(0, 0, -.12), (.01, 0, .3), (0, 0, .62)], [.030, .022, .026]), 'bone', .004); [A(S, ell((s * .026, 0, .63), .034), 'bone', .01) for s in (1, -1)]; A(S, rcone((0, 0, .64), (0, 0, .86), .026, .002), 'bone', .01); A(S, ell((0, -.01, 0), (.07, .04, .07)), 'rust', .005)
if __name__ == '__main__':
    out = '/home/claude/hex86h/godot/assets/m4'
    for n in sys.argv[1].split(','):
        try: W[n](out)
        except Exception: print('FAIL', n); traceback.print_exc()
