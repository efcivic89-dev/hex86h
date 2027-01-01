"""PNG → WebP。法線は1024を512に、発光/粗さは半分の大きさに。Godot取り込み設定も作る"""
import glob, os, sys, cv2, re
D = '/home/claude/hex86h/godot/assets/m4/'
T = open('/home/claude/bl/sc.py').read().split("open(png + '.import', 'w').write('")[1].split("' % (res")[0].encode().decode('unicode_escape')
def imp(f, n):
    if not os.path.exists(f + '.import'): open(f + '.import', 'w').write(T % ('res://assets/m4/' + os.path.basename(f), 1 if n else 2))
k = 0
for f in sorted(glob.glob(D + '*.png')):
    if not os.path.exists(f.rsplit('_', 1)[0] + '.glb') or not re.match(os.environ.get('ONLY', ''), os.path.basename(f)): continue   # 生成中
    s = f[-5]; im = cv2.imread(f); w = im.shape[0]
    if s == 'p' or (s == 'n' and w >= 1024 and not re.match(r'(hellcoach|nightmare)_', os.path.basename(f))): im = cv2.resize(im, (w // 2, w // 2), interpolation=cv2.INTER_AREA)
    b = os.path.basename(f); w = im.shape[0]   # SMALL
    if re.match(r'g_', b): lim = 512 if s != 'p' else 256
    elif re.match(r'(hw_|hp_|fx_)', b): lim = 256
    elif s == 'p' and re.match(r'(hb_|hero_|boss_)', b): lim = 256
    elif re.match(r'hero_', b): lim = 512
    elif re.match(r'n_', b) and s == 'p': lim = 128
    elif re.match(r'(hellcoach|nightmare)_', b): lim = 1024 if s == 'n' else 2048
    elif s == 'n': lim = 512
    else: lim = 2048
    if w > lim: im = cv2.resize(im, (lim, lim), interpolation=cv2.INTER_AREA)
    o = f[:-4] + '.webp'; cv2.imwrite(o, im, [cv2.IMWRITE_WEBP_QUALITY, 101 if s == "p" else (84 if s != "n" else 89)]); os.remove(f); k += 1
    if os.path.exists(f + '.import'): os.remove(f + '.import')
for f in glob.glob(D + '*.webp'): imp(f, f[-6] == 'n')
print(k, 'converted')

# LIGHTN: 小さく映る物の法線は、半分の容量の形式にする（主人公・主・地面は高品質のまま）
for f in glob.glob(D + '*_n.webp.import'):
    b = os.path.basename(f); q = open(f).read()
    if not re.match(r'(t_|hb_|boss_)', b) and 'normal_map=1' in q: open(f, 'w').write(q.replace('normal_map=1', 'normal_map=2'))

# LOSSY: 悪魔の馬車は大写しになるので、圧縮のにじまない形式で（ファイルも小さい）
for f in glob.glob(D + '*.webp.import'):
    if re.match(r'(hellcoach|nightmare|hellwheel)_', os.path.basename(f)):
        q = open(f).read(); q = q.replace('compress/mode=2', 'compress/mode=1').replace('lossy_quality=0.7', 'lossy_quality=0.82'); open(f, 'w').write(q)

# 敵と装備：数が多いので、ファイルの小さい形式で（読み込む時にほどく）
MN = set(re.findall(r'^\t"(\w+)": \{"n"', open('/home/claude/hex86h/godot/mondata.gd').read(), re.M))
for f in [f for f in glob.glob(D + '*.webp.import') if os.path.basename(f).rsplit('_', 1)[0] in MN and '/n_' not in f] + glob.glob(D + 'n_*.webp.import') + glob.glob(D + 'gd_*.webp.import') + glob.glob(D + 'g_*.webp.import'):
    q = open(f).read()
    if 'compress/mode=2' in q: open(f, 'w').write(q.replace('compress/mode=2', 'compress/mode=1').replace('lossy_quality=0.7', 'lossy_quality=0.72'))
