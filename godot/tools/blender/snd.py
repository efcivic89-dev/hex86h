"""効果音の合成：雑音・共鳴・倍音を重ねて、金属・肉・炎・氷・雷・声などを作る（素材音は使わない）"""
import numpy as np, subprocess, os, sys, zlib
from scipy.signal import butter, sosfilt, fftconvolve, lfilter
SR = 44100; O = '/home/claude/hex86h/godot/assets/snd'; os.makedirs(O, exist_ok=True); R = np.random.default_rng(1)
T = lambda d: np.arange(int(d * SR)) / SR
N = lambda d: R.standard_normal(int(d * SR))
def bp(x, a, b, o=2): return sosfilt(butter(o, [max(a, 15) / (SR / 2), min(b, SR * .49) / (SR / 2)], 'band', output='sos'), x)
def lp(x, f, o=2): return sosfilt(butter(o, f / (SR / 2), 'low', output='sos'), x)
def hp(x, f, o=2): return sosfilt(butter(o, f / (SR / 2), 'high', output='sos'), x)
def env(d, a=.005, r=None, p=1.0): t = T(d); return np.minimum(1, t / max(a, 1e-4)) * np.exp(-t / (r or d / 5) ) * p
def swp(d, f0, f1, k=1.0): t = T(d) / d; f = f0 * (f1 / f0) ** (t ** k); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def saw(f): p = np.cumsum(f) / SR; return 2 * (p - np.floor(p + .5))
def svf(x, fc, q=2.0):   # 動く共鳴フィルタ（帯域）
    n = len(x); fc = np.broadcast_to(fc, (n,)); B = 256; y = np.zeros(n); lo = bd = 0.0
    f = 2 * np.sin(np.pi * np.clip(fc, 20, SR / 6.5) / SR); d = 1 / q
    for i in range(n): h = x[i] - lo - d * bd; bd += f[i] * h; lo += f[i] * bd; y[i] = bd
    return y
def mode(d, fs, dec, amp=None):   # 金属・鐘などの振動
    t = T(d); return sum((amp[i] if amp else 1 / (i + 1) ** .7) * np.sin(2 * np.pi * f * t + i) * np.exp(-t / (dec * (fs[0] / f) ** .6)) for i, f in enumerate(fs))
def rev(x, s=1.2, w=.25, dark=4000): n = int(s * SR); ir = lp(R.standard_normal(n), dark) * np.exp(-np.arange(n) / (s * SR / 5)); ir /= np.sqrt((ir ** 2).sum()); return np.concatenate([x, np.zeros(n)]) * (1 - w * .3) + fftconvolve(np.concatenate([x, np.zeros(n)]), ir)[:len(x) + n] * w
def mix(*a):
    L = max(len(x) + int(o * SR) for x, o, g in a); y = np.zeros(L)
    for x, o, g in a: i = int(o * SR); y[i:i + len(x)] += x * g
    return y
def fit(x, n): return np.concatenate([x, np.zeros(max(0, n - len(x)))])[:n]
sat = lambda x, g=2.0: np.tanh(x * g) / np.tanh(g)
def save(nm, x, peak=.85, q=3, st=False):
    x = x - (x.mean() if x.ndim == 1 else x.mean(0)); f = int(.004 * SR); x = x.astype(np.float64); x[-f * 4:] *= np.linspace(1, 0, f * 4) if x.ndim == 1 else 1; x = x / np.abs(x).max() * peak; open('/tmp/s.raw', 'wb').write((x * 32767).astype('<i2').tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '1', '-i', '/tmp/s.raw', '-c:a', 'libvorbis', '-q:a', str(q), '%s/%s.ogg' % (O, nm)], check=True)
nz = lambda d, a, b, **k: bp(N(d), a, b, **k); nrm = lambda x: x / (np.abs(x).max() + 1e-9)
def whoosh(d, f0, f1, f2, q=1.6): t = T(d) / d; return nrm(svf(N(d), np.interp(t, [0, .45, 1], [f0, f1, f2]), q)) * np.sin(np.pi * t ** .8) ** 2
def voice(d, f0, forms, grit=.3, br=.2, vib=0):   # 声帯＋口の共鳴
    t = T(d); f = f0(t / d) * (1 + vib * np.sin(2 * np.pi * 5.5 * t) + grit * .06 * lp(N(d), 60) * 12); g = saw(f) * (1 + grit * np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR * .5)) * .5) + br * N(d); return nrm(sum(a * nrm(svf(g, np.interp(t / d, np.linspace(0, 1, len(F)), F), q)) for F, a, q in forms))
adsr = lambda d, a, r: (lambda t: np.minimum(1, t / a) * np.minimum(1, (d - t) / r))(T(d))
S = {}
def snd(nm, n=1, **kw):
    def dec(fn): S[nm] = (fn, n, kw); return fn
    return dec
# ---- 武器
@snd('swing', 3)
def _(i): return whoosh(.26 + .03 * i, 500, 1900 + 300 * i, 500, 1.4) + .35 * whoosh(.26 + .03 * i, 200, 600, 180)
@snd('swing_big', 2)
def _(i): return whoosh(.42, 180, 900 + 150 * i, 160, 1.5) + .6 * whoosh(.42, 90, 260, 80)
@snd('katana', 3)
def _(i): return mix((whoosh(.24, 900, 5200 + 500 * i, 1500, 2.6), 0, .9), (mode(.7, [2900 + 170 * i, 4310, 6120, 7900], .16) * env(.7, .02, .25), .07, .10))
@snd('punch', 3)
def _(i): return mix((whoosh(.16, 400, 1500, 400), 0, .35), (swp(.18, 190 + 20 * i, 55) * env(.18, .001, .05), .06, 1), (nz(.09, 700, 3200) * env(.09, .001, .018), .06, .35))
@snd('kick', 2)
def _(i): return mix((whoosh(.24, 250, 900, 200), 0, .5), (swp(.28, 150, 42) * env(.28, .001, .075), .11, 1.1), (nz(.1, 500, 2600) * env(.1, .001, .02), .11, .4))
@snd('hit', 4)
def _(i): return sat(mix((swp(.16, 210 + 25 * i, 60) * env(.16, .001, .04), 0, 1), (nz(.14, 500 + 200 * i, 4200) * env(.14, .001, .028), 0, .55), (nz(.22, 1500, 5200) * env(.22, .01, .05) * (R.random(int(.22 * SR)) > .5), .02, .22)), 1.6)
@snd('hit_metal', 3)
def _(i): return mix((mode(.8, [820 + 130 * i, 1730, 2690, 3980, 5600], .12), 0, .55), (nz(.05, 2000, 9000) * env(.05, .001, .01), 0, .7), (swp(.12, 200, 70) * env(.12, .001, .03), 0, .6))
@snd('crit', 2)
def _(i): return sat(mix((swp(.35, 160, 38) * env(.35, .001, .10), 0, 1.2), (nz(.25, 300, 5000) * env(.25, .001, .05), 0, .8), (mode(.6, [1900, 3100, 4800], .1), .01, .25)), 2.2)
@snd('bow', 3)
def _(i): return mix((mode(.22, [165 + 14 * i, 331, 540], .045), 0, .8), (nz(.05, 900, 4000) * env(.05, .001, .012), 0, .6), (whoosh(.3, 1400, 3600, 1200, 2.2), .02, .30))
@snd('shuriken', 2)
def _(i): t = T(.42); return whoosh(.42, 1800, 4600, 2200, 3) * (.55 + .45 * np.sin(2 * np.pi * (34 + 4 * i) * t)) + .06 * mode(.42, [3600, 5200], .1)
@snd('spear', 2)
def _(i): return mix((whoosh(.20, 700, 3000 + 400 * i, 900, 2), 0, .8), (whoosh(.26, 200, 700, 200), 0, .5), (mode(.3, [1500, 2600], .05), .12, .08))
@snd('block', 2)
def _(i): return mix((mode(.5, [410 + 60 * i, 910, 1580, 2440], .09), 0, .8), (nz(.06, 800, 5000) * env(.06, .001, .012), 0, .8))
@snd('miss', 2)
def _(i): return whoosh(.20, 600, 1300 + 200 * i, 500, 1.2)
# ---- 魔法
def crackle(d, n, a=900, b=6000): 
    y = np.zeros(int(d * SR))
    for k in range(n): j = int(R.random() ** 1.3 * (len(y) - 900)); m = int(R.integers(60, 700)); y[j:j + m] += R.standard_normal(m) * np.exp(-np.arange(m) / (m / 5)) * R.random()
    return bp(y, a, b)
@snd('fire', 3)
def _(i): d = .75; t = T(d) / d; return sat(mix((nrm(svf(N(d), np.interp(t, [0, .15, 1], [300, 1100 + 200 * i, 220]), .9)) * env(d, .03, .22), 0, 1), (nrm(lp(N(d), 160)) * env(d, .03, .25), 0, .8), (nrm(crackle(d, 40)) * env(d, .05, .3), 0, .35)), 1.4)
@snd('explode', 3)
def _(i): d = 1.7; return sat(mix((swp(d, 95 + 10 * i, 24, .5) * env(d, .002, .34), 0, 1.3), (nrm(lp(N(d), 900)) * env(d, .002, .20), 0, 1.0), (nrm(nz(d, 60, 260)) * env(d, .02, .45), 0, .8), (nrm(crackle(d, 90, 500, 5000)) * env(d, .05, .5), .05, .3)), 2.0)
@snd('ice', 3)
def _(i):
    y = [(nz(.10, 2500, 11000) * env(.10, .001, .02), 0, .8)]
    for k in range(11): f = R.uniform(1900, 7600); y.append((mode(.5, [f, f * 1.51, f * 2.33], .07 + .06 * R.random()), R.random() ** 1.6 * .28, .16 + .2 * R.random()))
    return rev(mix(*y, (whoosh(.5, 3000, 6500, 2500, 1.5), 0, .3)), .7, .3, 9000)
@snd('thunder', 3)
def _(i): d = 1.9; z = nz(.35, 700, 9000) * env(.35, .001, .05) * (.4 + .6 * (lp(N(.35), 90) > 0)); return sat(mix((nrm(z), 0, 1.1), (nrm(lp(N(d), 240)) * env(d, .01, .42) * (.6 + .5 * nrm(lp(N(d), 9))), .02, 1.1), (swp(.5, 130, 34) * env(.5, .001, .12), 0, .8)), 2.2)
@snd('zap', 3)
def _(i): d = .42; b = saw(np.full(int(d * SR), 58.0 + 9 * i)); return sat(mix((nrm(bp(b * (.5 + .5 * nrm(lp(N(d), 300))) + .6 * N(d) * (lp(N(d), 120) > 0), 600, 8500)) * env(d, .001, .10), 0, 1), (swp(.2, 1500, 180) * env(.2, .001, .05), 0, .3)), 2)
@snd('holy', 2)
def _(i): d = 1.8; k = [523, 659, 784, 1046, 1318]; t = T(d); y = sum(np.sin(2 * np.pi * f * t * (1 + .002 * np.sin(2 * np.pi * 5 * t))) * np.minimum(1, t / (.03 + .05 * j)) * np.exp(-t / (.55 - .05 * j)) for j, f in enumerate(k)); return rev(mix((y, 0, .3), (mode(1.4, [2093, 3140, 4186, 5230], .35), .02, .10), (whoosh(1.2, 800, 4200, 1500, 1), 0, .14)), 1.6, .5, 8000)
@snd('heal', 2)
def _(i): y = [(mode(.9, [f, f * 2, f * 3.01], .28), .075 * j, .3) for j, f in enumerate([587, 740, 880, 1174, 1480])]; return rev(mix(*y, (whoosh(1.0, 1200, 3800, 1800, 1), 0, .12)), 1.2, .45, 7000)
@snd('dark', 3)
def _(i): d = 1.0; t = T(d) / d; return rev(sat(mix((nrm(svf(saw(np.interp(t, [0, 1], [74 + 6 * i, 41])) + .4 * N(d), np.interp(t, [0, .3, 1], [220, 900, 180]), 3)) * env(d, .05, .3), 0, 1), (nrm(whoosh(d, 1600, 500, 200, 4)), 0, .35)), 1.5), 1.0, .4, 2500)
@snd('void', 2)
def _(i): d = 1.4; t = T(d) / d; return rev(sat(mix((swp(d, 38, 120, 2) * np.sin(np.pi * t) , 0, 1), (nrm(svf(N(d), np.interp(t, [0, .8, 1], [200, 2400, 100]), 5)) * t ** 2, 0, .7), (swp(.5, 90, 26) * env(.5, .001, .14), 1.38, 1.4)), 1.6), 1.0, .4, 2500)
@snd('poison', 2)
def _(i):
    d = 1.0; y = [(nz(d, 1800, 7000) * env(d, .08, .3), 0, .25)]
    for k in range(16): f = R.uniform(180, 640); y.append((swp(.09, f, f * 2.1) * env(.09, .006, .03), R.random() * .8, .5 * R.random()))
    return mix(*y)
@snd('bone', 3)
def _(i): return mix(*[(mode(.12, [f, f * 2.7, f * 4.4], .018), R.random() * .16, .6) for f in R.uniform(500, 1500, 7)], (whoosh(.25, 400, 1400, 400), 0, .4))
@snd('water', 2)
def _(i): d = .9; y = [(nrm(bp(N(d), 300, 3200)) * env(d, .03, .22), 0, .8)] + [(swp(.07, f, f * 1.8) * env(.07, .004, .02), R.random() * .6, .3) for f in R.uniform(300, 1200, 14)]; return mix(*y)
@snd('wind', 2)
def _(i): return whoosh(.9, 300, 1300 + 200 * i, 260, 3) + .5 * whoosh(.9, 700, 2600, 500, 5)
@snd('quake', 2)
def _(i): d = 1.5; return sat(mix((swp(d, 70, 22, .6) * env(d, .002, .35), 0, 1.3), (nrm(lp(N(d), 300)) * env(d, .01, .35) * (.5 + .6 * nrm(lp(N(d), 24))), 0, 1.1), (nrm(crackle(d, 60, 200, 2400)) * env(d, .03, .35), .04, .6)), 2)
@snd('roar', 2)   # 気合・戦吼
def _(i): d = .95; return rev(sat(voice(d, lambda u: 150 * (1 + .5 * np.sin(np.pi * u ** .6)) * (1 - .25 * u), [([500, 820, 600], 1, 4), ([1100, 1450, 1000], .7, 5), ([2600, 2700, 2500], .35, 6)], .9, .35) * adsr(d, .05, .35), 2.4), .8, .3)
@snd('kiai', 3)   # 短い気合
def _(i): d = .30 + .04 * i; f = [210, 185, 235][i]; return rev(sat(voice(d, lambda u: f * (1.25 - .5 * u), [([700, 900, 600], 1, 5), ([1300, 1500, 1100], .6, 6), ([2700, 2800, 2600], .3, 7)], .5, .3) * env(d, .012, .11), 1.8), .4, .2)
@snd('buff', 2)
def _(i): d = 1.1; t = T(d) / d; return rev(mix((swp(d, 110, 330, 1.4) * np.sin(np.pi * t) ** 1.2, 0, .6), (nrm(svf(N(d), 300 + 2600 * t ** 1.5, 5)) * np.sin(np.pi * t) ** 2, 0, .5), (mode(.9, [660, 990, 1320], .25), .7, .25)), 1.0, .4, 6000)
@snd('tele', 2)
def _(i): d = .5; t = T(d) / d; return rev(mix((nrm(svf(N(d), np.interp(t, [0, .5, 1], [400, 5200, 600]), 6)) * np.sin(np.pi * t), 0, .8), (swp(d, 240, 1500, .7) * np.sin(np.pi * t) ** 2, 0, .3), (swp(.2, 160, 50) * env(.2, .001, .05), .42, .7)), .7, .35)
@snd('meteor', 1)
def _(i): d = 1.3; t = T(d) / d; return sat(nrm(svf(N(d), np.interp(t, [0, 1], [1600, 160]), 1.2)) * t ** 1.6 + .8 * swp(d, 260, 60) * t ** 2, 1.5)
@snd('summon', 1)
def _(i): d = 1.6; return rev(sat(mix((voice(d, lambda u: 52 + 14 * u, [([300, 420, 300], 1, 5), ([800, 700, 900], .5, 6)], .8, .5) * adsr(d, .4, .6), 0, 1), (whoosh(d, 200, 1400, 200, 5), 0, .5)), 1.5), 1.4, .5, 3000)
# ---- オーラ（くり返す音）
def loop(x, f=.35): n = int(f * SR); a = x[:n] * np.linspace(0, 1, n) ** .5 + x[-n:] * np.linspace(1, 0, n) ** .5; return np.concatenate([a, x[n:-n]])
@snd('aura_fire', 1, peak=.6)
def _(i): d = 4.4; return loop(nrm(lp(N(d), 220)) * (.7 + .3 * nrm(lp(N(d), 3))) + .5 * nrm(bp(N(d), 300, 1400)) * (.4 + .6 * np.abs(nrm(lp(N(d), 7)))) + .5 * nrm(crackle(d, 130)))
@snd('aura_cold', 1, peak=.6)
def _(i): d = 4.4; t = T(d); return loop(.8 * nrm(svf(N(d), 1500 + 700 * np.sin(2 * np.pi * t / 4.05), 9)) + .35 * nrm(bp(N(d), 4000, 9000)) * (.5 + .5 * np.sin(2 * np.pi * t / 2.02)) + fit(mix(*[(mode(.9, [f, f * 1.5], .22), R.random() * 3.4, .10) for f in R.uniform(2400, 5200, 9)]), len(t)))
@snd('aura_light', 1, peak=.55)
def _(i): d = 4.4; n = int(d * SR); g = (np.abs(lp(N(d), 14)) > .012) * 1.0; return loop(nrm(bp(saw(np.full(n, 50.0)) + .5 * saw(np.full(n, 100.3)), 90, 1500)) * .5 + nrm(bp(N(d) * lp(g, 60), 1200, 9000)) * .7)
@snd('aura_heal', 1, peak=.5)
def _(i): d = 4.6; t = T(d); return loop(sum(np.sin(2 * np.pi * f * t + j) * (.6 + .4 * np.sin(2 * np.pi * t / (4.25 / (1 + j % 3)) + j)) / (1 + .4 * j) for j, f in enumerate([261.6, 392, 523.2, 659.2, 784])) + .5 * nrm(bp(N(d), 2500, 6000)) * (.4 + .4 * np.sin(2 * np.pi * t / 2.12)))
@snd('aura_dark', 1, peak=.6)
def _(i): d = 4.4; t = T(d); return loop(nrm(voice(d, lambda u: 41 + 3 * np.sin(2 * np.pi * u * 2), [([260, 380, 260], 1, 6), ([700, 560, 700], .5, 8)], .9, .8)))
@snd('aura_ki', 1, peak=.55)
def _(i): d = 4.4; t = T(d); return loop(nrm(lp(N(d), 120)) + .6 * nrm(bp(N(d), 250, 900)) * (.5 + .5 * np.sin(2 * np.pi * t * 6.17)) + .25 * np.sin(2 * np.pi * 98 * t) * (.6 + .4 * np.sin(2 * np.pi * t * 3.08)))
# ---- 鍛冶・道具
@snd('anvil', 3)
def _(i): return rev(mix((mode(1.4, [1180 + 40 * i, 2510, 3390, 4720, 6300], .34, [.8, 1, .6, .4, .25]), 0, .6), (nz(.04, 1500, 10000) * env(.04, .001, .007), 0, .8), (swp(.1, 260, 90) * env(.1, .001, .025), 0, .8)), .5, .15, 7000)
@snd('break', 1)
def _(i): return mix((nz(.2, 1200, 9000) * env(.2, .001, .04), 0, 1), *[(mode(.5, [f, f * 1.7, f * 2.9], .06), .03 + R.random() * .3, .4) for f in R.uniform(900, 3200, 8)], (swp(.2, 200, 60) * env(.2, .001, .05), 0, .8))
@snd('equip', 2)
def _(i): return mix((nz(.07, 800, 5000) * env(.07, .004, .018), 0, .7), (mode(.22, [1500 + 300 * i, 2900], .035), .035, .25), (nz(.10, 200, 900) * env(.10, .004, .03), .02, .8))
@snd('ui', 2)
def _(i): return mix((nz(.03, 900, 3500) * env(.03, .001, .007), 0, .8), (mode(.08, [420 + 60 * i, 910], .015), 0, .5))
@snd('gold', 3)
def _(i): return mix(*[(mode(.28, [f, f * 1.47, f * 2.09], .05), .035 * k + .01 * R.random(), .5) for k, f in enumerate(R.uniform(3100, 5200, 5))])
@snd('pick', 2)
def _(i): return mix((nz(.08, 400, 2600) * env(.08, .004, .02), 0, .7), (mode(.35, [880 + 90 * i, 1760, 2640], .09), .03, .3))
@snd('drop_good', 1)
def _(i): return rev(mix(*[(mode(1.2, [f, f * 2.01, f * 3.02], .4), .07 * j, .3) for j, f in enumerate([523, 784, 1046, 1568])], (swp(.5, 90, 40) * env(.5, .001, .12), 0, .5)), 1.4, .4, 8000)
@snd('pot', 2)
def _(i): return mix(*[(swp(.10, 260 + 60 * k + 30 * i, 520 + 70 * k) * env(.10, .01, .035), .10 * k, .7) for k in range(4)], (mode(.15, [2600, 3900], .03), 0, .2))
@snd('level', 1)
def _(i): return rev(mix(*[(sum(np.sin(2 * np.pi * f * h * T(1.6)) / h ** 1.4 for h in (1, 2, 3, 4)) * env(1.6, .02, .5), .12 * j, .3) for j, f in enumerate([392, 523, 659, 784, 1046])], (whoosh(1.4, 500, 4000, 800, 1), 0, .2)), 1.8, .5, 8000)
@snd('err', 1)
def _(i): return mix((mode(.18, [140, 283, 420], .04), 0, .8), (mode(.18, [118, 240, 360], .04), .10, .8))
@snd('step', 4)
def _(i): return mix((nz(.10, 120, 700 + 100 * i) * env(.10, .003, .022), 0, 1), (nz(.07, 1800, 6000) * env(.07, .006, .015), .015, .14))
@snd('step_wet', 3)
def _(i): return mix((nz(.14, 300, 2400) * env(.14, .006, .035), 0, .7), (swp(.06, 500, 900 + 100 * i) * env(.06, .004, .02), .03, .25), (nz(.10, 100, 500) * env(.10, .003, .02), 0, .8))
@snd('portal', 1)
def _(i): d = 1.6; t = T(d) / d; return rev(mix((nrm(svf(N(d), 300 + 1800 * t, 7)) * np.sin(np.pi * t), 0, .8), (swp(d, 80, 320, 1.6) * np.sin(np.pi * t), 0, .5)), 1.4, .5, 5000)
@snd('door', 1)
def _(i): d = 1.5; t = T(d); f = 95 + 45 * np.sin(2 * np.pi * t * .7) + 25 * nrm(lp(N(d), 6)); g = (np.sin(2 * np.pi * np.cumsum(f) / SR) > .93) * 1.0; return rev(nrm(bp(g, 300, 3200)) * adsr(d, .1, .3), 1.2, .4, 3000)
# ---- 人と敵
@snd('hurt_m', 3)
def _(i): d = .34; f = [165, 150, 178][i]; return sat(voice(d, lambda u: f * (1.35 - .65 * u), [([650, 520], 1, 5), ([1150, 1000], .6, 6), ([2500, 2400], .25, 7)], .6, .4) * env(d, .012, .11), 1.6)
@snd('hurt_f', 3)
def _(i): d = .32; f = [330, 300, 365][i]; return sat(voice(d, lambda u: f * (1.35 - .5 * u), [([850, 700], 1, 6), ([1500, 1350], .6, 7), ([3100, 2900], .3, 8)], .35, .4) * env(d, .010, .10), 1.4)
@snd('growl', 4)
def _(i): d = .9 + .1 * i; b = [62, 78, 54, 92][i]; return rev(sat(voice(d, lambda u: b * (1 + .25 * np.sin(np.pi * u)), [([320, 520, 300], 1, 5), ([880, 1100, 800], .6, 5), ([2200, 2300, 2100], .2, 6)], 1.4, .7) * adsr(d, .09, .3), 2.6), .8, .25, 3500)
@snd('die', 4)
def _(i): d = 1.0; b = [120, 95, 160, 78][i]; return rev(sat(voice(d, lambda u: b * (1.4 - .9 * u), [([620, 420, 260], 1, 5), ([1250, 900, 700], .6, 5), ([2500, 2200, 2000], .25, 6)], 1.2, .8) * adsr(d, .03, .6), 2.2), .8, .3, 3500)
@snd('shriek', 3)
def _(i): d = 1.1; f = [720, 860, 640][i]; return rev(sat(voice(d, lambda u: f * (1 + .55 * np.sin(np.pi * u ** .5)) * (1 + .03 * np.sin(u * 160)), [([1300, 1900, 1200], 1, 4), ([2900, 3500, 2700], .8, 5), ([4800, 5200, 4500], .4, 6)], 1.1, .9) * adsr(d, .02, .4), 3), 1.4, .45, 6000)
@snd('hiss', 2)
def _(i): d = .8; return nrm(svf(N(d), 3800 + 900 * np.sin(T(d) * 9), 2)) * adsr(d, .08, .4) * (.7 + .3 * nrm(lp(N(d), 30)))
@snd('boss', 2)
def _(i): d = 2.4; b = 44 + 8 * i; return rev(sat(mix((voice(d, lambda u: b * (1 + .5 * np.sin(np.pi * u ** .6)), [([260, 620, 280], 1, 4), ([760, 1250, 700], .7, 4), ([2000, 2500, 1900], .3, 5)], 1.6, .9) * adsr(d, .15, .9), 0, 1), (swp(1.5, 60, 24) * env(1.5, .01, .4), 0, .8)), 3), 2.0, .4, 3500)
@snd('squish', 3)
def _(i): return mix(*[(nz(.09, 250, 2200) * env(.09, .008, .022), .05 * k + .02 * R.random(), .8) for k in range(3)], (swp(.12, 240, 90) * env(.12, .004, .03), 0, .6))
# ---- 怖い音
@snd('whisper', 3)
def _(i):
    d = 2.2; y = np.zeros(int(d * SR)); p = 0.05
    while p < d - .3: l = R.uniform(.07, .24); F = R.uniform(1400, 3800); s = nrm(svf(N(l), np.linspace(F, F * R.uniform(.7, 1.4), int(l * SR)), 5)) * np.hanning(int(l * SR)); j = int(p * SR); y[j:j + len(s)] += s * R.uniform(.3, 1); p += l * R.uniform(.7, 1.3)
    return rev(y, 1.6, .5, 5000)
@snd('giggle', 2)
def _(i): y = [(voice(.13, lambda u: (560 - 26 * k + 40 * i) * (1.2 - .4 * u), [([950, 800], 1, 6), ([1900, 1700], .6, 7), ([3600, 3400], .3, 8)], .1, .5) * env(.13, .012, .045), .16 * k + .02 * R.random(), 1 - .07 * k) for k in range(8)]; return rev(mix(*y), 2.2, .7, 5000)
@snd('sob', 2)
def _(i): y = [(voice(.55, lambda u: (430 - 30 * k) * (1.15 - .35 * u + .05 * np.sin(u * 40)), [([700, 560], 1, 6), ([1500, 1300], .5, 7), ([3000, 2900], .25, 8)], .25, .9) * adsr(.55, .08, .3), .7 * k, .9) for k in range(4)]; return rev(mix(*y), 2.0, .6, 4500)
@snd('knock', 1)
def _(i): return rev(mix(*[(sat(swp(.18, 170, 70) * env(.18, .001, .04) + .5 * nz(.18, 150, 1200) * env(.18, .001, .02), 1.5), t, 1) for t in (0, .34, .68)]), 1.0, .35, 2500)
@snd('bang', 1)
def _(i): return rev(sat(swp(.5, 120, 34) * env(.5, .001, .13) + .8 * nrm(lp(N(.5), 900)) * env(.5, .001, .05), 2.4), 1.6, .4, 2500)
@snd('heart', 1)
def _(i): b = lambda f: sat(swp(.20, f, 36) * env(.20, .006, .05), 1.4); return mix((b(82), 0, 1), (b(68), .24, .75), (np.zeros(int(.5 * SR)), .4, 1))
@snd('sting', 2)   # 不意打ちの不協和音
def _(i): d = 2.0; t = T(d); fs = [[311, 330, 466, 494, 1244, 1318], [233, 247, 349, 370, 932, 1480]][i]; return rev(sat(mix((sum(saw(f * (1 + .004 * np.sin(2 * np.pi * (6 + j) * t))) for j, f in enumerate(fs)) * env(d, .004, .5) / 6, 0, 1), (swp(1.0, 110, 28) * env(1.0, .001, .25), 0, 1), (nz(.2, 1500, 8000) * env(.2, .001, .03), 0, .5)), 1.8), 1.8, .45, 6000)
@snd('drone', 2)
def _(i): d = 3.6; t = T(d); return rev((nrm(lp(N(d), 90 + 30 * i)) + .6 * np.sin(2 * np.pi * (41 + 4 * i) * t + 2 * np.sin(2 * np.pi * .4 * t)) + .25 * nrm(svf(N(d), 420 + 160 * np.sin(2 * np.pi * .3 * t), 12))) * adsr(d, 1.0, 1.4), 1.6, .4, 1800)
@snd('eerie', 3)
def _(i): d = 2.4; f = [520, 690, 410][i]; t = T(d) / d; return rev(swp(d, f, f * .55, 1.3) * np.sin(np.pi * t) ** 1.5 * (1 + .15 * np.sin(t * 90)) + .5 * nrm(svf(N(d), f * 2 * (1 - .4 * t), 25)) * np.sin(np.pi * t), 2.2, .6, 4500)
@snd('musicbox', 1)
def _(i): n = [1318, 1175, 1318, 988, 1046, 880, 988, 784, 831, 659]; y = [(mode(1.4, [f * (1 - .004 * k), f * 2.76, f * 5.4], .35, [1, .25, .1]), .34 * k * (1 + .03 * k), .5) for k, f in enumerate(n)]; return rev(mix(*y), 2.2, .5, 5000)
@snd('wheel', 1)   # きしむ車輪
def _(i): d = 2.6; t = T(d); y = nrm(svf(N(d), 1700 + 500 * np.sin(2 * np.pi * 1.15 * t), 26)) * np.maximum(0, np.sin(2 * np.pi * 1.15 * t)) ** 2; return rev(y + .3 * nrm(bp(N(d), 100, 500)), 1.0, .35, 4000)
@snd('chant', 1)
def _(i): d = 4.5; y = sum(voice(d, lambda u, f=f: f * (1 + .02 * np.sin(2 * np.pi * u * 4)), [([360, 520, 360, 620, 380], 1, 7), ([820, 1000, 800, 1200, 840], .5, 8)], .5, .3) for f in (73, 97.5, 110.5)); return rev(y * adsr(d, .6, 1.0) * (.75 + .25 * np.sin(2 * np.pi * 1.35 * T(d))), 2.4, .6, 2600)
@snd('breath', 1)
def _(i): d = 2.4; t = T(d); return nrm(svf(N(d), 700 + 500 * np.sin(2 * np.pi * t / 2.4) ** 2, 2)) * np.sin(np.pi * t / 1.2) ** 2 + .3 * nrm(voice(d, lambda u: 60, [([300, 420], 1, 5)], 1.2, .8)) * np.sin(np.pi * t / 1.2) ** 2
@snd('crow', 2)
def _(i): y = [(voice(.26, lambda u: 480 * (1.1 - .3 * u), [([1100, 1500, 1000], 1, 5), ([2200, 2600, 2100], .7, 6)], 1.6, .9) * adsr(.26, .02, .10), .36 * k, 1 - .15 * k) for k in range(3)]; return rev(mix(*y), 1.4, .35)
@snd('bell', 1)
def _(i): return rev(mode(4.5, [110, 131, 220, 277, 330, 447, 560, 880], 2.4, [.5, .35, 1, .6, .5, .4, .3, .2]), 2.5, .4, 5000)
@snd('gallop', 1)
def _(i): return mix(*[(swp(.10, 190, 80) * env(.10, .001, .025) + .4 * nz(.10, 200, 1500) * env(.10, .001, .02), t, g) for t, g in ((0, 1), (.11, .7), (.21, .9), (.44, 1), (.55, .7), (.65, .9))])
@snd('chain', 2)
def _(i): return mix(*[(mode(.22, [f, f * 1.8, f * 2.6], .03), R.random() * .55, .4) for f in R.uniform(1600, 4200, 16)])
@snd('tick', 1)
def _(i): return rev(mode(.12, [1800, 2650, 4100], .015), .8, .3, 5000)
@snd('chime', 3)
def _(i): f = [880, 1046, 1318][i]; return rev(mode(1.5, [f, f * 2, f * 3.01, f * 4.2], .4), 1.2, .4, 8000)
@snd('rumble', 2)
def _(i): d = 2.2; return sat(nrm(lp(N(d), 110 + 40 * i)) * adsr(d, .15, 1.2) + .5 * swp(d, 60, 30) * adsr(d, .1, 1.4), 1.6)
@snd('glass', 1)
def _(i): return rev(mix((nz(.08, 3000, 12000) * env(.08, .001, .015), 0, 1), *[(mode(.7, [f, f * 1.6, f * 2.4], .08), .01 + R.random() ** 2 * .5, .4) for f in R.uniform(2200, 7000, 22)]), 1.0, .3, 10000)
@snd('lava', 1, peak=.6)
def _(i): d = 5.4; return loop(nrm(lp(N(d), 140)) * (.6 + .4 * nrm(lp(N(d), 2))) + fit(mix(*[(swp(.28, f, f * 1.7) * env(.28, .05, .09), R.random() * 4.6, .45) for f in R.uniform(60, 170, 18)]), int(d * SR)))
@snd('river', 1, peak=.55)
def _(i): d = 5.4; return loop(nrm(bp(N(d), 300, 2600)) * (.75 + .25 * nrm(lp(N(d), 3))) + fit(mix(*[(swp(.06, f, f * 1.6) * env(.06, .004, .02), R.random() * 5.2, .16) for f in R.uniform(400, 1600, 150)]), int(d * SR)))
# ---- 悪魔の馬：いななき・鼻息・吐く火・ひづめ
def _whinny(d, top, k, seed):      # 高くはね上がり、ふるえながら落ちていく声
    u = T(d) / d; rl = 11.5 + 2.2 * u; tr = np.sin(2 * np.pi * np.cumsum(np.interp(u, [0, .25, 1], [9, 13, 8.5])) / SR + seed); am = 1 - .62 * np.interp(u, [0, .16, .3, 1], [0, .15, 1, 1]) * (.5 + .5 * tr)
    f0 = lambda q: np.interp(q, [0, .10, .24, .55, 1], [top * .46, top * .95, top, top * .70, top * .30]) * (1 + .055 * np.interp(q, [0, .2, 1], [0, 1, 1.4]) * tr[:len(q)])
    g = saw(f0(u) * (1 + .012 * lp(N(d), 80) * 8)); x = sum(a * nrm(svf(g + .09 * N(d), np.interp(u, [0, .25, 1], fs), q)) for a, fs, q in ((1.0, (900, 1500, 800), 3.0), (.7, (1900, 2700, 1700), 4.0), (.35, (3300, 3900, 3000), 4.0)))
    return nrm(x) * am * np.interp(u, [0, .05, .6, 1], [0, 1, .8, 0])
@snd('neigh', 3)
def _(i):
    d = [1.75, 1.45, 2.05][i]; top = [980, 1120, 860][i]; w = _whinny(d, top, 0, i); lo = np.interp(np.arange(len(w)) * .5, np.arange(len(w)), w)   # 1オクターブ下＝悪魔の声
    gr = nrm(svf(saw(np.interp(T(d) / d, [0, .2, 1], [92, 118, 55]) * (1 + .25 * np.sign(np.sin(2 * np.pi * 31 * T(d))))) + .6 * N(d), np.interp(T(d) / d, [0, .25, 1], [520, 900, 380]), 2.2)) * adsr(d, .08, .5)
    return rev(sat(mix((w, 0, .75), (lo * np.interp(T(d) / d, [0, .1, 1], [0, 1, .6]), .02, .60), (gr, .03, .38), (nz(d, 300, 2200) * adsr(d, .1, .7) * .5, 0, .10)), 2.2), 1.1, .30, 3200)
@snd('snort', 3)
def _(i):
    d = .62 + .08 * i; t = T(d); fl = .5 + .5 * np.sign(np.sin(2 * np.pi * np.cumsum(np.interp(t / d, [0, 1], [34 + 4 * i, 19])) / SR)); fl = lp(fl, 180)
    return sat(mix((nrm(svf(N(d), np.interp(t / d, [0, .2, 1], [700, 1500 + 200 * i, 420]), 1.3)) * (.25 + .75 * fl) * np.minimum(1, t / .02) * np.exp(-t / .24), 0, 1), (nz(d, 60, 260) * fl * np.exp(-t / .2), 0, .9), (nz(d, 2500, 7000) * np.exp(-t / .12), 0, .12)), 1.8)
@snd('hfire', 2)
def _(i):
    d = 1.25 + .15 * i; t = T(d); e = np.interp(t / d, [0, .10, .5, 1], [0, 1, .75, 0]); cr = (R.random(len(t)) > .9991).astype(float); cr = fftconvolve(cr, bp(R.standard_normal(700), 1200, 7000) * np.exp(-np.arange(700) / 110))[:len(t)]
    return sat(mix((nrm(svf(N(d), np.interp(t / d, [0, .15, 1], [260, 980 + 120 * i, 300]), .9)) * e, 0, 1), (nz(d, 40, 170) * e * (1 + .5 * lp(N(d), 14) * 30), 0, .9), (nz(d, 1800, 6500) * e ** 2, 0, .16), (nrm(cr) * e, 0, .30)), 1.7)
@snd('hoof', 3)
def _(i): return sat(mix((mode(.20, [410 + 50 * i, 930, 1720], .022), 0, .55), (swp(.26, 130 - 8 * i, 42) * env(.26, .001, .06), 0, 1.1), (nz(.06, 700, 4200) * env(.06, .001, .012), 0, .55), (nz(.45, 2200, 6500) * env(.45, .02, .10), .02, .10)), 2.0)
@snd('hgal', 3)      # 2頭が石畳を蹴る（タタタッ）
def _(i):
    h = S['hoof'][0]; return rev(mix(*[(h(k % 3), o + R.uniform(0, .014), g) for k, (o, g) in enumerate(((0, .75), (.045, .55), (.115, .85), (.165, .6), (.235, 1.0), (.275, .75)))], (nz(.55, 900, 3800) * adsr(.55, .1, .3), 0, .07)), .5, .15, 2600)
# ---- 気づかれた合図「テ・テン」：骨を打つような短い高音のあと、少しにごった高音が響く
@snd('alert', 2)
def _(i):
    f = [1568, 1480][i]; a = lambda f, d, dc: mode(d, [f, f * 2.01, f * 3.03, f * 5.1], dc, [1, .42, .22, .10]) * np.minimum(1, T(d) / .0015); g = f * 1.4983
    return rev(mix((a(f, .16, .035), 0, .8), (nz(.02, 2500, 9000) * env(.02, .0005, .004), 0, .35), (a(g, .95, .20), .105, 1.0), (a(g * 1.0595, .95, .13), .105, .34), (nz(.02, 2500, 9000) * env(.02, .0005, .004), .105, .4), (swp(.35, 92, 46) * env(.35, .002, .09), .105, .55)), .9, .28, 6000)
if __name__ == '__main__':
    w = sys.argv[1].split(',') if len(sys.argv) > 1 else list(S)
    for nm in w:
        fn, n, kw = S[nm]
        for i in range(n): R = np.random.default_rng(zlib.crc32(('%s%d' % (nm, i)).encode())); save('%s%s' % (nm, i if n > 1 else ''), fn(i), **kw)
    print(len(w), 'kinds', {k: S[k][1] for k in S})
