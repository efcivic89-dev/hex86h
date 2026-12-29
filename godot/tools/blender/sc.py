"""彫刻(SDF)→高密度メッシュ→Blenderで減面・UV・焼き込み・骨付け・glb書き出し。前は -Y、上は +Z、左は +X。"""
import numpy as np, math, os, sys, time
from skimage import measure
import bpy, bmesh
from mathutils import Vector, Matrix
V = lambda *a: np.array(a, dtype=np.float32)
RNG = np.random.default_rng(7)

# ------------------------------------------------ ノイズ（周期64^3 を3線形補間）
_N = RNG.random((64, 64, 64)).astype(np.float32)
def vnoise(p, f=1.0):
    q = p * f + 37.17
    i = np.floor(q).astype(np.int32); t = q - i; t = t * t * (3 - 2 * t)
    i0 = i & 63; i1 = (i + 1) & 63
    x0, y0, z0 = i0[..., 0], i0[..., 1], i0[..., 2]; x1, y1, z1 = i1[..., 0], i1[..., 1], i1[..., 2]
    tx, ty, tz = t[..., 0], t[..., 1], t[..., 2]
    a = _N[x0, y0, z0] * (1 - tx) + _N[x1, y0, z0] * tx; b = _N[x0, y1, z0] * (1 - tx) + _N[x1, y1, z0] * tx
    c = _N[x0, y0, z1] * (1 - tx) + _N[x1, y0, z1] * tx; d = _N[x0, y1, z1] * (1 - tx) + _N[x1, y1, z1] * tx
    return (a * (1 - ty) + b * ty) * (1 - tz) + (c * (1 - ty) + d * ty) * tz
def fbm(p, f=1.0, o=4):
    s = 0; a = 0.5; n = 0
    for _ in range(o):
        s = s + a * vnoise(p, f); n += a; f *= 2.03; a *= 0.5
    return s / n

# ------------------------------------------------ 距離関数
def rcone(a, b, ra, rb):
    a = V(*a); b = V(*b); ab = b - a; L = float(ab @ ab) + 1e-9
    def f(p):
        t = np.clip(((p - a) @ ab) / L, 0, 1)
        return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)
    r = max(ra, rb); return f, np.minimum(a, b) - r, np.maximum(a, b) + r
def ell(c, r, rot=None):
    c = V(*c); r = V(*r) if hasattr(r, '__len__') else V(r, r, r); R = None if rot is None else rotm(rot); m = float(r.max())
    def f(p):
        q = p - c
        if R is not None: q = q @ R
        k0 = np.linalg.norm(q / r, axis=-1); k1 = np.linalg.norm(q / (r * r), axis=-1) + 1e-9
        return k0 * (k0 - 1.0) / k1
    return f, c - m, c + m
def rbox(c, h, rd=0.01, rot=None):
    c = V(*c); h = V(*h) - rd; R = None if rot is None else rotm(rot); m = float(np.linalg.norm(h) + rd)
    def f(p):
        q = p - c
        if R is not None: q = q @ R
        q = np.abs(q) - h
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - rd
    return f, c - m, c + m
def torus(c, R0, r, rot=None, sc=(1, 1, 1)):
    c = V(*c); R = None if rot is None else rotm(rot); m = float(R0 * max(sc) + r); s = V(*sc)
    def f(p):
        q = p - c
        if R is not None: q = q @ R
        q = q / s
        return (np.hypot(np.hypot(q[..., 0], q[..., 1]) - R0, q[..., 2]) - r) * min(sc)
    return f, c - m, c + m
def rotm(e):
    return np.array(Matrix.Rotation(e[2], 3, 'Z') @ Matrix.Rotation(e[1], 3, 'Y') @ Matrix.Rotation(e[0], 3, 'X'), dtype=np.float32)
def path(pts, rs):   # 折れ線の管（角・触手・尾）
    fs = [rcone(pts[i], pts[i + 1], rs[i], rs[i + 1]) for i in range(len(pts) - 1)]
    def f(p):
        d = fs[0][0](p)
        for g in fs[1:]: d = np.minimum(d, g[0](p))
        return d
    return f, np.min([g[1] for g in fs], 0), np.max([g[2] for g in fs], 0)
def skirt(z0, z1, r0, r1, folds=9, amp=0.02, rag=0.08, seed=0, dy=0.0, sq=0.85, cx=0.0, back=0.0):
    """z0=上 z1=裾。ひだと破れた裾のある布の円錐（中は詰まっている）"""
    m = max(r0, r1) + amp + 0.05
    def f(p):
        x = p[..., 0] - cx; y = (p[..., 1] - dy) / sq; z = p[..., 2]
        t = np.clip((z0 - z) / (z0 - z1), 0, 1); th = np.arctan2(y, x); r = np.hypot(x, y)
        n = vnoise(np.stack([np.cos(th) * 2 + seed, np.sin(th) * 2, z * 1.5], -1), 1.3)
        R = r0 + (r1 - r0) * t ** 0.85 + amp * t * np.sin(th * folds + n * 5 + z * 2) + back * t * t * np.maximum(0, np.sin(th))
        hem = z1 + rag * (vnoise(np.stack([np.cos(th) * 3.3, np.sin(th) * 3.3 + seed, z * 0], -1), 2.2) ** 2 * 1.6 + 0.35 * np.abs(((th * folds * 0.8) % 1.0) - 0.5))
        return np.maximum(np.maximum((r - R) * 0.8, z - z0), hem - z)
    return f, V(cx - m, dy - m, z1 - 0.02), V(cx + m, dy + m, z0 + 0.02)
def shell(top, w0, w1, h, y, amp=0.02, rag=0.12, th=0.016, seed=0, curve=0.12, folds=5, out=0.12):
    """背中のマント：上端 top(z)、幅 w0→w1、長さ h。y=背中の位置"""
    def f(p):
        x = p[..., 0]; z = p[..., 2]; t = np.clip((top - z) / h, 0, 1.2); w = w0 + (w1 - w0) * t
        n = vnoise(np.stack([x * 3 + seed, z * 1.4, x * 0], -1), 1.5)
        yy = y + out * t + amp * (0.3 + t) * np.sin(x / max(w1, .1) * folds * 3.0 + n * 4) - curve * (x / w) ** 2 * (1 - 0.6 * t)
        hem = top - h + rag * vnoise(np.stack([x * 14 + seed, x * 0, x * 0], -1), 1.0) ** 2 * 1.8
        return np.maximum(np.maximum((np.abs(p[..., 1] - yy) - th) * 0.7, np.abs(x) - w), np.maximum(z - top, hem - z))
    m = max(w0, w1) + 0.05
    return f, V(-m, y - curve - 0.12, top - h - 0.02), V(m, y + out * 1.3 + amp * 2 + 0.06, top + 0.03)

def disp(g, fn):     # 表面の凹凸
    f, lo, hi = g
    return (lambda p: f(p) - fn(p)), lo - 0.04, hi + 0.04
def wrinkle(a=0.006, f=18): return lambda p: a * (np.abs(fbm(p, f, 3) - 0.5) * -4 + 0.6)
def lumpy(a=0.02, f=6): return lambda p: a * (fbm(p, f, 3) - 0.5) * 2
def fur(a=0.02, f=16, d=(0, 1, -.6)): 
    d = V(*d); d = d / np.linalg.norm(d)
    def g(p):
        q = p - 0.82 * (p @ d)[..., None] * d
        return a * (fbm(q, f, 3) - 0.45) * 2
    return g

# ------------------------------------------------ 材質: 色1, 色2, 粗さ, 金属, 発光, 肌理(grain, weave, crack, scratch)
MATS = {
 'skin':  ((.50,.34,.27),(.36,.20,.16),.62,0,0,(.5,0,.15,0)), 'rot': ((.30,.32,.20),(.17,.09,.06),.55,0,0,(.6,0,.7,0)),
 'pale':  ((.62,.58,.54),(.40,.30,.31),.5,0,0,(.35,0,.45,0)), 'flesh': ((.42,.09,.07),(.20,.03,.03),.32,0,0,(.7,0,.5,0)),
 'bone':  ((.66,.60,.46),(.30,.22,.13),.6,0,0,(.5,0,.6,.1)), 'cloth': ((.22,.17,.13),(.10,.08,.065),.95,0,0,(.35,1,0,0)),
 'cloth2':((.30,.05,.05),(.12,.02,.025),.92,0,0,(.35,1,0,0)), 'leather':((.15,.09,.055),(.07,.04,.03),.6,0,0,(.8,0,.35,.2)),
 'steel': ((.42,.42,.44),(.14,.10,.08),.38,1,0,(.25,0,0,1)), 'dark': ((.012,.01,.012),(.005,.005,.006),.95,0,0,(0,0,0,0)),
 'gold':  ((.70,.46,.16),(.25,.14,.05),.35,1,0,(.25,0,0,.8)), 'iron': ((.13,.13,.14),(.10,.055,.035),.5,1,0,(.5,0,.1,.9)),
 'rust':  ((.26,.11,.05),(.09,.045,.03),.8,.5,0,(.9,0,.3,.4)), 'wood': ((.17,.105,.06),(.075,.045,.03),.85,0,0,(.5,0,.5,.6)),
 'hair':  ((.07,.055,.045),(.03,.025,.02),.6,0,0,(.3,0,0,.8)), 'fur': ((.14,.125,.12),(.05,.045,.045),.9,0,0,(.5,0,0,1)),
 'horn':  ((.12,.10,.085),(.04,.03,.028),.45,0,0,(.4,0,.5,.6)), 'glow': ((1,.3,.08),(1,.12,.03),.5,0,1,(0,0,0,0)),
 'blood': ((.16,.008,.008),(.06,.0,.0),.18,0,0,(.2,0,0,0)), 'teeth': ((.60,.52,.34),(.28,.18,.08),.4,0,0,(.2,0,.2,0)),
 'chitin':((.07,.05,.045),(.025,.015,.02),.28,0,0,(.5,0,.35,.3)), 'stone': ((.30,.29,.27),(.12,.115,.105),.92,0,0,(1,0,.7,0)),
 'wrap':  ((.46,.38,.26),(.20,.14,.09),.95,0,0,(.4,1,.2,0)), 'ecto': ((.6,.8,.9),(.35,.5,.65),.4,0,.12,(.3,0,0,0)),
 'moss':  ((.09,.13,.04),(.04,.05,.02),1,0,0,(1,0,.3,0)), 'bark': ((.12,.09,.065),(.045,.035,.028),.95,0,0,(.7,0,.9,.6)),
 'brick': ((.25,.235,.22),(.11,.105,.10),.92,0,0,(1,0,.35,0)), 'plank': ((.17,.115,.075),(.075,.052,.036),.88,0,0,(.45,0,.2,1)), 'tile': ((.10,.075,.07),(.045,.036,.036),.85,0,0,(.9,0,.3,.2)), 'plaster': ((.36,.32,.25),(.19,.155,.115),.95,0,0,(.7,0,.8,0)),
 'soil': ((.085,.062,.043),(.04,.03,.022),1,0,0,(1,0,.2,0)), 'win': ((1,.52,.16),(.9,.3,.05),.5,0,1,(.2,0,0,0)), 'paint': ((.05,.055,.055),(.03,.022,.018),.42,.6,0,(.5,0,.2,.8)), 'red': ((.32,.03,.025),(.13,.015,.012),.6,0,0,(.6,0,.3,.6)), 'snow': ((.72,.76,.82),(.5,.56,.66),.7,0,0,(.4,0,0,0)),
 'magma': ((.085,.07,.065),(.03,.022,.02),.9,0,0,(1,0,.8,0)), 'frostrock': ((.42,.50,.58),(.18,.25,.34),.45,0,0,(.6,0,.9,0)), 'starhide': ((.07,.055,.13),(.02,.015,.05),.5,0,0,(.6,0,.6,0)), 'orb': ((.5,.8,1),(.3,.6,1),.3,0,1,(0,0,0,0)),
 'mail':  ((.16,.16,.17),(.05,.045,.04),.45,.9,0,(.3,1,0,.3)), 'fat': ((.42,.36,.24),(.24,.13,.10),.42,0,0,(.5,0,.4,0)), 'crystal': ((.45,.30,.80),(.2,.1,.5),.15,0,.45,(.1,0,.3,0)),
 'ice':   ((.45,.62,.72),(.20,.34,.46),.18,0,.05,(.3,0,.8,.2)), 'lava': ((1,.28,.05),(.7,.08,.01),.6,0,.9,(.3,0,0,0)),
}
class Sculpt:
    def __init__(s, bones, h=0.012, mats=None, seed=0):
        s.B = bones; s.P = []; s.M = []; s.warp = None; s.h = h; s.mats = dict(MATS); s.mats.update(mats or {}); s.seed = seed
    def add(s, g, mat, bone, k=0.02, d=None, sub=False, w=None, tau=None):
        """k=なめらかにつなぐ幅。sub=True で削る"""
        if d is not None: g = disp(g, d)
        s.P.append(dict(f=g[0], lo=np.asarray(g[1], np.float32), hi=np.asarray(g[2], np.float32), mat=mat, bone=bone, k=k, sub=sub, w=w, tau=tau)); return s
    def mir(s, mk, mat, bone, **kw):   # 左右対称 mk(sign)
        for sg, n in ((1, 'L'), (-1, 'R')): s.add(mk(sg), mat, bone.replace('#', n), **kw)
    def mesh(s, vf, mat, bone, smooth=False): s.M.append((np.asarray(vf[0], np.float32), vf[1], mat, bone, smooth))
    def surface(s):
        lo = np.min([p['lo'] for p in s.P if not p['sub']], 0) - 3 * s.h; hi = np.max([p['hi'] for p in s.P if not p['sub']], 0) + 3 * s.h; lo = lo - (.35 if s.warp else 0); hi = hi + (.35 if s.warp else 0)
        n = np.ceil((hi - lo) / s.h).astype(int) + 1
        ax = [lo[i] + np.arange(n[i], dtype=np.float32) * s.h for i in range(3)]
        D = np.full(n, 0.3, np.float32)
        for q in s.P:
            pad = q['k'] + 2.5 * s.h + (.35 if s.warp else 0)
            a = np.clip(np.floor((q['lo'] - pad - lo) / s.h).astype(int), 0, n); b = np.clip(np.ceil((q['hi'] + pad - lo) / s.h).astype(int) + 1, 0, n)
            if (b <= a).any(): continue
            sl = tuple(slice(a[i], b[i]) for i in range(3))
            P = np.stack(np.meshgrid(ax[0][sl[0]], ax[1][sl[1]], ax[2][sl[2]], indexing='ij'), -1)
            d = q['f'](P if s.warp is None else s.warp(P)).astype(np.float32); c = D[sl]; k = q['k']
            if q['sub']:
                hh = np.maximum(k - np.abs(c + d), 0) / max(k, 1e-6); D[sl] = np.maximum(c, -d) + hh * hh * k * .25
            else:
                hh = np.maximum(k - np.abs(c - d), 0) / max(k, 1e-6); D[sl] = np.minimum(c, d) - hh * hh * k * .25
        v, f, nr, _ = measure.marching_cubes(D, 0.0, spacing=(s.h,) * 3)
        v = v.astype(np.float32) + lo
        # 小さなゴミを捨てる
        from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
        g = coo_matrix((np.ones(len(f)), (f[:, 0], f[:, 1])), shape=(len(v),) * 2); g2 = coo_matrix((np.ones(len(f)), (f[:, 1], f[:, 2])), shape=(len(v),) * 2)
        _, lab = connected_components(g + g2, directed=False); cnt = np.bincount(lab); keep = cnt[lab] > 60
        idx = -np.ones(len(v), int); idx[keep] = np.arange(keep.sum()); f = f[keep[f].all(1)]
        return v[keep], idx[f]
    def attrib(s, v, want_w=True):
        """各頂点の材質(最も近い部品)と骨の重み"""
        n = len(v); best = np.full(n, 9.0, np.float32); mi = np.zeros(n, int); names = list(s.mats)
        bn = list(s.B); W = np.zeros((n, len(bn)), np.float32)
        for q in s.P:
            ex = .12 + (.35 if s.warp else 0); m = ((v > q['lo'] - ex) & (v < q['hi'] + ex)).all(1)
            if not m.any(): continue
            d = q['f'](v[m] if s.warp is None else s.warp(v[m])); idx = np.where(m)[0]
            if q['sub']:
                if q['mat'] is not None:
                    t = np.abs(d) < s.h * 1.3; mi[idx[t]] = names.index(q['mat']); best[idx[t]] = -5
                continue
            t = d < best[idx] - 1e-5; best[idx[t]] = d[t]; mi[idx[t]] = names.index(q['mat'])
            if want_w:
                e = np.exp(-np.maximum(d, 0) / (q['tau'] or 0.018))
                if q['w'] is not None:
                    for b, wv in q['w'](v[m]).items(): W[idx, bn.index(b)] += e * wv
                else: W[idx, bn.index(q['bone'])] += e
        W[W < 0.02 * W.max(1, keepdims=True)] = 0
        o = np.argsort(-W, 1)[:, 4:]; np.put_along_axis(W, o, 0, 1); W /= W.sum(1, keepdims=True) + 1e-9
        return mi, W, names, bn

# ------------------------------------------------ 硬い部品（刃・棒など）
def m_lathe(prof, seg=10, a=(0, 0, 0), b=(0, 0, 1)):
    """回転体。prof=[(位置0..1, 半径)] を a→b の軸に沿って"""
    a = Vector(a); b = Vector(b); d = (b - a); q = d.to_track_quat('Z', 'Y').to_matrix(); L = d.length; vs = []; fs = []
    for t, r in prof:
        for i in range(seg):
            an = i / seg * 2 * math.pi; vs.append(tuple(a + q @ Vector((math.cos(an) * r, math.sin(an) * r, t * L))))
    for j in range(len(prof) - 1):
        for i in range(seg):
            k = (i + 1) % seg; fs.append((j * seg + i, j * seg + k, (j + 1) * seg + k, (j + 1) * seg + i))
    fs.append(tuple(range(seg))[::-1]); fs.append(tuple((len(prof) - 1) * seg + i for i in range(seg))); return vs, fs
def m_blade(outline, th=0.012, bevel=0.35, M=None):
    """輪郭(x,z)の刃。中央が厚く縁が薄い"""
    o = np.array(outline, float); c = o.mean(0); inn = c + (o - c) * np.array([bevel, .92]); n = len(o); vs = []
    vs += [(x, 0, z) for x, z in o]; vs += [(x, -th, z) for x, z in inn]; vs += [(x, th, z) for x, z in inn]; fs = []
    for i in range(n):
        k = (i + 1) % n; fs.append((i, k, n + k, n + i)); fs.append((k, i, 2 * n + i, 2 * n + k))
    fs.append(tuple(n + i for i in range(n))); fs.append(tuple(2 * n + i for i in range(n))[::-1])
    return xf((vs, fs), M)
def m_box(c, h, rot=(0, 0, 0), taper=1.0):
    R = rotm(rot); vs = [(np.array([x * h[0] * (taper if z > 0 else 1), y * h[1] * (taper if z > 0 else 1), z * h[2]]) @ R.T + np.array(c)) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    return vs, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
def xf(vf, M):
    if M is None: return vf
    return [tuple(M @ Vector(v)) for v in vf[0]], vf[1]
def TR(loc=(0, 0, 0), rot=(0, 0, 0), sc=1.0):
    R = Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X'); return Matrix.Translation(loc) @ R @ Matrix.Diagonal((sc, sc, sc, 1))

# ------------------------------------------------ Blender
def reset(): 
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = int(os.environ.get('THR', '2'))
    if sc.world is None: sc.world = bpy.data.worlds.new('w')
    return sc
def to_obj(name, v, f, smooth=True):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, x)) for x in v], [], [tuple(map(int, x)) for x in f]); me.update()
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    me.polygons.foreach_set('use_smooth', [smooth] * len(me.polygons)); return ob
def sel(*o):
    bpy.ops.object.select_all(action='DESELECT')
    for x in o: x.select_set(True)
    bpy.context.view_layer.objects.active = o[-1]

CELL = (.52, .52, .24); MOSS = 0.0; MOSSC = (.05, .075, .022)
def _h3(i): q = np.sin(i @ np.array([127.1, 311.7, 74.7])) * 43758.5453; return q - np.floor(q)
def cellhash(p, n, cs, shift=True):
    z = np.floor(p[:, 2] / cs[2]); ax = np.abs(n[:, 0]) > np.abs(n[:, 1]); u = np.where(ax, p[:, 1], p[:, 0]); return _h3(np.stack([np.floor(u / cs[0] + (.5 * (z % 2) if shift else 0)), z, ax * 5.0], -1))
def brickd(dep=.022, cs=None, j=.03):   # 目地の溝とレンガごとの出っ張り
    def f(p):
        c = cs or CELL; z = p[..., 2] / c[2]; row = np.floor(z); fz = np.abs(z - row - .5) * 2; best = 0
        g = lambda u: np.abs((u / c[0] + .5 * (row % 2)) % 1 - .5) * 2
        dx = np.abs(p[..., 0] - p[..., 0]); fx, fy = g(p[..., 0]), g(p[..., 1]); w = .045; lim = lambda q, l: np.clip((q - (1 - w / l * .5)) / (w / l * .5), 0, 1)
        nb = vnoise(np.stack([np.floor(p[..., 0] / c[0] + .5 * (row % 2)) + .5, row + .5, np.floor(p[..., 1] / c[0] + .5 * (row % 2)) + .5], -1) * 7.3, 1.0)
        return (nb - .5) * j - dep * np.maximum(lim(fz, c[2]), np.minimum(lim(fx, c[0]), 1) * (np.abs(FACE[0]) == 0) if FACE[0] is not None else np.maximum(lim(fz, c[2]), np.minimum(np.maximum(lim(fx, c[0]), lim(fy, c[0])), 1) * .8)) + .012 * (fbm(p, 9, 3) - .5)
    return f
FACE = [None]
def plankd(w=.16, dep=.016, ax=0):
    def f(p): u = p[..., ax] / w; i = np.floor(u); g = np.abs(u - i - .5) * 2; return -dep * np.clip((g - .86) / .14, 0, 1) + .010 * (vnoise(np.stack([i * 3.7, i * 0, i * 1.3], -1), 1.0) - .5) + .006 * (fbm(p * V(*[14 if k == ax else 2 for k in range(3)]), 1.0, 3) - .5)
    return f
def paint(v, nr, mi, names, mats, cav, seed=0, dirt=.5, blood=0.0, ground=.35):
    """頂点の色・粗さ・金属・発光。くぼみに汚れ、出っ張りに擦れ、足元に泥、返り血"""
    c1 = np.array([mats[n][0] for n in names])[mi]; c2 = np.array([mats[n][1] for n in names])[mi]
    pr = np.array([[mats[n][2], mats[n][3], mats[n][4]] for n in names], float)[mi]; tx = np.array([mats[n][5] for n in names], float)[mi]
    a = fbm(v + seed, 5.0, 4); b = fbm(v + seed + 9, 22.0, 3)
    t = np.clip((a - .5) * 3.2 + (b - .5) * 1.6 + .42 + cav * dirt * 1.4, 0, 1)[:, None]
    c = c1 * (1 - t) + c2 * t
    for nm_, cs, amp in (('brick', CELL, .75), ('plank', (.16, 9.0, 9.0), .55), ('tile', (.2, .2, .11), .7), ('stone', (.9, .9, .9), .2)):
        if nm_ in names:
            m_ = mi == names.index(nm_)
            if m_.any(): c[m_] *= (1 - amp / 2 + amp * cellhash(v[m_], nr[m_], cs, nm_ == 'brick'))[:, None]
    if MOSS > 0:
        up = np.clip(nr[:, 2] * 1.3 + .1, 0, 1) * np.clip((fbm(v + 3, 1.7, 4) - .5) * 5 + MOSS, 0, 1) * (~(pr[:, 2] > .3)); up = np.clip(up + np.clip(cav, 0, 1) * MOSS * .3, 0, 1); c = c * (1 - up[:, None] * .85) + np.array(MOSSC) * (.6 + a[:, None] * .9) * up[:, None] * .85; pr[:, 0] = np.maximum(pr[:, 0], up * .95); pr[:, 1] *= 1 - up
    edge = np.clip(-cav - .12, 0, 1)[:, None]; met = pr[:, 1:2]
    c = c * (1 + edge * (0.7 + 1.1 * met)); c = c * (1 - np.clip(cav, 0, 1)[:, None] * .62)
    for nm_, lc, wd in (('magma', (1, .26, .03), .022), ('frostrock', (.35, .8, 1), .012), ('starhide', (.75, .35, 1), .016)):
        if nm_ in names and (mi == names.index(nm_)).any():
            m_ = mi == names.index(nm_); q_ = np.abs(fbm(v + seed, 4.2, 3) - .5) + .02 * vnoise(v, 30); g_ = np.clip(1.6 - q_ / wd, 0, 1) * m_ * np.clip(.55 + cav, .25, 1); c = c * (1 - g_[:, None]) + np.array(lc) * g_[:, None]; pr[:, 2] = np.maximum(pr[:, 2], g_)
    em = pr[:, 2] > .3
    if blood > 0:
        bl = np.clip((fbm(v * V(1, 1, .45) + seed + 4, 4.5, 4) - (.66 - blood * .2)) * 7, 0, 1) * (~em); c = c * (1 - bl[:, None]) + np.array([.10, .004, .004]) * bl[:, None]; pr[:, 0] = pr[:, 0] * (1 - bl) + .36 * bl
    z = v[:, 2] - v[:, 2].min(); g = np.clip(1 - z / .45, 0, 1) * (a * 1.4) * ground * (~em); c = c * (1 - g[:, None]) + np.array([.045, .034, .024]) * g[:, None]; pr[:, 0] = np.clip(pr[:, 0] + g * .3, 0, 1); pr[:, 1] *= (1 - g * .8)
    pr[:, 0] = np.clip(pr[:, 0] + t[:, 0] * .18 * pr[:, 1], .05, 1); full = em & (np.array([mats[n][4] for n in names])[mi] > .3); c[full] = c1[full] * (1 - .5 * t[full]) + c2[full] * .5 * t[full]
    return np.clip(c, 0, 1), pr, tx
def cavity(ob, it=3):
    """くぼみ(+)/出っ張り(-) を -1..1 で"""
    me = ob.data; n = len(me.vertices); co = np.empty(n * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); nr = np.empty(n * 3); me.vertices.foreach_get('normal', nr); nr = nr.reshape(-1, 3)
    e = np.empty(len(me.edges) * 2, int); me.edges.foreach_get('vertices', e); e = e.reshape(-1, 2)
    from scipy.sparse import coo_matrix
    A = coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(n, n)).tocsr(); dg = np.maximum(np.asarray(A.sum(1)).ravel(), 1)
    out = np.zeros(n); q = co.copy(); el = np.linalg.norm(co[e[:, 0]] - co[e[:, 1]], axis=1).mean() + 1e-9
    for k in range(it * 3):
        q = (A @ q) / dg[:, None]
        if k in (0, it, it * 3 - 1): out += ((q - co) * nr).sum(1) / (el * (1 + k * .55))
    return np.clip(out * 1.1, -1, 1), nr

def hi_material():
    m = bpy.data.materials.new('hi'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); N = nt.nodes.new; L = nt.links.new
    out = N('ShaderNodeOutputMaterial'); bs = N('ShaderNodeBsdfPrincipled'); em = N('ShaderNodeEmission')
    at = lambda n: (lambda x: (setattr(x, 'attribute_name', n), x)[1])(N('ShaderNodeAttribute'))
    col, prm, tex = at('col'), at('prm'), at('tex'); tc = N('ShaderNodeTexCoord'); P = tc.outputs['Object']
    def math_(op, a, b):
        x = N('ShaderNodeMath'); x.operation = op
        for i, q in enumerate((a, b)):
            if isinstance(q, (int, float)): x.inputs[i].default_value = q
            else: L(q, x.inputs[i])
        return x.outputs[0]
    def noise(s, d=6, r=.6):
        x = N('ShaderNodeTexNoise'); x.inputs['Scale'].default_value = s; x.inputs['Detail'].default_value = d; x.inputs['Roughness'].default_value = r; L(P, x.inputs['Vector']); return x.outputs[0]
    sp = N('ShaderNodeSeparateColor'); L(tex.outputs['Color'], sp.inputs[0]); grain, weave, crack = sp.outputs[0], sp.outputs[1], sp.outputs[2]; scr = tex.outputs['Alpha']
    n1 = noise(55); n2 = noise(150, 3)
    vo = N('ShaderNodeTexVoronoi'); vo.feature = 'DISTANCE_TO_EDGE'; vo.inputs['Scale'].default_value = 26; L(P, vo.inputs['Vector']); vr = N('ShaderNodeMapRange'); vr.inputs[1].default_value = 0; vr.inputs[2].default_value = .09; L(vo.outputs['Distance'], vr.inputs[0]); ck = vr.outputs[0]
    def wave(ax, s):
        x = N('ShaderNodeTexWave'); x.bands_direction = ax; x.inputs['Scale'].default_value = s; x.inputs['Distortion'].default_value = 1.2; x.inputs['Detail'].default_value = 1; L(P, x.inputs['Vector']); return x.outputs[1]
    wv = math_('MULTIPLY', math_('MAXIMUM', wave('X', 48), wave('Y', 48)), wave('Z', 48))
    mp = N('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (46, 46, 5); L(P, mp.inputs['Vector']); st = N('ShaderNodeTexNoise'); st.inputs['Scale'].default_value = 2.4; st.inputs['Detail'].default_value = 5; L(mp.outputs[0], st.inputs['Vector']); streak = st.outputs[0]
    hgt = math_('ADD', math_('ADD', math_('MULTIPLY', math_('ADD', n1, math_('MULTIPLY', n2, .4)), grain), math_('MULTIPLY', wv, math_('MULTIPLY', weave, .55))), math_('ADD', math_('MULTIPLY', ck, math_('MULTIPLY', crack, .6)), math_('MULTIPLY', streak, scr)))
    bp = N('ShaderNodeBump'); bp.inputs['Strength'].default_value = .85; bp.inputs['Distance'].default_value = .008; L(hgt, bp.inputs['Height'])
    # 色のムラ: 細かいノイズ・ひび・布目
    f = math_('ADD', .55, math_('MULTIPLY', n1, .85)); f = math_('MULTIPLY', f, math_('SUBTRACT', 1.0, math_('MULTIPLY', crack, math_('MULTIPLY', math_('SUBTRACT', 1.0, ck), .55)))); f = math_('MULTIPLY', f, math_('SUBTRACT', 1.12, math_('MULTIPLY', weave, math_('MULTIPLY', math_('SUBTRACT', 1.0, wv), .3)))); f = math_('MULTIPLY', f, math_('ADD', math_('SUBTRACT', 1.0, math_('MULTIPLY', scr, .35)), math_('MULTIPLY', scr, math_('MULTIPLY', streak, .7))))
    ao = N('ShaderNodeAmbientOcclusion'); ao.samples = 12; ao.inputs['Distance'].default_value = .28; aof = math_('ADD', .22, math_('MULTIPLY', math_('POWER', ao.outputs['AO'], 1.35), .78))
    ps = N('ShaderNodeSeparateColor'); L(prm.outputs['Color'], ps.inputs[0]); emi = ps.outputs[2]
    tot = math_('MULTIPLY', f, aof); mx = math_('ADD', math_('MULTIPLY', tot, math_('SUBTRACT', 1.0, emi)), emi)
    mul = N('ShaderNodeVectorMath'); mul.operation = 'SCALE'; L(col.outputs['Color'], mul.inputs[0]); L(mx, mul.inputs['Scale'])
    rg = math_('ADD', ps.outputs[0], math_('MULTIPLY', math_('SUBTRACT', n1, .5), .35)); cc = N('ShaderNodeCombineColor'); L(emi, cc.inputs[0]); L(rg, cc.inputs[1]); L(ps.outputs[1], cc.inputs[2])
    L(bp.outputs[0], bs.inputs['Normal']); m['x'] = 1
    return m, dict(out=out, bs=bs, em=em, col=mul.outputs[0], orm=cc.outputs[0], ao=ao, bp=bp, L=L, nt=nt)

def finish(S, name, outdir, tris=5000, tex=512, armature=None, anims=None, blood=.3, dirt=.55, ground=.35, seed=0, keep_blend=False, normal_px=None):
    """彫刻S → glb + テクスチャ(_a 色, _n 法線, _p R=発光 G=粗さ B=金属)"""
    t0 = time.time(); sc = bpy.context.scene
    if S.P:
        v, f = S.surface(); hi = to_obj('hi', v, f); mi, W, names, bn = S.attrib(v)
    else:
        hi = None; names = list(S.mats); bn = list(S.B)
    # 低密度：減面
    objs_hi = []; objs_lo = []
    ao_d = getattr(S, 'ao', .28); nM = sum(sum(max(1, len(ff) - 2) for ff in m[1]) for m in S.M)
    if hi:
        lo = hi.copy(); lo.data = hi.data.copy(); bpy.context.collection.objects.link(lo); sel(lo)
        md = lo.modifiers.new('d', 'DECIMATE'); md.ratio = min(1, max(400, tris - nM) / len(f)); bpy.ops.object.modifier_apply(modifier='d')
        lv = np.empty(len(lo.data.vertices) * 3, np.float32); lo.data.vertices.foreach_get('co', lv); lv = lv.reshape(-1, 3); _, LW, _, _ = S.attrib(lv)
        for i, b in enumerate(bn):
            vg = lo.vertex_groups.new(name=b); nz = np.where(LW[:, i] > .004)[0]
            for k in nz: vg.add([int(k)], float(LW[k, i]), 'REPLACE')
        cav, nr = cavity(hi); c, pr, tx = paint(v, nr, mi, names, S.mats, cav, seed, dirt, blood, ground)
        _attr(hi, c, pr, tx); objs_hi.append(hi); objs_lo.append(lo)
    for (mv, mf, mat, bone, smooth) in S.M:
        lo2 = to_obj('p', mv, mf, smooth); vg = lo2.vertex_groups.new(name=bone); vg.add(list(range(len(mv))), 1.0, 'REPLACE')
        if not smooth:
            sel(lo2); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
        h2 = lo2.copy(); h2.data = lo2.data.copy(); bpy.context.collection.objects.link(h2); sel(h2)
        for _ in range(3 if len(mf) < 60 else 2):
            sm = h2.modifiers.new('s', 'SUBSURF'); sm.subdivision_type = 'SIMPLE'; sm.levels = 1; sm.render_levels = 1; bpy.ops.object.modifier_apply(modifier='s')
        n = len(h2.data.vertices); hv = np.empty(n * 3, np.float32); h2.data.vertices.foreach_get('co', hv); hv = hv.reshape(-1, 3); cav, nr = cavity(h2)
        c, pr, tx = paint(hv, nr, np.full(n, names.index(mat)), names, S.mats, cav, seed + 3, dirt, blood, ground * .5); _attr(h2, c, pr, tx); objs_hi.append(h2); objs_lo.append(lo2)
    mat, H = hi_material(); H['ao'].inputs['Distance'].default_value = ao_d; H['bp'].inputs['Distance'].default_value *= getattr(S, 'bd', 1)
    for o in objs_hi: o.data.materials.clear(); o.data.materials.append(mat)
    if getattr(S, 'icon', None): S.icon(objs_hi, mat, H)
    sel(*objs_lo); lo = objs_lo[-1]
    if len(objs_lo) > 1: bpy.ops.object.join()
    lo.name = name; sel(lo); lo.data.materials.clear()
    unwrap(lo, tex); lo.visible_shadow = lo.visible_diffuse = lo.visible_glossy = lo.visible_camera = False
    lm = bpy.data.materials.new(name); lm.use_nodes = True; lo.data.materials.append(lm); tn = lm.node_tree.nodes.new('ShaderNodeTexImage'); lm.node_tree.nodes.active = tn
    sc.render.bake.use_selected_to_active = True; sc.render.bake.cage_extrusion = float(os.environ.get('CAGE','.016')); sc.render.bake.max_ray_distance = float(os.environ.get('RAY','.07')); sc.render.bake.margin = 6; sc.cycles.use_denoising = False
    sel(*objs_hi, lo); L = H['L']; os.makedirs(outdir, exist_ok=True)
    for sfx, src, typ, smp in (('a', 'col', 'EMIT', 3), ('p', 'orm', 'EMIT', 1), ('n', None, 'NORMAL', 2)):
        im = bpy.data.images.new(name + sfx, tex, tex, alpha=False); im.colorspace_settings.name = 'sRGB' if sfx == 'a' else 'Non-Color'; tn.image = im; sc.cycles.samples = smp
        if src: L(H[src], H['em'].inputs[0]); L(H['em'].outputs[0], H['out'].inputs[0])
        else: L(H['bs'].outputs[0], H['out'].inputs[0])
        bpy.ops.object.bake(type=typ, normal_space='TANGENT') if typ == 'NORMAL' else bpy.ops.object.bake(type=typ)
        im.filepath_raw = '%s/%s_%s.png' % (outdir, name, sfx); im.file_format = 'PNG'; (fix_n(im) if sfx == 'n' else None); im.save(); write_import(im.filepath_raw, sfx == 'n', sfx == 'a')
    for o in objs_hi: bpy.data.objects.remove(o)
    lm.node_tree.nodes.remove(tn)
    if armature:
        md = lo.modifiers.new('arm', 'ARMATURE'); md.object = armature; lo.parent = armature
        if anims: anims(armature)
        sel(lo, armature)
    else: 
        lo.vertex_groups.clear(); sel(lo)
    bpy.ops.export_scene.gltf(filepath='%s/%s.glb' % (outdir, name), export_format='GLB', use_selection=True, export_yup=True, export_materials='EXPORT', export_image_format='NONE', export_normals=True, export_tangents=False, export_animations=bool(anims), export_animation_mode='ACTIONS', export_force_sampling=True, export_optimize_animation_size=True, export_def_bones=False) if armature else bpy.ops.export_scene.gltf(filepath='%s/%s.glb' % (outdir, name), export_format='GLB', use_selection=True, export_yup=True, export_image_format='NONE', export_animations=False)
    print('MADE', name, 'tris', len(lo.data.loop_triangles) or sum(len(p.vertices) - 2 for p in lo.data.polygons), 'sec %.1f' % (time.time() - t0), flush=True)
    return lo
def fix_n(im):
    '''裏側に当たって反転した法線を平らに戻す（黒い抜けの防止）'''
    import cv2
    w = im.size[0]; a = np.empty(w * w * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(w, w, 4); n = a[..., :3] * 2 - 1; bad = (n[..., 2] < .25).astype(np.float32); bad = cv2.dilate(bad, np.ones((3, 3)))[..., None]
    n = n * (1 - bad) + np.array([0, 0, 1], np.float32) * bad; n[..., 2] = np.maximum(n[..., 2], .3); n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-6; a[..., :3] = n * .5 + .5; im.pixels.foreach_set(a.ravel()); im.update()
def unwrap(ob, tex):
    import xatlas
    md = ob.modifiers.new('t', 'TRIANGULATE'); sel(ob); bpy.ops.object.modifier_apply(modifier='t'); me = ob.data
    v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); f = np.empty(len(me.polygons) * 3, np.int32); me.polygons.foreach_get('vertices', f)
    at = xatlas.Atlas(); at.add_mesh(v.reshape(-1, 3), f.reshape(-1, 3).astype(np.uint32)); co = xatlas.ChartOptions(); co.max_cost = 4.0; co.normal_deviation_weight = 1.2; co.roundness_weight = .02; co.straightness_weight = 2.0; po = xatlas.PackOptions(); po.resolution = tex; po.padding = 3; po.bilinear = True; po.rotate_charts = True
    at.generate(co, po); _, idx, uv = at[0]; ul = me.uv_layers.new(name='UVMap'); ul.data.foreach_set('uv', uv[idx.reshape(-1)].astype(np.float32).ravel())
def _attr(ob, c, pr, tx):
    me = ob.data
    for n, a in (('col', np.c_[c, np.ones(len(c))]), ('prm', np.c_[pr, np.ones(len(c))]), ('tex', tx)):
        x = me.attributes.new(n, 'FLOAT_COLOR', 'POINT'); x.data.foreach_set('color', a.astype(np.float32).ravel())
def write_import(png, normal, srgb):
    """Godot側で最初からGPU圧縮・ミップ付きで取り込ませる"""
    res = 'res://' + os.path.abspath(png).split('/godot/', 1)[1] if '/godot/' in os.path.abspath(png) else None
    if not res or os.path.exists(png + '.import'): return
    open(png + '.import', 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="%s"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\ncompress/lossy_quality=0.7\ncompress/hdr_compression=1\ncompress/normal_map=%d\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nroughness/mode=0\nroughness/src_normal=""\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=0\n' % (res, 1 if normal else 2))

# ------------------------------------------------ 骨と動き
def make_arm(B, name='Armature'):
    ad = bpy.data.armatures.new(name); ao = bpy.data.objects.new(name, ad); bpy.context.collection.objects.link(ao); sel(ao); bpy.ops.object.mode_set(mode='EDIT'); eb = {}
    for n, (h, t, p) in B.items():
        b = ad.edit_bones.new(n); b.head = h; b.tail = t; b.roll = 0
        if p: b.parent = eb[p]
        eb[n] = b
    bpy.ops.object.mode_set(mode='OBJECT'); return ao
def act(arm, name, frames, keys, step=2):
    """keys: (骨, 'X'/'Y'/'Z'=世界軸の回転(rad) か 'loc', t→値)"""
    B = arm.pose.bones; keys = [k for k in keys if k[0] in B]
    a = bpy.data.actions.new(name); a.use_fake_user = True; arm.animation_data_create(); arm.animation_data.action = a
    for pb in B: pb.rotation_mode = 'QUATERNION'
    per = {}
    for b, ax, fn in keys: per.setdefault(b, []).append((ax, fn))
    AX = {'X': (1, 0, 0), 'Y': (0, 1, 0), 'Z': (0, 0, 1)}; last = {}
    fr = sorted(set(list(range(0, frames, step)) + [frames]))
    for f in fr:
        t = f / frames
        for b, items in per.items():
            pb = B[b]; R = pb.bone.matrix_local.to_3x3(); G = Matrix.Identity(3); loc = Vector((0, 0, 0)); hl = False
            for ax, fn in items:
                v = fn(t)
                if ax == 'loc': loc += Vector(v); hl = True
                else: G = Matrix.Rotation(v, 3, AX[ax]) @ G
            q = (R.inverted() @ G @ R).to_quaternion()
            if b in last and last[b].dot(q) < 0: q.negate()
            last[b] = q; pb.rotation_quaternion = q; pb.keyframe_insert('rotation_quaternion', frame=f + 1)
            if hl: pb.location = R.inverted() @ loc; pb.keyframe_insert('location', frame=f + 1)
    for pb in B: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    arm.animation_data.action = None; return a
