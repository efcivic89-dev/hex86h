extends CanvasLayer
## 物語：Blenderで撮った動画と字幕、章ごとの筋書き、村長の話、主の言葉、いまの目的、見返すための「物語」の画面

const ACTF := {2: "act2", 3: "act3", 4: "act4", 5: "act5", 6: "act6"}
## 動画ごとの題と、字幕 [出る秒, 消える秒, 文]
const FILM := {
	"op": ["序章　墜ちた聖域", [
		[0.6, 3.4, "空には、聖域があった。"], [3.6, 6.8, "その鐘の音が、死者を静かな眠りへ導いていた。"],
		[7.5, 10.3, "ある夜。皇帝ネクロスは、亡くした娘を返せと――"], [10.6, 13.8, "弔いの鐘を、打ち砕いた。"],
		[14.6, 20.6, "聖域は墜ち、鐘は六つに割れて、地の底へ散った。"],
		[21.5, 24.4, "眠れなくなった死者たちが、起き上がる。"], [24.7, 27.7, "父も、母も、友も。"],
		[28.4, 31.0, "夜は、日ごとに長くなる。"], [31.2, 33.8, "この火が消えたら、もう朝は来ない。"],
		[34.6, 38.0, "鐘の最後の一打を、その胸に受けた者がいた。"], [38.4, 41.8, "――起きて。鐘を、もう一度鳴らして。"]]],
	"act2": ["第二章　死を恐れた王たち", [[0.4, 3.3, "一つめの欠片は戻った。だが、夜はまだ明けない。"], [3.6, 6.8, "砂の下では、死を恐れた王たちが、欠片の力で眠りを拒んでいる。"]]],
	"act3": ["第三章　奪われた魂", [[0.4, 3.3, "密林の寺院で、呪術王は行き場のない魂を集めていた。"], [3.6, 6.8, "彼は嗤う。「鐘は落ちたのではない。割った者がいるのだ」"]]],
	"act4": ["第四章　鏡の中の不在", [[0.5, 3.6, "凍てついた納骨堂で、鏡の前に立つ。"], [4.0, 7.8, "……映らない。わたしは、あの夜に、もう死んでいたのだ。"]]],
	"act5": ["第五章　ささやいた者", [[0.4, 3.3, "皇帝の耳に、ささやいた者がいる。"], [3.6, 6.8, "「鐘を割れば、娘は還る」――堕天の魔王、ベリアル。"]]],
	"act6": ["終章　星の墜ちる橋", [[0.5, 3.6, "橋の上で、少女が待っていた。皇帝の娘、リゼ。"], [3.9, 7.8, "「お父さまを、眠らせてあげて。わたしは、もう怖くないから」"]]],
	"end": ["結び　夜明け", [[0.4, 3.2, "六つの欠片が、ひとつになる。"], [3.5, 6.8, "鐘が鳴る。長い、長い夜の終わりに。"], [7.6, 11.0, "「今度は、あなたが生きて」――リゼの声がした。"], [11.3, 14.8, "鏡の中に、わたしがいる。朝が、来た。"]]]}
const LEN := {"op": 42.0, "act2": 7.0, "act3": 7.0, "act4": 8.0, "act5": 7.0, "act6": 8.0, "end": 15.0}
const CUE := {"op": [[2.2, "bell"], [10.6, "break"], [10.7, "bell"], [15.0, "quake"], [18.5, "explode"], [22.2, "squish"], [24.5, "growl"], [30.0, "whisper"], [37.4, "holy"], [38.4, "breath"]],
	"act2": [[2.0, "bone"], [4.2, "growl"]], "act3": [[0.6, "chant"], [4.0, "giggle"]], "act4": [[3.8, "heart"], [5.4, "sting"]], "act5": [[1.0, "fire"], [3.4, "roar"]], "act6": [[1.0, "chime"], [5.0, "sob"]],
	"end": [[1.6, "bell"], [3.8, "bell"], [6.0, "bell"], [8.0, "holy"], [11.0, "chime"]]}
const SUM := {"op": "皇帝ネクロスが弔いの鐘を割り、空の聖域は墜ちた。死者は眠れなくなり、夜は長くなっていく。鐘の最後の一打を胸に受けたあなたの一撃だけが、死者を眠らせることができる。六つの欠片を集め、鐘をもう一度鳴らすために、あなたは戦う。",
	"act2": "砂漠の王たちは、死ぬのが怖かった。欠片の力で眠りを拒み、民の屍を従えて、終わらない治世を続けている。",
	"act3": "呪術王マルゴスは、行き場を失った魂を食べて力にしていた。そして、鐘は自然に落ちたのではなく、誰かが割ったのだと告げる。",
	"act4": "鏡に自分が映らない。あなたはあの夜、聖域とともに一度死んでいた。鐘の一打だけが、その体を動かしている。",
	"act5": "娘を失った皇帝に「鐘を割れば還る」と教えたのは、堕天の魔王ベリアル。聖域を守っていた騎士セラフも、その言葉に堕ちた。",
	"act6": "還ってきた娘リゼは、父が世界を壊していくのを、ずっと見ていた。父を眠らせてほしい、と彼女は願う。",
	"end": "鐘は鳴り、死者は眠り、朝が来た。リゼが残した命で、あなたは鏡の中に戻った。――けれど、鐘の音は地の底までは届いていない。もっと深い夜が、まだ残っている。"}
## 村長エルダの話（階ごと）
const ELDER := ["森の奥の古樹も、昔は旅人に木陰をくれたものじゃ。鐘が割れてから、根が死者をつかんで離さん", "墓守のヘルガは、わしの幼なじみでな。……どうか、眠らせてやってくれ", "地下に、鐘の一つめの欠片がある。屍の王が呑みこんだのじゃ。取り戻せば、夜が少し短くなる",
	"砂の下から、誰かの祈りが聞こえるそうじゃ。死にたくない、死にたくない、とな", "王たちは、死を恐れて欠片にすがった。おかげで民も、眠ることを許されておらん", "二つめの欠片は、王家の墓の底。……急いでくれ。今朝は、日がのぼるのが一刻おそかった",
	"沼の底には、村が一つ沈んでおる。みな、まだ家に帰ろうと歩いておるのじゃ", "霧の中で名を呼ばれても、振り向くでないぞ。それは、もう人ではない", "寺院の呪術王は、鐘を割った者を知っておる。三つめの欠片と一緒に、聞き出してくれ",
	"おぬし、寒さを感じておらんのか。……いや、何でもない。気をつけてな", "このごろ、鏡を見たか？　……見ていないなら、それでよい", "すまん。わしは知っておったのじゃ。おぬしを墓から起こしたのは、このわしじゃから",
	"灰の荒野の先に、皇帝をそそのかした者がおる。すべては、あの囁きから始まった", "堕ちた聖騎士セラフは、鐘の守り手じゃった。救えなかった者の数だけ、鎧が重くなった", "五つめの欠片は、魔王の胸の中。囁きに、耳を貸すでないぞ。望みを言い当ててくるからの",
	"星が墜ちはじめた。残された夜は、もう長くない", "リゼという娘に会うたか。あの子は、生き返りたいなどと、一度も願わなかったのじゃ", "行ってこい。鐘が鳴ったら、わしも眠れる。……長いこと、付き合わせてしもうたな"]
## 主が現れたとき・倒れたときの言葉
const MEET := ["この森に眠る者を、起こすな……", "墓は、わたしが守る。誰も、出してはならぬ", "腹が、満ちぬ。鐘を喰ろうても、満ちぬのだ", "砂はすべてを覆う。おまえも、覆う", "王は死なぬ。死なぬのだ。そうであろう？", "砕け。並べろ。王の間に、骨が足りぬ",
	"かえっておいで。みんな、泥の中で待っている", "根は、忘れぬ。おまえの足音も", "ほう……死人が、死人を狩りに来たか", "冬は終わらぬ。終わらせぬ", "その胸の音……鐘の音ね。凍らせてあげる", "おまえも、こちら側の者だ。なぜ剣を向ける",
	"燃え残りに、用はない", "守れなかった。だから、もう誰も通さぬ", "望みを言え。生き返りたいのだろう？", "空を返せ。星を返せ", "映っているのは、本当におまえか", "リゼは還ってきた。それの、何が罪だ"]
const FALL := ["……鳥の声が、聞こえる", "ああ……やっと、交代の時間だね", "欠片が、光を取り戻した。その奥で、誰かが礼を言った", "砂に、風の音が戻った", "「そうか。……眠っても、よかったのか」", "欠片が、二つめの光をともした。王たちの棺が、静かに閉じていく",
	"泥の上に、灯がひとつずつ消えていく。みな、家に着いたのだ", "蔦がほどけ、旅人たちの影が空へのぼった", "「鐘を割ったのは、皇帝だ。娘のために、な……」", "吹雪がやんだ。遠くで、狼が一度だけ鳴いた", "「あなた、鏡を……見ないほうが、いいわ」", "「将軍ヴォルク、任を解く」――誰かの声に、彼は敬礼して崩れた",
	"灰の下に、小さな芽があった", "「すまない。……鐘を、頼む」", "「皇帝は、自分の意志で割ったのだ。わたしは、ささやいただけ……」", "星が、ひとつだけ空へ戻っていった", "鏡の回廊に、あなたの足音だけが残った", "「リゼ……。おやすみ」"]
var m
var on := false            # 動画を流している
var book := false          # 「物語」の画面
var cur := ""
var t := 0.0
var cue := 0
var vid: VideoStreamPlayer
var cv: Control
var seen := {}
var queue: Array = []
var wait_end := -1.0
var fall_t := -1.0
var fall_f := 0
var hv := Vector2(-99, -99)
var sel := "op"
var skip_a := 0.0

func setup(main) -> void:
	m = main
	layer = 90
	visible = false
	cv = Control.new()
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cv)
	cv.draw.connect(_draw_cv)

func _live() -> bool:
	return m.net != null and m.net.live_on

func has(k: String) -> bool:
	return bool(seen.get(k, false))

## 欠片を取り戻した数（章の最後の主を倒した数）
func shards() -> int:
	var n := 0
	for a in range(1, 7):
		var q = m.qs.get("%d_%d" % [m.diff, a * 3])
		if q is Dictionary and bool(q.get("bd", false)):
			n += 1
	return n

func goal() -> String:
	var a: Array = m.Areas.area(m.floor_no)
	var last: bool = m.floor_no % 3 == 0
	if m.mode != "":
		return ""
	if not m.boss.is_empty() and not m.boss["alive"] or bool(m._qst().get("bd", false)):
		return "目的：階段を下り、次の地へ" if m.floor_no < 18 else "目的：鐘は鳴った。朝が来る"
	return ("目的：%sを倒し、鐘の欠片を取り戻す（%d/6）" if last else "目的：%sを眠らせ、先へ進む（欠片 %d/6）") % [a[3], shards()]

func elder() -> String:
	return ELDER[clampi(m.floor_no - 1, 0, 17)]

## はじめての冒険・前から続けている冒険：まだ見ていなければ、序章から
func begin() -> void:
	if not has("op"):
		play("op")

func on_floor() -> void:
	if m.mode != "" or m.title_open:
		return
	var a: int = m.Areas.act_of(m.floor_no)
	if ACTF.has(a) and has("op") and not has(ACTF[a]):
		play(ACTF[a])

func boss_down() -> void:
	if m.mode != "":
		return
	fall_t = 2.6
	fall_f = m.floor_no
	if m.floor_no == 18:
		wait_end = 9.0

func tick(dt: float) -> void:          # 冒険中、毎フレーム
	if m.mode == "" and not m.boss.is_empty() and m.boss["alive"] and not m.boss.has("met") and Vector2(m.boss["p"]).distance_to(m.ppos) < 10.5:
		m.boss["met"] = true
		m.say("%s「%s」" % [String(m.boss["name"]), MEET[clampi(m.floor_no - 1, 0, 17)]], 4.5, "danger")
		m.talk.major(String(m.boss["name"]), "「%s」" % MEET[clampi(m.floor_no - 1, 0, 17)], "この地の主が、立ちはだかる", true, 4.5)
	if fall_t > 0.0:
		fall_t -= dt
		if fall_t <= 0.0:
			m.say(FALL[clampi(fall_f - 1, 0, 17)], 5.0, "story")
			m.talk.major("弔いの鐘の欠片　%d / 6" % shards() if fall_f % 3 == 0 else String(m.Areas.area(fall_f)[3]) + "は、眠りについた", FALL[clampi(fall_f - 1, 0, 17)], "階段が現れた。次の地へ進め" if fall_f < 18 else "すべての欠片が、そろった", false, 6.5)
			if fall_f % 3 == 0:
				if m.snd != null:
					m.snd.play("bell", 2.0)
				m.say("弔いの鐘の欠片を取り戻した（%d/6）" % shards(), 5.0, "story")
				m.add_ring(m.ppos, 5.0, 1.6, Color(1.0, 0.82, 0.45))
	if wait_end > 0.0:
		wait_end -= dt
		if wait_end <= 0.0 and not has("end"):
			play("end")

func play(k: String, again: bool = false) -> void:
	if on or (_live() and not again):
		if _live():
			m.say("物語の続きは、メニューの「物語」から見られる", 4.0, "story")
		return
	if m.testing or DisplayServer.get_name() == "headless":
		seen[k] = true
		return
	on = true
	cur = k
	t = 0.0
	cue = 0
	skip_a = 0.0
	visible = true
	book = false
	m.hold_l = false
	m.moving = false
	var p := "res://assets/film/%s.ogv" % k
	if ResourceLoader.exists(p):
		vid = VideoStreamPlayer.new()
		vid.stream = load(p)
		vid.expand = true
		vid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vid.show_behind_parent = false
		add_child(vid)
		move_child(vid, 0)
		_fit()
		vid.play()
	if m.snd != null:
		m.snd.set_mood("hero" if k == "end" else ("horror" if k in ["act3", "act4", "act5"] else "title"))
	cv.queue_redraw()

func _fit() -> void:
	if vid == null:
		return
	var vs := cv.get_viewport_rect().size
	var w := vs.x
	var h := w * 288.0 / 704.0
	if h > vs.y:
		h = vs.y
		w = h * 704.0 / 288.0
	vid.position = Vector2((vs.x - w) * 0.5, (vs.y - h) * 0.42)
	vid.size = Vector2(w, h)

func stop() -> void:
	if not on:
		return
	on = false
	seen[cur] = true
	if vid != null:
		vid.queue_free()
		vid = null
	if cur == "end":
		m.say("鐘の音は、地の底までは届いていない。次の難易度で、もっと深い夜が待っている", 7.0, "story")
	if m.snd != null and m.title_open:
		m.snd.set_mood("title")
	visible = book
	if not m.title_open:
		m.save_game()
		if cur == "op":
			m.say("村長エルダに話しかけると、この地のことを教えてくれる", 6.0, "story")
			on_floor()

func open_book() -> void:
	book = true
	visible = true
	sel = "op"
	cv.queue_redraw()

func close_book() -> void:
	book = false
	visible = on

func skip_r() -> Rect2:
	var vs := cv.get_viewport_rect().size
	return Rect2(vs.x - 178.0, 16.0, 160.0, 48.0)

func _pan() -> Rect2:
	var vs := cv.get_viewport_rect().size
	var w := minf(1060.0, vs.x - 40.0)
	var h := minf(620.0, vs.y - 40.0)
	return Rect2((vs - Vector2(w, h)) * 0.5, Vector2(w, h))

func _row(i: int) -> Rect2:
	var p := _pan()
	return Rect2(p.position.x + 24.0, p.position.y + 84.0 + float(i) * (p.size.y - 110.0) / 7.0, 320.0, (p.size.y - 110.0) / 7.0 - 8.0)

func _x_r() -> Rect2:
	var p := _pan()
	return Rect2(p.end.x - 58.0, p.position.y + 12.0, 46.0, 46.0)

func _see_r() -> Rect2:
	var p := _pan()
	return Rect2(p.position.x + 372.0, p.end.y - 78.0, 260.0, 54.0)

func _input(ev: InputEvent) -> void:
	if not visible:
		return
	var p := Vector2(-99, -99)
	if ev is InputEventMouseMotion:
		hv = ev.position
		cv.queue_redraw()
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		p = ev.position
	elif ev is InputEventScreenTouch and ev.pressed:
		p = ev.position
	var esc: bool = ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]
	get_viewport().set_input_as_handled()
	if on:
		if p.x > -90.0:
			skip_a = 4.0
		if t > 0.4 and (esc or skip_r().grow(6.0).has_point(p)):
			stop()
		return
	if esc or _x_r().grow(5.0).has_point(p) or (p.x > -90.0 and not _pan().has_point(p)):
		close_book()
		return
	if p.x < -90.0:
		return
	var i := 0
	for k in FILM:
		if _row(i).has_point(p) and has(k):
			sel = k
		i += 1
	if _see_r().has_point(p) and has(sel):
		play(sel, true)
		book = true
	cv.queue_redraw()

func _process(dt: float) -> void:
	if not on:
		return
	t += dt
	_fit()
	if vid != null and vid.is_playing() and vid.stream_position > 0.05:
		t = maxf(t - dt, vid.stream_position) if absf(t - vid.stream_position) < 1.5 else vid.stream_position
	var cs: Array = CUE.get(cur, [])
	while cue < cs.size() and t >= float(cs[cue][0]):
		if m.snd != null:
			m.snd.play(cs[cue][1], 0.0)
		cue += 1
	cv.queue_redraw()
	if t >= float(LEN[cur]) + 0.4:
		stop()

func _draw_cv() -> void:
	var vs := cv.get_viewport_rect().size
	var f := ThemeDB.fallback_font
	if on:
		if vid == null:
			cv.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0))
		else:
			var r := Rect2(vid.position, vid.size).grow(-2.0)
			cv.draw_rect(Rect2(0, 0, vs.x, maxf(0.0, r.position.y)), Color(0, 0, 0))
			cv.draw_rect(Rect2(0, r.end.y, vs.x, maxf(0.0, vs.y - r.end.y)), Color(0, 0, 0))
			cv.draw_rect(Rect2(0, 0, maxf(0.0, r.position.x), vs.y), Color(0, 0, 0))
			cv.draw_rect(Rect2(r.end.x, 0, maxf(0.0, vs.x - r.end.x), vs.y), Color(0, 0, 0))
			for q in 6:       # 上下の縁をなじませる
				var a := 0.5 * (1.0 - float(q) / 6.0)
				cv.draw_rect(Rect2(r.position.x, r.position.y + float(q) * 7.0, r.size.x, 7.0), Color(0, 0, 0, a))
				cv.draw_rect(Rect2(r.position.x, r.end.y - float(q + 1) * 7.0, r.size.x, 7.0), Color(0, 0, 0, a))
		if t < 0.6:
			cv.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 1.0 - t / 0.6))
		var e := float(LEN[cur]) - t
		if e < 0.7:
			cv.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, clampf(1.0 - e / 0.7, 0.0, 1.0)))
		var fs := int(clampf(vs.y * 0.040, 22.0, 40.0))
		for l in FILM[cur][1]:
			if t >= float(l[0]) and t <= float(l[1]):
				var al := clampf(minf((t - float(l[0])) / 0.5, (float(l[1]) - t) / 0.4), 0.0, 1.0)
				var y := vs.y - maxf(34.0, vs.y * 0.075)
				cv.draw_string_outline(f, Vector2(20, y), l[2], HORIZONTAL_ALIGNMENT_CENTER, vs.x - 40.0, fs, 9, Color(0, 0, 0, 0.95 * al))
				cv.draw_string(f, Vector2(20, y), l[2], HORIZONTAL_ALIGNMENT_CENTER, vs.x - 40.0, fs, Color(0.97, 0.93, 0.85, al))
		if t < 3.6:
			var a2 := clampf(minf(t / 0.8, (3.6 - t) / 0.8), 0.0, 1.0)
			cv.draw_string_outline(f, Vector2(36, 56), FILM[cur][0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.9), 8, Color(0, 0, 0, 0.9 * a2))
			cv.draw_string(f, Vector2(36, 56), FILM[cur][0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.9), Color(0.95, 0.78, 0.45, a2))
		var sr := skip_r()
		_btn(sr, "スキップ ▶", 20)
		return
	if not book:
		return
	cv.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.78))
	var p := _pan()
	m.skin.panel(cv, p, Color(0.06, 0.045, 0.04), Color(0.50, 0.38, 0.20))
	cv.draw_string(f, p.position + Vector2(28, 50), "物語", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.95, 0.80, 0.50))
	cv.draw_string(f, p.position + Vector2(120, 48), "弔いの鐘の欠片　%d / 6" % shards(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.85, 0.72, 0.50))
	_btn(_x_r(), "×", 28)
	var i := 0
	for k in FILM:
		var r := _row(i)
		var ok := has(k)
		m.skin.plank(cv, r, Color(0.30, 0.20, 0.08) if sel == k and ok else Color(0.10, 0.075, 0.06), Color(0.95, 0.74, 0.38) if sel == k and ok else Color(0.34, 0.26, 0.15), r.has_point(hv))
		cv.draw_string(f, Vector2(r.position.x + 14.0, r.get_center().y + 7.0), FILM[k][0] if ok else "？？？", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20.0, 19, Color(0.96, 0.90, 0.76) if ok else Color(0.42, 0.38, 0.32))
		i += 1
	var tx := p.position + Vector2(372, 108)
	cv.draw_string(f, tx, FILM[sel][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(0.95, 0.78, 0.45))
	cv.draw_multiline_string(f, tx + Vector2(0, 46), SUM[sel], HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 408.0, 21, -1, Color(0.92, 0.87, 0.78), TextServer.BREAK_MANDATORY | TextServer.BREAK_GRAPHEME_BOUND)
	_btn(_see_r(), "この場面をもう一度見る", 19)

func _btn(r: Rect2, tx: String, fs: int) -> void:
	var o := r.has_point(hv)
	m.skin.plank(cv, r, Color(0.30, 0.20, 0.08, 0.92) if o else Color(0.10, 0.07, 0.05, 0.86), Color(0.95, 0.78, 0.42) if o else Color(0.55, 0.42, 0.24), o)
	cv.draw_string(ThemeDB.fallback_font, Vector2(r.position.x, r.get_center().y + float(fs) * 0.36), tx, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(0.97, 0.92, 0.80))
