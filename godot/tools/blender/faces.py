"""顔の大写し：高さの地図から光を計算して描く（しわ・毛穴・血管・ぬれた目・髪の毛1本ずつ）"""
import numpy as np, cv2, sys
N = 1100; Y, X = np.mgrid[0:N, 0:N].astype(np.float32); x = (X / N - .5) * 2.0; y = (Y / N - .5) * 2.0
def g(cx, cy, sx, sy, a=0, p=2):
    u, v = x - cx, y - cy; c, s = np.cos(a), np.sin(a); u, v = u * c + v * s, -u * s + v * c; return np.exp(-(np.abs(u / sx) ** p + np.abs(v / sy) ** p))
def ss(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def noise(f, seed, oc=5, sx=1, sy=1):
    r = np.random.default_rng(seed); o = np.zeros((N, N), np.float32); am = 1; t = 0
    for i in range(oc):
        k = f * 2 ** i; w, h = max(2, int(k * sx) + 2), max(2, int(k * sy) + 2)
        if w > N: break
        o += am * cv2.resize(r.random((h, w)).astype(np.float32), (N, N), interpolation=cv2.INTER_CUBIC); t += am; am *= .5
    return o / t
bl = lambda a, s: cv2.GaussianBlur(a, (0, 0), s)
def line(h, pts, w, d, soft=1.0):   # しわ：曲線にそって溝を彫る
    m = np.zeros((N, N), np.float32); P = np.array([[(px / 2 + .5) * N, (py / 2 + .5) * N] for px, py in pts], np.float32); t = np.linspace(0, 1, 40); k = len(P) - 1; C = np.stack([np.interp(t * k, range(k + 1), P[:, i]) for i in (0, 1)], 1); C = np.stack([np.convolve(np.pad(C[:, i], 4, 'edge'), np.ones(9) / 9, 'valid') for i in (0, 1)], 1); n = len(C)
    for i in range(n - 1): f = np.sin(np.pi * (i + .5) / n) ** .6; cv2.line(m, tuple(int(v * 16) for v in C[i]), tuple(int(v * 16) for v in C[i + 1]), float(f), max(1, int(w * N)), cv2.LINE_AA, 4)
    m = bl(m, w * N * soft); h -= d * m; h += d * .45 * bl(m, w * N * 2.2); return h
def base(jaw=0.0, gaunt=1.0, wide=1.0):
    yy = y - .02; w = np.where(yy < 0, .56, .56 - .15 * ss(0, .60 + jaw, yy)) * wide; hh = np.where(yy < 0, .80, .84 + jaw); e = np.sqrt((x / w) ** 2 + (yy / hh) ** 2); m = e; h = np.sqrt(np.clip(1 - np.clip(e, 0, 1) ** 2.3, 0, 1)) * .62
    for s in (1, -1):
        h += .075 * g(s * .20, -.225, .17, .045, s * .12) ; h -= .150 * gaunt * g(s * .215, -.095, .135, .095, 0, 2.4); h += .085 * g(s * .345, .075, .13, .070, -s * .38); h -= .115 * gaunt * g(s * .285, .33, .095, .20, s * .22); h -= .05 * g(s * .50, -.20, .07, .16); h += .035 * g(s * .13, -.62, .16, .16)
    h += .10 * g(0, -.03, .042, .16) + .125 * g(0, .135, .060, .060) + .050 * g(.062, .150, .034, .034) + .050 * g(-.062, .150, .034, .034); h -= .05 * g(0, -.19, .05, .035)
    for s in (1, -1): h -= .085 * g(s * .034, .178, .021, .013, s * .3)
    h -= .025 * g(0, .245, .020, .045); h += .055 * g(0, .60 + jaw * .8, .12, .075); return h, m
def eyeb(img, c, cx, cy, R, look, pup, iris, col, seed, op):   # 眼球。op=(上,下)のまぶたの開き
    u, v = (x - cx) / R, (y - cy) / R; r2 = u * u + v * v; z = np.sqrt(np.clip(1 - r2 * .62, 0, 1)); lx, ly = look; d = np.hypot(u - lx, v - ly); th = np.arctan2(v - ly, u - lx); n1 = noise(9, seed, 6); n2 = noise(40, seed + 1, 4)
    # 血管
    ve = np.zeros((N, N), np.float32); r = np.random.default_rng(seed + 5)
    for i in range(90):
        a = r.random() * 6.283; q = np.array([cx + np.cos(a) * R * 1.25, cy + np.sin(a) * R * .95]); a += np.pi + r.normal() * .5; L = r.integers(8, 26); th0 = r.random() < .25
        for k in range(L): q2 = q + np.array([np.cos(a), np.sin(a)]) * R * .045; a += r.normal() * .38; cv2.line(ve, tuple(int((t / 2 + .5) * N * 16) for t in q), tuple(int((t / 2 + .5) * N * 16) for t in q2), float((1 - k / L) * (.9 if th0 else .5)), 2 if th0 and k < L * .5 else 1, cv2.LINE_AA, 4); q = q2
    w = np.dstack([.80 + .1 * n1, .74 + .1 * n1, .66 + .1 * n1]); red = np.array([.50, .03, .03]); k = np.clip(bl(ve, .7) * 1.1 * ss(iris * .9, iris * 1.6, d), 0, 1)[..., None]; w = w * (1 - k) + red * k; k = (ss(.55, 1.2, np.sqrt(r2)) * .60)[..., None]; w = w * (1 - k) + np.array([.48, .13, .10]) * k
    f = noise(3, seed + 9, 3); fb = .5 + .5 * np.sin(th * 47 + n2 * 9) * (.4 + .6 * n1); t = np.clip((d - pup) / (iris - pup), 0, 1); ic = np.array(col)[None, None] * (.45 + .9 * fb)[..., None] * (1.25 - .75 * ss(.55, 1, t))[..., None]
    k = (1 - ss(iris * .94, iris * 1.05, d))[..., None]; w = w * (1 - k) + ic * k; k = (1 - ss(pup * .9, pup * 1.12, d))[..., None]; w = w * (1 - k)
    yu = cy - R * op[0] * np.sqrt(np.clip(1 - ((x - cx) / (R * 1.18)) ** 2, 0, 1)); yl = cy + R * op[1] * np.sqrt(np.clip(1 - ((x - cx) / (R * 1.18)) ** 2, 0, 1)); m = ss(-.004, .004, y - yu) * ss(-.004, .004, yl - y) * (np.abs(x - cx) < R * 1.17)
    ins = np.minimum(y - yu, yl - y); near = np.abs(x - cx) < R * 1.35; lid = np.exp(-((ins + R * .10) / (R * .085)) ** 2) * near; img = img * (1 - .72 * np.exp(-((ins + R * .02) / (R * .06)) ** 2) * near)[..., None]; img = img * (1 - .50 * lid[..., None]) + np.array([.26, .075, .07]) * (.45 + .7 * n2)[..., None] * .50 * lid[..., None]; img = img * (1 - .65 * np.exp(-((y - yu + R * .34) / (R * .05)) ** 2) * (np.abs(x - cx) < R * 1.1))[..., None]; img = img * (1 - .40 * np.exp(-((yl - y + R * .30) / (R * .07)) ** 2) * (np.abs(x - cx) < R))[..., None]
    sh = (.18 + .82 * ss(0, R * .60, y - yu)) * (.45 + .55 * ss(0, R * .22, yl - y)) * (.35 + .70 * z); w = w * sh[..., None]
    sp = ss(.085, .045, np.hypot(u - lx * .8 + .16, (v - ly * .8 + .20) * 1.2)) + .5 * ss(.05, .02, np.hypot(u - lx * .8 - .20, v - ly * .8 - .22)) + .35 * ss(.05, .0, np.abs(yl - y) / R - .03) * (n2 > .52); w = w + sp[..., None] * ss(0, .02, y - yu)[..., None] * .95; m = bl(m.astype(np.float32), .8)[..., None]; return img * (1 - m) + w * m, m[..., 0]
def shade(h, alb, rough=.35, lights=None, seed=0):
    H = (h * N * .5).astype(np.float32); H1 = bl(H, .8); gx, gy = cv2.Sobel(H1, cv2.CV_32F, 1, 0, scale=.125), cv2.Sobel(H1, cv2.CV_32F, 0, 1, scale=.125); nz = 1 / np.sqrt(gx * gx + gy * gy + 1); n = np.dstack([-gx * nz, -gy * nz, nz]); Hb = bl(H, 5); bx, by = cv2.Sobel(Hb, cv2.CV_32F, 1, 0, scale=.125), cv2.Sobel(Hb, cv2.CV_32F, 0, 1, scale=.125); bz = 1 / np.sqrt(bx * bx + by * by + 1); nb = np.dstack([-bx * bz, -by * bz, bz])
    ao = np.ones((N, N), np.float32)
    for s, k in ((7, .020), (20, .012), (50, .0065), (110, .0030)): ao *= np.clip(1 - np.clip(bl(H, s) - H, 0, None) * k * 1.6, .10, 1)
    o = alb * np.array([.10, .11, .14]) * ao[..., None]
    for L, c, i in lights:
        L = np.array(L, np.float32); L /= np.linalg.norm(L); d = np.clip((n @ L), 0, 1); db = np.clip((nb @ L) * .75 + .25, 0, 1); dd = np.dstack([db * .6 + d * .4, db * .25 + d * .75, db * .12 + d * .88]); hv = L + np.array([0, 0, 1]); hv /= np.linalg.norm(hv); sp = np.clip(n @ hv, 0, 1); s1 = sp ** 60 * .34 + sp ** 14 * .10; o += (alb * dd + (s1 * (.35 + noise(60, seed + 3, 3)))[..., None] * (1 - rough)) * np.array(c) * i * (ao ** 1.3)[..., None]
    return o
def skin(seed, tone, dead=1.0):
    a, b, c = noise(3, seed, 5), noise(14, seed + 1, 5), noise(120, seed + 2, 3); s = np.array(tone)[None, None] * (.72 + .40 * a + .22 * b)[..., None]; s = s * (.93 + .14 * c)[..., None]
    v = noise(5, seed + 7, 4) + .06 * b; ve = np.exp(-((v - .5) / .012) ** 2) * ss(.45, .6, a); s = s * (1 - .35 * dead * ve[..., None] * np.array([1.0, .75, .35])); bz = ss(.52, .70, noise(4, seed + 11, 4)); s = s * (1 - .45 * dead * bz[..., None] * np.array([.55, .9, .75])); return s
def pores(h, seed, k=1.0): return h + k * (.0050 * (noise(90, seed, 3) - .5) + .0100 * (noise(26, seed + 1, 4) - .5) + .014 * (noise(9, seed + 2, 3) - .5))
def teeth(img, h, cx, cy, wid, n, L, up, seed, bend=.0, sharp=.0):
    r = np.random.default_rng(seed); W = wid / n
    for i in range(n):
        tx = cx + (i - (n - 1) / 2) * W * 1.02; k = abs((i - (n - 1) / 2) / (n / 2)); ty = cy - bend * k * k * (1 if up else -1) + r.normal() * .004; l = L * (1 - .35 * k) * (.8 + .4 * r.random()); s = 1 if up else -1; u = (x - tx) / (W * .52); v = (y - ty) * s / l; an = r.normal() * .10; u = u + v * an; wd = 1 - sharp * np.clip(v, 0, 1) * .9 - .15 * v; m = ss(1.0, .82, np.abs(u) / np.clip(wd, .05, 2)) * ss(-.12, .0, v) * ss(1.02, .92, v + .10 * u * u); c = np.array([.66, .56, .36]) * (.55 + .5 * r.random()) * (1 - .55 * ss(.35, -.05, v))[..., None] * (1 - .5 * u * u * (np.abs(u) < 1.2))[..., None] * (.8 + .4 * noise(50, seed + i, 2))[..., None]; c = c * (1 - .5 * k) + (.5 * np.exp(-((u + .3) / .16) ** 2 - ((v - .45) / .28) ** 2))[..., None] * (1 - k); m = m[..., None]; img = img * (1 - m) + c * m
    return img
def hair(img, al, strands, seed, col=(.020, .020, .026), hi=(.16, .18, .24)):
    r = np.random.default_rng(seed); Ls = 3; cv = np.zeros((N, N, 3), np.float32); a = np.zeros((N, N), np.float32)
    for k, (P, w, b) in enumerate(strands):
        P = np.array(P, float); t = np.linspace(0, 1, 46); m = len(P) - 1; C = np.stack([np.interp(t * m, range(m + 1), P[:, i]) for i in (0, 1)], 1); C = np.stack([np.convolve(np.pad(C[:, i], 5, 'edge'), np.ones(11) / 11, 'valid') for i in (0, 1)], 1); C += np.stack([np.sin(t * 9 + r.random() * 6) * .006 * r.random(), 0 * t], 1); Q = ((C / 2 + .5) * N * 16).astype(int)
        for i in range(45):
            g_ = np.exp(-((t[i] - .20 - .1 * b) / .10) ** 2) * .9 + .22 * np.exp(-((t[i] - .62) / .14) ** 2); c = [float(col[j] * (.5 + b) + hi[j] * g_ * b) for j in range(3)]; th = max(1, int(round(w * (1 - .6 * t[i])))); cv2.line(cv, tuple(map(int, Q[i])), tuple(map(int, Q[i + 1])), c, th, cv2.LINE_AA, 4); cv2.line(a, tuple(map(int, Q[i])), tuple(map(int, Q[i + 1])), 1.0, th, cv2.LINE_AA, 4)
    a = np.clip(a, 0, 1); sh = np.clip(1 - .75 * bl(np.roll(np.roll(a, 7, 0), 5, 1), 6), .2, 1); img = img * sh[..., None]; k = a[..., None]; return img * (1 - k) + cv * k, np.maximum(al, a)
def fray(seed, sp):
    r = np.random.default_rng(seed + 100); o = []
    for i in range(110): s = r.choice([-1, 1]); a = sp + .10 * r.random(); o.append(([(s * .10 * r.random(), -.84), (s * a * .72, -.76 - .06 * r.random()), (s * (a + .10 * r.random()), -.30), (s * (a + .16 * r.normal()), .25 + .3 * r.random()), (s * (a + .20 * r.normal()), .60 + .5 * r.random())], 1, r.random()))
    return o
def wet(img, h, seeds, col=(.16, .004, .006)):   # たれる血
    for (sx, sy, L, w) in seeds:
        xx = x - sx - .012 * np.sin(y * 17 + sx * 40); t = (y - sy) / L; wd = w * (1 - .35 * np.clip(t, 0, 1)) + w * .6 * np.exp(-((t - .97) / .05) ** 2); m = ss(1.1, .7, np.abs(xx) / wd) * ss(-.02, .02, t) * ss(1.03, .97, t); c = np.array(col) * (1 + 0 * t[..., None]) + (np.exp(-((xx / wd + .35) / .18) ** 2) * .28)[..., None] * np.array([1, .75, .7]); k = m[..., None] * .95; img = img * (1 - k) + c * k
    return img
EXPO = {'onryo': .80, 'girl': .78, 'mimic': .72}
def save(nm, img, al):
    img = np.clip(img, 0, None); img = img * EXPO.get(nm, .8) * (.30 + .80 * ss(1.15, .25, np.sqrt((x * .95) ** 2 + (y - .10) ** 2)))[..., None]; img = (img * (2.51 * img + .03)) / (img * (2.43 * img + .59) + .14); img = np.clip(img, 0, 1) ** (1 / 1.75); al = al * ss(1.0, .80, y) * ss(1.0, .93, np.abs(x)) * ss(1.0, .95, -y); o = (np.dstack([img[..., ::-1], al]) * 255).clip(0, 255).astype(np.uint8); o = cv2.resize(o, (720, 720), interpolation=cv2.INTER_AREA); cv2.imwrite(f'/home/claude/gear/scare_{nm}.png', o); from PIL import Image; Image.open(f'/home/claude/gear/scare_{nm}.png').save(f'/home/claude/hex86h/godot/assets/hud/scare_{nm}.webp', quality=88, alpha_quality=90); print('FACE', nm)
def neck(h, m):
    nk = np.sqrt(np.clip(1 - (x / .27) ** 2, 0, 1)) * .22 * ss(.45, .6, y); return np.maximum(h, nk - .12 * ss(.9, 1.1, m) * 0 - .02), np.maximum(ss(1.0, .985, m), ss(.27, .262, np.abs(x)) * (y > .5))
def mouth(h, cy, w, hh, ang=0):   # ぽっかり開いた口。内側=1
    e = np.sqrt((x / (w * (1 - .15 * ss(cy, cy + hh, y)))) ** 2 + ((y - cy) / hh) ** 2); h = h + .055 * np.exp(-((e - 1.10) / .13) ** 2) - .02 * np.exp(-((e - 1.42) / .16) ** 2); return h, e
R0 = np.random.default_rng
def onryo():
    h, m = base(jaw=.12, gaunt=1.35); h, e = mouth(h, .475, .150, .270); h, al = neck(h, m); sd = 31
    for s in (1, -1):
        for i in range(7): h = line(h, [(s * .06, -.30 - .055 * i), (s * .20, -.335 - .06 * i), (s * .36, -.29 - .05 * i)], .0045, .020 - .001 * i)
        for i in range(6): h = line(h, [(s * (.34 + .012 * i), -.03 + .02 * i), (s * (.24 + .01 * i), .035 + .034 * i), (s * (.13 + .008 * i), .00 + .036 * i)], .0040, .020)
        for i in range(4): h = line(h, [(s * (.10 + .035 * i), .14 + .02 * i), (s * (.215 + .04 * i), .36), (s * (.20 + .035 * i), .66)], .0060, .030 - .004 * i)
        for i in range(5): h = line(h, [(s * (.34 + .02 * i), .12 + .05 * i), (s * (.30 + .02 * i), .34 + .05 * i), (s * (.24 + .02 * i), .56 + .04 * i)], .004, .016)
    for i in range(16): a = i / 16 * 6.283; h = line(h, [(np.cos(a) * .165, .475 + np.sin(a) * .29), (np.cos(a) * .205, .475 + np.sin(a) * .345)], .0045, .018)
    h = pores(h, sd, 1.2); alb = skin(sd, (.62, .66, .64)); soc = sum(g(s * .215, -.09, .155, .115, 0, 2.6) for s in (1, -1)); alb *= (1 - .82 * np.clip(soc, 0, 1)[..., None] * np.array([.80, .95, .88])); lip = np.exp(-((e - 1.06) / .09) ** 2); alb = alb * (1 - .75 * lip[..., None]) + np.array([.15, .05, .07]) * (.75 * lip[..., None]); L = [((-.55, -.75, .75), (.80, .95, 1.10), 1.30), ((.9, .55, .25), (.55, .25, .22), .55), ((0, 1.0, .35), (.25, .35, .50), .35)]; o = shade(h, alb, .30, L, sd)
    ins = ss(1.02, .95, e); dp = ss(1.0, .35, e); o = o * (1 - ins[..., None]) + (np.array([.13, .012, .014]) * (.25 + .9 * noise(12, 5, 4))[..., None] * (1 - dp * .97)[..., None]) * ins[..., None]; tg = np.exp(-((x / .085) ** 2 + ((y - .67) / .075) ** 2) ** 2) * ins; o = o * (1 - tg[..., None]) + np.array([.16, .03, .035]) * (.5 + .8 * noise(40, 6, 3))[..., None] * tg[..., None]; o = teeth(o, h, 0, .222, .235, 9, .085, True, 3, .035, .25); o = teeth(o, h, 0, .728, .200, 8, .070, False, 4, .03, .2)
    for s, sd2 in ((1, 11), (-1, 12)): o, _ = eyeb(o, None, s * .212, -.085, .105, (-s * .04, .05), .085, .36, (.50, .58, .60), sd2, (.72, .66))
    o = wet(o, h, [(-.10, .70, .22, .010), (.06, .735, .18, .008), (.215, .00, .30, .0065), (-.20, .00, .42, .0075), (-.235, .00, .20, .005)], (.030, .004, .006)); st = []; r = R0(8)
    for i in range(1500):
        s = 1 if r.random() < .5 else -1; a = r.random(); x0 = s * a * .10; top = -.80 + .10 * a * a; sp = .44 + .28 * r.random() + .10 * a; en = 1.05 + .1 * r.random(); st.append(([(x0, top - .04 * r.random()), (s * sp * .62, -.70 + .05 * r.random()), (s * sp * .98, -.30), (s * (sp + .02), .20), (s * (sp - .06 * r.random()), en)], 1 + 2 * r.random(), r.random()))
    for c in range(15):
        s = r.choice([-1, 1]); q = r.random() ** .8; x1 = s * (.10 + .40 * q); e1 = .15 + .75 * r.random(); w = r.normal() * .05; b0 = r.random()
        for k in range(26): d = r.normal() * .013; st.append(([(s * (.02 + .05 * r.random()), -.82), (x1 * .60 + d, -.62), (x1 + d * 1.3, -.22), (x1 + w * .5 + d * .9, .10 + e1 * .3), (x1 + w + d * .35, e1 + r.normal() * .04)], 1 + 1.4 * r.random(), b0 * .5 + .5 * r.random()))
    o, al = hair(o, al, st + fray(9, .52), 9); save('onryo', o, al)
def girl():
    h, m = base(jaw=0, gaunt=.75, wide=.97); sd = 51; c = .40 - 1.15 * np.abs(x) ** 1.7; ax = np.abs(x); half = .060 * np.sqrt(np.clip(1 - (ax / .425) ** 2, 0, 1)) + .012; e = np.abs(y - c) / half; inn = ss(1.02, .92, e) * (ax < .42); lipz = np.exp(-((e - 1.25) / .28) ** 2) * (ax < .44); h = h + .032 * lipz; h, al = neck(h, m)
    for s in (1, -1):
        for i in range(5): h = line(h, [(s * (.40 - .03 * i), .02 + .015 * i), (s * (.30 - .025 * i), .065 + .02 * i), (s * (.17 - .01 * i), .03 + .024 * i)], .0040, .014)
        for i in range(3): h = line(h, [(s * (.45 + .025 * i), .02), (s * (.47 + .02 * i), .15), (s * (.43 + .02 * i), .30)], .005, .022)
        for i in range(3): h = line(h, [(s * .05, -.33 - .07 * i), (s * .19, -.35 - .07 * i), (s * .32, -.31 - .06 * i)], .004, .010)
    h = pores(h, sd, .8); alb = skin(sd, (.72, .68, .64), .85); soc = sum(g(s * .212, -.085, .15, .11, 0, 2.4) for s in (1, -1)); alb *= (1 - .80 * np.clip(soc, 0, 1)[..., None] * np.array([.72, .95, .92])); tear = ss(.25, .42, ax) * np.exp(-((e - 1.3) / .7) ** 2) + .6 * lipz * (ax < .44); alb = alb * (1 - np.clip(tear, 0, 1)[..., None] * .85) + np.array([.24, .015, .015]) * np.clip(tear, 0, 1)[..., None] * .85
    o = shade(h, alb, .25, [((.15, .85, .60), (1.0, .62, .42), .95), ((-.8, -.5, .5), (.38, .50, .72), .62), ((.9, -.2, .2), (.45, .08, .05), .5)], sd); o = o * (1 - inn[..., None]) + np.array([.030, .003, .004]) * inn[..., None]
    r = R0(3)
    for row, sg in ((0, 1), (1, -1)):
        for i in range(27):
            t = (i + .5 * row) / 26 * 2 - 1; tx = t * .400; W = .0165; cy = .40 - 1.15 * abs(tx) ** 1.7; hf = .060 * np.sqrt(max(0, 1 - (tx / .425) ** 2)) + .012; sl = -1.955 * np.sign(tx) * abs(tx) ** .7; u0, v0 = x - tx, (y - (cy - sg * hf * 1.02)); ca = 1 / np.hypot(1, sl); u = (u0 + sl * v0) * ca / W; v = (v0 - sl * u0) * ca * sg / (hf * (1.12 + .35 * r.random())); mm = ss(1.0, .75, np.abs(u) / np.clip(1.05 - .80 * np.clip(v, 0, 1) ** 1.4, .05, 2)) * ss(-.15, .05, v) * ss(1.02, .9, v); cc = np.array([.74, .64, .44]) * (.6 + .4 * r.random()) * (1 - .6 * ss(.3, -.1, v))[..., None] * (1 - .4 * np.clip(u * u, 0, 1))[..., None] + (.45 * np.exp(-((u + .3) / .2) ** 2 - ((v - .4) / .25) ** 2))[..., None]; o = o * (1 - mm[..., None]) + cc * mm[..., None]
    for s, sd2 in ((1, 21), (-1, 22)): o, _ = eyeb(o, None, s * .208, -.080, .108, (-s * .05, .02), .30, .46, (.16, .05, .03), sd2, (.72, .62))
    o = wet(o, h, [(.205, -.012, .34, .008), (.235, -.015, .22, .006), (-.20, -.012, .46, .009), (-.235, -.016, .25, .006), (.36, .28, .40, .010), (-.34, .29, .46, .011), (.12, .46, .22, .007), (-.10, .47, .30, .008), (0, .47, .16, .006)], (.17, .004, .006)); st = []; r = R0(18)
    for i in range(1500): s = 1 if r.random() < .5 else -1; a = r.random(); sp = .47 + .22 * r.random() + .07 * a; st.append(([(s * a * .06, -.84 - .03 * r.random()), (s * sp * .66, -.74), (s * sp, -.34), (s * (sp + .02), .15), (s * (sp - .02 + .05 * r.random()), 1.08)], 1 + 1.8 * r.random(), r.random()))
    for i in range(760): t = r.random() * 2 - 1; st.append(([(t * .07, -.86), (t * .30, -.70), (t * .44, -.46), (t * .47 + r.normal() * .008, -.255 + .035 * r.random() + .05 * abs(t))], 1 + 1.7 * r.random(), r.random()))
    o, al = hair(o, al, st + fray(19, .52), 19, (.022, .014, .012), (.20, .13, .10)); save('girl', o, al)
def mimic():   # 目も鼻もない、皮だけが張りついた顔。口だけが大きく開く
    h, m = base(jaw=.10, gaunt=1.0, wide=1.02); sd = 71; h -= .10 * g(0, .12, .10, .16); h, e = mouth(h, .43, .215, .315); h, al = neck(h, m); r = R0(5)
    for i in range(46): a = r.random() * 6.283; d1 = 1.10 + .1 * r.random(); d2 = d1 + .5 + .9 * r.random(); w = .06 * r.normal(); h = line(h, [(np.cos(a) * .215 * d1, .43 + np.sin(a) * .315 * d1), (np.cos(a + w) * .235 * (d1 + d2) / 2, .43 + np.sin(a + w) * .33 * (d1 + d2) / 2), (np.cos(a + 2 * w) * .25 * d2, .43 + np.sin(a + 2 * w) * .345 * d2)], .0050, .028)
    for s in (1, -1):
        for i in range(9): h = line(h, [(s * .05, -.12 + .012 * i - .05 * (i > 4)), (s * .20, -.16 + .022 * i), (s * .37, -.15 + .026 * i)], .0042, .022)
    h = pores(h, sd, 1.5); alb = skin(sd, (.66, .50, .42), 1.1); soc = sum(g(s * .215, -.09, .15, .10, 0, 2.6) for s in (1, -1)); alb *= (1 - .55 * np.clip(soc, 0, 1)[..., None] * np.array([.6, .95, .95])); lip = np.exp(-((e - 1.08) / .12) ** 2)[..., None]; alb = alb * (1 - .8 * lip) + np.array([.30, .03, .03]) * .8 * lip; o = shade(h, alb, .10, [((-.4, -.8, .65), (1.05, .88, .72), 1.15), ((.8, .8, .3), (.75, .10, .06), .8), ((-.9, .3, .2), (.20, .28, .42), .5)], sd); ins = ss(1.02, .95, e); o = o * (1 - ins[..., None]) + np.array([.20, .012, .012]) * (.2 + 1.0 * noise(10, 8, 4))[..., None] * (1 - .96 * ss(1.0, .30, e))[..., None] * ins[..., None]
    for ring, (rr, nn, LL) in enumerate(((.97, 34, .115), (.76, 26, .090), (.55, 18, .065))):
        for i in range(nn):
            a = (i + .3 * r.random()) / nn * 6.283; bx, by = np.cos(a) * .215 * rr, .43 + np.sin(a) * .315 * rr; dx, dy = -np.cos(a) * .8, -np.sin(a); q = np.hypot(dx, dy); dx /= q; dy /= q; l = LL * (.75 + .5 * r.random()); v = ((x - bx) * dx + (y - by) * dy) / l; u = (-(x - bx) * dy + (y - by) * dx) / .0125 + .5 * np.sin(v * 2) * r.normal(); mm = ss(1.0, .7, np.abs(u) / np.clip(1 - np.clip(v, 0, 1) ** 1.3, .02, 2)) * ss(-.1, .03, v) * ss(1, .95, v); cc = np.array([.72, .60, .40]) * (1 - .25 * ring) * (.55 + .45 * r.random()) * (1 - .55 * ss(.3, -.05, v))[..., None] + (.45 * np.exp(-((u + .3) / .22) ** 2 - ((v - .4) / .3) ** 2))[..., None]; o = o * (1 - mm[..., None]) + cc * mm[..., None]
    o = wet(o, h, [(-.12, .73, .25, .011), (.05, .75, .20, .009), (.15, .70, .28, .010)], (.17, .004, .006)); st = []; r = R0(28)
    for i in range(170): s = r.choice([-1, 1]); a = r.random(); sp = .30 + .34 * r.random(); st.append(([(s * a * .25, -.78 + .06 * a), (s * sp * .9, -.62), (s * (sp + .12), -.20 + .2 * r.random()), (s * (sp + .14 + .05 * r.normal()), .1 + .8 * r.random())], 1 + 1.3 * r.random(), r.random()))
    o, al = hair(o, al, st + fray(29, .46), 29, (.05, .045, .04), (.20, .18, .16)); save('mimic', o, al)
for f in sys.argv[1].split(','): globals()[f]()
