extends SceneTree
var m
func w(n: int) -> void:
	for i in n: await process_frame
func _initialize(): go()
func go():
	m = load("res://main.tscn").instantiate(); root.add_child(m); await w(5)
	m.title_open = false; m.gs["scare"] = false; m.new_game("warrior"); await w(20); m.story.stop(); m.story.visible = false; m.gm["god"] = true
	for n in [0.7, 1.0]:
		m.gs["mnum"] = n; m.enter_floor(8); await w(10); m.set_process(false)
		var best := Vector2.ZERO; var bn := 0
		for i in range(0, m.e_count, 3):
			var c := 0
			for j in range(0, m.e_count): if m.e_pos[j].distance_squared_to(m.e_pos[i]) < 196.0: c += 1
			if c > bn: bn = c; best = m.e_pos[i]
		m.ppos = best; m.ptarget = best; m._rebuild_grid(); var t := Time.get_ticks_usec()
		for f in 200:
			m.p_freeze = 0.0; m._update_enemies(1.0 / 60.0); m._boss_rest(1.0 / 60.0); m.f5.tick(1.0 / 60.0)
			if f % 3 == 0: m._rebuild_grid()
		print("PF n=", m.e_count, " 近く", bn, " 1コマ ", (Time.get_ticks_usec() - t) / 200, " us"); m.set_process(true)
	quit()
