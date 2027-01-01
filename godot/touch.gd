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
const KIND_T := {"elder": "話す", "shop": "店を開く", "heal": "回復してもらう", "smith": "鍛冶屋を開く", "trader": "取引所を開く", "villager": "話す", "guard": "話す（地図を買う）", "coach": "馬車に乗る"}

var main
var fg := {}               # 指番号 → {role, o, p, t, ...}
var ptr := Vector2.ZERO    # 世界を触っている指の位置（画面座標）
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
	return vs() - Vector2(114.0 + main.ph.inr, 118.0)

func sk_c(k: int) -> Vector2:
	# 内側に4つ、外側に3つ。親指をすべらせるだけで届く並び
	var a: float = deg_to_rad(176.0 + float(k) * 32.5) if k < 4 else deg_to_rad(188.0 + float(k - 4) * 23.0)
	return atk_c() + Vector2.from_angle(a) * (166.0 if k < 4 else 262.0)

## 骸の鎖のボタン（近接の武器のとき）
func ch_c() -> Vector2:
	return atk_c() + Vector2(62.0, -242.0)

func pot_c(k: int) -> Vector2:
	var v := vs()
	return Vector2(v.x - main.ph.inr - 462.0 - float(k % 2) * 88.0, v.y - 54.0 - float(k / 2) * 86.0)

## 文字の大きさの設定に合わせて、左上の表示も大きさを変える
func K() -> float:
	return clampf(main.ph.S, 0.9, 1.35)

func st_rect() -> Rect2:
	return Rect2(6.0 + main.ph.inl, 6.0, 180.0 * K(), 44.0 * K())

func _mercs() -> Array:
	var o: Array = []
	for a in main.mact:
		if not a.has("remote") and o.size() < 4:
			o.append(a)
	return o

func merc_rect(i: int) -> Rect2:
	var r := st_rect()
	return Rect2(r.position.x, st_ic().end.y + 3.0 + float(i) * 19.0 * K(), r.size.x, 18.0 * K())

## 受けている効果のアイコンの段（体力のすぐ下）
func st_ic() -> Rect2:
	var r := st_rect()
	return Rect2(r.position.x, r.end.y + 3.0, r.size.x, r.size.x / 6.0 - 3.0 + (r.size.x / 6.0 + 1.0 if main.stat_icons().rows > 1 else 0.0))

## 三本線（メニュー）と、ふきだし（チャット）
func ham() -> Rect2:
	return Rect2(st_rect().end.x + 8.0, 6.0, 56.0, 48.0)
func say_btn() -> Rect2:
	return Rect2(ham().end.x + 8.0, 6.0, 56.0, 48.0)

## チャットの窓の上の端：傭兵と、精霊の品のボタンの下
func chat_y() -> float:
	var y := st_ic().end.y + 8.0
	var n := _mercs().size()
	if n > 0:
		y = merc_rect(n - 1).end.y + 6.0
	return maxf(y, 62.0 + float(evi_n()) * 40.0)

func evi_n() -> int:
	var n := 0
	for k in main.EVI_K:
		if int(main.evi[k]) > 0:
			n += 1
	return n

func evi_rect(k: int) -> Rect2:
	var n := 0
	for i in k:
		if int(main.evi[main.EVI_K[i]]) > 0:
			n += 1
	return Rect2(ham().position.x, 60.0 + float(n) * 40.0, 210.0, 36.0)

# ---- 三本線を押すと出るメニュー
var menu := false
func menu_list() -> Array:
	var tp: bool = main.tp_on()
	return [["持ち物", func(): main.inv_open = true], ["能力・技" + ("（点あり）" if main.stat_pts > 0 or main.skill_pts > 0 else ""), func(): main.char_open = true],
		["傭兵", func(): main.merc_open = true], ["オート：" + String(main.AUTO_N[main.auto_mode]), func(): main._auto_cycle()],
		["門（村と行き来）", func(): main.use_portal()], ["取引所・記録など", func(): main.wu.open("hub")],
		["地図：" + ["小", "大", "なし"][main.mm_big], func(): main.mm_big = (main.mm_big + 1) % 3], ["視点：" + ("完全3D" if tp else "見下ろし"), func(): main.view_toggle()],
		["視点を正面に戻す", func(): main.view_reset()], ["設定・そのほか", func(): main.pause_open = true]]

func menu_rect() -> Rect2:
	return Rect2(ham().position.x, 60.0, 452.0, 5.0 * 62.0 + 74.0)
func menu_btn(i: int) -> Rect2:
	var r := menu_rect()
	return Rect2(r.position.x + 10.0 + float(i % 2) * 218.0, r.position.y + 10.0 + float(i / 2) * 62.0, 212.0, 56.0)
func menu_x() -> Rect2:
	var r := menu_rect()
	return Rect2(r.position.x + 10.0, r.end.y - 62.0, r.size.x - 22.0, 52.0)

## メニューが開いている間の1回の指。外側を押しても閉じる
func _menu_tap(p: Vector2) -> void:
	var l := menu_list()
	for i in l.size():
		if menu_btn(i).grow(3.0).has_point(p):
			if not i in [3, 6]:        # オートと地図は、続けて切り替えられるように開いたまま
				menu = false
			(l[i][1] as Callable).call()
			if main.snd != null:
				main.sfx("equip")
			if main._ui_blocks():
				main.moving = false
				reset()
			return
	if not menu_rect().has_point(p) or menu_x().has_point(p):
		menu = false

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

func close_all() -> void:
	menu = false
	main.wp_open = false
	main.merc_open = false
	main.acfg_open = false
	main.char_open = false
	main.quest_open = false
	main.inv_open = false
	main.shop_open = false
	main.stash_open = false
	main.page = ""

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
	if ham().grow(4.0).has_point(p):
		menu = not menu
		return
	if menu:
		_menu_tap(p)
		return
	if say_btn().grow(4.0).has_point(p):
		if main.talk.shown() and bool(main.gs.get("chatfade", true)):
			main.talk.sleep()
		else:
			main.talk.wake()
		return
	if main.stat_icons().tap(p):
		return
	for k in 4:
		if (k < 2 or int(main.pots[main.POT_T[k]]) > 0) and p.distance_to(pot_c(k)) <= POT_R + 6.0:
			main.drink_pot(main.POT_T[k])
			f["pot"] = k
			return
	if main.minimap != null and main.mm_press(p):
		f["role"] = "map"
		return
	var sb: Array = main.chs.btns()
	for k in sb.size():
		if main.sc_btn(k).has_point(p):
			sb[k][1].call()
			return
	if main.talk.shown() and main.talk.grip_r().has_point(p):
		f["role"] = "grip"
		main.talk.grip = true
		return
	if main.talk.hit(p):
		f["role"] = "chat"        # なぞるとさかのぼる、すぐ離せば押す
		return
	var cx := context()
	if not cx.is_empty() and ctx_rect().grow(6.0).has_point(p):
		main.npc_touch(cx["npc"])
		reset()
		return
	if main.hill.has_chain() and p.distance_to(ch_c()) <= 48.0:
		main.hill.chain(auto_target(9.0))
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
		if o != id and (fg[o]["role"] in ["world", "look"] or (fg[o]["role"] == "wait" and not main.tp_on())) and not (main.tp_on() and p.x < vs().x * 0.34 and p.y > vs().y * 0.42):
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
	if main.stick_id == -1 and (p.x < v.x * 0.42 if not main.tp_on() else (p.x < v.x * 0.34 and p.y > v.y * 0.42)):
		f["role"] = "wait"      # なぞればスティック、すぐ離せばタップ
		return
	if not main.tp_on() and main.stick_id == -1 and main.talk.rect().has_point(p):
		f["role"] = "wait"
		return
	if main.tp_on():
		f["role"] = "look"       # なぞると見回す、すぐ離せばタップ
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
		"look":
			if f.has("mv") or p.distance_to(f["o"]) > 12.0:
				var lp: Vector2 = f.get("mv", p)
				f["mv"] = p
				main.v25.t3.turn(p - lp, 0.0052)
		"map":
			if main.mm_drag:
				main.mm_slide(p)
		"grip":
			main.talk.grip_to(p)
		"chat":
			main.talk.wheel(f["o"], (p.y - float(f.get("cy", f["o"].y))) / 24.0)
			f["cy"] = p.y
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
				if main.tp_on():
					main.view_zoom(pin_d / nd)
				else:
					main.view_zoom(pin_d / nd)
				pin_d = nd
				var da := angle_difference(pin_a, dv.angle())
				# 指番号の並びが変わっても、半回転とは数えない
				if absf(da) < 1.0:
					pin_rot += da
					if absf(pin_rot) > 0.2 and main.v25 != null and main.v25.hq and not main.tp_on():
						main.v25.cyaw += da
						main.keep_t = 0.8
				pin_a = dv.angle()

func _up(id: int, p: Vector2, canceled: bool) -> void:
	if not fg.has(id):
		return
	var f: Dictionary = fg[id]
	fg.erase(id)
	main.mm_drag = false
	match String(f["role"]):
		"stick":
			main.stick_id = -1
			main.moving = false
			main.ptarget = main.ppos
		"chat":
			if not canceled and p.distance_to(f["o"]) < 14.0:
				main.talk.click(p)
		"grip":
			main.talk.grip_end()
		"wait", "look":
			if not canceled and float(f["t"]) < 0.35 and not f.has("mv") and main.talk.rect().has_point(p) and main._npc_at(main.get_canvas_transform().affine_inverse() * p).is_empty() and main._pick_at(main.get_canvas_transform().affine_inverse() * p) == -1:
				main.talk.wake()         # 消えているチャットの所を押したら、見せる
			elif not canceled and float(f["t"]) < 0.35 and not f.has("mv"):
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
	var g: Vector2 = main.scr_dir(d)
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
		var d: float = main.npc_dist(n)
		if d < bd:
			bd = d
			out = {"p": n["p"], "npc": n, "wp": false, "t": KIND_T.get(n["kind"], "倉庫を開く"), "n": n["name"]}
	if main.wp_pos().distance_to(main.ppos) < minf(bd, 2.4):
		out = {"p": main.wp_pos(), "npc": main.wp_npc(), "wp": true, "t": "ワープする", "n": "ワープポイント"}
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
			var g: Vector2 = main.scr_dir(d)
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

func _round(h: Control, c: Vector2, r: float, on: bool, edge: Color) -> void:
	h.draw_circle(c, r + 3.0, Color(0, 0, 0, 0.45))
	h.draw_circle(c, r, Color(0.24, 0.15, 0.07, 0.95) if on else Color(0.09, 0.065, 0.05, 0.82))
	h.draw_arc(c, r, 0.0, TAU, 40, edge, 3.0, true)

## 遊んでいる間の画面（PC版の下のパネルの代わり）
func draw(h: Control, v: Vector2, font: Font) -> void:
	# 左上のすみ：体力・魔力・経験値と、傭兵の体力（小さく）
	var kk := K()
	var r := st_rect()
	h.draw_rect(r, Color(0.03, 0.022, 0.018, 0.62))
	h.draw_rect(r, Color(0.42, 0.32, 0.18, 0.8), false, 1.5)
	var fs := int(13.0 * kk)
	_txt(h, font, r.position + Vector2(5.0, 12.5 * kk), "Lv %d" % main.plvl, fs, Color(0.97, 0.88, 0.66), 0.0, 0)
	_txt(h, font, r.position + Vector2(0.0, 12.5 * kk), "%dG" % main.gold, fs, Color(0.91, 0.75, 0.42), r.size.x - 5.0, 2)
	_mini(h, font, Rect2(r.position + Vector2(4, 16.0 * kk), Vector2(r.size.x - 8.0, 13.0 * kk)), main.php / maxf(1.0, main.pmaxhp), Color(0.70, 0.10, 0.08), "%d / %d" % [mini(int(ceil(main.php)), int(main.pmaxhp)), int(main.pmaxhp)], int(12.0 * kk))
	_mini(h, font, Rect2(r.position + Vector2(4, 30.0 * kk), Vector2(r.size.x - 8.0, 8.0 * kk)), main.pmp / maxf(1.0, main.pmaxmp), Color(0.16, 0.34, 0.85), "", fs)
	_mini(h, font, Rect2(r.position + Vector2(4, 39.5 * kk), Vector2(r.size.x - 8.0, 2.5 * kk)), main.pxp / maxf(1.0, main.xp_need(main.plvl)), Color(0.82, 0.65, 0.3), "", fs)
	main.stat_icons().draw(h, font, st_ic().position, st_ic().size.x / 6.0 - 3.0, 6, int(12.0 * kk), st_ic().size.x / 6.0 + 1.0)
	var ms := _mercs()
	for i in ms.size():
		var q := merc_rect(i)
		var a: Dictionary = ms[i]
		var dead: bool = a["dead"]
		h.draw_rect(q, Color(0.03, 0.022, 0.018, 0.55))
		_txt(h, font, q.position + Vector2(5.0, 13.0 * kk), String(a["name"]), int(12.0 * kk), Color(0.6, 0.5, 0.46) if dead else Color(0.93, 0.87, 0.74), 84.0 * kk, 0)
		_mini(h, font, Rect2(q.position + Vector2(90.0 * kk, 4.0 * kk), Vector2(q.size.x - 94.0 * kk, 10.0 * kk)), 0.0 if dead else float(a["hp"]) / maxf(1.0, float(a["max"])), Color(0.24, 0.58, 0.24), "復帰まち" if dead else "", int(10.0 * kk))
	# 三本線と、ふきだし
	var hb := ham()
	_btn(h, hb, "", menu, font)
	for i in 3:
		h.draw_rect(Rect2(hb.position + Vector2(14, 13 + i * 10), Vector2(28, 4)), Color(0.97, 0.87, 0.62))
	if main.stat_pts > 0 or main.skill_pts > 0:
		h.draw_circle(hb.position + Vector2(50, 7), 7.0, Color(1.0, 0.82, 0.2))
	var sb := say_btn()
	_btn(h, sb, "", main.talk.shown(), font)
	var sc0 := Color(0.97, 0.87, 0.62)
	h.draw_rect(Rect2(sb.position + Vector2(13, 11), Vector2(30, 19)), sc0)
	h.draw_colored_polygon(PackedVector2Array([sb.position + Vector2(18, 29), sb.position + Vector2(28, 29), sb.position + Vector2(18, 38)]), sc0)
	for i in 3:
		h.draw_circle(sb.position + Vector2(21 + i * 7, 20.5), 2.0, Color(0.15, 0.1, 0.06))
	if main.talk.news():
		h.draw_circle(sb.position + Vector2(50, 7), 7.0, Color(1.0, 0.35, 0.25))
	if main._ui_blocks():
		return
	# スティック
	if main.stick_id != -1:
		h.draw_circle(main.stick_o, STICK_R, Color(0, 0, 0, 0.22))
		h.draw_arc(main.stick_o, STICK_R, 0.0, TAU, 48, Color(0.95, 0.8, 0.5, 0.6), 3.0, true)
		h.draw_circle(main.stick_p, 34.0, Color(0.95, 0.8, 0.5, 0.55))
	else:
		var sc := Vector2(150.0 + main.ph.inl, v.y - 140.0)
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
	if main.hill.has_chain():
		h._chain_ico(ch_c(), 42.0, font, "鎖")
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
		h.draw_string_outline(font, Vector2(c.x - 60, c.y + SK_R - 2.0), nm, HORIZONTAL_ALIGNMENT_CENTER, 120, 16, 5, Color(0, 0, 0, 0.9))
		h.draw_string(font, Vector2(c.x - 60, c.y + SK_R - 2.0), nm, HORIZONTAL_ALIGNMENT_CENTER, 120, 16, Color(1.0, 0.92, 0.76))
	# 狙いの線
	for id in held:
		if held[id] is Dictionary and held[id].has("aim"):
			var f: Dictionary = held[id]
			var xf: Transform2D = main.get_canvas_transform()
			var a: Vector2 = xf * main.iso(main.ppos)
			var cancel: bool = Vector2(f["p"]).distance_to(f["o"]) < AIM_MIN
			if cancel:
				h.draw_string_outline(font, Vector2(f["o"].x - 80, f["o"].y - 56), "離すと取りやめ", HORIZONTAL_ALIGNMENT_CENTER, 160, 20, 5, Color(0, 0, 0, 0.9))
				h.draw_string(font, Vector2(f["o"].x - 80, f["o"].y - 56), "離すと取りやめ", HORIZONTAL_ALIGNMENT_CENTER, 160, 20, Color(1, 0.7, 0.6))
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
		h.draw_string_outline(font, c + Vector2(4, 34), str(n), HORIZONTAL_ALIGNMENT_RIGHT, 30, 21, 5, Color(0, 0, 0, 0.95))
		h.draw_string(font, c + Vector2(4, 34), str(n), HORIZONTAL_ALIGNMENT_RIGHT, 30, 21, Color(1, 1, 1) if n > 0 else Color(0.6, 0.55, 0.5))
	var cx := context()
	if not cx.is_empty():
		_btn(h, ctx_rect(), String(cx["t"]), true, font, 25)
	if hint_t > 0.0 and not main.title_open:
		var al := minf(1.0, hint_t)
		for l in [["左側をなぞる：移動", Vector2(20 + main.ph.inl, v.y - 236.0), 260.0], ["ほかの場所をなぞる：向きを変える" if main.tp_on() else "地面や敵をタップ：歩く・攻撃", Vector2(v.x * 0.5 - 200.0, v.y - 262.0), 400.0], ["技ボタンは引っぱると狙える", Vector2(v.x - 420.0, v.y - 440.0), 400.0]]:
			h.draw_string_outline(font, l[1], l[0], HORIZONTAL_ALIGNMENT_CENTER, l[2], 21, 6, Color(0, 0, 0, 0.85 * al))
			h.draw_string(font, l[1], l[0], HORIZONTAL_ALIGNMENT_CENTER, l[2], 21, Color(1.0, 0.9, 0.62, al))

## ほかの物より手前に描く：開いたメニュー
func draw_menu(h: Control, font: Font) -> void:
	if not menu or main._ui_blocks():
		return
	var r := menu_rect()
	main.skin.panel(h, r, Color(0.07, 0.05, 0.04, 0.97), Color(0.52, 0.4, 0.22), true)
	var l := menu_list()
	for i in l.size():
		_btn(h, menu_btn(i), l[i][0], i == 3 and main.auto_mode > 0, font, 21)
	h._stone(menu_x(), Color(0.42, 0.1, 0.07, 0.97), Color(0.8, 0.6, 0.32), 2.0)
	h.draw_string(font, Vector2(menu_x().position.x, menu_x().get_center().y + 8.0), "✕ 閉じる", HORIZONTAL_ALIGNMENT_CENTER, menu_x().size.x, 23, Color(1.0, 0.92, 0.74))

func _txt(h: Control, font: Font, p: Vector2, t: String, fs: int, c: Color, w: float, al: int) -> void:
	h.draw_string_outline(font, p, t, al as HorizontalAlignment, w if w > 0.0 else -1.0, fs, 4, Color(0, 0, 0, 0.9))
	h.draw_string(font, p, t, al as HorizontalAlignment, w if w > 0.0 else -1.0, fs, c)

func _mini(h: Control, font: Font, r: Rect2, k: float, c: Color, t: String, fs: int) -> void:
	h.draw_rect(r, Color(0.02, 0.014, 0.012, 0.9))
	h.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), c)
	h.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y * 0.4)), Color(1, 1, 1, 0.14))
	if t != "":
		_txt(h, font, Vector2(r.position.x, r.get_center().y + float(fs) * 0.36), t, fs, Color(1, 0.96, 0.9), r.size.x, 1)

func _cool(h: Control, c: Vector2, r: float, slot: int) -> void:
	if main.cds[slot] > 0.0:
		var k: float = clampf(main.cds[slot] / maxf(float(main.skills[slot]["cd"]), 0.01), 0.0, 1.0)
		h.draw_arc(c, r - 5.0, -PI * 0.5, -PI * 0.5 + TAU * k, 40, Color(0.55, 0.75, 1.0, 0.9), 6.0)
