# 敵モデルの「光る目」の位置を、頭の骨からの位置として書き出す → eyemap.gd
# 使い方: python3 tools/blender/eyemap.py   （godot フォルダで）
import json, struct, glob, os, re, sys
import numpy as np
from PIL import Image
CT = {5120: 'i1', 5121: 'u1', 5122: '<i2', 5123: '<u2', 5125: '<u4', 5126: '<f4'}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
def load(f):
    d = open(f, 'rb').read(); l = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + l]); b = d[28 + l:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = np.dtype(CT[a['componentType']]); n = NC[a['type']]
        o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride', t.itemsize * n)
        r = np.stack([np.frombuffer(b, t, n, o + k * st) for k in range(a['count'])]).astype(float)
        if a.get('normalized'): r /= np.iinfo(t).max
        return r
    return j, acc
def eyes(nm, verbose=False):
    j, acc = load(f'assets/m4/{nm}.glb')
    if not j.get('skins'): return None
    sk = j['skins'][0]; names = [j['nodes'][i]['name'] for i in sk['joints']]; ib = acc(sk['inverseBindMatrices']).reshape(-1, 4, 4)   # 列優先→転置の形
    im = np.asarray(Image.open(f'assets/m4/{nm}_p.webp').convert('RGB')).astype(float)[..., 0] / 255.0; H, W = im.shape
    P = []
    for pr in j['meshes'][0]['primitives']:
        at = pr['attributes']; pos = acc(at['POSITION']); uv = acc(at['TEXCOORD_0']); jo = acc(at['JOINTS_0']).astype(int); we = acc(at['WEIGHTS_0']); ix = acc(pr['indices']).astype(int).ravel().reshape(-1, 3)
        main = jo[np.arange(len(jo)), we.argmax(1)]
        for t in ix:
            u = uv[t] * [W, H]; lo = np.floor(u.min(0)).astype(int); hi = np.ceil(u.max(0)).astype(int)
            if (hi - lo).max() > 200: continue
            s = im[max(0, lo[1]):hi[1] + 1, max(0, lo[0]):hi[0] + 1]
            if s.size == 0 or s.max() < 0.3: continue
            gx, gy = np.meshgrid(np.arange(lo[0], hi[0] + 1, .5) + .25, np.arange(lo[1], hi[1] + 1, .5) + .25)
            a, b_, c = u; den = (b_[1] - c[1]) * (a[0] - c[0]) + (c[0] - b_[0]) * (a[1] - c[1])
            if abs(den) < 1e-9: continue
            w0 = ((b_[1] - c[1]) * (gx - c[0]) + (c[0] - b_[0]) * (gy - c[1])) / den; w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den; w2 = 1 - w0 - w1
            ok = (w0 >= 0) & (w1 >= 0) & (w2 >= 0) & (gx >= 0) & (gy >= 0) & (gx < W) & (gy < H)
            if not ok.any(): continue
            e = im[gy[ok].astype(int), gx[ok].astype(int)]; q = w0[ok][:, None] * pos[t[0]] + w1[ok][:, None] * pos[t[1]] + w2[ok][:, None] * pos[t[2]]
            ar = np.linalg.norm(np.cross(pos[t[1]] - pos[t[0]], pos[t[2]] - pos[t[0]])) / max(1, ok.sum())
            for z, p in zip(e[e > .3], q[e > .3]): P.append([*p, z * ar, main[t[0]]])
    if not P: return None
    P = np.array(P); best = None
    for bn in ['head', 'jaw', 'body', 'neck', 'chest', 'spine', 'b1', 'hips']:
        if bn not in names: continue
        b = names.index(bn); Q = P[P[:, 4] == b]
        if len(Q) < 4: continue
        # 左右で対になる、いちばん明るいかたまり
        R = Q[(abs(Q[:, 0]) > .006) & (abs(Q[:, 0]) < .30)]; L = R[R[:, 0] > 0]; M = R[R[:, 0] < 0]
        if len(L) < 2 or len(M) < 2: continue
        rad = .03; c = []
        for s in (L, M):
            sub = s[:: max(1, len(s) // 300)]; w = np.array([s[np.linalg.norm(s[:, :3] - p[:3], axis=1) < rad][:, 3].sum() for p in sub]); c.append((sub, w))
        sc = -1
        for p, w in zip(*c[0]):
            dd = np.linalg.norm(c[1][0][:, :3] * [-1, 1, 1] - p[:3], axis=1); ok = dd < .035
            if not ok.any(): continue
            k = np.where(ok, c[1][1], 0).argmax(); v = min(w, c[1][1][k]) * (1 + 2.0 * max(0, p[2] - Q[:, 2].min()))
            if v > sc: sc = v; pair = (p[:3], c[1][0][k, :3])
        if sc <= 0: continue
        o = []
        for s, p in zip((L, M), pair):
            n = s[np.linalg.norm(s[:, :3] - p, axis=1) < rad]; o.append((n[:, :3] * n[:, 3:4]).sum(0) / n[:, 3].sum())
        loc = [(np.append(p, 1) @ ib[b])[:3] for p in o]
        return bn, o, loc
    return None
HUM = {1: (.032, .1125, .094), 0: (.030, .135, .094)}       # 人型：頭の骨から見た目の位置（1=普通 0=小柄）
def family(names): return 'hum' if 'clav_L' in names and 'hips' in names else 'wolf' if 'fu_L' in names else 'plant' if 'v0' in names else ''
def build(nm):
    j, acc = load(f'assets/m4/{nm}.glb'); sk = j['skins'][0]; n = [j['nodes'][k]['name'] for k in sk['joints']]
    ib = acc(sk['inverseBindMatrices']).reshape(-1, 4, 4); fam = family(n); r = eyes(nm); d = None
    if 'head' in n:
        b = ib[n.index('head')]; h = np.linalg.inv(b.T)[:3, 3]
        if fam == 'hum': d = np.array(HUM[int(h[1] > 1.5)])
        elif fam == 'wolf': d = (np.append(h + [.046, .026, .125], 1) @ b)[:3]
        elif fam == 'plant': d = (np.append(h + [.06, .16, .12], 1) @ b)[:3]
    if r and r[0] in ('head', 'b1'):
        L, R = r[2]; v = (L + R * [-1, 1, 1]) / 2          # 左右をそろえる
        ok = d is None or np.linalg.norm(v - d) < .065
        if nm in ('nightmare', 'cow') or nm.startswith(('ev_h', 'v_bull', 'v_ghostcow', 'v_ironcow', 'boss_16')): ok = True
        if fam == '' and r[0] == 'head' and abs(L[1] - R[1]) > .008: v = L if L[1] > R[1] else R * [-1, 1, 1]    # くもの目は上の対
        if ok: return r[0], v
    return ('head', d) if d is not None else None
if __name__ == '__main__':
    out = {}; miss = []
    for f in sorted(glob.glob('assets/m4/*.glb')):
        nm = os.path.basename(f)[:-4]
        if re.match(r'(g|hb|hc|hp|hw|fx|hero|vil)_|t_', nm): continue
        j, _ = load(f)
        if not j.get('skins') or not j.get('animations'): continue
        r = build(nm)
        if r is None: miss.append(nm)
        else: out[nm] = r
    print(len(out), 'なし:', miss)
    with open('eyemap.gd', 'w') as g:
        g.write('extends RefCounted\n## 光る目の位置（tools/blender/eyemap.py が書き出す）。モデル名 -> [骨, 左目]。その骨から見た位置で、右目は左右を返す\nconst E := {\n')
        for n, r in out.items(): g.write('\t"%s": ["%s", Vector3(%.4f, %.4f, %.4f)],\n' % (n, r[0], *r[1]))
        g.write('}\n')
