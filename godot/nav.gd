extends RefCounted
## 道さがし。
## 1) 1人ぶんの道：エンジン内蔵のA*（斜め歩き・壁ぎわを避ける）
## 2) みんなで使う地図：主人公までの道のりを、数フレームに分けて広く計算しておく（崖や川の向こうの敵が、回り込む道を知るため）
var m
var g: AStarGrid2D
var key := ""
var W := 120
var H := 120
var ok := PackedByteArray()        # 歩けるマス
const PER := 900                   # 1フレームに調べるマス
const REACH := 90                  # これより遠回りなら、追わない

func _init(main) -> void:
	m = main

func _key() -> String:
	return "%d|%s|%d|%d" % [m.map_serial, m.mode, m.floor_no, m.blk.size()]

func sync() -> void:
	var k := _key()
	if k == key:
		return
	key = k
	W = m.MW
	H = m.MH
	ok.resize(W * H)
	for i in W * H:
		ok[i] = 1 if m.map[i] == 1 else 0
	for i in m.blk:
		if int(i) >= 0 and int(i) < W * H:
			ok[int(i)] = 0
	g = AStarGrid2D.new()
	g.region = Rect2i(0, 0, W, H)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	g.fill_solid_region(g.region, true)
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var i := y * W + x
			if ok[i] == 0:
				continue
			var p := Vector2i(x, y)
			g.set_point_solid(p, false)
			var n := 0
			for o in [1, -1, W, -W]:
				if ok[i + int(o)] == 0:
					n += 1
			if n > 0:
				g.set_point_weight_scale(p, 1.0 + 0.45 * float(mini(n, 2)))
	fs.clear()

func cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(floor(p.x)), 0, W - 1), clampi(int(floor(p.y)), 0, H - 1))

func _near_ok(c: Vector2i) -> Vector2i:
	if ok[c.y * W + c.x] == 1:
		return c
	for r in [1, 2]:
		var bd := 99.0
		var b := Vector2i(-1, -1)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if n.x > 0 and n.y > 0 and n.x < W - 1 and n.y < H - 1 and ok[n.y * W + n.x] == 1:
					var d := Vector2(dx, dy).length()
					if d < bd:
						bd = d
						b = n
		if b.x >= 0:
			return b
	return Vector2i(-1, -1)

## 道（マスの中心の列）。partial=届かないときは近づける所まで
func path(from: Vector2, goal: Vector2, partial: bool) -> PackedVector2Array:
	sync()
	var out := PackedVector2Array()
	var a := _near_ok(cell(from))
	var b := _near_ok(cell(goal))
	if a.x < 0 or b.x < 0:
		return out
	var ids := g.get_id_path(a, b, partial)
	for k in range(1, ids.size()):
		out.append(Vector2(ids[k]) + Vector2(0.5, 0.5))
	if ids.size() > 0 and ids[ids.size() - 1] == b and m.walkable(goal.x, goal.y):
		out.append(goal)
	return out

## だれかひとりまでの道のり
class Field:
	var fa := PackedInt32Array()       # 使っている道のり（-1=届かない）
	var fb := PackedInt32Array()       # 計算中
	var q := PackedInt32Array()
	var hd := 0
	var run := false
	var src := Vector2i(-99, -99)
	var wsrc := Vector2i(-99, -99)

var fs := {}                       # "" = 主人公、ほかは一緒に遊んでいる人
var cur := ""                      # いま、だれへの道を使うか

func drop(u: String) -> void:
	fs.erase(u)

func drop_all() -> void:
	for u in fs.keys():
		if u != "":
			fs.erase(u)
	cur = ""

## 毎フレーム少しずつ、主人公（と一緒に遊んでいる人）までの道のりを広げる
func tick() -> void:
	sync()
	_grow("", m.ppos)
	if m.net != null and m.net.hosting():
		for u in m.net.rem:
			var a: Dictionary = m.net.rem[u]
			if not a["dead"] and not a["vil"]:
				_grow(u, a["p"])

func _grow(u: String, pos: Vector2) -> void:
	var f: Field = fs.get(u)
	if f == null:
		f = Field.new()
		f.fa.resize(W * H)
		f.fa.fill(-1)
		f.fb.resize(W * H)
		fs[u] = f
	var c := cell(pos)
	if not f.run:
		if c == f.src or (absi(c.x - f.src.x) + absi(c.y - f.src.y) < 2 and f.fa[c.y * W + c.x] >= 0):
			return
		f.run = true
		f.wsrc = c
		f.fb.fill(-1)
		f.q.clear()
		f.hd = 0
		f.fb[c.y * W + c.x] = 0
		f.q.append(c.y * W + c.x)
	var fb := f.fb
	var q := f.q
	var hd := f.hd
	f.fb = PackedInt32Array()      # 写しを作らせない
	f.q = PackedInt32Array()
	var lim := hd + PER
	while hd < q.size() and hd < lim:
		var i := q[hd]
		hd += 1
		var d := fb[i]
		if d >= REACH:
			hd = q.size()
			break
		for o in [1, -1, W, -W]:
			var n: int = i + o
			if n >= 0 and n < fb.size() and fb[n] == -1 and ok[n] == 1:
				fb[n] = d + 1
				q.append(n)
	f.hd = hd
	if hd >= q.size():
		f.run = false
		f.fb = f.fa
		f.fa = fb
		f.src = f.wsrc
	else:
		f.fb = fb
	f.q = q

## その人までの道のり（歩数）。-1=届かないか、遠すぎる
func steps(p: Vector2) -> int:
	var f: Field = fs.get(cur)
	if f == null or f.fa.size() != W * H or key == "":
		return -1
	var c := cell(p)
	return f.fa[c.y * W + c.x]

func _val(f: Field, i: int, near: bool) -> int:
	return m.ff[i] if near else f.fa[i]

## 主人公へ回り込む向き。3マス先までまっすぐ見通せれば、角を丸めて歩く。道がなければ ZERO
func way(p: Vector2) -> Vector2:
	var f: Field = fs.get(cur)
	if f == null or f.fa.size() != W * H:
		return Vector2.ZERO
	var c := cell(p)
	var i := c.y * W + c.x
	var near: bool = cur == "" and m.ff.size() == W * H and m.ff[i] > 0
	var v := _val(f, i, near)
	if v <= 0:
		return Vector2.ZERO
	var best := Vector2.ZERO
	for k in 3:
		var bi := -1
		var bv := v
		for o in [1, -1, W, -W]:
			var n: int = i + int(o)
			if n < 0 or n >= W * H or ok[n] == 0:
				continue
			var nv := _val(f, n, near)
			if nv >= 0 and nv < bv:
				bv = nv
				bi = n
		# 斜め（両どなりが空いているときだけ）
		for o in [[1, W], [1, -W], [-1, W], [-1, -W]]:
			var n2: int = i + int(o[0]) + int(o[1])
			if n2 < 0 or n2 >= W * H or ok[n2] == 0 or ok[i + int(o[0])] == 0 or ok[i + int(o[1])] == 0:
				continue
			var nv2 := _val(f, n2, near)
			if nv2 >= 0 and nv2 < bv:
				bv = nv2
				bi = n2
		if bi < 0:
			break
		var pt := Vector2(float(bi % W) + 0.5, float(bi / W) + 0.5)
		if k > 0 and not m._los_wide(p, pt, 0.12):
			break
		best = pt - p
		i = bi
		v = bv
		if v <= 0:
			break
	return best
