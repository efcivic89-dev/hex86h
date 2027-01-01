extends SceneTree
# オートで長く遊ばせて、止まる敵がいないか・重くないかを見る
var m
func _initialize() -> void: go()
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	for c in ["warrior", "archer"]:
		m.gm["god"]=true; m.booted=true; m.new_game(c); m.title_open=false; if m.story: m.story.visible=false
		m.plvl = 20; m.recalc(); m.auto_mode = 0; m.ppos = m.ppos; m.php = m.pmaxhp
		var idle := {}; var worst := 0.0; var who := ""; var a := Time.get_ticks_usec(); var mx := 0
		for f in 60 * 150:
			var b := Time.get_ticks_usec(); await process_frame; mx = maxi(mx, Time.get_ticks_usec() - b)
			m.php = m.pmaxhp
			if f % 720 == 0 and not m.terr.tops.is_empty():
				var tp: Vector2 = m.terr.tops[(f / 720) % m.terr.tops.size()][0]
				for z in 60:
					var q := tp + Vector2.from_angle(randf() * TAU) * randf_range(6.0, 13.0)
					if m.walkable(q.x, q.y) and m.terr.ground(q) < 0.1 and m.hill.sight(q, tp): m.ppos = q; m.ptarget = q; m.moving = false; break
			if f % 30 == 0 and m.terr.hills:
				for i in m.query(m.ppos, 10.0):
					var h: float = m.hill.rise(m.e_pos[i])
					if m.e_alive[i] == 1 and absf(h) > 0.5 and m.e_spd[i] > 0.1 and not m._los(m.ppos, m.e_pos[i]) and m.hill.sight(m.ppos, m.e_pos[i]) and not m._in_village():
						idle[i] = [idle.get(i, [0, m.e_pos[i]])[0] + 1 if idle.has(i) and idle[i][1].distance_to(m.e_pos[i]) < 0.15 else 0, m.e_pos[i]]
						if idle[i][0] * 0.5 > worst: who = "%s st %s cool %.1f way %d rng %.1f h %.1f stun %.1f d %.1f aik %d" % [m.mon_types[m.e_type[i]], m.hill.st.get(i), float(m.hill.cool.get(i, 0.0)) - m.t_total, m.nv.steps(m.e_pos[i]), m.e_rng[i], h, m.e_stun[i], m.e_pos[i].distance_to(m.ppos), m.e_aik[i]]
						worst = maxf(worst, idle[i][0] * 0.5)
		print("LNG %s fl %d kills %d stat %s 立ちつくし最長 %.1f秒 平均%.1fms 最大%.0fms" % [c, m.floor_no, m.kills, m.hill.stat, worst, (Time.get_ticks_usec() - a) / 9000000.0, mx / 1000.0], who)
	quit()
