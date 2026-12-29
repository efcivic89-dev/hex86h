"""炎・爆発・煙の動く素材：3次元の流体を計算し（移流・浮力・渦・圧力）、光の透け方を計算して連続画像にする"""
import numpy as np, sys, time
from scipy.ndimage import map_coordinates, gaussian_filter
from scipy import fft
from PIL import Image
kind = sys.argv[1]; T0 = time.time(); rng = np.random.default_rng({'expl': 5, 'flame': 2, 'smoke': 9, 'burst': 12}[kind])
NX = 72 if kind != 'flame' else 48; NZ = 72 if kind != 'flame' else 96; SH = (NX, NX, NZ)
X = np.stack(np.meshgrid(*[np.arange(s, dtype=np.float32) for s in SH], indexing='ij')); c = np.array([NX / 2 - .5, NX / 2 - .5, 0], np.float32)[:, None, None, None]
kx = [2 * np.pi * fft.fftfreq(s) for s in SH[:2]] + [2 * np.pi * fft.rfftfreq(SH[2])]; K = np.meshgrid(*kx, indexing='ij'); K2 = sum(k * k for k in K); K2[0, 0, 0] = 1
u = np.zeros((3,) + SH, np.float32); den = np.zeros(SH, np.float32); tem = np.zeros(SH, np.float32)
def adv(f, P): return map_coordinates(f, P, order=1, mode='constant', prefilter=False)
def proj(u): 
    F = [fft.rfftn(a, workers=2) for a in u]; d = sum(k * f for k, f in zip(K, F)) / K2; return np.stack([fft.irfftn(f - k * d, s=SH, workers=2) for k, f in zip(K, F)]).astype(np.float32)
def curl(u): g = lambda a, i: np.gradient(a, axis=i); return np.stack([g(u[2], 1) - g(u[1], 2), g(u[0], 2) - g(u[2], 0), g(u[1], 0) - g(u[0], 1)])
def noise(s, seed): return gaussian_filter(np.random.default_rng(seed).standard_normal(SH), s, mode='wrap') * s ** 1.5 * 3
def step(dt, buoy, vort, cool, diss, damp=.995):
    global u, den, tem
    P = X - dt * u; u = np.stack([adv(a, P) for a in u]) * damp; den = adv(den, P) * diss; tem = adv(tem, P); tem = np.maximum(0, tem - cool * dt * (.25 + tem ** 2))
    w = curl(u); m = np.sqrt((w ** 2).sum(0)); n = np.stack(np.gradient(gaussian_filter(m, .7))); n /= np.sqrt((n ** 2).sum(0)) + 1e-4
    u += vort * dt * np.stack([n[1] * w[2] - n[2] * w[1], n[2] * w[0] - n[0] * w[2], n[0] * w[1] - n[1] * w[0]]); u[2] += dt * buoy * tem; u = proj(u)
def ramp(t):   # 黒体っぽい色
    t = t.clip(0, 1)[..., None]; k = [(0, (0, 0, 0)), (.18, (.30, .02, .0)), (.40, (.95, .17, .015)), (.65, (1.0, .50, .08)), (.85, (1.0, .82, .36)), (1, (1.0, .97, .80))]; o = np.zeros(t.shape[:-1] + (3,), np.float32)
    for (a, ca), (b, cb) in zip(k, k[1:]): m = ((t >= a) & (t <= b)); o = np.where(m, np.array(ca) + (np.array(cb) - np.array(ca)) * (t - a) / (b - a), o)
    return o
def render(px, py, ks, ke, smk=(.24, .20, .18)):
    # 光は左上手前から。煙の自己影 → 手前から重ねる
    L = np.exp(-ks * .55 * np.cumsum(den[::1], axis=2)[:, :, ::-1][:, :, ::-1] * 0 - ks * .5 * (np.cumsum(den[:, :, ::-1], axis=2)[:, :, ::-1] * .6 + np.cumsum(den, axis=0) * .4))
    col = np.zeros((NX, NZ, 3), np.float32); tr = np.ones((NX, NZ), np.float32)
    for j in range(NX):
        a = 1 - np.exp(-ks * den[:, j]); em = ramp(tem[:, j] * 1.05) * (tem[:, j][..., None] * ke); col += tr[..., None] * (a[..., None] * np.array(smk) * (.25 + 1.0 * L[:, j][..., None]) + em); tr *= (1 - a) * np.exp(-.10 * ke * tem[:, j])
    lum = col.max(-1); al = np.maximum(1 - tr, np.clip(lum, 0, 1)); rgb = np.clip(1 - np.exp(-1.35 * col), 0, 1); rgb = rgb / np.maximum(al, .02)[..., None]
    im = np.dstack([np.clip(rgb, 0, 1) ** (1 / 1.6), al]).transpose(1, 0, 2)[::-1]
    from cv2 import resize, INTER_CUBIC
    im = resize(im.astype(np.float32), (px, py), interpolation=INTER_CUBIC).clip(0, 1); yy, xx = np.mgrid[0:py, 0:px]; e = np.minimum(np.minimum(xx, px - 1 - xx) / 9, np.minimum(yy, py - 1 - yy) / 9).clip(0, 1); im[..., 3] *= e * e * (3 - 2 * e); return im
fr = []
if kind in ('expl', 'burst'):
    r = X - c; r[2] -= NZ * .40; d = np.sqrt((r ** 2).sum(0)); n = noise(3, 1); b = np.clip(1.25 - d / (9 + 4 * n), 0, 1); den = (b * 1.1).astype(np.float32); tem = np.clip(b * 1.7, 0, 1.25).astype(np.float32); u = (r / (d + 1) * np.exp(-(d / 15) ** 2) * (7.5 + 5 * noise(2.5, 2))).astype(np.float32)
    for f in range(64):
        for _ in range(2):
            if f < 7: u += .55 * r / (d + 2) * np.exp(-(d / 11) ** 2) * (1 + .8 * n); 
            step(.55 if f < 10 else .8, .11, .34, .024 if kind == 'expl' else .05, .975 if f > 12 else .996, .985)
            if f < 10: den = np.maximum(den, .8 * tem)
        fr.append(render(128, 128, .16 * (1 if f < 40 else max(0, (64 - f) / 24)), .55))
elif kind == 'smoke':
    r = X - c; r[2] -= NZ * .45; d = np.sqrt((r ** 2).sum(0)); n = noise(4, 1); b = np.clip(1.2 - d / (13 + 7 * n), 0, 1); den = (b * 1.0).astype(np.float32); tem = b.astype(np.float32) * .35; u = (r / (d + 1) * np.exp(-(d / 17) ** 2) * (3.2 + 3 * noise(3, 2))).astype(np.float32)
    for f in range(64):
        for _ in range(2): step(.8, .045, .30, .004, .985, .988)
        k = max(0, (64 - f) / 40); fr.append(render(128, 128, .15 * min(1, k), 0.0, (.95, .95, .95)))
else:
    r = X - c; q = np.sqrt(r[0] ** 2 + r[1] ** 2); src = np.clip(1.3 - q / 10, 0, 1) * np.clip(1.4 - np.abs(X[2] - 7) / 4, 0, 1)
    for f in range(40 + 40):
        for _ in range(2):
            nz = 1 + .7 * np.sin(f * .55 + X[0] * .35 + _) * np.cos(f * .41 + X[1] * .3); tem = np.maximum(tem, src * nz * 1.15).astype(np.float32); den = np.maximum(den, src * .25).astype(np.float32); step(.8, .30, .40, .030, .93, .985); u[:, :, :, -8:] *= .8
        if f >= 40: fr.append(render(128, 256, .03, .62))
    for k in range(8): t = k / 8; fr[k] = fr[32 + k] * (1 - t) + fr[k] * t
    fr = fr[:32]
H, W = fr[0].shape[:2]; A = np.zeros((H * (len(fr) // 8), W * 8, 4), np.float32)
for i, a in enumerate(fr): A[i // 8 * H:(i // 8 + 1) * H, i % 8 * W:(i % 8 + 1) * W] = a
Image.fromarray((A * 255).astype(np.uint8)).save('/home/claude/gear/fx_%s.png' % kind); print('DONE', kind, '%.0fs' % (time.time() - T0))
