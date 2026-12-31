"""大事なできごとの、上部の豪華な窓（金・赤）とチャットの窓の角飾り"""
import sys; sys.path.insert(0, '/home/claude/bl')
import plate
from plate import *
def frame(m, k, r, bone=False):
    W, H = 5.6, 1.05
    for s in (1, -1):
        cur([(-W, s * H, 0), (-1.2, s * H, 0)], .075, m); cur([(1.2, s * H, 0), (W, s * H, 0)], .075, m); cur([(-W, s * (H - .14), .02), (W, s * (H - .14), .02)], .022, k)
        cur([(-1.3, s * H, 0), (-.8, s * (H + .02), .02), (-.5, s * (H + .26), .05), (0, s * (H + .30), .06), (.5, s * (H + .26), .05), (.8, s * (H + .02), .02), (1.3, s * H, 0)], .08, m)
        for x in (1, -1):
            cur([(x * W, s * H, 0), (x * (W + .35), s * (H - .05), 0), (x * (W + .55), s * (H - .45), 0), (x * (W + .30), s * .35, 0), (x * (W + .42), 0, 0)], [.09, .10, .085, .07, .06], m)
            cur([(x * (W + .1), s * (H + .05), 0), (x * (W + .55), s * (H + .30), .03), (x * (W + .95), s * (H + .05), .03), (x * (W + .80), s * (H - .30), .03), (x * (W + .62), s * (H - .15), .03)], [.07, .065, .05, .035, .006], m)
            for i in range(3): cur([(x * (1.5 + i * .5), s * H, .03), (x * (1.9 + i * .6), s * (H + .24 - i * .05), .05), (x * (2.5 + i * .7), s * (H + .12 - i * .03), .04), (x * (2.9 + i * .75), s * (H + .02), 0)], [.045, .05, .035, .005], m)
            ball((x * 3.7, s * H, .06), (.10, .10, .07), r); ball((x * (W + .42), 0, .06), (.15, .20, .09), r)
def b_gold():
    m = mat('go', (.95, .64, .24), (.30, .13, .03), .22); k = mat('bk', (.18, .12, .08), (.05, .03, .02), .35); r = mat('rb', (1, .55, .12), (.6, .25, .02), .1, 0, .45); frame(m, k, r)
    skull((0, 1.20, .1), 2.3); [cone((s * .30, 1.32, .02), (s * 1.05, 1.62, .02), .09, m, (0, .10, 0)) for s in (1, -1)]; [cone((s * .28, 1.22, .02), (s * .95, 1.30, .02), .07, m, (0, .05, 0)) for s in (1, -1)]; ball((0, -1.36, .08), (.20, .15, .09), r)
def b_red():
    m = mat('ir', (.24, .17, .17), (.06, .03, .03), .32); k = mat('rd', (1, .12, .04), (.6, .03, .01), .3, 0, .8); r = mat('rb', (1, .05, .03), (.5, 0, 0), .1, 0, .6); h = mat('hn', (.18, .07, .05), (.04, .02, .02), .28, .2, 0, 10, .6); frame(m, k, r); skull((0, 1.20, .1), 2.4)
    for s in (1, -1): cur([(s * .20, 1.30, 0), (s * .70, 1.47, 0), (s * .95, 1.83, 0), (s * .78, 2.05, 0)], [.13, .11, .06, .004], h); [cone((s * (1.6 + i * .7), 1.08, 0), (s * (1.75 + i * .7), 1.42 - i * .03, .02), .055, m) for i in range(5)]; [cone((s * (1.6 + i * .7), -1.08, 0), (s * (1.75 + i * .7), -1.40 + i * .03, .02), .055, m) for i in range(5)]
    ball((0, -1.36, .08), (.18, .15, .09), r)
from PIL import Image
L = []
for n, f in (('gold', b_gold), ('red', b_red)):
    reset(); [bpy.data.materials.remove(x) for x in list(bpy.data.materials)]; f(); scene(1360, 460, 13.6)
    bpy.context.scene.render.filepath = '/tmp/bn.png'; bpy.ops.render.render(write_still=True); i = Image.open('/tmp/bn.png').convert('RGBA'); i.save('%s/big_%s.webp' % (O, n), quality=88, alpha_quality=92); b = Image.new('RGBA', i.size, (50, 56, 50, 255)); b.alpha_composite(i); L.append(b.convert('RGB'))
o = Image.new('RGB', (1360, 920)); o.paste(L[0], (0, 0)); o.paste(L[1], (0, 460)); o.save('/home/claude/chk/bn.png')
