import re
p='main.gd'; s=open(p).read()
def rep(a,b,n=1):
    global s
    assert s.count(a)>=1,(a[:80],s.count(a)); s=s.replace(a,b,n)
def cut(start,end):   # start関数の頭から end の直前まで
    i=s.index(start); j=s.index(end,i); return i,j

# ---------- 護衛の経路 ----------
i,j=cut('## 壁や建物をよける道を探す（幅優先探索）。次に向かう中継点を返す','func _merc_step(')
s=s[:i]+'''# 主人公までの道のり（マス数）を1回の探索で全員分まとめて求める。護衛・敵が共有して使う
var ff := PackedInt32Array()      # 各マスから主人公までの歩数（-1=未到達）
var ff_seen := PackedInt32Array() # 前回書き込んだマス（消去用）
var ff_cell := Vector2i(-9999, -9999)
var ff_ser := -1
var ff_t := 0.0
const FF_MAX := 5200

func _ff_update(dt: float) -> void:
	ff_t -= dt
	var pc := Vector2i(int(floor(ppos.x)), int(floor(ppos.y)))
	if pc == ff_cell and ff_ser == map_serial and ff_t > 0.0 and ff.size() == MW * MH:
		return
	if ff.size() != MW * MH or ff_ser != map_serial:
		ff.resize(MW * MH)
		ff.fill(-1)
	else:
		for c0 in ff_seen:
			ff[c0] = -1
	ff_seen.clear()
	ff_cell = pc
	ff_ser = map_serial
	ff_t = 1.0
	if pc.x < 1 or pc.y < 1 or pc.x >= MW - 1 or pc.y >= MH - 1:
		return
	# 護衛のいるマスまで届いたら（少し余分に広げて）打ち切る
	var need := {}
	for m in mact:
		if not m["dead"]:
			var mp: Vector2 = m["p"]
			need[int(floor(mp.y)) * MW + int(floor(mp.x))] = true
	var st := pc.y * MW + pc.x
	ff[st] = 0
	ff_seen.append(st)
	var head := 0
	var stop_d := 100000
	while head < ff_seen.size() and head < FF_MAX:
		var cur := ff_seen[head]
		head += 1
		var d := ff[cur]
		if d > stop_d:
			break
		if need.has(cur):
			need.erase(cur)
		if need.is_empty() and stop_d == 100000:
			stop_d = maxi(d + 3, 14)
		for o in [1, -1, MW, -MW]:
			var ni: int = cur + o
			if ni < 0 or ni >= ff.size() or ff[ni] != -1 or map[ni] != 1 or blk.has(ni):
				continue
			ff[ni] = d + 1
			ff_seen.append(ni)

func _ff_at(p: Vector2) -> int:
	var ix := int(floor(p.x))
	var iy := int(floor(p.y))
	if ff.size() != MW * MH or ix < 0 or iy < 0 or ix >= MW or iy >= MH:
		return -1
	return ff[iy * MW + ix]

## 体の幅を考えて、まっすぐ歩いて行けるか（角に肩がぶつからないか）
func _los_wide(a: Vector2, b: Vector2, w: float = 0.29) -> bool:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return true
	var u := d / l
	var sd := Vector2(-u.y, u.x) * w
	var k := int(l / 0.3) + 1
	for i in range(1, k + 1):
		var q := a + d * (float(i) / float(k))
		if not walkable(q.x + sd.x, q.y + sd.y) or not walkable(q.x - sd.x, q.y - sd.y) or not walkable(q.x, q.y):
			return false
	return true

## 主人公へ向かう道のうち、まっすぐ見通せる一番先の点を返す。道がなければ ZERO
func _ff_wp(from: Vector2) -> Vector2:
	var ix := int(floor(from.x))
	var iy := int(floor(from.y))
	var d := _ff_at(from)
	if d < 0:
		return Vector2.ZERO
	var best := Vector2(float(ix) + 0.5, float(iy) + 0.5)
	var c := iy * MW + ix
	var misses := 0
	for q in 14:
		if d <= 0:
			break
		var nx := -1
		for o in [1, -1, MW, -MW]:
			var ni: int = c + o
			if ni >= 0 and ni < ff.size() and ff[ni] == d - 1:
				nx = ni
				break
		if nx < 0:
			break
		c = nx
		d -= 1
		var pt := Vector2(float(c % MW) + 0.5, float(c / MW) + 0.5)
		if _los_wide(from, pt):
			best = pt
			misses = 0
		else:
			misses += 1
			if misses >= 4:
				break
	return best

'''+s[j:]

i,j=cut('func _merc_step(','## 傭兵の装備の強さ（点数の合計）')
s=s[:i]+'''## 護衛を1歩進める。exact=true は経路どおり（角で首を振らない）
func _merc_step(a: Dictionary, dir: Vector2, spd: float, dt: float, exact: bool = false) -> void:
	var ap: Vector2 = a["p"]
	var p0 := ap
	if not _merc_ok(ap):
		# 壁に寄りすぎていたら、いちばん近い自由な場所へそっと戻す
		var done := false
		for rr in [0.08, 0.16, 0.3, 0.45, 0.7, 1.0]:
			for k in 16:
				var q: Vector2 = ap + Vector2.from_angle(float(k) / 16.0 * TAU) * rr
				if _merc_ok(q):
					ap = ap.move_toward(q, maxf(spd * dt, 0.06))
					done = true
					break
			if done:
				break
	else:
		var left := spd * dt
		# 速いときは細かく刻んで壁抜け・引っかかりを防ぐ
		while left > 0.0:
			var stp := minf(left, 0.14)
			left -= stp
			var moved := false
			for ang in ([0.0, 0.35, -0.35] if exact else [0.0, 0.6, -0.6, 1.2, -1.2]):
				var v: Vector2 = dir.rotated(ang) * stp
				var np: Vector2 = ap + v
				if _merc_ok(np):
					ap = np
					moved = true
					break
				if absf(v.x) > stp * 0.25 and _merc_ok(Vector2(np.x, ap.y)):
					ap.x = np.x
					moved = true
					break
				if absf(v.y) > stp * 0.25 and _merc_ok(Vector2(ap.x, np.y)):
					ap.y = np.y
					moved = true
					break
			if not moved:
				break
	a["p"] = ap
	a["mv"] = 1 if ap.distance_to(p0) > spd * dt * 0.2 else 0

## 敵のそばや壁の中を避けて、主人公のすぐ近くの空いた場所を返す（呼び寄せ用）
func _merc_free_near(k: int) -> Vector2:
	var bk := (-last_dir).angle()
	for r in [1.4, 1.0, 2.0, 0.6]:
		for o in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]:
			var q: Vector2 = ppos + Vector2.from_angle(bk + o + float(k) * 0.3) * r
			if _merc_ok(q) and _los(ppos, q):
				return q
	return ppos

func _merc_recall(a: Dictionary, k: int) -> void:
	a["p"] = _merc_free_near(k)
	a["stk"] = 0.0
	a["far"] = false
	a["wpt"] = 0.0
	mtp += 1
	add_ring(a["p"], 1.4, 0.4, Color(0.7, 0.9, 1.0))

'''+s[j:]

# ---------- _update_mercs の移動部分 ----------
rep('''func _update_mercs(dt: float) -> void:
''','''func _update_mercs(dt: float) -> void:
	if not mact.is_empty():
		_ff_update(dt)
''')
rep('''		if ap.distance_to(ppos) > 28.0:
			a["p"] = _safe_pos(ppos + Vector2(1.5, 1.0))
			ap = a["p"]
''','''		var mi := mact.find(a)
		var pdist := _ff_at(ap)          # 道のり（壁を回り込んだ距離）
		var crow := ap.distance_to(ppos)
		if crow > 28.0 or pdist > 60:
			_merc_recall(a, mi)
			ap = a["p"]
			pdist = _ff_at(ap)
			crow = ap.distance_to(ppos)
		# はぐれたら戦いを切り上げて合流を優先し、近くまで戻ったら戦いに戻る
		var road: float = float(pdist) if pdist >= 0 else 99.0
		if road > 9.0 or (road > 5.5 and moving):
			a["far"] = true
		elif road < 3.5:
			a["far"] = false
''')
rep('''		for e in query(ap, 10.0):
			var d: float = e_pos[e].distance_to(ap)
			if d < td:
				td = d
				tgt = e
''','''		if not bool(a.get("far", false)):
			# 壁の向こうの敵や、主人公から離れすぎた敵は追わない（調べるのは0.2秒おき）
			a["tgt_t"] = float(a.get("tgt_t", 0.0)) - dt
			var keep: int = int(a.get("tgt", -1))
			if float(a["tgt_t"]) > 0.0 and keep >= 0 and keep < e_count and e_alive[keep] == 1 and e_pos[keep].distance_to(ap) < 10.0:
				tgt = keep
				td = e_pos[keep].distance_to(ap)
			elif float(a["tgt_t"]) <= 0.0:
				a["tgt_t"] = 0.2 + 0.03 * float(mi)
				for e in query(ap, 9.0):
					var d: float = e_pos[e].distance_to(ap)
					if d < td and e_pos[e].distance_to(ppos) < 9.5 and _los(ap, e_pos[e]):
						td = d
						tgt = e
				a["tgt"] = tgt
''')
rep('''			if bd < td and bd < 12.0:
				tboss = true''','''			if bd < td and bd < 12.0 and not bool(a.get("far", false)) and _los(ap, boss["p"]):
				tboss = true''')
rep('''				_merc_step(a, dv / maxf(td, 0.01), 5.2, dt)
				ap = a["p"]''','''				_merc_step(a, dv / maxf(td, 0.01), maxf(6.0, _pspd() * 1.1), dt)
				ap = a["p"]''')
i=s.index('			# 隊列：傭兵ごとに主人の周りの別々の持ち場へ'); j=s.index('	# 傭兵どうしが重ならないよう押し合う',i)
s=s[:i]+'''			_merc_follow(a, mi, dt)
'''+s[j:]
rep('''				if walkable(q1.x, q1.y):
					m1["p"] = q1
				if walkable(q2.x, q2.y):
					m2["p"] = q2
''','''				if _merc_ok(q1) and _los(m1["p"], q1):
					m1["p"] = q1
				if _merc_ok(q2) and _los(m2["p"], q2):
					m2["p"] = q2
''')
rep('			if dd2 < 1.3:\n','			if dd2 < 0.95:\n')
rep("else Vector2(1, 0.3).normalized()) * (1.3 - dd2) * 0.5","else Vector2(1, 0.3).normalized()) * (0.95 - dd2) * minf(0.5, dt * 6.0)")
rep('func _draw_mercs(n: Node2D) -> void:','''## 主人公についていく：広い所では周りの持ち場へ、通路や迷路では道なりに後ろへ並ぶ
func _merc_follow(a: Dictionary, mi: int, dt: float) -> void:
	var ap: Vector2 = a["p"]
	var road := _ff_at(ap)
	var ps := _pspd()
	if road < 0:
		# 道が見つからない（閉じ込められた等）：少し待って呼び寄せる
		a["stk"] = float(a.get("stk", 0.0)) + dt
		if float(a["stk"]) > 0.8:
			_merc_recall(a, mi)
		return
	var crow := ap.distance_to(ppos)
	var dist := maxf(float(road), crow)
	var clear := crow < 9.0 and _los_wide(ap, ppos)
	var goal := ppos
	var hold := 1.1 + 0.75 * float(mi)      # 通路で並ぶときの間隔
	if clear:
		# 見通せる：持ち場（主人公の進む向きの斜め後ろ）へ
		var bk := (-last_dir).angle()
		var slot: Vector2 = ppos + Vector2.from_angle(bk + [0.75, -0.75, 0.0, 1.5, -1.5, 0.35, -0.35][mi % 7]) * (1.7 + 0.5 * float(mi / 3))
		if _merc_ok(slot) and _los(ppos, slot) and _los_wide(ap, slot):
			goal = slot
			hold = 0.25
			dist = ap.distance_to(slot)
		else:
			dist = crow
	# 動き出し・止まりに差をつけて、足踏みやガタつきを防ぐ
	var going: bool = bool(a.get("go", false))
	if going and dist < hold:
		going = false
	elif not going and dist > hold + (0.9 if not moving else 0.35):
		going = true
	a["go"] = going
	if not going:
		a["stk"] = 0.0
		return
	var wp := goal
	if not clear:
		a["wpt"] = float(a.get("wpt", 0.0)) - dt
		var w0: Vector2 = a.get("wp", Vector2.ZERO)
		if float(a["wpt"]) <= 0.0 or w0 == Vector2.ZERO or w0.distance_to(ap) < 0.2:
			a["wpt"] = 0.12
			a["wp"] = _ff_wp(ap)
		wp = a["wp"]
		if wp == Vector2.ZERO:
			return
	var dv := wp - ap
	var l := dv.length()
	if l < 0.02:
		a["wpt"] = 0.0
		return
	# 離れるほど速く走って追いつく（最大で主人公の約2倍）
	var lead := maxf(crow, float(road)) - 2.0
	var spd: float = maxf(ps, 5.5) * (1.08 + clampf(lead / 5.0, 0.0, 1.0) * 0.95)
	if clear:
		spd = minf(spd, maxf(2.2, l * 6.0))
	_merc_step(a, dv / l, minf(spd, l / maxf(dt, 0.001)), dt, true)
	var np: Vector2 = a["p"]
	var mvv := np - ap
	if mvv.length() > 0.004:
		var fd: Vector2 = Vector2(a.get("fd", mvv.normalized())).lerp(mvv.normalized(), 1.0 - exp(-14.0 * dt))
		if fd.length() > 0.01:
			a["fd"] = fd
			a["face"] = (iso(np + fd.normalized()) - iso(np)).angle()
	# 進めない時間を数え、2.5秒続いたら呼び寄せる
	if mvv.length() < spd * dt * 0.25 and l > 0.3:
		a["stk"] = float(a.get("stk", 0.0)) + dt
		if float(a["stk"]) > 2.5:
			_merc_recall(a, mi)
	else:
		a["stk"] = maxf(0.0, float(a.get("stk", 0.0)) - dt * 2.0)

func _draw_mercs(n: Node2D) -> void:''')

# ---------- HP上限 ----------
rep('var ht := "%d / %d" % [maxi(0, int(ceil(main.e_hp[ti]))), int(main.e_max[ti])]','var ht := "%d / %d" % [maxi(0, int(ceil(minf(main.e_hp[ti], main.e_max[ti])))), int(ceil(main.e_max[ti]))]')

# ---------- 敵：重ならない・角で止まらない ----------
rep('''			elif l2 < a2 and l2 > 0.6:
				var l := sqrt(l2)
				var nx := p.x + d.x / l * sp * sdt
				var ny := p.y + d.y / l * sp * sdt
				if walkable(nx, p.y) and not in_vr(Vector2(nx, p.y)):
					p.x = nx
				if walkable(p.x, ny) and not in_vr(Vector2(p.x, ny)):
					p.y = ny
				e_pos[i] = p
				e_face[i] = d.angle()
				e_mv[i] = 1
			elif l2 <= 0.6:''','''			elif l2 < a2 and l2 > E_REACH2:
				var l := sqrt(l2)
				var u := d / l
				# 味方どうしの押し合い：前がふさがっていたら左右に回り込んで囲む
				var sep := _e_sep(i, p)
				if sep != Vector2.ZERO:
					u = (u + sep * 1.15)
					u = u.normalized() if u.length() > 0.05 else d.orthogonal() / l
				var p0 := p
				var nx := p.x + u.x * sp * sdt
				var ny := p.y + u.y * sp * sdt
				if walkable(nx, p.y) and not in_vr(Vector2(nx, p.y)):
					p.x = nx
				if walkable(p.x, ny) and not in_vr(Vector2(p.x, ny)):
					p.y = ny
				e_pos[i] = p
				e_face[i] = lerp_angle(e_face[i], d.angle(), 0.5)
				e_mv[i] = 1 if p.distance_squared_to(p0) > 0.000001 else 0
			elif l2 <= E_REACH2:
				# 殴れる距離でも、重なっている分は少しずつ離れる
				var sep2 := _e_sep(i, p)
				if sep2 != Vector2.ZERO:
					var q2 := p + sep2 * 1.6 * sdt
					if walkable(q2.x, q2.y) and not in_vr(q2):
						e_pos[i] = q2
						p = q2
						d = (Vector2(tm["p"]) if tm != null else ppos) - p''')
rep('func _update_enemies(dt: float) -> void:','''const E_REACH2 := 1.1     # 近接の敵が殴り始める距離の2乗
const E_SEP := 0.78        # 敵どうしの間隔

## 近くの仲間から離れる向き（重なり防止）。調べるのは多くても6体まで
func _e_sep(i: int, p: Vector2) -> Vector2:
	var out := Vector2.ZERO
	var gx := clampi(int(p.x / GC), 0, g_w - 1)
	var gy := clampi(int(p.y / GC), 0, g_w - 1)
	var n := 0
	var x1 := clampi(int((p.x + (E_SEP if fposmod(p.x, GC) > GC * 0.5 else -E_SEP)) / GC), 0, g_w - 1)
	var y1 := clampi(int((p.y + (E_SEP if fposmod(p.y, GC) > GC * 0.5 else -E_SEP)) / GC), 0, g_w - 1)
	for cy in ([gy] if y1 == gy else [gy, y1]):
		for cx in ([gx] if x1 == gx else [gx, x1]):
			var k := g_head[cy * g_w + cx]
			while k != -1 and n < 6:
				if k != i and e_alive[k] == 1:
					var v := p - e_pos[k]
					var l := v.length()
					if l < E_SEP:
						n += 1
						if l < 0.02:
							v = Vector2.from_angle(float(i) * 2.399)
							l = 1.0
						out += v / l * (1.0 - minf(l, E_SEP) / E_SEP)
				k = g_next[k]
	return out.limit_length(1.0)

func _update_enemies(dt: float) -> void:''')
open(p,'w').write(s)
