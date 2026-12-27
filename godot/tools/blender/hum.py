from sc import *
pi = math.pi; sin = math.sin; cos = math.cos; T2 = 2 * pi
def bones(leg=1.0, tor=1.0, arm=1.0, sh=1.0, hipw=1.0, extra=()):
    hz = .09 + .87 * leg; kz = .09 + .43 * leg; tz = lambda z: hz + (z - .96) * tor; s = {}
    s['hips'] = ((0, .01, hz), (0, .01, tz(1.08)), None); s['spine'] = ((0, .01, tz(1.08)), (0, .0, tz(1.28)), 'hips'); s['chest'] = ((0, 0, tz(1.28)), (0, .015, tz(1.50)), 'spine')
    s['neck'] = ((0, .015, tz(1.50)), (0, 0, tz(1.58)), 'chest'); s['head'] = ((0, 0, tz(1.58)), (0, -.01, tz(1.58) + .22), 'neck'); s['jaw'] = ((0, -.02, tz(1.58) + .05), (0, -.10, tz(1.58) + .0), 'head')
    for n, g in (('L', 1), ('R', -1)):
        sx = .185 * sh; a = V(g * sx, .01, tz(1.445)); e = a + V(g * .165, .015, -.265) * arm; w = e + V(g * .125, -.045, -.235) * arm; h = w + V(g * .045, -.02, -.10) * arm
        s['clav_' + n] = ((g * .03, .01, tz(1.46)), tuple(a), 'chest'); s['arm_' + n] = (tuple(a), tuple(e), 'clav_' + n); s['fore_' + n] = (tuple(e), tuple(w), 'arm_' + n); s['hand_' + n] = (tuple(w), tuple(h), 'fore_' + n)
        hx = g * .095 * hipw; s['thigh_' + n] = ((hx, .01, hz - .03), (hx * 1.1, -.01, kz), 'hips'); s['shin_' + n] = ((hx * 1.1, -.01, kz), (hx * 1.15, .025, .09), 'thigh_' + n); s['foot_' + n] = ((hx * 1.15, .025, .09), (hx * 1.25, -.13, .025), 'shin_' + n)
    for x in extra: s.update(x(s))
    return s
P_ = lambda B, b, e=0: np.array(B[b][e], np.float32)
def off(p, *d): return tuple(np.array(p, float) + np.array(d, float))

# ================================================= 体
def body(S, m='skin', bulk=1.0, gaunt=0.0, musc=.4, belly=0.0, arms=True, legs=True, fingers=True, d=None, nails='horn', hand=1.0, thick=1.0, ribs=None):
    B = S.B; b = bulk; g = gaunt; t = thick; hz = B['hips'][0][2]; tz = B['chest'][0][2]; nz = B['neck'][0][2]; ribs = g > .5 if ribs is None else ribs
    d = d or wrinkle(.004, 20); tw = nz - hz
    cz = tz + (nz - tz) * .42
    S.add(ell((0, .0, cz), (.165 * b * (1 - .05 * g), (.115 + .02 * musc) * b * (1 - .1 * g), .185 * (tw / .54))), m, 'chest', k=.03, d=d)
    S.add(ell((0, .012, (hz + tz) / 2 + .03), ((.125 - .045 * g) * b, (.095 - .04 * g) * b, .17 * (tw / .54))), m, 'spine', k=.07, d=d)
    S.add(ell((0, .012, hz - .0), ((.145 - .02 * g) * b, .105 * b * (1 - .1 * g), .115)), m, 'hips', k=.06, d=d)
    if belly: S.add(ell((0, -.05 - .04 * belly, (hz + tz) / 2), ((.15 + .035 * belly) * b, (.13 + .045 * belly) * b, .17 + .025 * belly)), m, 'spine', k=.06, d=d)
    if musc > .3:
        S.mir(lambda s: ell((s * .078 * b, -.075 * b, cz + .035), (.088 * b, .05 * b * (1 + musc * .4), .07), (0, 0, s * .15)), m, 'chest', k=.022, d=d)
        S.mir(lambda s: rcone((s * .03, .03, nz - .015), (s * .15 * b, .02, nz - .055), .038 * b, .045 * b), m, 'chest', k=.04, d=d)
        for i in range(3): S.mir(lambda s: ell((s * .036, -.085 * b, hz + .13 + i * .068), (.036, .022, .034)), m, 'spine', k=.018)
    if ribs:
        for i in range(6):
            z = cz + .085 - i * .037; rx = (.158 - abs(i - 2) * .006) * b; S.mir(lambda s: path([(s * rx * .55 * cos(a) ** 1 if False else s * rx * sin(a), -.118 * b * cos(a) * (1.02), z - .035 * (1 - a / 2.0) * 1.2) for a in np.linspace(.18, 2.3, 7)], [.0085 + .002 * g] * 7), m, 'chest', k=.012)
        S.add(rcone((0, -.122 * b, cz + .07), (0, -.112 * b, cz - .08), .014, .009), m, 'chest', k=.015)
        for i in range(8): S.add(ell((0, .098 * b - .01 * abs(i - 5), hz + .08 + i * .057), (.014, .02, .016)), m, 'spine' if i < 4 else 'chest', k=.015)
        S.mir(lambda s: rcone((s * .02, -.06, nz - .015), (s * .17 * b, -.01, nz - .045), .012, .012), m, 'chest', k=.014)
        S.mir(lambda s: ell((s * .10, -.06, hz + .045), (.045, .035, .035), (0, s * .5, 0)), m, 'hips', k=.03)
    S.add(rcone((0, .018, nz - .04), (0, .0, nz + .1), (.062 - .018 * g) * (1 + .3 * (b - 1)), (.052 - .014 * g) * (1 + .25 * (b - 1))), m, 'neck', k=.03, d=d)
    if arms:
        for n, s in (('L', 1), ('R', -1)):
            a, e, w, h = P_(B, 'arm_' + n), P_(B, 'fore_' + n), P_(B, 'hand_' + n), P_(B, 'hand_' + n, 1); q = b * t
            S.add(ell(a + V(0, 0, -.012), ((.062 - .016 * g) * q, (.06 - .016 * g) * q, .068 * q)), m, 'arm_' + n, k=.045, d=d)
            S.add(rcone(a, e, (.052 - .021 * g) * q, (.038 - .012 * g) * q), m, 'arm_' + n, k=.03, d=d)
            if musc > .3: S.add(ell((a * .55 + e * .45) + V(0, -.018, 0), (.043 * q, .046 * q, .085), (0, s * -.55, 0)), m, 'arm_' + n, k=.02, d=d)
            S.add(rcone(e, w, (.041 - .014 * g) * q, (.026 - .006 * g) * q), m, 'fore_' + n, k=.022, d=d)
            if g < .6: S.add(ell(e * .7 + w * .3, (.039 * q, .042 * q, .075), (0, s * -.45, 0)), m, 'fore_' + n, k=.02, d=d)
            if g > .4: S.add(ell(e, .034, None), m, 'fore_' + n, k=.012)
            hand_(S, B, n, s, m, hand, g, fingers, nails)
    if legs:
        for n, s in (('L', 1), ('R', -1)):
            a, k_, f, f2 = P_(B, 'thigh_' + n), P_(B, 'shin_' + n), P_(B, 'foot_' + n), P_(B, 'foot_' + n, 1); q = b * t
            S.add(rcone(a + V(0, 0, .0), k_, (.084 - .034 * g) * q, (.05 - .013 * g) * q), m, 'thigh_' + n, k=.03, d=d)
            if musc > .3: S.add(ell(a * .6 + k_ * .4 + V(s * .01, -.025, 0), (.062 * q, .055 * q, .13)), m, 'thigh_' + n, k=.03, d=d)
            S.add(ell(k_ + V(0, -.02, 0), (.043 * q * (1 - .15 * g), .045 * q * (1 - .1 * g), .05)), m, 'shin_' + n, k=.02, d=d)
            S.add(rcone(k_, f, (.048 - .015 * g) * q, (.03 - .006 * g) * q), m, 'shin_' + n, k=.022, d=d)
            if g < .7: S.add(ell(k_ * .7 + f * .3 + V(0, .03, 0), ((.044 - .012 * g) * q, (.045 - .015 * g) * q, .09)), m, 'shin_' + n, k=.025, d=d)
            S.add(rcone(f + V(0, .03, -.045), f2 + V(0, .02, .01), .036, .03), m, 'foot_' + n, k=.03, d=d)
            for i in range(4): S.add(rcone(f2 + V((i - 1.5) * .021, .03, .008), f2 + V((i - 1.5) * .027, -.025 + abs(i - 1.2) * .008, -.005), .0145, .011), m, 'foot_' + n, k=.01)
def hand_(S, B, n, s, m, sc=1.0, g=0.0, fingers=True, nails='horn', grip=None):
    w, h = P_(B, 'hand_' + n), P_(B, 'hand_' + n, 1); u = (h - w) / np.linalg.norm(h - w); bn = 'hand_' + n; grip = S.__dict__.get('grip', {}).get(n, False) if grip is None else grip
    c = w + u * .045 * sc; S.add(ell(c, (.02 * sc, .036 * sc, .045 * sc), (0, -s * .42, 0)), m, bn, k=.02)
    if not fingers: return
    for i in range(4):
        y = (-.027 + i * .018) * sc; a = c + u * .034 * sc + V(0, y, 0)
        if grip:
            b1 = a + V(-s * .022, 0, -.022) * sc; b2 = b1 + V(-s * .034, 0, .012) * sc; S.add(path([a, b1, b2], [.0105 * sc] * 3), m, bn, k=.006)
        else:
            L = (.05 + (.012 if i in (1, 2) else 0)) * sc * (1 + .45 * g); b1 = a + u * L * .55 + V(-s * .005, y * .25, 0); b2 = b1 + u * L * .5 + V(-s * .022, y * .1, 0) * sc
            S.add(path([a, b1, b2], [.011 * sc, .0095 * sc, .0075 * sc]), m, bn, k=.007)
            if g > .3: S.add(rcone(b2, b2 + u * .03 * sc + V(-s * .014, 0, 0), .0065 * sc, .001), nails, bn, k=.003)
    a = c + V(0, -.03 * sc, .012); b1 = a + V(-s * .012, -.03, -.03) * sc; S.add(path([a, b1, b1 + V(-s * .012, -.004, -.026) * sc], [.0125 * sc, .0105 * sc, .008 * sc]), m, bn, k=.008)

# ================================================= 頭
def _hc(S): h = P_(S.B, 'head'); return h + V(0, -.012, .095 * getattr(S, 'hs', 1.0))
def teeth_row(S, c, w, y, n=7, up=True, size=.011, bone='head', mat='teeth', jag=.5):
    for i in range(n):
        a = (i - (n - 1) / 2) / ((n - 1) / 2) if n > 1 else 0; x = a * w; yy = y + abs(a) ** 2 * w * .55; L = size * (1.5 + jag * RNG.random() * 1.6) * (1.5 if jag > .6 and abs(abs(a) - .55) < .14 else 1)
        z = c[2]; S.add(rcone((c[0] + x, c[1] + yy, z), (c[0] + x * .96, c[1] + yy - .003, z + (-L if up else L)), size * .62, size * (.12 if jag > .4 else .45)), mat, bone, k=.002)
def skull(S, m='bone', sc=1.0, jaw=.0, eye='glow', horns=None, teeth=True, eyes=.014):
    c = _hc(S); f = lambda x, y, z: tuple(c + V(x, y, z) * sc); r = lambda *a: tuple(np.array(a) * sc)
    S.add(ell(f(0, .012, .035), r(.078, .098, .085)), m, 'head', k=.02, d=wrinkle(.002, 30)); S.add(ell(f(0, -.045, -.01), r(.058, .05, .062)), m, 'head', k=.025)
    S.mir(lambda s: ell(f(s * .05, -.062, -.018), r(.024, .026, .017)), m, 'head', k=.015); S.mir(lambda s: path([f(s * .058, -.055, -.018), f(s * .078, 0, -.012)], [.009 * sc, .008 * sc]), m, 'head', k=.008)
    S.mir(lambda s: path([f(s * .012, -.093, .028), f(s * .042, -.092, .035), f(s * .066, -.07, .022)], [.011 * sc, .013 * sc, .009 * sc]), m, 'head', k=.012)
    S.add(ell(f(0, -.068, -.052), r(.036, .032, .022)), m, 'head', k=.015)
    S.mir(lambda s: ell(f(s * .032, -.095, .005), r(.0225, .036, .02), (0, s * .2, 0)), 'dark', 'head', k=.006, sub=True); S.add(ell(f(0, -.102, -.027), r(.0105, .022, .017)), 'dark', 'head', k=.004, sub=True)
    if eye: S.mir(lambda s: ell(f(s * .032, -.076, .004), eyes * sc), eye, 'head', k=.001)
    jz = -.088 - .035 * jaw
    S.mir(lambda s: path([f(s * .062, .0, -.028), f(s * .056, -.012, jz + .012), f(s * .028, -.075, jz), f(0, -.086, jz)], [.013 * sc, .014 * sc, .015 * sc, .016 * sc]), m, 'jaw', k=.01)
    if teeth: teeth_row(S, f(0, 0, -.064), .034 * sc, -.092 * sc, 8, True, .0085 * sc, mat=m if m == 'bone' else 'teeth', jag=.1); teeth_row(S, f(0, 0, jz + .012), .031 * sc, -.090 * sc, 8, False, .0085 * sc, 'jaw', mat=m if m == 'bone' else 'teeth', jag=.1)
    if horns: horn(S, horns, sc)
def horn(S, kind=1, sc=1.0, mat='horn'):
    c = _hc(S); f = lambda x, y, z: tuple(c + V(x, y, z) * sc)
    K = {1: ([(.05, -.03, .075), (.10, -.04, .13), (.12, -.07, .20), (.105, -.12, .25)], [.024, .021, .013, .002]), 2: ([(.055, -.01, .07), (.13, .02, .11), (.17, .05, .05), (.145, .01, -.03), (.13, -.06, -.045)], [.03, .03, .024, .014, .002]),
         3: ([(.05, -.03, .08), (.13, .0, .15), (.20, .03, .27), (.20, -.02, .40)], [.032, .028, .018, .002]), 4: ([(.03, -.05, .085), (.04, -.09, .13), (.045, -.13, .15)], [.014, .01, .001])}[kind]
    S.mir(lambda s: path([f(s * x, y, z) for x, y, z in K[0]], [r * sc for r in K[1]]), mat, 'head', k=.012, d=lambda p: .0035 * np.sin(p[..., 2] * 260))
def rotface(S, m='rot', sc=1.0, jaw=.6, eye='glow', hair=0, gore=True, brow=1.0, nose=False, ear=True, eyes=.012):
    """腐った顔：落ちくぼんだ眼窩・裂けた口・むき出しの歯"""
    c = _hc(S); f = lambda x, y, z: tuple(c + V(x, y, z) * sc); r = lambda *a: tuple(np.array(a) * sc); d = wrinkle(.0045, 26)
    S.add(ell(f(0, .012, .03), r(.079, .098, .092)), m, 'head', k=.02, d=d); S.add(ell(f(0, -.042, -.02), r(.060, .052, .068)), m, 'head', k=.03, d=d)
    S.mir(lambda s: ell(f(s * .052, -.058, -.018), r(.025, .028, .018)), m, 'head', k=.018); S.mir(lambda s: path([f(s * .008, -.096, .036), f(s * .036, -.1, .046), f(s * .068, -.07, .03)], [.012 * brow * sc, .015 * brow * sc, .01 * sc]), m, 'head', k=.014)
    if ear: S.mir(lambda s: ell(f(s * .081, .012, -.002), r(.009, .022, .032), (0, 0, s * .4)), m, 'head', k=.01)
    if nose: S.add(path([f(0, -.095, .02), f(0, -.12, -.022), f(0, -.1, -.03)], [.01 * sc, .016 * sc, .012 * sc]), m, 'head', k=.014)
    else: S.add(ell(f(0, -.1, -.022), r(.011, .02, .018)), 'dark', 'head', k=.006, sub=True)
    S.mir(lambda s: ell(f(s * .032, -.1, .006), r(.021, .034, .018), (0, s * .25, 0)), 'dark', 'head', k=.01, sub=True)
    if eye: S.mir(lambda s: ell(f(s * .032, -.08, .005), eyes * sc), eye, 'head', k=.001)
    jz = -.095 - .05 * jaw
    S.add(ell(f(0, -.095, (-.055 + jz) / 2 - .002), r(.036, .05, .012 + .026 * jaw)), 'dark', 'head', k=.006, sub=True)
    S.mir(lambda s: path([f(s * .064, -.0, -.03), f(s * .056, -.02, jz + .01), f(s * .026, -.078, jz), f(0, -.086, jz)], [.014 * sc, .016 * sc, .016 * sc, .017 * sc]), m, 'jaw', k=.014, d=d)
    if gore: S.mir(lambda s: path([f(s * .047, -.066, -.045), f(s * .045, -.064, jz + .015)], [.006 * sc, .005 * sc]), 'flesh', 'jaw', k=.006); S.add(ell(f(0, -.05, jz + .012), r(.022, .035, .01)), 'flesh', 'jaw', k=.005)
    teeth_row(S, f(0, 0, -.054), .034 * sc, -.090 * sc, 8, True, .010 * sc, jag=.6); teeth_row(S, f(0, 0, jz + .012), .030 * sc, -.090 * sc, 7, False, .010 * sc, 'jaw', jag=.6)
    if hair: strands(S, hair, sc)
def strands(S, n=14, sc=1.0, L=.2, mat='hair', front=False, cap=False):
    c = _hc(S); f = lambda x, y, z: tuple(c + V(x, y, z) * sc)
    if cap: S.add(ell(f(0, .022, .048), (.086 * sc, .1 * sc, .088 * sc)), mat, 'head', k=.01, d=fur(.012, 26, (0, .2, -1)))
    for i in range(n):
        a = (i + .5) / n * (T2 if front else 1.45 * pi) + (0 if front else -.23 * pi); x, y = cos(a) * .082, sin(a) * .095 + .012; l = L * (.7 + .6 * RNG.random())
        S.add(path([f(x * .55, y * .55, .1), f(x * 1.05, y * 1.05, .02), f(x * 1.15, y * 1.12 + .01, -.05 - l * .4), f(x * (1.05 + .3 * RNG.random()), y * 1.1 + .01, -.06 - l)], [.018 * sc, .017 * sc, .013 * sc, .002]), mat, 'head', k=.014)
def face(S, m='skin', sc=1.0, hair=None, beard=0, eye='glow', stern=1.0, fem=False):
    c = _hc(S); f = lambda x, y, z: tuple(c + V(x, y, z) * sc); r = lambda *a: tuple(np.array(a) * sc)
    S.add(ell(f(0, .014, .03), r(.077, .097, .09)), m, 'head', k=.02); S.add(ell(f(0, -.04, -.028), r(.056 - .006 * fem, .052, .068)), m, 'head', k=.03); S.add(ell(f(0, -.072, -.088), r(.024 - .006 * fem, .022, .018)), m, 'jaw', k=.028)
    S.mir(lambda s: rcone(f(s * .058, 0, -.04), f(s * .024, -.07, -.09), .02 * sc, .016 * sc), m, 'jaw', k=.02); S.mir(lambda s: ell(f(s * .046, -.066, -.022), r(.022, .02, .015)), m, 'head', k=.02)
    S.mir(lambda s: rcone(f(s * .012, -.094, .026), f(s * .056, -.076, .03 + .004 * stern), .0095 * sc, .008 * sc), m, 'head', k=.014); S.add(path([f(0, -.092, .02), f(0, -.116, -.026)], [.0085 * sc, .013 * sc]), m, 'head', k=.013); S.mir(lambda s: ell(f(s * .011, -.106, -.029), r(.0085, .01, .008)), m, 'head', k=.008)
    S.mir(lambda s: ell(f(s * .031, -.098, .006), r(.019, .02, .0125)), m, 'head', k=.012, sub=True); S.mir(lambda s: ell(f(s * .031, -.083, .006), .0135 * sc), 'dark' if eye is None else eye, 'head', k=.001)
    S.add(ell(f(0, -.099, -.058), r(.022, .012, .0045)), 'flesh', 'head', k=.005); S.add(ell(f(0, -.098, -.068), r(.018, .012, .006)), 'flesh', 'jaw', k=.006); S.mir(lambda s: ell(f(s * .078, .014, -.005), r(.009, .02, .03), (0, 0, s * .4)), m, 'head', k=.008)
    if hair == 'short': S.add(ell(f(0, .026, .05), r(.085, .098, .086)), 'hair', 'head', k=.008, d=fur(.012, 24, (0, .6, -1)))
    elif hair == 'long': strands(S, 16, sc, .24, cap=True)
    if beard: S.add(ell(f(0, -.07, -.10 - .03 * beard), r(.048, .038, .05 + .05 * beard)), 'hair', 'jaw', k=.012, d=fur(.014, 26, (0, 0, 1))); S.mir(lambda s: rcone(f(s * .004, -.108, -.045), f(s * .05, -.08, -.07), .009 * sc, .008 * sc), 'hair', 'jaw', k=.008)
def hood(S, mat='cloth', sc=1.0, eye='glow', void=True, deep=1.0, peak=0.0, eyes=.013):
    c = _hc(S); f = lambda x, y, z: tuple(c + V(x, y, z) * sc); r = lambda *a: tuple(np.array(a) * sc); d = lambda p: .006 * np.sin(p[..., 1] * 60 + fbm(p, 9, 2) * 7)
    S.add(ell(f(0, .018, .03), r(.112, .135, .13)), mat, 'head', k=.03, d=d); S.add(path([f(0, .05, .11), f(0, .12, .13 + .05 * peak), f(0, .19 + .05 * peak, .08 + .08 * peak)], [.07 * sc, .045 * sc, .012 * sc]), mat, 'head', k=.05, d=d)
    nz = P_(S.B, 'neck')[2]; S.add(rcone(f(0, .02, -.06), (0, .015, nz - .03), .1 * sc, .15), mat, 'neck', k=.05, d=d); S.add(torus(f(0, -.085, .005), .078 * sc, .017 * sc, (1.42, 0, 0), (1, 1.32, 1)), mat, 'head', k=.02, d=d)
    if void: S.add(ell(f(0, -.10, -.005), r(.07, .125 * deep, .097)), 'dark', 'head', k=.008, sub=True)
    if eye: S.mir(lambda s: ell(f(s * .028, -.055, .008), r(eyes * 1.25, eyes, eyes * .75), (0, s * .3, 0)), eye, 'head', k=.001)
def helm(S, kind='great', mat='steel', sc=1.0, eye='glow', horns=None, plume=None):
    c = _hc(S); f = lambda x, y, z: tuple(c + V(x, y, z) * sc); r = lambda *a: tuple(np.array(a) * sc); d = lumpy(.003, 14)
    if kind == 'great':
        S.add(ell(f(0, .008, .03), r(.098, .118, .112)), mat, 'head', k=.01, d=d); S.add(rcone(f(0, -.004, .03), f(0, -.004, -.085), .104 * sc, .098 * sc), mat, 'head', k=.02, d=d); S.add(rcone(f(0, -.10, .10), f(0, -.112, -.12), .014 * sc, .018 * sc), mat, 'head', k=.02)
        S.add(rbox(f(0, -.11, .012), r(.066, .05, .0085), .004), 'dark', 'head', k=.003, sub=True); S.mir(lambda s: ell(f(s * .032, -.093, .012), r(.021, .014, .010)), eye, 'head', k=.001)
        for i in range(4): S.mir(lambda s: ell(f(s * (.03 + .012 * (i % 2)), -.108, -.035 - i * .017), r(.0055, .03, .0055)), 'dark', 'head', k=.002, sub=True)
        S.add(torus(f(0, -.004, -.088), .098 * sc, .011 * sc), mat, 'head', k=.006)
    elif kind == 'barb':
        S.add(ell(f(0, .012, .03), r(.099, .118, .118)), mat, 'head', k=.01, d=d); S.add(rcone(f(0, .012, .0), f(0, .03, -.09), .1 * sc, .105 * sc), mat, 'head', k=.03, d=d); S.add(torus(f(0, -.07, -.03), .062 * sc, .012 * sc, (1.45, 0, 0), (.95, 1.35, 1)), mat, 'head', k=.012)
        S.add(rbox(f(0, -.1, .004), r(.056, .08, .02), .012), 'dark', 'head', k=.004, sub=True); S.add(rbox(f(0, -.1, -.055), r(.019, .08, .06), .01), 'dark', 'head', k=.004, sub=True); S.mir(lambda s: ell(f(s * .03, -.062, .006), r(.017, .01, .009), (0, s * .3, 0)), eye, 'head', k=.001)
        S.add(path([f(0, -.115, .05), f(0, -.08, .135), f(0, .03, .165), f(0, .12, .10)], [.01 * sc, .014 * sc, .016 * sc, .01 * sc]), mat, 'head', k=.015)
    elif kind == 'crown':
        S.add(torus(f(0, .008, .062), .088 * sc, .012 * sc, None, (1, 1.18, 1)), 'gold', 'head', k=.004)
        for i in range(9): a = i / 9 * T2 - pi / 2; S.add(rcone(f(cos(a) * .088, sin(a) * .104 + .008, .06), f(cos(a) * .108, sin(a) * .126 + .008, .15 + .05 * (i % 2 == 0)), .013 * sc, .002), 'gold', 'head', k=.004)
    if horns: horn(S, horns, sc)
    if plume: S.add(path([f(0, -.03, .15), f(0, .05, .22), f(0, .16, .18), f(0, .22, .04), f(0, .22, -.08)], [.02, .035, .04, .032, .006]), plume, 'head', k=.02, d=fur(.02, 24))
def mask(S, kind='plague', sc=1.0, eye='glow', mat='leather'):
    c = _hc(S); f = lambda x, y, z: tuple(c + V(x, y, z) * sc); r = lambda *a: tuple(np.array(a) * sc)
    if kind == 'plague':
        S.add(ell(f(0, .0, .015), r(.088, .108, .11)), mat, 'head', k=.02, d=wrinkle(.003, 24)); S.add(path([f(0, -.07, -.01), f(0, -.16, -.03), f(0, -.25, -.085), f(0, -.29, -.13)], [.05 * sc, .037 * sc, .02 * sc, .004]), mat, 'head', k=.03, d=wrinkle(.003, 24))
        S.mir(lambda s: torus(f(s * .04, -.088, .022), .021 * sc, .008 * sc, (1.35, 0, s * .4)), 'iron', 'head', k=.004); S.mir(lambda s: ell(f(s * .04, -.088, .022), .0175 * sc), eye, 'head', k=.001)
        S.add(rcone(f(0, .008, .085), f(0, .008, .098), .19 * sc, .185 * sc), 'cloth', 'head', k=.004) if False else S.add(ell(f(0, .01, .085), r(.2, .205, .017)), 'cloth', 'head', k=.012, d=lumpy(.008, 7)); S.add(rcone(f(0, .012, .09), f(0, .03, .2), .098 * sc, .078 * sc), 'cloth', 'head', k=.02, d=lumpy(.006, 7))
    elif kind == 'sack':
        S.add(ell(f(0, .005, .015), r(.102, .12, .13)), mat, 'head', k=.03, d=wrinkle(.007, 14)); S.add(rcone(f(0, .01, -.05), f(0, .015, -.14), .09 * sc, .12 * sc), mat, 'neck', k=.03, d=wrinkle(.007, 14)); S.add(torus(f(0, .012, -.105), .094 * sc, .012 * sc), 'wood', 'neck', k=.004)
        S.mir(lambda s: ell(f(s * .036, -.118, .018), r(.018, .03, .013), (0, s * .35, 0)), 'dark', 'head', k=.004, sub=True); S.mir(lambda s: ell(f(s * .036, -.098, .018), .0125 * sc), eye, 'head', k=.001)
        for i in range(7): S.add(rcone(f(-.045 + i * .015, -.118, -.03 - .012 * (i % 2)), f(-.04 + i * .015, -.116, -.052 + .012 * (i % 2)), .0035, .0035), 'dark', 'head', k=.002)
    elif kind == 'doll':
        S.add(ell(f(0, .008, .025), r(.095, .108, .108)), 'pale', 'head', k=.02); S.add(ell(f(0, -.05, -.03), r(.07, .055, .06)), 'pale', 'head', k=.03); S.mir(lambda s: ell(f(s * .036, -.108, .012), r(.024, .025, .026)), 'dark', 'head', k=.003, sub=True); S.mir(lambda s: ell(f(s * .036, -.09, .012), .011 * sc), eye, 'head', k=.001)
        S.add(path([f(-.05, -.088, -.03), f(-.03, -.104, -.052), f(0, -.108, -.058), f(.03, -.104, -.052), f(.05, -.088, -.03)], [.0045] * 5), 'dark', 'head', k=.001); 
        for i in range(9): x = -.044 + i * .011; S.add(rcone(f(x, -.104 + abs(x) * .35, -.036 - .018 * (1 - (x / .05) ** 2)), f(x, -.104 + abs(x) * .35, -.058 - .012 * (1 - (x / .05) ** 2)), .0022, .0022), 'dark', 'head', k=.001)
        S.add(path([f(.03, -.1, .07), f(.05, -.095, .045), f(.045, -.1, .03), f(.065, -.08, .01)], [.003] * 4), 'dark', 'head', k=.001)
    elif kind == 'blank':   # 顔なし：のっぺりした顔に縦に裂けた口
        S.add(ell(f(0, .0, .03), r(.078, .098, .118)), 'pale', 'head', k=.03, d=lumpy(.004, 10)); S.add(ell(f(0, -.035, -.045), r(.06, .055, .075)), 'pale', 'head', k=.04)
        S.add(ell(f(0, -.105, -.02), r(.017, .06, .085)), 'dark', 'head', k=.012, sub=True)
        for i in range(9): S.mir(lambda s: rcone(f(s * .02, -.09, .05 - i * .017), f(s * .001, -.1, .046 - i * .017), .006 * sc, .001), 'teeth', 'head', k=.002)
        S.mir(lambda s: ell(f(s * .036, -.09, .035), r(.02, .012, .013)), 'pale', 'head', k=.02, sub=True)

# ================================================= 鎧・服
def leg_w(S, z0):   # ローブの裾は両脚に連動
    B = S.B; hz = B['hips'][0][2]; kz = B['shin_L'][0][2]
    def w(v):
        t = np.clip((hz - .02 - v[:, 2]) / (hz - kz), 0, 1) * .8; s = 1 / (1 + np.exp(-v[:, 0] * 28)); k = np.clip((kz + .05 - v[:, 2]) / .4, 0, 1) * .55
        return {'hips': 1 - t, 'thigh_L': t * s * (1 - k), 'thigh_R': t * (1 - s) * (1 - k), 'shin_L': t * s * k, 'shin_R': t * (1 - s) * k}
    return w
def robe(S, mat='cloth', r=.27, z1=.03, folds=9, rag=.12, sleeves=True, bulk=1.0, belt='leather', over=None, seed=0, amp=.022):
    B = S.B; hz = B['hips'][0][2]; nz = B['neck'][0][2]; b = bulk; tz = B['chest'][0][2]; d = lambda p: .007 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 9 + fbm(p, 6, 2) * 6)
    S.add(ell((0, .0, tz + .09), (.19 * b, .145 * b, .22)), mat, 'chest', k=.05, d=d); S.add(rcone((0, .008, tz + .05), (0, .01, hz), .15 * b, .14 * b), mat, 'spine', k=.05, d=d)
    S.add(skirt(hz + .06, z1, .145 * b, r * b, folds, amp, rag, seed, dy=.012), mat, 'hips', k=.03, w=leg_w(S, hz))
    if over: S.add(rbox((0, -.142 * b, tz + .02), (.055, .016, .17), .008), over, 'chest', k=.01); S.add(disp(rbox((0, -.165 * b, hz - .16), (.06, .014, .24), .008), lambda p: .012 * np.sin(p[..., 0] * 60)), over, 'hips', k=.01, w=leg_w(S, hz))
    if belt: S.add(torus((0, .008, hz + .075), .145 * b, .018, None, (1, .92, 1.4)), belt, 'hips', k=.006); S.add(ell((0, -.14 * b, hz + .075), (.03, .018, .034)), 'gold' if belt == 'gold' else 'iron', 'hips', k=.004)
    if sleeves:
        for n, s in (('L', 1), ('R', -1)):
            a, e, w = P_(B, 'arm_' + n), P_(B, 'fore_' + n), P_(B, 'hand_' + n); dd = lambda p: .006 * np.sin(p[..., 2] * 70 + fbm(p, 8, 2) * 7)
            S.add(rcone(a, e, .07 * b, .062), mat, 'arm_' + n, k=.04, d=dd); S.add(rcone(e, w + (w - e) * .12, .06, .088), mat, 'fore_' + n, k=.03, d=dd); S.add(path([w * .8 + e * .2 + V(0, .02, -.05), w + V(0, .045, -.13), w + V(0, .05, -.21)], [.065, .045, .006]), mat, 'fore_' + n, k=.04, d=dd)
            u = (w - e) / np.linalg.norm(w - e); S.add(rcone(w + u * .012, w + u * .09, .055, .075), 'dark', 'fore_' + n, k=.006, sub=True)
def rags(S, mat='cloth', z1=.42, r=.2, rag=.3, seed=0, folds=7, shirt=False, bulk=1.0):
    hz = S.B['hips'][0][2]; b = bulk; S.add(skirt(hz + .07, z1, .142 * b, r * b, folds, .02, rag, seed, dy=.01), mat, 'hips', k=.015, w=leg_w(S, hz)); S.add(torus((0, .01, hz + .06), .138 * b, .016, None, (1, .85, 1)), 'leather', 'hips', k=.006)
    if shirt:
        tz = S.B['chest'][0][2]; dd = lambda p: .008 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 8 + fbm(p, 6, 2) * 7) + .02 * (fbm(p + seed, 7, 3) - .55); S.add(ell((0, .0, tz + .09), (.18 * b, .135 * b, .205)), mat, 'chest', k=.02, d=dd); S.add(rcone((0, .008, tz + .02), (0, .01, hz), .14 * b, .142 * b), mat, 'spine', k=.03, d=dd)
        S.mir(lambda s: rcone(P_(S.B, 'arm_L') * V(s, 1, 1), P_(S.B, 'arm_L') * V(s, 1, 1) * .55 + P_(S.B, 'fore_L') * V(s, 1, 1) * .45, .068 * b, .072 * b), mat, 'arm_#', k=.03, d=dd)
def strips(S, n=8, mat='cloth', z0=None, L=.35, seed=0, r=.15):   # 垂れ下がる布切れ
    hz = S.B['hips'][0][2]; z0 = z0 or hz + .05; R = np.random.default_rng(seed + 5)
    for i in range(n):
        a = i / n * T2 + R.random() * .5; l = L * (.5 + R.random()); x, y = cos(a) * r, sin(a) * r * .8; S.add(path([(x, y, z0), (x * 1.12, y * 1.12, z0 - l * .5), (x * 1.18 + R.random() * .03, y * 1.2, z0 - l)], [.026, .02, .004]), mat, 'hips', k=.014, w=leg_w(S, hz))
def plate(S, mat='steel', b=1.0, spikes=0, pauld=1.0, trim='gold', skull_=False, arms=True, legs=True, tasset=True, mail='iron'):
    B = S.B; hz = B['hips'][0][2]; nz = B['neck'][0][2]; tz = B['chest'][0][2]; d = lumpy(.004, 11); cz = tz + (nz - tz) * .42
    S.add(ell((0, .0, cz), (.188 * b, .146 * b, .185)), mat, 'chest', k=.012, d=d); S.add(path([(0, -.135 * b, cz + .12), (0, -.158 * b, cz), (0, -.13 * b, cz - .14)], [.02, .03, .014]), mat, 'chest', k=.035)
    S.add(torus((0, .006, nz - .012), .088 * b, .02, None, (1.05, 1, 1.3)), mat, 'chest', k=.008); S.add(rcone((0, .008, tz), (0, .01, hz + .06), .146 * b, .138 * b), mail, 'spine', k=.012)
    for i in range(3): S.add(torus((0, .006, tz - .015 - i * .05), (.148 - .004 * i) * b, .02, None, (1.02, .84, 1.35)), mat, 'spine', k=.006)
    S.add(torus((0, .01, hz + .055), .15 * b, .021, None, (1, .84, 1.2)), 'leather', 'hips', k=.005); 
    if tasset:
        for i, a in enumerate((-2.25, -1.57, -.89, .5, 1.57, 2.64)):
            x, y = cos(a) * .16 * b, sin(a) * .135 * b; S.add(rbox((x * 1.06, y * 1.06, hz - .055), (.06, .012, .105), .01, (sin(a) * .16, cos(a) * .16, a + pi / 2)), mat, 'hips', k=.006, d=d, w=leg_w(S, hz))
    if skull_: skull_ornament(S, (0, -.16 * b, hz + .055), .55, 'hips')
    for n, s in (('L', 1), ('R', -1)):
        a, e, w = P_(B, 'arm_' + n), P_(B, 'fore_' + n), P_(B, 'hand_' + n); p = pauld * b
        for i in range(3): S.add(ell(a + V(s * (.012 + .022 * i), 0, .035 - .043 * i) * p, ((.09 - .006 * i) * p, (.092 - .006 * i) * p, .048 * p), (0, s * .55, 0)), mat, 'arm_' + n, k=.004, d=d)
        if trim: S.add(torus(a + V(s * .062, 0, -.065) * p, .078 * p, .008, (0, s * .95, 0)), trim, 'arm_' + n, k=.003)
        for i in range(spikes): q = a + V(s * (.0 + .045 * i), 0, .075 - .025 * i) * p; S.add(rcone(q, q + V(s * (.04 + .03 * i), (i - 1) * .02, .12 - .02 * i) * p, .022 * p, .001), 'iron' if mat != 'iron' else 'steel', 'arm_' + n, k=.006)
        if arms:
            S.add(rcone(a * .65 + e * .35, e, .052 * b, .046 * b), mat, 'arm_' + n, k=.008, d=d); S.add(ell(e + V(s * .012, .012, 0), .052 * b), mat, 'fore_' + n, k=.008); S.add(rcone(e + V(s * .028, .03, 0), e + V(s * .07, .06, .02), .018, .002), mat, 'fore_' + n, k=.01) if spikes else None
            S.add(rcone(e * .8 + w * .2, w, .05 * b, .042 * b), mat, 'fore_' + n, k=.006, d=d); S.add(torus(w * .96 + e * .04, .043 * b, .011, (0, -s * .5, 0)), mat, 'fore_' + n, k=.004); S.add(ell(w + V(s * .024, -.008, -.045), (.026, .043, .05), (0, -s * .42, 0)), mat, 'hand_' + n, k=.008)
        if legs: greaves(S, mat, n, s, b, d, spikes)
def greaves(S, mat, n, s, b=1.0, d=None, spikes=0):
    B = S.B; h, k_, f, f2 = P_(B, 'thigh_' + n), P_(B, 'shin_' + n), P_(B, 'foot_' + n), P_(B, 'foot_' + n, 1); d = d or lumpy(.004, 11)
    S.add(rcone(h * .72 + k_ * .28, k_ + V(0, 0, .05), .086 * b, .064 * b), mat, 'thigh_' + n, k=.008, d=d); S.add(ell(k_ + V(0, -.028, 0), (.058 * b, .056, .062)), mat, 'shin_' + n, k=.006); S.add(rcone(k_ + V(0, -.07, 0), k_ + V(0, -.13, .02), .022, .002), mat, 'shin_' + n, k=.012) if spikes else None
    S.add(rcone(k_ + V(0, 0, -.045), f + V(0, 0, .02), .063 * b, .047 * b), mat, 'shin_' + n, k=.008, d=d); S.add(rcone(k_ + V(0, -.05, -.05), f + V(0, -.04, .03), .02, .014), mat, 'shin_' + n, k=.02)
    S.add(rcone(f + V(0, .03, -.045), f2 + V(0, .0, .018), .05, .042), mat, 'foot_' + n, k=.02, d=d); S.add(rcone(f2 + V(0, .02, .015), f2 + V(0, -.05, .0), .036, .012), mat, 'foot_' + n, k=.012)
def boots(S, mat='leather', b=1.0, top=.75):
    for n in 'LR':
        B = S.B; k_, f, f2 = P_(B, 'shin_' + n), P_(B, 'foot_' + n), P_(B, 'foot_' + n, 1); a = k_ * top + f * (1 - top); S.add(rcone(a, f, .062 * b, .047 * b), mat, 'shin_' + n, k=.01, d=wrinkle(.006, 13)); S.add(torus(a, .06 * b, .012), mat, 'shin_' + n, k=.006); S.add(rcone(f + V(0, .025, -.045), f2 + V(0, .0, .015), .046, .042), mat, 'foot_' + n, k=.03, d=wrinkle(.005, 14))
def pants(S, mat='cloth', b=1.0):
    hz = S.B['hips'][0][2]; dd = lambda p: .007 * np.sin(p[..., 2] * 45 + fbm(p, 7, 2) * 8); S.add(ell((0, .012, hz), (.152 * b, .115 * b, .1)), mat, 'hips', k=.02, d=dd)
    for n in 'LR': a, k_, f = P_(S.B, 'thigh_' + n), P_(S.B, 'shin_' + n), P_(S.B, 'foot_' + n); S.add(rcone(a, k_, .092 * b, .062 * b), mat, 'thigh_' + n, k=.03, d=dd); S.add(rcone(k_, f * .8 + k_ * .2, .06 * b, .046 * b), mat, 'shin_' + n, k=.02, d=dd)
def jerkin(S, mat='leather', b=1.0, studs=True, pads=True, bracers=True):
    B = S.B; hz = B['hips'][0][2]; tz = B['chest'][0][2]; d = wrinkle(.004, 16); S.add(ell((0, .0, tz + .09), (.178 * b, .134 * b, .19)), mat, 'chest', k=.012, d=d); S.add(rcone((0, .008, tz + .02), (0, .01, hz - .02), .136 * b, .142 * b), mat, 'spine', k=.03, d=d); S.add(skirt(hz + .03, hz - .16, .148 * b, .175 * b, 6, .01, .04, 2, dy=.01), mat, 'hips', k=.01, w=leg_w(S, hz))
    S.add(rcone((.13 * b, -.09, tz + .2), (-.12 * b, -.115, hz + .1), .014, .014), 'wood', 'chest', k=.003); S.add(torus((0, .01, hz + .06), .147 * b, .018, None, (1, .86, 1.2)), 'wood', 'hips', k=.004); S.add(rbox((0, -.135 * b, hz + .06), (.026, .014, .026), .005), 'iron', 'hips', k=.003)
    if pads: S.mir(lambda s: ell(P_(B, 'arm_L') * V(s, 1, 1) + V(s * .012, 0, .012), (.075 * b, .078 * b, .055 * b), (0, s * .6, 0)), mat, 'arm_#', k=.006, d=d)
    if bracers: S.mir(lambda s: rcone((P_(B, 'fore_L') * .75 + P_(B, 'hand_L') * .25) * V(s, 1, 1), P_(B, 'hand_L') * V(s, 1, 1), .047 * b, .036 * b), mat, 'fore_#', k=.005, d=d)
def cape(S, mat='cloth2', w0=.17, w1=.34, L=1.2, seed=0, rag=.18, collar=None, out=.13):
    B = S.B; nz = B['neck'][0][2]; hz = B['hips'][0][2]; g = shell(nz - .02, w0, w1, L, .15, .022, rag, .017, seed, .06, 5, out)
    def w(v):
        t = np.clip((nz - .1 - v[:, 2]) / (nz - hz), 0, 2); a = np.clip(1 - t, 0, 1); c1 = np.clip(1 - np.abs(t - .7) / .7, 0, 1); c2 = np.clip(t - .7, 0, 1) / .7; return {'chest': a, 'cape1': c1, 'cape2': np.clip(c2, 0, 1)}
    S.add(g, mat, 'chest', k=.01, w=w, tau=.01); S.add(path([(-.17, .06, nz - .03), (-.09, .115, nz + .005), (.09, .115, nz + .005), (.17, .06, nz - .03)], [.035, .04, .04, .035]), collar or mat, 'chest', k=.03, d=fur(.02, 20) if collar == 'fur' else None)
def cape_bones(s): nz = s['neck'][0][2]; return {'cape1': ((0, .12, nz - .05), (0, .18, nz - .55), 'chest'), 'cape2': ((0, .18, nz - .55), (0, .25, nz - 1.15), 'cape1')}
def skull_ornament(S, c, sc, bone):
    c = V(*c); f = lambda x, y, z: tuple(c + V(x, y, z) * sc); S.add(ell(f(0, .0, .015), np.array((.05, .045, .052)) * sc), 'bone', bone, k=.006); S.add(rcone(f(0, -.015, -.02), f(0, -.02, -.045), .03 * sc, .022 * sc), 'bone', bone, k=.01); S.mir(lambda s: ell(f(s * .02, -.045, .008), np.array((.014, .02, .014)) * sc), 'dark', bone, k=.002, sub=True)
def chains(S, pts, mat='iron', bone='chest', r=.02, th=.006):
    P = np.array(pts, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; n = max(2, int(L[-1] / (r * 1.45)))
    for i in range(n): t = (i + .5) / n * L[-1]; c = [np.interp(t, L, P[:, k]) for k in range(3)]; j = min(len(P) - 2, max(0, np.searchsorted(L, t) - 1)); d = Vector(P[j + 1] - P[j]).normalized(); q = d.to_track_quat('X', 'Z').to_euler(); S.add(torus(tuple(c), r, th, (q.x + (pi / 2 if i % 2 else 0), q.y, q.z), (1, .62, 1)), mat, bone, k=.001)
def wings(S, mat='leather', sc=1.0, bony=False):
    B = S.B
    for n, s in (('L', 1), ('R', -1)):
        a, e, t = P_(B, 'wing1_' + n), P_(B, 'wing2_' + n), P_(B, 'wing2_' + n, 1); m = 'bone' if bony else mat; S.add(rcone(a, e, .032, .026), m, 'wing1_' + n, k=.02); S.add(rcone(e, t, .026, .008), m, 'wing2_' + n, k=.015); S.add(rcone(e, e + V(s * -.01, -.03, .1), .014, .001), 'horn', 'wing2_' + n, k=.01)
        tips = [e + V(s * .42, .06, -.42) * sc, e + V(s * .2, .08, -.62) * sc, e + V(-s * .04, .06, -.60) * sc]
        for q in tips: S.add(rcone(e, q, .015, .005), m, 'wing2_' + n, k=.01)
        root = a + V(s * .02, .03, -.42) * sc; mm = mat if not bony else 'cloth'; mb = lambda tri, bn, nt: S.add(trislab(tri, .0085, notch=nt), mm, bn + n, k=.008, d=wrinkle(.003, 14))
        mb([e, t, tips[0]], 'wing2_', .1); mb([e, tips[0], tips[1]], 'wing2_', .1); mb([e, tips[1], tips[2]], 'wing2_', .1); mb([e, tips[2], root], 'wing1_', .1); mb([a, e, root], 'wing1_', 0)
def trislab(tri, th, notch=0.0):
    a, b, c = [np.array(x, np.float32) for x in tri]; N = np.cross(b - a, c - a); N = N / (np.linalg.norm(N) + 1e-9); es = []
    for p, q, r in ((a, b, c), (b, c, a), (c, a, b)):
        m = np.cross(N, q - p); m = m / (np.linalg.norm(m) + 1e-9); m = m if m @ (r - p) < 0 else -m; es.append((p, m))
    mid = (b + c) / 2; rr = np.linalg.norm(b - c) * .5
    def f(p):
        d = np.abs((p - a) @ N) - th
        for q, m in es: d = np.maximum(d, (p - q) @ m)
        if notch: d = np.maximum(d, rr * .85 - np.linalg.norm(p - (mid + (mid - a) / (np.linalg.norm(mid - a) + 1e-9) * rr * (.85 - notch * 1.6)), axis=-1))
        return d
    P = np.stack([a, b, c]); return f, P.min(0) - th * 2, P.max(0) + th * 2
def wing_bones(sc=1.0):
    def f(s):
        z = s['chest'][0][2] + .14; o = {}
        for n, g in (('L', 1), ('R', -1)): o['wing1_' + n] = ((g * .06, .1, z), (g * .36 * sc, .24, z + .34 * sc), 'chest'); o['wing2_' + n] = ((g * .36 * sc, .24, z + .34 * sc), (g * .95 * sc, .3, z + .22 * sc), 'wing1_' + n)
        return o
    return f

# ================================================= 武器（手の骨に付ける）
def hp(S, n='R'): w, h = P_(S.B, 'hand_' + n), P_(S.B, 'hand_' + n, 1); return w + (h - w) * .62 + V((1 if n == 'R' else -1) * .018, 0, 0)
def weapon(S, kind, n='R', sc=1.0, tilt=.35, mat='steel'):
    S.__dict__.setdefault('grip', {})[n] = True; c = hp(S, n); b = 'hand_' + n; A = lambda L=(0, 0, 0), r=(0, 0, 0): TR(tuple(c), (pi / 2 - tilt, 0, 0)) @ TR(L, r, sc)
    def bl(o, m, th=.012, bv=.35, L=(0, 0, 0), r=(0, 0, 0)): S.mesh(m_blade(o, th, bv, A(L, r)), m, b)
    def rod(p, m, seg=8, L=(0, 0, 0), r=(0, 0, 0), z0=0, z1=1): S.mesh(xf(m_lathe(p, seg, (0, 0, z0), (0, 0, z1)), A(L, r)), m, b, True)
    if kind == 'sword':
        rod([(0, .001), (.02, .02), (.12, .023), (.2, .012), (.9, .014), (1, .012)], 'leather', 8, z0=-.12, z1=.07); bl([(-.13, .06), (-.12, .1), (0, .085), (.12, .1), (.13, .06), (0, .055)], 'gold', .02, .8); bl([(-.034, .08), (-.032, .5), (-.026, .78), (0, .92), (.026, .78), (.032, .5), (.034, .08)], mat, .009, .3)
    elif kind == 'great':
        rod([(0, .001), (.02, .026), (.08, .028), (.13, .014), (1, .017)], 'leather', 8, z0=-.24, z1=.12); bl([(-.2, .13), (-.22, .2), (-.08, .165), (0, .19), (.08, .165), (.22, .2), (.2, .13), (0, .1)], 'iron', .024, .8); bl([(-.062, .16), (-.05, .4), (-.068, .46), (-.05, .52), (-.052, .86), (-.066, .92), (-.045, .98), (-.03, 1.16), (0, 1.3), (.034, 1.15), (.05, 1.0), (.054, .72), (.07, .66), (.052, .6), (.062, .16)], mat, .013, .4)
    elif kind == 'axe':
        rod([(0, .012), (.03, .02), (.08, .016), (1, .017)], 'wood', 7, z0=-.28, z1=.62); bl([(0, .42), (-.1, .4), (-.24, .3), (-.27, .45), (-.25, .62), (-.12, .56), (0, .56)], mat, .014, .6); bl([(0, .44), (.08, .46), (.17, .43), (.09, .53), (0, .54)], mat, .014, .5); rod([(0, .02), (1, .001)], mat, 6, z0=.6, z1=.72)
    elif kind == 'gaxe':
        rod([(0, .014), (.03, .024), (.08, .018), (1, .02)], 'wood', 7, z0=-.45, z1=.85)
        for q in (1, -1): bl([(0, .52), (q * .12, .52), (q * .3, .36), (q * .37, .58), (q * .34, .84), (q * .13, .74), (0, .74)], mat, .018, .6)
        rod([(0, .025), (1, .001)], mat, 6, z0=.82, z1=1.0)
    elif kind == 'mace':
        rod([(0, .02), (.05, .015), (1, .016)], 'leather', 7, z0=-.14, z1=.45); rod([(0, .03), (.2, .07), (.8, .07), (1, .02)], mat, 8, z0=.4, z1=.58)
        for i in range(8): a = i / 8 * T2; S.mesh(xf(m_lathe([(0, .018), (1, .001)], 5, (cos(a) * .05, sin(a) * .05, .49), (cos(a) * .135, sin(a) * .135, .5)), A()), mat, b)
    elif kind == 'dagger':
        rod([(0, .018), (.1, .013), (1, .014)], 'leather', 7, z0=-.09, z1=.05); bl([(-.06, .045), (-.05, .07), (.05, .07), (.06, .045)], 'iron', .014, .8); bl([(-.024, .06), (-.03, .2), (-.018, .3), (.012, .42), (.02, .28), (.016, .18), (.026, .06)], mat, .007, .35)
    elif kind == 'club':
        rod([(0, .02), (.1, .024), (.5, .045), (.8, .075), (.95, .07), (1, .03)], 'wood', 9, z0=-.16, z1=.72)
        for i in range(12): a = i * 2.4; z = .38 + (i % 5) * .066; S.mesh(xf(m_lathe([(0, .011), (1, .001)], 4, (cos(a) * .05, sin(a) * .05, z), (cos(a) * .135, sin(a) * .135, z + .01)), A()), 'rust', b)
    elif kind in ('staff', 'skullstaff', 'scythe'):
        A2 = TR(tuple(c), (-.12, 0, 0)); R = lambda p, m, sg, a, b_: S.mesh(xf(m_lathe(p, sg, a, b_), A2), m, b, True); R([(0, .008), (.05, .017), (.4, .015), (.6, .019), (.9, .016), (1, .022)], 'wood', 7, (0, 0, -.78), (0, 0, .78)); hd = np.array(A2 @ Vector((0, 0, .86)))
        if kind == 'staff':
            for i in range(4): a = i / 4 * T2 + .4; S.add(path([hd + V(cos(a) * .015, sin(a) * .015, -.1), hd + V(cos(a) * .075, sin(a) * .075, -.02), hd + V(cos(a) * .06, sin(a) * .06, .08), hd + V(cos(a) * .012, sin(a) * .012, .12)], [.014, .013, .01, .003]), 'wood', b, k=.01)
            S.add(ell(hd + V(0, 0, .018), (.043, .043, .058)), 'orb', b, k=.002)
        elif kind == 'skullstaff': skull_ornament(S, hd, 1.55, b); S.mir(lambda s: ell(hd + V(s * .031, -.052, .012), .013), 'orb', b, k=.001); S.mir(lambda s: path([hd + V(s * .05, 0, .05), hd + V(s * .12, 0, .1), hd + V(s * .1, -.02, .2)], [.018, .014, .001]), 'horn', b, k=.01)
        else: S.mesh(m_blade([(.02, .70), (-.12, .80), (-.34, .78), (-.56, .62), (-.70, .40), (-.55, .70), (-.36, .90), (-.12, .94), (.04, .86)], .011, .55, A2 @ TR((0, 0, 0), (0, 0, pi / 2))), mat, b)
    elif kind == 'bow':
        A2 = TR(tuple(c), (0, 0, 0)); S.mesh(xf(m_lathe([(0, .02), (1, .02)], 7, (0, 0, -.07), (0, 0, .07)), A2), 'leather', b, True); 
        for q in (1, -1): S.add(path([c + V(0, 0, q * .05), c + V(0, -.05, q * .28), c + V(0, .03, q * .52), c + V(0, .14, q * .66), c + V(0, .11, q * .72)], [.018, .021, .014, .009, .004]), 'wood', b, k=.01)
        S.mesh(m_lathe([(0, .0028), (1, .0028)], 3, tuple(c + V(0, .14, -.66)), tuple(c + V(0, .14, .66))), 'bone', b)
    elif kind == 'lantern':
        q = c + V(0, -.02, -.17); chains(S, [c, q + V(0, 0, .09)], 'iron', b, .014, .004); S.add(rcone(q + V(0, 0, .055), q + V(0, 0, .09), .055, .015), 'iron', b, k=.004); S.add(rcone(q + V(0, 0, -.07), q + V(0, 0, -.06), .05, .05), 'iron', b, k=.003); S.add(ell(q, (.034, .034, .05)), 'orb', b, k=.001)
        for i in range(4): a = i / 4 * T2 + .78; S.add(rcone(q + V(cos(a) * .046, sin(a) * .046, -.07), q + V(cos(a) * .046, sin(a) * .046, .06), .006, .006), 'iron', b, k=.002)
    elif kind == 'chainhook':
        chains(S, [c, c + V(0, -.05, -.25), c + V(0, -.16, -.42)], 'iron', b, .022, .007); q = c + V(0, -.2, -.46); S.add(path([q + V(0, .02, .02), q + V(0, -.02, -.08), q + V(0, -.12, -.1), q + V(0, -.16, -.0), q + V(0, -.13, .05)], [.016, .017, .015, .011, .001]), mat, b, k=.008)
def shield(S, kind='kite', n='L', mat='steel', sc=1.0, face='iron'):
    S.__dict__.setdefault('grip', {})[n] = True; s = 1 if n == 'L' else -1; e, w = P_(S.B, 'fore_' + n), P_(S.B, 'hand_' + n); c = e * .35 + w * .65 + V(s * .055, -.05, .0); b = 'fore_' + n; R = (0, 0, s * .85)
    if kind == 'round':
        S.add(ell(c, (.028, .23 * sc, .23 * sc), R), 'wood', b, k=.003); S.add(torus(c, .22 * sc, .016, (0, pi / 2, s * .85)), mat, b, k=.004); S.add(ell(c + V(s * .02, -.02, 0), .06 * sc), mat, b, k=.01)
    else:
        rm = Matrix.Rotation(s * .85, 4, 'Z'); f0 = rbox((0, 0, 0), (.02, .16 * sc, .3 * sc), .01); RR = rotm(R); cc = np.array(c, np.float32)
        def f(p):
            q = (p - cc) @ RR; t = np.clip((-.02 - q[..., 2]) / (.36 * sc), 0, 1); w_ = .17 * sc * (1 - t ** 1.7); x = q[..., 0] * s + .5 * q[..., 1] ** 2 / .3; return np.maximum(np.maximum(np.abs(x) - .016, (np.abs(q[..., 1]) - w_) * .8), np.maximum(q[..., 2] - .24 * sc, -.36 * sc - q[..., 2]))
        S.add((f, cc - .5 * sc, cc + .5 * sc), face, b, k=.003, d=lumpy(.004, 9)); g = lambda p: np.abs(f(p) - 0.0); 
        def rim(p):
            q = (p - cc) @ RR; t = np.clip((-.02 - q[..., 2]) / (.36 * sc), 0, 1); w_ = .17 * sc * (1 - t ** 1.7); x = q[..., 0] * s + .5 * q[..., 1] ** 2 / .3; e_ = np.maximum((np.abs(q[..., 1]) - w_) * .8, np.maximum(q[..., 2] - .24 * sc, -.36 * sc - q[..., 2])); return np.hypot(x * .8, e_ + .012) - .02
        S.add((rim, cc - .5 * sc, cc + .5 * sc), mat, b, k=.003); skull_ornament(S, cc + V(s * .05, -.045, .03), 1.25, b)

# ================================================= 動き
def anims(style='normal', w='one', hunch=.12, reach=0.0, sp=1.0, lean=0.0, cast=False, droop=.36, spread=.0):
    """style: normal/heavy/zombie/imp/float/hero"""
    def go(arm):
        H = hunch; D = droop; zb = style == 'zombie'; hv = style == 'heavy'; fl = style == 'float'; imp = style == 'imp'; k0 = {'zombie': .8, 'heavy': .75, 'imp': 1.35, 'float': .25}.get(style, 1.0)
        S = lambda f=1, p=0: (lambda t: sin(T2 * (t * f + p))); C = lambda v: (lambda t: v); sm = lambda a, b, t: (lambda x: x * x * (3 - 2 * x))(min(1, max(0, (t - a) / (b - a))))
        fw = -1.25 * reach; el = -.35 - .25 * (style == 'hero') - .3 * imp; armR = fw - (.35 if w == 'staff' else .12 if w else 0) ; two = w == 'two'
        def base(dyn):   # 立ち姿 + 動きの重ね
            K = [('spine', 'X', lambda t: H * .55 + lean + dyn['sx'](t)), ('chest', 'X', lambda t: H * .45), ('chest', 'Z', dyn['cz']), ('spine', 'Z', dyn['sz']), ('neck', 'X', lambda t: -H * .55 + dyn['nx'](t)), ('head', 'X', lambda t: -H * .3 + dyn['hx'](t)), ('head', 'Z', dyn['hz']), ('head', 'Y', dyn['hy']), ('jaw', 'X', dyn['jaw']),
                 ('arm_L', 'Y', lambda t: D - spread), ('arm_R', 'Y', lambda t: -D + spread), ('arm_L', 'X', lambda t: fw + (-.95 if two else -.2 if style == 'hero' else 0) + dyn['al'](t)), ('arm_R', 'X', lambda t: armR + dyn['ar'](t)), ('fore_L', 'X', lambda t: el + (.15 if reach else 0) + (-.6 if two else 0) + dyn['fl'](t)), ('fore_R', 'X', lambda t: el - (.3 if w == 'staff' else 0) + dyn['fr'](t)), ('hand_R', 'X', lambda t: (.55 if w == 'staff' else .2 if w else 0) - fw * .2 + dyn['wr'](t)),
                 ('hips', 'loc', dyn['loc']), ('hips', 'Y', dyn['hyaw']), ('hips', 'X', dyn['hp'])] + dyn['legs']
            if two: K.append(('arm_L', 'Z', lambda t: -.55))
            for n, g in (('L', 1), ('R', -1)): K += [('wing1_' + n, 'Y', lambda t, g=g: g * dyn['wg'](t)), ('wing2_' + n, 'Y', lambda t, g=g: g * dyn['wg'](t - .12) * .8)]
            K += [('cape1', 'X', lambda t: dyn['cp'](t)), ('cape2', 'X', lambda t: dyn['cp'](t - .15) * 1.3), ('cape1', 'Y', lambda t: .03 * sin(T2 * t)), ('tail1', 'Z', lambda t: .25 * sin(T2 * t)), ('tail2', 'Z', lambda t: .35 * sin(T2 * t - .9)), ('tail3', 'Z', lambda t: .4 * sin(T2 * t - 1.8))]
            return K
        Z = lambda t: 0.0; stance = [('thigh_L', 'Y', C(-.06 - .05 * hv)), ('thigh_R', 'Y', C(.06 + .05 * hv)), ('thigh_L', 'X', C(-.1 - .22 * imp - .12 * (style == 'hero'))), ('thigh_R', 'X', C(.08 - .22 * imp)), ('shin_L', 'X', C(.16 + .4 * imp)), ('shin_R', 'X', C(.14 + .4 * imp)), ('foot_L', 'X', C(-.06 - .18 * imp)), ('foot_R', 'X', C(-.2 - .1 * imp))]
        if fl: stance = [('thigh_L', 'X', lambda t: .12 + .05 * sin(T2 * t)), ('thigh_R', 'X', lambda t: .2 + .05 * sin(T2 * t + 1)), ('shin_L', 'X', C(.25)), ('shin_R', 'X', C(.35))]
        dz = -.018 - .055 * imp
        base0 = dict(sx=Z, cz=Z, sz=Z, nx=Z, hx=Z, hz=Z, hy=Z, jaw=C(.0), al=Z, ar=Z, fl=Z, fr=Z, wr=Z, loc=lambda t: (0, 0, dz), hyaw=Z, hp=Z, wg=lambda t: .1 * sin(T2 * t), cp=lambda t: .04 + .03 * sin(T2 * t), legs=stance); d = lambda **k: {**base0, **k}
        tw = .12 if zb else 0
        act(arm, 'idle', 60, base(d(sx=lambda t: .022 * sin(T2 * t), al=lambda t: .05 * sin(T2 * t - .6), ar=lambda t: .045 * sin(T2 * t - .9), hx=lambda t: .035 * sin(T2 * t - 1), hz=lambda t: .10 * sin(T2 * t + .5) + tw * sin(T2 * t * 3) * (.5 + .5 * sin(T2 * t)), hy=lambda t: (.16 if zb else 0) + tw * .5 * sin(T2 * t * 2), jaw=lambda t: .06 + .06 * sin(T2 * t), loc=lambda t: (.008 * sin(T2 * t), 0, dz + (.05 if fl else .006) * sin(T2 * t + 1)), cz=lambda t: .03 * sin(T2 * t))), 3)
        # 歩き（imp/hero は小走り）
        A = .52 * k0 if not fl else .1; N = {'heavy': 34, 'zombie': 36, 'imp': 16, 'float': 40}.get(style, 24)
        def leg(ph, lame=1.0):
            th = lambda t: -A * lame * cos(T2 * (t + ph)) - (.06 + .14 * imp); kn = lambda t: .12 + .25 * imp + (.95 * k0 + .12) * max(0, sin(T2 * (t + ph) + .35 + pi)) ** 1.3 * lame; ft = lambda t: -.12 - .30 * cos(T2 * (t + ph)) * (cos(T2 * (t + ph)) > 0) + .38 * max(0, sin(T2 * (t + ph) + pi + 1.1)) * k0; return th, kn, ft
        L, R = leg(0), leg(.5, .55 if zb else 1); lg = [('thigh_L', 'X', L[0]), ('shin_L', 'X', L[1]), ('foot_L', 'X', L[2]), ('thigh_R', 'X', R[0]), ('shin_R', 'X', R[1]), ('foot_R', 'X', R[2]), ('thigh_L', 'Y', C(-.03 - .06 * hv)), ('thigh_R', 'Y', C(.03 + .06 * hv))]
        if fl: lg = stance
        aw = (.42 * k0 if not reach else .10) * (0.6 if two else 1); act(arm, 'walk', N, base(d(legs=lg, sx=lambda t: .05 + .08 * imp + (.1 if fl else 0) + .02 * cos(T2 * 2 * t), cz=lambda t: -.16 * k0 * cos(T2 * t), sz=lambda t: .07 * k0 * cos(T2 * t), hz=lambda t: .09 * k0 * cos(T2 * t), al=lambda t: aw * cos(T2 * t - .15), ar=lambda t: -aw * (.55 if w else 1) * cos(T2 * t - .15), fl=lambda t: -.12 - .15 * max(0, -cos(T2 * t)), fr=lambda t: -.1 - .12 * max(0, cos(T2 * t)), hyaw=lambda t: (.06 + .06 * hv + .06 * zb) * sin(T2 * t), hy=lambda t: -(.06 * hv) * sin(T2 * t) + (.2 if zb else 0), hx=lambda t: .03 * cos(T2 * 2 * t + .6), jaw=lambda t: .08 + .05 * sin(T2 * t),
            loc=lambda t: (.018 * k0 * sin(T2 * t), 0, dz - .02 + (.03 + .02 * imp) * abs(sin(T2 * t + .15)) * (0 if fl else 1) + (.04 * sin(T2 * t) if fl else 0)), wg=lambda t: .28 * sin(T2 * t), cp=lambda t: .16 + .07 * sin(T2 * 2 * t))), 2)
        # 攻撃：振りかぶり→振り抜き→戻し
        wu = lambda t: sm(0, .34, t) * (1 - sm(.36, .52, t)); hit = lambda t: sm(.36, .52, t) * (1 - sm(.68, 1, t)); N = {'heavy': 32, 'imp': 16}.get(style, 22)
        lunge = lambda t: (0, .05 * wu(t) - (.18 + .06 * imp) * hit(t), dz - .05 * hit(t) + .02 * wu(t)); lga = [('thigh_L', 'X', lambda t: -.1 + .15 * wu(t) - .5 * hit(t)), ('shin_L', 'X', lambda t: .16 + .45 * hit(t)), ('foot_L', 'X', lambda t: -.06 + .08 * hit(t)), ('thigh_R', 'X', lambda t: .08 - .2 * wu(t) + .42 * hit(t)), ('shin_R', 'X', lambda t: .14 + .2 * wu(t) + .1 * hit(t)), ('foot_R', 'X', lambda t: -.2 + .1 * hit(t))]
        if fl: lga = stance
        q = 1 if w else (.9 if not reach else .6)
        act(arm, 'attack', N, base(d(legs=lga, loc=lunge, sx=lambda t: -.16 * wu(t) + .34 * hit(t), sz=lambda t: -.28 * wu(t) + .30 * hit(t), cz=lambda t: -.42 * wu(t) + .46 * hit(t), hz=lambda t: .45 * wu(t) - .45 * hit(t), ar=lambda t: q * (-2.35 * wu(t) - .55 * hit(t)), fr=lambda t: -.75 * wu(t) + .28 * hit(t), wr=lambda t: .35 * wu(t) - .3 * hit(t), al=lambda t: (-1.5 * wu(t) - .5 * hit(t)) if (two or reach or not w) else (.35 * wu(t) - .25 * hit(t)), fl=lambda t: -.35 * wu(t), jaw=lambda t: .1 + .5 * max(wu(t), hit(t)), nx=lambda t: -.15 * wu(t), wg=lambda t: .7 * wu(t) - .4 * hit(t), cp=lambda t: .1 + .3 * hit(t))), 1)
        r = lambda t: sm(0, .4, t) * (1 - sm(.72, 1, t)); push = lambda t: sm(.4, .52, t) * (1 - sm(.72, 1, t))
        act(arm, 'cast', 26, base(d(sx=lambda t: -.22 * r(t) + .30 * push(t), ar=lambda t: (-1.5 if w == 'staff' else -2.2) * r(t) + (.55 if w != 'staff' else 0) * push(t), fr=lambda t: -.35 * r(t) + .5 * push(t), wr=lambda t: (1.1 if w == 'staff' else -.4) * r(t), al=lambda t: -1.9 * r(t) + .45 * push(t), fl=lambda t: -.3 * r(t) + .45 * push(t), hx=lambda t: -.25 * r(t) + .2 * push(t), jaw=lambda t: .5 * r(t), loc=lambda t: (0, 0, dz + .05 * r(t) * fl), cp=lambda t: .06 + .3 * r(t), wg=lambda t: .5 * r(t))), 1)
        fall = lambda t: sm(.12, .8, t) ** 1.6; hz = arm.data.bones['hips'].head_local[2]
        act(arm, 'death', 34, base(d(hp=lambda t: -1.45 * fall(t), loc=lambda t: (.04 * fall(t), .10 * fall(t), dz * (1 - fall(t)) - (hz - .15) * fall(t) + .035 * sin(pi * sm(.8, 1, t))), sx=lambda t: .35 * sm(0, .25, t) * (1 - fall(t)) - .1 * fall(t), hx=lambda t: .3 * sm(0, .2, t) - .2 * fall(t), hz=lambda t: .7 * fall(t), al=lambda t: -1.1 * sin(pi * sm(0, .9, t)) - (fw - .1) * fall(t), ar=lambda t: -.9 * sin(pi * sm(0, .9, t)) - (armR - .15) * fall(t), jaw=lambda t: .6 * sm(0, .3, t), wg=lambda t: -.5 * fall(t), cp=lambda t: .2 * (1 - fall(t)),
            legs=[('thigh_L', 'X', lambda t: -.1 - .75 * sm(0, .5, t) * (1 - .45 * fall(t))), ('shin_L', 'X', lambda t: .16 + 1.1 * sm(0, .5, t) * (1 - .4 * fall(t))), ('thigh_R', 'X', lambda t: .08 - .45 * sm(0, .5, t) * (1 - .7 * fall(t))), ('shin_R', 'X', lambda t: .14 + .9 * sm(0, .5, t) * (1 - .8 * fall(t))), ('thigh_R', 'Y', lambda t: .25 * fall(t)), ('thigh_L', 'Y', lambda t: -.2 * fall(t))])), 2)
    return go
