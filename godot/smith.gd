extends RefCounted
## 鍛冶屋：耐久力の減り・修理・能力の打ち直し

const Items = preload("res://items.gd")
const REP_R := {"normal": 1.0, "magic": 1.6, "rare": 2.5, "set": 4.0, "class": 4.0, "unique": 6.0, "elite": 9.0}
const FIXED := ["unique", "set", "elite"]          # 能力の種類は変えられない品（数値だけ打ち直せる）

static func full_cost(it: Dictionary) -> float:
	return (10.0 + float(it.get("ilvl", 1))) * float(REP_R.get(String(it.get("rar", "normal")), 1.0))

static func rep_cost(it: Dictionary) -> int:
	var miss := 100 - Items.dur(it)
	return 0 if miss <= 0 else maxi(1, int(ceil(full_cost(it) * float(miss) / 100.0)))

## 直せる品の一覧：[種類, 番号, 品]。装備 → 予備 → 持ち物の順
static func worn_list(main) -> Array:
	var out: Array = []
	for sl in main.EQ_ALL + ["altw", "alts"]:
		var it = main.eq_get(sl)
		if it != null:
			out.append(["eq", sl, it])
	for i in main.bag.size():
		if main.bag[i] != null and not main.bag[i].get("tp", false):
			out.append(["bag", i, main.bag[i]])
	return out

static func all_cost(main) -> int:
	var t := 0
	for e in worn_list(main):
		t += rep_cost(e[2])
	return t

static func repair(main, it: Dictionary) -> bool:
	var c := rep_cost(it)
	if c <= 0:
		return false
	if main.gold < c:
		main.say("金貨が足りない（%dG 必要）" % c)
		return false
	main.gold -= c
	it["dur"] = 100
	main.recalc()
	main.sfx("anvil")
	main.say("%s を直した" % String(it["name"]))
	return true

static func repair_all(main) -> void:
	var c := all_cost(main)
	if c <= 0:
		main.say("直す物はありません")
		return
	if main.gold < c:
		main.say("金貨が足りない（全部で %dG）" % c)
		return
	main.gold -= c
	for e in worn_list(main):
		e[2]["dur"] = 100
	main.recalc()
	main.sfx("anvil")
	main.say("全部直した（-%dG）" % c)

# ---------- 減り ----------
static func _dec(main, slot: String, n: int) -> void:
	var it = main.eq.get(slot)
	if not (it is Dictionary) or Items.broken(it):
		return
	var a := Items.dur(it)
	var b := maxi(0, a - n)
	it["dur"] = b
	if b == 0:
		main.recalc()
		main.sfx("break")
		main.say("%s が壊れた！　鍛冶屋で直すまで使えない" % String(it["name"]), 4.0)
	elif a > 20 and b <= 20:
		main.say("%s が壊れかけている（%d/100）" % [String(it["name"]), b], 3.0)

static func on_attack(main, melee: bool) -> void:
	if main.cheat("god") or main.testing and not main.test_dur:
		return
	if main.rng.randf() < (0.06 if melee else 0.03):
		_dec(main, "weapon", 1)
	if not melee and main.rng.randf() < 0.02:
		_dec(main, "shield", 1)

static func on_hit(main) -> void:
	if main.cheat("god") or main.testing and not main.test_dur:
		return
	if main.rng.randf() < 0.35:
		var sl: Array = ["armor", "armor", "shield", "helm", "gloves", "belt", "boots", "ring", "ring2", "amulet"]
		_dec(main, sl[main.rng.randi() % sl.size()], 1)

static func on_death(main) -> void:
	for sl in main.EQ_ALL:
		_dec(main, sl, 10)

## 村に戻ったときの自動修理（設定でONのとき。出張料こみで2倍）
static func auto(main) -> void:
	var c := all_cost(main) * 2
	if c > 0 and main.gold >= c:
		main.gold -= c
		for e in worn_list(main):
			e[2]["dur"] = 100
		main.recalc()
		main.say("鍛冶屋が装備を直した（出張料こみ -%dG）" % c)

# ---------- 打ち直し ----------
static func rf_mul(it: Dictionary) -> float:
	return minf(4.0, 1.0 + 0.25 * float(it.get("rf", 0)))

static func num_cost(it: Dictionary) -> int:
	return int(ceil(full_cost(it) * 3.0 * rf_mul(it)))

static func chg_cost(it: Dictionary) -> int:
	return int(ceil(full_cost(it) * 6.0 * rf_mul(it)))

static func can_change(it: Dictionary) -> bool:
	return not FIXED.has(String(it.get("rar", "")))

static func can_add(it: Dictionary) -> bool:
	return (String(it.get("rar", "")) in ["normal", "magic"]) and it["mods"].size() < 2

static func _base0(it: Dictionary) -> Dictionary:
	if not it.has("m0"):
		it["m0"] = it["mods"].duplicate()
	return it["m0"]

static func _pay(main, c: int) -> bool:
	if main.gold < c:
		main.say("金貨が足りない（%dG 必要）" % c)
		return false
	main.gold -= c
	return true

static func _round(a: float, like: float) -> float:
	return maxf(1.0, round(a)) if fmod(like, 1.0) == 0.0 and like >= 3.0 else maxf(0.1, round(a * 10.0) / 10.0)

## 数値を打ち直す。結果は main.rf_new に置き、選んでもらう
static func roll_num(main, it: Dictionary, k: String) -> void:
	if not _pay(main, num_cost(it)):
		return
	var o := float(_base0(it).get(k, it["mods"][k]))
	it["rf"] = int(it.get("rf", 0)) + 1
	main.rf_new = {"it": it, "k": k, "nk": k, "nv": o if o <= 1.0 and fmod(o, 1.0) == 0.0 and main.rng.randf() < 0.7 else _round(o * main.rng.randf_range(0.75, 1.30), o)}
	main.sfx("anvil")

## 別の能力に変える（k が空なら、あいている所に付け足す）
static func roll_chg(main, it: Dictionary, k: String) -> void:
	var pool: Array = []
	for ty in ["p", "s"]:
		for a in Items.affix_pool(String(it["slot"]), ty, int(it.get("ilvl", 1)), String(it.get("t", ""))):
			if not it["mods"].has(a[3]):
				pool.append(a)
	if pool.is_empty() or not _pay(main, chg_cost(it)):
		return
	_base0(it)
	it["rf"] = int(it.get("rf", 0)) + 1
	var a2: Array = pool[main.rng.randi() % pool.size()]
	main.rf_new = {"it": it, "k": k, "nk": String(a2[3]), "nv": Items.rv_r(main.rng, float(a2[4]), float(a2[5]), "r"), "pre": String(a2[1])}
	main.sfx("anvil")

## 新しいほうにする
static func accept(main) -> void:
	var q: Dictionary = main.rf_new
	if q.is_empty():
		return
	var it: Dictionary = q["it"]
	var m := {}
	for k in it["mods"]:            # 並びを変えない
		if k == q["k"]:
			m[q["nk"]] = q["nv"]
		else:
			m[k] = it["mods"][k]
	if String(q["k"]) == "":
		m[q["nk"]] = q["nv"]
	it["mods"] = m
	if q["nk"] != q["k"]:
		it["m0"].erase(q["k"])
		it["m0"][q["nk"]] = q["nv"]
	if String(it["rar"]) == "normal":
		it["rar"] = "magic"
		it["name"] = String(q.get("pre", "")) + String(it["base"])
	main.rf_new = {}
	main.recalc()
	main.say("打ち直した：" + Items.mtxt(String(q["nk"]), q["nv"]))
