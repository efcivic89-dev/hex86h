extends SceneTree
# 新しい敵200種の動き・撃ち方と、神々の召喚
var m
var F := 0
func ck(n: String, ok: bool, x = "") -> void:
	if not ok: F += 1
	print("OK " if ok else "NG ", n, " ", x)
func w(n: int) -> void:
	for i in n: await process_frame
func _initialize(): go()
func clear_near():
	for i in m.e_count: m.e_alive[i] = 0
func go():
	m = load("res://main.tscn").instantiate(); root.add_child(m); await w(5)
	m.title_open = false; m.gs["scare"] = false; m.gs["ghost"] = false; m.new_game("mage"); await w(20); m.story.stop(); m.story.visible = false
	m.plvl = 60; m.recalc()
	var N = m.f5.NM.N; var ids: Array = N.keys().filter(func(k): return k != "gd_valk")
	ck("200種以上", ids.size() >= 200, ids.size())
	var miss: Array = []
	for t in ids:
		if not (m.MonData.MT.has(t) and m.MonData.EXT.has(t) and m.MonTr.X.has(t) and m.MonVar.BASE.has(t)): miss.append(t)
		elif not m.MonData.MT.has(m.MonVar.BASE[t]): miss.append(t + "→" + m.MonVar.BASE[t])
		var sh := String(N[t]["sh"])
		if sh.begins_with("summon:") and not m.MonData.MT.has(sh.get_slice(":", 1)): miss.append(sh)
	ck("表がそろう", miss.is_empty(), miss)
	var nm := {}
	for t in m.MonData.MT: 
		var s: String = m.MonData.MT[t]["n"]
		if nm.has(s) and (t.begins_with("n_") or nm[s].begins_with("n_")): miss.append(s)
		nm[s] = t
	ck("名前が重ならない", miss.is_empty(), miss)
	for fl in [1, 5, 12, 18]:
		var p: Array = m.f5.pick(m.MonData.FAM[fl - 1], fl, m.rng); var nn := p.filter(func(t): return t.begins_with("n_"))
		ck("階%d の顔ぶれ" % fl, p.size() >= 12 and nn.size() >= 6 and nn.all(func(t): return int(N[t]["fl"]) <= fl), [p.size(), nn.size()])
	m.enter_floor(9)
	await w(10)
	ck("敵の数", m.e_count > 850, m.e_count)
	# ひらけた場所へ
	var c: Vector2 = m.ppos
	for k in 4000:
		var q := Vector2(m.rng.randf_range(10, 110), m.rng.randf_range(10, 110)); var ok := not Rect2(m.vrect).grow(12).has_point(q)
		if ok:
			for a in 16:
				for r in [2.0, 4.0, 6.0]:
					var z: Vector2 = q + Vector2.from_angle(a * TAU / 16) * r
					if not m.walkable(z.x, z.y): ok = false
		if ok: c = q; break
	m.ppos = c; m.ptarget = c; m.set_process(false)
	m.pmaxhp = 1.0e7; m.php = 1.0e7
	var quiet: Array = []; var hit0 := 0
	for t in ids:
		clear_near(); m.eprojs.clear(); m.maoes.clear(); m.seqs.clear(); m.curses.clear(); m.p_pull = {}; m.p_freeze = 0.0; m.f5.reset(); m.ppos = c; m.php = 1.0e7; m.p_inv = 0.0
		var i: int = m.spawn_enemy(t, c + Vector2(4.5 if N[t]["ai"] != "mimic" else 2.0, 0), 1.0, m.MonTr.X[t]["tr"].duplicate(true) if m.MonTr.X[t]["tr"] != null else null)
		if i < 0: quiet.append(t + "!"); continue
		m.e_cd[i] = 0.0; m._rebuild_grid(); var h0: float = m.php; var act := false
		for f in 260:
			m.p_freeze = 0.0
			m._update_enemies(1.0 / 20.0); m._update_seqs(1.0 / 20.0); m._boss_rest(1.0 / 20.0); m.f5.tick(1.0 / 20.0)
			if f % 5 == 0: m._rebuild_grid()
			if not m.eprojs.is_empty() or not m.maoes.is_empty() or not m.f5.pools.is_empty() or m.php < h0 - 1.0 or not m.curses.is_empty() or (m.e_mv[i] == 2 and m.e_pos[i].distance_to(c) < 1.6): act = true
			if m.php < h0 - 1.0: break
		if m.php < h0 - 1.0: hit0 += 1
		if not act: quiet.append([t, N[t]["ai"], N[t]["sh"], m.e_pos[i].distance_to(c)])
	ck("全員が襲ってくる", quiet.is_empty(), quiet); print(".. 当てた種類 ", hit0, "/", ids.size())
	# 神々
	for id in ["sm_valk", "sm_phx", "sm_ryu", "sm_ice", "sm_reap", "sm_sky"]:
		clear_near(); m.f5.reset(); m.g5.cd.clear(); m.eprojs.clear(); m.maoes.clear()
		for k in 40: 
			var j: int = m.spawn_enemy(ids[m.rng.randi() % ids.size()], c + Vector2.from_angle(k * 2.4) * (1.5 + 0.3 * k), 1.0)
		m._rebuild_grid(); var n0 := 0
		for i in m.e_count: n0 += m.e_alive[i]
		m.sk_lv[id] = 1; m.sk_right = id; m._class_skills(); m.cds = [0.0, 0.0, 0.0]; m.pmp = 999.0; m.pmaxmp = 999.0; m.boss["hp"] = m.boss["max"]; m.boss["p"] = c + Vector2(5, 0); m.boss["alive"] = true
		m.use_skill(1, c + Vector2(1, 0)); ck(id + " 始まる", m.g5.busy())
		for f in 150: m.g5.update(0.05); m._update_seqs(0.05); m._rebuild_grid()
		var n1 := 0
		for i in m.e_count:
			if m.e_alive[i] == 1 and m.e_pos[i].distance_to(c) < 17.0: n1 += 1
		print(".. ", id, " 敵 ", n0, "→", n1, " 主 ", snappedf(m.boss["hp"] / m.boss["max"], 0.01), " 仲間 ", m.allies.size())
		if id == "sm_sky": ck("天空神：全滅", n1 == 0 and m.boss["hp"] < m.boss["max"] * 0.8)
		elif id == "sm_valk": ck("戦乙女が来る", m.allies.size() >= 3)
		else: ck(id + " が効く", n1 < n0 * 0.5)
		ck(id + " 終わる・待ち時間", not m.g5.busy() and m.g5.left(id) > 10.0)
		m.cds = [0.0, 0.0, 0.0]; m.use_skill(1, c); ck(id + " 連続では呼べない", not m.g5.busy())
	for cl in m.SkData.TREE: ck(cl + " に召喚", m.SkData.TREE[cl]["ids"].has("sm_sky") and m.SkData.MAXLV[cl].has("sm_sky"))
	m._sk_layout(); ck("技の画面に並ぶ", m.sk_pos.size() == m.sk_ids().size(), [m.sk_cols, m.sk_rows])
	print("FAILS ", F); quit()
