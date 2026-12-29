from PIL import Image
import os
n = open('/home/claude/gear/order.txt').read().split(','); C = 15; P = 160; O = '/home/claude/hex86h/godot/assets/hud/gearico.png'
W = Image.new('RGBA', (C * P, P * -(-len(n) // C)), (0, 0, 0, 0)); miss = []
for k, x in enumerate(n):
    p = '/home/claude/gear/ico/%s.png' % x
    if not os.path.exists(p): miss.append(x); continue
    a = Image.open(p).convert('RGBA'); a = a.point([min(255, int(255 * (v / 255) ** .82)) for v in range(256)] * 3 + list(range(256))); a = a.resize((P - 8, P - 8), Image.LANCZOS); W.paste(a, (k % C * P + 4, k // C * P + 4))
W.save(O, optimize=True); print('missing', len(miss), miss[:8], os.path.getsize(O) >> 10, 'KB')
