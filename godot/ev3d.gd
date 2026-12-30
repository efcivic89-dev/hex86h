extends RefCounted
## できごとの立体の見た目：鴉の群れ・弔いの鐘と黒衣の列・影の壁・骨の時計
const A4 = preload("res://art4.gd")
const WALL_SH := "
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D nt : repeat_enable, filter_linear_mipmap;
uniform sampler2D f0 : filter_linear_mipmap; uniform sampler2D f1 : filter_linear_mipmap; uniform sampler2D f2 : filter_linear_mipmap;
uniform float front = 0.0; uniform float sd = 0.0;
float h(float a) { return fract(sin(a * 127.1) * 43758.5); }
void fragment() {
	vec2 p = vec2(UV.x * 68.0, (1.0 - UV.y) * 4.6);
	float n = texture(nt, vec2(p.x * 0.045 + sd, p.y * 0.075 - TIME * 0.05)).r; float n2 = texture(nt, vec2(p.x * 0.16 - TIME * 0.03, p.y * 0.22 - TIME * 0.12 + sd)).r;
	float top = 2.2 + 2.6 * n + 0.7 * n2; float a = smoothstep(top, top - 1.7, p.y) * (0.55 + 0.6 * n2);
	vec3 c = mix(vec3(0.004, 0.002, 0.010), vec3(0.055, 0.020, 0.085), smoothstep(0.55, 0.85, n2));
	if (front > 0.5) {
		float w = 3.1; float id = floor(p.x / w); float per = 2.6 + 1.5 * h(id); float ph = TIME / per + h(id + 7.0); float k = floor(ph); float u = fract(ph);
		float hh = h(id * 3.1 + k); vec2 q = vec2(fract(p.x / w) - 0.5 - (hh - 0.5) * 0.30, (p.y - 1.45 - 0.5 * h(id + k)) / w) * (1.55 - 0.30 * u); vec2 fu = vec2(q.x, -q.y) + 0.5;
		if (fu.x > 0.01 && fu.x < 0.99 && fu.y > 0.01 && fu.y < 0.99 && hh > 0.25) { vec4 f = hh < 0.5 ? texture(f0, fu) : (hh < 0.75 ? texture(f1, fu) : texture(f2, fu)); float fa = f.a * smoothstep(0.50, 0.33, length(q * vec2(1.15, 1.0))) * smoothstep(0.0, 0.35, u) * smoothstep(1.0, 0.7, u) * (0.45 + 0.9 * n2); c = mix(c, f.rgb * vec3(0.62, 0.55, 0.72), fa); a = max(a, fa * 0.92); }
	}
	ALBEDO = c; ALPHA = clamp(a, 0.0, 0.97);
}
"
var s
var m
var cb: MultiMeshInstance3D
var cw: MultiMeshInstance3D
var cr: Array = []
var wall: Node3D
var nt: ImageTexture
var stimer := {}
## 続けて鳴らす音 [音, 間隔, 大きさ]
const SND := {"crow": ["crow", 0.35, 2.0], "wall": ["whisper", 1.3, 2.0], "eyes": ["whisper", 1.7, 0.0], "eye": ["heart", 1.0, 3.0], "hands": ["squish", 1.4, -4.0], "blackout": ["breath", 2.2, 3.0], "par": ["chime", 3.4, -6.0], "clock": ["tick", 1.0, 4.0], "moon": ["eerie", 9.0, 0.0], "anc": ["whisper", 1.5, 0.0]}

func _init(st) -> void:
	s = st
	m = st.main

func _free(n) -> void:
	if n != null and is_instance_valid(n):
		n.queue_free()

func sync(dt: float) -> void:
	for k in SND:
		var on: bool = m.ev3.has(k) or m.ev4.has(k) or m.ev5.has(k) or (k == "blackout" and m.blackout_t > 0.4)
		if on:
			stimer[k] = float(stimer.get(k, 0.4)) - dt
			if float(stimer[k]) <= 0.0:
				stimer[k] = float(SND[k][1]) * randf_range(0.8, 1.2) if k != "clock" else 1.0
				if m.snd != null:
					m.snd.play(SND[k][0], SND[k][2], randf_range(0.85, 1.1))
		else:
			stimer.erase(k)
	_crows(dt)
	_bell(dt)
	_wall(dt)
	_clock(dt)

func _mm(nm: String, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = A4.mesh(nm)
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = A4.mat(nm)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-30, -2, -30), Vector3(200, 20, 200))
	mi.lod_bias = 32.0
	s.root.add_child(mi)
	return mi

const NC := 54
func _crows(_dt: float) -> void:
	if not m.ev3.has("crow"):
		if cb != null:
			_free(cb)
			_free(cw)
			cb = null
			cw = null
		return
	var t: float = m.ev3["crow"]["t"]
	if cb == null or not is_instance_valid(cb):
		cb = _mm("crow_b", NC)
		cw = _mm("crow_w", NC * 2)
		cr.clear()
		for i in NC:
			cr.append([randf() * 0.9, randf() * TAU, randf_range(1.6, 7.5), randf_range(0.7, 4.6), randf_range(1.5, 2.6), randf() * TAU, randf_range(0.85, 1.35)])
	var c: Vector2 = m.ppos
	for i in NC:
		var o: Array = cr[i]
		var q0 := _cp(o, t)
		var q1 := _cp(o, t + 0.04)
		var v := q1 - q0
		var yaw := atan2(-v.x, -v.z) + PI
		var fl := sin(t * 17.0 * float(o[6]) + float(o[5]))
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, -0.45) * Basis(Vector3.RIGHT, clampf(-v.y * 3.0, -0.6, 0.6)) * Basis.from_scale(Vector3.ONE * 1.35 * float(o[6]))
		var p := Vector3(c.x, m.terr.ground(c), c.y) + q0 + Vector3(0, -0.05 * fl, 0)
		cb.multimesh.set_instance_transform(i, Transform3D(b, p))
		for k in 2:
			var sg := 1.0 if k == 0 else -1.0
			var wb := b * Basis(Vector3.BACK, sg * (0.25 + 0.95 * fl)) * Basis.from_scale(Vector3(sg, 1, 1))
			cw.multimesh.set_instance_transform(i * 2 + k, Transform3D(wb, p + b * Vector3(sg * 0.05, 0.03, 0.02)))

## 遠くから押し寄せ、主人公のまわりを渦まき、散っていく
func _cp(o: Array, t: float) -> Vector3:
	var u := t - float(o[0])
	var inn := smoothstep(0.0, 1.7, u)
	var outt := smoothstep(4.3, 6.2, u + float(o[0]) * 0.5)
	var r: float = lerpf(19.0, float(o[2]), inn) + 22.0 * outt
	var a: float = float(o[1]) + u * float(o[4]) * (0.35 + 0.65 * inn)
	return Vector3(cos(a) * r, float(o[3]) + 0.4 * sin(u * 2.3 + float(o[5])) + 5.0 * outt + 2.0 * (1.0 - inn), sin(a) * r)

func _bell(dt: float) -> void:
	if not m.ev4.has("bell"):
		return
	var b: Dictionary = m.ev4["bell"]
	if not b.has("c"):
		b["c"] = m.ppos + Vector2(-3.4, -3.4)
	var c: Vector2 = b["c"]
	var t: float = b["t"]
	var dn := smoothstep(0.0, 1.6, t)
	var ang := 0.36 * sin((t - 1.8) * TAU / 2.5 + PI * 0.5) * dn
	var n: Node3D = s._obj("ev_bell", "bell", c, 0.0, 0.0, 1.25)
	var bs := Basis(Vector3.UP, PI * 0.25) * Basis(Vector3.BACK, ang)
	n.transform = Transform3D(bs.scaled(Vector3.ONE * 1.25), Vector3(c.x, m.terr.ground(c) + 6.3 + 5.0 * (1.0 - dn), c.y) - bs * Vector3(0, 4.5, 0))
	s.lights.append([c, Color(0.55, 0.45, 1.0), 3.2, 8.0, 1.4])
	# 黒衣の者たちが、鐘が鳴るたびに輪をせばめる
	var k := int(b["n"])
	b["r"] = move_toward(float(b.get("r", 10.5)), 10.0 - 1.35 * float(k), dt * 5.0)
	for i in 8:
		var p: Vector2 = m.ppos + Vector2.from_angle(float(i) * TAU / 8.0 + 0.3) * float(b["r"])
		var d: Vector2 = m.ppos - p
		s._put(s._take("ev_bc%d" % i, "ev_cultist", 1.16, false, false, true), p, atan2(d.x, d.y), 0.0, false, 0.0, dt, 1.0, 1.0 - 0.72 * dn)

func _face(nm: String) -> Texture2D:
	return m.hor._t("scare_" + nm)

func _noise() -> ImageTexture:
	if nt == null:
		var fn := FastNoiseLite.new()
		fn.frequency = 0.02
		fn.fractal_octaves = 4
		var im := fn.get_seamless_image(256, 256)
		im.generate_mipmaps()
		nt = ImageTexture.create_from_image(im)
	return nt

func _wall(dt: float) -> void:
	if not m.ev4.has("wall"):
		if wall != null:
			_free(wall)
			wall = null
		return
	var w: Dictionary = m.ev4["wall"]
	var d: Vector2 = w["d"]
	if wall == null or not is_instance_valid(wall):
		wall = Node3D.new()
		s.root.add_child(wall)
		for i in 6:
			var qm := QuadMesh.new()
			qm.size = Vector2(68.0, 4.6)
			var mi := MeshInstance3D.new()
			mi.mesh = qm
			mi.position = Vector3(0, 2.1, -float(i) * 1.25)
			var ma := ShaderMaterial.new()
			var sh := Shader.new()
			sh.code = WALL_SH
			ma.shader = sh
			ma.render_priority = 6 - i
			ma.set_shader_parameter("nt", _noise())
			ma.set_shader_parameter("front", 1.0 if i < 2 else 0.0)
			ma.set_shader_parameter("sd", float(i) * 0.37)
			ma.set_shader_parameter("f0", _face("onryo"))
			ma.set_shader_parameter("f1", _face("girl"))
			ma.set_shader_parameter("f2", _face("mimic"))
			mi.material_override = ma
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wall.add_child(mi)
	var o: Vector2 = Vector2(w["c"]) + d * float(w["s"])
	wall.position = Vector3(o.x, m.terr.ground(m.ppos), o.y)
	wall.rotation.y = atan2(d.x, d.y)
	# 壁の先頭を歩く影の人々
	var nn := Vector2(-d.y, d.x)
	var lat: float = (m.ppos - o).dot(nn)
	for i in 11:
		var x: float = (float(i) - 5.0) * 1.9 + 0.7 * sin(float(i) * 12.9)
		var p: Vector2 = o + nn * (snappedf(lat, 1.9) + x) + d * (0.35 + 0.45 * sin(float(i) * 4.1))
		if p.distance_to(m.ppos) < 15.0:
			s._put(s._take("ev_wl%d" % i, "ev_shadow", 1.15 + 0.25 * absf(sin(float(i) * 7.7)), false, false, true), p, atan2(d.x, d.y), 0.0, true, 0.0, dt, 1.0, 0.22)
	s.lights.append([m.ppos + (o - m.ppos).limit_length(6.0), Color(0.5, 0.2, 0.9), 2.2, 7.0, 1.8])

func _clock(_dt: float) -> void:
	if not m.ev4.has("clock"):
		return
	var c: Dictionary = m.ev4["clock"]
	if not c.has("c"):
		c["c"] = m.ppos + Vector2(-2.7, -2.7)
	var p: Vector2 = c["c"]
	var t: float = c["t"]
	var up := smoothstep(0.0, 1.3, t) * smoothstep(13.0, 12.5, t)
	var y: float = m.terr.ground(p) + lerpf(-2.6, 2.5, up)
	var b := Basis(Vector3.UP, PI * 0.25) * Basis(Vector3.RIGHT, -0.42)
	var n: Node3D = s._obj("ev_ck", "boneclock", p, 0.0, 0.0, 1.0)
	n.transform = Transform3D(b.scaled(Vector3.ONE * 1.5), Vector3(p.x, y, p.y))
	var tk := floorf(t) + smoothstep(0.0, 0.10, fposmod(t, 1.0))
	for k in 2:
		var hn: Node3D = s._obj("ev_ch%d" % k, "boneh", p, 0.0, 0.0, 1.0)
		var a := -(tk / 12.0 * TAU) if k == 0 else -(t * 0.12 + 0.6)
		var sc := 1.42 if k == 0 else 0.95
		n = hn
		n.transform = Transform3D((b * Basis(Vector3.BACK, a)).scaled(Vector3.ONE * sc), Vector3(p.x, y, p.y) + b * Vector3(0, 0, 0.30 + 0.05 * float(k)))
	s.lights.append([p + Vector2(1.6, 1.6), Color(0.55, 0.75, 1.0), 3.2, 6.0, 2.8])
