# Godot版をブラウザ版(index.html)と同じにする計画と進み具合

方針: 絵はブラウザ版の描画関数を Playwright でオフスクリーン描画して焼き出す(scratchpad の bake*.js)。
ルールと数値はブラウザ版のコードをそのまま GDScript に写す(独自の数値を作らない)。
作業ブランチ perf-minimap-autoquality。main へは「デプロイして」の指示があるまで push しない。
区切りごとに exe を再ビルドして E:\etc\download\FallenSanctuary-Godot-Windows.zip を更新。

## 済み
- 地形: 床13種・壁6種・木8種(assets/tiles/fN.png)、視界(未探索は闇)、ミニマップ視界
- 明暗: 環境色+光源くり抜きシェーダ、壁の松明、縁の暗さ(AMB 表)
- 敵: 53種の絵(assets/mon, 8方向×[歩行6,待機,攻撃])、階層ごとの顔ぶれ(mondata.gd FAM)、体力/速さ、
  近接の攻撃間隔、遠距離の弾、体力バー・名前
- ボス: 18階層の絵(assets/boss, 8方向×[歩A,歩B,攻撃], 640pxセル, 表示0.77倍)
- 村: ブラウザ版の配置(vildata.gd)、家/像/屋台/荷車/旗/街灯/NPC の絵(assets/vil)、街灯の光
- HUD: 石パネル・体力玉・魔力玉(assets/hud)
- 戦闘(戦士): レベル/経験値、職の体力魔力式、命中・会心・武器ダメージ(playerStrike)、技 power/whirl/leap/warcry/quake(F1〜F5で右クリック技を選ぶ)、ダメージ数字、朦朧、ポーション、金貨、死亡時の処理
- 技: 全147技のデータ(skdata.gd 自動生成)と共通エンジン(_cast)。対応済みの種類: melee/proj/meteor/nova/beam/cone/chain/cry/quake/leap/tele/heal/arrow/smite/divine と gx の volley/nova/cleave/aoe。7職すべて通常攻撃(近接/矢/魔力弾)＋F1〜F7で技選択
- アイテム: ブラウザ版のデータ(itemdata.gd: 土台179・接辞136・ユニーク814・セット)と生成規則(items.gd: mkItem/pickBase/affixPool/rollRarity/genItem/scaleHi)、初期装備、recalc(全mods・セット効果・命中/防御/ブロック/会心/吸収/再生/詠唱・攻撃速度)、必要レベル/筋力、ツールチップ
- 敵→自分: monRoll(命中/回避/ブロック)、物理軽減
- 敵の群れと精鋭: 同種3〜7体の群れ、2割に精鋭(俊足/頑強/吸血/爆裂: 体力・速さ・吸血・死亡時爆発・色付きオーラ・名前・経験値3倍・装備1〜2個)、爆弾魔の自爆、1階層 約700体
- 能力と技の画面(C/S): レベルごとに能力5・技1ポイントを手動で振る、技の行クリックで右クリック技に設定、派生能力の一覧
- 強化技26種(持続時間と効果)、常時効果17種＋武芸の極み/鋼の肌、オーラ4種(切替式)、技の前提条件とレベル上限
- 商人(品物10個・買値=売値×4・ポーション購入・右クリック売却)、宝箱(最大16)、祠(生命/魔力/疾風/剛力/守護/財宝)、行商人の絵
- 効果音(audio.gd): ブラウザ版 SFXD の14種とジングルをその場で合成。ミニマップの敵の点は視界内だけ
- 光の演出の層(加算合成): 弾の光と尾、火花の粒子、輪・着弾・稲妻・松明・門・希少品の光、弾や輪が周囲を照らす
- 恐怖イベント: 奇襲(ambush)・灯が消える(blackout)・追跡者(hunter)・悲鳴(shriek)・凝視する影(dash)・背後の影(behind)・幽霊列車、演出音(tone)
- 技の残りの種類: 設置型(聖域・矢の雨・炎の壁/毒霧など field)、死霊術師(骸骨召喚・死体から従者・死体爆破・呪い・吸収・混乱は朦朧で代用)、召喚(小悪魔/魔犬/魔王の分身)と味方AI、突進(rush)・引き寄せ(pull)・光線(beam)・渦(vortex)・大治癒・血の契約
- 幽霊列車、牛の牧場、幽冥の線路、タウンポータル、村長クエスト(簡易)

## 残り(上から順に)
1. 戦闘の中核をブラウザ版の式に置き換える(戦士は済み。残り6職の技、hurtPlayer の防御/ブロック/耐性、能力値とスキルの手動割り振り画面)
   - CLS(職の初期能力 str/dex/vit/ene, hp0/hpV/hpL, mp0/mpE/mpL)、レベル/経験値(xpNeed=40*l^1.6)、能力値5/技1ポイント
   - recalc(装備の全mods)、dealMon(命中・会心・耐性)、hurtPlayer、敵の makeMon の式(hp/dmg/ar/def/xp)
   - いまの Godot 独自の数値(base_hp 1000 など)とスキル3個は廃止
2. 技の残り: 混乱(chaos)の寝返り、elem(属性強化)・オーラの周囲効果・敵が味方を狙う処理・raise/skelwar/cexp/curse/drain/chaos(死霊術師)・gx の rush/field/heal/summon/sac/pull/beam/vortex、技ポイントの手動割り振り画面(S)、技の演出(wfx)、属性耐性
3. アイテムの残り: クラス専用(classItem)・究極装備(ult)、指輪2枠・予備武器(X)、持ち物250枠とブラウザ版の持ち物画面の見た目、商人(売買・買い戻し)、倉庫、属性耐性の適用(敵の属性攻撃)、移動速度(mspd)
4. 敵の残り: 特性(applyVar/applyTraits: 回避・無効・反射・棘・分裂など)、ai(charge 等)、召喚、属性攻撃と耐性、ボスの技(sp)と復活、ミニマップの敵の点を視界内だけに
5. 村の柵と門の絵、ワープポイント(登録と移動画面)・洞窟・馬車・倉庫・買い戻し・罠(trapF/S/G)・死者の祠
6. 画面: 能力(C)・技(S)・クエスト・ワープ・一時停止・設定、落ちている物のラベル、ダメージ数字、メッセージ欄
7. 恐怖イベントの残り(risen と EV3/EV4/EV5: bloodmoon/doll/mirror/parade/eye/crows/horseman/sl/curse/bell/hands/shadowwall/whisper/coffin/clock ほか)、池、天候、血痕・死体。ほかにブラウザ版にある大きな機能: ラッシュ(射撃ミニゲーム RSH)、ペット、ロボ仲間(bot)、取引・市場、自動プレイ(AU)
8. 音の残り(BGM・環境音・恐怖演出の音 tone/whisper/shriek)、セーブ形式の共通化(クラウドでブラウザ版と共有)、協力プレイ
9. exe の縮小(ボス絵のインポートを lossy/小さく)、主人公より手前/奥の前後関係(ボス・木)
