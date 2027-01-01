extends RefCounted
## ブラウザ版のスキルツリー（段ごとの並び）。自動生成

const ROWS := {
	"karate": [["拳", ["k_seiken", "k_renda", "k_hado", "k_hyaku", "k_shoryu", "k_kiko"]], ["脚", ["k_mawashi", "k_tobi", "k_senpu", "k_jishin", "k_ogi"]], ["心と体", ["k_kobushi", "k_iki", "k_seishin", "k_ashi", "k_toki", "tough"]]],
	"ninja": [["忍具と刀", ["n_kunai", "n_kage", "n_shuriken", "n_shunshin", "n_kuchiku"]], ["忍法", ["n_kaen", "n_suiton", "n_bunshin", "n_raiton", "n_dokugiri", "n_gama"]], ["忍びの心得", ["n_ninsoku", "n_kyusho", "n_kawarimi", "n_onshin", "n_dokujin", "n_ninpo"]]],
	"samurai": [["剣技", ["s_iai", "s_tsubame", "s_issen", "s_mikazuki", "s_ittou", "s_ranbu", "s_ogi"]], ["刃の風", ["s_kamaitachi", "s_sakura", "s_raiko"]], ["武士の心", ["s_kendo", "s_bushido", "s_zanshin", "s_meikyo", "s_mushin", "s_bushin", "tough"]]],
	"lancer": [["槍技", ["l_tsuki", "l_sandan", "l_nagi", "l_nage", "l_senpu", "l_kiba"]], ["竜の力", ["l_jump", "l_hyouryu", "l_raigeki", "l_ryujin", "l_tenryu", "l_ogi"]], ["竜の体", ["l_yari", "l_kokoro", "l_uroko", "l_tsubasa", "l_ketsu", "tough"]]],
	"onmyoji": [["呪符", ["o_fuda", "o_onibi", "o_fuma", "o_rai", "o_hyakki", "o_kekkai"]], ["四神と式神", ["o_shiki", "o_suzaku", "o_genbu", "o_byakko", "o_seiryu"]], ["陰陽の奥義", ["o_inyo", "o_reiryoku", "o_goshin", "o_shugo", "o_hyoi", "o_meikai", "o_ogi"]]],
	"warrior": [["戦技", ["power", "whirl", "leap", "quake", "warcry"]], ["強化・防御", ["mastery", "iron", "guard", "berserk", "tough"]], ["炎とオーラ", ["aurafire", "auraheal", "flameblade", "elem"]]],
	"mage": [["炎", ["fire", "inferno", "meteor"]], ["氷と雷", ["frost", "light", "chain", "frostarmor"]], ["秘術", ["manashield", "teleport", "meditate", "elem"]], ["オーラ", ["aurafire", "auracold", "auralight"]]],
	"healer": [["聖光", ["holybolt", "smite", "sanctuary", "divine"]], ["癒し", ["heal", "bless", "mend"]], ["祝福", ["h_might", "h_wind", "h_all", "h_rise"]], ["守り", ["mastery", "iron", "guard", "tough"]], ["オーラ", ["auraheal", "aurafire", "elem"]]],
	"archer": [["射撃", ["powershot", "multishot", "explarrow", "rain"]], ["属性矢", ["icearrow", "poisonarrow", "elem"]], ["技巧", ["eagle", "swift", "evade"]], ["オーラ", ["aurafire", "auracold"]]],
	"assassin": [["暗殺術", ["stab", "shadowstep", "fan", "venom"]], ["影の技", ["sharpen", "evasion", "shadowveil"]], ["強化", ["mastery", "tough"]]],
	"necromancer": [["死霊術", ["bonespear", "raise", "skelwar", "corpseexp"]], ["呪術", ["decay", "drain", "bonearmor", "chaos"]], ["強化", ["undeadmaster", "meditate", "elem"]]],
	"warlock": [["地獄の業火", ["w_hellbolt", "w_flamewhip", "w_infernal", "w_hellrain", "w_immolate", "w_hellmeteor", "w_apocflame"]], ["契約と悪魔", ["w_imp", "w_pactmaster", "w_bloodpact", "w_succubus", "w_hellhound", "w_soulharvest", "w_demonform", "w_lord"]], ["虚無と呪詛", ["w_voidbolt", "w_chains", "w_tentacle", "w_eye", "w_rift", "w_gravity", "w_doom", "w_voidmaster", "w_cataclysm"]]],
}
