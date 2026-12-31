extends RefCounted
## 悪魔の馬車（悪夢の馬2頭・棺の車・骨の車輪・炎）と、主のもとへ運ぶ場面
## 村に置くときも、空を駆ける場面も、同じ3Dモデルを使う。前は +Z
const A4 := preload("res://art4.gd")
const FLAME_SH := "
shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D fl : source_color, filter_linear_mipmap;
uniform float ph = 0.0; uniform float hot = 1.0; uniform vec3 tint : source_color = vec3(1.0);
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz; vec3 up = MODEL_MATRIX[1].xyz; float h = length(up); up /= max(h, 0.0001); float w = length(MODEL_MATRIX[0].xyz);
	vec3 tc = PROJECTION_MATRIX[3][3] > 0.5 ? INV_VIEW_MATRIX[2].xyz : normalize(INV_VIEW_MATRIX[3].xyz - c);
	vec3 r = cross(up, tc); float k = length(r); r = k > 0.05 ? r / k : INV_VIEW_MATRIX[0].xyz;
	up = normalize(mix(up, INV_VIEW_MATRIX[1].xyz, smoothstep(0.55, 0.1, k) * 0.8));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(c + r * VERTEX.x * w + up * VERTEX.y * h + tc * 0.06, 1.0)).xyz;
}
void fragment() {
	float f = mod(TIME * 23.0 + ph * 31.0, 31.0); float i0 = floor(f); vec2 u = clamp(UV, 0.01, 0.99);
	vec4 c = mix(texture(fl, (u + vec2(mod(i0, 8.0), floor(i0 / 8.0))) / vec2(8.0, 4.0)), texture(fl, (u + vec2(mod(i0 + 1.0, 8.0), floor((i0 + 1.0) / 8.0))) / vec2(8.0, 4.0)), f - i0);
	float e = smoothstep(1.0, 0.80, UV.y) * smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x) * smoothstep(0.0, 0.08, UV.y);
	vec3 k = c.rgb * c.a * e; ALBEDO = k * vec3(1.0, 0.72, 0.5) * hot * tint;
}
"
const PUFF_SH := "
shader_type spatial; render_mode unshaded, %s, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void vertex() { mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); float s = length(MODEL_MATRIX[0].xyz); mv = mv * mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), vec4(0.0, 0.0, 0.0, 1.0)); MODELVIEW_MATRIX = mv; }
void fragment() { vec2 q = UV - 0.5; float d = length(q) * 2.0; float n = texture(noise, q * 0.55 + COLOR.rg * 0.37 + vec2(TIME * 0.12, TIME * 0.3)).r * 0.65 + texture(noise, q * 1.3 - vec2(0.0, TIME * 0.5)).r * 0.35;
	float a = smoothstep(1.0, 0.15, d + (0.5 - n) * 1.5) * COLOR.a; %s }
"
static var _fsh: Shader
static var _fm: Array = []
static var _quad: QuadMesh
static var _noise: NoiseTexture2D
static var _pm := {}

static func noise() -> Texture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.022
		n.fractal_octaves = 5
		_noise = NoiseTexture2D.new()
		_noise.noise = n
		_noise.seamless = true
		_noise.width = 256
		_noise.height = 256
	return _noise

static func flame_mat(i: int) -> ShaderMaterial:
	if _fm.is_empty():
		_fsh = Shader.new()
		_fsh.code = FLAME_SH
		for k in 7:
			var m := ShaderMaterial.new()
			m.shader = _fsh
			m.set_shader_parameter("fl", load("res://assets/hud/fx_flame.webp"))
			m.set_shader_parameter("ph", float(k) * 0.143)
			m.set_shader_parameter("hot", 0.78)
			_fm.append(m)
	return _fm[i % 7]

static func puff_mat(fire: bool) -> ShaderMaterial:
	if not _pm.has(fire):
		var sh := Shader.new()
		sh.code = PUFF_SH % (["blend_add", "ALBEDO = COLOR.rgb * a * 1.1;"] if fire else ["blend_mix", "ALBEDO = COLOR.rgb; ALPHA = a;"])
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("noise", noise())
		_pm[fire] = m
	return _pm[fire]

static func quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.center_offset = Vector3(0, 0.36, 0)
	return _quad

## 火の粉・煙・吐く火
static func puffs(par: Node3D, fire: bool, n: int, life: float, vel: Vector2, dir: Vector3, spread: float, sz: Vector2, c: Array) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vel.x
	p.initial_velocity_max = vel.y
	p.gravity = Vector3(0, 0.9 if fire else 0.4, 0)
	p.scale_amount_min = sz.x
	p.scale_amount_max = sz.y
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.25))
	cv.add_point(Vector2(0.35, 0.8))
	cv.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = cv
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.5, 1.0])
	g.colors = PackedColorArray(c)
	p.color_ramp = g
	var q := QuadMesh.new()
	q.material = puff_mat(fire)
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(p)
	return p

var root := Node3D.new()
var horses: Array = []
var wheels: Array = []        # [Node3D, 半径]
var fl: Array = []            # [炎, 太さ, 高さ, 後ろへ流れる量, 位相]
var breath: Array = []
var trail: Array = []
var lamp: OmniLight3D
var t := 0.0
var spd := 0.0                # 0=止まっている 1=駆けている
var ev: Array = []            # この瞬間に鳴らす音（hfire 火を吐く・snort 鼻息・hoof ひづめ）
var pu := [0.0, 0.0]
var roar := 0.0               # この間は火を吐き続ける
const WH := [[1.02, 0.56, 1.15, 0.58], [1.08, 0.86, -1.02, 0.89]]

var fk := 1.0                 # 炎の大きさ
func _init(par: Node3D, light: bool = false, fire: float = 1.0) -> void:
	fk = fire
	par.add_child(root)
	var c := A4.prop("hellcoach")
	if c == null:
		return
	root.add_child(c)
	A4.mat("hellcoach").set_shader_parameter("em", 1.3)
	for q in ["hellcoach", "hellwheel"]:
		A4.mat(q).set_shader_parameter("orbc", Color(1.0, 0.68, 0.45))
	A4.mat("hellwheel").set_shader_parameter("em", 1.2)
	for w in WH:
		for s in [1.0, -1.0]:
			var n := A4.prop("hellwheel")
			n.position = Vector3(s * w[0], w[1], w[2])
			n.scale = Vector3.ONE * w[3]
			root.add_child(n)
			wheels.append([n, w[3]])
			_flame(root, Vector3(s * w[0], w[1] * 0.35, w[2]), 0.55, 0.9, 1.6)
	for s in [1.0, -1.0]:
		var r := A4.rig("nightmare", 1.18)
		r["root"].position = Vector3(s * 0.62, 0.0, 3.25)
		root.add_child(r["root"])
		(r["mat"] as ShaderMaterial).set_shader_parameter("em", 1.35)
		(r["mat"] as ShaderMaterial).set_shader_parameter("orbc", Color(1.0, 0.68, 0.45))
		r["var"] = 0.96 if s > 0.0 else 1.05
		horses.append(r)
		var sk: Skeleton3D = r["root"].find_child("Skeleton3D", true, false)
		if sk == null:
			continue
		for q in [["neck", 0.02, 0.50, 0.75, 1.0], ["neck", 0.24, 0.52, 0.85, 1.0], ["neck", 0.46, 0.50, 0.85, 1.0], ["head", 0.02, 0.44, 0.70, 1.0], ["chest", 0.34, 0.44, 0.55, 1.0], ["tail1", 0.16, 0.36, 0.55, 1.2], ["tail2", 0.14, 0.44, 0.75, 1.4], ["tail3", 0.14, 0.42, 0.80, 1.6],
				["fp_L", 0.10, 0.26, 0.36, 1.3], ["fp_R", 0.10, 0.26, 0.36, 1.3], ["hp_L", 0.44, 0.26, 0.36, 1.3], ["hp_R", 0.44, 0.26, 0.36, 1.3]]:
			var b := _bone(sk, q[0])
			if b != null:
				_flame(b, Vector3(0, q[1], -0.10 if q[0] == "neck" or q[0] == "head" else 0.0), q[2], q[3], q[4])
		var hb := _bone(sk, "jaw")
		if hb != null:
			var mo := Node3D.new()
			mo.position = Vector3(0, 0.40, 0)
			hb.add_child(mo)
			var br := puffs(mo, true, 34, 0.62, Vector2(2.6, 4.6), Vector3(0, -0.12, 1), 11.0, Vector2(0.35, 0.80), [Color(1, 0.92, 0.6, 0.0), Color(1, 0.72, 0.28, 0.9), Color(1, 0.26, 0.05, 0.55), Color(0.25, 0.03, 0.0, 0.0)])
			br.emitting = false
			breath.append(br)
			var sm := puffs(mo, false, 10, 1.6, Vector2(0.4, 0.9), Vector3(0, 0.5, 1), 25.0, Vector2(0.25, 0.6), [Color(0.10, 0.08, 0.08, 0.0), Color(0.10, 0.08, 0.08, 0.35), Color(0.06, 0.05, 0.05, 0.22), Color(0.03, 0.03, 0.03, 0.0)])
			sm.preprocess = 1.0
			trail.append(sm)
	if light:
		lamp = OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.42, 0.14)
		lamp.omni_range = 9.0
		lamp.light_energy = 3.0
		lamp.position = Vector3(0, 2.4, 2.2)
		root.add_child(lamp)

func _bone(sk: Skeleton3D, nm: String) -> BoneAttachment3D:
	if sk.find_bone(nm) < 0:
		return null
	for c in sk.get_children():
		if c is BoneAttachment3D and c.bone_name == nm:
			return c
	var b := BoneAttachment3D.new()
	sk.add_child(b)
	b.bone_name = nm
	return b

func _flame(par: Node3D, at: Vector3, w: float, h: float, back: float) -> void:
	var a := Node3D.new()
	a.position = at
	par.add_child(a)
	var q := MeshInstance3D.new()
	q.mesh = quad()
	q.material_override = flame_mat(fl.size() * 3)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.extra_cull_margin = 2.0
	q.top_level = true
	a.add_child(q)
	fl.append([q, w * 1.9, h * 1.5, back, float(fl.size()) * 1.7, a])

func tick(dt: float, run: float) -> void:
	if horses.is_empty():
		return
	t += dt
	spd = move_toward(spd, run, dt * 2.2)
	roar = maxf(0.0, roar - dt)
	ev.clear()
	var sc: float = root.global_transform.basis.get_scale().x
	var back: Vector3 = -root.global_transform.basis.z.normalized()
	for i in horses.size():
		var r: Dictionary = horses[i]
		var ap: AnimationPlayer = r["anim"]
		var want := "walk" if spd > 0.25 else "idle"
		if r["cur"] != want:
			r["cur"] = want
			ap.play(want, 0.25)
			if want == "walk":
				ap.seek(0.12 * float(i), true)
		ap.speed_scale = (0.55 + 0.75 * spd) if want == "walk" else float(r["var"])
		ap.advance(dt)
		if i < breath.size():
			var u: float = ap.current_animation_position / maxf(0.01, ap.current_animation_length)
			var u0: float = pu[i]
			pu[i] = u
			if want == "idle":
				if u0 < 0.17 and u >= 0.17:
					ev.append("hfire" if (int(t / 3.0) + i) % 2 == 0 else "snort")
				if fmod(u * 6.0, 1.0) < fmod(u0 * 6.0, 1.0) and u > 0.60 and u < 0.92 and i == 0:
					ev.append("hoof")
			breath[i].emitting = roar > 0.0 or (want == "idle" and u > 0.17 and u < 0.42) or (want == "walk" and fmod(t + float(i) * 0.8, 1.7) < 0.5)
	for w in wheels:
		(w[0] as Node3D).rotation.x += dt * spd * 9.0 / float(w[1])
	for f in fl:
		var q: MeshInstance3D = f[0]
		var n := 1.0 + 0.16 * sin(t * 9.0 + float(f[4])) + 0.10 * sin(t * 15.7 + float(f[4]) * 2.3)
		var up := (Vector3.UP * (1.0 - 0.72 * spd) + back * (0.22 + float(f[3]) * spd) + Vector3(sin(t * 5.0 + float(f[4])), 0, cos(t * 4.3 + float(f[4]))) * 0.10).normalized()
		var x := up.cross(Vector3(0.31, 0.0, 0.95)).normalized()
		var hh: float = float(f[2]) * n * (1.0 + 0.7 * spd) * sc * fk
		q.global_transform = Transform3D(Basis(x * float(f[1]) * sc * (0.3 + 0.7 * fk), up * hh, x.cross(up)), (f[5] as Node3D).global_position)
	if lamp != null:
		lamp.light_energy = 3.0 + 0.7 * sin(t * 13.0) * sin(t * 4.1) + (1.6 if not breath.is_empty() and breath[0].emitting else 0.0)

func fire_on() -> bool:
	return not breath.is_empty() and (breath[0].emitting or breath[1].emitting)

func free_all() -> void:
	if is_instance_valid(root):
		root.queue_free()
	horses.clear()
	fl.clear()
	wheels.clear()
	breath.clear()

# ================================================= 主のもとへ運ぶ場面（別の小さな3Dの世界に描き、画面いっぱいに映す）
const SKY_SH := "
shader_type spatial; render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float bolt = 0.0; uniform float hell = 0.0; uniform vec3 moon = vec3(0.0, 0.3, 1.0); uniform float sc = 0.0;
varying vec3 d;
void vertex() { d = VERTEX; }
void fragment() {
	vec3 v = normalize(d); float h = v.y;
	vec3 c = mix(vec3(0.050, 0.016, 0.020), vec3(0.006, 0.007, 0.018), smoothstep(-0.05, 0.45, h)); c = mix(c, vec3(0.34, 0.060, 0.012) * (1.0 - smoothstep(-0.10, 0.30, h)) + c * 0.6, hell);
	float m = dot(v, normalize(moon)); vec2 q = vec2(v.x, v.y) / max(0.25, abs(v.z)) ;
	float cr = texture(noise, v.xy * 2.1 + v.z).r; float disc = smoothstep(0.9836, 0.9846, m); vec3 mc = mix(vec3(0.62, 0.17, 0.08), vec3(0.24, 0.045, 0.030), smoothstep(0.35, 0.65, cr));
	c += vec3(0.40, 0.080, 0.040) * pow(max(m, 0.0), 60.0) * 0.45; c = mix(c, mc * 1.15, disc);
	vec2 u = vec2(atan(v.x, v.z) * 0.95, h * 2.1); float n = texture(noise, u * vec2(0.55, 0.9) + vec2(sc * 0.012, 0.0)).r * 0.6 + texture(noise, u * vec2(1.4, 2.4) + vec2(sc * 0.03, 0.1)).r * 0.4;
	float cl = smoothstep(0.42, 0.72, n) * smoothstep(0.95, 0.1, h); float ed = smoothstep(0.42, 0.55, n) * (1.0 - smoothstep(0.55, 0.75, n));
	c = mix(c, vec3(0.013, 0.012, 0.020) + vec3(0.10, 0.018, 0.006) * hell, cl * 0.9); c += vec3(0.34, 0.085, 0.050) * ed * (pow(max(m, 0.0), 22.0) * 0.75 + 0.022);
	c += vec3(0.55, 0.62, 0.95) * bolt * (0.25 + cl * n) * smoothstep(-0.3, 0.3, h);
	float st = step(0.9975, fract(sin(dot(floor(v * 190.0), vec3(12.9, 78.2, 37.7))) * 43758.5)); c += st * 0.35 * (1.0 - cl) * smoothstep(0.1, 0.4, h) * (1.0 - disc);
	ALBEDO = c;
}
"
const LAND_SH := "
shader_type spatial; render_mode diffuse_lambert, specular_disabled;
uniform sampler2D ta : source_color, repeat_enable, filter_linear_mipmap_anisotropic; uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float sc = 0.0; uniform float lava = 0.0; uniform float road = 1.0; varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() { vec2 u = w.xz - vec2(0.0, sc); float n = texture(noise, u * 0.021).r; float n2 = texture(noise, u * 0.11).r;
	vec3 a = texture(ta, u * 0.17).rgb; float r = smoothstep(3.6, 2.6, abs(w.x) + (n2 - 0.5) * 1.6) * road; vec3 g = mix(vec3(0.030, 0.026, 0.028), vec3(0.062, 0.050, 0.044), n2) * (0.6 + n);
	float v = abs(n - 0.5) * 2.0; float k = smoothstep(0.10, 0.02, v + (n2 - 0.5) * 0.10) * lava; ALBEDO = mix(g, a * 0.55, r) * (1.0 - k); ROUGHNESS = 1.0; EMISSION = vec3(1.0, 0.26, 0.03) * k * (0.7 + n2) * 1.6 + vec3(0.13, 0.016, 0.0) * smoothstep(0.26, 0.0, v) * lava * 0.5; }
"
const CLOUD_SH := "
shader_type spatial; render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap; uniform float sc = 0.0; uniform float al = 1.0; uniform float sd = 0.0; uniform float bolt = 0.0; varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() { vec2 u = w.xz - vec2(0.0, sc); float n = texture(noise, u * 0.012 + sd).r * 0.62 + texture(noise, u * 0.047 - sd).r * 0.38; float a = smoothstep(0.40, 0.66, n);
	float f = smoothstep(95.0, 30.0, length(w.xz)); vec3 c = mix(vec3(0.045, 0.026, 0.034), vec3(0.085, 0.045, 0.052), smoothstep(0.5, 0.75, n)); c += vec3(0.5, 0.17, 0.05) * smoothstep(9.0, 0.0, length(w.xz * vec2(1.0, 0.6))) * n; ALBEDO = c + vec3(0.3, 0.33, 0.5) * bolt * n; ALPHA = a * f * al; }
"
const DUR := 8.4
const ARRIVE := 5.7            # ここで主の近くへ移す（見えない所で）
class Show:
	var H                      # このスクリプト
	var m                      # main
	var sub: SubViewport
	var world: Node3D
	var ride
	var cam: Camera3D
	var sky: ShaderMaterial
	var land: ShaderMaterial
	var clouds: Array = []
	var sets: Array = []       # 場面ごとの置き物
	var sun: DirectionalLight3D
	var env: Environment
	var gate: Node3D
	var swirl: MeshInstance3D
	var bolt := 0.0
	var shot := -1
	var t := 0.0
	var gal := 0.0
	var said := {}

	func _init(h, main) -> void:
		H = h
		m = main
		sub = SubViewport.new()
		sub.own_world_3d = true
		sub.msaa_3d = Viewport.MSAA_2X
		var vs: Vector2 = main.get_viewport().get_visible_rect().size
		var k := minf(1.0, (1100.0 if main.tab_on() else 1600.0) / vs.x)
		sub.size = Vector2i(vs * k)
		sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		main.add_child(sub)
		world = Node3D.new()
		sub.add_child(world)
		env = Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.02, 0.01, 0.015)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.34, 0.36, 0.56)
		env.ambient_light_energy = 0.62
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.fog_enabled = true
		env.fog_light_color = Color(0.13, 0.045, 0.035)
		env.fog_density = 0.014
		var we := WorldEnvironment.new()
		we.environment = env
		world.add_child(we)
		sun = DirectionalLight3D.new()
		sun.light_color = Color(0.86, 0.78, 0.98)
		sun.light_energy = 1.5
		sun.shadow_enabled = not OS.has_feature("mobile")
		sun.directional_shadow_max_distance = 40.0
		world.add_child(sun)
		cam = Camera3D.new()
		cam.far = 400.0
		cam.near = 0.1
		world.add_child(cam)
		cam.current = true
		var sp := SphereMesh.new()
		sp.radius = 300.0
		sp.height = 600.0
		var dome := MeshInstance3D.new()
		dome.mesh = sp
		sky = _sm(H.SKY_SH)
		sky.render_priority = -128      # 空は炎より先に描く
		dome.material_override = sky
		dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(dome)
		dome.top_level = true
		var pm := PlaneMesh.new()
		pm.size = Vector2(300, 300)
		pm.subdivide_width = 4
		pm.subdivide_depth = 4
		var g := MeshInstance3D.new()
		g.mesh = pm
		land = _sm(H.LAND_SH)
		land.set_shader_parameter("ta", load("res://assets/m4/t_cobble_a.webp"))
		g.material_override = land
		world.add_child(g)
		clouds.append(g)
		for i in 3:
			var c := MeshInstance3D.new()
			c.mesh = pm
			var cm := _sm(H.CLOUD_SH)
			cm.render_priority = -60 + i
			cm.set_shader_parameter("sd", 0.31 * float(i))
			c.material_override = cm
			c.position.y = [-7.0, -4.2, -2.2][i]
			world.add_child(c)
			clouds.append(c)
		ride = H.new(world, true)
		_road()
		_hell()
		_shot(0)

	func _sm(code: String) -> ShaderMaterial:
		var s := Shader.new()
		s.code = code
		var q := ShaderMaterial.new()
		q.shader = s
		q.set_shader_parameter("noise", H.noise())
		return q

	func _put(par: Node3D, nm: String, p: Vector3, yaw: float, s: float) -> Node3D:
		var n: Node3D = H.A4.prop(nm)
		if n == null:
			return null
		n.position = p
		n.rotation.y = yaw
		n.scale = Vector3.ONE * s
		par.add_child(n)
		return n

	func _road() -> void:
		var r := Node3D.new()
		world.add_child(r)
		sets.append(r)
		var rg := RandomNumberGenerator.new()
		rg.seed = 5
		for i in 15:
			for s in [1.0, -1.0]:
				var z := -26.0 + float(i) * 4.6 + rg.randf() * 1.6
				_put(r, "tree%d" % (rg.randi() % 6), Vector3(s * (7.5 + rg.randf() * 7.0), 0, z), rg.randf() * TAU, 1.1 + rg.randf() * 0.6)
				if i % 2 == 0:
					_put(r, "grave%d" % (rg.randi() % 4), Vector3(s * (4.9 + rg.randf() * 1.2), 0, z + 2.0), 0.3 * rg.randf_range(-1, 1), 1.1)
				if i % 5 == 1:
					_put(r, "lamp", Vector3(s * 4.2, 0, z), 0.0 if s < 0.0 else PI, 1.15)
		_put(r, "gibbet", Vector3(-5.2, 0, 7.0), 0.4, 1.2)
		_put(r, "church", Vector3(9.0, 0, -22.0), -0.3, 1.5)
		_put(r, "tower", Vector3(-13.0, 0, -15.0), 0.3, 1.4)

	func _hell() -> void:
		var r := Node3D.new()
		world.add_child(r)
		sets.append(r)
		var rg := RandomNumberGenerator.new()
		rg.seed = 9
		for i in 26:
			var s := 1.0 if i % 2 == 0 else -1.0
			var z := -8.0 + float(i) * 4.6
			var nm: String = ["ribs", "stalag", "boulder", "tree4", "stalag", "tree2"][i % 6]
			_put(r, nm, Vector3(s * (8.0 + rg.randf() * 14.0), -0.2, z), rg.randf() * TAU, 2.2 + rg.randf() * 2.2)
			if i % 4 < 2:
				var f := Node3D.new()
				f.position = Vector3(s * (5.5 + rg.randf() * 6.0), 0.0, z + 1.5)
				r.add_child(f)
				var q := MeshInstance3D.new()
				q.mesh = H.quad()
				q.material_override = H.flame_mat(i)
				q.scale = Vector3(4.5, 6.0 + rg.randf() * 4.0, 1.0)
				q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				f.add_child(q)
		gate = _put(r, "portal", Vector3(0, -0.6, 92.0), 0.0, 6.2)
		swirl = MeshInstance3D.new()
		swirl.mesh = QuadMesh.new()
		swirl.position = Vector3(0, 8.6, 92.4)
		swirl.scale = Vector3(17, 17, 1)
		swirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sw := _sm("shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled; uniform sampler2D noise : repeat_enable, filter_linear_mipmap; void fragment() { vec2 q = UV - 0.5; float r = length(q) * 2.0; float a = atan(q.y, q.x); float n = texture(noise, vec2(a / 6.2832 * 2.0 + r * 0.9 - TIME * 0.18, r * 0.7 - TIME * 0.35)).r; float k = smoothstep(1.0, 0.55, r); ALBEDO = mix(vec3(1.0, 0.20, 0.03), vec3(1.0, 0.75, 0.35), smoothstep(0.55, 0.0, r)) * k * (smoothstep(0.35, 0.75, n) * 1.3 + smoothstep(0.6, 0.0, r) * 0.9); }")
		swirl.material_override = sw
		r.add_child(swirl)

	func _shot(i: int) -> void:
		shot = i
		sets[0].visible = i == 0
		sets[1].visible = i == 2
		clouds[0].visible = i != 1
		for k in 3:
			clouds[k + 1].visible = i == 1 or (i == 2 and k == 0)
		sky.set_shader_parameter("hell", [0.0, 0.0, 1.0][i])
		land.set_shader_parameter("lava", 1.0 if i == 2 else 0.0)
		land.set_shader_parameter("road", 1.0 if i == 0 else 0.0)
		env.fog_density = [0.016, 0.003, 0.011][i]
		env.fog_light_color = [Color(0.035, 0.022, 0.032), Color(0.03, 0.02, 0.03), Color(0.20, 0.045, 0.018)][i]
		sun.rotation_degrees = [Vector3(-32, 150, 0), Vector3(-22, 118, 0), Vector3(-38, 20, 0)][i]
		sky.set_shader_parameter("moon", [Vector3(-0.28, 0.30, -1.0), Vector3(-1.0, 0.20, 0.22), Vector3(0.6, 0.5, 1.0)][i])
		ride.root.rotation = Vector3.ZERO
		ride.t += 0.3

	func _once(k: String, at: float) -> bool:
		if t < at or said.has(k):
			return false
		said[k] = true
		return true

	func _s(nm: String, db: float = 0.0, pt: float = 1.0) -> void:
		if m.snd != null:
			m.snd.play(nm, db, pt)

	func tick(dt: float) -> void:
		t += dt
		bolt = maxf(0.0, bolt - dt * 3.4)
		var want := 0 if t < 2.7 else (1 if t < H.ARRIVE else 2)
		if want != shot:
			_shot(want)
		# 音
		if _once("snort", 0.05): _s("snort", 2.0, 0.85)
		if _once("chain", 0.25): _s("chain", 2.0, 0.8)
		if _once("fire", 0.55):
			_s("hfire", 3.0)
			ride.roar = 0.9
		if _once("neigh", 1.05): _s("neigh", 4.0, 0.92)
		if _once("wheel", 1.5): _s("wheel", 0.0, 0.8)
		if _once("wind", 2.7): _s("wind", 5.0, 0.7)
		if _once("b1", 3.35):
			bolt = 1.0
			_s("thunder", 3.0, 0.7)
		if _once("n2", 3.9):
			_s("neigh", 3.0, 0.8)
			ride.roar = 1.0
			_s("hfire", 2.0, 0.85)
		if _once("b2", 4.9):
			bolt = 0.8
			_s("thunder", 1.0, 0.85)
		if _once("rum", 5.7): _s("rumble", 4.0)
		if _once("n3", 6.5):
			_s("neigh", 5.0, 0.72)
			ride.roar = 1.6
			_s("hfire", 4.0, 0.8)
		if _once("boom", 7.55): _s("explode", 0.0, 0.6)
		var run := 0.0 if t < 1.35 else 1.0
		if run > 0.0:
			gal -= dt
			if gal <= 0.0:
				gal = 0.42
				_s("hgal", 1.0 if shot != 1 else -4.0, 0.92)
		var rt: Node3D = ride.root
		var sc := 0.0
		match shot:
			0:
				var u := maxf(0.0, t - 1.35)
				rt.position = Vector3(0, 1.1 * maxf(0.0, u - 0.65) ** 2 * 2.2, -4.5 + 5.2 * u * u + 1.0 * u)
				rt.rotation.x = -0.32 * smoothstep(0.55, 1.2, u)
				var k := smoothstep(0.0, 1.5, t)
				cam.fov = lerpf(46.0, 60.0, smoothstep(1.4, 2.6, t))
				cam.position = Vector3(lerpf(4.7, 3.1, k), lerpf(1.7, 0.75, k), lerpf(6.2, 4.6, k))
				cam.look_at(Vector3(0.1, lerpf(1.9, 1.75, k), lerpf(-1.4, -0.6, k)).lerp(rt.position + Vector3(0, 1.9, 2.4), smoothstep(1.45, 2.0, t)))
			1:
				var u: float = (t - 2.7) / (H.ARRIVE - 2.7)
				sc = t * 26.0
				rt.position = Vector3(0, 0.35 * sin(t * 2.1), 0.5 * sin(t * 1.3))
				rt.rotation = Vector3(-0.05 + 0.05 * sin(t * 2.1 + 1.2), 0, 0.045 * sin(t * 1.7))
				var a := lerpf(1.02, 2.12, u * u * (3.0 - 2.0 * u))       # 斜め前から横を通って、少し後ろへ
				var d := lerpf(8.6, 10.6, smoothstep(0.0, 0.6, u))
				cam.fov = 48.0
				cam.position = Vector3(sin(a) * d, lerpf(0.7, 2.7, u), cos(a) * d + 1.4)
				cam.look_at(rt.position + Vector3(0, 1.75, 1.25))
			2:
				var u: float = (t - H.ARRIVE) / (H.DUR - H.ARRIVE)
				var z := lerpf(-6.0, 87.0, u * u * 0.55 + u * 0.45)
				rt.position = Vector3(1.6 * sin(u * 4.4) * (1.0 - u), lerpf(13.0, 4.2, smoothstep(0.0, 0.85, u)), z)
				rt.rotation = Vector3(0.20 * (1.0 - smoothstep(0.55, 1.0, u)), 0, 0.10 * cos(u * 4.4))
				cam.fov = lerpf(56.0, 76.0, u)
				cam.position = rt.position + Vector3(lerpf(4.6, 0.6, smoothstep(0.0, 0.7, u)), lerpf(4.4, 3.9, u), lerpf(-9.0, -7.4, u))
				cam.look_at(rt.position + Vector3(0, 1.6, 7.0))
		cam.position += Vector3(sin(t * 31.0), cos(t * 27.0), 0) * (0.012 if run > 0.0 else 0.0)
		cam.get_child(0).global_position = cam.global_position
		sky.set_shader_parameter("bolt", bolt)
		sky.set_shader_parameter("sc", t * (2.0 if shot != 1 else 9.0))
		env.ambient_light_energy = 0.62 + bolt * 1.6
		for c in clouds:
			c.material_override.set_shader_parameter("sc", sc)
			if c != clouds[0]:
				c.material_override.set_shader_parameter("bolt", bolt)
		ride.tick(dt, run)

	## 明るさ：つなぎ目は暗く、最後は火の中へ
	func fade() -> Color:
		var a := maxf(1.0 - t / 0.35, 0.0)
		for c: float in [2.7, H.ARRIVE]:
			a = maxf(a, 1.0 - absf(t - c) / 0.16)
		if t > H.DUR - 0.95:
			var k := smoothstep(H.DUR - 0.95, H.DUR - 0.45, t)
			return Color(1.0, 0.45, 0.14).lerp(Color(0.05, 0.0, 0.0), smoothstep(H.DUR - 0.6, H.DUR - 0.2, t)) * Color(1, 1, 1, k)
		return Color(0, 0, 0, clampf(a, 0.0, 1.0))

	func done() -> void:
		sub.queue_free()
