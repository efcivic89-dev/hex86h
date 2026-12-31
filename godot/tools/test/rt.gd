extends SceneTree
var m
func _initialize() -> void: go()
func go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	m.title_open=false; m.testing=true; m.gm["god"]=true
	var tot=0; var arr=0; var stk=0
	for f in [1,5,9,13,14,17]:
		m.enter_floor(f); m.auto_mode=0
		for i in 5: await process_frame
		var tried=0
		var rg=RandomNumberGenerator.new(); rg.seed=f
		for tr in 60:
			if tried>=4: break
			var c=rg.randi()%m.e_count
			if m.e_alive[c]!=1: continue
			# 敵のそばで、見えない・遠回りの場所に自分を置く
			var found=Vector2.ZERO
			for k in 60:
				var q=m.e_pos[c]+Vector2.from_angle(rg.randf()*TAU)*rg.randf_range(4,10)
				if not m._los_wide(q,q+Vector2(0.01,0)) or not m.walkable(q.x,q.y) or m._los(q,m.e_pos[c]): continue
				var pa=m.nv.path(m.e_pos[c],q,false)
				if pa.size()>14 and pa.size()<45: found=q; break
			if found==Vector2.ZERO: continue
			tried+=1
			m.ppos=found; m.ptarget=found; m.moving=false
			var ids=[]; for e in m.query(m.ppos,12.0):
				if m.e_alive[e]==1 and not m._los(m.ppos,m.e_pos[e]): ids.append(e)
			var last={}; var st={}; var done={}
			for e in ids: last[e]=m.e_pos[e]; st[e]=0
			for t in 60*14:
				await process_frame
				m.php=m.pmaxhp; m.ppos=found; m.moving=false
				if t%30==29:
					for e in ids:
						if done.has(e) or m.e_alive[e]!=1: continue
						if m._los(m.ppos,m.e_pos[e]) : done[e]=t/60.0; continue
						if m.e_pos[e].distance_to(last[e])<0.12: st[e]+=1
						last[e]=m.e_pos[e]
			var ms=0; for e in ids: ms+=st[e]
			tot+=ids.size(); arr+=done.size(); stk+=ms
			var far=[]
			for e in ids:
				if not done.has(e): far.append("%s s%d v%.1f st%d"%[m.mon_types[m.e_type[e]],m.nv.steps(m.e_pos[e]),m.e_spd[e],st[e]])
			var pr=0
			for e in ids:
				if not done.has(e) and st[e]>12 and pr<4:
					pr+=1
					var pp=m.e_pos[e]; var u=m.nv.way(pp)
					print("   ",m.mon_types[m.e_type[e]]," p ",pp," l %.1f"%pp.distance_to(m.ppos)," steps ",m.nv.steps(pp)," ff ",m._ff_at(pp)," way ",u," sep ",m._e_sep(e,pp)," nb ",m.query(pp,1.2).size()," aik ",m.e_aik[e]," stun %.1f slow %.1f"%[m.e_stun[e],m.e_slow[e]]," bk ",m.tac.f_bk[e]," see ",m.tac.f_see[e]," tg ",m.tac.f_tg[e]," wk ",m.walkable(pp.x,pp.y)," vr ",m.in_vr(pp))
			print("f",f," foes ",ids.size()," see ",done.size()," stuckhalfsec ",ms," ",far.slice(0,5))
	print("TOTAL ",tot," arrive ",arr," stuck ",stk)
	quit()
