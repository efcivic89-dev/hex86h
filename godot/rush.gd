extends Node
## 突撃（やり込み）：部隊を左右に動かして、門を選び、敵の群れと主を倒しながら進む遊び。計算はブラウザ版（RSH）と同じ
var m
var on := false
var mode := 0                # 0=主との戦い 1=どこまでも
var s := {}
var cv: Control
var layer: CanvasLayer
var keys := {}
var fing := {}               # 指 -> "D" 動かす / "A" 強撃
var res := {}
var end_t := -1.0
var best := 0
var far := 0
const CFG := "user://rush.cfg"

const LV := [["Lv1 小競り合い", 1.3], ["Lv2 斥候戦", 2.4], ["Lv3 激戦", 4.0], ["Lv4 大軍勢", 6.0], ["Lv5 地獄の波", 10.0]]
# 名前, 威力, 毎秒, 貫く数, 広がり, 射程, 種類, 色, 説明
const TY := [["連弩", 1.0, 6.0, 1, 0.05, 58.0, "b", Color(0.62, 0.88, 1.0)], ["早撃ち弩", 0.5, 12.0, 1, 0.08, 52.0, "b", Color(1.0, 0.88, 0.54)], ["散弾筒", 1.5, 2.8, 2, 0.3, 34.0, "p", Color(1.0, 0.69, 0.44)],
	["雷槍砲", 3.2, 1.6, 4, 0.04, 62.0, "l", Color(0.79, 0.63, 1.0)], ["爆裂筒", 3.0, 1.2, 1, 0.05, 56.0, "r", Color(1.0, 0.54, 0.35)], ["火炎筒", 0.38, 16.0, 3, 0.24, 26.0, "f", Color(1.0, 0.6, 0.23)],
	["狙い弩", 6.0, 0.9, 2, 0.02, 75.0, "b", Color(0.91, 0.94, 1.0)], ["回転弩", 0.32, 22.0, 1, 0.1, 52.0, "b", Color(1.0, 0.82, 0.44)], ["投げ爆弾", 2.2, 1.8, 1, 0.05, 46.0, "r", Color(0.6, 1.0, 0.48)],
	["雷撃杖", 0.9, 3.0, 5, 0.12, 48.0, "l", Color(0.54, 0.85, 1.0)], ["呪光砲", 0.6, 14.0, 3, 0.06, 70.0, "l", Color(1.0, 0.48, 0.6)], ["大弩", 2.6, 2.4, 3, 0.03, 68.0, "b", Color(0.85, 0.75, 0.56)]]
const PF := [["錆びた", 0.85, 3], ["", 1.0, 5], ["鍛えた", 1.15, 3], ["精鋭の", 1.3, 2], ["伝説の", 1.5, 1]]
const AF := [["会心", "cr"], ["貫通", "pc"], ["連射", "rm"], ["爆裂", "sp2"], ["強化", "dm"]]
const AB := {"quake": ["衝撃波", 5.0], "meteor": ["隕石", 4.2], "charge": ["突進", 4.5], "heal": ["増援", 6.0], "bomb": ["爆弾", 4.0], "volley": ["一斉射撃", 7.0], "shield": ["守りの盾", 9.0]}
const ABO := {"brute": "quake", "mage": "meteor", "wolf": "charge", "necro": "heal", "hexer": "heal", "mummy": "heal", "bomber": "bomb", "archer": "volley", "skeleton": "volley", "zombie": "shield", "plant": "shield", "spider": "bomb", "scorp": "charge", "bat": "charge", "fallen": "charge"}
const VN := {"tank": "攻城車", "heli": "骨の翼竜", "jeep": "棺の馬車"}
const VM := {"tank": 1.2, "heli": 0.9, "jeep": 0.5}

func setup(main) -> void:
	m = main
	layer = CanvasLayer.new()
	layer.layer = 25
	layer.visible = false
	add_child(layer)
	cv = Control.new()
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer.add_child(cv)
	cv.draw.connect(_draw)
	var cf := ConfigFile.new()
	if cf.load(CFG) == OK:
		best = int(cf.get_value("r", "best", 0))
		far = int(cf.get_value("r", "far", 0))

func rr(a: float, b: float) -> float:
	return randf_range(a, b)
func fee(i: int) -> int:
	return int(round((50.0 + float(m.plvl) * 10.0) * float(LV[i][1])))

# ================================================= 画面（入り口と結果）
func menu(p) -> void:
	p.box(16, p.TOP + 16.0, p.W - 32.0, 178)
	p.ML("武器は毎回変わる。指（またはマウス・A/D・←→）で部隊を左右に動かし、Space か右下のボタンで強く撃つ。\n＋と×の門をくぐり、−と÷は避ける。敵の群れと、主の赤い印の攻撃をかわせ。\n勝てばレア以上の装備と金貨と経験値。難しいほど多い。", 46, p.TOP + 38.0, p.W - 92.0, 23)
	for q in 2:
		p.B(["主との戦い", "どこまでも（最高 %dm）" % far][q], 16.0 + float(q) * (p.W - 32.0) * 0.5, p.TOP + 206.0, (p.W - 32.0) * 0.5 - 8.0, 62, func(): mode = q, Color(0.42, 0.28, 0.1) if mode == q else p.DARK, 25)
	var bh: float = minf(72.0, (p.H - p.TOP - 330.0) / 5.0)
	for i in LV.size():
		var f := fee(i)
		p.B("%s　敵の数 ×%s　　参加費 %sG%s" % [LV[i][0], LV[i][1], m.wu.comma(f), "　← おすすめ" if i == best else ""], 60, p.TOP + 284.0 + float(i) * bh, p.W - 120.0, bh - 8.0, start.bind(i), Color(0.34, 0.10, 0.07) if i == best else p.DARK, 25, m.gold >= f and not (m.net != null and m.net.live_on))
	if m.net != null and m.net.live_on:
		p.T("みんなで冒険中は挑戦できません", 20, p.H - 26.0, p.W - 40.0, 22, Color(1.0, 0.6, 0.5), 1)
	p.head("突撃（やり込み）　所持金 %sG" % m.wu.comma(m.gold))

func result(p) -> void:
	var y: float = p.TOP + 70.0
	p.box(p.W * 0.5 - 480.0, p.TOP + 24.0, 960, p.H - p.TOP - 160.0)
	p.T(res.get("t", ""), p.W * 0.5 - 440.0, y + 20.0, 880, 40, Color(1.0, 0.84, 0.45) if res.get("ok", false) else Color(1.0, 0.55, 0.42), 1)
	y += 80.0
	for l in res.get("l", []):
		p.T(l, p.W * 0.5 - 420.0, y, 840, 25, p.TXT, 1)
		y += 40.0
	for it in res.get("it", []):
		p.T("◆ " + String(it["name"]), p.W * 0.5 - 420.0, y + 6.0, 840, 26, m.Items.color_of(it), 1)
		y += 36.0
	p.B("もう一度挑戦", p.W * 0.5 - 440.0, p.H - 104.0, 430, 78, func(): m.wu.open("rushm"), Color(0.36, 0.23, 0.08), 28)
	p.B("ゲームに戻る", p.W * 0.5 + 10.0, p.H - 104.0, 430, 78, func(): m.wu.close(), p.DARK, 28)
	p.head("突撃の結果")

# ================================================= 準備
func weapon() -> Dictionary:
	var ty: Array = TY.pick_random()
	var pf: Array = m.Items.pick_w(m.rng, PF, [3, 5, 3, 2, 1])
	var ew = m.eq.get("weapon")
	var wd: float = (float(ew["min"]) + float(ew["max"])) * 0.5 if ew != null and ew.has("min") else 3.0
	var b := roundf(6.0 + wd * 0.5 + float(m.plvl) * 1.2 + float(m.area_lvl) * 1.5)
	var w := {"n": "", "d": maxf(4.0, roundf(b * float(ty[1]) * float(pf[1]))), "r": ty[2], "pc": int(ty[3]), "sp": ty[4], "rg": ty[5], "k": ty[6], "c": ty[7], "cr": 0.2 if ty[0] == "狙い弩" else 0.0, "spl": 1.0 if ty[6] == "r" else 0.0}
	var pool := AF.duplicate()
	pool.shuffle()
	var nm := ""
	for a in pool.slice(0, 2 if pf[1] >= 1.3 else (1 if randf() < 0.5 else 0)):
		nm += a[0]
		match a[1]:
			"cr": w["cr"] += 0.25
			"pc": w["pc"] += 1
			"rm": w["r"] *= 1.25
			"sp2": w["spl"] = maxf(w["spl"], 0.6)
			"dm": w["d"] = roundf(w["d"] * 1.3)
	w["n"] = String(pf[0]) + nm + String(ty[0])
	return w

func start(li: int) -> void:
	if on or m.gold < fee(li):
		return
	m.gold -= fee(li)
	m.save_game()
	m.wu.close()
	var w := weapon()
	var n0: int = 5 + m.plvl / 15
	var ref: float = w["d"] * w["r"] * float(n0) * (1.0 + w["cr"] * 1.5)
	s = {"li": li, "f": LV[li][1], "fee": fee(li), "w": w, "n": float(n0), "n0": float(n0), "nmax": float(n0), "sx": 0.0, "tx": 0.0, "cz": 0.0, "v": 7.0, "dmM": 1.0, "rtM": 1.0, "ob": [], "t": 0.0, "kills": 0.0, "tot": 0.0, "over": false, "h": maxf(6.0, roundf(w["d"] * 0.5)), "ref": ref,
		"txs": [], "pt": [], "zn": [], "sh": 0.0, "fl": 0.0, "ba": 2.5, "cap": "", "capT": 0.0, "ph": 1, "al": [], "rg": [], "mt": [], "bm": [], "boost": 0.0, "shield": 0, "bonus": 0, "caps": 0, "bn": {}, "evq": [], "warn": false,
		"end": mode == 1, "stage": 0, "seg": 30.0, "z0": 40.0, "segN": 0, "sgT": 0.0, "sgM": 1.0, "veh": [], "shl": [], "gid": 0, "eb": [], "heat": 100.0, "oh": false, "fm": 1.0, "tg": null}
	var fl: int = clampi(m.floor_no + (1 if li >= 3 else 0) + (1 if li >= 4 else 0), 1, m.Areas.FLOORS)
	s["act"] = int(m.Areas.area(fl)[0])
	s["bname"] = String(m.Areas.area(fl)[3])
	s["btype"] = String(m.BOSS_DEF[clampi(fl - 1, 0, m.BOSS_DEF.size() - 1)][0])
	var fam: Array = m.MonData.FAM[fl - 1].filter(func(t): return m._mon_tex(t) != null)
	if fam.is_empty():
		fam = ["zombie", "skeleton"]
	s["fam"] = fam
	s["bat"] = ["lane", "shoot", "gap", "laser", "rain", "summon"]
	var ns := 5 if mode == 1 else 12
	for i in ns:
		_seg(i)
	s["segN"] = ns
	s["boss"] = _o("B", 0.0, 1e9 if mode == 1 else float(s["z0"]) + 12.0 * float(s["seg"]) + 10.0, 0.5, 130.0)
	if mode == 0:
		s["ob"].append(s["boss"])
		var ev := ["sup", "wave", "strafe", "chest", "heli", "mortar", "air"]
		ev.shuffle()
		for i in 7:
			s["evq"].append([float(s["z0"]) + [2.0, 3.0, 4.0, 6.0, 7.0, 9.0, 10.0][i] * float(s["seg"]) - 26.0, ev[i]])
	else:
		s["boss"]["dead"] = true
	keys = {}
	fing = {}
	end_t = -1.0
	on = true
	layer.visible = true

func _o(k: String, x: float, z: float, ow: float, pend: float) -> Dictionary:
	return {"k": k, "x": x, "z": z, "ow": ow, "pend": pend, "pool": 1.0, "max": 1.0, "h": s["h"], "vz": 0.0, "sd": randf() * 99.0, "dead": false, "hit": 0.0, "kd": "n"}

const LN := [-0.6, 0.0, 0.6]
func _foe(x: float, z: float, pend: float, kd: String, i: int) -> void:
	var o := _o("e", x, z, 0.34 if kd == "h" else 0.3, pend * 1.25)
	o["kd"] = kd
	o["ty"] = "brute" if kd == "h" and m._mon_tex("brute") != null else ("wolf" if kd == "r" and m._mon_tex("wolf") != null else s["fam"].pick_random())
	if kd == "h":
		o["h"] = float(s["h"]) * 3.0
	o["vz"] = 2.4 if kd == "r" else 0.0
	o["sht"] = rr(1.5, 2.7) if kd != "r" and i >= 2 and randf() < 0.5 else 0.0
	o["shT"] = rr(0.4, 1.6)
	s["ob"].append(o)

func _seg(i: int) -> void:
	var z: float = float(s["z0"]) + float(i) * float(s["seg"])
	var ln := LN.duplicate()
	ln.shuffle()
	var kd := func() -> String:
		var q := randf()
		return "n" if i < 2 else ("h" if q < 0.18 else ("r" if q < 0.36 else "n"))
	var gt := func(zz: float, combo: bool = false) -> void:
		var o := _o("gs", 0.0, zz, 0.5, 0.0)
		o["combo"] = combo
		o["tm"] = "cmp" if i == 0 else m.Items.pick_w(m.rng, ["cmp", "neg", "gam", "spd", "pwr", "wpn", "veh"], [24, 12, 12, 10, 10, 6, 22])
		s["ob"].append(o)
	var r := 0.0 if i == 0 else randf()
	if i == 0:
		gt.call(z)
	elif r < 0.3:
		gt.call(z)
		if randf() < 0.6:
			gt.call(z + 9.0)
	elif r < 0.5:
		gt.call(z, true)
	elif r < 0.68:
		var ng := 1 if randf() < 0.5 else 2
		for q in ng:
			_foe(ln[q], z, rr(2.0 if ng == 1 else 1.4, 3.6 if ng == 1 else 2.6), kd.call(), i)
	elif r < 0.8:
		for q in 2 + (1 if randf() < 0.4 else 0):
			_barrel(ln[q], z)
	else:
		gt.call(z)
		_foe(LN.pick_random(), z + 15.0, rr(1.8, 3.0), kd.call(), i)
	if i >= 1 and randf() < 0.4:
		var mw := "m" if randf() < 0.55 else "w"
		s["ob"].append(_o(mw, LN.pick_random(), z + rr(4.0, 22.0), 0.13 if mw == "m" else 0.28, 0.1 if mw == "m" else 0.8))
	if i >= 3 and randf() < 0.16:
		_foe(LN.pick_random(), z + rr(6.0, 18.0), 2.6 + randf(), "h", 0)
		s["ob"][-1]["art" if randf() < 0.55 else "snp"] = true
		s["ob"][-1]["at"] = rr(1.0, 2.5)
	if i >= 1 and randf() < (0.3 if s["end"] else 0.42):
		var ep := randf() < 0.2 + float(s["li"]) * 0.04
		var o := _o("c", LN.pick_random(), z + 14.0, 0.2, (1.1 + randf() * 0.6) * (1.3 if ep else 0.7))
		o["bx"] = o["x"]
		o["ty"] = s["fam"].pick_random() if randf() < 0.6 else ["brute", "mage", "wolf", "necro"].pick_random()
		o["ab"] = ABO.get(o["ty"], AB.keys()[absi(hash(o["ty"])) % AB.size()])
		o["ep"] = ep
		o["vz"] = 1.3
		s["ob"].append(o)
	if s["end"] and i >= 2 and i % 3 == 2:
		s["evq"].append([z - 26.0, ["sup", "wave", "strafe", "chest", "heli", "mortar", "air"].pick_random()])

func _barrel(x: float, z: float) -> void:
	var o := _o("b", x, z, 0.15, rr(0.7, 1.2) * 0.5)
	var r := randf()
	if r < 0.12:
		var k: String = ["tank", "heli", "jeep"].pick_random()
		o["rw"] = ["veh", k, VN[k], Color(0.62, 0.91, 0.69)]
	elif r < 0.5:
		o["rw"] = ["sq", roundf(float(s["n0"]) * rr(0.6, 1.2) + 2.0), "隊員", Color(0.5, 0.82, 1.0)]
	elif r < 0.8:
		o["rw"] = ["pw", 1.18, "威力↑", Color(1.0, 0.6, 0.42)]
	else:
		o["rw"] = ["rt", 1.15, "連射↑", Color(1.0, 0.89, 0.48)]
	s["ob"].append(o)

func _gates(o: Dictionary) -> void:
	var n := maxf(2.0, s["n"])
	var z: float = o["z"]
	var g := func(t: String, v: float) -> Dictionary:
		var q := _o("g", 0.0, z, 0.5, 0.0)
		q["t"] = t
		q["v"] = v
		q["gid"] = 0
		q["used"] = false
		return q
	var vk := func() -> String:
		var r := randf()
		return "tank" if r < 0.4 else ("heli" if r < 0.75 else "jeep")
	var A: Dictionary
	var B: Dictionary
	match o["tm"]:
		"cmp":
			A = g.call("x", 2.0)
			B = g.call("+", roundf(n * rr(0.8, 1.3) + 1.0))
		"neg":
			A = g.call("/", 2.0)
			B = g.call("-", roundf(n * rr(0.35, 0.8)) + 1.0)
		"gam":
			A = g.call("?", 0.0)
			B = g.call("+", roundf(n * 0.5) + 2.0)
		"spd":
			A = g.call("sp", 1.4)
			B = g.call("sl", 0.7)
		"pwr":
			A = g.call("pw", 1.25)
			B = g.call("+", roundf(n * 0.45) + 2.0)
		"veh":
			A = g.call(vk.call(), 0.0)
			B = g.call("+", roundf(n * rr(0.9, 1.7)) + 2.0)
		_:
			A = g.call("wp", 0.0)
			B = g.call("+", roundf(n * 0.6) + 2.0)
	var one := func() -> Dictionary:
		var r := randf()
		if r < 0.3: return g.call("+", roundf(n * rr(0.4, 1.0)) + 1.0)
		if r < 0.42: return g.call("x", 2.0)
		if r < 0.54: return g.call("-", roundf(n * rr(0.2, 0.5)) + 1.0)
		if r < 0.62: return g.call("/", 2.0)
		if r < 0.7: return g.call("?", 0.0)
		if r < 0.78: return g.call("pw", 1.25)
		if r < 0.84: return g.call("rt", 1.2)
		return g.call(vk.call(), 0.0)
	var lay: String = "pair" if o["tm"] == "cmp" and z < float(s["z0"]) + 15.0 else m.Items.pick_w(m.rng, ["pair", "tri", "off", "stag", "gap", "zig"], [32, 12, 14, 14, 13, 15])
	var sw := 1.0 if randf() < 0.5 else -1.0
	s["gid"] += 1
	var out: Array = [A, B]
	match lay:
		"pair":
			A["x"] = -0.5 * sw
			B["x"] = 0.5 * sw
		"tri":
			var C: Dictionary = one.call()
			A["x"] = -0.67 * sw
			C["x"] = 0.67 * sw
			out.append(C)
			for q in out:
				q["ow"] = 0.33
		"off":
			A["x"] = -0.7 * sw
			B["x"] = -0.08 * sw
			A["ow"] = 0.3
			B["ow"] = 0.3
		"gap":
			A["x"] = -0.68 * sw
			B["x"] = 0.68 * sw
			A["ow"] = 0.3
			B["ow"] = 0.3
		"stag":
			A["x"] = -0.5 * sw
			B["x"] = 0.5 * sw
			B["z"] = z + 9.0
		_:
			out = [one.call(), one.call(), one.call()]
			for q in 3:
				out[q]["x"] = (-0.6 if q != 1 else 0.6) * sw
				out[q]["ow"] = 0.42
				out[q]["z"] = z + 8.0 * float(q)
	if not (lay in ["stag", "zig"]):
		for q in out:
			q["gid"] = s["gid"]
	s["ob"].append_array(out)
	if o["combo"]:
		var t: Dictionary = out.pick_random()
		_foe(float(t["x"]) * 1.1, float(t["z"]) + 12.0, 1.3 + randf() * 0.8, "n", 0)

func _mat(o: Dictionary) -> void:
	if o["k"] == "gs":
		o["dead"] = true
		_gates(o)
		return
	var gr := maxf(1.0, float(s["n"]) / float(s["n0"]))
	if o["k"] == "B":
		o["pool"] = float(s["ref"]) * float(o["pend"]) * float(s["f"]) * sqrt(gr)
		o["h"] = maxf(s["h"], roundf(o["pool"] / 400.0))
	else:
		o["pool"] = float(s["ref"]) * float(o["pend"]) * float(s["f"]) * (1.0 + float(s["stage"]) * 0.3 if s["end"] else 1.0) * pow(gr, 0.72)
		if o["k"] == "e":
			s["tot"] += ceilf(o["pool"] / o["h"])
	o["max"] = o["pool"]
	o["pend"] = 0.0

# ================================================= 進める
func S0() -> float:
	var w: Dictionary = s["w"]
	return s["n"] * w["d"] * s["dmM"] * w["r"] * s["rtM"] * (1.0 + w["cr"] * 1.5) * (1.6 if s["boost"] > 0.0 else 1.0)
func cols() -> int:
	return clampi(int(ceil(sqrt(minf(s["n"], 42.0) * 1.3))), 1, 7)
func ext() -> float:
	return minf(0.55, float(cols()) * 0.037 * 1.05 + 0.03)
func tx(t: String, c: Color) -> void:
	s["txs"].append({"t": 0.0, "s": t, "c": c, "x": s["sx"]})
func part(x: float, z: float, n: int, c: Color, sp: float = 0.6, life: float = 0.7, h0: float = 0.2) -> void:
	if s["pt"].size() > 420:
		return
	for i in n:
		s["pt"].append({"x": x + rr(-0.1, 0.1), "z": z, "h": h0, "vx": rr(-0.5, 0.5) * sp, "vz": rr(-0.3, 0.7) * sp * 8.0, "vh": randf() * sp * 1.6, "t": 0.0, "l": life * rr(0.6, 1.2), "c": c, "s": rr(0.6, 1.4)})
func ring(x: float, z: float, c: Color, mx: float = 1.0) -> void:
	s["rg"].append({"x": x, "z": z, "t": 0.0, "c": c, "m": mx})
func banner(t: String, sub: String, c: Color, sh: float = 0.5) -> void:
	s["bn"] = {"t": 0.0, "a": t, "b": sub, "c": c}
	s["sh"] = maxf(s["sh"], sh)
	m.tone("square", 520.0, 260.0, 0.3, 0.06)
func hurt(loss: float, _t: String = "") -> void:
	if s["shield"] > 0:
		s["shield"] -= 1
		tx("守りの盾！", Color(0.62, 0.91, 1.0))
		part(s["sx"], s["cz"] + 1.0, 16, Color(0.62, 0.91, 1.0))
		return
	loss = minf(s["n"], maxf(1.0, roundf(loss)))
	s["n"] -= loss
	s["fl"] = 0.3
	s["sh"] = maxf(s["sh"], 0.5)
	tx("-%d" % int(loss), Color(1.0, 0.42, 0.35))
	m.tone("sawtooth", 160.0, 60.0, 0.3, 0.08)
func dmg(o: Dictionary, d: float) -> void:
	d = minf(d, o["pool"])
	if d <= 0.0:
		return
	o["pool"] -= d
	if o["k"] == "e":
		s["kills"] += d / float(o["h"])
	o["hit"] = 0.08
func targets(lo: float, hi: float) -> Array:
	return s["ob"].filter(func(o): return not o["dead"] and o["k"] in ["e", "b", "B"] and o["pend"] <= 0.0 and o["z"] - s["cz"] > lo and o["z"] - s["cz"] < hi)
func add_n(k: float) -> void:
	s["n"] = minf(400.0, s["n"] + k)
	s["nmax"] = maxf(s["nmax"], s["n"])
func vehicle(k: String) -> void:
	if k == "jeep":
		s["shield"] = mini(3, int(s["shield"]) + 2)
		add_n(ceilf(s["n"] * 0.2) + 2.0)
	s["veh"].append({"k": k, "t": 0.0, "l": {"tank": 20.0, "heli": 16.0, "jeep": 14.0}[k], "cd": 0.8, "ox": 0.0})
	if s["veh"].size() > 2:
		s["veh"].pop_front()
	banner(VN[k] + "が加わった！", {"tank": "大きな砲で、まとめて吹き飛ばす", "heli": "空から炎を降らせる", "jeep": "盾と矢で支える"}[k], Color(0.62, 0.91, 0.69), 0.4)

func kill(o: Dictionary) -> void:
	if o["dead"]:
		return
	o["dead"] = true
	var x: float = o["x"]
	var z: float = o["z"]
	match o["k"]:
		"e":
			part(x, z, 16, Color(0.75, 0.1, 0.08), 0.5, 0.8)
		"m", "w":
			part(x, z, 18, Color(1.0, 0.69, 0.44))
			ring(x, z, Color(1.0, 0.69, 0.44), 0.8)
		"c":
			s["al"].append({"ty": o["ty"], "ab": o["ab"], "ep": o["ep"], "t": 0.0, "cd": 1.2, "l": 45.0 if o["ep"] else 30.0, "ox": 0.0})
			if s["al"].size() > 3:
				s["al"].pop_front()
			s["caps"] += 1
			banner("仲間になった！", ("【伝説】" if o["ep"] else "") + String(m.MonData.MT.get(o["ty"], {"n": o["ty"]}).get("n", "")) + "：" + String(AB[o["ab"]][0]), Color(1.0, 0.82, 0.3) if o["ep"] else Color(0.56, 0.91, 1.0))
			part(x, z, 36, Color(0.56, 0.91, 1.0), 0.8, 1.2)
			m.tone("triangle", 500.0, 1300.0, 0.5, 0.08)
		"b":
			var r: Array = o["rw"]
			match r[0]:
				"veh": vehicle(r[1])
				"bn":
					s["bonus"] += 1
					m.gold += int(float(s["fee"]) * 0.8)
				"sq": add_n(r[1])
				"pw": s["dmM"] *= r[1]
				"rt": s["rtM"] *= r[1]
			tx("+%d 隊員" % int(r[1]) if r[0] == "sq" else String(r[2]), r[3])
			part(x, z, 26, r[3], 0.6, 1.0)
			m.tone("triangle", 500.0, 900.0, 0.2, 0.05)
		"B":
			part(x, z, 90, Color(1.0, 0.7, 0.35), 1.0, 1.6, 0.6)
			s["sh"] = 1.0
			finish(true)

func _process(dt: float) -> void:
	if not on:
		return
	dt = minf(dt, 0.05)
	if m.cloud != null and m.cloud.is_open():
		return
	if end_t >= 0.0:
		end_t -= dt
		if end_t < 0.0:
			on = false
			layer.visible = false
			m.page = "rushres"
			m.ph.pick = {}
			return
	step(dt)
	cv.queue_redraw()

func step(dt: float) -> void:
	s["t"] += dt
	for k in ["rg", "txs", "pt"]:
		for q in s[k]:
			q["t"] += dt
	s["rg"] = s["rg"].filter(func(q): return q["t"] < 0.7)
	s["txs"] = s["txs"].filter(func(q): return q["t"] < 1.2)
	for q in s["pt"]:
		q["x"] += q["vx"] * dt
		q["z"] += q["vz"] * dt
		q["h"] = maxf(0.0, q["h"] + q["vh"] * dt)
		q["vh"] -= 1.6 * dt
	s["pt"] = s["pt"].filter(func(q): return q["t"] < q["l"])
	if not s["bn"].is_empty():
		s["bn"]["t"] += dt
		if s["bn"]["t"] > 2.2:
			s["bn"] = {}
	s["sh"] = maxf(0.0, s["sh"] - dt * 1.6)
	s["fl"] = maxf(0.0, s["fl"] - dt)
	s["capT"] = maxf(0.0, s["capT"] - dt)
	if s["over"]:
		return
	var w: Dictionary = s["w"]
	var dir := (1.0 if keys.has("R") else 0.0) - (1.0 if keys.has("L") else 0.0)
	s["tx"] += dir * 1.7 * dt
	var held: bool = keys.has("A") or fing.values().has("A")
	if held and s["heat"] > 0.0 and not s["oh"]:
		s["fm"] = 1.7
		s["heat"] -= 40.0 * dt
		if s["heat"] <= 0.0:
			s["heat"] = 0.0
			s["oh"] = true
	else:
		s["fm"] = 1.0
		s["heat"] = minf(100.0, s["heat"] + 25.0 * dt)
		if s["heat"] >= 30.0:
			s["oh"] = false
	var ex := ext()
	var lim := maxf(0.0, 1.0 - ex)
	s["tx"] = clampf(s["tx"], -lim, lim)
	s["sx"] += (s["tx"] - s["sx"]) * minf(1.0, dt * 10.0)
	var B: Dictionary = s["boss"]
	s["sgT"] = maxf(0.0, s["sgT"] - dt)
	s["v"] = minf(17.0, 7.0 * (1.0 + float(s["li"]) * 0.1) * (1.0 + (minf(1.4, s["cz"] / 1200.0) if s["end"] else minf(1.0, s["cz"] / 360.0))) * (s["sgM"] if s["sgT"] > 0.0 else 1.0))
	if B["z"] - s["cz"] > 8.0:
		s["cz"] += s["v"] * dt
	if s["end"]:
		while float(s["segN"]) * s["seg"] + s["z0"] < s["cz"] + 130.0:
			_seg(s["segN"])
			s["segN"] += 1
		var st := int(s["cz"] / (s["seg"] * 10.0))
		if st > s["stage"]:
			s["stage"] = st
			banner("STAGE %d 突破！" % st, "報酬を確保　／　ここから速く、手強くなる", Color(0.56, 1.0, 0.63), 0.6)
	for o in s["ob"].duplicate():
		if not o["dead"] and (o["pend"] > 0.0 or o["k"] == "gs") and o["z"] - s["cz"] < 90.0:
			_mat(o)
	var fight: bool = B["z"] - s["cz"] <= 8.01 and not B["dead"]
	for o in s["ob"]:
		if o["vz"] != 0.0 and not o["dead"] and o["z"] - s["cz"] < 60.0:
			o["z"] -= o["vz"] * dt
		if o["k"] == "c":
			o["x"] = o["bx"] + sin(s["t"] * 1.4 + o["sd"]) * 0.14
		o["hit"] = maxf(0.0, o["hit"] - dt)
	# 射撃：前にいる近い物から
	var dps: float = S0() * s["fm"]
	var cand: Array = s["ob"].filter(func(o): return not o["dead"] and o["pend"] <= 0.0 and not (o["k"] in ["g", "gs"]) and o["z"] - s["cz"] >= 0.6 and o["z"] - s["cz"] <= w["rg"] and absf(o["x"] - s["sx"]) < o["ow"] + ex + w["sp"])
	cand.sort_custom(func(a, b): return a["z"] < b["z"])
	var hits := cand.slice(0, w["pc"])
	s["tg"] = hits[0] if not hits.is_empty() else null
	for i in hits.size():
		dmg(hits[i], dps * dt * (0.7 if i > 0 else 1.0))
	if w["spl"] > 0.0 and not hits.is_empty():
		for o in cand:
			if not is_same(o, hits[0]) and absf(o["x"] - hits[0]["x"]) < 0.6 and absf(o["z"] - hits[0]["z"]) < 7.0:
				dmg(o, dps * dt * 0.45 * w["spl"])
	for o in cand:
		if o["pool"] <= 0.001:
			kill(o)
	if s["over"]:
		return
	var shots: float = s["n"] * w["r"] * s["rtM"] * dt * (1.6 if s["boost"] > 0.0 else 1.0) * s["fm"]
	for o in s["ob"]:
		if o["k"] == "g" and not o["dead"] and not o["used"] and o["z"] - s["cz"] >= 0.6 and o["z"] - s["cz"] <= w["rg"] and absf(o["x"] - s["sx"]) < o["ow"] + ex + w["sp"]:
			o["hit"] = 0.1
			match o["t"]:
				"+": o["v"] += shots * 0.04
				"-":
					o["v"] -= shots * 0.03
					if o["v"] <= 0.5:
						o["t"] = "+"
						o["v"] = 1.0
				"x": o["v"] = minf(6.0, o["v"] + shots * 0.0014)
				"/":
					o["v"] -= shots * 0.0022
					if o["v"] <= 1.05:
						o["t"] = "x"
						o["v"] = 1.1
	_veh(dt)
	_foes(dt, ex)
	while not s["evq"].is_empty() and s["cz"] >= s["evq"][0][0]:
		_event(s["evq"].pop_front()[1])
	if not s["warn"] and B["z"] - s["cz"] <= 30.0:
		s["warn"] = true
		banner("来るぞ！", String(s["bname"]) + " が立ちはだかる", Color(1.0, 0.29, 0.23), 0.9)
	_allies(dt)
	_touching(ex)
	if fight:
		_boss(dt, ex)
	_zones(dt, ex)
	s["ob"] = s["ob"].filter(func(o): return not o["dead"] or is_same(o, B))
	if s["n"] <= 0.0:
		s["n"] = 0.0
		finish(false)

func _veh(dt: float) -> void:
	var si := 0
	for v in s["veh"]:
		v["t"] += dt
		v["l"] -= dt
		v["cd"] -= dt
		if v["k"] == "heli":
			v["ox"] += (sin(v["t"] * 1.1) * 0.55 - v["ox"]) * minf(1.0, dt * 3.0)
		else:
			v["ox"] += ((1.0 if si % 2 == 1 else -1.0) * (float(cols()) * 0.08 + 0.34) - v["ox"]) * minf(1.0, dt * 5.0)
			si += 1
		var T := targets(0.8, 52.0)
		T.sort_custom(func(a, b): return a["z"] < b["z"])
		if v["cd"] <= 0.0 and not T.is_empty():
			var o: Dictionary = T[0] if v["k"] != "heli" else T[randi() % mini(T.size(), 4)]
			var c: Array = {"tank": [1.5, 1.33, 1.0, 0.45, Color(1.0, 0.85, 0.56)], "heli": [0.4, 0.3, 0.5, 0.32, Color(1.0, 0.5, 0.3)], "jeep": [0.22, 0.11, 0.0, 0.14, Color(1.0, 0.95, 0.63)]}[v["k"]]
			v["cd"] = c[0]
			s["shl"].append({"x": s["sx"] + v["ox"], "o": o, "d": S0() * c[1], "sp": c[2], "t": 0.0, "du": c[3], "c": c[4], "up": v["k"] == "heli"})
	s["veh"] = s["veh"].filter(func(v): return v["l"] > 0.0)
	for h in s["shl"]:
		h["t"] += dt
		if h["t"] >= h["du"] and not h.has("dn"):
			h["dn"] = true
			var o: Dictionary = h["o"]
			if not o["dead"]:
				dmg(o, h["d"])
				if h["sp"] > 0.0:
					for q in targets(-1.0, 70.0):
						if not is_same(q, o) and absf(q["x"] - o["x"]) < 0.6 * h["sp"] and absf(q["z"] - o["z"]) < 6.0 * h["sp"]:
							dmg(q, h["d"] * 0.5)
				if o["pool"] <= 0.001:
					kill(o)
			part(o["x"], o["z"], 14 if h["sp"] > 0.0 else 4, h["c"], 0.7, 0.5)
	s["shl"] = s["shl"].filter(func(h): return h["t"] < h["du"] + 0.05)

func _foes(dt: float, ex: float) -> void:
	for o in s["ob"]:
		if o["dead"] or o["k"] != "e" or o["pend"] > 0.0:
			continue
		var d: float = o["z"] - s["cz"]
		if d < 6.0 or d > 42.0:
			continue
		if o.get("sht", 0.0) > 0.0:
			o["shT"] -= dt
			if o["shT"] <= 0.0:
				o["shT"] = o["sht"] * rr(0.85, 1.15)
				for q in (1 if o["kd"] == "h" or randf() < 0.6 else 2):
					var aim := clampf(s["sx"] + rr(-0.15, 0.15) + (0.25 if q > 0 else 0.0), -0.95, 0.95)
					s["eb"].append({"x": o["x"], "z": o["z"], "lv": (aim - o["x"]) / maxf(0.3, d / (9.0 + s["v"])), "vz": 9.0, "big": o["kd"] == "h", "t": 0.0})
		if o.has("at"):
			o["at"] -= dt
			if o["at"] <= 0.0:
				if o.has("art"):
					o["at"] = 3.4
					for q in 3:
						zone("rain", s["sx"] if q == 0 else clampf(s["sx"] + rr(-0.6, 0.6), -0.9, 0.9), 0.15, -float(q) * 0.3, 1.15, 0.1)
					cap("投石！ 足元の赤い印から離れろ")
				else:
					o["at"] = 4.0
					zone("laser", s["sx"], 0.12, 0.0, 1.3, 0.2)
					cap("狙われている！ 動き続けろ")
	for b in s["eb"]:
		b["t"] += dt
		b["z"] -= b["vz"] * dt
		b["x"] += b["lv"] * dt
		if b["z"] - s["cz"] <= 0.6:
			b["t"] = 99.0
			if absf(b["x"] - s["sx"]) < (0.14 if b["big"] else 0.07) + ex:
				part(b["x"], b["z"], 10, Color(1.0, 0.54, 0.35), 0.5, 0.5)
				hurt(ceilf(s["n"] * (0.1 if b["big"] else 0.05)) + 1.0)
	s["eb"] = s["eb"].filter(func(b): return b["t"] < 6.0)

func zone(ty: String, x: float, w: float, t: float, du: float, pc: float) -> void:
	s["zn"].append({"ty": ty, "x": x, "w": w, "t": t, "du": du, "pc": pc, "f": false, "fz": 0.0, "d": rr(1.0, 4.0)})
func cap(t: String) -> void:
	s["cap"] = t
	s["capT"] = 1.8

func _allies(dt: float) -> void:
	s["boost"] = maxf(0.0, s["boost"] - dt)
	for i in s["al"].size():
		var a: Dictionary = s["al"][i]
		a["ox"] += ((1.0 if i % 2 == 1 else -1.0) * (float(cols()) * 0.08 + 0.12 + 0.15 * float(i / 2)) - a["ox"]) * minf(1.0, dt * 6.0)
		a["l"] -= dt
		a["cd"] -= dt
		if a["cd"] <= 0.0:
			a["cd"] = float(AB[a["ab"]][1]) * (0.75 if a["ep"] else 1.0) * rr(0.9, 1.1)
			var T := targets(0.8, 48.0)
			if T.is_empty() and not (a["ab"] in ["heal", "shield", "volley"]):
				continue
			var pw := S0() * (1.8 if a["ep"] else 1.0)
			var x: float = s["sx"] + a["ox"]
			tx(AB[a["ab"]][0], Color(1.0, 0.82, 0.3) if a["ep"] else Color(0.75, 0.91, 1.0))
			T.sort_custom(func(p, q): return p["z"] < q["z"])
			match a["ab"]:
				"quake":
					for o in T:
						if o["z"] - s["cz"] < 30.0:
							dmg(o, pw * 0.5)
					ring(x, s["cz"] + 3.0, Color(1.0, 0.85, 0.56), 3.0)
					s["sh"] = maxf(s["sh"], 0.35)
				"meteor":
					T.shuffle()
					for o in T.slice(0, 3):
						s["mt"].append({"o": o, "t": 0.0, "d": pw * 0.85})
				"charge":
					for o in T.filter(func(q): return absf(q["x"] - x) < 0.32).slice(0, 4):
						dmg(o, pw * 1.1)
					part(x, s["cz"] + 8.0, 26, Color(0.81, 0.91, 1.0), 1.0, 0.6)
				"heal":
					add_n(ceilf(s["n0"] * 0.7) + 1.0)
					part(s["sx"], s["cz"] + 1.0, 26, Color(0.56, 1.0, 0.63))
				"bomb":
					for o in T:
						if is_same(o, T[0]) or (absf(o["x"] - T[0]["x"]) < 0.6 and absf(o["z"] - T[0]["z"]) < 6.0):
							dmg(o, pw * (1.2 if is_same(o, T[0]) else 0.6))
					ring(T[0]["x"], T[0]["z"], Color(1.0, 0.6, 0.35), 1.6)
				"volley":
					s["boost"] = 4.5
				"shield":
					s["shield"] = mini(2, int(s["shield"]) + 1)
	s["al"] = s["al"].filter(func(a): return a["l"] > 0.0)
	for q in s["mt"]:
		q["t"] += dt
		if q["t"] >= 0.55 and not q.has("dn"):
			q["dn"] = true
			if not q["o"]["dead"]:
				dmg(q["o"], q["d"])
				part(q["o"]["x"], q["o"]["z"], 26, Color(1.0, 0.6, 0.29), 0.9, 0.8)
				ring(q["o"]["x"], q["o"]["z"], Color(1.0, 0.54, 0.23), 1.2)
	s["mt"] = s["mt"].filter(func(q): return q["t"] < 0.9)
	for b in s["bm"]:
		b["t"] += dt
		if b["t"] >= 0.0 and not b.has("dn"):
			b["dn"] = true
			for o in targets(-1.0, 70.0):
				if absf(o["x"] - b["x"]) < 0.42 and absf(o["z"] - b["z"]) < 6.0:
					dmg(o, S0() * 0.5)
			part(b["x"], b["z"], 22, Color(1.0, 0.69, 0.31), 0.9, 0.8)
			ring(b["x"], b["z"], Color(1.0, 0.75, 0.44), 1.3)
	s["bm"] = s["bm"].filter(func(b): return b["t"] < 0.6)
	for o in targets(-1.0, 70.0):
		if o["pool"] <= 0.001:
			kill(o)

func _touching(ex: float) -> void:
	for o in s["ob"].duplicate():
		if o["dead"] or o["pend"] > 0.0:
			continue
		var d: float = o["z"] - s["cz"]
		var near: bool = d <= 0.7 and absf(o["x"] - s["sx"]) < o["ow"] + ex
		match o["k"]:
			"g":
				if not o["used"] and d <= 0.3:
					o["used"] = true
					if absf(s["sx"] - o["x"]) < o["ow"]:
						if o["gid"] != 0:
							for q in s["ob"]:
								if q["k"] == "g" and q["gid"] == o["gid"]:
									q["used"] = true
						_through(o)
			"c":
				if near:
					o["dead"] = true
					tx("逃げられた…", Color(0.81, 0.85, 1.0))
					hurt(ceilf(s["n"] * 0.04) + 1.0)
			"m", "w":
				if near:
					o["dead"] = true
					part(o["x"], o["z"], 18, Color(1.0, 0.6, 0.29), 0.8, 0.7)
					hurt(ceilf(s["n"] * (0.1 if o["k"] == "m" else 0.15)) + 1.0)
			"e", "b":
				if near:
					o["dead"] = true
					hurt(ceilf(o["pool"] / o["h"] * (0.4 if o["k"] == "b" else (1.5 if o["kd"] == "h" else 1.0)) * 1.25))
		if d < -4.0:
			o["dead"] = true

func _through(o: Dictionary) -> void:
	var good := Color(0.56, 0.91, 1.0)
	var bad := Color(1.0, 0.48, 0.42)
	var v: float = roundf(o["v"])
	var vd: float = roundf(o["v"] * 10.0) / 10.0
	match o["t"]:
		"+":
			add_n(v)
			tx("+%d" % int(v), good)
		"x":
			add_n(roundf(s["n"] * (vd - 1.0)))
			tx("×%s" % vd, good)
		"-":
			s["n"] = maxf(0.0, s["n"] - v)
			tx("-%d" % int(v), bad)
			s["fl"] = 0.25
		"/":
			s["n"] = ceilf(s["n"] / vd)
			tx("÷%s" % vd, bad)
			s["fl"] = 0.25
		"?":
			if randf() < 0.5:
				add_n(s["n"] * 2.0)
				tx("×3 当たり！", Color(0.85, 0.63, 1.0))
			else:
				s["n"] = ceilf(s["n"] / 2.0)
				tx("÷2 はずれ…", bad)
				s["fl"] = 0.25
		"sp":
			s["sgM"] = 1.4
			s["sgT"] = 7.0
			add_n(ceilf(s["n"] * 0.35) + 1.0)
			tx("加速！", Color(1.0, 0.6, 0.35))
		"sl":
			s["sgM"] = 0.7
			s["sgT"] = 7.0
			tx("減速", good)
		"pw":
			s["dmM"] *= o["v"]
			tx("威力UP！", Color(1.0, 0.69, 0.44))
		"rt":
			s["rtM"] *= o["v"]
			tx("連射UP！", Color(1.0, 0.89, 0.48))
		"wp":
			s["w"] = weapon()
			tx("武器が変わった！", Color(0.85, 0.69, 1.0))
			cap("新しい武器：" + s["w"]["n"])
		_:
			vehicle(o["t"])
	part(s["sx"], s["cz"] + 1.0, 18, good, 0.5, 0.9)
	m.tone("triangle", 600.0, 1000.0, 0.2, 0.05)

func _boss(dt: float, ex: float) -> void:
	var B: Dictionary = s["boss"]
	var pr: float = B["pool"] / B["max"]
	var ph := 3 if pr < 0.33 else (2 if pr < 0.66 else 1)
	if ph > s["ph"]:
		s["ph"] = ph
		cap("主が怒り狂った！" if ph == 2 else "主が最後の力をふりしぼる！")
		s["sh"] = 0.8
		s["ba"] = minf(s["ba"], 1.2)
	s["ba"] -= dt
	if s["ba"] > 0.0 or s["zn"].size() >= 6:
		return
	s["ba"] = rr(1.7, 2.6) * [1.0, 1.0, 0.8, 0.6][ph]
	match s["bat"].pick_random():
		"lane":
			for i in (3 if ph >= 2 else 2):
				zone("lane", rr(-0.75, 0.75), 0.17, -float(i) * 0.25, 1.35, 0.22)
			cap("赤い帯から逃げろ")
		"shoot":
			var nb: int = [5, 5, 6, 7][ph]
			var gap: int = randi() % nb
			for i in nb:
				if i != gap:
					s["eb"].append({"x": 0.0, "z": B["z"], "lv": (-0.8 + 1.6 * float(i) / float(nb - 1)) / ((B["z"] - s["cz"]) / (10.0 + s["v"])), "vz": 10.0, "big": false, "t": 0.0})
			cap("呪いの弾！ すき間をくぐれ")
		"gap":
			zone("gap", rr(-0.6, 0.6), maxf(0.24, ex + 0.1), 0.0, 1.7, 0.3)
			cap("衝撃波！ 緑の場所へ")
		"rain":
			for i in [5, 5, 6, 7][ph]:
				zone("rain", rr(-0.75, 0.75), 0.14, -randf() * 0.9, 1.1, 0.12)
			cap("空から降ってくる！")
		"laser":
			zone("laser", s["sx"], 0.13, 0.0, 1.5, 0.3)
			cap("にらまれた！ 動き続けろ")
		_:
			for i in (3 if ph >= 3 else 2):
				_foe(LN[(i + randi() % 3) % 3], s["cz"] + 9.0 + float(i) * 1.5, 0.0, "r", 0)
				var o: Dictionary = s["ob"][-1]
				o["pool"] = s["ref"] * 0.5 * s["f"]
				o["max"] = o["pool"]
				o["vz"] = 4.5
				s["tot"] += ceilf(o["pool"] / o["h"])
			cap("しもべを呼んだ！")

func _zones(dt: float, ex: float) -> void:
	for z in s["zn"]:
		z["t"] += dt
		if z["ty"] == "laser" and z["t"] < z["du"] * 0.62:
			z["x"] += (s["sx"] - z["x"]) * minf(1.0, dt * 3.2)
		if z["t"] >= z["du"] and not z["f"]:
			z["f"] = true
			z["fz"] = 0.4
			var hit: bool = absf(s["sx"] - z["x"]) > z["w"] if z["ty"] == "gap" else absf(s["sx"] - z["x"]) < z["w"] + ex * 0.65
			part(0.0 if z["ty"] == "gap" else z["x"], s["cz"] + 2.0, 24, Color(1.0, 0.48, 0.23), 0.8, 0.8)
			s["sh"] = maxf(s["sh"], 0.45)
			m.tone("sawtooth", 140.0, 50.0, 0.3, 0.07)
			if hit:
				hurt(s["n"] * z["pc"] + 2.0)
			elif z["ty"] != "rain":
				tx("かわした！", Color(0.62, 1.0, 0.63))
		if z["f"]:
			z["fz"] -= dt
	s["zn"] = s["zn"].filter(func(z): return not z["f"] or z["fz"] > 0.0)

func _event(e: String) -> void:
	match e:
		"wave":
			banner("群れが来る！", "敵の大群が押し寄せる", Color(1.0, 0.48, 0.35), 0.7)
			for i in 3:
				_foe(LN[i], s["cz"] + 58.0 + float(i) * 3.0, 0.0, "r", 0)
				var o: Dictionary = s["ob"][-1]
				o["pool"] = s["ref"] * rr(0.9, 1.4) * s["f"]
				o["max"] = o["pool"]
				o["vz"] = 3.6
				s["tot"] += ceilf(o["pool"] / o["h"])
		"air":
			banner("空からの助け！", "炎の雨が敵を焼く", Color(1.0, 0.82, 0.44), 0.4)
			for i in 9:
				s["bm"].append({"x": rr(-0.8, 0.8), "z": s["cz"] + rr(8.0, 42.0), "t": -float(i) * 0.22})
		"sup", "chest":
			var c := e == "chest"
			banner("黄金の宝箱！" if c else "補給だ！", "撃って開けろ", Color(1.0, 0.82, 0.3) if c else Color(0.56, 0.91, 1.0), 0.3)
			var o2 := _o("b", LN.pick_random(), s["cz"] + (34.0 if c else 16.0), 0.17, 0.0)
			o2["pool"] = s["ref"] * (0.8 * s["f"] if c else 0.35)
			o2["max"] = o2["pool"]
			o2["chest"] = c
			o2["rw"] = ["bn", 1.0, "お宝！", Color(1.0, 0.82, 0.3)] if c else ["sq", roundf(s["n0"] * 1.6 + 4.0), "補給", Color(0.56, 0.91, 1.0)]
			s["ob"].append(o2)
		"strafe":
			banner("翼の影が走る！", "赤い帯が順に襲う", Color(1.0, 0.48, 0.35), 0.5)
			var dir := 1.0 if randf() < 0.5 else -1.0
			for i in 7:
				zone("lane", dir * (-0.84 + float(i) * 0.28), 0.15, -float(i) * 0.3, 1.0, 0.14)
		"mortar":
			banner("投石の雨！", "足元の赤い印から離れろ", Color(1.0, 0.6, 0.35), 0.5)
			for i in 9:
				zone("rain", s["sx"] if i < 2 else rr(-0.85, 0.85), 0.15, -randf() * 1.4, 1.1, 0.1)
		"heli":
			vehicle("heli")

# ================================================= 終わり
func finish(win: bool, quit: bool = false) -> void:
	if s["over"]:
		return
	s["over"] = true
	var li: int = s["li"]
	var ratio: float = minf(1.0, s["kills"] / s["tot"]) if s["tot"] > 0.0 else 0.0
	var items: Array = []
	var lines: Array = []
	var il: int = m.area_lvl + 1 + li
	var mf: float = float(m.pst.get("mf", 0.0)) + 40.0 + float(li) * 60.0
	var cnt := 0
	var gold := 0
	var xp := 0.0
	var set_p := 0.0
	var t := ""
	if s["end"]:
		var fr := 1.0 if quit else 0.5
		cnt = mini(8, int(float(s["stage"]) * fr)) + int(s["bonus"])
		set_p = 0.05 + float(s["stage"]) * 0.02 if s["stage"] >= 2 else 0.0
		gold = int(round(float(s["fee"]) * (0.5 * float(s["stage"]) * fr + 0.3)))
		xp = roundf(float(m.plvl) * 25.0 * s["f"] * float(1 + int(s["stage"])) * fr)
		var d := int(s["cz"])
		t = "無事に引きあげた" if quit else "部隊は全滅…（報酬は半分）"
		lines = ["距離 %dm%s　STAGE %d　仲間にした数 %d" % [d, "　新記録！" if d > far else "（最高 %dm）" % far, s["stage"], s["caps"]]]
		far = maxi(far, d)
	elif win:
		cnt = 1 + (1 if ratio >= 0.7 else 0) + (1 if s["n"] / maxf(1.0, s["nmax"]) >= 0.5 and li >= 2 else 0) + int(s["bonus"])
		set_p = 0.07 + float(li) * 0.025 + (0.03 if ratio >= 0.7 else 0.0)
		gold = int(round(float(s["fee"]) * (1.6 + ratio)))
		xp = roundf(float(m.plvl) * 40.0 * s["f"] * (1.0 + ratio))
		t = "突撃成功！"
		lines = ["討伐 %d%%　生き残り %d人　仲間にした数 %d" % [int(ratio * 100.0), int(s["n"]), s["caps"]]]
		best = maxi(best, mini(LV.size() - 1, li + 1))
	else:
		gold = 0 if quit else int(round(float(s["fee"]) * 0.3))
		t = "引きあげた" if quit else "部隊は全滅した…"
		lines = ["討伐 %d%%" % int(ratio * 100.0), "赤い印は動いて避け、−と÷の門は撃って＋と×に変えよう"]
	for i in cnt:
		items.append(m.Items.gen(m.rng, il, {"mf": mf, "minRar": "rare"}))
	if randf() < set_p:
		items.append(m.Items.gen(m.rng, clampi(il + 3, 1, m.plvl + 2), {"mf": mf, "rar": "set"}))
	for it in items:
		m.wu.cq_item(it)
		var k: int = m.bag.find(null)
		if k >= 0:
			m.bag[k] = it
		else:
			m.ground.append({"p": m.ppos, "item": it})
	if gold > 0 or xp > 0.0:
		lines.append("金貨 +%sG　経験値 +%d" % [m.wu.comma(gold), int(xp)])
	m.gold += gold
	if xp > 0.0:
		m.gain_xp(xp)
	res = {"t": t, "ok": win or (quit and s["end"]), "l": lines, "it": items}
	var cf := ConfigFile.new()
	cf.set_value("r", "best", best)
	cf.set_value("r", "far", far)
	cf.save(CFG)
	m.save_game()
	end_t = 1.3 if win else 0.7

# ================================================= 操作
func vs() -> Vector2:
	return cv.get_viewport_rect().size
func u() -> float:
	return minf(vs().x, vs().y * 0.72)
func atk_c() -> Vector2:
	return vs() - Vector2(110, 110)
func quit_r() -> Rect2:
	return Rect2(vs().x - 176.0, 14.0, 160.0, 50.0)

func input(ev: InputEvent) -> void:
	if ev is InputEventKey:
		var k: String = {KEY_A: "L", KEY_LEFT: "L", KEY_D: "R", KEY_RIGHT: "R", KEY_SPACE: "A", KEY_J: "A", KEY_K: "A"}.get(ev.keycode, "")
		if k != "":
			if ev.pressed:
				keys[k] = true
			else:
				keys.erase(k)
		elif ev.keycode == KEY_ESCAPE and ev.pressed and not ev.echo:
			finish(false, true)
	elif ev is InputEventScreenTouch or (ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
		var id: int = ev.index if ev is InputEventScreenTouch else 90 + int(ev.button_index)
		if not ev.pressed:
			fing.erase(id)
		elif quit_r().has_point(ev.position):
			finish(false, true)
		elif ev.position.distance_to(atk_c()) < 86.0 or id == 92:
			fing[id] = "A"
		else:
			fing[id] = "D"
			_to(ev.position)
	elif ev is InputEventScreenDrag:
		if fing.get(ev.index, "") == "D":
			_to(ev.position)
	elif ev is InputEventMouseMotion:
		_to(ev.position)

func _to(p: Vector2) -> void:
	s["tx"] = (p.x - vs().x * 0.5) / (u() * 0.46)

# ================================================= 絵
func pj(lx: float, d: float) -> Vector3:
	var v := vs()
	var sc := 14.0 / (14.0 + maxf(d, -5.0))
	return Vector3(v.x * 0.5 + lx * u() * 0.46 * sc, v.y * 0.17 + v.y * 0.65 * sc, sc)
func P2(lx: float, d: float) -> Vector2:
	var q := pj(lx, d)
	return Vector2(q.x, q.y)
func quad(x0: float, x1: float, d0: float, d1: float, c: Color, c2: Color = Color(-1, 0, 0)) -> void:
	var e := c if c2.r < 0.0 else c2
	cv.draw_polygon(PackedVector2Array([P2(x0, d0), P2(x1, d0), P2(x1, d1), P2(x0, d1)]), PackedColorArray([c, c, e, e]))
func ell(c: Vector2, rx: float, ry: float, col: Color, line: float = 0.0) -> void:
	var a := PackedVector2Array()
	for i in 22:
		a.append(c + Vector2(cos(TAU * float(i) / 21.0) * rx, sin(TAU * float(i) / 21.0) * ry))
	if line > 0.0:
		cv.draw_polyline(a, col, line, true)
	elif rx > 0.5 and ry > 0.5:
		a.resize(21)
		cv.draw_colored_polygon(a, col)
func label(t: String, c: Vector2, fs: float, col: Color, w: float = 400.0) -> void:
	var f := ThemeDB.fallback_font
	var z := maxi(9, int(fs))
	cv.draw_string_outline(f, c + Vector2(-w * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_CENTER, w, z, maxi(4, z / 4), Color(0.04, 0.01, 0.01, 0.92 * col.a))
	cv.draw_string(f, c + Vector2(-w * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_CENTER, w, z, col)
func glow(c: Vector2, r: float, col: Color) -> void:
	cv.draw_texture_rect(m.glow_tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)
## 敵の絵。row=1 正面 5 後ろ姿
func mon(ty: String, x: float, y: float, h: float, ph: float, col: Color, row: int = 1, atk: bool = false) -> void:
	var t: Texture2D = m._mon_tex(ty)
	if t == null:
		return
	var z := h / 0.60
	cv.draw_texture_rect_region(t, Rect2(x - z * 0.58, y - z * 0.94, z, z), m._msrc(t, 7 if atk else int(fposmod(ph, 1.0) * 6.0), row), col)

func _draw() -> void:
	if s.is_empty():
		return
	var v := vs()
	var U := u()
	var t: float = s["t"]
	var cz: float = s["cz"]
	if s["sh"] > 0.0:
		var a: float = s["sh"] * U * 0.02
		cv.draw_set_transform(Vector2(randf_range(-a, a), randf_range(-a, a)))
	var pal: Dictionary = m.Areas.PAL[s["act"]]
	var hy := v.y * 0.17
	var fog: Color = (pal["en"] as Color).lerp(Color(0.3, 0.05, 0.05), 0.55).darkened(0.55)
	# 空と月と遠くの森
	cv.draw_polygon(PackedVector2Array([Vector2(-20, -20), Vector2(v.x + 20, -20), Vector2(v.x + 20, hy + 6), Vector2(-20, hy + 6)]), PackedColorArray([Color(0.015, 0.01, 0.025), Color(0.015, 0.01, 0.025), fog, fog]))
	glow(Vector2(v.x * 0.76, hy * 0.55), 130.0, Color(1.0, 0.25, 0.15, 0.5))
	cv.draw_circle(Vector2(v.x * 0.76, hy * 0.55), 30.0, Color(0.85, 0.25, 0.18))
	for i in 46:
		var bx := v.x * float(i) / 45.0
		var bh: float = 14.0 + 34.0 * m.skin._rnd(float(i) * 3.1)
		cv.draw_colored_polygon(PackedVector2Array([Vector2(bx - 9, hy + 6), Vector2(bx + 9, hy + 6), Vector2(bx + 3.0 * sin(float(i)), hy + 6.0 - bh)]), Color(0.02, 0.015, 0.02))
	# 地面と道
	var g0: Color = (pal["fl"] as Color).darkened(0.55)
	cv.draw_polygon(PackedVector2Array([Vector2(-20, hy), Vector2(v.x + 20, hy), Vector2(v.x + 20, v.y + 20), Vector2(-20, v.y + 20)]), PackedColorArray([fog.darkened(0.3), fog.darkened(0.3), g0, g0]))
	quad(-1.12, 1.12, -5.0, 300.0, Color(0.20, 0.17, 0.16), fog.darkened(0.2))
	var off := fposmod(cz / 4.0, 1.0)
	for i in range(18, -2, -1):
		var d0 := (float(i) - off) * 4.0
		var sh := 0.045 if int(floor(cz / 4.0) + i) % 2 == 0 else 0.0
		var fa := clampf(1.0 - d0 / 60.0, 0.0, 1.0)
		quad(-1.05, 1.05, d0, d0 + 4.0, Color(0.27 + sh, 0.23 + sh, 0.21 + sh, 0.9 * fa))
		var kk := int(floor(cz / 4.0)) + i
		for q in 3:              # 石畳の目地と血のしみ
			var lx := -0.7 + 0.7 * float(q) + (0.35 if kk % 2 == 0 else 0.0)
			cv.draw_line(P2(lx, d0), P2(lx, d0 + 4.0), Color(0.05, 0.03, 0.03, 0.55 * fa), maxf(1.0, 3.0 * pj(0, d0).z))
		cv.draw_line(P2(-1.05, d0), P2(1.05, d0), Color(0.05, 0.03, 0.03, 0.6 * fa), maxf(1.0, 3.5 * pj(0, d0).z))
		if m.skin._rnd(float(kk) * 1.7) > 0.8:
			var bp := pj(m.skin._rnd(float(kk)) * 1.6 - 0.8, d0 + 2.0)
			ell(Vector2(bp.x, bp.y), 40.0 * bp.z, 15.0 * bp.z, Color(0.28, 0.01, 0.01, 0.55 * fa))
	# 道ばた：墓・枯れ木・かがり火
	for j in range(12, -1, -1):
		var zz := (floorf(cz / 9.0) + float(j)) * 9.0
		var dd := zz - cz
		if dd < -4.0:
			continue
		for sd in [-1.0, 1.0]:
			var hh: float = m.skin._rnd(zz * 0.7 + sd * 5.1)
			var q := pj(sd * (1.3 + m.skin._rnd(zz + sd) * 0.8), dd)
			var k: float = q.z * U
			var dk := Color(0.09, 0.07, 0.07).lerp(fog.darkened(0.35), clampf(dd / 70.0, 0.0, 0.9))
			if hh < 0.4:         # 枯れ木
				cv.draw_line(Vector2(q.x, q.y), Vector2(q.x + k * 0.02, q.y - k * 0.34), dk, maxf(1.0, k * 0.022))
				for b in 5:
					var by: float = q.y - k * (0.13 + 0.045 * float(b))
					cv.draw_line(Vector2(q.x + k * 0.01, by), Vector2(q.x + (k * 0.13 if b % 2 == 0 else -k * 0.12), by - k * (0.07 + 0.02 * float(b % 3))), dk, maxf(1.0, k * 0.009))
			elif hh < 0.78:      # 墓
				cv.draw_rect(Rect2(q.x - k * 0.04, q.y - k * 0.10, k * 0.08, k * 0.10), dk.lightened(0.14))
				cv.draw_circle(Vector2(q.x, q.y - k * 0.10), k * 0.04, dk.lightened(0.14))
				cv.draw_line(Vector2(q.x, q.y - k * 0.12), Vector2(q.x, q.y - k * 0.05), dk, maxf(1.0, k * 0.008))
			else:                # かがり火
				cv.draw_line(Vector2(q.x, q.y), Vector2(q.x, q.y - k * 0.16), dk, maxf(1.0, k * 0.014))
				glow(Vector2(q.x, q.y - k * 0.19), k * 0.24, Color(1.0, 0.45, 0.12, 0.42 + 0.08 * sin(t * 11.0 + zz)))
				cv.draw_colored_polygon(PackedVector2Array([Vector2(q.x - k * 0.025, q.y - k * 0.16), Vector2(q.x + k * 0.025, q.y - k * 0.16), Vector2(q.x + k * 0.01 * sin(t * 9.0 + zz), q.y - k * (0.24 + 0.02 * sin(t * 13.0 + zz)))]), Color(1.0, 0.72, 0.25))
	_d_zones(t)
	var li: Array = s["ob"].filter(func(o): return not o["dead"] and o["k"] != "gs" and o["pend"] <= 0.0 and o["z"] - cz < 85.0 and o["z"] - cz > -4.5)
	li.sort_custom(func(a, b): return a["z"] > b["z"])
	for o in li:
		_d_obj(o, o["z"] - cz, U, t, fog)
	for b in s["eb"]:
		var q2 := pj(b["x"], b["z"] - cz)
		var r2 := maxf(3.0, U * (0.032 if b["big"] else 0.02) * q2.z)
		glow(Vector2(q2.x, q2.y - r2 * 2.0), r2 * 3.2, Color(1.0, 0.3, 0.15, 0.8))
		cv.draw_circle(Vector2(q2.x, q2.y - r2 * 2.0), r2, Color(1.0, 0.85, 0.6))
	for r in s["rg"]:
		var q3 := pj(r["x"], r["z"] - cz)
		var k3: float = r["t"] / 0.7
		ell(Vector2(q3.x, q3.y), U * 0.3 * r["m"] * k3 * q3.z, U * 0.11 * r["m"] * k3 * q3.z, Color(r["c"].r, r["c"].g, r["c"].b, 1.0 - k3), maxf(2.0, 7.0 * q3.z * (1.0 - k3)))
	for q in s["mt"]:
		if q["t"] < 0.55:
			var e := pj(q["o"]["x"], q["o"]["z"] - cz)
			var k4: float = 1.0 - q["t"] / 0.55
			var c4 := Vector2(e.x - k4 * U * 0.25, e.y - k4 * v.y * 0.7)
			cv.draw_line(c4 - Vector2(k4 * U * 0.1, k4 * v.y * 0.2), c4, Color(1.0, 0.6, 0.25, 0.8), U * 0.014)
			glow(c4, U * 0.06, Color(1.0, 0.6, 0.25))
	_d_squad(U, t)
	for q in s["pt"]:
		var e2 := pj(q["x"], q["z"] - cz)
		cv.draw_circle(Vector2(e2.x, e2.y - q["h"] * U * 0.1 * e2.z), maxf(1.0, U * 0.010 * q["s"] * e2.z), Color(q["c"].r, q["c"].g, q["c"].b, 1.0 - q["t"] / q["l"]))
	cv.draw_set_transform(Vector2.ZERO)
	if s["fl"] > 0.0:
		cv.draw_rect(Rect2(Vector2.ZERO, v), Color(0.6, 0.0, 0.0, s["fl"]))
	_d_hud(v, U, t)

func _d_zones(t: float) -> void:
	for z in s["zn"]:
		if z["t"] < 0.0:
			continue
		var p: float = clampf(z["t"] / z["du"], 0.0, 1.0)
		var al: float = z["fz"] / 0.4 * 0.8 if z["f"] else 0.25 + 0.25 * p * (0.5 + 0.5 * sin(t * 18.0)) + 0.12 * p
		var c := Color(1.0, 0.8, 0.4, al) if z["f"] else Color(1.0, 0.1, 0.06, al)
		match z["ty"]:
			"gap":
				quad(-1.05, z["x"] - z["w"], -1.0, 12.0, c)
				quad(z["x"] + z["w"], 1.05, -1.0, 12.0, c)
				if not z["f"]:
					quad(z["x"] - z["w"], z["x"] + z["w"], -1.0, 12.0, Color(0.3, 1.0, 0.45, 0.25))
			"rain":
				var q := pj(z["x"], z["d"])
				var rx: float = z["w"] * u() * 0.46 * q.z
				ell(Vector2(q.x, q.y), rx, rx * 0.42, c)
				ell(Vector2(q.x, q.y), rx * p, rx * p * 0.42, Color(1.0, 0.85, 0.7, al), 2.0)
				if not z["f"]:
					glow(Vector2(q.x, q.y - (1.0 - p) * vs().y * 0.5), rx * 0.6, Color(1.0, 0.4, 0.15))
			_:
				quad(z["x"] - z["w"], z["x"] + z["w"], -1.0, 40.0, c)
				if z["ty"] == "laser" and not z["f"]:
					cv.draw_line(P2(z["x"], -1.0), P2(z["x"], 40.0), Color(1.0, 0.2, 0.15, 0.4 + 0.5 * p), 2.0 + 6.0 * p)

func _d_obj(o: Dictionary, d: float, U: float, t: float, fog: Color) -> void:
	var q := pj(o["x"], d)
	var sc := q.z
	var r := U * 0.036 * sc
	var c := Vector2(q.x, q.y)
	var hz := clampf(d / 85.0, 0.0, 0.8)
	var li := Color(1, 1, 1).lerp(fog.lightened(0.1), hz)
	if o["hit"] > 0.0 and o["k"] != "g":
		li = Color(2.0, 1.6, 1.5)
	match o["k"]:
		"g":
			_d_gate(o, d, U)
		"e":
			var n := int(ceil(o["pool"] / o["h"]))
			var ns := mini(n, 26)
			var cl := maxi(1, int(ceil(sqrt(float(ns) * 1.5))))
			var rows := int(ceil(float(ns) / float(cl)))
			var sp := minf(r * 2.3, (P2(o["x"] + o["ow"], d).x - P2(o["x"] - o["ow"], d).x) / float(cl))
			var top := c.y
			var h := r * (4.6 if o["kd"] == "h" else 3.5)
			for i in range(ns - 1, -1, -1):
				var x := c.x + (float(i % cl) - float(cl - 1) * 0.5) * sp + sin(o["sd"] + float(i) * 7.1) * r * 0.3
				var y := c.y - float(rows - 1 - i / cl) * r * 1.3
				top = minf(top, y)
				ell(Vector2(x, y), r * 0.8, r * 0.28, Color(0, 0, 0, 0.35))
				mon(o["ty"], x, y + r * 0.2, h, t * (1.9 if o["kd"] == "r" else 1.1) + float(i) * 0.37, li)
			label(str(n), Vector2(c.x, top - h - r * 0.6), maxf(13.0, U * 0.05 * maxf(sc, 0.5)), {"h": Color(0.7, 0.8, 1.0), "r": Color(1.0, 0.5, 0.4)}.get(o["kd"], Color(1.0, 0.86, 0.6)))
			if o.has("at"):
				label("投石手" if o.has("art") else "狙い手", Vector2(c.x, top - h - r * 2.0), maxf(11.0, U * 0.03 * maxf(sc, 0.6)), Color(1.0, 0.4, 0.33))
		"b":
			var w := r * 2.4
			var hh := r * 2.7
			ell(c, w * 0.6, r * 0.4, Color(0, 0, 0, 0.4))
			if o.get("chest", false):
				glow(c - Vector2(0, hh * 0.5), r * 4.0, Color(1.0, 0.75, 0.2, 0.6))
				cv.draw_rect(Rect2(c.x - w * 0.6, c.y - hh * 0.6, w * 1.2, hh * 0.6), Color(0.62, 0.42, 0.1) * li)
				ell(c - Vector2(0, hh * 0.6), w * 0.6, hh * 0.26, Color(0.85, 0.62, 0.18) * li)
				cv.draw_rect(Rect2(c.x - r * 0.2, c.y - hh * 0.62, r * 0.4, r * 0.6), Color(0.2, 0.1, 0.02))
			else:                  # 棺
				var k := w * 0.5
				cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.6, 0), c + Vector2(k * 0.6, 0), c + Vector2(k, -hh * 0.7), c + Vector2(k * 0.5, -hh), c + Vector2(-k * 0.5, -hh), c + Vector2(-k, -hh * 0.7)]), Color(0.32, 0.2, 0.12) * li)
				cv.draw_line(c + Vector2(0, -hh * 0.9), c + Vector2(0, -hh * 0.35), Color(0.72, 0.6, 0.4) * li, maxf(1.5, r * 0.18))
				cv.draw_line(c + Vector2(-k * 0.45, -hh * 0.72), c + Vector2(k * 0.45, -hh * 0.72), Color(0.72, 0.6, 0.4) * li, maxf(1.5, r * 0.18))
			var rw: Array = o["rw"]
			glow(c - Vector2(0, hh + r), r * 1.4, rw[3])
			label(rw[2], c - Vector2(0, hh + r * 1.7), maxf(11.0, U * 0.032 * maxf(sc, 0.6)), rw[3])
			label(str(int(ceil(o["pool"] / o["h"]))), c - Vector2(0, hh * 0.2), maxf(11.0, U * 0.042 * maxf(sc, 0.5)), Color(1, 1, 1))
		"c":
			var th := r * 4.4
			var col := Color(1.0, 0.82, 0.3) if o["ep"] else Color(0.47, 0.86, 1.0)
			glow(c - Vector2(0, th * 0.45), th * 0.95, Color(col.r, col.g, col.b, 0.6))
			ell(c, th * 0.45, th * 0.17, col, 2.0)
			mon(o["ty"], c.x, c.y, th, t * 1.1 + o["sd"], li)
			label(("★" if o["ep"] else "") + "仲間にする", c - Vector2(0, th * 1.2), maxf(11.0, U * 0.034 * maxf(sc, 0.55)), col)
			cv.draw_rect(Rect2(c.x - th * 0.5, c.y - th * 1.08, th, 5.0), Color(0, 0, 0, 0.7))
			cv.draw_rect(Rect2(c.x - th * 0.5, c.y - th * 1.08, th * (o["pool"] / o["max"]), 5.0), col)
		"m":                       # 地面の口
			ell(c, r * 1.5, r * 0.6, Color(0.05, 0.0, 0.0))
			ell(c, r * 1.5, r * 0.6, Color(0.6, 0.08, 0.06) * li, maxf(1.5, r * 0.16))
			for i in 8:
				var a := TAU * float(i) / 8.0
				var e := c + Vector2(cos(a) * r * 1.35, sin(a) * r * 0.52)
				cv.draw_colored_polygon(PackedVector2Array([e + Vector2(-r * 0.16, 0), e + Vector2(r * 0.16, 0), e.lerp(c, 0.42) - Vector2(0, r * 0.3)]), Color(0.86, 0.8, 0.66) * li)
			label("！", c - Vector2(0, r * 1.7), maxf(12.0, U * 0.04 * sc), Color(1.0, 0.3, 0.2, 0.5 + 0.5 * sin(t * 12.0)))
		"w":                       # 骨の柵
			for i in 7:
				var x := c.x + (float(i) - 3.0) * r * 0.55
				cv.draw_line(Vector2(x, c.y), Vector2(x + sin(o["sd"] + float(i)) * r * 0.2, c.y - r * (2.0 + 0.4 * sin(float(i) * 2.3))), Color(0.78, 0.7, 0.55) * li, maxf(2.0, r * 0.24))
			for yy in [0.7, 1.4]:
				cv.draw_line(c + Vector2(-r * 1.9, -r * yy), c + Vector2(r * 1.9, -r * yy), Color(0.42, 0.28, 0.17) * li, maxf(2.0, r * 0.2))
			label(str(int(ceil(o["pool"] / o["h"]))), c - Vector2(0, r * 3.0), maxf(11.0, U * 0.04 * maxf(sc, 0.5)), Color(1.0, 0.86, 0.6))
		"B":
			var h2 := U * 0.62 * sc
			var wind: bool = s["zn"].any(func(z): return not z["f"])
			glow(c - Vector2(0, h2 * 0.5), h2 * 0.9, Color(1.0, 0.15, 0.08, 0.6 if wind else 0.3))
			ell(c, h2 * 0.32, h2 * 0.08, Color(0, 0, 0, 0.5))
			mon(s["btype"], c.x, c.y, h2, t * 0.7, li * Color(1.1, 0.85, 0.85), 1, wind)

func _d_gate(o: Dictionary, d: float, U: float) -> void:
	if o["used"] and d < 0.5:
		return
	var q := pj(o["x"], d)
	var x0 := P2(o["x"] - o["ow"], d).x
	var x1 := P2(o["x"] + o["ow"], d).x
	var h := U * 0.40 * q.z
	var ty: String = o["t"]
	var b: Color = {"-": Color(0.8, 0.08, 0.06), "/": Color(0.8, 0.08, 0.06), "+": Color(0.12, 0.42, 0.85), "x": Color(0.12, 0.42, 0.85), "wp": Color(0.55, 0.3, 0.95), "?": Color(0.62, 0.25, 0.9), "sp": Color(0.95, 0.4, 0.12), "sl": Color(0.2, 0.7, 0.7), "pw": Color(0.95, 0.6, 0.18), "rt": Color(0.95, 0.6, 0.18)}.get(ty, Color(0.3, 0.65, 0.3))
	var ht := 0.25 if o["hit"] > 0.0 else 0.0
	cv.draw_polygon(PackedVector2Array([Vector2(x0, q.y - h), Vector2(x1, q.y - h), Vector2(x1, q.y), Vector2(x0, q.y)]), PackedColorArray([Color(b.r + ht, b.g + ht, b.b + ht, 0.72), Color(b.r + ht, b.g + ht, b.b + ht, 0.72), Color(b.r, b.g, b.b, 0.22), Color(b.r, b.g, b.b, 0.22)]))
	# 骨の柱と梁
	var pw := maxf(3.0, 13.0 * q.z)
	for x in [x0, x1]:
		cv.draw_line(Vector2(x, q.y), Vector2(x, q.y - h), Color(0.74, 0.66, 0.52), pw)
		cv.draw_circle(Vector2(x, q.y - h), pw * 0.9, Color(0.82, 0.74, 0.6))
	cv.draw_line(Vector2(x0, q.y - h), Vector2(x1, q.y - h), Color(0.68, 0.6, 0.46), pw * 0.9)
	var bad := ty in ["-", "/"]
	if q.z > 0.3:
		m.skin.skull(cv, Vector2((x0 + x1) * 0.5, q.y - h), maxf(14.0, U * 0.11 * q.z), 0.0, bad)
	var v: float = o["v"]
	var vd := roundf(v * 10.0) / 10.0
	var tt: String = {"+": "+%d" % int(roundf(v)), "-": "−%d" % int(roundf(v)), "x": "×%s" % (str(int(vd)) if fmod(vd, 1.0) == 0.0 else str(vd)), "/": "÷%s" % (str(int(vd)) if fmod(vd, 1.0) == 0.0 else str(vd)), "wp": "武器変更", "?": "×3 か ÷2", "sp": "加速", "sl": "減速", "pw": "威力UP", "rt": "連射UP"}.get(ty, VN.get(ty, ""))
	var ww := x1 - x0
	label(tt, Vector2((x0 + x1) * 0.5, q.y - h * 0.48), minf(U * (0.15 if ty in ["+", "-", "x", "/"] else 0.085) * q.z, ww / (maxf(2.0, float(tt.length())) * 0.75)), Color(1, 1, 1), ww * 1.4)

func _d_squad(U: float, t: float) -> void:
	var pl := pj(s["sx"], 0.0)
	var r := U * 0.036
	var cl := cols()
	var ns := mini(int(s["n"]), 42)
	var rows := int(ceil(float(ns) / float(cl)))
	var sp := r * 2.05
	var w: Dictionary = s["w"]
	for v in s["veh"]:
		var x: float = pl.x + v["ox"] * U * 0.46
		var al := 0.45 if v["l"] < 4.0 and int(t * 6.0) % 2 == 0 else 1.0
		match v["k"]:
			"heli":
				var c := Vector2(x, pl.y - U * 0.62 + 8.0 * sin(t * 3.0))
				ell(Vector2(x, pl.y), r * 2.0, r * 0.6, Color(0, 0, 0, 0.3))
				mon("bat", c.x, c.y + r * 3.0, r * 7.0, t * 2.6, Color(1.0, 0.8, 0.7, al), 5)
			"tank":
				cv.draw_rect(Rect2(x - r * 2.4, pl.y - r * 1.8, r * 4.8, r * 1.8), Color(0.30, 0.2, 0.13, al))
				for i in 3:
					cv.draw_circle(Vector2(x + (float(i) - 1.0) * r * 1.7, pl.y), r * 0.75, Color(0.18, 0.12, 0.09, al))
					cv.draw_arc(Vector2(x + (float(i) - 1.0) * r * 1.7, pl.y), r * 0.75, 0.0, TAU, 18, Color(0.6, 0.5, 0.36, al), 2.5)
				cv.draw_line(Vector2(x, pl.y - r * 1.4), Vector2(x, pl.y - r * 5.0 + maxf(0.0, v["cd"] - 1.2) * r * 3.0), Color(0.24, 0.23, 0.25, al), r * 1.0)
				m.skin.skull(cv, Vector2(x, pl.y - r * 1.6), r * 2.6, 0.0, true, al)
			_:
				cv.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 1.5, pl.y), Vector2(x + r * 1.5, pl.y), Vector2(x + r * 1.9, pl.y - r * 2.4), Vector2(x, pl.y - r * 3.4), Vector2(x - r * 1.9, pl.y - r * 2.4)]), Color(0.2, 0.13, 0.1, al))
				for i in 2:
					cv.draw_circle(Vector2(x + (float(i) * 2.0 - 1.0) * r * 1.4, pl.y), r * 0.8, Color(0.12, 0.08, 0.06, al))
				glow(Vector2(x, pl.y - r * 2.0), r * 1.8, Color(1.0, 0.6, 0.2, 0.7 * al))
	for a in s["al"]:
		mon(a["ty"], pl.x + a["ox"] * U * 0.46, pl.y, r * 4.8, t * 1.4, Color(1.0, 0.92, 0.6) if a["ep"] else Color(0.8, 0.95, 1.0), 5)
	# 撃つ
	if s["tg"] != null and not s["over"]:
		var tg: Dictionary = s["tg"]
		var e := pj(tg["x"], tg["z"] - s["cz"])
		for j in mini(12, ns):
			var a := Vector2(pl.x + (float(j % cl) - float(cl - 1) * 0.5) * sp, pl.y - r * 2.6)
			for q in (3 if w["k"] in ["f", "p"] else 1):
				var b := Vector2(e.x + (randf() - 0.5) * w["sp"] * U * 0.9 * e.z, e.y - r * e.z * 1.6)
				if w["k"] == "l":
					cv.draw_line(a, b, Color(w["c"].r, w["c"].g, w["c"].b, 0.35), r * 0.36)
					cv.draw_line(a, b, Color(1, 1, 1, 0.55), 1.5)
				else:
					var ph := fposmod(t * (2.2 + w["r"] * 0.12) * s["fm"] + float(j) * 0.317 + float(q) * 0.29, 1.0)
					var c0 := a.lerp(b, ph)
					cv.draw_line(c0, a.lerp(b, minf(1.0, ph + 0.10)), w["c"], maxf(2.0, r * (0.4 if w["k"] == "r" else 0.17)))
					if w["k"] in ["f", "r"]:
						glow(c0, r * 0.8, Color(1.0, 0.5, 0.15, 0.7))
	for h in s["shl"]:
		var o: Dictionary = h["o"]
		var e3 := pj(o["x"], o["z"] - s["cz"])
		var k := minf(1.0, h["t"] / h["du"])
		var a3 := Vector2(pl.x + (h["x"] - s["sx"]) * U * 0.46, pl.y - (U * 0.62 if h["up"] else r * 3.0))
		var c3 := a3.lerp(Vector2(e3.x, e3.y), k)
		cv.draw_line(a3.lerp(Vector2(e3.x, e3.y), maxf(0.0, k - 0.15)), c3, h["c"], r * 0.3)
		glow(c3, r * 1.2, h["c"])
	# 部隊（今の職業の後ろ姿）
	var tx2: Texture2D = m.Heroes.sheet(m.cls)
	for i in ns:
		var row := i / cl
		var inrow := mini(cl, ns - row * cl)
		var x2 := pl.x + (float(i % cl) - float(inrow - 1) * 0.5) * sp
		var y2 := pl.y - float(rows - 1 - row) * r * 1.15 + r * 0.5
		ell(Vector2(x2, y2), r * 0.7, r * 0.24, Color(0, 0, 0, 0.35))
		if tx2 != null:
			var h4 := r * 4.4
			cv.draw_texture_rect_region(tx2, Rect2(x2 - h4 * 0.375, y2 - h4 * 0.94, h4 * 0.75, h4), Rect2(float(int(fposmod(t * 1.6 + float(i) * 0.31, 1.0) * 8.0)) * 192.0, 2560.0, 192.0, 256.0), Color(1.35, 1.35, 1.5))
	if s["shield"] > 0:
		ell(Vector2(pl.x, pl.y - r), r * (float(cl) + 1.6), r * 2.6, Color(0.5, 0.85, 1.0, 0.5 + 0.2 * sin(t * 5.0)), 3.0)
	label(str(int(s["n"])), Vector2(pl.x, pl.y - float(rows) * r * 1.15 - r * 4.6), U * 0.062, Color(0.75, 0.92, 1.0))
	for q in s["txs"]:
		label(q["s"], Vector2(vs().x * 0.5 + q["x"] * U * 0.46, pl.y - U * 0.30 - q["t"] * U * 0.12), U * 0.055, Color(q["c"].r, q["c"].g, q["c"].b, clampf(1.6 - q["t"] * 1.4, 0.0, 1.0)))

func _d_hud(v: Vector2, U: float, t: float) -> void:
	var B: Dictionary = s["boss"]
	# 上：進み具合か、主の体力
	var bw := minf(620.0, v.x - 430.0)
	var r := Rect2((v.x - bw) * 0.5, 18.0, bw, 22.0)
	var f: float = clampf(s["cz"] / maxf(1.0, B["z"] - 8.0), 0.0, 1.0)
	var fight: bool = not s["end"] and B["z"] - s["cz"] <= 30.0 and B["pend"] <= 0.0
	if s["end"]:
		f = fposmod(s["cz"] / 300.0, 1.0)
	elif fight:
		f = B["pool"] / B["max"]
	cv.draw_rect(r, Color(0.03, 0.02, 0.02, 0.85))
	cv.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Color(0.75, 0.08, 0.05) if fight else Color(0.62, 0.45, 0.16))
	m.skin.rim(cv, r, 15.0)
	label(String(s["bname"]) if fight else ("%dm　STAGE %d" % [int(s["cz"]), int(s["stage"])] if s["end"] else "%s まで %dm" % [s["bname"], int(maxf(0.0, B["z"] - 8.0 - s["cz"]))]), r.get_center() + Vector2(0, 32), 19.0, Color(1.0, 0.88, 0.62), bw)
	label("%s" % s["w"]["n"], Vector2(120, 28), 19.0, s["w"]["c"], 230.0)
	label("金貨 +報酬は%s" % ("撤退しても全額" if s["end"] else "主を倒すと"), Vector2(120, 52), 14.0, Color(0.75, 0.68, 0.56), 230.0)
	var q := quit_r()
	m.skin.plank(cv, q, Color(0.36, 0.09, 0.06), Color(0.9, 0.7, 0.4), q.has_point(m.hover_pos))
	label("引きあげる", q.get_center(), 20.0, Color(1.0, 0.92, 0.8), 150.0)
	# 強く撃つ
	var c := atk_c()
	cv.draw_circle(c, 70.0, Color(0.05, 0.03, 0.03, 0.6))
	cv.draw_arc(c, 66.0, -PI * 0.5, -PI * 0.5 + TAU * s["heat"] / 100.0, 40, Color(0.9, 0.2, 0.1) if s["oh"] else Color(1.0, 0.72, 0.25), 9.0, true)
	m.skin.skull(cv, c, 92.0, 1.0 if s["fm"] > 1.0 else 0.0, s["fm"] > 1.0)
	label("過熱" if s["oh"] else "強く撃つ", c + Vector2(0, 86), 15.0, Color(1.0, 0.85, 0.6), 150.0)
	if s["capT"] > 0.0:
		label(s["cap"], Vector2(v.x * 0.5, v.y * 0.30), U * 0.045, Color(1.0, 0.55, 0.4, minf(1.0, s["capT"] * 2.0)), v.x)
	if not s["bn"].is_empty():
		var bt: float = s["bn"]["t"]
		var a := clampf(minf(bt / 0.2, (2.2 - bt) / 0.4), 0.0, 1.0)
		cv.draw_rect(Rect2(0, v.y * 0.36, v.x, U * 0.16), Color(0.03, 0.01, 0.01, 0.62 * a))
		m.skin.strip(cv, Vector2(0, v.y * 0.36), Vector2(v.x, v.y * 0.36), 22.0, 1.0, Color(1.2, 1.1, 1.0, a))
		m.skin.strip(cv, Vector2(0, v.y * 0.36 + U * 0.16), Vector2(v.x, v.y * 0.36 + U * 0.16), 22.0, 1.0, Color(1.2, 1.1, 1.0, a))
		var bc: Color = s["bn"]["c"]
		label(s["bn"]["a"], Vector2(v.x * 0.5, v.y * 0.36 + U * 0.062), U * 0.068, Color(bc.r, bc.g, bc.b, a), v.x)
		label(s["bn"]["b"], Vector2(v.x * 0.5, v.y * 0.36 + U * 0.122), U * 0.032, Color(1.0, 0.94, 0.85, a), v.x)
	if t < 5.0:
		label("指・マウス・A/D で左右へ　　Space か右下のボタンで強く撃つ", Vector2(v.x * 0.5, v.y - 24.0), 18.0, Color(0.95, 0.9, 0.8, minf(1.0, 5.0 - t)), v.x)
