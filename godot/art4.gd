extends RefCounted
## 最高画質の3D素材：Blenderで彫刻し、色・凹凸・発光をテクスチャに焼き込んだモデル(assets/m4)を使う。
## 1体＝1メッシュ＝1材質なので、見た目は細かいまま描画の負荷が小さい。

const DIR := "res://assets/m4/"
const MonVar = preload("res://monvar.gd")
const NM = preload("res://newmon.gd")
const CHAR_SH := "
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D dtl : filter_linear_mipmap, repeat_enable;
uniform float dtk = 1.0;
uniform float soft = 1.0;
uniform sampler2D ta : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tn : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D tp : filter_linear_mipmap, repeat_disable;
uniform vec3 hit : source_color = vec3(0.0);
uniform vec3 rimc : source_color = vec3(0.30, 0.38, 0.55);
uniform vec3 orbc : source_color = vec3(1.0);
uniform float rim = 0.5;
uniform float em = 2.6;
uniform float gain = 1.0;
uniform float melt = 0.0;
uniform float see = 0.0;
uniform vec3 tintc = vec3(1.0);
global uniform vec4 pme;
varying float mt;
varying flat float br;
void vertex() { br = fract(dot(MODEL_MATRIX[3].xz, vec2(0.37, 0.71))) * 6.2831; VERTEX += NORMAL * sin(TIME * 1.9 + br) * 0.0035 * soft; mt = fract(sin(dot(floor(VERTEX * 26.0), vec3(12.99, 78.23, 37.72))) * 43758.5); }
void fragment() {
	vec4 a = texture(ta, UV); vec3 p = texture(tp, UV).rgb; p.r = smoothstep(0.20, 0.55, p.r);
	if (melt > 0.0 && mt < melt) { discard; }
	if (pme.w > 0.5) { float hide = smoothstep(1.25, 0.55, -VERTEX.z); if (see > 0.0) { vec3 q = (VIEW_MATRIX * vec4(pme.xyz, 1.0)).xyz; hide = max(hide, smoothstep(0.5, 1.1, VERTEX.z - q.z) * smoothstep(1.35, 0.7, length(VERTEX.xy - q.xy * (VERTEX.z / q.z))) * 0.85); } if (hide > 0.0) { vec2 g = floor(mod(FRAGCOORD.xy, 4.0)); float b = fract((g.x * 5.0 + g.y * 7.0 + mod(g.x * g.y, 3.0) * 3.0) / 16.0); if (b < hide) { discard; } } }
	else if (see > 0.0) { vec3 q = (VIEW_MATRIX * vec4(pme.xyz, 1.0)).xyz; float hide = smoothstep(0.7, 1.5, VERTEX.z - q.z) * smoothstep(3.0, 1.5, length(VERTEX.xy - q.xy));
		if (hide > 0.0) { vec2 g = floor(mod(FRAGCOORD.xy, 4.0)); float b = fract((g.x * 5.0 + g.y * 7.0 + mod(g.x * g.y, 3.0) * 3.0) / 16.0); if (b < hide * 0.9) { discard; } } }
	vec3 tnm = texture(tn, UV).rgb; vec2 nx = (tnm.xy * 2.0 - 1.0) * 1.15;
	// 近くで見える細かな肌理（肌のしわ・布の目・金属の傷）：同じ模様を2つの細かさで重ねる
	float lod = clamp(1.6 - length(fwidth(UV)) * 340.0, 0.0, 1.0) * dtk; float d0 = texture(dtl, UV * 9.0).r; float dX = texture(dtl, UV * 9.0 + vec2(0.0045, 0.0)).r; float dY = texture(dtl, UV * 9.0 + vec2(0.0, 0.0045)).r; float d2 = texture(dtl, UV * 23.0).r;
	nx += vec2(d0 - dX, dY - d0) * 5.0 * lod; float pore = 1.0 + (d0 * 0.6 + d2 * 0.4 - 0.5) * 0.55 * lod;
	NORMAL_MAP = vec3(nx * 0.5 + 0.5, 1.0); NORMAL_MAP_DEPTH = 1.0;
	vec3 wn = normalize(TANGENT * nx.x + BINORMAL * nx.y + NORMAL * sqrt(max(0.05, 1.0 - dot(nx, nx))));	float fl = 0.86 + 0.14 * sin(TIME * 7.0 + a.r * 9.0);
	vec3 c = a.rgb * pore * tintc * gain * (1.0 - 0.42 * p.b); c = c / (1.0 + 0.38 * max(c.r, max(c.g, c.b)));
	ALBEDO = c * (1.0 - p.r);
	METALLIC = p.b * 0.45; ROUGHNESS = clamp(p.g * (0.86 + 0.28 * (1.0 - d0) * lod), 0.12, 1.0); SPECULAR = 0.42;
	// 映りこみ：磨かれた所ほど、空と灯りが映る
	vec3 rv = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, wn), 0.0)).xyz; float gl = (1.0 - ROUGHNESS); float ev = smoothstep(-0.25, 0.9, rv.y); float hot = pow(max(0.0, sin(rv.x * 2.7 + rv.z * 2.1 + rv.y * 4.0) * 0.5 + 0.5), 7.0);
	vec3 env = mix(vec3(0.05, 0.042, 0.038), vec3(0.24, 0.29, 0.40), ev) + vec3(1.0, 0.82, 0.60) * hot * 0.34; float fr = pow(1.0 - clamp(dot(wn, VIEW), 0.0, 1.0), 5.0);
	vec3 refl = env * (mix(vec3(0.05 + 0.5 * fr), a.rgb * 2.0 + 0.10, p.b)) * gl * gl * (0.55 + 1.15 * p.b);	float f = pow(1.0 - clamp(dot(wn, VIEW), 0.0, 1.0), 3.2);
	EMISSION = a.rgb * orbc * p.r * em * fl + rimc * f * rim * (0.25 + 0.75 * c) + hit + c * p.b * 0.06 + refl * (1.0 - p.r);
}
void light() {
	// 光の回りこみ：陰のふちに血の色がにじむ（金属には出さない）
	float nl = dot(NORMAL, LIGHT); float w = 0.30 * soft * (1.0 - METALLIC * 2.0); w = max(w, 0.0); float df = clamp((nl + w) / ((1.0 + w) * (1.0 + w)), 0.0, 1.0); float ed = smoothstep(0.30, 0.0, abs(nl + 0.02)) * w;
	DIFFUSE_LIGHT += (vec3(df) + vec3(0.30, 0.07, 0.03) * ed) * ATTENUATION * LIGHT_COLOR / PI;
	if (nl > 0.0) { vec3 h = normalize(VIEW + LIGHT); float nh = clamp(dot(NORMAL, h), 0.0, 1.0); float nv = clamp(dot(NORMAL, VIEW), 0.05, 1.0); float a2 = ROUGHNESS * ROUGHNESS; a2 *= a2; float q = nh * nh * (a2 - 1.0) + 1.0; float D = a2 / (PI * q * q); float kk = (ROUGHNESS + 1.0); kk = kk * kk * 0.125; float G = 0.25 / ((nl * (1.0 - kk) + kk) * (nv * (1.0 - kk) + kk)); vec3 F = mix(vec3(0.045), ALBEDO * 1.6 + 0.08, clamp(METALLIC * 2.2, 0.0, 1.0)); F += (1.0 - F) * pow(1.0 - clamp(dot(h, LIGHT), 0.0, 1.0), 5.0); SPECULAR_LIGHT += min(vec3(6.0), D * G * F) * nl * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT; }
}
"
const GHOST_SH := "
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_lambert, specular_disabled, shadows_disabled;
uniform sampler2D ta : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tn : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D tp : filter_linear_mipmap, repeat_disable;
uniform vec3 hit : source_color = vec3(0.0);
uniform vec3 orbc : source_color = vec3(1.0);
uniform float al = 0.62;
uniform float glo = 1.0;
uniform float melt = 0.0;
varying float hy;
void vertex() { hy = VERTEX.y; VERTEX.x += sin(TIME * 2.2 + VERTEX.y * 5.0) * 0.035 * smoothstep(1.0, 0.0, VERTEX.y); VERTEX.z += cos(TIME * 1.8 + VERTEX.y * 4.0) * 0.03 * smoothstep(1.0, 0.0, VERTEX.y); }
void fragment() {
	vec4 a = texture(ta, UV); vec3 p = texture(tp, UV).rgb; p.r = smoothstep(0.20, 0.55, p.r);
	NORMAL_MAP = texture(tn, UV).rgb; NORMAL_MAP_DEPTH = 1.0;
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
	ALBEDO = a.rgb * 0.30; ROUGHNESS = 1.0;
	EMISSION = a.rgb * orbc * (0.07 + 0.55 * f) * glo + a.rgb * step(0.35, p.r) * 2.2 + hit;
	ALPHA = clamp((al * 0.72 + f * 0.6 + step(0.35, p.r)) * smoothstep(-0.05, 0.75, hy) * (1.0 - melt), 0.0, 1.0);
}
"
static var _csh: Shader
static var _gsh: Shader
static var _scn := {}
static var _mat := {}
static var _mesh := {}
static var _want := {}
static var _kinds := {}

static func has(nm: String) -> bool:
	return ResourceLoader.exists(DIR + nm + ".glb")

## 次に必要になりそうなモデルを裏で読み込んでおく（出現時のカクつき防止）
static func preload_async(nms: Array) -> void:
	for n in nms:
		var nm := String(n)
		if _scn.has(nm) or _want.has(nm) or not has(nm):
			continue
		_want[nm] = true
		for f in [DIR + nm + ".glb", DIR + nm + "_a.webp", DIR + nm + "_n.webp", DIR + nm + "_p.webp"]:
			ResourceLoader.load_threaded_request(f)

static func _res(p: String) -> Resource:
	if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return ResourceLoader.load_threaded_get(p)
	return load(p)

## 裏の読み込みが済んだか（済むまで出すのを待てるように）
static func ready(nm: String) -> bool:
	if _scn.has(nm) or not _want.has(nm):
		return true
	for f in [DIR + nm + ".glb", DIR + nm + "_a.webp", DIR + nm + "_n.webp", DIR + nm + "_p.webp"]:
		if ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	return true

static func scene(nm: String) -> PackedScene:
	if not _scn.has(nm):
		_scn[nm] = _res(DIR + nm + ".glb") if has(nm) else null
	return _scn[nm]

## 肌理の素：細かなしわと粒（はじめの1回だけ作る）
static var _dtl: Texture2D
static func _detail() -> Texture2D:
	if _dtl != null:
		return _dtl
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.frequency = 0.055
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 3
	var im := n.get_seamless_image(256, 256)
	im.generate_mipmaps()
	_dtl = ImageTexture.create_from_image(im)
	return _dtl

static func mat(nm: String, ghost: bool = false) -> ShaderMaterial:
	var k := nm + ("#g" if ghost else "")
	if _mat.has(k):
		return _mat[k]
	if _csh == null:
		_csh = Shader.new()
		_csh.code = CHAR_SH
		_gsh = Shader.new()
		_gsh.code = GHOST_SH
	var m := ShaderMaterial.new()
	m.shader = _gsh if ghost else _csh
	for s in ["a", "n", "p"]:
		m.set_shader_parameter("t" + s, _res(DIR + nm + "_" + s + ".webp"))
	if not ghost:
		m.set_shader_parameter("dtl", _detail())
		if not (nm.begins_with("n_") or nm.begins_with("v_") or nm.begins_with("h") or _kinds.has(nm)):
			m.set_shader_parameter("soft", 0.0 if nm.begins_with("g_") or not MonVar.BASE.has(nm) and not MonVar.BASE.values().has(nm) else 1.0)
	if nm.begins_with("g_"):
		m.set_shader_parameter("em", 1.15)     # 宝石が白く飛ばない明るさ
	if nm == "crystal":
		m.set_shader_parameter("em", 0.75)
	_mat[k] = m
	return m

## 使わなくなった階の素材を手放す（メモリ節約）
static func trim(keep: Array) -> void:
	for d in [_scn, _want]:
		for k in d.keys():
			if not keep.has(k) and (String(k).begins_with("v_") or String(k).begins_with("n_") or String(k).begins_with("g_") or String(k).begins_with("boss_") or _kinds.has(k)):
				d.erase(k)
	for k in _mat.keys():
		var b := String(k).split("#")[0]
		if not keep.has(b) and (b.begins_with("v_") or b.begins_with("n_") or b.begins_with("g_") or b.begins_with("boss_") or _kinds.has(b)):
			_mat.erase(k)

static func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)

## 動くもの（敵・人・獣）。戻り値は view25 の「rig」
static func rig(nm: String, sc: float = 1.0, ghost: bool = false, tint: Color = Color.WHITE) -> Dictionary:
	var s := scene(nm)
	if s == null:
		return {}
	var root := Node3D.new()
	var inst: Node3D = s.instantiate()
	inst.scale = Vector3.ONE * sc
	root.add_child(inst)
	var m: ShaderMaterial = mat(nm, ghost).duplicate()
	if tint != Color.WHITE:
		m.set_shader_parameter("orbc", tint)
	var ms: Array = []
	_meshes(inst, ms)
	for mi in ms:
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ghost else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.extra_cull_margin = 0.6
		mi.lod_bias = 32.0     # カメラの距離は一定なので、粗い形へ切り替えない
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if ap != null:
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for an in ["idle", "walk"]:
			if ap.has_animation(an):
				ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
		ap.play("idle")
		ap.seek(randf() * ap.current_animation_length, true)
	return {"root": root, "glb": true, "a4": true, "anim": ap, "cur": "idle", "atk": 0.0, "cast": false, "s": 1.0, "mat": m, "nm": nm, "acc": 0.0, "var": 0.88 + randf() * 0.24}

## 動かないもの
static func prop(nm: String, tint: Color = Color.WHITE) -> Node3D:
	var s := scene(nm)
	if s == null:
		return null
	var n: Node3D = s.instantiate()
	var m := mat(nm)
	if nm.begins_with("house") or nm in ["church", "tower", "stall0", "stall1", "station", "banner", "lamp", "cave", "shrine"]:
		m.set_shader_parameter("see", 1.0)
	if tint != Color.WHITE:
		var k := nm + "#" + tint.to_html()
		if not _mat.has(k):
			var d: ShaderMaterial = m.duplicate()
			d.set_shader_parameter("orbc", tint)
			_mat[k] = d
		m = _mat[k]
	var ms: Array = []
	_meshes(n, ms)
	for mi in ms:
		mi.material_override = m
		mi.lod_bias = 32.0
	return n

## 同じ物をたくさん置くとき（木・柵・がれき）：メッシュだけ取り出す
static func mesh(nm: String) -> Mesh:
	if not _mesh.has(nm):
		var s := scene(nm)
		_mesh[nm] = null
		if s != null:
			var n: Node3D = s.instantiate()
			var ms: Array = []
			_meshes(n, ms)
			if not ms.is_empty():
				_mesh[nm] = ms[0].mesh
			n.free()
	return _mesh[nm]

## 敵の種類 → [モデル名, 大きさ, 幽霊か, 杖か]
const SIZE := {"x_drag": 1.0, "x_bridge": 1.0, "x_smile": 1.0, "x_sewn": 1.0, "x_longneck": 1.0, "x_gape": 1.0, "x_faces": 1.2, "doll": 0.72, "fallen": 0.82, "brute": 1.12, "yeti": 1.12, "flesh": 1.08, "bombgolem": 1.12, "ironcolossus": 1.22, "faceless": 1.08, "wolf": 1.12, "cow": 1.12, "spider": 0.92, "crawler": 0.72, "scorp": 1.0, "bat": 0.9, "plant": 1.05, "blob": 1.0, "reaper2": 1.12, "necrolord": 1.1}
const GH := ["wraith", "nightghost", "bloodghost", "banshee", "frostwraith", "stormling", "prism"]
const CAST := ["mage", "hexer", "necro", "warded", "barriermage", "frostherald", "sunpriest", "necrolord", "priest", "archer", "soulleech", "manaeater", "voidwalker", "spider", "plant", "stormling", "prism"]
static func mon(t: String) -> Array:
	if NM.N.has(t):
		var d: Dictionary = NM.N[t]
		return [t, float(d["sz"]) * 1.12, bool(d["gh"]), bool(d["cast"])]
	var b: String = MonVar.BASE.get(t, t)
	var gh := GH.has(b)
	var sc: float = float(SIZE.get(t, SIZE.get(b, 1.0)))
	if MonVar.V.has(t):
		var v: Array = MonVar.V[t]
		gh = String(v[0]) == "ghost"
		var q: float = float(v[1].get("bigness", v[1].get("scale", 1.0)))
		if String(v[0]) == "hum":
			var bs := {"doll": 0.65, "fallen": 0.8, "brute": 1.3, "yeti": 1.5, "flesh": 1.25, "faceless": 1.45, "ironcolossus": 1.6, "bombgolem": 1.5}
			sc *= clampf(q / float(bs.get(b, 1.0)), 0.7, 1.35)
		elif String(v[0]) == "beast":
			sc *= clampf(q / 1.0 if b == "wolf" else q / 1.35, 0.8, 1.3)
		else:
			sc *= clampf(q, 0.65, 1.5)
	return [t, sc * 1.12, gh, CAST.has(b)]

## 状態に合わせて動きを切り替える（遠い敵は間引いて負荷を下げる）
static func animate(r: Dictionary, mv: bool, sw: float, dt: float, spd: float, far: bool) -> void:
	var ap: AnimationPlayer = r["anim"]
	if ap == null:
		return
	var want := "idle"
	if r.has("trig") and not r.has("trig0"):
		r["trig0"] = r["trig"]
	if r.has("trig") and int(r["trig"]) != int(r["trig0"]):
		# 主人公の技：決められた動きを、その場で始める
		r["trig0"] = r["trig"]
		var nm := String(r.get("act", ""))
		if nm == "":
			nm = String(r.get("atkn", "attack"))
			if nm == "punch" and int(r["trig"]) % 2 == 1:
				nm = "punch2"
		if nm == "cast" and String(r.get("sfx", "")) == "_s":
			nm = "cast_s"
		if nm == "iai" and int(r["trig"]) % 3 == 2 and float(r.get("actd", 0.0)) <= 0.0:
			nm = "attack"
		if ap.has_animation(nm):
			var l2: float = ap.get_animation(nm).length
			var s2: float = clampf(l2 / float(r["actd"]), 1.0, 4.5) if float(r.get("actd", 0.0)) > 0.0 else 1.45
			r["atk"] = l2 / s2 - 0.05
			ap.stop(true)
			ap.play(nm, 0.05, s2)
			ap.speed_scale = 1.0
			r["cur"] = nm
	if float(r["atk"]) > 0.0:
		r["atk"] = float(r["atk"]) - dt
		want = String(r["cur"])
	elif sw > 0.0 and not bool(r.get("swh", false)) and not r.has("trig"):
		want = String(r.get("atkn", "cast" if bool(r["cast"]) else "attack"))
		var ln: float = ap.get_animation(want).length
		var sp := 1.35 if ln < 1.1 else 1.6
		r["atk"] = ln / sp - 0.08
		ap.stop(true)
		ap.play(want, 0.06, sp)
		r["cur"] = want
	elif mv:
		want = "walk"
	r["swh"] = sw > 0.0
	if want == "idle" or want == "walk":
		var w2 := want + String(r.get("sfx", ""))       # 杖・槍・素手の構え
		if ap.has_animation(w2):
			want = w2
	if r["cur"] != want:
		r["cur"] = want
		ap.play(want, 0.16)
	if want.begins_with("walk"):
		ap.speed_scale = clampf(spd / (2.9 * float(r.get("stride", 1.0))), 0.45, 2.4) * float(r["var"])
	else:
		ap.speed_scale = float(r["var"]) if want.begins_with("idle") else 1.0
	r["acc"] = float(r["acc"]) + dt
	if not far or float(r["acc"]) > 0.06:
		ap.advance(float(r["acc"]))
		r["acc"] = 0.0

const FLOOR_SH := "
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D ta : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tn : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tp : filter_linear_mipmap, repeat_enable;
uniform sampler2D tb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D expl : filter_linear, repeat_disable;
uniform sampler2D aot : filter_linear, repeat_disable, hint_default_white;
uniform float useao = 0.0;
uniform sampler2D hgt : filter_linear, repeat_disable, hint_default_black;
uniform float useh = 0.0;
//TER_U
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 msz = vec2(120.0);
uniform float two = 0.0;
uniform float bk = 0.8;
uniform float em = 1.05;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; TANGENT = vec3(1.0, 0.0, 0.0); BINORMAL = vec3(0.0, 0.0, 1.0); }
void fragment() {
	vec2 u = wp.xz * 0.25;
	float n = texture(noise, wp.xz * 0.021).r;
	float n2 = texture(noise, wp.xz * 0.11 + 0.37).r;
	vec3 a = texture(ta, u).rgb; vec3 p = texture(tp, u).rgb;
	float k = smoothstep(0.46, 0.56, n * 0.7 + n2 * 0.3) * two;
	a = mix(a, texture(tb, u * 0.83 + 0.21).rgb * bk, k); p = mix(p, vec3(0.0, 0.95, 0.0), k);
	a *= tint * (0.55 + 0.62 * n) * (0.80 + 0.30 * n2);
	float vis = texture(expl, wp.xz / msz).r;
	if (useao > 0.0) { vec2 ao = texture(aot, wp.xz / msz).rg; a *= 0.34 + 0.66 * smoothstep(0.42, 0.98, ao.r); float wet = smoothstep(0.02, 0.45, ao.g); a *= 1.0 - 0.50 * wet; p.g = mix(p.g, 0.30, wet * 0.8); }
	NORMAL_MAP = texture(tn, u).rgb; NORMAL_MAP_DEPTH = 1.1 * (1.0 - 0.5 * k);
	//TER_F
	if (useh > 0.0) {
		// 高低差を読みやすく：低い所は暗く青く、高い所は明るく。崖の下には影、縁には明るい線、坂には段を付ける
		vec4 hg = texture(hgt, wp.xz / msz); float k2 = clamp(wp.y / 2.7, 0.0, 1.0);
		a *= mix(vec3(0.80, 0.86, 0.96), vec3(1.62, 1.50, 1.30), smoothstep(0.0, 1.0, k2));
		//TER_S
		a *= 1.0 - 0.72 * hg.r;
		a += (a * 0.45 + vec3(0.022, 0.019, 0.013)) * hg.g;
	}
	ALBEDO = a * vis * (1.0 - p.r * 0.8); ROUGHNESS = clamp(p.g, 0.22, 1.0); SPECULAR = 0.28;
	EMISSION = a * p.r * em * vis * (0.75 + 0.25 * sin(TIME * 1.3 + wp.x + wp.z));
}
"
const WALL_SH := "
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
uniform sampler2D ta : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tn : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D expl : filter_linear, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 msz = vec2(120.0);
uniform vec2 me = vec2(0.0);
uniform vec2 cd = vec2(0.7, 0.7);
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; vec3 t = abs(NORMAL.x) > 0.5 ? vec3(0.0, 0.0, -sign(NORMAL.x)) : vec3(sign(NORMAL.z), 0.0, 0.0); if (abs(NORMAL.y) > 0.5) { t = vec3(1.0, 0.0, 0.0); } TANGENT = t; BINORMAL = cross(NORMAL, t); }
void fragment() {
	bool top = abs(wn.y) > 0.5;
	// 主人公の手前に立ちはだかる壁は、網目状に透かして見えるようにする
	vec2 d = wp.xz - me; float al = dot(d, cd); float sd = length(d - cd * al);
	float hide = smoothstep(0.1, 0.9, al) * smoothstep(4.6, 3.2, al) * smoothstep(2.1, 1.2, sd) * smoothstep(0.35, 0.8, wp.y);
	if (hide > 0.0) { vec2 g = floor(mod(FRAGCOORD.xy, 4.0)); float b = fract((g.x * 5.0 + g.y * 7.0 + mod(g.x * g.y, 3.0) * 3.0) / 16.0); if (b < hide * 0.86) { discard; } }
	vec2 u = vec2((abs(wn.z) > 0.5 ? wp.x : wp.z) * 0.25, -wp.y * 0.25);
	vec3 a = top ? texture(tr, wp.xz * 0.25).rgb * 0.42 : texture(ta, u).rgb;
	if (!top) { NORMAL_MAP = texture(tn, u).rgb; NORMAL_MAP_DEPTH = mix(0.45, 1.3, smoothstep(2.0, 9.0, -VERTEX.z)); a *= 0.50 + 0.55 * smoothstep(0.0, 1.3, wp.y) - 0.25 * smoothstep(1.7, 2.4, wp.y); }
	float vis = texture(expl, (wp.xz + wn.xz * 0.25) / msz).r;
	ALBEDO = a * tint * vis; ROUGHNESS = 0.86; SPECULAR = 0.35;
}
"
const POND_SH := "
shader_type spatial;
render_mode blend_mix, specular_schlick_ggx, diffuse_lambert;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 col : source_color = vec3(0.02, 0.05, 0.05);
uniform float glow = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(noise, wp.xz * 0.35 + TIME * 0.018).r; float b = texture(noise, wp.xz * 0.5 - TIME * 0.022).r;
	float r = length(UV - 0.5) * 2.0;
	NORMAL = normalize(NORMAL + vec3((a - 0.5) * 0.9, (b - 0.5) * 0.9, 0.0));
	ALBEDO = col * (0.6 + a); ROUGHNESS = 0.06; SPECULAR = 0.9; EMISSION = col * glow * (0.6 + 1.2 * smoothstep(0.55, 0.7, a * 0.5 + b * 0.5));
	ALPHA = smoothstep(1.0, 0.86, r + (a - 0.5) * 0.16) * 0.93;
}
"
static func _t(n: String) -> Texture2D:
	return load(DIR + "t_" + n + ".webp")

# 階ごとの地面：[素材, 混ぜる素材, 色]
const GROUND := {1: ["dirt", "swamp", Color(0.95, 1.0, 0.85)], 2: ["dirt", "cobble", Color(0.85, 0.88, 0.95)], 3: ["slab", "", Color(1.0, 0.95, 0.88)], 4: ["sand", "", Color(0.80, 0.70, 0.60)], 5: ["slab", "sand", Color(1.25, 1.05, 0.78)], 6: ["slab", "", Color(1.25, 1.0, 0.66)],
	7: ["swamp", "dirt", Color(0.95, 1.05, 0.85)], 8: ["swamp", "dirt", Color(0.80, 1.1, 0.75)], 9: ["cobble", "slab", Color(0.85, 1.1, 0.8)], 10: ["snow", "", Color(0.44, 0.48, 0.58)], 11: ["snow", "dirt", Color(0.42, 0.47, 0.60)], 12: ["slab", "snow", Color(0.85, 1.0, 1.35)],
	13: ["ash", "", Color(1.0, 0.95, 0.92)], 14: ["slab", "cobble", Color(1.1, 0.95, 0.9)], 15: ["ashslab", "", Color(1.0, 0.92, 0.9)], 16: ["star", "", Color(1.0, 1.0, 1.05)], 17: ["starslab", "", Color(1.0, 1.0, 1.0)], 18: ["starslab", "ash", Color(1.05, 0.9, 1.0)]}
const WALLT := {3: Color(1.0, 0.95, 0.9), 5: Color(1.5, 1.2, 0.85), 6: Color(1.5, 1.15, 0.72), 9: Color(0.8, 1.1, 0.75), 12: Color(0.9, 1.1, 1.5), 14: Color(1.15, 0.95, 0.9), 15: Color(1.15, 0.72, 0.62), 17: Color(1.0, 0.85, 1.5), 18: Color(1.0, 0.72, 1.3)}

static func floor_mat(f: int, village: bool, cave: bool, noise: Texture2D, expl: Texture2D) -> ShaderMaterial:
	var g: Array = GROUND.get(f, GROUND[3])
	if village:
		g = ["cobble", "dirt", Color(0.92, 0.90, 0.88)]
	if cave:
		g = ["rock", "dirt", Color(0.85, 0.8, 0.78)]
	var s := Shader.new()
	s.code = FLOOR_SH
	var m := ShaderMaterial.new()
	m.shader = s
	for k in ["a", "n", "p"]:
		m.set_shader_parameter("t" + k, _t(g[0] + "_" + k))
	m.set_shader_parameter("tb", _t((g[1] if g[1] != "" else g[0]) + "_a"))
	m.set_shader_parameter("two", 1.0 if g[1] != "" else 0.0)
	m.set_shader_parameter("tint", g[2])
	m.set_shader_parameter("em", 0.32 if f == 13 and not village else 1.05)
	m.set_shader_parameter("bk", 0.34 if g[1] == "sand" else (0.5 if g[1] == "snow" else 0.8))
	m.set_shader_parameter("noise", noise)
	m.set_shader_parameter("expl", expl)
	return m

## 坂・崖・水底の地面：急な所は岩肌にする
const TER_U := "uniform sampler2D ra : source_color, filter_linear_mipmap, repeat_enable; uniform sampler2D rn : hint_normal, filter_linear_mipmap, repeat_enable; uniform vec3 rt = vec3(1.0); uniform float glow = 0.0; uniform float dkh = 1.0; global uniform vec4 pme; varying vec3 wn;"
const TER_F := "
	vec3 q = (VIEW_MATRIX * vec4(pme.xyz, 1.0)).xyz; float hide = smoothstep(0.7, 1.5, VERTEX.z - q.z) * smoothstep(2.6, 1.2, length(VERTEX.xy - q.xy)) * smoothstep(0.5, 0.9, wp.y - pme.y + 1.0) * (1.0 - pme.w);
	if (hide > 0.0) { vec2 g = floor(mod(FRAGCOORD.xy, 4.0)); float b = fract((g.x * 5.0 + g.y * 7.0 + mod(g.x * g.y, 3.0) * 3.0) / 16.0); if (b < hide * 0.8) { discard; } }
	vec3 nn = normalize(wn); float sl = smoothstep(0.93, 0.80, nn.y + (n2 - 0.5) * 0.10);
	if (sl > 0.0) { vec2 ru = (abs(nn.x) > abs(nn.z) ? vec2(wp.z, -wp.y) : vec2(wp.x, -wp.y)) * vec2(0.33, 0.30); vec3 r = texture(ra, ru).rgb * rt * (0.62 + 0.75 * n2); a = mix(a, r, sl); p = mix(p, vec3(0.0, 0.9, 0.0), sl); NORMAL_MAP = mix(NORMAL_MAP, texture(rn, ru).rgb, sl); NORMAL_MAP_DEPTH = 1.5; }
	if (wp.y < -0.02) { a *= mix(1.0, 0.25, smoothstep(0.0, dkh, -wp.y)); p.g = mix(p.g, 0.35, 0.6); }
	EMISSION_GLOW"
const TER_S := "if (hg.b > 0.02 && sl < 0.6) { float sp2 = length(nn.xz) / max(nn.y, 0.05); float st = 0.16; float fh = fract(wp.y / st); float w1 = sp2 / st; float jag = (n2 - 0.5) * 0.25; float dn = smoothstep(0.20 * w1, 0.0, fh + jag * w1 * 0.3); float up = smoothstep(1.0 - 0.26 * w1, 1.0, fh); a = mix(a, a * 1.18 + vec3(0.020, 0.016, 0.010), hg.b); a *= 1.0 - 0.70 * dn * hg.b; a += (a * 0.9 + vec3(0.03, 0.026, 0.018)) * up * hg.b; }"
static func ter_mat(base: ShaderMaterial, kind: int, rock: Color, brick: bool = false) -> ShaderMaterial:
	var m: ShaderMaterial = base.duplicate()
	var s := Shader.new()
	s.code = FLOOR_SH.replace("//TER_U", TER_U).replace("//TER_F", TER_F.replace("EMISSION_GLOW", "")).replace("void vertex() {", "void vertex() { wn = NORMAL;").replace("//TER_S", TER_S).replace("EMISSION = a", "EMISSION = vec3(1.0, 0.22, 0.03) * glow * vis * smoothstep(0.5, -0.30, wp.y) * smoothstep(0.97, 0.75, wn.y) * (0.5 + n2) + a")
	m.shader = s
	var b := "brick" if brick else "rock"
	m.set_shader_parameter("ra", _t(b + "_a"))
	m.set_shader_parameter("rn", _t(b + "_n"))
	m.set_shader_parameter("rt", Vector3(rock.r, rock.g, rock.b))
	m.set_shader_parameter("glow", 0.55 if kind == 3 else 0.0)
	m.set_shader_parameter("dkh", 0.8 if kind != 4 else 2.6)
	return m

static func wall_mat(f: int, cave: bool, expl: Texture2D) -> ShaderMaterial:
	var s := Shader.new()
	s.code = WALL_SH
	var m := ShaderMaterial.new()
	m.shader = s
	var b := "rock" if cave else "brick"
	m.set_shader_parameter("ta", _t(b + "_a"))
	m.set_shader_parameter("tn", _t(b + "_n"))
	m.set_shader_parameter("tr", _t("rock_a"))
	m.set_shader_parameter("tint", Color(1, 1, 1) if cave else WALLT.get(f, Color(1, 1, 1)))
	m.set_shader_parameter("expl", expl)
	return m


## 近くの相手へ、顔を向ける（体の向きとの差 dy だけ、頭の骨を回す）
static func look(r: Dictionary, dy: float, dt: float) -> void:
	if not r.has("sk"):
		var sk = (r["root"] as Node).find_child("Skeleton3D", true, false)
		r["sk"] = sk
		r["hb"] = (sk as Skeleton3D).find_bone("head") if sk != null else -1
		r["nb"] = (sk as Skeleton3D).find_bone("neck") if sk != null else -1
		r["ly"] = 0.0
	if int(r["hb"]) < 0:
		return
	var sk2: Skeleton3D = r["sk"]
	r["ly"] = lerpf(float(r["ly"]), clampf(dy, -0.95, 0.95) if absf(dy) < 1.9 else 0.0, 1.0 - exp(-5.0 * dt))
	if absf(float(r["ly"])) < 0.02 or float(r["acc"]) != 0.0:
		return      # 間引いて動かしていない回は、前の姿勢のまま
	for e in [[int(r["nb"]), 0.4], [int(r["hb"]), 0.6]]:
		if int(e[0]) < 0:
			continue
		# 体の上下の軸まわりに回す
		var g := sk2.get_bone_global_pose(int(e[0])).basis.orthonormalized()
		var ax := (g.inverse() * Vector3.UP).normalized()
		sk2.set_bone_pose_rotation(int(e[0]), sk2.get_bone_pose_rotation(int(e[0])) * Quaternion(ax, float(r["ly"]) * float(e[1])))
