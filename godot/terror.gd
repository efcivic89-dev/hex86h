extends RefCounted
## 恐怖の舞台：屍（ときどき動く）・幻・鏡・村の消えかけた明かりと影・川を流れる骨。
## 見た目が中心で、最高画質(見下ろし3D)と完全3Dの両方で働く。stage4 が build() と sync() を呼ぶ。

const A4 = preload("res://art4.gd")
const Gear = preload("res://gear.gd")
const L_REAL := 1 << 18      # 画面にだけ映る（鏡に映らない）
const L_MIR := 1 << 19       # 鏡にだけ映る
var s                        # stage4
var m                        # main
var rg := RandomNumberGenerator.new()
var key := ""
var mob := false
var root: Node3D

func _init(st) -> void:
	s = st
	m = st.main
	mob = OS.has_feature("mobile")
	rg.randomize()

func fear() -> int:
	return int(m.gs.get("fear", 2))

func _at(nm: String, p: Vector2, pit: float = 1.0, gain: float = 0.0) -> void:
	if m.snd != null and p.distance_to(m.ppos) < 20.0:
		m.snd.play(nm, gain - p.distance_to(m.ppos), pit)

func _p(nm: String, db: float = 0.0, pit: float = 1.0) -> void:
	if m.snd != null:
		m.snd.play(nm, db, pit)

func _calm() -> bool:         # 演出を始めてよいか
	return not m.title_open and m.php > 0.0 and m.blackout_t <= 0.0

## 見ている向き（完全3Dはカメラ、見下ろしは主人公の向き）
func look() -> Vector2:
	if s.v.tp:
		return s.v.t3.fwd()
	var d: Vector2 = m.last_dir
	return d.normalized() if d.length() > 0.01 else Vector2(1, 0)

func _yaw(d: Vector2) -> float:
	return atan2(d.x, d.y)

func _pos3(p: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(p.x, y + m.terr.ground(p), p.y)

func _open(x: int, y: int) -> bool:
	return x > 1 and y > 1 and x < m.MW - 2 and y < m.MH - 2 and m.map[y * m.MW + x] == 1 and not m.terr.solid.has(y * m.MW + x)

# ================================================= 階の準備
func build(geo: Node3D) -> void:
	_drop()
	root = Node3D.new()
	geo.add_child(root)
	var k := "%d_%s_%d" % [m.floor_no, m.mode, hash(m.map)]
	if k != key:
		key = k
		rg.seed = hash(k)          # いっしょに遊ぶ人どうしで、同じ場所に置く
		cps.clear()
		mirs.clear()
		ph.clear()
		fl.clear()
		hands.clear()
		ph_t = 14.0
		if m.mode != "cow":
			_plan()
		rg.randomize()
	_place()
	_lamps()

func _drop() -> void:
	for k in live:
		_kill(live[k])
	live.clear()
	_job = {}
	_queue.clear()
	fmm.clear()
	shq.clear()
	_mir_off()
	mq.clear()

func _kill(r) -> void:
	if r != null and r is Dictionary and r.has("root") and is_instance_valid(r["root"]):
		r["root"].queue_free()

func sync(dt: float) -> void:
	if root == null or not is_instance_valid(root):
		return
	_bake(dt)
	_corpses(dt)
	_phantoms(dt)
	_mirrors(dt)
	_village(dt)
	_flow(dt)
	_ambient(dt)
	_sweep()

# ================================================= 骨の姿勢（Blender側と同じ、体の向きを基準にした回転）
const POSES := {
	"sit": [["hips", -0.24, 0.0, 0.0], ["spine", 0.22, 0.0, 0.06], ["chest", 0.22, 0.08, 0.0], ["neck", 0.42, 0.0, 0.0], ["head", 0.42, 0.26, 0.0], ["jaw", 0.35, 0.0, 0.0], ["thigh_L", -1.28, -0.24, 0.0], ["thigh_R", -1.74, 0.12, 0.0], ["shin_L", 0.06, 0.0, 0.0], ["shin_R", 0.98, 0.0, 0.0], ["arm_L", 0.10, -0.16, 0.0], ["arm_R", -0.35, 0.10, 0.0], ["fore_L", -0.25, 0.0, 0.0], ["fore_R", -0.35, 0.0, 0.0], ["foot_L", 0.2, 0.0, 0.0]],
	"prone": [["hips", 1.50, 0.0, 0.0], ["spine", -0.05, 0.05, 0.0], ["neck", -0.10, 0.0, 0.0], ["head", 0.0, 0.0, 1.0], ["arm_L", -2.70, -0.25, 0.0], ["arm_R", -0.30, 0.65, 0.0], ["fore_L", -0.25, 0.0, 0.0], ["fore_R", -0.10, 0.5, 0.0], ["thigh_L", 0.05, -0.30, 0.0], ["thigh_R", -0.10, 0.18, 0.0], ["shin_L", 0.12, 0.0, 0.0], ["foot_L", 0.9, 0.0, 0.0], ["foot_R", 0.9, 0.0, 0.0]],
	"kneel": [["hips", 0.42, 0.0, 0.0], ["spine", 0.62, 0.0, 0.0], ["chest", 0.48, 0.0, 0.05], ["neck", 0.45, 0.0, 0.0], ["head", 0.42, 0.2, 0.0], ["thigh_L", -0.55, -0.12, 0.0], ["thigh_R", -0.55, 0.12, 0.0], ["shin_L", 1.62, 0.0, 0.0], ["shin_R", 1.62, 0.0, 0.0], ["foot_L", 0.9, 0.0, 0.0], ["foot_R", 0.9, 0.0, 0.0], ["arm_L", -1.75, -0.2, 0.0], ["arm_R", -1.55, 0.15, 0.0], ["fore_L", -0.2, 0.0, 0.0], ["fore_R", -0.3, 0.0, 0.0]]}
const PH := {"sit": 0.12, "prone": 0.13, "kneel": 0.50}

func _sk(r: Dictionary) -> Skeleton3D:
	var l: Array = r["root"].find_children("*", "Skeleton3D", true, false)
	return l[0] if not l.is_empty() else null

func _turn(sk: Skeleton3D, bn: String, x: float, y: float, z: float) -> void:
	var b := sk.find_bone(bn)
	if b < 0:
		return
	var g := Basis(Vector3.UP, z) * Basis(Vector3.FORWARD, y) * Basis(Vector3.RIGHT, x)
	var rb := sk.get_bone_global_rest(b).basis.orthonormalized()
	sk.set_bone_pose_rotation(b, (sk.get_bone_rest(b).basis.orthonormalized() * (rb.inverse() * g * rb)).get_rotation_quaternion())

func _pose(r: Dictionary, nm: String) -> void:
	var ap: AnimationPlayer = r["anim"]
	if nm == "back":
		if ap != null and ap.has_animation("death"):
			ap.play("death")
			ap.seek(ap.get_animation("death").length - 0.01, true)
			ap.pause()
		return
	if ap != null:
		ap.stop(true)
	var sk := _sk(r)
	if sk == null:
		return
	sk.reset_bone_poses()
	for q in POSES[nm]:
		_turn(sk, q[0], q[1], q[2], q[3])
	var h := sk.find_bone("hips")
	if h >= 0:
		var o := sk.get_bone_global_rest(h).origin
		sk.set_bone_pose_position(h, sk.get_bone_rest(h).origin + (sk.get_bone_global_rest(h).basis * sk.get_bone_rest(h).basis.inverse()).inverse() * Vector3(0, float(PH[nm]) - o.y, 0))

# ================================================= 屍
const DEAD_V := ["vil_216", "vil_218", "vil_219", "vil_215", "vil_217", "hero_archer", "hero_healer", "hero_mage", "hero_warrior", "hero_assassin"]
const DEAD_M := ["zombie", "v_rotzombie", "v_graveman", "mummy", "skeleton", "v_drownedzombie"]
var cps: Array = []          # {p, yaw, md, pose, k(動き), st, t}
var baked := {}              # "モデル|姿勢" → [Mesh, Transform3D]
var _queue: Array = []
var _job := {}
var live := {}               # いま動いている屍 {番号: rig}
var bpool: MultiMeshInstance3D
var cvis := 0.0

func _plan() -> void:
	var out: bool = m.OUT_FLOORS.has(m.floor_no) and m.mode != "cave"
	var cells: Array = []
	var vr := Rect2(m.vrect).grow(3.0)
	for y in range(2, m.MH - 2):
		for x in range(2, m.MW - 2):
			if _open(x, y) and not vr.has_point(Vector2(x, y)):
				cells.append(Vector2i(x, y))
	if cells.is_empty():
		return
	var mv: Array = []
	var pool: Array = DEAD_V.duplicate()
	for q in 3:
		mv.append(pool.pop_at(rg.randi() % pool.size()))
	var mm: Array = DEAD_M.duplicate()
	if out:
		mm.erase("mummy")
	mm = [mm.pop_at(rg.randi() % mm.size()), mm.pop_at(rg.randi() % mm.size())]
	var n := clampi(int(cells.size() / 80.0), 8, 70)
	var taken: Array = []
	for o in m.wobjs:
		taken.append(o["p"])
	for o in m.terr.stairs:
		taken.append(o[0])
	taken.append(m.ppos)
	# 鏡（先に場所をとる）
	var want := 5 if m.mode == "" else 2
	for q in 900:
		if want <= 0:
			break
		var c: Vector2i = cells[rg.randi() % cells.size()]
		var i: int = c.y * m.MW + c.x
		if m.terr.cor.size() > i and m.terr.cor[i] != 0:
			continue
		var p := Vector2(c.x + 0.5, c.y + 0.5)
		var nn := Vector2.ZERO
		if m.map[i - m.MW] == 0 and m.map[i + m.MW] == 1 and m.map[i + 2 * m.MW] == 1:
			nn = Vector2(0, 1)
			p.y = c.y + 0.42
		elif m.map[i - 1] == 0 and m.map[i + 1] == 1 and m.map[i + 2] == 1:
			nn = Vector2(1, 0)
			p.x = c.x + 0.42
		elif q > 500 and out:
			nn = Vector2(1, 1).normalized()
		if nn == Vector2.ZERO or absf(m.terr.ground(p) - m.terr.ground(p + nn * 1.5)) > 0.15 or not _far(p, taken, 2.2):
			continue
		var ok := true
		for mi in mirs:
			ok = ok and Vector2(mi["p"]).distance_to(p) > 15.0
		if not ok:
			continue
		mirs.append(_mk_mir(p, nn))
		taken.append(p)
		want -= 1
	# 屍：壁ぎわに座る・うつぶせ・ひざまずく・あおむけ
	for q in n * 5:
		if cps.size() >= n:
			break
		var c: Vector2i = cells[rg.randi() % cells.size()]
		var p := Vector2(c.x + rg.randf_range(0.25, 0.75), c.y + rg.randf_range(0.25, 0.75))
		if not _far(p, taken, 1.7):
			continue
		var pose := ""
		var yaw := rg.randf() * TAU
		var dirs := [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]
		for d in dirs:
			if m.map[(c.y + d.y) * m.MW + c.x + d.x] == 0 and not out:
				pose = "sit"
				p = Vector2(c.x + 0.5, c.y + 0.5) + Vector2(d) * 0.18
				yaw = _yaw(-Vector2(d)) + rg.randf_range(-0.25, 0.25)
				break
		if pose == "" and rg.randf() < 0.35 and m.terr.near_liquid(p) > 2.0:
			continue
		if pose == "":
			pose = ["back", "prone", "back", "kneel", "prone"][rg.randi() % 5]
			if m.terr.ground(p + Vector2(0.8, 0)) != m.terr.ground(p - Vector2(0.8, 0)) or m.terr.ground(p + Vector2(0, 0.8)) != m.terr.ground(p - Vector2(0, 0.8)):
				pose = "kneel"
		var mon := rg.randf() < 0.42
		var md: String = mm[rg.randi() % 2] if mon else mv[rg.randi() % 3]
		var r := rg.randf()
		var kd := ""
		if mon and pose == "back" and r < 0.55:
			kd = "rise"
		elif pose != "back" and r < 0.30:
			kd = "look"
		elif r < 0.44:
			kd = "grab"
		elif r < 0.60:
			kd = "gone"
		cps.append({"p": p, "yaw": yaw, "md": md, "pose": pose, "k": kd, "st": 0, "t": 0.0})
		taken.append(p)
		# 布にくるまれた亡骸・ちぎれた腕・頭蓋が、そばに転がる
		if rg.randf() < 0.45:
			var x: String = ["shroud", "shroud", "arm1", "skull1", "arm1"][rg.randi() % 5]
			var p2 := p + Vector2.from_angle(rg.randf() * TAU) * rg.randf_range(1.0, 1.7)
			if _open(int(p2.x), int(p2.y)) and _far(p2, taken, 0.9) and absf(m.terr.ground(p2) - m.terr.ground(p)) < 0.05:
				cps.append({"p": p2, "yaw": rg.randf() * TAU, "md": x, "pose": "", "k": "", "st": 0, "t": 0.0})
				taken.append(p2)
	# 地面から突き出た手
	for q in int(n * 0.45) * 4:
		var c: Vector2i = cells[rg.randi() % cells.size()]
		var p := Vector2(c.x + 0.5, c.y + 0.5)
		if hands.size() > 24 or not _far(p, taken, 1.6) or absf(m.terr.ground(p + Vector2(0.4, 0.4)) - m.terr.ground(p - Vector2(0.4, 0.4))) > 0.05 or rg.randf() < 0.6:
			continue
		if not out and m.floor_no < 7:
			continue
		hands.append([p, rg.randf() * TAU, 0.0])
		taken.append(p)

func _far(p: Vector2, l: Array, r: float) -> bool:
	for q in l:
		if absf(q.x - p.x) < r and absf(q.y - p.y) < r:
			return false
	return true

var hands: Array = []
func _place() -> void:
	var need := {}
	for i in cps.size():
		var c: Dictionary = cps[i]
		if String(c["pose"]) == "":
			var n0: Node3D = A4.prop(c["md"])
			if n0 != null:
				root.add_child(n0)
				n0.position = _pos3(c["p"], 0.0)
				n0.rotation.y = c["yaw"]
				n0.visible = false
				c["n"] = n0
			continue
		var n := Node3D.new()
		root.add_child(n)
		n.position = _pos3(c["p"], 0.0)
		n.rotation.y = c["yaw"]
		n.visible = false
		c["n"] = n
		need["%s|%s" % [c["md"], c["pose"]]] = true
	# 川に浮かべる亡骸
	if m.terr.any and m.terr.liquid in [m.terr.WATER, m.terr.LAVA]:
		for c in cps:
			if String(c["pose"]) != "":
				need["%s|back" % c["md"]] = true
				flb = "%s|back" % c["md"]
				break
	var nms: Array = []
	for k in need:
		if baked.has(k):
			_apply(k)
		else:
			_queue.append(k)
			nms.append(String(k).split("|")[0])
	A4.preload_async(nms)
	# 血だまり
	var bl: Array = []
	for c in cps:
		if String(c["pose"]) != "" or String(c["md"]) == "arm1":
			bl.append(c)
	if bl.is_empty():
		return
	bpool = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	mm.mesh = pm
	mm.instance_count = bl.size()
	bpool.multimesh = mm
	s._blood()
	bpool.material_override = s.blood.material_override
	bpool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bpool.custom_aabb = AABB(Vector3(-20, -1, -20), Vector3(180, 6, 180))
	root.add_child(bpool)
	for i in bl.size():
		var c: Dictionary = bl[i]
		var z := 0.9 if String(c["pose"]) == "" else (1.7 + 0.5 * sin(float(i) * 7.0))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(i) * 2.4).scaled(Vector3(z, 1, z)), _pos3(c["p"], 0.017)))
		mm.set_instance_custom_data(i, Color(0.5 * float(i % 2), 0.5 * float((i / 2) % 2), 0.95, 0))

## 1体ずつ姿勢を固めて、動かない形にする（描画がとても軽くなる）
func _bake(_dt: float) -> void:
	if _job.is_empty():
		if _queue.is_empty():
			return
		var k: String = _queue[0]
		if not A4.ready(k.split("|")[0]):
			return
		_queue.pop_front()
		var r: Dictionary = A4.rig(k.split("|")[0], 1.08)
		if r.is_empty():
			return
		root.add_child(r["root"])
		r["root"].position = Vector3(0, -60, 0)
		_pose(r, k.split("|")[1])
		_job = {"k": k, "r": r, "n": 0}
		return
	_job["n"] = int(_job["n"]) + 1
	if int(_job["n"]) < 3:
		return
	var rt: Node3D = _job["r"]["root"]
	var ms: Array = []
	A4._meshes(rt, ms)
	if not ms.is_empty() and DisplayServer.get_name() != "headless":
		var mi: MeshInstance3D = ms[0]
		var me: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose()
		if me != null:
			baked[_job["k"]] = [me, rt.global_transform.affine_inverse() * mi.global_transform]
			_apply(_job["k"])
	rt.queue_free()
	_job = {}

func _body(k: String) -> MeshInstance3D:
	var b: Array = baked[k]
	var mi := MeshInstance3D.new()
	mi.mesh = b[0]
	mi.transform = b[1]
	mi.material_override = A4.mat(k.split("|")[0])
	return mi

func _apply(k: String) -> void:
	for c in cps:
		if c.get("n") != null and "%s|%s" % [c["md"], c["pose"]] == k and c["n"].get_child_count() == 0 and String(c["pose"]) != "":
			c["n"].add_child(_body(k))

func _corpses(dt: float) -> void:
	var pp: Vector2 = m.ppos
	cvis -= dt
	if cvis <= 0.0:
		cvis = 0.25
		for i in cps.size():
			var c: Dictionary = cps[i]
			var n = c.get("n")
			if n != null and is_instance_valid(n):
				n.visible = int(c["st"]) != 9 and not live.has(i) and s._vis(c["p"], 21.0)
	for i in cps.size():
		var c: Dictionary = cps[i]
		if String(c["k"]) == "" and not live.has(i):
			continue
		var p: Vector2 = c["p"]
		var d := p.distance_to(pp)
		if d > 14.0:
			if live.has(i):
				_kill(live[i])
				live.erase(i)
			if String(c["k"]) == "gone" and int(c["st"]) == 1:
				c["st"] = 9
			continue
		match String(c["k"]):
			"look":        # 首だけが、こちらを追ってくる
				if d < 6.5 and not live.has(i):
					_wake(i, c)
				if live.has(i):
					_gaze(live[i], c, d, dt)
			"grab":        # 通りかかると、びくんと動いて足首をつかむ
				if int(c["st"]) == 0 and d < 1.35 and _calm() and not m._in_village():
					c["st"] = 1
					c["t"] = 0.0
					_wake(i, c)
					_at("bone", p, 0.8, 5.0)
					_at("breath", p, 1.3, 6.0)
					m.p_slow = maxf(m.p_slow, 1.3)
					m.shake = maxf(m.shake, 0.18)
					m.say("死体の手が、足首をつかんだ", 2.0, "danger")
				if int(c["st"]) == 1 and live.has(i):
					c["t"] = float(c["t"]) + dt
					_jerk(live[i], maxf(0.0, 1.0 - float(c["t"]) / 1.4))
					if float(c["t"]) > 1.6:
						c["k"] = ""
			"gone":        # 目を離すと、消えている
				if int(c["st"]) == 0 and d < 6.0:
					c["st"] = 1
				elif int(c["st"]) == 1 and d > 3.5 and (look().dot((p - pp).normalized()) < -0.2 if s.v.tp else not s.v.on_screen(_pos3(p), 0.3)):
					c["st"] = 9
					c["t"] = 0.0
				elif int(c["st"]) == 9 and d < 3.2 and float(c["t"]) >= 0.0 and _calm():
					c["t"] = -1.0
					c["k"] = ""
					m.say("……ここに、死体があったはずだ", 3.0, "danger")
					_p("whisper", 0.0, 0.8)
					ph_t = minf(ph_t, 2.2)
			"rise":        # 近づくと、起き上がって襲ってくる
				if int(c["st"]) == 0 and d < 2.5 and _calm() and m.mode != "cow" and not m.is_guest():
					c["st"] = 1
					c["t"] = 0.0
					_wake(i, c)
					if live.has(i):
						var ap: AnimationPlayer = live[i]["anim"]
						if ap != null and ap.has_animation("death"):
							ap.play("death", -1, -1.15, true)
					_at("bone", p, 0.7, 6.0)
					_at("growl", p, 0.7, 6.0)
				if int(c["st"]) == 1:
					c["t"] = float(c["t"]) + dt
					if live.has(i) and live[i]["anim"] != null:
						live[i]["anim"].advance(dt)
					if float(c["t"]) > 1.0:
						c["st"] = 9
						c["k"] = ""
						if live.has(i):
							_kill(live[i])
							live.erase(i)
						var ei: int = m.spawn_enemy(c["md"], p, 1.2)
						if ei >= 0:
							m.e_name[ei] = "起き上がった屍"
							m.e_face[ei] = (pp - p).angle()
	for h in hands:
		var p: Vector2 = h[0]
		if not s._vis(p, 19.0):
			continue
		var d := p.distance_to(pp)
		var up := clampf((7.5 - d) / 2.5, 0.0, 1.0) * (0.0 if d < 1.25 else 1.0)
		if up > 0.0 and float(h[2]) <= 0.01:
			_at("squish", p, 1.2, 2.0)
		h[2] = move_toward(float(h[2]), up, dt * (6.0 if up < float(h[2]) else 0.8))
		if float(h[2]) <= 0.0:
			continue
		var t: float = m.t_total * 2.1 + p.x
		var n: Node3D = _o("Zh%d_%d" % [int(p.x), int(p.y)], "handup", p, -0.95 * (1.0 - float(h[2])), float(h[1]) + 0.35 * sin(t * 0.7), 1.0)
		n.rotation.x = 0.12 * sin(t)
		n.rotation.z = 0.10 * sin(t * 1.3)

func _wake(i: int, c: Dictionary) -> void:
	if not A4.ready(c["md"]):
		return
	var r: Dictionary = A4.rig(c["md"], 1.08)
	if r.is_empty():
		return
	root.add_child(r["root"])
	r["root"].position = _pos3(c["p"])
	r["root"].rotation.y = c["yaw"]
	_pose(r, c["pose"])
	live[i] = r
	if c.get("n") != null and is_instance_valid(c["n"]):
		c["n"].visible = false

func _gaze(r: Dictionary, c: Dictionary, d: float, dt: float) -> void:
	var sk := _sk(r)
	if sk == null or not POSES.has(c["pose"]):
		return
	var a := wrapf(_yaw(m.ppos - Vector2(c["p"])) - float(c["yaw"]), -PI, PI)
	var u := clampf((6.0 - d) / 2.0, 0.0, 1.0)
	c["gz"] = lerp_angle(float(c.get("gz", 0.0)), clampf(a, -1.5, 1.5) * u, 1.0 - exp(-2.2 * dt))
	c["gu"] = lerpf(float(c.get("gu", 0.0)), u, 1.0 - exp(-2.0 * dt))
	var g: float = c["gz"]
	var w: float = c["gu"]
	for q in POSES[c["pose"]]:
		if q[0] == "neck":
			_turn(sk, "neck", float(q[1]) * (1.0 - 1.3 * w), float(q[2]), float(q[3]) + g * 0.45)
		elif q[0] == "head":
			_turn(sk, "head", float(q[1]) * (1.0 - 1.3 * w), float(q[2]) * (1.0 - w), float(q[3]) * (1.0 - w) + g * 0.55)
	var near := clampf((2.6 - d) / 1.2, 0.0, 1.0)
	_turn(sk, "jaw", 0.15 + 0.75 * near, 0.0, 0.0)
	if near > 0.2 and int(c["st"]) == 0:
		c["st"] = 1
		_at("breath", c["p"], 0.8, 8.0)
		_at("bone", c["p"], 0.6, 2.0)

func _jerk(r: Dictionary, f: float) -> void:
	var sk := _sk(r)
	if sk == null:
		return
	for bn in ["arm_L", "arm_R", "fore_R", "head", "chest"]:
		var b := sk.find_bone(bn)
		if b >= 0:
			sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion.from_euler(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.22 * f))

# ================================================= 幻：歩かずにすべる・飛び飛びに近づく・目を合わせると消える
const PHM := ["ev_girl", "ev_onryo", "ev_wander", "ev_shadow", "x_longneck", "x_smile", "x_bridge", "banshee", "x_sewn", "ev_lantern"]
var ph: Array = []
var ph_t := 14.0
var ph_last := ""
var dimf := 1.0            # 幻が出ている間、明かりがちらつく

func _phantoms(dt: float) -> void:
	var pp: Vector2 = m.ppos
	var vil: bool = m._in_village()
	ph_t -= dt
	if ph_t <= 0.0:
		ph_t = [rg.randf_range(70, 110), rg.randf_range(32, 55), rg.randf_range(15, 30)][clampi(fear(), 0, 2)] * (1.5 if vil else 1.0)
		if _calm() and ph.is_empty() and m.mode != "cow":
			haunt("")
	var gl := 0.0
	for i in range(ph.size() - 1, -1, -1):
		var o: Dictionary = ph[i]
		o["t"] = float(o["t"]) + dt
		var t: float = o["t"]
		var p: Vector2 = o["p"]
		var d := p.distance_to(pp)
		var life: float = o["life"]
		var al := clampf(minf(t / 0.7, (life - t) / 0.8), 0.0, 1.0) * float(o.get("al", 1.0))
		var yaw := _yaw(pp - p)
		var mv := false
		var y := 0.0
		match String(o["k"]):
			"cross":
				p += Vector2(o["d"]) * dt * float(o["sp"])
				yaw = _yaw(o["d"])
				y = 0.10 + 0.06 * sin(t * 2.0)
			"scuttle":
				# 四つんばいで、床をこするように横切る。途中で止まってこちらを見る
				var stp := t > life * 0.42 and t < life * 0.62
				if not stp:
					p += Vector2(o["d"]) * dt * float(o["sp"])
					yaw = _yaw(o["d"])
				mv = not stp
				if fposmod(t, 0.22) < dt and not stp:
					_at("bone", p, 1.5, -2.0)
			"ledge":
				# 丘のふちの人影：近づかれるか時間がくると、いっせいに消える
				if not o.has("d0"):
					o["d0"] = d
				if t < life - 0.35 and (d < float(o["d0"]) * 0.62 or t > 5.2):
					for z in ph:
						if String(z["k"]) == "ledge":
							z["life"] = minf(float(z["life"]), float(z["t"]) + 0.3)
					_at("whisper", p, 0.8, 7.0)
					_at("bone", pp - look() * 2.0, 0.8, 4.0)
				y = 0.02
			"watch":
				if d < 4.0 and t < life - 0.5:
					o["life"] = t + 0.5
					_at("whisper", p, 1.2, 4.0)
				y = 0.05
			"stutter":
				# ぱっ、ぱっ、と近づいてくる（消えている間に動く）
				var w := fposmod(t, 0.9)
				al *= 1.0 if w < 0.52 else 0.0
				if int(t / 0.9) != int(o["n"]):
					o["n"] = int(t / 0.9)
					var q := p.lerp(pp, 0.42)
					p = q + Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))
					_at("knock", p, 0.6, 4.0)
					if p.distance_to(pp) < 1.6:
						_p("sting", -4.0)
						_p("breath", 4.0)
						m.shake = maxf(m.shake, 0.3)
						o["life"] = t + 0.25
						if rg.randf() < 0.35 and fear() == 2:
							m.hor.scare(["girl", "onryo"][rg.randi() % 2])
			"behind":
				var back := pp - look() * 1.7
				if not o.has("fix"):
					p = p.lerp(back, 1.0 - exp(-4.0 * dt))
					if look().dot((p - pp).normalized()) > 0.3:      # 振り向いた
						o["fix"] = true
						_p("sting", -5.0, 0.9)
						o["life"] = t + 0.55
				y = 0.04
			"double":
				# 自分とそっくりなものが、反対へ歩いていく
				p += Vector2(o["d"]) * dt * 2.0
				yaw = _yaw(o["d"]) + (PI if t > life - 1.2 else 0.0)
				mv = true
			"ring":
				al *= 1.0 if fposmod(t * 1.3 + float(o["n"]) * 0.13, 1.0) < 0.75 else 0.15
			"rise":
				y = -1.9 * clampf(1.0 - t / 1.6, 0.0, 1.0) - 2.0 * clampf(1.0 - (life - t) / 1.0, 0.0, 1.0)
				al = 1.0
		o["p"] = p
		if t >= life:
			ph.remove_at(i)
			continue
		gl = maxf(gl, al * clampf((13.0 - d) / 6.0, 0.0, 1.0))
		var e: Dictionary = s._take("ph%d" % int(o["id"]), o["md"], float(o.get("sc", 1.1)), bool(o.get("gh", true)), false, true)
		if not e.is_empty() and bool(o.get("gh", true)) and not e.has("glo"):
			e["glo"] = true
			var gm: ShaderMaterial = e["rig"]["mat"]
			gm.set_shader_parameter("glo", 3.4)
			gm.set_shader_parameter("al", 1.0)
			gm.set_shader_parameter("orbc", Color(0.72, 0.88, 1.0))
		if String(o["k"]) == "stutter" and not e.is_empty():
			e["vis"] = p           # すべらせず、瞬間に移す
		s._put(e, p, yaw, y, mv, 0.0, dt, 1.0, 1.0 - al)
	dimf = 1.0 if gl <= 0.0 else lerpf(1.0, 0.35 + 0.5 * absf(sin(m.t_total * 13.0) * sin(m.t_total * 7.3)), gl)

var _pid := 0
func _add(k: String, md: String, p: Vector2, life: float, ex: Dictionary = {}) -> Dictionary:
	_pid = (_pid + 1) % 1000
	var o := {"k": k, "md": md, "p": p, "t": 0.0, "life": life, "id": _pid, "n": 0, "gh": not md in ["ev_shadow", "ev_wander", "ev_lantern", "x_sewn"]}
	o.merge(ex, true)
	ph.append(o)
	return o

## 幻を1つ起こす（k が空なら選ぶ）
func haunt(k: String) -> void:
	var pp: Vector2 = m.ppos
	var lk := look()
	if not s.v.tp:
		# 見下ろしでは、ひらけた側に出す（壁の中や闇に出しても見えないので）
		var bs := -1
		for q in 8:
			var u := Vector2.from_angle(float(q) * PI / 4.0 + rg.randf() * 0.5)
			var n := 0
			for z in range(1, 8):
				var w := pp + u * float(z)
				if not m.walkable(w.x, w.y):
					break
				n += 2
				for e in [1.6, -1.6]:
					var w2 := w + u.orthogonal() * float(e)
					n += 1 if m.walkable(w2.x, w2.y) else 0
			if n > bs:
				bs = n
				lk = u
	var sd := Vector2(-lk.y, lk.x) * (1.0 if rg.randf() < 0.5 else -1.0)
	if k == "":
		var l := ["cross", "watch", "stutter", "behind", "scuttle", "double", "ring", "rise"]
		if m._in_village():
			l = ["cross", "watch", "behind", "double"]
		l.erase(ph_last)
		k = l[rg.randi() % l.size()]
	ph_last = k
	var md: String = PHM[rg.randi() % PHM.size()]
	A4.preload_async([md])
	match k:
		"cross":
			if md == "x_bridge":
				md = "ev_girl"
			_add(k, md, pp + lk * rg.randf_range(4.5, 7.0) + sd * 8.0, 6.0, {"d": -sd, "sp": 2.7})
			_p("eerie", -6.0)
		"scuttle":
			_add(k, "x_bridge", pp + lk * rg.randf_range(3.5, 5.5) + sd * 8.0, 3.4, {"d": -sd, "sp": 6.2, "gh": false})
		"watch":
			var q: Vector2 = pp + lk.rotated(rg.randf_range(-0.5, 0.5)) * rg.randf_range(6.5, 9.0)
			if not m.walkable(q.x, q.y):
				q = m.ev_near(6.0, 9.0)
			if q.x > 0.0:
				_add(k, md, q, 6.5)
				_at("sob" if rg.randf() < 0.5 else "whisper", q, 0.9, 4.0)
		"stutter":
			_add(k, md, pp + lk.rotated(rg.randf_range(-0.6, 0.6)) * 9.0, 6.0, {"al": 1.0})
			_p("drone", -4.0)
		"behind":
			_add(k, ["ev_girl", "ev_onryo", "x_smile", "x_longneck"][rg.randi() % 4], pp - lk * 3.0, 7.0)
			_p("breath", 2.0)
		"double":
			_add(k, "hero_" + String(m.cls), pp + lk * 4.0 + sd * 1.2, 4.5, {"d": lk, "sc": 1.08})
			m.say("……あれは、自分？", 2.5, "danger")
		"ring":
			var a0 := rg.randf() * TAU
			for q in 6:
				_add(k, ["ev_shadow", "ev_wander", "x_smile"][q % 3], pp + Vector2.from_angle(a0 + float(q) * TAU / 6.0) * 6.2, 3.6, {"n": q})
			_p("whisper", 3.0, 0.7)
		"rise":
			var q2: Vector2 = m.ev_near(3.0, 5.5)
			if q2.x > 0.0:
				_add(k, ["ev_onryo", "ev_girl", "x_drag"][rg.randi() % 3], q2, 5.0, {"gh": false})
				_at("squish", q2, 0.7, 4.0)

# ================================================= 鏡
const MIR_SH := "
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D refl : source_color, filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float on = 0.0;
uniform float crack = 0.0;
uniform float wob = 0.0;
uniform float fogk = 0.0;
float h(float n) { return fract(sin(n * 127.1) * 43758.5); }
void fragment() {
	vec2 u = vec2(1.0 - UV.x, UV.y);
	u += wob * vec2(sin(UV.y * 21.0 + TIME * 5.0), cos(UV.x * 17.0 + TIME * 4.0)) * 0.018;
	vec2 c = (UV - vec2(0.46, 0.34)) * vec2(1.0, 1.9);
	float a = atan(c.y, c.x) / 6.28318 * 13.0; float ia = floor(a); float r = length(c);
	float ln = 0.0;
	if (crack > 0.0) {
		float w = abs(fract(a) - 0.5 - 0.35 * (h(ia) - 0.5) - 0.12 * sin(r * 23.0 + ia));
		ln = smoothstep(0.030 / max(r * 4.0, 0.3), 0.0, w) * step(r, crack * 1.5);
		ln = max(ln, smoothstep(0.010, 0.0, abs(r - 0.16 - 0.05 * h(ia + 3.0))) * step(h(ia + 9.0), 0.7) * step(0.3, crack));
		u += (vec2(h(ia), h(ia + 5.0)) - 0.5) * 0.10 * crack;
	}
	float n = texture(noise, UV * vec2(0.7, 1.3)).r; float n2 = texture(noise, UV * vec2(2.3, 4.0) + 0.3).r;
	vec3 g = texture(refl, clamp(u, 0.002, 0.998)).rgb * vec3(1.18, 1.26, 1.24);
	vec3 off = mix(vec3(0.010, 0.013, 0.016), vec3(0.060, 0.075, 0.085), n * (1.0 - UV.y * 0.6));
	vec3 k = mix(off, g, on);
	float dust = smoothstep(0.52, 0.82, n) * 0.30 + smoothstep(0.62, 0.85, n2) * 0.16 + fogk * smoothstep(0.75, 0.2, length((UV - vec2(0.5, 0.42)) * vec2(1.4, 1.0))) * 0.75;
	k = mix(k, vec3(0.13, 0.14, 0.135), clamp(dust, 0.0, 0.9));
	vec2 e = min(UV, 1.0 - UV); float ed = smoothstep(0.0, 0.10, min(e.x, e.y * 1.6));
	k *= 0.35 + 0.65 * ed;
	k = mix(k, vec3(0.75, 0.82, 0.85) * (0.15 + 0.6 * on), ln * 0.8);
	ALBEDO = k;
}
"
const QC := 1.352            # 鏡面の中心の高さ
const QW := 1.02
const QH := 1.92
var mirs: Array = []         # {p, n, st, t, ...}
var mq := {}                 # 番号 → 鏡面
var msh: Shader
var sv: SubViewport
var scam: Camera3D
var act_m := -1
var dbl := {}                # 鏡の中だけの自分
var exs: Array = []          # 鏡の中だけの何か
var trail: Array = []        # 少し前の自分 [時刻, 位置, 向き, 歩き]
var hid := false
var fr := 0

func _mk_mir(p: Vector2, n: Vector2) -> Dictionary:
	return {"p": p, "n": n, "st": "norm", "t": 0.0, "crack": 0.0, "seen": 0, "broke": false, "hd": 0.0, "last": ""}

func _mir_off() -> void:
	if sv != null and is_instance_valid(sv):
		sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_kill(dbl)
	dbl = {}
	_ex_clear()
	act_m = -1
	if hid:
		_hide_real(false)

func _ex_clear() -> void:
	for e in exs:
		_kill(e["r"])
	exs.clear()

func _hide_real(on: bool) -> void:
	hid = on
	var e = s.rigs.get("p")
	if e != null and is_instance_valid(e["rig"]["root"]):
		for g in e["rig"]["root"].find_children("*", "GeometryInstance3D", true, false):
			g.layers = L_REAL if on else 1

func _layer(r: Dictionary) -> void:
	for g in r["root"].find_children("*", "GeometryInstance3D", true, false):
		g.layers = L_MIR
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _mirrors(dt: float) -> void:
	var best := -1
	var bd := 13.0
	for i in mirs.size():
		var o: Dictionary = mirs[i]
		var p: Vector2 = o["p"]
		if not s._vis(p):
			continue
		var n2: Vector2 = o["n"]
		var fn: Node3D = _o("Zm%d" % i, "mirror", p, 0.0, _yaw(n2))
		if not mq.has(i) or not is_instance_valid(mq[i]):
			if msh == null:
				msh = Shader.new()
				msh.code = MIR_SH
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(QW, QH)
			q.mesh = qm
			var mt := ShaderMaterial.new()
			mt.shader = msh
			mt.set_shader_parameter("noise", s.v.noise_tex)
			q.material_override = mt
			q.layers = L_REAL
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fn.add_child(q)
			q.position = Vector3(0, QC, -0.040)
			mq[i] = q
		s.lights.append([p + n2 * 0.9, Color(0.55, 0.72, 0.85), 1.1, 3.6, 1.7])
		var d := p.distance_to(m.ppos)
		if d < bd and s.v.on_screen(_pos3(p), 1.0) and _eye(o).dot3 > 0.12:
			bd = d
			best = i
	if best != act_m:
		_mir_off()
		if act_m < 0:
			act_m = best
		for i in mq:
			if is_instance_valid(mq[i]):
				mq[i].material_override.set_shader_parameter("on", 0.0)
	if act_m < 0:
		return
	_mir_live(mirs[act_m], dt)

## 目の位置を鏡の向こうへ折り返す。見下ろしのときは、映り込みが見やすい低い目線にする
func _eye(o: Dictionary) -> Dictionary:
	var c := _pos3(o["p"], QC)
	var n3 := Vector3(o["n"].x, 0, o["n"].y)
	c -= n3 * 0.040
	var e: Vector3 = s.v.cam3.global_position
	if not s.v.tp:
		# 主人公が鏡のまん中に映る向きから見たことにする
		var hd := Vector3(m.ppos.x - c.x, 0, m.ppos.y - c.z)
		var dn := hd.dot(n3)
		var h := Vector3(e.x - c.x, 0, e.z - c.z).normalized()
		if dn > 0.3:
			h = (n3 * dn * 2.0 - hd).normalized()
			h = (h + n3 * 0.25).normalized()
		e = c + h * 4.6 + Vector3(0, 0.75, 0)
	return {"c": c, "n": n3, "e": e, "dot3": (e - c).dot(n3)}

func _mir_live(o: Dictionary, dt: float) -> void:
	fr += 1
	if sv == null or not is_instance_valid(sv):
		sv = SubViewport.new()
		sv.size = Vector2i(170, 320) if mob else Vector2i(272, 512)
		sv.world_3d = s.v.sub.find_world_3d()
		sv.msaa_3d = Viewport.MSAA_DISABLED if mob else Viewport.MSAA_2X
		sv.positional_shadow_atlas_size = 0
		sv.mesh_lod_threshold = 4.0
		s.v.add_child(sv)
		scam = Camera3D.new()
		scam.cull_mask = 0xFFFFF & ~L_REAL
		sv.add_child(scam)
		scam.current = true
		s.v.cam3.cull_mask = 0xFFFFF & ~L_MIR
	var q: MeshInstance3D = mq.get(act_m)
	if q == null or not is_instance_valid(q):
		return
	var g := _eye(o)
	var n3: Vector3 = g["n"]
	var c3: Vector3 = g["c"]
	var e2: Vector3 = Vector3(g["e"]) - n3 * 2.0 * float(g["dot3"])
	var rt := Vector3.UP.cross(-n3)
	scam.global_transform = Transform3D(Basis(rt, Vector3.UP, -n3), e2)
	var nr: float = maxf(0.05, float(g["dot3"]))
	scam.set_frustum(QH, Vector2((c3 - e2).dot(rt), (c3 - e2).y), nr, nr + 17.0)
	var heavy: bool = mob or s.v.aq >= 2
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE if heavy and fr % 2 == 0 else (SubViewport.UPDATE_DISABLED if heavy else SubViewport.UPDATE_ALWAYS)
	var mt: ShaderMaterial = q.material_override
	if float(mt.get_shader_parameter("on") if mt.get_shader_parameter("on") != null else 0.0) == 0.0:
		mt.set_shader_parameter("refl", sv.get_texture())
	_mir_play(o, dt)
	mt.set_shader_parameter("on", 0.25 if bool(o["broke"]) else 1.0)
	mt.set_shader_parameter("crack", float(o["crack"]))
	mt.set_shader_parameter("wob", float(o.get("wob", 0.0)))
	mt.set_shader_parameter("fogk", float(o.get("fog", 0.0)))

const ODD := ["none", "behind", "late", "stare", "crowd", "other", "behind", "none"]
func _mir_play(o: Dictionary, dt: float) -> void:
	var pp: Vector2 = m.ppos
	var c: Vector2 = o["p"]
	var n: Vector2 = o["n"]
	var d := pp.distance_to(c)
	var st: String = o["st"]
	o["t"] = float(o["t"]) + dt
	var t: float = o["t"]
	var yw: float = s.v._yaw_screen(m.face)
	trail.append([m.t_total, pp, yw, m.moving])
	while trail.size() > 2 and float(trail[0][0]) < m.t_total - 1.5:
		trail.pop_front()
	var front := (pp - c).dot(n) > 0.1
	if d < 5.0 and front:
		o["hd"] = float(o["hd"]) + dt
	elif d > 7.0:
		o["hd"] = 0.0
		if st != "norm" and not bool(o["broke"]):
			_mir_set(o, "norm")
			st = "norm"
	# 次の異変を選ぶ
	if st == "norm" and not bool(o["broke"]) and float(o["hd"]) > [6.0, 2.6, 1.3][clampi(fear(), 0, 2)] + (0.0 if int(o["seen"]) < 1 else 3.0) and t > 1.0 and _calm():
		if fear() > 0 or rg.randf() < 0.4:
			var l := ODD.duplicate()
			while l.has(o["last"]):
				l.erase(o["last"])
			o["last"] = l[rg.randi() % l.size()]
			_mir_set(o, o["last"])
			st = o["last"]
			t = 0.0
		o["hd"] = 0.0
		o["seen"] = int(o["seen"]) + 1
	# 自分の映し方
	var fp: bool = s.v.tp and s.v.t3.fp()
	var show := false                 # 身代わりを出すか
	var dp := pp
	var dy := yw
	var dm: bool = m.moving
	var hide := st in ["none", "late", "stare", "other"]
	if st == "norm" or st == "behind" or st == "crowd":
		show = fp
	match st:
		"none":
			if t > 5.5:
				_mir_set(o, "norm")
				_p("knock", -4.0, 0.7)
		"late":                       # 映った自分が、一拍おくれて動く
			show = true
			for q in trail:
				dp = q[1]
				dy = q[2]
				dm = q[3]
				if float(q[0]) >= m.t_total - 1.1:
					break
			if t > 9.0:
				_mir_set(o, "norm")
		"stare":                      # 映った自分だけが、こちらを向いて歩いてくる
			show = true
			if not o.has("sp"):
				o["sp"] = pp
			var tg := c + n * 0.42
			dm = t > 1.4 and Vector2(o["sp"]).distance_to(tg) > 0.06
			if dm:
				o["sp"] = Vector2(o["sp"]).move_toward(tg, dt * 0.9)
			dp = o["sp"]
			dy = _yaw(-n)
			o["fog"] = clampf(float(o.get("fog", 0.0)) + (dt * 0.5 if not dm and t > 1.4 else 0.0), 0.0, 0.7)
			if t > 1.5 and not dm:
				o["bt"] = float(o.get("bt", 0.0)) + dt
				if float(o["bt"]) > 1.1:
					_burst(o)
		"behind":                     # うしろに、いないはずの誰か
			if t > 0.6 and exs.is_empty():
				_ex(["x_smile", "ev_onryo", "x_longneck", "ev_girl", "x_sewn", "ev_shadow"][rg.randi() % 6], pp + n * 3.0)
				_p("breath", 0.0, 0.8)
			for e in exs:
				var w: Vector2 = pp + (pp - c).normalized() * lerpf(2.6, 0.62, smoothstep(0.8, 4.2, t)) + n.orthogonal() * 0.38
				e["p"] = Vector2(e["p"]).lerp(w, 1.0 - exp(-5.0 * dt))
				e["yaw"] = _yaw(c - Vector2(e["p"]))
				e["mv"] = t < 4.2
			if t > 5.2:
				if rg.randf() < 0.30 and fear() > 0 and not m._in_village():
					_burst(o)
				else:
					_p("whisper", 5.0, 1.3)
					m.shake = maxf(m.shake, 0.12)
					_mir_set(o, "norm")
		"crowd":                      # 部屋いっぱいに、立っている
			if exs.is_empty():
				for q in 6:
					_ex(["ev_shadow", "ev_wander", "x_smile", "ev_girl", "ev_lantern", "ev_shadow"][q], c + n * rg.randf_range(2.0, 5.5) + n.orthogonal() * (float(q) - 2.5) * 0.75)
				_p("chant", -3.0, 0.8)
			for e in exs:
				e["yaw"] = _yaw(c - Vector2(e["p"]))
			if t > 4.5:
				_mir_set(o, "norm")
		"other":                      # 自分のかわりに、別のものが同じ動きをする
			if exs.is_empty():
				_ex(["x_smile", "ev_onryo", "x_gape", "zombie"][rg.randi() % 4], pp)
			for e in exs:
				e["p"] = pp
				e["yaw"] = yw
				e["mv"] = m.moving
			if t > 6.0:
				_mir_set(o, "norm")
				_p("giggle", 0.0, 0.8)
	if float(o.get("fog", 0.0)) > 0.0 and st != "stare":
		o["fog"] = maxf(0.0, float(o["fog"]) - dt * 0.4)
	o["wob"] = move_toward(float(o.get("wob", 0.0)), 1.0 if st in ["behind", "other"] and t < 0.7 else 0.0, dt * 3.0)
	if hide != hid or (hide and fr % 12 == 0):
		_hide_real(hide)
	if show:
		if dbl.is_empty():
			dbl = Gear.rig(String(m.cls), 1.12) if A4.has("hb_" + String(m.cls)) else A4.rig("hero_" + String(m.cls), 1.12)
			if not dbl.is_empty():
				s.root.add_child(dbl["root"])
				if A4.has("hb_" + String(m.cls)):
					Gear.sex = m.sex
					Gear.dress(dbl, String(m.cls), m.eq)
				_layer(dbl)
		if not dbl.is_empty():
			dbl["root"].visible = true
			dbl["root"].position = _pos3(dp)
			dbl["root"].rotation.y = lerp_angle(dbl["root"].rotation.y, dy, 1.0 - exp(-12.0 * dt))
			dbl["stride"] = 1.12
			A4.animate(dbl, dm, 0.0, dt, 3.6 if st != "stare" else 1.2, false)
	elif not dbl.is_empty():
		dbl["root"].visible = false
	for e in exs:
		var r: Dictionary = e["r"]
		r["root"].position = _pos3(e["p"])
		r["root"].rotation.y = lerp_angle(r["root"].rotation.y, float(e["yaw"]), 1.0 - exp(-8.0 * dt))
		r["stride"] = 1.1
		A4.animate(r, bool(e["mv"]), 0.0, dt, 2.0, false)

func _ex(md: String, p: Vector2) -> void:
	var r: Dictionary = A4.rig(md, 1.1)
	if r.is_empty():
		return
	s.root.add_child(r["root"])
	r["root"].position = _pos3(p)
	_layer(r)
	exs.append({"r": r, "p": p, "yaw": 0.0, "mv": false})

func _mir_set(o: Dictionary, st: String) -> void:
	o["st"] = st
	o["t"] = 0.0
	o.erase("sp")
	o.erase("bt")
	_ex_clear()
	if st == "none" and not o.has("said"):
		o["said"] = true
		m.say("……鏡に、自分が映っていない", 3.0, "danger")
	elif st == "stare":
		_p("eerie", -4.0, 0.8)

## 鏡が割れる。ときどき、中のものが出てくる
func _burst(o: Dictionary) -> void:
	_at("glass", o["p"], 0.9, 8.0)
	_at("bang", o["p"], 0.8, 6.0)
	m.shake = maxf(m.shake, 0.4)
	o["crack"] = 1.0
	o["broke"] = true
	_mir_set(o, "none")
	o["st"] = "norm"
	m.sparks(Vector2(o["p"]) + Vector2(o["n"]) * 0.4, Color(0.75, 0.85, 0.95), 22, 5.0)
	if not m._in_village() and not m.is_guest() and rg.randf() < 0.6:
		var i: int = m.spawn_enemy(["x_smile", "x_longneck"][rg.randi() % 2], Vector2(o["p"]) + Vector2(o["n"]) * 0.7, 1.4)
		if i >= 0:
			m.e_name[i] = "鏡から出たもの"
			m.e_face[i] = Vector2(o["n"]).angle()
			_at("shriek", o["p"], 0.8, 4.0)
			m.say("鏡の中から、出てきた――", 2.5, "danger")
	else:
		m.say("鏡が、ひとりでに割れた", 2.5, "danger")

# ================================================= 村：消えかけた明かりと、明かりの中だけに見える影
const SIL_SH := "
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
uniform float a = 0.0; uniform float kind = 0.0; uniform float sd = 0.0;
float cap(vec2 p, vec2 q, vec2 w, float r) { vec2 e = w - q; float t = clamp(dot(p - q, e) / dot(e, e), 0.0, 1.0); return length(p - q - e * t) - r; }
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 1.1, 1.0 - UV.y); float t = TIME * 1.3 + sd;
	p.x += 0.012 * sin(p.y * 30.0 + t * 3.0) + 0.03 * sin(t * 0.7) * p.y;
	float d = cap(p, vec2(-0.05, 0.0), vec2(-0.03, 0.40), 0.030); d = min(d, cap(p, vec2(0.06, 0.0), vec2(0.03, 0.40), 0.030));
	d = min(d, cap(p, vec2(0.0, 0.40), vec2(0.0, 0.66), 0.060)); d = min(d, length((p - vec2(0.02 * sin(t), 0.84)) * vec2(1.15, 0.9)) - 0.062); d = min(d, cap(p, vec2(0.0, 0.66), vec2(0.02 * sin(t), 0.82), 0.022));
	float k = 0.16 * sin(t * 1.7);
	vec2 h1 = kind < 0.5 ? vec2(-0.20, 0.24 + k * 0.3) : vec2(-0.30, 0.80 + k); vec2 h2 = kind < 0.5 ? vec2(0.21, 0.22 - k * 0.3) : vec2(0.28, 0.70 - k);
	d = min(d, cap(p, vec2(-0.05, 0.66), vec2(-0.15, 0.50 + 0.5 * k), 0.022)); d = min(d, cap(p, vec2(-0.15, 0.50 + 0.5 * k), h1, 0.014));
	d = min(d, cap(p, vec2(0.05, 0.66), vec2(0.15, 0.48 - 0.5 * k), 0.022)); d = min(d, cap(p, vec2(0.15, 0.48 - 0.5 * k), h2, 0.014));
	for (int i = 0; i < 4; i++) { float f = float(i) - 1.5; d = min(d, cap(p, h1, h1 + vec2(-0.02 + f * 0.018, (kind < 0.5 ? -0.08 : 0.08)), 0.005)); d = min(d, cap(p, h2, h2 + vec2(0.02 + f * 0.018, (kind < 0.5 ? -0.08 : 0.08)), 0.005)); }
	if (kind > 1.5) { d = min(d, length((p - vec2(0.14, 0.80 + 0.02 * sin(t * 2.0))) * vec2(1.15, 0.9)) - 0.055); d = min(d, cap(p, vec2(0.0, 0.64), vec2(0.13, 0.78), 0.022)); }
	float bl = 0.006 + 0.030 * p.y;
	ALBEDO = vec3(0.004, 0.003, 0.006); ALPHA = a * smoothstep(bl, -bl, d) * smoothstep(-0.02, 0.05, p.y) * (0.95 - 0.35 * p.y);
}
"
var lamps: Array = []         # 街灯 {p, on, t, f, st, fig, sil}
var bo_t := 45.0              # 次の停電まで
var bo := -1.0                # 停電の進み具合（<0 = なし）
var shq: Array = []
var shsh: Shader
var stare := 0.0              # 村人が、いっせいにこちらを見る

func _lamps() -> void:
	lamps.clear()
	if m.mode != "":
		return
	var i := 0
	for l in m.vil_lights:
		var lamp := false
		for o in m.vil_objs:
			if String(o["kind"]) == "lamp" and Vector2(o["p"]).distance_to(l[0]) < 0.05:
				lamp = true
		lamps.append({"p": l[0], "lamp": lamp, "bad": lamp and i % 3 != 0, "st": 0, "t": rg.randf_range(1.0, 8.0), "f": 1.0, "fig": "", "sil": -1})
		i += 1
	# 広場の鏡（2枚）
	if not mirs.any(func(o): return o.has("vil")):
		var c: Vector2 = m.village_c
		for w in [Vector2(-5.6, 3.4), Vector2(5.4, -3.6)]:
			for q in 40:
				var p: Vector2 = c + w + Vector2.from_angle(float(q) * 2.4) * float(q) * 0.09
				var ok: bool = m.walkable(p.x, p.y) and m.walkable(p.x + 1.0, p.y + 1.0) and m.walkable(p.x + 1.8, p.y + 1.8)
				for o in m.vil_objs:
					ok = ok and Vector2(o["p"]).distance_to(p) > 1.5
				for o in m.npcs:
					ok = ok and Vector2(o["p"]).distance_to(p) > 2.0
				for o in mirs:
					ok = ok and Vector2(o["p"]).distance_to(p) > 5.0
				if ok:
					var mo := _mk_mir(p, Vector2(1, 1).normalized())
					mo["vil"] = true
					mirs.append(mo)
					break

## 街灯の明るさ（view25 の灯りと、灯の模型の発光に使う）
func lamp_f(i: int) -> float:
	return float(lamps[i]["f"]) * dimf if i < lamps.size() else 1.0

func _village(dt: float) -> void:
	stare = maxf(0.0, stare - dt)
	if lamps.is_empty() or m.ppos.distance_to(m.village_c) > 30.0:
		return
	var pp: Vector2 = m.ppos
	var vil: bool = m._in_village()
	var tt: float = m.t_total
	var f := fear()
	# 停電：全部消えて、遠い順に1つずつ点く。点くたびに、灯の下に誰かがいる
	if vil and _calm() and f > 0:
		bo_t -= dt
		if bo_t <= 0.0 and bo < 0.0:
			bo = 0.0
			bo_t = rg.randf_range(50.0, 85.0) * (1.0 if f == 2 else 1.8)
			_p("zap", -10.0, 0.6)
			_p("drone", -2.0, 0.7)
			var od: Array = []
			for i in lamps.size():
				od.append([-Vector2(lamps[i]["p"]).distance_to(pp), i])
			od.sort_custom(func(a, b): return a[0] < b[0])
			for q in od.size():
				lamps[od[q][1]]["ord"] = q
				lamps[od[q][1]]["fig"] = ""
	elif not vil:
		bo = -1.0
	if bo >= 0.0:
		bo += dt
		if bo > 3.0 + 0.45 * float(lamps.size()) + 3.2:
			bo = -1.0
			stare = 0.0
			for l in lamps:
				l["fig"] = ""
	var si := 0
	for i in lamps.size():
		var l: Dictionary = lamps[i]
		var p: Vector2 = l["p"]
		var d := p.distance_to(pp)
		l["t"] = float(l["t"]) - dt
		var g := 0.94 + 0.06 * sin(tt * 9.0 + float(i) * 2.0)
		if bo >= 0.0:
			var a := bo - 2.4 - 0.45 * float(l.get("ord", 0))
			if a < 0.0:
				g = 0.5 * float(randf() < 0.5) if bo < 0.5 else 0.0
			elif a < 0.35:
				g = float(randf() < 0.6)
			if a >= 0.0 and not l.get("lit", false):
				l["lit"] = true
				_at("knock", p, 1.6, 2.0)
				stare = 6.0
				if bool(l["lamp"]) and d > 2.4:
					_fig(l, pp)
			if a < 0.0:
				l["lit"] = false
		elif bool(l["bad"]) and f > 0:
			match int(l["st"]):
				0:       # 点いている
					if float(l["t"]) <= 0.0:
						l["st"] = 1
						l["t"] = rg.randf_range(0.7, 1.8)
						if d < 7.0:
							_at("zap", p, 1.8, -16.0)
				1:       # またたく
					g = 1.0 if fposmod(sin(floor(tt * 17.0) * 12.9 + float(i)) * 437.5, 1.0) > 0.45 else 0.05
					if float(l["t"]) <= 0.0:
						l["st"] = 2
						l["t"] = rg.randf_range(1.0, 3.6)
						l["fig"] = ""
				2:       # 消えている
					g = 0.0
					if float(l["t"]) <= 0.0:
						l["st"] = 3
						l["t"] = 0.4
						if rg.randf() < (0.62 if f == 2 else 0.35) and d > 2.6 and d < 14.0:
							_fig(l, pp)
						l["sil"] = rg.randi() % 3 if rg.randf() < 0.6 else -1
				3:       # ぱちぱちと点く
					g = 1.0 if fposmod(sin(floor(tt * 21.0) * 7.7 + float(i)) * 137.5, 1.0) > 0.5 else 0.0
					if float(l["t"]) <= 0.0:
						l["st"] = 0
						l["t"] = rg.randf_range(2.2, 7.0)
			# 近づくと、灯が消える
			if String(l["fig"]) != "" and Vector2(l["fp"]).distance_to(pp) < 2.1:
				l["fig"] = ""
				l["st"] = 2
				l["t"] = 1.6
				_at("giggle", p, 0.8, 4.0)
		l["f"] = g
		if bool(l["lamp"]) and d < 26.0:
			_bulb(p, g)
		# 影の人：明かりが点いている間だけ見える
		if String(l["fig"]) != "" and d < 24.0 and g > 0.3:
			var e: Dictionary = s._take("lf%d" % i, l["fig"], 1.1, false, false, true)
			if not e.is_empty() and e["init"] and Vector2(e.get("vis", l["fp"])).distance_to(l["fp"]) > 0.3:
				e["vis"] = l["fp"]
			s._put(e, l["fp"], _yaw(pp - Vector2(l["fp"])), 0.0, false, 0.0, dt)
		# 持ち主のいない影が、地面にのびる
		if int(l["sil"]) >= 0 and g > 0.05 and d < 20.0 and bool(l["lamp"]) and si < 4:
			_sil(si, p, (pp - p).angle() + 0.9 * sin(float(i) * 3.0), int(l["sil"]), g * 0.85, float(i))
			si += 1
	for q in range(si, shq.size()):
		if is_instance_valid(shq[q]):
			shq[q].visible = false

func _fig(l: Dictionary, pp: Vector2) -> void:
	var p: Vector2 = l["p"]
	for q in 8:
		var w := p + Vector2.from_angle(rg.randf() * TAU) * rg.randf_range(0.9, 1.7)
		if m.walkable(w.x, w.y) and w.distance_to(pp) > 2.3:
			l["fp"] = w
			l["fig"] = ["ev_shadow", "x_smile", "ev_girl", "x_longneck", "ev_onryo", "ev_shadow", "x_sewn"][rg.randi() % 7]
			A4.preload_async([l["fig"]])
			return

var used := {}
func _o(k: String, nm: String, p: Vector2, y: float, yaw: float, sc: float = 1.0) -> Node3D:
	used[k] = true
	return s._obj(k, nm, p, y, yaw, sc)

func _sweep() -> void:
	for k in s.objs.keys():
		if String(k).begins_with("Z") and not used.has(k):
			if is_instance_valid(s.objs[k]):
				s.objs[k].free()
			s.objs.erase(k)
	used.clear()

func _bulb(p: Vector2, g: float) -> void:
	var k := "V20_%d_%d" % [int(p.x * 10.0), int(p.y * 10.0)]
	var n = s.objs.get(k)
	if n == null or not is_instance_valid(n):
		return
	if not n.has_meta("lm"):
		var mt: ShaderMaterial = A4.mat("lamp").duplicate()
		var ms: Array = []
		A4._meshes(n, ms)
		for mi in ms:
			mi.material_override = mt
		n.set_meta("lm", mt)
	n.get_meta("lm").set_shader_parameter("em", 0.10 + 3.4 * g)

func _sil(i: int, p: Vector2, a: float, kind: int, al: float, sd: float) -> void:
	while shq.size() <= i:
		if shsh == null:
			shsh = Shader.new()
			shsh.code = SIL_SH
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(3.4, 4.2)
		mi.mesh = pm
		var mt := ShaderMaterial.new()
		mt.shader = shsh
		mi.material_override = mt
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		shq.append(mi)
	var n: MeshInstance3D = shq[i]
	n.visible = true
	var d := Vector2.from_angle(a)
	n.position = _pos3(p + d * 2.5, 0.03)
	n.rotation.y = _yaw(-d)
	var mt2: ShaderMaterial = n.material_override
	mt2.set_shader_parameter("a", al)
	mt2.set_shader_parameter("kind", float(kind))
	mt2.set_shader_parameter("sd", sd * 7.0)

# ================================================= 川・溶岩・どぶを流れる骨と亡骸
const FLK := ["skull1", "boneh", "arm1", "ribs", "shroud"]
var fl: Array = []            # [種類, 位置, 向き, 回る速さ, 揺れ, 大きさ, 時間]
var fmm := {}
var flb := ""                 # 浮かべる亡骸
var fl_t := 0.0

func _liq_at(p: Vector2) -> bool:
	var i: int = m.terr.i_at(p.x, p.y)
	return i >= 0 and (m.terr.tt[i] == m.terr.WATER or m.terr.tt[i] == m.terr.LAVA or (m.terr.tt[i] == m.terr.BRIDGE and m.terr.flow.has(i)))

func _flow(dt: float) -> void:
	var tr = m.terr
	if not tr.any or m.mode != "" or not (tr.liquid == tr.WATER or tr.liquid == tr.LAVA):
		return
	var pp: Vector2 = m.ppos
	var lava: bool = tr.liquid == tr.LAVA
	var cap := 16 if mob else 30
	fl_t -= dt
	if fl_t <= 0.0:
		fl_t = 0.12
		for q in 10:
			if fl.size() >= cap:
				break
			var p: Vector2 = pp + Vector2.from_angle(rg.randf() * TAU) * rg.randf_range(1.5, 19.0)
			var i: int = tr.i_at(p.x, p.y)
			if i < 0 or not (tr.tt[i] == tr.WATER or tr.tt[i] == tr.LAVA) or not tr.flow.has(i):
				continue
			var mid: bool = _liq_at(p + Vector2(0.5, 0)) and _liq_at(p - Vector2(0.5, 0)) and _liq_at(p + Vector2(0, 0.5)) and _liq_at(p - Vector2(0, 0.5))
			var r := rg.randf()
			var k := 0 if r < 0.38 else (1 if r < 0.62 else (2 if r < 0.78 else (3 if r < 0.90 else 4)))
			if k >= 3 and not mid:
				k = 0
			if k == 4 and rg.randf() < 0.6 and flb != "" and baked.has(flb):
				k = 5
			fl.append([k, p, rg.randf() * TAU, rg.randf_range(-0.5, 0.5), rg.randf() * TAU, rg.randf_range(0.9, 1.25), 0.0])
	var sy: float = s.g4.surf_y()
	var cnt := {}
	for i in range(fl.size() - 1, -1, -1):
		var o: Array = fl[i]
		var p: Vector2 = o[1]
		o[6] = float(o[6]) + dt
		var f: Vector2 = tr.flow.get(tr.i_at(p.x, p.y), Vector2.ZERO)
		var np := p + f * dt * (0.28 if lava else 0.62)
		if not _liq_at(np + f * 0.25):
			# 岸に当たったら、流れにそって内側へすべる
			var sd := f.orthogonal()
			np = p + (sd if _liq_at(p + sd * 0.5) else -sd) * dt * 0.4
		if not _liq_at(np):
			np = p
		o[1] = np
		o[2] = float(o[2]) + float(o[3]) * dt * (0.4 if lava else 1.0)
		if np.distance_to(pp) > 23.0 or float(o[6]) > (26.0 if lava else 70.0):
			fl.remove_at(i)
			continue
		var k: int = o[0]
		if not fmm.has(k):
			fmm[k] = _fmesh(k, cap)
		if fmm[k] == null:
			continue
		var ci: int = tr.i_at(np.x, np.y)
		if not s.v.tp and m.expl.size() > ci and m.expl[ci] == 0:
			continue             # まだ見えていない所の川には、浮かべて見せない
		var c: int = cnt.get(k, 0)
		cnt[k] = c + 1
		var tt: float = m.t_total * 1.5 + float(o[4])
		var up := clampf(float(o[6]) / 1.5, 0.0, 1.0)
		if lava:
			up *= clampf((26.0 - float(o[6])) / 6.0, 0.0, 1.0)      # 溶岩では、やがて沈む
		var y: float = sy + [-0.05, -0.02, -0.01, -0.06, -0.10, -0.07][k] + 0.025 * sin(tt) - 0.4 * (1.0 - up)
		var b := Basis(Vector3.UP, float(o[2])) * Basis(Vector3.RIGHT, 0.14 * sin(tt * 0.8) + (-0.9 if k == 0 else 0.0)) * Basis(Vector3.FORWARD, 0.16 * sin(tt * 0.6 + 1.0))
		var mp: MultiMeshInstance3D = fmm[k]
		mp.multimesh.set_instance_transform(c, Transform3D(b.scaled(Vector3.ONE * float(o[5])), Vector3(np.x, y, np.y)) * mp.get_meta("tf"))
	for k in fmm:
		if fmm[k] != null and is_instance_valid(fmm[k]):
			fmm[k].multimesh.visible_instance_count = int(cnt.get(k, 0))

func _fmesh(k: int, n: int):
	var nm: String = FLK[k] if k < 5 else flb.split("|")[0]
	var me: Mesh = A4.mesh(nm) if k < 5 else baked[flb][0]
	if me == null:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = me
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mt: ShaderMaterial = A4.mat(nm).duplicate()
	if m.terr.liquid == m.terr.LAVA:
		mt.set_shader_parameter("hit", Color(0.34, 0.07, 0.01))      # 熱で赤く光る
		mt.set_shader_parameter("tintc", Color(0.55, 0.42, 0.36))
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-20, -4, -20), Vector3(180, 8, 180))
	mi.set_meta("tf", Transform3D(Basis.from_scale(Vector3.ONE * [1.0, 0.8, 1.0, 0.8, 1.0][k])) if k < 5 else baked[flb][1])
	root.add_child(mi)
	return mi

# ================================================= どこからか聞こえる音
var am_t := 9.0
func _ambient(dt: float) -> void:
	am_t -= dt
	if am_t > 0.0 or not _calm():
		return
	am_t = [rg.randf_range(28, 45), rg.randf_range(14, 26), rg.randf_range(7, 16)][clampi(fear(), 0, 2)]
	var l := [["whisper", 0.8], ["sob", 0.9], ["bone", 0.8], ["chain", 0.8], ["knock", 0.7], ["breath", 0.7], ["step_wet", 0.8], ["giggle", 0.7], ["door", 0.6], ["chant", 0.7]]
	var c: Array = l[rg.randi() % l.size()]
	_p(c[0], rg.randf_range(-11.0, -5.0), float(c[1]) * rg.randf_range(0.9, 1.15))
