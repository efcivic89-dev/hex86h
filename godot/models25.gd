extends RefCounted
## 最高画質モード用の3Dモデル（コードで組み立てる）。人型・獣・蜘蛛・蝙蝠・植物・幽霊の各型と、職業ごとの装備。
## 単位は「マス」。人型の身長は約1.75。

static var _mc := {}

const Chars3 = preload("res://chars3d.gd")
const MonVar = preload("res://monvar.gd")

static func mat(col: Color, metal: float = 0.0, rough: float = 0.75, emis: Color = Color(0, 0, 0), ee: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s|%.2f|%.2f" % [col.to_html(), metal, rough, emis.to_html(), ee, alpha]
	if _mc.has(key):
		return _mc[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	if ee > 0.0:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = ee
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = alpha
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mc[key] = m
	return m

static func _mi(par: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	par.add_child(mi)
	return mi

static func box(par: Node3D, sz: Vector3, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	return _mi(par, b, pos, m, rot)

static func sph(par: Node3D, r: float, pos: Vector3, m: Material, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 14
	s.rings = 8
	var mi := _mi(par, s, pos, m)
	mi.scale = sc
	return mi

static func cap(par: Node3D, r: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0 + 0.01)
	c.radial_segments = 10
	c.rings = 4
	return _mi(par, c, pos, m, rot)

static func cyl(par: Node3D, r0: float, r1: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, seg: int = 12) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return _mi(par, c, pos, m, rot)

static func pivot(par: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	par.add_child(n)
	return n

# ------------------------------------------------------------------ 人型

## p: skin, cloth, armor, trim, eye, robe, helm(0無 1兜 2頭巾 3角 4髑髏 5くちばし), wpn, shield, cape(Color or null), wings, bulk, scale, reach, glow
static func humanoid(p: Dictionary) -> Dictionary:
	var r3: Dictionary = Chars3.from_params(p)
	if not r3.is_empty():
		return r3
	var root := Node3D.new()
	var body := pivot(root, Vector3.ZERO)
	var b: float = float(p.get("bulk", 1.0))
	var skin: Color = p.get("skin", Color(0.8, 0.62, 0.5))
	var cloth: Color = p.get("cloth", Color(0.3, 0.25, 0.2))
	var armor: Color = p.get("armor", Color(0.5, 0.5, 0.55))
	var trim: Color = p.get("trim", Color(0.7, 0.55, 0.25))
	var eye: Color = p.get("eye", Color(0, 0, 0))
	var robe: bool = bool(p.get("robe", false))
	var metal: float = float(p.get("metal", 0.6))
	var ms := mat(skin, 0.0, 0.65)
	var mc := mat(cloth, 0.0, 0.9)
	var ma := mat(armor, metal, 0.38)
	var mt := mat(trim, 0.8, 0.35)
	var R := {}
	R["body"] = body
	# 脚
	for sd in [-1, 1]:
		var th := pivot(body, Vector3(0.1 * sd * b, 0.93, 0))
		cap(th, 0.078 * b, 0.5, Vector3(0, -0.24, 0), mc if robe else (ma if p.get("legarmor", false) else mc))
		var sh := pivot(th, Vector3(0, -0.47, 0))
		cap(sh, 0.065 * b, 0.46, Vector3(0, -0.22, 0), mc if robe else (ma if p.get("legarmor", false) else mc))
		box(sh, Vector3(0.1, 0.07, 0.2), Vector3(0, -0.46, 0.05), mat(Color(0.12, 0.09, 0.07), 0.1, 0.8))
		R["th%d" % sd] = th
		R["sh%d" % sd] = sh
		if robe:
			th.visible = false
	if robe:
		cyl(body, 0.2 * b, 0.36 * b, 0.95, Vector3(0, 0.5, 0), mc, Vector3.ZERO, 14)
		cyl(body, 0.205 * b, 0.215 * b, 0.07, Vector3(0, 0.93, 0), mt)
	# 胴
	var to := pivot(body, Vector3(0, 0.93, 0))
	R["torso"] = to
	box(to, Vector3(0.36 * b, 0.2, 0.22), Vector3(0, 0.02, 0), mc if not p.get("breast", true) else ma)
	var chest := box(to, Vector3(0.46 * b, 0.5, 0.27), Vector3(0, 0.3, 0), ma if p.get("breast", true) else mc)
	if p.get("breast", true):
		box(to, Vector3(0.1 * b, 0.42, 0.02), Vector3(0, 0.3, 0.145), mt)
		box(to, Vector3(0.38 * b, 0.05, 0.28), Vector3(0, 0.02, 0), mt)
	if not robe:
		pass
	# 肩当て
	for sd in [-1, 1]:
		var shl := sph(to, 0.13 * b, Vector3(0.28 * b * sd, 0.52, 0), ma, Vector3(1.0, 0.7, 1.0))
		if p.get("spikes", false):
			cyl(to, 0.0, 0.05, 0.22, Vector3(0.3 * b * sd, 0.68, 0), ma)
	# 首・頭
	var head := pivot(to, Vector3(0, 0.66, 0))
	R["head"] = head
	cyl(head, 0.05, 0.055, 0.1, Vector3(0, -0.02, 0), ms)
	sph(head, 0.125, Vector3(0, 0.12, 0), ms, Vector3(0.92, 1.0, 1.0))
	var helm: int = int(p.get("helm", 0))
	var hc: Color = p.get("hair", cloth.darkened(0.3))
	if helm == 1:
		var hm := sph(head, 0.15, Vector3(0, 0.15, 0), ma, Vector3(1.0, 0.95, 1.05))
		box(head, Vector3(0.03, 0.12, 0.02), Vector3(0, 0.12, 0.15), ma)
		box(head, Vector3(0.1, 0.02, 0.02), Vector3(0, 0.13, 0.15), mat(Color(0.02, 0.02, 0.02)))
		cyl(head, 0.0, 0.03, 0.14, Vector3(0, 0.34, 0), mat(p.get("plume", Color(0.7, 0.1, 0.1)), 0.0, 0.9))
	elif helm == 2:
		sph(head, 0.16, Vector3(0, 0.13, -0.02), mc, Vector3(1.0, 1.05, 1.1))
		cyl(head, 0.0, 0.11, 0.2, Vector3(0, 0.3, -0.07), mc, Vector3(-0.35, 0, 0))
		sph(head, 0.09, Vector3(0, 0.1, 0.07), mat(Color(0.02, 0.02, 0.03)), Vector3(1.0, 1.0, 0.6))
	elif helm == 3:
		sph(head, 0.14, Vector3(0, 0.17, -0.01), ma, Vector3(1, 0.7, 1))
		for sd in [-1, 1]:
			cyl(head, 0.0, 0.04, 0.3, Vector3(0.12 * sd, 0.28, 0), mat(Color(0.85, 0.8, 0.7), 0.0, 0.5), Vector3(0, 0, -0.5 * sd))
	elif helm == 4:
		sph(head, 0.13, Vector3(0, 0.13, 0), mat(Color(0.88, 0.85, 0.75), 0.0, 0.6))
		sph(head, 0.035, Vector3(-0.045, 0.14, 0.11), mat(Color(0.02, 0.02, 0.02)))
		sph(head, 0.035, Vector3(0.045, 0.14, 0.11), mat(Color(0.02, 0.02, 0.02)))
	elif helm == 5:
		sph(head, 0.14, Vector3(0, 0.17, -0.01), mc, Vector3(1.0, 0.8, 1))
		cyl(head, 0.0, 0.05, 0.28, Vector3(0, 0.1, 0.2), mat(Color(0.12, 0.1, 0.09), 0.0, 0.5), Vector3(1.45, 0, 0))
	else:
		sph(head, 0.128, Vector3(0, 0.15, -0.015), mat(hc, 0.0, 0.9), Vector3(1.0, 0.85, 1.0))
	if eye.get_luminance() > 0.01 or eye.r > 0.0:
		for sd in [-1, 1]:
			sph(head, 0.022, Vector3(0.045 * sd, 0.13, 0.115), mat(eye, 0.0, 0.3, eye, 3.0))
	# 腕
	for sd in [-1, 1]:
		var ar := pivot(to, Vector3(0.3 * b * sd, 0.5, 0))
		cap(ar, 0.058 * b, 0.34, Vector3(0, -0.15, 0), mc if p.get("sleeve", true) else ms)
		var fa := pivot(ar, Vector3(0, -0.31, 0))
		cap(fa, 0.052 * b, 0.32, Vector3(0, -0.14, 0), ma if p.get("armarmor", true) else mc)
		sph(fa, 0.06, Vector3(0, -0.31, 0), ms)
		R["ar%d" % sd] = ar
		R["fa%d" % sd] = fa
	# 武器・盾
	var w: String = String(p.get("wpn", "none"))
	var fa_r: Node3D = R["fa1"]
	var wn := pivot(fa_r, Vector3(0, -0.3, 0))
	R["wpn"] = wn
	var steel := mat(Color(0.78, 0.8, 0.85), 0.9, 0.22)
	var wood := mat(Color(0.32, 0.2, 0.1), 0.0, 0.8)
	match w:
		"sword":
			wn.rotation.x = -1.35
			box(wn, Vector3(0.06, 0.92, 0.018), Vector3(0, 0.55, 0), steel)
			box(wn, Vector3(0.26, 0.04, 0.05), Vector3(0, 0.08, 0), mt)
			cyl(wn, 0.025, 0.025, 0.2, Vector3(0, -0.05, 0), wood)
		"axe":
			wn.rotation.x = -1.2
			cyl(wn, 0.03, 0.03, 1.1, Vector3(0, 0.4, 0), wood)
			box(wn, Vector3(0.34, 0.3, 0.03), Vector3(0.14, 0.85, 0), steel)
		"dagger":
			wn.rotation.x = -1.3
			box(wn, Vector3(0.04, 0.36, 0.012), Vector3(0, 0.25, 0), steel)
			box(wn, Vector3(0.12, 0.03, 0.03), Vector3(0, 0.06, 0), mt)
		"staff":
			wn.rotation.x = -0.25
			cyl(wn, 0.028, 0.034, 1.7, Vector3(0, 0.55, 0), wood)
			var gc: Color = p.get("orb", Color(0.5, 0.7, 1.0))
			sph(wn, 0.09, Vector3(0, 1.45, 0), mat(gc, 0.0, 0.2, gc, 2.5))
			for k in 3:
				var a := float(k) / 3.0 * TAU
				cyl(wn, 0.0, 0.015, 0.18, Vector3(cos(a) * 0.1, 1.38, sin(a) * 0.1), mt, Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5))
		"bow":
			wn.rotation.x = -1.2
			var bm := mat(Color(0.35, 0.22, 0.1), 0.0, 0.6)
			cap(wn, 0.02, 1.0, Vector3(0, 0.3, 0), bm, Vector3(0.0, 0.0, 0.0))
			box(wn, Vector3(0.004, 1.0, 0.004), Vector3(0, 0.3, -0.12), mat(Color(0.9, 0.9, 0.8)))
		"spear":
			wn.rotation.x = -1.0
			cyl(wn, 0.025, 0.025, 1.9, Vector3(0, 0.5, 0), wood)
			cyl(wn, 0.0, 0.06, 0.3, Vector3(0, 1.55, 0), steel)
		"club":
			wn.rotation.x = -1.1
			cyl(wn, 0.09, 0.03, 0.9, Vector3(0, 0.4, 0), wood)
	if p.get("shield", false):
		var fl: Node3D = R["fa-1"]
		var sn := pivot(fl, Vector3(0, -0.2, 0.08))
		sn.rotation.y = 0.2
		box(sn, Vector3(0.05, 0.62, 0.46), Vector3(-0.08, 0, 0), ma)
		box(sn, Vector3(0.06, 0.5, 0.06), Vector3(-0.1, 0, 0), mt)
		box(sn, Vector3(0.06, 0.06, 0.36), Vector3(-0.1, 0.05, 0), mt)
	# マント
	var cp = p.get("cape", null)
	if cp != null:
		var cn := pivot(to, Vector3(0, 0.55, -0.15))
		R["cape"] = cn
		box(cn, Vector3(0.46 * b, 0.95, 0.025), Vector3(0, -0.46, -0.02), mat(cp, 0.0, 0.95), Vector3(0.05, 0, 0))
	# 翼
	if p.get("wings", false):
		var wc: Color = p.get("wingc", armor.darkened(0.2))
		for sd in [-1, 1]:
			var wg := pivot(to, Vector3(0.12 * sd, 0.45, -0.15))
			R["wg%d" % sd] = wg
			box(wg, Vector3(0.9, 0.04, 0.55), Vector3(0.45 * sd, 0.2, -0.1), mat(wc, 0.1, 0.7), Vector3(0, 0.25 * sd, -0.4 * sd))
	R["kind"] = "hum"
	R["reach"] = bool(p.get("reach", false))
	R["robe"] = robe
	R["staff"] = (w == "staff")
	R["bow"] = (w == "bow")
	root.scale = Vector3.ONE * float(p.get("scale", 1.0)) * 1.28
	return {"root": root, "r": R}

# ------------------------------------------------------------------ 獣

static func beast(p: Dictionary) -> Dictionary:
	var _g := Chars3.gen("beast", {"col": p.get("col", Color(0.35, 0.3, 0.28)), "acc": p.get("acc", Color(0.8, 0.8, 0.75)), "eye": p.get("eye", Color(1.0, 0.7, 0.2)), "horns": p.get("horns", false), "hump": p.get("hump", false), "scale": 0.8 * float(p.get("bigness", 1.0)) * float(p.get("scale", 1.0))})
	if not _g.is_empty():
		return _g
	var root := Node3D.new()
	var body := pivot(root, Vector3.ZERO)
	var col: Color = p.get("col", Color(0.35, 0.3, 0.28))
	var acc: Color = p.get("acc", Color(0.8, 0.8, 0.75))
	var eye: Color = p.get("eye", Color(1.0, 0.7, 0.2))
	var mb := mat(col, 0.0, 0.85)
	var ma := mat(acc, 0.0, 0.5)
	var R := {"body": body, "kind": "beast"}
	var big: float = float(p.get("bigness", 1.0))
	cap(body, 0.24 * big, 1.0 * big, Vector3(0, 0.62 * big, 0), mb, Vector3(PI * 0.5, 0, 0))
	var head := pivot(body, Vector3(0, 0.78 * big, 0.55 * big))
	R["head"] = head
	sph(head, 0.2 * big, Vector3.ZERO, mb, Vector3(1.0, 0.95, 1.15))
	cyl(head, 0.09 * big, 0.14 * big, 0.3 * big, Vector3(0, -0.05, 0.22 * big), mb, Vector3(PI * 0.5, 0, 0))
	for sd in [-1, 1]:
		sph(head, 0.03, Vector3(0.1 * sd * big, 0.07, 0.15 * big), mat(eye, 0, 0.3, eye, 3.0))
		cyl(head, 0.0, 0.07 * big, 0.2 * big, Vector3(0.12 * sd * big, 0.22 * big, -0.05), mb, Vector3(0, 0, -0.3 * sd))
	if p.get("horns", false):
		for sd in [-1, 1]:
			cyl(head, 0.0, 0.05, 0.38, Vector3(0.18 * sd * big, 0.22 * big, 0.0), ma, Vector3(0, 0, -1.0 * sd))
	if p.get("hump", false):
		sph(body, 0.28 * big, Vector3(0, 0.95 * big, 0.25 * big), mb)
	var tl := pivot(body, Vector3(0, 0.7 * big, -0.5 * big))
	R["tail"] = tl
	cyl(tl, 0.02, 0.06, 0.55 * big, Vector3(0, -0.05, -0.2), mb, Vector3(-1.1, 0, 0))
	var k := 0
	for sd in [-1, 1]:
		for fz in [-1, 1]:
			var lg := pivot(body, Vector3(0.16 * sd * big, 0.58 * big, 0.3 * fz * big))
			cap(lg, 0.06 * big, 0.62 * big, Vector3(0, -0.28 * big, 0), mb)
			R["lg%d" % k] = lg
			k += 1
	root.scale = Vector3.ONE * float(p.get("scale", 1.0))
	return {"root": root, "r": R}

# ------------------------------------------------------------------ 蜘蛛・蠍・這う者

static func spider(p: Dictionary) -> Dictionary:
	var _g := Chars3.gen("spider", {"col": p.get("col", Color(0.15, 0.15, 0.12)), "acc": p.get("acc", Color(0.5, 0.9, 0.2)), "eye": Color(1, 0.1, 0.1), "scale": float(p.get("scale", 1.0))})
	if not _g.is_empty():
		return _g
	var root := Node3D.new()
	var body := pivot(root, Vector3.ZERO)
	var col: Color = p.get("col", Color(0.15, 0.15, 0.12))
	var acc: Color = p.get("acc", Color(0.5, 0.9, 0.2))
	var mb := mat(col, 0.1, 0.55)
	var R := {"body": body, "kind": "spider"}
	sph(body, 0.3, Vector3(0, 0.38, -0.2), mb, Vector3(1.0, 0.85, 1.35))
	sph(body, 0.19, Vector3(0, 0.36, 0.22), mb)
	for sd in [-1, 1]:
		for ey in 2:
			sph(body, 0.03, Vector3(0.06 * sd, 0.42 + 0.05 * ey, 0.37), mat(Color(1, 0.1, 0.1), 0, 0.3, Color(1, 0.1, 0.1), 3.0))
	sph(body, 0.12, Vector3(0, 0.5, -0.45), mat(acc, 0.0, 0.4, acc, 0.8))
	for sd in [-1, 1]:
		for k in 4:
			var lg := pivot(body, Vector3(0.14 * sd, 0.38, 0.15 - 0.12 * k))
			lg.rotation.y = (-0.6 + 0.4 * k) * sd * 0.5
			cap(lg, 0.025, 0.55, Vector3(0.28 * sd, 0.12, 0), mb, Vector3(0, 0, 1.0 * sd))
			var sh := pivot(lg, Vector3(0.52 * sd, 0.28, 0))
			cap(sh, 0.02, 0.5, Vector3(0.1 * sd, -0.2, 0), mb, Vector3(0, 0, -0.45 * sd))
			R["lg%d_%d" % [sd, k]] = lg
	root.scale = Vector3.ONE * float(p.get("scale", 1.0))
	return {"root": root, "r": R}

static func scorpion(p: Dictionary) -> Dictionary:
	var _g := Chars3.gen("scorpion", {"col": p.get("col", Color(0.5, 0.35, 0.15)), "acc": Color(0.6, 0.9, 0.2), "eye": Color(1, 0.2, 0.1), "scale": float(p.get("scale", 1.0)) * 1.1})
	if not _g.is_empty():
		return _g
	var root := Node3D.new()
	var body := pivot(root, Vector3.ZERO)
	var col: Color = p.get("col", Color(0.55, 0.4, 0.18))
	var mb := mat(col, 0.2, 0.5)
	var R := {"body": body, "kind": "scorp"}
	sph(body, 0.26, Vector3(0, 0.25, 0), mb, Vector3(1.0, 0.55, 1.4))
	sph(body, 0.16, Vector3(0, 0.25, 0.38), mb)
	var tl := pivot(body, Vector3(0, 0.25, -0.35))
	R["tail"] = tl
	for i in 4:
		sph(tl, 0.09 - 0.01 * i, Vector3(0, 0.12 * i + 0.05, -0.2 - 0.1 * sin(float(i) * 0.9) * 1.0 + 0.1 * i), mb)
	cyl(tl, 0.0, 0.04, 0.2, Vector3(0, 0.62, 0.08), mat(Color(0.8, 0.1, 0.05), 0.2, 0.4, Color(0.8, 0.1, 0.05), 1.0), Vector3(2.2, 0, 0))
	for sd in [-1, 1]:
		var cl := pivot(body, Vector3(0.18 * sd, 0.25, 0.42))
		R["cl%d" % sd] = cl
		cap(cl, 0.04, 0.4, Vector3(0.1 * sd, 0, 0.18), mb, Vector3(1.4, 0, 0.5 * sd))
		box(cl, Vector3(0.14, 0.06, 0.2), Vector3(0.18 * sd, 0, 0.4), mb)
		for k in 3:
			var lg := pivot(body, Vector3(0.18 * sd, 0.2, 0.1 - 0.15 * k))
			cap(lg, 0.02, 0.4, Vector3(0.18 * sd, -0.05, 0), mb, Vector3(0, 0, 1.0 * sd))
			R["lg%d_%d" % [sd, k]] = lg
	root.scale = Vector3.ONE * float(p.get("scale", 1.0))
	return {"root": root, "r": R}

# ------------------------------------------------------------------ 蝙蝠・幽霊・植物・塊

static func bat(p: Dictionary) -> Dictionary:
	var _g := Chars3.gen("bat", {"col": p.get("col", Color(0.2, 0.12, 0.18)), "eye": Color(1, 0.2, 0.2), "scale": float(p.get("scale", 1.0)) * 0.9})
	if not _g.is_empty():
		return _g
	var root := Node3D.new()
	var body := pivot(root, Vector3(0, 1.2, 0))
	var col: Color = p.get("col", Color(0.2, 0.12, 0.18))
	var mb := mat(col, 0.0, 0.7)
	var R := {"body": body, "kind": "bat"}
	sph(body, 0.16, Vector3.ZERO, mb, Vector3(0.9, 0.9, 1.2))
	sph(body, 0.11, Vector3(0, 0.05, 0.18), mb)
	for sd in [-1, 1]:
		cyl(body, 0.0, 0.03, 0.12, Vector3(0.05 * sd, 0.17, 0.2), mb)
		sph(body, 0.02, Vector3(0.045 * sd, 0.08, 0.28), mat(Color(1, 0.2, 0.2), 0, 0.3, Color(1, 0.2, 0.2), 3.0))
		var wg := pivot(body, Vector3(0.1 * sd, 0.05, 0))
		R["wg%d" % sd] = wg
		box(wg, Vector3(0.7, 0.015, 0.4), Vector3(0.36 * sd, 0, -0.05), mat(col.lightened(0.1), 0.0, 0.8, Color(0.1, 0.0, 0.05), 0.3), Vector3(0, 0.3 * sd, 0))
		cap(wg, 0.012, 0.7, Vector3(0.36 * sd, 0.01, 0.12), mb, Vector3(0, 0, PI * 0.5))
	root.scale = Vector3.ONE * float(p.get("scale", 1.0))
	return {"root": root, "r": R}

static func ghost(p: Dictionary) -> Dictionary:
	var _g := Chars3.gen("ghost", {"col": p.get("col", Color(0.65, 0.85, 1.0)), "alpha": float(p.get("alpha", 0.55)), "eye": Color(0.9, 1, 1), "scale": float(p.get("scale", 1.0)) * 1.05})
	if not _g.is_empty():
		return _g
	var root := Node3D.new()
	var body := pivot(root, Vector3(0, 0.25, 0))
	var col: Color = p.get("col", Color(0.65, 0.85, 1.0))
	var al: float = float(p.get("alpha", 0.55))
	var mg := mat(col, 0.0, 0.4, col, 0.9, al)
	var R := {"body": body, "kind": "ghost"}
	cyl(body, 0.12, 0.45, 1.2, Vector3(0, 0.75, 0), mg, Vector3.ZERO, 16)
	sph(body, 0.17, Vector3(0, 1.45, 0), mat(col.lightened(0.2), 0.0, 0.4, col, 1.2, al + 0.15))
	for sd in [-1, 1]:
		sph(body, 0.035, Vector3(0.06 * sd, 1.48, 0.14), mat(Color(0.02, 0.02, 0.05), 0.0, 0.5))
		var ar := pivot(body, Vector3(0.2 * sd, 1.25, 0))
		R["ar%d" % sd] = ar
		cyl(ar, 0.05, 0.015, 0.7, Vector3(0.1 * sd, -0.2, 0.15), mg, Vector3(-0.9, 0, 0.35 * sd))
	for k in 4:
		var a := float(k) / 4.0 * TAU
		cyl(body, 0.06, 0.0, 0.5, Vector3(cos(a) * 0.33, 0.1, sin(a) * 0.33), mg)
	root.scale = Vector3.ONE * float(p.get("scale", 1.0))
	return {"root": root, "r": R}

static func plant(p: Dictionary) -> Dictionary:
	var _g := Chars3.gen("plant", {"col": p.get("col", Color(0.18, 0.42, 0.14)), "acc": p.get("acc", Color(0.65, 0.12, 0.3)), "eye": Color(1, 0.9, 0.2), "scale": float(p.get("scale", 1.0)) * 1.2})
	if not _g.is_empty():
		return _g
	var root := Node3D.new()
	var body := pivot(root, Vector3.ZERO)
	var col: Color = p.get("col", Color(0.2, 0.45, 0.15))
	var fl: Color = p.get("acc", Color(0.7, 0.15, 0.3))
	var R := {"body": body, "kind": "plant"}
	cyl(body, 0.05, 0.09, 0.7, Vector3(0, 0.35, 0), mat(col, 0, 0.8), Vector3(0.1, 0, 0))
	var hd := pivot(body, Vector3(0, 0.75, 0.05))
	R["head"] = hd
	sph(hd, 0.3, Vector3.ZERO, mat(fl, 0.0, 0.55), Vector3(1.0, 0.9, 1.0))
	sph(hd, 0.2, Vector3(0, -0.02, 0.17), mat(Color(0.1, 0.0, 0.03), 0.0, 0.5))
	for k in 10:
		var a := float(k) / 10.0 * TAU
		cyl(hd, 0.0, 0.03, 0.14, Vector3(cos(a) * 0.17, sin(a) * 0.17 - 0.02, 0.2), mat(Color(0.95, 0.92, 0.8), 0.0, 0.4), Vector3(PI * 0.5 + 0.0, 0, 0))
	for sd in [-1, 1]:
		cyl(body, 0.0, 0.14, 0.45, Vector3(0.22 * sd, 0.2, 0), mat(col.darkened(0.1)), Vector3(0, 0, -1.1 * sd))
	root.scale = Vector3.ONE * float(p.get("scale", 1.0))
	return {"root": root, "r": R}

static func blob(p: Dictionary) -> Dictionary:
	var _g := Chars3.gen("blob", {"col": p.get("col", Color(0.55, 0.62, 0.2)), "alpha": 0.8, "acc": Color(0.9, 0.9, 0.4), "eye": Color(1, 1, 0.8), "scale": float(p.get("scale", 1.0)) * 1.2})
	if not _g.is_empty():
		return _g
	var root := Node3D.new()
	var body := pivot(root, Vector3.ZERO)
	var col: Color = p.get("col", Color(0.5, 0.6, 0.2))
	var R := {"body": body, "kind": "blob"}
	sph(body, 0.5, Vector3(0, 0.4, 0), mat(col, 0.0, 0.25, col, 0.3, 0.85), Vector3(1.0, 0.8, 1.0))
	for k in 5:
		var a := float(k) * 1.3
		sph(body, 0.1, Vector3(cos(a) * 0.25, 0.4 + 0.12 * sin(a * 2.0), sin(a) * 0.25), mat(col.lightened(0.3), 0.0, 0.2, col, 0.6, 0.9))
	sph(body, 0.05, Vector3(-0.12, 0.55, 0.38), mat(Color(0.05, 0.05, 0.05)))
	sph(body, 0.05, Vector3(0.12, 0.55, 0.38), mat(Color(0.05, 0.05, 0.05)))
	root.scale = Vector3.ONE * float(p.get("scale", 1.0))
	return {"root": root, "r": R}

# ------------------------------------------------------------------ アニメーション

## ph: 歩きの位相(ラジアン) mv: 動いているか sw: 攻撃の進み(1→0, 0=なし) t: 時刻
static func pose(rig: Dictionary, ph: float, mv: bool, sw: float, t: float, off: float = 0.0) -> void:
	var R: Dictionary = rig["r"]
	var kind: String = R["kind"]
	var body: Node3D = R["body"]
	var w := t + off
	match kind:
		"hum":
			var to: Node3D = R["torso"]
			var head: Node3D = R["head"]
			var k := 1.0 if mv else 0.0
			for sd in [-1, 1]:
				var th: Node3D = R["th%d" % sd]
				var sh: Node3D = R["sh%d" % sd]
				var ar: Node3D = R["ar%d" % sd]
				var fa: Node3D = R["fa%d" % sd]
				var s: float = sin(ph) * float(sd)
				var c: float = cos(ph) * float(sd)
				th.rotation.x = -s * 0.7 * k
				sh.rotation.x = maxf(0.0, c) * 0.95 * k + 0.0
				ar.rotation.x = s * 0.55 * k + sin(w * 1.7 + float(sd)) * 0.03
				fa.rotation.x = -0.25 - 0.15 * k - 0.04 * sin(w * 2.0 + float(sd))
				ar.rotation.z = 0.06 * float(sd)
			body.position.y = absf(sin(ph)) * 0.055 * k
			to.rotation.x = 0.09 * k
			to.rotation.y = sin(ph) * 0.12 * k
			to.scale.y = 1.0 + 0.012 * sin(w * 1.8) * (1.0 - k)
			head.rotation.y = sin(w * 0.6) * 0.15 * (1.0 - k)
			if bool(R["reach"]):
				for sd in [-1, 1]:
					var ar2: Node3D = R["ar%d" % sd]
					ar2.rotation.x = -1.35 + sin(w * 3.0 + float(sd)) * 0.08
					var fa2: Node3D = R["fa%d" % sd]
					fa2.rotation.x = -0.2
			if R.has("cape"):
				var cn: Node3D = R["cape"]
				cn.rotation.x = 0.1 + 0.25 * k + 0.05 * sin(w * 2.0)
			if R.has("wg1"):
				var f := sin(w * 1.6) * 0.2
				(R["wg1"] as Node3D).rotation.z = f
				(R["wg-1"] as Node3D).rotation.z = -f
			if sw > 0.0:
				var a: float = sin((1.0 - sw) * PI)
				if bool(R["staff"]) or bool(R["bow"]):
					for sd in [-1, 1]:
						var ar3: Node3D = R["ar%d" % sd]
						ar3.rotation.x = -1.7 * a
					to.rotation.x = -0.1 * a
				else:
					var ar4: Node3D = R["ar1"]
					ar4.rotation.x = -0.5 - 2.0 * a
					(R["fa1"] as Node3D).rotation.x = -0.4 - 0.6 * a
					to.rotation.y = -0.7 * a
					to.rotation.x = 0.18 * a
		"beast":
			var k2 := 1.0 if mv else 0.0
			for i in 4:
				var lg: Node3D = R["lg%d" % i]
				var sg: float = 1.0 if (i == 0 or i == 3) else -1.0
				lg.rotation.x = sin(ph) * 0.8 * sg * k2
			body.position.y = absf(sin(ph)) * 0.05 * k2
			(R["tail"] as Node3D).rotation.y = sin(w * 5.0) * 0.5
			var hd: Node3D = R["head"]
			hd.rotation.x = 0.0 if sw <= 0.0 else 0.6 * sin((1.0 - sw) * PI)
			if sw > 0.0:
				body.position.z = 0.3 * sin((1.0 - sw) * PI)
			else:
				body.position.z = 0.0
		"spider":
			var k3 := 1.0 if mv else 0.2
			for sd in [-1, 1]:
				for i in 4:
					var lg2: Node3D = R["lg%d_%d" % [sd, i]]
					lg2.rotation.z = sin(ph * 1.3 + float(i) * 1.6 + float(sd)) * 0.25 * k3
			body.position.y = sin(w * 3.0) * 0.015
			if sw > 0.0:
				body.rotation.x = -0.4 * sin((1.0 - sw) * PI)
			else:
				body.rotation.x = 0.0
		"scorp":
			var k4 := 1.0 if mv else 0.25
			for sd in [-1, 1]:
				for i in 3:
					(R["lg%d_%d" % [sd, i]] as Node3D).rotation.z = sin(ph * 1.2 + float(i) * 1.5 + float(sd)) * 0.25 * k4
				(R["cl%d" % sd] as Node3D).rotation.y = sin(w * 2.0 + float(sd)) * 0.15
			(R["tail"] as Node3D).rotation.x = (-0.3 if sw <= 0.0 else -0.3 - 1.2 * sin((1.0 - sw) * PI)) + sin(w * 2.0) * 0.05
		"bat":
			var f2 := sin(w * 14.0) * 0.8
			(R["wg1"] as Node3D).rotation.z = f2
			(R["wg-1"] as Node3D).rotation.z = -f2
			body.position.y = 1.2 + sin(w * 3.0) * 0.12
		"ghost":
			body.position.y = 0.25 + 0.15 * sin(w * 2.0) + 0.0
			body.rotation.z = sin(w * 1.3) * 0.05
			for sd in [-1, 1]:
				(R["ar%d" % sd] as Node3D).rotation.z = sin(w * 2.2 + float(sd)) * 0.2
			if sw > 0.0:
				for sd in [-1, 1]:
					(R["ar%d" % sd] as Node3D).rotation.x = -1.2 * sin((1.0 - sw) * PI)
		"plant":
			var hd2: Node3D = R["head"]
			hd2.rotation.z = sin(w * 1.6) * 0.15
			hd2.rotation.x = sin(w * 2.1) * 0.1 + (0.5 * sin((1.0 - sw) * PI) if sw > 0.0 else 0.0)
		"blob":
			var q := sin(w * 2.4)
			body.scale = Vector3(1.0 + 0.06 * q, 1.0 - 0.08 * q, 1.0 + 0.06 * q)

# ------------------------------------------------------------------ 種類ごとの設定

static func _hue(name: String, s: float, v: float) -> Color:
	var h := float(absi(name.hash()) % 1000) / 1000.0
	return Color.from_hsv(h, s, v)

## 職業（主人公・傭兵）
static func hero(cls: String, hcol: Color, trim: Color, cape: Color) -> Dictionary:
	var p := {"skin": Color(0.85, 0.66, 0.54), "cloth": hcol.darkened(0.45), "armor": hcol, "trim": trim, "cape": cape, "metal": 0.7}
	match cls:
		"warrior":
			p.merge({"helm": 1, "wpn": "sword", "shield": true, "legarmor": true, "spikes": true, "bulk": 1.15, "plume": cape})
		"mage":
			p.merge({"robe": true, "helm": 2, "wpn": "staff", "orb": Color(0.45, 0.7, 1.0), "breast": false, "armarmor": false, "cloth": hcol.darkened(0.1), "cape": null, "skin": Color(0.85, 0.7, 0.6)})
		"healer":
			p.merge({"robe": true, "helm": 0, "wpn": "staff", "orb": Color(1.0, 0.95, 0.6), "breast": false, "armarmor": false, "cloth": Color(0.93, 0.92, 0.85), "cape": null, "hair": Color(0.85, 0.7, 0.35)})
		"archer":
			p.merge({"helm": 2, "wpn": "bow", "breast": false, "armarmor": false, "cloth": hcol.darkened(0.2), "cape": cape.darkened(0.2), "armor": hcol.darkened(0.3), "metal": 0.2})
		"assassin":
			p.merge({"helm": 2, "wpn": "dagger", "breast": false, "armarmor": false, "cloth": Color(0.12, 0.12, 0.16), "armor": Color(0.2, 0.2, 0.25), "cape": Color(0.1, 0.08, 0.12), "eye": Color(0.9, 0.1, 0.1), "metal": 0.3, "bulk": 0.9})
		"necromancer":
			p.merge({"robe": true, "helm": 4, "wpn": "staff", "orb": Color(0.45, 1.0, 0.55), "breast": false, "armarmor": false, "cloth": Color(0.12, 0.14, 0.12), "cape": null, "eye": Color(0.4, 1.0, 0.5)})
		"warlock":
			p.merge({"robe": true, "helm": 3, "wpn": "staff", "orb": Color(0.8, 0.2, 1.0), "breast": false, "armarmor": false, "cloth": hcol.darkened(0.2), "cape": cape, "eye": Color(1.0, 0.3, 0.8)})
		_:
			p.merge({"helm": 1, "wpn": "sword"})
	return humanoid(p)

## 村人
static func villager(id: int) -> Dictionary:
	match id:
		215:
			return humanoid({"robe": true, "helm": 0, "wpn": "staff", "orb": Color(1.0, 0.8, 0.4), "breast": false, "armarmor": false, "cloth": Color(0.42, 0.3, 0.16), "hair": Color(0.85, 0.85, 0.85), "skin": Color(0.8, 0.65, 0.55), "bulk": 0.95})
		216:
			return humanoid({"robe": true, "wpn": "staff", "orb": Color(0.7, 1.0, 0.8), "breast": false, "armarmor": false, "cloth": Color(0.9, 0.9, 0.84), "hair": Color(0.9, 0.75, 0.4)})
		217:
			return humanoid({"helm": 1, "wpn": "spear", "shield": true, "legarmor": true, "armor": Color(0.42, 0.44, 0.5), "cloth": Color(0.2, 0.22, 0.3), "plume": Color(0.1, 0.2, 0.5)})
		218:
			return humanoid({"helm": 2, "wpn": "none", "breast": false, "armarmor": false, "cloth": Color(0.35, 0.3, 0.2), "sleeve": true, "bulk": 1.05})
		_:
			return humanoid({"robe": true, "helm": 2, "wpn": "none", "breast": false, "armarmor": false, "cloth": Color(0.3, 0.2, 0.42), "eye": Color(0.6, 0.9, 1.0)})

## モンスター
static func monster(t: String) -> Dictionary:
	if t.begins_with("x_"):
		t = MonVar.BASE.get(t, t)
	if MonVar.V.has(t):
		var vv: Array = MonVar.V[t]
		match String(vv[0]):
			"hum":
				return humanoid(vv[1])
			"beast":
				return beast(vv[1])
			"spider":
				return spider(vv[1])
			"bat":
				return bat(vv[1])
			"ghost":
				return ghost(vv[1])
	var hc := _hue(t, 0.35, 0.55)
	var hd := _hue(t, 0.5, 0.28)
	match t:
		"zombie":
			return humanoid({"skin": Color(0.45, 0.56, 0.4), "cloth": Color(0.25, 0.22, 0.17), "breast": false, "armarmor": false, "reach": true, "eye": Color(0.9, 0.9, 0.2), "helm": 0, "hair": Color(0.15, 0.14, 0.1)})
		"fallen":
			return humanoid({"skin": Color(0.75, 0.22, 0.18), "cloth": Color(0.25, 0.1, 0.08), "breast": false, "armarmor": false, "wpn": "dagger", "scale": 0.78, "eye": Color(1.0, 0.8, 0.1), "helm": 3, "bulk": 0.9})
		"skeleton", "archer":
			var bone := Color(0.86, 0.83, 0.72)
			return humanoid({"skin": bone, "cloth": bone.darkened(0.15), "armor": bone.darkened(0.1), "breast": false, "armarmor": false, "legarmor": true, "helm": 4, "bulk": 0.62, "eye": Color(1.0, 0.15, 0.1), "wpn": "bow" if t == "archer" else "sword", "shield": t == "skeleton", "metal": 0.1, "trim": Color(0.4, 0.35, 0.3)})
		"brute":
			return humanoid({"skin": Color(0.5, 0.42, 0.36), "cloth": Color(0.25, 0.2, 0.15), "armor": Color(0.3, 0.28, 0.27), "wpn": "club", "scale": 1.3, "bulk": 1.5, "helm": 0, "eye": Color(1.0, 0.4, 0.1), "spikes": true})
		"mage", "hexer", "barriermage", "warded":
			var rc := Color(0.35, 0.15, 0.5) if t == "mage" else (Color(0.5, 0.1, 0.12) if t == "hexer" else hd)
			return humanoid({"robe": true, "helm": 2 if t != "hexer" else 3, "wpn": "staff", "orb": hc.lightened(0.4), "breast": false, "armarmor": false, "cloth": rc, "eye": Color(0.5, 0.8, 1.0)})
		"necro", "necrolord", "priest", "sunpriest", "keeper", "twinsoul":
			var gold := t == "sunpriest" or t == "keeper"
			return humanoid({"robe": true, "helm": 4 if t.begins_with("necro") else (0 if gold else 2), "wpn": "staff", "orb": Color(1.0, 0.85, 0.35) if gold else Color(0.4, 1.0, 0.5), "breast": false, "armarmor": false, "cloth": Color(0.55, 0.42, 0.14) if gold else Color(0.1, 0.12, 0.1), "eye": Color(1.0, 0.9, 0.4) if gold else Color(0.4, 1.0, 0.5), "scale": 1.15 if t == "necrolord" else 1.0, "cape": Color(0.08, 0.06, 0.1) if t == "necrolord" else null})
		"mummy":
			return humanoid({"skin": Color(0.78, 0.72, 0.58), "cloth": Color(0.8, 0.74, 0.6), "breast": false, "armarmor": false, "reach": true, "eye": Color(0.4, 0.9, 1.0), "helm": 2, "bulk": 1.0})
		"bomber", "plaguebomb", "bombgolem":
			return humanoid({"skin": Color(0.8, 0.3, 0.12), "cloth": Color(0.35, 0.12, 0.06), "armor": Color(0.3, 0.1, 0.05), "breast": false, "eye": Color(1.0, 0.7, 0.1), "scale": 0.95 if t != "bombgolem" else 1.5, "bulk": 1.5, "helm": 3})
		"hooker", "plaguedoc", "voidwalker", "reaper2", "soulleech", "manaeater", "phantomblade":
			return humanoid({"robe": true, "helm": 5 if t == "plaguedoc" else 2, "wpn": "dagger" if t == "phantomblade" else ("staff" if t == "reaper2" else "none"), "breast": false, "armarmor": false, "cloth": Color(0.1, 0.09, 0.13) if t != "plaguedoc" else Color(0.14, 0.12, 0.1), "eye": Color(0.6, 1.0, 0.5) if t == "plaguedoc" else Color(1.0, 0.25, 0.2), "scale": 1.25 if t == "reaper2" else 1.0, "cape": Color(0.06, 0.05, 0.08), "orb": Color(0.7, 0.3, 1.0)})
		"blinker", "doppel", "duelist", "assassin":
			return humanoid({"skin": Color(0.2, 0.2, 0.25), "cloth": Color(0.1, 0.1, 0.14), "armor": Color(0.16, 0.16, 0.2), "breast": false, "armarmor": false, "helm": 2, "wpn": "dagger", "eye": Color(0.9, 0.2, 0.2), "bulk": 0.85, "metal": 0.4})
		"yeti":
			return humanoid({"skin": Color(0.85, 0.9, 0.95), "cloth": Color(0.88, 0.92, 0.97), "armor": Color(0.8, 0.88, 0.95), "breast": false, "armarmor": false, "scale": 1.5, "bulk": 1.7, "eye": Color(0.3, 0.7, 1.0), "reach": true, "helm": 0, "hair": Color(0.9, 0.95, 1.0)})
		"faceless":
			return humanoid({"skin": Color(0.78, 0.76, 0.72), "cloth": Color(0.08, 0.08, 0.1), "breast": false, "armarmor": false, "scale": 1.45, "bulk": 0.7, "helm": 0, "hair": Color(0.78, 0.76, 0.72), "reach": true})
		"flesh":
			return humanoid({"skin": Color(0.75, 0.4, 0.38), "cloth": Color(0.55, 0.25, 0.25), "breast": false, "armarmor": false, "scale": 1.25, "bulk": 1.7, "eye": Color(1.0, 1.0, 0.5), "wpn": "club", "helm": 0})
		"doll":
			return humanoid({"skin": Color(0.95, 0.92, 0.88), "cloth": Color(0.6, 0.1, 0.15), "breast": false, "armarmor": false, "scale": 0.6, "helm": 0, "hair": Color(0.05, 0.04, 0.04), "eye": Color(1.0, 0.1, 0.1), "wpn": "dagger"})
		"gargoyle":
			return humanoid({"skin": Color(0.45, 0.45, 0.5), "cloth": Color(0.38, 0.38, 0.42), "armor": Color(0.4, 0.4, 0.45), "breast": false, "armarmor": false, "helm": 3, "wings": true, "wingc": Color(0.32, 0.32, 0.36), "eye": Color(1.0, 0.4, 0.1), "bulk": 1.2, "scale": 1.1, "metal": 0.2, "reach": true})
		"ember", "stormling", "prism":
			var gc := Color(1.0, 0.45, 0.1) if t == "ember" else (Color(0.5, 0.8, 1.0) if t == "stormling" else Color(0.9, 0.6, 1.0))
			return ghost({"col": gc, "alpha": 0.7, "scale": 1.0}) if t != "ember" else humanoid({"skin": Color(0.9, 0.35, 0.1), "cloth": Color(0.25, 0.06, 0.03), "armor": Color(0.2, 0.05, 0.03), "breast": false, "eye": Color(1.0, 0.9, 0.3), "helm": 3, "bulk": 1.2, "wpn": "axe", "scale": 1.1})
		"mirrorknight", "ironcolossus", "thornfiend", "berserker":
			var big := 1.6 if t == "ironcolossus" else 1.1
			return humanoid({"skin": Color(0.6, 0.6, 0.65), "cloth": Color(0.2, 0.2, 0.24), "armor": Color(0.7, 0.72, 0.78) if t == "mirrorknight" else Color(0.35, 0.35, 0.4), "legarmor": true, "helm": 1, "wpn": "axe" if t == "berserker" else "sword", "shield": t != "berserker", "spikes": t == "thornfiend", "scale": big, "bulk": 1.3, "eye": Color(1.0, 0.3, 0.2), "metal": 0.85, "plume": Color(0.5, 0.05, 0.05)})
		"frostherald":
			return humanoid({"robe": true, "helm": 3, "wpn": "staff", "orb": Color(0.6, 0.9, 1.0), "breast": false, "armarmor": false, "cloth": Color(0.55, 0.75, 0.9), "eye": Color(0.7, 1.0, 1.0), "cape": Color(0.7, 0.85, 1.0)})
		"cow":
			return beast({"col": Color(0.4, 0.28, 0.2), "acc": Color(0.85, 0.82, 0.72), "horns": true, "hump": true, "bigness": 1.35, "eye": Color(1.0, 0.2, 0.1)})
		"wolf":
			return beast({"col": Color(0.3, 0.3, 0.33), "acc": Color(0.8, 0.8, 0.8), "bigness": 0.95, "eye": Color(1.0, 0.8, 0.2)})
		"bat":
			return bat({"col": Color(0.25, 0.1, 0.18)})
		"spider":
			return spider({"col": Color(0.12, 0.13, 0.1), "acc": Color(0.55, 0.95, 0.2), "scale": 1.1})
		"crawler":
			return spider({"col": Color(0.4, 0.38, 0.35), "acc": Color(0.8, 0.3, 0.3), "scale": 0.9})
		"scorp":
			return scorpion({"col": Color(0.6, 0.45, 0.2), "scale": 1.2})
		"plant":
			return plant({"col": Color(0.18, 0.42, 0.14), "acc": Color(0.65, 0.12, 0.3), "scale": 1.1})
		"blob":
			return blob({"col": Color(0.55, 0.62, 0.2), "scale": 1.0})
		"wraith", "nightghost", "bloodghost", "banshee", "frostwraith":
			var gc2 := Color(0.65, 0.85, 1.0)
			if t == "bloodghost":
				gc2 = Color(1.0, 0.35, 0.35)
			elif t == "banshee":
				gc2 = Color(0.85, 0.75, 1.0)
			elif t == "frostwraith":
				gc2 = Color(0.7, 0.95, 1.0)
			elif t == "wraith":
				gc2 = Color(0.55, 0.7, 0.85)
			return ghost({"col": gc2, "alpha": 0.5, "scale": 1.05})
	return humanoid({"skin": hc, "cloth": hd, "armor": hd.lightened(0.1), "helm": 1 if absi(t.hash()) % 3 == 0 else 3, "wpn": "sword" if absi(t.hash()) % 2 == 0 else "club", "eye": Color(1.0, 0.4, 0.2), "bulk": 1.1})
