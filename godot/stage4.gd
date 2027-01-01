extends RefCounted
## 最高画質の舞台：地面・壁・木・村・罠・宝箱・イベントの物・敵や人の3Dモデルを並べて動かす。
## ゲームの中身（位置・当たり判定）は main.gd のまま。ここは見た目だけを受け持つ。

const A4 = preload("res://art4.gd")
const Gear = preload("res://gear.gd")
const G4 = preload("res://ground4.gd")
const E3 = preload("res://ev3d.gd")
const Terror = preload("res://terror.gd")
var ter
var e3
var g4
const CH := 16                 # 地形のまとまり（この単位で画面外を描かない）
var v                          # view25
var main
var root: Node3D
var rigs := {}
var pool := {}                 # 使い回し {モデル名: [rig...]}
var dying: Array = []
var objs := {}                 # 動かない物 {key: Node3D}
var built := 0                 # このフレームで作った数
var wallm: ShaderMaterial
var spin_sh: Shader
var pond_sh: Shader
var mist: MeshInstance3D
var flames: Array = []
var last_hp := {}
var fr := 0
var occ := {}

func setup(vw, r: Node3D) -> void:
	v = vw
	main = v.main
	root = r
	ter = Terror.new(self)

# ================================================= 地形
func _h(x: int, y: int) -> float:
	return v._hash(x, y)

func build(geo: Node3D) -> void:
	for k in objs:
		if is_instance_valid(objs[k]):
			objs[k].queue_free()
	objs.clear()
	flames.clear()
	clear_rigs()
	var MW: int = main.MW
	var MH: int = main.MH
	var out: bool = main.OUT_FLOORS.has(main.floor_no) and main.mode != "cave"
	g4 = G4.new(self)
	var map: PackedByteArray = g4.openmap(out)
	var cave: bool = main.mode == "cave"
	var f: int = main.floor_no
	var village_only: bool = f == 0
	# 歩ける所からの距離（1〜6マスまで）：外の地面と木を置く範囲
	var near := PackedByteArray()
	near.resize(MW * MH)
	var q := PackedInt32Array()
	for i in MW * MH:
		if map[i] == 1:
			near[i] = 1
			q.append(i)
	var head := 0
	var reach := (13 if v.tp else 7) if out else 2
	while head < q.size():
		var c := q[head]
		head += 1
		var d := near[c]
		if d >= reach:
			continue
		var cx := c % MW
		for o in [1, -1, MW, -MW]:
			var ni: int = c + o
			if ni < 0 or ni >= MW * MH or near[ni] != 0 or absi(ni % MW - cx) > 1:
				continue
			near[ni] = d + 1
			q.append(ni)
	if not out:
		# 斜めの角も壁でふさぐ
		for y in range(1, MH - 1):
			for x in range(1, MW - 1):
				var i := y * MW + x
				if near[i] == 0 and (map[i + 1 + MW] == 1 or map[i - 1 + MW] == 1 or map[i + 1 - MW] == 1 or map[i - 1 - MW] == 1):
					near[i] = 2
	var fm := A4.floor_mat(f, false, cave, v.noise_tex, v.expl_tex)
	var vm: ShaderMaterial = A4.floor_mat(f, true, false, v.noise_tex, v.expl_tex) if main.mode == "" else null
	wallm = A4.wall_mat(f, cave, v.expl_tex)
	var aot = g4.ao(near, out)
	var hg = g4.hgt()
	for mt in [fm, vm]:
		if mt != null:
			mt.set_shader_parameter("aot", aot)
			mt.set_shader_parameter("useao", 1.0)
			if hg != null:
				mt.set_shader_parameter("hgt", hg)
				mt.set_shader_parameter("useh", 1.0)
	var tm: ShaderMaterial = A4.ter_mat(fm, main.terr.liquid, g4.rock_tint())
	var vr: Rect2 = Rect2(main.vrect).grow(0.0)
	var H := 2.35
	var tpv: bool = v.tp
	v.ceil_h = 0.0
	if tpv and not out:
		H = 7.4 if main.terr.any and main.terr.hills and main.mode == "" else 4.6
		v.ceil_h = H
	for cy in range(0, MH, CH):
		for cx in range(0, MW, CH):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var sv := SurfaceTool.new()
			sv.begin(Mesh.PRIMITIVE_TRIANGLES)
			var ws := SurfaceTool.new()
			ws.begin(Mesh.PRIMITIVE_TRIANGLES)
			var tr := SurfaceTool.new()
			tr.begin(Mesh.PRIMITIVE_TRIANGLES)
			var cs := SurfaceTool.new()
			cs.begin(Mesh.PRIMITIVE_TRIANGLES)
			var ncs := 0
			var ntr := 0
			if tpv and not out:
				# 天井
				for y in range(cy, mini(MH, cy + CH)):
					var x0 := -1
					for x in range(cx, mini(MW, cx + CH) + 1):
						var inn: bool = x < mini(MW, cx + CH) and near[y * MW + x] != 0
						if inn and x0 < 0:
							x0 = x
						elif not inn and x0 >= 0:
							v._quad3(cs, Vector3(x0, H, y + 1), Vector3(x, H, y + 1), Vector3(x, H, y), Vector3(x0, H, y), Vector3.DOWN, Color.WHITE)
							x0 = -1
							ncs += 1
			var nf := 0
			var nv := 0
			var nw := 0
			for y in range(cy, mini(MH, cy + CH)):
				var x := cx
				while x < mini(MW, cx + CH):
					var nr := near[y * MW + x]
					if nr == 0 or (nr > 1 and not out):
						if nr > 1:
							nw += _wall(ws, map, x, y, MW, MH, H)
						x += 1
						continue
					if not g4.flat(y * MW + x):
						if g4.cell(tr, x, y):
							ntr += 1
						if g4.dais_side(ws, x, y):
							nw += 1
						x += 1
						continue
					# 横に続くマスは1枚にまとめて面を減らす
					var vil: bool = vm != null and vr.has_point(Vector2(x + 0.5, y + 0.5))
					var x2 := x + 1
					while x2 < mini(MW, cx + CH) and near[y * MW + x2] != 0 and (near[y * MW + x2] == 1 or out) and g4.flat(y * MW + x2) and (vm != null and vr.has_point(Vector2(x2 + 0.5, y + 0.5))) == vil:
						x2 += 1
					var tgt := sv if vil else st
					for p in [Vector3(x, 0, y), Vector3(x2, 0, y), Vector3(x2, 0, y + 1), Vector3(x, 0, y), Vector3(x2, 0, y + 1), Vector3(x, 0, y + 1)]:
						tgt.set_normal(Vector3.UP)
						tgt.add_vertex(p)
					if vil:
						nv += 1
					else:
						nf += 1
					x = x2
			for it in [[nf, st, fm, false], [nv, sv, vm, false], [nw, ws, wallm, true], [ntr, tr, tm, true], [ncs, cs, wallm, false]]:
				if int(it[0]) == 0:
					continue
				var mi := MeshInstance3D.new()
				mi.mesh = it[1].commit()
				mi.material_override = it[2]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if it[3] and not (tpv and not out) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				geo.add_child(mi)
	_scatter(geo, near, out, cave, village_only)
	g4.liquids(geo)
	g4.props(geo, near, out, cave)
	ter.build(geo)
	_fences()
	# この階に出る敵の素材を裏で読み始める
	var want: Array = ["ev_shadow", "ev_girl", "ev_onryo", "ev_mimic", "ev_cultist", "ev_stalker", "well", "maw", "pram", "forge", "ev_lantern", "ev_wander", "ev_ancestor", "ev_horse", "ev_headless", "chest0", "chest1", "shrine", "coffin", "hand", "portal", "stairs", "spikes", "trapF", "trapS", "trapG", "station", "track", "loco", "coach", "hero_" + String(main.cls)]
	for t in main.mon_types:
		want.append(t)
	for t in main.g5.D:
		if main.sk_level(t) > 0:
			want.append(main.g5.D[t]["md"])
	want.append(boss_name())
	want.append_array(Gear.names(String(main.cls), main.eq))
	for m in main.mact:
		want.append("hero_" + String(m["cls"]))
	A4.trim(want)
	A4.preload_async(want)

func _wall(st: SurfaceTool, map: PackedByteArray, x: int, y: int, MW: int, MH: int, H: float) -> int:
	v._quad3(st, Vector3(x, H, y), Vector3(x + 1, H, y), Vector3(x + 1, H, y + 1), Vector3(x, H, y + 1), Vector3.UP, Color.WHITE)
	if y > 0 and map[(y - 1) * MW + x] == 1:
		v._quad3(st, Vector3(x + 1, H, y), Vector3(x, H, y), Vector3(x, 0, y), Vector3(x + 1, 0, y), Vector3(0, 0, -1), Color.WHITE)
	if x + 1 < MW and map[y * MW + x + 1] == 1:
		v._quad3(st, Vector3(x + 1, H, y + 1), Vector3(x + 1, H, y), Vector3(x + 1, 0, y), Vector3(x + 1, 0, y + 1), Vector3(1, 0, 0), Color.WHITE)
	if y + 1 < MH and map[(y + 1) * MW + x] == 1:
		v._quad3(st, Vector3(x, H, y + 1), Vector3(x + 1, H, y + 1), Vector3(x + 1, 0, y + 1), Vector3(x, 0, y + 1), Vector3(0, 0, 1), Color.WHITE)
	if x > 0 and map[y * MW + x - 1] == 1:
		v._quad3(st, Vector3(x, H, y), Vector3(x, H, y + 1), Vector3(x, 0, y + 1), Vector3(x, 0, y), Vector3(-1, 0, 0), Color.WHITE)
	return 1

## 同じ物をまとめて置く（木・がれき・骨・ろうそく・柱など）
func _scatter(geo: Node3D, near: PackedByteArray, out: bool, cave: bool, _vo: bool) -> void:
	var MW: int = main.MW
	var MH: int = main.MH
	var f: int = main.floor_no
	var sets := {}     # "モデル|まとまり" → [Transform3D...]
	var snowy := f == 10 or f == 11
	for y in range(1, MH - 1):
		for x in range(1, MW - 1):
			var i := y * MW + x
			var nr := near[i]
			if nr == 0:
				continue
			if main.terr.any and main.mode == "" and (main.terr.see(i) or main.terr.tt[i] == 5 or main.terr.tt[i] == 6):
				continue
			var h := _h(x, y)
			var h2 := _h(x + 31, y + 17)
			var h3 := _h(x + 77, y + 5)
			var nm := ""
			var sc := 1.0
			var jit := 0.35
			if out:
				if nr >= 2:
					var dn := (0.40 if not v.tp or nr == 3 else 0.24) if nr <= 3 else (0.24 if nr <= 7 else 0.17)
					if h < dn:
						if f == 4:
							nm = ["boulder", "ribs", "tree4", "bones", "boulder", "stump"][int(h2 * 5.99)] if h < 0.16 else ""
						elif f == 13:
							nm = ["tree3", "tree4", "boulder", "ribs", "tree5"][int(h2 * 4.99)] if h < 0.26 else ""
						elif f == 16:
							nm = ["crystal", "crystal", "boulder", "tree5"][int(h2 * 3.99)] if h < 0.24 else ""
						elif f == 2:
							nm = ["tree3", "tree4", "tree5", "grave0", "grave1", "grave2", "grave3", "tree5", "stump"][int(h2 * 8.99)]
						else:
							nm = ["tree3", "tree4", "tree5", "tree3", "tree4", "tree5", "stump", "boulder"][int(h2 * 7.99)]
						sc = 0.78 + 0.5 * h3
						if nm == "ribs":
							sc = 0.6 + 0.5 * h3
						if nm.begins_with("grave"):
							sc = 0.9 + 0.2 * h3
				elif h < 0.012 and not main.blk.has(i):
					nm = ["bones", "rubble", "bones", "candles"][int(h2 * 3.99)]
					sc = 0.6 + 0.3 * h3
			elif nr == 1 and not main.blk.has(i):
				var by_wall: bool = near[i - 1] > 1 or near[i - MW] > 1
				if by_wall and h < 0.10:
					nm = ["rubble", "bones", "candles", "candles", "rubble", "gibbet" if h2 > 0.93 else "bones"][int(h3 * 5.99)]
					sc = 0.62 + 0.3 * h2
					jit = 0.12
				elif h < 0.006:
					nm = "bones"
					sc = 0.7
				# 部屋の角の柱
				if near[i - 1] > 1 and near[i - MW] > 1 and h3 < 0.55:
					nm = "pillar"
					sc = 0.78
					jit = -0.32
			if nm == "":
				continue
			var pos := Vector3(x + 0.5 + (h2 - 0.5) * 2.0 * jit, 0.0, y + 0.5 + (h3 - 0.5) * 2.0 * jit)
			if jit < 0.0:
				pos = Vector3(x + 0.5 + jit, 0.0, y + 0.5 + jit)
			pos.y = main.terr.ground(Vector2(pos.x, pos.z))
			var rot := h3 * TAU if not nm.begins_with("grave") else (h3 - 0.5) * 0.5
			var key := "%s|%d|%d|%d" % [nm, x / 9, y / 9, 1 if v.tp and out and nr > 4 else 0]
			if not sets.has(key):
				sets[key] = []
			sets[key].append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos))
			if nm == "candles" and flames.size() < 60:
				flames.append([Vector2(pos.x, pos.z), Color(1.0, 0.6, 0.28), 1.5, 4.0, 0.6])
			elif nm == "crystal" and flames.size() < 60 and nr <= 2:
				flames.append([Vector2(pos.x, pos.z), Color(0.65, 0.4, 1.0), 1.6, 4.5, 1.2])
	for key in sets:
		var nm2: String = String(key).split("|")[0]
		var ms := A4.mesh(nm2)
		if ms == null:
			continue
		var arr: Array = sets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ms
		mm.instance_count = arr.size()
		for k in arr.size():
			mm.set_instance_transform(k, arr[k])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := A4.mat(nm2)
		if snowy and (nm2.begins_with("tree") or nm2 == "stump" or nm2 == "boulder"):
			m = m.duplicate()
			m.set_shader_parameter("rimc", Color(0.7, 0.8, 1.0))
			m.set_shader_parameter("rim", 0.5 if v.tp else 1.6)
			m.set_shader_parameter("gain", 1.25)
		m.set_shader_parameter("see", 1.0)
		mi.material_override = m
		mi.lod_bias = 32.0
		if v.tp:
			mi.visibility_range_end = 48.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not (nm2 in ["bones", "candles", "rubble"]) and not String(key).ends_with("|1") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geo.add_child(mi)

func _fences() -> void:
	if main.mode != "":
		return
	for g in main.fence:
		var c: Vector2i = g
		var by := false
		var ax := false
		for nb in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if main.gates.has(c + nb):
				by = true
			if main.fence_set.has(c + nb) and nb.x != 0:
				ax = true
		var n: Node3D = A4.prop("gatepost" if by else "fence")
		if n == null:
			return
		n.position = Vector3(c.x + 0.5, 0, c.y + 0.5)
		n.rotation.y = 0.0 if ax or by else PI * 0.5
		if v.tp and not by:
			var fm: Array = []
			A4._meshes(n, fm)
			for q in fm:
				q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(n)
		objs["f%d_%d" % [c.x, c.y]] = n
		if by:
			flames.append([Vector2(c.x + 0.5, c.y + 0.5), Color(1.0, 0.5, 0.18), 2.0, 6.0, 2.8])

# ================================================= 動かない物を「いま必要な分だけ」置く
var seen := {}
func _obj(key: String, nm: String, p: Vector2, y: float = 0.0, yaw: float = 0.0, sc: float = 1.0, tint: Color = Color.WHITE) -> Node3D:
	seen[key] = true
	var n = objs.get(key)
	if n == null or not is_instance_valid(n) or n.get_meta("nm", "") != nm:
		if n != null and is_instance_valid(n):
			n.queue_free()
		n = A4.prop(nm, tint)
		if n == null:
			n = Node3D.new()
		n.set_meta("nm", nm)
		root.add_child(n)
		objs[key] = n
	n.position = Vector3(p.x, y + main.terr.ground(p), p.y)
	n.rotation.y = yaw
	n.scale = Vector3.ONE * sc
	return n

func _vis(p: Vector2, r: float = 22.0) -> bool:
	if v.tp:
		return p.distance_squared_to(main.ppos) < 1300.0
	if p.distance_squared_to(main.ppos) > r * r:
		return false
	var i: int = int(floor(p.y)) * main.MW + int(floor(p.x))
	return main.expl.size() != main.MW * main.MH or i < 0 or i >= main.expl.size() or main.expl[i] != 0

func _spin(key: String, p: Vector2, y: float, sz: Vector2, col: Color, upright: bool) -> void:
	seen[key] = true
	var n = objs.get(key)
	if n == null or not is_instance_valid(n):
		if spin_sh == null:
			spin_sh = Shader.new()
			spin_sh.code = "shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled; uniform vec3 col : source_color; uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void fragment() { vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = atan(p.y, p.x); float n = texture(noise, vec2(a * 0.3183 + r * 0.9 - TIME * 0.25, r * 0.6 - TIME * 0.35)).r; float n2 = texture(noise, vec2(-a * 0.159 + r * 1.4 + TIME * 0.12, r * 0.4 + TIME * 0.2)).r; float e = smoothstep(1.0, 0.72, r); ALBEDO = col * (pow(n, 2.0) * 3.0 + pow(n2, 3.0) * 3.0 + smoothstep(0.6, 0.95, r) * 0.8) * e; ALPHA = e; }"
		n = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = sz
		n.mesh = qm
		var m := ShaderMaterial.new()
		m.shader = spin_sh
		m.set_shader_parameter("col", col)
		m.set_shader_parameter("noise", v.noise_tex)
		n.material_override = m
		root.add_child(n)
		objs[key] = n
	n.position = Vector3(p.x, y + main.terr.ground(p), p.y)
	n.rotation = Vector3(0, PI * 0.25, 0) if upright else Vector3(-PI * 0.5, 0, 0)

func _water(key: String, p: Vector2, r: float, col: Color, glow: float) -> void:
	seen[key] = true
	var n = objs.get(key)
	if n == null or not is_instance_valid(n):
		if pond_sh == null:
			pond_sh = Shader.new()
			pond_sh.code = A4.POND_SH
		n = MeshInstance3D.new()
		var qm := PlaneMesh.new()
		qm.size = Vector2.ONE * r * 2.0
		n.mesh = qm
		var m := ShaderMaterial.new()
		m.shader = pond_sh
		m.set_shader_parameter("col", col)
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("noise", v.noise_tex)
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(n)
		objs[key] = n
	n.position = Vector3(p.x, 0.02, p.y)

const SHC := {"hp": Color(1.0, 0.15, 0.12), "mp": Color(0.2, 0.4, 1.0), "haste": Color(0.3, 1.0, 0.8), "power": Color(1.0, 0.5, 0.1), "guard": Color(0.6, 0.7, 1.0), "fortune": Color(1.0, 0.85, 0.25)}
var lights: Array = []     # このフレームの光源候補 [位置, 色, 強さ, 範囲, 高さ]

const HellRide := preload("res://hellride.gd")
var hell = null
var hell_p := Vector2.ZERO
var hell_n := 6.0
func _hell_tick() -> void:
	if hell == null or not is_instance_valid(hell.root) or not hell.root.visible or main.coach_t >= 0.0:
		return
	var hd: Vector2 = hell_p + Vector2(3.4, 0.0)
	var dist: float = main.ppos.distance_to(hd)
	var dt := minf(main.get_process_delta_time(), 0.1)
	hell.tick(dt, 0.0)
	var pu := 0.85 + 0.15 * sin(main.t_total * 9.0) * sin(main.t_total * 3.7)
	lights.append([hd, Color(1.0, 0.42, 0.14), (3.6 + (1.6 if hell.fire_on() else 0.0)) * pu, 7.0, 2.0])
	hell_n -= dt
	if main.snd == null or main.title_open or dist > 13.0:
		return
	if hell_n <= 0.0:       # ときどき、いななく
		hell_n = randf_range(13.0, 24.0)
		hell.roar = 0.8
		main.snd.play("neigh", -3.0 - dist * 1.3, randf_range(0.82, 1.0))
	for e in hell.ev:
		main.snd.play(e, -6.0 - dist * 1.5, randf_range(0.85, 1.0))

func _sync_objs() -> void:
	seen.clear()
	lights.clear()
	var tt: float = main.t_total
	for k in objs:
		if String(k).begins_with("f") or String(k).begins_with("V") or String(k).begins_with("Z"):       # Z＝terror.gd が自分で片づける
			seen[k] = true
	# 村の建物など
	if main.mode == "":
		for o in main.vil_objs:
			var id := int(o["i"])
			if not v.P3D.has(id):
				continue
			var wp: Vector2 = o["p"]
			var key := "V%d_%d_%d" % [id, int(wp.x * 10.0), int(wp.y * 10.0)]
			if objs.has(key):
				var on: bool = wp.distance_squared_to(main.ppos) < 1100.0
				if objs[key].visible != on:
					objs[key].visible = on
				continue
			if wp.distance_squared_to(main.ppos) > 1100.0:
				continue
			var kd := String(o["kind"])
			var nm: String = v.P3D[id]
			if id == 220:       # 悪魔の馬車：馬が息をし、火を吐く
				hell = HellRide.new(root, false, 0.52)
				hell.root.position = Vector3(wp.x, main.terr.ground(wp), wp.y)
				hell.root.rotation.y = PI * 0.5
				objs[key] = hell.root
				seen[key] = true
				hell_p = wp
				continue
			if nm.begins_with("grave"):
				nm = "grave%d" % (int(wp.x * 7.0 + wp.y * 3.0) % 4)
			var yaw := 0.0
			if kd == "deadtree" or (kd == "grave"):
				yaw = fmod(wp.x * 7.3 + wp.y * 3.1, TAU) if kd == "deadtree" else fmod(wp.x, 0.6) - 0.3
			elif kd == "house" and wp.y > main.village_c.y + 2.0:
				yaw = PI       # 南側の家は村の広場を向く
			var n := _obj(key, nm, wp, 0.0, yaw, 0.62 if nm == "stash" else 1.0)
			if id == 15:
				_fire(n, 0.55, 1.0)
		_hell_tick()
		var sa: Vector2 = main.village_c + main.SMITH_AT
		if sa.distance_squared_to(main.ppos) < 1100.0:
			var first: bool = not objs.has("forge")
			var fo := _obj("forge", "forge", sa)
			if first:
				_fire(fo, 0.34, 0.75, Vector3(-1.05, 1.08, -0.40))
			var pu := 0.8 + 0.2 * sin(tt * 7.0) * sin(tt * 3.1)
			lights.append([sa + Vector2(-1.05, 0.45), Color(1.0, 0.45, 0.14), 4.2 * pu, 7.5, 1.7])
	# 宝箱・祠・洞窟
	for i in main.wobjs.size():
		var o: Dictionary = main.wobjs[i]
		var p: Vector2 = o["p"]
		if not _vis(p):
			continue
		match String(o["kind"]):
			"chest":
				_obj("c%d" % i, "chest1" if o["open"] else "chest0", p, 0.0, (_h(int(p.x), int(p.y)) - 0.3) * 0.9, 1.15)
				if not o["open"]:
					lights.append([p, Color(1.0, 0.75, 0.35), 0.8, 3.0, 0.9])
			"shrine":
				var used: bool = o["used"]
				var col: Color = SHC.get(String(o["type"]), Color.WHITE)
				_obj("h%d%s" % [i, "u" if used else ""], "shrine", p, 0.0, PI * 0.25, 1.0, col.darkened(0.9) if used else col)
				if not used:
					lights.append([p, col, 2.2, 5.5, 1.5])
			"cave":
				_obj("k%d" % i, "cave", p + Vector2(-0.5, -0.5), 0.0, PI * 0.25, 1.0)
				lights.append([p, Color(1.0, 0.15, 0.1), 1.4, 4.5, 1.6])
	main.hill.props(self)
	# 罠
	for i in main.traps.size():
		var tp: Dictionary = main.traps[i]
		var p: Vector2 = tp["p"]
		if not _vis(p, 17.0):
			continue
		var kk := String(tp["k"])
		_obj("t%d" % i, "trap" + kk, p)
		var stt: int = tp["st"]
		if kk == "S":
			_obj("s%d" % i, "spikes", p, 0.02 if stt == 2 else (-0.42 if stt == 1 else -0.72))
		elif kk == "F":
			lights.append([p, Color(1.0, 0.4, 0.1), 3.4 if stt == 2 else (1.4 if stt == 1 else 0.4), 4.5, 0.8])
	# 松明
	for i in main.torches.size():
		var p: Vector2 = main.torches[i]
		if not _vis(p, 19.0):
			continue
		var cx := int(p.x)
		var cy := int(p.y)
		var q := Vector2(cx + 1.0, cy + 0.5) if main.walkable(p.x + 1.0, p.y) else Vector2(cx + 0.5, cy + 1.0)
		var first := not objs.has("T%d" % i)
		var n := _obj("T%d" % i, "torch", q)
		if first:
			_fire(n, 0.16, 0.5, Vector3(0.165, 1.8, 0.165))
		var ac: Array = main.AMB[main.floor_no - 1]
		lights.append([q + Vector2(0.35, 0.35), Color(float(ac[5]) / 255.0, float(ac[6]) / 255.0, float(ac[7]) / 255.0).lerp(Color(1.0, 0.82, 0.66), 0.45), 1.9, 7.0, 2.0])
	for fl in flames:
		if Vector2(fl[0]).distance_squared_to(main.ppos) < 260.0:
			lights.append(fl)
	# 門・階段・ポータル
	var ports: Array = []
	if main.portal_on:
		ports.append(["Pa", main.portal_a, Color(0.25, 0.55, 1.0)])
		ports.append(["Pb", main.portal_b(), Color(0.25, 0.55, 1.0)])
	if main.gate_on:
		ports.append(["Pg", main.gate_p, Color(0.2, 1.0, 0.35)])
	if main.mode == "cave":
		ports.append(["Px", main.cave_exit, Color(0.6, 0.45, 1.0)])
	for pt in ports:
		if Vector2(pt[1]).distance_to(main.ppos) < 24.0:
			_obj(pt[0], "portal", pt[1], 0.0, PI * 0.25)
			_spin(String(pt[0]) + "s", pt[1], 1.15, Vector2(1.5, 2.1), pt[2], true)
			lights.append([pt[1], pt[2], 2.4, 6.0, 1.4])
	if main.stairs_on:
		_obj("stairs", "stairs", main.boss_c, 0.0, PI * 0.25)
		lights.append([main.boss_c, Color(1.0, 0.5, 0.2), 1.2, 5.5, 2.2])
	# 池
	for i in main.ponds.size():
		var o: Dictionary = main.ponds[i]
		if Vector2(o["p"]).distance_to(main.ppos) < 24.0:
			_water("w%d" % i, o["p"], float(o["r"]) * 1.12, Color(0.03, 0.07, 0.07), 0.25)
	# イベントの物
	if main.ev4.has("coffin"):
		var p: Vector2 = main.ev4["coffin"]["p"]
		_obj("coffin", "coffin", p, 0.0, 0.5, 1.15)
		lights.append([p, Color(0.3, 1.0, 0.55), 1.8, 4.5, 1.0])
	if main.ev4.has("hands"):
		var hi := 0
		for sp in main.ev4["hands"]["spots"]:
			var t: float = sp["t"]
			var rise := 0.0 if t < 1.1 else minf(1.0, (t - 1.1) / 0.35) * (maxf(0.0, (4.4 - t) / 0.5) if t > 3.9 else 1.0)
			for k in 5:
				var a := float(k) * 1.26 + float(sp["seed"])
				_obj("hd%d_%d" % [hi, k], "hand", Vector2(sp["p"]) + Vector2(cos(a), sin(a)) * (0.16 + 0.2 * float(k % 2 + 1)), -0.8 + 0.8 * rise + 0.03 * sin(tt * 9.0 + a), a + 0.35 * sin(tt * 5.0 + a * 2.0), 1.0 + 0.25 * sin(a * 3.0))
			hi += 1
	if main.ev5.has("spring"):
		var p: Vector2 = main.ev5["spring"]["p"]
		_obj("spring", "spring", p, 0.0, PI * 0.25)
		_water("springw", p, 0.9, Color(0.10, 0.45, 0.75), 1.6)
		lights.append([p, Color(0.3, 0.7, 1.0), 2.4, 6.0, 1.2])
	if main.ev5.has("met"):
		var mk := 0
		for o in main.ev5["met"]["list"]:
			var u := clampf(float(o["t"]) / 1.2, 0.0, 1.0)
			var n := _obj("met%d" % mk, "meteor", Vector2(o["p"]) + Vector2(-3.0, -3.0) * (1.0 - u), 11.0 * (1.0 - u) + 0.3, tt * 3.0)
			n.rotation.x = tt * 4.0
			lights.append([o["p"], Color(1.0, 0.4, 0.1), 1.0 + 3.0 * u, 6.0, 2.0])
			mk += 1
	main.hor.stage(self, main.hor.sdt)
	if e3 == null:
		e3 = E3.new(self)
	e3.sync(minf(0.05, main.get_process_delta_time()))
	if g4 != null:
		g4.sync()
	for k in objs.keys():
		if not seen.has(k):
			if is_instance_valid(objs[k]):
				objs[k].queue_free()
			objs.erase(k)

var blood: MultiMeshInstance3D
var blood_n := -1
## 血だまり：床に貼る飛び散り模様（まとめて1回で描く）
func _blood() -> void:
	if blood == null or not is_instance_valid(blood):
		blood = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE
		mm.mesh = pm
		mm.instance_count = 160
		mm.visible_instance_count = 0
		blood.multimesh = mm
		var sh := Shader.new()
		sh.code = "shader_type spatial; render_mode blend_mix, depth_draw_never, shadows_disabled, diffuse_lambert, specular_schlick_ggx; uniform sampler2D t : source_color, filter_linear_mipmap; varying flat vec4 cd; void vertex() { cd = INSTANCE_CUSTOM; } void fragment() { vec4 c = texture(t, UV * 0.5 + cd.xy); ALBEDO = c.rgb * 0.75; ROUGHNESS = 0.24; SPECULAR = 0.6; ALPHA = c.a * cd.z; }"
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("t", load("res://assets/m4/t_blood.webp"))
		blood.material_override = m
		blood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blood.custom_aabb = AABB(Vector3(-20, -1, -20), Vector3(180, 3, 180))
		root.add_child(blood)
	var ds: Array = main.decals
	var n := mini(ds.size(), 160)
	var tag: int = n if n < 140 else n + int(Vector2(ds[0]["p"]).x * 100.0) * 1000
	if tag == blood_n:
		return
	blood_n = tag
	var bm := blood.multimesh
	bm.visible_instance_count = n
	for i in n:
		var d: Dictionary = ds[i]
		var p: Vector2 = d["p"]
		var sz: float = float(d["r"]) * 0.115
		bm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(d["a"])).scaled(Vector3(sz, 1, sz)), Vector3(p.x, 0.012 + 0.0004 * float(i % 9) + main.terr.ground(p), p.y)))
		var q := int(absf(float(d["s"])) * 97.0) % 4
		bm.set_instance_custom_data(i, Color(0.5 * float(q % 2), 0.5 * float(q / 2), 0.92, 0))

var flame_mesh: QuadMesh
func _fire(par: Node3D, r: float, h: float, at: Vector3 = Vector3(0, 0.35, 0)) -> void:
	if flame_mesh == null:
		flame_mesh = QuadMesh.new()
		flame_mesh.size = Vector2(1, 1)
		var sh := Shader.new()
		sh.code = "shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled; uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying flat float ph;
void vertex() { ph = fract(MODEL_MATRIX[3].x * 3.7 + MODEL_MATRIX[3].z * 1.9) * 31.0; vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0); MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(INV_VIEW_MATRIX[0].xyz) * s.x, 0.0), vec4(normalize(INV_VIEW_MATRIX[1].xyz * 0.55 + vec3(0.0, 0.6, 0.0)) * s.y, 0.0), vec4(INV_VIEW_MATRIX[2].xyz, 0.0), MODEL_MATRIX[3]); }
uniform sampler2D fl : source_color, filter_linear_mipmap;
void fragment() { float f = mod(TIME * 21.0 + ph, 31.0); float i0 = floor(f); vec2 u = clamp(UV, 0.01, 0.99); vec4 c = mix(texture(fl, (u + vec2(mod(i0, 8.0), floor(i0 / 8.0))) / vec2(8.0, 4.0)), texture(fl, (u + vec2(mod(i0 + 1.0, 8.0), floor((i0 + 1.0) / 8.0))) / vec2(8.0, 4.0)), f - i0); ALBEDO = c.rgb * c.a * 1.25; ALPHA = 1.0; }"
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("fl", load("res://assets/hud/fx_flame.webp"))
		flame_mesh.material = m
	var q := MeshInstance3D.new()
	q.mesh = flame_mesh
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = at + Vector3(0, h * 0.5, 0)
	q.scale = Vector3(r * 2.9, h * 1.9, 1)
	par.add_child(q)

# ================================================= 動くもの
func clear_rigs() -> void:
	for k in rigs:
		_free(rigs[k]["rig"])
	rigs.clear()
	for d in dying:
		_free(d["rig"])
	dying.clear()
	for nm in pool:
		for r in pool[nm]:
			r["root"].queue_free()
	pool.clear()
	last_hp.clear()

func _free(r: Dictionary) -> void:
	if is_instance_valid(r["root"]):
		r["root"].queue_free()

func _recycle(r: Dictionary) -> void:
	var nm: String = r["key"]
	if not pool.has(nm):
		pool[nm] = []
	if pool[nm].size() >= 8:
		_free(r)
		return
	r["root"].visible = false
	(r["mat"] as ShaderMaterial).set_shader_parameter("melt", 0.0)
	(r["mat"] as ShaderMaterial).set_shader_parameter("hit", Color(0, 0, 0))
	pool[nm].append(r)

## モデルを1体用意する。1フレームに作りすぎない（must=true は必ず作る）
func _take(key: String, nm: String, sc: float, ghost: bool, cast: bool, must: bool = false) -> Dictionary:
	var e = rigs.get(key)
	if e != null and e["nm"] == nm:
		e["used"] = fr
		return e
	if e != null:
		_recycle(e["rig"])
		rigs.erase(key)
	var pk := "%s_%.2f_%s" % [nm, sc, ghost]
	var r: Dictionary = {}
	if pool.has(pk) and not pool[pk].is_empty():
		r = pool[pk].pop_back()
		r["root"].visible = true
		r["cur"] = ""
		r["atk"] = 0.0
	else:
		if not must and (built >= 2 or not A4.ready(nm)):
			return {}
		built += 1
		r = A4.rig(nm, sc, ghost)
		if r.is_empty():
			return {}
		r["key"] = pk
		root.add_child(r["root"])
	r["cast"] = cast
	e = {"rig": r, "nm": nm, "used": fr, "init": false, "sp": 0.0, "sc": sc}
	rigs[key] = e
	return e

func _put(e: Dictionary, pos: Vector2, yaw: float, y: float, mv: bool, sw: float, dt: float, sc: float = 1.0, melt: float = 0.0) -> void:
	if e.is_empty():
		return
	var r: Dictionary = e["rig"]
	var rt: Node3D = r["root"]
	var vp: Vector2 = e.get("vis", pos)
	var vp0 := vp
	if not bool(e["init"]) or vp.distance_to(pos) > 3.0:
		vp = pos
		vp0 = pos
		rt.rotation.y = yaw
		e["init"] = true
	else:
		# 敵の位置は数フレームに1回しか更新されないので、なめらかに追わせる
		vp = vp.lerp(pos, 1.0 - exp(-15.0 * dt))
	e["vis"] = vp
	e["sp"] = lerpf(float(e["sp"]), vp.distance_to(vp0) / maxf(dt, 0.0001), 1.0 - exp(-9.0 * dt))
	rt.position = Vector3(vp.x, y + main._ground_z(vp) / 45.0, vp.y)
	rt.rotation.y = lerp_angle(rt.rotation.y, yaw, 1.0 - exp(-13.0 * dt))
	# 体の動き：走ると前へ傾き、曲がると内側へ倒れ、打たれるとのけぞる
	var spn: float = float(e["sp"])
	var ac2 := clampf((spn - float(e.get("sp0", spn))) / maxf(dt, 0.001), -30.0, 30.0)
	e["sp0"] = spn
	var tr2 := wrapf(rt.rotation.y - float(e.get("yw0", rt.rotation.y)), -PI, PI) / maxf(dt, 0.001)
	e["yw0"] = rt.rotation.y
	var kl := 1.0 - exp(-9.0 * dt)
	e["lx"] = lerpf(float(e.get("lx", 0.0)), clampf(spn * 0.026, 0.0, 0.15) + clampf(ac2 * 0.007, -0.12, 0.10), kl)
	e["lz"] = lerpf(float(e.get("lz", 0.0)), clampf(-tr2 * 0.030 * minf(1.0, spn * 0.4), -0.16, 0.16), kl)
	rt.rotation.x = float(e["lx"]) - 0.30 * float(e.get("fl", 0.0))
	rt.rotation.z = float(e["lz"])
	rt.scale = Vector3.ONE * sc
	# 画面の外は描かない・動かさない
	var on: bool = v.on_screen(rt.position, 2.6 * sc)
	if rt.visible != on:
		rt.visible = on
	if not on:
		return
	if melt != float(e.get("melt", 0.0)):
		e["melt"] = melt
		r["mat"].set_shader_parameter("melt", melt)
	r["stride"] = sc * float(e["sc"])
	A4.animate(r, mv or float(e["sp"]) > 0.35, sw, dt, float(e["sp"]), vp.distance_squared_to(main.ppos) > 64.0)
	# 顔は相手を追う（近くだけ）
	if e.has("look") and float(r["atk"]) <= 0.0:
		var lt: Vector2 = Vector2(e["look"]) - vp
		if lt.length() > 0.5:
			A4.look(r, wrapf(atan2(lt.x, lt.y) - rt.rotation.y, -PI, PI), dt)

## 近い敵が打たれた瞬間、体が白く光る
func _flash(e: Dictionary, k: int, hp: float, dt: float) -> void:
	if e.is_empty():
		return
	var l: float = last_hp.get(k, hp)
	last_hp[k] = hp
	var fl: float = float(e.get("fl", 0.0))
	if hp < l - 0.01:
		fl = 1.0
	if fl > 0.0:
		fl = maxf(0.0, fl - dt * 7.0)
		e["fl"] = fl
		e["rig"]["mat"].set_shader_parameter("hit", Color(0.55, 0.42, 0.36) * fl)

## 主人公：装備している物をそのまま身につける
func _hero() -> Dictionary:
	var c := String(main.cls)
	if not A4.has("hb_" + c):
		return _take("p", "hero_" + c, 1.12, false, ["mage", "healer", "necromancer", "warlock"].has(c), true)
	Gear.sex = main.sex
	var nm := "hb_" + Gear.sx(c)
	var e = rigs.get("p")
	if e != null and e["nm"] != nm:
		_free(e["rig"])
		rigs.erase("p")
		e = null
	if e == null:
		var r: Dictionary = Gear.rig(c, 1.12)
		r["key"] = nm
		root.add_child(r["root"])
		e = {"rig": r, "nm": nm, "used": fr, "init": false, "sp": 0.0, "sc": 1.12}
		rigs["p"] = e
	e["used"] = fr
	Gear.dress(e["rig"], c, main.eq)
	e["rig"]["trig"] = main.act_n
	e["rig"]["act"] = main.act
	e["rig"]["actd"] = main.act_d
	return e

func boss_name() -> String:
	if main.mode == "cow":
		return "boss_cow"
	if main.mode == "ghost":
		return "boss_ghost"
	return "boss_%d" % clampi(main.floor_no, 1, 18)

var fx3
func sync(dt: float) -> void:
	fr += 1
	if fx3 == null:
		fx3 = load("res://fx3.gd").new()
		fx3.setup(main, self)
	main.hor.sdt = dt
	built = 0
	_sync_objs()
	_blood()
	v.sync_train(dt)
	RenderingServer.global_shader_parameter_set("pme", Vector4(main.ppos.x, 1.0 + v.foc_h, main.ppos.y, 1.0 if v.tp else 0.0))
	if wallm != null:
		wallm.set_shader_parameter("me", v.foc if not v.tp else Vector2(-99, -99))
		var az: float = deg_to_rad(45.0) + v.cyaw
		wallm.set_shader_parameter("cd", Vector2(cos(az), sin(az)))
	# 主人公
	var pe := _hero()
	var lift: float = (main.pz - main._ground_z(main.ppos) + (sin((1.0 - main.leap_t / 0.28) * PI) * 46.0 if main.leap_t > 0.0 else 0.0)) / 45.0
	if fr % 12 == 0 and not pe.is_empty():
		var nb := -1
		var nd2 := 64.0
		for i in main.query(main.ppos, 8.0):
			var dd2: float = main.e_pos[i].distance_squared_to(main.ppos)
			if dd2 < nd2:
				nd2 = dd2
				nb = i
		if nb >= 0:
			pe["look"] = main.e_pos[nb]
		else:
			pe.erase("look")
	_put(pe, main.ppos, v._yaw_screen(main.face), lift, main.moving, main.swing_t / 0.25 if main.swing_t > 0.0 else 0.0, dt)
	if v.tp and v.t3.fp() and not pe.is_empty():
		pe["rig"]["root"].visible = false      # いちばん寄ったら一人称
	# 護衛
	for mi in main.mact.size():
		var m: Dictionary = main.mact[mi]
		if bool(m["dead"]):
			continue
		var mc := String(m["cls"])
		var me := _take("m%d" % mi, "hero_" + mc, 1.08, false, ["mage", "healer", "necromancer", "warlock"].has(mc), true)
		_put(me, m["p"], v._yaw_screen(float(m["face"])), 0.0, int(m["mv"]) == 1, float(m["sw"]) / 0.25 if float(m["sw"]) > 0.0 else 0.0, dt)
	# 敵
	var ids: Array = []
	for i in main.query(main.ppos, v.t3.SEE if v.tp else 17.5):
		if v.tp and not v.on_screen(Vector3(main.e_pos[i].x, main.terr.ground(main.e_pos[i]), main.e_pos[i].y), 2.0):
			continue
		ids.append(i)
	if ids.size() > 70:
		ids.sort_custom(func(a, b): return main.e_pos[a].distance_squared_to(main.ppos) < main.e_pos[b].distance_squared_to(main.ppos))
		ids.resize(70)
	for i in ids:
		var ep: Vector2 = main.e_pos[i]
		var ei: int = int(floor(ep.y)) * main.MW + int(floor(ep.x))
		if not v.tp and main.expl.size() == main.MW * main.MH and main.expl[ei] == 0:
			continue
		var tn: String = main.mon_types[main.e_type[i]]
		var info := A4.mon(tn)
		var e := _take("e%d" % i, info[0], info[1], info[2], info[3])
		if e.is_empty():
			continue
		var mvf: int = main.e_mv[i]
		if ep.distance_squared_to(main.ppos) < 90.0:
			e["look"] = main.ppos
		elif e.has("look"):
			e.erase("look")
		var ln := _lunge(i, mvf)
		var fl: float = 0.18 + 0.12 * sin(main.t_total * 2.2 + main.e_ph[i]) if info[2] else 0.0
		fl += float(main.hill.air.get(i, 0.0))
		_put(e, ep, v._yaw_world(main.e_face[i]), fl, mvf == 1, ln, dt, 1.22 if (main.e_el.size() > i and main.e_el[i] == 1) else 1.0)
		main.hill.pose(i, e, ter, dt)
		main.f5.show(i, e)
		_flash(e, i, main.e_hp[i], dt)
	# ボス
	if not main.boss.is_empty() and main.boss["alive"]:
		var bp: Vector2 = main.boss["p"]
		if bp.distance_to(main.ppos) < 26.0:
			var be := _take("b", boss_name(), 1.95, false, false)
			var dd: Vector2 = main.ppos - bp
			var bsw := 0.0
			if float(main.boss.get("tele", 0.0)) > 0.0:
				bsw = 1.0
			elif dd.length() < 3.4:
				bsw = 1.0 if fposmod(main.t_total, 1.7) < 0.3 else 0.0
			if not be.is_empty():
				be["rig"]["cast"] = float(main.boss.get("tele", 0.0)) > 0.0
				_put(be, bp, atan2(dd.x, dd.y), 0.0, dd.length() > 1.8 and dd.length() < 16.0, bsw, dt)
				_flash(be, -1, float(main.boss["hp"]), dt)
				lights.append([bp, Color(1.0, 0.22, 0.12), 2.6, 7.0, 2.6])
	# 仲間の従者
	for ai in main.allies.size():
		var a: Dictionary = main.allies[ai]
		var inf := A4.mon(String(a["type"]))
		if a.has("cl"):
			inf = ["hero_" + String(main.cls), 1.08, true, false]
		var ae := _take("a%d" % ai, inf[0], float(inf[1]) * float(a.get("sz", 1.0)), not a.has("solid"), inf[3])
		_put(ae, a["p"], v._yaw_world(float(a["face"])), 0.0, int(a["mv"]) == 1, 1.0 if (int(a["mv"]) == 2 or float(a["cd"]) > float(a["acd"]) - 0.25) else 0.0, dt)
	if OS.get_environment("ZOO") != "":
		var zi := 0
		for zn in OS.get_environment("ZOO").split(","):
			var inf := A4.mon(zn) if not zn.begins_with("boss") and not zn.begins_with("ev") else [zn, 1.0, false, false]
			var zp: Vector2 = main.ppos + Vector2(-1, 1) * (float(zi % 9) - 4.0) * 1.15 + Vector2(1, 1) * (float(zi / 9) - 1.0) * 1.6
			_put(_take("z%d" % zi, inf[0], inf[1], inf[2], inf[3], true), zp, PI * 0.25, 0.0, OS.get_environment("ZMOVE") == "1", 1.0 if OS.get_environment("ZATK") != "" and fposmod(main.t_total, 1.2) < 0.2 else 0.0, dt)
			lights.append([zp, Color(1.0, 0.85, 0.7), 1.0, 4.0, 2.4])
			zi += 1
	_npcs(dt)
	_events(dt)
	ter.sync(dt)
	fx3.sync(dt)
	# 使わなくなったもの：倒れた敵は、倒れる動きを見せてから溶けて消える
	for k in rigs.keys():
		var e: Dictionary = rigs[k]
		if int(e["used"]) == fr:
			continue
		var died := false
		if String(k).begins_with("e"):
			var i := int(String(k).substr(1))
			died = i < main.e_alive.size() and main.e_alive[i] == 0 and bool(e["init"])
			last_hp.erase(i)
		elif k == "b":
			died = not main.boss.is_empty() and not main.boss["alive"]
		if died and dying.size() < 26 and e["rig"]["root"].visible:
			var ap: AnimationPlayer = e["rig"]["anim"]
			if ap != null and ap.has_animation("death"):
				ap.speed_scale = 1.0
				ap.play("death", 0.08, 1.25)
			e["t"] = 0.0
			dying.append(e)
		else:
			_recycle(e["rig"])
		rigs.erase(k)
	for di in range(dying.size() - 1, -1, -1):
		var e: Dictionary = dying[di]
		e["t"] = float(e["t"]) + dt
		var t: float = e["t"]
		if t < 1.6:
			e["rig"]["anim"].advance(dt)
		e["rig"]["mat"].set_shader_parameter("hit", Color(0, 0, 0))
		if t > 5.0:
			e["rig"]["mat"].set_shader_parameter("melt", clampf((t - 5.0) / 1.4, 0.0, 1.0))
		if t > 6.4:
			_recycle(e["rig"])
			dying.remove_at(di)

## 攻撃の合図（敵が殴る・撃つ瞬間に1回だけ立つ）
func _lunge(i: int, mvf: int) -> float:
	if mvf != 2:
		return 0.0
	return 1.0 if main.e_cd[i] > main.e_acd[i] - 0.3 or main.e_aik[i] != 0 else 0.0

func _npcs(dt: float) -> void:
	if main.mode != "":
		return
	for o in main.vil_objs:
		if String(o["kind"]) != "npc":
			continue
		var cp: Vector2 = o["cur"]
		if cp.distance_to(main.ppos) > 24.0:
			continue
		var fd: Vector2 = o["fd"] if ter.stare <= 0.0 else main.ppos - cp      # 停電のあと、村人がいっせいにこちらを見る
		_put(_take("n%d" % int(o["i"]), "vil_%d" % int(o["i"]), 1.05, false, false), cp, atan2(fd.x, fd.y), 0.0, bool(o["walk"]) and ter.stare <= 0.0, 0.0, dt)
	if main.npcs.size() > 4 and Vector2(main.npcs[4]["p"]).distance_to(main.ppos) < 24.0:
		var se := _take("sm", "vil_smith", 1.08, false, false)
		var tp2: Vector2 = main.ppos - Vector2(main.npcs[4]["p"])
		var close := tp2.length() < 2.6
		_put(se, main.npcs[4]["p"], atan2(tp2.x, tp2.y) if close else PI * 0.5, 0.0, false, 1.0 if main.smith_t < 0.1 and not close else 0.0, dt)
	if main.npcs.size() > 1 and Vector2(main.npcs[1]["p"]).distance_to(main.ppos) < 24.0:
		var mp: Vector2 = main.npcs[1]["p"]
		var dm: Vector2 = main.ppos - mp
		_put(_take("nm", "vil_merchant", 1.05, false, false), mp, atan2(dm.x, dm.y), 0.0, false, 0.0, dt)

func _yaw_to(p: Vector2) -> float:
	var d: Vector2 = main.ppos - p
	return atan2(d.x, d.y)

func _events(dt: float) -> void:
	for i in main.specials.size():
		var sp: Dictionary = main.specials[i]
		if float(sp["hp"]) <= 0.0:
			continue
		var rush: bool = String(sp["state"]) == "rush"
		var e := _take("x%d" % i, String(sp.get("md", "ev_shadow")), float(sp.get("sc", 1.25)), false, false, true)
		if sp.has("md"):
			lights.append([sp["p"], Color(1.0, 0.2, 0.14), 1.6, 4.5, 1.4])
		_put(e, sp["p"], _yaw_to(sp["p"]), 0.05 + float(sp.get("y", 0.0)), rush, 1.0 if rush and Vector2(sp["p"]).distance_to(main.ppos) < 2.0 else 0.0, dt)
		if not e.is_empty():
			e["rig"]["mat"].set_shader_parameter("hit", Color(0.6, 0.6, 0.7) if float(sp["flash"]) > 0.0 else Color(0, 0, 0))
	for i in main.ills.size():
		var il: Dictionary = main.ills[i]
		var al := clampf(minf(float(il["t"]) / 0.8, (7.0 - float(il["t"])) / 1.2), 0.0, 1.0)
		_put(_take("i%d" % i, "ev_shadow", 1.2, false, false, true), il["p"], _yaw_to(il["p"]), 0.05, true, 0.0, dt, 1.0, 1.0 - al * 0.72)
	if main.ev4.has("girl"):
		var g: Dictionary = main.ev4["girl"]
		var st: int = g["st"]
		var yaw := _yaw_to(g["p"])
		_put(_take("girl", "ev_girl", 1.0, false, false, true), g["p"], yaw + (PI if st == 0 else 0.0), 0.0, false, 1.0 if st == 2 else 0.0, dt, 1.0 if st < 2 else 1.25)
	if main.ev5.has("anc"):
		var an: Dictionary = main.ev5["anc"]
		_put(_take("anc", "ev_ancestor", 1.7, true, false, true), an["p"], _yaw_to(an["p"]), 0.25 + 0.1 * sin(main.t_total * 2.0), false, 0.0, dt, 1.0, 1.0 - clampf(minf(float(an["t"]) / 0.8, (5.2 - float(an["t"])) / 1.2), 0.0, 1.0))
		lights.append([an["p"], Color(0.6, 0.4, 1.0), 2.4, 6.0, 1.8])
	if main.ev5.has("wander"):
		var wp: Vector2 = main.ev5["wander"]["p"]
		_put(_take("wan", "ev_wander", 1.12, false, false, true), wp, _yaw_to(wp), 0.0, false, 0.0, dt)
		lights.append([wp, Color(0.7, 0.82, 1.0), 1.6, 5.0, 2.0])
	if main.ev3.has("par"):
		var par: Dictionary = main.ev3["par"]
		var al := clampf(minf(float(par["t"]) / 1.5, (13.0 - float(par["t"])) / 1.5), 0.0, 1.0)
		var d: Vector2 = par["d"]
		for i in 12:
			var u := float(par["t"]) * 1.1 - float(i) * 1.4 - 2.0
			if u < -1.0 or u > 25.0:
				continue
			var p: Vector2 = Vector2(par["o"]) + d * u
			_put(_take("par%d" % i, "ev_lantern", 1.12, false, false), p, atan2(d.x, d.y), 0.0, true, 0.0, dt, 1.0, 1.0 - al)
			if i % 3 == 0:
				lights.append([p, Color(0.7, 1.0, 0.45), 1.6 * al, 4.5, 1.2])
	if main.ev3.has("hh") and float(main.ev3["hh"]["warn"]) <= 0.0:
		var hh: Dictionary = main.ev3["hh"]
		var d: Vector2 = hh["d"]
		_put(_take("hh", "ev_headless", 1.35, false, false, true), hh["p"], atan2(d.x, d.y), 0.0, true, 0.0, dt)
		lights.append([hh["p"], Color(1.0, 0.4, 0.15), 3.4, 7.0, 2.4])
	if float(main.ev3t["horse"]) > 0.0:
		var ld: Vector2 = main.last_dir
		_put(_take("ghorse", "ev_horse", 1.1, true, false, true), main.ppos - ld.normalized() * 1.2 + Vector2(-ld.y, ld.x).normalized() * 0.7, atan2(ld.x, ld.y), 0.0, main.moving, 0.0, dt, 1.0, 1.0 - minf(1.0, float(main.ev3t["horse"]) / 2.0))
