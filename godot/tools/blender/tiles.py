"""つなぎ目の出ない地面・壁の素材（色・法線・発光/粗さ）。4x4マスで1枚"""
import numpy as np, cv2, os
from scipy.spatial import cKDTree
N = 1024; O = '/home/claude/hex86h/godot/assets/m4/'; R = np.random.default_rng(11); yy, xx = np.mgrid[0:N, 0:N] / N; os.makedirs(O, exist_ok=True)
def noise(beta=2.0, lo=2, hi=400, seed=None, an=1.0):   # 周期的なフラクタルノイズ 0..1
    r = np.random.default_rng(seed) if seed is not None else R; f = np.fft.fftfreq(N) * N; k = np.hypot(f[None] * an, f[:, None]); k[0, 0] = 1e9; a = np.where((k >= lo) & (k <= hi), k ** (-beta / 2 - .5), 0); z = np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) * a).real; z = (z - z.mean()) / z.std(); return np.clip(z * .2 + .5, 0, 1)
def voro(n, jit=.8, grid=None, wx=0, wy=0):
    if grid: gx, gy = grid; P = np.array([((i + .5 + (j % 2) * .5 + (R.random() - .5) * jit) / gx % 1, (j + .5 + (R.random() - .5) * jit) / gy % 1) for j in range(gy) for i in range(gx)])
    else: P = R.random((n, 2))
    t = cKDTree(P, boxsize=1); q = np.stack([(xx + wx) % 1, (yy + wy) % 1], -1).reshape(-1, 2); d, i = t.query(q, 3); d = d.reshape(N, N, 3); return d, i[:, 0].reshape(N, N)
sst = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); mix = lambda a, b, t: np.asarray(a)[None, None] * (1 - t[..., None]) + np.asarray(b)[None, None] * t[..., None] if np.ndim(a) == 1 else a * (1 - t[..., None]) + np.asarray(b) * t[..., None]
def save(name, col, h, rough, em=None, bump=9.0, ao=1.0):
    h = h.astype(np.float32); bl = cv2.GaussianBlur(np.tile(h, (3, 3)), (0, 0), 14)[N:2 * N, N:2 * N]; occ = np.clip(1 - np.clip(bl - h, 0, 1) * 5 * ao, .25, 1)[..., None]; col = np.clip(col * occ, 0, 1); dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * bump * 8; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * bump * 8; n = np.stack([-dx, dy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); em = np.zeros((N, N)) if em is None else em
    sr = np.where(col <= .0031308, col * 12.92, 1.055 * np.maximum(col, 1e-6) ** (1 / 2.4) - .055); w = lambda s, a, q: cv2.imwrite(O + 't_%s_%s.webp' % (name, s), (np.clip(a, 0, 1) * 255).astype(np.uint8)[..., ::-1], [cv2.IMWRITE_WEBP_QUALITY, q]); w('a', sr, 88); w('n', n * .5 + .5, 92); w('p', cv2.resize(np.stack([em, np.clip(rough, 0, 1), np.zeros((N, N))], -1).astype(np.float32), (512, 512), interpolation=cv2.INTER_AREA), 88)
n1, n2, n3, nf = noise(2.2, 2, 60), noise(1.8, 4, 200), noise(1.2, 20, 500), noise(.6, 60, 512)
def scatter(n, smin, smax, asp=.5):   # 小石・落ち葉の高さとID
    H = np.zeros((N, N), np.float32); I = np.zeros((N, N), np.float32)
    for k in range(n):
        x, y, s, a = R.random() * N, R.random() * N, R.uniform(smin, smax), R.random() * 180; m = np.zeros((N, N), np.float32); r = int(s) + 2
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if -r < x + ox < N + r and -r < y + oy < N + r: cv2.ellipse(m, (int(x + ox), int(y + oy)), (max(1, int(s)), max(1, int(s * R.uniform(asp, 1)))), a, 0, 360, 1.0, -1)
        H = np.maximum(H, m * R.uniform(.6, 1)); I = np.where(m > 0, R.random(), I)
    return cv2.GaussianBlur(H, (0, 0), 1.6), I
peb, pid = scatter(300, 4, 14); lea, lid = scatter(330, 6, 11, .35)
# 土（枯れ葉・小石）
h = n1 * .35 + n2 * .3 + nf * .05; c = mix([.030, .025, .018], [.075, .060, .043], sst(.3, .75, n2 * .6 + n1 * .4)); m = sst(.52, .7, n1); c = mix(c, [.030, .042, .014], m * .8 * sst(.3, .6, n3)); c = c * (.75 + .5 * nf[..., None]); k = peb > .3; c = np.where(k[..., None], np.array([.085, .080, .072]) * (.5 + .6 * pid[..., None]), c); h2 = h + peb * .13; kl = (lea > .3) & (n1 > .42); c = np.where(kl[..., None], np.array([.070, .044, .022]) * (.35 + .7 * lid[..., None]), c); h2 = h2 + np.where(kl, lea * .05, 0); save('dirt', c, h2, .95 - .1 * nf)
# 沼（泥と水たまり）
wet = sst(.50, .40, n1); h = n1 * .5 + n2 * .22 * (1 - wet) + nf * .04 * (1 - wet) + peb * .08 * (1 - wet); c = mix([.034, .032, .018], [.075, .070, .036], sst(.35, .7, n2)); c = mix(c, [.038, .062, .016], sst(.5, .62, n3) * .8); c = mix(c, [.010, .018, .012], wet); save('swamp', c * (.8 + .4 * nf[..., None]), h, .92 - .84 * wet)
# 石畳（不揃いの板石・ひび・目地の土）
def flags(name, gx, gy, jit, c1, c2, joint, crack=1.0, em=None, emc=None, rnd=.10, moss=None, wetv=.55):
    wx, wy = (n1 - .5) * .035, (n2 - .5) * .03; d, i = voro(0, jit, (gx, gy), wx, wy); e = (d[..., 1] - d[..., 0]) * gx; g = np.random.default_rng(5).random(gx * gy)[i]; g2 = np.random.default_rng(6).random(gx * gy)[i]; j = sst(.03, .16, e); d3, _ = voro(260, wx=(n2 - .5) * .08, wy=(n1 - .5) * .08); ck = sst(.012, .0, d3[..., 1] - d3[..., 0]) * (g2 > .55) * crack * sst(.42, .6, n2); h = j * (.42 + .22 * g) + n2 * .10 + n3 * .06 - ck * .16 + sst(0, rnd * 3, e) * .08
    c = mix(c1, c2, np.clip(g * .7 + (n2 - .5) * 1.2 + .15, 0, 1)); c = c * (.72 + .55 * n3[..., None]) * (.85 + .3 * nf[..., None]); c = mix(c, joint, 1 - j); c = c * (1 - .75 * ck[..., None]); 
    if moss: c = mix(c, moss, np.clip(sst(.55, .72, n1) * (1.2 - j * .5), 0, .9))
    E = None
    if em is not None: E = np.clip(np.maximum((1 - j) * em, ck * em) * sst(.38, .62, n1) * 1.6, 0, 1); c = mix(c, emc, E)
    bd = sst(.63, .72, noise(2.4, 3, 50, 77)); c = mix(c, [.045, .004, .003], bd * .55); save(name, c, h, .9 - wetv * sst(.45, .62, n1) * j - .3 * bd, E, 7)
flags('slab', 5, 6, .55, [.050, .048, .046], [.135, .128, .118], [.018, .015, .012]); flags('cobble', 13, 15, .75, [.050, .047, .043], [.125, .115, .100], [.022, .019, .013], 0, rnd=.3, moss=[.030, .044, .014], wetv=.45)
flags('ashslab', 5, 6, .6, [.026, .022, .021], [.070, .060, .056], [.02, .012, .01], 1, 1.0, [1., .20, .02], wetv=.2); flags('starslab', 5, 6, .6, [.036, .030, .060], [.090, .078, .135], [.02, .012, .05], 1, .8, [.45, .22, 1.], wetv=.7)
# 砂丘（風紋・小石・骨のかけら）
ph = (yy * 26 + (n1 - .5) * 7 + (n2 - .5) * 1.2) * 2 * np.pi; rp = .5 + .5 * np.sin(np.round(1) * ph); rp = np.where(rp > .5, rp, rp * .9); h = rp * .15 * sst(.3, .6, n1) + n1 * .4 + nf * .025; c = mix([.20, .135, .072], [.36, .255, .145], np.clip(rp * .45 + n1 * .8 - .15, 0, 1)); c = c * (.86 + .28 * nf[..., None]); k = (peb > .3) & (n2 > .5); c = np.where(k[..., None], np.array([.20, .16, .11]) * (.45 + .7 * pid[..., None]), c); save('sand', c, h + np.where(k, peb * .1, 0), .97 * np.ones((N, N)))
# 雪・氷
ice = sst(.56, .66, noise(2.6, 2, 40, 31)); d3, _ = voro(120, wx=(n2 - .5) * .07, wy=(n1 - .5) * .07); ck = sst(.016, .0, d3[..., 1] - d3[..., 0]) * ice; h = n1 * .5 * (1 - ice) + n2 * .16 * (1 - ice) + nf * .03 - ck * .06 + .22 * ice * 0; c = mix([.34, .39, .48], [.62, .67, .75], sst(.3, .7, n1 * .6 + n2 * .4)); c = mix(c, [.13, .22, .32], ice * .9); c = c * (1 - .1 + .2 * nf[..., None]); c = mix(c, [.50, .62, .72], ck); save('snow', c, h, .9 - .75 * ice)
# 灰と溶岩の割れ目
wx, wy = (n1 - .5) * .10, (n2 - .5) * .10; d, i = voro(46, wx=wx, wy=wy); e = d[..., 1] - d[..., 0]; g = np.random.default_rng(8).random(46)[i]; ck = sst(.020, .0, e) * sst(.40, .56, noise(2.4, 2, 30, 44)); h = sst(0, .05, e) * .25 + n2 * .28 + n3 * .10 + g * .08 - ck * .1; c = mix([.022, .018, .017], [.075, .062, .056], np.clip(n2 * 1.3 - .2, 0, 1)) * (.75 + .5 * nf[..., None]); hot = sst(.07, .0, e) * sst(.42, .58, noise(2.4, 2, 30, 44)) * .28; c = mix(c, [.35, .05, .01], np.clip(hot, 0, 1)); c = mix(c, [1., .27, .03], ck); save('ash', c, h, .95 - .2 * ck, np.clip(ck + hot * .25, 0, 1))
# 星屑の岩
d, i = voro(60, wx=wx, wy=wy); e = d[..., 1] - d[..., 0]; g = np.random.default_rng(9).random(60)[i]; ck = sst(.010, .0, e) * sst(.48, .6, n1); h = sst(0, .05, e) * .2 + g * .22 + n2 * .22 + n3 * .06; sp = sst(.80, .90, nf) * (n1 > .5); c = mix([.030, .025, .055], [.095, .080, .155], np.clip(g * .6 + n2 * .8 - .25, 0, 1)) * (.75 + .5 * nf[..., None]); E = np.clip(ck * .9 + sp * .7, 0, 1); c = mix(c, [.50, .28, 1.], E); save('star', c, h, .75 - .35 * g, E)
# レンガ壁（縦向き）・岩壁
def bricks():
    nx, ny = 8, 15; u = xx * nx + .06 * (n1 - .5); v = yy * ny + .10 * (n2 - .5); r = np.floor(v); u = u + .5 * (r % 2); i = np.floor(u) % nx; g = np.random.default_rng(3).random((ny + 2, nx)); G = g[(r % ny).astype(int), i.astype(int)]; G2 = np.random.default_rng(4).random((ny + 2, nx))[(r % ny).astype(int), i.astype(int)]; fx = np.minimum(u % 1, 1 - u % 1) / nx; fy = np.minimum(v % 1, 1 - v % 1) / ny; e = np.minimum(fx, fy) * N; e = e + (n3 - .5) * 9; j = sst(1.5, 9, e); miss = G2 > .955; j = j * (~miss); h = j * (.40 + .30 * G) + n2 * .12 + n3 * .10; c = mix([.040, .037, .035], [.125, .112, .100], np.clip(G * .8 + (n2 - .5) * .9 + .08, 0, 1)) * (.7 + .6 * n3[..., None]); c = mix(c, [.016, .014, .012], 1 - j)
    st = noise(2.0, 2, 90, 61, 6.0); c = mix(c, [.012, .012, .010], sst(.55, .75, st) * .6); c = mix(c, [.032, .046, .016], sst(.58, .74, n1) * .7); save('brick', c, h, .92 - .35 * sst(.55, .75, st), None, 9)
bricks(); d, i = voro(70, wx=wx, wy=wy); e = d[..., 1] - d[..., 0]; g = np.random.default_rng(9).random(70)[i]; h = sst(0, .06, e) * .35 + g * .3 + n2 * .3 + n3 * .12; save('rock', mix([.035, .030, .026], [.120, .104, .088], np.clip(g * .5 + n2 * .9 - .2, 0, 1)) * (.7 + .6 * n3[..., None]), h, .95 * np.ones((N, N)), None, 9)
ims = []
for t in ('dirt', 'swamp', 'slab', 'cobble', 'sand', 'snow', 'ash', 'star', 'ashslab', 'starslab', 'brick', 'rock'): ims.append(cv2.resize(cv2.imread(O + 't_%s_a.webp' % t), (330, 330), interpolation=cv2.INTER_AREA))
cv2.imwrite('/home/claude/chk/tiles.png', np.vstack([np.hstack(ims[i:i + 4]) for i in (0, 4, 8)]))
