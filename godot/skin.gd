extends RefCounted
## 画面の飾り：枝が絡む壁紙・枝の縁・角をつかむ骨の手・骨で囲んだボタン・こちらを見る頭蓋・ろうそく・枝の奥の目・クモ
## すべて描くだけ（押せる場所は呼ぶ側が持つ）

var m
var tx := {}
var seen := {}        # 開いている窓 {場所: [開いた時刻, 最後に描いた時刻]}
var hv := {}          # 触れているボタン {場所: 触れ始めた時刻}

func _init(main) -> void:
	m = main

func t(n: String) -> Texture2D:
	if not tx.has(n):
		var p := "res://assets/hud/ui_%s.webp" % n
		var r: Texture2D = load(p) if ResourceLoader.exists(p) else null
		if r == null:
			var im := Image.load_from_file(p)
			if im != null:
				r = ImageTexture.create_from_image(im)
		tx[n] = r
	return tx[n]

func now() -> float:
	return float(Time.get_ticks_msec()) * 0.001

func look() -> Vector2:
	if m.ph != null and m.ph.fid != -1:
		return m.ph.fp
	return m.hover_pos

func _rnd(a: float) -> float:
	return fposmod(sin(a * 127.1 + 11.7) * 43758.5453, 1.0)

## 開いてからの進み具合 0..1
func opened(r: Rect2) -> float:
	var k := Vector2i(r.position / 8.0)
	var n := now()
	var e: Array = seen.get(k, [n, n])
	if n - float(e[1]) > 0.35:
		e = [n, n]
	e[1] = n
	seen[k] = e
	if seen.size() > 40:
		seen = {k: e}
	if bool(m.testing):
		return 1.0
	return 1.0 - pow(1.0 - clampf((n - float(e[0])) / 0.45, 0.0, 1.0), 3.0)

## 枝が絡む壁紙。真ん中ほど暗くして、字を読みやすくする
func wall(c: CanvasItem, r: Rect2, dark: float = 0.62, a: float = 1.0, tint: Color = Color(1, 1, 1)) -> void:
	c.draw_rect(r, Color(0.028, 0.018, 0.015, a))
	var w := t("wall")
	if w != null:
		c.draw_texture_rect(w, r, true, Color(1.25 * tint.r, 1.12 * tint.g, 1.05 * tint.b, a))
	var g := minf(r.size.x, r.size.y) * 0.22
	var o := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var q := r.grow(-g)
	var i := [q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)]
	var c0 := Color(0.02, 0.012, 0.01, dark * 0.35 * a)
	var c1 := Color(0.02, 0.012, 0.01, dark * a)
	for k in 4:
		var n := (k + 1) % 4
		c.draw_polygon(PackedVector2Array([o[k], o[n], i[n], i[k]]), PackedColorArray([c0, c0, c1, c1]))
	c.draw_rect(q, c1)

## 枝の奥でまばたきする目
func eyes(c: CanvasItem, r: Rect2, n: int, sc: float = 1.0) -> void:
	var tm := now()
	var lk := look()
	for i in n:
		var cy := 5.0 + _rnd(float(i) + 3.0) * 6.0
		var ph := tm / cy + _rnd(float(i) + 9.0)
		var g := floorf(ph)
		var f := ph - g
		var op := smoothstep(0.08, 0.2, f) * (1.0 - smoothstep(0.72, 0.84, f))
		if f > 0.44 and f < 0.48:
			op = 0.06          # まばたき
		if op < 0.03:
			continue
		var sd := g * 7.0 + float(i) * 31.0 + r.position.x
		var p := Vector2(_rnd(sd), _rnd(sd + 1.0))
		match int(_rnd(sd + 2.0) * 4.0):     # 縁の近くにだけ出す
			0: p.y = 0.03 + p.y * 0.07
			1: p.y = 0.90 + p.y * 0.07
			2: p.x = 0.015 + p.x * 0.045
			_: p.x = 0.94 + p.x * 0.045
		var at := r.position + p * r.size
		var s := (3.6 + _rnd(sd + 3.0) * 3.2) * sc
		var col := Color(1.0, 0.24, 0.08) if _rnd(sd + 4.0) < 0.7 else Color(0.95, 0.85, 0.35)
		var d := (lk - at).limit_length(1.0) * s * 0.35
		for e in [-1.0, 1.0]:
			var ec := at + Vector2(e * s * 1.75, 0)
			c.draw_circle(ec, s * 2.2, Color(col.r, col.g * 0.6, col.b * 0.6, 0.10 * op))
			var pts := PackedVector2Array()
			for k in 12:
				var an := TAU * float(k) / 12.0
				pts.append(ec + Vector2(cos(an) * s, sin(an) * s * 0.62 * maxf(op, 0.08) + cos(an) * e * -s * 0.22))
			c.draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.85 * op))
			if op > 0.4:
				c.draw_circle(ec + d, s * 0.34, Color(0.02, 0, 0, op))

## 枝の帯。aからbへ
func strip(c: CanvasItem, a: Vector2, b: Vector2, th: float, k: float = 1.0, col: Color = Color(1, 1, 1), off: float = 0.0) -> void:
	var e := t("edge")
	if e == null:
		return
	var L := a.distance_to(b)
	if th < 2.0 or L < 2.0 or L > 9000.0:
		return
	var sg := 1024.0 * th / 192.0
	c.draw_set_transform(a, (b - a).angle(), Vector2.ONE)
	for half in ([0] if k >= 1.0 else [0, 1]):
		var x0 := 0.0 if half == 0 else L - L * 0.5 * k
		var x1 := L if k >= 1.0 else (L * 0.5 * k if half == 0 else L)
		var x := x0
		while x < x1 - 0.5:
			var u := fposmod(x + off, sg)
			if sg - u < 1.0:
				u = 0.0
			var w := minf(sg - u, x1 - x)
			c.draw_texture_rect_region(e, Rect2(x, -th * 0.47, w, th), Rect2(u / sg * 1024.0, 0, w / sg * 1024.0, 192.0), col)
			x += w
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## 窓の縁：四辺の枝と、角をつかむ骨の手
func frame(c: CanvasItem, r: Rect2, edge: Color, k: float = 1.0, crest: bool = true, tm: float = 40.0) -> void:
	var th := clampf(minf(r.size.x, r.size.y) * 0.085, minf(20.0, tm), tm)
	var tn := Color(1.25, 1.18, 1.1).lerp(Color(edge.r * 1.9, edge.g * 1.9, edge.b * 1.9), 0.25)
	tn.a = 1.0
	strip(c, r.position, Vector2(r.end.x, r.position.y), th, k, tn, 0.0)
	strip(c, Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y), th, k, tn, 170.0)
	strip(c, Vector2(r.position.x, r.end.y), r.position, th, k, tn, 90.0)
	strip(c, Vector2(r.end.x, r.position.y), r.end, th, k, tn, 40.0)
	var co := t("corner")
	if co != null:
		var s := th * 2.4
		var gr := 1.0 + 0.012 * sin(now() * 1.3)      # 手がわずかに握りなおす
		for q in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [r.end, -1, -1], [Vector2(r.position.x, r.end.y), 1, -1]]:
			c.draw_set_transform(q[0], 0.0, Vector2(q[1], q[2]) * gr)
			c.draw_texture_rect(co, Rect2(-s * 0.16, -s * 0.15, s, s), false, Color(tn.r, tn.g, tn.b, k))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if crest and r.size.x > 330.0:
		var z := clampf(th * 1.7, 38.0, 62.0) if r.position.y > 30.0 else 36.0
		skull(c, Vector2(r.get_center().x, maxf(r.position.y - z * 0.16, z * 0.46)), z, 1.0 if k < 1.0 else 0.0, true, k)
	if crest and r.size.x > 420.0:
		spider(c, r)

## 細い枝だけの縁（地図・チャット窓など）
func rim(c: CanvasItem, r: Rect2, th: float, a: float = 1.0) -> void:
	var tn := Color(1.25, 1.12, 1.0, a)
	strip(c, r.position, Vector2(r.end.x, r.position.y), th, 1.0, tn, 0.0)
	strip(c, r.end, Vector2(r.position.x, r.end.y), th, 1.0, tn, 60.0)
	strip(c, Vector2(r.position.x, r.end.y), r.position, th, 1.0, tn, 25.0)
	strip(c, Vector2(r.end.x, r.position.y), r.end, th, 1.0, tn, 90.0)

## 縁の上を歩くクモ
func spider(c: CanvasItem, r: Rect2) -> void:
	var per := (r.size.x + r.size.y) * 2.0
	var tm := now()
	var st := floorf(tm / 3.4)
	var f := clampf((tm / 3.4 - st) * 2.2, 0.0, 1.0)      # 進んでは止まる
	var d := fposmod((st + f) * 62.0 + r.position.y, per)
	var p := Vector2.ZERO
	var dir := 0.0
	if d < r.size.x:
		p = r.position + Vector2(d, 0)
	elif d < r.size.x + r.size.y:
		p = Vector2(r.end.x, r.position.y + d - r.size.x)
		dir = PI * 0.5
	elif d < r.size.x * 2.0 + r.size.y:
		p = Vector2(r.end.x - (d - r.size.x - r.size.y), r.end.y)
		dir = PI
	else:
		p = Vector2(r.position.x, r.end.y - (d - r.size.x * 2.0 - r.size.y))
		dir = -PI * 0.5
	c.draw_set_transform(p, dir, Vector2.ONE)
	var wk := tm * 16.0 if f < 1.0 else 0.0
	for s in [-1.0, 1.0]:
		for i in 4:
			var a: float = (-0.95 + float(i) * 0.62) + 0.16 * sin(wk + float(i) * 1.9 + s)
			var kn := Vector2(sin(a) * 6.0, s * 6.5)
			c.draw_polyline(PackedVector2Array([Vector2(1.5 - float(i), s * 1.5), kn, kn + Vector2(sin(a) * 5.0, s * 4.5)]), Color(0.03, 0.02, 0.02), 1.5, true)
	c.draw_circle(Vector2(-4.5, 0), 4.6, Color(0.05, 0.035, 0.03))
	c.draw_circle(Vector2(-5.5, -1.2), 1.8, Color(0.30, 0.10, 0.06, 0.8))
	c.draw_circle(Vector2(1.5, 0), 2.9, Color(0.07, 0.05, 0.04))
	c.draw_circle(Vector2(3.4, -1), 0.7, Color(1, 0.25, 0.1))
	c.draw_circle(Vector2(3.4, 1), 0.7, Color(1, 0.25, 0.1))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## 大きな窓
func panel(c: CanvasItem, r: Rect2, fill: Color, edge: Color, small: bool = false) -> void:
	var k := opened(r)
	c.draw_rect(r.grow(7.0), Color(0, 0, 0, 0.45 * k))
	var hi := maxf(fill.r, maxf(fill.g, fill.b))
	var tn := Color(1, 1, 1).lerp(Color(fill.r / hi, fill.g / hi, fill.b / hi), 0.45) if hi > 0.01 else Color(1, 1, 1)
	wall(c, r, 0.74, fill.a * (0.4 + 0.6 * k), tn)
	if not small:
		eyes(c, r, 3, 0.8)
	frame(c, r, edge, k, not small, 22.0 if small else 40.0)

## 骨でふちどったボタンや段
func plank(c: CanvasItem, r: Rect2, fill: Color, edge: Color, hov: bool) -> void:
	var f := t("btn")
	var hh := r.size.y
	if hh < 4.0 or r.size.x < 4.0:
		return
	var pad := hh * 0.075
	var ir := r.grow_individual(-pad, -pad, -pad, -pad)
	var hi := 1.45 if hov else 1.15
	c.draw_rect(ir, Color(0, 0, 0, fill.a))
	c.draw_texture_rect(m.hud._marble_tex(), ir, true, Color(clampf(fill.r * hi + 0.04, 0, 1), clampf(fill.g * hi + 0.03, 0, 1), clampf(fill.b * hi + 0.025, 0, 1), fill.a))
	var cs := Color(0, 0, 0, 0.5 * fill.a)
	var cn := Color(0, 0, 0, 0)
	for q in [[ir.position, Vector2(ir.end.x, ir.position.y), Vector2(0, hh * 0.3)], [Vector2(ir.position.x, ir.end.y), ir.end, Vector2(0, -hh * 0.3)]]:
		c.draw_polygon(PackedVector2Array([q[0], q[1], q[1] + q[2], q[0] + q[2]]), PackedColorArray([cs, cs, cn, cn]))
	if f == null:
		c.draw_rect(r, edge, false, 2.0)
		return
	var eh := maxf(edge.r, maxf(edge.g, edge.b))
	var br := 0.55 + eh * 0.62 + (0.2 if hov else 0.0)
	var tn := Color(1, 1, 1).lerp(Color(edge.r / maxf(eh, 0.05), edge.g / maxf(eh, 0.05), edge.b / maxf(eh, 0.05)), 0.38)
	tn = Color(tn.r * br, tn.g * br, tn.b * br, clampf(fill.a * 1.05, 0, 1))
	var s := hh / 178.0
	var cap := minf(118.0 * s, r.size.x * 0.5)
	var y := r.position.y - 11.0 * s
	var dh := 200.0 * s
	c.draw_texture_rect_region(f, Rect2(r.position.x - 9.0 * s, y, cap, dh), Rect2(6, 0, cap / s, 200), tn)
	c.draw_texture_rect_region(f, Rect2(r.end.x + 9.0 * s - cap, y, cap, dh), Rect2(762.0 - cap / s, 0, cap / s, 200), tn)
	var x := r.position.x - 9.0 * s + cap
	var x1 := r.end.x + 9.0 * s - cap
	while x < x1 - 0.5:
		var w := minf(511.0 * s, x1 - x)
		c.draw_texture_rect_region(f, Rect2(x, y, w, dh), Rect2(124, 0, w / s, 200), tn)
		x += w

## こちらを見る頭蓋。jaw 0..1、lit=目が燃える
func skull(c: CanvasItem, at: Vector2, z: float, jaw: float, lit: bool, a: float = 1.0) -> void:
	var s := t("skull")
	if s == null:
		return
	var tm := now()
	var lk := look()
	var sd := at.x * 0.013 + at.y * 0.017
	var dx := 0.0
	var dy := 0.0
	if lk.x > -900.0:
		dx = clampf((lk.x - at.x) / 260.0, -1.0, 1.0)
		dy = clampf((lk.y - at.y) / 400.0, -1.0, 1.0)
	else:
		dx = sin(floorf(tm * 0.45 + sd) * 2.4 + sd * 9.0)          # 指が無いときは、あちこちを見る
		var f := clampf(fposmod(tm * 0.45 + sd, 1.0) * 5.0, 0.0, 1.0)
		dx = lerpf(sin(floorf(tm * 0.45 + sd - 1.0) * 2.4 + sd * 9.0), dx, f)
	if jaw <= 0.0 and fposmod(tm * 0.21 + sd * 1.7, 1.0) > 0.94:
		jaw = 0.5 + 0.5 * sin(tm * 34.0)            # ときどき歯を鳴らす
	var row := clampi(int(jaw * 2.99), 0, 2) + (3 if lit else 0)
	var col := clampi(int(round(3.5 - dx * 3.5)), 0, 7)
	if lit:
		c.draw_circle(at, z * 0.62, Color(1.0, 0.25, 0.05, (0.07 + 0.03 * sin(tm * 9.0)) * a))
	c.draw_set_transform(at + Vector2(0, dy * z * 0.05), dy * 0.12 * (1.0 if dx >= 0.0 else -1.0) + 0.03 * sin(tm * 1.7 + sd * 5.0), Vector2.ONE)
	c.draw_texture_rect_region(s, Rect2(-z * 0.5, -z * 0.5, z, z), Rect2(col * 96, row * 96, 96, 96), Color(1.2, 1.15, 1.08, a))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## 頭蓋つきのボタン：触れると目が燃えて、あごが鳴る
func skull_btn(c: CanvasItem, r: Rect2, hov: bool, on: bool = true, both: bool = false) -> void:
	var k := Vector2i(r.position)
	if hov and on:
		if not hv.has(k):
			hv[k] = now()
	else:
		hv.erase(k)
	var j := 0.0
	if hv.has(k):
		var e: float = now() - float(hv[k])
		j = 0.5 + 0.5 * sin(e * 30.0) if e < 0.7 else 0.35 + 0.35 * sin(e * 3.0)
	var z := minf(r.size.y * 1.12, 82.0)
	skull(c, Vector2(r.position.x + z * 0.52, r.get_center().y), z, j, hov and on, 1.0 if on else 0.4)
	if both:
		skull(c, Vector2(r.end.x - z * 0.52, r.get_center().y), z, j, hov and on, 1.0 if on else 0.4)

## ろうそく。点いていればONの印
func candle(c: CanvasItem, at: Vector2, z: float, on: bool) -> void:
	var w := t("candle")
	if w == null:
		return
	var tm := now() + at.y * 0.37 + at.x * 0.11
	if on:
		var fl := 1.0 + 0.10 * sin(tm * 13.0) + 0.06 * sin(tm * 29.0)
		for q in 3:
			c.draw_circle(at + Vector2(0, -z * 0.42), z * (0.95 - 0.27 * float(q)) * fl, Color(1.0, 0.55, 0.16, 0.06))
	c.draw_texture_rect(w, Rect2(at.x - z * 0.4, at.y - z * 0.6, z * 0.8, z * 1.2), false, Color(1.25, 1.15, 1.0) if on else Color(0.55, 0.52, 0.52))
	var tip := at + Vector2(0, -z * 0.34)
	if on:
		var sw := sin(tm * 5.0) * z * 0.05
		for q in [[0.42, 0.13, Color(1.0, 0.42, 0.08, 0.85)], [0.30, 0.085, Color(1.0, 0.78, 0.25, 0.95)], [0.16, 0.045, Color(1.0, 0.97, 0.8)]]:
			var fh: float = z * float(q[0]) * (1.0 + 0.12 * sin(tm * 17.0))
			var fw: float = z * float(q[1])
			var pts := PackedVector2Array()
			for k in 9:
				var u := float(k) / 8.0
				pts.append(tip + Vector2(-fw * sin(u * PI) * (1.0 - u * 0.45) + sw * u * u, -fh * u))
			for k in range(7, 0, -1):
				var u2 := float(k) / 8.0
				pts.append(tip + Vector2(fw * sin(u2 * PI) * (1.0 - u2 * 0.45) + sw * u2 * u2, -fh * u2))
			c.draw_colored_polygon(pts, q[2])
	else:
		for k in 4:                 # 消えたあとの細い煙
			var u3 := fposmod(tm * 0.25 + float(k) * 0.25, 1.0)
			c.draw_circle(tip + Vector2(sin(u3 * 7.0 + tm) * z * 0.07, -u3 * z * 0.6), z * (0.03 + 0.06 * u3), Color(0.6, 0.6, 0.62, 0.12 * (1.0 - u3)))

## 上の帯の下に垂れる血
func drips(c: CanvasItem, x0: float, x1: float, y: float, L: float) -> void:
	var tm := now()
	var n := int((x1 - x0) / 150.0)
	for i in n:
		var a := _rnd(float(i) * 3.3 + 1.0)
		var x := x0 + (float(i) + 0.15 + a * 0.7) * (x1 - x0) / float(n)
		var ln := L * (0.25 + 0.75 * _rnd(float(i) + 40.0)) * (0.9 + 0.1 * sin(tm * 0.6 + float(i)))
		var w := 1.6 + a * 2.2
		c.draw_line(Vector2(x, y), Vector2(x, y + ln), Color(0.30, 0.015, 0.01, 0.9), w)
		c.draw_circle(Vector2(x, y + ln), w * 0.95, Color(0.42, 0.02, 0.015, 0.95))
		var f := fposmod(tm / (5.0 + a * 6.0) + a, 1.0)
		if f > 0.86:
			var u := (f - 0.86) / 0.14
			c.draw_circle(Vector2(x, y + ln + u * u * 260.0), w * 0.8, Color(0.45, 0.02, 0.015, 0.9 * (1.0 - u)))

## 文字入力のある画面（ログインなど）で使う、骨でふちどったボタンの絵
var sbt: Texture2D
func box(col: Color, edge: Color, S: float) -> StyleBox:
	if sbt == null:
		var f := t("btn").get_image()
		if f.is_compressed():
			f.decompress()
		f.convert(Image.FORMAT_RGBA8)
		f = f.get_region(Rect2i(4, 6, 760, 188))
		f.resize(266, 66, Image.INTERPOLATE_LANCZOS)
		var b := Image.create(266, 66, false, Image.FORMAT_RGBA8)
		for y in range(4, 62):
			for x in range(8, 258):
				var v := 0.40 + 0.10 * sin(float(y) * 0.9 + sin(float(x) * 0.05) * 2.0) - 0.16 * absf(float(y) / 33.0 - 1.0)
				b.set_pixel(x, y, Color(v, v, v))
		b.blend_rect(f, Rect2i(0, 0, 266, 66), Vector2i.ZERO)
		sbt = ImageTexture.create_from_image(b)
	var sb := StyleBoxTexture.new()
	sb.texture = sbt
	sb.texture_margin_left = 34
	sb.texture_margin_right = 34
	sb.texture_margin_top = 12
	sb.texture_margin_bottom = 12
	var c := Color(col.r * 2.2, col.g * 2.2, col.b * 2.2).lerp(Color(edge.r, edge.g, edge.b), 0.45)
	sb.modulate_color = Color(minf(c.r * 1.5, 1.5), minf(c.g * 1.5, 1.5), minf(c.b * 1.5, 1.5))
	sb.set_content_margin_all(8.0 * S)
	return sb
