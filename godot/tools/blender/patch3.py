import re
p='view25.gd'; s=open(p).read()
def rep(a,b,n=1):
    global s
    assert a in s,a[:90]; s=s.replace(a,b,n)
rep('const Models = preload("res://models25.gd")','const Models = preload("res://models25.gd")\nconst A4 = preload("res://art4.gd")\nconst Stage4 = preload("res://stage4.gd")\nvar stage                    # 最高画質の舞台（新しい3D素材が入っているとき）\nvar mist_mat: ShaderMaterial\nvar mist: MeshInstance3D')
rep('	ready_ok = true\n','''	if A4.has("house0"):
		stage = Stage4.new()
		stage.setup(self, ent_root)
	ready_ok = true
''')
# 村の物の判定
rep('return hq and P3D.has(i) and Props.scene(P3D[i]) != null','return hq and P3D.has(i) and (stage != null or Props.scene(P3D[i]) != null)')
rep('return hq and Props.scene("loco") != null and Props.scene("coach") != null','return hq and (stage != null or (Props.scene("loco") != null and Props.scene("coach") != null))')
a=s.index('func sync_train(dt: float)'); b=s.index('func _hero3(')
t=s[a:b].replace('Props.make(','_prop(').replace('	Props.set_flick(','	if stage == null:\n		Props.set_flick(')
s=s[:a]+t+'''func _prop(nm: String) -> Node3D:
	return A4.prop(nm) if stage != null else Props.make(nm)

## カメラに映る範囲か
func on_screen(p: Vector3, r: float) -> bool:
	var q := cam3.global_transform.affine_inverse() * (p + Vector3(0, 1.0, 0))
	if q.z > 0.0:
		return false
	var hh: float = -q.z * tan(deg_to_rad(cam3.fov * 0.5))
	var hw: float = hh * float(sub.size.x) / maxf(1.0, float(sub.size.y))
	return absf(q.x) < hw + r and absf(q.y) < hh + r

'''+s[b:]
# 列車の大きさ：新しい客車は長い
rep('	sun.directional_shadow_max_distance = 80.0 if on else 42.0\n','''	sun.directional_shadow_max_distance = 78.0 if on else 42.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if on else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	key = ""
''')
rep('	sub.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_2X\n	if not on:\n','	sub.msaa_3d = Viewport.MSAA_2X\n	if mist != null:\n		mist.visible = on\n	if not on:\n		if stage != null:\n			stage.clear_rigs()\n')
rep('	if hq:\n		sync_entities(dt)','	if hq:\n		if stage != null:\n			stage.sync(dt)\n		else:\n			sync_entities(dt)')
# 光は配置が済んでから（舞台の光源を使う）
rep('	_ensure_geo()\n	_update_light(dt)\n','	_ensure_geo()\n	if stage == null or not hq:\n		_update_light(dt)\n')
rep('	expl_t -= dt\n','	if stage != null and hq:\n		_light4(dt)\n	expl_t -= dt\n')
rep('	root.add_child(geo)\n	_build_geo()','	root.add_child(geo)\n	if stage != null and hq:\n		stage.build(geo)\n	else:\n		_build_geo()')
rep('func _ensure_geo() -> void:','''## 最高画質の光：月明かりは冷たく弱く、灯りは暖かく。暗がりを残して怖さを出す
func _light4(dt: float) -> void:
	var od: bool = main._outdoor()
	var nf: float = main.tod_nf if od else 0.0
	var dusk: float = main.tod_dusk if od else 0.0
	var out: bool = main.OUT_FLOORS.has(main.floor_no) and main.mode == ""
	var amb: Array = main.AMB[clampi(main.floor_no - 1, 0, 17)]
	var ac := Color(float(amb[5]) / 255.0, float(amb[6]) / 255.0, float(amb[7]) / 255.0)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.fog_density = 0.0
	env.fog_enabled = false
	var bg := Color(0.008, 0.009, 0.013)
	if main._in_village() and main.mode == "":
		sun.light_color = Color(0.50, 0.62, 1.0)
		sun.light_energy = 0.75
		env.ambient_light_color = Color(0.20, 0.25, 0.42)
		env.ambient_light_energy = 0.75
	elif out:
		var night := Color(1.0, 0.25, 0.18) if main.tod_blood and nf > 0.4 else Color(0.48, 0.60, 1.0)
		sun.light_color = Color(0.95, 0.90, 0.80).lerp(night, nf).lerp(Color(1.0, 0.45, 0.22), clampf(dusk, 0.0, 1.0) * 0.6)
		sun.light_energy = lerpf(0.95, 0.60, nf)
		env.ambient_light_color = Color(0.34, 0.37, 0.44).lerp(Color(0.16, 0.20, 0.36), nf)
		env.ambient_light_energy = lerpf(0.80, 0.72, nf)
	else:
		sun.light_color = Color(0.55, 0.62, 0.95).lerp(ac, 0.35)
		sun.light_energy = 0.34
		env.ambient_light_color = Color(0.17, 0.18, 0.25).lerp(ac * 0.3, 0.45)
		env.ambient_light_energy = 0.85
	env.background_color = bg
	if mist == null:
		mist = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(46, 46)
		mist.mesh = pm
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist_mat = ShaderMaterial.new()
		var ms := Shader.new()
		ms.code = "shader_type spatial; render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled; uniform sampler2D noise : repeat_enable, filter_linear_mipmap; uniform vec3 col : source_color = vec3(0.2); uniform float amt = 0.3; uniform vec2 me; varying vec3 wp; void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; } void fragment() { float a = texture(noise, wp.xz * 0.045 + TIME * vec2(0.006, 0.004)).r; float b = texture(noise, wp.xz * 0.11 - TIME * vec2(0.010, 0.007)).r; float d = smoothstep(0.42, 0.78, a * 0.62 + b * 0.38); float r = length(wp.xz - me); ALBEDO = col; ALPHA = d * amt * smoothstep(1.2, 5.0, r) * smoothstep(22.0, 15.0, r); }"
		mist_mat.shader = ms
		mist_mat.set_shader_parameter("noise", noise_tex)
		mist.material_override = mist_mat
		root.add_child(mist)
	mist.position = Vector3(foc.x, 0.42, foc.y)
	mist_mat.set_shader_parameter("me", main.ppos)
	var mc := Color(0.20, 0.25, 0.33)
	if out and (main.floor_no == 7 or main.floor_no == 8):
		mc = Color(0.18, 0.28, 0.14)
	elif out and main.floor_no == 13:
		mc = Color(0.30, 0.14, 0.09)
	elif out and main.floor_no == 4:
		mc = Color(0.36, 0.28, 0.18)
	elif main.floor_no >= 16:
		mc = Color(0.24, 0.16, 0.40)
	mist_mat.set_shader_parameter("col", mc)
	mist_mat.set_shader_parameter("amt", 0.42 if out or main._in_village() else 0.22)
	# 灯り：自分のランタン＋近い順に7つ
	var bo: float = 0.35 if main.blackout_t > 0.0 else 1.0
	var pl: OmniLight3D = lamps[0]
	pl.position = Vector3(main.ppos.x + 0.4, 2.3, main.ppos.y + 0.4)
	pl.light_color = Color(1.0, 0.80, 0.55)
	pl.light_energy = (2.5 + 0.14 * sin(main.t_total * 9.0) + 0.08 * sin(main.t_total * 23.0)) * bo
	pl.omni_range = 9.0 if bo == 1.0 else 5.0
	pl.omni_attenuation = 1.25
	var cand: Array = stage.lights
	if main.mode == "":
		for vl in main.vil_lights:
			var vp: Vector2 = vl[0]
			if vp.distance_squared_to(main.ppos) < 420.0:
				var vc: Color = vl[2]
				cand.append([vp, Color(vc.r, vc.g, vc.b), 2.2, 7.0, 1.9])
	var mp: Vector2 = main.ppos
	cand.sort_custom(func(a, b): return Vector2(a[0]).distance_squared_to(mp) < Vector2(b[0]).distance_squared_to(mp))
	for i in range(1, lamps.size()):
		var o: OmniLight3D = lamps[i]
		if i - 1 < cand.size():
			var c: Array = cand[i - 1]
			var pp: Vector2 = c[0]
			o.visible = true
			o.position = Vector3(pp.x, float(c[4]), pp.y)
			o.light_color = c[1]
			o.light_energy = float(c[2]) * bo * (0.84 + 0.10 * sin(main.t_total * 11.0 + pp.x * 3.0) + 0.06 * sin(main.t_total * 27.0 + pp.y * 5.0))
			o.omni_range = float(c[3])
		else:
			o.visible = false

func _ensure_geo() -> void:''')
rep('func set_on(on: bool) -> void:','func a4_on() -> bool:\n	return hq and stage != null\n\nfunc set_on(on: bool) -> void:')
open(p,'w').write(s)

p='main.gd'; s=open(p).read()
rep('## 2.5Dの','## 2.5Dの') if '## 2.5Dの' in s else None
rep('func walkable(x: float, y: float) -> bool:','''## 最高画質の3D素材で描いているか（true のとき、同じ物の絵は重ねて描かない）
func a4() -> bool:
	return hq_on and v25 != null and v25.a4_on()

func walkable(x: float, y: float) -> bool:''')
# 2D絵を消す
rep('	for f in fence:\n		var fc: Vector2i = f\n		fi += 1\n','	for f in (fence if not a4() else []):\n		var fc: Vector2i = f\n		fi += 1\n')
rep('	for tp in torches:\n		if absf(tp.x - ppos.x) + absf(tp.y - ppos.y) > 34.0:','	for tp in (torches if not a4() else []):\n		if absf(tp.x - ppos.x) + absf(tp.y - ppos.y) > 34.0:')
rep('	if gate_on:\n		_draw_portal(','	if gate_on and not a4():\n		_draw_portal(')
rep('	if portal_on:\n		_draw_portal(n, portal_a)','	if portal_on and not a4():\n		_draw_portal(n, portal_a)')
rep('		for q in 3:\n			n.draw_arc(Vector2.ZERO, 26.0 - q * 6.0,','		for q in (3 if not a4() else 0):\n			n.draw_arc(Vector2.ZERO, 26.0 - q * 6.0,')
rep('		n.draw_circle(Vector2.ZERO, 14.0, Color(1.0, 0.8, 0.3, 0.3))\n		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)\n		n.draw_string(font, sc + Vector2(-20, -20), "階段"','		if not a4():\n			n.draw_circle(Vector2.ZERO, 14.0, Color(1.0, 0.8, 0.3, 0.3))\n		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)\n		n.draw_string(font, sc + Vector2(-20, -20), "階段"')
rep('	for sp in specials:\n		var sc2 := iso(sp["p"])','	for sp in (specials if not a4() else []):\n		var sc2 := iso(sp["p"])')
rep('	_draw_ponds(n)\n	_draw_ills(n)\n','	if not a4():\n		_draw_ponds(n)\n		_draw_ills(n)\n')
rep('	if mode == "cave":\n		_draw_portal(n, cave_exit','	if mode == "cave" and not a4():\n		_draw_portal(n, cave_exit')
rep('		var pu := 0.5 + 0.5 * sin(t_total * 22.0)\n		n.draw_set_transform(c, 0.0, Vector2(1.0, 0.47))','''		var pu := 0.5 + 0.5 * sin(t_total * 22.0)
		if a4():
			# 台座は3Dモデル。炎・毒の煙・発動の予告だけ重ねる
			if st == 1:
				n.draw_set_transform(c, 0.0, Vector2(1.0, 0.6))
				n.draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 24, Color(1.0, 0.3, 0.2, 0.35 + 0.45 * pu), 2.0)
				n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			elif st == 2 and kk == "F":
				for fk in 5:
					var fx := float(fk - 2) * 6.0
					var fh := 34.0 + 16.0 * sin(t_total * 21.0 + float(fk) * 2.1)
					n.draw_colored_polygon(PackedVector2Array([c + Vector2(fx - 6.0, 0), c + Vector2(fx + 6.0, 0), c + Vector2(fx + pu * 3.0, -fh)]), Color(1.0, 0.45 + 0.1 * float(fk % 2), 0.12, 0.55))
			elif st == 2 and kk == "G":
				for gk in 4:
					n.draw_circle(c + Vector2(12.0 * sin(t_total * 2.0 + float(gk) * 1.7), -8.0 - 9.0 * float(gk)), 15.0 - float(gk) * 1.5, Color(0.42, 0.8, 0.28, 0.16))
			continue
		n.draw_set_transform(c, 0.0, Vector2(1.0, 0.47))''')
rep('''			var ctx2 := obj_tex("cave")
			if ctx2 != null:''','''			var ctx2 := obj_tex("cave")
			if ctx2 != null and not a4():''')
rep('''		var tx := obj_tex(key)
		if tx != null:
			n.draw_texture(tx, iso(wp) - OBJ_ANCH.get(key, Vector2(30, 60)))''','''		if a4():
			continue
		var tx := obj_tex(key)
		if tx != null:
			n.draw_texture(tx, iso(wp) - OBJ_ANCH.get(key, Vector2(30, 60)))''')
# イベント2D
rep('	if ev4.has("hands"):\n		for sp in ev4["hands"]["spots"]:','	if ev4.has("hands"):\n		for sp in (ev4["hands"]["spots"] if not a4() else []):')
rep('	if ev4.has("coffin"):\n		var cc := iso(ev4["coffin"]["p"])','	if ev4.has("coffin") and not a4():\n		var cc := iso(ev4["coffin"]["p"])')
rep('	if ev4.has("girl"):\n		var g: Dictionary = ev4["girl"]\n		var gc := iso(g["p"])','	if ev4.has("girl") and not a4():\n		var g: Dictionary = ev4["girl"]\n		var gc := iso(g["p"])')
rep('	if ev5.has("spring"):\n		var c := iso(ev5["spring"]["p"])','	if ev5.has("spring") and not a4():\n		var c := iso(ev5["spring"]["p"])')
rep('			var mp := mc + Vector2(120.0, -420.0) * (1.0 - u)\n','			if a4():\n				continue\n			var mp := mc + Vector2(120.0, -420.0) * (1.0 - u)\n')
rep('	if ev5.has("anc"):\n		var an: Dictionary = ev5["anc"]\n		var ac := iso(','	if ev5.has("anc") and not a4():\n		var an: Dictionary = ev5["anc"]\n		var ac := iso(')
rep('	if ev5.has("wander"):\n		var wc := iso(','	if ev5.has("wander") and not a4():\n		var wc := iso(')
rep('	if float(ev3t["horse"]) > 0.0:\n		var hf :=','	if float(ev3t["horse"]) > 0.0 and not a4():\n		var hf :=')
rep('	if ev3.has("par"):\n		var par: Dictionary = ev3["par"]\n		var al :=','	if ev3.has("par") and not a4():\n		var par: Dictionary = ev3["par"]\n		var al :=')
rep('		else:\n			var hc := iso(hh["p"])\n','		elif not a4():\n			var hc := iso(hh["p"])\n')
# 従者
rep('		n.draw_texture_rect_region(tx, Rect2(s + Vector2(-80.0, -124.8) * 0.77, Vector2(160.0, 160.0) * 0.77), _msrc(tx, f, d), Color(0.75, 1.0, 0.9))','		if not a4():\n			n.draw_texture_rect_region(tx, Rect2(s + Vector2(-80.0, -124.8) * 0.77, Vector2(160.0, 160.0) * 0.77), _msrc(tx, f, d), Color(0.75, 1.0, 0.9))')
# 主の名前とゲージの高さ
i=s.index('func _draw_boss('); j=s.index('\nclass Actors',i); t=s[i:j]
t=t.replace('	var bc := iso(boss["p"])\n','	var bc := iso(boss["p"])\n	if a4():\n		bc.y += 128.0 if mode == "" or mode == "cave" else 45.0     # 3Dの背丈に合わせて名前を下げる\n',1).replace('	for ma in maoes:','	for ma in maoes:',1)
s=s[:i]+t+s[j:]
open(p,'w').write(s)
