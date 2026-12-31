extends SceneTree
# 2人で 取引所・トレード・共同クエスト・ランキング・キャラクターを確かめる
var m; var W; var F := 0
var R := OS.get_environment("ROLE")
func w(s): await create_timer(s).timeout
func ck(c, t): 
	if not c: F += 1
	print("[%s] %s %s" % [R, "OK" if c else "NG", t])
func til(f, s := 15.0):
	var t := 0.0
	while t < s and not f.call(): await w(0.2); t += 0.2
	return f.call()
func _initialize() -> void: go()
func bagn(nm): return m.bag.filter(func(x): return x != null and x["name"] == nm).size()
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	m.gm["god"]=true; m.cloud.uid="uid"+R; m.cloud.token="t"; m.net.pn="名前"+R; W=m.wu
	m.booted=true; m.new_game("samurai"); m.title_open=false; if m.story: m.story.visible=false
	m.acfg["pet"]=false; m.acfg["equip"]=false; m.acfg["sell"]=false; m.acfg["stash"]=false; m.acfg["always"]=false; m.acfg["mauto"]=false
	m.gold = 100000
	var it = m.Items.gen(m.rng, 20, {"rar": "rare", "slot": "weapon", "noCls": true}); it["name"] = "試しの剣" + R
	m.bag[5] = it
	W.open("mk"); await til(func(): return not W.busy and W.mk_load); await w(0.5)
	if R == "a":
		ck(await til(func(): return W.mk_all.size() > 8), "商会の品ぞろえ %d" % W.mk_all.size())
		W.edit("mkprice", 0, 0, 10, 10, "", true); W.set_txt("mkprice", "1000"); m.ph.h = m.hud
		await W.mk_sell(5)
		ck(W.mine().size() == 1 and m.bag[5] == null, "出品 %s" % W.say)
		var g0: int = m.gold
		await w(9); await W.mk_sync(); await w(0.5)
		ck(m.gold == g0 + 900, "売上を受け取る %d" % (m.gold - g0))
	else:
		await w(6); await W.mk_sync(); await w(1)
		var x = null
		for q in W.mk_all: if q["s"] == "uida": x = q
		ck(x != null, "相手の出品が見える")
		if x != null:
			var g0: int = m.gold
			var y = x.duplicate()
			await W.mk_buy(x)
			ck(bagn("試しの剣a") == 1 and m.gold == g0 - 1000, "買う %s" % W.say)
			await W.mk_buy(y); ck(bagn("試しの剣a") == 1 and m.gold == g0 - 1000, "二重には買えない %s" % W.say)
			m.recalc()
	print("[%s] 市場 %d load %s say %s" % [R, W.mk_all.size(), W.mk_load, W.say]); W.close(); await w(1)
	# 共同クエスト
	W.open("cq"); await til(func(): return W.cq_ready and not W.busy)
	for i in 20: W.cq_kill(false, false)
	await W.cq_flush(); await w(9); await W.cq_load()
	ck(W._cq_isdone("q1") and W._cq_open("q2"), "共同クエスト 合計 %s" % [W.cq_tot])
	var g1: int = m.gold; await W.cq_claim("q1"); ck(m.gold == g1 + 500 and W.cq_done.has("q1"), "報酬 %s" % W.say)
	W.close()
	m.plvl = 12 if R == "a" else 5; await W.rank_push(); await W.rank_load()
	ck(W.rk.any(func(z): return z["u"] == "uid" + R), "ランキング %s" % [W.rk])
	# 部屋とトレード
	var N = m.net; var o = "uidb" if R == "a" else "uida"
	if R == "a": N.create("部屋", 4, false)
	else:
		for i in 60:
			N.refresh_list(); await w(0.5)
			if N.rooms.size() > 0: break
		N.join(N.rooms[0])
	await til(func(): return N.members().size() >= 2)
	if R == "a": await w(1); N.start()
	await til(func(): return N.live_on); await w(3)
	m.gold = 5000
	var i2 = m.Items.gen(m.rng, 20, {"rar": "rare", "slot": "helm", "noCls": true}); i2["name"] = "交換の兜" + R; m.bag[7] = i2
	if R == "a": W.open("trade"); W.tr_start(o)
	else: ck(await til(func(): return W.tr_inv == "uida"), "申し込みが届く"); W.tr_start(o)
	ck(await til(func(): return W.tr_joined), "つながる")
	W.tr_it.append(m.bag[7]); W.tr_g = 100 if R == "a" else 0; W.tr_changed(); await w(4)
	W.tr_ack = int(W.tr_all()[o]["v"]); W.tr_push()
	ck(await til(func(): return not W.tr_open), "成立")
	ck(bagn("交換の兜" + ("b" if R == "a" else "a")) == 1 and bagn("交換の兜" + R) == 0, "品物が入れかわる")
	ck(m.gold == (4900 if R == "a" else 5100), "金貨 %d" % m.gold)
	await w(3); N.leave(); await w(2)
	# キャラクター
	var c0: String = m.cid; m.plvl = 7; m.save_game(); m.new_game("mage"); m.title_open=false; m.save_game()
	W.ro_load(); await til(func(): return not W.busy)
	var e = null
	for q in W.ro: if q["id"] == c0: e = q
	ck(e != null and m.cls == "mage", "前のキャラが残る %d" % W.ro.size())
	if e != null:
		print("[%s] e %s %s now %s" % [R, e["sv"].get("cls"), e["sv"].get("lvl"), e["src"]])
		W.ro_go(e); await w(1); print("[%s] go %s %s %s %s say %s" % [R, m.cls, m.plvl, m.cid, c0, W.say]); ck(m.cls == "samurai" and m.plvl == 7 and bagn("交換の兜" + ("b" if R == "a" else "a")) == 1 and m.cid == c0, "切りかえ")
		W.ro_load(); await til(func(): return not W.busy); ck(W.ro.any(func(z): return z["sv"]["cls"] == "mage"), "魔導士も残る")
	print("[%s] FAILS %d" % [R, F]); quit()
