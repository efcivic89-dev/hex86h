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
		# ホストは村に残る。参加者は外の敵のそばへ行く
		for i in 14:
			await w(1.0)
			for u in N.rem: say("  guest p %s own foes %d near %d evs %s"%[N.rem[u]["p"],cnt(u),m.query(N.rem[u]["p"],3.0).size(),str(N.evs.slice(-3)).left(200)])
		say("kills by guest dmg: %d alive %d"%[m.kills,alive()])
		m.gm["one"]=true; m.boss["hp"]=5.0; m.boss["rew"]=false; await w(1.0); m.boss_hurt(10.0); say("boss dead %s"%m.boss["alive"])
		await w(3); m.enter_floor(6); say("host floor 6"); await w(7); say("rem %s"%[N.rem.keys()])
		await w(6); say("members %d"%N.members().size()); N.leave(); await w(2)
		say("done"); 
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
		var c=-1
		for i in m.e_count:
			if m.e_alive[i]==1 and not Rect2(m.vrect).grow(14).has_point(m.e_pos[i]) and m.nv.path(m.village_c,m.e_pos[i],false).size()>5: c=i; break
		m.gm["god"]=false; m.ppos=m._safe_pos(m.e_pos[c]+Vector2(6,0)); m.ptarget=m.ppos
		m.pmaxhp=9000.0; m.php=9000.0
		for i in 4:
			await w(1.0); say("  hp %d/%d near %d tx %d eproj %d ring %d"%[m.php,m.pmaxhp,m.query(m.ppos,3.0).size(),N.tx.size(),m.eprojs.size(),m.rings.size()]," inv ",m.p_inv," vil ",m._in_village()," evl ",N.evl); m.php=m.pmaxhp
		m.gm["god"]=true
		var k0=m.kills; var x0=m.pxp
		for i in 60:
			await w(0.1); if R=="k": break
			for e in m.query(m.ppos,5.0): m._mon_take(e,200000.0,"fire",false,false)
		say("kills +%d xp +%.0f alive %d ground %d"%[m.kills-k0,m.pxp-x0,alive(),m.ground.size()+m.loot.size()])
		await w(6); say("boss alive %s stairs %s"%[m.boss["alive"],m.stairs_on])
		m.enter_floor(9); say("try floor-> %d msg %s"%[m.floor_no,m.msg_text])
		await w(7); say("floor %d alive %d rem %s dist host %.1f"%[m.floor_no,alive(),N.rem.keys(),m.ppos.distance_to(N.rem["uidH"]["p"]) if N.rem.has("uidH") else -1.0])
		if R=="g": N.leave(); await w(1); say("left floor %d live %s mercs %d"%[m.floor_no,N.live_on,m.mact.size()])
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
