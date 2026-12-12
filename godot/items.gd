extends RefCounted
## アイテム生成（ディアブロ2風のレア度・装備スロット・ランダムステータス）
## レア度: normal=白  magic=青  rare=黄  set=緑  unique=濃い黄土  elite=赤（最強）

const SLOTS := ["helm", "amulet", "weapon", "armor", "offhand", "gloves", "belt", "ring", "boots"]
const SLOT_NAME := {"weapon": "武器", "offhand": "盾・副武器", "helm": "兜", "armor": "鎧", "gloves": "手袋", "boots": "靴", "belt": "ベルト", "ring": "指輪", "amulet": "首飾り", "scroll": "巻物"}

const RAR := {
	"normal": {"name": "ノーマル", "col": Color(0.92, 0.92, 0.92), "mul": 1.0, "aff": [0, 0], "w": 60.0},
	"magic": {"name": "マジック", "col": Color(0.45, 0.55, 1.0), "mul": 1.15, "aff": [1, 2], "w": 28.0},
	"rare": {"name": "レア", "col": Color(1.0, 0.85, 0.25), "mul": 1.35, "aff": [3, 4], "w": 9.0},
	"set": {"name": "セット", "col": Color(0.35, 0.85, 0.4), "mul": 1.3, "aff": [2, 3], "w": 2.4},
	"unique": {"name": "ユニーク", "col": Color(0.72, 0.52, 0.2), "mul": 1.6, "aff": [4, 5], "w": 0.5},
	"elite": {"name": "エリート", "col": Color(1.0, 0.2, 0.18), "mul": 2.2, "aff": [5, 6], "w": 0.1}
}
const RAR_ORDER := ["normal", "magic", "rare", "set", "unique", "elite"]

# スロットごとの基本装備 [名前, 基礎値]  weapon=攻撃力 他=防御力
const BASES := {
	"weapon": [["ショートソード", 8], ["バトルアクス", 12], ["ロングスタッフ", 9], ["ショートボウ", 9], ["ダガー", 6], ["モーニングスター", 13]],
	"offhand": [["バックラー", 6], ["カイトシールド", 11], ["古びた護符", 4], ["タワーシールド", 16]],
	"helm": [["革の帽子", 4], ["鉄兜", 8], ["フルヘルム", 13]],
	"armor": [["革鎧", 10], ["鎖帷子", 18], ["プレートメイル", 30]],
	"gloves": [["革手袋", 3], ["鎖手袋", 6], ["ガントレット", 10]],
	"boots": [["革靴", 3], ["鉄靴", 7], ["戦靴", 11]],
	"belt": [["布の帯", 2], ["鎖のベルト", 5], ["戦士の帯", 8]],
	"ring": [["銅の指輪", 0], ["銀の指輪", 0], ["血玉の指輪", 0]],
	"amulet": [["骨の首飾り", 0], ["聖なる護符", 0], ["黒曜の首飾り", 0]]
}
const PREFIX := ["血染めの", "忘れられた", "呪われた", "古の", "灰燼の", "月影の", "凍てつく", "業火の", "星屑の", "死者の"]
const UNIQ := {
	"weapon": ["堕天剣ベリアル", "骨砕きの大槌", "星墜ちの杖"], "offhand": ["聖域の盾", "亡者の護符"], "helm": ["王冠・終焉", "グロースの兜"],
	"armor": ["業火の鎧", "屍王の外套"], "gloves": ["霜の握り"], "boots": ["疾風の靴"], "belt": ["ヴォルクの帯"], "ring": ["ネクロスの指輪", "星屑の指輪"], "amulet": ["魔王の心臓", "魔導の首飾り"]
}

static func pick_rarity(rng: RandomNumberGenerator, bonus: float) -> String:
	# bonus が大きいほど高レア度が出やすい（ボス、深い階層など）
	var tot := 0.0
	var ws := {}
	for r in RAR_ORDER:
		var w: float = RAR[r]["w"]
		if r != "normal":
			w *= bonus
		ws[r] = w
		tot += w
	var x := rng.randf() * tot
	for r in RAR_ORDER:
		x -= ws[r]
		if x <= 0.0:
			return r
	return "normal"

## ディアブロ2の名品（ユニーク/エリートで一定確率で出る）  [名前, ボーナス]
const FAMOUS := {
	"armor": [["バルログスキン", {"def": 60, "life": 60, "dpct": 0}], ["ヴァイパーマギの皮", {"def": 40, "mp": 50, "life": 20}]],
	"helm": [["ハーレクインクレスト", {"def": 35, "life": 50, "mp": 50, "dpct": 10}]],
	"weapon": [["ウインドフォース", {"dmg": 40, "dpct": 25}], ["グリーフ", {"dmg": 55, "dpct": 30}], ["デスウェブ", {"dmg": 25, "mp": 60, "dpct": 25}]],
	"ring": [["ストーン・オブ・ジョーダン", {"mp": 45, "dpct": 12}], ["ブルカトスの結婚指輪", {"life": 55, "dpct": 8}], ["レイヴンフロスト", {"mp": 25, "def": 20, "dpct": 6}]],
	"amulet": [["マラのカレイドスコープ", {"life": 40, "mp": 40, "def": 25, "dpct": 10}]],
	"boots": [["ウォートラベラー", {"def": 28, "life": 30, "dpct": 6}]],
	"gloves": [["マジフィスト", {"def": 18, "mp": 30, "dpct": 10}], ["ヴェノムグリップ", {"def": 20, "life": 25, "dpct": 12}]]
}

static func make(rng: RandomNumberGenerator, ilvl: int, rar: String, slot: String = "") -> Dictionary:
	if slot == "":
		slot = SLOTS[rng.randi() % SLOTS.size()]
	var cfg: Dictionary = RAR[rar]
	var base: Array = BASES[slot][rng.randi() % BASES[slot].size()]
	var mul: float = cfg["mul"] * (1.0 + float(ilvl) * 0.06)
	var it := {"slot": slot, "rar": rar, "ilvl": ilvl, "base": base[0], "dmg": 0, "def": 0, "life": 0, "mp": 0, "dpct": 0, "aff": []}
	if slot == "weapon":
		it["dmg"] = int(round(float(base[1]) * mul))
	else:
		it["def"] = int(round(float(base[1]) * mul))
	var n: int = rng.randi_range(cfg["aff"][0], cfg["aff"][1])
	var kinds := ["life", "mp", "dpct", "def", "dmg"]
	for k in n:
		var kind: String = kinds[rng.randi() % kinds.size()]
		if kind == "dmg" and slot != "weapon":
			kind = "dpct"
		match kind:
			"life": it["life"] += int(round(rng.randf_range(10.0, 30.0) * mul))
			"mp": it["mp"] += int(round(rng.randf_range(8.0, 22.0) * mul))
			"dpct": it["dpct"] += int(round(rng.randf_range(4.0, 12.0) * mul))
			"def": it["def"] += int(round(rng.randf_range(4.0, 12.0) * mul))
			"dmg": it["dmg"] += int(round(rng.randf_range(3.0, 9.0) * mul))
	var nm: String = base[0]
	if rar == "magic":
		nm = PREFIX[rng.randi() % PREFIX.size()] + nm
	elif rar == "rare":
		nm = PREFIX[rng.randi() % PREFIX.size()] + nm + "・" + str(["牙", "魂", "瞳", "咆哮", "終焉"][rng.randi() % 5])
	elif rar == "unique":
		var u: Array = UNIQ[slot]
		nm = u[rng.randi() % u.size()]
		nm = _famous(rng, it, slot, mul, nm)
	elif rar == "set":
		nm = "旅人の" + nm
	elif rar == "elite":
		var u2: Array = UNIQ[slot]
		nm = _famous(rng, it, slot, mul, "【極】" + u2[rng.randi() % u2.size()])
	it["name"] = nm
	return it

static func _famous(rng: RandomNumberGenerator, it: Dictionary, slot: String, mul: float, fallback: String) -> String:
	if FAMOUS.has(slot) and rng.randf() < 0.35:
		var f: Array = FAMOUS[slot][rng.randi() % FAMOUS[slot].size()]
		var bonus: Dictionary = f[1]
		for k in bonus:
			it[k] += int(round(float(bonus[k]) * mul * 0.5))
		return str(f[0])
	return fallback

static func make_scroll() -> Dictionary:
	return {"slot": "scroll", "rar": "magic", "ilvl": 1, "base": "ポータル", "name": "タウン・ポータルの巻物", "dmg": 0, "def": 0, "life": 0, "mp": 0, "dpct": 0, "aff": [], "tp": true}

static func color_of(it: Dictionary) -> Color:
	return RAR[it["rar"]]["col"]

static func lines(it: Dictionary) -> Array:
	var out: Array = []
	if it.get("tp", false):
		return ["巻物", "使うと光の門が開く", "村と今の場所を往復できる", "クリック または Tキー"]
	out.append(SLOT_NAME[it["slot"]] + "  Lv" + str(it["ilvl"]))
	if it["dmg"] > 0:
		out.append("攻撃力 +" + str(it["dmg"]))
	if it["def"] > 0:
		out.append("防御力 +" + str(it["def"]))
	if it["life"] > 0:
		out.append("生命力 +" + str(it["life"]))
	if it["mp"] > 0:
		out.append("魔力 +" + str(it["mp"]))
	if it["dpct"] > 0:
		out.append("ダメージ +" + str(it["dpct"]) + "%")
	return out

## 装備一式の合計ステータス
static func totals(eq: Dictionary) -> Dictionary:
	var t := {"dmg": 0, "def": 0, "life": 0, "mp": 0, "dpct": 0}
	for s in eq:
		var it: Dictionary = eq[s]
		for k in t:
			t[k] += it[k]
	return t
