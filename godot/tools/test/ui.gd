extends SceneTree
# 操作：右ボタンのときだけ向きが変わる・枠の上では動かない・閉じるボタン・タブレットの指の役割
var m
var F := 0
func ck(n: String, ok: bool, x = "") -> void:
	if not ok: F += 1
	print("CK ", "OK " if ok else "NG ", n, " ", x)
func w(n: int) -> void:
	for i in n: await process_frame
func btn(b: int, p: Vector2, dn: bool):
	var e := InputEventMouseButton.new(); e.button_index = b; e.position = p; e.global_position = p; e.pressed = dn; e.button_mask = 0; root.push_input(e, true)
func mot(p: Vector2, r: Vector2):
	var e := InputEventMouseMotion.new(); e.position = p; e.global_position = p; e.relative = r; root.push_input(e, true)
func tc(i: int, p: Vector2, dn: bool):
	var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = dn; root.push_input(e, true)
func dr(i: int, p: Vector2):
	var e := InputEventScreenDrag.new(); e.index = i; e.position = p; root.push_input(e, true)
func _initialize(): go()
func go():
	m = load("res://main.tscn").instantiate(); root.add_child(m); await w(5)
	m.title_open = false; m.testing = true; m.gs["vmode"] = 3; m.gs["autoq"] = false; await w(20)
	for i in m.e_count: m.e_alive[i] = 0
	var t3 = m.v25.t3; var vs: Vector2 = m.get_viewport().get_visible_rect().size; var c := vs * 0.5
	var y0: float = t3.yaw
	mot(c, Vector2(60, 0)); await w(2); ck("押さずに動かしても向きは同じ", is_equal_approx(y0, t3.yaw))
	btn(2, c + Vector2(0, -80), true); ck("右を押すと見回し開始", t3.rot); mot(c, Vector2(60, 0)); ck("右ドラッグで回る", not is_equal_approx(y0, t3.yaw), t3.yaw - y0); btn(2, c, false); ck("離すと終わる", not t3.rot)
	y0 = t3.yaw; mot(c, Vector2(80, 0)); ck("離した後は回らない", is_equal_approx(y0, t3.yaw))
	btn(1, c + Vector2(120, 90), true); await w(1); ck("左クリックで歩く", m.moving or m.hold_l, [m.moving, m.hold_l]); btn(1, c + Vector2(120, 90), false); m.moving = false; m.hold_l = false; m.nav.clear()
	for q in [["下の枠", Vector2(c.x + 330, vs.y - 20)], ["地図", Vector2(vs.x - 100, 60)]]:
		btn(1, q[1], true); ck("左：" + q[0] + "では歩かない", not m.hold_l and not m.moving); btn(1, q[1], false)
		btn(2, q[1], true); ck("右：" + q[0] + "では回らない", not t3.rot); btn(2, q[1], false)
	for k in ["inv_open", "char_open", "quest_open", "wp_open", "acfg_open", "merc_open", "pause_open", "help_open", "menu_open"]:
		m.set(k, true); if k == "wp_open": pass
		var l: Array = m.open_panels(); ck(k + " 枠あり", l.size() == 1, l)
		if l.size() == 1: btn(1, m.close_btn(l[0][1]).get_center(), true); btn(1, m.close_btn(l[0][1]).get_center(), false)
		ck(k + " ×で閉じる", not m.get(k)); m.set(k, false)
	m.pause_open = true; m.set_open = true; btn(1, m.close_btn(m.open_panels()[0][1]).get_center(), true); ck("設定を×で閉じる", not m.set_open and m.pause_open); m.pause_open = false
	m.story.open_book(); ck("物語を開く", m.story.visible); btn(1, m.story._x_r().get_center(), true); ck("物語を×で閉じる", not m.story.visible)
	# タブレット
	m.gs["tab"] = 1; await w(3)
	y0 = t3.yaw; tc(0, Vector2(vs.x * 0.55, vs.y * 0.3), true); dr(0, Vector2(vs.x * 0.60, vs.y * 0.3)); dr(0, Vector2(vs.x * 0.66, vs.y * 0.3)); ck("画面をなぞると、指の方向へ回る", angle_difference(y0, t3.yaw) > 0.05, angle_difference(y0, t3.yaw)); tc(0, Vector2(vs.x * 0.66, vs.y * 0.3), false)
	y0 = t3.yaw; tc(1, Vector2(vs.x * 0.15, vs.y * 0.7), true); dr(1, Vector2(vs.x * 0.15, vs.y * 0.6)); await w(2); ck("左下は移動の輪", m.stick_id == 1 and is_equal_approx(y0, t3.yaw)); tc(1, Vector2(vs.x * 0.15, vs.y * 0.6), false)
	print("FAILS ", F); quit()
