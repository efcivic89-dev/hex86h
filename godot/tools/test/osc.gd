extends SceneTree
# オートが同じ所を行き来していないか：行き先の表示の切り替わりと、20秒間の動いた範囲を見る
func _initialize(): go()
func go():
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	for k in 5: await process_frame
	m.title_open=false; m.testing=true; m.ura=true; m.gm["god"]=true; m.gs["autoq"]=false
	m._ura_first(); m.ura_open=false; m.auto_best(true)
	var bad := 0
	for run in int(OS.get_environment("RUNS")):
		seed(run+1); m.rng.seed=run+1
		var f: int = [6,3,5,9,6,12,6,14][run%8]
		m.enter_floor(f); m.auto_mode=3
		m.ev_t = 99999.0 if "ev_t" in m else 0.0
		var sw := 0; var last := ""; var hist: Array=[]; var worst := 0; var loops := 0; var ex0 := 0; var ch0: int = m.chests_n
		for t in 60*150:
			await process_frame
			if m.floor_no != f: break
			if t%6==0:
				var n: String = m.au_note
				if n != last and n in ["宝箱へ","祠へ","探索中"] and last in ["宝箱へ","祠へ","探索中"]: hist.append([t, m.ppos])
				last = n
				while hist.size()>0 and t-int(hist[0][0])>60*20: hist.pop_front()
				worst = maxi(worst, hist.size())
				if hist.size()>=8:
					loops += 1; hist.clear()
		var e := 0
		for v in m.expl: e += int(v!=0)
		print("run ",run," f",f," loops=",loops," worst=",worst," chests=",m.chests_n-ch0," expl=",e," end f",m.floor_no)
		bad += loops
	print("LOOPS ", bad); quit()
