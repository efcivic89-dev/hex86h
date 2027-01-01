extends RefCounted
## 戦いの判断：護衛（傭兵）と敵の「誰を狙うか・何を使うか・どこに立つか」
const MonTr = preload("res://montr.gd")
var m                      # main.gd

# ---------- 属性 ----------
const BASE_EL := {"karate": ["phys"], "ninja": ["phys", "fire"], "samurai": ["phys"], "lancer": ["phys"], "onmyoji": ["arcane", "fire", "light"], "warrior": ["phys"], "assassin": ["phys"], "archer": ["phys"], "mage": ["fire", "cold", "light"], "healer": ["light"], "necromancer": ["phys", "arcane"], "warlock": ["fire", "arcane"]}
const SK_EL := {"火球": "fire", "氷結波": "cold", "連鎖電撃": "light", "メテオ": "fire", "聖なる光": "light", "聖域": "light", "爆裂矢": "fire", "死の霧": "psn", "生命吸収": "arcane", "地獄の矢": "fire", "業火": "fire", "虚無の裂け目": "arcane"}

var pvel := Vector2.ZERO    # 主人公の動く速さ（敵の先読み射撃用）
var _lp := Vector2.ZERO
var _tk := 0.0
var claim := {}             # 敵番号 -> 狙っている護衛の数
var crowd := [0, 0, 0, 0]   # 0=主人公、1〜3=護衛 のまわりにいる敵の数
# 敵1体ごとの覚え書き
var f_tg := PackedInt32Array()    # 狙い（-1=主人公、0〜=護衛）
var f_tt := PackedFloat32Array()  # 次に選び直す時刻
var f_see := PackedByteArray()    # 狙いが見通せるか
var f_st := PackedFloat32Array()  # 次に見通しを調べる時刻
var f_kt := PackedFloat32Array()  # 間合いを取る動きの持久力（続けて逃げ回らない）
var f_fl := PackedFloat32Array()  # 逃げ腰の残り時刻（-1=もう逃げた）
var f_bk := PackedByteArray()     # 近くに仲間がいるか
var stat := {"heal": 0, "imm": 0, "kite": 0, "dodge": 0, "ret": 0, "fkite": 0, "fback": 0, "flee": 0, "fmerc": 0, "waste": 0}   # 点検用

func reset(n: int) -> void:
	f_ch.clear()
	f_tg.resize(n)
	f_tg.fill(-1)
	for a in [f_tt, f_st, f_kt, f_fl]:
		a.resize(n)
		a.fill(0.0)
	f_see.resize(n)
	f_see.fill(1)
	f_bk.resize(n)
	f_bk.fill(0)
	claim.clear()

func born(i: int) -> void:
	f_ch.erase(i)
	if i < f_tg.size():
		f_tg[i] = -1
		f_tt[i] = 0.0
		f_st[i] = 0.0
		f_kt[i] = 0.0
		f_fl[i] = 0.0
		f_see[i] = 1

func tick(dt: float) -> void:
	if f_tg.size() != m.e_alive.size():
		reset(m.e_alive.size())
	if dt > 0.0:
		var v: Vector2 = (m.ppos - _lp) / dt
		_lp = m.ppos
		pvel = pvel.lerp(v if v.length() < 14.0 else Vector2.ZERO, 0.25)
	_tk -= dt
	if _tk > 0.0:
		return
	_tk = 0.3
	claim.clear()
	for a in m.mact:
		var t: int = int(a.get("tgt", -1))
		if not a["dead"] and t >= 0:
			claim[t] = int(claim.get(t, 0)) + 1
	crowd = [m.query(m.ppos, 2.2).size(), 0, 0, 0]
	for k in mini(3, m.mact.size()):
		crowd[k + 1] = m.query(m.mact[k]["p"], 2.2).size()

## その属性がどれだけ通るか（0=無効、1=ふつう、1より上=弱点）
func eff(i: int, el: String) -> float:
	var tr = m.e_tr[i] if i < m.e_tr.size() else null
	if tr != null and tr.has("imm") and (tr["imm"].has(el) or (el != "phys" and tr["imm"].has("magic"))):
		return 0.0
	var k := ["fire", "cold", "light"].find(el)
	if k < 0:
		return 1.0
	var r: float = float(MonTr.X.get(m.mon_types[m.e_type[i]], {}).get("res", [0, 0, 0])[k]) + float(m.DMRES[m.diff])
	return 1.0 - clampf(r, -100.0, 95.0) / 100.0

func best_el(c: String, i: int) -> String:
	var b: String = BASE_EL[c][0]
	var be := -1.0
	for el in BASE_EL[c]:
		var e := eff(i, el)
		if e > be:
			be = e
			b = el
	return b

func imm(i: int, el: String) -> bool:
	var tr = m.e_tr[i] if i < m.e_tr.size() else null
	return tr != null and tr.has("imm") and tr["imm"].has(el)

## 先に倒す値打ち：回復役＞召喚役＞呪術師＞射手・魔法使い
func worth(i: int) -> float:
	var w := 0.0
	var tr = m.e_tr[i] if i < m.e_tr.size() else null
	var tn: String = m.mon_types[m.e_type[i]]
	if tr != null:
		if tr.has("heal"):
			w += 7.0
		if tr.has("summon"):
			w += 5.0
		if tr.has("evade"):
			w -= 1.5
	if tn == "necro" or tn == "keeper":
		w += 5.0
	elif tn == "hexer":
		w += 4.0
	elif m.e_rng[i] > 0.0:
		w += 2.5
	if m.e_mod[i] > 0:
		w += 1.5
	return w

# ---------- 護衛 ----------
## 狙いを選ぶ。敵番号／-2=主／-1=いない
func pick(a: Dictionary, mi: int) -> int:
	var c: String = a["cls"]
	var ap: Vector2 = a["p"]
	var melee: bool = float(a["rng"]) <= 0.0
	var phys: bool = BASE_EL[c].has("phys")
	var magic: bool = BASE_EL[c][-1] != "phys"
	var dm: float = float(a["dm"]) * m.dmg_mult
	var skip: Dictionary = a.get("skip", {})
	var plow: bool = m.php < m.pmaxhp * 0.45
	var cur: int = int(a.get("tgt", -1))
	var cand: Array = []
	for e in m.query(ap, 9.5):
		var ep: Vector2 = m.e_pos[e]
		var pd: float = ep.distance_to(m.ppos)
		if pd > 9.5 or float(skip.get(e, 0.0)) > m.t_total:
			continue
		var f := eff(e, best_el(c, e))
		if f <= 0.05:
			continue             # まったく効かない相手は、効く仲間に任せる
		var d := ep.distance_to(ap)
		var s := worth(e) - d * (1.0 if melee else 0.45) + 5.0 * (minf(f, 1.6) - 1.0)
		# 仲間の攻撃が効かない相手を、効く職が優先して倒す
		if phys and imm(e, "magic"):
			s += 10.0
		elif phys and not magic and imm(e, "fire") and imm(e, "cold") and imm(e, "light"):
			s += 6.0
		if magic and imm(e, "phys"):
			s += 10.0
		# とどめを刺せる相手・弱った相手から減らす
		var hp: float = m.e_hp[e]
		if hp <= dm * f:
			s += 3.0
		s += 2.5 * (1.0 - clampf(hp / maxf(1.0, m.e_max[e]), 0.0, 1.0))
		# 主人公や後衛に取りついた敵をはがす
		if pd < 2.3:
			s += 5.0 if plow else 1.8
		if c in ["warrior", "assassin", "karate", "ninja", "samurai", "lancer"]:
			for b in m.mact:
				if not b["dead"] and float(b["rng"]) > 0.0 and Vector2(b["p"]).distance_to(ep) < 2.2:
					s += 3.0
					break
		# 強い敵には集中し、弱い敵には群がらない
		var cl: int = int(claim.get(e, 0)) - (1 if e == cur else 0)
		if cl > 0:
			s += 1.0 if hp > dm * 4.0 else -3.0
		if e == cur:
			s += 2.0
		cand.append([s, e])
	if not m.boss.is_empty() and m.boss["alive"]:
		var bd: float = Vector2(m.boss["p"]).distance_to(ap)
		if bd < 12.0 and Vector2(m.boss["p"]).distance_to(m.ppos) < 13.0:
			cand.append([3.5 - bd * (0.8 if melee else 0.35) + (2.0 if cur == -2 else 0.0), -2])
	cand.sort_custom(func(x, y): return x[0] > y[0])
	for k in mini(7, cand.size()):
		var e2: int = cand[k][1]
		if m._los(ap, m.boss["p"] if e2 == -2 else m.e_pos[e2]):
			if e2 >= 0 and e2 != cur and phys and imm(e2, "magic"):
				stat["imm"] += 1
			return e2
	return -1

## 1体に当てる。無効なら通らない
func hit(a: Dictionary, i: int, d: float, el: String, show: bool = true) -> float:
	if m.e_alive[i] != 1:
		return 0.0
	var f := eff(i, el)
	if f <= 0.0:
		stat["waste"] += 1
		m.ftext(m.e_pos[i], "無効", Color(0.6, 0.63, 0.69), 12)
		return 0.0
	d = maxf(1.0, d * f)
	if show:
		m.ftext(m.e_pos[i], str(int(d)), m.MERC_CT[a["cls"]][4], 12)
	m.hurt(i, d)
	return d

func area(a: Dictionary, c: Vector2, r: float, d: float, el: String, slow: float = 0.0) -> void:
	for i in m.query(c, r):
		hit(a, i, d, el, false)
		if slow > 0.0 and m.e_alive[i] == 1:
			m.e_slow[i] = maxf(m.e_slow[i], slow)
	if not m.boss.is_empty() and m.boss["alive"] and Vector2(m.boss["p"]).distance_to(c) <= r + 1.2:
		m.boss_hurt(d)
	for sp in m.specials:
		if sp["hp"] > 0.0 and Vector2(sp["p"]).distance_to(c) <= r + 0.9:
			m.special_hurt(sp, d)

## 見込み：実際に減らせる体力（余分なダメージは数えない）
func gain(i: int, d: float, el: String) -> float:
	return minf(d * eff(i, el) * m.dmg_mult, maxf(1.0, m.e_hp[i])) * (1.0 + 0.05 * maxf(0.0, worth(i)))

func gain_area(c: Vector2, r: float, d: float, el: String) -> float:
	var g := 0.0
	for i in m.query(c, r):
		g += gain(i, d, el)
	if not m.boss.is_empty() and m.boss["alive"] and Vector2(m.boss["p"]).distance_to(c) <= r + 1.2:
		g += minf(d * m.dmg_mult, float(m.boss["hp"]))
	return g

## 今いちばん得な技を選ぶ。[技番号, 当てる場所]。通常攻撃のほうが良ければ [-1]
func best_skill(a: Dictionary, tgt: int, tp: Vector2) -> Array:
	var ap: Vector2 = a["p"]
	var dm: float = a["dm"]
	var big: bool = tgt == -2 or (tgt >= 0 and m.e_mod[tgt] > 0)
	var base: float = minf(dm * m.dmg_mult, float(m.boss["hp"])) if tgt == -2 else gain(tgt, dm, best_el(a["cls"], tgt))
	var best := [-1, tp]
	var bs := base * 1.1
	var sks: Array = m._merc_known(a)
	var near: PackedInt32Array = m.query(tp, 3.4)
	for k in sks.size():
		var sk: Array = sks[k]
		if float(a["scd"].get(k, 0.0)) > 0.0:
			continue
		var el: String = SK_EL.get(sk[0], "phys")
		var d: float = dm * float(sk[3])
		var g := 0.0
		var at := tp
		match String(sk[1]):
			"buff":
				# 長引きそうな戦いの始めに使う
				if float(a["bf"]) <= 0.0 and (big or m.query(m.ppos, 7.0).size() >= 4):
					return [k, tp]
				continue
			"rise":
				if float(m.bufs.get("h_rise", 0.0)) <= 0.0 and (big or m.query(m.ppos, 7.0).size() >= 5 or m.php < m.pmaxhp * 0.5):
					return [k, tp]
				continue
			"self":
				g = gain_area(ap, float(sk[4]), d, el)
				if String(sk[0]) == "氷結波" and float(a["hp"]) < float(a["max"]) * 0.6 and m.query(ap, 2.6).size() > 0:
					g *= 1.8          # 囲まれたら凍らせて足を止める
			"tgt":
				# いちばん多く巻き込める場所へ落とす
				g = gain_area(tp, float(sk[4]), d, el)
				for q in mini(5, near.size()):
					var c: Vector2 = (m.e_pos[near[q]] + tp) * 0.5
					var g2 := gain_area(c, float(sk[4]), d, el)
					if g2 > g * 1.05 and m._los(ap, c):
						g = g2
						at = c
			"chain":
				var n := 0
				for e in m.query(tp, 5.0):
					if n < 4 and eff(e, el) > 0.0:
						g += gain(e, d, el)
						n += 1
				if tgt == -2:
					g += d * m.dmg_mult
			"multi":
				g = minf(d * 3.0 * m.dmg_mult, float(m.boss["hp"])) if tgt == -2 else gain(tgt, d * 3.0, el)
			"single":
				g = minf(d * m.dmg_mult, float(m.boss["hp"])) if tgt == -2 else gain(tgt, d, el)
				if String(sk[0]) == "生命吸収" and float(a["hp"]) < float(a["max"]) * 0.7:
					g *= 1.6
			_:
				continue
		# 大技は、見合う相手か数がそろうまで取っておく
		var cd: float = sk[5]
		var need: float = d * m.dmg_mult * (0.45 if big or cd < 6.0 else (0.8 if cd < 11.0 else 1.3))
		if g < need:
			continue
		var sc := g / (1.0 + cd * 0.03)
		if sc > bs:
			bs = sc
			best = [k, at]
	return best

func _frac(b: Dictionary) -> float:
	return float(b["hp"]) / maxf(1.0, float(b["max"]))

## 回復役：いちばん危ない者から治す。全体回復は、まとめて減ったときか急場まで取っておく
func heal(a: Dictionary) -> void:
	if a["cls"] != "healer":
		return
	var L: Array = []
	if not m._in_village() and m.php > 0.0:
		L.append([m.php / maxf(1.0, m.pmaxhp) - 0.08, null])      # 主人公を少し優先
	for b in m.mact:
		if not b["dead"] and not b.has("remote"):
			L.append([_frac(b), b])
		elif b.has("remote") and not b["dead"] and not bool(b.get("vil", false)) and float(b["hp"]) > 0.0 and Vector2(b["p"]).distance_to(a["p"]) < 12.0:
			L.append([_frac(b), b])          # 協力プレイの仲間
	if L.is_empty():
		return
	L.sort_custom(func(x, y): return x[0] < y[0])
	var low: float = L[0][0]
	var n := 0
	for x in L:
		if float(x[0]) < 0.72:
			n += 1
	var col: Color = m.MERC_CT["healer"][4]
	if n >= 2 or low < 0.45:
		var sks: Array = m._merc_known(a)
		for k in sks.size():
			if String(sks[k][1]) == "heal" and float(a["scd"].get(k, 0.0)) <= 0.0:
				a["scd"][k] = float(sks[k][5])
				m.ftext(Vector2(a["p"]) + Vector2(0, -0.6), String(sks[k][0]), col, 13)
				for x in L:
					_mend(x[1], float(sks[k][3]), col)
				a["sw"] = 0.3
				stat["heal"] += 1
				m.sfx("cast")
				return
	if float(a["hcd"]) <= 0.0 and low < 0.78:
		a["hcd"] = 1.7 if low < 0.35 else 2.6       # 急場は早く唱える
		_mend(L[0][1], 0.16 if L[0][1] == null else 0.3, col)
		if L.size() > 1 and float(L[1][0]) < 0.6:
			_mend(L[1][1], 0.12 if L[1][1] == null else 0.2, col)
		a["sw"] = 0.3
		stat["heal"] += 1
		m.sfx("cast")

func _mend(b, k: float, col: Color) -> void:
	if b == null:
		if m.php <= 0.0 or m.php >= m.pmaxhp:
			return
		m.php = minf(m.pmaxhp, m.php + m.pmaxhp * k)
		m.ftext(m.ppos, "+%d" % int(m.pmaxhp * k), Color(0.48, 1.0, 0.6), 13)
		m.add_ring(m.ppos, 1.6, 0.45, col)
	elif b.has("remote"):
		if float(b["hp"]) < float(b["max"]):
			m.aid.give(b, 0.0, k)
			m.add_ring(b["p"], 1.3, 0.4, col)
	elif float(b["hp"]) < float(b["max"]):
		b["hp"] = minf(float(b["max"]), float(b["hp"]) + float(b["max"]) * k)
		m.ftext(b["p"], "+%d" % int(float(b["max"]) * k), Color(0.48, 1.0, 0.6), 12)
		m.add_ring(b["p"], 1.3, 0.4, col)

func healer_up(but: Dictionary) -> Variant:
	for b in m.mact:
		if b["cls"] == "healer" and not b.has("remote") and not b["dead"] and not is_same(b, but):
			return b
	return null

## 身を守る動き：予告された攻撃をよける・傷ついたら下がる・後衛は間合いを取る。動いたら true
func guard(a: Dictionary, dt: float) -> bool:
	var ap: Vector2 = a["p"]
	var sp := maxf(5.5, m._pspd() * 1.05)
	for ma in m.maoes:
		if float(ma["t"]) < 1.4 and ap.distance_to(ma["p"]) < float(ma["r"]) + 0.45:
			var v: Vector2 = ap - Vector2(ma["p"])
			if _slip(a, v if v.length() > 0.05 else Vector2.from_angle(float(a["ph"])), sp, dt):
				stat["dodge"] += 1
				return true
	var melee: bool = float(a["rng"]) <= 0.0
	# 回復役がいるときだけ、危なくなった前衛はいったん下がって治してもらう
	var h = healer_up(a)
	var f := _frac(a)
	if a.get("ret", false) and (f > 0.55 or h == null):
		a["ret"] = false
	elif not a.get("ret", false) and f < 0.28 and h != null and melee and float(a.get("ret_cd", 0.0)) < m.t_total:
		a["ret"] = true
		a["ret_cd"] = m.t_total + 12.0
		stat["ret"] += 1
	if a.get("ret", false):
		if m.t_total > float(a["ret_cd"]) - 7.0:
			a["ret"] = false         # 5秒待っても治らなければ戦いに戻る
		else:
			var g: Vector2 = h["p"]
			if ap.distance_to(g) > 1.6:
				return _slip(a, g - ap, sp, dt)
			return true
	if melee or float(a["cd"]) < 0.2:
		return false
	# 後衛：撃ち終わったら、近づいた敵から離れる
	var away := Vector2.ZERO
	for e in m.query(ap, 2.9):
		if m.e_rng[e] <= 0.0:
			var dv: Vector2 = ap - m.e_pos[e]
			away += dv.normalized() * (3.2 - dv.length())
	if not m.boss.is_empty() and m.boss["alive"]:
		var bv: Vector2 = ap - Vector2(m.boss["p"])
		if bv.length() < 3.6:
			away += bv.normalized() * (4.0 - bv.length())
	if away == Vector2.ZERO:
		return false
	if ap.distance_to(m.ppos) > 5.5:
		away = away.normalized() + (m.ppos - ap).normalized() * 1.2
	if _slip(a, away, sp * 0.9, dt):
		stat["kite"] += 1
		return true
	return false

## 行き止まりを避けて、その向きに近い空いた方へ動く
func _slip(a: Dictionary, v: Vector2, sp: float, dt: float) -> bool:
	var u := v.normalized()
	var ap: Vector2 = a["p"]
	for o in [0.0, 0.6, -0.6, 1.2, -1.2, 1.7, -1.7]:
		var w := u.rotated(o)
		if m._merc_ok(ap + w * 0.5) and m._merc_ok(ap + w * 1.0):
			m._merc_step(a, w, sp, dt)
			a["face"] = m.face_of(ap, w)
			return true
	return false

# ---------- 敵 ----------
## 敵の狙い：null=主人公。賢い敵（射手・魔法使い・飛び回る敵）は、回復役や弱った者から狙う
func foe_target(i: int, p: Vector2, a2: float) -> Variant:
	if m.mact.is_empty() or m._in_village():
		f_tg[i] = -1
		return null
	var k := f_tg[i]
	if m.t_total < f_tt[i] and (k < 0 or (k < m.mact.size() and not m.mact[k]["dead"])):
		return null if k < 0 else m.mact[k]
	f_tt[i] = m.t_total + 0.7 + 0.1 * float(i % 6)
	var rngd: bool = m.e_rng[i] > 0.0
	var smart: bool = rngd or m.e_aik[i] == 2 or m.e_aik[i] == 3
	var bi := -1
	var bs := p.distance_to(m.ppos) - (1.5 if m.php < m.pmaxhp * 0.35 else 0.0)
	if not rngd:
		bs += 0.5 * float(maxi(0, int(crowd[0]) - 5))     # 混み合っていたら別の相手へ回る
	elif not m._los(p, m.ppos):
		bs += 4.0
	if k == -1:
		bs -= 0.6
	for q in mini(3, m.mact.size()):
		var b: Dictionary = m.mact[q]
		if b.has("remote"):
			continue
		if b["dead"]:
			continue
		var d2: float = Vector2(b["p"]).distance_squared_to(p)
		if d2 > a2:
			continue
		var s := sqrt(d2) + 0.6
		if smart:
			if b["cls"] == "healer":
				s -= 2.5
			elif float(b["rng"]) > 0.0:
				s -= 1.0
			if _frac(b) < 0.35:
				s -= 1.5
		elif b["cls"] == "warrior" and d2 < 9.0:
			s -= 1.4                  # 前衛の戦士が引きつける
		if not rngd:
			s += 0.5 * float(maxi(0, int(crowd[q + 1]) - 4))
		elif s < bs and not m._los(p, b["p"]):
			s += 4.0
		if q == k:
			s -= 0.6
		if s < bs:
			bs = s
			bi = q
	if bi >= 0 and bi != k:
		stat["fmerc"] += 1
	f_tg[i] = bi
	return null if bi < 0 else m.mact[bi]

func see(i: int, p: Vector2, tp: Vector2) -> bool:
	if m.t_total >= f_st[i]:
		f_st[i] = m.t_total + 0.35 + 0.03 * float(i % 7)
		f_see[i] = 1 if m._los(p, tp) else 0
		var tr = m.e_tr[i]
		if tr != null and (tr.has("heal") or tr.has("summon")):
			f_bk[i] = 1 if m.query(p, 7.0).size() >= 3 else 0
	return f_see[i] == 1

## 追いかける範囲（距離の2乗）。気づいたら10秒は、道なりに遠回りしても追い続ける
var f_ch := {}
func chase(i: int, p: Vector2, l2: float, a2: float) -> float:
	if l2 < a2:
		if f_ch.get(i, 0.0) < m.t_total + 9.0:
			var st: int = m.nv.steps(p)
			if (st >= 0 and st <= 48) or see(i, p, m.ppos):
				f_ch[i] = m.t_total + 10.0
			elif not f_ch.has(i) or f_ch[i] < m.t_total:
				return 0.0
		return a2
	return 26.0 * 26.0 if l2 < 26.0 * 26.0 and f_ch.get(i, 0.0) > m.t_total else a2

## 立ち位置の工夫。動いて行動を終えたら true
func foe_move(i: int, p: Vector2, d: Vector2, l: float, sp: float, sdt: float) -> bool:
	if sp <= 0.1:
		return false
	var u := d / maxf(l, 0.01)
	var hp: float = m.e_hp[i] / maxf(1.0, m.e_max[i])
	# 小鬼は深手を負うと一度だけ逃げる
	var tn: String = m.mon_types[m.e_type[i]]
	if hp < 0.3 and f_fl[i] == 0.0 and l < 6.0 and (tn == "fallen" or tn == "v_frostfallen" or tn == "v_cinderimp"):
		f_fl[i] = m.t_total + 1.8
		stat["flee"] += 1
	if f_fl[i] > m.t_total:
		if m._e_walk(i, p - u * 2.0, sp * 1.1, sdt):
			m.e_face[i] = (-u).angle()
			return true
	# 回復役・召喚役は、仲間がいる間は前に出ない
	var tr = m.e_tr[i]
	if tr != null and m.e_rng[i] <= 0.0 and f_bk[i] == 1 and (tr.has("heal") or tr.has("summon")) and l < 6.5:
		m.e_face[i] = u.angle()
		if l < 4.8 and f_kt[i] < 2.5:
			f_kt[i] += sdt
			if m._e_walk(i, p - u * 2.0, sp * 0.85, sdt):
				stat["fback"] += 1
				return true
		elif l >= 4.8:
			f_kt[i] = maxf(0.0, f_kt[i] - sdt * 0.5)
			return true
	# 射手・魔法使いは、撃ち終わりに少し下がる（続けては逃げられない）
	if m.e_rng[i] > 0.0:
		if l < 3.0 and m.e_cd[i] > 0.35 and f_kt[i] < 1.4:
			f_kt[i] += sdt
			if m._e_walk(i, p - u * 2.0, sp * 0.8, sdt):
				m.e_face[i] = u.angle()
				stat["fkite"] += 1
				return true
		elif l >= 3.0 or f_kt[i] >= 1.4:
			f_kt[i] = f_kt[i] - sdt * 0.4 if f_kt[i] < 1.4 or l >= 3.0 else f_kt[i] + sdt * 0.5
			if f_kt[i] > 3.0:
				f_kt[i] = 0.0
			f_kt[i] = maxf(0.0, f_kt[i])
	return false

## 爆発や範囲攻撃を護衛も受ける
func blast(c: Vector2, r: float, d: float) -> void:
	for b in m.mact:
		if not b["dead"] and Vector2(b["p"]).distance_to(c) <= r:
			m._merc_hurt(b, d)

## 主の技：状況に合うものを選ぶ
func boss_pick(sps: Array) -> String:
	var bp: Vector2 = m.boss["p"]
	var dp: float = bp.distance_to(m.ppos)
	var near := 1 if dp < 4.5 else 0
	for b in m.mact:
		if not b["dead"] and Vector2(b["p"]).distance_to(bp) < 4.5:
			near += 1
	var own := 0
	for k in m.boss["own"]:
		if m.e_alive[k] == 1:
			own += 1
	var best: String = sps[0]
	var bs := -1.0
	for s0 in sps:
		for s in (["nova", "meteor"] if String(s0) == "both" else [String(s0)]):
			var v := 1.0
			match s:
				"nova": v = 0.8 + 1.1 * float(near)
				"quake": v = 0.3 + 1.4 * float(near)
				"meteor", "spit": v = 2.0 + (1.2 if dp > 4.0 else 0.0) + (0.8 if pvel.length() < 1.0 else 0.0)
				"summon": v = 3.6 if own < 4 else 0.2
				"pull": v = 3.8 if dp > 5.0 else (1.0 if dp > 3.0 else 0.05)
				"curse": v = 0.3 if m.p_freeze > 0.0 or m.p_amp > 0.0 or m.p_slow > 0.0 else 2.6
				"charge": v = 3.6 if dp > 3.0 and dp < 9.0 and m._los(bp, m.ppos) else 0.1
			if String(m.boss.get("lsp", "")) == s:
				v *= 0.4
			v *= m.rng.randf_range(0.6, 1.4)
			if v > bs:
				bs = v
				best = s
	m.boss["lsp"] = best
	return best

## 主が殴る相手：主人公が遠く、護衛が目の前にいれば護衛
func boss_foe(l: float) -> Variant:
	if l < 3.4:
		return null
	var best = null
	var bd := 2.5
	for b in m.mact:
		if not b["dead"] and not b.has("remote"):
			var d: float = Vector2(b["p"]).distance_to(m.boss["p"])
			if d < bd:
				bd = d
				best = b
	return best
