extends Node
## みんなとつながる画面と、村の人との話：取引所・仲間とのトレード・共同クエスト・ランキング・キャラクターの切りかえ・紹介コード・まとめて整理
## 画面は phone.gd の部品で描く（PCもタブレットも同じ）。取引所・共同クエスト・トレードの形はブラウザ版と同じで、互いにやり取りできる
var m
var p                      # phone.gd
var h: Control
var pipe = null
var busy := false
var say := ""              # 画面の知らせ
var say_ok := true
var ask := ""              # もう一度押すと決まる物
var ask_t := 0.0
var clk := 0.0

func setup(main) -> void:
	m = main
	p = main.ph
	process_mode = Node.PROCESS_MODE_ALWAYS
	ed_layer = CanvasLayer.new()
	ed_layer.layer = 30
	add_child(ed_layer)

func _process(dt: float) -> void:
	clk += dt
	ask_t -= dt
	if ask_t <= 0.0:
		ask = ""
	if pipe != null:
		pipe.poll(minf(dt, 0.25))
	for k in eds:
		var e: LineEdit = eds[k]
		if e.visible and int(e.get_meta("f")) < Engine.get_process_frames() - 2:
			e.release_focus()
			e.visible = false
	if m.testing and OS.get_environment("FSDB") == "":
		return
	cq_t -= dt
	if cq_t <= 0.0:
		cq_t = 8.0
		cq_flush()
	rk_t -= dt
	if rk_t <= 0.0:
		rk_t = 45.0
		rank_push()
	tr_tick(dt)

# ================================================= 通信
func ok() -> bool:
	return m.cloud != null and m.net != null and m.cloud.logged_in()

func uid() -> String:
	return String(m.cloud.uid) if m.cloud != null else ""

func _rq1(mth: int, path: String, data, q: String) -> Array:
	if pipe == null:
		pipe = m.net._pipe()
	var bx: Array = []
	pipe.add(mth, "/" + path + ".json" + m.net._auth() + q, JSON.stringify(data) if data != null else ("null" if mth == HTTPClient.METHOD_PUT else ""), func(c, d):
		bx.append(c)
		bx.append(d))
	while bx.size() < 2:
		await get_tree().process_frame
	return bx

## [番号, 中身]。鍵の期限切れなら、取り直してもう一度だけ送る
func rq(mth: int, path: String, data = null, q: String = "") -> Array:
	var r: Array = await _rq1(mth, path, data, q)
	if int(r[0]) == 401 and clk - ref_at > 50.0:
		ref_at = clk
		if await m.net._fresh():
			r = await _rq1(mth, path, data, q)
	return r
var ref_at := -999.0
const GET := HTTPClient.METHOD_GET
const PUT := HTTPClient.METHOD_PUT
const POST := HTTPClient.METHOD_POST
const PATCH := HTTPClient.METHOD_PATCH
const DEL := HTTPClient.METHOD_DELETE
const TS := {".sv": "timestamp"}

func note(t: String, good: bool = true) -> void:
	say = t
	say_ok = good

func err(r: Array) -> String:
	return "通信に失敗しました。電波を確かめてください" if int(r[0]) <= 0 else ("サーバーに断られました" if int(r[0]) in [401, 403] else "うまくいきませんでした（%d）" % int(r[0]))

func now_ms() -> float:
	return m.net._now() if m.net != null else Time.get_unix_time_from_system() * 1000.0

# ================================================= 部品
func open(k: String) -> void:
	say = ""
	ask = ""
	m.tch.close_all()
	m.menu_open = false
	m.page = k
	p.pick = {}
	p.tab.erase(k)
	match k:
		"mk":
			mk_sync()
		"rank":
			rank_load()
		"cq":
			cq_load()
		"chars":
			ro_load()
		"code":
			code_load()
		"bagm":
			sel = {}

func close() -> void:
	match m.page:
		"trade":
			if tr_open or tr_pick:
				tr_cancel("")
		"rushres":
			pass
	m.page = ""
	p.pick = {}

func home() -> void:
	open("hub")

## 二度押しで決まるボタン
func sure(k: String, fn: Callable) -> Callable:
	return func():
		if ask == k:
			ask = ""
			fn.call()
		else:
			ask = k
			ask_t = 4.0

func bar_note(y: float) -> void:
	var t := "通信中…" if busy else say
	if t != "":
		p.T(t, 24, y, p.W - 48.0, 22, Color(0.8, 0.9, 1.0) if busy else (Color(0.6, 1.0, 0.65) if say_ok else Color(1.0, 0.62, 0.5)))

func no_login() -> bool:
	if ok():
		return false
	p.ML("ログインすると使えます。取引所・共同クエスト・ランキングは、みんなで1つの世界を共有します。", 40, p.TOP + 60.0, p.W - 80.0, 27)
	p.B("ログインの画面を開く", p.W * 0.5 - 260.0, p.TOP + 220.0, 520, 84, func(): close(); p.open_cloud(), Color(0.14, 0.24, 0.42), 28)
	return true

# ---- 文字の入力
var ed_layer: CanvasLayer
var eds := {}
func edit(k: String, x: float, y: float, w: float, hh: float, ph: String, num: bool = false, mx: int = 40) -> void:
	var e: LineEdit = eds.get(k)
	if e == null:
		e = LineEdit.new()
		e.max_length = mx
		e.placeholder_text = ph
		e.context_menu_enabled = false
		if num:
			e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.02, 0.018, 0.97)
		sb.border_color = Color(0.6, 0.45, 0.24)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(3)
		sb.set_content_margin_all(6)
		e.add_theme_stylebox_override("normal", sb)
		var sf := sb.duplicate()
		sf.border_color = Color(1.0, 0.82, 0.45)
		e.add_theme_stylebox_override("focus", sf)
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		e.text_submitted.connect(func(_t): e.release_focus())
		ed_layer.add_child(e)
		eds[k] = e
	var r: Rect2 = p.R(x, y, w, hh)
	e.add_theme_font_size_override("font_size", int(22.0 * p.S))
	e.size = r.size
	# 画面のキーボードに隠れるときは、そのすぐ上へ逃がす
	var kb := float(DisplayServer.virtual_keyboard_get_height())
	if e.has_focus() and kb > 0.0:
		var vh: float = m.get_viewport().get_visible_rect().size.y
		r.position.y = minf(r.position.y, maxf(4.0, vh - kb * vh / maxf(1.0, float(DisplayServer.window_get_size().y)) - r.size.y - 8.0))
	e.position = r.position
	e.visible = true
	e.set_meta("f", Engine.get_process_frames())
	p.hit(x, y, w, hh, func(): e.grab_focus())

func txt(k: String) -> String:
	return (eds[k] as LineEdit).text.strip_edges() if eds.has(k) else ""

func set_txt(k: String, t: String) -> void:
	if eds.has(k):
		(eds[k] as LineEdit).text = t

func editing() -> bool:
	for k in eds:
		if (eds[k] as LineEdit).visible and (eds[k] as LineEdit).has_focus():
			return true
	return false

func unfocus() -> void:
	for k in eds:
		(eds[k] as LineEdit).release_focus()

static func comma(v) -> String:
	var s := str(int(absf(float(v))))
	var o := ""
	while s.length() > 3:
		o = "," + s.right(3) + o
		s = s.left(s.length() - 3)
	return ("-" if float(v) < 0.0 else "") + s + o

# ================================================= 入り口
func _s_hub() -> void:
	var it := [["ワールド取引所", "mk", Color(0.36, 0.23, 0.08)], [m.kt("共同クエスト　[J]"), "cq", Color(0.30, 0.20, 0.08)], ["ランキング", "rank", p.DARK],
		["キャラクター", "chars", Color(0.14, 0.24, 0.42)], ["紹介コード", "code", p.DARK], ["仲間とトレード", "trade", Color(0.14, 0.32, 0.18)],
		["突撃（やり込み）", "rushm", Color(0.34, 0.10, 0.07)], ["持ち物をまとめて整理", "bagm", p.DARK]]
	var bw: float = (p.W - 40.0) / 2.0
	var bh: float = minf(116.0, (p.H - p.TOP - 96.0) / 4.0)
	for i in it.size():
		var k: String = it[i][1]
		var on: bool = not (m.title_open and k in ["trade", "rushm", "bagm"])
		p.B(it[i][0], 20.0 + float(i % 2) * bw, p.TOP + 20.0 + float(i / 2) * bh, bw - 14.0, bh - 14.0, func(): (tr_toggle() if k == "trade" else open(k)), it[i][2], 28, on)
	p.T("取引所は、村の「取引職人 ガルド」に話しかけても開けます", 24, p.H - 34.0, p.W - 48.0, 21, p.DIM, 1)
	p.head("つながり・やり込み")

# ================================================= 品物の受け渡し
## ほかの人から来た品物を確かめて、こちらの形に直す。おかしな物は null
func norm(v):
	if not (v is Dictionary):
		return null
	var it := {}
	var bm: Dictionary = m.Items.bmap()
	var b := String(v.get("base", ""))
	if not bm.has(b) or not (v.get("name") is String) or not m.Items.RAR.has(String(v.get("rar", ""))):
		return null
	var B: Dictionary = bm[b]
	m.Items._seq += 1
	it["id"] = m.Items._seq
	it["slot"] = B["s"]
	it["t"] = B["t"]
	it["base"] = b
	it["name"] = String(v["name"]).left(50)
	it["rar"] = String(v["rar"])
	it["ilvl"] = clampi(int(_n(v.get("ilvl", 1))), 1, 200)
	it["reqLv"] = clampi(int(_n(v.get("reqLv", 1))), 1, 99)
	it["reqStr"] = clampi(int(_n(v.get("reqStr", 0))), 0, 999)
	it["set"] = String(v["set"]) if v.get("set") is String else ""
	for k in ["min", "max", "def", "blk"]:
		if v.get(k) is float or v.get(k) is int:
			it[k] = clampf(float(v[k]), 0.0, 100000.0)
	if it["slot"] == "weapon" and not (it.has("min") and it.has("max")):
		return null
	for k in ["mods", "imp"]:
		if v.get(k) is Dictionary:
			var o := {}
			for q in v[k]:
				if v[k][q] is float or v[k][q] is int:
					o[String(q)] = clampf(float(v[k][q]), -100000.0, 100000.0)
			it[k] = o
	if not it.has("mods"):
		it["mods"] = {}
	if v.get("cls") is String and m.Heroes.CLASSES.has(v["cls"]):
		it["cls"] = v["cls"]
	for k in ["dur", "sz"]:
		if v.get(k) is float or v.get(k) is int:
			it[k] = clampi(int(v[k]), 0, 100)
	return it

func _n(v) -> float:
	return float(v) if (v is float or v is int) else 0.0

## ブラウザ版の人にもそのまま渡せる形
func out(it: Dictionary) -> Dictionary:
	var o: Dictionary = it.duplicate(true)
	o["id"] = int(fposmod(now_ms(), 100000000.0)) * 10 + randi() % 10
	if String(o.get("set", "")) == "":
		o.erase("set")
	return o

func tradable(it) -> bool:
	return it != null and not it.get("tp", false) and m.Items.SLOTS.has(String(it.get("slot", ""))) and m.Items.bmap().has(String(it.get("base", "")))

## 今の装備とくらべた割合（%）。くらべられなければ null
func cmp_pct(it):
	var sl := String(it.get("slot", ""))
	var c = m.eq.get(sl)
	if sl == "ring" and m.eq.get("ring2") != null and (c == null or m.it_score(m.eq["ring2"]) < m.it_score(c)):
		c = m.eq["ring2"]
	if c == null:
		return null
	return int(round((m.it_score(it) / maxf(0.1, m.it_score(c)) - 1.0) * 100.0))

# ================================================= ワールド取引所
const FEE := 0.10
const NPCN := ["ガルド", "ミーナ", "ロイド", "セリア", "ダンカン", "ユリウス", "アメリア", "バルト", "リーゼ", "カイル", "ノエル", "ヴィクター", "フィオナ", "オスカー", "レナ", "ジーク", "エルザ", "トマス", "ルシア", "ハーゲン", "シャルル", "イリス", "マルコ", "ベアトリス", "ヨハン", "クロエ", "アーサー", "ミレイユ", "レオン", "サーシャ", "ディーン", "ナタリア", "ボルク", "エレナ", "グスタフ", "ティナ"]
const RM := {"normal": 0.8, "magic": 2.5, "rare": 7.0, "unique": 110.0, "set": 45.0, "elite": 250.0, "class": 28.0}
const SLF := [["", "全部位"], ["weapon", "武器"], ["shield", "盾・補助"], ["helm", "兜"], ["armor", "鎧"], ["gloves", "手袋"], ["boots", "靴"], ["belt", "帯"], ["ring", "指輪"], ["amulet", "首飾り"]]
const RAF := [["", "全レア度"], ["normal", "通常"], ["magic", "魔法"], ["rare", "レア"], ["unique", "ユニーク"], ["set", "セット"], ["elite", "エリート"], ["class", "職業専用"]]
const SOF := [["new", "新着順"], ["cheap", "安い順"], ["dear", "高い順"], ["lv", "レベル順"]]
var mk_all: Array = []
var mk_f := {"sl": 0, "ra": 0, "cl": 0, "so": 0}
var mk_load := false
var seeding := false

func mk_ok() -> bool:
	return ok() and not m.ura

func _save_push() -> bool:
	m.save_game()
	if m.cloud != null and m.cloud.logged_in():
		return await m.cloud.push_now()
	return true

func mk_sync() -> void:
	if not mk_ok() or busy:
		return
	busy = true
	await mk_reconcile()
	await mk_mail()
	await mk_fetch()
	busy = false
	mk_seed()

func mk_fetch() -> void:
	var r: Array = await rq(GET, "market/listings", null, "&orderBy=%22at%22&limitToLast=400")
	if int(r[0]) != 200:
		note(err(r), false)
		return
	mk_all = []
	mk_load = true
	if not (r[1] is Dictionary):
		return
	for k in r[1]:
		var v = r[1][k]
		if not (v is Dictionary) or v.has("sold") or not (v.get("it") is String):
			continue
		var it = norm(JSON.parse_string(v["it"]))
		if it == null:
			continue
		mk_all.append({"id": String(k), "it": it, "raw": v, "p": int(_n(v.get("p", 0))), "at": _n(v.get("at", 0)), "s": String(v.get("seller", "")), "sn": String(v.get("sn", "？")).left(20), "npc": v.get("npc") == true, "lv": int(_n(v.get("lv", 0)))})

func mine() -> Array:
	return mk_all.filter(func(x): return x["s"] == uid())

func mk_view() -> Array:
	var q := txt("mkq")
	var p0 := float(txt("mk0")) if txt("mk0").is_valid_int() else 0.0
	var p1 := float(txt("mk1")) if txt("mk1").is_valid_int() else 0.0
	var sl: String = SLF[mk_f["sl"]][0]
	var ra: String = RAF[mk_f["ra"]][0]
	var cl: String = "" if int(mk_f["cl"]) == 0 else String(m.Heroes.ORDER[int(mk_f["cl"]) - 1])
	var o := mk_all.filter(func(x):
		var it: Dictionary = x["it"]
		var cn: String = m.Heroes.CLASSES[it["cls"]]["name"] if it.has("cls") else ""
		return (q == "" or String(it["name"]).contains(q) or String(it["base"]).contains(q) or cn.contains(q)) and (sl == "" or it["slot"] == sl) and (ra == "" or it["rar"] == ra) and (cl == "" or it.get("cls", "") == cl) and (p0 <= 0.0 or x["p"] >= p0) and (p1 <= 0.0 or x["p"] <= p1))
	match SOF[mk_f["so"]][0]:
		"cheap": o.sort_custom(func(a, b): return a["p"] < b["p"])
		"dear": o.sort_custom(func(a, b): return a["p"] > b["p"])
		"lv": o.sort_custom(func(a, b): return a["lv"] > b["lv"])
		_: o.sort_custom(func(a, b): return a["at"] > b["at"])
	return o

func auto_price(it: Dictionary) -> int:
	var v: float = (40.0 + float(it["ilvl"]) * 14.0) * float(RM.get(it["rar"], 1.0)) * (1.0 + minf(3.0, maxf(0.0, m.it_score(it)) / 4.0)) * randf_range(0.85, 1.25) * (1.0 + float(it["mods"].size()) * 0.12)
	return clampi(int(round(v / 10.0)) * 10 if v > 1000.0 else int(round(v)), 5, 900000000)

## 商会の出品（人の出品が少ないときの品ぞろえ）。どの端末からも10分に一度だけ
func mk_seed() -> void:
	if not mk_ok() or seeding or not mk_load:
		return
	seeding = true
	var npc := mk_all.filter(func(x): return x["npc"])
	var target := clampi(34 - mini(18, mk_all.size() - npc.size()), 16, 34)
	var t := now_ms()
	var rm: Array = []
	for x in npc:
		var age: float = t - float(x["at"])
		if not (x["it"]["rar"] in ["normal", "magic"]) or age > 10800000.0 or (age > 1800000.0 and randf() < minf(0.7, (age - 1800000.0) / 9000000.0 * 0.7 + 0.1)):
			rm.append(x)
	rm = rm.slice(0, 8)
	var need := mini(10, maxi(0, target - (npc.size() - rm.size())))
	if need > 0 or not rm.is_empty():
		var s0: Array = await rq(GET, "market/seed/at")
		if int(s0[0]) == 200 and not ((s0[1] is float or s0[1] is int) and t - float(s0[1]) < 600000.0) and int((await rq(PUT, "market/seed/at", TS))[0]) == 200:
			var up := {}
			for x in rm:
				up[x["id"]] = null
			for i in need:
				var it: Dictionary = m.Items.gen(m.rng, randi_range(3, 70), {"mf": 0.0})
				for k in 20:
					if it["rar"] in ["normal", "magic"] and not it.has("cls") and (it["rar"] == "magic" or randf() < 0.15):
						break
					it = m.Items.gen(m.rng, randi_range(3, 70), {"mf": 0.0})
				if not (it["rar"] in ["normal", "magic"]) or it.has("cls"):
					continue
				var n := randi() % NPCN.size()
				up["-g%s%05d" % [String.num_int64(int(t), 36), randi() % 100000]] = _lst("npc_%d" % (n + 1), NPCN[n], it, auto_price(it), true)
			if int((await rq(PATCH, "market/listings", up))[0]) == 200:
				await mk_fetch()
	seeding = false

func _lst(sid: String, sn: String, it: Dictionary, pr: int, npc: bool = false) -> Dictionary:
	var o := {"seller": sid, "sn": sn.left(20), "n": String(it["name"]).left(50), "sl": it["slot"], "r": it["rar"], "lv": int(it["reqLv"]), "c": String(it.get("cls", "")), "p": pr, "at": TS, "it": JSON.stringify(out(it))}
	if npc:
		o["npc"] = true
	return o

## 買ったのに、受け取る前に切れた物を受け取り直す
func mk_reconcile() -> void:
	var r: Array = await rq(GET, "market/listings", null, "&orderBy=%22sold%22&equalTo=%22" + uid() + "%22")
	if int(r[0]) != 200 or not (r[1] is Dictionary):
		return
	for k in r[1]:
		var v: Dictionary = r[1][k]
		if not v.has("paid"):
			var it = norm(JSON.parse_string(String(v.get("it", ""))))
			if it == null or m.bag.find(null) < 0 or m.gold < int(_n(v.get("p", 0))):
				continue
			await _take(String(k), v, it)
		await _settle(String(k), v)

func _take(id: String, v: Dictionary, it: Dictionary) -> void:
	m.gold -= int(_n(v["p"]))
	m.bag[m.bag.find(null)] = it
	await _save_push()
	await rq(PATCH, "market/listings/" + id, {"paid": 1})

func _settle(id: String, v: Dictionary) -> void:
	if v.get("npc") != true:
		var r: Array = await rq(PUT, "market/mail/%s/%s" % [v["seller"], id], {"g": int(floor(_n(v["p"]) * (1.0 - FEE))), "n": v["n"], "at": TS, "b": m.net.pn})
		if int(r[0]) != 200 and int(r[0]) != 401:
			return                       # 売上が届いていないうちは消さない（次に開いたとき、続きから）
	await rq(DEL, "market/listings/" + id)

func mk_mail() -> void:
	var r: Array = await rq(GET, "market/mail/" + uid())
	if int(r[0]) != 200 or not (r[1] is Dictionary):
		return
	var sum := 0
	var n := 0
	for k in r[1]:
		var v = r[1][k]
		var g := clampi(int(_n(v.get("g", 0))), 0, 1000000000) if v is Dictionary else 0
		# 先に消せた物だけ受け取る（二重に受け取らない）
		if int((await rq(DEL, "market/mail/%s/%s" % [uid(), k]))[0]) == 200 and g > 0:
			sum += g
			n += 1
	if sum > 0:
		m.gold += sum
		note("売上 %sG（%d件）を受け取りました" % [comma(sum), n])
		m.sfx("equip")
		await _save_push()

func mk_buy(x: Dictionary) -> void:
	if busy or not mk_ok():
		return
	if x["s"] == uid():
		note("自分の出品は買えません", false)
	elif m.gold < x["p"]:
		note("金貨が足りません（%sG 必要）" % comma(x["p"]), false)
	elif m.bag.find(null) < 0:
		note("持ち物がいっぱいです", false)
	else:
		busy = true
		# 先に「買った」と印を付けられた人だけが受け取れる（2人目はサーバーが断る）
		var r: Array = await rq(PATCH, "market/listings/" + x["id"], {"sold": uid()})
		if int(r[0]) == 200:
			await _take(x["id"], x["raw"], x["it"])
			await _settle(x["id"], x["raw"])
			note("購入しました：%s（-%sG）" % [x["it"]["name"], comma(x["p"])])
			m.sfx("equip")
			p.pick = {}
		else:
			note("ほかの人に買われたか、取り下げられました" if int(r[0]) in [401, 403] else err(r), false)
		await mk_fetch()
		busy = false

func mk_sell(i: int) -> void:
	var it = m.bag[i]
	var t := txt("mkprice")
	var pr := int(t) if t.is_valid_int() else 0
	if busy or not mk_ok() or not tradable(it):
		return
	if pr < 1 or pr > 999999999:
		note("価格を 1〜999,999,999 の数字で入れてください", false)
	elif mine().size() >= 30:
		note("出品できるのは30件までです", false)
	else:
		busy = true
		var r: Array = await rq(POST, "market/listings", _lst(uid(), m.net.pn, it, pr))
		if int(r[0]) == 200 and is_same(m.bag[i], it):
			m.bag[i] = null
			await _save_push()
			note("出品しました：%s（売れると %sG）" % [it["name"], comma(floor(float(pr) * (1.0 - FEE)))])
			m.sfx("equip")
			set_txt("mkprice", "")
			p.pick = {}
		elif int(r[0]) == 200:
			await rq(DEL, "market/listings/" + String(r[1]["name"]))
		else:
			note(err(r), false)
		await mk_fetch()
		busy = false

func mk_cancel(x: Dictionary) -> void:
	if busy or not mk_ok():
		return
	if m.bag.find(null) < 0:
		note("持ち物に空きがありません", false)
		return
	busy = true
	var r: Array = await rq(DEL, "market/listings/" + x["id"])
	if int(r[0]) == 200:
		m.bag[m.bag.find(null)] = x["it"]
		await _save_push()
		note("取り下げました：" + String(x["it"]["name"]))
		p.pick = {}
	else:
		note("取り下げられません（すでに売れた可能性があります）", false)
	await mk_fetch()
	busy = false

func _cyc(k: String, n: int) -> void:
	mk_f[k] = (int(mk_f[k]) + 1) % n
	p.scr["mk"] = 0.0
	p.pick = {}

func _s_mk() -> void:
	var tb: int = p.tab.get("mk", 0)
	var gw: float = p.W - p.DW - 44.0
	if m.ura:
		p.ML("裏の冒険のキャラクターは、取引所を使えません。普段の冒険のキャラクターで来てください。", 40, p.TOP + 60.0, p.W - 80.0, 27)
	elif not no_login():
		var it = null
		var ac: Array = []
		var nt := ""
		var top: float = p.TOP + 56.0
		bar_note(p.TOP + 34.0)
		if tb == 1:
			var ix: Array = []
			for i in m.bag.size():
				ix.append(m.bag[i] if tradable(m.bag[i]) else null)
			p.grid("mk", ix, "mks", top)
			if p.pick.get("k") == "mks":
				it = m.bag[int(p.pick["i"])]
				if tradable(it):
					var bi: int = p.pick["i"]
					ac = [["この価格で出品する", func(): mk_sell(bi), Color(0.16, 0.32, 0.12)]]
			nt = "出品する物を左から選んでください。\n\n出品中の物は取引所に預けられ、いつでも取り下げられます。\n売れると、手数料10%を引いた金貨を、次に取引所を開いたときに受け取れます。"
		else:
			var l := mine() if tb == 2 else mk_view()
			if tb == 0:
				top += 62.0
			var rh := 84.0
			var y0: float = p.region("mk", 14, top, gw + 6.0, p.H - top - 8.0, float(l.size()) * rh + 8.0) + 4.0
			if l.is_empty():
				p.T("読み込み中…" if busy else ("出品中の物はありません" if tb == 2 else "条件に合う出品がありません"), 14, top + 70.0, gw, 26, p.DIM, 1)
			for i in l.size():
				var y := y0 + float(i) * rh
				if p.vis(y, rh, top, p.H):
					_mk_row(l[i], y, gw, rh - 6.0)
			if p.pick.get("k") in ["mk", "mkm"]:
				for x in mk_all:
					if x["id"] == p.pick["i"]:
						it = x["it"]
						if x["s"] == uid():
							ac = [["もう一度押すと取り下げ" if ask == "c" + x["id"] else "取り下げる", sure("c" + x["id"], mk_cancel.bind(x)), Color(0.34, 0.12, 0.07)]]
						else:
							ac = [[("もう一度押すと購入" if ask == "b" + x["id"] else "%sG で購入" % comma(x["p"])), sure("b" + x["id"], mk_buy.bind(x)), Color(0.16, 0.32, 0.12)]]
			nt = "品物を押すと、説明と「今の装備とのくらべ」が出ます。\n\n所持金 %sG\n\n売買は、ブラウザ版の人とも共通です。" % comma(m.gold)
			if tb == 0:
				p._cover(p.TOP, top)
				bar_note(p.TOP + 34.0)
				edit("mkq", 16, top - 62.0, 230, 52, "名前・職業でさがす")
				edit("mk0", 254, top - 62.0, 104, 52, "最低G", true, 9)
				edit("mk1", 364, top - 62.0, 104, 52, "最高G", true, 9)
				var bx2 := 476.0
				var bw2: float = (gw + 14.0 - bx2) / 4.0
				p.B(SLF[mk_f["sl"]][1], bx2, top - 62.0, bw2 - 6.0, 52, _cyc.bind("sl", SLF.size()), p.DARK, 20)
				p.B(RAF[mk_f["ra"]][1], bx2 + bw2, top - 62.0, bw2 - 6.0, 52, _cyc.bind("ra", RAF.size()), p.DARK, 20)
				p.B("全職業" if int(mk_f["cl"]) == 0 else String(m.Heroes.CLASSES[m.Heroes.ORDER[int(mk_f["cl"]) - 1]]["name"]) + "専用", bx2 + bw2 * 2.0, top - 62.0, bw2 - 6.0, 52, _cyc.bind("cl", m.Heroes.ORDER.size() + 1), p.DARK, 20)
				p.B(SOF[mk_f["so"]][1], bx2 + bw2 * 3.0, top - 62.0, bw2 - 6.0, 52, _cyc.bind("so", SOF.size()), p.DARK, 20)
		p.detail(it, ac, nt)
		if tb == 1 and tradable(it):
			var dx: float = p.W - p.DW - 2.0
			var dy: float = p.H - 16.0 - 72.0 - 104.0
			p.main.skin.wall(p.h, p.R(dx + 6.0, dy, p.DW - 24.0, 100), 0.8)
			edit("mkprice", dx + 12.0, dy + 6.0, 220, 52, "希望価格", true, 9)
			p.T("G　目安 %s" % comma(auto_ref(it)), dx + 240.0, dy + 32.0, 170, 20, p.DIM)
			var pv := int(txt("mkprice")) if txt("mkprice").is_valid_int() else 0
			p.T("売れると受け取る額 %sG" % comma(floor(float(pv) * (1.0 - FEE))) if pv > 0 else "手数料は売上の10%", dx + 12.0, dy + 80.0, p.DW - 30.0, 20, Color(0.65, 1.0, 0.7))
	p.head("取引所 %sG" % comma(m.gold), ["さがす・買う", "出品する", "自分の出品"], "mk")
	if mk_ok():
		p.B("更新", p.W - 262.0, 9, 94, 60, mk_sync, p.DARK, 23)

func auto_ref(it: Dictionary) -> int:
	return int((40.0 + float(it["ilvl"]) * 14.0) * float(RM.get(it["rar"], 1.0)) * (1.0 + minf(3.0, maxf(0.0, m.it_score(it)) / 4.0)))

func _mk_row(x: Dictionary, y: float, w: float, rh: float) -> void:
	var it: Dictionary = x["it"]
	var on: bool = p.pick.get("i") is String and p.pick["i"] == x["id"]
	var r: Rect2 = p.R(16, y, w - 6.0, rh)
	m.skin.plank(p.h, r, Color(0.36, 0.24, 0.09) if on else Color(0.10, 0.075, 0.06), Color(1.0, 0.8, 0.42) if on else p.EDGE, r.has_point(m.hover_pos))
	p.mcell(it, 26, y + 9.0, rh - 18.0, "", false)
	var col: Color = m.Items.color_of(it)
	p.T(String(it["name"]) + ("　【%s専用】" % m.Heroes.CLASSES[it["cls"]]["name"] if it.has("cls") else ""), rh + 22.0, y + 21.0, w - rh - 230.0, 23, col)
	var md: Array = []
	for k in it["mods"]:
		if md.size() < 3:
			md.append(m.Items.mtxt(k, it["mods"][k]))
	p.T("%s　必要Lv%d　出品：%s" % [it["base"], it["reqLv"], "あなた" if x["s"] == uid() else x["sn"]], rh + 22.0, y + 43.0, w - rh - 230.0, 17, p.DIM)
	p.T("　".join(md), rh + 22.0, y + 62.0, w - rh - 230.0, 17, Color(0.72, 0.78, 1.0))
	p.T("%sG" % comma(x["p"]), w - 196.0, y + 27.0, 180, 24, Color(1.0, 0.88, 0.45), 2)
	var q = cmp_pct(it) if x["s"] != uid() else null
	if q != null:
		p.T("▲ 今より +%d%%" % q if q > 8 else ("▼ %d%%" % q if q < -8 else "≒ 同じくらい"), w - 196.0, y + 56.0, 180, 18, Color(0.5, 0.95, 0.6) if q > 8 else (Color(1.0, 0.6, 0.45) if q < -8 else p.DIM), 2)
	p.hit(16, y, w - 6.0, rh, p._pick.bind("mk", x["id"]))

# ================================================= ランキング
var rk: Array = []
var rk_t := 6.0
var rk_lv := 0              # サーバーに載っているレベル
var rk_at := 0.0
func rank_push() -> void:
	# レベルの上げ幅はサーバーが決めている（20秒で1つまで）ので、少しずつ追いつく
	if not ok() or m.ura or m.title_open or busy:
		return
	if rk_at == 0.0:
		var r: Array = await rq(GET, "leaderboard/" + uid())
		if int(r[0]) != 200:
			return
		rk_lv = int(_n(r[1].get("level", 0))) if r[1] is Dictionary else 0
		rk_at = _n(r[1].get("updatedAt", 0)) if r[1] is Dictionary else 1.0
	var mx := 8 if rk_lv == 0 else rk_lv + int((now_ms() - rk_at) / 20000.0)
	var lv := clampi(m.plvl, 1, mini(99, mx))
	if lv <= rk_lv:
		return
	if int((await rq(PUT, "leaderboard/" + uid(), {"name": String(m.net.pn).left(16), "level": lv, "class": m.cls, "updatedAt": TS}))[0]) == 200:
		rk_lv = lv
		rk_at = now_ms()

func rank_load() -> void:
	if not ok():
		return
	busy = true
	var r: Array = await rq(GET, "leaderboard", null, "&orderBy=%22level%22&limitToLast=50")
	busy = false
	if int(r[0]) != 200:
		note(err(r), false)
		return
	rk = []
	if r[1] is Dictionary:
		for k in r[1]:
			if r[1][k] is Dictionary:
				rk.append({"u": k, "n": String(r[1][k].get("name", "？")).left(16), "l": int(_n(r[1][k].get("level", 1))), "c": String(r[1][k].get("class", ""))})
	rk.sort_custom(func(a, b): return a["l"] > b["l"])

func _s_rank() -> void:
	if not no_login():
		bar_note(p.TOP + 34.0)
		var y0: float = p.region("rk", 40, p.TOP + 52.0, p.W - 80.0, p.H - p.TOP - 60.0, float(rk.size()) * 66.0 + 8.0) + 4.0
		for i in rk.size():
			var y := y0 + float(i) * 66.0
			if not p.vis(y, 60, p.TOP, p.H):
				continue
			var me: bool = rk[i]["u"] == uid()
			m.skin.plank(p.h, p.R(60, y, p.W - 124.0, 58), Color(0.36, 0.24, 0.09) if me else Color(0.10, 0.075, 0.06), [Color(1.0, 0.84, 0.35), Color(0.8, 0.85, 0.95), Color(0.85, 0.55, 0.3)][i] if i < 3 else p.EDGE, false)
			if i < 3:
				m.skin.skull(p.h, p.R(100, y + 29.0, 0, 0).position, 56.0 * p.S, 0.0, true)
			else:
				p.T("%d" % (i + 1), 70, y + 29.0, 60, 25, p.GOLD, 1)
			p.T(rk[i]["n"] + ("（あなた）" if me else ""), 150, y + 29.0, p.W - 620.0, 26)
			p.T(m.Heroes.CLASSES.get(rk[i]["c"], {"name": "？"})["name"], p.W - 430.0, y + 29.0, 160, 23, p.DIM)
			p.T("Lv %d" % rk[i]["l"], p.W - 250.0, y + 29.0, 160, 27, p.GOLD, 2)
	p.head("ランキング（レベル）")

# ================================================= 共同クエスト
var cq_def := {}
var cq_tot := {}
var cq_own := {}
var cq_done := {}
var cq_pend := {}
var cq_t := 5.0
var cq_busy := false
var cq_ready := false
func cq_load() -> void:
	if not ok():
		return
	busy = true
	var a: Array = await rq(GET, "quests")
	var b: Array = await rq(GET, "questProgress")
	var c: Array = await rq(GET, "players/%s/questDone" % uid())
	busy = false
	if int(a[0]) != 200:
		note(err(a), false)
		return
	cq_def = a[1] if a[1] is Dictionary else {}
	cq_done = c[1] if c[1] is Dictionary else {}
	cq_tot = {}
	cq_own = {}
	if b[1] is Dictionary:
		for q in b[1]:
			var by = b[1][q].get("by", {}) if b[1][q] is Dictionary else {}
			var t := 0
			for u in by:
				var n := int(_n(by[u].get("n", 0))) if by[u] is Dictionary else 0
				t += n
				if u == uid():
					cq_own[q] = n
			cq_tot[q] = t
	cq_ready = true

func _cq_n(q: String) -> int:
	return int(cq_tot.get(q, 0)) + int(cq_pend.get(q, 0))
func _cq_after(q: String) -> Array:
	var a = cq_def[q].get("after")
	return a if a is Array else (a.values() if a is Dictionary else [])
func _cq_isdone(q: String) -> bool:
	return cq_def.has(q) and _cq_n(q) >= int(_n(cq_def[q].get("goal", 0)))
func _cq_open(q: String) -> bool:
	return _cq_after(q).all(func(x): return _cq_isdone(String(x)))

func cq_bump(metric: String, n: int = 1) -> void:
	if not cq_ready or m.ura:
		return
	for q in cq_def:
		if cq_def[q] is Dictionary and String(cq_def[q].get("metric", "")) == metric and _cq_open(q) and not _cq_isdone(q):
			cq_pend[q] = int(cq_pend.get(q, 0)) + n
			if _cq_isdone(q):
				m.talk.sys("共同クエスト「%s」を達成！ [J]で報酬を受け取れます" % cq_def[q].get("name", ""), "good")

func cq_kill(boss: bool, champ: bool) -> void:
	cq_bump("kill")
	if champ:
		cq_bump("champ")
	if boss:
		cq_bump("boss")

func cq_item(it) -> void:
	if it != null and String(it.get("rar", "")) in ["rare", "unique", "set", "elite", "class"]:
		cq_bump("rare")

func cq_flush() -> void:
	if not ok() or m.title_open or cq_busy or m.ura:
		return
	cq_busy = true
	if not cq_ready:
		var b0 := busy
		await cq_load()
		busy = b0
	for q in cq_pend.keys():
		var k := mini(int(cq_pend[q]), 40)
		if k <= 0:
			continue
		var n := int(cq_own.get(q, 0)) + k
		if int((await rq(PUT, "questProgress/%s/by/%s" % [q, uid()], {"n": n, "at": TS}))[0]) == 200:
			cq_pend[q] = int(cq_pend[q]) - k
			cq_own[q] = n
			cq_tot[q] = int(cq_tot.get(q, 0)) + k
	cq_busy = false

func cq_claim(q: String) -> void:
	if busy or not _cq_isdone(q) or cq_done.has(q):
		return
	busy = true
	await cq_flush()
	var r: Array = await rq(PUT, "players/%s/questDone/%s" % [uid(), q], TS)
	busy = false
	if int(r[0]) != 200:
		note("受け取れませんでした。少し待ってからもう一度押してください", false)
		return
	cq_done[q] = now_ms()
	var g := clampi(int(_n(cq_def[q].get("gold", 0))), 0, 100000000)
	m.gold += g
	note("報酬：%sG・称号「%s」を受け取りました" % [comma(g), cq_def[q].get("title", "")])
	m.sfx("equip")
	m.save_game()

func _s_cq() -> void:
	if not no_login():
		bar_note(p.TOP + 34.0)
		var ids := cq_def.keys().filter(func(q): return cq_def[q] is Dictionary)
		ids.sort_custom(func(a, b): return _n(cq_def[a].get("order", 0)) < _n(cq_def[b].get("order", 0)))
		var rh := 138.0
		var y0: float = p.region("cq", 14, p.TOP + 52.0, p.W - 28.0, p.H - p.TOP - 60.0, float(ids.size()) * rh + 60.0) + 4.0
		if ids.is_empty():
			p.T("読み込み中…" if busy else "共同クエストは、まだありません", 14, p.TOP + 130.0, p.W - 28.0, 27, p.DIM, 1)
		for i in ids.size():
			var y := y0 + float(i) * rh
			if not p.vis(y, rh, p.TOP, p.H):
				continue
			var q: String = ids[i]
			var d: Dictionary = cq_def[q]
			var goal := maxi(1, int(_n(d.get("goal", 1))))
			var tot := mini(goal, _cq_n(q))
			var own := int(cq_own.get(q, 0)) + int(cq_pend.get(q, 0))
			var mn := int(_n(d.get("min", 0)))
			var lock := not _cq_open(q)
			var dn := _cq_isdone(q)
			m.skin.plank(p.h, p.R(18, y, p.W - 40.0, rh - 10.0), Color(0.13, 0.19, 0.1) if dn else Color(0.10, 0.075, 0.06), Color(0.55, 0.9, 0.55) if dn else p.EDGE, false)
			p.T(String(d.get("name", q)), 44, y + 28.0, 460, 26, p.DIM if lock else p.GOLD)
			p.T("報酬 %sG・称号「%s」" % [comma(_n(d.get("gold", 0))), d.get("title", "")], 520, y + 28.0, p.W - 570.0, 20, p.DIM)
			p.T(String(d.get("desc", "")), 44, y + 57.0, p.W - 100.0, 21)
			p.h.draw_rect(p.R(44, y + 76.0, p.W - 420.0, 18), Color(0.05, 0.035, 0.03))
			p.h.draw_rect(p.R(44, y + 76.0, (p.W - 420.0) * float(tot) / float(goal), 18), Color(0.45, 0.72, 0.42) if dn else Color(0.75, 0.52, 0.18))
			p.T("みんなで %s / %s（%d%%）　あなた %d（受け取りには %d 以上）" % [comma(tot), comma(goal), tot * 100 / goal, own, mn], 44, y + 110.0, p.W - 420.0, 19, p.DIM)
			if lock:
				p.T("前のクエストで解放", p.W - 350.0, y + 88.0, 300, 21, p.DIM, 1)
			elif cq_done.has(q):
				p.T("✔ 受け取り済み", p.W - 350.0, y + 88.0, 300, 22, Color(0.6, 1.0, 0.65), 1)
			elif dn and own >= mn and not m.title_open:
				p.B("報酬を受け取る", p.W - 350.0, y + 62.0, 300, 56, cq_claim.bind(q), Color(0.36, 0.23, 0.08), 23)
			elif dn:
				p.T("ゲーム中に受け取れます" if m.title_open else "あなたの分が足りません", p.W - 350.0, y + 88.0, 300, 21, Color(1.0, 0.7, 0.5), 1)
	p.head("共同クエスト（全員で進める）")

# ================================================= キャラクター
## いま遊んでいない人物は user://ro_<番号>.dat と、クラウドの players/<uid>/settings/gd に残す
var ro: Array = []           # [{id, sv, t, src}]
func ro_new() -> String:
	return "g%s%04d" % [String.num_int64(int(Time.get_unix_time_from_system()), 36), randi() % 10000]

func ro_put(sv: Dictionary) -> void:
	if sv.is_empty() or m.testing:
		return
	if String(sv.get("cid", "")) == "":
		sv["cid"] = ro_new()
	var f := FileAccess.open("user://ro_%s.dat" % sv["cid"], FileAccess.WRITE)
	if f:
		f.store_string(var_to_str(sv))
		f.close()
	if ok():
		rq(PUT, "players/%s/settings/gd/%s" % [uid(), sv["cid"]], {"d": var_to_str(sv), "t": int(sv.get("t", 0))})

func _idok(s: String) -> bool:
	return s != "" and s.length() < 40 and s.is_valid_filename() and not s.contains(".")

func ro_load() -> void:
	var by := {}
	for fn in DirAccess.get_files_at("user://"):
		if fn.begins_with("ro_") and fn.ends_with(".dat"):
			var v = str_to_var(FileAccess.get_file_as_string("user://" + fn))
			if v is Dictionary:
				by[fn.trim_prefix("ro_").trim_suffix(".dat")] = {"sv": v, "t": int(v.get("t", 0)), "src": ""}
	_ro_list(by)
	if not ok():
		return
	busy = true
	var a: Array = await rq(GET, "players/%s/settings/gd" % uid())
	var b: Array = await rq(GET, "players/%s/characters" % uid())
	busy = false
	if a[1] is Dictionary:
		for k in a[1]:
			var e = a[1][k]
			if e is Dictionary and _idok(String(k)):
				var v2 = str_to_var(String(e.get("d", "")))
				if v2 is Dictionary and int(e.get("t", 0)) > int(by.get(k, {}).get("t", 0)):
					by[k] = {"sv": v2, "t": int(e.get("t", 0)), "src": "c"}
	if b[1] is Dictionary:
		for k in b[1]:
			if b[1][k] is Dictionary and _idok(String(k)) and not by.has("b_" + String(k)):
				var s3 := from_web(b[1][k])
				if not s3.is_empty():
					s3["cid"] = "b_" + String(k)
					by["b_" + String(k)] = {"sv": s3, "t": int(s3["t"]), "src": "w"}
	_ro_list(by)

func _ro_list(by: Dictionary) -> void:
	ro = []
	for k in by:
		if k != m.cid or m.ura:
			by[k]["id"] = k
			ro.append(by[k])
	ro.sort_custom(func(x, y): return x["t"] > y["t"])

## ブラウザ版のキャラクターを、こちらのセーブの形に直す
func from_web(c: Dictionary) -> Dictionary:
	var j := func(k: String) -> Dictionary:
		var v = JSON.parse_string(String(c.get(k, "")))
		return v if v is Dictionary else {}
	if not m.Heroes.CLASSES.has(String(c.get("class", ""))):
		return {}
	var s: Dictionary = j.call("stats")
	var pg: Dictionary = j.call("progress")
	var e: Dictionary = j.call("equipment")
	var base: Array = m.CLS[c["class"]]["st"]
	var eq := {}
	for sl in m.EQ_ALL:
		var it = norm(e["eq"].get(sl)) if e.get("eq") is Dictionary else null
		if it != null:
			eq[sl] = it
	var li := func(a) -> Array:
		var o: Array = []
		if a is Array:
			for x in a:
				o.append(norm(x))
		o.resize(m.BAG_N)
		return o
	var sk := {}
	var js: Dictionary = j.call("skills")
	for k in js:
		if m.SkData.SK.has(k) and int(_n(js[k])) > 0:
			sk[k] = int(_n(js[k]))
	var wp := {1: true}
	if pg.get("wp") is Array:
		for f in pg["wp"]:
			wp[clampi(int(_n(f)), 1, m.Areas.FLOORS)] = true
	var pt := {"hp": 3, "mp": 1, "rj": 0, "big": 0}
	if s.get("pot") is Dictionary:
		for k in pt:
			pt[k] = clampi(int(_n(s["pot"].get(k, pt[k]))), 0, 99)
	var ev := {}
	if s.get("evi") is Dictionary:
		for k in m.EVI_K:
			ev[k] = clampi(int(_n(s["evi"].get(k, 0))), 0, 999)
	return {"cls": c["class"], "sex": "", "floor": clampi(int(_n(pg.get("floor", 1))), 1, m.Areas.FLOORS), "diff": clampi(int(_n(pg.get("diff", 0))), 0, 2), "lvl": clampi(int(_n(c.get("level", 1))), 1, 99), "xp": _n(c.get("exp", 0)),
		"bs": maxi(0, int(_n(s.get("str", 0))) - int(base[0])), "bd": maxi(0, int(_n(s.get("dex", 0))) - int(base[1])), "bv": maxi(0, int(_n(s.get("vit", 0))) - int(base[2])), "be": maxi(0, int(_n(s.get("ene", 0))) - int(base[3])),
		"sp": maxi(0, int(_n(s.get("statPts", 0)))), "kp": maxi(0, int(_n(s.get("skillPts", 0)))), "gold": clampi(int(_n(s.get("gold", 0))), 0, 2000000000), "pots": pt, "skl": sk, "wps": wp, "evi": ev,
		"eq": eq, "bag": li.call(JSON.parse_string(String(c.get("inventory", "")))), "stash": li.call(e.get("stash")), "t": int(_n(c.get("updatedAt", 0)) / 1000.0)}

func ro_go(e: Dictionary) -> void:
	if m.net != null and m.net.live_on:
		note("みんなで冒険中は切りかえられません", false)
		return
	if m.mode != "":
		m.leave_special()
	var was: bool = m.ura
	if not m.ura:
		m.save_game()
		ro_put(m._read_save(false))
	var sv: Dictionary = e["sv"].duplicate(true)
	sv["cid"] = e["id"]
	sv["t"] = int(Time.get_unix_time_from_system())
	m.backup(false)
	m._write_save(var_to_str(sv), false)
	if was:
		m.save_game()
		m.ura = false
	m.apply_save(sv)
	m.title_sv = m._sum(sv)
	m.title_open = false
	m.pause_open = false
	close()
	m.save_game(true)
	m.msg_text = "%s Lv%d で再開した" % [m.Heroes.CLASSES[m.cls]["name"], m.plvl]
	m.msg_t = 3.0

func ro_del(e: Dictionary) -> void:
	if e["src"] == "w":
		return
	DirAccess.remove_absolute("user://ro_%s.dat" % e["id"])
	if ok():
		await rq(DEL, "players/%s/settings/gd/%s" % [uid(), e["id"]])
	note("削除しました")
	ro_load()

func _s_chars() -> void:
	bar_note(p.TOP + 34.0)
	var rh := 92.0
	var y0: float = p.region("ro", 14, p.TOP + 52.0, p.W - 28.0, p.H - p.TOP - 60.0, float(ro.size() + 1) * rh + 110.0) + 4.0
	var has: bool = not m.title_sv.is_empty() or m.ura
	m.skin.plank(p.h, p.R(18, y0, p.W - 40.0, rh - 10.0), Color(0.36, 0.24, 0.09), Color(1.0, 0.8, 0.42), false)
	p.T("いま遊んでいる：%s Lv%d　第%d層" % [m.Heroes.CLASSES[m.cls]["name"], m.plvl, m.floor_no] + ("（裏の冒険）" if m.ura else "") if has else "いま遊んでいるキャラクターはいません", 44, y0 + 41.0, p.W - 420.0, 25, p.GOLD)
	p.B("新しく作る", p.W - 330.0, y0 + 11.0, 292, 60, func(): close(); m.pause_open = false; m.title_open = true; m.title_pick = true; m.ura_new = false, Color(0.16, 0.32, 0.12), 24)
	for i in ro.size():
		var y := y0 + float(i + 1) * rh
		if not p.vis(y, rh, p.TOP, p.H):
			continue
		var e: Dictionary = ro[i]
		var sv: Dictionary = e["sv"]
		m.skin.plank(p.h, p.R(18, y, p.W - 40.0, rh - 10.0), Color(0.10, 0.09, 0.13) if e["src"] == "w" else Color(0.10, 0.075, 0.06), p.EDGE, false)
		p.T("%s Lv%d　%s 第%d層" % [m.Heroes.CLASSES.get(sv.get("cls", ""), {"name": "？"})["name"], int(sv.get("lvl", 1)), m.Areas.DIFF_N[int(sv.get("diff", 0))], int(sv.get("floor", 1))], 44, y + 28.0, p.W - 560.0, 25)
		var dt := Time.get_datetime_dict_from_unix_time(int(e["t"]) + int(Time.get_time_zone_from_system()["bias"]) * 60)
		p.T("%d/%d/%d %d:%02d　%sG%s" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"], comma(sv.get("gold", 0)), {"w": "　ブラウザ版から引きつぐ（コピー）", "c": "　クラウド"}.get(e["src"], "")], 44, y + 58.0, p.W - 560.0, 19, p.DIM)
		p.B("引きつぐ" if e["src"] == "w" else "このキャラで遊ぶ", p.W - 480.0, y + 11.0, 270, 60, ro_go.bind(e), Color(0.14, 0.24, 0.42), 23)
		if e["src"] != "w":
			p.B("本当に削除" if ask == "d" + e["id"] else "削除", p.W - 200.0, y + 11.0, 162, 60, sure("d" + e["id"], ro_del.bind(e)), Color(0.34, 0.1, 0.07), 21)
	p.T("切りかえても、今のキャラクターはここに残ります", 24, y0 + float(ro.size() + 1) * rh + 30.0, p.W - 48.0, 21, p.DIM, 1)
	p.head("キャラクター")

# ================================================= 紹介コード
var my_code := ""
const URL := "https://efcivic89-dev.github.io/hex86h/"
func code_load() -> void:
	if ok():
		var r: Array = await rq(GET, "members/" + uid())
		my_code = String(r[1]) if r[1] is String else ""

func code_text() -> String:
	return "「墜ちた聖域」に招待します。\n登録の時に、次の紹介コードを入力してください。\n\n紹介コード： " + my_code + "\n\n" + URL

func code_use() -> void:
	var c := txt("code")
	if c == "":
		note("コードを入力してください", false)
	elif c in ["裏技", "最強", "最強モード", "無敵"]:
		close()
		m.pause_open = false
		m.ura_enter()
	elif not ok():
		note("ログインしてから入力してください", false)
	else:
		busy = true
		var r: Array = await rq(PUT, "members/" + uid(), c)
		busy = false
		note("参加しました" if int(r[0]) == 200 else ("登録は済んでいます（紹介コードは、最初の1回だけ登録できます）" if my_code != "" else "紹介コードが違います"), int(r[0]) == 200)
		code_load()

func _s_code() -> void:
	var y: float = p.TOP + 60.0
	bar_note(p.TOP + 34.0)
	if my_code != "" and my_code != "free":
		p.T("友だちが新しく登録するときに、このコードを入力すると一緒に遊べます", 40, y + 20.0, p.W - 80.0, 24, p.TXT, 1)
		m.skin.plank(p.h, p.R(p.W * 0.5 - 300.0, y + 52.0, 600, 90), Color(0.10, 0.075, 0.06), p.GOLD, false)
		p.T(my_code, p.W * 0.5 - 280.0, y + 98.0, 560, 38, Color(1.0, 0.9, 0.45), 1)
		p.B("コピーする", p.W * 0.5 - 300.0, y + 160.0, 292, 70, func(): DisplayServer.clipboard_set(code_text()); note("コピーしました。メールやチャットに貼り付けて送れます"), Color(0.36, 0.23, 0.08), 26)
		p.B("メールで送る", p.W * 0.5 + 8.0, y + 160.0, 292, 70, func(): OS.shell_open("mailto:?subject=" + "「墜ちた聖域」への招待".uri_encode() + "&body=" + code_text().uri_encode()), Color(0.14, 0.24, 0.42), 26)
	else:
		p.ML("ログインすると、あなたの紹介コードがここに出ます。" if not ok() else "紹介コードなしで参加しています。", 40, y, p.W - 80.0, 25)
	p.T("コードを入力する", p.W * 0.5 - 300.0, y + 290.0, 600, 24, p.GOLD)
	edit("code", p.W * 0.5 - 300.0, y + 312.0, 430, 62, "紹介コード")
	p.B("決定", p.W * 0.5 + 140.0, y + 312.0, 160, 62, code_use, Color(0.16, 0.32, 0.12), 25)
	p.head("紹介コード")

# ================================================= 仲間とのトレード（同じ部屋の人と。ブラウザ版と同じ手順）
var tr_open := false
var tr_pick := false
var tr_with := ""
var tr_joined := false
var tr_it: Array = []         # こちらが出す品（持ち物の中の物そのもの）
var tr_g := 0
var tr_v := 0
var tr_ack := 0
var tr_res := 0
var tr_why := ""
var tr_inv := ""
var tr_said := ""
var tr_sig := ""
var tr_close := -99.0

func tr_all() -> Dictionary:
	return m.net.tree["tr"] if m.net != null and m.net.tree.get("tr") is Dictionary else {}

func tr_path() -> String:
	return "rooms/%s/tr/%s" % [m.net.rid, uid()]

func tr_name(u: String) -> String:
	var mb: Dictionary = m.net.members() if m.net != null else {}
	return String(mb[u].get("name", "仲間")) if mb.get(u) is Dictionary else "仲間"

func tr_push() -> void:
	if tr_with == "" or m.net.rid == "":
		return
	var o := {"w": tr_with, "g": tr_g, "v": tr_v, "ack": tr_ack, "res": tr_res}
	if not tr_it.is_empty():
		var a: Array = []
		for it in tr_it:
			a.append(out(it))
		o["it"] = a
	if tr_why != "":
		o["y"] = tr_why
	rq(PUT, tr_path(), o)

func tr_toggle() -> void:
	if m.net == null or not m.net.live_on or m.ura:
		note("トレードは「みんなで遊ぶ」の冒険中に使えます" if not m.ura else "裏の冒険ではトレードできません", false)
		m.say("トレードは「みんなで遊ぶ」の冒険中に使えます")
		return
	open("trade")
	if tr_inv == "" and not tr_open:
		tr_pick = true

func tr_start(u: String) -> void:
	tr_pick = false
	tr_open = true
	tr_with = u
	tr_joined = false
	tr_it = []
	tr_g = 0
	tr_v = 1
	tr_ack = 0
	tr_res = 0
	tr_why = ""
	tr_inv = ""
	set_txt("trg", "")
	tr_push()

func tr_cancel(t: String) -> void:
	if tr_open and m.net != null and m.net.rid != "":
		rq(DEL, tr_path())
	tr_open = false
	tr_pick = false
	tr_with = ""
	tr_it = []
	tr_close = clk
	if t != "":
		m.say(t)
	if m.page == "trade":
		m.page = ""

func tr_decline() -> void:
	var u := tr_inv
	tr_inv = ""
	tr_close = clk
	if m.page == "trade":
		m.page = ""
	if u != "":
		await rq(PUT, tr_path(), {"w": u, "v": 0, "ack": 0, "res": 0, "dec": 1})
		await get_tree().create_timer(2.5).timeout
		if not tr_open:
			rq(DEL, tr_path())

func tr_changed() -> void:
	tr_v += 1
	tr_ack = 0
	tr_res = 0
	tr_why = ""
	tr_push()

func tr_tick(_dt: float) -> void:
	if m.net == null or not m.net.live_on:
		if tr_open or tr_pick:
			tr_cancel("トレードを中止した")
		tr_inv = ""
		return
	var all := tr_all()
	if not tr_open:
		tr_inv = ""
		if clk - tr_close > 4.0 and not all.has(uid()) and not m.ura:
			for u in all:
				var n = all[u]
				if u != uid() and n is Dictionary and String(n.get("w", "")) == uid() and not n.has("dec") and int(_n(n.get("v", 0))) == 1 and int(_n(n.get("res", 0))) == 0:
					tr_inv = u
		if tr_inv != "" and tr_inv != tr_said:
			m.talk.sys("%s からトレードの申し込み！ （[K]かメニューの「取引所・記録など」→「仲間とトレード」）" % tr_name(tr_inv), "ally")
			m.sfx("equip")
		tr_said = tr_inv
		return
	var th = all.get(tr_with)
	if not (th is Dictionary):
		if tr_joined:
			tr_cancel("相手がトレードをやめた")
		return
	if th.has("dec"):
		tr_cancel("トレードを断られた")
		return
	if String(th.get("w", "")) != uid():
		return
	tr_joined = true
	var tv := int(_n(th.get("v", 0)))
	var locked := tr_v > 0 and tv > 0 and tr_ack == tv and int(_n(th.get("ack", 0))) == tr_v
	if locked and tr_res == 0:
		tr_res = 1 if _tr_can(th) else 2
		tr_push()
	if locked and tr_res != 0 and int(_n(th.get("res", 0))) != 0:
		if tr_res == 1 and int(_n(th["res"])) == 1:
			_tr_apply(th)
		else:
			tr_cancel("トレードは成立しなかった（%s）" % (tr_why if tr_res == 2 else "相手：" + String(th.get("y", "条件を満たせない"))))

func _tr_items(th: Dictionary) -> Array:
	var a = th.get("it")
	var l: Array = a if a is Array else (a.values() if a is Dictionary else [])
	return l.slice(0, 8).map(func(x): return norm(x))

func _tr_can(th: Dictionary) -> bool:
	if m.gold < tr_g:
		tr_why = "金貨が足りない"
		return false
	for it in tr_it:
		if m.bag.find(it) < 0:
			tr_why = "出した品が持ち物にない"
			return false
	var off := _tr_items(th)
	if off.has(null):
		tr_why = "受け取れない品がある"
		return false
	if m.bag.count(null) + tr_it.size() < off.size():
		tr_why = "持ち物の空きが足りない"
		return false
	return true

func _tr_apply(th: Dictionary) -> void:
	for it in tr_it:
		for i in m.bag.size():
			if m.bag[i] != null and is_same(m.bag[i], it):
				m.bag[i] = null
				break
	var gin := clampi(int(_n(th.get("g", 0))), 0, 1000000000)
	m.gold = maxi(0, m.gold - tr_g) + gin
	var n := 0
	for it in _tr_items(th):
		var k: int = m.bag.find(null)
		if k >= 0:
			m.bag[k] = it
			n += 1
	m.sfx("equip")
	m.save_game(true)
	tr_cancel("")
	m.talk.sys("トレード成立！ 受け取り：品物%d個%s" % [n, " ＋ %sG" % comma(gin) if gin > 0 else ""], "good")

func _tr_ready() -> bool:
	return tr_joined and tr_res == 0

func _s_trade() -> void:
	if not tr_open:
		var y: float = p.TOP + 40.0
		if tr_inv != "":
			p.T("%s からトレードの申し込み" % tr_name(tr_inv), 40, y + 30.0, p.W - 80.0, 28, p.GOLD)
			var u0 := tr_inv
			p.B("受ける", 40, y + 64.0, 300, 72, func(): tr_start(u0), Color(0.16, 0.32, 0.12), 27)
			p.B("断る", 356, y + 64.0, 300, 72, tr_decline, Color(0.34, 0.1, 0.07), 27)
			y += 180.0
		p.T("申し込む相手を選ぶ", 40, y + 20.0, p.W - 80.0, 25, p.GOLD)
		y += 50.0
		var n := 0
		for u in m.net.members():
			if u != uid():
				p.B("%s に申し込む" % tr_name(u), 40, y + float(n) * 84.0, 620, 72, func(): tr_start(u), p.DARK, 26)
				n += 1
		if n == 0:
			p.T("同じ部屋に仲間がいません", 40, y + 30.0, p.W - 80.0, 24, p.DIM)
		p.head("仲間とトレード")
		return
	var th = tr_all().get(tr_with)
	if not (th is Dictionary) or String(th.get("w", "")) != uid():
		th = {}
	var tv := int(_n(th.get("v", 0)))
	var my_ack := tr_joined and tr_ack > 0 and tr_ack == tv
	var th_ack := tr_joined and int(_n(th.get("ack", 0))) == tr_v
	var lw := 470.0
	for q in 2:
		var y: float = p.TOP + 16.0 + float(q) * 206.0
		p.box(14, y, lw, 196)
		p.T(("あなたが出す物" if q == 0 else "%s が出す物" % tr_name(tr_with)) + ("　✔承諾" if (my_ack if q == 0 else th_ack) else ""), 34, y + 26.0, lw - 40.0, 22, Color(0.6, 1.0, 0.65) if (my_ack if q == 0 else th_ack) else p.GOLD)
		var l: Array = tr_it if q == 0 else _tr_items(th)
		for i in 8:
			var cx := 34.0 + float(i) * 53.0
			var it = l[i] if i < l.size() else null
			p.mcell(it, cx, y + 48.0, 48, "", p.pick.get("k") == ("trm" if q == 0 else "trt") and int(p.pick.get("i", -1)) == i)
			if it != null:
				p.hit(cx, y + 48.0, 48, 48, p._pick.bind("trm" if q == 0 else "trt", i))
		if q == 0:
			p.T("金貨", 34, y + 142.0, 60, 21)
			edit("trg", 96, y + 116.0, 170, 50, "0", true, 9)
			p.B("決める", 276, y + 116.0, 120, 50, func():
				unfocus()
				if _tr_ready():
					tr_g = clampi(int(txt("trg")) if txt("trg").is_valid_int() else 0, 0, m.gold)
					tr_changed(), p.DARK, 21)
			p.T("いま %sG ／ 所持 %sG" % [comma(tr_g), comma(m.gold)], 34, y + 180.0, lw - 40.0, 17, p.DIM)
		else:
			p.T("金貨 %sG" % comma(_n(th.get("g", 0))), 34, y + 142.0, lw - 40.0, 24, Color(1.0, 0.88, 0.45))
	var y2: float = p.TOP + 436.0
	p.T("相手の返事を待っています…" if not tr_joined else ("確定しています…" if tr_res > 0 else ("相手の承諾を待っています" if my_ack else ("相手が承諾しました。内容を確かめてください" if th_ack else "出す物を決めて「承諾」を押してください"))), 18, y2 + 14.0, lw, 21, Color(0.8, 0.9, 1.0))
	p.B("承諾を取り消す" if my_ack else "承諾", 14, y2 + 36.0, 300, 66, func():
		if _tr_ready():
			tr_ack = 0 if my_ack else tv
			tr_push(), Color(0.16, 0.32, 0.12), 26, _tr_ready())
	p.B("やめる", 322, y2 + 36.0, 162, 66, func(): tr_cancel(""), Color(0.34, 0.1, 0.07), 25)
	# 右：持ち物
	var x0 := lw + 30.0
	var gw: float = p.W - x0 - p.DW - 28.0
	var n2 := maxi(2, int(gw / 70.0))
	var s := gw / float(n2) - 6.0
	var ix: Array = []
	for i in m.bag.size():
		if tradable(m.bag[i]):
			ix.append(i)
	var yb: float = p.region("trb", x0, p.TOP + 14.0, gw, p.H - p.TOP - 20.0, ceilf(float(ix.size()) / float(n2)) * (s + 6.0) + 10.0) + 4.0
	for q in ix.size():
		var bx := x0 + float(q % n2) * (s + 6.0)
		var by := yb + float(q / n2) * (s + 6.0)
		if p.vis(by, s, p.TOP, p.H):
			var it = m.bag[ix[q]]
			p.mcell(it, bx, by, s, "", p.pick.get("k") == "trb" and int(p.pick.get("i", -1)) == ix[q])
			if tr_it.any(func(z): return is_same(z, it)):
				p.h.draw_rect(p.R(bx, by, s, s), Color(0.2, 0.8, 0.3, 0.35))
			p.hit(bx, by, s, s, p._pick.bind("trb", ix[q]))
	var sel_it = null
	var ac: Array = []
	match p.pick.get("k", ""):
		"trb":
			sel_it = m.bag[int(p.pick["i"])]
			if sel_it != null and _tr_ready():
				if tr_it.any(func(z): return is_same(z, sel_it)):
					ac = [["出すのをやめる", func(): tr_it = tr_it.filter(func(z): return not is_same(z, sel_it)); tr_changed(), Color(0.34, 0.12, 0.07)]]
				elif tr_it.size() < 8:
					ac = [["これを出す", func(): tr_it.append(sel_it); tr_changed(), Color(0.16, 0.32, 0.12)]]
		"trm":
			if int(p.pick["i"]) < tr_it.size():
				sel_it = tr_it[int(p.pick["i"])]
		"trt":
			var l2 := _tr_items(th)
			if int(p.pick["i"]) < l2.size():
				sel_it = l2[int(p.pick["i"])]
	p.detail(sel_it, ac, "持ち物の品を押して「これを出す」。\n相手の品も、押すと説明が出ます。\n\n2人とも承諾すると、同時に交換されます。\n持ち物の空きや金貨が足りないときは、全体が取りやめになります。")
	p.head("トレード：%s" % tr_name(tr_with), [], "", "やめる")

# ================================================= まとめて整理
var sel := {}
func _s_bagm() -> void:
	var top: float = p.TOP + 82.0
	var gw: float = p.W - 28.0
	var ix: Array = []
	for i in m.bag.size():
		if m.bag[i] != null and not m.bag[i].get("tp", false):
			ix.append(i)
	for k in sel.keys():
		if m.bag[k] == null:
			sel.erase(k)
	var n := int(gw / 88.0)
	var s := gw / float(n) - 8.0
	var bot := 90.0
	var y0: float = p.region("bm", 14, top, gw, p.H - top - bot, ceilf(float(ix.size()) / float(n)) * (s + 8.0) + 10.0) + 4.0
	for q in ix.size():
		var x := 14.0 + float(q % n) * (s + 8.0)
		var y := y0 + float(q / n) * (s + 8.0)
		if not p.vis(y, s, top, p.H - bot):
			continue
		var i: int = ix[q]
		p.cell(m.bag[i], x, y, s, "", false)
		if sel.has(i):
			p.h.draw_rect(p.R(x, y, s, s), Color(1.0, 0.8, 0.3, 0.25))
			p.h.draw_rect(p.R(x, y, s, s).grow(2.0), Color(1.0, 0.85, 0.35), false, 4.0)
			p.T("✔", x + s - 32.0, y + 18.0, 30, 24, Color(1.0, 0.92, 0.5), 1)
		p.hit(x, y, s, s, func(): (sel.erase(i) if sel.has(i) else sel.set(i, true)))
	m.skin.wall(p.h, p.R(-p.inl / p.S, p.TOP, p.W + 200.0, top - p.TOP), 0.6)
	m.skin.wall(p.h, p.R(-p.inl / p.S, p.H - bot, p.W + 200.0, bot), 0.6)
	var hs: Array = []
	for q in p.hits:            # 上下の帯に隠れた品は押せなくする
		var r: Rect2 = (q[0] as Rect2).intersection(p.R(-200, top, p.W + 400.0, p.H - top - bot))
		if r.size.y > 4.0:
			hs.append([r, q[1]])
	p.hits = hs
	var qs := [["全部", func(_it): return true], ["白", func(it): return it["rar"] == "normal"], ["青", func(it): return it["rar"] == "magic"], ["黄", func(it): return it["rar"] == "rare"],
		["セット以上", func(it): return it["rar"] in ["set", "unique", "elite", "class"]], ["弱い装備", func(it): return m.tidy_weak(it)]]
	var bw := gw / 7.0
	for i in 6:
		p.B(qs[i][0], 14.0 + float(i) * bw, p.TOP + 12.0, bw - 8.0, 60, func():
			for k in ix:
				if qs[i][1].call(m.bag[k]):
					sel[k] = true, p.DARK, 22)
	p.B("解除", 14.0 + 6.0 * bw, p.TOP + 12.0, bw - 8.0, 60, func(): sel = {}, Color(0.3, 0.14, 0.08), 22)
	var g := 0
	for k in sel:
		g += m.sell_price(m.bag[k])
	var c := sel.size()
	var w3 := gw / 3.0
	p.B("売る　%d個 +%sG" % [c, comma(g)], 14, p.H - 80.0, w3 - 8.0, 68, func():
		var t := 0
		for k in sel.keys():
			t += m.sell_price(m.bag[k])
			m.sell_bag(k)
		m.msg_text = "%d個を売却 +%sG" % [c, comma(t)]
		m.msg_t = 2.5
		sel = {}
		m.save_game(), Color(0.36, 0.23, 0.08), 24, c > 0)
	p.B("倉庫へ　%d個" % c, 14.0 + w3, p.H - 80.0, w3 - 8.0, 68, func():
		var t := 0
		for k in sel.keys():
			var f: int = m.stash.find(null)
			if f >= 0:
				m.stash[f] = m.bag[k]
				m.bag[k] = null
				t += 1
		m.msg_text = "%d個を倉庫へ入れた" % t
		m.msg_t = 2.5
		sel = {}
		m.sfx("equip")
		m.save_game(), Color(0.14, 0.24, 0.42), 24, c > 0)
	p.B("もう一度押すと捨てる" if ask == "drop" else "捨てる　%d個" % c, 14.0 + w3 * 2.0, p.H - 80.0, w3 - 8.0, 68, sure("drop", func():
		for k in sel.keys():
			m.drop_bag(k)
		m.msg_text = "%d個を捨てた" % c
		m.msg_t = 2.5
		sel = {}
		m.save_game()), Color(0.34, 0.1, 0.07), 24, c > 0)
	p.head("まとめて整理　%d個を選択中" % c)

# ================================================= 村の人との話
var who := ""
func talk_to(k: String) -> void:
	if k == "trader":
		open("mk")
		return
	who = k
	open("npc")

func map_key() -> String:
	return "%d:%d" % [m.diff, m.floor_no]

func map_cost() -> int:
	return 100 + int(m.area_lvl) * 30

func dir_text(d: Vector2) -> String:
	# 画面の向きで答える（上＝北）
	var s := Vector2(d.x - d.y, (d.x + d.y) * 0.5)
	return ["東", "南東", "南", "南西", "西", "北西", "北", "北東"][int(round(fposmod(s.angle(), TAU) / (TAU / 8.0))) % 8]

func buy_map() -> void:
	if m.maps.has(map_key()):
		return
	if m.gold < map_cost():
		note("金貨が足りません（%sG 必要）" % comma(map_cost()), false)
		m.sfx("err")
		return
	m.gold -= map_cost()
	m.maps[map_key()] = true
	m.mm_dirty = true
	m.sfx("equip")
	note("地図を受け取った。右上の地図に、この地のすべてが描きこまれた")
	m.talk.sys("見張り ガイルから、この地の地図を買った（-%sG）" % comma(map_cost()), "good")
	m.save_game()

func _s_npc() -> void:
	var nm := "旅の商人 トーマ"
	var t := ""
	var bs: Array = []
	if who == "coach":
		nm = "悪魔の馬車"
		if m.is_guest():
			t = "「お前だけでは、乗せられぬ……。主（あるじ）となる者を、連れてこい」\n\n馬車は、ホスト（世界の持ち主）が乗ると出発します。"
		else:
			t = "御者が、骨の手をゆっくりと差し出した。二頭の馬が、火の息を吐いてこちらを見ている。\n\n「乗れ……。%sまで、連れて行ってやる」" % m.coach_to()
			bs.append(["馬車に乗る", func(): close(); m._coach_go(), Color(0.45, 0.13, 0.05), true])
	elif who == "guard":
		nm = "見張り ガイル"
		var bn: String = m.boss.get("name", "") if not m.boss.is_empty() else ""
		t = "「この地の主、%s は、村から%sの最奥に陣取っている。奴を倒せば、次の地へ進める。」" % [bn, dir_text(m.boss_c - m.village_c)] if m.boss.get("alive", false) else "「この地の主は倒れた。階段が開いている。先へ進め。」"
		if m.maps.has(map_key()):
			t += "\n\n「地図は渡したとおりだ。道に迷うなよ。」"
		else:
			t += "\n\n「この辺りは、隅から隅まで歩いて描きとめてある。金さえ払えば、地図を写させてやろう。道も、宝箱も、祠も、すべて載っている。」"
			bs.append(["この地の地図を買う（%sG）" % comma(map_cost()), buy_map, Color(0.36, 0.23, 0.08), m.gold >= map_cost()])
	else:
		t = "「この辺りに洞窟があるそうだが、道に迷って辿り着けなかった。」"
		for o in m.wobjs:
			if o["kind"] == "cave":
				var d: Vector2 = o["p"] - m.village_c
				t = "「洞窟なら、村から%sへ、およそ%d歩ほど進んだ岩場にあるよ。奥には主が棲んでいて、宝を抱えているらしい。」" % [dir_text(d), int(d.length())]
				if m.maps.has("c" + map_key()):
					t += "\n\n「地図に印を付けておいたよ。」"
				else:
					bs.append(["地図に印を付けてもらう", func(): m.maps["c" + map_key()] = true; m.save_game(); m.sfx("equip"), Color(0.14, 0.32, 0.18), true])
	var bw := minf(980.0, p.W - 60.0)
	var x: float = (p.W - bw) * 0.5
	p.box(x, p.TOP + 40.0, bw, p.H - p.TOP - 80.0)
	var hh: float = p.ML(t, x + 60.0, p.TOP + 84.0, bw - 120.0, 28)
	bar_note(p.TOP + 118.0 + hh)
	var y: float = p.H - 60.0 - float(bs.size() + 1) * 86.0
	for b in bs:
		p.B(b[0], x + 60.0, y, bw - 120.0, 76, b[1], b[2], 27, b[3])
		y += 86.0
	p.B("閉じる" if who != "coach" or m.is_guest() else "やめておく", x + 60.0, y, bw - 120.0, 76, close, Color(0.42, 0.1, 0.07), 27)
	p.head(nm + "　　所持金 %sG" % comma(m.gold))

# ================================================= 突撃（やり込み）の入り口。中身は rush.gd
func _s_rushm() -> void:
	m.rush.menu(p)

func _s_rushres() -> void:
	m.rush.result(p)
