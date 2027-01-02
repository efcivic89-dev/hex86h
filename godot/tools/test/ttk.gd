extends SceneTree
# 敵が倒れるまでの手数を測る（同じ強さの階・その階なみの装備）
var m
func w(n: int) -> void:
	for i in n: await process_frame
func _initialize(): go()
func go():
	m = load("res://main.tscn").instantiate(); root.add_child(m); await w(5)
	m.title_open = false; m.gs["scare"] = false; m.gs["ghost"] = false
	for cl in ["warrior", "mage", "archer"]:
		m.new_game(cl); await w(10); m.story.stop(); m.story.visible = false; m.gm["god"] = true
		for a in m.mact.duplicate(): pass
		for fl in [1, 3, 6, 10, 14, 18]:
			m.enter_floor(fl); await w(3)
			m.plvl = int(round(m.area_lvl * 1.15)) + 1
			var pts: int = 5 * (m.plvl - 1)
			m.bonus_str = pts / 2 if cl == "warrior" else 0; m.bonus_dex = pts / 2 if cl == "archer" else 0; m.bonus_ene = pts / 2 if cl == "mage" else 0; m.bonus_vit = pts / 2
			var id: String = m.SkData.TREE[cl]["right"]; m.sk_lv[id] = clampi(m.plvl / 2, 1, 15); m.sk_right = id
			var hps: Array = []
			for i in m.e_count:
				if m.e_alive[i] == 1 and m.e_el[i] == 0: hps.append(m.e_max[i])
			hps.sort()
			var da := 0.0; var ds := 0.0; var N := 6; var hit := 0
			for t in N:
				m.rng.seed = 77 + t
				for s in m.Items.SLOTS: m.eq[s] = m.Items.make(m.rng, m.area_lvl, "magic" if t % 2 == 0 else "rare", s)
				if t == 0 and fl == 1: pass
				m.recalc(); m._class_skills(); m.set_process(false)
				for slot in 2:
					for i in m.e_count: m.e_alive[i] = 0
					m.projs.clear(); m.seqs.clear();
					var i: int = m.spawn_enemy("zombie", m.ppos + Vector2(1.1, 0), 1.0); if i < 0: continue
					m.e_max[i] = 1.0e7; m.e_hp[i] = 1.0e7; m.e_spd[i] = 0.0; m._rebuild_grid()
					for c in 8:
						m.cds = [0.0, 0.0, 0.0]; m.pmp = 9999.0; m.p_freeze = 0.0; m.use_skill(slot, m.e_pos[i])
						for f in 24:
							m._update_effects(1.0 / 30.0); m._update_seqs(1.0 / 30.0)
					if slot == 0: da += (1.0e7 - m.e_hp[i]) / 8.0
					else: ds += (1.0e7 - m.e_hp[i]) / 8.0
			m.set_process(true)
			da /= N; ds /= N; var md: float = hps[hps.size() / 2]; var q1: float = hps[hps.size() / 4]; var q3: float = hps[hps.size() * 3 / 4]
			print("TTK %s 階%d Lv%d(敵%d) HP %.0f/%.0f/%.0f  通常%.0f→%.1f発  技%.0f→%.1f発" % [cl, fl, m.plvl, m.area_lvl, q1, md, q3, da, md / maxf(da, 0.1), ds, md / maxf(ds, 0.1)])
	# 設定の「敵の体力」が、いまいる敵と主にすぐ効くか
	m.enter_floor(3); await w(3); var F := 0; var a: float = m.e_max[5]; var b: float = m.boss["max"]; var d: float = m.e_dmg[5]
	m.gs["ehp"] = 2.0; m._gs_apply(); if absf(m.e_max[5] / a - 2.0) > 0.01 or absf(m.boss["max"] / b - 2.0) > 0.01 or m.e_dmg[5] != d: F += 1
	m._gs_apply(); if absf(m.e_max[5] / a - 2.0) > 0.01: F += 1
	m.gs["ehp"] = 1.0; m._gs_apply(); if absf(m.e_max[5] / a - 1.0) > 0.01: F += 1
	print("FAILS ", F); quit()
