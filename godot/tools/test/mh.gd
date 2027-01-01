extends SceneTree
# 2つの端末のふりをして、同じ部屋で遊ぶ点検。ROLE=h/g
var m
var R := OS.get_environment("ROLE")
func say(t,a="",b="",c="",d="",e="",f=""): print("[%s %.1f] "%[R,Time.get_ticks_msec()/1000.0],t,a,b,c,d,e,f)
func w(s): await create_timer(s).timeout
func _initialize() -> void: go()
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	m.gm["god"]=true; m.ura=false
	m.cloud.uid = "uidH" if R=="h" else "uid"+R.to_upper(); m.cloud.token="t"; m.net.pn="ホスト君" if R=="h" else "参加"+R
	m.set_class("samurai" if R=="h" else ("mage" if R=="g" else "warlock")); m.title_open=false; m.booted=true
	m.new_game("samurai" if R=="h" else ("mage" if R=="g" else "warlock")) if m.has_method("new_game") else null
	m.title_open=false; m.pause_open=false; m.php=m.pmaxhp
	m.enter_floor(5 if R=="h" else 1)
	var N=m.net
	if R=="h":
		m.merc_on=["healer"]; m._merc_spawn_all()
		N.create("テストの世界",4,false)
		for i in 60:
			if N.rid!="": break
			await w(0.1)
		say("room %s"%N.rid)
		for i in 200:
			if N.members().size()>=2: break
			await w(0.1)
		say("members %s"%[N.members()]); N.say("よろしく"); N.start(); await w(6)
		say("rem %s mact %d"%[N.rem.keys(),m.mact.size()])
		m.ppos=m._safe_pos(m.village_c+Vector2(0,26)); m.ptarget=m.ppos; m.pmaxhp=1000.0; m.php=400.0; m.tac.stat={"heal":0,"dodge":0,"ret":0} if false else m.tac.stat
		for a in m.mact: if not a.has("remote"): a["hp"]=a["max"]*0.3; a["hcd"]=999.0; a["scd"]={0:999.0,1:999.0,2:999.0,3:999.0}
		for i in 24:
			await w(0.5)
			if i==10:
				for u in N.rem: say("host->guest vil %s hp %s/%s"%[N.rem[u]["vil"],N.rem[u]["hp"],N.rem[u]["max"]]); N.rem[u]["vil"]=false; m.aid.give(N.rem[u],50.0,0.2); N.bless(u,"h_all",5)
			if i==13: m.ppos=m._safe_pos(m.village_c+Vector2(0,26)); m.g5.start("sm_sky",2); say("host summons")
			if i%3==0: say("host bufs %s pb %s php %d merc %s"%[m.bufs,m.mact[0].get("pb",{}),m.php,str(m.mact.filter(func(a): return not a.has("remote")).map(func(a): return int(100*a["hp"]/a["max"])))])
		N.leave(); await w(1); say("done")
	else:
		await w(16.0 if R=="k" else 1.0)
		for i in 100:
			N.refresh_list(); await w(0.5)
			if N.rooms.size()>0: break
		say("rooms %s"%[N.rooms]); N.join(N.rooms[0])
		for i in 200:
			if N.live_on and N.got_ms: break
			await w(0.1)
		await w(1.5)
		say("in f%d rem %s foes %d alive %d pos %s chat %s"%[m.floor_no,N.rem.keys(),m.e_count,alive(),m.ppos,N.chat])
		m.pmaxhp=1000.0; m.php=300.0; m.ppos=m._safe_pos(m.village_c+Vector2(0,25)); m.ptarget=m.ppos
		for i in 24:
			await w(0.5)
			if i==6:
				for u in N.rem: say("guest-> %s vil %s %s/%s"%[u,N.rem[u]["vil"],N.rem[u]["hp"],N.rem[u]["max"]]); N.rem[u]["vil"]=false; m.aid.give(N.rem[u],100.0 if u=="uidH" else 0.0,0.1); N.bless(u,"h_rise",4)
			if m.g5.busy(): say("GUEST SEES ", m.g5.cur["id"], " ", m.g5.cur["t"], " rem ", m.g5.cur.has("rem"))
			if i%3==0: say("guest php %d bufs %s lv %s"%[m.php,m.bufs,m.buf_lv])
	quit()
func alive():
	var n=0
	for i in m.e_count: n+=m.e_alive[i]
	return n
func cnt(u):
	var n=0
	for i in m.e_count:
		if m.e_alive[i]==1 and m.e_pos[i].distance_to(m.net.rem[u]["p"])<14 and m.net.own(m.e_pos[i])==u: n+=1
	return n
