extends RefCounted
## 味方の回復：左のライフゲージで相手を選ぶ・選んだ相手を治す・協力プレイの仲間へ届ける
var m
var key := ""                # 選んでいる相手（"" は自分）。傭兵は "m:職業"、協力プレイの仲間は "r:番号"
const ONE := ["heal", "z_miracle"]            # 選んだ1人にかける技
const FAR := 12.0
const HEALS := ["heal", "z_miracle", "z_mass", "divine", "sanctuary", "auraheal"]
const MAXN := 6

func _init(main) -> void:
	m = main

static func k_of(a: Dictionary) -> String:
	return "r:" + String(a["remote"]) if a.has("remote") else "m:" + String(a["cls"])

func party() -> Array:
	return m.mact.slice(0, MAXN)

## 選んでいる味方（自分のとき、いなくなったときは null）
func sel() -> Variant:
	if key == "":
		return null
	for a in m.mact:
		if k_of(a) == key:
			return a
	key = ""
	return null

static func frac(a: Dictionary) -> float:
	return 0.0 if a["dead"] else float(a["hp"]) / maxf(1.0, float(a["max"]))

func can_one() -> bool:
	for id in ONE:
		if m.sk_level(id) > 0 and m.sk_cast_ids().has(id):
			return true
	return false

func _reach(a: Dictionary, r: float) -> bool:
	return not a["dead"] and not bool(a.get("vil", false)) and m.ppos.distance_to(a["p"]) <= r

## いま回復の技を使うと、だれにかかるか。オートで相手を選んでいないときは、いちばん危ない人
func target() -> Variant:
	var s = sel()
	if s != null or m.auto_mode == 0:
		return s
	var b = null
	var lo := minf(0.6, m.php / maxf(1.0, m.pmaxhp) - 0.05)
	for a in m.mact:
		if _reach(a, FAR) and frac(a) < lo:
			lo = frac(a)
			b = a
	return b

## オートが回復の技を使うかを決めるための、相手の体力の割合
func need() -> float:
	var t = target()
	if t == null:
		return m.php / maxf(1.0, m.pmaxhp)
	return frac(t) if _reach(t, FAR) else 1.0

## 届かない・倒れているときは、マナを使う前に止める
func blocked(id: String) -> bool:
	if not (id in ONE):
		return false
	var a = target()
	if a == null:
		return false
	var why := ""
	if a["dead"]:
		if id != "z_miracle" or a.has("remote"):
			why = "%s は倒れている。今は回復できない" % a["name"]
	elif bool(a.get("vil", false)):
		why = "%s は村にいる" % a["name"]
	if why == "" and m.ppos.distance_to(a["p"]) > FAR:
		why = "%s が遠くて、回復が届かない" % a["name"]
	if why != "" and m.msg_text != why:
		m.msg_text = why
		m.msg_t = 1.6
		m.sfx("err")
	return why != ""

func pick(k: String) -> void:
	key = "" if key == k else k
	var s = sel()
	var t := "回復の相手：%s" % ("自分" if s == null else String(s["name"]))
	if not can_one():
		t += "（「癒しの光」を覚えると使える）" if m.cls == "healer" else "（味方を治す技は、癒し手の職業が覚える）"
	m.msg_text = t
	m.msg_t = 2.0
	m.sfx("equip")

# ================================================= 治す
## a を、決まった量 n と、最大体力の割合 k だけ治す
func give(a: Dictionary, n: float, k: float, quiet: bool = false) -> void:
	if a["dead"] or n + k <= 0.0:
		return
	if a.has("remote"):
		if bool(a.get("vil", false)) or float(a["hp"]) >= float(a["max"]):
			return
		m.net.mend(String(a["remote"]), n, k)
		if not quiet:
			m.ftext(a["p"], "回復", Color(0.48, 1.0, 0.6), 13)
		return
	var v := minf(float(a["max"]) - float(a["hp"]), n + float(a["max"]) * k)
	if v <= 0.0:
		return
	a["hp"] = float(a["hp"]) + v
	if not quiet or v >= 1.0:
		m.ftext(a["p"], "+%d" % int(ceil(v)), Color(0.48, 1.0, 0.6), 13)

## 仲間から届いた回復を受ける
func recv(n: float, k: float) -> void:
	if m.php <= 0.0 or m.title_open:
		return
	var v := minf(m.pmaxhp - m.php, maxf(0.0, n) + m.pmaxhp * clampf(k, 0.0, 1.0))
	if v <= 0.0:
		return
	m.php += v
	m.ftext(m.ppos, "+%d" % int(ceil(v)), Color(0.48, 1.0, 0.6), 13)
	m.add_ring(m.ppos, 1.3, 0.4, Color(0.55, 1.0, 0.69))

## 1人にかける技。味方にかけたら true（自分のときは false を返し、元の処理にまかせる）
func one(n: float, k: float, r: float, revive: bool = false) -> bool:
	var a = target()
	if a == null:
		return false
	if a["dead"] and revive and not a.has("remote"):
		a["dead"] = false
		a["rev"] = 0.0
		a["hp"] = 1.0
		a["p"] = m._safe_pos(a["p"])
		m.msg_text = "%s が奇跡で立ち上がった" % a["name"]
		m.msg_t = 2.0
	give(a, n, k)
	m.beams.append({"a": m.ppos, "b": a["p"], "t": 0.3, "col": Color(0.55, 1.0, 0.69)})
	m.fx_ev("heal", a["p"], r, "light", Color(0.6, 1.0, 0.65))
	m.add_ring(a["p"], 1.4, 0.6, Color(0.55, 1.0, 0.69))
	return true

## まわりの味方ぜんぶ
func all(c: Vector2, r: float, n: float, k: float, quiet: bool = false) -> void:
	for a in m.mact:
		if not a["dead"] and c.distance_to(a["p"]) <= r:
			give(a, n, k, quiet)
			if not quiet:
				m.add_ring(a["p"], 1.3, 0.5, Color(0.55, 1.0, 0.69))

var au_t := 0.0
## 聖癒のオーラ：1秒ごとに、まわり7マスの味方も治す
func tick(dt: float) -> void:
	_tick_pb(dt)
	if m.aura != "auraheal" or m.mact.is_empty():
		return
	au_t += dt
	if au_t >= 1.0:
		au_t = 0.0
		all(m.ppos, 7.0, 1.0 + 0.6 * float(m.sk_level("auraheal")), 0.0, true)

# ================================================= 味方ぜんたいの強化
const SHARE := ["h_might", "h_wind", "h_rise", "h_all", "bless", "z_regen", "z_aegis"]
const SHR := 14.0
## c のまわりの味方に強化をかける。me は、かけた本人が傭兵で、主人公にもかけるとき
func share(id: String, l: int, c: Vector2, me: bool = false) -> void:
	var col := Color(m.SkData.BUFF[id]["col"][0], m.SkData.BUFF[id]["col"][1], m.SkData.BUFF[id]["col"][2])
	for a in m.mact:
		if a["dead"] or c.distance_to(a["p"]) > SHR:
			continue
		if a.has("remote"):
			m.net.bless(String(a["remote"]), id, l)
		else:
			put(a, id, l)
		m.add_ring(a["p"], 1.5, 0.6, col)
	if me and m.php > 0.0 and c.distance_to(m.ppos) <= SHR:
		recv_buff(id, l)
	m.fx_ev("heal", c, 2.6, "light", col)

func _dur(id: String, l: int) -> float:
	var d: Array = m.SkData.BUFF[id]["dur"]
	return float(d[0]) + float(d[1]) * float(l)

func recv_buff(id: String, l: int) -> void:
	if m.title_open or m.php <= 0.0:
		return
	# 自分でもっと強くかけているなら、上書きしない
	if float(m.bufs.get(id, 0.0)) > 3.0 and int(m.buf_lv.get(id, 0)) > l:
		return
	m.bufs[id] = _dur(id, l)
	m.buf_lv[id] = l
	m.recalc()
	m.ftext(m.ppos, String(m.SkData.SK[id]["n"]), Color(1.0, 0.9, 0.55), 14)
	m.add_ring(m.ppos, 1.6, 0.6, Color(1.0, 0.85, 0.5))

## 傭兵にかかった強化。残り秒とレベルを持ち、効き目は変わったときだけ計算する
func put(a: Dictionary, id: String, l: int) -> void:
	if not a.has("pb"):
		a["pb"] = {}
	a["pb"][id] = [m.t_total + _dur(id, l), l]
	a.erase("pm")
	m.ftext(a["p"], String(m.SkData.SK[id]["n"]), Color(1.0, 0.9, 0.55), 12)

func _calc(a: Dictionary) -> Dictionary:
	var s := {}
	for id in a.get("pb", {}):
		var q: Array = a["pb"][id]
		var md: Dictionary = m.SkData.BUFF[id]["mods"]
		for k in md:
			s[k] = float(s.get(k, 0.0)) + float(md[k][0]) + float(md[k][1]) * float(q[1])
	return {"dm": 1.0 + (maxf(float(s.get("ed", 0.0)), float(s.get("spellP", 0.0))) + 0.5 * float(s.get("crit", 0.0))) / 100.0,
		"sp": 1.0 + float(s.get("mspd", 0.0)) / 100.0, "cd": 1.0 / (1.0 + float(s.get("aspd", 0.0)) / 100.0),
		"df": maxf(0.3, (1.0 - minf(50.0, float(s.get("dmgRed", 0.0)) + 0.4 * float(s.get("allres", 0.0))) / 100.0) * 100.0 / (100.0 + 0.4 * float(s.get("defP", 0.0)))),
		"rg": float(s.get("regen", 0.0))}

## 傭兵の能力の倍率　dm=攻撃 sp=移動 cd=攻撃の間 df=受ける傷 rg=毎秒の回復
func mm(a: Dictionary, k: String) -> float:
	if not a.has("pb"):
		return 0.0 if k == "rg" else 1.0
	if not a.has("pm"):
		a["pm"] = _calc(a)
	return float(a["pm"][k])

func _tick_pb(dt: float) -> void:
	for a in m.mact:
		if not a.has("pb"):
			continue
		for id in a["pb"].keys():
			if float(a["pb"][id][0]) <= m.t_total:
				a["pb"].erase(id)
				a.erase("pm")
		if a["pb"].is_empty():
			a.erase("pb")
			a.erase("pm")
		elif not a["dead"]:
			var g := mm(a, "rg")
			if g > 0.0:
				a["hp"] = minf(float(a["max"]), float(a["hp"]) + (g + float(a["max"]) * 0.002 * g) * dt)

func _phoenix(p: Vector2) -> void:
	var c := Color(1.0, 0.55, 0.2)
	m.add_ring(p, 3.2, 0.8, c)
	m.add_ring(p, 1.6, 0.5, Color(1.0, 0.9, 0.5))
	m.fx_ev("heal", p, 3.0, "fire", c)
	m.sparks(p, c, 26, 5.0)
	m.ftext(p, "不死鳥の加護！", Color(1.0, 0.75, 0.3), 18)
	m.sfx("cast")

static func rise_k(l: int) -> float:
	return minf(0.8, 0.35 + 0.02 * float(l))

## 倒れた瞬間に、1度だけ起き上がる
func rise_me() -> bool:
	if float(m.bufs.get("h_rise", 0.0)) <= 0.0:
		return false
	m.bufs.erase("h_rise")
	m.recalc()
	m.php = m.pmaxhp * rise_k(int(m.buf_lv.get("h_rise", 1)))
	m.p_inv = maxf(m.p_inv, 3.0)
	m.p_pois_t = 0.0
	_phoenix(m.ppos)
	m.msg_text = "不死鳥の加護で起き上がった"
	m.msg_t = 3.0
	return true

func rise(a: Dictionary) -> bool:
	if not a.get("pb", {}).has("h_rise"):
		return false
	a["hp"] = float(a["max"]) * rise_k(int(a["pb"]["h_rise"][1]))
	a["pb"].erase("h_rise")
	a.erase("pm")
	a["gd"] = m.t_total + 3.0
	_phoenix(a["p"])
	m.msg_text = "%s が不死鳥の加護で起き上がった" % a["name"]
	m.msg_t = 2.5
	return true

# ================================================= 画面
## PC：左上の味方のゲージ。0番は自分
func pc_r(i: int) -> Rect2:
	return Rect2(14.0, 86.0 + float(i) * 25.0, 196.0, 22.0)
func pc_on() -> bool:
	return not m.tab_on() and not m.title_open and not m.mact.is_empty() and not m.menu_open and not m.shop_open and not m.stash_open and not m._ui_blocks()

func hit_pc(p: Vector2) -> int:
	if pc_on():
		for i in party().size() + 1:
			if pc_r(i).grow(1.0).has_point(p):
				return i
	return -1

func click(i: int) -> void:
	var l := party()
	if i == 0:
		key = "x"
		pick("x")
	elif i <= l.size():
		pick(k_of(l[i - 1]))

func draw_pc(h: Control, font: Font) -> void:
	if not pc_on():
		return
	var l := party()
	for i in l.size() + 1:
		row(h, font, pc_r(i), {} if i == 0 else l[i - 1], 13, pc_r(i).has_point(m.hover_pos))

## 1人分のゲージ（a が空なら自分）
func row(h: Control, font: Font, q: Rect2, a: Dictionary, fs: int, hov: bool = false) -> void:
	var me := a.is_empty()
	var dead: bool = m.php <= 0.0 if me else bool(a["dead"])
	var f: float = clampf(m.php / maxf(1.0, m.pmaxhp) if me else frac(a), 0.0, 1.0)
	var s = sel()
	var on: bool = (s == null and can_one()) if me else (s != null and is_same(s, a))
	h.draw_rect(q, Color(0.06, 0.16, 0.08, 0.85) if on else Color(0.03, 0.022, 0.018, 0.6))
	var nc := Color(0.6, 0.5, 0.46) if dead else (Color(0.66, 0.88, 1.0) if a.has("remote") and not String(a["remote"]).begins_with("#") else Color(0.95, 0.89, 0.76))
	var y := q.get_center().y + float(fs) * 0.36
	var nw := q.size.x * 0.44
	var x0 := 5.0
	if on:
		cross(h, q.position + Vector2(10.0, q.size.y * 0.5), 5.0)
		x0 = 19.0
	h.draw_string_outline(font, Vector2(q.position.x + x0, y), "自分" if me else String(a["name"]), HORIZONTAL_ALIGNMENT_LEFT, nw - x0, fs, 4, Color(0, 0, 0, 0.9))
	h.draw_string(font, Vector2(q.position.x + x0, y), "自分" if me else String(a["name"]), HORIZONTAL_ALIGNMENT_LEFT, nw - x0, fs, nc)
	var b := Rect2(q.position + Vector2(nw + 2.0, 4.0), Vector2(q.size.x - nw - 6.0, q.size.y - 8.0))
	h.draw_rect(b, Color(0.02, 0.014, 0.012, 0.95))
	var c := Color(0.24, 0.62, 0.26) if f > 0.35 else Color(0.85, 0.16, 0.10).lerp(Color(1.0, 0.45, 0.2), 0.5 + 0.5 * sin(m.t_total * 7.0))
	h.draw_rect(Rect2(b.position, Vector2(b.size.x * f, b.size.y)), c)
	h.draw_rect(Rect2(b.position, Vector2(b.size.x * f, b.size.y * 0.4)), Color(1, 1, 1, 0.14))
	if not me and a.has("pb"):           # かかっている強化を、小さい絵で
		var z := b.size.y
		var bi := 0
		for id in a["pb"]:
			if bi < 4:
				h._skico(Rect2(b.end.x - z * float(bi + 1), b.position.y, z, z), String(id))
				bi += 1
	var t := "復帰まち" if dead else "%d%%" % int(ceil(f * 100.0))
	h.draw_string_outline(font, Vector2(b.position.x, b.get_center().y + float(fs) * 0.33), t, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, fs - 1, 4, Color(0, 0, 0, 0.9))
	h.draw_string(font, Vector2(b.position.x, b.get_center().y + float(fs) * 0.33), t, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, fs - 1, Color(1, 0.97, 0.9))
	if on or hov:
		h.draw_rect(q, Color(0.45, 1.0, 0.55) if on else Color(0.8, 0.66, 0.4), false, 2.0)

static func cross(n: CanvasItem, c: Vector2, u: float) -> void:
	for g in [[1.6, Color(0, 0, 0, 0.85)], [0.0, Color(0.5, 1.0, 0.58)]]:
		var e: float = g[0]
		n.draw_rect(Rect2(c - Vector2(u + e, u * 0.36 + e), Vector2(u + e, u * 0.36 + e) * 2.0), g[1])
		n.draw_rect(Rect2(c - Vector2(u * 0.36 + e, u + e), Vector2(u * 0.36 + e, u + e) * 2.0), g[1])
