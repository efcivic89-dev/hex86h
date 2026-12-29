"""新しい職業5つ・追加の技・武器防具・専用装備のデータを、ゲームのデータファイルへ書き足す（何度実行しても同じ結果になる）"""
import re, json, subprocess, os, random
G = '/home/claude/hex86h/godot/'; os.chdir(G)
for f in ('skdata.gd', 'sktree.gd', 'itemdata.gd', 'clsitems.gd', 'gearmap.gd', 'icodata.gd'): open(f, 'w').write(subprocess.run(['git', 'show', '765bae5:godot/' + f], capture_output=True, text=True, check=True).stdout)
J = lambda o: json.dumps(o, ensure_ascii=False)
hexc = lambda h: [round(int(h[i:i + 2], 16) / 255, 3) for i in (1, 3, 5)]
SK, BUFF, PAS, PRE = {}, {}, {}, {}
def sk(id, n, req, d, kind='gx', cast=.6, m=(5, .5), col='#ffe6b2', g=None, pre=None, **x):
    SK[id] = {"n": n, "kind": kind, "req": req, "cast": cast, "m": list(m), "col": hexc(col), "el": x.pop('el', 'phys'), "d": d, **({"g": g} if g else {}), **x}
    if pre: PRE[id] = [[pre, 1]]
def buff(id, n, req, d, col, dur, mods, m=(10, .7), pre=None, **x): sk(id, n, req, d, 'buff', .45, m, col, pre=pre, **x); BUFF[id] = {"col": hexc(col), "dur": list(dur), "mods": {k: list(v) for k, v in mods.items()}}
def pas(id, n, req, d, mods, pre=None): sk(id, n, req, d, 'passive', pre=pre); PAS[id] = {k: list(v) for k, v in mods.items()}
def cl(R, arc, mu, hits=1, **k): return {"t": "cleave", "m": 1, "R": R, "arc": arc, "mu": list(mu), "hits": hits, "arM": 1.3, **k}
def ln(L, w, mu, **k): return {"t": "line", "m": 1, "len": L, "w": w, "mu": list(mu), "arM": 1.4, **k}
def rush(R, mu, **k): return {"t": "rush", "m": 1, "R": R, "mu": list(mu), "god": .5, **k}
def multi(n, gap, R, arc, mu, **k): return {"t": "multi", "m": 1, "n": n, "gap": gap, "R": R, "arc": arc, "mu": list(mu), "arM": 1.3, **k}
def blitz(n, R, mu, **k): return {"t": "blitz", "m": 1, "n": n, "R": R, "mu": list(mu), "arM": 1.5, **k}
def aoe(rng, n, r, sp, dl, el, dm, **k): return {"t": "aoe", "rng": rng, "n": n, "r": r, "sp": sp, "dl": dl, "gap": .12, "el": el, "dm": list(dm), **k}
def nova(R, el, dm, **k): return {"t": "nova", "R": R, "Rl": .05, "el": el, "dm": list(dm), **k}
def vol(n, sp, el, dm, v=13, **k): return {"t": "volley", "n": n, "sp": sp, "el": el, "dm": list(dm), "v": v, **k}
def fld(r, dur, el, dm, **k): return {"t": "field", "rng": 9, "r": r, "dur": dur, "dl": .1, "el": el, "dm": list(dm), **k}
# ============ 空手家
sk('k_seiken', '正拳突き', 1, '腰の入った突き。前方2.2マスを貫く 武器ダメージ170%・会心+15%', m=(2, .3), g=ln(2.3, .8, (1.5, .20), critB=15, act='punch'), snd=['kiai', 'punch'])
sk('k_renda', '連打', 3, '左右の拳を4発たたきこむ（各 武器ダメージ70%）', m=(4, .4), g=multi(4, .11, 2.2, 1.7, (.62, .07), act='punch'), pre='k_seiken', snd=['punch'])
sk('k_mawashi', '回し蹴り', 6, '前方を大きく薙ぐ蹴り。武器ダメージ130%・朦朧0.5秒', m=(5, .4), g=cl(2.8, 3.2, (1.2, .13), fx='stun', ft=.5, sh=.12, act='kick'), snd=['kick', 'kiai'])
sk('k_tobi', '飛び蹴り', 8, '7マス飛びこみ、通過した敵に武器ダメージ140%・朦朧0.7秒', cast=.5, m=(7, .5), g=rush(7, (1.25, .14), fx='stun', ft=.7, act='kick'), pre='k_mawashi', snd=['kiai', 'wind'])
sk('k_senpu', '旋風脚', 12, '回転しながら周囲2.8マスを3回蹴る（各 武器ダメージ85%）', m=(8, .6), g=multi(3, .16, 2.9, 6.4, (.75, .09), act='spin'), pre='k_mawashi', snd=['kick'])
sk('k_hado', '気功弾', 7, '練り上げた気を放つ。秘術14–24・3体貫通', cast=.55, m=(6, .5), col='#7fe0ff', g=vol(1, 0, 'arcane', (9, 5, 16, 8), 12, pierce=3, nl=6, act='punch'), snd=['kiai', 'zap'])
sk('k_jishin', '震脚', 14, '大地を踏みぬき、周囲4マスに武器ダメージ120%・朦朧1.2秒', m=(11, .8), g=cl(4.0, 6.4, (1.1, .13), fx='stun', ft=1.2, sh=.35, act='kick'), snd=['quake', 'kiai'])
sk('k_hyaku', '百裂拳', 20, '目にも止まらぬ拳を12発（各 武器ダメージ55%）', cast=.9, m=(14, .9), g=multi(12, .06, 2.4, 1.6, (.50, .055), act='punch'), pre='k_renda', snd=['kiai', 'punch'])
sk('k_shoryu', '昇り龍', 24, '龍の気をまとう突き上げ。周囲2.6マスに火炎44–72・朦朧1秒', m=(14, .9), col='#ff8a3a', g=nova(2.8, 'fire', (28, 16, 48, 24), fx='stun', ft=1.0, sh=.25, act='punch'), snd=['kiai', 'fire'])
sk('k_kiko', '気功波', 30, '直線10マスを焼く気の奔流 秘術84–136・朦朧0.6秒', cast=1.0, m=(22, 1.2), col='#8ff0ff', g={"t": "beam", "len": 10, "w": 1.3, "el": "arcane", "dm": [54, 30, 92, 44], "fx": "stun", "ft": .6, "act": "punch"}, pre='k_hado', snd=['roar', 'thunder'])
sk('k_ogi', '奥義・無影連脚', 42, '近くの敵へ次々と飛び移り、8体に武器ダメージ240%', cast=1.0, m=(26, 1.4), g=blitz(8, 8, (2.1, .28), critB=30, act='kick'), pre='k_senpu', snd=['roar', 'wind'])
buff('k_iki', '息吹', 5, '20秒間 物理ダメージ軽減+12%・生命力+3/秒・防御力+30%', '#ffd890', (20, 1), {'dmgRed': (11, 1), 'regen': (2, .8), 'defP': (24, 6)}, snd=['breath'])
buff('k_toki', '闘気解放', 18, '18秒間 追加ダメージ+42%・攻撃速度+18%・吸血4%', '#ff9a4a', (18, 1), {'ed': (36, 6), 'aspd': (16, 2), 'ls': (3, .4)}, (12, .8), snd=['roar', 'buff'])
pas('k_kobushi', '鋼の拳', 2, '近接ダメージ +6%・会心率 +0.8%', {'meleeP': (0, 6), 'crit': (0, .8)})
pas('k_seishin', '心頭滅却', 6, '生命力 +12・全耐性 +1%・物理ダメージ軽減 +0.6%', {'hp': (0, 12), 'allres': (0, 1), 'dmgRed': (0, .6)})
pas('k_ashi', '軽身功', 10, '攻撃速度 +1.6%・移動速度 +1%・回避率 +0.8%', {'aspd': (0, 1.6), 'mspd': (0, 1), 'dodge': (0, .8)})
# ============ 忍者
sk('n_kunai', '苦無打ち', 1, '3本の苦無を投げる（各 武器ダメージ70%）', 'arrow', .5, (2, .3), '#dfe4ee', arr={"n": 3, "nl": 1, "spread": .14, "mult": [.70, .06], "arM": 1.2, "pierce": 0, "el": "phys", "expl": 0, "speed": 18}, snd=['shuriken'])
sk('n_kage', '影縫い', 4, '前方を斬り、敵を縫いとめる。武器ダメージ120%・朦朧1秒', m=(4, .4), col='#8f7fd0', g=cl(2.3, 2.2, (1.1, .12), fx='stun', ft=1.0), snd=['katana'])
sk('n_kaen', '火遁・業火', 7, '前方の3箇所に火柱 火炎18–30', m=(8, .6), col='#ff7a2a', g=aoe(6, 3, 1.6, 2.2, .35, 'fire', (12, 7, 20, 10), nl=6), snd=['fire'])
sk('n_suiton', '水遁・激流', 10, '直線8マスを押し流す激流 冷気20–34・鈍足', m=(9, .7), col='#6ac8ff', g={"t": "beam", "len": 8, "w": 1.2, "el": "cold", "dm": [13, 7, 22, 11], "fx": "chill", "ft": 2.4}, pre='n_kaen', snd=['water', 'ice'])
sk('n_raiton', '雷遁・紫電', 16, '6箇所に落ちる紫の雷 電撃22–60', m=(13, .8), col='#c8a0ff', g=aoe(9, 6, 1.6, 4, .4, 'light', (9, 12, 40, 18), nl=8), pre='n_suiton', snd=['thunder'])
sk('n_shuriken', '大手裏剣', 9, '回転する大きな手裏剣。武器ダメージ150%・12体貫通', 'arrow', .6, (7, .5), '#c8d4e4', arr={"n": 1, "nl": 0, "spread": 0, "mult": [1.5, .15], "arM": 1.4, "pierce": 12, "el": "phys", "expl": 0, "speed": 13}, pre='n_kunai', snd=['shuriken', 'swing_big'])
sk('n_bunshin', '分身の術', 12, '自分の分身を2体出し、25秒間いっしょに戦わせる', cast=.6, m=(14, .9), col='#9a8ad8', g={"t": "clone", "n": 2, "nl": 6, "life": 24, "ll": 1, "hp": 1.4, "hl": .15, "dmM": 1.3}, snd=['tele', 'wind'])
sk('n_kawarimi', '変わり身', 6, '丸太を残して後ろへ跳ぶ。0.8秒無敵', 'tele', .3, (5, 0), '#b8a888', snd=['wind', 'bone'])
sk('n_shunshin', '瞬身斬', 14, '近くの敵へ次々と飛び移り、4体を斬る（各 武器ダメージ150%）', cast=.6, m=(10, .7), col='#a898e8', g=blitz(4, 8, (1.35, .16), critB=20, nl=6), pre='n_kage', snd=['wind', 'katana'])
sk('n_dokugiri', '毒霧の術', 18, '半径3マスに毒の霧を8秒間 0.5秒ごとに毒7–17', m=(13, .9), col='#8ee05a', g=fld(3.0, 8, 'psn', (16, 9, 28, 13), fx='chill', ft=1), snd=['poison'])
sk('n_gama', '口寄せ・大蝦蟇', 26, '巨大な魔物を1体呼び出す（45秒間・体力360%・攻撃200%）', cast=.9, m=(26, 1.4), col='#7ad07a', g={"t": "summon", "ty": "yeti", "nm": "大蝦蟇", "n": 1, "nl": 99, "life": 44, "ll": 1, "hp": 3.4, "hl": .2, "dmM": 2.0, "sz": 1.4}, snd=['summon', 'boss'])
sk('n_kuchiku', '奥義・影分身乱舞', 40, '影が一斉に斬りかかる。12体に武器ダメージ220%', cast=1.0, m=(28, 1.5), col='#b090ff', g=blitz(12, 10, (1.9, .26), critB=30), pre='n_shunshin', snd=['roar', 'wind'])
buff('n_onshin', '隠れ身', 8, '15秒間 回避率+28%・移動速度+20%・会心率+10%', '#7a88b8', (15, .6), {'dodge': (26, 2), 'mspd': (18, 2), 'crit': (9, 1)}, snd=['tele'])
buff('n_dokujin', '毒刃', 11, '20秒間 追加ダメージ+26%・吸血3%・会心ダメージ+20%', '#9ae060', (20, .6), {'ed': (22, 4), 'ls': (2.6, .3), 'critDmg': (16, 4)}, snd=['poison'])
pas('n_ninsoku', '忍び足', 2, '移動速度 +1.2%・回避率 +1.1%', {'mspd': (0, 1.2), 'dodge': (0, 1.1)})
pas('n_kyusho', '急所の心得', 5, '会心率 +1.1%・会心ダメージ +4%', {'crit': (0, 1.1), 'critDmg': (0, 4)})
pas('n_ninpo', '忍法の極意', 13, 'スペル威力 +4%・マナ +6・マナ回復 +0.1/秒', {'spellP': (0, 4), 'mp': (0, 6), 'mregen': (0, .1)})
# ============ 侍
sk('s_iai', '居合斬り', 1, '抜き放つ一閃。前方2.8マスに武器ダメージ165%・会心+20%', cast=.65, m=(2, .3), g=cl(2.9, 2.6, (1.45, .20), critB=20, act='iai'), snd=['katana'])
sk('s_tsubame', '燕返し', 5, '返す刀で2回斬る（各 武器ダメージ105%）', m=(5, .4), g=multi(2, .17, 2.7, 2.6, (.95, .11), act='iai'), pre='s_iai', snd=['katana'])
sk('s_issen', '疾風一閃', 8, '9マスを一息に駆けぬけ、通過した敵に武器ダメージ150%', cast=.5, m=(7, .5), col='#d8f0ff', g=rush(9, (1.35, .15), critB=15, act='iai'), pre='s_iai', snd=['wind', 'katana'])
sk('s_kamaitachi', '鎌鼬', 7, '刃の風を3つ飛ばす。武器ダメージ80%・4体貫通', 'arrow', .6, (6, .5), '#c8f0ff', arr={"n": 3, "nl": 0, "spread": .22, "mult": [.80, .07], "arM": 1.3, "pierce": 4, "el": "cold", "expl": 0, "speed": 15}, snd=['katana', 'wind'])
sk('s_mikazuki', '三日月', 12, '周囲3.2マスを円く斬る。武器ダメージ135%', m=(8, .6), col='#f0e8b0', g=cl(3.3, 6.4, (1.25, .14), critB=10, act='spin'), snd=['katana', 'swing_big'])
sk('s_ittou', '一刀両断', 18, '大上段から振り下ろす。前方3マスに武器ダメージ330%・朦朧0.6秒', cast=.9, m=(12, .9), g=ln(3.6, 1.1, (3.0, .38), fx='stun', ft=.6, critB=25, sh=.3), pre='s_tsubame', snd=['kiai', 'katana', 'quake'])
sk('s_sakura', '桜吹雪', 20, '花びらの刃が半径3.4マスに舞う。7秒間 0.5秒ごとに物理8–18', m=(15, .9), col='#ffb8d0', g=fld(3.4, 7, 'phys', (18, 10, 30, 14)), snd=['wind', 'chime'])
sk('s_raiko', '雷切', 24, '雷をまとう一太刀。前方4マスに電撃46–100', m=(16, 1), col='#fff0a0', g={"t": "beam", "len": 5, "w": 1.6, "el": "light", "dm": [26, 20, 70, 34], "fx": "stun", "ft": .5, "act": "iai"}, snd=['katana', 'thunder'])
sk('s_ranbu', '乱れ雪月花', 32, '7回の連続斬り（各 武器ダメージ110%）', cast=1.0, m=(20, 1.2), col='#e8f4ff', g=multi(7, .10, 3.2, 6.4, (.98, .12), act='iai'), pre='s_mikazuki', snd=['kiai', 'katana'])
sk('s_ogi', '奥義・天衣無縫', 44, '視界の敵10体を一瞬で斬り伏せる。武器ダメージ330%', cast=1.1, m=(30, 1.6), col='#fff6d8', g=blitz(10, 10, (2.9, .38), critB=40, act='iai'), pre='s_issen', snd=['roar', 'katana'])
buff('s_zanshin', '残心', 6, '18秒間 会心率+14%・回避率+10%・防御力+30%', '#d8e4ff', (18, .8), {'crit': (13, 1), 'dodge': (9, 1), 'defP': (24, 6)}, snd=['breath'])
buff('s_mushin', '無心の構え', 14, '18秒間 受けた攻撃を返す刃20・物理軽減+12%・ブロック+18%', '#c8c0a0', (18, .8), {'thorns': (16, 5), 'dmgRed': (11, 1), 'block': (17, 1)}, snd=['buff'])
buff('s_bushin', '武神降ろし', 28, '20秒間 追加ダメージ+58%・攻撃速度+15%・会心ダメージ+40%', '#ffce70', (20, .6), {'ed': (50, 8), 'aspd': (14, 1), 'critDmg': (34, 6)}, (18, 1), pre='s_zanshin', snd=['roar', 'holy'])
pas('s_kendo', '剣の道', 2, '近接ダメージ +5%・命中率 +10', {'meleeP': (0, 5), 'ar': (0, 10)})
pas('s_bushido', '武士道', 6, '生命力 +11・防御力 +5%・再生 +0.2/秒', {'hp': (0, 11), 'defP': (0, 5), 'regen': (0, .2)})
pas('s_meikyo', '明鏡止水', 11, '会心率 +0.9%・会心ダメージ +6%', {'crit': (0, .9), 'critDmg': (0, 6)})
# ============ 竜騎士
sk('l_tsuki', '竜牙突き', 1, '4マス先まで貫く突き。武器ダメージ145%', m=(2, .3), g=ln(4.2, .75, (1.3, .17), act='thrust'), snd=['spear'])
sk('l_sandan', '三段突き', 4, '素早く3回突く（各 武器ダメージ75%）', m=(5, .4), g=multi(3, .13, 4.0, .7, (.68, .07), act='thrust'), pre='l_tsuki', snd=['spear'])
sk('l_nagi', '薙ぎ払い', 6, '長い柄で前方3.6マスを薙ぐ。武器ダメージ115%・朦朧0.4秒', m=(6, .5), g=cl(3.7, 3.4, (1.05, .12), fx='stun', ft=.4, act='spin'), snd=['swing_big'])
sk('l_jump', '竜跳び', 9, '空高く跳び、落下点(半径2.2)に武器ダメージ', 'leap', .6, (8, .5), '#8ad0ff', pre='l_tsuki', snd=['kiai', 'wind'])
sk('l_nage', '竜槍投げ', 8, '槍を投げつける。武器ダメージ180%・6体貫通', 'arrow', .7, (7, .5), '#a8d8ff', arr={"n": 1, "nl": 0, "spread": 0, "mult": [1.8, .17], "arM": 1.5, "pierce": 6, "el": "phys", "expl": 0, "speed": 22}, snd=['spear', 'swing_big'])
sk('l_hyouryu', '氷竜の息吹', 13, '前方を凍らせる竜の息。冷気24–40・鈍足3秒', m=(10, .8), col='#a0e4ff', g={"t": "beam", "len": 6, "w": 1.8, "el": "cold", "dm": [15, 9, 26, 13], "fx": "chill", "ft": 3}, snd=['ice', 'roar'])
sk('l_raigeki', '雷竜槍', 17, '槍に雷を呼ぶ。直線7マスに電撃30–66・朦朧0.5秒', m=(12, .9), col='#fff0a0', g={"t": "beam", "len": 7, "w": 1.0, "el": "light", "dm": [16, 14, 44, 22], "fx": "stun", "ft": .5, "act": "thrust"}, pre='l_hyouryu', snd=['spear', 'thunder'])
sk('l_senpu', '旋風槍', 15, '槍を振り回し周囲3.4マスを4回打つ（各 武器ダメージ70%）', m=(10, .7), g=multi(4, .14, 3.5, 6.4, (.62, .07), act='spin'), pre='l_nagi', snd=['swing_big'])
sk('l_tenryu', '天竜落とし', 25, '6箇所に竜の槍が降る。物理38–62', m=(18, 1), col='#90c8ff', g=aoe(10, 6, 2.0, 4, .7, 'phys', (24, 14, 42, 20), nl=8, sfx='boom'), pre='l_jump', snd=['wind', 'boss'])
sk('l_ryujin', '竜陣', 22, '竜の紋章を描く。半径3.4マスに7秒間 0.5秒ごとに冷気8–18', m=(15, 1), col='#7ad8ff', g=fld(3.4, 7, 'cold', (18, 10, 30, 14), fx='chill', ft=1), snd=['holy', 'ice'])
sk('l_kiba', '竜の顎', 30, '前方3マスに武器ダメージ380%・朦朧1秒', cast=1.0, m=(18, 1.1), g=ln(4.4, 1.3, (3.4, .42), fx='stun', ft=1.0, critB=20, sh=.35, act='thrust'), pre='l_sandan', snd=['boss', 'spear'])
sk('l_ogi', '奥義・竜神天翔', 45, '竜神とともに降る。10箇所(半径2.6)に雷92–170', cast=1.2, m=(40, 2), col='#c8ecff', g=aoe(12, 10, 2.6, 6, 1.0, 'light', (56, 30, 116, 48), nl=8, sfx='boom'), pre='l_tenryu', snd=['boss', 'thunder'])
buff('l_uroko', '竜鱗', 7, '22秒間 防御力+55%・全耐性+12%・物理軽減+8%', '#78b8d8', (22, 1), {'defP': (46, 9), 'allres': (11, 1), 'dmgRed': (7, 1)}, snd=['buff'])
buff('l_ketsu', '竜の血', 19, '20秒間 追加ダメージ+44%・生命力+5/秒・攻撃速度+12%', '#ff7a6a', (20, .8), {'ed': (38, 6), 'regen': (3, 1.4), 'aspd': (11, 1)}, (13, .9), snd=['roar', 'buff'])
pas('l_yari', '槍術', 2, '近接ダメージ +5%・命中率 +9', {'meleeP': (0, 5), 'ar': (0, 9)})
pas('l_kokoro', '竜の心臓', 6, '生命力 +13・再生 +0.3/秒', {'hp': (0, 13), 'regen': (0, .3)})
pas('l_tsubasa', '竜の翼', 11, '攻撃速度 +1.3%・移動速度 +1%・会心率 +0.6%', {'aspd': (0, 1.3), 'mspd': (0, 1), 'crit': (0, .6)})
# ============ 陰陽師
sk('o_fuda', '呪符打ち', 1, '3枚の呪符を放つ（各 秘術6–11）', cast=.5, m=(2, .4), col='#ffd8a0', g=vol(3, .16, 'arcane', (4, 2.6, 7, 4), 13, nl=5), snd=['shuriken', 'dark'])
sk('o_onibi', '鬼火', 4, '青い鬼火を4つ飛ばす。各 火炎8–14・2体貫通', cast=.5, m=(5, .5), col='#6ab8ff', g=vol(4, .24, 'fire', (5, 3, 9, 5), 9, pierce=2, nl=6), pre='o_fuda', snd=['fire'])
sk('o_shiki', '式神・白狼', 5, '式神の狼を2体呼ぶ（60秒間・体力160%・攻撃120%）', cast=.7, m=(10, .7), col='#e8f0ff', g={"t": "summon", "ty": "wolf", "nm": "式神・白狼", "n": 2, "nl": 5, "life": 58, "ll": 2, "hp": 1.5, "hl": .12, "dmM": 1.2}, snd=['summon', 'holy'])
sk('o_kekkai', '五芒結界', 8, '半径3.2マスの結界を9秒間。0.5秒ごとに聖4–11、内にいると毎秒生命力1.5%回復', cast=.7, m=(12, .8), col='#fff0a0', g=fld(3.2, 9, 'light', (10, 6, 20, 9), healf=.015), snd=['holy'])
sk('o_rai', '雷神招来', 12, '5箇所に落雷 電撃18–52', m=(12, .8), col='#fff4b0', g=aoe(10, 5, 1.8, 4, .45, 'light', (8, 10, 36, 16), nl=8), snd=['thunder'])
sk('o_fuma', '封魔の鎖', 10, '敵4体を呪の鎖で引き寄せ縛る。秘術14–24・朦朧1.4秒', m=(9, .7), col='#c8a0ff', g={"t": "pull", "R": 9, "n": 4, "nl": 5, "ft": 1.4, "fl": .05, "el": "arcane", "dm": [9, 5, 16, 8], "vf": "chain"}, pre='o_fuda', snd=['chain', 'dark'])
sk('o_hyakki', '百鬼夜行', 20, '亡霊の群れが12の方向へ走る。各 秘術20–34・5体貫通', cast=.9, m=(18, 1.1), col='#a0f0d0', g=vol(12, .5236, 'arcane', (13, 7, 22, 11), 9, pierce=5), snd=['whisper', 'dark'])
sk('o_suzaku', '朱雀', 18, '火の鳥を放つ。火炎44–74・10体貫通・着弾で燃え広がる', cast=.8, m=(15, 1), col='#ff7030', g=vol(1, 0, 'fire', (28, 16, 48, 26), 13, pierce=10, big=1), pre='o_onibi', snd=['fire', 'shriek'])
sk('o_genbu', '玄武', 22, '周囲4.4マスを凍らせる。冷気38–64・朦朧0.8秒', m=(15, 1), col='#90d0ff', g=nova(4.4, 'cold', (24, 14, 42, 22), fx='stun', ft=.8, sh=.25), snd=['ice', 'quake'])
sk('o_seiryu', '青龍', 28, '天から降る雷の龍。直線11マスに電撃70–150', cast=1.0, m=(22, 1.3), col='#a0e8ff', g={"t": "beam", "len": 11, "w": 1.6, "el": "light", "dm": [38, 32, 100, 50], "fx": "stun", "ft": .6}, pre='o_rai', snd=['boss', 'thunder'])
sk('o_byakko', '白虎', 25, '式神の白虎を1体呼ぶ（50秒間・体力400%・攻撃210%）', cast=.9, m=(24, 1.3), col='#f0f4ff', g={"t": "summon", "ty": "wolf", "nm": "白虎", "n": 1, "nl": 99, "life": 48, "ll": 1, "hp": 3.8, "hl": .25, "dmM": 2.1, "sz": 1.7}, pre='o_shiki', snd=['summon', 'boss'])
sk('o_meikai', '冥界の門', 34, '半径7マスの敵を1.6秒かけて引き込み、崩壊 秘術110–180・朦朧1.4秒', cast=1.1, m=(32, 1.6), col='#a060ff', g={"t": "vortex", "rng": 10, "R": 7, "pt": 1.6, "el": "arcane", "dm": [74, 36, 126, 54], "fx": "stun", "ft": 1.4, "big": 1}, pre='o_fuma', snd=['void', 'chant'])
sk('o_ogi', '奥義・五行滅相', 45, '火・水・木・金・土の柱。12箇所(半径2.3)に秘術96–160', cast=1.3, m=(42, 2.1), col='#ffe0ff', g=aoe(12, 12, 2.3, 6, .9, 'arcane', (62, 34, 108, 52), nl=8, sfx='boom'), pre='o_meikai', snd=['chant', 'explode'])
buff('o_goshin', '護身の印', 7, '25秒間 全耐性+16%・物理軽減+9%・防御力+36%', '#fff0b0', (25, .6), {'allres': (15, 1), 'dmgRed': (8, 1), 'defP': (30, 6)}, snd=['holy'])
buff('o_hyoi', '神降ろし', 21, '20秒間 スペル威力+42%・詠唱速度+16%・マナ回復+2/秒', '#ffd0ff', (20, .8), {'spellP': (36, 6), 'fcr': (15, 1), 'mregen': (1.6, .4)}, (14, 1), snd=['chant', 'buff'])
pas('o_inyo', '陰陽の理', 2, 'スペル威力 +4%・マナ +6', {'spellP': (0, 4), 'mp': (0, 6)})
pas('o_reiryoku', '霊力', 6, 'マナ回復 +0.3/秒・詠唱速度 +1.4%', {'mregen': (0, .3), 'fcr': (0, 1.4)})
pas('o_shugo', '守護霊', 11, '生命力 +9・全耐性 +1%・回避率 +0.5%', {'hp': (0, 9), 'allres': (0, 1), 'dodge': (0, .5)})
# ============ これまでの職業の、新しい専用技
sk('x_shieldbash', '盾打ち', 10, '前方2.4マスに武器ダメージ130%・朦朧1.4秒', m=(6, .4), g=cl(2.4, 2.0, (1.2, .12), fx='stun', ft=1.4, sh=.15), snd=['block', 'hit'])
sk('x_axetornado', '鋼の竜巻', 34, '6回転して周囲3.4マスを薙ぐ（各 武器ダメージ95%）', cast=1.0, m=(20, 1.2), g=multi(6, .13, 3.4, 6.4, (.84, .10), act='spin'), snd=['roar', 'swing_big'])
sk('x_execute', '処刑', 38, '前方2.6マスに武器ダメージ520%・会心+40%', cast=1.0, m=(20, 1.2), col='#ff6a5a', g=ln(2.8, 1.1, (4.6, .55), critB=40, sh=.35), snd=['roar', 'crit'])
sk('x_iceprison', '氷牢', 22, '3箇所を氷の柱で閉ざす。冷気34–56・朦朧1.6秒', m=(15, 1), col='#b0e8ff', g=aoe(10, 3, 2.2, 3, .5, 'cold', (22, 12, 38, 18), fx='stun', ft=1.6, nl=6), snd=['ice'])
sk('x_firebird', '不死鳥', 34, '火の鳥を3羽放つ。各 火炎52–86・8体貫通', cast=.9, m=(24, 1.4), col='#ff8a30', g=vol(3, .3, 'fire', (34, 18, 58, 28), 12, pierce=8, big=1), snd=['fire', 'shriek'])
sk('x_arcanestorm', '魔力の嵐', 42, '半径8マスを1.8秒かけて引き込み爆発。秘術150–250', cast=1.2, m=(40, 2), col='#c090ff', g={"t": "vortex", "rng": 11, "R": 8, "pt": 1.8, "el": "arcane", "dm": [100, 50, 176, 74], "fx": "stun", "ft": 1.4, "big": 1}, snd=['void', 'thunder'])
sk('x_hammer', '聖槌', 16, '聖なる槌を8方向へ放つ。各 聖12–20・3体貫通', m=(12, .8), col='#ffe890', g=vol(8, .7854, 'light', (8, 4, 13, 7), 9, pierce=3), snd=['holy', 'swing_big'])
sk('x_angel', '守護天使', 30, '天使の加護：20秒間 物理軽減+14%・生命力+9/秒・スペル威力+30%', 'buff', .5, (18, 1.1), '#fff4c0', snd=['holy']); BUFF['x_angel'] = {"col": [1, .95, .75], "dur": [20, .8], "mods": {"dmgRed": [13, 1], "regen": [6, 3], "spellP": [26, 4]}}
sk('x_dawn', '暁の光柱', 38, '直線11マスを焼く光。聖96–170・与えた分だけ癒える', cast=1.0, m=(28, 1.5), col='#fff2b0', g={"t": "beam", "len": 11, "w": 1.6, "el": "light", "dm": [60, 36, 116, 54], "fx": "stun", "ft": .5}, snd=['holy', 'thunder'])
sk('x_hawkcall', '鷹呼び', 14, '戦う鷹のように素早い狼を2頭呼ぶ（60秒間・攻撃130%）', cast=.7, m=(12, .8), col='#d0c890', g={"t": "summon", "ty": "wolf", "nm": "狩りの相棒", "n": 2, "nl": 6, "life": 58, "ll": 2, "hp": 1.4, "hl": .12, "dmM": 1.3}, snd=['chime', 'growl'])
sk('x_thunderarrow', '雷鳴の矢', 26, '当たると爆ぜる雷の矢を3本。電撃26–50', 'arrow', .7, (13, .9), '#fff0a0', arr={"n": 3, "nl": 0, "spread": .16, "mult": [.95, .06], "arM": 1.3, "pierce": 1, "el": "light", "expl": 2.0, "speed": 20, "xd": [[26, 8], [50, 15]]}, snd=['bow', 'thunder'])
sk('x_phantombow', '千本桜の矢', 42, '24本の矢を全方向へ（各 武器ダメージ90%・2体貫通）', 'arrow', 1.0, (28, 1.5), '#ffd0e0', arr={"n": 24, "nl": 0, "spread": .2618, "mult": [.90, .07], "arM": 1.2, "pierce": 2, "el": "phys", "expl": 0, "speed": 15}, snd=['bow', 'wind'])
sk('x_marionette', '影人形', 18, '影の分身を2体出す（25秒間）', cast=.6, m=(14, .9), col='#8878c8', g={"t": "clone", "n": 2, "nl": 7, "life": 24, "ll": 1, "hp": 1.2, "hl": .12, "dmM": 1.3}, snd=['dark'])
sk('x_reap', '死神の舞', 30, '近くの敵6体へ飛び移って斬る（各 武器ダメージ190%）', cast=.8, m=(17, 1), col='#d06a8a', g=blitz(6, 8, (1.65, .21), critB=30), snd=['wind', 'swing'])
sk('x_nightfall', '夜の帳', 40, '半径4マスを闇で包む。8秒間 0.5秒ごとに秘術18–32・鈍足', m=(26, 1.4), col='#7060b0', g=fld(4.0, 8, 'arcane', (30, 16, 54, 24), fx='chill', ft=1.2), snd=['void'])
sk('x_bonewall', '骨の槍林', 16, '4箇所から骨の槍が突き出る。物理24–40', m=(11, .8), col='#ece4c8', g=aoe(9, 4, 1.8, 3, .4, 'phys', (15, 9, 26, 13), nl=6), snd=['bone'])
sk('x_golem', '骸の巨人', 30, '骸骨の巨人を1体呼ぶ（60秒間・体力520%・攻撃230%）', cast=1.0, m=(28, 1.5), col='#a8f0a0', g={"t": "summon", "ty": "brute", "nm": "骸の巨人", "n": 1, "nl": 99, "life": 58, "ll": 2, "hp": 4.8, "hl": .3, "dmM": 2.3, "sz": 1.4}, snd=['summon', 'boss'])
sk('x_ghostmarch', '亡者の行進', 40, '16の亡霊が四方へ。各 秘術46–76・6体貫通', cast=1.1, m=(30, 1.6), col='#90f0b8', g=vol(16, .3927, 'arcane', (30, 16, 52, 25), 8, pierce=6), snd=['whisper', 'void'])
sk('x_hellgate', '地獄門', 34, '4箇所に魔界の門が開き爆ぜる。火炎76–124', cast=1.0, m=(28, 1.5), col='#ff5a20', g=aoe(11, 4, 2.6, 4, .9, 'fire', (50, 26, 86, 38), nl=8, sfx='boom'), snd=['void', 'fire'])
sk('x_soulchain', '魂の鎖', 16, '敵5体を引き寄せて縛る。秘術22–38・朦朧1.6秒', m=(14, .9), col='#e080ff', g={"t": "pull", "R": 9, "n": 5, "nl": 6, "ft": 1.6, "fl": .05, "el": "arcane", "dm": [14, 8, 24, 13], "vf": "chain"}, snd=['chain', 'dark'])
sk('x_bloodrain', '血の雨', 26, '半径3.8マスに血の雨。7秒間 0.5秒ごとに秘術14–26', m=(19, 1.1), col='#d02040', g=fld(3.8, 7, 'arcane', (24, 13, 44, 20)), snd=['water', 'dark'])
NEWT = {
 'karate': ('k_seiken', [["拳", ["k_seiken", "k_renda", "k_hado", "k_hyaku", "k_shoryu", "k_kiko"]], ["脚", ["k_mawashi", "k_tobi", "k_senpu", "k_jishin", "k_ogi"]], ["心と体", ["k_kobushi", "k_iki", "k_seishin", "k_ashi", "k_toki", "tough"]]]),
 'ninja': ('n_kunai', [["忍具と刀", ["n_kunai", "n_kage", "n_shuriken", "n_shunshin", "n_kuchiku"]], ["忍法", ["n_kaen", "n_suiton", "n_bunshin", "n_raiton", "n_dokugiri", "n_gama"]], ["忍びの心得", ["n_ninsoku", "n_kyusho", "n_kawarimi", "n_onshin", "n_dokujin", "n_ninpo"]]]),
 'samurai': ('s_iai', [["剣技", ["s_iai", "s_tsubame", "s_issen", "s_mikazuki", "s_ittou", "s_ranbu", "s_ogi"]], ["刃の風", ["s_kamaitachi", "s_sakura", "s_raiko"]], ["武士の心", ["s_kendo", "s_bushido", "s_zanshin", "s_meikyo", "s_mushin", "s_bushin", "tough"]]]),
 'lancer': ('l_tsuki', [["槍技", ["l_tsuki", "l_sandan", "l_nagi", "l_nage", "l_senpu", "l_kiba"]], ["竜の力", ["l_jump", "l_hyouryu", "l_raigeki", "l_ryujin", "l_tenryu", "l_ogi"]], ["竜の体", ["l_yari", "l_kokoro", "l_uroko", "l_tsubasa", "l_ketsu", "tough"]]]),
 'onmyoji': ('o_fuda', [["呪符", ["o_fuda", "o_onibi", "o_fuma", "o_rai", "o_hyakki", "o_kekkai"]], ["四神と式神", ["o_shiki", "o_suzaku", "o_genbu", "o_byakko", "o_seiryu"]], ["陰陽の奥義", ["o_inyo", "o_reiryoku", "o_goshin", "o_shugo", "o_hyoi", "o_meikai", "o_ogi"]]])}
OLDT = {'warrior': ['x_shieldbash', 'x_axetornado', 'x_execute'], 'mage': ['x_iceprison', 'x_firebird', 'x_arcanestorm'], 'healer': ['x_hammer', 'x_angel', 'x_dawn'], 'archer': ['x_hawkcall', 'x_thunderarrow', 'x_phantombow'], 'assassin': ['x_marionette', 'x_reap', 'x_nightfall'], 'necromancer': ['x_bonewall', 'x_golem', 'x_ghostmarch'], 'warlock': ['x_soulchain', 'x_bloodrain', 'x_hellgate']}
s = open('skdata.gd').read(); used = [i for t in NEWT.values() for g in t[1] for i in g[1]] + [i for v in OLDT.values() for i in v]; assert all(k in used for k in SK), [k for k in SK if k not in used]; assert all(i in SK or '"%s"' % i in s for i in used)
i = s.index('\n}\n\nconst TREE'); s = s[:i] + ''.join('\n\t%s: %s,' % (J(k), J(v)) for k, v in SK.items()) + s[i:]
for c, v in OLDT.items(): s = re.sub(r'(\t"%s": \{"right": "\w+", "ids": \[[^\]]*)\]' % c, lambda m: m.group(1) + ''.join(', "%s"' % x for x in v) + ']', s, count=1)
i = s.index('const TREE := {') + len('const TREE := {'); s = s[:i] + ''.join('\n\t"%s": {"right": "%s", "ids": %s},' % (c, r, J([x for g in rows for x in g[1]])) for c, (r, rows) in NEWT.items()) + s[i:]
for nm, D in (('BUFF', BUFF), ('PAS', PAS), ('PRE', PRE)): i = s.index('const %s := {' % nm) + len('const %s := {' % nm); s = s[:i] + ''.join('%s: %s, ' % (J(k), J(v)) for k, v in D.items()) + s[i:]
mx = lambda i: 16 if i in ('k_seiken', 'n_kunai', 's_iai', 'l_tsuki', 'o_fuda') or i in PAS else 12
i = s.index('const MAXLV := {') + len('const MAXLV := {'); s = s[:i] + ''.join('"%s": %s, ' % (c, J({x: (14 if x == 'tough' else mx(x)) for g in rows for x in g[1]})) for c, (r, rows) in NEWT.items()) + s[i:]
for c, v in OLDT.items(): s = re.sub(r'(const MAXLV := .*?"%s": \{)' % c, lambda m: m.group(1) + ''.join('"%s": 12, ' % x for x in v), s, count=1)
open('skdata.gd', 'w').write(s)
s = open('sktree.gd').read(); i = s.index('const ROWS := {') + len('const ROWS := {'); s = s[:i] + ''.join('\n\t"%s": %s,' % (c, J(rows)) for c, (r, rows) in NEWT.items()) + s[i:]; open('sktree.gd', 'w').write(s)
# ---------------- 武器と防具の種類
B = []; W = lambda t, n, lv, a, b, st, **im: B.append({"s": "weapon", "t": t, "n": n, "lv": lv, "min": a, "max": b, "str": st, **({"imp": im} if im else {})})
ID = {}
def names(t, l): [ID.__setitem__(n, '%s%d' % (t, i)) for i, n in enumerate(l)]; return l
for (n, lv, a, b, st, cr) in zip(names('katana', ['脇差', '打刀', '業物の太刀', '妖刀', '霊銀の太刀', '鬼骨の大太刀', '神代の太刀']), (1, 7, 15, 24, 34, 44, 54), (3, 8, 15, 28, 48, 74, 104), (8, 17, 31, 55, 88, 134, 188), (12, 26, 45, 62, 82, 104, 124), (3, 4, 5, 7, 8, 10, 12)): W('katana', n, lv, a, b, st, crit=cr)
for (n, lv, a, b, st, ar) in zip(names('spear', ['木槍', '長槍', '十文字槍', '戟槍', '蒼鋼の竜槍', '竜骨の戟', '天竜の神槍']), (1, 7, 15, 23, 33, 43, 54), (3, 8, 16, 29, 50, 78, 112), (9, 18, 33, 58, 92, 140, 196), (14, 30, 50, 70, 92, 116, 138), (10, 20, 30, 45, 60, 80, 100)): W('spear', n, lv, a, b, st, ar=ar)
for (n, lv, a, b, st, sp) in zip(names('knuckle', ['拳当て', '鉄甲', '棘付き鉄甲', '黒鉄の鉤拳', '鬼面の籠手', '竜牙の籠手', '武神の籠手']), (1, 7, 14, 22, 32, 42, 53), (2, 6, 12, 22, 38, 60, 86), (6, 13, 25, 44, 72, 110, 154), (8, 18, 34, 50, 68, 88, 108), (6, 8, 10, 12, 14, 17, 20)): W('knuckle', n, lv, a, b, st, aspd=sp)
O = lambda t, n, lv, df, **im: B.append({"s": "shield", "t": t, "n": n, "lv": lv, "def": df, "blk": 0, "str": 0, "sk": "o", "imp": im})
for n, lv, df, a, b in zip(names('shuri', ['手裏剣', '六方手裏剣', '風魔の大手裏剣', '星穿ちの手裏剣']), (1, 12, 26, 44), (2, 6, 11, 18), (4, 7, 11, 16), (8, 16, 28, 45)): O('shuri', n, lv, df, crit=a, critDmg=b)
for n, lv, df, a, b in zip(names('charm', ['呪符の束', '霊符の束', '式神の符', '神代の霊符']), (1, 12, 26, 44), (2, 6, 11, 18), (8, 18, 30, 48), (6, 16, 32, 60)): O('charm', n, lv, df, spellP=a, mp=b)
H_ = [('鉢巻', 1, 3, 0, dict(aspd=4)), ('忍び頭巾', 9, 9, 10, dict(dodge=3)), ('鬼武者の兜', 25, 38, 72, {}), ('蒼竜の兜', 28, 36, 70, dict(cres=10)), ('烏帽子', 12, 6, 0, dict(spellP=9, mp=14))]
for i, (n, lv, df, st, im) in enumerate(H_): B.append({"s": "helm", "t": "helm", "n": n, "lv": lv, "def": df, "str": st, "hk": "iron", "vc": "#444444", **({"imp": im} if im else {})}); ID[n] = 'helm%d' % (14 + i)
A_ = [('道着', 1, 5, 0, dict(aspd=4)), ('忍び装束', 7, 18, 18, dict(dodge=4)), ('鬼武者の大鎧', 26, 82, 92, {}), ('蒼竜の鎧', 24, 72, 82, dict(cres=12)), ('狩衣', 10, 14, 0, dict(mp=22, spellP=6)), ('武神の道着', 30, 60, 60, dict(aspd=8, crit=4))]
for i, (n, lv, df, st, im) in enumerate(A_): B.append({"s": "armor", "t": "armor", "n": n, "lv": lv, "def": df, "str": st, "vc": "#555555", "pl": 0, **({"imp": im} if im else {})}); ID[n] = 'armor%d' % (17 + i)
U = lambda n, s_, b, lv, **m: {"n": n, "s": s_, "b": b, "lv": lv, "mods": {k: list(v) for k, v in m.items()}}
UN = [U('村雨', 'weapon', '業物の太刀', 18, ed=(80, 120), cres=(20, 35), crit=(8, 13), ls=(3, 6)), U('妖刀・血吸い', 'weapon', '妖刀', 28, ed=(120, 175), ls=(8, 12), critDmg=(40, 70), hp=(-20, -10)), U('鬼丸', 'weapon', '鬼骨の大太刀', 46, ed=(170, 240), addDmg=(20, 38), crit=(12, 18), str=(18, 28)), U('天叢雲', 'weapon', '神代の太刀', 58, ed=(210, 290), allSk=(2, 3), critDmg=(70, 110), lres=(30, 45), aspd=(18, 28)),
 U('一番槍', 'weapon', '長槍', 9, ed=(50, 80), ar=(60, 110), mspd=(8, 14)), U('海竜の三叉', 'weapon', '十文字槍', 20, ed=(85, 130), cres=(25, 40), coldP=(20, 35), hp=(30, 55)), U('蜻蛉斬り', 'weapon', '蒼鋼の竜槍', 38, ed=(150, 215), crit=(10, 16), aspd=(14, 24), dex=(12, 20)), U('竜王の咢', 'weapon', '天竜の神槍', 58, ed=(215, 300), allSk=(2, 3), ls=(7, 11), regen=(6, 12), vit=(20, 34)),
 U('岩砕き', 'weapon', '鉄甲', 9, ed=(50, 80), str=(6, 12), hp=(20, 40)), U('狼牙', 'weapon', '棘付き鉄甲', 18, ed=(80, 125), aspd=(14, 22), ls=(4, 7)), U('羅刹', 'weapon', '鬼面の籠手', 36, ed=(145, 210), critDmg=(45, 80), addDmg=(14, 28), fireDmg=(18, 34)), U('不動明王', 'weapon', '武神の籠手', 57, ed=(205, 285), allSk=(2, 3), dmgRed=(8, 13), aspd=(20, 32), fres=(30, 45)),
 U('影の十字', 'shield', '六方手裏剣', 16, crit=(6, 10), aspd=(8, 14), dodge=(4, 8)), U('月輪', 'shield', '星穿ちの手裏剣', 48, crit=(12, 18), critDmg=(50, 90), allSk=(1, 2), mspd=(10, 18)), U('晴明の霊符', 'shield', '式神の符', 30, spellP=(28, 46), allSk=(1, 2), fcr=(14, 24), allres=(10, 18)), U('百鬼の符', 'shield', '神代の霊符', 50, spellP=(48, 76), mregen=(3, 6), ms=(6, 10), ene=(18, 30)),
 U('不屈の鉢巻', 'helm', '鉢巻', 10, vit=(8, 14), regen=(2, 4), aspd=(6, 12)), U('闇夜の頭巾', 'helm', '忍び頭巾', 22, dodge=(6, 11), crit=(6, 11), mspd=(8, 14)), U('武田の兜', 'helm', '鬼武者の兜', 34, defP=(60, 95), str=(12, 20), hp=(50, 85), allres=(10, 18)), U('紫宸の冠', 'helm', '烏帽子', 26, spellP=(18, 32), mp=(40, 70), fcr=(10, 18)),
 U('黒帯の道着', 'armor', '道着', 14, aspd=(10, 16), hp=(30, 55), dmgRed=(4, 7)), U('夜叉の忍装束', 'armor', '忍び装束', 26, dodge=(8, 13), dex=(12, 20), ls=(3, 6), mspd=(10, 16)), U('赤備えの大鎧', 'armor', '鬼武者の大鎧', 36, defP=(80, 125), fres=(25, 40), vit=(14, 24), thorns=(14, 26)), U('安倍の狩衣', 'armor', '狩衣', 28, spellP=(22, 38), allres=(14, 22), mregen=(2, 4))]
SETS = {'shinobi': ('風魔の忍装束', [U('風魔の頭巾', 'helm', '忍び頭巾', 12, dodge=(3, 6), crit=(3, 6), dex=(5, 9)), U('風魔の装束', 'armor', '忍び装束', 13, dodge=(4, 7), hp=(20, 35), mspd=(6, 10)), U('風魔の刀', 'weapon', '業物の太刀', 17, ed=(50, 80), crit=(6, 10), aspd=(8, 14)), U('風魔の手裏剣', 'shield', '六方手裏剣', 14, crit=(4, 8), critDmg=(20, 35)), U('風魔の足袋', 'boots', '俊足の長靴', 20, mspd=(14, 22), dodge=(3, 6))], {"2": {"crit": 8, "dex": 10}, "3": {"aspd": 18, "dodge": 8}, "5": {"allSk": 2, "critDmg": 70, "ed": 70, "ls": 6}}),
 'bushin': ('武神の試練', [U('武神の鉢巻', 'helm', '鉢巻', 12, vit=(6, 10), aspd=(4, 8)), U('武神の衣', 'armor', '道着', 14, hp=(30, 50), dmgRed=(3, 6), **{'def': (14, 24)}), U('武神の鉄甲', 'weapon', '棘付き鉄甲', 16, ed=(50, 80), aspd=(8, 14), str=(6, 10)), U('武神の帯', 'belt', '重装ベルト', 16, hp=(25, 45), regen=(2, 4)), U('武神の足甲', 'boots', 'チェインブーツ', 12, mspd=(10, 16), **{'def': (8, 14)})], {"2": {"hp": 50, "str": 10}, "3": {"aspd": 18, "dmgRed": 6}, "5": {"allSk": 2, "ed": 90, "ls": 7, "regen": 8}}),
 'oni': ('鬼武者の誓い', [U('鬼武者の面頬', 'helm', '鬼武者の兜', 28, defP=(30, 50), str=(8, 14)), U('鬼武者の胴', 'armor', '鬼武者の大鎧', 30, defP=(40, 70), hp=(40, 70), fres=(15, 25)), U('鬼武者の太刀', 'weapon', '妖刀', 30, ed=(90, 135), ls=(4, 7), crit=(6, 11)), U('鬼武者の籠手', 'gloves', '鎖手袋', 26, str=(8, 14), ar=(40, 70), addDmg=(8, 14))], {"2": {"ed": 40, "defP": 50}, "3": {"critDmg": 60, "allres": 20}, "4": {"allSk": 2, "ed": 100, "dmgRed": 10, "ls": 6}}),
 'seiryu': ('蒼竜の騎士', [U('蒼竜の冠', 'helm', '蒼竜の兜', 30, defP=(30, 50), cres=(15, 25), vit=(8, 14)), U('蒼竜の胸甲', 'armor', '蒼竜の鎧', 28, defP=(40, 70), hp=(45, 75), regen=(3, 5)), U('蒼竜の槍', 'weapon', '蒼鋼の竜槍', 34, ed=(95, 140), coldP=(15, 25), ar=(60, 100)), U('蒼竜の足', 'boots', 'チェインブーツ', 24, mspd=(12, 20), cres=(10, 18))], {"2": {"hp": 70, "ar": 80}, "3": {"aspd": 18, "allres": 20}, "4": {"allSk": 2, "ed": 110, "regen": 12, "crit": 10}}),
 'abe': ('陰陽寮の秘宝', [U('陰陽寮の冠', 'helm', '烏帽子', 14, ene=(7, 12), mp=(20, 35)), U('陰陽寮の狩衣', 'armor', '狩衣', 14, spellP=(10, 18), allres=(6, 12)), U('陰陽寮の霊符', 'shield', '霊符の束', 14, spellP=(12, 20), fcr=(6, 12)), U('陰陽寮の杖', 'weapon', '魔導杖', 14, spellP=(18, 30), mregen=(1, 2)), U('陰陽寮の指輪', 'ring', '銀の指輪', 12, ms=(3, 6), ene=(5, 9))], {"2": {"spellP": 22, "mp": 40}, "3": {"fcr": 18, "mregen": 3}, "5": {"allSk": 2, "spellP": 70, "allres": 25, "ms": 6}})}
s = open('itemdata.gd').read(); bn = set(re.findall(r'"n": "([^"]+)"', s[:s.index('const AF')])) | {b['n'] for b in B}
for u in UN + [x for v in SETS.values() for x in v[1]]: assert u['b'] in bn, u
i = re.search(r'\n\]\n+(?=[^\n]*\n?const AF|const AF)', s).start(); s = s[:i] + ''.join('\n\t%s,' % J(b) for b in B) + s[i:]; i = s.index('const UNIQ := [') + len('const UNIQ := ['); s = s[:i] + ''.join('\n\t%s,' % J(b) for b in UN) + s[i:]; i = s.index('const SETS := {') + len('const SETS := {'); s = s[:i] + ''.join('\n\t"%s": %s,' % (k, J({"n": v[0], "items": v[1], "bonus": v[2]})) for k, v in SETS.items()) + s[i:]
s = s.replace('const MELEE_T := ["dagger",', 'const MELEE_T := ["katana", "spear", "knuckle", "dagger",')
CS = {'karate': (["knuckle", "charm"], ['拳当て', None, '道着', '木の杖']), 'ninja': (["katana", "dagger", "shuri"], ['脇差', '手裏剣', '道着', 'ナイフ']), 'samurai': (["katana", "sword", "shuri"], ['脇差', None, '布の服', 'ショートソード']), 'lancer': (["spear", "shield"], ['木槍', None, 'レザーアーマー', 'ショートソード']), 'onmyoji': (["charm", "staff", "wand"], ['木の杖', '呪符の束', '神官の法衣', '骨のワンド'])}
i = s.index('const CLS := {') + len('const CLS := {'); s = s[:i] + ''.join('"%s": %s, ' % (c, J({"pref": p, "start": {"weapon": a[0], "shield": a[1], "armor": a[2], "alt": a[3]}})) for c, (p, a) in CS.items()) + s[i:]; open('itemdata.gd', 'w').write(s)
# ---------------- 職業専用の装備（9か所×6段階）
s = open('clsitems.gd').read(); rg = {}; base = {}
for m in re.finditer(r'\{"c":"(\w+)","ti":(\d),"s":"(\w+)","b":"([^"]+)","n":"[^"]+","lv":(\d+),"mods":(\{.*?\})\}', s): c, ti, sl, b, lv, md = m.groups(); base[(c, sl, int(ti))] = (b, int(lv)); [rg.setdefault((k, int(ti)), v) for k, v in json.loads(md).items()]
def rng(k, ti):
    for d in range(6):
        for t in (ti - d, ti + d):
            if (k, t) in rg: return rg[(k, t)]
    raise KeyError(k)
T_ = {'karate': (['見習い拳士', '岩拳', '烈風', '鬼神', '金剛', '武神'], 'str', ['ed', 'aspd', 'hp', 'crit', 'critDmg', 'ls', 'vit', 'dmgRed', 'regen', 'addDmg', 'meleeP'], 'warrior'), 'ninja': (['下忍', '中忍', '霞', '上忍', '影法師', '終の忍'], 'dex', ['crit', 'critDmg', 'aspd', 'dodge', 'mspd', 'ls', 'ed', 'addDmg', 'allSk'], 'assassin'), 'samurai': (['浪人', '足軽大将', '剣客', '鬼武者', '剣聖', '天下五剣'], 'str', ['ed', 'crit', 'critDmg', 'ar', 'ls', 'hp', 'defP', 'meleeP', 'addDmg', 'aspd'], 'warrior'), 'lancer': (['見習い槍兵', '蒼槍', '飛竜', '竜将', '竜帝', '天竜'], 'str', ['ed', 'ar', 'hp', 'regen', 'defP', 'vit', 'meleeP', 'crit', 'aspd', 'addDmg'], 'warrior'), 'onmyoji': (['見習い陰陽師', '星見', '式神使い', '大陰陽師', '天文博士', '安倍流'], 'ene', ['spellP', 'mp', 'fcr', 'mregen', 'allSk', 'hp', 'ms'], 'mage')}
SLN = {'weapon': dict(karate='拳', ninja='忍刀', samurai='太刀', lancer='槍', onmyoji='杖'), 'shield': dict(karate='数珠', ninja='手裏剣', samurai='小柄', lancer='盾', onmyoji='霊符'), 'helm': dict(karate='鉢巻', ninja='頭巾', samurai='兜', lancer='兜', onmyoji='冠'), 'armor': dict(karate='道着', ninja='装束', samurai='大鎧', lancer='竜鎧', onmyoji='狩衣'), 'gloves': '籠手', 'boots': '足袋', 'belt': '帯', 'ring': '指輪', 'amulet': '守り'}
KA, SPR, KNU = [[k for k, v in ID.items() if v.startswith(t)] for t in ('katana', 'spear', 'knuckle')]; six = lambda l: [l[0], l[1], l[2], l[3], l[4], l[6]]
BS = {('karate', 'weapon'): six(KNU), ('ninja', 'weapon'): six(KA), ('samurai', 'weapon'): six(KA), ('lancer', 'weapon'): six(SPR), ('karate', 'shield'): ['呪符の束', '呪符の束', '霊符の束', '式神の符', '式神の符', '神代の霊符'], ('onmyoji', 'shield'): ['呪符の束', '呪符の束', '霊符の束', '式神の符', '式神の符', '神代の霊符'], ('ninja', 'shield'): ['手裏剣', '手裏剣', '六方手裏剣', '風魔の大手裏剣', '風魔の大手裏剣', '星穿ちの手裏剣'], ('samurai', 'shield'): ['手裏剣', '手裏剣', '六方手裏剣', '風魔の大手裏剣', '風魔の大手裏剣', '星穿ちの手裏剣'],
 ('karate', 'helm'): ['鉢巻'] * 6, ('ninja', 'helm'): ['忍び頭巾'] * 6, ('samurai', 'helm'): ['鉢巻', '鉄の兜', 'バシネット', '鬼武者の兜', '鬼武者の兜', '鬼武者の兜'], ('lancer', 'helm'): ['鉄の兜', '鉄の兜', 'バシネット', '蒼竜の兜', '蒼竜の兜', '蒼竜の兜'], ('onmyoji', 'helm'): ['烏帽子'] * 6, ('karate', 'armor'): ['道着', '道着', '道着', '武神の道着', '武神の道着', '武神の道着'], ('ninja', 'armor'): ['忍び装束'] * 6, ('samurai', 'armor'): ['レザーアーマー', 'チェインメイル', 'プレートメイル', '鬼武者の大鎧', '鬼武者の大鎧', '鬼武者の大鎧'], ('lancer', 'armor'): ['レザーアーマー', 'チェインメイル', 'プレートメイル', '蒼竜の鎧', '蒼竜の鎧', '蒼竜の鎧'], ('onmyoji', 'armor'): ['狩衣'] * 6}
R = random.Random(7); out = []
for c, (tn, st, pool, like) in T_.items():
    for sl in ('weapon', 'shield', 'helm', 'armor', 'gloves', 'boots', 'belt', 'ring', 'amulet'):
        for ti in range(6):
            b, lv = base.get((like, sl, ti)) or ('バックラー', [1, 8, 16, 26, 38, 52][ti]); b = BS.get((c, sl), [b] * 6)[ti]; sn = SLN[sl] if isinstance(SLN[sl], str) else SLN[sl][c]; ks = [st] + R.sample(pool, 2 + (ti > 1) + (ti > 3)); out.append('\t{"c":"%s","ti":%d,"s":"%s","b":"%s","n":"%s","lv":%d,"mods":%s},' % (c, ti, sl, b, tn[ti] + 'の' + sn, lv, J({k: rng(k, ti) for k in ks}).replace(' ', ''))); assert b in bn, b
i = s.index('\n]'); s = s[:i] + ('' if s[:i].rstrip().endswith(',') else ',') + '\n' + '\n'.join(out) + s[i:]; open('clsitems.gd', 'w').write(s)
# ---------------- 絵の番号
s = open('gearmap.gd').read(); od = open('/home/claude/gear/order.txt').read().strip().split(','); od = [x for x in od if x[2:] not in ID.values()]
for n, g in ID.items(): od.append('g_' + g); s = s.replace('}', ', "%s": ["%s", %d]}' % (n, g, len(od) - 1), 1)
open('/home/claude/gear/order.txt', 'w').write(','.join(od)); open('gearmap.gd', 'w').write(s)
s = open('icodata.gd').read(); a, b = s.index('const SK := ['), s.index(']', s.index('const SK := [')); cur = json.loads(s[a + len('const SK := '):b + 1]); json.dump({'n0': len(cur), 'new': {k: {'col': v['col'], 'kind': v['kind'], 'g': v.get('g', {}), 'arr': v.get('arr', {}), 'n': v['n']} for k, v in SK.items()}}, open('/tmp/skico.json', 'w'), ensure_ascii=False); s = s[:a] + 'const SK := ' + json.dumps(cur + list(SK), separators=(',', ':')) + s[b + 1:]; open('icodata.gd', 'w').write(s)
print('skills', len(SK), 'bases', len(B), 'uniq', len(UN), 'sets', len(SETS), 'cls', len(out), 'icons', len(od))
