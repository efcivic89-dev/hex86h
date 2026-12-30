extends RefCounted
## 地形：丘と崖（回り込んで登る坂道）・川・溶岩・裂け目・橋・石段。
## 通れない所は main.map を 0 にするので、道さがしや当たり判定はこれまでどおり働く。高さは見た目と足もとに使う。

enum {N, CLIFF, WATER, LAVA, CHASM, BRIDGE, STAIR, WILD}
const HTOP := 2.7
var main
var MW := 120
var MH := 120
var tt := PackedByteArray()          # マスの種類
var hc := PackedFloat32Array()       # マスの高さ
var hv := PackedFloat32Array()       # 角の高さ（歩く面）
var hm := PackedFloat32Array()       # 角の高さ（見た目の地面。橋の下は水底）
var cor := PackedByteArray()         # 通路のマス
var runs: Array = []                 # 通路の1歩ごと [x, y, 向き(0=横 1=縦)]
var flow := {}                       # 川のマス → 流れの向き
var tops: Array = []                 # 丘の上の中心 [位置, 種類]
var stairs: Array = []               # 石段 [位置, 向き, 高さ]
var sq := PackedByteArray()          # 石積みの壇のふち（まっすぐな側面）
var solid: Array = []                # 置物でふさがるマス
var deco: Array = []                 # 置物 [モデル, 位置, 向き, 大きさ]
var rugs: Array = []                 # じゅうたん [中心, 大きさ, 色]
var shafts: Array = []               # 光の柱 [位置, 色]
var any := false
var liquid := N
var hills := false

func _init(m) -> void:
	main = m

func reset() -> void:
	MW = main.MW
	MH = main.MH
	tt.resize(MW * MH)
	tt.fill(0)
	hc.resize(MW * MH)
	hc.fill(0.0)
	cor.resize(MW * MH)
	cor.fill(0)
	hv.resize((MW + 1) * (MH + 1))
	hv.fill(0.0)
	hm = hv.duplicate()
	sq.resize(MW * MH)
	sq.fill(0)
	solid.clear()
	deco.clear()
	rugs.clear()
	shafts.clear()
	runs.clear()
	flow.clear()
	tops.clear()
	stairs.clear()
	any = false
	hills = false
	liquid = N

func i_at(x: float, y: float) -> int:
	var ix := int(floor(x))
	var iy := int(floor(y))
	return -1 if ix < 0 or iy < 0 or ix >= MW or iy >= MH else iy * MW + ix

## 弾や視線が通りぬける所（水・溶岩・裂け目の上）
func open_at(x: float, y: float) -> bool:
	var i := i_at(x, y)
	return i >= 0 and any and tt[i] >= WATER and tt[i] <= CHASM

func see(i: int) -> bool:
	return any and tt[i] >= CLIFF and tt[i] <= CHASM

func ground(p: Vector2) -> float:
	if not any:
		return 0.0
	var ix := int(floor(p.x))
	var iy := int(floor(p.y))
	if ix < 0 or iy < 0 or ix >= MW or iy >= MH:
		return 0.0
	var w := MW + 1
	var a := iy * w + ix
	var u := p.x - float(ix)
	var v := p.y - float(iy)
	return lerpf(lerpf(hv[a], hv[a + 1], u), lerpf(hv[a + w], hv[a + w + 1], u), v)

func mark_run(x: int, y: int, dir: int) -> void:
	runs.append([x, y, dir])

# ================================================= 作る
## 四角い部屋をくずす：野外は岸辺のような形、地下は八角形や十字形
func _shape(rng: RandomNumberGenerator, big: Array, out: bool) -> void:
	for r in main.rooms_list:
		var rr: Rect2i = r
		if rr == main.vrect:
			continue
		var c := Vector2(rr.position) + Vector2(rr.size) * 0.5
		var hx := Vector2(rr.size) * 0.5
		var s := rng.randf() * TAU
		var n := 4.0 if big.has(rr) else rng.randf_range(2.3, 3.6)
		var am := 0.03 if big.has(rr) else 0.13
		var cut := rng.randi_range(1, 3)
		var kind := rng.randi() % 3
		for y in range(rr.position.y, rr.end.y):
			for x in range(rr.position.x, rr.end.x):
				var i := y * MW + x
				if cor[i] == 1:
					continue
				var d := (Vector2(x + 0.5, y + 0.5) - c) / hx
				if out:
					if pow(absf(d.x), n) + pow(absf(d.y), n) > pow(1.0 + am * _noise(d.angle(), s), n):
						main.map[i] = 0
				else:
					var ex := mini(x - rr.position.x, rr.end.x - 1 - x)
					var ey := mini(y - rr.position.y, rr.end.y - 1 - y)
					if (kind == 0 and ex + ey < cut) or (kind == 1 and ex < cut and ey < cut):
						main.map[i] = 0
	if not out:
		return
	# 野外の道は広さがゆらぐ
	var fn := FastNoiseLite.new()
	fn.seed = rng.randi()
	fn.frequency = 0.09
	for u in runs:
		var g := fn.get_noise_2d(u[0], u[1])
		var lo := 1 if g > -0.05 else 0
		var hi := 1 if g < 0.12 else 0
		for k in range(-lo, 2 + hi):
			var x: int = u[0] + (k if u[2] == 1 else 0)
			var y: int = u[1] + (k if u[2] == 0 else 0)
			if x > 1 and y > 1 and x < MW - 2 and y < MH - 2 and not main.vrect.grow(2).has_point(Vector2i(x, y)):
				main.map[y * MW + x] = 1
				if cor[y * MW + x] == 0:
					cor[y * MW + x] = 2

## 階ごとの地形の種類
const KIND := {1: WATER, 2: WATER, 3: WATER, 4: CHASM, 5: CHASM, 6: CHASM, 7: WATER, 8: WATER, 9: WATER, 10: WATER, 11: WATER, 12: CHASM, 13: LAVA, 14: LAVA, 15: LAVA, 16: CHASM, 17: CHASM, 18: LAVA}

func build(rng: RandomNumberGenerator, big: Array, out: bool) -> void:
	any = true
	liquid = KIND.get(main.floor_no, WATER)
	var bossr: Vector2 = main.boss_c
	_shape(rng, big, out)
	# 丘
	for r in big:
		var rr: Rect2i = r
		if Vector2(rr.get_center()).distance_to(bossr) < 4.0:
			continue
		var m := mini(rr.size.x, rr.size.y)
		if m >= 21:
			_spiral(rng, rr, out)
		elif m >= 14:
			_plateau(rng, rr, out)
	for r in main.rooms_list:
		var rr2: Rect2i = r
		if big.has(rr2) or rr2 == main.vrect or Vector2(rr2.get_center()).distance_to(bossr) < 4.0:
			continue
		if mini(rr2.size.x, rr2.size.y) >= 13 and rng.randf() < 0.55:
			_plateau(rng, rr2, out)
	# 川（溶岩の流れ・裂け目）を2本
	for k in 2:
		_river(rng, k, out)
	_pools(rng, out)
	_split()
	_reach()
	if not out:
		_furnish(rng)
	for i in solid:
		main.blk[i] = true
	_verts()

func _noise(a: float, s: float) -> float:
	return sin(a * 3.0 + s) * 0.5 + sin(a * 5.0 + s * 2.3) * 0.32 + sin(a * 2.0 - s * 1.7) * 0.4

func _cell(x: int, y: int, t: int, h: float) -> void:
	var i := y * MW + x
	tt[i] = t
	hc[i] = h
	main.map[i] = 1 if (t == N or t == BRIDGE or t == STAIR) else 0

## 回りながら登る丘：外の崖 → 坂道 → 内の崖 → 頂上
func _spiral(rng: RandomNumberGenerator, r: Rect2i, _out: bool) -> void:
	var c := Vector2(r.get_center()) + Vector2(0.5, 0.5)
	var B := float(mini(r.size.x, r.size.y)) * 0.5 - 2.4
	var s := rng.randf() * TAU
	var th0 := rng.randf() * TAU
	var cw := 1.0 if rng.randf() < 0.5 else -1.0
	hills = true
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var d := Vector2(x + 0.5, y + 0.5) - c
			var a := d.angle()
			var q := B * (1.0 + 0.055 * _noise(a, s)) - d.length()      # 外の縁から何マス内側か
			if q < 0.0:
				continue
			var t := fposmod((a - th0) * cw / TAU, 1.0)
			var h := HTOP * clampf((t - 0.05) / 0.73, 0.0, 1.0)
			if q < 1.5:                       # 外の崖。はじめの所だけ開いている
				if t < 0.085 or t > 0.985:
					_cell(x, y, N, 0.0)
				else:
					_cell(x, y, CLIFF, h * clampf(q / 1.5, 0.15, 0.9))
			elif q < 4.0:                     # 坂道
				if t > 0.93:
					_cell(x, y, CLIFF, HTOP * 0.55)     # 行き止まりの壁
				else:
					_cell(x, y, N, h)
			elif q < 5.5:                     # 内の崖。登りきった所だけ開いている
				if t > 0.80 and t <= 0.93:
					_cell(x, y, N, HTOP)
				else:
					_cell(x, y, CLIFF, lerpf(h if t <= 0.93 else HTOP * 0.55, HTOP, clampf((q - 4.0) / 1.5, 0.1, 0.9)))
			else:
				_cell(x, y, N, HTOP)
	tops.append([c, "spiral"])

## 低い台地・地下では石の壇：坂か石段が1か所
func _plateau(rng: RandomNumberGenerator, r: Rect2i, out: bool) -> void:
	var c := Vector2(r.get_center()) + Vector2(0.5, 0.5)
	var R := Vector2(r.size) * 0.5 - Vector2(2.6, 2.6)
	var B := minf(R.x, R.y)
	var s := rng.randf() * TAU
	var H := 1.2 if not out else rng.randf_range(1.2, 1.7)
	var side := rng.randi() % 4
	var dir := Vector2.RIGHT.rotated(float(side) * PI * 0.5)
	var lat := Vector2(-dir.y, dir.x)
	hills = true
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var d := Vector2(x + 0.5, y + 0.5) - c
			var q := 0.0
			if out:
				q = B * (1.0 + 0.07 * _noise(d.angle(), s)) - d.length()
			else:
				q = minf(R.x - absf(d.x), R.y - absf(d.y))
			var lx := d.dot(lat)
			var u := d.dot(dir)
			var edge := (B if out else (R.x if absf(dir.x) > 0.5 else R.y))
			if absf(lx) < 1.5 and u > edge - 2.3 and u < edge + 0.9:
				_cell(x, y, N if out else STAIR, H * clampf((edge + 0.7 - u) / 3.0, 0.0, 1.0))
				continue
			if q < 0.0:
				continue
			if not out and q < 1.05:
				_cell(x, y, CLIFF, H)
				sq[y * MW + x] = 1
			elif out and q < 1.45:
				_cell(x, y, CLIFF, H * clampf(q / 1.45, 0.1, 0.9))
			else:
				_cell(x, y, N, H)
	if not out:
		stairs.append([c + dir * ((R.x if absf(dir.x) > 0.5 else R.y) - 0.8), dir, H])
	tops.append([c, "plateau"])

func _river(rng: RandomNumberGenerator, k: int, out: bool) -> void:
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, MW, MH)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	var fn := FastNoiseLite.new()
	fn.seed = rng.randi()
	fn.frequency = 0.045
	var vr: Rect2i = main.vrect.grow(4)
	var bc: Vector2 = main.boss_c
	for y in MH:
		for x in MW:
			var i := y * MW + x
			var p := Vector2i(x, y)
			if vr.has_point(p) or tt[i] != N or hc[i] > 0.0 or _hill_near(x, y) or Vector2(x, y).distance_to(bc) < 9.0:
				g.set_point_solid(p, true)
				continue
			var w := 1.0 + 7.0 * absf(fn.get_noise_2d(x, y)) * 2.0
			if cor[i] == 1:
				w += 16.0
			elif cor[i] == 2:
				w += 8.0
			elif main.map[i] == 1:
				w *= 0.45
			g.set_point_weight_scale(p, w)
	var a := Vector2i.ZERO
	var b := Vector2i.ZERO
	var path: Array[Vector2i] = []
	for q in 8:
		if (k + q) % 2 == 0:
			a = Vector2i(1, rng.randi_range(4, MH - 5))
			b = Vector2i(MW - 2, rng.randi_range(4, MH - 5))
		else:
			a = Vector2i(rng.randi_range(4, MW - 5), 1)
			b = Vector2i(rng.randi_range(4, MW - 5), MH - 2)
		if g.is_point_solid(a) or g.is_point_solid(b):
			continue
		# 部屋の近くを通す（見えない所を流れても意味がないので）
		var mid := Vector2i.ZERO
		for z in 20:
			var mr: Rect2i = main.rooms_list[rng.randi() % main.rooms_list.size()]
			mid = Vector2i(rng.randi_range(mr.position.x - 1, mr.end.x), rng.randi_range(mr.position.y - 1, mr.end.y))
			if not g.is_point_solid(mid):
				break
		if g.is_point_solid(mid):
			continue
		var p1 := g.get_id_path(a, mid)
		var p2 := g.get_id_path(mid, b)
		if p1.is_empty() or p2.is_empty():
			continue
		path = p1
		path.append_array(p2)
		if path.size() > 30:
			break
	if path.size() < 30:
		return
	var wid := (1.7 if out else 1.35)
	for j in path.size():
		var p: Vector2i = path[j]
		var f := Vector2(path[mini(j + 4, path.size() - 1)] - path[maxi(j - 4, 0)]).normalized()
		var rad := wid + 0.45 * sin(float(j) * 0.21 + float(k) * 2.0)
		for oy in range(-3, 4):
			for ox in range(-3, 4):
				var x := p.x + ox
				var y := p.y + oy
				if x < 1 or y < 1 or x >= MW - 1 or y >= MH - 1 or Vector2(ox, oy).length() > rad:
					continue
				var i := y * MW + x
				if g.is_point_solid(Vector2i(x, y)):
					continue
				if cor[i] >= 1:
					if tt[i] == N:
						_cell(x, y, BRIDGE, 0.10)
				elif tt[i] == N:
					_cell(x, y, liquid, -0.9)
				flow[i] = f

func _hill_near(x: int, y: int) -> bool:
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var nx := x + ox * 2
			var ny := y + oy * 2
			if nx >= 0 and ny >= 0 and nx < MW and ny < MH:
				var i := ny * MW + nx
				if tt[i] == CLIFF or tt[i] == STAIR or hc[i] > 0.01:
					return true
	return false

## 部屋の中のたまり（池・溶岩だまり・穴）
func _pools(rng: RandomNumberGenerator, _out: bool) -> void:
	for r in main.rooms_list:
		var rr: Rect2i = r
		if rr == main.vrect or Vector2(rr.get_center()).distance_to(main.boss_c) < 5.0 or rng.randf() > 0.5:
			continue
		for q in 6:
			var c := Vector2(rng.randf_range(rr.position.x + 3.0, rr.end.x - 3.0), rng.randf_range(rr.position.y + 3.0, rr.end.y - 3.0))
			var rad := rng.randf_range(1.5, 2.7)
			var s := rng.randf() * TAU
			var ok := true
			for y in range(int(c.y - rad - 1.5), int(c.y + rad + 2.5)):
				for x in range(int(c.x - rad - 1.5), int(c.x + rad + 2.5)):
					var i := i_at(x, y)
					if i < 0 or cor[i] >= 1 or tt[i] != N or hc[i] > 0.0:
						ok = false
			if not ok:
				continue
			for y in range(int(c.y - rad - 1.0), int(c.y + rad + 2.0)):
				for x in range(int(c.x - rad - 1.0), int(c.x + rad + 2.0)):
					var d := Vector2(x + 0.5, y + 0.5) - c
					if d.length() < rad * (1.0 + 0.16 * _noise(d.angle(), s)):
						_cell(x, y, liquid, -0.9)
						flow[y * MW + x] = Vector2(-d.y, d.x).normalized() * 0.35
			break

## 高さの違う床が崖なしでくっついた所は、高い方を崖にする
func _split() -> void:
	for r in 3:
		var bad := {}
		for y in range(1, MH):
			for x in range(1, MW):
				var lo := 99.0
				for o in [0, -1, -MW, -MW - 1]:
					var i: int = y * MW + x + o
					if main.map[i] == 1 or tt[i] == N:
						lo = minf(lo, hc[i])
				for o in [0, -1, -MW, -MW - 1]:
					var i: int = y * MW + x + o
					if main.map[i] == 1 and tt[i] == N and hc[i] - lo > 0.62:
						bad[i] = lo
		for i in bad:
			tt[i] = CLIFF
			hc[i] = (hc[i] + float(bad[i])) * 0.5
			main.map[i] = 0

# ================================================= 地下の部屋のしつらえ
func _free1(x: int, y: int) -> bool:
	var i := y * MW + x
	return main.map[i] == 1 and tt[i] == N and hc[i] < 0.01 and cor[i] == 0 and not solid.has(i)

## 置いても道がふさがらないか（まわり8マスの歩ける所がひと続きなら安全）
func _can(x: int, y: int) -> bool:
	if x < 3 or y < 3 or x > MW - 4 or y > MH - 4 or not _free1(x, y):
		return false
	var ch := 0
	var last := false
	var ring := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
	for k in ring.size():
		var j: int = (y + ring[k].y) * MW + x + ring[k].x
		var w: bool = main.map[j] == 1 and not solid.has(j)
		if k > 0 and w != last:
			ch += 1
		last = w
	return ch <= 2

func _put(nm: String, x: int, y: int, off: Vector2, yaw: float, sc: float = 1.0, more: Array = []) -> bool:
	var add: Array = []
	for c in [Vector2i(x, y)] + more:
		if not _can(c.x, c.y):
			for i in add:
				solid.erase(i)
			return false
		solid.append(c.y * MW + c.x)
		add.append(c.y * MW + c.x)
	deco.append([nm, Vector2(x + 0.5, y + 0.5) + off, yaw, sc])
	return true

const SHC := {3: Color(0.45, 0.55, 0.75), 5: Color(1.0, 0.8, 0.5), 6: Color(1.0, 0.8, 0.45), 9: Color(0.5, 0.8, 0.45), 12: Color(0.5, 0.75, 1.0), 14: Color(0.9, 0.35, 0.3), 15: Color(1.0, 0.4, 0.2), 17: Color(0.6, 0.4, 1.0), 18: Color(0.8, 0.3, 0.7)}
const RUGC := {3: Color(0.24, 0.04, 0.05), 5: Color(0.10, 0.18, 0.12), 6: Color(0.08, 0.10, 0.26), 9: Color(0.10, 0.16, 0.08), 12: Color(0.07, 0.12, 0.24), 14: Color(0.32, 0.03, 0.03), 15: Color(0.30, 0.05, 0.02), 17: Color(0.15, 0.05, 0.26), 18: Color(0.26, 0.02, 0.10)}
func _furnish(rng: RandomNumberGenerator) -> void:
	var f: int = main.floor_no
	var pool := ["crypt", "hall", "library", "torture", "altar", "hall", "crypt"]
	if f in [5, 6]:
		pool = ["hall", "crypt", "altar", "hall", "crypt"]
	elif f in [12]:
		pool = ["crypt", "ice", "hall", "ice", "altar"]
	var n := rng.randi() % pool.size()
	for r in main.rooms_list:
		var rr: Rect2i = r
		if rr == main.vrect:
			continue
		var c := Vector2(rr.position) + Vector2(rr.size) * 0.5
		var x0 := rr.position.x
		var y0 := rr.position.y
		var x1 := rr.end.x - 1
		var y1 := rr.end.y - 1
		var raised := false
		for tp in tops:
			if rr.has_point(Vector2i(tp[0])):
				raised = true
		var boss: bool = Vector2(rr.get_center()).distance_to(main.boss_c) < 4.0
		if boss:
			rugs.append([c, Vector2(3.4, float(rr.size.y) - 2.0), RUGC.get(f, Color(0.3, 0.03, 0.03))])
			for y in range(y0 + 2, y1 - 1, 4):
				for x in [x0 + 2, x1 - 2]:
					_put("column", x, y, Vector2.ZERO, 0.0, 1.0)
			_put("altar", int(c.x), y0 + 1, Vector2(0, 0.1), 0.0, 1.0, [Vector2i(int(c.x) - 1, y0 + 1), Vector2i(int(c.x) + 1, y0 + 1)])
			for x in [int(c.x) - 3, int(c.x) + 3]:
				_put("candela", x, y0 + 1, Vector2.ZERO, rng.randf() * TAU)
			shafts.append([c, SHC.get(f, Color(0.5, 0.6, 0.8))])
			continue
		if raised:
			for y in [y0 + 1, y1 - 1]:
				for x in [x0 + 1, x1 - 1]:
					_put("candela" if rng.randf() < 0.4 else ("column_b" if rng.randf() < 0.4 else "column"), x, y, Vector2.ZERO, rng.randf() * TAU)
			shafts.append([c, SHC.get(f, Color(0.5, 0.6, 0.8))])
			continue
		n += 1
		match String(pool[n % pool.size()]):
			"crypt":
				for y in range(y0 + 2, y1 - 1, 4):
					for x in range(x0 + 2, x1, 3):
						if rng.randf() < 0.88:
							_put("sarcoph", x, y, Vector2(0, 0.5), (0.0 if rng.randf() < 0.8 else rng.randf_range(-0.12, 0.12)), 1.0, [Vector2i(x, y + 1)])
				for k in 3:
					_put("urns", rng.randi_range(x0, x1), y0, Vector2.ZERO, rng.randf() * TAU, 1.0)
			"hall":
				for y in range(y0 + 2, y1 - 1, 4):
					for x in range(x0 + 2, x1 - 1, 4):
						if absf(float(x) + 0.5 - c.x) > 1.6:
							_put("column" if rng.randf() < 0.72 else "column_b", x, y, Vector2.ZERO, float(rng.randi() % 4) * PI * 0.5)
				rugs.append([c, Vector2(2.4, float(rr.size.y) - 3.0), RUGC.get(f, Color(0.3, 0.03, 0.03))])
				shafts.append([c, SHC.get(f, Color(0.5, 0.6, 0.8))])
			"library":
				for x in range(x0, x1 - 1, 2):
					_put("shelf", x, y0, Vector2(0.5, -0.22), 0.0, 1.0, [Vector2i(x + 1, y0)])
				for y in range(y0 + 2, y1 - 1, 2):
					_put("shelf", x0, y, Vector2(-0.22, 0.5), PI * 0.5, 1.0, [Vector2i(x0, y + 1)])
				for y in range(y0 + 4, y1 - 2, 4):
					_put("shelf", int(c.x) + 1, y, Vector2(0.5, 0.0), 0.0, 1.0, [Vector2i(int(c.x) + 2, y)])
				_put("candela", int(c.x) - 1, int(c.y), Vector2.ZERO, 0.0)
				rugs.append([c + Vector2(-0.5, 0.5), Vector2(3.0, 4.4), RUGC.get(f, Color(0.3, 0.03, 0.03))])
			"torture":
				_put("rack", int(c.x) - 2, int(c.y), Vector2(0, 0.5), rng.randf_range(-0.3, 0.3), 1.0, [Vector2i(int(c.x) - 2, int(c.y) + 1)])
				_put("rack", int(c.x) + 2, int(c.y) - 1, Vector2(0, 0.5), rng.randf_range(-0.3, 0.3), 1.0, [Vector2i(int(c.x) + 2, int(c.y))])
				for k in 7:
					deco.append(["chain_h", Vector2(rng.randf_range(x0 + 1.0, x1), rng.randf_range(y0 + 1.0, y1)), rng.randf() * TAU, 1.0])
				_put("candela", int(c.x), int(c.y) + 3, Vector2.ZERO, 0.0)
			"altar":
				_put("altar", int(c.x), y0 + 2, Vector2.ZERO, 0.0, 1.0, [Vector2i(int(c.x) - 1, y0 + 2), Vector2i(int(c.x) + 1, y0 + 2)])
				_put("candela", int(c.x) - 3, y0 + 2, Vector2.ZERO, 0.4)
				_put("candela", int(c.x) + 3, y0 + 2, Vector2.ZERO, 1.1)
				rugs.append([Vector2(c.x, c.y + 1.0), Vector2(2.2, float(rr.size.y) - 4.5), RUGC.get(f, Color(0.3, 0.03, 0.03))])
				shafts.append([Vector2(int(c.x) + 0.5, y0 + 3.0), SHC.get(f, Color(0.5, 0.6, 0.8))])
			"ice":
				for k in 14:
					var x := rng.randi_range(x0, x1)
					var y := rng.randi_range(y0, y1)
					_put("icicle" if rng.randf() < 0.75 else "stalag", x, y, Vector2.ZERO, rng.randf() * TAU, rng.randf_range(0.7, 1.25))
	# 部屋の入口の門
	var ar: Array = []
	for u in runs:
		var x: int = u[0]
		var y: int = u[1]
		var d := Vector2i(1, 0) if u[2] == 0 else Vector2i(0, 1)
		var s := Vector2i(d.y, d.x)
		var a := Vector2i(x, y)
		if x < 4 or y < 4 or x > MW - 5 or y > MH - 5:
			continue
		if not (_w(a) and _w(a + s)) or _w(a - s) or _w(a + s * 2):
			continue
		var op := false
		for g in [1, -1]:
			if _w(a + d * g - s) and _w(a + d * g + s * 2):
				op = true
		if not op:
			continue
		var p := Vector2(a) + Vector2(0.5, 0.5) + Vector2(s) * 0.5
		var ok := not Rect2(main.vrect).grow(3.0).has_point(p)
		for q in ar:
			if p.distance_to(q) < 3.2:
				ok = false
		if ok:
			ar.append(p)
			deco.append(["arch", p, PI * 0.5 if u[2] == 0 else 0.0, 1.0])

func _w(c: Vector2i) -> bool:
	var i := c.y * MW + c.x
	return main.map[i] == 1 and tt[i] == N

## 村から歩いて行けない切れはしは、岩や木でふさぐ
func _reach() -> void:
	var seen := PackedByteArray()
	seen.resize(MW * MH)
	var st := i_at(main.vrect.get_center().x, main.vrect.get_center().y)
	var q := PackedInt32Array([st])
	seen[st] = 1
	var h := 0
	while h < q.size():
		var c := q[h]
		h += 1
		for o in [1, -1, MW, -MW]:
			var n: int = c + o
			if n >= 0 and n < MW * MH and seen[n] == 0 and main.map[n] == 1:
				seen[n] = 1
				q.append(n)
	for i in MW * MH:
		if main.map[i] == 1 and seen[i] == 0:
			main.map[i] = 0
			if tt[i] == N or tt[i] == STAIR:
				tt[i] = WILD if hc[i] < 0.05 else CLIFF

func _verts() -> void:
	var w := MW + 1
	for y in range(1, MH):
		for x in range(1, MW):
			var sw := 0.0
			var nw := 0
			var sg := 0.0
			var ng := 0
			var sl := 0.0
			var nl := 0
			var sc := 0.0
			var nc := 0
			var hq := 0.0
			for o in [0, -1, -MW, -MW - 1]:
				var i: int = y * MW + x + o
				var t := tt[i]
				if sq[i] == 1:
					hq = maxf(hq, hc[i])
					continue
				match t:
					BRIDGE:
						sw += hc[i]
						nw += 1
						nl += 1
						sl += -0.9
					WATER, LAVA, CHASM:
						sl += -0.9
						nl += 1
					CLIFF:
						sc += hc[i]
						nc += 1
					_:
						sw += hc[i]
						nw += 1
						sg += hc[i]
						ng += 1
			var v := y * w + x
			hv[v] = sw / float(nw) if nw > 0 else (sc / float(nc) if nc > 0 else hq)
			if ng > 0:
				hm[v] = sg / float(ng)
			elif nc > 0:
				hm[v] = sc / float(nc)
			else:
				hm[v] = sl / float(nl) if nl > 0 else hq
				if liquid == CHASM and nl > 0:
					hm[v] = -4.6

## いちばん近い水・溶岩までの距離（7.5マスまで）
func near_liquid(p: Vector2) -> float:
	if not any or liquid == CHASM:
		return 99.0
	var best := 99.0
	var cx := int(p.x)
	var cy := int(p.y)
	for y in range(maxi(0, cy - 7), mini(MH, cy + 8)):
		for x in range(maxi(0, cx - 7), mini(MW, cx + 8)):
			var t := tt[y * MW + x]
			if t == liquid or t == BRIDGE:
				best = minf(best, Vector2(x + 0.5, y + 0.5).distance_to(p))
	return best

## 近くの歩ける所へずらす
func fix(p: Vector2, flat: bool = false) -> Vector2:
	for r in 12:
		for k in 12:
			var q := p + Vector2.from_angle(float(k) * TAU / 12.0) * float(r) * 0.8
			if main.walkable(q.x, q.y) and (not any or (tt[i_at(q.x, q.y)] == N and cor[i_at(q.x, q.y)] != 1)) and (not flat or absf(ground(q)) < 0.02):
				return q
	return p

func has_flat(p: Vector2, r: float) -> bool:
	if not any:
		return true
	for k in 12:
		var q := p + Vector2.from_angle(float(k) * TAU / 12.0) * r
		var i := i_at(q.x, q.y)
		if i < 0 or tt[i] != N or absf(hc[i]) > 0.01:
			return false
	return true
