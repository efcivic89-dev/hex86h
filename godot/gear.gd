extends RefCounted
## 装備の見た目：Blenderで1つずつ作った装備品を、体（hb_職業）の骨に着せる。
## 鎧・兜・手袋・靴・帯は同じ骨組みで作ってあるので、そのまま体と一緒に動く。武器と盾は手や腕の骨に持たせる。

const A4 = preload("res://art4.gd")
const Map = preload("res://gearmap.gd")
const ROBE := ["armor1", "armor3", "armor6", "armor11", "armor13", "armor14", "armor15", "armor21"]  # 裾まである服（職業のローブは脱ぐ）
const HAIR_OK := ["helm0", "helm3", "helm6", "helm7", "helm11", "helm14", "helm18"]     # 髪が見える兜
const HOODED := ["ninja", "assassin", "necromancer", "warlock"]
const GLOW := {"magic": Color(0.30, 0.42, 1.0), "rare": Color(1.0, 0.80, 0.25), "set": Color(0.25, 0.95, 0.35), "unique": Color(1.0, 0.50, 0.12), "elite": Color(1.0, 0.16, 0.10), "class": Color(0.15, 0.95, 0.85)}
static var _mats := {}
static var sex := ""
const SEX0 := {"healer": "f", "archer": "f"}
## 体のモデル名の後ろ（もとの性別と反対なら _x）
static func sx(cls: String) -> String:
	return cls + ("_x" if sex != "" and sex != String(SEX0.get(cls, "m")) and A4.has("hb_" + cls + "_x") else "")

static func id(it) -> String:
	if not (it is Dictionary) or (it.has("dur") and int(it["dur"]) <= 0):
		return ""         # 壊れた物は身につけない
	var a = Map.ID.get(String(it.get("base", "")))
	return a[0] if a != null else ""

## 絵の切り出し位置。無ければ大きさ0
static func ico(it: Dictionary) -> Rect2:
	var a = Map.ID.get(String(it.get("base", "")))
	if a == null:
		return Rect2()
	var k: int = a[1]
	return Rect2(float(k % Map.COLS) * Map.PX, float(k / Map.COLS) * Map.PX, Map.PX, Map.PX)

static func sig(cls: String, eq: Dictionary) -> String:
	var s := sx(cls)
	for k in ["weapon", "shield", "helm", "armor", "gloves", "belt", "boots"]:
		var it = eq.get(k)
		s += "|" + (id(it) + String(it.get("rar", "")) if it is Dictionary else "")
	return s

## 今の装備で使うモデル名（読み込み済みのまま残す物）
static func names(cls: String, eq: Dictionary) -> Array:
	var out := []
	for p in parts(cls, eq):
		out.append(p[0])
	return out

## [モデル名, 付け方, レア度]
static func parts(cls: String, eq: Dictionary) -> Array:
	var out := []
	var g := {}
	var rr := {}
	for k in ["weapon", "shield", "helm", "armor", "gloves", "belt", "boots"]:
		g[k] = id(eq.get(k))
		rr[k] = String(eq[k].get("rar", "")) if eq.get(k) is Dictionary else ""
	out.append(["hp_" + cls, "skin", ""])
	if not ROBE.has(g["armor"]):
		out.append(["hc_" + cls, "skin", ""])
	if g["helm"] == "" or (HAIR_OK.has(g["helm"]) and not HOODED.has(cls)):
		out.append(["hw_" + sx(cls), "skin", ""])
	for k in ["armor", "helm", "gloves", "belt", "boots"]:
		if g[k] != "":
			out.append(["g_" + g[k], "skin", rr[k]])
	var w: String = g["weapon"]
	if w != "":
		out.append(["g_" + w, "bow" if w.begins_with("bow") else ("xbow" if w.begins_with("xbow") else ("staff" if w.begins_with("staff") else ("fist" if w.begins_with("knuckle") else ("spear" if w.begins_with("spear") else "hand")))), rr["weapon"]])
	if w.begins_with("knuckle"):
		out.append(["g_" + w, "fistL", rr["weapon"]])
	var s: String = g["shield"]
	if s != "" and not (w.begins_with("bow") and not s.begins_with("quiver")):
		out.append(["g_" + s, "back" if s.begins_with("quiver") else ("orb" if s.begins_with("orb") or s.begins_with("shuri") or s.begins_with("charm") else "arm"), rr["shield"]])
	var ok := []
	for p in out:
		if A4.has(p[0]):
			ok.append(p)
	return ok

static func _mat(nm: String, rar: String) -> ShaderMaterial:
	if not GLOW.has(rar):
		return A4.mat(nm)
	var k := nm + rar
	if not _mats.has(k):
		if _mats.size() > 60:
			_mats.clear()
		var m: ShaderMaterial = A4.mat(nm).duplicate()
		m.set_shader_parameter("rimc", GLOW[rar])
		m.set_shader_parameter("rim", 1.1 if rar == "magic" or rar == "rare" else 1.7)
		_mats[k] = m
	return _mats[k]

# 骨の名前と、体の座標で見た持つ位置・向き
const AT := {
	"hand": ["hand_R", Vector3(-0.485, 0.883, 0.032), Vector3(1.22, 0.0, 0.0), 1.12],
	"staff": ["hand_R", Vector3(-0.485, 0.883, 0.032), Vector3(1.12, 0.0, 0.24), 1.08],
	"spear": ["hand_R", Vector3(-0.485, 0.883, 0.032), Vector3(1.40, 0.0, 0.10), 1.05],
	"fist": ["hand_R", Vector3(-0.490, 0.865, 0.030), Vector3(0.0, 0.0, PI), 0.95],
	"fistL": ["hand_L", Vector3(0.490, 0.865, 0.030), Vector3(PI, 0.0, 0.0), 0.95],
	"xbow": ["hand_R", Vector3(-0.485, 0.883, 0.032), Vector3(2.75, 0.0, 0.0), 1.10],
	"bow": ["hand_L", Vector3(0.485, 0.883, 0.032), Vector3(1.45, 0.0, 0.0), 1.10],
	"orb": ["hand_L", Vector3(0.485, 0.883, 0.032), Vector3(0.95, 0.0, 0.0), 1.10],
	"arm": ["fore_L", Vector3(0.515, 1.010, 0.075), Vector3(0.0, 0.85, 0.0), 1.08],
	"back": ["chest", Vector3(0.02, 1.31, -0.235), Vector3(0.0, 0.0, -0.46), 1.0],
}

static func _skel(n: Node) -> Skeleton3D:
	return n.find_children("*", "Skeleton3D", true, false)[0]

## 体を1体用意する
static func rig(cls: String, sc: float) -> Dictionary:
	var r: Dictionary = A4.rig("hb_" + sx(cls), sc)
	if r.is_empty():
		return r
	var ap: AnimationPlayer = r["anim"]
	for an in ["idle_s", "walk_s", "idle_k", "idle_p"]:
		if ap.has_animation(an):
			ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
	r["parts"] = []
	r["sig"] = ""
	return r

## 装備を着せかえる（変わったときだけ）
static func dress(r: Dictionary, cls: String, eq: Dictionary) -> void:
	var sg := sig(cls, eq)
	if r["sig"] == sg:
		return
	r["sig"] = sg
	for n in r["parts"]:
		n.queue_free()
	r["parts"] = []
	var sk := _skel(r["root"])
	r["sfx"] = ""
	var wt := ""
	if eq.get("weapon") is Dictionary:
		wt = String(eq["weapon"].get("t", ""))
	r["atkn"] = {"bow": "shoot", "xbow": "aim", "staff": "cast_s", "wand": "cast", "scepter": "attack", "katana": "iai", "spear": "thrust", "knuckle": "punch"}.get(wt, "attack")
	if wt == "" and ["mage", "healer", "necromancer", "warlock"].has(cls):
		r["atkn"] = "cast"
	if wt == "staff":
		r["sfx"] = "_s"
	elif wt == "spear":
		r["sfx"] = "_p"
	elif wt == "knuckle" or (wt == "" and cls == "karate"):
		r["sfx"] = "_k"
		r["atkn"] = "punch"
	r["cur"] = ""
	for p in parts(cls, eq):
		var src: PackedScene = A4.scene(p[0])
		var tmp: Node = src.instantiate()
		var ms: Array = tmp.find_children("*", "MeshInstance3D", true, false)
		if ms.is_empty():
			tmp.free()
			continue
		var o: MeshInstance3D = ms[0]
		var mi := MeshInstance3D.new()
		mi.mesh = o.mesh
		mi.material_override = _mat(p[0], p[2])
		mi.extra_cull_margin = 0.8
		mi.lod_bias = 32.0
		if p[1] == "skin":
			mi.skin = o.skin
			sk.add_child(mi)
			mi.skeleton = NodePath("..")
			r["parts"].append(mi)
		else:
			var a: Array = AT[p[1]]
			var b := BoneAttachment3D.new()
			sk.add_child(b)
			b.bone_name = a[0]
			var t := Transform3D(Basis.from_euler(a[2]).scaled(Vector3.ONE * float(a[3])), a[1])
			mi.transform = sk.get_bone_global_rest(sk.find_bone(a[0])).affine_inverse() * t
			b.add_child(mi)
			r["parts"].append(b)
		tmp.free()
