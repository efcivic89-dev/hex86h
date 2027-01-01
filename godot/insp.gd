extends Node
## 品物をじっくり見る：今えらんでいる装備を、本物の立体でゆっくり回して見せる。見ている間だけ描く。
const Gear = preload("res://gear.gd")
const A4 = preload("res://art4.gd")
const RC := {"normal": Color(0.75, 0.72, 0.66), "magic": Color(0.42, 0.55, 1.0), "rare": Color(1.0, 0.85, 0.35), "set": Color(0.35, 1.0, 0.45), "unique": Color(1.0, 0.60, 0.22), "elite": Color(1.0, 0.35, 0.30), "class": Color(0.85, 0.5, 1.0)}
var sub: SubViewport
var piv: Node3D
var back: OmniLight3D
var cam: Camera3D
var key := ""
var t := 0.0
var want := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sub = SubViewport.new()
	sub.size = Vector2i(420, 420)
	sub.own_world_3d = true
	sub.transparent_bg = true
	sub.msaa_3d = Viewport.MSAA_4X
	sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sub)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.60, 0.62, 0.72)
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	sub.add_child(we)
	for l in [[Vector3(-42, 32, 0), Color(1.0, 0.90, 0.74), 2.6], [Vector3(-12, -65, 0), Color(0.50, 0.64, 1.0), 1.2], [Vector3(-18, 168, 0), Color(0.85, 0.90, 1.0), 1.8]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		sub.add_child(d)
	back = OmniLight3D.new()
	back.omni_range = 6.0
	back.light_energy = 0.7
	back.position = Vector3(0.9, -0.5, 1.2)
	sub.add_child(back)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	sub.add_child(cam)
	cam.position = Vector3(0, 0, 5)
	cam.current = true
	piv = Node3D.new()
	sub.add_child(piv)

## その品の立体があるか
func has(it) -> bool:
	return it is Dictionary and Gear.Map.ID.has(String(it.get("base", ""))) and A4.has("g_" + String(Gear.Map.ID[String(it["base"])][0]))

func tex(it: Dictionary) -> Texture2D:
	var nm := "g_" + String(Gear.Map.ID[String(it["base"])][0])
	var rar := String(it.get("rar", "normal"))
	if key != nm + rar:
		key = nm + rar
		for c in piv.get_children():
			c.queue_free()
		var s: Node3D = A4.scene(nm).instantiate()
		piv.add_child(s)
		var ms: Array = []
		A4._meshes(s, ms)
		var bb := AABB()
		for i in ms.size():
			var mt: ShaderMaterial = Gear._mat(nm, rar).duplicate()
			mt.set_shader_parameter("rim", 0.35)
			ms[i].material_override = mt
			var b: AABB = ms[i].get_aabb()
			bb = b if i == 0 else bb.merge(b)
		var big := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
		s.position = -bb.get_center()
		cam.size = maxf(0.05, maxf(big, Vector2(bb.size.x, bb.size.z).length()) * 1.08)
		# 細長い武器は斜めに構える
		piv.rotation.z = -0.72 if bb.size.y > 2.2 * maxf(bb.size.x, bb.size.z) else 0.0
		if piv.rotation.z != 0.0:
			cam.size = bb.size.y * 0.80
		back.light_color = RC.get(rar, Color.WHITE)
		t = 0.0
	want = 3
	return sub.get_texture()

func _process(dt: float) -> void:
	if want <= 0:
		if sub.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	want -= 1
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	t += dt
	for s in piv.get_children():
		s.transform.basis = Basis(Vector3.UP, 0.5 + t * 0.9)
		if not s.has_meta("c"):
			s.set_meta("c", -s.position)
		s.position = -(s.transform.basis * Vector3(s.get_meta("c")))
