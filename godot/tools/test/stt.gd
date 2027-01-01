extends SceneTree
# 受けている効果のアイコンと、赤い目の位置（頭の骨との差・動いている間）
var m
var F := 0
func ck(n: String, ok: bool, x = "") -> void:
	if not ok: F += 1
	print("OK " if ok else "NG ", n, " ", x)
func w(n: int) -> void:
	for i in n: await process_frame
func _initialize(): go()
func go():
	m = load("res://main.tscn").instantiate(); root.add_child(m); await w(5)
	m.title_open = false; m.gs["scare"] = false; m.new_game("warrior"); await w(20); m.story.stop(); m.story.visible = false; await w(3)
	var S = m.stat_icons()
	ck("はじめは空", S.list().is_empty(), S.list())
	m.p_slow = 2.0; m.p_pois_t = 3.0; m.p_pois_dps = 2.0; m.p_amp = 2.0; m.p_freeze = 1.0; m.p_slc = 100.0; m.p_inv = 1.0
	for id in m.SkData.BUFF: m.bufs[id] = 20.0
	m.aura = "aurafire"
	for k in m.ev3t: m.ev3t[k] = 50.0
	var l: Array = S.list(); var bad := 0; var ds := true
	for e in l:
		if not e[3]: bad += 1
		if String(e[1]) == "" or String(e[4]) == "": ds = false; print("  ", e)
	ck("弱体5つ", bad == 5, bad); ck("強化ぜんぶ", l.size() == 5 + 1 + m.SkData.BUFF.size() + 1 + 3, l.size()); ck("名前と説明がある", ds)
	m.ppos = m.ppos; await create_timer(3.5).timeout; await w(60); ck("短いものは消える", not S.list().any(func(e): return e[0] in ["slow", "amp", "freeze", "inv"]), S.list().filter(func(e): return not e[3]))
	m.gs["tab"] = 1; await w(5); var r: Rect2 = S.rs[0][0] if not S.rs.is_empty() else Rect2(); ck("押すと説明", not S.rs.is_empty() and S.tap(r.get_center()) and S.tip_t > 0.0)
	ck("チャットと重ならない", not m.tch.st_ic().intersects(m.talk.rect()))
	# 目：全モデルの骨が見つかる
	var miss := []
	for nm in m.hill.EyeMap.E:
		var g: Dictionary = m.v25.stage.A4.rig(nm) if m.v25 != null and m.v25.stage != null else {}
		if g.is_empty(): continue
		var sk = m.v25.stage.ter._sk(g)
		if sk == null or sk.find_bone(m.hill.EyeMap.E[nm][0]) < 0: miss.append(nm)
		g["root"].free()
	ck("目の骨がある", miss.is_empty(), miss)
	for t in ["SK"]:
		var no := []
		for fam in m.MonData.FAM:
			for n in fam:
				if not m.hill.EyeMap.E.has(n): no.append(n)
		ck("全部の敵に目の位置がある", no.is_empty(), no)
	print("FAILS ", F); quit()
