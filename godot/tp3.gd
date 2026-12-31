extends RefCounted
## 完全3D：主人公の背中ごしに見る、自由に回せるカメラ。空・遠くの霞・天井・照準。
## 敵・地形・遊びの中身は、見下ろし（最高画質）とまったく同じものを使う。
var v                              # view25
var m                              # main
var yaw := -PI * 0.75              # 見ている向き（世界の角度）
var pit := 16.0                    # 見下ろす角度（度）。マイナスは見上げ
var dist := 5.4                    # 主人公までの距離。いちばん寄ると一人称
var cur := 5.4
var idle := 9.0                    # 最後に視点を動かしてからの秒数
var cap := false                   # マウスで見回し中
var sky_mat: ShaderMaterial
var sky: Sky
var far: MeshInstance3D
var cpos := Vector3.ZERO
const FOV := 64.0
const SEE := 34.0                  # 敵や物を描く距離

const SKY_SH := "
shader_type sky;
uniform vec3 top : source_color = vec3(0.01, 0.015, 0.04);
uniform vec3 hor : source_color = vec3(0.05, 0.07, 0.11);
uniform vec3 moonc : source_color = vec3(0.8, 0.86, 1.0);
uniform vec3 md = vec3(0.4, 0.5, -0.6);
uniform float stars = 1.0;
uniform float cloud = 0.6;
uniform float moon = 1.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
float h13(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
void sky() {
	vec3 d = normalize(EYEDIR); float y = max(d.y, 0.0);
	vec3 c = mix(hor, top, pow(smoothstep(0.0, 0.62, y), 0.62));
	if (d.y > 0.0) {
		vec3 q = floor(d * 210.0); float s = h13(q); vec3 f = fract(d * 210.0) - 0.5;
		float tw = 0.7 + 0.3 * sin(TIME * (1.0 + 3.0 * fract(s * 91.0)) + s * 40.0);
		c += vec3(0.8, 0.88, 1.0) * step(0.9965, s) * smoothstep(0.42, 0.05, length(f)) * stars * tw * smoothstep(0.03, 0.3, y);
		float a = acos(clamp(dot(d, normalize(md)), -1.0, 1.0));
		float cr = texture(noise, d.xy * 1.9 + 0.3).r;
		c += moonc * moon * (smoothstep(0.052, 0.049, a) * (0.62 + 0.6 * cr) + 0.20 * exp(-a * 9.0) + 0.07 * exp(-a * 2.6));
		vec2 u = d.xz / (d.y + 0.16) * 0.16;
		float n = texture(noise, u + TIME * vec2(0.0022, 0.0013)).r * 0.62 + texture(noise, u * 2.7 - TIME * vec2(0.0031, 0.0009)).r * 0.38;
		float k = smoothstep(0.44, 0.74, n) * cloud * smoothstep(0.0, 0.16, y);
		vec3 cc = mix(hor * 0.75, hor * 1.5 + moonc * moon * 0.30 * exp(-a * 2.2), smoothstep(0.75, 0.45, n));
		c = mix(c, cc, k);
	}
	COLOR = c;
}
"

func _init(vw) -> void:
	v = vw
	m = vw.main

func fwd() -> Vector2:
	return Vector2.from_angle(yaw)

## 画面の向き（上=奥）を世界の向きに直す
func dir(s: Vector2) -> Vector2:
	return (Vector2.from_angle(yaw) * -s.y + Vector2.from_angle(yaw + PI * 0.5) * s.x)

func enter() -> void:
	var d: Vector2 = m.last_dir if m.last_dir.length() > 0.1 else Vector2(-1, -1)
	yaw = d.angle()
	pit = 16.0
	idle = 9.0
	cur = dist
	v.sun.directional_shadow_max_distance = 26.0
	v.cam3.near = 0.08
	v.sub.mesh_lod_threshold = 22.0 if OS.has_feature("mobile") else 12.0      # 遠くの物は粗い形にして軽くする
	v.cam3.far = 120.0
	m.cam.zoom = Vector2(1.3, 1.3)
	if sky == null:
		var sh := Shader.new()
		sh.code = SKY_SH
		sky_mat = ShaderMaterial.new()
		sky_mat.shader = sh
		sky_mat.set_shader_parameter("noise", v.noise_tex)
		sky = Sky.new()
		sky.sky_material = sky_mat
		sky.process_mode = Sky.PROCESS_MODE_REALTIME
		sky.radiance_size = Sky.RADIANCE_SIZE_256
		far = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(260, 260)
		far.mesh = pm
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(0.035, 0.040, 0.034)
		fm.roughness = 1.0
		far.material_override = fm
		v.root.add_child(far)

func leave() -> void:
	mouse(false)
	v.cyaw = 0.0
	v.cpitch = 52.0
	v.cam3.near = 1.0
	v.sub.mesh_lod_threshold = 1.0
	v.cam3.h_offset = 0.0
	v.env.background_mode = Environment.BG_COLOR
	v.env.fog_enabled = false
	if far != null:
		far.visible = false

func mouse(on: bool) -> void:
	if on == cap:
		return
	cap = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
	if not on and rot_p != Vector2.ZERO:
		m.get_viewport().warp_mouse(rot_p)      # 押し始めた場所へカーソルを戻す

## 右ボタンを押している間だけ、マウスで向きを変える
var rot := false
var rot_ms := 0
var rot_mv := 0.0
var rot_p := Vector2.ZERO
func rot_begin(p: Vector2) -> void:
	rot = true
	rot_ms = Time.get_ticks_msec()
	rot_mv = 0.0
	rot_p = p

## 終える。向きを変えずにすぐ離していたら true（技を使う）
func rot_end() -> bool:
	rot = false
	mouse(false)
	return rot_mv < 8.0 and Time.get_ticks_msec() - rot_ms < 260

func tick() -> void:
	if rot and (not v.tp or m.touch_mode or m.shared_ui() or m._ui_blocks() or not m.get_window().has_focus() or (m.cloud != null and m.cloud.is_open()) or not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		rot = false
	if not rot:
		mouse(false)

func turn(d: Vector2, k: float) -> void:
	var s: float = float(m.gs.get("look", 1.0)) * k * clampf(cur / 4.0, 0.7, 1.0)
	yaw = wrapf(yaw + d.x * s, -PI, PI)
	pit = clampf(pit + rad_to_deg(d.y * s) * (-1.0 if bool(m.gs.get("looki", false)) else 1.0), -38.0, 78.0)
	idle = 0.0

func zoom(k: float) -> void:
	dist = clampf(dist * k, 0.9, 11.0)

func fp() -> bool:
	return cur < 1.15

## カメラが入れない所か（壁の中・地面の下・天井の上）
func solid(p: Vector3) -> bool:
	var g: float = m.terr.ground(Vector2(p.x, p.z)) if m.mode == "" else 0.0
	if p.y < g + 0.22:
		return true
	var x := int(floor(p.x))
	var y := int(floor(p.z))
	if x < 0 or y < 0 or x >= m.MW or y >= m.MH:
		return false
	var c: bool = m.map[y * m.MW + x] != 1
	if v.ceil_h > 0.0:
		return p.y > v.ceil_h - 0.25 or (c and not _open(y * m.MW + x))
	return c and p.y < 3.4 and m.mode == "" and Rect2(m.vrect).has_point(Vector2(p.x, p.z)) and not m.fence_set.has(Vector2i(x, y))

func _open(i: int) -> bool:
	return m.mode == "" and m.terr.any and m.terr.see(i)

func update(dt: float) -> void:
	idle += dt
	# オートや指の操作で歩いている間は、カメラがゆっくり背中側へ回り込む
	if m.moving and idle > 1.2 and (m.auto_mode > 0 or m.touch_mode):
		var w: float = 1.5 if m.auto_mode > 0 else 0.7
		yaw = lerp_angle(yaw, m.last_dir.angle(), 1.0 - exp(-w * dt))
		if m.auto_mode > 0:
			pit = lerpf(pit, 20.0, 1.0 - exp(-0.8 * dt))
	var lift: float = maxf(0.0, m.pz - m._ground_z(m.ppos)) / 45.0
	var piv := Vector3(v.foc.x, v.foc_h + 1.62 + lift * 0.6, v.foc.y)
	var p := deg_to_rad(pit)
	var d3 := Vector3(cos(yaw) * cos(p), -sin(p), sin(yaw) * cos(p))
	var r2 := Vector2.from_angle(yaw + PI * 0.5)
	var off := 0.55 * smoothstep(1.0, 3.0, dist)
	var a := piv
	var b := piv + Vector3(r2.x, 0.12, r2.y) * off
	# 肩ごしの位置へ横にずらす → 後ろへ下げる。どちらも壁の手前で止める
	for k in 6:
		var q := piv.lerp(b, float(k + 1) / 6.0)
		if solid(q + Vector3(r2.x, 0, r2.y) * 0.22):
			break
		a = q
	var lim := 0.0
	while lim < dist:
		var q := a - d3 * (lim + 0.32)
		if solid(q):
			break
		lim += 0.12
	lim = clampf(lim, 0.05, dist)
	cur = lim if lim < cur else lerpf(cur, lim, 1.0 - exp(-5.0 * dt))
	var pos := a - d3 * cur
	if m.shake > 0.0:
		pos += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * m.shake * 0.22 * float(m.gs["shake"])
	cpos = pos
	v.cam3.look_at_from_position(pos, pos + d3, Vector3.UP)
	v.cam3.fov = FOV
	v.cyaw = wrapf(yaw + PI - deg_to_rad(45.0), -PI, PI)

## 空と霞。屋外は空、屋内は闇に溶ける
func light() -> void:
	var e: Environment = v.env
	var out: bool = v.ceil_h <= 0.0
	far.visible = out
	far.position = Vector3(v.foc.x, -0.12 if not m.terr.any else -3.4, v.foc.y)
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_density = 1.0
	e.fog_sky_affect = 0.0
	e.fog_depth_curve = 1.25
	var dk: float = float(m.gs["dark"])
	if out:
		var od: bool = m._outdoor()
		var nf: float = m.tod_nf if od else 1.0
		var ds: float = clampf(m.tod_dusk if od else 0.0, 0.0, 1.0)
		var red: bool = m.tod_blood and nf > 0.4
		var f: int = m.floor_no
		var top := Color(0.10, 0.16, 0.27).lerp(Color(0.006, 0.010, 0.028), nf)
		var hor := Color(0.36, 0.41, 0.46).lerp(Color(0.040, 0.058, 0.098), nf).lerp(Color(0.52, 0.22, 0.10), ds * 0.7)
		if m.mode == "":
			if f == 7 or f == 8:
				hor = hor.lerp(Color(0.10, 0.17, 0.08), 0.5)
			elif f == 10 or f == 11:
				hor = hor.lerp(Color(0.30, 0.38, 0.50), 0.4)
			elif f == 13:
				hor = hor.lerp(Color(0.34, 0.09, 0.03), 0.6)
				top = top.lerp(Color(0.05, 0.012, 0.01), 0.7)
			elif f == 4:
				hor = hor.lerp(Color(0.42, 0.30, 0.16), 0.5)
			elif f == 16:
				hor = hor.lerp(Color(0.20, 0.10, 0.36), 0.6)
				top = top.lerp(Color(0.03, 0.01, 0.08), 0.7)
		if red:
			hor = hor.lerp(Color(0.30, 0.02, 0.02), 0.7)
		if m.blackout_t > 0.0:
			hor *= 0.3
			top *= 0.3
		e.background_mode = Environment.BG_SKY
		e.sky = sky
		e.fog_light_color = hor
		e.fog_depth_begin = 7.0
		e.fog_depth_end = lerpf(46.0, 36.0, nf)
		sky_mat.set_shader_parameter("top", top)
		sky_mat.set_shader_parameter("hor", hor)
		sky_mat.set_shader_parameter("moonc", Color(1.0, 0.22, 0.14) if red else (Color(0.82, 0.88, 1.0).lerp(Color(1.0, 0.86, 0.62), 1.0 - nf)))
		sky_mat.set_shader_parameter("stars", nf)
		sky_mat.set_shader_parameter("moon", 1.0)
		sky_mat.set_shader_parameter("md", v.sun.global_transform.basis.z)
		sky_mat.set_shader_parameter("cloud", 0.75)
	else:
		var am: Array = m.AMB[clampi(m.floor_no - 1, 0, 17)]
		var ac := Color(float(am[5]) / 255.0, float(am[6]) / 255.0, float(am[7]) / 255.0)
		e.background_mode = Environment.BG_COLOR
		e.ambient_light_energy *= 1.3
		var fc := Color(0.012, 0.013, 0.020).lerp(ac * 0.10, 0.6)
		e.background_color = fc
		e.fog_light_color = fc
		e.fog_depth_begin = 3.0
		e.fog_depth_end = lerpf(34.0, 22.0, clampf(dk - 0.6, 0.0, 1.0))
