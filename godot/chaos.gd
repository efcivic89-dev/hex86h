extends RefCounted
## 混沌の呪い：混乱した敵は敵どうしで争い、倒れると寝返る。寝返った味方は敵を倒すと連鎖で吹き飛ばし、捜索にも出せる（Z 出す/呼び戻す、B 見つけた主の近くへ）
var m
var cf := {}               # 敵の番号 -> 混乱の残り秒
var tg := {}               # 敵の番号 -> [ねらう相手, 選び直すまで]
var by := ""               # いまの一撃は、だれのものか（"conf" 混乱した敵 / "conv" 寝返った味方）
var bq: Array = []         # 連鎖の爆発
var found = null           # 見つけた主の場所
var warp_t := 0.0
var seen := {}
var path_t := 0.0
const GUARD := 14
const SCOUT := 14
const COL := Color(0.85, 0.52, 1.0)

func _init(main) -> void:
	m = main

func reset() -> void:
	cf.clear()
	tg.clear()
	bq.clear()
	seen.clear()
	found = null

func lv() -> int:
	return maxi(1, m.sk_level("chaos"))

func cast(at: Vector2, l: int) -> void:
	put(at, 4.5 + 0.12 * float(l), 6.0 + 0.5 * float(l))

func put(at: Vector2, r: float, sec: float) -> int:
	var n := 0
	for i in m.query(at, r):
		cf[i] = maxf(float(cf.get(i, 0.0)), sec)
		m.e_cd[i] = minf(m.e_cd[i], 0.3)
		if n < 8:
			m.ftext(m.e_pos[i], "混乱", COL, 13)
		n += 1
	if n > 0:
		m.add_ring(at, r, 0.6, COL)
	return n

## 混乱した敵の1歩。true なら、いつもの行動はしない
func tick(i: int, dt: float) -> bool:
	cf[i] = float(cf[i]) - dt
	if cf[i] <= 0.0:
		cf.erase(i)
		tg.erase(i)
		return false
	var p: Vector2 = m.e_pos[i]
	var t: Array = tg.get(i, [-1, 0.0])
	t[1] = float(t[1]) - dt
	if t[1] <= 0.0 or int(t[0]) < 0 or m.e_alive[int(t[0])] == 0:
		t = [-1, 0.5]
		var bd := 9.0
		for e in m.query(p, 9.0):
			if e != i:
				var d: float = m.e_pos[e].distance_to(p) - (0.0 if cf.has(e) else 1.2)
				if d < bd:
					bd = d
					t[0] = e
	tg[i] = t
	if int(t[0]) < 0:
		return true
	var e: int = t[0]
	var dv: Vector2 = m.e_pos[e] - p
	var l := dv.length()
	m.e_face[i] = dv.angle()
	var reach: float = clampf(m.e_rng[i], 1.3, 6.0)
	if l > reach:
		var np: Vector2 = p + dv / l * m.e_spd[i] * 1.1 * dt
		if m.walkable(np.x, np.y):
			m.e_pos[i] = np
		m.e_mv[i] = 1
	elif m.e_cd[i] <= 0.0:
		m.e_cd[i] = m.e_acd[i]
		m.e_mv[i] = 2
		if m.e_rng[i] > 0.0:
			m.beams.append({"a": p, "b": m.e_pos[e], "t": 0.12, "col": COL})
		by = "conf"
		m.hurt(e, m.e_dmg[i] * (2.4 + 0.06 * float(lv())) * m.rng.randf_range(0.85, 1.15))
		by = ""
	return true

func count(sc: bool) -> int:
	var n := 0
	for a in m.allies:
		if a.has("conv") and bool(a["sc"]) == sc:
			n += 1
	return n

## 敵が倒れたとき
func dead(i: int) -> void:
	var was := cf.has(i)
	cf.erase(i)
	tg.erase(i)
	if by == "conv" and bq.size() < 80:
		bq.append({"p": m.e_pos[i], "t": 0.13, "d": m.e_max[i] * 0.9 + 25.0})
	if (was or by != "") and not m.is_guest():
		var sc: bool = m.e_pos[i].distance_to(m.ppos) > 14.0
		if count(sc) >= (SCOUT if sc else GUARD):
			return
		var ty: String = m.mon_types[m.e_type[i]]
		var n0: int = m.allies.size()
		m.allies.append({"type": ty, "p": m.e_pos[i], "hp": m.e_max[i], "max": m.e_max[i], "dmg": m.e_dmg[i] * 1.6, "life": 999.0, "cd": 0.5, "acd": m.e_acd[i], "spd": maxf(2.6, m.e_spd[i] * 1.3), "rng": m.e_rng[i], "face": m.e_face[i], "mv": 0,
			"name": "寝返った" + String(m.MonData.MT.get(ty, {"n": "魔物"}).get("n", "魔物")), "ph": m.rng.randf() * 6.0, "conv": true, "sc": sc, "path": [], "ct": 3.0})
		if n0 == 0 or count(false) == 1:
			m.talk.sys("寝返った魔物が仲間になった。[Z]で捜索に出せる", "ally")

func update(dt: float) -> void:
	warp_t = maxf(0.0, warp_t - dt)
	path_t -= dt
	var k := bq.size() - 1
	while k >= 0:
		bq[k]["t"] -= dt
		if bq[k]["t"] <= 0.0:
			var q: Dictionary = bq[k]
			bq.remove_at(k)
			m.add_ring(q["p"], 3.0, 0.35, Color(0.9, 0.55, 1.0))
			m.sparks(q["p"], Color(1.0, 0.75, 0.95), 8, 4.0)
			by = "conv"
			for e in m.query(q["p"], 3.0):
				m.hurt(e, float(q["d"]) * m.rng.randf_range(0.9, 1.1))
			by = ""
		k -= 1
	for a in m.allies:
		if a.has("conv") and a["sc"]:
			_scout(a, dt)

func _scout(a: Dictionary, dt: float) -> void:
	a["mv"] = 0
	# 地図に描きこむ
	var c: int = int(a["p"].y) * m.MW + int(a["p"].x)
	if c != int(a.get("cell", -1)):
		a["cell"] = c
		for y in range(-5, 6):
			for x in range(-5, 6):
				var ix := int(a["p"].x) + x
				var iy := int(a["p"].y) + y
				if x * x + y * y <= 26 and ix >= 0 and iy >= 0 and ix < m.MW and iy < m.MH:
					m.map_ex[iy * m.MW + ix] = 1
		m.mm_dirty = true
	if found == null and not m.boss.is_empty() and m.boss["alive"] and a["p"].distance_to(m.boss["p"]) < 15.0:
		found = a["p"]
		a["hold"] = true
		m.talk.sys("捜索隊が主を見つけた！ [B]でその場所へ行ける", "luck")
		m.sfx("equip")
	a["ct"] = float(a["ct"]) - dt
	if a["ct"] <= 0.0:
		a["ct"] = m.rng.randf_range(6.0, 8.0) if put(a["p"], 4.5 + 0.12 * float(lv()), 6.0 + 0.5 * float(lv())) > 0 else 1.0
	# 戦う
	var tgt := -1
	var bd := 7.0
	for e in m.query(a["p"], 7.0):
		var d: float = m.e_pos[e].distance_to(a["p"])
		if d < bd:
			bd = d
			tgt = e
	if tgt >= 0:
		var dv: Vector2 = m.e_pos[tgt] - a["p"]
		a["face"] = dv.angle()
		if bd > maxf(1.3, float(a["rng"]) * 0.8):
			_step(a, m.e_pos[tgt], dt)
		elif a["cd"] <= 0.0:
			a["cd"] = a["acd"]
			a["mv"] = 2
			by = "conv"
			m.hurt(tgt, float(a["dmg"]))
			by = ""
		return
	if a.has("hold"):
		return
	var pt: Array = a["path"]
	if pt.is_empty():
		if path_t > 0.0:
			return
		path_t = 0.25
		var l: Array = []
		for w in m.wobjs.size():
			if not seen.has(w):
				l.append([a["p"].distance_to(m.wobjs[w]["p"]), w, m.wobjs[w]["p"]])
		if not m.boss.is_empty() and m.boss["alive"] and l.size() < 4:
			l.append([20.0, -1, m.boss_c])
		if l.is_empty():
			seen.clear()
			return
		l.sort_custom(func(x, y): return x[0] < y[0])
		var g: Array = l[randi() % mini(4, l.size())]
		seen[g[1]] = true
		a["path"] = Array(m.nv.path(a["p"], g[2], false))
		return
	if a["p"].distance_to(pt[0]) < 0.6:
		pt.pop_front()
	else:
		_step(a, pt[0], dt)

func _step(a: Dictionary, to: Vector2, dt: float) -> void:
	var dv: Vector2 = to - a["p"]
	var np: Vector2 = a["p"] + dv.normalized() * float(a["spd"]) * 1.2 * dt
	a["face"] = dv.angle()
	a["mv"] = 1
	if m.walkable(np.x, np.y):
		a["p"] = np
	else:
		a["path"] = []

func toggle() -> void:
	var sc := count(true)
	var n := 0
	if sc > 0:
		for a in m.allies:
			if a.has("conv") and a["sc"]:
				a["sc"] = false
				a.erase("hold")
				a["path"] = []
				a["p"] = m._safe_pos(m.ppos + Vector2(m.rng.randf_range(-2, 2), m.rng.randf_range(-2, 2)))
				n += 1
		m.say("捜索隊を %d 体呼び戻した" % n)
	elif count(false) > 0:
		for a in m.allies:
			if a.has("conv") and not a["sc"]:
				a["sc"] = true
				n += 1
		m.say("寝返った味方 %d 体を捜索に出した" % n)
	else:
		m.say("捜索に出せる味方がいない（死霊術師の「混沌の呪い」で敵を寝返らせる）")
		m.sfx("err")

func warp() -> void:
	if found == null:
		m.say("主はまだ見つかっていない（[Z]で捜索隊を出す）")
		m.sfx("err")
	elif warp_t > 0.0:
		m.say("準備中…あと%d秒" % int(ceil(warp_t)))
	else:
		m.add_ring(m.ppos, 2.0, 0.6, Color(1.0, 0.83, 0.43))
		m.ppos = m._safe_pos(found)
		m.ptarget = m.ppos
		m.moving = false
		m.cam.position = m.iso(m.ppos)
		m.cam.reset_smoothing()
		m.add_ring(m.ppos, 3.0, 0.6, Color(1.0, 0.83, 0.43))
		warp_t = 10.0
		m.say("捜索隊のもとへ飛んだ")

func btns() -> Array:
	var o: Array = []
	if count(true) + count(false) > 0:
		o.append(["呼び戻す [Z]" if count(true) > 0 else "捜索に出す [Z]", toggle])
	if found != null:
		o.append(["主のもとへ [B]" + ("" if warp_t <= 0.0 else " %d" % int(ceil(warp_t))), warp])
	return o
