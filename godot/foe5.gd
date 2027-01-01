extends RefCounted
## 新しい敵の動きと撃ち方（newmon.gd の ai / sh）。見た目の予告は maoes（着弾の輪）と eprojs（弾）を使うので、
## いっしょに遊ぶ人の画面にもそのまま伝わる。

const NM = preload("res://newmon.gd")
const AI := {"burrow": 11, "leap": 12, "spin": 13, "mimic": 14, "trail": 15, "howl": 16, "vortex": 17, "quake": 18}
const SPD := {"arrow": 11.0, "orb": 5.0}
var m
var hide := {}          # 姿を隠している敵 番号 -> 沈み具合(0..1)
var pose := {}          # 見た目の味付け 番号 -> {y, rot, sc}
var pools: Array = []   # 地面に残る毒・炎・氷 {p, r, t, el, dmg, tick}

func _init(main) -> void:
	m = main

static func has(t: String) -> bool:
	return NM.N.has(t)

func reset() -> void:
	hide.clear()
	pose.clear()
	pools.clear()

## その階に出す顔ぶれを選ぶ：今までの敵から12種、新しい敵から18種（その階に見合う強さの物を多めに）
static func pick(fam: Array, fl: int, rng: RandomNumberGenerator) -> Array:
	var old: Array = []
	for t in fam:
		if not old.has(t):
			old.append(t)
	var out: Array = []
	# 昔からの顔ぶれ：はじめの4種はかならず出す
	for i in mini(4, old.size()):
		out.append(old[i])
	var g := 0
	while out.size() < mini(12, old.size()) and g < 200:
		g += 1
		var t: String = old[rng.randi() % old.size()]
		if not out.has(t):
			out.append(t)
	var cand: Array = []
	var tot := 0.0
	for t in NM.N:
		var f := int(NM.N[t]["fl"])
		if f > fl:
			continue
		var w := 1.0 / (1.0 + 0.30 * float(fl - f))
		cand.append([t, w])
		tot += w
	g = 0
	var n := 0
	while n < mini(18, cand.size()) and g < 400:
		g += 1
		var r := rng.randf() * tot
		for c in cand:
			r -= float(c[1])
			if r <= 0.0:
				if not out.has(c[0]):
					out.append(c[0])
					n += 1
				break
	return out

func info(i: int) -> Dictionary:
	return NM.N.get(m.mon_types[m.e_type[i]], {})

func _col(el: String) -> Color:
	return m.EL_COL.get(el, Color(0.9, 0.75, 0.43)) if el != "phys" else Color(0.9, 0.75, 0.43)

func _pool(p: Vector2, r: float, t: float, el: String, d: float) -> void:
	if pools.size() > 40:
		pools.remove_at(0)
	pools.append({"p": p, "r": r, "t": t, "el": el, "dmg": d, "tick": 0.4})

func tick(dt: float) -> void:
	for i in range(pools.size() - 1, -1, -1):
		var q: Dictionary = pools[i]
		q["t"] = float(q["t"]) - dt
		q["tick"] = float(q["tick"]) - dt
		if float(q["tick"]) <= 0.0:
			q["tick"] = 0.5
			if not m._in_village() and m.ppos.distance_to(q["p"]) <= float(q["r"]):
				var el := String(q["el"])
				m.hurt_player(float(q["dmg"]), el if el != "psn" else "phys")
				if el == "cold":
					m.p_slow = maxf(m.p_slow, 0.8)
				elif el == "psn":
					m.poison_player(float(q["dmg"]))
			m.tac.blast(q["p"], float(q["r"]), float(q["dmg"]) * 0.4)
		if float(q["t"]) <= 0.0:
			pools.remove_at(i)

func _snd(nm: String) -> void:
	if m.snd != null:
		m.snd.play(nm, -3.0)

func _p(i: int) -> Dictionary:
	if not pose.has(i):
		pose[i] = {"y": 0.0, "rot": 0.0}
	return pose[i]

## true を返したら、ふつうの行動（近づいて殴る・撃つ）はしない
func ai(i: int, kind: int, st: Dictionary, sdt: float, d: float, tp: Vector2, tm) -> bool:
	var p: Vector2 = m.e_pos[i]
	var el := String(info(i).get("el", "phys"))
	var dm: float = m.e_dmg[i]
	var k: float = 0.4 if m.e_slow[i] > 0.0 else 1.0
	var vil: bool = m._in_village()
	st["cd"] = float(st.get("cd", m.rng.randf_range(0.6, 2.4))) - sdt
	var cs := String(st.get("cs", ""))
	match kind:
		11:      # 地中を進み、足元から飛び出す
			if cs == "u":
				st["t"] = float(st["t"]) - sdt
				hide[i] = minf(1.0, float(hide.get(i, 0.0)) + sdt * 3.0)
				m._e_walk(i, tp, m.e_spd[i] * 2.0 * k, sdt)
				m.e_face[i] = (tp - p).angle()
				if m.rng.randf() < sdt * 9.0:
					m.smoke(m.e_pos[i], Color(0.34, 0.27, 0.2), 0.6)
				if float(st["t"]) <= 0.0 or d < 0.7:
					st["cs"] = "w"
					st["t"] = 0.62
					m._maoe(m.e_pos[i], 0.6, 1.7, dm * 1.3, el)
					_snd("quake")
				return true
			if cs == "w":
				st["t"] = float(st["t"]) - sdt
				m.e_mv[i] = 0
				if float(st["t"]) <= 0.0:
					st["cs"] = ""
					st["cd"] = m.rng.randf_range(4.5, 7.0)
					hide.erase(i)
					m.e_cd[i] = 0.5
				return true
			if float(st["cd"]) <= 0.0 and d > 3.0 and d < 11.0 and not vil:
				st["cs"] = "u"
				st["t"] = 2.6
				return true
		12:      # 身をかがめて跳びかかる
			if cs == "w":
				st["t"] = float(st["t"]) - sdt
				m.e_mv[i] = 0
				m.e_face[i] = (Vector2(st["to"]) - p).angle()
				if float(st["t"]) <= 0.0:
					st["cs"] = "j"
					st["t"] = 0.42
					_snd("swing_big")
				return true
			if cs == "j":
				st["t"] = float(st["t"]) - sdt
				var to: Vector2 = st["to"]
				m._e_walk(i, to, maxf(3.0, Vector2(st["fr"]).distance_to(to) / 0.42), sdt)
				_p(i)["y"] = sin(clampf(1.0 - float(st["t"]) / 0.42, 0.0, 1.0) * PI) * 1.5
				if float(st["t"]) <= 0.0:
					pose.erase(i)
					st["cs"] = "r"
					st["t"] = 0.55
				return true
			if cs == "r":
				st["t"] = float(st["t"]) - sdt
				m.e_mv[i] = 0
				if float(st["t"]) <= 0.0:
					st["cs"] = ""
				return true
			if float(st["cd"]) <= 0.0 and d > 2.4 and d < 7.5 and not vil and m.tac.see(i, p, tp):
				st["cs"] = "w"
				st["t"] = 0.34
				st["fr"] = p
				st["to"] = tp
				st["cd"] = m.rng.randf_range(3.4, 5.6)
				m._maoe(tp, 0.78, 1.35, dm * 1.25, el)
				return true
		13:      # 武器を振り回して突っ込む
			if cs == "s":
				st["t"] = float(st["t"]) - sdt
				_p(i)["rot"] = float(_p(i)["rot"]) + sdt * 17.0
				m._e_walk(i, tp, m.e_spd[i] * 1.55 * k, sdt)
				st["h"] = float(st.get("h", 0.0)) - sdt
				if float(st["h"]) <= 0.0:
					st["h"] = 0.34
					m.slash(m.e_pos[i], m.e_face[i], 1.6, 6.3, Color(1.0, 0.45, 0.35), "", int(m.t_total * 3.0))
					m.tac.blast(m.e_pos[i], 1.5, dm * 0.5)
					if m.e_pos[i].distance_to(m.ppos) < 1.55 and not vil:
						m.hurt_player(dm * 0.7, "phys")
				if float(st["t"]) <= 0.0:
					pose.erase(i)
					st["cs"] = ""
					st["cd"] = m.rng.randf_range(4.0, 6.5)
					m.e_stun[i] = 0.7      # 目が回って、少しのあいだ隙だらけ
				return true
			if float(st["cd"]) <= 0.0 and d < 5.0 and not vil:
				st["cs"] = "s"
				st["t"] = 2.0
				_snd("swing_big")
				return true
		14:      # 置物のふりをして、近づくと襲う
			if not st.has("wk"):
				if d > 2.6 and m.e_hp[i] >= m.e_max[i]:
					m.e_mv[i] = 0
					_p(i)["still"] = true
					return true
				st["wk"] = true
				pose.erase(i)
				m.e_cd[i] = 0.15
				m.ftext(p + Vector2(0, -0.9), "！", Color(1.0, 0.4, 0.3), 24)
				_snd("roar")
				m.shake = maxf(m.shake, 0.15)
				m.e_spd[i] *= 1.25
		15:      # 通ったあとに燃える・腐った跡を残す
			st["tr"] = float(st.get("tr", 0.0)) - sdt
			if float(st["tr"]) <= 0.0 and d < 9.0 and not vil:
				st["tr"] = 0.75
				_pool(p, 0.85, 3.6, el if el != "phys" else "psn", dm * 0.28)
		16:      # 吠えて、まわりの仲間を奮い立たせる
			if float(st["cd"]) <= 0.0 and d < 10.0 and not vil:
				st["cd"] = m.rng.randf_range(8.0, 11.0)
				m.add_ring(p, 5.5, 0.7, Color(1.0, 0.45, 0.25))
				_snd("roar")
				var c := 0
				for o in m.query(p, 6.0):
					if o == i or m.e_st.get(o, {}).has("hw"):
						continue
					if not m.e_st.has(o):
						m.e_st[o] = {}
					m.e_st[o]["hw"] = true
					m.e_spd[o] *= 1.18
					m.e_dmg[o] *= 1.15
					m.ftext(m.e_pos[o], "奮起", Color(1.0, 0.6, 0.3), 12)
					c += 1
					if c >= 8:
						break
				m.e_mv[i] = 2
				return true
		17:      # 引き寄せる
			if cs == "v":
				st["t"] = float(st["t"]) - sdt
				m.e_mv[i] = 2
				m.e_face[i] = (tp - p).angle()
				if tm == null and d > 1.5 and d < 7.5 and not vil and m.p_freeze <= 0.0 and (m.net == null or m.net.rem_uid == ""):
					var u: Vector2 = (p - m.ppos).normalized() * 2.3 * sdt
					if m.walkable(m.ppos.x + u.x, m.ppos.y + u.y):
						m.ppos += u
				if float(st["t"]) <= 0.0:
					st["cs"] = ""
				return true
			if float(st["cd"]) <= 0.0 and d > 2.0 and d < 7.0 and not vil and m.tac.see(i, p, tp):
				st["cs"] = "v"
				st["t"] = 1.5
				st["cd"] = m.rng.randf_range(6.0, 9.0)
				m.add_ring(p, 6.5, 1.3, _col(el))
				m._maoe(p, 1.5, 2.3, dm * 1.5, el)
				m.sfx("cast")
				return true
		18:      # 地面を叩き割る
			if cs == "q":
				st["t"] = float(st["t"]) - sdt
				m.e_mv[i] = 2
				m.e_cd[i] = m.e_acd[i]
				if float(st["t"]) <= 0.0:
					st["cs"] = ""
				return true
			if float(st["cd"]) <= 0.0 and d < 6.5 and not vil:
				st["cs"] = "q"
				st["t"] = 0.95
				st["cd"] = m.rng.randf_range(5.0, 7.5)
				var u2: Vector2 = (tp - p).normalized()
				m.e_face[i] = u2.angle()
				for q in 5:
					m._maoe(p + u2 * (1.2 + 1.25 * float(q)), 0.75 + 0.11 * float(q), 1.15, dm * 1.3, el)
				_snd("swing_big")
				return true
	return false

## 撃ち方。戻り値 true で、ここで撃った
func shoot(i: int, d: Vector2, l0: float, dm: float) -> bool:
	var nf := info(i)
	if nf.is_empty():
		return false
	var sh := String(nf["sh"])
	var el := String(nf["el"])
	var p: Vector2 = m.e_pos[i]
	var u := d / maxf(l0, 0.01)
	var ty: int = m.e_type[i]
	var tgt := p + d
	if sh.begins_with("summon:"):
		var own: Array = m.e_st.get(i, {}).get("own", [])
		var live: Array = own.filter(func(k): return m.e_alive[k] == 1)
		if live.size() < 4:
			for q in 2:
				var ni: int = m.spawn_enemy(sh.get_slice(":", 1), p + Vector2.from_angle(m.rng.randf() * TAU) * 1.5, 0.55, null, i)
				if ni >= 0:
					m.e_name[ni] = "眷属"
					live.append(ni)
			m.add_ring(p, 1.6, 0.6, _col(el) if el != "phys" else Color(0.55, 1.0, 0.6))
		else:
			_shot(p, u, 8.0, dm, ty, el, "")
		if not m.e_st.has(i):
			m.e_st[i] = {}
		m.e_st[i]["own"] = live
		m.sfx("cast")
		return true
	match sh:
		"fan":
			for o in [-0.34, 0.0, 0.34]:
				_shot(p, u.rotated(o), 7.5, dm * 0.75, ty, el, "")
		"needle":
			for o in [-0.3, -0.15, 0.0, 0.15, 0.3]:
				_shot(p, u.rotated(o), 11.0, dm * 0.5, ty, "phys", "arrow")
		"ring":
			for q in 12:
				_shot(p, Vector2.from_angle(float(q) / 12.0 * TAU + m.t_total), 5.0, dm * 0.7, ty, el, "")
			m.add_ring(p, 1.8, 0.4, _col(el))
		"spiral":
			for q in 9:
				var a: float = m.t_total * 2.0 + float(q) * 0.7
				m._later(0.07 * float(q), func():
					if i < m.e_alive.size() and m.e_alive[i] == 1:
						_shot(m.e_pos[i], Vector2.from_angle(a), 5.5, dm * 0.6, ty, el, ""))
		"mortar":
			for q in 3:
				m._maoe(tgt + (Vector2.ZERO if q == 0 else Vector2.from_angle(m.rng.randf() * TAU) * m.rng.randf_range(1.4, 2.6)), 0.95 + 0.18 * float(q), 1.55, dm * 1.1, el)
		"pool":
			m._maoe(tgt, 0.85, 1.7, dm * 0.8, el, el == "phys")
			m._later(0.85, func(): _pool(tgt, 1.6, 4.0, el if el != "phys" else "psn", dm * 0.25))
		"beam":
			# 予告の輪がまっすぐ並び、順に焼かれる
			for q in 8:
				m._maoe(p + u * (1.2 + 1.15 * float(q)), 0.62 + 0.035 * float(q), 0.85, dm * 1.15, el)
			m._later(0.66, func():
				if i < m.e_alive.size() and m.e_alive[i] == 1:
					m.beams.append({"a": m.e_pos[i], "b": p + u * 9.6, "t": 0.3, "col": _col(el), "k": "beam", "w": 0.7, "el": el}))
		"chain":
			for q in 3:
				m._maoe(tgt + Vector2.from_angle(float(q) * 2.1 + m.t_total) * (1.1 if q > 0 else 0.0), 0.55 + 0.16 * float(q), 1.1, dm * 0.9, "light")
		"ice":
			for o in [-0.2, 0.2]:
				_shot(p, u.rotated(o), 9.0, dm * 0.8, ty, "cold", "")
			m._maoe(tgt, 0.8, 1.2, dm * 0.8, "cold")
		"orb":
			_shot(p, u, 4.0, dm * 1.6, ty, el, "")
			_shot(p, u.rotated(0.5), 4.0, dm * 1.2, ty, el, "")
			_shot(p, u.rotated(-0.5), 4.0, dm * 1.2, ty, el, "")
		"curse":
			m.spawn_curse(tgt, ["bind", "slow", "amp", "slow", "amp"][m.rng.randi() % 5])
			_shot(p, u, 7.0, dm * 0.7, ty, el, "")
		"web":
			m.eprojs.append({"p": p, "v": u * 8.0, "life": 2.4, "dmg": dm * 0.7, "t": ty, "el": "phys", "fx": "web"})
		"hook":
			if l0 < 2.1:
				m._enemy_hit(ty, m.e_dmg[i])
			elif m.p_pull.is_empty():
				m.eprojs.append({"p": p, "v": u * 15.0, "life": 1.1, "dmg": dm * 0.5, "t": ty, "el": "phys", "fx": "hook", "own": i})
		_:
			_shot(p, u, 8.0, dm, ty, el, "")
	m.sfx("cast")
	return true

func _shot(p: Vector2, u: Vector2, v: float, d: float, ty: int, el: String, fx: String) -> void:
	var e := {"p": p + u * 0.4, "v": u * v, "life": 2.4 if v > 4.5 else 3.4, "dmg": d, "t": ty, "el": el}
	if fx != "":
		e["fx"] = fx
	m.eprojs.append(e)

## 見た目：沈む・跳ぶ・回る（stage4 が毎フレーム呼ぶ）
func show(i: int, e: Dictionary) -> void:
	if e.is_empty() or (not hide.has(i) and not pose.has(i)):
		return
	var rt: Node3D = e["rig"]["root"]
	if hide.has(i):
		rt.position.y -= float(hide[i]) * 2.2
	if pose.has(i):
		rt.position.y += float(pose[i].get("y", 0.0))
		if float(pose[i].get("rot", 0.0)) != 0.0:
			rt.rotation.y = float(pose[i]["rot"])

func gone(i: int) -> void:
	hide.erase(i)
	pose.erase(i)
