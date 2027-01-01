extends RefCounted
## 技の見た目（3D）：流体計算の炎・爆発・煙の連続画像、氷や矢の立体、稲妻や斬撃の帯、地面の紋様を、まとめて少ない回数で描く。
## 当たり判定は main.gd のまま。ここは main の配列（projs / aoes / fields / beams / rings …）を読んで描くだけ。

const A4 = preload("res://art4.gd")
var main
var st            # stage4
var v
var root: Node3D
var ps: Array = []            # 粒 {k:0爆発 1煙 2炎 3火花, p, vel, t, life, s0, s1, col, a, rot, tint, g}
const MAXP := 760
var den := 1.0                # 粒の濃さ（重いときは自動で減らす）
var mm := {}                  # 板のまとまり {種類: MultiMesh}
var dec: MultiMesh            # 地面の紋様
var dl: Array = []            # このフレームの紋様
var decs: Array = []          # 残る紋様 {p,r,t,life,k,col,a}
var models := {}              # 立体のまとまり {名前: [MultiMesh, 使った数]}
var rib: ImmediateMesh        # 帯（稲妻・斬撃・軌跡）
var rib_on := false
var cz := Vector3.BACK
var shards: Array = []        # 突き出る氷・骨 {p,t,life,s,rot,nm}
var slashes: Array = []
var bolts: Array = []         # 空から落ちる稲妻 {p,t,col,seed}
var acc := 0.0
var rg := RandomNumberGenerator.new()

const BILL := "
shader_type spatial;
render_mode unshaded, %s, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D t : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec4 cd; varying flat vec4 cl;
void vertex() {
	cd = INSTANCE_CUSTOM; cl = COLOR;
	float sx = length(MODEL_MATRIX[0].xyz); float sy = length(MODEL_MATRIX[1].xyz); float a = cd.y; vec2 q = VERTEX.xy; q = vec2(q.x * sx * cos(a) - q.y * sy * sin(a), q.x * sx * sin(a) + q.y * sy * cos(a));
	vec3 w = MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y + INV_VIEW_MATRIX[2].xyz * min(0.7, sx * 0.45);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(w, 1.0)); VERTEX = vec3(0.0);
}
void fragment() {
	%s
}
"
const SHEET := "vec2 g = vec2(8.0, %s); float f = cd.x; float i0 = floor(f); vec2 o0 = vec2(mod(i0, 8.0), floor(i0 / 8.0)); float i1 = min(i0 + 1.0, 8.0 * g.y - 1.0); vec2 o1 = vec2(mod(i1, 8.0), floor(i1 / 8.0)); vec2 u = clamp(UV, 0.01, 0.99); vec4 c = mix(texture(t, (u + o0) / g), texture(t, (u + o1) / g), f - i0);
	float l = max(c.r, max(c.g, c.b)); vec3 tc = cl.rgb * (0.10 + l * 1.05) + vec3(pow(l, 7.0)) * 0.38; ALBEDO = mix(c.rgb, tc, cd.z) * cd.w; ALPHA = c.a * cl.a;"
const SPARK := "vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = pow(max(0.0, 1.0 - r), 1.8); ALBEDO = mix(cl.rgb, vec3(1.0), smoothstep(0.55, 1.0, a) * 0.85) * a * cl.a * cd.w; ALPHA = 1.0;"
const DEC := "
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying flat vec4 cd; varying flat vec4 cl; varying vec3 wp;
void vertex() { cd = INSTANCE_CUSTOM; cl = COLOR; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float ring(float r, float c, float w) { return smoothstep(w, 0.0, abs(r - c)); }
float seg(vec2 p, vec2 a, vec2 b, float w) { vec2 q = p - a; vec2 d = b - a; return smoothstep(w, 0.0, length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0))); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = atan(p.y, p.x); int k = int(cd.x + 0.5); float u = cd.y; vec3 c = cl.rgb; float al = cl.a; vec3 o = vec3(0.0); float m = 0.0;
	float n = texture(noise, wp.xz * 0.35).r; float n2 = texture(noise, wp.xz * 0.9 + TIME * 0.05).r;
	if (r < 1.0) {
	if (k == 0) { // 衝撃波：土ぼこりの輪
		float e = 0.30 + 0.66 * u; float b = ring(r, e, 0.10 + 0.10 * u) * (0.45 + 0.9 * n2); float s = smoothstep(e, e - 0.55, r) * smoothstep(0.0, e, r); o = c * (b * 1.5 + s * 0.20) * (1.0 - u); m = b * (1.0 - u) * 0.30;
	} else if (k == 1) { // 紋様の陣
		float t = TIME * 0.5; float g = ring(r, 0.94, 0.030) + ring(r, 0.82, 0.018) + ring(r, 0.46, 0.018); float q = a + t; float tick = step(0.80, r) * step(r, 0.94) * smoothstep(0.80, 1.0, cos(q * 24.0)) * (0.5 + 0.5 * step(0.0, sin(q * 7.0 + 1.0)));
		float s = 0.0; for (int i = 0; i < 5; i++) { float a0 = float(i) * 2.51327 - t; float a1 = a0 + 2.51327; s = max(s, seg(p, vec2(cos(a0), sin(a0)) * 0.81, vec2(cos(a1), sin(a1)) * 0.81, 0.030)); }
		float gl = (1.0 - r) * 0.16 + 0.05; o = c * ((g + tick + s) * (0.75 + 0.35 * n2) + gl) * al * 1.15; m = (g + s) * 0.10 * al;
	} else if (k == 2) { // 焼け跡：ひび割れの中が赤い
		float e = smoothstep(1.0, 0.45, r + (n - 0.5) * 0.55); float cr = smoothstep(0.06, 0.0, abs(n2 - 0.52)) + smoothstep(0.05, 0.0, abs(n - 0.48)); o = vec3(1.0, 0.30, 0.05) * cr * e * pow(1.0 - u, 2.2) * 1.8; m = e * 0.80 * al * smoothstep(1.0, 0.7, u);
	} else if (k == 3) { // 霜
		float e = smoothstep(1.0, 0.35, r + (n - 0.5) * 0.5); float cr = smoothstep(0.10, 0.0, abs(n2 - 0.5)); o = c * e * (0.22 + cr * 0.55) * al * smoothstep(1.0, 0.7, u); m = e * 0.30 * al * smoothstep(1.0, 0.7, u);
	} else if (k == 4) { // 予告：外の輪は止まり、内側が満ちてくる
		float g = ring(r, 0.965, 0.030) * 1.3; float f = ring(r, u, 0.05) * 0.9 + step(r, u) * 0.16; o = c * (g + f + 0.05) * (0.8 + 0.2 * sin(TIME * 18.0)) * al; m = 0.10 * al;
	} else if (k == 5) { // 炎・溶けた地面
		float e = smoothstep(1.0, 0.72, r + (n2 - 0.5) * 0.3); float h = texture(noise, wp.xz * 0.22 + vec2(TIME * 0.03, -TIME * 0.05)).r; float cr = smoothstep(0.44, 0.62, h * 0.7 + n2 * 0.3); o = (vec3(1.0, 0.32, 0.05) * cr * 1.2 + vec3(1.0, 0.8, 0.3) * smoothstep(0.62, 0.75, h) + vec3(0.35, 0.05, 0.01)) * e * al; m = e * 0.55 * al;
	} else if (k == 6) { // 毒・闇の沼
		float e = smoothstep(1.0, 0.65, r + (n - 0.5) * 0.4); float w = texture(noise, vec2(a * 0.32 + r * 0.8 - TIME * 0.10, r * 0.7 + TIME * 0.12)).r; o = c * e * (0.10 + 0.75 * pow(w, 2.5)) * al; m = e * 0.62 * al;
	} else if (k == 7) { // 吸い込む渦
		float w = texture(noise, vec2(a * 0.3183 + log(r + 0.05) * 1.1 + TIME * 0.7, r * 0.5 + TIME * 0.9)).r; float w2 = texture(noise, vec2(-a * 0.159 + log(r + 0.05) * 1.6 + TIME * 0.4, r + TIME * 0.5)).r; float e = smoothstep(1.0, 0.7, r); o = c * (pow(w, 2.4) * 2.2 + pow(w2, 3.0) * 1.6) * e * smoothstep(0.10, 0.35, r) * al; m = e * (0.45 + 0.55 * smoothstep(0.35, 0.05, r)) * al;
	} else if (k == 8) { // やわらかい光
		float e = pow(1.0 - r, 2.0); o = c * e * al; m = 0.0;
	} else if (k == 9) { // 大いなる陣：三重の輪・六芒星・回る文字・満ちる光
		float t = TIME * 0.35; float aa = 0.006 + fwidth(r) * 1.2; float g = ring(r, 0.965, aa * 2.0) + ring(r, 0.90, aa) + ring(r, 0.74, aa * 1.5) + ring(r, 0.70, aa) + ring(r, 0.36, aa * 1.5) + ring(r, 0.33, aa) * 0.7;
		float s = 0.0; for (int i = 0; i < 6; i++) { float a0 = float(i) * 1.0471976 + t; float a1 = a0 + 2.0943951; s = max(s, seg(p, vec2(cos(a0), sin(a0)) * 0.70, vec2(cos(a1), sin(a1)) * 0.70, 0.010 + aa)); float b0 = float(i) * 1.0471976 - t * 1.6; s = max(s, seg(p, vec2(cos(b0), sin(b0)) * 0.36, vec2(cos(b0), sin(b0)) * 0.70, 0.006 + aa) * 0.6); }
		for (int i = 0; i < 6; i++) { float a0 = float(i) * 1.0471976 - t * 0.7; s = max(s, ring(length(p - vec2(cos(a0), sin(a0)) * 0.82), 0.070, 0.008 + aa)); }
		float q = (a + t * 1.3) * 7.6394; vec2 h = vec2(floor(q), step(0.82, r)); float rn = fract(sin(dot(h, vec2(12.9898, 78.233))) * 43758.55); vec2 lc = vec2(fract(q), (r - 0.745) / 0.15); float gl2 = step(0.74, r) * step(r, 0.895) * step(0.15, lc.x) * step(lc.x, 0.85) * step(0.14, lc.y) * step(lc.y, 0.86) * step(0.48, fract(sin(dot(floor(lc * vec2(4.0, 5.0)) + rn * 37.0, vec2(41.3, 289.1))) * 23421.6));
		float q2 = (a - t * 2.0) * 5.0929; float gl3 = step(0.39, r) * step(r, 0.47) * step(0.5, fract(sin(dot(floor(vec2(q2 * 4.0, (r - 0.39) * 50.0)), vec2(41.3, 289.1))) * 23421.6));
		float pulse = 0.8 + 0.2 * sin(TIME * 3.0 - r * 9.0); float glow = pow(1.0 - r, 1.4) * 0.34 + 0.05 + 0.10 * smoothstep(0.6, 0.95, n2);
		o = (c * (g * 1.3 + s * 1.15 + gl2 * 0.85 + gl3 * 0.6 + glow) + vec3(1.0) * (g + s) * 0.28) * al * pulse; m = (g + s) * 0.12 * al;
	} else if (k == 10) { // 地を走る稲妻の網
		float an = a * 2.5465 + (n - 0.5) * 2.2; float w = abs(fract(an) - 0.5); float ln = smoothstep(0.10 + 0.10 * r, 0.0, w * r * 1.6 + (n2 - 0.5) * 0.10); float e = smoothstep(u * 1.25, u * 1.25 - 0.35, r) * smoothstep(1.0, 0.6, r); float fk = 0.6 + 0.4 * sin(TIME * 60.0 + r * 9.0);
		o = (c * ln * 1.5 + vec3(1.0) * pow(ln, 5.0) + c * pow(1.0 - r, 2.5) * 0.7) * e * (1.0 - u) * fk; m = 0.0;
	} else if (k == 11) { // 四方へ伸びる閃光
		float sp = pow(abs(cos(a * 4.0 + n * 0.5)), 24.0) + 0.5 * pow(abs(cos(a * 6.5 + 1.3)), 40.0); float e = pow(1.0 - r, 1.6); float gq = smoothstep(u * 1.5 - 0.5, u * 1.5, r + 0.25);
		o = (mix(c, vec3(1.0), 0.45) * sp * e * 1.9 + c * e * e * 0.9) * (1.0 - u) * gq * al; m = 0.0;
	} else if (k == 12) { // 雪の結晶
		float sa = abs(mod(a + 0.5236, 1.0471976) - 0.5235988); vec2 q = vec2(cos(sa), sin(sa)) * r; float aa = 0.010; float s = smoothstep(aa * 1.8, 0.0, q.y) * step(q.x, 0.95);
		for (int i = 1; i < 5; i++) { float x0 = 0.18 * float(i) + 0.06; s = max(s, seg(q, vec2(x0, 0.0), vec2(x0 + 0.15 - 0.018 * float(i), 0.15 - 0.018 * float(i)), aa * 1.7)); }
		float gq = smoothstep(0.0, 0.25, u) ; o = (mix(c, vec3(1.0), 0.55) * s * 1.35 * step(r, gq) + c * pow(1.0 - r, 2.0) * 0.35) * (1.0 - u) * al; m = s * 0.15 * (1.0 - u) * al;
	} }
	float q = clamp(max(m, max(o.r, max(o.g, o.b))), 0.0, 1.0); ALBEDO = o / max(q, 0.004); ALPHA = q;
}
"
const RIB := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void fragment() {
	float y = abs(UV.y * 2.0 - 1.0); float k = UV2.x; vec3 c = COLOR.rgb; float a = COLOR.a;
	if (k < 0.5) { float core = smoothstep(0.34, 0.06, y); float hal = pow(1.0 - y, 2.6); ALBEDO = (vec3(1.0) * core * 1.2 + c * hal * 0.85) * a; }            // 稲妻
	else if (k < 1.5) { float n = texture(noise, vec2(UV.x * 2.0 + UV2.y, UV.y * 0.6)).r; float e = smoothstep(0.0, 0.92, UV.y) * smoothstep(1.0, 0.93, UV.y); ALBEDO = (c * pow(e, 3.0) * (0.12 + 0.75 * n) + mix(c, vec3(1.0), 0.6) * pow(e, 14.0) * 0.8) * a; }   // 斬撃（外ほど鋭い）
	else if (k < 2.5) { float n = texture(noise, vec2(UV.x * 1.6 - TIME * 3.0, UV.y * 0.7)).r; float n2 = texture(noise, vec2(UV.x * 3.1 - TIME * 4.6, UV.y * 1.3 + 0.4)).r; float h = pow(1.0 - y, 1.2); float core = smoothstep(0.55, 0.0, y + (n - 0.5) * 0.5); float en = smoothstep(0.0, 0.10, UV2.y) * smoothstep(1.0, 0.86, UV2.y); ALBEDO = (c * h * (0.22 + 1.5 * n * n2) + mix(c, vec3(1.0), 0.6) * core * core * 0.55) * a * en; }   // 太い光線
	else { ALBEDO = c * pow(1.0 - y, 2.0) * a; }   // 軌跡
}
"

func setup(m, s) -> void:
	main = m
	st = s
	v = s.v
	root = s.root
	for k in 4:
		var x := MultiMesh.new()
		x.transform_format = MultiMesh.TRANSFORM_3D
		x.use_colors = true
		x.use_custom_data = true
		var q := QuadMesh.new()
		x.mesh = q
		x.instance_count = [150, 190, 170, 620][k]
		x.visible_instance_count = 0
		var sh := Shader.new()
		var body: String = SPARK if k == 3 else SHEET % ("4.0" if k == 2 else "8.0")
		sh.code = BILL % ["blend_add" if k >= 2 else "blend_mix", body]
		if k == 2:
			sh.code = sh.code.replace("ALPHA = c.a * cl.a;", "ALBEDO *= c.a * cl.a; ALPHA = 1.0;")
		var ma := ShaderMaterial.new()
		ma.shader = sh
		if k < 3:
			ma.set_shader_parameter("t", load("res://assets/hud/fx_%s.webp" % ["expl", "smoke", "flame"][k]))
		ma.render_priority = [3, 2, 4, 5][k]
		_node(x, ma)
		mm[k] = x
	dec = MultiMesh.new()
	dec.transform_format = MultiMesh.TRANSFORM_3D
	dec.use_colors = true
	dec.use_custom_data = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	dec.mesh = pm
	dec.instance_count = 130
	dec.visible_instance_count = 0
	var ds := Shader.new()
	ds.code = DEC
	var dm := ShaderMaterial.new()
	dm.shader = ds
	dm.set_shader_parameter("noise", v.noise_tex)
	_node(dec, dm)
	rib = ImmediateMesh.new()
	var rs := Shader.new()
	rs.code = RIB
	var rm := ShaderMaterial.new()
	rm.shader = rs
	rm.set_shader_parameter("noise", v.noise_tex)
	rm.render_priority = 6
	var ri := MeshInstance3D.new()
	ri.mesh = rib
	ri.material_override = rm
	ri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ri.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(260, 40, 260))
	root.add_child(ri)

func _node(x: MultiMesh, ma: ShaderMaterial) -> void:
	var n := MultiMeshInstance3D.new()
	n.multimesh = x
	n.material_override = ma
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(260, 40, 260))
	root.add_child(n)

func _y(p: Vector2) -> float:
	return main._ground_z(p) / 45.0

func v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y + _y(p), p.y)

# ================================================= 粒を出す
func puff(k: int, p: Vector3, s0: float, s1: float, life: float, col: Color, tint: float = 0.0, vel: Vector3 = Vector3.ZERO, gain: float = 1.0, f0: float = 0.0) -> void:
	if ps.size() >= MAXP or (den < 1.0 and rg.randf() > den):
		return
	ps.append({"k": k, "p": p, "v": vel, "t": 0.0, "life": life, "s0": s0, "s1": s1, "c": col, "tint": tint, "rot": rg.randf_range(-3.1, 3.1) if k < 2 else 0.0, "gain": gain, "f0": f0})

func spark(p: Vector3, vel: Vector3, life: float, s: float, col: Color, g: float = 6.0) -> void:
	if ps.size() >= MAXP or (den < 1.0 and rg.randf() > den):
		return
	ps.append({"k": 3, "p": p, "v": vel, "t": 0.0, "life": life, "s0": s, "s1": s * 0.3, "c": col, "tint": 0.0, "rot": 0.0, "gain": 1.6, "f0": 0.0, "g": g})

## 強い閃き（短く光って消える大きな玉）と、立ちのぼる光の帯
var shafts: Array = []     # {p, t, life, h, w, col}
func flare(p: Vector3, s: float, col: Color, life: float = 0.16) -> void:
	if ps.size() < MAXP + 40:
		ps.append({"k": 3, "p": p, "v": Vector3.ZERO, "t": 0.0, "life": life, "s0": s * 0.55, "s1": s, "c": col, "tint": 0.0, "rot": 0.0, "gain": 1.5, "f0": 0.0})
func shaft(p: Vector2, h: float, w: float, col: Color, life: float = 0.5) -> void:
	if shafts.size() < 40:
		shafts.append({"p": v3(p, 0.0), "t": 0.0, "life": life, "h": h, "w": w, "col": col})

func rnd3(h: float, up: float) -> Vector3:
	var a := rg.randf() * TAU
	return Vector3(cos(a) * h, rg.randf_range(0.2, 1.0) * up, sin(a) * h)

func decal(k: int, p: Vector2, r: float, life: float, col: Color, u: float = -1.0) -> void:
	if decs.size() > 72:
		decs.remove_at(0)
	decs.append({"k": k, "p": p, "r": r, "t": 0.0, "life": life, "c": col, "a": rg.randf() * TAU})

## 着弾・爆発（属性ごと）
func boom(p: Vector2, r: float, el: String, col: Color, big: bool = false) -> void:
	var c := v3(p, 0.35)
	var q := clampf(r / 2.2, 0.5, 2.2)
	var near2: bool = p.distance_squared_to(main.ppos) < 196.0
	if near2 and q > 0.55:
		var lc2: Color = {"fire": Color(1.0, 0.62, 0.22), "cold": Color(0.55, 0.85, 1.0), "light": Color(0.80, 0.86, 1.0), "arcane": col, "psn": Color(0.55, 0.95, 0.3)}.get(el, Color(1.0, 0.85, 0.6))
		flare(c + Vector3(0, 0.35, 0), 3.2 * q, Color(lc2.r, lc2.g, lc2.b, 0.42), 0.16)
		flare(c + Vector3(0, 0.35, 0), 1.0 * q, Color(1, 1, 1, 0.6), 0.10)
		decal(11, p, r * 1.9, 0.38, lc2)
		st.lights.append([p, lc2, 4.5 * q, 7.0, 1.6])
	match el:
		"fire":
			if q > 0.7:
				shaft(p, 3.6 * q, 0.9 * q, Color(1.0, 0.42, 0.10), 0.45)
				for i in int(7.0 * q):      # 尾を引いて飛ぶ火の玉
					var em := rnd3(5.5 * q, 7.5)
					spark(c, em, rg.randf_range(0.7, 1.3), 0.17, Color(1.0, 0.72, 0.28), 8.0)
			puff(0, c + Vector3(0, 0.55 * q, 0), 2.6 * q, 3.9 * q, 0.85 + 0.25 * q, Color.WHITE, 0.0, Vector3(0, 0.6, 0), 1.35)
			if q > 0.8:
				for i in 3:
					puff(0, c + rnd3(0.7 * q, 0.6), 1.5 * q, 2.5 * q, 0.7 + 0.2 * float(i), Color.WHITE, 0.0, Vector3(0, 0.8, 0), 1.2, 4.0 * float(i))
				puff(1, c + Vector3(0, 0.9, 0), 2.0 * q, 4.4 * q, 1.7, Color(0.16, 0.13, 0.12, 0.75), 0.0, Vector3(0, 0.9, 0), 0.22)
			for i in int(9.0 * q):
				spark(c, rnd3(4.0 * q, 6.0), rg.randf_range(0.4, 0.95), 0.10, Color(1.0, 0.55, 0.15))
			decal(2, p, r * 0.9, 5.0, Color.WHITE)
			decal(0, p, r * 1.35, 0.45, Color(1.0, 0.6, 0.3))
		"cold":
			shards.append({"p": c + Vector3(0, -0.4, 0), "t": 0.0, "life": 1.15, "s": 0.85 * q, "rot": rg.randf() * TAU, "nm": "fx_spikes"})
			for i in 3:
				puff(1, c + rnd3(0.6 * q, 0.4), 1.0 * q, 2.8 * q, 1.0, Color(0.72, 0.88, 1.0, 0.45), 0.0, rnd3(0.5, 0.4), 0.8)
			for i in int(8.0 * q):
				spark(c, rnd3(3.0 * q, 4.0), rg.randf_range(0.4, 0.8), 0.09, Color(0.65, 0.9, 1.0))
			decal(3, p, r, 3.0, Color(0.55, 0.8, 1.0))
			decal(12, p, r * 1.25, 0.85, Color(0.6, 0.88, 1.0))
			if q > 0.7:
				shaft(p, 2.6 * q, 0.7 * q, Color(0.45, 0.78, 1.0), 0.45)
				for i in int(5.0 * q):
					var ca := float(i) / (5.0 * q) * TAU + 0.3
					shards.append({"p": v3(p + Vector2(cos(ca), sin(ca)) * r * 0.62, -0.05), "t": -0.05, "life": 1.0, "s": 0.34 * q, "rot": ca, "nm": "fx_spikes"})
		"light":
			decal(10, p, r * 1.5, 0.40, Color(0.70, 0.80, 1.0))
			if q > 0.6:
				shaft(p, 9.0, 0.7 * q, Color(0.62, 0.74, 1.0), 0.28)
				for i in 2:
					bolts.append({"p": c + rnd3(0.7 * q, 0.1), "t": -0.05 * float(i + 1), "col": col, "s": rg.randi(), "w": 0.16 * q})
			bolts.append({"p": c, "t": 0.0, "col": col, "s": rg.randi(), "w": 0.30 * q})
			puff(0, c + Vector3(0, 0.3, 0), 1.3 * q, 2.2 * q, 0.35, col.lerp(Color(0.8, 0.88, 1.0), 0.4), 1.0, Vector3.ZERO, 1.6)
			for i in int(9.0 * q):
				spark(c, rnd3(5.0 * q, 5.0), rg.randf_range(0.2, 0.5), 0.08, Color(0.85, 0.92, 1.0))
			decal(2, p, r * 0.55, 2.4, Color.WHITE)
			decal(8, p, r * 1.5, 0.30, col)
		"arcane":
			puff(0, c + Vector3(0, 0.6, 0), 2.2 * q, 3.4 * q, 0.75, col, 1.0, Vector3(0, 0.5, 0), 1.25)
			puff(1, c + Vector3(0, 0.6, 0), 1.6 * q, 3.4 * q, 1.2, Color(col.r * 0.25, col.g * 0.18, col.b * 0.35, 0.7), 0.0, Vector3(0, 0.7, 0), 0.5)
			for i in int(8.0 * q):
				spark(c, rnd3(3.0 * q, 4.0), rg.randf_range(0.4, 0.9), 0.10, col.lightened(0.3), 1.0)
			decal(0, p, r * 1.2, 0.5, col)
			if q > 0.6:
				decal(9, p, r * 1.15, 0.7, Color(col.r, col.g, col.b, 0.8))
				shaft(p, 4.2 * q, 0.9 * q, col, 0.5)
				for i in int(10.0 * q):     # 吸い込まれるように渦を巻く光
					var va := float(i) / (10.0 * q) * TAU
					spark(c + Vector3(cos(va), 0.2, sin(va)) * r * 0.9, Vector3(-cos(va) * 1.6 - sin(va) * 3.6, 1.2, -sin(va) * 1.6 + cos(va) * 3.6), 0.6, 0.13, col.lightened(0.35), 0.0)
		"psn":
			for i in 3:
				puff(1, c + rnd3(0.6 * q, 0.4), 1.2 * q, 2.8 * q, 1.4, Color(0.42, 0.72, 0.18, 0.55), 0.0, rnd3(0.3, 0.6), 0.6)
		_:
			for i in 4:
				puff(1, c + rnd3(0.7 * q, 0.2), 0.8 * q, 2.4 * q, 0.9, Color(0.42, 0.36, 0.29, 0.55), 0.0, rnd3(1.2, 0.8), 0.45)
			for i in int(6.0 * q):
				spark(c, rnd3(3.5 * q, 4.0), rg.randf_range(0.3, 0.6), 0.08, Color(1.0, 0.85, 0.6))
			decal(0, p, r * 1.25, 0.45, Color(0.9, 0.78, 0.6))
	if big:
		decal(0, p, r * 2.0, 0.7, col.lerp(Color.WHITE, 0.3))

# ================================================= 立体（氷・矢・手裏剣など）
func _inst(nm: String, t: Transform3D) -> void:
	var e = models.get(nm)
	if e == null:
		var me := A4.mesh(nm)
		if me == null:
			return
		var x := MultiMesh.new()
		x.transform_format = MultiMesh.TRANSFORM_3D
		x.mesh = me
		x.instance_count = 60
		var n := MultiMeshInstance3D.new()
		n.multimesh = x
		n.material_override = A4.mat(nm)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(260, 40, 260))
		root.add_child(n)
		e = [x, 0]
		models[nm] = e
	if int(e[1]) < 60:
		(e[0] as MultiMesh).set_instance_transform(int(e[1]), t)
		e[1] = int(e[1]) + 1

# ================================================= 帯
func _rv(p: Vector3, uv: Vector2, c: Color, k: float, r: float) -> void:
	rib.surface_set_color(c)
	rib.surface_set_uv(uv)
	rib.surface_set_uv2(Vector2(k, r))
	rib.surface_add_vertex(p)

func _rb() -> void:
	if not rib_on:
		rib_on = true
		rib.surface_begin(Mesh.PRIMITIVE_TRIANGLES)

func quad(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3, u0: float, u1: float, c0: Color, c1: Color, k: float, r: float = 0.0) -> void:
	_rb()
	_rv(a0, Vector2(u0, 0), c0, k, r)
	_rv(a1, Vector2(u0, 1), c0, k, r)
	_rv(b1, Vector2(u1, 1), c1, k, r)
	_rv(a0, Vector2(u0, 0), c0, k, r)
	_rv(b1, Vector2(u1, 1), c1, k, r)
	_rv(b0, Vector2(u1, 0), c1, k, r)

func strip(pts: Array, w: float, col: Color, k: float, fade: bool = false) -> void:
	var n := pts.size()
	if k == 2.0:           # 太い光線：両端が消えるように、全体での位置も渡す
		for i in n - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var s := (b - a).cross(cz).normalized() * w * 0.5
			_rb()
			var u0 := float(i) / float(n - 1)
			var u1 := float(i + 1) / float(n - 1)
			var q := a.distance_to(b) * 0.25
			for e in [[a - s, u0, 0.0], [a + s, u0, 1.0], [b + s, u1, 1.0], [a - s, u0, 0.0], [b + s, u1, 1.0], [b - s, u1, 0.0]]:
				_rv(e[0], Vector2((float(i) + (1.0 if float(e[1]) == u1 else 0.0)) * q, float(e[2])), col, 2.0, float(e[1]))
		return
	var ln := 0.0
	for i in n - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var s := (b - a).cross(cz).normalized() * w * 0.5
		var c0 := col
		var c1 := col
		if fade:
			c0.a *= float(i) / float(n - 1)
			c1.a *= float(i + 1) / float(n - 1)
		var l2 := ln + a.distance_to(b) * 0.25
		quad(a - s, a + s, b - s, b + s, ln, l2, c0, c1, k)
		ln = l2

func bolt(a: Vector3, b: Vector3, w: float, col: Color, seedv: int, al: float, amp: float = 0.13) -> void:
	rg.seed = seedv
	var pts: Array = [a, b]
	var am := a.distance_to(b) * amp
	for it in 4:
		var np: Array = []
		for i in pts.size() - 1:
			np.append(pts[i])
			np.append((Vector3(pts[i]) + Vector3(pts[i + 1])) * 0.5 + Vector3(rg.randf_range(-1, 1), rg.randf_range(-0.5, 0.5), rg.randf_range(-1, 1)) * am)
		np.append(pts[-1])
		pts = np
		am *= 0.52
	var c := col
	c.a = al
	strip(pts, w, c, 0.0)
	# 枝分かれ
	for q in 2:
		var j := rg.randi_range(3, 11)
		var o: Vector3 = pts[j]
		var e := o + (b - a).normalized() * a.distance_to(b) * 0.16 + Vector3(rg.randf_range(-1, 1), rg.randf_range(-0.6, 0.2), rg.randf_range(-1, 1)) * a.distance_to(b) * 0.14
		var c2 := c
		c2.a *= 0.55
		strip([o, (o + e) * 0.5 + Vector3(rg.randf_range(-0.15, 0.15), 0, rg.randf_range(-0.15, 0.15)), e], w * 0.55, c2, 0.0)
	rg.randomize()

# ================================================= 毎フレーム
func sync(dt: float) -> void:
	cz = v.cam3.global_transform.basis.z
	rib.clear_surfaces()
	rib_on = false
	dl.clear()
	for k in models:
		models[k][1] = 0
	acc += dt
	var tick := acc > 0.045
	den = [1.0, 0.85, 0.65, 0.45, 0.3][clampi(int(v.aq), 0, 4)] * (0.7 if OS.has_feature("mobile") else 1.0)
	if tick:
		acc = 0.0
	var pp: Vector2 = main.ppos
	for q in main.fxq:
		_event(q)
	main.fxq.clear()
	_projs(pp, tick)
	_areas(pp, tick)
	_aura(tick)
	_beams()
	_slashes(dt)
	for i in range(shards.size() - 1, -1, -1):
		var s: Dictionary = shards[i]
		s["t"] = float(s["t"]) + dt
		var u: float = float(s["t"]) / float(s["life"])
		if u >= 1.0:
			shards.remove_at(i)
			continue
		var g := minf(1.0, u * 9.0) * (1.0 - smoothstep(0.75, 1.0, u))
		var sc: float = float(s["s"])
		_inst(s["nm"], Transform3D(Basis(Vector3.UP, float(s["rot"])).scaled(Vector3(sc, sc * g, sc)), Vector3(s["p"]) + Vector3(0, -0.4 * (1.0 - g), 0)))
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		b["t"] = float(b["t"]) + dt
		var u: float = float(b["t"]) / 0.24
		if u >= 1.0:
			bolts.remove_at(i)
			continue
		var top: Vector3 = Vector3(b["p"]) + Vector3(-1.2, 9.0, -1.2)
		bolt(top, b["p"], float(b["w"]) * (1.3 - 0.6 * u), Color(b["col"]).lerp(Color(0.7, 0.82, 1.0), 0.35), int(b["s"]) + int(u * 5.0), 1.0 - u * u)
		st.lights.append([Vector2(b["p"].x, b["p"].z), Color(0.7, 0.8, 1.0), 6.0 * (1.0 - u), 8.0, 1.5])
	for i in range(shafts.size() - 1, -1, -1):
		var h3: Dictionary = shafts[i]
		h3["t"] = float(h3["t"]) + dt
		var u: float = float(h3["t"]) / float(h3["life"])
		if u >= 1.0:
			shafts.remove_at(i)
			continue
		var b3: Vector3 = h3["p"]
		var c3: Color = h3["col"]
		var hh: float = float(h3["h"]) * (0.55 + 0.45 * sqrt(u))
		strip([b3, b3 + Vector3(0, hh * 0.33, 0), b3 + Vector3(0, hh * 0.66, 0), b3 + Vector3(0, hh, 0)], float(h3["w"]) * 2.4 * (1.0 - 0.6 * u), Color(c3.r, c3.g, c3.b, 1.1 * (1.0 - u)), 2.0)
	main.g5.draw(self, dt)
	_flush(dt)

func _flush(dt: float) -> void:
	# 粒
	var cnt := [0, 0, 0, 0]
	for i in range(ps.size() - 1, -1, -1):
		var q: Dictionary = ps[i]
		q["t"] = float(q["t"]) + dt
		var u: float = float(q["t"]) / float(q["life"])
		if u >= 1.0:
			ps[i] = ps[-1]
			ps.pop_back()
			continue
		var k: int = q["k"]
		var vel: Vector3 = q["v"]
		q["p"] = Vector3(q["p"]) + vel * dt
		if q.has("g"):
			vel.y -= float(q["g"]) * dt
			q["v"] = vel
			if q["p"].y < 0.03:
				q["p"].y = 0.03
				q["v"] = Vector3(vel.x * 0.4, 0.0, vel.z * 0.4)
		var x: MultiMesh = mm[k]
		var n: int = cnt[k]
		if n >= x.instance_count:
			continue
		cnt[k] = n + 1
		var s: float = lerpf(q["s0"], q["s1"], sqrt(u))
		var sy := s
		var c: Color = q["c"]
		var fr := 0.0
		match k:
			0:
				fr = clampf(float(q["f0"]) + u * 44.0, 0.0, 63.0)
				c.a *= 1.0 - smoothstep(0.72, 1.0, u)
			1:
				fr = u * 62.0
				c.a *= minf(1.0, u * 7.0)
			2:
				fr = fposmod(float(q["f0"]) + float(q["t"]) * 26.0, 31.0)
				sy = s * 2.2
				c.a *= minf(1.0, u * 6.0) * (1.0 - smoothstep(0.55, 1.0, u))
			3:
				c.a *= 1.0 - u * u
				# 飛ぶ向きに細長く
				var sv: Vector3 = v.cam3.global_transform.basis.inverse() * Vector3(q["v"])
				var sp := Vector2(sv.x, sv.y).length()
				q["rot"] = atan2(sv.y, sv.x)
				sy = s
				s = s * (1.0 + minf(4.0, sp * 0.45))
		x.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(s, sy, 1.0)), q["p"]))
		x.set_instance_color(n, c)
		x.set_instance_custom_data(n, Color(fr, float(q["rot"]), float(q["tint"]), float(q["gain"])))
	for k in 4:
		(mm[k] as MultiMesh).visible_instance_count = cnt[k]
	# 地面の紋様
	for i in range(decs.size() - 1, -1, -1):
		var d: Dictionary = decs[i]
		d["t"] = float(d["t"]) + dt
		if float(d["t"]) >= float(d["life"]):
			decs.remove_at(i)
		else:
			dl.append([d["k"], d["p"], d["r"], float(d["t"]) / float(d["life"]), d["c"], d["a"]])
	var m := mini(dl.size(), dec.instance_count)
	for i in m:
		var d: Array = dl[i]
		var r: float = d[2]
		dec.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(d[5])).scaled(Vector3(r, 1.0, r)), v3(d[1], 0.05 + 0.0015 * float(i % 20))))
		dec.set_instance_color(i, d[4])
		dec.set_instance_custom_data(i, Color(float(d[0]), float(d[3]), 0, 0))
	dec.visible_instance_count = m
	for k in models:
		(models[k][0] as MultiMesh).visible_instance_count = int(models[k][1])
	if rib_on:
		rib.surface_end()

func _near(p: Vector2, r: float = 17.0) -> bool:
	return p.distance_squared_to(main.ppos) < r * r

func _event(q: Dictionary) -> void:
	var p: Vector2 = q["p"]
	if not _near(p, 20.0):
		return
	match String(q["k"]):
		"slash", "stab":
			if slashes.size() < 26:
				q["t"] = 0.0
				slashes.append(q)
		"boom":
			boom(p, float(q["r"]), String(q["w"]), q["col"], float(q["arc"]) > 0.0)
		"smoke":
			for i in 4:
				puff(1, v3(p, 0.6) + rnd3(0.4, 0.5), 1.0 * float(q["r"]), 2.4 * float(q["r"]), 1.0, Color(q["col"].r, q["col"].g, q["col"].b, 0.7), 0.0, rnd3(0.8, 0.7), 0.7)
		"heal":
			decal(1, p, 1.7, 0.9, Color(q["col"].r, q["col"].g, q["col"].b, 0.8))
			for i in 14:
				spark(v3(p, 0.1) + rnd3(0.8, 0.3), Vector3(0, rg.randf_range(1.2, 2.6), 0), rg.randf_range(0.7, 1.3), 0.11, q["col"], -0.4)
		"cast":
			_cast_fx(p, float(q["r"]), String(q["w"]), q["col"])
		"godring":
			# 神の裁きの輪：幾重にも広がる光と、地を走る筋
			var gc: Color = q["col"]
			decal(0, p, float(q["r"]) * 1.1, 1.1, gc)
			decal(0, p, float(q["r"]) * 0.8, 0.8, Color.WHITE)
			decal(11, p, float(q["r"]) * 1.2, 0.9, gc)
			for i in 26:
				var ra := float(i) / 26.0 * TAU
				var rd := Vector3(cos(ra), 0, sin(ra))
				puff(0, v3(p, 0.4) + rd * 1.5, 0.9, 2.0, 0.7, Color(gc.r, gc.g, gc.b, 0.6), 1.0, rd * float(q["r"]) * 1.0 + Vector3(0, 0.6, 0), 0.8)
				spark(v3(p, 0.6) + rd * 2.0, rd * rg.randf_range(8.0, 15.0) + Vector3(0, rg.randf_range(1.0, 5.0), 0), 1.1, 0.18, gc.lightened(0.45), 3.0)
			flare(v3(p, 1.0), 8.0, Color(gc.r, gc.g, gc.b, 0.5), 0.3)
		"godice":
			decal(12, p, float(q["r"]), 1.9, q["col"])
			decal(3, p, float(q["r"]), 6.0, Color(0.6, 0.85, 1.0))
			flare(v3(p, 1.0), 12.0, q["col"], 0.35)
			for i in 34:
				var ia := float(i) * 2.399
				var idd := float(q["r"]) * sqrt(float(i + 1) / 34.0)
				shards.append({"p": v3(p + Vector2(cos(ia), sin(ia)) * idd, -0.05), "t": -idd * 0.045, "life": 2.6, "s": rg.randf_range(0.7, 1.5), "rot": ia, "nm": "fx_spikes"})
				if i % 3 == 0:
					puff(1, v3(p + Vector2(cos(ia), sin(ia)) * idd, 0.4), 1.5, 4.5, 1.6, Color(0.75, 0.9, 1.0, 0.5), 0.0, rnd3(1.5, 0.8), 0.9)
		"nova":
			_nova(p, float(q["r"]), String(q["w"]), q["col"])
		"hit":
			for i in 3:
				spark(v3(p, 1.0), rnd3(3.0, 2.0), 0.25, 0.08, q["col"])

## 技を放つ瞬間：足元の陣・渦を巻いて集まる光・立ちのぼる粒
func _cast_fx(p: Vector2, r: float, el: String, col: Color) -> void:
	decal(9, p, 1.55 * r, 0.75, Color(col.r, col.g, col.b, 0.9))
	decal(8, p, 2.3 * r, 0.5, Color(col.r, col.g, col.b, 0.6))
	flare(v3(p, 1.1), 1.8 * r, Color(col.r, col.g, col.b, 0.5), 0.18)
	for i in 14:
		var a := float(i) / 14.0 * TAU
		var o := Vector3(cos(a), 0.05, sin(a)) * 1.3 * r
		spark(v3(p, 0.1) + o, Vector3(-sin(a) * 3.2 - cos(a) * 1.2, rg.randf_range(1.6, 3.4), cos(a) * 3.2 - sin(a) * 1.2), rg.randf_range(0.45, 0.85), 0.11, col.lightened(0.35), -0.3)
	match el:
		"fire":
			for i in 4:
				puff(2, v3(p, 0.6) + rnd3(0.8, 0.1), 0.45, 0.7, 0.55, Color(1, 1, 1, 0.9), 0.0, Vector3(0, 0.6, 0), 1.1, rg.randf() * 30.0)
		"cold":
			for i in 3:
				puff(1, v3(p, 0.3) + rnd3(0.7, 0.1), 0.6, 1.9, 0.8, Color(0.72, 0.9, 1.0, 0.4), 0.0, rnd3(0.8, 0.4), 0.9)
		"light":
			decal(10, p, 1.8 * r, 0.35, col)

func _nova(p: Vector2, r: float, el: String, col: Color) -> void:
	decal(0, p, r * 1.1, 0.55, col)
	decal(0, p, r * 0.75, 0.40, col.lerp(Color.WHITE, 0.5))
	decal(11, p, r * 1.35, 0.5, col)
	decal(9, p, r * 0.95, 0.85, Color(col.r, col.g, col.b, 0.8))
	flare(v3(p, 0.9), r * 0.9, Color(col.r, col.g, col.b, 0.35), 0.18)
	if el == "cold":
		decal(12, p, r * 1.1, 1.1, Color(0.6, 0.88, 1.0))
	elif el == "light":
		decal(10, p, r * 1.15, 0.5, col)
	for i in int(clampf(r * 7.0, 12.0, 42.0)):
		var sa := rg.randf() * TAU
		spark(v3(p, 0.5), Vector3(cos(sa) * r * 2.6, rg.randf_range(0.5, 3.5), sin(sa) * r * 2.6), rg.randf_range(0.4, 0.8), 0.12, col.lightened(0.35), 3.0)
	var n := int(clampf(r * 3.0, 7.0, 18.0))
	for i in n:
		var a := float(i) / float(n) * TAU + rg.randf() * 0.2
		for q in 2:
			var d := r * (0.45 + 0.42 * float(q))
			var at := p + Vector2(cos(a + 0.2 * float(q)), sin(a + 0.2 * float(q))) * d
			var out := Vector3(cos(a), 0, sin(a))
			match el:
				"cold":
					shards.append({"p": v3(at, -0.05), "t": -0.05 * float(q), "life": 0.95, "s": 0.34 + 0.22 * float(q), "rot": a, "nm": "fx_spikes"})
				"fire":
					puff(0, v3(at, 0.5), 1.1, 2.0, 0.6 + 0.2 * float(q), Color.WHITE, 0.0, out * 1.6 + Vector3(0, 0.6, 0), 1.25)
				"light":
					if q == 0:
						bolts.append({"p": v3(at, 0.0), "t": -0.02 * float(i % 4), "col": col, "s": rg.randi(), "w": 0.14})
				"arcane":
					puff(0, v3(at, 0.5), 0.9, 1.7, 0.6, col, 1.0, out * 1.4 + Vector3(0, 0.5, 0), 1.1)
				_:
					puff(1, v3(at, 0.3), 0.6, 1.8, 0.7, Color(0.5, 0.44, 0.36, 0.5), 0.0, out * 2.0, 0.45)
	if el == "cold":
		decal(3, p, r, 3.2, Color(0.55, 0.8, 1.0))
	elif el == "fire":
		decal(2, p, r, 3.6, Color.WHITE)

# ---------- 飛んでいる物
func _projs(pp: Vector2, tick: bool) -> void:
	var nl := 0
	for q in main.projs:
		var p: Vector2 = q["p"]
		if not _near(p):
			continue
		var el := String(q.get("el", "phys"))
		var sk := String(q.get("sk", ""))
		var col: Color = q["col"]
		var c := v3(p, 0.95)
		var d := Vector3(q["v"].x, 0, q["v"].y).normalized()
		var yaw := atan2(d.x, d.z)
		var big: bool = main.SkData.SK.get(sk, {}).get("g", {}).has("big")
		if not q.has("tr"):
			q["tr"] = []
			flare(c, 1.5, col, 0.14)
		var trl: Array = q["tr"]
		if trl.is_empty() or c.distance_squared_to(trl[-1]) > 0.05:
			trl.append(c)
			if trl.size() > 11:
				trl.remove_at(0)
		if trl.size() > 2 and el != "phys":
			strip(trl, 0.85 if not big else 1.7, Color(col.r, col.g, col.b, 0.85), 3.0, true)
			strip(trl, 0.26 if not big else 0.5, Color(1, 1, 1, 0.8), 3.0, true)
			# 弾のまわりを二重にめぐる光の糸
			for h2 in 2:
				var hx: Array = []
				for z in trl.size():
					var pz: Vector3 = trl[z]
					var ha: float = main.t_total * 16.0 - float(trl.size() - z) * 0.75 + PI * float(h2)
					var sd := Vector3(-d.z, 0, d.x)
					hx.append(pz + (sd * cos(ha) + Vector3.UP * sin(ha)) * (0.26 if not big else 0.55))
				strip(hx, 0.10 if not big else 0.18, Color(col.r, col.g, col.b, 0.9).lightened(0.3), 3.0, true)
		if q.has("pm") or (el == "phys" and not sk in ["bonespear"]):
			# 矢・手裏剣・刃の風
			if sk in ["fan", "z_throwknives", "n_kunai", "n_shuriken"] or String(main.pst.get("wt", "")) in ["katana", "dagger"] and sk != "s_kamaitachi":
				var s := 2.6 if sk == "n_shuriken" else 0.75
				_inst("g_shuri2" if sk == "n_shuriken" else "g_shuri0", Transform3D((Basis(Vector3.UP, main.t_total * 26.0) * Basis(Vector3.RIGHT, PI * 0.5 + 0.2)).scaled(Vector3.ONE * s), c))
			elif sk == "s_kamaitachi":
				_crescent(c, atan2(d.z, d.x), 0.85, 1.9, col, 0.9)
			elif sk == "l_nage":
				_inst("g_spear4", Transform3D((Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5)).scaled(Vector3.ONE * 0.95), c - d * 0.5))
			else:
				_inst("fx_arrow", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 1.1), c))
			strip([c - d * 1.5, c - d * 0.7, c], 0.10 if sk != "n_shuriken" else 0.5, Color(col.r, col.g, col.b, 0.55), 3.0, true)
			if el == "fire" and tick:
				puff(0, c, 0.35, 0.7, 0.35, Color.WHITE, 0.0, Vector3(0, 0.4, 0), 1.3, 8.0)
			elif el == "cold" and tick:
				puff(1, c, 0.3, 0.9, 0.5, Color(0.7, 0.88, 1.0, 0.4), 0.0, Vector3(0, 0.2, 0), 0.8)
			elif el == "light":
				bolt(c - d * 1.1, c, 0.10, col, int(main.t_total * 30.0) + nl, 0.9, 0.2)
			elif q.has("psn") and tick:
				puff(1, c, 0.3, 0.9, 0.7, Color(0.45, 0.75, 0.2, 0.5), 0.0, Vector3(0, 0.3, 0), 0.7)
		elif sk == "bonespear" or (el == "phys"):
			_inst("fx_bone", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 1.35), c))
			strip([c - d * 1.8, c - d * 0.8, c], 0.30, Color(0.85, 0.82, 0.7, 0.4), 3.0, true)
		elif el == "fire":
			if tick:
				var blue := col.b > col.r
				puff(0, c - d * 0.1, 0.8 if not big else 1.7, 1.25 if not big else 2.6, 0.42 if not big else 0.7, col, 1.0 if blue else 0.0, d * 1.2 + Vector3(0, 0.5, 0), 1.4, 5.0)
				if big:
					puff(1, c, 0.8, 2.0, 0.9, Color(0.2, 0.15, 0.13, 0.5), 0.0, Vector3(0, 0.8, 0), 0.3)
				spark(c, rnd3(1.0, 1.5), 0.45, 0.06, col.lightened(0.2), 1.0)
			_glow(c, 0.95 if not big else 2.0, col, 0.75)
		elif el == "cold":
			_inst("fx_shard", Transform3D((Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, main.t_total * 9.0)).scaled(Vector3.ONE * (1.35 if int(q.get("pierce", 0)) > 2 else 0.95)), c))
			if tick:
				puff(1, c - d * 0.3, 0.4, 1.1, 0.55, Color(0.72, 0.9, 1.0, 0.45), 0.0, Vector3(0, 0.15, 0), 0.85)
				spark(c, rnd3(0.7, 0.8), 0.5, 0.05, Color(0.8, 0.95, 1.0), 1.5)
			_glow(c, 0.8, col, 0.35)
		elif el == "light":
			_glow(c, 0.85, col, 0.95)
			strip([c - d * 1.3, c - d * 0.6, c], 0.34, Color(col.r, col.g, col.b, 0.8), 3.0, true)
			if tick:
				spark(c, rnd3(1.4, 1.2), 0.35, 0.07, col.lightened(0.3), 0.0)
		else:
			if tick:
				puff(0, c, 0.55, 0.95, 0.40, col, 1.0, d * 1.5 + Vector3(0, 0.2, 0), 1.2, 5.0)
				puff(1, c - d * 0.2, 0.4, 1.1, 0.6, Color(col.r * 0.22, col.g * 0.14, col.b * 0.30, 0.6), 0.0, Vector3(0, 0.3, 0), 0.5)
			_glow(c, 0.75, col, 0.85)
		nl += 1
		if nl <= 3 and el != "phys":
			st.lights.append([p, col, 2.6 if not big else 4.5, 5.0, 1.2])
	nl = 0
	for q in main.eprojs:
		var p: Vector2 = q["p"]
		if not _near(p):
			continue
		var c := v3(p, 1.0)
		var d := Vector3(q["v"].x, 0, q["v"].y).normalized()
		var fx := String(q.get("fx", ""))
		var el := String(q.get("el", "phys"))
		if fx == "arrow":
			_inst("fx_arrow", Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)).scaled(Vector3.ONE * 1.1), c))
			strip([c - d * 1.2, c], 0.08, Color(1.0, 0.5, 0.4, 0.5), 3.0, true)
		elif fx == "web" or fx == "hook":
			_glow(c, 0.7, Color(0.8, 0.85, 0.85), 0.8)
			if fx == "hook":
				var o: Vector2 = main.e_pos[int(q["own"])] if int(q["own"]) >= 0 else Vector2(main.boss.get("p", p))
				strip([v3(o, 1.0), c], 0.09, Color(0.65, 0.65, 0.7, 0.9), 3.0)
		else:
			var col := Color(1.0, 0.35, 0.12) if el == "fire" else (Color(0.45, 0.8, 1.0) if el == "cold" else (Color(1.0, 0.9, 0.4) if el == "light" else (Color(0.5, 0.9, 0.25) if el == "psn" else Color(0.85, 0.12, 0.2))))
			if tick:
				if el == "cold":
					puff(1, c, 0.4, 1.0, 0.5, Color(0.7, 0.88, 1.0, 0.5), 0.0, Vector3(0, 0.2, 0), 0.8)
				else:
					puff(0, c, 0.65, 1.05, 0.40, col, 0.0 if el == "fire" else 1.0, d * 0.8 + Vector3(0, 0.4, 0), 1.3, 5.0)
			if el == "cold":
				_inst("fx_shard", Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)).scaled(Vector3.ONE * 0.9), c))
			_glow(c, 0.9, col, 0.8)
		nl += 1
		if nl <= 3:
			st.lights.append([p, Color(1.0, 0.4, 0.2) if el != "cold" else Color(0.5, 0.8, 1.0), 2.0, 4.0, 1.2])

var gl: Array = []
func _glow(c: Vector3, s: float, col: Color, a: float) -> void:
	# その場かぎりの光の玉（火花の板を1フレームだけ使う）
	if ps.size() < MAXP + 60:
		ps.append({"k": 3, "p": c, "v": Vector3.ZERO, "t": 0.0, "life": 0.018, "s0": s, "s1": s, "c": Color(col.r, col.g, col.b, a), "tint": 0.0, "rot": 0.0, "gain": 1.3, "f0": 0.0})

func _crescent(c: Vector3, ang: float, r: float, arc: float, col: Color, a: float) -> void:
	var n := 10
	for i in n:
		var u0 := float(i) / float(n)
		var u1 := float(i + 1) / float(n)
		var a0 := ang + (u0 - 0.5) * arc
		var a1 := ang + (u1 - 0.5) * arc
		var w0 := sin(u0 * PI)
		var w1 := sin(u1 * PI)
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		quad(c + d0 * r * (1.0 - 0.5 * w0), c + d0 * r, c + d1 * r * (1.0 - 0.5 * w1), c + d1 * r, u0, u1, Color(col.r, col.g, col.b, a * w0), Color(col.r, col.g, col.b, a * w1), 1.0, main.t_total)

# ---------- 範囲の技
func _areas(pp: Vector2, tick: bool) -> void:
	for a in main.aoes:
		var p: Vector2 = a["p"]
		if not _near(p, 20.0):
			continue
		var t: float = a["t"]
		var d0: float = a.get("d0", 0.0)
		if d0 <= 0.0:
			d0 = maxf(t, 0.05)
			a["d0"] = d0
		var u := clampf(1.0 - t / d0, 0.0, 1.0)
		var col: Color = a["col"]
		var r: float = a["r"]
		if bool(a.get("pull", false)):
			dl.append([7, p, r, u, Color(col.r, col.g, col.b, 1.0), 0.0])
			if tick:
				var g := rg.randf() * TAU
				var o := p + Vector2(cos(g), sin(g)) * r * 0.9
				puff(1, v3(o, 0.5), 0.8, 0.3, 0.6, Color(col.r * 0.4, col.g * 0.3, col.b * 0.5, 0.5), 0.0, Vector3(p.x - o.x, 0.3, p.y - o.y) * 1.5, 0.6)
			_glow(v3(p, 0.7), 1.2 + 1.2 * u, col, 0.5 + 0.5 * u)
			st.lights.append([p, col, 3.0 + 3.0 * u, 8.0, 1.4])
			continue
		dl.append([4, p, r, u, Color(col.r, col.g, col.b, 0.55), 0.0])
		if String(a["el"]) == "fire" and t < 0.55 and (r >= 2.0 or a.has("met")):
			# 燃える岩が落ちてくる
			var h := t / 0.55
			var c := v3(p, 0.3) + Vector3(-3.4, 8.5, -3.4) * h
			var b := Basis.from_euler(Vector3(t * 9.0, t * 7.0, 0)).scaled(Vector3.ONE * clampf(r * 0.55, 0.8, 1.7))
			_inst("meteor", Transform3D(b, c))
			puff(0, c + Vector3(-0.3, 0.6, -0.3), 1.6, 1.0, 0.45, Color.WHITE, 0.0, Vector3(-1.5, 3.5, -1.5), 1.4, 6.0)
			if tick:
				puff(1, c + Vector3(-0.6, 1.4, -0.6), 0.8, 2.0, 0.9, Color(0.18, 0.14, 0.13, 0.55), 0.0, Vector3(0, 0.6, 0), 0.3)
			st.lights.append([p, Color(1.0, 0.45, 0.15), 3.5, 7.0, 2.5])
		elif String(a["el"]) == "phys" and t < 0.35 and String(a.get("sk", "")) in ["l_tenryu", "z_arrowstorm", "rain"]:
			var c2 := v3(p, 0.6) + Vector3(-1.0, 9.0, -1.0) * (t / 0.35)
			_inst("g_spear4" if String(a.get("sk", "")) == "l_tenryu" else "fx_arrow", Transform3D((Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, PI)).scaled(Vector3.ONE * 1.1) if String(a.get("sk", "")) == "l_tenryu" else Basis(Vector3.RIGHT, PI * 0.5), c2))
	for z in main.maoes:
		var p: Vector2 = z["p"]
		if _near(p, 20.0):
			var u := 1.0 - clampf(float(z["t"]) / maxf(float(z["d0"]), 0.01), 0.0, 1.0)
			dl.append([4, p, float(z["r"]), u, Color(1.0, 0.16, 0.10, 1.0), 0.0])
			if u > 0.75 and tick:
				puff(1, v3(p, 0.2) + rnd3(float(z["r"]) * 0.6, 0.1), 0.4, 1.0, 0.5, Color(0.5, 0.15, 0.1, 0.4), 0.0, Vector3(0, 1.4, 0), 0.6)
	for z in main.f5.pools:
		var p: Vector2 = z["p"]
		if not _near(p, 20.0):
			continue
		var r: float = z["r"]
		var al := clampf(float(z["t"]) / 0.8, 0.0, 1.0)
		var el := String(z["el"])
		var q := p + Vector2.from_angle(rg.randf() * TAU) * sqrt(rg.randf()) * r * 0.85
		match el:
			"fire":
				dl.append([5, p, r, 0.0, Color(1, 1, 1, al), 0.0])
				if tick and rg.randf() < 0.5:
					puff(2, v3(q, 0.5), 0.34, 0.5, 0.8, Color(1, 1, 1, 0.85), 0.0, Vector3(0, 0.15, 0), 1.0, rg.randf() * 30.0)
			"cold":
				dl.append([3, p, r, 0.2, Color(0.6, 0.85, 1.0, al), 0.0])
				if tick and rg.randf() < 0.3:
					puff(1, v3(q, 0.3), 0.4, 1.2, 1.0, Color(0.72, 0.88, 1.0, 0.28), 0.0, rnd3(0.3, 0.3), 0.8)
			"light":
				dl.append([6, p, r, 0.0, Color(0.75, 0.6, 1.0, al), 0.0])
				if tick and rg.randf() < 0.4:
					spark(v3(q, 0.1), Vector3(0, rg.randf_range(0.8, 1.9), 0), 0.9, 0.08, Color(0.85, 0.7, 1.0), -0.3)
			_:
				dl.append([6, p, r, 0.0, Color(0.5, 0.85, 0.2, al), 0.0])
				if tick and rg.randf() < 0.35:
					puff(1, v3(q, 0.25), 0.5, 1.4, 1.3, Color(0.36, 0.62, 0.16, 0.38), 0.0, rnd3(0.3, 0.3), 0.55)
	for r in main.rings:
		if _near(r["p"], 20.0):
			var arc: float = r["arc"]
			if arc <= 0.0 or arc >= 6.0:
				var c: Color = r["col"]
				dl.append([0, r["p"], float(r["r"]) * 1.06, float(r["t"]) / float(r["dur"]), Color(c.r, c.g, c.b, 1.0), 0.0])
	for f in main.fields:
		var p: Vector2 = f["p"]
		if not _near(p, 20.0):
			continue
		var r: float = f["r"]
		var el := String(f["el"])
		var col: Color = f["col"]
		var id := String(f.get("id", ""))
		var al := clampf(float(f["t"]) / 0.6, 0.0, 1.0)
		var q := p + Vector2.from_angle(rg.randf() * TAU) * sqrt(rg.randf()) * r * 0.92
		match el:
			"fire":
				dl.append([5, p, r, 0.0, Color(1, 1, 1, al), 0.0])
				if tick:
					puff(2, v3(q, 0.75), 0.55, 0.8, 0.95, Color(1, 1, 1, 0.9), 0.0, Vector3(0, 0.15, 0), 1.1, rg.randf() * 30.0)
					if id == "w_hellrain" and rg.randf() < 0.35:
						puff(0, v3(q, 0.4), 0.9, 1.7, 0.6, Color.WHITE, 0.0, Vector3(0, 0.6, 0), 1.3)
				st.lights.append([p, Color(1.0, 0.45, 0.15), 3.4, r * 2.6, 1.6])
			"cold":
				dl.append([3, p, r, 0.2, Color(col.r, col.g, col.b, al), 0.0])
				dl.append([1, p, r, 0.0, Color(col.r, col.g, col.b, 0.5 * al), 0.0])
				if tick:
					puff(1, v3(q, 0.4), 0.6, 1.8, 1.1, Color(0.72, 0.88, 1.0, 0.32), 0.0, rnd3(0.5, 0.4), 0.8)
					spark(v3(q, 1.6), Vector3(0.5, -0.8, 0.3), 1.2, 0.06, Color(0.85, 0.95, 1.0), 0.2)
				st.lights.append([p, col, 2.2, r * 2.4, 1.6])
			"light":
				dl.append([1, p, r, 0.0, Color(col.r, col.g, col.b, 0.85 * al), 0.0])
				if tick:
					spark(v3(q, 0.1), Vector3(0, rg.randf_range(0.8, 1.9), 0), 1.2, 0.09, col.lightened(0.25), -0.3)
				st.lights.append([p, col, 3.0, r * 2.6, 1.8])
			"psn":
				dl.append([6, p, r, 0.0, Color(0.45, 0.8, 0.2, al), 0.0])
				if tick:
					puff(1, v3(q, 0.35), 0.8, 2.3, 1.6, Color(0.36, 0.62, 0.16, 0.42), 0.0, rnd3(0.3, 0.4), 0.55)
					spark(v3(q, 0.1), Vector3(0, 0.7, 0), 0.9, 0.08, Color(0.6, 1.0, 0.3), -0.2)
				st.lights.append([p, Color(0.5, 0.9, 0.25), 1.8, r * 2.2, 1.2])
			"arcane":
				dl.append([6, p, r, 0.0, Color(col.r, col.g, col.b, al), 0.0])
				if tick:
					puff(1, v3(q, 0.3), 0.7, 2.0, 1.4, Color(col.r * 0.22, col.g * 0.14, col.b * 0.30, 0.6), 0.0, Vector3(0, 0.5, 0), 0.5)
					puff(0, v3(q, 0.4), 0.5, 0.9, 0.5, col, 1.0, Vector3(0, 0.8, 0), 0.9, 6.0)
					if id == "x_bloodrain":
						spark(v3(q, 5.0), Vector3(-0.8, -11.0, -0.8), 0.45, 0.09, Color(0.9, 0.05, 0.1), 0.0)
				st.lights.append([p, col, 2.4, r * 2.4, 1.4])
			_:
				if float(f["wm"]) > 0.0:       # 矢の雨
					dl.append([4, p, r, 1.0, Color(col.r, col.g, col.b, 0.35), 0.0])
					for k in 5:
						var h := fposmod(main.t_total * 2.6 + float(k) * 0.2, 1.0)
						var g := float(int(main.t_total * 2.6 + float(k) * 0.2) * 7 + k * 13)
						var o := p + Vector2.from_angle(g * 2.4) * r * sqrt(fposmod(g * 0.618, 1.0))
						var c := v3(o, 0.2) + Vector3(-1.2, 8.0, -1.2) * (1.0 - h)
						_inst("fx_arrow", Transform3D(Basis(Vector3.UP, 0.78) * Basis(Vector3.RIGHT, 1.35), c))
						strip([c + Vector3(-0.3, 2.0, -0.3), c], 0.06, Color(1, 0.95, 0.8, 0.5), 3.0, true)
				else:                             # 桜吹雪など
					dl.append([1, p, r, 0.0, Color(col.r, col.g, col.b, 0.4 * al), 0.0])
					for k in (3 if tick else 0):
						var g2 := rg.randf() * TAU
						var o2 := p + Vector2(cos(g2), sin(g2)) * r * rg.randf_range(0.3, 1.0)
						spark(v3(o2, rg.randf_range(0.3, 1.8)), Vector3(-sin(g2), 0.12, cos(g2)) * 4.0, 0.8, 0.11, col, 0.1)
					if tick:
						_crescent(v3(q, 0.9), rg.randf() * TAU, 0.9, 2.2, col, 0.7)
				st.lights.append([p, col, 1.6, r * 2.2, 1.5])

# ---------- 主人公のまとう気
func _aura(tick: bool) -> void:
	var p: Vector2 = main.ppos
	var ki := Color(0, 0, 0, 0)
	for k in {"k_toki": Color(1.0, 0.55, 0.15), "s_bushin": Color(1.0, 0.78, 0.3), "l_ketsu": Color(1.0, 0.3, 0.2), "berserk": Color(1.0, 0.25, 0.12), "w_demonform": Color(0.9, 0.15, 0.4), "z_frenzy": Color(1.0, 0.2, 0.3), "w_immolate": Color(1.0, 0.5, 0.15), "z_warlord": Color(1.0, 0.7, 0.3), "o_hyoi": Color(0.95, 0.75, 1.0)}:
		if float(main.bufs.get(k, 0.0)) > 0.0:
			ki = {"k_toki": Color(1.0, 0.55, 0.15), "s_bushin": Color(1.0, 0.78, 0.3), "l_ketsu": Color(1.0, 0.3, 0.2), "berserk": Color(1.0, 0.25, 0.12), "w_demonform": Color(0.9, 0.15, 0.4), "z_frenzy": Color(1.0, 0.2, 0.3), "w_immolate": Color(1.0, 0.5, 0.15), "z_warlord": Color(1.0, 0.7, 0.3), "o_hyoi": Color(0.95, 0.75, 1.0)}[k]
			break
	if ki.a > 0.0:
		if tick:
			var a := rg.randf() * TAU
			puff(2, v3(p, 0.95) + Vector3(cos(a) * 0.38, 0, sin(a) * 0.38), 0.62, 0.9, 0.7, Color(ki.r, ki.g, ki.b, 0.30), 1.0, Vector3(0, 0.6, 0), 0.8, rg.randf() * 30.0)
		dl.append([8, p, 1.6, 0.0, Color(ki.r, ki.g, ki.b, 0.45), 0.0])
		st.lights.append([p, ki, 1.8, 4.5, 1.0])
	for k in {"manashield": 0, "frostarmor": 1, "bonearmor": 2, "guard": 3, "z_aegis": 3, "x_angel": 4, "o_goshin": 4, "l_uroko": 1, "s_mushin": 3}:
		if float(main.bufs.get(k, 0.0)) > 0.0 and tick:
			var c: Color = [Color(0.4, 0.6, 1.0), Color(0.6, 0.88, 1.0), Color(0.9, 0.88, 0.75), Color(0.9, 0.85, 0.6), Color(1.0, 0.95, 0.65)][{"manashield": 0, "frostarmor": 1, "bonearmor": 2, "guard": 3, "z_aegis": 3, "x_angel": 4, "o_goshin": 4, "l_uroko": 1, "s_mushin": 3}[k]]
			var a2: float = main.t_total * 5.0
			for q in 2:
				var o := Vector3(cos(a2 + PI * float(q)) * 0.72, 0.4 + 0.6 * (0.5 + 0.5 * sin(a2 * 0.37)), sin(a2 + PI * float(q)) * 0.72)
				spark(v3(p, 0.0) + o, Vector3.ZERO, 0.5, 0.13, c, 0.0)
	match String(main.aura):
		"aurafire":
			dl.append([1, p, 3.1, 0.0, Color(1.0, 0.42, 0.12, 0.45), 0.0])
			if tick:
				var a := rg.randf() * TAU
				puff(2, v3(p + Vector2(cos(a), sin(a)) * rg.randf_range(1.6, 3.0), 0.55), 0.38, 0.55, 0.8, Color(1, 1, 1, 0.65), 0.0, Vector3(0, 0.2, 0), 1.0, rg.randf() * 30.0)
			st.lights.append([p, Color(1.0, 0.5, 0.2), 2.2, 7.0, 0.8])
		"auracold":
			dl.append([1, p, 4.1, 0.0, Color(0.45, 0.75, 1.0, 0.40), 0.0])
			if tick:
				var a := rg.randf() * TAU
				var o := p + Vector2(cos(a), sin(a)) * rg.randf_range(1.0, 3.9)
				puff(1, v3(o, 0.3), 0.5, 1.6, 1.2, Color(0.7, 0.86, 1.0, 0.25), 0.0, Vector3(-sin(a), 0.1, cos(a)) * 1.2, 0.8)
				spark(v3(o, 1.2), Vector3(-sin(a), -0.2, cos(a)) * 1.6, 1.0, 0.06, Color(0.85, 0.95, 1.0), 0.2)
		"auralight":
			dl.append([1, p, 4.0, 0.0, Color(1.0, 0.92, 0.45, 0.35), 0.0])
			if fposmod(main.t_total, 0.35) < 0.10:
				var a := floorf(main.t_total / 0.35) * 2.4
				bolt(v3(p, 1.0), v3(p + Vector2(cos(a), sin(a)) * 2.6, 0.1), 0.12, Color(1.0, 0.92, 0.5), int(main.t_total * 24.0), 0.8)
		"auraheal":
			dl.append([1, p, 2.6, 0.0, Color(0.95, 0.85, 0.45, 0.45), 0.0])
			if tick:
				var a := rg.randf() * TAU
				spark(v3(p + Vector2(cos(a), sin(a)) * rg.randf_range(0.4, 2.3), 0.05), Vector3(0, rg.randf_range(0.6, 1.3), 0), 1.4, 0.08, Color(1.0, 0.93, 0.6), -0.2)

# ---------- 光線・稲妻・軌跡
func _beams() -> void:
	for b in main.beams:
		var a: Vector2 = b["a"]
		var e: Vector2 = b["b"]
		if not _near(a, 24.0) and not _near(e, 24.0):
			continue
		var col: Color = b["col"]
		var p0 := v3(a, 1.05)
		var p1 := v3(e, 0.95)
		var u := clampf(float(b["t"]) / 0.2, 0.0, 1.0)
		var k := String(b.get("k", ""))
		if k == "dash":
			strip([p0 - Vector3(0, 0.2, 0), p1 - Vector3(0, 0.2, 0)], 0.9 * u, Color(col.r, col.g, col.b, 0.45 * u), 3.0, true)
			strip([p0, p1], 0.22 * u, Color(1, 1, 1, 0.7 * u), 3.0, true)
		elif k == "beam":
			var n := 8
			var pts: Array = []
			for i in n + 1:
				pts.append(p0.lerp(p1, float(i) / float(n)))
			var w: float = float(b.get("w", 1.0)) * (0.9 + 0.5 * u)
			strip(pts, w * 1.25, Color(col.r, col.g, col.b, 1.1 * u), 2.0)
			var el := String(b.get("el", ""))
			if el == "light":
				for q in 3:
					bolt(p0, p1, 0.16, col, int(main.t_total * 40.0) + q * 91, u, 0.06)
			elif not b.has("done"):
				b["done"] = true
				for i in n:
					var c: Vector3 = pts[i + 1]
					if el == "cold":
						puff(1, c, 0.8, 2.4, 0.9, Color(0.72, 0.9, 1.0, 0.5), 0.0, rnd3(0.8, 0.5), 0.9)
						shards.append({"p": Vector3(c.x, c.y - 0.95, c.z), "t": -0.02 * float(i), "life": 1.0, "s": 0.45, "rot": rg.randf() * TAU, "nm": "fx_spikes"})
					else:
						puff(0, c, 0.9, 1.6, 0.5, col, 1.0, rnd3(0.6, 0.8), 1.2, 4.0)
			st.lights.append([a.lerp(e, 0.4), col, 5.0 * u, 8.0, 1.6])
			st.lights.append([e, col, 4.0 * u, 6.0, 1.4])
		elif k == "chain":
			var n2 := 10
			for i in n2:
				var c0 := p0.lerp(p1, float(i) / float(n2))
				var c1 := p0.lerp(p1, float(i + 1) / float(n2))
				strip([c0, c1], 0.20 if i % 2 == 0 else 0.10, Color(col.r, col.g, col.b, 0.9 * u), 0.0)
		else:
			bolt(p0, p1, 0.24, col, int(main.t_total * 36.0), 0.5 + 0.5 * u)
			bolt(p0, p1, 0.12, col.lightened(0.3), int(main.t_total * 36.0) + 77, 0.6 * u)
			_glow(p1, 1.3, col, 0.8 * u)
			st.lights.append([e, col, 4.0 * u, 6.0, 1.4])

# ---------- 斬撃
func _slashes(dt: float) -> void:
	for i in range(slashes.size() - 1, -1, -1):
		var s: Dictionary = slashes[i]
		s["t"] = float(s["t"]) + dt
		var life := 0.26 if String(s["k"]) == "slash" else 0.20
		var u: float = float(s["t"]) / life
		if u >= 1.0:
			slashes.remove_at(i)
			continue
		var col: Color = s["col"]
		var w := String(s["w"])
		if w == "punch" or w == "kick":
			col = col.lerp(Color(1.0, 0.85, 0.55), 0.4)
		elif w == "iai" or w == "thrust":
			col = col.lerp(Color(0.78, 0.9, 1.0), 0.5)
		var c := v3(s["p"], 1.0)
		var a: float = s["a"]
		if String(s["k"]) == "stab":
			var d := Vector3(cos(a), 0, sin(a))
			var ln: float = float(s["r"])
			var h := minf(1.0, u * 2.6)
			var e := c + d * ln * h
			strip([c + d * ln * maxf(0.0, u * 1.4 - 0.5), c.lerp(e, 0.6), e], float(s["arc"]) * 1.1 * (1.0 - u * 0.7), Color(col.r, col.g, col.b, 1.2 * (1.0 - u)), 3.0, true)
			strip([c + d * ln * maxf(0.0, u - 0.3), e], 0.20 * (1.0 - u), Color(1, 1, 1, 1.0 - u), 3.0, true)
			if not s.has("d"):
				s["d"] = true
				for q in 7:
					spark(c + d * ln * 0.8, d * rg.randf_range(2.0, 7.0) + rnd3(1.4, 1.6), 0.35, 0.08, col.lightened(0.3))
				if w == "punch":
					decal(0, Vector2(s["p"]) + Vector2(d.x, d.z) * ln * 0.8, 1.0, 0.3, col)
			continue
		var arc: float = minf(float(s["arc"]), TAU)
		var full := arc > 6.2
		var r: float = float(s["r"]) * (0.92 + 0.12 * u)
		var sg := 1.0 if int(s["i"]) % 2 == 0 else -1.0
		var n := 26 if full else 14
		var tilt := 0.0 if full else 0.22 * sg * (1.0 if int(s["i"]) % 4 < 2 else -0.6)
		var head := u * 1.7
		var ech := Color.from_hsv(fposmod(col.h + 0.09, 1.0), minf(1.0, col.s + 0.15), 1.0)
		var a0 := a - arc * 0.5 * sg if not full else a
		var side := Vector3(-sin(a), 0, cos(a))
		for q in n:
			var x0 := float(q) / float(n)
			var x1 := float(q + 1) / float(n)
			var g0 := _sw(x0, head, full) * (1.0 - u * u)
			var g1 := _sw(x1, head, full) * (1.0 - u * u)
			if g0 <= 0.004 and g1 <= 0.004:
				continue
			var t0 := a0 + arc * x0 * sg
			var t1 := a0 + arc * x1 * sg
			var d0 := Vector3(cos(t0), 0, sin(t0))
			var d1 := Vector3(cos(t1), 0, sin(t1))
			d0.y = d0.dot(side) * tilt
			d1.y = d1.dot(side) * tilt
			var inn := 0.56 + 0.26 * u
			quad(c + d0 * r * inn, c + d0 * r, c + d1 * r * inn, c + d1 * r, x0, x1, Color(col.r, col.g, col.b, g0), Color(col.r, col.g, col.b, g1), 1.0, float(s["i"]) * 0.37 + a)
			# 残像：少し遅れて広がる色ちがいの刃と、細く鋭い白い縁
			var gg := Vector3(0, 0.16, 0)
			var k0 := g0 * 0.55
			var k1 := g1 * 0.55
			quad(c + gg + d0 * r * (inn - 0.16), c + gg + d0 * r * 0.86, c + gg + d1 * r * (inn - 0.16), c + gg + d1 * r * 0.86, x0, x1, Color(ech.r, ech.g, ech.b, k0), Color(ech.r, ech.g, ech.b, k1), 1.0, float(s["i"]) * 0.61 + a + 2.0)
			quad(c - gg * 0.6 + d0 * r * 0.90, c - gg * 0.6 + d0 * r * (1.10 + 0.10 * u), c - gg * 0.6 + d1 * r * 0.90, c - gg * 0.6 + d1 * r * (1.10 + 0.10 * u), x0, x1, Color(1, 1, 1, g0 * 0.8), Color(1, 1, 1, g1 * 0.8), 1.0, float(s["i"]) * 0.17 + a + 5.0)
		if not s.has("d"):
			s["d"] = true
			if w == "kick" or full:
				decal(0, s["p"], r * 1.1, 0.35, col.darkened(0.2))
			flare(c + Vector3(cos(a), 0, sin(a)) * r * 0.5, r * 0.9, Color(col.r, col.g, col.b, 0.45), 0.12)
			st.lights.append([s["p"], col, 4.0, r * 2.6, 1.3])
			for q4 in (16 if full else 9):
				var tq := a + (rg.randf() - 0.5) * arc
				var dq := Vector3(cos(tq), 0, sin(tq))
				spark(c + dq * r * 0.8, dq * rg.randf_range(1.0, 4.5) + Vector3(-sin(tq), 0, cos(tq)) * 5.0 * sg + Vector3(0, rg.randf_range(0.3, 2.2), 0), rg.randf_range(0.25, 0.55), 0.10, (col if q4 % 2 == 0 else ech).lightened(0.3), 4.0)
		if u < 0.5 and rg.randf() < 0.6:
			var th := a0 + arc * minf(1.0, head) * sg
			spark(c + Vector3(cos(th), 0, sin(th)) * r * 0.9, Vector3(-sin(th), 0.3, cos(th)) * 4.0 * sg, 0.25, 0.07, col.lightened(0.4))

func _sw(x: float, head: float, full: bool) -> float:
	var tail := 0.62 if not full else 0.8
	if x > head:
		return 0.0
	return clampf(1.0 - (head - x) / tail, 0.0, 1.0) * (1.0 if full else smoothstep(0.0, 0.12, x) * smoothstep(1.0, 0.90, x))
