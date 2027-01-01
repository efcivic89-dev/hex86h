extends RefCounted
## 高低差の狩り：崖の上と下で目が合ったときの、敵と主人公の動き。
## 　見つめる（いっせいに首を傾ける）→ 叫ぶ → 這い降りる／飛びおりる／回りこむ／上から撃つ
## 　骸の鎖（近接の武器なら最初から使える。崖の上の敵を引きずり落とす）・見張りの鐘・後ろをついてくる足音・崖のふちの人影
const DH := 0.5                # これより高さが違えば「崖の上と下」
const SEE := 13.0
const CH_R := 9.0              # 鎖が届く距離
const CH_CD := 6.0
const LEAPER := ["wolf", "spider", "bat", "fallen", "ghoul", "zombie", "berserker", "assassin", "phantomblade", "duelist", "crawler", "imp", "yeti", "brute", "gargoyle", "blinker", "scorp"]
var m
var st := {}                   # 敵の番号 -> いまの動き
var nx := {}                   # 敵の番号 -> 次に調べる時刻
var cool := {}                 # 敵の番号 -> 撃つのをやめて休む終わりの時刻
var air := {}                  # 敵の番号 -> 宙に浮いている高さ（見た目）
var pack_t := 0.0              # この時刻に、見つめていた者たちがいっせいに動く
var scream_t := 0.0
var eyes := 0.0                # 見られている強さ 0-1（画面と音の演出に使う）
var n_eye := 0
var ch_cd := 0.0               # 鎖の待ち時間
var ch := {}                   # 鎖の絵 {a, i, t}
var bells: Array = []          # 見張りの鐘 [{p, on, sw 揺れ, cd, h 鎮めかけ, w 人影を出したか}]
var bk := ""
var tip := false
var tip2 := false
var stat := {"stare": 0, "crawl": 0, "leap": 0, "snipe": 0, "flank": 0, "chain": 0, "bell": 0}
var ft := 30.0                 # 足音がついてくるまで
var fs := {}
var hint_n := 0
var fl := {}                   # 回りこみ中 敵の番号 -> [時刻, 場所]
var no_way := {}
var gu_t := 0.0

func _init(main) -> void:
	m = main

# ================================================= 気づかれた合図
## 集団に1つだけ。最初に気づいた者のまわりで、いちばん強い敵（親玉）の頭の上に出す
var nt := {}                   # 敵の番号 -> 気づいている間の、最後の時刻
var mk: Array = []             # 出ている目印 [{i, t, big}]
var mk_snd := 0.0
func aware(i: int) -> void:
	var t: float = m.t_total
	var o: float = float(nt.get(i, -99.0))
	nt[i] = t
	if t - o < 12.0:
		return
	var p: Vector2 = m.e_pos[i]
	var best := i
	var bs := _power(i)
	var known := false
	for e in m.query(p, 7.5):
		if e == i or m.e_alive[e] != 1:
			continue
		if t - float(nt.get(e, -99.0)) < 12.0:
			known = true             # 仲間がもう気づいている＝同じ集団
			continue
		if m.e_pos[e].distance_to(m.ppos) > 16.0:
			continue
		nt[e] = t
		var w := _power(e)
		if w > bs * 1.05:
			bs = w
			best = e
	if known or mk.size() >= 4:
		return
	mk.append({"i": best, "t": 0.0, "big": m.e_el.size() > best and m.e_el[best] == 1})
	stat["mark"] = int(stat.get("mark", 0)) + 1
	if t > mk_snd:
		mk_snd = t + 0.6
		_p("alert", 0.0 if not mk[-1]["big"] else 2.0, 1.0 if not mk[-1]["big"] else 0.84)

func _power(i: int) -> float:
	return m.e_max[i] * (4.0 if m.e_el.size() > i and m.e_el[i] == 1 else 1.0) * (1.6 if m.e_mod[i] > 0 else 1.0)

func _marks(n: Node2D) -> void:
	for k in mk:
		var i: int = k["i"]
		if m.e_alive[i] != 1:
			continue
		var t: float = k["t"]
		var big: bool = k["big"]
		var c: Vector2 = m.top_of(_vis(i), 2.45 if big else 2.2, 104.0 if big else 90.0)
		if c.x < -5000.0:
			continue
		# 画面の外にいるときは、画面のふちに出して方向を知らせる
		var vr: Rect2 = m.get_canvas_transform().affine_inverse() * m.get_viewport().get_visible_rect().grow_individual(-70.0, -90.0, -70.0, -150.0)
		c = c.clamp(vr.position, vr.end)
		# とび出して、少しゆれて、上へ消える
		var z := (1.0 + 0.55 * exp(-t * 9.0) * cos(t * 26.0)) * clampf(t / 0.06, 0.0, 1.0) * (1.35 if big else 1.0) * 1.75 / maxf(0.3, m.get_canvas_transform().get_scale().x)
		var al := clampf((1.0 - t) / 0.25, 0.0, 1.0)
		c.y -= 10.0 * clampf((t - 0.7) / 0.3, 0.0, 1.0)
		if m.glow_tex != null:
			var g := 46.0 * z
			n.draw_texture_rect(m.glow_tex, Rect2(c - Vector2(g, g), Vector2(g, g) * 2.0), false, Color(1.0, 0.12, 0.04, 0.75 * al))
		n.draw_set_transform(c, 0.10 * exp(-t * 6.0) * sin(t * 40.0), Vector2(z, z))
		# 折れた骨の刃のような「！」
		var a := PackedVector2Array([Vector2(-5.5, -25), Vector2(1.5, -28), Vector2(6.0, -23), Vector2(2.4, 1), Vector2(-2.0, 2)])
		var b := PackedVector2Array([Vector2(0.2, 5.5), Vector2(4.6, 10), Vector2(0.2, 14.8), Vector2(-4.2, 10)])
		for q in [a, b]:
			var o: PackedVector2Array = q.duplicate()
			o.append(q[0])
			n.draw_polyline(o, Color(0.03, 0.0, 0.0, al), 6.0, true)
			n.draw_colored_polygon(q, Color(1.0, 0.80, 0.30, al) if big else Color(1.0, 0.20, 0.10, al))
			n.draw_polyline(o, Color(1.0, 0.94, 0.80, al), 1.3, true)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func reset() -> void:
	nt.clear()
	mk.clear()
	fl.clear()
	no_way.clear()
	st.clear()
	nx.clear()
	cool.clear()
	air.clear()
	ch = {}
	bk = ""
	bells.clear()
	fs = {}
	eyes = 0.0
	n_eye = 0
	_lit_off(true)

func _p(nm: String, db: float = 0.0, pit: float = 1.0) -> void:
	if m.snd != null:
		m.snd.play(nm, db, pit)

func _at(nm: String, p: Vector2, pit: float = 1.0, gain: float = 0.0) -> void:
	if m.snd != null and p.distance_to(m.ppos) < 20.0:
		m.snd.play(nm, gain - p.distance_to(m.ppos) * 0.9, pit)

func rise(p: Vector2) -> float:          # 主人公より、どれだけ高いか
	return m.terr.ground(p) - m.terr.ground(m.ppos)

func cliff(x: float, y: float) -> bool:
	var i: int = m.terr.i_at(x, y)
	return i >= 0 and m.terr.any and m.terr.tt[i] == 1 and not m.blk.has(i)

func pass_ok(x: float, y: float) -> bool:       # 崖も通れる動き（這う・跳ぶ・引かれる）
	return m.walkable(x, y) or cliff(x, y)

## 間にあるのが崖・水だけなら見える（壁や建物は見えない）
func sight(a: Vector2, b: Vector2) -> bool:
	var k := int(a.distance_to(b) / 0.4) + 1
	for i in range(1, k + 1):
		var q := a.lerp(b, float(i) / float(k))
		if not (m.flyable(q.x, q.y) or cliff(q.x, q.y)):
			return false
	return true

func ranged() -> bool:
	return m.attack_range() > 5.0

## 主人公の攻撃が届くか：弓・杖なら、崖の上や下も狙える
func aim_ok(tp: Vector2) -> bool:
	return m._los(m.ppos, tp) or (m.terr.hills and ranged() and sight(m.ppos, tp))

## 高さによる強弱：下から上は半分、上から下は強い。下から撃たれた敵は、隠れずに降りてくる
func edge(i: int) -> float:
	if not m.terr.hills or m.mode != "" or i >= m.e_pos.size():
		return 1.0
	var h := rise(m.e_pos[i])
	if absf(h) < DH or m._los(m.ppos, m.e_pos[i]):
		return 1.0
	if h < 0.0:
		if not tip2:
			tip2 = true
			m.talk.sys("高い所から撃つと、与えるダメージが25%増える", "info")
		return 1.25
	provoke(i)
	if hint_n < 1:
		hint_n += 1
		m.talk.sys("下から上への攻撃は、威力が半分。撃たれた敵は降りてくる", "info")
	return 0.5

func provoke(i: int) -> void:
	if m.is_guest() or m.e_spd[i] <= 0.1:
		return
	var s = st.get(i)
	if s == null:
		if float(cool.get(i, 0.0)) < m.t_total + 0.01 or m.e_rng[i] > 0.0:
			_stare(i, 0.25)
			st[i]["mad"] = true
	elif String(s["k"]) == "stare" or String(s["k"]) == "snipe":
		s["mad"] = true
		s["end"] = minf(float(s["end"]), m.t_total + 0.25)
		s["k"] = "stare"

func _stare(i: int, sec: float) -> void:
	var t: float = m.t_total
	if pack_t < t:
		pack_t = t + sec
	st[i] = {"k": "stare", "t0": t, "end": maxf(t + 0.2, minf(pack_t, t + sec)) + randf() * 0.12, "mad": false}
	stat["stare"] += 1
	aware(i)
	for b in bells:
		if b["on"] and Vector2(b["p"]).distance_to(m.e_pos[i]) < 15.0 and t > float(b["cd"]):
			_toll(b)

func _count(k: Array) -> int:
	var n := 0
	for i in st:
		if k.has(String(st[i]["k"])):
			n += 1
	return n

# ================================================= 敵の1歩。true なら、いつもの行動はしない
func foe(i: int, p: Vector2, l: float, sp: float, sdt: float) -> bool:
	if not m.terr.hills or m.mode != "":
		return false
	if fl.has(i):       # 回りこむはずが進めていなければ、崖を降りる
		if m.t_total - float(fl[i][0]) > 1.6:
			if p.distance_to(fl[i][1]) < 1.0:
				cool.erase(i)
				nx.erase(i)
				no_way[i] = m.t_total + 20.0
				fl.erase(i)
			else:
				fl[i] = [m.t_total, p]
				if float(cool.get(i, 0.0)) < m.t_total:
					fl.erase(i)
	if st.has(i):
		return _run(i, st[i], p, l, sp, sdt)
	if l > SEE or float(nx.get(i, 0.0)) > m.t_total:
		return false
	nx[i] = m.t_total + 0.45 + 0.02 * float(i % 9)
	if sp <= 0.1 or m._in_village() or float(cool.get(i, 0.0)) > m.t_total:
		return false
	var h := rise(p)
	if absf(h) < DH or m._los(p, m.ppos) or not sight(p, m.ppos):
		return false
	# 仲間がもう動きだしているなら、短く見つめて続く
	_stare(i, 1.5 if _count(["crawl", "leap", "air"]) == 0 else 0.7)
	return true

func _free(i: int, stun: float) -> void:
	st.erase(i)
	air.erase(i)
	m.e_stun[i] = maxf(m.e_stun[i], stun)
	m.tac.f_ch[i] = m.t_total + 12.0      # 降りたあとは、しばらく追い続ける
	nx[i] = m.t_total + 1.5

func _run(i: int, s: Dictionary, p: Vector2, l: float, sp: float, sdt: float) -> bool:
	var t: float = m.t_total
	var d: Vector2 = m.ppos - p
	m.e_mv[i] = 0
	if m._in_village() or l > 22.0:
		if m.walkable(p.x, p.y):
			_free(i, 0.0)
			return false
	match String(s["k"]):
		"stare":
			m.e_face[i] = d.angle()
			if t < float(s["end"]):
				return true
			if absf(rise(p)) < DH or m._los(p, m.ppos):
				_free(i, 0.0)
				return false
			if not sight(p, m.ppos) and not bool(s["mad"]):
				_free(i, 0.0)
				return false
			if t > scream_t:
				scream_t = t + 5.0
				_at(["shriek", "growl", "roar"][randi() % 3], p, randf_range(0.65, 0.9), 5.0)
				m.shake = maxf(m.shake, 0.18)
			_decide(i, s, p, l)
			return st.has(i)
		"crawl":
			_crawl(i, s, p, d, sp, sdt)
			return st.has(i)
		"edge":        # ふちまで走ってから跳ぶ
			var u := d.normalized()
			var q := p + u * sp * 1.25 * sdt
			m.e_face[i] = u.angle()
			if m.walkable(q.x, q.y):
				m.e_pos[i] = q
				m.e_mv[i] = 1
				if m._los(q, m.ppos) or t > float(s["end"]):
					_free(i, 0.0)
				return st.has(i)
			var to := _land(p)
			if to == Vector2.INF:
				s["k"] = "crawl"
				s["end"] = t + 9.0
				return true
			s["k"] = "leap"
			s["a"] = p
			s["b"] = to
			s["t0"] = t
			s["h"] = m.terr.ground(p)
			_at("bone", p, 0.7, 3.0)
			m.sparks(p + u * 0.4, Color(0.35, 0.30, 0.26), 8, 2.0)      # ふちから小石が落ちる
			m.add_ring(to, 1.25, 1.05, Color(0.9, 0.12, 0.08))            # 落ちてくる場所
			stat["leap"] += 1
			return true
		"leap":
			var w := (t - float(s["t0"]) - 0.5) / 0.55
			m.e_face[i] = (Vector2(s["b"]) - p).angle() if w < 0.9 else d.angle()
			if w <= 0.0:       # 身をかがめる（よける間）
				return true
			if w < 1.0:
				var q: Vector2 = Vector2(s["a"]).lerp(s["b"], w)
				m.e_pos[i] = q
				air[i] = lerpf(float(s["h"]), m.terr.ground(s["b"]), w * w) + sin(w * PI) * 1.1 - m.terr.ground(q)
				m.e_mv[i] = 1
				return true
			m.e_pos[i] = s["b"]
			_at("quake", s["b"], 1.4, -2.0)
			m.sparks(s["b"], Color(0.42, 0.36, 0.30), 14, 3.5)
			m.add_ring(s["b"], 1.3, 0.35, Color(0.55, 0.46, 0.36))
			m.shake = maxf(m.shake, 0.22)
			if l < 1.25:
				m._enemy_hit(m.e_type[i], m.e_dmg[i] * 1.2)
			_free(i, 0.75)       # 着地のすきに、近接が踏みこめる
			return true
		"snipe":
			_snipe(i, s, p, d, l, sp, sdt)
			return st.has(i)
		"drag":
			var g: Vector2 = Vector2(s["b"]) - p
			var stp := 15.0 * sdt
			m.e_face[i] = d.angle()
			if g.length() <= stp or t > float(s["end"]):
				m.e_pos[i] = s["b"]
				_at("hit", s["b"], 0.75, 2.0)
				m.sparks(s["b"], Color(0.42, 0.36, 0.30), 10, 3.0)
				m.shake = maxf(m.shake, 0.25)
				_free(i, 1.3)
				m.deal(i, m.rng.randf_range(float(m.pst["dMin"]), float(m.pst["dMax"])) * 1.4 * (1.0 + float(m.pst["ed"]) / 100.0), "phys")      # 叩きつける
				return true
			m.e_pos[i] = p + g.normalized() * stp
			var k := clampf(1.0 - g.length() / maxf(0.1, float(s["l"])), 0.0, 1.0)
			air[i] = maxf(0.0, lerpf(float(s["h"]), m.terr.ground(s["b"]), k) + 0.5 * sin(k * PI) - m.terr.ground(m.e_pos[i]))
			return true
	return true

func _agile(i: int) -> bool:
	var t: String = m.mon_types[m.e_type[i]]
	var b := String(m.v25.stage.A4.MonVar.BASE.get(t, t)) if m.v25 != null and m.v25.stage != null else t
	return LEAPER.has(b) or LEAPER.has(t) or i % 3 == 0

func _decide(i: int, s: Dictionary, p: Vector2, l: float) -> void:
	var up := rise(p) > 0.0
	if m.e_rng[i] > 0.0 and not bool(s["mad"]) and _count(["snipe"]) < 2:
		s["k"] = "snipe"
		s["n"] = 0
		s["end"] = m.t_total + 9.0
		s["cd"] = m.t_total + 0.5
		stat["snipe"] += 1
		return
	# 道のりが近い者は、消えて、うしろから回りこむ
	var way: int = m.nv.steps(p)
	var busy := _count(["crawl", "edge", "leap"])
	if way > 0 and way < 44 and float(no_way.get(i, 0.0)) < m.t_total and (busy >= 3 or i % 4 == 1):
		stat["flank"] += 1
		_free(i, 0.0)
		cool[i] = m.t_total + 9.0
		nx[i] = m.t_total + 9.0
		fl[i] = [m.t_total, p]
		_at("step_wet", p, 0.9, 2.0)
		return
	if busy >= 4 and m.t_total - float(s["t0"]) < 4.0:       # 順番を待つ。見つめたまま、首だけが動く
		s["end"] = m.t_total + 0.7 + randf() * 0.6
		return
	if up and _agile(i) and l < 11.0:
		s["k"] = "edge"
		s["end"] = m.t_total + 4.0
	else:
		s["k"] = "crawl"
		s["end"] = m.t_total + 11.0
		stat["crawl"] += 1

## 跳びおりる場所：主人公の少し手前
func _land(p: Vector2) -> Vector2:
	var u: Vector2 = (p - m.ppos).normalized()
	for r in [1.5, 2.1, 2.8, 3.6, 1.0]:
		for a in [0.0, 0.5, -0.5, 1.0, -1.0]:
			var q: Vector2 = m.ppos + u.rotated(a) * float(r)
			if m.walkable(q.x, q.y) and not m.in_vr(q) and absf(rise(q)) < DH and q.distance_to(p) < 7.5 and m._los(q, m.ppos):
				return q
	return Vector2.INF

## 崖を這って降りる（登る）
func _crawl(i: int, s: Dictionary, p: Vector2, d: Vector2, sp: float, sdt: float) -> void:
	var on := cliff(p.x, p.y)
	var u := d.normalized()
	if on:       # 崖の途中では、まっすぐ降りきる
		u = Vector2(s.get("u", u))
	elif not s.has("u") or not s.has("c"):
		s["u"] = u
	if not on and s.has("c") and m.walkable(p.x, p.y):
		# 降りきった
		_free(i, 0.45)
		return
	var v := sp * (0.62 if on else 1.0) * sdt
	var q := p + u * maxf(v, 0.02)
	if m.t_total > float(s["end"]):
		var f: Vector2 = m._safe_pos(p)
		m.e_pos[i] = f
		_free(i, 0.3)
		cool[i] = m.t_total + 1.2
		return
	if pass_ok(q.x, q.y) and not m.in_vr(q):
		m.e_pos[i] = q
		m.e_mv[i] = 1
		m.e_face[i] = u.angle()
		if cliff(q.x, q.y):
			if not s.has("c"):
				s["c"] = true
				s["u"] = u
				_at("bone", q, 0.8, 4.0)
				m.sparks(q, Color(0.35, 0.30, 0.26), 8, 1.6)
			elif randf() < 0.10:
				_at("bone", q, randf_range(1.1, 1.6), -3.0)
				m.sparks(q, Color(0.32, 0.27, 0.23), 3, 1.4)
		elif not on and m._los(q, m.ppos):
			_free(i, 0.0)
	elif on:
		# 途中でふさがっていたら、少し向きを変える
		s["u"] = u.rotated(0.6 if i % 2 == 0 else -0.6)
	else:
		_free(i, 0.0)
		cool[i] = m.t_total + 1.2

## 上（下）から撃つ。赤い線が見えたら、少しあとに飛んでくる
func _snipe(i: int, s: Dictionary, p: Vector2, d: Vector2, l: float, sp: float, sdt: float) -> void:
	m.e_face[i] = d.angle()
	if m.t_total > float(s["end"]) or int(s["n"]) >= 3 or l > 12.5 or not sight(p, m.ppos) or m._los(p, m.ppos):
		_free(i, 0.0)
		if sight(p, m.ppos) and not m._los(p, m.ppos):       # 撃ち終えたら、降りてくる
			_stare(i, 0.3)
			st[i]["mad"] = true
		return
	var q := p + d.normalized() * sp * sdt
	if l > 7.0 and m.walkable(q.x, q.y):
		m.e_pos[i] = q
		m.e_mv[i] = 1
	var left: float = float(s["cd"]) - m.t_total
	if left < 0.75:
		s["aim"] = true
		m.e_mv[i] = 2 if left < 0.25 else 0
	if left <= 0.0:
		s["n"] = int(s["n"]) + 1
		s["cd"] = m.t_total + maxf(1.9, m.e_acd[i] * 1.6)
		s["aim"] = false
		var k: int = m.eprojs.size()
		m._enemy_shoot(i, d, l)
		for z in range(k, m.eprojs.size()):
			m.eprojs[z]["hi"] = true
			m.eprojs[z]["dmg"] = float(m.eprojs[z]["dmg"]) * 0.65

# ================================================= 骸の鎖
func has_chain() -> bool:
	return not ranged()

func _ch_ok(q: Vector2) -> bool:
	return q.distance_to(m.ppos) <= CH_R and (m._los(m.ppos, q) or sight(m.ppos, q))

func ch_target(aim: Vector2) -> int:
	var h: int = m.hover_e
	if h >= 0 and m.e_alive[h] == 1 and _ch_ok(m.e_pos[h]):
		return h
	var best := -1
	var bs := 99.0
	var u: Vector2 = (aim - m.ppos).normalized()
	for i in m.query(m.ppos, CH_R):
		if m.e_alive[i] != 1 or m.e_spd[i] <= 0.05:
			continue
		var q: Vector2 = m.e_pos[i]
		var d: Vector2 = q - m.ppos
		var c := d.length() * 0.35 + (1.0 - u.dot(d.normalized())) * 3.0
		if absf(rise(q)) > DH:
			c -= 2.5           # 崖の上の敵を優先
		elif d.length() < 2.2:
			c += 4.0
		if c < bs and _ch_ok(q):
			bs = c
			best = i
	return best

func chain(aim: Vector2, force: int = -1) -> bool:
	if not has_chain():
		m.say("骸の鎖は、近接の武器を持つと使える（弓や杖は、崖の上も狙える）")
		return false
	if ch_cd > 0.0 or m.p_freeze > 0.0 or not m.p_pull.is_empty() or m._in_village() or m.leap_t > 0.0:
		return false
	var i := force if force >= 0 else ch_target(aim)
	# 主には、自分が飛びこむ
	if i < 0 or (m.hover_e < 0 and force < 0 and not m.boss.is_empty() and m.boss["alive"] and aim.distance_to(m.boss["p"]) < 2.2):
		if not m.boss.is_empty() and m.boss["alive"] and Vector2(m.boss["p"]).distance_to(m.ppos) < CH_R and m._los(m.ppos, m.boss["p"]):
			ch_cd = CH_CD
			ch = {"a": 0.0, "i": -2, "t": 0.6}
			m.p_pull = {"i": -1, "t": 0.9}
			_p("chain", 6.0, 0.8)
			return true
		if i < 0:
			m.say("鎖の届く所に、敵がいない")
			m.sfx("err")
			return false
	ch_cd = CH_CD
	stat["chain"] += 1
	var q: Vector2 = m.e_pos[i]
	var u: Vector2 = (q - m.ppos).normalized()
	m.face = m.face_of(m.ppos, u)
	m.swing_t = 0.25
	m.anim("")
	m.moving = false
	ch = {"a": 0.0, "i": i, "t": 0.75}
	_p("chain", 6.0, 0.75)
	_p("swing_big", 0.0, 0.8)
	if m.is_guest():
		# 参加者：敵の位置はホストが決めるので、傷を負わせて呼びよせる
		m.strike(i, 1.4, 2.0)
		return true
	var to: Vector2 = m.ppos + u * 1.35
	if not m.walkable(to.x, to.y) or absf(rise(to)) > DH:
		to = m.ppos
	st[i] = {"k": "drag", "b": to, "l": q.distance_to(to), "h": m.terr.ground(q), "end": m.t_total + 1.1, "mad": true}
	m.e_stun[i] = 0.0
	if absf(rise(q)) > DH:
		_at("shriek", q, 1.1, 2.0)
	return true

## オート：崖の上の敵は、鎖で引きずり落とす
func auto() -> bool:
	if not m.terr.hills or m.mode != "" or not has_chain() or ch_cd > 0.0:
		return false
	for i in m.query(m.ppos, CH_R - 0.5):
		if m.e_alive[i] == 1 and absf(rise(m.e_pos[i])) > DH and not m._los(m.ppos, m.e_pos[i]) and sight(m.ppos, m.e_pos[i]) and (not st.has(i) or String(st[i]["k"]) in ["stare", "snipe"]):
			return chain(m.e_pos[i], i)
	return false

# ================================================= 見張りの鐘
func _bells_new() -> void:
	bells.clear()
	if m.mode != "" or not m.terr.hills:
		return
	var l: Array = m.terr.tops.duplicate()
	l.sort_custom(func(a, b): return a[1] == "spiral" and b[1] != "spiral")
	for q in l:
		if bells.size() >= 3:
			break
		var p: Vector2 = m.terr.fix(Vector2(q[0]) + Vector2(-1.3, 0.9))
		if p.distance_to(m.boss_c) < 9.0 or m.terr.ground(p) < DH:
			continue
		bells.append({"p": p, "on": true, "sw": 0.0, "cd": 0.0, "h": 0.0, "w": false})

func _toll(b: Dictionary) -> void:
	b["cd"] = m.t_total + 45.0
	b["sw"] = 3.6
	_p("bell", 3.0, 0.62)
	m.shake = maxf(m.shake, 0.2)
	m.talk.sys("丘の鐘が鳴った――上の者たちが、あなたに気づいた", "danger")
	if not tip:
		tip = true
		m.talk.sys("登って鐘に触れつづけると、鎮められる（宝が出て、まわりの地図が分かる）", "info")
	if m.is_guest():
		return
	for i in m.query(b["p"], 13.0):
		if m.e_alive[i] == 1:
			nx[i] = 0.0
			m.tac.f_ch[i] = m.t_total + 14.0

func _quiet(b: Dictionary) -> void:
	b["on"] = false
	stat["bell"] += 1
	var p: Vector2 = b["p"]
	_p("bell", 4.0, 0.45)
	_p("break", 2.0, 0.7)
	m.blackout_t = maxf(m.blackout_t, 1.6)
	m.shake = maxf(m.shake, 0.35)
	m.sparks(p, Color(0.8, 0.65, 0.35), 24, 4.0)
	fs = {"thanks": m.t_total + 2.4, "p": p}
	for k in 2:
		m.ground.append({"p": p + Vector2.from_angle(float(k) * PI + 0.5) * 0.9, "item": m.Items.gen(m.rng, m.area_lvl + 2, {"mf": float(m.pst.get("mf", 0.0)) + 80.0, "minRar": "rare" if k == 0 else "magic"})})
	m.loot.append({"p": p + Vector2(0.3, 0.9), "kind": "gold", "amt": int(round(m.rng.randf_range(30.0, 60.0) * (1.0 + float(m.area_lvl) * 0.5)))})
	for y in range(-20, 21):
		for x in range(-20, 21):
			var ix := int(p.x) + x
			var iy := int(p.y) + y
			if x * x + y * y <= 400 and ix >= 0 and iy >= 0 and ix < m.MW and iy < m.MH:
				m.map_ex[iy * m.MW + ix] = 1
	m.mm_dirty = true
	m.talk.sys("鐘は沈黙した。まわりの地形が分かった", "luck")

# ================================================= 毎フレーム
func tick(dt: float) -> void:
	ch_cd = maxf(0.0, ch_cd - dt)
	for k in range(mk.size() - 1, -1, -1):
		mk[k]["t"] = float(mk[k]["t"]) + dt
		if float(mk[k]["t"]) > 1.0:
			mk.remove_at(k)
	if m.is_guest() and not m._in_village():       # 参加者は敵の頭脳を動かさないので、見た目から判断する
		gu_t -= dt
		if gu_t <= 0.0:
			gu_t = 0.3
			for i in m.query(m.ppos, 11.0):
				if m.e_alive[i] == 1 and (nt.has(i) or m._los(m.ppos, m.e_pos[i])):
					aware(i)
	if not ch.is_empty():
		ch["a"] = float(ch["a"]) + dt
		if float(ch["a"]) > float(ch["t"]):
			ch = {}
	for i in st.keys():
		if m.e_alive[i] != 1:
			st.erase(i)
			air.erase(i)
	var kk := "%s|%d|%d|%s" % [m.mode, m.diff, m.floor_no, m.terr.tops[0][0] if not m.terr.tops.is_empty() else ""]
	if kk != bk:
		bk = kk
		_bells_new()
	n_eye = 0
	for i in st:
		if String(st[i]["k"]) in ["stare", "snipe"]:
			n_eye += 1
	var fear: int = int(m.gs.get("fear", 2))
	var vil: bool = m._in_village() or m.title_open
	var e0 := eyes
	eyes = move_toward(eyes, 0.0 if vil else clampf(0.35 + 0.16 * float(n_eye), 0.0, 1.0) if n_eye > 0 else 0.0, dt * (2.2 if n_eye > 0 else 0.7))
	# 見つめられている間、音楽が引いて、心臓の音だけになる
	var mb := AudioServer.get_bus_index("MUS")
	if mb >= 0 and (eyes > 0.0 or e0 > 0.0):
		AudioServer.set_bus_volume_db(mb, linear_to_db(maxf(0.0001, float(m.gs["musv"]))) - 20.0 * eyes)
	if eyes > 0.3 and e0 <= 0.3:
		_p("heart", 2.0, 0.9)
		if has_chain() and not bool(m.gs.get("tipch", false)):
			m.gs["tipch"] = true
			m._gs_save()
			m.talk.sys("［%s］骸の鎖：崖の上の敵を、足もとへ引きずり落とす" % ("鎖" if m.tab_on() else "F"), "info")
	for b in bells:
		b["sw"] = maxf(0.0, float(b["sw"]) - dt)
		var d: float = Vector2(b["p"]).distance_to(m.ppos)
		if not b["on"]:
			continue
		if not b["w"] and d < 12.5 and d > 6.0 and fear > 0 and not vil and rise(b["p"]) > DH:
			b["w"] = true
			_watchers(b["p"])
		if d < 1.7 and not vil:
			if float(b["h"]) <= 0.0:
				_p("chant", -4.0, 0.8)
			b["h"] = float(b["h"]) + dt
			b["sw"] = maxf(float(b["sw"]), 0.4)
			if float(b["h"]) >= 1.6:
				_quiet(b)
		else:
			b["h"] = maxf(0.0, float(b["h"]) - dt * 2.0)
	if fs.has("thanks") and m.t_total > float(fs["thanks"]):
		_p("whisper", 5.0, 0.8)
		m.say("背後で、誰かが礼を言った。……誰も、いない", 3.5)
		fs = {}
	_steps(dt, fear, vil)

## 丘のふちに並んで、じっと見おろす人影。近づくか、しばらくすると、いっせいに消える
func _watchers(top: Vector2) -> void:
	if m.v25 == null or m.v25.stage == null or m.v25.stage.ter == null:
		return
	var tr = m.v25.stage.ter
	var u: Vector2 = (m.ppos - top).normalized()
	var e := top
	for k in 40:
		var q := top + u * float(k) * 0.3
		if not m.walkable(q.x, q.y):
			break
		e = q
	var s := u.orthogonal()
	var n := 0
	for k in [0, 1, -1, 2, -2]:
		var q: Vector2 = e + s * float(k) * 1.25 - u * 0.25
		if m.walkable(q.x, q.y) and m.terr.ground(q) > m.terr.ground(m.ppos) + DH:
			tr._add("ledge", ["ev_shadow", "ev_wander", "ev_shadow", "x_smile", "ev_shadow"][absi(k) if k >= 0 else 2 - k], q, 7.0, {"n": n})
			n += 1
	if n > 0:
		_at("eerie", e, 0.7, 6.0)

## 後ろをついてくる足音：歩くと鳴り、止まると、一歩だけ遅れて止まる
func _steps(dt: float, fear: int, vil: bool) -> void:
	if fs.has("thanks"):
		return
	if fs.is_empty():
		ft -= dt * (1.0 if fear > 0 else 0.4)
		if ft <= 0.0:
			ft = [randf_range(120, 180), randf_range(75, 120), randf_range(45, 80)][clampi(fear, 0, 2)]
			if not vil and m.php > 0.0 and m.query(m.ppos, 7.0).is_empty() and n_eye == 0 and m.boss.get("tele", 0.0) == 0.0:
				fs = {"t": 0.0, "n": 0, "c": 0.0, "mv": false, "late": 0, "life": randf_range(9.0, 14.0)}
		return
	fs["t"] = float(fs["t"]) + dt
	fs["c"] = float(fs["c"]) - dt
	var near := clampf(float(fs["t"]) / 9.0, 0.0, 1.0)       # だんだん近づく
	if m.moving or m.kb_move:
		if float(fs["c"]) <= 0.0:
			fs["c"] = 0.40
			_p("step_wet", 6.0 + 8.0 * near, 0.72)
		fs["mv"] = true
		fs["late"] = 0
	elif bool(fs["mv"]) and float(fs["c"]) <= -0.25:
		fs["c"] = 0.55
		fs["late"] = int(fs["late"]) + 1
		_p("step_wet", 9.0 + 8.0 * near, 0.62)
		if int(fs["late"]) >= 2:
			fs["mv"] = false
			if near > 0.7:
				_p("breath", 6.0, 0.8)
				if fear == 2 and m.v25 != null and m.v25.stage != null and m.v25.stage.ter != null and m.v25.stage.ter.ph.is_empty():
					m.v25.stage.ter.haunt("behind")
				fs = {}
				return
	if float(fs["t"]) > float(fs["life"]) or vil:
		fs = {}

# ================================================= 絵（画面に重ねる）
func draw(n: Node2D) -> void:
	_marks(n)
	var t: float = m.t_total
	_lit_off()
	for i in st:
		var s: Dictionary = st[i]
		if not (String(s["k"]) in GLARE):
			continue
		var q: Vector2 = m.e_pos[i]
		if q.distance_to(m.ppos) > 15.0:
			continue
		var c := Vector2(-6000, -6000)
		if lit.has(i):           # 目は3Dで顔に付いている。ここでは、狙う光の始まりだけ使う
			c = m.v25.proj3(lit[i]["c"])
		else:                    # 3Dの体がない画質：体の見た目の位置から出す
			c = m.top_of(_vis(i), 1.62, 62.0) + Vector2(0, -45.0 * float(air.get(i, 0.0)))
			if c.x < -5000.0:
				continue
			var a := _glare(i, s)
			if m.glow_tex != null:
				for z in [-3.2, 3.2]:
					var e := c + Vector2(z, 0)
					n.draw_texture_rect(m.glow_tex, Rect2(e - Vector2(9, 9), Vector2(18, 18)), false, Color(1.0, 0.10, 0.05, 0.75 * a))
					n.draw_circle(e, 1.5, Color(1.0, 0.75, 0.55, a))
		if c.x > -5000.0 and String(s["k"]) == "snipe" and bool(s.get("aim", false)):
			var w := clampf(1.0 - (float(s["cd"]) - t) / 0.75, 0.0, 1.0)
			n.draw_line(c, m.top_of(m.ppos, 1.1, 42.0), Color(1.0, 0.12, 0.06, 0.12 + 0.45 * w), 1.0 + 1.5 * w)
	# 鎖
	if not ch.is_empty():
		var i: int = ch["i"]
		var tp: Vector2 = m.boss["p"] if i == -2 else m.e_pos[i]
		var a: Vector2 = m.top_of(m.ppos, 1.15, 44.0)
		var b: Vector2 = m.top_of(tp, 1.1, 42.0) + Vector2(0, -45.0 * float(air.get(i, 0.0)) if not m.tp_on() else 0.0)
		if a.x > -5000.0 and b.x > -5000.0:
			var out := clampf(float(ch["a"]) / 0.12, 0.0, 1.0)
			b = a.lerp(b, out)
			var d := b - a
			var l := maxf(1.0, d.length())
			var u := d / l
			var al := clampf((float(ch["t"]) - float(ch["a"])) / 0.15, 0.0, 1.0)
			var k := int(l / 9.0) + 1
			for z in k:
				var q := a + u * (float(z) + 0.5) * l / float(k) + u.orthogonal() * sin(float(z) * 0.9 + t * 30.0) * 2.5 * (1.0 - out * 0.6)
				var r := 5.2 if z % 2 == 0 else 3.2
				n.draw_set_transform(q, u.angle(), Vector2(1.0, 0.62 if z % 2 == 0 else 0.35))
				n.draw_arc(Vector2.ZERO, r, 0.0, TAU, 12, Color(0.05, 0.04, 0.04, al), 4.0)
				n.draw_arc(Vector2.ZERO, r, 0.0, TAU, 12, Color(0.72, 0.68, 0.60, al), 1.8)
			n.draw_set_transform(b, u.angle(), Vector2.ONE)
			for z in [-0.6, 0.0, 0.6]:       # 先は骨の爪
				n.draw_line(Vector2.ZERO, Vector2.from_angle(z) * 13.0, Color(0.05, 0.04, 0.04, al), 5.0)
				n.draw_line(Vector2.ZERO, Vector2.from_angle(z) * 13.0, Color(0.88, 0.80, 0.64, al), 2.6)
			n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 鐘を鎮める輪
	for b in bells:
		if float(b["h"]) > 0.0 and b["on"]:
			var c: Vector2 = m.top_of(b["p"], 2.5, 104.0)
			if c.x > -5000.0:
				n.draw_arc(c, 17.0, 0.0, TAU, 40, Color(0, 0, 0, 0.7), 7.0)
				n.draw_arc(c, 17.0, -PI * 0.5, -PI * 0.5 + TAU * float(b["h"]) / 1.6, 40, Color(1.0, 0.82, 0.45), 4.0)
				var f := ThemeDB.fallback_font
				n.draw_string_outline(f, c + Vector2(-60, -26), "鐘を鎮める…", HORIZONTAL_ALIGNMENT_CENTER, 120, 14, 5, Color(0, 0, 0, 0.9))
				n.draw_string(f, c + Vector2(-60, -26), "鐘を鎮める…", HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Color(1.0, 0.85, 0.6))

# ================================================= 赤く光る両目：頭の骨に付けるので、走っても・首を傾けてもずれない
const EyeMap = preload("res://eyemap.gd")
const GLARE := ["stare", "snipe", "edge", "crawl", "leap", "drag"]
const EYE_SH := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform float a = 0.0;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xyz += normalize(-c.xyz) * 0.09;
	c.xy += VERTEX.xy * s;
	POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float px = fwidth(r);
	float h = pow(clamp(1.0 - r, 0.0, 1.0), 2.6);
	float k = 1.0 - smoothstep(max(0.085, px * 1.1), max(0.15, px * 2.4), r);
	ALBEDO = (vec3(1.0, 0.06, 0.02) * h * 1.25 + vec3(1.0, 0.62, 0.42) * k * 1.3) * a;
}"
var lit := {}                  # 敵の番号 -> {n: [左, 右], mat, c: 両目の真ん中, f: 最後に合わせたコマ}
var eye_sh: Shader = null
var eye_qm: QuadMesh = null

## 光の強さ（じわっと付いて、ときどきまばたきする）
func _glare(i: int, s: Dictionary) -> float:
	var t: float = m.t_total
	return clampf((t - float(s.get("t1", s.get("t0", t - 1.0)))) / 0.5, 0.0, 1.0) * (0.0 if fposmod(t * 0.37 + float(i) * 0.31, 1.0) < 0.05 else 1.0)

## 敵の、画面に見えている位置（なめらかに追わせた後のもの）
func _vis(i: int) -> Vector2:
	if m.v25 != null:
		var k := "e%d" % i
		if m.v25.stage != null and m.v25.stage.rigs.has(k):
			return m.v25.stage.rigs[k].get("vis", m.e_pos[i])
		if m.v25.rigs.has(k) and m.v25.hq == false:
			return m.v25.rigs[k].get("vis", m.e_pos[i])
	return m.e_pos[i]

## 合わせられなくなった目（倒れた・遠い・もう見ていない）を消す
func _lit_off(all: bool = false) -> void:
	var fr := Engine.get_process_frames()
	for i in lit.keys():
		if all or fr - int(lit[i]["f"]) > 1:
			for n in lit[i]["n"]:
				if is_instance_valid(n):
					n.queue_free()
			lit.erase(i)

## 体の動きを決めたあとで呼ぶ：頭の骨の今の向きから、両目の位置を合わせる
func _eyes3(i: int, e: Dictionary, s, ter) -> void:
	if s == null or not (String(s["k"]) in GLARE) or not e["rig"]["root"].visible:
		return
	var em: Array = EyeMap.E.get(String(e["nm"]), [])
	if em.is_empty():
		return
	if not e.has("sk"):
		e["sk"] = ter._sk(e["rig"])
	var sk: Skeleton3D = e["sk"]
	if sk == null:
		return
	if not e.has("eb"):
		e["eb"] = sk.find_bone(String(em[0]))
	if int(e["eb"]) < 0:
		return
	if not s.has("t1"):
		s["t1"] = s.get("t0", m.t_total)        # 跳ぶときに t0 が変わっても、光り直さない
	if not lit.has(i):
		if eye_sh == null:
			eye_sh = Shader.new()
			eye_sh.code = EYE_SH
			eye_qm = QuadMesh.new()
		var mt := ShaderMaterial.new()
		mt.shader = eye_sh
		var ns: Array = []
		for k in 2:
			var q := MeshInstance3D.new()
			q.mesh = eye_qm
			q.material_override = mt
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			q.extra_cull_margin = 0.5
			ter.s.root.add_child(q)
			ns.append(q)
		lit[i] = {"n": ns, "mat": mt, "c": Vector3.ZERO, "f": 0}
	var l: Dictionary = lit[i]
	var xf: Transform3D = sk.global_transform * sk.get_bone_global_pose(int(e["eb"]))
	var v: Vector3 = em[1]
	var p0: Vector3 = xf * v
	var p1: Vector3 = xf * Vector3(-v.x, v.y, v.z)
	var z := 0.20 * clampf(p0.distance_to(p1) / 0.075, 0.9, 1.8)
	for k in 2:
		l["n"][k].global_transform = Transform3D(Basis.from_scale(Vector3.ONE * z), p0 if k == 0 else p1)
	l["c"] = (p0 + p1) * 0.5
	l["f"] = Engine.get_process_frames()
	l["mat"].set_shader_parameter("a", _glare(i, s))

## 3D：首の傾き・崖での前のめり・鐘
func pose(i: int, e: Dictionary, ter, dt: float) -> void:
	if e.is_empty():
		return
	var rt: Node3D = e["rig"]["root"]
	var s = st.get(i)
	var k := "" if s == null else String(s["k"])
	var p: Vector2 = m.e_pos[i]
	var tx := 0.0
	if k == "crawl" and cliff(p.x, p.y):
		tx = 1.15 if rise(p + Vector2(s.get("u", Vector2.ZERO)) * 0.5) < rise(p) else -0.75
	elif k == "drag":
		tx = -1.0
	elif k == "leap" and air.has(i):
		tx = 0.55
	if absf(rt.rotation.x - tx) > 0.002:
		rt.rotation.x = lerpf(rt.rotation.x, tx, 1.0 - exp(-10.0 * dt))
	if (k == "stare" or k == "snipe") and rt.visible:
		if not e.has("sk"):
			e["sk"] = ter._sk(e["rig"])
		var q: float = clampf((m.t_total - float(s.get("t0", 0.0)) - 0.55) / 0.10, 0.0, 1.0)       # ぐいっ、と急に傾く
		if e["sk"] != null and q > 0.0:
			ter._turn(e["sk"], "head", 0.12, 0.85 * q * (1.0 if i % 2 == 0 else -1.0), 0.0)
	_eyes3(i, e, s, ter)

func props(sg) -> void:
	for k in bells.size():
		var b: Dictionary = bells[k]
		if Vector2(b["p"]).distance_to(m.ppos) > 26.0:
			continue
		var n: Node3D = sg._obj("hbell%d" % k, "bell", b["p"], 0.0, PI * 0.25, 1.05)
		if n != null:
			var a := minf(1.0, float(b["sw"]) / 1.2)
			n.rotation.z = 0.10 * a * sin(m.t_total * 5.2)
			if not b["on"]:
				n.rotation.x = 0.30          # 傾いて、もう鳴らない
		if b["on"]:
			sg.lights.append([b["p"], Color(1.0, 0.18, 0.08), 1.6 + 2.2 * a_of(b), 6.0, 2.0])

func a_of(b: Dictionary) -> float:
	return minf(1.0, float(b["sw"])) * (0.6 + 0.4 * sin(m.t_total * 9.0))
