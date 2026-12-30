p='main.gd'; s=open(p).read()
def rep(a,b,n=1):
    global s
    assert s.count(a)>=1,(a[:90],s.count(a)); s=s.replace(a,b,n)
i=s.index('func _left_press(g: Vector2) -> void:'); j=s.index('func _set_mult(m: int)')
s=s[:i]+'''## 画面で指している敵を選ぶ。足元だけでなく体のどこを指しても当たる（主は -2、いなければ -1）
func _pick_at(ms: Vector2) -> int:
	var g := inv_iso(ms)
	var best := -1
	var bd := 1.0
	var h := 74.0 if hq_on else 56.0
	for i in query(g, 3.4):
		var f := iso(e_pos[i])
		var c := Geometry2D.get_closest_point_to_segment(ms, f, f + Vector2(0, -h))
		var d := ms.distance_to(c) / 27.0
		if d < bd:
			bd = d
			best = i
	if best < 0 and not boss.is_empty() and boss["alive"]:
		var bf := iso(boss["p"])
		if ms.distance_to(Geometry2D.get_closest_point_to_segment(ms, bf, bf + Vector2(0, -170.0))) < 58.0:
			best = -2
	return best

## 技の狙い：敵の体を指していればその敵、そうでなければ地面の位置
func _aim() -> Vector2:
	var ms := get_global_mouse_position()
	var k := _pick_at(ms)
	if k >= 0:
		return e_pos[k]
	if k == -2:
		return boss["p"]
	return inv_iso(ms)

var atk_boss := false        # 主を狙っている
var atk_once := false        # クリックで選んだ相手に、離しても1回は殴りに行く
var hold_l := false
var hold_r := false
var nav := PackedVector2Array()
var nav_goal := Vector2.ZERO
var nav_t := 0.0
var nav_pt := Vector2(-999, -999)
var wall_t := 0.0

func _left_press(g: Vector2) -> void:
	if _npc_click(g):
		return
	hold_l = true
	atk_boss = false
	atk_once = false
	if Input.is_key_pressed(KEY_SHIFT):
		return
	var k := _pick_at(get_global_mouse_position())
	atk_target = k if k >= 0 else -1
	atk_boss = k == -2
	atk_once = k != -1
	if k == -1:
		nav_t = 0.0
		_nav_to(g)

## 障害物をよけて歩く。見通せるときは直進、だめなら道を探す
func _nav_to(g: Vector2) -> void:
	if not walkable(g.x, g.y):
		# 壁や木を指したときは、いちばん近い歩ける所へ
		var bq := g
		var bd := 99.0
		for r in [0.6, 1.2, 2.0, 3.0]:
			for q in 16:
				var t: Vector2 = g + Vector2.from_angle(float(q) / 16.0 * TAU) * r
				if walkable(t.x, t.y) and t.distance_to(ppos) * 0.3 + r < bd:
					bd = t.distance_to(ppos) * 0.3 + r
					bq = t
			if bd < 99.0:
				break
		g = bq
	moving = true
	if _los_wide(ppos, g, 0.2):
		nav.clear()
		nav_goal = g
		ptarget = g
		nav_pt = g
		return
	if nav_t > 0.0 and nav_goal.distance_to(g) < 1.0 and not nav.is_empty():
		return
	nav_t = 0.18
	nav_goal = g
	nav = _nav_path(ppos, g)
	if nav.is_empty():
		ptarget = g
		nav_pt = g
	else:
		_nav_step()

func _nav_step() -> void:
	while nav.size() > 1 and nav[0].distance_to(ppos) < 0.35:
		nav.remove_at(0)
	var wp := nav[0]
	for k in range(mini(nav.size(), 14) - 1, 0, -1):
		if _los_wide(ppos, nav[k], 0.2):
			wp = nav[k]
			for q in k:
				nav.remove_at(0)
			break
	ptarget = wp
	nav_pt = wp

## 幅優先探索（最大4000マス）。届かないときは、いちばん近づける所まで
func _nav_path(from: Vector2, goal: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var st := int(floor(from.y)) * MW + int(floor(from.x))
	var gl := int(floor(goal.y)) * MW + int(floor(goal.x))
	var gx := int(floor(goal.x))
	var gy := int(floor(goal.y))
	var prev := {st: -1}
	var q := PackedInt32Array([st])
	var head := 0
	var best := st
	var bd := 1 << 30
	while head < q.size() and head < 4000:
		var c := q[head]
		head += 1
		var dd := absi(c % MW - gx) + absi(c / MW - gy)
		if dd < bd:
			bd = dd
			best = c
			if c == gl:
				break
		for o in [1, -1, MW, -MW]:
			var ni: int = c + o
			if ni < 0 or ni >= map.size() or map[ni] != 1 or prev.has(ni) or blk.has(ni):
				continue
			prev[ni] = c
			q.append(ni)
	if best == st:
		return out
	var k := best
	while k != st:
		out.append(Vector2(float(k % MW) + 0.5, float(k / MW) + 0.5))
		k = prev[k]
	out.reverse()
	if best == gl:
		out.append(goal)
	return out

## マウスの押しっぱなし・クリックでの移動と攻撃（毎フレーム）
func _update_mouse(dt: float, kb: bool) -> void:
	nav_t = maxf(0.0, nav_t - dt)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		hold_l = false
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		hold_r = false
	if _ui_blocks() or php <= 0.0:
		atk_once = false
		return
	if hold_r and cds[1] <= 0.0 and leap_t <= 0.0 and pmp >= float(skills[1]["mp"]):
		use_skill(1, _aim())
	if Input.is_key_pressed(KEY_E) and cds[2] <= 0.0 and leap_t <= 0.0 and pmp >= float(skills[2]["mp"]) and not touch_mode:
		use_skill(2, _aim())
	if leap_t > 0.0:
		return
	var held := hold_l and not ui_hold
	if held and (Input.is_key_pressed(KEY_SHIFT) or kb):
		# Shift または キー移動中：足を止めずに、指した方向へ攻撃
		if not kb:
			moving = false
		if cds[0] <= 0.0:
			use_skill(0, _aim())
		return
	if atk_target >= 0 and e_alive[atk_target] != 1:
		# 倒したら、押している間は近くの次の敵へ
		atk_target = -1
		atk_once = false
		if held:
			var k := _pick_at(get_global_mouse_position())
			if k < 0:
				var bd := 3.4
				for q in query(ppos, 3.4):
					var d: float = e_pos[q].distance_to(ppos)
					if d < bd and _los(ppos, e_pos[q]):
						bd = d
						k = q
			if k >= 0:
				atk_target = k
	if atk_boss and (boss.is_empty() or not boss["alive"]):
		atk_boss = false
		atk_once = false
	if (atk_target >= 0 or atk_boss) and (held or atk_once):
		var tp: Vector2 = boss["p"] if atk_boss else e_pos[atk_target]
		var rg := attack_range() + (1.0 if atk_boss else 0.0)
		if ppos.distance_to(tp) <= rg and _los(ppos, tp):
			moving = false
			nav.clear()
			if cds[0] <= 0.0:
				use_skill(0, tp)
				if not held:
					atk_once = false
		else:
			_nav_to(tp)
	elif held:
		_nav_to(inv_iso(get_global_mouse_position()))

func _ui_blocks() -> bool:
	return inv_open or char_open or wp_open or acfg_open or merc_open or pause_open or help_open or title_open or shop_open or stash_open or quest_open

'''+s[j:]

# _process の置き換え
i=s.index('	var hm := inv_iso(get_global_mouse_position())\n	var hbest := 1.1'); j=s.index('	# 矢印キーで移動（画面の向きに合わせて斜めのマップ上を歩く）',i)
s=s[:i]+'''	if not touch_mode:
		hover_e = maxi(-1, _pick_at(get_global_mouse_position()))
'''+s[j:]
rep('''		if Input.is_key_pressed(KEY_DOWN): kd.y += 1.0
''','''		if Input.is_key_pressed(KEY_DOWN): kd.y += 1.0
		if wasd():
			if Input.is_key_pressed(KEY_A): kd.x -= 1.0
			if Input.is_key_pressed(KEY_D): kd.x += 1.0
			if Input.is_key_pressed(KEY_W): kd.y -= 1.0
			if Input.is_key_pressed(KEY_S): kd.y += 1.0
''')
rep('''			moving = true
			atk_target = -1
			kb_move = true
	elif kb_move:
		kb_move = false
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			moving = false
''','''			moving = true
			atk_target = -1
			atk_boss = false
			atk_once = false
			nav.clear()
			kb_move = true
	elif kb_move:
		kb_move = false
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			moving = false
	if not touch_mode:
		_update_mouse(dt, kd != Vector2.ZERO)
	if absf(zoom_to - cam.zoom.x) > 0.001:
		var zz := lerpf(cam.zoom.x, zoom_to, 1.0 - exp(-10.0 * dt))
		cam.zoom = Vector2(zz, zz)
''')
rep('func _ui_blocks() -> bool:','''var zoom_to := 1.3
func wasd() -> bool:
	return int(gs["keymv"]) == 1

func _ui_blocks() -> bool:''')
rep('''		if ev.button_index == MOUSE_BUTTON_LEFT:
			_left_press(g)
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			use_skill(1, g)''','''		if ev.button_index == MOUSE_BUTTON_LEFT:
			_left_press(g)
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			hold_r = true
			use_skill(1, _aim())
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_to = clampf(zoom_to * 1.08, 0.95, 2.1)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_to = clampf(zoom_to / 1.08, 0.95, 2.1)''')
rep('		elif ev.keycode == KEY_A:\n			_auto_cycle()','		elif ev.keycode == KEY_R or (ev.keycode == KEY_A and not wasd()):\n			_auto_cycle()')
rep('			use_skill(2, inv_iso(get_global_mouse_position()))','			use_skill(2, _aim())')
rep('		elif ev.keycode == KEY_C or ev.keycode == KEY_S:','		elif ev.keycode == KEY_C or (ev.keycode == KEY_S and not wasd()):')
rep('		elif ev.keycode == KEY_W:\n','		elif ev.keycode == KEY_W and not wasd():\n')
# 設定
rep('"dmgin": 1.0, "ehp": 1.0,','"keymv": 1, "gsv": 2, "dmgin": 1.0, "ehp": 1.0,')
rep('	[["dmgin", "受けるダメージ"','	[["keymv", "キーでの移動", "c", [0, 1], ["矢印キーだけ", "WASD と 矢印"]], ["dmgin", "受けるダメージ"')
rep('var gs := {"vmode": 0,','var gs := {"vmode": 2,')
rep('''				if gs.has(k):
					gs[k] = j[k]
''','''				if gs.has(k):
					gs[k] = j[k]
			if int(j.get("gsv", 1)) < 2 and not OS.has_feature("mobile"):
				# PC版は最高画質(3D)を標準にした。古い設定は一度だけ切り替える
				gs["vmode"] = 2
				gs["gsv"] = 2
''')
rep('"最高画質（3D・試験）"','"最高画質（3D）"')
# 歩行：壁に体がめり込まない・進めないときは足踏みをやめる
i=s.index('	var d := ptarget - ppos\n	var l := d.length()\n	if l < 0.15:'); j=s.index('func _update_effects(dt: float)',i)
s=s[:i]+'''	if not nav.is_empty():
		if ptarget != nav_pt:
			nav.clear()      # 別の操作（オート・技など）が行き先を変えた
		else:
			_nav_step()
	var d := ptarget - ppos
	var l := d.length()
	if l < (0.1 if nav.size() <= 1 else 0.02):
		if nav.size() > 1:
			nav.remove_at(0)
		else:
			nav.clear()
			moving = false
		return
	last_dir = d / l
	face = (iso(ppos + d / l) - iso(ppos)).angle()
	var step := minf(l, 5.5 * (1.0 + float(pst.get("mspd", 0.0)) / 100.0) * (0.5 if p_slow > 0.0 else 1.0) * (1.4 if float(ev3t["horse"]) > 0.0 else 1.0) * dt)
	var p0 := ppos
	var nx := ppos + d / l * step
	var B := 0.2
	if walkable(nx.x + signf(d.x) * B, ppos.y) or not walkable(ppos.x + signf(d.x) * B * 0.5, ppos.y) and walkable(nx.x, ppos.y):
		ppos.x = nx.x
	if walkable(ppos.x, nx.y + signf(d.y) * B) or not walkable(ppos.x, ppos.y + signf(d.y) * B * 0.5) and walkable(ppos.x, nx.y):
		ppos.y = nx.y
	if ppos.distance_to(p0) < step * 0.12:
		wall_t += dt
		if wall_t > 0.12 and not hold_l and not kb_move:
			moving = false
			nav.clear()
	else:
		wall_t = 0.0

'''+s[j:]
# ヘルプ
rep('["左クリック", "移動 ／ 敵を攻撃 ／ 村人・倉庫・ワープポイントを使う（長押しで移動し続ける）"], ["右クリック", "右ボタンの技を使う"], ["E", "もう一つの技を使う"],',
 '["左クリック", "移動（壁は自動でよける）／ 敵を攻撃 ／ 村人・倉庫を使う（長押しで続ける）"], ["右クリック ／ E", "技を使う（長押しで連発。敵の体のどこを指しても狙える）"], ["W A S D ／ 矢印", "移動。動きながら左クリックで攻撃（設定で矢印だけにもできる）"], ["Shift＋左クリック", "その場で攻撃"], ["ホイール ／ 中ボタン", "ホイールで拡大縮小、中ボタンを押しながら動かすと視点を回転（Homeで戻す）"],')
rep('["1〜4 ／ Q ／ W", "ベルトのポーション（1生命・2マナ・3活力・4大生命。Q=生命 W=マナ）"]','["1〜4 ／ Q", "ベルトのポーション（1生命・2マナ・3活力・4大生命。Q=生命）"]')
rep('["I ／ C ／ S", "持ち物 ／ 能力 ／ 技"]','["I ／ C", "持ち物 ／ 能力・技"]')
open(p,'w').write(s)
