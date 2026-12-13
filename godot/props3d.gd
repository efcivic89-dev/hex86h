extends RefCounted
## 最高画質：Blenderで作った3Dモデル（assets/m3d/*.glb）を村に置く。
## 質感はモデルの材質名（stone/wood/roof…）ごとにここで作る手続き型シェーダーで貼る（レンガ・木目・苔・汚れ）。

const SHADER := "
shader_type spatial;
uniform int kind = 0;
uniform vec3 tint : source_color = vec3(0.4);
uniform float flick = 1.0;
varying vec3 lp;
varying vec3 ln;
varying vec3 wp;
float h21(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y); }
float fbm(vec2 p){ float a = 0.5; float s = 0.0; for (int i = 0; i < 5; i++) { s += a * vn(p); p *= 2.03; a *= 0.5; } return s; }
void vertex(){ lp = VERTEX; ln = NORMAL; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec3 n = normalize(ln);
	vec3 an = abs(n);
	vec2 uv = lp.xy;
	if (an.y > max(an.x, an.z)) { uv = lp.xz; } else if (an.x > an.z) { uv = lp.zy; }
	vec3 col = tint; float rough = 0.9; float met = 0.0; vec3 em = vec3(0.0);
	float up = smoothstep(0.35, 0.95, normalize((vec4(NORMAL, 0.0) * mat4(1.0)).xyz).y);
	if (kind == 0 || kind == 4) {
		float tone = 0.0; float mortar = 0.0;
		if (kind == 0) {
			vec2 b = vec2(uv.x / 0.6, uv.y / 0.28);
			float row = floor(b.y);
			b.x += 0.5 * mod(row, 2.0);
			vec2 id = floor(b); vec2 f = fract(b);
			mortar = clamp(step(f.x, 0.05) + step(f.y, 0.1), 0.0, 1.0);
			tone = h21(id);
		} else { tone = fbm(uv * 3.0); }
		col = tint * (0.6 + 0.8 * tone) * (0.65 + 0.7 * fbm(uv * 11.0));
		col = mix(col, tint * 0.28, mortar);
		float hgt = clamp(1.0 - wp.y / 1.8, 0.0, 1.0);
		float mm = clamp((up * 0.9 + hgt * 0.7) * (fbm(uv * 4.0 + 7.0) * 1.7) - 0.35, 0.0, 1.0);
		col = mix(col, vec3(0.08, 0.17, 0.045) * (0.6 + fbm(uv * 30.0)), mm * 0.85);
		float soot = clamp(fbm(uv * 2.0 + 20.0) * 1.4 - 0.55, 0.0, 1.0);
		col *= 1.0 - soot * 0.55;
		rough = 0.95 - mm * 0.25;
	} else if (kind == 1 || kind == 2 || kind == 9) {
		float g = fbm(vec2((lp.x + lp.z) * 14.0, lp.y * 1.6));
		float rings = sin((lp.x + lp.z) * 40.0 + g * 6.0) * 0.5 + 0.5;
		col = tint * (0.5 + 0.75 * mix(g, rings, 0.5));
		if (kind == 2) { col *= 0.85; float pl = step(0.04, fract(lp.x * 3.3)); col *= 0.55 + 0.45 * pl; }
		if (kind == 9) { col = tint * (0.45 + 0.9 * fbm(vec2((lp.x + lp.z) * 18.0, lp.y * 3.0))); }
		float mm = clamp(up * fbm(uv * 5.0) * 1.2 - 0.25, 0.0, 1.0);
		col = mix(col, vec3(0.08, 0.16, 0.05), mm * 0.6);
		rough = 0.92;
	} else if (kind == 3) { col = vec3(0.006, 0.006, 0.009); rough = 1.0; }
	else if (kind == 5) { col = tint * (0.5 + fbm(uv * 8.0)); rough = 1.0; }
	else if (kind == 6) { col = tint; met = 0.85; rough = 0.45; }
	else if (kind == 7) { col = vec3(1.0, 0.45, 0.1); em = vec3(1.0, 0.5, 0.15) * 3.2 * flick; rough = 0.6; }
	else if (kind == 8) { col = tint * (0.55 + 0.7 * fbm(uv * 22.0)); rough = 1.0; }
	else if (kind == 20) { col = tint * (0.85 + 0.25 * fbm(lp.xy * 30.0)); rough = 0.55; }
	else if (kind == 21 || kind == 26) { float wv = sin(lp.x * 260.0) * sin(lp.z * 260.0 + lp.y * 40.0); col = tint * (0.72 + 0.4 * fbm(uv * 18.0) + 0.06 * wv); rough = 0.95; }
	else if (kind == 22) { col = tint * (0.7 + 0.5 * fbm(uv * 12.0)); rough = 0.32; met = 0.9; }
	else if (kind == 23) { col = tint * (0.7 + 0.5 * fbm(uv * 25.0)); rough = 0.7; }
	else if (kind == 24) { col = tint * (0.6 + 0.6 * fbm(vec2(lp.x * 60.0, lp.y * 8.0))); rough = 0.6; }
	else if (kind == 25) { col = tint * 0.3; em = tint * 2.2; rough = 0.3; }
	else if (kind == 10) { col = mix(vec3(0.07, 0.035, 0.025), vec3(0.3, 0.11, 0.045), fbm(uv * 6.0)); rough = 0.8; met = 0.3; }
	else if (kind == 11) { col = vec3(0.4, 0.02, 0.01); em = vec3(1.0, 0.05, 0.02) * (2.6 + 2.2 * flick); rough = 0.4; }
	else if (kind == 12) { col = vec3(0.05, 0.15, 0.12); em = vec3(0.4, 1.0, 0.8) * (0.9 + 0.9 * flick) * (0.6 + 0.8 * vn(uv * 9.0)); rough = 0.4; }
	else if (kind == 13) { col = tint * (0.55 + 0.6 * fbm(uv * 14.0)); rough = 0.8; }
	else if (kind == 14) { col = vec3(0.05, 0.065, 0.06) * (0.6 + 0.9 * fbm(uv * 14.0)); float stk = fbm(vec2(uv.x * 28.0, uv.y * 1.4)); col = mix(col, vec3(0.22, 0.085, 0.04), clamp(stk * 1.5 - 0.8, 0.0, 1.0)); rough = 0.7; met = 0.4; }
	ALBEDO = col; ROUGHNESS = rough; METALLIC = met; EMISSION = em;
}
"
const KINDS := {"stone": [0, Color(0.42, 0.40, 0.37)], "wood": [1, Color(0.24, 0.15, 0.09)], "wood2": [1, Color(0.13, 0.09, 0.06)], "roof": [2, Color(0.18, 0.105, 0.07)],
	"dark": [3, Color(0.01, 0.01, 0.01)], "plaster": [4, Color(0.55, 0.5, 0.42)], "soil": [5, Color(0.08, 0.06, 0.045)], "iron": [6, Color(0.05, 0.05, 0.055)],
	"glow": [7, Color(1, 0.5, 0.1)], "rust": [10, Color(0.2, 0.08, 0.04)], "eye": [11, Color(1, 0.1, 0.05)], "win": [12, Color(0.4, 1, 0.8)], "bone": [13, Color(0.7, 0.68, 0.6)], "trainbody": [14, Color(0.05, 0.065, 0.06)], "skin": [20, Color(0.82, 0.62, 0.5)], "tunic": [21, Color(0.4, 0.3, 0.2)], "armor": [22, Color(0.55, 0.55, 0.6)], "leather": [23, Color(0.2, 0.13, 0.08)], "hair": [24, Color(0.2, 0.13, 0.08)], "eyeg": [25, Color(0.6, 0.8, 1.0)], "banner": [26, Color(0.36, 0.08, 0.46)], "gold": [6, Color(0.8, 0.6, 0.22)], "orbg": [25, Color(0.6, 0.8, 1.0)], "cloak": [26, Color(0.4, 0.1, 0.1)], "cloth": [8, Color(0.36, 0.3, 0.2)], "bark": [9, Color(0.13, 0.105, 0.085)]}

static var _sh: Shader = null
static var _mats := {}
static var _scn := {}

static func mat(cat: String) -> ShaderMaterial:
	if _mats.has(cat):
		return _mats[cat]
	if _sh == null:
		_sh = Shader.new()
		_sh.code = SHADER
	var kd: Array = KINDS.get(cat, KINDS["stone"])
	var m := ShaderMaterial.new()
	m.shader = _sh
	m.set_shader_parameter("kind", int(kd[0]))
	m.set_shader_parameter("tint", kd[1])
	_mats[cat] = m
	return m

static func scene(nm: String) -> PackedScene:
	if _scn.has(nm):
		return _scn[nm]
	var p := "res://assets/m3d/%s.glb" % nm
	var s: PackedScene = null
	if ResourceLoader.exists(p):
		s = load(p)
	_scn[nm] = s
	return s

static func make(nm: String) -> Node3D:
	var s := scene(nm)
	if s == null:
		return null
	var n: Node3D = s.instantiate()
	_skin(n)
	return n

static func _skin(n: Node) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				var sm: Material = mi.mesh.surface_get_material(i)
				var cat := "stone"
				if sm != null:
					cat = sm.resource_name.split(".")[0]
				mi.set_surface_override_material(i, mat(cat))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in n.get_children():
		_skin(c)

static func set_flick(v: float) -> void:
	for k in _mats:
		(_mats[k] as ShaderMaterial).set_shader_parameter("flick", v)

## 色違いの材質（主人公・村人の服や髪の色）
static func mat_tint(cat: String, col: Color) -> ShaderMaterial:
	var key := "%s_%s" % [cat, col.to_html()]
	if _mats.has(key):
		return _mats[key]
	var m: ShaderMaterial = (mat(cat) as ShaderMaterial).duplicate()
	m.set_shader_parameter("tint", col)
	_mats[key] = m
	return m
