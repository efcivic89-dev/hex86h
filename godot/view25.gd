extends Node
## 2.5Dモード（試験版）
## ゲームの中身（座標・当たり判定・敵・技）はそのままに、地面・壁・木を本物の3Dで描き、
## 光と影・遠近のあるカメラで見せる。キャラ・敵・技の演出は従来の絵を3Dの座標に合わせて重ねる。
## main.iso() / inv_iso() がこのカメラ越しの座標を返すので、2D側の描画は自動的に3Dの上に乗る。

var L := 24.0          # カメラと注視点の距離（最高画質では遠ざけて望遠にし、建物の傾きを抑える）
const PITCH := 52.0      # 見下ろし角（度）
const BASE_PX := 45.2    # 注視点付近で1マスが画面で何ピクセルか（従来の斜め見下ろしと同じ）

var main
var layer: CanvasLayer
var tex: TextureRect
var sub: SubViewport
var root: Node3D
var cam3: Camera3D
var sun: DirectionalLight3D
var env: Environment
var geo: Node3D
var lamps: Array = []
var foc := Vector2.ZERO
var k := 1.0                  # 画面(論理座標)/サブビューポートの比
var key := ""
var expl_img: Image
var expl_tex: ImageTexture
var expl_t := 0.0
var floor_mat: ShaderMaterial
var wall_mat: ShaderMaterial
var tree_mat: StandardMaterial3D
var noise_tex: NoiseTexture2D
var ready_ok := false
const Models = preload("res://models25.gd")
const A4 = preload("res://art4.gd")
const Stage4 = preload("res://stage4.gd")
var stage                    # 最高画質の舞台（新しい3D素材が入っているとき）
var mist_mat: ShaderMaterial
var mist: MeshInstance3D
var ent_root: Node3D
var rigs := {}
var hq := false

const GROUND_SHADER := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D expl : repeat_disable, filter_linear;
uniform vec2 msz = vec2(120.0, 120.0);
uniform float grid = 0.0;
uniform float wet = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = texture(noise, wp.xz * 0.16).r;
	float n2 = texture(noise, wp.xz * 0.61).r;
	float n3 = texture(noise, wp.xz * 2.3).r;
	vec3 c = COLOR.rgb * (0.55 + 0.9 * n) * (0.8 + 0.4 * n2) * (0.9 + 0.2 * n3);
	vec2 g = abs(fract(wp.xz) - 0.5);
	float e = smoothstep(0.44, 0.5, max(g.x, g.y));
	c *= 1.0 - e * grid;
	float vis = texture(expl, wp.xz / msz).r;
	ALBEDO = c * vis;
	ROUGHNESS = mix(0.95, 0.35, wet * n2);
	SPECULAR = 0.25;
}
"

const WALL_SHADER := "
shader_type spatial;
render_mode cull_back;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D expl : repeat_disable, filter_linear;
uniform vec2 msz = vec2(120.0, 120.0);
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	float n = texture(noise, wp.xz * 0.3 + wp.y * 0.2).r;
	float n2 = texture(noise, vec2(wp.x + wp.z, wp.y) * 0.9).r;
	vec3 c = COLOR.rgb * (0.6 + 0.8 * n) * (0.85 + 0.3 * n2);
	if (abs(wn.y) < 0.5) {
		float h = abs(wn.z) > 0.5 ? wp.x : wp.z;
		float row = floor(wp.y * 3.2);
		float u = fract((h + mod(row, 2.0) * 0.5) * 1.3);
		float seam = max(smoothstep(0.93, 1.0, u), smoothstep(0.07, 0.0, u));
		float ry = fract(wp.y * 3.2);
		float seam2 = max(smoothstep(0.92, 1.0, ry), smoothstep(0.08, 0.0, ry));
		c *= 1.0 - 0.55 * max(seam, seam2);
		c *= 0.55 + 0.45 * smoothstep(0.0, 1.6, wp.y);
	}
	float vis = texture(expl, (wp.xz + wn.xz * 0.2) / msz).r;
	ALBEDO = c * vis;
	ROUGHNESS = 0.9;
}
"

func setup(m) -> void:
	main = m
	if OS.get_environment("YAW") != "":
		cyaw = deg_to_rad(float(OS.get_environment("YAW")))
	layer = CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	tex = TextureRect.new()
	tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.add_child(tex)
	sub = SubViewport.new()
	sub.size = Vector2i(1280, 720)
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.transparent_bg = false
	sub.msaa_3d = Viewport.MSAA_2X
	add_child(sub)
	tex.texture = sub.get_texture()
	root = Node3D.new()
	sub.add_child(root)
	ent_root = Node3D.new()
	ent_root.visible = false
	root.add_child(ent_root)
	cam3 = Camera3D.new()
	cam3.near = 1.0
	cam3.far = 140.0
	cam3.keep_aspect = Camera3D.KEEP_HEIGHT
	root.add_child(cam3)
	cam3.current = true
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58.0, 135.0, 0.0)
	sun.shadow_enabled = not OS.has_feature("mobile")
	sun.directional_shadow_max_distance = 42.0
	sun.shadow_blur = 1.6
	root.add_child(sun)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.22, 0.3)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.06, 0.09)
	env.fog_density = 0.012
	we.environment = env
	root.add_child(we)
	for i in 8:
		var o := OmniLight3D.new()
		o.omni_range = 7.5
		o.omni_attenuation = 1.4
		o.light_energy = 0.0
		root.add_child(o)
		lamps.append(o)
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.04
	nz.fractal_octaves = 4
	noise_tex = NoiseTexture2D.new()
	noise_tex.noise = nz
	noise_tex.seamless = true
	noise_tex.width = 256
	noise_tex.height = 256
	var fs := Shader.new()
	fs.code = GROUND_SHADER
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = fs
	floor_mat.set_shader_parameter("noise", noise_tex)
	var ws := Shader.new()
	ws.code = WALL_SHADER
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = ws
	wall_mat.set_shader_parameter("noise", noise_tex)
	tree_mat = StandardMaterial3D.new()
	tree_mat.vertex_color_use_as_albedo = true
	tree_mat.roughness = 1.0
	expl_img = Image.create(120, 120, false, Image.FORMAT_L8)
	expl_tex = ImageTexture.create_from_image(expl_img)
	floor_mat.set_shader_parameter("expl", expl_tex)
	wall_mat.set_shader_parameter("expl", expl_tex)
	if A4.has("hero_warrior"):
		stage = Stage4.new()
		stage.setup(self, ent_root)
	ready_ok = true

func a4_on() -> bool:
	return hq and stage != null

func set_on(on: bool) -> void:
	layer.visible = on
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	cam3.current = on
	if on:
		key = ""
		foc = main.ppos

const Props = preload("res://props3d.gd")
const Chars = preload("res://chars3d.gd")
const P3D := {0: "house0", 1: "house1", 2: "house2", 3: "house3", 5: "house0", 6: "house1", 7: "house2", 8: "house3", 9: "house0", 10: "house1", 12: "house2", 13: "house3",
	210: "tomb", 212: "tomb", 209: "house1", 211: "house2", 213: "house3", 16: "stall0", 17: "stall1", 19: "banner", 15: "bonfire", 14: "statue0", 230: "statue1", 221: "stash", 214: "waypoint", 220: "hellcoach", 224: "tree0", 225: "tree1", 226: "tree2", 227: "grave0", 228: "grave1", 229: "grave2", 20: "lamp", 18: "cart", 222: "church", 223: "tower"}
var props := {}
const TP := preload("res://tp3.gd")
const Ultra := preload("res://ultra.gd")
var ult = null             # 最高画質モード
var tp := false            # 完全3D（背中ごしの視点）
var t3                     # tp3.gd
var ceil_h := 0.0          # 天井の高さ（0 = 天井なし）
var cyaw := 0.0
func set_tp(on: bool) -> void:
	if on == tp:
		return
	if t3 == null:
		t3 = TP.new(self)
		t3.dist = clampf(float(main.gs.get("tpd", 5.4)), 0.9, 11.0)
	tp = on
	key = ""
	expl_t = 0.0
	if on:
		t3.enter()
	else:
		t3.leave()
		sun.directional_shadow_max_distance = 78.0 if hq else 42.0

var cpitch := 52.0
var rot_drag := false
var tr_nodes: Array = []
var tr_static: Array = []
var tr_light: OmniLight3D = null
var tr_steam: CPUParticles3D = null
var tr_key := -1.0

func has_prop(i: int) -> bool:
	return hq and P3D.has(i) and (stage != null or Props.scene(P3D[i]) != null)

## 村の建物・街灯・墓・枯れ木を3Dモデルで置く（最高画質のとき）
func sync_props() -> void:
	if not hq or main.mode != "" or main.vil_objs.is_empty():
		if not props.is_empty():
			for k in props:
				props[k].queue_free()
			props.clear()
		return
	if not props.is_empty():
		return
	for o in main.vil_objs:
		var id := int(o["i"])
		if not P3D.has(id):
			continue
		var n: Node3D = Props.make(P3D[id])
		if n == null:
			continue
		var wp: Vector2 = o["p"]
		n.position = Vector3(wp.x, 0.0, wp.y)
		if String(o["kind"]) == "deadtree" or String(o["kind"]) == "grave" or id == 209 or id == 211 or id == 213:
			n.rotation.y = fmod(wp.x * 7.3 + wp.y * 3.1, TAU)
		ent_root.add_child(n)
		if id == 15:
			var fp := CPUParticles3D.new()
			fp.amount = 40
			fp.lifetime = 0.9
			fp.direction = Vector3(0, 1, 0)
			fp.spread = 14.0
			fp.initial_velocity_min = 0.8
			fp.initial_velocity_max = 1.6
			fp.gravity = Vector3(0, 0.6, 0)
			fp.scale_amount_min = 0.5
			fp.scale_amount_max = 1.0
			var fm := SphereMesh.new()
			fm.radius = 0.16
			fm.height = 0.32
			var fmat := StandardMaterial3D.new()
			fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fmat.albedo_color = Color(1.0, 0.55, 0.12, 0.8)
			fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			fm.material = fmat
			fp.mesh = fm
			fp.position = Vector3(0, 0.3, 0)
			n.add_child(fp)
		props["%d_%d_%d" % [id, int(wp.x * 10.0), int(wp.y * 10.0)]] = n

func _tr_free() -> void:
	for n in tr_nodes:
		n.queue_free()
	for n in tr_static:
		n.queue_free()
	tr_nodes.clear()
	tr_static.clear()
	tr_light = null
	tr_steam = null
	tr_key = -1.0

func train_ok() -> bool:
	return hq and (stage != null or (Props.scene("loco") != null and Props.scene("coach") != null))

## 幽霊列車（SL・客車・無人駅・線路）を3Dモデルで置いて走らせる。赤い目と緑の窓明かりと蒸気で不気味に
func sync_train(dt: float) -> void:
	if not train_ok() or main.train.is_empty():
		if not tr_nodes.is_empty() or not tr_static.is_empty():
			_tr_free()
		return
	var tr: Dictionary = main.train
	var ax: Vector2 = tr["ax"]
	var px: Vector2 = tr["px"]
	var st: Vector2 = tr["st"]
	var tp := st + px * 1.9
	var yaw := atan2(-ax.y, ax.x)
	var tkey: float = st.x * 131.0 + st.y
	if tr_key != tkey:
		_tr_free()
		tr_key = tkey
		var sn: Node3D = _prop("station")
		if sn != null:
			sn.position = Vector3(st.x, 0.0, st.y)
			sn.rotation.y = yaw
			sn.scale = Vector3.ONE * 1.5
			ent_root.add_child(sn)
			tr_static.append(sn)
		var sl := OmniLight3D.new()
		sl.light_color = Color(0.5, 1.0, 0.8)
		sl.light_energy = 1.6
		sl.omni_range = 7.0
		sl.position = Vector3(st.x - ax.x * 2.6, 2.0, st.y - ax.y * 2.6)
		ent_root.add_child(sl)
		tr_static.append(sl)
		for k in range(-13, 14):
			var tn: Node3D = _prop("track")
			if tn == null:
				break
			var m := tp + ax * float(k * 2)
			tn.position = Vector3(m.x, 0.0, m.y)
			tn.rotation.y = yaw
			tn.scale = Vector3(1.0, 1.6, 1.6)
			ent_root.add_child(tn)
			tr_static.append(tn)
		for i in 4:
			var cn: Node3D = _prop("loco" if i == 0 else "coach")
			if cn == null:
				continue
			cn.scale = Vector3.ONE * (1.7 if i == 0 else 1.5)
			cn.rotation.y = yaw
			cn.visible = false
			ent_root.add_child(cn)
			tr_nodes.append(cn)
		tr_light = OmniLight3D.new()
		tr_light.light_color = Color(0.6, 1.0, 0.75)
		tr_light.light_energy = 2.4
		tr_light.omni_range = 10.0
		ent_root.add_child(tr_light)
		tr_steam = CPUParticles3D.new()
		tr_steam.amount = 36
		tr_steam.lifetime = 2.2
		tr_steam.direction = Vector3(0, 1, 0)
		tr_steam.spread = 18.0
		tr_steam.initial_velocity_min = 0.7
		tr_steam.initial_velocity_max = 1.5
		tr_steam.gravity = Vector3(0, 0.25, 0)
		tr_steam.scale_amount_min = 1.0
		tr_steam.scale_amount_max = 2.2
		var qm := SphereMesh.new()
		qm.radius = 0.22
		qm.height = 0.44
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_color = Color(0.7, 0.8, 0.78, 0.22)
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qm.material = sm
		tr_steam.mesh = qm
		ent_root.add_child(tr_steam)
	var s: float = tr["s"]
	var vis := s > -900.0
	for i in tr_nodes.size():
		var c: Vector2 = tp + ax * (s - [0.0, 4.5, 7.9, 11.3][mini(i, 3)])
		tr_nodes[i].visible = vis
		tr_nodes[i].position = Vector3(c.x, 0.0, c.y)
	if tr_light != null:
		tr_light.visible = vis
		var h := tp + ax * s
		tr_light.position = Vector3(h.x, 3.0, h.y)
	if tr_steam != null:
		tr_steam.emitting = vis
		var h2 := tp + ax * (s + 1.0)
		tr_steam.position = Vector3(h2.x, 3.4, h2.y)
	if stage == null:
		Props.set_flick(0.5 + 0.5 * sin(main.t_total * 9.0) * sin(main.t_total * 3.7))

func _prop(nm: String) -> Node3D:
	return A4.prop(nm) if stage != null else Props.make(nm)

## カメラに映る範囲か
func on_screen(p: Vector3, r: float) -> bool:
	var q := cam3.global_transform.affine_inverse() * (p + Vector3(0, 1.0, 0))
	if q.z > 0.0:
		return false
	var hh: float = -q.z * tan(deg_to_rad(cam3.fov * 0.5))
	var hw: float = hh * float(sub.size.x) / maxf(1.0, float(sub.size.y))
	return absf(q.x) < hw + r and absf(q.y) < hh + r

func _hero3(cls: String, hc: Dictionary) -> Dictionary:
	var r: Dictionary = Chars.hero(cls, hc["col"], hc["trim"], hc["cape"])
	if r.is_empty():
		return Models.hero(cls, hc["col"], hc["trim"], hc["cape"])
	return r

func _vil3(nid: int) -> Dictionary:
	var r: Dictionary = Chars.villager(nid)
	if r.is_empty():
		return Models.villager(nid)
	return r

func set_hq(on: bool) -> void:
	if on == hq:
		return
	hq = on
	L = 56.0 if on else 24.0
	sun.directional_shadow_max_distance = 78.0 if on else 42.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if on else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	key = ""
	cam3.far = 260.0 if on else 140.0
	ent_root.visible = on
	sub.msaa_3d = Viewport.MSAA_2X
	if mist != null:
		mist.visible = on
	if not on:
		if stage != null:
			stage.clear_rigs()
		for k in rigs:
			rigs[k]["rig"]["root"].queue_free()
		rigs.clear()
		for k in props:
			props[k].queue_free()
		props.clear()
		_tr_free()

## 最高画質：マウスの真ん中ボタンを押しながら動かす／[ ] キーでカメラをぐるっと回す（Homeで元に戻す）
func _input(ev: InputEvent) -> void:
	if not hq or not ready_ok:
		return
	if tp:
		if ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
			if t3.rot:
				t3.rot_mv += ev.relative.length()
				if t3.rot_mv > 5.0 or Time.get_ticks_msec() - t3.rot_ms > 260:
					t3.mouse(true)
				t3.turn(ev.relative, 0.0042)
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_MIDDLE:
		rot_drag = ev.pressed
	elif ev is InputEventMouseMotion and rot_drag:
		cyaw += -ev.relative.x * 0.008
		cpitch = clampf(cpitch + ev.relative.y * 0.18, 28.0, 80.0)
		main.keep_t = 0.8
	elif ev is InputEventKey and ev.pressed:
		if ev.keycode == KEY_BRACKETLEFT:
			cyaw += 0.2
		elif ev.keycode == KEY_BRACKETRIGHT:
			cyaw -= 0.2
		elif ev.keycode == KEY_HOME:
			cyaw = 0.0
			cpitch = 52.0
			main.keep_t = 0.8

## 画面上の向き（その時のカメラ越しに計算された角度）を、3Dの向きに直す
func _yaw_screen(face: float) -> float:
	if tp:
		return _yaw_world(face)
	var s0 := proj(main.ppos)
	var w := unproj(s0 + Vector2.from_angle(face) * 40.0) - unproj(s0)
	return atan2(w.x, w.y)

## ゲーム内の向き（世界座標の角度）を3Dの向きに直す
func _yaw_world(face: float) -> float:
	return atan2(cos(face), sin(face))

func _yaw_screen_old(face: float) -> float:
	var a := cos(face) / 32.0
	var b := sin(face) / 16.0
	return atan2(a + b, b - a)

func _rig(key: String, sig: String, builder: Callable) -> Dictionary:
	var e = rigs.get(key)
	if e == null or e["sig"] != sig:
		if e != null:
			e["rig"]["root"].queue_free()
		var rg: Dictionary = builder.call()
		ent_root.add_child(rg["root"])
		e = {"rig": rg, "sig": sig, "pos": Vector2.ZERO, "ph": randf() * 6.0, "init": false, "used": true}
		rigs[key] = e
	e["used"] = true
	return e

func _put(e: Dictionary, pos: Vector2, yaw: float, y: float, mv: bool, sw: float, dt: float, sc: float = 1.0, off: float = 0.0) -> void:
	var rt: Node3D = e["rig"]["root"]
	var base: float = float(e["rig"].get("s", 1.0))
	var p0: Vector2 = e["pos"]
	var dist := 0.0
	if bool(e["init"]):
		dist = minf(pos.distance_to(p0), 1.0)
	if not bool(e["init"]):
		rt.rotation.y = yaw
	e["init"] = true
	e["pos"] = pos
	e["ph"] = float(e["ph"]) + dist * 4.4
	# 敵は数フレームに1回しか位置が更新されない（負荷対策）ので、見た目の位置をなめらかに追わせる
	var vp: Vector2 = e.get("vis", pos)
	var vp0: Vector2 = vp
	if not bool(e.get("vinit", false)) or vp.distance_to(pos) > 3.0:
		vp = pos
		e["vinit"] = true
	else:
		vp = vp.lerp(pos, 1.0 - exp(-16.0 * dt))
	e["vis"] = vp
	var vsp: float = vp.distance_to(vp0) / maxf(dt, 0.0001)
	e["sp"] = lerpf(float(e.get("sp", 0.0)), vsp, 1.0 - exp(-8.0 * dt))
	rt.position = Vector3(vp.x, y + main._ground_z(vp) / 45.0, vp.y)
	rt.rotation.y = lerp_angle(rt.rotation.y, yaw, 1.0 - exp(-14.0 * dt))
	rt.scale = Vector3.ONE * sc
	var moving := mv or dist > 0.004
	if e["rig"].has("glb"):
		Chars.animate(e["rig"], moving, sw, dt, float(e["sp"]))
	else:
		Models.pose(e["rig"], float(e["ph"]), moving, sw, main.t_total, off)

func _zoo(dt: float) -> void:
	var zs := OS.get_environment("ZOO").split(",")
	var k := 0
	for t in zs:
		var ze := _rig("z%d" % k, "z:" + t, func(): return Models.monster(t))
		var pp: Vector2 = main.ppos + Vector2(-3.0 + 1.6 * (k % 5), -2.5 + 2.2 * (k / 5))
		_put(ze, pp, 0.5, 0.0, OS.get_environment("ZMOVE") != "", 0.0, dt)
		k += 1

func sync_entities(dt: float) -> void:
	sync_props()
	sync_train(dt)
	for k in rigs:
		rigs[k]["used"] = false
	if OS.get_environment("ZOO") != "":
		_zoo(dt)
	var cls: String = main.cls
	var hc: Dictionary = main.Heroes.CLASSES[cls]
	var pe := _rig("p", "p:" + cls, func(): return _hero3(cls, hc))
	_put(pe, main.ppos, _yaw_screen(main.face), (main.pz - main._ground_z(main.ppos) + (sin((1.0 - main.leap_t / 0.28) * PI) * 46.0 if main.leap_t > 0.0 else 0.0)) / 45.0, main.moving, main.swing_t / 0.25 if main.swing_t > 0.0 else 0.0, dt)
	var mi := 0
	for m in main.mact:
		var mcl: String = m["cls"]
		var mh: Dictionary = main.Heroes.CLASSES[mcl]
		if bool(m["dead"]):
			mi += 1
			continue
		var me := _rig("m%d" % mi, "m:" + mcl, func(): return _hero3(mcl, mh))
		_put(me, m["p"], _yaw_screen(float(m["face"])), 0.0, int(m["mv"]) == 1, float(m["sw"]) / 0.25 if float(m["sw"]) > 0.0 else 0.0, dt, 1.0, float(m["ph"]))
		mi += 1
	var ids: Array = main.query(main.ppos, 19.0)
	for i in ids:
		var ep: Vector2 = main.e_pos[i]
		var ei: int = int(floor(ep.y)) * main.MW + int(floor(ep.x))
		if main.expl.size() == main.MW * main.MH and main.expl[ei] == 0:
			continue
		var tn: String = main.mon_types[main.e_type[i]]
		var el: bool = main.e_el.size() > i and main.e_el[i] == 1
		var ee := _rig("e%d" % i, "e:" + tn, func(): return Models.monster(tn))
		var mvf: int = main.e_mv[i]
		var swf := 0.0
		if mvf == 2:
			swf = clampf(1.0 - fposmod(main.t_total + main.e_ph[i], 0.9) / 0.3, 0.0, 1.0)
		_put(ee, ep, _yaw_world(main.e_face[i]), 0.0, mvf == 1, swf, dt, 1.18 if el else 1.0, main.e_ph[i])
	if not main.boss.is_empty() and main.boss["alive"]:
		var bt: String = main.boss["type"]
		if main.mode == "cow":
			bt = "cow"
		elif main.mode == "ghost":
			bt = "wraith"
		var be := _rig("b", "b:" + bt, func():
			var br: Dictionary = Models.monster(bt)
			var bl := OmniLight3D.new()
			bl.light_color = Color(1.0, 0.2, 0.1)
			bl.light_energy = 1.6
			bl.omni_range = 5.0
			bl.position = Vector3(0, 1.2, 0)
			br["root"].add_child(bl)
			return br)
		var bp: Vector2 = main.boss["p"]
		var dd: Vector2 = main.ppos - bp
		var bsw := 0.0
		if dd.length() < 2.8:
			bsw = clampf(1.0 - fposmod(main.t_total, 1.5) / 0.3, 0.0, 1.0)
		_put(be, bp, atan2(dd.x, dd.y), 0.0, dd.length() > 1.8 and dd.length() < 16.0, bsw, dt, 2.2)
	if main.mode == "":
		for o in main.vil_objs:
			if String(o["kind"]) != "npc":
				continue
			var cp: Vector2 = o["cur"]
			if cp.distance_to(main.ppos) > 30.0:
				continue
			var nid: int = int(o["i"])
			var ne := _rig("n%d" % nid, "n:%d" % nid, func(): return _vil3(nid))
			var fd: Vector2 = o["fd"]
			_put(ne, cp, atan2(fd.x, fd.y), 0.0, bool(o["walk"]), 0.0, dt)
		if main.npcs.size() > 1 and Vector2(main.npcs[1]["p"]).distance_to(main.ppos) < 30.0:
			var mp: Vector2 = main.npcs[1]["p"]
			var mer := _rig("nm", "nm", func(): return Models.humanoid({"robe": true, "helm": 2, "wpn": "none", "breast": false, "armarmor": false, "cloth": Color(0.18, 0.28, 0.42), "cape": Color(0.3, 0.2, 0.1), "eye": Color(1.0, 0.9, 0.5), "bulk": 1.1}))
			var dm: Vector2 = main.ppos - mp
			_put(mer, mp, atan2(dm.x, dm.y), 0.0, false, 0.0, dt)
	var dead: Array = []
	for k in rigs:
		if not bool(rigs[k]["used"]):
			rigs[k]["rig"]["root"].queue_free()
			dead.append(k)
	for k in dead:
		rigs.erase(k)

## 重いPCでは、なめらかさ→灯りの数→解像度→影 の順に自動で落とす（0=最高〜4=最軽量）
var aq := 0
var aq_us := 0
var aq_sum := 0.0
var aq_n := 0
var aq_good := 0
var aq_block := 0.0
const AQ_RES := [1.0, 1.0, 0.85, 0.7, 0.6]
func _autoq() -> void:
	var now := Time.get_ticks_usec()
	var ft: float = float(now - aq_us) * 0.001
	aq_us = now
	var on: bool = hq and bool(main.gs.get("autoq", true)) and (not main.v25_test or OS.get_environment("AQ") != "")
	if not on:
		aq = 0
		return
	if ft > 400.0 and OS.get_environment("AQ") == "":
		return # 読み込みや、別の窓に切り替えたとき
	aq_sum += ft
	aq_n += 1
	if aq_sum < 2000.0 or aq_n < 4:
		return
	var avg: float = aq_sum / float(aq_n)
	aq_sum = 0.0
	aq_n = 0
	var cap: float = float(Engine.max_fps) if Engine.max_fps > 0 else 60.0
	var lim: float = 1000.0 / minf(48.0, cap * 0.8)
	aq_block = maxf(0.0, aq_block - 2.0)
	if avg > lim and aq < 4:
		aq += 1
		aq_good = 0
		aq_block = 60.0
	elif avg < lim * 0.86:
		aq_good += 1
		if aq > 0 and aq_good >= 8 and aq_block <= 0.0:
			aq -= 1
			aq_good = 0
	else:
		aq_good = 0

## 画面の大きさとカメラ位置を毎フレーム合わせる
func update(dt: float) -> void:
	if not ready_ok:
		return
	_autoq()
	if ult == null:
		ult = Ultra.new(self)
	var ms_w: int = (ult.msaa() if ult.on else Viewport.MSAA_2X) if aq == 0 else Viewport.MSAA_DISABLED
	if hq and sub.msaa_3d != ms_w:
		sub.msaa_3d = ms_w as Viewport.MSAA
	var vs: Vector2 = main.get_viewport().get_visible_rect().size
	var win := Vector2(main.get_window().size)
	var sc: float = maxf(0.5, win.x / maxf(1.0, vs.x))
	sc *= float(main.gs["res3d"]) * float(AQ_RES[aq]) * ult.res()
	sc = minf(sc, 4096.0 / maxf(1.0, vs.x))
	var want := Vector2i(int(vs.x * sc), int(vs.y * sc))
	sun.shadow_enabled = bool(main.gs["shadow"]) and (not OS.has_feature("mobile") or ult.on) and aq < (2 if tp else 4)
	if sub.size != want:
		sub.size = want
	k = vs.x / float(want.x)
	var zoom: float = main.cam.zoom.x
	# 注視点を滑らかに追う
	if foc.distance_to(main.ppos) > 14.0:
		foc = main.ppos
	else:
		foc = foc.lerp(main.ppos, 1.0 - exp(-(16.0 if tp else 9.0) * dt))
	foc_h = lerpf(foc_h, main.terr.ground(main.ppos) if hq and main.mode == "" else 0.0, 1.0 - exp(-6.0 * dt))
	if tp:
		t3.update(dt)
	else:
		_cam_top(vs, zoom)
	_ensure_geo()
	if stage == null or not hq:
		_update_light(dt)
	if hq:
		if stage != null:
			stage.sync(dt)
		else:
			sync_entities(dt)
	if stage != null and hq:
		_light4(dt)
		if tp:
			t3.light()
	ult.update()
	expl_t -= dt
	if expl_t <= 0.0:
		expl_t = 0.35
		_upload_expl()

## 見下ろしのカメラ
func _cam_top(vs: Vector2, zoom: float) -> void:
	var f3 := Vector3(foc.x, foc_h, foc.y)
	var pit: float = main.g5.cam_pitch(cpitch) if hq else PITCH
	var az: float = deg_to_rad(45.0) + (cyaw if hq else 0.0)
	var hdist: float = L * cos(deg_to_rad(pit))
	var hh: float = L * sin(deg_to_rad(pit))
	cam3.look_at_from_position(f3 + Vector3(hdist * cos(az), hh, hdist * sin(az)) + Vector3(0, 0.6, 0), f3 + Vector3(0, 0.6, 0), Vector3.UP)
	# 1マス=BASE_PX*zoom ピクセル（論理座標）になる縦画角
	var ppu: float = BASE_PX * zoom
	var tanh: float = vs.y / (2.0 * L * ppu)
	cam3.fov = rad_to_deg(2.0 * atan(tanh * (main.g5.cam_wide() if hq else 1.0)))

func proj(p: Vector2, h: float = 0.0) -> Vector2:
	var vs: Vector2 = main.get_viewport().get_visible_rect().size
	var p3 := Vector3(p.x, (main.terr.ground(p) if hq and main.mode == "" else 0.0) + h, p.y)
	if tp and -(cam3.global_transform.affine_inverse() * p3).z < 0.25:
		return Vector2(-6000, -6000)      # カメラの後ろ
	var s := cam3.unproject_position(p3) * k
	var z: float = main.cam.zoom.x
	var c := vs * 0.5
	return c + (s - c) / z

## 3Dの1点を、2Dの重ね描きの座標へ
func proj3(p3: Vector3) -> Vector2:
	if cam3.is_position_behind(p3):
		return Vector2(-6000, -6000)
	var c: Vector2 = main.get_viewport().get_visible_rect().size * 0.5
	return c + (cam3.unproject_position(p3) * k - c) / float(main.cam.zoom.x)

func unproj(s: Vector2) -> Vector2:
	var vs: Vector2 = main.get_viewport().get_visible_rect().size
	var z: float = main.cam.zoom.x
	var c := vs * 0.5
	var scr := (c + (s - c) * z) / k
	var o := cam3.project_ray_origin(scr)
	var d := cam3.project_ray_normal(scr)
	if tp and d.y > -0.03:
		# 空や遠くを指しているときは、その方向の少し先
		return main.ppos + Vector2(d.x, d.z).normalized() * 12.0
	if absf(d.y) < 0.0001:
		return main.ppos
	if hq and main.mode == "" and main.terr.any and main.terr.hills:
		# 高い所から順に、地面に当たる位置をさがす
		var y := 2.9
		while y > 0.0:
			var q2 := o + d * ((y - o.y) / d.y)
			if main.terr.ground(Vector2(q2.x, q2.z)) >= y - 0.06:
				return Vector2(q2.x, q2.z)
			y -= 0.12
	var t := -o.y / d.y
	var q := o + d * t
	if tp:
		var w: Vector2 = Vector2(q.x, q.z) - main.ppos
		return main.ppos + w.limit_length(16.0)
	return Vector2(q.x, q.z)

var foc_h := 0.0
func _upload_expl() -> void:
	if main.expl.size() != 120 * 120:
		return
	var b := PackedByteArray()
	b.resize(120 * 120)
	for i in b.size():
		b[i] = 255 if tp or main.expl[i] != 0 else 0
	expl_img.set_data(120, 120, false, Image.FORMAT_L8, b)
	expl_tex.update(expl_img)

func _update_light(dt: float) -> void:
	var nf: float = main.tod_nf if main._outdoor() else 0.0
	var dusk: float = main.tod_dusk if main._outdoor() else 0.0
	var day := Color(1.0, 0.93, 0.78)
	var night := Color(0.45, 0.55, 0.9)
	if main.tod_blood and nf > 0.4:
		night = Color(0.9, 0.25, 0.2)
	var out: bool = main.OUT_FLOORS.has(main.floor_no) and main.mode == ""
	var amb: Array = main.AMB[main.floor_no - 1]
	if out:
		sun.light_color = day.lerp(night, nf).lerp(Color(1.0, 0.55, 0.3), clampf(dusk, 0.0, 1.0) * 0.6)
		sun.light_energy = lerpf(0.9, 0.28, nf)
		env.ambient_light_color = Color(0.45, 0.5, 0.6).lerp(Color(0.12, 0.15, 0.3), nf)
		env.ambient_light_energy = lerpf(0.75, 0.55, nf)
		env.fog_light_color = Color(0.25, 0.28, 0.32).lerp(Color(0.03, 0.04, 0.08), nf)
		env.fog_density = lerpf(0.008, 0.014, nf)
	else:
		sun.light_color = Color(0.5, 0.55, 0.8)
		sun.light_energy = 0.18
		env.ambient_light_color = Color(float(amb[0]) / 255.0, float(amb[1]) / 255.0, float(amb[2]) / 255.0) * 2.5 + Color(0.05, 0.05, 0.08)
		env.ambient_light_energy = 0.7
		env.fog_light_color = Color(0.02, 0.02, 0.03)
		env.fog_density = 0.015
	if main._in_village() and main.mode == "":
		sun.light_color = Color(0.45, 0.55, 0.95)
		sun.light_energy = 0.3
		env.ambient_light_color = Color(0.1, 0.13, 0.25)
		env.ambient_light_energy = 0.7
	# 光源：自分のランタン＋近くの松明・街灯
	var pl: OmniLight3D = lamps[0]
	pl.position = Vector3(main.ppos.x, 2.4, main.ppos.y)
	pl.light_color = Color(1.0, 0.82, 0.55)
	pl.light_energy = 2.6 + 0.12 * sin(main.t_total * 9.0)
	pl.omni_range = 9.0
	var cand: Array = []
	for t in main.torches:
		var tv: Vector2 = t
		var d := tv.distance_to(main.ppos)
		if d < 18.0:
			cand.append([d, tv, Color(1.0, 0.62, 0.3), 2.4, 7.5])
	if main.mode == "":
		for vl in main.vil_lights:
			var vp: Vector2 = vl[0]
			var d2 := vp.distance_to(main.ppos)
			if d2 < 22.0:
				var vc: Color = vl[2]
				cand.append([d2, vp, Color(vc.r, vc.g, vc.b), 1.4, 6.0])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	for i in range(1, lamps.size()):
		var o: OmniLight3D = lamps[i]
		if i - 1 < cand.size() and (aq < 2 or i < 5):
			var c: Array = cand[i - 1]
			var pp: Vector2 = c[1]
			o.position = Vector3(pp.x, 1.9, pp.y)
			o.light_color = c[2]
			o.light_energy = float(c[3]) * (0.85 + 0.15 * sin(main.t_total * 10.0 + pp.x * 3.0))
			o.omni_range = float(c[4])
		else:
			o.light_energy = 0.0

## 最高画質の光：月明かりは冷たく弱く、灯りは暖かく。暗がりを残して怖さを出す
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
		sun.light_color = Color(0.58, 0.66, 0.92)
		sun.light_energy = 0.86        # 街灯の明かりが主役になる暗さ
		env.ambient_light_color = Color(0.27, 0.30, 0.38)
		env.ambient_light_energy = 0.74
	elif out:
		var night := Color(1.0, 0.25, 0.18) if main.tod_blood and nf > 0.4 else Color(0.48, 0.60, 1.0)
		sun.light_color = Color(0.95, 0.90, 0.80).lerp(night, nf).lerp(Color(1.0, 0.45, 0.22), clampf(dusk, 0.0, 1.0) * 0.6)
		sun.light_energy = lerpf(0.95, 0.60, nf)
		env.ambient_light_color = Color(0.34, 0.37, 0.44).lerp(Color(0.16, 0.20, 0.36), nf)
		env.ambient_light_energy = lerpf(0.80, 0.72, nf)
	else:
		sun.light_color = Color(0.55, 0.62, 0.95).lerp(ac, 0.35)
		sun.light_energy = 0.50
		env.ambient_light_color = Color(0.17, 0.18, 0.25).lerp(ac * 0.3, 0.35)
		env.ambient_light_energy = 1.35 if main.floor_no not in [12, 17, 18] else 0.9
	if OS.get_environment("ZOO") != "":
		env.ambient_light_color = Color(0.7, 0.72, 0.8)
		env.ambient_light_energy = 1.0
	env.background_color = bg
	main.g5.light(self)
	if mist == null:
		mist = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(46, 46)
		mist.mesh = pm
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist_mat = ShaderMaterial.new()
		var ms := Shader.new()
		ms.code = "shader_type spatial; render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled; uniform sampler2D noise : repeat_enable, filter_linear_mipmap; uniform vec3 col : source_color = vec3(0.2); uniform float amt = 0.3; uniform vec2 me; uniform sampler2D expl : filter_linear; varying vec3 wp; void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; } void fragment() { float a = texture(noise, wp.xz * 0.045 + TIME * vec2(0.006, 0.004)).r; float b = texture(noise, wp.xz * 0.11 - TIME * vec2(0.010, 0.007)).r; float d = smoothstep(0.42, 0.78, a * 0.62 + b * 0.38); float r = length(wp.xz - me); ALBEDO = col; ALPHA = d * amt * smoothstep(1.2, 5.0, r) * smoothstep(22.0, 15.0, r) * texture(expl, wp.xz / 120.0).r; }"
		mist_mat.shader = ms
		mist_mat.set_shader_parameter("noise", noise_tex)
		mist_mat.set_shader_parameter("expl", expl_tex)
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
	pl.position = Vector3(main.ppos.x + 0.5, 3.6 + foc_h, main.ppos.y + 0.7)
	pl.light_color = Color(1.0, 0.80, 0.55)
	pl.light_energy = (1.9 + 0.12 * sin(main.t_total * 9.0) + 0.08 * sin(main.t_total * 23.0)) * bo
	pl.omni_range = 10.5 if bo == 1.0 else 5.0
	pl.omni_attenuation = 1.0
	var cand: Array = stage.lights
	if main.mode == "":
		for li in main.vil_lights.size():
			var vl: Array = main.vil_lights[li]
			var vp: Vector2 = vl[0]
			var lf: float = stage.ter.lamp_f(li)
			if lf > 0.03 and vp.distance_squared_to(main.ppos) < 420.0:
				var vc: Color = vl[2]
				cand.append([vp, Color(vc.r, vc.g, vc.b), 9.0 * lf, 7.5, 2.3])
	var mp: Vector2 = main.ppos
	cand.sort_custom(func(a, b): return Vector2(a[0]).distance_squared_to(mp) < Vector2(b[0]).distance_squared_to(mp))
	for i in range(1, lamps.size()):
		var o: OmniLight3D = lamps[i]
		if i - 1 < cand.size():
			var c: Array = cand[i - 1]
			var pp: Vector2 = c[0]
			o.visible = true
			o.position = Vector3(pp.x, float(c[4]) + main.terr.ground(pp), pp.y)
			o.light_color = c[1]
			o.light_energy = float(c[2]) * bo * stage.ter.dimf * (0.84 + 0.10 * sin(main.t_total * 11.0 + pp.x * 3.0) + 0.06 * sin(main.t_total * 27.0 + pp.y * 5.0))
			o.omni_range = float(c[3])
		else:
			o.visible = false

func _ensure_geo() -> void:
	var nk := "%d:%s:%d" % [main.floor_no, main.mode, main.map_serial]
	if nk == key:
		return
	key = nk
	if geo != null:
		geo.queue_free()
	geo = Node3D.new()
	root.add_child(geo)
	if stage != null and hq:
		stage.build(geo)
	else:
		_build_geo()

func _hash(x: int, y: int) -> float:
	var h := (x * 73856093) ^ (y * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return float(absi(h) % 10000) / 10000.0

func _floor_col() -> Color:
	var f: int = main.floor_no
	if main._in_village() and main.mode == "":
		return Color(0.13, 0.2, 0.1)
	if main.mode == "cave":
		return Color(0.2, 0.17, 0.14)
	var tb := {1: Color(0.15, 0.22, 0.11), 2: Color(0.17, 0.19, 0.13), 4: Color(0.62, 0.48, 0.28), 7: Color(0.16, 0.19, 0.12), 8: Color(0.2, 0.18, 0.15),
		10: Color(0.78, 0.84, 0.9), 11: Color(0.72, 0.78, 0.86), 13: Color(0.2, 0.1, 0.08), 16: Color(0.18, 0.18, 0.2)}
	return tb.get(f, Color(0.42, 0.37, 0.33))

func _build_geo() -> void:
	var MW: int = main.MW
	var MH: int = main.MH
	var map: PackedByteArray = main.map
	var out: bool = main.OUT_FLOORS.has(main.floor_no) and main.mode != "cave"
	var base := _floor_col()
	# --- 床 ---
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in MH:
		for x in MW:
			if map[y * MW + x] != 1:
				continue
			var v := 0.9 + 0.2 * _hash(x, y)
			st.set_color(Color(base.r * v, base.g * v, base.b * v))
			st.set_normal(Vector3.UP)
			var a := Vector3(x, 0, y)
			var b := Vector3(x + 1, 0, y)
			var c := Vector3(x + 1, 0, y + 1)
			var d := Vector3(x, 0, y + 1)
			for p in [a, b, c, a, c, d]:
				st.set_normal(Vector3.UP)
				st.set_color(Color(base.r * v, base.g * v, base.b * v))
				st.add_vertex(p)
	var fmesh := st.commit()
	var fmi := MeshInstance3D.new()
	fmi.mesh = fmesh
	floor_mat.set_shader_parameter("grid", 0.0 if out else 0.5)
	floor_mat.set_shader_parameter("wet", 0.0 if out else 0.6)
	fmi.material_override = floor_mat
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.add_child(fmi)
	# --- 壁（屋内）/ 木（屋外）---
	var wcol := Color(0.34, 0.3, 0.27)
	if main.mode == "cave":
		wcol = Color(0.3, 0.24, 0.18)
	var near := PackedByteArray()
	near.resize(MW * MH)
	for y in MH:
		for x in MW:
			if map[y * MW + x] == 1:
				continue
			var nr := 0
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var nx := x + ox
					var ny := y + oy
					if nx >= 0 and ny >= 0 and nx < MW and ny < MH and map[ny * MW + nx] == 1:
						nr = 1
			near[y * MW + x] = nr
	if out:
		_build_trees(near, base)
	else:
		var ws := SurfaceTool.new()
		ws.begin(Mesh.PRIMITIVE_TRIANGLES)
		var H := 2.3
		for y in MH:
			for x in MW:
				if near[y * MW + x] == 0:
					continue
				var v := 0.85 + 0.3 * _hash(x + 5, y + 9)
				var col := Color(wcol.r * v, wcol.g * v, wcol.b * v)
				# 天面
				_quad3(ws, Vector3(x, H, y), Vector3(x + 1, H, y), Vector3(x + 1, H, y + 1), Vector3(x, H, y + 1), Vector3.UP, col * 0.6)
				# 側面（床に面した所だけ）
				var dirs := [[0, -1], [1, 0], [0, 1], [-1, 0]]
				for dd in dirs:
					var nx2: int = x + int(dd[0])
					var ny2: int = y + int(dd[1])
					if nx2 < 0 or ny2 < 0 or nx2 >= MW or ny2 >= MH or map[ny2 * MW + nx2] != 1:
						continue
					var nrm := Vector3(dd[0], 0, dd[1])
					if dd[1] == -1:
						_quad3(ws, Vector3(x, 0, y), Vector3(x + 1, 0, y), Vector3(x + 1, H, y), Vector3(x, H, y), nrm, col)
					elif dd[0] == 1:
						_quad3(ws, Vector3(x + 1, 0, y), Vector3(x + 1, 0, y + 1), Vector3(x + 1, H, y + 1), Vector3(x + 1, H, y), nrm, col)
					elif dd[1] == 1:
						_quad3(ws, Vector3(x + 1, 0, y + 1), Vector3(x, 0, y + 1), Vector3(x, H, y + 1), Vector3(x + 1, H, y + 1), nrm, col)
					else:
						_quad3(ws, Vector3(x, 0, y + 1), Vector3(x, 0, y), Vector3(x, H, y), Vector3(x, H, y + 1), nrm, col)
		var wm := ws.commit()
		var wmi := MeshInstance3D.new()
		wmi.mesh = wm
		wmi.material_override = wall_mat
		geo.add_child(wmi)

func _quad3(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	for p in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(p)

func _build_trees(near: PackedByteArray, base: Color) -> void:
	var MW: int = main.MW
	var MH: int = main.MH
	var map: PackedByteArray = main.map
	# 枯れ木：形の違う8種類（曲がった幹・折れた木・切り株・枝だらけの木など）
	var meshes: Array = []
	for vi in 8:
		var rg := RandomNumberGenerator.new()
		rg.seed = 9100 + vi * 77
		var tm := SurfaceTool.new()
		tm.begin(Mesh.PRIMITIVE_TRIANGLES)
		var col := Color(0.62, 0.56, 0.5)
		if vi == 7:
			# 切り株
			_limb(tm, Vector3.ZERO, Vector3(0.1, 1, 0.05).normalized(), 0.55, 0.34, 0.24, col, 7)
			_limb(tm, Vector3(0, 0.3, 0), Vector3(1, 0.3, 0.2).normalized(), 0.6, 0.14, 0.06, col, 5)
		elif vi == 6:
			# 折れて倒れかけた幹
			_limb(tm, Vector3.ZERO, Vector3(0.35, 1, 0.1).normalized(), 1.5, 0.22, 0.14, col, 6)
			_limb(tm, Vector3(0.5, 1.4, 0.15), Vector3(0.9, 0.35, 0.2).normalized(), 1.1, 0.14, 0.05, col, 5)
			_branch(tm, rg, Vector3(0.3, 0.9, 0.1), Vector3(-0.8, 0.5, 0.3).normalized(), 0.9, 0.06, 2, col)
		else:
			var h := 2.2 + rg.randf() * 1.4
			var lean := Vector3(rg.randf_range(-0.3, 0.3), 1.0, rg.randf_range(-0.3, 0.3)).normalized()
			var p := Vector3.ZERO
			var segs := 3 + (vi % 2)
			var r := 0.2 + rg.randf() * 0.08
			for s in segs:
				var d := (lean + Vector3(rg.randf_range(-0.25, 0.25), 0, rg.randf_range(-0.25, 0.25))).normalized()
				var l := h / float(segs)
				var r2 := r * 0.72
				_limb(tm, p, d, l, r, r2, col, 6)
				p += d * l
				# 途中から枝が出る
				if s >= 1:
					var nb := 2 + rg.randi() % 2
					for b in nb:
						var ang := rg.randf() * TAU
						var bd := Vector3(cos(ang) * 0.9, 0.25 + rg.randf() * 0.7, sin(ang) * 0.9).normalized()
						_branch(tm, rg, p - d * l * rg.randf() * 0.6, bd, 0.8 + rg.randf() * 0.9 - 0.12 * s, r2 * 0.55, 3, col)
				r = r2
			# 先端は折れて尖る or 二股
			if vi % 3 == 0:
				_branch(tm, rg, p, Vector3(0.5, 1, 0.1).normalized(), 0.8, r * 0.6, 2, col)
				_branch(tm, rg, p, Vector3(-0.5, 1, -0.2).normalized(), 0.7, r * 0.6, 2, col)
			else:
				_limb(tm, p, lean, 0.35, r, 0.01, col, 5)
			# 根元の張り出し
			for k in 3:
				var ra := rg.randf() * TAU
				_limb(tm, Vector3(0, 0.25, 0), Vector3(cos(ra), -0.4, sin(ra)).normalized(), 0.55, 0.1, 0.03, col, 4)
		meshes.append(tm.commit())
	var groups: Array = []
	for i in 8:
		groups.append([])
	var density := 0.5
	for y in MH:
		for x in MW:
			if map[y * MW + x] == 1:
				continue
			var nr := int(near[y * MW + x])
			if nr == 0:
				var far := false
				for oy in range(-4, 5, 2):
					for ox in range(-4, 5, 2):
						var nx := x + ox
						var ny := y + oy
						if nx >= 0 and ny >= 0 and nx < MW and ny < MH and map[ny * MW + nx] == 1:
							far = true
				if not far:
					continue
			var h := _hash(x, y)
			if h > (density if nr == 1 else 0.28):
				continue
			var jx := (_hash(x + 11, y) - 0.5) * 0.9
			var jy := (_hash(x, y + 17) - 0.5) * 0.9
			var sc := 0.5 + 0.4 * _hash(x + 3, y + 7)
			var vi2 := int(_hash(x + 77, y + 13) * 8.0) % 8
			groups[vi2].append([Vector3(x + 0.5 + jx, 0.0, y + 0.5 + jy), sc, _hash(x + 31, y + 5)])
	for gi in 8:
		var insts: Array = groups[gi]
		if insts.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[gi]
		mm.instance_count = insts.size()
		for i in insts.size():
			var it: Array = insts[i]
			var sc2: float = it[1]
			var rot := float(it[2]) * TAU
			var bs := Basis(Vector3.UP, rot).scaled(Vector3(sc2, sc2 * (0.85 + 0.35 * float(it[2])), sc2))
			mm.set_instance_transform(i, Transform3D(bs, it[0]))
			var tint := 0.45 + 0.45 * float(it[2])
			mm.set_instance_color(i, Color(0.3 * tint + 0.06, 0.25 * tint + 0.05, 0.2 * tint + 0.04))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = tree_mat
		geo.add_child(mi)

## 先細りの枝（円柱）
func _limb(st: SurfaceTool, p: Vector3, d: Vector3, l: float, r0: float, r1: float, col: Color, seg: int) -> void:
	var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
	var ax := d.cross(up).normalized()
	var az := d.cross(ax).normalized()
	var top := p + d * l
	for i in seg:
		var a0 := float(i) / float(seg) * TAU
		var a1 := float(i + 1) / float(seg) * TAU
		var o0 := ax * cos(a0) + az * sin(a0)
		var o1 := ax * cos(a1) + az * sin(a1)
		var n := (o0 + o1).normalized()
		var shade := 0.65 + 0.35 * (n.x * 0.5 + n.z * 0.4 + 0.5)
		var cc := Color(col.r * shade, col.g * shade, col.b * shade)
		for q in [p + o0 * r0, p + o1 * r0, top + o1 * r1, p + o0 * r0, top + o1 * r1, top + o0 * r1]:
			st.set_normal(n)
			st.set_color(cc)
			st.add_vertex(q)

## ねじれた枝を再帰的に伸ばす
func _branch(st: SurfaceTool, rg: RandomNumberGenerator, p: Vector3, d: Vector3, l: float, r: float, depth: int, col: Color) -> void:
	var r1 := r * 0.45
	_limb(st, p, d, l, r, r1, col, 4)
	var e := p + d * l
	if depth <= 0 or l < 0.25:
		return
	var n := 2 + (rg.randi() % 2)
	for k in n:
		var nd := (d + Vector3(rg.randf_range(-0.9, 0.9), rg.randf_range(-0.3, 0.6), rg.randf_range(-0.9, 0.9))).normalized()
		_branch(st, rg, p + d * l * rg.randf_range(0.5, 1.0), nd, l * rg.randf_range(0.45, 0.7), r1 * 0.8, depth - 1, col)

func _cone(st: SurfaceTool, pos: Vector3, r0: float, r1: float, h: float, col: Color, seg: int) -> void:
	for i in seg:
		var a0 := float(i) / float(seg) * TAU
		var a1 := float(i + 1) / float(seg) * TAU
		var p0 := pos + Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p1 := pos + Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var t0 := pos + Vector3(cos(a0) * r1, h, sin(a0) * r1)
		var t1 := pos + Vector3(cos(a1) * r1, h, sin(a1) * r1)
		var n := Vector3(cos((a0 + a1) * 0.5), 0.45, sin((a0 + a1) * 0.5)).normalized()
		var shade := 0.7 + 0.3 * (n.x * 0.5 + n.z * 0.3 + 0.5)
		var cc := Color(col.r * shade, col.g * shade, col.b * shade)
		for p in [p0, p1, t1, p0, t1, t0]:
			st.set_normal(n)
			st.set_color(cc)
			st.add_vertex(p)
