extends SceneTree
# 高低差の狩り
var m; var F := 0
func w(s):
	for i in int(s * 60.0): await process_frame
func ck(c, t):
	if not c: F += 1
	print("%s %s" % ["OK" if c else "NG", t])
func clear():
	for i in m.e_count: m.e_alive[i] = 0
	m.hill.st.clear(); m.hill.cool.clear(); m.hill.nx.clear(); m.eprojs.clear(); m.projs.clear(); m.corpses.clear(); m.allies.clear()
	m._grid_build() if m.has_method("_grid_build") else null
func _initialize() -> void: go()
func spot() -> Array:      # 上と下で、崖をはさんで見える組
	for tp in m.terr.tops:
		for k in 48:
			var u := Vector2.from_angle(float(k) * TAU / 48.0)
			var top := Vector2.ZERO; var c := false
			for r in range(1, 60):
				var q: Vector2 = Vector2(tp[0]) + u * float(r) * 0.3
				if m.hill.cliff(q.x, q.y): c = true
				elif m.walkable(q.x, q.y):
					if not c: top = q
					elif m.terr.ground(q) < 0.1:
						var lo := q + u * 2.0
						if top != Vector2.ZERO and m.walkable(lo.x, lo.y) and m.terr.ground(top) - m.terr.ground(lo) > 0.8 and lo.distance_to(top) < 7.0 and m.hill.sight(top, lo) and not m._los(top, lo): return [top, lo]
						break
				else: break
	return []
func sp(t, p):
	var i: int = m.spawn_enemy(t, p, 1.0, null, -1); m.e_hp[i] = 9e5; m.e_max[i] = 9e5; m.e_aik[i] = 0; m.e_tr[i] = null; return i
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await w(0.3)
	m.gm["god"]=true; m.booted=true; m.new_game("warrior"); m.title_open=false; if m.story: m.story.visible=false
	m.acfg["mauto"]=false; await w(0.5)
	var S := spot()
	ck(m.terr.hills, "丘がある %d" % m.terr.tops.size()); ck(S.size() == 2, "上と下の組 %s" % [S])
	ck(m.hill.bells.size() > 0, "鐘 %d" % m.hill.bells.size())
	for md in ["melee", "ranged"]:
		var got := {}
		for tr in 6:
			clear(); m.ppos = S[1]; m.ptarget = S[1]; m.moving = false; await w(0.1)
			var ids := []
			for k in 3:
				var q: Vector2 = S[0] + Vector2.from_angle(k * 2.1) * 0.4
				ids.append(sp("skeleton" if md == "melee" else "archer", q if m.walkable(q.x, q.y) else S[0]))
			var t := 0.0; var seen := {}; var shots := 0
			while t < 14.0:
				await w(0.1); t += 0.1
				for i in ids: if m.hill.st.has(i): seen[String(m.hill.st[i]["k"])] = true
				for e in m.eprojs: if e.has("hi"): shots += 1
				var near := 0
				for i in ids: if m.e_pos[i].distance_to(m.ppos) < 2.2: near += 1
				if (md == "melee" and near == 3) or shots > 3: break
			got[tr] = "%.1f秒 %s 弾%d" % [t, seen.keys(), shots]
			if md == "melee": ck(t < 13.9, "近接3体が降りてくる " + got[tr])
			else: ck(shots > 0 or t < 13.9, "射手 " + got[tr])
	# 主人公が上、敵が下
	clear(); m.ppos = S[0]; m.ptarget = S[0]; await w(0.1); var a = sp("zombie", S[1]); var t := 0.0
	while t < 14.0 and m.e_pos[a].distance_to(m.ppos) > 2.0: await w(0.1); t += 0.1
	ck(t < 13.9, "下から這い登ってくる %.1f秒" % t)
	# 鎖
	clear(); m.ppos = S[1]; m.ptarget = S[1]; await w(0.1); a = sp("brute", S[0]); m.hill.ch_cd = 0.0; await w(0.1)
	var h0: float = m.e_hp[a]; ck(m.hill.chain(S[0]), "鎖を投げる"); await w(1.0)
	ck(m.e_pos[a].distance_to(m.ppos) < 2.0 and m.e_stun[a] > 0.0, "足もとへ落ちる %.1f 気絶%.1f 傷%.0f" % [m.e_pos[a].distance_to(m.ppos), m.e_stun[a], h0 - m.e_hp[a]])
	# 弓：下から上は半分、上から下は1.25
	m.pst["wt"] = "bow"; clear(); a = sp("zombie", S[0]); ck(m.hill.aim_ok(S[0]), "弓なら崖の上を狙える"); ck(m.hill.edge(a) == 0.5, "下から上 0.5"); ck(m.hill.st.has(a), "撃たれた敵が動く")
	m.projs.append({"p": S[1], "v": (S[0] - S[1]).normalized() * 14.0, "life": 1.5, "dmg": 100.0, "r": 0.8, "pierce": 0, "hit": {}, "boom": 0.0, "col": Color.WHITE, "line": true}); m.e_spd[a] = 0.0; m.hill.st.clear(); h0 = m.e_hp[a]; await w(1.0); ck(m.e_hp[a] < h0, "矢が崖をこえて当たる %.0f" % (h0 - m.e_hp[a]))
	m.ppos = S[0]; a = sp("zombie", S[1]); ck(m.hill.edge(a) == 1.25, "上から下 1.25"); m.recalc()
	# 鐘
	clear(); var b = m.hill.bells[0]; var n0: int = m.ground.size(); m.ppos = b["p"]; m.ptarget = b["p"]; m.acfg["pet"] = false; await w(2.2); ck(not b["on"] and m.ground.size() + 0 >= n0, "鐘を鎮める"); await w(3.0)
	m.hill.ft = 0.0; m.ppos = S[1]; m.ptarget = S[1]; await w(0.2); ck(m.hill.fs.has("life"), "足音が始まる"); await w(16.0); ck(not m.hill.fs.has("life"), "足音が終わる")
	print("stat ", m.hill.stat); print("FAILS %d" % F); quit()
