extends SceneTree
# 回復職の祝福：味方ぜんたいの強化・倒れても起き上がる・傭兵の癒し手
var m
var F := 0
func ck(n: String, ok: bool, x = "") -> void:
	if not ok: F += 1
	print("OK " if ok else "NG ", n, " ", x)
func w(n: int) -> void:
	for i in n: await process_frame
func cast(id: String):
	m.sk_right = id; m._class_skills(); m.cds = [0.0, 0.0, 0.0]; m.pmp = 999.0; m.pmaxmp = 999.0; m.use_skill(1, m.ppos + Vector2(1, 0))
func _initialize(): go()
func go():
	m = load("res://main.tscn").instantiate(); root.add_child(m); await w(5)
	m.title_open = false; m.gs["scare"] = false; m.gs["tab"] = 1; m.new_game("healer"); await w(20); m.story.stop(); m.story.visible = false
	for c in ["warrior", "healer"]: m.merc_toggle(c)
	m.plvl = 60; await w(5); m.set_process(false)
	var A = m.aid; var a: Dictionary = m.mact[0]; var hl: Dictionary = m.mact[1]; a["p"] = m.ppos + Vector2(2, 0); hl["p"] = m.ppos
	var base := {}
	for k in ["ed", "spellP", "mspd", "aspd", "allres", "crit", "defP", "regen"]: base[k] = float(m.pst.get(k, 0.0))
	var sp0: float = m._pspd()
	for id in ["h_might", "h_wind", "h_rise", "h_all"]:
		ck(id + " が木にある", m.sk_ids().has(id)); m.sk_lv[id] = 3; cast(id); ck(id + " が自分と味方に", m.bufs.has(id) and a.get("pb", {}).has(id))
	m._sk_layout(); ck("全部の技が画面に並ぶ", m.sk_pos.size() == m.sk_ids().size(), [m.sk_pos.size(), m.sk_cols, m.sk_rows])
	ck("移動が速くなる", m._pspd() > sp0 * 1.2, [sp0, m._pspd()])
	ck("傭兵：攻撃・速さ・守り", A.mm(a, "dm") > 1.4 and A.mm(a, "sp") > 1.2 and A.mm(a, "cd") < 0.8 and A.mm(a, "df") < 0.9 and A.mm(a, "rg") > 3.0, a["pm"])
	# 起き上がり
	m._merc_hurt(a, 1.0e9); ck("傭兵が起き上がる", not a["dead"] and float(a["hp"]) > float(a["max"]) * 0.3, a["hp"]); var h0 = a["hp"]; m._merc_hurt(a, 1.0e9); ck("3秒は無敵", a["hp"] == h0); a["gd"] = 0.0; m._merc_hurt(a, 1.0e9); ck("2回目は倒れる", a["dead"])
	var p0: Vector2 = m.ppos; var g0: int = m.gold; m.php = 0.0; m._player_die(); ck("主人公が起き上がる", m.php > m.pmaxhp * 0.3 and m.ppos == p0 and m.p_inv >= 3.0 and m.gold == g0); m.gold = 100; m.php = 0.0; m._player_die(); ck("2回目は村へ", m.gold < 100)
	m.bufs.clear(); m.recalc(); ck("切れたら元に戻る", absf(m._pspd() - sp0) < 0.01)
	A.recv_buff("h_all", 2); ck("もらった強化が効く", float(m.pst.get("mspd", 0.0)) > base["mspd"] + 10.0 and m.stat_icons().list().any(func(e): return e[0] == "h_all"))
	hl["lv"] = 30; var kn: Array = m._merc_known(hl).map(func(s): return s[1]); ck("傭兵の癒し手が覚える", kn.has("rise"), kn)
	a["dead"] = false; a["hp"] = a["max"]; hl["p"] = m.ppos; m.php = m.pmaxhp * 0.4; m.bufs.erase("h_rise")
	hl["scd"] = {}; for k in kn.size(): hl["scd"][k] = 0.0 if kn[k] == "rise" else 99.0
	ck("使う", m._merc_cast(hl, -1, false, m.ppos) and m.bufs.has("h_rise") and a.get("pb", {}).has("h_rise"))
	print("FAILS ", F); quit()
