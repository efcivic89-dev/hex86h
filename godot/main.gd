extends Node2D
## 墜ちた聖域 Godot版 — 移行の土台（プロトタイプ）
## ・アイソメ表示（Web版と同じ TW=64 / TH=32、座標は「マス」単位）
## ・敵は MultiMesh で一括描画（数千体でも1回の描画命令）
## ・敵の更新は4分割して1フレームに1/4だけ動かす（スマホでも軽い）
## ・操作: 左クリック=移動/攻撃  スペース or 右クリック=ノヴァ  1〜0=敵の倍率(1〜10倍)

const TW := 64.0
const TH := 32.0
const MW := 120
const MH := 120
const BASE_ENEMIES := 500
const WALK_SPEED := 6.0          # マス/秒（ディアブロ2の走り相当）
const ENEMY_SPEED := 2.6
const AGGRO := 14.0
const ENEMY_SLICES := 4

var map := PackedByteArray()      # 1=床 0=壁
var rng := RandomNumberGenerator.new()

# プレイヤー
var ppos := Vector2.ZERO
var ptarget := Vector2.ZERO
var moving := false
var php := 1000.0
var pmp := 600.0
var pmaxhp := 1000.0
var pmaxmp := 600.0
var swing_t := 0.0
var nova_t := 0.0
var nova_cd := 0.0
var kills := 0

# 敵（PackedArray で持つ＝GDScriptでも速い）
var e_pos := PackedVector2Array()
var e_hp := PackedFloat32Array()
var e_alive := PackedByteArray()
var e_count := 0
var mult := 10
var slice := 0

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
	_gen_map()
	_build_floor()
	_build_enemies()
	actors = Actors.new()
	actors.main = self
	actors.z_index = 2
	add_child(actors)
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	cam.zoom = Vector2(1.3, 1.3)   # ディアブロ2風の表示範囲（Web版 VZ=1.3 と同じ）
	add_child(cam)
	cam.make_current()
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = Hud.new()
	hud.main = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(hud)
	ptarget = ppos

# ---------- マップ生成（部屋＋通路） ----------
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
	var c := rooms[0].get_center()
	ppos = Vector2(c.x + 0.5, c.y + 0.5)

func _make_tileset() -> TileSet:
	# 暗い石畳（ディアブロ2風の落ち着いた色）と壁の2種類を絵として生成
	var img := Image.create(128, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for t in 2:
		var base := Color(0.30, 0.27, 0.23) if t == 0 else Color(0.13, 0.11, 0.10)
		for y in 32:
			for x in 64:
				var dx: float = abs(x - 31.5) / 32.0
				var dy: float = abs(y - 15.5) / 16.0
				if dx + dy <= 1.0:
					var n := float((x * 73 + y * 151 + t * 31) % 17) / 17.0 * 0.07
					var edge := 0.0
					if dx + dy > 0.9:
						edge = -0.09
					var col := Color(base.r + n + edge, base.g + n + edge, base.b + n + edge, 1)
					img.set_pixel(t * 64 + x, y, col)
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

func _build_floor() -> void:
	floor_layer = TileMapLayer.new()
	floor_layer.tile_set = _make_tileset()
	add_child(floor_layer)
	for y in MH:
		for x in MW:
			var is_floor := map[y * MW + x] == 1
			# 壁は床に隣接するマスだけ描く（描画マス数を減らして軽くする）
			if is_floor:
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
				var c := body.lerp(dark, float(x) / 40.0 + float(y) / 90.0)
				img.set_pixel(x, y, c)
	# 目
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
	var placed := 0
	var tries := 0
	while placed < e_count and tries < e_count * 40:
		tries += 1
		var x := rng.randf_range(2, MW - 2)
		var y := rng.randf_range(2, MH - 2)
		if not walkable(x, y):
			continue
		if Vector2(x, y).distance_to(ppos) < 9.0:
			continue
		e_pos[placed] = Vector2(x, y)
		e_hp[placed] = 30.0
		e_alive[placed] = 1
		placed += 1
	e_count = placed
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	var q := QuadMesh.new()
	q.size = Vector2(24, 36)
	mm.mesh = q
	mm.instance_count = e_count
	mm.visible_instance_count = e_count
	buf.resize(e_count * 8)
	for i in e_count:
		buf[i * 8 + 0] = 1.0
		buf[i * 8 + 5] = 1.0
	mmi = MultiMeshInstance2D.new()
	mmi.multimesh = mm
	mmi.texture = _enemy_texture()
	mmi.z_index = 1
	add_child(mmi)

# ---------- 入力 ----------
func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			var w := get_global_mouse_position()
			var g := inv_iso(w)
			ptarget = g
			moving = true
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			_nova()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_SPACE:
			_nova()
		elif ev.keycode >= KEY_1 and ev.keycode <= KEY_9:
			_set_mult(ev.keycode - KEY_0)
		elif ev.keycode == KEY_0:
			_set_mult(10)

func _set_mult(m: int) -> void:
	mult = m
	_build_enemies()

func _nova() -> void:
	if nova_cd > 0.0 or pmp < 20.0:
		return
	nova_cd = 0.6
	pmp -= 20.0
	nova_t = 0.45
	var r2 := 4.5 * 4.5
	for i in e_count:
		if e_alive[i] == 1 and e_pos[i].distance_squared_to(ppos) < r2:
			e_hp[i] -= 60.0
			if e_hp[i] <= 0.0:
				e_alive[i] = 0
				kills += 1

# ---------- 更新 ----------
func _process(dt: float) -> void:
	dt = min(dt, 0.05)
	t_total += dt
	fps_avg += (1.0 / max(dt, 0.0001) - fps_avg) * 0.05
	nova_cd = max(0.0, nova_cd - dt)
	nova_t = max(0.0, nova_t - dt)
	pmp = min(pmaxmp, pmp + 8.0 * dt)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		ptarget = inv_iso(get_global_mouse_position())
		moving = true
	_update_player(dt)
	_update_enemies(dt)
	cam.position = iso(ppos) + Vector2(0, -16)
	hud.queue_redraw()
	actors.queue_redraw()
	if shot_path != "" and shot_after >= 0.0 and t_total > shot_after:
		var img := get_viewport().get_texture().get_image()
		img.save_png(shot_path)
		print("SHOT ", shot_path, " fps=", snappedf(fps_avg, 0.1), " enemies=", e_count, " alive=", e_alive.count(1) if false else _alive())
		get_tree().quit()

func _alive() -> int:
	var n := 0
	for i in e_count:
		n += e_alive[i]
	return n

func _update_player(dt: float) -> void:
	if not moving:
		return
	var d := ptarget - ppos
	var l := d.length()
	if l < 0.15:
		moving = false
		return
	var step: float = min(l, WALK_SPEED * dt)
	var nx := ppos + d / l * step
	if walkable(nx.x, ppos.y):
		ppos.x = nx.x
	if walkable(ppos.x, nx.y):
		ppos.y = nx.y

func _update_enemies(dt: float) -> void:
	# 1フレームで全体の1/ENEMY_SLICES だけ動かす（その分 dt を4倍して見た目の速度は同じ）
	var sdt := dt * ENEMY_SLICES
	var start := slice
	var i := start
	var a2 := AGGRO * AGGRO
	while i < e_count:
		if e_alive[i] == 1:
			var p := e_pos[i]
			var d := ppos - p
			var l2 := d.length_squared()
			if l2 < a2 and l2 > 0.6:
				var l := sqrt(l2)
				var nx := p.x + d.x / l * ENEMY_SPEED * sdt
				var ny := p.y + d.y / l * ENEMY_SPEED * sdt
				if walkable(nx, p.y):
					p.x = nx
				if walkable(p.x, ny):
					p.y = ny
				e_pos[i] = p
			elif l2 <= 0.6:
				php = max(0.0, php - 3.0 * sdt)
		i += ENEMY_SLICES
	slice = (slice + 1) % ENEMY_SLICES
	# 描画用バッファ（毎フレーム1回だけ書いて set で渡す）
	for k in e_count:
		var s := iso(e_pos[k])
		var o := k * 8
		if e_alive[k] == 1:
			buf[o + 3] = s.x
			buf[o + 7] = s.y - 14.0
		else:
			buf[o + 3] = -99999.0
			buf[o + 7] = -99999.0
	mm.buffer = buf

func draw_actors(n: Node2D) -> void:
	# ノヴァの輪
	var c := iso(ppos)
	if nova_t > 0.0:
		var k := 1.0 - nova_t / 0.45
		n.draw_arc(c, 4.5 * TW * 0.5 * k, 0.0, TAU, 48, Color(0.5, 0.8, 1.0, 1.0 - k), 3.0)
	# 影
	n.draw_set_transform(c, 0.0, Vector2(1.0, 0.42))
	n.draw_circle(Vector2.ZERO, 14.0, Color(0, 0, 0, 0.45))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# プレイヤー（簡易：鎧の戦士）
	var f := c + Vector2(0, -20)
	n.draw_rect(Rect2(f + Vector2(-7, 0), Vector2(14, 20)), Color(0.45, 0.45, 0.5))
	n.draw_rect(Rect2(f + Vector2(-7, 0), Vector2(14, 5)), Color(0.7, 0.6, 0.3))
	n.draw_circle(f + Vector2(0, -6), 6.0, Color(0.75, 0.6, 0.5))
	n.draw_rect(Rect2(f + Vector2(-8, -12), Vector2(16, 5)), Color(0.35, 0.35, 0.4))
	n.draw_rect(Rect2(f + Vector2(9, 2), Vector2(3, 16)), Color(0.8, 0.8, 0.85))

class Actors extends Node2D:
	var main
	func _draw() -> void:
		main.draw_actors(self)

# ---------- HUD（ディアブロ2風：左に赤い玉、右に青い玉、中央にスキルバー） ----------
class Hud extends Control:
	var main
	func _draw() -> void:
		var vs := get_viewport_rect().size
		var r := 62.0
		_orb(Vector2(r + 14, vs.y - r - 8), r, main.php / main.pmaxhp, Color(0.75, 0.07, 0.07), Color(0.25, 0.02, 0.02))
		_orb(Vector2(vs.x - r - 14, vs.y - r - 8), r, main.pmp / main.pmaxmp, Color(0.1, 0.25, 0.8), Color(0.02, 0.04, 0.2))
		# 中央のベルト
		var w := 560.0
		var h := 58.0
		var x0 := vs.x * 0.5 - w * 0.5
		var y0 := vs.y - h - 6.0
		draw_rect(Rect2(x0, y0, w, h), Color(0.08, 0.06, 0.05, 0.95))
		draw_rect(Rect2(x0, y0, w, h), Color(0.42, 0.32, 0.18), false, 2.0)
		for i in 10:
			var sx := x0 + 10.0 + float(i) * 54.0
			draw_rect(Rect2(sx, y0 + 8.0, 46, 42), Color(0.14, 0.11, 0.09))
			draw_rect(Rect2(sx, y0 + 8.0, 46, 42), Color(0.35, 0.28, 0.16), false, 1.5)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(14, 26), "FPS %d   敵 %d / %d   倒した数 %d   （1〜0キー: 敵 ×1〜×10）" % [int(main.fps_avg), main._alive(), main.e_count, main.kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.9, 0.85, 0.7))
		draw_string(font, Vector2(14, 48), "左クリック=移動  スペース/右クリック=ノヴァ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.65, 0.55))
	func _orb(c: Vector2, r: float, ratio: float, col: Color, dark: Color) -> void:
		draw_circle(c, r + 5.0, Color(0.42, 0.32, 0.18))
		draw_circle(c, r, Color(0.04, 0.02, 0.02))
		ratio = clamp(ratio, 0.0, 1.0)
		var top := c.y + r - 2.0 * r * ratio
		var pts := PackedVector2Array()
		for i in 64:
			var a := TAU * float(i) / 64.0
			var p := c + Vector2(cos(a), sin(a)) * (r - 1.0)
			pts.append(Vector2(p.x, max(p.y, top)))
		if ratio > 0.01:
			draw_colored_polygon(pts, col)
			draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.22, Color(1, 1, 1, 0.16))
