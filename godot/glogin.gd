extends RefCounted
## Googleログインの受け渡し役。
## この端末の中だけで開く小さな窓口(localhost)を用意し、ブラウザでログインした結果を受け取る。
## 外からはつながらない（127.0.0.1 のみ）。毎回変わる合言葉が合わない相手は断る。

const LIMIT := 600          # 秒。これを過ぎたら閉じる
var port := 0
var state := ""
var mu := Mutex.new()
var th: Thread
var stop := false
var got := {}               # {"rt": 更新トークン, "em": メール}
var until := 0.0

const PAGE := """<!DOCTYPE html><html lang="ja"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="referrer" content="no-referrer"><title>墜ちた聖域 ログイン</title><style>
body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;background:#120c0a;color:#f0e2c4;font-family:sans-serif;text-align:center}
main{max-width:460px;padding:28px}h1{color:#e9bd62;font-size:30px;margin:0 0 12px}p{font-size:19px;line-height:1.7}
button{font-size:22px;padding:18px 26px;width:100%;border-radius:10px;border:2px solid #e9bd62;background:#fff;color:#222;font-weight:700}
button:disabled{opacity:.5}#m{color:#ffb59a;min-height:2em}.ok{color:#9fe6a0!important;font-size:24px;font-weight:700}</style></head><body><main>
<h1>墜ちた聖域</h1><p id="d">Googleアカウントでログインします。</p><button id="b">Googleでログイン</button><p id="m"></p></main>
<script src="https://www.gstatic.com/firebasejs/10.12.2/firebase-app-compat.js"></script>
<script src="https://www.gstatic.com/firebasejs/10.12.2/firebase-auth-compat.js"></script><script>
const $=i=>document.getElementById(i),say=(t,ok)=>{$('m').textContent=t;$('m').className=ok?'ok':''};
const E={'auth/popup-blocked':'新しい画面が止められました。ブラウザの設定でポップアップを許可して、もう一度押してください','auth/popup-closed-by-user':'ログインが途中で閉じられました。もう一度押してください','auth/cancelled-popup-request':'もう一度押してください','auth/network-request-failed':'通信できませんでした。電波を確かめてください'};
let A=null;try{firebase.initializeApp({apiKey:'@KEY@',authDomain:'fallen-sanctuary.firebaseapp.com',projectId:'fallen-sanctuary'});A=firebase.auth();A.setPersistence('none')}catch(e){say('準備ができませんでした。電波を確かめて、このページを開き直してください')}
async function send(o){for(let i=0;i<300;i++){try{const r=await fetch('/@STATE@/done',{method:'POST',body:JSON.stringify(o)});if(r.ok){say('ログインできました。ゲームに戻ってください',1);return}if(r.status==403||r.status==410){say('受付が終わりました。ゲームからやり直してください');return}}catch(e){}
$('d').textContent='';say('Googleの確認が終わりました。ゲームに戻ってください',1);await new Promise(r=>setTimeout(r,2000))}}
$('b').onclick=async()=>{if(!A)return;$('b').disabled=true;say('');try{const p=new firebase.auth.GoogleAuthProvider();p.setCustomParameters({prompt:'select_account'});const r=await A.signInWithPopup(p);$('b').style.display='none';await send({rt:r.user.refreshToken,em:r.user.email||''})}catch(e){say(E[e.code]||('ログインできませんでした（'+(e.code||e.message)+'）'));$('b').disabled=false}};
</script></body></html>"""

var page := PackedByteArray()

## 窓口を開く。前回の続きなら、同じ番号と合言葉で開き直す
func start(key: String, old_port: int = 0, old_state: String = "") -> bool:
	var srv := TCPServer.new()
	if srv.listen(old_port, "127.0.0.1") != OK:
		return false
	port = srv.get_local_port()
	state = old_state if old_state != "" else Crypto.new().generate_random_bytes(24).hex_encode()
	page = PAGE.replace("@KEY@", key).replace("@STATE@", state).to_utf8_buffer()
	until = Time.get_unix_time_from_system() + LIMIT
	th = Thread.new()
	th.start(_run.bind(srv))
	return true

func url() -> String:
	return "http://localhost:%d/%s" % [port, state]

func take() -> Dictionary:
	mu.lock()
	var g := got
	got = {}
	mu.unlock()
	return g

func expired() -> bool:
	return Time.get_unix_time_from_system() > until

func close() -> void:
	mu.lock()
	stop = true
	mu.unlock()
	if th != null and th.is_started():
		th.wait_to_finish()
	th = null

func _stopping() -> bool:
	mu.lock()
	var s := stop
	mu.unlock()
	return s

func _run(srv: TCPServer) -> void:
	# [接続, 受け取ったデータ, 開始時刻]。先読みだけの接続で待たされないよう、同時に見る
	var cs: Array = []
	while not _stopping() and not expired():
		while srv.is_connection_available() and cs.size() < 16:
			cs.append([srv.take_connection(), PackedByteArray(), Time.get_ticks_msec()])
		for i in range(cs.size() - 1, -1, -1):
			var c: StreamPeerTCP = cs[i][0]
			c.poll()
			var n := c.get_available_bytes()
			if n > 0:
				var r: Array = c.get_partial_data(mini(n, 16384))
				if r[0] == OK:
					var b: PackedByteArray = cs[i][1]
					b.append_array(r[1])
					cs[i][1] = b
			if _handle(c, cs[i][1]) or c.get_status() != StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec() - int(cs[i][2]) > 10000:
				c.disconnect_from_host()
				cs.remove_at(i)
		OS.delay_msec(15)
	srv.stop()

## 届いた分が1件そろっていれば答える。そろっていなければ false
func _handle(c: StreamPeerTCP, b: PackedByteArray) -> bool:
	if b.size() > 24000:
		return true
	var t := b.get_string_from_utf8()
	var e := t.find("\r\n\r\n")
	if e < 0:
		return false
	var head := t.substr(0, e).split("\r\n")
	var req := head[0].split(" ")
	if req.size() < 2:
		return true
	var h := {}
	for i in range(1, head.size()):
		var k := head[i].find(":")
		if k > 0:
			h[head[i].substr(0, k).strip_edges().to_lower()] = head[i].substr(k + 1).strip_edges()
	var me := "localhost:%d" % port
	var path := String(req[1]).split("?")[0]
	if String(h.get("host", "")) != me or not path.begins_with("/" + state):
		_send(c, "403 Forbidden", "text/plain", "no".to_utf8_buffer())
		return true
	if req[0] == "GET" and path == "/" + state:
		_send(c, "200 OK", "text/html; charset=utf-8", page)
		return true
	if req[0] == "POST" and path == "/" + state + "/done":
		if String(h.get("origin", "")) != "http://" + me:
			_send(c, "403 Forbidden", "text/plain", "no".to_utf8_buffer())
			return true
		var body := b.slice(t.substr(0, e + 4).to_utf8_buffer().size())
		if body.size() < int(h.get("content-length", "0")):
			return false
		var j = JSON.parse_string(body.get_string_from_utf8())
		if j is Dictionary and String(j.get("rt", "")) != "":
			mu.lock()
			got = {"rt": String(j["rt"]), "em": String(j.get("em", ""))}
			mu.unlock()
			_send(c, "200 OK", "text/plain", "ok".to_utf8_buffer())
		else:
			_send(c, "400 Bad Request", "text/plain", "bad".to_utf8_buffer())
		return true
	_send(c, "404 Not Found", "text/plain", "no".to_utf8_buffer())
	return true

func _send(c: StreamPeerTCP, code: String, ct: String, body: PackedByteArray) -> void:
	var hd := "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\n\r\n" % [code, ct, body.size()]
	c.put_data(hd.to_utf8_buffer())
	c.put_data(body)
	OS.delay_msec(30)
