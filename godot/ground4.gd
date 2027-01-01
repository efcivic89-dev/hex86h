extends RefCounted
## 地形の見た目：起伏のある地面・崖の岩・川と溶岩・橋・石段・地下の壁かざりと置物
const A4 = preload("res://art4.gd")
enum {N, CLIFF, WATER, LAVA, CHASM, BRIDGE, STAIR, WILD}
const CH := 16
var s4               # stage4
var main
var T
var MW := 120
var MH := 120
var op := PackedByteArray()      # 見えている場所（床・水・崖）
var sets := {}
var aotex: ImageTexture

const LIQ_SH := "
shader_type spatial;
render_mode XMODEX specular_schlick_ggx, diffuse_lambert, shadows_disabled, cull_back;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D expl : filter_linear, repeat_disable;
uniform int kind = 0;
uniform vec3 deep : source_color = vec3(0.01, 0.03, 0.035);
uniform vec3 shal : source_color = vec3(0.05, 0.12, 0.11);
uniform vec2 msz = vec2(120.0);
varying vec3 wp; varying vec3 vc;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vc = COLOR.rgb; }
float fl(vec2 p, vec2 f, float sp, float ph) { return texture(noise, p - f * sp * ph).r; }
void fragment() {
	vec2 f = (vc.rg - 0.5) * 2.0; float ed = vc.b;
	float t = TIME * (kind == 1 ? 0.16 : 0.42); float a = fract(t), b = fract(t + 0.5); float w = abs(a * 2.0 - 1.0);
	float sp = kind == 1 ? 0.42 : 0.62;
	float s1 = kind == 1 ? 0.085 : 0.16, s2 = kind == 1 ? 0.25 : 0.52;
	float n1 = mix(fl(wp.xz * s1, f, sp * 0.5, a), fl(wp.xz * s1 + 0.5, f, sp * 0.5, b), w);
	float n2 = mix(fl(wp.xz * s2, f, sp, a), fl(wp.xz * s2 + 0.3, f, sp, b), w);
	float vis = texture(expl, wp.xz / msz).r;
	if (kind == 0) {
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((n1 - 0.5) * 1.5 + (n2 - 0.5) * 1.1, 0.0, (n2 - 0.5) * 1.5 - (n1 - 0.5), 0.0)).xyz * 0.8);
		float foam = smoothstep(0.50, 0.12, ed + (n2 - 0.5) * 0.9) * smoothstep(0.40, 0.66, n2) + smoothstep(0.66, 0.76, n1 * 0.5 + n2 * 0.5) * 0.30 * clamp(length(f), 0.0, 1.0);
		ALBEDO = (mix(shal, deep, smoothstep(0.05, 0.9, ed)) * (0.7 + 0.6 * n1) + vec3(0.42, 0.50, 0.50) * foam) * vis;
		ROUGHNESS = 0.22 + 0.5 * foam; SPECULAR = 0.55 * vis; ROUGHNESS = mix(1.0, ROUGHNESS, smoothstep(0.0, 0.5, vis)); ALPHA = clamp(0.55 + ed * 0.5 + foam, 0.0, 0.97) * smoothstep(0.0, 0.08, ed + 0.05);
	} else if (kind == 1) {
		float c = n1 * 0.62 + n2 * 0.38; float hot = smoothstep(0.42, 0.62, c + (ed - 0.5) * 0.10); float vein = smoothstep(0.10, 0.0, abs(c - 0.47)) * 0.8;
		vec3 g = mix(vec3(0.75, 0.07, 0.01), vec3(1.0, 0.46, 0.07), smoothstep(0.5, 0.72, c)); g = mix(g, vec3(1.0, 0.80, 0.35), smoothstep(0.66, 0.80, c));
		ALBEDO = vec3(0.045, 0.030, 0.028) * (1.0 - hot) * vis; ROUGHNESS = 0.8; SPECULAR = 0.2;
		EMISSION = g * (hot * 1.15 + vein * 0.8) * (0.88 + 0.12 * sin(TIME * 1.7 + wp.x * 0.6)) * vis;
	} else {
		float m = smoothstep(0.35, 0.75, n1 * 0.6 + n2 * 0.4);
		ALBEDO = vec3(0.0); EMISSION = mix(deep, shal, m) * vis * (0.5 + 0.5 * m); ROUGHNESS = 1.0; SPECULAR = 0.0; ALPHA = (0.45 + 0.45 * m) * smoothstep(0.0, 0.5, ed + 0.1);
	}
}
"

func _init(s) -> void:
	s4 = s
	main = s.main
	T = main.terr

func _i(x: int, y: int) -> int:
	return y * MW + x

func _liq(i: int) -> bool:
	var t: int = T.tt[i]
	return t >= WATER and t <= CHASM

## どこまで描くか
func openmap(out: bool) -> PackedByteArray:
	MW = main.MW
	MH = main.MH
	op = main.map.duplicate()
	if not T.any or main.mode != "":
		return op
	var q := PackedInt32Array()
	var d := PackedByteArray()
	d.resize(MW * MH)
	for i in MW * MH:
		if op[i] == 1:
			q.append(i)
	var h := 0
	while h < q.size():
		var c := q[h]
		h += 1
		if d[c] >= (12 if out else 5):
			continue
		for o in [1, -1, MW, -MW]:
			var n: int = c + o
			if n < MW or n >= MW * (MH - 1) or op[n] == 1:
				continue
			var t: int = T.tt[n]
			if t >= CLIFF and t <= CHASM:
				op[n] = 1
				d[n] = d[c] + 1
				q.append(n)
	return op

## 壁ぎわと水ぎわの陰り（1枚の小さな画像）
func ao(near: PackedByteArray, out: bool) -> ImageTexture:
	var b := PackedByteArray()
	b.resize(MW * MH * 2)
	for i in MW * MH:
		b[i * 2] = 255 if (near[i] == 1 or out) else 0
		b[i * 2 + 1] = 255 if T.any and (_liq(i) or T.tt[i] == BRIDGE) else 0
	var im := Image.create_from_data(MW, MH, false, Image.FORMAT_RG8, b)
	im.resize(MW * 3, MH * 3, Image.INTERPOLATE_NEAREST)
	im.resize(MW * 2, MH * 2, Image.INTERPOLATE_TRILINEAR)
	im.resize(MW, MH, Image.INTERPOLATE_BILINEAR)
	im.resize(MW * 2, MH * 2, Image.INTERPOLATE_CUBIC)
	aotex = ImageTexture.create_from_image(im)
	return aotex

## 高低差の読みやすさ：R=崖の影、G=縁の明るい線、B=坂道
func hgt() -> ImageTexture:
	if not T.any or not T.hills or main.mode != "":
		return null
	var near := PackedByteArray()
	near.resize(MW * MH)
	for y in range(4, MH - 4):
		for x in range(4, MW - 4):
			var i0 := _i(x, y)
			if T.tt[i0] == CLIFF or T.tt[i0] == STAIR or T.hc[i0] > 0.2:
				for oy in range(-3, 4):
					for ox in range(-3, 4):
						near[i0 + oy * MW + ox] = 1
	var W := MW * 2
	var b := PackedByteArray()
	b.resize(W * MH * 2 * 4)
	for y in MH * 2:
		for x in W:
			if near[_i(x >> 1, y >> 1)] == 0:
				continue
			var i := _i(x >> 1, y >> 1)
			var t: int = T.tt[i]
			var p := Vector2(float(x) * 0.5 + 0.25, float(y) * 0.5 + 0.25)
			var o := (y * W + x) * 4
			b[o + 3] = 255
			if t == CLIFF and T.sq[i] == 0:
				continue
			var h: float = _hat(p.x, p.y)
			# 影：画面の左上から光が来るとして、右下へ落とす。崖の足もとは四方とも少し暗く
			var sh := 0.0
			for k in [0.5, 1.0, 1.6, 2.3, 3.0]:
				var hh: float = _hat(p.x - k, p.y - k * 0.25) - h
				if hh > k * 0.62:
					sh = maxf(sh, clampf((hh - k * 0.62) * 1.6, 0.0, 1.0))
			var rim := 0.0
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, 0.7), Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7)]:
				var h1: float = _hat(p.x + d.x * 0.75, p.y + d.y * 0.75) - h
				if h1 > 0.35:
					sh = maxf(sh, clampf(h1 * 0.8, 0.0, 0.7))
				elif h1 < -0.32:
					rim = maxf(rim, clampf(-h1 * 1.6, 0.0, 1.0))
			b[o] = int(sh * 255.0)
			b[o + 1] = int(rim * 255.0)
			if t == N:
				var g: float = Vector2(_hat(p.x + 0.5, p.y) - _hat(p.x - 0.5, p.y), _hat(p.x, p.y + 0.5) - _hat(p.x, p.y - 0.5)).length()
				if T.hc[i] > 0.02 and T.hc[i] < 2.66 and g > 0.05 and g < 0.75:
					b[o + 2] = 255
	var im := Image.create_from_data(W, MH * 2, false, Image.FORMAT_RGBA8, b)
	return ImageTexture.create_from_image(im)

func flat(i: int) -> bool:
	if not T.any:
		return true
	var t: int = T.tt[i]
	if t != N and t != WILD:
		return false
	var w := MW + 1
	var v: int = (i / MW) * w + i % MW
	return absf(T.hm[v]) + absf(T.hm[v + 1]) + absf(T.hm[v + w]) + absf(T.hm[v + w + 1]) < 0.004

func _hn(x: float, y: float) -> float:
	return s4._h(int(floor(x * 2.0)) + 7, int(floor(y * 2.0)) + 3)

## 高さ（崖のマスの中だけ、でこぼこを足す）
func _hp(x: int, y: int, u: float, v: float) -> float:
	var w := MW + 1
	var a := y * w + x
	var h := lerpf(lerpf(T.hm[a], T.hm[a + 1], u), lerpf(T.hm[a + w], T.hm[a + w + 1], u), v)
	return h

const SUB := 3
func _cliff_pt(x: int, y: int, a: int, b: int) -> Vector3:
	var u := float(a) / SUB
	var v := float(b) / SUB
	var h := _hp(x, y, u, v)
	var p := Vector3(x + u, h, y + v)
	# 隣も崖（水中）のところだけ動かす。歩く地面とのつなぎ目は動かさない
	var inner := true
	if a == 0 or a == SUB or b == 0 or b == SUB:
		for o in [Vector2i(-1 if a == 0 else (1 if a == SUB else 0), 0), Vector2i(0, -1 if b == 0 else (1 if b == SUB else 0)), Vector2i(-1 if a == 0 else (1 if a == SUB else 0), -1 if b == 0 else (1 if b == SUB else 0))]:
			var j := _i(clampi(x + o.x, 0, MW - 1), clampi(y + o.y, 0, MH - 1))
			var t: int = T.tt[j]
			if not (t >= CLIFF and t <= CHASM) or T.sq[j] == 1:
				inner = false
	if inner:
		var k := 0.30 if T.tt[_i(x, y)] == CLIFF else 0.22
		var n1 := _hn(p.x * 1.5, p.z * 1.5) - 0.5
		var n2 := _hn(p.z * 1.5 + 40.0, p.x * 1.5) - 0.5
		p += Vector3(n1 * k, n2 * k * 1.2, _hn(p.x * 1.5 + 9.0, p.z * 1.5 + 70.0) * k - k * 0.5)
	return p

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	for p in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(p)

## 起伏のあるマス1つぶん。戻り値：面を足したか
func cell(st: SurfaceTool, x: int, y: int) -> bool:
	var i := _i(x, y)
	var t: int = T.tt[i]
	if t == STAIR:
		return false
	if T.sq[i] == 1:
		var h: float = T.hc[i]
		_tri(st, Vector3(x, h, y), Vector3(x + 1, h, y), Vector3(x + 1, h, y + 1))
		_tri(st, Vector3(x, h, y), Vector3(x + 1, h, y + 1), Vector3(x, h, y + 1))
		return true
	if (t >= CLIFF and t <= CHASM) or t == BRIDGE:
		for b in SUB:
			for a in SUB:
				var p0 := _cliff_pt(x, y, a, b)
				var p1 := _cliff_pt(x, y, a + 1, b)
				var p2 := _cliff_pt(x, y, a + 1, b + 1)
				var p3 := _cliff_pt(x, y, a, b + 1)
				if (a + b + x + y) % 2 == 0:
					_tri(st, p0, p1, p2)
					_tri(st, p0, p2, p3)
				else:
					_tri(st, p0, p1, p3)
					_tri(st, p1, p2, p3)
		return true
	var q0 := Vector3(x, _hp(x, y, 0, 0), y)
	var q1 := Vector3(x + 1, _hp(x, y, 1, 0), y)
	var q2 := Vector3(x + 1, _hp(x, y, 1, 1), y + 1)
	var q3 := Vector3(x, _hp(x, y, 0, 1), y + 1)
	# 坂の表面はなめらかに見せる
	for p in [q0, q1, q2, q0, q2, q3]:
		st.set_normal(_vn(int(p.x), int(p.z)))
		st.add_vertex(p)
	return true

func _vn(x: int, y: int) -> Vector3:
	var w := MW + 1
	var a := clampi(y, 1, MH - 1) * w + clampi(x, 1, MW - 1)
	var gx := clampf(T.hv[a + 1] - T.hv[a - 1], -0.5, 0.5)
	var gy := clampf(T.hv[a + w] - T.hv[a - w], -0.5, 0.5)
	return Vector3(-gx, 2.0, -gy).normalized()

## 石の壇の側面
func dais_side(st: SurfaceTool, x: int, y: int) -> bool:
	var i := _i(x, y)
	if T.sq[i] != 1:
		return false
	var h: float = T.hc[i]
	var v = s4.v
	var any := false
	for o in [[0, -1], [1, 0], [0, 1], [-1, 0]]:
		var j := _i(x + o[0], y + o[1])
		if T.sq[j] == 1 or (T.tt[j] == N and T.hc[j] >= h - 0.05):
			continue
		any = true
		match o:
			[0, -1]:
				v._quad3(st, Vector3(x + 1, h, y), Vector3(x, h, y), Vector3(x, 0, y), Vector3(x + 1, 0, y), Vector3(0, 0, -1), Color.WHITE)
			[1, 0]:
				v._quad3(st, Vector3(x + 1, h, y + 1), Vector3(x + 1, h, y), Vector3(x + 1, 0, y), Vector3(x + 1, 0, y + 1), Vector3(1, 0, 0), Color.WHITE)
			[0, 1]:
				v._quad3(st, Vector3(x, h, y + 1), Vector3(x + 1, h, y + 1), Vector3(x + 1, 0, y + 1), Vector3(x, 0, y + 1), Vector3(0, 0, 1), Color.WHITE)
			[-1, 0]:
				v._quad3(st, Vector3(x, h, y), Vector3(x, h, y + 1), Vector3(x, 0, y + 1), Vector3(x, 0, y), Vector3(-1, 0, 0), Color.WHITE)
	return any

func liquid_mat() -> ShaderMaterial:
	var f: int = main.floor_no
	var sh := Shader.new()
	var k := 0 if T.liquid == WATER else (1 if T.liquid == LAVA else 2)
	sh.code = LIQ_SH.replace("XMODEX", "" if k == 1 else "blend_mix, depth_draw_never,")
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise", s4.v.noise_tex)
	m.set_shader_parameter("expl", s4.v.expl_tex)
	m.set_shader_parameter("kind", k)
	var cs := [Color(0.05, 0.12, 0.14), Color(0.16, 0.30, 0.30)]
	if f in [7, 8]:
		cs = [Color(0.07, 0.11, 0.04), Color(0.20, 0.27, 0.10)]
	elif f in [3, 9]:
		cs = [Color(0.10, 0.02, 0.02), Color(0.30, 0.07, 0.05)]       # 血の混じった地下水
	elif f in [10, 11]:
		cs = [Color(0.05, 0.14, 0.24), Color(0.26, 0.42, 0.52)]
	elif k == 2:
		cs = [Color(0.02, 0.0, 0.05), Color(0.30, 0.16, 0.50)] if f >= 16 else ([Color(0.02, 0.04, 0.07), Color(0.20, 0.32, 0.42)] if f == 12 else [Color(0.03, 0.02, 0.015), Color(0.26, 0.18, 0.11)])
	m.set_shader_parameter("deep", cs[0])
	m.set_shader_parameter("shal", cs[1])
	return m

func surf_y() -> float:
	return -0.24 if T.liquid != CHASM else -1.9

## 水面。岸からの遠さと流れの向きを頂点の色に入れる
func liquids(geo: Node3D) -> void:
	if not T.any or main.mode != "":
		return
	var w := MW + 1
	var ed := PackedFloat32Array()
	ed.resize(w * (MH + 1))
	var fl := PackedVector2Array()
	fl.resize(w * (MH + 1))
	for y in range(1, MH):
		for x in range(1, MW):
			var n := 0
			var f := Vector2.ZERO
			for o in [0, -1, -MW, -MW - 1]:
				var i := _i(x, y) + int(o)
				if _liq(i) or T.tt[i] == BRIDGE:
					n += 1
					f += Vector2(T.flow.get(i, Vector2.ZERO))
			ed[y * w + x] = 0.0 if n < 4 else 0.62
			fl[y * w + x] = f / maxf(1.0, float(n))
	for y in range(2, MH - 1):
		for x in range(2, MW - 1):
			var a := y * w + x
			if ed[a] > 0.5 and ed[a - 1] > 0.5 and ed[a + 1] > 0.5 and ed[a - w] > 0.5 and ed[a + w] > 0.5:
				ed[a] = 1.0
	var m := liquid_mat()
	var sy := surf_y()
	for cy in range(0, MH, CH):
		for cx in range(0, MW, CH):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var cnt := 0
			var hot := Vector2.ZERO
			for y in range(cy, mini(MH - 1, cy + CH)):
				for x in range(cx, mini(MW - 1, cx + CH)):
					var i := _i(x, y)
					if op[i] == 0 or not (_liq(i) or T.tt[i] == BRIDGE):
						continue
					cnt += 1
					for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var a: int = (y + o.y) * w + x + o.x
						st.set_color(Color(fl[a].x * 0.5 + 0.5, fl[a].y * 0.5 + 0.5, ed[a]))
						st.set_normal(Vector3.UP)
						st.add_vertex(Vector3(x + o.x, sy, y + o.y))
					if T.liquid == LAVA and x % 4 == 1 and y % 4 == 1 and _liq(i):
						s4.flames.append([Vector2(x + 0.5, y + 0.5), Color(1.0, 0.36, 0.08), 3.0, 6.5, 0.7])
					elif T.liquid == CHASM and main.floor_no >= 16 and x % 6 == 1 and y % 6 == 1 and _liq(i):
						s4.flames.append([Vector2(x + 0.5, y + 0.5), Color(0.55, 0.30, 1.0), 1.6, 6.0, 0.4])
			if cnt == 0:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			geo.add_child(mi)

func _add(nm: String, p: Vector3, yaw: float, sc: Vector3 = Vector3.ONE) -> void:
	var key := "%s|%d|%d" % [nm, int(p.x) / 9, int(p.z) / 9]
	if not sets.has(key):
		sets[key] = []
	sets[key].append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(sc), p))

## 崖の岩・橋・石段・手すり・岸の石・置物を集めて、まとめて描く
func props(geo: Node3D, near: PackedByteArray, out: bool, cave: bool) -> void:
	sets.clear()
	var f: int = main.floor_no
	var w := MW + 1
	if T.any and main.mode == "":
		for y in range(2, MH - 2):
			for x in range(2, MW - 2):
				var i := _i(x, y)
				if op[i] == 0:
					continue
				var t: int = T.tt[i]
				var h: float = s4._h(x, y)
				var h2: float = s4._h(x + 31, y + 17)
				if t == CLIFF and T.sq[i] == 0:
					var a := y * w + x
					var g := Vector2(T.hm[a + 1] + T.hm[a + w + 1] - T.hm[a] - T.hm[a + w], T.hm[a + w] + T.hm[a + w + 1] - T.hm[a] - T.hm[a + 1])
					if g.length() < 0.25:
						continue
					var dn := -g.normalized()
					var lo := 9.0
					var hi := -9.0
					for k in [-1.6, -1.0, -0.5, 0.5, 1.0, 1.6]:
						var hh: float = _hat(x + 0.5 + dn.x * k, y + 0.5 + dn.y * k)
						lo = minf(lo, hh)
						hi = maxf(hi, hh)
					var dh := hi - lo
					if dh < 0.45 or (x + y * 2) % 3 == 0:
						continue
					_add("cliff%d" % (int(h * 2.99)), Vector3(x + 0.5 + dn.x * 0.34, lo - 0.05, y + 0.5 + dn.y * 0.34), atan2(dn.x, dn.y) + (h2 - 0.5) * 0.5, Vector3(0.80 + 0.25 * h2, (dh * (0.94 + 0.08 * h) if dn.x + dn.y > -0.3 else dh * 0.86) / 1.62, 0.80 + 0.25 * h))
				elif t == CLIFF and T.sq[i] == 1:
					for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var j := _i(x + o.x, y + o.y)
						if T.sq[j] == 1 or T.hc[j] >= T.hc[i] - 0.05 or T.tt[j] == STAIR:
							continue
						_add("rail", Vector3(x + 0.5 + o.x * 0.40, T.hc[i], y + 0.5 + o.y * 0.40), 0.0 if o.x == 0 else PI * 0.5)
					var nb := 0
					for o in [1, -1, MW, -MW]:
						if T.sq[i + int(o)] == 1:
							nb += 1
					if (nb == 2 and not (T.sq[i + 1] == 1 and T.sq[i - 1] == 1) and not (T.sq[i + MW] == 1 and T.sq[i - MW] == 1)) or nb == 1:
						_add("railpost", Vector3(x + 0.5, T.hc[i], y + 0.5), PI * 0.25)
				elif _liq(i):
					# 岸
					var bk := Vector2.ZERO
					for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
						var tj: int = T.tt[_i(x + int(o.x), y + int(o.y))]
						if tj == N or tj == WILD:
							bk += o
					if bk == Vector2.ZERO:
						continue
					bk = bk.normalized()
					var at := Vector2(x + 0.5, y + 0.5) + bk * 0.42
					if T.liquid == CHASM:
						if h < 0.75 and bk.x + bk.y < 0.8:
							_add("cliff%d" % int(h2 * 2.99), Vector3(at.x - bk.x * 0.25, -2.7, at.y - bk.y * 0.25), atan2(-bk.x, -bk.y) + (h2 - 0.5) * 0.5, Vector3(0.75, 1.62, 0.7))
						elif h > 0.8:
							_add("bankrock", Vector3(at.x, -0.04, at.y), h2 * TAU, Vector3.ONE * (0.5 + 0.5 * h2))
					elif h < 0.42:
						_add("bankrock", Vector3(at.x, -0.14, at.y), h2 * TAU, Vector3.ONE * (0.55 + 0.75 * h2))
					elif h < 0.72 and T.liquid == WATER and f in [1, 2, 7, 8]:
						_add("reed", Vector3(at.x - bk.x * 0.2, -0.22, at.y - bk.y * 0.2), h2 * TAU, Vector3.ONE * (0.8 + 0.6 * h2))
		var done := {}
		for u in T.runs:
			var x: int = u[0]
			var y: int = u[1]
			var i := _i(x, y)
			var j := i + (MW if u[2] == 0 else 1)
			if T.tt[i] != BRIDGE and T.tt[j] != BRIDGE:
				continue
			var kk := i * 2 + int(u[2])
			if done.has(kk) or done.has((i - (MW if u[2] == 0 else 1)) * 2 + int(u[2])):
				continue
			done[kk] = true
			var bn := "bridge" if out else "bridge_s"
			if u[2] == 0:
				_add(bn, Vector3(x + 0.5, 0.05, y + 1.0), 0.0)
			else:
				_add(bn, Vector3(x + 1.0, 0.062, y + 0.5), PI * 0.5)
		for s in T.stairs:
			var d: Vector2 = s[1]
			_add("steps", Vector3(s[0].x, 0.0, s[0].y), atan2(d.x, d.y), Vector3(1.02, float(s[2]) / 1.2, 1.0))
	if not out and not cave:
		_walls(near, f)
	if main.mode == "":
		for d in T.deco:
			var p: Vector2 = d[1]
			_add(d[0], Vector3(p.x, T.ground(p) + float(d[4]) if d.size() > 4 else T.ground(p), p.y), d[2], Vector3.ONE * float(d[3]))
			if d[0] == "candela" or d[0] == "altar":
				s4.flames.append([p + Vector2(0.2, 0.3), Color(1.0, 0.62, 0.28), 1.5, 5.0, 2.0])
	for key in sets:
		var nm := String(key).split("|")[0]
		var ms := A4.mesh(nm)
		if ms == null:
			continue
		var arr: Array = sets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ms
		mm.instance_count = arr.size()
		for k in arr.size():
			mm.set_instance_transform(k, arr[k])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := A4.mat(nm)
		if not _tinted.has(nm) and (nm.begins_with("cliff") or nm == "bankrock"):
			m = m.duplicate()
			var c := rock_tint()
			m.set_shader_parameter("tintc", c)
		elif nm in ["wtrim", "buttress", "arch", "alcove", "column", "column_b", "rail", "railpost", "steps", "bridge_s"]:
			m = m.duplicate()
			m.set_shader_parameter("tintc", A4.WALLT.get(f, Color.WHITE))
		m.set_shader_parameter("see", 1.0)
		mi.material_override = m
		mi.lod_bias = 32.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if nm in ["wtrim", "bankrock", "reed", "bridge", "bridge_s"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		geo.add_child(mi)
	sets.clear()
	_rugs(geo)

const _tinted := {}
func rock_tint() -> Color:
	return {1: Color(1.0, 0.98, 0.88), 2: Color(0.9, 0.92, 1.0), 4: Color(1.15, 0.95, 0.75), 5: Color(1.3, 1.1, 0.8), 6: Color(1.3, 1.05, 0.75), 7: Color(0.85, 0.95, 0.75), 8: Color(0.75, 0.95, 0.7), 10: Color(1.1, 1.2, 1.45), 11: Color(1.05, 1.15, 1.45), 12: Color(0.95, 1.1, 1.4), 13: Color(0.75, 0.62, 0.58), 14: Color(0.85, 0.7, 0.65), 15: Color(0.75, 0.58, 0.54), 16: Color(0.95, 0.85, 1.3), 17: Color(0.95, 0.85, 1.35), 18: Color(0.9, 0.7, 1.1)}.get(main.floor_no, Color.WHITE)

func _hat(x: float, y: float) -> float:
	var ix := clampi(int(floor(x)), 0, MW - 1)
	var iy := clampi(int(floor(y)), 0, MH - 1)
	return _hp(ix, iy, x - ix, y - iy)

## 地下の壁：腰の帯・柱・くぼみ・旗・鉄格子
func _walls(near: PackedByteArray, f: int) -> void:
	var tor := {}
	for t in main.torches:
		tor[_i(int(t.x), int(t.y))] = true
	for y in range(1, MH - 1):
		for x in range(1, MW - 1):
			var i := _i(x, y)
			if near[i] <= 1:
				continue
			for s in 2:
				var j := i + (MW if s == 0 else 1)
				if near[j] != 1:
					continue
				var o := Vector3(x + 0.5, 0, y + 1.0) if s == 0 else Vector3(x + 1.0, 0, y + 0.5)
				var yaw := 0.0 if s == 0 else PI * 0.5
				_add("wtrim", o, yaw)
				var al := x if s == 0 else y
				var step := 1 if s == 0 else MW
				if tor.has(i) or _liq(j):
					continue
				if al % 4 == 0 and not tor.has(i + step) and not tor.has(i - step):
					_add("buttress", o, yaw)
				elif al % 4 == 2 and near[i + step] > 1 and near[i - step] > 1:
					var h: float = s4._h(x + 5, y + 9)
					if h < 0.30:
						_add("alcove", o, yaw)
					elif h < 0.52:
						_add("wbanner", o, yaw)
					elif h < 0.66 and f in [3, 9, 14, 15, 17, 18]:
						_add("grate", o, yaw)

const RUG_SH := "
shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D expl : filter_linear, repeat_disable;
uniform vec2 sz = vec2(3.0, 8.0);
uniform vec3 col : source_color = vec3(0.30, 0.03, 0.03);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = UV * sz; vec2 e = min(p, sz - p); float d = min(e.x, e.y);
	float n = texture(noise, wp.xz * 0.27).r; float n2 = texture(noise, wp.xz * 1.3).r;
	vec3 c = col * (0.55 + 0.6 * n2);
	vec3 g = vec3(0.42, 0.28, 0.09) * (0.5 + 0.7 * n2);
	c = mix(c, g, smoothstep(0.03, 0.0, abs(d - 0.22) - 0.03)); c = mix(c, g, smoothstep(0.02, 0.0, abs(d - 0.34) - 0.008));
	vec2 q = abs(fract(p / vec2(sz.x / max(1.0, floor(sz.x / 1.1)), 1.1)) - 0.5); float dm = q.x + q.y;
	if (d > 0.42) { c = mix(c, g * 0.75, smoothstep(0.03, 0.0, abs(dm - 0.34) - 0.02)); c = mix(c, g * 0.6, smoothstep(0.03, 0.0, dm - 0.08)); }
	c *= 0.82 + 0.18 * sin(p.x * 190.0) * sin(p.y * 190.0);
	ALBEDO = c * texture(expl, wp.xz / 120.0).r; ROUGHNESS = 1.0;
	ALPHA = smoothstep(0.0, 0.10, d + (n - 0.55) * 0.5) * smoothstep(0.30, 0.42, n + 0.12 * n2);
}
"
const SHAFT_SH := "
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 col : source_color = vec3(0.4, 0.5, 0.7);
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0; float w = mix(0.42, 1.0, UV.y); float e = smoothstep(w, w * 0.25, x);
	float n = texture(noise, vec2(UV.x * 0.5 + TIME * 0.006, UV.y * 0.25 - TIME * 0.012)).r;
	ALBEDO = col * e * (0.45 + 0.9 * n) * smoothstep(1.0, 0.72, UV.y) * smoothstep(0.0, 0.35, UV.y) * 0.42; ALPHA = 1.0;
}
"
var shafts: Array = []
func _rugs(geo: Node3D) -> void:
	shafts.clear()
	if main.mode != "":
		return
	for r in T.rugs:
		var pm := PlaneMesh.new()
		pm.size = r[1]
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.position = Vector3(r[0].x, 0.008 + T.ground(r[0]), r[0].y)
		var sh := Shader.new()
		sh.code = RUG_SH
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("sz", r[1])
		m.set_shader_parameter("col", r[2])
		m.set_shader_parameter("noise", s4.v.noise_tex)
		m.set_shader_parameter("expl", s4.v.expl_tex)
		mi.material_override = m
		geo.add_child(mi)
	for r in T.shafts:
		var p: Vector2 = r[0]
		var c: Color = r[1]
		var qm := QuadMesh.new()
		qm.size = Vector2(3.4, 7.0)
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.position = Vector3(p.x, 3.3 + T.ground(p), p.y)
		mi.rotation = Vector3(-0.25, PI * 0.25, 0.10)
		var sh := Shader.new()
		sh.code = SHAFT_SH
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("col", c)
		m.set_shader_parameter("noise", s4.v.noise_tex)
		mi.material_override = m
		mi.visible = false
		geo.add_child(mi)
		shafts.append([p, mi])
		s4.flames.append([p, c, 1.5, 5.0, 3.0])

func sync() -> void:
	for s in shafts:
		var on: bool = s4._vis(s[0], 19.0)
		if s[1].visible != on:
			s[1].visible = on
