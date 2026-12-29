"""新しい技のアイコン：属性の背景＋流体の炎や煙＋3Dで作った武器の絵を重ねる"""
import json, math, numpy as np, os, subprocess, colorsys
from PIL import Image, ImageFilter, ImageDraw, ImageEnhance
J = json.load(open('/tmp/skico.json')); H = '/home/claude/hex86h/godot/assets/hud/'; I = '/home/claude/gear/ico/'; Z = 128
subprocess.run('cd /home/claude/hex86h && git show 765bae5:godot/assets/hud/skico.png > /tmp/skico0.png', shell=True, check=True); base = Image.open('/tmp/skico0.png').convert('RGBA'); n0 = J['n0']
fx = {k: Image.open(H + 'fx_%s.webp' % k).convert('RGBA') for k in ('expl', 'smoke', 'flame')}
def cell(k, f): w, h = (96, 96) if k != 'flame' else (96, 224); return fx[k].crop((f % 8 * w, f // 8 * h, f % 8 * w + w, f // 8 * h + h))
def tint(im, c, g=1.0): a = np.array(im).astype(float) / 255; l = a[..., :3].max(-1, keepdims=True); a[..., :3] = np.clip(l * np.array(c) * 1.6 * g + l ** 5 * .5, 0, 1); return Image.fromarray((a * 255).astype(np.uint8))
def gear(n, s, rot=0, flip=False):
    a = Image.open(I + n + '.png').convert('RGBA'); a = a.crop(a.getbbox()); q = s / max(a.size); a = a.resize((max(1, int(a.width * q)), max(1, int(a.height * q))), Image.LANCZOS)
    if flip: a = a.transpose(Image.FLIP_LEFT_RIGHT)
    return ImageEnhance.Brightness(a.rotate(rot, Image.BICUBIC, expand=True)).enhance(1.35)
def put(W, a, x=.5, y=.5): W.alpha_composite(a, (max(0, int(x * Z - a.width / 2)), max(0, int(y * Z - a.height / 2)))) if a.width <= Z and a.height <= Z else W.alpha_composite(a.crop((a.width // 2 - Z // 2, a.height // 2 - Z // 2, a.width // 2 + Z // 2, a.height // 2 + Z // 2)))
def arc(W, c, r, a0, a1, w, y=.5, x=.5):
    L = Image.new('RGBA', (Z, Z)); d = ImageDraw.Draw(L)
    for q in range(26): u = q / 25; a = math.radians(a0 + (a1 - a0) * u); s = w * math.sin(math.pi * u) ** .8 + .5; px, py = x * Z + math.cos(a) * r, y * Z + math.sin(a) * r; d.ellipse((px - s, py - s, px + s, py + s), fill=(255, 255, 255, 255))
    g = L.filter(ImageFilter.GaussianBlur(5)); W.alpha_composite(tint(g, c, 1.2)); W.alpha_composite(tint(L.filter(ImageFilter.GaussianBlur(1)), [.6 + .4 * v for v in c]))
def bolt(W, c, pts, w=5):
    L = Image.new('RGBA', (Z, Z)); d = ImageDraw.Draw(L); d.line([(x * Z, y * Z) for x, y in pts], fill=(255, 255, 255, 255), width=w, joint='curve'); W.alpha_composite(tint(L.filter(ImageFilter.GaussianBlur(6)), c, 1.6)); W.alpha_composite(L)
def star(W, c, r=.36, n=5, k=2):
    L = Image.new('RGBA', (Z, Z)); d = ImageDraw.Draw(L); P = [(Z / 2 + math.cos(-math.pi / 2 + i * 2 * math.pi / n) * r * Z, Z / 2 + math.sin(-math.pi / 2 + i * 2 * math.pi / n) * r * Z) for i in range(n)]
    d.ellipse((Z / 2 - r * Z, Z / 2 - r * Z, Z / 2 + r * Z, Z / 2 + r * Z), outline=(255, 255, 255, 255), width=3); [d.line([P[i], P[(i + k) % n]], fill=(255, 255, 255, 255), width=3) for i in range(n)]; W.alpha_composite(tint(L.filter(ImageFilter.GaussianBlur(4)), c, 1.6)); W.alpha_composite(tint(L, [.5 + .5 * v for v in c]))
def fig(W, nm, s=1.0, x=.5, y=.5, c=None):
    p = '/tmp/skfig_%s.png' % nm
    a = Image.open(p).convert('RGBA'); a = a.crop(a.getbbox()); q = s * Z / max(a.size); a = a.resize((int(a.width * q), int(a.height * q)), Image.LANCZOS); put(W, tint(a, c, 1.0) if c else a, x, y)
WP = {'k': 'g_knuckle2', 'n': 'g_katana1', 's': 'g_katana2', 'l': 'g_spear2', 'o': 'g_charm1'}; XW = {'x_shieldbash': 'g_shield3', 'x_axetornado': 'g_axe3', 'x_execute': 'g_axe4', 'x_hammer': 'g_mace5', 'x_reap': 'g_dagger5', 'x_marionette': 'g_dagger3', 'x_thunderarrow': 'g_bow3', 'x_phantombow': 'g_bow5', 'x_hawkcall': 'g_bow1'}
SP = {'k_iki': 'g_helm14', 'k_seishin': 'g_armor17', 'k_kobushi': 'g_knuckle4', 'k_ashi': 'g_boots1', 'k_toki': 'g_knuckle6', 'n_kunai': 'g_dagger3', 'n_shuriken': 'g_shuri2', 'n_onshin': 'g_helm15', 'n_ninsoku': 'g_boots2', 'n_dokujin': 'g_dagger4', 'x_bonewall': 'g_dagger6', 'n_kyusho': 'g_dagger5', 'n_ninpo': 'g_charm2', 'n_kawarimi': 'g_armor18', 's_zanshin': 'g_katana3', 's_mushin': 'g_helm16', 's_bushin': 'g_katana6', 's_kendo': 'g_katana0', 's_bushido': 'g_armor19', 's_meikyo': 'g_katana4', 'l_uroko': 'g_armor20', 'l_ketsu': 'g_helm17', 'l_yari': 'g_spear1', 'l_kokoro': 'g_armor20', 'l_tsubasa': 'g_spear4', 'o_goshin': 'g_charm2', 'o_hyoi': 'g_helm18', 'o_inyo': 'g_charm0', 'o_reiryoku': 'g_orb3', 'o_shugo': 'g_armor21', 'x_angel': 'g_helm13'}
def one(id, q):
    c = q['col']; g = q['g']; t = g.get('t', q['kind']); el = g.get('el', q['arr'].get('el', 'phys')); yy, xx = np.mgrid[0:Z, 0:Z] / Z; r = np.hypot(xx - .5, yy - .45); h, s, v = colorsys.rgb_to_hsv(*c); d1 = np.array(colorsys.hsv_to_rgb(h, min(1, s + .25), .42)); d0 = np.array(colorsys.hsv_to_rgb(h, min(1, s + .3), .07)); bg = np.zeros((Z, Z, 4)); f = np.clip(1.25 - r * 1.9, 0, 1)[..., None]; bg[..., :3] = d0 + (d1 - d0) * f; bg[..., 3] = 1; W = Image.fromarray((bg * 255).astype(np.uint8)); seed = sum(map(ord, id)); w = XW.get(id) or WP.get(id[0])
    if id in SP:
        put(W, tint(cell('smoke', 14).resize((150, 150)), c, .7)); 
        if q['kind'] == 'buff': arc(W, c, 50, 120, 420, 3)
        put(W, gear(SP[id], 92))
    elif t in ('cleave', 'multi', 'melee'):
        n = 1 if t == 'cleave' else min(3, g['n'])
        put(W, gear(w, 84, seed % 40 - 20), .47, .55)
        for i in range(n): arc(W, c, 46 - i * 9, -140 + i * 24 + seed % 30, 70 + i * 24 + seed % 30, 5 - i)
    elif t in ('line', 'rush'): arc(W, c, 200, 170, 190, 7, x=1.9 if t == 'line' else 2.0); put(W, gear(w, 104, -30 if id[0] != 'k' else 0)); [bolt(W, c, [(.05, y), (.45, y - .06)], 3) for y in (.3, .55, .8)] if t == 'rush' else None
    elif t in ('blitz', 'clone'):
        for i, (x, y) in enumerate(((.28, .38), (.5, .5), (.72, .62))): a = gear(w, 74, -20 + 18 * i); a.putalpha(a.getchannel('A').point(lambda v: int(v * (.45 + .27 * i)))); put(W, a, x, y)
        arc(W, c, 48, -160, 60, 5)
    elif t == 'summon':
        put(W, tint(cell('smoke', 18).resize((170, 170)), c, .9)); star(W, c, .42, 6, 2); e = Image.new('RGBA', (Z, Z)); d = ImageDraw.Draw(e); [d.ellipse((Z * x - 9, Z * .47 - 5, Z * x + 9, Z * .47 + 6), fill=(255, 255, 255, 255)) for x in (.37, .63)]; W.alpha_composite(tint(e.filter(ImageFilter.GaussianBlur(5)), (1, .25, .1), 2)); W.alpha_composite(tint(e.filter(ImageFilter.GaussianBlur(1)), (1, .7, .3)))
    elif t == 'field': star(W, c, .40, 5, 2); put(W, (tint(cell('smoke', 20).resize((120, 120)), c, .8) if el != 'fire' else cell('flame', 5).resize((70, 120))), .5, .5)
    elif t == 'vortex': [arc(W, c, 12 + i * 9, i * 70, i * 70 + 260, 4) for i in range(5)]
    elif t == 'pull': [arc(W, c, 46 - i * 14, 200 + i * 20, 420 + i * 20, 4) for i in range(3)]; put(W, gear('g_charm1' if id[0] == 'o' else 'g_orb4', 60))
    elif t in ('arrow',): [arc(W, c, 160, 172 + i * 8, 186 + i * 8, 4, x=1.55, y=.5 + (i - 1) * .18) for i in range(3)]; put(W, gear(w or 'g_bow3', 88, seed % 30 - 15))
    elif t == 'leap': put(W, gear(w, 100, 100)); arc(W, c, 50, 20, 160, 6)
    else:
        k = 'expl'
        if el == 'fire': put(W, cell('expl', 14).resize((200, 200)) if t != 'volley' else cell('expl', 9).resize((190, 190))); 
        elif el == 'light': put(W, tint(cell('expl', 8).resize((130, 130)), c, .7), .5, .72); bolt(W, c, [(.62, .02), (.42, .34), (.60, .40), (.36, .92)], 7); bolt(W, c, [(.85, .1), (.72, .42), (.82, .5), (.7, .85)], 3)
        elif el == 'cold': put(W, tint(cell('smoke', 12).resize((170, 170)), c, 1.0)); L = Image.new('RGBA', (Z, Z)); d = ImageDraw.Draw(L); [d.polygon([(Z * x, Z * y), (Z * (x + w_), Z * .92), (Z * (x - w_), Z * .92)], fill=(225, 245, 255, 235)) for x, y, w_ in ((.5, .08, .12), (.27, .34, .09), (.74, .28, .10), (.14, .58, .06), (.88, .55, .06))]; W.alpha_composite(tint(L, c, .9))
        elif el in ('arcane', 'psn'): put(W, tint(cell('expl', 16).resize((200, 200)), c, .62))
        else: put(W, cell('smoke', 16).resize((180, 180))); 
        if t == 'volley': [arc(W, c, 30 + 12 * i, 200, 250, 4) for i in range(2)]
        if t == 'nova': arc(W, c, 48, 0, 360, 4)
        if t == 'beam': bolt(W, c, [(-.1, .85), (1.1, .15)], 12)
        if id[0] == 'o': put(W, gear('g_charm%d' % (seed % 4), 56), .5, .56)
        if 'act' in g or id[0] == 'l' and el != 'fire': put(W, gear(w, 78, -10), .5, .55)
    if q['kind'] == 'tele' and id not in SP: arc(W, c, 40, 100, 380, 6)
    # 枠
    F = Image.new('L', (Z, Z), 0); d = ImageDraw.Draw(F); d.rounded_rectangle((3, 3, Z - 4, Z - 4), 18, fill=255); o = Image.new('RGBA', (Z, Z)); o.paste(W, (0, 0), F); d = ImageDraw.Draw(o); big = 'ogi' in id or id in ('n_kuchiku', 'x_arcanestorm', 'x_phantombow', 'x_execute', 'x_dawn', 'x_ghostmarch', 'x_nightfall'); d.rounded_rectangle((3, 3, Z - 4, Z - 4), 18, outline=(30, 24, 18, 255), width=7); d.rounded_rectangle((4, 4, Z - 5, Z - 5), 17, outline=(236, 190, 84, 255) if big or q['kind'] == 'buff' else (150, 146, 140, 255), width=4); return o.resize((64, 64), Image.LANCZOS)
ids = list(J['new']); N = n0 + len(ids); out = Image.new('RGBA', (1024, 64 * -(-N // 16))); out.paste(base.crop((0, 0, 1024, min(base.height, out.height))), (0, 0))
for k, id in enumerate(ids): i = n0 + k; out.paste(one(id, J['new'][id]), (i % 16 * 64, i // 16 * 64))
out.save(H + 'skico.png', optimize=True); out.crop((0, n0 // 16 * 64, 1024, out.height)).save('/tmp/a.png'); print(out.size, os.path.getsize(H + 'skico.png') >> 10)
