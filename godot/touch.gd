extends RefCounted
## タブレットモード：指での操作と、画面のボタン
##  左側をなぞる＝移動スティック ／ 地面や敵をタップ＝歩く・攻撃 ／ 右下のボタン＝攻撃と技（引っぱると狙える）
##  2本指＝拡大縮小と視点の回転 ／ 持ち物はタップで説明、下のボタンで装備・売る・捨てる

const ATK_R := 70.0
const SK_R := 42.0
const POT_R := 38.0
const DEAD := 16.0        # これ以上動いたら「なぞった」とみなす
const AIM_MIN := 24.0     # 技ボタンをこれ以上引っぱると狙いになる
const STICK_R := 84.0
const KIND_T := {"elder": "話す", "shop": "店を開く", "heal": "回復してもらう"}

var main
var fg := {}               # 指番号 → {role, o, p, t, ...}
var ptr := Vector2.ZERO    # 世界を触っている指の位置（画面座標）
var sel := Vector2(-999, -999)   # 持ち物などで選んでいる場所
var last_ms := -99999      # 最後に指が触れた時刻
var pin_d := 0.0           # 2本指の間隔
var pin_a := 0.0
var pin_rot := 0.0
var pin_on := false
var hint_t := 14.0         # 始めに出す案内の残り秒

func _init(m) -> void:
	main = m

func vs() -> Vector2:
	return main.get_viewport().get_visible_rect().size

func recent() -> bool:
	return not fg.is_empty() or Time.get_ticks_msec() - last_ms < 900

func reset() -> void:
	fg.clear()
	pin_on = false
	main.stick_id = -1
	main.hold_l = false

# ---------- ボタンの場所 ----------
func atk_c() -> Vector2:
	return vs() - Vector2(114.0, 118.0)

func sk_c(k: int) -> Vector2:
	# 内側に4つ、外側に3つ。親指をすべらせるだけで届く並び
	var a: float = deg_to_rad(176.0 + float(k) * 32.5) if k < 4 else deg_to_rad(188.0 + float(k - 4) * 23.0)
	return atk_c() + Vector2.from_angle(a) * (166.0 if k < 4 else 262.0)

func pot_c(k: int) -> Vector2:
	var v := vs()
	return Vector2(v.x - 462.0 - float(k % 2) * 88.0, v.y - 54.0 - float(k / 2) * 86.0)

func top_btn(k: int) -> Rect2:
	return Rect2(14.0 + float(k) * 74.0, 104.0, 68.0, 60.0)

const TOP := ["持ち物", "能力・技", "オート", "門", "メニュー"]

func ctx_rect() -> Rect2:
	var v := vs()
	return Rect2(v.x * 0.5 - 170.0, v.y - 122.0, 220.0, 60.0)

func act_rect(k: int, n: int) -> Rect2:
	var v := vs()
	return Rect2(v.x * 0.5 - float(n) * 105.0 + float(k) * 210.0, v.y - 84.0, 200.0, 64.0)

## 使える技を、ボタンに置く順で返す（「ボタンに置く」で選んだ技が先頭）
func sk_list() -> Array:
	var fr: Array = main.gs.get("tsk", {}).get(main.cls, [])
	var out: Array = []
	for id in fr:
		if main.sk_cast_ids().has(id) and main.sk_level(id) > 0:
			out.append(id)
	for id in main.sk_cast_ids():
		if main.sk_level(id) > 0 and not out.has(id):
			out.append(id)
	return out.slice(0, 7)

func sk_front(id: String) -> void:
	var d: Dictionary = main.gs.get("tsk", {})
	var a: Array = sk_list()
	a.erase(id)
	a.push_front(id)
	d[main.cls] = a
	main.gs["tsk"] = d
	main._gs_save()
	main.sk_right = id
	main._class_skills()

# ---------- 開いている画面 ----------
func panel() -> Rect2:
	if main.wp_open:
		return main.wp_panel()
	if main.merc_open:
		return main.merc_panel()
	if main.acfg_open:
		return main.ac_panel()
	if main.char_open:
		return main.char_panel()
	if main.quest_open:
		return main.quest_panel()
	if main.inv_open:
		return main.inv_panel()
	return Rect2()

func close_rect() -> Rect2:
	var pr := panel()
	return Rect2(minf(pr.end.x - 24.0, vs().x - 58.0), pr.position.y - 30.0, 56.0, 56.0)

func close_all() -> void:
	main.wp_open = false
	main.merc_open = false
	main.acfg_open = false
	main.char_open = false
	main.quest_open = false
	main.inv_open = false
	main.shop_open = false
	main.stash_open = false
	main.menu_open = false
	sel = Vector2(-999, -999)

## p にある品物や技。[四角, [[ボタン名, 種類], ...]]。先頭が「もう一度タップ」の動き
func item_at(p: Vector2) -> Array:
	if main.char_open:
		var ids: Array = main.sk_ids()
		for i in ids.size():
			if main.char_sk_row(i).has_point(p):
				var a: Array = []
				if main.skill_pts > 0:
					a.append(["技の点を振る", "plus%d" % i])
				if main.sk_level(ids[i]) > 0 and main.sk_castable(ids[i]):
					a.append(["ボタンに置く", "front%d" % i])
				return [main.char_sk_row(i), a]
		return []
	if not main.inv_open or main.quest_open or main.wp_open:
		return []
	if main.shop_open and main.shop_panel().has_point(p):
		var lst: Array = main.shop_list()
		for i in lst.size():
			if lst[i] != null and main.shop_row(i).has_point(p):
				return [main.shop_row(i), [["買う  %dG" % main.shop_price(i), "L"]]]
		return []
	for k in main.BAG_PG:
		if main.bag_rect(k).has_point(p):
			var it = main.bag[main.bag_page * main.BAG_PG + k]
			if it == null:
				return []
			if main.stash_open:
				return [main.bag_rect(k), [["倉庫へ入れる", "L"]]]
			if main.shop_open:
				return [main.bag_rect(k), [["売る  %dG" % main.sell_price(it), "R"], ["装備する", "eq%d" % k]]]
			if it.get("slot", "") in ["weapon", "shield"]:
				return [main.bag_rect(k), [["装備する", "L"], ["予備に装備", "alt%d" % k], ["捨てる", "R"]]]
			return [main.bag_rect(k), [["使う" if it.get("tp", false) else "装備する", "L"], ["捨てる", "R"]]]
		if main.stash_open and main.stash_rect(k).has_point(p):
			if main.stash[main.st_page * main.BAG_PG + k] == null:
				return []
			return [main.stash_rect(k), [["取り出す", "L"]]]
	if not main.stash_open:
		for s in main.EQ_ALL:
			if main.eq_rect(s).has_point(p) and main.eq.get(s) != null:
				if s == "weapon" and main.alt.get("weapon") != null:
					return [main.eq_rect(s), [["外す", "L"], ["予備と持ちかえる", "swap"]]]
				return [main.eq_rect(s), [["外す", "L"]]]
		for s in ["altw", "alts"]:
			if main.eq_rect(s).has_point(p) and main.alt.get("weapon" if s == "altw" else "shield") != null:
				return [main.eq_rect(s), [["外す", "L"]]]
	return []

func _do_act(at: Vector2, act: String) -> void:
	if act.begins_with("plus"):
		main.add_skill(main.sk_ids()[int(act.substr(4))])
		return
	if act.begins_with("front"):
		var id: String = main.sk_ids()[int(act.substr(5))]
		sk_front(id)
		_say("%s を1番目のボタンに置いた" % main.SkData.SK[id]["n"])
		return
	if act == "swap":
		main.swap_weapons()
		return
	if act.begins_with("alt"):
		main.equip_from_bag(main.bag_page * main.BAG_PG + int(act.substr(3)), true)
	elif act.begins_with("eq"):
		main.equip_from_bag(main.bag_page * main.BAG_PG + int(act.substr(2)), false)
	else:
		_ui_click(at, MOUSE_BUTTON_RIGHT if act == "R" else MOUSE_BUTTON_LEFT)
	if item_at(sel).is_empty():
		sel = Vector2(-999, -999)

func _say(t: String) -> void:
	main.msg_text = t
	main.msg_t = 2.0

func _ui_click(p: Vector2, b: MouseButton) -> bool:
	var m := InputEventMouseButton.new()
	m.position = p
	m.global_position = p
	m.button_index = b
	m.pressed = true
	return main._inv_mouse(m)

# ---------- 指の入力 ----------
func input(ev: InputEvent) -> void:
	last_ms = Time.get_ticks_msec()
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_down(ev.index, ev.position)
		else:
			_up(ev.index, ev.position, ev.canceled)
	elif ev is InputEventScreenDrag:
		_drag(ev.index, ev.position)

func _down(id: int, p: Vector2) -> void:
	fg[id] = {"role": "ui", "o": p, "p": p, "t": 0.0}
	var f: Dictionary = fg[id]
	# 開いている画面がいちばん手前
	if main._ui_blocks():
		_panel_down(p)
		return
	if main.menu_open:
		if main.menu_panel().has_point(p):
			for k in 2:
				if main._mrect(6 + k).has_point(p):
					main.menu_open = false
					if k == 0:
						main.use_ticket()
					else:
						main.pause_open = true
						reset()
					return
			_ui_click(p, MOUSE_BUTTON_LEFT)
			return
		if not top_btn(4).has_point(p):
			main.menu_open = false
			return
	for k in TOP.size():
		if top_btn(k).grow(3.0).has_point(p):
			_top(k)
			return
	for k in 4:
		if (k < 2 or int(main.pots[main.POT_T[k]]) > 0) and p.distance_to(pot_c(k)) <= POT_R + 6.0:
			main.drink_pot(main.POT_T[k])
			f["pot"] = k
			return
	var cx := context()
	if not cx.is_empty() and ctx_rect().grow(6.0).has_point(p):
		if cx["wp"]:
			main._npc_click(main.wp_pos())
		else:
			main._npc_click(cx["p"])
		reset()
		return
	if p.distance_to(atk_c()) <= ATK_R + 8.0:
		f["role"] = "atk"
		return
	var sl := sk_list()
	for k in sl.size():
		if p.distance_to(sk_c(k)) <= SK_R + 5.0:
			f["role"] = "skill"
			f["id"] = sl[k]
			return
	for ek in 4:
		if int(main.evi[main.EVI_K[ek]]) > 0 and main.evi_btn(ek).grow(4.0).has_point(p):
			main.ev3_use(main.EVI_K[ek])
			return
	# 2本目の指が地面に触れたら、拡大縮小と回転
	for o in fg:
		if o != id and (fg[o]["role"] == "world" or fg[o]["role"] == "wait"):
			fg[o]["role"] = "pinch"
			f["role"] = "pinch"
			var d: Vector2 = p - Vector2(fg[o]["p"])
			pin_d = maxf(20.0, d.length())
			pin_a = d.angle()
			pin_rot = 0.0
			pin_on = true
			main.hold_l = false
			main.atk_once = false
			main.moving = false
			main.nav.clear()
			return
	var v := vs()
	if p.x < v.x * 0.42 and main.stick_id == -1:
		f["role"] = "wait"      # なぞればスティック、すぐ離せばタップ
		return
	f["role"] = "world"
	ptr = p
	main._left_press(world(p))

func world(p: Vector2) -> Vector2:
	return main.inv_iso(main.get_canvas_transform().affine_inverse() * p)

func _drag(id: int, p: Vector2) -> void:
	if not fg.has(id):
		return
	var f: Dictionary = fg[id]
	f["p"] = p
	match String(f["role"]):
		"wait":
			if p.distance_to(f["o"]) > DEAD:
				f["role"] = "stick"
				main.stick_id = id
				main.stick_o = f["o"]
				main.stick_p = p
				main.hold_l = false
		"stick":
			# 大きく動かしたら、台座のほうが指についてくる
			var d: Vector2 = p - main.stick_o
			if d.length() > STICK_R:
				main.stick_o = p - d.normalized() * STICK_R
			main.stick_p = p
		"world":
			ptr = p
		"pinch":
			var a := []
			for o in fg:
				if fg[o]["role"] == "pinch":
					a.append(fg[o]["p"])
			if a.size() >= 2:
				var dv: Vector2 = Vector2(a[1]) - Vector2(a[0])
				var nd := maxf(20.0, dv.length())
				main.zoom_to = clampf(main.zoom_to * nd / pin_d, 0.95, 2.1)
				pin_d = nd
				var da := angle_difference(pin_a, dv.angle())
				# 指番号の並びが変わっても、半回転とは数えない
				if absf(da) < 1.0:
					pin_rot += da
					if absf(pin_rot) > 0.2 and main.v25 != null and main.v25.hq:
						main.v25.cyaw += da
				pin_a = dv.angle()

func _up(id: int, p: Vector2, canceled: bool) -> void:
	if not fg.has(id):
		return
	var f: Dictionary = fg[id]
	fg.erase(id)
	match String(f["role"]):
		"stick":
			main.stick_id = -1
			main.moving = false
			main.ptarget = main.ppos
		"wait":
			if not canceled and float(f["t"]) < 0.4:
				ptr = p
				main._left_press(world(p))
				main.hold_l = false
		"world":
			main.hold_l = false
		"skill":
			if canceled:
				return
			var d: Vector2 = p - Vector2(f["o"])
			if f.has("aim"):
				# 引っぱってから真ん中へ戻したら、取りやめ
				if d.length() >= AIM_MIN:
					cast(f["id"], aim_at(f))
			elif not f.has("fired"):
				cast(f["id"], auto_target(10.0))
		"pinch":
			for o in fg:
				if fg[o]["role"] == "pinch":
					fg[o]["role"] = "ui"
			pin_on = false

func _top(k: int) -> void:
	main.menu_open = false if k != 4 else not main.menu_open
	match k:
		0:
			main.inv_open = true
		1:
			main.char_open = true
		2:
			main._auto_cycle()
		3:
			main.use_portal()
	if k < 2:
		sel = Vector2(-999, -999)
		main.moving = false
		reset()

func _panel_down(p: Vector2) -> void:
	if close_rect().grow(6.0).has_point(p):
		close_all()
		return
	var cur := item_at(sel)
	if not cur.is_empty():
		var n: int = cur[1].size()
		for k in n:
			if act_rect(k, n).grow(4.0).has_point(p):
				_do_act(sel, cur[1][k][1])
				return
	var it := item_at(p)
	if not it.is_empty():
		var c: Vector2 = Rect2(it[0]).get_center()
		if c.distance_to(sel) < 2.0 and it[1].size() > 0 and not main.char_open:
			_do_act(sel, it[1][0][1])      # もう一度タップしたら、先頭のボタンと同じ
		else:
			sel = c
		return
	sel = Vector2(-999, -999)
	# 画面の外をタップしたら閉じる
	if not panel().has_point(p) and not (main.shop_open and main.shop_panel().has_point(p)):
		close_all()
		return
	if main.merc_open:
		main._merc_click(p)
	elif main.acfg_open:
		main._ac_click(p)
	else:
		# 小さいボタンは、少し外れても押せるようにする
		_ui_click(_snap(p), MOUSE_BUTTON_LEFT)

## 近くに小さいボタンがあれば、その真ん中へ寄せる
func _snap(p: Vector2) -> Vector2:
	var rs: Array = []
	if main.char_open:
		for i in 4:
			rs.append(main.char_stat_btn(i))
	elif main.inv_open:
		for t in 5:
			rs.append(main.bag_tab(t))
			if main.stash_open:
				rs.append(main.stash_tab(t))
		rs.append(main.bag_sort_btn())
		if main.shop_open:
			rs.append(main.sell_button())
			rs.append(main.bb_button())
			for i in 4:
				rs.append(main.shop_pot(i))
		elif not main.stash_open:
			rs.append(main.best_btn())
			rs.append(main.tidy_btn())
	var best := p
	var bd := 16.0
	for r in rs:
		if r.has_point(p):
			return p
		var q: Vector2 = p.clamp(r.position, r.end)
		if q.distance_to(p) < bd:
			bd = q.distance_to(p)
			best = r.get_center()
	return best

# ---------- 狙いと技 ----------
## いちばん近い、壁の向こうでない敵。いなければ向いている方向
func auto_target(r: float) -> Vector2:
	if main.atk_target >= 0 and main.atk_target < main.e_alive.size() and main.e_alive[main.atk_target] == 1:
		var tp: Vector2 = main.e_pos[main.atk_target]
		if tp.distance_to(main.ppos) < r and main._los(main.ppos, tp):
			return tp
	var best: Vector2 = main.ppos + main.last_dir * 5.0
	var bd := r
	for i in main.query(main.ppos, r):
		var d: float = main.e_pos[i].distance_to(main.ppos)
		if main.e_alive[i] == 1 and d < bd and main._los(main.ppos, main.e_pos[i]):
			bd = d
			best = main.e_pos[i]
	if not main.boss.is_empty() and main.boss["alive"]:
		var b: Vector2 = main.boss["p"]
		if b.distance_to(main.ppos) - 1.0 < bd and main._los(main.ppos, b):
			best = b
	return best

func has_target(r: float) -> bool:
	return auto_target(r) != main.ppos + main.last_dir * 5.0

func aim_at(f: Dictionary) -> Vector2:
	var d: Vector2 = Vector2(f["p"]) - Vector2(f["o"])
	var far := clampf((d.length() - AIM_MIN) / 90.0, 0.0, 1.0)
	var g: Vector2 = main.inv_iso(main.iso(main.ppos) + d.normalized() * 60.0) - main.ppos
	return main.ppos + g.normalized() * lerpf(2.0, 9.0, far)

func cast(id: String, at: Vector2) -> void:
	if main.php <= 0.0 or main.leap_t > 0.0:
		return
	if main.sk_right != id:
		main.sk_right = id
		main._class_skills()
	if main.cds[1] <= 0.0:
		main.use_skill(1, at)

## 近くの村人・倉庫・ワープ。画面下に大きなボタンで出す
func context() -> Dictionary:
	if main.mode != "":
		return {}
	var out := {}
	var bd := 3.2
	for n in main.npcs:
		var d: float = Vector2(n["p"]).distance_to(main.ppos)
		if d < bd:
			bd = d
			out = {"p": n["p"], "wp": false, "t": KIND_T.get(n["kind"], "倉庫を開く"), "n": n["name"]}
	if main.wp_pos().distance_to(main.ppos) < minf(bd, 2.4):
		out = {"p": main.wp_pos(), "wp": true, "t": "ワープする", "n": "ワープポイント"}
	return out

## 毎フレーム：スティック・押しっぱなしのボタン
func update(dt: float) -> void:
	hint_t = maxf(0.0, hint_t - dt)
	for id in fg:
		fg[id]["t"] = float(fg[id]["t"]) + dt
	if main._ui_blocks():
		if main.stick_id != -1:
			main.moving = false
		main.stick_id = -1
		main.hold_l = false
		for id in fg:
			fg[id]["role"] = "ui"
		return
	if main.stick_id != -1:
		var d: Vector2 = main.stick_p - main.stick_o
		if d.length() > 10.0:
			var g: Vector2 = main.inv_iso(main.iso(main.ppos) + d.normalized() * 60.0) - main.ppos
			main.last_dir = g.normalized()
			main.ptarget = main.ppos + main.last_dir * 2.2
			main.nav.clear()
			main.moving = true
			main.atk_target = -1
			main.atk_boss = false
			main.atk_once = false
		else:
			main.moving = false
	if main.php <= 0.0 or main.leap_t > 0.0:
		return
	for id in fg:
		var f: Dictionary = fg[id]
		if f["role"] == "atk":
			var tp := auto_target(10.0)
			var ok := has_target(10.0)
			if not ok or main.ppos.distance_to(tp) <= main.attack_range() + (1.0 if (not main.boss.is_empty() and tp == main.boss["p"]) else 0.0):
				if main.stick_id == -1:
					main.moving = false
					main.nav.clear()
				if main.cds[0] <= 0.0:
					main.use_skill(0, tp)
			elif main.stick_id == -1:
				main.au_man = true
				main._nav_to(tp)
		elif f["role"] == "skill":
			if Vector2(f["p"]).distance_to(f["o"]) >= AIM_MIN:
				f["aim"] = true
			elif not f.has("aim") and float(f["t"]) > 0.25 and main.cds[1] <= 0.0:
				# 押しっぱなしは連発
				f["fired"] = true
				cast(f["id"], auto_target(10.0))

# ---------- 描画 ----------
func _btn(h: Control, r: Rect2, t: String, on: bool, font: Font, fs: int = 14) -> void:
	h._stone(r, Color(0.3, 0.19, 0.07, 0.96) if on else Color(0.12, 0.09, 0.07, 0.92), Color(1.0, 0.72, 0.3) if on else Color(0.5, 0.38, 0.2), 2.0)
	h.draw_string(font, Vector2(r.position.x, r.get_center().y + float(fs) * 0.36), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1.0, 0.92, 0.74))

func _bar(h: Control, r: Rect2, k: float, c: Color, t: String, font: Font) -> void:
	h.draw_rect(r, Color(0.03, 0.02, 0.02, 0.9))
	h.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), c)
	h.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y * 0.4)), Color(1, 1, 1, 0.12))
	h.draw_rect(r, Color(0.5, 0.38, 0.2), false, 1.5)
	if t != "":
		h.draw_string_outline(font, Vector2(r.position.x, r.get_center().y + 5.0), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, 4, Color(0, 0, 0, 0.9))
		h.draw_string(font, Vector2(r.position.x, r.get_center().y + 5.0), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color(1, 0.96, 0.9))

func _round(h: Control, c: Vector2, r: float, on: bool, edge: Color) -> void:
	h.draw_circle(c, r + 3.0, Color(0, 0, 0, 0.45))
	h.draw_circle(c, r, Color(0.24, 0.15, 0.07, 0.95) if on else Color(0.09, 0.065, 0.05, 0.82))
	h.draw_arc(c, r, 0.0, TAU, 40, edge, 3.0, true)

## 遊んでいる間の画面（PC版の下のパネルの代わり）
func draw(h: Control, v: Vector2, font: Font) -> void:
	# 左上：名前・体力・魔力・経験値
	h._stone(Rect2(8, 8, 378, 90), Color(0.05, 0.04, 0.035, 0.88), Color(0.42, 0.32, 0.18), 2.0)
	h.draw_string(font, Vector2(20, 28), "%s  Lv %d" % [main.Heroes.CLASSES[main.cls]["name"], main.plvl], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.97, 0.88, 0.66))
	h.draw_string(font, Vector2(200, 28), "金貨 %dG" % main.gold, HORIZONTAL_ALIGNMENT_RIGHT, 174, 15, Color(0.91, 0.75, 0.42))
	_bar(h, Rect2(18, 36, 358, 24), main.php / maxf(1.0, main.pmaxhp), Color(0.66, 0.09, 0.07), "%d / %d" % [mini(int(ceil(main.php)), int(main.pmaxhp)), int(main.pmaxhp)], font)
	_bar(h, Rect2(18, 63, 358, 18), main.pmp / maxf(1.0, main.pmaxmp), Color(0.12, 0.27, 0.72), "%d / %d" % [int(main.pmp), int(main.pmaxmp)], font)
	_bar(h, Rect2(18, 85, 358, 7), main.pxp / maxf(1.0, main.xp_need(main.plvl)), Color(0.82, 0.65, 0.3), "", font)
	var pts: bool = main.stat_pts > 0 or main.skill_pts > 0
	for k in TOP.size():
		var on: bool = (k == 2 and main.auto_mode > 0) or (k == 4 and main.menu_open)
		_btn(h, top_btn(k), TOP[k], on, font, 14)
	if pts:
		h.draw_circle(top_btn(1).position + Vector2(62, 6), 8.0, Color(1.0, 0.82, 0.2))
	if main._ui_blocks():
		return
	# スティック
	if main.stick_id != -1:
		h.draw_circle(main.stick_o, STICK_R, Color(0, 0, 0, 0.22))
		h.draw_arc(main.stick_o, STICK_R, 0.0, TAU, 48, Color(0.95, 0.8, 0.5, 0.6), 3.0, true)
		h.draw_circle(main.stick_p, 34.0, Color(0.95, 0.8, 0.5, 0.55))
	else:
		var sc := Vector2(150.0, v.y - 140.0)
		h.draw_arc(sc, STICK_R, 0.0, TAU, 48, Color(0.95, 0.8, 0.5, 0.22), 2.0, true)
		h.draw_circle(sc, 30.0, Color(0.95, 0.8, 0.5, 0.14))
	# 攻撃と技
	var held := {}
	for id in fg:
		if fg[id]["role"] == "atk":
			held["atk"] = true
		elif fg[id]["role"] == "skill":
			held[fg[id]["id"]] = fg[id]
	var ac := atk_c()
	_round(h, ac, ATK_R, held.has("atk"), Color(0.95, 0.72, 0.36))
	h._skico(Rect2(ac - Vector2(46, 46), Vector2(92, 92)), String(main.skills[0]["id"]))
	_cool(h, ac, ATK_R, 0)
	var sl := sk_list()
	for k in sl.size():
		var c := sk_c(k)
		var id: String = sl[k]
		var col: Color = main.sk_color(id)
		_round(h, c, SK_R, held.has(id), col)
		var low: bool = main.pmp < main.sk_mana(id, main.sk_level(id))
		h._skico(Rect2(c - Vector2(28, 28), Vector2(56, 56)), id, Color(0.4, 0.4, 0.6, 0.8) if low else Color(1, 1, 1))
		_cool(h, c, SK_R, 1)
		var nm: String = main.SkData.SK[id]["n"]
		h.draw_string_outline(font, Vector2(c.x - 60, c.y + SK_R - 2.0), nm, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, 4, Color(0, 0, 0, 0.9))
		h.draw_string(font, Vector2(c.x - 60, c.y + SK_R - 2.0), nm, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color(1.0, 0.92, 0.76))
	# 狙いの線
	for id in held:
		if held[id] is Dictionary and held[id].has("aim"):
			var f: Dictionary = held[id]
			var xf: Transform2D = main.get_canvas_transform()
			var a: Vector2 = xf * main.iso(main.ppos)
			var cancel: bool = Vector2(f["p"]).distance_to(f["o"]) < AIM_MIN
			if cancel:
				h.draw_string_outline(font, Vector2(f["o"].x - 80, f["o"].y - 56), "離すと取りやめ", HORIZONTAL_ALIGNMENT_CENTER, 160, 15, 5, Color(0, 0, 0, 0.9))
				h.draw_string(font, Vector2(f["o"].x - 80, f["o"].y - 56), "離すと取りやめ", HORIZONTAL_ALIGNMENT_CENTER, 160, 15, Color(1, 0.7, 0.6))
			else:
				var b: Vector2 = xf * main.iso(aim_at(f))
				h.draw_line(a, b, Color(1.0, 0.85, 0.45, 0.75), 5.0, true)
				h.draw_arc(b, 24.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.45, 0.95), 4.0, true)
	# ポーション
	for k in 4:
		var n: int = main.pots[main.POT_T[k]]
		if k >= 2 and n <= 0:
			continue
		var c := pot_c(k)
		_round(h, c, POT_R, false, [Color(0.85, 0.25, 0.2), Color(0.3, 0.5, 1.0), Color(0.75, 0.4, 0.95), Color(1.0, 0.5, 0.3)][k])
		var tx: Texture2D = main.hud_tex("pot%d" % k)
		if tx != null:
			h.draw_texture_rect(tx, Rect2(c - Vector2(25, 25), Vector2(50, 50)), false, Color(1, 1, 1) if n > 0 else Color(0.35, 0.35, 0.35, 0.7))
		var pcd: float = main.pot_cd[main.POT_T[k]]
		if pcd > 0.0:
			h.draw_arc(c, POT_R - 5.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(pcd / (4.0 if k < 2 else 6.0), 0.0, 1.0), 32, Color(1, 1, 1, 0.75), 5.0)
		h.draw_string_outline(font, c + Vector2(4, 34), str(n), HORIZONTAL_ALIGNMENT_RIGHT, 30, 17, 5, Color(0, 0, 0, 0.95))
		h.draw_string(font, c + Vector2(4, 34), str(n), HORIZONTAL_ALIGNMENT_RIGHT, 30, 17, Color(1, 1, 1) if n > 0 else Color(0.6, 0.55, 0.5))
	var cx := context()
	if not cx.is_empty():
		_btn(h, ctx_rect(), String(cx["t"]), true, font, 20)
	if hint_t > 0.0 and not main.title_open:
		var al := minf(1.0, hint_t)
		for l in [["左側をなぞる：移動", Vector2(20, v.y - 236.0), 260.0], ["地面や敵をタップ：歩く・攻撃", Vector2(v.x * 0.5 - 200.0, v.y - 262.0), 400.0], ["技ボタンは引っぱると狙える", Vector2(v.x - 350.0, v.y - 440.0), 330.0]]:
			h.draw_string_outline(font, l[1], l[0], HORIZONTAL_ALIGNMENT_CENTER, l[2], 17, 6, Color(0, 0, 0, 0.85 * al))
			h.draw_string(font, l[1], l[0], HORIZONTAL_ALIGNMENT_CENTER, l[2], 17, Color(1.0, 0.9, 0.62, al))

func _cool(h: Control, c: Vector2, r: float, slot: int) -> void:
	if main.cds[slot] > 0.0:
		var k: float = clampf(main.cds[slot] / maxf(float(main.skills[slot]["cd"]), 0.01), 0.0, 1.0)
		h.draw_arc(c, r - 5.0, -PI * 0.5, -PI * 0.5 + TAU * k, 40, Color(0.55, 0.75, 1.0, 0.9), 6.0)

## 開いている画面の上に重ねる：閉じるボタンと、選んだ品物のボタン
func draw_top(h: Control, _v: Vector2, font: Font) -> void:
	if panel().size.x <= 0.0 or main.pause_open:
		return
	var cr := close_rect()
	h._stone(cr, Color(0.35, 0.08, 0.06, 0.98), Color(1.0, 0.62, 0.45), 3.0)
	var cc := cr.get_center()
	h.draw_line(cc - Vector2(12, 12), cc + Vector2(12, 12), Color(1, 0.92, 0.85), 5.0, true)
	h.draw_line(cc + Vector2(-12, 12), cc + Vector2(12, -12), Color(1, 0.92, 0.85), 5.0, true)
	var it := item_at(sel)
	if it.is_empty():
		return
	h.draw_rect(Rect2(it[0]).grow(3.0), Color(1.0, 0.85, 0.4), false, 3.0)
	var n: int = it[1].size()
	for k in n:
		_btn(h, act_rect(k, n), String(it[1][k][0]), k == 0, font, 19)
