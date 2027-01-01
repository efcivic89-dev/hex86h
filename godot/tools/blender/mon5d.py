# newmon.gd と、敵の表（mondata/montr/monvar）への追記を書き出す
G = '/home/claude/hex86h/godot/'
def gv(v):
    if v is None: return 'null'
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, str): return '"%s"' % v
    if isinstance(v, (list, tuple)): return '[' + ', '.join(gv(x) for x in v) + ']'
    if isinstance(v, dict): return '{' + ', '.join('"%s": %s' % (k, gv(x)) for k, x in v.items()) + '}'
    return repr(float(v)) if isinstance(v, float) else str(v)
have = [n for n in N if os.path.exists(G + 'assets/m4/%s.glb' % n)] if not os.environ.get('ALL') else list(N)
OFF = {'mimic', 'burrow'}
o = ['extends RefCounted', '## 新しい敵（tools/blender/mon5*.py が書き出す）。モデル名=敵の種類', '', '## sz=大きさ gh=幽霊 cast=杖の構え fl=出始める階 ai=動き sh=撃ち方 el=属性 fly=浮く', 'const N := {']
MT, EX, XX, BS = [], [], [], []
import zlib as _z
for n in have:
    d = N[n]; k = C[n].kind; tr = d['tr']
    if tr and 'dblast' in tr: tr = {**tr, 'dblast': {**tr['dblast'], 'el': 'psn' if tr['dblast']['el'] == 'phys' else tr['dblast']['el']}}
    o.append('\t"%s": %s,' % (n, gv(dict(sz=float(d['sz']), gh=d['gh'], cast=bool(d['rng']) and k in ('hum', 'ghost', 'float', 'chain', 'quad'), fl=d['fl'], ai=d['ai'], sh=d['sh'], el=d['el'], k=k))))
    MT.append('\t"%s": %s,' % (n, gv(dict(n=d['n'], hp=float(d['hp']), dmg=[round(d['dm'] * .7, 1), round(d['dm'] * 1.3, 1)], spd=float(d['spd']), r=float(d['r']), rng=float(d['rng']), cd=float(d['cd'])))))
    EX.append('\t"%s": %s,' % (n, gv([float(round(6 + d['hp'] / 9)), float(round(26 + d['dm'] * 1.1)), float(d['xp'])])))
    XX.append('\t"%s": %s,' % (n, gv(dict(tr=tr, res=[float(x) for x in d['res']], ai=d['ai'], novar=1 if d['fx'] or k in ('chain', 'quad', 'bat', 'plant', 'blob') else 0, ghost=1 if d['gh'] else 0))))
    BS.append('\t"%s": "%s",' % (n, d['base']))
o.append('\t"gd_valk": {"sz": 1.0, "gh": false, "cast": false, "fl": 99, "ai": "", "sh": "", "el": "light", "k": "hum"},')
BS.append('\t"gd_valk": "duelist",')
MT.append('\t"gd_valk": {"n": "戦乙女", "hp": 150.0, "dmg": [16.0, 26.0], "spd": 3.6, "r": 0.34, "rng": 0.0, "cd": 0.85},')
o.append('}'); open(G + 'newmon.gd', 'w').write('\n'.join(o) + '\n')
SEEN = set()
def ins(f, head, lines):
    s = open(G + f).read().split('\n'); s = [l for l in s if not l.startswith(('\t"n_', '\t"gd_'))] if f not in SEEN else s; SEEN.add(f); i = next(i for i, l in enumerate(s) if l.startswith(head)); s[i + 1:i + 1] = lines; open(G + f, 'w').write('\n'.join(s))
ins('mondata.gd', 'const MT := {', MT); ins('mondata.gd', 'const EXT := {', EX); ins('montr.gd', 'const X := {', XX); ins('monvar.gd', 'const BASE := {', BS)
print(len(have), 'of', len(N))
