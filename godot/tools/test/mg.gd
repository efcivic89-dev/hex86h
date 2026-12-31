extends SceneTree
# 傭兵の装備：わたす・外す・保存・読み込み・画面の押し方
var m; var F := 0
func ck(c, t): 
	if not c: F += 1
	print("OK " if c else "NG ", t)
func w(s): await create_timer(s).timeout
func _initialize() -> void: go()
func key(k):
	var e := InputEventKey.new(); e.keycode = k; e.pressed = true; root.push_input(e); await w(0.15)
func click(p):
	for d in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = 1; e.pressed = d; e.position = p; root.push_input(e, true); await w(0.1)
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await w(1.0)
	m.gm["god"] = true; m.booted = true; m.new_game("warrior"); m.title_open = false; m.acfg["equip"] = false
	await w(0.5)
	if m.story != null and m.story.visible: m.story.visible = false
	m.merc_on = ["samurai"]; m._merc_spawn_all()
	for i in 60: m.bag[i] = m.Items.make(m.rng, 20, "rare")
	var hp0: float = m.mact[0]["max"]
	await key(KEY_M); ck(m.merc_open and m.shared_ui(), "M で開く")
	await w(0.3)
	m.ph.tab["merc"] = 1; await w(0.2)
	var n := 0
	for i in 60:
		if m.merc_can("samurai", m.bag[i]):
			m.merc_give("samurai", i); n += 1
	ck(n > 5, "わたせる物 %d" % n)
	var g: Dictionary = m.merc_gear["samurai"]
	ck(g.size() >= 5, "装備 %s" % [g.keys()])
	ck(float(m.mact[0]["max"]) > hp0, "強くなる %.0f>%.0f" % [m.mact[0]["max"], hp0])
	ck(not m.acfg["mauto"], "手で選んだら自動を止める")
	var nm = g["armor"]["name"] if g.has("armor") else ""
	m.save_game()
	var sv: Dictionary = m._read_save(false)
	ck(sv.get("mg", {}).get("samurai", {}).size() == g.size(), "保存される")
	m.merc_gear = {}; m.apply_save(sv); await w(0.5)
	ck(nm == "" or m.merc_gear["samurai"]["armor"]["name"] == nm, "読み込みで戻る")
	ck(is_same(m.mact[0]["eqm"], m.merc_gear["samurai"]), "仲間が着ている")
	var a := g.keys().size(); var b0: int = m.bag.count(null)
	m.merc_take("samurai", m.merc_gear["samurai"].keys()[0])
	ck(m.bag.count(null) == b0 - 1 and m.merc_gear["samurai"].size() == a - 1, "外すと持ち物に戻る")
	m.merc_open = true; await w(0.3)
	# 名簿の2人目を押す → 雇うボタン
	var od: Array = m.Heroes.ORDER
	await click(m.ph.R(60, 78 + 14 + 4 + 78 + 30, 0, 0).position); ck(m.ph.mc_i == od[1], "名簿を押す " + m.ph.mc_i)
	await key(KEY_ESCAPE); ck(not m.merc_open, "Esc で閉じる")
	m.new_game("mage"); ck(m.merc_gear.is_empty(), "新しい冒険では空")
	print("FAILS ", F); quit()
