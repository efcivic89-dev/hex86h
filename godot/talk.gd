extends CanvasLayer
## チャットの窓（すべて・システム・ワールド・PT・一般・直接）と、大事なできごとの豪華な窓。
## ふだんの知らせは、ぜんぶ「システム」に色分けして流す。

const TABS := [["all", "すべて"], ["sys", "システム"], ["w", "ワールド"], ["pt", "PT"], ["g", "一般"], ["dm", "直接"]]
const TAGN := {"w": "ワールド", "pt": "PT", "g": "一般", "dm": "直接"}
const CC := {"w": Color(1.0, 0.80, 0.48), "pt": Color(0.50, 0.86, 1.0), "g": Color(0.95, 0.95, 0.92), "dm": Color(1.0, 0.62, 0.92)}
## システムの知らせの種類 → [札, 色]
const KD := {"danger": ["危険", Color(1.0, 0.34, 0.26)], "luck": ["好機", Color(1.0, 0.82, 0.32)], "good": ["結果", Color(0.48, 0.94, 0.52)], "bad": ["結果", Color(1.0, 0.50, 0.36)],
	"end": ["結果", Color(0.72, 0.80, 0.92)], "item": ["入手", Color(0.96, 0.90, 0.56)], "warn": ["注意", Color(1.0, 0.64, 0.30)], "up": ["成長", Color(1.0, 0.93, 0.45)], "ally": ["仲間", Color(0.46, 0.90, 0.82)],
	"story": ["物語", Color(0.82, 0.70, 1.0)], "skill": ["技", Color(0.58, 0.76, 1.0)], "info": ["知らせ", Color(0.86, 0.84, 0.79)]}
const MAXN := 240
const NEAR := 26.0           # 「一般」が届く距離（マス）
var m
var cv: Control
var ed: LineEdit
var log: Array = []          # {c, k, n, u, t, at, ms, me}
var tab := "all"
var send := "pt"             # 送り先
var dm := {}                 # 直接の相手 {u, n}
var mute := {}
var unread := {}
var scr := 0.0               # さかのぼっている行数
var small := false           # 新しい発言があっても、自動では出さない
var sz := {"t": Vector2(380, 210), "p": Vector2(392, 212)}      # 窓の広さ（タブレット・PC）
var act := 0.0               # 窓ぜんたいを見せておく残り秒（0なら、新しい発言だけが浮かんで消える）
var grip := false            # 角をつまんで広さを変えている
var hov_t := 0.0
var draft := ""              # 書きかけの文
var kb_up := false
const ACT := 9.0             # 触ってから消えはじめるまで
const FADE := 3.0
const LIFE := 7.0            # 新しい発言が、はっきり見えている秒
const LFADE := 6.0           # そのあと、だんだん透けて消えるまで
var lines: Array = []        # 今描いている行 [枠, 項目]
var big_q: Array = []        # 豪華な窓の順番待ち
var big := {}
var tx := {}
var hv := Vector2(-99, -99)
var last_send := -9.0
var cl_t := 0.0
var bad_w := false           # ワールド・直接が、サーバーの規則で断られている
var kid := ""                # 最後に読んだワールドの番号
var pipe = null
var t_w := 1.0
var t_d := 2.0
var wait_w := false
var wait_d := false
var warned := {}

func setup(main) -> void:
	m = main
	layer = 40
	cv = Control.new()
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cv)
	cv.draw.connect(_draw_big)
	cv.draw.connect(_draw_type)
	ed = LineEdit.new()
	ed.visible = false
	ed.max_length = 100
	ed.placeholder_text = "ここに書いて Enter で送る"
	ed.context_menu_enabled = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.035, 0.97)
	sb.border_color = Color(0.85, 0.65, 0.32)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(6)
	ed.add_theme_stylebox_override("normal", sb)
	ed.add_theme_stylebox_override("focus", sb)
	ed.text_submitted.connect(_submit)
	ed.gui_input.connect(_ed_in)
	add_child(ed)
	var cf := ConfigFile.new()
	if cf.load("user://chat.cfg") == OK:
		mute = cf.get_value("c", "mute", {})
		small = bool(cf.get_value("c", "quiet", false))
		for k in sz:
			var v = cf.get_value("c", "sz_" + k, sz[k])
			if v is Vector2:
				sz[k] = v

func _keep() -> void:
	var cf := ConfigFile.new()
	cf.set_value("c", "mute", mute)
	cf.set_value("c", "quiet", small)
	for k in sz:
		cf.set_value("c", "sz_" + k, sz[k])
	cf.save("user://chat.cfg")

func typing() -> bool:
	return ed != null and ed.visible

## 窓を見せる・しまう
func wake() -> void:
	act = ACT + FADE
func sleep() -> void:
	act = 0.0
	scr = 0.0
## 窓ぜんたいの濃さ
func alpha() -> float:
	return 1.0 if not bool(m.gs.get("chatfade", true)) else clampf(act / FADE, 0.0, 1.0)
func shown() -> bool:
	return alpha() > 0.08
## 1つの発言の濃さ。新しいものほど濃い
func _age_a(e: Dictionary) -> float:
	var s := float(Time.get_ticks_msec() - int(e["ms"])) / 1000.0
	return 0.0 if small else clampf(1.0 - (s - LIFE) / LFADE, 0.0, 1.0)

# ================================================= 書きこむ
## 文から、知らせの種類を見分ける
func classify(t: String) -> String:
	for q in [["warn", ["足りない", "ありません", "いっぱい", "できない", "使えない", "使えません", "まだ覚えて", "呼べない", "がない", "必要がある", "近づこう", "だけです", "断られ", "壊れ", "上げられない", "最大 ", "装備できない", "覚えられる", "で覚える", "開いていない", "まだ、登録", "まだ登録", "増やせない", "移動できない", "近づいて話し"]],
		["up", ["に上がった！", "習得", "技をすべて覚え", "振り分け"]],
		["ally", ["傭兵", "仲間に", "戦線", "やって来た", "去っていった", "みんなで冒険", "ホスト", "倒れた… 15秒"]],
		["item", ["拾った", "手に入れ", "受け取", "補充", "報酬", "落とした", "手渡し", "金貨 +"]],
		["skill", ["を発動", "を解除", " 発動", "ポーション", "武器セット"]],
		["luck", ["祠：", "癒しの泉が", "黄金の雨が降", "妖精", "落とし物", "宝が眠って", "財宝", "傷が癒えた", "褒美"]],
		["danger", ["呪", "鎖に", "襲", "現れた", "現れる", "蘇った", "撥ね", "近づいてくる", "離れろ", "眷属", "起き上が", "あなたは倒れた", "気配"]]]:
		for w in q[1]:
			if t.contains(w):
				return q[0]
	return "info"

func sys(t: String, k: String = "") -> void:
	if t.strip_edges() == "":
		return
	t = m.kt(t)
	var now := Time.get_ticks_msec()
	for i in range(log.size() - 1, maxi(-1, log.size() - 5), -1):
		if log[i]["c"] == "sys" and log[i]["t"] == t and now - int(log[i]["ms"]) < 4000:
			log[i]["ms"] = now
			return
	_push({"c": "sys", "k": k if k != "" else classify(t), "n": "", "u": "", "t": t})

func add(c: String, n: String, t: String, u: String, me: bool = false, to: String = "") -> void:
	if mute.has(u) and not me:
		return
	var s := ""
	for ch in t.left(120):
		if ch.unicode_at(0) >= 32:
			s += ch
	_push({"c": c, "k": "", "n": n.left(16), "u": u, "t": s, "me": me, "to": to})
	if not me:
		if c == "dm" and m.snd != null:
			m.snd.play("chime", -8.0)

func _push(e: Dictionary) -> void:
	var d := Time.get_time_dict_from_system()
	e["at"] = "%02d:%02d" % [d["hour"], d["minute"]]
	e["ms"] = Time.get_ticks_msec()
	log.append(e)
	if log.size() > MAXN:
		log.pop_front()
	if scr > 0.0 and _shows(e):
		scr += 1.0
	if tab != "all" and tab != e["c"]:
		unread[e["c"]] = true

func _shows(e: Dictionary) -> bool:
	return tab == "all" or e["c"] == tab

## しまっている間に、人からの発言が届いたか
var seen_ms := 0
func news() -> bool:
	if shown():
		seen_ms = Time.get_ticks_msec()
		return false
	for i in range(log.size() - 1, maxi(-1, log.size() - 30), -1):
		if log[i]["c"] != "sys" and not bool(log[i].get("me", false)):
			return int(log[i]["ms"]) > seen_ms
	return false

# ================================================= 送る
func _room() -> bool:
	return m.net != null and m.net.rid != "" and m.net.joined

func _in() -> bool:
	return m.cloud != null and m.cloud.logged_in()

func open_input() -> void:
	wake()
	kb_up = false
	if tab in ["w", "pt", "g", "dm"]:
		send = tab
	elif not _room() and send in ["pt", "g"]:
		send = "w"
	ed.visible = true
	ed.text = draft
	ed.placeholder_text = "ここに書いて「送る」を押す" if m.tab_on() else "ここに書いて Enter で送る"
	if m.tab_on():
		m.tch.reset()
		m.tch.menu = false
	_fit()
	ed.grab_focus()
	ed.caret_column = ed.text.length()
	m.hold_l = false
	m.hold_r = false
	m.moving = m.moving and m.auto_mode > 0

func close_input() -> void:
	if not typing():
		return
	draft = ed.text
	ed.release_focus()
	ed.visible = false
	DisplayServer.virtual_keyboard_hide()

# ---- タブレットの書きこみ画面：送り先・送る・閉じる
func _tp_r() -> Rect2:
	var v := cv.get_viewport_rect().size
	var w := minf(880.0, v.x - m.ph.inl - m.ph.inr - 24.0)
	return Rect2(m.ph.inl + (v.x - m.ph.inl - m.ph.inr - w) * 0.5, 6.0, w, 136.0)
func _tp_to(i: int) -> Rect2:
	var r := _tp_r()
	return Rect2(r.position.x + 12.0 + float(i) * 142.0, r.position.y + 10.0, 134.0, 50.0)
func _tp_x() -> Rect2:
	var r := _tp_r()
	return Rect2(r.end.x - 152.0, r.position.y + 10.0, 140.0, 50.0)
func _tp_ok() -> Rect2:
	var r := _tp_r()
	return Rect2(r.end.x - 152.0, r.position.y + 70.0, 140.0, 56.0)

## 書いている間の指。欄の外を押したら閉じる
func type_touch(ev: InputEvent) -> void:
	if not (ev is InputEventScreenTouch) or not ev.pressed:
		return
	var p: Vector2 = ev.position
	for i in 4:
		if _tp_to(i).grow(3.0).has_point(p):
			send = ["w", "pt", "g", "dm"][i]
			if tab != "all" and tab != "sys":
				tab = send
			return
	if _tp_ok().grow(4.0).has_point(p):
		_submit(ed.text)
	elif ed.get_rect().grow(4.0).has_point(p):
		_rekey()
	elif _tp_x().grow(4.0).has_point(p) or not _tp_r().has_point(p):
		close_input()

## 一度しまったキーボードを、もう一度出す
func _rekey() -> void:
	ed.release_focus()
	ed.grab_focus()
	kb_up = false

func _draw_type() -> void:
	if not typing() or not m.tab_on():
		return
	var f := ThemeDB.fallback_font
	var v := cv.get_viewport_rect().size
	cv.draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.45))
	var r := _tp_r()
	cv.draw_rect(r, Color(0.05, 0.035, 0.028, 0.98))
	cv.draw_rect(r, Color(0.62, 0.46, 0.24), false, 2.0)
	for i in 4:
		var k: String = ["w", "pt", "g", "dm"][i]
		var q := _tp_to(i)
		var c: Color = CC[k]
		var on := send == k
		cv.draw_rect(q, Color(c.r * 0.34, c.g * 0.34, c.b * 0.34) if on else Color(0.11, 0.085, 0.065))
		cv.draw_rect(q, c if on else Color(0.38, 0.3, 0.18), false, 3.0 if on else 1.5)
		_tx(cv, f, q.position + Vector2(maxf(4.0, (q.size.x - f.get_string_size(TAGN[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x) * 0.5), 33.0), TAGN[k], 22, c if on else Color(0.74, 0.68, 0.56), q.size.x - 6.0)
	for b in [[_tp_x(), "✕ 閉じる", Color(0.42, 0.10, 0.07)], [_tp_ok(), "送る", Color(0.16, 0.34, 0.13)]]:
		cv.draw_rect(b[0], b[2])
		cv.draw_rect(b[0], Color(0.8, 0.62, 0.32), false, 2.0)
		cv.draw_string(f, Vector2(b[0].position.x, b[0].get_center().y + 9.0), b[1], HORIZONTAL_ALIGNMENT_CENTER, b[0].size.x, 25, Color(1.0, 0.94, 0.8))
	var hint := "送り先：ワールド（遊んでいる全員）"
	match send:
		"pt": hint = "送り先：PT（同じ部屋の仲間）"
		"g": hint = "送り先：一般（近くにいる人）"
		"dm": hint = ("送り先：%s さんだけ" % dm["n"]) if not dm.is_empty() else "送り先の人が、まだ決まっていません（会話の名前を押すと選べます）"
	cv.draw_rect(Rect2(r.position.x, r.end.y, r.size.x, 40.0), Color(0.03, 0.022, 0.018, 0.92))
	_tx(cv, f, Vector2(r.position.x + 12.0, r.end.y + 28.0), hint + "　　外側を押すと閉じます", 20, Color(0.95, 0.88, 0.7), r.size.x - 20.0)

func _ed_in(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch and ev.pressed:
		_rekey.call_deferred()
		return
	if ev is InputEventKey and ev.pressed:
		if ev.keycode == KEY_ESCAPE:
			close_input()
			ed.accept_event()
		elif ev.keycode == KEY_TAB:
			cycle()
			ed.accept_event()

## 送り先を次へ
func cycle() -> void:
	var l := ["w", "pt", "g", "dm"]
	send = l[(l.find(send) + 1) % 4]
	if tab != "all" and tab != "sys":
		_tab(send)
	_fit()

func _submit(t0: String) -> void:
	var t := t0.strip_edges().left(100)
	close_input()
	draft = ""
	wake()
	if t == "":
		return
	if not _in():
		sys("会話するには、メニューの「クラウド・みんなで」からログインしてください", "warn")
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - last_send < 1.2:
		sys("続けて送れません。少し待ってください", "warn")
		return
	last_send = now
	var u: String = m.cloud.uid
	var pn: String = m.net.pn
	match send:
		"pt", "g":
			if not _room():
				sys("いまは一人で冒険中です。「みんなで遊ぶ」の部屋に入ると話せます", "warn")
				return
			if send == "pt":
				m.net.say(t)
			else:
				m.net.say(t, true)
		"w":
			if _off():
				return
			_go(HTTPClient.METHOD_POST, "chat/w", {"n": pn, "t": t, "u": u, "at": {".sv": "timestamp"}}, func(code, _d):
				if code != 200:
					_ng(code)
				else:
					t_w = 0.0)
		"dm":
			if dm.is_empty():
				sys("直接話す相手を選んでください（会話に出ている名前を押すと選べます）", "warn")
				return
			if _off():
				return
			var to: Dictionary = dm.duplicate()
			_go(HTTPClient.METHOD_POST, "chat/dm/" + String(to["u"]), {"n": pn, "t": t, "u": u, "at": {".sv": "timestamp"}}, func(code, _d):
				if code != 200:
					_ng(code)
				else:
					add("dm", pn, t, u, true, String(to["n"])))

func _off() -> bool:
	if bad_w:
		sys("ワールドと直接は、サーバーの設定がまだなので使えません", "warn")
	return bad_w

func _ng(code: int) -> void:
	if code in [401, 403]:
		bad_w = true
		_off()
	else:
		sys("送れませんでした。通信を確かめてください", "warn")

# ================================================= サーバー（ワールド・直接）
func _go(method: int, path: String, data, cb, q: String = "") -> void:
	if pipe == null:
		pipe = m.net._pipe()
	pipe.add(method, "/" + path + ".json" + m.net._auth() + q, JSON.stringify(data) if data != null else "", cb)

func _net(dt: float) -> void:
	if m.net == null or not _in() or m.title_open or m.testing and OS.get_environment("FSDB") == "":
		return
	if pipe != null:
		pipe.poll(dt)
	if bad_w:
		return
	t_w -= dt
	t_d -= dt
	if t_w <= 0.0 and not wait_w:
		t_w = 6.0
		wait_w = true
		var first := kid == ""
		_go(HTTPClient.METHOD_GET, "chat/w", null, _got_w.bind(first), "&orderBy=%22%24key%22" + ("&limitToLast=20" if first else "&startAfter=%22" + kid + "%22&limitToFirst=40"))
	if t_d <= 0.0 and not wait_d:
		t_d = 9.0
		wait_d = true
		_go(HTTPClient.METHOD_GET, "chat/dm/" + String(m.cloud.uid), null, _got_d)

func _deny(code: int) -> void:
	# 鍵の期限切れも同じ番号なので、取り直してからもう一度だけ試す
	if code in [401, 403]:
		if warned.has("k"):
			bad_w = true
		else:
			warned["k"] = true
			await m.net._fresh()
			t_w = 2.0
			t_d = 3.0

func _got_w(code: int, d, first: bool) -> void:
	wait_w = false
	if code != 200:
		_deny(code)
		return
	warned.erase("k")
	if not (d is Dictionary):
		if first:
			kid = "-"
		return
	var ks: Array = d.keys()
	ks.sort()
	var now := Time.get_unix_time_from_system() * 1000.0
	for k in ks:
		kid = maxs(kid, String(k))
		var e = d[k]
		if not (e is Dictionary):
			continue
		var old: bool = now - float(e.get("at", now)) > 86400000.0
		if old:
			_go(HTTPClient.METHOD_DELETE, "chat/w/" + String(k), null, null)      # 1日たった会話は片づける
			continue
		add("w", String(e.get("n", "？")), String(e.get("t", "")), String(e.get("u", "")), String(e.get("u", "")) == m.cloud.uid)

func maxs(a: String, b: String) -> String:
	return b if b > a else a

var got := {}      # 受けとった直接の会話（二度出さない）
func _got_d(code: int, d) -> void:
	wait_d = false
	if code != 200:
		_deny(code)
		return
	if not (d is Dictionary):
		return
	var ks: Array = d.keys()
	ks.sort()
	for k in ks:
		var e = d[k]
		if e is Dictionary and not got.has(k):
			got[k] = true
			add("dm", String(e.get("n", "？")), String(e.get("t", "")), String(e.get("u", "")))
			if dm.is_empty():
				dm = {"u": String(e.get("u", "")), "n": String(e.get("n", "？"))}
		_go(HTTPClient.METHOD_DELETE, "chat/dm/%s/%s" % [m.cloud.uid, k], null, null)      # 読んだら、サーバーから消す

## 部屋の会話が届いた
func room_msg(c: Dictionary) -> void:
	var u := String(c.get("u", ""))
	var me: bool = m.cloud != null and u == m.cloud.uid
	var g: bool = String(c.get("c", "")) == "g"
	if g and not me and m.net.rem.has(u) and Vector2(m.net.rem[u]["p"]).distance_to(m.ppos) > NEAR:
		return
	add("g" if g else "pt", String(c.get("n", "？")), String(c.get("t", "")), u, me)

# ================================================= 毎フレーム
func _process(dt: float) -> void:
	if m == null:
		return
	_net(minf(dt, 0.25))
	if typing():
		act = maxf(act, ACT)
		# 画面のキーボードだけ先にしまわれたら、何も書いていないときは欄も閉じる
		var kb := DisplayServer.virtual_keyboard_get_height() > 0
		var gone := kb_up and not kb and ed.text == ""
		kb_up = kb_up or kb
		if gone or m.title_open or m._ui_blocks() or m.coach_t >= 0.0 or (m.cloud != null and m.cloud.is_open()):
			close_input()
		else:
			_fit()
	elif grip:
		act = maxf(act, ACT)
	else:
		act = maxf(0.0, act - dt)
		if not m.tab_on() and m.hover_pos.x > -900.0 and not m._ui_blocks():
			# PC：窓の所でマウスを止めると、全体が見える
			hov_t = hov_t + dt if rect().has_point(m.hover_pos) and not m.hold_l and not m._panel_at(m.hover_pos) else 0.0
			if hov_t > 0.5 or (hov_t > 0.0 and act > 0.0):
				act = maxf(act, FADE + 1.0)
	if m.title_open:
		big_q.clear()
		big = {}
	elif big.is_empty():
		if not big_q.is_empty():
			big = big_q.pop_front()
			big["t"] = 0.0
	elif not _covered():
		big["t"] = float(big["t"]) + dt
		if float(big["t"]) > float(big["s"]) or (not big_q.is_empty() and float(big["t"]) > 2.4 and float(big["t"]) < float(big["s"]) - 0.5):
			big["t"] = maxf(float(big["t"]), float(big["s"]) - 0.5)
			if float(big["t"]) > float(big["s"]):
				big = {}
	cv.visible = not m.title_open and not m._ui_blocks() and m.coach_t < 0.0
	cv.queue_redraw()

# ================================================= 場所
func rect() -> Rect2:
	var vs := cv.get_viewport_rect().size
	if m.tab_on():
		var y0: float = m.tch.chat_y()
		var z: Vector2 = sz["t"]
		return Rect2(10.0 + m.ph.inl, y0, clampf(z.x, 290.0, maxf(290.0, vs.x * 0.62)), clampf(z.y, 120.0, maxf(120.0, vs.y - 30.0 - y0)))
	var y1 := vs.y - 202.0
	var z2: Vector2 = sz["p"]
	var mx := maxf(26.0, y1 - m.menu_panel().end.y - 20.0) if m.menu_open else y1 - 90.0
	var hh := minf(clampf(z2.y, 90.0, 900.0), mx)
	return Rect2(12.0, y1 - hh, clampf(z2.x, 300.0, maxf(300.0, vs.x * 0.6)), hh)

## 広さを変えるつまみ（タブレットは右下、PCは右上の角）
func grip_r() -> Rect2:
	var r := rect()
	if m.tab_on():
		return Rect2(r.end - Vector2(22, 22), Vector2(52, 52))
	return Rect2(r.end.x - 8.0, r.position.y - 12.0, 24.0, 24.0)

func grip_to(p: Vector2) -> void:
	var r := rect()
	if m.tab_on():
		sz["t"] = Vector2(clampf(p.x - r.position.x, 290.0, 1400.0), clampf(p.y - r.position.y, 120.0, 1000.0))
	else:
		sz["p"] = Vector2(clampf(p.x - r.position.x, 300.0, 1400.0), clampf(r.end.y - p.y, 90.0, 900.0))

func grip_end() -> void:
	if grip:
		grip = false
		# 画面より大きくつまんだ分は、覚えない
		sz["t" if m.tab_on() else "p"] = rect().size
		_keep()

func hit(p: Vector2) -> bool:
	return not m.title_open and ((shown() and (rect().has_point(p) or grip_r().has_point(p))) or (typing() and ed.get_rect().has_point(p)))

func _hh() -> float:
	return 34.0 if m.tab_on() else 26.0

const TW := [3.4, 4.4, 4.4, 2.4, 2.6, 2.6]      # 見出しの文字数に合わせた幅
func _tab_r(i: int) -> Rect2:
	var r := rect()
	var u := (r.size.x - 3.0 * _hh()) / 19.8
	var x := r.position.x
	for k in i:
		x += float(TW[k]) * u
	return Rect2(x, r.position.y, float(TW[i]) * u, _hh())

func _btn_r(i: int) -> Rect2:       # 0=濃さ 1=大きさ 2=たたむ
	var r := rect()
	return Rect2(r.end.x - float(3 - i) * _hh(), r.position.y, _hh(), _hh())

func _in_r() -> Rect2:
	var r := rect()
	var h := _hh()
	return Rect2(r.position.x, r.end.y - h, r.size.x, h)

func _fit() -> void:
	var r := _in_r()
	var t: bool = m.tab_on()
	var w := 96.0 if t else 78.0
	ed.add_theme_font_size_override("font_size", 19 if t else 14)
	ed.position = r.position + Vector2(w, -4.0)
	ed.size = Vector2(maxf(r.size.x - w, 200.0), r.size.y + 6.0)
	if t:
		# 画面のキーボードに隠れないよう、いちばん上に置く
		var q := _tp_r()
		ed.position = q.position + Vector2(12.0, 70.0)
		ed.size = Vector2(q.size.x - 176.0, 56.0)
		ed.add_theme_font_size_override("font_size", 24)

func _tab(k: String) -> void:
	tab = k
	scr = 0.0
	unread.erase(k)
	if k == "all":
		unread.clear()
	if k in ["w", "pt", "g", "dm"]:
		send = k

# ================================================= 押す・回す
func click(p: Vector2) -> bool:
	if not hit(p):
		if typing():
			close_input()
		return false
	wake()
	if grip_r().has_point(p):
		grip = true
		return true
	for i in 3:
		if _btn_r(i).has_point(p):
			if i == 0:
				var a: float = float(m.gs.get("chatop", 0.5)) + 0.2
				m.gs["chatop"] = 0.1 if a > 1.0 else snappedf(a, 0.1)
				m._gs_save()
			elif i == 1:
				small = not small
				_keep()
				m.say("新しい知らせを、自動で表示%s" % ("しない" if small else "する"))
			else:
				close_input()
				sleep()
			return true
	for i in 6:
		if _tab_r(i).has_point(p):
			_tab(TABS[i][0])
			return true
	var ir := _in_r()
	if ir.has_point(p):
		if p.x < ir.position.x + 78.0 * (1.23 if m.tab_on() else 1.0):
			cycle()
		if not typing():
			open_input()
		return true
	for l in lines:
		if Rect2(l[0]).has_point(p):
			var e: Dictionary = l[1]
			if e["c"] != "sys" and not bool(e.get("me", false)) and e["u"] != "":
				if tab == "dm" and dm.get("u", "") == e["u"] and Vector2(p).x > rect().end.x - 90.0:
					mute[e["u"]] = e["n"]
					_keep()
					sys("%s さんの発言を、表示しないようにした" % e["n"], "info")
					dm = {}
				else:
					dm = {"u": e["u"], "n": e["n"]}
					send = "dm"
					_tab("dm")
					sys("直接話す相手：%s" % e["n"], "info")
			return true
	return true

func wheel(p: Vector2, d: float) -> bool:
	if not hit(p):
		return false
	wake()
	scr = maxf(0.0, scr + d)
	return true

# ================================================= 描く（HUD から呼ばれる）
func draw(h: Control, vs: Vector2, f: Font) -> void:
	var r := rect()
	var t: bool = m.tab_on()
	var ga := alpha()
	var on_w := shown()
	var op: float = clampf(float(m.gs.get("chatop", 0.5)), 0.0, 1.0) * ga
	var fs := 17 if t else 13
	var hh := _hh()
	hv = m.hover_pos
	if on_w:
		h.draw_rect(r, Color(0.02, 0.016, 0.014, op))
		h.draw_rect(Rect2(r.position, Vector2(r.size.x, hh)), Color(0.09, 0.065, 0.045, minf(1.0, op + 0.25) * ga))
		var tfs := mini(fs, int((r.size.x - 3.0 * hh) / 19.8))
		for i in 6:
			var q := _tab_r(i)
			var k: String = TABS[i][0]
			var on := tab == k
			if on:
				h.draw_rect(q, Color(0.36, 0.23, 0.09, 0.92 * ga))
				h.draw_rect(Rect2(q.position.x, q.end.y - 2.0, q.size.x, 2.0), Color(1.0, 0.80, 0.42, ga))
			elif q.has_point(hv):
				h.draw_rect(q, Color(0.24, 0.16, 0.08, 0.8 * ga))
			h.draw_string_outline(f, Vector2(q.position.x, q.get_center().y + float(tfs) * 0.36), TABS[i][1], HORIZONTAL_ALIGNMENT_CENTER, q.size.x, tfs, 3, Color(0, 0, 0, 0.8 * ga))
			h.draw_string(f, Vector2(q.position.x, q.get_center().y + float(tfs) * 0.36), TABS[i][1], HORIZONTAL_ALIGNMENT_CENTER, q.size.x, tfs, Color(1.0, 0.92, 0.72, ga) if on else Color(0.74, 0.68, 0.56, ga))
			if unread.has(k) and not on:
				h.draw_circle(Vector2(q.end.x - 6.0, q.position.y + 6.0), 3.5, Color(1.0, 0.35, 0.25, ga))
		for i in 3:
			var b := _btn_r(i)
			var c := b.get_center()
			var cc := Color(1.0, 0.9, 0.65, ga) if b.has_point(hv) else Color(0.78, 0.66, 0.44, ga)
			var u := hh * 0.22
			if i == 0:          # 半分ぬった丸＝濃さ
				h.draw_arc(c, u * 1.2, 0.0, TAU, 20, cc, 1.6, true)
				var pts := PackedVector2Array()
				for a in 11:
					pts.append(c + Vector2.from_angle(PI * 0.5 + PI * float(a) / 10.0) * u * 1.2)
				h.draw_colored_polygon(pts, cc)
			elif i == 1:        # 目の形＝新しい知らせを自動で出すか
				h.draw_arc(c + Vector2(0, u * 0.9), u * 1.7, PI * 1.2, PI * 1.8, 12, cc, 1.8, true)
				h.draw_arc(c - Vector2(0, u * 0.9), u * 1.7, PI * 0.2, PI * 0.8, 12, cc, 1.8, true)
				h.draw_circle(c, u * 0.5, cc)
				if small:
					h.draw_line(c + Vector2(-u, u) * 1.2, c + Vector2(u, -u) * 1.2, Color(1.0, 0.4, 0.3, ga), 2.4, true)
			else:               # ×＝しまう
				h.draw_line(c - Vector2(u, u), c + Vector2(u, u), cc, 2.2, true)
				h.draw_line(c + Vector2(-u, u), c + Vector2(u, -u), cc, 2.2, true)
		m.skin.rim(h, r, 17.0 if t else 15.0, minf(1.0, 0.5 + op) * ga)
	lines.clear()
	# 進行中のできごと：どの項目を見ていても、いちばん上に出しておく
	var y0 := r.position.y + hh + 3.0
	var pins: Array = m.evc.pins()
	for p in pins:
		var ph := float(fs) * 2.0 + 13.0
		var col: Color = KD["luck"][1] if p["good"] else KD["danger"][1]
		h.draw_rect(Rect2(r.position.x + 3.0, y0, r.size.x - 6.0, ph), Color(col.r * 0.20, col.g * 0.12, col.b * 0.10, maxf(0.55, op)))
		h.draw_rect(Rect2(r.position.x + 3.0, y0, 4.0, ph), col)
		_tx(h, f, Vector2(r.position.x + 13.0, y0 + float(fs) + 1.0), "%s%s" % [p["t"], ""], fs + 1, col, r.size.x - 24.0)
		_tx(h, f, Vector2(r.position.x + 13.0, y0 + float(fs) * 2.0 + 5.0), p["how"], fs, Color(1.0, 0.96, 0.88), r.size.x - 24.0)
		if float(p["k"]) >= 0.0:
			h.draw_rect(Rect2(r.position.x + 7.0, y0 + ph - 3.0, (r.size.x - 10.0) * float(p["k"]), 3.0), col)
		y0 += ph + 3.0
	var ir := _in_r()
	if not on_w:
		scr = 0.0
	var y := ir.position.y - 5.0
	var lh := float(fs) + 5.0
	var skip := int(scr)
	var w := r.size.x - 14.0
	var n := 0
	var tot := 0
	for i in range(log.size() - 1, -1, -1):
		var e: Dictionary = log[i]
		if not _shows(e):
			continue
		tot += 1
		if tot <= skip:
			continue
		var la := maxf(ga, _age_a(e))
		if la < 0.03:
			break            # ここから先は、もっと古い
		var pre := ""
		var pc := Color.WHITE
		var bc := Color.WHITE
		if e["c"] == "sys":
			var kd: Array = KD.get(e["k"], KD["info"])
			pre = "［%s］" % kd[0]
			pc = kd[1]
			bc = (kd[1] as Color).lerp(Color(1.0, 0.97, 0.92), 0.35)
		else:
			pc = CC[e["c"]]
			bc = pc.lerp(Color.WHITE, 0.45)
			pre = "［%s］%s：" % [TAGN[e["c"]], e["n"] if String(e.get("to", "")) == "" else "→ " + String(e["to"])]
		var full := pre + String(e["t"])
		var wr: Array = _wrap(f, full, w, fs)
		var hgt := lh * float(wr.size())
		if y - hgt < y0 - 2.0:
			break
		pc.a = la
		bc.a = la
		var box := Rect2(r.position.x + 2.0, y - hgt, r.size.x - 4.0, hgt)
		if ga < 1.0:
			h.draw_rect(box, Color(0.02, 0.016, 0.014, 0.42 * la * (1.0 - ga)))
		if on_w and e["c"] != "sys" and box.has_point(hv):
			h.draw_rect(box, Color(1, 1, 1, 0.08))
		lines.append([box, e])
		var fresh := clampf(1.0 - float(Time.get_ticks_msec() - int(e["ms"])) / 1200.0, 0.0, 1.0)
		if fresh > 0.0:
			h.draw_rect(box, Color(pc.r, pc.g, pc.b, 0.22 * fresh))
		for q in wr.size():
			var pos := Vector2(r.position.x + 7.0, y - hgt + lh * float(q) + float(fs))
			_tx(h, f, pos, wr[q], fs, bc, -1.0)
			if q == 0:
				_tx(h, f, pos, pre.left(String(wr[0]).length()), fs, pc, -1.0, false)
		if tab == "dm" and not bool(e.get("me", false)) and dm.get("u", "") == e["u"] and box.has_point(hv):
			_tx(h, f, Vector2(r.end.x - 84.0, y - 4.0), "非表示にする", fs - 1, Color(1.0, 0.6, 0.5), 80.0)
		y -= hgt + 1.0
		n += 1
	if not on_w:
		return
	if n == 0 and pins.is_empty():
		var g: String = {"w": "ワールド：遊んでいる全員に届きます", "pt": "PT：同じ部屋の仲間に届きます", "g": "一般：同じ部屋の、近くにいる人に届きます", "dm": "直接：名前を押すと、その人だけと話せます"}.get(tab, "")
		if g != "" and not _in():
			g = "ログインすると、ほかの人と話せます"
		_tx(h, f, Vector2(r.position.x + 9.0, y0 + float(fs) + 6.0), g, fs, Color(0.72, 0.68, 0.60, ga), w)
	if skip > 0:
		scr = minf(scr, float(maxi(0, tot - 1)))
		_tx(h, f, Vector2(r.end.x - 118.0, ir.position.y - 6.0), "▼ 新しい知らせへ", fs - 1, Color(1.0, 0.82, 0.45, ga), 114.0)
	# 入力の欄
	h.draw_rect(ir, Color(0.05, 0.04, 0.03, minf(1.0, op + 0.2) * ga))
	var sw := 96.0 if t else 78.0
	var sc: Color = CC[send]
	h.draw_rect(Rect2(ir.position, Vector2(sw - 3.0, ir.size.y)), Color(sc.r * 0.28, sc.g * 0.28, sc.b * 0.28, 0.92 * ga))
	sc.a = ga
	h.draw_string(f, Vector2(ir.position.x, ir.get_center().y + float(fs) * 0.36), TAGN[send], HORIZONTAL_ALIGNMENT_CENTER, sw - 3.0, fs, sc)
	if not typing() or t:
		var hint := "押すと書けます" if t else "Enter で書く（Tab で送り先を変更）"
		if send == "dm":
			hint = ("→ %s さんへ" % dm["n"]) if not dm.is_empty() else "名前を押して相手を選ぶ"
		_tx(h, f, Vector2(ir.position.x + sw + 5.0, ir.get_center().y + float(fs) * 0.36), hint, fs, Color(0.66, 0.60, 0.50, ga), ir.size.x - sw - 10.0)
	# 角のつまみ
	var gr := grip_r()
	var gc := Color(1.0, 0.85, 0.5, ga) if grip or gr.has_point(hv) else Color(0.85, 0.68, 0.38, ga)
	if t:
		var e0 := r.end + Vector2(8, 8)
		h.draw_colored_polygon(PackedVector2Array([e0, e0 - Vector2(34, 0), e0 - Vector2(0, 34)]), Color(0.10, 0.07, 0.05, 0.95 * ga))
		for q in 3:
			h.draw_line(e0 - Vector2(8.0 + 11.0 * q, 2), e0 - Vector2(2, 8.0 + 11.0 * q), gc, 2.6, true)
	else:
		var e1 := Vector2(r.end.x + 3.0, r.position.y - 3.0)
		for q in 2:
			h.draw_line(e1 + Vector2(-5.0 - 6.0 * q, 0), e1 + Vector2(0, 5.0 + 6.0 * q), gc, 2.0, true)

func _tx(h: Control, f: Font, p: Vector2, t: String, fs: int, c: Color, w: float, ol: bool = true) -> void:
	var z := fs
	if w > 0.0:
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
		if tw > w:
			z = maxi(int(float(fs) * 0.72), int(float(fs) * w / tw))
	if ol:
		h.draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, w, z, 4, Color(0, 0, 0, 0.88 * c.a))
	h.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, w, z, c)

var wc := {}
## 幅に合わせて折り返す（同じ文は覚えておく）
func _wrap(f: Font, t: String, w: float, fs: int) -> Array:
	var k := "%s|%d|%d" % [t, int(w), fs]
	if wc.has(k):
		return wc[k]
	if wc.size() > 600:
		wc.clear()
	var o: Array = []
	var cur := ""
	var cw := 0.0
	for ch in t:
		var x := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if cw + x > w and cur != "":
			o.append(cur)
			cur = "　"
			cw = f.get_string_size("　", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		cur += ch
		cw += x
	o.append(cur)
	wc[k] = o
	return o

# ================================================= 大事なできごと：上部の豪華な窓
func major(title: String, sub: String = "", foot: String = "", red: bool = false, sec: float = 5.0) -> void:
	if m.title_open:
		return
	for q in [big] + big_q:
		if q.get("a", "") == title:
			return
	big_q.append({"a": title, "b": sub, "c": foot, "red": red, "s": sec})
	if big_q.size() > 4:
		big_q.pop_front()

func _img(k: String) -> Texture2D:
	if not tx.has(k):
		var p := "res://assets/hud/%s.webp" % k
		tx[k] = load(p) if ResourceLoader.exists(p) else null
	return tx[k]

## 全画面の画面（ログイン・メニューなど）を開いている間は、窓を待たせる
func _covered() -> bool:
	return m.coach_t >= 0.0 or (m.cloud != null and m.cloud.panel != null and m.cloud.panel.visible) or m.shared_ui() or (m.tab_on() and m.ph.active()) or m.pause_open or m.help_open or (m.story != null and m.story.visible)

func _draw_big() -> void:
	if big.is_empty() or _covered():
		return
	var vs := cv.get_viewport_rect().size
	var f := ThemeDB.fallback_font
	var t: float = big["t"]
	var s: float = big["s"]
	var a := clampf(minf(t / 0.35, (s - t) / 0.5), 0.0, 1.0)
	var op := 1.0 - pow(1.0 - clampf(t / 0.45, 0.0, 1.0), 3.0)
	var red: bool = big["red"]
	var w := minf(700.0, vs.x * 0.62)
	var k := w / 1360.0
	var o := Vector2((vs.x - w) * 0.5, 100.0 - 24.0 * (1.0 - op))
	if m.tab_on():         # タブレットは、左の状態と右の地図のあいだに出して、ボタンを隠さない
		var l0: float = 400.0 + m.ph.inl
		var r0: float = vs.x - 252.0 - m.ph.inr
		w = clampf(r0 - l0, 420.0, 700.0)
		k = w / 1360.0
		o = Vector2((l0 + r0 - w) * 0.5, 2.0 - 24.0 * (1.0 - op))
	var c := o + Vector2(680.0, 230.0) * k
	# 開くように広がる下地
	var bw := 1170.0 * k * op
	var bh := 190.0 * k
	var c1 := Color(0.16, 0.02, 0.015, 0.90 * a) if red else Color(0.085, 0.055, 0.025, 0.90 * a)
	var c2 := Color(0.03, 0.005, 0.005, 0.72 * a) if red else Color(0.02, 0.014, 0.010, 0.72 * a)
	var x0 := c.x - bw * 0.5
	cv.draw_polygon(PackedVector2Array([Vector2(x0, c.y - bh * 0.5), Vector2(c.x, c.y - bh * 0.5), Vector2(c.x, c.y + bh * 0.5), Vector2(x0, c.y + bh * 0.5)]), PackedColorArray([c2, c1, c1, c2]))
	cv.draw_polygon(PackedVector2Array([Vector2(c.x, c.y - bh * 0.5), Vector2(c.x + bw * 0.5, c.y - bh * 0.5), Vector2(c.x + bw * 0.5, c.y + bh * 0.5), Vector2(c.x, c.y + bh * 0.5)]), PackedColorArray([c1, c2, c2, c1]))
	# 光の筋が1回横切る
	var u := (t - 0.35) / 0.9
	if u > 0.0 and u < 1.0:
		var gx := x0 + bw * u
		var gc := Color(1.0, 0.45, 0.3, 0.30 * a) if red else Color(1.0, 0.85, 0.5, 0.30 * a)
		var g0 := Color(gc.r, gc.g, gc.b, 0.0)
		cv.draw_polygon(PackedVector2Array([Vector2(maxf(x0, gx - 60.0), c.y - bh * 0.5), Vector2(gx, c.y - bh * 0.5), Vector2(gx, c.y + bh * 0.5), Vector2(maxf(x0, gx - 60.0), c.y + bh * 0.5)]), PackedColorArray([g0, gc, gc, g0]))
	var im := _img("big_red" if red else "big_gold")
	if im != null:
		cv.draw_texture_rect(im, Rect2(c.x - w * 0.5 * lerpf(0.82, 1.0, op), o.y, w * lerpf(0.82, 1.0, op), 460.0 * k), false, Color(1, 1, 1, a))
	var rows: Array = [[String(big["a"]), 30, Color(1.0, 0.55, 0.42) if red else Color(1.0, 0.84, 0.46)]]
	if String(big["b"]) != "":
		rows.append([String(big["b"]), 17, Color(0.98, 0.93, 0.84)])
	if String(big["c"]) != "":
		rows.append([String(big["c"]), 15, Color(0.66, 0.86, 1.0) if not red else Color(1.0, 0.80, 0.62)])
	var tot := 0.0
	for r in rows:
		tot += float(r[1]) * 1.32
	var y := c.y - tot * 0.5
	var mw := 1090.0 * k
	for r in rows:
		var z: int = r[1]
		var tw := f.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
		if tw > mw:
			z = maxi(11, int(float(z) * mw / tw))
		y += float(r[1]) * 1.06
		var col: Color = r[2]
		col.a = a * clampf((t - 0.15) / 0.3, 0.0, 1.0)
		cv.draw_string_outline(f, Vector2(c.x - mw * 0.5, y), r[0], HORIZONTAL_ALIGNMENT_CENTER, mw, z, 7, Color(0, 0, 0, 0.9 * col.a))
		cv.draw_string(f, Vector2(c.x - mw * 0.5, y), r[0], HORIZONTAL_ALIGNMENT_CENTER, mw, z, col)
		y += float(r[1]) * 0.26
