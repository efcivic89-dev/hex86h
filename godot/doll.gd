extends Node
## 装備画面の人物：今の装備を着た立体を、専用の小さな舞台で描く。画面を開いている間だけ動かす。
const Gear = preload("res://gear.gd")
const A4 = preload("res://art4.gd")
var main: Node
var sub: SubViewport
var rig := {}
var cls := ""
var t := 0.0
var want := 0          # 描く必要がある残りフレーム
var yaw := 0.45
var pv := {}            # 職業を選ぶ画面での見本 {"cls","sex","eq"}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sub = SubViewport.new()
	sub.size = Vector2i(480, 720)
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
	e.ambient_light_color = Color(0.55, 0.58, 0.70)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	sub.add_child(we)
	for l in [[Vector3(-38, 35, 0), Color(1.0, 0.88, 0.70), 2.1], [Vector3(-20, -70, 0), Color(0.50, 0.62, 1.0), 0.9], [Vector3(-25, 165, 0), Color(0.75, 0.82, 1.0), 1.3]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		sub.add_child(d)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = 2.3
	sub.add_child(c)
	c.position = Vector3(0, 1.70, 5.0)
	c.rotation_degrees = Vector3(-8.0, 0, 0)
	c.current = true

## 描く直前に毎フレーム呼ぶ
func tex() -> Texture2D:
	want = 3
	return sub.get_texture()

func _process(dt: float) -> void:
	if want <= 0:
		if sub.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	want -= 1
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var wc := String(pv.get("cls", main.cls))
	var weq: Dictionary = pv.get("eq", main.eq)
	Gear.sex = String(pv.get("sex", main.sex))
	if cls != Gear.sx(wc) or rig.is_empty():
		if not rig.is_empty():
			rig["root"].queue_free()
		cls = Gear.sx(wc)
		rig = Gear.rig(wc, 1.0)
		if rig.is_empty():
			return
		sub.add_child(rig["root"])
	Gear.dress(rig, wc, weq)
	Gear.sex = main.sex
	t += dt
	rig["root"].rotation.y = 0.15 + sin(t * 0.55) * 0.85
	A4.animate(rig, false, 0.0, dt, 0.0, false)
