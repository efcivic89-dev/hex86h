extends RefCounted
## アイテム：ブラウザ版(index.html)の mkItem / genItem / rollRarity / affixPool を写したもの。
## データは itemdata.gd（ブラウザ版から自動生成）。

const D = preload("res://itemdata.gd")

const SLOTS := ["helm", "amulet", "weapon", "armor", "shield", "gloves", "belt", "ring", "boots"]
const SLOT_NAME := {"weapon": "武器", "shield": "補助", "helm": "兜", "armor": "鎧", "gloves": "手袋", "boots": "靴", "belt": "帯", "ring": "指輪", "amulet": "首飾り", "scroll": "巻物"}
const RAR := {
	"normal": {"name": "ノーマル", "col": Color(0.91, 0.89, 0.82)},
	"magic": {"name": "マジック", "col": Color(0.56, 0.62, 1.0)},
	"rare": {"name": "レア", "col": Color(1.0, 0.89, 0.43)},
	"set": {"name": "セット", "col": Color(0.31, 0.68, 0.35)},
	"unique": {"name": "ユニーク", "col": Color(0.66, 0.41, 0.18)},
	"elite": {"name": "エリート", "col": Color(1.0, 0.29, 0.22)},
	"class": {"name": "クラス専用", "col": Color(0.22, 0.84, 0.77)}
}
const RAR_ORDER := ["normal", "magic", "rare", "unique", "set", "elite"]

static var cur_cls := "warrior"
static var _bmap := {}
static var _seq := 1

static func bmap() -> Dictionary:
	if _bmap.is_empty():
		for b in D.BASES:
			_bmap[b["n"]] = b
	return _bmap

static func ri(rng: RandomNumberGenerator, a: int, b: int) -> int:
	return rng.randi_range(a, b)

static func rv(rng: RandomNumberGenerator, a: float, b: float) -> float:
	var v := a + (b - a) * rng.randf()
	if fmod(a, 1.0) != 0.0 or fmod(b, 1.0) != 0.0:
		return round(v * 10.0) / 10.0
	return round(v)

## 値の振れ幅: マジックは範囲の下位60%まで、レアは35%〜100%
static func rv_r(rng: RandomNumberGenerator, a: float, b: float, mode: String) -> float:
	var f0 := 0.0
	var f1 := 1.0
	if mode == "m":
		f1 = 0.6
	elif mode == "r":
		f0 = 0.35
	var v := a + (b - a) * (f0 + (f1 - f0) * rng.randf())
	if fmod(a, 1.0) != 0.0 or fmod(b, 1.0) != 0.0:
		return round(v * 10.0) / 10.0
	return round(v)

static func friendly(b: Dictionary) -> bool:
	if not D.CLS.has(cur_cls):
		return true
	return D.CLS[cur_cls]["pref"].has(b["t"])

static func mk(rng: RandomNumberGenerator, b: Dictionary, rar: String, ilvl: int, name: String = "") -> Dictionary:
	_seq += 1
	var it := {"id": _seq, "slot": b["s"], "t": b["t"], "base": b["n"], "name": name if name != "" else b["n"], "rar": rar, "ilvl": ilvl, "mods": {}, "reqLv": int(b["lv"]), "reqStr": int(b.get("str", 0)), "set": ""}
	if b["s"] == "weapon":
		it["min"] = float(b["min"])
		it["max"] = float(b["max"])
	if b.has("def"):
		it["def"] = float(b["def"]) + float(ri(rng, 0, int(floor(float(b["def"]) * 0.25))))
	if b.has("blk"):
		it["blk"] = float(b["blk"])
	if b.has("imp"):
		it["imp"] = b["imp"].duplicate()
	return it

static func pick_w(rng: RandomNumberGenerator, arr: Array, weights: Array):
	var t := 0.0
	for w in weights:
		t += float(w)
	var r := rng.randf() * t
	for i in arr.size():
		r -= float(weights[i])
		if r <= 0.0:
			return arr[i]
	return arr[0]

static func pick_base(rng: RandomNumberGenerator, slot: String, ilvl: int) -> Dictionary:
	var c: Array = []
	for b in D.BASES:
		if b["s"] == slot and int(b["lv"]) <= ilvl + 1:
			c.append(b)
	if c.is_empty():
		for b in D.BASES:
			if b["s"] == slot:
				c.append(b)
				break
	var bias: bool = slot == "weapon" or slot == "shield"
	var w: Array = []
	for b in c:
		w.append((float(b["lv"]) + 2.0) * (2.6 if (bias and friendly(b)) else 1.0))
	return pick_w(rng, c, w)

static func affix_pool(slot: String, type: String, ilvl: int, bt: String) -> Array:
	var g := ""
	for k in D.SLOTL:
		if D.SLOTL[k] == slot:
			g = k
	var out: Array = []
	for a in D.AF:
		if a[0] != type or String(a[2]).find(g) < 0 or int(a[6]) > ilvl:
			continue
		var m: String = a[3]
		if slot == "weapon":
			if m == "bowP" and not D.RANGED_T.has(bt):
				continue
			if m == "meleeP" and not D.MELEE_T.has(bt):
				continue
			if m == "ar" and D.MAGIC_T.has(bt):
				continue
		if slot == "shield" and bt != "shield" and (m == "block" or m == "defP" or m == "def" or m == "thorns" or m == "dmgRed"):
			continue
		out.append(a)
	return out

static func apply_affix(rng: RandomNumberGenerator, it: Dictionary, a: Array, mode: String) -> void:
	var k: String = a[3]
	it["mods"][k] = round((float(it["mods"].get(k, 0.0)) + rv_r(rng, float(a[4]), float(a[5]), mode)) * 10.0) / 10.0
	it["reqLv"] = maxi(int(it["reqLv"]), int(round(float(a[6]) * 0.85)))

static func roll_rarity(rng: RandomNumberGenerator, mf: float, boss: bool, champ: bool, min_rar: String = "") -> String:
	var m := 1.0 + mf / 100.0
	var un := 0.05 * m if boss else 0.0
	var st := (0.12 if boss else (0.04 if champ else 0.012)) * m
	var ra := (0.5 if boss else (0.22 if champ else 0.07)) * m
	var mg := (0.9 if boss else (0.5 if champ else 0.28)) * maxf(1.0, m * 0.6)
	var r := rng.randf()
	var rar := "normal"
	if r < un:
		rar = "unique"
	elif r < un + st:
		rar = "set"
	elif r < un + st + ra:
		rar = "rare"
	elif r < un + st + ra + mg:
		rar = "magic"
	if min_rar != "" and RAR_ORDER.find(rar) < RAR_ORDER.find(min_rar) and rar != "unique" and rar != "set":
		rar = min_rar
	return rar

static func scale_hi(it: Dictionary, ilvl: int) -> Dictionary:
	if ilvl <= 30:
		return it
	var f := 1.0 + float(mini(ilvl, 99) - 30) * 0.012
	if it.has("min"):
		it["min"] = round(float(it["min"]) * f)
		it["max"] = round(float(it["max"]) * f)
	if it.has("def"):
		it["def"] = round(float(it["def"]) * f)
	for k in ["ed", "addDmg", "fireDmg", "hp", "mp", "def", "ar"]:
		if it["mods"].has(k):
			it["mods"][k] = round(float(it["mods"][k]) * f * 10.0) / 10.0
	return it

## ブラウザ版 genItem。o: {"rar","mf","boss","champ","minRar","slot"}
static func gen(rng: RandomNumberGenerator, ilvl: int, o: Dictionary = {}) -> Dictionary:
	return scale_hi(_gen0(rng, ilvl, o), ilvl)

static func _gen0(rng: RandomNumberGenerator, ilvl: int, o: Dictionary) -> Dictionary:
	var rar: String = o.get("rar", "")
	var want_slot: String = o.get("slot", "")
	if rar == "class":
		return class_item(rng, ilvl)
	if rar == "" and not o.get("noCls", false) and rng.randf() < (0.1 if o.get("boss", false) else (0.05 if o.get("champ", false) else 0.014)) * (1.0 + float(o.get("mf", 0.0)) / 250.0):
		return class_item(rng, ilvl)
	if rar == "":
		rar = roll_rarity(rng, float(o.get("mf", 0.0)), bool(o.get("boss", false)), bool(o.get("champ", false)), String(o.get("minRar", "")))
	var bm := bmap()
	if rar == "unique" or rar == "elite":
		var c: Array = []
		var w: Array = []
		for u in D.UNIQ:
			if int(u["lv"]) <= ilvl + 5 and bm.has(u["b"]) and (want_slot == "" or u["s"] == want_slot):
				c.append(u)
				w.append((1.0 + float(u["lv"]) / 8.0) * (3.0 if ((u["s"] == "weapon" or u["s"] == "shield") and friendly(bm[u["b"]])) else 1.0))
		if not c.is_empty():
			var u2: Dictionary = pick_w(rng, c, w)
			var it := mk(rng, bm[u2["b"]], rar, ilvl, u2["n"])
			for k in u2["mods"]:
				# エリートは各値が上限（ブラウザ版の最強装備と同じ考え方）
				it["mods"][k] = float(u2["mods"][k][1]) if rar == "elite" else rv(rng, float(u2["mods"][k][0]), float(u2["mods"][k][1]))
			it["reqLv"] = int(u2["lv"])
			return it
		rar = "rare"
	if rar == "set":
		var c2: Array = []
		var w2: Array = []
		for sid in D.SETS:
			if D.SETS[sid].get("hid", false):
				continue
			for s in D.SETS[sid]["items"]:
				if int(s["lv"]) <= ilvl + 5 and bm.has(s["b"]) and (want_slot == "" or s["s"] == want_slot):
					c2.append([sid, s])
					w2.append(3.0 if ((s["s"] == "weapon" or s["s"] == "shield") and friendly(bm[s["b"]])) else 1.0)
		if not c2.is_empty():
			var pk: Array = pick_w(rng, c2, w2)
			var s2: Dictionary = pk[1]
			var it2 := mk(rng, bm[s2["b"]], "set", ilvl, s2["n"])
			for k in s2["mods"]:
				it2["mods"][k] = rv(rng, float(s2["mods"][k][0]), float(s2["mods"][k][1]))
			it2["reqLv"] = int(s2["lv"])
			it2["set"] = sid_of(pk[0])
			return it2
		rar = "rare"
	var slot: String = want_slot if want_slot != "" else D.ISLOTS[rng.randi() % D.ISLOTS.size()]
	var b := pick_base(rng, slot, ilvl)
	var it3 := mk(rng, b, rar, ilvl)
	if rar == "magic":
		var pp := affix_pool(slot, "p", ilvl, b["t"])
		var sp := affix_pool(slot, "s", ilvl, b["t"])
		var pre = null
		var suf = null
		if not pp.is_empty() and (rng.randf() < 0.65 or sp.is_empty()):
			pre = pp[rng.randi() % pp.size()]
		if not sp.is_empty() and (rng.randf() < 0.65 or pre == null):
			var f: Array = []
			for x in sp:
				if pre == null or x[3] != pre[3]:
					f.append(x)
			var src: Array = f if not f.is_empty() else sp
			suf = src[rng.randi() % src.size()]
		if pre == null and suf == null:
			return mk(rng, b, "normal", ilvl)
		if pre != null:
			apply_affix(rng, it3, pre, "m")
		if suf != null:
			apply_affix(rng, it3, suf, "m")
		it3["name"] = (String(pre[1]) if pre != null else "") + String(b["n"]) + ((" " + String(suf[1])) if suf != null else "")
	elif rar == "rare":
		var n := ri(rng, 4, 6) + (1 if ilvl > 40 else 0)
		var used := {}
		var np := 0
		var ns := 0
		for k in n * 3:
			if used.size() >= n:
				break
			var t := "p" if rng.randf() < 0.5 else "s"
			if (t == "p" and np >= 3) or (t == "s" and ns >= 3):
				continue
			var pool: Array = []
			for a in affix_pool(slot, t, ilvl, b["t"]):
				if not used.has(a[3]):
					pool.append(a)
			if pool.is_empty():
				continue
			var a2: Array = pool[rng.randi() % pool.size()]
			used[a2[3]] = true
			apply_affix(rng, it3, a2, "r")
			if t == "p":
				np += 1
			else:
				ns += 1
		if it3["mods"].is_empty():
			it3["rar"] = "normal"
			return it3
		var rw: Array = D.RW2.get(slot, D.RW2["weapon"])
		it3["name"] = String(D.RW1[rng.randi() % D.RW1.size()]) + "の" + String(rw[rng.randi() % rw.size()])
	return it3

## クラス専用装備（ブラウザ版 classItem）：65%で自分の職、いちばん上か一つ下の階級から選ぶ
static func class_item(rng: RandomNumberGenerator, ilvl: int) -> Dictionary:
	var CI = load("res://clsitems.gd")
	var keys: Array = D.CLS.keys()
	var c: String = cur_cls if (keys.has(cur_cls) and rng.randf() < 0.65) else keys[rng.randi() % keys.size()]
	var bm := bmap()
	var lst: Array = []
	for x in CI.L:
		if x["c"] == c and int(x["lv"]) <= ilvl + 4 and bm.has(x["b"]):
			lst.append(x)
	if lst.is_empty():
		for x in CI.L:
			if x["c"] == c and int(x["ti"]) == 0 and bm.has(x["b"]):
				lst.append(x)
	if lst.is_empty():
		return _gen0(rng, ilvl, {"rar": "rare"})
	var mx := 0
	for x in lst:
		mx = maxi(mx, int(x["ti"]))
	var l2: Array = []
	for x in lst:
		if int(x["ti"]) >= mx - 1:
			l2.append(x)
	var d: Dictionary = l2[rng.randi() % l2.size()]
	var it := mk(rng, bm[d["b"]], "class", ilvl, d["n"])
	it["cls"] = c
	for k in d["mods"]:
		it["mods"][k] = rv(rng, float(d["mods"][k][0]), float(d["mods"][k][1]))
	var ex: Array = []
	for a in affix_pool(String(d["s"]), "p" if rng.randf() < 0.5 else "s", ilvl, String(bm[d["b"]]["t"])):
		if not it["mods"].has(a[3]):
			ex.append(a)
	if not ex.is_empty():
		apply_affix(rng, it, ex[rng.randi() % ex.size()], "")
	it["reqLv"] = maxi(int(d["lv"]), 1)
	return it

static func sid_of(v) -> String:
	return String(v)

## 既存コード用：レア度と部位を指定して作る
static func make(rng: RandomNumberGenerator, ilvl: int, rar: String, slot: String = "") -> Dictionary:
	if slot == "offhand":
		slot = "shield"
	if slot == "" and (rar == "normal" or rar == "magic" or rar == "rare") and rng.randf() < 0.014:
		return scale_hi(class_item(rng, ilvl), ilvl)
	return gen(rng, ilvl, {"rar": rar, "slot": slot})

## 既存コード用：ドロップのレア度（bonus が大きいほど良い物が出やすい）
static func pick_rarity(rng: RandomNumberGenerator, bonus: float) -> String:
	return roll_rarity(rng, maxf(0.0, (bonus - 1.0) * 60.0), bonus >= 10.0, bonus >= 2.0 and bonus < 10.0)

## 職ごとの初期装備（ブラウザ版 newPlayer）
static func start_eq(rng: RandomNumberGenerator, c: String) -> Dictionary:
	var out := {}
	if not D.CLS.has(c):
		return out
	var st: Dictionary = D.CLS[c]["start"]
	var bm := bmap()
	for slot in ["weapon", "shield", "armor"]:
		if st.has(slot) and st[slot] != null and bm.has(st[slot]):
			var it := mk(rng, bm[st[slot]], "normal", 1)
			it["reqLv"] = 1
			it["reqStr"] = 0
			out[slot] = it
	return out

static func make_scroll() -> Dictionary:
	return {"slot": "scroll", "t": "scroll", "rar": "magic", "ilvl": 1, "base": "ポータル", "name": "タウン・ポータルの巻物", "mods": {}, "reqLv": 1, "reqStr": 0, "set": "", "tp": true, "cnt": 1}

## まとめて持てる品（巻物）：1枠に99個まで
const STACK := 99
static func stackable(it) -> bool:
	return it is Dictionary and bool(it.get("tp", false))

static func cnt(it) -> int:
	return maxi(1, int(it.get("cnt", 1))) if it is Dictionary else 0

static func color_of(it: Dictionary) -> Color:
	return RAR.get(it.get("rar", "normal"), RAR["normal"])["col"]

static func mtxt(k: String, v) -> String:
	if not D.MODTXT.has(k):
		return "%s +%s" % [k, str(v)]
	var f: float = float(v)
	var sv := str(int(f)) if fmod(f, 1.0) == 0.0 else str(f)
	return String(D.MODTXT[k]).replace("%s", sv)

## ツールチップの行（ブラウザ版 itemTip と同じ並び）
static func lines(it: Dictionary) -> Array:
	if it.get("tp", false):
		return ["巻物", "持っている数 %d / %d" % [cnt(it), STACK], "使うと光の門が開く", "村と今の場所を往復できる", "クリック または Tキー"]
	var out: Array = []
	out.append(String(SLOT_NAME.get(it["slot"], it["slot"])) + "（" + String(it["base"]) + "）")
	out.append("耐久力 %d/100%s" % [dur(it), "　壊れている（使えない）" if broken(it) else ""])
	if it.has("min"):
		out.append("ダメージ: %d–%d" % [int(it["min"]), int(it["max"])])
	if it.has("def"):
		out.append("防御力: %d" % int(it["def"]))
	if it.has("blk"):
		out.append("ブロック率: %d%%" % int(it["blk"]))
	out.append("必要レベル: %d" % int(it["reqLv"]))
	if String(it.get("cls", "")) != "":
		out.append("【%s 専用】" % String({"warrior": "戦士", "mage": "魔導士", "healer": "聖職者", "archer": "弓使い", "assassin": "暗殺者", "necromancer": "死霊術師", "warlock": "呪術師", "karate": "空手家", "ninja": "忍者", "samurai": "侍", "lancer": "竜騎士", "onmyoji": "陰陽師"}.get(it["cls"], it["cls"])))
	if int(it.get("reqStr", 0)) > 0:
		out.append("必要筋力: %d" % int(it["reqStr"]))
	if it.has("imp"):
		for k in it["imp"]:
			out.append(mtxt(k, it["imp"][k]))
	for k in it["mods"]:
		out.append(mtxt(k, it["mods"][k]))
	var sid: String = it.get("set", "")
	if sid != "" and D.SETS.has(sid):
		out.append("【%s】" % String(D.SETS[sid]["n"]))
	return out

## 耐久力（0〜100）。昔のセーブの品には値が無いので、100とみなす
static func dur(it) -> int:
	return clampi(int(it.get("dur", 100)), 0, 100)

static func broken(it) -> bool:
	return it is Dictionary and it.has("dur") and int(it["dur"]) <= 0

## 装備の合計（ブラウザ版 recalc の前半：全 mods・武器・防具・セット効果）
static func totals(eq: Dictionary) -> Dictionary:
	var s := {"wMin": 1.0, "wMax": 3.0, "armor": 0.0, "blk": 0.0, "wt": "fist"}
	var sets := {}
	for k in eq:
		var it = eq[k]
		if it == null or not (it is Dictionary) or not it.has("mods") or broken(it):
			continue
		for m in it["mods"]:
			s[m] = float(s.get(m, 0.0)) + float(it["mods"][m])
		if it.has("imp"):
			for m in it["imp"]:
				s[m] = float(s.get(m, 0.0)) + float(it["imp"][m])
		if k == "weapon":
			s["wMin"] = float(it.get("min", 1.0))
			s["wMax"] = float(it.get("max", 3.0))
			s["wt"] = String(it.get("t", "fist"))
		else:
			s["armor"] = float(s["armor"]) + float(it.get("def", 0.0))
			s["blk"] = float(s["blk"]) + float(it.get("blk", 0.0))
		var sid: String = it.get("set", "")
		if sid != "":
			sets[sid] = int(sets.get(sid, 0)) + 1
	for sid in sets:
		if not D.SETS.has(sid):
			continue
		var bonus: Dictionary = D.SETS[sid]["bonus"]
		for n in bonus:
			if int(sets[sid]) >= int(n):
				for m in bonus[n]:
					s[m] = float(s.get(m, 0.0)) + float(bonus[n][m])
	return s
