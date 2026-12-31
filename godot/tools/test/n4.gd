extends SceneTree
# 1.4: 地図・視点・馬車・混沌の呪い・祠・突撃
var m; var F := 0
func w(s): await create_timer(s).timeout
func ck(c, t):
	if not c: F += 1
	print("%s %s" % ["OK" if c else "NG", t])
func key(k):
	for d in [true, false]:
		var e := InputEventKey.new(); e.keycode = k; e.pressed = d; m._unhandled_input(e)
func whl(b, p):
	var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = true; e.position = p; m._unhandled_input(e)
func _initialize() -> void: go()
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	m.gm["god"]=true; m.booted=true; m.new_game("necromancer"); m.title_open=false; if m.story: m.story.visible=false
	m.acfg["pet"]=false; await w(0.5)
	# 村の人
	for k in ["trader","villager","guard","coach","smith","stash"]:
		ck(m.npcs.any(func(n): return n["kind"] == k), "村に " + k)
	for k in ["trader","villager","guard"]:
		m.wu.talk_to(k); await w(0.3); ck(m.page != "", "話す %s → %s" % [k, m.page]); await w(0.2); key(KEY_ESCAPE); ck(m.page == "", "Escで閉じる")
	# 地図
	m._build_minimap_tex(); var n0 := _px()
	m.gold = 100; m.wu.buy_map(); ck(not m.map_full(), "金貨不足では買えない")
	m.gold = 99999; m.wu.talk_to("guard"); await w(0.2); m.wu.buy_map(); await w(0.2); ck(m.map_full() and m.gold == 99999 - m.wu.map_cost(), "地図を買う %d" % m.wu.map_cost())
	m._build_minimap_tex(); var n1 := _px(); ck(n1 > n0 * 3, "地図が全部出る %d → %d" % [n0, n1]); m.wu.close()
	m.save_game(true); ck(m._read_save(false)["mp"].size() > 0, "地図も保存")
	# ホイール
	var z0: float = m.zoom_to; whl(MOUSE_BUTTON_WHEEL_DOWN, Vector2(400,400)); whl(MOUSE_BUTTON_WHEEL_DOWN, Vector2(400,400)); ck(m.zoom_to < z0, "引く"); 
	for i in 30: whl(MOUSE_BUTTON_WHEEL_DOWN, Vector2(400,400))
	ck(absf(m.zoom_to - m.ZM0) < 0.01, "いちばん引く %.2f" % m.zoom_to)
	await w(0.3); print("地図 ", m.minimap.visible, m.minimap.get_global_rect(), m.open_panels(), m.shared_ui(), m.tab_on())
	var g0: float = m.gs["mmz"]; whl(MOUSE_BUTTON_WHEEL_UP, m.minimap.get_global_rect().get_center()); ck(m.gs["mmz"] > g0 and absf(m.zoom_to - m.ZM0) < 0.01, "地図の上のホイールは縮尺だけ")
	var g: Rect2 = m.mm_gauge(); ck(m.mm_press(Vector2(g.position.x + 2, g.get_center().y)) and m.gs["mmz"] < 0.7, "ゲージ左 %.2f" % m.gs["mmz"]); m.mm_slide(g.end); ck(m.gs["mmz"] > 5.5, "ゲージ右"); m.mm_drag=false
	await w(1.5); var zz = m.zoom_to; m.zoom_to = 1.5; m.gs["mmz"] = 1.0; m.gs["zoom"] = 1.0; m._gs_load(); ck(absf(m.zoom_to - zz) < 0.01 and m.gs["mmz"] > 5.5, "次に始めても同じ %.2f %.2f" % [m.zoom_to, m.gs["mmz"]])
	# 祠
	var a0: int = m.allies.size()
	# 混沌
	m.sk_lv["chaos"] = 10; m.ppos = m._safe_pos(m.e_pos[Array(m.e_alive).find(1)]); m.ptarget = m.ppos; await w(1.0)
	var l: Array = m.query(m.ppos, 14.0); print("近くの敵 ", l.size())
	m.chs.put(m.ppos, 14.0, 20.0); ck(m.chs.cf.size() > 0, "混乱 %d" % m.chs.cf.size())
	await w(12.0); print("寝返り ", m.chs.count(false), " 混乱残り ", m.chs.cf.size())
	var j := 0
	while m.chs.count(false) == 0 and j < 10:
		l = m.query(m.ppos, 25.0)
		if l.size() > 1: m.chs.cf[l[0]] = 5.0; m.hurt(l[0], 1e9)
		j += 1
	ck(m.chs.count(false) > 0, "倒すと寝返る")
	if m.chs.count(true) > 0: key(KEY_Z)
	key(KEY_Z); ck(m.chs.count(true) > 0, "Zで捜索へ"); await w(6); print("主を発見 ", m.chs.found, " 捜索隊 ", m.chs.count(true))
	if m.chs.found == null: m.chs.found = m.boss_c
	key(KEY_B); ck(m.ppos.distance_to(m.chs.found) < 6, "Bで主へ")
	key(KEY_Z); ck(m.chs.count(true) == 0, "呼び戻す")
	# 馬車
	m.ppos = m._safe_pos(m.village_c); m.ptarget = m.ppos; m._coach_go(); await w(10.5); ck(m.ppos.distance_to(m.boss_c) < 25 and m.coach_t < 0, "馬車 主まで %.1f" % m.ppos.distance_to(m.boss_c))
	# 階を移っても保つ
	# 突撃
	for li in m.rush.LV.size() if "LV" in m.rush else 1:
		m.rush.start(li); await w(4.0); ck(m.rush.on, "突撃 %d 開始" % li); 
		m.rush.finish(true, false); await w(1.8); ck(not m.rush.on and m.page == "rushres", "突撃 結果 %s" % m.page); m.wu.close()
	for md in 2:
		for li in [0, 4]:
			m.gold = 10000000; m.rush.mode = md; m.rush.start(li)
			if not m.rush.on: ck(false, "突撃が始まらない %d %d" % [md, li]); continue
			var st := 0
			while not m.rush.s["over"] and st < 9000:
				if st % 20 == 0: m.rush.s["tx"] = randf_range(-1, 1)
				if md == 1 or li == 4: m.rush.s["n"] = maxf(m.rush.s["n"], 40.0)
				m.rush.step(0.05); st += 1
				if st % 200 == 0: await process_frame
			print("  突撃 mode%d Lv%d %.0f秒 距離%.0f 人数%.0f 討伐%.0f/%.0f 終わり%s %s" % [md, li + 1, st * 0.05, m.rush.s["cz"], m.rush.s["n"], m.rush.s["kills"], m.rush.s["tot"], m.rush.s["over"], m.rush.res.get("t", "")])
			if not m.rush.s["over"]: m.rush.finish(false, true)
			await w(1.8); m.wu.close()
	for pg in ["hub","mk","rank","cq","chars","code","bagm","rushm","trade"]:
		m.wu.open(pg); await w(0.4); m.wu.close()
	print("FAILS %d" % F); quit()
func _px() -> int:
	var im: Image = m.mm_tex.get_image() if "mm_tex" in m else m.minimap.tex.get_image()
	var n := 0
	for y in im.get_height():
		for x in im.get_width():
			if im.get_pixel(x, y).a > 0.05: n += 1
	return n
