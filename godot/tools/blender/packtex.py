"""PNG → WebP。法線は1024を512に、発光/粗さは半分の大きさに。Godot取り込み設定も作る"""
import glob, os, sys, cv2
D = '/home/claude/hex86h/godot/assets/m4/'
T = open('/home/claude/bl/sc.py').read().split("open(png + '.import', 'w').write('")[1].split("' % (res")[0].encode().decode('unicode_escape')
def imp(f, n):
    if not os.path.exists(f + '.import'): open(f + '.import', 'w').write(T % ('res://assets/m4/' + os.path.basename(f), 1 if n else 2))
k = 0
for f in sorted(glob.glob(D + '*.png')):
    if not os.path.exists(f.rsplit('_', 1)[0] + '.glb'): continue   # 生成中
    s = f[-5]; im = cv2.imread(f); w = im.shape[0]
    if s == 'p' or (s == 'n' and w >= 1024): im = cv2.resize(im, (w // 2, w // 2), interpolation=cv2.INTER_AREA)
    o = f[:-4] + '.webp'; cv2.imwrite(o, im, [cv2.IMWRITE_WEBP_QUALITY, 101 if s == "p" else (84 if s != "n" else 89)]); os.remove(f); k += 1
    if os.path.exists(f + '.import'): os.remove(f + '.import')
for f in glob.glob(D + '*.webp'): imp(f, f[-6] == 'n')
print(k, 'converted')
