extends RefCounted
## 神々の召喚：宙に現れる巨大な神と、その裁き。時間の流れ・当たり・カメラ・光・見た目をまとめて受け持つ。

const A4 = preload("res://art4.gd")
## md=モデル len=長さ hit=裁きの時刻 col=色 sc=大きさ cd=次に呼べるまで
const D := {
	"sm_sky": {"md": "gd_sky", "len": 6.4, "col": Color(1.0, 0.84, 0.46), "sc": 1.75, "cd": 75.0, "n": "天空神アウレリア", "say": "光あれ。影よ、還れ"},
	"sm_reap": {"md": "gd_reaper", "len": 5.4, "col": Color(0.70, 0.25, 1.0), "sc": 1.75, "cd": 60.0, "n": "冥府神モルヴァーン", "say": "命の刻限を、刈り取ろう"},
	"sm_ice": {"md": "gd_ice", "len": 5.0, "col": Color(0.42, 0.78, 1.0), "sc": 1.7, "cd": 50.0, "n": "氷巨神ヨルグレイム", "say": "凍てつけ。砕けよ"},
	"sm_ryu": {"md": "gd_ryu", "len": 5.4, "col": Color(0.55, 0.78, 1.0), "sc": 1.9, "cd": 45.0, "n": "雷龍ライゼン", "say": "天が、吼える"},
	"sm_phx": {"md": "gd_phoenix", "len": 4.6, "col": Color(1.0, 0.55, 0.16), "sc": 2.6, "cd": 40.0, "n": "不死鳥イグニア", "say": "灰より出でて、灰へ還す"},
	"sm_valk": {"md": "gd_valk", "len": 1.6, "col": Color(1.0, 0.85, 0.5), "sc": 1.6, "cd": 50.0, "n": "戦乙女の軍勢", "say": "剣となり、盾となろう"},
}
const R := 17.0        # 裁きの届く広さ
var m
var cur := {}          # いま現れている神 {id, t, lv, p, done:{}, hit:{}}
var cd := {}           # 技 -> 残り秒
var rig := {}
var rig_nm := ""
var node: Node3D
var ray: MeshInstance3D
var raym: ShaderMaterial
var pil: Array = []    # 光の柱 {p, t, life, w, col}
var k := 0.0           # 現れている度合い（暗転・カメラ）
var wash := 0.0        # 白い光
var gp := Vector3.ZERO # 神の位置
var rg := RandomNumberGenerator.new()

const RAY := "
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec2 c = vec2(0.5);
uniform vec3 col : source_color = vec3(1.0, 0.9, 0.6);
uniform float amt = 0.0;
uniform float wash = 0.0;
uniform sampler2D nz : repeat_enable, filter_linear_mipmap;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	vec2 d = SCREEN_UV - c; d.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y; float r = length(d); float a = atan(d.y, d.x) * 0.15915;
	float n1 = texture(nz, vec2(a * 3.0 + TIME * 0.010, 0.13 + TIME * 0.013)).r; float n2 = texture(nz, vec2(a * 7.0 - TIME * 0.016, 0.71)).r;
	float s = smoothstep(0.42, 0.85, n1 * 0.6 + n2 * 0.45); float f = exp(-r * 2.3);
	vec3 o = col * s * f * 0.62 * smoothstep(0.02, 0.22, r) + mix(col, vec3(1.0), 0.3) * exp(-r * 7.0) * 0.10 + col * exp(-abs(r - 0.34 - 0.01 * sin(TIME * 2.0)) * 60.0) * 0.14;
	ALBEDO = o * amt + mix(col, vec3(1.0), 0.55) * wash * (0.55 + 0.45 * exp(-r * 2.0)); ALPHA = 1.0;
}
"

func _init(main) -> void:
	m = main

func busy() -> bool:
	return not cur.is_empty()

func left(id: String) -> float:
	return float(cd.get(id, 0.0))

## 使えないときは true（わけも出す）
func blocked(id: String) -> bool:
	if not D.has(id):
		return false
	if left(id) > 0.0:
		m.msg_text = "%s は あと %d 秒で呼べる" % [D[id]["n"], int(ceil(left(id)))]
		m.msg_t = 1.4
		m.sfx("err")
		return true
	if busy():
		return true
	if m._in_village() and id != "sm_valk":
		m.msg_text = "村の中では、神を呼べない"
		m.msg_t = 1.4
		m.sfx("err")
		return true
	return false

func start(id: String, lv: int) -> void:
	var q: Dictionary = D[id]
	cd[id] = maxf(15.0, float(q["cd"]) * (1.0 - 0.025 * float(lv - 1)))
	cur = {"id": id, "t": 0.0, "lv": lv, "p": m.ppos, "done": {}, "kills0": m.kills}
	m.p_inv = maxf(m.p_inv, float(q["len"]) + 0.4)
	A4.preload_async([q["md"]])
	if m.net != null and m.net.live_on:
		for a in m.mact:
			if a.has("remote"):
				m.net.bless(String(a["remote"]), id, lv)
	_call(id)

## いっしょに遊ぶ仲間が呼んだ神を、見た目だけ映す（当たりは呼んだ人が決める）
func watch(id: String, lv: int) -> void:
	if busy() or not D.has(id) or m._in_village():
		return
	cur = {"id": id, "t": 0.0, "lv": lv, "p": m.ppos, "done": {}, "kills0": m.kills, "rem": true}
	A4.preload_async([D[id]["md"]])
	m.talk.sys("仲間が %s を呼んだ" % D[id]["n"], "ally")
	_call(id)

func _call(id: String) -> void:
	if m.snd != null:
		m.snd.play("chime", 2.0)
		m.snd.play({"sm_sky": "holy", "sm_reap": "void", "sm_ice": "ice", "sm_ryu": "thunder", "sm_phx": "fire", "sm_valk": "holy"}[id], 3.0, 0.7)
		m.snd.play("summon", 2.0, 0.8)

func stop() -> void:
	cur = {}
	pil.clear()
	if node != null:
		node.visible = false

func _once(key: String, at: float) -> bool:
	if float(cur["t"]) < at or cur["done"].has(key):
		return false
	cur["done"][key] = true
	return true

## 割合で効くダメージ。kill=true なら、どんな敵も消し去る（主は別）
func _smite(i: int, pct: float, kill: bool = false) -> void:
	if m.e_alive[i] == 0:
		return
	m.f5.hide.erase(i)
	var d: float = (m.e_max[i] * (4.0 if kill else pct) + 20.0 * float(m.plvl) * pct) / maxf(0.05, m.dmg_mult)
	if not kill:
		m.ftext(m.e_pos[i], str(int(d)), D[cur["id"]]["col"] if not cur.is_empty() else Color.WHITE, 18)
	m.hurt(i, d)

func _boss(pct: float) -> void:
	if not m.boss.is_empty() and m.boss["alive"] and Vector2(m.boss["p"]).distance_to(m.ppos) < R:
		var d: float = float(m.boss["max"]) * pct
		m.ftext(m.boss["p"], str(int(d)), Color(1.0, 0.95, 0.6), 26)
		pillar(m.boss["p"], 1.5, 1.2)
		m.boss_hurt(d)
	for sp in m.specials:
		if float(sp["hp"]) > 0.0 and Vector2(sp["p"]).distance_to(m.ppos) < R:
			m.special_hurt(sp, float(sp["hp"]) * 1.1 + 1.0 if pct >= 0.2 else float(sp["hp"]) * 0.5)

func pillar(p: Vector2, w: float, life: float) -> void:
	if pil.size() < 46:
		pil.append({"p": p, "t": 0.0, "life": life, "w": w, "col": D[cur["id"]]["col"] if not cur.is_empty() else Color.WHITE})

func update(dt: float) -> void:
	for id in cd.keys():
		cd[id] = float(cd[id]) - dt
		if float(cd[id]) <= 0.0:
			cd.erase(id)
			if m.snd != null:
				m.snd.play("chime", -6.0, 1.3)
			m.talk.sys("%s を、ふたたび呼べるようになった" % D[id]["n"], "ally")
	wash = maxf(0.0, wash - dt * (2.2 if wash > 0.45 else 0.6))
	for i in range(pil.size() - 1, -1, -1):
		pil[i]["t"] = float(pil[i]["t"]) + dt
		if float(pil[i]["t"]) >= float(pil[i]["life"]):
			pil.remove_at(i)
	if cur.is_empty():
		k = maxf(0.0, k - dt * 1.6)
		return
	cur["t"] = float(cur["t"]) + dt
	var t: float = cur["t"]
	var id := String(cur["id"])
	var q: Dictionary = D[id]
	var ln: float = q["len"]
	var big := id != "sm_valk"
	k = clampf(minf(t / 0.9, (ln - t) / 0.9), 0.0, 1.0) * (1.0 if big else 0.35)
	var lv: int = cur["lv"]
	if cur.has("rem"):
		if _once("hit", {"sm_sky": 3.1, "sm_reap": 1.9, "sm_ice": 2.1, "sm_ryu": 1.3, "sm_phx": 1.0, "sm_valk": 0.7}[id]):
			wash = 0.7
			m.shake = maxf(m.shake, 0.5)
			_snd("explode", 2.0, 0.7)
			m.fx_ev("godice" if id == "sm_ice" else "godring", m.ppos, 13.0, "light", q["col"])
		if t >= ln:
			cur = {}
		return
	m.p_freeze = 0.0
	match id:
		"sm_sky":
			if _once("say", 1.3):
				_say(q)
			if t > 1.4 and t < 3.0:
				# 裁きの前ぶれ：敵の足元が光り、身動きが取れなくなる
				for i in m.query(m.ppos, R):
					m.e_stun[i] = maxf(m.e_stun[i], 0.4)
			if _once("hit", 3.1):
				wash = 0.95
				m.shake = maxf(m.shake, 0.9)
				_snd("explode", 3.0, 0.6)
				_snd("holy", 4.0, 0.8)
				_snd("thunder", 2.0, 0.6)
				_boss(0.25 + 0.01 * float(lv))
				m.php = minf(m.pmaxhp, m.php + m.pmaxhp * 0.5)
				cur["hp0"] = m.ppos
			if t > 3.1 and t < 5.4:
				# 光の輪が広がり、ふれた敵から順に消えていく
				var rr: float = (t - 3.1) * 15.0
				var n := 0
				for i in m.query(m.ppos, minf(R + 2.0, rr)):
					if n < 9:
						pillar(m.e_pos[i], 0.75, 0.95)
					_smite(i, 1.0, true)
					n += 1
				if _once("r1", 3.15):
					m.fx_ev("godring", m.ppos, R, "light", q["col"])
				if _once("r2", 3.6):
					m.fx_ev("godring", m.ppos, R * 0.8, "light", Color(1, 1, 0.9))
				if _once("r3", 4.1):
					m.fx_ev("godring", m.ppos, R * 0.6, "light", q["col"])
		"sm_reap":
			if _once("say", 1.1):
				_say(q)
			for w in 3:
				if _once("h%d" % w, 1.9 + 0.75 * float(w)):
					m.shake = maxf(m.shake, 0.55)
					_snd("swing_big", 5.0, 0.55)
					_snd("void", 3.0, 0.8)
					m.slash(m.ppos, [0.4, 3.4, 1.9][w], 9.0 + float(w), 6.3 if w == 2 else 4.2, q["col"], "god", w)
					m.fx_ev("godring", m.ppos, 10.0 + 2.0 * float(w), "arcane", q["col"])
					var c := 0
					for i in m.query(m.ppos, R):
						var low: bool = m.e_hp[i] < m.e_max[i] * 0.55
						pillar(m.e_pos[i], 0.4, 0.5)
						_smite(i, 0.42 + 0.02 * float(lv), low)
						if m.e_alive[i] == 0:
							c += 1
					_boss(0.05 + 0.003 * float(lv))
					m.php = minf(m.pmaxhp, m.php + m.pmaxhp * minf(0.35, 0.03 * float(c)))
					m.pmp = minf(m.pmaxmp, m.pmp + m.pmaxmp * minf(0.35, 0.03 * float(c)))
					wash = maxf(wash, 0.28)
		"sm_ice":
			if _once("say", 1.0):
				_say(q)
			if t > 0.6 and t < 2.1:
				for i in m.query(m.ppos, R):
					m.e_slow[i] = maxf(m.e_slow[i], 1.5)
			if _once("act", 1.45):
				_play("attack", 0.75)
			if _once("hit", 2.1):
				wash = 0.75
				m.shake = maxf(m.shake, 1.0)
				_snd("quake", 5.0, 0.6)
				_snd("ice", 5.0, 0.7)
				m.fx_ev("godice", m.ppos, 12.0, "cold", q["col"])
				for i in m.query(m.ppos, R):
					m.e_stun[i] = maxf(m.e_stun[i], 5.0)
					_smite(i, 0.55 + 0.03 * float(lv))
				_boss(0.10 + 0.005 * float(lv))
			if _once("hit2", 3.5):
				# 凍った敵が、いっせいに砕ける
				m.shake = maxf(m.shake, 0.5)
				_snd("glass", 4.0, 0.8)
				_snd("ice", 4.0, 1.1)
				for i in m.query(m.ppos, R):
					m.fx_ev("boom", m.e_pos[i], 1.2, "cold", q["col"])
					_smite(i, 0.45 + 0.03 * float(lv))
		"sm_ryu":
			if _once("say", 0.9):
				_say(q)
			if t > 1.2 and t < 4.6 and fposmod(t, 0.14) < dt:
				var es: PackedInt32Array = m.query(m.ppos, R)
				for z in 2:
					var at: Vector2 = m.ppos + Vector2.from_angle(rg.randf() * TAU) * rg.randf_range(2.0, 11.0)
					if es.size() > 0:
						at = m.e_pos[es[rg.randi() % es.size()]]
					m.land(at, 1.9, "light", q["col"])
					for i in m.query(at, 1.9):
						m.e_stun[i] = maxf(m.e_stun[i], 0.7)
						_smite(i, 0.38 + 0.02 * float(lv))
					if not m.boss.is_empty() and m.boss["alive"] and Vector2(m.boss["p"]).distance_to(m.ppos) < R and z == 0 and rg.randf() < 0.3:
						_boss(0.015)
				wash = maxf(wash, 0.16)
				m.shake = maxf(m.shake, 0.18)
			if _once("fin", 4.5):
				wash = 0.6
				m.shake = maxf(m.shake, 0.7)
				_snd("thunder", 5.0, 0.6)
				_boss(0.05)
				for i in m.query(m.ppos, R):
					m.land(m.e_pos[i], 1.0, "light", q["col"])
					_smite(i, 0.6)
		"sm_phx":
			if _once("say", 0.6):
				_say(q)
			for w in 3:
				if _once("p%d" % w, 0.95 + 1.05 * float(w)):
					_snd("explode", 3.0, 0.8)
					_snd("fire", 4.0, 0.7)
					m.shake = maxf(m.shake, 0.45)
					wash = maxf(wash, 0.34)
					var u := Vector2.from_angle(0.78 + 2.1 * float(w))
					for z in 9:
						var at2: Vector2 = m.ppos + u * (float(z) - 4.0) * 2.6
						if m.walkable(at2.x, at2.y):
							m.fx_ev("boom", at2, 2.6, "fire", q["col"])
					m.fields.append({"p": m.ppos, "r": 8.5, "t": 1.4, "tick": 0.0, "every": 0.5, "lo": 1.0, "hi": 2.0, "el": "fire", "col": q["col"], "heal": 0.06, "wm": 0.0, "id": "sm_phx", "chill": 0.0})
					for i in m.query(m.ppos, R * 0.85):
						_smite(i, 0.40 + 0.025 * float(lv))
					_boss(0.035 + 0.002 * float(lv))
					m.php = minf(m.pmaxhp, m.php + m.pmaxhp * 0.25)
			if _once("rise", 1.0):
				m.aid.all(m.ppos, 12.0, 0.0, 0.6)
		"sm_valk":
			if _once("go", 0.7):
				_say(q)
				wash = 0.35
				for z in 3 + int(float(lv) / 5.0):
					var at3: Vector2 = m.ppos + Vector2.from_angle(float(z) * TAU / float(3 + int(float(lv) / 5.0)) + 0.6) * 1.9
					m._add_ally("gd_valk", at3, 45.0 + 2.0 * float(lv), 1.6 + 0.2 * float(lv), 1.5 + 0.16 * float(lv), "戦乙女")
					if not m.allies.is_empty():
						m.allies[-1]["solid"] = true
						pillar(m.allies[-1]["p"], 1.1, 1.3)
	if t >= ln:
		var kn: int = m.kills - int(cur["kills0"])
		if kn > 0 and id != "sm_valk":
			m.talk.sys("%s が %d 体を討った" % [q["n"], kn], "ally")
		cur = {}

func _say(q: Dictionary) -> void:
	m.talk.sys("%s「%s」" % [q["n"], q["say"]], "ally")

func _snd(nm: String, db: float, pt: float) -> void:
	if m.snd != null:
		m.snd.play(nm, db, pt)

func _play(an: String, sp: float) -> void:
	if rig.is_empty() or rig["anim"] == null:
		return
	var ap: AnimationPlayer = rig["anim"]
	if ap.has_animation(an):
		ap.play(an, 0.15, sp)

# ================================================= 見た目（fx3 が毎フレーム呼ぶ）
func draw(fx, dt: float) -> void:
	var v = fx.v
	if ray == null:
		ray = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2, 2)
		ray.mesh = qm
		raym = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = RAY
		raym.shader = sh
		raym.set_shader_parameter("nz", v.noise_tex)
		raym.render_priority = 100
		ray.material_override = raym
		ray.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.root.add_child(ray)
	ray.visible = k > 0.01 or wash > 0.01
	for p in pil:
		var u: float = float(p["t"]) / float(p["life"])
		var a := sin(minf(1.0, u * 3.0) * PI * 0.5) * (1.0 - smoothstep(0.45, 1.0, u))
		var b: Vector3 = fx.v3(p["p"], 0.0)
		var c: Color = p["col"]
		var w: float = float(p["w"]) * (1.0 - 0.45 * u)
		fx.strip([b, b + Vector3(0, 3, 0), b + Vector3(0, 6, 0), b + Vector3(0, 10, 0)], w * 2.0, Color(c.r, c.g, c.b, 0.75 * a), 2.0)
		fx.strip([b, b + Vector3(0, 5, 0), b + Vector3(0, 10, 0)], w * 0.45, Color(c.r, c.g, c.b, 0.8 * a), 0.0)
		fx.dl.append([8, p["p"], w * 3.0, 0.0, Color(c.r, c.g, c.b, a), 0.0])
		if rg.randf() < 0.5:
			fx.spark(b + Vector3(rg.randf_range(-0.4, 0.4), rg.randf_range(0.0, 1.5), rg.randf_range(-0.4, 0.4)) * w, Vector3(0, rg.randf_range(2.0, 5.5), 0), 0.9, 0.10, c.lightened(0.4), -0.5)
	if cur.is_empty():
		if node != null:
			node.visible = false
		if ray.visible:
			raym.set_shader_parameter("amt", 0.0)
			raym.set_shader_parameter("wash", minf(1.0, wash))
		return
	var id := String(cur["id"])
	var q: Dictionary = D[id]
	var t: float = cur["t"]
	var col: Color = q["col"]
	var ln: float = q["len"]
	# 神の体
	if rig_nm != String(q["md"]):
		if node != null:
			node.queue_free()
			node = null
			rig = {}
		if A4.ready(q["md"]):
			rig = A4.rig(q["md"], 1.0)
			rig_nm = q["md"]
			if not rig.is_empty():
				node = rig["root"]
				fx.root.add_child(node)
				rig["mat"].set_shader_parameter("rim", 0.9)
				rig["mat"].set_shader_parameter("rimc", col)
				rig["mat"].set_shader_parameter("em", 2.0)
				rig["mat"].set_shader_parameter("gain", 0.72)
				for a in ["idle", "walk"]:
					if rig["anim"] != null and rig["anim"].has_animation(a):
						rig["anim"].get_animation(a).loop_mode = Animation.LOOP_LINEAR
				_play("walk" if id in ["sm_phx", "sm_ryu"] else "idle", 1.0)
	# 画面の奥（カメラから見て主人公の向こう側）の宙に浮かぶ
	var cf: Vector3 = -v.cam3.global_transform.basis.z
	var fd := Vector3(cf.x, 0, cf.z).normalized()
	var base: Vector3 = fx.v3(m.ppos, 0.0)
	var into := clampf(t / 1.2, 0.0, 1.0)
	into = 1.0 - pow(1.0 - into, 3.0)
	var out := clampf((ln - t) / 0.8, 0.0, 1.0)
	var sc: float = q["sc"]
	var face := atan2(-fd.x, -fd.z)
	var pos := base + fd * 2.0 + Vector3(0, 0.75 + (1.0 - into) * 7.0 + 0.16 * sin(t * 1.7), 0)
	var lean := -0.22
	match id:
		"sm_ryu":
			# 空を大きく巡る
			var an := t * 1.5 + 0.6
			pos = base + Vector3(cos(an) * 6.0, 4.4 + 0.9 * sin(t * 2.3) + (1.0 - into) * 7.0, sin(an) * 6.0)
			face = atan2(-sin(an), cos(an))
			lean = 0.0
		"sm_phx":
			var w := clampi(int((t - 0.45) / 1.05), 0, 2)
			var uu := clampf((t - 0.45 - 1.05 * float(w)) / 1.05, 0.0, 1.0)
			var du := Vector2.from_angle(0.78 + 2.1 * float(w))
			pos = base + Vector3(du.x, 0, du.y) * lerpf(-15.0, 15.0, uu) + Vector3(0, 2.2 + 3.2 * pow(absf(uu - 0.5) * 2.0, 2.0) - 2.4, 0)
			face = atan2(du.x, du.y)
			lean = 0.0
		"sm_ice":
			pos = base + fd * 2.6 + Vector3(0, -0.1 - (1.0 - into) * 5.0, 0)
			lean = 0.0
		"sm_valk":
			pos = base + fd * 1.6 + Vector3(0, 1.4 + (1.0 - into) * 5.0, 0)
	gp = pos
	if node != null:
		node.visible = true
		node.transform = Transform3D((Basis(Vector3.UP, face) * Basis(Vector3.RIGHT, lean)).scaled(Vector3.ONE * sc * (0.75 + 0.25 * into)), pos)
		rig["mat"].set_shader_parameter("melt", 1.0 - out)
		rig["mat"].set_shader_parameter("hit", Color(col.r, col.g, col.b) * (0.02 + 0.6 * (1.0 - into) + 0.10 * minf(1.0, wash)))
		var ap: AnimationPlayer = rig["anim"]
		if ap != null:
			if id == "sm_sky" and _once("vis", 2.2):
				_play("cast", 0.55)
			elif id == "sm_reap":
				for w2 in 3:
					if _once("va%d" % w2, 1.55 + 0.75 * float(w2)):
						ap.stop(true)
						_play("attack", 1.1)
			ap.advance(dt)
			if not ap.is_playing():
				_play("idle", 1.0)
	var sp: Vector2 = v.cam3.unproject_position(pos + Vector3(0, 1.4 * sc * 0.6, 0)) / Vector2(v.sub.size) if not v.cam3.is_position_behind(pos) else Vector2(0.5, 0.2)
	raym.set_shader_parameter("c", sp)
	raym.set_shader_parameter("col", col)
	raym.set_shader_parameter("amt", k * (0.85 if id != "sm_phx" else 0.5))
	raym.set_shader_parameter("wash", minf(1.0, wash))
	# 足元の大きな陣・降りそそぐ光・舞う羽根
	var pr := minf(1.0, t * 1.2) * out
	var rr2 := (8.5 if id != "sm_valk" else 3.6) * pr
	fx.dl.append([9, m.ppos, rr2, 0.0, Color(col.r, col.g, col.b, 0.55 * out), 0.0])
	fx.dl.append([8, m.ppos, rr2 * 1.2, 0.0, Color(col.r, col.g, col.b, 0.10 * out), 0.0])
	fx.st.lights.append([Vector2(pos.x, pos.z) - Vector2(fd.x, fd.z) * 2.2, col.lerp(Color.WHITE, 0.4), 3.6 * k, 10.0, 4.4])
	fx.st.lights.append([m.ppos, col, 2.2 * k, 9.0, 1.6])
	if id == "sm_sky" or id == "sm_valk":
		for z in 2:
			var a3 := rg.randf() * TAU
			var d3 := rg.randf_range(0.5, 9.0)
			fx.spark(base + Vector3(cos(a3) * d3, rg.randf_range(3.0, 7.0), sin(a3) * d3), Vector3(rg.randf_range(-0.6, 0.6), -rg.randf_range(0.5, 1.3), rg.randf_range(-0.6, 0.6)), 2.4, 0.13, Color(1.0, 0.97, 0.85), 0.05)
	elif id == "sm_reap":
		for z in 2:
			var a4 := rg.randf() * TAU
			var d4 := rg.randf_range(1.0, 10.0)
			fx.puff(1, base + Vector3(cos(a4) * d4, 0.3, sin(a4) * d4), 1.0, 3.0, 1.5, Color(0.10, 0.03, 0.16, 0.55), 0.0, Vector3(-sin(a4), 0.5, cos(a4)) * 1.5, 0.5)
			fx.spark(base + Vector3(cos(a4) * d4, 0.1, sin(a4) * d4), Vector3(-cos(a4) * 1.5, rg.randf_range(1.5, 3.5), -sin(a4) * 1.5), 1.5, 0.12, col.lightened(0.2), -0.4)
	elif id == "sm_ice":
		for z in 3:
			var a5 := rg.randf() * TAU
			var d5 := rg.randf_range(1.0, 11.0)
			fx.spark(base + Vector3(cos(a5) * d5, rg.randf_range(1.0, 5.0), sin(a5) * d5), Vector3(-sin(a5) * 4.0, -1.0, cos(a5) * 4.0), 1.1, 0.09, Color(0.85, 0.95, 1.0), 0.2)
		if rg.randf() < 0.4:
			var a6 := rg.randf() * TAU
			fx.puff(1, base + Vector3(cos(a6) * 5.0, 0.4, sin(a6) * 5.0), 1.4, 4.0, 1.5, Color(0.72, 0.88, 1.0, 0.30), 0.0, Vector3(-sin(a6), 0.1, cos(a6)) * 2.5, 0.8)
	elif id == "sm_ryu":
		if fx.main.t_total - float(cur.get("lb", 0.0)) > 0.07:
			cur["lb"] = fx.main.t_total
			cur["sd"] = rg.randi()
		for z in 3:
			var a7 := float(z) * 2.1 + t * 1.5
			fx.bolt(pos + Vector3(0, 0.6, 0), pos + Vector3(cos(a7) * 3.0, rg.randf_range(-0.2, 0.2) - 1.0, sin(a7) * 3.0), 0.16, col, int(cur.get("sd", 1)) + z * 17, 0.9, 0.16)
		if rg.randf() < 0.5:
			fx.puff(1, pos + fx.rnd3(1.6, 0.8), 1.6, 4.2, 1.3, Color(0.10, 0.13, 0.22, 0.6), 0.0, Vector3.ZERO, 0.45)
	elif id == "sm_phx":
		for z in 3:
			fx.puff(0, pos + fx.rnd3(1.1, 1.2) + Vector3(0, 1.4, 0), 1.3, 2.6, 0.75, Color.WHITE, 0.0, Vector3(0, 0.8, 0), 1.3)
			fx.spark(pos + fx.rnd3(1.4, 2.0), fx.rnd3(2.0, 1.0), 1.3, 0.11, Color(1.0, 0.65, 0.2), 1.5)

## カメラ：見下ろしの角度を寝かせて、宙の神まで画面に入れる
func cam_pitch(p: float) -> float:
	return lerpf(p, minf(p, 33.0), smoothstep(0.0, 1.0, k))

func cam_wide() -> float:
	return 1.0 + 0.22 * smoothstep(0.0, 1.0, k)

## まわりを暗くして、神の色の光で照らす
func light(v) -> void:
	if k <= 0.0 and wash <= 0.0:
		return
	var col: Color = D[cur["id"]]["col"] if not cur.is_empty() else Color(1.0, 0.95, 0.8)
	v.sun.light_energy = v.sun.light_energy * (1.0 - 0.55 * k) + 0.7 * minf(1.0, wash)
	v.sun.light_color = v.sun.light_color.lerp(col, maxf(0.55 * k, minf(1.0, wash)))
	v.env.ambient_light_energy *= 1.0 - 0.45 * k
	v.env.ambient_light_color = v.env.ambient_light_color.lerp(col * 0.5, 0.4 * k)
