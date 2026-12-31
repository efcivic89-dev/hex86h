extends Node
## クラウドセーブ（Firebase REST）。PC版とスマホ版のGodotで同じセーブを共有する。
## ブラウザ版と同じFirebaseプロジェクト・同じアカウント（メール/パスワード）でログインできる。
## 保存先: players/<uid>/godot  = {t: 保存時刻(秒), d: セーブ文字列}

const API_KEY := "AIzaSyC7uKR1w9fTmBIe2H1vJf1Xs_eB4-BUf6Q"
const DB := "https://fallen-sanctuary-default-rtdb.asia-southeast1.firebasedatabase.app"
const INV := "FS-2UU6HHGJ"
const CFG := "user://cloud.cfg"

var main
var uid := ""
var token := ""
var refresh_tok := ""
var email := ""
var status := "未ログイン"
var pend := {}              # 送る予定のセーブ
var last_push := 0.0
var busy := false
const GLogin = preload("res://glogin.gd")
var gl = null              # Googleログインの受付（待っている間だけ）
var choice := {}           # どちらのセーブを使うか選んでもらう間、クラウド側のセーブ
var layer: CanvasLayer
var panel: Control
var body: VBoxContainer
var scroll: ScrollContainer
var page := "main"
var le_mail: LineEdit
var le_pw: LineEdit
var le_code: LineEdit
var lb_status: Label

func logged_in() -> bool:
	return uid != "" and token != ""

func is_open() -> bool:
	return panel != null and panel.visible

# ---------- 通信 ----------
func _req(url: String, method: int, body: String = "", ctype: String = "application/json") -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 15.0
	add_child(h)
	var err := h.request(url, ["Content-Type: " + ctype], method, body)
	if err != OK:
		h.queue_free()
		return {"code": -1, "data": null}
	var r: Array = await h.request_completed
	h.queue_free()
	var txt: String = (r[3] as PackedByteArray).get_string_from_utf8()
	var data = JSON.parse_string(txt) if txt != "" else null
	return {"code": int(r[1]), "data": data}

func _err_text(res: Dictionary) -> String:
	if int(res["code"]) <= 0:
		return "通信に失敗しました（ネットワークを確認）"
	var d = res["data"]
	var m := ""
	if d is Dictionary and d.has("error"):
		var e = d["error"]
		m = str(e["message"]) if e is Dictionary and e.has("message") else str(e)
	var map := {
		"EMAIL_NOT_FOUND": "メールアドレスかパスワードが違います", "INVALID_PASSWORD": "メールアドレスかパスワードが違います",
		"INVALID_LOGIN_CREDENTIALS": "メールアドレスかパスワードが違います", "EMAIL_EXISTS": "このメールは登録済みです（ログインしてください）",
		"INVALID_EMAIL": "メールアドレスの形式が正しくありません", "MISSING_PASSWORD": "パスワードを入力してください",
		"TOO_MANY_ATTEMPTS_TRY_LATER": "試行回数が多すぎます。しばらく待ってください", "OPERATION_NOT_ALLOWED": "この方式のログインは許可されていません"
	}
	for k in map:
		if m.begins_with(k):
			return map[k]
	if m.begins_with("WEAK_PASSWORD"):
		return "パスワードは6文字以上にしてください"
	if m.to_lower().contains("permission"):
		return "保存が拒否されました（Firebaseの規則）"
	return "エラー: " + (m if m != "" else str(res["code"]))

# ---------- ログイン ----------
func is_guest() -> bool:
	return email == GUEST

const GUEST := "ゲスト"
func sign_in(mail: String, pw: String, signup: bool, guest: bool = false) -> bool:
	if busy:
		return false
	busy = true
	_set_status("通信中…")
	if mail == "" and not guest:
		busy = false
		_set_status("メールアドレスとパスワードを入力してください")
		return false
	var up := signup and logged_in() and is_guest()      # ゲストのデータを引きついで登録
	var ep := "accounts:update" if up else "accounts:signUp" if signup else "accounts:signInWithPassword"
	var res := await _req("https://identitytoolkit.googleapis.com/v1/%s?key=%s" % [ep, API_KEY], HTTPClient.METHOD_POST,
		JSON.stringify({"returnSecureToken": true} if guest else ({"idToken": token, "email": mail, "password": pw, "returnSecureToken": true} if up else {"email": mail, "password": pw, "returnSecureToken": true})))
	if int(res["code"]) != 200:
		busy = false
		_set_status(_err_text(res))
		return false
	var d: Dictionary = res["data"]
	uid = str(d["localId"])
	token = str(d.get("idToken", token))
	refresh_tok = str(d.get("refreshToken", refresh_tok))
	email = GUEST if guest else mail
	await _after_login(true)
	busy = false
	page = "main"
	_build()
	return true

## Googleでログイン：ブラウザを開き、結果を待つ
func google_login() -> void:
	if busy:
		return
	_gl_close()
	gl = GLogin.new()
	if not gl.start(API_KEY):
		gl = null
		_set_status("ログインの準備ができませんでした。ゲームを起動し直してください")
		return
	_gl_save(true)
	page = "wait"
	_set_status("ブラウザでGoogleログインを済ませて、この画面に戻ってください")
	_build()
	if OS.shell_open(gl.url()) != OK:
		_gl_close()
		page = "main"
		_set_status("ブラウザを開けませんでした")
		_build()

## 待っている間にゲームが閉じられても、開き直せば続きから受け取れるように控えておく
func _gl_save(on: bool) -> void:
	var cf := ConfigFile.new()
	cf.load(CFG)
	cf.set_value("g", "port", gl.port if on else 0)
	cf.set_value("g", "state", gl.state if on else "")
	cf.set_value("g", "t", int(Time.get_unix_time_from_system()) if on else 0)
	cf.save(CFG)

func _gl_close() -> void:
	if gl != null:
		gl.close()
		_gl_save(false)
		gl = null

func _gl_resume() -> void:
	var cf := ConfigFile.new()
	if cf.load(CFG) != OK:
		return
	var p := int(cf.get_value("g", "port", 0))
	if p <= 0 or Time.get_unix_time_from_system() - float(cf.get_value("g", "t", 0)) > 600.0:
		return
	gl = GLogin.new()
	if not gl.start(API_KEY, p, String(cf.get_value("g", "state", ""))):
		gl = null

func _gl_poll() -> void:
	if gl == null or busy:
		return
	var g: Dictionary = gl.take()
	if g.is_empty():
		if gl.expired():
			_gl_close()
			page = "main"
			_set_status("時間切れです。もう一度「Googleでログイン」を押してください")
			_build()
		return
	_gl_close()
	busy = true
	refresh_tok = g["rt"]
	email = g["em"]
	_set_status("ログインしています…")
	if await _refresh():
		await _after_login(true)
	else:
		refresh_tok = ""
		_set_status("ログインを完了できませんでした。もう一度お試しください")
	busy = false
	page = "main"
	if panel != null and choice.is_empty():
		_build()

## 更新トークンから、使えるトークンをもらう
func _refresh() -> bool:
	var res := await _req("https://securetoken.googleapis.com/v1/token?key=" + API_KEY, HTTPClient.METHOD_POST,
		"grant_type=refresh_token&refresh_token=" + refresh_tok.uri_encode(), "application/x-www-form-urlencoded")
	if int(res["code"]) != 200 or not (res["data"] is Dictionary):
		return false
	uid = str(res["data"]["user_id"])
	token = str(res["data"]["id_token"])
	refresh_tok = str(res["data"]["refresh_token"])
	return true

func _exit_tree() -> void:
	# 受付の糸を止めてから終わる（控えは残し、次の起動で続きから受け取る）
	if gl != null:
		gl.close()
		gl = null

func auto_login() -> void:
	_gl_resume()
	var cf := ConfigFile.new()
	if cf.load(CFG) != OK:
		return
	refresh_tok = str(cf.get_value("c", "refresh", ""))
	email = str(cf.get_value("c", "email", ""))
	if refresh_tok == "":
		return
	busy = true
	if await _refresh():
		_save_cfg()
		await _after_login(false)
	else:
		_set_status("自動ログインに失敗しました。もう一度ログインしてください")
	busy = false
	if is_open():
		_build()

func sign_out() -> void:
	uid = ""
	token = ""
	refresh_tok = ""
	pend = {}
	_save_cfg()
	choice = {}
	_set_status("ログアウトしました")

func _save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.load(CFG)
	cf.set_value("c", "refresh", refresh_tok)
	cf.set_value("c", "email", email)
	cf.save(CFG)

func _after_login(ask: bool) -> void:
	# 招待制：members/<uid> が無ければ紹介コードで参加（ブラウザ版と同じ）
	var m := await _req("%s/members/%s.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_GET)
	if int(m["code"]) == 200 and m["data"] == null:
		await _req("%s/members/%s.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_PUT, JSON.stringify(INV))
	_set_status("ログイン中: " + email + "　同期しています…")
	var r := await pull(ask)
	if r == "":
		_set_status("ログイン中: " + email)
	else:
		_set_status(r)
	# どちらのセーブを使うか決まるまでは、ログインを控えない（次の起動で勝手に上書きしないため）
	if choice.is_empty():
		_save_cfg()

# ---------- 同期 ----------
## ask=true（自分でログインした直後）で、この端末とクラウドの両方にセーブがあれば、どちらを使うか選んでもらう。
## 勝手に決めると、始めたばかりのデータで育ったデータを消してしまうため
func pull(ask: bool) -> String:
	var res := await _req("%s/players/%s/godot.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_GET)
	if int(res["code"]) != 200:
		return _err_text(res)
	var d = res["data"]
	var local_t := int(main.local_save_time())
	# 裏の冒険：新しいほうを使う
	var ul := int(main.local_save_time(true))
	var usv = str_to_var(str(d["u"])) if d is Dictionary and d.has("u") else null
	if usv is Dictionary and int(d.get("ut", 0)) > ul + 1:
		main.take_save(usv, true)
	elif ul > 0:
		main.push_file(true)
	if d is Dictionary and d.has("d"):
		var ct := int(d.get("t", 0))
		var sv = str_to_var(str(d["d"]))
		if sv is Dictionary and ask and local_t > 0 and absi(ct - local_t) > 1:
			choice = {"sv": sv, "t": ct, "u": false, "login": true}
			open_page("choice")
			return "どちらのセーブで遊ぶか選んでください"
		if sv is Dictionary and ct > local_t + 1:
			main.take_save(sv, false)
			return "クラウドの続きを読み込みました"
	# この端末のほうが新しい（またはクラウドが空）→ 保存する
	if local_t > 0:
		main.push_file(false)
	return ""

func _choose(cloud_side: bool) -> void:
	var sv: Dictionary = choice.get("sv", {})
	var u: bool = choice.get("u", false)
	choice = {}
	page = "main"
	_save_cfg()
	if cloud_side:
		main.take_save(sv, u)
		_set_status("クラウドの続きを読み込みました")
	else:
		main.push_file(u)
		_set_status("この端末のセーブを、クラウドに保存しました")
	_build()

func sum_text(sv: Dictionary, t: int) -> String:
	var tz: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	var dt := Time.get_datetime_dict_from_unix_time(t + tz)
	return "%s  Lv%d  第%d層\n%d月%d日 %d:%02d に保存" % [main.Heroes.CLASSES.get(sv.get("cls", ""), {"name": "？"})["name"], int(sv.get("lvl", 1)), int(sv.get("floor", 1)), dt["month"], dt["day"], dt["hour"], dt["minute"]]

## 送る予定を控える。普段の冒険と裏の冒険は、同じ場所の別の欄に入れる
func queue(payload: String, t: int, u: bool = false) -> void:
	if u:
		pend["u"] = payload
		pend["ut"] = t
	else:
		pend["d"] = payload
		pend["t"] = t

func push_now() -> bool:
	if not logged_in() or pend.is_empty() or not choice.is_empty():
		return false
	var p := pend
	pend = {}
	last_push = Time.get_ticks_msec() / 1000.0
	var ok := true
	# 普段の冒険と裏の冒険は別々に送る（片方が断られても、もう片方は保存される）
	for k in [["d", "t"], ["u", "ut"]]:
		if not p.has(k[0]):
			continue
		var body := JSON.stringify({k[0]: p[k[0]], k[1]: p[k[1]]})
		# PATCH＝書いた欄だけを更新する（もう片方の冒険を消さない）
		var res := await _req("%s/players/%s/godot.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_PATCH, body)
		if int(res["code"]) == 401 and refresh_tok != "":
			# トークン期限切れ：更新して一度だけ再送
			if await _refresh():
				_save_cfg()
				res = await _req("%s/players/%s/godot.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_PATCH, body)
		if int(res["code"]) != 200:
			ok = false
			_set_status(("裏の冒険はクラウドに保存できませんでした（この端末には保存済み）" if k[0] == "u" else _err_text(res)))
	if ok:
		_set_status("ログイン中: %s　保存しました" % email)
	return ok

func _process(_dt: float) -> void:
	_gl_poll()
	_fit()
	if not pend.is_empty() and logged_in() and not busy:
		if Time.get_ticks_msec() / 1000.0 - last_push > 15.0:
			push_now()

# ---------- 画面 ----------
var S := 1.0               # 文字とボタンの大きさ
var built_v := Vector2.ZERO

func _set_status(t: String) -> void:
	status = t
	if lb_status != null and is_instance_valid(lb_status):
		lb_status.text = t

func toggle() -> void:
	if is_open():
		close_ui()
	else:
		open_page("main" if gl == null else "wait")

func open_page(p: String) -> void:
	page = p
	if panel == null:
		layer = CanvasLayer.new()
		layer.layer = 20
		add_child(layer)
		panel = Control.new()
		panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(panel)
	panel.visible = true
	# ログイン画面だけは普通の部品なので、指のタッチをクリックとして届ける
	Input.emulate_mouse_from_touch = true
	_build()

func close_ui() -> void:
	if panel != null:
		panel.visible = false
	if le_mail != null and is_instance_valid(le_mail):
		le_mail.release_focus()
	DisplayServer.virtual_keyboard_hide()
	Input.emulate_mouse_from_touch = false
	# 選ばずに閉じたら、クラウドには何もしないでログインを取り消す
	if not choice.is_empty():
		var lg: bool = choice.has("login")
		choice = {}
		if lg:
			sign_out()
			_set_status("セーブを選ばなかったので、ログインを取り消しました")
	page = "main"

## Androidの「戻る」やEscで1つ戻る
func back() -> void:
	if page in ["mail", "bak", "lobby"]:
		open_page("main")
	elif page == "mkroom":
		open_page("lobby")
	else:
		close_ui()

## キーボードが出たら、その分だけ下を空ける
func _fit() -> void:
	if not is_open():
		return
	var v: Vector2 = main.get_viewport().get_visible_rect().size
	if v != built_v:
		_build()
	var kb := float(DisplayServer.virtual_keyboard_get_height()) * v.y / maxf(1.0, float(DisplayServer.window_get_size().y))
	scroll.offset_bottom = -maxf(12.0, kb + 6.0)

func _build() -> void:
	if panel == null:
		return
	for c in panel.get_children():
		panel.remove_child(c)
		c.queue_free()
	built_v = main.get_viewport().get_visible_rect().size
	S = main.ph.S if main.tab_on() else 1.0
	var bg := Control.new()
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.draw.connect(func():
		var vr := Rect2(Vector2.ZERO, bg.size)
		main.skin.wall(bg, vr, 0.72)
		main.skin.eyes(bg, vr, 8, 1.4)
		main.skin.rim(bg, vr.grow(-5.0), 26.0))
	bg.tree_entered.connect(func(): bg.get_tree().process_frame.connect(bg.queue_redraw))
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(bg)
	var hd := HBoxContainer.new()
	hd.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hd.offset_left = 24.0 * S + main.ph.inl
	hd.offset_right = -20.0 * S - main.ph.inr
	hd.offset_top = 10.0 * S
	hd.offset_bottom = 74.0 * S
	panel.add_child(hd)
	var tl := _label("みんなで遊ぶ" if page in ["lobby", "mkroom", "room"] else "ログイン・クラウドセーブ", 30, Color(0.95, 0.8, 0.5))
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.autowrap_mode = TextServer.AUTOWRAP_OFF
	hd.add_child(tl)
	var cb := _button("もどる" if page in ["mail", "bak", "lobby", "mkroom"] else "閉じる", back, 24, Color(0.42, 0.1, 0.07))
	cb.custom_minimum_size = Vector2(150, 60) * S
	cb.size_flags_horizontal = Control.SIZE_SHRINK_END
	hd.add_child(cb)
	scroll = ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = 86.0 * S
	scroll.offset_bottom = -12.0
	scroll.offset_left = 24.0 * S + main.ph.inl
	scroll.offset_right = -20.0 * S - main.ph.inr
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	var cc := CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(cc)
	body = VBoxContainer.new()
	body.custom_minimum_size = Vector2(minf(820.0 * S, built_v.x - 60.0 * S), 0)
	body.add_theme_constant_override("separation", int(12.0 * S))
	cc.add_child(body)
	lb_status = _label(status, 22, Color(0.75, 0.9, 1.0))
	le_mail = null
	match page:
		"mail":
			_page_mail()
		"wait":
			body.add_child(_label("ブラウザが開きます。Googleのアカウントを選んだら、このゲームに戻ってください。自動でログインします。", 24))
			body.add_child(lb_status)
			_row([["もう一度ブラウザを開く", func(): OS.shell_open(gl.url()) if gl != null else null, Color(0.16, 0.26, 0.42)], ["やめる", func(): _gl_close(); _set_status("ログインをやめました"); open_page("main"), Color(0.2, 0.13, 0.08)]])
		"choice":
			_page_choice()
		"bak":
			_page_bak()
		"lobby":
			_page_lobby()
		"mkroom":
			_page_mkroom()
		"room":
			_page_room()
		_:
			_page_main()

func _page_main() -> void:
	if logged_in():
		body.add_child(_label("ログイン中：" + (email if email != "" else "Googleアカウント"), 26, Color(0.65, 1.0, 0.65)))
		body.add_child(lb_status)
		body.add_child(_label("遊んでいる間、自動でクラウドにも保存します。PCとスマホで続きから遊べます。", 21))
		_row([["今すぐ保存", func(): main.save_game(true), Color(0.14, 0.26, 0.1)], ["クラウドから読み込む", func(): _manual_pull(), Color(0.16, 0.26, 0.42)]])
		_row([["みんなで遊ぶ（ほかの人の世界に入る）", open_net, Color(0.14, 0.32, 0.18)]], 78)
		if is_guest():
			body.add_child(_label("ゲストのままログアウトすると、クラウドのデータは取り出せなくなります。", 21, Color(1.0, 0.75, 0.55)))
			_row([["メールアドレスで登録してデータを守る", func(): open_page("mail"), Color(0.16, 0.3, 0.55)]])
		_row([["ログアウト", func(): sign_out(); _build(), Color(0.3, 0.12, 0.08)]])
	else:
		body.add_child(_label("ログインすると、セーブをクラウドに残せます。機種を変えても続きから遊べます。ログインしなくても遊べます。", 22))
		_row([["Googleでログイン", google_login, Color(0.16, 0.3, 0.55)]], 78)
		_row([["メールアドレスでログイン", func(): open_page("mail"), Color(0.2, 0.14, 0.08)], ["ゲストで始める", func(): sign_in("", "", true, true), Color(0.2, 0.14, 0.08)]])
		body.add_child(lb_status)
	_row([["前のセーブに戻す（控えから）", func(): open_page("bak"), Color(0.2, 0.14, 0.08)]])
	le_code = _edit("コード（持っている人だけ）", false)
	le_code.text_submitted.connect(func(t: String): _code(t))
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", int(10.0 * S))
	le_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(le_code)
	var b := _button("使う", func(): _code(le_code.text), 24, Color(0.2, 0.14, 0.08))
	b.custom_minimum_size.x = 130.0 * S
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	r.add_child(b)
	body.add_child(r)

func _page_mail() -> void:
	le_mail = _edit("メールアドレス", false)
	le_mail.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	le_mail.text = "" if is_guest() else email
	body.add_child(le_mail)
	le_pw = _edit("パスワード（6文字以上）", true)
	le_pw.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	body.add_child(le_pw)
	_row([["ログイン", func(): sign_in(le_mail.text.strip_edges(), le_pw.text, false), Color(0.16, 0.3, 0.55)], ["新しく登録", func(): sign_in(le_mail.text.strip_edges(), le_pw.text, true), Color(0.2, 0.14, 0.08)]])
	body.add_child(lb_status)

func _page_bak() -> void:
	var l: Array = main.backups(main.ura)
	body.add_child(_label("前のセーブに戻す" + ("（裏の冒険）" if main.ura else ""), 27, Color(1.0, 0.88, 0.55)))
	body.add_child(_label("ゲームを起動したときと、クラウドから読み込む前に、この端末へ控えを残しています（新しい順に6つまで）。戻す前の状態も控えに残ります。", 20))
	if l.is_empty():
		body.add_child(_label("まだ控えがありません。", 23))
	for b in l:
		var sv: Dictionary = b["sv"]
		var ne := 0
		for k in sv.get("eq", {}):
			if String(sv["eq"][k].get("rar", "normal")) != "normal":
				ne += 1
		var nb := 0
		for it in sv.get("bag", []):
			if it != null:
				nb += 1
		_row([[sum_text(sv, int(sv.get("t", 0))).replace("\n", "　") + "\n良い装備 %d個　持ち物 %d個" % [ne, nb], func(): main.restore(sv, main.ura); page = "main"; _set_status("控えのセーブに戻しました"); _build(), Color(0.16, 0.2, 0.14)]], 88)

# ---------- みんなで遊ぶ ----------
var nbox: VBoxContainer
var le_say: LineEdit
var le_pn: LineEdit
var le_rn: LineEdit
var mk_max := 4
var mk_ask := false

func open_net() -> void:
	if not logged_in():
		_set_status("みんなで遊ぶには、先にログインしてください")
		open_page("main" if gl == null else "wait")
	else:
		main.net.t_list = 0.0
		open_page("room" if main.net.rid != "" else "lobby")

func net_status(t: String) -> void:
	if is_open() and page in ["lobby", "mkroom", "room"]:
		if lb_status != null and is_instance_valid(lb_status):
			lb_status.text = t

## "room" などは中身だけ書き直す（入力中の文字を消さないため）。"*room" はそのページへ移る
func net_refresh(p: String) -> void:
	if not is_open():
		return
	if p.begins_with("*"):
		if page in ["lobby", "mkroom", "room"]:
			open_page(p.substr(1))
	elif page == p and nbox != null and is_instance_valid(nbox):
		for c in nbox.get_children():
			nbox.remove_child(c)
			c.queue_free()
		if p == "lobby":
			_fill_lobby()
		else:
			_fill_room()

func _nbox() -> void:
	nbox = VBoxContainer.new()
	nbox.add_theme_constant_override("separation", int(10.0 * S))
	body.add_child(nbox)

func _add_row(to: Control, bs: Array, h: float = 66.0) -> void:
	_row(bs, h)
	var r := body.get_child(body.get_child_count() - 1)
	body.remove_child(r)
	to.add_child(r)

func _page_lobby() -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", int(10.0 * S))
	r.add_child(_nowrap(_label("あなたの名前", 22)))
	le_pn = _edit("名前（16文字まで）", false)
	le_pn.text = main.net.pn
	le_pn.max_length = 16
	le_pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le_pn.text_changed.connect(func(t: String): main.net.set_name_(t))
	r.add_child(le_pn)
	body.add_child(r)
	_row([["自分の世界に人を呼ぶ（部屋を作る）", func(): open_page("mkroom"), Color(0.14, 0.32, 0.18)]], 76)
	lb_status.text = main.net.status
	body.add_child(lb_status)
	body.add_child(_label("入れる世界" + ("（裏の冒険どうし）" if main.ura else ""), 26, Color(1.0, 0.88, 0.55)))
	_nbox()
	_fill_lobby()

func _nowrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l

func _fill_lobby() -> void:
	if main.net.rooms.is_empty():
		nbox.add_child(_label("いまは部屋がありません。だれかが部屋を作ると、ここに出ます（6秒ごとに自動で更新）。", 21))
	for r in main.net.rooms:
		var full: bool = int(r.get("n", 1)) >= int(r.get("max", 4))
		var ask: bool = String(r.get("mode", "open")) != "open"
		var t := "%s　%d/%d人　%s\nホスト：%s　%s" % [String(r["name"]).substr(4), int(r.get("n", 1)), int(r.get("max", 4)), "冒険中（途中から入れます）" if r.get("state", "") == "playing" else "待っています", r.get("hostName", "？"), "満員" if full else ("ホストの許可がいります" if ask else "すぐ入れます")]
		_add_row(nbox, [[t, (func(): pass) if full else main.net.join.bind(r), Color(0.12, 0.1, 0.09) if full else Color(0.16, 0.26, 0.42)]], 92)

func _page_mkroom() -> void:
	body.add_child(_label("あなたの世界（いまの階・難しさ）に、ほかの人が入って一緒に戦えます。敵はあなたの端末が動かします。", 21))
	le_rn = _edit(main.net.pn + "の世界", false)
	le_rn.max_length = 20
	body.add_child(le_rn)
	_row([["人数：%d人まで" % mk_max, func(): var t := le_rn.text; mk_max = 2 + (mk_max - 1) % 3; _build(); le_rn.text = t, Color(0.2, 0.14, 0.08)],
		["入り方：%s" % ("許可した人だけ" if mk_ask else "だれでも"), func(): var t := le_rn.text; mk_ask = not mk_ask; _build(); le_rn.text = t, Color(0.2, 0.14, 0.08)]])
	_row([["部屋を作る", func(): main.net.create(le_rn.text, mk_max, mk_ask), Color(0.14, 0.32, 0.18)]], 78)
	lb_status.text = main.net.status
	body.add_child(lb_status)

func _page_room() -> void:
	lb_status.text = main.net.status
	body.add_child(lb_status)
	_nbox()
	_fill_room()
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", int(10.0 * S))
	le_say = _edit("ひとこと送る", false)
	le_say.max_length = 100
	le_say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var send := func(): main.net.say(le_say.text); le_say.text = ""
	le_say.text_submitted.connect(func(_t: String): send.call())
	r.add_child(le_say)
	var b := _button("送る", send, 24, Color(0.16, 0.26, 0.42))
	b.custom_minimum_size.x = 130.0 * S
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	r.add_child(b)
	body.add_child(r)
	_row([["部屋を閉じる" if main.net.role == "host" else "部屋を出る（自分の世界に戻る）", func(): main.net.leave(), Color(0.3, 0.12, 0.08)]])

func _fill_room() -> void:
	var n = main.net
	var mt: Dictionary = n.meta()
	if n.waiting:
		nbox.add_child(_label("ホストの許可を待っています…", 25, Color(1.0, 0.88, 0.55)))
		return
	if mt.is_empty():
		nbox.add_child(_label("つないでいます…", 25))
		return
	var mb: Dictionary = n.members()
	nbox.add_child(_label("%s　%d/%d人" % [String(mt.get("name", "")).substr(4), mb.size(), int(mt.get("max", 4))], 27, Color(1.0, 0.88, 0.55)))
	for u in mb:
		var v: Dictionary = mb[u]
		var hc: Dictionary = main.Heroes.CLASSES.get(String(v.get("cls", "")), {"name": "？"})
		var t := "%s%s　%s Lv%d" % ["★ " if u == mt.get("host", "") else "・ ", v.get("name", ""), hc["name"], int(v.get("lvl", 1))]
		if n.role == "host" and u != uid:
			_add_row(nbox, [[t, func(): pass, Color(0.1, 0.09, 0.08)], ["出てもらう", n.kick.bind(u), Color(0.3, 0.12, 0.08)]], 56)
		else:
			nbox.add_child(_label(t, 24))
	if n.role == "host":
		for u in n.requests():
			var v: Dictionary = n.requests()[u]
			nbox.add_child(_label("%s（Lv%d）が入りたがっています" % [v.get("name", ""), int(v.get("lvl", 1))], 24, Color(0.65, 1.0, 0.65)))
			_add_row(nbox, [["入れる", n.accept.bind(u, true), Color(0.14, 0.32, 0.18)], ["ことわる", n.accept.bind(u, false), Color(0.3, 0.12, 0.08)]], 60)
	if not n.live_on:
		if n.role == "host":
			_add_row(nbox, [["冒険をはじめる", n.start, Color(0.36, 0.23, 0.08)]], 82)
			nbox.add_child(_label("はじめたあとでも、ほかの人は途中から入れます。", 20))
		else:
			nbox.add_child(_label("ホストが冒険をはじめるのを待っています…", 23, Color(0.75, 0.9, 1.0)))
	var c0 := maxi(0, n.chat.size() - 6)
	for k in range(c0, n.chat.size()):
		nbox.add_child(_label("%s：%s" % [n.chat[k].get("n", "？"), n.chat[k].get("t", "")], 21, Color(0.86, 0.86, 0.95)))

func _page_choice() -> void:
	body.add_child(_label("セーブが2つあります。どちらで遊びますか？", 27, Color(1.0, 0.88, 0.55)))
	body.add_child(_label("選ばなかったほうは消えて、元に戻せません。", 22, Color(1.0, 0.65, 0.5)))
	var lo: Dictionary = main._read_save(choice.get("u", false))
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", int(14.0 * S))
	body.add_child(r)
	for k in 2:
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", int(8.0 * S))
		r.add_child(vb)
		vb.add_child(_label("クラウド" if k == 0 else "この端末", 24, Color(0.75, 0.9, 1.0)))
		vb.add_child(_label(sum_text(choice.get("sv", {}), int(choice.get("t", 0))) if k == 0 else sum_text(lo, int(lo.get("t", 0))), 23))
		vb.add_child(_button("こちらで遊ぶ", _choose.bind(k == 0), 25, Color(0.16, 0.3, 0.55) if k == 0 else Color(0.2, 0.14, 0.08)))

func _label(t: String, fs: int, col: Color = Color(0.93, 0.88, 0.77)) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", int(float(fs) * S))
	l.add_theme_color_override("font_color", col)
	return l

func _edit(ph: String, secret: bool) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = ph
	e.secret = secret
	e.custom_minimum_size = Vector2(0, 62) * S
	e.add_theme_font_size_override("font_size", int(24.0 * S))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.02, 0.018, 0.96)
	sb.border_color = Color(0.45, 0.34, 0.2)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(10.0 * S)
	e.add_theme_stylebox_override("normal", sb)
	return e

func _box(c: Color, edge: Color) -> StyleBox:
	return main.skin.box(c, edge, S)

func _button(t: String, fn: Callable, fs: int, col: Color, h: float = 66.0) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, h) * S
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", int(float(fs) * S))
	b.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
	b.add_theme_stylebox_override("normal", _box(col, Color(0.75, 0.58, 0.3)))
	b.add_theme_stylebox_override("hover", _box(col.lightened(0.1), Color(0.95, 0.78, 0.4)))
	b.add_theme_stylebox_override("pressed", _box(col.lightened(0.22), Color(1.0, 0.9, 0.6)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(fn)
	return b

func _row(bs: Array, h: float = 66.0) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", int(12.0 * S))
	for b in bs:
		r.add_child(_button(b[0], b[1], 25, b[2], h))
	body.add_child(r)

func _manual_pull() -> void:
	if busy:
		return
	busy = true
	var res := await _req("%s/players/%s/godot.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_GET)
	if int(res["code"]) == 401 and await _refresh():
		_save_cfg()
		res = await _req("%s/players/%s/godot.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_GET)
	busy = false
	if int(res["code"]) != 200:
		_set_status(_err_text(res))
		return
	var d = res["data"]
	var kd := "u" if main.ura else "d"
	var sv = str_to_var(str(d[kd])) if d is Dictionary and d.has(kd) else null
	if not (sv is Dictionary):
		_set_status("クラウドにセーブがありません")
		return
	choice = {"sv": sv, "t": int(d.get("ut" if main.ura else "t", 0)), "u": main.ura}
	open_page("choice")

func _code(t: String) -> void:
	var c := t.strip_edges()
	if c in ["裏技", "最強", "最強モード", "無敵"]:
		close_ui()
		main.pause_open = false
		main.ura_enter()
	elif c != "":
		_set_status("このコードは使えません")
