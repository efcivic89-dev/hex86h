extends RefCounted
## 主人公が今うけている効果のアイコン（ライフゲージのそば）。緑の枠＝強くなる効果、赤い枠＝弱くなる効果。
var m
var mx := {}           # 効果 -> いちばん長かった残り秒（減り具合の目安）
var tip := ""          # 説明を出している効果（タブレットは押すと出る）
var tip_t := 0.0
var rs: Array = []     # 画面に出しているアイコン [Rect2, 効果]

func _init(main) -> void:
	m = main

## [id, 名前, 残り秒(-1=続く), 良い効果か, 説明, 絵]　絵が "sk" なら技のアイコン
func list() -> Array:
	var o: Array = []
	if m.p_freeze > 0.0:
		o.append(["freeze", "呪縛", m.p_freeze, false, "体が動かない", "bind"])
	if not m.p_pull.is_empty():
		o.append(["pull", "鎖に捕まった", float(m.p_pull["t"]) if int(m.p_pull["i"]) >= 0 else -2.0, false, "敵のほうへ引き寄せられる", "chain"])
	if m.p_pois_t > 0.0:
		o.append(["pois", "毒", m.p_pois_t, false, "毎秒 %d のダメージ" % int(ceil(m.p_pois_dps)), "drop"])
	if m.p_slow > 0.0:
		o.append(["slow", "鈍足", m.p_slow, false, "歩く速さが半分になる", "slow"])
	if m.p_amp > 0.0:
		o.append(["amp", "弱体の呪い", m.p_amp, false, "受けるダメージが35%増える", "crack"])
	if m.p_slc > 0.0:
		o.append(["slc", "呪いの祝福", m.p_slc, false, "受けるダメージが35%増えるが、経験値は25%増え、精霊の品は3倍見つかる", "skull"])
	var br := 0
	for k in m.eq:
		if m.eq[k] is Dictionary and not m.eq[k].is_empty() and m.Items.broken(m.eq[k]):
			br += 1
	if br > 0:
		o.append(["broken", "壊れた装備 %d個" % br, -1.0, false, "壊れた装備は効果がない。鍛冶屋で直せる", "hammer"])
	if m.p_inv > 0.0:
		o.append(["inv", "無敵", m.p_inv, true, "ダメージを受けない", "shield"])
	for id in m.bufs:
		if float(m.bufs[id]) > 0.0:
			var s: Dictionary = m.SkData.SK.get(id, {})
			o.append([id, String(s.get("n", "強化")), float(m.bufs[id]), true, String(s.get("d", "")), "sk"])
	if m.aura != "":
		var s2: Dictionary = m.SkData.SK.get(m.aura, {})
		o.append([m.aura, String(s2.get("n", "オーラ")), -1.0, true, String(s2.get("d", "")), "sk"])
	for k in [["horse", "霊馬", "移動が40%速くなる"], ["fairy", "妖精", "妖精がついて来て助けてくれる"], ["sword", "剣霊", "宙に浮く剣が、いっしょに戦う"]]:
		if float(m.ev3t.get(k[0], 0.0)) > 0.0:
			o.append([k[0], k[1], float(m.ev3t[k[0]]), true, k[2], k[0]])
	if m.p_cimm > 0.0 and m.p_freeze <= 0.0:
		o.append(["cimm", "呪縛よけ", m.p_cimm, true, "しばらく呪縛にかからない", "shield"])
	var live := {}
	for e in o:
		live[e[0]] = true
		mx[e[0]] = maxf(float(mx.get(e[0], 0.0)), float(e[2]))
	for k in mx.keys():
		if not live.has(k):
			mx.erase(k)
	return o

static func tm(s: float) -> String:
	return "" if s < 0.0 else ("%d分" % int(ceil(s / 60.0)) if s >= 100.0 else str(int(ceil(s))))

## p から右へ col 個ずつ、2段まで並べる（dy が2段目への移動）。それもこえた分は「+2」のように数だけ出す
var rows := 1
func draw(h: Control, font: Font, p: Vector2, z: float, col: int, fs: int, dy: float) -> void:
	var n := col * 2
	rs.clear()
	if m.title_open:
		return
	var l := list()
	var t: float = m.t_total
	rows = 2 if l.size() > col else 1
	var show := l.size() if l.size() <= n else n - 1
	for i in show:
		var e: Array = l[i]
		var left: float = e[2]
		var r := Rect2(p + Vector2(float(i % col) * (z + 3.0), float(i / col) * dy), Vector2(z, z))
		var good: bool = e[3]
		var al := 1.0 if left < 0.0 or left > 4.0 or float(mx[e[0]]) < 6.0 else 0.62 + 0.38 * sin(t * 9.0)      # 切れる前に点滅
		h.draw_rect(r, Color(0.05, 0.10, 0.05, 0.92) if good else Color(0.15, 0.03, 0.03, 0.92))
		if e[5] == "sk":
			h._skico(r.grow(-1.5), String(e[0]), Color(1, 1, 1, al))
		else:
			_ico(h, r.get_center(), z * 0.5, String(e[5]), al)
		if left >= 0.0:      # 過ぎた分だけ、上から暗くなる
			h.draw_rect(Rect2(r.position, Vector2(z, z * clampf(1.0 - left / maxf(0.01, float(mx[e[0]])), 0.0, 1.0))), Color(0, 0, 0, 0.50))
		h.draw_rect(r, Color(0.40, 0.88, 0.42, al) if good else Color(1.0, 0.27, 0.20, al), false, 2.0)
		# 色だけに頼らない目印：強化は上向き、弱体は下向きの三角
		var a := r.position + Vector2(z - 5.0, 5.0)
		var u := 4.0 * (-1.0 if good else 1.0)
		h.draw_colored_polygon(PackedVector2Array([a + Vector2(-5.5, -u * 1.25), a + Vector2(5.5, -u * 1.25), a + Vector2(0, u * 1.5)]), Color(0, 0, 0, 0.9))
		h.draw_colored_polygon(PackedVector2Array([a + Vector2(-3.8, -u * 0.9), a + Vector2(3.8, -u * 0.9), a + Vector2(0, u)]), Color(0.55, 1.0, 0.55) if good else Color(1.0, 0.45, 0.35))
		var s := tm(left)
		if s != "":
			h.draw_string_outline(font, r.position + Vector2(0, z - 1.5), s, HORIZONTAL_ALIGNMENT_CENTER, z, fs, 4, Color(0, 0, 0, 0.95))
			h.draw_string(font, r.position + Vector2(0, z - 1.5), s, HORIZONTAL_ALIGNMENT_CENTER, z, fs, Color(1, 0.97, 0.88))
		rs.append([r, e])
	if show < l.size():
		h.draw_string_outline(font, p + Vector2(float(show % col) * (z + 3.0), float(show / col) * dy + z * 0.68), "+%d" % (l.size() - show), HORIZONTAL_ALIGNMENT_CENTER, z, fs + 2, 4, Color(0, 0, 0, 0.9))
		h.draw_string(font, p + Vector2(float(show % col) * (z + 3.0), float(show / col) * dy + z * 0.68), "+%d" % (l.size() - show), HORIZONTAL_ALIGNMENT_CENTER, z, fs + 2, Color(1.0, 0.9, 0.65))

## 名前と効果の説明。PCはマウスを乗せる、タブレットは押す
func draw_tip(h: Control, font: Font, vs: Vector2, dt: float) -> void:
	var tab: bool = m.tab_on()
	tip_t = maxf(0.0, tip_t - dt)
	for q in rs:
		var r: Rect2 = q[0]
		var e: Array = q[1]
		if not ((tab and tip_t > 0.0 and tip == String(e[0])) or (not tab and r.grow(1.0).has_point(m.hover_pos))):
			continue
		var f1 := 20 if tab else 15
		var f2 := 17 if tab else 13
		var w := 380.0 if tab else 300.0
		var d := String(e[4])
		var hh := font.get_multiline_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, w - 20.0, f2).y
		var b := Rect2(r.position.x, r.end.y + 6.0 if tab else r.position.y - hh - f1 - 26.0, w, hh + f1 + 20.0)
		b.position.x = clampf(b.position.x, 4.0, vs.x - w - 4.0)
		var c := Color(0.55, 0.95, 0.55) if e[3] else Color(1.0, 0.48, 0.38)
		h.draw_rect(b, Color(0.04, 0.03, 0.025, 0.96))
		h.draw_rect(b, c.darkened(0.25), false, 2.0)
		var s := tm(float(e[2]))
		h.draw_string(font, b.position + Vector2(10, f1 + 4.0), String(e[1]) + ("　あと%s%s" % [s, "" if s.ends_with("分") else "秒"] if s != "" else ""), HORIZONTAL_ALIGNMENT_LEFT, w - 20.0, f1, c)
		h.draw_multiline_string(font, b.position + Vector2(10, f1 + f2 + 10.0), d, HORIZONTAL_ALIGNMENT_LEFT, w - 20.0, f2, -1, Color(0.94, 0.89, 0.78))
		return

func tap(p: Vector2) -> bool:
	for q in rs:
		if (q[0] as Rect2).grow(2.0).has_point(p):
			var k := String(q[1][0])
			tip_t = 0.0 if tip == k and tip_t > 0.0 else 4.0
			tip = k
			return true
	return false

func _ico(h: Control, c: Vector2, u: float, k: String, al: float) -> void:
	var w := maxf(1.6, u * 0.16)
	match k:
		"drop":       # 毒のしずく
			var g := Color(0.42, 0.92, 0.26, al)
			h.draw_circle(c + Vector2(0, u * 0.18), u * 0.46, g)
			h.draw_colored_polygon(PackedVector2Array([c + Vector2(-u * 0.40, 0), c + Vector2(u * 0.40, 0), c + Vector2(0, -u * 0.74)]), g)
			h.draw_circle(c + Vector2(-u * 0.14, u * 0.12), u * 0.11, Color(0.9, 1.0, 0.8, al))
		"slow":       # 下向きの二重の矢
			for y in [-0.42, 0.10]:
				h.draw_polyline(PackedVector2Array([c + Vector2(-u * 0.5, u * y), c + Vector2(0, u * (y + 0.42)), c + Vector2(u * 0.5, u * y)]), Color(0.45, 0.78, 1.0, al), w * 1.4, true)
		"bind":       # 輪の呪縛
			h.draw_arc(c, u * 0.58, 0.0, TAU, 28, Color(0.80, 0.45, 1.0, al), w * 1.2, true)
			for a in 3:
				var d := Vector2.from_angle(float(a) * PI / 3.0 + 0.5) * u * 0.58
				h.draw_line(c - d, c + d, Color(0.68, 0.30, 0.95, al), w, true)
		"chain":
			for x in [-0.34, 0.34]:
				h.draw_arc(c + Vector2(u * x, 0), u * 0.36, 0.0, TAU, 22, Color(0.82, 0.78, 0.68, al), w * 1.3, true)
		"shield", "crack":
			var g := Color(1.0, 0.84, 0.40, al) if k == "shield" else Color(0.72, 0.36, 0.80, al)
			h.draw_colored_polygon(PackedVector2Array([c + Vector2(-u * 0.54, -u * 0.5), c + Vector2(0, -u * 0.68), c + Vector2(u * 0.54, -u * 0.5), c + Vector2(u * 0.46, u * 0.18), c + Vector2(0, u * 0.68), c + Vector2(-u * 0.46, u * 0.18)]), g)
			if k == "crack":
				h.draw_polyline(PackedVector2Array([c + Vector2(u * 0.14, -u * 0.66), c + Vector2(-u * 0.16, -u * 0.14), c + Vector2(u * 0.16, u * 0.08), c + Vector2(-u * 0.04, u * 0.66)]), Color(0.10, 0.02, 0.10, al), w * 1.5)
		"skull":
			var g := Color(0.92, 0.86, 0.74, al)
			h.draw_circle(c + Vector2(0, -u * 0.14), u * 0.50, g)
			h.draw_rect(Rect2(c + Vector2(-u * 0.27, u * 0.18), Vector2(u * 0.54, u * 0.38)), g)
			for x in [-0.2, 0.2]:
				h.draw_circle(c + Vector2(u * x, -u * 0.08), u * 0.14, Color(0.65, 0.05, 0.75, al))
		"hammer":
			h.draw_line(c + Vector2(-u * 0.48, u * 0.54), c + Vector2(u * 0.16, -u * 0.14), Color(0.62, 0.42, 0.24, al), w * 1.6)
			h.draw_line(c + Vector2(-u * 0.12, -u * 0.50), c + Vector2(u * 0.50, u * 0.14), Color(0.78, 0.78, 0.82, al), u * 0.40)
		"horse":      # 蹄鉄
			h.draw_arc(c + Vector2(0, -u * 0.06), u * 0.48, PI * 0.80, PI * 2.20, 24, Color(0.68, 0.85, 1.0, al), u * 0.24, true)
		"fairy":      # 四つの羽
			for a in 4:
				var d := Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(a)) * u * 0.34
				h.draw_circle(c + d, u * 0.25, Color(1.0, 0.72, 0.91, al))
			h.draw_circle(c, u * 0.17, Color(1, 1, 0.9, al))
		"sword":
			h.draw_line(c + Vector2(-u * 0.42, u * 0.42), c + Vector2(u * 0.54, -u * 0.54), Color(0.95, 0.94, 0.88, al), w * 1.7)
			h.draw_line(c + Vector2(-u * 0.44, u * 0.02), c + Vector2(-u * 0.02, u * 0.44), Color(1.0, 0.78, 0.35, al), w * 1.4)
