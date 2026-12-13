extends RefCounted
## 最高画質：Blenderで骨とアニメ（歩く・待つ・斬る・唱える・倒れる）まで作った人型3Dモデルを、
## 職業・村人ごとに装備と色を変えて使う。

const Props = preload("res://props3d.gd")
const ALL := ["pelvis", "torso", "belt", "chestplate", "pauldron_L", "pauldron_R", "neck", "head", "nose", "eye", "hair", "hat_helm", "hat_helm_visor", "hat_hood", "hat_wizard", "hat_wizard_brim",
	"hat_horn_L", "hat_horn_R", "cape", "robe", "w_grip", "w_guard", "w_sword", "w_staff", "w_staff_orb", "w_dagger", "w_axe_haft", "w_axe_head", "w_mace_haft", "w_mace_head", "w_shield", "w_bow"]

static func _find(n: Node, nm: String) -> Node:
	return n.find_child(nm, true, false)

## p: skin, cloth, armor, cape(Color or null), hair, orb, show(Array 表示する部品名)
static func build(p: Dictionary) -> Dictionary:
	var root := Node3D.new()
	var s: PackedScene = Props.scene("human")
	if s == null:
		return {}
	var inst: Node3D = s.instantiate()
	root.add_child(inst)
	var show: Array = p["show"]
	var cat_col := {
		"skin": p.get("skin", Color(0.82, 0.62, 0.5)), "tunic": p.get("cloth", Color(0.4, 0.3, 0.2)), "armor": p.get("armor", Color(0.55, 0.55, 0.6)),
		"leather": p.get("leather", Color(0.2, 0.13, 0.08)), "hair": p.get("hair", Color(0.2, 0.13, 0.08)), "eyeg": p.get("orb", Color(0.6, 0.8, 1.0)), "cloak": p.get("cape", Color(0.4, 0.1, 0.1))}
	_skin(inst, show, cat_col)
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if ap != null:
		for an in ["idle", "walk"]:
			if ap.has_animation(an):
				ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
		ap.play("idle")
	var sc: float = float(p.get("scale", 1.3))
	inst.scale = Vector3.ONE * sc
	return {"root": root, "glb": true, "anim": ap, "cur": "idle", "atk": 0.0, "cast": bool(p.get("cast", false)), "s": 1.0}

static func _skin(n: Node, show: Array, cat_col: Dictionary) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		var nm := String(mi.name)
		var base := nm.split("_")[0] if nm.begins_with("w_") == false else nm
		var vis: bool = ALL.has(nm) == false or show.has(nm)
		# 「eye」「nose」「head」などは常に表示
		if ["pelvis", "torso", "belt", "neck", "head", "nose", "eye"].has(nm) or nm.begins_with("upperarm") or nm.begins_with("elbow") or nm.begins_with("forearm") or nm.begins_with("handb") or nm.begins_with("thighm") or nm.begins_with("knee") or nm.begins_with("shinm") or nm.begins_with("boot"):
			vis = true
		mi.visible = vis
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				var sm: Material = mi.mesh.surface_get_material(i)
				var cat := "stone"
				if sm != null:
					cat = sm.resource_name.split(".")[0]
				if cat_col.has(cat):
					mi.set_surface_override_material(i, Props.mat_tint(cat, cat_col[cat]))
				else:
					mi.set_surface_override_material(i, Props.mat(cat))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in n.get_children():
		_skin(c, show, cat_col)

static func hero(cls: String, hcol: Color, trim: Color, cape: Color) -> Dictionary:
	var show: Array = []
	var p := {"cloth": hcol.darkened(0.45), "armor": hcol, "cape": cape, "hair": Color(0.2, 0.13, 0.08), "orb": Color(0.6, 0.8, 1.0)}
	match cls:
		"warrior":
			show = ["chestplate", "pauldron_L", "pauldron_R", "hat_helm", "hat_helm_visor", "cape", "w_grip", "w_guard", "w_sword", "w_shield"]
			p["cloth"] = Color(0.3, 0.12, 0.1)
		"mage":
			show = ["robe", "hat_wizard", "hat_wizard_brim", "cape", "w_staff", "w_staff_orb", "hair"]
			p["cloth"] = hcol.lightened(0.05)
			p["cape"] = Color(0.14, 0.08, 0.3)
			p["orb"] = Color(0.45, 0.7, 1.0)
			p["cast"] = true
		"healer":
			show = ["robe", "hat_hood", "w_mace_haft", "w_mace_head", "pauldron_L", "pauldron_R"]
			p["cloth"] = Color(0.9, 0.88, 0.78)
			p["cape"] = Color(0.92, 0.9, 0.8)
			p["armor"] = Color(0.85, 0.7, 0.3)
			p["cast"] = true
		"archer":
			show = ["hat_hood", "cape", "w_bow"]
			p["cloth"] = hcol.darkened(0.2)
			p["cape"] = cape.darkened(0.2)
		"assassin":
			show = ["hat_hood", "cape", "w_dagger"]
			p["cloth"] = Color(0.1, 0.1, 0.14)
			p["cape"] = Color(0.08, 0.06, 0.1)
		"necromancer":
			show = ["robe", "hat_hood", "hat_horn_L", "hat_horn_R", "w_staff", "w_staff_orb"]
			p["cloth"] = Color(0.1, 0.12, 0.1)
			p["cape"] = Color(0.07, 0.09, 0.07)
			p["orb"] = Color(0.45, 1.0, 0.55)
			p["cast"] = true
		"warlock":
			show = ["robe", "hat_hood", "hat_horn_L", "hat_horn_R", "cape", "w_staff", "w_staff_orb"]
			p["cloth"] = hcol.darkened(0.2)
			p["orb"] = Color(0.8, 0.2, 1.0)
			p["cast"] = true
		_:
			show = ["chestplate", "hat_helm", "w_sword", "w_grip", "w_guard"]
	p["show"] = show
	return build(p)

static func villager(id: int) -> Dictionary:
	var p := {"show": ["robe", "hair"], "cloth": Color(0.42, 0.3, 0.16), "hair": Color(0.25, 0.2, 0.15), "cape": Color(0.3, 0.2, 0.1)}
	match id:
		215:
			p["show"] = ["robe", "w_staff", "hair", "hat_hood"]
			p["orb"] = Color(1.0, 0.8, 0.4)
		216:
			p["show"] = ["robe", "hat_hood", "cape"]
			p["cloth"] = Color(0.18, 0.28, 0.42)
		217:
			p["show"] = ["chestplate", "hat_helm", "hat_helm_visor", "w_sword", "w_grip", "w_guard", "cape"]
			p["cloth"] = Color(0.3, 0.3, 0.35)
		218:
			p["show"] = ["hair", "w_mace_haft", "w_mace_head"]
			p["cloth"] = Color(0.35, 0.15, 0.1)
		_:
			p["show"] = ["robe", "hair", "hat_hood"]
			p["cloth"] = Color(0.25, 0.4, 0.3)
	return build(p)

## 状態に合わせてアニメを切り替える
static func animate(rig: Dictionary, mv: bool, sw: float, dt: float, spd: float = 3.0) -> void:
	var ap: AnimationPlayer = rig["anim"]
	if ap == null:
		return
	var want := "idle"
	if float(rig["atk"]) > 0.0:
		rig["atk"] = float(rig["atk"]) - dt
		want = "cast" if bool(rig["cast"]) else "attack"
	elif sw > 0.0:
		rig["atk"] = 0.45
		want = "cast" if bool(rig["cast"]) else "attack"
		ap.stop()
		ap.play(want, 0.05, 1.7)
		rig["cur"] = want
		return
	elif mv:
		want = "walk"
	if not rig.has("var"):
		rig["var"] = 0.85 + randf() * 0.3
	if rig["cur"] != want:
		rig["cur"] = want
		ap.play(want, 0.15, 1.0)
		if want == "walk" or want == "idle":
			ap.seek(randf() * ap.current_animation_length, true)
	if want == "walk":
		# 実際の移動の速さに合わせて足の回転を変える（個体ごとに少しずつ違う）
		ap.speed_scale = clampf(spd / 3.0, 0.5, 2.6) * float(rig["var"])
	elif want == "idle":
		ap.speed_scale = float(rig["var"])
