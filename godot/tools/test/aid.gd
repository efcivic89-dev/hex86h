extends SceneTree
# 味方の回復：ゲージで相手を選ぶ・技が届く・遠い/倒れた・全体回復・オート・傭兵の癒し手
var m
var F := 0
func ck(n: String, ok: bool, x = "") -> void:
	if not ok: F += 1
	print("OK " if ok else "NG ", n, " ", x)
func w(n: int) -> void:
	for i in n: await process_frame
func tap(p: Vector2):
	for d in [true, false]:
		var e := InputEventScreenTouch.new(); e.index = 0; e.position = p; e.pressed = d; root.push_input(e, true); await w(2)
func cast(id: String):
	m.sk_right = id; m._class_skills(); m.cds = [0.0, 0.0, 0.0]; m.pmp = 999.0; m.pmaxmp = 999.0; m.use_skill(1, m.ppos + Vector2(1, 0))
func _initialize(): go()
func go():
	m = load("res://main.tscn").instantiate(); root.add_child(m); await w(5)
	m.title_open = false; m.gs["scare"] = false; m.gs["tab"] = 1; m.new_game("healer"); await w(20); m.story.stop(); m.story.visible = false
	for c in ["warrior", "mage"]: m.merc_toggle(c)
	m.plvl = 60
	for id in ["heal", "z_mass", "z_miracle", "divine", "sanctuary"]: m.sk_lv[id] = 5
	await w(5); m.set_process(false)
	var A = m.aid; var a: Dictionary = m.mact[0]; var b: Dictionary = m.mact[1]
	var rs := func(): m.pmaxhp = 1000.0; m.php = 500.0; a["hp"] = float(a["max"]) * 0.3; b["hp"] = float(b["max"]) * 0.3; a["p"] = m.ppos + Vector2(2, 0); b["p"] = m.ppos + Vector2(0, 2)
	rs.call(); cast("heal"); ck("選ばなければ自分", m.php > 500.0 and is_equal_approx(a["hp"], float(a["max"]) * 0.3))
	await tap(m.tch.merc_rect(0).get_center()); ck("ゲージで選ぶ", A.sel() != null and is_same(A.sel(), a), A.key)
	rs.call(); cast("heal"); ck("選んだ傭兵が治る", float(a["hp"]) > float(a["max"]) * 0.3 and m.php == 500.0 and is_equal_approx(b["hp"], float(b["max"]) * 0.3), [a["hp"], a["max"]])
	rs.call(); a["p"] = m.ppos + Vector2(14, 0); cast("heal"); ck("遠いとマナを使わない", m.pmp == 999.0 and m.php == 500.0, m.msg_text)
	rs.call(); a["dead"] = true; a["hp"] = 0.0; cast("heal"); ck("倒れた人には使わない", m.pmp == 999.0, m.msg_text); cast("z_miracle"); ck("奇跡で立ち上がる", not a["dead"] and float(a["hp"]) > float(a["max"]) * 0.5, a["hp"])
	await tap(m.tch.merc_rect(1).get_center()); ck("別の人に変える", is_same(A.sel(), b)); await tap(m.tch.st_rect().get_center()); ck("自分のゲージで自分に戻る", A.sel() == null)
	await tap(m.tch.merc_rect(1).get_center()); await tap(m.tch.merc_rect(1).get_center()); ck("もう一度で戻る", A.key == "")
	rs.call(); cast("z_mass"); ck("大治癒は全員", m.php > 500.0 and float(a["hp"]) > float(a["max"]) * 0.5 and float(b["hp"]) > float(b["max"]) * 0.5)
	rs.call(); cast("divine"); ck("天啓も全員", m.php > 500.0 and float(a["hp"]) > float(a["max"]) * 0.5)
	rs.call(); m.auto_mode = 1; m.php = 1000.0; b["hp"] = float(b["max"]) * 0.2; ck("オートは危ない人", is_same(A.target(), b) and A.need() < 0.25); m.auto_mode = 0
	A.key = "m:warrior"; m.merc_toggle("warrior"); ck("外した傭兵は選ばれない", A.sel() == null)
	# 傭兵の癒し手：主人公・ほかの傭兵・協力プレイの仲間
	m.merc_toggle("healer"); await w(2)
	var hl: Dictionary = m.mact.filter(func(q): return q["cls"] == "healer")[0]; hl["p"] = m.ppos
	m.ppos = Vector2(60, 60); hl["p"] = m.ppos; b = m.mact.filter(func(q): return q["cls"] == "mage")[0]
	m.php = m.pmaxhp; b["hp"] = float(b["max"]) * 0.5; hl["hcd"] = 0.0; hl["scd"] = {0: 9.0}; m.tac.heal(hl); ck("癒し手が傭兵を治す", float(b["hp"]) > float(b["max"]) * 0.6)
	m.php = m.pmaxhp * 0.5; b["hp"] = b["max"]; hl["hcd"] = 0.0; var v0 = m.php; m.tac.heal(hl); ck("癒し手が主人公を治す", m.php > v0 or m._in_village(), m._in_village())
	m.gs["tab"] = 2; m.set_process(true); await w(5); ck("PCのゲージ", A.pc_on()); ck("PCで選ぶ", m._hud_tap(A.pc_r(1).get_center()) and A.key != "")
	ck("重なりなし", not m.tch.merc_rect(m.mact.size() - 1).intersects(m.talk.rect()) or not m.tab_on())
	print("FAILS ", F); quit()
