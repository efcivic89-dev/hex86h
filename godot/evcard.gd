extends RefCounted
## できごとの札：今なにが起きていて、どうすればよいか。終わったら、結果どうなったかをはっきり出す。

const GOOD := 0
const BAD := 1
const INFO := 2
## 名前, どうすればよいか, 現れる敵の名前（頭の文字）, 続く秒数（0=決まっていない）, 良いできごとか
const K := {
	"eye": ["空の眼", "動き続けろ。立ち止まると、にらまれて傷つく", [], 12.0, false],
	"moon": ["血の月", "魔物が次々にわく。月が沈むまで生きのびろ", [], 75.0, false],
	"par": ["提灯の列", "動くな。列が通りすぎるまで、じっとしていろ", ["提灯の亡者"], 13.0, false],
	"crow": ["鴉の群れ", "鴉にまぎれて、魔物が近づいてくる", [], 6.0, false],
	"hh": ["首なし騎士", "地面の赤い線から離れろ", [], 0.0, false],
	"risen": ["よみがえり", "倒した敵が起き上がった。もう一度たおせ", ["甦りし"], 0.0, false],
	"doll": ["人形", "人形が3体、近づいてくる。たおせ", ["人形"], 0.0, false],
	"mirror": ["鏡の中の影", "自分にそっくりな強い影をたおせ", ["鏡の中の影"], 0.0, false],
	"bell": ["弔いの鐘", "鐘が鳴るたび亡者が出る。5回目に死神が来る", ["弔いの亡者", "鐘守の死神"], 11.8, false],
	"hands": ["地面から出る手", "動き続けろ。手につかまると傷つき、足が遅くなる", [], 13.0, false],
	"wall": ["影の壁", "せまってくる黒い壁に入るな。横か後ろへ逃げろ", ["影の残滓"], 11.6, false],
	"eyes": ["闇の瞳", "瞳がすべて開くと、襲ってくる。身がまえろ", ["闇の眼"], 10.0, false],
	"coffin": ["鎖の棺", "近づくと開く。宝か、亡者か、呪いか", ["棺の亡者"], 0.0, false],
	"clock": ["止まった時", "敵が止まっている今がチャンス。12秒後に死神が来る", ["時の死神"], 12.2, false],
	"girl": ["泣く少女", "近づくな。60秒はなれていれば消える", ["少女の怨念"], 60.0, false],
	"goblin": ["宝担ぎの小鬼", "逃げる前にたおせば、宝を落とす", [], 40.0, true],
	"bounty": ["賞金首ゲルド", "強いが、たおせば大きなほうび", [], 0.0, true],
	"spring": ["癒しの泉", "泉のそばに立つと、体力とマナが回復する", [], 25.0, true],
	"met": ["流星", "地面の赤い円から離れろ", [], 10.2, false],
	"rain": ["黄金の雨", "降ってくる金貨を拾え", [], 8.0, true],
	"anc": ["太古の亡霊", "まわりの魔物を、まとめて倒してくれる", [], 5.2, true],
	"wander": ["霧の旅人", "近づくと何かが起きる。良いことが多い", ["霧の亡者"], 50.0, true],
	"stampede": ["魔物の暴走", "群れが走ってくる。むかえうて", ["暴走する魔物"], 0.0, false],
	"dash": ["凝視する影", "遠くから急に走ってくる。先にたおせ", ["凝視する影", "疾走する影"], 0.0, false],
	"behind": ["背後の影", "すぐ後ろにいる。振り向いてたおせ", ["背後の影"], 0.0, false],
	"hunter2": ["追跡者", "とても強い。戦うか、逃げきれ", ["追跡者"], 0.0, false],
	"blackout": ["灯が消えた", "手もとしか見えない。まわりの敵に気をつけろ", [], 7.0, false],
	"train": ["幽霊列車", "ホームで待てば乗れる。線路に入るとひかれる", [], 38.0, true],
	"well": ["井戸の女", "井戸からはい上がってくる。たおせば宝", ["井戸の女"], 0.0, false],
	"statues": ["動く石像", "石像のほうを向いていろ。背を向けると近づく", [], 20.0, false],
	"stalker": ["霧の巨影", "「見られている」と出たら動くな。3回たえれば去る", [], 0.0, false],
	"maw": ["床の大口", "赤い円から出ろ。吸いこまれて、かまれる", [], 0.0, false],
	"tracks": ["血の足跡", "歩き続けて離れろ。追いつかれると、つかまれる", ["足跡のあるじ"], 0.0, false],
	"ritual": ["闇の儀式", "17秒以内に近づいて止めろ。止めないと強敵が出る", ["狂信者", "呼び出されたもの"], 17.0, false],
	"pram": ["乳母車", "近づいてくる。中身は、宝か、魔物か", ["乳母車の中のもの"], 0.0, false],
	"mimic": ["助けを呼ぶ声", "本当に村人だろうか。近づくと正体がわかる", ["村人の皮をかぶったもの"], 26.0, false],
	"prints": ["叩く音", "血の手形が増えていく…", [], 4.9, false],
	"musicbox": ["オルゴール", "鳴り終わると人形が動きだす。今のうちに離れるか、たおせ", ["踊る人形"], 5.0, false],
}
## 上部の豪華な窓でも知らせる、大きなできごと
const BIG := ["moon", "eye", "hunter2", "bounty", "train", "bell"]
const LOC := ["coffin", "girl", "spring", "wander", "well", "ritual", "pram", "mimic", "anc", "train"]
## いきなり始まって、敵だけが残るもの
const FIRED := ["risen", "doll", "mirror", "stampede", "dash", "behind", "hunter2"]

var m
var cards: Array = []       # 進行中 {k, st, ph(1=進行 2=敵が残っている), t, d0..}
var marks := {}             # できごと側から渡す結果 {種類: [良し悪し, 文]}
var place := ""

func _init(main) -> void:
	m = main

func reset() -> void:
	cards.clear()
	marks.clear()

func mark(k: String, v: int, t: String) -> void:
	marks[k] = [v, m.kt(t)]

func live() -> Dictionary:
	var o := {}
	for d in [m.ev3, m.ev4, m.ev5, m.hor.ev]:
		for k in d:
			if K.has(k) and d[k] is Dictionary:
				o[k] = d[k]
	if not m.train.is_empty():
		o["train"] = m.train
	if m.blackout_t > 0.0 and not o.has("musicbox") and m.blackout_t > 3.2:
		o["blackout"] = {"blk": true}
	return o

func _find(k: String) -> Dictionary:
	for c in cards:
		if c["k"] == k:
			return c
	return {}

func _new(k: String, st: Dictionary, ph: int) -> void:
	marks.erase(k)
	cards.append({"k": k, "st": st, "ph": ph, "t": 0.0, "dmg": m.tl_in, "gold": m.gold, "kills": m.kills, "picks": m.picks, "n0": 0, "n": 0, "far": 0.0, "hp": m.php})
	var i: Array = K[k]
	m.talk.sys("%s　― %s" % [i[0], i[1]], "luck" if i[4] else "danger")
	if BIG.has(k):
		m.talk.major(i[0], i[1], "", not i[4], 4.5)

## 敵だけが出るできごとが起きた
func fired(k: String) -> void:
	if K.has(k) and FIRED.has(k) and _find(k).is_empty():
		_new(k, {}, 2)

## すぐ終わるできごとの結果を、そのまま出す
func quick(title: String, v: int, t: String) -> void:
	m.talk.sys("%s　― %s" % [title, t], ["luck", "danger", "danger"][v])

func foes(names: Array) -> int:
	var n := 0
	if names.is_empty():
		return 0
	for i in m.e_name:
		if int(i) < m.e_count and m.e_alive[i] == 1 and m.e_pos[i].distance_to(m.ppos) < 32.0:
			for q in names:
				if String(m.e_name[i]).begins_with(q):
					n += 1
					break
	for sp in m.specials:
		if names.has(String(sp["name"])) and float(sp["hp"]) > 0.0:
			n += 1
	return n

func update(dt: float) -> void:
	var pl := "%d%s%d" % [m.floor_no, m.mode, m.diff]
	if pl != place or m._in_village() or m.php <= 0.0:
		place = pl
		reset()
		return
	var lv := live()
	for k in lv:
		var c := _find(k)
		if c.is_empty():
			_new(k, lv[k], 1)
		elif c["ph"] == 2:
			c["ph"] = 1
			c["st"] = lv[k]
	for i in range(cards.size() - 1, -1, -1):
		var c: Dictionary = cards[i]
		c["t"] = float(c["t"]) + dt
		var names: Array = K[c["k"]][2]
		if c["ph"] == 1:
			if lv.has(c["k"]):
				continue
			c["ph"] = 2
			c["t"] = 0.0
			c["n0"] = 0
		var n := foes(names)
		c["n0"] = maxi(int(c["n0"]), n)
		c["n"] = n
		if n == 0 and float(c["t"]) > 0.35 or float(c["t"]) > 90.0:
			cards.remove_at(i)
			_finish(c)

func _finish(c: Dictionary) -> void:
	var k: String = c["k"]
	var hurt: float = m.tl_in - float(c["dmg"])
	var o := _outcome(k, c["st"], hurt, int(c["n0"]), int(c["n"]))
	if marks.has(k):
		o = marks[k].duplicate()
		marks.erase(k)
		if int(c["n0"]) > 0 and int(c["n"]) == 0:
			o = [GOOD, "%s　→　出てきた敵は、すべて倒した" % o[1]]
	var ls: Array = [o[1]]
	var a: Array = []
	if hurt >= 1.0:
		a.append("この間に受けた傷 %d（体力の%d%%）" % [int(hurt), int(round(hurt / maxf(1.0, m.pmaxhp) * 100.0))])
	elif not bool(K[k][4]):
		a.append("傷なし")
	if m.kills > int(c["kills"]):
		a.append("倒した敵 %d" % (m.kills - int(c["kills"])))
	if m.gold > int(c["gold"]):
		a.append("金貨 +%d" % (m.gold - int(c["gold"])))
	if m.picks > int(c["picks"]):
		a.append("拾った品 %d" % (m.picks - int(c["picks"])))
	if not a.is_empty():
		ls.append("　".join(a))
	m.talk.sys("%s【%s】%s" % [["うまくいった", "やられた", "終わった"][o[0]], K[k][0], "　".join(ls)], ["good", "bad", "end"][o[0]])
	if m.snd != null:
		m.snd.play("eerie" if o[0] == BAD else "pick", -8.0, 1.0)

func _outcome(k: String, st: Dictionary, hurt: float, n0: int, n: int) -> Array:
	var after := ""
	if n0 > 0:
		after = "現れた敵を、すべて倒した" if n == 0 else "敵から逃げきった"
	match k:
		"eye":
			var c := int(st.get("n", 0))
			return [GOOD, "一度もにらまれなかった。眼が宝を落とした"] if c == 0 else [BAD, "立ち止まって、%d回にらまれた" % c]
		"moon": return [GOOD, "赤い月が沈んだ。生きのびた"]
		"par": return [GOOD, "見つからなかった。体力とマナが全回復し、精霊の品をもらった"] if not st.get("moved", false) else [BAD if n > 0 else GOOD, "動いて見つかった　→　" + (after if after != "" else "亡者は去った")]
		"crow": return [INFO, "鴉は飛び去った"]
		"hh": return [BAD, "ひかれて、大きな傷を負った"] if st.get("hit", false) else [GOOD, "騎士の突進をよけた"]
		"hands": return [GOOD, "一度もつかまらなかった"] if hurt < 1.0 else [BAD, "手につかまれて、傷を負った"]
		"wall": return [GOOD, "影の壁をよけきった"] if not st.get("in", false) else [BAD if n > 0 else GOOD, "影の壁にのまれた　→　" + (after if after != "" else "ぬけ出した")]
		"girl": return [GOOD, "近づかなかったので、少女は消えた"] if int(st.get("st", 0)) == 0 else [BAD if n > 0 else GOOD, "振り向いた少女に襲われた　→　" + (after if after != "" else "怨念は去った")]
		"spring": return [INFO, "泉は枯れた"]
		"met": return [GOOD, "流星をすべてよけた"] if hurt < 1.0 else [BAD, "流星に当たって、傷を負った"]
		"rain": return [GOOD, "雨がやんだ。落ちている金貨を拾おう"]
		"anc": return [GOOD, "まわりの魔物が消えた。落とした宝を拾おう"]
		"train": return [BAD, "列車にひかれた"] if st.get("hit", false) else [INFO, "列車は走り去った"]
		"blackout": return [INFO, "灯がもどった"]
		"well": return [GOOD, "井戸の女をたおした。落ちた宝を拾おう"] if st.has("sp") and float(st["sp"]["hp"]) <= 0.0 else [INFO, "井戸の女は去った"]
		"statues": return [GOOD, "石像はくずれて砂になった。宝を拾おう"]
		"stalker": return [GOOD, "巨影は去った。残した宝を拾おう"] if int(st.get("n", 0)) >= 3 else [BAD, "動いたので、襲われた"]
		"maw": return [GOOD, "かまれずに、よけきった"] if hurt < 1.0 else [BAD, "床の大口に、かまれた"]
		"tracks": return [GOOD, "足跡のあるじを倒した"] if n0 > 0 and n == 0 else [BAD, "追いつかれて、足をつかまれた"]
		"prints": return [INFO, "おどろかされただけ。害はなかった"]
		"wander": return [INFO, "旅人は去った"]
		"goblin", "bounty": return [INFO, "逃げられた"]
	if after != "":
		return [GOOD if n == 0 else INFO, after]
	return [INFO, "何も起きなかった"]

# ================================================= 画面に出す
func _dir(p: Vector2) -> String:
	var v: Vector2 = m.iso(p) - m.iso(m.ppos)
	return ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"][int(round(fposmod(v.angle(), TAU) / (TAU / 8.0))) % 8]

## 進行中のできごと（チャットの窓の上に、消えずに出しておく）
func pins() -> Array:
	var out: Array = []
	for c in cards:
		if out.size() >= 2:
			break
		if c["k"] == "coffin" and Vector2(c["st"].get("p", m.ppos)).distance_to(m.ppos) > 14.0:
			continue      # 通りすぎた棺は出さない
		var inf: Array = K[c["k"]]
		var tm: float = inf[3]
		var how: String = inf[1]
		if c["ph"] == 2:
			if int(c["n0"]) == 0:
				continue
			how = "敵が現れた。たおせ　残り %d体" % int(c["n"]) if inf[2].size() > 0 and not FIRED.has(c["k"]) else how + "　残り %d" % int(c["n"])
			tm = 0.0
		var ttl: String = inf[0]
		if c["ph"] == 1 and LOC.has(c["k"]):
			var st: Dictionary = c["st"]
			var p = st.get("p", st.get("st", null))
			if p is Vector2:
				ttl += "　%s %dm" % [_dir(p), int(round(p.distance_to(m.ppos)))]
		var k := -1.0
		if tm > 0.0 and c["ph"] == 1:
			ttl += "　あと%d秒" % maxi(0, int(ceil(tm - float(c["t"]))))
			k = clampf(1.0 - float(c["t"]) / tm, 0.0, 1.0)
		if c["k"] == "eye" and c["ph"] == 1:
			k = clampf(float(c["st"].get("still", 0.0)) / 1.4, 0.0, 1.0)      # にらまれ具合
			ttl += "　（線が満ちると傷つく）"
		out.append({"t": ttl, "how": how, "good": inf[4], "k": k})
	return out
