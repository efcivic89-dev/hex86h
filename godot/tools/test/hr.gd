extends SceneTree
# 1.5: 馬車の場面を最後まで／途中で飛ばす／音
var m; var F := 0
func w(s): await create_timer(s).timeout
func ck(c, t):
	if not c: F += 1
	print("%s %s" % ["OK" if c else "NG", t])
func _initialize() -> void: go()
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	m.gm["god"]=true; m.booted=true; m.new_game("warrior"); m.title_open=false; if m.story: m.story.visible=false
	for s in ["neigh0","neigh1","neigh2","snort0","snort2","hfire0","hfire1","hoof0","hgal0","hgal2"]: ck(m.snd.st(s) != null, "音 " + s)
	for q in 3:
		m.ppos = m._safe_pos(m.village_c + Vector2(16, 1.5)); m.ptarget = m.ppos; await w(2.0)
		ck(m.v25.stage.hell != null and is_instance_valid(m.v25.stage.hell.root), "村に馬車")
		m._coach_go(); var a: float = m.coach_t
		if q > 0:
			await w([0, 1.5, 6.5][q])
			var e := InputEventMouseButton.new(); e.button_index = 1; e.pressed = true; m._unhandled_input(e)
		var z := 0.0
		while m.coach_t >= 0.0 and z < 25.0: await w(0.2); z += 0.2
		ck(m.coach_t < 0.0 and m.coach_show == null and m.ppos.distance_to(m.boss_c) < 25.0, "着いた %.1f秒 主まで%.1f" % [z, m.ppos.distance_to(m.boss_c)])
		ck(m.v25.sub.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "元の画面にもどる")
	print("FAILS %d" % F); quit()
