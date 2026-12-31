extends SceneTree
# 直線では近いのに、歩くとひどく遠回りの宝箱を1つだけ置く。行き来を始めないか
func _initialize(): go()
func go():
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	for k in 5: await process_frame
	m.title_open=false; m.testing=true; m.ura=true; m.gm["god"]=true; m.gs["autoq"]=false
	var tot := 0
	for run in 8:
		seed(run+1); m.rng.seed=run+1
		m.enter_floor([6,3,5,9][run%4]); m.auto_mode=3
		for i in m.e_count: m.e_alive[i]=0
		m.boss["alive"]=true
		await process_frame
		var cells: Array=[]
		for y in range(3,m.MH-3):
			for x in range(3,m.MW-3):
				if m.walkable(x+0.5,y+0.5) and not Rect2(m.vrect).grow(8).has_point(Vector2(x,y)): cells.append(Vector2(x+0.5,y+0.5))
		var best := 0; var A := Vector2.ZERO; var B := Vector2.ZERO
		for q in 3000:
			var a: Vector2=cells[m.rng.randi()%cells.size()]; var b: Vector2=cells[m.rng.randi()%cells.size()]
			var d := a.distance_to(b)
			if d<14.0 or d>20.0: continue
			var l: int = m.nv.path(a,b,false).size()
			if l>best: best=l; A=a; B=b
		m.wobjs.clear(); m.wobjs.append({"kind":"chest","p":B,"open":false})
		m.ground.clear(); m.loot.clear()
		m.ppos=A; m.ptarget=A; m.moving=false
		var sw := 0; var last := ""; var opened := -1; var mx := 0.0
		for t in 60*110:
			await process_frame
			for i in m.e_count: m.e_alive[i]=0
			m.php=m.pmaxhp
			var n: String=m.au_note
			if n!=last and (n=="宝箱へ" or n=="探索中") and last!="": sw+=1
			if n=="宝箱へ" or n=="探索中": last=n
			if opened<0 and m.wobjs[0]["open"]: opened=t/60
		print("run ",run," road=",best," straight=",snappedf(A.distance_to(B),0.1)," switches=",sw," opened@",opened)
		tot+=sw
	print("SWITCH ",tot); quit()
