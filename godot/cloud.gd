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
var pending := ""
var pending_t := 0
var last_push := 0.0
var busy := false
var layer: CanvasLayer
var panel: PanelContainer
var le_mail: LineEdit
var le_pw: LineEdit
var le_code: LineEdit
var lb_status: Label
var lb_user: Label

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
func sign_in(mail: String, pw: String, signup: bool) -> bool:
	if busy:
		return false
	busy = true
	_set_status("通信中…")
	var ep := "accounts:signUp" if signup else "accounts:signInWithPassword"
	var res := await _req("https://identitytoolkit.googleapis.com/v1/%s?key=%s" % [ep, API_KEY], HTTPClient.METHOD_POST,
		JSON.stringify({"email": mail, "password": pw, "returnSecureToken": true}))
	if int(res["code"]) != 200:
		busy = false
		_set_status(_err_text(res))
		return false
	var d: Dictionary = res["data"]
	uid = str(d["localId"])
	token = str(d["idToken"])
	refresh_tok = str(d["refreshToken"])
	email = mail
	_save_cfg()
	await _after_login()
	busy = false
	return true

func auto_login() -> void:
	var cf := ConfigFile.new()
	if cf.load(CFG) != OK:
		return
	refresh_tok = str(cf.get_value("c", "refresh", ""))
	email = str(cf.get_value("c", "email", ""))
	if refresh_tok == "":
		return
	busy = true
	var res := await _req("https://securetoken.googleapis.com/v1/token?key=" + API_KEY, HTTPClient.METHOD_POST,
		"grant_type=refresh_token&refresh_token=" + refresh_tok.uri_encode(), "application/x-www-form-urlencoded")
	if int(res["code"]) == 200:
		var d: Dictionary = res["data"]
		uid = str(d["user_id"])
		token = str(d["id_token"])
		refresh_tok = str(d["refresh_token"])
		_save_cfg()
		await _after_login()
	else:
		_set_status("自動ログインに失敗（再ログインしてください）")
	busy = false

func sign_out() -> void:
	uid = ""
	token = ""
	refresh_tok = ""
	pending = ""
	_save_cfg()
	_set_status("ログアウトしました")

func _save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.set_value("c", "refresh", refresh_tok)
	cf.set_value("c", "email", email)
	cf.save(CFG)

func _after_login() -> void:
	# 招待制：members/<uid> が無ければ紹介コードで参加（ブラウザ版と同じ）
	var m := await _req("%s/members/%s.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_GET)
	if int(m["code"]) == 200 and m["data"] == null:
		await _req("%s/members/%s.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_PUT, JSON.stringify(INV))
	_set_status("ログイン中: " + email + "　同期しています…")
	var r := await pull()
	if r == "":
		_set_status("ログイン中: " + email)
	else:
		_set_status(r)

# ---------- 同期 ----------
func pull() -> String:
	var res := await _req("%s/players/%s/godot.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_GET)
	if int(res["code"]) != 200:
		return _err_text(res)
	var d = res["data"]
	var local_t := int(main.local_save_time())
	if d is Dictionary and d.has("d"):
		var ct := int(d.get("t", 0))
		if ct > local_t + 1:
			var sv = str_to_var(str(d["d"]))
			if sv is Dictionary:
				main.apply_save(sv)
				return "クラウドの続きを読み込みました（%s）" % email
	# ローカルのほうが新しい（または初回）→ アップロード
	main.save_game(true)
	return ""

func queue(payload: String, t: int) -> void:
	pending = payload
	pending_t = t

func push_now() -> bool:
	if not logged_in() or pending == "":
		return false
	var p := pending
	var t := pending_t
	pending = ""
	last_push = Time.get_ticks_msec() / 1000.0
	var res := await _req("%s/players/%s/godot.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_PUT, JSON.stringify({"t": t, "d": p}))
	if int(res["code"]) == 401 and refresh_tok != "":
		# トークン期限切れ：更新して一度だけ再送
		var rr := await _req("https://securetoken.googleapis.com/v1/token?key=" + API_KEY, HTTPClient.METHOD_POST,
			"grant_type=refresh_token&refresh_token=" + refresh_tok.uri_encode(), "application/x-www-form-urlencoded")
		if int(rr["code"]) == 200:
			token = str(rr["data"]["id_token"])
			refresh_tok = str(rr["data"]["refresh_token"])
			_save_cfg()
			res = await _req("%s/players/%s/godot.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_PUT, JSON.stringify({"t": t, "d": p}))
	if int(res["code"]) == 200:
		_set_status("ログイン中: %s　保存しました" % email)
		return true
	_set_status(_err_text(res))
	return false

func _process(_dt: float) -> void:
	if pending != "" and logged_in() and not busy:
		if Time.get_ticks_msec() / 1000.0 - last_push > 15.0:
			push_now()

# ---------- 画面 ----------
func _set_status(t: String) -> void:
	status = t
	if lb_status:
		lb_status.text = t
	if lb_user:
		lb_user.text = ("ログイン中: " + email) if logged_in() else "未ログイン（保存はこの端末のみ）"

func build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	panel = PanelContainer.new()
	panel.visible = false
	panel.custom_minimum_size = Vector2(520, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.045, 0.04, 0.97)
	sb.border_color = Color(0.5, 0.38, 0.2)
	sb.set_border_width_all(3)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cc)
	cc.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var t := Label.new()
	t.text = "クラウドセーブ（PC・スマホで共有）"
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", Color(0.95, 0.8, 0.5))
	vb.add_child(t)
	lb_user = Label.new()
	lb_user.add_theme_font_size_override("font_size", 15)
	vb.add_child(lb_user)
	le_mail = LineEdit.new()
	le_mail.placeholder_text = "メールアドレス"
	le_mail.add_theme_font_size_override("font_size", 18)
	le_mail.custom_minimum_size = Vector2(0, 44)
	vb.add_child(le_mail)
	le_pw = LineEdit.new()
	le_pw.placeholder_text = "パスワード（6文字以上）"
	le_pw.secret = true
	le_pw.add_theme_font_size_override("font_size", 18)
	le_pw.custom_minimum_size = Vector2(0, 44)
	vb.add_child(le_pw)
	le_code = LineEdit.new()
	le_code.placeholder_text = "紹介コード（任意。ブラウザ版と同じ）"
	le_code.add_theme_font_size_override("font_size", 16)
	le_code.custom_minimum_size = Vector2(0, 40)
	le_code.text_submitted.connect(func(t: String): _code(t))
	vb.add_child(le_code)
	_btn_single(vb, "コードを使う", func(): _code(le_code.text))
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	vb.add_child(row1)
	_btn(row1, "ログイン", func(): sign_in(le_mail.text.strip_edges(), le_pw.text, false))
	_btn(row1, "新規登録", func(): sign_in(le_mail.text.strip_edges(), le_pw.text, true))
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	vb.add_child(row2)
	_btn(row2, "今すぐ保存", func(): main.save_game(true); push_now())
	_btn(row2, "クラウドから読込", func(): _manual_pull())
	_btn(row2, "ログアウト", func(): sign_out())
	_btn(row2, "閉じる", func(): panel.visible = false)
	lb_status = Label.new()
	lb_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb_status.custom_minimum_size = Vector2(480, 0)
	lb_status.add_theme_font_size_override("font_size", 14)
	lb_status.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	vb.add_child(lb_status)
	var note := Label.new()
	note.text = "ブラウザ版と同じアカウントでログインできます。\nこの端末のセーブは常に保存され、ログイン中は自動でクラウドにも保存します。"
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	vb.add_child(note)
	_set_status(status)

func _btn(row: HBoxContainer, txt: String, fn: Callable) -> void:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 16)
	b.custom_minimum_size = Vector2(0, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(fn)
	row.add_child(b)

func _manual_pull() -> void:
	if not logged_in():
		_set_status("先にログインしてください")
		return
	var res := await _req("%s/players/%s/godot.json?auth=%s" % [DB, uid, token], HTTPClient.METHOD_GET)
	if int(res["code"]) != 200:
		_set_status(_err_text(res))
		return
	var d = res["data"]
	if d is Dictionary and d.has("d"):
		var sv = str_to_var(str(d["d"]))
		if sv is Dictionary:
			main.apply_save(sv)
			_set_status("クラウドのセーブを読み込みました")
			return
	_set_status("クラウドにセーブがありません")

func toggle() -> void:
	if panel == null:
		build_ui()
	panel.visible = not panel.visible
	if panel.visible:
		le_mail.text = email
		_set_status(status)

func _btn_single(vb: VBoxContainer, txt: String, fn: Callable) -> void:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 15)
	b.custom_minimum_size = Vector2(0, 38)
	b.pressed.connect(fn)
	vb.add_child(b)

func _code(t: String) -> void:
	var c := t.strip_edges()
	if c == "最強" or c == "最強モード":
		panel.visible = false
		main.start_max_mode()
	elif c != "":
		_set_status("このコードは使えません")
