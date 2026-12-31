extends SceneTree
# 2人で ワールド・PT・一般・直接 の会話を確かめる
var m
var R := OS.get_environment("ROLE")
func w(s): await create_timer(s).timeout
func _initialize() -> void: go()
func has(c,t): 
	for e in m.talk.log: if e["c"]==c and e["t"]==t and not bool(e.get("me",false)): return true
	return false
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	m.gm["god"]=true; m.cloud.uid="uid"+R; m.cloud.token="t"; m.net.pn="名前"+R
	m.booted=true; m.new_game("samurai"); m.title_open=false
	var T=m.talk; var N=m.net; var o="b" if R=="a" else "a"
	if R=="a": N.create("部屋",4,false)
	else:
		for i in 60:
			N.refresh_list(); await w(0.5)
			if N.rooms.size()>0: break
		N.join(N.rooms[0])
	for i in 100:
		if N.members().size()>=2: break
		await w(0.2)
	if R=="a": await w(1); N.start()
	for i in 100:
		if N.live_on: break
		await w(0.2)
	await w(4)
	T.send="w"; T._submit("世界"+R); await w(4); T.send="pt"; T._submit("仲間"+R); await w(4); T.send="g"; T._submit("近く"+R)
	await w(12)
	T.dm={"u":"uid"+o,"n":"名前"+o}; T.send="dm"; T._submit("内緒"+R)
	await w(14)
	var f=0
	for q in [["w","世界"],["pt","仲間"],["g","近く"],["dm","内緒"]]:
		var ok=has(q[0],q[1]+o); print("[%s] %s %s"%[R,q[0],"OK" if ok else "NG"]); f+=0 if ok else 1
	print("[%s] FAILS %d bad %s"%[R,f,T.bad_w]); 
	if f>0: print("[%s] "%R,T.log.map(func(e): return [e["c"],e["t"]]))
	quit()
