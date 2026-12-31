extends RefCounted
## 狙っている敵の情報：種類ごとに形のちがう枠・顔・体力・受けている効果と能力のアイコン

const Face = preload("res://facemap.gd")
const UND := ["zombie", "skeleton", "archer", "mummy", "necro", "necrolord", "crawler", "v_rotzombie", "v_drownedzombie", "v_burnedzombie", "v_giantzombie", "v_graveman", "v_skelknight", "v_chainskel", "v_skelmage", "hooker", "reaper2"]
const BST := ["wolf", "bat", "spider", "scorp", "cow", "plant", "yeti", "brute"]
const SPR := ["wraith", "nightghost", "bloodghost", "banshee", "frostwraith", "stormling", "voidwalker", "doppel", "phantomblade", "twinsoul", "soulleech"]
const STN := ["gargoyle", "bombgolem", "ironcolossus", "prism", "mirrorknight", "keeper", "duelist"]
const DRD := ["faceless", "flesh", "doll", "blob", "plaguedoc"]
## 能力・状態 → 絵・名前
const IC := {"phys": "iron", "fire": "fire", "cold": "frost", "light": "light", "magic": "manashield", "counter": "smite", "thorn": "guard", "reflect": "evasion", "leech": "drain", "heal": "heal", "split": "raise", "aura": "aurafire", "regen": "mend",
	"chillAura": "auracold", "manaburn": "meditate", "dblast": "corpseexp", "barrier": "sanctuary", "evade": "evade", "enrage": "berserk", "summon": "undeadmaster", "m1": "swift", "m2": "tough", "m3": "z_vampire", "m4": "explarrow",
	"charge": "z_rush", "blink": "teleport", "flit": "z_windwalk", "bomb": "z_soulburn", "stare": "eagle", "keeper": "shr_haste", "slow": "icearrow", "curse": "decay", "stun": "quake", "wound": "stab",
	"quake": "quake", "pull": "chaos", "spit": "venom", "nova": "z_voidnova", "meteor": "meteor", "both": "w_doom", "curseB": "w_eye", "chargeB": "z_rush", "summonB": "undeadmaster"}
const NM := {"m1": "俊足", "m2": "頑強", "m3": "吸血", "m4": "爆裂", "charge": "突進", "blink": "瞬間移動", "flit": "飛び回る", "bomb": "自爆", "stare": "見ると止まる", "keeper": "巻き戻し", "slow": "鈍足", "curse": "呪い", "stun": "気絶",
	"quake": "地割れ", "pull": "引き寄せ", "spit": "毒吐き", "nova": "衝撃波", "meteor": "隕石", "both": "二重攻撃", "curseB": "呪詛", "chargeB": "突進", "summonB": "眷属召喚"}
const RED := Color(0.86, 0.10, 0.07)
var main
var tx := {}
var id := -9
var trail := 1.0        # 減った分が、遅れてついてくる
var trail_t := 0.0
var last := 1.0
var hit := 0.0
var show_a := 0.0

func _init(m) -> void:
	main = m

func _t(k: String) -> Texture2D:
	if not tx.has(k):
		var p := "res://assets/hud/%s.webp" % k
		tx[k] = load(p) if ResourceLoader.exists(p) else null
	return tx[k]

func kind(t: String) -> String:
	if t.begins_with("x_"):
		return "dread"
	var b: String = main.MonVar.BASE.get(t, t)
	for k in [["undead", UND], ["beast", BST], ["spirit", SPR], ["stone", STN], ["dread", DRD]]:
		if k[1].has(t) or k[1].has(b):
			return k[0]
	return "demon"

func _circle(h: Control, c: Vector2, r: float, t: Texture2D, src: Rect2, mod: Color = Color.WHITE) -> void:
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var ts := t.get_size()
	for i in 28:
		var d := Vector2.from_angle(float(i) / 28.0 * TAU)
		pts.append(c + d * r)
		uv.append((src.position + src.size * (d * 0.5 + Vector2(0.5, 0.5))) / ts)
	h.draw_colored_polygon(pts, mod, uv, t)

func _icon(h: Control, c: Vector2, r: float, k: String, lab: String, left: float, bad: bool, imm: bool, font: Font, fs: int) -> void:
	var col := Color(0.62, 0.35, 0.95) if bad else (Color(0.95, 0.35, 0.22) if imm else Color(0.93, 0.72, 0.30))
	h.draw_circle(c + Vector2(0, 1.5), r + 3.0, Color(0, 0, 0, 0.55))
	h.draw_circle(c, r + 2.4, col.darkened(0.45))
	h.draw_arc(c, r + 2.0, PI * 0.9, PI * 1.75, 18, col.lightened(0.35), 1.6, true)
	var sk: Texture2D = main.hud_tex("skico")
	if sk != null:
		_circle(h, c, r, sk, main.ico_sk(String(IC.get(k, "attack"))).grow(-5.0), Color(1, 1, 1) if not imm else Color(0.85, 0.8, 0.8))
	h.draw_arc(c, r, 0.0, TAU, 28, col, 1.6, true)
	if imm:
		# 無効：斜めの帯で「効かない」と分かるように
		var d := Vector2(0.707, -0.707) * r
		h.draw_line(c - d, c + d, Color(0, 0, 0, 0.7), r * 0.34, true)
		h.draw_line(c - d, c + d, Color(1.0, 0.36, 0.26), r * 0.18, true)
	if left > 0.0:
		h.draw_string_outline(font, c + Vector2(-r, r + 1.0), str(int(ceil(left))), HORIZONTAL_ALIGNMENT_RIGHT, r * 2.0 + 2.0, fs + 1, 4, Color(0, 0, 0, 0.95))
		h.draw_string(font, c + Vector2(-r, r + 1.0), str(int(ceil(left))), HORIZONTAL_ALIGNMENT_RIGHT, r * 2.0 + 2.0, fs + 1, Color(1, 1, 1))
	h.draw_string_outline(font, c + Vector2(-34.0, r + 5.0 + float(fs)), lab, HORIZONTAL_ALIGNMENT_CENTER, 68.0, fs, 4, Color(0, 0, 0, 0.9))
	h.draw_string(font, c + Vector2(-34.0, r + 5.0 + float(fs)), lab, HORIZONTAL_ALIGNMENT_CENTER, 68.0, fs, col.lightened(0.45))

func draw(h: Control, vs: Vector2, font: Font, dt: float) -> void:
	var ti: int = main.hover_e
	if main.atk_target >= 0 and main.atk_target < main.e_alive.size() and main.e_alive[main.atk_target] == 1:
		ti = main.atk_target
	if ti < 0 or ti >= main.e_alive.size() or main.e_alive[ti] != 1:
		ti = -1
	var bs: bool = not main.boss.is_empty() and main.boss["alive"] and (main.atk_boss or main.hover_e == -2 or (ti < 0 and Vector2(main.boss["p"]).distance_to(main.ppos) < 13.0))
	if ti < 0 and not bs:
		id = -9
		show_a = 0.0
		return
	var nid := -2 if bs else ti
	var hp: float = main.boss["hp"] if bs else main.e_hp[ti]
	var mx: float = maxf(1.0, main.boss["max"] if bs else main.e_max[ti])
	var pct := clampf(hp / mx, 0.0, 1.0)
	if nid != id:
		id = nid
		trail = pct
		last = pct
		hit = 0.0
		show_a = 0.25
	show_a = minf(1.0, show_a + dt * 6.0)
	if pct < last - 0.0005:
		hit = 1.0
		trail_t = 0.35
	last = pct
	hit = maxf(0.0, hit - dt * 4.0)
	trail_t -= dt
	if trail_t <= 0.0:
		trail = move_toward(trail, pct, dt * 0.9)
	trail = maxf(trail, pct)
	var tab: bool = main.tab_on()
	var k := (0.62 if tab else 0.50) * (1.16 if bs else 1.0)
	k = minf(k, vs.x * 0.62 / 1000.0)
	var t: String = "" if bs else main.mon_types[main.e_type[ti]]
	var kd := "boss" if bs else kind(t)
	var el: bool = not bs and main.e_el.size() > ti and main.e_el[ti] == 1
	var o := Vector2(vs.x * 0.5 - 500.0 * k, (2.0 if not bs else 8.0) + (6.0 if tab else 0.0) - 8.0 * k)
	h.draw_set_transform(o + Vector2(sin(hit * 40.0) * 2.0 * hit, 0.0), 0.0, Vector2.ONE)
	var rc := Vector2(114.0, 170.0) * k
	# ゲージの下地
	var bar := Rect2(188.0 * k, 150.0 * k, 730.0 * k, 40.0 * k)
	h.draw_rect(bar.grow(2.0), Color(0, 0, 0, 0.55))
	h.draw_rect(bar, Color(0.09, 0.025, 0.02, 0.96))
	if trail > pct:
		h.draw_rect(Rect2(bar.position + Vector2(bar.size.x * pct, 0), Vector2(bar.size.x * (trail - pct), bar.size.y)), Color(1.0, 0.80, 0.45, 0.85))
	var w := bar.size.x * pct
	if w > 0.5:
		var a := bar.position
		var y1 := bar.size.y
		h.draw_polygon(PackedVector2Array([a, a + Vector2(w, 0), a + Vector2(w, y1 * 0.5), a + Vector2(0, y1 * 0.5)]), PackedColorArray([RED.lightened(0.30), RED.lightened(0.42), RED, RED.darkened(0.12)]))
		h.draw_polygon(PackedVector2Array([a + Vector2(0, y1 * 0.5), a + Vector2(w, y1 * 0.5), a + Vector2(w, y1), a + Vector2(0, y1)]), PackedColorArray([RED.darkened(0.12), RED, RED.darkened(0.55), RED.darkened(0.62)]))
		h.draw_rect(Rect2(a + Vector2(0, y1 * 0.12), Vector2(w, y1 * 0.16)), Color(1, 1, 1, 0.20))
		h.draw_rect(Rect2(a + Vector2(maxf(0.0, w - 3.0), 0), Vector2(3.0, y1)), Color(1.0, 0.75, 0.55, 0.75))
		if hit > 0.0:
			h.draw_rect(Rect2(a, Vector2(w, y1)), Color(1, 1, 1, 0.35 * hit))
	for q in range(1, 10 if bs else 4):
		var qx := bar.position.x + bar.size.x * float(q) / (10.0 if bs else 4.0)
		h.draw_line(Vector2(qx, bar.position.y), Vector2(qx, bar.end.y), Color(0, 0, 0, 0.45), 1.0)
	# 顔
	h.draw_circle(rc, 62.0 * k, Color(0.05, 0.02, 0.02))
	var fk: String = main.v25.stage.boss_name() if bs and main.v25 != null and main.v25.stage != null else (("boss_%d" % main.floor_no) if bs else t)
	var fi := Face.L.find(fk)
	var ft := _t("faces")
	if fi >= 0 and ft != null:
		_circle(h, rc, 61.0 * k, ft, Rect2(float(fi % 16) * 80.0 + 1.0, float(fi / 16) * 80.0 + 1.0, 78.0, 78.0), Color(1.12, 1.05, 1.0).lerp(Color(1.8, 1.2, 1.1), hit))
	elif not bs:
		var st: Texture2D = main._mon_tex(t)
		if st != null:
			var c := float(st.get_width()) / 8.0
			_circle(h, rc, 60.0 * k, st, Rect2(6.0 * c + c * 0.31, 2.0 * c + c * 0.16, c * 0.38, c * 0.38))
	h.draw_arc(rc, 58.0 * k, 0.0, TAU, 40, Color(0, 0, 0, 0.55), 6.0 * k, true)
	if el:
		var et := _t("plate_elite")
		if et != null:
			h.draw_texture_rect(et, Rect2(Vector2.ZERO, Vector2(1000, 340) * k), false)
	var pt := _t("plate_" + kd)
	if pt != null:
		h.draw_texture_rect(pt, Rect2(Vector2.ZERO, Vector2(1000, 340) * k), false)
	# 名前・強さ
	var f1 := 21 if tab else (18 if bs else 15)
	var f2 := 16 if tab else 12
	var nm: String = main.boss["name"] if bs else main._enemy_name(ti)
	var ep: Vector2 = main.boss["p"] if bs else main.e_pos[ti]
	var dh: float = (main.terr.ground(ep) - main.terr.ground(main.ppos)) if main.mode == "" else 0.0
	if absf(dh) > 0.7:
		nm += "　▲上にいる" if dh > 0.0 else "　▼下にいる"
	var nc := Color(1.0, 0.72, 0.30) if bs else (Color(1.0, 0.84, 0.42) if el else (Color(0.80, 0.68, 1.0) if main.e_odd[ti] == 1 else Color(0.97, 0.93, 0.84)))
	var np := Vector2(216.0 * k, 136.0 * k)
	h.draw_string_outline(font, np, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, f1, 5, Color(0, 0, 0, 0.95))
	h.draw_string(font, np, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, f1, nc)
	var ht := "%d / %d" % [maxi(0, int(ceil(minf(hp, mx)))), int(ceil(mx))]
	var by := bar.get_center().y + float(f2) * 0.36
	h.draw_string_outline(font, Vector2(bar.position.x, by), ht, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, f2, 4, Color(0, 0, 0, 0.9))
	h.draw_string(font, Vector2(bar.position.x, by), ht, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, f2, Color(1.0, 0.94, 0.88))
	# 強さの札（枠の左下）
	var lv: int = main.area_lvl + (2 if bs else (1 if el else 0))
	var lc := rc + Vector2(-64.0, 62.0) * k
	h.draw_circle(lc, 25.0 * k, Color(0.05, 0.03, 0.03))
	h.draw_arc(lc, 24.0 * k, 0.0, TAU, 24, Color(0.85, 0.63, 0.28), 2.0, true)
	h.draw_string(font, lc + Vector2(-24.0 * k, float(f2) * 0.38), str(lv), HORIZONTAL_ALIGNMENT_CENTER, 48.0 * k, f2, Color(1.0, 0.92, 0.7))
	# 受けている効果 → 能力
	var l: Array = []
	if bs:
		var bd: Array = main.BOSS_DEF[clampi(main.floor_no - 1, 0, main.BOSS_DEF.size() - 1)]
		if main.mode == "":
			for a in bd[3]:
				var ak := String(a)
				ak = {"curse": "curseB", "charge": "chargeB", "summon": "summonB"}.get(ak, ak)
				l.append([ak, String(NM.get(ak, ak)), 0.0, false, false])
	else:
		if main.e_stun[ti] > 0.05:
			l.append(["stun", "気絶", main.e_stun[ti], true, false])
		if main.e_slow[ti] > 0.05:
			l.append(["slow", "鈍足", main.e_slow[ti], true, false])
		if main.e_curse[ti] > 0.05:
			l.append(["curse", "呪い", main.e_curse[ti], true, false])
		if el and main.e_mod[ti] > 0:
			l.append(["m%d" % main.e_mod[ti], NM["m%d" % main.e_mod[ti]], 0.0, false, false])
		for q in main._trait_keys(ti):
			var qk := String(q)
			if qk != "elite":
				l.append([qk, String(main.MonTr.TRN.get(qk, qk)), 0.0, false, ["phys", "fire", "cold", "light", "magic"].has(qk)])
		var ai := String(main.MonTr.X.get(t, {}).get("ai", ""))
		if NM.has(ai):
			l.append([ai, NM[ai], 0.0, false, false])
	var r := 18.0 if tab else 13.5
	var sx := 66.0 if tab else 50.0
	var x := 214.0 * k + r
	for q in mini(l.size(), 7):
		var e: Array = l[q]
		_icon(h, Vector2(x + float(q) * sx, 212.0 * k + r + 3.0), r, e[0], e[1], e[2], e[3], e[4], font, 13 if tab else 10)
	h.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
