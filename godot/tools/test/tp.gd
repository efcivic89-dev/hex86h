extends SceneTree
var m
var F=0
func w(s): await create_timer(s).timeout
func ck(n,ok,x=""): 
	if not ok: F+=1
	print("OK " if ok else "NG ",n," ",x)
func _initialize() -> void: go()
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	m.title_open=false; m.testing=true; m.ura=true; m.gm["god"]=true; m.gm["one"]=true; m.gs["vmode"]=3; m.set_class("mage")
	for i in 5: await process_frame
	ck("tp on",m.tp_on())
	var T=m.v25.t3
	for f in [1,3,5,9,13,14,18]:
		m.enter_floor(f); m.auto_mode=3
		var bad=0; var k0=m.kills; var p0=m.ppos; var dist=0.0; var last=m.ppos; var badcam=0
		for i in 60*25:
			await process_frame
			dist+=last.distance_to(m.ppos); last=m.ppos
			if not is_finite(T.cpos.x) or T.cur<0.0: bad+=1
			if T.solid(T.cpos) and T.cur>0.3: badcam+=1
		ck("floor %d"%f, bad==0 and m.kills>k0 and dist>20,"kills %d dist %.0f cam in wall frames %d cur %.1f"%[m.kills-k0,dist,badcam,T.cur])
	m.auto_mode=0
	for k in 8:
		m.view_toggle()
		for i in 6: await process_frame
	ck("toggle back",m.tp_on())
	for md in ["cow","ghost","cave"]:
		m.enter_special(md)
		for i in 60: await process_frame
		m.leave_special()
		for i in 10: await process_frame
	ck("special",m.mode=="")
	m.gs["vmode"]=2
	for i in 10: await process_frame
	ck("top cam",absf(m.v25.cyaw)<0.001 and not m.v25.env.fog_enabled and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	print("FAILS ",F); quit()
