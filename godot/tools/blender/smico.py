"""召喚の技アイコン6つ：神の立体を描き、後光と属性の光を重ねて、技アイコンの一覧の17段目に足す"""
import subprocess, sys, os, math, numpy as np, re
sys.path.insert(0, '/home/claude/bl')
from PIL import Image, ImageFilter, ImageDraw, ImageEnhance
H = '/home/claude/hex86h/godot/'; Z = 128
IDS = [('sm_valk', 'gd_valk', (1, .85, .5), 12), ('sm_phx', 'gd_phoenix', (1, .5, .12), 4), ('sm_ryu', 'gd_ryu', (.5, .75, 1), 20), ('sm_ice', 'gd_ice', (.45, .82, 1), 10), ('sm_reap', 'gd_reaper', (.75, .25, 1), 10), ('sm_sky', 'gd_sky', (1, .88, .5), 10)]
if len(sys.argv) < 2:
    src = open('/home/claude/bl/prev.py').read().replace("s.render.filepath = '/tmp/_p.png'", "s.render.film_transparent = True; s.render.image_settings.color_mode = 'RGBA'; s.render.filepath = '/tmp/sm_%s.png' % n").replace("im = cv2.imread('/tmp/_p.png')", "im = cv2.imread('/tmp/sm_%s.png' % n)"); open('/tmp/prev2.py', 'w').write(src)
    for i, md, c, fr in IDS: subprocess.run([sys.executable, '/tmp/prev2.py', H + 'assets/m4', '/tmp/_x.png', md], env={**os.environ, 'PX': '512', 'COLS': '1', 'FR': str(fr)}, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
def one(md, c):
    yy, xx = np.mgrid[0:Z, 0:Z] / Z; r = np.hypot(xx - .5, yy - .42); a = np.arctan2(yy - .42, xx - .5); ray = (np.abs(np.cos(a * 9)) ** 10) * np.exp(-r * 3.0) * .8; g = np.exp(-r * r * 11) * .95 + ray + .06; col = np.array(c)
    W = np.clip(g[..., None] * (col * .85 + np.clip(g, 0, 1)[..., None] ** 2 * .6) + np.array([.02, .015, .03]), 0, 1); W = Image.fromarray((np.dstack([W, np.ones((Z, Z))]) * 255).astype(np.uint8), 'RGBA')
    f = Image.open('/tmp/sm_%s.png' % md).convert('RGBA'); f = f.crop(f.getbbox()); w, h = f.size
    f = {'gd_valk': lambda: f.crop((int(w * .12), 0, int(w * .88), int(h * .62))), 'gd_sky': lambda: f.crop((int(w * .15), 0, int(w * .85), int(h * .70))), 'gd_reaper': lambda: f.crop((int(w * .15), 0, int(w * .85), int(h * .70))), 'gd_ice': lambda: f.crop((int(w * .2), 0, w, int(h * .66))), 'gd_ryu': lambda: f.crop((0, 0, int(w * .62), h)), 'gd_phoenix': lambda: f}[md](); q = Z * 1.06 / max(f.size); f = f.resize((int(f.width * q), int(f.height * q)), Image.LANCZOS); f = ImageEnhance.Brightness(f).enhance(1.55)
    gl = Image.new('RGBA', f.size, tuple(int(x * 255) for x in c) + (255,)); gl.putalpha(f.getchannel('A')); L = Image.new('RGBA', (Z, Z)); p = ((Z - f.width) // 2, (Z - f.height) // 2 + 6); L.paste(gl, p, gl); W.alpha_composite(L.filter(ImageFilter.GaussianBlur(6))); W.alpha_composite(L.filter(ImageFilter.GaussianBlur(3)))
    K = Image.new('RGBA', (Z, Z)); K.paste(f, p, f); W.alpha_composite(K)
    F = Image.new('L', (Z, Z), 0); ImageDraw.Draw(F).rounded_rectangle((3, 3, Z - 4, Z - 4), 18, fill=255); o = Image.new('RGBA', (Z, Z)); o.paste(W, (0, 0), F); ImageDraw.Draw(o).rounded_rectangle((3, 3, Z - 4, Z - 4), 18, outline=(255, 214, 120, 255), width=5); return o.resize((64, 64), Image.LANCZOS)
b = Image.open(H + 'assets/hud/skico.png').convert('RGBA').crop((0, 0, 1024, 1024)); out = Image.new('RGBA', (1024, 1088)); out.paste(b, (0, 0))
for k, (i, md, c, _) in enumerate(IDS): out.paste(one(md, c), (k * 64, 1024))
out.save(H + 'assets/hud/skico.png', optimize=True); out.crop((0, 1024, 384, 1088)).resize((1536, 256)).save('/tmp/smico.png')
s = open(H + 'icodata.gd').read()
if 'sm_valk' not in s: i = s.index('const SK := ['); j = s.index(']', i); s = s[:j] + ''.join(',"%s"' % x[0] for x in IDS) + s[j:]; open(H + 'icodata.gd', 'w').write(s)
