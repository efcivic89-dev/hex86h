extends Node
## みんなで遊ぶ（ロビー・部屋・同期）。Firebase Realtime Database を REST とイベント配信だけで使う。
## 部屋を作った人（ホスト）の世界に、ほかの人が入る。敵を動かすのはホストだけで、参加者は写しを見る。
## 部屋の形はブラウザ版と同じ（lobby/部屋, rooms/部屋/{meta,members,requests,chat,pl,dmg,ms,dd}）。
const TAG := "【G3】"          # ブラウザ版の部屋と混ざらないための印（通信の形を変えたら数字を上げる）
const TAGU := "【U3】"         # 裏の冒険どうし
const STALE := 75.0            # これ以上知らせがない部屋は、一覧に出さない
const LOST := 25.0             # これ以上知らせがない人は、いなくなったとみなす
const EB := 9999               # 主の番号
const HL := -101               # 傷ではなく、味方の回復
const BF := -102               # 味方への強化

## つなぎっぱなしで順番に送る口（毎回つなぎ直すと遅くて重いため）
class Pipe:
	var c := HTTPClient.new()
	var host := ""
	var port := 443
	var tls := true
	var q: Array = []          # [method, path, body, cb]
	var cur = null
	var sent := false
	var buf := PackedByteArray()
	var wait := 0.0
	var fails := 0
	var age := 0.0
	func idle() -> bool:
		return cur == null and q.is_empty()
	func add(method: int, path: String, body: String = "", cb = null) -> void:
		q.append([method, path, body, cb])
	func close() -> void:
		c.close()
		q.clear()
		cur = null
	func _fail() -> void:
		c.close()
		c = HTTPClient.new()
		wait = minf(5.0, 0.4 * pow(2.0, float(fails)))
		fails += 1
		if cur != null:
			var k = cur
			cur = null
			if fails <= 3:
				q.push_front(k)
			elif k[3] != null:
				k[3].call(-1, null)
		sent = false
	func poll(dt: float) -> void:
		wait -= dt
		age += dt
		c.poll()
		match c.get_status():
			HTTPClient.STATUS_DISCONNECTED:
				if cur != null:
					_fail()
				elif not q.is_empty() and wait <= 0.0:
					age = 0.0
					if c.connect_to_host(host, port, TLSOptions.client() if tls else null) != OK:
						_fail()
			HTTPClient.STATUS_CONNECTED:
				if cur != null and sent:
					_done()
				if cur == null and not q.is_empty():
					cur = q.pop_front()
					buf.clear()
					age = 0.0
					sent = c.request(cur[0], cur[1], ["Content-Type: application/json", "Connection: keep-alive"], cur[2]) == OK
					if not sent:
						_fail()
			HTTPClient.STATUS_BODY:
				for n in 32:
					if c.get_status() != HTTPClient.STATUS_BODY:
						break
					var b := c.read_response_body_chunk()
					if b.is_empty():
						break
					buf.append_array(b)
					age = 0.0
				if c.get_status() == HTTPClient.STATUS_CONNECTED:
					_done()
				elif age > 12.0:
					_fail()
			HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING:
				if age > 12.0:
					_fail()
			_:
				_fail()
	func _done() -> void:
		var k = cur
		var code := c.get_response_code()
		cur = null
		sent = false
		fails = 0
		if k[3] != null:
			var t := buf.get_string_from_utf8()
			k[3].call(code, JSON.parse_string(t) if t != "" else null)

## 部屋の変化を受け取り続ける口
class Stream:
	var c := HTTPClient.new()
	var host := ""
	var port := 443
	var tls := true
	var path := ""             # トークンは毎回あとから付ける
	var auth: Callable
	var on: Callable
	var buf := PackedByteArray()
	var asked := false
	var quiet := 0.0
	var wait := 0.0
	var fails := 0
	var need_token := false
	var h2 := ""               # 案内された別の窓口
	var p2 := ""
	func close() -> void:
		c.close()
	func _again(w: float) -> void:
		c.close()
		c = HTTPClient.new()
		asked = false
		buf.clear()
		quiet = 0.0
		wait = w
		h2 = ""
		p2 = ""
	func poll(dt: float) -> void:
		wait -= dt
		quiet += dt
		if need_token:
			return
		c.poll()
		match c.get_status():
			HTTPClient.STATUS_DISCONNECTED:
				if asked:
					_again(0.5)
				elif wait <= 0.0:
					quiet = 0.0
					c.connect_to_host(h2 if h2 != "" else host, port, TLSOptions.client() if tls else null)
			HTTPClient.STATUS_CONNECTED:
				if not asked:
					asked = c.request(HTTPClient.METHOD_GET, p2 if p2 != "" else path + auth.call(), ["Accept: text/event-stream"]) == OK
				elif c.has_response():
					_code()
			HTTPClient.STATUS_BODY:
				if c.get_response_code() != 200:
					_code()
					return
				for n in 64:
					if c.get_status() != HTTPClient.STATUS_BODY:
						break
					var b := c.read_response_body_chunk()
					if b.is_empty():
						break
					buf.append_array(b)
					quiet = 0.0
				_cut()
				if quiet > 50.0:
					_again(0.2)
			HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING:
				if quiet > 15.0:
					h2 = ""
					_again(1.0)
			_:
				fails += 1
				h2 = ""
				_again(minf(6.0, 0.5 * pow(2.0, float(fails))))
	func _code() -> void:
		var k := c.get_response_code()
		if k in [301, 302, 303, 307, 308]:
			var hs := c.get_response_headers_as_dictionary()      # 読めるのは1回だけ
			var loc := String(hs.get("Location", hs.get("location", "")))
			var a := loc.trim_prefix("https://").trim_prefix("http://")
			_again(0.0)
			h2 = a.get_slice("/", 0).get_slice(":", 0)
			p2 = a.substr(a.find("/")) if a.contains("/") else ""
		elif k == 401:
			need_token = true
			_again(0.5)
		else:
			fails += 1
			_again(minf(6.0, 0.5 * pow(2.0, float(fails))))
	func _cut() -> void:
		# 空行までが1つの知らせ
		while true:
			var e := -1
			var from := 0
			while true:
				var p := buf.find(10, from)
				if p < 0 or p + 1 >= buf.size():
					break
				if buf[p + 1] == 10:
					e = p
					break
				from = p + 1
			if e < 0:
				return
			var t := buf.slice(0, e).get_string_from_utf8()
			buf = buf.slice(e + 2)
			fails = 0
			var ev := ""
			var da := ""
			for ln in t.split("\n"):
				if ln.begins_with("event:"):
					ev = ln.substr(6).strip_edges()
				elif ln.begins_with("data:"):
					da += ln.substr(5).strip_edges()
			if ev == "auth_revoked":
				need_token = true
				_again(0.3)
				return
			on.call(ev, JSON.parse_string(da) if da != "" and da != "null" else null)

var main
var cl                         # cloud.gd
var rid := ""
var role := ""                 # "host" / "guest"
var tree := {}                 # 部屋の写し
var live_on := false           # 冒険中
var waiting := false           # 承認待ち
var joined := false
var pn := "冒険者"
var status := ""
var rooms: Array = []          # 一覧
var chat: Array = []
var sp: Pipe                   # 位置・敵の写し
var ep: Pipe                   # 出来事（部屋の操作・攻撃・会話）
var st: Stream
var dirty := false
var rem := {}                  # ほかの人 uid -> 傭兵と同じ形の記録
var rem_uid := ""              # いま、この人の代わりに敵を動かしている
var allow := false             # 参加者の階移動・敵の出現を許す間だけ true
var home := {}                 # 参加者の、自分の世界での階
var t_pl := 0.0
var t_beat := 0.0
var t_list := 0.0
var t_dd := 0.0
var t_full := 0.0
var t_e := 0.0
var kn := 0
var sw0 := 0.0
var fseq := 0
var hitq := {}
var evs: Array = []            # [番号, 時刻, 中身]
var evn := 0
var evl := -1
var sent := {}
var rep := {}
var dyn := {}                  # あとから現れた敵
var dynn := 0
var dds := ""
var delq: Array = []
var msl := ""
var tx := {}                   # 参加者：敵の行き先
var gen := {}
var seen_at := {}              # uid -> 最後に知らせが来た時刻
var pls := {}
var clock := 0.0
var toff := 0.0                # サーバー時計とのずれ
var err_n := 0
var got_ms := false

func _ready() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://net.cfg") == OK:
		pn = String(cf.get_value("n", "name", pn))
	else:
		pn = "冒険者%03d" % (randi() % 1000)

func set_name_(t: String) -> void:
	var s := t.strip_edges().left(16)
	if s != "":
		pn = s
		var cf := ConfigFile.new()
		cf.set_value("n", "name", pn)
		cf.save("user://net.cfg")

func live() -> bool:
	return live_on
func guest() -> bool:
	return live_on and role == "guest"
func hosting() -> bool:
	return live_on and role == "host" and not rem.is_empty()
func tag() -> String:
	return TAGU if main.ura else TAG

func _url() -> Array:
	var u: String = cl.DB
	if OS.is_debug_build() and OS.get_environment("FSDB") != "":
		u = OS.get_environment("FSDB")      # 点検用のにせサーバー
	var tls := u.begins_with("https")
	var a := u.trim_prefix("https://").trim_prefix("http://")
	return [a.get_slice(":", 0), int(a.get_slice(":", 1)) if a.contains(":") else (443 if tls else 80), tls]

func _auth() -> String:
	return "?auth=" + cl.token

func _pipe() -> Pipe:
	var p := Pipe.new()
	var u := _url()
	p.host = u[0]
	p.port = u[1]
	p.tls = u[2]
	return p

func _go(method: int, path: String, data, cb = null) -> void:
	if ep == null:
		ep = _pipe()
	ep.add(method, "/" + path + ".json" + _auth(), JSON.stringify(data) if data != null else ("null" if method == HTTPClient.METHOD_PUT else ""), cb)

func _me() -> Dictionary:
	return {"name": pn, "cls": main.cls, "lvl": main.plvl}

func _now() -> float:
	return Time.get_unix_time_from_system() * 1000.0

func say_status(t: String) -> void:
	status = t
	cl.net_status(t)

# ================================================= ロビー
func refresh_list() -> void:
	t_list = 6.0
	_go(HTTPClient.METHOD_GET, "lobby", null, func(code, d):
		if code == 401:
			await _fresh()
			t_list = 0.5
			return
		if code != 200:
			say_status("部屋の一覧を取得できませんでした（%s）" % ("通信できません" if code <= 0 else str(code)))
			return
		rooms.clear()
		if d is Dictionary:
			var mx := 0.0
			for k in d:
				if d[k] is Dictionary:
					mx = maxf(mx, float(d[k].get("at", 0.0)))
			var now := maxf(_now(), mx)
			for k in d:
				var r = d[k]
				if not (r is Dictionary):
					continue
				if String(r.get("host", "")) == cl.uid and k != rid and String(r.get("name", "")).left(4) in [TAG, TAGU]:
					# 自分が前に作って、落ちたまま残っている部屋を片付ける
					_go(HTTPClient.METHOD_PATCH, "", {"rooms/" + k: null, "lobby/" + k: null})
					continue
				if not String(r.get("name", "")).begins_with(tag()) or now - float(r.get("at", 0.0)) > STALE * 1000.0:
					continue
				r["id"] = k
				rooms.append(r)
			rooms.sort_custom(func(a, b): return float(a.get("at", 0)) > float(b.get("at", 0)))
		if status.begins_with("部屋の一覧を"):
			status = ""
		cl.net_refresh("lobby"))

func create(nm: String, mx: int, approval: bool) -> void:
	if rid != "":
		return
	var id := "g"
	for k in 17:
		id += "abcdefghijklmnopqrstuvwxyz0123456789"[randi() % 36]
	var n2 := tag() + (nm.strip_edges() if nm.strip_edges() != "" else pn + "の世界")
	n2 = n2.left(24)
	var mode := "approval" if approval else "open"
	var ts := {".sv": "timestamp"}
	var meta := {"host": cl.uid, "hostName": pn, "name": n2, "mode": mode, "max": mx, "state": "lobby", "seed": 0, "floor": 1, "diff": 0, "fseq": 0, "monx": 1, "at": ts}
	say_status("部屋を作っています…")
	var fin := func(code, d):
		if code != 200:
			say_status("部屋を作れませんでした（%s）" % _why(code, d))
			return
		_enter(id, "host")
	var send := func(me: Dictionary, cb: Callable):
		_go(HTTPClient.METHOD_PATCH, "", {"rooms/" + id: {"meta": meta, "members": {cl.uid: me}}, "lobby/" + id: {"host": cl.uid, "hostName": pn, "name": n2, "mode": mode, "max": mx, "n": 1, "state": "lobby", "at": ts}}, cb)
	send.call(_me(), func(code, d):
		if code == 401 and await _fresh():
			# ブラウザ版に無い職業が断られたときのために、名前だけ別の職業で試す
			var me2 := _me()
			me2["cls"] = "warrior"
			send.call(me2, fin)
		else:
			fin.call(code, d))

func _why(code: int, d) -> String:
	if code <= 0:
		return "通信できません"
	if d is Dictionary and str(d.get("error", "")).to_lower().contains("permission"):
		return "サーバーの規則で断られました"
	return str(code)

func join(r: Dictionary) -> void:
	if rid != "":
		return
	var id := String(r["id"])
	var ask: bool = String(r.get("mode", "open")) != "open"
	say_status("参加を申し込んでいます…" if ask else "入っています…")
	var send := func(me: Dictionary, cb: Callable):
		if ask:
			me["at"] = {".sv": "timestamp"}
		_go(HTTPClient.METHOD_PUT, "rooms/%s/%s/%s" % [id, "requests" if ask else "members", cl.uid], me, cb)
	var fin := func(code, d):
		if code != 200:
			say_status("入れませんでした（満員か、部屋が閉じられたようです：%s）" % _why(code, d))
			t_list = 0.0
			return
		waiting = ask
		_enter(id, "guest")
	send.call(_me(), func(code, d):
		if code == 401 and await _fresh():
			var me2 := _me()
			me2["cls"] = "warrior"
			send.call(me2, fin)
		else:
			fin.call(code, d))

func _enter(id: String, ro: String) -> void:
	rid = id
	role = ro
	joined = ro == "host"
	tree = {}
	chat = []
	rem = {}
	pls = {}
	seen_at = {}
	delq = []
	t_beat = 20.0
	status = ""
	sp = _pipe()
	st = Stream.new()
	var u := _url()
	st.host = u[0]
	st.port = u[1]
	st.tls = u[2]
	st.path = "/rooms/%s.json" % rid
	st.auth = _auth
	st.on = _on_ev
	cl.net_refresh("*room")

## 届いた知らせを、部屋の写しに書き込む
func _on_ev(ev: String, d) -> void:
	if not (d is Dictionary) or not (ev in ["put", "patch"]):
		return
	var p := String(d.get("path", "/")).trim_prefix("/")
	if ev == "put":
		_put(p, d.get("data"))
	elif d.get("data") is Dictionary:
		for k in d["data"]:
			_put((p + "/" if p != "" else "") + String(k), d["data"][k])
	dirty = true

func _put(p: String, v) -> void:
	if p == "":
		tree = v if v is Dictionary else {}
		return
	var ks := p.split("/", false)
	var n: Dictionary = tree
	for i in ks.size() - 1:
		if not (n.get(ks[i]) is Dictionary):
			if v == null:
				return
			n[ks[i]] = {}
		n = n[ks[i]]
	if v == null:
		n.erase(ks[ks.size() - 1])
	else:
		n[ks[ks.size() - 1]] = v

func members() -> Dictionary:
	return tree["members"] if tree.get("members") is Dictionary else {}
func meta() -> Dictionary:
	return tree["meta"] if tree.get("meta") is Dictionary else {}
func requests() -> Dictionary:
	return tree["requests"] if tree.get("requests") is Dictionary else {}

var near_ng := false           # 「一般」の印を、サーバーの規則が受け付けない
func say(t: String, near: bool = false) -> void:
	var s := t.strip_edges().left(100)
	if s != "" and rid != "" and joined:
		var d := {"n": pn, "t": s, "u": cl.uid}
		if near:
			if near_ng:
				main.talk.sys("一般は、サーバーの設定がまだなので使えません。PTで話せます", "warn")
				return
			d["c"] = "g"
		_go(HTTPClient.METHOD_POST, "rooms/%s/chat" % rid, d, func(code, _x):
			if code != 200:
				if near and code in [401, 403]:
					near_ng = true
				main.talk.sys("一般は、サーバーの設定がまだなので使えません。PTで話せます" if near and near_ng else "送れませんでした。通信を確かめてください", "warn"))

func accept(u: String, ok: bool) -> void:
	var r = requests().get(u)
	if not (r is Dictionary):
		return
	var o := {"requests/" + u: null}
	if ok and members().size() < int(meta().get("max", 4)):
		o["members/" + u] = {"name": r.get("name", ""), "cls": r.get("cls", "warrior"), "lvl": r.get("lvl", 1)}
	_go(HTTPClient.METHOD_PATCH, "rooms/" + rid, o)

func kick(u: String) -> void:
	_go(HTTPClient.METHOD_PATCH, "rooms/" + rid, {"members/" + u: null, "pl/" + u: null})

## 部屋を出る。ホストなら部屋を閉じる
func leave(why: String = "") -> void:
	if rid == "":
		return
	var id := rid
	if role == "host":
		_go(HTTPClient.METHOD_PATCH, "", {"rooms/" + id: null, "lobby/" + id: null})
	elif why == "":
		_go(HTTPClient.METHOD_PATCH, "rooms/" + id, {"members/" + cl.uid: null, "pl/" + cl.uid: null, "requests/" + cl.uid: null})
	var was_guest := guest()
	rid = ""
	role = ""
	joined = false
	waiting = false
	live_on = false
	if st != null:
		st.close()
		st = null
	if sp != null:
		sp.close()
		sp = null
	_drop_all()
	if was_guest:
		main.mode = ""
		main.diff = int(home.get("diff", 0))
		main.ret_floor = int(home.get("floor", 1))
		main.enter_floor(int(home.get("floor", 1)))
	home = {}
	status = why
	if why != "" and not main.title_open:
		main.msg_text = why
		main.msg_t = 5.0
	cl.net_refresh("*lobby")

func _drop_all() -> void:
	for k in range(main.mact.size() - 1, -1, -1):
		if main.mact[k].has("remote"):
			main.mact.remove_at(k)
	rem.clear()
	if main.nv != null:
		main.nv.drop_all()
	tx.clear()
	hitq.clear()
	healq.clear()
	bufq.clear()
	evs.clear()
	sent.clear()
	rep.clear()

# ================================================= 冒険のはじまり
func start() -> void:
	if role != "host" or live_on:
		return
	if not _hero_ready():
		return
	_begin()
	fseq = 1
	_go(HTTPClient.METHOD_PATCH, "rooms/%s/meta" % rid, {"state": "playing", "seed": 1 + randi() % 2000000000, "floor": main.floor_no, "diff": main.diff, "fseq": fseq}, func(code, d):
		if code != 200:
			main.msg_text = "はじめる知らせを送れませんでした（%s）" % _why(code, d)
			main.msg_t = 4.0)
	_go(HTTPClient.METHOD_PATCH, "lobby/" + rid, {"state": "playing"})
	main.msg_text = "みんなで冒険をはじめた（あなたがホスト）"
	main.msg_t = 4.0

func _hero_ready() -> bool:
	if main.title_open:
		if (main.title_ur if main.ura else main.title_sv).is_empty():
			say_status("先に「新しい冒険をはじめる」で主人公を作ってください")
			return false
		main.title_go(main.ura)
	return true

func _begin() -> void:
	live_on = true
	evn = 0
	evl = -1
	evs = []
	sent = {}
	rep = {}
	dyn = {}
	dds = ""
	msl = ""
	hitq = {}
	got_ms = false
	t_full = 0.0
	main.pause_open = false
	main.menu_open = false
	cl.close_ui()

func _guest_begin() -> void:
	if live_on or not _hero_ready():
		return
	home = {"floor": main.floor_no if main.mode == "" else main.ret_floor, "diff": main.diff}
	main.save_game()
	_begin()
	main._merc_spawn_all()
	main.msg_text = "ホストの世界につながっています…"
	main.msg_t = 6.0

# ================================================= 毎フレーム
func _process(dt: float) -> void:
	dt = minf(dt, 0.25)
	clock += dt
	if ep != null:
		ep.poll(dt)
	if cl == null or not cl.logged_in():
		if rid != "":
			leave("ログアウトしたので、部屋を出ました")
		return
	if rid == "":
		if cl.is_open() and cl.page == "lobby":
			t_list -= dt
			if t_list <= 0.0:
				refresh_list()
		return
	if sp != null:
		sp.poll(dt)
	if st != null:
		if st.need_token and not cl.busy:
			_retoken()
		st.poll(dt)
	if rid == "":
		return
	if dirty:
		dirty = false
		_react()
		if rid == "":
			return
	t_beat -= dt
	if role == "host" and t_beat <= 0.0:
		t_beat = 20.0
		_go(HTTPClient.METHOD_PATCH, "lobby/" + rid, {"n": maxi(1, members().size()), "at": {".sv": "timestamp"}})
	if live_on and main.title_open:
		leave()
	elif live_on:
		_tick(dt)

## 鍵の取り直し。規則で断られたときも同じ番号が返るので、1分に1回までにする
var rf_at := -999.0
func _fresh() -> bool:
	if clock - rf_at < 60.0:
		return true
	rf_at = clock
	return await cl._refresh()

var ret := false
func _retoken() -> void:
	if ret:
		return
	ret = true
	var ok: bool = await _fresh()
	ret = false
	if st != null:
		st.need_token = false
		if not ok:
			st.wait = 3.0

var last_sig := ""
func _react() -> void:
	var mt := meta()
	if mt.is_empty():
		if not tree.is_empty() or got_ms or joined:
			leave("ホストが部屋を閉じました" if role == "guest" else "部屋が閉じられました")
		return
	var mb := members()
	if role == "guest":
		if mb.has(cl.uid):
			joined = true
			waiting = false
		elif joined and not mb.is_empty():
			leave("ホストの操作で、部屋を出ました")
			return
		elif waiting and not requests().has(cl.uid):
			leave("参加は許可されませんでした")
			return
		if joined and String(mt.get("state", "")) == "playing" and not live_on:
			_guest_begin()
	# 会話
	var ch: Dictionary = tree["chat"] if tree.get("chat") is Dictionary else {}
	var ks := ch.keys()
	ks.sort()
	if ks.size() > chat.size():
		for k in range(chat.size(), ks.size()):
			var c = ch[ks[k]]
			chat.append(c if c is Dictionary else {})
			if c is Dictionary and main.talk != null:
				main.talk.room_msg(c)
		cl.net_refresh("room")
	# 位置
	var pl: Dictionary = tree["pl"] if tree.get("pl") is Dictionary else {}
	for u in pl:
		if u != cl.uid and pl[u] is Dictionary:
			var sig := str(pl[u])
			if pls.get(u, "") != sig:
				pls[u] = sig
				seen_at[u] = clock
			if live_on and mb.has(u):
				_pl(u, pl[u])
	for u in rem.keys():
		if not String(u).begins_with("#") and (not pl.has(u) or not mb.has(u)):
			_gone(u)
	if live_on and role == "host" and tree.get("dmg") is Dictionary:
		for k in tree["dmg"]:
			_dmg(tree["dmg"][k])
			delq.append("dmg/" + String(k))
		tree.erase("dmg")
	if live_on and role == "guest":
		if tree.get("dd") is String and tree["dd"] != dds:
			dds = tree["dd"]
			_apply_dd()
		if tree.get("ms") is String and tree["ms"] != msl:
			msl = tree["ms"]
			seen_at[String(mt.get("host", ""))] = clock
			var s = JSON.parse_string(msl)
			if s is Dictionary:
				_snap(s)
	var sg := "%s|%s|%s|%s" % [mb, requests(), mt.get("state", ""), joined]
	if sg != last_sig:
		last_sig = sg
		if role == "host":
			t_beat = minf(t_beat, 0.5)
		cl.net_refresh("room")

func _gone(u: String) -> void:
	var r: Dictionary = rem[u]
	if not u.begins_with("#"):
		main.msg_text = "%s は去っていった" % r["name"]
		main.msg_t = 3.0
	main.mact.erase(r)
	rem.erase(u)
	main.nv.drop(u)

const PLC := [Color(0.55, 0.85, 1.0), Color(1.0, 0.75, 0.5), Color(0.75, 1.0, 0.6), Color(1.0, 0.65, 0.9)]
func _mk(u: String, c: String, p: Vector2) -> Dictionary:
	if not main.Heroes.CLASSES.has(c):
		c = "warrior"
	var a: Dictionary = main._merc_make(c, 0)
	a["remote"] = u
	a["p"] = p
	a["tp"] = p
	a["k"] = -1
	a["vil"] = false
	return a

func _pl(u: String, v: Dictionary) -> void:
	var c := String(v.get("c", "warrior"))
	var ex = JSON.parse_string(String(v.get("e", ""))) if v.has("e") else null
	if ex is Dictionary and ex.has("c"):
		c = String(ex["c"])
	var p := Vector2(float(v.get("x", 0.0)), float(v.get("y", 0.0)))
	var here: bool = int(v.get("fl", 0)) == main.floor_no
	if rem.has(u) and rem[u]["cls"] != c:
		_gone_quiet(u)
	if not rem.has(u):
		if not here:
			return
		rem[u] = _mk(u, c, p)
		main.msg_text = "%s がやって来た" % v.get("n", "仲間")
		main.msg_t = 3.0
	var a: Dictionary = rem[u]
	a["name"] = String(v.get("n", "仲間"))
	a["lv"] = int(v.get("l", 1))
	a["tp"] = p
	a["face"] = main.face_of(main.ppos, Vector2.from_angle(float(v.get("f", 0.0))))      # 視点が違う人どうしでも合うよう、世界の角度でやりとりする
	a["hp"] = float(v.get("h", 1))
	a["max"] = maxf(1.0, float(v.get("mh", 1)))
	a["dead"] = not here or int(v.get("d", 0)) == 1
	a["rev"] = 1.0e9
	a["go"] = int(v.get("m", 0)) == 1
	a["vil"] = Rect2(main.vrect).grow(-1.0).has_point(p)
	if Vector2(a["p"]).distance_to(p) > 5.0:
		a["p"] = p
	_swing(a, int(v.get("k", 0)))

func _gone_quiet(u: String) -> void:
	main.mact.erase(rem[u])
	rem.erase(u)
	main.nv.drop(u)

func _swing(a: Dictionary, k: int) -> void:
	if int(a["k"]) >= 0 and k != int(a["k"]) and not a["dead"]:
		a["sw"] = 0.25
		if Vector2(a["p"]).distance_to(main.ppos) < 16.0:
			var ct: Array = main.MERC_CT[a["cls"]]
			if float(ct[3]) <= 0.0:
				main.slash(a["p"], main.inv_ang(float(a["face"])), 2.0, 1.9, ct[4], "sword", 0)
			else:
				main.add_ring(a["p"], 0.8, 0.25, ct[4])
	a["k"] = k

# ================================================= 送る
func _tick(dt: float) -> void:
	# 見た目：なめらかに動かす
	for u in rem:
		var a: Dictionary = rem[u]
		if not main.mact.has(a):
			main.mact.append(a)
		var d: Vector2 = Vector2(a["tp"]) - Vector2(a["p"])
		a["p"] = Vector2(a["p"]) + d * minf(1.0, dt * 9.0)
		a["mv"] = 1 if d.length() > 0.06 or a.get("go", false) else 0
		a["sw"] = maxf(0.0, float(a["sw"]) - dt)
		a["hit"] = maxf(0.0, float(a["hit"]) - dt)
		if not String(u).begins_with("#") and clock - float(seen_at.get(u, clock)) > LOST and role == "host":
			kick(u)
			seen_at[u] = clock
	if role == "guest" and clock - float(seen_at.get(String(meta().get("host", "")), clock)) > LOST:
		leave("ホストとの通信が切れました。自分の世界に戻ります")
		return
	if role == "guest":
		_glide(dt)
	if main.swing_t > sw0 + 0.05:
		kn += 1
	sw0 = main.swing_t
	t_pl -= dt
	if t_pl > 0.0 or sp == null or not sp.idle():
		return
	t_pl = 0.2 if role == "host" else 0.15
	var o := {}
	var b := "pl/%s/" % cl.uid
	o[b + "x"] = snappedf(main.ppos.x, 0.01)
	o[b + "y"] = snappedf(main.ppos.y, 0.01)
	o[b + "f"] = snappedf(main.inv_ang(main.face), 0.01)
	o[b + "m"] = 1 if main.moving else 0
	o[b + "h"] = int(round(main.php))
	o[b + "mh"] = int(main.pmaxhp)
	o[b + "fl"] = main.floor_no
	o[b + "d"] = 0
	o[b + "l"] = main.plvl
	o[b + "c"] = main.cls if err_n == 0 else "warrior"
	o[b + "n"] = pn
	o[b + "k"] = kn % 100000
	o[b + "sk"] = "m"
	o[b + "sc"] = "255,240,200"
	t_e -= 0.2
	if t_e <= 0.0:
		t_e = 3.0
		o[b + "e"] = JSON.stringify({"c": main.cls})
	if role == "host":
		o["ms"] = _mk_snap()
		t_dd -= 0.2
		if t_dd <= 0.0:
			t_dd = 3.0
			var s := PackedStringArray()
			for i in main.e_count:
				if main.e_alive[i] == 0:
					s.append(str(i))
			var t := "%d:" % fseq + ",".join(s)
			if t != dds:
				dds = t
				o["dd"] = t
		for k in delq:
			o[k] = null
		delq.clear()
	elif not hitq.is_empty() or not healq.is_empty() or not bufq.is_empty():
		var h: Array = []
		for u in healq:
			h.append([HL, int(round(healq[u][0])), u, int(round(healq[u][1] * 1000.0))])
		healq.clear()
		for q in bufq:
			h.append([BF, q[2], "%s|%s" % [q[0], q[1]], 0])
		bufq.clear()
		for k in hitq:
			var q: Array = hitq[k]
			h.append([q[0], maxi(1, int(round(minf(q[1], 2.0e9)))), q[2], 0])
		hitq.clear()
		_go(HTTPClient.METHOD_POST, "rooms/%s/dmg" % rid, {"u": cl.uid, "h": h})
	sp.add(HTTPClient.METHOD_PATCH, "/rooms/%s.json%s&print=silent" % [rid, _auth()], JSON.stringify(o), func(code, _d):
		if code == 401:
			err_n += 1
			await _fresh()
			if err_n == 4:
				main.msg_text = "同期がサーバーの規則で断られています"
				main.msg_t = 6.0
		elif code > 0 and err_n > 1:
			err_n = 1)

## ホスト：近くの敵のようすを1つの文字列にまとめる（変わったものだけ。2秒ごとに全部）
func _mk_snap() -> String:
	t_full -= 0.2
	var full := t_full <= 0.0
	if full:
		t_full = 2.0
	var pts: Array = [main.ppos]
	for u in rem:
		if not rem[u]["dead"]:
			pts.append(rem[u]["tp"])
	var a: Array = []
	var s: Array = []
	for i in main.e_count:
		var al: bool = main.e_alive[i] == 1
		if not al and not sent.has(i):
			continue
		var p: Vector2 = main.e_pos[i]
		var near := false
		for q in pts:
			if absf(p.x - q.x) < 24.0 and absf(p.y - q.y) < 24.0:
				near = true
				break
		if not near:
			continue
		var fl: int = (0 if al else 1) | (2 if main.e_mv[i] == 2 else 0)
		var r := [i, int(p.x * 20.0), int(p.y * 20.0), int(ceil(main.e_hp[i])) if al else 0, fl, int(main.e_face[i] * 10.0)]
		var old = sent.get(i)
		if old == null or old != r:
			sent[i] = r
			rep[i] = 2 if al else 5
		if int(rep.get(i, 0)) > 0 or (full and al):
			rep[i] = int(rep.get(i, 0)) - 1
			a.append(r)
			if not al and int(rep[i]) <= 0:
				sent.erase(i)
				rep.erase(i)
		if al and dyn.has(i) and (full or int(dyn[i][1]) > 0):
			dyn[i][1] = int(dyn[i][1]) - 1
			s.append([i, dyn[i][0], main.mon_types[main.e_type[i]], int(main.e_max[i]), main.e_el[i], main.e_mod[i], String(main.e_name.get(i, ""))])
		if a.size() >= 130:
			break
	while not evs.is_empty() and clock - float(evs[0][1]) > 2.5:
		evs.remove_at(0)
	var ev: Array = []
	for e in evs:
		ev.append([e[0]] + e[2])
	var o := {"q": fseq, "fl": main.floor_no, "df": main.diff, "md": main.mode, "a": a, "s": s, "ev": ev, "t": int(clock * 10.0)}
	if not main.boss.is_empty():
		var bp: Vector2 = main.boss["p"]
		o["b"] = [int(bp.x * 20.0), int(bp.y * 20.0), int(ceil(maxf(0.0, main.boss["hp"]))), 1 if main.boss["alive"] else 0, 1 if float(main.boss["tele"]) > 0.0 else 0]
	var me: Array = []
	for m in main.mact:
		if not m.has("remote") and not m["dead"]:
			me.append([m["cls"], m["name"], m["lv"], int(m["p"].x * 20.0), int(m["p"].y * 20.0), int(100.0 * float(m["hp"]) / maxf(1.0, float(m["max"]))), int(main.inv_ang(float(m["face"])) * 10.0), 1 if float(m["sw"]) > 0.0 else 0])
	if not me.is_empty():
		o["me"] = me
	return JSON.stringify(o)

func _ev(x: Array) -> void:
	evn += 1
	evs.append([evn, clock, x])
	if evs.size() > 60:
		evs.remove_at(0)

## ホスト側で起きたことを、参加者へ伝える控え
func ev_hit(u: String, ty: int, d: float, el: String) -> void:
	_ev(["h", u, main.mon_types[ty] if ty >= 0 and ty < main.mon_types.size() else "", snappedf(d, 0.1), el])
func ev_ring(c: Vector2, r: float, dur: float, col: Color) -> void:
	if evs.size() < 40:
		_ev(["r", snappedf(c.x, 0.1), snappedf(c.y, 0.1), snappedf(r, 0.1), snappedf(dur, 0.1), col.to_html(false)])
func ev_shot(e: Dictionary) -> void:
	_ev(["p", snappedf(e["p"].x, 0.1), snappedf(e["p"].y, 0.1), snappedf(e["v"].x, 0.1), snappedf(e["v"].y, 0.1), e["life"], snappedf(e["dmg"], 0.1), main.mon_types[int(e["t"])] if int(e["t"]) < main.mon_types.size() else "", e["el"], e.get("fx", "")])
func ev_maoe(e: Dictionary) -> void:
	_ev(["m", snappedf(e["p"].x, 0.1), snappedf(e["p"].y, 0.1), snappedf(e["t"], 0.01), snappedf(e["r"], 0.1), snappedf((e["lo"] + e["hi"]) * 0.5, 0.1), e["el"], 1 if e["pois"] else 0])

## ホスト：弾と予告の輪の新しいものを拾って伝える（毎フレーム、敵が動いたあとに呼ぶ）
func scan() -> void:
	if role != "host" or not live_on:
		return
	for e in main.eprojs:
		if not e.has("nt"):
			e["nt"] = true
			ev_shot(e)
	for e in main.maoes:
		if not e.has("nt"):
			e["nt"] = true
			ev_maoe(e)

func on_spawn(i: int) -> void:
	if role == "host":
		dynn += 1
		dyn[i] = [dynn, 3]
		sent.erase(i)

func on_floor() -> void:
	if not live_on:
		return
	tx.clear()
	gen.clear()
	hitq.clear()
	sent.clear()
	rep.clear()
	evs.clear()
	dyn.clear()
	dds = ""
	for u in rem.keys():
		if String(u).begins_with("#"):
			_gone_quiet(u)
	if role == "host":
		fseq += 1
		t_full = 0.0
		t_dd = 0.0
		for u in rem:
			rem[u]["dead"] = true
		_go(HTTPClient.METHOD_PATCH, "rooms/%s/meta" % rid, {"floor": main.floor_no, "diff": main.diff, "fseq": fseq})

func _dmg(v) -> void:
	if not (v is Dictionary) or not (v.get("h") is Array):
		return
	for h in v["h"]:
		if not (h is Array) or h.size() < 2:
			continue
		var i := int(h[0])
		if i == BF:
			var bq := String(h[2]).split("|") if h.size() >= 3 else PackedStringArray()
			if bq.size() == 2:
				_bless_to(bq[0], bq[1], int(h[1]))
			continue
		if i == HL:
			if h.size() >= 4:
				_mend_to(String(h[2]), clampf(float(h[1]), 0.0, 1.0e6), clampf(float(h[3]) / 1000.0, 0.0, 1.0))
			continue
		var d := maxf(1.0, float(h[1])) / maxf(0.01, main.dmg_mult)
		if i == EB:
			main.boss_hurt(d)
		elif i >= 0 and i < main.e_count and main.e_alive[i] == 1:
			main.hurt(i, d)

## 仲間 u を治す。ホストは直接知らせ、参加者はホストに頼む
var healq := {}
func mend(u: String, n: float, k: float) -> void:
	if not live_on:
		return
	if role == "host":
		_mend_to(u, n, k)
		return
	if not healq.has(u):
		healq[u] = [0.0, 0.0]
	healq[u][0] += n
	healq[u][1] = minf(1.0, healq[u][1] + k)

## 仲間 u に強化 id をかける
var bufq: Array = []
func bless(u: String, id: String, l: int) -> void:
	if not live_on:
		return
	if role == "host":
		_bless_to(u, id, l)
	else:
		bufq.append([u, id, l])

func _bless_to(u: String, id: String, l: int) -> void:
	if not main.aid.SHARE.has(id) and not main.g5.D.has(id):
		return
	l = clampi(l, 1, 30)
	if u == cl.uid and main.g5.D.has(id):
		main.g5.watch(id, l)      # 仲間が神を呼んだ：こちらの画面にも現れる
	elif u == cl.uid:
		main.aid.recv_buff(id, l)
	elif u.begins_with("#"):
		var q := int(u.substr(1))
		for a in main.mact:
			if not a.has("remote") and not a["dead"]:
				if q == 0:
					main.aid.put(a, id, l)
					return
				q -= 1
	elif rem.has(u):
		_ev(["g", u, id, l])

func _mend_to(u: String, n: float, k: float) -> void:
	if u == cl.uid:
		main.aid.recv(n, k)
	elif u.begins_with("#"):           # ホストの傭兵。番号は、_mk_snap で並べた順
		var q := int(u.substr(1))
		for a in main.mact:
			if not a.has("remote") and not a["dead"]:
				if q == 0:
					main.aid.give(a, n, k)
					return
				q -= 1
	elif rem.has(u):
		_ev(["l", u, snappedf(n, 0.1), snappedf(k, 0.001)])

## 参加者：与えた傷をためておき、まとめてホストへ送る
func hit(i: int, d: float, el: String = "phys") -> void:
	var k := "%d|%s" % [i, el]
	if not hitq.has(k):
		hitq[k] = [i, 0.0, el]
	hitq[k][1] += d

# ================================================= 参加者：写しを当てはめる
func _snap(s: Dictionary) -> void:
	var q := int(s.get("q", 0))
	var fl := int(s.get("fl", 1))
	var df := int(s.get("df", 0))
	var md := String(s.get("md", ""))
	if not got_ms or q != fseq or fl != main.floor_no or df != main.diff or md != main.mode:
		got_ms = true
		fseq = q
		evl = -1
		main.diff = df
		main.mode = md
		allow = true
		main.enter_floor(fl)
		allow = false
		main.eprojs.clear()
		if tree.get("dd") is String:
			dds = tree["dd"]
			_apply_dd()
		# ホストのそばへ
		var hp = tree.get("pl", {}).get(String(meta().get("host", "")), null)
		if hp is Dictionary:
			var at: Vector2 = main._safe_pos(Vector2(float(hp.get("x", 0)), float(hp.get("y", 0))) + Vector2(1.0, 0.6))
			main.ppos = at
			main.ptarget = at
			main.cam.position = main.iso(at)
			main.cam.reset_smoothing()
		main.msg_text = "%s の世界：%s" % [meta().get("hostName", "ホスト"), main.Areas.area(fl)[1]]
		main.msg_t = 4.0
	for e in s.get("s", []):
		var i := int(e[0])
		if int(gen.get(i, -1)) == int(e[1]) or i >= main.e_alive.size():
			continue
		gen[i] = int(e[1])
		_mk_foe(i, String(e[2]), float(e[3]), int(e[4]), int(e[5]), String(e[6]))
	for e in s.get("a", []):
		var i := int(e[0])
		if i >= main.e_count or i < 0:
			continue
		var p := Vector2(float(e[1]), float(e[2])) / 20.0
		if int(e[4]) & 1:
			tx.erase(i)
			if main.e_alive[i] == 1:
				main.e_pos[i] = p
				if p.distance_to(main.ppos) < 26.0:
					allow = false
					mirror = true
					main.e_hp[i] = 0.0
					main.hurt(i, 1.0)
					mirror = false
				else:
					main.e_alive[i] = 0
			continue
		if main.e_alive[i] == 0:
			continue
		tx[i] = [p, float(e[5]) / 10.0, int(e[4]) & 2]
		main.e_hp[i] = float(e[3])
		main.e_max[i] = maxf(main.e_max[i], main.e_hp[i])      # 体力の設定がホストと違っても、ゲージを合わせる
		if main.e_pos[i].distance_to(p) > 5.0:
			main.e_pos[i] = p
	var b = s.get("b")
	if b is Array and not main.boss.is_empty():
		var bp := Vector2(float(b[0]), float(b[1])) / 20.0
		if main.boss["alive"]:
			if int(b[3]) == 0:
				main.boss["p"] = bp
				main.boss["rew"] = false
				main.boss["hp"] = 0.0
				mirror = true
				main.boss_hurt(1.0)
				mirror = false
			else:
				main.boss["tp"] = bp
				main.boss["hp"] = float(b[2])
				if int(b[4]) == 1:
					main.boss["tele"] = maxf(float(main.boss["tele"]), 0.25)
	# ホストの傭兵
	var seen := {}
	var n := 0
	for m in s.get("me", []):
		var u := "#%d" % n
		n += 1
		seen[u] = true
		var mp := Vector2(float(m[3]), float(m[4])) / 20.0
		if rem.has(u) and rem[u]["cls"] != String(m[0]):
			_gone_quiet(u)
		if not rem.has(u):
			rem[u] = _mk(u, String(m[0]), mp)
		var a: Dictionary = rem[u]
		a["name"] = String(m[1])
		a["lv"] = int(m[2])
		a["tp"] = mp
		a["max"] = 100.0
		a["hp"] = float(m[5])
		a["face"] = main.face_of(main.ppos, Vector2.from_angle(float(m[6]) / 10.0))
		a["rev"] = 1.0e9
		if int(m[7]) == 1 and float(a["sw"]) <= 0.0:
			a["sw"] = 0.25
		if Vector2(a["p"]).distance_to(mp) > 6.0:
			a["p"] = mp
	for u in rem.keys():
		if String(u).begins_with("#") and not seen.has(u):
			_gone_quiet(u)
	# 出来事
	var top := evl
	for e in s.get("ev", []):
		var id := int(e[0])
		top = maxi(top, id)
		if evl < 0 or id <= evl:
			continue
		match String(e[1]):
			"h":
				if String(e[2]) == cl.uid:
					var ty: int = main.mon_types.find(String(e[3]))
					if ty >= 0:
						main._enemy_hit(ty, float(e[4]))
					else:
						main.hurt_player(float(e[4]), String(e[5]))
			"g":
				if String(e[2]) == cl.uid and main.aid.SHARE.has(String(e[3])):
					main.aid.recv_buff(String(e[3]), clampi(int(e[4]), 1, 30))
				elif String(e[2]) == cl.uid and main.g5.D.has(String(e[3])):
					main.g5.watch(String(e[3]), clampi(int(e[4]), 1, 30))
			"l":
				if String(e[2]) == cl.uid:
					main.aid.recv(float(e[3]), float(e[4]))
			"r":
				main.add_ring(Vector2(float(e[2]), float(e[3])), float(e[4]), float(e[5]), Color(String(e[6])))
			"p":
				var pr := {"p": Vector2(float(e[2]), float(e[3])), "v": Vector2(float(e[4]), float(e[5])), "life": float(e[6]), "dmg": float(e[7]), "t": maxi(0, main.mon_types.find(String(e[8]))), "el": String(e[9]), "own": -1}
				if String(e[10]) != "":
					pr["fx"] = String(e[10])
				main.eprojs.append(pr)
			"m":
				var r := float(e[6])
				main.maoes.append({"p": Vector2(float(e[2]), float(e[3])), "t": float(e[4]), "d0": float(e[4]), "r": float(e[5]), "lo": r * 0.8, "hi": r * 1.2, "el": String(e[7]), "pois": int(e[8]) == 1})
	evl = maxi(top, 0)

var mirror := false
var host_p := Vector2.ZERO
func _mk_foe(i: int, tn: String, mx: float, el: int, mod: int, nm: String) -> void:
	if not main.MonData.MT.has(tn):
		return
	main.e_alive[i] = 0
	allow = true
	var j: int = main.spawn_enemy(tn, main.ppos, 1.0, null, -1, i)
	allow = false
	if j < 0:
		return
	main.e_pos[j] = Vector2(-50, -50)
	main.e_max[j] = mx
	main.e_hp[j] = mx
	main.e_el[j] = el
	main.e_mod[j] = mod
	if nm != "":
		main.e_name[j] = nm

func _apply_dd() -> void:
	if not dds.begins_with("%d:" % fseq) or not got_ms:
		return
	for t in dds.get_slice(":", 1).split(",", false):
		var i := int(t)
		if i < main.e_count and not gen.has(i) and not tx.has(i):
			main.e_alive[i] = 0

func _glide(dt: float) -> void:
	var k := minf(1.0, dt * 8.0)
	for i in tx:
		if main.e_alive[i] == 0:
			continue
		var t: Array = tx[i]
		var d: Vector2 = t[0] - main.e_pos[i]
		main.e_pos[i] += d * k
		main.e_face[i] = lerp_angle(main.e_face[i], t[1], k)
		main.e_mv[i] = 2 if t[2] != 0 else (1 if d.length() > 0.05 else 0)
		if t[2] != 0:
			main.e_cd[i] = main.e_acd[i]
	if not main.boss.is_empty() and main.boss.has("tp") and main.boss["alive"]:
		main.boss["p"] = Vector2(main.boss["p"]).lerp(main.boss["tp"], k)
		main.boss["tele"] = maxf(0.0, float(main.boss["tele"]) - dt)

# ================================================= ホスト：だれを狙うか
## いちばん近い人。自分なら ""
func own(p: Vector2) -> String:
	var hp: Vector2 = main.ppos if rem_uid == "" else host_p
	var bd := 1.0e9 if Rect2(main.vrect).grow(-1.0).has_point(hp) else p.distance_squared_to(hp)
	var b := ""
	for u in rem:
		var a: Dictionary = rem[u]
		if a["dead"] or a["vil"] or float(a["hp"]) <= 0.0:
			continue
		var d := p.distance_squared_to(a["p"])
		if d < bd:
			bd = d
			b = u
	return b

## その人になりかわって、敵の行動を計算する（受けた傷はその人へ送る）
func as_remote(u: String, fn: Callable) -> void:
	var a: Dictionary = rem[u]
	var ks := ["ppos", "php", "pmp", "p_slow", "p_freeze", "p_pull", "p_amp", "p_pois_t", "p_pois_dps", "moving", "last_dir", "flash", "shake", "p_cimm", "p_inv"]
	var sv := []
	for k in ks:
		sv.append(main.get(k))
	host_p = main.ppos
	main.ppos = a["p"]
	main.php = 1.0e6
	main.p_pull = {"i": -1, "t": 0.0}
	rem_uid = u
	main.nv.cur = u
	fn.call()
	rem_uid = ""
	main.nv.cur = ""
	for k in ks.size():
		main.set(ks[k], sv[k])
