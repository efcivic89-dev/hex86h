extends Node
## 音：効果音は assets/snd（tools/blender/snd.py で合成した音）。場所に合わせて響きを変え、同じ音が続いても単調にならないよう少しずつ変える

const DIR := "res://assets/snd/"
# 種類の数（同じ音のちがう版）
const N := {"swing": 3, "swing_big": 2, "katana": 3, "punch": 3, "kick": 2, "hit": 4, "hit_metal": 3, "crit": 2, "bow": 3, "shuriken": 2, "spear": 2, "block": 2, "miss": 2, "fire": 3, "explode": 3, "ice": 3, "thunder": 3, "zap": 3, "holy": 2, "heal": 2, "dark": 3, "void": 2, "poison": 2, "bone": 3, "water": 2, "wind": 2, "quake": 2, "roar": 2, "kiai": 3, "buff": 2, "tele": 2, "anvil": 3, "equip": 2, "ui": 2, "gold": 3, "pick": 2, "pot": 2, "step": 4, "step_wet": 3, "hurt_m": 3, "hurt_f": 3, "growl": 4, "die": 4, "shriek": 3, "hiss": 2, "boss": 2, "squish": 3, "whisper": 3, "giggle": 2, "sob": 2, "sting": 2, "drone": 2, "eerie": 3, "crow": 2, "chain": 2, "chime": 3, "rumble": 2, "neigh": 3, "snort": 3, "hfire": 2, "hoof": 3, "hgal": 3, "alert": 2}
# 音の大きさ(dB)
const DB := {"swing": -15.0, "swing_big": -12.0, "katana": -14.0, "punch": -9.0, "kick": -8.0, "hit": -11.0, "hit_metal": -14.0, "crit": -6.0, "bow": -11.0, "shuriken": -14.0, "spear": -12.0, "block": -11.0, "miss": -20.0, "fire": -10.0, "explode": -5.0, "ice": -10.0, "thunder": -6.0, "zap": -12.0, "holy": -11.0, "heal": -11.0, "dark": -10.0, "void": -8.0, "poison": -12.0, "bone": -10.0, "water": -10.0, "wind": -11.0, "quake": -5.0, "roar": -9.0, "kiai": -10.0, "buff": -10.0, "tele": -10.0, "meteor": -8.0, "summon": -9.0, "anvil": -10.0, "break": -7.0, "equip": -14.0, "ui": -16.0, "gold": -15.0, "pick": -13.0, "drop_good": -8.0, "pot": -12.0, "level": -7.0, "err": -15.0, "step": -27.0, "step_wet": -24.0, "portal": -9.0, "door": -10.0, "hurt_m": -11.0, "hurt_f": -12.0, "growl": -15.0, "die": -14.0, "shriek": -9.0, "hiss": -14.0, "boss": -5.0, "squish": -11.0, "whisper": -9.0, "giggle": -10.0, "sob": -11.0, "knock": -6.0, "bang": -4.0, "heart": -9.0, "sting": -5.0, "drone": -9.0, "eerie": -13.0, "musicbox": -12.0, "wheel": -13.0, "chant": -8.0, "breath": -11.0, "crow": -13.0, "bell": -7.0, "gallop": -10.0, "chain": -13.0, "tick": -11.0, "chime": -13.0, "rumble": -8.0, "glass": -9.0, "neigh": -7.0, "snort": -11.0, "hfire": -9.0, "hoof": -11.0, "hgal": -9.0, "alert": -7.0}
const ALIAS := {"cast": "zap", "boom": "explode", "zap": "thunder"}
const GAP := {"hit": 55, "miss": 90, "die": 70, "growl": 260, "step": 120, "gold": 60, "hurt_m": 280, "hurt_f": 280, "explode": 70, "fire": 60, "ice": 60, "thunder": 70, "dark": 60, "swing": 60}

var cache := {}
var players: Array = []
var pk := 0
var last := {}
var muted := false
var fem := false             # 主人公が女性なら、うめき声も変える
var rv: AudioEffectReverb
var bus := "SFX"

# ---- BGM：ブラウザ版の手続き生成BGM(MOODS)をそのまま録った音を、場面ごとに切り替える ----
const MUS_PK := {"title": 0.281, "village": 0.2, "dungeon": 0.153, "combat": 0.327, "boss": 0.534, "horror": 0.474, "hero": 0.41}
var mus_a: AudioStreamPlayer
var mus_b: AudioStreamPlayer
var mus_cur := ""
var mus_on := true
var mus_streams := {}

func set_mood(name: String) -> void:
	if name == mus_cur or mus_a == null:
		return
	if not mus_streams.has(name):
		var path := "res://assets/mus/%s.ogg" % name
		var st = load(path) if ResourceLoader.exists(path) else null
		if st != null and "loop" in st:
			st.loop = true
		mus_streams[name] = st
	var st2 = mus_streams[name]
	if st2 == null:
		return
	mus_cur = name
	# 鳴っている方を消しながら、もう一方で新しい曲を上げる
	var old := mus_a
	mus_a = mus_b
	mus_b = old
	mus_a.stream = st2
	mus_a.volume_db = -60.0
	mus_a.play()
	var tgt := linear_to_db(float(MUS_PK.get(name, 0.3)) / 0.89 * 1.7)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mus_a, "volume_db", tgt, 1.2 if (name == "horror" or name == "hero") else 2.4)
	tw.tween_property(mus_b, "volume_db", -60.0, 1.2 if name == "horror" else 2.2)
	tw.chain().tween_callback(mus_b.stop)

func _ready() -> void:
	mus_a = AudioStreamPlayer.new()
	mus_b = AudioStreamPlayer.new()
	add_child(mus_a)
	add_child(mus_b)
	_bus()
	for i in 22:
		var p := AudioStreamPlayer.new()
		p.bus = bus
		add_child(p)
		players.append(p)

func st(nm: String) -> AudioStream:
	if not cache.has(nm):
		var p := DIR + nm + ".ogg"
		cache[nm] = load(p) if ResourceLoader.exists(p) else null
	return cache[nm]

func _bus() -> void:
	if AudioServer.get_bus_index("MUS") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "MUS")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	mus_a.bus = "MUS"
	mus_b.bus = "MUS"
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "SFX")
		AudioServer.set_bus_send(i, "Master")
		rv = AudioEffectReverb.new()
		rv.wet = 0.10
		rv.dry = 1.0
		rv.room_size = 0.3
		AudioServer.add_bus_effect(i, rv)
		var lm := AudioEffectHardLimiter.new()       # たくさん重なっても割れないように
		lm.ceiling_db = -1.0
		AudioServer.add_bus_effect(i, lm)

## 場所の響き：0=外 1=地下 2=洞窟・神殿
func room(k: int) -> void:
	if rv == null:
		return
	rv.wet = [0.06, 0.20, 0.30][k]
	rv.room_size = [0.25, 0.62, 0.86][k]
	rv.damping = [0.8, 0.5, 0.3][k]

func play(nm: String, add_db: float = 0.0, pitch: float = 1.0, vary: float = 0.06) -> void:
	if muted:
		return
	var b := nm
	if nm == "anvil_far":
		b = "anvil"
	var now := Time.get_ticks_msec()
	if now - int(last.get(b, -9999)) < int(GAP.get(b, 40)):
		return
	last[b] = now
	var n: int = N.get(b, 1)
	var s := st(b + (str(randi() % n) if n > 1 else ""))
	if s == null:
		return
	# 空いている物を使う。無ければ、いちばん前に鳴らした物を止めて使う
	var p: AudioStreamPlayer = null
	for i in players.size():
		var q: AudioStreamPlayer = players[(pk + i) % players.size()]
		if not q.playing:
			p = q
			pk = (pk + i + 1) % players.size()
			break
	if p == null:
		p = players[pk]
		pk = (pk + 1) % players.size()
	p.stream = s
	p.volume_db = float(DB.get(b, -10.0)) + add_db + randf_range(-1.2, 0.6)
	p.pitch_scale = clampf(pitch * randf_range(1.0 - vary, 1.0 + vary), 0.4, 2.2)
	p.play()

## 離れた所の音：遠いほど小さく
func at(nm: String, dist: float, pitch: float = 1.0) -> void:
	if dist < 16.0:
		play(nm, -dist * 1.3, pitch)

# ---- くり返す音（オーラ・川・溶岩など）
var loops := {}
func loop_set(nm: String, db: float) -> void:
	# db が -60 以下なら止める
	var p: AudioStreamPlayer = loops.get(nm)
	if p == null:
		if db <= -60.0:
			return
		var s := st(nm)
		if s == null:
			return
		if "loop" in s:
			s.loop = true
		p = AudioStreamPlayer.new()
		p.bus = bus
		p.stream = s
		p.volume_db = -50.0
		add_child(p)
		loops[nm] = p
	if db <= -60.0:
		if p.playing:
			p.volume_db = lerpf(p.volume_db, -62.0, 0.12)
			if p.volume_db < -55.0:
				p.stop()
	else:
		if not p.playing:
			p.volume_db = -45.0
			p.play()
		p.volume_db = lerpf(p.volume_db, db, 0.12)

func loops_off() -> void:
	for k in loops:
		loops[k].stop()

func sfx(k: String) -> void:
	if k == "hurt":
		play("hurt_f" if fem else "hurt_m")
		play("hit", -5.0, 0.85)
		return
	play(String(ALIAS.get(k, k)))

## 昔の「波形の音」の呼び出しを、近い感じの本物らしい音に置きかえる
func tone(type: String, f0: float, f1: float, dur: float, vol: float) -> void:
	var v := linear_to_db(clampf(vol * 4.0, 0.02, 1.0)) + 6.0
	if type == "square" and f0 >= 900.0:
		play("tick", v)
	elif type == "square":
		play("growl", v, 0.8)
	elif type == "sawtooth":
		if f0 >= 1200.0:
			play("shriek", v, clampf(f0 / 1500.0, 0.8, 1.25))
		elif f0 >= 500.0:
			play("eerie" if dur > 0.7 else "crow", v)
		elif vol >= 0.12 and dur >= 0.9:
			play("boss", v)
		else:
			play("growl", v + 3.0, clampf(f0 / 95.0, 0.65, 1.4))
	elif f0 <= 150.0:
		if vol >= 0.2:
			play("bell", v)
		elif dur < 0.2:
			play("step", v + 12.0, 0.8)
		elif dur < 1.3:
			play("heart", v)
		else:
			play("drone" if dur > 1.7 else "rumble", v)
	elif f1 > f0:
		play("chime", v + 2.0, clampf(f0 / 900.0, 0.7, 1.4))
	elif dur >= 0.55:
		play("eerie", v + 4.0, clampf(f0 / 560.0, 0.6, 1.5))
	else:
		play("ui", v)

const EL_S := {"fire": "fire", "cold": "ice", "light": "thunder", "arcane": "dark", "psn": "poison", "phys": "swing_big"}
## 技を出したときの音
func cast(id: String, sk: Dictionary, wt: String, el: String) -> void:
	var w: String = {"katana": "katana", "sword": "swing", "axe": "swing_big", "mace": "swing_big", "bow": "bow", "xbow": "bow", "spear": "spear", "knuckle": "punch", "fist": "punch", "dagger": "swing", "staff": "swing", "scepter": "swing"}.get(wt, "swing")
	if sk.has("snd"):
		for n in sk["snd"]:
			play(n)
		return
	if id == "attack":
		play(w)
		return
	var k: String = sk["kind"]
	match k:
		"melee", "cleave":
			play(w, 1.5, 0.92)
			play("swing_big", -5.0)
		"arrow":
			play("shuriken" if id == "fan" else "bow")
			if el != "phys":
				play(EL_S.get(el, "fire"), -7.0, 1.2)
		"proj":
			play({"fire": "fire", "cold": "ice", "light": "holy" if id == "holybolt" else "zap"}.get(el, "bone" if id == "bonespear" else "dark"), 0.0, 1.1)
		"nova":
			play("ice")
			play("wind", -6.0)
		"beam", "chain":
			play("thunder")
		"cone":
			play("fire", 2.0, 0.85)
		"meteor":
			play("meteor")
		"smite", "divine":
			play("holy")
			play("thunder", -6.0)
		"zone":
			play("bow" if id == "rain" else "holy")
		"cry":
			play("roar")
		"quake":
			play("quake")
		"leap":
			play("kiai")
			play("wind", -4.0)
		"tele":
			play("tele" if id == "teleport" else "wind")
		"heal":
			play("heal")
		"buff":
			play("buff")
			if id in ["berserk", "z_warlord", "z_frenzy", "w_demonform"]:
				play("roar", -3.0)
		"aura":
			play("buff", 0.0, 0.85)
		"raise", "skelwar", "curse", "chaos":
			play("summon")
		"cexp":
			play("squish")
		"drain":
			play("void", -3.0, 1.3)
		"gx":
			match String(sk["g"]["t"]):
				"cleave":
					play(w, 1.5, 0.9)
					play("quake" if float(sk["g"].get("sh", 0.0)) >= 0.25 else "swing_big", -3.0)
				"rush":
					play("wind")
					play(w)
				"summon":
					play("summon")
				"heal":
					play("heal")
				"sac":
					play("squish")
				"pull":
					play("chain")
				"vortex":
					play("void")
				_:
					play({"fire": "fire", "cold": "ice", "light": "holy" if id.begins_with("z_h") or id.begins_with("z_j") or id.begins_with("z_p") else "zap", "arcane": "dark", "psn": "poison"}.get(el, "wind"), 1.0)
		_:
			play("dark")

func jingle() -> void:
	play("drop_good")
