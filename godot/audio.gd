extends Node
## 効果音：ブラウザ版と同じ「波形・周波数の変化・長さ・音量」を、その場で合成して鳴らす（SFXD と tone の移植）

const SFXD := {
	"hit": ["sawtooth", 190.0, 60.0, 0.09, 0.06], "miss": ["triangle", 300.0, 200.0, 0.07, 0.03], "swing": ["triangle", 260.0, 120.0, 0.1, 0.035],
	"hurt": ["square", 110.0, 50.0, 0.16, 0.07], "cast": ["sine", 420.0, 900.0, 0.16, 0.06], "boom": ["sine", 110.0, 28.0, 0.45, 0.16],
	"pick": ["triangle", 700.0, 1300.0, 0.1, 0.05], "gold": ["triangle", 1100.0, 1600.0, 0.06, 0.04], "die": ["sawtooth", 150.0, 40.0, 0.28, 0.07],
	"equip": ["square", 300.0, 500.0, 0.07, 0.04], "ice": ["triangle", 1400.0, 500.0, 0.3, 0.05], "zap": ["sawtooth", 900.0, 200.0, 0.18, 0.05],
	"pot": ["sine", 300.0, 600.0, 0.2, 0.06], "err": ["square", 140.0, 110.0, 0.1, 0.04]
}
const RATE := 22050
const GAIN := 4.0

var cache := {}
var players: Array = []
var last := {}
var muted := false

func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

func _make(type: String, f0: float, f1: float, dur: float, vol: float) -> AudioStreamWAV:
	var n := int((dur + 0.02) * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var ph := 0.0
	f1 = maxf(20.0, f1)
	for i in n:
		var t := float(i) / float(RATE)
		var u := minf(1.0, t / dur)
		var f := f0 * pow(f1 / f0, u)
		var g := vol * pow(0.0001 / vol, u)
		ph = fmod(ph + f / float(RATE), 1.0)
		var w := 0.0
		match type:
			"sine":
				w = sin(ph * TAU)
			"square":
				w = 1.0 if ph < 0.5 else -1.0
			"sawtooth":
				w = ph * 2.0 - 1.0
			_:
				w = 4.0 * absf(ph - 0.5) - 1.0
		var v := clampi(int(w * g * GAIN * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, v)
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s

func tone(type: String, f0: float, f1: float, dur: float, vol: float) -> void:
	if muted:
		return
	var key := "%s|%d|%d|%d|%d" % [type, int(f0), int(f1), int(dur * 1000.0), int(vol * 1000.0)]
	if not cache.has(key):
		cache[key] = _make(type, f0, f1, dur, vol)
	for p in players:
		if not p.playing:
			p.stream = cache[key]
			p.play()
			return
	players[0].stream = cache[key]
	players[0].play()

func sfx(k: String) -> void:
	if not SFXD.has(k):
		return
	var now := Time.get_ticks_msec()
	if last.has(k) and now - int(last[k]) < 45:
		return
	last[k] = now
	var d: Array = SFXD[k]
	tone(d[0], d[1], d[2], d[3], d[4])

func jingle() -> void:
	var fs := [523.0, 659.0, 784.0, 1046.0]
	for i in fs.size():
		get_tree().create_timer(0.09 * float(i)).timeout.connect(func(): tone("triangle", fs[i], fs[i] * 1.01, 0.22, 0.07))
