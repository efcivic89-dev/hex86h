import sys
p=sys.argv[1]; s=open(p).read()
if 'func _t_goto' in s: sys.exit()
s=s.replace('''func _run_script() -> void:
''','''## 自動テスト：主を目指して迷宮を歩き、護衛がついて来られたかを数える（--do="1:goto:0,0" / 敵なしは NOE=1）
var tg_on := false
var tg_leg := 0
var tg_n := 0
var tg_far := 0
var tg_max := 0.0
var tg_stop := 0
var tg_last := {}
func _t_goto() -> void:
	php = pmaxhp
	if OS.get_environment("NOE") != "" and tg_n == 0:
		for i in e_count:
			e_alive[i] = 0
		boss["alive"] = false
	var goals: Array = []
	for r in rooms_list:
		goals.append(Vector2(r.get_center()) + Vector2(0.5, 0.5))
	if goals.is_empty() or tg_leg >= goals.size() * 2:
		return
	var g: Vector2 = goals[tg_leg % goals.size()]
	if ppos.distance_to(g) < 2.0 or tg_n > 1200 * (tg_leg + 1):
		tg_leg += 1
		auto_t = 0.0
	auto_t -= get_process_delta_time()
	_auto_goto(g, false)
	tg_n += 1
	for m in mact:
		var mp: Vector2 = m["p"]
		var d: float = mp.distance_to(ppos)
		tg_max = maxf(tg_max, d)
		if d > 7.0:
			tg_far += 1
		if d > 5.0 and tg_last.has(m["cls"]) and Vector2(tg_last[m["cls"]]).distance_to(mp) < 0.01:
			tg_stop += 1
		tg_last[m["cls"]] = mp
	if tg_n % 1800 == 0:
		var tot := float(tg_n * maxi(1, mact.size()))
		print("FOLLOW floor=%d frames=%d legs=%d far7=%.1f%% stuck=%.1f%% max=%.1f recalls=%d" % [floor_no, tg_n, tg_leg, 100.0 * tg_far / tot, 100.0 * tg_stop / tot, tg_max, mtp])

func _run_script() -> void:
	if tg_on:
		_t_goto()
''',1)
s=s.replace('''			"skill0": use_skill(0, tgt)
''','''			"goto": tg_on = true
			"skill0": use_skill(0, tgt)
''',1)
open(p,'w').write(s)
