extends RefCounted
## 職業7種のデータと見た目（ディアブロ2風の暗く重い色合い）
## skills[0]=攻撃（左クリック） skills[1]=右クリック技 skills[2]=Eキー技
## kind: arc=近接の扇 proj=飛び道具 nova=自分中心の円 leap=跳躍 tele=瞬間移動 heal=回復
##       pillar=指定地点の柱 pull=引き寄せ orbit=周回する仲間 fan=扇状の連射 quake=大地震リング

const CLASSES := {
	"warrior": {
		"name": "戦士", "col": Color(0.42, 0.42, 0.46), "trim": Color(0.62, 0.5, 0.25), "cape": Color(0.45, 0.1, 0.08),
		"melee": true, "hp": 1400.0, "mp": 300.0,
		"skills": [
			{"n": "斬撃", "kind": "arc", "r": 1.9, "arc": 2.2, "dmg": 34.0, "cd": 0.45, "mp": 0.0, "col": Color(1, 0.9, 0.7)},
			{"n": "大地震", "kind": "quake", "r": 5.0, "dmg": 55.0, "cd": 1.6, "mp": 30.0, "col": Color(0.85, 0.6, 0.3), "slow": 1.5},
			{"n": "跳躍撃", "kind": "leap", "range": 7.0, "r": 2.4, "dmg": 70.0, "cd": 1.2, "mp": 20.0, "col": Color(0.9, 0.7, 0.4)}
		]
	},
	"mage": {
		"name": "魔導士", "col": Color(0.3, 0.2, 0.5), "trim": Color(0.6, 0.5, 0.9), "cape": Color(0.2, 0.12, 0.38),
		"melee": false, "hp": 700.0, "mp": 900.0,
		"skills": [
			{"n": "魔力弾", "kind": "proj", "spd": 14.0, "r": 0.5, "dmg": 26.0, "cd": 0.4, "mp": 0.0, "life": 1.2, "col": Color(0.7, 0.8, 1.0)},
			{"n": "ファイアボール", "kind": "proj", "spd": 11.0, "r": 0.6, "dmg": 45.0, "boom": 2.6, "cd": 0.7, "mp": 18.0, "life": 1.4, "col": Color(1.0, 0.5, 0.15)},
			{"n": "アイスノヴァ", "kind": "nova", "r": 4.6, "dmg": 40.0, "cd": 1.1, "mp": 25.0, "slow": 3.0, "col": Color(0.55, 0.85, 1.0)}
		]
	},
	"healer": {
		"name": "聖職者", "col": Color(0.85, 0.82, 0.7), "trim": Color(0.9, 0.75, 0.3), "cape": Color(0.9, 0.88, 0.75),
		"melee": false, "hp": 1000.0, "mp": 700.0,
		"skills": [
			{"n": "聖光弾", "kind": "proj", "spd": 13.0, "r": 0.5, "dmg": 24.0, "cd": 0.45, "mp": 0.0, "life": 1.1, "col": Color(1, 0.95, 0.6)},
			{"n": "癒しの光", "kind": "heal", "amt": 0.4, "cd": 1.5, "mp": 25.0, "col": Color(0.5, 1.0, 0.6)},
			{"n": "聖なる光", "kind": "nova", "r": 4.0, "dmg": 48.0, "cd": 1.2, "mp": 22.0, "col": Color(1, 0.95, 0.65)}
		]
	},
	"archer": {
		"name": "弓使い", "col": Color(0.25, 0.4, 0.2), "trim": Color(0.55, 0.42, 0.22), "cape": Color(0.2, 0.3, 0.14),
		"melee": false, "hp": 850.0, "mp": 450.0,
		"skills": [
			{"n": "矢", "kind": "proj", "spd": 18.0, "r": 0.35, "dmg": 28.0, "cd": 0.38, "mp": 0.0, "life": 0.9, "col": Color(0.95, 0.9, 0.7), "line": true},
			{"n": "強射", "kind": "proj", "spd": 24.0, "r": 0.45, "dmg": 80.0, "cd": 0.8, "mp": 14.0, "life": 1.0, "pierce": 6, "col": Color(1, 0.85, 0.45), "line": true},
			{"n": "連射", "kind": "fan", "n_arrows": 7, "spread": 0.9, "spd": 17.0, "r": 0.35, "dmg": 30.0, "cd": 0.9, "mp": 18.0, "life": 0.9, "col": Color(0.9, 0.95, 0.6)}
		]
	},
	"assassin": {
		"name": "暗殺者", "col": Color(0.16, 0.14, 0.2), "trim": Color(0.55, 0.5, 0.75), "cape": Color(0.1, 0.08, 0.14),
		"melee": true, "hp": 900.0, "mp": 450.0,
		"skills": [
			{"n": "短剣", "kind": "arc", "r": 1.5, "arc": 1.6, "dmg": 26.0, "cd": 0.28, "mp": 0.0, "col": Color(0.85, 0.85, 1.0)},
			{"n": "影の連撃", "kind": "arc", "r": 2.3, "arc": 6.28, "dmg": 55.0, "hits": 3, "cd": 0.9, "mp": 20.0, "col": Color(0.65, 0.5, 1.0)},
			{"n": "シャドウステップ", "kind": "tele", "range": 8.0, "r": 2.0, "dmg": 40.0, "cd": 0.8, "mp": 15.0, "col": Color(0.5, 0.4, 0.9)}
		]
	},
	"necromancer": {
		"name": "死霊術師", "col": Color(0.2, 0.25, 0.22), "trim": Color(0.8, 0.8, 0.7), "cape": Color(0.12, 0.16, 0.14),
		"melee": false, "hp": 800.0, "mp": 800.0,
		"skills": [
			{"n": "骨の弾", "kind": "proj", "spd": 13.0, "r": 0.45, "dmg": 25.0, "cd": 0.42, "mp": 0.0, "life": 1.1, "col": Color(0.85, 0.85, 0.75)},
			{"n": "死霊召喚", "kind": "orbit", "n_min": 3, "dur": 9.0, "dmg": 20.0, "cd": 2.0, "mp": 30.0, "col": Color(0.6, 1.0, 0.7)},
			{"n": "骨の槍", "kind": "proj", "spd": 20.0, "r": 0.5, "dmg": 75.0, "cd": 0.8, "mp": 16.0, "life": 1.0, "pierce": 8, "col": Color(0.95, 0.95, 0.85), "line": true}
		]
	},
	"warlock": {
		"name": "呪術師", "col": Color(0.4, 0.1, 0.12), "trim": Color(0.95, 0.4, 0.15), "cape": Color(0.25, 0.04, 0.06),
		"melee": false, "hp": 800.0, "mp": 850.0,
		"skills": [
			{"n": "炎弾", "kind": "proj", "spd": 12.0, "r": 0.5, "dmg": 27.0, "cd": 0.42, "mp": 0.0, "life": 1.2, "col": Color(1.0, 0.45, 0.2)},
			{"n": "獄炎柱", "kind": "pillar", "r": 2.2, "dmg": 18.0, "dur": 3.0, "cd": 1.4, "mp": 28.0, "col": Color(1.0, 0.4, 0.1)},
			{"n": "次元の裂け目", "kind": "pull", "r": 5.0, "dmg": 14.0, "dur": 2.5, "cd": 2.0, "mp": 35.0, "col": Color(0.6, 0.3, 1.0)}
		]
	}
}
const ORDER := ["warrior", "mage", "healer", "archer", "assassin", "necromancer", "warlock"]

## 画面座標 c（足元）にキャラを描く。face は画面上の向き(ラジアン)、swing は攻撃モーション(0〜1)
static func draw(n: CanvasItem, cls: String, c: Vector2, face: float, t: float, swing: float, moving: bool, acol: Color = Color(0, 0, 0, 0), wcol: Color = Color(0, 0, 0, 0)) -> void:
	var d: Dictionary = CLASSES[cls]
	var col: Color = d["col"]
	var trim: Color = d["trim"]
	if acol.a > 0.0:
		trim = acol.darkened(0.12)
	var wb := Color(0.85, 0.85, 0.9) if wcol.a == 0.0 else wcol.lerp(Color.WHITE, 0.45)
	var cape: Color = d["cape"]
	var dir := Vector2(cos(face), sin(face) * 0.5)
	var bob := sin(t * 11.0) * 1.6 if moving else sin(t * 2.0) * 0.6
	# 影
	n.draw_set_transform(c, 0.0, Vector2(1.0, 0.42))
	n.draw_circle(Vector2.ZERO, 15.0, Color(0, 0, 0, 0.5))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var f := c + Vector2(0, -2.0 + bob * 0.4)
	# マント
	var back := -dir.x * 4.0
	n.draw_colored_polygon(PackedVector2Array([f + Vector2(-9 + back, -30), f + Vector2(9 + back, -30), f + Vector2(12 + back * 1.6, 0), f + Vector2(-12 + back * 1.6, 0)]), cape)
	# 脚
	var step := sin(t * 11.0) * 3.0 if moving else 0.0
	n.draw_rect(Rect2(f + Vector2(-6, -12), Vector2(5, 12 + step * 0.3)), col.darkened(0.35))
	n.draw_rect(Rect2(f + Vector2(1, -12), Vector2(5, 12 - step * 0.3)), col.darkened(0.35))
	# 胴
	n.draw_rect(Rect2(f + Vector2(-8, -33 + bob), Vector2(16, 22)), col)
	n.draw_rect(Rect2(f + Vector2(-8, -33 + bob), Vector2(16, 4)), trim)
	n.draw_rect(Rect2(f + Vector2(-8, -16 + bob), Vector2(16, 3)), trim.darkened(0.3))
	# 肩
	n.draw_circle(f + Vector2(-9, -31 + bob), 4.5, trim.darkened(0.2))
	n.draw_circle(f + Vector2(9, -31 + bob), 4.5, trim.darkened(0.2))
	# 頭
	var hc := f + Vector2(0, -39 + bob)
	n.draw_circle(hc, 6.0, Color(0.72, 0.58, 0.48))
	match cls:
		"warrior":
			n.draw_rect(Rect2(hc + Vector2(-7, -7), Vector2(14, 7)), Color(0.5, 0.5, 0.55))
			n.draw_rect(Rect2(hc + Vector2(-1, -9), Vector2(2, 5)), Color(0.7, 0.2, 0.15))
		"mage":
			n.draw_colored_polygon(PackedVector2Array([hc + Vector2(-8, -3), hc + Vector2(8, -3), hc + Vector2(0, -18)]), col.lightened(0.1))
		"healer":
			n.draw_arc(hc + Vector2(0, -9), 6.0, 0.0, TAU, 16, Color(1, 0.9, 0.5), 1.5)
		"archer":
			n.draw_colored_polygon(PackedVector2Array([hc + Vector2(-7, -2), hc + Vector2(7, -2), hc + Vector2(0, -12)]), Color(0.3, 0.25, 0.15))
		"assassin":
			n.draw_rect(Rect2(hc + Vector2(-7, -7), Vector2(14, 9)), col.darkened(0.2))
			n.draw_rect(Rect2(hc + Vector2(-4, -2), Vector2(8, 2)), Color(0.8, 0.8, 1.0))
		"necromancer":
			n.draw_circle(hc + Vector2(0, -1), 6.5, Color(0.85, 0.85, 0.78))
			n.draw_rect(Rect2(hc + Vector2(-3, -2), Vector2(2, 2)), Color(0.05, 0.05, 0.05))
			n.draw_rect(Rect2(hc + Vector2(1, -2), Vector2(2, 2)), Color(0.05, 0.05, 0.05))
		"warlock":
			n.draw_colored_polygon(PackedVector2Array([hc + Vector2(-6, -4), hc + Vector2(-9, -14), hc + Vector2(-2, -6)]), Color(0.9, 0.3, 0.1))
			n.draw_colored_polygon(PackedVector2Array([hc + Vector2(6, -4), hc + Vector2(9, -14), hc + Vector2(2, -6)]), Color(0.9, 0.3, 0.1))
	# 武器（向きに合わせて振る）
	var wa := face + (swing * 2.4 - 1.2 if swing > 0.0 else 0.0)
	var hand := f + Vector2(dir.x * 8.0, -22.0 + bob)
	var wd := Vector2(cos(wa), sin(wa) * 0.5)
	if wcol.a > 0.0:
		n.draw_circle(hand + wd * 14.0, 9.0, Color(wcol.r, wcol.g, wcol.b, 0.22))
	match cls:
		"warrior":
			n.draw_line(hand, hand + wd * 26.0, wb, 3.0)
			n.draw_line(hand - wd * 3.0, hand + wd * 3.0 + Vector2(0, 0), trim, 4.0)
			n.draw_circle(f + Vector2(-dir.x * 9.0, -20.0 + bob), 7.0, trim.darkened(0.25))
		"mage":
			n.draw_line(hand - wd * 8.0, hand + wd * 30.0, Color(0.45, 0.3, 0.2), 2.5)
			n.draw_circle(hand + wd * 31.0, 4.0 + sin(t * 6.0), Color(0.7, 0.55, 1.0))
		"healer":
			n.draw_line(hand - wd * 6.0, hand + wd * 22.0, Color(0.7, 0.6, 0.3), 3.0)
			n.draw_circle(hand + wd * 23.0, 4.5, Color(1, 0.9, 0.45))
		"archer":
			n.draw_arc(hand + wd * 8.0, 15.0, wa - 1.2, wa + 1.2, 14, Color(0.55, 0.38, 0.2), 2.5)
		"assassin":
			n.draw_line(hand, hand + wd * 14.0, wb, 2.5)
			n.draw_line(f + Vector2(-dir.x * 8.0, -20.0 + bob), f + Vector2(-dir.x * 8.0, -20.0 + bob) - wd * 12.0, wb, 2.5)
		"necromancer":
			n.draw_line(hand - wd * 8.0, hand + wd * 30.0, Color(0.8, 0.8, 0.72), 2.5)
			n.draw_circle(hand + wd * 31.0, 4.5, Color(0.85, 0.85, 0.78))
			n.draw_circle(hand + wd * 31.0, 7.0 + sin(t * 5.0), Color(0.4, 1.0, 0.6, 0.25))
		"warlock":
			n.draw_line(hand - wd * 8.0, hand + wd * 28.0, Color(0.3, 0.12, 0.1), 3.0)
			n.draw_circle(hand + wd * 29.0, 4.0 + sin(t * 9.0) * 1.2, Color(1.0, 0.5, 0.15))
