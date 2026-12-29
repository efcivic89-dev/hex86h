extends RefCounted
## 職業7種のデータと見た目（ディアブロ2風の暗く重い色合い）
## skills[0]=攻撃（左クリック） skills[1]=右クリック技 skills[2]=Eキー技
## kind: arc=近接の扇 proj=飛び道具 nova=自分中心の円 leap=跳躍 tele=瞬間移動 heal=回復
##       pillar=指定地点の柱 pull=引き寄せ orbit=周回する仲間 fan=扇状の連射 quake=大地震リング

const CLASSES := {
	"karate": {"name": "空手家", "col": Color(0.8, 0.76, 0.68), "trim": Color(0.1, 0.1, 0.1), "cape": Color(0.5, 0.08, 0.06), "melee": true, "hp": 1300.0, "mp": 350.0, "skills": []},
	"ninja": {"name": "忍者", "col": Color(0.12, 0.16, 0.28), "trim": Color(0.5, 0.1, 0.1), "cape": Color(0.45, 0.06, 0.08), "melee": true, "hp": 950.0, "mp": 500.0, "skills": []},
	"samurai": {"name": "侍", "col": Color(0.5, 0.12, 0.1), "trim": Color(0.75, 0.6, 0.3), "cape": Color(0.12, 0.15, 0.25), "melee": true, "hp": 1250.0, "mp": 350.0, "skills": []},
	"lancer": {"name": "竜騎士", "col": Color(0.25, 0.4, 0.55), "trim": Color(0.75, 0.78, 0.85), "cape": Color(0.1, 0.25, 0.4), "melee": true, "hp": 1350.0, "mp": 400.0, "skills": []},
	"onmyoji": {"name": "陰陽師", "col": Color(0.8, 0.78, 0.74), "trim": Color(0.35, 0.18, 0.5), "cape": Color(0.25, 0.12, 0.36), "melee": false, "hp": 800.0, "mp": 850.0, "skills": []},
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
const ORDER := ["warrior", "samurai", "karate", "lancer", "ninja", "assassin", "archer", "mage", "onmyoji", "healer", "necromancer", "warlock"]
const SEX0 := {"healer": "f", "archer": "f"}      # もともとの体の性別（ほかは男性）
const SHEET := {"karate": "warrior", "samurai": "warrior", "lancer": "warrior", "ninja": "assassin", "onmyoji": "mage"}   # 2D表示のときに借りる絵

## ---- 3Dプリレンダ・スプライト（ブラウザ版と同じ素材：16方向×8コマ、192x256） ----
const SPR_W := 192
const SPR_H := 256
const SPR_NF := 8
const SPR_ND := 16
const SPR_AX := 96.0
const SPR_AY := 220.2
const SPR_SCALE := 0.326
static var _tex := {}
static var _img := {}
static var _hand := {}

static func sheet(cls: String) -> Texture2D:
	if _tex.has(cls):
		return _tex[cls]
	var path := "res://assets/hero_%s.webp" % String(SHEET.get(cls, cls))
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	if t == null:
		var im := Image.load_from_file(path)
		if im != null:
			im.generate_mipmaps()
			t = ImageTexture.create_from_image(im)
	_tex[cls] = t
	return t

static func _sheet_image(cls: String) -> Image:
	if _img.has(cls):
		return _img[cls]
	var tx: Texture2D = sheet(cls)
	var im: Image = tx.get_image() if tx != null else null
	if im != null and im.is_compressed():
		im.decompress()
	_img[cls] = im
	return im

## 右手の位置（スプライト内ピクセル）。アルファから腕の先を探す（ブラウザ版 m3dHand と同じ方法）
static func hand_px(cls: String, d: int, f: int) -> Vector2:
	var key := "%s_%d_%d" % [cls, d, f]
	if _hand.has(key):
		return _hand[key]
	var res := Vector2(SPR_AX, 120.0)
	var im := _sheet_image(cls)
	if im != null:
		var a := float(d) * TAU / float(SPR_ND)
		var fx := cos(a)
		var fy := sin(a)
		var sxv := fx - fy
		var syv := (fx + fy) * 0.5
		var l := maxf(sqrt(sxv * sxv + syv * syv), 0.0001)
		var pxs := -(syv / l)
		var ox := f * SPR_W
		var oy := d * SPR_H
		var y0 := int(round(SPR_H * 0.38))
		var y1 := int(round(SPR_H * 0.62))
		var mnx := 100000
		var mxx := -100000
		var sx := 0.0
		var cnt := 0
		var data := im.get_data()
		var wd := im.get_width()
		var fmt_n := 4 if im.get_format() == Image.FORMAT_RGBA8 else 0
		if fmt_n == 4:
			for yy in range(y0, y1):
				var rowi: int = ((oy + yy) * wd + ox) * 4 + 3
				for xx in SPR_W:
					if data[rowi + xx * 4] > 70:
						mnx = mini(mnx, xx)
						mxx = maxi(mxx, xx)
						sx += float(xx)
						cnt += 1
			if cnt > 0:
				var cx := sx / float(cnt)
				var cy := SPR_H * 0.5
				var ex: int = mxx if pxs >= 0.0 else mnx
				var hx := 0.0
				var hy := 0.0
				var hn := 0
				for yy in range(y0, y1):
					var rowi2: int = ((oy + yy) * wd + ox) * 4 + 3
					for xx in range(maxi(0, ex - 7), mini(SPR_W, ex + 8)):
						if data[rowi2 + xx * 4] > 70:
							hx += float(xx)
							hy += float(yy)
							hn += 1
				var ax2 := hx / float(hn) if hn > 0 else cx
				var ay2 := hy / float(hn) if hn > 0 else cy
				var w := minf(1.0, absf(pxs) / 0.55)
				res = Vector2(cx + (ax2 - cx) * w, cy + (ay2 - cy) * w)
	_hand[key] = res
	return res

## 画面座標 c（足元）にキャラを描く。face は画面上の向き(ラジアン)、swing は攻撃モーション(0〜1)
static func draw(n: CanvasItem, cls: String, c: Vector2, face: float, t: float, swing: float, moving: bool, acol: Color = Color(0, 0, 0, 0), wcol: Color = Color(0, 0, 0, 0), shadow: bool = true) -> void:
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
	if shadow:
		n.draw_set_transform(c, 0.0, Vector2(1.0, 0.42))
		n.draw_circle(Vector2.ZERO, 15.0, Color(0, 0, 0, 0.5))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tex: Texture2D = sheet(cls)
	var f := c + Vector2(0, -2.0 + bob * 0.4)
	var spr_hand := Vector2.ZERO
	if tex != null:
		# 画面上の向き → マス目上の向き → 16方向
		var ga := atan2((sin(face) / 16.0 - cos(face) / 32.0) * 0.5, (cos(face) / 32.0 + sin(face) / 16.0) * 0.5)
		var di := ((int(round(ga / (TAU / float(SPR_ND)))) % SPR_ND) + SPR_ND) % SPR_ND
		var fi := int(floor(fposmod(t * 1.5, 1.0) * float(SPR_NF))) if moving else 0
		var off := Vector2.ZERO
		if swing > 0.0:
			off = dir.normalized() * 3.0 * (1.0 - clampf(swing, 0.0, 1.0))
		var org := c + off - Vector2(SPR_AX, SPR_AY) * SPR_SCALE
		n.draw_texture_rect_region(tex, Rect2(org, Vector2(SPR_W, SPR_H) * SPR_SCALE), Rect2(fi * SPR_W, di * SPR_H, SPR_W, SPR_H))
		var hp := hand_px(cls, di, fi)
		spr_hand = c + off + (hp - Vector2(SPR_AX, SPR_AY)) * SPR_SCALE
	else:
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
	# 武器（向きに合わせて振る）  ※魔導士・弓使い・死霊術師の素材は武器まで描き込み済み
	if tex != null and (cls == "mage" or cls == "archer" or cls == "necromancer"):
		return
	var wa := face + (swing * 2.4 - 1.2 if swing > 0.0 else 0.0)
	var hand := f + Vector2(dir.x * 8.0, -22.0 + bob)
	var wd := Vector2(cos(wa), sin(wa) * 0.5)
	if tex != null:
		hand = spr_hand
		wd *= 1.3
	if wcol.a > 0.0:
		n.draw_circle(hand + wd * 14.0, 9.0, Color(wcol.r, wcol.g, wcol.b, 0.22))
	match cls:
		"warrior":
			var pp := Vector2(-wd.y, wd.x).normalized()
			n.draw_line(hand - wd * 5.0, hand + wd * 3.0, Color(0.28, 0.17, 0.1), 3.2)
			n.draw_line(hand + wd * 3.0 - pp * 5.0, hand + wd * 3.0 + pp * 5.0, trim.lightened(0.15), 3.0)
			var steel := Color(0.78, 0.8, 0.86) if wcol.a == 0.0 else wcol.lerp(Color(0.85, 0.87, 0.92), 0.6)
			n.draw_colored_polygon(PackedVector2Array([hand + wd * 4.0 + pp * 2.4, hand + wd * 24.0 + pp * 1.8, hand + wd * 30.0, hand + wd * 24.0 - pp * 1.8, hand + wd * 4.0 - pp * 2.4]), steel)
			n.draw_line(hand + wd * 5.0, hand + wd * 28.0, Color(1, 1, 1, 0.75), 1.0)
			n.draw_circle(hand, 2.6, Color(0.25, 0.2, 0.16))
			if tex == null:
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
