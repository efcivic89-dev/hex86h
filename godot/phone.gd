extends RefCounted
## スマホ・タブレット専用の画面。PC用の画面は使わず、大きな文字と大きなボタンで全画面に描く。
## 描くたびに「押せる場所」を登録し、指を離した位置にある物を実行する。

const GOLD := Color(0.95, 0.8, 0.5)
const TXT := Color(0.94, 0.89, 0.78)
const DIM := Color(0.72, 0.66, 0.55)
const EDGE := Color(0.52, 0.4, 0.22)
const DARK := Color(0.12, 0.09, 0.07, 0.98)

var main
var h: Control
var font: Font
var S := 1.0          # 文字とボタンの倍率（画面の実際の大きさから決める）
var W := 1280.0       # 倍率で割った画面の広さ
var H := 720.0
var inl := 0.0        # 切り欠き（カメラ穴）をよける幅：左・右（画面座標）
var inr := 0.0
var hits: Array = []  # [四角(画面座標), 実行する関数]
var scr := {}         # 縦に送った量：名前 → 値
var regs := {}        # 送れる範囲：名前 → [四角, 中身の高さ, 見える高さ]
var fid := -1
var f0 := Vector2.ZERO
var fp := Vector2.ZERO
var drag := ""
var vel := 0.0
var pick := {}        # 選んでいる品物 {"k": 種類, "i": 番号}
var tab := {}         # 画面ごとのタブ
var skid := ""
var cls_i := 0
var last_key := ""

func _init(m) -> void:
	main = m

## 画面の実際の大きさ(mm)から、文字が読める倍率を決める
func measure(vs: Vector2) -> void:
	var win := Vector2(DisplayServer.window_get_size())
	var dpi := float(DisplayServer.screen_get_dpi())
	var k := 1.0
	inl = 0.0
	inr = 0.0
	if OS.has_feature("mobile") and dpi > 60.0 and win.x > 0.0:
		var mm := win.x / vs.x / dpi * 25.4       # 画面座標の1が何mmか
		k = clampf(2.8 / (24.0 * mm), 0.85, 1.3)
		var sa := DisplayServer.get_display_safe_area()
		if sa.size.x > 0:
			inl = clampf(float(sa.position.x) * vs.x / win.x, 0.0, 120.0)
			inr = clampf(float(win.x - float(sa.end.x)) * vs.x / win.x, 0.0, 120.0)
	elif OS.get_environment("UIS") != "":
		k = float(OS.get_environment("UIS"))
	S = clampf(k * float(main.gs.get("uis", 1.0)), 0.8, 1.5)
	W = (vs.x - inl - inr) / S
	H = vs.y / S

func wheel(at: Vector2, d: float) -> void:
	for k in regs:
		if Rect2(regs[k][0]).has_point(at):
			_scroll(k, d)

func key() -> String:
	if main.smith_open:
		return "smith"
	if main.ura_open:
		return "ura"
	if main.page != "":
		return "w_" + main.page
	if main.help_open:
		return "help"
	if main.title_open:
		return "set" if main.set_open else ("pick" if main.title_pick else "title")
	if main.pause_open:
		return "set" if main.set_open else "pause"
	if main.wp_open:
		return "wp"
	if main.merc_open:
		return "merc"
	if main.acfg_open:
		return "acfg"
	if main.char_open:
		return "char"
	if main.quest_open:
		return "quest"
	if main.inv_open or main.shop_open or main.stash_open:
		return "shop" if main.shop_open else ("stash" if main.stash_open else "inv")
	return ""

func active() -> bool:
	return key() != ""

func close() -> void:
	if main.page != "" and not main.smith_open and not main.ura_open:
		main.wu.close()
		return
	match key():
		"smith":
			main.smith_open = false
			main.rf_new = {}
			main.save_game()
		"ura":
			main.ura_open = false
			main.save_game()
		"help":
			main.help_open = false
		"set":
			main.set_open = false
		"pick":
			main.title_pick = false
			main.ura_new = false
			if main.doll != null:
				main.doll.pv = {}
		"title":
			pass
		"pause":
			main.pause_open = false
		_:
			main.tch.close_all()
	pick = {}

# ---------- 指 ----------
func input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed and main.wu != null and main.wu.editing():
			main.wu.unfocus()          # 文字の欄の外を押したら、キーボードをしまう（欄の上なら、離したときにまた出る）
		if ev.pressed and fid == -1:
			fid = ev.index
			f0 = ev.position
			fp = f0
			vel = 0.0
			drag = ""
		elif not ev.pressed and ev.index == fid:
			fid = -1
			if drag == "" and not ev.canceled:
				for i in range(hits.size() - 1, -1, -1):
					if Rect2(hits[i][0]).has_point(ev.position):
						(hits[i][1] as Callable).call()
						if main.snd != null:
							main.sfx("equip")
						break
			drag = ""
	elif ev is InputEventScreenDrag and ev.index == fid:
		if drag == "" and absf(ev.position.y - f0.y) > 14.0:
			drag = "-"
			for k in regs:
				if Rect2(regs[k][0]).has_point(f0):
					drag = k
		if drag != "" and drag != "-":
			var d: float = (fp.y - ev.position.y) / S
			_scroll(drag, d)
			vel = lerpf(vel, d * 60.0, 0.4)
		fp = ev.position

func _scroll(k: String, d: float) -> void:
	if regs.has(k):
		scr[k] = clampf(float(scr.get(k, 0.0)) + d, 0.0, maxf(0.0, float(regs[k][1]) - float(regs[k][2])))

# ---------- 描く部品（座標は倍率で割った値） ----------
func R(x: float, y: float, w: float, hh: float) -> Rect2:
	return Rect2(inl + x * S, y * S, w * S, hh * S)

func T(t: String, x: float, y: float, w: float, fs: float, col: Color = TXT, al: int = 0) -> void:
	# yは文字の真ん中。はみ出すときは、入る大きさまで少しだけ縮める
	var sz := int(fs * S)
	var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	if w > 0.0 and tw > w * S:
		sz = maxi(int(float(sz) * 0.8), int(float(sz) * w * S / tw))
	h.draw_string(font, Vector2(inl + x * S, y * S + float(sz) * 0.36), t, al as HorizontalAlignment, w * S if w > 0.0 else -1.0, sz, col)

## 折り返して書き、使った高さを返す
func ML(t: String, x: float, y: float, w: float, fs: float, col: Color = TXT) -> float:
	var sz := int(fs * S)
	h.draw_multiline_string(font, Vector2(inl + x * S, y * S + float(sz)), t, HORIZONTAL_ALIGNMENT_LEFT, w * S, sz, -1, col)
	return font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, w * S, sz).y / S

func box(x: float, y: float, w: float, hh: float, c: Color = DARK, e: Color = EDGE) -> void:
	if hh >= 150.0 and w >= 150.0:
		main.skin.panel(h, R(x, y, w, hh), c, e, true)
		return
	h._stone(R(x, y, w, hh), c, e, 2.0)

func hit(x: float, y: float, w: float, hh: float, fn: Callable) -> void:
	hits.append([R(x, y, w, hh), fn])

func B(t: String, x: float, y: float, w: float, hh: float, fn: Callable, c: Color = Color(0.2, 0.14, 0.08), fs: float = 25.0, on: bool = true) -> void:
	var dn: bool = fid != -1 and drag == "" and R(x, y, w, hh).has_point(fp)
	var r := R(x, y, w, hh)
	dn = (dn or (fid == -1 and r.has_point(main.hover_pos))) and on
	var sk: bool = w >= 220.0 and hh >= 44.0
	if hh > 130.0:
		box(x, y, w, hh, c, EDGE)
	else:
		main.skin.plank(h, r, (c.lightened(0.12) if dn else c) if on else Color(0.09, 0.075, 0.065), Color(0.95, 0.74, 0.38) if on else Color(0.28, 0.24, 0.18), dn)
	var pd := 10.0
	if sk:
		main.skin.skull_btn(h, r, dn, on, w >= 420.0)
		pd = minf(hh * 1.02, 76.0)
	var pr := pd if (not sk or w >= 420.0) else 12.0
	T(t, x + pd, y + hh * 0.5, w - pd - pr, fs, Color(1.0, 0.94, 0.8) if on else Color(0.5, 0.46, 0.4), 1)
	if on:
		hit(x, y, w, hh, fn)

## 送れる範囲を始める。中身を描く y のずれを返す
func region(k: String, x: float, y: float, w: float, hh: float, content: float) -> float:
	regs[k] = [R(x, y, w, hh), content, hh]
	_scroll(k, 0.0)
	return y - float(scr.get(k, 0.0))

## 見えている分だけ描けばよいか
func vis(y: float, hh: float, top: float, bot: float) -> bool:
	return y + hh > top and y < bot

func bar(k: String) -> void:
	if not regs.has(k) or float(regs[k][1]) <= float(regs[k][2]) + 1.0:
		return
	var r: Rect2 = regs[k][0]
	var f: float = float(regs[k][2]) / float(regs[k][1])
	var p: float = float(scr.get(k, 0.0)) / float(regs[k][1])
	h.draw_rect(Rect2(r.end.x - 5.0, r.position.y + r.size.y * p, 5.0, r.size.y * f), Color(0.95, 0.8, 0.5, 0.65))

const TOP := 78.0
func bg() -> void:
	var vr := Rect2(Vector2.ZERO, h.get_viewport_rect().size)
	main.skin.wall(h, vr, 0.5, 1.0)
	main.skin.eyes(h, Rect2(0, TOP * S, vr.size.x, vr.size.y - TOP * S), 8, 1.4)

## 上の帯：題名・タブ・閉じる。中身のあとに描いて、はみ出した分を隠す
func head(t: String, tabs: Array = [], k: String = "", close_t: String = "閉じる") -> void:
	var hs: Array = []
	for q in hits:                       # 帯の下に隠れた物は押せなくする
		var r: Rect2 = q[0]
		if r.position.y < TOP * S:
			r = Rect2(r.position.x, TOP * S, r.size.x, r.end.y - TOP * S)
		if r.size.y > 4.0:
			hs.append([r, q[1]])
	hits = hs
	var vw: float = h.get_viewport_rect().size.x
	main.skin.wall(h, Rect2(0, 0, vw, TOP * S), 0.72)
	main.skin.drips(h, 0.0, vw, TOP * S, 30.0 * S)
	main.skin.strip(h, Vector2(0, TOP * S), Vector2(vw, TOP * S), 32.0 * S, 1.0, Color(1.25, 1.12, 1.0))
	T(t, 20, TOP * 0.5, 300 if tabs.size() > 0 else W - 200.0, 31, GOLD)
	if tabs.size() > 0:
		var x0 := 330.0
		var tw := minf(200.0, (W - x0 - 180.0) / float(tabs.size()))
		for i in tabs.size():
			var on: bool = int(tab.get(k, 0)) == i
			B(tabs[i], x0 + float(i) * tw, 9, tw - 8.0, 60, _set_tab.bind(k, i), Color(0.42, 0.28, 0.1) if on else Color(0.13, 0.1, 0.08), 24)
	B(close_t, W - 160.0, 9, 144, 60, close, Color(0.42, 0.1, 0.07), 25)

func _set_tab(k: String, i: int) -> void:
	tab[k] = i
	pick = {}
	scr.clear()

func toggle_row(t: String, on: bool, x: float, y: float, w: float, fn: Callable) -> void:
	box(x, y, w, 66)
	T(t, x + 18.0, y + 33.0, w - 170.0, 24)
	main.skin.candle(h, R(x + w - 118.0, y + 34.0, 1, 1).position, 46.0 * S, on)
	T("ON" if on else "OFF", x + w - 92.0, y + 33.0, 76, 25, Color(1.0, 0.86, 0.5) if on else DIM, 1)
	hit(x, y, w, 66, fn)

# ---------- 画面ごと ----------
func draw(hh: Control, vs: Vector2, f: Font, dt: float) -> void:
	h = hh
	font = f
	hits = []
	regs = {}
	measure(vs)
	if fid == -1 and absf(vel) > 20.0:
		for k in scr:
			_scroll(k, vel * dt)
		vel *= pow(0.03, dt)
	var k := key()
	if k != last_key:
		if last_key == "merc" and main.doll != null:
			main.doll.pv = {}
		last_key = k
		scr.clear()
		pick = {}
		drag = "-"          # 開いたときの指で、次の画面を押さない
	if k == "":
		return
	bg()
	if k.begins_with("w_"):
		main.wu.h = h
		main.wu.call("_s_" + k.substr(2))
	else:
		call("_s_" + k)
	for rk in regs:
		bar(rk)
	if k in ["set", "pause", "help", "pick", "ura", "smith"] or k.begins_with("w_"):
		main.msg_t = maxf(0.0, main.msg_t - dt)     # 止まっている画面でも、お知らせは消えていく
	# お知らせ（金貨が足りない、など）
	if main.msg_t > 0.0 and k != "title":
		var a := minf(1.0, main.msg_t)
		h.draw_rect(R(W * 0.5 - 330.0, TOP + 6.0, 660, 50), Color(0.02, 0.02, 0.02, 0.95 * a))
		T(main.msg_text, W * 0.5 - 320.0, TOP + 31.0, 640, 24, Color(1.0, 0.9, 0.55, a), 1)

func _s_title() -> void:
	var tw := W * 0.5
	T("墜ちた聖域", 0, H * 0.34, tw, 66, Color(0.93, 0.78, 0.45), 1)
	T("S A N C T U A R Y", 0, H * 0.34 + 58.0, tw, 24, Color(0.62, 0.5, 0.3), 1)
	T("地下墓所の底で、堕天の魔王が目を覚ました。", 24, H * 0.34 + 124.0, tw - 48.0, 24, TXT, 1)
	var sv: Dictionary = main.title_sv
	var bw := minf(540.0, W * 0.46)
	var x := W * 0.5 + (W * 0.5 - bw) * 0.5
	if Time.get_ticks_msec() - int(main.back_ms) < 3000:
		T("もう一度「戻る」で、ゲームを終わります", 0, H - 40.0, tw, 24, Color(1.0, 0.85, 0.5), 1)
	hit(0, H * 0.2, tw, H * 0.32, func(): main.ura_tap())
	if main.ura_n >= 3:
		T("あと%d回…" % (7 - main.ura_n), 0, H * 0.34 + 180.0, tw, 24, Color(0.9, 0.3, 0.25), 1)
	var ur: Dictionary = main.title_ur
	var nb := 7.0 if ur.is_empty() else 8.0
	var bh := minf(84.0, (H - 40.0) / nb - 12.0)
	var y := (H - (bh + 12.0) * nb) * 0.5
	var has: bool = not sv.is_empty()
	B("続きから　%s Lv%d・第%d層" % [String(main.Heroes.CLASSES[sv["cls"]]["name"]), int(sv["lvl"]), int(sv["floor"])] if has else "続きから（セーブなし）", x, y, bw, bh, func(): main.title_go(false), Color(0.36, 0.23, 0.08), 27, has)
	B("新しい冒険をはじめる", x, y + (bh + 12.0), bw, bh, func(): main.title_pick = true; main.ura_new = false, Color(0.2, 0.14, 0.08) if has else Color(0.36, 0.23, 0.08), 27)
	var lg: bool = main.cloud != null and main.cloud.logged_in()
	B("ログイン中（クラウド保存）" if lg else "Googleでログイン（続きを受け取る）", x, y + (bh + 12.0) * 2.0, bw, bh, open_cloud, Color(0.12, 0.26, 0.14) if lg else Color(0.14, 0.24, 0.42), 26, main.cloud != null)
	B("みんなで遊ぶ（ほかの人の世界に入る）", x, y + (bh + 12.0) * 3.0, bw, bh, open_net, Color(0.14, 0.32, 0.18), 27)
	B("設定", x, y + (bh + 12.0) * 4.0, bw, bh, func(): main.set_open = true, Color(0.16, 0.12, 0.08), 27)
	B("操作方法", x, y + (bh + 12.0) * 5.0, bw, bh, func(): main.help_open = true, Color(0.16, 0.12, 0.08), 27)
	B("キャラクター・取引所・記録", x, y + (bh + 12.0) * 6.0, bw, bh, func(): main.wu.open("hub"), Color(0.30, 0.20, 0.08), 27)
	if not ur.is_empty():
		B("裏の冒険　%s Lv%d・第%d層" % [String(main.Heroes.CLASSES[ur["cls"]]["name"]), int(ur["lvl"]), int(ur["floor"])], x, y + (bh + 12.0) * 7.0, bw, bh, func(): main.title_go(true), Color(0.34, 0.07, 0.2), 27)

func open_net() -> void:
	if main.cloud != null:
		main.cloud.open_net()

func open_cloud() -> void:
	if main.cloud != null:
		main.cloud.open_page("main" if main.cloud.gl == null else "wait")

var sex_f := {}         # 選んでいる性別 {職業: "m"/"f"}
func _s_pick() -> void:
	var od: Array = main.Heroes.ORDER
	var lw := minf(400.0, W * 0.34)
	var cw := lw * 0.5
	var rh := minf(86.0, (H - TOP - 16.0) / 6.0)
	var y0 := region("pk", 16, TOP + 8.0, lw, H - TOP - 12.0, float((od.size() + 1) / 2) * rh)
	for i in od.size():
		B(main.Heroes.CLASSES[od[i]]["name"], 16.0 + float(i % 2) * cw, y0 + float(i / 2) * rh, cw - 6.0, rh - 8.0, func(): cls_i = i, Color(0.42, 0.28, 0.1) if i == cls_i else Color(0.13, 0.1, 0.08), 27)
	var c: String = od[cls_i]
	if not sex_f.has(c):
		sex_f[c] = String(main.Heroes.SEX0.get(c, "m"))
	var x := lw + 30.0
	box(x, TOP + 8.0, W - x - 16.0, H - TOP - 16.0, Color(0.07, 0.05, 0.04))
	var ph := minf(H - TOP - 40.0, (W - x) * 0.40 * 1.5)
	if main.doll != null:
		var k: String = c + String(sex_f[c])
		if String(main.doll.pv.get("k", "")) != k:
			main.doll.pv = {"k": k, "cls": c, "sex": sex_f[c], "eq": _pv_eq(c)}
		h.draw_texture_rect(main.doll.tex(), R(x + 8.0, TOP + 16.0, ph / 1.5, ph), false)
	var x2 := x + ph / 1.5 + 18.0
	var w2 := W - x2 - 30.0
	T(main.Heroes.CLASSES[c]["name"], x2, TOP + 40.0, w2, 34, GOLD)
	for q in 2:
		var sv: String = ["m", "f"][q]
		B(["男性", "女性"][q], x2 + float(q) * (w2 * 0.5), TOP + 66.0, w2 * 0.5 - 8.0, 62, func(): sex_f[c] = sv, Color(0.42, 0.28, 0.1) if sex_f[c] == sv else Color(0.13, 0.1, 0.08), 26)
	var hh := ML(main.CLS_DESC.get(c, ""), x2, TOP + 142.0, w2, 23)
	var yy := TOP + 156.0 + hh
	var ids: Array = main.SkData.TREE[c]["ids"]
	T("技 %d種類" % ids.size(), x2, yy + 12.0, w2, 22, GOLD)
	var n := int(w2 / 48.0)
	for i in ids.size():
		var iy := yy + 28.0 + float(i / n) * 48.0
		if iy + 44.0 < H - 108.0:
			h._skico(R(x2 + float(i % n) * 48.0, iy, 44, 44), ids[i])
	B("この職業ではじめる", x2, H - 98.0, w2, 74, _start_cls.bind(c), Color(0.36, 0.23, 0.08), 28)
	head("職業を選ぶ　（あとから変えられません）", [], "", "もどる")

## 見本に着せる装備
func _pv_eq(c: String) -> Dictionary:
	var D = main.Items.D
	var bm: Dictionary = main.Items.bmap()
	var out := {}
	var pre: Dictionary = {"warrior": ["ブロードソード", "カイトシールド", "プレートメイル", ""], "samurai": ["業物の太刀", "", "鬼武者の大鎧", ""], "karate": ["鉄甲", "", "道着", "鉢巻"], "lancer": ["十文字槍", "", "蒼竜の鎧", ""], "ninja": ["打刀", "", "忍び装束", ""], "assassin": ["暗殺者の刃", "", "影縫いの外套", ""],
		"archer": ["ロングボウ", "鋭い矢筒", "狩人の革鎧", ""], "mage": ["魔導杖", "", "賢者のローブ", ""], "onmyoji": ["", "霊符の束", "狩衣", "烏帽子"], "healer": ["銀の笏", "", "聖女の法衣", ""], "necromancer": ["骨のワンド", "", "", ""], "warlock": ["星詠みの杖", "", "", ""]}
	var a: Array = pre.get(c, ["", "", "", ""])
	for i in 4:
		if a[i] != "" and bm.has(a[i]):
			out[["weapon", "shield", "armor", "helm"][i]] = {"base": a[i], "t": bm[a[i]]["t"], "rar": "normal", "mods": {}}
	for q in [["gloves", "革手袋"], ["boots", "革靴"]]:
		if bm.has(q[1]):
			out[q[0]] = {"base": q[1], "t": q[0], "rar": "normal", "mods": {}}
	return out

func _start_cls(c: String) -> void:
	main.title_open = false
	main.title_pick = false
	main.doll.pv = {}
	main.sex = String(sex_f.get(c, main.Heroes.SEX0.get(c, "m")))
	main.new_game(c)

func _s_pause() -> void:
	var it := [["ゲームに戻る", func(): main.pause_open = false, Color(0.36, 0.23, 0.08)],
		["持ち物", _go.bind("inv"), DARK], ["能力・技%s" % ("（点あり）" if main.stat_pts + main.skill_pts > 0 else ""), _go.bind("char"), DARK],
		["傭兵　%d/%d人" % [main.merc_on.size(), main.MERC_MAX], _go.bind("merc"), DARK], ["オート：%s" % main.AUTO_N[main.auto_mode], func(): main._auto_cycle(), Color(0.3, 0.16, 0.06) if main.auto_mode > 0 else DARK],
		["ペット・自動設定", _go.bind("acfg"), DARK], ["切符を使う（%d枚）" % main.tickets, func(): main.pause_open = false; main.use_ticket(), DARK],
		["ログイン・クラウド", open_cloud, Color(0.14, 0.24, 0.42)], ["設定", func(): main.set_open = true, DARK],
		["みんなで遊ぶ" + ("（%d人）" % main.net.members().size() if main.net != null and main.net.rid != "" else ""), open_net, Color(0.14, 0.32, 0.18)],
		["操作方法", func(): main.help_open = true, DARK], ["取引所・記録など", func(): main.pause_open = false; main.wu.open("hub"), Color(0.36, 0.23, 0.08)], ["物語を見返す", func(): main.pause_open = false; main.story.open_book(), Color(0.30, 0.20, 0.08)], ["セーブしてタイトルへ", _to_title, Color(0.3, 0.12, 0.08)]]
	if main.ura:
		it.append(["裏技メニュー", func(): main.pause_open = false; main.ura_open = true, Color(0.34, 0.07, 0.2)])
	var cols := 3
	var rows := int(ceil(float(it.size()) / float(cols)))
	var bw := (W - 40.0) / float(cols)
	var bh := minf(120.0, (H - TOP - 30.0) / float(rows))
	for i in it.size():
		B(it[i][0], 20.0 + float(i % cols) * bw, TOP + 16.0 + float(i / cols) * bh, bw - 12.0, bh - 12.0, it[i][1], it[i][2], 26, not (i == 7 and main.cloud == null))
	head("メニュー" + ("　（みんなで冒険中：止まりません）" if main.net != null and main.net.live_on else "　（ゲームは止まっています）"))

func _go(k: String) -> void:
	main.pause_open = false
	main.tch.close_all()
	match k:
		"inv":
			main.inv_open = true
		"char":
			main.char_open = true
		"merc":
			main.merc_open = true
		"acfg":
			main.acfg_open = true

func _to_title() -> void:
	main.save_game(true)
	main.pause_open = false
	main._title_sum()
	main.title_open = true
	main.title_pick = false
	if main.snd != null:
		main.snd.set_mood("title")

func _s_set() -> void:
	var tb: int = tab.get("set", 0)
	var rows: Array = [["uis", "文字とボタンの大きさ", "n", 0.8, 1.4, 0.1]] if tb == 0 else []
	for r in main.SET_R[tb]:
		# キーボードや窓の設定は、スマホでは出さない
		if not (r[0] in ["keymv", "full", "tab"]) or not OS.has_feature("mobile") and r[0] == "tab":
			rows.append(r)
	var y0 := region("set", 16, TOP + 6.0, W - 32.0, H - TOP - 12.0, float(rows.size()) * 76.0 + 6.0) + 6.0
	for i in rows.size():
		var r: Array = rows[i]
		var y := y0 + float(i) * 76.0
		if not vis(y, 70, TOP, H):
			continue
		if String(r[2]) == "t":
			toggle_row(r[1], main.set_val_text(r) == "ON", 16, y, W - 40.0, func(): main._set_step(r, 1))
			continue
		box(16, y, W - 40.0, 66)
		T(r[1], 34, y + 33.0, W - 540.0, 24)
		var x := W - 24.0 - 12.0 - 440.0
		B("−", x, y + 5.0, 90, 56, func(): main._set_step(r, -1), Color(0.24, 0.17, 0.09), 34)
		T(main.set_val_text(r), x + 94.0, y + 33.0, 252, 24, Color(1.0, 0.9, 0.6), 1)
		B("＋", x + 350.0, y + 5.0, 90, 56, func(): main._set_step(r, 1), Color(0.24, 0.17, 0.09), 34)
	head("設定", main.SET_TABS, "set", "もどる")

func _s_help() -> void:
	var hl: Array = main.HELP_T
	var y0 := region("help", 16, TOP + 6.0, W - 32.0, H - TOP - 12.0, float(scr.get("help_h", 900.0)))
	var y := y0 + 10.0
	for e in hl:
		T(e[0], 24, y + 18.0, 280, 25, Color(1.0, 0.85, 0.5))
		y += maxf(46.0, ML(e[1], 320, y, W - 360.0, 24)) + 14.0
		h.draw_rect(R(20, y - 8.0, W - 44.0, 1), Color(0.35, 0.28, 0.16))
	scr["help_h"] = y - y0 + 20.0
	head("操作方法", [], "", "もどる")

# --- 品物 ---
func cell(it, x: float, y: float, s: float, ph: String, sel: bool) -> void:
	var r := R(x, y, s, s)
	h.draw_rect(r, Color(0.09, 0.07, 0.055))
	if it != null:
		var ic: Color = main.Items.color_of(it)
		h.draw_rect(r.grow(-1), Color(ic.r * 0.22, ic.g * 0.22, ic.b * 0.22, 0.95))
		if not h._itico(r, it):
			T(it["base"], x + 3.0, y + s * 0.5, s - 6.0, 18, ic, 1)
		h.draw_rect(r, ic, false, 2.0)
		if main.Items.broken(it):
			h.draw_rect(r.grow(-1), Color(0.75, 0.02, 0.02, 0.5))
		if not it.get("tp", false):
			h.durbar(r, it)
		if not merc_v and not it.get("tp", false) and not main.can_equip(it):
			h.draw_rect(r.grow(-1), Color(0.7, 0.05, 0.05, 0.16))
		if main.Items.stackable(it):
			var nt := str(main.Items.cnt(it))
			var bw := 14.0 + 12.0 * float(nt.length())
			h.draw_rect(R(x + s - bw - 2.0, y + s - 28.0, bw, 26.0), Color(0, 0, 0, 0.78))
			T(nt, x + s - bw - 2.0, y + s - 15.0, bw, 21, Color(1.0, 0.95, 0.75), 1)
	else:
		h.draw_rect(r, Color(0.3, 0.24, 0.14), false, 1.0)
		if ph != "":
			T(ph, x, y + s * 0.5, s, 19, Color(0.55, 0.48, 0.38), 1)
	if sel:
		h.draw_rect(r.grow(3.0), Color(1.0, 0.88, 0.4), false, 4.0)

const DW := 430.0     # 右の説明の幅
## 右側：選んだ品物の説明と、大きなボタン
func detail(it, acts: Array, note: String) -> void:
	var x := W - DW - 14.0
	box(x, TOP + 8.0, DW, H - TOP - 16.0, Color(0.06, 0.045, 0.038))
	if it == null:
		ML(note, x + 24.0, TOP + 34.0, DW - 48.0, 24, DIM)
		return
	var bot := H - 16.0 - float(acts.size()) * 72.0
	var ls: Array = main.Items.lines(it).map(func(q): return main.kt(String(q)))
	var pk := String(pick.get("k", ""))
	var gt: String = main.gain_text(it) if not (pk in ["eq", "me", "mb", "trm"]) else ""
	if gt != "":
		ls.push_front(gt)
	var cur = null
	var sl := String(it.get("slot", ""))
	if pk == "mb":
		cur = main.merc_gear.get(mc_i, {}).get(sl)
		var df: float = main.it_score(it) - main.it_score(cur)
		ls.push_front("この傭兵にとって　総合 %s%.1f" % ["+" if df >= 0.0 else "-", absf(df)])
	elif not (pk in ["eq", "me"]) and sl != "" and main.eq.get(sl) != null:
		cur = main.eq[sl]
	var cl: Array = main.Items.lines(cur) if cur != null else []
	var ch := 78.0 + float(ls.size()) * 31.0 + ((56.0 + float(cl.size()) * 29.0) if cur != null else 0.0)
	var d3: bool = main.insp != null and main.insp.has(it)
	if d3:
		ch += 196.0
	var y := region("dt", x, TOP + 12.0, DW, bot - TOP - 16.0, ch) + 4.0
	var ic: Color = main.Items.color_of(it)
	var ln := [[it["name"], 27.0, ic, 38.0], [main.Items.RAR[it["rar"]]["name"], 22.0, ic.darkened(0.12), 32.0]]
	if d3:
		ln.append(["@3d", 0.0, ic, 196.0])
	for q in ls.size():
		ln.append([ls[q], 22.0, h.dur_col(it) if String(ls[q]).begins_with("耐久力") else (((Color(0.55, 1.0, 0.6) if not String(ls[q]).contains("総合 -") else Color(1.0, 0.55, 0.45)) if String(ls[q]).begins_with("替えると") else (Color(0.76, 0.8, 1.0) if q > 0 else TXT))), 31.0])
	if cur != null:
		ln.append(["― 今の装備：" + String(cur["name"]), 21.0, main.Items.color_of(cur), 46.0])
		for q in cl:
			ln.append([q, 20.0, DIM, 29.0])
	for e in ln:
		if String(e[0]) == "@3d":
			if y > TOP - 4.0 and y + 196.0 < bot + 6.0:
				h.inspect(R(x + DW * 0.5 - 98.0, y, 196.0, 196.0), it, ic)
			y += 196.0
			continue
		if y > TOP + 4.0 and y + e[3] < bot + 6.0:
			T(e[0], x + 18.0, y + e[3] * 0.5, DW - 36.0, e[1], e[2])
		y += e[3]
	for i in acts.size():
		B(acts[i][0], x + 12.0, bot + float(i) * 72.0, DW - 24.0, 64, acts[i][1], acts[i][2] if acts[i].size() > 2 else Color(0.2, 0.14, 0.08), 26)

## 品物の並び。空きは詰めて見せる
func grid(k: String, arr: Array, kind: String, top: float) -> void:
	var gw := W - DW - 44.0
	var n := int(gw / 92.0)
	var s := gw / float(n) - 8.0
	var ix: Array = []
	for i in arr.size():
		if arr[i] != null:
			ix.append(i)
	var y0 := region(k, 14, top, gw + 6.0, H - top - 8.0, ceilf(float(ix.size()) / float(n)) * (s + 8.0) + 10.0) + 4.0
	if ix.is_empty():
		T("何もありません", 14, top + 60.0, gw, 26, DIM, 1)
	for q in ix.size():
		var x := 14.0 + float(q % n) * (s + 8.0)
		var y := y0 + float(q / n) * (s + 8.0)
		if not vis(y, s, top, H):
			continue
		var i: int = ix[q]
		cell(arr[i], x, y, s, "", pick.get("k") == kind and int(pick.get("i", -1)) == i)
		hit(x, y, s, s, _pick.bind(kind, i))

func _pick(k: String, i) -> void:
	pick = {"k": k, "i": i}
	scr["dt"] = 0.0

func _count(a: Array) -> int:
	var n := 0
	for v in a:
		if v != null:
			n += 1
	return n

func _do(fn: Callable) -> void:
	fn.call()
	pick = {}

func _bag_item():
	return main.bag[int(pick["i"])] if pick.get("k") == "bag" else null

func _s_inv() -> void:
	if int(tab.get("inv", 1)) == 0:
		var gw := W - DW - 44.0
		var all: Array = main.EQ_ALL + ["altw", "alts"]
		# 左に今の姿、右に装備の枠
		var fh := H - TOP - 24.0
		var fw := minf(gw * 0.40, fh / 1.5)
		box(14, TOP + 8.0, fw, fh, Color(0.055, 0.045, 0.042))
		if main.doll != null:
			var iw := minf(fw - 8.0, (fh - 50.0) / 1.5)
			h.draw_texture_rect(main.doll.tex(), R(14.0 + (fw - iw) * 0.5, TOP + 10.0 + (fh - 50.0 - iw * 1.5) * 0.5, iw, iw * 1.5), false)
		T("%s　Lv %d" % [String(main.Heroes.CLASSES[main.cls]["name"]), main.plvl], 14, TOP + fh - 22.0, fw, 24, GOLD, 1)
		var ox := fw + 12.0
		gw -= ox
		var n := 3
		var cw := gw / float(n)
		var s := minf(cw - 14.0, 96.0)
		var y0 := region("eq", 14.0 + ox, TOP + 8.0, gw, H - TOP - 16.0, 4.0 * (s + 40.0) + 160.0) + 4.0
		for i in all.size():
			var sl: String = all[i]
			var x := 14.0 + ox + float(i % n) * cw + (cw - s) * 0.5
			var y := y0 + float(i / n) * (s + 40.0)
			var it = main.eq_get(sl)
			cell(it, x, y, s, "空き", pick.get("k") == "eq" and pick.get("i") == sl)
			T(main.EQN[sl], x - 10.0, y + s + 16.0, s + 20.0, 21, DIM, 1)
			if it != null:
				hit(x, y, s, s, _pick.bind("eq", sl))
		var by := y0 + 4.0 * (s + 40.0) + 6.0
		if main.can_undo():
			B("さっきの装備に戻す", 14.0 + ox, by, gw - 6.0, 66, func(): main.undo_best(), Color(0.16, 0.26, 0.42), 24)
		else:
			B("最強装備に着替える", 14.0 + ox, by, gw - 6.0, 66, func(): main.auto_best(), Color(0.36, 0.23, 0.08), 24)
		B("予備の武器と持ちかえる", 14.0 + ox, by + 74.0, gw - 6.0, 66, func(): main.swap_weapons(), DARK, 24)
		var it2 = main.eq_get(pick["i"]) if pick.get("k") == "eq" else null
		detail(it2, [["外す", _do.bind(func(): main.unequip(pick["i"])), Color(0.3, 0.14, 0.08)]], "装備をタップすると、説明が出ます。")
	else:
		var gw2 := W - DW - 44.0
		var top := TOP + 82.0
		grid("bag", main.bag, "bag", top)
		_cover(TOP, top)
		B("弱い物を売って整理", 14, TOP + 8.0, gw2 * 0.5 - 6.0, 62, func(): main.bag_tidy(false); pick = {}, DARK, 23)
		B("まとめて選ぶ", 14.0 + gw2 * 0.75, TOP + 8.0, gw2 * 0.25 - 6.0, 62, func(): main.wu.open("bagm"), DARK, 20)
		B("並べかえ", 14.0 + gw2 * 0.5, TOP + 8.0, gw2 * 0.25 - 6.0, 62, func(): main.bag_sort(main.bag); pick = {}, DARK, 23)
		var it = _bag_item()
		var ac: Array = []
		if it != null:
			var bi: int = pick["i"]
			ac.append(["使う" if it.get("tp", false) else "装備する", _do.bind(func(): main.equip_from_bag(bi, false)), Color(0.16, 0.32, 0.12)])
			if String(it.get("slot", "")) in ["weapon", "shield"]:
				ac.append(["予備に装備", _do.bind(func(): main.equip_from_bag(bi, true))])
			ac.append(["1枚捨てる" if it.get("tp", false) else "捨てる", _do.bind(func(): main.drop_bag(bi)), Color(0.3, 0.1, 0.07)])
		detail(it, ac, "品物をタップすると、説明とボタンが出ます。\n\n持ち物 %d/%d\n金貨 %dG\n体力 %d　魔力 %d\n防御力 %d" % [_count(main.bag), main.bag.size(), main.gold, int(main.pmaxhp), int(main.pmaxmp), int(main.pst.get("def", 0))])
	if not tab.has("inv"):
		tab["inv"] = 1
	head("持ち物", ["装備", "バッグ"], "inv")

## 送った中身が上の段にはみ出すのを隠す
func _cover(y1: float, y2: float) -> void:
	main.skin.wall(h, R(-inl / S, y1, W - DW - 20.0 + inl / S, y2 - y1), 0.6)
	main.skin.strip(h, R(0, y2, 0, 0).position, R(W - DW - 24.0, y2, 0, 0).position, 14.0 * S)
	var hs: Array = []
	for q in hits:
		var r: Rect2 = q[0]
		if r.position.y < y2 * S and r.end.x < R(W - DW - 14.0, 0, 1, 1).position.x:
			r = Rect2(r.position.x, y2 * S, r.size.x, r.end.y - y2 * S)
		if r.size.y > 4.0:
			hs.append([r, q[1]])
	hits = hs

func _s_stash() -> void:
	var tb: int = tab.get("stash", 0)
	var it = null
	var ac: Array = []
	if tb == 0:
		grid("bag", main.bag, "bag", TOP + 8.0)
		it = _bag_item()
		ac = [["倉庫へ入れる", _do.bind(func(): main.stash_put(pick["i"])), Color(0.16, 0.32, 0.12)]]
	else:
		grid("st", main.stash, "st", TOP + 8.0)
		it = main.stash[int(pick["i"])] if pick.get("k") == "st" else null
		ac = [["取り出す", _do.bind(func(): main.stash_take(pick["i"])), Color(0.16, 0.32, 0.12)]]
	detail(it, ac, "品物をタップして選びます。\n\n持ち物 %d/%d\n倉庫 %d/%d" % [_count(main.bag), main.bag.size(), _count(main.stash), main.stash.size()])
	head("倉庫", ["入れる", "取り出す"], "stash")

func _s_shop() -> void:
	var tb: int = tab.get("shop", 0)
	main.shop_bb = tb == 2
	var it = null
	var ac: Array = []
	var gd := "\n\n金貨 %dG" % main.gold
	if tb == 1:
		grid("bag", main.bag, "bag", TOP + 8.0)
		it = _bag_item()
		if it != null:
			ac = [["売る　%dG" % main.sell_price(it), _do.bind(func(): main.sell_bag(pick["i"])), Color(0.36, 0.23, 0.08)]] if not it.get("tp", false) else []
		detail(it, ac, "売る品物をタップします。" + gd)
	elif tb == 3:
		var gw := W - 28.0
		for i in 4:
			var t: String = main.POT_T[i]
			var y := TOP + 14.0 + float(i) * 104.0
			box(14, y, gw, 94)
			var tx: Texture2D = main.hud_tex("pot%d" % i)
			if tx != null:
				h.draw_texture_rect(tx, R(26, y + 12.0, 70, 70), false)
			T(["体力の薬", "魔力の薬", "全回復の薬", "特大の体力の薬"][i], 116, y + 30.0, gw - 420.0, 26)
			T("持っている数 %d" % int(main.pots[t]), 116, y + 66.0, gw - 420.0, 22, DIM)
			var pr: int = main.pot_price(t)
			B("買う　%dG" % pr, W - 300.0, y + 12.0, 270, 70, func(): main._shop_mouse(main.shop_pot(i).get_center()), Color(0.16, 0.32, 0.12), 26, main.gold >= pr)
	else:
		var lst: Array = main.shop_list()
		grid("sh", lst, "sh", TOP + 8.0)
		var i: int = int(pick["i"]) if pick.get("k") == "sh" else -1
		if i >= 0 and i < lst.size() and lst[i] != null:
			it = lst[i]
			ac = [["買う　%dG" % main.shop_price(i), _do.bind(func(): main._shop_mouse(main.shop_row(i).get_center())), Color(0.16, 0.32, 0.12)]]
		detail(it, ac, ("売った品を、48時間以内なら買い戻せます。" if tb == 2 else "買う品物をタップします。") + gd)
	head("店　%dG" % main.gold, ["買う", "売る", "買い戻し", "薬"], "shop")

func _s_char() -> void:
	if int(tab.get("char", 0)) == 0:
		var nm := ["筋力", "敏捷", "体力", "知力"]
		var ds := ["ダメージ・装備の条件", "命中・防御力", "生命力", "魔力・魔法の威力"]
		var v := [main.p_str, main.p_dex, main.p_vit, main.p_ene]
		var ks := ["str", "dex", "vit", "ene"]
		var col := [Color(1.0, 0.6, 0.25), Color(0.5, 0.9, 0.55), Color(1.0, 0.45, 0.42), Color(0.5, 0.7, 1.0)]
		var lw := W * 0.5 - 22.0
		var on: bool = main.stat_pts > 0
		T("%s　Lv %d" % [main.Heroes.CLASSES[main.cls]["name"], main.plvl], 20, TOP + 34.0, 300, 28, GOLD)
		T("残りの点：%d" % main.stat_pts, 20, TOP + 34.0, lw - 10.0, 26, Color(1.0, 0.9, 0.4) if on else DIM, 2)
		var rh := minf(96.0, (H - TOP - 74.0) / 4.0)
		for i in 4:
			var y := TOP + 64.0 + float(i) * rh
			box(14, y, lw, rh - 8.0)
			T(nm[i], 30, y + rh * 0.5 - 4.0, 80, 25)
			T(str(v[i]), 112, y + rh * 0.5 - 4.0, 80, 32, col[i])
			T(ds[i], 200, y + rh * 0.5 - 4.0, lw - 300.0, 20, DIM)
			B("＋", lw - 84.0, y + 7.0, 90, rh - 22.0, func(): main.add_stat(ks[i]), Color(0.36, 0.25, 0.08), 34, on)
		var ps: Dictionary = main.pst
		var info := [["生命力", "%d / %d" % [int(ceil(main.php)), int(main.pmaxhp)]], ["魔力", "%d / %d" % [int(main.pmp), int(main.pmaxmp)]], ["経験値", "%d / %d" % [int(main.pxp), int(main.xp_need(main.plvl))]], ["ダメージ", "%d–%d" % [int(ps["dMin"]), int(ps["dMax"])]], ["ダメージ強化", "+%d%%" % int(ps["ed"])],
			["命中率", "%d" % int(ps["ar"])], ["会心率", "%d%%" % int(ps["crit"])], ["防御力", "%d" % int(ps.get("def", 0))], ["ブロック率", "%d%%" % int(ps.get("block", 0))],
			["火耐性", "%d%%" % int(main.eff_res("fire"))], ["冷耐性", "%d%%" % int(main.eff_res("cold"))], ["雷耐性", "%d%%" % int(main.eff_res("light"))], ["移動の速さ", "+%d%%" % int(ps.get("mspd", 0))], ["金貨", "%dG" % main.gold]]
		var x := W * 0.5 + 8.0
		var y0 := region("inf", x, TOP + 8.0, lw, H - TOP - 16.0, float(info.size()) * 48.0 + 6.0)
		for i in info.size():
			var y := y0 + float(i) * 48.0
			if i % 2 == 0:
				h.draw_rect(R(x, y, lw, 48), Color(0.1, 0.08, 0.06))
			T(info[i][0], x + 16.0, y + 24.0, lw * 0.5, 24, DIM)
			T(info[i][1], x + 16.0, y + 24.0, lw - 36.0, 25, TXT, 2)
	else:
		var ids: Array = main.sk_ids()
		if not ids.has(skid):
			skid = ids[0]
		var gw := W - DW - 44.0
		var n := 2
		var cw := gw / float(n)
		var y0 := region("sk", 14, TOP + 8.0, gw, H - TOP - 16.0, ceilf(float(ids.size()) / float(n)) * 84.0 + 6.0) + 2.0
		for i in ids.size():
			var id: String = ids[i]
			var x := 14.0 + float(i % n) * cw
			var y := y0 + float(i / n) * 84.0
			if not vis(y, 78, TOP, H):
				continue
			var l: int = main.sk_level(id)
			var op: bool = main.plvl >= int(main.SkData.SK[id]["req"])
			box(x, y, cw - 8.0, 78, Color(0.3, 0.2, 0.09) if id == skid else DARK, main.sk_color(id) if l > 0 else EDGE)
			h._skico(R(x + 9.0, y + 9.0, 60, 60), id, Color(1, 1, 1) if l > 0 else (Color(0.65, 0.65, 0.65) if op else Color(0.3, 0.3, 0.33)))
			T(main.SkData.SK[id]["n"], x + 80.0, y + 26.0, cw - 98.0, 24, TXT if op else DIM)
			T("Lv %d" % l if op else "Lv%dで覚えられる" % int(main.SkData.SK[id]["req"]), x + 80.0, y + 56.0, cw - 98.0, 21, Color(1.0, 0.9, 0.5) if l > 0 else DIM)
			hit(x, y, cw - 8.0, 78, func(): skid = id)
		var dx := W - DW - 14.0
		box(dx, TOP + 8.0, DW, H - TOP - 16.0, Color(0.06, 0.045, 0.038))
		var sd: Dictionary = main.SkData.SK[skid]
		var lv: int = main.sk_level(skid)
		h._skico(R(dx + 16.0, TOP + 22.0, 76, 76), skid)
		T(sd["n"], dx + 106.0, TOP + 42.0, DW - 120.0, 28, main.sk_color(skid).lightened(0.3))
		T("Lv %d　　魔力 %.0f" % [lv, main.sk_mana(skid, maxi(1, lv))], dx + 106.0, TOP + 78.0, DW - 120.0, 22, DIM)
		ML(String(sd["d"]), dx + 18.0, TOP + 112.0, DW - 36.0, 23)
		B("技の点を振る（残り %d）" % main.skill_pts, dx + 12.0, H - 160.0, DW - 24.0, 64, func(): main.add_skill(skid), Color(0.36, 0.25, 0.08), 25, main.skill_pts > 0)
		var first: bool = main.tch.sk_list().size() > 0 and main.tch.sk_list()[0] == skid
		B("1番目のボタンにあります" if first else "1番目のボタンに置く", dx + 12.0, H - 88.0, DW - 24.0, 64, func(): main.tch.sk_front(skid), Color(0.16, 0.3, 0.42), 25, lv > 0 and main.sk_castable(skid) and not first)
	head("能力・技", ["能力", "技"], "char")

func _s_quest() -> void:
	var st: Dictionary = main._qst()
	var y0 := region("q", 14, TOP + 8.0, W - 28.0, H - TOP - 100.0, 4.0 * 112.0 + 60.0) + 2.0
	for i in 4:
		var y := y0 + float(i) * 112.0
		var need: int = main.quest_need(i)
		var prog: int = main.quest_prog(i)
		var cl: bool = st["cl"][i]
		var col := DIM if cl else (Color(0.55, 1.0, 0.55) if prog >= need else TXT)
		box(14, y, W - 40.0, 104)
		T(main.quest_title(i) + "　" + main.quest_text(i), 32, y + 32.0, W - 290.0, 25, col)
		T("報酬：" + main.quest_reward_text(i), 32, y + 72.0, W - 290.0, 22, Color(0.74, 0.8, 1.0))
		T("受取済" if cl else ("達成！" if prog >= need else ("%d / %d" % [prog, need] if st["acc"] else "未受注")), W - 230.0, y + 52.0, 190, 27, col, 2)
	T("全部達成すると、ユニーク装備を必ず1つもらえます", 20, y0 + 4.0 * 112.0 + 24.0, W - 50.0, 23, Color(1.0, 0.85, 0.35))
	h.draw_rect(R(0, H - 90.0, W, 90), Color(0.045, 0.032, 0.028, 1.0))
	var hw := (W - 40.0) * 0.5
	B("全部受ける", 14, H - 82.0, hw, 70, func(): main.quest_accept_all(), Color(0.16, 0.32, 0.12), 27, not st["acc"])
	B("全部受け取る", 26.0 + hw, H - 82.0, hw, 70, func(): main.quest_claim_all(), Color(0.36, 0.23, 0.08), 27)
	head("村長エルダの依頼")
	T("「%s」" % main.story.elder(), 320, TOP * 0.5, W - 620.0, 19, Color(0.92, 0.84, 0.66))

func _s_wp() -> void:
	var A = main.Areas
	var cw := (W - 28.0) * 0.5
	var y0 := region("wp", 14, TOP + 8.0, W - 28.0, H - TOP - 16.0, ceilf(float(A.FLOORS) * 0.5) * 82.0 + 6.0) + 2.0
	for f in range(1, A.FLOORS + 1):
		var ar: Array = A.area(f)
		var on: bool = main.wps.has(f)
		B(("ACT%d　%s%s" % [ar[0], ar[1], "（いまここ）" if f == main.floor_no else ""]) if on else "ACT%d　？？？" % ar[0], 14.0 + float((f - 1) % 2) * cw, y0 + float((f - 1) / 2) * 82.0, cw - 10.0, 74, _warp.bind(f), Color(0.1, 0.17, 0.27), 25, on)
	head("ワープ　行き先を選ぶ")

func _warp(f: int) -> void:
	main.wp_open = false
	if f != main.floor_no:
		main.enter_floor(f)
		main.msg_text = "ワープした：%s" % main.Areas.area(f)[1]
		main.msg_t = 2.5

var mc_i := ""          # 見ている傭兵
func _s_merc() -> void:
	var od: Array = main.Heroes.ORDER
	if mc_i == "":
		mc_i = String(main.merc_on[0]) if main.merc_on.size() > 0 else String(od[0])
	var c := mc_i
	var on: bool = main.merc_on.has(c)
	var g: Dictionary = main.merc_gear.get(c, {})
	var lw := minf(320.0, W * 0.25)
	var rh := 78.0
	var y0 := region("mc", 14, TOP + 14.0, lw, H - TOP - 20.0, float(od.size()) * rh + 8.0) + 4.0
	# 左：傭兵の名簿（雇っている人は、ろうそくが点く）
	for i in od.size():
		var k: String = od[i]
		var y := y0 + float(i) * rh
		if not vis(y, rh, TOP, H):
			continue
		var r := R(16, y, lw - 8.0, rh - 8.0)
		var own: bool = main.merc_on.has(k)
		main.skin.plank(h, r, Color(0.42, 0.28, 0.1) if k == c else Color(0.12, 0.09, 0.07), Color(1.0, 0.8, 0.42) if k == c else (Color(0.6, 0.9, 0.55) if own else EDGE), r.has_point(main.hover_pos))
		main.skin.candle(h, R(50, y + 38.0, 0, 0).position, 42.0 * S, own)
		T(main.MERC_NM.get(k, k), 80, y + 22.0, lw - 100.0, 24)
		var ng := _gear_n(main.merc_gear.get(k, {}))
		T(String(main.Heroes.CLASSES[k]["name"]) + ("　装備%d" % ng if ng > 0 else ""), 80, y + 50.0, lw - 100.0, 19, DIM)
		hit(16, y, lw - 8.0, rh - 8.0, func(): mc_i = k; pick = {}; scr["me"] = 0.0)
	# 中央上：姿と強さ
	var x := lw + 30.0
	var mw := W - DW - 30.0 - x
	var a := {}
	for q in main.mact:
		if q["cls"] == c and not q.has("remote"):
			a = q
	if a.is_empty():
		a = main._merc_make(c, 0)
	var giving: bool = int(tab.get("merc", 0)) == 1
	if not giving:
		var ph := minf(H - TOP - 100.0, mw * 0.42 * 1.5)
		var pw := ph / 1.5
		box(x, TOP + 14.0, pw, H - TOP - 28.0, Color(0.07, 0.05, 0.045))
		if main.doll != null:
			var eq2 := {}
			for sl in g:
				if g[sl] != null:
					eq2[sl] = g[sl]
			main.doll.pv = {"k": "mc" + c, "cls": c, "sex": main.Heroes.SEX0.get(c, "m"), "eq": eq2}
			h.draw_texture_rect(main.doll.tex(), R(x + 6.0, TOP + 24.0, pw - 12.0, ph - 18.0), false)
		var ty := TOP + ph + 14.0
		T("%s　Lv %d" % [main.MERC_NM.get(c, c), int(a["lv"])], x + 12.0, ty, pw - 24.0, 25, GOLD, 1)
		var gx := x + pw + 14.0
		var gw := mw - pw - 14.0
		var n := 3 if gw < 400.0 else 4
		var cw := gw / float(n)
		var s := minf(cw - 12.0, 92.0)
		var rows := int(ceil(10.0 / float(n)))
		var y1 := region("me", gx, TOP + 14.0, gw, H - TOP - 20.0, float(rows) * (s + 34.0) + 500.0) + 4.0
		for i in main.EQ_ALL.size():
			var sl: String = main.EQ_ALL[i]
			var cx := gx + float(i % n) * cw + (cw - s) * 0.5
			var cy := y1 + float(i / n) * (s + 34.0)
			mcell(g.get(sl), cx, cy, s, "空き", pick.get("k") == "me" and pick.get("i") == sl)
			T(main.EQN[sl], cx - 6.0, cy + s + 14.0, s + 12.0, 20, DIM, 1)
			hit(cx, cy, s, s, _pick.bind("me", sl))
		var by := y1 + float(rows) * (s + 34.0) + 10.0
		var gm: float = 1.0 + main._merc_gear_pow(_gear_ok(g)) / 300.0
		for e in [["体力", "%d / %d" % [int(a["hp"]), int(a["max"])]], ["攻撃力", "%d" % int(a["dm"])], ["装備の力", "＋%d%%" % int(round((gm - 1.0) * 100.0))],
			["戦い方", "回復役" if c == "healer" else ("近くで戦う" if float(main.MERC_CT[c][3]) <= 0.0 else "離れて戦う")]]:
			T(e[0], gx + 6.0, by + 14.0, gw * 0.4, 22, DIM)
			T(e[1], gx + gw * 0.4, by + 14.0, gw * 0.6 - 10.0, 23, TXT, 2)
			by += 31.0
		T("覚える技", gx + 6.0, by + 20.0, gw, 22, GOLD)
		by += 38.0
		for e in main.MERC_SK.get(c, []):
			var kn: bool = int(a["lv"]) >= int(e[2])
			T(("● " if kn else "○ ") + String(e[0]) + ("" if kn else "（Lv%dで覚える）" % int(e[2])), gx + 6.0, by + 12.0, gw - 12.0, 21, TXT if kn else DIM)
			by += 28.0
		by += 8.0
		var au: bool = bool(main.acfg.get("mauto", true))
		main.skin.plank(h, R(gx, by, gw - 4.0, 60), DARK, EDGE, false)
		T("余った装備を自動で着る", gx + 14.0, by + 30.0, gw - 90.0, 21)
		main.skin.candle(h, R(gx + gw - 40.0, by + 31.0, 0, 0).position, 42.0 * S, au)
		hit(gx, by, gw - 4.0, 60, func(): main.acfg["mauto"] = not au; main.save_game())
		by += 72.0
		B("解雇する" if on else "雇う", gx, by, gw - 4.0, 66, func(): main.merc_toggle(c), Color(0.34, 0.1, 0.07) if on else Color(0.16, 0.32, 0.12), 26)
	else:
		# 持ち物のうち、この傭兵が着けられる物だけ
		var ix: Array = []
		for i in main.bag.size():
			if main.merc_can(c, main.bag[i]):
				ix.append(i)
		var n2 := maxi(3, int(mw / 96.0))
		var s2 := mw / float(n2) - 8.0
		var y2 := region("mb", x, TOP + 14.0, mw, H - TOP - 20.0, ceilf(float(ix.size()) / float(n2)) * (s2 + 8.0) + 12.0) + 4.0
		if ix.is_empty():
			T("わたせる装備が、持ち物にありません", x, TOP + 90.0, mw, 25, DIM, 1)
		for q in ix.size():
			var bx := x + float(q % n2) * (s2 + 8.0)
			var by2 := y2 + float(q / n2) * (s2 + 8.0)
			if vis(by2, s2, TOP, H):
				mcell(main.bag[ix[q]], bx, by2, s2, "", pick.get("k") == "mb" and int(pick.get("i", -1)) == ix[q])
				hit(bx, by2, s2, s2, _pick.bind("mb", ix[q]))
	# 右：選んだ品物
	var it = null
	var ac: Array = []
	if pick.get("k") == "me":
		it = g.get(pick["i"])
		if it != null:
			ac = [["外して持ち物へ戻す", _do.bind(func(): main.merc_take(c, pick["i"])), Color(0.3, 0.14, 0.08)]]
	elif pick.get("k") == "mb":
		it = main.bag[int(pick["i"])]
		if not main.merc_can(c, it):
			it = null
		else:
			ac = [["%s にわたす" % main.MERC_NM.get(c, c), _do.bind(func(): main.merc_give(c, int(pick["i"]))), Color(0.16, 0.32, 0.12)]]
	detail(it, ac, ("わたしたい装備をタップすると、説明と比べた結果が出ます。" if giving else ("ここは空いています。\n上の「装備をわたす」から選べます。" if pick.get("k") == "me" else "装備をタップすると、説明が出ます。\n\n名簿から傭兵を選べます。ろうそくが点いている人が、いま一緒に戦う仲間です。\n\n解雇しても、わたした装備はその傭兵が預かっています。")))
	head("傭兵 %d/%d人" % [main.merc_on.size(), main.MERC_MAX], ["装備を見る", "装備をわたす"], "merc")

func _gear_n(g: Dictionary) -> int:
	return _gear_ok(g).size()

func _gear_ok(g: Dictionary) -> Dictionary:
	var o := {}
	for sl in g:
		if g[sl] != null:
			o[sl] = g[sl]
	return o

## 自分が着けられるかどうかの赤い色を出さない品物の枠
func mcell(it, x: float, y: float, s: float, ph: String, sel: bool) -> void:
	merc_v = true
	cell(it, x, y, s, ph, sel)
	merc_v = false
var merc_v := false

func _s_acfg() -> void:
	var lst: Array = main.AC_L if int(tab.get("acfg", 0)) == 0 else main.AC_R
	var y0 := region("ac", 14, TOP + 8.0, W - 28.0, H - TOP - 16.0, float(lst.size()) * 74.0 + 6.0) + 2.0
	for i in lst.size():
		var e: Array = lst[i]
		var y := y0 + float(i) * 74.0
		if not vis(y, 70, TOP, H):
			continue
		var k: String = e[0]
		if k.begins_with("#"):
			T(k.substr(1), 24, y + 42.0, W - 60.0, 25, GOLD)
			continue
		if String(e[2]) == "t":
			toggle_row(e[1], bool(main.acfg[k]), 14, y, W - 40.0, func(): main.acfg[k] = not bool(main.acfg[k]); main.save_game())
			continue
		box(14, y, W - 40.0, 66)
		T(e[1], 32, y + 33.0, W - 420.0, 24)
		var x := W - 26.0 - 12.0 - 330.0
		B("−", x, y + 5.0, 84, 56, _ac.bind(e, -1), Color(0.24, 0.17, 0.09), 34)
		T(("%dG" % int(main.acfg[k])) if k == "goldMin" else (("−%d" if String(e[2]) == "c" else "%d") % int(main.acfg[k])), x + 86.0, y + 33.0, 158, 26, Color(1.0, 0.9, 0.6), 1)
		B("＋", x + 246.0, y + 5.0, 84, 56, _ac.bind(e, 1), Color(0.24, 0.17, 0.09), 34)
	head("自動の設定", ["拾う物", "整理と売却"], "acfg")

func _ac(e: Array, d: int) -> void:
	var k: String = e[0]
	if String(e[2]) == "s":
		main.acfg[k] = clampi(int(main.acfg[k]) + d, 4, 16)
	else:
		var o: Array = main.AC_GM if k == "goldMin" else main.AC_LV
		main.acfg[k] = o[clampi(maxi(0, o.find(int(main.acfg[k]))) + d, 0, o.size() - 1)]
	main.save_game()

func _s_ura() -> void:
	var tg := [["god", "無敵（攻撃を受けない・倒れない）"], ["mp", "魔力が減らない"], ["one", "どんな敵も一撃で倒す"]]
	var bw := (W - 40.0) * 0.5
	var y0 := region("ura", 14, TOP + 6.0, W - 28.0, H - TOP - 12.0, 3.0 * 76.0 + 2.0 * 92.0 + 130.0) + 6.0
	for i in 3:
		var k: String = tg[i][0]
		toggle_row(tg[i][1], bool(main.gm.get(k, false)), 14, y0 + float(i) * 76.0, W - 40.0, func(): main.gm[k] = not bool(main.gm.get(k, false)); main.save_game())
	var gv := [["lv", "レベル最大・全部の技"], ["eq", "最強の装備をもらう"], ["item", "金貨・薬・切符を補充"], ["wp", "全部の階へワープ可能に"]]
	var y1 := y0 + 3.0 * 76.0 + 8.0
	for i in 4:
		B(gv[i][1], 14.0 + float(i % 2) * (bw + 6.0), y1 + float(i / 2) * 92.0, bw - 4.0, 82, func(): main.ura_give(gv[i][0]), Color(0.36, 0.23, 0.08), 26)
	ML("ここは「裏の冒険」です。セーブは普段の冒険と別なので、元のキャラクターはそのまま残っています。普段の冒険へ戻るには、タイトルに戻って「続きから」を選びます。", 20, y1 + 192.0, W - 60.0, 23, DIM)
	head("裏技メニュー")

# ---------- 鍛冶屋 ----------
const Smith = preload("res://smith.gd")
func _s_smith() -> void:
	var tb: int = tab.get("smith", 0)
	var lst: Array = Smith.worn_list(main)
	var gw := W - DW - 44.0
	var top := TOP + 82.0
	var n := int(gw / 92.0)
	var s := gw / float(n) - 8.0
	var y0 := region("sm", 14, top, gw + 6.0, H - top - 8.0, ceilf(float(lst.size()) / float(n)) * (s + 8.0) + 10.0) + 4.0
	var sel = null
	for q in lst.size():
		var x := 14.0 + float(q % n) * (s + 8.0)
		var y := y0 + float(q / n) * (s + 8.0)
		var on: bool = pick.get("k") == lst[q][0] and str(pick.get("i")) == str(lst[q][1])
		if on:
			sel = lst[q][2]
		if not vis(y, s, top, H):
			continue
		cell(lst[q][2], x, y, s, "", on)
		if lst[q][0] == "eq":
			T("装備中", x + 4.0, y + 12.0, s - 8.0, 16, Color(1.0, 0.95, 0.7))
		hit(x, y, s, s, _smith_pick.bind(lst[q][0], lst[q][1]))
	_cover(TOP, top)
	if lst.is_empty():
		T("直せる品がありません", 14, top + 60.0, gw, 26, DIM, 1)
	if tb == 0:
		var ac := Smith.all_cost(main)
		B("全部修理する　%dG" % ac if ac > 0 else "直す物はありません", 14, TOP + 8.0, gw * 0.55, 62, func(): Smith.repair_all(main), Color(0.36, 0.23, 0.08), 25, ac > 0)
		toggle_row("村に戻ったら自動で修理（2倍）", bool(main.acfg.get("arep", false)), 14.0 + gw * 0.55 + 8.0, TOP + 6.0, gw * 0.45 - 8.0, func(): main.acfg["arep"] = not bool(main.acfg.get("arep", false)))
		var acts: Array = []
		if sel != null:
			var c := Smith.rep_cost(sel)
			acts = [["修理する　%dG" % c, func(): Smith.repair(main, sel), Color(0.16, 0.32, 0.12)]] if c > 0 else []
		detail(sel, acts, "鍛冶屋ドルガン\n「見せてみな。すぐに直してやる」\n\n品をタップして選びます。高級な品ほど、修理代は高くなります。\n\n耐久力が 0/100 になった品は、直すまで使えません。\n\n金貨 %dG" % main.gold)
	else:
		T("能力を選んで打ち直す。結果を見てから、新しいほうにするか選べます。", 20, TOP + 40.0, gw - 10.0, 22, DIM)
		_reforge(sel)
	head("鍛冶屋　%dG" % main.gold, ["修理", "能力の打ち直し"], "smith")

func _smith_pick(k: String, i) -> void:
	if not main.rf_new.is_empty():
		main.say("先に、打ち直しの結果を選んでください")
		return
	_pick(k, i)
	pick["m"] = ""

func _reforge(it) -> void:
	var x := W - DW - 14.0
	box(x, TOP + 8.0, DW, H - TOP - 16.0, Color(0.06, 0.045, 0.038))
	if it == null:
		ML("鍛冶屋ドルガン\n「能力を打ち変えたいのか。高くつくぞ」\n\n左の品をタップして選びます。\n\n・数値を打ち直す：元の値の 75〜130%% になります。\n・別の能力に変える：ちがう能力になります（ユニーク・セット・エリートは数値だけ）。\n・打つたびに料金が上がります（最大4倍）。\n\n金貨 %dG" % main.gold, x + 20.0, TOP + 24.0, DW - 40.0, 23, DIM)
		return
	T(it["name"], x + 18.0, TOP + 32.0, DW - 36.0, 26, main.Items.color_of(it))
	T("打ち直した回数 %d" % int(it.get("rf", 0)), x + 18.0, TOP + 62.0, DW - 36.0, 20, DIM)
	var q: Dictionary = main.rf_new
	var ms: Array = it["mods"].keys()
	if not q.is_empty() and is_same(q["it"], it):
		var y := TOP + 110.0
		T("今", x + 18.0, y, 100, 22, DIM)
		T(main.Items.mtxt(q["k"], it["mods"][q["k"]]) if String(q["k"]) != "" else "（なし）", x + 18.0, y + 34.0, DW - 36.0, 25)
		T("↓", x + 18.0, y + 74.0, DW - 36.0, 28, GOLD, 1)
		T("新しい能力", x + 18.0, y + 108.0, 200, 22, DIM)
		var up: bool = q["nk"] == q["k"] and float(q["nv"]) > float(it["mods"].get(q["k"], 0.0))
		T(main.Items.mtxt(q["nk"], q["nv"]), x + 18.0, y + 142.0, DW - 36.0, 27, Color(0.55, 1.0, 0.55) if up or q["nk"] != q["k"] else Color(1.0, 0.6, 0.5))
		B("新しいほうにする", x + 12.0, H - 160.0, DW - 24.0, 64, func(): Smith.accept(main); pick["m"] = "", Color(0.16, 0.32, 0.12), 26)
		B("今のままにする", x + 12.0, H - 88.0, DW - 24.0, 64, func(): main.rf_new = {}, DARK, 26)
		return
	var add := Smith.can_add(it)
	var rows := ms.size() + (1 if add else 0)
	var y1 := region("rf", x, TOP + 84.0, DW, H - TOP - 84.0 - 172.0, float(rows) * 60.0 + 8.0) + 4.0
	for i in rows:
		var y := y1 + float(i) * 60.0
		if not vis(y, 54, TOP + 80.0, H - 172.0):
			continue
		var k: String = ms[i] if i < ms.size() else "+"
		var on: bool = String(pick.get("m", "")) == k
		box(x + 12.0, y, DW - 24.0, 54, Color(0.34, 0.22, 0.09) if on else DARK)
		T(main.Items.mtxt(k, it["mods"][k]) if k != "+" else "＋ 新しい能力をつける", x + 26.0, y + 27.0, DW - 52.0, 23, Color(0.76, 0.8, 1.0) if k != "+" else Color(0.6, 1.0, 0.6))
		hit(x + 12.0, y, DW - 24.0, 54, func(): pick["m"] = k)
	if rows == 0:
		ML("この品には、打ち直せる能力がありません。", x + 20.0, TOP + 100.0, DW - 40.0, 23, DIM)
	var m := String(pick.get("m", ""))
	var c1 := Smith.num_cost(it)
	var c2 := Smith.chg_cost(it)
	if m == "+":
		B("能力をつける　%dG" % c2, x + 12.0, H - 88.0, DW - 24.0, 64, func(): Smith.roll_chg(main, it, ""), Color(0.36, 0.23, 0.08), 25)
	else:
		var has: bool = it["mods"].has(m)
		B("数値を打ち直す　%dG" % c1, x + 12.0, H - 160.0, DW - 24.0, 64, func(): Smith.roll_num(main, it, m), Color(0.36, 0.23, 0.08), 25, has)
		B("別の能力に変える　%dG" % c2 if Smith.can_change(it) else "別の能力には変えられない品", x + 12.0, H - 88.0, DW - 24.0, 64, func(): Smith.roll_chg(main, it, m), Color(0.36, 0.23, 0.08), 25, has and Smith.can_change(it))
