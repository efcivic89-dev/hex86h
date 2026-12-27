"""全キャラクターの一覧。H()=人型の組み立て。色はゲームの設定(monvar等)から引き継ぐ"""
import re, json, zlib
from crea import *
from hum import _hc
def lin(h):
    if isinstance(h, str): c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    else: c = h
    return tuple((x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4) for x in c)
def pair(h, dk=.38, mx=.62):   # くすませて2色に
    c = np.array(lin(h)); g = c.mean(); c = np.minimum(c * .86 + g * .14, mx); return tuple(c), tuple(c * dk + np.array([.012, .006, .004]))
def recol(mats, m, h, **k): b = MATS[m]; a, d = pair(h, **k); mats[m] = (a, d) + b[2:]
def glowc(h): c = np.array(lin(h)); c = c / max(c.max(), .01); return tuple(c), tuple(c * .8)
def H(skin='rot', sc=None, cloth=None, cloth2=None, metal=None, metalc=None, eye='#ff4a18', orb='#80c0ff', hairc=None, head='rot', headk=None, helmk=None, horns=None, torso='rags', robe_over=None, wp=None, wn='R', wmat='steel', off=None, off_n='L', shieldk=None, capec=None, spikes=0, bulk=1.0, gaunt=.3, musc=.3, belly=0, hunch=.12, reach=0, style='normal', leg=1.0, tor=1.0, arm=1.0, sh=1.0, hs=1.08, hand=1.12, skullbelt=False, wingk=None, extra=None, blood=.3, seed=0, tri=4600, tex=512, h=.0112, ribs=None, dirt=.55, mats=None, droop=.36, spread=0, cast=False, fingers=True, eyes=None):
    def mk(name, out):
        reset(); global RNG; import sc, hum; r = np.random.default_rng(zlib.crc32(name.encode())); sc.RNG = hum.RNG = r
        ex = [cape_bones] if capec else []; ex += [wing_bones(wingk[1] if len(wingk) > 1 else 1.0)] if wingk else []; B = bones(leg, tor, arm, sh * (1 + .75 * (bulk - 1)), 1 + .4 * (bulk - 1), ex); M = {}
        if sc_ := locals().get('sc_', None): pass
        if skinc: recol(M, skin, skinc)
        if cloth: recol(M, 'cloth', cloth)
        if cloth2: recol(M, 'cloth2', cloth2)
        if capec: recol(M, 'cloth2', capec)
        if metalc: recol(M, metal or 'steel', metalc)
        if hairc: recol(M, 'hair', hairc)
        M['glow'] = glowc(eye) + MATS['glow'][2:]; M['orb'] = glowc(orb) + MATS['orb'][2:]; M.update(mats or {})
        S = Sculpt(B, h * max(1, bulk ** .5), M, seed); S.hs = hs
        if wp: weapon(S, wp, wn, 1.12, mat=wmat)
        if off: weapon(S, off, off_n, 1.0 if off == 'lantern' else 1.1, mat=wmat)
        if shieldk: shield(S, shieldk, mat=metal or 'steel', sc=1.05, face='wood' if shieldk == 'round' else (metal or 'iron'))
        met = metal or 'steel'; full = torso in ('plate', 'heavy'); bodym = 'mail' if full else skin
        d0 = wrinkle(.002, 30) if skin == 'bone' else (fur(.024, 16, (0, .2, -1)) if skin == 'fur' else (lumpy(.013, 10) if skin in ('stone', 'magma', 'frostrock', 'starhide', 'flesh') else (lambda p: .013 * (np.abs(fbm(p * V(1, 1, .32), 13, 3) - .5) * -4 + .6)) if skin == 'bark' else None))
        rb = torso in ('robe', 'robe2'); body(S, bodym, bulk, gaunt, musc if not full else 0, 0 if rb else belly, legs=not rb, d=d0, hand=hand, thick=.72 if skin == 'bone' else 1.0, ribs=ribs, fingers=fingers, nails='horn' if skin != 'bone' else 'bone')
        if torso in ('robe', 'robe2'): robe(S, 'cloth', .27 if style != 'float' else .24, .03 if style != 'float' else .0, 9, .14 if style != 'float' else .42, bulk=bulk, over=robe_over, seed=seed, belt='gold' if robe_over == 'gold' else 'leather'); (S.add(ell((0, -.05, B['hips'][0][2] + .15), (.19 * bulk, .17 * bulk, .19)), 'cloth', 'spine', k=.06) if belly else 0)
        elif torso == 'rags': rags(S, 'cloth', .44 * leg, .19, .3, seed, bulk=bulk); strips(S, 6, 'cloth', seed=seed, r=.15 * bulk)
        elif torso == 'shirt': pants(S, 'cloth', bulk); rags(S, 'cloth', .60 * leg, .185, .22, seed, shirt=True, bulk=bulk)
        elif torso == 'jerkin': pants(S, 'cloth', bulk); jerkin(S, 'leather', bulk); boots(S, 'leather', bulk)
        elif torso == 'coat': pants(S, 'cloth', bulk); rags(S, 'cloth', .28 * leg, .235, .12, seed, 8, True, bulk); boots(S, 'leather', bulk)
        elif torso == 'plate': plate(S, met, 1.05 * bulk, spikes, 1.0, 'gold' if met == 'gold' else None, skullbelt)
        elif torso == 'heavy': plate(S, met, 1.10 * bulk, spikes or 1, 1.28, None, True)
        elif torso == 'pauld': rags(S, 'cloth', .5 * leg, .19, .25, seed, bulk=bulk); plate_shoulders(S, met, bulk, spikes)
        elif torso == 'wrap': wraps(S, bulk, gaunt)
        elif torso == 'loin': rags(S, 'cloth', .56 * leg, .175, .22, seed, 6, bulk=bulk)
        if skullbelt and torso not in ('plate', 'heavy'): hz = B['hips'][0][2]; [skull_ornament(S, (x * bulk, -.15 * bulk + abs(x) * .25, hz + .03), .62, 'hips') for x in (-.09, 0, .09)]
        K = headk or {}
        if head == 'rot': rotface(S, skin if skin in MATS else 'rot', hair=K.get('hair', 0), jaw=K.get('jaw', .6), nose=K.get('nose', False), eyes=eyes or .013)
        elif head == 'skull': skull(S, 'bone', jaw=K.get('jaw', .35), eyes=eyes or .016)
        elif head == 'hood': hood(S, 'cloth', eyes=eyes or .015, peak=K.get('peak', .4))
        elif head == 'hoodskull': skull(S, 'bone', .92, .4, eyes=.017); hood(S, 'cloth', 1.12, None, deep=.9, peak=K.get('peak', .5))
        elif head == 'face': face(S, skin, hair=K.get('hair', 'short'), beard=K.get('beard', 0), fem=K.get('fem', False), eye=K.get('eye', 'glow'))
        elif head in ('plague', 'sack', 'doll', 'blank'): mask(S, head); strands(S, 16, 1.02, K['long'], cap=True) if K.get('long') else None
        if helmk: helm(S, helmk, 'gold' if helmk == 'crown' else met, 1.04)
        if horns: horn(S, horns, 1.0)
        if capec: cape(S, 'cloth2', .17 * bulk ** .5, .34 * bulk ** .5, 1.18 * (.5 + .5 * leg), seed, collar=K.get('collar'))
        if wingk: wings(S, wingk[0], wingk[1] if len(wingk) > 1 else 1, bony=wingk[0] == 'bone')
        if extra: extra(S)
        two = wp in ('great', 'gaxe'); w = 'two' if two else ('staff' if wp in ('staff', 'skullstaff', 'scythe') else ('one' if wp else ''))
        finish(S, name, out, tri, tex, make_arm(B), anims(style, w, hunch, reach, droop=droop, spread=spread + .10 * (bulk - 1) + (.06 if full else 0)), blood=blood, seed=seed, dirt=dirt)
    skinc = sc; mk.kind = 'hum'; return mk
def plate_shoulders(S, m, b, spikes=0):
    d = lumpy(.004, 11)
    for n, s in (('L', 1), ('R', -1)):
        a = P_(S.B, 'arm_' + n); [S.add(ell(a + V(s * (.012 + .022 * i), 0, .035 - .043 * i) * b, (.09 * b, .092 * b, .046 * b), (0, s * .55, 0)), m, 'arm_' + n, k=.004, d=d) for i in range(2)]; [S.add(rcone(a + V(s * .04 * i, 0, .07 - .02 * i) * b, a + V(s * (.05 + .08 * i), (i - 1) * .02, .2 - .03 * i) * b, .02 * b, .001), 'iron', 'arm_' + n, k=.006) for i in range(spikes)]; S.add(rcone(a * (V(-1, 1, 1) if False else V(1, 1, 1)) + V(0, -.05, -.02), V(-s * .08 * b, -.10 * b, P_(S.B, 'spine')[2]), .013, .013), 'leather', 'chest', k=.004)
def wraps(S, b=1.0, g=.4, m='wrap'):
    B = S.B; hz, tz, nz = B['hips'][0][2], B['chest'][0][2], B['neck'][0][2]; R = np.random.default_rng(3)
    for i in range(11): z = hz - .06 + i * .058; r = (.145 if z > tz else .118) * b; S.add(torus((0, .008, min(z, nz - .05)), r, .017, ((R.random() - .5) * .5, (R.random() - .5) * .5, 0), (1.1, .84, 1.25)), m, 'hips' if z < hz + .1 else 'spine' if z < tz else 'chest', k=.01)
    for n in 'LR':
        for a, e, c, r0, r1 in (('arm_', 'fore_', 4, .054, .044), ('fore_', 'hand_', 4, .046, .036), ('thigh_', 'shin_', 5, .08, .058), ('shin_', 'foot_', 5, .055, .042)):
            p, q = P_(B, a + n), P_(B, e + n)
            for i in range(c): t = (i + .4) / c; c0 = p + (q - p) * t; rr = (r0 + (r1 - r0) * t) * b; dr = Vector(q - p).to_track_quat('Z', 'Y').to_euler(); S.add(torus(tuple(c0), rr, .013, (dr.x + (R.random() - .5) * .7, dr.y + (R.random() - .5) * .5, dr.z), (1, 1, 1.4)), m, a + n, k=.012)
    for i in range(5): a = i * 1.9; S.add(path([(cos(a) * .14, sin(a) * .11, hz + .02), (cos(a) * .17, sin(a) * .15, hz - .2), (cos(a) * .16, sin(a) * .17, hz - .3 - .2 * R.random())], [.024, .018, .003]), m, 'hips', k=.01, w=leg_w(S, hz))
def head_wraps(S, m='wrap'): c = _hc(S); [S.add(torus(tuple(c + V(0, .005, -.06 + i * .034)), .078, .017, ((i % 2 - .5) * .4, (i % 3 - 1) * .2, 0), (1, 1.2, 1.2)), m, 'head', k=.012) for i in range(6) if i != 2]

# ------------------------------------------------ 幽霊（半透明で描く）
def ghost(kind='wraith', col='#9ac8e8', eye='#ffffff', scl=1.0, seed=0, orb='#ffc860', wp=None):
    def mk(name, out):
        reset(); import sc, hum; r = np.random.default_rng(zlib.crc32(name.encode())); sc.RNG = hum.RNG = r; B = bones(extra=(cape_bones,), arm=1.18); a, d = pair(col, .5, .9); M = {'glow': glowc(eye) + MATS['glow'][2:], 'orb': glowc(orb) + MATS['orb'][2:], 'cloth': (a, d) + (.8, 0, .10, (.3, .6, 0, 0)), 'pale': (a, d) + (.6, 0, .12, (.4, 0, .5, 0)), 'bone': (tuple(np.minimum(np.array(a) * 1.25, 1)), d) + (.6, 0, .12, (.5, 0, .4, 0)), 'hair': (tuple(np.array(a) * .5), tuple(np.array(d) * .5)) + (.7, 0, .05, (.3, 0, 0, .8)), 'cloth2': (a, d) + (.8, 0, .10, (.3, .6, 0, 0))}
        S = Sculpt(B, .0115, M, seed); S.hs = 1.12
        if wp: weapon(S, wp, mat='iron')
        fem = kind in ('banshee', 'bride', 'child'); body(S, 'pale' if fem else 'bone', .9, .85, 0, legs=False, thick=.8, hand=1.25); robe(S, 'cloth', .25 if not fem else .3, .02, 8, .75 if not fem else .5, sleeves=kind != 'drowned', belt=None, seed=seed, amp=.03)
        for i in range(10): a_ = i * 2.4; S.add(path([(cos(a_) * .12, sin(a_) * .1, .75), (cos(a_) * .2, sin(a_) * .2 + .05, .4), (cos(a_) * .2, sin(a_) * .2 + .14, .05 + .15 * r.random())], [.05, .035, .003]), 'cloth', 'hips', k=.03, w=leg_w(S, .96))
        if kind in ('wraith', 'lantern', 'smoke'): skull(S, 'bone', .95, .9, eyes=.019); hood(S, 'cloth', 1.12, None, deep=.95, peak=.8)
        elif kind == 'drowned': rotface(S, 'bone', jaw=1.3, eyes=.018); strands(S, 20, 1, .34, front=False, cap=True)
        elif kind == 'child': face(S, 'pale', 1.12, 'long', fem=True); S.mir(lambda s: ell(tuple(_hc(S) + V(s * .035, -.092, .006)), .021), 'dark', 'head', k=.002, sub=True)
        else: rotface(S, 'pale', jaw=1.7, eyes=.018, gore=False, brow=.7); strands(S, 26, 1.02, .46, cap=True)
        if kind == 'bride': cape(S, 'cloth2', .15, .36, 1.25, seed, .3)
        if kind == 'lantern': S.__dict__.setdefault('grip', {}); weapon(S, 'lantern', 'L')
        if kind == 'chains': chains(S, [(.2, -.05, 1.4), (0, -.17, 1.2), (-.2, -.08, 1.0), (-.1, -.2, .7), (.1, -.22, .4)], 'bone', 'chest')
        finish(S, name, out, 4200, 512, make_arm(B), anims('float', 'one' if wp else '', .28, .62 if kind != 'lantern' else .15), blood=0, ground=0, seed=seed, dirt=.4)
    mk.kind = 'ghost'; return mk
def creature(kind, body_=None, bodym=None, eye='#ff4a18', orb='#90e030', blood=.25, tri=4600, tex=512, h=.0112, seed=0, gh=False, mats=None, extra=None, xbones=None, **k):
    def mk(name, out):
        reset(); import sc, hum, crea; r = np.random.default_rng(zlib.crc32(name.encode())); sc.RNG = hum.RNG = crea.RNG = r; M = {'glow': glowc(eye) + MATS['glow'][2:], 'orb': glowc(orb) + MATS['orb'][2:]}; m = bodym or {'beast': 'fur', 'spider': 'chitin', 'scorp': 'chitin', 'bat': 'fur', 'plant': 'moss', 'blob': 'fat'}[kind]
        if body_: recol(M, m, body_)
        M.update(mats or {})
        if gh: a, d = pair(body_, .5, .9); M.update({x: (a, d, .7, 0, .10, (.4, 0, .3, .3)) for x in ('fur', 'bone', 'horn', 'hair', 'flesh', 'teeth')})
        if kind == 'beast': B = beast_bones(k.get('bull', 0), k.get('horse', 0)); B.update(xbones(B) if xbones else {}); S = Sculpt(B, h, M, seed); beast(S, m=m, **k); an = beast_anims(k.get('bull', 0), k.get('horse', 0))
        elif kind in ('spider', 'scorp'): B = bug_bones(kind == 'scorp', k.pop('sp', 1.0) if False else k.get('sp', 1.0)); S = Sculpt(B, h, M, seed); bug(S, kind == 'scorp', m, **{q: v for q, v in k.items() if q != 'sp'}); an = bug_anims(kind == 'scorp')
        elif kind == 'bat': B = bat_bones(); S = Sculpt(B, .0095, M, seed); recol(M, 'leather', k.get('mem', '#4a2028')); S.mats.update(M); bat(S, m); an = bat_anims
        elif kind == 'plant': B = plant_bones(); S = Sculpt(B, h, M, seed); plant(S, m); an = plant_anims
        else: B = blob_bones(); S = Sculpt(B, .013, M, seed); blob(S, m); an = blob_anims
        if extra: extra(S)
        finish(S, name, out, tri, tex, make_arm(B), an, blood=0 if gh else blood, ground=0 if gh else .35, seed=seed)
    mk.kind = 'ghost' if gh else kind; return mk

# ================================================= 主人公・護衛・村人
C = {}
hero = dict(tri=7000, tex=1024, h=.0100, blood=.08, dirt=.42, hs=1.1, style='hero', hunch=.05)
C['hero_warrior'] = H('skin', head='none', helmk='barb', torso='plate', metal='steel', metalc='#9a9aa4', spikes=1, wp='sword', shieldk='kite', capec='#6a1016', eye='#ffd890', **hero)
C['hero_mage'] = H('skin', head='face', headk=dict(hair='long', beard=1.3, eye='glow'), hairc='#a8a4a0', torso='robe', cloth='#2c2a6a', robe_over='gold', wp='staff', orb='#60a8ff', eye='#a0d8ff', capec='#241848', gaunt=.25, musc=0, **hero)
C['hero_healer'] = H('skin', head='face', headk=dict(hair='long', fem=True, eye='glow'), hairc='#c8a868', torso='robe', cloth='#cfc6ae', robe_over='gold', wp='mace', wmat='gold', off='lantern', orb='#ffe090', eye='#ffe8a0', capec='#7a2a30', gaunt=.2, musc=0, bulk=.94, **hero)
C['hero_archer'] = H('skin', head='face', headk=dict(hair='long', fem=True, eye='glow'), hairc='#5a3018', torso='jerkin', cloth='#33402a', wp='bow', wn='L', capec='#28382a', eye='#c0ffb0', bulk=.93, gaunt=.2, extra=lambda S: quiver(S), **hero)
C['hero_assassin'] = H('skin', head='hood', torso='jerkin', cloth='#1a1a22', wp='dagger', off='dagger', capec='#1c1420', eye='#ff4040', bulk=.95, mats={'leather': ((.045, .04, .05), (.02, .018, .022), .55, 0, 0, (.8, 0, .35, .2))}, **{**hero, 'style': 'imp', 'hunch': .22})
C['hero_necromancer'] = H('pale', head='hoodskull', torso='robe', cloth='#1c241c', wp='skullstaff', orb='#60ff80', eye='#60ff80', skullbelt=True, gaunt=.6, musc=0, horns=None, extra=lambda S: bone_collar(S), **{**hero, 'hunch': .18})
C['hero_warlock'] = H('pale', head='hood', horns=3, torso='robe', cloth='#3a1444', robe_over='cloth2', cloth2='#7a1020', wp='staff', orb='#d040ff', eye='#e060ff', capec='#240a2c', gaunt=.4, musc=0, **hero)
def quiver(S):
    nz = P_(S.B, 'neck')[2]; a, b = V(-.10, .19, nz - .42), V(.12, .20, nz + .02); S.add(rcone(a, b, .05, .058), 'leather', 'chest', k=.006); [S.mesh(m_lathe([(0, .005), (1, .005)], 4, tuple(b + V((i % 3 - 1) * .022, (i // 3 - .5) * .022, -.02)), tuple(b + (b - a) * .42 + V((i % 3 - 1) * .03, (i // 3 - .5) * .03, 0))), 'wood', 'chest') for i in range(6)]; [S.add(ell(b + (b - a) * .40 + V((i % 3 - 1) * .03, (i // 3 - .5) * .03, 0), (.012, .012, .035), (0, .5, 0)), 'pale', 'chest', k=.002) for i in range(6)]
def bone_collar(S):
    nz = P_(S.B, 'neck')[2]
    for i in range(9): a = -.35 + i / 8 * (pi + .7); d = V(cos(a), sin(a), 0); S.add(path([V(0, .01, nz - .06) + d * .13, V(0, .02, nz + .04) + d * .2, V(0, .0, nz + .16) + d * .2], [.02, .015, .001]), 'bone', 'chest', k=.01)
    for n in 'LR': skull_ornament(S, P_(S.B, 'arm_' + n) + V(0, -.02, .06), 1.5, 'clav_' + n)
vil = dict(tri=4600, blood=.0, gaunt=.35, musc=0, hunch=.14)
C['vil_215'] = H('skin', '#a88a78', head='face', headk=dict(hair='long', beard=2.2, eye='dark'), hairc='#a8a49c', torso='robe', cloth='#4a3a28', wp='staff', orb='#ffc868', capec='#2c2018', **{**vil, 'hunch': .38})
C['vil_216'] = H('skin', '#b89888', head='face', headk=dict(hair='long', fem=True, eye='dark'), hairc='#3a2418', torso='robe', cloth='#2c4060', robe_over='cloth2', cloth2='#a8a090', off='lantern', orb='#a0d8ff', bulk=.93, **vil)
C['vil_217'] = H('skin', head='none', helmk='barb', torso='plate', metal='iron', metalc='#565860', wp='gaxe', capec='#28303c', eye='#ffb060', **vil)
C['vil_218'] = H('skin', '#8a6450', head='face', headk=dict(hair='short', beard=1.2, eye='dark'), hairc='#1c1410', torso='shirt', cloth='#3a2c20', wp='mace', bulk=1.22, **{**vil, 'gaunt': 0, 'musc': .8, 'hunch': .1})
C['vil_219'] = H('skin', '#a88c7c', head='hood', eyes=.006, torso='robe', cloth='#34483a', **vil)
C['vil_merchant'] = H('skin', '#a08068', head='face', headk=dict(hair='short', beard=1.6, eye='dark'), hairc='#4a3a2a', torso='robe', cloth='#5a3a20', robe_over='cloth2', cloth2='#7a5a20', off='lantern', orb='#ffc060', capec='#3a2a3a', bulk=1.12, belly=.7, extra=lambda S: backpack(S), **vil)
def backpack(S): nz = P_(S.B, 'neck')[2]; S.add(ell((0, .27, nz - .22), (.2, .14, .26)), 'leather', 'chest', k=.02, d=wrinkle(.008, 12)); S.add(rcone((-.2, .28, nz + .06), (.2, .28, nz + .06), .06, .06), 'cloth', 'chest', k=.01, d=wrinkle(.006, 14)); [S.add(ell((x, .3, nz - .46), (.035, .035, .05)), 'gold' if x > 0 else 'iron', 'chest', k=.004) for x in (-.12, .12)]; skull_ornament(S, (.21, .24, nz - .1), .8, 'chest')

# ================================================= 敵（基本55種）
def B0(**k): return k
hz = lambda S: S.B['hips'][0][2]
BASE = {
 'zombie': B0(skin='rot', sc='#6a7a56', cloth='#3a3226', head='rot', headk=dict(hair=8, jaw=.9), torso='rags', gaunt=.62, musc=0, hunch=.34, reach=.75, style='zombie', eye='#f0e040', blood=.65),
 'fallen': B0(skin='flesh', sc='#a83428', cloth='#40201a', head='rot', headk=dict(jaw=.5, nose=True), horns=1, torso='loin', wp='dagger', wmat='rust', gaunt=.35, musc=.5, hunch=.36, style='imp', eye='#ffd020', hs=1.32, hand=1.3, leg=.86),
 'skeleton': B0(skin='bone', cloth='#3a332a', head='skull', torso='rags', wp='sword', wmat='rust', shieldk='round', gaunt=1, musc=0, eye='#ff2a18', blood=.05),
 'archer': B0(skin='bone', cloth='#40382a', head='skull', torso='jerkin', wp='bow', wn='L', gaunt=1, musc=0, eye='#ff2a18', blood=.05, extra=lambda S: quiver(S)),
 'brute': B0(skin='rot', sc='#8a7462', cloth='#40342a', head='rot', headk=dict(jaw=.8, nose=True), torso='pauld', metal='iron', wp='club', bulk=1.42, gaunt=0, musc=1, belly=.5, spikes=2, hunch=.32, style='heavy', eye='#ff6a18', hs=.98, skullbelt=True, arm=1.12),
 'mage': B0(skin='pale', cloth='#3c1c58', head='hood', torso='robe', robe_over='cloth2', cloth2='#1c0e2a', wp='staff', orb='#b060ff', eye='#80d0ff', gaunt=.6, musc=0, hunch=.22),
 'hexer': B0(skin='flesh', cloth='#6a141a', head='rot', headk=dict(jaw=.7), horns=2, torso='robe', robe_over='cloth2', cloth2='#200808', wp='skullstaff', orb='#ff4040', eye='#ffb030', gaunt=.4, musc=0, hunch=.2),
 'necro': B0(skin='pale', cloth='#1c241c', head='hoodskull', torso='robe', wp='skullstaff', orb='#50ff70', eye='#50ff70', gaunt=.8, musc=0, hunch=.26, extra=lambda S: bone_collar(S)),
 'mummy': B0(skin='rot', sc='#7a6a4e', head='rot', headk=dict(jaw=1.0), torso='wrap', gaunt=.6, musc=0, hunch=.26, reach=.7, style='zombie', eye='#50e8ff', blood=.15, extra=head_wraps),
 'bomber': B0(skin='flesh', sc='#a84a26', cloth='#40180c', head='rot', headk=dict(jaw=.4, nose=True), horns=1, torso='loin', bulk=1.25, belly=1.5, gaunt=0, musc=.2, hunch=.16, style='imp', eye='#ffc030', orb='#ff7a10', extra=lambda S: pustules(S, 14, 'orb')),
 'hooker': B0(skin='pale', cloth='#242028', head='sack', torso='rags', wp='chainhook', wmat='rust', gaunt=.4, musc=.5, bulk=1.1, hunch=.26, eye='#ff5030', extra=lambda S: bodychains(S), blood=.7),
 'blinker': B0(skin='pale', cloth='#16161e', head='hood', torso='jerkin', wp='dagger', off='dagger', capec='#14101a', gaunt=.5, hunch=.32, style='imp', eye='#d040ff', mats={'leather': ((.04, .035, .05), (.018, .015, .022), .5, 0, 0, (.8, 0, .35, .2))}),
 'yeti': B0(skin='fur', sc='#d8e2ea', cloth='#8a94a0', head='rot', headk=dict(jaw=.8), horns=2, torso='none', bulk=1.55, gaunt=0, musc=1, belly=.3, hunch=.42, reach=.2, style='heavy', eye='#50b0ff', arm=1.25, leg=.85, hand=1.5, hs=1.15, blood=.35),
 'faceless': B0(skin='pale', sc='#b0a8a2', cloth='#101014', head='blank', torso='coat', gaunt=.75, musc=0, hunch=.12, leg=1.28, arm=1.5, tor=1.08, hand=1.5, reach=.12, bulk=.88, blood=.25, tri=5000),
 'flesh': B0(skin='flesh', sc='#a86a60', cloth='#4a2020', head='sack', torso='loin', wp='club', bulk=1.6, gaunt=0, musc=.6, belly=1.6, hunch=.28, style='heavy', eye='#fff080', blood=.9, extra=lambda S: (stitches(S), extra_arm(S)), hs=.95),
 'doll': B0(skin='pale', sc='#d8d0c4', cloth='#7a1420', head='doll', headk=dict(long=.2), torso='robe', wp='dagger', off='dagger', gaunt=.3, musc=0, hs=1.55, leg=.82, arm=.95, hunch=.1, style='imp', eye='#ff2020', blood=.5),
 'plaguedoc': B0(skin='pale', cloth='#1e1a18', head='plague', torso='coat', wp='staff', off='lantern', orb='#90ff50', eye='#a0ff60', capec='#16120f', gaunt=.4, musc=0, hunch=.18, leg=1.08, blood=.35),
 'keeper': B0(skin='bone', cloth='#6a5220', head='skull', headk=dict(jaw=.2), helmk='crown', torso='robe', robe_over='gold', wp='scythe', orb='#ffd860', eye='#ffe060', capec='#2a2010', gaunt=1, musc=0, extra=lambda S: clock_ring(S)),
 'doppel': B0(skin='pale', cloth='#101018', head='hood', torso='plate', metal='iron', metalc='#2a2a34', wp='sword', off='sword', capec='#0c0a12', eye='#ff3030', wmat='iron'),
 'gargoyle': B0(skin='stone', sc='#707078', cloth='#3a3a40', head='rot', headk=dict(jaw=.7), horns=3, torso='loin', wingk=('stone', 1.0), bulk=1.18, gaunt=0, musc=1, hunch=.36, reach=.3, style='imp', eye='#ff7a20', hand=1.4, blood=.15),
 'ember': B0(skin='magma', cloth='#200a06', head='skull', horns=3, torso='pauld', metal='iron', wp='axe', bulk=1.2, gaunt=.1, musc=1, spikes=2, eye='#ffe060', blood=0, wmat='iron', mats={'bone': MATS['magma']}),
 'warded': B0(skin='pale', cloth='#303858', head='hood', torso='robe', robe_over='gold', wp='staff', orb='#80a8ff', eye='#a0c8ff', shieldk=None, gaunt=.5, musc=0, extra=lambda S: rune_halo(S)),
 'mirrorknight': B0(skin='iron', head='none', helmk='great', torso='plate', metal='steel', metalc='#d8dce8', wp='sword', shieldk='kite', capec='#30304a', eye='#ffffff', hunch=.04, style='hero', blood=.12, dirt=.2),
 'thornfiend': B0(skin='iron', head='none', helmk='great', horns=2, torso='heavy', metal='iron', metalc='#4a5240', wp='mace', spikes=3, eye='#ff5030', style='heavy', extra=lambda S: thorns(S)),
 'duelist': B0(skin='pale', cloth='#30202a', head='doll', torso='pauld', metal='steel', wp='sword', off='dagger', gaunt=.1, musc=.9, eye='#ffb040', style='hero', capec='#5a1420'),
 'soulleech': B0(skin='pale', cloth='#14282a', head='blank', torso='robe2', gaunt=.8, musc=0, reach=.6, hunch=.3, style='float', arm=1.35, hand=1.5, eye='#60ffd0', orb='#60ffd0', extra=lambda S: soulgems(S)),
 'priest': B0(skin='flesh', cloth='#4a1018', head='hood', torso='robe', robe_over='cloth2', cloth2='#b0a080', wp='mace', off='lantern', orb='#ff5070', eye='#ff6080', gaunt=.4, musc=0, extra=lambda S: thorns(S, 'rust', 10), blood=.7),
 'barriermage': B0(skin='pale', cloth='#24405a', head='hood', torso='robe', robe_over='gold', wp='staff', orb='#60d8ff', eye='#a0f0ff', capec='#14283a', gaunt=.5, musc=0, extra=lambda S: rune_halo(S)),
 'phantomblade': B0(skin='bone', cloth='#1a1a2a', head='hoodskull', torso='robe2', wp='great', wmat='iron', gaunt=1, musc=0, style='float', hunch=.2, eye='#ff3a3a', capec='#0e0e1a'),
 'frostherald': B0(skin='frostrock', cloth='#7aa0c0', head='rot', horns=3, torso='robe', robe_over='ice', wp='staff', orb='#a0f0ff', eye='#c0ffff', capec='#b0d0e8', gaunt=.4, musc=0, extra=lambda S: icespikes(S), blood=0),
 'manaeater': B0(skin='pale', sc='#7a6a9a', cloth='#281a44', head='blank', torso='robe2', gaunt=.7, musc=0, reach=.55, hunch=.36, style='float', arm=1.4, hand=1.6, orb='#c060ff', eye='#c060ff', extra=lambda S: soulgems(S)),
 'bombgolem': B0(skin='stone', sc='#6a5a4a', cloth='#30201a', head='skull', torso='pauld', metal='rust', bulk=1.7, gaunt=0, musc=.8, belly=1.2, hunch=.25, style='heavy', eye='#ff8a20', orb='#ff7a18', extra=lambda S: pustules(S, 12, 'orb'), leg=.86, blood=0),
 'plaguebomb': B0(skin='rot', sc='#8a9a4a', cloth='#2a3014', head='rot', headk=dict(jaw=1.2), torso='rags', bulk=1.3, belly=2.0, gaunt=0, musc=0, hunch=.2, style='zombie', eye='#e0ff40', orb='#b0f030', extra=lambda S: pustules(S, 20, 'orb'), blood=.4),
 'berserker': B0(skin='skin', sc='#8a5a48', cloth='#3a241a', head='rot', headk=dict(jaw=.9, nose=True, hair=14), horns=3, torso='pauld', metal='iron', wp='gaxe', bulk=1.32, gaunt=0, musc=1.2, spikes=2, hunch=.2, eye='#ff2a10', blood=1.0, skullbelt=True),
 'necrolord': B0(skin='bone', cloth='#181224', head='skull', helmk='crown', torso='robe', robe_over='gold', wp='skullstaff', orb='#60ff80', eye='#60ff80', capec='#1c0c28', gaunt=1, musc=0, extra=lambda S: bone_collar(S), tri=5600),
 'ironcolossus': B0(skin='iron', head='none', helmk='great', torso='heavy', metal='iron', metalc='#50525a', wp='gaxe', bulk=1.35, spikes=2, eye='#ff8020', style='heavy', hunch=.14, skullbelt=True, hs=.95, tri=5600),
 'twinsoul': B0(skin='pale', cloth='#1c2438', head='hoodskull', torso='robe2', wp='scythe', gaunt=.8, musc=0, style='float', eye='#80b8ff', orb='#80b8ff', extra=lambda S: second_head(S)),
 'sunpriest': B0(skin='skin', sc='#a08050', cloth='#a07828', head='none', helmk='barb', torso='robe', robe_over='gold', metal='gold', wp='staff', orb='#ffd040', eye='#ffe890', capec='#7a3010', gaunt=.3, musc=0, extra=lambda S: sun_halo(S)),
 'reaper2': B0(skin='bone', cloth='#0e0c12', head='hoodskull', torso='robe2', wp='scythe', gaunt=1, musc=0, style='float', eye='#ff2828', capec='#0a080e', leg=1.12, tri=5600),
 'voidwalker': B0(skin='starhide', cloth='#120a20', head='hood', torso='robe2', gaunt=.6, musc=0, reach=.5, style='float', arm=1.3, hand=1.45, eye='#d060ff', orb='#a040ff', capec='#0a0614', extra=lambda S: soulgems(S), blood=0),
}
BASE['assassin'] = BASE['blinker']
def pustules(S, n=14, m='orb'):
    h_, t = hz(S), S.B['chest'][0][2]
    for i in range(n): a = i * 2.4; z = h_ + .02 + (i / n) * .42; x, y = cos(a) * .26, sin(a) * .22 - .04; r = .026 + .02 * ((i * 7) % 5) / 5; S.add(ell((x, y, z), r * 1.5), 'flesh', 'spine' if z < t else 'chest', k=.03); S.add(ell((x * 1.08, y * 1.08 - .005, z), r), m, 'spine' if z < t else 'chest', k=.002)
def bodychains(S): n_ = P_(S.B, 'neck')[2]; chains(S, [(.18, -.06, n_ - .05), (.04, -.16, n_ - .22), (-.12, -.14, n_ - .4), (-.17, .02, n_ - .5)], 'rust', 'chest', .024, .008); chains(S, [(-.18, -.06, n_ - .05), (-.02, -.165, n_ - .26), (.13, -.13, n_ - .42)], 'rust', 'chest', .024, .008); [S.mir(lambda s: torus(tuple(P_(S.B, 'hand_L') * V(s, 1, 1)), .042, .014, (0, -s * .5, 0)), 'rust', 'fore_#', k=.004)]
def stitches(S):
    t = S.B['chest'][0][2]
    for j, (x0, z0, x1, z1) in enumerate(((-.1, t + .22, .12, t - .1), (.02, t - .05, -.12, t - .28))):
        for i in range(8): u = i / 7; x, z = x0 + (x1 - x0) * u, z0 + (z1 - z0) * u; y = -.23 - .06 * (z < t); S.add(rcone((x - .03, y + .05, z + .012), (x + .03, y + .05, z - .012), .007, .007), 'dark', 'chest' if z > t else 'spine', k=.003)
def extra_arm(S):
    a = P_(S.B, 'arm_L') + V(-.03, .1, -.02); S.add(path([a, a + V(.12, .16, .12), a + V(.2, .05, .3), a + V(.22, -.06, .36)], [.06, .045, .036, .03]), 'flesh', 'clav_L', k=.03, d=wrinkle(.005, 18)); [S.add(rcone(a + V(.22, -.06, .36), a + V(.22 + .04 * (i - 1.5), -.12, .43 - .02 * abs(i - 1.5)), .014, .005), 'flesh', 'clav_L', k=.01) for i in range(4)]
def clock_ring(S): n_ = P_(S.B, 'neck')[2] + .1; S.add(torus((0, .17, n_), .27, .014, (pi / 2, 0, 0)), 'gold', 'chest', k=.003); S.add(torus((0, .17, n_), .2, .008, (pi / 2, 0, 0)), 'gold', 'chest', k=.003); [S.add(rcone((cos(a) * .2, .17, n_ + sin(a) * .2), (cos(a) * (.31 if i % 3 == 0 else .27), .17, n_ + sin(a) * (.31 if i % 3 == 0 else .27)), .012, .008), 'gold', 'chest', k=.003) for i, a in enumerate(np.linspace(0, T2, 12, endpoint=False))]; S.add(rcone((0, .165, n_), (.1, .165, n_ + .13), .011, .004), 'orb', 'chest', k=.002)
def rune_halo(S): n_ = P_(S.B, 'neck')[2] - .1; [S.add(rbox((cos(a) * .4, sin(a) * .4 + .02, n_ + .05 * sin(a * 3)), (.045, .009, .07), .006, (0, .15 * sin(i), a + pi / 2)), 'orb' if i % 2 else 'stone', 'chest', k=.002) for i, a in enumerate(np.linspace(0, T2, 7, endpoint=False))]
def thorns(S, m='iron', n=22):
    n_, h_ = P_(S.B, 'neck')[2], hz(S)
    for i in range(n): a = i * 2.4; z = h_ + (n_ - h_) * (i / n); r = .15 if z < h_ + .3 else .175; d = V(cos(a), sin(a) * .8, .25); S.add(rcone(V(0, .0, z) + d * r, V(0, 0, z) + d * (r + .12), .016, .001), m, 'chest' if z > S.B['chest'][0][2] else 'spine', k=.006)
def soulgems(S): n_ = P_(S.B, 'neck')[2]; [S.add(ell((x, -.155, n_ - .12 - .05 * j), .026), 'orb', 'chest', k=.004) for j, x in enumerate((0, .05, -.05, 0))]; [S.mir(lambda s: path([tuple(P_(S.B, 'arm_L') * V(s, 1, 1) + V(0, .05, .02)), tuple(P_(S.B, 'arm_L') * V(s, 1, 1) + V(s * (.1 + .07 * i), .16, .14 + .08 * i)), tuple(P_(S.B, 'arm_L') * V(s, 1, 1) + V(s * (.16 + .1 * i), .2, .02 + .22 * i))], [.022, .016, .001]), 'cloth', 'clav_#', k=.02) for i in range(3)]
def icespikes(S, m='ice', n=9):
    n_ = P_(S.B, 'neck')[2]
    for i in range(n): a = .1 + i / (n - 1) * (pi - .2); d = V(cos(a), .55 * sin(a), 0); S.add(rcone(V(0, .03, n_ - .06) + d * .12, V(0, .08, n_ + .12 + .16 * sin(a) + .05 * (i % 2)) + d * .3, .035, .001), m, 'chest', k=.01)
def second_head(S):
    B = S.B; o = B['head']; off_ = V(.13, .02, -.03); B['head'] = (tuple(P_(B, 'head') + off_), o[1], o[2]); skull(S, 'bone', .85, .9, eyes=.015); B['head'] = o
def sun_halo(S): n_ = P_(S.B, 'neck')[2] + .16; S.add(torus((0, .14, n_), .2, .016, (pi / 2, 0, 0)), 'gold', 'chest', k=.004); [S.add(rcone((cos(a) * .2, .14, n_ + sin(a) * .2), (cos(a) * (.36 if i % 2 else .28), .14, n_ + sin(a) * (.36 if i % 2 else .28)), .022, .001), 'gold', 'chest', k=.006) for i, a in enumerate(np.linspace(0, T2, 16, endpoint=False))]
for t, d in BASE.items(): C[t] = H(**d)
G_ = {'wraith': ('wraith', '#7a98b0', '#e0ffff'), 'nightghost': ('drowned', '#80a8d0', '#ffffff'), 'bloodghost': ('chains', '#d04040', '#ffe0a0'), 'banshee': ('banshee', '#c0b0e0', '#ffffff'), 'frostwraith': ('wraith', '#a8e0f0', '#e0ffff'), 'stormling': ('wraith', '#70b8f0', '#ffffa0'), 'prism': ('chains', '#d898f0', '#ffffff')}
for i, (t, g) in enumerate(G_.items()): C[t] = ghost(*g, seed=i)
C['wolf'] = creature('beast', '#4a4a50', eye='#ffc030', gaunt=.8); C['cow'] = creature('beast', '#5a4030', bull=1, gaunt=.45, eye='#ff3018', blood=.4); C['bat'] = creature('bat', '#3c2830', eye='#ff4030'); C['spider'] = creature('spider', '#2c2a22', orb='#90f030', eye='#ff3020'); C['crawler'] = creature('spider', '#a89888', bodym='pale', orb='#d84848', eye='#ff3020', fat=.6, hairy=0, blood=.8, corpse=True)
C['scorp'] = creature('scorp', '#8a6434', eye='#ff5020', orb='#c0ff40', hairy=0); C['plant'] = creature('plant', '#3c5c28', eye='#ffe040', blood=.2); C['blob'] = creature('blob', '#8a8448', eye='#ffffa0', orb='#d0e040', blood=.5)

# ================================================= 亜種（112種）：元の姿に色・頭・武器・体格を重ねる
def load_vars():
    ns = {'C': lambda h: ('C', h)}; ns['H'] = None; src = open('/tmp/claude-0/s/692041324091/scratchpad/gen/vars.py').read(); exec(src, ns); return ns['V']
def var(i, base, rd):
    kind, p = rd; col = lambda k: p[k][1] if k in p else None; hs_ = zlib.crc32(i.encode())
    if kind == 'ghost':
        k = {'poltergeist': 'chains', 'drowned': 'drowned', 'weeper': 'banshee', 'lanternghost': 'lantern', 'soulflame': 'wraith', 'hungryghost': 'drowned', 'widowghost': 'bride', 'drownedchild': 'child', 'crimsonshade': 'banshee', 'frostbanshee': 'banshee', 'goldspirit': 'bride', 'ghostcow': 'cow'}.get(i, ['wraith', 'chains', 'drowned'][hs_ % 3])
        if k == 'cow': return creature('beast', col('col'), bull=1, gaunt=.8, gh=True, eye='#ffffff')
        return ghost(k, col('col'), '#ffffff' if i not in ('sorrowshade', 'voidshade', 'smokeghost') else '#ff5040', seed=hs_ % 97)
    if kind == 'beast': return creature('beast', col('col'), eye=col('eye') or '#ff6020', bull=1 if p.get('horns') else 0, gaunt=[.5, .8, 1.0][hs_ % 3] if not p.get('horns') else .3, bodym={'bonewolf': 'bone', 'ironcow': 'iron', 'ashwolf': 'magma', 'frostwolf': 'fur'}.get(i, 'fur'), spikes={'frostwolf': 'ice', 'bonewolf': 'bone', 'direwolf': 'horn', 'ironcow': 'iron'}.get(i), horns=2 if i == 'bull' else 1, blood={'bloodhound': 1.0}.get(i, .3), seed=hs_ % 97)
    if kind == 'spider': return creature('spider', col('col'), orb=col('acc') or '#ff4040', eye='#ff3020', bodym={'bonespider': 'bone', 'frostspider': 'frostrock', 'lavaspider': 'magma', 'rotcrawler': 'rot'}.get(i, 'chitin'), skullback=i in ('bonespider', 'widow'), corpse=i in ('broodmother', 'rotcrawler'), fat=1.25 if i == 'broodmother' else (.65 if base == 'crawler' else 1.0), hairy=0 if i in ('bonespider', 'frostspider', 'lavaspider') else 1, seed=hs_ % 97)
    if kind == 'bat': return creature('bat', col('col'), eye='#ff5030' if i != 'frostbat' else '#80f0ff', mem=col('col'), bodym='magma' if i == 'firebat' else 'fur', mats={'magma': MATS['magma']}, seed=hs_ % 97)
    d = dict(BASE.get(base, BASE['zombie'])); d['seed'] = hs_ % 97
    d['eye'] = col('eye') or d.get('eye', '#ff5020')
    if col('orb'): d['orb'] = col('orb')
    if col('skin') and d.get('skin') not in ('bone',): d['sc'] = col('skin')
    if d.get('skin') == 'bone' and col('skin'): d['mats'] = {**(d.get('mats') or {}), 'bone': pair(col('skin'), .42) + MATS['bone'][2:]}
    if col('cloth'): d['cloth'] = col('cloth')
    if col('armor'): d['metalc'] = col('armor')
    if col('cape'): d['capec'] = col('cape')
    if col('hair'): d['hairc'] = col('hair')
    if p.get('robe') and d.get('torso') not in ('robe', 'robe2'): d['torso'] = 'robe'
    if p.get('legarmor') or (p.get('armor') and p.get('breast', True)): d['torso'] = 'plate' if d.get('bulk', 1) < 1.3 else 'heavy'; d['metal'] = d.get('metal') or 'iron'
    he = p.get('helm')
    if he == 1: d['head'] = 'skull' if base in ('skeleton', 'necrolord') else 'none'; d['helmk'] = ['great', 'barb'][hs_ % 2]; d['horns'] = [None, None, 1, 2][hs_ // 7 % 4]
    elif he == 2: d['head'] = 'hood' if d.get('skin') != 'bone' else 'hoodskull'; d['helmk'] = None; d['horns'] = None
    elif he == 3: d['horns'] = [1, 2, 3][hs_ % 3]; d['head'] = d['head'] if d['head'] not in ('none', 'hood') else 'rot'
    elif he == 4: d['head'] = ['skull', 'hoodskull'][hs_ % 2] if p.get('robe') else 'skull'; d['helmk'] = None
    elif he == 5: d['head'] = 'plague' if i in ('crowman', 'gasman', 'plagueseer', 'leechpriest') else 'sack'; d['helmk'] = None; d['horns'] = None
    elif he == 0 and d['head'] in ('none', 'hood', 'hoodskull', 'sack'): d['head'] = 'rot'; d['headk'] = dict(hair=12, jaw=.8)
    if he == 0 and d['head'] == 'rot' and col('hair'): d['headk'] = {**(d.get('headk') or {}), 'hair': 14}
    w = p.get('wpn')
    if w: d['wp'], d['wn'] = {'sword': ['sword', 'great'][hs_ // 3 % 2] if not p.get('shield') else 'sword', 'axe': ['axe', 'gaxe'][hs_ // 3 % 2], 'staff': ['staff', 'skullstaff', 'scythe'][hs_ // 5 % 3], 'none': None}.get(w, w), 'L' if w == 'bow' else 'R'
    if d.get('wp') in ('great', 'gaxe', 'bow', 'scythe'): d['off'] = None
    d['shieldk'] = ['kite', 'round'][hs_ % 2] if p.get('shield') else None
    if p.get('spikes'): d['spikes'] = 3
    if p.get('reach') and not d.get('wp'): d['reach'] = max(d.get('reach', 0), .55)
    if 'bulk' in p and base not in ('mage',): d['bulk'] = float(np.clip(p['bulk'] * (.95 if p['bulk'] > 1 else 1.0), .84, 1.7))
    d['hunch'] = d.get('hunch', .12) + (hs_ % 5 - 2) * .03; d.update(OVR.get(i, {})); return H(**d)
OVR = {'burnedzombie': dict(skin='magma', sc=None, headk=dict(jaw=1.0)), 'drownedzombie': dict(blood=.1, headk=dict(hair=18, jaw=1.2)), 'giantzombie': dict(belly=.8), 'graveman': dict(torso='coat', off='lantern', orb='#ffd070'), 'iceminer': dict(skin='frostrock', extra=lambda S: pustules(S, 12, 'orb'), orb='#80e8ff'), 'firebomber': dict(orb='#ffa020'), 'gasman': dict(orb='#b0ff30'), 'shadowblinker': dict(skin='starhide'), 'sirenblinker': dict(head='banshee' if False else 'face', headk=dict(hair='long', fem=True), torso='loin', gaunt=.1), 'faceless2': dict(head='blank', headk=dict(long=.4), torso='robe', extra=lambda S: None), 'faceless3': dict(torso='robe', head='blank', robe_over='cloth2', cloth2='#5a1018'), 'clown': dict(head='doll', horns=None, headk=dict(long=.16)), 'puppet': dict(extra=lambda S: bodychains(S)), 'stonegargoyle': dict(), 'emberlord': dict(helmk='crown'), 'frostknight': dict(**{**dict(skin='iron', head='none', helmk='great', torso='plate', metal='steel', wp='sword', shieldk='kite', extra=lambda S: icespikes(S), style='hero', blood=0)}), 'thornknight': dict(extra=lambda S: thorns(S)), 'hollowknight': dict(helmk='great', horns=3), 'sunknight': dict(torso='plate', metal='gold', helmk='great', head='none', robe_over=None), 'lichguard': dict(helmk='crown', head='skull', torso='robe'), 'nunghoul': dict(head='hood', wp='mace'), 'deathherald': dict(wp='scythe'), 'soulreaper': dict(wp='scythe', reach=0), 'manadevourer': dict(head='sack'), 'mutant': dict(extra=lambda S: (extra_arm(S), pustules(S, 8, 'fat'))), 'lostmaiden': dict(head='rot', headk=dict(hair=26, jaw=1.3), horns=None, wp=None, torso='robe', reach=.7, skin='pale'), 'witchhunter': dict(head='plague', torso='coat', wp='sword', off='lantern', orb='#ffc060'), 'lampman': dict(head='hoodskull', off='lantern', wp='dagger', torso='robe'), 'stitched': dict(extra=lambda S: (stitches(S), extra_arm(S))), 'boneturret': dict(skin='bone', mats={}), 'fleshweaver': dict(off='dagger'), 'royalmummy': dict(torso='wrap', helmk='crown', head='rot', extra=lambda S: None, metal='gold', wp='staff', reach=0), 'sandmummy': dict(torso='wrap', head='rot'), 'yetiking': dict(helmk='crown', torso='none', horns=2), 'blackyeti': dict(torso='none', horns=3), 'chainskel': dict(extra=lambda S: bodychains(S)), 'skelcaptain': dict(horns=2), 'executioner': dict(head='sack', wp='gaxe', torso='loin', off=None), 'flayer': dict(off='chainhook', blood=1.0), 'ogre': dict(horns=2), 'warddedguard': dict(shieldk='kite', wp='staff')}
VBASE = {}
for (i, n, b, *_r, rd, band) in load_vars(): C['v_' + i] = var(i, b, rd); VBASE['v_' + i] = b

# ================================================= ボス（専用モデル）
big = dict(tri=11000, tex=1024, h=.0125)
def antlers(S, m='bark', sc=1.0):
    c = _hc(S)
    for s in (1, -1):
        P = [c + V(s * .05, .0, .07), c + V(s * .16, .03, .2) * sc, c + V(s * .30, .0, .3) * sc, c + V(s * .34, -.06, .5) * sc]; S.add(path(P, [.04, .034, .026, .004]), m, 'head', k=.02)
        for i, (q, v) in enumerate(((P[1], V(s * .02, -.1, .2)), (P[1], V(s * .2, .04, .05)), (P[2], V(s * .18, .02, .12)), (P[2], V(-s * .02, .06, .22)))): S.add(path([q, q + v * .6 * sc, q + (v + V(0, -.03, .06)) * sc], [.026, .017, .002]), m, 'head', k=.015)
def treant(S):
    antlers(S); n_, h_ = P_(S.B, 'neck')[2], hz(S); bk = lambda p: .02 * (np.abs(fbm(p * V(1, 1, .3), 10, 3) - .5) * -4 + .6)
    for i in range(16): a = i * 2.4; z = h_ + (n_ - h_) * (i / 16); d = V(cos(a), sin(a) * .8, .5); S.add(path([V(0, .02, z) + d * .16, V(0, .02, z) + d * .32, V(0, .0, z + .08) + d * (.42 + .12 * (i % 3))], [.045, .028, .002]), 'bark', 'chest' if z > S.B['chest'][0][2] else 'spine', k=.04, d=bk)
    for n, s in (('L', 1), ('R', -1)):
        w = P_(S.B, 'hand_' + n); [S.add(path([w, w + V(s * .05 + (i - 2) * .035, -.05 + .03 * (i % 2), -.16), w + V(s * .06 + (i - 2) * .06, -.10, -.36)], [.035, .024, .002]), 'bark', 'hand_' + n, k=.02) for i in range(5)]; f = P_(S.B, 'foot_' + n); [S.add(path([f + V(0, 0, .05), f + V(cos(a) * .14, sin(a) * .14, -.02), f + V(cos(a) * .28, sin(a) * .28, -.08)], [.05, .035, .005]), 'bark', 'foot_' + n, k=.03) for a in np.linspace(0, T2, 7, endpoint=False)]
        a = P_(S.B, 'arm_' + n); S.add(ell(a + V(s * .02, .02, .05), (.13, .13, .08)), 'moss', 'arm_' + n, k=.03, d=lumpy(.03, 8))
    S.add(ell((0, -.17, S.B['chest'][0][2] + .06), (.055, .08, .10)), 'dark', 'chest', k=.02, sub=True); S.add(ell((0, -.10, S.B['chest'][0][2] + .06), (.035, .03, .06)), 'orb', 'chest', k=.002)
def candles(S, n=5):
    for q, s in (('L', 1), ('R', -1)):
        a = P_(S.B, 'arm_' + q)
        for i in range(n): x = a + V(s * (-.06 + .05 * (i % 3)), .06 - .05 * (i // 2), .06); L = .06 + .05 * ((i * 3) % 4) / 3; S.add(rcone(x, x + V(0, 0, L), .019, .017), 'bone', 'clav_' + q, k=.012); S.add(rcone(x + V(0, 0, L + .008), x + V(0, 0, L + .045), .011, .002), 'orb', 'clav_' + q, k=.001)
def bull_head(S):
    import crea; h = P_(S.B, 'head'); T = Sculpt(beast_bones(1), S.h, S.mats); n0 = len(T.P); beast(T, 1, m='fur', gaunt=0, mane=0, wound=False, horns=2); o = P_(T.B, 'head'); 
    for q in T.P:
        if q['bone'] in ('head', 'jaw'):
            f = q['f']; dl = h + V(0, .04, .05) - o; k = 1.05; c = o
            S.P.append(dict(q, f=(lambda f, dl: lambda p: f((p - (o + dl)) / k + o) * k)(f, dl), lo=(q['lo'] - o) * k + o + dl, hi=(q['hi'] - o) * k + o + dl))
    S.add(rcone(h + V(0, .05, -.08), h + V(0, -.02, .05), .12, .11), 'fur', 'neck', k=.05, d=fur(.02, 15))
def pharaoh(S):
    c = _hc(S); S.add(ell(tuple(c + V(0, .03, .03)), (.115, .115, .125)), 'gold', 'head', k=.01, d=lambda p: .005 * np.sin(p[..., 0] * 160)); S.mir(lambda s: rcone(tuple(c + V(s * .09, .0, .02)), tuple(c + V(s * .125, -.05, -.24)), .045, .035), 'gold', 'head', k=.03, d=lambda p: .005 * np.sin(p[..., 2] * 140)); S.add(path([tuple(c + V(0, -.10, .10)), tuple(c + V(0, -.15, .15)), tuple(c + V(0, -.13, .22)), tuple(c + V(0, -.18, .24))], [.02, .02, .024, .006]), 'gold', 'head', k=.01); S.add(ell(tuple(c + V(0, -.10, .0)), (.075, .09, .10)), 'dark', 'head', k=.01, sub=True); n_ = P_(S.B, 'neck')[2]; S.add(torus((0, -.0, n_ - .05), .15, .04, (.25, 0, 0), (1.05, .95, .6)), 'gold', 'chest', k=.01, d=lambda p: .006 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 40)); S.add(ell((0, -.165, n_ - .12), .03), 'orb', 'chest', k=.003)
def crystals(S, m='crystal', n=16, L=.26, bones_=None):
    n_, h_ = P_(S.B, 'neck')[2], hz(S)
    for i in range(n): a = .15 + (i * 2.4) % (pi - .3); z = h_ + .1 + (n_ - h_) * (i / n); d = V(cos(a), sin(a) * .9, .55); l = L * (.6 + .7 * ((i * 5) % 7) / 7); o = V(0, .02, z) + d * .13; S.mesh(m_lathe([(0, .034), (.7, .03), (1, .002)], 6, tuple(o), tuple(o + d / np.linalg.norm(d) * l)), m, 'chest' if z > S.B['chest'][0][2] else 'spine')
def bonearmor(S, b=1.4):
    n_ = P_(S.B, 'neck')[2]
    for i in range(4): S.mir(lambda s: path([(s * .02, -.2 * b + .02, n_ - .1 - i * .07), (s * .14 * b, -.15 * b, n_ - .08 - i * .07), (s * .2 * b, -.0, n_ - .1 - i * .07)], [.018, .02, .012]), 'bone', 'chest', k=.01)
    for n, s in (('L', 1), ('R', -1)): skull_ornament(S, P_(S.B, 'arm_' + n) + V(s * .03, -.03, .06), 2.7, 'arm_' + n); [S.add(rcone(P_(S.B, 'arm_' + n) + V(s * .06 * i, .03, .08), P_(S.B, 'arm_' + n) + V(s * (.1 + .1 * i), .05, .30 - .06 * i), .026, .001), 'bone', 'arm_' + n, k=.01) for i in range(3)]
def arachne(S): pass
def spider_queen(name, out):   # 沼の母：蜘蛛の体に女の上半身
    reset(); import sc, hum, crea; r = np.random.default_rng(5); sc.RNG = hum.RNG = crea.RNG = r; Bb = bug_bones(sp=1.15); H0 = bones(arm=1.2); dz = -.40; dy = -.24; B = dict(Bb); del B['head'], B['fg_L'], B['fg_R']
    for b in ('spine', 'chest', 'neck', 'head', 'jaw', 'clav_L', 'arm_L', 'fore_L', 'hand_L', 'clav_R', 'arm_R', 'fore_R', 'hand_R'): h_, t_, p = H0[b]; B[b] = (off(h_, 0, dy, dz), off(t_, 0, dy, dz), 'body' if b == 'spine' else p)
    h_, t_, p = H0['hips']; B['hips'] = (off(h_, 0, dy, dz), off(t_, 0, dy, dz), 'body'); B = {k: B[k] for k in ['body', 'hips'] + [k for k in B if k not in ('body', 'hips')]}; B['spine'] = (B['spine'][0], B['spine'][1], 'hips'); B['fg_L'] = ((.05, -.3, .4), (.05, -.38, .22), 'body'); B['fg_R'] = ((-.05, -.3, .4), (-.05, -.38, .22), 'body'); Bq = dict(B); Bq['head'] = Bb['head']
    M = {'glow': glowc('#c0ff40') + MATS['glow'][2:], 'orb': glowc('#a0f030') + MATS['orb'][2:], 'hair': ((.03, .045, .025), (.012, .018, .01), .5, 0, 0, (.3, 0, 0, .8))}; recol(M, 'pale', '#8a9a80'); recol(M, 'chitin', '#2a3020'); S = Sculpt(Bq, .0125, M); bug(S, corpse=True, fat=1.3, eyes=0)
    for q in S.P: q['bone'] = 'body' if q['bone'] == 'head' else q['bone']
    S.B = B; body(S, 'pale', .95, .55, .2, legs=False, hand=1.5); rotface(S, 'pale', jaw=1.4, eyes=.017); strands(S, 34, 1.03, .55, cap=True); S.add(rcone((0, dy, .52), (0, dy, .7), .16, .12), 'chitin', 'hips', k=.06); bone_collar(S)
    def an(arm):
        a1 = bug_anims(); acts0 = {}; a1(arm); hum_ = anims('normal', '', .1, .4)   # 蜘蛛の動きに上半身を足す
        for nm in ('idle', 'walk', 'attack', 'cast', 'death'): acts0[nm] = bpy.data.actions[nm]; acts0[nm].name = 'x_' + nm
        hum_(arm)
        for nm, src in acts0.items():
            dst = bpy.data.actions[nm]; keep = [b for b in Bb if b in B and b != 'head']; sfc = _fcs(src); L0 = src.frame_range[1]; L1 = dst.frame_range[1]; cb = _bag(dst)
            for fc in list(cb.fcurves):
                if any('"%s"' % b in fc.data_path for b in keep) or '"hips"' in fc.data_path: cb.fcurves.remove(fc)
            for fc in sfc:
                if not any('"%s"' % b in fc.data_path for b in keep): continue
                n = cb.fcurves.new(fc.data_path, index=fc.array_index); [n.keyframe_points.insert(1 + (k.co[0] - 1) * (L1 - 1) / (L0 - 1), k.co[1]) for k in fc.keyframe_points]
            bpy.data.actions.remove(src)
    finish(S, name, out, 11000, 1024, make_arm(B), an, blood=.4)
def _bag(a): return a.layers[0].strips[0].channelbags[0] if hasattr(a, 'layers') and len(a.layers) else a
def _fcs(a): return list(_bag(a).fcurves)
spider_queen.kind = 'spider'
C['boss_1'] = H('bark', '#5a4a34', head='rot', headk=dict(jaw=1.4), torso='none', bulk=1.45, gaunt=.1, musc=.6, arm=1.4, hand=1.2, hunch=.3, style='heavy', eye='#ffb020', orb='#ff9a20', extra=treant, blood=0, **big)
C['boss_2'] = H('pale', '#8a8a7c', head='rot', headk=dict(jaw=1.2, hair=30), torso='robe', cloth='#2c2a26', wp='scythe', wmat='rust', off='lantern', orb='#90ffb0', eye='#90ffb0', capec='#1c1a18', gaunt=.8, musc=0, hunch=.5, skullbelt=True, extra=lambda S: (candles(S), bone_collar(S)), blood=.4, **big)
C['boss_3'] = H('rot', '#8a8a5c', head='rot', headk=dict(jaw=1.2), helmk='crown', torso='rags', cloth='#4a2430', capec='#4a1024', wp='gaxe', wmat='rust', bulk=1.7, belly=2.0, gaunt=0, musc=.4, hunch=.18, style='heavy', eye='#ffe040', extra=lambda S: (stitches(S), pustules(S, 12, 'fat'), extra_arm(S)), blood=.9, hs=.95, **big)
C['boss_4'] = creature('scorp', '#a07a40', eye='#ff4010', orb='#ffb020', hairy=0, tri=11000, tex=1024, h=.0115, sp=1.1, extra=lambda S: (skull_ornament(S, (0, .0, .42), 3.6, 'body'), [S.add(rcone((x * .13, y, .36), (x * .28, y + .06, .54), .028, .001), 'horn', 'body', k=.01) for x in (-1, 1) for y in (-.1, .02, .14)]))
C['boss_5'] = H('rot', '#7a684a', head='rot', headk=dict(jaw=1.1), torso='wrap', wp='skullstaff', wmat='gold', eye='#40f0ff', orb='#40f0ff', capec='#3a2a58', gaunt=.6, musc=0, hunch=.1, style='hero', extra=pharaoh, blood=.1, leg=1.1, **big)
C['boss_6'] = H('skin', '#8a6a58', head='rot', headk=dict(jaw=1.0, nose=True), horns=2, torso='loin', cloth='#40301f', wp='club', bulk=1.65, belly=.9, gaunt=0, musc=1.2, hunch=.3, style='heavy', eye='#ff7a20', skullbelt=True, extra=bonearmor, blood=.8, hs=1.0, arm=1.15, **big)
C['boss_7'] = spider_queen
C['boss_8'] = H('bark', '#3c5230', head='skull', headk=dict(jaw=.8), torso='none', bulk=1.3, gaunt=.2, musc=.7, arm=1.35, hunch=.24, style='heavy', eye='#ff50a0', orb='#ff50a0', capec='#2c4020', extra=lambda S: (treant(S), [S.add(path([V(0, .05, 1.35), V(cos(a) * .4, .25, 1.35 + sin(a) * .35), V(cos(a) * .62, .05, 1.3 + sin(a) * .6), V(cos(a) * .7, -.2, 1.2 + sin(a) * .7)], [.05, .036, .024, .002]), 'moss', 'chest', k=.03) for a in np.linspace(.2, pi - .2, 6)]), blood=.2, mats={'bone': ((.36, .38, .22), (.14, .16, .08), .7, 0, 0, (.5, 0, .6, .1))}, **big)
C['boss_9'] = H('pale', '#90a07a', head='skull', headk=dict(jaw=1.0), horns=3, torso='robe', cloth='#20382a', robe_over='gold', wp='skullstaff', orb='#80ff40', eye='#a0ff50', capec='#142418', gaunt=.8, musc=0, hunch=.16, skullbelt=True, extra=lambda S: (bone_collar(S), rune_halo(S), candles(S)), blood=.2, **big)
C['boss_10'] = creature('beast', '#c8d4e0', eye='#50d0ff', gaunt=.3, spikes='ice', tri=11000, tex=1024, h=.0115, mane=1, blood=.35, seed=3)
C['boss_11'] = H('pale', '#a8c4d8', head='face', headk=dict(hair='long', fem=True), hairc='#d8e8f0', torso='robe', cloth='#88b0d0', robe_over='ice', wp='staff', orb='#a0f0ff', eye='#80e8ff', capec='#c0d8ec', gaunt=.45, musc=0, hunch=.04, style='float', bulk=.96, extra=lambda S: (icespikes(S, n=13), icecrown(S)), blood=0, leg=1.12, **big)
C['boss_12'] = H('bone', head='skull', headk=dict(jaw=.6), helmk=None, horns=3, torso='heavy', metal='iron', metalc='#48506a', wp='great', wmat='iron', capec='#24304c', gaunt=1, musc=0, spikes=3, eye='#60c8ff', hunch=.1, style='hero', extra=lambda S: icespikes(S, 'ice', 7), blood=.2, leg=1.08, **big)
C['boss_13'] = H('magma', '#38302c', head='skull', headk=dict(jaw=1.0), horns=2, torso='none', bulk=1.8, gaunt=0, musc=1.2, belly=.2, arm=1.25, leg=.9, hand=1.5, hunch=.36, style='heavy', eye='#ffd040', orb='#ff7a10', mats={'bone': MATS['magma']}, extra=lambda S: crystals(S, 'magma', 14, .3), blood=0, reach=.1, hs=1.2, **big)
C['boss_14'] = H('pale', head='none', helmk='great', torso='heavy', metal='gold', metalc='#a88a4c', wp='great', wmat='steel', capec='#2c0c10', wingk=('bone', 1.15), eye='#ff3020', orb='#ff3020', hunch=.08, style='hero', extra=lambda S: sun_halo(S), blood=.7, leg=1.08, **big)
C['boss_15'] = H('flesh', '#5a1a16', head='rot', headk=dict(jaw=1.1), horns=2, torso='pauld', metal='iron', cloth='#1c0a0a', wp='great', wmat='magma', wingk=('leather', 1.35), bulk=1.5, gaunt=0, musc=1.2, spikes=3, hunch=.18, style='heavy', eye='#ffb020', orb='#ff5010', skullbelt=True, extra=lambda S: (horn(S, 3, 1.35), crystals(S, 'magma', 10, .2)), blood=.4, hand=1.35, leg=1.08, **big)
C['boss_16'] = creature('beast', '#3a3058', bodym='starhide', bull=1, horns=2, eye='#e080ff', gaunt=.1, spikes='crystal', tri=11000, tex=1024, h=.0125, mane=0, wound=False, blood=0, seed=9)
C['boss_17'] = H('steel', head='none', helmk='great', torso='plate', metal='steel', metalc='#c8d0f0', wp='great', wmat='crystal', capec='#3a3068', eye='#ffffff', orb='#c0a0ff', style='float', hunch=.02, extra=lambda S: (rune_halo(S), crystals(S, 'crystal', 12, .3), clock_ring(S)), blood=0, dirt=.15, leg=1.12, **big)
C['boss_18'] = H('bone', head='skull', headk=dict(jaw=.9), helmk='crown', horns=3, torso='heavy', metal='iron', metalc='#2c2438', wp='scythe', wmat='steel', capec='#3a0c34', wingk=('bone', 1.3), eye='#c050ff', orb='#c050ff', gaunt=1, musc=0, spikes=3, hunch=.1, style='hero', skullbelt=True, extra=lambda S: (bone_collar(S), crystals(S, 'crystal', 8, .22)), blood=.2, bulk=1.12, leg=1.12, **big)
C['boss_cow'] = H('fur', '#4a3020', head='none', torso='heavy', metal='gold', metalc='#8a6a30', wp='gaxe', wmat='iron', capec='#5a1014', bulk=1.5, spikes=2, eye='#ff3018', hunch=.2, style='heavy', extra=bull_head, blood=.6, **big)
C['boss_ghost'] = H('bone', head='skull', headk=dict(jaw=.7), torso='coat', cloth='#182430', wp='scythe', off='lantern', orb='#70ffb0', eye='#70ffb0', capec='#101a24', gaunt=1, musc=0, hunch=.12, style='float', extra=lambda S: conductor(S), blood=.1, leg=1.1, **big)
def icecrown(S): c = _hc(S); [S.add(rcone(tuple(c + V(cos(a) * .085, sin(a) * .1, .08)), tuple(c + V(cos(a) * .13, sin(a) * .15, .2 + .1 * (i % 2))), .018, .001), 'ice', 'head', k=.006) for i, a in enumerate(np.linspace(0, T2, 11, endpoint=False))]
def conductor(S): c = _hc(S); S.add(rcone(tuple(c + V(0, .01, .085)), tuple(c + V(0, .02, .16)), .1, .118), 'cloth', 'head', k=.008); S.add(torus(tuple(c + V(0, .01, .085)), .1, .012), 'gold', 'head', k=.003); S.add(ell(tuple(c + V(0, -.12, .078)), (.075, .06, .01), (.2, 0, 0)), 'dark', 'head', k=.006); S.add(ell(tuple(c + V(0, -.105, .125)), (.022, .01, .022)), 'gold', 'head', k=.003); n_ = P_(S.B, 'neck')[2]; [S.mir(lambda s: ell((s * .05, -.14, n_ - .12 - i * .085), (.013, .01, .013)), 'gold', 'chest' if i < 3 else 'spine', k=.002) for i in range(5)]
# ================================================= イベントの人影など
C['ev_girl'] = H('pale', '#c8c0bc', head='rot', headk=dict(jaw=1.5, hair=34), hairc='#0c0a0c', torso='robe', cloth='#b8b4b0', gaunt=.6, musc=0, leg=.72, arm=.95, hs=1.35, hunch=.42, eye='#ff2020', blood=.8, reach=.0, tri=4600)
C['ev_shadow'] = H('dark', head='blank', torso='robe2', cloth='#08070b', gaunt=.8, musc=0, arm=1.5, hand=1.7, leg=1.15, style='float', reach=.35, eye='#ff2020', blood=0, mats={'pale': ((.10, .095, .11), (.03, .03, .04), .7, 0, 0, (.4, 0, .5, 0))}, extra=lambda S: S.mir(lambda s: ell(tuple(_hc(S) + V(s * .036, -.086, .035)), .017), 'glow', 'head', k=.001))
C['ev_lantern'] = H('bone', head='hoodskull', torso='robe', cloth='#181822', off='lantern', off_n='R', orb='#b0ff70', eye='#b0ff70', gaunt=1, musc=0, hunch=.34, blood=0)
C['ev_wander'] = H('pale', head='hood', torso='robe', cloth='#30303c', wp='staff', orb='#c0d8ff', eye='#c0d8ff', capec='#22222c', gaunt=.5, musc=0, hunch=.3, blood=0)
C['ev_ancestor'] = ghost('chains', '#8a70d0', '#ffffff', seed=41)
C['ev_horse'] = creature('beast', '#90b0e0', horse=1, gh=True, gaunt=.7, eye='#ffffff')
def headless(S):
    y = -.02; z = 1.12; c = lambda a, b, r0, r1, m, d=None, k=.02: S.add(rcone(a, b, r0, r1), m, 'spine', k=k, d=d); lp = lumpy(.004, 11)
    S.add(ell((0, y, z + .38), (.19, .14, .2)), 'iron', 'spine', k=.02, d=lp); c((0, y, z), (0, y, z + .25), .14, .13, 'mail'); S.add(torus((0, y, z + .57), .075, .022, None, (1.1, 1, 1)), 'iron', 'spine', k=.01); S.add(ell((0, y, z + .60), (.06, .055, .05)), 'flesh', 'spine', k=.01); [S.add(rcone((x * .03, y, z + .62), (x * .06, y + .02, z + .78 + .06 * (x == 0)), .024, .001), 'glow', 'spine', k=.01) for x in (-1, 0, 1)]
    for s in (1, -1): c((s * .09, y, z), (s * .25, y - .16, z - .08), .09, .075, 'iron', lp); c((s * .25, y - .16, z - .08), (s * .26, y - .08, z - .5), .06, .05, 'iron', lp); c((s * .26, y - .08, z - .52), (s * .26, y - .24, z - .55), .045, .035, 'iron'); [S.add(ell((s * (.2 + .02 * i), y, z + .52 - .04 * i), (.09, .09, .045), (0, s * .5, 0)), 'iron', 'spine', k=.004) for i in range(3)]
    c((.2, y, z + .48), (.32, y - .12, z + .28), .05, .045, 'iron'); c((.32, y - .12, z + .28), (.22, y - .34, z + .22), .045, .035, 'iron'); c((-.2, y, z + .48), (-.38, y - .02, z + .56), .05, .045, 'iron'); c((-.38, y - .02, z + .56), (-.42, y - .10, z + .82), .045, .035, 'iron'); skull_ornament(S, (.2, y - .42, z + .2), 2.0, 'spine')
    S.mesh(m_blade([(-.045, .06), (-.05, .5), (-.04, .8), (0, .95), (.04, .8), (.05, .5), (.045, .06)], .011, .35, TR((-.42, y - .10, z + .84), (.5, -.2, 0))), 'steel', 'spine'); g = shell(z + .56, .17, .36, .95, y + .17, .03, .2, .018, 3, .05, 5, .35); S.add(g, 'cloth2', 'spine', k=.01)
C['ev_headless'] = creature('beast', '#1c1a1e', horse=1, gaunt=.8, eye='#ff5020', tri=9000, tex=1024, h=.012, extra=headless, mats={'cloth2': ((.18, .02, .02), (.06, .01, .01), .9, 0, 0, (.35, 1, 0, 0))}, blood=.4)
if __name__ == '__main__':
    out = '/home/claude/hex86h/godot/assets/m4'; names = sys.argv[1].split(',') if len(sys.argv) > 1 else list(C)
    import traceback
    for n in names:
        if os.path.exists('%s/%s.glb' % (out, n)) and not os.environ.get('FORCE'): continue
        try: C[n](n, out)
        except Exception: print('FAIL', n); traceback.print_exc()
