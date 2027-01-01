extends RefCounted
## 最高画質モード：描いた3Dの画面と奥行きから、光と影をもう一段作る
##  隅の影・照り返し・接する所の細い影・水たまりの映りこみ・灯りが霧を照らす光・月明かりの筋・本物の灯りの影・にじむ光
var v                       # view25
var m
var on := false
var q: MeshInstance3D
var mt: ShaderMaterial
var wet := 0.0
var lv := -1                # いまの重さの段（0=全部 1=軽め）

const SH := "
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform sampler2D dep : hint_depth_texture, filter_nearest;
uniform sampler2D nz : filter_linear_mipmap, repeat_enable;
uniform sampler2D ex : filter_linear, repeat_disable;
uniform vec4 lp[8];
uniform vec3 lc[8];
uniform int ln = 0;
uniform vec3 sund = vec3(0.0, 1.0, 0.0);
uniform vec3 sunc = vec3(0.0);
uniform vec3 fogc = vec3(0.02);
uniform vec3 skyc = vec3(0.03);
uniform float gy = 0.0;
uniform float wet = 0.0;
uniform float fogk = 1.0;
uniform float tpv = 0.0;
uniform int ns = 14;
uniform int nr = 30;
uniform int nc = 12;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
#define VP(u) vpd(u, textureLod(dep, u, 0.0).r, INV_PROJECTION_MATRIX)
vec3 vpd(vec2 uv, float d, mat4 ip) { vec4 p = ip * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0); return p.xyz / p.w; }
vec2 pj(vec3 p, mat4 pm) { vec4 c = pm * vec4(p, 1.0); return c.xy / c.w * 0.5 + 0.5; }
void fragment() {
	vec2 uv = SCREEN_UV; vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 c = texture(scr, uv).rgb;
	float raw = texture(dep, uv).r; bool sky = raw > 0.99999;
	vec3 p = VP(uv);
	vec3 pr = VP(uv + vec2(px.x, 0.0)), pl = VP(uv - vec2(px.x, 0.0));
	vec3 pu = VP(uv + vec2(0.0, px.y)), pd = VP(uv - vec2(0.0, px.y));
	vec3 dx = abs(pr.z - p.z) < abs(p.z - pl.z) ? pr - p : p - pl; vec3 dy = abs(pu.z - p.z) < abs(p.z - pd.z) ? pu - p : p - pd;
	vec3 n = normalize(cross(dx, dy)); vec3 vw = normalize(-p); if (dot(n, vw) < 0.0) { n = -n; }
	float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 w = (INV_VIEW_MATRIX * vec4(p, 1.0)).xyz; vec3 wn = mat3(INV_VIEW_MATRIX) * n;
	vec3 o = c;
	if (!sky) {
		// 隅の影と、まわりの色の照り返し
		float R = 0.62; float rs = clamp(R * PROJECTION_MATRIX[1][1] * 0.5 / max(0.2, -p.z), 0.004, 0.16); float asp = VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		float ao = 0.0; vec3 gi = vec3(0.0);
		for (int i = 0; i < ns; i++) {
			float k = (float(i) + 0.5 + ign * 0.6) / float(ns); float an = float(i) * 2.39996 + ign * 6.2831; vec2 su = uv + vec2(cos(an) * asp, sin(an)) * rs * k;
			vec3 s = VP(su) - p; float d2 = dot(s, s); float dn = dot(s, n); float fa = max(0.0, 1.0 - d2 / (R * R * 1.4));
			float h = max(0.0, dn - 0.018 - 0.0006 * -p.z) / sqrt(d2 + 0.0008) * fa; ao += h; gi += min(textureLod(scr, su, 0.0).rgb, vec3(1.6)) * h;
		}
		ao = clamp(1.0 - ao * 2.35 / float(ns), 0.0, 1.0); gi *= 1.5 / float(ns);
		float lit = clamp(max(c.r, max(c.g, c.b)) * 1.4, 0.0, 1.0);
		o *= mix(mix(0.30, 1.0, ao), 1.0, lit * lit * 0.55);
		o += gi * (0.30 + 0.5 * c) * 0.55;
		// 物が地面に接する所の細い影（月明かりと、いちばん近い灯り）
		float sh = 0.0;
		for (int j = 0; j < 2; j++) {
			vec3 wd = sund; float len = 0.75; float amt = 0.34;
			if (j == 1) { if (ln < 1) { break; } wd = lp[0].xyz - w; float l0d = length(wd); len = min(0.8, l0d); amt = 0.5 * smoothstep(lp[0].w, 0.0, l0d); if (amt < 0.02) { break; } }
			vec3 d = normalize((VIEW_MATRIX * vec4(wd, 0.0)).xyz); vec3 p0 = p + n * 0.02; float st = len / float(nc);
			if (dot(d, n) < 0.02) { continue; }
			for (int i = 0; i < nc; i++) {
				float t = (float(i) + ign + 0.15) * st; vec3 s = p0 + d * t; vec2 u = pj(s, PROJECTION_MATRIX);
				if (u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0) { break; }
				float dz = VP(u).z - s.z;
				if (dz > 0.012 + 0.02 * t && dz < 0.55) { sh = max(sh, amt * (1.0 - t / len * 0.75)); break; }
			}
		}
		o *= 1.0 - sh;
		// ぬれた地面と水たまり：灯りと物が映りこむ
		float flat_ = smoothstep(0.955, 0.992, wn.y) * smoothstep(0.42, 0.20, abs(w.y - gy));
		if (wet > 0.0 && flat_ > 0.0) {
			float a = texture(nz, w.xz * 0.055).r * 0.66 + texture(nz, w.xz * 0.21 + 0.4).r * 0.34; float pud = smoothstep(0.515, 0.57, a) * flat_ * wet; float damp = (0.25 + 0.75 * smoothstep(0.40, 0.56, a)) * flat_ * wet;
			vec2 rp = vec2(texture(nz, w.xz * 0.9 + TIME * 0.035).r - 0.5, texture(nz, w.xz * 0.9 - TIME * 0.030 + 0.5).r - 0.5);
			vec2 rough = vec2(dFdx(c.g), dFdy(c.g));
			vec3 rn = normalize(vec3(0.0, 1.0, 0.0) + vec3(rp.x, 0.0, rp.y) * mix(0.34, 0.055, pud) + vec3(wn.x, 0.0, wn.z) * 0.3 * (1.0 - pud));
			vec3 wv = normalize(mat3(INV_VIEW_MATRIX) * vw); vec3 rw = reflect(-wv, rn); vec3 rv = normalize((VIEW_MATRIX * vec4(rw, 0.0)).xyz);
			float fr = 0.10 + 0.90 * pow(1.0 - clamp(dot(wv, rn), 0.0, 1.0), 4.0);
			vec3 rc = skyc * (0.7 + 0.6 * texture(nz, rw.xz * 0.4 + w.xz * 0.01).r);
			if (pud > 0.02) {
				float t = 0.05 + 0.05 * ign; float stp = 0.07; vec3 s0 = p + n * 0.03;
				for (int i = 0; i < nr; i++) {
					vec3 s = s0 + rv * t; vec2 u = pj(s, PROJECTION_MATRIX); if (u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0) { break; }
					float dz = VP(u).z - s.z;
					if (dz > 0.0 && dz < stp * 2.6 + 0.12) { vec2 e = smoothstep(vec2(0.0), vec2(0.08), u) * smoothstep(vec2(1.0), vec2(0.92), u); rc = mix(rc, textureLod(scr, u, 0.0).rgb * 1.15, e.x * e.y); break; }
					t += stp; stp *= 1.11;
				}
			}
			vec3 sp = vec3(0.0);
			for (int i = 0; i < ln; i++) { vec3 L = lp[i].xyz - w; float d = length(L); L /= max(d, 0.01); float at = pow(max(0.0, 1.0 - d / (lp[i].w * 1.7)), 2.0); float h = max(0.0, dot(rn, normalize(L + wv))); sp += lc[i] * at * (pow(h, 900.0) * 0.14 * pud + pow(h, 34.0) * 0.020 * damp); }
			float h1 = max(0.0, dot(rn, normalize(normalize(sund) + wv))); sp += sunc * (pow(h1, 500.0) * 2.0 * pud + pow(h1, 60.0) * 0.10 * damp);
			o *= 1.0 - 0.58 * pud - 0.16 * damp * (1.0 - pud);
			o += rc * clamp(fr * 3.4, 0.0, 0.90) * pud + sp * mix(0.45, 1.0, ao) * (1.0 - sh);
		}
	}
	// 空気：灯りが霧を照らす光・低い霧・月明かりの筋
	vec3 ro = INV_VIEW_MATRIX[3].xyz; vec3 rd = w - ro; float tm = min(length(rd), 130.0); rd = normalize(rd);
	vec3 air = vec3(0.0);
	for (int i = 0; i < ln; i++) {
		vec3 e = ro - lp[i].xyz; float b = dot(rd, e); float cc = dot(e, e) - b * b; float s = 1.0 / sqrt(max(0.02, cc) + 0.10); float ig = s * (atan((tm + b) * s) - atan(b * s));
		float rr = lp[i].w * 0.72; float cut = smoothstep(rr, 0.0, sqrt(max(0.0, cc))); vec3 cp = ro + rd * clamp(-b, 0.0, tm);
		float n3 = texture(nz, (cp.xz + cp.y * 0.3) * 0.045 + vec2(-TIME * 0.016, TIME * 0.010)).r; air += mix(lc[i], vec3(dot(lc[i], vec3(0.33))), 0.30) * ig * cut * cut * (0.70 + 0.6 * smoothstep(0.3, 0.75, n3));
	}
	o += air / (1.0 + 0.05 * max(air.r, max(air.g, air.b))) * 0.0085 * fogk;
	float hg = max(0.0, w.y - gy); float f1 = texture(nz, w.xz * 0.05 + TIME * vec2(0.007, 0.004)).r; float f2 = texture(nz, w.xz * 0.13 - TIME * vec2(0.011, 0.006)).r;
	float fd = smoothstep(0.34, 0.80, f1 * 0.6 + f2 * 0.4) * exp(-hg * 1.5) * (sky ? 0.0 : 1.0) * smoothstep(0.5, 6.0, tm);
	o = mix(o, fogc + air * 0.010, clamp(fd * 0.34 * fogk, 0.0, 0.6));
	float ray = 0.0;
	for (int i = 0; i < 6; i++) { float t = tm - (float(i) + ign) * 0.55 - 0.1; vec3 s = ro + rd * max(0.0, t); if (s.y > gy + 4.2) { break; } vec2 g = (s.xz - sund.xz / max(0.2, sund.y) * (s.y - gy)) * 0.085; float a = texture(nz, g + TIME * 0.0016).r * 0.7 + texture(nz, g * 2.9 + 0.3).r * 0.3; ray += smoothstep(0.50, 0.70, a); }
	o += sunc * ray / 6.0 * 0.085 * fogk;
	if (!sky) { o *= smoothstep(0.02, 0.55, texture(ex, w.xz / 120.0).r); }      // まだ行っていない所は見せない
	o *= 1.14; float pk = max(o.r, max(o.g, o.b)); o /= 1.0 + max(0.0, pk - 0.9) * 0.30;
	ALBEDO = max(o, vec3(0.0));
}"

func _init(vw) -> void:
	v = vw
	m = vw.main

func want() -> bool:
	return bool(m.gs.get("ultra", false)) and v.hq and v.stage != null and v.aq < 3

func _turn(b: bool) -> void:
	on = b
	lv = -1
	var mob := OS.has_feature("mobile")
	if b and q == null:
		q = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2, 2)
		q.mesh = qm
		q.extra_cull_margin = 16000.0
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mt = ShaderMaterial.new()
		mt.render_priority = -127          # 炎や煙より先。不透明な物をぜんぶ描いたあと
		var s := Shader.new()
		s.code = SH
		mt.shader = s
		mt.set_shader_parameter("nz", v.noise_tex)
		mt.set_shader_parameter("ex", v.expl_tex)
		q.material_override = mt
		v.cam3.add_child(q)
		q.position = Vector3(0, 0, -2)
	if q != null:
		q.visible = b
	v.sub.use_hdr_2d = b
	var e: Environment = v.env
	e.glow_enabled = b
	e.glow_intensity = 0.75
	e.glow_strength = 1.05
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 0.95
	e.glow_hdr_scale = 2.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	RenderingServer.directional_shadow_atlas_set_size((8192 if not mob else 2048) if b else 4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if b and not mob else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if b and not mob else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	v.sub.positional_shadow_atlas_size = (4096 if not mob else 2048) if b else 2048
	for l in v.lamps:
		l.shadow_enabled = false

## 画面の細かさの倍率
func res() -> float:
	if not on or v.aq > 0:
		return 1.0
	return 1.25 if OS.has_feature("mobile") else 1.5

func msaa() -> int:
	return Viewport.MSAA_4X if not OS.has_feature("mobile") else Viewport.MSAA_DISABLED

func update() -> void:
	var w := want()
	if w != on:
		_turn(w)
	if not on:
		return
	var mob := OS.has_feature("mobile")
	var l2: int = 1 if mob or v.aq > 0 else 0
	if l2 != lv:
		lv = l2
		mt.set_shader_parameter("ns", 14 if lv == 0 else 8)
		mt.set_shader_parameter("nr", 30 if lv == 0 else 18)
		mt.set_shader_parameter("nc", 12 if lv == 0 else 7)
	# 灯り：近い順に並んでいる。最初の1つ（主人公のランタン）は、空気を照らす光には使わない
	var ps := PackedVector4Array()
	var cs := PackedVector3Array()
	var sh := 0
	var mxs := 3 if lv == 0 else 1
	for i in v.lamps.size():
		var o: OmniLight3D = v.lamps[i]
		var use: bool = o.visible and o.light_energy > 0.05
		var cast: bool = use and i > 0 and sh < mxs and bool(m.gs["shadow"]) and v.aq < 2
		if o.shadow_enabled != cast:
			o.shadow_enabled = cast
			o.shadow_bias = 0.06
			o.shadow_normal_bias = 1.4
			o.shadow_blur = 1.6
			o.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID if mob else OmniLight3D.SHADOW_CUBE
		if cast:
			sh += 1
		if use and i > 0:
			ps.append(Vector4(o.global_position.x, o.global_position.y, o.global_position.z, o.omni_range))
			var c: Color = o.light_color.srgb_to_linear() * o.light_energy
			cs.append(Vector3(c.r, c.g, c.b))
	mt.set_shader_parameter("ln", ps.size())
	while ps.size() < 8:
		ps.append(Vector4(0, -99, 0, 1))
		cs.append(Vector3.ZERO)
	mt.set_shader_parameter("lp", ps)
	mt.set_shader_parameter("lc", cs)
	var sd: Vector3 = v.sun.global_transform.basis.z
	mt.set_shader_parameter("sund", sd)
	var sc: Color = v.sun.light_color.srgb_to_linear() * v.sun.light_energy
	mt.set_shader_parameter("sunc", Vector3(sc.r, sc.g, sc.b))
	mt.set_shader_parameter("gy", v.foc_h)
	var out: bool = v.ceil_h <= 0.0
	var f: int = m.floor_no
	var dry: bool = m.mode == "" and f in [4, 13] and not m._in_village()
	var snow: bool = m.mode == "" and f in [10, 11] and not m._in_village()
	wet = 0.0 if dry else (0.35 if snow else (1.0 if m.mode != "cow" else 0.5))
	mt.set_shader_parameter("wet", wet)
	var fc: Color = (v.mist_mat.get_shader_parameter("col") if v.mist_mat != null else Color(0.2, 0.25, 0.33)) as Color
	fc = fc.srgb_to_linear()
	var nf: float = m.tod_nf if m._outdoor() else 1.0
	var bk: float = lerpf(1.2, 0.55, nf) * (0.35 if m.blackout_t > 0.0 else 1.0)
	mt.set_shader_parameter("fogc", Vector3(fc.r, fc.g, fc.b) * bk)
	mt.set_shader_parameter("skyc", Vector3(fc.r, fc.g, fc.b) * bk * (2.2 if out else 0.8) + Vector3(0.006, 0.008, 0.014))
	mt.set_shader_parameter("fogk", 1.0 if out else 0.85)
	mt.set_shader_parameter("tpv", 1.0 if v.tp else 0.0)
