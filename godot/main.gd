extends Node2D
## 墜ちた聖域 Godot版 — 移行の土台（フェーズ1：職業7種とスキルの動き）
## ・アイソメ表示（Web版と同じ TW=64 / TH=32、座標は「マス」単位）
## ・敵は MultiMesh で一括描画。敵の更新は4分割。当たり判定は空間グリッドで高速化
## ・操作: 左クリック=移動/攻撃（敵をクリックで攻撃）  右クリック=スキル1  Eキー=スキル2
##        F1〜F7 / Tab=職業切替  1〜0=敵の倍率(×1〜×10)

const Heroes = preload("res://heroes.gd")
const Items = preload("res://items.gd")
const Areas = preload("res://areas.gd")
const TW := 64.0
const TH := 32.0
const MW := 120
const MH := 120
const BASE_ENEMIES := 60
const WALK_SPEED := 6.0
const ENEMY_SPEED := 2.6
const AGGRO := 14.0
const ENEMY_SLICES := 4
const GC := 3.0

var map := PackedByteArray()
var rng := RandomNumberGenerator.new()

# プレイヤー
var cls := "warrior"
var skills: Array = []
var ppos := Vector2.ZERO
var ptarget := Vector2.ZERO
var moving := false
var face := 0.0
var php := 1000.0
var pmp := 600.0
var pmaxhp := 1000.0
var pmaxmp := 600.0
var swing_t := 0.0
var cds := [0.0, 0.0, 0.0]
var kills := 0
var atk_target := -1
var leap_t := 0.0
var leap_from := Vector2.ZERO
var leap_to := Vector2.ZERO
var orbit_t := 0.0
var orbit_n := 0
var orbit_dmg := 0.0
var orbit_tick := 0.0

# 敵
var e_pos := PackedVector2Array()
var e_hp := PackedFloat32Array()
var e_alive := PackedByteArray()
var e_slow := PackedFloat32Array()
var e_count := 0
var mult := 1
var slice := 0
var g_w := 0
var g_head := PackedInt32Array()
var g_next := PackedInt32Array()

# 演出・飛び道具
var projs: Array = []
var rings: Array = []
var pillars: Array = []
var rifts: Array = []

var mm: MultiMesh
var mmi: MultiMeshInstance2D
var buf := PackedFloat32Array()
var floor_layer: TileMapLayer
var cam: Camera2D
var hud: Control
var actors: Node2D
var fps_avg := 60.0
var shot_path := ""
var shot_after := -1.0
var t_total := 0.0
var script_actions := ""
var near_n := 0
# 階層・村・ボス
var floor_no := 1
var diff := 0
var rooms_list: Array[Rect2i] = []
var village_c := Vector2.ZERO
var boss_c := Vector2.ZERO
var boss := {}
var stairs_on := false
var banner_t := 0.0
var msg_text := ""
var msg_t := 0.0
var npcs: Array = []
var pal := {}
var start_floor := 1
var testing := false
var save_t := 0.0
var touch_mode := false
var mm_tex: ImageTexture
var specials: Array = []
var test_ev := ""
var ev_t := 22.0
var flash := 0.0
var shake := 0.0
var hb_t := 0.0
var minimap: Control
var stick_id := -1
var stick_o := Vector2.ZERO
var stick_p := Vector2.ZERO
var btn_touch := {}
var last_dir := Vector2(1, 0)
const TBTN := [[Vector2(1150, 505), 58.0], [Vector2(1030, 565), 44.0], [Vector2(1045, 440), 44.0]]
const SAVE_PATH := "user://save.dat"
# 装備・持ち物
var eq := {}
var bag: Array = []
var ground: Array = []
var inv_open := false
var dmg_mult := 1.0
var def_k := 1.0
var base_hp := 1000.0
var base_mp := 600.0
var area_lvl := 8
var drop_bonus := 1.0
var drop_chance := 0.06
var hover_item = null
var hover_pos := Vector2.ZERO
var test_eq := ""
var test_inv := false
var test_drops := 0
const BAG_N := 40
const BAG_COLS := 8

func iso(p: Vector2) -> Vector2:
	return Vector2((p.x - p.y) * TW * 0.5, (p.x + p.y) * TH * 0.5)

func inv_iso(s: Vector2) -> Vector2:
	var a := s.x / (TW * 0.5)
	var b := s.y / (TH * 0.5)
	return Vector2((a + b) * 0.5, (b - a) * 0.5)

func walkable(x: float, y: float) -> bool:
	var ix := int(floor(x))
	var iy := int(floor(y))
	if ix < 0 or iy < 0 or ix >= MW or iy >= MH:
		return false
	return map[iy * MW + ix] == 1

func _ready() -> void:
	rng.seed = 20261213
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--shot-after="):
			shot_after = float(a.substr(13))
		elif a.begins_with("--mult="):
			mult = int(a.substr(7))
		elif a.begins_with("--class="):
			cls = a.substr(8)
		elif a.begins_with("--near="):
			near_n = int(a.substr(7))
		elif a.begins_with("--eq="):
			test_eq = a.substr(5)
		elif a.begins_with("--inv"):
			test_inv = true
		elif a.begins_with("--drops="):
			test_drops = int(a.substr(8))
		elif a.begins_with("--floor="):
			start_floor = int(a.substr(8))
		elif a.begins_with("--diff="):
			diff = int(a.substr(7))
		elif a.begins_with("--ev="):
			test_ev = a.substr(5)
		elif a == "--touch":
			touch_mode = true
			stick_id = 0
			stick_o = Vector2(150, 470)
			stick_p = Vector2(230, 450)
			btn_touch[5] = 0
		elif a.begins_with("--do="):
			script_actions = a.substr(5)
	testing = OS.get_cmdline_user_args().size() > 0
	g_w = int(MW / GC) + 2
	floor_no = start_floor
	var sv := {} if testing else _read_save()
	if not sv.is_empty():
		floor_no = int(sv.get("floor", 1))
		diff = int(sv.get("diff", 0))
		cls = String(sv.get("cls", cls))
	enter_floor(floor_no)
	actors = Actors.new()
	actors.main = self
	actors.z_index = 2
	add_child(actors)
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	cam.zoom = Vector2(1.3, 1.3)
	add_child(cam)
	cam.make_current()
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = Hud.new()
	hud.main = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(hud)
	minimap = Minimap.new()
	minimap.main = self
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.clip_contents = true
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.offset_left = -246.0
	minimap.offset_right = -14.0
	minimap.offset_top = 12.0
	minimap.offset_bottom = 172.0
	cl.add_child(minimap)
	bag.resize(BAG_N)
	set_class(cls)
	if not sv.is_empty():
		eq = sv.get("eq", {})
		bag = sv.get("bag", bag)
		bag.resize(BAG_N)
		recalc()
		php = pmaxhp
		pmp = pmaxmp
	_test_setup()
	if test_ev != "":
		fire_event(test_ev)
	if near_n > 0:
		_pack_near(near_n)
	ptarget = ppos
	cam.position = iso(ppos)
	cam.reset_smoothing()

# テスト用：敵の一部をプレイヤーの近くに集める
func _pack_near(n: int) -> void:
	var k := 0
	var tries := 0
	while k < mini(n, e_count) and tries < n * 60:
		tries += 1
		var p := ppos + Vector2(rng.randf_range(-9, 9), rng.randf_range(-9, 9))
		if walkable(p.x, p.y) and p.distance_to(ppos) > 2.5:
			e_pos[k] = p
			k += 1

# ---------- 階層の切り替え ----------
func enter_floor(f: int) -> void:
	specials.clear()
	ev_t = 20.0
	floor_no = clampi(f, 1, Areas.FLOORS)
	var a: Array = Areas.area(floor_no)
	pal = Areas.PAL[a[0]]
	RenderingServer.set_default_clear_color(pal["bg"])
	rng.seed = 20261213 + floor_no * 131 + diff * 7919
	ground.clear()
	projs.clear()
	rings.clear()
	pillars.clear()
	rifts.clear()
	boss = {}
	stairs_on = false
	area_lvl = Areas.area_lvl(floor_no, diff)
	drop_bonus = 1.0 + float(floor_no) * 0.12 + float(diff) * 0.8
	_gen_map()
	_build_floor()
	_build_enemies()
	_spawn_boss()
	_spawn_npcs()
	moving = false
	ptarget = ppos
	atk_target = -1
	banner_t = 4.0
	save_game()
	if cam:
		cam.position = iso(ppos)
		cam.reset_smoothing()

func _spawn_npcs() -> void:
	npcs = [
		{"p": village_c + Vector2(-3.0, -2.0), "name": "村長", "col": Color(0.9, 0.75, 0.4)},
		{"p": village_c + Vector2(3.0, -2.0), "name": "商人", "col": Color(0.5, 0.7, 1.0)},
		{"p": village_c + Vector2(0.0, 3.5), "name": "癒し手", "col": Color(0.6, 1.0, 0.7)},
		{"p": village_c + Vector2(-3.5, 3.0), "name": "倉庫", "col": Color(0.8, 0.6, 0.35)}
	]

func _spawn_boss() -> void:
	var a: Array = Areas.area(floor_no)
	var mx: float = 1500.0 * float(a[4]) * (1.0 + 0.1 * float(floor_no)) * Areas.DHP[diff]
	boss = {"p": boss_c, "hp": mx, "max": mx, "name": a[3], "alive": true, "nova": 4.0, "tele": 0.0}

func boss_hurt(d: float) -> void:
	if boss.is_empty() or not boss["alive"]:
		return
	boss["hp"] -= d * dmg_mult
	if boss["hp"] <= 0.0:
		boss["alive"] = false
		kills += 1
		stairs_on = true
		msg_text = "%s を倒した！  階段が現れた" % boss["name"]
		msg_t = 4.0
		for k in 4:
			ground.append({"p": boss["p"] + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5)),
				"item": Items.make(rng, area_lvl + 2, Items.pick_rarity(rng, drop_bonus * 10.0))})

# ---------- 恐怖イベント（ブラウザ版と同じ内容を移植）----------
func special_hurt(sp: Dictionary, d: float) -> void:
	sp["hp"] -= d * dmg_mult
	sp["flash"] = 0.12
	if sp["hp"] <= 0.0:
		kills += 1
		if rng.randf() < 0.5:
			ground.append({"p": sp["p"], "item": Items.make(rng, area_lvl, Items.pick_rarity(rng, drop_bonus * 2.0))})

func _in_village() -> bool:
	return ppos.distance_to(village_c) < 10.0

func fire_event(kind: String) -> void:
	if kind == "dash":
		# 凝視する影：遠くで立ち尽くして凝視 → 心音が速まる → 突然、通常の約4.4倍の速さで突進
		var a := rng.randf() * TAU
		var p := ppos + Vector2.from_angle(a) * 12.5
		for k in 8:
			if walkable(p.x, p.y):
				break
			a += 0.7
			p = ppos + Vector2.from_angle(a) * 12.5
		if not walkable(p.x, p.y):
			return
		specials.append({"p": p, "hp": 70.0 * (1.0 + 0.1 * floor_no) * Areas.DHP[diff], "state": "stare", "t": 3.0 + rng.randf() * 1.5, "spd": 0.0, "name": "凝視する影", "cd": 0.0, "flash": 0.0})
		flash = 0.14
	elif kind == "behind":
		# 背後の気配：何も言わず、すぐ後ろに現れる
		msg_text = "……すぐ後ろに"
		msg_t = 2.0
		var a2 := (iso(ppos + last_dir) - iso(ppos)).angle() + PI
		var back := ppos - last_dir.normalized() * 3.0
		if not walkable(back.x, back.y):
			back = ppos + Vector2.from_angle(a2) * 2.0
		if not walkable(back.x, back.y):
			return
		specials.append({"p": back, "hp": 90.0 * (1.0 + 0.1 * floor_no) * Areas.DHP[diff], "state": "wait", "t": 1.4, "spd": 4.4, "name": "背後の影", "cd": 0.0, "flash": 0.0})
		shake = 0.3
		flash = 0.2

func _update_events(dt: float) -> void:
	flash = maxf(0.0, flash - dt)
	shake = maxf(0.0, shake - dt)
	cam.offset = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * shake * 14.0
	# 次のイベントまでの間隔（村の中・ボス戦中は起こさない）
	var boss_near: bool = (not boss.is_empty()) and boss["alive"] and ppos.distance_to(boss["p"]) < 16.0
	if not _in_village() and not boss_near and specials.size() < 2:
		ev_t -= dt
		if ev_t <= 0.0:
			ev_t = rng.randf_range(20.0, 45.0)
			fire_event("dash" if rng.randf() < 0.55 else "behind")
	var nearest := 99.0
	var i := specials.size() - 1
	while i >= 0:
		var sp: Dictionary = specials[i]
		sp["flash"] = maxf(0.0, sp["flash"] - dt)
		if sp["hp"] <= 0.0:
			specials.remove_at(i)
			i -= 1
			continue
		var d: Vector2 = ppos - sp["p"]
		var l := d.length()
		nearest = minf(nearest, l)
		if sp["state"] == "stare":
			sp["t"] -= dt
			if sp["t"] <= 0.0:
				sp["state"] = "rush"
				sp["spd"] = ENEMY_SPEED * 4.4
				sp["name"] = "疾走する影"
				flash = 0.3
				shake = 0.35
				add_ring(sp["p"], 4.0, 0.5, Color(1.0, 0.2, 0.2))
		elif sp["state"] == "wait":
			sp["t"] -= dt
			if sp["t"] <= 0.0:
				sp["state"] = "rush"
		elif sp["state"] == "rush":
			sp["cd"] = maxf(0.0, sp["cd"] - dt)
			if l > 1.3:
				var np: Vector2 = sp["p"] + d / l * sp["spd"] * dt
				if walkable(np.x, np.y):
					sp["p"] = np
				else:
					sp["p"] += d / l * sp["spd"] * dt * 0.35
			elif sp["cd"] <= 0.0 and not _in_village():
				sp["cd"] = 0.9
				php = maxf(0.0, php - 18.0 * Areas.DDMG[diff] * (1.0 + 0.05 * float(floor_no)) * def_k)
				shake = maxf(shake, 0.15)
				flash = maxf(flash, 0.12)
		i -= 1
	# 心音：凝視する影が近いほど速くなる
	if nearest < 16.0:
		hb_t -= dt
		if hb_t <= 0.0:
			hb_t = clampf(nearest / 16.0 * 0.9, 0.3, 0.9)
			flash = maxf(flash, 0.05)

func _update_boss(dt: float) -> void:
	if not boss.is_empty() and boss["alive"]:
		var d: Vector2 = ppos - boss["p"]
		var l := d.length()
		var k := 1.0 + float(floor_no) * 0.05
		if l < 16.0 and l > 1.8:
			var np: Vector2 = boss["p"] + d / l * 2.3 * dt
			if walkable(np.x, np.y) and np.distance_to(village_c) > 8.5:
				boss["p"] = np
		elif l <= 1.8:
			php = maxf(0.0, php - 12.0 * Areas.DDMG[diff] * k * def_k * dt)
		if boss["tele"] > 0.0:
			boss["tele"] -= dt
			if boss["tele"] <= 0.0:
				add_ring(boss["p"], 5.0, 0.5, Color(1.0, 0.25, 0.15))
				if ppos.distance_to(boss["p"]) < 5.0:
					php = maxf(0.0, php - 110.0 * Areas.DDMG[diff] * k * def_k)
		else:
			boss["nova"] -= dt
			if boss["nova"] <= 0.0 and l < 14.0:
				boss["nova"] = 5.0
				boss["tele"] = 1.2
	# 村の癒し手：近づくと回復
	if npcs.size() > 2 and ppos.distance_to(npcs[2]["p"]) < 2.8:
		php = minf(pmaxhp, php + pmaxhp * 0.25 * dt)
		pmp = minf(pmaxmp, pmp + pmaxmp * 0.25 * dt)
	# 階段
	if stairs_on and ppos.distance_to(boss_c) < 1.4:
		if floor_no >= Areas.FLOORS:
			diff = mini(2, diff + 1)
			enter_floor(1)
			msg_text = "全ACTを制覇！  %s へ" % Areas.DIFF_N[diff]
		else:
			enter_floor(floor_no + 1)
	banner_t = maxf(0.0, banner_t - dt)
	msg_t = maxf(0.0, msg_t - dt)

func recalc() -> void:
	var t: Dictionary = Items.totals(eq)
	var rh := php / maxf(pmaxhp, 1.0)
	dmg_mult = 1.0 + float(t["dmg"]) / 60.0 + float(t["dpct"]) / 100.0
	def_k = 100.0 / (100.0 + float(t["def"]))
	pmaxhp = base_hp + float(t["life"])
	pmaxmp = base_mp + float(t["mp"])
	php = clampf(rh, 0.0, 1.0) * pmaxhp
	pmp = minf(pmp, pmaxmp)

func _test_setup() -> void:
	if test_eq != "":
		for s in Items.SLOTS:
			eq[s] = Items.make(rng, area_lvl, test_eq, s)
		recalc()
		php = pmaxhp
	for k in test_drops:
		var rr: String = Items.RAR_ORDER[k % Items.RAR_ORDER.size()]
		ground.append({"p": ppos + Vector2(2.5 + float(k % 4) * 2.2, -3.0 + float(k / 4) * 1.6), "item": Items.make(rng, area_lvl, rr)})
	if test_inv:
		inv_open = true
		for k in 14:
			bag[k] = Items.make(rng, area_lvl, Items.pick_rarity(rng, 6.0))

# ---------- セーブ（端末内: user://save.dat）----------
func save_game() -> void:
	if testing:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(var_to_str({"floor": floor_no, "diff": diff, "cls": cls, "eq": eq, "bag": bag}))

func _read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var v = str_to_var(f.get_as_text()) if f else null
	return v if v is Dictionary else {}

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()

func set_class(c: String) -> void:
	cls = c
	var d: Dictionary = Heroes.CLASSES[c]
	skills = d["skills"]
	base_hp = d["hp"]
	base_mp = d["mp"]
	recalc()
	php = pmaxhp
	pmp = pmaxmp
	cds = [0.0, 0.0, 0.0]
	atk_target = -1
	orbit_t = 0.0
	projs.clear()
	rings.clear()
	pillars.clear()
	rifts.clear()

# ---------- マップ生成 ----------
func _gen_map() -> void:
	map.resize(MW * MH)
	map.fill(0)
	var rooms: Array[Rect2i] = []
	for i in 28:
		var w := rng.randi_range(8, 16)
		var h := rng.randi_range(8, 16)
		var x := rng.randi_range(2, MW - w - 3)
		var y := rng.randi_range(2, MH - h - 3)
		var r := Rect2i(x, y, w, h)
		var ok := true
		for o in rooms:
			if r.grow(2).intersects(o):
				ok = false
				break
		if not ok:
			continue
		rooms.append(r)
		for yy in range(r.position.y, r.end.y):
			for xx in range(r.position.x, r.end.x):
				map[yy * MW + xx] = 1
	for i in range(1, rooms.size()):
		var a := rooms[i - 1].get_center()
		var b := rooms[i].get_center()
		var x := a.x
		var y := a.y
		while x != b.x:
			x += signi(b.x - x)
			for k in 2:
				map[(y + k) * MW + x] = 1
		while y != b.y:
			y += signi(b.y - y)
			for k in 2:
				map[y * MW + x + k] = 1
	rooms_list = rooms
	var c := rooms[0].get_center()
	village_c = Vector2(c.x + 0.5, c.y + 0.5)
	ppos = village_c
	var far := 0.0
	boss_c = village_c
	for r in rooms:
		var rc := Vector2(r.get_center().x + 0.5, r.get_center().y + 0.5)
		if rc.distance_to(village_c) > far:
			far = rc.distance_to(village_c)
			boss_c = rc

func _make_tileset() -> TileSet:
	var img := Image.create(128, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for t in 2:
		var base: Color = pal["fl"] if t == 0 else pal["wl"]
		for y in 32:
			for x in 64:
				var dx: float = abs(x - 31.5) / 32.0
				var dy: float = abs(y - 15.5) / 16.0
				if dx + dy <= 1.0:
					var n := float((x * 73 + y * 151 + t * 31) % 17) / 17.0 * 0.07
					var edge := 0.0
					if dx + dy > 0.9:
						edge = -0.09
					img.set_pixel(t * 64 + x, y, Color(base.r + n + edge, base.g + n + edge, base.b + n + edge, 1))
	var tex := ImageTexture.create_from_image(img)
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = Vector2i(64, 32)
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(64, 32)
	src.create_tile(Vector2i(0, 0))
	src.create_tile(Vector2i(1, 0))
	ts.add_source(src, 0)
	return ts

func _build_minimap_tex() -> void:
	var img := Image.create(MW, MH, false, Image.FORMAT_RGBA8)
	for y in MH:
		for x in MW:
			if map[y * MW + x] != 1:
				continue
			var edge := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx >= MW or ny >= MH or map[ny * MW + nx] != 1:
					edge = true
					break
			img.set_pixel(x, y, Color(0.95, 0.85, 0.6, 0.9) if edge else Color(0.7, 0.6, 0.42, 0.28))
	mm_tex = ImageTexture.create_from_image(img)

func _build_floor() -> void:
	_build_minimap_tex()
	if floor_layer:
		floor_layer.queue_free()
	floor_layer = TileMapLayer.new()
	floor_layer.tile_set = _make_tileset()
	add_child(floor_layer)
	for y in MH:
		for x in MW:
			if map[y * MW + x] == 1:
				floor_layer.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
			else:
				var near := false
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx >= 0 and ny >= 0 and nx < MW and ny < MH and map[ny * MW + nx] == 1:
						near = true
						break
				if near:
					floor_layer.set_cell(Vector2i(x, y), 0, Vector2i(1, 0))

# ---------- 敵 ----------
func _enemy_texture() -> Texture2D:
	var img := Image.create(24, 36, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var body := Color(0.55, 0.16, 0.12)
	var dark := Color(0.2, 0.05, 0.04)
	for y in 36:
		for x in 24:
			var cx := x - 11.5
			var inb := false
			if y >= 6 and y < 28 and abs(cx) < 7.0 - float(y - 6) * 0.08:
				inb = true
			if y < 11 and cx * cx + (y - 6.0) * (y - 6.0) < 26.0:
				inb = true
			if y >= 28 and abs(abs(cx) - 3.5) < 2.2:
				inb = true
			if inb:
				img.set_pixel(x, y, body.lerp(dark, float(x) / 40.0 + float(y) / 90.0))
	img.set_pixel(9, 7, Color(1, 0.8, 0.3))
	img.set_pixel(14, 7, Color(1, 0.8, 0.3))
	return ImageTexture.create_from_image(img)

func _build_enemies() -> void:
	if mmi:
		mmi.queue_free()
	e_count = BASE_ENEMIES * mult
	e_pos.resize(e_count)
	e_hp.resize(e_count)
	e_alive.resize(e_count)
	e_slow.resize(e_count)
	e_slow.fill(0.0)
	g_next.resize(e_count)
	g_head.resize(g_w * g_w)
	var placed := 0
	var tries := 0
	while placed < e_count and tries < e_count * 40:
		tries += 1
		var x := rng.randf_range(2, MW - 2)
		var y := rng.randf_range(2, MH - 2)
		if not walkable(x, y):
			continue
		if Vector2(x, y).distance_to(village_c) < 12.0:
			continue
		e_pos[placed] = Vector2(x, y)
		e_hp[placed] = 40.0 * (1.0 + 0.1 * float(floor_no)) * Areas.DHP[diff]
		e_alive[placed] = 1
		placed += 1
	e_count = placed
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(24, 36)
	mm.mesh = q
	mm.instance_count = e_count
	mm.visible_instance_count = e_count
	buf.resize(e_count * 12)
	var ec: Color = pal["en"]
	for i in e_count:
		var v := rng.randf_range(0.75, 1.1)
		buf[i * 12 + 0] = 1.0
		buf[i * 12 + 5] = 1.0
		buf[i * 12 + 8] = minf(1.0, ec.r * v)
		buf[i * 12 + 9] = minf(1.0, ec.g * v)
		buf[i * 12 + 10] = minf(1.0, ec.b * v)
		buf[i * 12 + 11] = 1.0
	mmi = MultiMeshInstance2D.new()
	mmi.multimesh = mm
	mmi.texture = _enemy_texture()
	mmi.z_index = 1
	add_child(mmi)

# ---------- 空間グリッド（当たり判定の高速化） ----------
func _rebuild_grid() -> void:
	g_head.fill(-1)
	for i in e_count:
		if e_alive[i] == 1:
			var p := e_pos[i]
			var c := int(p.y / GC) * g_w + int(p.x / GC)
			g_next[i] = g_head[c]
			g_head[c] = i

func query(c: Vector2, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x0 := maxi(0, int((c.x - r) / GC))
	var x1 := mini(g_w - 1, int((c.x + r) / GC))
	var y0 := maxi(0, int((c.y - r) / GC))
	var y1 := mini(g_w - 1, int((c.y + r) / GC))
	var r2 := r * r
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var i := g_head[cy * g_w + cx]
			while i != -1:
				if e_alive[i] == 1 and e_pos[i].distance_squared_to(c) <= r2:
					out.append(i)
				i = g_next[i]
	return out

func hurt(i: int, dmg: float) -> void:
	if e_alive[i] == 0:
		return
	e_hp[i] -= dmg * dmg_mult
	if e_hp[i] <= 0.0:
		e_alive[i] = 0
		kills += 1
		if rng.randf() < drop_chance and ground.size() < 60:
			ground.append({"p": e_pos[i], "item": Items.make(rng, area_lvl, Items.pick_rarity(rng, drop_bonus))})

func hit_circle(c: Vector2, r: float, dmg: float, slow: float = 0.0, pull: float = 0.0, dt: float = 0.0) -> int:
	var n := 0
	for i in query(c, r):
		hurt(i, dmg)
		if e_alive[i] == 1:
			if slow > 0.0:
				e_slow[i] = maxf(e_slow[i], slow)
			if pull > 0.0:
				var d := c - e_pos[i]
				var l := d.length()
				if l > 0.3:
					var np := e_pos[i] + d / l * minf(l, pull * dt)
					if walkable(np.x, np.y):
						e_pos[i] = np
		n += 1
	if not boss.is_empty() and boss["alive"] and boss["p"].distance_to(c) <= r + 1.2:
		boss_hurt(dmg)
		n += 1
	for sp in specials:
		if sp["hp"] > 0.0 and sp["p"].distance_to(c) <= r + 0.9:
			special_hurt(sp, dmg)
			n += 1
	return n

func add_ring(c: Vector2, r: float, dur: float, col: Color, ang: float = 0.0, arc: float = 0.0) -> void:
	rings.append({"p": c, "r": r, "t": 0.0, "dur": dur, "col": col, "ang": ang, "arc": arc})

# ---------- スキル ----------
func clamp_target(from: Vector2, to: Vector2, rng_max: float) -> Vector2:
	var d := to - from
	var l := d.length()
	if l < 0.01:
		return from
	var dir := d / l
	var best := from
	var s := 0.4
	while s <= minf(l, rng_max):
		var p := from + dir * s
		if not walkable(p.x, p.y):
			break
		best = p
		s += 0.4
	return best

func use_skill(slot: int, target: Vector2) -> void:
	var sk: Dictionary = skills[slot]
	if cds[slot] > 0.0 or pmp < sk["mp"]:
		return
	cds[slot] = sk["cd"]
	pmp -= sk["mp"]
	var dir := target - ppos
	if dir.length() < 0.01:
		dir = Vector2(1, 0)
	dir = dir.normalized()
	var ang := dir.angle()
	face = (iso(ppos + dir) - iso(ppos)).angle()
	swing_t = 0.25
	var col: Color = sk["col"]
	match sk["kind"]:
		"arc":
			var hits: int = sk.get("hits", 1)
			var arc: float = sk["arc"]
			for h in hits:
				for i in query(ppos, sk["r"]):
					var v := e_pos[i] - ppos
					if arc >= 6.0 or absf(angle_difference(ang, v.angle())) <= arc * 0.5:
						hurt(i, sk["dmg"])
			if not boss.is_empty() and boss["alive"]:
				var bv: Vector2 = boss["p"] - ppos
				if bv.length() <= float(sk["r"]) + 1.2 and (arc >= 6.0 or absf(angle_difference(ang, bv.angle())) <= arc * 0.5 + 0.3):
					boss_hurt(float(sk["dmg"]) * float(hits))
			for sp in specials:
				var sv: Vector2 = sp["p"] - ppos
				if sp["hp"] > 0.0 and sv.length() <= float(sk["r"]) + 0.9 and (arc >= 6.0 or absf(angle_difference(ang, sv.angle())) <= arc * 0.5 + 0.3):
					special_hurt(sp, float(sk["dmg"]) * float(hits))
			add_ring(ppos, sk["r"], 0.25, col, ang, arc)
		"proj":
			projs.append({"p": ppos + dir * 0.6, "v": dir * sk["spd"], "life": sk["life"], "dmg": sk["dmg"], "r": sk["r"],
				"pierce": sk.get("pierce", 0), "hit": {}, "boom": sk.get("boom", 0.0), "col": col, "line": sk.get("line", false)})
		"fan":
			var n: int = sk["n_arrows"]
			for k in n:
				var a: float = ang + (float(k) / float(n - 1) - 0.5) * float(sk["spread"])
				projs.append({"p": ppos + dir * 0.6, "v": Vector2(cos(a), sin(a)) * sk["spd"], "life": sk["life"], "dmg": sk["dmg"], "r": sk["r"],
					"pierce": 1, "hit": {}, "boom": 0.0, "col": col, "line": true})
		"nova", "quake":
			hit_circle(ppos, sk["r"], sk["dmg"], sk.get("slow", 0.0))
			add_ring(ppos, sk["r"], 0.45, col)
		"leap":
			leap_from = ppos
			leap_to = clamp_target(ppos, target, sk["range"])
			leap_t = 0.28
			moving = false
		"tele":
			var to := clamp_target(ppos, target, sk["range"])
			hit_circle(ppos, sk["r"], sk["dmg"])
			add_ring(ppos, sk["r"], 0.35, col)
			ppos = to
			ptarget = to
			moving = false
			hit_circle(ppos, sk["r"], sk["dmg"])
			add_ring(ppos, sk["r"], 0.35, col)
		"heal":
			php = minf(pmaxhp, php + pmaxhp * sk["amt"])
			add_ring(ppos, 2.0, 0.6, col)
		"pillar":
			var tp := clamp_target(ppos, target, 11.0)
			pillars.append({"p": tp, "t": sk["dur"], "r": sk["r"], "dmg": sk["dmg"], "tick": 0.0, "col": col})
		"pull":
			var tp2 := clamp_target(ppos, target, 11.0)
			rifts.append({"p": tp2, "t": sk["dur"], "r": sk["r"], "dmg": sk["dmg"], "tick": 0.0, "col": col})
		"orbit":
			orbit_t = sk["dur"]
			orbit_n = sk["n_min"]
			orbit_dmg = sk["dmg"]
			add_ring(ppos, 2.4, 0.5, col)

func attack_range() -> float:
	return 1.9 if Heroes.CLASSES[cls]["melee"] else 9.0

# ---------- タッチ操作（スマホ）----------
# 左半分: ドラッグで移動する仮想スティック / 右下: 攻撃・スキルボタン / 画面タップ: 移動・攻撃
func _nearest_target(r: float) -> Vector2:
	var best := Vector2.ZERO
	var bd := r * r
	var found := false
	for i in query(ppos, r):
		var d := e_pos[i].distance_squared_to(ppos)
		if d < bd:
			bd = d
			best = e_pos[i]
			found = true
	if not boss.is_empty() and boss["alive"] and boss["p"].distance_squared_to(ppos) < bd:
		best = boss["p"]
		found = true
	return best if found else ppos + last_dir * 6.0

func _touch_skill(slot: int) -> void:
	use_skill(slot, _nearest_target(10.0))

func _touch_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		touch_mode = true
		var p: Vector2 = ev.position
		if ev.pressed:
			for s in 3:
				if p.distance_to(TBTN[s][0]) <= TBTN[s][1] + 14.0:
					btn_touch[ev.index] = s
					_touch_skill(s)
					return
			var m := InputEventMouseButton.new()
			m.position = p
			m.button_index = MOUSE_BUTTON_LEFT
			m.pressed = true
			if _inv_mouse(m):
				return
			if p.x < 600.0 and p.y > 150.0 and stick_id == -1:
				stick_id = ev.index
				stick_o = p
				stick_p = p
				return
			_left_press(inv_iso(get_canvas_transform().affine_inverse() * p))
		else:
			if ev.index == stick_id:
				stick_id = -1
				moving = false
				ptarget = ppos
			btn_touch.erase(ev.index)
	elif ev is InputEventScreenDrag and ev.index == stick_id:
		touch_mode = true
		var d: Vector2 = ev.position - stick_o
		if d.length() > 80.0:
			d = d.normalized() * 80.0
		stick_p = stick_o + d

func _touch_update() -> void:
	if stick_id != -1:
		var d := stick_p - stick_o
		if d.length() > 14.0:
			var z := cam.zoom.x
			var tg := inv_iso(iso(ppos) + d / z)
			var dir := (tg - ppos).normalized()
			last_dir = dir
			ptarget = ppos + dir * 3.0
			moving = true
			atk_target = -1
	for id in btn_touch:
		var sl: int = btn_touch[id]
		if sl == 0:
			var tp := _nearest_target(10.0)
			if ppos.distance_to(tp) <= attack_range():
				moving = false
				use_skill(0, tp)
			elif stick_id == -1 and tp != ppos + last_dir * 6.0:
				ptarget = tp
				moving = true
		else:
			_touch_skill(sl)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		_touch_input(ev)
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseButton and ev.pressed:
		if _inv_mouse(ev):
			get_viewport().set_input_as_handled()
			return
		var g := inv_iso(get_global_mouse_position())
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_left_press(g)
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			use_skill(1, g)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_I:
			inv_open = not inv_open
		elif ev.keycode == KEY_E:
			use_skill(2, inv_iso(get_global_mouse_position()))
		elif ev.keycode == KEY_BRACKETRIGHT:
			enter_floor(floor_no + 1)
		elif ev.keycode == KEY_BRACKETLEFT:
			enter_floor(floor_no - 1)
		elif ev.keycode >= KEY_F1 and ev.keycode <= KEY_F7:
			set_class(Heroes.ORDER[ev.keycode - KEY_F1])
		elif ev.keycode == KEY_TAB:
			set_class(Heroes.ORDER[(Heroes.ORDER.find(cls) + 1) % Heroes.ORDER.size()])
		elif ev.keycode >= KEY_1 and ev.keycode <= KEY_9:
			_set_mult(ev.keycode - KEY_0)
		elif ev.keycode == KEY_0:
			_set_mult(10)

func _left_press(g: Vector2) -> void:
	var best := -1
	var bd := 1e9
	for i in query(g, 1.2):
		var d := e_pos[i].distance_squared_to(g)
		if d < bd:
			bd = d
			best = i
	atk_target = best
	if best == -1:
		ptarget = g
		moving = true

func _set_mult(m: int) -> void:
	mult = m
	_build_enemies()

# ---------- 更新 ----------
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	t_total += dt
	fps_avg += (1.0 / maxf(dt, 0.0001) - fps_avg) * 0.05
	for k in 3:
		cds[k] = maxf(0.0, cds[k] - dt)
	swing_t = maxf(0.0, swing_t - dt)
	pmp = minf(pmaxmp, pmp + 10.0 * dt)
	_rebuild_grid()
	_run_script()
	hover_pos = get_viewport().get_mouse_position()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and leap_t <= 0.0 and not (inv_open and inv_panel().has_point(hover_pos)) and not inv_button().has_point(hover_pos):
		var g := inv_iso(get_global_mouse_position())
		if atk_target >= 0 and e_alive[atk_target] == 1:
			var ep := e_pos[atk_target]
			if ppos.distance_to(ep) <= attack_range():
				moving = false
				use_skill(0, ep)
			else:
				ptarget = ep
				moving = true
		elif atk_target == -1:
			ptarget = g
			moving = true
	_update_events(dt)
	_touch_update()
	_update_player(dt)
	_update_boss(dt)
	save_t += dt
	if save_t > 20.0:
		save_t = 0.0
		save_game()
	_pickup()
	_update_effects(dt)
	_update_enemies(dt)
	cam.position = iso(ppos) + Vector2(0, -16)
	hud.queue_redraw()
	if minimap:
		minimap.queue_redraw()
	actors.queue_redraw()
	if shot_path != "" and shot_after >= 0.0 and t_total > shot_after:
		get_viewport().get_texture().get_image().save_png(shot_path)
		print("SHOT ", shot_path, " fps=", snappedf(fps_avg, 0.1), " enemies=", e_count, " alive=", _alive(), " kills=", kills, " class=", cls)
		get_tree().quit()

# 自動テスト用: --do="0.5:skill1:5,0;1.0:skill2:-4,3" のように時刻つきで技を撃つ
var _script_done := {}
func _run_script() -> void:
	if script_actions == "":
		return
	for part in script_actions.split(";"):
		if _script_done.has(part):
			continue
		var f := part.split(":")
		if f.size() < 3 or t_total < float(f[0]):
			continue
		_script_done[part] = true
		var xy := f[2].split(",")
		var tgt := ppos + Vector2(float(xy[0]), float(xy[1]))
		match f[1]:
			"skill0": use_skill(0, tgt)
			"skill1": use_skill(1, tgt)
			"skill2": use_skill(2, tgt)

func _pickup() -> void:
	var i := ground.size() - 1
	while i >= 0:
		if ground[i]["p"].distance_to(ppos) < 1.4:
			var slot := bag.find(null)
			if slot >= 0:
				bag[slot] = ground[i]["item"]
				ground.remove_at(i)
		i -= 1

# --- 持ち物画面のレイアウト（Hud と入力処理で共通） ---
func inv_panel() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - 390.0, 50.0, 780.0, 500.0)

func eq_rect(slot: String) -> Rect2:
	var o := inv_panel().position + Vector2(22.0, 58.0)
	var pos := {"helm": Vector2(150, 0), "amulet": Vector2(226, 24), "weapon": Vector2(40, 84), "armor": Vector2(150, 84),
		"offhand": Vector2(260, 84), "gloves": Vector2(40, 170), "belt": Vector2(150, 170), "ring": Vector2(260, 170), "boots": Vector2(150, 256)}
	var p: Vector2 = pos[slot]
	var big := slot == "armor" or slot == "weapon" or slot == "offhand"
	return Rect2(o + p, Vector2(60.0, 76.0) if big else Vector2(60.0, 60.0))

func bag_rect(i: int) -> Rect2:
	var o := inv_panel().position + Vector2(396.0, 58.0)
	return Rect2(o + Vector2(float(i % BAG_COLS) * 46.0, float(i / BAG_COLS) * 46.0), Vector2(42.0, 42.0))

func inv_button() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(14.0, vs.y - 215.0, 96.0, 30.0)

func equip_from_bag(i: int) -> void:
	var it = bag[i]
	if it == null:
		return
	var slot: String = it["slot"]
	var old = eq.get(slot, null)
	eq[slot] = it
	bag[i] = old
	recalc()

func unequip(slot: String) -> void:
	if not eq.has(slot):
		return
	var k := bag.find(null)
	if k < 0:
		return
	bag[k] = eq[slot]
	eq.erase(slot)
	recalc()

func _inv_mouse(ev: InputEventMouseButton) -> bool:
	# true を返したらクリックは持ち物画面が処理した
	var p := ev.position
	if inv_button().has_point(p):
		inv_open = not inv_open
		return true
	if not inv_open:
		return false
	for k in BAG_N:
		if bag_rect(k).has_point(p):
			if ev.button_index == MOUSE_BUTTON_LEFT:
				equip_from_bag(k)
			elif ev.button_index == MOUSE_BUTTON_RIGHT:
				bag[k] = null
			return true
	for s in Items.SLOTS:
		if eq_rect(s).has_point(p):
			unequip(s)
			return true
	return inv_panel().has_point(p)

func _alive() -> int:
	var n := 0
	for i in e_count:
		n += e_alive[i]
	return n

func _update_player(dt: float) -> void:
	if leap_t > 0.0:
		leap_t -= dt
		var u := 1.0 - maxf(leap_t, 0.0) / 0.28
		ppos = leap_from.lerp(leap_to, u)
		if leap_t <= 0.0:
			ppos = leap_to
			ptarget = ppos
			var sk: Dictionary = skills[2]
			hit_circle(ppos, sk["r"], sk["dmg"])
			add_ring(ppos, sk["r"], 0.4, sk["col"])
		return
	if not moving:
		return
	var d := ptarget - ppos
	var l := d.length()
	if l < 0.15:
		moving = false
		return
	last_dir = d / l
	face = (iso(ppos + d / l) - iso(ppos)).angle()
	var step := minf(l, WALK_SPEED * dt)
	var nx := ppos + d / l * step
	if walkable(nx.x, ppos.y):
		ppos.x = nx.x
	if walkable(ppos.x, nx.y):
		ppos.y = nx.y

func _update_effects(dt: float) -> void:
	# 飛び道具
	var i := projs.size() - 1
	while i >= 0:
		var p: Dictionary = projs[i]
		p["p"] += p["v"] * dt
		p["life"] -= dt
		var dead: bool = p["life"] <= 0.0 or not walkable(p["p"].x, p["p"].y)
		if not dead and not boss.is_empty() and boss["alive"] and not p["hit"].has("boss") and p["p"].distance_to(boss["p"]) <= p["r"] + 1.0:
			p["hit"]["boss"] = true
			boss_hurt(p["dmg"])
			if p["pierce"] > 0:
				p["pierce"] -= 1
			else:
				dead = true
		if not dead:
			for sp in specials:
				if sp["hp"] > 0.0 and not p["hit"].has(sp) and p["p"].distance_to(sp["p"]) <= p["r"] + 0.8:
					p["hit"][sp] = true
					special_hurt(sp, p["dmg"])
					if p["pierce"] > 0:
						p["pierce"] -= 1
					else:
						dead = true
						break
		if not dead:
			for e in query(p["p"], p["r"]):
				if p["hit"].has(e):
					continue
				p["hit"][e] = true
				hurt(e, p["dmg"])
				if p["pierce"] > 0:
					p["pierce"] -= 1
				else:
					dead = true
					break
		if dead:
			if p["boom"] > 0.0:
				hit_circle(p["p"], p["boom"], p["dmg"] * 0.8)
				add_ring(p["p"], p["boom"], 0.35, p["col"])
			projs.remove_at(i)
		i -= 1
	# 輪の演出
	i = rings.size() - 1
	while i >= 0:
		rings[i]["t"] += dt
		if rings[i]["t"] >= rings[i]["dur"]:
			rings.remove_at(i)
		i -= 1
	# 獄炎柱
	i = pillars.size() - 1
	while i >= 0:
		var pl: Dictionary = pillars[i]
		pl["t"] -= dt
		pl["tick"] -= dt
		if pl["tick"] <= 0.0:
			pl["tick"] = 0.3
			hit_circle(pl["p"], pl["r"], pl["dmg"])
		if pl["t"] <= 0.0:
			pillars.remove_at(i)
		i -= 1
	# 次元の裂け目（引き寄せ）
	i = rifts.size() - 1
	while i >= 0:
		var rf: Dictionary = rifts[i]
		rf["t"] -= dt
		rf["tick"] -= dt
		var tick := false
		if rf["tick"] <= 0.0:
			rf["tick"] = 0.35
			tick = true
		hit_circle(rf["p"], rf["r"], rf["dmg"] if tick else 0.0, 0.0, 7.0, dt)
		if rf["t"] <= 0.0:
			rifts.remove_at(i)
		i -= 1
	# 死霊（周回して近くの敵を斬る）
	if orbit_t > 0.0:
		orbit_t -= dt
		orbit_tick -= dt
		if orbit_tick <= 0.0:
			orbit_tick = 0.25
			for k in orbit_n:
				hit_circle(orbit_pos(k), 1.4, orbit_dmg)

func orbit_pos(k: int) -> Vector2:
	var a := t_total * 3.0 + TAU * float(k) / float(maxi(orbit_n, 1))
	return ppos + Vector2(cos(a), sin(a)) * 2.4

func _update_enemies(dt: float) -> void:
	var sdt := dt * ENEMY_SLICES
	var i := slice
	var a2 := AGGRO * AGGRO
	while i < e_count:
		if e_alive[i] == 1:
			var p := e_pos[i]
			var d := ppos - p
			var l2 := d.length_squared()
			var sp := ENEMY_SPEED
			if e_slow[i] > 0.0:
				e_slow[i] -= sdt
				sp *= 0.35
			if l2 < a2 and l2 > 0.6:
				var l := sqrt(l2)
				var nx := p.x + d.x / l * sp * sdt
				var ny := p.y + d.y / l * sp * sdt
				if walkable(nx, p.y) and Vector2(nx, p.y).distance_squared_to(village_c) > 72.0:
					p.x = nx
				if walkable(p.x, ny) and Vector2(p.x, ny).distance_squared_to(village_c) > 72.0:
					p.y = ny
				e_pos[i] = p
			elif l2 <= 0.6:
				php = maxf(0.0, php - 3.0 * def_k * sdt)
		i += ENEMY_SLICES
	slice = (slice + 1) % ENEMY_SLICES
	if php <= 0.0:
		php = pmaxhp
		ppos = ppos
	for k in e_count:
		var s := iso(e_pos[k])
		var o := k * 12
		if e_alive[k] == 1:
			buf[o + 3] = s.x
			buf[o + 7] = s.y - 14.0
		else:
			buf[o + 3] = -99999.0
			buf[o + 7] = -99999.0
	mm.buffer = buf

# ---------- 描画（キャラ・技の演出） ----------
func draw_actors(n: Node2D) -> void:
	var c := iso(ppos)
	# 輪・扇
	for r in rings:
		var k: float = r["t"] / r["dur"]
		var col: Color = r["col"]
		col.a = (1.0 - k) * 0.9
		var rc := iso(r["p"])
		var rr: float = r["r"] * 45.25 * (0.35 + 0.65 * k)
		n.draw_set_transform(rc, 0.0, Vector2(1.0, 0.5))
		if r["arc"] > 0.0 and r["arc"] < 6.0:
			var a0: float = r["ang"] - r["arc"] * 0.5
			var pts := PackedVector2Array([Vector2.ZERO])
			for q in 13:
				var a: float = a0 + r["arc"] * float(q) / 12.0
				var gv := Vector2(cos(a), sin(a))
				pts.append(Vector2((gv.x - gv.y) * 32.0, (gv.x + gv.y) * 32.0) * (r["r"] * (0.4 + 0.6 * k)) / 1.0 * 0.0 + Vector2(cos(a - PI * 0.25), sin(a - PI * 0.25)) * rr)
			n.draw_colored_polygon(pts, Color(col.r, col.g, col.b, col.a * 0.35))
			n.draw_arc(Vector2.ZERO, rr, a0 - PI * 0.25, a0 + r["arc"] - PI * 0.25, 20, col, 3.0)
		else:
			n.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 56, col, 3.5)
			col.a *= 0.18
			n.draw_circle(Vector2.ZERO, rr, col)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 獄炎柱
	for pl in pillars:
		var pc := iso(pl["p"])
		var col2: Color = pl["col"]
		n.draw_set_transform(pc, 0.0, Vector2(1.0, 0.5))
		col2.a = 0.35
		n.draw_circle(Vector2.ZERO, pl["r"] * 45.25, col2)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for q in 5:
			var h := 40.0 + sin(t_total * 9.0 + q * 1.7) * 14.0
			var ox := (q - 2) * 9.0
			col2.a = 0.8
			n.draw_colored_polygon(PackedVector2Array([pc + Vector2(ox - 6, 0), pc + Vector2(ox + 6, 0), pc + Vector2(ox, -h)]), col2)
	# 裂け目
	for rf in rifts:
		var rc2 := iso(rf["p"])
		var col3: Color = rf["col"]
		n.draw_set_transform(rc2, 0.0, Vector2(1.0, 0.5))
		for q in 4:
			col3.a = 0.5 - q * 0.1
			n.draw_arc(Vector2.ZERO, rf["r"] * 45.25 * (1.0 - q * 0.22), t_total * 4.0 + q, t_total * 4.0 + q + 4.2, 24, col3, 3.0)
		n.draw_circle(Vector2.ZERO, 9.0, Color(0.05, 0.0, 0.1, 0.9))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 死霊
	if orbit_t > 0.0:
		for k in orbit_n:
			var oc := iso(orbit_pos(k))
			n.draw_circle(oc + Vector2(0, -14), 6.0, Color(0.85, 0.9, 0.8))
			n.draw_circle(oc + Vector2(0, -14), 11.0, Color(0.4, 1.0, 0.6, 0.2))
			n.draw_rect(Rect2(oc + Vector2(-4, -9), Vector2(8, 12)), Color(0.75, 0.78, 0.7))
	var font := ThemeDB.fallback_font
	# 村の安全地帯・ワープ台
	var vc := iso(village_c)
	n.draw_set_transform(vc, 0.0, Vector2(1.0, 0.5))
	n.draw_arc(Vector2.ZERO, 8.5 * 45.25, 0.0, TAU, 64, Color(0.9, 0.75, 0.4, 0.35), 2.0)
	n.draw_circle(Vector2.ZERO, 22.0, Color(0.4, 0.7, 1.0, 0.25))
	n.draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 24, Color(0.5, 0.8, 1.0, 0.8), 2.0)
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for npc in npcs:
		var nc := iso(npc["p"])
		var cc: Color = npc["col"]
		n.draw_set_transform(nc, 0.0, Vector2(1.0, 0.42))
		n.draw_circle(Vector2.ZERO, 11.0, Color(0, 0, 0, 0.4))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		n.draw_rect(Rect2(nc + Vector2(-6, -30), Vector2(12, 26)), cc.darkened(0.3))
		n.draw_circle(nc + Vector2(0, -35), 5.5, Color(0.75, 0.6, 0.5))
		var nw := font.get_string_size(npc["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		n.draw_string(font, nc + Vector2(-nw * 0.5, -46), npc["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, cc)
	# 階段（ボス撃破後）
	if stairs_on:
		var sc := iso(boss_c)
		n.draw_set_transform(sc, 0.0, Vector2(1.0, 0.5))
		for q in 3:
			n.draw_arc(Vector2.ZERO, 26.0 - q * 6.0, t_total * 3.0 + q, t_total * 3.0 + q + 4.5, 20, Color(1.0, 0.85, 0.4, 0.9 - q * 0.2), 3.0)
		n.draw_circle(Vector2.ZERO, 14.0, Color(1.0, 0.8, 0.3, 0.3))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		n.draw_string(font, sc + Vector2(-20, -20), "階段", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.9, 0.5))
	# 影の者たち（恐怖イベント）
	for sp in specials:
		var sc2 := iso(sp["p"])
		n.draw_set_transform(sc2, 0.0, Vector2(1.0, 0.42))
		n.draw_circle(Vector2.ZERO, 15.0, Color(0, 0, 0, 0.5))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var body := Color(0.05, 0.04, 0.07) if sp["flash"] <= 0.0 else Color(0.8, 0.8, 0.9)
		var stretch := 1.0 if sp["state"] != "rush" else 0.9
		n.draw_colored_polygon(PackedVector2Array([sc2 + Vector2(-9, 0), sc2 + Vector2(9, 0), sc2 + Vector2(6, -52 * stretch), sc2 + Vector2(-6, -52 * stretch)]), body)
		n.draw_circle(sc2 + Vector2(0, -58 * stretch), 7.0, Color(0.78, 0.76, 0.8) if sp["state"] == "stare" else Color(0.18, 0.15, 0.2))
		var eye := Color(1.0, 0.1, 0.1) if sp["state"] == "rush" else Color(1.0, 0.95, 0.8)
		n.draw_circle(sc2 + Vector2(-2.5, -59 * stretch), 1.6, eye)
		n.draw_circle(sc2 + Vector2(2.5, -59 * stretch), 1.6, eye)
		if sp["state"] == "rush":
			for q in 3:
				n.draw_line(sc2 + Vector2(0, -30) - (iso(ppos) - sc2).normalized() * (10.0 + q * 8.0), sc2 + Vector2(0, -30), Color(0.6, 0.1, 0.15, 0.4 - q * 0.1), 3.0)
	# ボス
	if not boss.is_empty() and boss["alive"]:
		_draw_boss(n, font)
	# 地面のアイテム（レア度の色で光る）
	for g in ground:
		var gc: Vector2 = iso(g["p"])
		var ic: Color = Items.color_of(g["item"])
		n.draw_circle(gc, 11.0, Color(ic.r, ic.g, ic.b, 0.22))
		n.draw_colored_polygon(PackedVector2Array([gc + Vector2(0, -9), gc + Vector2(7, 0), gc + Vector2(0, 5), gc + Vector2(-7, 0)]), ic)
		var rar: String = g["item"]["rar"]
		if rar != "normal" or gc.distance_to(c) < 90.0:
			var nm: String = g["item"]["name"]
			var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			n.draw_rect(Rect2(gc + Vector2(-w * 0.5 - 4, -30), Vector2(w + 8, 16)), Color(0, 0, 0, 0.7))
			n.draw_string(font, gc + Vector2(-w * 0.5, -18), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ic)
	# キャラ（跳躍中は浮く）
	var lift := 0.0
	if leap_t > 0.0:
		lift = sin((1.0 - leap_t / 0.28) * PI) * 46.0
	var acol := Color(0, 0, 0, 0)
	var wcol := Color(0, 0, 0, 0)
	if eq.has("armor"):
		acol = Items.color_of(eq["armor"])
	if eq.has("weapon"):
		wcol = Items.color_of(eq["weapon"])
	Heroes.draw(n, cls, c + Vector2(0, -lift), face, t_total, swing_t / 0.25 if swing_t > 0.0 else 0.0, moving, acol, wcol)
	# 飛び道具
	for p in projs:
		var pc2 := iso(p["p"]) + Vector2(0, -16)
		var pcol: Color = p["col"]
		if p["line"]:
			var tail := iso(p["p"] - p["v"].normalized() * 0.9) + Vector2(0, -16)
			n.draw_line(tail, pc2, pcol, 2.5)
			n.draw_circle(pc2, 3.0, Color(1, 1, 1, 0.9))
		else:
			n.draw_circle(pc2, 10.0, Color(pcol.r, pcol.g, pcol.b, 0.28))
			n.draw_circle(pc2, 6.0, pcol)
			n.draw_circle(pc2, 3.0, Color(1, 1, 1, 0.9))

func _draw_boss(n: Node2D, font: Font) -> void:
	var bc := iso(boss["p"])
	if boss["tele"] > 0.0:
		n.draw_set_transform(bc, 0.0, Vector2(1.0, 0.5))
		n.draw_circle(Vector2.ZERO, 5.0 * 45.25, Color(1.0, 0.2, 0.1, 0.18 + 0.12 * sin(t_total * 20.0)))
		n.draw_arc(Vector2.ZERO, 5.0 * 45.25, 0.0, TAU, 64, Color(1.0, 0.3, 0.1, 0.9), 3.0)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	n.draw_set_transform(bc, 0.0, Vector2(1.0, 0.42))
	n.draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.5))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var col: Color = pal["en"]
	var body := Color(col.r * 0.55, col.g * 0.3, col.b * 0.3)
	n.draw_colored_polygon(PackedVector2Array([bc + Vector2(-26, 0), bc + Vector2(26, 0), bc + Vector2(20, -64), bc + Vector2(-20, -64)]), body)
	n.draw_colored_polygon(PackedVector2Array([bc + Vector2(-20, -64), bc + Vector2(-34, -90), bc + Vector2(-8, -70)]), Color(0.85, 0.8, 0.7))
	n.draw_colored_polygon(PackedVector2Array([bc + Vector2(20, -64), bc + Vector2(34, -90), bc + Vector2(8, -70)]), Color(0.85, 0.8, 0.7))
	n.draw_circle(bc + Vector2(0, -72), 15.0, body.lightened(0.15))
	n.draw_circle(bc + Vector2(-5, -74), 2.5, Color(1.0, 0.8, 0.2))
	n.draw_circle(bc + Vector2(5, -74), 2.5, Color(1.0, 0.8, 0.2))
	n.draw_circle(bc + Vector2(0, -40), 40.0 + sin(t_total * 3.0) * 3.0, Color(1.0, 0.3, 0.1, 0.10))
	var w := 90.0
	n.draw_rect(Rect2(bc + Vector2(-w * 0.5, -112), Vector2(w, 7)), Color(0, 0, 0, 0.8))
	n.draw_rect(Rect2(bc + Vector2(-w * 0.5, -112), Vector2(w * clampf(boss["hp"] / boss["max"], 0.0, 1.0), 7)), Color(0.8, 0.1, 0.1))
	var nm: String = boss["name"]
	var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	n.draw_string(font, bc + Vector2(-nw * 0.5, -118), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.8, 0.4))

class Actors extends Node2D:
	var main
	func _draw() -> void:
		main.draw_actors(self)

# ---------- HUD（ディアブロ2風：赤い体力玉、青い魔力玉、スキルベルト） ----------
# 右上の縮小マップ：輪郭・自分(赤い点)・敵(赤い点)・ボス・階段・村
class Minimap extends Control:
	var main
	func _draw() -> void:
		var sz := size
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.02, 0.02, 0.7))
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.42, 0.32, 0.18), false, 2.0)
		if main.mm_tex == null:
			return
		var k := 2.4
		var ctr := sz * 0.5
		var pp: Vector2 = main.ppos
		var org := ctr - Vector2((pp.x - pp.y) * k, (pp.x + pp.y) * k * 0.5)
		draw_set_transform_matrix(Transform2D(Vector2(k, k * 0.5), Vector2(-k, k * 0.5), org))
		draw_texture(main.mm_tex, Vector2.ZERO)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var lim := 38.0
		for i in main.e_count:
			if main.e_alive[i] == 0:
				continue
			var p: Vector2 = main.e_pos[i]
			if absf(p.x - pp.x) > lim or absf(p.y - pp.y) > lim:
				continue
			var q := org + Vector2((p.x - p.y) * k, (p.x + p.y) * k * 0.5)
			if q.x < 2.0 or q.y < 2.0 or q.x > sz.x - 2.0 or q.y > sz.y - 2.0:
				continue
			draw_rect(Rect2(q - Vector2(1.5, 1.5), Vector2(3, 3)), Color(0.95, 0.15, 0.1))
		var mk := func(c: Vector2, col: Color, r: float) -> void:
			var q := org + Vector2((c.x - c.y) * k, (c.x + c.y) * k * 0.5)
			if q.x > 2.0 and q.y > 2.0 and q.x < sz.x - 2.0 and q.y < sz.y - 2.0:
				draw_circle(q, r, col)
		mk.call(main.village_c, Color(0.5, 0.8, 1.0), 4.0)
		if main.stairs_on:
			mk.call(main.boss_c, Color(1.0, 0.9, 0.4), 4.5)
		elif not main.boss.is_empty() and main.boss["alive"]:
			mk.call(main.boss["p"], Color(1.0, 0.6, 0.2), 4.5)
		draw_circle(ctr, 4.5, Color(1.0, 0.1, 0.05))
		draw_arc(ctr, 4.5, 0.0, TAU, 16, Color(1, 1, 1), 1.5)

class Hud extends Control:
	var main
	func _draw_touch(vs: Vector2) -> void:
		var font := ThemeDB.fallback_font
		if main.stick_id != -1:
			draw_circle(main.stick_o, 80.0, Color(1, 1, 1, 0.08))
			draw_arc(main.stick_o, 80.0, 0.0, TAU, 40, Color(0.9, 0.8, 0.5, 0.5), 3.0)
			draw_circle(main.stick_p, 30.0, Color(0.9, 0.8, 0.5, 0.45))
		else:
			draw_arc(Vector2(150, 470), 80.0, 0.0, TAU, 40, Color(0.9, 0.8, 0.5, 0.18), 2.0)
			draw_string(font, Vector2(90, 474), "ドラッグで移動", HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Color(0.9, 0.85, 0.7, 0.4))
		for s in 3:
			var c: Vector2 = main.TBTN[s][0]
			var rr: float = main.TBTN[s][1]
			var held: bool = main.btn_touch.values().has(s)
			draw_circle(c, rr, Color(0.1, 0.07, 0.05, 0.75 if not held else 0.95))
			draw_arc(c, rr, 0.0, TAU, 32, Color(0.7, 0.55, 0.3), 3.0)
			var sk: Dictionary = main.skills[s]
			var nm: String = sk["n"]
			draw_string(font, c + Vector2(-rr, 5), nm, HORIZONTAL_ALIGNMENT_CENTER, rr * 2.0, 14, Color(0.95, 0.9, 0.75))
			if main.cds[s] > 0.0:
				var f: float = clampf(main.cds[s] / maxf(sk["cd"], 0.01), 0.0, 1.0)
				draw_arc(c, rr - 4.0, -PI / 2.0, -PI / 2.0 + TAU * f, 32, Color(0.2, 0.5, 1.0, 0.9), 6.0)
	func _draw() -> void:
		var vs := get_viewport_rect().size
		if main.touch_mode or OS.has_feature("mobile"):
			_draw_touch(vs)
		var r := 62.0
		_orb(Vector2(r + 14, vs.y - r - 8), r, main.php / main.pmaxhp, Color(0.75, 0.07, 0.07))
		_orb(Vector2(vs.x - r - 14, vs.y - r - 8), r, main.pmp / main.pmaxmp, Color(0.1, 0.25, 0.8))
		var w := 560.0
		var h := 58.0
		var x0 := vs.x * 0.5 - w * 0.5
		var y0 := vs.y - h - 6.0
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(x0, y0, w, h), Color(0.08, 0.06, 0.05, 0.95))
		draw_rect(Rect2(x0, y0, w, h), Color(0.42, 0.32, 0.18), false, 2.0)
		var labels := ["左クリック", "右クリック", "E"]
		for i in 3:
			var sx := x0 + 10.0 + float(i) * 96.0
			var sk: Dictionary = main.skills[i]
			draw_rect(Rect2(sx, y0 + 8.0, 88, 42), Color(0.14, 0.11, 0.09))
			var col: Color = sk["col"]
			draw_rect(Rect2(sx + 2, y0 + 10.0, 84, 38), Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, 0.9))
			draw_rect(Rect2(sx, y0 + 8.0, 88, 42), Color(0.35, 0.28, 0.16), false, 1.5)
			draw_string(font, Vector2(sx + 6, y0 + 26), sk["n"], HORIZONTAL_ALIGNMENT_LEFT, 82, 12, Color(0.95, 0.9, 0.75))
			draw_string(font, Vector2(sx + 6, y0 + 43), labels[i] + ("  MP%d" % int(sk["mp"]) if sk["mp"] > 0 else ""), HORIZONTAL_ALIGNMENT_LEFT, 80, 11, Color(0.7, 0.65, 0.55))
			var cdv: float = main.cds[i]
			if cdv > 0.0:
				var k: float = clampf(cdv / sk["cd"], 0.0, 1.0)
				draw_rect(Rect2(sx, y0 + 8.0 + 42.0 * (1.0 - k), 88, 42.0 * k), Color(0, 0, 0, 0.55))
		var ib: Rect2 = main.inv_button()
		draw_rect(ib, Color(0.12, 0.09, 0.07, 0.95))
		draw_rect(ib, Color(0.42, 0.32, 0.18), false, 2.0)
		draw_string(font, ib.position + Vector2(8, 20), "持ち物 (I)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.88, 0.7))
		if main.inv_open:
			_inventory(font)
		var cn: String = Heroes.CLASSES[main.cls]["name"]
		draw_string(font, Vector2(x0 + 310, y0 + 24), "職業: " + cn + "  (F1〜F7 / Tab)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.9, 0.85, 0.7))
		draw_string(font, Vector2(14, 26), "FPS %d   敵 %d / %d   倒した数 %d   （1〜0キー: 敵 ×1〜×10）" % [int(main.fps_avg), main._alive(), main.e_count, main.kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.9, 0.85, 0.7))
		if main.flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, vs), Color(0.6, 0.0, 0.0, minf(0.5, main.flash * 1.4)))
		var ar: Array = Areas.area(main.floor_no)
		draw_string(font, Vector2(14, 70), "ACT%d %s ・ %s ・ 階層 %d/%d  ［ ］キーで階層移動" % [ar[0], ar[1], Areas.DIFF_N[main.diff], main.floor_no, Areas.FLOORS], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.85, 0.75, 0.5))
		if main.banner_t > 0.0:
			var al: float = minf(1.0, main.banner_t)
			var bt := "ACT%d　%s" % [ar[0], ar[1]]
			draw_string(font, Vector2(vs.x * 0.5 - 200, 150), bt, HORIZONTAL_ALIGNMENT_CENTER, 400, 34, Color(0.95, 0.8, 0.45, al))
			draw_string(font, Vector2(vs.x * 0.5 - 250, 182), ar[2], HORIZONTAL_ALIGNMENT_CENTER, 500, 16, Color(0.8, 0.75, 0.65, al))
			draw_string(font, Vector2(vs.x * 0.5 - 250, 206), Areas.VNAME[ar[0]] + "（村）", HORIZONTAL_ALIGNMENT_CENTER, 500, 14, Color(0.6, 0.85, 1.0, al))
		if main.msg_t > 0.0:
			draw_string(font, Vector2(vs.x * 0.5 - 300, 250), main.msg_text, HORIZONTAL_ALIGNMENT_CENTER, 600, 20, Color(1.0, 0.9, 0.5, minf(1.0, main.msg_t)))
		draw_string(font, Vector2(14, 48), "左クリック=移動/攻撃（敵をクリック）  右クリック=スキル1  E=スキル2", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.65, 0.55))
	func _inventory(font: Font) -> void:
		var pr: Rect2 = main.inv_panel()
		draw_rect(pr, Color(0.06, 0.045, 0.04, 0.97))
		draw_rect(pr, Color(0.5, 0.38, 0.2), false, 3.0)
		draw_string(font, pr.position + Vector2(22, 34), "装備", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.9, 0.78, 0.5))
		draw_string(font, pr.position + Vector2(396, 34), "持ち物（クリックで装備／右クリックで捨てる）", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.9, 0.78, 0.5))
		var tip = null
		for s in Items.SLOTS:
			var r: Rect2 = main.eq_rect(s)
			draw_rect(r, Color(0.12, 0.09, 0.07))
			var it = main.eq.get(s, null)
			if it != null:
				var ic: Color = Items.color_of(it)
				draw_rect(r.grow(-2), Color(ic.r * 0.28, ic.g * 0.28, ic.b * 0.28, 0.95))
				draw_rect(r, ic, false, 2.0)
				draw_string(font, r.position + Vector2(3, r.size.y * 0.5 + 4), it["base"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 4, 11, ic)
				if r.has_point(main.hover_pos):
					tip = it
			else:
				draw_rect(r, Color(0.35, 0.28, 0.16), false, 1.5)
				draw_string(font, r.position + Vector2(3, r.size.y * 0.5 + 4), Items.SLOT_NAME[s], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 4, 11, Color(0.5, 0.45, 0.38))
		for k in main.BAG_N:
			var br: Rect2 = main.bag_rect(k)
			draw_rect(br, Color(0.12, 0.09, 0.07))
			draw_rect(br, Color(0.3, 0.24, 0.14), false, 1.0)
			var bi = main.bag[k]
			if bi != null:
				var bc: Color = Items.color_of(bi)
				draw_rect(br.grow(-2), Color(bc.r * 0.3, bc.g * 0.3, bc.b * 0.3, 0.95))
				draw_rect(br, bc, false, 2.0)
				draw_string(font, br.position + Vector2(2, 24), bi["base"], HORIZONTAL_ALIGNMENT_LEFT, 40, 10, bc)
				if br.has_point(main.hover_pos):
					tip = bi
		var t: Dictionary = Items.totals(main.eq)
		draw_string(font, pr.position + Vector2(22, 470), "攻撃+%d  防御+%d  生命+%d  魔力+%d  ダメージ+%d%%" % [t["dmg"], t["def"], t["life"], t["mp"], t["dpct"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.85, 0.8, 0.65))
		if tip != null:
			_tip(font, tip)
	func _tip(font: Font, it: Dictionary) -> void:
		var ls: Array = Items.lines(it)
		var w := 230.0
		var h := 48.0 + float(ls.size()) * 20.0
		var p: Vector2 = main.hover_pos + Vector2(16, 16)
		var vs := get_viewport_rect().size
		p.x = minf(p.x, vs.x - w - 6.0)
		p.y = minf(p.y, vs.y - h - 6.0)
		var ic: Color = Items.color_of(it)
		draw_rect(Rect2(p, Vector2(w, h)), Color(0.03, 0.02, 0.02, 0.97))
		draw_rect(Rect2(p, Vector2(w, h)), ic, false, 2.0)
		draw_string(font, p + Vector2(10, 22), it["name"], HORIZONTAL_ALIGNMENT_LEFT, w - 14, 15, ic)
		draw_string(font, p + Vector2(10, 40), Items.RAR[it["rar"]]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ic.darkened(0.15))
		for q in ls.size():
			var col := Color(0.7, 0.72, 1.0) if q > 0 else Color(0.7, 0.65, 0.55)
			draw_string(font, p + Vector2(10, 62 + q * 20), ls[q], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
	func _orb(c: Vector2, r: float, ratio: float, col: Color) -> void:
		draw_circle(c, r + 5.0, Color(0.42, 0.32, 0.18))
		draw_circle(c, r, Color(0.04, 0.02, 0.02))
		ratio = clampf(ratio, 0.0, 1.0)
		var top := c.y + r - 2.0 * r * ratio
		var pts := PackedVector2Array()
		for i in 64:
			var a := TAU * float(i) / 64.0
			var p := c + Vector2(cos(a), sin(a)) * (r - 1.0)
			pts.append(Vector2(p.x, maxf(p.y, top)))
		if ratio > 0.01:
			draw_colored_polygon(pts, col)
			draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.22, Color(1, 1, 1, 0.16))
