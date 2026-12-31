extends RefCounted
## 恐怖イベント：井戸の女・嘆きの石像・霧の巨影・床の大口・血の足跡・儀式・乳母車・偽の村人・手形・オルゴール
## 進み具合は ev（種類 → 状態）に入れる。見た目は stage() で3D、顔の大写しなどは overlay() で画面に描く。

const KINDS := ["well", "statues", "stalker", "maw", "tracks", "ritual", "pram", "mimic", "prints", "musicbox"]
var m                    # main
var ev := {}
var sdt := 0.016
var prints: Array = []   # 画面についた血の手形 [位置(0-1), 角度, 残り時間, 大きさ]
var scare_t := 0.0
var scare_k := ""
var seen_n := {}         # 同じ物が続かないように
var tex := {}

func _init(main) -> void:
	m = main

func reset() -> void:
	ev.clear()
	prints.clear()
	scare_t = 0.0

func busy() -> bool:
	return not ev.is_empty()

func _say(t: String, s: float = 3.0) -> void:
	m.say(t, s, m._ev_kind(t))

func _p(nm: String, db: float = 0.0, pit: float = 1.0) -> void:
	if m.snd != null:
		m.snd.play(nm, db, pit)

func _at(nm: String, p: Vector2, pit: float = 1.0, gain: float = 0.0) -> void:
	if m.snd != null and p.distance_to(m.ppos) < 18.0:
		m.snd.play(nm, gain - p.distance_to(m.ppos) * 1.0, pit)

## 顔の大写し（設定で切れる）
func scare(k: String) -> void:
	_p("sting")
	m.shake = maxf(m.shake, 0.45)
	m.flash = maxf(m.flash, 0.12)
	if bool(m.gs.get("scare", true)):
		scare_k = k
		scare_t = 0.55
		_p("shriek", -2.0)

func _dmg(f: float) -> void:
	m.hurt_player(maxf(4.0, m.pmaxhp * f), "phys")

func _special(p: Vector2, md: String, nm: String, hp: float, spd: float, st: String, t: float, sc: float = 1.1) -> Dictionary:
	var sp := {"p": p, "hp": hp * (1.0 + 0.12 * float(m.area_lvl)) * float(m.Areas.DHP[m.diff]), "state": st, "t": t, "spd": spd, "name": nm, "cd": 0.0, "flash": 0.0, "md": md, "sc": sc, "y": 0.0}
	m.specials.append(sp)
	return sp

func pick() -> String:
	var a: Array = []
	for k in KINDS:
		a.append([float(seen_n.get(k, 0)) + m.rng.randf() * 0.9, k])
	a.sort_custom(func(x, y): return x[0] < y[0])
	return a[0][1]

func fire(k: String) -> bool:
	if ev.has(k) or m._in_village() or m.mode == "cow":
		return false
	var rg: RandomNumberGenerator = m.rng
	match k:
		"well":
			var p: Vector2 = m.ev_near(5.0, 8.0)
			if p.x < 0.0:
				return false
			ev[k] = {"t": 0.0, "p": p, "n": 0}
			_say("ぽちゃん…　古井戸から、水の音がする")
			_at("water", p)
		"statues":
			var l: Array = []
			for q in 3:
				var p2: Vector2 = m.ev_near(6.0, 9.0)
				if p2.x >= 0.0:
					l.append({"p": p2, "a": rg.randf() * TAU, "cd": 0.0, "mv": 0.0})
			if l.size() < 2:
				return false
			ev[k] = {"t": 0.0, "l": l}
			_say("石像が立っている。…さっきまで、あっただろうか　（背を向けると、動く）", 5.0)
			_p("eerie")
		"stalker":
			var a := rg.randf() * TAU
			ev[k] = {"t": 0.0, "a": a, "p": m.ppos + Vector2.from_angle(a) * 11.0, "st": 0, "n": 0, "u": 0.0, "hit": 0, "mv": 0.0}
			_say("霧の中を、とても大きなものが歩いてくる…", 4.0)
			_p("quake", -8.0, 0.7)
			_p("breath")
		"maw":
			ev[k] = {"t": 0.0, "n": 3, "l": []}
			_say("足もとの床が、脈打っている…")
			_p("squish")
		"tracks":
			ev[k] = {"t": 0.0, "d": 11.0, "l": [], "trail": [m.ppos], "s": 0.0}
			_say("ぴた…　ぴた…　血の足跡が、あとをついてくる", 4.0)
			_p("step_wet", 10.0)
		"ritual":
			var p3: Vector2 = m.ev_near(7.0, 10.0)
			if p3.x < 0.0:
				return false
			ev[k] = {"t": 0.0, "p": p3, "s": 0.0}
			_say("暗がりで、祈りの声が重なっている…　儀式を止めろ", 4.5)
		"pram":
			var p4: Vector2 = m.ev_near(8.0, 11.0)
			if p4.x < 0.0:
				return false
			ev[k] = {"t": 0.0, "p": p4, "st": 0, "u": 0.0, "s": 0.0, "a": 0.0, "good": rg.randf() < 0.45}
			_say("きぃ…　きぃ…　誰も押していない乳母車が、近づいてくる", 4.5)
		"mimic":
			var p5: Vector2 = m.ev_near(6.0, 9.0)
			if p5.x < 0.0:
				return false
			ev[k] = {"t": 0.0, "p": p5, "u": 0.0}
			_say("「たすけて…　足を、けがしているの…」", 4.5)
			_at("sob", p5)
		"prints":
			ev[k] = {"t": 0.0, "n": 0}
			_p("knock")
			_say("コン、コン、コン…　すぐそばで、何かを叩く音", 3.0)
		"musicbox":
			ev[k] = {"t": 0.0, "l": [], "go": false}
			for q in 7:
				var i: int = m.ev_spawn(rg.randf_range(4.5, 6.0), float(q) * TAU / 7.0, 1.35)
				if i >= 0:
					m.e_stun[i] = 9.0
					m.e_name[i] = "踊る人形"
					ev[k]["l"].append(i)
			m.blackout_t = maxf(m.blackout_t, 7.4)
			_say("オルゴールが鳴りだした。…鳴り終わる前に、離れて", 4.5)
			_p("musicbox", 3.0)
	seen_n[k] = int(seen_n.get(k, 0)) + 1
	return true

func _prize(p: Vector2, big: bool) -> void:
	m._gold_at(p, 40.0, 110.0, 0.22)
	m._gold_at(p, 40.0, 110.0, 0.22)
	m._item_at(p, 2 if big else 0, 60.0 if big else 20.0, "rare" if big else "magic")

func update(dt: float) -> void:
	scare_t = maxf(0.0, scare_t - dt)
	for i in range(prints.size() - 1, -1, -1):
		prints[i][2] = float(prints[i][2]) - dt
		if float(prints[i][2]) <= 0.0:
			prints.remove_at(i)
	if ev.is_empty():
		return
	if m._in_village():
		reset()
		return
	var rg: RandomNumberGenerator = m.rng
	var pp: Vector2 = m.ppos
	for k in ev.keys():
		var e: Dictionary = ev[k]
		e["t"] = float(e["t"]) + dt
		var t: float = e["t"]
		match k:
			"well":
				if t > 1.6 and int(e["n"]) == 0:
					e["n"] = 1
					_at("breath", e["p"], 0.8, 6.0)
					_say("……誰かが、井戸を登ってくる", 2.5)
				if t > 3.4 and int(e["n"]) == 1:
					e["n"] = 2
					var sp := _special(e["p"], "ev_onryo", "井戸の女", 110.0, 2.5, "rise", 1.7, 1.15)
					sp["y"] = -0.6
					e["sp"] = sp
					_at("shriek", e["p"], 0.85, 4.0)
					_at("water", e["p"], 0.8, 4.0)
				if int(e["n"]) == 2:
					var s2: Dictionary = e["sp"]
					if float(s2["hp"]) <= 0.0:
						_prize(e["p"], true)
						_say("井戸は、静かになった", 2.5)
						ev.erase(k)
					elif s2["state"] == "rush":
						# 止まっては、急に詰め寄る
						var w := fposmod(t, 2.2)
						s2["spd"] = 0.4 if w < 0.9 else 5.2
						if w < dt:
							_at("growl", s2["p"], 1.5, 4.0)
						if Vector2(s2["p"]).distance_to(pp) < 1.5 and not e.has("sc"):
							e["sc"] = true
							scare("onryo")
				if t > 60.0:
					ev.erase(k)
			"statues":
				var look: Vector2 = Vector2(m.last_dir).normalized()
				for s in e["l"]:
					var d: Vector2 = Vector2(s["p"]) - pp
					var l := d.length()
					s["cd"] = maxf(0.0, float(s["cd"]) - dt)
					s["mv"] = maxf(0.0, float(s["mv"]) - dt)
					if l < 0.2:
						continue
					if look.dot(d / l) < 0.25 and t > 1.2:
						# 見ていない間だけ、すべるように近づく
						if l > 1.35:
							var np: Vector2 = Vector2(s["p"]) - d / l * 4.6 * dt
							if m.walkable(np.x, np.y):
								s["p"] = np
							s["a"] = atan2(-d.x, -d.y)
							if float(s["mv"]) <= 0.0:
								s["mv"] = 0.5
								_at("door", s["p"], 0.7, 2.0)
						elif float(s["cd"]) <= 0.0:
							s["cd"] = 1.6
							_dmg(0.14)
							_at("bang", s["p"])
							if not e.has("sc"):
								e["sc"] = true
								scare("girl")
				if t > 20.0:
					for s in e["l"]:
						m.sparks(s["p"], Color(0.6, 0.6, 0.65), 18, 3.0)
						_at("quake", s["p"], 1.4, -4.0)
					_prize(e["l"][0]["p"], false)
					_say("石像は、砂になって崩れた", 2.5)
					ev.erase(k)
			"stalker":
				var sp2: Vector2 = e["p"]
				var to := pp - sp2
				var ds := to.length()
				e["u"] = float(e["u"]) + dt
				match int(e["st"]):
					0:      # まわりを歩く
						e["a"] = float(e["a"]) + dt * 0.16
						var want: Vector2 = pp + Vector2.from_angle(e["a"]) * (9.0 - 1.4 * float(e["n"]))
						e["p"] = sp2.move_toward(want, dt * 3.4)
						e["mv"] = 1.0
						if fposmod(t, 1.15) < dt:
							_p("quake", -16.0 + 3.0 * float(e["n"]), 0.75)
							m.shake = maxf(m.shake, 0.10)
						if float(e["u"]) > 4.2:
							e["st"] = 1
							e["u"] = 0.0
							_say("見られている…　動くな", 1.6)
							_p("sting", -9.0, 0.7)
							_p("heart", 6.0)
					1:      # 立ち止まって凝視：動くと襲ってくる
						e["mv"] = 0.0
						if fposmod(float(e["u"]), 0.8) < dt:
							_p("heart", 4.0)
						if float(e["u"]) > 0.9 and m.moving:
							e["st"] = 2
							e["u"] = 0.0
							_p("boss", 0.0, 0.8)
						elif float(e["u"]) > 3.6:
							e["n"] = int(e["n"]) + 1
							e["st"] = 0
							e["u"] = 0.0
							if int(e["n"]) >= 3:
								_say("巨影は、霧の奥へ消えていった", 3.0)
								_prize(pp + Vector2(1, 1), true)
								ev.erase(k)
					2:      # 突進
						e["mv"] = 1.0
						e["p"] = sp2.move_toward(pp, dt * 13.0)
						if ds < 1.6:
							_dmg(0.26)
							scare("mimic")
							m.blackout_t = maxf(m.blackout_t, 3.0)
							ev.erase(k)
			"maw":
				var ml: Array = e["l"]
				if int(e["n"]) > 0 and t > 0.4 + float(3 - int(e["n"])) * 1.7:
					e["n"] = int(e["n"]) - 1
					ml.append({"p": pp + (Vector2(m.last_dir).normalized() * 0.8 if m.moving else Vector2.ZERO), "t": 0.0, "bit": false, "r": rg.randf() * TAU})
					_p("quake", -12.0, 1.4)
				for q in range(ml.size() - 1, -1, -1):
					var o: Dictionary = ml[q]
					o["t"] = float(o["t"]) + dt
					var ot: float = o["t"]
					var od := pp.distance_to(o["p"])
					if ot > 1.15 and ot < 4.6 and od < 3.0 and od > 0.3:
						# 吸いこむ
						var np2: Vector2 = pp + (Vector2(o["p"]) - pp).normalized() * dt * 1.5
						if m.walkable(np2.x, np2.y):
							m.ppos = np2
					if ot > 1.2 and not bool(o["bit"]):
						o["bit"] = true
						_at("squish", o["p"], 0.7, 6.0)
						_at("growl", o["p"], 0.6, 6.0)
						m.shake = maxf(m.shake, 0.25)
						if od < 1.35:
							_dmg(0.17)
					if ot > 2.4 and od < 0.9 and fposmod(ot, 0.7) < dt:
						_dmg(0.05)
					if ot > 1.2:
						for i in m.query(o["p"], 1.1):
							if fposmod(ot, 0.5) < dt:
								m.deal(i, m.e_max[i] * 0.10, "phys")      # 敵も食われる
					if ot > 5.4:
						ml.remove_at(q)
				if int(e["n"]) == 0 and ml.is_empty():
					ev.erase(k)
			"tracks":
				var tr: Array = e["trail"]
				if Vector2(tr[-1]).distance_to(pp) > 0.55:
					tr.append(pp)
				e["d"] = float(e["d"]) - dt * (0.85 if m.moving else 1.7)
				e["s"] = float(e["s"]) - dt
				var idx := maxi(0, tr.size() - 1 - int(float(e["d"]) / 0.55))
				var cp: Vector2 = tr[idx] if tr.size() * 0.55 > float(e["d"]) else pp - Vector2(m.last_dir).normalized() * float(e["d"])
				e["p"] = cp
				if float(e["s"]) <= 0.0:
					e["s"] = clampf(float(e["d"]) * 0.07, 0.24, 0.6)
					var dv: Vector2 = pp - cp
					e["l"].append([cp, atan2(dv.x, dv.y), t, e["l"].size() % 2])
					if e["l"].size() > 60:
						e["l"].remove_at(0)
					_p("step_wet", 9.0 - float(e["d"]) * 0.9)
				var bk: Vector2 = (cp - pp)
				if float(e["d"]) < 4.6 and t > 2.0 and bk.length() > 0.4 and Vector2(m.last_dir).normalized().dot(bk.normalized()) > 0.6:
					_say("振り返った。…そこに、いた", 2.5)
					scare("onryo")
					_special(cp if m.walkable(cp.x, cp.y) else pp, "ev_onryo", "足跡のあるじ", 55.0, 3.4, "wait", 0.5)["prize"] = 1
					ev.erase(k)
				elif float(e["d"]) <= 0.4:
					_dmg(0.16)
					_p("bang")
					_say("つめたい手が、足首をつかんだ", 2.5)
					for q in 3:
						_print()
					m.p_slow = maxf(m.p_slow, 2.5)
					ev.erase(k)
			"ritual":
				var c: Vector2 = e["p"]
				var dc := c.distance_to(pp)
				e["s"] = float(e["s"]) - dt
				if float(e["s"]) <= 0.0:
					e["s"] = 4.6
					_at("chant", c, 1.0, 8.0)
				if dc < 3.6 or (t > 1.0 and m.hit_near(c, 2.6)):
					var n: int = 0
					for q in 5:
						var i: int = m.ev_spawn(2.0, rg.randf() * TAU, 1.15)
						if i >= 0:
							var cp2 := c + Vector2.from_angle(float(q) * TAU / 5.0 + t * 0.35) * 2.1
							if m.walkable(cp2.x, cp2.y):
								m.e_pos[i] = cp2
							m.e_name[i] = "狂信者"
							n += 1
					m.evc.mark(k, 0, "儀式を止めた。落ちた宝を拾おう")
					_say("儀式を乱した！　狂信者たちが、いっせいに振り向く", 3.0)
					_p("roar", 0.0, 0.8)
					_prize(c, true)
					ev.erase(k)
				elif t > 17.0:
					m.evc.mark(k, 1, "止められず、強敵が呼び出された")
					_say("儀式が終わった。…何かが、来る", 3.5)
					_p("boss")
					m.add_ring(c, 5.0, 0.8, Color(1.0, 0.1, 0.1))
					m.shake = maxf(m.shake, 0.5)
					var bi: int = m.ev_spawn(4.0, (c - pp).angle(), 1.2)
					if bi >= 0:
						if m.walkable(c.x, c.y):
							m.e_pos[bi] = c
						m.e_el[bi] = 1
						m.e_mod[bi] = 3
						m.e_hp[bi] *= 7.0
						m.e_max[bi] = m.e_hp[bi]
						m.e_dmg[bi] *= 2.2
						m.e_name[bi] = "呼び出されたもの"
					ev.erase(k)
			"pram":
				var v: Vector2 = pp - Vector2(e["p"])
				var lv := v.length()
				if int(e["st"]) == 0:
					e["s"] = float(e["s"]) - dt
					if float(e["s"]) <= 0.0:
						e["s"] = 2.5
						_at("wheel", e["p"], 1.0, 9.0)
					e["a"] = atan2(v.x, v.y)
					if lv > 2.1:
						var np3: Vector2 = Vector2(e["p"]) + v / lv * 2.3 * dt
						e["p"] = np3
					else:
						e["st"] = 1
						e["u"] = 0.0
						_at("sob", e["p"], 1.5, 4.0)
						_say("……泣き声が、やんだ", 2.0)
				else:
					e["u"] = float(e["u"]) + dt
					if float(e["u"]) > 2.0:
						var c3: Vector2 = e["p"]
						if bool(e["good"]):
							m.evc.mark(k, 0, "中身は宝だった。拾おう")
							_say("中には、忘れられた宝だけがあった", 2.5)
							_prize(c3, true)
							_p("musicbox", -4.0)
						else:
							scare("girl")
							m.evc.mark(k, 1, "中身は魔物だった")
							_say("中から、あふれ出した", 2.5)
							_at("squish", c3)
							for q in 6:
								var i2: int = m.ev_spawn(1.6, float(q) * 1.05, 1.5)
								if i2 >= 0:
									m.e_name[i2] = "乳母車の中のもの"
							_prize(c3, false)
						m.sparks(c3, Color(0.5, 0.05, 0.05), 24, 5.0)
						ev.erase(k)
				if t > 40.0:
					ev.erase(k)
			"mimic":
				var d5: float = pp.distance_to(e["p"])
				if fposmod(t, 6.5) < dt and t > 2.0:
					_at("sob", e["p"], 1.0, 2.0)
				if d5 < 2.3 or t > 26.0 or m.hit_near(e["p"], 1.0):
					if d5 < 2.3:
						_say("「……つかまえた」", 2.5)
						scare("mimic")
					var ms := _special(e["p"], "ev_mimic", "村人の皮をかぶったもの", 130.0, 3.6, "wait", 0.8, 1.2)
					ms["prize"] = 1
					_at("squish", e["p"])
					m.sparks(e["p"], Color(0.6, 0.02, 0.02), 22, 4.0)
					ev.erase(k)
			"prints":
				if t > 1.6 and int(e["n"]) < 5 and t > 1.6 + 0.42 * float(e["n"]):
					e["n"] = int(e["n"]) + 1
					_print()
					_p("bang", -6.0, 1.2)
					m.shake = maxf(m.shake, 0.12)
				if t > 4.9:
					scare(["onryo", "girl", "mimic"][rg.randi() % 3])
					m.dread_t = maxf(m.dread_t, 4.0)
					ev.erase(k)
			"musicbox":
				if t > 5.0 and not bool(e["go"]):
					e["go"] = true
					_say("……止まった", 1.5)
					for i in e["l"]:
						if m.e_alive[i] == 1:
							m.e_stun[i] = 0.0
					_p("giggle", 3.0)
				if t > 7.0:
					_prize(pp + Vector2(1.5, 0), false)
					ev.erase(k)

func _print() -> void:
	prints.append([Vector2(m.rng.randf_range(0.08, 0.92), m.rng.randf_range(0.10, 0.80)), m.rng.randf_range(-0.7, 0.7), 7.0, m.rng.randf_range(0.75, 1.25)])

# ================================================= 3Dの舞台（stage4 から毎フレーム呼ぶ）
func stage(s, dt: float) -> void:
	for k in ev:
		var e: Dictionary = ev[k]
		var t: float = e["t"]
		match k:
			"well":
				s._obj("ev_well", "well", e["p"], -1.2 * maxf(0.0, 1.0 - t * 1.4), 0.5, 1.0)
				s.lights.append([e["p"], Color(0.35, 0.65, 1.0), 2.2, 5.0, 1.6])
			"statues":
				var i := 0
				for o in e["l"]:
					s._obj("ev_st%d" % i, "statue1", o["p"], -2.0 * maxf(0.0, 1.0 - t * 1.2), o["a"], 0.78)
					s.lights.append([o["p"], Color(1.0, 0.12, 0.08) if float(o["mv"]) > 0.0 else Color(0.5, 0.55, 0.8), 1.5, 3.6, 1.6])
					i += 1
			"stalker":
				var ds: Vector2 = m.ppos - Vector2(e["p"])
				var al := clampf(t / 2.0, 0.0, 1.0) * (0.72 if int(e["st"]) == 0 else 1.0)
				s._put(s._take("ev_sk", "ev_stalker", 1.75, false, false, true), e["p"], atan2(ds.x, ds.y), 0.0, float(e["mv"]) > 0.0, 0.0, dt, 1.0, 1.0 - al)
				if int(e["st"]) > 0:
					s.lights.append([e["p"], Color(1.0, 0.1, 0.06), 3.0, 7.0, 3.4])
			"maw":
				for q in e["l"].size():
					var o2: Dictionary = e["l"][q]
					var ot: float = o2["t"]
					var g := clampf((ot - 0.9) / 0.3, 0.0, 1.0) * clampf((5.4 - ot) / 0.5, 0.0, 1.0)
					s._spin("ev_mr%d" % q, o2["p"], 0.04, Vector2.ONE * 3.6 * clampf(ot * 1.4, 0.2, 1.0), Color(0.9, 0.05, 0.03), false)
					if g > 0.0:
						var bite := 1.0 + 0.12 * sin(ot * 13.0)
						s._obj("ev_mw%d" % q, "maw", o2["p"], -0.55 + 0.55 * g, o2["r"], (0.35 + 0.80 * g) * bite)
					s.lights.append([o2["p"], Color(1.0, 0.15, 0.08), 2.6, 4.5, 1.0])
			"ritual":
				var c: Vector2 = e["p"]
				s._spin("ev_rc", c, 0.05, Vector2.ONE * 5.6, Color(1.0, 0.06, 0.03) * (0.5 + 0.5 * minf(1.0, t / 14.0)), false)
				for q in 5:
					var a := float(q) * TAU / 5.0 + t * 0.35
					var p := c + Vector2.from_angle(a) * 2.1
					s._put(s._take("ev_cu%d" % q, "ev_cultist", 1.12, false, true, true), p, atan2(c.x - p.x, c.y - p.y), 0.0, false, 1.0 if fposmod(t + float(q) * 0.4, 3.0) < 0.1 else 0.0, dt)
					s._obj("ev_cd%d" % q, "candles", c + Vector2.from_angle(a + 0.63 - t * 0.35) * 2.75, 0.0, a, 0.8)
				s.lights.append([c, Color(1.0, 0.12, 0.05), 3.0 + 2.0 * minf(1.0, t / 14.0), 8.0, 1.2])
			"pram":
				var sh := 0.10 * sin(t * 40.0) if int(e["st"]) == 1 and float(e["u"]) > 1.0 else 0.0
				s._obj("ev_pr", "pram", e["p"], 0.02 + absf(sh) * 0.3, float(e["a"]) + sh, 1.15)
				s.lights.append([e["p"], Color(1.0, 0.25, 0.2), 1.4, 3.6, 1.0])
			"mimic":
				var dm: Vector2 = m.ppos - Vector2(e["p"])
				s._put(s._take("ev_mi", "ev_girl", 1.15, false, false, true), e["p"], atan2(dm.x, dm.y), 0.0, false, 0.0, dt)
				s.lights.append([e["p"], Color(1.0, 0.85, 0.6), 1.6, 4.0, 1.6])
			"tracks":
				_foot(s, e, t)
			"musicbox":
				s.lights.append([m.ppos + Vector2(0.0, -1.5), Color(1.0, 0.75, 0.9), 1.6, 7.0, 2.0])

var foot: MultiMeshInstance3D
func _foot(s, e: Dictionary, t: float) -> void:
	s.seen["ev_ft"] = true
	if not s.objs.has("ev_ft") or not is_instance_valid(s.objs["ev_ft"]):
		foot = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.30, 0.46)
		mm.mesh = pm
		mm.instance_count = 60
		foot.multimesh = mm
		var sh := Shader.new()
		sh.code = "shader_type spatial; render_mode blend_mix, depth_draw_never, shadows_disabled, specular_schlick_ggx; varying flat float al; void vertex() { al = INSTANCE_CUSTOM.x; }
float e(vec2 p, vec2 c, vec2 r) { return 1.0 - smoothstep(0.75, 1.05, length((p - c) / r)); }
void fragment() { vec2 p = UV * 2.0 - 1.0; float a = e(p, vec2(0.0, 0.62), vec2(0.40, 0.30)); a = max(a, e(p, vec2(0.12, 0.15), vec2(0.30, 0.45))); a = max(a, e(p, vec2(0.0, -0.28), vec2(0.52, 0.34))); for (int i = 0; i < 5; i++) { float f = float(i); a = max(a, e(p, vec2(-0.46 + f * 0.23, -0.74 + abs(f - 1.2) * 0.07), vec2(0.13 - f * 0.012, 0.13))); } ALBEDO = vec3(0.22, 0.004, 0.004); ROUGHNESS = 0.15; SPECULAR = 0.7; ALPHA = a * al; }"
		var ma := ShaderMaterial.new()
		ma.shader = sh
		foot.material_override = ma
		foot.custom_aabb = AABB(Vector3(-20, -1, -20), Vector3(180, 3, 180))
		s.root.add_child(foot)
		s.objs["ev_ft"] = foot
	var l: Array = e["l"]
	foot.multimesh.visible_instance_count = l.size()
	for i in l.size():
		var f: Array = l[i]
		var sd := 0.13 if int(f[3]) == 0 else -0.13
		var b := Basis(Vector3.UP, float(f[1]) + PI)
		foot.multimesh.set_instance_transform(i, Transform3D(b * Basis.from_scale(Vector3(1.0 if int(f[3]) == 0 else -1.0, 1, 1)), Vector3(f[0].x, m.terr.ground(f[0]) + 0.035, f[0].y) + b * Vector3(sd, 0, 0)))
		foot.multimesh.set_instance_custom_data(i, Color(clampf(1.0 - (t - float(f[2])) / 9.0, 0.0, 0.95), 0, 0, 0))

# ================================================= 画面（手形・顔）
func _t(nm: String) -> Texture2D:
	if not tex.has(nm):
		var p := "res://assets/hud/%s.webp" % nm
		tex[nm] = load(p) if ResourceLoader.exists(p) else null
	return tex[nm]

func overlay(c: Control, vs: Vector2) -> void:
	var hp := _t("handprint")
	if hp != null:
		for p in prints:
			var a := clampf(float(p[2]) / 2.0, 0.0, 1.0) * 0.85
			var sz := vs.y * 0.30 * float(p[3])
			c.draw_set_transform(Vector2(p[0].x * vs.x, p[0].y * vs.y), float(p[1]), Vector2.ONE)
			c.draw_texture_rect(hp, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color(1.9, 1.3, 1.3, a))
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if scare_t > 0.0:
		var tx := _t("scare_" + scare_k)
		if tx != null:
			var u := 1.0 - scare_t / 0.55
			c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.94 * (1.0 - maxf(0.0, u - 0.75) * 4.0)))
			var sz2 := vs.y * (1.02 + 0.42 * u)
			var j := Vector2(sin(u * 91.0), cos(u * 77.0)) * 14.0
			c.draw_texture_rect(tx, Rect2(vs * 0.5 - Vector2(sz2, sz2) * 0.5 + j, Vector2(sz2, sz2)), false, Color(1, 1, 1, 1.0 - maxf(0.0, u - 0.75) * 4.0))
