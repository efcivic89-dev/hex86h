extends Node2D
## 画面全体の恐怖の演出：ふちから伸びる闇、血の月、上から垂れる血、暗やみに浮かぶ顔
const SH := "
shader_type canvas_item;
uniform sampler2D nt : repeat_enable, filter_linear_mipmap;
uniform float dread = 0.0; uniform float moon = 0.0; uniform float blood = 0.0; uniform float dark = 0.0; uniform float asp = 1.78;
void fragment() {
	vec2 u = UV; vec2 p = (u - 0.5) * vec2(asp, 1.0); vec4 o = vec4(0.0);
	float n = texture(nt, p * 0.55 + vec2(TIME * 0.010, -TIME * 0.014)).r; float n2 = texture(nt, p * 1.6 - vec2(TIME * 0.02, TIME * 0.011)).r;
	if (moon > 0.0) {
		vec2 c = p - vec2(-0.13 * asp, -0.30); float r = length(c); float R = 0.105; vec2 q = c / R;
		o = vec4(0.34, 0.01, 0.01, 0.20 * moon * (0.7 + 0.6 * n));
		float hal = exp(-max(0.0, r - R) * 9.0) * 0.55 * moon; o = mix(o, vec4(0.85, 0.10, 0.05, 1.0), hal * (1.0 - o.a) * 0.8 + 0.0); o.a = max(o.a, hal);
		float in_ = smoothstep(R + 0.0025, R - 0.0025, r);
		if (in_ > 0.0) {
			float z = sqrt(max(0.0, 1.0 - dot(q, q))); vec2 s = q * (1.0 + 0.35 * (1.0 - z)); float m1 = texture(nt, s * 0.30 + 0.21).r, m2 = texture(nt, s * 0.95 + 0.4).r, m3 = texture(nt, s * 2.6).r;
			float sea = smoothstep(0.40, 0.66, m1); vec3 col = mix(vec3(0.86, 0.20, 0.10), vec3(0.42, 0.06, 0.04), sea) * (0.72 + 0.32 * m2 + 0.18 * m3);
			for (int i = 0; i < 6; i++) { float f = float(i); vec2 cc = vec2(sin(f * 2.4 + 1.0), cos(f * 3.7)) * (0.25 + 0.10 * f); float cr = 0.07 + 0.05 * fract(f * 0.61); float dd = length(s - cc) / cr; col *= 1.0 - 0.38 * smoothstep(1.0, 0.6, dd); col += vec3(0.30, 0.09, 0.05) * smoothstep(0.22, 0.0, abs(dd - 1.05)) * (0.5 + 0.5 * dot(normalize(s - cc + 1e-4), vec2(0.6, 0.6))); }
			col *= 0.35 + 0.75 * z; o = mix(o, vec4(col, 1.0), in_ * moon);
		}
		float cl = smoothstep(0.50, 0.78, texture(nt, vec2(p.x * 0.55 - TIME * 0.018, p.y * 1.7)).r) * smoothstep(0.34, 0.0, r); o = mix(o, vec4(0.05, 0.006, 0.012, 0.92), cl * 0.85 * moon);
	}
	if (blood > 0.0) {
		float d = 0.0, sp = 0.0;
		for (int k = 0; k < 2; k++) { float w = k == 0 ? 0.034 : 0.021; float x = u.x * asp + 0.006 * sin(u.y * 26.0 + float(k)); float id = floor(x / w); float h = fract(sin(id * 91.7 + float(k) * 13.0) * 4375.5); float len = blood * (0.05 + 0.34 * pow(max(0.0, (h - 0.70) / 0.30), 2.0)) ; float cx = abs(fract(x / w) - 0.5) * w; float tip = smoothstep(len, len - 0.03, u.y); float wd = 0.0035 + 0.004 * h + 0.005 * smoothstep(0.035, 0.0, abs(u.y - len + 0.012)); float a = smoothstep(wd, wd * 0.55, cx) * tip * step(0.70, h); d = max(d, a); sp = max(sp, a * smoothstep(wd * 0.5, 0.0, abs(cx - wd * 0.28))); }
		float edge = smoothstep(0.030 * blood + 0.018 * n2 * blood, 0.0, u.y - 0.006); d = max(d, edge); o = mix(o, vec4(vec3(0.20, 0.004, 0.006) + vec3(0.42, 0.10, 0.09) * sp, 1.0), d * 0.93);
	}
	if (dark > 0.0) { float da = dark * smoothstep(0.09, 0.40, length(p - vec2(0.0, -0.02)) + (n2 - 0.5) * 0.10) * 0.90; o = vec4(mix(o.rgb, vec3(0.0), da), da + o.a * (1.0 - da)); }
	if (dread > 0.0) {
		vec2 e = abs(u - 0.5) * 2.0; float v = pow(pow(e.x, 3.2) + pow(e.y, 3.2), 0.3125); float an = atan(p.y, p.x);
		float te = texture(nt, vec2(an * 0.95, length(p) * 0.16 - TIME * 0.018)).r; float pul = 0.03 * sin(TIME * 5.2) * sin(TIME * 2.6);
		float a = smoothstep(1.02 - 0.42 * dread - pul, 1.16, v + (te - 0.5) * 0.75 * dread + (n2 - 0.5) * 0.16); float ve = pow(clamp(1.0 - abs(te - 0.5) * 12.0, 0.0, 1.0), 2.0);
		vec3 c = mix(vec3(0.0), vec3(0.17, 0.004, 0.006), ve * 0.8); float g = fract(sin(dot(floor(FRAGCOORD.xy * 0.5) + floor(TIME * 18.0), vec2(12.98, 78.23))) * 43758.5);
		float al = a * 0.93; o = vec4(mix(o.rgb, c, al / max(al + o.a * (1.0 - al), 0.001)), al + o.a * (1.0 - al)); o.a = max(o.a, (g - 0.5) * 0.10 * dread);
	}
	COLOR = o;
}
"
var main
var quad: ColorRect
var mat: ShaderMaterial
var amt := 0.0
var moon := 0.0
var bl := 0.0
var fk := ["onryo", "girl", "mimic"]

func setup(m, nt: Texture2D) -> void:
	main = m
	quad = ColorRect.new()
	quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SH
	mat.shader = sh
	mat.set_shader_parameter("nt", nt)
	quad.material = mat
	quad.visible = false
	add_child(quad)

func want() -> float:
	if main.title_open or main._in_village():
		return 0.0
	var w := 0.0
	if main.blackout_t > 0.0:
		w = 1.0
	if main.ev4.has("eyes"):
		w = maxf(w, 0.95)
	if main.ev3.has("eye"):
		w = maxf(w, 0.75)
	if main.ev4.has("girl"):
		w = maxf(w, 1.0 if int(main.ev4["girl"]["st"]) > 0 else 0.45)
	if main.ev4.has("bell") or main.ev4.has("wall") or main.ev4.has("hands"):
		w = maxf(w, 0.7)
	if main.ev3.has("par") or main.ev4.has("clock") or main.ev3.has("crow") or main.ev3.has("hh"):
		w = maxf(w, 0.55)
	if main.hor.busy():
		w = maxf(w, 0.7)
	w = maxf(w, main.hill.eyes * 0.85)
	if not main.specials.is_empty():
		w = maxf(w, 0.5)
	return w

func _process(dt: float) -> void:
	amt = move_toward(amt, want(), dt * 0.8)
	var mo := 0.0
	if main.ev3.has("moon"):
		var t: float = main.ev3["moon"]["t"]
		mo = clampf(minf((75.0 - t) / 3.0, t / 3.0), 0.0, 1.0)
		bl = move_toward(bl, 1.0, dt * 0.09)
	else:
		bl = move_toward(bl, 0.0, dt * 0.5)
	moon = mo
	var on: bool = (amt > 0.01 or moon > 0.01 or bl > 0.01) and not main.title_open
	quad.visible = on
	if on:
		var vs := get_viewport_rect().size
		quad.size = vs
		mat.set_shader_parameter("asp", vs.x / vs.y)
		mat.set_shader_parameter("dread", amt)
		mat.set_shader_parameter("dark", clampf(main.blackout_t, 0.0, 1.0))
		mat.set_shader_parameter("moon", moon)
		mat.set_shader_parameter("blood", bl)
	queue_redraw()

func _draw() -> void:
	# 灯が消えている間、闇のふちに顔が浮かんでは消える
	if main.blackout_t <= 0.5 or main.title_open or not bool(main.gs.get("scare", true)):
		return
	var vs := get_viewport_rect().size
	var t: float = main.t_total
	for i in 3:
		var per := 1.7 + 0.5 * float(i)
		var k := floorf(t / per + float(i) * 0.37)
		var u := fposmod(t / per + float(i) * 0.37, 1.0)
		var h1 := fposmod(sin(k * 91.3 + float(i) * 17.0) * 4375.5, 1.0)
		var h2 := fposmod(sin(k * 47.1 + float(i) * 29.0) * 9375.5, 1.0)
		var tx: Texture2D = main.hor._t("scare_" + fk[int(h1 * 2.99)])
		if tx == null:
			continue
		var sz := vs.y * (0.26 + 0.20 * h2) * (1.0 + 0.10 * u)
		var c := Vector2(vs.x * (0.10 if i % 2 == 0 else 0.90) + (h2 - 0.5) * vs.x * 0.10, vs.y * (0.24 + 0.40 * h1))
		# まわりがとけるように消える（扇形に描き、外側を透明にする）
		var a := 0.80 * sin(u * PI)
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var cs := PackedColorArray()
		for q in 24:
			var a0 := float(q) * TAU / 24.0
			var a1 := float(q + 1) * TAU / 24.0
			for ring in 2:
				var r0 := 0.0 if ring == 0 else 0.30
				var r1 := 0.30 if ring == 0 else 0.49
				var c0 := Color(0.6, 0.6, 0.7, a)
				var c1 := Color(0.6, 0.6, 0.7, a if ring == 0 else 0.0)
				for v in [[a0, r0, c0], [a0, r1, c1], [a1, r1, c1], [a0, r0, c0], [a1, r1, c1], [a1, r0, c0]]:
					var d := Vector2.from_angle(v[0]) * float(v[1])
					pts.append(c + d * sz)
					uvs.append(Vector2(0.5, 0.47) + d)
					cs.append(v[2])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array(range(pts.size())), pts, cs, uvs, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())
