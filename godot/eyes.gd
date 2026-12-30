extends Node2D
## 本物らしい目玉。眼球を球として計算し、虹彩のすじ・血管・ぬれた光・まぶた・まつげまで描く。
## 1つの四角＝1つの目。頂点の色で、向き・開き具合・個体差・濃さを渡す（何十個でも軽い）。
const SH := "
shader_type canvas_item;
uniform sampler2D nt : repeat_enable, filter_linear_mipmap;
uniform float down = 0.0;
uniform float glare = 0.0;
varying vec4 pr;
void vertex() { pr = COLOR; }
float lidU(float x, float o) { float k = clamp(1.0 - x * x, 0.0, 1.0); return -(0.50 * pow(k, 0.72) * o) - 0.05 * x * k + 0.035; }
float lidL(float x, float o) { float k = clamp(1.0 - x * x, 0.0, 1.0); return 0.30 * pow(k, 0.85) * (0.25 + 0.75 * o) + 0.05 * x * k * 0.4 + 0.035; }
void fragment() {
	bool big = pr.b < 0.03; float sd = pr.b * 7.31; float lx = (pr.r - 0.5) * 2.0; float op = pr.g;
	float ly = big ? down : 0.25 * sin(TIME * 0.6 + sd * 9.0);
	vec2 p = (UV - 0.5) * vec2(2.7, 1.62);
	float n1 = texture(nt, p * 0.55 + sd).r; float n2 = texture(nt, p * 1.9 + sd * 1.7).r; float n3 = texture(nt, p * 5.0 + sd).r;
	float yu = lidU(p.x, op) + (n2 - 0.5) * 0.012, yl = lidL(p.x, op); float ax = abs(p.x);
	float ins = ax < 1.0 ? min(p.y - yu, yl - p.y) : -length(vec2(ax - 1.0, p.y - 0.035)) - 0.004;
	float aa = fwidth(p.y) * 1.2 + 0.002;
	// ---- 眼球
	float R = 1.06; vec2 q = p / R; float z = sqrt(max(0.0, 1.0 - dot(q, q))); vec3 N = vec3(q, z);
	float a = lx * 0.60, b = ly * 0.34; vec3 ax3 = normalize(vec3(sin(a), sin(b), cos(a) * cos(b)));
	vec3 ex = normalize(cross(vec3(0.0, 1.0, 0.0), ax3)), ey = cross(ax3, ex);
	vec2 d = vec2(dot(N, ex), dot(N, ey)); float r = acos(clamp(dot(N, ax3), -1.0, 1.0)); float th = atan(d.y, d.x);
	vec3 tint = big ? vec3(0.80, 0.70, 0.60) : mix(vec3(0.82, 0.76, 0.66), vec3(0.80, 0.62, 0.50), fract(sd * 3.7));
	vec3 c = tint * (0.86 + 0.22 * n1);
	// 血管：虹彩に向かってのびる細いすじ
	float v1 = texture(nt, vec2(th * 0.95 + (n1 - 0.5) * 0.35 + sd, r * 0.30)).r; float v2 = texture(nt, vec2(th * 2.1 + (n2 - 0.5) * 0.30, r * 0.55 + sd)).r;
	float ve = pow(clamp(1.0 - abs(v1 - 0.5) * 9.0, 0.0, 1.0), 2.0) * 0.9 + pow(clamp(1.0 - abs(v2 - 0.5) * 10.0, 0.0, 1.0), 2.0) * 0.6;
	c = mix(c, vec3(0.55, 0.03, 0.02), clamp(ve, 0.0, 1.0) * smoothstep(0.42, 0.95, r) * (0.65 + 0.35 * glare));
	c = mix(c, vec3(0.62, 0.16, 0.12), smoothstep(0.62, 1.25, r) * 0.55 + glare * 0.18);
	// 虹彩
	float ir = 0.43, pu = (big ? mix(0.165, 0.085, glare) : 0.15) * (1.0 + 0.05 * sin(TIME * 2.3 + sd * 5.0));
	float t = clamp((r - pu) / (ir - pu), 0.0, 1.0);
	float fb = texture(nt, vec2(th * 1.95 + sd, r * 0.35)).r * 0.6 + texture(nt, vec2(th * 4.2, r * 0.9 + sd)).r * 0.55;
	float hue = fract(sd * 1.9);
	vec3 ca = big ? vec3(0.85, 0.30, 0.04) : (hue < 0.45 ? vec3(0.62, 0.30, 0.08) : (hue < 0.75 ? vec3(0.42, 0.52, 0.50) : vec3(0.70, 0.08, 0.04)));
	vec3 i1 = mix(ca * 1.35 + vec3(0.12, 0.09, 0.0), ca * 0.55, smoothstep(0.10, 0.75, t)) * (0.40 + 1.05 * smoothstep(0.28, 0.80, fb));
	i1 *= 1.0 - 0.85 * smoothstep(0.74, 1.0, t); i1 *= 0.75 + 0.5 * smoothstep(-0.3, 0.45, dot(normalize(d + 1e-4), vec2(0.35, 0.9)) * t);
	c = mix(c, i1, 1.0 - smoothstep(ir - 0.025, ir + 0.03, r));
	c = mix(c, vec3(0.004, 0.002, 0.002), 1.0 - smoothstep(pu - 0.012, pu + 0.016, r));
	// 陰影：上まぶたの影・球の丸み
	float sh = smoothstep(0.0, 0.30, p.y - yu) * 0.72 + 0.28; sh *= mix(0.62, 1.0, smoothstep(0.0, 0.10, yl - p.y)); sh *= 0.45 + 0.62 * z; sh *= 0.72 + 0.40 * dot(N, normalize(vec3(-0.35, -0.55, 0.75)));
	c *= sh;
	// ぬれた光
	vec2 hc = ax3.xy * R * 0.90 + vec2(-0.13, -0.15); vec2 hd = (p - hc) * vec2(1.0, 1.25);
	float sp = smoothstep(0.085, 0.045, length(hd) + (n3 - 0.5) * 0.02) + 0.45 * smoothstep(0.035, 0.012, length(p - hc - vec2(0.27, 0.29))) + 0.30 * smoothstep(0.03, 0.0, abs(yl - p.y - 0.022)) * smoothstep(0.42, 0.60, n2);
	c += vec3(1.0, 0.95, 0.88) * sp * smoothstep(0.0, 0.05, p.y - yu);
	// 目がしら
	float cr = smoothstep(0.24, 0.10, length((p - vec2(-0.90, 0.05)) * vec2(1.0, 1.7))); c = mix(c, vec3(0.52, 0.14, 0.12) * (0.6 + 0.8 * n2), cr * 0.9);
	// ---- まぶたの肉
	float dl = -ins; if (ax < 1.0) { dl = min(dl, length(vec2(1.0 - ax, p.y - 0.035)) + 0.03); } vec3 sk = (big ? vec3(0.26, 0.10, 0.085) : vec3(0.15, 0.085, 0.075)) * (0.45 + 0.95 * n2) * (0.65 + 0.7 * n1);
	float fold = smoothstep(0.045, 0.0, abs(dl - 0.13 - 0.05 * n1)) * step(p.y, 0.05); sk *= 1.0 - 0.75 * fold; sk += vec3(0.10, 0.05, 0.04) * smoothstep(0.06, 0.0, abs(dl - 0.075)) * (0.5 + n3);
	sk = mix(sk, vec3(0.50, 0.11, 0.09) * (0.55 + 0.7 * n3), smoothstep(0.040, 0.012, dl));
	float vs = pow(clamp(1.0 - abs(n1 - 0.5) * 14.0, 0.0, 1.0), 2.0); if (big) { sk = mix(sk, vec3(0.32, 0.01, 0.01), vs * 0.7); }
	float skA = 1.0 - smoothstep(big ? 0.12 : 0.05, big ? 0.36 : 0.26, dl + (n2 - 0.5) * 0.14);
	// まつげ
	float la = 0.0;
	if (ax < 0.98 && p.y < yu + 0.01) { float u = p.x + (yu - p.y) * (p.x * 0.75) ; float cell = fract(u * 17.0 + 0.25 * sin(u * 40.0)); float hgt = 0.17 * (0.65 + 0.35 * sin(floor(u * 17.0) * 12.9)); float k = clamp((yu - p.y) / hgt, 0.0, 1.0); la = smoothstep(0.17 * (1.0 - k) + 0.02, 0.0, abs(cell - 0.5)) * step(k, 0.99); }
	float m = smoothstep(-aa, aa, ins); vec3 o = mix(mix(sk, vec3(0.008), la * 0.95), c, m); float al = mix(max(skA, la * 0.95), 1.0, m);
	COLOR = vec4(o * (1.0 + 0.35 * glare * (big ? 1.0 : 0.0)), al * pr.a);
}
"
var main
var mat: ShaderMaterial
var white: ImageTexture
var gl := 0.0
var bx := 0.0
var dy := 0.0
var bl := 0.0

func setup(m) -> void:
	main = m
	var sh := Shader.new()
	sh.code = SH
	mat = ShaderMaterial.new()
	mat.shader = sh
	var fn := FastNoiseLite.new()
	fn.seed = 7
	fn.frequency = 0.022
	fn.fractal_octaves = 4
	var im := fn.get_seamless_image(256, 256)
	im.generate_mipmaps()
	mat.set_shader_parameter("nt", ImageTexture.create_from_image(im))
	material = mat
	var wi := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	wi.fill(Color.WHITE)
	white = ImageTexture.create_from_image(wi)

static func h1(a: float) -> float:
	return fposmod(sin(a * 127.1) * 43758.5453, 1.0)

## 眼球の動き：左を見る→止まる→右へさっと動く（サッケード）。-1〜1
static func look(t: float, sd: float) -> float:
	var per := 0.75 + 0.55 * h1(sd + 3.0)
	var k: float = floorf(t / per)
	var f: float = (t / per - k) * per
	var a: float = _tg(k - 1.0, sd)
	var b: float = _tg(k, sd)
	return lerpf(a, b, smoothstep(0.0, 0.13, f)) + 0.012 * sin(t * 31.0 + sd)

static func _tg(k: float, sd: float) -> float:
	return (1.0 if fposmod(k, 2.0) < 1.0 else -1.0) * (0.55 + 0.45 * h1(k * 1.7 + sd * 13.0))

static func blink(t: float, sd: float) -> float:
	var per := 2.6 + 2.2 * h1(sd + 9.0)
	var f := fposmod(t + sd * 5.0, per)
	return 1.0 - smoothstep(0.0, 0.07, f) * (1.0 - smoothstep(0.10, 0.22, f))

func one(c: Vector2, w: float, lx: float, op: float, sd: float, al: float) -> void:
	draw_texture_rect(white, Rect2(c - Vector2(w * 0.5, w * 0.3), Vector2(w, w * 0.6)), false, Color(clampf(lx * 0.5 + 0.5, 0.0, 1.0), clampf(op, 0.0, 1.0), sd, clampf(al, 0.0, 1.0)))

func _process(_d: float) -> void:
	var on: bool = main.ev3.has("eye") or main.ev4.has("eyes") or main.ev4.has("wall")
	if on or visible:
		visible = on
		queue_redraw()

func _draw() -> void:
	var vs := get_viewport_rect().size
	var tt: float = main.t_total
	var k := vs.y / 720.0
	var xf: Transform2D = main.get_viewport().get_canvas_transform()
	if main.ev4.has("wall"):
		var w: Dictionary = main.ev4["wall"]
		var d: Vector2 = w["d"]
		var nn := Vector2(-d.y, d.x)
		for i in 26:
			var u := fmod(float(i) * 0.381 + float(w["t"]) * 0.03, 1.0)
			var v := fmod(float(i) * 0.713, 1.0) * 5.2 + 0.65
			var c: Vector2 = xf * main.iso(Vector2(w["c"]) + d * (float(w["s"]) - v) + nn * ((u - 0.5) * 37.4))
			var sd := 0.05 + 0.9 * h1(float(i) + 0.5)
			one(c + Vector2(0, -10), (54.0 + 46.0 * h1(float(i) * 3.1)) * k, look(tt, sd), blink(tt, sd), sd, 0.95)
	if main.ev4.has("eyes"):
		var e: Dictionary = main.ev4["eyes"]
		var et: float = e["t"]
		var fade := clampf((10.0 - et) / 0.25, 0.0, 1.0)
		var pc: Vector2 = xf * main.iso(main.ppos)
		for i in e["eyes"].size():
			var ey: Dictionary = e["eyes"][i]
			var o := clampf((et - float(ey["o"])) / 0.55, 0.0, 1.0)
			if o <= 0.0:
				continue
			var sd := 0.05 + 0.9 * h1(float(i) + 0.17)
			var c: Vector2 = xf * main.iso(ey["p"]) + Vector2(0, -22.0 * k)
			var lx := look(tt, sd)
			var bk := blink(tt, sd)
			if et > 7.6:
				# 終わりぎわ、すべての瞳がいっせいにこちらを見る
				lx = lerpf(lx, clampf((pc.x - c.x) / (220.0 * k), -1.0, 1.0), smoothstep(7.6, 7.75, et))
				bk = 1.0
			one(c, (58.0 + 44.0 * float(ey["s"])) * k, lx, o * bk, sd, fade * minf(1.0, o * 2.0))
	if main.ev3.has("eye"):
		var y: Dictionary = main.ev3["eye"]
		var yt: float = y["t"]
		var op := smoothstep(0.2, 2.2, yt) * smoothstep(12.0, 11.0, yt)
		var dt := minf(0.05, get_process_delta_time())
		var g := clampf(float(y["still"]) / 1.4, 0.0, 1.0)
		var lock := g > 0.12
		gl = move_toward(gl, 1.0 if g > 0.95 else g * 0.6, dt * 4.0)
		# さがしている間は左右を見回し、止まった者を見つけると、こちらをにらみつける
		bx = lerpf(bx, 0.0 if lock else look(yt, 0.0) * 0.95, 1.0 - exp(-dt * (22.0 if lock else 30.0)))
		dy = lerpf(dy, 0.42 if lock else 0.12 + 0.2 * sin(yt * 0.9), 1.0 - exp(-dt * 14.0))
		mat.set_shader_parameter("down", dy)
		mat.set_shader_parameter("glare", gl)
		var bk2 := 1.0 if lock else blink(yt, 0.37)
		var wd := minf(vs.x * 0.50, vs.y * 0.84)
		one(Vector2(vs.x * 0.5, vs.y * 0.215) + Vector2(sin(yt * 53.0), cos(yt * 47.0)) * 2.5 * gl * k, wd, bx, op * bk2, 0.0, smoothstep(0.0, 0.7, yt) * smoothstep(12.0, 11.4, yt) * 0.97)
