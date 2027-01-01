extends SceneTree
# タブレット：閉じられない画面がないか・三本線・チャットの入力と消え方・広さ・「戻る」
var m
var F := 0
func ck(n: String, ok: bool, x = "") -> void:
	if not ok: F += 1
	print("OK " if ok else "NG ", n, " ", x)
func w(n: int) -> void:
	for i in n: await process_frame
func tc(p: Vector2, dn: bool):
	var e := InputEventScreenTouch.new(); e.index = 0; e.position = p; e.pressed = dn; root.push_input(e, true)
func dr(p: Vector2):
	var e := InputEventScreenDrag.new(); e.index = 0; e.position = p; root.push_input(e, true)
func tap(p: Vector2):
	tc(p, true); await w(2); tc(p, false); await w(2)
func back():
	m._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST); await w(3)
func xbtn() -> Vector2: return m.ph.R(m.ph.W - 160.0, 9, 144, 60).get_center()
func _initialize(): go()
func go():
	m = load("res://main.tscn").instantiate(); root.add_child(m); await w(5)
	m.title_open = false; m.testing = true; m.gs["tab"] = 1; m.gs["vmode"] = 2; m.gs["scare"] = false; m.new_game("warrior"); m.title_open = false; await w(20); m.story.stop(); m.story.visible = false; await w(5)
	m.gm["god"] = true
	var T = m.tch; var C = m.talk
	# 三本線
	await tap(T.ham().get_center()); ck("三本線で開く", T.menu); await tap(T.ham().get_center()); ck("もう一度で閉じる", not T.menu)
	await tap(T.ham().get_center()); await tap(T.menu_x().get_center()); ck("×で閉じる", not T.menu)
	await tap(T.ham().get_center()); await tap(Vector2(900, 400)); ck("外側で閉じる", not T.menu and not m.moving)
	await tap(T.ham().get_center()); await back(); ck("戻るで閉じる", not T.menu and not m.pause_open)
	ck("最初は出ていない", not T.menu)
	for q in [[0, "inv_open"], [1, "char_open"], [2, "merc_open"], [5, "page"], [9, "pause_open"]]:
		for how in ["閉じるボタン", "戻る"]:
			await tap(T.ham().get_center()); await tap(T.menu_btn(q[0]).get_center()); await w(2)
			var on: bool = m.ph.active()
			if how == "戻る": await back()
			else: await tap(xbtn())
			ck("メニュー %s を%s" % [q[1], how], on and not m.ph.active() and not T.menu, m.ph.key())
	var am: int = m.auto_mode; await tap(T.ham().get_center()); await tap(T.menu_btn(3).get_center()); ck("オート切替", m.auto_mode != am and T.menu); m.auto_mode = 0
	var mb: int = m.mm_big; await tap(T.menu_btn(6).get_center()); ck("地図切替", m.mm_big != mb); m.mm_big = 0
	await tap(T.menu_btn(7).get_center()); ck("視点切替", m.tp_on() or int(m.gs["vmode"]) == 3); m.gs["vmode"] = 2; await w(4)
	# 全部の画面を、閉じるボタンと戻るで
	for k in ["smith_open", "help_open", "pause_open", "set", "wp_open", "merc_open", "acfg_open", "char_open", "quest_open", "inv_open", "shop_open", "stash_open", "ura_open", "hub", "mk", "cq", "rank", "chars", "code", "trade", "rushm", "bagm", "npc"]:
		for how in 2:
			if k == "set": m.pause_open = true; m.set_open = true
			elif k == "npc": m.wu.talk_to("guard")
			elif k in ["shop_open", "stash_open"]:
				for n in m.npcs:
					if n["kind"] == k.trim_suffix("_open"):
						m.ppos = m._safe_pos(n["p"] + Vector2(0.8, 0.8)); m.ptarget = m.ppos; await w(3); m.npc_act(n)
						break
			elif k.ends_with("_open"): m.set(k, true)
			else: m.wu.open(k)
			await w(4)
			var k0: String = m.ph.key()
			if how == 0: await tap(xbtn())
			else: await back()
			ck("%s を%s" % [k, ["閉じるボタン", "戻る"][how]], k0 != "" and m.ph.key() != k0, [k0, m.ph.key()])
			m.pause_open = false; m.set_open = false; m.page = ""; T.close_all(); m.smith_open = false; m.help_open = false; m.ura_open = false; await w(2)
	# 物語・突撃・馬車
	m.story.open_book(); await w(2); await back(); ck("物語を戻る", not m.story.visible and not m.pause_open)
	m.story.open_book(); await w(2); await tap(m.story._x_r().get_center()); ck("物語を×", not m.story.visible)
	# チャット
	C.sleep(); await w(2); ck("しまってある", not C.shown()); C.sys("ためしの知らせ"); await w(2); ck("知らせは浮かぶ", C._age_a(C.log[-1]) > 0.9 and not C.shown())
	C.log[-1]["ms"] = Time.get_ticks_msec() - 10000; ck("だんだん透ける", C._age_a(C.log[-1]) > 0.1 and C._age_a(C.log[-1]) < 0.9, C._age_a(C.log[-1])); C.log[-1]["ms"] = Time.get_ticks_msec() - 14000; ck("消える", C._age_a(C.log[-1]) == 0.0)
	await tap(C.rect().get_center()); ck("押すと見える", C.shown() and not m.moving)
	C.act = 1.5; ck("窓も透ける", C.alpha() > 0.3 and C.alpha() < 0.7); C.act = 0.0; await w(2); ck("窓が消える", not C.shown())
	tc(C.rect().get_center(), true); dr(C.rect().get_center() + Vector2(40, 0)); dr(C.rect().get_center() + Vector2(60, 0)); await w(2); ck("消えている所でも、なぞれば動ける", m.stick_id == 0); tc(C.rect().get_center(), false); await w(2)
	await tap(T.say_btn().get_center()); ck("ふきだしで見せる", C.shown()); await tap(T.say_btn().get_center()); ck("ふきだしでしまう", not C.shown())
	for how in ["外側", "閉じる", "戻る", "送る"]:
		C.wake(); await w(2); await tap(C._in_r().get_center()); ck("入力が出る", C.typing())
		C.ed.text = "abc"
		match how:
			"外側": await tap(Vector2(640, 500))
			"閉じる": await tap(C._tp_x().get_center())
			"戻る": await back()
			"送る": await tap(C._tp_ok().get_center())
		ck("入力を%sで閉じる" % how, not C.typing() and not m.pause_open and not m.moving, C.draft)
	ck("送ったら下書きは空", C.draft == "")
	C.wake(); await w(2); await tap(C._in_r().get_center()); await tap(C._tp_to(3).get_center()); ck("送り先", C.send == "dm" and C.typing()); C.close_input()
	C.wake(); await w(2); var r0: Rect2 = C.rect(); var g: Vector2 = C.grip_r().get_center(); tc(g, true); dr(g + Vector2(90, 70)); await w(2); dr(g + Vector2(120, 90)); await w(2); tc(g + Vector2(120, 90), false); await w(2)
	ck("広さが変わる", C.rect().size.x > r0.size.x + 90 and C.rect().size.y > r0.size.y + 60, [r0.size, C.rect().size])
	await tap(C._btn_r(2).get_center()); ck("×でしまう", not C.shown())
	# ボタンどうしが重なっていないか
	for k in m.EVI_K: m.evi[k] = 2
	await w(2); var rs := [T.st_rect(), T.ham(), T.say_btn()]
	for k in 4: rs.append(m.evi_btn(k))
	rs.append(C.rect())
	var bad := []
	for i in rs.size():
		for j in range(i + 1, rs.size()):
			if (rs[i] as Rect2).intersects(rs[j]): bad.append([i, j])
	ck("重なりなし", bad.is_empty(), bad)
	ck("案内の言いかえ", not m.kt("村へ戻った  ポータルをくぐるか、Tキーで元の場所へ").contains("Tキー"))
	# 敵の突撃
	m.rush.start(0) if m.rush.has_method("start") else null; await w(5)
	if m.rush.on: await back(); await w(5); ck("突撃を戻る", not m.pause_open and m.rush.s["over"])
	else: print("-- 突撃は始まらず")
	# タイトル
	m.rush.on = false; m.page = ""; m.title_open = true; await w(3); await back(); ck("タイトルで1回は終わらない", m.title_open and Time.get_ticks_msec() - m.back_ms < 2000)
	m.set_open = true; await w(3); await back(); ck("タイトルの設定を戻る", not m.set_open)
	m.help_open = true; await w(3); await back(); ck("タイトルの操作方法を戻る", not m.help_open)
	print("FAILS ", F); quit()
