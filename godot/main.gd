extends Node2D
## 墜ちた聖域 Godot版 — 移行の土台（フェーズ1：職業7種とスキルの動き）
## ・アイソメ表示（Web版と同じ TW=64 / TH=32、座標は「マス」単位）
## ・敵は MultiMesh で一括描画。敵の更新は4分割。当たり判定は空間グリッドで高速化
## ・操作: 左クリック=移動/攻撃（敵をクリックで攻撃）  右クリック=スキル1  Eキー=スキル2
##        F1〜F7 / Tab=職業切替  1〜0=敵の倍率(×1〜×10)

const Heroes = preload("res://heroes.gd")
const SkTree = preload("res://sktree.gd")
const Items = preload("res://items.gd")
const Areas = preload("res://areas.gd")
const Cloud = preload("res://cloud.gd")
const Touch = preload("res://touch.gd")
const Phone = preload("res://phone.gd")
const SkinUI = preload("res://skin.gd")
const MonVar = preload("res://monvar.gd")
const TW := 64.0
const TH := 32.0
const MW := 120
const MH := 120
const BASE_ENEMIES := 60
const WALK_SPEED := 6.0
const ENEMY_SPEED := 2.6
const AGGRO := 14.0
const ENEMY_SLICES := 4
const GC := 3.0

var map := PackedByteArray()
var rng := RandomNumberGenerator.new()

# プレイヤー
var cls := "warrior"
var skills: Array = []
var ppos := Vector2.ZERO
var ptarget := Vector2.ZERO
var moving := false
var face := 0.0
var php := 1000.0
var pmp := 600.0
var pmaxhp := 1000.0
var pmaxmp := 600.0
var swing_t := 0.0
var cds := [0.0, 0.0, 0.0]
var kills := 0
var atk_target := -1
var leap_t := 0.0
var pz := 0.0      # 高さ（ワープ台座に乗る・ジャンプ）
var pvz := 0.0
var pz_air := false
var test_jump_t := -1.0
var leap_from := Vector2.ZERO
var leap_to := Vector2.ZERO
var orbit_t := 0.0
var orbit_n := 0
var orbit_dmg := 0.0
var orbit_tick := 0.0

# 敵
var e_pos := PackedVector2Array()
var e_hp := PackedFloat32Array()
var e_alive := PackedByteArray()
var e_slow := PackedFloat32Array()
var e_count := 0
var mult := 1
var slice := 0
var g_w := 0
var g_head := PackedInt32Array()
var g_next := PackedInt32Array()

# 演出・飛び道具
var projs: Array = []
var rings: Array = []
var pillars: Array = []
var rifts: Array = []

var mm: MultiMesh
var mmi: MultiMeshInstance2D
var buf := PackedFloat32Array()
var floor_layer: TileMapLayer
var wall_layer: TileMapLayer
var cam: Camera2D
var hud: Control
var actors: Node2D
var fps_avg := 60.0
var shot_path := ""
var shot_after := -1.0
var t_total := 0.0
var script_actions := ""
var near_n := 0
# 階層・村・ボス
var floor_no := 1
var diff := 0
var rooms_list: Array[Rect2i] = []
var village_c := Vector2.ZERO
var vrect := Rect2i(0, 0, 26, 22)
var fence: Array = []
var fence_set := {}
var gates: Array = []
var stalls: Array = []
var qs := {}
var picks := 0
var sp_kills := 0
var quest_open := false
var portal_on := false
var portal_a := Vector2.ZERO
var portal_cd := 0.0
var mode := ""  # "" = 通常 / "cow" = 牛の牧場 / "ghost" = 幽冥の線路
var ret_floor := 1
var ret_pos := Vector2.ZERO
var tickets := 0
var gate_on := false
var gate_p := Vector2.ZERO
var gate_cd := 0.0
var train := {}
var train_last := -999.0
var e_el := PackedByteArray()
var e_type := PackedInt32Array()
var e_face := PackedFloat32Array()
var e_mv := PackedByteArray()
var e_spd := PackedFloat32Array()
var e_ph := PackedFloat32Array()
var mon_types: Array = []
var torches: Array = []
var fcell := {}
var wcell := {}
var expl := PackedByteArray()
var last_cell := -1
var mm_dirty := false
var mm_t := 0.0
var e_max := PackedFloat32Array()
const MonTr = preload("res://montr.gd")
const DRESP := [0.0, -40.0, -100.0]  # 難易度ごとの自分の耐性の下がり方
const DMRES := [0.0, 15.0, 30.0]     # 難易度ごとの敵の耐性の上がり方
var e_vi := PackedByteArray()  # 装備ちがい（0〜9。強いほど体力・攻撃が高い）
var e_tr: Array = []           # 特性（無効・反射・棘・回避・障壁・治癒など）。無ければ null
var e_odd := PackedByteArray() # 1=「特異な」敵
var e_aik := PackedByteArray() # 動き方 1=突進 2=飛び回る 3=瞬間移動 4=自爆
var e_st := {}                 # 動き方の途中経過（敵番号 -> 状態）
var curses: Array = []         # 呪術師の呪い（1秒後に発動）
var p_freeze := 0.0            # 呪縛の残り秒（動けない）
var p_amp := 0.0               # 弱体の呪い（被ダメージ1.35倍）
var p_cimm := 0.0              # 呪縛が解けた直後の抵抗時間
var p_pull := {}               # 鎖で引き寄せられている {i, t}
const AIK := {"charge": 1, "flit": 2, "blink": 3, "bomb": 4, "stare": 5, "keeper": 10, "burrow": 11, "leap": 12, "spin": 13, "mimic": 14, "trail": 15, "howl": 16, "vortex": 17, "quake": 18}
var p_slow := 0.0              # 鈍足の残り秒
var p_pois_t := 0.0            # 毒の残り秒
var p_pois_dps := 0.0
var e_mod := PackedByteArray()  # 精鋭の種類 1=俊足 2=頑強 3=吸血 4=爆裂
const CHN := ["", "俊足の", "頑強な", "吸血の", "爆裂の"]
const AURC := [Color(1, 1, 1), Color(0.35, 0.88, 1.0), Color(1.0, 0.59, 0.16), Color(0.92, 0.16, 0.39), Color(1.0, 0.9, 0.31)]
var e_cd := PackedFloat32Array()
var e_rng := PackedFloat32Array()
var e_dmg := PackedFloat32Array()
var e_acd := PackedFloat32Array()
var eprojs: Array = []
var boss_tex := {}
var hover_e := -1
var blk := {}  # 村の家など、床の上にある通れない物
var vil_objs: Array = []
var vil_lights: Array = []
var vil_tex := {}
const VilData = preload("res://vildata.gd")
var dark_rect: ColorRect
var dark_mat: ShaderMaterial
var dark_k := 1.0
# ブラウザ版の各階層の環境光（色, 屋外の暗さ da, 屋外か, 松明の色）
const AMB := [
	[3, 9, 5, 0.5, true, 255, 200, 120], [5, 8, 16, 0.66, true, 170, 200, 255], [14, 7, 4, 0.0, false, 255, 165, 70],
	[44, 26, 6, 0.2, true, 255, 210, 130], [18, 10, 4, 0.0, false, 255, 190, 90], [18, 10, 4, 0.0, false, 255, 190, 90],
	[3, 12, 8, 0.62, true, 180, 255, 160], [2, 12, 6, 0.54, true, 180, 255, 140], [3, 12, 6, 0.0, false, 160, 255, 170],
	[8, 16, 34, 0.32, true, 200, 230, 255], [8, 14, 30, 0.42, true, 200, 230, 255], [4, 6, 18, 0.0, false, 140, 172, 255],
	[24, 6, 2, 0.56, true, 255, 110, 50], [12, 10, 9, 0.0, false, 255, 200, 130], [22, 3, 2, 0.66, false, 255, 85, 38],
	[12, 4, 24, 0.6, true, 190, 140, 255], [10, 4, 22, 0.0, false, 200, 150, 255], [10, 4, 22, 0.0, false, 200, 150, 255]
]
const GRADE_SHADER := """
shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform vec2 px = vec2(0.00078, 0.00139);
uniform float bright = 1.0;
uniform float bloom = 1.0;
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = texture(scr, uv).rgb;
	// ブルーム: 明るい部分だけをにじませる
	vec3 b = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float an = float(i) * 0.785398;
		vec2 o = vec2(cos(an), sin(an));
		vec3 s1 = texture(scr, uv + o * px * 5.0).rgb;
		vec3 s2 = texture(scr, uv + o * px * 11.0).rgb;
		b += max(s1 - vec3(0.55), 0.0) * 0.75 + max(s2 - vec3(0.55), 0.0) * 0.5;
	}
	c += b * 0.11 * bloom;
	// 色調: 影は青く、明部は暖かく、コントラストと彩度を少し上げる
	float l = lum(c);
	c = mix(c, c * vec3(0.93, 0.97, 1.07), smoothstep(0.35, 0.0, l));
	c = mix(c, c * vec3(1.07, 1.0, 0.92), smoothstep(0.4, 0.9, l));
	c = mix(vec3(l), c, 1.1);
	c = (c - 0.5) * 1.06 + 0.5;
	c *= bright;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
"""
const DARK_SHADER := """
shader_type canvas_item;
uniform vec3 amb = vec3(0.05);
uniform float a = 0.79;
uniform int n = 0;
uniform vec3 lp[40];
uniform vec4 lc[40];
uniform vec2 vsz = vec2(1280.0, 720.0);
float cut(float d) {
	if (d < 0.22) return mix(1.0, 0.92, d / 0.22);
	if (d < 0.45) return mix(0.92, 0.62, (d - 0.22) / 0.23);
	if (d < 0.72) return mix(0.62, 0.22, (d - 0.45) / 0.27);
	return mix(0.22, 0.0, clamp((d - 0.72) / 0.28, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * vsz;
	float k = 1.0;
	vec3 add = vec3(0.0);
	for (int i = 0; i < n; i++) {
		float d = distance(p, lp[i].xy) / lp[i].z;
		if (d < 1.0) {
			k *= 1.0 - clamp(lc[i].a, 0.0, 1.0) * cut(d);
			add += lc[i].rgb * (1.0 - smoothstep(0.0, 0.62, d)) * lc[i].a * 0.16;
		}
	}
	float dk = a * k;
	// 画面の縁を暗くする（ブラウザ版の drawFog と同じ形）
	float vd = distance(p, vec2(vsz.x * 0.5, vsz.y * 0.5 - 30.0));
	float v0 = vsz.y * 0.28;
	float v1 = max(vsz.x, vsz.y) * 0.62;
	float vt = clamp((vd - v0) / (v1 - v0), 0.0, 1.0);
	float v = vt < 0.6 ? mix(0.0, 0.1, vt / 0.6) : mix(0.1, 0.72, (vt - 0.6) / 0.4);
	float al = 1.0 - (1.0 - dk) * (1.0 - v);
	vec3 col = amb * dk * (1.0 - v) / max(al, 0.001) + add;
	COLOR = vec4(col, al);
}
"""
var mon_tex := {}
const MonData = preload("res://mondata.gd")
const TRL := 26.0
const TRC := 2.3
var boss_c := Vector2.ZERO
var boss := {}
var pause_open := false   # 一時停止（Esc）
var help_open := false    # 操作方法（H）
var chests_n := 0         # 開けた宝箱の数（クエスト用）
const HELP_T := [["2本の指でつまむ", "引く・寄る（距離は保存される）"], ["右上の地図", "下のゲージで縮尺を変える"], ["左側をなぞる", "移動（指を置いた所がスティックになる）"], ["地面をタップ", "そこまで歩く。押したままなら、指についていく"], ["敵をタップ", "近づいて、倒すまで攻撃"], ["右下の大きいボタン", "いちばん近い敵を攻撃。押したままで連続"],
	["技のボタン", "タップ＝近い敵へ、押したまま＝連発、引っぱって離す＝狙った所へ"], ["2本の指", "広げる・せばめる＝拡大縮小、ひねる＝視点の回転"], ["完全3D", "設定の「画面」→「表示モード」で切替。左下の輪で移動。ほかの場所を押したまま指を動かすと、その方向へ向きが変わる。2本の指で寄る・引く"], ["村人・倉庫・馬車", "そのままタップ。そばまで歩いて話す"], ["左上の三本線", "メニュー（持ち物・技・傭兵・オート・門・地図・視点・設定）"], ["左上のライフゲージ", "自分か味方を押すと、回復の技をかける相手になる（もう一度押すと自分に戻る）"], ["左上のふきだし", "チャットを見せる・しまう。下の欄で書き、右下の角を引っぱると広さが変わる"],
	["持ち物・店", "品物をタップ＝説明。下のボタンで装備・売る・捨てる（もう一度タップでも可）"], ["能力・技", "技をタップして「ボタンに置く」と、1番目のボタンに入る"], ["閉じる", "右上の「閉じる」か、端末の「戻る」"]]
const HELP := [["左上の味方のゲージ", "クリックした人に回復の技をかける（もう一度で自分に戻る）"], ["左クリック", "移動（壁は自動でよける）／ 敵を攻撃 ／ 村人・倉庫を使う（長押しで続ける）"], ["右クリック ／ E", "技を使う（長押しで連発。敵の体のどこを指しても狙える）"], ["W A S D ／ 矢印", "移動。動きながら左クリックで攻撃（設定で矢印だけにもできる）"], ["Shift＋左クリック", "その場で攻撃"], ["ホイール ／ 中ボタン", "引く・寄る（距離は保存）。中ボタンを押しながら動かすと回転（Homeで戻す）"], ["Tab ／ 地図のゲージ", "地図を 小→大→しまう。下のゲージか、地図の上でホイールすると縮尺が変わる"], ["J ／ K", "共同クエスト ／ 取引所・記録・キャラクター・突撃"], ["F", "骸の鎖（近接の武器）：離れた敵や崖の上の敵を、足もとへ引きずる。主には自分が飛びこむ"], ["Z ／ B", "寝返った味方を捜索に出す ／ 見つけた主のもとへ"],
	["F1〜F7", "技を右ボタンに登録（能力・技の画面で行をクリックしても同じ）"], ["1〜4 ／ Q", "ベルトのポーション（1生命・2マナ・3活力・4大生命。Q=生命）"],
	["I ／ C", "持ち物 ／ 能力・技"], ["X", "武器セットの切替（持ち物で Shift+クリックで予備に装備）"], ["T", "タウンポータルの巻物を使う"], ["5〜8", "精霊の品を使う（SLチケット・霊馬の手綱・妖精の粉・剣霊の護符）"], ["G", "切符を使う（牛の牧場）"],
	["V", "見下ろし ⇔ 完全3D（右ボタンを押しながら動かすと、向きが変わる）"], ["完全3Dのとき", "左クリック＝その場所へ歩く・攻撃 ／ 右を短く押す＝技 ／ F＝話す・使う ／ ホイール＝寄る・引く"], ["Enter", "チャットに書く（Tabで送り先を変更。名前を押すと直接話せる）"], ["Esc", "画面を閉じる ／ 一時停止"], ["H", "この操作方法"], ["F9", "FPS などの表示"]]
var cave_exit := Vector2.ZERO  # 洞窟の出口（入った場所）
var cave_armed := false        # 出口から一度離れたら有効
var cave_lock := false         # 洞窟から出た直後、入口から離れるまで再突入しない
const HIDN := ["", "洞窟の主 ガルム", "洞窟の主 カーヌ", "毒牙の洞主 ヴェノ", "氷牙の洞主 ユキヒメ", "業炎の洞主 イグニス", "星喰いの洞主 ステラ"]
# 天候（ブラウザ版 EV3.wx）：屋外だけ。雨・嵐(落雷)・濃霧・吹雪・砂嵐・灰燼の嵐
var tod_t := 60.0           # 昼夜の時計（秒）
var tod_nf := 0.0           # 夜の濃さ 0=昼 1=真夜中
var tod_dusk := 0.0         # 朝夕の赤み
var tod_blood := false      # 血月の夜
var tod_prev := ""
var tod_sp := 8.0           # 亡霊の出現タイマー
var tod_wh := 25.0          # 囁きタイマー
var tod_jump := 50.0        # 背後の影タイマー
var tod_night_no := -1
var tod_scare := 0.0        # 恐怖の画面演出
const TOD_CYCLE := 420.0
const GHOSTS := ["nightghost", "bloodghost"]
var wx_k := "clear"
var wx_a := 0.0
var wx_nx := 20.0
var wx_bt := 6.0
var wx_flash := 0.0
var wx_strikes: Array = []
var wx_thun: Array = []
var wx_bolt := {}
var wx_key := ""
var weather: Control
const WX_MSG := {"rain": "雨が降り出した…", "storm": "空が裂け、嵐が来る！", "fog": "濃い霧が立ちこめてきた", "blizzard": "吹雪が吹き荒れる", "sandstorm": "砂嵐が視界を奪う", "emberstorm": "灰と火の粉が吹き荒れる", "clear": "空が、晴れていく"}
var mus_t := 0.0     # BGM の場面判定の間隔
var mus_cmb := 0.0   # 戦闘曲を続ける残り秒
var mus_boss := false
var ills: Array = []      # 恐怖の幻影（近づいてきて消える影）
var dread_t := 0.0
var dk_cd := 0.0          # 暗闇を次に使えるまで
var title_open := false    # タイトル画面
var title_pick := false    # 職業えらび
var title_sv := {}         # 続きから用のセーブの要約
const CLS_DESC := {"karate": "素手と籠手で戦う武術家。正拳・連打・蹴りの連続技で敵の懐に飛びこみ、気功で遠くも撃つ。攻撃の速さは全職業で一番。",
	"ninja": "忍刀と手裏剣、火・水・雷の忍法を使いこなす影の者。分身と変わり身で敵を惑わせ、急所を突く。",
	"samurai": "太刀を振るう剣の達人。居合の一閃と会心の一撃が持ち味。構えで攻撃を受け流し、奥義で敵をまとめて斬り伏せる。",
	"lancer": "竜の力を宿す槍使い。長い間合いの突きと薙ぎ払い、天高く跳ぶ竜跳び、氷と雷の竜の技で戦う。打たれ強い。",
	"onmyoji": "呪符と式神を操る術師。鬼火や雷を放ち、白狼・白虎を呼び、結界で身を守る。四神の大技は広い範囲を滅ぼす。",
	"warrior": "近接戦のスペシャリスト。高い生命力と防御で最前線に立ち、剣・斧・鎚と盾で敵の群れを薙ぎ払う。", "mage": "火・氷・雷を操る遠距離の魔法使い。杖やワンドの魔力弾と強力な魔法、瞬間移動と魔力の盾で身を守る。",
	"healer": "癒しと聖なる光の使い手。笏と盾で戦いながら自らを回復し、聖域や裁きの光で敵を浄化する。", "archer": "弓・弩で遠くから敵を射抜く狩人。連射と爆裂矢、矢の雨で群れを殲滅し、後方跳躍で距離を保つ。",
	"assassin": "短剣と素早さで急所を突く暗殺者。会心と毒、影渡りの瞬間移動と手裏剣で敵を翻弄する。", "necromancer": "死者を従える闇の術士。倒した敵の死体を蘇らせて従者にし、骨の槍と呪いで戦う。死体が多いほど強くなる。",
	"warlock": "禁断の魔術に手を染めた術士。地獄の業火・悪魔との契約・虚無の呪詛の三系統を操り、血と引き換えに圧倒的な力を得る。"}
var ev3 := {}             # 恐怖イベント（血の月・提灯の列・空の眼・鴉・首なし騎士）
const EV3_KINDS := ["risen", "bloodmoon", "doll", "mirror", "parade", "eye", "crows", "horseman"]
var evi := {"sl": 0, "horse": 0, "fairy": 0, "sword": 0}   # 精霊の品の所持数
var ev3t := {"horse": 0.0, "fairy": 0.0, "sword": 0.0}     # 効果の残り秒
var p_slc := 0.0          # 呪いの祝福（被ダメ+35%・経験値+25%・精霊の品3倍）
var sw_t := 0.0
const EVI_N := {"sl": "SLチケット", "horse": "霊馬の手綱", "fairy": "妖精の粉", "sword": "剣霊の護符"}
const EVI_C := {"sl": Color(1.0, 0.82, 0.44), "horse": Color(0.66, 0.83, 1.0), "fairy": Color(1.0, 0.72, 0.91), "sword": Color(1.0, 0.9, 0.63)}
const EVI_K := ["sl", "horse", "fairy", "sword"]
var ev4 := {}             # 恐怖イベント（弔いの鐘・這い出る手・影の壁・無数の瞳・棺・時の停止・泣く少女）
const EV4_KINDS := ["bell", "hands", "shadowwall", "whisper", "coffin", "clock", "girl"]
var ev5 := {}             # 不意のできごと（小鬼・賞金首・泉・流星・黄金の雨・太古の呪い・旅人）
const EV5_KINDS := ["goblin", "bounty", "spring", "meteor", "goldrain", "blessing", "stampede", "lostgift", "wanderer", "curse"]
var ponds: Array = []     # 沼・池 {p, r, ph, w}
var pond_rip: Array = []
var traps: Array = []     # 罠 {p, k(F=炎 S=棘 G=毒霧), s, st, fired}
var decals: Array = []    # 血痕 {p, r, a, s}
var maoes: Array = []  # 敵の範囲攻撃（隕石・毒液・地割れ）：予告のあと落ちる
## 階層ごとの主（ブラウザ版 AREAS の boss）：[種類, 体力倍, 攻撃倍, 技]
const BOSS_DEF := [
	["brute", 4.0, 1.4, ["summon", "quake"]], ["necro", 4.5, 1.4, ["summon", "curse"]], ["zombie", 5.0, 1.7, ["pull", "quake"]],
	["scorp", 5.0, 1.5, ["spit", "charge"]], ["mummy", 5.0, 1.5, ["curse", "summon"]], ["brute", 5.5, 1.6, ["nova", "pull", "quake"]],
	["spider", 5.0, 1.5, ["spit", "summon"]], ["brute", 5.0, 1.6, ["pull", "spit", "curse"]], ["mage", 5.0, 1.6, ["meteor", "curse", "summon"]],
	["wolf", 6.0, 1.6, ["charge", "nova"]], ["necro", 5.5, 1.6, ["summon", "curse", "nova"]], ["skeleton", 5.5, 1.8, ["nova", "summon", "charge"]],
	["brute", 6.0, 1.7, ["quake", "pull", "meteor"]], ["skeleton", 6.0, 1.9, ["both", "charge", "curse"]], ["brute", 6.5, 2.0, ["both", "summon", "pull", "curse", "quake"]],
	["wolf", 6.5, 1.8, ["charge", "nova", "meteor"]], ["necro", 6.5, 1.8, ["summon", "curse", "nova"]], ["brute", 7.5, 2.2, ["both", "summon", "pull", "curse", "quake", "meteor"]]]
var stairs_on := false
var banner_t := 0.0
var msgs: Array = []  # 画面中央下のメッセージ履歴 [文, 出した時刻]（ブラウザ版と同じく数行を積む）
var msg_text := "":
	set(v0):
		var v := kt(v0) if talk != null else v0
		msg_text = v
		if v != "" and talk != null:
			talk.sys(v, msg_k)
		msg_k = ""
		if v != "":
			if msgs.size() > 0 and String(msgs[-1][0]) == v:
				msgs[-1][1] = Time.get_ticks_msec()
			else:
				msgs.append([v, Time.get_ticks_msec()])
			if msgs.size() > 5:
				msgs.pop_front()
var msg_t := 0.0
var msg_k := ""             # 次の知らせの種類（空なら文から見分ける）
## できごとの知らせ（システムに赤で流す。良い知らせは金色）
var ev_text := "":
	set(v):
		ev_text = v
		msg_k = _ev_kind(v)
		msg_text = v
func _ev_kind(t: String) -> String:
	for w in ["泉が", "黄金", "妖精", "宝", "落とし物", "崩れ落ちた", "手渡", "古びた品", "褒美", "小鬼が", "やり過ごした"]:
		if t.contains(w):
			return "luck"
	for w in ["沈んで", "閉じた", "還って", "通り過ぎていった", "聞こえなくなった", "枯れて", "止んだ", "上がった", "溶けて", "去っていった", "逃げ去った", "解けた", "晴れて"]:
		if t.contains(w):
			return "end"
	return "danger"
var npcs: Array = []
var pal := {}
var start_floor := 1
var testing := false
var save_t := 0.0
var touch_mode := false     # 指で触っている（マウスを動かすとPC操作に戻る）
var tch = Touch.new(self)
var skin = SkinUI.new(self)
var ph = Phone.new(self)    # スマホ・タブレット専用の画面
## タブレットモードか。設定が「自動」なら、指で触れたときだけ
func tab_on() -> bool:
	var t := int(gs.get("tab", 0))
	return t == 1 or (t == 0 and (touch_mode or OS.has_feature("mobile")))

## 指またはマウスが指している場所（ゲーム世界の座標）
func tw(pc: String, tb: String) -> String:
	return tb if tab_on() else pc

## キーの名前が入った案内を、タブレットではボタンの名前に言いかえる
const KT := [["　Vで見下ろしに戻す", "　メニューの「視点」で戻す"], ["右ボタンを押しながら動かすと", "画面をなぞると"], ["（[Z]で捜索隊を出す）", "（右の「捜索に出す」で出す）"], ["[Z]で捜索に出せる", "右の「捜索に出す」で出せる"], ["[B]でその場所へ行ける", "右の「主のもとへ」で行ける"],
	["[J]で報酬を", "メニューの「取引所・記録など」→「共同クエスト」で報酬を"], ["（[K]かメニューの", "（メニューの"], ["　[J]", ""], [" [Z]", ""], [" [B]", ""], ["5〜8 キーで使う", "左上のボタンで使う"], ["5〜8キーで使う", "左上のボタンで使う"],
	["村でTキーで", "村でメニューの「門」で"], ["クリック または Tキー", "「使う」か、メニューの「門」"], ["Tキー", "メニューの「門」"], ["（C で技に振る）", ""], ["（持ち物で Shift+クリックで予備に装備）", "（持ち物の「予備に装備」で着けられる）"],
	["左クリック: 移動・攻撃 ／ 右クリック: 技 ／ X: 武器セット切替　（H: 操作方法）", "左側をなぞる：移動 ／ 敵や地面をタップ：攻撃・歩く ／ 左上の三本線：メニュー"]]
func kt(t: String) -> String:
	if not tab_on():
		return t
	for q in KT:
		if t.contains(q[0]):
			t = t.replace(q[0], q[1])
	return t

func _ptr() -> Vector2:
	if tab_on() and touch_mode:
		return get_canvas_transform().affine_inverse() * tch.ptr
	if tp_on() and v25.t3.cap:
		return get_canvas_transform().affine_inverse() * (get_viewport().get_visible_rect().size * 0.5)
	return get_global_mouse_position()

## Windowsは指で触れると、マウスのクリックも同時に送ってくる。二重に押されないよう捨てる
func _input(ev: InputEvent) -> void:
	# 端末が指から作ったクリック（ログイン画面用）は通す
	if ev is InputEventMouse and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if tch.recent() and not mouse_touch:
			get_viewport().set_input_as_handled()
		elif touch_mode and not mouse_touch and int(gs.get("tab", 0)) != 1 and (ev is InputEventMouseButton or (ev is InputEventMouseMotion and ev.relative.length() > 3.0)):
			touch_mode = false

var mouse_touch := false     # タブレットモード「いつもON」で、マウスを指の代わりに使っている

var mm_tex: ImageTexture
var specials: Array = []
var test_ev := ""
var test_off := Vector2.ZERO
var test_ui := ""
var cloud: Node = null
## 裏の冒険：裏技を使える、別の世界。セーブも別のファイルで、普段の冒険には影響しない
var ura := false
var booted := false          # 起動の途中は、読み込み前の中身でセーブを上書きしない
var ura_new := false         # 職業を選んだら、裏の冒険として始める
var ura_open := false        # 裏技メニュー
var smith_open := false      # 鍛冶屋
var rf_new := {}             # 打ち直しの結果（選ぶのを待っている）
var test_dur := false
var ura_n := 0               # タイトルの題字を続けて押した回数
var title_ur := {}           # 裏の冒険のセーブの要約
const GM0 := {"god": true, "mp": true, "one": false}
var gm := GM0.duplicate()
func cheat(k: String) -> bool:
	return ura and bool(gm.get(k, false))
var ev_t := 22.0
var flash := 0.0
var shake := 0.0
var hb_t := 0.0
var minimap: Control
var stick_id := -1
var stick_o := Vector2.ZERO
var stick_p := Vector2.ZERO
var btn_touch := {}
var last_dir := Vector2(1, 0)
const TBTN := [[Vector2(1150, 455), 58.0], [Vector2(1010, 545), 44.0], [Vector2(1035, 420), 44.0]]
const SAVE_PATH := "user://save.dat"
const URA_PATH := "user://save_ura.dat"
# 装備・持ち物
var eq := {}
var bag: Array = []
var ground: Array = []
var inv_open := false
var dmg_mult := 1.0
var def_k := 1.0
var base_hp := 1000.0
# ブラウザ版の職データ（初期能力と、体力・魔力の式の係数）
const CLS := {
	"karate": {"st": [28, 24, 28, 10], "hp0": 38.0, "hpV": 3.3, "hpL": 4.8, "mp0": 10.0, "mpE": 1.5, "mpL": 1.4},
	"ninja": {"st": [18, 32, 18, 16], "hp0": 29.0, "hpV": 2.6, "hpL": 3.4, "mp0": 14.0, "mpE": 2.1, "mpL": 2.2},
	"samurai": {"st": [30, 24, 24, 10], "hp0": 37.0, "hpV": 3.2, "hpL": 4.6, "mp0": 10.0, "mpE": 1.5, "mpL": 1.4},
	"lancer": {"st": [28, 22, 28, 12], "hp0": 39.0, "hpV": 3.3, "hpL": 4.8, "mp0": 11.0, "mpE": 1.6, "mpL": 1.6},
	"onmyoji": {"st": [10, 18, 18, 32], "hp0": 24.0, "hpV": 2.4, "hpL": 3.0, "mp0": 20.0, "mpE": 2.7, "mpL": 3.1},
	"warrior": {"st": [30, 20, 28, 10], "hp0": 40.0, "hpV": 3.4, "hpL": 5.0, "mp0": 8.0, "mpE": 1.4, "mpL": 1.2},
	"mage": {"st": [10, 15, 16, 35], "hp0": 22.0, "hpV": 2.2, "hpL": 2.6, "mp0": 20.0, "mpE": 2.8, "mpL": 3.2},
	"healer": {"st": [18, 15, 22, 28], "hp0": 30.0, "hpV": 2.8, "hpL": 3.6, "mp0": 16.0, "mpE": 2.4, "mpL": 2.6},
	"archer": {"st": [15, 35, 20, 15], "hp0": 32.0, "hpV": 2.8, "hpL": 3.8, "mp0": 12.0, "mpE": 1.8, "mpL": 1.8},
	"assassin": {"st": [20, 32, 20, 10], "hp0": 30.0, "hpV": 2.6, "hpL": 3.4, "mp0": 12.0, "mpE": 1.8, "mpL": 1.8},
	"necromancer": {"st": [12, 15, 18, 30], "hp0": 24.0, "hpV": 2.4, "hpL": 3.0, "mp0": 18.0, "mpE": 2.6, "mpL": 3.0},
	"warlock": {"st": [12, 14, 20, 30], "hp0": 25.0, "hpV": 2.5, "hpL": 3.2, "mp0": 20.0, "mpE": 2.7, "mpL": 3.2}
}
const LVMAX := 99
const POT_T := ["hp", "mp", "rj", "big"]
const POT_N := {"hp": "生命", "mp": "マナ", "rj": "活力", "big": "大生命"}
const POT_C := {"hp": Color(0.89, 0.23, 0.16), "mp": Color(0.25, 0.44, 1.0), "rj": Color(0.69, 0.36, 1.0), "big": Color(1.0, 0.54, 0.23)}
var gold := 100
var pots := {"hp": 3, "mp": 1, "rj": 0, "big": 0}
var pot_cd := {"hp": 0.0, "mp": 0.0, "rj": 0.0, "big": 0.0}
var loot: Array = []
var texts: Array = []
var e_stun := PackedFloat32Array()
var pst := {"dMin": 3.0, "dMax": 7.0, "ed": 15.0, "ar": 84.0, "crit": 0.0, "atkT": 0.82}
var sk_right := "power"
var dbg_hud := false  # F9 で FPS や操作説明を出す
var eq_cls := ""
var sk_cache: Array = []
var sk_cache_cls := ""
var aoes: Array = []
var p_inv := 0.0         # 無敵の残り秒
var cur_sk := ""         # いま出している技
var crit_add := 0.0      # この技だけの会心率
var seqs: Array = []     # 少しあとに起こすこと（連続技） [残り秒, 実行する関数]
var act := ""            # 主人公の動き（空なら武器ごとのふつうの攻撃）
var act_n := 0
var act_d := 0.0
var beams: Array = []
const SkData = preload("res://skdata.gd")
const SK_KINDS := ["buff", "passive", "aura", "melee", "proj", "meteor", "nova", "beam", "cone", "chain", "cry", "quake", "leap", "tele", "heal", "arrow", "smite", "divine", "gx", "zone", "skelwar", "raise", "cexp", "curse", "drain", "chaos"]
const GX_KINDS := ["volley", "nova", "cleave", "aoe", "rush", "field", "heal", "summon", "sac", "pull", "beam", "vortex", "god"]
const MELEE_CLS := ["karate", "ninja", "samurai", "lancer", "warrior", "assassin", "healer"]
const EL_OVR := {"fire": "fire", "meteor": "fire", "inferno": "fire", "frost": "cold", "light": "light", "chain": "light"}
const EL_COL := {"phys": Color(1, 1, 1), "fire": Color(1.0, 0.6, 0.24), "cold": Color(0.56, 0.84, 1.0), "light": Color(1.0, 0.93, 0.4), "psn": Color(0.56, 0.88, 0.35), "arcane": Color(0.85, 0.66, 1.0)}
var leap_wm := 0.0
# 職ごとの初期武器のダメージ（ブラウザ版の初期装備）
var plvl := 1
var bonus_vit := 0
var bonus_str := 0
var bonus_dex := 0
var sk_lv := {}  # 技のレベル（手動で振る）
var sex := ""        # 主人公の性別 "m" / "f"（空なら職業ごとのもとの姿）
var buf_lv := {}        # 味方にかけてもらった強化の強さ id -> レベル
var bufs := {}  # 発動中の強化技 id -> 残り秒
var aura := ""
var char_open := false
var fields: Array = []  # 設置型の技（聖域・矢の雨・炎の壁など）
var allies: Array = []  # 召喚した味方
var merc_on: Array = []     # 雇っている傭兵（職業）
var mact: Array = []        # 戦場にいる傭兵
var merc_open := false
const MERC_MAX := 3
const MERC_NM := {"karate": "リュウセイ", "ninja": "ハヤテ", "samurai": "ムネチカ", "lancer": "ジークリンデ", "onmyoji": "セイメイ", "warrior": "ガイ", "mage": "ルナ", "healer": "マリア", "archer": "リリア", "assassin": "カゲロウ", "necromancer": "モルド", "warlock": "ヴェルナ"}
# [体力倍率, 威力倍率, 攻撃間隔, 射程(0=近接), 色]
const MERC_CT := {"karate": [1.3, 1.15, 0.5, 0.0, Color(1.0, 0.7, 0.4)], "ninja": [0.95, 1.3, 0.55, 0.0, Color(0.6, 0.7, 1.0)], "samurai": [1.2, 1.3, 0.7, 0.0, Color(1.0, 0.6, 0.5)],
	"lancer": [1.35, 1.1, 0.75, 0.0, Color(0.5, 0.8, 1.0)], "onmyoji": [0.8, 1.4, 1.0, 8.5, Color(0.85, 0.65, 1.0)], "warrior": [1.5, 1.0, 0.75, 0.0, Color(1.0, 0.85, 0.5)], "assassin": [0.95, 1.35, 0.55, 0.0, Color(0.8, 0.7, 1.0)],
	"archer": [0.85, 1.05, 0.8, 9.0, Color(0.7, 1.0, 0.6)], "mage": [0.7, 1.5, 1.1, 8.5, Color(0.6, 0.8, 1.0)],
	"necromancer": [0.85, 1.15, 1.0, 8.0, Color(0.7, 0.5, 1.0)], "warlock": [0.85, 1.3, 1.0, 8.5, Color(1.0, 0.5, 0.25)],
	"healer": [1.05, 0.7, 1.0, 7.5, Color(1.0, 0.95, 0.6)]}
# 傭兵の技：[名前, 種類, 習得Lv, 威力倍率, 範囲, クールダウン秒]  種類: self=自分中心の範囲 tgt=敵の位置に範囲 single=単体 multi=連続 chain=連鎖 heal=味方回復 buff=味方の攻撃強化
const MERC_SK := {
	"karate": [["連打", "multi", 1, 1.3, 1.8, 4.0], ["旋風脚", "self", 7, 2.1, 2.8, 8.0], ["正拳", "single", 13, 4.0, 0.0, 8.0]],
	"ninja": [["手裏剣", "multi", 1, 1.2, 4.0, 4.0], ["火遁", "tgt", 6, 2.4, 2.0, 8.0], ["影走り", "single", 12, 3.6, 0.0, 7.0]],
	"samurai": [["居合", "single", 1, 2.8, 0.0, 4.5], ["三日月", "self", 7, 2.2, 3.0, 8.0], ["一刀両断", "single", 14, 4.8, 0.0, 10.0]],
	"lancer": [["三段突き", "single", 1, 2.4, 0.0, 4.0], ["旋風槍", "self", 6, 1.9, 3.2, 7.0], ["天竜落とし", "tgt", 13, 4.2, 3.0, 13.0]],
	"onmyoji": [["鬼火", "tgt", 1, 2.0, 1.8, 3.5], ["雷神招来", "chain", 8, 2.0, 0.0, 7.0], ["冥界の門", "tgt", 14, 4.6, 3.0, 13.0]],
	"warrior": [["旋風斬", "self", 1, 1.6, 2.6, 5.0], ["大地割り", "self", 8, 2.2, 3.4, 10.0], ["戦吼", "buff", 12, 1.35, 0.0, 22.0], ["渾身の一撃", "single", 16, 4.2, 0.0, 9.0]],
	"mage": [["火球", "tgt", 1, 2.0, 1.9, 3.5], ["氷結波", "self", 6, 1.7, 3.6, 8.0], ["連鎖電撃", "chain", 10, 1.9, 0.0, 7.0], ["メテオ", "tgt", 15, 5.0, 2.8, 14.0]],
	"healer": [["癒しの光", "heal", 1, 0.3, 0.0, 6.0], ["聖なる光", "tgt", 5, 1.9, 2.0, 7.0], ["祝福", "buff", 9, 1.25, 0.0, 24.0], ["聖域", "tgt", 14, 3.6, 3.0, 13.0], ["不死鳥の加護", "rise", 20, 0.0, 0.0, 90.0]],
	"archer": [["三連射", "multi", 1, 1.2, 3.0, 4.0], ["爆裂矢", "tgt", 7, 2.6, 2.0, 8.0], ["矢の雨", "tgt", 12, 3.2, 3.2, 13.0]],
	"assassin": [["急所突き", "single", 1, 2.6, 0.0, 4.0], ["毒刃", "multi", 6, 1.3, 2.0, 7.0], ["影の舞", "self", 11, 2.4, 2.8, 9.0]],
	"necromancer": [["骨の槍", "single", 1, 2.3, 0.0, 3.0], ["死の霧", "tgt", 7, 2.1, 2.6, 9.0], ["生命吸収", "single", 12, 2.2, 0.0, 8.0]],
	"warlock": [["地獄の矢", "single", 1, 2.3, 0.0, 3.0], ["業火", "tgt", 6, 2.3, 2.2, 8.0], ["虚無の裂け目", "tgt", 13, 4.4, 3.2, 13.0]]}
# ---- 自動設定（ペット・拾う物・自動整理）----
var acfg := {"pet": true, "prng": 9, "eqonly": false,
	"pk_gold": true, "pk_pot": true, "pk_normal": false, "pk_magic": true, "pk_rare": true, "pk_unique": true, "pk_set": true, "pk_elite": true, "pk_class": true, "goldMin": 0,
	"always": true, "autopts": true, "autoskill": true, "equip": true, "sell": true, "stash": true, "sellN": true, "sellM": true, "sellR": false, "sellAllN": false, "sellLv": 7}
var acfg_open := false
var pet_p := Vector2.ZERO
var pet_tg = null
var pet_cd := 0.0
var am_t := 0.0
const AC_GM := [0, 10, 50, 100, 300, 1000]
const AC_LV := [3, 5, 7, 10, 15]
# [キー, 表示名, 種類(t=ON/OFF, s=数値±, c=順送り)]
const AC_L := [["#ペット「ともしび」"], ["pet", "ペットを有効にする", "t"], ["prng", "拾う範囲（マス）", "s"], ["eqonly", "今装備できる物だけ拾う", "t"],
	["#拾う物（ペット・オート共通）"], ["pk_gold", "金貨", "t"], ["goldMin", "金貨は最低額以上", "c"], ["pk_pot", "ポーション", "t"], ["pk_normal", "通常（白）装備", "t"], ["pk_magic", "魔法（青）装備", "t"],
	["pk_rare", "レア（黄）装備", "t"], ["pk_unique", "ユニーク", "t"], ["pk_set", "セット", "t"], ["pk_elite", "エリート", "t"], ["pk_class", "職業専用", "t"]]
const AC_R := [["#自動整理（約3秒ごと）"], ["always", "オート中以外も自動整理する", "t"], ["equip", "良い装備を拾ったら自動で交換", "t"], ["autopts", "オート中は能力・技を自動で振る", "t"], ["autoskill", "オート中は覚えた技を自動で使い分ける", "t"], ["sell", "弱い装備を自動売却", "t"],
	["stash", "セット以上は倉庫へ", "t"], ["#自動売却の対象（弱い物だけ）"], ["sellN", "白（通常）", "t"], ["sellM", "青（魔法）", "t"], ["sellR", "黄（レア）", "t"], ["sellAllN", "白は全部売る", "t"], ["sellLv", "弱い基準（装備Lvが −n 以下）", "c"]]
var auto_mode := 0          # 0=OFF 1=戦闘のみ 2=ボス直攻略 3=オール攻略
const AUTO_N := ["OFF", "戦闘のみ", "ボス直攻略", "オール攻略"]
var auto_t := 0.0
var auto_pot := 0.0
var corpses: Array = []  # 倒した敵の死体（死霊術師の技に使う）
var e_curse := PackedFloat32Array()
var blackout_t := 0.0
var e_name := {}  # イベントで現れた敵の名前
var ev_queue: Array = []  # 少し遅れて起こす演出 [残り秒, 種類]
var fx_node: Node2D = null
var glow_tex: Texture2D = null
var parts: Array = []  # 火花などの粒子
var snd: Node = null
const Snd = preload("res://audio.gd")
const IcoData = preload("res://icodata.gd")
const Gear = preload("res://gear.gd")
const Tactics = preload("res://tactics.gd")
const Smith = preload("res://smith.gd")
const Horror = preload("res://horror.gd")
const Plate = preload("res://plate.gd")
const Story = preload("res://story.gd")
const Talk = preload("res://talk.gd")
var talk = null              # チャットの窓と、大事な知らせの窓
var story = null             # 物語（動画・字幕・目的）
const Terrain = preload("res://terrain.gd")
const EvCard = preload("res://evcard.gd")
const Eyes = preload("res://eyes.gd")
const Status = preload("res://status.gd")
const Aid = preload("res://aid.gd")
var aid = Aid.new(self)      # 回復の相手えらび
var stat_ic = null          # 受けている効果のアイコン
const Dread = preload("res://dread.gd")
const Nav = preload("res://nav.gd")
var nv
const Net = preload("res://net.gd")
const Wu = preload("res://wu.gd")
const Rush = preload("res://rush.gd")
const Chaos = preload("res://chaos.gd")
const HellRide = preload("res://hellride.gd")
const Hill = preload("res://hill.gd")
var hill = Hill.new(self)   # 高低差の狩り・骸の鎖・見張りの鐘
var coach_show = null       # 悪魔の馬車で運ばれる場面
var wu                       # みんなとつながる画面・村の人との話
var rush                     # 突撃
var chs = Chaos.new(self)
var f5 = preload("res://foe5.gd").new(self)      # 新しい敵の動きと撃ち方
var g5 = preload("res://god5.gd").new(self)      # 神々の召喚
var page := ""               # wu.gd の、開いている画面
var maps := {}               # 買った地図 {"難易度:階": true}
var map_ex := PackedByteArray()   # 捜索隊が調べた場所
var cid := ""                # このキャラクターの番号
var mm_big := 0              # 地図 0=小 1=大 2=しまう
var net = null             # みんなで遊ぶ
func is_guest() -> bool:
	return net != null and net.live_on and net.role == "guest"
## 完全3D（背中ごしの視点）か
func tp_on() -> bool:
	return v25_on and v25 != null and v25.tp
## 世界の向き u を、絵の向き face に直す（完全3Dでは世界の角度をそのまま使う）
func face_of(p: Vector2, u: Vector2) -> float:
	return u.angle() if tp_on() else (iso(p + u) - iso(p)).angle()
## 画面の上下左右を、世界の向きに直す
func scr_dir(s: Vector2) -> Vector2:
	if tp_on():
		return v25.t3.dir(s.normalized())
	return (inv_iso(iso(ppos) + s.normalized() * 60.0) - ppos).normalized()
## p の高さ h のところが画面のどこか。見下ろしでは、これまでどおり足もとから px だけ上
func top_of(p: Vector2, h: float, px: float) -> Vector2:
	return v25.proj(p, h) if tp_on() else iso(p) + Vector2(0, -px)
func inv_ang(f: float) -> float:
	if tp_on():
		return f
	return (inv_iso(iso(ppos) + Vector2.from_angle(f) * 40.0) - ppos).angle()
var evc
var terr
var hor
var tac = Tactics.new()      # 護衛と敵の戦いの判断
var doll: Node = null       # 装備画面の人物
var insp: Node = null       # 品物を立体で見せる
const ICO_RAR := ["normal", "magic", "rare", "unique", "set", "elite", "class"]

func stat_icons():
	if stat_ic == null:
		stat_ic = Status.new(self)
	return stat_ic

## 技アイコンの切り出し位置（ブラウザ版の icoCv を焼いた一覧画像）
func ico_sk(id: String) -> Rect2:
	var i := IcoData.SK.find(id)
	if i < 0:
		i = 0
	return Rect2(float(i % 16) * 64.0, float(i / 16) * 64.0, 64.0, 64.0)

## 装備アイコンの切り出し位置（ブラウザ版の icoOf）。無ければ大きさ0
func ico_it(it: Dictionary) -> Rect2:
	var b := String(it.get("base", ""))
	if not IcoData.IT.has(b):
		return Rect2()
	var c := maxi(0, ICO_RAR.find(String(it.get("rar", "normal"))))
	return Rect2(float(c) * 64.0, float(int(IcoData.IT[b])) * 64.0, 64.0, 64.0)
var shop_open := false
var wp_open := false
var wps := {1: true}  # 登録済みのワープポイント（階層番号）
var sell_mode := false
var shop_stock: Array = []
var wobjs: Array = []  # 宝箱・祠
var obj_cache := {}
const OBJ_ANCH := {"chest0": Vector2(16, 27), "chest1": Vector2(28, 46), "merchant": Vector2(28, 67), "shrine_hp": Vector2(34, 66), "shrine_mp": Vector2(34, 66), "shrine_haste": Vector2(34, 66), "shrine_power": Vector2(34, 66), "shrine_guard": Vector2(34, 66), "shrine_fortune": Vector2(34, 66), "shrine_used": Vector2(24, 64)}
const SHRINE_T := ["hp", "mp", "haste", "power", "guard", "fortune", "undead"]
const SHRINE_N := {"hp": "生命の祠", "mp": "魔力の祠", "haste": "疾風の祠", "power": "剛力の祠", "guard": "守護の祠", "fortune": "財宝の祠", "undead": "死者の祠"}
var bonus_ene := 0
var pxp := 0.0
var stat_pts := 0
var skill_pts := 0
var p_str := 30
var p_dex := 20
var p_vit := 28
var p_ene := 10
var base_mp := 600.0
var area_lvl := 8
var drop_bonus := 1.0
var drop_chance := 0.06
var hover_item = null
var hover_pos := Vector2.ZERO
var test_eq := ""
var test_inv := false
var test_drops := 0
const BAG_N := 250   # 持ち物は 50個×5ページ（ブラウザ版と同じ）
const BAG_PG := 50
const BAG_COLS := 10
const DOLL_L := ["helm", "armor", "gloves", "ring", "weapon"]
const DOLL_R := ["amulet", "belt", "boots", "ring2", "shield"]
const EQ_ALL := ["weapon", "shield", "helm", "armor", "gloves", "belt", "boots", "amulet", "ring", "ring2"]
const EQN := {"helm": "兜", "amulet": "首飾り", "weapon": "武器", "armor": "鎧", "shield": "盾", "gloves": "手袋", "belt": "帯", "boots": "靴", "ring": "指輪", "ring2": "指輪", "altw": "予備武器", "alts": "予備盾"}
const MODR := {"ed": [50, 90], "addDmg": [6, 14], "fireDmg": [8, 20], "ar": [40, 90], "ls": [3, 7], "ms": [3, 7], "aspd": [10, 25], "crit": [6, 14], "critDmg": [25, 60], "meleeP": [10, 30], "bowP": [10, 30], "spellP": [15, 40], "fireP": [12, 28], "coldP": [12, 28], "lightP": [12, 28], "healP": [12, 30], "defP": [40, 90], "def": [8, 24], "hp": [20, 50], "mp": [20, 50], "str": [6, 14], "dex": [6, 14], "vit": [6, 14], "ene": [6, 14], "fres": [15, 35], "cres": [15, 35], "lres": [15, 35], "allres": [8, 18], "regen": [2, 6], "mspd": [10, 30], "dodge": [4, 10], "thorns": [6, 16], "dmgRed": [4, 10], "potP": [20, 50], "mregen": [1, 2.5], "block": [8, 16], "gf": [30, 80], "mf": [15, 40], "fcr": [8, 22], "xpP": [6, 16], "allSk": [1, 2]}
const CLSP := {"karate": ["str", "aspd", "ed", "meleeP", "crit", "hp", "vit", "dmgRed", "ls", "addDmg"], "ninja": ["dex", "crit", "critDmg", "aspd", "dodge", "mspd", "ed", "spellP", "ls", "addDmg"], "samurai": ["str", "ed", "crit", "critDmg", "meleeP", "ls", "hp", "ar", "aspd", "defP"], "lancer": ["str", "ed", "meleeP", "hp", "vit", "regen", "ar", "defP", "crit", "ls"], "onmyoji": ["ene", "spellP", "fcr", "mp", "mregen", "allSk", "fireP", "coldP", "lightP", "ms"], "warrior": ["str", "vit", "ed", "meleeP", "ls", "hp", "defP", "dmgRed", "regen", "addDmg"], "mage": ["ene", "spellP", "fcr", "mp", "mregen", "fireP", "coldP", "lightP", "allSk", "ms"], "healer": ["healP", "spellP", "ene", "vit", "hp", "regen", "mregen", "allres", "mp", "dmgRed"], "archer": ["dex", "bowP", "aspd", "crit", "critDmg", "ed", "ar", "mspd", "dodge", "mf"], "assassin": ["dex", "crit", "critDmg", "aspd", "ls", "dodge", "mspd", "ed", "addDmg", "ar"], "necromancer": ["ene", "spellP", "mp", "ms", "hp", "allSk", "mregen", "fcr", "ls", "thorns"], "warlock": ["ene", "spellP", "fireP", "mp", "ms", "allSk", "fcr", "ls", "hp", "thorns"]}
var bag_page := 0
var alt := {}            # 予備の武器セット {"weapon":…, "shield":…}（X で切替）
var sw := 0              # いまの武器セット 0=Ⅰ 1=Ⅱ
var stash: Array = []    # 倉庫 250個
var stash_open := false
var st_page := 0
var sold: Array = []     # 買い戻し（売った品 最大30個・48時間）[{it, p, t}]
var shop_bb := false     # 店の一覧を買い戻しに切替

var grade_mat: ShaderMaterial
var set_open := false
var set_tab := 0
const SET_PATH := "user://settings.json"
var gs := {"vmode": 2, "look": 1.0, "looki": false, "bright": 1.0, "dark": 1.0, "bloom": 1.0, "shadow": true, "res3d": 1.0, "autoq": true, "ultra": false, "shake": 1.0, "fps": 0,
	"keymv": 1, "gsv": 2, "tab": 0, "uis": 1.0, "tsk": {}, "dmgin": 1.0, "ehp": 1.0, "xpm": 1.0, "mnum": 1.0, "mmz": 2.4, "zoom": 0.0, "cy": 0.0, "cp": 52.0, "tpd": 5.4, "tod": true, "ghost": true, "vol": 1.0, "musv": 1.0, "sfxv": 1.0, "scare": true, "fear": 2, "chatop": 0.5, "chatfade": true, "mute": false}
const SET_TABS := ["画面", "ゲーム", "音"]
# [キー, 表示名, 種類(t=ON/OFF n=数値 c=選択), 最小, 最大, 刻み]
const SET_R := [
	[["vmode", "表示モード", "c", [0, 1, 2, 3], ["通常（2D）", "2.5D（試験）", "見下ろし3D", "完全3D"]], ["ultra", "最高画質モード（重い）", "t"], ["look", "見回す速さ（完全3D）", "n", 0.3, 2.5, 0.1], ["looki", "見回しの上下を逆に", "t"], ["bright", "明るさ", "n", 0.6, 1.6, 0.1], ["dark", "闇の濃さ", "n", 0.4, 1.3, 0.1], ["bloom", "光のにじみ", "n", 0.0, 2.0, 0.25],
	["shadow", "影", "t"], ["res3d", "描画の細かさ", "n", 0.5, 1.0, 0.25], ["autoq", "重いとき自動で軽くする", "t"], ["shake", "画面の揺れ", "n", 0.0, 1.5, 0.25], ["fps", "フレーム上限", "c", [0, 30, 60, 120, 144]], ["full", "全画面", "t"]],
	[["tab", "タブレットモード", "c", [0, 1, 2], ["自動（指で触れたら）", "いつもON", "使わない"]], ["keymv", "キーでの移動", "c", [0, 1], ["矢印キーだけ", "WASD と 矢印"]], ["dmgin", "受けるダメージ", "n", 0.5, 2.0, 0.25], ["ehp", "敵の体力", "n", 0.5, 3.0, 0.25], ["xpm", "経験値", "n", 0.5, 3.0, 0.25], ["mnum", "敵の数（次の階から）", "n", 0.5, 2.0, 0.25], ["tod", "昼夜の変化", "t"], ["ghost", "夜の亡霊", "t"], ["scare", "びっくり演出（顔の大写し）", "t"], ["fear", "怖い演出の多さ", "c", [0, 1, 2], ["控えめ", "ふつう", "とても怖い"]], ["chatop", "チャット窓の濃さ", "n", 0.0, 1.0, 0.1], ["chatfade", "チャットを自動で薄くして消す", "t"]],
	[["vol", "全体の音量", "n", 0.0, 1.0, 0.1], ["musv", "音楽の大きさ", "n", 0.0, 1.5, 0.1], ["sfxv", "効果音の大きさ", "n", 0.0, 1.5, 0.1], ["mute", "ミュート", "t"]]]

func _gs_load() -> void:
	if FileAccess.file_exists(SET_PATH):
		var j = JSON.parse_string(FileAccess.get_file_as_string(SET_PATH))
		if j is Dictionary:
			for k in j:
				if gs.has(k):
					gs[k] = j[k]
			if int(j.get("gsv", 1)) < 2 and not OS.has_feature("mobile"):
				# PC版は最高画質(3D)を標準にした。古い設定は一度だけ切り替える
				gs["vmode"] = 2
				gs["gsv"] = 2
	_view_load()
	_gs_apply()

func _gs_save() -> void:
	var f := FileAccess.open(SET_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(gs))

func _gs_apply() -> void:
	_ehp_live()
	if grade_mat:
		grade_mat.set_shader_parameter("bright", float(gs["bright"]))
		grade_mat.set_shader_parameter("bloom", float(gs["bloom"]))
	if bool(gs.get("ultra", false)) and int(gs["vmode"]) < 2:
		gs["vmode"] = 2        # 最高画質モードは3Dの画面で働く
	Engine.max_fps = int(gs["fps"])
	var mb := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(mb, linear_to_db(maxf(0.0001, float(gs["vol"]))))
	AudioServer.set_bus_mute(mb, bool(gs["mute"]))
	if snd != null and AudioServer.get_bus_index("SFX") >= 0:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(0.0001, float(gs["sfxv"]))))
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("MUS"), linear_to_db(maxf(0.0001, float(gs["musv"]))))

func set_rows() -> Array:
	return SET_R[set_tab]

func set_panel() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - 340.0, 70.0, 680.0, 570.0)

func set_tab_rect(i: int) -> Rect2:
	var p := set_panel()
	return Rect2(p.position.x + 40.0 + float(i) * 200.0, p.position.y + 62.0, 190.0, 36.0)

func set_row_y(i: int) -> float:
	return set_panel().position.y + 112.0 + float(i) * (38.5 if set_rows().size() <= 10 else (33.0 if set_rows().size() <= 12 else 30.6))

func set_minus(i: int) -> Rect2:
	return Rect2(set_panel().position.x + 400.0, set_row_y(i), 40.0, 30.0)

func set_plus(i: int) -> Rect2:
	return Rect2(set_panel().position.x + 600.0, set_row_y(i), 40.0, 30.0)

func set_back() -> Rect2:
	var p := set_panel()
	return Rect2(p.position.x + 240.0, p.position.y + p.size.y - 56.0, 200.0, 40.0)

func set_val_text(r: Array) -> String:
	var k: String = r[0]
	if k == "full":
		return "ON" if get_window().mode == Window.MODE_FULLSCREEN else "OFF"
	var v = gs[k]
	match String(r[2]):
		"t":
			return "ON" if bool(v) else "OFF"
		"c":
			if r.size() > 4:
				return String((r[4] as Array)[maxi(0, (r[3] as Array).find(int(v)))])
			return "上限なし" if int(v) == 0 else "%d" % int(v)
	if k in ["ehp", "dmgin", "xpm", "mnum"]:
		return "x%.2f" % float(v)
	return "%d%%" % int(round(float(v) * 100.0))

func _set_step(r: Array, dir: int) -> void:
	var k: String = r[0]
	match String(r[2]):
		"t":
			if k == "full":
				var w := get_window()
				w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			else:
				gs[k] = not bool(gs[k])
		"n":
			gs[k] = snappedf(clampf(float(gs[k]) + float(r[5]) * float(dir), float(r[3]), float(r[4])), 0.01)
		"c":
			var opts: Array = r[3]
			var ix := opts.find(int(gs[k]))
			ix = clampi(ix + dir, 0, opts.size() - 1)
			gs[k] = opts[ix]
	_gs_apply()
	_gs_save()

func _set_click(p: Vector2) -> void:
	for i in SET_TABS.size():
		if set_tab_rect(i).has_point(p):
			set_tab = i
			return
	if set_back().has_point(p):
		set_open = false
		return
	var rows := set_rows()
	for i in rows.size():
		var r: Array = rows[i]
		if String(r[2]) == "t":
			if Rect2(set_panel().position.x + 400.0, set_row_y(i), 240.0, 30.0).has_point(p):
				_set_step(r, 1)
				return
		else:
			if set_minus(i).has_point(p):
				_set_step(r, -1)
				return
			if set_plus(i).has_point(p):
				_set_step(r, 1)
				return

var v25 = null
var v25_on := false
var v25_test := false
var hq_test := false
var hq_on := false
var map_serial := 0

func _set_v25(on: bool) -> void:
	if on and v25 == null:
		v25 = preload("res://view25.gd").new()
		add_child(v25)
		v25.setup(self)
	v25_on = on
	if v25:
		v25.set_on(on)
	cam.position_smoothing_enabled = not on
	if floor_layer:
		floor_layer.visible = not on
	if wall_layer:
		wall_layer.visible = not on

func iso(p: Vector2) -> Vector2:
	if v25_on:
		return v25.proj(p)
	return Vector2((p.x - p.y) * TW * 0.5, (p.x + p.y) * TH * 0.5)

func inv_iso(s: Vector2) -> Vector2:
	if v25_on:
		return v25.unproj(s)
	var a := s.x / (TW * 0.5)
	var b := s.y / (TH * 0.5)
	return Vector2((a + b) * 0.5, (b - a) * 0.5)

## 最高画質の3D素材で描いているか（true のとき、同じ物の絵は重ねて描かない）
func a4() -> bool:
	return hq_on and v25 != null and v25.a4_on()

func walkable(x: float, y: float) -> bool:
	var ix := int(floor(x))
	var iy := int(floor(y))
	if ix < 0 or iy < 0 or ix >= MW or iy >= MH:
		return false
	return map[iy * MW + ix] == 1 and not blk.has(iy * MW + ix)

func _ready() -> void:
	ThemeDB.fallback_font.set_cache_capacity(1500, 400)     # 文字の組みを覚えておく数。少ないと毎こま組み直しになって重い
	terr = Terrain.new(self)
	nv = Nav.new(self)
	evc = EvCard.new(self)
	call_deferred("_gs_load")
	rng.seed = 20261213
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--shot-after="):
			shot_after = float(a.substr(13))
		elif a.begins_with("--mult="):
			mult = int(a.substr(7))
		elif a.begins_with("--class="):
			cls = a.substr(8)
		elif a.begins_with("--near="):
			near_n = int(a.substr(7))
		elif a.begins_with("--eq="):
			test_eq = a.substr(5)
		elif a.begins_with("--inv"):
			test_inv = true
		elif a.begins_with("--drops="):
			test_drops = int(a.substr(8))
		elif a.begins_with("--floor="):
			start_floor = int(a.substr(8))
		elif a.begins_with("--diff="):
			diff = int(a.substr(7))
		elif a.begins_with("--ui="):
			test_ui = a.substr(5)
		elif a.begins_with("--jump="):
			test_jump_t = float(a.substr(7))
		elif a.begins_with("--off="):
			var po := a.substr(6).split(",")
			test_off = Vector2(float(po[0]), float(po[1]))
		elif a.begins_with("--ev="):
			test_ev = a.substr(5)
		elif a.begins_with("--auto="):
			auto_mode = int(a.substr(7))
		elif a == "--v25":
			v25_test = true
		elif a == "--hq":
			v25_test = true
			hq_test = true
		elif a.begins_with("--tod="):
			tod_t = float(a.substr(6)) * TOD_CYCLE
			tod_nf = 1.0 if float(a.substr(6)) > 0.7 else 0.0
			tod_sp = 0.5
			tod_jump = 3.0
		elif a.begins_with("--merc="):
			merc_on = Array(a.substr(7).split(","))
		elif a == "--touch":
			touch_mode = true
		elif a.begins_with("--do="):
			script_actions = a.substr(5)
	testing = OS.get_cmdline_user_args().size() > 0
	g_w = int(MW / GC) + 2
	floor_no = start_floor
	var sv := {} if testing else _read_save()
	if not sv.is_empty():
		floor_no = int(sv.get("floor", 1))
		diff = int(sv.get("diff", 0))
		cls = String(sv.get("cls", cls))
		sex = String(sv.get("sex", ""))
	enter_floor(floor_no)
	actors = Actors.new()
	actors.main = self
	actors.z_index = 2
	add_child(actors)
	# 光の演出（加算合成）：弾・火花・輪・松明などの「光るもの」を重ねる
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(0.35, Color(1, 1, 1, 0.45))
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 96
	gt.height = 96
	glow_tex = gt
	fx_node = Fx.new()
	fx_node.main = self
	fx_node.z_index = 3
	var fm := CanvasItemMaterial.new()
	fm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx_node.material = fm
	add_child(fx_node)
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	cam.zoom = Vector2(1.3, 1.3)
	if OS.get_environment("ZOOM") != "":
		zoom_to = float(OS.get_environment("ZOOM"))
	add_child(cam)
	cam.make_current()
	hor = Horror.new(self)
	story = Story.new()
	add_child(story)
	story.setup(self)
	talk = Talk.new()
	add_child(talk)
	talk.setup(self)
	wu = Wu.new()
	add_child(wu)
	wu.setup(self)
	rush = Rush.new()
	add_child(rush)
	rush.setup(self)
	snd = Snd.new()
	add_child(snd)
	var dl := CanvasLayer.new()
	dl.layer = 1
	add_child(dl)
	dark_rect = ColorRect.new()
	dark_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dsh := Shader.new()
	dsh.code = DARK_SHADER
	dark_mat = ShaderMaterial.new()
	dark_mat.shader = dsh
	dark_rect.material = dark_mat
	dl.add_child(dark_rect)
	var grd := ColorRect.new()
	grd.set_anchors_preset(Control.PRESET_FULL_RECT)
	grd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gsh := Shader.new()
	gsh.code = GRADE_SHADER
	var gm := ShaderMaterial.new()
	grade_mat = gm
	gm.shader = gsh
	grd.material = gm
	dl.add_child(grd)
	var cl := CanvasLayer.new()
	cl.layer = 2
	add_child(cl)
	weather = Weather.new()
	weather.main = self
	weather.set_anchors_preset(Control.PRESET_FULL_RECT)
	weather.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(weather)
	var eyl := Eyes.new()
	eyl.setup(self)
	cl.add_child(eyl)
	var drd := Dread.new()
	drd.setup(self, eyl.mat.get_shader_parameter("nt"))
	cl.add_child(drd)
	hud = Hud.new()
	hud.main = self
	hud.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(hud)
	minimap = Minimap.new()
	minimap.main = self
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.clip_contents = true
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.offset_left = -246.0
	minimap.offset_right = -14.0
	minimap.offset_top = 12.0
	minimap.offset_bottom = 172.0
	cl.add_child(minimap)
	tac.m = self
	doll = preload("res://doll.gd").new()
	doll.main = self
	add_child(doll)
	insp = preload("res://insp.gd").new()
	add_child(insp)
	bag.resize(BAG_N)
	stash.resize(BAG_N)
	if not testing or test_ui == "cloud":
		cloud = Cloud.new()
		cloud.main = self
		add_child(cloud)
		net = Net.new()
		net.main = self
		net.cl = cloud
		add_child(net)
	set_class(cls)
	if not sv.is_empty():
		eq = sv.get("eq", {})
		qs = sv.get("qs", {})
		picks = int(sv.get("picks", 0))
		sp_kills = int(sv.get("spk", 0))
		kills = int(sv.get("kills", 0))
		tickets = int(sv.get("tk", 0))
		mode = ""
		plvl = int(sv.get("lvl", 1))
		gold = int(sv.get("gold", 100))
		pots = sv.get("pots", pots)
		pxp = float(sv.get("xp", 0.0))
		bonus_vit = int(sv.get("bv", 0))
		bonus_str = int(sv.get("bs", 0))
		bonus_dex = int(sv.get("bd", 0))
		sk_lv = sv.get("skl", {})
		wps = sv.get("wps", {1: true})
		bonus_ene = int(sv.get("be", 0))
		stat_pts = int(sv.get("sp", 0))
		skill_pts = int(sv.get("kp", 0))
		bag = sv.get("bag", bag)
		bag.resize(BAG_N)
		alt = sv.get("alt", {})
		sw = int(sv.get("sw", 0))
		chests_n = int(sv.get("chn", 0))
		if story != null:
			story.seen = (sv.get("st", {}) as Dictionary).duplicate()
		for ek in EVI_K:
			evi[ek] = int(sv.get("evi", {}).get(ek, 0))
		merc_on = (sv.get("mc", []) as Array).duplicate()
		merc_gear = (sv.get("mg", {}) as Dictionary).duplicate(true)
		maps = (sv.get("mp", {}) as Dictionary).duplicate()
		cid = String(sv.get("cid", ""))
		if cid == "":
			cid = wu.ro_new()
		for ack in (sv.get("ac", {}) as Dictionary):
			acfg[ack] = sv["ac"][ack]
		stash = sv.get("stash", [])
		stash.resize(BAG_N)
		sold = sv.get("sold", [])
		recalc()
		php = pmaxhp
		pmp = pmaxmp
		_merc_spawn_all()
		_heal_save()
		recalc()
		backup(false)
	backup(true)
	if sv.is_empty():
		bag[0] = Items.make_scroll()
		bag[0]["cnt"] = 2
	if not testing or test_ui == "title" or test_ui == "pick":
		title_open = true
		title_pick = test_ui == "pick"
		title_sv = {"cls": cls, "lvl": plvl, "floor": floor_no} if not sv.is_empty() else {}
		title_ur = _sum(_read_save(true))
		if snd != null:
			snd.set_mood("title")
	booted = true
	if cloud != null and not testing:
		cloud.auto_login()
	if test_ui == "cloud":
		if OS.get_environment("CPAGE") == "choice":
			cloud.choice = {"sv": {"cls": "mage", "lvl": 45, "floor": 12}, "t": 1798400000}
		cloud.open_page(OS.get_environment("CPAGE") if OS.get_environment("CPAGE") != "" else "main")
	_test_setup()
	if test_ui == "pause":
		pause_open = true
	elif test_ui == "help":
		help_open = true
	elif test_ui == "settings":
		pause_open = true
		set_open = true
	if test_ui == "quest":
		quest_open = true
		quest_accept_all()
		kills += 30
	elif test_ui == "fence":
		ppos = Vector2(float(vrect.position.x) + 3.5, float(vrect.get_center().y) + 0.5)
	elif test_ui == "tp":
		ppos = ppos + Vector2(8, 0)
		use_portal()
		ppos = ppos + Vector2(4, 0)
	elif test_ui == "cow" or test_ui == "ghost":
		enter_special(test_ui)
		ppos = Vector2(20.5, 20.5)
	elif test_ui == "train" or test_ui == "train2":
		ppos = boss_c + Vector2(0, 4)
		train_last = -999.0
		train_start()
		if not train.is_empty():
			train["t"] = 19.0 if test_ui == "train" else 25.0
			ppos = Vector2(train["st"]) + Vector2(train["px"]) * -3.5 + Vector2(train["ax"]) * 1.0
			if OS.get_environment("TRV") != "":
				var tq := OS.get_environment("TRV").split(",")
				ppos = Vector2(train["st"]) + Vector2(train["px"]) * float(tq[0]) + Vector2(train["ax"]) * float(tq[1])
	elif test_ui == "char":
		plvl = 14
		stat_pts = 10
		skill_pts = 6
		recalc()
		php = pmaxhp
		pmp = pmaxmp
		char_open = true
	elif test_ui == "shop":
		ppos = npcs[1]["p"] + Vector2(1.5, 1.5)
		gold = 900
		shop_open = true
		inv_open = true
	elif test_ui == "stash":
		ppos = npcs[3]["p"] + Vector2(1.5, 1.5)
		stash_open = true
		inv_open = true
		for k in 23:
			stash[k] = Items.make(rng, 20, Items.RAR_ORDER[k % 6])
		for k in 60:
			bag[k + 2] = Items.make(rng, 12, Items.RAR_ORDER[k % 6])
		for k in 12:
			bag[70 + k] = Items.make(rng, 10 + k * 5, "class")
		plvl = 30
		bonus_str = 80
		recalc()
		auto_best()
		for k in bag.size():
			if bag[k] != null and String(bag[k]["slot"]) == "weapon":
				equip_from_bag(k, true)
				break
		swap_weapons()
		sell_bag(10)
		bag_sort(bag)
		stash_open = false
	elif test_ui == "cave":
		plvl = 30
		bonus_vit = 100
		recalc()
		php = pmaxhp
		enter_special("cave")
	elif test_ui.begins_with("wx_"):
		ppos = boss_c + Vector2(0, 4)
		wx_key = "%d:%s" % [floor_no, mode]
		wx_k = test_ui.substr(3)
		wx_a = 1.0
		wx_nx = 999.0
		wx_bt = 1.5
		plvl = 40
		bonus_vit = 200
		recalc()
		php = pmaxhp
	elif test_ui == "allsk":
		plvl = 50
		for tid in sk_ids():
			sk_lv[tid] = 2
		recalc()
		php = pmaxhp
		pmp = pmaxmp
	elif test_ui == "field":
		# 村の外で戦う試験用：高レベル・全技で主の部屋の近くから始める
		ppos = boss_c + Vector2(0, 4)
		if test_ev == "pond" and not ponds.is_empty():
			ppos = Vector2(ponds[0]["p"]) + Vector2(3.5, 1.0)
			ptarget = ppos
			test_ev = ""
		plvl = 45
		bonus_vit = 150
		bonus_str = 120
		bonus_ene = 80
		for tid in sk_ids():
			sk_lv[tid] = 6
		recalc()
		php = pmaxhp
		pmp = pmaxmp
		_merc_spawn_all()
	elif test_ui == "ac":
		acfg_open = true
	elif test_ui == "menu":
		menu_open = true
		stat_pts = 3
	elif test_ui == "gate":
		tickets = 2
		ppos = ppos + Vector2(8, 0)
		use_ticket()
		ppos = ppos + Vector2(4, 0)
	if test_off == Vector2(99, 99):
		ppos = wp_pos()
	elif test_off != Vector2.ZERO:
		ppos = ppos + test_off
	if test_ev == "dread":
		test_ev = ""
		maoes.append({"p": ppos + Vector2(3.5, 0.5), "t": 4.0, "d0": 5.0, "r": 2.6, "lo": 1.0, "hi": 2.0, "el": "phys", "pois": false})
		maoes.append({"p": ppos + Vector2(-3.5, -1.5), "t": 4.0, "d0": 5.0, "r": 2.2, "lo": 1.0, "hi": 2.0, "el": "fire", "pois": false})
		maoes.append({"p": ppos + Vector2(0.5, -4.5), "t": 4.0, "d0": 5.0, "r": 2.2, "lo": 1.0, "hi": 2.0, "el": "cold", "pois": false})
		eprojs.append({"p": ppos + Vector2(2, 3), "v": Vector2(0.01, 0.01), "life": 9.0, "dmg": 1.0, "t": 0, "el": "fire"})
		eprojs.append({"p": ppos + Vector2(-2, 3), "v": Vector2(0.01, 0.01), "life": 9.0, "dmg": 1.0, "t": 0, "el": "phys"})
	if test_ev != "":
		fire_event(test_ev)
	if near_n > 0:
		_pack_near(near_n)
	ptarget = ppos
	cam.position = iso(ppos)
	cam.reset_smoothing()

# テスト用：敵の一部をプレイヤーの近くに集める
func _pack_near(n: int) -> void:
	var k := 0
	var tries := 0
	while k < mini(n, e_count) and tries < n * 60:
		tries += 1
		var p := ppos + Vector2(rng.randf_range(-9, 9), rng.randf_range(-9, 9))
		if walkable(p.x, p.y) and p.distance_to(ppos) > 2.5:
			e_pos[k] = p
			k += 1

# ---------- 階層の切り替え ----------
func enter_floor(f: int) -> void:
	if is_guest() and not net.allow:
		msg_text = "階を移るのは、ホスト（世界の持ち主）だけです"
		msg_t = 3.0
		return
	specials.clear()
	if hor != null:
		hor.reset()
	portal_on = false
	quest_open = false
	ev_t = 20.0
	floor_no = clampi(f, 1, Areas.FLOORS)
	var a: Array = Areas.area(floor_no)
	pal = Areas.PAL[a[0]]
	if mode == "cow":
		pal = {"fl": Color(0.30, 0.40, 0.22), "wl": Color(0.14, 0.10, 0.07), "en": Color(1, 1, 1), "bg": Color(0.06, 0.08, 0.05)}
	elif mode == "ghost":
		pal = {"fl": Color(0.16, 0.24, 0.26), "wl": Color(0.05, 0.09, 0.10), "en": Color(0.6, 1.0, 0.85), "bg": Color(0.02, 0.05, 0.06)}
	elif mode == "cave":
		pal = {"fl": Color(0.2, 0.2, 0.22), "wl": Color(0.07, 0.07, 0.09), "en": Color(0.9, 0.8, 0.8), "bg": Color(0.02, 0.02, 0.03)}
	RenderingServer.set_default_clear_color(pal["bg"])
	rng.seed = 20261213 + floor_no * 131 + diff * 7919 + (99991 if mode != "" else 0) + (4421 if mode == "cave" else 0)
	train = {}
	gate_on = false
	ground.clear()
	loot.clear()
	projs.clear()
	rings.clear()
	pillars.clear()
	rifts.clear()
	boss = {}
	stairs_on = false
	area_lvl = Areas.area_lvl(floor_no, diff) + (2 if mode == "cave" else 0)
	drop_bonus = 1.0 + float(floor_no) * 0.12 + float(diff) * 0.8
	if mode == "":
		_gen_map()
	elif mode == "cave":
		_gen_cave()
	else:
		_gen_special()
	_build_floor()
	_build_enemies()
	_spawn_boss()
	wobjs.clear()
	traps.clear()
	ponds.clear()
	decals.clear()
	ills.clear()
	ev5 = {}
	ev4 = {}
	ev3 = {}
	dread_t = 0.0
	shop_open = false
	wp_open = false
	if mode == "":
		wps[floor_no] = true
	if mode == "":
		_spawn_npcs()
		_spawn_wobjs()
	else:
		npcs = []
		stalls = []
	moving = false
	ptarget = ppos
	atk_target = -1
	banner_t = 0.0
	if talk != null and booted:
		_floor_major()
	if story != null and booted:
		story.on_floor()
	_merc_spawn_all()
	if net != null:
		net.on_floor()
	save_game()
	if cam:
		cam.position = iso(ppos)
		cam.reset_smoothing()

const SMITH_AT := Vector2(11.0, 4.6)      # 鍛冶場の場所（村の中心から）
func _spawn_npcs() -> void:
	# ブラウザ版と同じ配置の村（家14軒・像・屋台・荷車・旗・街灯・NPC）
	var c := village_c
	stalls = []
	npcs = [
		{"p": c + Vector2(-3.2, -1.2), "name": "村長", "kind": "elder", "col": Color(0.9, 0.75, 0.4)},
		{"p": c + Vector2(-1.4, -5.8), "name": "行商人ハルド", "kind": "shop", "col": Color(0.5, 0.7, 1.0)},
		{"p": c + Vector2(3.6, 0.8), "name": "癒し手", "kind": "heal", "col": Color(0.6, 1.0, 0.7)},
		{"p": c + Vector2(-7.2, -1.0), "name": "倉庫", "kind": "stash", "col": Color(0.8, 0.6, 0.35)},
		{"p": c + SMITH_AT + Vector2(-0.62, 0.72), "name": "鍛冶屋ドルガン", "kind": "smith", "col": Color(1.0, 0.62, 0.3)},
		{"p": c + Vector2(-4.8, -9.7), "name": "取引職人 ガルド", "kind": "trader", "col": Color(1.0, 0.84, 0.45)},
		{"p": c + Vector2(8.0, -7.1), "name": "旅の商人 トーマ", "kind": "villager", "col": Color(0.6, 1.0, 0.7)},
		{"p": c + Vector2(4.8, -3.6), "name": "見張り ガイル", "kind": "guard", "col": Color(0.6, 1.0, 0.7)},
		{"p": c + Vector2(13.2, -1.2), "name": "悪魔の馬車", "kind": "coach", "col": Color(1.0, 0.54, 0.4)}
	]
	vil_objs.clear()
	vil_lights.clear()
	blk.clear()
	for i in terr.solid:
		blk[i] = true
	for l in VilData.LAY:
		var wp: Vector2 = c + Vector2(float(l[1]), float(l[2]))
		var m: Array = VilData.META[l[0]]
		var vo := {"i": int(l[0]), "p": wp, "k": wp.x + wp.y, "ax": float(m[0]), "ay": float(m[1]), "kind": String(l[3])}
		if String(l[3]) == "npc":
			vo["home"] = wp
			vo["cur"] = wp
			vo["tgt"] = wp
			vo["wt"] = rng.randf_range(0.5, 6.0)
			vo["fl"] = false
			vo["fd"] = Vector2(0.3, 1.0)
			vo["stp"] = 0.0
			vo["walk"] = false
			vo["link"] = -1
			for ni in npcs.size():
				if Vector2(npcs[ni]["p"]).distance_to(wp) < 0.2:
					vo["link"] = ni
		vil_objs.append(vo)
		var kind: String = l[3]
		if kind == "lamp":
			vil_lights.append([wp, 170.0, Color(1.0, 0.67, 0.31, 0.8), 60.0])
		elif kind == "bonfire":
			vil_lights.append([wp, 230.0, Color(1.0, 0.6, 0.28, 0.9), 20.0])
		elif kind == "church":
			vil_lights.append([wp, 260.0, Color(1.0, 0.45, 0.2, 0.7), 40.0])
		var br := Vector2i(0, 0)
		if kind == "house":
			br = Vector2i(2, 1)
		elif kind == "church":
			br = Vector2i(3, 1)
		elif kind == "tower":
			br = Vector2i(1, 1)
		elif kind == "statue" or kind == "stash" or kind == "coach":
			br = Vector2i(1, 1) if kind != "statue" else Vector2i(0, 0)
		if kind == "coach":       # 車の前につながれた2頭の馬
			for dx in range(2, 5):
				for dy in range(-1, 2):
					blk[(int(floor(wp.y)) + dy) * MW + int(floor(wp.x)) + dx] = true
		if kind == "house" or kind == "church" or kind == "tower" or kind == "statue" or kind == "stash" or kind == "coach" or kind == "stall" or kind == "cart":
			for dy in range(-br.y, br.y + 1):
				for dx in range(-br.x, br.x + 1):
					var bx := int(floor(wp.x)) + dx
					var by := int(floor(wp.y)) + dy
					if bx >= 0 and by >= 0 and bx < MW and by < MH:
						blk[by * MW + bx] = true
	vil_lights.append([c + SMITH_AT + Vector2(-1.0, 0.0), 210.0, Color(1.0, 0.5, 0.18, 0.95), 40.0])
	for q in [Vector2(-2.3, -0.8), Vector2(-1.4, -0.8), Vector2(-0.5, -0.8), Vector2(0.3, 0.5), Vector2(1.1, 0.4), Vector2(1.2, -1.0), Vector2(2.1, -1.0)]:
		var fp: Vector2 = c + SMITH_AT + q
		blk[int(floor(fp.y)) * MW + int(floor(fp.x))] = true
	vil_objs.sort_custom(func(a, b): return a["k"] < b["k"])

## 最高画質用：Blenderで描き込んだ村の部品（assets/hq/）。画像名と、足元の位置・大きさ（等倍ピクセル）
var hq_meta := {}
const HQ_VIL := {0: "house0", 1: "house1", 2: "house2", 3: "house3", 5: "house0", 6: "house1", 7: "house2", 8: "house3", 9: "house0", 10: "house1", 12: "house2", 13: "house3",
	210: "tomb", 212: "tomb", 224: "tree0", 225: "tree1", 226: "tree2", 227: "grave0", 228: "grave1", 229: "grave2", 20: "lamp", 18: "cart"}

func _hq_tex(i: int) -> Texture2D:
	if not HQ_VIL.has(i):
		return null
	var key := 10000 + i
	if vil_tex.has(key):
		return vil_tex[key]
	var nm: String = HQ_VIL[i]
	var path := "res://assets/hq/%s.png" % nm
	var tx: Texture2D = null
	if ResourceLoader.exists(path):
		tx = load(path)
	if tx == null:
		var im := Image.load_from_file(path)
		if im != null:
			tx = ImageTexture.create_from_image(im)
	if tx != null and hq_meta.is_empty():
		var f := FileAccess.open("res://assets/hq/hq.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				hq_meta = d
	if tx != null and not hq_meta.has(nm):
		tx = null
	vil_tex[key] = tx
	return tx

func _vil_tex(i: int) -> Texture2D:
	if vil_tex.has(i):
		return vil_tex[i]
	var path := "res://assets/vil/v%d.png" % i
	var tx: Texture2D = null
	if ResourceLoader.exists(path):
		tx = load(path)
	if tx == null:
		var im := Image.load_from_file(path)
		if im != null:
			tx = ImageTexture.create_from_image(im)
	vil_tex[i] = tx
	return tx

var vnpc_sort := 0.0
var smith_t := 0.0
var smith_hit := false
var was_vil := false

## 村人の歩行：しばらく立ち止まって息をし、やがて近くの別の場所へ歩いていく（歩く間だけ体が弾み、向きが変わる）
func _update_vil_npcs(dt: float) -> void:
	if mode != "" or vil_objs.is_empty():
		return
	# 鍛冶屋が槌を打つ：火花と音
	if npcs.size() > 4:
		var sd := ppos.distance_to(npcs[4]["p"])
		if sd < 14.0:
			smith_t += dt
			if smith_t > 1.7:
				smith_t = 0.0
				smith_hit = false
			if smith_t > 0.32 and not smith_hit:
				smith_hit = true
				sparks(village_c + SMITH_AT + Vector2(0.15, 0.5), Color(1.0, 0.65, 0.2), 9, 3.0)
				if sd < 10.0 and not testing:
					snd.play("anvil_far", lerpf(-8.0, -26.0, sd / 10.0))
		if _in_village() != was_vil:
			was_vil = not was_vil
			if was_vil and bool(acfg.get("arep", false)):
				Smith.auto(self)
	var moved := false
	for o in vil_objs:
		if String(o["kind"]) != "npc":
			continue
		var cur: Vector2 = o["cur"]
		var near_p := cur.distance_to(ppos) < 3.0
		if near_p:
			# 話しかけられそうなら立ち止まって主人公の方を向く
			o["walk"] = false
			o["fd"] = ppos - cur
			var sd := iso(ppos).x - iso(cur).x
			if absf(sd) > 4.0:
				o["fl"] = sd < 0.0
			o["wt"] = maxf(float(o["wt"]), 0.8)
		elif bool(o["walk"]):
			var tg: Vector2 = o["tgt"]
			var dv := tg - cur
			o["fd"] = dv
			var dl := dv.length()
			var stp := 0.95 * dt
			if dl <= stp + 0.05:
				o["cur"] = tg
				o["walk"] = false
				o["wt"] = rng.randf_range(3.0, 9.0)
			else:
				var nx := cur + dv / dl * stp
				if walkable(nx.x, nx.y):
					o["cur"] = nx
					o["stp"] = float(o["stp"]) + dt * 8.0
					var sdx := iso(tg).x - iso(cur).x
					if absf(sdx) > 0.5:
						o["fl"] = sdx < 0.0
					moved = true
				else:
					o["walk"] = false
					o["wt"] = 1.0
		else:
			o["wt"] = float(o["wt"]) - dt
			if float(o["wt"]) <= 0.0:
				var h: Vector2 = o["home"]
				var cand := h + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
				if walkable(cand.x, cand.y) and cand.distance_to(cur) > 1.0 and _los(cur, cand):
					o["tgt"] = cand
					o["walk"] = true
				else:
					o["wt"] = 0.5
		var c2: Vector2 = o["cur"]
		o["k"] = c2.x + c2.y
		var lk: int = int(o["link"])
		if lk >= 0 and lk < npcs.size():
			npcs[lk]["p"] = c2
	if moved:
		vnpc_sort -= dt
		if vnpc_sort <= 0.0:
			vnpc_sort = 0.4
			vil_objs.sort_custom(func(a, b): return a["k"] < b["k"])

func _draw_village(n: Node2D, behind: bool) -> void:
	if mode != "":
		return
	var pk := ppos.x + ppos.y
	for o in vil_objs:
		if (o["k"] < pk) != behind:
			continue
		var wp: Vector2 = o["p"]
		if String(o["kind"]) == "npc":
			wp = o["cur"]
		if absf(wp.x - ppos.x) + absf(wp.y - ppos.y) > 44.0:
			continue
		if hq_on and v25 != null and v25.has_prop(int(o["i"])):
			continue
		var tx := _vil_tex(o["i"])
		if tx != null:
			var ok: String = o["kind"]
			var ph: float = Vector2(o["p"]).x * 1.7 + Vector2(o["p"]).y * 0.9
			var base := iso(wp)
			var rot := 0.0
			var scl := Vector2.ONE
			if ok == "npc":
				var cp: Vector2 = o["cur"]
				base = iso(cp)
				var br := sin(t_total * 1.9 + ph)
				if bool(o["walk"]):
					var sp := float(o["stp"])
					base.y -= absf(sin(sp)) * 2.6
					rot = 0.035 * sin(sp)
					scl = Vector2(1.0, 1.0 + 0.012 * sin(sp * 2.0))
				else:
					scl = Vector2(1.0 - 0.005 * br, 1.0 + 0.012 * br)
				if bool(o["fl"]):
					scl.x = -scl.x
			elif ok == "coach" or ok == "cart":
				# 馬車：馬が足踏みして車体がわずかに揺れる
				base.y += sin(t_total * 2.3 + ph) * 0.9
				rot = 0.004 * sin(t_total * 1.6 + ph)
				scl = Vector2(1.0, 1.0 + 0.004 * sin(t_total * 3.1 + ph))
			elif ok == "banner":
				rot = 0.03 * sin(t_total * 1.7 + ph) + 0.012 * sin(t_total * 3.9 + ph)
			elif ok == "dead" or ok == "deadtree":
				rot = 0.006 * sin(t_total * 0.8 + ph)
			if ok == "npc" and hq_on:
				# 最高画質：体は3Dモデル。頭上の名前の帯だけ絵から描く
				if tp_on() and ppos.distance_to(o["cur"]) > 13.0:
					continue
				var cut2: float = float({215: 24, 216: 24, 217: 26, 218: 30, 219: 30}.get(int(o["i"]), 26))
				n.draw_set_transform(iso(Vector2(o["cur"])) if not tp_on() else v25.proj(o["cur"], 1.95) + Vector2(0, float(o["ay"]) - 28.0 - cut2), 0.0, Vector2.ONE)
				n.draw_texture_rect_region(tx, Rect2(-Vector2(o["ax"], o["ay"] - 28.0), Vector2(tx.get_width(), cut2)), Rect2(0, 0, tx.get_width(), cut2))
				n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				continue
			if ok == "npc" and scl.x < 0.0:
				# 名前の文字が絵に入っているので、文字は反転させず体だけ左右反転する
				var tw: float = tx.get_width()
				var th: float = tx.get_height()
				var cut: float = float({215: 24, 216: 24, 217: 26, 218: 30, 219: 30}.get(int(o["i"]), 26))
				var anc := Vector2(o["ax"], o["ay"])
				n.draw_set_transform(iso(Vector2(o["cur"])), 0.0, Vector2.ONE)
				n.draw_texture_rect_region(tx, Rect2(-anc, Vector2(tw, cut)), Rect2(0, 0, tw, cut))
				n.draw_set_transform(base, rot, scl)
				n.draw_texture_rect_region(tx, Rect2(-anc + Vector2(0, cut), Vector2(tw, th - cut)), Rect2(0, cut, tw, th - cut))
				n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				continue
			n.draw_set_transform(base, rot, scl)
			var htx: Texture2D = _hq_tex(int(o["i"])) if hq_on else null
			if htx != null:
				var hm: Array = hq_meta[HQ_VIL[int(o["i"])]]
				n.draw_texture_rect(htx, Rect2(-Vector2(float(hm[0]), float(hm[1])), Vector2(float(hm[2]), float(hm[3]))), false)
			elif VilData.HI.has(o["i"]):
				var sz: Vector2 = Vector2(VilData.META[o["i"]][2], VilData.META[o["i"]][3])
				n.draw_texture_rect(tx, Rect2(-Vector2(o["ax"], o["ay"]), sz), false)
			else:
				n.draw_texture(tx, -Vector2(o["ax"], o["ay"]))
			n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if o["kind"] == "bonfire":
			var vc := iso(wp)
			var fl := 1.0 + 0.2 * sin(t_total * 11.0)
			n.draw_colored_polygon(PackedVector2Array([vc + Vector2(-9, -2), vc + Vector2(9, -2), vc + Vector2(0, -26 * fl)]), Color(1.0, 0.45, 0.1, 0.9))
			n.draw_colored_polygon(PackedVector2Array([vc + Vector2(-5, -2), vc + Vector2(5, -2), vc + Vector2(0, -15 * fl)]), Color(1.0, 0.85, 0.3))

func _spawn_boss() -> void:
	var a: Array = Areas.area(floor_no)
	var bd: Array = BOSS_DEF[clampi(floor_no - 1, 0, BOSS_DEF.size() - 1)]
	var bn: String = a[3]
	if mode == "cow":
		bn = "牛王"
		bd = ["cow", 10.0, 2.2, []]
	elif mode == "ghost":
		bn = "幽冥の車掌"
		bd = ["reaper2" if MonData.MT.has("reaper2") else "wraith", 6.0, 1.9, []]
	elif mode == "cave":
		bn = HIDN[int(a[0])]
		bd = [bd[0], float(bd[1]) * 1.25, float(bd[2]) * 1.15, bd[3]]
	# makeMon(type, mlvl+2, {boss, hpM, dmgM})
	var ml := area_lvl + 2 + (5 if mode == "ghost" else 0)
	var mt: Dictionary = MonData.MT[bd[0]]
	var ex: Array = MonData.EXT.get(bd[0], [10.0, 30.0, 1.0])
	var mx: float = round(float(mt["hp"]) * (1.0 + 0.16 * float(ml - 1)) * Areas.DHP[diff] * float(bd[1]) * ehp_k(ml, true))
	var dm: float = (float(mt["dmg"][0]) + float(mt["dmg"][1])) * 0.5 * (1.0 + 0.07 * float(ml - 1)) * Areas.DDMG[diff] * float(bd[2])
	boss = {"p": boss_c, "hp": mx, "max": mx, "name": bn, "alive": true, "nova": 4.0, "tele": 0.0, "type": bd[0], "dmg": dm, "spd": float(mt["spd"]) * 1.2,
		"rng": float(mt["rng"]), "acd": float(mt["cd"]), "cd": 1.0, "ar": float(ex[1]) * (1.0 + float(ml) * 0.06), "sp": bd[3], "spT": rng.randf_range(3.0, 5.0), "cs": "", "own": [],
		"rew": mode == "" and (floor_no >= 6 or diff > 0), "ml": ml, "dkk": (["dread", "blackout"] if floor_no >= 9 else (["dread"] if floor_no >= 4 else [])), "dks": {}}
	maoes.clear()

func _maoe(at: Vector2, delay: float, r: float, dm: float, el: String, pois: bool = false) -> void:
	if not walkable(at.x, at.y):
		return
	maoes.append({"p": at, "t": delay, "d0": delay, "r": r, "lo": dm * 0.8, "hi": dm * 1.2, "el": el, "pois": pois})

## 主の技（ブラウザ版 bossSpecial）：炎の輪・隕石・召喚・鎖・呪い・突進・毒液・地割れ
func boss_special(force: String = "") -> void:
	var sps: Array = boss["sp"]
	if sps.is_empty() and force == "":
		return
	var sp: String = force if force != "" else tac.boss_pick(sps)
	if sp == "both":
		sp = "nova" if rng.randf() < 0.5 else "meteor"
	var bp: Vector2 = boss["p"]
	var dm2: float = float(boss["dmg"]) * 2.0
	var dp := bp.distance_to(ppos)
	match sp:
		"nova":
			var n := 16 if float(boss["hp"]) < float(boss["max"]) * 0.5 else 11
			var off := rng.randf() * TAU
			for k in n:
				eprojs.append({"p": bp, "v": Vector2.from_angle(off + float(k) / float(n) * TAU) * 5.5, "life": 2.4, "dmg": dm2 * 0.35, "t": 0, "el": "fire"})
			sfx("boom")
			add_ring(bp, 2.8, 0.4, Color(1.0, 0.48, 0.23))
		"meteor":
			for k in 3:
				_maoe(ppos + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5)), 1.3 + float(k) * 0.25, 2.0, dm2 * 0.8, "fire")
		"summon":
			var live: Array = []
			for k in boss["own"]:
				if e_alive[k] == 1:
					live.append(k)
			if live.size() < 8:
				var fam: Array = []
				for t in mon_types:
					if float(MonData.MT[t]["rng"]) == 0.0 and float(MonData.MT[t]["spd"]) > 0.0:
						fam.append(t)
				if fam.is_empty():
					fam = ["zombie"]
				add_ring(bp, 2.0, 0.6, Color(1.0, 0.55, 0.35))
				sfx("cast")
				for k in 3:
					var a := float(k) * 2.09 + rng.randf()
					var ni := spawn_enemy(String(fam[rng.randi() % fam.size()]), bp + Vector2.from_angle(a) * 2.0, 1.0)
					if ni >= 0:
						live.append(ni)
				boss["own"] = live
			else:
				boss_special("nova")
		"pull":
			if dp > 3.0 and p_pull.is_empty() and p_freeze <= 0.0:
				eprojs.append({"p": bp, "v": (ppos - bp).normalized() * 15.0, "life": 1.2, "dmg": dm2 * 0.25, "t": 0, "el": "phys", "fx": "hook", "own": -1})
				sfx("swing")
			else:
				boss["spT"] = 0.8
		"curse":
			spawn_curse(ppos, ["bind", "slow", "amp"][rng.randi() % 3], 1.9)
		"charge":
			if dp > 2.5:
				boss["cs"] = "w"
				boss["cw"] = 0.75
				boss["chit"] = false
				boss["cdir"] = (ppos - bp).normalized()
				sfx("swing")
			else:
				boss["spT"] = 0.8
		"spit":
			for k in 4:
				_maoe(ppos + Vector2(rng.randf_range(-2.8, 2.8), rng.randf_range(-2.8, 2.8)), 1.1 + float(k) * 0.18, 1.5, dm2 * 0.45, "psn", true)
			sfx("cast")
		"quake":
			shake = maxf(shake, 0.15)
			for ring in 2:
				for k in 8:
					var qa := float(k) / 8.0 * TAU + float(ring) * 0.39
					_maoe(bp + Vector2.from_angle(qa) * (2.2 + float(ring) * 2.4), 0.9 + float(ring) * 0.35 + float(k) * 0.04, 1.25, dm2 * 0.5, "phys")
			sfx("boom")

func boss_hurt(d: float) -> void:
	if boss.is_empty() or not boss["alive"]:
		return
	if is_guest() and not net.mirror:
		var gd: float = float(boss["max"]) if cheat("one") else d * dmg_mult
		net.hit(Net.EB, gd)
		boss["hp"] = maxf(1.0, float(boss["hp"]) - gd)
		return
	boss["hp"] -= d * dmg_mult + (1.0e9 if cheat("one") else 0.0)
	if boss["hp"] <= 0.0 and boss.get("rew", false):
		# 時戻し：一度だけ体力4割で蘇る
		boss["rew"] = false
		boss["hp"] = round(float(boss["max"]) * 0.4)
		shake = maxf(shake, 0.6)
		flash = maxf(flash, 0.3)
		msg_text = "時が巻き戻る…　ボスが蘇った！"
		msg_t = 3.5
		tone("sine", 1000.0, 120.0, 0.8, 0.12)
		add_ring(boss["p"], 4.0, 0.8, Color(0.62, 0.88, 1.0))
		return
	if boss["hp"] <= 0.0:
		boss["alive"] = false
		if story != null:
			story.boss_down()
		maoes.clear()
		ev3_drop(true, false)
		if blackout_t > 1.4:
			blackout_t = 1.4
			msg_text = "闇が晴れていく…"
		kills += 1
		wu.cq_kill(true, false)
		gain_xp(round((8.0 + float(area_lvl + 2) * 4.0) * 12.0))
		_drop_misc(boss["p"], true, false)
		stairs_on = true
		if mode == "":
			_qst()["bd"] = true
		elif mode == "cave":
			# 洞窟の主の戦利品（hidLoot）
			_qst()["hd"] = true
			for k in 3:
				ground.append({"p": boss["p"] + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)), "item": Items.gen(rng, area_lvl + 3, {"mf": float(pst.get("mf", 0.0)) + 80.0, "minRar": "rare" if k == 0 else "magic"})})
			gold += int(round(rng.randf_range(80.0, 160.0) * (1.0 + float(area_lvl) * 0.6)))
			if _qst()["acc"]:
				msg_text = "【クエスト達成】洞窟の主 ― 村長に報告しよう"
				msg_t = 4.0
		ground.append({"p": boss["p"] + Vector2(1.5, 0.5), "item": Items.make_scroll()})
		msg_text = "%s を倒した！  階段が現れた" % boss["name"]
		msg_t = 4.0
		for k in 4:
			ground.append({"p": boss["p"] + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5)),
				"item": Items.make(rng, area_lvl + 2, Items.pick_rarity(rng, drop_bonus * 10.0))})
		if mode == "ghost":
			tickets += 1
			msg_text = "車掌が切符を落とした（切符 %d枚）  階段が現れた" % tickets
		elif mode == "cow":
			for k in 6:
				ground.append({"p": boss["p"] + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0)),
					"item": Items.make(rng, area_lvl + 4, Items.pick_rarity(rng, drop_bonus * 25.0))})
		elif rng.randf() < 0.25:
			tickets += 1
			msg_text += "  牛の切符を拾った（%d枚）" % tickets

# ---------- 恐怖イベント（ブラウザ版と同じ内容を移植）----------
func special_hurt(sp: Dictionary, d: float) -> void:
	sp["hp"] -= d * dmg_mult
	sp["flash"] = 0.12
	if sp["hp"] <= 0.0:
		kills += 1
		sp_kills += 1
		if snd != null:
			snd.play("die" if sp.has("md") else "shriek", 2.0, 0.8)
		if sp.has("prize"):
			hor._prize(sp["p"], true)
		if rng.randf() < 0.5:
			ground.append({"p": sp["p"], "item": Items.make(rng, area_lvl, Items.pick_rarity(rng, drop_bonus * 2.0))})

func _in_village() -> bool:
	return Rect2(vrect).grow(-1.0).has_point(ppos)

func tone(type: String, f0: float, f1: float, dur: float, vol: float) -> void:
	if snd != null:
		snd.tone(type, f0, f1, dur, vol)

## イベント用の敵を出す：遠くにいる敵を、指定の距離・方向へ呼び寄せる（ブラウザ版 evSpawn の代わり）
func ev_spawn(dist: float, ang: float, spd_m: float) -> int:
	var at := Vector2.ZERO
	var found := false
	for k in 10:
		var a2 := ang + float(k) * 0.63
		var d2 := dist * (0.7 if k > 4 else 1.0)
		var q := ppos + Vector2.from_angle(a2) * d2
		if walkable(q.x, q.y) and not in_vr(q):
			at = q
			found = true
			break
	if not found:
		return -1
	var best := -1
	var bd := 28.0
	for i in e_count:
		if e_alive[i] == 1 and e_el[i] == 0 and not e_name.has(i):
			var d: float = e_pos[i].distance_to(ppos)
			if d > bd:
				bd = d
				best = i
				if d > 45.0:
					break
	if best < 0:
		return -1
	e_pos[best] = at
	e_spd[best] *= spd_m
	e_face[best] = (ppos - at).angle()
	return best

## 近ごろ、その場所に主人公の技が当たったか
func hit_near(p: Vector2, r: float) -> bool:
	for q in projs:
		if Vector2(q["p"]).distance_to(p) < r:
			return true
	for q in rings:
		if float(q["t"]) < 0.1 and Vector2(q["p"]).distance_to(p) < r + float(q["r"]) and Color(q["col"]).r < 0.99:
			return true
	return false

func ev_near(lo: float, hi: float) -> Vector2:
	for k in 14:
		var q := ppos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(lo, hi)
		if walkable(q.x, q.y) and not in_vr(q):
			return q
	return Vector2(-1, -1)

func _gold_at(at: Vector2, lo: float, hi: float, k: float) -> void:
	loot.append({"p": at + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)), "kind": "gold", "amt": int(round(rng.randf_range(lo, hi) * (1.0 + float(area_lvl) * k)))})

func _item_at(at: Vector2, bonus_lv: int, mf: float, minr: String) -> void:
	ground.append({"p": at + Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7)), "item": Items.gen(rng, area_lvl + bonus_lv, {"mf": float(pst.get("mf", 0.0)) + mf, "minRar": minr})})

func _glow_at(at: Vector2, col: Color, r: float = 1.6) -> void:
	add_ring(at, r, 0.8, col)
	sparks(at, col, 14, 4.0)

func ev3_give(k: String, n: int = 1) -> void:
	evi[k] = int(evi.get(k, 0)) + n
	ftext(ppos + Vector2(0, -0.6), "+" + String(EVI_N[k]), EVI_C[k], 15)
	msg_text = "%s を手に入れた！（5〜8 キーで使う）" % String(EVI_N[k])
	msg_t = 3.0
	tone("sine", 700.0, 1200.0, 0.25, 0.08)

func ev3_give_rand() -> void:
	ev3_give(EVI_K[rng.randi() % 4])

## 倒した敵が精霊の品を落とす（主は必ず、精鋭 3.5%、ほか 0.11%。呪いの祝福中は3倍）
func ev3_drop(is_boss: bool, champ: bool) -> void:
	var ch := 1.0 if is_boss else (0.035 if champ else 0.0011)
	if rng.randf() >= ch * (3.0 if p_slc > 0.0 else 1.0):
		return
	var r := rng.randf()
	if is_boss:
		ev3_give("sl" if r < 0.4 else ["horse", "fairy", "sword"][rng.randi() % 3])
	else:
		ev3_give("sl" if r < 0.07 else ("horse" if r < 0.4 else ("fairy" if r < 0.7 else "sword")))

func ev3_use(k: String) -> void:
	if int(evi.get(k, 0)) <= 0 or php <= 0.0:
		return
	if k == "sl":
		if not train.is_empty() or mode != "" or _in_village():
			msg_text = "ここでは列車を呼べない"
			msg_t = 2.0
			return
		evi[k] = int(evi[k]) - 1
		train_last = -999.0
		train_start()
		ev3_curse()
		return
	evi[k] = int(evi[k]) - 1
	ev3t[k] = 90.0
	msg_text = "%s：90秒間" % String(EVI_N[k])
	msg_t = 2.5
	tone("sine", 500.0, 1400.0, 0.5, 0.1)
	_glow_at(ppos, EVI_C[k])

func ev3_curse() -> void:
	p_slc = 600.0
	tone("sawtooth", 90.0, 30.0, 2.0, 0.12)
	ev_text = "呪いの祝福を受けた…（10分間 被ダメ+35%・経験値+25%・精霊の品の入手3倍）"
	msg_t = 4.0
	flash = maxf(flash, 0.4)

func evi_btn(k: int) -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	if tab_on():
		return tch.evi_rect(k)
	return Rect2(vs.x - 150.0, 316.0 + float(k) * 30.0, 136.0, 26.0)

func ev3_fire(kind: String) -> bool:
	if _in_village() or mode == "cave":
		return false
	match kind:
		"risen":
			var n := 0
			var ci := corpses.size() - 1
			while ci >= 0 and n < 6:
				var c: Dictionary = corpses[ci]
				if Vector2(c["p"]).distance_to(ppos) <= 13.0:
					var tn: String = mon_types[int(c["type"])]
					var ni := spawn_enemy(tn, c["p"], 0.6)
					if ni >= 0:
						e_name[ni] = "甦りし" + String(MonData.MT[tn]["n"])
						corpses.remove_at(ci)
						n += 1
				ci -= 1
			if n == 0:
				return false
			ev_text = "倒れた者たちが、起き上がる…"
			shake = maxf(shake, 0.25)
			tone("sine", 70.0, 40.0, 0.9, 0.1)
		"bloodmoon":
			if ev3.has("moon"):
				return false
			ev3["moon"] = {"t": 75.0, "w": 0.0, "n": 0}
			ev_text = "空に、血のように赤い月が昇った…"
			tone("sine", 60.0, 40.0, 2.0, 0.12)
			flash = maxf(flash, 0.3)
		"doll":
			if ev_pack(3, 8.0, 11.0, "人形", 1.1, true) == 0:
				return false
			ev_text = "どこかで、人形が笑った…"
			tone("triangle", 900.0, 700.0, 0.6, 0.05)
		"mirror":
			if ev_pack(1, 5.0, 7.0, "鏡の中の影", 1.2, true, 2.0) == 0:
				return false
			ev_text = "背後に、もう一人の自分が立っていた"
		"parade":
			if ev3.has("par"):
				return false
			var nv := Vector2.from_angle(rng.randf() * TAU)
			ev3["par"] = {"t": 0.0, "o": ppos + nv * -3.0 + Vector2(-nv.y, nv.x) * 9.0, "d": Vector2(nv.y, -nv.x), "moved": false}
			ev_text = "提灯の列が、闇の向こうから近づいてくる…動くな。"
			tone("sine", 220.0, 200.0, 1.4, 0.07)
		"eye":
			if ev3.has("eye"):
				return false
			ev3["eye"] = {"t": 0.0, "still": 0.0}
			ev_text = "空が裂け、巨大な眼がこちらを見ている…"
			tone("sine", 44.0, 34.0, 3.0, 0.14)
		"crows":
			if ev3.has("crow"):
				return false
			var b: Array = []
			for q in 46:
				b.append([rng.randf_range(0.05, 0.8), rng.randf_range(0.0, 1.2), rng.randf_range(0.7, 1.4), rng.randf() * 6.0])
			ev3["crow"] = {"t": 0.0, "b": b, "sp": false}
			ev_text = "おびただしい数の鴉が、空を覆った…"
			for q in 4:
				tone("sawtooth", rng.randf_range(900.0, 1500.0), rng.randf_range(500.0, 800.0), 0.35, 0.04)
		"horseman":
			if ev3.has("hh"):
				return false
			var hd := Vector2.from_angle(rng.randf() * TAU)
			ev3["hh"] = {"t": 0.0, "warn": 2.4, "s": ppos - hd * 22.0, "d": hd, "p": ppos - hd * 22.0, "hit": false, "done": {}}
			ev_text = "蹄の音が、近づいてくる…　地面の赤い線から離れろ！"
			tone("sine", 70.0, 50.0, 1.0, 0.12)
		_:
			return false
	evc.fired(kind)
	msg_t = 3.5
	return true

func _update_ev3(dt: float) -> void:
	# 精霊の品の効果
	if p_slc > 0.0:
		p_slc -= dt
		if p_slc <= 0.0:
			p_slc = 0.0
			ev_text = "呪いの祝福が、解けた"
			msg_t = 2.5
	ev3t["horse"] = maxf(0.0, float(ev3t["horse"]) - dt)
	if float(ev3t["fairy"]) > 0.0:
		ev3t["fairy"] = float(ev3t["fairy"]) - dt
		php = minf(pmaxhp, php + pmaxhp * 0.012 * dt)
		pmp = minf(pmaxmp, pmp + pmaxmp * 0.02 * dt)
	if float(ev3t["sword"]) > 0.0:
		ev3t["sword"] = float(ev3t["sword"]) - dt
		sw_t -= dt
		if sw_t <= 0.0:
			sw_t = 0.5
			var best := -1
			var bd := 7.5
			for m in query(ppos, 7.5):
				var q: float = e_pos[m].distance_to(ppos)
				if q < bd:
					bd = q
					best = m
			if best >= 0:
				beams.append({"a": ppos + Vector2.from_angle(t_total * 2.2) * 1.35, "b": e_pos[best], "t": 0.18, "col": Color(1.0, 0.9, 0.63)})
				deal(best, maxf(8.0, round((float(pst["dMin"]) + float(pst["dMax"])) / 2.0 * (1.0 + float(pst["ed"]) / 100.0) * 0.6)), "phys")
	if _in_village():
		return
	if ev3.has("moon"):
		var mo: Dictionary = ev3["moon"]
		mo["t"] = float(mo["t"]) - dt
		mo["w"] = float(mo["w"]) - dt
		if float(mo["w"]) <= 0.0 and int(mo["n"]) < 6:
			mo["w"] = 11.0
			mo["n"] = int(mo["n"]) + 1
			for q in 4:
				var mi := ev_spawn(rng.randf_range(6.0, 10.0), rng.randf() * TAU, 1.2)
				if mi >= 0 and rng.randf() < 0.2:
					e_el[mi] = 1
					e_hp[mi] *= 2.5
					e_max[mi] = e_hp[mi]
		if float(mo["t"]) <= 0.0:
			ev3.erase("moon")
			ev_text = "赤い月が、沈んでいく"
			msg_t = 2.5
	if ev3.has("par"):
		var par: Dictionary = ev3["par"]
		par["t"] = float(par["t"]) + dt
		if moving and float(par["t"]) < 12.0:
			par["moved"] = true
		if float(par["t"]) >= 13.0:
			ev3.erase("par")
			if par["moved"]:
				ev_text = "提灯の列が、一斉にこちらを振り向いた！"
				tone("sawtooth", 300.0, 120.0, 0.8, 0.1)
				ev_pack(2, 4.0, 7.0, "提灯の亡者", 1.35, true)
				ev_pack(3, 4.0, 7.0, "提灯の亡者", 1.35)
			else:
				ev_text = "息を潜め、やり過ごした。列は静かに消えていった…"
				php = pmaxhp
				pmp = pmaxmp
				_glow_at(ppos, Color(0.78, 1.0, 0.75))
				ev3_give_rand()
			msg_t = 3.5
	if ev3.has("eye"):
		var ey: Dictionary = ev3["eye"]
		ey["t"] = float(ey["t"]) + dt
		var open := minf(1.0, float(ey["t"]) / 3.0) * minf(1.0, (12.0 - float(ey["t"])) / 2.0)
		if open > 0.6 and not moving:
			ey["still"] = float(ey["still"]) + dt
			if float(ey["still"]) > 1.4 and rng.randf() < dt * 3.0:
				ey["n"] = int(ey.get("n", 0)) + 1
				hurt_player(maxf(5.0, round(pmaxhp * 0.025)), "arcane")
		else:
			ey["still"] = maxf(0.0, float(ey["still"]) - dt * 2.0)
		if float(ey["t"]) >= 12.0:
			ev3.erase("eye")
			if int(ey.get("n", 0)) == 0:
				hor._prize(ppos + Vector2(1.0, 0.6), true)
				_glow_at(ppos + Vector2(1.0, 0.6), Color(1.0, 0.8, 0.4))
			ev_text = "眼が、閉じた…"
			msg_t = 2.5
	if ev3.has("crow"):
		var cw: Dictionary = ev3["crow"]
		cw["t"] = float(cw["t"]) + dt
		if float(cw["t"]) > 2.5 and not cw["sp"]:
			cw["sp"] = true
			for q in 3:
				ev_spawn(rng.randf_range(6.0, 9.0), rng.randf() * TAU, 1.3)
		if float(cw["t"]) > 6.0:
			ev3.erase("crow")
	if ev3.has("hh"):
		var hh: Dictionary = ev3["hh"]
		hh["t"] = float(hh["t"]) + dt
		if float(hh["warn"]) > 0.0:
			hh["warn"] = float(hh["warn"]) - dt
			if float(hh["warn"]) <= 0.0:
				tone("sawtooth", 160.0, 90.0, 1.0, 0.1)
		else:
			hh["p"] = Vector2(hh["p"]) + Vector2(hh["d"]) * 17.0 * dt
			var hp2: Vector2 = hh["p"]
			if rng.randf() < dt * 20.0:
				tone("sine", 90.0, 60.0, 0.08, 0.1)
			if not hh["hit"] and ppos.distance_to(hp2) < 1.25:
				hh["hit"] = true
				hurt_player(round(pmaxhp * 0.35), "phys")
				shake = maxf(shake, 0.6)
			for m in query(hp2, 1.3):
				if not hh["done"].has(m):
					hh["done"][m] = true
					deal(m, round(e_max[m] * 0.5), "phys")
			if hp2.distance_to(hh["s"]) > 44.0:
				ev3.erase("hh")

func _draw_ev3(n: Node2D) -> void:
	# 精霊：回る剣・舞う妖精・並走する霊馬
	var pc := iso(ppos)
	if float(ev3t["sword"]) > 0.0:
		var fa := minf(1.0, float(ev3t["sword"]) / 2.0)
		for i in 6:
			var a := t_total * 2.2 + float(i) * 1.0472
			var bp := iso(ppos + Vector2.from_angle(a) * 1.35) + Vector2(0, -44.0 - sin(t_total * 3.0 + float(i)) * 4.0)
			n.draw_line(bp + Vector2(0, -12), bp + Vector2(0, 10), Color(1.0, 0.9, 0.63, 0.9 * fa), 2.4)
			n.draw_line(bp + Vector2(-4, 5), bp + Vector2(4, 5), Color(1.0, 0.8, 0.4, 0.9 * fa), 2.0)
			n.draw_circle(bp, 7.0, Color(1.0, 0.9, 0.63, 0.12 * fa))
	if float(ev3t["fairy"]) > 0.0:
		var ff := minf(1.0, float(ev3t["fairy"]) / 2.0)
		var fcols := [Color(1.0, 0.7, 0.9), Color(0.7, 0.86, 1.0), Color(1.0, 0.94, 0.67), Color(0.75, 1.0, 0.78)]
		for i in 4:
			var a2 := t_total * 1.7 + float(i) * 1.57
			var r := 0.9 + sin(t_total * 0.9 + float(i)) * 0.3
			var fp := iso(ppos + Vector2(cos(a2) * r, sin(a2) * r * 0.9)) + Vector2(0, -50.0 - sin(t_total * 2.3 + float(i) * 2.0) * 12.0)
			var fc: Color = fcols[i]
			n.draw_circle(fp, 8.0, Color(fc.r, fc.g, fc.b, 0.2 * ff))
			n.draw_circle(fp, 2.4, Color(1, 1, 1, 0.95 * ff))
			n.draw_line(fp, fp + Vector2(-5, -4 - 2.0 * sin(t_total * 30.0)), Color(fc.r, fc.g, fc.b, 0.7 * ff), 1.5)
			n.draw_line(fp, fp + Vector2(5, -4 - 2.0 * sin(t_total * 30.0)), Color(fc.r, fc.g, fc.b, 0.7 * ff), 1.5)
	if float(ev3t["horse"]) > 0.0 and not a4():
		var hf := minf(1.0, float(ev3t["horse"]) / 2.0) * 0.55
		_ghost_horse(n, iso(ppos - last_dir * 1.1), Color(0.67, 0.84, 1.0, hf), false)
	if ev3.has("par") and not a4():
		var par: Dictionary = ev3["par"]
		var al := clampf(minf(float(par["t"]) / 1.5, (13.0 - float(par["t"])) / 1.5), 0.0, 1.0)
		for i in 12:
			var u := float(par["t"]) * 1.1 - float(i) * 1.4 - 2.0
			if u < -1.0 or u > 25.0:
				continue
			var c := iso(Vector2(par["o"]) + Vector2(par["d"]) * u)
			var bob := sin(t_total * 2.0 + float(i)) * 1.5
			n.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 0), c + Vector2(-8, -30), c + Vector2(-5, -50 + bob), c + Vector2(5, -50 + bob), c + Vector2(8, -30), c + Vector2(9, 0)]), Color(0.024, 0.024, 0.047, 0.85 * al))
			n.draw_circle(c + Vector2(0, -56 + bob), 6.0, Color(0.024, 0.024, 0.047, 0.85 * al))
			n.draw_line(c + Vector2(8, -34), c + Vector2(16, -40), Color(0.2, 0.16, 0.12, al), 1.5)
			n.draw_circle(c + Vector2(16, -32 + bob), 5.0, Color(0.78, 1.0, 0.55, 0.9 * al))
			n.draw_circle(c + Vector2(16, -32 + bob), 16.0, Color(0.7, 1.0, 0.5, 0.14 * al))
	if ev3.has("hh"):
		var hh: Dictionary = ev3["hh"]
		if float(hh["warn"]) > 0.0:
			var u2 := 1.0 - float(hh["warn"]) / 2.4
			var pu := 0.5 + 0.5 * sin(t_total * 20.0)
			var a0 := iso(hh["s"])
			var a1 := iso(Vector2(hh["s"]) + Vector2(hh["d"]) * 44.0)
			n.draw_line(a0, a1, Color(1.0, 0.2, 0.16, (0.18 + 0.4 * u2) * (0.6 + 0.4 * pu)), 46.0)
			n.draw_line(a0, a1, Color(1.0, 0.67, 0.59, 0.2 + 0.4 * u2), 2.0)
		elif not a4():
			var hc := iso(hh["p"])
			_ghost_horse(n, hc, Color(1.0, 0.35, 0.31, 0.9), true)

## 霊馬（半透明の馬の影）。rider=true で首なし騎士を乗せる
func _ghost_horse(n: Node2D, c: Vector2, col: Color, rider: bool) -> void:
	var g := sin(t_total * 15.0)
	n.draw_set_transform(c, 0.0, Vector2(1.0, 0.3))
	n.draw_circle(Vector2.ZERO, 30.0, Color(col.r, col.g, col.b, 0.18 * col.a))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var body := Color(col.r * 0.25, col.g * 0.25, col.b * 0.3, 0.85 * col.a)
	n.draw_colored_polygon(PackedVector2Array([c + Vector2(-24, -34), c + Vector2(16, -38), c + Vector2(24, -30), c + Vector2(18, -18), c + Vector2(-22, -18)]), body)
	n.draw_colored_polygon(PackedVector2Array([c + Vector2(14, -36), c + Vector2(26, -58), c + Vector2(36, -54), c + Vector2(40, -44), c + Vector2(30, -42), c + Vector2(24, -28)]), body)
	for lx in [-20.0, -12.0, 10.0, 18.0]:
		n.draw_line(c + Vector2(lx, -20), c + Vector2(lx + g * (6.0 if lx > 0.0 else -6.0), 0), body, 3.5)
	n.draw_line(c + Vector2(-24, -32), c + Vector2(-38, -22 + g * 3.0), body, 3.0)
	n.draw_polyline(PackedVector2Array([c + Vector2(-24, -34), c + Vector2(16, -38), c + Vector2(26, -58), c + Vector2(36, -54), c + Vector2(40, -44)]), Color(col.r, col.g, col.b, 0.8 * col.a), 1.2)
	n.draw_circle(c + Vector2(34, -52), 1.6, Color(1, 1, 1, col.a))
	if rider:
		n.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -38), c + Vector2(-28, -18 + g * 3.0), c + Vector2(-6, -30), c + Vector2(12, -30), c + Vector2(12, -72), c + Vector2(-6, -72)]), Color(0.07, 0.024, 0.04, 0.92))
		n.draw_circle(c + Vector2(2, -82), 14.0, Color(1.0, 0.47, 0.16, 0.35))
		n.draw_circle(c + Vector2(2, -82), 7.0, Color(1.0, 0.67, 0.24))
		n.draw_line(c + Vector2(12, -52), c + Vector2(42, -92), Color(1.0, 0.47, 0.24, 0.9), 2.0)

func ev_pack(n: int, lo: float, hi: float, name: String, spd_m: float, champ: bool = false, hp_m: float = 1.0, dmg_m: float = 1.0) -> int:
	var c := 0
	for q in n:
		var i := ev_spawn(rng.randf_range(lo, hi), rng.randf() * TAU, spd_m)
		if i >= 0:
			e_name[i] = name
			if champ:
				e_el[i] = 1
				e_hp[i] *= 2.5 * hp_m
				e_max[i] = e_hp[i]
				e_dmg[i] *= 2.0 * dmg_m
			c += 1
	return c

## 恐怖イベント（ブラウザ版 ev4Fire）
func ev4_fire(kind: String) -> bool:
	if mode == "cave" or _in_village():
		return false
	match kind:
		"bell":
			if ev4.has("bell"):
				return false
			ev4["bell"] = {"t": 0.0, "n": 0, "next": 1.8}
			ev_text = "どこからか、弔いの鐘の音が聞こえてくる…"
			tone("sine", 90.0, 45.0, 2.2, 0.14)
		"hands":
			if ev4.has("hands"):
				return false
			ev4["hands"] = {"t": 0.0, "spots": [], "nx": 0.0}
			ev_text = "足元の土が、ざわざわと蠢いている…動き続けろ。"
			tone("sawtooth", 70.0, 40.0, 1.6, 0.1)
			shake = maxf(shake, 0.3)
		"shadowwall":
			if ev4.has("wall"):
				return false
			ev4["wall"] = {"t": 0.0, "d": Vector2.from_angle(rng.randf() * TAU), "c": ppos, "s": -24.0, "tick": 0.0, "pass": false, "in": false}
			ev_text = "地平の向こうから、影の壁が迫ってくる…！"
			tone("sine", 55.0, 35.0, 2.4, 0.16)
		"whisper":
			if ev4.has("eyes"):
				return false
			var eyes: Array = []
			for q in 30:
				eyes.append({"p": ppos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.6, 10.0), "ph": rng.randf() * TAU, "o": rng.randf_range(0.6, 3.2), "s": rng.randf_range(0.7, 1.5), "gold": rng.randf() < 0.2})
			ev4["eyes"] = {"t": 0.0, "eyes": eyes}
			ev_text = "闇の中に、無数の瞳が開いていく…"
			tone("sine", 620.0, 180.0, 1.2, 0.03)
		"coffin":
			if ev4.has("coffin"):
				return false
			var f := ev_near(6.0, 9.0)
			if f.x < 0.0:
				return false
			ev4["coffin"] = {"p": f}
			ev_text = "近くに、鎖で縛られた古い棺が置かれている…"
			tone("sine", 140.0, 70.0, 1.0, 0.1)
			_glow_at(f, Color(0.47, 1.0, 0.67))
		"clock":
			if ev4.has("clock"):
				return false
			ev4["clock"] = {"t": 0.0, "n": 0, "done": false}
			ev_text = "時計の針の音だけが響く…世界が、止まった。"
			tone("square", 1800.0, 1500.0, 0.05, 0.06)
		"girl":
			if ev4.has("girl"):
				return false
			var f2 := ev_near(9.0, 12.0)
			if f2.x < 0.0:
				return false
			ev4["girl"] = {"p": f2, "t": 0.0, "st": 0, "tt": 0.0, "sob": 0.0}
			ev_text = "どこかで、少女のすすり泣きが聞こえる…近づかない方がいい。"
		_:
			return false
	msg_t = 3.5
	return true

func _update_ev4(dt: float) -> void:
	if _in_village():
		return
	if ev4.has("bell"):
		var b: Dictionary = ev4["bell"]
		b["t"] = float(b["t"]) + dt
		if float(b["t"]) >= float(b["next"]):
			b["n"] = int(b["n"]) + 1
			b["next"] = float(b["next"]) + 2.5
			tone("sine", 110.0, 55.0, 1.8, 0.22)
			tone("sine", 221.0, 100.0, 1.3, 0.1)
			shake = maxf(shake, 0.55)
			flash = maxf(flash, 0.15)
			add_ring(ppos, 7.0, 0.9, Color(0.6, 0.5, 0.88))
			if int(b["n"]) < 5:
				ev_pack(2, 6.0, 9.0, "弔いの亡者", 1.05)
			else:
				ev_text = "最後の鐘が鳴り響いた…死神が降り立つ。"
				msg_t = 3.5
				ev_pack(1, 8.0, 8.0, "鐘守の死神", 1.1, true, 4.0, 1.3)
				ev4.erase("bell")
	if ev4.has("hands"):
		var h: Dictionary = ev4["hands"]
		h["t"] = float(h["t"]) + dt
		h["nx"] = float(h["nx"]) - dt
		var spots: Array = h["spots"]
		if float(h["nx"]) <= 0.0 and float(h["t"]) < 10.0:
			h["nx"] = 0.55
			var q := ppos + Vector2.from_angle(last_dir.angle() + rng.randf_range(-0.9, 0.9)) * rng.randf_range(0.4, 3.4)
			if walkable(q.x, q.y) and spots.size() < 16:
				spots.append({"p": q, "t": 0.0, "tick": 0.0, "seed": rng.randf() * 9.0, "on": false})
		var si := spots.size() - 1
		while si >= 0:
			var sp: Dictionary = spots[si]
			sp["t"] = float(sp["t"]) + dt
			if float(sp["t"]) > 1.1 and float(sp["t"]) < 4.4 and ppos.distance_to(sp["p"]) < 1.05:
				if not sp["on"]:
					sp["on"] = true
					tone("sawtooth", 200.0, 90.0, 0.3, 0.1)
				p_slow = maxf(p_slow, 0.5)
				sp["tick"] = float(sp["tick"]) - dt
				if float(sp["tick"]) <= 0.0:
					sp["tick"] = 0.45
					hurt_player(maxf(1.0, pmaxhp * 0.022), "phys")
			if float(sp["t"]) >= 5.0:
				spots.remove_at(si)
			si -= 1
		if float(h["t"]) >= 13.0 and spots.is_empty():
			ev4.erase("hands")
			ev_text = "手は土の中へ還っていった…"
			msg_t = 2.5
	if ev4.has("wall"):
		var w: Dictionary = ev4["wall"]
		w["t"] = float(w["t"]) + dt
		w["s"] = float(w["s"]) + 5.2 * dt
		var pr := (ppos - Vector2(w["c"])).dot(w["d"])
		if pr < float(w["s"]) and pr > float(w["s"]) - 6.5:
			w["in"] = true
			p_slow = maxf(p_slow, 0.5)
			w["tick"] = float(w["tick"]) - dt
			if float(w["tick"]) <= 0.0:
				w["tick"] = 0.4
				hurt_player(maxf(1.0, pmaxhp * 0.05), "arcane")
		if float(w["s"]) - 6.5 > pr and not w["pass"]:
			w["pass"] = true
			if w["in"]:
				ev_text = "影の壁が通り過ぎ、闇の中から何かが這い出した…"
				ev_pack(5, 4.0, 7.0, "影の残滓", 1.1)
			else:
				ev_text = "影の壁は、静かに通り過ぎていった。"
			msg_t = 3.0
		if float(w["s"]) > 36.5:
			ev4.erase("wall")
	if ev4.has("eyes"):
		var e: Dictionary = ev4["eyes"]
		e["t"] = float(e["t"]) + dt
		if float(e["t"]) > 10.0:
			ev_text = "闇の中から、何かが一斉に飛び出した！"
			msg_t = 3.0
			flash = maxf(flash, 0.3)
			tone("sawtooth", 95.0, 45.0, 0.7, 0.09)
			var ey: Array = e["eyes"]
			for k in 6:
				var ed: Vector2 = Vector2(ey[k * 5 % ey.size()]["p"]) - ppos
				var i2 := ev_spawn(minf(11.0, ed.length()), ed.angle(), 1.15)
				if i2 >= 0:
					e_name[i2] = "闇の眼"
			ev4.erase("eyes")
	if ev4.has("coffin"):
		var cp: Vector2 = ev4["coffin"]["p"]
		if ppos.distance_to(cp) < 1.2:
			ev4.erase("coffin")
			tone("sawtooth", 120.0, 60.0, 0.9, 0.12)
			shake = maxf(shake, 0.5)
			var r := rng.randf()
			if r < 0.45:
				ev_text = "棺の中には、古の宝が眠っていた！"
				evc.mark("coffin", 0, "宝が出てきた。落ちた品を拾おう")
				_item_at(cp, 2, 80.0, "rare")
				_item_at(cp, 2, 80.0, "")
				_item_at(cp, 2, 80.0, "")
				_gold_at(cp, 80.0, 160.0, 0.6)
				_glow_at(cp, Color(1.0, 0.86, 0.47), 2.0)
			elif r < 0.78:
				ev_text = "棺から、眠っていた亡者たちが這い出してきた！"
				hor.scare("onryo")
				evc.mark("coffin", 1, "亡者が出てきた")
				flash = maxf(flash, 0.3)
				ev_pack(8, 3.0, 5.0, "棺の亡者", 1.1, true)
			else:
				ev_text = "棺から立ちのぼる瘴気が、あなたを包み込む…"
				evc.mark("coffin", 1, "呪われた。10分間、受ける傷が35%増える（経験値は25%増）")
				tone("sawtooth", 90.0, 30.0, 1.6, 0.12)
				ev3_curse()
			msg_t = 3.5
	if ev4.has("clock"):
		var c: Dictionary = ev4["clock"]
		c["t"] = float(c["t"]) + dt
		# 世界が止まる：主以外の敵は動かない
		var left := maxf(0.0, 13.0 - float(c["t"]))
		for i3 in query(ppos, AGGRO + 4.0):
			e_stun[i3] = maxf(e_stun[i3], left)
		var n := int(float(c["t"]))
		if n > int(c["n"]) and n <= 12:
			c["n"] = n
			tone("square", 1800.0, 1500.0, 0.05, 0.07)
		if float(c["t"]) >= 12.2 and not c["done"]:
			c["done"] = true
			tone("sine", 130.0, 50.0, 2.0, 0.22)
			flash = maxf(flash, 0.5)
			shake = maxf(shake, 0.8)
			ev_pack(1, 6.0, 6.0, "時の死神", 1.1, true, 3.5, 1.25)
			ev_text = "十二の鐘が鳴った…時の死神が現れる！"
			msg_t = 3.5
		if float(c["t"]) > 13.0:
			ev4.erase("clock")
	if ev4.has("girl"):
		var g: Dictionary = ev4["girl"]
		g["t"] = float(g["t"]) + dt
		var gd := ppos.distance_to(g["p"])
		if int(g["st"]) == 0:
			g["sob"] = float(g["sob"]) - dt
			if float(g["sob"]) <= 0.0:
				g["sob"] = 2.3
				tone("sine", 640.0 if rng.randf() < 0.5 else 560.0, 420.0, 0.9, minf(0.14, 0.03 + (14.0 - minf(14.0, gd)) * 0.008))
			if gd < 3.4:
				g["st"] = 1
				g["tt"] = 0.0
				tone("sawtooth", 90.0, 60.0, 1.2, 0.1)
			elif float(g["t"]) > 60.0:
				ev4.erase("girl")
				ev_text = "少女のすすり泣きは、いつしか聞こえなくなった。"
				msg_t = 2.5
		elif int(g["st"]) == 1:
			g["tt"] = float(g["tt"]) + dt
			if float(g["tt"]) > 1.5:
				g["st"] = 2
				g["tt"] = 0.0
				tone("sawtooth", 1500.0, 200.0, 1.2, 0.2)
				tone("square", 90.0, 40.0, 0.8, 0.12)
				flash = maxf(flash, 0.5)
				shake = maxf(shake, 1.0)
				hurt_player(maxf(1.0, pmaxhp * 0.12), "phys")
				p_slow = maxf(p_slow, 2.0)
				ev_text = "少女が振り向いた——口が、耳まで裂けている！"
				hor.scare("girl")
				msg_t = 3.5
				ev_pack(5, 3.0, 5.0, "少女の怨念", 1.15, true)
		else:
			g["tt"] = float(g["tt"]) + dt
			if float(g["tt"]) > 0.9:
				ev4.erase("girl")

func _draw_ev4(n: Node2D) -> void:
	if ev4.has("hands"):
		for sp in (ev4["hands"]["spots"] if not a4() else []):
			var c := iso(sp["p"])
			var t: float = sp["t"]
			var warn := minf(1.0, t / 1.1)
			var rise := 0.0 if t < 1.1 else minf(1.0, (t - 1.1) / 0.35) * (maxf(0.0, (4.4 - t) / 0.5) if t > 3.9 else 1.0)
			n.draw_set_transform(c, 0.0, Vector2(1.0, 0.5))
			n.draw_circle(Vector2.ZERO, 8.0 + warn * 14.0, Color(0.03, 0.016, 0.024, 0.55 * warn))
			n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if rise > 0.0:
				for i in 5:
					var b := c + Vector2(cos(float(i) * 1.26 + float(sp["seed"])) * 9.0, sin(float(i) * 1.26 + float(sp["seed"])) * 4.2)
					var hh := rise * 23.0 * (0.8 + float(i % 3) * 0.15)
					var ph := t_total * 3.0 + float(i) * 1.9
					var tip := b + Vector2(sin(ph * 1.3 + 1.0) * 3.0, -hh)
					n.draw_line(b, tip, Color(0.04, 0.024, 0.03, 0.95), 3.5)
					n.draw_line(b, tip, Color(0.73, 0.69, 0.63), 2.4)
					for f in range(-2, 3):
						var a := -PI / 2.0 + float(f) * 0.34 + sin(ph * 1.7 + float(f)) * 0.12
						n.draw_line(tip, tip + Vector2.from_angle(a) * 4.5, Color(0.8, 0.76, 0.69), 1.0)
	if ev4.has("wall"):
		var w: Dictionary = ev4["wall"]
		var d: Vector2 = w["d"]
		var nn := Vector2(-d.y, d.x)
		var c0: Vector2 = w["c"]
		var s0: float = w["s"]
		var pts := PackedVector2Array([iso(c0 + d * s0 + nn * 34.0), iso(c0 + d * s0 - nn * 34.0), iso(c0 + d * (s0 - 6.5) - nn * 34.0), iso(c0 + d * (s0 - 6.5) + nn * 34.0)])
		if not a4():
			n.draw_colored_polygon(pts, Color(0.024, 0.0, 0.055, 0.9))
	if ev4.has("coffin") and not a4():
		var cc := iso(ev4["coffin"]["p"])
		n.draw_set_transform(cc, 0.0, Vector2(1.0, 0.5))
		n.draw_circle(Vector2.ZERO, 26.0, Color(0, 0, 0, 0.4))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var cp2 := PackedVector2Array([cc + Vector2(-26, -4), cc + Vector2(-8, -20), cc + Vector2(26, -6), cc + Vector2(30, 4), cc + Vector2(8, 16), cc + Vector2(-24, 6)])
		n.draw_colored_polygon(cp2, Color(0.2, 0.14, 0.1))
		n.draw_colored_polygon(PackedVector2Array([cc + Vector2(-26, -12), cc + Vector2(-8, -28), cc + Vector2(26, -14), cc + Vector2(30, -4), cc + Vector2(8, 8), cc + Vector2(-24, -2)]), Color(0.3, 0.21, 0.14))
		n.draw_line(cc + Vector2(-16, -20), cc + Vector2(18, 2), Color(0.55, 0.55, 0.6), 2.0)
		n.draw_line(cc + Vector2(2, -24), cc + Vector2(-12, 2), Color(0.55, 0.55, 0.6), 2.0)
		n.draw_circle(cc + Vector2(0, -10), 26.0, Color(0.47, 1.0, 0.67, 0.06 + 0.03 * sin(t_total * 3.0)))
	if ev4.has("girl") and not a4():
		var g: Dictionary = ev4["girl"]
		var gc := iso(g["p"])
		var st: int = g["st"]
		n.draw_set_transform(gc, 0.0, Vector2(1.0, 0.45))
		n.draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0, 0.35))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var sh := sin(t_total * 9.0) * (0.8 if st == 0 else 2.5)
		n.draw_colored_polygon(PackedVector2Array([gc + Vector2(-9, 0), gc + Vector2(-6 + sh, -22), gc + Vector2(6 + sh, -22), gc + Vector2(9, 0)]), Color(0.85, 0.85, 0.9))
		n.draw_circle(gc + Vector2(sh, -28), 6.0, Color(0.92, 0.88, 0.85) if st == 2 else Color(0.06, 0.05, 0.07))
		n.draw_colored_polygon(PackedVector2Array([gc + Vector2(-7 + sh, -30), gc + Vector2(sh, -36), gc + Vector2(7 + sh, -30), gc + Vector2(8 + sh, -12), gc + Vector2(-8 + sh, -12)]), Color(0.06, 0.05, 0.07, 1.0 if st < 2 else 0.0))
		if st == 2:
			n.draw_line(gc + Vector2(-5 + sh, -26), gc + Vector2(5 + sh, -26), Color(0.7, 0.0, 0.0), 2.5)
			n.draw_circle(gc + Vector2(-2.5 + sh, -30), 1.2, Color(0, 0, 0))
			n.draw_circle(gc + Vector2(2.5 + sh, -30), 1.2, Color(0, 0, 0))

## 不意のできごと（ブラウザ版 ev5Fire）。起こせなかったら false
func ev5_fire(kind: String) -> bool:
	if _in_village() or mode == "cave" and kind == "meteor":
		return false
	match kind:
		"goblin":
			if ev5.has("goblin"):
				return false
			var gi := ev_spawn(9.0, rng.randf() * TAU, 1.0)
			if gi < 0:
				return false
			e_el[gi] = 1
			e_mod[gi] = 0
			e_hp[gi] *= 2.5 * 1.3
			e_max[gi] = e_hp[gi]
			e_dmg[gi] = 1.0
			e_rng[gi] = 0.0
			e_tr[gi] = null
			e_aik[gi] = 9
			e_name[gi] = "宝担ぎの小鬼"
			ev5["goblin"] = {"i": gi, "t": 0.0}
			ev_text = "金貨袋を担いだ小鬼が、こちらを見て逃げ出した！ 捕まえろ！"
			_glow_at(e_pos[gi], Color(1.0, 0.82, 0.39))
			tone("triangle", 900.0, 1300.0, 0.3, 0.08)
		"bounty":
			if ev5.has("bounty"):
				return false
			var bi := ev_spawn(13.0, rng.randf() * TAU, 1.1)
			if bi < 0:
				return false
			e_el[bi] = 1
			e_hp[bi] *= 2.5 * 3.0
			e_max[bi] = e_hp[bi]
			e_dmg[bi] *= 2.0 * 1.25
			e_name[bi] = "賞金首ゲルド"
			ev5["bounty"] = {"i": bi, "far": 0.0}
			ev_text = "賞金首の気配がする… 倒せば褒美が出るという"
			tone("sawtooth", 95.0, 45.0, 0.7, 0.09)
		"spring":
			if ev5.has("spring"):
				return false
			var f := ev_near(5.0, 9.0)
			if f.x < 0.0:
				return false
			ev5["spring"] = {"p": f, "t": 0.0, "tk": 0.0}
			ev_text = "近くに癒しの泉が湧いた！ 傍に立てば傷が癒える（25秒）"
			tone("sine", 500.0, 900.0, 0.8, 0.08)
			_glow_at(f, Color(0.47, 0.78, 1.0), 2.3)
		"meteor":
			if ev5.has("met"):
				return false
			ev5["met"] = {"t": 0.0, "nx": 0.0, "list": []}
			ev_text = "空が赤く染まった…流星が降ってくる！ 足元の赤い光から離れろ"
			tone("sine", 60.0, 35.0, 1.6, 0.14)
			flash = maxf(flash, 0.2)
		"goldrain":
			if ev5.has("rain"):
				return false
			ev5["rain"] = {"t": 0.0, "nx": 0.0}
			ev_text = "黄金の雨が降ってきた！ 拾え！"
			tone("triangle", 1100.0, 1700.0, 0.5, 0.07)
		"blessing":
			var bid: String = ["shr_haste", "shr_power", "shr_guard"][rng.randi() % 3]
			bufs[bid] = 75.0
			recalc()
			php = minf(pmaxhp, php + pmaxhp * 0.4)
			pmp = minf(pmaxmp, pmp + pmaxmp * 0.4)
			ev_text = "通りがかった妖精が祝福をくれた：%s（75秒）" % (String(SkData.SK[bid]["n"]) if SkData.SK.has(bid) else "加護")
			_glow_at(ppos, Color(1.0, 0.78, 0.94))
			tone("sine", 700.0, 1400.0, 0.5, 0.1)
		"stampede":
			var n := 0
			var a0 := rng.randf() * TAU
			for q in 9:
				var si := ev_spawn(rng.randf_range(10.0, 13.0), a0 + rng.randf_range(-0.5, 0.5), 1.6)
				if si >= 0:
					e_name[si] = "暴走する魔物"
					n += 1
			if n == 0:
				return false
			ev_text = "地響きが近づく…魔物の群れが暴走してくる！"
			tone("sawtooth", 95.0, 45.0, 0.7, 0.09)
			shake = maxf(shake, 0.4)
		"lostgift":
			var f2 := ev_near(4.0, 8.0)
			if f2.x < 0.0:
				return false
			_item_at(f2, 2, 60.0, "magic")
			_gold_at(f2, 60.0, 140.0, 0.5)
			_glow_at(f2, Color(1.0, 0.9, 0.55))
			ev_text = "誰かの落とし物が、近くで光っている…"
		"curse":
			if ev5.has("anc"):
				return false
			if query(ppos, 14.0).size() < 3:
				return false
			ev5["anc"] = {"t": 0.0, "p": ppos + Vector2.from_angle(rng.randf() * TAU) * 4.2, "done": false}
			ev_text = "空気が凍りつく… 太古の呪いが、目を覚ました"
			flash = maxf(flash, 0.22)
			tone("sine", 48.0, 30.0, 2.2, 0.12)
		"wanderer":
			if ev5.has("wander"):
				return false
			var f3 := ev_near(7.0, 11.0)
			if f3.x < 0.0:
				return false
			ev5["wander"] = {"p": f3, "t": 0.0, "tk": 0.0}
			ev_text = "霧の中に、古びた外套の旅人が立っている… 近づいてみよう"
			tone("sine", 330.0, 260.0, 1.4, 0.07)
		_:
			return false
	evc.fired(kind)
	if kind == "blessing":
		evc.quick("妖精の祝福", 0, "体力とマナが40%回復。75秒間、力が強くなる")
	elif kind == "lostgift":
		evc.quick("落とし物", 0, "近くに品物と金貨が落ちている。拾おう")
	msg_t = 3.5
	return true

func _update_ev5(dt: float) -> void:
	if _in_village():
		return
	if ev5.has("goblin"):
		var g: Dictionary = ev5["goblin"]
		var gi: int = g["i"]
		g["t"] = float(g["t"]) + dt
		if e_alive[gi] == 0:
			var gp := e_pos[gi]
			ev5.erase("goblin")
			ev_text = "小鬼が金貨袋を落とした！"
			evc.mark("goblin", 0, "小鬼を倒した。金貨と品物を拾おう")
			msg_t = 3.0
			sfx("gold")
			for k in 7:
				_gold_at(gp, 60.0, 150.0, 0.6)
			_item_at(gp, 2, 80.0, "rare")
			_item_at(gp, 2, 80.0, "magic")
			_glow_at(gp, Color(1.0, 0.86, 0.47), 2.2)
		elif float(g["t"]) > 40.0:
			e_alive[gi] = 0
			e_name.erase(gi)
			ev5.erase("goblin")
			ev_text = "小鬼は闇の中へ逃げ去った…"
			evc.mark("goblin", 1, "倒せずに、逃げられた")
			msg_t = 3.0
	if ev5.has("bounty"):
		var b: Dictionary = ev5["bounty"]
		var bi: int = b["i"]
		if e_alive[bi] == 0:
			var bp := e_pos[bi]
			ev5.erase("bounty")
			ev_text = "賞金首を討ち取った！ 褒美が転がり落ちた"
			evc.mark("bounty", 0, "討ち取った。精霊の品をもらい、宝も落ちた")
			msg_t = 3.5
			_item_at(bp, 3, 100.0, "rare")
			_item_at(bp, 3, 100.0, "magic")
			_item_at(bp, 3, 100.0, "magic")
			_gold_at(bp, 200.0, 400.0, 0.6)
			ev3_give_rand()
			_glow_at(bp, Color(1.0, 0.78, 0.35), 2.4)
		elif e_pos[bi].distance_to(ppos) > 40.0:
			b["far"] = float(b["far"]) + dt
			if float(b["far"]) > 25.0:
				e_name.erase(bi)
				ev5.erase("bounty")
		else:
			b["far"] = 0.0
	if ev5.has("spring"):
		var sp: Dictionary = ev5["spring"]
		sp["t"] = float(sp["t"]) + dt
		sp["tk"] = float(sp["tk"]) - dt
		if float(sp["tk"]) <= 0.0:
			sp["tk"] = 1.1
			sparks(sp["p"], Color(0.63, 0.88, 1.0), 6, 3.0)
		if ppos.distance_to(sp["p"]) < 2.3:
			php = minf(pmaxhp, php + pmaxhp * 0.09 * dt)
			pmp = minf(pmaxmp, pmp + pmaxmp * 0.12 * dt)
			if rng.randf() < dt * 4.0:
				ftext(ppos + Vector2(0, -0.8), "+", Color(0.56, 0.88, 1.0), 13)
		if float(sp["t"]) > 25.0:
			ev5.erase("spring")
			ev_text = "泉は静かに枯れていった"
			msg_t = 2.5
	if ev5.has("met"):
		var mt: Dictionary = ev5["met"]
		mt["t"] = float(mt["t"]) + dt
		mt["nx"] = float(mt["nx"]) - dt
		var lst: Array = mt["list"]
		if float(mt["t"]) < 9.0 and float(mt["nx"]) <= 0.0:
			mt["nx"] = 0.5
			var q := ppos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.0, 8.0)
			if walkable(q.x, q.y):
				lst.append({"p": q, "t": 0.0})
		var mi := lst.size() - 1
		while mi >= 0:
			var o: Dictionary = lst[mi]
			o["t"] = float(o["t"]) + dt
			if float(o["t"]) >= 1.2:
				var op: Vector2 = o["p"]
				add_ring(op, 1.8, 0.4, Color(1.0, 0.45, 0.2))
				sparks(op, Color(1.0, 0.5, 0.25), 20, 6.0)
				sfx("boom")
				shake = maxf(shake, 0.3)
				if op.distance_to(ppos) < 1.8:
					hurt_player(maxf(1.0, round(pmaxhp * 0.07)), "fire")
				for m in query(op, 2.1):
					deal(m, round(e_max[m] * 0.3), "fire")
				if rng.randf() < 0.3:
					_gold_at(op, 30.0, 80.0, 0.5)
				lst.remove_at(mi)
			mi -= 1
		if float(mt["t"]) >= 9.0 and lst.is_empty():
			ev5.erase("met")
			ev_text = "流星群が止んだ"
			msg_t = 2.5
	if ev5.has("rain"):
		var rn: Dictionary = ev5["rain"]
		rn["t"] = float(rn["t"]) + dt
		rn["nx"] = float(rn["nx"]) - dt
		if float(rn["t"]) < 8.0 and float(rn["nx"]) <= 0.0:
			rn["nx"] = 0.3
			var rq := ppos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.0, 7.0)
			if walkable(rq.x, rq.y) and loot.size() < 80:
				_gold_at(rq, 30.0, 80.0, 0.5)
				sparks(rq, Color(1.0, 0.9, 0.47), 6, 3.0)
		if float(rn["t"]) >= 8.0:
			ev5.erase("rain")
			ev_text = "黄金の雨が上がった"
			msg_t = 2.5
	if ev5.has("anc"):
		var an: Dictionary = ev5["anc"]
		an["t"] = float(an["t"]) + dt
		if float(an["t"]) < 2.4:
			an["p"] = Vector2(an["p"]).lerp(ppos, dt * 0.35)
			shake = maxf(shake, 0.04 + float(an["t"]) * 0.03)
		elif not an["done"]:
			an["done"] = true
			flash = maxf(flash, 0.5)
			shake = maxf(shake, 0.45)
			tone("sawtooth", 90.0, 26.0, 1.6, 0.14)
			tone("sine", 700.0, 120.0, 1.2, 0.1)
			add_ring(an["p"], 14.0, 1.0, Color(0.72, 0.63, 1.0))
			var n := 0
			var keep: Array = [ev5.get("goblin", {}).get("i", -1), ev5.get("bounty", {}).get("i", -1)]
			for m in query(ppos, 14.0):
				if keep.has(m) or e_alive[m] == 0:
					continue
				if e_tr[m] != null:
					e_tr[m] = null
				hurt(m, e_hp[m] / maxf(dmg_mult, 0.01) + 1.0)
				n += 1
			_item_at(an["p"], 2, 90.0, "rare")
			_gold_at(an["p"], 80.0, 200.0, 0.5)
			ev_text = "亡霊が腕を掲げた——周囲の魔物が、すべて崩れ落ちた（%d体）" % n
			msg_t = 4.0
		if float(an["t"]) > 5.2:
			ev5.erase("anc")
			ev_text = "亡霊は、静かに闇へ溶けていった…"
			msg_t = 2.5
	if ev5.has("wander"):
		var w: Dictionary = ev5["wander"]
		w["t"] = float(w["t"]) + dt
		w["tk"] = float(w["tk"]) - dt
		if float(w["tk"]) <= 0.0:
			w["tk"] = 0.9
			sparks(w["p"], Color(0.78, 0.86, 1.0), 4, 2.0)
		if ppos.distance_to(w["p"]) < 2.4:
			var wp: Vector2 = w["p"]
			ev5.erase("wander")
			var r := rng.randf()
			if r < 0.55:
				ev3_give_rand()
				ev_text = "旅人は静かに頷き、何かを手渡して霧に消えた"
				evc.mark("wander", 0, "精霊の品をもらった（5〜8キーで使う）")
			elif r < 0.85:
				_item_at(wp, 2, 80.0, "rare")
				ev_text = "旅人は古びた品を残して霧に消えた"
				evc.mark("wander", 0, "品物を置いていった。拾おう")
			else:
				ev_text = "旅人が振り向いた——顔が、ない！"
				hor.scare("mimic")
				evc.mark("wander", 1, "正体は亡者だった")
				flash = maxf(flash, 0.4)
				tone("sawtooth", 95.0, 45.0, 0.7, 0.09)
				for q2 in 4:
					var wi := ev_spawn(rng.randf_range(3.0, 5.0), rng.randf() * TAU, 1.2)
					if wi >= 0:
						e_name[wi] = "霧の亡者"
						e_el[wi] = 1
			msg_t = 3.5
			_glow_at(wp, Color(0.78, 0.86, 1.0), 2.0)
		elif float(w["t"]) > 50.0:
			ev5.erase("wander")
			ev_text = "旅人は霧の中へ去っていった"
			msg_t = 2.5

func _draw_ev5(n: Node2D) -> void:
	if ev5.has("spring") and not a4():
		var c := iso(ev5["spring"]["p"])
		n.draw_set_transform(c, 0.0, Vector2(1.0, 0.5))
		n.draw_circle(Vector2.ZERO, 2.3 * 45.25, Color(0.35, 0.7, 1.0, 0.10 + 0.04 * sin(t_total * 3.0)))
		n.draw_circle(Vector2.ZERO, 26.0, Color(0.45, 0.8, 1.0, 0.5))
		n.draw_arc(Vector2.ZERO, 26.0 + fmod(t_total * 18.0, 30.0), 0.0, TAU, 30, Color(0.7, 0.9, 1.0, 0.5 * (1.0 - fmod(t_total * 18.0, 30.0) / 30.0)), 1.5)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		n.draw_circle(c + Vector2(0, -8.0 - 6.0 * absf(sin(t_total * 4.0))), 4.0, Color(0.8, 0.95, 1.0, 0.8))
	if ev5.has("met"):
		for o in ev5["met"]["list"]:
			var mc := iso(o["p"])
			var u: float = float(o["t"]) / 1.2
			n.draw_set_transform(mc, 0.0, Vector2(1.0, 0.5))
			n.draw_circle(Vector2.ZERO, 1.7 * 45.25, Color(1.0, 0.25, 0.12, 0.12 + 0.1 * sin(t_total * 20.0)))
			n.draw_arc(Vector2.ZERO, 1.7 * 45.25, 0.0, TAU, 32, Color(1.0, 0.31, 0.19, 0.9), 2.0)
			n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if a4():
				continue
			var mp := mc + Vector2(120.0, -420.0) * (1.0 - u)
			n.draw_line(mp + Vector2(34, -120), mp, Color(1.0, 0.6, 0.25, 0.6), 5.0)
			n.draw_circle(mp, 9.0, Color(1.0, 0.75, 0.4))
	if ev5.has("anc") and not a4():
		var an: Dictionary = ev5["anc"]
		var ac := iso(an["p"])
		var al := clampf(minf(float(an["t"]) / 0.8, (5.2 - float(an["t"])) / 1.2), 0.0, 1.0)
		var bob := sin(t_total * 2.0) * 4.0
		n.draw_colored_polygon(PackedVector2Array([ac + Vector2(-20, bob), ac + Vector2(-24, -40 + bob), ac + Vector2(-12, -82 + bob), ac + Vector2(0, -96 + bob), ac + Vector2(12, -82 + bob), ac + Vector2(24, -40 + bob), ac + Vector2(20, bob), ac + Vector2(8, -8 + bob), ac + Vector2(0, 4 + bob), ac + Vector2(-8, -8 + bob)]), Color(0.45, 0.36, 0.8, 0.55 * al))
		n.draw_circle(ac + Vector2(0, -70 + bob), 9.0, Color(0.04, 0.0, 0.12, 0.9 * al))
		n.draw_circle(ac + Vector2(-4, -70 + bob), 1.7, Color(1, 1, 1, al))
		n.draw_circle(ac + Vector2(4, -70 + bob), 1.7, Color(1, 1, 1, al))
	if ev5.has("wander") and not a4():
		var wc := iso(ev5["wander"]["p"])
		n.draw_set_transform(wc, 0.0, Vector2(1.0, 0.45))
		n.draw_circle(Vector2.ZERO, 13.0, Color(0, 0, 0, 0.35))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		n.draw_colored_polygon(PackedVector2Array([wc + Vector2(-11, 0), wc + Vector2(-9, -36), wc + Vector2(0, -50), wc + Vector2(9, -36), wc + Vector2(11, 0)]), Color(0.3, 0.3, 0.36))
		n.draw_circle(wc + Vector2(0, -50), 7.5, Color(0.22, 0.22, 0.27))
		n.draw_circle(wc + Vector2(0, -49), 4.5, Color(0.05, 0.05, 0.07))
		n.draw_line(wc + Vector2(13, 0), wc + Vector2(13, -58), Color(0.35, 0.25, 0.15), 2.0)
		n.draw_circle(wc + Vector2(0, -30), 34.0, Color(0.78, 0.86, 1.0, 0.07 + 0.03 * sin(t_total * 2.0)))

func fire_event(kind: String) -> void:
	if EV5_KINDS.has(kind):
		ev5_fire(kind)
		return
	if EV4_KINDS.has(kind):
		ev4_fire(kind)
		return
	if EV3_KINDS.has(kind):
		ev3_fire(kind)
		return
	evc.fired(kind)
	var back_a := last_dir.angle() + PI
	if kind == "ambush":
		evc.quick("奇襲", 2, "背後に敵が現れた。振り向いて戦え")
		# 背後からの奇襲
		ev_text = "背後で、何かが動いた…"
		msg_t = 2.5
		flash = 0.25
		shake = maxf(shake, 0.2)
		tone("sawtooth", 95.0, 45.0, 0.7, 0.09)
		for i in 3 + (1 if diff > 0 else 0):
			ev_spawn(rng.randf_range(6.0, 8.5), back_a + rng.randf_range(-0.7, 0.7), 1.35)
		return
	if kind == "blackout":
		# 灯が消える：しばらく手元しか見えない
		blackout_t = 7.0
		ev_text = "灯が消えた。耳元で誰かが囁く…"
		msg_t = 3.0
		tone("sine", 300.0, 180.0, 1.2, 0.03)
		tone("sine", 52.0, 36.0, 1.4, 0.12)
		for i in 3:
			ev_spawn(rng.randf_range(4.5, 7.0), rng.randf() * TAU, 1.2)
		return
	if kind == "hunter":
		# 追跡者：鎖の音のあと、強い敵が遠くから追ってくる
		ev_text = "遠くで、鎖を引きずる音がする…"
		msg_t = 3.0
		tone("sine", 55.0, 35.0, 1.2, 0.12)
		ev_queue.append([3.0, "hunter2"])
		return
	if kind == "hunter2":
		var hi := ev_spawn(15.0, rng.randf() * TAU, 1.25)
		if hi >= 0:
			e_el[hi] = 1
			e_mod[hi] = 3
			e_hp[hi] *= 2.2 * 2.5
			e_max[hi] = e_hp[hi]
			e_dmg[hi] *= 2.0
			e_name[hi] = "追跡者"
			ev_text = "追跡者が、あなたを見つけた"
			msg_t = 3.0
			tone("sawtooth", 70.0, 40.0, 0.9, 0.1)
			shake = maxf(shake, 0.25)
		return
	if kind == "shriek":
		var sa := rng.randf() * TAU
		var sp2 := ppos + Vector2.from_angle(sa) * 6.0
		add_ring(sp2, 5.0, 0.6, Color(0.78, 0.63, 1.0))
		tone("sawtooth", 1500.0, 300.0, 0.7, 0.06)
		ev_text = "どこかで悲鳴が響いた"
		evc.quick("悲鳴", 2, "悲鳴のした方から、敵が2体近づいてくる")
		msg_t = 2.5
		flash = 0.18
		ev_spawn(7.0, sa, 1.3)
		ev_spawn(8.0, sa + 1.0, 1.3)
		return
	if kind == "dash":
		# 凝視する影：遠くで立ち尽くして凝視 → 心音が速まる → 突然、通常の約4.4倍の速さで突進
		var a := rng.randf() * TAU
		var p := ppos + Vector2.from_angle(a) * 12.5
		for k in 8:
			if walkable(p.x, p.y):
				break
			a += 0.7
			p = ppos + Vector2.from_angle(a) * 12.5
		if not walkable(p.x, p.y):
			return
		tone("sine", 46.0, 38.0, 2.2, 0.1)
		specials.append({"p": p, "hp": 70.0 * (1.0 + 0.1 * floor_no) * Areas.DHP[diff], "state": "stare", "t": 3.0 + rng.randf() * 1.5, "spd": 0.0, "name": "凝視する影", "cd": 0.0, "flash": 0.0})
		flash = 0.14
	elif kind == "behind":
		# 背後の気配：何も言わず、すぐ後ろに現れる
		ev_text = "……すぐ後ろに"
		tone("sine", 52.0, 36.0, 1.4, 0.12)
		msg_t = 2.0
		var a2 := (iso(ppos + last_dir) - iso(ppos)).angle() + PI
		var back := ppos - last_dir.normalized() * 3.0
		if not walkable(back.x, back.y):
			back = ppos + Vector2.from_angle(a2) * 2.0
		if not walkable(back.x, back.y):
			return
		specials.append({"p": back, "hp": 90.0 * (1.0 + 0.1 * floor_no) * Areas.DHP[diff], "state": "wait", "t": 1.4, "spd": 4.4, "name": "背後の影", "cd": 0.0, "flash": 0.0})
		shake = 0.3
		flash = 0.2

func _update_events(dt: float) -> void:
	flash = maxf(0.0, flash - dt)
	shake = maxf(0.0, shake - dt)
	hor.update(dt)
	blackout_t = maxf(0.0, blackout_t - dt)
	var qi := ev_queue.size() - 1
	while qi >= 0:
		ev_queue[qi][0] -= dt
		if ev_queue[qi][0] <= 0.0:
			var qk: String = ev_queue[qi][1]
			ev_queue.remove_at(qi)
			fire_event(qk)
		qi -= 1
	cam.offset = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * shake * 14.0 * float(gs["shake"])
	# 次のイベントまでの間隔（村の中・ボス戦中は起こさない）
	var boss_near: bool = (not boss.is_empty()) and boss["alive"] and ppos.distance_to(boss["p"]) < 16.0
	if not _in_village() and not boss_near and specials.size() < 2:
		ev_t -= dt
		if ev_t <= 0.0:
			ev_t = rng.randf_range(20.0, 45.0)
			var pool := ["train", "train", "train", "ambush", "ambush", "dash", "dash", "behind", "behind", "blackout", "hunter", "shriek", "goblin", "goblin", "bounty", "spring", "spring", "meteor", "goldrain", "goldrain", "blessing", "stampede", "lostgift", "lostgift", "wanderer", "wanderer", "curse", "curse", "bell", "hands", "shadowwall", "whisper", "coffin", "clock", "girl", "risen", "bloodmoon", "doll", "mirror", "parade", "eye", "crows", "horseman"]
			var pick: String = pool[rng.randi() % pool.size()]
			if rng.randf() < 0.42 and not hor.busy() and mode == "" and hor.fire(hor.pick()):
				pick = ""
			if pick == "":
				pass
			elif EV4_KINDS.has(pick) or EV3_KINDS.has(pick):
				if not (ev4_fire(pick) if EV4_KINDS.has(pick) else ev3_fire(pick)):
					fire_event("ambush")
			elif EV5_KINDS.has(pick):
				for tryk in 8:
					if ev5_fire(pick):
						break
					pick = EV5_KINDS[rng.randi() % EV5_KINDS.size()]
			elif pick == "train":
				if mode == "":
					train_start()
				else:
					fire_event("ambush")
			else:
				fire_event(pick)
	var nearest := 99.0
	var i := specials.size() - 1
	while i >= 0:
		var sp: Dictionary = specials[i]
		sp["flash"] = maxf(0.0, sp["flash"] - dt)
		if sp["hp"] <= 0.0:
			specials.remove_at(i)
			i -= 1
			continue
		var d: Vector2 = ppos - sp["p"]
		var l := d.length()
		nearest = minf(nearest, l)
		if sp["state"] == "stare":
			sp["t"] -= dt
			if sp["t"] <= 0.0:
				sp["state"] = "rush"
				sp["spd"] = ENEMY_SPEED * 4.4
				sp["name"] = "疾走する影"
				flash = 0.3
				shake = 0.35
				add_ring(sp["p"], 4.0, 0.5, Color(1.0, 0.2, 0.2))
		elif sp["state"] == "rise":
			# 井戸の中からはい上がる
			sp["t"] -= dt
			sp["y"] = lerpf(0.0, -0.6, clampf(float(sp["t"]) / 1.4, 0.0, 1.0))
			if sp["t"] <= 0.0:
				sp["state"] = "rush"
		elif sp["state"] == "wait":
			sp["t"] -= dt
			if sp["t"] <= 0.0:
				sp["state"] = "rush"
		elif sp["state"] == "rush":
			sp["cd"] = maxf(0.0, sp["cd"] - dt)
			if l > 1.3:
				var np: Vector2 = sp["p"] + d / l * sp["spd"] * dt
				if walkable(np.x, np.y):
					sp["p"] = np
				else:
					sp["p"] += d / l * sp["spd"] * dt * 0.35
			elif sp["cd"] <= 0.0 and not _in_village():
				sp["cd"] = 0.9
				php = maxf(0.0, php - 9.0 * Areas.DDMG[diff] * (1.0 + 0.07 * float(area_lvl - 1)) * def_k)
				shake = maxf(shake, 0.15)
				flash = maxf(flash, 0.12)
		i -= 1
	# 心音：凝視する影が近いほど速くなる
	if nearest < 16.0:
		hb_t -= dt
		if hb_t <= 0.0:
			hb_t = clampf(nearest / 16.0 * 0.9, 0.3, 0.9)
			flash = maxf(flash, 0.05)

func _update_boss(dt: float) -> void:
	if is_guest():
		pass
	elif net != null and net.hosting() and not boss.is_empty():
		var who: String = net.own(boss["p"])
		if who == "":
			_boss_ai(dt)
		else:
			net.as_remote(who, _boss_ai.bind(dt))
	else:
		_boss_ai(dt)
	_boss_rest(dt)
	if net != null:
		net.scan()

func _boss_ai(dt: float) -> void:
	if not boss.is_empty() and boss["alive"]:
		var d: Vector2 = ppos - boss["p"]
		var l := d.length()
		var bp: Vector2 = boss["p"]
		boss["tele"] = maxf(0.0, float(boss["tele"]) - dt)
		boss["cd"] = maxf(0.0, float(boss["cd"]) - dt)
		var cs: String = boss["cs"]
		if _in_village() or l > 16.0:
			pass
		elif cs == "w":
			boss["cw"] = float(boss["cw"]) - dt
			if float(boss["cw"]) <= 0.0:
				boss["cs"] = "d"
				boss["ct"] = 0.52
		elif cs == "d":
			# 突進
			boss["ct"] = float(boss["ct"]) - dt
			var np2: Vector2 = bp + Vector2(boss["cdir"]) * 11.5 * dt
			var ok := walkable(np2.x, np2.y) and not in_vr(np2)
			if ok:
				boss["p"] = np2
			if not boss["chit"] and np2.distance_to(ppos) < 1.7:
				boss["chit"] = true
				if mon_roll(float(boss["ar"]) * 1.3, int(boss["ml"])) == "hit":
					hurt_player(float(boss["dmg"]) * rng.randf_range(0.7, 1.3) * 1.5, "phys")
				else:
					ftext(ppos, "回避", Color(0.67, 0.67, 0.67), 12)
			if float(boss["ct"]) <= 0.0 or not ok:
				boss["cs"] = "r"
				boss["cr"] = 0.7
		elif cs == "r":
			boss["cr"] = float(boss["cr"]) - dt
			if float(boss["cr"]) <= 0.0:
				boss["cs"] = ""
		else:
			if not boss["dkk"].is_empty():
				_dark_tick(boss["dks"], boss["dkk"], dt, l)
			boss["spT"] = float(boss["spT"]) - dt
			if float(boss["spT"]) <= 0.0:
				boss["spT"] = 3.2 if float(boss["hp"]) < float(boss["max"]) * 0.5 else 5.0
				boss_special()
			var br: float = boss["rng"]
			if br > 0.0 and l < br * 0.85 and l > 2.2:
				# 遠距離型の主：間合いで弾を撃つ
				if float(boss["cd"]) <= 0.0:
					boss["cd"] = float(boss["acd"])
					boss["tele"] = 0.3
					eprojs.append({"p": bp, "v": d / l * 7.0, "life": 2.4, "dmg": float(boss["dmg"]) * rng.randf_range(0.7, 1.3), "t": 0, "el": "fire" if String(boss["type"]) == "mage" else "cold"})
					sfx("cast")
			elif tac.boss_foe(l) != null:
				# 主人公が遠いときは、目の前の護衛を殴る
				if float(boss["cd"]) <= 0.0:
					boss["cd"] = float(boss["acd"])
					boss["tele"] = 0.3
					_merc_hurt(tac.boss_foe(l), float(boss["dmg"]) * rng.randf_range(0.5, 0.9))
			elif l > 1.9:
				var bu := d / l
				if not _los(bp, ppos):
					var bw: Vector2 = nv.way(bp)
					if bw != Vector2.ZERO:
						bu = bw.normalized()
				var np: Vector2 = bp + bu * float(boss["spd"]) * dt
				if walkable(np.x, bp.y) and not in_vr(Vector2(np.x, bp.y)):
					bp.x = np.x
				if walkable(bp.x, np.y) and not in_vr(Vector2(bp.x, np.y)):
					bp.y = np.y
				boss["p"] = bp
			elif float(boss["cd"]) <= 0.0:
				boss["cd"] = float(boss["acd"])
				boss["tele"] = 0.3
				var r := mon_roll(float(boss["ar"]), int(boss["ml"]))
				if r == "hit":
					hurt_player(float(boss["dmg"]) * rng.randf_range(0.7, 1.3), "phys")
				else:
					ftext(ppos, "ブロック" if r == "block" else "回避", Color(0.67, 0.67, 0.67), 12)

## 敵の範囲攻撃：予告の輪 → 着弾。階段・癒し手
func _boss_rest(dt: float) -> void:
	var mi := maoes.size() - 1
	while mi >= 0:
		var ma: Dictionary = maoes[mi]
		ma["t"] = float(ma["t"]) - dt
		if float(ma["t"]) <= 0.0:
			var mcol: Color = EL_COL.get(ma["el"], Color(0.9, 0.75, 0.43)) if String(ma["el"]) != "phys" else Color(0.9, 0.75, 0.43)
			if a4():
				land(ma["p"], float(ma["r"]), "psn" if ma["pois"] else String(ma["el"]), mcol)
			else:
				add_ring(ma["p"], float(ma["r"]), 0.4, mcol)
				sfx("boom")
			sparks(ma["p"], mcol, 18, 5.0)
			shake = maxf(shake, 0.2)
			tac.blast(ma["p"], float(ma["r"]), rng.randf_range(float(ma["lo"]), float(ma["hi"])) * 0.6)
			if not _in_village() and ppos.distance_to(ma["p"]) <= float(ma["r"]):
				var md := rng.randf_range(float(ma["lo"]), float(ma["hi"]))
				hurt_player(md, "phys" if ma["pois"] else String(ma["el"]))
				if ma["pois"]:
					poison_player(md)
			maoes.remove_at(mi)
		mi -= 1
	if php <= 0.0:
		_player_die()
	# 村の癒し手：近づくと回復
	if npcs.size() > 2 and ppos.distance_to(npcs[2]["p"]) < 2.8:
		php = minf(pmaxhp, php + pmaxhp * 0.25 * dt)
		pmp = minf(pmaxmp, pmp + pmaxmp * 0.25 * dt)
	# 階段
	if stairs_on and ppos.distance_to(boss_c) < 1.4:
		if is_guest():
			if msg_t <= 0.0:
				msg_text = "ホストが進むのを待っています"
				msg_t = 2.0
		elif mode != "":
			leave_special()
		elif floor_no >= Areas.FLOORS:
			diff = mini(2, diff + 1)
			enter_floor(1)
			talk.major("全ACTを制覇", "けれど、鐘の音はまだ底まで届いていない", "%s へ" % Areas.DIFF_N[diff])
			msg_text = "全ACTを制覇！  %s へ" % Areas.DIFF_N[diff]
		else:
			enter_floor(floor_no + 1)
	banner_t = maxf(0.0, banner_t - dt)
	msg_t = maxf(0.0, msg_t - dt)

## 能力の再計算（ブラウザ版 recalc と同じ式。装備の全効果・セット効果を合算）
func recalc() -> void:
	Items.cur_cls = cls
	var t: Dictionary = Items.totals(eq)
	all_sk = int(t.get("allSk", 0.0))
	_skill_mods(t)
	var rh := php / maxf(pmaxhp, 1.0)
	var C: Dictionary = CLS.get(cls, CLS["warrior"])
	var g := func(k: String) -> float: return float(t.get(k, 0.0))
	var s_str: float = float(int(C["st"][0]) + bonus_str) + g.call("str")
	var s_dex: float = float(int(C["st"][1]) + bonus_dex) + g.call("dex")
	var s_vit: float = float(int(C["st"][2]) + bonus_vit) + g.call("vit")
	var s_ene: float = float(int(C["st"][3]) + bonus_ene) + g.call("ene")
	p_str = int(s_str)
	p_dex = int(s_dex)
	p_vit = int(s_vit)
	p_ene = int(s_ene)
	var wt: String = t["wt"]
	var ranged: bool = wt == "bow" or wt == "xbow"
	pst["wt"] = wt
	pst["dMin"] = float(t["wMin"]) + g.call("addDmg")
	pst["dMax"] = float(t["wMax"]) + g.call("addDmg")
	pst["ed"] = g.call("ed") + (s_dex if ranged else s_str) * 0.5 + (g.call("bowP") if ranged else g.call("meleeP"))
	pst["ar"] = s_dex * 4.0 + float(plvl) * 4.0 + g.call("ar")
	pst["def"] = (s_dex * 0.25 + float(t["armor"]) + g.call("def")) * (1.0 + g.call("defP") / 100.0)
	var blk: float = float(t["blk"])
	pst["block"] = minf(75.0, blk + g.call("block")) if (blk > 0.0 or g.call("block") > 0.0) else 0.0
	pst["crit"] = g.call("crit")
	pst["critDmg"] = g.call("critDmg")
	pst["atkT"] = 0.82 / (1.0 + g.call("aspd") / 100.0)
	pst["castT"] = 0.68 / (1.0 + g.call("fcr") / 100.0)
	pst["mspd"] = g.call("mspd")
	pst["fireDmg"] = g.call("fireDmg")
	pst["ls"] = g.call("ls")
	pst["ms"] = g.call("ms")
	pst["regen"] = g.call("regen")
	pst["mregen"] = g.call("mregen")
	pst["spellP"] = g.call("spellP")
	pst["mf"] = g.call("mf")
	pst["gf"] = g.call("gf")
	pst["xpP"] = g.call("xpP")
	pst["dmgRed"] = g.call("dmgRed")
	pst["dodge"] = g.call("dodge")
	for xk in ["fireP", "coldP", "lightP", "healP", "thorns"]:
		pst[xk] = g.call(xk)
	pst["res"] = [g.call("fres") + g.call("allres"), g.call("cres") + g.call("allres"), g.call("lres") + g.call("allres")]
	dmg_mult = 1.0
	def_k = 1.0
	base_hp = float(C["hp0"]) + s_vit * float(C["hpV"]) + float(plvl - 1) * float(C["hpL"])
	base_mp = float(C["mp0"]) + s_ene * float(C["mpE"]) + float(plvl - 1) * float(C["mpL"])
	pmaxhp = round(base_hp + g.call("hp"))
	pmaxmp = round(base_mp + g.call("mp"))
	_class_skills()
	php = clampf(rh, 0.0, 1.0) * pmaxhp
	pmp = minf(pmp, pmaxmp)

## 旧形式(移植前)のアイテムを取り除く
func _clean_items() -> void:
	for k in eq.keys():
		if not (eq[k] is Dictionary) or not eq[k].has("mods") or not EQ_ALL.has(k):
			eq.erase(k)
	for k in alt.keys():
		if not (alt[k] is Dictionary) or not alt[k].has("mods") or not (k == "weapon" or k == "shield"):
			alt.erase(k)
	stash.resize(BAG_N)
	for i in stash.size():
		if stash[i] != null and (not (stash[i] is Dictionary) or not stash[i].has("mods")):
			stash[i] = null
	_bb_prune()
	for i in bag.size():
		if bag[i] != null and (not (bag[i] is Dictionary) or not bag[i].has("mods")):
			bag[i] = null
	bag_stack()

func _test_setup() -> void:
	if test_eq != "":
		for s in Items.SLOTS:
			eq[s] = Items.make(rng, area_lvl, test_eq, s)
		recalc()
		php = pmaxhp
	for k in test_drops:
		var rr: String = Items.RAR_ORDER[k % Items.RAR_ORDER.size()]
		ground.append({"p": ppos + Vector2(2.5 + float(k % 4) * 2.2, -3.0 + float(k / 4) * 1.6), "item": Items.make(rng, area_lvl, rr)})
	if test_inv:
		inv_open = true
		for k in 14:
			bag[k] = Items.make(rng, area_lvl, Items.pick_rarity(rng, 6.0))

# ---------- セーブ（端末内: user://save.dat）----------
func save_game(force_cloud: bool = false) -> void:
	if not booted or testing or (mode != "" and not is_guest()):
		return
	if title_open and (title_ur if ura else title_sv).is_empty():
		return      # まだ始めていないのに、空のセーブを作らない
	var t := int(Time.get_unix_time_from_system())
	var d := {"floor": int(net.home.get("floor", 1)) if is_guest() else floor_no, "diff": int(net.home.get("diff", 0)) if is_guest() else diff, "cls": cls, "sex": sex, "eq": eq, "bag": bag, "qs": qs, "picks": picks, "spk": sp_kills, "kills": kills, "tk": tickets, "lvl": plvl, "xp": pxp, "gold": gold, "pots": pots, "bv": bonus_vit, "be": bonus_ene, "bs": bonus_str, "bd": bonus_dex, "skl": sk_lv, "wps": wps, "sp": stat_pts, "kp": skill_pts, "alt": alt, "sw": sw, "chn": chests_n, "st": story.seen if story != null else {}, "evi": evi, "mc": merc_on, "mg": merc_gear, "mp": maps, "cid": cid, "ac": acfg, "stash": stash, "sold": sold, "t": t}
	if ura:
		d["gm"] = gm
	var txt := var_to_str(d)
	_write_save(txt, ura)
	_title_sum()
	if cloud != null:
		cloud.queue(txt, t, ura)
		if force_cloud and cloud.logged_in():
			cloud.push_now()

func _write_save(txt: String, u: bool) -> void:
	# いったん別の名前で書いてから入れ替える（書いている途中で落ちても、前のセーブが残る）
	var p := URA_PATH if u else SAVE_PATH
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f:
		f.store_string(txt)
		f.close()
		if DirAccess.rename_absolute(p + ".tmp", p) != OK:
			f = FileAccess.open(p, FileAccess.WRITE)
			if f:
				f.store_string(txt)

const BAK_N := 6
## 今のセーブの控えを残す（起動したときと、クラウドのセーブで置きかえる前）
func backup(u: bool) -> void:
	var sv := _read_save(u)
	if sv.is_empty() or testing:
		return
	var l := backups(u)
	for b in l:
		if int(b["sv"].get("t", 0)) == int(sv.get("t", 0)):
			return
	var k := -1
	var old := 0
	for i in BAK_N:
		var p := "user://bak_%s_%d.dat" % ["u" if u else "d", i]
		if not FileAccess.file_exists(p):
			k = i
			break
		var mt := int(FileAccess.get_modified_time(p))
		if k < 0 or mt < old:
			old = mt
			k = i
	var f := FileAccess.open("user://bak_%s_%d.dat" % ["u" if u else "d", k], FileAccess.WRITE)
	if f:
		f.store_string(var_to_str(sv))

func backups(u: bool) -> Array:
	var o: Array = []
	for i in BAK_N:
		var p := "user://bak_%s_%d.dat" % ["u" if u else "d", i]
		if FileAccess.file_exists(p):
			var v = str_to_var(FileAccess.get_file_as_string(p))
			if v is Dictionary:
				o.append({"i": i, "sv": v})
	o.sort_custom(func(a, b): return int(a["sv"].get("t", 0)) > int(b["sv"].get("t", 0)))
	return o

func restore(sv: Dictionary, u: bool) -> void:
	if mode != "":
		leave_special()
	if u == ura and not title_open:
		save_game()
	backup(u)
	var s2 := sv.duplicate(true)
	s2["t"] = int(Time.get_unix_time_from_system())
	take_save(s2, u)
	push_file(u)

## 0.9までの不具合（職業の違うセーブを読むと、装備と技が消える）で失った分を埋め合わせる
func _heal_save() -> void:
	var have := skill_pts - 1
	for id in sk_lv:
		have += int(sk_lv[id])
	if have < plvl - 1:
		skill_pts += plvl - 1 - have
	if plvl < 8:
		return
	for sl in EQ_ALL:
		if eq.has(sl) and String(eq[sl].get("rar", "normal")) != "normal":
			return
	if ura:
		for sl in EQ_ALL:
			var b = _best_elite("ring" if sl == "ring2" else sl)
			if b != null:
				eq[sl] = b
	else:
		for sl in EQ_ALL:
			var it := Items.make(rng, plvl, "rare", "ring" if sl == "ring2" else sl)
			it["reqStr"] = 0
			it["reqLv"] = mini(int(it["reqLv"]), plvl)
			eq[sl] = it
	say("失われた装備の代わりを身につけた", 6.0)

## その部位でいちばん強い、この職業に合う最強装備
func _best_elite(sl: String, avoid: String = ""):
	var pref: Array = Items.D.CLS[cls]["pref"] if Items.D.CLS.has(cls) else []
	var best = null
	var bs := -1.0
	for k in 60:
		var it := Items.make(rng, 60, "elite", sl)
		if avoid != "" and String(it["name"]) == avoid:
			continue
		it["reqStr"] = 0
		it["reqLv"] = mini(int(it["reqLv"]), plvl)
		var sc := it_score(it) * (4.0 if (sl == "weapon" or sl == "shield") and pref.has(it["t"]) else 1.0)
		if sc > bs:
			bs = sc
			best = it
	return best

func _sum(sv: Dictionary) -> Dictionary:
	return {} if sv.is_empty() else {"cls": String(sv.get("cls", "warrior")), "lvl": int(sv.get("lvl", 1)), "floor": int(sv.get("floor", 1))}

func _title_sum() -> void:
	if ura:
		title_ur = {"cls": cls, "lvl": plvl, "floor": floor_no}
	else:
		title_sv = {"cls": cls, "lvl": plvl, "floor": floor_no}

func local_save_time(u: bool = false) -> int:
	return int(_read_save(u).get("t", 0))

## クラウドのセーブを受け取る。遊んでいるほうの世界なら、すぐ反映する
func take_save(sv: Dictionary, u: bool) -> void:
	backup(u)      # 置きかえる前の控え
	_write_save(var_to_str(sv), u)
	if u == ura:
		apply_save(sv)
		msg_text = "クラウドのセーブを読み込みました"
		msg_t = 3.0
	elif u:
		title_ur = _sum(sv)
	else:
		title_sv = _sum(sv)

## この端末のセーブをクラウドへ送る
func push_file(u: bool) -> void:
	if u == ura and not title_open:
		save_game(true)
		return
	var sv := _read_save(u)
	if not sv.is_empty() and cloud != null:
		cloud.queue(var_to_str(sv), int(sv.get("t", 0)), u)
		cloud.push_now()

## タイトルから続きを始める。別の世界のデータが載っていれば、読み直す
func title_go(u: bool) -> void:
	if u != ura:
		ura = u
		apply_save(_read_save(u))
	title_open = false
	title_pick = false

func ura_tap() -> void:
	ura_n += 1
	if ura_n >= 7:
		ura_n = 0
		ura_enter()

## 裏の冒険へ入る。初めてなら、今のキャラクターを写して作る（元のセーブはそのまま残る）
func ura_enter() -> void:
	if ura and not title_open:
		ura_open = true
		return
	if not title_open:
		if mode != "":
			leave_special()
		save_game(true)
	var sv := _read_save(true)
	if not sv.is_empty():
		title_go(true)
		ura_open = true
		return
	var base := _read_save(false)
	if title_open and base.is_empty():
		ura_new = true
		title_pick = true
		return
	if title_open and ura:
		apply_save(base)
	ura = true
	title_open = false
	title_pick = false
	_ura_first()

func _ura_first() -> void:
	gm = GM0.duplicate()
	ura_give("lv")
	ura_give("eq")
	ura_give("item")
	save_game(true)
	ura_open = true
	auto_mode = 0
	moving = false

func ura_give(k: String) -> void:
	match k:
		"lv":
			while plvl < LVMAX:
				plvl += 1
				stat_pts += 5
				skill_pts += 1
			pxp = 0.0
			for id in sk_ids():
				if SkData.SK.has(id):
					sk_lv[id] = maxi(int(sk_lv.get(id, 0)), int(SkData.MAXLV.get(cls, {}).get(id, 20)))
			_class_skills()
			msg_text = "レベル%dになり、技をすべて覚えた" % LVMAX
		"eq":
			for sl in EQ_ALL:
				# 今までの装備は、空きがあれば持ち物へしまう
				var bk := bag.find(null)
				if eq.get(sl) != null and bk >= 0 and String(eq[sl].get("rar", "")) != "elite":
					bag[bk] = eq[sl]
				# 指輪は2つ。2つ目は1つ目と違うものにする
				var bi = _best_elite("ring", String(eq["ring"]["name"]) if eq.has("ring") else "") if sl == "ring2" else _best_elite(sl)
				if bi != null:
					eq[sl] = bi
			msg_text = "最強の装備を身につけた"
		"item":
			gold = maxi(gold, 9999999)
			for p in pots:
				pots[p] = 99
			tickets = maxi(tickets, 20)
			for e in EVI_K:
				evi[e] = maxi(int(evi[e]), 9)
			msg_text = "金貨・薬・切符を補充した"
		"wp":
			for f in range(1, Areas.FLOORS + 1):
				wps[f] = true
			msg_text = "すべての階へワープできるようになった"
	recalc()
	php = pmaxhp
	pmp = pmaxmp
	msg_t = 3.0
	save_game()

## クラウドから読み込んだセーブを今のゲームに反映する
func apply_save(sv: Dictionary) -> void:
	diff = int(sv.get("diff", 0))
	if net != null and net.live_on:
		net.leave()
	cls = String(sv.get("cls", cls))
	sex = String(sv.get("sex", ""))
	eq = sv.get("eq", {})
	var nb: Array = sv.get("bag", [])
	bag = nb
	bag.resize(BAG_N)
	alt = sv.get("alt", {})
	sw = int(sv.get("sw", 0))
	chests_n = int(sv.get("chn", 0))
	if story != null:
		story.seen = (sv.get("st", {}) as Dictionary).duplicate()
	for ek in EVI_K:
		evi[ek] = int(sv.get("evi", {}).get(ek, 0))
	merc_on = (sv.get("mc", []) as Array).duplicate()
	merc_gear = (sv.get("mg", {}) as Dictionary).duplicate(true)
	maps = (sv.get("mp", {}) as Dictionary).duplicate()
	cid = String(sv.get("cid", ""))
	if cid == "":
		cid = wu.ro_new()
	for ack in (sv.get("ac", {}) as Dictionary):
		acfg[ack] = sv["ac"][ack]
	stash = sv.get("stash", [])
	stash.resize(BAG_N)
	sold = sv.get("sold", [])
	qs = sv.get("qs", {})
	picks = int(sv.get("picks", 0))
	sp_kills = int(sv.get("spk", 0))
	kills = int(sv.get("kills", 0))
	tickets = int(sv.get("tk", 0))
	mode = ""
	plvl = int(sv.get("lvl", 1))
	gold = int(sv.get("gold", 100))
	pots = sv.get("pots", pots)
	pxp = float(sv.get("xp", 0.0))
	bonus_vit = int(sv.get("bv", 0))
	bonus_str = int(sv.get("bs", 0))
	bonus_dex = int(sv.get("bd", 0))
	sk_lv = sv.get("skl", {})
	wps = sv.get("wps", {1: true})
	bonus_ene = int(sv.get("be", 0))
	stat_pts = int(sv.get("sp", 0))
	skill_pts = int(sv.get("kp", 0))
	eq_cls = cls      # 読み込んだ装備はこの職業のもの。職業が変わったと見なして消してはいけない
	set_class(cls)
	_heal_save()
	recalc()
	php = pmaxhp
	pmp = pmaxmp
	gm = GM0.duplicate()
	for gk in (sv.get("gm", {}) as Dictionary):
		gm[gk] = sv["gm"][gk]
	auto_mode = 0
	bufs = {}
	enter_floor(int(sv.get("floor", 1)))
	_title_sum()

func _read_save(u: bool = false) -> Dictionary:
	var sp := URA_PATH if u else SAVE_PATH
	if not FileAccess.file_exists(sp):
		return {}
	var f := FileAccess.open(sp, FileAccess.READ)
	var v = str_to_var(f.get_as_text()) if f else null
	return v if v is Dictionary else {}

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()

## Androidの「戻る」：いちばん手前の物を1つだけ閉じる。何も開いていなければメニュー
var back_ms := -99999
func go_back() -> void:
	if talk != null and talk.typing():
		talk.close_input()
	elif wu != null and wu.editing():
		wu.unfocus()
	elif cloud != null and cloud.is_open():
		cloud.back()
	elif coach_t >= 0.0:
		_coach_skip()
	elif story != null and story.visible:
		if story.on:
			story.stop()
		else:
			story.close_book()
	elif rush != null and rush.on:
		rush.finish(false, true)
	elif tab_on() and ph.key() == "title":
		# タイトルでは、続けて2回でゲームを終える
		if Time.get_ticks_msec() - back_ms < 3000:
			save_game()
			get_tree().quit()
		else:
			back_ms = Time.get_ticks_msec()
	elif ph.active():
		ph.close()
	elif tch.menu:
		tch.menu = false
	elif menu_open:
		menu_open = false
	else:
		pause_open = true
		moving = false
		tch.reset()

## 視点の向きと傾きを、はじめの状態に戻す
func view_reset() -> void:
	if v25 == null:
		return
	if tp_on():
		v25.t3.pit = 16.0
	else:
		v25.cyaw = 0.0
		v25.cpitch = 52.0
	keep_t = 0.8

func set_class(c: String) -> void:
	cls = c
	if sex == "":
		sex = String(Heroes.SEX0.get(c, "m"))
	if snd != null:
		snd.fem = sex == "f"
	var d: Dictionary = Heroes.CLASSES[c]
	skills = d["skills"]
	sk_right = SkData.TREE[c]["right"] if SkData.TREE.has(c) else "power"
	if eq_cls != "" and eq_cls != c:
		sk_lv = {}
		bufs = {}
		aura = ""
	cls = c
	_init_skills()
	Items.cur_cls = c
	_clean_items()
	if not eq.has("weapon") or eq_cls != c:
		if eq_cls != "" and eq_cls != c:
			eq.clear()
		var se: Dictionary = Items.start_eq(rng, c)
		for k in se:
			if not eq.has(k):
				eq[k] = se[k]
	eq_cls = c
	recalc()
	php = pmaxhp
	pmp = pmaxmp
	cds = [0.0, 0.0, 0.0]
	atk_target = -1
	orbit_t = 0.0
	projs.clear()
	rings.clear()
	pillars.clear()
	rifts.clear()

# ---------- タウンポータル ----------
func portal_b() -> Vector2:
	return village_c + Vector2(0.0, -5.0)

func _safe_pos(p: Vector2) -> Vector2:
	for o in [Vector2(0, 0), Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5), Vector2(2.5, 2.5)]:
		if walkable(p.x + o.x, p.y + o.y):
			return p + o
	return p

func _tp_to(p: Vector2) -> void:
	ppos = _safe_pos(p)
	ptarget = ppos
	moving = false
	atk_target = -1
	portal_cd = 1.4
	flash = 0.25
	if cam:
		cam.position = iso(ppos)
		cam.reset_smoothing()

func use_portal() -> void:
	if mode != "":
		msg_text = "ここではタウン・ポータルは使えない"
		msg_t = 2.0
		return
	if _in_village():
		if portal_on:
			portal_on = false
			msg_text = "光の門をくぐって戻った"
			msg_t = 2.5
			_tp_to(portal_a)
		else:
			msg_text = "開いているポータルがありません"
			msg_t = 2.0
		return
	var k := -1
	for i in bag.size():
		if bag[i] != null and bag[i].get("tp", false):
			k = i
			break
	if k < 0:
		msg_text = "タウン・ポータルの巻物がありません"
		msg_t = 2.0
		return
	bag_take1(k)
	portal_a = _safe_pos(ppos + last_dir * 2.0)
	portal_on = true
	portal_cd = 1.0
	add_ring(portal_a, 2.0, 0.6, Color(0.4, 0.8, 1.0))
	msg_text = "光の門が開いた  くぐると村へ戻れる（村でTキーで元の場所へ）"
	msg_t = 3.5

func _update_portal(dt: float) -> void:
	portal_cd = maxf(0.0, portal_cd - dt)
	if not portal_on or portal_cd > 0.0 or (auto_mode >= 2 and not au_man and not _in_village()):
		return
	if not _in_village() and ppos.distance_to(portal_a) < 1.2:
		_tp_to(portal_b() + Vector2(0.0, 1.8))
		msg_text = "村へ戻った  ポータルをくぐるか、Tキーで元の場所へ"
		msg_t = 3.0
	elif _in_village() and ppos.distance_to(portal_b()) < 1.2:
		portal_on = false
		_tp_to(portal_a)
		msg_text = "元の場所へ戻った"
		msg_t = 2.5

# ---------- 村長クエスト（ブラウザ版と同じ4依頼＋全部達成ボーナス）----------
func _qst() -> Dictionary:
	var k := "%d_%d" % [diff, floor_no]
	if not qs.has(k):
		qs[k] = {"acc": false, "k0": 0, "p0": 0, "s0": 0, "bd": false, "cl": [false, false, false, false], "bonus": false}
	return qs[k]

func quest_need(i: int) -> int:
	return [16 + floor_no * 2, 3, 1, 1][i]

func quest_prog(i: int) -> int:
	var st := _qst()
	if i == 0:
		return mini(kills - int(st["k0"]), quest_need(0)) if st["acc"] else 0
	if i == 1:
		return mini(chests_n - int(st.get("c0", 0)), quest_need(1)) if st["acc"] else 0
	if i == 2:
		return 1 if (st["acc"] and st.get("hd", false)) else 0
	return 1 if (st["acc"] and st["bd"]) else 0

func quest_text(i: int) -> String:
	var a: Array = Areas.area(floor_no)
	if i == 2:
		return "近くの洞窟の主を倒す（洞窟は村の%s）" % cave_dir()
	return ["この辺りに湧く魔物を%d体倒す", "打ち捨てられた宝箱を%d個開ける", "", a[3] + " を倒す"][i] % ([quest_need(i)] if i < 2 else [])

## 村から見た洞窟の方角（画面上の向き。ブラウザ版 dirText）
func cave_dir() -> String:
	for o in wobjs:
		if o["kind"] == "cave":
			var d: Vector2 = o["p"] - village_c
			var a := fposmod(rad_to_deg(atan2(d.x + d.y, d.x - d.y)) + 360.0 + 22.5, 360.0)
			return ["右", "右下", "下", "左下", "左", "左上", "上", "右上"][int(a / 45.0)] + "方向"
	return "どこか"

func quest_title(i: int) -> String:
	return ["①魔物退治", "②宝探し", "③洞窟の主", "④この地の脅威"][i]

## 報酬（ブラウザ版 vqReward）：金貨・経験値・装備
func quest_gold(i: int) -> int:
	return int(round((90.0 + float(floor_no) * 60.0) * [1.3, 1.5, 3.5, 3.0][i] * (1.0 + float(diff) * 0.8)))

func quest_xp(i: int) -> int:
	return int(round(xp_need(plvl) * [0.1, 0.12, 0.3, 0.25][i]))

func quest_reward_text(i: int) -> String:
	return "%dG ・ 経験値 %d ・ %s" % [quest_gold(i), quest_xp(i), ["魔法以上の装備", "魔法以上の装備（レアが出やすい）", "レア以上の装備（30%でユニーク）", "レア以上の装備（40%でユニーク）"][i]]

func quest_accept_all() -> void:
	var st := _qst()
	if st["acc"]:
		return
	st["acc"] = true
	st["k0"] = kills
	st["p0"] = picks
	st["c0"] = chests_n
	st["s0"] = sp_kills
	msg_text = "依頼を4つ受けた！"
	msg_t = 2.5

func _give(it: Dictionary) -> void:
	if not bag_put(it):
		ground.append({"p": ppos + Vector2(0.8, 0.8), "item": it})

## 持ち物に入れられるか（巻物は、99個に満たない束があれば空き枠がなくても入る）
func bag_room(it: Dictionary) -> bool:
	if bag.find(null) >= 0:
		return true
	if Items.stackable(it):
		for b in bag:
			if Items.stackable(b) and b["name"] == it["name"] and Items.cnt(b) < Items.STACK:
				return true
	return false

## 持ち物に入れる。巻物は同じ束に重ね、あふれた分だけ新しい枠を使う
func bag_put(it: Dictionary) -> bool:
	if Items.stackable(it):
		var left := Items.cnt(it)
		for b in bag:
			if left > 0 and Items.stackable(b) and not is_same(b, it) and b["name"] == it["name"]:
				var mv := mini(left, Items.STACK - Items.cnt(b))
				if mv > 0:
					b["cnt"] = Items.cnt(b) + mv
					left -= mv
		if left <= 0:
			return true
		it["cnt"] = left
	var k := bag.find(null)
	if k < 0:
		return false
	bag[k] = it
	return true

## ばらばらの巻物を、束にまとめる
func bag_stack() -> void:
	for i in bag.size():
		var it = bag[i]
		if Items.stackable(it) and Items.cnt(it) < Items.STACK:
			for j in range(i + 1, bag.size()):
				var b = bag[j]
				if not Items.stackable(b) or b["name"] != it["name"]:
					continue
				var mv := mini(Items.cnt(b), Items.STACK - Items.cnt(it))
				if mv <= 0:
					break
				it["cnt"] = Items.cnt(it) + mv
				if Items.cnt(b) <= mv:
					bag[j] = null
				else:
					b["cnt"] = Items.cnt(b) - mv

## 束から1個だけ減らす
func bag_take1(i: int) -> void:
	if Items.cnt(bag[i]) > 1:
		bag[i]["cnt"] = Items.cnt(bag[i]) - 1
	else:
		bag[i] = null

func _reward_item(minr: String, uniq: float, bonus_lv: int) -> Dictionary:
	var rar := Items.pick_rarity(rng, 12.0)
	if Items.RAR_ORDER.find(rar) < Items.RAR_ORDER.find(minr):
		rar = minr
	if rng.randf() < uniq:
		rar = "unique"
	return Items.make(rng, area_lvl + bonus_lv, rar)

func quest_claim_all() -> void:
	var st := _qst()
	if not st["acc"]:
		return
	var n := 0
	var cl: Array = st["cl"]
	for i in 4:
		if not cl[i] and quest_prog(i) >= quest_need(i):
			cl[i] = true
			n += 1
			gold += quest_gold(i)
			gain_xp(float(quest_xp(i)))
			var qo := {"mf": float(pst.get("mf", 0.0)) + [40.0, 120.0, 100.0, 150.0][i], "minRar": ["magic", "magic", "rare", "rare"][i]}
			if rng.randf() < [0.0, 0.0, 0.3, 0.4][i]:
				qo["rar"] = "unique"
			_give(Items.gen(rng, area_lvl + 2, qo))
	if cl[0] and cl[1] and cl[2] and cl[3] and not st["bonus"]:
		st["bonus"] = true
		_give(Items.make(rng, area_lvl + 3, "unique"))
		var bg := int(round((400.0 + float(floor_no) * 150.0) * (1.0 + float(diff) * 0.8)))
		gold += bg
		gain_xp(round(xp_need(plvl) * 0.5))
		talk.major("依頼をすべて達成", "村長エルダが、深く頭を下げた", "ユニーク装備と %dG を受け取った" % bg)
		msg_text = "★全部達成ボーナス！ ユニーク装備と %dG を受け取った" % bg
		msg_t = 4.0
	elif n > 0:
		msg_text = "報酬を%d個受け取った（持ち物を確認）" % n
		msg_t = 3.0
	else:
		msg_text = "達成した依頼がありません"
		msg_t = 2.0

func quest_panel() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - 300.0, 92.0, 600.0, 450.0)

func quest_btn(k: int) -> Rect2:
	var pr := quest_panel()
	return Rect2(pr.position.x + 22.0 + float(k) * 190.0, pr.end.y - 58.0, 176.0, 40.0)

func _quest_mouse(p: Vector2) -> void:
	if quest_btn(0).has_point(p):
		quest_accept_all()
	elif quest_btn(1).has_point(p):
		quest_claim_all()
	elif quest_btn(2).has_point(p) or not quest_panel().has_point(p):
		quest_open = false

func obj_tex(k: String) -> Texture2D:
	if obj_cache.has(k):
		return obj_cache[k]
	var path := "res://assets/obj/%s.png" % k
	var tx: Texture2D = null
	if ResourceLoader.exists(path):
		tx = load(path)
	if tx == null:
		var im := Image.load_from_file(path)
		if im != null:
			tx = ImageTexture.create_from_image(im)
	obj_cache[k] = tx
	return tx

## 宝箱(最大16)と祠(6〜9)を部屋に置く。商人の品も入れ替える（ブラウザ版 spawnAll / spawnExtras）
func _spawn_wobjs() -> void:
	var cand: Array = []
	for i in range(1, rooms_list.size()):
		var r: Rect2i = rooms_list[i]
		if Vector2(r.get_center()).distance_to(boss_c) > 3.0:
			cand.append(r)
	cand.shuffle()
	var nch := mini(16, cand.size())
	for k in nch:
		var r: Rect2i = cand[k]
		wobjs.append({"kind": "chest", "p": Vector2(r.position.x + 1.0 + rng.randf() * float(r.size.x - 2), r.position.y + 1.0 + rng.randf() * float(r.size.y - 2)), "open": false})
	var nsh := mini(cand.size(), rng.randi_range(6, 9))
	for k in nsh:
		var r2: Rect2i = cand[(k * 3 + 1) % cand.size()]
		wobjs.append({"kind": "shrine", "type": SHRINE_T[rng.randi() % SHRINE_T.size()], "p": Vector2(r2.position.x + 1.0 + rng.randf() * float(r2.size.x - 2), r2.position.y + 1.0 + rng.randf() * float(r2.size.y - 2)), "used": false})
	if mode == "" and cand.size() > 2:
		var cr: Rect2i = cand[cand.size() / 2]
		wobjs.append({"kind": "cave", "p": Vector2(cr.get_center()) + Vector2(0.5, 0.5), "open": false, "used": false})
	# 罠（ブラウザ版 spawnExtras）：3.6秒周期で予告→作動。屋外は種類が変わる
	traps.clear()
	decals.clear()
	if mode == "" and rooms_list.size() > 1:
		var act := int(Areas.area(floor_no)[0])
		var kinds := ["F", "S", "G"]
		if OUT_FLOORS.has(floor_no):
			kinds = ["F", "S", "F"] if act == 5 else ["S", "G", "G"]
		for k in rng.randi_range(45, 65) + floor_no:
			var tr: Rect2i = rooms_list[1 + rng.randi() % (rooms_list.size() - 1)]
			var tp := Vector2(tr.position.x + rng.randf() * float(tr.size.x), tr.position.y + rng.randf() * float(tr.size.y))
			if not walkable(tp.x, tp.y) or in_vr(tp) or tp.distance_to(village_c) < 5.0:
				continue
			traps.append({"p": tp, "k": kinds[rng.randi() % 3], "s": rng.randf(), "st": 0, "fired": false})
	# 水や崖に重なった物をずらす。丘の上には必ず宝箱
	for o in wobjs:
		if String(o["kind"]) != "cave" or not walkable(o["p"].x, o["p"].y):
			o["p"] = terr.fix(o["p"])
	for tp2 in terr.tops:
		if String(tp2[1]) == "spiral" or rng.randf() < 0.5:
			wobjs.append({"kind": "chest", "p": terr.fix(Vector2(tp2[0]) + Vector2(1.2, -0.6)), "open": false})
	_gen_ponds()
	shop_stock.clear()
	var rars := ["normal", "magic", "magic", "magic", "magic", "rare", "rare", "rare"]
	for k in 10:
		shop_stock.append(Items.gen(rng, area_lvl + 1, {"rar": rars[rng.randi() % rars.size()]}))

func _gen_ponds() -> void:
	ponds.clear()
	pond_rip.clear()
	if mode != "" or rooms_list.size() < 2:
		return
	var sc := village_c
	var want := 4 + rng.randi() % 4
	var tries := 0
	while ponds.size() < want and tries < 160:
		tries += 1
		var a := rng.randf() * TAU
		var d := 26.0 + rng.randf() * float(MW) * 0.45
		var q := sc + Vector2.from_angle(a) * d
		var r := 2.2 + rng.randf() * 2.6
		if q.x < 6.0 or q.y < 6.0 or q.x > MW - 6.0 or q.y > MH - 6.0:
			continue
		if q.distance_to(sc) < r + 13.0 or q.distance_to(boss_c) < r + 9.0 or q.distance_to(village_c) < r + 24.0:
			continue
		var ok: bool = walkable(q.x, q.y) and terr.has_flat(q, r) and terr.has_flat(q, r * 0.5)
		for k in 12:
			if not ok:
				break
			var aa := float(k) / 12.0 * TAU
			ok = walkable(q.x + cos(aa) * r, q.y + sin(aa) * r)
		for o in ponds:
			if Vector2(o["p"]).distance_to(q) < float(o["r"]) + r + 3.0:
				ok = false
		for o in wobjs:
			if Vector2(o["p"]).distance_to(q) < r + 2.0:
				ok = false
		if not ok:
			continue
		var w: Array = []
		for k in 16:
			w.append(0.88 + rng.randf() * 0.24)
		ponds.append({"p": q, "r": r, "ph": rng.randf() * 6.28, "w": w})

func pond_at(q: Vector2) -> bool:
	for o in ponds:
		if q.distance_to(o["p"]) < float(o["r"]) * 0.92:
			return true
	return false

func _update_ponds(dt: float) -> void:
	if ponds.is_empty():
		return
	if pond_at(ppos):
		p_slow = maxf(p_slow, 0.25)
		if moving and rng.randf() < dt * 7.0:
			pond_rip.append({"p": ppos + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)), "t": 0.0, "mx": 1.2})
		if moving and rng.randf() < dt * 9.0:
			sparks(ppos, Color(0.67, 0.82, 0.88, 0.5), 1, 1.2)
	for o in ponds:
		var q: Vector2 = o["p"]
		if absf(q.x - ppos.x) < 24.0 and absf(q.y - ppos.y) < 24.0 and rng.randf() < dt * 0.9:
			var rr: float = float(o["r"]) * 0.7
			pond_rip.append({"p": q + Vector2(rng.randf_range(-rr, rr), rng.randf_range(-rr, rr)), "t": 0.0, "mx": 0.9 + rng.randf() * 0.6})
	while pond_rip.size() > 40:
		pond_rip.remove_at(0)
	for i in range(pond_rip.size() - 1, -1, -1):
		pond_rip[i]["t"] = float(pond_rip[i]["t"]) + dt
		if float(pond_rip[i]["t"]) > float(pond_rip[i]["mx"]):
			pond_rip.remove_at(i)

func _pond_poly(o: Dictionary, k: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var q: Vector2 = o["p"]
	var w: Array = o["w"]
	for i in 32:
		var a := float(i) / 32.0 * TAU
		var r: float = float(o["r"]) * k * float(w[(i >> 1) % 16]) * (1.0 + 0.03 * sin(t_total * 1.3 + float(i) * 2.0 + float(o["ph"])))
		pts.append(iso(q + Vector2(cos(a), sin(a)) * r))
	return pts

func _draw_ponds(n: Node2D) -> void:
	for o in ponds:
		var q: Vector2 = o["p"]
		if absf(q.x - ppos.x) > 26.0 or absf(q.y - ppos.y) > 26.0:
			continue
		var c := iso(q)
		var rx: float = float(o["r"]) * 32.0 * 1.42
		var ry: float = rx * 0.5
		n.draw_colored_polygon(_pond_poly(o, 1.18), Color(0.12, 0.09, 0.055, 0.55))
		n.draw_colored_polygon(_pond_poly(o, 1.06), Color(0.07, 0.10, 0.085, 0.75))
		n.draw_colored_polygon(_pond_poly(o, 1.0), Color(0.09, 0.24, 0.28))
		n.draw_colored_polygon(_pond_poly(o, 0.62), Color(0.17, 0.35, 0.38, 0.8))
		n.draw_colored_polygon(_pond_poly(o, 0.3), Color(0.17, 0.35, 0.38, 0.45))
		for k in 4:
			var yy := c.y - ry * 0.5 + float(k) * ry * 0.35 + sin(t_total * 0.8 + float(k) + float(o["ph"])) * 2.0
			n.draw_line(Vector2(c.x - rx * 0.6, yy), Vector2(c.x + rx * 0.6, yy), Color(0.59, 0.82, 0.88, 0.2), 1.6)
		for r2 in pond_rip:
			if Vector2(r2["p"]).distance_to(q) > float(o["r"]) + 1.0:
				continue
			var u: float = float(r2["t"]) / float(r2["mx"])
			var rc := iso(r2["p"])
			n.draw_set_transform(rc, 0.0, Vector2(1.0, 0.5))
			n.draw_arc(Vector2.ZERO, 4.0 + u * 30.0, 0.0, TAU, 20, Color(0.75, 0.9, 0.94, 0.5 * (1.0 - u)), 1.0)
			n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for k in 5:
			var a := t_total * 0.5 + float(k) * 1.3 + float(o["ph"])
			var rr := 0.2 + 0.5 * fmod(float(k) * 0.37, 1.0)
			var sp := iso(q + Vector2(cos(a), sin(a * 1.2)) * float(o["r"]) * rr)
			var sv := sin(t_total * 3.0 + float(k) * 2.0 + float(o["ph"]))
			if sv > 0.4:
				n.draw_circle(sp, 2.0 + sv * 2.0, Color(0.7, 0.9, 1.0, (sv - 0.3) * 0.5))
		n.draw_polyline(_pond_poly(o, 1.0) + PackedVector2Array([_pond_poly(o, 1.0)[0]]), Color(0.59, 0.82, 0.88, 0.28), 1.5)
		for k in 9:
			var a2 := float(k) / 9.0 * TAU + float(o["ph"])
			var rr2: float = float(o["r"]) * (1.02 + 0.1 * sin(float(k) * 3.1))
			var bp := iso(q + Vector2(cos(a2), sin(a2)) * rr2)
			var sw := sin(t_total * 1.6 + float(k)) * 2.0
			var h := 14.0 + float(k % 3) * 5.0
			for j in [-1, 0, 1]:
				n.draw_line(bp + Vector2(j * 2.0, 0), bp + Vector2(j * 4.0 + sw, -h + absf(j) * 3.0), Color(0.29, 0.35, 0.16), 1.4)
			n.draw_circle(bp + Vector2(sw, -h + 1.0), 1.8, Color(0.35, 0.26, 0.16))

func wx_pick() -> String:
	var r := rng.randf()
	if floor_no == 10 or floor_no == 11:
		return "blizzard" if r < 0.5 else ("fog" if r < 0.62 else "clear")
	if floor_no == 4:
		return "sandstorm" if r < 0.4 else "clear"
	if floor_no == 13:
		return "emberstorm" if r < 0.5 else "clear"
	return "rain" if r < 0.3 else ("storm" if r < 0.52 else ("fog" if r < 0.64 else "clear"))

func wx_set(k: String) -> void:
	if wx_k == k:
		return
	wx_k = k
	msg_text = WX_MSG.get(k, "")
	msg_t = 3.0
	if k == "storm" or k == "blizzard" or k == "sandstorm" or k == "emberstorm":
		tone("sine", 70.0, 48.0, 1.4, 0.07)

## ---- 昼夜（朝・昼・夕・夜）と、夜だけに現れる怪異 ----
func _outdoor() -> bool:
	return OUT_FLOORS.has(floor_no) and mode == "" and not _in_village()

func tod_name() -> String:
	var f := fposmod(tod_t / TOD_CYCLE, 1.0)
	if f < 0.18:
		return "朝"
	if f < 0.55:
		return "昼"
	if f < 0.70:
		return "夕"
	return "夜"

func _update_tod(dt: float) -> void:
	if not bool(gs["tod"]):
		tod_nf = maxf(0.0, tod_nf - dt * 0.5)
		tod_blood = false
		tod_dusk = 0.0
		return
	tod_t += dt
	var f := fposmod(tod_t / TOD_CYCLE, 1.0)
	# 夜の濃さ：夕方に向けて暗くなり、夜明けに戻る
	var nf := clampf((f - 0.60) / 0.12, 0.0, 1.0) * (1.0 - clampf((f - 0.95) / 0.05, 0.0, 1.0))
	if f < 0.05:
		nf = maxf(nf, 1.0 - f / 0.05)
	tod_nf += (nf - tod_nf) * minf(1.0, dt * 2.0)
	tod_dusk = maxf(0.0, 1.0 - absf(f - 0.64) / 0.1) + maxf(0.0, 1.0 - absf(f - 0.04) / 0.06) * 0.6
	tod_scare = maxf(0.0, tod_scare - dt * 1.2)
	var nm := tod_name()
	if nm != tod_prev:
		if tod_prev != "" and _outdoor():
			var tm := {"朝": "夜が明けた。朝日が昇る…", "昼": "陽が高くなった", "夕": "空が赤く染まっていく…日が暮れる", "夜": "夜が来た。何かが、目を覚ます…"}
			msg_text = tm.get(nm, "")
			msg_t = 3.0
		if nm == "夜":
			tod_night_no += 1
			tod_blood = rng.randf() < 0.4
			if tod_blood and _outdoor():
				ev_text = "月が血の色に染まった…血月の夜だ"
				msg_t = 4.0
				tod_scare = 1.0
				tone("sawtooth", 90.0, 40.0, 2.0, 0.1)
		if nm != "夜":
			tod_blood = false
		tod_prev = nm
	if not _outdoor() or php <= 0.0:
		return
	var night := tod_nf > 0.55
	# 夜明けに亡霊は消える
	if not night:
		for i in e_count:
			if e_alive[i] == 1 and GHOSTS.has(mon_types[e_type[i]]):
				e_alive[i] = 0
				sparks(e_pos[i], Color(0.7, 0.85, 1.0), 8, 2.0)
		return
	# 亡霊の出現
	tod_sp -= dt
	if tod_sp <= 0.0:
		tod_sp = rng.randf_range(5.0, 9.0) * (0.55 if tod_blood else 1.0)
		var cnt := 0
		for i in e_count:
			if e_alive[i] == 1 and GHOSTS.has(mon_types[e_type[i]]):
				cnt += 1
		if cnt < (9 if tod_blood else 5):
			_spawn_ghost(rng.randf_range(9.0, 13.0))
	# 囁き
	tod_wh -= dt
	if tod_wh <= 0.0:
		tod_wh = rng.randf_range(22.0, 45.0)
		var ws := ["…こっちへ来い…", "背後に、誰かいる", "冷たい手が肩に触れた気がした", "遠くで子供の笑い声がする…", "誰かが名前を呼んでいる", "霧の中で、何かが見ている", "足音が、もう一つ増えた"]
		msg_text = ws[rng.randi() % ws.size()]
		msg_t = 3.0
		tone("sine", rng.randf_range(300.0, 520.0), rng.randf_range(120.0, 200.0), 1.8, 0.03)
		tod_scare = maxf(tod_scare, 0.5)
	# 背後の影（不意打ち）
	tod_jump -= dt
	if tod_jump <= 0.0:
		tod_jump = rng.randf_range(55.0, 100.0)
		var bd := Vector2.from_angle(face + PI + rng.randf_range(-0.6, 0.6))
		var gi := _spawn_ghost(3.2, true)
		if gi >= 0:
			ev_text = "――背後に気配が！"
			msg_t = 2.0
			tod_scare = 1.0
			shake = maxf(shake, 0.25)
			tone("sawtooth", 600.0, 120.0, 0.6, 0.09)
			tone("sine", 900.0, 200.0, 0.8, 0.06)

func _spawn_ghost(dist: float, behind: bool = false) -> int:
	if not bool(gs["ghost"]):
		return -1
	for k in 12:
		var ang := rng.randf() * TAU
		var at := ppos + Vector2.from_angle(ang) * dist
		if not walkable(at.x, at.y):
			continue
		var tn := "bloodghost" if (tod_blood and rng.randf() < 0.5) or rng.randf() < 0.12 else "nightghost"
		var gi := spawn_enemy(tn, at, 1.0)
		if gi >= 0:
			e_stun[gi] = 0.0
			return gi
	return -1

func _update_weather(dt: float) -> void:
	var key := "%d:%s" % [floor_no, mode]
	if wx_key != key:
		wx_key = key
		wx_k = "clear"
		wx_a = 0.0
		wx_nx = rng.randf_range(8.0, 40.0)
		wx_strikes.clear()
		wx_thun.clear()
		wx_bolt = {}
	var tgt := 0.0
	if OUT_FLOORS.has(floor_no) and mode == "":
		wx_nx -= dt
		if wx_nx <= 0.0:
			var nk := wx_pick()
			wx_nx = rng.randf_range(30.0, 70.0) if nk == "clear" else rng.randf_range(60.0, 130.0)
			wx_set(nk)
		tgt = 0.0 if wx_k == "clear" else 1.0
	wx_a += (tgt - wx_a) * minf(1.0, dt * 0.5)
	if wx_k == "clear" and wx_a < 0.02:
		wx_a = 0.0
	wx_flash = maxf(0.0, wx_flash - dt * 3.2)
	if not wx_bolt.is_empty():
		wx_bolt["t"] = float(wx_bolt["t"]) + dt
		if float(wx_bolt["t"]) > 0.34:
			wx_bolt = {}
	if wx_k == "storm" and wx_a > 0.5:
		wx_bt -= dt
		if wx_bt <= 0.0:
			wx_bt = rng.randf_range(3.5, 9.0)
			var real := rng.randf() < 0.55
			wx_flash = 0.95 if real else 0.55
			wx_bolt = {"t": 0.0, "seed": rng.randi(), "world": false}
			wx_thun.append(rng.randf_range(0.15, 0.5) if real else rng.randf_range(0.5, 1.8))
			if real and not _in_village():
				var q := ppos + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
				if walkable(q.x, q.y) and q.distance_to(ppos) < 7.5:
					wx_strikes.append({"p": q, "t": 0.0})
	var ti := wx_thun.size() - 1
	while ti >= 0:
		wx_thun[ti] = float(wx_thun[ti]) - dt
		if float(wx_thun[ti]) <= 0.0:
			tone("sawtooth", rng.randf_range(70.0, 110.0), 26.0, 1.5, 0.085)
			tone("sine", 48.0, 30.0, 1.8, 0.1)
			shake = maxf(shake, 0.12)
			wx_thun.remove_at(ti)
		ti -= 1
	var si := wx_strikes.size() - 1
	while si >= 0:
		var st: Dictionary = wx_strikes[si]
		st["t"] = float(st["t"]) + dt
		if float(st["t"]) >= 1.05:
			# 落雷：近くの敵に最大体力の22%、自分は12%（電撃）
			var sp: Vector2 = st["p"]
			wx_flash = 1.0
			tone("sawtooth", 1800.0, 120.0, 0.25, 0.1)
			tone("sawtooth", 80.0, 28.0, 1.2, 0.12)
			shake = maxf(shake, 0.4)
			sparks(sp, Color(0.82, 0.9, 1.0), 22, 5.0)
			add_ring(sp, 2.6, 0.5, Color(0.81, 0.88, 1.0))
			wx_bolt = {"t": 0.0, "seed": rng.randi(), "world": true, "p": sp}
			for m in query(sp, 2.1):
				deal(m, maxf(30.0, round(e_max[m] * 0.22)), "light")
			if ppos.distance_to(sp) < 1.9:
				hurt_player(maxf(20.0, round(pmaxhp * 0.12)), "light")
			wx_strikes.remove_at(si)
		si -= 1
	if weather:
		weather.queue_redraw()

## BGM の場面選び（ブラウザ版 musPick）：恐怖イベント > 主 > 戦闘 > 村 / 迷宮
func _update_music(dt: float) -> void:
	mus_cmb = maxf(0.0, mus_cmb - dt)
	mus_t -= dt
	if mus_t > 0.0 or snd == null:
		return
	mus_t = 0.5
	var m := "dungeon"
	if blackout_t > 0.0 or hor.busy() or not specials.is_empty() or not ev4.is_empty() or ev3.has("moon") or ev3.has("eye") or ev3.has("par") or ev3.has("hh") or dread_t > 0.0:
		m = "horror"
	else:
		var bossn: bool = not boss.is_empty() and boss["alive"] and boss["p"].distance_to(ppos) < 14.0 and not _in_village()
		var near := false
		if not _in_village():
			for q in query(ppos, 9.0):
				near = true
				break
		if bossn:
			mus_cmb = 5.0
			mus_boss = true
		elif near:
			mus_cmb = maxf(mus_cmb, 3.5)
		if mus_cmb <= 0.0:
			mus_boss = false
		m = "boss" if (bossn or (mus_boss and mus_cmb > 0.0)) else ("combat" if mus_cmb > 0.0 else ("village" if (_in_village() and mode == "") else "dungeon"))
	snd.set_mood(m)

## 闇の力（ブラウザ版 darkTick）：主や一部の敵が、暗闇(blackout)や幻影(dread)を呼ぶ
func _dark_tick(st: Dictionary, kinds: Array, sdt: float, d: float) -> void:
	st["dk"] = float(st.get("dk", rng.randf_range(4.0, 9.0))) - sdt
	if float(st["dk"]) > 0.0 or d > 12.0 or _in_village():
		return
	var k: String = kinds[rng.randi() % kinds.size()]
	if k == "blackout":
		if blackout_t > 0.0 or dk_cd > t_total:
			st["dk"] = 3.0
			return
		blackout_t = 6.5
		dk_cd = t_total + 24.0
		st["dk"] = rng.randf_range(18.0, 26.0)
		ev_text = "光が…喰われていく"
		msg_t = 3.0
		tone("sawtooth", 110.0, 24.0, 2.8, 0.12)
		tone("sine", 55.0, 30.0, 3.0, 0.12)
		shake = maxf(shake, 0.3)
	else:
		if dread_t > 0.0:
			st["dk"] = 4.0
			return
		dread_t = 5.0
		st["dk"] = rng.randf_range(14.0, 20.0)
		for q in 6:
			var a := rng.randf() * TAU
			ills.append({"p": ppos + Vector2.from_angle(a) * rng.randf_range(6.0, 9.0), "t": 0.0, "sp": rng.randf_range(2.2, 3.2), "ph": rng.randf() * 6.0})
		ev_text = "耳元で、囁き声がする…"
		msg_t = 3.0
		tone("sine", 620.0, 180.0, 1.2, 0.03)
		tone("triangle", 260.0, 90.0, 1.6, 0.03)

func _update_ills(dt: float) -> void:
	dread_t = maxf(0.0, dread_t - dt)
	var k := ills.size() - 1
	while k >= 0:
		var il: Dictionary = ills[k]
		il["t"] = float(il["t"]) + dt
		var d: Vector2 = ppos - il["p"]
		if d.length() > 1.2:
			il["p"] = il["p"] + d.normalized() * float(il["sp"]) * dt
		if float(il["t"]) > 7.0 or d.length() <= 1.2:
			ills.remove_at(k)
		k -= 1

func _draw_ills(n: Node2D) -> void:
	for il in ills:
		var c := iso(il["p"])
		var al := clampf(minf(float(il["t"]) / 0.8, (7.0 - float(il["t"])) / 1.2), 0.0, 1.0) * 0.6
		var sw := sin(t_total * 3.0 + float(il["ph"])) * 3.0
		n.draw_set_transform(c, 0.0, Vector2(1.0, 0.45))
		n.draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.35 * al))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		n.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 0), c + Vector2(-7 + sw, -34), c + Vector2(0, -50), c + Vector2(7 + sw, -34), c + Vector2(9, 0)]), Color(0.04, 0.02, 0.07, al))
		n.draw_circle(c + Vector2(sw, -52), 7.0, Color(0.04, 0.02, 0.07, al))
		n.draw_circle(c + Vector2(sw - 2.5, -53), 1.3, Color(0.85, 0.7, 1.0, al))
		n.draw_circle(c + Vector2(sw + 2.5, -53), 1.3, Color(0.85, 0.7, 1.0, al))

func _update_traps() -> void:
	var dm := 6.0 + float(area_lvl) * 2.2
	for tp in traps:
		var q: Vector2 = tp["p"]
		if absf(q.x - ppos.x) > 24.0 or absf(q.y - ppos.y) > 24.0:
			continue
		var ph := fmod(t_total + float(tp["s"]) * 3.6, 3.6)
		tp["st"] = (2 if ph > 3.05 else 1) if ph > 2.7 else 0
		if int(tp["st"]) == 2 and not tp["fired"]:
			tp["fired"] = true
			var kk: String = tp["k"]
			sparks(q, Color(1.0, 0.78, 0.39) if kk == "F" else (Color(0.9, 0.9, 0.94) if kk == "S" else Color(0.5, 0.9, 0.35)), 8, 4.0)
			if ppos.distance_to(q) < 1.05:
				hurt_player(dm, "fire" if kk == "F" else "phys")
				if kk == "G":
					poison_player(dm * 1.4)
		if ph < 2.7:
			tp["fired"] = false

func _draw_ground_fx(n: Node2D) -> void:
	if not a4():
		_draw_ponds(n)
		_draw_ills(n)
	_draw_ev5(n)
	_draw_ev4(n)
	_draw_ev3(n)
	if mode == "cave" and not a4():
		_draw_portal(n, cave_exit, Color(0.7, 0.6, 1.0))
	for dc in (decals if not a4() else []):
		var dp: Vector2 = dc["p"]
		if absf(dp.x - ppos.x) + absf(dp.y - ppos.y) > 30.0:
			continue
		n.draw_set_transform(iso(dp), float(dc["a"]), Vector2(1.0, 0.5))
		n.draw_circle(Vector2.ZERO, float(dc["r"]), Color(0.32, 0.02, 0.02, 0.5))
		n.draw_circle(Vector2(float(dc["r"]) * 0.7, float(dc["s"]) * 6.0), float(dc["r"]) * 0.45, Color(0.28, 0.02, 0.02, 0.45))
		n.draw_circle(Vector2(-float(dc["r"]) * 0.5, -float(dc["s"]) * 8.0), float(dc["r"]) * 0.3, Color(0.3, 0.02, 0.02, 0.4))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for tp in traps:
		var q: Vector2 = tp["p"]
		if absf(q.x - ppos.x) + absf(q.y - ppos.y) > 26.0:
			continue
		var ci := int(floor(q.y)) * MW + int(floor(q.x))
		if expl.size() == MW * MH and expl[ci] == 0:
			continue
		var c := iso(q)
		var st: int = tp["st"]
		var kk: String = tp["k"]
		var pu := 0.5 + 0.5 * sin(t_total * 22.0)
		if a4():
			# 台座は3Dモデル。炎・毒の煙・発動の予告だけ重ねる
			if st == 1:
				n.draw_set_transform(c, 0.0, Vector2(1.0, 0.6))
				n.draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 24, Color(1.0, 0.3, 0.2, 0.35 + 0.45 * pu), 2.0)
				n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			elif st == 2 and kk == "F":
				for fk in 5:
					var fx := float(fk - 2) * 6.0
					var fh := 34.0 + 16.0 * sin(t_total * 21.0 + float(fk) * 2.1)
					n.draw_colored_polygon(PackedVector2Array([c + Vector2(fx - 6.0, 0), c + Vector2(fx + 6.0, 0), c + Vector2(fx + pu * 3.0, -fh)]), Color(1.0, 0.45 + 0.1 * float(fk % 2), 0.12, 0.55))
			elif st == 2 and kk == "G":
				for gk in 4:
					n.draw_circle(c + Vector2(12.0 * sin(t_total * 2.0 + float(gk) * 1.7), -8.0 - 9.0 * float(gk)), 15.0 - float(gk) * 1.5, Color(0.42, 0.8, 0.28, 0.16))
			continue
		n.draw_set_transform(c, 0.0, Vector2(1.0, 0.47))
		n.draw_circle(Vector2.ZERO, 14.0, Color(0, 0, 0, 0.45))
		n.draw_circle(Vector2(0, -1), 12.0, Color(0.22, 0.19, 0.17) if kk == "F" else (Color(0.29, 0.27, 0.31) if kk == "S" else Color(0.18, 0.23, 0.16)))
		n.draw_arc(Vector2(0, -1), 12.0, 0.0, TAU, 20, Color(0.08, 0.07, 0.06), 1.0)
		if kk == "G":
			n.draw_circle(Vector2(0, -1), 5.0, Color(0.05, 0.07, 0.03))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if kk == "F":
			for i in range(-2, 3):
				n.draw_line(c + Vector2(float(i) * 3.8 - 3.0, -2.0), c + Vector2(float(i) * 3.8 + 3.0, 1.4), Color(0.07, 0.06, 0.05), 1.4)
			if st == 2:
				n.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 0), c + Vector2(-6, -22), c + Vector2(pu * 3.0, -40), c + Vector2(6, -22), c + Vector2(8, 0)]), Color(1.0, 0.67, 0.2, 0.9))
				n.draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 0), c + Vector2(0, -24), c + Vector2(3, 0)]), Color(1.0, 0.96, 0.75, 0.9))
			elif st == 1:
				n.draw_circle(c + Vector2(0, -1), 6.0 + pu * 3.0, Color(1.0, 0.4, 0.12, 0.35 + 0.35 * pu))
		elif kk == "S":
			var h := 15.0 if st == 2 else (4.0 if st == 1 else 1.4)
			for sq in [Vector2(-6, -1), Vector2(0, -3), Vector2(6, -1), Vector2(-3, 2), Vector2(3, 2), Vector2(0, 0.5)]:
				if h < 2.0:
					n.draw_circle(c + sq, 1.2, Color(0.08, 0.07, 0.1))
				else:
					n.draw_colored_polygon(PackedVector2Array([c + sq + Vector2(-2, 0), c + sq + Vector2(2, 0), c + sq + Vector2(0, -h)]), Color(0.83, 0.85, 0.89))
			if st == 1:
				n.draw_circle(c, 7.0, Color(1.0, 0.31, 0.24, 0.3 + 0.2 * pu))
		else:
			if st >= 1:
				n.draw_circle(c + Vector2(0, -2), 9.0 if st == 1 else 16.0, Color(0.5, 0.9, 0.35, 0.3 if st == 1 else 0.4))
				if st == 2:
					n.draw_circle(c + Vector2(4.0 * sin(t_total * 5.0), -14.0), 11.0, Color(0.47, 0.86, 0.31, 0.25))

func _update_wobjs() -> void:
	_update_traps()
	_update_ponds(get_process_delta_time())
	for o in wobjs:
		if o["kind"] == "cave":
			var cd: float = o["p"].distance_to(ppos)
			if cd > 2.5:
				cave_lock = false
			elif cd < 1.2 and not cave_lock and mode == "" and (auto_mode < 2 or au_man):
				enter_special("cave")
				return
			continue
		if o["p"].distance_to(ppos) > 1.1:
			continue
		if o["kind"] == "chest" and not o["open"]:
			o["open"] = true
			chests_n += 1
			sfx("pick")
			for k in rng.randi_range(1, 3):
				ground.append({"p": o["p"] + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8)), "item": Items.gen(rng, area_lvl + 1, {"mf": float(pst.get("mf", 0.0)) + 40.0, "minRar": "magic" if k == 0 else ""})})
			loot.append({"p": o["p"] + Vector2(0.4, 0.5), "kind": "gold", "amt": int(round(rng.randf_range(10.0, 30.0) * (1.0 + float(area_lvl) * 0.5)))})
			add_ring(o["p"], 1.2, 0.4, Color(1.0, 0.89, 0.43))
		elif o["kind"] == "shrine" and not o["used"]:
			o["used"] = true
			sfx("equip")
			var ty: String = o["type"]
			add_ring(o["p"], 3.0, 0.7, Color(1.0, 0.9, 0.6))
			if ty == "hp":
				php = pmaxhp
				msg_text = "生命の祠：生命力が満ちた"
			elif ty == "mp":
				pmp = pmaxmp
				msg_text = "魔力の祠：マナが満ちた"
			elif ty == "undead":
				for k in 3:
					_add_ally("archer" if k == 2 else "skeleton", o["p"] + Vector2.from_angle(float(k) * 2.1) * 1.5, 90.0, 1.2, 1.0, "亡者の護衛")
				msg_text = "死者の祠：亡者の護衛が目覚めた"
			elif ty == "fortune":
				for k in 4:
					loot.append({"p": o["p"] + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)), "kind": "gold", "amt": int(round(rng.randf_range(20.0, 50.0) * (1.0 + float(area_lvl) * 0.5)))})
				ground.append({"p": o["p"] + Vector2(0.6, 0.6), "item": Items.gen(rng, area_lvl + 1, {"mf": float(pst.get("mf", 0.0)) + 60.0, "minRar": "magic"})})
				msg_text = "財宝の祠：財宝があふれた"
			else:
				var bid: String = "shr_" + ty
				bufs[bid] = 60.0
				recalc()
				msg_text = "%s：%s（60秒）" % [SHRINE_N[ty], SkData.SK[bid]["n"] if SkData.SK.has(bid) else "祝福"]
			msg_t = 3.0

func _draw_wobjs(n: Node2D, behind: bool) -> void:
	var pk := ppos.x + ppos.y
	if behind:
		_draw_ground_fx(n)
	for o in wobjs:
		var wp: Vector2 = o["p"]
		if ((wp.x + wp.y) < pk) != behind:
			continue
		if absf(wp.x - ppos.x) + absf(wp.y - ppos.y) > 40.0:
			continue
		var ci := int(floor(wp.y)) * MW + int(floor(wp.x))
		if expl.size() == MW * MH and expl[ci] == 0:
			continue
		if o["kind"] == "cave":
			var ctx2 := obj_tex("cave")
			if ctx2 != null and not a4():
				n.draw_texture(ctx2, iso(wp) - Vector2(35, 70))
			var cf := ThemeDB.fallback_font
			n.draw_string_outline(cf, top_of(wp, 2.6, 78.0) + Vector2(-40, 0), "洞窟", HORIZONTAL_ALIGNMENT_CENTER, 80, 12, 3, Color(0, 0, 0, 0.85))
			n.draw_string(cf, top_of(wp, 2.6, 78.0) + Vector2(-40, 0), "洞窟", HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color(0.7, 0.62, 1.0))
			continue
		var key := ("chest1" if o["open"] else "chest0") if o["kind"] == "chest" else ("shrine_used" if o["used"] else "shrine_" + String(o["type"]).replace("undead", "mp"))
		if a4():
			continue
		var tx := obj_tex(key)
		if tx != null:
			n.draw_texture(tx, iso(wp) - OBJ_ANCH.get(key, Vector2(30, 60)))
	if behind and mode == "" and npcs.size() > 1:
		var mtx := obj_tex("merchant")
		if mtx != null:
			if not hq_on:
				n.draw_texture(mtx, iso(npcs[1]["p"]) - OBJ_ANCH["merchant"])
			var fnt := ThemeDB.fallback_font
			var nw := fnt.get_string_size("行商人ハルド", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			if tp_on() and ppos.distance_to(npcs[1]["p"]) > 13.0:
				return
			n.draw_string_outline(fnt, top_of(npcs[1]["p"], 2.1, 76.0) + Vector2(-nw * 0.5, 0), "行商人ハルド", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.85))
			n.draw_string(fnt, top_of(npcs[1]["p"], 2.1, 76.0) + Vector2(-nw * 0.5, 0), "行商人ハルド", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.5, 0.8, 1.0))

## 売値（ブラウザ版 sellPrice）。買値はその4倍
const NPC_T := {"elder": "依頼", "shop": "売り買い", "heal": "回復", "stash": "倉庫", "smith": "鍛冶屋", "trader": "取引所", "villager": "うわさ話", "guard": "地図", "coach": "主のもとへ"}
## 村で話せる人の頭の上の印
func _npc_marks(n: Node2D) -> void:
	if mode != "" or npcs.is_empty() or ppos.distance_to(village_c) > 30.0:
		return
	var f := ThemeDB.fallback_font
	for o in npcs:
		var d: float = ppos.distance_to(o["p"])
		if d > (13.0 if tp_on() else 26.0):
			continue
		var k: String = NPC_T.get(o["kind"], "")
		var hot: bool = o["kind"] == "elder" and _qst_mark()
		var w := f.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16.0
		var c := top_of(o["p"], 2.6 if o["kind"] != "coach" else 4.4, 104.0 if o["kind"] != "coach" else 178.0) + Vector2(0, -16.0 + sin(t_total * 2.2 + float(o["p"].x)) * 2.0)
		if c.x < -5000.0:
			continue
		var r := Rect2(c + Vector2(-w * 0.5, -20.0), Vector2(w, 18.0))
		var col := Color(1.0, 0.85, 0.35) if hot or d < 3.2 else Color(0.86, 0.74, 0.52)
		n.draw_rect(r, Color(0.05, 0.03, 0.025, 0.88))
		n.draw_rect(r, Color(col.r, col.g, col.b, 0.9), false, 1.4)
		n.draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -2), c + Vector2(5, -2), c + Vector2(0, 5)]), Color(col.r, col.g, col.b, 0.9))
		n.draw_string(f, r.position + Vector2(0, 14), k + (" ！" if hot else ""), HORIZONTAL_ALIGNMENT_CENTER, w, 13, col)

func _qst_mark() -> bool:
	return not bool(_qst().get("acc", false))

func sell_price(it: Dictionary) -> int:
	var rm := {"normal": 0.6, "magic": 2.0, "rare": 5.0, "unique": 60.0, "set": 25.0, "elite": 120.0, "class": 14.0}
	return maxi(1, int(round((4.0 + float(it.get("ilvl", 1)) * 2.2) * float(rm.get(it.get("rar", "normal"), 0.6)) * (1.0 + float(it.get("mods", {}).size()) * 0.2))))

func pot_price(t: String) -> int:
	match t:
		"hp":
			return 25 + plvl * 7
		"mp":
			return 30 + plvl * 7
		"rj":
			return 70 + plvl * 14
	return 55 + plvl * 12

var menu_open := false   # 左上の三本線メニュー
var merc_gear := {}     # 傭兵クラス別の装備 {クラス: {スロット: アイテム}}
var mg_t := 0.0
var au_last := {}       # オート中に技を最後に使った時刻 {id: t_total}
var ui_hold := false     # UIが押下を受け取った間は移動に回さない
var kb_move := false     # 矢印キー移動中

## いま開いている画面（PC）：[名前, 枠]。右上に閉じるボタンが付く
func open_panels() -> Array:
	var vs := get_viewport().get_visible_rect().size
	if tab_on() or shared_ui():
		return []
	if help_open:
		return [["help", Rect2(vs.x * 0.5 - 380.0, 14.0, 760.0, 120.0 + float(HELP.size()) * minf(30.0, (vs.y - 150.0) / float(HELP.size())))]]
	if pause_open:
		return [["set", set_panel()]] if set_open else [["pause", Rect2(vs.x * 0.5 - 190.0, 135.0, 380.0, 430.0)]]
	var a: Array = []
	if menu_open:
		a.append(["menu", menu_panel()])
	if acfg_open:
		a.append(["acfg", ac_panel()])
	if inv_open:
		a.append(["inv", inv_panel()])
	if quest_open:
		a.append(["quest", quest_panel()])
	if char_open:
		a.append(["char", char_panel()])
	if shop_open:
		a.append(["shop", shop_panel()])
	if wp_open:
		a.append(["wp", wp_panel()])
	return a

func close_btn(r: Rect2) -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(minf(r.end.x - 20.0, vs.x - 38.0), maxf(r.position.y - 16.0, 4.0), 34.0, 34.0)

func close_panel(k: String) -> void:
	match k:
		"help":
			help_open = false
		"set":
			set_open = false
		"pause":
			pause_open = false
		"menu":
			menu_open = false
		"merc":
			merc_open = false
		"acfg":
			acfg_open = false
		"inv":
			inv_open = false
			stash_open = false
		"quest":
			quest_open = false
		"char":
			char_open = false
		"shop":
			shop_open = false
			sell_mode = false
		"wp":
			wp_open = false
	sfx("ui")

## 開いている画面の上か（その下のチャットは押せない）
func _panel_at(p: Vector2) -> bool:
	if pause_open or help_open or ura_open or smith_open:
		return true
	for l in open_panels():
		if Rect2(l[1]).grow(4.0).has_point(p) or close_btn(l[1]).has_point(p):
			return true
	return false

func _close_click(p: Vector2) -> bool:
	if cloud != null and cloud.is_open():
		return false
	var l := open_panels()
	for i in range(l.size() - 1, -1, -1):
		if close_btn(l[i][1]).grow(3.0).has_point(p):
			close_panel(l[i][0])
			return true
	return false

## 画面のその場所に、枠・地図・ボタンなどがあるか（あれば、歩く・向きを変える操作をしない）
func ui_over(p: Vector2) -> bool:
	if title_open or tab_on():
		return false
	var vs := get_viewport().get_visible_rect().size
	if p.x < 0.0 or p.y < 0.0:
		return false
	if p.y > vs.y - 104.0 or (p.y > vs.y - 193.0 and (p.x < 206.0 or p.x > vs.x - 207.0)):
		return true
	if minimap != null and minimap.visible and minimap.get_global_rect().has_point(p):
		return true
	if ham_btn().has_point(p) or (talk != null and talk.hit(p)) or aid.hit_pc(p) >= 0:
		return true
	for l in open_panels():
		if Rect2(l[1]).grow(4.0).has_point(p) or close_btn(l[1]).has_point(p):
			return true
	for k in 4:
		if int(evi[EVI_K[k]]) > 0 and evi_btn(k).has_point(p):
			return true
	return false

## 新しい地に着いた知らせ
func _floor_major() -> void:
	var ar: Array = Areas.area(floor_no)
	match mode:
		"cave":
			talk.major("洞窟", "暗闇の奥に、主の気配がする", "入口の光から外へ戻れる")
		"cow":
			talk.major("牛の牧場", "モォォ……　何かがおかしい", "無数の牛たち。奥の牛王を倒せ（すべての装備が落ちる）", true)
		"ghost":
			talk.major("幽冥の線路", "ここは、生者の来る場所ではない", "強敵ばかり。奥の車掌を倒せば切符が手に入る", true)
		_:
			talk.major("ACT%d　%s" % [ar[0], ar[1]], ar[2], Areas.VNAME[ar[0]] + "（村）　" + (story.goal() if story != null else ""))

func ham_btn() -> Rect2:
	return Rect2(14.0, 44.0, 46.0, 34.0)

func hub_btn() -> Rect2:
	return _mrect(7 if ura else 6)

## 寝返った味方の「捜索」「主のもとへ」
func sc_btn(k: int) -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x - (330.0 if tab_on() else 230.0) - ph.inr, (vs.y - 330.0 if tab_on() else 470.0) + float(k) * (60.0 if tab_on() else 36.0), 316.0 if tab_on() else 216.0, 52.0 if tab_on() else 30.0)

func menu_panel() -> Rect2:
	return Rect2(14.0, 82.0, 168.0, (8.0 if ura else 7.0) * 34.0 + 8.0)

func _mrect(k: int) -> Rect2:
	if not menu_open:
		return Rect2(-1000.0, -1000.0, 1.0, 1.0)
	return Rect2(18.0, 86.0 + float(k) * 34.0, 160.0, 30.0)

func char_button() -> Rect2:
	return _mrect(1)

func sell_button() -> Rect2:
	var pr := shop_panel()
	return Rect2(pr.end.x - 96.0, pr.position.y + 6.0, 90.0, 24.0)

## パネル上の欄（ポーション・技）をクリック／タップしたときの処理。処理したら true
func _hud_tap(p: Vector2) -> bool:
	var ai: int = aid.hit_pc(p)
	if ai >= 0 and not _panel_at(p):
		aid.click(ai)
		return true
	if merc_btn().has_point(p):
		menu_open = false
		merc_open = true
		inv_open = false
		quest_open = false
		char_open = false
		shop_open = false
		return true
	if acfg_btn().has_point(p):
		menu_open = false
		acfg_open = true
		inv_open = false
		quest_open = false
		char_open = false
		shop_open = false
		return true
	if hub_btn().has_point(p):
		menu_open = false
		wu.open("hub")
		return true
	var sb: Array = chs.btns()
	for k in sb.size():
		if sc_btn(k).has_point(p):
			sb[k][1].call()
			return true
	if auto_btn().has_point(p):
		menu_open = false
		_auto_cycle()
		return true
	for ek in 4:
		if int(evi[EVI_K[ek]]) > 0 and evi_btn(ek).has_point(p):
			ev3_use(EVI_K[ek])
			return true
	if tab_on():
		return false
	var vs := get_viewport().get_visible_rect().size
	var ox := (vs.x - 1280.0) * 0.5
	var oy := vs.y - 720.0
	for i in 4:
		if Rect2(ox + 743.8 + float(i) * 53.5, oy + 625.9, 48.9, 48.9).has_point(p):
			drink_pot(POT_T[i])
			return true
	var ids := sk_cast_ids()
	for i in mini(7, ids.size()):
		if Rect2(ox + 327.2 + float(i + 1) * 51.2, oy + 627.1, 46.6, 46.6).has_point(p):
			if sk_level(ids[i]) > 0:
				sk_right = ids[i]
				_class_skills()
			else:
				msg_text = "%s はまだ覚えていない（C で技に振る）" % SkData.SK[ids[i]]["n"]
				msg_t = 2.0
			return true
	return false

func shop_panel() -> Rect2:
	return Rect2(18.0, 192.0, 226.0, 400.0)

func shop_row(i: int) -> Rect2:
	var pr := shop_panel()
	return Rect2(pr.position.x + 8.0, pr.position.y + 34.0 + float(i) * 27.0, pr.size.x - 16.0, 25.0)

func shop_pot(i: int) -> Rect2:
	var pr := shop_panel()
	return Rect2(pr.position.x + 8.0 + float(i) * 53.0, pr.end.y - 62.0, 50.0, 52.0)

func _shop_mouse(p: Vector2) -> bool:
	if not shop_panel().has_point(p):
		return false
	if bb_button().has_point(p):
		_bb_prune()
		shop_bb = not shop_bb
		return true
	var lst := shop_list()
	for i in lst.size():
		if lst[i] != null and shop_row(i).has_point(p):
			var pr := shop_price(i)
			var slot := bag.find(null)
			if gold < pr:
				msg_text = "金貨が足りない"
				msg_t = 1.5
			elif slot < 0:
				msg_text = "持ち物がいっぱいだ"
				msg_t = 1.5
			else:
				gold -= pr
				bag[slot] = lst[i]
				if shop_bb:
					sold.remove_at(i)
				else:
					shop_stock[i] = null
				sfx("gold")
			return true
	for i in 4:
		if shop_pot(i).has_point(p):
			var t: String = POT_T[i]
			var pp := pot_price(t)
			if gold < pp:
				msg_text = "金貨が足りない"
				msg_t = 1.5
			elif int(pots[t]) < 999:
				gold -= pp
				pots[t] = int(pots[t]) + 1
			return true
	return true

func wp_pos() -> Vector2:
	return village_c + Vector2(1.6, 5.8)

func wp_panel() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - 280.0, 100.0, 560.0, 440.0)

func wp_row(f: int) -> Rect2:
	var pr := wp_panel()
	return Rect2(pr.position.x + 14.0 + float((f - 1) / 9) * 268.0, pr.position.y + 50.0 + float((f - 1) % 9) * 41.0, 262.0, 37.0)

func _wp_mouse(p: Vector2) -> void:
	if not wp_panel().has_point(p):
		wp_open = false
		return
	for f in range(1, Areas.FLOORS + 1):
		if wp_row(f).has_point(p):
			if wps.has(f):
				wp_open = false
				if f != floor_no:
					enter_floor(f)
					msg_text = "ワープした：%s" % Areas.area(f)[1]
					msg_t = 2.5
			else:
				msg_text = "その場所のワープポイントは、まだ登録していない"
				msg_t = 2.0
			return

## 話しかけられる人・物までの近さ。馬車は、つながれた馬の先までが「近く」
func npc_dist(n: Dictionary) -> float:
	if n["kind"] == "coach":
		var a: Vector2 = n["p"]
		return maxf(0.0, ppos.distance_to(Geometry2D.get_closest_point_to_segment(ppos, a, a + Vector2(4.6, 0.0))) - 0.9)
	return ppos.distance_to(n["p"])

func wp_npc() -> Dictionary:
	return {"p": wp_pos(), "name": "ワープポイント", "kind": "wp"}

const NPC_NEAR := 3.3
var npc_go := {}             # 押した相手。そばまで歩いてから話す
var npc_go_t := 0.0

## 画面で押した所にいる人・物。体でも、頭の上の札でもよい。いなければ空
func _npc_at(ms: Vector2) -> Dictionary:
	if mode != "" or npcs.is_empty() or ppos.distance_to(village_c) > 40.0:
		return {}
	var best := {}
	var bd := 1.0
	for n in npcs + [wp_npc()]:
		var k: String = n["kind"]
		var segs: Array = []
		var wid := 34.0
		if k == "coach":
			wid = 62.0
			for z in [0.0, 1.5, 3.0, 4.4]:
				segs.append([Vector2(n["p"]) + Vector2(z, 0.0), 2.6 if z < 1.0 else 1.9, 150.0 if z < 1.0 else 90.0])
			segs.append([n["p"], 4.6, 215.0])
		elif k == "stash" or k == "wp":
			wid = 46.0
			segs.append([n["p"], 1.4 if k == "wp" else 2.6, 50.0 if k == "wp" else 126.0])
		else:
			segs.append([n["p"], 2.75, 138.0])
		for q in segs:
			var a := top_of(q[0], 0.0, 0.0)
			var b := top_of(q[0], q[1], q[2])
			if a.x < -5000.0 or b.x < -5000.0:
				continue
			var w := wid
			if tp_on():
				w = maxf(24.0, a.distance_to(b) / maxf(0.5, float(q[1])) * (0.55 if k != "coach" else 1.0))
			var d := ms.distance_to(Geometry2D.get_closest_point_to_segment(ms, a, b)) / w
			if d < bd:
				bd = d
				best = n
	if tp_on() and not best.is_empty() and npc_dist(best) > 14.0:
		return {}
	return best

## 押した相手に話しかける。離れていたら、歩いて行ってから話す
func npc_touch(n: Dictionary) -> void:
	npc_go = {}
	hold_l = false
	atk_target = -1
	atk_once = false
	atk_boss = false
	if npc_dist(n) <= NPC_NEAR:
		npc_act(n)
		return
	npc_go = n
	npc_go_t = 0.0
	au_man = true
	nav_t = 0.0
	_nav_to(_npc_side(n))

func _npc_side(n: Dictionary) -> Vector2:
	var p: Vector2 = n["p"]
	if n["kind"] == "coach":
		p = Geometry2D.get_closest_point_to_segment(ppos, p, p + Vector2(4.6, 0.0))
	return p + (ppos - p).normalized() * 1.9

func _npc_walk(dt: float) -> void:
	if npc_go.is_empty():
		return
	npc_go_t += dt
	if _ui_blocks() or kb_move or stick_id != -1 or npc_go_t > 20.0 or php <= 0.0:
		npc_go = {}
		return
	if npc_dist(npc_go) <= NPC_NEAR - 0.5 or (not moving and npc_go_t > 0.3 and npc_dist(npc_go) <= NPC_NEAR + 1.2):
		var n := npc_go
		npc_go = {}
		moving = false
		nav.clear()
		npc_act(n)
	elif not moving and npc_go_t > 0.3:
		nav_t = 0.0
		_nav_to(_npc_side(npc_go))
		if npc_go_t > 12.0:
			npc_go = {}

func ctx_btn() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - 150.0, vs.y - 196.0, 300.0, 44.0)

func npc_act(npc: Dictionary) -> void:
	moving = false
	hold_l = false
	nav.clear()
	match npc["kind"]:
		"wp":
			wp_open = true
			inv_open = false
			quest_open = false
			char_open = false
			shop_open = false
		"trader", "villager", "guard", "coach":
			wu.talk_to(npc["kind"])
			moving = false
			hold_l = false
		"elder":
			quest_open = true
			inv_open = false
		"heal":
			php = pmaxhp
			pmp = pmaxmp
			msg_text = "癒し手：傷が癒えた"
			msg_t = 2.0
		"smith":
			smith_open = true
			msg_t = 0.0
			rf_new = {}
			moving = false
			hold_l = false
		"shop":
			shop_open = true
			inv_open = true
			quest_open = false
			char_open = false
		_:
			stash_open = true
			inv_open = true
			quest_open = false
			char_open = false
			shop_open = false

# ---------- マップ生成 ----------
func _gen_map() -> void:
	terr.reset()
	map.resize(MW * MH)
	map.fill(0)
	var vw := 52
	var vh := 44
	blk.clear()
	vrect = Rect2i(rng.randi_range(6, MW - vw - 6), rng.randi_range(6, MH - vh - 6), vw, vh)
	var rooms: Array[Rect2i] = [vrect]
	var big: Array = []      # 丘にする大きな部屋
	for yy in range(vrect.position.y, vrect.end.y):
		for xx in range(vrect.position.x, vrect.end.x):
			map[yy * MW + xx] = 1
	for i in 150:
		var hill := i < 70
		if hill and (big.size() >= 5 or (i < 40 and big.size() >= 3)):
			continue
		var w := rng.randi_range(8, 16)
		var h := rng.randi_range(8, 16)
		if hill:
			w = rng.randi_range(21, 25) if i < 40 else rng.randi_range(14, 17)
			h = w + rng.randi_range(-1, 1)
		var x := rng.randi_range(2, MW - w - 3)
		var y := rng.randi_range(2, MH - h - 3)
		var r := Rect2i(x, y, w, h)
		var ok := true
		for o in rooms:
			if r.grow(2).intersects(o):
				ok = false
				break
		if not ok:
			continue
		rooms.append(r)
		if hill:
			big.append(r)
		for yy in range(r.position.y, r.end.y):
			for xx in range(r.position.x, r.end.x):
				map[yy * MW + xx] = 1
	for i in range(1, rooms.size()):
		var a := rooms[i - 1].get_center()
		var b := rooms[i].get_center()
		var x := a.x
		var y := a.y
		while x != b.x:
			x += signi(b.x - x)
			for k in 2:
				map[(y + k) * MW + x] = 1
				terr.cor[(y + k) * MW + x] = 1
			terr.mark_run(x, y, 0)
		while y != b.y:
			y += signi(b.y - y)
			for k in 2:
				map[y * MW + x + k] = 1
				terr.cor[y * MW + x + k] = 1
			terr.mark_run(x, y, 1)
	rooms_list = rooms
	# 村の柵：外側が通路になっている所だけ「門」、それ以外は通れない柵
	fence.clear()
	fence_set.clear()
	gates.clear()
	var x0 := vrect.position.x
	var x1 := vrect.end.x - 1
	var y0 := vrect.position.y
	var y1 := vrect.end.y - 1
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if x != x0 and x != x1 and y != y0 and y != y1:
				continue
			var out := Vector2i(0, 0)
			if y == y0:
				out = Vector2i(0, -1)
			elif y == y1:
				out = Vector2i(0, 1)
			elif x == x0:
				out = Vector2i(-1, 0)
			else:
				out = Vector2i(1, 0)
			var corner: bool = (x == x0 or x == x1) and (y == y0 or y == y1)
			var ox: int = x + out.x
			var oy: int = y + out.y
			var open: bool = ox >= 0 and oy >= 0 and ox < MW and oy < MH and map[oy * MW + ox] == 1
			if open and not corner:
				gates.append(Vector2i(x, y))
			else:
				map[y * MW + x] = 0
				fence.append(Vector2i(x, y))
				fence_set[Vector2i(x, y)] = true
	var c := rooms[0].get_center()
	village_c = Vector2(c.x + 0.5, c.y + 0.5)
	ppos = village_c + Vector2(0.0, 3.0)
	var far := 0.0
	boss_c = village_c
	for r in rooms:
		var rc := Vector2(r.get_center().x + 0.5, r.get_center().y + 0.5)
		if rc.distance_to(village_c) > far:
			far = rc.distance_to(village_c)
			boss_c = rc
	terr.build(rng, big, OUT_FLOORS.has(floor_no))

## 弾が飛べる所（歩ける所と、水や溶岩の上）
func flyable(x: float, y: float) -> bool:
	return walkable(x, y) or terr.open_at(x, y)

func in_vr(p: Vector2) -> bool:
	return Rect2(vrect).grow(0.4).has_point(p)

func _make_tileset() -> TileSet:
	# 高解像度（256x128）で描いてから 1/4 に縮小表示する：ブロック状のギザギザが出ない
	var TWp := 256
	var THp := 128
	var img := Image.create(TWp * 2, THp, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var nz := FastNoiseLite.new()
	nz.seed = 7
	nz.frequency = 0.05
	nz.fractal_octaves = 3
	for t in 2:
		var base: Color = pal["fl"] if t == 0 else pal["wl"]
		for y in THp:
			for x in TWp:
				var dx: float = absf(float(x) + 0.5 - 128.0) / 128.0
				var dy: float = absf(float(y) + 0.5 - 64.0) / 64.0
				var d: float = dx + dy
				if d > 1.04:
					continue
				var n: float = nz.get_noise_2d(float(x + t * 300), float(y)) * 0.09
				var fine: float = float((x * 73 + y * 151) % 11) / 11.0 * 0.02
				var c := Color(base.r + n + fine, base.g + n + fine, base.b + n + fine, 1.0)
				var ed: float = (1.0 - d) * 64.0
				if ed < 5.0:
					c = c.darkened(clampf((5.0 - ed) / 5.0, 0.0, 1.0) * 0.28)
				elif ed < 9.0 and (float(x) < 128.0):
					c = c.lightened(0.05)
				c.a = clampf((1.04 - d) * 40.0, 0.0, 1.0)
				img.set_pixel(t * TWp + x, y, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = Vector2i(TWp, THp)
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(TWp, THp)
	src.create_tile(Vector2i(0, 0))
	src.create_tile(Vector2i(1, 0))
	ts.add_source(src, 0)
	return ts

func map_full() -> bool:
	return mode == "" and maps.has("%d:%d" % [diff, floor_no])

## 地図の縮尺（1マスの大きさ）。地図の下のゲージ・地図の上のホイールで変える
const MMZ0 := 0.6
const MMZ1 := 6.0
func mm_zoom(k: float) -> void:
	gs["mmz"] = clampf(float(gs.get("mmz", 2.4)) * k, MMZ0, MMZ1)
	keep_t = 0.8

func mm_gauge() -> Rect2:
	var r := minimap.get_global_rect()
	return Rect2(r.position.x + 34.0, r.end.y - 24.0, r.size.x - 68.0, 18.0)

var mm_drag := false
## 地図の上の操作。使ったら true
func mm_press(p: Vector2) -> bool:
	if minimap == null or not minimap.visible or not minimap.get_global_rect().has_point(p):
		return false
	var g := mm_gauge()
	if p.y > g.position.y - 8.0:
		if p.x < g.position.x:
			mm_zoom(0.8)
		elif p.x > g.end.x:
			mm_zoom(1.25)
		else:
			mm_drag = true
			mm_slide(p)
	return true

func mm_slide(p: Vector2) -> void:
	var g := mm_gauge()
	gs["mmz"] = MMZ0 * pow(MMZ1 / MMZ0, clampf((p.x - g.position.x) / g.size.x, 0.0, 1.0))
	keep_t = 0.8

## 視点の距離・向き・地図の縮尺を覚えておく（階を移っても、次に始めても同じ）
var keep_t := -1.0
const ZM0 := 0.6
const ZM1 := 2.6
func view_zoom(k: float) -> void:
	if tp_on():
		v25.t3.zoom(k)
	else:
		zoom_to = clampf(zoom_to / k, ZM0, ZM1)
	keep_t = 0.8

func _view_keep(dt: float) -> void:
	if keep_t > 0.0:
		keep_t -= dt
		if keep_t <= 0.0:
			gs["zoom"] = zoom_to
			if v25 != null:
				gs["cy"] = v25.cyaw
				gs["cp"] = v25.cpitch
				if v25.t3 != null:
					gs["tpd"] = v25.t3.dist
			_gs_save()

func _view_load() -> void:
	if float(gs["zoom"]) > 0.0:
		zoom_to = clampf(float(gs["zoom"]), ZM0, ZM1)
	if v25 != null:
		v25.cyaw = float(gs.get("cy", 0.0))
		v25.cpitch = clampf(float(gs.get("cp", 52.0)), 28.0, 80.0)
		if v25.t3 != null:
			v25.t3.dist = clampf(float(gs.get("tpd", 5.4)), 0.9, 11.0)

# ---------- 悪魔の馬車：村から主の近くまで運んでくれる ----------
var coach_t := -1.0
func _coach_go() -> void:
	if coach_t < 0.0 and not is_guest():
		coach_t = 0.0
		moving = false
		hold_l = false
		coach_show = HellRide.Show.new(HellRide, self)

func coach_to() -> String:
	return "%s の領域" % boss["name"] if not boss.is_empty() and boss["alive"] else "次の地への階段"

func _coach_tick(dt: float) -> void:
	if coach_t < 0.0:
		return
	var t0 := coach_t
	coach_t += dt
	php = maxf(php, 1.0)
	p_inv = maxf(p_inv, 0.6)
	coach_show.tick(dt)
	if v25 != null and vis25_was < 0 and coach_t > 0.4:
		vis25_was = v25.sub.render_target_update_mode       # 見えないあいだ、元の世界は描かない
		v25.sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if t0 < HellRide.ARRIVE and coach_t >= HellRide.ARRIVE:
		_coach_arrive()
	if coach_t > HellRide.DUR - 0.8:
		_coach_wake()
	if coach_t > HellRide.DUR:
		coach_t = -1.0
		coach_show.done()
		coach_show = null
		talk.sys("悪魔の馬車は、%sに着いた…" % coach_to(), "danger")

var vis25_was := -1
func _coach_wake() -> void:
	if v25 != null and vis25_was >= 0:
		v25.sub.render_target_update_mode = vis25_was
	vis25_was = -1

func _coach_arrive() -> void:
	var d := (village_c - boss_c).normalized()
	ppos = _safe_pos(boss_c + d * 13.0)
	ptarget = ppos
	moving = false
	if cam:
		cam.position = iso(ppos)
		cam.reset_smoothing()

## 場面を飛ばす
func _coach_skip() -> void:
	if coach_t < 0.7 or coach_t > HellRide.DUR - 0.9:
		return
	if coach_t < HellRide.ARRIVE:
		_coach_arrive()
		coach_show._shot(2)
	coach_t = HellRide.DUR - 0.9
	coach_show.t = coach_t

func _build_minimap_tex() -> void:
	var img := Image.create(MW, MH, false, Image.FORMAT_RGBA8)
	var full := map_full()
	for y in MH:
		for x in MW:
			if expl.size() == MW * MH and expl[y * MW + x] == 0 and not full and map_ex[y * MW + x] == 0:
				continue
			if terr.any and terr.tt[y * MW + x] in [1, 2, 3, 4]:
				img.set_pixel(x, y, [Color(0.45, 0.42, 0.38, 0.8), Color(0.25, 0.5, 0.8, 0.8), Color(1.0, 0.4, 0.1, 0.85), Color(0.05, 0.03, 0.07, 0.9)][terr.tt[y * MW + x] - 1])
				continue
			if map[y * MW + x] != 1:
				continue
			var edge := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx >= MW or ny >= MH or map[ny * MW + nx] != 1:
					edge = true
					break
			var mc := Color(0.95, 0.85, 0.6, 0.9) if edge else Color(0.7, 0.6, 0.42, 0.28)
			if terr.any and mode == "" and (terr.hc[y * MW + x] > 0.15 or terr.tt[y * MW + x] == 6):
				# 高い所は明るい色、坂・石段は緑
				var hh: float = terr.hc[y * MW + x]
				var ramp := false
				for d2 in [1, -1, MW, -MW]:
					var nj: int = y * MW + x + int(d2)
					if map[nj] == 1 and absf(terr.hc[nj] - hh) > 0.06:
						ramp = true
				mc = Color(0.45, 0.85, 0.45, 0.85) if ramp else Color(1.0, 0.93, 0.70, 0.35 + 0.2 * hh)
			img.set_pixel(x, y, mc)
	mm_tex = ImageTexture.create_from_image(img)

const OUT_FLOORS := [1, 2, 4, 7, 8, 10, 11, 13, 16]

## ブラウザ版の地形タイル（床13種＋壁6種 or 木8種）をそのまま焼き出したアトラス
func _tile_atlas() -> Texture2D:
	var path := "res://assets/tiles/f%d.png" % (3 if mode == "cave" else floor_no)
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	if t == null:
		var im := Image.load_from_file(path)
		if im != null:
			t = ImageTexture.create_from_image(im)
	return t

func _build_floor() -> void:
	map_serial += 1
	_build_minimap_tex()
	if floor_layer:
		floor_layer.queue_free()
	if wall_layer:
		wall_layer.queue_free()
		wall_layer = null
	var atlas := _tile_atlas()
	if atlas == null:
		_build_floor_plain()
		return
	var out: bool = OUT_FLOORS.has(floor_no) and mode != "cave"
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = Vector2i(64, 32)
	var fsrc := TileSetAtlasSource.new()
	fsrc.texture = atlas
	fsrc.texture_region_size = Vector2i(66, 34)
	for i in 13:
		fsrc.create_tile(Vector2i(i, 0))
	ts.add_source(fsrc, 0)
	var nw := 8 if out else 6
	var wsrc := TileSetAtlasSource.new()
	wsrc.texture = atlas
	wsrc.margins = Vector2i(0, 34)
	wsrc.texture_region_size = Vector2i(96, 136) if out else Vector2i(66, 82)
	for i in nw:
		wsrc.create_tile(Vector2i(i, 0))
		wsrc.get_tile_data(Vector2i(i, 0), 0).texture_origin = Vector2i(0, 56) if out else Vector2i(0, 22)
	ts.add_source(wsrc, 1)
	floor_layer = TileMapLayer.new()
	floor_layer.tile_set = ts
	floor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(floor_layer)
	wall_layer = TileMapLayer.new()
	wall_layer.tile_set = ts
	wall_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(wall_layer)
	# 歩ける場所からの距離（外の地形で木の密度を決める）
	var dist := PackedByteArray()
	dist.resize(MW * MH)
	for i in MW * MH:
		dist[i] = 0 if map[i] == 1 else 99
	for pass_ in 4:
		var nd := dist.duplicate()
		for y in range(1, MH - 1):
			for x in range(1, MW - 1):
				var i := y * MW + x
				if dist[i] != 99:
					continue
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						if dist[i + dy * MW + dx] == pass_:
							nd[i] = pass_ + 1
		dist = nd
	torches.clear()
	fcell.clear()
	wcell.clear()
	expl.resize(MW * MH)
	expl.fill(0)
	map_ex.resize(MW * MH)
	map_ex.fill(0)
	last_cell = -1
	var tr := RandomNumberGenerator.new()
	tr.seed = 777 + floor_no * 31 + (5 if mode != "" else 0)
	for y in MH:
		for x in MW:
			var tn := tr.randf()
			var dq := tr.randf()
			var d := dist[y * MW + x]
			if d == 0:
				var v := int(tn * 8.0)
				if dq < 0.08:
					v = 8 + int(tn * 37.0) % 2
				elif dq < 0.15:
					v = 10 + int(tn * 37.0) % 2
				elif tn > 0.965:
					v = 12
				fcell[y * MW + x] = Vector2i(v, 0)
			elif out:
				if d <= 4:
					fcell[y * MW + x] = Vector2i(int(tn * 8.0), 0)
					if d <= 2 or dq < 0.8:
						wcell[y * MW + x] = Vector2i(posmod(x * 7 + y * 13 + int(tn * 997.0), 8), 0)
			elif d == 1:
				var kind := int(tn * 997.0) % 7
				var wv := posmod(x * 7 + y * 13, 4)
				if kind == 0:
					wv = 4
				elif kind == 1:
					wv = 5
				wcell[y * MW + x] = Vector2i(wv, 0)
				if dq > 0.92 and not terr.see(y * MW + x) and ((x + 1 < MW and map[y * MW + x + 1] == 1) or (y + 1 < MH and map[(y + 1) * MW + x] == 1)):
					torches.append(Vector2(x + 0.5, y + 0.5))
	_reveal()

## 視界：ブラウザ版と同じく、見た場所だけが描かれる（未探索は闇）
func _reveal() -> void:
	if floor_layer == null or wall_layer == null or expl.size() != MW * MH:
		return
	var ci := int(floor(ppos.y)) * MW + int(floor(ppos.x))
	if ci == last_cell:
		return
	last_cell = ci
	var newly: Array = []
	for k in 150:
		var a := float(k) / 150.0 * TAU
		var dx := cos(a) * 0.4
		var dy := sin(a) * 0.4
		var x := ppos.x
		var y := ppos.y
		for r in 30:
			var ix := int(floor(x))
			var iy := int(floor(y))
			if ix < 0 or iy < 0 or ix >= MW or iy >= MH:
				break
			var idx := iy * MW + ix
			if expl[idx] == 0:
				expl[idx] = 1
				newly.append(idx)
			if map[idx] == 0 and not terr.see(idx):
				break
			x += dx
			y += dy
	# 見えた床の周り（壁・木）も見える
	var more: Array = []
	for idx in newly:
		if map[idx] != 1 and not terr.see(idx):
			continue
		var cx: int = idx % MW
		var cy: int = idx / MW
		for oy in range(-2, 3):
			for ox in range(-2, 3):
				var nx := cx + ox
				var ny := cy + oy
				if nx < 0 or ny < 0 or nx >= MW or ny >= MH:
					continue
				var ni := ny * MW + nx
				if expl[ni] == 0 and map[ni] == 0:
					expl[ni] = 1
					more.append(ni)
	if not (newly.is_empty() and more.is_empty()):
		mm_dirty = true
	for idx in newly + more:
		var c := Vector2i(idx % MW, idx / MW)
		if fcell.has(idx):
			floor_layer.set_cell(c, 0, fcell[idx])
		if wcell.has(idx):
			wall_layer.set_cell(c, 1, wcell[idx])

func _build_floor_plain() -> void:
	floor_layer = TileMapLayer.new()
	floor_layer.tile_set = _make_tileset()
	floor_layer.scale = Vector2(0.25, 0.25)
	floor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(floor_layer)
	for y in MH:
		for x in MW:
			if map[y * MW + x] == 1:
				floor_layer.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
			else:
				var near := false
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx >= 0 and ny >= 0 and nx < MW and ny < MH and map[ny * MW + nx] == 1:
						near = true
						break
				if near:
					floor_layer.set_cell(Vector2i(x, y), 0, Vector2i(1, 0))

# ---------- 敵 ----------
func _enemy_texture() -> Texture2D:
	# 24x36 の見た目を 4 倍の解像度で、輪郭をなめらかに描く（縮小時もシャープ）
	var K := 4
	var img := Image.create(24 * K, 36 * K, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var body := Color(0.58, 0.17, 0.13)
	var dark := Color(0.16, 0.04, 0.04)
	for py in 36 * K:
		for px in 24 * K:
			var x: float = (float(px) + 0.5) / float(K)
			var y: float = (float(py) + 0.5) / float(K)
			var sdf := 99.0
			# 胴（楕円）
			var ex: float = (x - 12.0) / 6.8
			var ey: float = (y - 17.0) / 11.0
			sdf = minf(sdf, (sqrt(ex * ex + ey * ey) - 1.0) * 6.8)
			# 頭
			sdf = minf(sdf, Vector2(x, y).distance_to(Vector2(12.0, 7.0)) - 5.2)
			# 脚
			for lx in [8.6, 15.4]:
				var q: float = clampf((y - 26.0) / 9.0, 0.0, 1.0)
				sdf = minf(sdf, Vector2(x, y).distance_to(Vector2(lx, 26.0 + q * 9.0)) - 2.1)
			if sdf > 0.35:
				continue
			var a: float = clampf(0.5 - sdf * float(K) * 0.5, 0.0, 1.0)
			var sh: float = clampf(x / 40.0 + y / 90.0 + (x - 12.0) * 0.012, 0.0, 1.0)
			var c: Color = body.lerp(dark, sh)
			if sdf > -1.2:
				c = c.lightened(clampf((sdf + 1.2) / 1.2, 0.0, 1.0) * 0.18 * (1.0 if x < 12.0 else 0.4))
			c.a = a
			img.set_pixel(px, py, c)
	for ex2 in [9.7, 14.3]:
		for py in range(int(5.0 * K), int(9.0 * K)):
			for px in range(int((ex2 - 2.0) * K), int((ex2 + 2.0) * K)):
				var d: float = Vector2((float(px) + 0.5) / float(K), (float(py) + 0.5) / float(K)).distance_to(Vector2(ex2, 6.7))
				if d < 1.9:
					var old := img.get_pixel(px, py)
					var g: float = clampf(1.0 - d / 1.9, 0.0, 1.0)
					var glow := Color(1.0, 0.78, 0.25)
					var core: float = 1.0 if d < 0.8 else g * 0.5
					var nc := old.lerp(glow, core)
					nc.a = maxf(old.a, 0.0)
					img.set_pixel(px, py, nc)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_enemies() -> void:
	if mmi:
		mmi.queue_free()
	e_count = int(1000.0 * (float(gs["mnum"]) if net == null or net.rid == "" else 1.0)) if not testing else maxi(BASE_ENEMIES * mult, 260)
	if mode == "cow":
		e_count = 420
	elif mode == "ghost":
		e_count = 240
	elif mode == "cave":
		e_count = 90
	e_el.resize(e_count + 64)
	e_el.fill(0)
	e_type.resize(e_count + 64)
	e_face.resize(e_count + 64)
	e_mv.resize(e_count + 64)
	e_mv.fill(0)
	e_spd.resize(e_count + 64)
	e_ph.resize(e_count + 64)
	e_max.resize(e_count + 64)
	e_cd.resize(e_count + 64)
	e_stun.resize(e_count + 64)
	e_stun.fill(0.0)
	e_curse.resize(e_count + 64)
	e_curse.fill(0.0)
	fields.clear()
	allies.clear()
	chs.reset()
	hill.reset()
	f5.reset()
	g5.stop()
	corpses.clear()
	e_rng.resize(e_count + 64)
	e_dmg.resize(e_count + 64)
	e_acd.resize(e_count + 64)
	eprojs.clear()
	if mode == "cow":
		mon_types = ["cow"]
	elif mode == "ghost":
		mon_types = MonData.GHOST
	else:
		mon_types = f5.pick(MonData.FAM[floor_no - 1], floor_no, rng)
	e_pos.resize(e_count + 64)
	e_hp.resize(e_count + 64)
	e_alive.resize(e_count + 64)
	e_slow.resize(e_count + 64)
	e_slow.fill(0.0)
	g_next.resize(e_count + 64)
	g_head.resize(g_w * g_w)
	e_mod.resize(e_count + 64)
	e_mod.fill(0)
	e_vi.resize(e_count + 64)
	e_vi.fill(0)
	e_odd.resize(e_count + 64)
	e_odd.fill(0)
	e_tr.resize(e_count + 64)
	e_tr.fill(null)
	e_aik.resize(e_count + 64)
	e_aik.fill(0)
	e_st.clear()
	curses.clear()
	p_freeze = 0.0
	p_amp = 0.0
	p_pull = {}
	p_slow = 0.0
	e_name.clear()
	ev_queue.clear()
	evc.reset()
	blackout_t = 0.0
	var placed := 0
	var tries := 0
	# ブラウザ版と同じ「群れ」：同じ種類が3〜7体ずつ固まり、2割の群れに精鋭(俊足/頑強/吸血/爆裂)が1体つく
	while placed < e_count and tries < e_count * 12:
		tries += 1
		var cx := rng.randf_range(2, MW - 2)
		var cy := rng.randf_range(2, MH - 2)
		if not walkable(cx, cy):
			continue
		if Rect2(vrect).grow(7.0).has_point(Vector2(cx, cy)):
			continue
		if mode != "" and Vector2(cx, cy).distance_to(ppos) < (7.0 if mode == "cave" else 12.0):
			continue
		var ti: int = rng.randi() % mon_types.size()
		var cnt := rng.randi_range(4, 9) + (3 if floor_no > 3 else 0)
		var champ_mod := (1 + rng.randi() % 4) if rng.randf() < 0.2 else 0
		var pack_vi := -1
		for q in cnt + (1 if champ_mod > 0 else 0):
			if placed >= e_count:
				break
			var is_ch: bool = champ_mod > 0 and q == cnt
			var x := cx if is_ch else cx + rng.randf_range(-1.8, 1.8)
			var y := cy if is_ch else cy + rng.randf_range(-1.8, 1.8)
			if not walkable(x, y):
				x = cx
				y = cy
			var mt: Dictionary = MonData.MT[mon_types[ti]]
			var ml := area_lvl + (1 if is_ch else 0)
			e_pos[placed] = Vector2(x, y)
			e_type[placed] = ti
			e_face[placed] = rng.randf() * TAU
			e_ph[placed] = rng.randf() * 6.0
			e_spd[placed] = float(mt["spd"]) * 1.2 * (1.35 if (is_ch and champ_mod == 1) else 1.0)
			e_rng[placed] = float(mt["rng"])
			e_acd[placed] = float(mt["cd"])
			e_cd[placed] = rng.randf_range(0.2, 1.0)
			# makeMon の式：通常の敵はダメージ 0.65 倍、精鋭は等倍×1.3
			e_dmg[placed] = (float(mt["dmg"][0]) + float(mt["dmg"][1])) * 0.5 * (1.3 if is_ch else 0.65) * (1.0 + 0.07 * float(ml - 1)) * Areas.DDMG[diff] * (2.2 if mode == "ghost" else 1.0)
			e_hp[placed] = float(mt["hp"]) * (1.0 + 0.16 * float(ml - 1)) * Areas.DHP[diff] * ehp_k(ml)
			if mode == "cow":
				e_hp[placed] *= 1.2
			elif mode == "ghost":
				e_hp[placed] *= 3.0
			if is_ch:
				e_el[placed] = 1
				e_mod[placed] = champ_mod
				e_hp[placed] *= 4.0 if champ_mod == 2 else 2.5
			var tname: String = mon_types[ti]
			var tx: Dictionary = MonTr.X.get(tname, {})
			# 装備ちがい（applyVar）：群れは同じ装備になりやすい。精鋭は上位の装備
			if int(tx.get("novar", 0)) == 0 and (mode == "" or mode == "cave"):
				var vi := _roll_vi(ml)
				if is_ch:
					vi = maxi(vi, 6 + rng.randi() % 4)
				elif pack_vi < 0:
					pack_vi = vi
				elif rng.randf() < 0.65:
					vi = pack_vi
				var vs: Array = MonTr.VS[vi]
				e_vi[placed] = vi
				e_hp[placed] *= float(vs[0])
				e_dmg[placed] *= float(vs[1])
				e_spd[placed] *= float(vs[2])
			# 特性（applyTraits）：種類ごとの決まった特性、または精鋭・まれに「特異な」敵
			var tr = tx.get("tr", null)
			if tr != null:
				tr = tr.duplicate(true)
			elif (mode == "" or mode == "cave") and (is_ch or rng.randf() < minf(0.15, 0.04 + float(floor_no) * 0.008)):
				var tk: String = ["fire", "cold", "light", "phys", "counter", "thorn", "reflect", "leech", "magic"][rng.randi() % 9]
				if tk in ["fire", "cold", "light", "phys", "magic"]:
					tr = {"imm": [tk]}
				else:
					tr = {tk: 0.4 if tk == "counter" else (0.3 if tk == "thorn" else (0.25 if tk == "reflect" else 1.0))}
				if not is_ch:
					e_odd[placed] = 1
			if tr != null and tr.has("barrier"):
				tr["_bar"] = e_hp[placed] * float(tr["barrier"])
			e_tr[placed] = tr
			e_aik[placed] = int(AIK.get(String(tx.get("ai", "")), 10 if tname == "keeper" else 0))
			e_max[placed] = e_hp[placed]
			e_alive[placed] = 1
			placed += 1
	e_count = placed
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(36, 28) if mode == "cow" else Vector2(24, 36)
	mm.mesh = q
	mm.instance_count = e_count
	mm.visible_instance_count = e_count
	buf.resize(e_count * 12)
	var ec: Color = pal["en"]
	for i in e_count:
		var v := rng.randf_range(0.75, 1.1)
		buf[i * 12 + 0] = 1.0
		buf[i * 12 + 5] = -1.0  # QuadMeshは上下逆に出るので反転
		buf[i * 12 + 8] = minf(1.0, ec.r * v)
		buf[i * 12 + 9] = minf(1.0, ec.g * v)
		buf[i * 12 + 10] = minf(1.0, ec.b * v)
		buf[i * 12 + 11] = 1.0
		if e_el[i] == 1:
			buf[i * 12 + 0] = 1.5
			buf[i * 12 + 5] = -1.5
			buf[i * 12 + 8] = 1.0
			buf[i * 12 + 9] = 0.82
			buf[i * 12 + 10] = 0.35
	mmi = MultiMeshInstance2D.new()
	mmi.multimesh = mm
	mmi.texture = _cow_texture() if mode == "cow" else _enemy_texture()
	mmi.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mmi.z_index = 1
	add_child(mmi)
	mmi.visible = false  # 敵はブラウザ版と同じ絵を draw_actors で描く
	_rebuild_grid()

func _roll_vi(ml: int) -> int:
	var tot := 0.0
	for k in 10:
		if int(MonTr.VS[k][3]) <= ml + 3:
			tot += float(MonTr.VW[k])
	var r := rng.randf() * tot
	for k in 10:
		if int(MonTr.VS[k][3]) <= ml + 3:
			r -= float(MonTr.VW[k])
			if r <= 0.0:
				return k
	return 0

## 敵を1体その場に出す（分裂・眷属召喚）。空きが無ければ倒れた敵の枠を使う。出せなければ -1
## 敵のしぶとさ：深い階ほど主人公の技が伸びるので、体力の倍率も上げる（攻撃力・防御力は変えない）。
## 主はもともと長く戦えるので、上げ幅はひかえめ。設定の「敵の体力」もここで掛ける
var ehp_now := 1.0      # いまいる敵に掛かっている、設定の倍率
func ehp_k(lv: int, is_boss: bool = false) -> float:
	ehp_now = 1.0 if is_guest() else float(gs["ehp"])
	var k := minf(2.4, 1.5 + 0.05 * float(lv - 1))
	return (1.0 + (k - 1.0) * 0.5 if is_boss else k) * ehp_now

## 設定の「敵の体力」を変えたら、いまいる敵にもすぐ効かせる
func _ehp_live() -> void:
	if is_guest() or is_equal_approx(ehp_now, float(gs["ehp"])):
		return
	var r := float(gs["ehp"]) / maxf(0.01, ehp_now)
	ehp_now = float(gs["ehp"])
	for i in e_count:
		e_hp[i] *= r
		e_max[i] *= r
	if not boss.is_empty():
		boss["hp"] = float(boss["hp"]) * r
		boss["max"] = float(boss["max"]) * r

func spawn_enemy(tname: String, at: Vector2, hp_m: float, tr = null, src: int = -1, force: int = -1) -> int:
	var idx := -1
	if is_guest() and not net.allow:
		return -1      # 参加者の世界では、敵を出すのはホストだけ
	if force >= 0:
		if force >= e_alive.size():
			return -1
		for z in range(e_count, force):
			e_alive[z] = 0
		idx = force
		e_count = maxi(e_count, force + 1)
	elif e_count < e_alive.size():
		idx = e_count
		e_count += 1
	else:
		for k in e_count:
			if e_alive[k] == 0 and k != src and not e_name.has(k):
				idx = k
				break
	if idx < 0 or not MonData.MT.has(tname):
		return -1
	if not mon_types.has(tname):
		mon_types = mon_types.duplicate()
		mon_types.append(tname)
	var mt: Dictionary = MonData.MT[tname]
	if not walkable(at.x, at.y):
		at = e_pos[src] if src >= 0 else ppos
	e_pos[idx] = at
	e_type[idx] = mon_types.find(tname)
	e_face[idx] = rng.randf() * TAU
	e_ph[idx] = rng.randf() * 6.0
	e_spd[idx] = float(mt["spd"]) * 1.2
	e_rng[idx] = float(mt["rng"])
	e_acd[idx] = float(mt["cd"])
	e_cd[idx] = rng.randf_range(0.4, 1.0)
	e_dmg[idx] = (float(mt["dmg"][0]) + float(mt["dmg"][1])) * 0.5 * 0.65 * (1.0 + 0.07 * float(area_lvl - 1)) * Areas.DDMG[diff]
	e_hp[idx] = float(mt["hp"]) * (1.0 + 0.16 * float(area_lvl - 1)) * Areas.DHP[diff] * hp_m * ehp_k(area_lvl)
	e_max[idx] = e_hp[idx]
	e_el[idx] = 0
	e_mod[idx] = 0
	e_vi[idx] = 0
	e_odd[idx] = 0
	e_tr[idx] = tr
	e_aik[idx] = int(AIK.get(String(MonTr.X.get(tname, {}).get("ai", "")), 10 if tname == "keeper" else 0))
	e_st.erase(idx)
	f5.gone(idx)
	tac.born(idx)
	e_stun[idx] = 0.3
	e_slow[idx] = 0.0
	e_curse[idx] = 0.0
	e_mv[idx] = 0
	e_alive[idx] = 1
	e_name.erase(idx)
	if net != null and net.live_on:
		net.on_spawn(idx)
	sparks(at, Color(0.75, 0.47, 1.0), 10, 4.0)
	return idx

## 呪い（呪術師）：足元に印が出て、約1秒後にその場にいると掛かる
func spawn_curse(at: Vector2, kind: String, r: float = 1.55) -> void:
	curses.append({"p": at, "kind": kind, "t": 1.05, "r": r})
	add_ring(at, r, 1.05, Color(0.75, 0.35, 1.0) if kind == "bind" else (Color(0.56, 0.84, 1.0) if kind == "slow" else Color(1.0, 0.48, 0.54)))
	sfx("cast")

func _update_curses(dt: float) -> void:
	var ci := curses.size() - 1
	while ci >= 0:
		var c: Dictionary = curses[ci]
		c["t"] = float(c["t"]) - dt
		if float(c["t"]) <= 0.0:
			curses.remove_at(ci)
			sparks(c["p"], Color(0.75, 0.35, 1.0), 14, 4.5)
			if not _in_village() and ppos.distance_to(c["p"]) <= float(c.get("r", 1.55)):
				var kind: String = c["kind"]
				if kind == "bind":
					if p_cimm > 0.0 or p_freeze > 0.0:
						ftext(ppos, "抵抗", Color(0.79, 0.66, 1.0), 13)
					else:
						var res := (eff_res("fire") + eff_res("cold") + eff_res("light")) / 3.0
						p_freeze = maxf(0.8, 2.1 * (1.0 - clampf(res, 0.0, 60.0) / 100.0))
						moving = false
						msg_text = "呪縛！ 身体が動かない"
						msg_t = 2.5
				elif kind == "slow":
					p_slow = maxf(p_slow, 4.5)
					msg_text = "鈍足の呪い"
					msg_t = 2.5
				else:
					p_amp = maxf(p_amp, 6.0)
					msg_text = "弱体の呪い — 被ダメージ増加"
					msg_t = 2.5
		ci -= 1

func _e_walk(i: int, to: Vector2, sp: float, sdt: float) -> bool:
	var p := e_pos[i]
	var d := to - p
	var l := d.length()
	if l < 0.05:
		return false
	var st := minf(l, sp * sdt)
	var nx := p.x + d.x / l * st
	var ny := p.y + d.y / l * st
	var moved := false
	if walkable(nx, p.y) and not in_vr(Vector2(nx, p.y)):
		p.x = nx
		moved = true
	if walkable(p.x, ny) and not in_vr(Vector2(p.x, ny)):
		p.y = ny
		moved = true
	e_pos[i] = p
	e_mv[i] = 1
	return moved

## 主人公が見ている向き（完全3Dはカメラの向き）
func look_dir() -> Vector2:
	if tp_on() and (net == null or not net.hosting() or net.rem_uid == ""):
		return v25.t3.fwd()
	return Vector2(last_dir).normalized() if Vector2(last_dir).length() > 0.01 else Vector2(1, 0)

## 敵の特別な動き（ブラウザ版 AI）：自爆・突進・飛び回る・瞬間移動。true なら通常の行動をしない
func _enemy_ai(i: int, kind: int, sdt: float, pd: float, tm = null) -> bool:
	if not e_st.has(i):
		e_st[i] = {}
	var st: Dictionary = e_st[i]
	var p := e_pos[i]
	var tp: Vector2 = ppos if tm == null else tm["p"]      # 狙っている相手
	var d := p.distance_to(tp)
	var tn0: String = mon_types[e_type[i]]
	if tn0 == "wraith":
		_dark_tick(st, ["dread"], sdt, pd)
	elif tn0 == "faceless":
		_dark_tick(st, ["blackout"], sdt, pd)
	if kind >= 11:
		return f5.ai(i, kind, st, sdt, d, tp, tm)
	if kind == 10:
		# 時の番人：近くで倒れて5秒以内の死体を巻き戻して甦らせる
		st["rwt"] = float(st.get("rwt", 0.0)) - sdt
		if float(st["rwt"]) > 0.0:
			return false
		st["rwt"] = 0.35
		for ci in corpses.size():
			var c: Dictionary = corpses[ci]
			if c.get("raised", false) or float(c["t"]) < 15.0 or p.distance_to(c["p"]) > 11.0:
				continue
			var ct: String = mon_types[int(c["type"])]
			if ct == "keeper":
				continue
			var ni := spawn_enemy(ct, c["p"], 0.7)
			if ni >= 0:
				e_name[ni] = "巻き戻りし" + String(MonData.MT[ct]["n"])
				corpses.remove_at(ci)
				add_ring(e_pos[ni], 1.6, 0.7, Color(0.62, 0.88, 1.0))
				add_ring(p, 1.0, 0.5, Color(0.78, 0.63, 0.31))
				sfx("cast")
				msg_text = "時が…巻き戻る"
				msg_t = 1.5
				st["rwt"] = 1.2
			break
		return false
	if kind == 9:
		# 宝担ぎの小鬼：自分から逃げ続ける（近いほど速い）
		var away := (p - ppos).normalized()
		var fsp := 5.6 if pd < 9.0 else 1.2
		if not _e_walk(i, p + away * 2.0, fsp, sdt):
			_e_walk(i, p + Vector2(-away.y, away.x) * 2.0, fsp, sdt)
		e_face[i] = away.angle()
		return true
	if kind == 4:
		if float(st.get("fuse", 0.0)) > 0.0:
			st["fuse"] = float(st["fuse"]) - sdt
			e_face[i] = (tp - p).angle()
			_e_walk(i, tp, e_spd[i] * 1.45, sdt)
			if float(st["fuse"]) <= 0.0 or d < 0.8:
				st["fuse"] = 0.0
				hurt(i, e_hp[i] / maxf(dmg_mult, 0.01) + 1.0)
			return true
		if d < 2.9:
			st["fuse"] = 0.8
			sfx("miss")
			add_ring(p, 1.2, 0.3, Color(1.0, 0.78, 0.24))
			return true
		return false
	if kind == 1:
		var cs: String = st.get("cs", "")
		if cs == "w":
			st["cw"] = float(st["cw"]) - sdt
			e_face[i] = Vector2(st["dir"]).angle()
			e_mv[i] = 0
			if float(st["cw"]) <= 0.0:
				st["cs"] = "d"
				st["ct"] = 0.52
			return true
		if cs == "d":
			st["ct"] = float(st["ct"]) - sdt
			var dir: Vector2 = st["dir"]
			var moved := _e_walk(i, p + dir * 3.0, 11.5, sdt)
			if not st.get("hit", false):
				for mh in mact:
					if not mh["dead"] and e_pos[i].distance_to(mh["p"]) < 1.0:
						st["hit"] = true
						_merc_hurt(mh, e_dmg[i] * rng.randf_range(0.7, 1.3) * 1.3)
						break
			if not st.get("hit", false) and e_pos[i].distance_to(ppos) < 1.0 and not _in_village():
				st["hit"] = true
				var ex: Array = MonData.EXT.get(mon_types[e_type[i]], [10.0, 30.0, 1.0])
				var r := mon_roll(float(ex[1]) * (1.0 + float(area_lvl) * 0.06) * 1.3, area_lvl)
				if r == "hit":
					hurt_player(e_dmg[i] * rng.randf_range(0.7, 1.3) * 1.5, "phys")
				else:
					ftext(ppos, "ブロック" if r == "block" else "回避", Color(0.67, 0.67, 0.67), 12)
			if float(st["ct"]) <= 0.0 or not moved:
				st["cs"] = "r"
				st["cr"] = 0.7
			return true
		if cs == "r":
			st["cr"] = float(st["cr"]) - sdt
			e_mv[i] = 0
			if float(st["cr"]) <= 0.0:
				st["cs"] = ""
			return true
		st["cd"] = float(st.get("cd", rng.randf_range(0.1, 1.0))) - sdt
		if float(st["cd"]) <= 0.0 and d > 2.1 and d < 9.0:
			st["cs"] = "w"
			st["cw"] = 0.55
			st["hit"] = false
			st["dir"] = (tp - p).normalized()
			st["cd"] = rng.randf_range(3.2, 5.2)
			e_face[i] = (tp - p).angle()
			sfx("swing")
			return true
		return false
	if kind == 5:
		# 嗤う長身：見られている間は動かない。目を離すと、音もなく一気に詰める
		if d < 2.2 or d > 15.0 or not tac.see(i, p, tp):
			return false
		var lk := look_dir()
		var seen: bool = lk.dot((p - tp).normalized()) > (0.55 if tp_on() else 0.25)
		st["sn"] = float(st.get("sn", 0.0)) + sdt if seen else 0.0
		if seen and float(st["sn"]) < 3.5:
			e_face[i] = (tp - p).angle()
			e_mv[i] = 0
			return true
		if not seen and float(st.get("gk", 0.0)) < t_total and snd != null and d < 9.0:
			st["gk"] = t_total + 4.0
			snd.play("giggle", -4.0 - d, 0.6)
		e_face[i] = (tp - p).angle()
		_e_walk(i, tp, e_spd[i] * (1.25 if seen else 2.3) * (0.4 if e_slow[i] > 0.0 else 1.0), sdt)
		return true
	if kind == 2:
		if not st.has("ph"):
			st["ph"] = rng.randf() * TAU
		e_face[i] = (tp - p).angle()
		if d < 1.35 and e_cd[i] <= 0.0:
			e_cd[i] = e_acd[i] * rng.randf_range(0.9, 1.2)
			e_mv[i] = 2
			if tm != null:
				_merc_hurt(tm, e_dmg[i] * rng.randf_range(0.6, 1.1))
			else:
				_enemy_hit(e_type[i], e_dmg[i])
			return true
		var a := t_total * 2.7 + float(st["ph"])
		var rr := 0.0 if d > 5.0 or e_cd[i] <= 0.0 else 2.2      # 間合いを回り、攻撃できるようになったら急降下
		if d > 2.0 and not tac.see(i, p, tp):
			# 壁や崖の向こうなら、道なりに回り込む
			var fw: Vector2 = nv.way(p)
			if fw != Vector2.ZERO:
				e_face[i] = fw.angle()
				_e_walk(i, p + fw, e_spd[i] * (0.5 if e_slow[i] > 0.0 else 1.0), sdt)
			return true
		_e_walk(i, tp + Vector2.from_angle(a) * rr, e_spd[i] * (0.5 if e_slow[i] > 0.0 else 1.0), sdt)
		return true
	if kind == 3:
		st["bk"] = float(st.get("bk", rng.randf_range(2.0, 4.0))) - sdt
		if float(st["bk"]) <= 0.0 and d > 4.0 and d < 12.0 and not _in_village():
			st["bk"] = rng.randf_range(5.0, 7.5)
			var q := ppos + Vector2.from_angle(last_dir.angle() + PI + rng.randf_range(-0.5, 0.5)) * 1.5
			if tm != null:
				q = tp + (tp - p).normalized().rotated(rng.randf_range(-0.5, 0.5)) * 1.3      # 背後へ回る
			if walkable(q.x, q.y) and not in_vr(q):
				sparks(p, Color(0.78, 0.39, 1.0), 10, 4.0)
				e_pos[i] = q
				sparks(q, Color(1.0, 0.35, 0.63), 10, 4.0)
				add_ring(q, 1.2, 0.35, Color(0.78, 0.31, 1.0))
				e_cd[i] = 0.1
				sfx("cast")
	return false

## 遠距離の敵の攻撃（ブラウザ版 ACT / finishAttack）：種類ごとに違う
func _enemy_shoot(i: int, d: Vector2, l0: float) -> void:
	var tn: String = mon_types[e_type[i]]
	var p := e_pos[i]
	var u := d / maxf(l0, 0.01)
	var dm := e_dmg[i] * rng.randf_range(0.7, 1.3)
	if f5.shoot(i, d, l0, dm):
		return
	if tn == "spider":
		eprojs.append({"p": p, "v": u * 8.0, "life": 2.4, "dmg": dm * 0.7, "t": e_type[i], "el": "phys", "fx": "web"})
	elif tn == "plant":
		for o in [-0.24, 0.0, 0.24]:
			eprojs.append({"p": p, "v": u.rotated(o) * 10.0, "life": 2.4, "dmg": dm * 0.8, "t": e_type[i], "el": "phys", "fx": "arrow"})
	elif tn == "hexer":
		spawn_curse(ppos, ["bind", "bind", "bind", "slow", "amp"][rng.randi() % 5])
	elif tn == "necro":
		# 近くの死体を甦らせる → 無ければ骸骨を呼ぶ → 4体いれば冷気の弾
		var best := -1
		var bd := 9.0
		for ci in corpses.size():
			var c: Dictionary = corpses[ci]
			if c.get("raised", false) or float(c["t"]) > 19.2:
				continue
			var q: float = p.distance_to(c["p"])
			if q < bd:
				bd = q
				best = ci
		var own: Array = e_st.get(i, {}).get("own", [])
		var live: Array = []
		for k in own:
			if e_alive[k] == 1:
				live.append(k)
		if best >= 0:
			var cp: Dictionary = corpses[best]
			var ct: String = mon_types[int(cp["type"])]
			var ni := spawn_enemy(ct, cp["p"], 0.6, null, i)
			if ni >= 0:
				e_name[ni] = "甦りし" + String(MonData.MT[ct]["n"])
				live.append(ni)
				corpses.remove_at(best)
				add_ring(e_pos[ni], 1.5, 0.6, Color(0.67, 0.35, 1.0))
				sfx("cast")
		elif live.size() < 4:
			for k in 2:
				var ni2 := spawn_enemy("skeleton", p + Vector2.from_angle(rng.randf() * TAU) * 1.4, 1.0, null, i)
				if ni2 >= 0:
					e_name[ni2] = "骸骨の従者"
					live.append(ni2)
			add_ring(p, 1.2, 0.6, Color(0.47, 1.0, 0.63))
		else:
			eprojs.append({"p": p, "v": u * 7.0, "life": 2.4, "dmg": dm, "t": e_type[i], "el": "cold"})
		if not e_st.has(i):
			e_st[i] = {}
		e_st[i]["own"] = live
	elif tn == "hooker":
		if l0 < 2.1:
			_enemy_hit(e_type[i], e_dmg[i])
		elif p_pull.is_empty():
			eprojs.append({"p": p, "v": u * 15.0, "life": 1.1, "dmg": dm * 0.5, "t": e_type[i], "el": "phys", "fx": "hook", "own": i})
			sfx("swing")
	elif tn == "mage":
		eprojs.append({"p": p, "v": u * 7.0, "life": 2.4, "dmg": dm, "t": e_type[i], "el": "fire"})
	else:
		eprojs.append({"p": p, "v": u * 10.0, "life": 2.4, "dmg": dm, "t": e_type[i], "el": "phys", "fx": "arrow"})
	sfx("cast")

## 自分の属性耐性（難易度で下がる。上限75）
func eff_res(el: String) -> float:
	var rs: Array = pst.get("res", [0, 0, 0])
	var k := ["fire", "cold", "light"].find(el)
	return clampf((float(rs[k]) if k >= 0 else 0.0) + float(DRESP[diff]), -100.0, 75.0)

## 回復の技の倍率（装備の「回復強化」）
func heal_k() -> float:
	return 1.0 + float(pst.get("healP", 0.0)) / 100.0

## 属性ダメージの倍率（属性強化の技・装備・同じ属性のオーラ）
func el_mul(el: String) -> float:
	var k := 1.0 + 0.07 * float(sk_level("elem")) + float(pst.get({"fire": "fireP", "cold": "coldP", "light": "lightP"}.get(el, "_"), 0.0)) / 100.0
	if aura != "" and {"aurafire": "fire", "auracold": "cold", "auralight": "light"}.get(aura, "") == el:
		k += 0.12 + 0.025 * float(sk_level(aura))
	return k

## 自分が受けるダメージ（ブラウザ版 hurtPlayer）：属性は耐性で、物理は軽減で減る。マナシールド・棘の反撃も同じ
func hurt_player(a: float, el: String = "phys") -> void:
	if net != null and net.rem_uid != "":
		net.ev_hit(net.rem_uid, -1, a, el)
		return
	if _in_village() or php <= 0.0 or cheat("god") or p_inv > 0.0:
		return
	var d := a * float(gs["dmgin"])
	if el != "phys":
		d *= 1.0 - eff_res(el) / 100.0
	elif float(pst.get("dmgRed", 0.0)) > 0.0:
		d *= 1.0 - minf(60.0, float(pst["dmgRed"])) / 100.0
	d = maxf(1.0, round(d * (1.35 if p_amp > 0.0 else 1.0) * (1.35 if p_slc > 0.0 else 1.0)))
	if float(bufs.get("manashield", 0.0)) > 0.0 and pmp > 0.0:
		var ab := minf(d * 0.7, pmp * 2.0)
		pmp -= ab / 2.0
		d = round(d - ab)
		ftext(ppos + Vector2(0.3, -0.3), "-%d" % int(round(ab)), Color(0.48, 0.69, 1.0), 13)
	if float(pst.get("thorns", 0.0)) > 0.0:
		var nm := -1
		var nd := 2.2
		for q in query(ppos, 2.2):
			var qd: float = e_pos[q].distance_to(ppos)
			if qd < nd:
				nd = qd
				nm = q
		if nm >= 0:
			_mon_take(nm, float(pst["thorns"]), "phys", false, false)
	if d <= 0.0:
		sfx("miss")
		return
	tl_in += d
	php = maxf(0.0, php - d)
	ftext(ppos, "-%d" % int(d), EL_COL.get(el, Color(1.0, 0.35, 0.29)) if el != "phys" else Color(1.0, 0.35, 0.29), 16)
	flash = maxf(flash, 0.06)
	sfx("hurt")
	sparks(ppos, Color(1.0, 0.3, 0.25), 7, 3.0)
	Smith.on_hit(self)

func poison_player(dm: float) -> void:
	p_pois_dps = maxf(p_pois_dps if p_pois_t > 0.0 else 0.0, maxf(1.5, dm * 0.22))
	p_pois_t = 4.5

## 敵が受けるダメージ（ブラウザ版 dealMon）：回避・無効・耐性・障壁を通し、棘・反撃・反射を返す。与えた量を返す
func _mon_take(i: int, d: float, el: String, melee: bool, crit: bool) -> float:
	if e_alive[i] == 0:
		return 0.0
	if float(f5.hide.get(i, 0.0)) > 0.5:
		return 0.0      # 地中にいる敵には当たらない
	var tr = e_tr[i] if i < e_tr.size() else null
	if tr != null and not cheat("one"):
		if tr.has("evade") and rng.randf() < float(tr["evade"]):
			ftext(e_pos[i], "回避", Color(0.6, 0.69, 1.0), 13)
			return 0.0
		if tr.has("imm") and (tr["imm"].has(el) or (el != "phys" and tr["imm"].has("magic"))):
			ftext(e_pos[i], "無効", Color(0.6, 0.63, 0.69), 14)
			sfx("miss")
			return 0.0
	if el != "phys":
		var tx: Dictionary = MonTr.X.get(mon_types[e_type[i]], {})
		var k := ["fire", "cold", "light"].find(el)
		var mres := (float(tx.get("res", [0, 0, 0])[k]) + float(DMRES[diff])) if k >= 0 else 0.0
		d *= (1.0 - clampf(mres - minf(30.0, 2.0 * float(sk_level("elem"))), -100.0, 95.0) / 100.0) * el_mul(el)
	d = maxf(1.0, round(d))
	if tr != null and float(tr.get("_bar", 0.0)) > 0.0:
		var ab := minf(float(tr["_bar"]), d)
		tr["_bar"] = float(tr["_bar"]) - ab
		d -= ab
		ftext(e_pos[i] + Vector2(0, -0.3), "障壁", Color(0.6, 0.82, 1.0), 12)
		if float(tr["_bar"]) <= 0.0:
			ftext(e_pos[i] + Vector2(0, -0.6), "障壁破壊！", Color(1, 1, 1), 14)
		if d <= 0.0:
			return 0.0
	ftext(e_pos[i], ("会心 " if crit else "") + str(int(d)), EL_COL.get(el, Color(1, 1, 1)), 18 if crit else 13)
	if d >= e_max[i] * 0.1:
		e_stun[i] = maxf(e_stun[i], 0.25)
	sfx("hit")
	sparks(e_pos[i], EL_COL.get(el, Color(1, 1, 1)) if el != "phys" else Color(1.0, 0.85, 0.6), 12 if crit else 6, 3.5)
	if melee:
		if float(pst.get("ls", 0.0)) > 0.0:
			php = minf(pmaxhp, php + d * float(pst["ls"]) / 100.0)
		if float(pst.get("ms", 0.0)) > 0.0:
			pmp = minf(pmaxmp, pmp + d * float(pst["ms"]) / 100.0)
	hurt(i, d)
	if tr != null and php > 0.0:
		if melee:
			if tr.has("thorn"):
				hurt_player(d * float(tr["thorn"]), "phys")
				ftext(ppos + Vector2(0, -0.3), "棘！", Color(0.78, 0.82, 0.63), 12)
			if tr.has("counter") and e_alive[i] == 1 and rng.randf() < float(tr["counter"]) and t_total > float(tr.get("_cnt", 0.0)):
				tr["_cnt"] = t_total + 1.1
				if e_pos[i].distance_to(ppos) <= 3.4:
					e_face[i] = (ppos - e_pos[i]).angle()
					hurt_player(e_dmg[i] * rng.randf_range(0.7, 1.3), "phys")
					ftext(ppos + Vector2(0, -0.4), "反撃！", Color(1.0, 0.48, 0.35), 15)
					shake = maxf(shake, 0.12)
		if tr.has("reflect") and t_total > float(tr.get("_rfl", 0.0)):
			tr["_rfl"] = t_total + 0.25
			hurt_player(d * float(tr["reflect"]), el)
			ftext(ppos + Vector2(0, -0.3), "反射！", Color(0.91, 0.94, 1.0), 12)
	return d

## 特性のうち時間で働くもの（traitTick）：治癒・吸魂・灼熱・再生・冷気・魔力焼き・激昂・眷属召喚
func _trait_tick(i: int, tr: Dictionary, sdt: float, dist: float) -> void:
	if _in_village():
		return
	if tr.has("chillAura") and dist < float(tr["chillAura"]):
		p_slow = maxf(p_slow, 0.7)
	if tr.has("manaburn") and dist < 5.5 and pmp > 0.0:
		pmp = maxf(0.0, pmp - pmaxmp * 0.05 * sdt * float(tr["manaburn"]))
		if rng.randf() < sdt * 3.0:
			ftext(ppos + Vector2(0, -0.4), "魔力が燃える", Color(1.0, 0.6, 0.38), 11)
	if tr.has("enrage") and not tr.has("_enr") and e_hp[i] < e_max[i] * 0.5:
		tr["_enr"] = true
		e_spd[i] *= 1.45
		e_dmg[i] *= 1.4
		e_acd[i] *= 0.7
		ftext(e_pos[i] + Vector2(0, -0.8), "激昂！", Color(1.0, 0.35, 0.23), 17)
		sfx("boom")
		add_ring(e_pos[i], 2.4, 0.5, Color(1.0, 0.35, 0.23))
	if tr.has("summon") and dist < 11.0:
		tr["_sm"] = float(tr.get("_sm", 3.0)) - sdt
		if float(tr["_sm"]) <= 0.0:
			tr["_sm"] = 9.0
			var kids: Array = tr.get("_kids", [])
			var live: Array = []
			for kd in kids:
				if e_alive[kd] == 1:
					live.append(kd)
			if live.size() < 3:
				for q in 2:
					var a := rng.randf() * TAU
					var ni := spawn_enemy(String(tr["summon"]), e_pos[i] + Vector2.from_angle(a) * 1.4, 0.5, null, i)
					if ni >= 0:
						e_name[ni] = "眷属"
						live.append(ni)
				msg_text = "%sが眷属を呼んだ" % String(MonData.MT[mon_types[e_type[i]]]["n"])
				msg_t = 2.5
				sfx("cast")
			tr["_kids"] = live
	tr["_t"] = float(tr.get("_t", 0.0)) - sdt
	if float(tr["_t"]) > 0.0:
		return
	if tr.has("heal"):
		tr["_t"] = 2.6
		var any := false
		for o in query(e_pos[i], 7.0):
			if o == i or e_hp[o] >= e_max[o]:
				continue
			e_hp[o] = minf(e_max[o], e_hp[o] + e_max[o] * 0.18)
			ftext(e_pos[o], "+", Color(0.48, 1.0, 0.6), 13)
			any = true
		if any:
			add_ring(e_pos[i], 1.6, 0.4, Color(0.47, 1.0, 0.63))
			sfx("pot")
	elif tr.has("leech"):
		tr["_t"] = 1.6
		if dist < 4.0:
			pmp = maxf(0.0, pmp - pmaxmp * 0.05)
			e_hp[i] = minf(e_max[i], e_hp[i] + e_max[i] * 0.06)
			ftext(ppos, "魂が吸われる", Color(0.78, 0.63, 1.0), 12)
	elif tr.has("aura"):
		tr["_t"] = 0.5
		if dist < 2.4:
			hurt_player(e_dmg[i] * 2.0 * 0.08, "fire")
	elif tr.has("regen"):
		tr["_t"] = 1.0
		e_hp[i] = minf(e_max[i], e_hp[i] + e_max[i] * 0.03)

func _fence_post(n: Node2D, at: Vector2, h: float, big: bool) -> void:
	var w := 7.0 if big else 4.2
	n.draw_set_transform(at + Vector2(3, 1), 0.0, Vector2(1.0, 0.4))
	n.draw_circle(Vector2.ZERO, 5.0, Color(0, 0, 0, 0.28))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var c0 := Color(0.33, 0.32, 0.36) if big else Color(0.29, 0.23, 0.17)
	var c1 := Color(0.16, 0.16, 0.19) if big else Color(0.12, 0.086, 0.063)
	var tip := 9.0 if big else 12.0
	var pts := PackedVector2Array([at + Vector2(-w, 0), at + Vector2(-w, -h), at + Vector2(0, -h - tip), at + Vector2(w, -h), at + Vector2(w, 0)])
	n.draw_polygon(pts, PackedColorArray([c0, c0, c0.lerp(c1, 0.5), c1, c1]))
	pts.append(pts[0])
	n.draw_polyline(pts, Color(0, 0, 0, 0.92), 1.1)
	if not big:
		n.draw_line(at + Vector2(-1, -2), at + Vector2(-1, -h), Color(1, 1, 1, 0.06), 1.0)

# ---------- 空間グリッド（当たり判定の高速化） ----------
func _rebuild_grid() -> void:
	g_head.fill(-1)
	for i in e_count:
		if e_alive[i] == 1:
			var p := e_pos[i]
			var c := int(p.y / GC) * g_w + int(p.x / GC)
			g_next[i] = g_head[c]
			g_head[c] = i

func query(c: Vector2, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x0 := maxi(0, int((c.x - r) / GC))
	var x1 := mini(g_w - 1, int((c.x + r) / GC))
	var y0 := maxi(0, int((c.y - r) / GC))
	var y1 := mini(g_w - 1, int((c.y + r) / GC))
	var r2 := r * r
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var i := g_head[cy * g_w + cx]
			while i != -1:
				if e_alive[i] == 1 and e_pos[i].distance_squared_to(c) <= r2:
					out.append(i)
				i = g_next[i]
	return out

func hurt(i: int, dmg: float) -> void:
	if e_alive[i] == 0:
		return
	if is_guest() and not net.mirror:
		# 参加者：ホストへ知らせ、見た目だけ先に減らす（倒したかどうかはホストが決める）
		var gd: float = e_max[i] if cheat("one") else dmg * dmg_mult * (1.27 if (e_curse.size() > i and e_curse[i] > 0.0) else 1.0)
		net.hit(i, gd)
		e_hp[i] = maxf(1.0, e_hp[i] - gd)
		return
	if terr.hills:
		dmg *= hill.edge(i)
	if cheat("one"):
		e_hp[i] = 0.0
	if e_alive[i] == 0:
		return
	e_hp[i] -= dmg * dmg_mult * (1.27 if (e_curse.size() > i and e_curse[i] > 0.0) else 1.0)
	if e_hp[i] <= 0.0:
		e_alive[i] = 0
		kills += 1
		wu.cq_kill(false, e_el.size() > i and e_el[i] == 1)
		chs.dead(i)
		f5.gone(i)
		corpses.append({"p": e_pos[i], "hp": e_max[i], "t": 20.0, "type": e_type[i]})
		if corpses.size() > 30:
			corpses.remove_at(0)
		sfx("die")
		sparks(e_pos[i], Color(0.85, 0.12, 0.1), 12, 3.0)
		ev3_drop(false, e_el.size() > i and e_el[i] == 1)
		decals.append({"p": e_pos[i], "r": rng.randf_range(9.0, 15.0), "a": rng.randf() * TAU, "s": rng.randf_range(-1.0, 1.0)})
		if decals.size() > 140:
			decals.remove_at(0)
		var was_ch: bool = e_el.size() > i and e_el[i] == 1
		gain_xp(round((8.0 + float(area_lvl) * 4.0) * float(MonData.EXT.get(mon_types[e_type[i]], [0, 0, 1.0])[2]) * (3.0 if was_ch else 0.3) * (1.0 + float(e_vi[i]) * 0.18) * (0.0 if e_name.get(i, "") == "眷属" else 1.0)))
		var dtr = e_tr[i]
		if dtr != null and dtr.has("dblast"):
			# 死に際の爆発（火・毒）
			var db: Dictionary = dtr["dblast"]
			var dbr := float(db.get("r", 3.0))
			var dbe := String(db.get("el", "fire"))
			add_ring(e_pos[i], dbr, 0.5, EL_COL.get(dbe, Color(1.0, 0.54, 0.17)))
			sparks(e_pos[i], EL_COL.get(dbe, Color(1.0, 0.54, 0.17)), 24, 6.0)
			shake = maxf(shake, 0.3)
			sfx("boom")
			tac.blast(e_pos[i], dbr, e_dmg[i] * 1.2)
			if e_pos[i].distance_to(ppos) <= dbr:
				hurt_player(e_dmg[i] * 2.0 * float(db.get("k", 1.3)), dbe)
				if dbe == "psn":
					poison_player(e_dmg[i] * 2.0)
		if dtr != null and float(dtr.get("split", 0.0)) > 0.0:
			# 分裂：倒すと小さい2体に分かれる
			for sk2 in 2:
				var sa := float(sk2) * PI + rng.randf()
				var ctr = {"split": float(dtr["split"]) - 1.0} if float(dtr["split"]) > 1.0 else null
				spawn_enemy(mon_types[e_type[i]], e_pos[i] + Vector2.from_angle(sa) * 0.8, 0.45, ctr, i)
		if (e_mod.size() > i and e_mod[i] == 4) or mon_types[e_type[i]] == "bomber":
			# 爆裂：倒すと爆発する（近くにいると巻き込まれる）
			add_ring(e_pos[i], 2.4, 0.45, Color(1.0, 0.75, 0.25))
			shake = maxf(shake, 0.2)
			tac.blast(e_pos[i], 2.4, e_dmg[i] * 1.2)
			if e_pos[i].distance_to(ppos) < 2.4 and not _in_village():
				hurt_player(e_dmg[i] * 2.0, "fire")
		if was_ch and mode == "":
			for q in rng.randi_range(1, 2):
				if ground.size() < 60:
					ground.append({"p": e_pos[i] + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), "item": Items.gen(rng, area_lvl + 1, {"mf": float(pst.get("mf", 0.0)), "champ": true})})
		_drop_misc(e_pos[i], false, e_el.size() > i and e_el[i] == 1)
		if mode == "cow" or mode == "ghost":
			_special_drop(i)
			return
		if rng.randf() < 0.025 and ground.size() < 60:
			ground.append({"p": e_pos[i] + Vector2(0.3, 0.2), "item": Items.make_scroll()})
		if rng.randf() < 0.07 and ground.size() < 60:
			ground.append({"p": e_pos[i], "item": Items.gen(rng, area_lvl, {"mf": float(pst.get("mf", 0.0))})})

func hit_circle(c: Vector2, r: float, dmg: float, slow: float = 0.0, pull: float = 0.0, dt: float = 0.0) -> int:
	var n := 0
	for i in query(c, r):
		hurt(i, dmg)
		if e_alive[i] == 1:
			if slow > 0.0:
				e_slow[i] = maxf(e_slow[i], slow)
			if pull > 0.0:
				var d := c - e_pos[i]
				var l := d.length()
				if l > 0.3:
					var np := e_pos[i] + d / l * minf(l, pull * dt)
					if walkable(np.x, np.y):
						e_pos[i] = np
		n += 1
	if not boss.is_empty() and boss["alive"] and boss["p"].distance_to(c) <= r + 1.2:
		boss_hurt(dmg)
		n += 1
	for sp in specials:
		if sp["hp"] > 0.0 and sp["p"].distance_to(c) <= r + 0.9:
			special_hurt(sp, dmg)
			n += 1
	return n

func add_ring(c: Vector2, r: float, dur: float, col: Color, ang: float = 0.0, arc: float = 0.0) -> void:
	if net != null and net.live_on and net.role == "host":
		net.ev_ring(c, r, dur, col)
	rings.append({"p": c, "r": r, "t": 0.0, "dur": dur, "col": col, "ang": ang, "arc": arc})
	if arc <= 0.0 or arc >= 6.0:
		sparks(c, col.lerp(Color(1, 1, 1), 0.4), int(clampf(r * 5.0, 4.0, 14.0)), 3.0 + r)

# ---------- スキル ----------
func clamp_target(from: Vector2, to: Vector2, rng_max: float) -> Vector2:
	var d := to - from
	var l := d.length()
	if l < 0.01:
		return from
	var dir := d / l
	var best := from
	var s := 0.4
	while s <= minf(l, rng_max):
		var p := from + dir * s
		if not walkable(p.x, p.y):
			break
		best = p
		s += 0.4
	return best

func use_skill(slot: int, target: Vector2) -> void:
	if p_freeze > 0.0 or not p_pull.is_empty():
		return
	var sk: Dictionary = skills[slot]
	var is_w: bool = sk.get("kind", "") == "w"
	if cds[slot] > 0.0 or pmp < float(sk["mp"]) * (1.0 if is_w else 0.2):
		if is_w and cds[slot] <= 0.0 and pmp < float(sk["mp"]):
			msg_text = "マナが足りない"
			msg_t = 1.0
			sfx("err")
		return
	if is_w and (aid.blocked(String(sk["id"])) or g5.blocked(String(sk["id"]))):
		cds[slot] = 0.3
		return
	cds[slot] = sk["cd"]
	if is_w:
		# 技を使うと他の技も同じ間だけ使えない（ブラウザ版の P.cd と同じ）
		for q in 3:
			cds[q] = maxf(cds[q], float(sk["cd"]))
	pmp -= float(sk["mp"]) * (1.0 if is_w else 0.2)
	var dir := target - ppos
	if dir.length() < 0.01:
		dir = Vector2(1, 0)
	dir = dir.normalized()
	var ang := dir.angle()
	face = face_of(ppos, dir)
	swing_t = 0.25
	anim("")
	var col: Color = sk["col"]
	if is_w:
		_cast(sk, target, dir, ang)
		return
	match sk["kind"]:
		"arc":
			var hits: int = sk.get("hits", 1)
			var arc: float = sk["arc"]
			for h in hits:
				for i in query(ppos, sk["r"]):
					var v := e_pos[i] - ppos
					if arc >= 6.0 or absf(angle_difference(ang, v.angle())) <= arc * 0.5:
						hurt(i, sk["dmg"])
			if not boss.is_empty() and boss["alive"]:
				var bv: Vector2 = boss["p"] - ppos
				if bv.length() <= float(sk["r"]) + 1.2 and (arc >= 6.0 or absf(angle_difference(ang, bv.angle())) <= arc * 0.5 + 0.3):
					boss_hurt(float(sk["dmg"]) * float(hits))
			for sp in specials:
				var sv: Vector2 = sp["p"] - ppos
				if sp["hp"] > 0.0 and sv.length() <= float(sk["r"]) + 0.9 and (arc >= 6.0 or absf(angle_difference(ang, sv.angle())) <= arc * 0.5 + 0.3):
					special_hurt(sp, float(sk["dmg"]) * float(hits))
			add_ring(ppos, sk["r"], 0.25, col, ang, arc)
		"proj":
			projs.append({"p": ppos + dir * 0.6, "v": dir * sk["spd"], "life": sk["life"], "dmg": sk["dmg"], "r": sk["r"],
				"pierce": sk.get("pierce", 0), "hit": {}, "boom": sk.get("boom", 0.0), "col": col, "line": sk.get("line", false)})
		"fan":
			var n: int = sk["n_arrows"]
			for k in n:
				var a: float = ang + (float(k) / float(n - 1) - 0.5) * float(sk["spread"])
				projs.append({"p": ppos + dir * 0.6, "v": Vector2(cos(a), sin(a)) * sk["spd"], "life": sk["life"], "dmg": sk["dmg"], "r": sk["r"],
					"pierce": 1, "hit": {}, "boom": 0.0, "col": col, "line": true})
		"nova", "quake":
			hit_circle(ppos, sk["r"], sk["dmg"], sk.get("slow", 0.0))
			add_ring(ppos, sk["r"], 0.45, col)
		"leap":
			leap_from = ppos
			leap_to = clamp_target(ppos, target, sk["range"])
			leap_t = 0.28
			moving = false
		"tele":
			var to := clamp_target(ppos, target, sk["range"])
			hit_circle(ppos, sk["r"], sk["dmg"])
			add_ring(ppos, sk["r"], 0.35, col)
			ppos = to
			ptarget = to
			moving = false
			hit_circle(ppos, sk["r"], sk["dmg"])
			add_ring(ppos, sk["r"], 0.35, col)
		"heal":
			php = minf(pmaxhp, php + pmaxhp * sk["amt"])
			add_ring(ppos, 2.0, 0.6, col)
		"pillar":
			var tp := clamp_target(ppos, target, 11.0)
			pillars.append({"p": tp, "t": sk["dur"], "r": sk["r"], "dmg": sk["dmg"], "tick": 0.0, "col": col})
		"pull":
			var tp2 := clamp_target(ppos, target, 11.0)
			rifts.append({"p": tp2, "t": sk["dur"], "r": sk["r"], "dmg": sk["dmg"], "tick": 0.0, "col": col})
		"orbit":
			orbit_t = sk["dur"]
			orbit_n = sk["n_min"]
			orbit_dmg = sk["dmg"]
			add_ring(ppos, 2.4, 0.5, col)

func attack_range() -> float:
	# 職業ではなく、いま持っている武器で決める（弓使いが弓を持っていないと、離れて空振りし続けていた）
	return 9.0 if String(pst.get("wt", "fist")) in ["bow", "xbow", "staff", "wand"] else 1.9

# ---------- タッチ操作（スマホ）----------
# 左半分: ドラッグで移動する仮想スティック / 右下: 攻撃・スキルボタン / 画面タップ: 移動・攻撃
func _nearest_target(r: float) -> Vector2:
	var best := Vector2.ZERO
	var bd := r * r
	var found := false
	for i in query(ppos, r):
		var d := e_pos[i].distance_squared_to(ppos)
		if d < bd:
			bd = d
			best = e_pos[i]
			found = true
	if not boss.is_empty() and boss["alive"] and boss["p"].distance_squared_to(ppos) < bd:
		best = boss["p"]
		found = true
	return best if found else ppos + last_dir * 6.0

func _touch_input(ev: InputEvent) -> void:
	tch.input(ev)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.keycode in [KEY_NONE, KEY_UNKNOWN] and ev.physical_keycode != KEY_NONE:
		ev.keycode = DisplayServer.keyboard_get_keycode_from_physical(ev.physical_keycode)      # 日本語入力が入っていると、文字キーが届かないため
	if cloud != null and cloud.is_open():
		# ログイン画面が開いている間は、ゲームに何も届けない
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			cloud.back()
		get_viewport().set_input_as_handled()
		return
	if coach_t >= 0.0:
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch or ev is InputEventKey) and ev.pressed and not ev.is_echo():
			_coach_skip()
		get_viewport().set_input_as_handled()
		return
	if rush != null and rush.on:
		rush.input(ev)
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouse and int(gs.get("tab", 0)) == 1 and ev.device != InputEvent.DEVICE_ID_EMULATION:
		# マウスの左ボタンを、指1本として扱う
		mouse_touch = true
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			var mt := InputEventScreenTouch.new()
			mt.index = 9
			mt.position = ev.position
			mt.pressed = ev.pressed
			_unhandled_input(mt)
			return
		if ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			var md := InputEventScreenDrag.new()
			md.index = 9
			md.position = ev.position
			_unhandled_input(md)
			return
	elif ev is InputEventScreenTouch and ev.index != 9:
		mouse_touch = false
	if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		if int(gs.get("tab", 0)) == 2 and not OS.has_feature("mobile"):
			return
		touch_mode = true
		tch.last_ms = Time.get_ticks_msec()
		if ev is InputEventScreenTouch and not ev.pressed:
			ui_hold = false
		if talk != null and talk.typing() and not title_open:
			talk.type_touch(ev)
			get_viewport().set_input_as_handled()
			return
		if ph.active():
			if ev is InputEventScreenTouch and not ev.pressed and tch.fg.has(ev.index):
				tch.input(ev)      # 開く前から触っていた指を離した
			else:
				ph.input(ev)
			get_viewport().set_input_as_handled()
			return
		if ev is InputEventScreenTouch and ev.index == ph.fid:
			ph.fid = -1
	if shared_ui():
		# PCでも同じ画面を使う。マウスを指1本として渡す
		if ev is InputEventMouseMotion and ph.fid == 9:
			var dr := InputEventScreenDrag.new()
			dr.index = 9
			dr.position = ev.position
			ph.input(dr)
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			ph.wheel(ev.position, -90.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 90.0)
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			var ut := InputEventScreenTouch.new()
			ut.index = 9
			ut.position = ev.position
			ut.pressed = ev.pressed
			if wu.editing() and ut.pressed:
				wu.unfocus()
			ph.input(ut)
			ui_hold = true
		elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ESCAPE, KEY_U] or ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_M and merc_open:
			ph.close()
		get_viewport().set_input_as_handled()
		return
	if talk != null and talk.grip and ev is InputEventMouseMotion:
		talk.grip_to(ev.position)
		return
	if mm_drag and ev is InputEventMouseMotion:
		mm_slide(ev.position)
		return
	if ev is InputEventMouseButton and not ev.pressed:
		ui_hold = false
		mm_drag = false
		if talk != null:
			talk.grip_end()
		if ev.button_index == MOUSE_BUTTON_RIGHT and v25 != null and v25.t3 != null and v25.t3.rot:
			# 右ボタン：動かさずにすぐ離したら技、押している間は向きを変える
			if v25.t3.rot_end() and tp_on() and not _ui_blocks():
				use_skill(1, _aim())
	if ev is InputEventMouseButton and ev.pressed and not title_open and not tab_on() and talk != null and not _panel_at(ev.position):
		var wd: float = 2.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else (-2.0 if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN else 0.0)
		if (wd != 0.0 and talk.wheel(ev.position, wd)) or (ev.button_index == MOUSE_BUTTON_LEFT and talk.click(ev.position)):
			ui_hold = true
			get_viewport().set_input_as_handled()
			return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ENTER, KEY_KP_ENTER] and not _ui_blocks() and talk != null:
		talk.open_input()
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseButton and ev.pressed and not title_open and _close_click(ev.position):
		ui_hold = true
		get_viewport().set_input_as_handled()
		return
	if title_open:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_title_click(ev.position)
		ui_hold = true
		get_viewport().set_input_as_handled()
		return
	if (pause_open or help_open) and ((ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed)):
		_pause_click(ev.position)
		ui_hold = true
		get_viewport().set_input_as_handled()
		return
	if (pause_open or help_open) and ev is InputEventKey and ev.pressed and not ev.echo:
		if set_open:
			if ev.keycode == KEY_ESCAPE:
				set_open = false
			return
		if ev.keycode == KEY_ESCAPE or ev.keycode == KEY_H:
			pause_open = false
			help_open = false
		return
	if acfg_open:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_ac_click(ev.position)
			ui_hold = true
			get_viewport().set_input_as_handled()
			return
		if ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == KEY_ESCAPE or ev.keycode == KEY_O):
			acfg_open = false
			get_viewport().set_input_as_handled()
			return
	if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		_touch_input(ev)
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseButton and ev.pressed:
		if not (tp_on() and v25.t3.cap) and _inv_mouse(ev):
			ui_hold = true
			get_viewport().set_input_as_handled()
			return
		if ev.button_index == MOUSE_BUTTON_LEFT and not tab_on() and not _ui_blocks() and ctx_btn().has_point(ev.position):
			var bcx: Dictionary = tch.context()
			if not bcx.is_empty():
				npc_touch(bcx["npc"])
				ui_hold = true
				get_viewport().set_input_as_handled()
				return
		if ev.button_index == MOUSE_BUTTON_LEFT:
			mm_press(ev.position)
		if ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE] and ui_over(ev.position):
			# 枠や地図の上を押したときは、歩いたり向きを変えたりしない
			ui_hold = true
			get_viewport().set_input_as_handled()
			return
		var g := inv_iso(_ptr())
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_left_press(g)
		elif ev.button_index == MOUSE_BUTTON_RIGHT and tp_on():
			v25.t3.rot_begin(ev.position)
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			hold_r = true
			use_skill(1, _aim())
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			if minimap.visible and minimap.get_global_rect().has_point(ev.position):
				mm_zoom(1.15)
			else:
				view_zoom(0.9)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if minimap.visible and minimap.get_global_rect().has_point(ev.position):
				mm_zoom(1.0 / 1.15)
			else:
				view_zoom(1.0 / 0.9)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_X:
			swap_weapons()
		elif ev.keycode == KEY_V:
			view_toggle()
		elif ev.keycode == KEY_F:
			var tcx: Dictionary = tch.context()
			if not tcx.is_empty():
				npc_touch(tcx["npc"])
			else:
				hill.chain(_aim())
		elif ev.keycode == KEY_I:
			inv_open = not inv_open
			if inv_open:
				quest_open = false
		elif ev.keycode == KEY_U and ura:
			ura_open = true
			moving = false
			hold_l = false
		elif ev.keycode == KEY_T or ev.keycode == KEY_P:
			use_portal()
		elif ev.keycode == KEY_G:
			use_ticket()
		elif ev.keycode >= KEY_5 and ev.keycode <= KEY_8:
			ev3_use(EVI_K[ev.keycode - KEY_5])
		elif ev.keycode == KEY_H:
			help_open = true
		elif ev.keycode == KEY_M:
			merc_open = true
			inv_open = false
			quest_open = false
			char_open = false
			shop_open = false
		elif ev.keycode == KEY_SPACE:
			_jump()
		elif ev.keycode == KEY_R or (ev.keycode == KEY_A and not wasd()):
			_auto_cycle()
		elif ev.keycode == KEY_O:
			acfg_open = true
			inv_open = false
			quest_open = false
			char_open = false
			shop_open = false
		elif ev.keycode == KEY_ESCAPE:
			if quest_open or char_open or wp_open or shop_open or inv_open:
				quest_open = false
				char_open = false
				wp_open = false
				shop_open = false
				inv_open = false
				stash_open = false
			else:
				pause_open = true
		elif ev.keycode == KEY_E:
			use_skill(2, _aim())
		elif ev.keycode == KEY_BRACKETRIGHT and (dbg_hud or testing):
			enter_floor(floor_no + 1)
		elif ev.keycode == KEY_BRACKETLEFT and (dbg_hud or testing):
			enter_floor(floor_no - 1)
		elif ev.keycode >= KEY_F1 and ev.keycode <= KEY_F7:
			if not ev.shift_pressed:
				var fi: int = ev.keycode - KEY_F1
				var fids := sk_cast_ids()
				if fi < fids.size() and sk_level(fids[fi]) > 0:
					sk_right = fids[fi]
					_class_skills()
				elif fi < fids.size():
					msg_text = "%s はレベル %d で覚える" % [SkData.SK[fids[fi]]["n"], int(SkData.SK[fids[fi]]["req"])]
					msg_t = 2.0
			elif dbg_hud or testing:
				set_class(Heroes.ORDER[mini(ev.keycode - KEY_F1, Heroes.ORDER.size() - 1)])
		elif ev.keycode == KEY_F9:
			dbg_hud = not dbg_hud
		elif ev.keycode == KEY_J:
			wu.open("cq")
		elif ev.keycode == KEY_K:
			wu.open("hub")
		elif ev.keycode == KEY_Z:
			chs.toggle()
		elif ev.keycode == KEY_B:
			chs.warp()
		elif ev.keycode == KEY_N:
			gs["musv"] = 0.0 if float(gs["musv"]) > 0.0 else 1.0
			_gs_apply()
			_gs_save()
			say("音楽：" + ("オン" if float(gs["musv"]) > 0.0 else "オフ"))
		elif ev.keycode == KEY_TAB and not (dbg_hud or testing):
			mm_big = (mm_big + 1) % 3
		elif ev.keycode == KEY_TAB and (dbg_hud or testing):
			set_class(Heroes.ORDER[(Heroes.ORDER.find(cls) + 1) % Heroes.ORDER.size()])
		elif ev.keycode >= KEY_1 and ev.keycode <= KEY_4:
			drink_pot(POT_T[ev.keycode - KEY_1])
		elif ev.keycode == KEY_C or (ev.keycode == KEY_S and not wasd()):
			char_open = not char_open
			if char_open:
				inv_open = false
				quest_open = false
		elif ev.keycode == KEY_Q:
			drink_pot("hp")
		elif ev.keycode == KEY_W and not wasd():
			drink_pot("mp")

## 画面で指している敵を選ぶ。足元だけでなく体のどこを指しても当たる（主は -2、いなければ -1）
## 完全3D：照準に近い敵（遠いほど小さく見えるので、体の大きさで測る）
func _pick_tp(ms: Vector2) -> int:
	var best := -1
	var bd := 1.0
	var c: Vector2 = Vector2(v25.t3.cpos.x, v25.t3.cpos.z)
	for i in query(ppos, 18.0):
		if e_alive[i] != 1:
			continue
		var f: Vector2 = v25.proj(e_pos[i], 0.1)
		if f.x < -5000.0:
			continue
		var hd: Vector2 = v25.proj(e_pos[i], 1.75)
		var h := f.distance_to(hd)
		var d := ms.distance_to(Geometry2D.get_closest_point_to_segment(ms, f, hd)) / maxf(26.0, h * 0.42)
		if d < 1.0:
			d = d * 0.7 + c.distance_to(e_pos[i]) * 0.02
			if d < bd and (_los(ppos, e_pos[i]) or (terr.hills and hill.sight(ppos, e_pos[i]))):
				bd = d
				best = i
	if best < 0 and not boss.is_empty() and boss["alive"]:
		var bf: Vector2 = v25.proj(boss["p"], 0.2)
		var bh: Vector2 = v25.proj(boss["p"], 3.2)
		if bf.x > -5000.0 and ms.distance_to(Geometry2D.get_closest_point_to_segment(ms, bf, bh)) < maxf(40.0, bf.distance_to(bh) * 0.4):
			best = -2
	return best

func _pick_at(ms: Vector2) -> int:
	if tp_on():
		return _pick_tp(ms)
	var g := inv_iso(ms)
	var best := -1
	var bd := 1.0
	var h := 74.0 if hq_on else 56.0
	for i in query(g, 3.4):
		var f := iso(e_pos[i])
		var c := Geometry2D.get_closest_point_to_segment(ms, f, f + Vector2(0, -h))
		var d := ms.distance_to(c) / 27.0
		if d < bd:
			bd = d
			best = i
	if best < 0 and not boss.is_empty() and boss["alive"]:
		var bf := iso(boss["p"])
		if ms.distance_to(Geometry2D.get_closest_point_to_segment(ms, bf, bf + Vector2(0, -170.0))) < 58.0:
			best = -2
	return best

## 技の狙い：敵の体を指していればその敵、そうでなければ地面の位置
func _aim() -> Vector2:
	var ms := _ptr()
	var k := _pick_at(ms)
	if k >= 0:
		return e_pos[k]
	if k == -2:
		return boss["p"]
	return inv_iso(ms)

var atk_boss := false        # 主を狙っている
var atk_once := false        # クリックで選んだ相手に、離しても1回は殴りに行く
var hold_l := false
var hold_r := false
var nav := PackedVector2Array()
var nav_goal := Vector2.ZERO
var nav_t := 0.0
var nav_pt := Vector2(-999, -999)
var wall_t := 0.0

func _left_press(g: Vector2) -> void:
	npc_go = {}
	if not tp_on() or _pick_at(_ptr()) == -1:
		var tn := _npc_at(_ptr())
		if not tn.is_empty():
			npc_touch(tn)
			return
	hold_l = true
	atk_boss = false
	atk_once = false
	if Input.is_key_pressed(KEY_SHIFT):
		return
	var k := _pick_at(_ptr())
	atk_target = k if k >= 0 else -1
	atk_boss = k == -2
	atk_once = k != -1
	au_man = true      # オート中でも、自分のクリックを優先する
	if k == -1:
		nav_t = 0.0
		_nav_to(g)

## 障害物をよけて歩く。見通せるときは直進、だめなら道を探す
func _nav_to(g: Vector2) -> void:
	if not walkable(g.x, g.y):
		# 壁や木を指したときは、いちばん近い歩ける所へ
		var bq := g
		var bd := 99.0
		for r in [0.6, 1.2, 2.0, 3.0]:
			for q in 16:
				var t: Vector2 = g + Vector2.from_angle(float(q) / 16.0 * TAU) * r
				if walkable(t.x, t.y) and t.distance_to(ppos) * 0.3 + r < bd:
					bd = t.distance_to(ppos) * 0.3 + r
					bq = t
			if bd < 99.0:
				break
		g = bq
	moving = true
	if _los_wide(ppos, g, 0.2):
		nav.clear()
		nav_goal = g
		ptarget = g
		nav_pt = g
		return
	if nav_t > 0.0 and nav_goal.distance_to(g) < 1.0 and not nav.is_empty():
		return
	nav_t = 0.18
	nav_goal = g
	nav = _nav_path(ppos, g)
	if nav.is_empty():
		ptarget = g
		nav_pt = g
	else:
		_nav_step()

func _nav_step() -> void:
	while nav.size() > 1 and nav[0].distance_to(ppos) < 0.35:
		nav.remove_at(0)
	var wp := nav[0]
	for k in range(mini(nav.size(), 14) - 1, 0, -1):
		if _los_wide(ppos, nav[k], 0.2):
			wp = nav[k]
			for q in k:
				nav.remove_at(0)
			break
	ptarget = wp
	nav_pt = wp

## 道さがし。届かないときは、いちばん近づける所まで
func _nav_path(from: Vector2, goal: Vector2) -> PackedVector2Array:
	return nv.path(from, goal, true)

## マウスの押しっぱなし・クリックでの移動と攻撃（毎フレーム）
func _update_mouse(dt: float, kb: bool) -> void:
	nav_t = maxf(0.0, nav_t - dt)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not touch_mode:
		hold_l = false
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		hold_r = false
	if _ui_blocks() or php <= 0.0:
		atk_once = false
		if moving and not kb and auto_mode == 0 and stick_id == -1 and not touch_mode:
			moving = false
			nav.clear()
		return
	# マウスが、地図・下の枠・開いている画面の上にある間は、歩くのを止める
	if not tab_on() and not kb and ui_over(get_viewport().get_mouse_position()) and not (v25 != null and v25.tp and v25.t3.cap):
		if moving and (auto_mode == 0 or au_man):
			moving = false
			nav.clear()
		atk_once = false
		return
	if hold_r and cds[1] <= 0.0 and leap_t <= 0.0 and pmp >= float(skills[1]["mp"]):
		use_skill(1, _aim())
	if Input.is_key_pressed(KEY_E) and not (talk != null and talk.typing()) and cds[2] <= 0.0 and leap_t <= 0.0 and pmp >= float(skills[2]["mp"]) and not touch_mode:
		use_skill(2, _aim())
	if leap_t > 0.0:
		return
	var held := hold_l and not ui_hold
	if held and (Input.is_key_pressed(KEY_SHIFT) or kb):
		# Shift または キー移動中：足を止めずに、指した方向へ攻撃
		if not kb:
			moving = false
		if cds[0] <= 0.0:
			use_skill(0, _aim())
		return
	if atk_target >= 0 and e_alive[atk_target] != 1:
		# 倒したら、押している間は近くの次の敵へ
		atk_target = -1
		atk_once = false
		if held:
			var k := _pick_at(_ptr())
			if k < 0:
				var bd := 3.4
				for q in query(ppos, 3.4):
					var d: float = e_pos[q].distance_to(ppos)
					if d < bd and _los(ppos, e_pos[q]):
						bd = d
						k = q
			if k >= 0:
				atk_target = k
	if atk_boss and (boss.is_empty() or not boss["alive"]):
		atk_boss = false
		atk_once = false
	if (atk_target >= 0 or atk_boss) and (held or atk_once):
		var tp: Vector2 = boss["p"] if atk_boss else e_pos[atk_target]
		var rg := attack_range() + (1.0 if atk_boss else 0.0)
		if ppos.distance_to(tp) <= rg and hill.aim_ok(tp):
			moving = false
			nav.clear()
			if cds[0] <= 0.0:
				use_skill(0, tp)
				# 指のタップは、倒すまで攻撃を続ける
				if not held and not touch_mode:
					atk_once = false
		else:
			_nav_to(tp)
	elif held:
		_nav_to(inv_iso(_ptr()))

var zoom_to := 1.55 if OS.has_feature("mobile") else 1.3   # スマホは少し大きく写す
func wasd() -> bool:
	return int(gs["keymv"]) == 1

func _ui_blocks() -> bool:
	return inv_open or char_open or wp_open or acfg_open or merc_open or pause_open or help_open or title_open or shop_open or stash_open or quest_open or ura_open or smith_open or page != "" or (rush != null and rush.on) or (story != null and story.visible)

func _set_mult(m: int) -> void:
	mult = m
	_build_enemies()

# ---------- 更新 ----------
func title_logo() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - 520.0, 230.0, 520.0, 120.0)

func title_btn(k: int) -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 + 60.0, 220.0 + float(k) * 60.0, 380.0, 50.0)

func title_card(k: int) -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - 616.0 + float(k) * 177.0, 150.0, 170.0, 440.0)

## 新しい冒険：レベル1・初期装備・金貨100でその職業を始める（ブラウザ版 newPlayer）
func new_game(c: String) -> void:
	if not ura_new and not testing and wu != null:
		wu.ro_put(_read_save(false))       # 前のキャラクターは「キャラクター」に残す
	cid = wu.ro_new()
	maps = {}
	ura = ura_new
	ura_new = false
	gm = GM0.duplicate()
	diff = 0
	plvl = 1
	pxp = 0.0
	gold = 100
	pots = {"hp": 3, "mp": 1, "rj": 0, "big": 0}
	bonus_vit = 0
	bonus_str = 0
	bonus_dex = 0
	bonus_ene = 0
	stat_pts = 0
	skill_pts = 0
	sk_lv = {}
	bufs = {}
	aura = ""
	qs = {}
	wps = {1: true}
	kills = 0
	picks = 0
	sp_kills = 0
	chests_n = 0
	if story != null:
		story.seen = {}
	tickets = 0
	evi = {"sl": 0, "horse": 0, "fairy": 0, "sword": 0}
	merc_on = []
	merc_gear = {}
	auto_mode = 0
	ev3t = {"horse": 0.0, "fairy": 0.0, "sword": 0.0}
	p_slc = 0.0
	eq = {}
	alt = {}
	sw = 0
	sold = []
	eq_cls = ""
	bag.fill(null)
	stash.fill(null)
	mode = ""
	set_class(c)
	bag[0] = Items.make_scroll()
	bag[0]["cnt"] = 2
	enter_floor(1)
	msg_text = "左クリック: 移動・攻撃 ／ 右クリック: 技 ／ X: 武器セット切替　（H: 操作方法）"
	msg_t = 5.0
	_title_sum()
	if ura:
		_ura_first()

func _title_click(p: Vector2) -> void:
	if help_open:
		help_open = false
		return
	if title_pick:
		for k in Heroes.ORDER.size():
			if title_card(k).has_point(p):
				title_open = false
				title_pick = false
				new_game(Heroes.ORDER[k])
				return
		if p.y > 610.0:
			title_pick = false
			ura_new = false
		return
	if title_logo().has_point(p):
		ura_tap()
		return
	ura_n = 0
	if title_btn(0).has_point(p):
		title_pick = true
		ura_new = false
	elif title_btn(1).has_point(p) and not title_sv.is_empty():
		title_go(false)
	elif title_btn(2).has_point(p):
		help_open = true
	elif title_btn(3).has_point(p):
		if cloud != null:
			cloud.open_net()
	elif title_btn(4).has_point(p):
		wu.open("hub")
	elif title_btn(5).has_point(p) and not title_ur.is_empty():
		title_go(true)

func pause_btn(k: int) -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - 150.0, 206.0 + float(k) * 50.0, 300.0, 42.0)

func _pause_click(p: Vector2) -> void:
	if set_open:
		_set_click(p)
		return
	if help_open:
		help_open = false
		return
	if pause_btn(0).has_point(p):
		pause_open = false
	elif pause_btn(1).has_point(p):
		set_open = true
	elif pause_btn(2).has_point(p):
		help_open = true
	elif pause_btn(3).has_point(p):
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	elif pause_btn(4).has_point(p):
		gs["mute"] = not bool(gs["mute"])
		_gs_apply()
		_gs_save()
	elif pause_btn(6).has_point(p):
		pause_open = false
		story.open_book()
	elif pause_btn(5).has_point(p):
		# セーブしてタイトルへ
		save_game(true)
		pause_open = false
		_title_sum()
		title_open = true
		title_pick = false
		if snd != null:
			snd.set_mood("title")

## 地面の高さ（ワープポイントの三段の台座）
func _ground_z(p: Vector2) -> float:
	if mode != "":
		return 0.0
	var tg: float = terr.ground(p) * 45.0
	if absf(tg) > 0.1 or not _in_village():
		return tg
	var d := p.distance_to(wp_pos())
	if d < 0.8:
		return 25.0
	if d < 1.06:
		return 18.0
	if d < 1.33:
		return 9.0
	return 0.0

func _update_z(dt: float) -> void:
	if test_jump_t >= 0.0 and t_total >= test_jump_t:
		test_jump_t = -1.0
		_jump()
	var gz := _ground_z(ppos)
	if pz_air:
		pvz -= 900.0 * dt
		pz += pvz * dt
		if pz <= gz and pvz <= 0.0:
			pz = gz
			pvz = 0.0
			pz_air = false
			sparks(ppos, Color(0.8, 0.75, 0.65), 5, 1.5)
	else:
		if pz < gz:
			pz = minf(gz, pz + 170.0 * dt)
		elif pz > gz + 3.0:
			pz_air = true   # 台座の端から降りる：落下
			pvz = 0.0
		else:
			pz = gz

func _jump() -> void:
	if pz_air or php <= 0.0:
		return
	pvz = 330.0
	pz_air = true
	sfx("hit")

## 見下ろし ⇔ 完全3D
func view_toggle() -> void:
	gs["vmode"] = 2 if int(gs["vmode"]) == 3 else 3
	_gs_save()
	msg_text = "完全3D：右ボタンを押しながら動かすと向きが変わる　Vで見下ろしに戻す" if int(gs["vmode"]) == 3 else "見下ろしの視点に戻した"
	msg_t = 3.0

func _process(dt: float) -> void:
	_update_z(dt)
	if v25 != null and v25.tp:
		v25.t3.tick()
	_view_keep(dt)
	_coach_tick(dt)
	_npc_walk(dt)
	if minimap != null:
		minimap.visible = not title_open and not (tab_on() and ph.active()) and mm_big != 2 and coach_t < 0.0
		minimap.offset_left = (-246.0 if mm_big != 1 else -640.0) - (ph.inr if tab_on() else 0.0)
		minimap.offset_bottom = 172.0 if mm_big != 1 else 452.0
		minimap.offset_right = -14.0 - (ph.inr if tab_on() else 0.0)
	if shared_ui() and minimap != null:
		minimap.visible = false
	if minimap != null and minimap.visible:
		for l in open_panels():         # 窓と重なるときは、地図をしまう
			if (l[1] as Rect2).grow(24.0).intersects(minimap.get_global_rect()):
				minimap.visible = false
	if title_open or ((pause_open or help_open or merc_open or page != "" or rush.on or ura_open or smith_open or (story != null and story.visible)) and not (net != null and net.live_on)):
		hover_pos = Vector2(-999, -999) if touch_mode else get_viewport().get_mouse_position()
		hud.queue_redraw()
		if testing:
			t_total += dt
			_shot_check()
		return
	dt = minf(dt, 0.05)
	if story != null and booted:
		if not story.has("op"):
			story.begin()
		story.tick(dt)
	t_total += dt
	fps_avg += (1.0 / maxf(dt, 0.0001) - fps_avg) * 0.05
	for k in 3:
		cds[k] = maxf(0.0, cds[k] - dt)
	swing_t = maxf(0.0, swing_t - dt)
	pmp = minf(pmaxmp, pmp + (0.6 + pmaxmp * 0.012 + float(pst.get("mregen", 0.0))) * dt)
	if float(pst.get("regen", 0.0)) > 0.0:
		php = minf(pmaxhp, php + float(pst["regen"]) * dt)
	p_slow = maxf(0.0, p_slow - dt)
	p_inv = maxf(0.0, p_inv - dt)
	_update_seqs(dt)
	_update_sound(dt)
	p_amp = maxf(0.0, p_amp - dt)
	p_cimm = maxf(0.0, p_cimm - dt)
	if p_freeze > 0.0:
		p_freeze -= dt
		moving = false
		if p_freeze <= 0.0:
			p_cimm = 2.5
			msg_text = "呪縛が解けた"
			msg_t = 2.0
	_update_curses(dt)
	if p_pois_t > 0.0:
		p_pois_t -= dt
		if not _in_village():
			php = maxf(1.0, php - p_pois_dps * dt)
	if cheat("god"):
		php = pmaxhp
		p_freeze = 0.0
		p_pois_t = 0.0
	if cheat("mp"):
		pmp = pmaxmp
	_rebuild_grid()
	_run_script()
	hover_pos = get_viewport().get_mouse_position()
	hover_e = -1
	if touch_mode:
		hover_pos = Vector2(-999, -999)
	else:
		hover_e = maxi(-1, _pick_at(_ptr()))
	# 矢印キーで移動（画面の向きに合わせて斜めのマップ上を歩く）
	var kd := Vector2.ZERO
	if not (inv_open or char_open or wp_open or acfg_open or merc_open or pause_open or help_open or title_open or shop_open or stash_open or quest_open or (talk != null and talk.typing())) and php > 0.0:
		if Input.is_key_pressed(KEY_LEFT): kd.x -= 1.0
		if Input.is_key_pressed(KEY_RIGHT): kd.x += 1.0
		if Input.is_key_pressed(KEY_UP): kd.y -= 1.0
		if Input.is_key_pressed(KEY_DOWN): kd.y += 1.0
		if wasd():
			if Input.is_key_pressed(KEY_A): kd.x -= 1.0
			if Input.is_key_pressed(KEY_D): kd.x += 1.0
			if Input.is_key_pressed(KEY_W): kd.y -= 1.0
			if Input.is_key_pressed(KEY_S): kd.y += 1.0
	if kd != Vector2.ZERO:
		var wd := scr_dir(kd)
		if wd.length() > 0.001:
			ptarget = ppos + wd.normalized() * 2.2
			moving = true
			atk_target = -1
			atk_boss = false
			atk_once = false
			nav.clear()
			kb_move = true
	elif kb_move:
		kb_move = false
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			moving = false
	_update_mouse(dt, kd != Vector2.ZERO)
	if tp_on():
		cam.zoom = Vector2(1.3, 1.3)
	elif absf(zoom_to - cam.zoom.x) > 0.001:
		var zz := lerpf(cam.zoom.x, zoom_to, 1.0 - exp(-10.0 * dt))
		cam.zoom = Vector2(zz, zz)
	_reveal()
	_update_loot(dt)
	_update_wobjs()
	if stash_open and (not inv_open or npcs.size() < 4 or ppos.distance_to(npcs[3]["p"]) > 10.0):
		stash_open = false
	if shop_open and (not inv_open or npcs.size() < 2 or ppos.distance_to(npcs[1]["p"]) > 10.0):
		shop_open = false
	mm_t -= dt
	if mm_dirty and mm_t <= 0.0:
		mm_dirty = false
		mm_t = 0.5
		_build_minimap_tex()
	_update_dark(dt)
	_update_portal(dt)
	_update_gate(dt)
	_update_weather(dt)
	_update_tod(dt)
	var vwant := int(gs["vmode"])
	if v25_test:
		vwant = maxi(vwant, 2 if hq_test else 1)
	if (vwant >= 1) != v25_on:
		_set_v25(vwant >= 1)
	if v25 != null:
		v25.set_hq(vwant >= 2)
		v25.set_tp(vwant == 3 and v25.stage != null)
	hq_on = vwant >= 2 and v25_on
	_update_ills(dt)
	_update_ev5(dt)
	_update_ev4(dt)
	_update_ev3(dt)
	_update_music(dt)
	_update_train(dt)
	_update_events(dt)
	evc.update(dt)
	tch.update(dt)
	_update_auto(dt)
	_update_player(dt)
	_update_boss(dt)
	save_t += dt
	if save_t > 20.0:
		save_t = 0.0
		save_game()
	_pickup()
	_update_effects(dt)
	_update_enemies(dt)
	_update_mercs(dt)
	_update_vil_npcs(dt)
	_update_pet(dt)
	_update_auto_manage(dt)
	if v25_on:
		v25.update(dt)
		cam.position = get_viewport().get_visible_rect().size * 0.5
		if floor_layer and floor_layer.visible:
			floor_layer.visible = false
		if wall_layer and wall_layer.visible:
			wall_layer.visible = false
	else:
		cam.position = iso(ppos) + Vector2(0, -16)
	hud.queue_redraw()
	if minimap:
		minimap.queue_redraw()
	actors.queue_redraw()
	_shot_check()

var pf_n := 0
var pf_t0 := 0
var pf_dc := 0.0
var pf_pr := 0.0
func _shot_check() -> void:
	if shot_path != "" and shot_after >= 0.0 and t_total > shot_after - 1.5:
		if pf_n == 0:
			pf_t0 = Time.get_ticks_usec()
		pf_n += 1
		pf_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		pf_pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		if t_total > shot_after:
			print("PERF aq=%d " % (v25.aq if v25 != null else 0), "ms=%.0f draws=%.0f tris=%.0fk script=%.1fms vram=%.0fMB" % [float(Time.get_ticks_usec() - pf_t0) / 1000.0 / float(maxi(1, pf_n - 1)), pf_dc / pf_n, pf_pr / pf_n / 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	if shot_path != "" and shot_after >= 0.0 and t_total > shot_after:
		get_viewport().get_texture().get_image().save_png(shot_path)
		print("SHOT ", shot_path, " fps=", snappedf(fps_avg, 0.1), " enemies=", e_count, " alive=", _alive(), " kills=", kills, " class=", cls)
		get_tree().quit()

# 自動テスト用: --do="0.5:skill1:5,0;1.0:skill2:-4,3" のように時刻つきで技を撃つ
var _script_done := {}
var mdbg_t := 0.0
var mtp := 0

## 自動テスト：主を目指して迷宮を歩き、護衛がついて来られたかを数える（--do="1:goto:0,0" / 敵なしは NOE=1）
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
		if m["dead"]:
			tg_last.erase(m["cls"])
			continue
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

## 自動テスト：オートの各モードが止まらずに進むかを数える（ALOG=1。GOD=1 で倒れない）
var al_p := Vector2.ZERO
var al_k := 0
var al_t := 0.0
var al_idle := 0.0
var al_max := 0.0
var al_sum := 0.0
var al_pr := 0.0
var al_fl := []
var tl_dead := 0
var tl_in := 0.0
func _auto_log(dt: float) -> void:
	if OS.get_environment("GOD") != "":
		php = pmaxhp
	var key := "%d%s" % [floor_no, mode]
	if al_fl.is_empty() or al_fl[-1] != key:
		al_fl.append(key)
	if ppos.distance_to(al_p) > 1.0 or kills != al_k:
		al_p = ppos
		al_k = kills
		al_idle = 0.0
	else:
		al_idle += dt
		al_max = maxf(al_max, al_idle)
		if al_idle > 3.0:
			al_sum += dt
	al_t += dt
	al_pr -= dt
	if al_pr <= 0.0:
		al_pr = 30.0
		if OS.get_environment("TLOG") != "":
			print("ALOG TAC ", tac.stat, " php=%d dead=%d dmgin=%d" % [int(php), tl_dead, int(tl_in)])
		print("ALOG t=%.0f am=%d fl=%s p=(%.0f,%.0f) vil=%s kills=%d open=%d idle=%.0f maxidle=%.0f stop=%.0f%% boss=%s %s" % [al_t, auto_mode, ">".join(al_fl), ppos.x, ppos.y, _in_village(), kills, chests_n, al_idle, al_max, 100.0 * al_sum / al_t, "none" if boss.is_empty() else ("%s d=%.0f hp=%.0f" % [boss["alive"], Vector2(boss["p"]).distance_to(ppos), boss["hp"]]), au_note + (" tgt=%d ty=%s d=%.1f hp=%.0f tt=%.1f see=%s mp=%.0f/%.0f wt=%s st=%.1f" % [au_tid, mon_types[e_type[au_tid]], e_pos[au_tid].distance_to(ppos), e_hp[au_tid], au_tt, _los(ppos, e_pos[au_tid]), pmp, pmaxmp, pst.get("wt"), au_st] if au_tid >= 0 else "")])

func _run_script() -> void:
	if testing and OS.get_environment("ALOG") != "":
		_auto_log(get_process_delta_time())
	if tg_on:
		_t_goto()
	if testing and not mact.is_empty():
		mdbg_t -= get_process_delta_time()
		if mdbg_t <= 0.0:
			mdbg_t = 1.0
			if t_total < 2.0 and OS.get_environment("MAPDUMP") != "":
				var cx := int(ppos.x)
				var cy := int(ppos.y)
				for yy in range(cy - 22, cy + 23):
					var ln := ""
					for xx in range(cx - 30, cx + 31):
						ln += ("@" if xx == cx and yy == cy else ("." if map[yy * MW + xx] == 1 else "#"))
					print("MAP ", ln)
			var ds := []
			var bad := 0
			for m in mact:
				ds.append("%.1f" % Vector2(m["p"]).distance_to(ppos))
				if not _merc_ok(m["p"]):
					bad += 1
			print("MDBG t=%.0f p=(%.1f,%.1f) d=%s bad=%d tp=%d" % [t_total, ppos.x, ppos.y, ",".join(ds), bad, mtp])
	if script_actions == "":
		return
	for part in script_actions.split(";"):
		if _script_done.has(part):
			continue
		var f := part.split(":")
		if f.size() < 3 or t_total < float(f[0]):
			continue
		_script_done[part] = true
		var xy := f[2].split(",")
		var tgt := ppos + (Vector2(float(xy[0]), float(xy[1])) if xy.size() > 1 else Vector2(1, 0))
		match f[1]:
			"move":
				ptarget = tgt
				moving = true
				atk_target = -1
			"tgt":
				var bd := 99.0
				for ti2 in query(ppos, 14.0):
					if e_alive[ti2] == 1 and e_pos[ti2].distance_to(ppos) < bd:
						bd = e_pos[ti2].distance_to(ppos)
						atk_target = ti2
				if atk_target >= 0:
					e_hp[atk_target] *= 0.6
			"goto": tg_on = true
			"te":
				# いちばん近い敵の胴体を指でタップする
				var nb := 99.0
				var np := ppos
				for ti4 in query(ppos, 12.0):
					var nd: float = e_pos[ti4].distance_to(ppos)
					if nd < nb and nd > 2.0 and e_alive[ti4] == 1 and _los(ppos, e_pos[ti4]):
						nb = nd
						np = e_pos[ti4]
				var npx := get_canvas_transform() * (iso(np) + Vector2(0, -36.0))
				for pr_ in [true, false]:
					var te_ := InputEventScreenTouch.new()
					te_.index = 0
					te_.position = get_viewport().get_screen_transform() * npx
					te_.pressed = pr_
					Input.parse_input_event(te_)
				print("TOUCH te px=%s d=%.1f" % [npx, nb])
			"td", "tu", "tm":
				# 指の操作：番号,x,y（マイナスは右端・下端から数える）
				var tv := get_viewport().get_visible_rect().size
				var tpx := Vector2(float(xy[1]), float(xy[2]))
				if tpx.x < 0.0: tpx.x += tv.x
				if tpx.y < 0.0: tpx.y += tv.y
				var sp_ := get_viewport().get_screen_transform() * tpx
				if f[1] == "tm":
					var dg := InputEventScreenDrag.new()
					dg.index = int(xy[0])
					dg.position = sp_
					Input.parse_input_event(dg)
				else:
					var tt_ := InputEventScreenTouch.new()
					tt_.index = int(xy[0])
					tt_.position = sp_
					tt_.pressed = f[1] == "td"
					Input.parse_input_event(tt_)
				print("TOUCH %s %s px=%s" % [f[1], f[2], tpx])
			"key":
				var ke := InputEventKey.new()
				ke.keycode = int(xy[0]) as Key
				ke.physical_keycode = ke.keycode
				ke.pressed = xy[1] == "1"
				Input.parse_input_event(ke)
				print("KEY %s ppos=%s" % [f[2], ppos])
			"btn":
				var be := InputEventMouseButton.new()
				be.button_index = int(xy[0]) as MouseButton
				be.pressed = xy[1] == "1"
				be.shift_pressed = xy.size() > 2
				be.position = get_viewport().get_mouse_position()
				be.global_position = be.position
				Input.parse_input_event(be)
				print("BTN %s ppos=%s mp=%.0f zoom=%s" % [f[2], ppos, pmp, cam.zoom])
			"press", "release", "epress":
				# 実際のマウス操作を再現する（press=地面を押す epress=近くの敵の胴体を押す release=離す）
				var wpos := tgt
				var oy := 0.0
				if f[1] == "epress":
					var ebd := 99.0
					for ti3 in query(ppos, 12.0):
						var ed: float = e_pos[ti3].distance_to(ppos)
						if ed < ebd and ed > 2.5 and _los(ppos, e_pos[ti3]):
							ebd = ed
							wpos = e_pos[ti3]
							oy = -40.0
				var sp := get_viewport().get_canvas_transform() * (iso(wpos) + Vector2(0, oy))
				var wsp: Vector2 = get_viewport().get_screen_transform() * sp
				Input.warp_mouse(sp)
				var mb := InputEventMouseButton.new()
				mb.button_index = MOUSE_BUTTON_LEFT
				mb.pressed = f[1] != "release"
				mb.position = wsp
				mb.global_position = wsp
				Input.parse_input_event(mb)
				print("INPUT %s t=%.1f ppos=%s -> %s" % [f[1], t_total, ppos, wpos])
			"info":
				print("INFO ui=%s cloud=%s page=%s st=%s" % [ph.key(), cloud != null and cloud.is_open(), cloud.page if cloud != null else "", cloud.status if cloud != null else ""])
				print("INFO am=%d note=%s man=%s" % [auto_mode, au_note, au_man])
				if atk_target >= 0 and atk_target < e_pos.size():
					print("INFO  tgt hp=%.0f alive=%d dist=%.2f los=%s type=%s" % [e_hp[atk_target], e_alive[atk_target], e_pos[atk_target].distance_to(ppos), _los(ppos, e_pos[atk_target]), e_type[atk_target]])
				print("INFO mp=%.0f zoom=%.2f " % [pmp, cam.zoom.x], "t=%.1f ppos=%s moving=%s tgt=%d once=%s kills=%d hover=%d" % [t_total, ppos, moving, atk_target, atk_once, kills, hover_e])
			"skill0": use_skill(0, tgt)
			"right":
				sk_right = String(xy[0]) if xy.size() > 0 else sk_right
				_class_skills()
				cds = [0.0, 0.0, 0.0]
			"skill1": use_skill(1, tgt)
			"skill2": use_skill(2, tgt)

func _pickup() -> void:
	var i := ground.size() - 1
	while i >= 0:
		if ground[i]["p"].distance_to(ppos) < 1.4:
			var git: Dictionary = ground[i]["item"]
			if bag_put(git):
				sfx("pick")
				if ["unique", "set", "elite", "class"].has(String(git.get("rar", ""))) and snd != null:
					snd.jingle()
				ground.remove_at(i)
				picks += 1
				wu.cq_item(git)
		i -= 1

# --- 持ち物画面のレイアウト（Hud と入力処理で共通） ---
func inv_panel() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - 390.0, 92.0, 780.0, 500.0)

func eq_rect(slot: String) -> Rect2:
	var o := inv_panel().position
	if slot == "altw":
		return Rect2(o.x + 150.0, o.y + 398.0, 40.0, 40.0)
	if slot == "alts":
		return Rect2(o.x + 196.0, o.y + 398.0, 40.0, 40.0)
	var li := DOLL_L.find(slot)
	if li >= 0:
		return Rect2(o.x + 16.0, o.y + 76.0 + float(li) * 62.0, 50.0, 50.0)
	return Rect2(o.x + 320.0, o.y + 76.0 + float(maxi(0, DOLL_R.find(slot))) * 62.0, 50.0, 50.0)

## 持ち物の欄（いまのページの k 番目）
func bag_rect(k: int) -> Rect2:
	var o := inv_panel().position + Vector2(398.0, 96.0)
	return Rect2(o + Vector2(float(k % BAG_COLS) * 37.0, float(k / BAG_COLS) * 37.0), Vector2(34.0, 34.0))

func bag_tab(k: int) -> Rect2:
	var o := inv_panel().position
	return Rect2(o.x + 470.0 + float(k) * 34.0, o.y + 62.0, 30.0, 24.0)

func bag_sort_btn() -> Rect2:
	var o := inv_panel().position
	return Rect2(o.x + 650.0, o.y + 62.0, 54.0, 24.0)

func stash_rect(k: int) -> Rect2:
	var o := inv_panel().position + Vector2(12.0, 96.0)
	return Rect2(o + Vector2(float(k % 10) * 37.0, float(k / 10) * 37.0), Vector2(34.0, 34.0))

func stash_tab(k: int) -> Rect2:
	var o := inv_panel().position
	return Rect2(o.x + 150.0 + float(k) * 34.0, o.y + 62.0, 30.0, 24.0)

func tidy_btn() -> Rect2:
	var o := inv_panel().position
	return Rect2(o.x + 392.0, o.y + 14.0, 120.0, 30.0)

func best_btn() -> Rect2:
	var o := inv_panel().position
	return Rect2(o.x + 130.0, o.y + 14.0, 110.0, 26.0)

func eq_get(slot: String):
	if slot == "altw":
		return alt.get("weapon", null)
	if slot == "alts":
		return alt.get("shield", null)
	return eq.get(slot, null)

func eq_set(slot: String, v) -> void:
	var d: Dictionary = alt if (slot == "altw" or slot == "alts") else eq
	var k := "weapon" if slot == "altw" else ("shield" if slot == "alts" else slot)
	if v == null:
		d.erase(k)
	else:
		d[k] = v

func say(t: String, sec: float = 2.5, k: String = "") -> void:
	msg_k = k
	msg_text = t
	msg_t = sec

## PCでも、スマホと同じ大きな画面を使うもの
func shared_ui() -> bool:
	return ura_open or smith_open or merc_open or page != "" or (title_open and title_pick)

func can_equip(it: Dictionary) -> bool:
	return not Items.broken(it) and plvl >= int(it.get("reqLv", 1)) and p_str >= int(it.get("reqStr", 0)) and (String(it.get("cls", "")) == "" or String(it.get("cls", "")) == cls)

func slot_for(it: Dictionary, to_alt: bool) -> String:
	var sl: String = it["slot"]
	if to_alt and sl == "weapon":
		return "altw"
	if to_alt and sl == "shield":
		return "alts"
	if sl == "ring":
		return "ring" if not eq.has("ring") else ("ring2" if not eq.has("ring2") else "ring")
	return sl

## 装備の強さの点数（ブラウザ版 itScore：職に合う効果は1.7倍、武器ダメージと防御は1.4倍）
func it_score(it) -> float:
	if it == null:
		return 0.0
	var st := {}
	if String(it.get("slot", "")) == "weapon" and it.has("min"):
		st["dmg"] = (float(it["min"]) + float(it["max"])) / 2.0
	if it.has("def"):
		st["def"] = float(it["def"])
	if it.has("blk"):
		st["blk"] = float(it["blk"])
	for src in [it.get("imp", {}), it.get("mods", {})]:
		for k in src:
			st[k] = float(st.get(k, 0.0)) + float(src[k])
	var cp: Array = CLSP.get(cls, [])
	var t := 0.0
	for k in st:
		var ref := 30.0 if k == "dmg" else (20.0 if (k == "def" or k == "blk") else ((float(MODR[k][0]) + float(MODR[k][1])) / 2.0 if MODR.has(k) else 10.0))
		var w := 1.4 if (k == "dmg" or k == "def") else (1.7 if cp.has(k) else 1.0)
		t += w * float(st[k]) / ref
	return t

func equip_from_bag(i: int, to_alt: bool = false) -> void:
	var it = bag[i]
	if it == null:
		return
	if it.get("tp", false):
		use_portal()
		return
	if not Items.SLOTS.has(String(it["slot"])):
		return
	if plvl < int(it.get("reqLv", 1)):
		msg_text = "レベルが足りない（必要レベル %d）" % int(it["reqLv"])
		msg_t = 2.0
		return
	if p_str < int(it.get("reqStr", 0)):
		msg_text = "筋力が足りない（必要筋力 %d）" % int(it["reqStr"])
		msg_t = 2.0
		return
	if Items.broken(it):
		say("壊れている。鍛冶屋で直せば使える")
		return
	if not can_equip(it):
		msg_text = "この職業では装備できない"
		msg_t = 2.0
		return
	var slot := slot_for(it, to_alt)
	var old = eq_get(slot)
	eq_set(slot, it)
	bag[i] = old
	sfx("equip")
	recalc()

func unequip(slot: String) -> void:
	var it = eq_get(slot)
	if it == null:
		return
	var k := bag.find(null)
	if k < 0:
		msg_text = "持ち物がいっぱいだ"
		msg_t = 1.5
		return
	bag[k] = it
	eq_set(slot, null)
	recalc()

## 武器セットの切替（X）：武器と盾を予備と入れ替える
func swap_weapons() -> void:
	if not alt.has("weapon") and not alt.has("shield"):
		msg_text = "予備の武器がない（持ち物で Shift+クリックで予備に装備）"
		msg_t = 2.5
		return
	var w = eq.get("weapon", null)
	var sh = eq.get("shield", null)
	eq_set("weapon", alt.get("weapon", null))
	eq_set("shield", alt.get("shield", null))
	eq_set("altw", w)
	eq_set("alts", sh)
	sw ^= 1
	recalc()
	_class_skills()
	cds[0] = maxf(cds[0], 0.25)
	msg_text = "武器セット %s に切替%s" % ["II" if sw == 1 else "I", ("：" + String(eq["weapon"]["name"])) if eq.has("weapon") else "：素手"]
	msg_t = 2.0
	sfx("equip")
	add_ring(ppos, 1.2, 0.25, Color(1.0, 0.92, 0.75))

## 組み合わせ全体の強さ [総合, 攻め, 守り]。実際の戦いと同じ式（命中・会心・速さ・軽減・耐性・セット効果）で比べる
const CASTW := {"mage": 0.92, "healer": 0.8, "necromancer": 0.92, "warlock": 0.92, "onmyoji": 0.92, "ninja": 0.35, "assassin": 0.1}
func build_power(e: Dictionary) -> Array:
	var t: Dictionary = Items.totals(e)
	_skill_mods(t)
	var C: Dictionary = CLS.get(cls, CLS["warrior"])
	var g := func(k: String) -> float: return float(t.get(k, 0.0))
	var s_str: float = float(int(C["st"][0]) + bonus_str) + g.call("str")
	var s_dex: float = float(int(C["st"][1]) + bonus_dex) + g.call("dex")
	var s_vit: float = float(int(C["st"][2]) + bonus_vit) + g.call("vit")
	var s_ene: float = float(int(C["st"][3]) + bonus_ene) + g.call("ene")
	var wt: String = t["wt"]
	var rg: bool = wt == "bow" or wt == "xbow"
	var lv := float(plvl)
	var sk: float = 1.0 + 0.055 * g.call("allSk")
	# 攻め：通常攻撃・武器の技
	var ed: float = g.call("ed") + (s_dex if rg else s_str) * 0.5 + (g.call("bowP") if rg else g.call("meleeP"))
	var av: float = (float(t["wMin"]) + float(t["wMax"])) * 0.5 + g.call("addDmg")
	var ar: float = s_dex * 4.0 + lv * 4.0 + g.call("ar")
	var hit := clampf(1.2 * ar / (ar + 20.0 * (1.0 + lv * 0.07)), 0.05, 0.95)
	var cr: float = clampf(g.call("crit"), 0.0, 100.0) / 100.0
	var spd: float = 1.0 + g.call("aspd") / 100.0
	var ph: float = (av * (1.0 + ed / 100.0) * (1.0 + cr * (1.0 + g.call("critDmg") / 100.0)) * hit + g.call("fireDmg")) * spd * sk
	# 攻め：魔法の技
	var el: float = (g.call("fireP") + g.call("coldP") + g.call("lightP")) / 3.0
	var ms: float = (1.0 + (g.call("spellP") + s_ene * 0.3) / 100.0) * (1.0 + el / 100.0) * (1.0 + 0.7 * g.call("fcr") / 100.0) * sk * (1.0 + 0.002 * g.call("mp") + 0.02 * g.call("mregen"))
	if cls == "healer":
		ms *= 1.0 + 0.3 * g.call("healP") / 100.0
	var cw: float = CASTW.get(cls, 0.0)
	var off: float = (1.0 - cw) * log(maxf(ph, 1.0)) + cw * log(maxf(ms, 0.1) * 40.0)
	# 守り
	var hp: float = float(C["hp0"]) + s_vit * float(C["hpV"]) + (lv - 1.0) * float(C["hpL"]) + g.call("hp")
	var df: float = (s_dex * 0.25 + float(t["armor"]) + g.call("def")) * (1.0 + g.call("defP") / 100.0)
	var ea: float = 45.0 * (1.0 + lv * 0.06)
	var tk := clampf(1.2 * ea / (ea + df), 0.05, 0.95)
	var blk: float = minf(75.0, float(t["blk"]) + g.call("block")) if float(t["blk"]) + g.call("block") > 0.0 else 0.0
	tk *= (1.0 - blk / 100.0) * (1.0 - minf(60.0, g.call("dodge")) / 100.0) * (1.0 - minf(60.0, g.call("dmgRed")) / 100.0)
	var rs := 0.0
	for k in ["fres", "cres", "lres"]:
		rs += 1.0 - clampf(g.call(k) + g.call("allres") + float(DRESP[diff]), -100.0, 75.0) / 100.0
	var dfn: float = log(hp / (0.6 * tk + 0.4 * rs / 3.0) * (1.0 + 0.025 * g.call("ls") * (1.0 - cw) + 0.012 * g.call("regen") + 0.001 * g.call("thorns")))
	var ut: float = 0.10 * minf(g.call("mspd"), 60.0) / 100.0 + 0.02 * g.call("mf") / 100.0 + 0.02 * g.call("xpP") / 100.0
	return [0.58 * off + 0.42 * dfn + ut, off, dfn]

func _hi_rar(it) -> bool:
	return it is Dictionary and ["elite", "unique", "set", "class"].has(String(it.get("rar", "")))

## これに替えると、どれだけ強くなるか [総合, 攻め, 守り]（割合。0.1＝1割）
func swap_gain(it: Dictionary, slot: String = "") -> Array:
	var sls: Array = [slot] if slot != "" else (["ring", "ring2"] if String(it["slot"]) == "ring" else [String(it["slot"])])
	var b0 := build_power(eq)
	var best := [-9.0, 0.0, 0.0]
	for sl in sls:
		var e := eq.duplicate()
		e[sl] = it
		var b := build_power(e)
		if b[0] - b0[0] > best[0]:
			best = [b[0] - b0[0], b[1] - b0[1], b[2] - b0[2]]
	return [exp(best[0]) - 1.0, exp(best[1]) - 1.0, exp(best[2]) - 1.0]

var ab_key := 0
var gain_c := {}
## 説明文に出す一行（同じ品なら計算を使い回す）
func gain_text(it: Dictionary) -> String:
	if not Items.SLOTS.has(String(it.get("slot", ""))) or not can_equip(it):
		return ""
	for sl in eq:
		if is_same(eq[sl], it):
			return ""
	var key := hash([it.get("id", 0), it["name"], it["mods"], plvl, bonus_str, bonus_dex, eq.values().map(func(x): return [x["name"], x["mods"]])])
	if int(gain_c.get("k", 0)) != key:
		var g := swap_gain(it)
		gain_c = {"k": key, "t": "替えると　攻め %+d%%　守り %+d%%　総合 %+d%%" % [int(round(g[1] * 100.0)), int(round(g[2] * 100.0)), int(round(g[0] * 100.0))]}
	return gain_c["t"]

## 最強装備：装備中・持ち物・倉庫から、組み合わせ全体がいちばん強くなるように着替える。
## ユニークやセットは、それより下の品がはっきり強い（12%以上）ときだけ替える
func auto_best(quiet: bool = false) -> void:
	var pref: Array = Items.D.CLS[cls]["pref"] if Items.D.CLS.has(cls) else []
	var by := {}
	var ids: Array = [plvl, cls, bonus_str, bonus_dex, bonus_vit, bonus_ene]
	var worn: Array = eq.values()
	var addc := func(it, w: bool) -> void:
		if it == null or it.get("tp", false) or not Items.SLOTS.has(String(it.get("slot", ""))):
			return
		ids.append([it.get("id", 0), it["name"], Items.broken(it)])
		if not (can_equip(it) or (w and not Items.broken(it))):
			return
		var sl := String(it["slot"])
		if not by.has(sl):
			by[sl] = []
		by[sl].append(it)
	for it in worn:
		addc.call(it, true)
	for it in bag:
		addc.call(it, false)
	for it in stash:
		addc.call(it, false)
	var key := hash(ids)
	if quiet and key == ab_key:
		return
	# 職に合う武器があれば、それだけから選ぶ
	if pref.size() > 0 and by.has("weapon"):
		var pw: Array = by["weapon"].filter(func(x): return pref.has(String(x.get("t", ""))))
		if pw.size() > 0:
			by["weapon"] = pw
	# 候補を絞る：ユニーク以上は全部、ほかは点数の高い10個
	for sl in by:
		var arr: Array = by[sl]
		if arr.size() > 12:
			var hi: Array = arr.filter(func(x): return _hi_rar(x) or worn.has(x))
			var lo: Array = arr.filter(func(x): return not (_hi_rar(x) or worn.has(x)))
			lo.sort_custom(func(a, b): return it_score(a) > it_score(b))
			if hi.size() > 30:
				hi.sort_custom(func(a, b): return (worn.has(a) and not worn.has(b)) or (worn.has(a) == worn.has(b) and it_score(a) > it_score(b)))
				hi = hi.slice(0, 30)
			by[sl] = hi + lo.slice(0, 10)
	var starts: Array = [eq.duplicate()]
	if not quiet:
		# セットがそろうなら、その形からも試す
		var sc := {}
		for sl in by:
			for it in by[sl]:
				var sid := String(it.get("set", ""))
				if sid != "":
					if not sc.has(sid):
						sc[sid] = {}
					if not sc[sid].has(sl):
						sc[sid][sl] = it
		for sid in sc:
			if sc[sid].size() >= 2:
				var e := eq.duplicate()
				for sl in sc[sid]:
					e[sl] = sc[sid][sl]
				starts.append(e)
		starts.append({})
	var tgt := {}
	var bestp := -1.0e9
	for st in starts:
		var e: Dictionary = st
		var p: float = build_power(e)[0]
		for pass_n in 4:
			var ch := false
			for sl in EQ_ALL:
				var cur = e.get(sl, null)
				var cp := p
				var nb = cur
				for it in by.get("ring" if sl == "ring2" else sl, []):
					if is_same(it, cur) or (sl == "ring" and is_same(e.get("ring2"), it)) or (sl == "ring2" and is_same(e.get("ring"), it)):
						continue
					if sl == "shield" and not _off_ok(e.get("weapon"), it, pref):
						continue
					var keep = e.get(sl, null)
					e[sl] = it
					var q: float = build_power(e)[0]
					if keep == null:
						e.erase(sl)
					else:
						e[sl] = keep
					# 装備中のユニーク・セットを、格下に替えるときは、はっきり強いときだけ
					var need := 0.0005
					if _hi_rar(cur) and not _hi_rar(it):
						need = 0.113
					if _hi_rar(it) and cur != null and not _hi_rar(cur):
						need = -0.113 if is_same(nb, cur) else 0.0005
					if q > cp + need:
						cp = q
						nb = it
				if nb != null and not is_same(nb, cur):
					e[sl] = nb
					p = build_power(e)[0]
					ch = true
			if not ch:
				break
		# 副手が武器に合わなくなっていたら外す
		if e.has("shield") and not _off_ok(e.get("weapon"), e["shield"], pref):
			e.erase("shield")
			p = build_power(e)[0]
		var hn := 0
		for sl in e:
			hn += 1 if _hi_rar(e[sl]) else 0
		if p + 0.04 * float(hn) > bestp + 0.0005:
			bestp = p + 0.04 * float(hn)
			tgt = e.duplicate()
	for sl in EQ_ALL:
		if not tgt.has(sl):
			tgt[sl] = null
	var pow0 := build_power(eq)
	var prev := eq.duplicate()
	var n := _wear(tgt)
	if quiet and n == 0:
		return
	if n > 0 and not quiet:
		ab_prev = prev
		ab_t = t_total
	recalc()
	_class_skills()
	sfx("equip")
	var ks: Array = [plvl, cls, bonus_str, bonus_dex, bonus_vit, bonus_ene]
	for it in eq.values() + bag + stash:
		if it != null and not it.get("tp", false) and Items.SLOTS.has(String(it.get("slot", ""))):
			ks.append([it.get("id", 0), it["name"], Items.broken(it)])
	ab_key = hash(ks)
	if quiet and n == 0:
		return
	var pow1 := build_power(eq)
	msg_text = "最強装備に変更した（%dか所）　攻め %+d%%　守り %+d%%" % [n, int(round((exp(pow1[1] - pow0[1]) - 1.0) * 100.0)), int(round((exp(pow1[2] - pow0[2]) - 1.0) * 100.0))] if n > 0 else "今の装備が、いちばん強い組み合わせです"
	msg_t = 4.0

var ab_t := -99.0
## 着替えてから30秒は、同じボタンで元に戻せる
func can_undo() -> bool:
	return not ab_prev.is_empty() and t_total - ab_t < 30.0

var ab_prev := {}          # 「最強装備」を押す前の装備
## 指定の組み合わせに着替える。外した品は持ち物・倉庫へ
func _wear(tgt: Dictionary) -> int:
	var limbo: Array = []
	var n := 0
	for sl in EQ_ALL:
		var cur = eq.get(sl, null)
		if cur != null and not is_same(cur, tgt[sl]):
			limbo.append(cur)
			eq.erase(sl)
	for sl in EQ_ALL:
		var nw = tgt[sl]
		if nw == null or (eq.has(sl) and is_same(eq[sl], nw)):
			continue
		var found := false
		for bi in bag.size():
			if bag[bi] != null and is_same(bag[bi], nw):
				bag[bi] = null
				found = true
				break
		if not found:
			for si in stash.size():
				if stash[si] != null and is_same(stash[si], nw):
					stash[si] = null
					found = true
					break
		if not found:
			for li in limbo.size():
				if is_same(limbo[li], nw):
					limbo.remove_at(li)
					break
		eq[sl] = nw
		n += 1
	for it in limbo:
		var k := bag.find(null)
		if k >= 0:
			bag[k] = it
		elif stash.find(null) >= 0:
			stash[stash.find(null)] = it
		else:
			ground.append({"p": ppos, "item": it})
	return n

## 「最強装備」を押す前の装備に戻す
func undo_best() -> void:
	if ab_prev.is_empty():
		return
	var tgt := {}
	var have: Array = eq.values() + bag + stash
	for sl in EQ_ALL:
		tgt[sl] = eq.get(sl, null)
		for it in have:
			if it != null and ab_prev.has(sl) and is_same(it, ab_prev[sl]):
				tgt[sl] = it
	# 同じ品が2か所に入らないようにする
	for sl in EQ_ALL:
		for s2 in EQ_ALL:
			if sl != s2 and tgt[sl] != null and is_same(tgt[sl], tgt[s2]):
				if ab_prev.get(sl) != null and is_same(ab_prev[sl], tgt[sl]):
					tgt[s2] = null
				else:
					tgt[sl] = null
	ab_prev = {}
	_wear(tgt)
	recalc()
	_class_skills()
	sfx("equip")
	say("前の装備に戻した", 3.0)

## 副手が武器と合うか（弓には矢筒、杖には宝珠、忍者は手裏剣など）
func _off_ok(w, it: Dictionary, pref: Array) -> bool:
	var ot := String(it.get("t", ""))
	for pw in pref:
		if pw in ["shuri", "charm"] and ot == pw:
			return true
	var wt := String(w.get("t", "")) if w is Dictionary else ""
	return ot == ("quiver" if Items.D.RANGED_T.has(wt) else ("orb" if Items.D.MAGIC_T.has(wt) else "shield"))

## 整理：レア度の高い順（同じなら点数順）に詰める
func bag_sort(arr: Array) -> void:
	if is_same(arr, bag):
		bag_stack()
	var its: Array = []
	for it in arr:
		if it != null:
			its.append(it)
	var ord := ["elite", "unique", "set", "class", "rare", "magic", "normal"]
	its.sort_custom(func(a, b):
		var ra := ord.find(String(a.get("rar", "normal")))
		var rb := ord.find(String(b.get("rar", "normal")))
		if a.get("tp", false) != b.get("tp", false):
			return a.get("tp", false)
		return ra < rb if ra != rb else it_score(a) > it_score(b))
	for k in arr.size():
		arr[k] = its[k] if k < its.size() else null

## 売る：金貨を受け取り、買い戻しの一覧に載せる（最大30個・48時間）
func sell_bag(i: int) -> void:
	var it = bag[i]
	if it == null or it.get("tp", false):
		return
	var pr := sell_price(it)
	gold += pr
	bag[i] = null
	sold.push_front({"it": it, "p": pr, "t": int(Time.get_unix_time_from_system())})
	if sold.size() > 30:
		sold.resize(30)
	sfx("gold")

func _bb_prune() -> void:
	var now := int(Time.get_unix_time_from_system())
	var keep: Array = []
	for r in sold:
		if r is Dictionary and r.has("it") and now - int(r.get("t", 0)) < 48 * 3600:
			keep.append(r)
	sold = keep

func shop_list() -> Array:
	if not shop_bb:
		return shop_stock
	var out: Array = []
	for k in mini(10, sold.size()):
		out.append(sold[k]["it"])
	return out

func shop_price(i: int) -> int:
	if shop_bb:
		return int(sold[i]["p"])
	return sell_price(shop_stock[i]) * 4

func bb_button() -> Rect2:
	var pr := shop_panel()
	return Rect2(pr.position.x + 8.0, pr.position.y + 306.0, 110.0, 22.0)

func cloud_button() -> Rect2:
	return _mrect(4)

func acfg_btn() -> Rect2:
	return _mrect(5)

func ura_btn() -> Rect2:
	return _mrect(6) if ura else Rect2(-1000.0, -1000.0, 1.0, 1.0)

func inv_button() -> Rect2:
	return _mrect(0)

func _inv_mouse(ev: InputEventMouseButton) -> bool:
	# true を返したらクリックは持ち物画面が処理した
	var p := ev.position
	if cloud != null and cloud.is_open():
		return false
	if ham_btn().has_point(p):
		menu_open = not menu_open
		return true
	if menu_open and not menu_panel().has_point(p):
		menu_open = false
	if ura_btn().has_point(p):
		menu_open = false
		ura_open = true
		moving = false
		hold_l = false
		return true
	if cloud != null and cloud_button().has_point(p):
		menu_open = false
		cloud.toggle()
		return true
	if wp_open:
		_wp_mouse(p)
		return true
	if char_button().has_point(p):
		menu_open = false
		char_open = not char_open
		if char_open:
			inv_open = false
			quest_open = false
			shop_open = false
		return true
	if char_open:
		_char_mouse(p, ev.button_index == MOUSE_BUTTON_RIGHT)
		return true
	if ev.button_index == MOUSE_BUTTON_LEFT and _hud_tap(p):
		return true
	if shop_open and sell_button().has_point(p):
		sell_mode = not sell_mode
		return true
	if shop_open and _shop_mouse(p):
		return true
	if quest_open:
		_quest_mouse(p)
		if ev.button_index == MOUSE_BUTTON_LEFT:
			return true
	if inv_button().has_point(p):
		menu_open = false
		inv_open = not inv_open
		if inv_open:
			quest_open = false
		return true
	if not inv_open:
		return false
	var left: bool = ev.button_index == MOUSE_BUTTON_LEFT
	for t in 5:
		if bag_tab(t).has_point(p):
			bag_page = t
			return true
		if stash_open and stash_tab(t).has_point(p):
			st_page = t
			return true
	if bag_sort_btn().has_point(p):
		bag_sort(bag)
		sfx("equip")
		return true
	for k in BAG_PG:
		if bag_rect(k).has_point(p):
			var bi := bag_page * BAG_PG + k
			if bag[bi] == null:
				return true
			if stash_open:
				var si := stash.find(null)
				if si < 0:
					msg_text = "倉庫がいっぱいだ"
					msg_t = 1.5
				elif not bag[bi].get("tp", false):
					stash[si] = bag[bi]
					bag[bi] = null
					sfx("equip")
			elif shop_open and (sell_mode or not left):
				sell_bag(bi)
			elif left:
				equip_from_bag(bi, Input.is_key_pressed(KEY_SHIFT))
			else:
				# 捨てる：足元に落とす
				drop_bag(bi)
			return true
	if stash_open:
		for k in BAG_PG:
			if stash_rect(k).has_point(p):
				var si2 := st_page * BAG_PG + k
				if stash[si2] != null:
					var bk := bag.find(null)
					if bk < 0:
						msg_text = "持ち物がいっぱいだ"
						msg_t = 1.5
					else:
						bag[bk] = stash[si2]
						stash[si2] = null
						sfx("equip")
				return true
	else:
		if best_btn().has_point(p):
			if can_undo():
				undo_best()
			else:
				auto_best()
			return true
		if tidy_btn().has_point(p):
			bag_tidy(false)
			return true
		for s in EQ_ALL + ["altw", "alts"]:
			if eq_rect(s).has_point(p):
				unequip(s)
				return true
	return inv_panel().has_point(p)

## 捨てる：足元に落とす
func drop_bag(bi: int) -> void:
	if bag[bi] == null:
		return
	if bag[bi].get("tp", false):
		bag_take1(bi)      # 巻物は1枚ずつ捨てる（まちがえて全部なくさないため）
		return
	ground.append({"p": ppos + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(0.3, 0.8)), "item": bag[bi]})
	bag[bi] = null

func stash_put(bi: int) -> void:
	var si := stash.find(null)
	if si < 0:
		msg_text = "倉庫がいっぱいだ"
		msg_t = 1.5
	elif bag[bi] != null and not bag[bi].get("tp", false):
		stash[si] = bag[bi]
		bag[bi] = null

func stash_take(si: int) -> void:
	var bk := bag.find(null)
	if bk < 0:
		msg_text = "持ち物がいっぱいだ"
		msg_t = 1.5
	else:
		bag[bk] = stash[si]
		stash[si] = null

func _alive() -> int:
	var n := 0
	for i in e_count:
		n += e_alive[i]
	return n

func _update_player(dt: float) -> void:
	if not p_pull.is_empty():
		# 鎖で敵の手前まで引きずられる
		var pi2: int = p_pull["i"]
		p_pull["t"] = float(p_pull["t"]) - dt
		var pto: Vector2 = (boss["p"] if (not boss.is_empty() and boss["alive"]) else ppos) if pi2 < 0 else e_pos[pi2]
		if (pi2 >= 0 and e_alive[pi2] == 0) or float(p_pull["t"]) <= 0.0 or pto.distance_to(ppos) < (2.0 if pi2 < 0 else 1.3):
			p_pull = {}
		else:
			var pd := (pto - ppos).normalized() * 9.0 * dt
			if walkable(ppos.x + pd.x, ppos.y):
				ppos.x += pd.x
			if walkable(ppos.x, ppos.y + pd.y):
				ppos.y += pd.y
			moving = false
			return
	if p_freeze > 0.0:
		return
	if leap_t <= 0.0 and not walkable(ppos.x, ppos.y):
		# 壁や木の中に入ってしまったら、いちばん近い歩ける所へ戻す
		for ur in range(1, 14):
			for ua in 16:
				var uq := ppos + Vector2.from_angle(float(ua) / 16.0 * TAU) * float(ur) * 0.5
				if walkable(uq.x, uq.y):
					ppos = Vector2(floor(uq.x) + 0.5, floor(uq.y) + 0.5)
					ptarget = ppos
					nav.clear()
					return
	if leap_t > 0.0:
		leap_t -= dt
		var u := 1.0 - maxf(leap_t, 0.0) / 0.28
		ppos = leap_from.lerp(leap_to, u)
		if leap_t <= 0.0:
			ppos = leap_to
			ptarget = ppos
			if leap_wm > 0.0:
				for li in query(ppos, 2.6):
					strike(li, leap_wm, 1.0)
				_strike_others(ppos, 2.2, leap_wm)
				add_ring(ppos, 2.2, 0.4, Color(1.0, 0.86, 0.55))
				shake = maxf(shake, 0.12)
				leap_wm = 0.0
			else:
				var sk: Dictionary = skills[2]
				hit_circle(ppos, sk["r"], sk["dmg"])
				add_ring(ppos, sk["r"], 0.4, sk["col"])
		return
	if not moving:
		return
	if not nav.is_empty():
		if ptarget != nav_pt:
			nav.clear()      # 別の操作（オート・技など）が行き先を変えた
		else:
			_nav_step()
	var d := ptarget - ppos
	var l := d.length()
	if l < (0.1 if nav.size() <= 1 else 0.02):
		if nav.size() > 1:
			nav.remove_at(0)
		else:
			nav.clear()
			moving = false
		return
	last_dir = d / l
	face = face_of(ppos, d / l)
	var step := minf(l, 5.5 * (1.0 + float(pst.get("mspd", 0.0)) / 100.0) * (0.5 if p_slow > 0.0 else 1.0) * (1.4 if float(ev3t["horse"]) > 0.0 else 1.0) * dt)
	var p0 := ppos
	var nx := ppos + d / l * step
	var B := 0.2
	if walkable(nx.x + signf(d.x) * B, ppos.y) or not walkable(ppos.x + signf(d.x) * B * 0.5, ppos.y) and walkable(nx.x, ppos.y):
		ppos.x = nx.x
	if walkable(ppos.x, nx.y + signf(d.y) * B) or not walkable(ppos.x, ppos.y + signf(d.y) * B * 0.5) and walkable(ppos.x, nx.y):
		ppos.y = nx.y
	if ppos.distance_to(p0) < step * 0.12:
		wall_t += dt
		if wall_t > 0.12 and not hold_l and not kb_move:
			moving = false
			nav.clear()
	else:
		wall_t = 0.0

func _update_effects(dt: float) -> void:
	# 飛び道具
	var i := projs.size() - 1
	while i >= 0:
		var p: Dictionary = projs[i]
		p["p"] += p["v"] * dt
		p["life"] -= dt
		var dead: bool = p["life"] <= 0.0 or not (flyable(p["p"].x, p["p"].y) or hill.cliff(p["p"].x, p["p"].y))
		if not dead and not boss.is_empty() and boss["alive"] and not p["hit"].has("boss") and p["p"].distance_to(boss["p"]) <= p["r"] + 1.0:
			p["hit"]["boss"] = true
			boss_hurt(p["dmg"])
			if p["pierce"] > 0:
				p["pierce"] -= 1
			else:
				dead = true
		if not dead:
			for sp in specials:
				if sp["hp"] > 0.0 and not p["hit"].has(sp) and p["p"].distance_to(sp["p"]) <= p["r"] + 0.8:
					p["hit"][sp] = true
					special_hurt(sp, p["dmg"])
					if p["pierce"] > 0:
						p["pierce"] -= 1
					else:
						dead = true
						break
		if not dead:
			for e in query(p["p"], p["r"]):
				if p["hit"].has(e):
					continue
				p["hit"][e] = true
				if p.has("pm"):
					strike(e, float(p["pm"]), float(p["arM"]))
					if p.has("xd") and e_alive[e] == 1:
						deal(e, rng.randf_range(p["xd"][0], p["xd"][1]) * smult(), String(p.get("el", "fire")))
					if p.has("chill") and e_alive[e] == 1:
						e_slow[e] = maxf(e_slow[e], float(p["chill"]))
				elif p.has("el"):
					deal(e, float(p["dmg"]), String(p["el"]))
				else:
					hurt(e, p["dmg"])
				if p["pierce"] > 0:
					p["pierce"] -= 1
				else:
					dead = true
					break
		if dead:
			if p["boom"] > 0.0:
				hit_circle(p["p"], p["boom"], p["dmg"] * 0.8)
				add_ring(p["p"], p["boom"], 0.35, p["col"])
			land(p["p"], maxf(float(p["boom"]), 0.8 if String(p.get("el", "phys")) != "phys" else 0.0), String(p.get("el", "phys")), p["col"])
			projs.remove_at(i)
		i -= 1
	# 輪の演出
	i = rings.size() - 1
	while i >= 0:
		rings[i]["t"] += dt
		if rings[i]["t"] >= rings[i]["dur"]:
			rings.remove_at(i)
		i -= 1
	# 獄炎柱
	i = pillars.size() - 1
	while i >= 0:
		var pl: Dictionary = pillars[i]
		pl["t"] -= dt
		pl["tick"] -= dt
		if pl["tick"] <= 0.0:
			pl["tick"] = 0.3
			hit_circle(pl["p"], pl["r"], pl["dmg"])
		if pl["t"] <= 0.0:
			pillars.remove_at(i)
		i -= 1
	# 次元の裂け目（引き寄せ）
	i = rifts.size() - 1
	while i >= 0:
		var rf: Dictionary = rifts[i]
		rf["t"] -= dt
		rf["tick"] -= dt
		var tick := false
		if rf["tick"] <= 0.0:
			rf["tick"] = 0.35
			tick = true
		hit_circle(rf["p"], rf["r"], rf["dmg"] if tick else 0.0, 0.0, 7.0, dt)
		if rf["t"] <= 0.0:
			rifts.remove_at(i)
		i -= 1
	# 死霊（周回して近くの敵を斬る）
	if orbit_t > 0.0:
		orbit_t -= dt
		orbit_tick -= dt
		if orbit_tick <= 0.0:
			orbit_tick = 0.25
			for k in orbit_n:
				hit_circle(orbit_pos(k), 1.4, orbit_dmg)

func orbit_pos(k: int) -> Vector2:
	var a := t_total * 3.0 + TAU * float(k) / float(maxi(orbit_n, 1))
	return ppos + Vector2(cos(a), sin(a)) * 2.4

const E_REACH2 := 1.7     # 近接の敵が殴り始める距離の2乗
const E_SEP := 0.92        # 敵どうしの間隔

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

func _update_enemies(dt: float) -> void:
	_ff_update(dt)
	if not _in_village():
		nv.tick()
	tac.tick(dt)
	if is_guest():
		pass
	elif net != null and net.hosting():
		_enemies_ai(dt)
		for u in net.rem.keys():
			if not net.rem[u]["dead"]:
				net.as_remote(u, _enemies_ai.bind(dt))
		slice = (slice + 1) % ENEMY_SLICES
	else:
		_enemies_ai(dt)
		slice = (slice + 1) % ENEMY_SLICES
	_enemies_rest(dt)

func _enemies_ai(dt: float) -> void:
	var sdt := dt * ENEMY_SLICES
	var mp: bool = net != null and net.hosting()
	var i := slice
	var a2 := AGGRO * AGGRO
	while i < e_count:
		if mp and e_alive[i] == 1 and net.own(e_pos[i]) != net.rem_uid:
			i += ENEMY_SLICES
			continue
		if e_alive[i] == 1:
			var p := e_pos[i]
			var d := ppos - p
			var l2 := d.length_squared()
			var sp: float = e_spd[i]
			e_mv[i] = 0
			if e_slow[i] > 0.0:
				e_slow[i] -= sdt
				sp *= 0.35
			e_cd[i] = maxf(0.0, e_cd[i] - sdt)
			if chs.cf.has(i) and e_stun[i] <= 0.0 and chs.tick(i, sdt):
				i += ENEMY_SLICES
				continue
			if e_stun[i] > 0.0:
				e_stun[i] -= sdt
				i += ENEMY_SLICES
				continue
			if terr.hills and hill.foe(i, p, sqrt(l2), sp, sdt):
				i += ENEMY_SLICES
				continue
			if e_tr[i] != null and l2 < a2:
				_trait_tick(i, e_tr[i], sdt, sqrt(l2))
			var tm = tac.foe_target(i, p, a2) if l2 < a2 * 1.6 else null
			if e_aik[i] != 0 and l2 < a2 and e_alive[i] == 1 and _enemy_ai(i, e_aik[i], sdt, sqrt(l2), tm):
				i += ENEMY_SLICES
				continue
			if e_alive[i] == 0:
				i += ENEMY_SLICES
				continue
			p = e_pos[i]
			d = ppos - p
			l2 = d.length_squared()
			if tm != null:
				d = Vector2(tm["p"]) - p
				l2 = d.length_squared()
			var sees := true
			# 一度気づいた敵は、回り道で少し離れても追うのをやめない（道のりが長すぎる敵は、はじめから動かない）
			var a3: float = tac.chase(i, p, l2, a2)
			if l2 < a3 and not _in_village() and tm == null:
				hill.aware(i)
			if l2 < a3 and not _in_village():
				sees = tac.see(i, p, p + d)
				if sees and tac.foe_move(i, p, d, sqrt(l2), sp, sdt):
					i += ENEMY_SLICES
					continue
			var er: float = e_rng[i]
			if er > 0.0 and l2 < er * er * 0.72 and l2 < a2 and sees:
				# 遠距離の敵：間合いで止まって弾を撃つ（ブラウザ版の射手・呪術師など）
				e_face[i] = d.angle()
				e_mv[i] = 2 if e_cd[i] > e_acd[i] - 0.3 else 0
				if e_cd[i] <= 0.0 and not _in_village():
					e_cd[i] = e_acd[i]
					# 動いている主人公には、少し先を狙って撃つ
					var ld: Vector2 = d if tm != null else d + tac.pvel * minf(sqrt(l2) / 10.0, 0.8) * 0.5
					_enemy_shoot(i, ld, ld.length())
			elif l2 < a3 and l2 > E_REACH2:
				var l := sqrt(l2)
				var u := d / l
				if not sees:
					# 壁の向こうにいる相手へは、角を回って近づく
					var wy: Vector2 = nv.way(p)
					if wy == Vector2.ZERO:
						# 道がない・遠すぎる：壁に向かって足踏みせず、その場で待つ
						i += ENEMY_SLICES
						continue
					u = wy.normalized()
					e_face[i] = lerp_angle(e_face[i], u.angle(), 0.4)
				elif er <= 0.0 and l < 4.5 and l > 1.6 and int(tac.crowd[tac.f_tg[i] + 1]) >= 3:
					u = u.rotated(0.55 if i % 2 == 0 else -0.55)     # 混んでいたら横へ回り込んで囲む
				# 味方どうしの押し合い：前がふさがっていたら左右に回り込んで囲む
				var sep := _e_sep(i, p)
				if sep != Vector2.ZERO:
					# 細い坂や橋では、押し合いを弱めて、道からはみ出さないようにする
					var us := u + sep * (1.15 if sees else 0.4)
					us = us.normalized() if us.length() > 0.05 else d.orthogonal() / l
					if sees or walkable(p.x + us.x * 0.35, p.y + us.y * 0.35):
						u = us
				var p0 := p
				var nx := p.x + u.x * sp * sdt
				var ny := p.y + u.y * sp * sdt
				if walkable(nx, p.y) and not in_vr(Vector2(nx, p.y)):
					p.x = nx
				if walkable(p.x, ny) and not in_vr(Vector2(p.x, ny)):
					p.y = ny
				e_pos[i] = p
				if sees:
					e_face[i] = lerp_angle(e_face[i], d.angle(), 0.5)
				e_mv[i] = 1 if p.distance_squared_to(p0) > 0.000001 else 0
			elif l2 <= E_REACH2:
				# 殴れる距離でも、重なっている分は少しずつ離れる
				var sep2 := _e_sep(i, p)
				# 相手（主人公・護衛）の体にめり込まず、まわりを取り囲む
				if l2 < 0.95 * 0.95:
					sep2 += (-d / sqrt(l2) if l2 > 0.0004 else Vector2.from_angle(float(i) * 2.399)) * 1.4
				if sep2 != Vector2.ZERO:
					var q2 := p + sep2 * 2.4 * sdt
					if walkable(q2.x, q2.y) and not in_vr(q2):
						e_pos[i] = q2
						p = q2
						d = (Vector2(tm["p"]) if tm != null else ppos) - p
				# 近接の敵：攻撃間隔ごとに一撃（ブラウザ版と同じく「振りかぶって殴る」）
				e_face[i] = d.angle()
				e_mv[i] = 2 if e_cd[i] > e_acd[i] - 0.3 else 0
				if e_cd[i] <= 0.0:
					e_cd[i] = e_acd[i]
					if tm != null:
						_merc_hurt(tm, e_dmg[i] * rng.randf_range(0.6, 1.1))
					else:
						var hp0 := php
						_enemy_hit(e_type[i], e_dmg[i])
						if e_mod[i] == 3 and php < hp0:
							e_hp[i] = minf(e_max[i], e_hp[i] + (hp0 - php) * 0.5)
		i += ENEMY_SLICES

func _enemies_rest(dt: float) -> void:
	# 敵の弾
	var pi := eprojs.size() - 1
	while pi >= 0:
		var pr: Dictionary = eprojs[pi]
		pr["p"] += pr["v"] * dt
		pr["life"] -= dt
		var gone: bool = pr["life"] <= 0.0 or not (flyable(pr["p"].x, pr["p"].y) or (pr.has("hi") and hill.cliff(pr["p"].x, pr["p"].y)))
		if not gone and pr["p"].distance_to(ppos) >= 0.55:
			for mm_a in mact:
				if not mm_a["dead"] and not mm_a.has("remote") and Vector2(mm_a["p"]).distance_to(pr["p"]) < 0.6:
					_merc_hurt(mm_a, float(pr["dmg"]))
					gone = true
					break
		if not gone and pr["p"].distance_to(ppos) < 0.55:
			var pfx := String(pr.get("fx", ""))
			if pfx == "web":
				hurt_player(float(pr["dmg"]), "phys")
				p_slow = maxf(p_slow, 2.8)
				ftext(ppos + Vector2(0, -0.3), "鈍足", Color(0.81, 0.91, 0.82), 12)
			elif pfx == "hook":
				var ho: int = pr["own"]
				if (ho < 0 or e_alive[ho] == 1) and not _in_village():
					hurt_player(float(pr["dmg"]), "phys")
					if p_freeze <= 0.0:
						p_pull = {"i": ho, "t": 1.25}
						moving = false
						msg_text = "鎖に引き寄せられる！"
						msg_t = 2.0
			elif pfx == "arrow":
				_enemy_hit(int(pr["t"]), float(pr["dmg"]))
			else:
				hurt_player(float(pr["dmg"]), String(pr.get("el", "fire")))
			gone = true
		if gone:
			eprojs.remove_at(pi)
		pi -= 1
	if php <= 0.0:
		_player_die()
	if not mmi.visible:
		return
	for k in e_count:
		var s := iso(e_pos[k])
		var o := k * 12
		if e_alive[k] == 1:
			buf[o + 3] = s.x
			buf[o + 7] = s.y - 14.0
		else:
			buf[o + 3] = -99999.0
			buf[o + 7] = -99999.0
	mm.buffer = buf

# ---------- 描画（キャラ・技の演出） ----------
func draw_actors(n: Node2D) -> void:
	var c := iso(ppos)
	var f3 := a4()
	# 輪・扇
	for r in ([] if f3 else rings):
		var k: float = r["t"] / r["dur"]
		var col: Color = r["col"]
		col.a = (1.0 - k) * 0.9
		var rc := iso(r["p"])
		var rr: float = r["r"] * 45.25 * (0.35 + 0.65 * k)
		n.draw_set_transform(rc, 0.0, Vector2(1.0, 0.5))
		if r["arc"] > 0.0 and r["arc"] < 6.0:
			var a0: float = r["ang"] - r["arc"] * 0.5
			var pts := PackedVector2Array([Vector2.ZERO])
			for q in 13:
				var a: float = a0 + r["arc"] * float(q) / 12.0
				var gv := Vector2(cos(a), sin(a))
				pts.append(Vector2((gv.x - gv.y) * 32.0, (gv.x + gv.y) * 32.0) * (r["r"] * (0.4 + 0.6 * k)) / 1.0 * 0.0 + Vector2(cos(a - PI * 0.25), sin(a - PI * 0.25)) * rr)
			n.draw_colored_polygon(pts, Color(col.r, col.g, col.b, col.a * 0.35))
			n.draw_arc(Vector2.ZERO, rr, a0 - PI * 0.25, a0 + r["arc"] - PI * 0.25, 20, col, 3.0)
		else:
			n.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 56, col, 3.5)
			col.a *= 0.18
			n.draw_circle(Vector2.ZERO, rr, col)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 獄炎柱
	for pl in pillars:
		var pc := iso(pl["p"])
		var col2: Color = pl["col"]
		n.draw_set_transform(pc, 0.0, Vector2(1.0, 0.5))
		col2.a = 0.35
		n.draw_circle(Vector2.ZERO, pl["r"] * 45.25, col2)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for q in 5:
			var h := 40.0 + sin(t_total * 9.0 + q * 1.7) * 14.0
			var ox := (q - 2) * 9.0
			col2.a = 0.8
			n.draw_colored_polygon(PackedVector2Array([pc + Vector2(ox - 6, 0), pc + Vector2(ox + 6, 0), pc + Vector2(ox, -h)]), col2)
	# 裂け目
	for rf in rifts:
		var rc2 := iso(rf["p"])
		var col3: Color = rf["col"]
		n.draw_set_transform(rc2, 0.0, Vector2(1.0, 0.5))
		for q in 4:
			col3.a = 0.5 - q * 0.1
			n.draw_arc(Vector2.ZERO, rf["r"] * 45.25 * (1.0 - q * 0.22), t_total * 4.0 + q, t_total * 4.0 + q + 4.2, 24, col3, 3.0)
		n.draw_circle(Vector2.ZERO, 9.0, Color(0.05, 0.0, 0.1, 0.9))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 死霊
	if orbit_t > 0.0:
		for k in orbit_n:
			var oc := iso(orbit_pos(k))
			n.draw_circle(oc + Vector2(0, -14), 6.0, Color(0.85, 0.9, 0.8))
			n.draw_circle(oc + Vector2(0, -14), 11.0, Color(0.4, 1.0, 0.6, 0.2))
			n.draw_rect(Rect2(oc + Vector2(-4, -9), Vector2(8, 12)), Color(0.75, 0.78, 0.7))
	var font := ThemeDB.fallback_font
	# 村：柵と門、屋台、焚き火、ポータル
	var vc := iso(village_c)
	var wood := Color(0.36, 0.23, 0.12)
	var wood2 := Color(0.52, 0.35, 0.18)
	# 柵と門（ブラウザ版 OBJ2.fence）：尖った杭・横木2本・門柱の篝火・所々に髑髏と提灯・門の結界
	var fi := 0
	for f in (fence if not a4() else []):
		var fc: Vector2i = f
		fi += 1
		if absf(float(fc.x) - ppos.x) + absf(float(fc.y) - ppos.y) > 44.0:
			continue
		var pc := iso(Vector2(fc.x + 0.5, fc.y + 0.5))
		for nb in [Vector2i(1, 0), Vector2i(0, 1)]:
			if fence_set.has(fc + nb):
				var pn := iso(Vector2(fc.x + nb.x + 0.5, fc.y + nb.y + 0.5))
				for hh in [16.0, 34.0]:
					n.draw_line(pc + Vector2(0, -hh), pn + Vector2(0, -hh), Color(0.094, 0.067, 0.047), 2.4)
				n.draw_line(pc + Vector2(0, -17), pn + Vector2(0, -17), Color(1, 1, 1, 0.07), 0.8)
				_fence_post(n, (pc + pn) * 0.5, 38.0 + float((fi * 7) % 7), false)
		var by_gate := false
		for nb in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if gates.has(fc + nb):
				by_gate = true
		if by_gate:
			_fence_post(n, pc, 78.0, true)
			var gfl := 0.8 + 0.2 * sin(t_total * 9.0 + float(fi))
			n.draw_circle(pc + Vector2(0, -94), 14.0 * gfl, Color(1.0, 0.59, 0.24, 0.22))
			n.draw_circle(pc + Vector2(0, -90), 4.4 * gfl, Color(1.0, 0.69, 0.25))
		else:
			_fence_post(n, pc, 54.0 + float((fi * 13) % 9), false)
			if fi % 9 == 4:
				n.draw_circle(pc + Vector2(0, -74), 5.0, Color(0.85, 0.82, 0.75))
				n.draw_rect(Rect2(pc + Vector2(-3, -75.5), Vector2(2.2, 2.6)), Color(0.07, 0.05, 0.03))
				n.draw_rect(Rect2(pc + Vector2(0.8, -75.5), Vector2(2.2, 2.6)), Color(0.07, 0.05, 0.03))
			elif fi % 7 == 2:
				n.draw_line(pc + Vector2(0, -56), pc + Vector2(0, -62), Color(0.07, 0.05, 0.03), 1.0)
				n.draw_rect(Rect2(pc + Vector2(-3, -62), Vector2(6, 7)), Color(1.0, 0.7, 0.35))
				n.draw_circle(pc + Vector2(0, -59), 11.0, Color(1.0, 0.67, 0.27, 0.2 + 0.05 * sin(t_total * 6.0 + float(fi))))
	for g in gates:
		var gc: Vector2i = g
		var gp := iso(Vector2(gc.x + 0.5, gc.y + 0.5))
		var gpu := 0.5 + 0.5 * sin(t_total * 2.2 + float(gc.x + gc.y))
		if tp_on():
			if gp.x > -5000.0 and Vector2(gc).distance_to(ppos) < 11.0 and _los(ppos, Vector2(gc) + Vector2(0.5, 0.5)):
				n.draw_polyline(_gpts(Vector2(gc.x + 0.5, gc.y + 0.5), 0.5, 20), Color(0.59, 0.43, 1.0, 0.25 + 0.15 * gpu), 2.0)
			continue
		n.draw_set_transform(gp, 0.0, Vector2(1.0, 0.5))
		n.draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 28, Color(0.59, 0.43, 1.0, 0.25 + 0.15 * gpu), 2.0)
		n.draw_circle(Vector2.ZERO, 30.0, Color(0.55, 0.39, 1.0, 0.05 + 0.03 * gpu))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 壁の松明（ブラウザ版と同じく、壁の一部に灯る）
	var tcl := Color(AMB[floor_no - 1][5] / 255.0, AMB[floor_no - 1][6] / 255.0, AMB[floor_no - 1][7] / 255.0)
	for tp in (torches if not a4() else []):
		if absf(tp.x - ppos.x) + absf(tp.y - ppos.y) > 34.0:
			continue
		var ts := iso(tp) + Vector2(0, -30)
		var tfl := 0.8 + 0.2 * sin(t_total * 9.0 + tp.x * 3.0 + tp.y)
		n.draw_line(ts + Vector2(0, 10), ts + Vector2(0, 2), Color(0.12, 0.09, 0.07), 3.0)
		n.draw_circle(ts, 16.0 * tfl, Color(tcl.r, tcl.g, tcl.b, 0.16))
		n.draw_circle(ts, 8.0 * tfl, Color(tcl.r, tcl.g, tcl.b, 0.35))
		n.draw_colored_polygon(PackedVector2Array([ts + Vector2(-3.5, 2), ts + Vector2(0, -9.0 * tfl), ts + Vector2(3.5, 2)]), Color(1.0, 0.75, 0.3))
		n.draw_circle(ts + Vector2(0, 0.5), 2.2, Color(1.0, 0.95, 0.7))
	if not train.is_empty():
		_draw_train(n)
	if gate_on and not a4():
		_draw_portal(n, gate_p, Color(0.45, 1.0, 0.55))
	# タウンポータル
	if portal_on and not a4():
		_draw_portal(n, portal_a)
		_draw_portal(n, portal_b())
	# 階段（ボス撃破後）
	if stairs_on:
		var sc := iso(boss_c)
		n.draw_set_transform(sc, 0.0, Vector2(1.0, 0.5))
		for q in (3 if not a4() else 0):
			n.draw_arc(Vector2.ZERO, 26.0 - q * 6.0, t_total * 3.0 + q, t_total * 3.0 + q + 4.5, 20, Color(1.0, 0.85, 0.4, 0.9 - q * 0.2), 3.0)
		if not a4():
			n.draw_circle(Vector2.ZERO, 14.0, Color(1.0, 0.8, 0.3, 0.3))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		n.draw_string(font, sc + Vector2(-20, -20), "階段", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.9, 0.5))
	# 影の者たち（恐怖イベント）
	for sp in (specials if not a4() else []):
		var sc2 := iso(sp["p"])
		n.draw_set_transform(sc2, 0.0, Vector2(1.0, 0.42))
		n.draw_circle(Vector2.ZERO, 15.0, Color(0, 0, 0, 0.5))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var body := Color(0.05, 0.04, 0.07) if sp["flash"] <= 0.0 else Color(0.8, 0.8, 0.9)
		var stretch := 1.0 if sp["state"] != "rush" else 0.9
		n.draw_colored_polygon(PackedVector2Array([sc2 + Vector2(-9, 0), sc2 + Vector2(9, 0), sc2 + Vector2(6, -52 * stretch), sc2 + Vector2(-6, -52 * stretch)]), body)
		n.draw_circle(sc2 + Vector2(0, -58 * stretch), 7.0, Color(0.78, 0.76, 0.8) if sp["state"] == "stare" else Color(0.18, 0.15, 0.2))
		var eye := Color(1.0, 0.1, 0.1) if sp["state"] == "rush" else Color(1.0, 0.95, 0.8)
		n.draw_circle(sc2 + Vector2(-2.5, -59 * stretch), 1.6, eye)
		n.draw_circle(sc2 + Vector2(2.5, -59 * stretch), 1.6, eye)
		if sp["state"] == "rush":
			for q in 3:
				n.draw_line(sc2 + Vector2(0, -30) - (iso(ppos) - sc2).normalized() * (10.0 + q * 8.0), sc2 + Vector2(0, -30), Color(0.6, 0.1, 0.15, 0.4 - q * 0.1), 3.0)
	# ボス
	if not boss.is_empty() and boss["alive"]:
		_draw_boss(n, font)
	# 地面のアイテム（レア度の色で光る）
	for g in ground:
		var gc: Vector2 = iso(g["p"])
		var ic: Color = Items.color_of(g["item"])
		n.draw_circle(gc, 11.0, Color(ic.r, ic.g, ic.b, 0.22))
		n.draw_colored_polygon(PackedVector2Array([gc + Vector2(0, -9), gc + Vector2(7, 0), gc + Vector2(0, 5), gc + Vector2(-7, 0)]), ic)
		var rar: String = g["item"]["rar"]
		if rar != "normal" or gc.distance_to(c) < 90.0:
			var nm: String = g["item"]["name"]
			var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			n.draw_rect(Rect2(gc + Vector2(-w * 0.5 - 4, -30), Vector2(w + 8, 16)), Color(0, 0, 0, 0.7))
			n.draw_string(font, gc + Vector2(-w * 0.5, -18), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ic)
	for l in loot:
		var lc: Vector2 = iso(l["p"])
		if l["kind"] == "gold":
			for q in [Vector3(-4, -1, 3), Vector3(3, -2, 3), Vector3(0, -4, 3.4), Vector3(-1, 0, 2.6)]:
				n.draw_circle(lc + Vector2(q.x, q.y - 1.0), q.z, Color(0.91, 0.75, 0.23))
				n.draw_circle(lc + Vector2(q.x - 0.8, q.y - 1.8), q.z * 0.35, Color(1.0, 0.95, 0.7))
			if lc.distance_to(c) < 110.0:
				var gt := "%d ゴールド" % int(l["amt"])
				var gw := font.get_string_size(gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				n.draw_rect(Rect2(lc + Vector2(-gw * 0.5 - 4, -30), Vector2(gw + 8, 16)), Color(0, 0, 0, 0.7))
				n.draw_string(font, lc + Vector2(-gw * 0.5, -18), gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.89, 0.43))
		else:
			var pc: Color = POT_C[l["type"]]
			n.draw_rect(Rect2(lc + Vector2(-2, -15), Vector2(4, 5)), Color(0.92, 0.94, 0.98, 0.9))
			n.draw_circle(lc + Vector2(0, -6), 5.6, Color(0, 0, 0, 0.8))
			n.draw_circle(lc + Vector2(0, -6), 4.8, pc)
			n.draw_circle(lc + Vector2(-1.8, -8), 1.3, Color(1, 1, 1, 0.55))
			var pt2 := "%sのポーション" % POT_N[l["type"]]
			var pw := font.get_string_size(pt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			n.draw_rect(Rect2(lc + Vector2(-pw * 0.5 - 4, -36), Vector2(pw + 8, 16)), Color(0, 0, 0, 0.7))
			n.draw_string(font, lc + Vector2(-pw * 0.5, -24), pt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, pc.lightened(0.25))
	# キャラ（跳躍中は浮く）
	var lift := 0.0
	if leap_t > 0.0:
		lift = sin((1.0 - leap_t / 0.28) * PI) * 46.0
	var acol := Color(0, 0, 0, 0)
	var wcol := Color(0, 0, 0, 0)
	if eq.has("armor"):
		acol = Items.color_of(eq["armor"])
	if eq.has("weapon"):
		wcol = Items.color_of(eq["weapon"])
	_draw_village(n, true)
	_draw_wobjs(n, true)
	_draw_enemies(n, true)
	var gzv := _ground_z(ppos)
	var air_h: float = maxf(0.0, pz - gzv)
	if not hq_on:
		n.draw_set_transform(c + Vector2(0, -gzv), 0.0, Vector2(1.0, 0.42))
		n.draw_circle(Vector2.ZERO, 15.0 * (1.0 - minf(0.45, (air_h + lift) / 160.0)), Color(0, 0, 0, 0.5 * (1.0 - minf(0.6, (air_h + lift) / 140.0))))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not hq_on:
		Heroes.draw(n, cls, c + Vector2(0, -lift - pz), face, t_total, swing_t / 0.25 if swing_t > 0.0 else 0.0, moving, acol, wcol, false)
	_draw_enemies(n, false)
	_draw_allies(n)
	_draw_mercs(n)
	_draw_pet(n)
	_draw_wobjs(n, false)
	_npc_marks(n)
	hill.draw(n)
	_draw_village(n, false)
	for fd in ([] if f3 else fields):
		var fcc: Vector2 = iso(fd["p"])
		var fcol: Color = fd["col"]
		n.draw_set_transform(fcc, 0.0, Vector2(1.0, 0.5))
		n.draw_circle(Vector2.ZERO, float(fd["r"]) * 45.25, Color(fcol.r, fcol.g, fcol.b, 0.13 + 0.05 * sin(t_total * 6.0)))
		n.draw_arc(Vector2.ZERO, float(fd["r"]) * 45.25, 0.0, TAU, 48, Color(fcol.r, fcol.g, fcol.b, 0.7), 2.0)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for ao2 in ([] if f3 else aoes):
		var aoc: Vector2 = iso(ao2["p"])
		var aocol: Color = ao2["col"]
		n.draw_set_transform(aoc, 0.0, Vector2(1.0, 0.5))
		n.draw_arc(Vector2.ZERO, float(ao2["r"]) * 45.25, 0.0, TAU, 40, Color(aocol.r, aocol.g, aocol.b, 0.8), 2.0)
		n.draw_circle(Vector2.ZERO, float(ao2["r"]) * 45.25, Color(aocol.r, aocol.g, aocol.b, 0.12 + 0.1 * sin(t_total * 20.0)))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for bm in ([] if f3 else beams):
		var ba: Vector2 = iso(bm["a"]) + Vector2(0, -26)
		var bb: Vector2 = iso(bm["b"]) + Vector2(0, -26)
		var bcol: Color = bm["col"]
		var pts := PackedVector2Array([ba])
		for q in range(1, 7):
			pts.append(ba.lerp(bb, float(q) / 7.0) + Vector2(rng.randf_range(-7, 7), rng.randf_range(-7, 7)))
		pts.append(bb)
		n.draw_polyline(pts, Color(bcol.r, bcol.g, bcol.b, 0.5), 7.0)
		n.draw_polyline(pts, Color(1, 1, 1, 0.95), 2.0)
	for tx2 in texts:
		var u: float = 1.0 - float(tx2["life"]) / 1.1
		var tp2: Vector2 = top_of(tx2["p"], 1.5, 50.0) + Vector2(0, -34.0 * u)
		var tcol: Color = tx2["c"]
		tcol.a = clampf(float(tx2["life"]) * 2.0, 0.0, 1.0)
		var tw := font.get_string_size(tx2["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, tx2["s"]).x
		n.draw_string_outline(font, tp2 + Vector2(-tw * 0.5, 0), tx2["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, tx2["s"], 3, Color(0, 0, 0, tcol.a * 0.85))
		n.draw_string(font, tp2 + Vector2(-tw * 0.5, 0), tx2["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, tx2["s"], tcol)
	for pr in ([] if f3 else eprojs):
		var pp: Vector2 = iso(pr["p"]) + Vector2(0, -22)
		var tn: String = mon_types[pr["t"]]
		if String(pr.get("fx", "")) == "arrow":
			var dv: Vector2 = (iso(pr["p"] + pr["v"] * 0.05) - iso(pr["p"])).normalized()
			n.draw_line(pp - dv * 12.0, pp + dv * 6.0, Color(0.75, 0.62, 0.4), 2.0)
			n.draw_line(pp + dv * 3.0, pp + dv * 7.0, Color(0.85, 0.85, 0.9), 3.0)
		else:
			var pfx2 := String(pr.get("fx", ""))
			var pc := Color(0.9, 0.95, 0.9) if pfx2 == "web" else (Color(0.82, 0.82, 0.88) if pfx2 == "hook" else (Color(0.4, 0.9, 0.75) if String(pr.get("el", "")) == "cold" else (Color(0.7, 0.4, 1.0) if tn == "hexer" else Color(1.0, 0.5, 0.2))))
			if pfx2 == "hook" and (int(pr["own"]) < 0 or e_alive[int(pr["own"])] == 1):
				n.draw_line(iso(e_pos[int(pr["own"])] if int(pr["own"]) >= 0 else boss["p"]) + Vector2(0, -22), pp, Color(0.7, 0.7, 0.76, 0.8), 1.5)
			n.draw_circle(pp, 13.0, Color(pc.r, pc.g, pc.b, 0.22))
			n.draw_circle(pp, 6.5, Color(pc.r, pc.g, pc.b, 0.75))
			n.draw_circle(pp, 3.0, Color(1, 1, 1, 0.95))
	# 飛び道具
	for p in ([] if f3 else projs):
		var pc2 := iso(p["p"]) + Vector2(0, -16)
		var pcol: Color = p["col"]
		if p["line"]:
			var tail := iso(p["p"] - p["v"].normalized() * 0.9) + Vector2(0, -16)
			n.draw_line(tail, pc2, pcol, 2.5)
			n.draw_circle(pc2, 3.0, Color(1, 1, 1, 0.9))
		else:
			n.draw_circle(pc2, 10.0, Color(pcol.r, pcol.g, pcol.b, 0.28))
			n.draw_circle(pc2, 6.0, pcol)
			n.draw_circle(pc2, 3.0, Color(1, 1, 1, 0.9))

# ---------- 牛の牧場・幽冥の線路・幽霊列車（ブラウザ版と同じ）----------
func _gen_special() -> void:
	terr.reset()
	map.resize(MW * MH)
	map.fill(0)
	vrect = Rect2i(-60, -60, 8, 8)
	fence.clear()
	fence_set.clear()
	gates.clear()
	for yy in range(10, 110):
		for xx in range(10, 110):
			map[yy * MW + xx] = 1
	var nb := 70 if mode == "cow" else 130
	for i in nb:
		var w := rng.randi_range(1, 3)
		var h := rng.randi_range(1, 3)
		var x := rng.randi_range(13, 104)
		var y := rng.randi_range(13, 104)
		if Vector2(x, y).distance_to(Vector2(14, 14)) < 10.0 or Vector2(x, y).distance_to(Vector2(105, 105)) < 10.0:
			continue
		for yy in h:
			for xx in w:
				map[(y + yy) * MW + x + xx] = 0
	var arena: Array[Rect2i] = [Rect2i(10, 10, 100, 100)]
	rooms_list = arena
	village_c = Vector2(-60.0, -60.0)
	ppos = Vector2(14.5, 14.5)
	boss_c = Vector2(105.5, 105.5)

## 洞窟：小さな迷宮。部屋を数個つないだ奥に主がいる（ブラウザ版 G.cave）
func _gen_cave() -> void:
	terr.reset()
	map.resize(MW * MH)
	map.fill(0)
	vrect = Rect2i(-60, -60, 8, 8)
	fence.clear()
	fence_set.clear()
	gates.clear()
	var rooms: Array[Rect2i] = []
	var c := Vector2i(24, 60)
	var n := rng.randi_range(6, 8)
	for k in n:
		var w := rng.randi_range(8, 12) if (k == 0 or k == n - 1) else rng.randi_range(6, 10)
		var h := rng.randi_range(8, 12) if (k == 0 or k == n - 1) else rng.randi_range(6, 10)
		var r := Rect2i(c.x - w / 2, c.y - h / 2, w, h)
		for yy in range(r.position.y, r.end.y):
			for xx in range(r.position.x, r.end.x):
				map[yy * MW + xx] = 1
		if k > 0:
			# 前の部屋と幅3の通路でつなぐ
			var a2 := rooms[k - 1].get_center()
			var b2 := r.get_center()
			for xx in range(mini(a2.x, b2.x), maxi(a2.x, b2.x) + 1):
				for o in range(-1, 2):
					map[(a2.y + o) * MW + xx] = 1
			for yy in range(mini(a2.y, b2.y), maxi(a2.y, b2.y) + 1):
				for o in range(-1, 2):
					map[yy * MW + b2.x + o] = 1
		rooms.append(r)
		c += Vector2i(rng.randi_range(11, 14), rng.randi_range(-12, 12))
		c.y = clampi(c.y, 16, MH - 16)
		c.x = mini(c.x, MW - 16)
	rooms_list = rooms
	village_c = Vector2(-60.0, -60.0)
	ppos = Vector2(rooms[0].get_center()) + Vector2(0.5, 0.5)
	boss_c = Vector2(rooms[n - 1].get_center()) + Vector2(0.5, 0.5)
	cave_exit = ppos + Vector2(-2.5, 0)
	cave_armed = false

func enter_special(kind: String) -> void:
	if is_guest():
		msg_text = "そこへ入れるのは、ホスト（世界の持ち主）だけです"
		msg_t = 2.0
		return
	ret_floor = floor_no
	ret_pos = ppos
	mode = kind
	enter_floor(floor_no)
	if kind == "cave":
		msg_text = "洞窟 ― 奥に主が潜んでいる"
	elif kind == "cow":
		msg_text = "牛の牧場 ― 無数の牛たち。奥に牛王がいる"
	else:
		msg_text = "幽冥の線路 ― 強敵ばかり。奥の車掌を倒せば切符が手に入る"
	msg_t = 4.0

func leave_special() -> void:
	if is_guest():
		return
	var f := ret_floor
	var rp := ret_pos
	cave_lock = mode == "cave"
	mode = ""
	enter_floor(f)
	ppos = _safe_pos(rp)
	ptarget = ppos
	if cam:
		cam.position = iso(ppos)
		cam.reset_smoothing()
	msg_text = "元の世界へ戻った"
	msg_t = 3.0

func use_ticket() -> void:
	if mode != "":
		msg_text = "ここでは使えない（外の世界で使う）"
		msg_t = 2.0
		return
	if tickets <= 0:
		msg_text = "牛の切符がありません（幽霊列車や強敵が落とす）"
		msg_t = 2.5
		return
	tickets -= 1
	gate_p = _safe_pos(ppos + last_dir.normalized() * 2.0)
	gate_on = true
	gate_cd = 1.2
	add_ring(gate_p, 2.0, 0.6, Color(0.5, 1.0, 0.6))
	msg_text = "緑の光の門が開いた ― くぐると「牛の牧場」へ（切符あと%d枚）" % tickets
	msg_t = 3.5
	save_game()

func _update_gate(dt: float) -> void:
	gate_cd = maxf(0.0, gate_cd - dt)
	if mode == "cave":
		if ppos.distance_to(cave_exit) > 3.0:
			cave_armed = true
		elif cave_armed and ppos.distance_to(cave_exit) < 1.1:
			leave_special()
			msg_text = "洞窟を出た"
			return
	if gate_on and gate_cd <= 0.0 and mode == "" and (auto_mode < 2 or au_man) and ppos.distance_to(gate_p) < 1.2:
		gate_on = false
		enter_special("cow")

func _special_drop(i: int) -> void:
	var el: bool = e_el.size() > i and e_el[i] == 1
	var nd := 3 if el else (1 if rng.randf() < 0.3 else 0)
	for q in nd:
		if ground.size() < 90:
			ground.append({"p": e_pos[i] + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)),
				"item": Items.make(rng, area_lvl + 3, Items.pick_rarity(rng, drop_bonus * 8.0))})
	if rng.randf() < 0.03 and ground.size() < 90:
		ground.append({"p": e_pos[i] + Vector2(0.3, 0.2), "item": Items.make_scroll()})

func train_start() -> void:
	if mode != "" or not train.is_empty() or _in_village() or train_last > t_total - 150.0:
		return
	var a0 := rng.randf() * TAU
	var st := Vector2.ZERO
	var found := false
	for k in 14:
		var a := a0 + float(k) * 0.45
		var d := 7.0 + float(k % 3) * 1.5
		var p := ppos + Vector2.from_angle(a) * d
		if walkable(p.x, p.y) and walkable(p.x + 1.0, p.y) and walkable(p.x, p.y + 1.0):
			st = p
			found = true
			break
	if not found:
		return
	var ax := Vector2(1, 0) if rng.randf() < 0.5 else Vector2(0, 1)
	train = {"st": st, "ax": ax, "px": Vector2(-ax.y, ax.x), "t": 0.0, "arr": 24.0, "hit": false, "warn": false, "s": -999.0}
	train_last = t_total
	flash = 0.2
	ev_text = "汽笛が鳴った… 見知らぬ駅が現れた！ 列車が来る前に駅へ（線路に入ると轢かれる）"
	msg_t = 5.0

func _update_train(dt: float) -> void:
	if train.is_empty():
		return
	train["t"] += dt
	var t: float = train["t"]
	var arr: float = train["arr"]
	var stop := 1.5 * TRC
	var s := -999.0
	if t >= arr - 6.0:
		if t < arr:
			var p := (t - (arr - 6.0)) / 6.0
			s = -TRL + (TRL + stop) * (1.0 - pow(1.0 - p, 2.2))
		elif t < arr + 8.0:
			s = stop
		else:
			var p2 := (t - arr - 8.0) / 5.0
			s = stop + (TRL + 6.0) * p2 * p2
	train["s"] = s
	if s > -900.0:
		if not train["warn"]:
			train["warn"] = true
			shake = maxf(shake, 0.25)
			ev_text = "列車が近づいてくる！"
			msg_t = 2.0
		var tp: Vector2 = train["st"] + train["px"] * 1.9
		if not train["hit"]:
			for i in 4:
				var c: Vector2 = tp + train["ax"] * (s - float(i) * TRC)
				if c.distance_to(ppos) < 1.15:
					train["hit"] = true
					php = maxf(1.0, php - maxf(60.0, pmaxhp * 0.6))
					shake = 0.6
					flash = 0.4
					ev_text = "幽霊列車に撥ね飛ばされた！"
					msg_t = 2.5
					break
		if t >= arr and t < arr + 8.0 and ppos.distance_to(train["st"]) < 2.8:
			tickets += 1
			train = {}
			enter_special("ghost")
			msg_text = "幽霊の車掌から切符を受け取った（切符 %d枚）  幽冥の線路へ" % tickets
			msg_t = 4.0
			return
	if t > arr + 14.0:
		train = {}

func _cw(c: Vector2, ax: Vector2, px: Vector2, a: float, b: float, h: float) -> Vector2:
	return iso(c + ax * a + px * b) + Vector2(0.0, -h)

func _quad(n: Node2D, a: Vector2, b: Vector2, c2: Vector2, d: Vector2, col: Color) -> void:
	n.draw_colored_polygon(PackedVector2Array([a, b, c2, d]), col)
	n.draw_polyline(PackedVector2Array([a, b, c2, d, a]), Color(0, 0, 0, col.a * 0.7), 1.0)

func _draw_train(n: Node2D) -> void:
	if hq_on and v25 != null and v25.train_ok():
		# 最高画質：列車・駅・線路は3Dモデル。ここでは文字の案内だけ描く
		var t3: float = train["t"]
		var arr3: float = train["arr"]
		var bm3 := iso(train["st"])
		var fnt3 := ThemeDB.fallback_font
		if t3 < arr3:
			var lf := int(ceil(arr3 - t3))
			n.draw_string_outline(fnt3, bm3 + Vector2(-80, -104), "幽霊列車まで %d秒" % lf, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, 3, Color(0, 0, 0, 0.85))
			n.draw_string(fnt3, bm3 + Vector2(-80, -104), "幽霊列車まで %d秒" % lf, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, Color(1.0, 0.7, 0.5) if lf <= 8 else Color(0.6, 1.0, 0.82))
		elif t3 < arr3 + 8.0:
			n.draw_string_outline(fnt3, bm3 + Vector2(-80, -104), "乗車できる！ 近づけ", HORIZONTAL_ALIGNMENT_CENTER, 160, 16, 3, Color(0, 0, 0, 0.85))
			n.draw_string(fnt3, bm3 + Vector2(-80, -104), "乗車できる！ 近づけ", HORIZONTAL_ALIGNMENT_CENTER, 160, 16, Color(1.0, 0.9, 0.4))
		return
	_draw_train2d(n)

func _draw_train2d(n: Node2D) -> void:
	var t: float = train["t"]
	var arr: float = train["arr"]
	var st: Vector2 = train["st"]
	var ax: Vector2 = train["ax"]
	var px: Vector2 = train["px"]
	var fade := minf(1.0, t / 1.2)
	if t > arr + 12.0:
		fade *= clampf(1.0 - (t - arr - 12.0) / 2.0, 0.0, 1.0)
	var tp := st + px * 1.9
	# 線路
	for k in range(-13, 14):
		var m := tp + ax * float(k * 2)
		n.draw_line(iso(m - px * 0.62), iso(m + px * 0.62), Color(0.23, 0.19, 0.15, 0.85 * fade), 3.0)
	for sd in [-1.0, 1.0]:
		n.draw_line(iso(tp + px * 0.4 * sd - ax * 27.0), iso(tp + px * 0.4 * sd + ax * 27.0), Color(0.6, 0.64, 0.66, 0.85 * fade), 2.0)
	# 駅（ホーム・屋根・柱・看板・ランタン）
	_quad(n, _cw(st, ax, px, -3.2, -1.0, 0), _cw(st, ax, px, 3.2, -1.0, 0), _cw(st, ax, px, 3.2, 1.0, 0), _cw(st, ax, px, -3.2, 1.0, 0), Color(0.28, 0.3, 0.29, fade))
	_quad(n, _cw(st, ax, px, -3.2, -1.0, 7), _cw(st, ax, px, 3.2, -1.0, 7), _cw(st, ax, px, 3.2, 1.0, 7), _cw(st, ax, px, -3.2, 1.0, 7), Color(0.47, 0.5, 0.48, fade))
	for a in [-2.6, 2.6]:
		n.draw_line(_cw(st, ax, px, a, -0.8, 7), _cw(st, ax, px, a, -0.8, 52), Color(0.17, 0.15, 0.12, fade), 3.0)
	_quad(n, _cw(st, ax, px, -3.2, -1.1, 52), _cw(st, ax, px, 3.2, -1.1, 52), _cw(st, ax, px, 3.2, 1.1, 52), _cw(st, ax, px, -3.2, 1.1, 52), Color(0.27, 0.22, 0.18, fade))
	var lp := _cw(st, ax, px, -2.6, 0.6, 44)
	n.draw_circle(lp, 26.0, Color(0.6, 1.0, 0.82, 0.12 * fade))
	n.draw_circle(lp, 12.0, Color(0.7, 1.0, 0.85, 0.25 * fade))
	var beam := iso(st)
	n.draw_rect(Rect2(beam + Vector2(-6, -190), Vector2(12, 190)), Color(0.6, 1.0, 0.82, 0.12 * fade))
	var font := ThemeDB.fallback_font
	var left := int(ceil(arr - t))
	if t < arr:
		n.draw_string(font, beam + Vector2(-80, -104), "幽霊列車まで %d秒" % left, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, Color(1.0, 0.7, 0.5, fade) if left <= 8 else Color(0.75, 1.0, 0.88, fade))
	elif t < arr + 8.0:
		n.draw_string(font, beam + Vector2(-80, -104), "乗車できる！ 近づけ", HORIZONTAL_ALIGNMENT_CENTER, 160, 16, Color(1.0, 0.9, 0.4, fade))
	n.draw_string(font, _cw(st, ax, px, 0, -1.2, 40) + Vector2(-30, 0), "無 人 駅", HORIZONTAL_ALIGNMENT_CENTER, 60, 12, Color(0.85, 0.85, 0.7, fade))
	# 列車
	var s: float = train["s"]
	if s < -900.0:
		return
	var cars: Array = []
	for i in 4:
		cars.append(tp + ax * (s - float(i) * TRC))
	cars.sort_custom(func(a, b): return a.x + a.y < b.x + b.y)
	for c in cars:
		var hh := 36.0
		var b0 := [_cw(c, ax, px, -1.05, -0.6, 4), _cw(c, ax, px, 1.05, -0.6, 4), _cw(c, ax, px, 1.05, 0.6, 4), _cw(c, ax, px, -1.05, 0.6, 4)]
		var t0 := [_cw(c, ax, px, -1.05, -0.6, hh), _cw(c, ax, px, 1.05, -0.6, hh), _cw(c, ax, px, 1.05, 0.6, hh), _cw(c, ax, px, -1.05, 0.6, hh)]
		var cols := [Color(0.15, 0.19, 0.18, 0.86), Color(0.2, 0.25, 0.24, 0.86), Color(0.18, 0.23, 0.22, 0.86), Color(0.13, 0.17, 0.16, 0.86)]
		var order := [0, 1, 2, 3]
		order.sort_custom(func(a, b): return (b0[a].y + b0[(a + 1) % 4].y) < (b0[b].y + b0[(b + 1) % 4].y))
		for f in order:
			var j: int = (f + 1) % 4
			_quad(n, b0[f], b0[j], t0[j], t0[f], cols[f])
		_quad(n, t0[0], t0[1], t0[2], t0[3], Color(0.24, 0.29, 0.28, 0.86))
		for sd in [-0.61, 0.61]:
			for k in range(-2, 3):
				var a0 := float(k) * 0.38
				var lit := 0.55 + 0.35 * sin(t_total * 9.0 + float(k))
				_quad(n, _cw(c, ax, px, a0 - 0.13, sd, hh - 8.0), _cw(c, ax, px, a0 + 0.13, sd, hh - 8.0), _cw(c, ax, px, a0 + 0.13, sd, hh - 20.0), _cw(c, ax, px, a0 - 0.13, sd, hh - 20.0), Color(0.75, 1.0, 0.67, lit))
		n.draw_circle(_cw(c, ax, px, 0, 0, hh * 0.5), 40.0, Color(0.5, 1.0, 0.75, 0.07))
	var head: Vector2 = tp + ax * s
	var hl := _cw(head, ax, px, 1.3, 0, 24)
	n.draw_circle(hl, 30.0, Color(1.0, 1.0, 0.8, 0.28))
	n.draw_circle(hl, 10.0, Color(1.0, 1.0, 0.85, 0.7))

func _cow_texture() -> Texture2D:
	# 36x28 の牛（横向き）を 4 倍の解像度で描く
	var K := 4
	var W := 36
	var H := 28
	var img := Image.create(W * K, H * K, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hide := Color(0.93, 0.9, 0.82)
	var shade := Color(0.55, 0.52, 0.45)
	var spot := Color(0.15, 0.13, 0.11)
	for py in H * K:
		for px_ in W * K:
			var x: float = (float(px_) + 0.5) / float(K)
			var y: float = (float(py) + 0.5) / float(K)
			var p := Vector2(x, y)
			var sdf := 99.0
			var ex: float = (x - 17.0) / 11.5
			var ey: float = (y - 12.0) / 6.5
			sdf = minf(sdf, (sqrt(ex * ex + ey * ey) - 1.0) * 6.5)
			sdf = minf(sdf, p.distance_to(Vector2(30.0, 9.5)) - 4.4)
			sdf = minf(sdf, p.distance_to(Vector2(33.0, 11.5)) - 2.6)
			for lx in [9.0, 12.5, 21.0, 24.5]:
				var q: float = clampf((y - 15.0) / 10.0, 0.0, 1.0)
				sdf = minf(sdf, p.distance_to(Vector2(lx, 15.0 + q * 10.0)) - 1.5)
			if sdf > 0.3:
				continue
			var a: float = clampf(0.5 - sdf * float(K) * 0.5, 0.0, 1.0)
			var c: Color = hide.lerp(shade, clampf((y - 6.0) / 18.0, 0.0, 1.0) * 0.8)
			if sdf < -0.3 and y < 18.0:
				for sp_ in [Vector2(12, 10), Vector2(19, 13), Vector2(24, 9), Vector2(15, 14)]:
					if p.distance_to(sp_) < 2.6:
						c = spot
				if p.distance_to(Vector2(29.0, 8.0)) < 1.9:
					c = spot
			if p.distance_to(Vector2(33.5, 12.5)) < 2.0 and x > 31.5:
				c = Color(0.85, 0.6, 0.6)
			c.a = a
			img.set_pixel(px_, py, c)
	# 角と赤い目
	for hx in [28.0, 30.0]:
		for py in range(int(3.0 * K), int(7.0 * K)):
			for px_ in range(int((hx - 1.5) * K), int((hx + 1.5) * K)):
				var d: float = Vector2((float(px_) + 0.5) / float(K), (float(py) + 0.5) / float(K)).distance_to(Vector2(hx + (hx - 29.0) * 0.8, 5.0))
				if d < 1.1:
					img.set_pixel(px_, py, Color(0.88, 0.84, 0.66, 1.0))
	for py in range(int(7.0 * K), int(10.0 * K)):
		for px_ in range(int(30.0 * K), int(34.0 * K)):
			if Vector2((float(px_) + 0.5) / float(K), (float(py) + 0.5) / float(K)).distance_to(Vector2(32.2, 8.6)) < 0.9:
				img.set_pixel(px_, py, Color(1.0, 0.2, 0.15, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## 明暗：ブラウザ版と同じ「環境色で覆って、光源の所だけくり抜く」方式
func _update_dark(dt: float) -> void:
	if dark_mat == null:
		return
	var am: Array = AMB[floor_no - 1]
	var a: float = minf(0.84, float(am[3]) + 0.2) if am[4] else (0.74 if floor_no == Areas.FLOORS else 0.79)
	if mode == "ghost":
		a = 0.82
	elif mode == "cave":
		a = 0.86
	var nfx: float = tod_nf if _outdoor() else 0.0
	var dsx: float = tod_dusk if _outdoor() else 0.0
	if nfx > 0.0:
		a = lerpf(a, minf(0.95, a + 0.3), nfx)
	var tgt := 0.8 if _in_village() else 1.0
	dark_k += (tgt - dark_k) * minf(1.0, dt * 3.0)
	var vs := get_viewport().get_visible_rect().size
	var xf := get_viewport().get_canvas_transform()
	var z := cam.zoom.x
	var lp: Array = []
	var lc: Array = []
	var tcl := Color(float(am[5]) / 255.0, float(am[6]) / 255.0, float(am[7]) / 255.0)
	var pp: Vector2 = xf * (iso(ppos) + Vector2(0, -20))
	lp.append(Vector3(pp.x, pp.y, (120.0 if blackout_t > 0.0 else 330.0) * z))
	lc.append(Color(1.0, 0.9, 0.75, 1.0))
	for tp in torches:
		if lp.size() >= 36:
			break
		if absf(tp.x - ppos.x) + absf(tp.y - ppos.y) > 30.0:
			continue
		var s: Vector2 = xf * (iso(tp) + Vector2(0, -30))
		if s.x < -260.0 or s.y < -260.0 or s.x > vs.x + 260.0 or s.y > vs.y + 260.0:
			continue
		var fl := 0.8 + 0.2 * sin(t_total * 9.0 + tp.x * 3.0 + tp.y)
		lp.append(Vector3(s.x, s.y, 190.0 * z))
		lc.append(Color(tcl.r, tcl.g, tcl.b, 0.85 * fl))
	if mode == "":
		for vl in vil_lights:
			if lp.size() >= 38:
				break
			var vp: Vector2 = xf * (iso(vl[0]) + Vector2(0, -float(vl[3])))
			if vp.x < -260.0 or vp.y < -260.0 or vp.x > vs.x + 260.0 or vp.y > vs.y + 260.0:
				continue
			lp.append(Vector3(vp.x, vp.y, float(vl[1]) * z))
			lc.append(vl[2])
	if portal_on:
		var q: Vector2 = xf * (iso(portal_a) + Vector2(0, -24))
		lp.append(Vector3(q.x, q.y, 190.0 * z))
		lc.append(Color(0.43, 0.7, 1.0, 0.8))
	if gate_on:
		var q2: Vector2 = xf * (iso(gate_p) + Vector2(0, -24))
		lp.append(Vector3(q2.x, q2.y, 190.0 * z))
		lc.append(Color(0.45, 1.0, 0.6, 0.8))
	if not train.is_empty():
		var q3: Vector2 = xf * (iso(train["st"]) + Vector2(0, -30))
		lp.append(Vector3(q3.x, q3.y, 240.0 * z))
		lc.append(Color(0.6, 1.0, 0.82, 0.85))
	if stairs_on:
		var q4: Vector2 = xf * iso(boss_c)
		lp.append(Vector3(q4.x, q4.y, 170.0 * z))
		lc.append(Color(1.0, 0.9, 0.5, 0.8))
	for pj in projs:
		if lp.size() >= 39:
			break
		var pjs: Vector2 = xf * (iso(pj["p"]) + Vector2(0, -16))
		var pjc: Color = pj["col"]
		lp.append(Vector3(pjs.x, pjs.y, 170.0 * z))
		lc.append(Color(pjc.r, pjc.g, pjc.b, 0.85))
	for rg in rings:
		if lp.size() >= 39:
			break
		var rgs: Vector2 = xf * iso(rg["p"])
		var rgc: Color = rg["col"]
		var rk: float = 1.0 - float(rg["t"]) / float(rg["dur"])
		lp.append(Vector3(rgs.x, rgs.y, (120.0 + float(rg["r"]) * 40.0) * z))
		lc.append(Color(rgc.r, rgc.g, rgc.b, 0.7 * rk))
	var n := lp.size()
	while lp.size() < 40:
		lp.append(Vector3(0, 0, 1))
		lc.append(Color(0, 0, 0, 0))
	var ambv := Vector3(float(am[0]) / 255.0, float(am[1]) / 255.0, float(am[2]) / 255.0)
	if nfx > 0.0:
		ambv = ambv.lerp(Vector3(0.20, 0.03, 0.03) if tod_blood else Vector3(0.03, 0.05, 0.13), nfx)
	if dsx > 0.0:
		ambv = ambv.lerp(Vector3(0.30, 0.13, 0.07), clampf(dsx, 0.0, 1.0) * 0.5)
	dark_mat.set_shader_parameter("amb", ambv)
	if _in_village() and mode == "":
		# 村は死に絶えた夜：暗く冷たい青緑の闇にする
		a = minf(0.93, a + 0.1)
		dark_mat.set_shader_parameter("amb", Vector3(0.03, 0.045, 0.075))
	if tp_on():
		a *= 0.0      # 暗さは霞と灯りで出す
	dark_mat.set_shader_parameter("a", minf(0.97, a * dark_k * (0.5 if v25_on else 1.0) * float(gs["dark"])))
	dark_mat.set_shader_parameter("n", n)
	dark_mat.set_shader_parameter("lp", lp)
	dark_mat.set_shader_parameter("lc", lc)
	dark_mat.set_shader_parameter("vsz", vs)

var hud_cache := {}
func hud_tex(k: String) -> Texture2D:
	if hud_cache.has(k):
		return hud_cache[k]
	var path := "res://assets/hud/%s.png" % k
	var tx: Texture2D = null
	if ResourceLoader.exists(path):
		tx = load(path)
	if tx == null:
		var im := Image.load_from_file(path)
		if im != null:
			tx = ImageTexture.create_from_image(im)
	hud_cache[k] = tx
	return tx

func _boss_tex() -> Texture2D:
	if boss_tex.has(floor_no):
		return boss_tex[floor_no]
	var path := "res://assets/boss/b%d.webp" % floor_no
	var tx: Texture2D = null
	if ResourceLoader.exists(path):
		tx = load(path)
	if tx == null:
		var im := Image.load_from_file(path)
		if im != null:
			tx = ImageTexture.create_from_image(im)
	boss_tex.clear()  # 1階層ぶんだけ持つ（大きい絵なので）
	boss_tex[floor_no] = tx
	return tx

## 倒れたとき：ブラウザ版と同じく金貨の1割を失い、村で蘇る（装備と持ち物は無事）
func _player_die() -> void:
	if cheat("god"):
		php = pmaxhp
		return
	if aid.rise_me():
		return
	var lost := int(floor(float(gold) * 0.1))
	gold -= lost
	Smith.on_death(self)
	if mode != "" and not is_guest():
		leave_special()
	php = pmaxhp
	pmp = pmaxmp
	ppos = _safe_pos(village_c + Vector2(0.0, 3.0))
	ptarget = ppos
	moving = false
	atk_target = -1
	eprojs.clear()
	if cam:
		cam.position = iso(ppos)
		cam.reset_smoothing()
	talk.major("あなたは倒れた", "鐘の音が、あなたを呼び戻す", "金貨 %dG を失い、村で目を覚ました" % lost, true)
	msg_text = "あなたは倒れた…　金貨 %dG を失い、村で蘇った" % lost
	msg_t = 4.0

## ポーション（ブラウザ版と同じ回復量と待ち時間）
func drink_pot(t: String) -> void:
	var n: int = pots.get(t, 0)
	if n <= 0:
		msg_text = "%sのポーションがない" % POT_N[t]
		msg_t = 1.5
		return
	if pot_cd[t] > 0.0:
		return
	if t == "hp":
		if php >= pmaxhp:
			return
		php = minf(pmaxhp, php + maxf(50.0, pmaxhp * 0.45))
	elif t == "mp":
		if pmp >= pmaxmp:
			return
		pmp = minf(pmaxmp, pmp + maxf(30.0, pmaxmp * 0.5))
	elif t == "rj":
		if php >= pmaxhp and pmp >= pmaxmp:
			return
		php = minf(pmaxhp, php + pmaxhp * 0.6)
		pmp = minf(pmaxmp, pmp + pmaxmp * 0.6)
	else:
		if php >= pmaxhp:
			return
		php = minf(pmaxhp, php + maxf(120.0, pmaxhp * 0.8))
	pots[t] = n - 1
	sfx("pot")
	pot_cd[t] = 4.0 if (t == "hp" or t == "mp") else 6.0

## 金貨とポーションのドロップ（ブラウザ版 dropLoot と同じ確率）
func _drop_misc(at: Vector2, is_boss: bool, champ: bool) -> void:
	if rng.randf() < (1.0 if is_boss else (0.9 if champ else 0.25)):
		var g := int(round(rng.randf_range(3.0, 9.0) * (1.0 + float(area_lvl) * 0.5) * (1.0 + float(pst.get("gf", 0.0)) / 100.0) * (4.0 if is_boss else 2.0)))
		loot.append({"p": at + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)), "kind": "gold", "amt": g})
	if rng.randf() < (1.0 if is_boss else 0.05):
		var rp := rng.randf()
		loot.append({"p": at + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), "kind": "pot", "type": "hp" if rp < 0.4 else ("mp" if rp < 0.72 else ("rj" if rp < 0.88 else "big"))})

func _update_loot(dt: float) -> void:
	for k in pot_cd:
		pot_cd[k] = maxf(0.0, pot_cd[k] - dt)
	var bexp := false
	for bk in bufs.keys():
		bufs[bk] = float(bufs[bk]) - dt
		if float(bufs[bk]) <= 0.0:
			bufs.erase(bk)
			bexp = true
	if bexp:
		recalc()
	_update_parts(dt)
	_update_fields(dt)
	var ai := aoes.size() - 1
	while ai >= 0:
		aoes[ai]["t"] -= dt
		if aoes[ai]["t"] <= 0.0:
			var ao: Dictionary = aoes[ai]
			if ao.get("pull", false):
				for vi in query(ao["p"], float(ao["r"])):
					var vt: Vector2 = e_pos[vi].lerp(ao["p"], 0.8)
					if walkable(vt.x, vt.y):
						e_pos[vi] = vt
			_area(ao["p"], ao["r"], ao["lo"], ao["hi"], ao["el"], ao["col"], ao["stun"])
			if snd != null:
				snd.play({"fire": "explode", "cold": "ice", "light": "thunder", "arcane": "void", "psn": "poison"}.get(String(ao["el"]), "quake"), -2.0 - ppos.distance_to(ao["p"]) * 0.5, 1.0 if float(ao["r"]) > 2.0 else 1.2)
			sparks(ao["p"], ao["col"], 26 if not a4() else 8, 6.0)
			var aoel: String = String(ao.get("el", "phys"))
			var aoc: Color = ao["col"]
			if not a4():
				add_ring(ao["p"], float(ao["r"]), 0.45, aoc)
				add_ring(ao["p"], float(ao["r"]) * 1.35, 0.7, aoc.lerp(Color(1, 1, 1), 0.5))
			if a4():
				pass
			elif aoel == "fire":
				sparks(ao["p"], Color(1.0, 0.55, 0.15), 22, 3.5)
				sparks(ao["p"], Color(1.0, 0.9, 0.5), 10, 7.0)
			elif aoel == "cold":
				sparks(ao["p"], Color(0.85, 0.96, 1.0), 24, 5.5)
			elif aoel == "light":
				sparks(ao["p"], Color(1.0, 1.0, 0.9), 22, 8.0)
			elif aoel == "pois":
				sparks(ao["p"], Color(0.55, 0.95, 0.3), 18, 2.5)
			shake = maxf(shake, 0.18)
			aoes.remove_at(ai)
		ai -= 1
	var bi2 := beams.size() - 1
	while bi2 >= 0:
		beams[bi2]["t"] -= dt
		if beams[bi2]["t"] <= 0.0:
			beams.remove_at(bi2)
		bi2 -= 1
	var ti := texts.size() - 1
	while ti >= 0:
		texts[ti]["life"] -= dt
		if texts[ti]["life"] <= 0.0:
			texts.remove_at(ti)
		ti -= 1
	var i := loot.size() - 1
	while i >= 0:
		var l: Dictionary = loot[i]
		if l["p"].distance_to(ppos) < 1.0:
			if l["kind"] == "gold":
				gold += int(l["amt"])
				loot.remove_at(i)
				sfx("gold")
			elif int(pots[l["type"]]) < 999:
				pots[l["type"]] = int(pots[l["type"]]) + 1
				msg_text = "%sのポーションを拾った" % POT_N[l["type"]]
				sfx("pick")
				msg_t = 1.5
				loot.remove_at(i)
		i -= 1

func glow(n: Node2D, at: Vector2, r: float, col: Color, a: float) -> void:
	n.draw_texture_rect(glow_tex, Rect2(at - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, Color(col.r, col.g, col.b, a))

func sparks(at: Vector2, col: Color, cnt: int, spd: float = 4.0) -> void:
	for i in cnt:
		if parts.size() > 400:
			break
		var a := rng.randf() * TAU
		var v := rng.randf_range(0.3, 1.0) * spd
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * v, "z": rng.randf_range(0.2, 0.6), "vz": rng.randf_range(0.5, 2.6), "life": rng.randf_range(0.3, 0.7), "max": 0.7, "c": col, "s": rng.randf_range(3.0, 6.0)})

func _update_parts(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var q: Dictionary = parts[i]
		q["life"] -= dt
		if q["life"] <= 0.0:
			parts.remove_at(i)
		else:
			q["p"] += q["v"] * dt
			q["z"] = maxf(0.0, float(q["z"]) + float(q["vz"]) * dt)
			q["vz"] = float(q["vz"]) - 6.0 * dt
		i -= 1

## 光の演出（加算合成の層）
func draw_fx(n: Node2D) -> void:
	if glow_tex == null:
		return
	var f3 := a4()
	for p in ([] if f3 else projs):
		var pc := iso(p["p"]) + Vector2(0, -16)
		var col: Color = p["col"]
		var back: Vector2 = (iso(p["p"] - p["v"] * 0.03) - iso(p["p"]))
		if p.get("line", false):
			glow(n, pc, 12.0, col, 0.7)
		else:
			for k in 5:
				glow(n, pc + back * float(k) * 0.9, 22.0 - float(k) * 3.0, col, 0.75 - float(k) * 0.14)
			for k in 6:
				var sj := Vector2(sin(t_total * 31.0 + float(k) * 5.7), cos(t_total * 27.0 + float(k) * 3.1)) * (3.0 + float(k) * 1.6)
				glow(n, pc + back * float(k) * 1.8 + sj, 4.5 - float(k) * 0.5, col.lerp(Color(1, 1, 1), 0.5), 0.8 - float(k) * 0.1)
			glow(n, pc, 32.0, col, 0.18)
			glow(n, pc, 9.0, Color(1, 1, 1), 0.95)
	if not boss.is_empty() and boss["alive"] and float(boss["tele"]) > 0.0:
		# ボスが技を溜める：赤黒い気がうねり、足元から怨霊のような煙が立ちのぼる
		var bcn: Vector2 = iso(boss["p"])
		var bpu: float = 0.5 + 0.5 * sin(t_total * 18.0)
		glow(n, bcn + Vector2(0, -90), 170.0, Color(1.0, 0.1, 0.05), 0.18 + 0.16 * bpu)
		glow(n, bcn + Vector2(0, -150), 60.0, Color(1.0, 0.25, 0.1), 0.25 + 0.2 * bpu)
		for k in 14:
			var ph3: float = fposmod(t_total * 0.9 + float(k) * 0.071, 1.0)
			var an3: float = float(k) * 2.399 + t_total * 0.8
			var rr3: float = 60.0 * (1.0 - ph3 * 0.5)
			glow(n, bcn + Vector2(cos(an3) * rr3, sin(an3) * rr3 * 0.45 - ph3 * 220.0), 16.0 * (1.0 - ph3 * 0.6), Color(0.9, 0.12, 0.1), 0.65 * (1.0 - ph3))
		for k in 2:
			glow(n, bcn + Vector2(-15.0 + 30.0 * float(k), -168.0), 11.0, Color(1.0, 0.2, 0.1), 0.9)
	if _in_village() and mode == "":
		# 村に漂う冷たい霧と、揺れる鬼火
		for k in 16:
			var fk: float = float(k)
			var fx: float = fposmod(fk * 97.0 + t_total * (6.0 + fk * 0.7), 1500.0) - 750.0
			var fy: float = sin(fk * 1.7 + t_total * 0.2) * 260.0 + (fk - 8.0) * 22.0
			glow(n, iso(ppos) + Vector2(fx, fy), 140.0 + fposmod(fk * 31.0, 60.0), Color(0.55, 0.62, 0.75), 0.055)
		var wpp := iso(wp_pos())
		for q in [Vector2(-52, -73), Vector2(52, -73), Vector2(-30, -9), Vector2(34, -5)]:
			glow(n, wpp + q * 0.74 + Vector2(0, -3), 13.0, Color(0.5, 0.78, 1.0), 0.6 + 0.2 * sin(t_total * 4.0 + q.x))
		glow(n, wpp + Vector2(0, -20), 54.0, Color(0.4, 0.7, 1.0), 0.16 + 0.06 * sin(t_total * 3.0))
		var rps := iso(village_c + Vector2(9.4, 9.6))
		glow(n, rps + Vector2(-1, -146) * 0.74 + Vector2(0, -2), 11.0, Color(1.0, 0.16, 0.08), 0.55 + 0.2 * sin(t_total * 3.1))
		var stp := iso(village_c + Vector2(-2.6, 9.6))
		glow(n, stp + Vector2(-1, -135), 12.0, Color(1.0, 0.16, 0.08), 0.55 + 0.2 * sin(t_total * 3.3))
		glow(n, stp + Vector2(0, -125), 60.0, Color(0.5, 0.08, 0.08), 0.09)
		for k in 5:
			var wk: float = float(k)
			var wp := iso(village_c) + Vector2(sin(t_total * 0.5 + wk * 1.9) * 420.0, -40.0 + cos(t_total * 0.43 + wk * 2.3) * 170.0)
			glow(n, wp, 20.0, Color(0.45, 1.0, 0.8), 0.28 + 0.12 * sin(t_total * 3.0 + wk))
			glow(n, wp, 7.0, Color(0.9, 1.0, 0.95), 0.6)
	for pr in ([] if f3 else eprojs):
		var ep: Vector2 = iso(pr["p"]) + Vector2(0, -22)
		var pel: String = String(pr.get("el", "phys"))
		var pc2 := Color(1.0, 0.35, 0.12) if pel == "fire" else (Color(0.45, 0.8, 1.0) if pel == "cold" else Color(0.85, 0.12, 0.2))
		var eback: Vector2 = iso(pr["p"] - pr["v"] * 0.03) - iso(pr["p"])
		for k in 7:
			var jit := Vector2(sin(t_total * 21.0 + float(k) * 2.1), cos(t_total * 17.0 + float(k) * 1.3)) * float(k) * 0.9
			glow(n, ep + eback * float(k) * 1.1 + jit, 24.0 - float(k) * 2.6, pc2, 0.5 - float(k) * 0.06)
		glow(n, ep, 30.0, Color(pc2.r, pc2.g * 0.5, pc2.b * 0.5), 0.35 + 0.15 * sin(t_total * 25.0))
		glow(n, ep, 10.0, Color(1.0, 0.85, 0.7), 0.95)
	for mz in ([] if f3 else maoes):
		var mk2: float = 1.0 - clampf(float(mz["t"]) / maxf(float(mz["d0"]), 0.01), 0.0, 1.0)
		var mcc: Color = EL_COL.get(mz["el"], Color(0.9, 0.3, 0.2)) if String(mz["el"]) != "phys" else Color(0.9, 0.2, 0.15)
		var mcen: Vector2 = iso(mz["p"])
		glow(n, mcen, float(mz["r"]) * 52.0, mcc, 0.12 + 0.3 * mk2 * (0.6 + 0.4 * sin(t_total * 20.0)))
		for k in 10:
			var ph: float = fposmod(t_total * 0.7 + float(k) * 0.173, 1.0)
			var ang: float = float(k) * 2.399 + t_total * 0.4
			var rr2: float = float(mz["r"]) * 40.0 * (0.25 + 0.75 * fposmod(float(k) * 0.37, 1.0))
			glow(n, mcen + Vector2(cos(ang) * rr2, sin(ang) * rr2 * 0.5 - ph * 70.0 * (0.5 + mk2)), 8.0 * (1.0 - ph), mcc, 0.7 * (1.0 - ph))
	for r in ([] if f3 else rings):
		var k2: float = float(r["t"]) / float(r["dur"])
		var rc: Color = r["col"]
		glow(n, iso(r["p"]) + Vector2(0, -6), float(r["r"]) * 45.0 * (0.5 + 0.6 * k2), rc, (1.0 - k2) * 0.38)
	for ao in ([] if f3 else aoes):
		var ac: Color = ao["col"]
		glow(n, iso(ao["p"]), float(ao["r"]) * 40.0, ac, 0.18 + 0.12 * sin(t_total * 18.0))
		# 落ちてくる光の柱（尾を引く）
		var fall: float = clampf(float(ao["t"]) / 0.6, 0.0, 1.0)
		var tip: Vector2 = iso(ao["p"]) + Vector2(0, -260.0 * fall)
		for k in 8:
			glow(n, tip + Vector2(0, -float(k) * 16.0), 26.0 - float(k) * 2.4, ac, 0.8 - float(k) * 0.09)
		glow(n, tip, 12.0, Color(1, 1, 1), 0.95)
		n.draw_line(tip, tip + Vector2(0, -140.0), Color(ac.r, ac.g, ac.b, 0.5), 3.0)
		n.draw_line(tip, tip + Vector2(0, -140.0), Color(1, 1, 1, 0.7), 1.0)
		n.draw_set_transform(iso(ao["p"]), 0.0, Vector2(1.0, 0.5))
		n.draw_arc(Vector2.ZERO, float(ao["r"]) * 45.0, 0.0, TAU, 40, Color(ac.r, ac.g, ac.b, 0.7), 2.0)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for fd2 in ([] if f3 else fields):
		var fc2: Color = fd2["col"]
		glow(n, iso(fd2["p"]), float(fd2["r"]) * 44.0, fc2, 0.22 + 0.08 * sin(t_total * 7.0))
		n.draw_set_transform(iso(fd2["p"]), 0.0, Vector2(1.0, 0.5))
		n.draw_arc(Vector2.ZERO, float(fd2["r"]) * 45.0, 0.0, TAU, 48, Color(fc2.r, fc2.g, fc2.b, 0.55), 2.0)
		for rk in 6:
			var ra: float = t_total * 0.9 + float(rk) * TAU / 6.0
			n.draw_line(Vector2(cos(ra), sin(ra)) * float(fd2["r"]) * 38.0, Vector2(cos(ra + 0.5), sin(ra + 0.5)) * float(fd2["r"]) * 45.0, Color(fc2.r, fc2.g, fc2.b, 0.6), 1.5)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for mt in 9:
			var mph: float = fposmod(t_total * 0.6 + float(mt) * 0.113, 1.0)
			var mang: float = float(mt) * 2.399
			var mrr: float = float(fd2["r"]) * 40.0 * fposmod(float(mt) * 0.41, 1.0)
			glow(n, iso(fd2["p"]) + Vector2(cos(mang) * mrr, sin(mang) * mrr * 0.5 - mph * 60.0), 7.0 * (1.0 - mph), fc2, 0.8 * (1.0 - mph))
		for q2 in 4:
			var fa := t_total * 1.3 + float(q2) * 1.57
			glow(n, iso(fd2["p"] + Vector2.from_angle(fa) * float(fd2["r"]) * 0.6) + Vector2(0, -14.0 - 10.0 * sin(t_total * 5.0 + float(q2))), 14.0, fc2, 0.6)
	for bm in ([] if f3 else beams):
		var ba: Vector2 = iso(bm["a"]) + Vector2(0, -26)
		var bb: Vector2 = iso(bm["b"]) + Vector2(0, -26)
		var bc: Color = bm["col"]
		var bl: float = ba.distance_to(bb)
		var seg: int = clampi(int(bl / 22.0), 3, 24)
		var dirb: Vector2 = (bb - ba).normalized()
		var nrm := Vector2(-dirb.y, dirb.x)
		var fl: float = floor(t_total * 40.0)
		var pts: PackedVector2Array = PackedVector2Array()
		for k in seg + 1:
			var u: float = float(k) / float(seg)
			var amp: float = 9.0 * sin(u * PI)
			var rj: float = sin(fl * 12.9898 + float(k) * 78.233) * 43758.5453
			rj = (rj - floor(rj)) * 2.0 - 1.0
			pts.append(ba.lerp(bb, u) + nrm * rj * amp)
		for k in seg:
			n.draw_line(pts[k], pts[k + 1], Color(bc.r, bc.g, bc.b, 0.35), 7.0)
			n.draw_line(pts[k], pts[k + 1], Color(bc.r, bc.g, bc.b, 0.8), 3.0)
			n.draw_line(pts[k], pts[k + 1], Color(1, 1, 1, 0.95), 1.2)
		for k in 6:
			glow(n, ba.lerp(bb, float(k) / 5.0), 22.0, bc, 0.35)
		glow(n, ba, 26.0, Color(1, 1, 1), 0.5)
		glow(n, bb, 24.0, bc, 0.7)
	for q in parts:
		var u: float = clampf(float(q["life"]) / float(q["max"]), 0.0, 1.0)
		var qc: Color = q["c"]
		glow(n, iso(q["p"]) + Vector2(0, -float(q["z"]) * 32.0 - 8.0), float(q["s"]) * (0.6 + 0.4 * u), qc, u)
	var tcl := Color(AMB[floor_no - 1][5] / 255.0, AMB[floor_no - 1][6] / 255.0, AMB[floor_no - 1][7] / 255.0)
	for tp in torches:
		if absf(tp.x - ppos.x) + absf(tp.y - ppos.y) > 30.0:
			continue
		if expl.size() == MW * MH and expl[int(floor(tp.y)) * MW + int(floor(tp.x))] == 0:
			continue
		var fl := 0.8 + 0.2 * sin(t_total * 9.0 + tp.x * 3.0 + tp.y)
		glow(n, iso(tp) + Vector2(0, -32), 40.0 * fl, tcl, 0.45)
	if portal_on:
		glow(n, iso(portal_a) + Vector2(0, -28), 46.0, Color(0.45, 0.75, 1.0), 0.4)
		if mode == "":
			glow(n, iso(portal_b()) + Vector2(0, -28), 46.0, Color(0.45, 0.75, 1.0), 0.4)
	if gate_on:
		glow(n, iso(gate_p) + Vector2(0, -28), 46.0, Color(0.45, 1.0, 0.6), 0.4)
	for l in loot:
		if l["kind"] == "gold":
			var sp := sin(t_total * 4.0 + l["p"].x * 7.0)
			if sp > 0.75:
				glow(n, iso(l["p"]) + Vector2(2, -6), 9.0, Color(1.0, 0.94, 0.63), (sp - 0.75) * 4.0)
	for g in ground:
		var rar: String = g["item"].get("rar", "normal")
		if rar == "unique" or rar == "set" or rar == "elite":
			glow(n, iso(g["p"]) + Vector2(0, -8), 22.0, Items.color_of(g["item"]), 0.3 + 0.12 * sin(t_total * 2.5 + g["p"].x))

func sfx(k: String) -> void:
	if snd != null:
		snd.sfx(k)

func ftext(at: Vector2, t: String, col: Color, size: int = 13) -> void:
	texts.append({"p": at, "t": t, "c": col, "s": size, "life": 1.1})
	if texts.size() > 60:
		texts.remove_at(0)

## 強化技・常時効果・オーラの効果を能力に加える（ブラウザ版 recalc の該当部分）
func _skill_mods(t: Dictionary) -> void:
	var add := func(k: String, v: float) -> void: t[k] = float(t.get(k, 0.0)) + v
	for id in bufs:
		if float(bufs[id]) > 0.0 and SkData.BUFF.has(id):
			var l := maxi(1, maxi(sk_level(id), int(buf_lv.get(id, 0))) if not aid.SHARE.has(id) else int(buf_lv.get(id, sk_level(id))))
			var m: Dictionary = SkData.BUFF[id]["mods"]
			for k in m:
				add.call(k, float(m[k][0]) + float(m[k][1]) * float(l))
	for id in SkData.PAS:
		var pl := sk_level(id)
		if pl > 0 and sk_ids().has(id):
			var pm: Dictionary = SkData.PAS[id]
			for k in pm:
				add.call(k, float(pm[k][0]) + float(pm[k][1]) * float(pl))
	if sk_ids().has("mastery"):
		add.call("ed", 8.0 * float(sk_level("mastery")))
	if sk_ids().has("iron"):
		add.call("defP", 12.0 * float(sk_level("iron")))
		add.call("hp", 6.0 * float(sk_level("iron")))
	if aura != "":
		var al := sk_level(aura)
		if al <= 0:
			aura = ""
		elif aura == "aurafire":
			add.call("fireDmg", 3.0 + 2.2 * float(al))
			add.call("fres", 10.0 + 2.0 * float(al))
		elif aura == "auracold":
			add.call("cres", 15.0 + 2.0 * float(al))
		elif aura == "auralight":
			add.call("lres", 15.0 + 2.0 * float(al))
		else:
			add.call("regen", 1.0 + 0.6 * float(al))
			add.call("allres", 5.0 + float(al))

func sk_castable(id: String) -> bool:
	return SkData.SK.has(id) and String(SkData.SK[id]["kind"]) != "passive"

func sk_ok(id: String) -> bool:
	if not SkData.SK.has(id):
		return false
	var S: Dictionary = SkData.SK[id]
	if not SK_KINDS.has(S["kind"]):
		return false
	if S["kind"] == "gx" and not GX_KINDS.has(S["g"]["t"]):
		return false
	return true

## その職で使える技（ブラウザ版のツリー順。まだ移していない種類の技は除く）
func sk_ids() -> Array:
	if sk_cache_cls == cls:
		return sk_cache
	var out: Array = []
	for id in SkData.TREE.get(cls, {"ids": []})["ids"]:
		if sk_ok(id):
			out.append(id)
	sk_cache = out
	sk_cache_cls = cls
	return out

func sk_cast_ids() -> Array:
	var out: Array = []
	for id in sk_ids():
		if sk_castable(id):
			out.append(id)
	return out

var all_sk := 0
func sk_level(id: String) -> int:
	if id == "attack":
		return 1
	var sb := int(sk_lv.get(id, 0))
	return sb + all_sk if sb > 0 else 0      # 「全スキル+」は、覚えた技だけに効く

## その職の最初の技を1レベルで持つ（ブラウザ版 newPlayer）
func _init_skills() -> void:
	if not SkData.TREE.has(cls):
		return
	var rt: String = SkData.TREE[cls]["right"]
	if int(sk_lv.get(rt, 0)) <= 0:
		sk_lv[rt] = 1

func add_stat(k: String) -> void:
	if stat_pts <= 0:
		return
	stat_pts -= 1
	match k:
		"str":
			bonus_str += 1
		"dex":
			bonus_dex += 1
		"vit":
			bonus_vit += 1
		"ene":
			bonus_ene += 1
	recalc()
	save_game()

func add_skill(id: String) -> void:
	if skill_pts <= 0 or not SkData.SK.has(id):
		return
	if plvl < int(SkData.SK[id]["req"]):
		msg_text = "%s はレベル %d から覚えられる" % [SkData.SK[id]["n"], int(SkData.SK[id]["req"])]
		msg_t = 2.0
		return
	var mx: int = int(SkData.MAXLV.get(cls, {}).get(id, 20))
	if int(sk_lv.get(id, 0)) >= mx:
		msg_text = "%s はこれ以上上げられない（上限 %d）" % [SkData.SK[id]["n"], mx]
		msg_t = 2.0
		return
	for pq in SkData.PRE.get(id, []):
		if int(sk_lv.get(String(pq[0]), 0)) < int(pq[1]) and SkData.SK.has(pq[0]):
			msg_text = "先に %s を Lv%d にする必要がある" % [SkData.SK[pq[0]]["n"], int(pq[1])]
			msg_t = 2.5
			return
	skill_pts -= 1
	sk_lv[id] = int(sk_lv.get(id, 0)) + 1
	recalc()
	save_game()

func char_panel() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - 430.0, 92.0, 860.0, 480.0)

func char_stat_card(i: int) -> Rect2:
	var pr := char_panel()
	return Rect2(pr.position.x + 16.0 + float(i % 2) * 138.0, pr.position.y + 94.0 + float(i / 2) * 72.0, 134.0, 66.0)

func char_stat_btn(i: int) -> Rect2:
	var c := char_stat_card(i)
	return Rect2(c.end.x - 30.0, c.position.y + 5.0, 24.0, 22.0)

var sk_lay_cls := ""
var sk_lay: Array = []     # [{n, col, ids}] 段ごとの並び
var sk_pos: Dictionary = {}  # id → [col, row]
var sk_cols := 1
var sk_rows := 1

func _sk_layout() -> void:
	if sk_lay_cls == cls and not sk_lay.is_empty():
		return
	sk_lay_cls = cls
	sk_lay = []
	sk_pos = {}
	var have: Array = sk_ids()
	var used := {}
	for g in SkTree.ROWS.get(cls, []):
		var ids: Array = []
		for id in g[1]:
			if have.has(id) and not used.has(id):
				ids.append(id)
				used[id] = true
		var gk := 0
		while gk < ids.size():
			sk_lay.append({"n": g[0] if gk == 0 else String(g[0]) + " ②", "ids": ids.slice(gk, gk + 6)})
			gk += 6
	var extra: Array = []
	for id in have:
		if not used.has(id):
			extra.append(id)
	var k := 0
	while k < extra.size():
		sk_lay.append({"n": "上級技" if k == 0 else "上級技 ②", "ids": extra.slice(k, k + 6)})
		k += 6
	sk_cols = sk_lay.size()
	sk_rows = 1
	for ci in sk_lay.size():
		var ids2: Array = sk_lay[ci]["ids"]
		sk_rows = maxi(sk_rows, ids2.size())
		for ri in ids2.size():
			sk_pos[ids2[ri]] = [ci, ri]

func sk_col_w() -> float:
	_sk_layout()
	return minf(92.0, 548.0 / float(maxi(1, sk_cols)))

func sk_pitch() -> float:
	_sk_layout()
	return clampf(340.0 / float(maxi(1, sk_rows)), 46.0, 58.0)

func char_sk_row(i: int) -> Rect2:
	_sk_layout()
	var pr := char_panel()
	var id: String = sk_ids()[i]
	var cp: Array = sk_pos.get(id, [0, 0])
	var w := sk_col_w()
	var ph := sk_pitch()
	return Rect2(pr.position.x + 302.0 + float(cp[0]) * w, pr.position.y + 78.0 + float(cp[1]) * ph, w - 4.0, ph - 2.0)

func char_sk_icon(i: int) -> Rect2:
	var r := char_sk_row(i)
	var sz := minf(36.0, maxf(26.0, sk_pitch() - 22.0))
	return Rect2(r.position.x + (r.size.x - sz) * 0.5, r.position.y + 2.0, sz, sz)

func char_sk_plus(i: int) -> Rect2:
	var ic := char_sk_icon(i)
	return Rect2(ic.end.x - 10.0, ic.position.y - 6.0, 17.0, 17.0)

func _char_mouse(p: Vector2, right: bool) -> void:
	if not char_panel().has_point(p):
		char_open = false
		return
	var keys := ["str", "dex", "vit", "ene"]
	for i in 4:
		if char_stat_btn(i).has_point(p):
			add_stat(keys[i])
			return
	var ids := sk_ids()
	for i in ids.size():
		var r := char_sk_row(i)
		if r.has_point(p):
			if char_sk_plus(i).has_point(p):
				add_skill(ids[i])
			elif sk_level(ids[i]) > 0 and sk_castable(ids[i]):
				sk_right = ids[i]
				_class_skills()
			return

func sk_mana(id: String, l: int) -> float:
	if id == "attack":
		return 0.0
	var m: Array = SkData.SK[id]["m"]
	return float(m[0]) + float(m[1]) * float(l)

func sk_el(id: String) -> String:
	if EL_OVR.has(id):
		return EL_OVR[id]
	var S: Dictionary = SkData.SK[id]
	if S["kind"] == "gx":
		return String(S["g"].get("el", "phys"))
	return String(S.get("el", "phys"))

func sk_color(id: String) -> Color:
	if id == "attack":
		return Color(1, 0.9, 0.7)
	if EL_OVR.has(id):
		return EL_COL[EL_OVR[id]]
	var c: Array = SkData.SK[id]["col"]
	return Color(float(c[0]), float(c[1]), float(c[2]))

func smult() -> float:
	return 1.0 + (float(p_ene) * 0.6 + float(pst.get("spellP", 0.0))) / 100.0

func _sk_melee(id: String) -> bool:
	if id == "attack":
		return MELEE_CLS.has(cls) or cls == "archer"
	var S: Dictionary = SkData.SK[id]
	var k: String = S["kind"]
	if k == "gx":
		return S["g"].has("m")
	return k == "melee" or k == "cry" or k == "quake" or k == "leap" or k == "arrow"

func _mk_sk(id: String) -> Dictionary:
	var cast := 0.62
	var nm := "通常攻撃"
	if id != "attack":
		cast = float(SkData.SK[id]["cast"])
		nm = SkData.SK[id]["n"]
	var l := maxi(1, sk_level(id))
	return {"id": id, "n": nm, "kind": "w", "mp": sk_mana(id, l), "cd": cast * (float(pst["atkT"]) if _sk_melee(id) else float(pst.get("castT", 0.68))), "col": sk_color(id), "lv": l}

## 技の割当：左=通常攻撃、右=選んだ技(F1〜F7で選ぶ)、E=次に使える技
func _class_skills() -> void:
	if not SkData.TREE.has(cls):
		return
	_init_skills()
	if sk_level(sk_right) <= 0 or not sk_cast_ids().has(sk_right):
		sk_right = SkData.TREE[cls]["right"]
	var e_id: String = sk_right
	var ids := sk_cast_ids()
	for k in range(ids.size() - 1, -1, -1):
		if sk_level(ids[k]) > 0 and ids[k] != sk_right and String(SkData.SK[ids[k]]["kind"]) != "aura":
			e_id = ids[k]
			break
	skills = [_mk_sk("attack"), _mk_sk(sk_right), _mk_sk(e_id)]

## 命中・会心・ダメージ（ブラウザ版 playerStrike と同じ式）
func strike(i: int, mult: float, ar_m: float) -> bool:
	if e_alive[i] == 0:
		return false
	var ex: Array = MonData.EXT.get(mon_types[e_type[i]], [10.0, 30.0, 1.0])
	var mdef: float = float(ex[0]) * (1.0 + float(area_lvl) * 0.07) * (1.0 + float(e_vi[i]) * 0.06)
	var ar: float = float(pst["ar"]) * ar_m
	var ch := clampf(1.2 * ar / (ar + mdef) * 2.0 * float(plvl) / float(plvl + area_lvl), 0.05, 0.95)
	if rng.randf() > ch:
		ftext(e_pos[i], "ミス", Color(0.67, 0.67, 0.67), 12)
		sfx("miss")
		return false
	var d: float = rng.randf_range(float(pst["dMin"]), float(pst["dMax"])) * mult * (1.0 + float(pst["ed"]) / 100.0)
	var crit: bool = rng.randf() < (float(pst["crit"]) + crit_add) / 100.0
	if crit:
		d *= 2.0 + float(pst.get("critDmg", 0.0)) / 100.0
	_mon_take(i, d, "phys", true, crit)
	if float(pst.get("fireDmg", 0.0)) > 0.0 and e_alive[i] == 1:
		deal(i, float(pst["fireDmg"]) * rng.randf_range(0.8, 1.2), "fire")
	return true

## 魔法など、必ず当たるダメージ（ブラウザ版 dealMon。属性ごとに数字の色が変わる）
func deal(i: int, d: float, el: String) -> void:
	_mon_take(i, d, el, false, false)

func _wroll(mult: float) -> float:
	return rng.randf_range(float(pst["dMin"]), float(pst["dMax"])) * mult * (1.0 + float(pst["ed"]) / 100.0)

func _others(c: Vector2, r: float, d: float) -> void:
	d = maxf(1.0, round(d))
	if not boss.is_empty() and boss["alive"] and boss["p"].distance_to(c) <= r + 1.2:
		ftext(boss["p"], str(int(d)), Color(1, 1, 1))
		boss_hurt(d)
	for sp in specials:
		if sp["hp"] > 0.0 and sp["p"].distance_to(c) <= r + 0.9:
			ftext(sp["p"], str(int(d)), Color(1, 1, 1))
			special_hurt(sp, d)

func _strike_others(c: Vector2, r: float, mult: float) -> void:
	_others(c, r, _wroll(mult))

func _area(c: Vector2, r: float, lo: float, hi: float, el: String, col: Color, stun: float = 0.0, chill: float = 0.0) -> void:
	fx_ev("nova" if c.distance_to(ppos) < 0.1 else "boom", c, r, el, col)
	for i in query(c, r + 0.4):
		deal(i, rng.randf_range(lo, hi), el)
		if e_alive[i] == 1:
			if stun > 0.0:
				e_stun[i] = maxf(e_stun[i], stun)
			if chill > 0.0:
				e_slow[i] = maxf(e_slow[i], chill)
	_others(c, r, rng.randf_range(lo, hi))
	if not a4():
		add_ring(c, r, 0.4, col)

func _dm(id: String, l: int) -> Array:
	var S: Dictionary = SkData.SK[id]
	var dm: Array = S["g"]["dm"] if (S["kind"] == "gx" and S["g"].has("dm")) else S.get("dm", [1, 0, 2, 0])
	var sm := smult()
	return [(float(dm[0]) + float(dm[1]) * float(l)) * sm, (float(dm[2]) + float(dm[3]) * float(l)) * sm]

func _shoot(dir_ang: float, speed: float, dmg: float, el: String, col: Color, pierce: int, extra: Dictionary = {}) -> void:
	var v := Vector2.from_angle(dir_ang)
	var pr := {"p": ppos + v * 0.5, "v": v * speed, "life": 1.1 if extra.has("pm") else 1.6, "dmg": dmg, "r": 0.55, "pierce": pierce, "hit": {}, "boom": 0.0, "col": col, "line": extra.has("pm"), "el": el}
	for k in extra:
		pr[k] = extra[k]
	pr["sk"] = cur_sk
	projs.append(pr)

## 技の発動（ブラウザ版 castSkill / gxCast の種類ごとの処理）
func _cast(sk: Dictionary, target: Vector2, dir: Vector2, ang: float) -> void:
	Smith.on_attack(self, _sk_melee(String(sk["id"])))
	cur_sk = String(sk["id"])
	if String(sk["id"]) != "attack":
		var s0: Dictionary = SkData.SK[sk["id"]]
		var ac := String(s0.get("g", {}).get("act", ""))
		var kd := String(s0["kind"])
		if ac != "":
			anim(ac)
		elif String(sk["id"]) == "whirl" or (kd == "gx" and String(s0["g"]["t"]) == "cleave" and float(s0["g"]["arc"]) > 6.2):
			anim("spin")
		elif kd in ["buff", "aura", "heal", "nova", "smite", "divine", "zone", "meteor", "skelwar", "raise", "curse", "chaos", "cexp", "proj", "beam", "chain", "cone", "drain", "cry", "tele"] or (kd == "gx" and not s0["g"].has("m")):
			anim("cast")
	var id: String = sk["id"]
	var l: int = sk["lv"]
	var col: Color = sk["col"]
	cast_at = target
	_cast_sfx(id)
	if id != "attack" and a4():
		fx_ev("cast", ppos, 1.0, sk_el(id), col)
	if id == "attack":
		var awt: String = pst.get("wt", "fist")
		if awt == "bow" or awt == "xbow":
			_shoot(ang, 16.0, _wroll(1.0), "phys", Color(0.92, 0.88, 0.75), 0, {"pm": 1.0, "arM": 1.0})
		elif awt == "staff" or awt == "wand":
			_shoot(ang, 17.0, maxf(1.0, _wroll(1.0) * smult()), "arcane", Color(0.78, 0.6, 1.0), 0)
		else:
			_melee_one(1.0, 1.0, ang, dir, col, 1.6)
		return
	var S: Dictionary = SkData.SK[id]
	var el := sk_el(id)
	match String(S["kind"]):
		"buff":
			if SkData.BUFF.has(id):
				var bd: Array = SkData.BUFF[id]["dur"]
				bufs[id] = float(bd[0]) + float(bd[1]) * float(l)
				buf_lv[id] = l
				if cls == "healer" and aid.SHARE.has(id):
					aid.share(id, l, ppos)
				recalc()
				add_ring(ppos, 1.8, 0.5, col)
				msg_text = "%s を発動" % String(S["n"])
				msg_t = 1.5
		"aura":
			if aura == id:
				aura = ""
				msg_text = "%s を解除" % String(S["n"])
			else:
				aura = id
				msg_text = "%s 発動" % String(S["n"])
				add_ring(ppos, 3.0, 0.5, Color(1.0, 0.85, 0.56))
			msg_t = 1.5
			recalc()
		"melee":
			if id == "whirl":
				var wm := 0.8 + 0.08 * float(l - 1) + 0.04 * float(sk_level("power"))
				for i in query(ppos, 2.5):
					strike(i, wm, 1.0)
				_strike_others(ppos, 2.1, wm)
				add_ring(ppos, 2.2, 0.4, col)
			elif id == "stab":
				_melee_one(1.7 + 0.15 * float(l), 1.6, ang, dir, col, 1.4)
			else:
				_melee_one(1.5 + 0.2 * float(l - 1), 1.5, ang, dir, col, 2.0)
		"proj":
			var a := _dm(id, l)
			_shoot(ang, 16.0, rng.randf_range(a[0], a[1]), el, col, int(S.get("pierce", 0)))
		"meteor":
			var a2 := _dm(id, l)
			aoes.append({"p": clamp_target(ppos, target, 12.0), "t": 0.6, "r": 2.3, "lo": a2[0], "hi": a2[1], "el": "fire", "col": col, "stun": 0.0})
		"nova":
			var a3 := _dm(id, l)
			_area(ppos, 3.6, a3[0], a3[1], "cold", col, 0.0, 2.5 + 0.3 * float(l))
		"beam":
			var a4 := _dm(id, l)
			var ln := 10.0
			var tt := 0.3
			while tt < 10.0:
				if not walkable(ppos.x + dir.x * tt, ppos.y + dir.y * tt):
					ln = tt
					break
				tt += 0.3
			for i in query(ppos + dir * ln * 0.5, ln * 0.5 + 1.5):
				var rv := e_pos[i] - ppos
				var al := rv.dot(dir)
				if al > 0.0 and al <= ln + 0.4 and absf(rv.x * dir.y - rv.y * dir.x) < 1.0:
					deal(i, rng.randf_range(a4[0], a4[1]), "light")
			if not boss.is_empty() and boss["alive"]:
				var bv: Vector2 = boss["p"] - ppos
				if bv.dot(dir) > 0.0 and bv.dot(dir) <= ln + 1.0 and absf(bv.x * dir.y - bv.y * dir.x) < 1.6:
					_others(boss["p"], 0.1, rng.randf_range(a4[0], a4[1]))
			beams.append({"a": ppos, "b": ppos + dir * ln, "t": 0.2, "col": col, "k": "beam", "w": 0.55, "el": "light"})
		"cone":
			var a5 := _dm(id, l)
			for i in query(ppos, 5.0):
				var cv := e_pos[i] - ppos
				if absf(angle_difference(ang, cv.angle())) < 0.62:
					deal(i, rng.randf_range(a5[0], a5[1]), "fire")
			_others(ppos + dir * 2.2, 1.4, rng.randf_range(a5[0], a5[1]))
			if a4():
				for q in 9:
					var fa := ang + rng.randf_range(-0.5, 0.5)
					fxq.append({"k": "boom", "p": ppos + Vector2.from_angle(fa) * (0.9 + 0.42 * float(q)), "a": 0.0, "r": 0.7 + 0.1 * float(q), "arc": 0.0, "col": col, "w": "fire", "i": 0})
			else:
				add_ring(ppos, 4.5, 0.3, col, ang, 1.24)
		"chain":
			var a6 := _dm(id, l)
			var nmax := mini(14, 3 + (l >> 2))
			var cur := -1
			var bd := 99.0
			for i in query(ppos, 10.0):
				var q: float = e_pos[i].distance_to(target) + e_pos[i].distance_to(ppos) * 0.3
				if q < bd:
					bd = q
					cur = i
			var from := ppos
			var done := {}
			var hops := 0
			while cur >= 0 and hops < nmax:
				done[cur] = true
				beams.append({"a": from, "b": e_pos[cur], "t": 0.2, "col": col})
				from = e_pos[cur]
				deal(cur, rng.randf_range(a6[0], a6[1]), "light")
				hops += 1
				var nxt := -1
				var nd := 5.0
				for j in query(from, 5.0):
					if not done.has(j) and e_pos[j].distance_to(from) < nd:
						nd = e_pos[j].distance_to(from)
						nxt = j
				cur = nxt
			if hops == 0:
				_others(ppos + dir * 3.0, 3.0, rng.randf_range(a6[0], a6[1]))
		"cry":
			var r := 4.0 + 0.15 * float(l)
			for i in query(ppos, r):
				e_stun[i] = maxf(e_stun[i], 1.5 + 0.2 * float(l))
			add_ring(ppos, r, 0.5, col)
			shake = maxf(shake, 0.15)
		"quake":
			var qm := 1.0 + 0.12 * float(l)
			for i in query(ppos, 4.2):
				if strike(i, qm, 1.2) and e_alive[i] == 1:
					e_stun[i] = maxf(e_stun[i], 0.8 + 0.05 * float(l))
			_strike_others(ppos, 4.2, qm)
			add_ring(ppos, 4.2, 0.45, col)
			shake = maxf(shake, 0.25)
		"leap":
			leap_from = ppos
			leap_to = clamp_target(ppos, target, 7.0)
			leap_t = 0.28
			leap_wm = (1.4 + 0.15 * float(l)) if id == "l_jump" else 0.9 + 0.1 * float(l)
			p_inv = maxf(p_inv, 0.3)
			moving = false
		"tele":
			var to := ppos
			if id == "teleport":
				if target.distance_to(ppos) <= 15.0 and walkable(target.x, target.y):
					to = target
				else:
					msg_text = "そこには移動できない"
					msg_t = 1.2
					pmp = minf(pmaxmp, pmp + float(sk["mp"]))
					return
			elif id == "evade" or id == "z_backstep" or id == "n_kawarimi":
				smoke(ppos, Color(0.8, 0.78, 0.74), 1.4)
				p_inv = maxf(p_inv, 0.8)
				to = clamp_target(ppos, ppos - dir * 6.0, 6.0)
			else:
				to = clamp_target(ppos, target, 8.0)
			add_ring(ppos, 1.4, 0.3, col)
			ppos = to
			ptarget = to
			moving = false
			p_inv = maxf(p_inv, 0.3)
			add_ring(ppos, 1.4, 0.3, col)
			if id == "shadowstep" or id == "z_vanish":
				var nb := -1
				var nbd := 3.0
				for i in query(ppos, 3.0):
					if e_pos[i].distance_to(ppos) < nbd:
						nbd = e_pos[i].distance_to(ppos)
						nb = i
				if nb >= 0:
					strike(nb, 1.3 + 0.12 * float(l), 1.5)
		"heal":
			if not aid.one((20.0 + 9.0 * float(l) + float(p_ene) * 0.6) * heal_k(), 0.08 * heal_k(), 1.7):
				fx_ev("heal", ppos, 1.7, "light", Color(0.6, 1.0, 0.65))
				php = minf(pmaxhp, php + (20.0 + 9.0 * float(l) + pmaxhp * 0.08 + float(p_ene) * 0.6) * heal_k())
				add_ring(ppos, 1.4, 0.6, Color(0.55, 1.0, 0.69))
		"smite":
			var sm := smult()
			aoes.append({"p": clamp_target(ppos, target, 9.0), "t": 0.25, "r": 2.3, "lo": (14.0 + 9.0 * float(l)) * sm, "hi": (24.0 + 12.0 * float(l)) * sm, "el": "light", "col": col, "stun": 0.0})
			php = minf(pmaxhp, php + pmaxhp * (0.04 + 0.004 * float(l)) * heal_k())
		"divine":
			var a7 := _dm(id, l)
			_area(ppos, 5.0, a7[0], a7[1], "light", col, 0.5)
			php = minf(pmaxhp, php + pmaxhp * (0.3 + 0.01 * float(l)) * heal_k())
			aid.all(ppos, 5.0, 0.0, (0.3 + 0.01 * float(l)) * heal_k())
		"zone":
			var zc := clamp_target(ppos, target, 9.0)
			if id == "sanctuary":
				fields.append({"p": ppos, "r": 3.2, "t": 11.0, "tick": 0.0, "every": 1.0, "lo": 5.0 + 2.0 * float(l - 1), "hi": 5.0 + 2.0 * float(l - 1), "el": "light", "col": col, "heal": 0.014 + 0.002 * float(l - 1), "wm": 0.0, "chill": 0.0})
			else:
				fields.append({"p": zc, "r": 3.2, "t": 2.6, "tick": 0.0, "every": 0.22, "lo": 0.0, "hi": 0.0, "el": "phys", "col": col, "heal": 0.0, "wm": 0.44 + 0.04 * float(l - 1), "chill": 0.0})
		"skelwar":
			var life := 53.0 + 3.0 * float(l - 1)
			_add_ally("skeleton", ppos + Vector2(1.2, 0.4), life, 1.0 + 0.1 * float(l), 1.0 + 0.08 * float(l), "骸骨兵")
			_add_ally("archer", ppos + Vector2(-1.0, 0.8), life, 1.0 + 0.1 * float(l), 1.0 + 0.08 * float(l), "骸骨射手")
			add_ring(ppos, 2.0, 0.5, col)
		"raise":
			var mxn := 3 + (l - 1)
			var perm := 0
			for al2 in allies:
				if al2["life"] > 900.0:
					perm += 1
			var ci := _corpse_near(clamp_target(ppos, target, 10.0), 4.0)
			if perm >= mxn:
				msg_text = "従者はこれ以上増やせない（最大 %d体）" % mxn
				msg_t = 2.0
			elif ci < 0:
				msg_text = "近くに死体がない"
				msg_t = 1.5
			else:
				var cp: Dictionary = corpses[ci]
				corpses.remove_at(ci)
				_add_ally(mon_types[cp["type"]], cp["p"], 9999.0, 1.0 + 0.1 * float(l), 1.0 + 0.08 * float(l), "従者")
				add_ring(cp["p"], 1.6, 0.5, col)
		"cexp":
			var ct := clamp_target(ppos, target, 10.0)
			var done2 := 0
			for q in 3:
				var cj := _corpse_near(ct, 4.0)
				if cj < 0:
					break
				var cq: Dictionary = corpses[cj]
				corpses.remove_at(cj)
				var cd2: float = float(cq["hp"]) * (0.38 + 0.03 * float(l - 1))
				_area(cq["p"], 2.2, cd2, cd2, "fire", Color(1.0, 0.55, 0.2))
				sparks(cq["p"], Color(1.0, 0.5, 0.2), 20, 6.0)
				done2 += 1
			if done2 == 0:
				msg_text = "近くに死体がない"
				msg_t = 1.5
			else:
				sfx("boom")
		"curse":
			var cc := clamp_target(ppos, target, 9.0)
			for i in query(cc, 3.4):
				e_curse[i] = maxf(e_curse[i], 8.0 + float(l - 1))
			add_ring(cc, 3.4, 0.6, col)
		"drain":
			var a8 := _dm(id, l)
			var dt2 := clamp_target(ppos, target, 9.0)
			var bi3 := -1
			var bd3 := 4.0
			for i in query(dt2, 4.0):
				if e_pos[i].distance_to(dt2) < bd3:
					bd3 = e_pos[i].distance_to(dt2)
					bi3 = i
			if bi3 >= 0:
				var dd3 := rng.randf_range(a8[0], a8[1])
				beams.append({"a": ppos, "b": e_pos[bi3], "t": 0.25, "col": col})
				deal(bi3, dd3, "arcane")
				php = minf(pmaxhp, php + dd3 * 0.4)
		"chaos":
			chs.cast(clamp_target(ppos, target, 10.0), l)
		"arrow":
			var A: Dictionary = S["arr"]
			var n := int(A["n"]) + (int(A["nl"]) if l >= 2 else 0)
			var mult: float = float(A["mult"][0]) + float(A["mult"][1]) * float(l - 1)
			var ex := {"pm": mult, "arM": float(A["arM"])}
			if A.has("xd"):
				ex["xd"] = [float(A["xd"][0][0]) + float(A["xd"][0][1]) * float(l - 1), float(A["xd"][1][0]) + float(A["xd"][1][1]) * float(l - 1)]
				ex["boom"] = float(A["expl"])
			if A.has("chill"):
				ex["chill"] = float(A["chill"][0]) + float(A["chill"][1]) * float(l - 1)
			for q in n:
				_shoot(ang + (float(q) - float(n - 1) * 0.5) * float(A["spread"]), float(A["speed"]), _wroll(mult), String(A["el"]), col, int(A["pierce"]), ex)
		"gx":
			var g: Dictionary = S["g"]
			var gd := _dm(id, l) if g.has("dm") else [1.0, 2.0]
			match String(g["t"]):
				"volley":
					var gn := mini(15, int(g["n"]) + (int(floor(float(l) / float(g["nl"]))) if g.has("nl") else 0))
					for q in gn:
						_shoot(ang + ((float(q) - float(gn - 1) * 0.5) * float(g["sp"]) if gn > 1 else 0.0), float(g.get("v", 11)), rng.randf_range(gd[0], gd[1]), el, col, int(g.get("pierce", 0)))
				"nova":
					var gr := minf(14.0, float(g["R"]) + float(g.get("Rl", 0)) * float(l))
					var before := php
					_area(ppos, gr, gd[0], gd[1], el, col, float(g.get("ft", 0.0)) if g.get("fx", "") == "stun" else 0.0, float(g.get("ft", 0.0)) if g.get("fx", "") == "chill" else 0.0)
					if g.has("heal"):
						php = minf(pmaxhp, before + pmaxhp * 0.08)
					shake = maxf(shake, float(g.get("sh", 0.15)))
				"cleave":
					var cr: float = g["R"]
					var arc: float = g["arc"]
					var cm: float = float(g["mu"][0]) + float(g["mu"][1]) * float(l)
					crit_add = float(g.get("critB", 0.0))
					for i in query(ppos, cr + 0.4):
						var cv2 := e_pos[i] - ppos
						if arc < 6.2 and absf(angle_difference(ang, cv2.angle())) > arc * 0.5:
							continue
						for h in int(g.get("hits", 1)):
							strike(i, cm, float(g.get("arM", 1.2)))
						if e_alive[i] == 1 and g.get("fx", "") == "stun":
							e_stun[i] = maxf(e_stun[i], float(g.get("ft", 0.4)))
					crit_add = 0.0
					_strike_others(ppos + dir * cr * 0.5, cr * 0.6, cm)
					for h in int(g.get("hits", 1)):
						slash(ppos, ang + 0.3 * float(h % 2), cr, arc, col, String(g.get("act", "")), h)
					shake = maxf(shake, float(g.get("sh", 0.0)))
				"multi":
					# 連続技：少しずつ間をあけて打つ
					var mm: float = float(g["mu"][0]) + float(g["mu"][1]) * float(l)
					var mst: float = float(g.get("ft", 0.0)) if g.get("fx", "") == "stun" else 0.0
					var fxs := String(g.get("act", ""))
					for h in int(g["n"]):
						_later(float(h) * float(g["gap"]), func():
							var nh := _sweep(ppos, ang, float(g["R"]), float(g["arc"]), mm, float(g.get("arM", 1.2)), float(g.get("critB", 0.0)), mst)
							slash(ppos, ang + (0.35 if h % 2 == 0 else -0.35), float(g["R"]), float(g["arc"]), col, fxs, h)
							if float(g["gap"]) >= 0.1 or h % 3 == 0:
								anim(("punch2" if h % 2 == 1 else "punch") if fxs == "punch" else fxs, maxf(0.16, float(g["gap"]) * (1.0 if float(g["gap"]) >= 0.1 else 3.0)))
								sfx({"punch": "punch", "kick": "kick", "iai": "katana", "thrust": "spear"}.get(fxs, "swing_big"))
							if nh > 0:
								sfx("hit")
							shake = maxf(shake, 0.05))
				"line":
					var lm: float = float(g["mu"][0]) + float(g["mu"][1]) * float(l)
					var ll: float = float(g["len"])
					var lw: float = float(g["w"])
					crit_add = float(g.get("critB", 0.0))
					for i in query(ppos + dir * ll * 0.5, ll * 0.5 + 1.2):
						var lv := e_pos[i] - ppos
						var la := lv.dot(dir)
						if la > -0.3 and la <= ll + 0.4 and absf(lv.x * dir.y - lv.y * dir.x) < lw + 0.35:
							strike(i, lm, float(g.get("arM", 1.4)))
							if e_alive[i] == 1 and g.get("fx", "") == "stun":
								e_stun[i] = maxf(e_stun[i], float(g.get("ft", 0.5)))
					crit_add = 0.0
					_strike_others(ppos + dir * ll * 0.5, ll * 0.5, lm)
					stab_fx(ppos, dir, ll, lw, col, String(g.get("act", "")))
					shake = maxf(shake, float(g.get("sh", 0.05)))
				"blitz":
					# 近くの敵へ次々と飛び移って斬る
					var bm: float = float(g["mu"][0]) + float(g["mu"][1]) * float(l)
					var bn := int(g["n"]) + (int(floor(float(l) / float(g["nl"]))) if g.has("nl") else 0)
					var home := ppos
					var tl: Array = []
					for i in query(ppos, float(g["R"])):
						if _los(ppos, e_pos[i]):
							tl.append(i)
					tl.sort_custom(func(a, b): return e_pos[a].distance_squared_to(home) < e_pos[b].distance_squared_to(home))
					p_inv = maxf(p_inv, 0.4 + 0.07 * float(mini(bn, tl.size())))
					if tl.is_empty():
						_sweep(ppos, ang, 2.6, 3.0, bm, 1.3, 0.0, 0.0)
						slash(ppos, ang, 2.6, 3.0, col, "iai", 0)
					for q in mini(bn, tl.size()):
						var ti: int = tl[q]
						_later(0.07 * float(q), func():
							if e_alive[ti] == 0:
								return
							var fr := ppos
							var bd := (e_pos[ti] - ppos).normalized() if e_pos[ti].distance_to(ppos) > 0.05 else dir
							var to3 := e_pos[ti] + bd * 0.8
							if not walkable(to3.x, to3.y):
								to3 = e_pos[ti] - bd * 0.7
							if walkable(to3.x, to3.y):
								ppos = to3
								ptarget = to3
							moving = false
							face = face_of(ppos, bd)
							beams.append({"a": fr, "b": ppos, "t": 0.22, "col": col, "k": "dash"})
							slash(e_pos[ti], bd.angle(), 1.7, 2.8, col, "iai", q)
							crit_add = float(g.get("critB", 0.0))
							strike(ti, bm, 1.6)
							crit_add = 0.0
							anim("kick" if g.get("act", "") == "kick" else "iai", 0.16)
							sfx("kick" if g.get("act", "") == "kick" else "katana")
							shake = maxf(shake, 0.06))
					_others(ppos, float(g["R"]) * 0.6, _wroll(bm))
				"clone":
					var cn := int(g["n"]) + int(floor(float(l) / float(g.get("nl", 99))))
					for q in cn:
						_add_ally("skeleton", ppos + Vector2.from_angle(float(q) * 2.4 + 0.5) * 1.4, float(g["life"]) + float(g.get("ll", 0)) * float(l), float(g["hp"]) + float(g.get("hl", 0)) * float(l), float(g.get("dmM", 1.0)) * (1.0 + 0.1 * float(l)), "分身")
						if not allies.is_empty():
							allies[-1]["cl"] = true
							smoke(allies[-1]["p"], Color(0.75, 0.75, 0.85), 1.1)
				"rush":
					var rr2: float = g["R"]
					var rm: float = float(g["mu"][0]) + float(g["mu"][1]) * float(l)
					var end := ppos
					var rt := 0.3
					while rt <= rr2:
						var np2 := ppos + dir * rt
						if not walkable(np2.x, np2.y):
							break
						end = np2
						rt += 0.3
					var hitd := {}
					var steps := maxi(1, int(ppos.distance_to(end) / 0.8))
					for q in steps + 1:
						for i in query(ppos.lerp(end, float(q) / float(steps)), 1.4):
							if not hitd.has(i):
								hitd[i] = true
								if strike(i, rm, 1.2) and e_alive[i] == 1 and g.get("fx", "") == "stun":
									e_stun[i] = maxf(e_stun[i], float(g.get("ft", 0.5)))
					beams.append({"a": ppos, "b": end, "t": 0.22, "col": col, "k": "dash"})
					stab_fx(ppos, dir, ppos.distance_to(end), 0.9, col, String(g.get("act", "")))
					p_inv = maxf(p_inv, 0.3)
					ppos = end
					ptarget = end
					moving = false
				"field":
					var fc := clamp_target(ppos, target, float(g.get("rng", 9)))
					fields.append({"p": fc, "r": float(g["r"]), "t": float(g["dur"]), "tick": 0.0, "every": 0.5, "lo": gd[0] * 0.5, "hi": gd[1] * 0.5, "el": el, "col": col, "heal": float(g.get("healf", 0.0)) * 0.5, "wm": 0.0, "id": id, "chill": float(g.get("ft", 0.0)) if g.get("fx", "") == "chill" else 0.0})
				"heal":
					var hk := (float(g["pc"][0]) + float(g["pc"][1]) * float(l)) / 100.0 * heal_k()
					if not (id == "z_miracle" and aid.one(0.0, hk, 2.2, true)):
						fx_ev("heal", ppos, 2.2, "light", Color(0.7, 1.0, 0.6))
						php = minf(pmaxhp, php + pmaxhp * hk)
					if id == "z_mass":
						aid.all(ppos, 10.0, 0.0, hk)
					if g.has("mp"):
						pmp = minf(pmaxmp, pmp + pmaxmp * float(g["mp"]))
					add_ring(ppos, 2.0, 0.6, Color(0.55, 1.0, 0.69))
				"summon":
					var sn := int(g["n"]) + int(floor(float(l) / float(g.get("nl", 99))))
					for q in sn:
						_add_ally(String(g["ty"]), ppos + Vector2.from_angle(float(q) * 2.1 + 0.5) * 1.5, float(g["life"]) + float(g.get("ll", 0)) * float(l), float(g["hp"]) + float(g.get("hl", 0)) * float(l), float(g.get("dmM", 1.0)), String(g["nm"]))
						if g.has("sz") and not allies.is_empty():
							allies[-1]["sz"] = float(g["sz"])
						smoke(allies[-1]["p"] if not allies.is_empty() else ppos, col, 1.3)
					add_ring(ppos, 2.2, 0.5, col)
				"sac":
					var cost: float = pmaxhp * float(g["pct"])
					if php > cost + 1.0:
						php -= cost
						pmp = minf(pmaxmp, pmp + cost * 2.0)
						add_ring(ppos, 1.6, 0.4, col)
				"pull":
					var pn := int(g["n"]) + int(floor(float(l) / float(g.get("nl", 99))))
					var cands := Array(query(ppos, float(g["R"])))
					cands.sort_custom(func(a, b): return e_pos[a].distance_to(ppos) > e_pos[b].distance_to(ppos))
					for q in mini(pn, cands.size()):
						var pi2: int = cands[q]
						beams.append({"a": ppos, "b": e_pos[pi2], "t": 0.4, "col": col, "k": "chain"})
						var to2 := ppos + (e_pos[pi2] - ppos).normalized() * 1.4
						if walkable(to2.x, to2.y):
							e_pos[pi2] = to2
						deal(pi2, rng.randf_range(gd[0], gd[1]), el)
						if e_alive[pi2] == 1:
							e_stun[pi2] = maxf(e_stun[pi2], float(g.get("ft", 1.0)))
				"beam":
					var bl: float = g.get("len", 9)
					for i in query(ppos + dir * bl * 0.5, bl * 0.5 + 1.5):
						var rv2 := e_pos[i] - ppos
						var al3 := rv2.dot(dir)
						if al3 > 0.0 and al3 <= bl + 0.4 and absf(rv2.x * dir.y - rv2.y * dir.x) < float(g.get("w", 1)) + 0.4:
							deal(i, rng.randf_range(gd[0], gd[1]), el)
							if e_alive[i] == 1 and g.get("fx", "") == "stun":
								e_stun[i] = maxf(e_stun[i], float(g.get("ft", 0.5)))
					_others(ppos + dir * 3.0, 2.0, rng.randf_range(gd[0], gd[1]))
					beams.append({"a": ppos, "b": ppos + dir * bl, "t": 0.34, "col": col, "k": "beam", "w": float(g.get("w", 1)), "el": el})
				"god":
					anim("cast", 0.9)
					g5.start(id, l)
				"vortex":
					var vc := clamp_target(ppos, target, float(g.get("rng", 10)))
					aoes.append({"p": vc, "t": float(g.get("pt", 1.4)), "r": float(g["R"]), "lo": gd[0], "hi": gd[1], "el": el, "col": col, "stun": float(g.get("ft", 1.0)), "pull": true})
				"aoe":
					var gc := clamp_target(ppos, target, float(g.get("rng", 9)))
					for q in int(g.get("n", 1)):
						var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf() * float(g.get("sp", 0))
						aoes.append({"p": gc + off, "t": float(g.get("dl", 0.4)) + float(q) * 0.12, "r": float(g.get("r", 2.0)), "lo": gd[0], "hi": gd[1], "el": el, "col": col, "stun": float(g.get("ft", 0.0)) if g.get("fx", "") == "stun" else 0.0})

## 主人公に動きをさせる。dur=その長さ（0なら元の速さ）
var step_t := 0.0
var grow_t := 2.0
var amb_t := 0.0
## 足音・オーラ・近くの敵のうなり声・場所の響き
func _update_sound(dt: float) -> void:
	if snd == null:
		return
	if moving and leap_t <= 0.0 and pz <= _ground_z(ppos) + 2.0:
		step_t -= dt
		if step_t <= 0.0:
			step_t = 0.31
			snd.play("step_wet" if (pond_at(ppos) or ev3.has("moon")) else "step", 0.0 if not _outdoor() else -3.0)
	amb_t -= dt
	if amb_t <= 0.0:
		amb_t = 0.1
		var au := ""
		if aura != "":
			au = {"aurafire": "aura_fire", "auracold": "aura_cold", "auralight": "aura_light", "auraheal": "aura_heal"}.get(aura, "aura_dark")
		elif float(bufs.get("k_toki", 0.0)) > 0.0 or float(bufs.get("s_bushin", 0.0)) > 0.0 or float(bufs.get("l_ketsu", 0.0)) > 0.0:
			au = "aura_ki"
		for k in ["aura_fire", "aura_cold", "aura_light", "aura_heal", "aura_dark", "aura_ki"]:
			snd.loop_set(k, -17.0 if k == au else -80.0)
		# 川と溶岩の音：近いほど大きい
		var ld: float = terr.near_liquid(ppos) if mode == "" else 99.0
		for k in ["river", "lava"]:
			var on2: bool = ld < 7.5 and ((k == "river" and terr.liquid == 2) or (k == "lava" and terr.liquid == 3))
			snd.loop_set(k, lerpf(-9.0, -30.0, clampf(ld / 7.5, 0.0, 1.0)) if on2 else -80.0)
		snd.room(0 if _outdoor() or _in_village() else (2 if mode == "cave" else 1))
	grow_t -= dt
	if grow_t <= 0.0:
		grow_t = rng.randf_range(1.6, 4.2)
		var bd := 12.0
		for i in query(ppos, 12.0):
			bd = minf(bd, e_pos[i].distance_to(ppos))
		if bd < 11.0:
			snd.at("growl" if rng.randf() < 0.75 else "hiss", bd * 0.6, rng.randf_range(0.75, 1.3))

func anim(nm: String, dur: float = 0.0) -> void:
	act = nm
	act_n += 1
	act_d = dur

func _later(sec: float, fn: Callable) -> void:
	seqs.append([sec, fn])

func _update_seqs(dt: float) -> void:
	var n := seqs.size()
	for i in n:
		seqs[i][0] = float(seqs[i][0]) - dt
	var i2 := 0
	while i2 < seqs.size():
		if float(seqs[i2][0]) <= 0.0:
			var fn: Callable = seqs[i2][1]
			seqs.remove_at(i2)
			fn.call()
		else:
			i2 += 1

## 扇形の範囲を武器で打つ
func _sweep(c: Vector2, ang: float, R: float, arc: float, mult: float, arm: float, cb: float, stun: float) -> int:
	var n := 0
	crit_add = cb
	for i in query(c, R + 0.4):
		var v := e_pos[i] - c
		if arc < 6.2 and v.length() > 0.7 and absf(angle_difference(ang, v.angle())) > arc * 0.5:
			continue
		if strike(i, mult, arm):
			n += 1
		if stun > 0.0 and e_alive[i] == 1:
			e_stun[i] = maxf(e_stun[i], stun)
	crit_add = 0.0
	_strike_others(c + (Vector2.from_angle(ang) * R * 0.5 if arc < 6.2 else Vector2.ZERO), R * (0.6 if arc < 6.2 else 1.0), mult)
	return n

func _cast_sfx(id: String) -> void:
	if snd != null:
		snd.cast(id, SkData.SK[id], String(pst.get("wt", "")), sk_el(id) if id != "attack" else "phys")

## 斬撃・突き・煙の見た目（fx3 が3Dで描く。2D表示のときは輪で代用）
var fxq: Array = []
## 着弾の見た目と音
func land(p: Vector2, r: float, el: String, col: Color, big: bool = false) -> void:
	if r <= 0.0:
		return
	if a4():
		fxq.append({"k": "boom", "p": p, "a": 0.0, "r": r, "arc": 1.0 if big else 0.0, "col": col, "w": el, "i": 0})
	if snd != null and p.distance_to(ppos) < 14.0:
		var db := (-9.0 if r < 1.0 else (-3.0 if r < 2.2 else 0.0)) - p.distance_to(ppos) * 0.5
		snd.play({"fire": "explode", "cold": "ice", "light": "thunder", "arcane": "void" if r > 3.0 else "dark", "psn": "poison"}.get(el, "quake" if r >= 1.8 else "hit"), db, 1.25 if r < 1.0 else 1.0)

func fx_ev(k: String, p: Vector2, r: float, el: String, col: Color) -> void:
	if a4():
		fxq.append({"k": k, "p": p, "a": 0.0, "r": r, "arc": 0.0, "col": col, "w": el, "i": 0})

func slash(p: Vector2, ang: float, R: float, arc: float, col: Color, kind: String, k: int) -> void:
	if a4():
		fxq.append({"k": "slash", "p": p, "a": ang, "r": R, "arc": arc, "col": col, "w": kind, "i": k})
	else:
		add_ring(p, R, 0.22, col, ang, arc)

func stab_fx(p: Vector2, d: Vector2, ln: float, w: float, col: Color, kind: String) -> void:
	if a4():
		fxq.append({"k": "stab", "p": p, "a": d.angle(), "r": ln, "arc": w, "col": col, "w": kind, "i": 0})
	else:
		beams.append({"a": p, "b": p + d * ln, "t": 0.16, "col": col})

func smoke(p: Vector2, col: Color, r: float) -> void:
	if a4():
		fxq.append({"k": "smoke", "p": p, "a": 0.0, "r": r, "arc": 0.0, "col": col, "w": "", "i": 0})
	else:
		sparks(p, col, 14, 3.0)

func _corpse_near(c: Vector2, r: float) -> int:
	var best := -1
	var bd := r
	for i in corpses.size():
		var d: float = corpses[i]["p"].distance_to(c)
		if d < bd:
			bd = d
			best = i
	return best

## 味方を呼ぶ（召喚・従者）。hp_m / dmg_m はその種類の敵の体力・攻撃への倍率
func _add_ally(type: String, at: Vector2, life: float, hp_m: float, dmg_m: float, nm: String) -> void:
	if not MonData.MT.has(type):
		type = "skeleton"
	if allies.size() >= 20:
		return
	var mt: Dictionary = MonData.MT[type]
	var hp: float = float(mt["hp"]) * (1.0 + 0.16 * float(area_lvl - 1)) * hp_m * 1.5
	var dm: float = (float(mt["dmg"][0]) + float(mt["dmg"][1])) * 0.5 * (1.0 + 0.07 * float(area_lvl - 1)) * dmg_m * 1.4
	allies.append({"type": type, "p": _safe_pos(at), "hp": hp, "max": hp, "dmg": dm, "life": life, "cd": 0.5, "acd": float(mt["cd"]), "spd": float(mt["spd"]) * 1.4, "rng": float(mt["rng"]), "face": 0.0, "mv": 0, "name": nm, "ph": rng.randf() * 6.0})

## 設置型の技・味方・死体・呪いの更新
func _update_fields(dt: float) -> void:
	var i := fields.size() - 1
	while i >= 0:
		var f: Dictionary = fields[i]
		f["t"] -= dt
		f["tick"] -= dt
		if f["tick"] <= 0.0:
			f["tick"] = f["every"]
			for e in query(f["p"], float(f["r"]) + 0.3):
				if float(f["wm"]) > 0.0:
					strike(e, float(f["wm"]), 1.0)
				else:
					deal(e, rng.randf_range(f["lo"], f["hi"]), f["el"])
				if e_alive[e] == 1 and float(f["chill"]) > 0.0:
					e_slow[e] = maxf(e_slow[e], float(f["chill"]))
			if float(f["heal"]) > 0.0 and ppos.distance_to(f["p"]) <= float(f["r"]):
				php = minf(pmaxhp, php + pmaxhp * float(f["heal"]) * heal_k())
			if float(f["heal"]) > 0.0:
				aid.all(f["p"], float(f["r"]), 0.0, float(f["heal"]) * heal_k(), true)
		if f["t"] <= 0.0:
			fields.remove_at(i)
		i -= 1
	i = corpses.size() - 1
	while i >= 0:
		corpses[i]["t"] -= dt
		if corpses[i]["t"] <= 0.0:
			corpses.remove_at(i)
		i -= 1
	for k in e_curse.size():
		if e_curse[k] > 0.0:
			e_curse[k] -= dt
	chs.update(dt)
	f5.tick(dt)
	g5.update(dt)
	hill.tick(dt)
	i = allies.size() - 1
	while i >= 0:
		var a: Dictionary = allies[i]
		a["life"] -= dt if a["life"] < 900.0 else 0.0
		a["cd"] = maxf(0.0, float(a["cd"]) - dt)
		if a["life"] <= 0.0 or a["hp"] <= 0.0:
			sparks(a["p"], Color(0.7, 0.6, 1.0), 10, 3.0)
			allies.remove_at(i)
			i -= 1
			continue
		if a.has("conv") and a["sc"]:
			i -= 1
			continue
		a["mv"] = 0
		var tgt := -1
		var td := 9.0
		for e in query(a["p"], 9.0):
			var d: float = e_pos[e].distance_to(a["p"])
			if d < td:
				td = d
				tgt = e
		var reach: float = maxf(1.3, float(a["rng"]) * 0.8)
		if tgt >= 0:
			var dv: Vector2 = e_pos[tgt] - a["p"]
			a["face"] = dv.angle()
			if td > reach:
				var np: Vector2 = a["p"] + dv / td * float(a["spd"]) * dt
				if walkable(np.x, np.y):
					a["p"] = np
				a["mv"] = 1
			elif a["cd"] <= 0.0:
				a["cd"] = a["acd"]
				a["mv"] = 2
				if float(a["rng"]) > 0.0:
					beams.append({"a": a["p"], "b": e_pos[tgt], "t": 0.1, "col": Color(0.9, 0.85, 0.7)})
				ftext(e_pos[tgt], str(int(round(a["dmg"]))), Color(0.8, 0.75, 1.0), 12)
				chs.by = "conv" if a.has("conv") else ""
				hurt(tgt, float(a["dmg"]))
				chs.by = ""
		else:
			var dp: Vector2 = ppos - a["p"]
			if dp.length() > 3.0:
				a["face"] = dp.angle()
				var np2: Vector2 = a["p"] + dp.normalized() * float(a["spd"]) * 1.2 * dt
				if walkable(np2.x, np2.y):
					a["p"] = np2
				a["mv"] = 1
			if dp.length() > 26.0:
				a["p"] = _safe_pos(ppos + Vector2(1.5, 1.0))
		i -= 1

func ac_rect(col: int, row: int) -> Rect2:
	var pr := ac_panel()
	return Rect2(pr.position.x + 16.0 + float(col) * 312.0, pr.position.y + 56.0 + float(row) * 27.0, 296.0, 25.0)

func ac_panel() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - 330.0, 70.0, 660.0, 500.0)

func _ac_click(p: Vector2) -> void:
	if not ac_panel().has_point(p):
		acfg_open = false
		return
	for col in 2:
		var lst: Array = AC_L if col == 0 else AC_R
		for row in lst.size():
			var e: Array = lst[row]
			if String(e[0]).begins_with("#"):
				continue
			var r := ac_rect(col, row)
			if not r.has_point(p):
				continue
			var k: String = e[0]
			match String(e[2]):
				"t":
					acfg[k] = not bool(acfg[k])
				"s":
					acfg[k] = clampi(int(acfg[k]) + (-1 if p.x < r.get_center().x else 1), 4, 16)
				"c":
					var opts: Array = AC_GM if k == "goldMin" else AC_LV
					acfg[k] = opts[(maxi(0, opts.find(int(acfg[k]))) + 1) % opts.size()]
			sfx("equip")
			return

func pk_ok(it: Dictionary) -> bool:
	if it.get("tp", false):
		return bool(acfg["pk_pot"])
	var rr := String(it.get("rar", "normal"))
	if not bool(acfg.get("pk_" + rr, true)):
		return false
	if bool(acfg["eqonly"]) and not can_equip(it):
		return false
	return true

func pk_ok_loot(l: Dictionary) -> bool:
	if l["kind"] == "gold":
		return bool(acfg["pk_gold"]) and int(l["amt"]) >= int(acfg["goldMin"])
	return bool(acfg["pk_pot"]) and int(pots[l["type"]]) < 999

func _update_pet(dt: float) -> void:
	if not bool(acfg["pet"]) or title_open or php <= 0.0:
		return
	if pet_p == Vector2.ZERO or pet_p.distance_to(ppos) > 30.0:
		pet_p = ppos + Vector2(1.0, 1.0)
	pet_cd -= dt
	if pet_tg != null:
		var still := false
		for g in ground:
			if is_same(g, pet_tg):
				still = true
		for l in loot:
			if is_same(l, pet_tg):
				still = true
		if not still:
			pet_tg = null
	if pet_tg == null and pet_cd <= 0.0:
		pet_cd = 0.06
		var bd := 1e9
		var rngp := float(acfg["prng"])
		for g in ground:
			var dd: float = Vector2(g["p"]).distance_to(ppos)
			if dd <= rngp and dd < bd and pk_ok(g["item"]) and bag_room(g["item"]):
				bd = dd
				pet_tg = g
		for l in loot:
			var dl: float = Vector2(l["p"]).distance_to(ppos)
			if dl <= rngp and dl < bd and pk_ok_loot(l):
				bd = dl
				pet_tg = l
	var to := ppos + Vector2(-1.25 + cos(t_total * 0.8) * 0.25, 0.45 + sin(t_total * 0.8) * 0.25)   # 主人公に重ならない左どなり
	var sp: float = 8.0
	var dp := pet_p.distance_to(ppos)
	if pet_tg != null:
		to = pet_tg["p"]
		sp = maxf(24.0, pet_p.distance_to(to) * 5.0)
	elif dp > 6.0:
		sp = 30.0
	var ev := to - pet_p
	var ed := ev.length()
	if ed > 0.01:
		pet_p += ev / ed * minf(ed, sp * dt)
	if pet_tg != null and ed < 0.85:
		var tg = pet_tg
		pet_tg = null
		pet_cd = 0.0
		if tg.has("item"):
			if pk_ok(tg["item"]) and bag_put(tg["item"]):
				picks += 1
				wu.cq_item(tg["item"])
				for gi in ground.size():
					if is_same(ground[gi], tg):
						ground.remove_at(gi)
						break
				sfx("pick")
				sparks(pet_p, Color(0.63, 0.86, 1.0), 6, 2.5)
		else:
			for li in loot.size():
				if is_same(loot[li], tg):
					if tg["kind"] == "gold":
						gold += int(tg["amt"])
						sfx("gold")
					elif int(pots[tg["type"]]) < 999:
						pots[tg["type"]] = int(pots[tg["type"]]) + 1
						sfx("pick")
					loot.remove_at(li)
					break
			sparks(pet_p, Color(0.63, 0.86, 1.0), 6, 2.5)

func _draw_pet(n: Node2D) -> void:
	if not bool(acfg["pet"]) or pet_p == Vector2.ZERO or title_open:
		return
	var c := iso(pet_p)
	var bob := sin(t_total * 3.0) * 3.0
	var y := c.y - 24.0 + bob
	n.draw_set_transform(c, 0.0, Vector2(1.0, 0.4))
	n.draw_circle(Vector2.ZERO, 5.0, Color(0, 0, 0, 0.35))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	n.draw_circle(Vector2(c.x, y), 20.0, Color(0.55, 0.78, 1.0, 0.13))
	n.draw_circle(Vector2(c.x, y), 11.0, Color(0.6, 0.85, 1.0, 0.25))
	var tail := sin(t_total * 9.0) * 2.0
	n.draw_colored_polygon(PackedVector2Array([Vector2(c.x - 4, y + 1), Vector2(c.x - 1, y - 12 - tail), Vector2(c.x + 4, y + 1), Vector2(c.x, y + 6)]), Color(0.75, 0.9, 1.0, 0.75))
	n.draw_set_transform(Vector2(c.x, y + 2), 0.0, Vector2(5.5, 6.0))
	n.draw_circle(Vector2.ZERO, 1.0, Color(0.96, 0.98, 1.0))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	n.draw_circle(Vector2(c.x - 2, y + 1), 1.1, Color(0.1, 0.16, 0.29))
	n.draw_circle(Vector2(c.x + 2, y + 1), 1.1, Color(0.1, 0.16, 0.29))

func tidy_weak(it: Dictionary) -> bool:
	var rar := String(it.get("rar", "normal"))
	if it.get("tp", false) or ["set", "unique", "elite", "class"].has(rar):
		return false
	var rk := "sellN" if rar == "normal" else ("sellM" if rar == "magic" else "sellR")
	if not bool(acfg[rk]):
		return false
	if rar == "normal" and bool(acfg["sellAllN"]):
		return true
	var sl := String(it["slot"])
	var other_cls: bool = String(it.get("cls", "")) != "" and String(it.get("cls", "")) != cls
	var cur := 0.0
	if sl == "ring":
		if not eq.has("ring") or not eq.has("ring2"):
			return other_cls
		cur = minf(it_score(eq["ring"]), it_score(eq["ring2"]))
	else:
		if not eq.has(sl):
			return other_cls
		cur = it_score(eq[sl])
	if other_cls:
		return true
	var sc := it_score(it)
	if sc >= cur or (can_equip(it) and swap_gain(it)[0] > 0.002):
		return false
	if int(it.get("ilvl", 1)) < maxi(plvl, area_lvl) - int(acfg["sellLv"]):
		return true
	if rar == "normal" or rar == "magic":
		return sc < cur * 0.6
	return sc < cur * 0.4

## 持ち物の整理：弱い装備は売却、セット以上は倉庫へ（quiet=自動実行）
func bag_tidy(quiet: bool) -> void:
	var sold_n := 0
	var g0 := gold
	var moved := 0
	for i in bag.size():
		var it = bag[i]
		if it == null or it.get("tp", false):
			continue
		var rar := String(it.get("rar", "normal"))
		if bool(acfg["stash"]) and ["set", "unique", "elite", "class"].has(rar):
			var s2 := stash.find(null)
			if s2 >= 0 and not (quiet and (inv_open or shop_open)):
				stash[s2] = it
				bag[i] = null
				moved += 1
			continue
		if bool(acfg["sell"]) and tidy_weak(it):
			sell_bag(i)
			sold_n += 1
	if sold_n > 0 or moved > 0:
		msg_text = "整理: " + (("売却%d個 +%dG" % [sold_n, gold - g0]) if sold_n > 0 else "") + (" ／ " if sold_n > 0 and moved > 0 else "") + (("倉庫へ%d個" % moved) if moved > 0 else "")
		msg_t = 2.5
	elif not quiet:
		msg_text = "整理できる物はありません（弱い装備なし）"
		msg_t = 2.0

# ---- オート中の能力値・技ポイント自動振り分け（職ごとの定番ビルド）----
const AP_STAT := {"karate": {"str": 4.0, "dex": 1.8, "vit": 3.5, "ene": 0.2}, "ninja": {"str": 1.8, "dex": 4.0, "vit": 2.4, "ene": 1.0}, "samurai": {"str": 4.2, "dex": 1.8, "vit": 3.0, "ene": 0.2}, "lancer": {"str": 3.6, "dex": 1.4, "vit": 4.0, "ene": 0.3}, "onmyoji": {"str": 0.2, "dex": 1.0, "vit": 2.4, "ene": 5.0},
	"warrior": {"str": 3.0, "dex": 1.5, "vit": 4.0, "ene": 0.3}, "mage": {"str": 0.2, "dex": 1.0, "vit": 2.0, "ene": 5.0},
	"healer": {"str": 1.0, "dex": 1.0, "vit": 3.0, "ene": 4.0}, "archer": {"str": 1.0, "dex": 5.0, "vit": 2.5, "ene": 0.3},
	"assassin": {"str": 1.5, "dex": 4.5, "vit": 2.5, "ene": 0.2}, "necromancer": {"str": 0.2, "dex": 1.0, "vit": 2.5, "ene": 5.0},
	"warlock": {"str": 0.2, "dex": 1.0, "vit": 2.5, "ene": 5.0}}
const AP_SKILL := {
	"karate": {"k_seiken": 3.0, "k_renda": 4.0, "k_mawashi": 2.0, "k_senpu": 3.5, "k_hyaku": 3.0, "k_kobushi": 3.0, "k_ashi": 2.0, "k_seishin": 2.0, "k_iki": 1.0, "k_toki": 1.5, "k_ogi": 3.0, "k_jishin": 1.5},
	"ninja": {"n_kunai": 4.0, "n_kaen": 3.0, "n_kage": 1.5, "n_shuriken": 2.5, "n_shunshin": 3.0, "n_bunshin": 1.5, "n_raiton": 2.0, "n_kyusho": 2.5, "n_ninsoku": 1.5, "n_dokujin": 1.2, "n_kuchiku": 3.0},
	"samurai": {"s_iai": 3.5, "s_tsubame": 3.0, "s_mikazuki": 3.0, "s_kamaitachi": 2.0, "s_ittou": 2.5, "s_kendo": 3.0, "s_meikyo": 2.5, "s_bushido": 2.0, "s_ranbu": 3.0, "s_zanshin": 1.0, "s_bushin": 1.5, "s_ogi": 3.0},
	"lancer": {"l_tsuki": 3.5, "l_sandan": 3.0, "l_nagi": 2.0, "l_senpu": 3.0, "l_nage": 2.0, "l_yari": 3.0, "l_kokoro": 2.5, "l_tsubasa": 2.0, "l_uroko": 1.0, "l_ketsu": 1.5, "l_tenryu": 2.5, "l_kiba": 2.0, "l_ogi": 3.0},
	"onmyoji": {"o_fuda": 4.0, "o_onibi": 3.0, "o_shiki": 2.5, "o_rai": 3.0, "o_inyo": 2.5, "o_reiryoku": 2.0, "o_genbu": 2.0, "o_kekkai": 1.2, "o_byakko": 2.0, "o_seiryu": 2.0, "o_meikai": 2.0, "o_ogi": 3.0},
	"warrior": {"power": 3.0, "whirl": 3.0, "quake": 2.5, "warcry": 1.2, "berserk": 1.5, "leap": 1.0, "mastery": 3.0, "iron": 2.5, "tough": 2.0, "guard": 1.0},
	"mage": {"fire": 4.0, "meteor": 3.0, "frost": 2.0, "light": 2.0, "chain": 2.5, "teleport": 1.0, "frostarmor": 1.0, "meditate": 1.5, "elem": 1.5},
	"healer": {"heal": 4.0, "holybolt": 2.0, "smite": 3.0, "sanctuary": 2.0, "divine": 2.0, "bless": 1.5, "mend": 1.5, "iron": 1.5, "tough": 1.5, "mastery": 1.0},
	"archer": {"powershot": 3.0, "multishot": 4.0, "explarrow": 2.5, "rain": 2.0, "icearrow": 1.5, "poisonarrow": 1.5, "eagle": 2.0, "swift": 1.5, "evade": 0.8, "elem": 1.0},
	"assassin": {"stab": 4.0, "shadowstep": 2.0, "fan": 3.0, "venom": 2.0, "sharpen": 3.0, "evasion": 1.5, "shadowveil": 1.0, "mastery": 2.0, "tough": 1.5},
	"necromancer": {"bonespear": 3.0, "raise": 3.0, "skelwar": 2.0, "corpseexp": 1.5, "decay": 1.5, "drain": 2.0, "bonearmor": 1.0, "undeadmaster": 2.5, "meditate": 1.0, "elem": 1.0},
	"warlock": {"w_hellbolt": 4.0, "w_hellmeteor": 3.0, "w_infernal": 2.5, "w_hellrain": 2.0, "w_flamewhip": 2.0, "w_imp": 2.0, "w_pactmaster": 1.5, "w_voidbolt": 2.5, "w_rift": 1.5, "w_doom": 1.5, "w_bloodpact": 1.0}}

func _skill_can(id: String) -> bool:
	if not SkData.SK.has(id) or plvl < int(SkData.SK[id]["req"]):
		return false
	if int(sk_lv.get(id, 0)) >= int(SkData.MAXLV.get(cls, {}).get(id, 20)):
		return false
	for pq in SkData.PRE.get(id, []):
		if int(sk_lv.get(String(pq[0]), 0)) < int(pq[1]) and SkData.SK.has(pq[0]):
			return false
	return true

func _auto_points() -> void:
	var n_st := 0
	var n_sk := 0
	var sw: Dictionary = AP_STAT.get(cls, AP_STAT["warrior"])
	var guard := 60
	while stat_pts > 0 and guard > 0:
		guard -= 1
		var bk := ""
		var bv := 1e9
		for k in sw:
			var cur: float = float({"str": bonus_str, "dex": bonus_dex, "vit": bonus_vit, "ene": bonus_ene}[k])
			var v: float = (cur + 1.0) / float(sw[k])
			if v < bv:
				bv = v
				bk = k
		if bk == "":
			break
		add_stat(bk)
		n_st += 1
	var kw: Dictionary = AP_SKILL.get(cls, {})
	guard = 60
	while skill_pts > 0 and guard > 0:
		guard -= 1
		var bid := ""
		var bs := 1e9
		for id in kw:
			if not _skill_can(String(id)):
				continue
			var v2: float = (float(sk_lv.get(id, 0)) + 1.0) / float(kw[id])
			if v2 < bs:
				bs = v2
				bid = String(id)
		if bid == "":
			break
		add_skill(bid)
		n_sk += 1
	if n_st + n_sk > 0:
		msg_text = "自動で振り分け：能力 +%d ／ 技 +%d" % [n_st, n_sk]
		msg_t = 2.5

func _update_auto_manage(dt: float) -> void:
	am_t -= dt
	if am_t > 0.0 or title_open or _in_village() and mode == "" and false:
		return
	am_t = 3.0
	if bool(acfg.get("autopts", true)) and auto_mode > 0 and not title_open and not char_open and (stat_pts > 0 or skill_pts > 0):
		_auto_points()
	if not (bool(acfg["always"]) or auto_mode > 0):
		return
	if inv_open or shop_open or merc_open or char_open or page != "":
		return
	if bool(acfg["equip"]):
		auto_best(true)
	bag_tidy(true)

func merc_level() -> int:
	return maxi(1, plvl - 3)

func _merc_make(c: String, idx: int) -> Dictionary:
	var lv := merc_level()
	var ct: Array = MERC_CT[c]
	var hp := (70.0 + float(lv) * 15.0) * float(ct[0]) * (1.0 + 0.15 * float(diff))
	var dm := (7.0 + float(lv) * 2.2) * float(ct[1]) * (1.0 + 0.2 * float(diff))
	if not merc_gear.has(c):
		merc_gear[c] = {}
	var gm: float = 1.0 + _merc_gear_pow(merc_gear[c]) / 300.0
	return {"cls": c, "name": MERC_NM.get(c, c), "lv": lv, "p": _safe_pos(ppos + Vector2(1.4 + float(idx), 0.8 - float(idx))), "hp": hp * gm, "max": hp * gm, "dm": dm * gm, "dm0": dm, "mx0": hp, "eqm": merc_gear[c],
		"scd": {}, "bf": 0.0, "cd": 0.5, "acd": float(ct[2]), "rng": float(ct[3]), "face": 0.0, "mv": 0, "sw": 0.0, "dead": false, "rev": 0.0, "hit": 0.0, "hcd": 1.0, "ph": rng.randf() * 6.0}

func _merc_spawn_all() -> void:
	mact.clear()
	if is_guest():
		return      # ほかの人の世界では、自分の傭兵は休み
	for k in mini(merc_on.size(), MERC_MAX):
		mact.append(_merc_make(String(merc_on[k]), k))

func merc_toggle(c: String) -> void:
	if merc_on.has(c):
		merc_on.erase(c)
		msg_text = "%s（傭兵）は去っていった" % MERC_NM.get(c, c)
	elif merc_on.size() >= MERC_MAX:
		msg_text = "傭兵は最大 %d 人まで" % MERC_MAX
		sfx("err")
	else:
		merc_on.append(c)
		msg_text = "%s（%s）が仲間に加わった" % [MERC_NM.get(c, c), Heroes.CLASSES[c]["name"]]
		sfx("equip")
	msg_t = 2.5
	_merc_spawn_all()

func merc_btn() -> Rect2:
	return _mrect(2)

func auto_btn() -> Rect2:
	return _mrect(3)

func _auto_cycle() -> void:
	auto_mode = (auto_mode + 1) % 4
	nav.clear()
	au_man = false
	au_re = 0.0
	au_skip.clear()
	moving = false
	atk_target = -1
	msg_text = "オート：" + String(AUTO_N[auto_mode])
	msg_t = 2.0

func _merc_hurt(a: Dictionary, din: float) -> void:
	if a.has("remote") or a["dead"] or din <= 0.0:
		return
	if float(a.get("gd", 0.0)) > t_total:
		return
	din *= aid.mm(a, "df")
	a["hp"] = float(a["hp"]) - din
	a["hit"] = 0.25
	ftext(a["p"], str(int(din)), Color(1.0, 0.5, 0.4), 12)
	if float(a["hp"]) <= 0.0 and aid.rise(a):
		return
	if float(a["hp"]) <= 0.0:
		a["dead"] = true
		a["rev"] = 15.0
		tl_dead += 1
		sparks(a["p"], Color(0.6, 0.85, 1.0), 12, 3.0)
		msg_text = "%s が倒れた… 15秒後に復帰する" % a["name"]
		msg_t = 2.5
		sfx("die")

## 傭兵の歩行：障害物を避けて斜めにも進み、詰まったら一定時間後に主人の近くへ戻る
## 傭兵が歩ける場所か（村の中も外も自由に歩ける。以前は主人公が村を出た瞬間に村の中の傭兵が固まっていた）
func _merc_ok0(p: Vector2) -> bool:
	return walkable(p.x, p.y)

## 体の幅を考えて、壁から少し離れた所だけを歩ける場所とみなす
func _merc_ok(p: Vector2) -> bool:
	if not _merc_ok0(p):
		return false
	for o in [Vector2(0.27, 0), Vector2(-0.27, 0), Vector2(0, 0.27), Vector2(0, -0.27)]:
		if not walkable(p.x + o.x, p.y + o.y):
			return false
	return true

func _pspd() -> float:
	return 5.5 * (1.0 + float(pst.get("mspd", 0.0)) / 100.0) * (1.4 if float(ev3t["horse"]) > 0.0 else 1.0)

# 主人公までの道のり（マス数）を1回の探索で全員分まとめて求める。護衛・敵が共有して使う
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
		if not m["dead"] and not m.has("remote"):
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

## 護衛を1歩進める。exact=true は経路どおり（角で首を振らない）
func _merc_step(a: Dictionary, dir: Vector2, spd: float, dt: float, exact: bool = false) -> void:
	spd *= aid.mm(a, "sp")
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

## 傭兵の装備の強さ（点数の合計）
func _merc_gear_pow(g: Dictionary) -> float:
	var t := 0.0
	for sl in g:
		t += it_score(g[sl])
	return minf(t, 600.0)

func _merc_apply_gear(a: Dictionary) -> void:
	var gm: float = 1.0 + _merc_gear_pow(a["eqm"]) / 300.0
	var ratio: float = float(a["hp"]) / maxf(1.0, float(a["max"]))
	a["max"] = float(a["mx0"]) * gm
	a["hp"] = float(a["max"]) * ratio
	a["dm"] = float(a["dm0"]) * gm

## 自分が最優先：自分が使う（今の装備より良い）ものは取らず、余った良い装備を傭兵が着る
func _player_wants(it: Dictionary) -> bool:
	if not can_equip(it):
		return false
	var sl := String(it.get("slot", ""))
	var pref: Array = Items.D.CLS[cls]["pref"] if Items.D.CLS.has(cls) else []
	if (sl == "weapon" or sl == "shield") and pref.size() > 0 and not pref.has(String(it.get("t", ""))):
		return false
	var mn := 1e9
	for s2 in (["ring", "ring2"] if sl == "ring" else [sl]):
		var c = eq.get(s2, null)
		mn = minf(mn, it_score(c) if c != null else 0.0)
	return it_score(it) > mn

func _merc_auto_gear() -> void:
	if page != "" or mact.is_empty() or not bool(acfg.get("mauto", true)):
		return
	for a in mact:
		var g: Dictionary = a["eqm"]
		var pref: Array = Items.D.CLS[a["cls"]]["pref"] if Items.D.CLS.has(a["cls"]) else []
		var ch := 0
		for slot in ["weapon", "shield", "helm", "armor", "gloves", "belt", "boots", "amulet", "ring", "ring2"]:
			var sl: String = "ring" if slot == "ring2" else slot
			var bs: float = it_score(g[slot]) if g.has(slot) else 0.0
			var best := -1
			for bi in bag.size():
				var it = bag[bi]
				if it == null or it.get("tp", false) or String(it.get("slot", "")) != sl:
					continue
				if (sl == "weapon" or sl == "shield") and pref.size() > 0 and not pref.has(String(it.get("t", ""))):
					continue
				var q := it_score(it)
				if q <= bs * 1.03 or _player_wants(it):
					continue
				bs = q
				best = bi
			if best >= 0:
				var old = g.get(slot, null)
				g[slot] = bag[best]
				bag[best] = old
				ch += 1
		if ch > 0:
			_merc_apply_gear(a)
			msg_text = "%s の装備を自動で更新した（%dか所）" % [a["name"], ch]
			msg_t = 2.5
			sfx("equip")

## その傭兵が着けられる物か（職業に合う武器・盾だけ）
func merc_can(c: String, it) -> bool:
	if it == null or it.get("tp", false) or Items.broken(it) or not EQ_ALL.has(String(it.get("slot", ""))):
		return false
	var sl := String(it["slot"])
	var pref: Array = Items.D.CLS[c]["pref"] if Items.D.CLS.has(c) else []
	return not ((sl == "weapon" or sl == "shield") and pref.size() > 0 and not pref.has(String(it.get("t", ""))))

func _merc_regear(c: String) -> void:
	for a in mact:
		if a["cls"] == c and not a.has("remote"):
			_merc_apply_gear(a)

func merc_give(c: String, bi: int) -> void:
	var it = bag[bi]
	if not merc_can(c, it):
		return
	if not merc_gear.has(c):
		merc_gear[c] = {}
	var g: Dictionary = merc_gear[c]
	var sl := String(it["slot"])
	if sl == "ring" and g.get("ring") != null and (g.get("ring2") == null or it_score(g["ring2"]) < it_score(g["ring"])):
		sl = "ring2"
	var old = g.get(sl)
	g[sl] = it
	bag[bi] = old
	_merc_regear(c)
	acfg["mauto"] = false       # 手で選んだ物を、自動で取りかえてしまわない
	sfx("equip")
	msg_text = "%s に %s をわたした" % [MERC_NM.get(c, c), it["name"]]
	msg_t = 2.0
	save_game()

func merc_take(c: String, sl: String) -> void:
	var g: Dictionary = merc_gear.get(c, {})
	if g.get(sl) == null:
		return
	var k := bag.find(null)
	if k < 0:
		msg_text = "持ち物がいっぱいだ"
		msg_t = 1.5
		return
	bag[k] = g[sl]
	g.erase(sl)
	_merc_regear(c)
	acfg["mauto"] = false
	sfx("equip")
	save_game()

## 傭兵が覚えている技（レベルで自動習得）
func _merc_known(a: Dictionary) -> Array:
	var out: Array = []
	for k in MERC_SK.get(a["cls"], []):
		if int(a["lv"]) >= int(k[2]):
			out.append(k)
	return out

func _merc_levelup(a: Dictionary) -> void:
	var lv := merc_level()
	if lv <= int(a["lv"]):
		return
	var before := _merc_known(a).size()
	a["lv"] = lv
	var ct: Array = MERC_CT[a["cls"]]
	a["mx0"] = (70.0 + float(lv) * 15.0) * float(ct[0]) * (1.0 + 0.15 * float(diff))
	a["dm0"] = (7.0 + float(lv) * 2.2) * float(ct[1]) * (1.0 + 0.2 * float(diff))
	_merc_apply_gear(a)
	var kn := _merc_known(a)
	if kn.size() > before:
		msg_text = "%s が『%s』を習得した" % [a["name"], kn[kn.size() - 1][0]]
		msg_t = 3.0
		ftext(a["p"], "習得！", ct[4], 14)

## 技の自動発動：その場でいちばん得な技を tactics が選ぶ。使ったら true
func _merc_cast(a: Dictionary, tgt: int, tboss: bool, tp: Vector2) -> bool:
	var bk: Array = tac.best_skill(a, -2 if tboss else tgt, tp)
	if int(bk[0]) < 0:
		return false
	var s: Array = _merc_known(a)[bk[0]]
	tp = bk[1]
	var ap: Vector2 = a["p"]
	var ct: Array = MERC_CT[a["cls"]]
	a["scd"][bk[0]] = float(s[5])
	var el: String = tac.SK_EL.get(s[0], "phys")
	var sl: int = 1 + (int(a["lv"]) - int(s[2])) / 6
	var dmg: float = float(a["dm"]) * float(s[3]) * (1.0 + 0.08 * float(sl - 1)) * rng.randf_range(0.9, 1.15) * aid.mm(a, "dm") * (1.3 if float(a["bf"]) > 0.0 else 1.0)
	var col: Color = ct[4]
	var far: bool = float(a["rng"]) > 0.0
	a["cd"] = float(a["acd"]) * 0.8 * aid.mm(a, "cd")
	a["sw"] = 0.3
	ftext(ap + Vector2(0, -0.6), String(s[0]), col, 13)
	sfx("cast")
	if far and not String(s[1]) in ["self", "buff", "rise"]:
		beams.append({"a": ap, "b": tp, "t": 0.15, "col": col})
	match String(s[1]):
		"self":
			tac.area(a, ap, float(s[4]), dmg, el, 1.2 if String(s[0]) == "氷結波" else 0.0)
			add_ring(ap, float(s[4]), 0.4, col)
		"tgt":
			tac.area(a, tp, float(s[4]), dmg, el)
			add_ring(tp, float(s[4]), 0.45, col)
			sparks(tp, col, 8, 3.0)
		"single", "multi":
			var did := 0.0
			for h in (3 if String(s[1]) == "multi" else 1):
				if tboss:
					boss_hurt(dmg)
					ftext(tp, str(int(dmg)), col, 13)
					did += dmg
				elif tgt >= 0:
					did += tac.hit(a, tgt, dmg, el)
			sparks(tp, col, 6, 3.0)
			if String(s[0]) == "生命吸収":
				a["hp"] = minf(float(a["max"]), float(a["hp"]) + did * 0.4)
		"rise":
			aid.share("h_rise", clampi(sl, 1, 8), ap, true)
			msg_text = "%s の『%s』！ 倒れても1度だけ起き上がれる" % [a["name"], s[0]]
			msg_t = 2.5
		"chain":
			var hit := 0
			var last := tp
			for e in query(tp, 5.0):
				if hit >= 4:
					break
				if tac.eff(e, el) <= 0.0:
					continue
				tac.hit(a, e, dmg, el)
				beams.append({"a": last, "b": e_pos[e], "t": 0.18, "col": col})
				last = e_pos[e]
				hit += 1
			if tboss:
				boss_hurt(dmg)
		"buff":
			for m in mact:
				if not m["dead"]:
					m["bf"] = 10.0
					add_ring(m["p"], 1.4, 0.5, col)
			if a["cls"] == "healer":
				aid.share("h_might", clampi(sl, 1, 8), ap, true)
			msg_text = "%s の『%s』！ %s" % [a["name"], s[0], "みんなの攻撃が上がった" if a["cls"] == "healer" else "傭兵の攻撃が上がった"]
			msg_t = 2.0
	return true

func _update_mercs(dt: float) -> void:
	aid.tick(dt)
	mg_t -= dt
	if mg_t <= 0.0:
		mg_t = 4.0
		_merc_auto_gear()
		for mm0 in mact:
			if not mm0["dead"] and not mm0.has("remote"):
				_merc_levelup(mm0)
	for a in mact:
		if a.has("remote"):
			continue
		var ct: Array = MERC_CT[a["cls"]]
		if a["dead"]:
			a["rev"] = float(a["rev"]) - dt
			if float(a["rev"]) <= 0.0:
				a["dead"] = false
				a["hp"] = a["max"]
				a["p"] = _safe_pos(ppos + Vector2(1.2, 0.8))
				add_ring(a["p"], 1.6, 0.6, ct[4])
				msg_text = "%s が戦線に復帰した" % a["name"]
				msg_t = 2.0
			continue
		for kk in a["scd"].keys():
			a["scd"][kk] = float(a["scd"][kk]) - dt
		a["bf"] = float(a["bf"]) - dt
		a["cd"] = float(a["cd"]) - dt
		a["hit"] = float(a["hit"]) - dt
		a["hcd"] = float(a["hcd"]) - dt
		a["sw"] = maxf(0.0, float(a["sw"]) - dt)
		a["mv"] = 0
		var ap: Vector2 = a["p"]
		var mi := mact.find(a)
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
		tac.heal(a)
		# 狙い：効く相手・先に倒すべき相手を選ぶ（選び直しは0.25秒おき）
		var tgt := -1
		var tboss := false
		if not bool(a.get("far", false)):
			a["tgt_t"] = float(a.get("tgt_t", 0.0)) - dt
			var keep: int = int(a.get("tgt", -1))
			var ok: bool = keep >= 0 and keep < e_count and e_alive[keep] == 1 and e_pos[keep].distance_to(ap) < 11.0
			if keep == -2:
				ok = not boss.is_empty() and boss["alive"]
			if float(a["tgt_t"]) <= 0.0 or (keep != -1 and not ok):
				a["tgt_t"] = 0.25 + 0.03 * float(mi)
				tgt = tac.pick(a, mi)
				if tgt != keep:
					a["ef_t"] = 0.0
				a["tgt"] = tgt
			elif ok:
				tgt = keep
			tboss = tgt == -2
		if tac.guard(a, dt):
			ap = a["p"]
			if float(a["cd"]) > 0.0:
				continue
		if tgt >= 0 or tboss:
			var tp: Vector2 = boss["p"] if tboss else e_pos[tgt]
			var dv: Vector2 = tp - ap
			var td := dv.length()
			var reach: float = (2.0 if tboss else 1.5) if float(a["rng"]) <= 0.0 else float(a["rng"]) * 0.85
			# 6秒かけても減らない・たどり着けない相手は、しばらく後回し
			var thp: float = float(boss["hp"]) if tboss else e_hp[tgt]
			if float(a.get("ef_t", 0.0)) <= 0.0 or thp < float(a.get("ef_h", 0.0)) - 0.01:
				a["ef_h"] = thp
				a["ef_t"] = 6.0
			else:
				a["ef_t"] = float(a["ef_t"]) - dt
				if float(a["ef_t"]) <= 0.0 and not tboss:
					if not a.has("skip") or a["skip"].size() > 20:
						a["skip"] = {}
					a["skip"][tgt] = t_total + 8.0
					a["tgt_t"] = 0.0
			a["face"] = face_of(ap, dv.normalized())
			if td > reach:
				_merc_step(a, dv / maxf(td, 0.01), maxf(6.0, _pspd() * 1.1), dt)
				ap = a["p"]
			elif float(a["cd"]) <= 0.0:
				if _merc_cast(a, tgt, tboss, tp):
					continue
				a["cd"] = float(a["acd"]) * aid.mm(a, "cd")
				a["sw"] = 0.25
				var dmg: float = float(a["dm"]) * rng.randf_range(0.8, 1.2) * aid.mm(a, "dm") * (1.3 if float(a["bf"]) > 0.0 else 1.0)
				if float(a["rng"]) > 0.0:
					beams.append({"a": ap, "b": tp, "t": 0.12, "col": ct[4]})
				if tboss:
					boss_hurt(dmg)
					ftext(tp, str(int(dmg)), ct[4], 12)
				else:
					var el: String = tac.best_el(a["cls"], tgt)
					tac.hit(a, tgt, dmg, el)
					if a["cls"] == "mage" or a["cls"] == "warlock":
						tac.area(a, tp, 1.5, dmg * 0.5, el)
						add_ring(tp, 1.5, 0.25, ct[4])
				sparks(tp, ct[4], 4, 2.5)
		else:
			_merc_follow(a, mi, dt)
	# 傭兵どうしが重ならないよう押し合う
	for i1 in mact.size():
		var m1: Dictionary = mact[i1]
		if m1["dead"] or m1.has("remote"):
			continue
		for i2 in range(i1 + 1, mact.size()):
			var m2: Dictionary = mact[i2]
			if m2["dead"] or m2.has("remote"):
				continue
			var dv2: Vector2 = Vector2(m2["p"]) - Vector2(m1["p"])
			var dd2 := dv2.length()
			if dd2 < 0.95:
				var push: Vector2 = (dv2 / dd2 if dd2 > 0.01 else Vector2(1, 0.3).normalized()) * (0.95 - dd2) * minf(0.5, dt * 6.0)
				var q1: Vector2 = Vector2(m1["p"]) - push
				var q2: Vector2 = Vector2(m2["p"]) + push
				if _merc_ok(q1) and _los(m1["p"], q1):
					m1["p"] = q1
				if _merc_ok(q2) and _los(m2["p"], q2):
					m2["p"] = q2

## 主人公についていく：広い所では周りの持ち場へ、通路や迷路では道なりに後ろへ並ぶ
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
			a["face"] = face_of(np, fd.normalized())
	# 進めない時間を数え、2.5秒続いたら呼び寄せる
	if mvv.length() < spd * dt * 0.25 and l > 0.3:
		a["stk"] = float(a.get("stk", 0.0)) + dt
		if float(a["stk"]) > 2.5:
			_merc_recall(a, mi)
	else:
		a["stk"] = maxf(0.0, float(a.get("stk", 0.0)) - dt * 2.0)

func _draw_mercs(n: Node2D) -> void:
	var font := ThemeDB.fallback_font
	for a in mact:
		if a["dead"]:
			continue
		var ct: Array = MERC_CT[a["cls"]]
		var c := iso(a["p"])
		if tp_on():
			c = top_of(a["p"], 2.05, 74.0) + Vector2(0, 66.0)
		else:
			n.draw_set_transform(c + Vector2(0, -1), 0.0, Vector2(1.0, 0.47))
			n.draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 20, Color(ct[4].r, ct[4].g, ct[4].b, 0.75), 1.5)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if not hq_on:
			Heroes.draw(n, a["cls"], c, float(a["face"]), t_total + float(a["ph"]), float(a["sw"]) / 0.25 if float(a["sw"]) > 0.0 else 0.0, int(a["mv"]) == 1)
		if aid.key != "" and aid.k_of(a) == aid.key:        # 回復の相手の目印
			if not tp_on():
				n.draw_set_transform(c + Vector2(0, -1), 0.0, Vector2(1.0, 0.47))
				n.draw_arc(Vector2.ZERO, 21.0 + 1.5 * sin(t_total * 4.0), 0.0, TAU, 28, Color(0.45, 1.0, 0.55, 0.95), 2.5)
				n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			aid.cross(n, c + Vector2(0, -94.0), 6.0)
		var nm := "%s Lv%d" % [a["name"], int(a["lv"])]
		var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		n.draw_string(font, c + Vector2(-nw * 0.5, -74.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ct[4])
		n.draw_rect(Rect2(c + Vector2(-16, -70), Vector2(32, 4)), Color(0, 0, 0, 0.8))
		n.draw_rect(Rect2(c + Vector2(-16, -70), Vector2(32.0 * clampf(float(a["hp"]) / float(a["max"]), 0.0, 1.0), 4)), Color(0.4, 0.85, 0.55))

# ---- オートモード ----
func _los(a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var k := int(d / 0.4) + 1
	for i in range(1, k + 1):
		var q := a.lerp(b, float(i) / float(k))
		if not walkable(q.x, q.y):
			return false
	return true

## 幅優先探索：goal へ（frontier なら未探索の通れる場所へ）。セルの座標列を返す
func _bfs_path(from: Vector2, goal: Vector2, frontier: bool) -> Array:
	var sx := clampi(int(floor(from.x)), 0, MW - 1)
	var sy := clampi(int(floor(from.y)), 0, MH - 1)
	var gx := int(floor(goal.x))
	var gy := int(floor(goal.y))
	var prev := PackedInt32Array()
	prev.resize(MW * MH)
	prev.fill(-1)
	var q := PackedInt32Array()
	q.append(sy * MW + sx)
	prev[sy * MW + sx] = sy * MW + sx
	var head := 0
	var found := -1
	while head < q.size():
		var cur := q[head]
		head += 1
		var cx := cur % MW
		var cy := cur / MW
		if frontier:
			if expl.size() == MW * MH and expl[cur] == 0 and (cx != sx or cy != sy):
				found = cur
				break
		elif absi(cx - gx) <= 1 and absi(cy - gy) <= 1:
			found = cur
			break
		for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + dd.x
			var ny: int = cy + dd.y
			if nx < 0 or ny < 0 or nx >= MW or ny >= MH:
				continue
			var ni := ny * MW + nx
			if prev[ni] != -1 or not walkable(float(nx) + 0.5, float(ny) + 0.5):
				continue
			prev[ni] = cur
			q.append(ni)
	var path: Array = []
	if found < 0:
		return path
	var c := found
	while c != sy * MW + sx:
		path.append(Vector2(float(c % MW) + 0.5, float(c / MW) + 0.5))
		c = prev[c]
	path.reverse()
	return path

## オート中の技選び：覚えている技の中から、状況（敵の数・自分の体力・強化の有無）で最良のものを選ぶ
func _auto_pick_skill(tp: Vector2, dist: float, n_near: int, big: bool) -> String:
	var best := ""
	var bs := 0.5
	var hpr: float = php / maxf(1.0, pmaxhp)
	for id in sk_cast_ids():
		var sid := String(id)
		var lv := sk_level(sid)
		if lv <= 0:
			continue
		var K := String(SkData.SK[sid]["kind"])
		var mc := sk_mana(sid, lv)
		if pmp < mc + 2.0:
			continue
		var since: float = t_total - float(au_last.get(sid, -99.0))
		var sc := 0.0
		match K:
			"buff":
				if float(bufs.get(sid, 0.0)) > 1.0 or not SkData.BUFF.has(sid):
					continue
				sc = 3.2 if n_near > 0 else (1.5 if hpr < 0.6 else -1.0)
			"aura":
				if aura != "" or since < 20.0:
					continue
				sc = 1.6
			"heal":
				var hn: float = aid.need()
				sc = 6.0 if hn < 0.45 else (2.2 if hn < 0.7 else -5.0)
			"tele", "raise", "cexp":
				continue
			"skelwar":
				sc = 2.0 if since > 25.0 else -1.0
			"leap":
				sc = 1.2 if dist > 4.0 and dist < 7.0 else -2.0
			"cry":
				sc = 1.4 + 0.4 * float(n_near) if n_near >= 3 else -1.0
			"quake", "nova":
				sc = 1.6 + 0.5 * float(n_near) if dist <= 3.4 else -2.0
			"melee":
				if sid == "whirl":
					sc = 1.4 + 0.55 * float(n_near) if dist <= 2.6 else -2.0
				else:
					sc = 1.8 + 0.1 * float(lv) if dist <= 2.2 else -2.0
			"curse":
				sc = 1.6 if (big and since > 6.0) else -1.0
			_:
				# 遠距離系（矢・弾・光柱・隕石・ビームなど）
				if dist > 12.0:
					continue
				sc = 1.7 + 0.1 * float(lv) + 0.35 * float(n_near) + (0.6 if big else 0.0)
				if K == "meteor" or K == "zone" or K == "smite" or K == "divine":
					sc += 0.3 * float(n_near)
		if since < 2.5 and K != "heal":
			sc -= 1.4
		if sc > bs:
			bs = sc
			best = sid
	return best

## 戦闘中の補助技（回復・強化・オーラ）：敵が近くにいれば射程に関わらず使う
func _auto_support() -> bool:
	if cds[1] > 0.0:
		return false
	var hpr: float = php / maxf(1.0, pmaxhp)
	for id in sk_cast_ids():
		var sid := String(id)
		var lv := sk_level(sid)
		if lv <= 0:
			continue
		var K := String(SkData.SK[sid]["kind"])
		if not (K == "heal" or K == "buff" or K == "aura"):
			continue
		if pmp < sk_mana(sid, lv) + 2.0:
			continue
		var since: float = t_total - float(au_last.get(sid, -99.0))
		var ok := false
		match K:
			"heal":
				ok = aid.need() < 0.55
			"buff":
				ok = SkData.BUFF.has(sid) and float(bufs.get(sid, 0.0)) < 1.0 and since > 3.0
			"aura":
				ok = aura == "" and since > 20.0
		if ok:
			sk_right = sid
			_class_skills()
			au_last[sid] = t_total
			use_skill(1, ppos + Vector2(1, 0))
			return true
	return false

var au_note := ""          # いま何をしているか（画面に出す）
var au_goal := Vector2(-999, -999)
var au_re := 0.0           # 道を引き直すまでの時間
var au_noway := false
var au_fl := ""            # 階が変わったら覚えていることを消す
var au_skip := {}          # しばらく狙わない敵：番号 → 時刻
var au_tid := -99          # 攻撃が効いているかの見張り
var au_thp := 0.0
var au_tt := 0.0
var au_sp := Vector2.ZERO  # 進んでいるかの見張り
var au_st := 0.0
var au_what = null         # いま向かっている宝箱・落とし物
var au_man := false        # 自分でクリックした移動の途中
var au_front := Vector2(-999, -999)
var au_wb = null           # 行くと決めた宝箱・祠（着くまで変えない）
var au_wt := 0.0           # 決めてからの時間
var au_lt = null           # 拾うと決めた物
var au_lp: Array = []      # 行き来の見張り：[時刻, 位置]
var au_lk := ""            # そのときの進み具合
var au_lkt := 0.0
var au_boss_t := 0.0       # 抜け出すため、しばらく主へ向かう
var au_side := 0.0         # 引っかかったとき、横へずれる残り時間

## 全体の地図で道を探す。goal が木や箱でふさがっていれば、その隣まで
func _auto_path(from: Vector2, goal: Vector2) -> PackedVector2Array:
	return nv.path(from, goal, false)

## goal へ歩く。道がなければ false
func _auto_goto(goal: Vector2, _direct_ok: bool) -> bool:
	if _los_wide(ppos, goal, 0.22):
		nav.clear()
		au_goal = goal
		au_noway = false
		ptarget = goal
		nav_pt = goal
		moving = true
		return true
	if au_goal.distance_to(goal) > 1.0 or au_re <= 0.0 or (nav.is_empty() and not au_noway):
		au_re = 2.0
		au_goal = goal
		nav = _auto_path(ppos, goal)
		au_noway = nav.is_empty()
	if au_noway:
		moving = false
		return false
	moving = true
	_nav_step()
	return true

func _auto_skip(sec: float) -> void:
	if au_what is Dictionary:
		au_what["au_skip"] = t_total + sec
	au_what = null
	au_front = Vector2(-999, -999)
	au_re = 0.0
	nav.clear()

func _auto_ok(o: Dictionary) -> bool:
	return float(o.get("au_skip", 0.0)) <= t_total

## 自分で動かしている間は、オートは移動に口を出さない
func _auto_manual() -> bool:
	if kb_move or (hold_l and not ui_hold) or stick_id != -1:
		au_man = true
		return true
	if au_man:
		if moving or atk_once:
			return true
		au_man = false
		au_re = 0.0
	return false

func _update_auto(dt: float) -> void:
	if auto_mode == 0 or php <= 0.0:
		au_note = ""
		au_man = false
		return
	var key := "%d_%d_%s" % [diff, floor_no, mode]
	if key != au_fl:
		au_fl = key
		au_skip.clear()
		au_what = null
		au_front = Vector2(-999, -999)
		au_wb = null
		au_lt = null
		au_lp.clear()
		au_lk = ""
		au_boss_t = 0.0
		au_goal = Vector2(-999, -999)
		au_tid = -99
		au_st = 0.0
		au_man = false
		nav.clear()
	auto_t -= dt
	auto_pot -= dt
	au_re -= dt
	if auto_pot <= 0.0:
		if php < pmaxhp * 0.45 and int(pots.get("hp", 0)) > 0:
			drink_pot("hp")
			auto_pot = 1.5
		elif pmp < pmaxmp * 0.12 and int(pots.get("mp", 0)) > 0:
			drink_pot("mp")
			auto_pot = 1.5
	if _auto_manual():
		au_note = "手動で移動中"
		au_st = 0.0
		au_sp = ppos
		return
	if p_freeze > 0.0 or leap_t > 0.0 or not p_pull.is_empty():
		au_st = 0.0
		return
	var am: int = auto_mode
	var vil := _in_village()
	# 進んでいるかの見張り：2.5秒ほとんど動けなければ、横へずれて道を引き直す
	if ppos.distance_to(au_sp) > 0.6:
		au_sp = ppos
		au_st = 0.0
	else:
		au_st += dt
	if au_side > 0.0:
		au_side -= dt
		if moving:
			return
		au_side = 0.0
	_auto_loop(dt, vil)
	# 戦う
	if not vil and _auto_fight(dt, am):
		return
	atk_target = -1
	if au_st > 2.5 and am >= 2 or au_st > 2.5 and au_what != null:
		au_st = 0.0
		_auto_skip(40.0)
		for k in 10:
			var sq := ppos + Vector2.from_angle(rng.randf() * TAU) * 1.6
			if _los_wide(ppos, sq, 0.2):
				ptarget = sq
				nav_pt = sq
				moving = true
				au_side = 0.8
				break
		au_note = "回り道"
		return
	# 拾う
	if not vil:
		var bd: float = [0.0, 6.0, 7.0, 11.0][am]
		var bl = null
		# 拾うと決めた物は、拾うか無くなるまで変えない（遠回りの途中でやめて、行き来するのを防ぐ）
		if au_lt != null and _auto_ok(au_lt) and (loot.has(au_lt) or (ground.has(au_lt) and bag_room(au_lt["item"]))) and Vector2(au_lt["p"]).distance_to(ppos) < 26.0:
			bl = au_lt
			bd = -1.0
		for g in ground:
			var gd: float = Vector2(g["p"]).distance_to(ppos)
			if gd < bd and pk_ok(g["item"]) and _auto_ok(g) and bag_room(g["item"]) and _road(g["p"]) < 30:
				bd = gd
				bl = g
		for l in loot:
			var ld: float = Vector2(l["p"]).distance_to(ppos)
			if ld < bd and pk_ok_loot(l) and _auto_ok(l) and _road(l["p"]) < 30:
				bd = ld
				bl = l
		au_lt = bl
		if bl != null:
			au_what = bl
			if _auto_goto(bl["p"], true):
				au_note = "拾いに行く"
				return
			_auto_skip(60.0)
	au_what = null
	if am <= 1:
		moving = false
		au_note = "村の外へ出ると戦います" if vil else "敵を待っています（移動は自分で）"
		return
	if am == 3 and mode == "" and _auto_explore():
		return
	# 主のもとへ。倒したら階段へ
	var alive: bool = not boss.is_empty() and boss["alive"]
	var gp: Vector2 = Vector2(boss["p"]) if alive else boss_c
	au_note = "主のもとへ" if alive else ("階段へ" if mode == "" else "元の世界へ")
	if ppos.distance_to(gp) < 0.3:
		moving = false
	elif not _auto_goto(gp, false):
		au_note = "道を探しています"
		if not alive or not _auto_goto(boss_c, false):
			_auto_wander()

## 歩く道のり（分からない・遠すぎる・届かないときは、とても遠いとみなす）
func _road(p: Vector2) -> int:
	var st: int = nv.steps(p)
	if st >= 0:
		return st
	return int(p.distance_to(ppos)) + 1 if _los_wide(ppos, p, 0.22) else 999

## 同じ所を行き来していないかの見張り。25秒たっても狭い範囲にいて、何も進んでいなければ、行き先を変える
func _auto_loop(dt: float, vil: bool) -> void:
	au_boss_t = maxf(0.0, au_boss_t - dt)
	var op := 0
	for o in wobjs:
		op += 1 if (o["open"] if o["kind"] == "chest" else o["used"]) else 0
	var k := "%d_%d_%d_%d" % [kills, op, ground.size() + loot.size(), auto_mode]
	if vil or auto_mode < 2 or k != au_lk or php <= 0.0:
		au_lk = k
		au_lp.clear()
		return
	au_lkt -= dt
	if au_lkt > 0.0:
		return
	au_lkt = 0.5
	au_lp.append(ppos)
	if au_lp.size() <= 50:
		return
	au_lp.pop_front()
	var r := Rect2(au_lp[0], Vector2.ZERO)
	var ln := 0.0
	for i in range(1, au_lp.size()):
		r = r.expand(au_lp[i])
		ln += Vector2(au_lp[i]).distance_to(au_lp[i - 1])
	# 歩いた長さのわりに、範囲が狭い＝行ったり来たり
	if ln < 14.0 or ln < 2.4 * (r.size.x + r.size.y):
		return                       # 立ち止まって戦っている・先へ進んでいる
	au_lp.clear()
	for o in [au_wb, au_lt]:
		if o is Dictionary:
			o["au_skip"] = t_total + 90.0
	au_wb = null
	au_lt = null
	if au_tid >= 0:
		au_skip[au_tid] = t_total + 30.0
	var fc := int(au_front.y) * MW + int(au_front.x)
	if au_front.x >= 0.0 and fc < expl.size():
		expl[fc] = 1                     # 見えない角は、見たことにして先へ
	au_front = Vector2(-999, -999)
	au_re = 0.0
	nav.clear()
	au_boss_t = 25.0

## 宝箱・祠・まだ見ていない場所を回る。行く所がなくなったら false
func _auto_explore() -> bool:
	if au_boss_t > 0.0:
		return false
	# 一度行くと決めた宝箱・祠は、着くまで変えない
	if au_wb != null and (not wobjs.has(au_wb) or not _auto_ok(au_wb) or (au_wb["open"] if au_wb["kind"] == "chest" else au_wb["used"])):
		au_wb = null
	if au_wb == null:
		var wd := 45
		for o in wobjs:
			if ((o["kind"] == "chest" and not o["open"]) or (o["kind"] == "shrine" and not o["used"])) and _auto_ok(o):
				var d2 := _road(o["p"])
				if d2 < wd:
					wd = d2
					au_wb = o
		au_wt = t_total
	if au_wb != null:
		au_what = au_wb
		if t_total - au_wt < 90.0 and _auto_goto(au_wb["p"], false):
			au_note = "宝箱へ" if au_wb["kind"] == "chest" else "祠へ"
			return true
		au_wb = null
		_auto_skip(120.0)
		return true
	var fc := int(au_front.y) * MW + int(au_front.x)
	if au_front.x < 0.0 or expl[fc] != 0 or ppos.distance_to(au_front) < 0.6:
		if au_front.x >= 0.0 and expl[fc] == 0:
			expl[fc] = 1             # 着いたのに見えない角：同じ所へ戻らないようにする
		if auto_t > 0.0 and au_front.x < 0.0:
			return false
		var fp := _bfs_path(ppos, Vector2.ZERO, true)
		if fp.is_empty():
			au_front = Vector2(-999, -999)
			auto_t = 5.0
			return false
		au_front = fp[-1]
	if _auto_goto(au_front, false):
		au_note = "探索中"
		return true
	au_front = Vector2(-999, -999)
	auto_t = 5.0
	return false

func _auto_wander() -> void:
	for k in 12:
		var q := ppos + Vector2.from_angle(rng.randf() * TAU) * 3.0
		if _los_wide(ppos, q, 0.2):
			ptarget = q
			nav_pt = q
			moving = true
			au_side = 1.0
			return

## 魔法がいっさい効かない敵か（杖の職業では倒せないので、オートは相手にせず先へ進む）
func _imm_magic(i: int) -> bool:
	var tr = e_tr[i] if i < e_tr.size() else null
	return tr != null and tr.has("imm") and (tr["imm"].has("magic") or tr["imm"].has("arcane"))

## 近くの敵と戦う。相手がいなければ false
func _auto_fight(dt: float, am: int) -> bool:
	if hill.auto():
		return true
	var rr: float = [0.0, 9.0, 6.5, 13.0][am]
	var tgt := -1
	var bs := 999.0
	var mag: bool = String(pst.get("wt", "fist")) in ["staff", "wand"]
	for e in query(ppos, rr):
		if e_alive[e] != 1 or float(au_skip.get(e, 0.0)) > t_total:
			continue
		var d: float = e_pos[e].distance_to(ppos)
		if d > rr or d >= bs or (mag and _imm_magic(e)):
			continue
		# 壁の向こうの敵は、すぐそばまで来たものだけ相手にする
		if not hill.aim_ok(e_pos[e]):
			# 見えない敵は、実際に歩く道のりで考える（崖の上など、遠回りになる相手は後回し）
			var stp: int = nv.steps(e_pos[e])
			if stp < 0 or stp > (26 if am == 3 else 12) + (14 if e == au_tid else 0):
				continue
			d = 2.0 + 0.85 * float(stp) - (3.0 if e == au_tid else 0.0)
			if d >= bs:
				continue
		else:
			# 見えていても、崖や川ごしで大きく遠回りになる相手は、手が届く職業のときだけ狙う
			if d > attack_range() and not _los_wide(ppos, e_pos[e], 0.2):
				var st2: int = nv.steps(e_pos[e])
				if st2 < 0 or st2 > (26 if am == 3 else 12) + (14 if e == au_tid else 0):
					continue
				d = maxf(d, 0.7 * float(st2))
			if e == au_tid:
				d -= 1.0
		bs = d
		tgt = e
	var tp := Vector2.ZERO
	var big := false
	if not boss.is_empty() and boss["alive"]:
		var bd: float = Vector2(boss["p"]).distance_to(ppos)
		if bd < rr + 3.0 and bd < bs + 1.0 and _los(ppos, boss["p"]):
			tgt = -2
	if tgt == -1:
		au_tid = -99
		return false
	if tgt == -2:
		tp = boss["p"]
		big = true
	else:
		tp = e_pos[tgt]
		big = e_mod[tgt] > 0
	atk_target = tgt if tgt >= 0 else -1
	au_note = "主と戦闘中" if tgt == -2 else "戦闘中"
	# 攻撃が効いているか：3秒減らなければ近づいて通常攻撃、9秒なら別の相手へ
	var hp: float = float(boss["hp"]) if tgt == -2 else float(e_hp[tgt])
	if tgt != au_tid or hp < au_thp - 0.01:
		au_tid = tgt
		au_thp = hp
		au_tt = 0.0
	else:
		au_tt += dt
	if au_tt > 9.0:
		au_tt = 0.0
		if tgt >= 0:
			au_skip[tgt] = t_total + 15.0
		else:
			_auto_wander()
		return true
	var dist := ppos.distance_to(tp)
	var see: bool = hill.aim_ok(tp)
	if _auto_support():
		return true
	var weak := au_tt > 3.0
	var melee: bool = attack_range() < 5.0
	var rg := attack_range() + (1.0 if tgt == -2 and not weak else 0.0)
	if weak:
		rg = minf(rg, 1.4 if melee else 4.0)
	if see and cds[1] <= 0.0:
		if bool(acfg.get("autoskill", true)):
			var pick := "" if weak else _auto_pick_skill(tp, dist, query(ppos, 3.5).size(), big)
			if pick != "":
				moving = false
				nav.clear()
				au_st = 0.0
				sk_right = pick
				_class_skills()
				au_last[pick] = t_total
				use_skill(1, tp)
				return true
		elif dist <= rg:
			var sk1: Dictionary = skills[1]
			if pmp >= float(sk1["mp"]) * (1.0 if sk1.get("kind", "") == "w" else 0.2) + 5.0 and sk1.get("kind", "") != "heal":
				moving = false
				nav.clear()
				use_skill(1, tp)
				return true
	if see and dist <= rg:
		moving = false
		nav.clear()
		au_st = 0.0
		if cds[0] <= 0.0:
			use_skill(0, tp)
		return true
	if au_st > 2.5 or not _auto_goto(tp, true):
		# たどり着けない敵はしばらく無視する
		au_st = 0.0
		if tgt >= 0:
			au_skip[tgt] = t_total + 12.0
		au_tid = -99
		au_re = 0.0
		return false
	return true

func _draw_allies(n: Node2D) -> void:
	var fnt := ThemeDB.fallback_font
	for a in allies:
		var tx := _mon_tex(a["type"])
		if tx == null:
			continue
		var s: Vector2 = iso(a["p"])
		var d: int = posmod(int(round(float(a["face"]) / (PI / 4.0))), 8)
		var f := 6
		if a["mv"] == 1:
			f = int(fposmod((t_total + float(a["ph"])) * 6.7, 6.0))
		elif a["mv"] == 2 or float(a["cd"]) > float(a["acd"]) - 0.25:
			f = 7
		n.draw_set_transform(s + Vector2(0, -1), 0.0, Vector2(1.0, 0.47))
		n.draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 20, Color(0.47, 1.0, 0.75, 0.7), 1.5)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if not a4():
			n.draw_texture_rect_region(tx, Rect2(s + Vector2(-80.0, -124.8) * 0.77, Vector2(160.0, 160.0) * 0.77), _msrc(tx, f, d), Color(0.75, 1.0, 0.9))
		var nm: String = a["name"]
		var nw := fnt.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		n.draw_string(fnt, s + Vector2(-nw * 0.5, -62.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.55, 1.0, 0.8))

var cast_at := Vector2.ZERO
func _melee_one(mult: float, ar_m: float, ang: float, dir: Vector2, col: Color, arc: float) -> void:
	# 指した場所にいちばん近い敵を打つ（以前は、狙いと関係なく自分に一番近い敵に当たっていた）
	var best := -1
	var bd := 99.0
	for i in query(ppos, 2.1):
		var v := e_pos[i] - ppos
		var td: float = e_pos[i].distance_to(cast_at)
		if absf(angle_difference(ang, v.angle())) <= 1.2 and td < bd:
			bd = td
			best = i
	if best >= 0 and not boss.is_empty() and boss["alive"] and Vector2(boss["p"]).distance_to(ppos) < 2.9 and Vector2(boss["p"]).distance_to(cast_at) < bd:
		best = -1
	if best >= 0:
		strike(best, mult, ar_m)
	else:
		_strike_others(ppos + dir * 1.2, 0.9, mult)
	var wk := String(pst.get("wt", ""))
	if wk == "spear":
		stab_fx(ppos, dir, 3.0, 0.6, col, "thrust")
	elif wk == "knuckle" or (wk == "fist"):
		stab_fx(ppos, dir, 1.9, 0.7, col, "punch")
	else:
		slash(ppos, ang, 2.1, maxf(arc, 1.9), col, "iai" if wk == "katana" else "sword", act_n)

## 敵の攻撃が当たるか（ブラウザ版 monRoll：命中→ブロックの順に判定）
func mon_roll(ar: float, lvl: int) -> String:
	var ch := clampf(1.2 * ar / (ar + float(pst.get("def", 12.0))) * 2.0 * float(lvl) / float(lvl + plvl), 0.05, 0.95)
	if float(pst.get("dodge", 0.0)) > 0.0 and rng.randf() * 100.0 < minf(60.0, float(pst["dodge"])):
		return "miss"
	if rng.randf() > ch:
		return "miss"
	if rng.randf() * 100.0 < float(pst.get("block", 0.0)):
		return "block"
	return "hit"

func _enemy_hit(i_type: int, dmg: float) -> void:
	if net != null and net.rem_uid != "":
		net.ev_hit(net.rem_uid, i_type, dmg, "phys")
		return
	var ex: Array = MonData.EXT.get(mon_types[i_type], [10.0, 30.0, 1.0])
	var r := mon_roll(float(ex[1]) * (1.0 + float(area_lvl) * 0.06), area_lvl)
	if r == "miss":
		ftext(ppos, "ミス", Color(0.67, 0.67, 0.67), 12)
	elif r == "block":
		ftext(ppos, "ブロック", Color(0.6, 0.8, 1.0), 13)
	else:
		hurt_player(dmg * rng.randf_range(0.7, 1.3), "phys")

func xp_need(l: int) -> float:
	return round(40.0 * pow(float(l), 1.6))

## 経験値とレベルアップ（ブラウザ版と同じ式。能力値は当面、体力と魔力へ自動で振る）
func gain_xp(v: float) -> void:
	if plvl >= LVMAX:
		return
	pxp += v * float(gs["xpm"]) * (1.0 + float(pst.get("xpP", 0.0)) / 100.0) * (1.25 if p_slc > 0.0 else 1.0)
	while pxp >= xp_need(plvl) and plvl < LVMAX:
		pxp -= xp_need(plvl)
		plvl += 1
		stat_pts += 5
		skill_pts += 1
		recalc()
		php = pmaxhp
		pmp = pmaxmp
		add_ring(ppos, 2.6, 0.8, Color(1.0, 0.9, 0.43))
		sparks(ppos, Color(1.0, 0.9, 0.55), 30, 5.0)
		msg_text = "レベル %d に上がった！（C: 能力と技にポイントを振る）" % plvl
		if snd != null:
			snd.jingle()
		msg_t = 3.5
		flash = 0.0

func _mon_tex(t0: String) -> Texture2D:
	var t: String = MonVar.BASE.get(t0, t0)
	if mon_tex.has(t):
		return mon_tex[t]
	var path := "res://assets/mon/%s.webp" % {"nightghost": "wraith", "bloodghost": "banshee"}.get(t, t)
	var tx: Texture2D = null
	if ResourceLoader.exists(path):
		tx = load(path)
	if tx == null:
		var im := Image.load_from_file(path)
		if im != null:
			tx = ImageTexture.create_from_image(im)
	mon_tex[t] = tx
	return tx

const ROBED := ["mage", "necro", "hexer", "hooker", "blinker", "mummy", "wraith", "banshee", "faceless", "plaguedoc", "keeper", "priest", "barriermage", "necrolord", "voidwalker", "sunpriest", "reaper2", "frostwraith", "soulleech", "twinsoul", "phantomblade", "manaeater", "doll"]

## 敵の絵の切り出し（1コマの大きさは絵の幅の1/8）
func _msrc(tx: Texture2D, f: int, d: int) -> Rect2:
	var c := float(tx.get_width()) / 8.0
	return Rect2(float(f) * c, float(d) * c, c, c)

## 敵：ブラウザ版の絵（8方向×歩行6コマ＋待機＋攻撃）を、主人公との前後関係を守って描く
## 敵の特性（無効・反撃・棘…）のキー一覧
func _trait_keys(i: int) -> Array:
	var out: Array = []
	var trd = e_tr[i]
	if trd != null:
		for im in trd.get("imm", []):
			out.append(String(im))
		for tk2 in MonTr.TRK:
			if trd.has(tk2):
				out.append(String(tk2))
	if e_el.size() > i and e_el[i] == 1:
		out.append("elite")
	return out

## 特性の小さなアイコン（字と色）
func _trait_chip(k: String) -> Array:
	var lab := {"phys": "物", "fire": "火", "cold": "冷", "light": "電", "magic": "魔", "counter": "反", "thorn": "棘", "reflect": "返", "leech": "吸", "heal": "癒", "split": "分", "aura": "灼", "regen": "再", "chillAura": "凍", "manaburn": "焼", "dblast": "爆", "barrier": "障", "evade": "避", "enrage": "怒", "summon": "召", "elite": "王"}
	var col := {"phys": Color(0.75, 0.75, 0.78), "fire": Color(1.0, 0.5, 0.2), "cold": Color(0.55, 0.85, 1.0), "light": Color(1.0, 0.93, 0.35), "magic": Color(0.8, 0.55, 1.0), "elite": Color(1.0, 0.78, 0.25)}
	return [String(lab.get(k, "特")), col.get(k, Color(0.72, 0.65, 0.95))]

func _enemy_name(i: int) -> String:
	if e_name.has(i):
		return String(e_name[i])
	var nm: String = MonData.MT[mon_types[e_type[i]]]["n"]
	var vi2: int = e_vi[i]
	nm = (nm + "隊長") if vi2 == 7 else (String(MonTr.VPRE[vi2]) + nm)
	var el: bool = e_el.size() > i and e_el[i] == 1
	if el and e_mod.size() > i and e_mod[i] > 0:
		nm = CHN[e_mod[i]] + nm
	elif el:
		nm = "精鋭 " + nm
	elif e_odd[i] == 1:
		nm = "特異な" + nm
	return nm

## 頭上のゲージの上に並べる特性アイコン
func _draw_trait_row(n: Node2D, keys: Array, cx: float, y: float) -> void:
	if keys.is_empty():
		return
	var fnt := ThemeDB.fallback_font
	var w := 15.0
	var x0 := cx - float(keys.size()) * w * 0.5
	for q in keys.size():
		var ch: Array = _trait_chip(String(keys[q]))
		var r := Rect2(x0 + float(q) * w, y, w - 1.5, 13.0)
		n.draw_rect(r, Color(0.04, 0.03, 0.03, 0.82))
		n.draw_rect(r, Color(ch[1].r, ch[1].g, ch[1].b, 0.9), false, 1.0)
		n.draw_string(fnt, Vector2(r.position.x + 1.5, r.position.y + 11.0), String(ch[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ch[1])

func _draw_enemies(n: Node2D, behind: bool) -> void:
	var ids := query(ppos, 19.0)
	var pk := ppos.x + ppos.y
	var lst: Array = []
	for i in ids:
		var k: float = e_pos[i].x + e_pos[i].y
		if (k < pk) == behind:
			lst.append(i)
	lst.sort_custom(func(a, b): return e_pos[a].x + e_pos[a].y < e_pos[b].x + e_pos[b].y)
	for i in lst:
		var ep: Vector2 = e_pos[i]
		var ei := int(floor(ep.y)) * MW + int(floor(ep.x))
		if expl.size() == MW * MH and expl[ei] == 0:
			continue
		var tx := _mon_tex(mon_types[e_type[i]])
		if tx == null:
			continue
		var s := iso(e_pos[i])
		var d: int = posmod(int(round(e_face[i] / (PI / 4.0))), 8)
		var f := 6
		if e_mv[i] == 1:
			f = int(fposmod((t_total + e_ph[i]) * 6.7, 6.0))
		elif e_mv[i] == 2:
			f = 7 if fposmod(t_total + e_ph[i], 0.9) < 0.3 else 6
		if f == 6 and ROBED.has(MonVar.BASE.get(mon_types[e_type[i]], mon_types[e_type[i]])):
			# ローブ・外套は立ち止まっていても裾がゆらぐ
			f = int(fposmod((t_total + e_ph[i]) * 2.6, 6.0))
		var el: bool = e_el.size() > i and e_el[i] == 1
		var sc := 0.77  # ブラウザ版と同じ画面上の大きさ
		if tp_on():
			if s.x < -5000.0 or (i != hover_e and i != atk_target and not _los(ppos, ep)):
				continue
			if el:
				n.draw_polyline(_gpts(ep, 0.55, 20), AURC[e_mod[i]] if e_mod.size() > i else AURC[2], 2.0)
			s = v25.proj(ep, 2.3 if el else 2.0) + Vector2(0, 62.0 * sc)
		elif el:
			# 精鋭の足元のオーラ（種類ごとの色の破線の輪）
			var ac2: Color = AURC[e_mod[i]] if e_mod.size() > i else AURC[2]
			n.draw_set_transform(s + Vector2(0, -1), 0.0, Vector2(1.0, 0.47))
			for q in 12:
				var a0 := float(q) / 12.0 * TAU + t_total * 1.6
				n.draw_arc(Vector2.ZERO, 17.0, a0, a0 + 0.3, 4, Color(ac2.r, ac2.g, ac2.b, 0.85), 2.0)
			n.draw_circle(Vector2.ZERO, 30.0, Color(ac2.r, ac2.g, ac2.b, 0.10 + 0.04 * sin(t_total * 4.0)))
			n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var dst := Rect2(s + Vector2(-80.0 * sc, -124.8 * sc), Vector2(160.0, 160.0) * sc)
		var col := Color.WHITE
		var ghostly: bool = GHOSTS.has(mon_types[e_type[i]])
		if ghostly:
			var bl: bool = mon_types[e_type[i]] == "bloodghost"
			col = Color(1.0, 0.42, 0.42, 0.62) if bl else Color(0.65, 0.85, 1.0, 0.5 + 0.12 * sin(t_total * 3.0 + e_ph[i]))
			dst.position.y -= 12.0 + 5.0 * sin(t_total * 2.2 + e_ph[i])
		# 足元の接地影（層になった柔らかい影）
		if not hq_on:
			n.draw_set_transform(s + Vector2(0, 1), 0.0, Vector2(1.0, 0.45))
			n.draw_circle(Vector2.ZERO, 17.0, Color(0, 0, 0, 0.14))
			n.draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.18))
			n.draw_circle(Vector2.ZERO, 7.0, Color(0, 0, 0, 0.22))
			n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			n.draw_texture_rect_region(tx, dst, _msrc(tx, f, d), col)
		# 体力バー：傷ついた敵・指している敵・精鋭だけ（ブラウザ版と同じ）
		var hov: bool = i == hover_e
		if e_hp[i] < e_max[i] or hov or el:
			var bw := 30.0 * (1.3 if el else 1.0)
			var by := s.y - 62.0 * sc / 0.77 * 0.77 - 6.0
			n.draw_rect(Rect2(s.x - bw * 0.5 - 1.0, by - 1.0, bw + 2.0, 5.0), Color(0, 0, 0, 0.7))
			n.draw_rect(Rect2(s.x - bw * 0.5, by, bw * clampf(e_hp[i] / maxf(e_max[i], 1.0), 0.0, 1.0), 3.0), Color(0.86, 0.2, 0.15) if not el else Color(1.0, 0.75, 0.25))
			_draw_trait_row(n, _trait_keys(i), s.x, by - 16.0)
		if hov or el:
			var fnt := ThemeDB.fallback_font
			var nm: String = MonData.MT[mon_types[e_type[i]]]["n"]
			if e_name.has(i):
				nm = e_name[i]
			else:
				var vi2: int = e_vi[i]
				nm = (nm + "隊長") if vi2 == 7 else (String(MonTr.VPRE[vi2]) + nm)
				if el and e_mod.size() > i and e_mod[i] > 0:
					nm = CHN[e_mod[i]] + nm
				elif el:
					nm = "精鋭 " + nm
				elif e_odd[i] == 1:
					nm = "特異な" + nm
			var nw := fnt.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			n.draw_string_outline(fnt, Vector2(s.x - nw * 0.5, s.y - 62.0 * sc - 12.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.85))
			n.draw_string(fnt, Vector2(s.x - nw * 0.5, s.y - 62.0 * sc - 12.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.8, 0.35) if el else Color(0.95, 0.9, 0.8))
			var trd = e_tr[i]
			if trd != null:
				var tl := ""
				for im in trd.get("imm", []):
					tl += String(MonTr.TRN.get(im, im)) + " "
				for tk2 in MonTr.TRK:
					if trd.has(tk2):
						tl += String(MonTr.TRN[tk2]) + " "
				var tw := fnt.get_string_size(tl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				n.draw_string_outline(fnt, Vector2(s.x - tw * 0.5, s.y - 62.0 * sc - 25.0), tl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(0, 0, 0, 0.85))
				n.draw_string(fnt, Vector2(s.x - tw * 0.5, s.y - 62.0 * sc - 25.0), tl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.69, 0.63) if trd.has("imm") else Color(0.85, 0.82, 0.94))
			if trd != null and float(trd.get("_bar", 0.0)) > 0.0:
				n.draw_arc(s + Vector2(0, -28.0 * sc), 26.0 * sc, 0.0, TAU, 24, Color(0.55, 0.82, 1.0, 0.7), 1.6)

## 完全3Dで、絵の1単位が画面のどれだけに見えるか（遠いほど小さい）
func pxk(p: Vector2) -> float:
	return v25.proj(p, 0.0).distance_to(v25.proj(p, 1.0)) / 45.0 if tp_on() else 1.0

func _draw_portal(n: Node2D, wp: Vector2, tint: Color = Color(0.45, 0.8, 1.0)) -> void:
	var pc := iso(wp)
	if tp_on():
		var q := pxk(wp)
		if pc.x < -5000.0 or q > 40.0:
			return
		for k in 4:
			var r := (34.0 - float(k) * 7.0) * q
			n.draw_set_transform(pc + Vector2(0, -42.0 * q), 0.0, Vector2(0.6, 1.0))
			n.draw_arc(Vector2.ZERO, r, t_total * (2.0 + k) + k, t_total * (2.0 + k) + k + 4.8, 32, Color(tint.r + 0.1, tint.g + 0.05, tint.b + 0.05, 0.9 - k * 0.18), 3.0 * maxf(0.6, q))
		n.draw_circle(Vector2.ZERO, 26.0 * q, Color(tint.r, tint.g, tint.b, 0.25 + 0.1 * sin(t_total * 5.0)))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	n.draw_set_transform(pc, 0.0, Vector2(1.0, 0.45))
	n.draw_circle(Vector2.ZERO, 30.0, Color(tint.r * 0.6, tint.g * 0.9, tint.b, 0.22))
	n.draw_set_transform(pc + Vector2(0, -30), 0.0, Vector2(0.55, 1.0))
	for k in 3:
		var r := 30.0 - float(k) * 7.0
		n.draw_arc(Vector2.ZERO, r, t_total * (2.0 + k) + k, t_total * (2.0 + k) + k + 4.8, 28, Color(tint.r + 0.1, tint.g + 0.05, tint.b + 0.05, 0.9 - k * 0.2), 3.0)
	n.draw_circle(Vector2.ZERO, 22.0, Color(tint.r, tint.g, tint.b, 0.25 + 0.1 * sin(t_total * 5.0)))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_stall(n: Node2D, wp: Vector2, col: Color) -> void:
	# 屋台：木の台と縞の日よけ（奥に商人が立つ）
	var a := iso(wp + Vector2(-1.2, -0.6))
	var b := iso(wp + Vector2(1.2, -0.6))
	var c := iso(wp + Vector2(1.2, 0.6))
	var d := iso(wp + Vector2(-1.2, 0.6))
	var up := Vector2(0, -15)
	n.draw_colored_polygon(PackedVector2Array([d, c, c + up, d + up]), Color(0.3, 0.19, 0.1))
	n.draw_colored_polygon(PackedVector2Array([c, b, b + up, c + up]), Color(0.24, 0.15, 0.08))
	n.draw_colored_polygon(PackedVector2Array([a + up, b + up, c + up, d + up]), Color(0.5, 0.34, 0.18))
	var h1 := Vector2(0, -46)
	var h2 := Vector2(0, -36)
	n.draw_line(a, a + h1, Color(0.3, 0.2, 0.1), 4.0)
	n.draw_line(b, b + h1, Color(0.3, 0.2, 0.1), 4.0)
	for k in 6:
		var t0 := float(k) / 6.0
		var t1 := float(k + 1) / 6.0
		var q0 := a.lerp(b, t0)
		var q1 := a.lerp(b, t1)
		var r0 := d.lerp(c, t0)
		var r1 := d.lerp(c, t1)
		var cc := col if k % 2 == 0 else Color(0.9, 0.85, 0.7)
		n.draw_colored_polygon(PackedVector2Array([q0 + h1, q1 + h1, r1 + h2, r0 + h2]), cc)
	n.draw_line(d + h2, c + h2, col.darkened(0.4), 2.0)

## 敵の範囲攻撃の予告：血だまり・回る五芒星・せり上がる牙
## 地面に描いた円を、いまの視点で見た形の点列にする（カメラの後ろに回る所は除く）
func _gpts(c: Vector2, r: float, seg: int, a0: float = 0.0) -> PackedVector2Array:
	var o := PackedVector2Array()
	for k in seg + 1:
		var q := iso(c + Vector2.from_angle(a0 + TAU * float(k) / float(seg)) * r)
		if q.x > -5000.0:
			o.append(q)
	return o

func _dread_tp(n: Node2D, ma: Dictionary) -> void:
	var c: Vector2 = ma["p"]
	var mk: float = clampf(float(ma["t"]) / maxf(float(ma["d0"]), 0.01), 0.0, 1.0)
	var mc: Color = EL_COL.get(ma["el"], Color(0.9, 0.75, 0.43)) if String(ma["el"]) != "phys" else Color(0.9, 0.3, 0.2)
	var R: float = ma["r"]
	var pu: float = 0.5 + 0.5 * sin(t_total * (10.0 + 18.0 * (1.0 - mk)))
	var o := _gpts(c, R, 40)
	if o.size() < 41:
		return
	n.draw_colored_polygon(o.slice(0, 40), Color(mc.r * 0.45, 0.0, 0.02, 0.30 + 0.25 * (1.0 - mk)))
	n.draw_polyline(o, Color(mc.r, mc.g, mc.b, 0.55 + 0.4 * pu), 3.0)
	n.draw_polyline(_gpts(c, maxf(0.05, R * mk), 32), Color(1.0, 0.92, 0.85, 0.85), 2.0)
	var rot: float = t_total * 1.4
	for k in 5:
		n.draw_line(iso(c + Vector2.from_angle(rot + float(k) * TAU / 5.0) * R * 0.86), iso(c + Vector2.from_angle(rot + float(k + 2) * TAU / 5.0) * R * 0.86), Color(mc.r, mc.g, mc.b, 0.5 + 0.3 * pu), 1.8)

func _draw_dread_circle(n: Node2D, ma: Dictionary) -> void:
	if tp_on():
		_dread_tp(n, ma)
		return
	var mk: float = clampf(float(ma["t"]) / maxf(float(ma["d0"]), 0.01), 0.0, 1.0)
	var inv: float = 1.0 - mk
	var mc: Color = EL_COL.get(ma["el"], Color(0.9, 0.75, 0.43)) if String(ma["el"]) != "phys" else Color(0.9, 0.3, 0.2)
	var dark := Color(0.22, 0.0, 0.02).lerp(mc.darkened(0.55), 0.35)
	var R: float = float(ma["r"]) * 45.25
	var pu: float = 0.5 + 0.5 * sin(t_total * (10.0 + 18.0 * inv))
	n.draw_set_transform(iso(ma["p"]), 0.0, Vector2(1.0, 0.5))
	# 地面を染める暗い血だまり
	n.draw_circle(Vector2.ZERO, R, Color(dark.r, dark.g, dark.b, 0.30 + 0.25 * inv))
	n.draw_circle(Vector2.ZERO, R * 0.78, Color(dark.r * 0.6, dark.g * 0.6, dark.b * 0.6, 0.28 + 0.2 * inv))
	# 外周の二重の輪
	n.draw_arc(Vector2.ZERO, R, 0.0, TAU, 56, Color(mc.r, mc.g, mc.b, 0.55 + 0.4 * pu), 2.5)
	n.draw_arc(Vector2.ZERO, R * 0.94, 0.0, TAU, 56, Color(0.1, 0.0, 0.0, 0.7), 1.5)
	# 回る五芒星（逆回転で内側にも）
	var rot: float = t_total * (0.8 + 1.8 * inv)
	for ring_i in 2:
		var rr: float = R * (0.86 if ring_i == 0 else 0.5)
		var sgn: float = 1.0 if ring_i == 0 else -1.0
		var pts: Array = []
		for k in 5:
			var a: float = rot * sgn + float(k) * TAU / 5.0 - PI * 0.5
			pts.append(Vector2(cos(a), sin(a)) * rr)
		for k in 5:
			n.draw_line(pts[k], pts[(k + 2) % 5], Color(mc.r, mc.g, mc.b, 0.45 + 0.4 * pu), 1.6)
		n.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 40, Color(mc.r, mc.g, mc.b, 0.25 + 0.2 * inv), 1.2)
	# 刻まれた呪文の印（短い線）
	for k in 24:
		var a2: float = float(k) / 24.0 * TAU - rot * 0.5
		var v := Vector2(cos(a2), sin(a2))
		var l1: float = R * (0.97 if k % 2 == 0 else 0.99)
		var l2: float = R * (0.88 if k % 3 == 0 else 0.92)
		n.draw_line(v * l1, v * l2, Color(mc.r, mc.g, mc.b, 0.7), 1.4)
	# 迫る牙（時間が進むほど長くなる）
	var teeth := 14
	for k in teeth:
		var a3: float = float(k) / float(teeth) * TAU + 0.2
		var v2 := Vector2(cos(a3), sin(a3))
		var h: float = (6.0 + 34.0 * pow(inv, 2.0)) * (0.7 + 0.3 * sin(float(k) * 12.9898))
		var base: Vector2 = v2 * R * 0.82
		var side := Vector2(-v2.y, v2.x) * 4.0
		n.draw_colored_polygon(PackedVector2Array([base + side, base - side, base + v2 * -h * 0.0 + Vector2(0, -h * 2.0)]), Color(0.12, 0.02, 0.03, 0.85))
	# 縮む収束輪
	n.draw_arc(Vector2.ZERO, R * mk, 0.0, TAU, 48, Color(1.0, 0.92, 0.85, 0.85), 2.0)
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_boss(n: Node2D, font: Font) -> void:
	var bc := iso(boss["p"])
	if a4():
		bc.y += 128.0 if mode == "" or mode == "cave" else 45.0     # 3Dの背丈に合わせて名前を下げる
		if tp_on():
			if ppos.distance_to(boss["p"]) > 24.0 or not _los(ppos, boss["p"]):
				bc = Vector2(-6000, -6000)
			else:
				bc = v25.proj(boss["p"], 3.7) + Vector2(0, 268.0 if mode == "" or mode == "cave" else 185.0)
	for ma in maoes:
		if float(ma["r"]) > 1.72 or not a4():      # 雑魚の小さな予告は、地面の輪だけにする
			_draw_dread_circle(n, ma)
	if false:
		n.draw_set_transform(bc, 0.0, Vector2(1.0, 0.5))
		n.draw_circle(Vector2.ZERO, 5.0 * 45.25, Color(1.0, 0.2, 0.1, 0.18 + 0.12 * sin(t_total * 20.0)))
		n.draw_arc(Vector2.ZERO, 5.0 * 45.25, 0.0, TAU, 64, Color(1.0, 0.3, 0.1, 0.9), 3.0)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var btx: Texture2D = _boss_tex()
	if btx != null and (mode == "" or mode == "cave"):
		var bd2: Vector2 = ppos - boss["p"]
		var dd: int = posmod(int(round(bd2.angle() / (PI / 4.0))), 8)
		var bf := 2 if boss["tele"] > 0.0 else (int(fposmod(t_total * 3.0, 2.0)) if bd2.length() > 1.8 and bd2.length() < 16.0 else 0)
		if not hq_on:
			n.draw_texture_rect_region(btx, Rect2(bc + Vector2(-320.0, -512.0) * 0.77, Vector2(640.0, 640.0) * 0.77), Rect2(Vector2(float(bf), float(dd)) * float(btx.get_width()) / 3.0, Vector2.ONE * float(btx.get_width()) / 3.0))
		if bd2.length() < 13.0:
			return               # 近いときは、上の大きな枠に出す
		n.draw_rect(Rect2(bc + Vector2(-87.0, -273.0), Vector2(174.0, 7.0)), Color(0.05, 0.03, 0.03))
		n.draw_rect(Rect2(bc + Vector2(-87.0, -273.0), Vector2(174.0 * clampf(boss["hp"] / boss["max"], 0.0, 1.0), 7.0)), Color(0.82, 0.14, 0.1))
		var nm2: String = boss["name"]
		var nw2 := font.get_string_size(nm2, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		n.draw_string_outline(font, bc + Vector2(-nw2 * 0.5, -282.0), nm2, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.85))
		n.draw_string(font, bc + Vector2(-nw2 * 0.5, -282.0), nm2, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.8, 0.4))
		return
	if mode != "":
		# 牛王・車掌：その種類の絵を大きく描く
		var stx := _mon_tex("cow" if mode == "cow" else "wraith")
		if stx != null:
			var sd: Vector2 = ppos - boss["p"]
			var sdd: int = posmod(int(round(sd.angle() / (PI / 4.0))), 8)
			var sf := 7 if boss["tele"] > 0.0 else int(fposmod(t_total * 6.7, 6.0))
			var bs := 2.4 * 0.77
			if not hq_on:
				n.draw_texture_rect_region(stx, Rect2(bc + Vector2(-80.0, -124.8) * bs, Vector2(160.0, 160.0) * bs), _msrc(stx, sf, sdd), Color(1.0, 0.85, 0.5) if mode == "cow" else Color(0.7, 1.0, 0.9))
			n.draw_rect(Rect2(bc + Vector2(-60.0, -190.0), Vector2(120.0, 7.0)), Color(0.05, 0.03, 0.03))
			n.draw_rect(Rect2(bc + Vector2(-60.0, -190.0), Vector2(120.0 * clampf(boss["hp"] / boss["max"], 0.0, 1.0), 7.0)), Color(0.82, 0.14, 0.1))
			var nm3: String = boss["name"]
			var nw3 := font.get_string_size(nm3, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			n.draw_string(font, bc + Vector2(-nw3 * 0.5, -198.0), nm3, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.8, 0.4))
			return
	n.draw_set_transform(bc, 0.0, Vector2(1.0, 0.42))
	n.draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.5))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var col: Color = pal["en"]
	var body := Color(col.r * 0.55, col.g * 0.3, col.b * 0.3)
	n.draw_colored_polygon(PackedVector2Array([bc + Vector2(-26, 0), bc + Vector2(26, 0), bc + Vector2(20, -64), bc + Vector2(-20, -64)]), body)
	n.draw_colored_polygon(PackedVector2Array([bc + Vector2(-20, -64), bc + Vector2(-34, -90), bc + Vector2(-8, -70)]), Color(0.85, 0.8, 0.7))
	n.draw_colored_polygon(PackedVector2Array([bc + Vector2(20, -64), bc + Vector2(34, -90), bc + Vector2(8, -70)]), Color(0.85, 0.8, 0.7))
	n.draw_circle(bc + Vector2(0, -72), 15.0, body.lightened(0.15))
	n.draw_circle(bc + Vector2(-5, -74), 2.5, Color(1.0, 0.8, 0.2))
	n.draw_circle(bc + Vector2(5, -74), 2.5, Color(1.0, 0.8, 0.2))
	n.draw_circle(bc + Vector2(0, -40), 40.0 + sin(t_total * 3.0) * 3.0, Color(1.0, 0.3, 0.1, 0.10))
	var w := 90.0
	n.draw_rect(Rect2(bc + Vector2(-w * 0.5, -112), Vector2(w, 7)), Color(0, 0, 0, 0.8))
	n.draw_rect(Rect2(bc + Vector2(-w * 0.5, -112), Vector2(w * clampf(boss["hp"] / boss["max"], 0.0, 1.0), 7)), Color(0.8, 0.1, 0.1))
	var nm: String = boss["name"]
	var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	n.draw_string(font, bc + Vector2(-nw * 0.5, -118), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.8, 0.4))

class Actors extends Node2D:
	var main
	func _draw() -> void:
		main.draw_actors(self)

class Fx extends Node2D:
	var main
	func _process(_dt: float) -> void:
		queue_redraw()
	func _draw() -> void:
		main.draw_fx(self)

# ---------- HUD（ディアブロ2風：赤い体力玉、青い魔力玉、スキルベルト） ----------
# 右上の縮小マップ：輪郭・自分(赤い点)・敵(赤い点)・ボス・階段・村
class Minimap extends Control:
	var main
	func _draw() -> void:
		var sz := size
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.02, 0.02, 0.7))
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.42, 0.32, 0.18), false, 2.0)
		if main.mm_tex == null:
			return
		var k: float = float(main.gs.get("mmz", 2.4))
		var ctr := sz * 0.5
		var pp: Vector2 = main.ppos
		var org := ctr - Vector2((pp.x - pp.y) * k, (pp.x + pp.y) * k * 0.5)
		draw_set_transform_matrix(Transform2D(Vector2(k, k * 0.5), Vector2(-k, k * 0.5), org))
		draw_texture(main.mm_tex, Vector2.ZERO)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var lim := 38.0
		for i in main.e_count:
			if main.e_alive[i] == 0:
				continue
			var p: Vector2 = main.e_pos[i]
			if absf(p.x - pp.x) > lim or absf(p.y - pp.y) > lim:
				continue
			# 見えている範囲（探索済みで、12マス以内）の敵だけ映す
			if p.distance_to(pp) > 12.0 or (main.expl.size() == main.MW * main.MH and main.expl[int(floor(p.y)) * main.MW + int(floor(p.x))] == 0):
				continue
			var q := org + Vector2((p.x - p.y) * k, (p.x + p.y) * k * 0.5)
			if q.x < 2.0 or q.y < 2.0 or q.x > sz.x - 2.0 or q.y > sz.y - 2.0:
				continue
			draw_rect(Rect2(q - Vector2(1.5, 1.5), Vector2(3, 3)), Color(0.95, 0.15, 0.1))
		var mk := func(c: Vector2, col: Color, r: float) -> void:
			var q := org + Vector2((c.x - c.y) * k, (c.x + c.y) * k * 0.5)
			if q.x > 2.0 and q.y > 2.0 and q.x < sz.x - 2.0 and q.y < sz.y - 2.0:
				draw_circle(q, r, col)
		mk.call(main.village_c, Color(0.5, 0.8, 1.0), 4.0)
		var full: bool = main.map_full()
		if main.mode == "":
			for o in main.wobjs:
				var oi: int = int(o["p"].y) * main.MW + int(o["p"].x)
				if not full and main.expl[oi] == 0 and main.map_ex[oi] == 0 and not (o["kind"] == "cave" and main.maps.has("c" + main.wu.map_key())):
					continue
				if o["kind"] == "chest" and not o["open"]:
					mk.call(o["p"], Color(1.0, 0.82, 0.25), 2.8)
				elif o["kind"] == "shrine" and not o["used"]:
					mk.call(o["p"], Color(0.75, 0.55, 1.0), 2.8)
				elif o["kind"] == "cave":
					mk.call(o["p"], Color(0.35, 0.9, 0.55), 4.0)
		for a in main.allies:
			mk.call(a["p"], Color(0.8, 0.5, 1.0) if a.has("conv") else Color(0.45, 1.0, 0.75), 2.0)
		if main.stairs_on:
			mk.call(main.boss_c, Color(1.0, 0.9, 0.4), 4.5)
		elif not main.boss.is_empty() and main.boss["alive"]:
			mk.call(main.boss["p"], Color(1.0, 0.6, 0.2), 4.5)
		if main.tp_on():
			# 完全3D：いま見ている向き
			var y3: float = main.v25.t3.yaw
			var fan := PackedVector2Array([ctr])
			for q in 7:
				var fv := Vector2.from_angle(y3 - 0.55 + 1.1 * float(q) / 6.0) * 9.0
				fan.append(ctr + Vector2((fv.x - fv.y) * k, (fv.x + fv.y) * k * 0.5))
			draw_colored_polygon(fan, Color(1.0, 0.95, 0.7, 0.28))
		draw_circle(ctr, 4.5, Color(1.0, 0.1, 0.05))
		draw_arc(ctr, 4.5, 0.0, TAU, 16, Color(1, 1, 1), 1.5)
		# 縮尺のゲージ
		var g: Rect2 = main.mm_gauge()
		g.position -= get_global_rect().position
		draw_rect(Rect2(0, g.position.y - 4.0, sz.x, sz.y - g.position.y + 4.0), Color(0.02, 0.015, 0.012, 0.72))
		var gy := g.get_center().y
		draw_line(Vector2(g.position.x, gy), Vector2(g.end.x, gy), Color(0.42, 0.33, 0.2), 4.0)
		var gx: float = g.position.x + g.size.x * clampf(log(k / main.MMZ0) / log(main.MMZ1 / main.MMZ0), 0.0, 1.0)
		draw_line(Vector2(g.position.x, gy), Vector2(gx, gy), Color(1.0, 0.72, 0.3), 4.0)
		draw_circle(Vector2(gx, gy), 8.0, Color(0.08, 0.05, 0.03))
		draw_circle(Vector2(gx, gy), 6.0, Color(1.0, 0.84, 0.48))
		for q in 2:
			var bc := Vector2(17.0 if q == 0 else sz.x - 17.0, gy)
			draw_circle(bc, 9.0, Color(0.2, 0.13, 0.07))
			draw_arc(bc, 9.0, 0.0, TAU, 20, Color(0.7, 0.52, 0.28), 1.5)
			draw_line(bc - Vector2(4, 0), bc + Vector2(4, 0), Color(1.0, 0.92, 0.75), 2.0)
			if q == 1:
				draw_line(bc - Vector2(0, 4), bc + Vector2(0, 4), Color(1.0, 0.92, 0.75), 2.0)

## 天候の描画（画面全体に重ねる。ブラウザ版 drawWX）
class Weather extends Control:
	var main
	var drops: Array = []
	var spl: Array = []
	var last_cam := Vector2.ZERO
	func _bolt(a: Vector2, b: Vector2, sd: int, al: float) -> void:
		var pts := PackedVector2Array([a, b])
		var rough := absf(b.y - a.y) * 0.35
		var r := RandomNumberGenerator.new()
		r.seed = sd
		for it in 6:
			var np := PackedVector2Array()
			for i in pts.size() - 1:
				np.append(pts[i])
				np.append((pts[i] + pts[i + 1]) * 0.5 + Vector2(r.randf_range(-0.5, 0.5) * rough, r.randf_range(-0.5, 0.5) * rough * 0.4))
			np.append(pts[pts.size() - 1])
			pts = np
			rough *= 0.55
		draw_polyline(pts, Color(0.47, 0.59, 1.0, 0.22 * al), 9.0)
		draw_polyline(pts, Color(0.75, 0.82, 1.0, 0.5 * al), 4.0)
		draw_polyline(pts, Color(1, 1, 1, al), 1.6)
	func _draw() -> void:
		var vs := get_viewport_rect().size
		var a: float = main.wx_a
		var k: String = main.wx_k
		var dt := minf(0.05, get_process_delta_time())
		var cp: Vector2 = main.cam.position * 1.3 if main.cam else Vector2.ZERO
		var dc := cp - last_cam
		last_cam = cp
		if dc.length() > 400.0:
			dc = Vector2.ZERO
		var full := Rect2(Vector2(-20, -20), vs + Vector2(40, 40))
		if a > 0.01:
			if k == "rain" or k == "storm":
				var n := int(round((230.0 if k == "storm" else 150.0) * a))
				var wind := -340.0 if k == "storm" else -120.0
				while drops.size() < n:
					drops.append(Vector3(randf() * vs.x, randf() * vs.y, randf()))
				if drops.size() > n:
					drops.resize(n)
				draw_rect(full, Color(0.03, 0.055, 0.12, (0.3 if k == "storm" else 0.18) * a))
				for i in drops.size():
					var d: Vector3 = drops[i]
					d.y += (620.0 + 520.0 * d.z) * dt - dc.y * 0.5
					d.x += (wind * (0.6 + 0.5 * d.z)) * dt - dc.x * 0.5
					if d.y > vs.y + 30.0:
						d.y = -30.0 - randf() * 60.0
						d.x = randf() * (vs.x + 200.0) - 40.0
						if randf() < 0.35 and spl.size() < 40:
							spl.append(Vector3(randf() * vs.x, vs.y * 0.35 + randf() * vs.y * 0.6, 0.0))
					if d.x < -60.0:
						d.x += vs.x + 120.0
					elif d.x > vs.x + 60.0:
						d.x -= vs.x + 120.0
					drops[i] = d
					draw_line(Vector2(d.x, d.y), Vector2(d.x - wind * 0.018 * (0.6 + 0.5 * d.z), d.y - (10.0 + 16.0 * d.z)), Color(0.75, 0.84, 1.0, 0.32), 1.1)
				var si := spl.size() - 1
				while si >= 0:
					var sq: Vector3 = spl[si]
					sq.z += dt
					if sq.z > 0.35:
						spl.remove_at(si)
					else:
						spl[si] = sq
						var u := sq.z / 0.35
						draw_set_transform(Vector2(sq.x, sq.y), 0.0, Vector2(1.0, 0.38))
						draw_arc(Vector2.ZERO, 2.0 + u * 9.0, 0.0, TAU, 14, Color(0.78, 0.88, 1.0, 0.4 * (1.0 - u)), 1.0)
						draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					si -= 1
			elif k == "fog":
				draw_rect(full, Color(0.67, 0.71, 0.75, 0.2 * a))
				var t: float = main.t_total
				for i in 7:
					var fx := (fmod(float(i) * 0.173 + t * 0.012 * (1.0 + float(i % 3) * 0.4), 1.3) - 0.15) * vs.x
					var fy := vs.y * (0.28 + fmod(float(i) * 0.37, 0.6)) + sin(t * 0.3 + float(i)) * 18.0
					var fr := vs.x * (0.28 + float(i % 3) * 0.08)
					for q in 5:
						draw_circle(Vector2(fx, fy), fr * (1.0 - float(q) * 0.18), Color(0.75, 0.78, 0.82, 0.035 * a))
				for q in 6:
					draw_rect(Rect2(Vector2.ZERO, vs).grow(-float(q) * 26.0), Color(0.65, 0.69, 0.73, 0.09 * a), false, 28.0)
			else:
				var col := Color(0.92, 0.96, 1.0) if k == "blizzard" else (Color(0.88, 0.75, 0.47) if k == "sandstorm" else Color(1.0, 0.51, 0.24))
				var tint := Color(0.78, 0.86, 0.96) if k == "blizzard" else (Color(0.78, 0.63, 0.35) if k == "sandstorm" else Color(0.47, 0.12, 0.04))
				var n2 := int(round(130.0 * a))
				while drops.size() < n2:
					drops.append(Vector3(randf() * vs.x, randf() * vs.y, randf()))
				if drops.size() > n2:
					drops.resize(n2)
				draw_rect(full, Color(tint.r, tint.g, tint.b, (0.2 if k == "blizzard" else 0.26) * a))
				for i in drops.size():
					var d2: Vector3 = drops[i]
					d2.x += (520.0 + 420.0 * d2.z) * (0.8 if k == "emberstorm" else 1.0) * dt - dc.x * 0.6
					d2.y += ((160.0 if k == "blizzard" else 40.0) * (0.4 + d2.z) + sin(main.t_total * 3.0 + d2.x * 0.01) * 30.0) * dt - dc.y * 0.6
					if d2.x > vs.x + 60.0:
						d2.x = -60.0 - randf() * 80.0
						d2.y = randf() * vs.y
					if d2.y > vs.y + 20.0:
						d2.y = -20.0
					if d2.y < -20.0:
						d2.y = vs.y + 20.0
					drops[i] = d2
					draw_line(Vector2(d2.x, d2.y), Vector2(d2.x - (18.0 + 30.0 * d2.z), d2.y - (6.0 if k == "blizzard" else 1.0)), Color(col.r, col.g, col.b, (0.55 if k == "emberstorm" else 0.38) * (0.4 + 0.6 * d2.z)), 1.6 if k == "emberstorm" else 1.0 + d2.z)
					if k == "emberstorm" and d2.z > 0.8:
						draw_circle(Vector2(d2.x, d2.y), 3.0, Color(1.0, 0.6, 0.24, 0.5))
				for q in 5:
					draw_rect(Rect2(Vector2.ZERO, vs).grow(-float(q) * 26.0), Color(tint.r, tint.g, tint.b, 0.08 * a), false, 28.0)
		elif drops.size() > 0:
			drops.clear()
		if main.ev3.has("eye"):
			var yt: float = main.ev3["eye"]["t"]
			var op := minf(1.0, yt / 3.0) * minf(1.0, (12.0 - yt) / 2.0)
			draw_rect(full, Color(0.3, 0.02, 0.02, 0.14 * op))
		if main.ev3.has("crow") and not main.a4():
			var cw: Dictionary = main.ev3["crow"]
			var ct2: float = cw["t"]
			for bb in cw["b"]:
				var bx := (ct2 - float(bb[1])) / 3.2 * (vs.x + 200.0) - 100.0
				var by := vs.y * float(bb[0]) + sin(ct2 * 3.0 + float(bb[3])) * 14.0
				var fl := sin(ct2 * 16.0 + float(bb[3])) * 7.0 * float(bb[2])
				draw_polyline(PackedVector2Array([Vector2(bx - 11.0 * float(bb[2]), by - fl), Vector2(bx, by), Vector2(bx + 11.0 * float(bb[2]), by - fl)]), Color(0.03, 0.03, 0.04, 0.9), 2.4 * float(bb[2]))
			draw_rect(full, Color(0, 0, 0, 0.18 * minf(1.0, minf(ct2, 6.0 - ct2))))
		if main.ev4.has("eyes"):
			var et: float = main.ev4["eyes"]["t"]
			var ek := minf(1.0, et / 2.5) * minf(1.0, (10.0 - et) / 1.2 + 0.2)
			for q in 7:
				draw_rect(Rect2(Vector2.ZERO, vs).grow(-float(q) * 30.0), Color(0, 0, 0, 0.11 * ek), false, 32.0)
		if main.ev4.has("clock"):
			var ct: float = main.ev4["clock"]["t"]
			var ck := minf(1.0, ct / 1.2) * minf(1.0, (13.0 - ct) / 0.8)
			draw_rect(full, Color(0.24, 0.31, 0.47, 0.2 * ck))
			var cr := minf(vs.x, vs.y) * 0.2
			var cc := Vector2(vs.x * 0.5, vs.y * 0.3)
			if main.a4():
				ck = 0.0      # 最高画質では、骨の時計が立体で現れる
			var ccol := Color(0.78, 0.83, 0.94, 0.55 * ck)
			draw_arc(cc, cr, 0.0, TAU, 64, ccol, 3.0)
			draw_arc(cc, cr * 0.92, 0.0, TAU, 64, ccol, 1.0)
			var rm := ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
			var cf := ThemeDB.fallback_font
			for i in 12:
				var ca := float(i) * 0.5236 - PI / 2.0
				draw_string(cf, cc + Vector2.from_angle(ca) * cr * 0.76 + Vector2(-20, 7), rm[i], HORIZONTAL_ALIGNMENT_CENTER, 40, int(cr * 0.2), ccol)
			draw_line(cc, cc + Vector2.from_angle(fmod(ct, 12.0) / 12.0 * TAU - PI / 2.0) * cr * 0.5, ccol, 4.0)
			draw_line(cc, cc + Vector2.from_angle(ct * TAU - PI / 2.0) * cr * 0.82, ccol, 2.2)
		# 落雷の予告円と稲妻
		var xf: Transform2D = main.get_viewport().get_canvas_transform()
		for st in main.wx_strikes:
			var sc: Vector2 = xf * main.iso(st["p"])
			var u2: float = float(st["t"]) / 1.05
			var pu := 0.6 + 0.4 * sin(main.t_total * 28.0)
			draw_set_transform(sc, 0.0, Vector2(1.0, 0.5))
			draw_arc(Vector2.ZERO, 1.9 * 41.6 * (1.05 - u2 * 0.2), 0.0, TAU, 40, Color(0.75, 0.84, 1.0, (0.35 + 0.5 * u2) * pu), 2.2)
			draw_arc(Vector2.ZERO, 1.9 * 41.6 * u2, 0.0, TAU, 40, Color(0.75, 0.84, 1.0, (0.35 + 0.5 * u2) * pu), 2.2)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if not main.wx_bolt.is_empty():
			var b: Dictionary = main.wx_bolt
			var al := 1.0 - float(b["t"]) / 0.34
			var sd: int = b["seed"]
			if b["world"]:
				var e: Vector2 = xf * main.iso(b["p"])
				_bolt(Vector2(e.x + float(sd % 140) - 70.0, -20.0), e, sd, al)
			else:
				var bx := vs.x * (0.15 + 0.7 * float(sd % 1000) / 1000.0)
				_bolt(Vector2(bx, -20.0), Vector2(bx + float(sd % 100) - 50.0, vs.y * (0.35 + 0.27 * float(sd % 77) / 77.0)), sd, al)
		main.hor.overlay(self, vs)
		if main.tod_scare > 0.01:
			draw_rect(full, Color(0.5, 0.0, 0.0, minf(0.28, main.tod_scare * 0.2)))
		if main.wx_flash > 0.01:
			draw_rect(full, Color(0.84, 0.89, 1.0, minf(0.85, main.wx_flash * 0.85)))

class Hud extends Control:
	var main
	var _marble: Texture2D = null
	func _marble_tex() -> Texture2D:
		if _marble != null:
			return _marble
		var N := 192
		var n1 := FastNoiseLite.new()
		n1.seed = 7
		n1.frequency = 0.035
		n1.fractal_octaves = 4
		var n2 := FastNoiseLite.new()
		n2.seed = 19
		n2.frequency = 0.02
		n2.fractal_octaves = 3
		var n3 := FastNoiseLite.new()
		n3.seed = 3
		n3.frequency = 0.5
		var i1: Image = n1.get_seamless_image(N, N)
		var i2: Image = n2.get_seamless_image(N, N)
		var i3: Image = n3.get_seamless_image(N, N)
		var im := Image.create(N, N, false, Image.FORMAT_RGB8)
		for y in N:
			for x in N:
				var m: float = i1.get_pixel(x, y).r
				var v: float = absf(i2.get_pixel(x, y).r - 0.5)
				var vein: float = 1.0 - smoothstep(0.0, 0.035, v)
				var vein2: float = 1.0 - smoothstep(0.0, 0.012, absf(i1.get_pixel((x + 40) % N, (y + 90) % N).r - 0.5))
				var g: float = i3.get_pixel(x, y).r
				var b: float = 0.62 + (m - 0.5) * 0.7 + (g - 0.5) * 0.12
				b = b + vein * 0.30 + vein2 * 0.18
				b = clampf(b, 0.2, 1.0)
				im.set_pixel(x, y, Color(b * 0.99, b * 0.97, b * 0.94))
		_marble = ImageTexture.create_from_image(im)
		return _marble
	func _stone(r: Rect2, fill: Color, edge: Color, w: float = 2.0, plain: bool = false) -> void:
		if not plain and r.size.y >= 150.0 and r.size.x >= 150.0:
			main.skin.panel(self, r, fill, edge)
			return
		if not plain and r.size.y >= 22.0 and r.size.y <= 130.0 and r.size.x >= r.size.y * 1.3:
			main.skin.plank(self, r, fill, edge, r.has_point(main.hover_pos))
			return
		var tint := Color(clampf(fill.r * 1.7 + 0.1, 0.0, 1.0), clampf(fill.g * 1.7 + 0.1, 0.0, 1.0), clampf(fill.b * 1.7 + 0.1, 0.0, 1.0), fill.a)
		draw_texture_rect(_marble_tex(), r, true, tint)
		var sz := r.size
		var bw := minf(3.0, minf(sz.x, sz.y) * 0.18)
		# 彫り込みの陰影（左上ハイライト、右下シャドウ）
		draw_rect(Rect2(r.position, Vector2(sz.x, bw)), Color(1, 0.96, 0.86, 0.22 * fill.a))
		draw_rect(Rect2(r.position, Vector2(bw, sz.y)), Color(1, 0.96, 0.86, 0.14 * fill.a))
		draw_rect(Rect2(r.position + Vector2(0, sz.y - bw), Vector2(sz.x, bw)), Color(0, 0, 0, 0.42 * fill.a))
		draw_rect(Rect2(r.position + Vector2(sz.x - bw, 0), Vector2(bw, sz.y)), Color(0, 0, 0, 0.32 * fill.a))
		draw_rect(r.grow(-bw - 1.0), Color(0, 0, 0, 0.30 * fill.a), false, 1.0)
		draw_rect(r.grow(-w * 0.5 + 0.5), edge, false, w)
		draw_rect(r.grow(0.5), Color(0, 0, 0, 0.6 * fill.a), false, 1.0)
	## 骸の鎖のボタン：骨の爪と鎖の輪。残り時間は円で示す
	func _chain_ico(c: Vector2, r: float, font: Font, label: String) -> void:
		var cd: float = main.hill.ch_cd
		var a := 1.0 if cd <= 0.0 else 0.45
		draw_circle(c, r, Color(0.05, 0.035, 0.03, 0.94))
		draw_circle(c, r * 0.86, Color(0.20, 0.07, 0.05, 0.9 * a))
		draw_arc(c, r, 0.0, TAU, 40, Color(0.72, 0.56, 0.32), 2.0, true)
		var u := Vector2(1, -1).normalized()
		for z in 4:
			draw_set_transform(c - u * r * (0.55 - 0.26 * float(z)), u.angle(), Vector2(1.0, 0.62 if z % 2 == 0 else 0.32))
			draw_arc(Vector2.ZERO, r * 0.17, 0.0, TAU, 14, Color(0.78, 0.74, 0.66, a), maxf(1.6, r * 0.07))
		draw_set_transform(c + u * r * 0.40, u.angle(), Vector2.ONE)
		for z in [-0.75, 0.0, 0.75]:
			draw_line(Vector2.ZERO, Vector2.from_angle(z) * r * 0.40, Color(0.95, 0.86, 0.68, a), maxf(2.0, r * 0.09))
		draw_set_transform(Vector2.ZERO)
		if cd > 0.0:
			draw_arc(c, r - 3.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(cd / Hill.CH_CD, 0.0, 1.0), 40, Color(0.55, 0.75, 1.0, 0.9), maxf(2.5, r * 0.12))
		var fs := int(maxf(11.0, r * 0.40))
		draw_string_outline(font, c + Vector2(-60, r + 2.0), label, HORIZONTAL_ALIGNMENT_CENTER, 120, fs, 5, Color(0, 0, 0, 0.9))
		draw_string(font, c + Vector2(-60, r + 2.0), label, HORIZONTAL_ALIGNMENT_CENTER, 120, fs, Color(1.0, 0.90, 0.70))

	func _skico(r: Rect2, id: String, mod: Color = Color(1, 1, 1)) -> void:
		var tx: Texture2D = main.hud_tex("skico")
		if tx != null:
			draw_texture_rect_region(tx, r, main.ico_sk(id), mod)
		var gl: float = main.g5.left(id)
		if gl > 0.0:
			var gk: float = clampf(gl / float(main.g5.D[id]["cd"]), 0.0, 1.0)
			draw_rect(Rect2(r.position + Vector2(0, r.size.y * (1.0 - gk)), Vector2(r.size.x, r.size.y * gk)), Color(0, 0, 0, 0.68))
			var gf: Font = ThemeDB.fallback_font
			var gs2 := int(clampf(r.size.y * 0.42, 11.0, 30.0))
			draw_string_outline(gf, r.position + Vector2(0, r.size.y * 0.5 + float(gs2) * 0.36), str(int(ceil(gl))), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, gs2, 4, Color(0, 0, 0, 0.9))
			draw_string(gf, r.position + Vector2(0, r.size.y * 0.5 + float(gs2) * 0.36), str(int(ceil(gl))), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, gs2, Color(1, 0.95, 0.8))

	## 完全3Dの照準と、話しかける案内
	func _aim_mark(vs: Vector2, font: Font) -> void:
		var c := vs * 0.5
		if main.v25.t3.cap:
			var on: bool = main.hover_e >= 0
			var col := Color(1.0, 0.35, 0.25, 0.95) if on else Color(1.0, 0.95, 0.85, 0.65)
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				var g := 5.0 if on else 8.0
				draw_line(c + d * g, c + d * (g + 8.0), Color(0, 0, 0, 0.6), 4.0)
				draw_line(c + d * g, c + d * (g + 8.0), col, 2.0)
			draw_circle(c, 1.8, col)

	## 近くの人・物に話しかけるボタン（PC）。押しても [F] でもよい
	func _ctx_btn(font: Font) -> void:
		var cx: Dictionary = main.tch.context()
		if cx.is_empty() or main._ui_blocks():
			return
		var r: Rect2 = main.ctx_btn()
		var hv: bool = r.has_point(main.hover_pos)
		_stone(r, Color(0.30, 0.18, 0.07, 0.96) if hv else Color(0.13, 0.085, 0.05, 0.94), Color(1.0, 0.84, 0.45) if hv else Color(0.72, 0.55, 0.28), 2.0)
		draw_string_outline(font, r.position + Vector2(0, 29), "[F]  " + String(cx["t"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, 5, Color(0, 0, 0, 0.9))
		draw_string(font, r.position + Vector2(0, 29), "[F]  " + String(cx["t"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, Color(1.0, 0.92, 0.68))
	func dur_col(it: Dictionary) -> Color:
		var u := float(Items.dur(it)) / 100.0
		return Color(1.0, 0.25, 0.2) if u <= 0.2 else (Color(1.0, 0.8, 0.3) if u <= 0.5 else Color(0.62, 0.86, 0.55))
	## 減っているときだけ、枠の下に耐久力の棒を出す
	func durbar(r: Rect2, it: Dictionary) -> void:
		var d: int = Items.dur(it)
		if d < 100:
			draw_rect(Rect2(r.position.x + 3.0, r.end.y - 6.0, r.size.x - 6.0, 4.0), Color(0, 0, 0, 0.8))
			draw_rect(Rect2(r.position.x + 3.0, r.end.y - 6.0, (r.size.x - 6.0) * float(d) / 100.0, 4.0), dur_col(it))
	func _itico(r: Rect2, it: Dictionary) -> bool:
		var tx: Texture2D = main.hud_tex("gearico")
		var rg: Rect2 = main.Gear.ico(it)
		if tx == null or rg.size.x <= 0.0:
			tx = main.hud_tex("itico")
			rg = main.ico_it(it)
		if tx == null or rg.size.x <= 0.0:
			return false
		if Items.broken(it):
			draw_rect(r.grow(-1), Color(0.75, 0.02, 0.02, 0.45))
		if it.has("dur"):
			durbar(r, it)
		var sz := minf(r.size.x, r.size.y) - 4.0
		draw_texture_rect_region(tx, Rect2(r.get_center() - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), rg)
		return true
	func _orb_tex(kind: String, pos: Vector2, frac: float, txt: String, font: Font) -> void:
		var e: Texture2D = main.hud_tex(kind + "0")
		var f: Texture2D = main.hud_tex(kind + "1")
		if e == null or f == null:
			return
		var sz := Vector2(190.5, 193.0)
		draw_texture_rect(e, Rect2(pos, sz), false)
		frac = clampf(frac, 0.0, 1.0)
		var top := 0.08 + (1.0 - frac) * 0.84
		if frac > 0.0:
			draw_texture_rect_region(f, Rect2(pos + Vector2(0, sz.y * top), Vector2(sz.x, sz.y * (1.0 - top))), Rect2(0, 386.0 * top, 381, 386.0 * (1.0 - top)))
		draw_string_outline(font, pos + Vector2(0, sz.y * 0.80), txt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 14, 4, Color(0, 0, 0, 0.85))
		draw_string(font, pos + Vector2(0, sz.y * 0.80), txt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 14, Color(0.95, 0.9, 0.8))
	## 画面上部：指している／攻撃中の敵の情報（plate.gd）
	var plate = null
	func _draw_target(vs: Vector2, font: Font) -> void:
		if plate == null:
			plate = Plate.new(main)
		if not main.title_open and not main._ui_blocks() and not main.g5.busy():
			plate.draw(self, vs, font, get_process_delta_time())
	## 開いている画面の右上に、閉じるボタン
	func _close_x() -> void:
		for l in main.open_panels():
			var r: Rect2 = main.close_btn(l[1])
			var hv: bool = r.has_point(main.hover_pos)
			var c := r.get_center()
			draw_circle(c + Vector2(0, 2), 17.0, Color(0, 0, 0, 0.5))
			draw_circle(c, 16.0, Color(0.55, 0.12, 0.08) if hv else Color(0.30, 0.07, 0.05))
			draw_arc(c, 16.0, 0.0, TAU, 32, Color(1.0, 0.84, 0.45) if hv else Color(0.72, 0.54, 0.28), 2.5, true)
			for q in [Vector2(6, 6), Vector2(6, -6)]:
				draw_line(c - q, c + q, Color(0, 0, 0, 0.6), 6.0, true)
				draw_line(c - q, c + q, Color(1.0, 0.92, 0.78), 3.2, true)

	func _draw() -> void:
		var vs := get_viewport_rect().size
		var font := ThemeDB.fallback_font
		if main.coach_t >= 0.0:
			_coach(vs, font)
			return
		var tab: bool = main.tab_on()
		if main.tp_on() and not main.title_open and not main._ui_blocks():
			_aim_mark(vs, font)
		if (tab and main.ph.active()) or main.shared_ui():
			main.ph.draw(self, vs, font, get_process_delta_time())
			return
		if tab:
			main.ph.draw(self, vs, font, get_process_delta_time())
		_draw_target(vs, font)
		if tab:
			main.tch.draw(self, vs, font)
		else:
			_hud_pc(vs, font)
			main.aid.draw_pc(self, font)
			main.stat_icons().draw(self, font, Vector2(212.0, vs.y - 158.0), 32.0, 9, 12, -36.0)
			_ctx_btn(font)
		var ox := (vs.x - 1280.0) * 0.5
		var oy := vs.y - 720.0
		var x0 := ox + 660.0
		var y0 := oy + 572.0
		if main.auto_mode > 0 and main.au_note != "":
			var an: String = "%s：%s" % [main.AUTO_N[main.auto_mode], main.au_note]
			var aw := font.get_string_size(an, HORIZONTAL_ALIGNMENT_LEFT, -1, 19 if tab else 13).x
			var ax := vs.x * 0.5 - aw * 0.5
			draw_rect(Rect2(ax - 10.0, vs.y - (34.0 if tab else 138.0), aw + 20.0, 28.0 if tab else 20.0), Color(0, 0, 0, 0.55))
			draw_string(font, Vector2(ax, vs.y - (13.0 if tab else 123.0)), an, HORIZONTAL_ALIGNMENT_LEFT, -1, 19 if tab else 13, Color(1.0, 0.82, 0.55))
		if not main.title_open:
			var scb: Array = main.chs.btns()
			for sq in scb.size():
				var sr2: Rect2 = main.sc_btn(sq)
				_stone(sr2, Color(0.16, 0.08, 0.2, 0.92), Color(0.75, 0.5, 0.95), 2.0)
				draw_string(font, sr2.position + Vector2(0, sr2.size.y * 0.5 + (8.0 if tab else 5.0)), main.kt(scb[sq][0]), HORIZONTAL_ALIGNMENT_CENTER, sr2.size.x, 22 if tab else 14, Color(0.95, 0.85, 1.0))
		if not main.title_open and not (main.story != null and main.story.visible):
			main.talk.draw(self, vs, font)
		if not tab:
			_hud_menu(vs, font)
		# 精霊の品（ブラウザ版 ev3Bar）：持っている数と効果の残り秒。クリックか 5〜8 で使う
		for ek in 4:
			var kk: String = main.EVI_K[ek]
			var cnt: int = main.evi[kk]
			var left: float = main.ev3t.get(kk, 0.0)
			if cnt <= 0:          # 使い切った物の残り時間は、体力のそばのアイコンに出る
				continue
			var eb: Rect2 = main.evi_btn(ek)
			var ecol: Color = main.EVI_C[kk]
			_stone(eb, Color(0.07, 0.05, 0.04, 0.85), Color(ecol.r, ecol.g, ecol.b, 0.9 if left > 0.0 else 0.5), 1.5)
			draw_string(font, eb.position + (Vector2(10, 25) if tab else Vector2(6, 18)), "%s%s ×%d%s" % ["" if tab else "%d " % (ek + 5), String(main.EVI_N[kk]), cnt, ("  %d秒" % int(ceil(left))) if left > 0.0 else ""], HORIZONTAL_ALIGNMENT_LEFT, eb.size.x - 8.0, 19 if tab else 11, ecol)
		main.stat_icons().draw_tip(self, font, vs, get_process_delta_time())
		if tab:
			main.tch.draw_menu(self, font)
		var fq := 18 if tab else 12
		var rw := 400.0 if tab else 300.0
		var rx: float = vs.x - 14.0 - rw - (main.ph.inr if tab else 0.0)
		if main.p_slc > 0.0:
			draw_string_outline(font, Vector2(rx, 250.0 + (fq + 6.0) * 4.0 if tab else 308.0), "呪いの祝福 %d秒" % int(ceil(main.p_slc)), HORIZONTAL_ALIGNMENT_RIGHT, rw, fq, 3, Color(0, 0, 0, 0.8))
			draw_string(font, Vector2(rx, 250.0 + (fq + 6.0) * 4.0 if tab else 308.0), "呪いの祝福 %d秒" % int(ceil(main.p_slc)), HORIZONTAL_ALIGNMENT_RIGHT, rw, fq, Color(1.0, 0.42, 0.48))
		# いまの目的（物語）
		var goal: String = main.story.goal() if not main.title_open else ""
		if goal != "" and not main.inv_open and not main.char_open:
			var gy := 226.0 if tab else 216.0
			draw_string_outline(font, Vector2(rx - 200.0, gy), goal, HORIZONTAL_ALIGNMENT_RIGHT, rw + 200.0, fq + 1, 4, Color(0, 0, 0, 0.85))
			draw_string(font, Vector2(rx - 200.0, gy), goal, HORIZONTAL_ALIGNMENT_RIGHT, rw + 200.0, fq + 1, Color(1.0, 0.80, 0.42))
		# 受けている依頼の進み具合（ブラウザ版 vqTrack）
		var qst: Dictionary = main._qst()
		if qst["acc"] and not main.quest_open and not main.inv_open and not main.char_open:
			var qy := 250.0 if tab else 235.0
			for qi in 4:
				if qst["cl"][qi]:
					continue
				var qp: int = main.quest_prog(qi)
				var qn: int = main.quest_need(qi)
				var qtx := "%s%s %d/%d" % ["✔" if qp >= qn else "・", String(main.quest_title(qi)).substr(1), qp, qn]
				draw_string_outline(font, Vector2(rx, qy), qtx, HORIZONTAL_ALIGNMENT_RIGHT, rw, fq, 3, Color(0, 0, 0, 0.8))
				draw_string(font, Vector2(rx, qy), qtx, HORIZONTAL_ALIGNMENT_RIGHT, rw, fq, Color(0.5, 0.78, 0.54) if qp >= qn else Color(0.8, 0.75, 0.62))
				qy += float(fq) + 6.0
		if (main.pause_open or main.help_open) and not (main.title_open and not main.help_open):
			draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.62))
			if main.help_open:
				_help_panel(font, vs)
			else:
				var pr2 := Rect2(vs.x * 0.5 - 190.0, 135.0, 380.0, 430.0)
				_stone(pr2, Color(0.06, 0.045, 0.04, 0.98), Color(0.5, 0.38, 0.2), 3.0)
				draw_string(font, pr2.position + Vector2(0, 50), "一時停止", HORIZONTAL_ALIGNMENT_CENTER, pr2.size.x, 26, Color(0.95, 0.8, 0.5))
				var muted := AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))
				var pn := ["ゲームに戻る", "設定（画面・ゲーム・音）", "操作方法", "全画面 ／ ウィンドウ 切替", "音: " + ("OFF" if muted else "ON"), "セーブしてタイトルへ", "物語を見返す"]
				for pk in 7:
					var pb: Rect2 = main.pause_btn(pk)
					var hov: bool = pb.has_point(main.hover_pos)
					_stone(pb, Color(0.26, 0.18, 0.08) if hov else Color(0.14, 0.1, 0.07), Color(0.95, 0.78, 0.4) if hov else Color(0.5, 0.38, 0.2), 2.0)
					main.skin.skull_btn(self, pb, hov, true, true)
					draw_string(font, pb.position + Vector2(0, 27), pn[pk], HORIZONTAL_ALIGNMENT_CENTER, pb.size.x, 16, Color(0.95, 0.88, 0.7))
				if main.set_open:
					_settings_panel(font, vs)
		if not tab and not main.title_open:
			_close_x()
		var cn: String = Heroes.CLASSES[main.cls]["name"]
		if main.dbg_hud:
			draw_string(font, Vector2(x0 + 310, y0 + 24), "職業: " + cn + "  (Tab で変更)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.9, 0.85, 0.7))
		if not tab:
			draw_string_outline(font, Vector2(18, 28), "金貨 %dG" % main.gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.8))
			draw_string(font, Vector2(18, 28), "金貨 %dG" % main.gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.91, 0.75, 0.42))
		if main.dbg_hud:
			draw_string(font, Vector2(150, 28), "FPS %d   敵 %d   倒した数 %d" % [int(main.fps_avg), main._alive(), main.kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.7, 0.6))
		if main.flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, vs), Color(0.6, 0.0, 0.0, minf(0.5, main.flash * 1.4)))
		var ar: Array = Areas.area(main.floor_no)
		var albl := "%s ACT%d %s" % [Areas.DIFF_N[main.diff], ar[0], ar[1]]
		if main.mode == "cave":
			albl = "洞窟"
		elif main.mode == "cow":
			albl = "牛の牧場"
		elif main.mode == "ghost":
			albl = "幽冥の線路"
		if main.ura:
			albl = "【裏】" + albl
		if main._outdoor():
			albl += "　【%s%s】" % [main.tod_name(), "・血月" if main.tod_blood and main.tod_nf > 0.5 else ""]
		draw_string_outline(font, Vector2(rx, 200.0 if tab else 196.0), albl, HORIZONTAL_ALIGNMENT_RIGHT, rw, 19 if tab else 14, 4, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(rx, 200.0 if tab else 196.0), albl, HORIZONTAL_ALIGNMENT_RIGHT, rw, 19 if tab else 14, Color(0.64, 0.6, 0.5))
		var panel_up: bool = main.inv_open or main.quest_open or main.char_open or main.wp_open or main.pause_open or main.help_open or main.title_open
		var now := Time.get_ticks_msec()
		while main.msgs.size() > 0 and now - int(main.msgs[0][1]) > 5000:
			main.msgs.pop_front()
		for mi in main.msgs.size() if (panel_up or main.shop_open or main.acfg_open or main.merc_open) and not main.title_open else 0:      # ふだんは、チャットの「システム」に出す
			var age := float(now - int(main.msgs[mi][1])) / 1000.0
			var ma := clampf(5.0 - age, 0.0, 1.0)
			var my := vs.y - 172.0 - float(main.msgs.size() - 1 - mi) * (30.0 if tab else 25.0)
			draw_string_outline(font, Vector2(vs.x * 0.5 - 330, my), String(main.msgs[mi][0]), HORIZONTAL_ALIGNMENT_CENTER, 660, 22 if tab else 18, 5, Color(0, 0, 0, 0.75 * ma))
			draw_string(font, Vector2(vs.x * 0.5 - 330, my), String(main.msgs[mi][0]), HORIZONTAL_ALIGNMENT_CENTER, 660, 22 if tab else 18, Color(0.91, 0.86, 0.77, ma) if mi < main.msgs.size() - 1 else Color(1.0, 0.9, 0.5, ma))
		if main.dbg_hud:
			draw_string(font, Vector2(14, 200), "左クリック=移動/攻撃  右クリック=技  E=技2  1〜4/Q/W=ポーション  T=ポータル  G=切符  I=持ち物  ［ ］=階層移動", HORIZONTAL_ALIGNMENT_LEFT, vs.x - 280.0, 13, Color(0.7, 0.65, 0.55))
		if main.title_open:
			_title(font, vs)
			if main.help_open:
				_help_panel(font, vs)
	## PC版の左上のメニューと、開いている画面
	func _hud_menu(vs: Vector2, font: Font) -> void:
		if main.minimap != null and main.minimap.visible:
			main.skin.rim(self, main.minimap.get_global_rect().grow(4.0), 16.0)
		var hbn: Rect2 = main.ham_btn()
		var hov_h: bool = hbn.has_point(main.hover_pos)
		_stone(hbn, Color(0.2, 0.14, 0.07, 0.95) if (main.menu_open or hov_h) else Color(0.12, 0.09, 0.07, 0.95), Color(0.95, 0.78, 0.4) if main.menu_open else Color(0.5, 0.38, 0.2), 2.0)
		for hl in 3:
			draw_rect(Rect2(hbn.position + Vector2(11, 9 + hl * 7), Vector2(24, 3)), Color(0.95, 0.85, 0.6))
		if (main.stat_pts > 0 or main.skill_pts > 0):
			draw_circle(hbn.position + Vector2(40, 6), 5.0, Color(1.0, 0.85, 0.2))
		if main.menu_open:
			var mp: Rect2 = main.menu_panel()
			_stone(mp, Color(0.06, 0.045, 0.04, 0.97), Color(0.5, 0.38, 0.2), 2.0)
		var mo := Vector2(8, 20)
		var cb: Rect2 = main.cloud_button()
		var on: bool = main.cloud != null and main.cloud.logged_in()
		_stone(cb, Color(0.12, 0.09, 0.07, 0.95), Color(0.3, 0.55, 0.8) if on else Color(0.42, 0.32, 0.18), 2.0)
		draw_string(font, cb.position + mo, "クラウド・みんなで", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.9, 1.0) if on else Color(0.95, 0.88, 0.7))
		var ub: Rect2 = main.ura_btn()
		_stone(ub, Color(0.3, 0.06, 0.18, 0.95), Color(0.75, 0.3, 0.5), 2.0)
		draw_string(font, ub.position + mo, "裏技 (U)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.85, 0.92))
		var ib: Rect2 = main.inv_button()
		_stone(ib, Color(0.12, 0.09, 0.07, 0.95), Color(0.42, 0.32, 0.18), 2.0)
		draw_string(font, ib.position + mo, "持ち物 (I)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.88, 0.7))
		var chb: Rect2 = main.char_button()
		var pts_left: bool = main.stat_pts > 0 or main.skill_pts > 0
		_stone(chb, Color(0.12, 0.09, 0.07, 0.95), Color(1.0, 0.85, 0.35) if pts_left else Color(0.42, 0.32, 0.18), 2.0)
		draw_string(font, chb.position + mo, ("能力・技 (C)") if not pts_left else "能力・技 ＋", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.9, 0.5) if pts_left else Color(0.95, 0.88, 0.7))
		var mb: Rect2 = main.merc_btn()
		_stone(mb, Color(0.12, 0.09, 0.07, 0.95), Color(0.5, 0.85, 0.6) if main.merc_on.size() > 0 else Color(0.42, 0.32, 0.18), 2.0)
		draw_string(font, mb.position + mo, ("傭兵 %d/%d (M)") % [main.merc_on.size(), main.MERC_MAX], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.88, 0.7))
		var ab: Rect2 = main.auto_btn()
		_stone(ab, Color(0.12, 0.09, 0.07, 0.95), Color(1.0, 0.6, 0.25) if main.auto_mode > 0 else Color(0.42, 0.32, 0.18), 2.0)
		draw_string(font, ab.position + mo, "オート: " + String(main.AUTO_N[main.auto_mode]) + (" (R)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.8, 0.5) if main.auto_mode > 0 else Color(0.95, 0.88, 0.7))
		var acb: Rect2 = main.acfg_btn()
		_stone(acb, Color(0.12, 0.09, 0.07, 0.95), Color(0.42, 0.32, 0.18), 2.0)
		draw_string(font, acb.position + mo, "ペット・自動設定 (O)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.88, 0.7))
		var hbb: Rect2 = main.hub_btn()
		_stone(hbb, Color(0.12, 0.09, 0.07, 0.95), Color(0.6, 0.48, 0.25), 2.0)
		draw_string(font, hbb.position + mo, "取引所・記録など (K)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.88, 0.6))
		if main.acfg_open:
			_ac_panel(font, vs)
		if main.inv_open:
			_inventory(font)
		if main.quest_open:
			_quest(font)
		if main.char_open:
			_char(font)
		if main.shop_open:
			_shop(font)
		if main.wp_open:
			_wp(font)

	## PC版の下のパネル：体力玉・魔力玉・技・ポーション
	func _hud_pc(vs: Vector2, font: Font) -> void:
		# ブラウザ版のHUD（石のパネル・体力玉・魔力玉）をそのまま使う
		var ox := (vs.x - 1280.0) * 0.5
		var oy := vs.y - 720.0
		var tp: Texture2D = main.hud_tex("panel")
		if tp != null:
			if ox > 0.5:
				draw_texture_rect_region(tp, Rect2(0, oy + 600.0, ox + 2.0, 120.0), Rect2(0, 0, 60, 240))
				draw_texture_rect_region(tp, Rect2(vs.x - ox - 2.0, oy + 600.0, ox + 2.0, 120.0), Rect2(2500, 0, 60, 240))
			draw_texture_rect(tp, Rect2(ox, oy + 600.0, 1280.0, 120.0), false)
		_orb_tex("hp", Vector2(16.5, oy + 527.0), main.php / main.pmaxhp, "%d / %d" % [int(ceil(main.php)), int(main.pmaxhp)], font)
		_orb_tex("mp", Vector2(vs.x - 207.0, oy + 527.0), main.pmp / main.pmaxmp, "%d / %d" % [int(ceil(main.pmp)), int(main.pmaxmp)], font)
		var slots := [Rect2(ox + 245.7, oy + 620.1, 69.8, 69.8), Rect2(ox + 965.0, oy + 620.1, 69.8, 69.8), Rect2(ox + 327.2, oy + 627.1, 46.6, 46.6)]
		var labels := ["左クリック", "右クリック", "E"]
		var lcol := [Color(0.62, 0.77, 0.91), Color(0.9, 0.5, 0.35), Color(0.85, 0.8, 0.6)]
		for i in 3:
			var sr: Rect2 = slots[i]
			var sk: Dictionary = main.skills[i]
			var col: Color = sk["col"]
			_skico(sr.grow(-3.0), String(sk["id"]))
			draw_rect(sr, lcol[i], false, 2.0)
			draw_string_outline(font, Vector2(sr.position.x - 20.0, sr.position.y - 5.0), labels[i], HORIZONTAL_ALIGNMENT_CENTER, sr.size.x + 40.0, 11, 3, Color(0, 0, 0, 0.8))
			draw_string(font, Vector2(sr.position.x - 20.0, sr.position.y - 5.0), labels[i], HORIZONTAL_ALIGNMENT_CENTER, sr.size.x + 40.0, 11, lcol[i])
			if main.pmp < float(sk["mp"]):
				draw_rect(sr.grow(-3.0), Color(0.1, 0.1, 0.45, 0.45))
			var cdv: float = main.cds[i]
			if cdv > 0.0:
				var k: float = clampf(cdv / sk["cd"], 0.0, 1.0)
				draw_rect(Rect2(sr.position.x, sr.position.y + sr.size.y * (1.0 - k), sr.size.x, sr.size.y * k), Color(0, 0, 0, 0.6))
		if main.hill.has_chain():
			_chain_ico(Vector2(ox + 1000.0, oy + 575.0), 22.0, font, "F")
		for bi in 4:
			var br := Rect2(ox + 743.8 + float(bi) * 53.5, oy + 625.9, 48.9, 48.9)
			var bt: String = main.POT_T[bi]
			var bn: int = main.pots[bt]
			var ptx: Texture2D = main.hud_tex("pot%d" % bi)
			if bn > 0 and ptx != null:
				draw_texture_rect(ptx, br, false)
			var pcd: float = main.pot_cd[bt]
			if pcd > 0.0:
				var pf: float = pcd / (4.0 if bi < 2 else 6.0)
				draw_rect(Rect2(br.position.x, br.position.y + br.size.y * (1.0 - pf), br.size.x, br.size.y * pf), Color(0, 0, 0, 0.62))
			draw_string(font, br.position + Vector2(4, 13), str(bi + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.7, 0.42))
			draw_string(font, br.position + Vector2(0, br.size.y - 4.0), str(bn), HORIZONTAL_ALIGNMENT_RIGHT, br.size.x - 4.0, 12, Color(1, 1, 1) if bn > 0 else Color(0.5, 0.5, 0.5))
		var hids: Array = main.sk_cast_ids()
		for wi in mini(7, hids.size()):
			var wid: String = hids[wi]
			var wr := Rect2(ox + 327.2 + float(wi + 1) * 51.2, oy + 627.1, 46.6, 46.6)
			var wl: int = main.sk_level(wid)
			var wc: Color = main.sk_color(wid)
			_skico(wr.grow(-2.0), wid, Color(1, 1, 1) if wl > 0 else Color(0.28, 0.28, 0.3, 0.8))
			if wl > 0 and wid == main.sk_right:
				draw_rect(wr, Color(0.9, 0.5, 0.35), false, 2.0)
			if wl <= 0:
				draw_string(font, Vector2(wr.position.x - 4.0, wr.end.y - 4.0), "Lv%d" % int(main.SkData.SK[wid]["req"]), HORIZONTAL_ALIGNMENT_CENTER, wr.size.x + 8.0, 10, Color(0.62, 0.58, 0.5))
			draw_string_outline(font, wr.position + Vector2(3, 11), "F%d" % (wi + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(0, 0, 0, 0.9))
			draw_string(font, wr.position + Vector2(3, 11), "F%d" % (wi + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.8, 0.5))
		var xn: float = main.xp_need(main.plvl)
		draw_rect(Rect2(ox + 245.7, oy + 700.2, 789.0, 9.3), Color(0.03, 0.02, 0.02))
		draw_rect(Rect2(ox + 245.7, oy + 700.2, 789.0 * clampf(main.pxp / maxf(xn, 1.0), 0.0, 1.0), 9.3), Color(0.82, 0.65, 0.3))
		draw_rect(Rect2(ox + 245.7, oy + 700.2, 789.0, 9.3), Color(0.25, 0.2, 0.12), false, 1.0)
		draw_string(font, Vector2(ox + 245.7, oy + 697.0), "Lv %d   %d / %d" % [main.plvl, int(main.pxp), int(xn)], HORIZONTAL_ALIGNMENT_CENTER, 789.0, 12, Color(0.92, 0.86, 0.7))

	func _settings_panel(font: Font, vs: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.5))
		var pr: Rect2 = main.set_panel()
		_stone(pr, Color(0.06, 0.045, 0.04, 0.99), Color(0.5, 0.38, 0.2), 3.0)
		draw_string(font, pr.position + Vector2(0, 44), "設定", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 26, Color(0.95, 0.8, 0.5))
		for i in main.SET_TABS.size():
			var tr: Rect2 = main.set_tab_rect(i)
			var on: bool = i == main.set_tab
			_stone(tr, Color(0.3, 0.2, 0.08) if on else Color(0.12, 0.09, 0.06), Color(0.95, 0.78, 0.4) if (on or tr.has_point(main.hover_pos)) else Color(0.5, 0.38, 0.2), 2.0)
			draw_string(font, tr.position + Vector2(0, 24), main.SET_TABS[i], HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, 16, Color(0.95, 0.88, 0.7))
		var rows: Array = main.set_rows()
		for i in rows.size():
			var r: Array = rows[i]
			var y: float = main.set_row_y(i)
			draw_string(font, Vector2(pr.position.x + 40.0, y + 24.0), String(r[1]), HORIZONTAL_ALIGNMENT_LEFT, 340.0, 16, Color(0.9, 0.84, 0.68))
			var vt: String = main.set_val_text(r)
			if String(r[2]) == "t":
				var br := Rect2(pr.position.x + 400.0, y, 240.0, 30.0)
				var onn: bool = vt == "ON"
				_stone(br, Color(0.14, 0.26, 0.1) if onn else Color(0.2, 0.08, 0.07), Color(0.95, 0.78, 0.4) if br.has_point(main.hover_pos) else Color(0.5, 0.38, 0.2), 2.0)
				main.skin.candle(self, Vector2(br.position.x + 34.0, br.get_center().y - 2.0), 30.0, onn)
				draw_string(font, br.position + Vector2(0, 24), vt, HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 16, Color(0.7, 1.0, 0.6) if onn else Color(1.0, 0.62, 0.55))
			else:
				for bi in 2:
					var br2: Rect2 = main.set_minus(i) if bi == 0 else main.set_plus(i)
					_stone(br2, Color(0.26, 0.18, 0.08) if br2.has_point(main.hover_pos) else Color(0.14, 0.1, 0.07), Color(0.5, 0.38, 0.2), 2.0)
					draw_string(font, br2.position + Vector2(0, 25), "−" if bi == 0 else "＋", HORIZONTAL_ALIGNMENT_CENTER, br2.size.x, 18, Color(0.95, 0.88, 0.7))
				draw_string(font, Vector2(pr.position.x + 440.0, y + 24.0), vt, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 16, Color(1.0, 0.9, 0.6))
		var bk: Rect2 = main.set_back()
		_stone(bk, Color(0.26, 0.18, 0.08) if bk.has_point(main.hover_pos) else Color(0.14, 0.1, 0.07), Color(0.5, 0.38, 0.2), 2.0)
		main.skin.skull_btn(self, bk, bk.has_point(main.hover_pos), true, true)
		draw_string(font, bk.position + Vector2(0, 27), "戻る（Esc）", HORIZONTAL_ALIGNMENT_CENTER, bk.size.x, 16, Color(0.95, 0.88, 0.7))

	## 能力と技の画面（C / S キー）：ブラウザ版と同じく、レベルアップで得たポイントを自分で振る
	func _char(font: Font) -> void:
		var pr: Rect2 = main.char_panel()
		_stone(pr, Color(0.06, 0.045, 0.04, 0.97), Color(0.5, 0.38, 0.2), 3.0)
		var o := pr.position
		# 左：職業・経験値・能力点
		draw_string(font, o + Vector2(46, 30), "能力", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.95, 0.8, 0.5))
		draw_line(o + Vector2(14, 40), o + Vector2(288, 40), Color(0.3, 0.24, 0.14), 1.0)
		var hb := Rect2(o + Vector2(16, 48), Vector2(272, 36))
		draw_rect(hb, Color(0.1, 0.08, 0.06))
		draw_rect(hb, Color(0.3, 0.24, 0.14), false, 1.0)
		draw_string(font, hb.position + Vector2(8, 15), String(Heroes.CLASSES[main.cls]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.97, 0.9, 0.72))
		draw_string(font, hb.position + Vector2(70, 15), "Lv %d" % main.plvl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.7, 0.4))
		var xn: float = main.xp_need(main.plvl)
		draw_rect(Rect2(hb.position + Vector2(8, 22), Vector2(150, 5)), Color(0.04, 0.03, 0.03))
		draw_rect(Rect2(hb.position + Vector2(8, 22), Vector2(150.0 * clampf(main.pxp / maxf(xn, 1.0), 0.0, 1.0), 5)), Color(0.82, 0.65, 0.3))
		var pt := Rect2(hb.position + Vector2(176, 3), Vector2(90, 30))
		draw_rect(pt, Color(0.2, 0.15, 0.06) if main.stat_pts > 0 else Color(0.08, 0.065, 0.05))
		draw_rect(pt, Color(1.0, 0.85, 0.35) if main.stat_pts > 0 else Color(0.3, 0.24, 0.14), false, 1.2)
		draw_string(font, pt.position + Vector2(0, 12), "能力点", HORIZONTAL_ALIGNMENT_CENTER, pt.size.x, 10, Color(0.65, 0.58, 0.46))
		draw_string(font, pt.position + Vector2(0, 27), str(main.stat_pts), HORIZONTAL_ALIGNMENT_CENTER, pt.size.x, 16, Color(1.0, 0.9, 0.4) if main.stat_pts > 0 else Color(0.7, 0.65, 0.55))
		# 4 つの能力カード（色付きの縁）
		var names := ["筋力", "敏捷", "体力", "知力"]
		var vals := [main.p_str, main.p_dex, main.p_vit, main.p_ene]
		var ccol := [Color(1.0, 0.6, 0.25), Color(0.5, 0.9, 0.55), Color(1.0, 0.45, 0.42), Color(0.5, 0.7, 1.0)]
		var cdesc := ["ダメージ・装備条件", "命中率・防御力", "生命力", "マナ・魔法ダメージ"]
		for i in 4:
			var cr: Rect2 = main.char_stat_card(i)
			draw_rect(cr, Color(0.095, 0.075, 0.058))
			draw_rect(cr, Color(0.28, 0.22, 0.13), false, 1.0)
			draw_rect(Rect2(cr.position, Vector2(3, cr.size.y)), ccol[i])
			draw_string(font, cr.position + Vector2(10, 19), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.9, 0.84, 0.7))
			draw_string(font, cr.position + Vector2(10, 46), str(vals[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ccol[i])
			draw_string(font, cr.position + Vector2(64, 46), cdesc[i], HORIZONTAL_ALIGNMENT_LEFT, 66, 9, Color(0.58, 0.52, 0.42))
			var b: Rect2 = main.char_stat_btn(i)
			var on: bool = main.stat_pts > 0
			_stone(b, Color(0.3, 0.22, 0.1) if on else Color(0.12, 0.1, 0.08), Color(0.9, 0.75, 0.4) if on else Color(0.3, 0.26, 0.2), 1.5)
			draw_string(font, b.position + Vector2(5, 17), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.9, 0.5) if on else Color(0.4, 0.36, 0.3))
		# 生命力・マナのバー
		for bi in 2:
			var by := o.y + 244.0 + float(bi) * 32.0
			var cur: float = main.php if bi == 0 else main.pmp
			var mx: float = main.pmaxhp if bi == 0 else main.pmaxmp
			draw_string(font, Vector2(o.x + 16, by), "生命力" if bi == 0 else "マナ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.8, 0.68))
			draw_string(font, Vector2(o.x + 16, by), "%d / %d" % [int(ceil(cur)), int(mx)], HORIZONTAL_ALIGNMENT_RIGHT, 272, 12, Color(0.95, 0.9, 0.8))
			draw_rect(Rect2(o.x + 16, by + 4, 272, 8), Color(0.04, 0.03, 0.03))
			draw_rect(Rect2(o.x + 16, by + 4, 272.0 * clampf(cur / maxf(mx, 1.0), 0.0, 1.0), 8), Color(0.85, 0.2, 0.18) if bi == 0 else Color(0.2, 0.4, 0.9))
			draw_rect(Rect2(o.x + 16, by + 4, 272, 8), Color(0.3, 0.24, 0.14), false, 1.0)
		var ps: Dictionary = main.pst
		var rs: Array = ps.get("res", [0, 0, 0])
		var info := [
			["ダメージ", "%d–%d" % [int(ps["dMin"]), int(ps["dMax"])]], ["ダメージ強化", "+%d%%" % int(ps["ed"])],
			["命中率", "%d" % int(ps["ar"])], ["会心率", "%d%%" % int(ps["crit"])],
			["防御力", "%d" % int(ps.get("def", 0))], ["ブロック率", "%d%%" % int(ps.get("block", 0))],
			["火耐性", "%d%%" % int(rs[0])], ["冷耐性", "%d%%" % int(rs[1])],
			["雷耐性", "%d%%" % int(rs[2])], ["金貨", "%dG" % main.gold]
		]
		draw_string(font, o + Vector2(16, 328), "戦闘能力", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.78, 0.5))
		for i in info.size():
			var ir := Rect2(o.x + 16.0 + float(i % 2) * 138.0, o.y + 336.0 + float(i / 2) * 27.0, 134.0, 24.0)
			draw_rect(ir, Color(0.085, 0.068, 0.055))
			draw_rect(ir, Color(0.22, 0.18, 0.11), false, 1.0)
			draw_string(font, ir.position + Vector2(6, 16), String(info[i][0]), HORIZONTAL_ALIGNMENT_LEFT, 70, 11, Color(0.68, 0.62, 0.5))
			draw_string(font, ir.position + Vector2(0, 16), String(info[i][1]), HORIZONTAL_ALIGNMENT_RIGHT, 128, 12, Color(0.97, 0.92, 0.8))
		draw_line(o + Vector2(294, 14), o + Vector2(294, pr.size.y - 14), Color(0.3, 0.24, 0.14), 1.0)
		draw_string(font, o + Vector2(300, 34), "技", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.95, 0.8, 0.5))
		draw_string(font, o + Vector2(340, 34), main.tw("残り %d    アイコンをクリック=右クリックの技にする　＋=レベルを上げる", "残り %d    技をタップすると、下にボタンが出ます") % main.skill_pts, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.9, 0.4) if main.skill_pts > 0 else Color(0.6, 0.55, 0.45))
		var ids: Array = main.sk_ids()
		var tipid := ""
		main._sk_layout()
		var cw: float = main.sk_col_w()
		var ph: float = main.sk_pitch()
		for gi in main.sk_lay.size():
			var gx: float = o.x + 302.0 + float(gi) * cw
			draw_string(font, Vector2(gx, o.y + 70.0), String(main.sk_lay[gi]["n"]), HORIZONTAL_ALIGNMENT_CENTER, cw - 4.0, 12, Color(0.9, 0.78, 0.5))
			draw_line(Vector2(gx + 6.0, o.y + 74.0), Vector2(gx + cw - 10.0, o.y + 74.0), Color(0.35, 0.28, 0.16), 1.0)
			if gi > 0:
				draw_line(Vector2(gx - 2.0, o.y + 58.0), Vector2(gx - 2.0, pr.end.y - 52.0), Color(0.2, 0.16, 0.1), 1.0)
		for i in ids.size():
			var id: String = ids[i]
			var r: Rect2 = main.char_sk_row(i)
			var ic: Rect2 = main.char_sk_icon(i)
			var S: Dictionary = main.SkData.SK[id]
			var l: int = main.sk_level(id)
			var open: bool = main.plvl >= int(S["req"])
			var c: Color = main.sk_color(id)
			var hv: bool = r.has_point(main.hover_pos)
			# 同じ列の次のスキルへつなぐ線
			var cp: Array = main.sk_pos[id]
			var nxt = null
			for k2 in ids.size():
				var cp2: Array = main.sk_pos[ids[k2]]
				if cp2[0] == cp[0] and cp2[1] == int(cp[1]) + 1:
					nxt = k2
			if nxt != null:
				var ic2: Rect2 = main.char_sk_icon(nxt)
				draw_line(Vector2(ic.get_center().x, ic.end.y), Vector2(ic.get_center().x, ic2.position.y), Color(c.r, c.g, c.b, 0.7) if l > 0 else Color(0.28, 0.23, 0.15), 2.0)
			draw_rect(ic.grow(2.0), Color(0.04, 0.03, 0.025))
			if l > 0:
				draw_rect(ic.grow(5.0), Color(c.r, c.g, c.b, 0.13 + (0.1 if hv else 0.0)))
			_skico(ic, id, Color(1, 1, 1) if (l > 0 or open) else Color(0.35, 0.35, 0.38))
			var bc := Color(0.9, 0.5, 0.35) if id == main.sk_right else (Color(c.r, c.g, c.b, 0.9) if l > 0 else (Color(0.55, 0.44, 0.24) if hv else Color(0.3, 0.25, 0.17)))
			draw_rect(ic.grow(2.0), bc, false, 2.0 if id == main.sk_right else 1.5)
			if not open:
				draw_rect(ic, Color(0, 0, 0, 0.5))
			draw_string(font, Vector2(r.position.x, ic.end.y + 12.0), String(S["n"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 9, Color(0.95, 0.9, 0.8) if open else Color(0.45, 0.42, 0.38))
			var lt := ("Lv%d" % l) if open else ("要Lv%d" % int(S["req"]))
			draw_rect(Rect2(ic.position + Vector2(0, ic.size.y - 11.0), Vector2(ic.size.x, 11.0)), Color(0, 0, 0, 0.7))
			draw_string(font, Vector2(ic.position.x, ic.end.y - 2.0), lt, HORIZONTAL_ALIGNMENT_CENTER, ic.size.x, 9, Color(1.0, 0.92, 0.5) if l > 0 else Color(0.7, 0.62, 0.5))
			var can: bool = open and main.skill_pts > 0 and l < 20
			var pb: Rect2 = main.char_sk_plus(i)
			draw_rect(pb, Color(0.35, 0.25, 0.08) if can else Color(0.1, 0.09, 0.07))
			draw_rect(pb, Color(1.0, 0.85, 0.4) if can else Color(0.3, 0.26, 0.2), false, 1.0)
			draw_string(font, pb.position + Vector2(3, 13), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.9, 0.5) if can else Color(0.38, 0.34, 0.3))
			if hv:
				tipid = id
		if tipid != "":
			var S2: Dictionary = main.SkData.SK[tipid]
			var tl: int = maxi(1, main.sk_level(tipid))
			draw_rect(Rect2(o.x + 300, pr.end.y - 44.0, 540, 36), Color(0.02, 0.02, 0.02, 0.95))
			draw_string(font, Vector2(o.x + 308, pr.end.y - 28.0), "%s   マナ %.1f" % [String(S2["n"]), main.sk_mana(tipid, tl)], HORIZONTAL_ALIGNMENT_LEFT, 530, 13, Color(1.0, 0.85, 0.5))
			draw_string(font, Vector2(o.x + 308, pr.end.y - 13.0), "Lv1: " + String(S2["d"]), HORIZONTAL_ALIGNMENT_LEFT, 530, 12, Color(0.8, 0.8, 0.85))

	## 商人の店：品物10個（買値は売値の4倍）とポーション。持ち物を右クリックで売る
	func _shop(font: Font) -> void:
		var pr: Rect2 = main.shop_panel()
		_stone(pr, Color(0.06, 0.045, 0.04, 0.97), Color(0.5, 0.38, 0.2), 3.0)
		draw_string(font, pr.position + Vector2(36, 25), "行商人ハルド", HORIZONTAL_ALIGNMENT_LEFT, 92, 14, Color(0.95, 0.8, 0.5))
		var sb: Rect2 = main.sell_button()
		_stone(sb, Color(0.35, 0.12, 0.08) if main.sell_mode else Color(0.12, 0.1, 0.08), Color(1.0, 0.6, 0.4) if main.sell_mode else Color(0.4, 0.32, 0.2), 1.5)
		draw_string(font, sb.position + Vector2(0, 17), "売却中" if main.sell_mode else "売却モード", HORIZONTAL_ALIGNMENT_CENTER, sb.size.x, 12, Color(1.0, 0.85, 0.7))
		var tip = null
		var lst: Array = main.shop_list()
		var bbb: Rect2 = main.bb_button()
		_stone(bbb, Color(0.12, 0.16, 0.22) if main.shop_bb else Color(0.12, 0.1, 0.08), Color(0.5, 0.75, 1.0) if main.shop_bb else Color(0.4, 0.32, 0.2), 1.5)
		draw_string(font, bbb.position + Vector2(0, 16), ("← 品物に戻る" if main.shop_bb else "買い戻し（%d）" % main.sold.size()), HORIZONTAL_ALIGNMENT_CENTER, bbb.size.x, 12, Color(0.85, 0.92, 1.0))
		if main.shop_bb and lst.is_empty():
			draw_string(font, pr.position + Vector2(10, 60), "売った品はここに48時間残る", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 0.56, 0.5))
		for i in lst.size():
			var it = lst[i]
			var r: Rect2 = main.shop_row(i)
			draw_rect(r, Color(0.1, 0.08, 0.06))
			if it == null:
				draw_string(font, r.position + Vector2(6, 17), "（売り切れ）", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.4, 0.37, 0.32))
				continue
			var price: int = main.shop_price(i)
			var ic: Color = Items.color_of(it)
			draw_rect(r, Color(ic.r * 0.12 + 0.05, ic.g * 0.12 + 0.04, ic.b * 0.12 + 0.035, 1.0))
			draw_rect(r, Color(ic.r, ic.g, ic.b, 0.55 if r.has_point(main.hover_pos) else 0.28), false, 1.0)
			draw_rect(Rect2(r.position, Vector2(3, r.size.y)), ic)
			var has_ic := _itico(Rect2(r.position + Vector2(3, 0), Vector2(r.size.y, r.size.y)), it)
			draw_string(font, r.position + Vector2((r.size.y + 8.0) if has_ic else 8.0, 17), String(it["name"]), HORIZONTAL_ALIGNMENT_LEFT, 118 if has_ic else 140, 12, ic if main.gold >= price else ic.darkened(0.5))
			draw_string(font, r.position + Vector2(0, 17), "%dG" % price, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6.0, 12, Color(1.0, 0.89, 0.43) if main.gold >= price else Color(0.6, 0.3, 0.25))
			if r.has_point(main.hover_pos):
				tip = it
		for i in 4:
			var b: Rect2 = main.shop_pot(i)
			draw_rect(b, Color(0.1, 0.08, 0.06))
			draw_rect(b, Color(0.35, 0.28, 0.16), false, 1.0)
			var ptx: Texture2D = main.hud_tex("pot%d" % i)
			if ptx != null:
				draw_texture_rect(ptx, Rect2(b.position + Vector2(9, 0), Vector2(32, 32)), false)
			draw_string(font, b.position + Vector2(0, 46), "%dG" % main.pot_price(main.POT_T[i]), HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 11, Color(1.0, 0.89, 0.43))
		draw_string(font, Vector2(pr.position.x + 8, pr.end.y - 68.0), main.tw("右クリック／売却モードで持ち物を売る", "持ち物をタップして「売る」"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.7, 0.65, 0.55))
		if tip != null:
			_tip(font, tip)

	## ワープポイント：登録した場所へ移動する
	func _wp(font: Font) -> void:
		var pr: Rect2 = main.wp_panel()
		_stone(pr, Color(0.05, 0.06, 0.09, 0.97), Color(0.35, 0.55, 0.8), 3.0)
		draw_string(font, pr.position + Vector2(52, 34), "ワープポイント ― 行き先を選ぶ", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.6, 0.85, 1.0))
		for f in range(1, Areas.FLOORS + 1):
			var r: Rect2 = main.wp_row(f)
			var ar: Array = Areas.area(f)
			var on: bool = main.wps.has(f)
			_stone(r, Color(0.1, 0.13, 0.18) if on else Color(0.06, 0.06, 0.07), Color(1.0, 0.85, 0.4) if f == main.floor_no else (Color(0.35, 0.55, 0.8) if on else Color(0.2, 0.2, 0.22)), 1.5)
			draw_string(font, r.position + Vector2(10, 24), "ACT%d  %s" % [ar[0], ar[1]] if on else "ACT%d  ？？？" % ar[0], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16.0, 14, Color(0.9, 0.95, 1.0) if on else Color(0.4, 0.4, 0.42))

	func _quest(font: Font) -> void:
		var pr: Rect2 = main.quest_panel()
		_stone(pr, Color(0.06, 0.045, 0.04, 0.97), Color(0.5, 0.38, 0.2), 3.0)
		var st: Dictionary = main._qst()
		draw_string(font, pr.position + Vector2(54, 36), "村長エルダ ― 依頼（階層 %d）" % main.floor_no, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.95, 0.8, 0.5))
		var sub: String = "「%s」" % main.story.elder()
		draw_string(font, pr.position + Vector2(54, 62), sub, HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 100.0, 14, Color(0.75, 0.7, 0.6))
		for i in 4:
			var y := pr.position.y + 84.0 + float(i) * 62.0
			var need: int = main.quest_need(i)
			var prog: int = main.quest_prog(i)
			var done: bool = prog >= need
			var cl: bool = st["cl"][i]
			var col := Color(0.6, 0.6, 0.6) if cl else (Color(0.5, 1.0, 0.5) if done else Color(0.95, 0.9, 0.75))
			draw_rect(Rect2(pr.position.x + 18, y, pr.size.x - 36, 54), Color(0.12, 0.09, 0.07))
			draw_string(font, Vector2(pr.position.x + 28, y + 22), main.quest_title(i) + "  " + main.quest_text(i), HORIZONTAL_ALIGNMENT_LEFT, 420, 15, col)
			draw_string(font, Vector2(pr.position.x + 28, y + 43), "報酬: " + main.quest_reward_text(i), HORIZONTAL_ALIGNMENT_LEFT, 440, 12, Color(0.7, 0.75, 1.0))
			var tx := "受取済" if cl else ("%d/%d  達成！" % [prog, need] if done else ("%d/%d" % [prog, need] if st["acc"] else "未受注"))
			draw_string(font, Vector2(pr.end.x - 150, y + 32), tx, HORIZONTAL_ALIGNMENT_RIGHT, 120, 15, col)
		var by: float = pr.position.y + 84.0 + 4.0 * 62.0
		var bn := "★全部達成ボーナス: ユニーク装備を必ず1つ ＋ %dG ＋ 経験値" % int(round((400.0 + float(main.floor_no) * 150.0) * (1.0 + float(main.diff) * 0.8))) + ("（受取済）" if st["bonus"] else "")
		draw_string(font, Vector2(pr.position.x + 24, by + 14), bn, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.85, 0.35))
		var names := ["全部受ける", "全部受け取る", "閉じる"]
		for k in 3:
			var br: Rect2 = main.quest_btn(k)
			_stone(br, Color(0.16, 0.11, 0.07), Color(0.6, 0.45, 0.22), 2.0)
			draw_string(font, br.position + Vector2(0, 26), names[k], HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 16, Color(0.95, 0.88, 0.7))
	func _help_panel(font: Font, vs: Vector2) -> void:
		var hl: Array = main.HELP_T if main.tab_on() else main.HELP
		var hp_ := minf(30.0, (vs.y - 150.0) / float(hl.size()))
		var hr := Rect2(vs.x * 0.5 - 380.0, 14.0, 760.0, 120.0 + float(hl.size()) * hp_)
		_stone(hr, Color(0.06, 0.045, 0.04, 0.98), Color(0.5, 0.38, 0.2), 3.0)
		draw_string(font, hr.position + Vector2(0, 44), "操作方法", HORIZONTAL_ALIGNMENT_CENTER, hr.size.x, 24, Color(0.95, 0.8, 0.5))
		for hi in hl.size():
			var hy := hr.position.y + 86.0 + float(hi) * hp_
			draw_string(font, Vector2(hr.position.x + 30.0, hy), String(hl[hi][0]), HORIZONTAL_ALIGNMENT_LEFT, 150, 15, Color(1.0, 0.85, 0.5))
			draw_string(font, Vector2(hr.position.x + 190.0, hy), String(hl[hi][1]), HORIZONTAL_ALIGNMENT_LEFT, 550, 14, Color(0.88, 0.84, 0.74))
		draw_string(font, Vector2(hr.position.x, hr.end.y - 18.0), "画面を押すと閉じる", HORIZONTAL_ALIGNMENT_CENTER, hr.size.x, 13, Color(0.6, 0.56, 0.48))

	## タイトル画面と職業えらび（ブラウザ版 showTitle / showClassSelect）
	func _title(font: Font, vs: Vector2) -> void:
		main.skin.wall(self, Rect2(Vector2.ZERO, vs), 0.55)
		main.skin.eyes(self, Rect2(Vector2.ZERO, vs), 9, 1.5)
		main.skin.frame(self, Rect2(Vector2.ZERO, vs).grow(-14.0), Color(0.5, 0.38, 0.2), 1.0, false)
		var cx := vs.x * 0.5
		if main.title_pick:
			draw_string(font, Vector2(0, 80), "職業を選ぶ", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 34, Color(0.95, 0.8, 0.45))
			draw_string(font, Vector2(0, 116), "あとから変えることはできない。育てた技と装備は職業ごと", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 14, Color(0.7, 0.64, 0.52))
			for k in Heroes.ORDER.size():
				var c: String = Heroes.ORDER[k]
				var r: Rect2 = main.title_card(k)
				var hov: bool = r.has_point(main.hover_pos)
				_stone(r, Color(0.13, 0.09, 0.06) if hov else Color(0.07, 0.05, 0.04), Color(0.95, 0.78, 0.4) if hov else Color(0.45, 0.34, 0.18), 2.0)
				var tx: Texture2D = Heroes.sheet(c)
				if tx != null:
					draw_texture_rect_region(tx, Rect2(r.position + Vector2(25, 6), Vector2(120, 160)), Rect2(0, 0, 192, 256))
				draw_string(font, r.position + Vector2(0, 196), String(Heroes.CLASSES[c]["name"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, Color(1.0, 0.88, 0.55))
				var desc: String = main.CLS_DESC.get(c, "")
				draw_multiline_string(font, r.position + Vector2(10, 224), desc, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20.0, 12, 12, Color(0.8, 0.76, 0.66))
			draw_string(font, Vector2(0, 640), main.tw("← もどる（ここをクリック）", "← もどる（ここをタップ）"), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 14, Color(0.6, 0.56, 0.48))
			return
		draw_string_outline(font, Vector2(cx - 520.0, 300), "墜ちた聖域", HORIZONTAL_ALIGNMENT_CENTER, 520, 66, 10, Color(0.25, 0.02, 0.02, 0.9))
		draw_string(font, Vector2(cx - 520.0, 300), "墜ちた聖域", HORIZONTAL_ALIGNMENT_CENTER, 520, 66, Color(0.93, 0.78, 0.45))
		draw_string(font, Vector2(cx - 520.0, 340), "S A N C T U A R Y", HORIZONTAL_ALIGNMENT_CENTER, 520, 18, Color(0.62, 0.5, 0.3))
		draw_string(font, Vector2(cx - 520.0, 400), "地下墓所の底で、堕天の魔王が目を覚ました。", HORIZONTAL_ALIGNMENT_CENTER, 520, 15, Color(0.8, 0.74, 0.62))
		draw_string(font, Vector2(cx - 520.0, 424), "魔物を斬り、伝説の装備を手にせよ。", HORIZONTAL_ALIGNMENT_CENTER, 520, 15, Color(0.8, 0.74, 0.62))
		var sv: Dictionary = main.title_sv
		var names := ["新しい冒険をはじめる", "続きから" if sv.is_empty() else "続きから（%s Lv%d・第%d層）" % [String(Heroes.CLASSES[sv["cls"]]["name"]), int(sv["lvl"]), int(sv["floor"])], "操作方法", "みんなで遊ぶ（ロビー）", "キャラクター・取引所・記録", "裏の冒険（%s Lv%d・第%d層）" % [String(Heroes.CLASSES[main.title_ur["cls"]]["name"]), int(main.title_ur["lvl"]), int(main.title_ur["floor"])] if not main.title_ur.is_empty() else ""]
		if main.ura_n >= 3:
			draw_string(font, Vector2(cx - 520.0, 470), "あと%d回…" % (7 - main.ura_n), HORIZONTAL_ALIGNMENT_CENTER, 520, 17, Color(0.85, 0.25, 0.2))
		for k in (5 if main.title_ur.is_empty() else 6):
			var b: Rect2 = main.title_btn(k)
			var off: bool = k == 1 and sv.is_empty()
			var hov2: bool = b.has_point(main.hover_pos) and not off
			_stone(b, Color(0.3, 0.2, 0.08) if hov2 else (Color(0.2, 0.13, 0.06) if k == 0 else Color(0.1, 0.075, 0.055)), Color(0.95, 0.78, 0.4) if hov2 else (Color(0.25, 0.2, 0.14) if off else Color(0.55, 0.42, 0.22)), 2.0)
			main.skin.skull_btn(self, b, hov2, not off)
			draw_string(font, b.position + Vector2(0, 32), names[k], HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 17, Color(0.4, 0.36, 0.3) if off else Color(0.97, 0.9, 0.72))
		if main.help_open:
			draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.7))

	## 悪魔の馬車で空を駆ける場面（hellride.gd が描いた3Dの絵を映す）
	func _coach(vs: Vector2, font: Font) -> void:
		var sh = main.coach_show
		if sh == null:
			return
		var t: float = main.coach_t
		var end: float = clampf((HellRide.DUR - t) / 0.35, 0.0, 1.0)
		draw_texture_rect(sh.sub.get_texture(), Rect2(Vector2.ZERO, vs), false, Color(1, 1, 1, end))
		var fc: Color = sh.fade()
		draw_rect(Rect2(Vector2.ZERO, vs), Color(fc.r, fc.g, fc.b, fc.a * end))
		var bar := vs.y * 0.095 * minf(1.0, t / 0.5) * end
		draw_rect(Rect2(0, 0, vs.x, bar), Color(0, 0, 0, 1))
		draw_rect(Rect2(0, vs.y - bar, vs.x, bar), Color(0, 0, 0, 1))
		var tx := ""
		var ta := 0.0
		for q in [[0.35, 2.45, "「乗れ…地獄の入口まで、連れて行ってやる」"], [3.0, 5.4, "悪魔の馬車が、血の月の空を駆ける…"], [6.0, 8.0, main.coach_to() + "へ"]]:
			if t > q[0] and t < q[1]:
				tx = q[2]
				ta = minf(1.0, minf((t - q[0]) / 0.35, (q[1] - t) / 0.35))
		var fs := 30 if main.tab_on() else 24
		var ty := vs.y - bar - 26.0
		draw_string_outline(font, Vector2(0, ty), tx, HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, 8, Color(0, 0, 0, 0.9 * ta))
		draw_string(font, Vector2(0, ty), tx, HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, Color(1.0, 0.72, 0.52, ta))
		if t > 0.9 and t < HellRide.DUR - 1.2:
			draw_string(font, Vector2(0, vs.y - bar * 0.32), "画面を押すと飛ばす", HORIZONTAL_ALIGNMENT_RIGHT, vs.x - 24.0 - main.ph.inr, 20 if main.tab_on() else 14, Color(0.8, 0.72, 0.62, 0.7))

	func _ac_panel(font: Font, vs: Vector2) -> void:
		var pr: Rect2 = main.ac_panel()
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.5))
		_stone(pr, Color(0.06, 0.045, 0.04, 0.98), Color(0.5, 0.38, 0.2), 3.0)
		draw_string(font, pr.position + Vector2(0, 34), "ペット・自動設定", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 20, Color(0.95, 0.8, 0.5))
		for col in 2:
			var lst: Array = main.AC_L if col == 0 else main.AC_R
			for row in lst.size():
				var e: Array = lst[row]
				var r: Rect2 = main.ac_rect(col, row)
				if String(e[0]).begins_with("#"):
					draw_string(font, r.position + Vector2(2, 18), String(e[0]).substr(1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.78, 0.5))
					draw_line(r.position + Vector2(0, 23), r.position + Vector2(r.size.x, 23), Color(0.35, 0.28, 0.16), 1.0)
					continue
				var k: String = e[0]
				var hv: bool = r.has_point(main.hover_pos)
				draw_rect(r, Color(0.16, 0.12, 0.08) if hv else Color(0.1, 0.08, 0.06))
				draw_rect(r, Color(0.3, 0.24, 0.14), false, 1.0)
				draw_string(font, r.position + Vector2(8, 17), String(e[1]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 80.0, 12, Color(0.92, 0.87, 0.74))
				match String(e[2]):
					"t":
						var on: bool = bool(main.acfg[k])
						draw_string(font, r.position + Vector2(r.size.x - 74.0, 17), "ON ☑" if on else "OFF ☐", HORIZONTAL_ALIGNMENT_RIGHT, 66, 12, Color(0.5, 0.95, 0.6) if on else Color(0.55, 0.5, 0.45))
					"s":
						draw_string(font, r.position + Vector2(r.size.x - 74.0, 17), "◀ %d ▶" % int(main.acfg[k]), HORIZONTAL_ALIGNMENT_RIGHT, 66, 12, Color(1.0, 0.9, 0.5))
					"c":
						draw_string(font, r.position + Vector2(r.size.x - 74.0, 17), ("%dG" % int(main.acfg[k])) if k == "goldMin" else ("−%d" % int(main.acfg[k])), HORIZONTAL_ALIGNMENT_RIGHT, 66, 12, Color(1.0, 0.9, 0.5))
		draw_string(font, pr.position + Vector2(0, pr.size.y - 14), main.tw("クリックで切替　（O / Esc で閉じる）　拾う物はペットとオートモードが対象", "タップで切替　拾う物はペットとオートモードが対象"), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 12, Color(0.65, 0.6, 0.5))

	func _cell(font: Font, r: Rect2, it, ph: String) -> void:
		draw_rect(r, Color(0.09, 0.07, 0.055))
		if it != null:
			var ic: Color = Items.color_of(it)
			draw_rect(r.grow(-1), Color(ic.r * 0.22, ic.g * 0.22, ic.b * 0.22, 0.95))
			if not _itico(r, it):
				draw_string(font, r.position + Vector2(2, r.size.y * 0.5 + 4), String(it["base"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 3, 10, ic)
			draw_rect(r, ic, false, 1.6)
			if not it.get("tp", false) and not main.can_equip(it):
				draw_rect(r.grow(-1), Color(0.7, 0.05, 0.05, 0.16))
			if Items.stackable(it):
				var cp := r.position + Vector2(0, r.size.y - 4.0)
				draw_string_outline(font, cp, str(Items.cnt(it)), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 4.0, 13, 5, Color(0, 0, 0, 0.95))
				draw_string(font, cp, str(Items.cnt(it)), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 4.0, 13, Color(1.0, 0.95, 0.75))
		else:
			draw_rect(r, Color(0.3, 0.24, 0.14), false, 1.0)
			if ph != "":
				draw_string(font, r.position + Vector2(0, r.size.y * 0.5 + 4), ph, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 10, Color(0.42, 0.37, 0.3))
	func _tabs(font: Font, arr: Array, cur: int, stash_side: bool) -> void:
		var marks := ["①", "②", "③", "④", "⑤"]
		for t in 5:
			var tr: Rect2 = main.stash_tab(t) if stash_side else main.bag_tab(t)
			var cnt := 0
			for q in range(t * main.BAG_PG, mini((t + 1) * main.BAG_PG, arr.size())):
				if arr[q] != null:
					cnt += 1
			draw_rect(tr, Color(0.3, 0.22, 0.1) if t == cur else Color(0.1, 0.08, 0.06))
			draw_rect(tr, Color(0.9, 0.75, 0.4) if t == cur else Color(0.35, 0.28, 0.18), false, 1.2)
			draw_string(font, tr.position + Vector2(0, 17), "%d" % (t + 1), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x - 10.0, 13, Color(1.0, 0.92, 0.7) if t == cur else Color(0.7, 0.64, 0.5))
			draw_string(font, tr.position + Vector2(0, 20), str(cnt), HORIZONTAL_ALIGNMENT_RIGHT, tr.size.x - 2.0, 9, Color(0.75, 0.7, 0.55))
	## 持ち物画面（ブラウザ版と同じ並び：左右5枠ずつの装備・予備セット・50個×5ページのバッグ・能力の要約）
	func _inventory(font: Font) -> void:
		var pr: Rect2 = main.inv_panel()
		var o := pr.position
		_stone(pr, Color(0.06, 0.045, 0.04, 0.97), Color(0.5, 0.38, 0.2), 3.0)
		draw_line(o + Vector2(386, 50), o + Vector2(386, pr.size.y - 14), Color(0.3, 0.24, 0.14), 1.0)
		var tip = null
		if main.stash_open:
			var tot := 0
			for q in main.stash:
				if q != null:
					tot += 1
			draw_string(font, o + Vector2(48, 34), "倉庫", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.9, 0.78, 0.5))
			draw_string(font, o + Vector2(100, 34), "預かり %d/250" % tot, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.62, 0.56, 0.44))
			_tabs(font, main.stash, main.st_page, true)
			for k in main.BAG_PG:
				var sr: Rect2 = main.stash_rect(k)
				var sit = main.stash[main.st_page * main.BAG_PG + k]
				_cell(font, sr, sit, "")
				if sit != null and sr.has_point(main.hover_pos):
					tip = sit
			draw_string(font, o + Vector2(16, 300), main.tw("持ち物をクリックで預ける", "持ち物をタップして「倉庫へ入れる」"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.75, 0.7, 0.6))
			draw_string(font, o + Vector2(16, 320), main.tw("倉庫の品をクリックで取り出す", "倉庫の品をタップして「取り出す」"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.75, 0.7, 0.6))
		else:
			draw_string(font, o + Vector2(48, 34), "装備", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.9, 0.78, 0.5))
			var bb: Rect2 = main.best_btn()
			_stone(bb, Color(0.3, 0.2, 0.08), Color(0.95, 0.78, 0.4), 1.5)
			draw_string(font, bb.position + Vector2(0, 18), "元に戻す" if main.can_undo() else "最強装備", HORIZONTAL_ALIGNMENT_CENTER, bb.size.x, 13, Color(1.0, 0.9, 0.6))
			var tb: Rect2 = main.tidy_btn()
			_stone(tb, Color(0.14, 0.12, 0.06), Color(0.8, 0.65, 0.3), 1.5)
			draw_string(font, tb.position + Vector2(0, 18), "売却・倉庫へ整理", HORIZONTAL_ALIGNMENT_CENTER, tb.size.x, 12, Color(1.0, 0.9, 0.6))
			draw_string(font, o + Vector2(250, 32), "金貨 %dG" % main.gold, HORIZONTAL_ALIGNMENT_RIGHT, 122, 13, Color(0.91, 0.75, 0.42))
			# 中央：キャラクターの立ち絵（ブラウザ版・Diablo2 と同じ配置）
			var hc := o + Vector2(193.0, 372.0)
			draw_set_transform(hc + Vector2(0, -4), 0.0, Vector2(1.0, 0.32))
			draw_circle(Vector2.ZERO, 92.0, Color(0.42, 0.3, 0.14, 0.16))
			draw_circle(Vector2.ZERO, 64.0, Color(0.55, 0.4, 0.18, 0.2))
			draw_circle(Vector2.ZERO, 40.0, Color(0.0, 0.0, 0.0, 0.45))
			draw_arc(Vector2.ZERO, 70.0, 0.0, TAU, 40, Color(0.5, 0.38, 0.2, 0.5), 1.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var dw := 236.0
			draw_texture_rect(main.doll.tex(), Rect2(hc.x - dw * 0.5, hc.y + 22.0 - dw * 1.5, dw, dw * 1.5), false)
			for side in 2:
				var arr: Array = main.DOLL_L if side == 0 else main.DOLL_R
				for s in arr:
					var r: Rect2 = main.eq_rect(s)
					var it = main.eq.get(s, null)
					var nm0: String = main.EQN[s]
					if s == "shield" and main.eq.has("weapon") and Items.D.RANGED_T.has(String(main.eq["weapon"].get("t", ""))):
						nm0 = "矢筒"
					_cell(font, r, it, nm0)
					if it != null and r.has_point(main.hover_pos):
						tip = it
			# 中央：職業・レベルと予備セット
			draw_string(font, o + Vector2(16, 412), "%s　Lv %d" % [String(Heroes.CLASSES[main.cls]["name"]), main.plvl], HORIZONTAL_ALIGNMENT_LEFT, 130, 13, Color(0.9, 0.82, 0.62))
			draw_string(font, o + Vector2(244, 422), "予備セット (X)", HORIZONTAL_ALIGNMENT_LEFT, 120, 11, Color(0.6, 0.54, 0.44))
			for s in ["altw", "alts"]:
				var ar2: Rect2 = main.eq_rect(s)
				var ait = main.eq_get(s)
				_cell(font, ar2, ait, "武" if s == "altw" else "盾")
				if ait != null and ar2.has_point(main.hover_pos):
					tip = ait
			draw_string(font, o + Vector2(16, 462), main.tw("武器セット: %s（Xで切替）　枠をクリックで外す", "武器セット: %s　装備や品物をタップするとボタンが出ます") % ("Ⅱ" if main.sw == 1 else "Ⅰ"), HORIZONTAL_ALIGNMENT_LEFT, 360, 12, Color(0.7, 0.64, 0.52))
		# 右：バッグ
		draw_string(font, o + Vector2(398, 80), "バッグ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.9, 0.78, 0.5))
		_tabs(font, main.bag, main.bag_page, false)
		var sb: Rect2 = main.bag_sort_btn()
		draw_rect(sb, Color(0.12, 0.1, 0.08))
		draw_rect(sb, Color(0.42, 0.32, 0.18), false, 1.2)
		draw_string(font, sb.position + Vector2(0, 17), "整理", HORIZONTAL_ALIGNMENT_CENTER, sb.size.x, 12, Color(0.9, 0.85, 0.7))
		for k in main.BAG_PG:
			var br: Rect2 = main.bag_rect(k)
			var bi = main.bag[main.bag_page * main.BAG_PG + k]
			_cell(font, br, bi, "")
			if bi != null and br.has_point(main.hover_pos):
				tip = bi
		var hint: String = main.tw("クリック:装備 ／ Shift+クリック:予備 ／ 右クリック:捨てる", "品物をタップ：説明とボタンが出ます")
		if main.stash_open:
			hint = "クリックで倉庫に預ける"
		elif main.shop_open:
			hint = "タップで売却" if main.sell_mode else main.tw("クリック:装備 ／ 右クリック:売却", "品物をタップ：説明とボタンが出ます")
		draw_string(font, o + Vector2(398, 296), hint, HORIZONTAL_ALIGNMENT_LEFT, 370, 12, Color(0.7, 0.65, 0.55))
		# 能力の要約（ブラウザ版の下段の札）
		var ps: Dictionary = main.pst
		var edm := 1.0 + float(ps["ed"]) / 100.0
		var chips := [["生命力", "%d" % int(main.pmaxhp), Color(1.0, 0.48, 0.41)], ["マナ", "%d" % int(main.pmaxmp), Color(0.48, 0.69, 1.0)], ["防御力", "%d" % int(ps.get("def", 0)), Color(0.92, 0.88, 0.78)], ["ダメージ", "%d–%d" % [int(round(float(ps["dMin"]) * edm)), int(round(float(ps["dMax"]) * edm))], Color(1.0, 0.85, 0.56)],
			["火耐性", "%d%%" % int(main.eff_res("fire")), Color(1.0, 0.54, 0.29)], ["冷耐性", "%d%%" % int(main.eff_res("cold")), Color(0.5, 0.81, 1.0)], ["雷耐性", "%d%%" % int(main.eff_res("light")), Color(1.0, 0.88, 0.4)], ["会心率", "%d%%" % int(ps["crit"]), Color(0.92, 0.88, 0.78)]]
		for ci in chips.size():
			var cr := Rect2(o.x + 398.0 + float(ci % 4) * 93.0, o.y + 316.0 + float(ci / 4) * 50.0, 88.0, 44.0)
			draw_rect(cr, Color(0.1, 0.08, 0.06))
			draw_rect(cr, Color(0.3, 0.24, 0.14), false, 1.0)
			draw_string(font, cr.position + Vector2(0, 16), String(chips[ci][0]), HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 11, Color(0.62, 0.56, 0.46))
			draw_string(font, cr.position + Vector2(0, 36), String(chips[ci][1]), HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 15, chips[ci][2])
		draw_string(font, o + Vector2(398, 440), "命中 %d　ブロック %d%%　攻撃 %.2f秒　移動 +%d%%" % [int(ps["ar"]), int(ps.get("block", 0)), float(ps["atkT"]), int(ps.get("mspd", 0))], HORIZONTAL_ALIGNMENT_LEFT, 370, 12, Color(0.75, 0.7, 0.6))
		if tip != null:
			_tip(font, tip)
	## 回る立体の見本：うしろに、品の格の色の光
	func inspect(r: Rect2, it: Dictionary, ic: Color) -> void:
		var c := r.get_center()
		for k in 7:
			draw_circle(c, r.size.x * (0.52 - 0.055 * float(k)), Color(ic.r, ic.g, ic.b, 0.030))
		var t0: float = main.t_total * 0.25
		for k in 10:
			var a := t0 + float(k) * TAU / 10.0
			var d := Vector2(cos(a), sin(a))
			var n := Vector2(-d.y, d.x) * r.size.x * 0.05
			draw_colored_polygon(PackedVector2Array([c, c + d * r.size.x * 0.5 + n, c + d * r.size.x * 0.5 - n]), Color(ic.r, ic.g, ic.b, 0.035))
		draw_texture_rect(main.insp.tex(it), r, false)
	func _tip(font: Font, it: Dictionary) -> void:
		var ls: Array = Items.lines(it)
		var gt: String = main.gain_text(it)
		if gt != "":
			ls.append(gt)
		var w := 300.0 if gt != "" else 230.0
		var sh3 := 0.0
		if main.insp.has(it):
			sh3 = 168.0      # 立体の見本を上に出す
			w = maxf(w, 260.0)
		var h := 48.0 + float(ls.size()) * 20.0 + sh3
		var p: Vector2 = main.hover_pos + Vector2(16, 16)
		var vs := get_viewport_rect().size
		p.x = minf(p.x, vs.x - w - 6.0)
		p.y = minf(p.y, vs.y - h - 6.0)
		var ic: Color = Items.color_of(it)
		_stone(Rect2(p, Vector2(w, h)), Color(0.03, 0.02, 0.02, 0.97), ic, 2.0, true)
		if sh3 > 0.0:
			inspect(Rect2(p + Vector2((w - 164.0) * 0.5, 4.0), Vector2(164.0, 164.0)), it, ic)
			p.y += sh3
		draw_string(font, p + Vector2(10, 22), it["name"], HORIZONTAL_ALIGNMENT_LEFT, w - 14, 15, ic)
		draw_string(font, p + Vector2(10, 40), Items.RAR[it["rar"]]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ic.darkened(0.15))
		for q in ls.size():
			var col := Color(0.7, 0.72, 1.0) if q > 0 else Color(0.7, 0.65, 0.55)
			if String(ls[q]).begins_with("耐久力"):
				col = dur_col(it)
			elif String(ls[q]).begins_with("替えると"):
				col = Color(0.55, 1.0, 0.6) if not ls[q].contains("総合 -") else Color(1.0, 0.55, 0.45)
			draw_string(font, p + Vector2(10, 62 + q * 20), ls[q], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
	func _orb(c: Vector2, r: float, ratio: float, col: Color) -> void:
		draw_circle(c, r + 5.0, Color(0.42, 0.32, 0.18))
		draw_circle(c, r, Color(0.04, 0.02, 0.02))
		ratio = clampf(ratio, 0.0, 1.0)
		var top := c.y + r - 2.0 * r * ratio
		var pts := PackedVector2Array()
		for i in 64:
			var a := TAU * float(i) / 64.0
			var p := c + Vector2(cos(a), sin(a)) * (r - 1.0)
			pts.append(Vector2(p.x, maxf(p.y, top)))
		if ratio > 0.01:
			draw_colored_polygon(pts, col)
			draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.22, Color(1, 1, 1, 0.16))
